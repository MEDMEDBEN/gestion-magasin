import { randomUUID } from 'node:crypto';
import { wordsWhere } from '../common/search';
import { forwardRef, HttpStatus, Inject, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { AuthenticatedUser, RoleCode } from '../common/auth.decorators';
import { BusinessException } from '../common/business.exception';
import {
  localDate,
  localYear,
  nextDocumentNumber,
} from '../common/document-number';
import { ErrorCode } from '../common/error-codes';
import { assertSameMutation, runOnce } from '../common/idempotency';
import { roundMoney } from '../common/money';
import { parseApiDate } from '../common/api-date';
import { formatDA, formatDateTime } from '../common/pdf/pdf';
import { formatQuantity, parseQuantity } from '../common/quantity';
import { Prisma, SaleReturn, SaleReturnLine } from '../generated/prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  storeIdentity,
  StoreIdentity,
  withCurrentPrint,
} from '../settings/store-settings';
import { StockLedgerService } from '../stock/stock-ledger.service';
import { CashSessionsService } from './cash-sessions.service';
import { MAX_MONEY } from './dto/sale.dto';
import {
  CreateExchangeDto,
  CreateFreeReturnDto,
  CreateSaleReturnDto,
  ExchangeDto,
  SaleReturnDto,
  SaleReturnHistoryDto,
  SaleReturnHistoryQueryDto,
} from './dto/sale-return.dto';
import { localDayRange } from '../common/document-number';
import { renderA4Document } from './sale-document';
import { SalesService } from './sales.service';

type Db = Prisma.TransactionClient;
type ReturnWithLines = SaleReturn & { lines: SaleReturnLine[] };

