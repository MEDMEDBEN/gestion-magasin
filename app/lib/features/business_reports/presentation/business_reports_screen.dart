import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/file_export.dart';
import '../../../core/money.dart';
import '../../../core/quantity.dart';
import '../../../ui/breakpoints.dart';
import '../../../ui/navigation.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/theme/analytics_tokens.dart';
import '../../../ui/widgets/analytics/analytics_charts.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart';
import '../../../ui/widgets/analytics/sortable_table.dart';
import '../../../ui/widgets/export_button.dart';
import '../../../ui/widgets/page_kit.dart';
import '../../../ui/widgets/screen_state.dart';
import '../../auth/application/auth_controller.dart';
import '../../home/application/dashboard_analysis.dart';
import '../../sales/presentation/sales_history.dart';
import '../../sales/presentation/sales_screen.dart';
import '../application/business_reports_controller.dart';
import '../data/business_report_models.dart';
import '../data/business_reports_api.dart';

/// Rapports d'activité (spec §21), refaits le 2026-12-30 (demande MEDMEDBEN) :
/// barre de filtres collante avec export, KPI comparés à la période
/// précédente, évolution en grand, puis les tableaux triables (jours,
/// catégories, remises, stock, fournisseurs).
///
/// ADMIN seul — le serveur le revérifie. Chaque vente, retour ou échange
/// compte au jour où il a lieu (règle du 2026-12-30, calculée côté serveur).
class BusinessReportsScreen extends ConsumerWidget {
  const BusinessReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AmpereColors.of(context);
    final margin = isDesktopWidth(MediaQuery.sizeOf(context).width)
        ? Space.xl
        : Space.lg;
    final period = ref.watch(reportRangeProvider);
    final sales = ref.watch(salesReportProvider);
    final previous = ref.watch(previousSalesReportProvider);

    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: PinnedBarDelegate(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: AnalyticsFilterBar(
              period: period,
              onPeriod: ref.read(reportRangeProvider.notifier).set,
              compare: ref.watch(reportCompareProvider),
              onCompare: ref.read(reportCompareProvider.notifier).set,
              trailing: [
                const SizedBox(width: Space.sm),
                ExportButton(
                  label: MediaQuery.sizeOf(context).width >= 600
                      ? 'Exporter'
                      : null,
                  targets: [
                    ExportTarget(
                      'Ventes',
                      (f) => _exportForRange(ref, 'sales', f),
                    ),
                    ExportTarget(
                      'Stock',
                      (f) => ref.read(businessReportsApiProvider).export('stock', f),
                    ),
                    ExportTarget(
                      'Achats',
                      (f) => _exportForRange(ref, 'purchases', f),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: withNavBar(
            context,
            EdgeInsets.fromLTRB(margin, Space.md, margin, Space.xxl),
          ),
          sliver: SliverList.list(
            children: [
              switch (sales) {
                AsyncValue(:final value?) => _SalesSection(
                  report: value,
                  previous: previous.value,
                ),
                AsyncError(:final error) => _ErrorCard(
                  error: error,
                  onRetry: () => ref.invalidate(salesReportProvider),
                ),
                _ => const Column(
                  children: [
                    KpiSkeletonRow(count: 6),
                    SizedBox(height: Space.lg),
                    AnalyticsCard(child: ChartSkeleton()),
                  ],
                ),
              },
              const SizedBox(height: Space.xl),
              const SectionLabel('Stock'),
              const _StockSection(),
              const SizedBox(height: Space.xl),
              const SectionLabel('Achats'),
              const _PurchasesSection(),
              const SizedBox(height: Space.lg),
              Text(
                'Le stock est un état, pas un flux : sa valeur ne dépend pas '
                'de la période choisie.',
                style: AmpereType.metaDesktop.copyWith(color: c.ink3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _money(int v) => formatDA(v);
String _count(int v) => '$v';
String _moneyOrDash(int? v) => v == null ? '—' : formatDA(v);

/// Exporte la fenêtre CHOISIE à l'écran, celle que la page affiche.
Future<ExportedFile> _exportForRange(
  WidgetRef ref,
  String report,
  ExportFormat format,
) {
  final range = boundsOf(ref.read(reportRangeProvider));
  return ref
      .read(businessReportsApiProvider)
      .export(report, format, from: range.from, to: range.to);
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AnalyticsCard(
    child: ScreenStateView(
      status: error is ApiException && (error as ApiException).isOffline
          ? ScreenStatus.offline
          : ScreenStatus.error,
      message: error is ApiException
          ? (error as ApiException).userMessage
          : 'Ce rapport n’a pas pu être chargé.',
      onRetry: onRetry,
    ),
  );
}

/// Ventes : KPI, évolution, catégories, tableaux.
class _SalesSection extends ConsumerStatefulWidget {
  const _SalesSection({required this.report, required this.previous});

  final SalesReport report;
  final SalesReport? previous;

  @override
  ConsumerState<_SalesSection> createState() => _SalesSectionState();
}

class _SalesSectionState extends ConsumerState<_SalesSection> {
  /// Grandeur de la courbe : chiffre d'affaires ou nombre de ventes.
  bool _byCount = false;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    final r = widget.report;
    final prev = widget.previous;
    final t = r.totals;
    final pt = prev?.totals;
    final days = daysOf((from: r.period.from, to: r.period.to));
    final prevDays = daysOf(previousPeriod((from: r.period.from, to: r.period.to)));
    final revenue = seriesOf(r.byDay, days, (d) => d.revenueHt);
    final counts = seriesOf(r.byDay, days, (d) => d.count);
    final basket = r.details?.averageBasketTtc ?? averageOf(t.revenueTtc, t.count);
    final prevBasket = prev == null
        ? null
        : prev.details?.averageBasketTtc ?? averageOf(pt!.revenueTtc, pt!.count);
    final rate = marginRate(t.marginHt, t.revenueHt - t.uncostedRevenueHt);
    void history() => _openSalesHistory(context, ref);

    final kpis = KpiGrid(
      children: [
        KpiCard(
          label: 'Chiffre d’affaires HT',
          value: t.revenueHt,
          format: _money,
          highlight: true,
          delta: pt == null ? null : Delta(t.revenueHt, pt.revenueHt),
          trend: revenue,
          hint: '${formatDA(t.revenueTtc)} TTC'
              '${t.returnsTtc > 0 ? ' · retours déduits' : ''}',
          onTap: history,
        ),
        KpiCard(
          label: 'Marge HT',
          value: t.marginHt ?? 0,
          valueText: t.marginHt == null ? '—' : null,
          format: _money,
          delta: pt?.marginHt == null || t.marginHt == null
              ? null
              : Delta(t.marginHt!, pt!.marginHt!),
          // Dire POURQUOI c'est vide : sans ça on croit à une panne.
          hint: t.marginHt == null
              ? 'coût d’achat inconnu'
              : 'coût ${formatDA(t.costHt!)}${rate == null ? '' : ' · taux $rate %'}',
          hintTone: (t.marginHt ?? 0) < 0 ? StatusTone.error : null,
          onTap: history,
        ),
        KpiCard(
          label: 'Ventes',
          value: t.count,
          format: _count,
          delta: pt == null ? null : Delta(t.count, pt.count),
          trend: counts,
          onTap: history,
        ),
        KpiCard(
          label: 'Panier moyen',
          value: basket,
          format: _money,
          delta: prevBasket == null ? null : Delta(basket, prevBasket),
        ),
        KpiCard(
          label: 'Remises',
          value: t.discountAmount,
          format: _money,
          delta: pt == null
              ? null
              : Delta(t.discountAmount, pt.discountAmount, higherIsBetter: false),
          hint: '${r.details?.discountedSalesCount ?? 0} bon(s) remisé(s)',
        ),
        KpiCard(
          label: 'Retours',
          value: t.returnsTtc,
          format: _money,
          delta: pt == null
              ? null
              : Delta(t.returnsTtc, pt.returnsTtc, higherIsBetter: false),
          hint: '${r.details?.returnsCount ?? 0} retour(s)',
        ),
      ],
    );

    final trend = AnalyticsCard(
      title: _byCount ? 'Nombre de ventes' : 'Évolution du chiffre d’affaires',
      subtitle:
          'Du ${formatIsoDay(r.period.from)} au ${formatIsoDay(r.period.to)} '
          '(${r.period.days} j) · ventes validées, retours et échanges à leur jour',
      action: SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          textStyle: AmpereType.metaDesktop,
        ),
        segments: const [
          ButtonSegment(value: false, label: Text('CA')),
          ButtonSegment(value: true, label: Text('Ventes')),
        ],
        selected: {_byCount},
        onSelectionChanged: (s) => setState(() => _byCount = s.first),
      ),
      child: days.length < 2
          ? const AnalyticsEmpty(
              message:
                  'Une seule journée : élargissez la période pour voir '
                  'l’évolution.',
              height: 260,
            )
          : TrendChart(
              height: 260,
              labels: [for (final d in days) shortIsoDay(d)],
              tooltipLabels: [for (final d in days) formatIsoDay(d)],
              format: _byCount ? _count : compactDA,
              semanticLabel: _byCount
                  ? '${t.count} ventes sur la période.'
                  : '${formatDA(t.revenueHt)} de chiffre d’affaires HT.',
              series: [
                ChartSeries(
                  label: 'Période',
                  values: _byCount ? counts : revenue,
                  color: p.accent,
                  area: true,
                ),
                if (prev != null)
                  ChartSeries(
                    label: 'Période précédente',
                    values: seriesOf(
                      prev.byDay,
                      prevDays,
                      (d) => _byCount ? d.count : d.revenueHt,
                    ),
                    color: p.muted,
                    dashed: true,
                  ),
              ],
            ),
    );

    final share = AnalyticsCard(
      title: 'Répartition par catégorie',
      subtitle: 'Part du CA HT',
      child: ShareBar(
        format: _money,
        parts: [
          for (final row in r.byCategory)
            SharePart(
              row.categoryName,
              row.revenueHt,
              detail: formatQuantity(quantityFromJson(row.quantity)),
            ),
        ],
      ),
    );

    final dayRows = [
      for (final (i, d) in days.indexed) (day: d, count: counts[i], revenue: revenue[i]),
    ];
    final bestDay = revenue.fold<int>(0, (m, v) => v > m ? v : m);
    final byDayTable = AnalyticsCard(
      title: 'Ventes par jour',
      subtitle: 'Touchez une ligne pour voir les ventes',
      child: SortableTable<({String day, int count, int revenue})>(
        rows: dayRows.reversed.toList(),
        searchable: false,
        onRowTap: (_) => history(),
        columns: [
          TableCol(
            label: 'Jour',
            text: (x) => formatIsoDay(x.day),
            sortKey: (x) => x.day,
          ),
          TableCol(
            label: 'Ventes',
            numeric: true,
            flex: 1,
            minWidth: 70,
            text: (x) => '${x.count}',
            sortKey: (x) => x.count,
          ),
          TableCol(
            label: 'CA HT',
            numeric: true,
            minWidth: 120,
            text: (x) => formatDA(x.revenue),
            sortKey: (x) => x.revenue,
            share: (x) => bestDay <= 0 ? 0 : x.revenue / bestDay,
          ),
        ],
      ),
    );

    final topCategory = r.byCategory.isEmpty ? 0 : r.byCategory.first.revenueHt;
    final categoryTable = AnalyticsCard(
      title: 'Par catégorie',
      subtitle: '${r.byCategory.length} catégorie(s)',
      child: SortableTable<SalesByCategory>(
        rows: r.byCategory,
        initialSort: 2,
        emptyMessage: 'Aucune vente sur la période.',
        columns: [
          TableCol(
            label: 'Catégorie',
            flex: 3,
            minWidth: 140,
            text: (x) => x.categoryName,
            sortKey: (x) => x.categoryName.toLowerCase(),
          ),
          TableCol(
            label: 'Quantité',
            numeric: true,
            text: (x) => formatQuantity(quantityFromJson(x.quantity)),
            sortKey: (x) => quantityFromJson(x.quantity).toDouble(),
          ),
          TableCol(
            label: 'CA HT',
            numeric: true,
            minWidth: 120,
            text: (x) => formatDA(x.revenueHt),
            sortKey: (x) => x.revenueHt,
            share: (x) => topCategory <= 0 ? 0 : x.revenueHt / topCategory,
          ),
        ],
      ),
    );

    final d = r.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        kpis,
        const SizedBox(height: Space.lg),
        Grid12(items: [GridItem(trend, span: 8), GridItem(share, span: 4)]),
        const SizedBox(height: Space.lg),
        Grid12(
          items: [GridItem(byDayTable, span: 6), GridItem(categoryTable, span: 6)],
        ),
        if (d != null) ...[
          const SizedBox(height: Space.xl),
          const SectionLabel('Détail des ventes'),
          KpiGrid(
            children: [
              KpiCard(
                label: 'Lignes vendues',
                value: d.linesCount,
                format: _count,
                hint: '${formatQuantity(quantityFromJson(d.itemsSold))} articles',
              ),
              KpiCard(
                label: 'Prix baissés',
                value: d.belowTariffAmount,
                format: _money,
                hint: '${d.belowTariffLines} ligne(s) sous le tarif',
                hintTone: d.belowTariffLines > 0 ? StatusTone.warn : null,
              ),
              KpiCard(
                label: 'Bons modifiés',
                value: d.editedCount,
                format: _count,
                onTap: history,
              ),
              KpiCard(
                label: 'Bons annulés',
                value: d.cancelledCount,
                format: _count,
                hint: '${formatDA(d.cancelledTtc)} non comptés',
                hintTone: d.cancelledCount > 0 ? StatusTone.error : null,
              ),
              KpiCard(
                label: 'Reste à encaisser',
                value: d.remainingTtc,
                format: _money,
                hintTone: d.remainingTtc > 0 ? StatusTone.warn : null,
                hint: d.remainingTtc > 0 ? 'ventes à crédit' : 'tout est encaissé',
              ),
              if (t.taxAmount > 0)
                KpiCard(
                  label: 'TVA collectée',
                  value: t.taxAmount,
                  format: _money,
                ),
            ],
          ),
        ],
        if (r.discounts.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          AnalyticsCard(
            title: 'Remises et prix baissés',
            subtitle: '${r.discounts.length} bon(s) concerné(s)',
            child: SortableTable<SalesReportDiscount>(
              rows: r.discounts,
              initialSort: 1,
              columns: [
                TableCol(
                  label: 'Bon',
                  minWidth: 110,
                  text: (x) => x.invoiceNumber ?? x.number,
                  sortKey: (x) => x.invoiceNumber ?? x.number,
                ),
                TableCol(
                  label: 'Date',
                  minWidth: 130,
                  text: (x) => formatDateTime(x.soldAt.toLocal()),
                  sortKey: (x) => x.soldAt.millisecondsSinceEpoch,
                ),
                TableCol(
                  label: 'Client',
                  flex: 3,
                  minWidth: 140,
                  text: (x) => x.customerName ?? 'Client de passage',
                  sortKey: (x) => (x.customerName ?? '').toLowerCase(),
                ),
                TableCol(
                  label: 'Vendeur',
                  minWidth: 110,
                  text: (x) => x.sellerName,
                  sortKey: (x) => x.sellerName.toLowerCase(),
                ),
                TableCol(
                  label: 'Remise',
                  numeric: true,
                  minWidth: 110,
                  text: (x) => x.discountAmount > 0
                      ? '−${formatDA(x.discountAmount)}'
                      : '—',
                  sortKey: (x) => x.discountAmount,
                ),
                TableCol(
                  label: 'Prix baissés',
                  numeric: true,
                  minWidth: 110,
                  text: (x) => x.belowTariffAmount > 0
                      ? '−${formatDA(x.belowTariffAmount)}'
                      : '—',
                  sortKey: (x) => x.belowTariffAmount,
                ),
                TableCol(
                  label: 'Total',
                  numeric: true,
                  minWidth: 120,
                  text: (x) => formatDA(x.totalTtc),
                  sortKey: (x) => x.totalTtc,
                ),
              ],
            ),
          ),
        ],
        // Sans ce rappel, une marge calculée sur une partie du CA se lirait
        // comme la marge de toute la période.
        if (t.marginHt != null && t.uncostedRevenueHt > 0)
          Padding(
            padding: const EdgeInsets.only(top: Space.md),
            child: Text(
              'Marge calculée hors ${formatDA(t.uncostedRevenueHt)} '
              'de ventes sans coût d’achat connu.',
              style: AmpereType.metaDesktop.copyWith(color: c.ink3),
            ),
          ),
      ],
    );
  }
}

class _StockSection extends ConsumerWidget {
  const _StockSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void toStock() => goToDestination(ref, 'Stock');
    return switch (ref.watch(stockReportProvider)) {
      AsyncValue(:final value?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KpiGrid(
            children: [
              KpiCard(
                label: 'Valeur au dernier prix d’achat',
                value: value.valueHt ?? 0,
                valueText: value.valueHt == null ? '—' : null,
                format: _money,
                highlight: true,
                hint: value.withoutCostCount == 0
                    ? null
                    : '${value.withoutCostCount} référence(s) sans coût connu, '
                          'hors total',
                onTap: toStock,
              ),
              KpiCard(
                label: 'Références en stock',
                value: value.referenceCount,
                format: _count,
                onTap: toStock,
              ),
              KpiCard(
                label: 'Stock faible',
                value: value.lowCount,
                format: _count,
                hint: value.lowCount > 0 ? 'à réapprovisionner' : 'rien à signaler',
                hintTone: value.lowCount > 0 ? StatusTone.warn : StatusTone.ok,
                onTap: toStock,
              ),
              KpiCard(
                label: 'Ruptures',
                value: value.outOfStockCount,
                format: _count,
                hint: value.outOfStockCount > 0 ? 'plus rien à vendre' : 'aucune',
                hintTone: value.outOfStockCount > 0
                    ? StatusTone.error
                    : StatusTone.ok,
                onTap: toStock,
              ),
            ],
          ),
          if (value.byLocation.isNotEmpty) ...[
            const SizedBox(height: Space.lg),
            AnalyticsCard(
              title: 'Par emplacement',
              child: SortableTable<StockByLocation>(
                rows: value.byLocation,
                searchable: false,
                columns: [
                  TableCol(
                    label: 'Emplacement',
                    flex: 3,
                    minWidth: 140,
                    text: (x) => x.locationName,
                    sortKey: (x) => x.locationName.toLowerCase(),
                  ),
                  TableCol(
                    label: 'Références',
                    numeric: true,
                    text: (x) => '${x.referenceCount}',
                    sortKey: (x) => x.referenceCount,
                  ),
                  TableCol(
                    label: 'Valeur HT',
                    numeric: true,
                    minWidth: 120,
                    text: (x) => _moneyOrDash(x.valueHt),
                    sortKey: (x) => x.valueHt ?? -1,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      AsyncError(:final error) => _ErrorCard(
        error: error,
        onRetry: () => ref.invalidate(stockReportProvider),
      ),
      _ => const KpiSkeletonRow(count: 4),
    };
  }
}

class _PurchasesSection extends ConsumerWidget {
  const _PurchasesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AmpereColors.of(context);
    void toPurchases() => goToDestination(ref, 'Achats');
    return switch (ref.watch(purchasesReportProvider)) {
      AsyncValue(:final value?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KpiGrid(
            children: [
              KpiCard(
                label: 'Commandé HT',
                value: value.orderedHt,
                format: _money,
                highlight: true,
                hint: '${value.orderCount} commande(s)',
                onTap: toPurchases,
              ),
              KpiCard(
                label: 'Réceptionné HT',
                value: value.receivedHt,
                format: _money,
                hint: '${value.receptionCount} réception(s)',
                onTap: toPurchases,
              ),
              KpiCard(
                label: 'Fournisseurs actifs',
                value: value.bySupplier.length,
                format: _count,
                onTap: toPurchases,
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          // Dit une fois, clairement : sans ça on cherche pourquoi les deux
          // chiffres ne se répondent pas.
          Text(
            'Commandé et réceptionné ne s’équilibrent pas : une commande de ce '
            'mois peut être reçue le mois suivant.',
            style: AmpereType.metaDesktop.copyWith(color: c.ink3),
          ),
          if (value.bySupplier.isNotEmpty) ...[
            const SizedBox(height: Space.lg),
            AnalyticsCard(
              title: 'Par fournisseur',
              subtitle: 'Part reçue de ce qui a été commandé',
              child: SortableTable<PurchasesBySupplier>(
                rows: value.bySupplier,
                initialSort: 2,
                onRowTap: (_) => toPurchases(),
                columns: [
                  TableCol(
                    label: 'Fournisseur',
                    flex: 3,
                    minWidth: 140,
                    text: (x) => x.supplierName,
                    sortKey: (x) => x.supplierName.toLowerCase(),
                  ),
                  TableCol(
                    label: 'Commandes',
                    numeric: true,
                    flex: 1,
                    minWidth: 90,
                    text: (x) => '${x.orderCount}',
                    sortKey: (x) => x.orderCount,
                  ),
                  TableCol(
                    label: 'Commandé',
                    numeric: true,
                    minWidth: 120,
                    text: (x) => formatDA(x.orderedHt),
                    sortKey: (x) => x.orderedHt,
                  ),
                  TableCol(
                    label: 'Reçu',
                    numeric: true,
                    minWidth: 120,
                    text: (x) => formatDA(x.receivedHt),
                    sortKey: (x) => x.receivedHt,
                  ),
                  TableCol(
                    label: 'Réception',
                    minWidth: 110,
                    text: (x) => _receivedLabel(x),
                    sortKey: (x) => x.orderedHt <= 0 ? 1.0 : x.receivedHt / x.orderedHt,
                    cell: (context, x) => StatusPill(
                      label: _receivedLabel(x),
                      tone: x.orderedHt > 0 && x.receivedHt >= x.orderedHt
                          ? StatusTone.ok
                          : x.receivedHt == 0
                          ? StatusTone.warn
                          : StatusTone.info,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      AsyncError(:final error) => _ErrorCard(
        error: error,
        onRetry: () => ref.invalidate(purchasesReportProvider),
      ),
      _ => const KpiSkeletonRow(count: 3),
    };
  }
}

String _receivedLabel(PurchasesBySupplier x) {
  if (x.orderedHt <= 0) return 'Hors commande';
  final pct = (x.receivedHt * 100 / x.orderedHt).round();
  return pct >= 100 ? 'Reçu' : '$pct % reçu';
}

/// Détail des ventes de la période du rapport (demande MEDMEDBEN du
/// 2026-11-15 : « je clique sur Ventes et je vois l'historique »).
void _openSalesHistory(BuildContext context, WidgetRef ref) {
  final user = switch (ref.read(authControllerProvider).value) {
    AuthSignedIn(:final user) => user,
    _ => null,
  };
  if (user == null) return;
  final period = ref.read(reportRangeProvider);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Ventes — détail')),
        body: SalesHistorySection(
          margin: 16,
          rights: SalesRights(user),
          initialPeriod: period,
        ),
      ),
    ),
  );
}
