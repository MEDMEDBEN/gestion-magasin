import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/single_stock.dart';
import '../../../ui/navigation.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/theme/analytics_tokens.dart';
import '../../../ui/widgets/analytics/analytics_charts.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart';
import '../../../ui/widgets/analytics/sortable_table.dart';
import '../../../ui/widgets/period_filter.dart';
import '../../../ui/widgets/screen_state.dart';
import '../../auth/data/auth_models.dart';
import '../../stock/application/stock_value.dart';
import '../application/dashboard_analysis.dart';
import '../application/dashboard_controller.dart';
import '../data/dashboard_models.dart';
import 'sales_simulation.dart';

/// Sections du tableau de bord (refonte du 2026-12-30).

/// Gravité d'un point « à faire » : la couleur ne sert qu'au SENS.
enum Urgency { urgent, watch, work }

StatusTone toneOf(Urgency u) => switch (u) {
  Urgency.urgent => StatusTone.error,
  Urgency.watch => StatusTone.warn,
  Urgency.work => StatusTone.info,
};

/// « 1 tâche » / « 3 tâches ».
String plural(int n, String one, String many) => '$n ${n > 1 ? many : one}';

/// Un point « à faire maintenant » : gravité, icône, phrase, écran où agir.
typedef DashAlert = (Urgency, IconData, String, String?);

/// Ce qui demande un geste, du plus grave au moins grave.
List<DashAlert> alertsOf(DashboardSummary summary, String? Function(String) to) {
  final stock = summary.stock;
  final tasks = summary.tasks;
  final customers = summary.customers;
  final transfers = depotEnabled ? summary.transfers : null;
  final purchases = summary.purchases;
  return [
    if (tasks != null && tasks.late > 0)
      (
        Urgency.urgent,
        LucideIcons.alarmClock,
        tasks.late > 1
            ? '${tasks.late} tâches ont dépassé leur échéance'
            : '1 tâche a dépassé son échéance',
        to('Tâches'),
      ),
    if (stock != null && stock.outOfStockCount > 0)
      (
        Urgency.urgent,
        LucideIcons.packageX,
        '${plural(stock.outOfStockCount, 'produit épuisé', 'produits épuisés')}'
            ' : plus rien à vendre',
        to('Stock'),
      ),
    if (customers != null && customers.overdue > 0)
      (
        Urgency.urgent,
        LucideIcons.hourglass,
        'Créances échues à relancer : ${formatDA(customers.overdue)}',
        null,
      ),
    if (summary.margin?.marginHt case final m? when m < 0)
      (
        Urgency.urgent,
        LucideIcons.trendingDown,
        'Ventes à perte aujourd’hui : vérifiez les prix',
        to('Rapports'),
      ),
    if (summary.cash case final cash? when !cash.open)
      (
        Urgency.watch,
        LucideIcons.lock,
        'Caisse non ouverte : saisissez le fond du jour',
        to('Vente'),
      ),
    if (stock != null && stock.lowCount > 0)
      (
        Urgency.watch,
        LucideIcons.packageMinus,
        stock.lowCount > 1
            ? '${stock.lowCount} produits sont sous leur seuil'
            : '1 produit est sous son seuil',
        to('Stock'),
      ),
    if (transfers != null && transfers.toPrepare > 0)
      (
        Urgency.work,
        LucideIcons.arrowLeftRight,
        '${plural(transfers.toPrepare, 'demande', 'demandes')} de transfert à traiter',
        to('Transferts'),
      ),
    if (purchases != null && purchases.toReceive > 0)
      (
        Urgency.work,
        LucideIcons.truck,
        plural(
          purchases.toReceive,
          'livraison fournisseur attendue',
          'livraisons fournisseur attendues',
        ),
        to('Achats'),
      ),
  ];
}

/// Une carte n'est cliquable que si l'écran visé est ouvert à CE compte.
String? Function(String) destinationGuard(AuthUser user) {
  final open = destinationsFor(user).map((d) => d.label).toSet();
  return (label) => open.contains(label) ? label : null;
}

String _money(int v) => formatDA(v);
String _count(int v) => '$v';

/// Tableau de bord de l'ADMIN : chiffres de la période choisie, comparés à
/// la précédente, puis graphiques, simulation et détail.
class AdminDashboard extends ConsumerWidget {
  const AdminDashboard({super.key, required this.summary, required this.user});

