import { HttpStatus, Injectable } from '@nestjs/common';
import { parseApiDate } from '../common/api-date';
import { BusinessException } from '../common/business.exception';
import { localDate, localDayRange } from '../common/document-number';
import { ErrorCode } from '../common/error-codes';
import { formatQuantity } from '../common/quantity';
import {
  isLowStock,
  isOutOfStock,
  STOCK_BEARING_LOCATIONS,
} from '../common/replenishment';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  PurchasesReportDto,
  ReportPeriodDto,
  ReportPeriodQueryDto,
  SalesReportDto,
  StockReportDto,
} from './dto/business-report.dto';

const DAY_MS = 24 * 60 * 60 * 1000;

/// Un rapport sur plus de deux ans balaierait un historique que ce magasin n'a
/// pas, pour un écran que personne ne lit. La borne protège aussi la base.
const MAX_PERIOD_DAYS = 730;

interface Period {
  from: Date;
  /// Borne HAUTE EXCLUSIVE : `to` inclus côté utilisateur = lendemain à 0 h.
  toExclusive: Date;
  dto: ReportPeriodDto;
}

@Injectable()
export class BusinessReportService {
  constructor(private readonly prisma: PrismaService) {}

  /// CA HT par jour, net des retours du jour (un jour sans vente mais avec un
  /// retour apparaît, négatif).
  private static netByDay(
    sales: { day: string; count: bigint; revenue: bigint }[],
    returns: { day: string; revenue: bigint }[],
    edits: { day: string; revenue: bigint }[] = [],
  ) {
    const days = new Map(
      sales.map((r) => [
        r.day,
        { date: r.day, count: Number(r.count), revenueHt: Number(r.revenue) },
      ]),
    );
    for (const r of returns) {
      const day = days.get(r.day) ?? { date: r.day, count: 0, revenueHt: 0 };
      day.revenueHt -= Number(r.revenue);
      days.set(r.day, day);
    }
    // Modifications de bon : écart signé, déjà rangé au bon jour.
    for (const r of edits) {
      const day = days.get(r.day) ?? { date: r.day, count: 0, revenueHt: 0 };
      day.revenueHt += Number(r.revenue);
      days.set(r.day, day);
    }
    return [...days.values()].sort((a, b) => a.date.localeCompare(b.date));
  }

  /// Rapport des ventes sur une période (spec §21).
  ///
  /// Uniquement les ventes **VALIDÉES** : une vente annulée n'est pas du chiffre
  /// d'affaires, et un brouillon n'en est pas encore. Les RETOURS client de la
  /// période (P1 bis n°21l, datés du jour du retour) sont déduits : CA, TVA,
  /// quantités, coût et marge sont NETS ; leur montant est rendu à part.
  async sales(query: ReportPeriodQueryDto): Promise<SalesReportDto> {
    const period = BusinessReportService.period(query);
    const where = {
      status: 'VALIDEE' as const,
      soldAt: { gte: period.from, lt: period.toExclusive },
    };

    const returned = BusinessReportService.returnsWhere({
      gte: period.from,
      lt: period.toExclusive,
    });
    const range = { gte: period.from, lt: period.toExclusive };
    const [{ totals, byCategory }, returnByDay, byDay, editByDay] =
      await Promise.all([
      BusinessReportService.salesTotals(
        this.prisma,
        where,
        returned,
        BusinessReportService.editsWhere(range),
      ),
      this.prisma.$queryRaw<{ day: string; revenue: bigint }[]>`
        SELECT to_char(("revenueAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Africa/Algiers', 'YYYY-MM-DD') AS "day",
               COALESCE(SUM("totalHt"), 0) AS "revenue"
        FROM "SaleReturn" r
        WHERE "revenueAt" >= ${period.from}
          AND "revenueAt" < ${period.toExclusive}
          AND r."cancelledAt" IS NULL
          AND (r."saleId" IS NULL OR EXISTS (SELECT 1 FROM "Sale" s WHERE s."id" = r."saleId" AND s."status"::text = 'VALIDEE'))
        GROUP BY 1
      `,
      // `soldAt` est un TIMESTAMP SANS fuseau qui contient de l'UTC : il faut
      // d'abord le déclarer UTC, PUIS le passer à l'heure d'Alger.
      this.prisma.$queryRaw<{ day: string; count: bigint; revenue: bigint }[]>`
        SELECT to_char(("soldAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Africa/Algiers', 'YYYY-MM-DD') AS "day",
               COUNT(*) AS "count",
               COALESCE(SUM("totalHt"), 0) AS "revenue"
        FROM "Sale"
        WHERE "status"::text = 'VALIDEE'
          AND "soldAt" >= ${period.from}
          AND "soldAt" < ${period.toExclusive}
        GROUP BY 1
        ORDER BY 1
      `,
      BusinessReportService.editsByDay(this.prisma, 'HT', range),
    ]);
    return {
      period: period.dto,
      totals,
      byDay: BusinessReportService.netByDay(byDay, returnByDay, editByDay),
      byCategory,
      ...(await this.salesDetails(period, totals.count)),
    };
  }

