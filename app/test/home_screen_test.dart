import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/core/error/api_exception.dart';
import 'package:gestion_magasin/core/money.dart';
import 'package:gestion_magasin/features/auth/data/auth_models.dart';
import 'package:gestion_magasin/features/business_reports/data/business_report_models.dart';
import 'package:gestion_magasin/features/business_reports/data/business_reports_api.dart';
import 'package:dio/dio.dart';
import 'package:gestion_magasin/features/home/data/dashboard_api.dart';
import 'package:gestion_magasin/features/home/data/dashboard_models.dart';
import 'package:gestion_magasin/features/home/presentation/home_screen.dart';
import 'package:gestion_magasin/ui/navigation.dart';
import 'package:gestion_magasin/ui/theme/app_theme.dart';

import 'support/fakes.dart';

/// Accueil (P1 n°15) : ce qu'il montre vient du serveur, bloc par bloc. Un bloc
/// absent = interdit à ce compte, et l'écran n'invente pas un zéro à sa place.
AuthUser _vendeur() => authUser(
  id: 'v',
  fullName: 'Nadia Kaci',
  roles: const ['VENDEUR'],
  permissions: const [
    'sale.create',
    'product.read',
    'stock.read.store',
    'customer.read',
    'planning.task.read',
    'transfer.request',
  ],
);

/// Rapport de période (admin) : la période courante, puis la précédente
/// (appel dont la borne `from` est la plus ancienne).
class _FakeReports extends BusinessReportsApi {
  _FakeReports({required this.current, required this.previous}) : super(Dio());

  final SalesReport current;
  final SalesReport previous;
  final calls = <String>[];

  @override
  Future<SalesReport> sales({String? from, String? to}) async {
    calls.add('$from..$to');
    // 1er appel : la période ; 2e : la précédente ; ensuite (jours forts) :
    // la période à nouveau.
    return calls.length == 2 ? previous : current;
  }
}

const _period = ReportPeriod(from: '2026-12-24', to: '2026-12-30', days: 7);

