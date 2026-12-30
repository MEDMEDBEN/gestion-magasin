import { wordsWhere } from '../common/search';
import { HttpStatus, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { AuthenticatedUser, RoleCode } from '../common/auth.decorators';
import { parseApiDate } from '../common/api-date';
import { BusinessException } from '../common/business.exception';
import {
  localDate,
  localDayRange,
  localYear,
  nextDocumentNumber,
} from '../common/document-number';
import { collectAll, ExportDocument } from '../common/export/export';
import { ErrorCode } from '../common/error-codes';
import { NO_TAX, roundMoney, taxAmount } from '../common/money';
import { assertSameMutation, runOnce } from '../common/idempotency';
import { PERMISSIONS } from '../common/permissions';
import { formatDA } from '../common/pdf/pdf';
import { formatQuantity, parseQuantity } from '../common/quantity';
import { Prisma, Sale } from '../generated/prisma/client';
import { parseSort } from '../common/dto/pagination.dto';
import { PrismaService } from '../prisma/prisma.service';
import { StockLedgerService } from '../stock/stock-ledger.service';
import {
  CreateSaleDto,
  EditSaleDto,
  SaleDto,
  SaleListDto,
  SaleExportQueryDto,
  SaleListQueryDto,
  MAX_MONEY,
  SaleTypeDto,
  SalePaymentDto,
} from './dto/sale.dto';
import { CashSessionsService } from './cash-sessions.service';
// Appel statique à l'exécution seulement : l'import circulaire est sans risque.
import { SaleReturnsService } from './sale-returns.service';
import { renderSaleDocument } from './sale-document';
import {
  StoreIdentity,
  storeIdentity,
  withCurrentPrint,
} from '../settings/store-settings';
import { saleListDocument } from './sales.export';
import {
  SaleEditHistoryDto,
  SaleReturnHistoryQueryDto,
} from './dto/sale-return.dto';
import { BusinessReportService } from '../reports/business-report.service';

type Db = Prisma.TransactionClient;
type SaleWithLines = Prisma.SaleGetPayload<{ include: typeof SALE_INCLUDE }>;

/// Lignes, plus les NOMS du client et du vendeur : l'historique des ventes se
/// lit sans deviner à qui correspond un identifiant.
const SALE_INCLUDE = {
  lines: true,
  customer: { select: { name: true } },
  user: { select: { fullName: true } },
  // Modifications (2026-12-30) : écarts comptés à leur propre jour.
  edits: { select: { totalTtcDelta: true } },
  // Vente née d'un ÉCHANGE (2026-12-30) : montrée avec son retour.
  exchangeReturn: { select: { id: true, cancelledAt: true } },
} as const;

/// Tris autorisés (liste blanche, CONVENTIONS.md).
const SALE_SORT_FIELDS = ['soldAt', 'totalTtc', 'number'] as const;

/// Un bon reste modifiable 3 jours après la vente, puis il est DÉFINITIF
/// (décision MEDMEDBEN du 2026-12-07).
export const SALE_EDIT_WINDOW_MS = 3 * 24 * 60 * 60 * 1000;

@Injectable()
export class SalesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: StockLedgerService,
    private readonly config: ConfigService,
  ) {}

  /// Vente validée (CLAUDE.md règle 3) : Sale + lignes + mouvements de stock +
  /// projection + encaissement de caisse, dans UNE transaction — tout ou rien.
  async create(dto: CreateSaleDto, user: AuthenticatedUser): Promise<SaleDto> {
    // Idempotence (common/idempotency.ts) : un renvoi du même panier rend la
    // vente déjà créée ; même clé avec un autre panier → 409.
    return runOnce(
      () => this.replay(this.prisma, dto, user),
      () =>
        this.prisma.$transaction(async (tx) => {
          const sale = await this.createInTx(tx, dto, user);
          const overrides = SalesService.priceOverrides(sale, dto);
          // Spec §24 : une vente normale ne pollue pas le journal ; une vente à
          // prix MODIFIÉ, si — l'admin doit la voir (décision 2026-09-22).
          if (overrides.length > 0) {
            await writeAudit(
              tx,
              { userId: user.id },
              {
                action: 'CREATE',
                entityType: 'Sale',
                entityId: sale.id,
                newValue: { number: sale.number, priceOverrides: overrides },
              },
            );
          }
          return sale;
        }),
    );
  }

  /// Vente déjà enregistrée sous `dto.clientMutationId`, ou `null`. Même clé
  /// avec un AUTRE panier → `SALE_ALREADY_RECORDED` (409). Partagée avec la
  /// synchronisation : une vente créée en ligne dont la réponse s'est perdue est
  /// RECONNUE quand la même clé revient par la file, jamais refaite.
  async replay(
    db: Db,
    dto: CreateSaleDto,
    user: AuthenticatedUser,
  ): Promise<SaleDto | null> {
    const existing = await db.sale.findUnique({
      where: { clientMutationId: dto.clientMutationId },
      include: SALE_INCLUDE,
    });
    if (!existing) return null;
    // Comparaison en multi-ensembles triés : doublons, remises et prix saisis
    // comptent. Une ligne sans prix saisi a pris le tarif : on compare à lui.
    const key = (
      productId: string,
      quantity: string,
      discount: number,
      price: number | null,
    ) => `${productId}|${quantity}|${discount}|${price}`;
    const sorted = (keys: string[]) => [...keys].sort().join(';');
    // Remise sur facture : déjà RÉPARTIE dans les lignes enregistrées — on
    // compare alors la remise globale, pas celle de chaque ligne.
    const global = existing.discountAmount > 0;
    const sameCart =
      existing.discountAmount === (dto.discountAmount ?? 0) &&
      existing.paidAmount === dto.paidAmount &&
      existing.customerId === (dto.customerId ?? null) &&
      sorted(
        existing.lines.map((l) =>
          key(
            l.productId,
            formatQuantity(l.quantity),
            global ? 0 : l.discountAmount,
            l.unitPriceHt,
          ),
        ),
      ) ===
        sorted(
          dto.lines.map((l) =>
            key(
              l.productId,
              formatQuantity(parseQuantity(l.quantity, 'lines.quantity')),
              global ? 0 : (l.discountAmount ?? 0),
              l.unitPriceHt ??
                existing.lines.find((e) => e.productId === l.productId)
                  ?.tariffPriceHt ??
                null,
            ),
          ),
        );
    assertSameMutation(existing, user.id, sameCart, {
      code: ErrorCode.SALE_ALREADY_RECORDED,
      message:
        `Vente déjà enregistrée : ${existing.number} (${formatDA(existing.totalTtc)}) — ` +
        'vérifiez-la avant de refaire une vente',
    });
    return this.toDto(db, existing);
  }

  /// Lignes dont le prix a été MODIFIÉ ou REMISÉ : produit, tarif, appliqué,
  /// remise — l'admin voit tout écart au tarif (règle 13, §24). (Un tarif
  /// changé pendant une coupure n'en est pas un.)
  static priceOverrides(sale: SaleDto, dto: CreateSaleDto) {
    const edited = new Set(
      dto.lines.filter((l) => l.priceEdited).map((l) => l.productId),
    );
    return sale.lines
      .filter((l) => edited.has(l.productId) || l.discountAmount > 0)
      .map((l) => ({
        productId: l.productId,
        tariffPriceHt: l.tariffPriceHt,
        unitPriceHt: l.unitPriceHt,
        discountAmount: l.discountAmount,
      }));
  }

  /// Cœur de la vente, dans la transaction de l'appelant (route en ligne ou
  /// handler de synchronisation) — les deux chemins appliquent les MÊMES règles.
  /// `soldAt` : instant de la vente (celui de l'appareil pour une vente faite
  /// hors-ligne, borné par l'appelant).
  async createInTx(
    tx: Db,
    dto: CreateSaleDto,
    user: AuthenticatedUser,
    soldAt: Date = new Date(),
    /// Vente venue de la FILE : le prix affiché sur l'appareil fait foi.
    trustDevicePrice = false,
    /// Conversion d'un devis : la vente lui est rattachée, et une remise que
    /// l'admin a déjà accordée DANS le devis est reprise telle quelle.
    fromQuote?: { quoteId: string },
  ): Promise<SaleDto> {
    const store = await tx.location.findFirst({
      where: { type: 'MAGASIN', isActive: true },
    });
    if (!store) {
      throw new BusinessException(
        ErrorCode.CONFLICT,
        'Aucun magasin actif : vente impossible',
        HttpStatus.CONFLICT,
      );
    }

    const customer = dto.customerId
      ? await SalesService.lockCustomer(tx, dto.customerId)
      : null;
    const { lines, totalHt, totalTax, totalTtc } = await SalesService.priceCart(
      tx,
      customer,
      dto.lines,
      user.permissions.includes(PERMISSIONS.SALE_DISCOUNT) || !!fromQuote,
      trustDevicePrice,
      dto.discountAmount ?? 0,
    );

    // Plus de refus sur le total ni sur l'encaissé (décision du 2026-11-07) :
    // les prix des lignes sont ceux vus par le client ; un encaissé au-delà du
    // total est de la monnaie rendue, on garde le total.
    if (dto.paidAmount > totalTtc) dto.paidAmount = totalTtc;

    // Espèces : rattachées à LA caisse ouverte du magasin, partagée par tous
    // les vendeurs (règle 12 ; caisse unique, décision du 2026-11-07). Une
    // vente faite sur une caisse clôturée depuis entre dans la caisse ouverte ;
    // sans caisse ouverte, elle s'ouvre toute seule (fond 0, 2026-11-08).
    const cashSession =
      dto.paidAmount > 0
        ? await CashSessionsService.ensureOpenSession(tx, user.id)
        : null;

    // Crédit : client identifié, droit `sale.credit`, dans son plafond.
    const credit = totalTtc - dto.paidAmount;
    // Confrère = fiche fournisseur liée et ACTIVE (désactivée : client ordinaire).
    const confrere =
      customer?.supplierId != null &&
      (await tx.supplier.count({
        where: { id: customer.supplierId, isActive: true },
      })) > 0;
    // Client de passage : il peut garder une dette, réglée ensuite sur son
    // bon (décision MEDMEDBEN du 2026-12-07).
    if (credit > 0) {
      if (!user.permissions.includes(PERMISSIONS.SALE_CREDIT)) {
        throw new BusinessException(
          ErrorCode.FORBIDDEN_PERMISSION,
          'Permission requise pour vendre à crédit : sale.credit',
          HttpStatus.FORBIDDEN,
        );
      }
      // Plafond de crédit : un AVERTISSEMENT à la caisse, plus un refus
      // (décision MEDMEDBEN du 2026-11-07).
    }

    // Échéance vérifiée APRÈS client, droit et plafond (messages plus utiles).
    // Entre confrères, l'échéance est facultative.
    const dueDate =
      confrere && dto.dueDate === undefined
        ? null
        : SalesService.dueDate(dto.dueDate, credit, soldAt);

    const [{ value }] = await tx.$queryRaw<{ value: bigint }[]>`
    SELECT nextval('sale_ticket_seq') AS value`;
    const sale = await tx.sale.create({
      data: {
        id: dto.id,
        clientMutationId: dto.clientMutationId,
        number: `TK-${localYear(soldAt)}-${String(value).padStart(6, '0')}`,
        customerId: customer?.id ?? null,
        userId: user.id,
        locationId: store.id,
        cashSessionId: cashSession?.id ?? null,
        totalHt,
        totalTax,
        totalTtc,
        paidAmount: dto.paidAmount,
        // Monnaie rendue = reçu − payé ; un reçu inférieur au payé n'a pas de sens.
        receivedAmount:
          dto.receivedAmount !== undefined &&
          dto.receivedAmount >= dto.paidAmount &&
          dto.paidAmount > 0
            ? dto.receivedAmount
            : null,
        discountAmount: dto.discountAmount ?? 0,
        paymentMethod: dto.paidAmount > 0 ? 'ESPECES' : null,
        soldAt,
        dueDate,
        note: dto.note ?? null,
        quoteId: fromQuote?.quoteId ?? null,
        lines: {
          create: lines.map(({ productId, ...rest }) => ({
            productId,
            ...rest,
          })),
        },
      },
      include: SALE_INCLUDE,
    });

    // Règle 2 : le stock ne sort que par le journal (anti-négatif compris).
    // Ordre fixe (par produit) : deux paniers A,B / B,A ne s'interbloquent pas.
    for (const line of [...sale.lines].sort((a, b) =>
      a.productId.localeCompare(b.productId),
    )) {
      await this.ledger.applyMovement(tx, {
        productId: line.productId,
        locationId: store.id,
        quantity: line.quantity.negated(),
        type: 'VENTE',
        operationType: 'SALE',
        operationId: sale.id,
        userId: user.id,
      });
    }
    if (cashSession) {
      await CashSessionsService.recordCashSale(tx, cashSession, {
        userId: user.id,
        saleId: sale.id,
        amount: dto.paidAmount,
      });
    }
    // Spec §24 : les ventes normales ne polluent pas le journal d'audit.
    // FACTURE DIRECTE (décision MEDMEDBEN du 2026-11-18) : chaque vente reçoit
    // sa facture FA-… ici, serveur, dans SA transaction (règle 11) — en ligne
    // tout de suite, hors ligne à la synchronisation (même cœur).
    return this.autoInvoice(tx, await this.toDto(tx, sale), user, {
      userId: user.id,
    });
  }

  async findAll(
    query: SaleListQueryDto,
    user: AuthenticatedUser,
  ): Promise<SaleListDto> {
    const admin = user.roles.includes(RoleCode.ADMIN);
    // Vendeur : SES ventes DU JOUR seulement, sans historique (décision
    // MEDMEDBEN du 2026-12-19) ; la période demandée est ignorée.
    const today = localDate(new Date());
    const soldAt = admin
      ? localDayRange(query.from, query.to)
      : localDayRange(today, today);
    const scope: Prisma.SaleWhereInput = {
      deletedAt: null,
      ...(query.customerId && { customerId: query.customerId }),
      // Retrouver un ticket, une facture ou les ventes d'un client par son nom.
      // Chaque mot tapé, dans n'importe quel ordre.
      ...wordsWhere<Prisma.SaleWhereInput>(query.q, (w) => [
        { number: { contains: w, mode: 'insensitive' as const } },
        { invoiceNumber: { contains: w, mode: 'insensitive' as const } },
        { customer: { name: { contains: w, mode: 'insensitive' as const } } },
        { customer: { phone: { contains: w } } },
      ]),
      // Le vendeur voit SES ventes ; l'admin toutes.
      ...(!admin && { userId: user.id }),
    };
    const where: Prisma.SaleWhereInput = {
      ...scope,
      ...(soldAt && { soldAt }),
    };
    const [rows, total, summary] = await Promise.all([
      this.prisma.sale.findMany({
        where,
        include: SALE_INCLUDE,
        skip: (query.page - 1) * query.limit,
        take: query.limit,
        orderBy: [
          parseSort(query.sort, SALE_SORT_FIELDS, { soldAt: 'desc' }),
          { id: 'desc' },
        ],
      }),
      this.prisma.sale.count({ where }),
      // Retours libres : seulement sans recherche ni client (ils n'en ont
      // pas) ; le vendeur, les siens.
      this.summary(
        where,
        scope,
        soldAt,
        query.customerId || query.q?.trim()
          ? null
          : admin
            ? {}
            : { userId: user.id },
      ),
    ]);
    // Règlements ultérieurs de TOUTE la page en une requête (pas une par vente).
    const later = await this.prisma.customerPayment.groupBy({
      by: ['saleId'],
      where: { saleId: { in: rows.map((r) => r.id) } },
      _sum: { amount: true },
    });
    const paidLater = new Map(later.map((l) => [l.saleId, l._sum.amount ?? 0]));
    const returns = await this.prisma.saleReturn.groupBy({
      by: ['saleId'],
      where: { saleId: { in: rows.map((r) => r.id) }, cancelledAt: null },
      _sum: { totalTtc: true },
    });
    const returned = new Map(
      returns.map((r) => [r.saleId, r._sum.totalTtc ?? 0]),
    );
    const data = rows.map((row) =>
      SalesService.forViewer(
        SalesService.toDtoWith(
          row,
          paidLater.get(row.id) ?? 0,
          returned.get(row.id) ?? 0,
        ),
        user,
      ),
    );
    return {
      data,
      meta: { page: query.page, limit: query.limit, total },
      // Marge : ADMIN seul (décision MEDMEDBEN du 2026-12-19).
      summary: admin ? summary : { ...summary, marginHt: null },
    };
  }

  /// HISTORIQUE DES MODIFICATIONS de bons (décision MEDMEDBEN du 2026-12-30) :
  /// chacune à SON jour, avec un renvoi vers le bon d'origine ; 300 au plus.
  /// Le vendeur : celles de SES bons, du jour même (comme ses ventes).
  async editHistory(
    query: SaleReturnHistoryQueryDto,
    user: AuthenticatedUser,
  ): Promise<SaleEditHistoryDto[]> {
    const mine = !user.roles.includes(RoleCode.ADMIN);
    const today = localDate(new Date());
    const createdAt = mine
      ? localDayRange(today, today)
      : localDayRange(query.from, query.to);
    const rows = await this.prisma.saleEdit.findMany({
      where: {
        ...(createdAt && { createdAt }),
        sale: { deletedAt: null, ...(mine && { userId: user.id }) },
        ...wordsWhere<Prisma.SaleEditWhereInput>(query.q, (w) => {
          const like = { contains: w, mode: 'insensitive' as const };
          return [
            { sale: { number: like } },
            { sale: { invoiceNumber: like } },
            { sale: { customer: { name: like } } },
            { sale: { customer: { phone: { contains: w } } } },
          ];
        }),
      },
      include: {
        lines: { include: { product: { select: { name: true, unit: true } } } },
        sale: {
          select: {
            number: true,
            invoiceNumber: true,
            soldAt: true,
            customer: { select: { name: true } },
          },
        },
        user: { select: { fullName: true } },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 300,
    });
    return rows.map((e): SaleEditHistoryDto => {
      const plus = e.lines.some((l) => l.quantityDelta.isPositive());
      const minus = e.lines.some((l) => l.quantityDelta.isNegative());
      return {
        id: e.id,
        saleId: e.saleId,
        saleNumber: e.sale.number,
        saleInvoiceNumber: e.sale.invoiceNumber,
        saleSoldAt: e.sale.soldAt,
        customerName: e.sale.customer?.name ?? null,
        userName: e.user.fullName,
        kind:
          plus && minus
            ? 'ECHANGE'
            : plus
              ? 'AJOUT'
              : minus
                ? 'RETRAIT'
                : 'PRIX',
        totalTtcDelta: e.totalTtcDelta,
        cashDelta: e.cashDelta,
        createdAt: e.createdAt,
        lines: e.lines.map((l) => ({
          productId: l.productId,
          productName: l.product.name,
          unit: l.product.unit,
          quantityDelta: formatQuantity(l.quantityDelta),
          amountTtcDelta: l.amountTtcDelta,
        })),
      };
    });
  }

  /// Chiffres de l'historique = ceux du rapport des ventes (même cœur) :
  /// ventes validées de la période MOINS les retours faits dans la période
  /// (sur les ventes du même filtre). Une modification de bon compte à SON
  /// jour (2026-12-30), la vente garde son montant du jour ; un bon annulé ne
  /// compte plus.
  private async summary(
    where: Prisma.SaleWhereInput,
    scope: Prisma.SaleWhereInput,
    soldAt: { gte?: Date; lt?: Date } | undefined,
    free: Prisma.SaleReturnWhereInput | null,
  ) {
    const valid = { ...where, status: 'VALIDEE' as const };
    const [{ totals }, cancelledCount, sales, later] = await Promise.all([
      BusinessReportService.salesTotals(
        this.prisma,
        where,
        BusinessReportService.returnsWhere(soldAt, scope, free),
        BusinessReportService.editsWhere(soldAt, scope),
      ),
      this.prisma.sale.count({ where: { ...where, status: 'ANNULEE' } }),
      this.prisma.sale.aggregate({
        where: valid,
        _sum: { totalTtc: true, paidAmount: true },
      }),
      this.prisma.customerPayment.aggregate({
        where: { sale: valid },
        _sum: { amount: true },
      }),
    ]);
    return {
      count: totals.count,
      cancelledCount,
      revenueTtc: totals.revenueTtc,
      returnsTtc: totals.returnsTtc,
      remainingAmount:
        (sales._sum.totalTtc ?? 0) -
        (sales._sum.paidAmount ?? 0) -
        (later._sum.amount ?? 0),
      marginHt: totals.marginHt,
    };
  }

  /// Export de la liste (spec §8quinquies) : les lignes viennent de `findAll`,
  /// avec les MÊMES filtres et le MÊME cloisonnement — un vendeur n'exporte
  /// que ses ventes. Seuls les noms sont ajoutés.
  async exportDocument(
    query: SaleExportQueryDto,
    user: AuthenticatedUser,
  ): Promise<ExportDocument> {
    const rows = await collectAll((page, limit) =>
      this.findAll({ ...query, page, limit }, user),
    );
    return saleListDocument(rows, query, !user.roles.includes(RoleCode.ADMIN));
  }

  /// Règlements faits sur un bon après la vente (client ou passager).
  async payments(
    id: string,
    user: AuthenticatedUser,
  ): Promise<SalePaymentDto[]> {
    SalesService.assertCanSee(
      await this.prisma.sale.findUnique({ where: { id } }),
      user,
    );
    const rows = await this.prisma.customerPayment.findMany({
      where: { saleId: id },
      include: { user: { select: { fullName: true } } },
      orderBy: [{ paidAt: 'asc' }, { id: 'asc' }],
    });
    return rows.map((p) => ({
      id: p.id,
      amount: p.amount,
      paidAt: p.paidAt,
      note: p.note,
      fromReturn: p.saleReturnId !== null,
      userName: p.user.fullName,
    }));
  }

  async findOne(id: string, user: AuthenticatedUser): Promise<SaleDto> {
    const sale = await this.prisma.sale.findUnique({
      where: { id },
      include: SALE_INCLUDE,
    });
    SalesService.assertCanSee(sale, user);
    return this.toDto(this.prisma, sale!);
  }

  /// PDF de la vente : facture A4 si un numéro légal est attribué, sinon ticket
  /// 80 mm. Mêmes droits de lecture que le détail de la vente.
  async renderDocument(
    id: string,
    user: AuthenticatedUser,
  ): Promise<{ filename: string; pdf: Buffer }> {
    const sale = await this.findOne(id, user);
    const [products, customer, seller] = await Promise.all([
      this.prisma.product.findMany({
        where: { id: { in: sale.lines.map((l) => l.productId) } },
        select: { id: true, name: true, sku: true, unit: true },
      }),
      sale.customerId
        ? this.prisma.customer.findUnique({
            where: { id: sale.customerId },
            select: { name: true, address: true, phone: true },
          })
        : null,
      this.prisma.user.findUnique({
        where: { id: sale.userId },
        select: { fullName: true },
      }),
    ]);
    // Facture : l'identité FIGÉE à son émission (règle 11) — la réimprimer
    // après un changement des Paramètres rend le document émis. Ticket :
    // l'identité du jour.
    const frozen = sale.invoiceNumber
      ? (
          await this.prisma.sale.findUnique({
            where: { id: sale.id },
            select: { issuerSnapshot: true },
          })
        )?.issuerSnapshot
      : null;
    // Le format d'impression est celui d'AUJOURD'HUI, même pour une facture
    // à l'identité figée : l'imprimante a pu changer.
    const store = frozen
      ? await withCurrentPrint(this.prisma, frozen as unknown as StoreIdentity)
      : await storeIdentity(this.prisma, this.config, !!sale.invoiceNumber);
    const pdf = await renderSaleDocument({
      sale,
      store,
      sellerName: seller?.fullName ?? '',
      customer,
      products: new Map(products.map((p) => [p.id, p])),
    });
    return { filename: `${sale.invoiceNumber ?? sale.number}.pdf`, pdf };
  }

  /// Ticket → facture : numéro légal séquentiel SANS TROU, attribué en
  /// transaction sous verrou du compteur de l'année (règle 11).
  async issueInvoice(
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    return this.prisma.$transaction((tx) =>
      this.issueInvoiceInTx(tx, id, user, actor),
    );
  }

  /// Facture émise AVEC la vente, dans la même transaction. Sans le droit
  /// (`invoice.issue`), ou sans les mentions légales du magasin, la vente reste
  /// un ticket (jamais une vente perdue pour une facture) — « Émettre la
  /// facture » reste alors possible ensuite.
  async autoInvoice(
    tx: Prisma.TransactionClient,
    sale: SaleDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    if (sale.invoiceNumber) return sale;
    if (!user.permissions.includes(PERMISSIONS.INVOICE_ISSUE)) return sale;
    try {
      return await this.issueInvoiceInTx(tx, sale.id, user, actor);
    } catch (error) {
      // Mentions légales absentes, vente annulée ou retournée entre-temps…
      // la vente reste un TICKET, jamais refusée pour sa facture.
      if (error instanceof BusinessException) return sale;
      throw error;
    }
  }

  async issueInvoiceInTx(
    tx: Prisma.TransactionClient,
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    const sale = await SalesService.lockSale(tx, id);
    SalesService.assertCanSee(sale, user);
    if (sale!.status !== 'VALIDEE') {
      throw new BusinessException(
        ErrorCode.INVALID_STATE_TRANSITION,
        'Une vente annulée ne se facture pas',
        HttpStatus.CONFLICT,
      );
    }
    if (sale!.invoiceNumber) return this.toDto(tx, sale!);
    // Des articles sont déjà revenus sur ce ticket, SANS avoir (il n'était
    // pas facturé) : la facture porterait une TVA sur de la marchandise
    // rendue (règle 11). Sous le verrou de la vente, comme les retours.
    if (
      await tx.saleReturn.count({ where: { saleId: id, cancelledAt: null } })
    ) {
      throw new BusinessException(
        ErrorCode.INVALID_STATE_TRANSITION,
        'Des articles de ce ticket ont été rendus : il ne se facture plus',
        HttpStatus.CONFLICT,
      );
    }

    // Mentions légales vérifiées AVANT d'attribuer le numéro : jamais un
    // numéro consommé pour une facture qu'on ne pourrait pas imprimer. Puis
    // l'identité est FIGÉE sur la facture (règle 11).
    const issuer = await storeIdentity(tx, this.config, true);
    // UN seul instant pour l'année du numéro ET la date de facture : à minuit
    // le 31/12, jamais « FA-2026-… » daté de 2027.
    const invoicedAt = new Date();
    const invoiceNumber = await nextDocumentNumber(
      tx,
      'FACTURE',
      'FA',
      6,
      localYear(invoicedAt),
    );
    const invoiced = await tx.sale.update({
      where: { id },
      data: {
        type: 'FACTURE',
        invoiceNumber,
        invoicedAt,
        issuerSnapshot: { ...issuer },
      },
      include: SALE_INCLUDE,
    });
    await writeAudit(tx, actor, {
      action: 'VALIDATE',
      entityType: 'Sale',
      entityId: id,
      newValue: { number: invoiced.number, invoiceNumber },
    });
    return this.toDto(tx, invoiced);
  }

  /// MODIFICATION d'un bon (décision MEDMEDBEN du 2026-12-07), dans les 3 jours
  /// après la vente : le panier est remplacé par l'état final voulu, et seuls
  /// les ÉCARTS bougent — stock (mouvements tracés), espèces (entrée ou rendu
  /// dans la caisse ouverte), dette client. Une transaction, tout ou rien. Le
  /// numéro de ticket et de facture ne changent pas ; l'ancien contenu reste
  /// dans le journal d'audit.
  async edit(
    id: string,
    dto: EditSaleDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    return this.prisma.$transaction(async (tx) => {
      const sale = await SalesService.lockSale(tx, id);
      SalesService.assertCanSee(sale, user);
      const old = sale!;
      const refuse = (message: string): never => {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          message,
          HttpStatus.CONFLICT,
        );
      };
      if (old.status !== 'VALIDEE')
        refuse('Vente annulée : bon non modifiable');
      // Plus de délai : un bon se modifie à TOUTE date (décision MEDMEDBEN
      // du 2026-12-19, qui remplace les 3 jours du 2026-12-07) ; le vendeur
      // sur ses bons, l'admin sur tous. Chaque modification reste tracée.
      if (
        await tx.saleReturn.count({ where: { saleId: id, cancelledAt: null } })
      ) {
        refuse('Des retours existent sur ce bon : il n’est plus modifiable');
      }

      // Verrous clients (ancien et nouveau), toujours dans le même ordre.
      const newCustomerId = dto.customerId ?? null;
      const customerIds = [
        ...new Set([old.customerId, newCustomerId].filter((c) => c !== null)),
      ].sort() as string[];
      for (const cid of customerIds) {
        await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${cid}::uuid FOR UPDATE`;
      }
      const debtBefore = await SalesService.customerDebts(tx, customerIds);
      const customer = newCustomerId
        ? await SalesService.lockCustomer(tx, newCustomerId)
        : null;

      // Règlements faits APRÈS la vente sur ce bon : ils restent acquis.
      const paidLater =
        (
          await tx.customerPayment.aggregate({
            where: { saleId: id },
            _sum: { amount: true },
          })
        )._sum.amount ?? 0;
      if (paidLater !== 0 && newCustomerId !== old.customerId) {
        refuse(
          'Des règlements sont faits sur ce bon : le client ne change pas',
        );
      }

      const priced = await SalesService.priceCart(
        tx,
        customer,
        dto.lines,
        true,
        false,
        dto.discountAmount ?? 0,
      );
      const { totalHt, totalTax, totalTtc } = priced;
      // Le coût figé à la vente reste celui d'origine (profit stable).
      const oldCost = new Map(old.lines.map((l) => [l.productId, l.costHt]));
      const lines = priced.lines.map((l) =>
        oldCost.has(l.productId)
          ? { ...l, costHt: oldCost.get(l.productId)! }
          : l,
      );
      if (paidLater > totalTtc) {
        refuse(
          `Le client a déjà réglé ${formatDA(paidLater)} sur ce bon : ` +
            'le nouveau total ne peut pas être plus bas',
        );
      }
      const paid = Math.min(dto.paidAmount, totalTtc - paidLater);
      const credit = totalTtc - paid - paidLater;
      if (credit > 0) {
        if (!user.permissions.includes(PERMISSIONS.SALE_CREDIT)) {
          throw new BusinessException(
            ErrorCode.FORBIDDEN_PERMISSION,
            'Permission requise pour vendre à crédit : sale.credit',
            HttpStatus.FORBIDDEN,
          );
        }
      }
      const dueDate = SalesService.dueDate(
        dto.dueDate ?? (old.dueDate ? localDate(old.dueDate) : undefined),
        credit,
        old.soldAt,
      );

      // Espèces : seul l'ÉCART passe par la caisse ouverte (caisse unique).
      const cashDelta = paid - old.paidAmount;
      // BAISSER un bon (moins d'articles, prix plus bas, argent rendu) : permis
      // au vendeur sur SES bons depuis la décision MEDMEDBEN du 2026-12-19
      // (« main libre »), comme le retour ; tracé à l'audit (ancien / nouveau).
      let session: { id: string } | null = null;
      if (cashDelta !== 0) {
        const open = await CashSessionsService.ensureOpenSession(tx, user.id);
        session = open;
        if (cashDelta > 0) {
          await CashSessionsService.recordCashSale(tx, open, {
            userId: user.id,
            saleId: id,
            amount: cashDelta,
          });
        } else {
          await CashSessionsService.withdraw(tx, open, {
            userId: user.id,
            amount: -cashDelta,
            saleId: id,
            note: `Modification ${old.number} : rendu au client`,
          });
        }
      }

      // Stock : l'écart de quantité par produit, en mouvements tracés.
      const qty = (rows: { productId: string; quantity: Prisma.Decimal }[]) => {
        const m = new Map<string, Prisma.Decimal>();
        for (const r of rows) {
          m.set(
            r.productId,
            (m.get(r.productId) ?? new Prisma.Decimal(0)).add(r.quantity),
          );
        }
        return m;
      };
      const before = qty(old.lines);
      const after = qty(lines);
      for (const productId of [
        ...new Set([...before.keys(), ...after.keys()]),
      ].sort()) {
        const delta = (after.get(productId) ?? new Prisma.Decimal(0)).sub(
          before.get(productId) ?? new Prisma.Decimal(0),
        );
        if (delta.isZero()) continue;
        await this.ledger.applyMovement(tx, {
          productId,
          locationId: old.locationId,
          quantity: delta.negated(),
          type: delta.isPositive() ? 'VENTE' : 'RETOUR_CLIENT',
          operationType: 'SALE',
          operationId: id,
          userId: user.id,
          comment: `Modification ${old.number}`,
        });
      }

      // La modification est une ACTION À PART (décision MEDMEDBEN du
      // 2026-12-30) : ses écarts, produit par produit, comptent dans le CA du
      // jour d'aujourd'hui ; le jour et le montant de la vente ne bougent pas.
      const sums = (
        rows: {
          productId: string;
          quantity: Prisma.Decimal;
          lineTotalHt: number;
          lineTotalTtc: number;
        }[],
      ) => {
        const m = new Map<
          string,
          { quantity: Prisma.Decimal; ht: number; ttc: number }
        >();
        for (const r of rows) {
          const cur = m.get(r.productId) ?? {
            quantity: new Prisma.Decimal(0),
            ht: 0,
            ttc: 0,
          };
          m.set(r.productId, {
            quantity: cur.quantity.add(r.quantity),
            ht: cur.ht + r.lineTotalHt,
            ttc: cur.ttc + r.lineTotalTtc,
          });
        }
        return m;
      };
      const was = sums(old.lines);
      const now = sums(lines);
      const editLines = [...new Set([...was.keys(), ...now.keys()])]
        .sort()
        .map((productId) => {
          const a = was.get(productId);
          const b = now.get(productId);
          return {
            productId,
            quantityDelta: (b?.quantity ?? new Prisma.Decimal(0)).sub(
              a?.quantity ?? 0,
            ),
            amountHtDelta: (b?.ht ?? 0) - (a?.ht ?? 0),
            amountTtcDelta: (b?.ttc ?? 0) - (a?.ttc ?? 0),
          };
        })
        .filter(
          (l) =>
            !l.quantityDelta.isZero() ||
            l.amountHtDelta !== 0 ||
            l.amountTtcDelta !== 0,
        );
      if (
        editLines.length ||
        totalHt !== old.totalHt ||
        totalTtc !== old.totalTtc
      ) {
        await tx.saleEdit.create({
          data: {
            saleId: id,
            userId: user.id,
            totalHtDelta: totalHt - old.totalHt,
            totalTaxDelta: totalTax - old.totalTax,
            totalTtcDelta: totalTtc - old.totalTtc,
            cashDelta,
            lines: { create: editLines },
          },
        });
      }

      // Lignes de retours ANNULÉS (2026-12-19) : détachées des lignes vendues
      // qui vont être remplacées (le produit et la quantité restent).
      await tx.saleReturnLine.updateMany({
        where: {
          saleLine: { saleId: id },
          saleReturn: { cancelledAt: { not: null } },
        },
        data: { saleLineId: null },
      });
      await tx.saleLine.deleteMany({ where: { saleId: id } });
      const updated = await tx.sale.update({
        where: { id },
        data: {
          customerId: newCustomerId,
          cashSessionId: old.cashSessionId ?? session?.id ?? null,
          totalHt,
          totalTax,
          totalTtc,
          paidAmount: paid,
          // La monnaie rendue d'origine ne vaut plus pour le nouveau montant.
          receivedAmount: paid === old.paidAmount ? old.receivedAmount : null,
          discountAmount: dto.discountAmount ?? 0,
          paymentMethod: paid > 0 ? 'ESPECES' : null,
          dueDate,
          note: dto.note ?? old.note,
          editedAt: new Date(),
          lines: { create: lines },
        },
        include: SALE_INCLUDE,
      });

      // Un acompte général du client a pu solder ce bon : le baisser rendrait
      // sa dette négative sans argent rendu.
      const debtAfter = await SalesService.customerDebts(tx, customerIds);
      for (const cid of customerIds) {
        const after = debtAfter.get(cid)!;
        if (after < 0 && after < debtBefore.get(cid)!) {
          refuse(
            'Le client a déjà réglé ce bon par un acompte : ' +
              'le nouveau total le mettrait en avance',
          );
        }
      }

      const snapshot = (s: {
        totalTtc: number;
        paidAmount: number;
        customerId: string | null;
        lines: {
          productId: string;
          quantity: Prisma.Decimal;
          unitPriceHt: number;
          discountAmount: number;
        }[];
      }) => ({
        totalTtc: s.totalTtc,
        paidAmount: s.paidAmount,
        customerId: s.customerId,
        lines: s.lines.map((l) => ({
          productId: l.productId,
          quantity: formatQuantity(l.quantity),
          unitPriceHt: l.unitPriceHt,
          discountAmount: l.discountAmount,
        })),
      });
      await writeAudit(tx, actor, {
        action: 'UPDATE',
        entityType: 'Sale',
        entityId: id,
        oldValue: { number: old.number, ...snapshot(old) },
        newValue: { number: old.number, ...snapshot(updated) },
      });
      return this.toDto(tx, updated);
    });
  }

  /// CORRECTION DE L'ENCAISSÉ d'un bon par l'admin (décision MEDMEDBEN du
  /// 2026-12-19) : à toute date, même avec des retours — « le client n'a rien
  /// versé », « il a versé 500 et pas 1 000 ». Une transaction : l'écart passe
  /// par la caisse ouverte (entrée ou sortie nommée, le rapport Z d'une caisse
  /// déjà clôturée ne change jamais), le reste dû devient une dette (échéance à
  /// 30 jours si le bon n'en avait pas), ancienne et nouvelle valeur à l'audit.
  async correctPaid(
    id: string,
    paidAmount: number,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    return this.prisma.$transaction(async (tx) => {
      const sale = await SalesService.lockSale(tx, id);
      SalesService.assertCanSee(sale, user);
      const old = sale!;
      const refuse = (message: string): never => {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          message,
          HttpStatus.CONFLICT,
        );
      };
      if (old.status !== 'VALIDEE' || old.deletedAt) {
        refuse('Vente annulée : encaissé non modifiable');
      }
      if (old.customerId) {
        await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${old.customerId}::uuid FOR UPDATE`;
      }
      const [later, refunded] = await Promise.all([
        tx.customerPayment.aggregate({
          where: { saleId: id },
          _sum: { amount: true },
        }),
        tx.saleReturn.aggregate({
          where: { saleId: id, cancelledAt: null, refundMethod: 'ESPECES' },
          _sum: { totalTtc: true },
        }),
      ]);
      const paidLater = later._sum.amount ?? 0;
      const cashRefunded = refunded._sum.totalTtc ?? 0;
      const ceiling = old.totalTtc - paidLater;
      if (paidAmount > ceiling) {
        refuse(
          `Encaissé : au plus ${formatDA(Math.max(0, ceiling))} ` +
            '(total du bon moins les règlements faits ensuite)',
        );
      }
      if (paidAmount < cashRefunded) {
        refuse(
          `Encaissé : au moins ${formatDA(cashRefunded)}, déjà rendus en ` +
            'espèces sur des retours de ce bon',
        );
      }
      if (paidAmount === old.paidAmount) return this.toDto(tx, old);

      const debtBefore = old.customerId
        ? await SalesService.customerDebt(tx, old.customerId)
        : 0;
      const delta = paidAmount - old.paidAmount;
      const session = await CashSessionsService.ensureOpenSession(tx, user.id);
      if (delta > 0) {
        await CashSessionsService.recordCashSale(tx, session, {
          userId: user.id,
          saleId: id,
          amount: delta,
        });
      } else {
        await CashSessionsService.withdraw(tx, session, {
          userId: user.id,
          amount: -delta,
          saleId: id,
          note: `Correction de l’encaissé ${old.number}`,
        });
      }
      const credit = old.totalTtc - paidAmount - paidLater;
      const updated = await tx.sale.update({
        where: { id },
        data: {
          paidAmount,
          receivedAmount: null,
          paymentMethod: paidAmount > 0 ? 'ESPECES' : null,
          dueDate: SalesService.dueDate(
            old.dueDate ? localDate(old.dueDate) : undefined,
            credit,
            old.soldAt,
          ),
          cashSessionId: old.cashSessionId ?? session.id,
          editedAt: new Date(),
        },
        include: SALE_INCLUDE,
      });
      // Un acompte général a pu solder ce bon : monter l'encaissé mettrait le
      // client en avance sans argent reçu pour cela.
      if (old.customerId) {
        const after = await SalesService.customerDebt(tx, old.customerId);
        if (after < 0 && after < debtBefore) {
          refuse(
            'Le client a déjà réglé ce bon par un acompte : ' +
              'cet encaissé le mettrait en avance',
          );
        }
      }
      await writeAudit(tx, actor, {
        action: 'UPDATE',
        entityType: 'Sale',
        entityId: id,
        oldValue: { number: old.number, paidAmount: old.paidAmount },
        newValue: {
          number: old.number,
          paidAmount,
          cashSessionId: session.id,
          reason: 'Correction de l’encaissé',
        },
      });
      return this.toDto(tx, updated);
    });
  }

  /// Annulation ADMIN (règle 7) : jamais de suppression — mouvements inverses,
  /// sortie de caisse, statut ANNULEE. Une facture émise ne s'annule pas ici
  /// (document légal : avoir, hors P0).
  async cancel(
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<SaleDto> {
    return this.prisma.$transaction(async (tx) => {
      const sale = await SalesService.lockSale(tx, id);
      if (!sale) {
        throw new BusinessException(
          ErrorCode.NOT_FOUND,
          'Vente introuvable',
          HttpStatus.NOT_FOUND,
        );
      }
      if (sale.status !== 'VALIDEE') {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          'Vente déjà annulée',
          HttpStatus.CONFLICT,
        );
      }
      if (sale.invoiceNumber) {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          'Vente facturée : l’annulation passe par un avoir',
          HttpStatus.CONFLICT,
        );
      }
      // Des articles sont déjà revenus : l'annulation totale doublerait leur
      // retour en stock et leur remboursement.
      if (
        await tx.saleReturn.count({ where: { saleId: id, cancelledAt: null } })
      ) {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          'Des retours existent sur cette vente : rendez le reste par un retour',
          HttpStatus.CONFLICT,
        );
      }
      // Verrou client (comme règlement et vente) : un acompte simultané ne peut
      // pas passer entre le calcul de dette et l'annulation.
      if (sale.customerId) {
        await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${sale.customerId}::uuid FOR UPDATE`;
      }
      const paidLater = await tx.customerPayment.aggregate({
        where: { saleId: id },
        _sum: { amount: true },
      });
      // Règlements NETS : un règlement contre-passé ne bloque plus l'annulation.
      const payments = paidLater._sum.amount ?? 0;
      // Un acompte général a pu solder cette vente : l'annuler rendrait la dette
      // négative sans remboursement prévu.
      if (sale.customerId && payments === 0) {
        const debt = await SalesService.customerDebt(tx, sale.customerId);
        if (debt - (sale.totalTtc - sale.paidAmount) < 0) {
          throw new BusinessException(
            ErrorCode.INVALID_STATE_TRANSITION,
            'Le client a déjà réglé cette vente : annulation impossible',
            HttpStatus.CONFLICT,
          );
        }
      }
      if (payments > 0) {
        throw new BusinessException(
          ErrorCode.INVALID_STATE_TRANSITION,
          'Des règlements existent sur cette vente : annulation impossible',
          HttpStatus.CONFLICT,
        );
      }
      if (sale.cashSessionId && sale.paidAmount > 0) {
        const session = await CashSessionsService.lockOpenSession(tx, {
          id: sale.cashSessionId,
        });
        if (!session) {
          throw new BusinessException(
            ErrorCode.INVALID_STATE_TRANSITION,
            'La caisse de cette vente est clôturée : annulation impossible',
            HttpStatus.CONFLICT,
          );
        }
        await CashSessionsService.withdraw(tx, session, {
          userId: user.id,
          amount: sale.paidAmount,
          saleId: id,
          note: `Annulation ${sale.number}`,
        });
      }
      for (const line of [...sale.lines].sort((a, b) =>
        a.productId.localeCompare(b.productId),
      )) {
        await this.ledger.applyMovement(tx, {
          productId: line.productId,
          locationId: sale.locationId,
          quantity: line.quantity,
          type: 'RETOUR_CLIENT',
          operationType: 'SALE',
          operationId: id,
          userId: user.id,
          comment: `Annulation ${sale.number}`,
        });
      }
      const cancelled = await tx.sale.update({
        where: { id },
        data: { status: 'ANNULEE', cancelledAt: new Date() },
        include: SALE_INCLUDE,
      });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'Sale',
        entityId: id,
        oldValue: { status: 'VALIDEE', totalTtc: sale.totalTtc },
        newValue: { status: 'ANNULEE' },
      });
      return this.toDto(tx, cancelled);
    });
  }

  /// SUPPRESSION d'un bon par l'admin, à n'importe quelle date (demande
  /// MEDMEDBEN du 2026-12-07). Tout est contre-passé dans UNE transaction :
  /// les articles encore chez le client reviennent en stock, l'argent encore
  /// gardé est rendu par la caisse ouverte, les règlements du bon sont
  /// neutralisés (dette inchangée). Le bon disparaît de l'historique et des
  /// chiffres ; la ligne reste (numéro sans trou, audit — règles 7 et 11).
  async remove(
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<{ refunded: number }> {
    return this.prisma.$transaction(async (tx) => {
      const sale = await SalesService.lockSale(tx, id);
      if (!sale || sale.deletedAt) {
        throw new BusinessException(
          ErrorCode.NOT_FOUND,
          'Vente introuvable',
          HttpStatus.NOT_FOUND,
        );
      }
      if (sale.customerId) {
        await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${sale.customerId}::uuid FOR UPDATE`;
      }
      let refunded = 0;
      // Déjà annulée : l'annulation a tout contre-passé, on la masque.
      if (sale.status === 'VALIDEE') {
        const [returnLines, payments, kept] = await Promise.all([
          tx.saleReturnLine.groupBy({
            by: ['saleLineId'],
            where: { saleReturn: { saleId: id, cancelledAt: null } },
            _sum: { quantity: true },
          }),
          tx.customerPayment.findMany({ where: { saleId: id } }),
          // Argent réellement gardé : MÊME règle que les retours (chèques en
          // attente exclus, déjà rendu retiré).
          SaleReturnsService.cashKept(tx, sale),
        ]);
        refunded = Math.max(0, kept.reallyPaid);
        if (refunded > 0) {
          const session = await CashSessionsService.ensureOpenSession(
            tx,
            user.id,
          );
          await CashSessionsService.withdraw(tx, session, {
            userId: user.id,
            amount: refunded,
            saleId: id,
            note: `Suppression ${sale.invoiceNumber ?? sale.number}`,
          });
        }
        // Règlements du bon neutralisés : sans cela, ils baisseraient la dette
        // du client alors que le bon ne compte plus.
        const net = payments.reduce((sum, p) => sum + p.amount, 0);
        if (net !== 0) {
          await tx.customerPayment.create({
            data: {
              customerId: sale.customerId,
              saleId: id,
              userId: user.id,
              amount: -net,
              // Pas un encaissement : jamais lu comme des espèces.
              method: 'AUTRE',
              note: `Suppression ${sale.invoiceNumber ?? sale.number}`,
            },
          });
        }
        const back = new Map(
          returnLines.map((r) => [r.saleLineId, r._sum.quantity]),
        );
        for (const line of [...sale.lines].sort((a, b) =>
          a.productId.localeCompare(b.productId),
        )) {
          const left = line.quantity.sub(back.get(line.id) ?? 0);
          if (left.lte(0)) continue;
          await this.ledger.applyMovement(tx, {
            productId: line.productId,
            locationId: sale.locationId,
            quantity: left,
            type: 'RETOUR_CLIENT',
            operationType: 'SALE',
            operationId: id,
            userId: user.id,
            comment: `Suppression ${sale.number}`,
          });
        }
      }
      await tx.sale.update({
        where: { id },
        data: {
          status: 'ANNULEE',
          cancelledAt: sale.cancelledAt ?? new Date(),
          deletedAt: new Date(),
        },
      });
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'Sale',
        entityId: id,
        oldValue: {
          number: sale.number,
          invoiceNumber: sale.invoiceNumber,
          status: sale.status,
          totalTtc: sale.totalTtc,
          soldAt: sale.soldAt,
        },
        newValue: { deleted: true, refunded },
      });
      return { refunded };
    });
  }

  /// Dette d'un client = ventes validées non soldées − règlements hors vente.
  /// TOUJOURS recalculée, jamais stockée.
  /// Échéance d'une vente : obligatoire dès qu'il reste du crédit (spec §9,
  /// décision MEDMEDBEN 2026-09-16), jamais dans le passé, interdite sinon.
  /// Échéance jugée au jour de la VENTE (`soldAt`) : une vente à crédit faite
  /// hors-ligne et synchronisée le lendemain reste valable.
  private static dueDate(
    raw: string | undefined,
    credit: number,
    soldAt: Date,
  ): Date | null {
    // Souple depuis le 2026-11-07 : une vente soldée ignore l'échéance ; un
    // crédit sans échéance (ou passée) en reçoit une à 30 jours.
    if (credit <= 0) return null;
    if (raw !== undefined && raw.length === 10 && raw >= localDate(soldAt)) {
      return parseApiDate(raw, 'dueDate');
    }
    const due = new Date(soldAt);
    due.setUTCDate(due.getUTCDate() + 30);
    return parseApiDate(localDate(due), 'dueDate');
  }

  /// Reste dû d'UN bon : total − encaissé à la vente − règlements ensuite.
  static async saleRemaining(
    db: Db | PrismaService,
    sale: { id: string; totalTtc: number; paidAmount: number },
  ): Promise<number> {
    const later = await db.customerPayment.aggregate({
      where: { saleId: sale.id },
      _sum: { amount: true },
    });
    return sale.totalTtc - sale.paidAmount - (later._sum.amount ?? 0);
  }

  /// Solde après un règlement : la dette du client, ou, pour un client de
  /// passage, le reste dû de son bon.
  static async balanceOf(
    db: Db | PrismaService,
    payment: { customerId: string | null; saleId: string | null },
  ): Promise<number> {
    if (payment.customerId) {
      return SalesService.customerDebt(db, payment.customerId);
    }
    const sale = await db.sale.findUnique({ where: { id: payment.saleId! } });
    return sale ? SalesService.saleRemaining(db, sale) : 0;
  }

  static async customerDebt(
    db: Db | PrismaService,
    customerId: string,
  ): Promise<number> {
    return (await SalesService.customerDebts(db, [customerId])).get(
      customerId,
    )!;
  }

  /// Montant EN RETARD par client : reste dû des ventes dont l'échéance est
  /// passée, plafonné par la dette totale (un acompte général vient d'abord
  /// solder le plus ancien). Calculé pour toute une page en 2 requêtes.
  static async customerOverdue(
    db: Db | PrismaService,
    customerIds: string[],
    debts: Map<string, number>,
    now = new Date(),
  ): Promise<Map<string, number>> {
    // Une échéance est enregistrée à minuit : on compare au DÉBUT du jour local,
    // sinon une vente due aujourd'hui passerait « en retard » dès 01 h à Alger.
    const startOfToday = parseApiDate(localDate(now), 'dueDate');
    const [sales, payments] = await Promise.all([
      db.sale.groupBy({
        by: ['customerId'],
        where: {
          customerId: { in: customerIds },
          status: 'VALIDEE',
          dueDate: { lt: startOfToday },
        },
        _sum: { totalTtc: true, paidAmount: true },
      }),
      db.customerPayment.groupBy({
        by: ['customerId'],
        where: {
          customerId: { in: customerIds },
          sale: { status: 'VALIDEE', dueDate: { lt: startOfToday } },
        },
        _sum: { amount: true },
      }),
    ]);
    const overdue = new Map(customerIds.map((id) => [id, 0]));
    for (const row of sales) {
      overdue.set(
        row.customerId!,
        (row._sum.totalTtc ?? 0) - (row._sum.paidAmount ?? 0),
      );
    }
    for (const row of payments) {
      overdue.set(
        row.customerId!,
        (overdue.get(row.customerId!) ?? 0) - (row._sum.amount ?? 0),
      );
    }
    for (const [id, amount] of overdue) {
      overdue.set(id, Math.max(0, Math.min(amount, debts.get(id) ?? 0)));
    }
    return overdue;
  }

  /// Compte de chaque client d'une PAGE, en 2 requêtes (jamais une par
  /// client) : total acheté (ventes validées, TTC) et reste dû = acheté −
  /// encaissé à la vente − règlements ultérieurs. Une seule règle pour la
  /// dette, le plafond de crédit et la fiche client.
  static async customerAccounts(
    db: Db | PrismaService,
    customerIds: string[],
  ): Promise<Map<string, { purchased: number; balance: number }>> {
    const [sales, payments] = await Promise.all([
      db.sale.groupBy({
        by: ['customerId'],
        where: { customerId: { in: customerIds }, status: 'VALIDEE' },
        _sum: { totalTtc: true, paidAmount: true },
      }),
      db.customerPayment.groupBy({
        by: ['customerId'],
        where: { customerId: { in: customerIds } },
        _sum: { amount: true },
      }),
    ]);
    const accounts = new Map(
      customerIds.map((id) => [id, { purchased: 0, balance: 0 }]),
    );
    for (const row of sales) {
      const account = accounts.get(row.customerId!)!;
      account.purchased += row._sum.totalTtc ?? 0;
      account.balance += (row._sum.totalTtc ?? 0) - (row._sum.paidAmount ?? 0);
    }
    for (const row of payments) {
      accounts.get(row.customerId!)!.balance -= row._sum.amount ?? 0;
    }
    return accounts;
  }

  /// Reste dû de chaque client d'une page (voir `customerAccounts`).
  static async customerDebts(
    db: Db | PrismaService,
    customerIds: string[],
  ): Promise<Map<string, number>> {
    return SalesService.balances(
      await SalesService.customerAccounts(db, customerIds),
    );
  }

  static balances(
    accounts: Map<string, { balance: number }>,
  ): Map<string, number> {
    return new Map([...accounts].map(([id, a]) => [id, a.balance]));
  }

  /// Prix d'un panier — vente ou devis, UNE seule règle (règle 13) : tarif du
  /// client s'il est encore actif, sinon le tarif par défaut ; prix saisi
  /// jamais sous le plancher ; remise seulement si `canDiscount`.
  static async priceCart(
    tx: Db,
    customer: { priceTierId: string | null } | null,
    cart: CreateSaleDto['lines'],
    canDiscount: boolean,
    trustDevicePrice = false,
    /// Remise sur toute la facture (centimes HT), répartie sur les lignes.
    globalDiscount = 0,
  ) {
    const customerTier = customer?.priceTierId
      ? await tx.priceTier.findFirst({
          where: { id: customer.priceTierId, isActive: true },
        })
      : null;
    const tier =
      customerTier ??
      (await tx.priceTier.findFirst({
        where: { isDefault: true, isActive: true },
      }));
    if (!tier) {
      throw new BusinessException(
        ErrorCode.PRICE_NOT_DEFINED,
        'Aucun tarif par défaut : l’administrateur doit en définir un',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const priced = [];
    for (const line of cart) {
      priced.push(
        await SalesService.priceLine(
          tx,
          line,
          tier.id,
          canDiscount,
          trustDevicePrice,
        ),
      );
    }
    if (globalDiscount > 0) SalesService.spreadDiscount(priced, globalDiscount);
    // Le plancher ne sert qu'au calcul : il n'est pas une colonne.
    const lines = priced.map(({ floorHt: _floor, ...line }) => line);
    const totalHt = lines.reduce((sum, l) => sum + l.lineTotalHt, 0);
    const totalTax = lines.reduce((sum, l) => sum + l.lineTaxAmount, 0);
    const totalTtc = totalHt + totalTax;
    // Colonnes Int : un total démesuré est une saisie invalide, pas une 500.
    if (totalTtc > MAX_MONEY || lines.some((l) => l.lineTotalTtc > MAX_MONEY)) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Montant trop élevé',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    return { lines, totalHt, totalTax, totalTtc };
  }

  /// Répartit une remise sur toute la facture entre les lignes, au prorata de
  /// ce que chacune peut perdre AVANT son plancher (coût d'achat × quantité) :
  /// aucune ligne ne passe sous le coût (règle 13). Centimes entiers, le reste
  /// va aux lignes qui ont le plus de marge.
  static spreadDiscount(
    lines: {
      discountAmount: number;
      lineTotalHt: number;
      lineTaxAmount: number;
      lineTotalTtc: number;
      taxRate: Prisma.Decimal;
      floorHt: number;
    }[],
    discount: number,
  ): void {
    // Remise LIBRE (décision du 2026-11-07) : répartie au prorata du montant
    // des lignes ; seule limite, le total (une ligne ne passe pas sous 0).
    // Le plancher (coût) n'est plus qu'un avertissement, à la caisse.
    const room = lines.map((l) => Math.max(0, l.lineTotalHt));
    const totalRoom = room.reduce((sum, r) => sum + r, 0);
    if (discount > totalRoom) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `Remise supérieure au total (${formatDA(totalRoom)})`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const shares = room.map((r) =>
      Number((BigInt(discount) * BigInt(r)) / BigInt(totalRoom)),
    );
    let rest = discount - shares.reduce((sum, s) => sum + s, 0);
    const byRoom = room
      .map((r, i) => ({ r, i }))
      .sort((a, b) => b.r - a.r || a.i - b.i);
    while (rest > 0) {
      for (const { i } of byRoom) {
        if (rest === 0) break;
        if (shares[i] < room[i]) {
          shares[i] += 1;
          rest -= 1;
        }
      }
    }
    lines.forEach((line, i) => {
      line.discountAmount += shares[i];
      line.lineTotalHt -= shares[i];
      line.lineTaxAmount = taxAmount(line.lineTotalHt, line.taxRate);
      line.lineTotalTtc = line.lineTotalHt + line.lineTaxAmount;
    });
  }

  /// Profit et marge : ADMIN seul (décision MEDMEDBEN du 2026-12-19, qui
  /// remplace celle du 2026-10-12). Retiré de la RÉPONSE, pas seulement de
  /// l'écran ; le coût d'achat des lignes reste (`cost.read`, plancher du prix).
  static forViewer(sale: SaleDto, user: AuthenticatedUser): SaleDto {
    return user.roles.includes(RoleCode.ADMIN)
      ? sale
      : { ...sale, profitHt: null };
  }

  /// Profit HT d'une vente : Σ (net HT − coût figé × quantité) des lignes au
  /// coût connu ; `null` si aucune n'en a (ventes d'avant le 2026-10-12).
  static profitOf(
    lines: {
      lineTotalHt: number;
      costHt: number | null;
      quantity: Prisma.Decimal;
    }[],
  ): number | null {
    const known = lines.filter((l) => l.costHt !== null);
    if (known.length === 0) return null;
    return known.reduce(
      (sum, l) =>
        sum +
        l.lineTotalHt -
        roundMoney(new Prisma.Decimal(l.costHt!).mul(l.quantity)),
      0,
    );
  }

  private static async priceLine(
    tx: Db,
    line: CreateSaleDto['lines'][number],
    priceTierId: string,
    canDiscount: boolean,
    trustDevicePrice: boolean,
  ) {
    const quantity = parseQuantity(line.quantity, 'lines.quantity');
    if (quantity.lessThanOrEqualTo(0)) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Quantité vendue strictement positive',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const product = await tx.product.findUnique({
      where: { id: line.productId },
      // TOUS les tarifs : le plancher sans coût connu est le plus bas d'entre eux.
      include: { prices: true },
    });
    if (!product?.isActive) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `Produit introuvable ou désactivé : ${line.productId}`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    // Prix APPLIQUÉ : celui saisi par le vendeur, sinon celui du tarif
    // (décision MEDMEDBEN 2026-09-22). Le tarif reste tracé sur la ligne.
    const tariffPriceHt =
      product.prices.find((p) => p.priceTierId === priceTierId)?.priceHt ??
      null;
    const unitPriceHt = line.unitPriceHt ?? tariffPriceHt;
    // Plancher : le dernier prix d'achat (règle 5 : jamais de vente à perte) ;
    // sans coût connu (jamais réceptionné, ou reçu gratuit), le plus bas des
    // tarifs du produit — sinon rien n'empêcherait de vendre à 0.
    const cost =
      product.lastPurchasePriceHt !== null && product.lastPurchasePriceHt > 0
        ? product.lastPurchasePriceHt
        : null;
    const lowestTariff = product.prices.length
      ? Math.min(...product.prices.map((p) => p.priceHt))
      : null;
    // Plancher : un simple repère (avertissement à la caisse) depuis le
    // 2026-11-07 — sans coût ni tarif, 0.
    const floor = cost ?? lowestTariff ?? 0;
    // Aucun prix du tout (ni saisi, ni tarif) : la vente n'a pas de montant.
    if (unitPriceHt === null) {
      throw new BusinessException(
        ErrorCode.PRICE_NOT_DEFINED,
        product.prices.length > 0
          ? `« ${product.name} » n’a pas de prix dans le tarif appliqué : ` +
              'l’administrateur doit le renseigner (Catalogue, fiche produit)'
          : `« ${product.name} » n’a pas de prix de vente : l’administrateur doit le définir`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    // En ligne, un prix NON modifié par le vendeur doit être le tarif courant :
    // un catalogue local en retard ne fait pas vendre à l'ancien prix. Hors
    // ligne, le prix vu par le client fait foi (décision 2026-09-22).
    // Prix vu par le client = prix vendu (plus de refus « tarif changé »),
    // même sous le coût d'achat : la caisse avertit, la vente passe ; la
    // remise est permise à tout vendeur (décision MEDMEDBEN du 2026-11-07).
    void trustDevicePrice;
    void canDiscount;
    const discount = line.discountAmount ?? 0;
    const grossHt = roundMoney(new Prisma.Decimal(unitPriceHt).mul(quantity));
    if (discount > grossHt) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `Remise supérieure au montant de la ligne « ${product.name} »`,
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const taxRate = NO_TAX;
    const lineTotalHt = grossHt - discount;
    const lineTaxAmount = taxAmount(lineTotalHt, taxRate);
    return {
      productId: product.id,
      priceTierId,
      quantity,
      unitPriceHt,
      tariffPriceHt,
      taxRate,
      discountAmount: discount,
      lineTotalHt,
      lineTaxAmount,
      lineTotalTtc: lineTotalHt + lineTaxAmount,
      // Coût figé à la vente : le profit reste juste si le prix d'achat change.
      costHt: cost,
      floorHt: roundMoney(new Prisma.Decimal(floor).mul(quantity)),
    };
  }

  private static async lockCustomer(tx: Db, id: string) {
    // Verrou : deux ventes à crédit simultanées ne dépassent pas le plafond.
    await tx.$queryRaw`SELECT "id" FROM "Customer" WHERE "id" = ${id}::uuid FOR UPDATE`;
    const customer = await tx.customer.findUnique({ where: { id } });
    if (!customer?.isActive) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Client introuvable ou inactif',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    return customer;
  }

  private static async lockSale(
    tx: Db,
    id: string,
  ): Promise<SaleWithLines | null> {
    await tx.$queryRaw`SELECT "id" FROM "Sale" WHERE "id" = ${id}::uuid FOR UPDATE`;
    return tx.sale.findUnique({ where: { id }, include: SALE_INCLUDE });
  }

  private static assertCanSee(
    sale: Sale | null,
    user: AuthenticatedUser,
  ): void {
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
  }

  private async toDto(
    db: Db | PrismaService,
    sale: SaleWithLines,
  ): Promise<SaleDto> {
    const [later, returned] = await Promise.all([
      db.customerPayment.aggregate({
        where: { saleId: sale.id },
        _sum: { amount: true },
      }),
      db.saleReturn.aggregate({
        where: { saleId: sale.id, cancelledAt: null },
        _sum: { totalTtc: true },
      }),
    ]);
    return SalesService.toDtoWith(
      sale,
      later._sum.amount ?? 0,
      returned._sum.totalTtc ?? 0,
    );
  }

  private static toDtoWith(
    sale: SaleWithLines,
    paidLater: number,
    returnedTtc = 0,
  ): SaleDto {
    return {
      id: sale.id,
      number: sale.number,
      invoiceNumber: sale.invoiceNumber,
      invoicedAt: sale.invoicedAt,
      type: sale.type as SaleTypeDto,
      status: sale.status,
      customerId: sale.customerId,
      customerName: sale.customer?.name ?? null,
      userId: sale.userId,
      sellerName: sale.user.fullName,
      cashSessionId: sale.cashSessionId,
      totalHt: sale.totalHt,
      totalTax: sale.totalTax,
      totalTtc: sale.totalTtc,
      paidAmount: sale.paidAmount,
      receivedAmount: sale.receivedAmount,
      discountAmount: sale.discountAmount,
      profitHt: SalesService.profitOf(sale.lines),
      remainingAmount:
        sale.status === 'ANNULEE'
          ? 0
          : sale.totalTtc - sale.paidAmount - paidLater,
      lines: sale.lines.map((line) => ({
        id: line.id,
        productId: line.productId,
        quantity: formatQuantity(line.quantity),
        unitPriceHt: line.unitPriceHt,
        tariffPriceHt: line.tariffPriceHt,
        priceTierId: line.priceTierId,
        taxRate: line.taxRate.toFixed(2),
        discountAmount: line.discountAmount,
        lineTotalHt: line.lineTotalHt,
        lineTaxAmount: line.lineTaxAmount,
        lineTotalTtc: line.lineTotalTtc,
        costHt: line.costHt,
      })),
      soldAt: sale.soldAt,
      dueDate: sale.dueDate,
      cancelledAt: sale.cancelledAt,
      returnedTtc,
      // Montant du bon LE JOUR DE LA VENTE : sans les modifications, qui
      // comptent à leur propre jour (2026-12-30).
      originalTotalTtc:
        sale.totalTtc -
        sale.edits.reduce((sum, e) => sum + e.totalTtcDelta, 0),
      editCount: sale.edits.length,
      exchangeReturnId:
        sale.exchangeReturn && !sale.exchangeReturn.cancelledAt
          ? sale.exchangeReturn.id
          : null,
      editedAt: sale.editedAt,
      editableUntil: new Date(sale.soldAt.getTime() + SALE_EDIT_WINDOW_MS),
    };
  }
}