  /// Le DÉTAIL du rapport : lignes, articles, panier moyen, remises bon par
  /// bon, prix baissés sous le tarif, bons modifiés / annulés, retours.
  private async salesDetails(period: Period, count: number) {
    const inPeriod = { gte: period.from, lt: period.toExclusive };
    const valid = { status: 'VALIDEE' as const, soldAt: inPeriod };
    const [lines, ttc, edited, cancelled, returnsCount, paid, later, below] =
      await Promise.all([
        this.prisma.saleLine.aggregate({
          where: { sale: valid },
          _count: true,
          _sum: { quantity: true },
        }),
        this.prisma.sale.aggregate({
          where: valid,
          _sum: { totalTtc: true },
        }),
        this.prisma.sale.count({
          where: { ...valid, editedAt: { not: null } },
        }),
        this.prisma.sale.aggregate({
          where: { status: 'ANNULEE', deletedAt: null, soldAt: inPeriod },
          _count: true,
          _sum: { totalTtc: true },
        }),
        this.prisma.saleReturn.count({
          where: BusinessReportService.returnsWhere(inPeriod),
        }),
        this.prisma.sale.aggregate({
          where: valid,
          _sum: { paidAmount: true },
        }),
        this.prisma.customerPayment.aggregate({
          where: { sale: valid },
          _sum: { amount: true },
        }),
        // Prix baissés sous le tarif, par bon (colonnes comparées : SQL).
        this.prisma.$queryRaw<
          { saleId: string; lines: bigint; amount: bigint }[]
        >`
          SELECT l."saleId",
                 COUNT(*) AS "lines",
                 COALESCE(SUM(ROUND((l."tariffPriceHt" - l."unitPriceHt") * l."quantity")), 0) AS "amount"
          FROM "SaleLine" l JOIN "Sale" s ON s."id" = l."saleId"
          WHERE s."status"::text = 'VALIDEE'
            AND s."soldAt" >= ${period.from} AND s."soldAt" < ${period.toExclusive}
            AND l."tariffPriceHt" IS NOT NULL
            AND l."unitPriceHt" < l."tariffPriceHt"
          GROUP BY l."saleId"
        `,
      ]);
    const discountBySale = await this.prisma.saleLine.groupBy({
      by: ['saleId'],
      where: { sale: valid, discountAmount: { gt: 0 } },
      _sum: { discountAmount: true },
    });
    const belowBySale = new Map(below.map((b) => [b.saleId, Number(b.amount)]));
    const ids = [
      ...new Set([
        ...discountBySale.map((d) => d.saleId),
        ...belowBySale.keys(),
      ]),
    ];
    const discountOf = new Map(
      discountBySale.map((d) => [d.saleId, d._sum.discountAmount ?? 0]),
    );
    const sales = await this.prisma.sale.findMany({
      where: { id: { in: ids } },
      include: {
        customer: { select: { name: true } },
        user: { select: { fullName: true } },
      },
      orderBy: { soldAt: 'desc' },
      take: 200,
    });
    const totalTtc = ttc._sum.totalTtc ?? 0;
    return {
      details: {
        linesCount: lines._count,
        itemsSold: formatQuantity(lines._sum.quantity ?? new Prisma.Decimal(0)),
        averageBasketTtc: count ? Math.round(totalTtc / count) : 0,
        discountedSalesCount: discountBySale.length,
        belowTariffLines: below.reduce((n, b) => n + Number(b.lines), 0),
        belowTariffAmount: below.reduce((n, b) => n + Number(b.amount), 0),
        editedCount: edited,
        cancelledCount: cancelled._count,
        cancelledTtc: cancelled._sum.totalTtc ?? 0,
        returnsCount,
        remainingTtc:
          totalTtc - (paid._sum.paidAmount ?? 0) - (later._sum.amount ?? 0),
      },
      discounts: sales.map((sale) => ({
        saleId: sale.id,
        number: sale.number,
        invoiceNumber: sale.invoiceNumber,
        soldAt: sale.soldAt,
        customerName: sale.customer?.name ?? null,
        sellerName: sale.user.fullName,
        discountAmount: discountOf.get(sale.id) ?? 0,
        globalDiscount: sale.discountAmount,
        belowTariffAmount: belowBySale.get(sale.id) ?? 0,
        totalTtc: sale.totalTtc,
      })),
    };
  }

