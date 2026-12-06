import '../core/single_stock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../features/site/presentation/site_theme.dart';
import '../features/site/presentation/site_screen.dart';
import '../features/audit/presentation/audit_screen.dart';
import '../features/auth/data/auth_models.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/inventory/presentation/inventory_screen.dart';
import '../features/messaging/presentation/conversations_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/planning/presentation/planning_screen.dart';
import '../features/problems/presentation/problems_screen.dart';
import '../features/business_reports/presentation/business_reports_screen.dart';
import '../features/product_reports/presentation/product_reports_screen.dart';
import '../features/purchases/presentation/purchases_screen.dart';
import '../features/replenishment/presentation/replenishment_screen.dart';
import '../features/sales/presentation/sales_screen.dart';
import '../features/quotes/presentation/quotes_screen.dart';
import '../features/scan/presentation/scan_screen.dart';
import '../features/stock/presentation/stock_screen.dart';
import '../features/suppliers/presentation/suppliers_screen.dart';
import '../features/transfers/presentation/transfers_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/users/presentation/users_screen.dart';
import 'widgets/section_tabs.dart';

/// Une destination de navigation (entrée de sidebar desktop, onglet mobile).
class AppDestination {
  const AppDestination({
    required this.icon,
    required this.label,
    required this.builder,
    this.mobileOnly = false,
    this.sections = const [],
  });

  final IconData icon;
  final String label;
  final Widget Function(BuildContext context, AuthUser user) builder;

  /// Réservée au mobile (ex. le scanner : il lui faut une caméra ; au poste,
  /// la douchette fait le travail dans l'écran Vente).
  final bool mobileOnly;

  /// Section regroupée ([menuFor]) : ses rubriques, une par onglet. Vide pour
  /// une rubrique simple.
  final List<AppDestination> sections;
}

/// Destination demandée par un ÉCRAN (les raccourcis de l'accueil, spec §21).
///
/// Chaque coquille garde son propre onglet courant ; ce libellé est le seul
/// canal pour lui demander d'en changer. Il est remis à `null` dès qu'il est
/// suivi, sinon la coquille reviendrait sur cet onglet à chaque reconstruction.
class RequestedDestination extends Notifier<String?> {
  @override
  String? build() => null;

  void ask(String label) => state = label;

  void taken() => state = null;
}

final requestedDestinationProvider =
    NotifierProvider<RequestedDestination, String?>(RequestedDestination.new);

/// Demande à la coquille d'ouvrir la destination `label` (celui du menu).
void goToDestination(WidgetRef ref, String label) =>
    ref.read(requestedDestinationProvider.notifier).ask(label);

