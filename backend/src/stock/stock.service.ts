import { randomUUID } from 'node:crypto';
import { HttpStatus, Injectable } from '@nestjs/common';
import { ActorContext, writeAudit } from '../audit/audit-writer';
import { AuthenticatedUser } from '../common/auth.decorators';
import { BusinessException } from '../common/business.exception';
import { parseSort } from '../common/dto/pagination.dto';
import { parseApiDate } from '../common/api-date';
import { ErrorCode } from '../common/error-codes';
import { PERMISSIONS } from '../common/permissions';
import { formatQuantity, parseQuantity } from '../common/quantity';
import {
  Prisma,
  Stock,
  StockLossDeclaration,
  StockMovement,
} from '../generated/prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  DeclareLossDto,
  LossQueryDto,
  ManualEntryDto,
  MovementExportQueryDto,
  MovementQueryDto,
  RejectLossDto,
  StockListDto,
  StockLossDto,
  StockLossListDto,
  StockLossStatusDto,
  StockMovementDto,
  StockMovementListDto,
  StockMovementTypeDto,
  StockExportQueryDto,
  StockQueryDto,
} from './dto/stock.dto';
import {
  collectAll,
  ExportDocument,
  periodLabel,
  periodSlug,
  section,
} from '../common/export/export';
import { loadExportNames } from '../common/export/export-names';
import { label } from '../common/export/labels';
import { StockLedgerService } from './stock-ledger.service';

type Db = Prisma.TransactionClient;
type Viewer = Pick<AuthenticatedUser, 'id' | 'permissions'>;