  /// CŒUR du chiffre d'affaires, partagé par le rapport des ventes et
  /// l'historique des ventes (demande MEDMEDBEN du 2026-12-07 : les mêmes
  /// chiffres aux deux endroits). Ventes VALIDÉES de `where` MOINS les retours
  /// de `returned` (datés du jour du retour) ; une modification de bon compte
  /// au jour où elle est faite (2026-12-30), la vente pour son montant du jour.
  /// Les retours qui BAISSENT le CA d'une période : comptés au jour
  /// `revenueAt`, celui du retour (retour libre compris, 2026-12-30). Ceux
  /// d'un bon supprimé ne comptent plus. `free` : filtre des retours libres
  /// (null : aucun — recherche par client ou par bon).
  static returnsWhere(
    range: { gte?: Date; lt?: Date } | undefined,
    scope: Prisma.SaleWhereInput = {},
    free: Prisma.SaleReturnWhereInput | null = {},
  ): Prisma.SaleReturnWhereInput {
    return {
      ...(range && { revenueAt: range }),
      // Retour annulé par l'admin (2026-12-19) : il ne baisse plus rien.
      cancelledAt: null,
      OR: [
        { sale: { ...scope, status: 'VALIDEE' } },
        ...(free ? [{ saleId: null, ...free }] : []),
      ],
    };
  }

  /// Les MODIFICATIONS de bon (décision MEDMEDBEN du 2026-12-30) faites dans
  /// la période, sur les ventes validées de `scope` : elles comptent au jour
  /// où elles sont faites, comme des actions à part.
  static editsWhere(
    range: { gte?: Date; lt?: Date } | undefined,
    scope: Prisma.SaleWhereInput = {},
  ): Prisma.SaleEditWhereInput {
    return {
      ...(range && { createdAt: range }),
      sale: { ...scope, status: 'VALIDEE' },
    };
  }

