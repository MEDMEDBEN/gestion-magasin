import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:decimal/decimal.dart';
import 'package:gestion_magasin/features/receptions/data/receptions_models.dart';
import 'package:gestion_magasin/features/purchases/application/purchase_history.dart';
import 'package:gestion_magasin/ui/widgets/ampere_controls.dart';
import 'package:gestion_magasin/core/error/api_exception.dart';
import 'package:gestion_magasin/core/file_export.dart';
import 'package:gestion_magasin/core/money.dart';
import 'package:gestion_magasin/data/models/page_meta.dart';
import 'package:gestion_magasin/features/catalog/application/catalog_controller.dart';
import 'package:gestion_magasin/features/catalog/data/catalog_models.dart';
import 'package:gestion_magasin/features/auth/data/auth_models.dart';
import 'package:gestion_magasin/features/purchases/data/purchases_api.dart';
import 'package:gestion_magasin/features/purchases/data/purchases_models.dart';
import 'package:gestion_magasin/features/suppliers/data/suppliers_api.dart';
import 'package:gestion_magasin/features/suppliers/data/suppliers_models.dart';
import 'package:gestion_magasin/features/suppliers/presentation/suppliers_screen.dart';
import 'package:gestion_magasin/ui/navigation.dart';
import 'package:gestion_magasin/ui/theme/app_theme.dart';

import 'support/catalog_fakes.dart';
import 'support/fakes.dart';

class _FakeSuppliersApi extends SuppliersApi {
  final returnsSent = <Map<String, Object?>>[];

  @override
  Future<Map<String, dynamic>> returnGoods(Map<String, Object?> body) async {
    returnsSent.add(body);
    return {'id': 'rf1', 'number': 'RF-2026-00001', 'totalTtc': 428400};
  }

  _FakeSuppliersApi() : super(Dio());

  Map<String, Object?>? payment;
  final List<String> keys = [];

  /// Nombre d'échecs réseau à simuler avant d'accepter le paiement.
  int failuresBeforeSuccess = 0;
  Map<String, Object?>? saved;

  final _suppliers = [
    const Supplier(
      id: 's1',
      name: 'Sonelec',
      phone: '0550 11 22 33',
      contactName: 'M. Rahmani',
      openingBalance: 500000,
      paidAmount: 200000,
      balanceDue: 300000,
      isActive: true,
    ),
    const Supplier(
      id: 's2',
      name: 'Câbles du Sud',
      openingBalance: 0,
      paidAmount: 0,
      balanceDue: 0,
      isActive: true,
    ),
  ];

  @override
  Future<SupplierPage> list({
    String? query,
    bool includeInactive = false,
  }) async {
    final match = query == null
        ? _suppliers
        : _suppliers
              .where((s) => s.name.toLowerCase().contains(query.toLowerCase()))
              .toList();
    return SupplierPage(
      data: match,
      meta: PageMeta(page: 1, limit: 200, total: match.length),
    );
  }

  @override
  Future<SupplierPayment> pay(Map<String, Object?> fields) async {
    payment = fields;
    keys.add(fields['clientMutationId']! as String);
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess--;
      // Délai dépassé : on ne sait pas si le serveur a appliqué le paiement.
      throw const ApiException(statusCode: 0, message: 'Délai dépassé');
    }
    final amount = fields['amount']! as int;
    return SupplierPayment(
      id: fields['clientMutationId']! as String,
      supplierId: fields['supplierId']! as String,
      amount: amount,
      method: fields['fromCash'] == true ? 'ESPECES' : 'VIREMENT',
      fromCash: fields['fromCash']! as bool,
      paidAt: DateTime.utc(2026, 9, 16),
      balanceDue: 300000 - amount,
    );
  }

  @override
  Future<Supplier> create(Map<String, Object?> fields) async {
    saved = fields;
    return _suppliers.first;
  }

  @override
  Future<Supplier> update(String id, Map<String, Object?> fields) async {
    saved = fields;
    return _suppliers.first;
  }

  @override
  Future<SupplierStats> stats(String supplierId) async => SupplierStats(
    productCount: 4,
    deliveriesWithDate: 4,
    deliveriesOnTime: 3,
    prices: [
      SupplierProductPrice(
        productId: 'p1',
        name: 'Disjoncteur',
        sku: 'DIS-16A',
        receptions: 3,
        firstPriceHt: 100000,
        previousPriceHt: 110000,
        lastPriceHt: 115000,
        lastReceivedAt: DateTime.utc(2026, 9, 20, 10),
      ),
    ],
  );

  final exports = <String>[];

  @override
  Future<ExportedFile> supplierStatement(String id, ExportFormat format) async {
    exports.add('relevé $id ${format.name}');
    return ExportedFile(Uint8List(1), 'releve-fournisseur.${format.name}');
  }

  @override
  Future<ExportedFile> exportSuppliers(
    ExportFormat format, {
    bool debtOnly = false,
  }) async {
    exports.add('${format.name} debtOnly=$debtOnly');
    return ExportedFile(Uint8List(1), 'dettes-fournisseurs.${format.name}');
  }
}