  final DashboardSummary summary;
  final AuthUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = destinationGuard(user);
    final alerts = alertsOf(summary, to);
    final period = ref.watch(dashboardPeriodProvider);
    final reports = ref.watch(dashboardReportsProvider);
    final days = daysOf(period);

    final top = switch (reports) {
      AsyncValue(:final value?) => _AdminKpis(
        reports: value,
        days: days,
        summary: summary,
        to: to,
      ),
      AsyncError(:final error) => _ReportError(
        error: error,
        onRetry: () => ref.invalidate(dashboardReportsProvider),
      ),
      _ => const KpiSkeletonRow(count: 6),
    };

    final trend = AnalyticsCard(
      title: 'Chiffre d’affaires',
      subtitle: '${describePeriod(period)} · net des retours et échanges',
      child: switch (reports) {
        AsyncValue(:final value?) => _RevenueTrend(reports: value, days: days),
        AsyncError() => const AnalyticsEmpty(message: 'Graphique indisponible.'),
        _ => const SkeletonBlock(height: 240),
      },
    );

    final categories = AnalyticsCard(
      title: 'Ventes par catégorie',
      subtitle: 'Part du chiffre d’affaires',
      action: _GoTo(label: 'Rapports', to: to('Activité')),
      child: switch (reports) {
        AsyncValue(:final value?) => ShareBar(
          parts: [
            for (final c in value.current.byCategory)
              SharePart(c.categoryName, c.revenueHt),
          ],
          format: _money,
        ),
        _ => const SkeletonBlock(height: 160),
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        top,
        const SizedBox(height: Space.lg),
        Grid12(
          items: [
            GridItem(trend, span: 8),
            GridItem(AttentionPanel(alerts: alerts), span: 4),
          ],
        ),
        const SizedBox(height: Space.lg),
        Grid12(
          items: [
            GridItem(categories, span: 4),
            GridItem(TopProductsCard(sales: summary.sales), span: 4),
            if (summary.stock case final stock?)
              GridItem(StockStateCard(stock: stock, to: to), span: 4),
          ],
        ),
        const SizedBox(height: Space.lg),
        Grid12(
          items: [
            GridItem(
              switch (reports) {
                AsyncValue(:final value?) => SalesSimulationCard(
                  report: value.current,
                  days: days,
                ),
                _ => const AnalyticsCard(
                  title: 'Simulation',
                  child: SkeletonBlock(height: 200),
                ),
              },
              span: 8,
            ),
            const GridItem(WeekdayCard(), span: 4),
          ],
        ),
        const SizedBox(height: Space.xl),
        const SectionLabel('En ce moment'),
        _NowRow(summary: summary, user: user, to: to),
        if (summary.stock case final stock? when stock.low.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          LowStockCard(rows: stock.low, destination: to('Stock')),
        ],
      ],
    );
  }
}

class _ReportError extends StatelessWidget {
  const _ReportError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = error;
    final offline = failure is ApiException && failure.isOffline;
    return AmpereInlineAlert(
      tone: offline ? StatusTone.warn : StatusTone.error,
      message: offline
          ? 'Hors ligne : les chiffres de la période ne sont pas à jour.'
          : failure is ApiException
          ? failure.userMessage
          : 'Les chiffres de la période n’ont pas pu être chargés.',
      action: TextButton(onPressed: onRetry, child: const Text('Réessayer')),
    );
  }
}

/// Lien discret en haut à droite d'une carte.
class _GoTo extends ConsumerWidget {
  const _GoTo({required this.label, required this.to});

  final String label;
  final String? to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = to;
    if (target == null) return const SizedBox.shrink();
    return TextButton(
      onPressed: () => goToDestination(ref, target),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
      ),
      child: Text(label),
    );
  }
}

/// Les 6 KPI de l'admin, les plus importants à gauche.
class _AdminKpis extends ConsumerWidget {
  const _AdminKpis({
    required this.reports,
    required this.days,
    required this.summary,
    required this.to,
  });