  /// Écart des modifications, jour par jour (heure d'Alger) : retiré du jour
  /// de la vente (qui garde son montant d'origine) et ajouté au jour de la
  /// modification. `column` : HT ou TTC ; `userId` : ventes d'un vendeur.
  static editsByDay(
    db: PrismaService,
    column: 'HT' | 'TTC',
    range: { gte: Date; lt?: Date },
    userId?: string,
  ) {
    const col = Prisma.raw(
      column === 'HT' ? '"totalHtDelta"' : '"totalTtcDelta"',
    );
    const upper = (field: Prisma.Sql) =>
      range.lt ? Prisma.sql`AND ${field} < ${range.lt}` : Prisma.empty;
    const mine = userId
      ? Prisma.sql`AND s."userId" = ${userId}::uuid`
      : Prisma.empty;
    return db.$queryRaw<{ day: string; revenue: bigint }[]>`
      SELECT "day", COALESCE(SUM("v"), 0) AS "revenue" FROM (
        SELECT to_char((s."soldAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Africa/Algiers', 'YYYY-MM-DD') AS "day",
               -e.${col} AS "v"
        FROM "SaleEdit" e JOIN "Sale" s ON s."id" = e."saleId"
        WHERE s."status"::text = 'VALIDEE' AND s."soldAt" >= ${range.gte}
          ${upper(Prisma.sql`s."soldAt"`)} ${mine}
        UNION ALL
        SELECT to_char((e."createdAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Africa/Algiers', 'YYYY-MM-DD') AS "day",
               e.${col} AS "v"
        FROM "SaleEdit" e JOIN "Sale" s ON s."id" = e."saleId"
        WHERE s."status"::text = 'VALIDEE' AND e."createdAt" >= ${range.gte}
          ${upper(Prisma.sql`e."createdAt"`)} ${mine}
      ) x
      GROUP BY 1
    `;
  }