/// Commandes du fournisseur : le filtre part au SERVEUR.
class _FakePurchasesApi extends PurchasesApi {
  _FakePurchasesApi() : super(Dio());

  final asked = <String?>[];

  @override
  Future<PurchaseOrderPage> list({
    int limit = 200,
    String? supplierId,
    String? from,
    String? to,
  }) async {
    asked.add(supplierId);
    final order = PurchaseOrder(
      id: 'po1',
      number: 'CMD-2026-00007',
      supplierId: 's1',
      status: PurchaseStatus.confirmed,
      orderDate: DateTime(2026, 9, 20),
      totalHt: 100000,
      totalTax: 19000,
      totalTtc: 119000,
      updatedAt: DateTime(2026, 9, 20),
      lines: const [],
    );
    return PurchaseOrderPage(
      data: [order],
      meta: PageMeta(page: 1, limit: limit, total: 1),
    );
  }
}

AuthUser _admin({bool purchases = true}) => authUser(
  id: 'a',
  roles: const ['ADMIN'],
  permissions: [
    'supplier.read',
    'supplier.write',
    'supplier.payment.create',
    if (purchases) 'purchase.create',
    if (purchases) 'reception.create',
  ],
);

final _purchases = _FakePurchasesApi();
final _historyAsked = <String?>[];

