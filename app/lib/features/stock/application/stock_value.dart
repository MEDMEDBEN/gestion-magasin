import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/quantity.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import 'stock_controller.dart';

/// VALEUR DU STOCK (demande MEDMEDBEN du 2026-11-30) : pour chaque produit,
/// quantité × prix, additionnée. Deux prix : le dernier prix d'achat (ce que
/// le stock a coûté, règle 5) et le prix de vente du tarif par défaut (ce
/// qu'il rapportera) ; la différence = marge potentielle. Centimes (règle 4).
class StockValue {
  const StockValue({
    required this.atCost,
    required this.atSale,
    required this.references,
    required this.withoutCost,
    required this.withoutPrice,
  });

  final int atCost;
  final int atSale;

  /// Produits en stock (quantité > 0).
  final int references;

  /// Produits en stock sans prix d'achat / sans prix de vente : hors total.
  final int withoutCost;
  final int withoutPrice;

  int get margin => atSale - atCost;
}

/// Quantité × prix unitaire, en centimes arrondis.
int lineValue(Quantity quantity, int unitPrice) =>
    (quantity * Quantity.fromInt(unitPrice)).round().toBigInt().toInt();

/// Une quantité négative (vendu d'avance) ne vaut rien : comme le rapport
/// de stock du serveur, seuls les produits en stock comptent.
StockValue computeStockValue(
  Iterable<Product> products,
  Map<String, ProductStock> stock,
  String? defaultTierId,
) {
  var atCost = 0, atSale = 0, references = 0, withoutCost = 0;
  var withoutPrice = 0;
  for (final product in products) {
    final quantity = stock[product.id]?.total ?? Quantity.zero;
    if (quantity <= Quantity.zero) continue;
    references++;
    final cost = product.lastPurchasePriceHt;
    if (cost == null) {
      withoutCost++;
    } else {
      atCost += lineValue(quantity, cost);
    }
    final price = product.salePriceHt(defaultTierId);
    if (price == null) {
      withoutPrice++;
    } else {
      atSale += lineValue(quantity, price);
    }
  }
  return StockValue(
    atCost: atCost,
    atSale: atSale,
    references: references,
    withoutCost: withoutCost,
    withoutPrice: withoutPrice,
  );
}

/// Valeur du stock complet (produits actifs). Hors ligne : en erreur (le
/// stock se lit en ligne, un chiffre périmé serait trompeur).
final stockValueProvider = FutureProvider.autoDispose<StockValue>((ref) async {
  final stock = await ref.watch(stockByProductProvider.future);
  final products = await ref.watch(activeProductsProvider.future);
  final tiers = ref.watch(priceTiersProvider).value ?? const <PriceTier>[];
  return computeStockValue(
    products,
    stock,
    tiers.where((t) => t.isDefault).firstOrNull?.id,
  );
});

/// La valeur du stock est réservée à l'ADMIN (demande du 2026-11-30).
final isAdminProvider = Provider<bool>(
  (ref) => switch (ref.watch(authControllerProvider).value) {
    AuthSignedIn(:final user) => user.hasRole('ADMIN'),
    _ => false,
  },
);