/// Destinations proposées à un compte — SOURCE UNIQUE pour les deux coquilles.
///
/// Le menu est dérivé des droits (§6) : une entrée que le backend refuserait
/// n'est pas proposée. Chaque condition est le MIROIR du guard serveur de la
/// route correspondante (rôle requis ET permission requise) — l'UI masque, le
/// serveur reste seul juge (CLAUDE.md règle 1).
List<AppDestination> destinationsFor(AuthUser user) => [
  AppDestination(
    icon: LucideIcons.layoutGrid,
    label: 'Accueil',
    builder: (context, user) => HomeScreen(user: user),
  ),
  // `/sales` : ADMIN|VENDEUR + sale.create.
  if ((user.hasRole('ADMIN') || user.hasRole('VENDEUR')) &&
      user.can('sale.create'))
    AppDestination(
      icon: LucideIcons.shoppingCart,
      label: 'Vente',
      builder: (context, user) => SalesScreen(user: user),
    ),
  // `/quotes` : même garde que la vente — ADMIN|VENDEUR + sale.create.
  if ((user.hasRole('ADMIN') || user.hasRole('VENDEUR')) &&
      user.can('sale.create'))
    AppDestination(
      icon: LucideIcons.fileText,
      label: 'Devis',
      builder: (context, user) => QuotesScreen(user: user),
    ),
  // `/products`, `/categories`, `/locations` en lecture : 3 rôles + product.read.
  if (user.can('product.read'))
    AppDestination(
      icon: LucideIcons.package,
      label: 'Catalogue',
      builder: (context, user) => CatalogScreen(user: user),
    ),
  // `/stock` : 3 rôles + stock.read.store.
  if (user.can('stock.read.store'))
    AppDestination(
      icon: LucideIcons.warehouse,
      label: 'Stock',
      builder: (context, user) => StockScreen(user: user),
    ),
  // Scanner (spec §27) : les 3 rôles qui lisent le catalogue, MOBILE seulement
  // (il lui faut une caméra ; au poste, la douchette agit dans Vente). Placé
  // après les écrans du quotidien : il tombe donc dans « Plus » (AMPÈRE §7),
  // soit deux tapes — l'accueil en donne un raccourci direct (P1 n°15).
  if (user.can('product.read'))
    AppDestination(
      icon: LucideIcons.scanBarcode,
      label: 'Scanner',
      mobileOnly: true,
      builder: (context, user) => ScanScreen(user: user),
    ),
  // `/planning-tasks` : 3 rôles + planning.task.read ; chacun n'y voit que
  // SES tâches (le serveur cloisonne), l'admin voit tout et planifie.
  if (user.can('planning.task.read'))
    AppDestination(
      icon: LucideIcons.calendarCheck,
      label: 'Tâches',
      builder: (context, user) => PlanningScreen(user: user),
    ),
  // `/transfers` : les 3 rôles lisent la liste (guard de rôle seul) ; l'entrée
  // n'est proposée qu'à qui tient un bout du flux (demander, préparer, recevoir).
  // Caché depuis la quantité unique (2026-11-23), voir core/single_stock.dart.
  if (depotEnabled &&
      (user.can('transfer.request') ||
          user.can('transfer.prepare') ||
          user.can('transfer.receive')))
    AppDestination(
      icon: LucideIcons.arrowLeftRight,
      label: 'Transferts',
      builder: (context, user) => TransfersScreen(user: user),
    ),
  // BOUTIQUE EN LIGNE (2026-12-03) : fiches du site — ADMIN et VENDEUR
  // (`site.publish`, même garde que le serveur).
  if ((user.hasRole('ADMIN') || user.hasRole('VENDEUR')) &&
      user.can('site.publish'))
    AppDestination(
      icon: LucideIcons.store,
      label: siteDestinationLabel,
      builder: (context, user) => SiteScreen(user: user),
    ),
  // `/purchase-orders` : ADMIN|MAGASINIER + purchase.create.
  if ((user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
      user.can('purchase.create'))
    AppDestination(
      icon: LucideIcons.clipboardList,
      label: 'Achats',
      builder: (context, user) => PurchasesScreen(user: user),
    ),
  // `/reports/business` : ADMIN SEUL — ces rapports portent le chiffre
  // d'affaires, la MARGE et la valeur du stock au coût. Le tableau de bord ne
  // montre déjà à un vendeur que SES ventes, et aucun CA au magasinier : cet
  // écran ne doit pas contourner ce cloisonnement (spec §2, « rapports » ne
  // figure que dans les accès de l'admin).
  if (user.hasRole('ADMIN'))
    AppDestination(
      icon: LucideIcons.chartLine,
      label: 'Activité',
      builder: (context, _) => const BusinessReportsScreen(),
    ),
  // `/reports/products` : les TROIS rôles + product.read, comme le tableau de
  // bord. Chacun en fait quelque chose : l'admin achète, le magasinier
  // transfère, le vendeur pousse ce qui dort (« promotion », spec §20). Cette
  // liste ne porte ni fournisseur ni chemin vers une commande — contrairement au
  // réapprovisionnement, rien n'y justifie de la fermer au vendeur.
  if (user.can('product.read'))
    AppDestination(
      icon: LucideIcons.chartNoAxesColumn,
      label: 'Rapports',
      builder: (context, _) => const ProductReportsScreen(),
    ),
  // `/replenishment` : ADMIN|MAGASINIER + purchase.create — MÊME règle que le
  // guard serveur. Fermé au vendeur, qui ne peut pas commander et n'a pas accès
  // aux fournisseurs : la liste porte les derniers prix d'achat.
  if ((user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
      user.can('purchase.create'))
    AppDestination(
      icon: LucideIcons.packagePlus,
      label: 'Réappro',
      builder: (context, _) => const ReplenishmentScreen(),
    ),
  // `/inventories` : ADMIN|MAGASINIER + inventory.create (la VALIDATION des
  // ajustements reste l'admin seul, vérifiée par le serveur).
  if ((user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
      user.can('inventory.create'))
    AppDestination(
      icon: LucideIcons.clipboardCheck,
      label: 'Inventaire',
      builder: (context, user) => InventoryScreen(user: user),
    ),
  // `/suppliers` : ADMIN|MAGASINIER + supplier.read (fermé au vendeur).
  if ((user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
      user.can('supplier.read'))
    AppDestination(
      icon: LucideIcons.truck,
      label: 'Fournisseurs',
      builder: (context, user) => SuppliersScreen(user: user),
    ),
  // `/users` : @Roles(ADMIN) + user.manage.
  if (user.hasRole('ADMIN') && user.can('user.manage'))
    AppDestination(
      icon: LucideIcons.shield,
      label: 'Utilisateurs',
      builder: (context, _) => const UsersScreen(),
    ),
  // `/pricing` (écritures) : ADMIN + price.manage ; `/settings/store` :
  // ADMIN + settings.manage. L'écran montre ce que chaque droit permet.
  if (SettingsRights(user).any)
    AppDestination(
      icon: LucideIcons.settings,
      label: 'Paramètres',
      builder: (context, user) => SettingsScreen(user: user),
    ),
  // `/audit-logs` : @Roles(ADMIN) + audit.read (lecture relue en base).
  if (user.hasRole('ADMIN') && user.can('audit.read'))
    AppDestination(
      icon: LucideIcons.history,
      label: 'Historique',
      builder: (context, _) => const AuditScreen(),
    ),
  // `/problems` : les trois rôles, aucune permission — celui qui VOIT le
  // problème est rarement celui qui a le droit de le corriger. Attribuer et
  // fermer restent à l'admin, le serveur le vérifie.
  AppDestination(
    icon: LucideIcons.triangleAlert,
    label: 'Signalements',
    builder: (context, user) => ProblemsScreen(user: user),
  ),
  // `/conversations` : les trois rôles, aucune permission — échanger fait
  // partie du métier. Le serveur ne rend que les fils dont je suis
  // PARTICIPANT ; un autre fil répond 404, l'admin compris.
  AppDestination(
    icon: LucideIcons.messagesSquare,
    label: 'Messages',
    builder: (context, user) => ConversationsScreen(user: user),
  ),
  // `/notifications` : les trois rôles, aucune permission — recevoir les
  // alertes de son propre travail fait partie du métier. Le serveur ne rend
  // que celles du compte connecté.
  AppDestination(
    icon: LucideIcons.bell,
    label: 'Notifications',
    builder: (context, user) => NotificationsScreen(user: user),
  ),
  AppDestination(
    icon: LucideIcons.user,
    label: 'Mon profil',
    builder: (context, user) => ProfileScreen(user: user),
  ),
];

/// Rubriques qui vont ENSEMBLE (demande MEDMEDBEN du 2026-10-28 : moins de
/// redondance). Chaque section garde toutes ses rubriques, une par onglet,
/// dans cet ordre ; une rubrique interdite au compte n'y figure pas.
const _sections = {
  'Vente': ['Vente', 'Devis'],
  'Stock': ['Stock', 'Inventaire'],
  'Achats': ['Achats', 'Réappro', 'Fournisseurs'],
  // Activité EN PREMIER (demande MEDMEDBEN du 2026-11-15) ; la section
  // garde son nom « Rapports ».
  'Rapports': ['Activité', 'Rapports'],
  'Utilisateurs': ['Utilisateurs', 'Historique'],
  'Notifications': ['Notifications', 'Signalements'],
};

/// Nom d'une rubrique dans les onglets de sa section.
const sectionTabLabels = {
  'Achats': 'Commandes',
  'Rapports': 'Produits',
  'Activité': 'Activité commerciale',
  'Utilisateurs': 'Comptes',
  'Historique': 'Historique des actions',
};

/// Menu des coquilles : [destinationsFor] (les DROITS, inchangés) regroupé en
/// sections. Une section réduite à une seule rubrique reste une rubrique.
List<AppDestination> menuFor(AuthUser user) {
  final flat = destinationsFor(user);
  final byLabel = {for (final d in flat) d.label: d};
  final placed = <String>{};
  final menu = <AppDestination>[];
  for (final d in flat) {
    if (placed.contains(d.label)) continue;
    final group = _sections.values
        .where((labels) => labels.contains(d.label))
        .firstOrNull;
    final members = group == null
        ? [d]
        : [for (final label in group) ?byLabel[label]];
    placed.addAll(members.map((m) => m.label));
    if (members.length == 1) {
      menu.add(members.single);
      continue;
    }
    // La section porte le nom de sa CLÉ (« Rapports »), même si son premier
    // onglet est une autre rubrique (« Activité »).
    final name = _sections.entries
        .firstWhere((e) => identical(e.value, group))
        .key;
    final head = byLabel[name] ?? members.first;
    menu.add(
      AppDestination(
        icon: head.icon,
        label: head.label,
        sections: members,
        builder: (context, user) =>
            SectionTabs(group: head.label, sections: members, user: user),
      ),
    );
  }
  return menu;
}

/// Où mène un libellé demandé (raccourci, assistant) : la rubrique du menu
/// et, dans une section, l'onglet. `null` : rien d'ouvert à ce compte.
({int index, int section})? locate(List<AppDestination> menu, String label) {
  for (final (i, d) in menu.indexed) {
    if (d.label == label && d.sections.isEmpty) return (index: i, section: 0);
    final s = d.sections.indexWhere((x) => x.label == label);
    if (s >= 0) return (index: i, section: s);
  }
  return null;
}