  final PeriodReports reports;
  final List<String> days;
  final DashboardSummary summary;
  final String? Function(String) to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = reports.current;
    final prev = reports.previous;
    final t = cur.totals;
    final p = prev?.totals;
    final revenue = seriesOf(cur.byDay, days, (d) => d.revenueHt);
    final counts = seriesOf(cur.byDay, days, (d) => d.count);
    final baskets = [
      for (var i = 0; i < days.length; i++) averageOf(revenue[i], counts[i]),
    ];
    final basket = cur.details?.averageBasketTtc ?? averageOf(t.revenueTtc, t.count);
    final prevBasket = prev == null
        ? null
        : prev.details?.averageBasketTtc ??
              averageOf(prev.totals.revenueTtc, prev.totals.count);
    final costed = t.revenueHt - t.uncostedRevenueHt;
    final rate = marginRate(t.marginHt, costed);
    void open(String label) {
      final target = to(label);
      if (target != null) goToDestination(ref, target);
    }

    return KpiGrid(
      children: [
        KpiCard(
          label: 'Chiffre d’affaires',
          value: t.revenueHt,
          format: _money,
          highlight: true,
          delta: p == null ? null : Delta(t.revenueHt, p.revenueHt),
          trend: revenue,
          hint: t.returnsTtc > 0 ? 'retours déduits' : null,
          onTap: () => open('Activité'),
        ),
        KpiCard(
          label: 'Marge HT',
          value: t.marginHt ?? 0,
          valueText: t.marginHt == null ? '—' : null,
          format: _money,
          delta: p?.marginHt == null || t.marginHt == null
              ? null
              : Delta(t.marginHt!, p!.marginHt!),
          hint: t.marginHt == null
              ? 'coût d’achat inconnu'
              : rate == null
              ? null
              : 'taux $rate %',
          hintTone: (t.marginHt ?? 0) < 0 ? StatusTone.error : null,
          onTap: () => open('Activité'),
        ),
        KpiCard(
          label: 'Ventes',
          value: t.count,
          format: _count,
          delta: p == null ? null : Delta(t.count, p.count),
          trend: counts,
          onTap: () => open('Activité'),
        ),
        KpiCard(
          label: 'Panier moyen',
          value: basket,
          format: _money,
          delta: prevBasket == null ? null : Delta(basket, prevBasket),
          trend: baskets,
        ),
        KpiCard(
          label: 'Retours',
          value: t.returnsTtc,
          format: _money,
          // Une BAISSE des retours est une bonne nouvelle.
          delta: p == null
              ? null
              : Delta(t.returnsTtc, p.returnsTtc, higherIsBetter: false),
          hint: '${cur.details?.returnsCount ?? 0} retour(s)',
        ),
        if (summary.customers case final customers?)
          KpiCard(
            label: 'Créances clients',
            value: customers.debt,
            format: _money,
            hint: customers.overdue == 0
                ? 'rien en retard'
                : '${formatDA(customers.overdue)} en retard',
            hintTone: customers.overdue > 0 ? StatusTone.error : null,
          ),
      ],
    );
  }
}

/// Courbe du CA : la période en accent, la précédente en pointillés gris.
class _RevenueTrend extends StatelessWidget {
  const _RevenueTrend({required this.reports, required this.days});

  final PeriodReports reports;
  final List<String> days;

  @override
  Widget build(BuildContext context) {
    final p = ChartPalette.of(context);
    if (days.length < 2) {
      return const AnalyticsEmpty(
        message:
            'Une seule journée : choisissez 7 j ou 30 j pour voir '
            'l’évolution.',
        height: 240,
      );
    }
    final current = seriesOf(reports.current.byDay, days, (d) => d.revenueHt);
    final prevDays = daysOf(
      previousPeriod((from: days.first, to: days.last)),
    );
    final previous = reports.previous == null
        ? null
        : seriesOf(reports.previous!.byDay, prevDays, (d) => d.revenueHt);
    final total = current.fold<int>(0, (s, v) => s + v);
    return TrendChart(
      labels: [for (final d in days) shortIsoDay(d)],
      tooltipLabels: [for (final d in days) formatIsoDay(d)],
      format: compactDA,
      semanticLabel:
          'Chiffre d’affaires par jour, ${formatDA(total)} au total.',
      series: [
        ChartSeries(
          label: 'Période',
          values: current,
          color: p.accent,
          area: true,
        ),
        if (previous != null)
          ChartSeries(
            label: 'Période précédente',
            values: previous,
            color: p.muted,
            dashed: true,
          ),
      ],
    );
  }
}

/// « À faire maintenant » : chaque point avec sa pastille d'état, cliquable
/// vers l'écran où agir.
class AttentionPanel extends ConsumerStatefulWidget {
  const AttentionPanel({super.key, required this.alerts});

  final List<DashAlert> alerts;

