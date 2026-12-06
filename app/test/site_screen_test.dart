import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/features/catalog/application/catalog_controller.dart';
import 'package:gestion_magasin/features/site/data/site_api.dart';
import 'package:gestion_magasin/features/site/presentation/publication_editor.dart';
import 'package:gestion_magasin/features/site/presentation/site_screen.dart';
import 'package:gestion_magasin/features/site/presentation/site_theme.dart';
import 'package:gestion_magasin/ui/navigation.dart';
import 'package:gestion_magasin/ui/theme/app_theme.dart';

import 'support/fakes.dart';

SitePublication _pub(String id, String title, {int? promo}) => SitePublication(
  id: id,
  slug: id,
  title: title,
  status: SiteStatus.published,
  productId: 'p$id',
  productName: title,
  productSku: 'SKU-$id',
  productActive: true,
  updatedAt: DateTime(2026, 12, 3),
  priceHt: 268000,
  promoPercent: promo,
);

/// Enregistre ce que l'éditeur envoie.
class _FakeSiteApi extends SiteApi {
  _FakeSiteApi() : super(Dio());
  Map<String, Object?>? sent;

  @override
  Future<SitePublication> update(String id, Map<String, Object?> fields) async {
    sent = fields;
    return _pub(id, fields['title']! as String);
  }
}

void main() {
  // 2026-12-03 : la Boutique en ligne — ADMIN et VENDEUR (`site.publish`).
  test('menu : « Boutique en ligne » pour le vendeur et l’admin seulement', () {
    List<String> labels(List<String> roles, List<String> perms) => [
      for (final d in destinationsFor(
        authUser(roles: roles, permissions: perms),
      ))
        d.label,
    ];
    expect(
      labels(['VENDEUR'], ['site.publish', 'product.read']),
      contains(siteDestinationLabel),
    );
    expect(labels(['ADMIN'], ['site.publish']), contains(siteDestinationLabel));
    expect(
      labels(['MAGASINIER'], ['product.read']),
      isNot(contains(siteDestinationLabel)),
    );
  });

  testWidgets('fiches : en-tête chiffré, filtre « En promo »', (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeProductsProvider.overrideWith((ref) => Stream.value(const [])),
          sitePublicationsProvider.overrideWith(
            (ref) async => [
              _pub('a', 'Halo IX', promo: 20),
              _pub('b', 'Monolithe'),
            ],
          ),
          siteImageProvider.overrideWith((ref, id) async => throw 'hors test'),
        ],
        child: MaterialApp(
          theme: AppTheme.desktop(dark: true),
          home: Scaffold(body: SiteScreen(user: authUser())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Halo IX'), findsOneWidget);
    expect(find.text('Monolithe'), findsOneWidget);
    expect(find.text('−20 %'), findsOneWidget);

    await tester.tap(find.text('En promo').last);
    await tester.pumpAndSettle();
    expect(find.text('Halo IX'), findsOneWidget);
    expect(find.text('Monolithe'), findsNothing);
  });

  testWidgets('éditeur : promo, couleur et état partent au serveur', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1300, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FakeSiteApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          siteApiProvider.overrideWithValue(api),
          sitePublicationsProvider.overrideWith((ref) async => const []),
          activeProductsProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.desktop(dark: true),
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () =>
                    openPublicationEditor(context, _pub('a', 'Halo IX')),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Promo'), '25');
    await tester.pumpAndSettle();
    // Prix promo calculé en direct : 2 680 DA − 25 % = 2 010 DA.
    expect(find.textContaining('010,00'), findsWidgets);
    await tester.tap(find.text('Ajouter une couleur'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom (ex. Laiton brossé)'),
      'Sauge',
    );
    await tester.tap(find.text('Brouillon'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(api.sent!['promoPercent'], 25);
    expect(api.sent!['status'], 'BROUILLON');
    expect(api.sent!['variants'], [
      {
        'name': 'Sauge',
        'colorHex': '#74967F',
        'productId': null,
        'imageId': null,
      },
    ]);
    expect(find.text('Fiche enregistrée.'), findsOneWidget);
  });
}