  /// `edits` : modifications qui comptent dans la période (`editsWhere`).
  /// Celles des ventes de `where` en sont RETIRÉES (la vente compte pour son
  /// montant du jour), celles de `edits` AJOUTÉES (au jour de la modification).
  static async salesTotals(
    db: PrismaService,
    where: Prisma.SaleWhereInput,
    returned: Prisma.SaleReturnWhereInput,
    edits: Prisma.SaleEditWhereInput,
  ) {
    where = { ...where, status: 'VALIDEE' };
    const editedSales: Prisma.SaleEditWhereInput = { sale: where };
    const [
      returnTotals,
      returnPerProduct,
      editIn,
      editOut,
      editInPerProduct,
      editOutPerProduct,
    ] = await Promise.all([
      db.saleReturn.aggregate({
        where: returned,
        _sum: { totalHt: true, totalTax: true, totalTtc: true },
      }),
      db.saleReturnLine.groupBy({
        by: ['productId'],
        where: { saleReturn: returned },
        _sum: { quantity: true, lineTotalHt: true },
      }),
      db.saleEdit.aggregate({
        where: edits,
        _sum: { totalHtDelta: true, totalTaxDelta: true, totalTtcDelta: true },
      }),
      db.saleEdit.aggregate({
        where: editedSales,
        _sum: { totalHtDelta: true, totalTaxDelta: true, totalTtcDelta: true },
      }),
      db.saleEditLine.groupBy({
        by: ['productId'],
        where: { saleEdit: edits },
        _sum: { quantityDelta: true, amountHtDelta: true },
      }),
      db.saleEditLine.groupBy({
        by: ['productId'],
        where: { saleEdit: editedSales },
        _sum: { quantityDelta: true, amountHtDelta: true },
      }),
    ]);
    const back = new Map(returnPerProduct.map((r) => [r.productId, r._sum]));
    // Écart NET des modifications par produit (ajoutées − retirées).
    const moved = new Map<
      string,
      { quantity: Prisma.Decimal; revenue: number }
    >();
    const move = (
      rows: typeof editInPerProduct,
      sign: 1 | -1,
    ) => {
      for (const r of rows) {
        const cur = moved.get(r.productId) ?? {
          quantity: new Prisma.Decimal(0),
          revenue: 0,
        };
        moved.set(r.productId, {
          quantity: cur.quantity.add(
            (r._sum.quantityDelta ?? new Prisma.Decimal(0)).times(sign),
          ),
          revenue: cur.revenue + sign * (r._sum.amountHtDelta ?? 0),
        });
      }
    };
    move(editInPerProduct, 1);
    move(editOutPerProduct, -1);
    const editNet = (k: 'totalHtDelta' | 'totalTaxDelta' | 'totalTtcDelta') =>
      (editIn._sum[k] ?? 0) - (editOut._sum[k] ?? 0);

    const [totals, perProduct] = await Promise.all([
      db.sale.aggregate({
        where,
        _count: true,
        _sum: { totalHt: true, totalTax: true, totalTtc: true },
      }),
      // Une ligne PAR PRODUIT vendu, pas par ligne de vente : sur 730 jours,
      // les lignes se comptent en centaines de milliers, les produits en
      // milliers. C'est par le produit que passent le coût et la catégorie.
      db.saleLine.groupBy({
        by: ['productId'],
        where: { sale: where },
        // La remise est portée par la LIGNE : `Sale` n'a aucun champ de remise.
        _sum: { quantity: true, lineTotalHt: true, discountAmount: true },
      }),
    ]);

    const products = new Map(
      (
        await db.product.findMany({
          where: {
            id: {
              in: [
                ...new Set([
                  ...perProduct.map((row) => row.productId),
                  ...back.keys(),
                  ...moved.keys(),
                ]),
              ],
            },
          },
          select: {
            id: true,
            lastPurchasePriceHt: true,
            categoryId: true,
            category: { select: { name: true } },
          },
        })
      ).map((product) => [product.id, product]),
    );

    // Coût des marchandises vendues : quantité × DERNIER prix d'achat (règle 5).
    // La marge ne se calcule que sur le CA des produits dont le coût est CONNU :
    // retrancher un coût partiel d'un CA complet compterait les ventes sans coût
    // comme de la marge pure — un chiffre faux et flatteur. Le CA sans coût est
    // rendu à part pour que l'écran le dise.
    let cost: number | null = null;
    let costedRevenueHt = 0;
    let uncostedRevenueHt = 0;
    let discount = 0;
    const categories = new Map<
      string,
      { name: string; revenueHt: number; quantity: Prisma.Decimal }
    >();

    // Ventes de la période MOINS retours de la période, produit par produit
    // (un produit peut n'être que rendu : vendu avant la période).
    const sold = new Map(perProduct.map((row) => [row.productId, row._sum]));
    for (const productId of new Set([
      ...sold.keys(),
      ...back.keys(),
      ...moved.keys(),
    ])) {
      const row = { productId, _sum: sold.get(productId) };
      const product = products.get(productId);
      const quantity = (row._sum?.quantity ?? new Prisma.Decimal(0))
        .minus(back.get(productId)?.quantity ?? 0)
        .add(moved.get(productId)?.quantity ?? 0);
      const revenue =
        (row._sum?.lineTotalHt ?? 0) -
        (back.get(productId)?.lineTotalHt ?? 0) +
        (moved.get(productId)?.revenue ?? 0);
      const unitCost = product?.lastPurchasePriceHt ?? null;
      if (unitCost === null) {
        uncostedRevenueHt += revenue;
      } else {
        cost = (cost ?? 0) + quantity.times(unitCost).round().toNumber();
        costedRevenueHt += revenue;
      }
      const key = product?.categoryId ?? '';
      const bucket = categories.get(key) ?? {
        name: product?.category?.name ?? 'Sans catégorie',
        revenueHt: 0,
        quantity: new Prisma.Decimal(0),
      };
      bucket.revenueHt += revenue;
      bucket.quantity = bucket.quantity.add(quantity);
      categories.set(key, bucket);
      discount += row._sum?.discountAmount ?? 0;
    }

    return {
      totals: {
        count: totals._count,
        revenueHt:
          (totals._sum.totalHt ?? 0) -
          (returnTotals._sum.totalHt ?? 0) +
          editNet('totalHtDelta'),
        taxAmount:
          (totals._sum.totalTax ?? 0) -
          (returnTotals._sum.totalTax ?? 0) +
          editNet('totalTaxDelta'),
        revenueTtc:
          (totals._sum.totalTtc ?? 0) -
          (returnTotals._sum.totalTtc ?? 0) +
          editNet('totalTtcDelta'),
        returnsHt: returnTotals._sum.totalHt ?? 0,
        returnsTtc: returnTotals._sum.totalTtc ?? 0,
        discountAmount: discount,
        costHt: cost,
        marginHt: cost === null ? null : costedRevenueHt - cost,
        uncostedRevenueHt,
      },
      byCategory: [...categories.entries()]
        .map(([id, bucket]) => ({
          categoryId: id === '' ? null : id,
          categoryName: bucket.name,
          revenueHt: bucket.revenueHt,
          quantity: formatQuantity(bucket.quantity),
        }))
        .sort((a, b) => b.revenueHt - a.revenueHt),
    };
  }

