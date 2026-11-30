import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/features/catalog/data/catalog_models.dart';
import 'package:gestion_magasin/features/stock/application/stock_controller.dart';
import 'package:gestion_magasin/features/stock/application/stock_value.dart';
import 'package:gestion_magasin/features/stock/data/stock_models.dart';

import 'support/catalog_fakes.dart';

ProductStock _qty(String productId, String quantity) => ProductStock([
  StockLevel(
    productId: productId,
    locationId: 'magasin',
    quantity: Decimal.parse(quantity),
    reservedQuantity: Decimal.zero,
    inTransitQuantity: Decimal.zero,
    availableQuantity: Decimal.parse(quantity),
  ),
]);

Product _priced(String id, {int? cost, int? sale}) => product(id: id).copyWith(
  lastPurchasePriceHt: cost,
  prices: [
    if (sale != null) ProductPriceLine(priceTierId: 'detail', priceHt: sale),
  ],
);

void main() {
  // 2026-11-30 : valeur du stock = Σ quantité × prix, en centimes (règle 4).
  test('Σ quantité × prix, au prix d’achat et au prix de vente', () {
    final value = computeStockValue(
      [
        _priced('a', cost: 120000, sale: 150000), // 3 × → 3 600 / 4 500 DA
        _priced('b', cost: 2500, sale: 4000), // 12,5 m × → 312,50 / 500 DA
      ],
      {'a': _qty('a', '3'), 'b': _qty('b', '12.5')},
      'detail',
    );
    expect(value.atCost, 3 * 120000 + 31250);
    expect(value.atSale, 3 * 150000 + 50000);
    expect(value.margin, value.atSale - value.atCost);
    expect(value.references, 2);
  });

  test('arrondi au centime près, jamais de virgule flottante', () {
    // 0,333 m × 1,01 DA = 0,33633 DA → 34 centimes (arrondi).
    expect(lineValue(Decimal.parse('0.333'), 101), 34);
  });

  test('stock nul ou négatif : hors total ; sans prix : compté à part', () {
    final value = computeStockValue(
      [
        _priced('neg', cost: 1000, sale: 2000),
        _priced('zero', cost: 1000, sale: 2000),
        _priced('nocost', sale: 2000),
        _priced('noprice', cost: 1000),
        _priced('absent', cost: 1000, sale: 2000), // aucune ligne de stock
      ],
      {
        'neg': _qty('neg', '-4'),
        'zero': _qty('zero', '0'),
        'nocost': _qty('nocost', '2'),
        'noprice': _qty('noprice', '5'),
      },
      'detail',
    );
    expect(value.references, 2);
    expect(value.atCost, 5 * 1000);
    expect(value.atSale, 2 * 2000);
    expect(value.withoutCost, 1);
    expect(value.withoutPrice, 1);
  });
}
