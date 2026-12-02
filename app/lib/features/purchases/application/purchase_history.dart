import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/data/catalog_models.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../receptions/data/receptions_api.dart';
import '../../receptions/data/receptions_models.dart';

/// HISTORIQUE DES ACHATS (demande MEDMEDBEN du 2026-12-02) : ce qui a été
/// REÇU — achat direct (panier) comme livraison d'une commande —, le reçu
/// faisant foi comme pour la dette. Regroupé par JOUR, le plus récent en tête.
class PurchaseDay {
  PurchaseDay(this.day, this.receptions);

  final DateTime day;
  final List<Reception> receptions;

  int get total => receptions.fold(0, (sum, r) => sum + r.totalTtc);
  Iterable<ReceptionLine> get lines => receptions.expand((r) => r.lines);
}

/// Réceptions regroupées par jour LOCAL, le plus récent en tête.
List<PurchaseDay> groupByDay(List<Reception> receptions) {
  final byDay = <DateTime, List<Reception>>{};
  for (final r in receptions) {
    final local = r.receivedAt.toLocal();
    (byDay[DateTime(local.year, local.month, local.day)] ??= []).add(r);
  }
  return [for (final e in byDay.entries) PurchaseDay(e.key, e.value)]
    ..sort((a, b) => b.day.compareTo(a.day));
}

typedef PurchaseHistory = ({
  List<PurchaseDay> days,
  Map<String, Product> products,
});

/// Les 200 derniers achats (d'un fournisseur, ou de tous : `null`), avec les
/// produits du catalogue local pour leurs noms. Relu après chaque achat
/// validé (`submitPurchase`).
final purchaseHistoryProvider = FutureProvider.autoDispose
    .family<PurchaseHistory, String?>((ref, supplierId) async {
      final receptions = await ref
          .watch(receptionsApiProvider)
          .list(supplierId: supplierId, limit: 200);
      final products = await ref
          .watch(catalogRepositoryProvider)
          .watchProducts(includeInactive: true)
          .first;
      return (
        days: groupByDay(receptions),
        products: {for (final p in products) p.id: p},
      );
    });

const _weekdays = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];
const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// « Lundi 1 décembre 2026 ».
String longDay(DateTime d) {
  final day = _weekdays[d.weekday - 1];
  return '${day[0].toUpperCase()}${day.substring(1)} ${d.day} '
      '${_months[d.month - 1]} ${d.year}';
}