  @override
  ConsumerState<AttentionPanel> createState() => _AttentionPanelState();
}

class _AttentionPanelState extends ConsumerState<AttentionPanel> {
  bool _all = false;

  static const _limit = 5;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final alerts = widget.alerts;
    final hidden = _all ? 0 : alerts.length - _limit;
    final shown = hidden > 0 ? alerts.take(_limit) : alerts;
    final urgent = alerts.where((a) => a.$1 == Urgency.urgent).length;
    return AnalyticsCard(
      title: 'À faire maintenant',
      subtitle: alerts.isEmpty
          ? 'Tout est en ordre'
          : urgent > 0
          ? '${plural(urgent, 'urgence', 'urgences')} à régler'
          : '${plural(alerts.length, 'point', 'points')} à surveiller',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (alerts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.lg),
              child: Row(
                children: [
                  Icon(LucideIcons.circleCheck, size: 18, color: c.ok),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      'Rien ne demande d’action pour l’instant.',
                      style: AmpereType.bodyDesktop.copyWith(color: c.ink2),
                    ),
                  ),
                ],
              ),
            ),
          for (final (urgency, icon, text, destination) in shown)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: destination == null
                  ? null
                  : () => goToDestination(ref, destination),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(vertical: Space.sm),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.lineSoft)),
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: toneOf(urgency).foreground(c)),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Text(
                        text,
                        style: AmpereType.bodyDesktop.copyWith(color: c.ink),
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    StatusPill(
                      label: switch (urgency) {
                        Urgency.urgent => 'Urgent',
                        Urgency.watch => 'À surveiller',
                        Urgency.work => 'En cours',
                      },
                      tone: toneOf(urgency),
                    ),
                    if (destination != null) ...[
                      const SizedBox(width: Space.xs),
                      Icon(LucideIcons.chevronRight, size: 16, color: c.ink3),
                    ],
                  ],
                ),
              ),
            ),
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text(
                  'Voir ${plural(hidden, 'autre point', 'autres points')}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Meilleurs produits (30 jours pour l'admin, le jour pour un vendeur).
class TopProductsCard extends StatelessWidget {
  const TopProductsCard({super.key, required this.sales});

  final DashboardSales? sales;

  @override
  Widget build(BuildContext context) {
    final s = sales;
    return AnalyticsCard(
      title: 'Meilleurs produits',
      subtitle: (s?.last30Days.length ?? 0) > 1
          ? '30 derniers jours'
          : 'Aujourd’hui',
      child: RankBars(
        items: [
          for (final (i, p) in (s?.topProducts ?? const <DashboardTopProduct>[])
              .indexed)
            RankItem(
              label: '${i + 1}. ${p.name}',
              value: p.revenueTtc,
              detail: '× ${p.quantity}',
            ),
        ],
        format: _money,
        emptyMessage: 'Aucune vente sur la période.',
      ),
    );
  }
}

/// État du stock en anneau : 3 parts, couleurs d'ÉTAT et libellés.
class StockStateCard extends ConsumerWidget {
  const StockStateCard({super.key, required this.stock, required this.to});

  final DashboardStock stock;
  final String? Function(String) to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AmpereColors.of(context);
    // « Sous le seuil » compte aussi les épuisés : on les sépare.
    final out = stock.outOfStockCount;
    final low = (stock.lowCount - out).clamp(0, stock.lowCount);
    return AnalyticsCard(
      title: 'État du stock',
      subtitle: 'Produits actifs',
      action: _GoTo(label: 'Stock', to: to('Stock')),
      child: DonutChart(
        centerLabel: 'produits',
        parts: [
          SharePart('En ordre', stock.okCount, color: c.ok),
          SharePart('Sous le seuil', low, color: c.warn),
          SharePart('Épuisés', out, color: c.error),
        ],
      ),
    );
  }
}