Future<_FakeSuppliersApi> _pump(WidgetTester tester, AuthUser user) async {
  useScreenSize(tester, const Size(500, 1000));
  final api = _FakeSuppliersApi();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        suppliersApiProvider.overrideWithValue(api),
        purchasesApiProvider.overrideWithValue(_purchases),
        purchaseHistoryProvider.overrideWith((ref, supplierId) async {
          _historyAsked.add(supplierId);
          return (
            days: groupByDay([
              Reception(
                id: 'r1',
                number: 'REC-2026-00012',
                supplierId: 's1',
                locationId: 'magasin',
                receivedAt: DateTime.utc(2026, 12, 1, 9),
                totalTtc: 119000,
                lines: [
                  ReceptionLine(
                    id: 'l1',
                    productId: 'p1',
                    receivedQuantity: Decimal.fromInt(7),
                    unitPriceHt: 17000,
                    lineTotalHt: 119000,
                    lineTotalTtc: 119000,
                  ),
                ],
              ),
            ]),
            products: {'p1': product(id: 'p1', name: 'Disjoncteur')},
          );
        }),
        activeProductsProvider.overrideWith(
          (ref) => Stream.value([product(id: 'p1', name: 'Disjoncteur')]),
        ),
        locationsProvider.overrideWith(
          (ref) => Stream.value([
            // Quantité unique (2026-11-23) : le dépôt n'est plus proposé.
            for (final (id, code, name, type) in [
              ('magasin', 'MAG', 'Magasin', 'MAGASIN'),
              ('depot', 'DEP', 'Dépôt', 'DEPOT'),
            ])
              StorageLocation(
                id: id,
                code: code,
                name: name,
                type: type,
                isActive: true,
                updatedAt: DateTime.utc(2026),
              ),
          ]),
        ),
        saveExportProvider.overrideWithValue(
          (file) async => 'C:/Téléchargements/${file.filename}',
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.mobile(dark: true),
        home: Scaffold(body: SuppliersScreen(user: user)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  /// Le vendeur n'accède pas à cet écran ; ici, l'export des dettes demande
  /// bien le filtre au SERVEUR, qui applique la garde de la liste.
  testWidgets('export des dettes fournisseurs : filtre demandé au serveur', (
    tester,
  ) async {
    final api = await _pump(tester, _admin());

    await tester.tap(find.byTooltip('Exporter'));
    await tester.pumpAndSettle();
    // Un seul bouton : le menu dit QUOI avant de dire le format.
    expect(find.text('Fournisseurs'), findsWidgets);
    expect(find.text('Dettes fournisseurs'), findsOneWidget);
    await tester.tap(find.text('   CSV').last);
    await tester.pumpAndSettle();

    expect(api.exports, ['csv debtOnly=true']);
    expect(
      find.text(
        'Enregistré sur ce poste : C:/Téléchargements/dettes-fournisseurs.csv',
      ),
      findsOneWidget,
    );
  });

  testWidgets('liste : dette affichée, « à jour » sans dette', (tester) async {
    await _pump(tester, _admin());

    expect(find.text('Sonelec'), findsOneWidget);
    expect(find.text('Dette ${formatDA(300000)}'), findsOneWidget);
    expect(find.text('À jour'), findsOneWidget);
  });

  testWidgets('paiement hors caisse : montant et choix envoyés au serveur', (
    tester,
  ) async {
    final api = await _pump(tester, _admin());

    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Versement'));
    await tester.pumpAndSettle();

    // Le dialogue propose le reste dû ; le paiement part hors caisse.
    expect(
      find.widgetWithText(TextField, formatDA(300000, withSymbol: false)),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).last, '1000');
    // Versement indépendant de la caisse (2026-11-19) : plus de choix.
    expect(find.text('Payé depuis la caisse'), findsNothing);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(api.payment, containsPair('amount', 100000));
    expect(api.payment, containsPair('fromCash', false));
    expect(api.payment, containsPair('supplierId', 's1'));
    expect(find.textContaining('reste dû'), findsOneWidget);
  });

  testWidgets(
    'délai dépassé puis nouvel essai (dialogue rouvert) : MÊME clé, jamais un second paiement',
    (tester) async {
      final api = await _pump(tester, _admin());
      api.failuresBeforeSuccess = 1;

      Future<void> payOnce() async {
        await tester.tap(find.text('Sonelec'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Versement'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, '1000');
        await tester.tap(find.text('Enregistrer'));
        await tester.pumpAndSettle();
      }

      await payOnce(); // échoue (réseau)
      await payOnce(); // l'utilisateur réessaie
      expect(api.keys, hasLength(2));
      expect(api.keys.toSet(), hasLength(1));

      await payOnce(); // paiement suivant, confirmé : NOUVELLE opération
      expect(api.keys.last, isNot(api.keys.first));
    },
  );

  testWidgets('paiement refusé au-delà du reste dû (avant tout appel)', (
    tester,
  ) async {
    final api = await _pump(tester, _admin());

    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Versement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '9999');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.text('Au-delà du reste dû'), findsOneWidget);
    expect(api.payment, isNull);
  });

  /// Miroir de `POST /imports/suppliers` : ADMIN + supplier.write.
  testWidgets('import : proposé à l’admin', (tester) async {
    await _pump(tester, _admin());
    expect(find.byTooltip('Importer'), findsOneWidget);
  });

  testWidgets('MAGASINIER : lecture seule, ni création ni paiement', (
    tester,
  ) async {
    await _pump(
      tester,
      authUser(
        id: 'm',
        roles: const ['MAGASINIER'],
        permissions: const ['supplier.read'],
      ),
    );

    expect(find.text('Nouveau'), findsNothing);
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Versement'), findsNothing);
    expect(find.text('Modifier la fiche'), findsNothing);
    expect(find.byTooltip('Importer'), findsNothing);
    // Supprimer : réservé à l'admin.
    expect(find.text('Supprimer'), findsNothing);
  });

  /// Décision MEDMEDBEN du 2026-10-13 : le magasinier écrit les fiches, mais
  /// ni la reprise de dette (argent) ni la suppression.
  testWidgets('MAGASINIER avec supplier.write : crée et modifie, sans dette', (
    tester,
  ) async {
    await _pump(
      tester,
      authUser(
        id: 'm',
        roles: const ['MAGASINIER'],
        permissions: const ['supplier.read', 'supplier.write'],
      ),
    );

    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier la fiche'), findsOneWidget);
    expect(find.text('Supprimer'), findsNothing);
    await tester.tap(find.text('Modifier la fiche'));
    await tester.pumpAndSettle();
    expect(find.text('ADRESSE'), findsOneWidget);
    expect(find.text('DETTE DÉJÀ DUE (REPRISE)'), findsNothing);
  });

  /// Fiche contact (2026-10-06) : coordonnées copiables, compte, supprimer.
  testWidgets('fiche contact : coordonnées, compte, puis supprimer', (
    tester,
  ) async {
    final api = await _pump(tester, _admin());
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();

    // FICHE COMPTE (2026-11-15) : la dette en grand, le contact copiable.
    expect(find.text('VOUS LUI DEVEZ'), findsOneWidget);
    // Contact en puce copiable (et sur la carte de la liste, derrière).
    expect(find.widgetWithText(ActionChip, 'M. Rahmani'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '0550 11 22 33'), findsOneWidget);
    expect(find.text('Déjà payé'), findsOneWidget);

    await tester.tap(find.text('Supprimer ce fournisseur'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer « Sonelec » ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(AmpereDangerButton, 'Supprimer'));
    await tester.pumpAndSettle();
    // Désactivation, jamais un effacement : achats et paiements restent.
    expect(api.saved, {'isActive': false});
  });

  test('menu : « Fournisseurs » pour ADMIN/MAGASINIER, jamais le vendeur', () {
    expect(
      destinationsFor(_admin()).map((d) => d.label),
      contains('Fournisseurs'),
    );
    expect(
      destinationsFor(
        authUser(
          roles: const ['VENDEUR'],
          // Même avec la permission posée en base, le rôle ferme la porte.
          permissions: const ['supplier.read'],
        ),
      ).map((d) => d.label),
      isNot(contains('Fournisseurs')),
    );
  });

  /// Retour de test humain (2026-09-27) : l'historique des achats d'un
  /// fournisseur était introuvable.
  // 2026-12-02 : par JOUR, et dans chaque jour les produits achetés avec
  // quantité, prix unitaire et montant.
  testWidgets('fiche fournisseur : historique des achats par jour, avec prix', (
    tester,
  ) async {
    await _pump(tester, _admin());
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historique des achats'));
    await tester.pumpAndSettle();

    expect(_historyAsked.last, 's1');
    expect(find.text('Mardi 1 décembre 2026'), findsOneWidget);
    expect(find.text('Disjoncteur'), findsOneWidget);
    expect(find.textContaining('× ${formatDA(17000)}'), findsOneWidget);
    // Total du jour, montant de la ligne, total acheté.
    expect(find.text(formatDA(119000)), findsNWidgets(3));
  });

  testWidgets('sans le droit de lire les achats : pas d’historique proposé', (
    tester,
  ) async {
    await _pump(tester, _admin(purchases: false));
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    expect(find.text('Historique des achats'), findsNothing);
  });

  /// P1 bis n°21l : retour de marchandise depuis la fiche fournisseur.
  testWidgets(
    'retour de marchandise : produit, quantité, motif (part du magasin)',
    (tester) async {
      final api = await _pump(tester, _admin());
      await tester.tap(find.text('Sonelec'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Retour de marchandise'));
      await tester.tap(find.text('Retour de marchandise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produit'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Disjoncteur').last);
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), '3');
      await tester.enterText(fields.at(1), 'Lot défectueux');
      await tester.tap(find.text('Enregistrer le retour'));
      await tester.pumpAndSettle();
      final sent = api.returnsSent.single;
      expect(sent['supplierId'], 's1');
      expect(sent['locationId'], 'magasin');
      expect(sent['lines'], [
        {'productId': 'p1', 'quantity': '3.000'},
      ]);
      expect(sent['clientMutationId'], isA<String>());
      expect(find.textContaining('RF-2026-00001'), findsOneWidget);
    },
  );

  /// P1 bis n°21m : indicateurs fournisseur (magasinier compris).
  testWidgets('indicateurs : total acheté, produits, ponctualité, prix', (
    tester,
  ) async {
    await _pump(
      tester,
      authUser(
        id: 'm',
        roles: const ['MAGASINIER'],
        permissions: const ['supplier.read'],
      ),
    );
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Indicateurs'));
    await tester.pumpAndSettle();

    expect(find.text('Produits fournis'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('75 %'), findsOneWidget);
    expect(find.text('DIS-16A — Disjoncteur'), findsOneWidget);
    expect(find.text('${formatDA(115000)} HT (+4,5 %)'), findsOneWidget);
  });

  /// P1 bis n°21n : relevé de compte depuis la fiche, enregistré sur le poste.
  testWidgets('relevé de compte fournisseur : PDF enregistré', (tester) async {
    final api = await _pump(tester, _admin());
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Relevé de compte (PDF)'));
    await tester.tap(find.text('Relevé de compte (PDF)'));
    await tester.pumpAndSettle();
    expect(api.exports, ['relevé s1 pdf']);
    expect(
      find.text(
        'Enregistré sur ce poste : C:/Téléchargements/releve-fournisseur.pdf',
      ),
      findsOneWidget,
    );
  });

  test('évolution du prix d’achat', () {
    expect(priceEvolution(null, 100000), '');
    expect(priceEvolution(0, 100000), '');
    expect(priceEvolution(100000, 100000), '');
    expect(priceEvolution(100000, 99999), '');
    expect(priceEvolution(110000, 99000), ' (-10,0 %)');
  });

  testWidgets('sans le droit de réception : pas de retour proposé', (
    tester,
  ) async {
    await _pump(tester, _admin(purchases: false));
    await tester.tap(find.text('Sonelec'));
    await tester.pumpAndSettle();
    expect(find.text('Retour de marchandise'), findsNothing);
  });
}
