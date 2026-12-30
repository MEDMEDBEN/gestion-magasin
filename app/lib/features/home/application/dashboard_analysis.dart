import '../../../core/dates.dart';
import '../../../core/money.dart';
import '../../../ui/widgets/period_filter.dart';
import '../../business_reports/data/business_report_models.dart';

/// Calculs du tableau de bord et des rapports (refonte du 2026-12-30).
/// Fonctions pures, testées seules. L'argent reste en ENTIERS (règle 4) :
/// aucune étape ne passe par un `double`.

/// Les jours `AAAA-MM-JJ` d'une période, bornes incluses.
List<String> daysOf(HistoryPeriod period) {
  final from = DateTime.tryParse(period.from ?? '');
  final to = DateTime.tryParse(period.to ?? '') ?? from;
  if (from == null || to == null || to.isBefore(from)) return const [];
  final n = to.difference(from).inDays + 1;
  // Midi : jamais de glissement de jour au changement d'heure.
  final start = DateTime(from.year, from.month, from.day, 12);
  return [
    for (var i = 0; i < n; i++) isoDay(start.add(Duration(days: i))),
  ];
}

/// Une grandeur par jour, alignée sur `days` (0 les jours sans vente : le
/// serveur ne rend que les jours actifs).
List<int> seriesOf(
  List<SalesByDay> byDay,
  List<String> days,
  int Function(SalesByDay day) pick,
) {
  final map = {for (final d in byDay) d.date: d};
  return [for (final d in days) map[d] == null ? 0 : pick(map[d]!)];
}

/// Panier moyen arrondi au centime, `0` sans vente.
Money averageOf(Money total, int count) =>
    count <= 0 ? 0 : (total * 2 + count) ~/ (count * 2);

/// Applique `pct` % (entier, négatif possible) à un montant, arrondi.
Money scalePct(Money value, int pct) {
  final n = value * (100 + pct);
  return n >= 0 ? (n + 50) ~/ 100 : -((-n + 50) ~/ 100);
}

/// Jours de la semaine dans l'ordre d'Algérie (la semaine part du dimanche).
const weekdayLabels = ['Dim', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'];

/// CA moyen par jour de la semaine (dimanche d'abord) sur `days` : chaque
/// jour de la période compte, même sans vente (sinon la moyenne ment).
List<Money> weekdayAverages(List<SalesByDay> byDay, List<String> days) {
  final totals = List<int>.filled(7, 0);
  final counts = List<int>.filled(7, 0);
  final map = {for (final d in byDay) d.date: d.revenueHt};
  for (final day in days) {
    final date = DateTime.parse(day);
    final k = date.weekday % 7; // DateTime : lundi = 1 … dimanche = 7.
    totals[k] += map[day] ?? 0;
    counts[k]++;
  }
  return [for (var k = 0; k < 7; k++) averageOf(totals[k], counts[k])];
}

/// Leviers de la simulation, en pour cent entiers.
class SimulationLevers {
  const SimulationLevers({this.price = 0, this.volume = 0, this.discount = 0});

  /// Hausse (ou baisse) des prix de vente.
  final int price;

  /// Hausse (ou baisse) du nombre d'articles vendus.
  final int volume;

  /// Remise moyenne accordée en plus.
  final int discount;

  bool get isNeutral => price == 0 && volume == 0 && discount == 0;

  SimulationLevers copyWith({int? price, int? volume, int? discount}) =>
      SimulationLevers(
        price: price ?? this.price,
        volume: volume ?? this.volume,
        discount: discount ?? this.discount,
      );

  /// Un montant de CA sous ces leviers : prix, puis volume, puis remise.
  Money revenue(Money value) =>
      scalePct(scalePct(scalePct(value, price), volume), -discount);
}

/// Résultat d'une simulation sur les totaux d'une période.
class SimulationResult {
  const SimulationResult({
    required this.revenue,
    required this.margin,
    required this.count,
    required this.basket,
  });

  final Money revenue;

  /// `null` : aucun coût connu, comme le rapport (jamais 0 inventé).
  final Money? margin;
  final int count;
  final Money basket;
}

/// Ce que la période aurait donné sous `levers`. La marge suit la règle du
/// rapport : elle ne porte que sur le CA des produits au coût connu, et le
/// coût ne bouge qu'avec le volume (le prix d'achat reste le dernier).
SimulationResult simulate(SalesReportTotals totals, SimulationLevers levers) {
  final revenue = levers.revenue(totals.revenueHt);
  final cost = totals.costHt;
  final margin = cost == null || totals.marginHt == null
      ? null
      : levers.revenue(totals.revenueHt - totals.uncostedRevenueHt) -
            scalePct(cost, levers.volume);
  final count = scalePct(totals.count, levers.volume);
  return SimulationResult(
    revenue: revenue,
    margin: margin,
    count: count,
    basket: averageOf(revenue, count),
  );
}

/// Taux de marge en pour cent, arrondi ; `null` si inconnu.
int? marginRate(Money? margin, Money costedRevenue) =>
    margin == null || costedRevenue <= 0
    ? null
    : (margin * 100 / costedRevenue).round();