/// Jours forts : CA moyen par jour de la semaine sur 12 semaines.
class WeekdayCard extends ConsumerWidget {
  const WeekdayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AmpereColors.of(context);
    final profile = ref.watch(weekdayProfileProvider);
    return AnalyticsCard(
      title: 'Jours forts',
      subtitle: 'CA moyen par jour, 12 dernières semaines',
      child: switch (profile) {
        AsyncValue(:final value?) => Builder(
          builder: (context) {
            final days = daysOf(lastDays(84));
            final avg = weekdayAverages(value.byDay, days);
            final best = avg.fold<int>(0, (m, v) => v > m ? v : m);
            final k = best <= 0 ? -1 : avg.indexOf(best);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HeatStrip(labels: weekdayLabels, values: avg, format: compactDA),
                const SizedBox(height: Space.lg),
                Text(
                  k < 0
                      ? 'Pas encore assez de ventes pour dégager un jour fort.'
                      : 'Le ${_weekdayName(k)} est le jour le plus fort : '
                            '${formatDA(best)} en moyenne.',
                  style: AmpereType.bodyDesktop.copyWith(color: c.ink2),
                ),
              ],
            );
          },
        ),
        AsyncError() => const AnalyticsEmpty(message: 'Indisponible.'),
        _ => const SkeletonBlock(height: 90),
      },
    );
  }
}

String _weekdayName(int k) => const [
  'dimanche',
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
][k];

/// La situation du magasin à l'instant (sans période) : caisse, stock,
/// dettes fournisseurs, tâches.
class _NowRow extends ConsumerWidget {
  const _NowRow({required this.summary, required this.user, required this.to});

  final DashboardSummary summary;
  final AuthUser user;
  final String? Function(String) to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(String label) {
      final target = to(label);
      if (target != null) goToDestination(ref, target);
    }

    final stockValue = ref.watch(stockValueProvider);
    return KpiGrid(
      children: [
        if (summary.sales case final s?)
          KpiCard(
            label: 'CA du jour',
            value: s.revenueTtc,
            format: _money,
            hint: '${s.count} vente(s) validée(s)',
            onTap: () => open('Vente'),
          ),
        if (summary.cash case final cash?)
          KpiCard(
            label: 'Caisse',
            value: cash.currentAmount,
            valueText: cash.open ? null : 'Fermée',
            format: _money,
            hint: cash.open ? 'dans le tiroir' : 'ouverte au 1er encaissement',
            hintTone: cash.open ? null : StatusTone.warn,
            onTap: () => open('Vente'),
          ),
        KpiCard(
          label: 'Valeur du stock',
          value: stockValue.value?.atCost ?? 0,
          valueText: switch (stockValue) {
            AsyncData() => null,
            AsyncError() => '—',
            _ => '…',
          },
          format: _money,
          hint: switch (stockValue) {
            AsyncData(:final value) =>
              'au prix d’achat · ${formatDA(value.atSale)} à la vente',
            _ => 'au prix d’achat',
          },
          onTap: () => open('Stock'),
        ),
        if (summary.suppliers case final suppliers?)
          KpiCard(
            label: 'Dettes fournisseurs',
            value: suppliers.debt,
            format: _money,
            hint: suppliers.debt > 0 ? 'à payer' : 'tout est réglé',
            onTap: () => open('Fournisseurs'),
          ),
        if (summary.tasks case final tasks?)
          KpiCard(
            label: 'Mes tâches',
            value: tasks.open,
            format: _count,
            hint: tasks.late == 0 ? 'aucune en retard' : '${tasks.late} en retard',
            hintTone: tasks.late > 0 ? StatusTone.error : null,
            onTap: () => open('Tâches'),
          ),
      ],
    );
  }
}

/// Produits à réapprovisionner : tableau triable, état en pastille.
class LowStockCard extends ConsumerWidget {
  const LowStockCard({super.key, required this.rows, required this.destination});

  final List<DashboardLowStock> rows;
  final String? destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    double qty(String q) => double.tryParse(q) ?? 0;
    final target = destination;
    return AnalyticsCard(
      title: 'À réapprovisionner · ${plural(rows.length, 'produit', 'produits')}',
      subtitle: 'Épuisés ou sous leur seuil, les plus urgents d’abord',
      action: _GoTo(label: 'Stock', to: target),
      child: SortableTable<DashboardLowStock>(
        rows: rows,
        searchable: false,
        onRowTap: target == null ? null : (_) => goToDestination(ref, target),
        columns: [
          TableCol(
            label: 'Produit',
            flex: 4,
            minWidth: 160,
            text: (r) => r.name,
            sortKey: (r) => r.name.toLowerCase(),
          ),
          TableCol(
            label: 'Reste',
            numeric: true,
            text: (r) => r.quantity,
            sortKey: (r) => qty(r.quantity),
          ),
          TableCol(
            label: 'Seuil',
            numeric: true,
            text: (r) => r.minThreshold,
            sortKey: (r) => qty(r.minThreshold),
          ),
          TableCol(
            label: 'État',
            minWidth: 120,
            text: (r) => qty(r.quantity) <= 0 ? 'Épuisé' : 'Sous le seuil',
            cell: (context, r) => qty(r.quantity) <= 0
                ? const StatusPill(label: 'Épuisé', tone: StatusTone.error)
                : const StatusPill(label: 'Sous le seuil', tone: StatusTone.warn),
          ),
        ],
      ),
    );
  }
}