/// Retours client (P1 bis n°21l). Une vente VALIDÉE rend tout ou partie de ses
/// lignes, dans UNE transaction (règle 3) :
/// - stock : mouvement RETOUR_CLIENT au lieu de la vente (règle 2) ;
/// - argent : ESPECES → sortie de la caisse ouverte de l'opérateur, au plus ce
///   que le client a réellement payé sur cette vente ; DETTE → un règlement
///   « Avoir RC-… » sur la vente : TOUTES les formules de dette (fiche client,
///   retard, reste de la vente, rappels, tableau de bord) le comptent sans
///   règle nouvelle. Il ne se contre-passe pas (garde dans CustomersService).
/// - vente FACTURÉE : facture d'avoir AV-AAAA-NNNNNN, numéro serveur sans trou
///   (règle 11), identité du magasin figée comme sur la facture.
/// Montants au prorata de la ligne vendue (net de remise), arrondi cumulé : le
/// dernier retour d'une ligne prend le RESTE exact, aucun ne passe sous 0.
@Injectable()
export class SaleReturnsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
    private readonly ledger: StockLedgerService,
    // Import circulaire (sales.service ↔ sale-returns.service) : résolu tard.
    @Inject(forwardRef(() => SalesService))
    private readonly sales: SalesService,
  ) {}

  async create(
    saleId: string,
    dto: CreateSaleReturnDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleReturnDto> {
    const replay = async () => {
      const done = await this.prisma.saleReturn.findUnique({
        where: { clientMutationId: dto.clientMutationId },
        include: { lines: true },
      });
      if (!done) return null;
      const asked = dto.lines
        .map(
          (l) => `${l.saleLineId}|${formatQuantity(parseQuantity(l.quantity))}`,
        )
        .sort()
        .join(',');
      const kept = done.lines
        .map((l) => `${l.saleLineId}|${formatQuantity(l.quantity)}`)
        .sort()
        .join(',');
      assertSameMutation(
        done,
        user.id,
        done.saleId === saleId &&
          done.refundMethod === dto.refundMethod &&
          done.reason === dto.reason &&
          asked === kept,
        {
          code: ErrorCode.CONFLICT,
          message: 'Ce retour a déjà été enregistré avec un autre contenu',
        },
      );
      return SaleReturnsService.toDto(done);
    };
    return runOnce(replay, () =>
      this.prisma.$transaction((tx) =>
        this.createInTx(tx, saleId, dto, user, actor),
      ),
    );
  }

  private async createInTx(
    tx: Db,
    saleId: string,
    dto: CreateSaleReturnDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleReturnDto> {
    await tx.$queryRaw`SELECT "id" FROM "Sale" WHERE "id" = ${saleId}::uuid FOR UPDATE`;
    const sale = await tx.sale.findUnique({
      where: { id: saleId },
      include: { lines: true },
    });
    // Le vendeur : retours sur SES ventes seulement (2026-12-19).
    if (
      !sale ||
      (sale.userId !== user.id && !user.roles.includes(RoleCode.ADMIN))
    ) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Vente introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    if (sale.status !== 'VALIDEE') {
      throw new BusinessException(
        ErrorCode.INVALID_STATE_TRANSITION,
        'Une vente annulée ne reçoit pas de retour',
        HttpStatus.CONFLICT,
      );
    }
    if (sale.customerId) {
      await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${sale.customerId}::uuid FOR UPDATE`;
    }

    // Quantités et montants déjà rendus, par ligne vendue.
    const previous = await tx.saleReturnLine.groupBy({
      by: ['saleLineId'],
      where: { saleLine: { saleId }, saleReturn: { cancelledAt: null } },
      _sum: { quantity: true, lineTotalHt: true, lineTaxAmount: true },
    });
    const already = new Map(previous.map((p) => [p.saleLineId, p._sum]));
    const seen = new Set<string>();
    const lines = dto.lines.map((input) => {
      const line = sale.lines.find((l) => l.id === input.saleLineId);
      if (!line || seen.has(line.id)) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'lines : ligne absente de cette vente, ou en double',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      seen.add(line.id);
      const quantity = parseQuantity(input.quantity, 'lines.quantity');
      const back = already.get(line.id);
      const returned = back?.quantity ?? new Prisma.Decimal(0);
      const left = line.quantity.minus(returned);
      if (quantity.lessThanOrEqualTo(0) || quantity.greaterThan(left)) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          `Quantité rendue invalide : au plus ${formatQuantity(left)} pour cette ligne`,
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      // Arrondi CUMULÉ : (part de la ligne rendue après ce retour) − (déjà
      // rendu). Jamais négatif, et le dernier retour prend le reste exact.
      const upTo = (amount: number) =>
        roundMoney(
          new Prisma.Decimal(amount)
            .mul(returned.plus(quantity))
            .div(line.quantity),
        );
      const lineTotalHt = Math.max(
        0,
        upTo(line.lineTotalHt) - (back?.lineTotalHt ?? 0),
      );
      const lineTaxAmount = Math.max(
        0,
        upTo(line.lineTaxAmount) - (back?.lineTaxAmount ?? 0),
      );
      return {
        line,
        quantity,
        lineTotalHt,
        lineTaxAmount,
        lineTotalTtc: lineTotalHt + lineTaxAmount,
      };
    });
    const totalHt = lines.reduce((s, l) => s + l.lineTotalHt, 0);
    const totalTax = lines.reduce((s, l) => s + l.lineTaxAmount, 0);
    const totalTtc = totalHt + totalTax;

    const { reallyPaid, stillDue } = await SaleReturnsService.cashKept(
      tx,
      sale,
    );

    // UN seul instant pour l'année des numéros ET la date du retour : à minuit
    // le 31/12, jamais « AV-2026-… » daté de 2027 (comme la facture).
    const createdAt = new Date();
    const year = localYear(createdAt);
    const number = await nextDocumentNumber(tx, 'RETOUR_CLIENT', 'RC', 5, year);
    let cashSessionId: string | null = null;
    if (dto.refundMethod === 'ESPECES') {
      if (totalTtc > reallyPaid) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          `Remboursement en espèces : au plus ${formatDA(Math.max(0, reallyPaid))} ` +
            '(ce que le client a payé sur cette vente) — sinon, déduisez de sa dette',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      // Sans caisse ouverte, elle s'ouvre (2026-11-08) ; le tiroir doit
      // contenir de quoi rendre (`withdraw`).
      const session = await CashSessionsService.ensureOpenSession(tx, user.id);
      await CashSessionsService.withdraw(tx, session, {
        userId: user.id,
        amount: totalTtc,
        note: `Retour ${number}`,
        saleId,
      });
      cashSessionId = session.id;
    } else {
      // Client de passage (dette sur son bon, 2026-12-07) : borné au reste
      // dû du bon seul.
      const debt = sale.customerId
        ? await SalesService.customerDebt(tx, sale.customerId)
        : stillDue;
      if (totalTtc > stillDue || totalTtc > debt) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          `Déduction de la dette : au plus ${formatDA(Math.max(0, Math.min(stillDue, debt)))} ` +
            '(reste dû) — sinon, remboursez en espèces',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
    }

    // Vente facturée : facture d'avoir, mentions vérifiées AVANT le numéro.
    let creditNoteNumber: string | null = null;
    let issuer: StoreIdentity | null = null;
    if (sale.invoiceNumber) {
      issuer = await storeIdentity(tx, this.config, true);
      creditNoteNumber = await nextDocumentNumber(tx, 'AVOIR', 'AV', 6, year);
    }

    const created = await tx.saleReturn.create({
      data: {
        id: dto.id,
        number,
        creditNoteNumber,
        saleId,
        userId: user.id,
        locationId: sale.locationId,
        cashSessionId,
        refundMethod: dto.refundMethod,
        totalHt,
        totalTax,
        totalTtc,
        reason: dto.reason ?? '',
        issuerSnapshot: issuer ? { ...issuer } : Prisma.JsonNull,
        clientMutationId: dto.clientMutationId,
        createdAt,
        revenueAt: createdAt,
        lines: {
          create: lines.map((l) => ({
            saleLineId: l.line.id,
            productId: l.line.productId,
            quantity: l.quantity,
            lineTotalHt: l.lineTotalHt,
            lineTaxAmount: l.lineTaxAmount,
            lineTotalTtc: l.lineTotalTtc,
          })),
        },
      },
      include: { lines: true },
    });
    if (dto.refundMethod === 'DETTE') {
      await tx.customerPayment.create({
        data: {
          customerId: sale.customerId,
          saleId,
          userId: user.id,
          amount: totalTtc,
          method: 'AUTRE',
          note: `Avoir ${creditNoteNumber ?? number}`,
          saleReturnId: created.id,
        },
      });
    }
    // Trié par produit : ordre de verrouillage stable (comme la vente).
    for (const l of [...lines].sort((a, b) =>
      a.line.productId.localeCompare(b.line.productId),
    )) {
      await this.ledger.applyMovement(tx, {
        productId: l.line.productId,
        locationId: sale.locationId,
        quantity: l.quantity,
        type: 'RETOUR_CLIENT',
        operationType: 'SALE_RETURN',
        operationId: created.id,
        userId: user.id,
        comment: `Retour ${number} (vente ${sale.number})`,
      });
    }
    await writeAudit(tx, actor, {
      action: 'CREATE',
      entityType: 'SaleReturn',
      entityId: created.id,
      newValue: {
        number,
        creditNoteNumber,
        sale: sale.invoiceNumber ?? sale.number,
        refundMethod: dto.refundMethod,
        locationId: sale.locationId,
        cashSessionId,
        lines: lines.map((l) => ({
          productId: l.line.productId,
          quantity: formatQuantity(l.quantity),
          lineTotalTtc: l.lineTotalTtc,
        })),
        totalTtc,
        reason: dto.reason,
      },
    });
    return SaleReturnsService.toDto(created);
  }

  /// RETOUR LIBRE, sans bon (demande MEDMEDBEN du 2026-12-08) : des produits
  /// reviennent en stock, le prix rendu sort de la caisse ouverte, et le CA
  /// baisse au jour du retour (2026-12-30). Une transaction (règle 3), idempotent.
  async createFree(
    dto: CreateFreeReturnDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleReturnDto> {
    const replay = async () => {
      const done = await this.prisma.saleReturn.findUnique({
        where: { clientMutationId: dto.clientMutationId },
        include: { lines: true },
      });
      if (!done) return null;
      const asked = dto.lines
        .map(
          (l) => `${l.productId}|${formatQuantity(parseQuantity(l.quantity))}`,
        )
        .sort()
        .join(',');
      const kept = done.lines
        .map((l) => `${l.productId}|${formatQuantity(l.quantity)}`)
        .sort()
        .join(',');
      assertSameMutation(
        done,
        user.id,
        done.saleId === null &&
          (done.purchasedAt ? localDate(done.purchasedAt) : undefined) ===
            dto.purchasedAt &&
          done.reason === (dto.reason ?? '') &&
          done.customerId === (dto.customerId ?? null) &&
          (dto.customerId !== undefined ||
            (done.customerName === (dto.customerName ?? null) &&
              done.customerPhone === (dto.customerPhone ?? null))) &&
          asked === kept,
        {
          code: ErrorCode.CONFLICT,
          message: 'Ce retour a déjà été enregistré avec un autre contenu',
        },
      );
      return SaleReturnsService.toDto(done);
    };
    return runOnce(replay, () =>
      this.prisma.$transaction((tx) =>
        this.createFreeInTx(tx, dto, user, actor),
      ),
    );
  }

  /// Cœur du retour libre, dans la transaction de l'appelant (route, échange).
  private async createFreeInTx(
    tx: Db,
    dto: CreateFreeReturnDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleReturnDto> {
    const createdAt = new Date();
    // Date d'achat déclarée : information seulement (2026-12-30).
    const purchasedAt = dto.purchasedAt
      ? parseApiDate(dto.purchasedAt, 'purchasedAt')
      : null;
    const yearAgo = new Date(createdAt);
    yearAgo.setUTCFullYear(yearAgo.getUTCFullYear() - 1);
    if (
      dto.purchasedAt &&
      (dto.purchasedAt > localDate(createdAt) ||
        dto.purchasedAt < localDate(yearAgo))
    ) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Date d’achat : entre il y a un an et aujourd’hui',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const ids = dto.lines.map((l) => l.productId);
    if (new Set(ids).size !== ids.length) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'lines : produit en double',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const found = await tx.product.count({ where: { id: { in: ids } } });
    if (found !== ids.length) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'lines : produit introuvable',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const lines = dto.lines.map((l) => {
      const quantity = parseQuantity(l.quantity, 'lines.quantity');
      if (quantity.lessThanOrEqualTo(0)) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Quantité rendue invalide',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      const total = roundMoney(quantity.mul(l.unitPrice));
      return { productId: l.productId, quantity, total };
    });
    const totalTtc = lines.reduce((sum, l) => sum + l.total, 0);
    if (totalTtc > MAX_MONEY) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `Retour trop élevé (au plus ${formatDA(MAX_MONEY)})`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    // Client nommé sur le bon (2026-12-26) : celui de la liste (nom et
    // téléphone figés comme l'identité du magasin), sinon celui saisi.
    let customer: {
      customerId: string | null;
      customerName: string | null;
      customerPhone: string | null;
    } = {
      customerId: null,
      customerName: dto.customerName ?? null,
      customerPhone: dto.customerPhone ?? null,
    };
    if (dto.customerId) {
      const known = await tx.customer.findUnique({
        where: { id: dto.customerId },
        select: { id: true, name: true, phone: true },
      });
      if (!known) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Client introuvable',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      customer = {
        customerId: known.id,
        customerName: known.name,
        customerPhone: known.phone,
      };
    }
    const { id: locationId } = await tx.location.findFirstOrThrow({
      where: { type: 'MAGASIN', isActive: true },
      select: { id: true },
    });
    const number = await nextDocumentNumber(
      tx,
      'RETOUR_CLIENT',
      'RC',
      5,
      localYear(createdAt),
    );
    let cashSessionId: string | null = null;
    if (totalTtc > 0) {
      const session = await CashSessionsService.ensureOpenSession(
        tx,
        user.id,
      );
      await CashSessionsService.withdraw(tx, session, {
        userId: user.id,
        amount: totalTtc,
        note: `Retour libre ${number}`,
      });
      cashSessionId = session.id;
    }
    const created = await tx.saleReturn.create({
      data: {
        id: dto.id,
        number,
        saleId: null,
        userId: user.id,
        locationId,
        cashSessionId,
        refundMethod: 'ESPECES',
        totalHt: totalTtc,
        totalTax: 0,
        totalTtc,
        reason: dto.reason ?? '',
        ...customer,
        clientMutationId: dto.clientMutationId,
        createdAt,
        // Le retour compte au jour où il est fait, jamais au jour de
        // l'achat (décision MEDMEDBEN du 2026-12-30).
        revenueAt: createdAt,
        purchasedAt,
        lines: {
          create: lines.map((l) => ({
            productId: l.productId,
            quantity: l.quantity,
            lineTotalHt: l.total,
            lineTaxAmount: 0,
            lineTotalTtc: l.total,
          })),
        },
      },
      include: { lines: true },
    });
    for (const l of [...lines].sort((a, b) =>
      a.productId.localeCompare(b.productId),
    )) {
      await this.ledger.applyMovement(tx, {
        productId: l.productId,
        locationId,
        quantity: l.quantity,
        type: 'RETOUR_CLIENT',
        operationType: 'SALE_RETURN',
        operationId: created.id,
        userId: user.id,
        comment: `Retour libre ${number}`,
      });
    }
    await writeAudit(tx, actor, {
      action: 'CREATE',
      entityType: 'SaleReturn',
      entityId: created.id,
      newValue: {
        number,
        free: true,
        purchasedAt: dto.purchasedAt,
        ...customer,
        lines: lines.map((l) => ({
          productId: l.productId,
          quantity: formatQuantity(l.quantity),
          lineTotalTtc: l.total,
        })),
        totalTtc,
        reason: dto.reason,
      },
    });
    return SaleReturnsService.toDto(created);
  }

  /// ÉCHANGE (décision MEDMEDBEN du 2026-12-30) : UNE transaction (règle 3),
  /// d'abord la VENTE des articles pris (les espèces entrent), puis le RETOUR
  /// des articles rendus (sur le bon, ou sans bon), rattachés l'un à l'autre.
  /// Les deux comptent le jour de l'échange : le CA du jour bouge de la seule
  /// différence. Idempotent par la clé du retour.
  async exchange(
    dto: CreateExchangeDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<ExchangeDto> {
    const back = dto.saleId ? (dto.saleLines ?? []) : (dto.freeLines ?? []);
    if (!back.length) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        dto.saleId
          ? 'saleLines : au moins une ligne rendue du bon'
          : 'freeLines : au moins un article rendu',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const refundMethod = dto.refundMethod ?? 'ESPECES';
    const result = async (returnId: string): Promise<ExchangeDto> => {
      const done = await this.prisma.saleReturn.findUniqueOrThrow({
        where: { id: returnId },
        include: { lines: true },
      });
      const sale = await this.sales.findOne(done.exchangeSaleId!, user);
      return {
        return: SaleReturnsService.toDto(done),
        sale,
        differenceTtc: sale.totalTtc - done.totalTtc,
      };
    };
    const replay = async () => {
      const done = await this.prisma.saleReturn.findUnique({
        where: { clientMutationId: dto.clientMutationId },
      });
      if (!done) return null;
      assertSameMutation(
        done,
        user.id,
        done.exchangeSaleId !== null &&
          done.saleId === (dto.saleId ?? null) &&
          done.id === dto.id,
        {
          code: ErrorCode.CONFLICT,
          message: 'Cet échange a déjà été enregistré avec un autre contenu',
        },
      );
      return result(done.id);
    };
    const returnId = await runOnce(
      async () => (await replay())?.return.id ?? null,
      () =>
        this.prisma.$transaction(async (tx) => {
          // Client de la vente : celui du bon, sinon celui choisi.
          const origin = dto.saleId
            ? await tx.sale.findUnique({
                where: { id: dto.saleId },
                select: { customerId: true },
              })
            : null;
          const sale = await this.sales.createInTx(
            tx,
            {
              clientMutationId: randomUUID(),
              customerId: origin?.customerId ?? dto.customerId,
              lines: dto.takenLines,
              // Payé comptant (borné au total par la vente), ou à payer si le
              // rendu est déduit de la dette.
              paidAmount: refundMethod === 'ESPECES' ? MAX_MONEY : 0,
              note: 'Échange',
            },
            user,
          );
          const reason = dto.reason ?? 'Échange';
          const ret = dto.saleId
            ? await this.createInTx(
                tx,
                dto.saleId,
                {
                  id: dto.id,
                  clientMutationId: dto.clientMutationId,
                  lines: dto.saleLines ?? [],
                  refundMethod,
                  reason,
                },
                user,
                actor,
              )
            : await this.createFreeInTx(
                tx,
                {
                  id: dto.id,
                  clientMutationId: dto.clientMutationId,
                  lines: dto.freeLines ?? [],
                  reason,
                  customerId: dto.customerId,
                  customerName: dto.customerName,
                  customerPhone: dto.customerPhone,
                },
                user,
                actor,
              );
          await tx.saleReturn.update({
            where: { id: ret.id },
            data: { exchangeSaleId: sale.id },
          });
          return ret.id;
        }),
    );
    return result(returnId);
  }

  /// ANNULATION d'un retour par l'admin (décision MEDMEDBEN du 2026-12-19).
  /// Jamais de suppression (règle 7) : dans UNE transaction, les articles
  /// ressortent du stock (mouvement inverse), l'argent revient — remboursé en
  /// espèces : entrée dans la caisse ouverte ; déduit de la dette : l'avoir
  /// est contre-passé — et le retour ne compte plus nulle part. Son numéro (et
  /// son avoir) restent dans l'historique, marqués annulés.
  async cancel(
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleReturnDto> {
    return this.prisma.$transaction(async (tx) => {
      const refuse = (message: string): never => {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          message,
          HttpStatus.CONFLICT,
        );
      };
      const head = await tx.saleReturn.findUnique({
        where: { id },
        select: {
          saleId: true,
          userId: true,
          sale: { select: { userId: true } },
        },
      });
      // Le vendeur : les retours de SES ventes, ou ses retours libres.
      if (
        !head ||
        ((head.sale?.userId ?? head.userId) !== user.id &&
          !user.roles.includes(RoleCode.ADMIN))
      ) {
        throw new BusinessException(
          ErrorCode.NOT_FOUND,
          'Retour introuvable',
          HttpStatus.NOT_FOUND,
        );
      }
      // Verrous Vente → Client → Retour : l'ordre des retours.
      if (head.saleId) {
        await tx.$queryRaw`SELECT "id" FROM "Sale" WHERE "id" = ${head.saleId}::uuid FOR UPDATE`;
        const sale = await tx.sale.findUniqueOrThrow({
          where: { id: head.saleId },
        });
        if (sale.deletedAt || sale.status !== 'VALIDEE') {
          refuse('Le bon de ce retour est annulé ou supprimé');
        }
        if (sale.customerId) {
          await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${sale.customerId}::uuid FOR UPDATE`;
        }
      }
      await tx.$queryRaw`SELECT "id" FROM "SaleReturn" WHERE "id" = ${id}::uuid FOR UPDATE`;
      const row = await tx.saleReturn.findUniqueOrThrow({
        where: { id },
        include: { lines: true, creditPayment: true },
      });
      if (row.cancelledAt) refuse('Ce retour est déjà annulé');

      // Argent : l'inverse exact du retour.
      let cashSessionId: string | null = null;
      if (row.refundMethod === 'ESPECES' && row.totalTtc > 0) {
        const session = await CashSessionsService.ensureOpenSession(
          tx,
          user.id,
        );
        await CashSessionsService.deposit(tx, session, {
          userId: user.id,
          amount: row.totalTtc,
          note: `Annulation du retour ${row.number}`,
          saleId: row.saleId ?? undefined,
        });
        cashSessionId = session.id;
      }
      let reversalId: string | null = null;
      if (row.refundMethod === 'DETTE' && row.creditPayment) {
        // La dette déduite revient : contre-passation de l'avoir.
        const reversal = await tx.customerPayment.create({
          data: {
            customerId: row.creditPayment.customerId,
            saleId: row.creditPayment.saleId,
            userId: user.id,
            amount: -row.creditPayment.amount,
            method: row.creditPayment.method,
            note: `Annulation du retour ${row.number}`,
            reversesPaymentId: row.creditPayment.id,
          },
        });
        reversalId = reversal.id;
      }

      // Stock : les articles ressortent, par produit (ordre de verrouillage
      // stable, comme la vente).
      for (const l of [...row.lines].sort((a, b) =>
        a.productId.localeCompare(b.productId),
      )) {
        await this.ledger.applyMovement(tx, {
          productId: l.productId,
          locationId: row.locationId,
          quantity: l.quantity.negated(),
          type: 'RETOUR_CLIENT',
          operationType: 'SALE_RETURN',
          operationId: row.id,
          userId: user.id,
          comment: `Annulation du retour ${row.number}`,
        });
      }

      const cancelled = await tx.saleReturn.update({
        where: { id },
        data: { cancelledAt: new Date() },
        include: { lines: true },
      });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'SaleReturn',
        entityId: id,
        oldValue: {
          number: row.number,
          creditNoteNumber: row.creditNoteNumber,
          refundMethod: row.refundMethod,
          totalTtc: row.totalTtc,
          lines: row.lines.map((l) => ({
            productId: l.productId,
            quantity: formatQuantity(l.quantity),
          })),
        },
        newValue: {
          cancelledAt: cancelled.cancelledAt?.toISOString() ?? null,
          cashSessionId,
          reversalId,
        },
      });
      return SaleReturnsService.toDto(cancelled);
    });
  }

  /// Ce que la vente a réellement encaissé et garde (payé − remboursé), et ce
  /// qu'elle doit encore — mêmes composantes que partout. Les avoirs DETTE sont
  /// des règlements : retirés de l'encaissé réel. Sous le verrou de la vente.
  static async cashKept(
    tx: Db,
    sale: { id: string; paidAmount: number; totalTtc: number },
  ): Promise<{ reallyPaid: number; stillDue: number }> {
    const [payments, refunds, pendingCheques] = await Promise.all([
      tx.customerPayment.aggregate({
        where: { saleId: sale.id },
        _sum: { amount: true },
      }),
      tx.saleReturn.aggregate({
        where: { saleId: sale.id, cancelledAt: null },
        _sum: { totalTtc: true },
      }),
      // Anciens chèques pas encore encaissés (fonctionnalité retirée le
      // 2026-10-05, données gardées) : pas d'espèces rendues contre eux.
      tx.customerPayment.aggregate({
        where: {
          saleId: sale.id,
          chequeStatus: 'EN_PORTEFEUILLE',
          reversedBy: null,
        },
        _sum: { amount: true },
      }),
    ]);
    const paidLater = payments._sum.amount ?? 0;
    return {
      reallyPaid:
        sale.paidAmount +
        paidLater -
        (refunds._sum.totalTtc ?? 0) -
        (pendingCheques._sum.amount ?? 0),
      stillDue: sale.totalTtc - sale.paidAmount - paidLater,
    };
  }

  /// HISTORIQUE DES RETOURS (demande MEDMEDBEN du 2026-12-07), le plus récent
  /// en tête, 300 au plus. Le vendeur : les retours de SES ventes.
  async history(
    query: SaleReturnHistoryQueryDto,
    user: AuthenticatedUser,
  ): Promise<SaleReturnHistoryDto[]> {
    const mine = !user.roles.includes(RoleCode.ADMIN);
    // Classé au jour du retour, celui où il compte dans le CA (2026-12-30).
    // Vendeur : le jour même seulement, comme ses ventes (décision MEDMEDBEN
    // du 2026-12-19).
    const today = localDate(new Date());
    const revenueAt = mine
      ? localDayRange(today, today)
      : localDayRange(query.from, query.to);
    const q = query.q?.trim();
    const rows = await this.prisma.saleReturn.findMany({
      where: {
        ...(revenueAt && { revenueAt }),
        AND: [
          {
            OR: [
              // Retours d'un bon supprimé : masqués avec lui.
              { sale: { deletedAt: null, ...(mine && { userId: user.id }) } },
              { saleId: null, ...(mine && { userId: user.id }) },
            ],
          },
          // Chaque mot tapé, dans n'importe quel ordre.
          ...(wordsWhere<Prisma.SaleReturnWhereInput>(q, (w) => {
            const like = { contains: w, mode: 'insensitive' as const };
            return [
              { number: like },
              { creditNoteNumber: like },
              { reason: like },
              { sale: { number: like } },
              { sale: { invoiceNumber: like } },
              { sale: { customer: { name: like } } },
              { sale: { customer: { phone: like } } },
              { customerName: like },
              { customerPhone: like },
            ];
          })?.AND ?? []),
        ],
      },
      include: {
        lines: { include: { product: { select: { name: true, unit: true } } } },
        sale: {
          select: {
            number: true,
            invoiceNumber: true,
            soldAt: true,
            customer: { select: { name: true, phone: true } },
          },
        },
        user: { select: { fullName: true } },
        exchangeSale: {
          select: {
            number: true,
            invoiceNumber: true,
            totalTtc: true,
            lines: {
              include: {
                product: { select: { name: true, unit: true } },
              },
            },
          },
        },
      },
      orderBy: [{ revenueAt: 'desc' }, { id: 'desc' }],
      take: 300,
    });
    return rows.map((r) => ({
      id: r.id,
      number: r.number,
      creditNoteNumber: r.creditNoteNumber,
      saleId: r.saleId,
      saleNumber: r.sale?.number ?? null,
      saleInvoiceNumber: r.sale?.invoiceNumber ?? null,
      saleSoldAt: r.sale?.soldAt ?? null,
      customerName: r.sale?.customer?.name ?? r.customerName,
      customerPhone: r.sale?.customer ? r.sale.customer.phone : r.customerPhone,
      userName: r.user.fullName,
      refundMethod: r.refundMethod,
      totalTtc: r.totalTtc,
      reason: r.reason,
      createdAt: r.createdAt,
      revenueAt: r.revenueAt,
      cancelledAt: r.cancelledAt,
      lines: r.lines.map((l) => ({
        saleLineId: l.saleLineId,
        productId: l.productId,
        productName: l.product.name,
        unit: l.product.unit,
        quantity: formatQuantity(l.quantity),
        lineTotalHt: l.lineTotalHt,
        lineTaxAmount: l.lineTaxAmount,
        lineTotalTtc: l.lineTotalTtc,
      })),
      exchangeSaleId: r.exchangeSaleId,
      exchangeSaleNumber: r.exchangeSale
        ? (r.exchangeSale.invoiceNumber ?? r.exchangeSale.number)
        : null,
      exchangeTotalTtc: r.exchangeSale?.totalTtc ?? 0,
      exchangeLines: (r.exchangeSale?.lines ?? []).map((l) => ({
        productId: l.productId,
        productName: l.product.name,
        unit: l.product.unit,
        quantityDelta: formatQuantity(l.quantity),
        amountTtcDelta: l.lineTotalTtc,
      })),
    }));
  }

  /// Retours d'une vente (le vendeur : les siennes seulement).
  async forSale(
    saleId: string,
    user: AuthenticatedUser,
  ): Promise<SaleReturnDto[]> {
    const sale = await this.prisma.sale.findUnique({ where: { id: saleId } });
    if (
      !sale ||
      (sale.userId !== user.id && !user.roles.includes(RoleCode.ADMIN))
    ) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Vente introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    const rows = await this.prisma.saleReturn.findMany({
      where: { saleId },
      include: { lines: true },
      orderBy: { createdAt: 'asc' },
    });
    return rows.map(SaleReturnsService.toDto);
  }

  /// Facture d'avoir (vente facturée) ou bon de retour, A4.
  async renderDocument(
    id: string,
    user: AuthenticatedUser,
  ): Promise<{ filename: string; pdf: Buffer }> {
    const row = await this.prisma.saleReturn.findUnique({
      where: { id },
      include: {
        lines: true,
        sale: { include: { lines: true } },
        user: { select: { fullName: true } },
        exchangeSale: { include: { lines: true } },
      },
    });
    if (
      !row ||
      ((row.sale?.userId ?? row.userId) !== user.id &&
        !user.roles.includes(RoleCode.ADMIN))
    ) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Retour introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    const [products, customer] = await Promise.all([
      this.prisma.product.findMany({
        where: {
          id: {
            in: [
              ...row.lines.map((l) => l.productId),
              ...(row.exchangeSale?.lines ?? []).map((l) => l.productId),
            ],
          },
        },
        select: { id: true, name: true, sku: true, unit: true },
      }),
      row.sale?.customerId
        ? this.prisma.customer.findUnique({
            where: { id: row.sale.customerId },
            select: { name: true, address: true, phone: true },
          })
        : SaleReturnsService.freeReturnCustomer(this.prisma, row),
    ]);
    const store = await withCurrentPrint(
      this.prisma,
      (row.issuerSnapshot as unknown as StoreIdentity | null) ??
        (await storeIdentity(this.prisma, this.config, false)),
    );
    const productMap = new Map(products.map((p) => [p.id, p]));
    // Prix rendu par unité : montant de la ligne / quantité (remise comprise).
    const unit = (total: number, quantity: Prisma.Decimal) =>
      roundMoney(new Prisma.Decimal(total).div(quantity));

    // BON D'ÉCHANGE (2026-12-30) : articles rendus (en moins) puis articles
    // pris (en plus) ; le total est la DIFFÉRENCE, daté du jour de l'échange.
    if (row.exchangeSale) {
      const taken = row.exchangeSale;
      const difference = taken.totalTtc - row.totalTtc;
      const pdf = await renderA4Document({
        title: 'BON D’ÉCHANGE' + (row.cancelledAt ? ' — ANNULÉ' : ''),
        pdfTitle: `Échange ${row.number}`,
        number: row.number,
        meta: [
          ['Date de l’échange', formatDateTime(row.createdAt)],
          [
            'Bon d’origine',
            !row.sale
              ? 'échange sans bon'
              : (row.sale.invoiceNumber ?? row.sale.number),
          ],
          ['Nouveau bon', taken.invoiceNumber ?? taken.number],
          ['Établi par', row.user.fullName],
        ],
        store,
        customer,
        products: productMap,
        lines: [
          ...row.lines.map((l) => ({
            productId: l.productId,
            quantity: formatQuantity(l.quantity.negated()),
            unitPriceHt: unit(l.lineTotalHt, l.quantity),
            taxRate: '0.00',
            lineTotalHt: -l.lineTotalHt,
            lineTaxAmount: -l.lineTaxAmount,
          })),
          ...taken.lines.map((l) => ({
            productId: l.productId,
            quantity: formatQuantity(l.quantity),
            unitPriceHt: unit(l.lineTotalHt, l.quantity),
            taxRate: '0.00',
            lineTotalHt: l.lineTotalHt,
            lineTaxAmount: l.lineTaxAmount,
          })),
        ],
        totalHt: taken.totalHt - row.totalHt,
        totalTtc: difference,
        totalLabel:
          difference >= 0 ? 'DIFFÉRENCE À PAYER' : 'DIFFÉRENCE RENDUE',
        wordsAmount: Math.abs(difference),
        after: [
          ['Articles rendus', `- ${formatDA(row.totalTtc)}`],
          ['Articles pris', formatDA(taken.totalTtc)],
        ],
        wordsSubject: 'le présent bon',
        signatures: ['Le client', 'Le magasin'],
        footer: row.reason.trim() ? `Motif : ${row.reason.trim()}` : undefined,
      });
      return { filename: `Echange-${row.number}.pdf`, pdf };
    }

    const credit = row.creditNoteNumber;
    const pdf = await renderA4Document({
      title:
        (credit ? 'FACTURE D’AVOIR' : 'BON DE RETOUR') +
        (row.cancelledAt ? ' — ANNULÉ' : ''),
      pdfTitle: credit ? `Avoir ${credit}` : `Retour ${row.number}`,
      number: credit ?? row.number,
      meta: [
        ...(credit ? ([['Retour', row.number]] as [string, string][]) : []),
        // Le bon ne porte QUE le retour, daté du jour du retour (décision
        // MEDMEDBEN du 2026-12-30) ; la vente d'origine n'est qu'un renvoi.
        ['Date du retour', formatDateTime(row.createdAt)],
        [
          'Bon d’origine',
          !row.sale
            ? 'retour sans bon'
            : (row.sale.invoiceNumber ?? row.sale.number),
        ],
        ['Établi par', row.user.fullName],
      ],
      // Identité FIGÉE à l'émission (règle 11) ; le format d'impression,
      // lui, est celui d'aujourd'hui (l'imprimante a pu changer).
      store,
      wordsSubject: credit ? 'la présente facture d’avoir' : 'le présent bon',
      signatures: ['Le client', 'Le magasin'],
      customer,
      products: productMap,
      lines: row.lines.map((l) => {
        const sold = row.sale?.lines.find((s) => s.id === l.saleLineId);
        return {
          productId: l.productId,
          quantity: formatQuantity(l.quantity),
          // Prix rendu par unité (remise du bon comprise) : quantité × prix
          // = montant de la ligne, sans rien de la vente d'origine.
          unitPriceHt: unit(l.lineTotalHt, l.quantity),
          taxRate: sold?.taxRate.toFixed(2) ?? '0.00',
          lineTotalHt: l.lineTotalHt,
          lineTaxAmount: l.lineTaxAmount,
        };
      }),
      totalHt: row.totalHt,
      totalTtc: row.totalTtc,
      totalLabel: 'TOTAL DU RETOUR',
      after: [
        [
          row.refundMethod === 'ESPECES'
            ? 'Remboursé en espèces'
            : 'Déduit du compte client',
          formatDA(row.totalTtc),
        ],
      ],
      footer: row.reason.trim() ? `Motif : ${row.reason.trim()}` : undefined,
    });
    return { filename: `${credit ?? row.number}.pdf`, pdf };
  }

  /// Client d'un retour libre pour le bon (2026-12-26) : nom et téléphone
  /// figés au retour, adresse de la fiche si le client vient de la liste.
  private static async freeReturnCustomer(
    prisma: PrismaService,
    row: SaleReturn,
  ): Promise<{
    name: string;
    address: string | null;
    phone: string | null;
  } | null> {
    if (!row.customerName && !row.customerPhone) return null;
    const card = row.customerId
      ? await prisma.customer.findUnique({
          where: { id: row.customerId },
          select: { address: true },
        })
      : null;
    return {
      name: row.customerName ?? 'Client',
      address: card?.address ?? null,
      phone: row.customerPhone,
    };
  }

  static toDto(row: ReturnWithLines): SaleReturnDto {
    return {
      id: row.id,
      number: row.number,
      creditNoteNumber: row.creditNoteNumber,
      saleId: row.saleId,
      refundMethod: row.refundMethod,
      totalHt: row.totalHt,
      totalTax: row.totalTax,
      totalTtc: row.totalTtc,
      reason: row.reason,
      createdAt: row.createdAt,
      revenueAt: row.revenueAt,
      cancelledAt: row.cancelledAt,
      customerId: row.customerId,
      customerName: row.customerName,
      customerPhone: row.customerPhone,
      exchangeSaleId: row.exchangeSaleId,
      lines: row.lines.map((l) => ({
        saleLineId: l.saleLineId,
        productId: l.productId,
        quantity: formatQuantity(l.quantity),
        lineTotalHt: l.lineTotalHt,
        lineTaxAmount: l.lineTaxAmount,
        lineTotalTtc: l.lineTotalTtc,
      })),
    };
  }
}
