import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart';
import '../../../ui/widgets/period_filter.dart';
import '../../business_reports/data/business_report_models.dart';
import '../../business_reports/data/business_reports_api.dart';
import '../data/dashboard_api.dart';
import '../data/dashboard_models.dart';

/// Résumé d'accueil du compte connecté, lu EN LIGNE.
///
/// Il n'est pas gardé sur l'appareil : un tableau de bord périmé donnerait un
/// CA et des alertes faux, ce qu'aucun bandeau ne rachète. Hors réseau, l'écran
/// le dit et propose les raccourcis, qui marchent hors ligne (la vente le fait
/// déjà). Relu au RETOUR du réseau.
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  return ref.watch(dashboardApiProvider).summary();
});

/// Période du tableau de bord (refonte du 2026-12-30) : 7 jours par défaut,
/// la semaine se lit d'un coup d'œil et se compare à la précédente.
class DashboardPeriodController extends Notifier<HistoryPeriod> {
  @override
  HistoryPeriod build() => lastDays(7);

  void set(HistoryPeriod period) => state = period;
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodController, HistoryPeriod>(
      DashboardPeriodController.new,
    );

/// Comparaison avec la période précédente (pointillés gris).
class CompareController extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool value) => state = value;
}

final dashboardCompareProvider = NotifierProvider<CompareController, bool>(
  CompareController.new,
);

/// Rapport de la période choisie et de la précédente.
typedef PeriodReports = ({SalesReport current, SalesReport? previous});

/// ADMIN SEUL : le CA et la marge de la période viennent du rapport
/// d'activité (`/reports/sales`, gardé ADMIN par le serveur). Les autres
/// comptes gardent le résumé du jour de `/dashboard`.
final dashboardReportsProvider = FutureProvider.autoDispose<PeriodReports>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  final api = ref.watch(businessReportsApiProvider);
  final period = ref.watch(dashboardPeriodProvider);
  final compare = ref.watch(dashboardCompareProvider);
  final before = previousPeriod(period);
  final results = await Future.wait([
    api.sales(from: period.from, to: period.to),
    if (compare) api.sales(from: before.from, to: before.to),
  ]);
  return (current: results.first, previous: compare ? results.last : null);
});

/// Jours forts : 12 semaines entières, quelle que soit la période choisie
/// (une moyenne par jour de la semaine demande plusieurs semaines).
final weekdayProfileProvider = FutureProvider.autoDispose<SalesReport>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  final range = lastDays(84);
  return ref
      .watch(businessReportsApiProvider)
      .sales(from: range.from, to: range.to);
});