Future<FakeDashboardApi> _pump(
  WidgetTester tester, {
  required AuthUser user,
  DashboardSummary? summary,
  ApiException? failure,
  Size size = const Size(500, 3000),
  BusinessReportsApi? reports,
}) async {
  useScreenSize(tester, size);
  final api = FakeDashboardApi(
    result: summary ?? const DashboardSummary(day: '2026-09-23'),
    failure: failure,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardApiProvider.overrideWithValue(api),
        businessReportsApiProvider.overrideWithValue(
          reports ??
              _FakeReports(
                current: const SalesReport(
                  period: _period,
                  totals: SalesReportTotals(),
                ),
                previous: const SalesReport(
                  period: _period,
                  totals: SalesReportTotals(),
                ),
              ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.mobile(dark: true),
        home: Scaffold(body: HomeScreen(user: user)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('un bloc absent n’affiche RIEN, pas un zéro', (tester) async {
    await _pump(
      tester,
      user: _vendeur(),
      // Ce que le serveur rend à un vendeur : ni fournisseurs ni achats.
      summary: const DashboardSummary(
        day: '2026-09-23',
        sales: DashboardSales(count: 3, revenueTtc: 145000),
        tasks: DashboardTasks(open: 2, late: 1),
      ),
    );

    expect(find.text('Chiffre d’affaires du jour'), findsOneWidget);
    expect(find.text('3 vente(s) validée(s)'), findsOneWidget);
    expect(find.text('Dettes fournisseurs'), findsNothing);
    expect(find.text('Commandes à recevoir'), findsNothing);
    expect(find.text('Alertes de stock'), findsNothing);
  });

  testWidgets('vendeur : meilleurs produits du jour, pas le stock', (
    tester,
  ) async {
    await _pump(
      tester,
      user: _vendeur(),
      summary: const DashboardSummary(
        day: '2026-09-23',
        sales: DashboardSales(
          count: 1,
          revenueTtc: 145000,
          topProducts: [
            DashboardTopProduct(
              productId: 'p1',
              name: 'Câble 3G2,5',
              revenueTtc: 900000,
              quantity: '60.000',
            ),
            DashboardTopProduct(
              productId: 'p2',
              name: 'Disjoncteur 16A',
              revenueTtc: 300000,
              quantity: '20.000',
            ),
          ],
        ),
      ),
    );

    expect(find.text('Meilleurs produits'), findsOneWidget);
    expect(find.text('1. Câble 3G2,5'), findsOneWidget);
    expect(find.text(formatDA(900000)), findsOneWidget);
    // Le vendeur n'a pas le bloc stock : pas d'anneau, ni de période.
    expect(find.text('État du stock'), findsNothing);
    expect(find.text('Comparer'), findsNothing);
  });

  /// Refonte du 2026-12-30 : l'admin lit la PÉRIODE (7 jours par défaut),
  /// comparée à la précédente ; une baisse des retours est une bonne nouvelle.
  testWidgets('admin : KPI de la période comparés à la précédente', (
    tester,
  ) async {
    await _pump(
      tester,
      user: authUser(),
      size: const Size(1400, 4000),
      summary: const DashboardSummary(
        day: '2026-12-30',
        customers: DashboardCustomers(debt: 250000, overdue: 50000),
      ),
      reports: _FakeReports(
        current: const SalesReport(
          period: _period,
          totals: SalesReportTotals(
            count: 10,
            revenueHt: 500000,
            revenueTtc: 500000,
            costHt: 300000,
            marginHt: 200000,
            returnsTtc: 10000,
          ),
        ),
        previous: const SalesReport(
          period: _period,
          totals: SalesReportTotals(
            count: 8,
            revenueHt: 400000,
            revenueTtc: 400000,
            costHt: 250000,
            marginHt: 150000,
            returnsTtc: 20000,
          ),
        ),
      ),
    );

    expect(find.text('Comparer'), findsOneWidget);
    expect(find.text(formatDA(500000)), findsWidgets);
    expect(find.text('+25 %'), findsWidgets); // CA et ventes
    expect(find.text('taux 40 %'), findsOneWidget);
    expect(find.text('-50 %'), findsOneWidget); // retours en baisse
    expect(find.text('${formatDA(50000)} en retard'), findsOneWidget);
    expect(find.text('Simulation'), findsOneWidget);
  });

  testWidgets('vendeur : panier moyen et ma caisse', (tester) async {
    await _pump(
      tester,
      user: _vendeur(),
      summary: const DashboardSummary(
        day: '2026-10-05',
        sales: DashboardSales(count: 4, revenueTtc: 400000),
        cash: DashboardCash(open: true, currentAmount: 350000),
      ),
    );
    expect(find.text('Panier moyen'), findsOneWidget);
    expect(find.text(formatDA(100000)), findsOneWidget);
    expect(find.text('Ma caisse'), findsOneWidget);
    expect(find.text(formatDA(350000)), findsOneWidget);
  });

  testWidgets('caisse fermée : le dire ; pas de marge sans le bloc', (
    tester,
  ) async {
    await _pump(
      tester,
      user: _vendeur(),
      summary: const DashboardSummary(
        day: '2026-10-05',
        cash: DashboardCash(open: false),
      ),
    );
    expect(find.text('Fermée'), findsOneWidget);
    expect(find.text('Marge du jour'), findsNothing);
    expect(find.text('Panier moyen'), findsNothing);
  });

  testWidgets('magasinier : anneau du stock, sans graphique de ventes', (
    tester,
  ) async {
    await _pump(
      tester,
      user: authUser(
        roles: const ['MAGASINIER'],
        permissions: const ['stock.read.store', 'stock.read.warehouse'],
      ),
      summary: const DashboardSummary(
        day: '2026-09-23',
        stock: DashboardStock(lowCount: 5, outOfStockCount: 2, okCount: 40),
      ),
    );

    expect(find.text('État du stock'), findsOneWidget);
    // « Sous le seuil » (5) compte les épuisés (2) : 40 + 3 + 2.
    expect(find.text('45'), findsOneWidget);
    expect(find.text('Meilleurs produits'), findsNothing);
    expect(find.textContaining('derniers jours'), findsNothing);
  });

  testWidgets('les montants sont formatés en dinars, jamais en centimes', (
    tester,
  ) async {
    await _pump(
      tester,
      user: _vendeur(),
      summary: const DashboardSummary(
        day: '2026-09-23',
        sales: DashboardSales(count: 1, revenueTtc: 145000),
      ),
    );

    expect(find.text('145000'), findsNothing);
    expect(find.text(formatDA(145000)), findsOneWidget);
  });

  testWidgets('une alerte de stock nomme les produits à réapprovisionner', (
    tester,
  ) async {
    await _pump(
      tester,
      user: _vendeur(),
      summary: const DashboardSummary(
        day: '2026-09-23',
        stock: DashboardStock(
          lowCount: 1,
          outOfStockCount: 2,
          low: [
            DashboardLowStock(
              productId: 'p1',
              name: 'Câble 2,5 mm²',
              quantity: '3.000',
              minThreshold: '10.000',
            ),
          ],
        ),
      ),
    );

    expect(find.text('Alertes de stock'), findsOneWidget);
    expect(find.text('2 en rupture'), findsOneWidget);
    // Tableau triable (2026-12-30) : produit, reste, seuil, état.
    await tester.ensureVisible(find.text('À réapprovisionner · 1 produit'));
    expect(find.text('Câble 2,5 mm²'), findsOneWidget);
    expect(find.text('3.000'), findsOneWidget);
    expect(find.text('10.000'), findsOneWidget);
    expect(find.text('Sous le seuil'), findsWidgets);
  });

  testWidgets(
    'hors ligne : le résumé manque, les raccourcis restent utilisables',
    (tester) async {
      await _pump(
        tester,
        user: _vendeur(),
        failure: const ApiException(statusCode: 0, message: 'hors ligne'),
      );

      expect(find.textContaining('Hors ligne'), findsOneWidget);
      // Ce qui compte : on peut encore vendre (la vente marche hors ligne).
      expect(find.text('Nouvelle vente'), findsOneWidget);
    },
  );

  testWidgets('ajout rapide d’un produit : pour qui peut créer au catalogue', (
    tester,
  ) async {
    await _pump(
      tester,
      user: authUser(
        roles: const ['ADMIN'],
        permissions: const ['sale.create', 'product.read', 'product.write'],
      ),
    );
    expect(find.text('Ajout rapide produit'), findsOneWidget);
    expect(find.text('Nouvelle vente'), findsOneWidget);
  });

  testWidgets('le VENDEUR n’a pas l’ajout rapide (il ne crée pas de produit)', (
    tester,
  ) async {
    await _pump(tester, user: _vendeur());
    expect(find.text('Ajout rapide produit'), findsNothing);
    expect(find.text('Nouvelle vente'), findsOneWidget);
  });

  testWidgets('un raccourci DEMANDE la destination à la coquille', (
    tester,
  ) async {
    late WidgetRef capturedRef;
    useScreenSize(tester, const Size(500, 1400));
    final api = FakeDashboardApi(
      result: const DashboardSummary(day: '2026-09-23'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dashboardApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: AppTheme.mobile(dark: true),
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return Scaffold(body: HomeScreen(user: _vendeur()));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(capturedRef.read(requestedDestinationProvider), isNull);
    await tester.tap(find.text('Nouvelle vente'));
    await tester.pump();

    expect(capturedRef.read(requestedDestinationProvider), 'Vente');
  });

  testWidgets('« Réessayer » relit vraiment le résumé', (tester) async {
    final api = await _pump(
      tester,
      user: _vendeur(),
      failure: const ApiException(statusCode: 0, message: 'hors ligne'),
    );
    // Compte RELATIF : hors test, l'état de session et le réseau relisent déjà
    // le résumé ; ce qui est en cause ici, c'est que le bouton en redemande un.
    final avant = api.calls;
    expect(avant, greaterThan(0));

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(api.calls, greaterThan(avant));
  });

  testWidgets('aucun bloc autorisé : l’écran le DIT au lieu de rester vide', (
    tester,
  ) async {
    await _pump(
      tester,
      user: authUser(id: 'x', roles: const ['VENDEUR'], permissions: const []),
      summary: const DashboardSummary(day: '2026-09-23'),
    );

    expect(find.text('Rien à résumer'), findsOneWidget);
    // Aucun droit d'écran : aucun raccourci ne doit être proposé non plus.
    expect(find.text('Nouvelle vente'), findsNothing);
    expect(find.text('Transferts'), findsNothing);
  });

  /// Le bloc `purchases` est gardé serveur par `reception.create`, alors que
  /// l'écran Achats exige `purchase.create` : avec le cumul de rôles, les deux
  /// ne coïncident pas toujours, et une carte qui n'ouvre rien est un piège.
  testWidgets('une carte ne renvoie pas vers un écran fermé à ce compte', (
    tester,
  ) async {
    late WidgetRef capturedRef;
    useScreenSize(tester, const Size(500, 1400));
    final api = FakeDashboardApi(
      result: const DashboardSummary(
        day: '2026-09-23',
        purchases: DashboardPurchases(toReceive: 3),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dashboardApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: AppTheme.mobile(dark: true),
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return Scaffold(
                // Il réceptionne, mais ne crée pas de commande : pas d'écran
                // « Achats » dans son menu.
                body: HomeScreen(
                  user: authUser(
                    id: 'm',
                    roles: const ['MAGASINIER'],
                    permissions: const ['reception.create'],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Commandes à recevoir'), findsOneWidget);
    await tester.tap(find.text('Commandes à recevoir'));
    await tester.pump();

    expect(capturedRef.read(requestedDestinationProvider), isNull);
  });
}