  /// Rapport de stock (spec §21). SANS période : le stock est un état, pas un
  /// flux — « la valeur du stock en septembre » n'a pas de sens ici, c'est
  /// l'historique des mouvements qui le dirait.
  ///
  /// ponytail: ~2 lignes `Stock` par produit actif chargées en mémoire à chaque
  /// appel (quelques milliers de références pour un magasin, admin seul, bridé à
  /// 30/min) ; passer à un agrégat SQL `SUM(quantité × coût) GROUP BY
  /// emplacement` si le catalogue dépasse ~50 000 références.
  async stock(): Promise<StockReportDto> {
    const products = await this.prisma.product.findMany({
      where: { isActive: true },
      select: {
        lastPurchasePriceHt: true,
        minThreshold: true,
        stocks: {
          where: { location: { type: { in: [...STOCK_BEARING_LOCATIONS] } } },
          select: {
            quantity: true,
            location: { select: { id: true, name: true, type: true } },
          },
        },
      },
    });

    const byLocation = new Map<
      string,
      {
        locationId: string;
        locationName: string;
        locationType: string;
        referenceCount: number;
        valueHt: number | null;
      }
    >();
    let total: number | null = null;
    let referenceCount = 0;
    let withoutCostCount = 0;
    let lowCount = 0;
    let outOfStockCount = 0;

    for (const product of products) {
      const quantity = product.stocks.reduce(
        (sum, row) => sum.add(row.quantity),
        new Prisma.Decimal(0),
      );
      if (isOutOfStock(quantity)) outOfStockCount++;
      if (isLowStock(quantity, product.minThreshold)) lowCount++;
      if (quantity.lessThanOrEqualTo(0)) continue;

      referenceCount++;
      const unitCost = product.lastPurchasePriceHt;
      if (unitCost === null) withoutCostCount++;
      // Le total valorise la quantité NETTE du produit, comme le compteur de
      // références : magasin −2 (vendu d'avance) et dépôt 5 valent 3 unités, pas 5.
      if (unitCost !== null) {
        total = (total ?? 0) + quantity.times(unitCost).round().toNumber();
      }

      for (const row of product.stocks) {
        if (row.quantity.lessThanOrEqualTo(0)) continue;
        const bucket = byLocation.get(row.location.id) ?? {
          locationId: row.location.id,
          locationName: row.location.name,
          locationType: row.location.type,
          referenceCount: 0,
          valueHt: null,
        };
        bucket.referenceCount++;
        if (unitCost !== null) {
          bucket.valueHt =
            (bucket.valueHt ?? 0) +
            row.quantity.times(unitCost).round().toNumber();
        }
        byLocation.set(row.location.id, bucket);
      }
    }

    return {
      referenceCount,
      valueHt: total,
      withoutCostCount,
      lowCount,
      outOfStockCount,
      byLocation: [...byLocation.values()].sort((a, b) =>
        a.locationName.localeCompare(b.locationName),
      ),
    };
  }