@Injectable()
export class StockService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: StockLedgerService,
  ) {}

  /// Export du stock (spec §8quinquies) : les lignes de `findStock`, donc les
  /// MÊMES emplacements visibles (le dépôt exige `stock.read.warehouse`).
  async exportStock(
    query: StockExportQueryDto,
    viewer: Viewer,
  ): Promise<ExportDocument> {
    const rows = await collectAll((page, limit) =>
      this.findStock({ ...query, page, limit }, viewer),
    );
    const names = await loadExportNames(this.prisma, {
      products: rows.map((r) => r.productId),
      locations: rows.map((r) => r.locationId),
    });
    return {
      title: 'Stock',
      subtitle: `${rows.length} ligne(s) produit × emplacement`,
      filename: 'stock',
      sections: [
        section({
          columns: [
            { header: 'Référence', value: (r) => names.sku(r.productId) },
            { header: 'Produit', value: (r) => names.product(r.productId) },
            { header: 'Unité', value: (r) => names.unit(r.productId) },
            {
              header: 'Emplacement',
              value: (r) => names.location(r.locationId),
            },
            { header: 'Quantité', kind: 'quantity', value: (r) => r.quantity },
            {
              header: 'Réservé',
              kind: 'quantity',
              value: (r) => r.reservedQuantity,
            },
            {
              header: 'Disponible',
              kind: 'quantity',
              value: (r) => r.availableQuantity,
            },
            { header: 'Mis à jour', kind: 'date', value: (r) => r.updatedAt },
          ],
          rows,
        }),
      ],
    };
  }

  /// Export du journal des mouvements : les lignes de `findMovements`, mêmes
  /// filtres (période en instants ISO, `to` exclu, comme la liste) et mêmes
  /// emplacements visibles.
  async exportMovements(
    query: MovementExportQueryDto,
    viewer: Viewer,
  ): Promise<ExportDocument> {
    const rows = await collectAll((page, limit) =>
      this.findMovements({ ...query, page, limit }, viewer),
    );
    const names = await loadExportNames(this.prisma, {
      products: rows.map((m) => m.productId),
      locations: rows.map((m) => m.locationId),
      users: rows.map((m) => m.userId),
    });
    return {
      title: 'Mouvements de stock',
      // La liste prend des INSTANTS (`to` exclu) : le fichier dit lesquels.
      subtitle: `${rows.length} mouvement(s) ${periodLabel(query.from, query.to)} · journal immuable, source de vérité du stock`,
      filename: `mouvements${periodSlug(query.from?.slice(0, 10), query.to?.slice(0, 10))}`,
      sections: [
        section({
          columns: [
            { header: 'Date', kind: 'date', value: (m) => m.createdAt },
            { header: 'Type', value: (m) => label(m.type) },
            { header: 'Référence', value: (m) => names.sku(m.productId) },
            { header: 'Produit', value: (m) => names.product(m.productId) },
            {
              header: 'Emplacement',
              value: (m) => names.location(m.locationId),
            },
            { header: 'Quantité', kind: 'quantity', value: (m) => m.quantity },
            { header: 'Unité', value: (m) => names.unit(m.productId) },
            { header: 'Opération', value: (m) => label(m.operationType) },
            { header: 'Par', value: (m) => names.user(m.userId) },
            { header: 'Commentaire', value: (m) => m.comment },
          ],
          rows,
        }),
      ],
    };
  }

  /// Vendu net par produit : lignes des ventes VALIDÉES moins les retours.
  async soldTotals(): Promise<Record<string, string>> {
    const [sold, returned] = await Promise.all([
      this.prisma.saleLine.groupBy({
        by: ['productId'],
        where: { sale: { status: 'VALIDEE' } },
        _sum: { quantity: true },
      }),
      this.prisma.saleReturnLine.groupBy({
        by: ['productId'],
        // Retour annulé : l'article est ressorti, il ne compte plus.
        where: { saleReturn: { cancelledAt: null } },
        _sum: { quantity: true },
      }),
    ]);
    const back = new Map(
      returned.map((r) => [
        r.productId,
        r._sum.quantity ?? new Prisma.Decimal(0),
      ]),
    );
    const totals: Record<string, string> = {};
    for (const row of sold) {
      const net = (row._sum.quantity ?? new Prisma.Decimal(0)).minus(
        back.get(row.productId) ?? 0,
      );
      totals[row.productId] = formatQuantity(net);
    }
    return totals;
  }

  /// Stock par produit × emplacement. Le stock du dépôt (tout ce qui n'est pas le
  /// MAGASIN) exige en plus `stock.read.warehouse` (docs/permissions.md).
  async findStock(query: StockQueryDto, viewer: Viewer): Promise<StockListDto> {
    const where: Prisma.StockWhereInput = {
      ...(query.productId && { productId: query.productId }),
      ...(query.locationId && { locationId: query.locationId }),
      ...StockService.visibleLocations(viewer),
    };
    const orderBy = parseSort(query.sort, ['updatedAt'] as const, {
      updatedAt: 'desc',
    });
    const [rows, total] = await Promise.all([
      this.prisma.stock.findMany({
        where,
        include: { location: { select: { type: true } } },
        skip: (query.page - 1) * query.limit,
        take: query.limit,
        orderBy: [orderBy, { id: 'asc' }],
      }),
      this.prisma.stock.count({ where }),
    ]);
    return {
      data: rows.map((row) => StockService.stockToDto(row, row.location.type)),
      meta: { page: query.page, limit: query.limit, total },
    };
  }

  /// Journal immuable des mouvements, le plus récent d'abord.
  async findMovements(
    query: MovementQueryDto,
    viewer: Viewer,
  ): Promise<StockMovementListDto> {
    const where: Prisma.StockMovementWhereInput = {
      ...(query.productId && { productId: query.productId }),
      ...(query.locationId && { locationId: query.locationId }),
      ...(query.type && { type: query.type }),
      ...((query.from || query.to) && {
        createdAt: {
          ...(query.from && {
            gte: parseApiDate(query.from, 'from'),
          }),
          ...(query.to && { lt: parseApiDate(query.to, 'to') }),
        },
      }),
      ...StockService.visibleLocations(viewer),
    };
    const [rows, total] = await Promise.all([
      this.prisma.stockMovement.findMany({
        where,
        include: { user: { select: { fullName: true } } },
        skip: (query.page - 1) * query.limit,
        take: query.limit,
        orderBy: [
          parseSort(query.sort, ['createdAt'] as const, { createdAt: 'desc' }),
          { id: 'desc' },
        ],
      }),
      this.prisma.stockMovement.count({ where }),
    ]);
    // Le détail d'une perte (constat libre, déclarant) relève de `stock.loss` :
    // le vendeur voit le mouvement dans le journal, pas qui l'a déclaré ni pourquoi.
    const seesLossDetail = viewer.permissions.includes(PERMISSIONS.STOCK_LOSS);
    return {
      data: rows.map((row) => {
        const movement = {
          ...StockService.movementToDto(row),
          userName: row.user?.fullName ?? null,
        };
        return movement.type === StockMovementTypeDto.PERTE_CASSE &&
          !seesLossDetail
          ? {
              ...movement,
              comment: null,
              userId: null,
              userName: null,
              operationId: null,
            }
          : movement;
      }),
      meta: { page: query.page, limit: query.limit, total },
    };
  }

  async findLosses(query: LossQueryDto): Promise<StockLossListDto> {
    const where: Prisma.StockLossDeclarationWhereInput = {
      ...(query.status && { status: query.status }),
    };
    const [rows, total] = await Promise.all([
      this.prisma.stockLossDeclaration.findMany({
        where,
        skip: (query.page - 1) * query.limit,
        take: query.limit,
        orderBy: [
          parseSort(query.sort, ['createdAt'] as const, { createdAt: 'desc' }),
          { id: 'desc' },
        ],
      }),
      this.prisma.stockLossDeclaration.count({ where }),
    ]);
    return {
      data: rows.map(StockService.lossToDto),
      meta: { page: query.page, limit: query.limit, total },
    };
  }

  /// Déclaration en ligne : sa propre transaction, audit compris.
  /// Entrée de stock manuelle (décision MEDMEDBEN du 2026-10-13) : un
  /// mouvement ENTREE_MANUELLE, auteur et motif gardés, audité — sans achat.
  /// Idempotente : renvoyée avec le même `id`, elle rend le premier mouvement.
  async addManualEntry(
    dto: ManualEntryDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<StockMovementDto> {
    const quantity = parseQuantity(dto.quantity);
    if (quantity.lessThanOrEqualTo(0)) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'La quantité ajoutée doit être strictement positive',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    return this.prisma.$transaction(async (tx) => {
      if (dto.id) {
        const done = await tx.stockMovement.findFirst({
          where: {
            operationType: 'MANUAL',
            operationId: dto.id,
            type: 'ENTREE_MANUELLE',
          },
        });
        if (done) {
          if (done.userId !== user.id) {
            throw new BusinessException(
              ErrorCode.CONFLICT,
              'Identifiant déjà utilisé',
              HttpStatus.CONFLICT,
            );
          }
          return StockService.movementToDto(done);
        }
      }
      const location = await tx.location.findUnique({
        where: { id: dto.locationId },
        select: { isActive: true, type: true },
      });
      if (
        !location?.isActive ||
        (location.type !== 'MAGASIN' && location.type !== 'DEPOT')
      ) {
        throw new BusinessException(
          ErrorCode.VALIDATION_FAILED,
          'Une entrée de stock se fait au magasin ou au dépôt',
          HttpStatus.UNPROCESSABLE_ENTITY,
        );
      }
      const operationId = dto.id ?? randomUUID();
      const applied = await this.ledger.applyMovement(tx, {
        productId: dto.productId,
        locationId: dto.locationId,
        quantity,
        type: 'ENTREE_MANUELLE',
        operationType: 'MANUAL',
        operationId,
        userId: user.id,
        comment: dto.comment,
      });
      await writeAudit(tx, actor, {
        action: 'CREATE',
        entityType: 'StockMovement',
        entityId: applied.movementId,
        newValue: {
          type: 'ENTREE_MANUELLE',
          productId: dto.productId,
          locationId: dto.locationId,
          quantity: formatQuantity(quantity),
          quantityAfter: applied.quantityAfter,
          comment: dto.comment,
        },
      });
      const movement = await tx.stockMovement.findUniqueOrThrow({
        where: { id: applied.movementId },
      });
      return StockService.movementToDto(movement);
    });
  }

  async declareLoss(
    dto: DeclareLossDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<StockLossDto> {
    // Renvoi du MÊME formulaire (réponse perdue après le commit) : on rend la
    // déclaration existante au lieu d'en créer une seconde — une perte ne doit
    // jamais être retirée deux fois du stock. L'id est généré par le client.
    if (dto.id) {
      const existing = await this.prisma.stockLossDeclaration.findUnique({
        where: { id: dto.id },
      });
      if (existing?.declaredById === user.id) {
        return StockService.lossToDto(existing);
      }
    }
    return this.prisma.$transaction(async (tx) => {
      const loss = await this.declareLossInTx(tx, dto, user);
      // Même action qu'hors-ligne (handler de sync) : la déclaration est CRÉÉE ;
      // son application éventuelle est tracée par le mouvement du journal.
      await writeAudit(tx, actor, {
        action: 'CREATE',
        entityType: 'StockLossDeclaration',
        entityId: loss.id,
        newValue: StockService.lossAudit(loss),
      });
      return loss;
    });
  }

  /// Cœur partagé par la route en ligne ET le handler de sync (même règle des
  /// deux côtés) : la perte est APPLIQUÉE tout de suite, quel que soit le
  /// compte (décision MEDMEDBEN du 2026-11-07 ; avant : en attente de
  /// validation par l'administrateur pour un magasinier).
  async declareLossInTx(
    tx: Db,
    dto: DeclareLossDto,
    user: Pick<AuthenticatedUser, 'id' | 'permissions'>,
  ): Promise<StockLossDto> {
    const quantity = parseQuantity(dto.quantity);
    if (quantity.lessThanOrEqualTo(0)) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'La quantité perdue doit être strictement positive',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    const product = await tx.product.findUnique({
      where: { id: dto.productId },
      select: { isActive: true },
    });
    const location = await tx.location.findUnique({
      where: { id: dto.locationId },
      select: { isActive: true, type: true },
    });
    if (!product?.isActive || !location?.isActive) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Produit ou emplacement introuvable ou inactif',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }
    // Le stock vit au MAGASIN et au DEPOT : une position (EMPLACEMENT) ou le
    // TRANSIT ne portent pas de projection propre à déclarer en perte.
    if (location.type !== 'MAGASIN' && location.type !== 'DEPOT') {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Une perte se déclare au magasin ou au dépôt',
        HttpStatus.UNPROCESSABLE_ENTITY,
      );
    }

    const created = await tx.stockLossDeclaration.create({
      data: {
        id: dto.id,
        productId: dto.productId,
        locationId: dto.locationId,
        quantity,
        comment: dto.comment ?? null,
        declaredById: user.id,
      },
    });
    // Plus d'attente de validation (décision MEDMEDBEN du 2026-11-07) : la
    // perte sort du stock tout de suite, tracée (auteur, mouvement, audit).
    return this.applyLoss(tx, created, user.id, null);
  }

  async validateLoss(
    id: string,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<StockLossDto> {
    return this.prisma.$transaction(async (tx) => {
      const pending = await StockService.claimPending(tx, id);
      const loss = await this.applyLoss(tx, pending, user.id, null);
      await writeAudit(tx, actor, {
        action: 'VALIDATE',
        entityType: 'StockLossDeclaration',
        entityId: id,
        oldValue: StockService.lossAudit(StockService.lossToDto(pending)),
        newValue: StockService.lossAudit(loss),
      });
      return loss;
    });
  }

  async rejectLoss(
    id: string,
    dto: RejectLossDto,
    user: AuthenticatedUser,
    actor: ActorContext,
  ): Promise<StockLossDto> {
    return this.prisma.$transaction(async (tx) => {
      const pending = await StockService.claimPending(tx, id);
      const rejected = await tx.stockLossDeclaration.update({
        where: { id },
        data: {
          status: 'REFUSEE',
          decidedById: user.id,
          decidedAt: new Date(),
          decisionNote: dto.note ?? null,
        },
      });
      const loss = StockService.lossToDto(rejected);
      await writeAudit(tx, actor, {
        action: 'CANCEL',
        entityType: 'StockLossDeclaration',
        entityId: id,
        oldValue: StockService.lossAudit(StockService.lossToDto(pending)),
        newValue: StockService.lossAudit(loss),
      });
      return loss;
    });
  }

  /// Verrouille une déclaration EN ATTENTE : deux admins qui valident en même
  /// temps n'appliquent pas deux fois la perte.
  private static async claimPending(
    tx: Db,
    id: string,
  ): Promise<StockLossDeclaration> {
    const [locked] = await tx.$queryRaw<{ id: string }[]>`
      SELECT "id" FROM "StockLossDeclaration" WHERE "id" = ${id}::uuid FOR UPDATE`;
    const loss = locked
      ? await tx.stockLossDeclaration.findUnique({ where: { id } })
      : null;
    if (!loss) {
      throw new BusinessException(
        ErrorCode.NOT_FOUND,
        'Déclaration de perte introuvable',
        HttpStatus.NOT_FOUND,
      );
    }
    if (loss.status !== 'EN_ATTENTE') {
      throw new BusinessException(
        ErrorCode.INVALID_STATE_TRANSITION,
        'Cette déclaration a déjà été traitée',
        HttpStatus.CONFLICT,
      );
    }
    return loss;
  }

  /// Applique la perte : mouvement négatif + projection (anti-stock-négatif par
  /// le journal), puis la déclaration passe VALIDEE — tout dans `tx`.
  private async applyLoss(
    tx: Db,
    loss: StockLossDeclaration,
    deciderId: string,
    note: string | null,
  ): Promise<StockLossDto> {
    const applied = await this.ledger.applyMovement(tx, {
      productId: loss.productId,
      locationId: loss.locationId,
      quantity: loss.quantity.negated(),
      type: StockMovementTypeDto.PERTE_CASSE,
      operationType: 'MANUAL',
      operationId: loss.id,
      userId: loss.declaredById,
      comment: loss.comment,
    });
    const validated = await tx.stockLossDeclaration.update({
      where: { id: loss.id },
      data: {
        status: 'VALIDEE',
        decidedById: deciderId,
        decidedAt: new Date(),
        decisionNote: note,
        movementId: applied.movementId,
      },
    });
    return StockService.lossToDto(validated);
  }

  static visibleLocations(viewer: Pick<Viewer, 'permissions'>) {
    return viewer.permissions.includes(PERMISSIONS.STOCK_READ_WAREHOUSE)
      ? {}
      : { location: { type: 'MAGASIN' as const } };
  }

  /// `locationType` : le client lit « stock au magasin / au dépôt » par TYPE,
  /// sans dépendre des emplacements de son cache (2026-11-13 : un id périmé y
  /// faisait afficher « Rupture » partout en Vente).
  static stockToDto(stock: Stock, locationType?: string) {
    return {
      productId: stock.productId,
      locationId: stock.locationId,
      ...(locationType && { locationType }),
      quantity: formatQuantity(stock.quantity),
      reservedQuantity: formatQuantity(stock.reservedQuantity),
      inTransitQuantity: formatQuantity(stock.inTransitQuantity),
      availableQuantity: formatQuantity(
        stock.quantity.minus(stock.reservedQuantity),
      ),
      updatedAt: stock.updatedAt,
    };
  }

  static movementToDto(movement: StockMovement): StockMovementDto {
    return {
      id: movement.id,
      productId: movement.productId,
      locationId: movement.locationId,
      quantity: formatQuantity(movement.quantity),
      type: movement.type as StockMovementTypeDto,
      operationType: movement.operationType,
      operationId: movement.operationId,
      userId: movement.userId,
      comment: movement.comment,
      createdAt: movement.createdAt,
    };
  }

  static lossToDto(loss: StockLossDeclaration): StockLossDto {
    return {
      id: loss.id,
      productId: loss.productId,
      locationId: loss.locationId,
      quantity: formatQuantity(loss.quantity),
      comment: loss.comment,
      status: loss.status as StockLossStatusDto,
      declaredById: loss.declaredById,
      decidedById: loss.decidedById,
      decidedAt: loss.decidedAt,
      decisionNote: loss.decisionNote,
      movementId: loss.movementId,
      createdAt: loss.createdAt,
    };
  }

  static lossAudit(loss: StockLossDto): Prisma.InputJsonObject {
    return {
      productId: loss.productId,
      locationId: loss.locationId,
      quantity: loss.quantity,
      status: loss.status,
      comment: loss.comment,
      decisionNote: loss.decisionNote,
      movementId: loss.movementId,
    };
  }
}
