import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/business_report_models.dart';
import '../data/business_reports_api.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart' show previousPeriod;
import '../../../ui/widgets/period_filter.dart';

/// Période demandée par l'écran : raccourcis ou DATES PRÉCISES (demande
/// MEDMEDBEN du 2026-10-05). Toujours bornée (pas de « Tout ») : le serveur
/// borne de toute façon à 730 jours.
class ReportRangeController extends Notifier<HistoryPeriod> {
  @override
  HistoryPeriod build() => lastDays(30);

  void set(HistoryPeriod period) => state = period;
}

final reportRangeProvider =
    NotifierProvider<ReportRangeController, HistoryPeriod>(
      ReportRangeController.new,
    );

/// Bornes envoyées : la période choisie, complétée au besoin (30 jours).
({String from, String to}) boundsOf(HistoryPeriod period) {
  final fallback = rangeFor(30);
  return (from: period.from ?? fallback.from, to: period.to ?? fallback.to);
}

/// Bornes envoyées au serveur pour une fenêtre de N jours révolus, aujourd'hui
/// INCLUS — le serveur traite `to` comme inclusif.
({String from, String to}) rangeFor(int days, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final day = DateTime(today.year, today.month, today.day);
  String iso(DateTime value) => value.toIso8601String().substring(0, 10);
  return (from: iso(day.subtract(Duration(days: days - 1))), to: iso(day));
}

final salesReportProvider = FutureProvider.autoDispose<SalesReport>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  final range = boundsOf(ref.watch(reportRangeProvider));
  return ref
      .watch(businessReportsApiProvider)
      .sales(from: range.from, to: range.to);
});

/// Le stock n'a PAS de période : c'est un état, pas un flux. Il ne dépend donc
/// pas de `reportRangeProvider` — changer la fenêtre ne doit pas le relire.
final stockReportProvider = FutureProvider.autoDispose<StockReport>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  return ref.watch(businessReportsApiProvider).stock();
});

final purchasesReportProvider = FutureProvider.autoDispose<PurchasesReport>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  final range = boundsOf(ref.watch(reportRangeProvider));
  return ref
      .watch(businessReportsApiProvider)
      .purchases(from: range.from, to: range.to);
});

/// Comparaison avec la période précédente (refonte du 2026-12-30).
class ReportCompareController extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool value) => state = value;
}

final reportCompareProvider = NotifierProvider<ReportCompareController, bool>(
  ReportCompareController.new,
);

/// Ventes de la période juste avant (même longueur) ; `null` sans
/// comparaison. Même garde ADMIN que le rapport.
final previousSalesReportProvider = FutureProvider.autoDispose<SalesReport?>((
  ref,
) async {
  ref.watch(currentUserIdProvider);
  ref.watch(serverReachableProvider);
  if (!ref.watch(reportCompareProvider)) return null;
  final range = boundsOf(ref.watch(reportRangeProvider));
  final before = previousPeriod((from: range.from, to: range.to));
  return ref
      .watch(businessReportsApiProvider)
      .sales(from: before.from, to: before.to);
});