/// Tableau de bord du VENDEUR et du MAGASINIER : le résumé du jour, sans
/// période (le serveur ne leur donne que le jour même).
class StaffDashboard extends ConsumerWidget {
  const StaffDashboard({super.key, required this.summary, required this.user});

  final DashboardSummary summary;
  final AuthUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = destinationGuard(user);
    final alerts = alertsOf(summary, to);
    final sales = summary.sales;
    final stock = summary.stock;
    final tasks = summary.tasks;
    final purchases = summary.purchases;
    final transfers = depotEnabled ? summary.transfers : null;
    void open(String label) {
      final target = to(label);
      if (target != null) goToDestination(ref, target);
    }

    final kpis = [
      if (sales != null)
        KpiCard(
          label: 'Chiffre d’affaires du jour',
          value: sales.revenueTtc,
          format: _money,
          highlight: true,
          hint: '${sales.count} vente(s) validée(s)',
        ),
      // À partir de 2 ventes (avec une seule, il répète le CA).
      if (sales != null && sales.count > 1 && sales.revenueTtc > 0)
        KpiCard(
          label: 'Panier moyen',
          value: averageOf(sales.revenueTtc, sales.count),
          format: _money,
          hint: 'par vente aujourd’hui',
        ),
      if (summary.cash case final cash?)
        KpiCard(
          label: 'Ma caisse',
          value: cash.currentAmount,
          valueText: cash.open ? null : 'Fermée',
          format: _money,
          hint: cash.open ? 'dans le tiroir' : 'ouvrez-la avant d’encaisser',
          hintTone: cash.open ? null : StatusTone.warn,
          onTap: () => open('Vente'),
        ),
      if (stock != null)
        KpiCard(
          label: 'Alertes de stock',
          value: stock.lowCount,
          format: _count,
          hint: stock.outOfStockCount == 0
              ? 'Aucune rupture'
              : '${stock.outOfStockCount} en rupture',
          hintTone: stock.outOfStockCount > 0 ? StatusTone.error : null,
          onTap: () => open('Stock'),
        ),
      if (tasks != null)
        KpiCard(
          label: 'Mes tâches',
          value: tasks.open,
          format: _count,
          hint: tasks.late == 0 ? 'Aucune en retard' : '${tasks.late} en retard',
          hintTone: tasks.late > 0 ? StatusTone.error : null,
          onTap: () => open('Tâches'),
        ),
      if (purchases != null)
        KpiCard(
          label: 'Commandes à recevoir',
          value: purchases.toReceive,
          format: _count,
          hint: 'livraisons attendues',
          onTap: () => open('Achats'),
        ),
      if (transfers != null)
        KpiCard(
          label: 'Transferts',
          value: transfers.toPrepare,
          format: _count,
          hint: '${transfers.inTransit} en route',
          onTap: () => open('Transferts'),
        ),
    ];

    if (kpis.isEmpty && summary.margin == null) {
      return const ScreenStateView(
        status: ScreenStatus.empty,
        title: 'Rien à résumer',
        message:
            'Ce compte n’a accès à aucun des chiffres de l’accueil. '
            'Demandez à l’administrateur les droits qui vous manquent.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(children: kpis.take(6).toList()),
        const SizedBox(height: Space.lg),
        Grid12(
          items: [
            GridItem(AttentionPanel(alerts: alerts), span: 6),
            if (sales != null)
              GridItem(TopProductsCard(sales: sales), span: 6)
            else if (stock != null)
              GridItem(StockStateCard(stock: stock, to: to), span: 6),
          ],
        ),
        if (sales != null && stock != null) ...[
          const SizedBox(height: Space.lg),
          Grid12(items: [GridItem(StockStateCard(stock: stock, to: to), span: 6)]),
        ],
        if (stock != null && stock.low.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          LowStockCard(rows: stock.low, destination: to('Stock')),
        ],
      ],
    );
  }
}