  /// Rapport des achats (spec §21).
  ///
  /// Commandé et reçu sont comptés SÉPARÉMENT et ne s'équilibrent pas : une
  /// commande de septembre peut être reçue en octobre. Les mélanger donnerait un
  /// chiffre qui ne veut rien dire.
  ///
  /// ponytail: charge les lignes de réception de la période (quelques réceptions
  /// par jour, donc quelques milliers de lignes sur 730 jours) ; passer à un
  /// `$queryRaw` agrégé par fournisseur si le volume d'achats explose.
  async purchases(query: ReportPeriodQueryDto): Promise<PurchasesReportDto> {
    const period = BusinessReportService.period(query);

    const [orders, receptions] = await Promise.all([
      this.prisma.purchaseOrder.findMany({
        where: {
          orderDate: { gte: period.from, lt: period.toExclusive },
          // Un brouillon n'est pas une commande passée, une annulée n'en est
          // plus une : ni l'un ni l'autre n'a engagé d'argent.
          status: { notIn: ['BROUILLON', 'ANNULEE'] },
        },
        select: {
          totalHt: true,
          supplierId: true,
          supplier: { select: { name: true } },
        },
      }),
      this.prisma.reception.findMany({
        where: { receivedAt: { gte: period.from, lt: period.toExclusive } },
        select: {
          supplierId: true,
          supplier: { select: { name: true } },
          // `Reception` ne porte que le TTC, et `ReceptionLine` n'a pas de
          // montant HT : il se calcule, quantité × prix unitaire réceptionné.
          lines: { select: { receivedQuantity: true, unitPriceHt: true } },
        },
      }),
    ]);

    const bySupplier = new Map<
      string,
      {
        supplierId: string;
        supplierName: string;
        orderCount: number;
        orderedHt: number;
        receivedHt: number;
      }
    >();
    const bucketOf = (id: string, name: string) => {
      const existing = bySupplier.get(id);
      if (existing) return existing;
      const created = {
        supplierId: id,
        supplierName: name,
        orderCount: 0,
        orderedHt: 0,
        receivedHt: 0,
      };
      bySupplier.set(id, created);
      return created;
    };

    let orderedHt = 0;
    for (const order of orders) {
      const bucket = bucketOf(order.supplierId, order.supplier.name);
      bucket.orderCount++;
      bucket.orderedHt += order.totalHt;
      orderedHt += order.totalHt;
    }

    let receivedHt = 0;
    for (const reception of receptions) {
      const amount = reception.lines.reduce(
        (sum, line) =>
          sum +
          line.receivedQuantity.times(line.unitPriceHt).round().toNumber(),
        0,
      );
      bucketOf(reception.supplierId, reception.supplier.name).receivedHt +=
        amount;
      receivedHt += amount;
    }

    return {
      period: period.dto,
      orderCount: orders.length,
      orderedHt,
      receivedHt,
      receptionCount: receptions.length,
      bySupplier: [...bySupplier.values()].sort(
        (a, b) => b.orderedHt - a.orderedHt,
      ),
    };
  }

  /// Période demandée, bornée et normalisée.
  ///
  /// `to` est INCLUS pour l'utilisateur : la borne interne est le lendemain à
  /// 0 h. Sans cela, « du 1er au 30 septembre » perdrait toutes les ventes du 30.
  private static period(query: ReportPeriodQueryDto): Period {
    const to = parseApiDate(query.to ?? localDate(new Date()), 'to');
    // 30 jours bornes INCLUSES : aujourd'hui et les 29 précédents.
    const from = query.from
      ? parseApiDate(query.from, 'from')
      : new Date(to.getTime() - 29 * DAY_MS);

    if (from.getTime() > to.getTime()) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        'Période invalide : `from` est après `to`',
        HttpStatus.BAD_REQUEST,
      );
    }
    const days = Math.round((to.getTime() - from.getTime()) / DAY_MS) + 1;
    if (days > MAX_PERIOD_DAYS) {
      throw new BusinessException(
        ErrorCode.VALIDATION_FAILED,
        `Période trop longue : ${days} jours demandés, ${MAX_PERIOD_DAYS} au plus`,
        HttpStatus.BAD_REQUEST,
      );
    }

    const day = (date: Date) => date.toISOString().slice(0, 10);
    // Jours CIVILS d'Alger comparés à des horodatages réels : minuit UTC serait
    // 01 h à Alger — la vente de 00 h 30 le 1er sortirait du mois, celle du 1er
    // du mois suivant y entrerait.
    const range = localDayRange(day(from), day(to))!;
    return {
      from: range.gte!,
      toExclusive: range.lt!,
      dto: { from: day(from), to: day(to), days },
    };
  }
}
