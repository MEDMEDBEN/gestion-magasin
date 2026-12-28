import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers.dart';
import '../../features/auth/data/auth_models.dart';
import '../../features/notifications/application/notifications_controller.dart';
import '../../features/users/data/user_models.dart';
import '../../features/catalog/presentation/catalog_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/site/presentation/site_screen.dart';
import '../../features/site/presentation/site_theme.dart';
import '../navigation.dart';
import '../theme/ampere_colors.dart';
import '../theme/ampere_typography.dart';
import '../theme/palettes.dart';
import '../widgets/ambiance_panels.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import '../widgets/signal_background.dart';
import '../widgets/page_kit.dart';
import '../widgets/screen_state.dart';
import '../widgets/section_tabs.dart';
import '../widgets/sync_panel.dart';
import '../../features/assistant/assistant.dart';

/// Coquille mobile : navigation basse, une action principale par écran, grandes
/// cibles tactiles (spec §29). Ce n'est PAS le desktop en miniature.
///
/// **4 onglets maximum** (AMPÈRE §7), filtrés par droits (`destinationsFor`) ;
/// au-delà, le 4ᵉ devient « Plus » et liste les destinations restantes.
/// L'en-tête est porté par la coquille — les écrans hébergés n'ont pas le leur
/// (revue C10) — avec le badge de synchronisation PERMANENT (§7).
class MobileShell extends ConsumerStatefulWidget {
  const MobileShell({super.key, required this.user});

  final AuthUser user;

  @override
  ConsumerState<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends ConsumerState<MobileShell> {
  int _index = 0;

  /// La page « Plus » est affichée (façon application bancaire, 2026-10-29).
  bool _more = false;

  /// Encoche latérale des actions rapides : repliée en languette par défaut,
  /// pour ne rien cacher du travail.
  bool _notchOpen = false;

  /// Un champ de saisie a le focus : la barre du bas et l'encoche se
  /// retirent, la place va à ce qu'on tape et à ses résultats (2026-12-28).
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    final typing =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
    if (typing != _typing && mounted) setState(() => _typing = typing);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final pending = ref.watch(pendingMutationsCountProvider);
    final rejected = ref.watch(rejectedMutationsProvider);
    final reachable = ref.watch(serverReachableProvider);
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;

    final tabs = mobileTabOrder(menuFor(widget.user), widget.user);
    final index = _index.clamp(0, tabs.length - 1);
    final current = tabs[index];
    _followRequest(tabs);
    final overflow = tabs.length > _maxTabs;
    // Ouverte depuis « Plus » : une flèche y ramène.
    final fromMore = overflow && index >= _maxTabs - 1;
    final showMore = overflow && _more;
    final moreBadge =
        unread > 0 &&
        tabs.skip(_maxTabs - 1).any((t) => t.label == 'Notifications');

    return Scaffold(
      // Le contenu passe SOUS la barre de verre (2026-10-29) : elle flotte,
      // floute ce qui défile derrière ; pas de bande réservée en pied.
      extendBody: true,
      // En-tête fin (2026-10-12) : la place va au contenu.
      appBar: AppBar(
        toolbarHeight: 48,
        titleTextStyle: AmpereType.h4.copyWith(color: colors.ink),
        leading: fromMore && !showMore
            ? IconButton(
                tooltip: 'Retour',
                icon: const Icon(LucideIcons.chevronLeft),
                onPressed: () => setState(() => _more = true),
              )
            : null,
        // Rubriques (Vente / Devis…) : en boutons sous la barre, toujours
        // visibles (2026-11-09) — plus cachées dans le titre.
        title: Text(showMore ? 'Plus' : current.label),
        actions: [
          // Assistant (2026-10-05) : actions préparées, en mots simples.
          IconButton(
            tooltip: 'Assistant',
            onPressed: () => showAssistant(context, ref, widget.user),
            icon: const Icon(LucideIcons.sparkles),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: SyncIndicator(
                pendingCount: pending.value ?? 0,
                rejectedCount: rejected.value?.length ?? 0,
                isOffline: !reachable,
                onTap: () => showSyncPanel(context),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Ambiance lumineuse (2026-10-29), comme au poste : fond liquide du
          // thème verre, LED de fond quand les lumières sont allumées.
          // Style industriel (2026-11-10) : fond UNI.
          if (colors.isGlass && !currentPalette(ref).industrial)
            Positioned.fill(
              child: LiquidBackground(
                animate: ref.watch(signalBackgroundProvider),
              ),
            ),
          if (ref.watch(signalBackgroundProvider))
            Positioned.fill(
              child: SignalBackground(
                hues: ref
                    .watch(ledStyleProvider)
                    .colors
                    .hues(currentPalette(ref).ledHues),
                intensity: ref.watch(ledStyleProvider).ambiance.intensity,
              ),
            ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: showMore
                  ? _MorePage(
                      key: const ValueKey('plus'),
                      user: widget.user,
                      items: [
                        for (var i = _maxTabs - 1; i < tabs.length; i++)
                          (i, tabs[i]),
                      ],
                      unread: unread,
                      onOpen: (i) => tabs[i].label == siteDestinationLabel
                          ? _openSite()
                          : setState(() {
                              _index = i;
                              _more = false;
                            }),
                    )
                  : KeyedSubtree(
                      key: ValueKey(current.label),
                      child: current.builder(context, widget.user),
                    ),
            ),
          ),
          // Encoche noire au bord droit, sous le pouce : les actions rapides.
          if (!_typing)
            Positioned(
              right: 0,
              // Au-dessus de la barre et de la zone de paiement, sous le pouce.
              bottom: 260,
              child: SideIsland(
                right: true,
                collapsed: !_notchOpen,
                onToggle: () => setState(() => _notchOpen = !_notchOpen),
                buttons: [
                  // Réglages d'ambiance, puis les gestes du quotidien.
                  (
                    icon: LucideIcons.lightbulb,
                    tooltip: 'Lumières',
                    active: ref.watch(signalBackgroundProvider),
                    onTap: () => _sheet(const LightsPanel()),
                  ),
                  (
                    icon: LucideIcons.palette,
                    tooltip: 'Thème',
                    active: false,
                    onTap: () => _sheet(const PalettePanel()),
                  ),
                  for (final (icon, label, onTap) in _quickActions())
                    (
                      icon: icon,
                      tooltip: label,
                      active: false,
                      onTap: () {
                        setState(() => _notchOpen = false);
                        onTap();
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
      // Capsule de verre en bas (2026-10-29) : 4 onglets au plus (§7), le 4ᵉ
      // ouvre la page « Plus » ; à côté, les actions rapides.
      bottomNavigationBar: _typing
          ? null
          : BottomIsland(
              tabs: [
                for (final (i, tab)
                    in (overflow ? tabs.take(_maxTabs - 1) : tabs).indexed)
                  IslandTab(
                    icon: tab.icon,
                    label: tab.label,
                    active: !showMore && !fromMore && i == index,
                    badge: tab.label == 'Notifications' ? unread : 0,
                    onTap: () => setState(() {
                      _index = i;
                      _more = false;
                    }),
                  ),
                if (overflow)
                  IslandTab(
                    icon: LucideIcons.layoutGrid,
                    label: 'Plus',
                    active: showMore || fromMore,
                    badge: moreBadge ? unread : 0,
                    onTap: () => setState(() => _more = true),
                  ),
              ],
            ),
    );
  }

  /// Suit un raccourci demandé par un écran (accueil, §21) — après la frame,
  /// pour ne pas relancer la construction en cours.
  void _followRequest(List<AppDestination> tabs) {
    final requested = ref.watch(requestedDestinationProvider);
    if (requested == null) return;
    final target = locate(tabs, requested);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(requestedDestinationProvider.notifier).taken();
      if (target == null) return;
      final tab = tabs[target.index];
      if (tab.sections.isNotEmpty) {
        ref.read(sectionIndexProvider.notifier).set(tab.label, target.section);
      }
      setState(() {
        _index = target.index;
        _more = false;
      });
    });
  }

  /// Boutique en ligne : son propre espace, plein écran, qui monte du bas.
  void _openSite() => Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, _, _) => SiteScreen(
        user: widget.user,
        onExit: () => Navigator.of(context).maybePop(),
      ),
      transitionsBuilder: (context, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );

  /// Un réglage d'ambiance, dans une feuille qui monte du bas.
  void _sheet(Widget panel) {
    setState(() => _notchOpen = false);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(child: SingleChildScrollView(child: panel)),
    );
  }

  /// Ce que le compte peut ouvrir (destinations et rubriques).
  Set<String> get _reachable => menuFor(
    widget.user,
  ).expand((d) => [d.label, ...d.sections.map((s) => s.label)]).toSet();

  /// Gestes du quotidien, selon les droits du compte.
  List<(IconData, String, VoidCallback)> _quickActions() {
    final open = _reachable;
    final rights = CatalogRights(widget.user);
    return [
      if (open.contains('Vente'))
        (
          LucideIcons.shoppingCart,
          'Nouvelle vente',
          () => goToDestination(ref, 'Vente'),
        ),
      if (open.contains('Scanner'))
        (
          LucideIcons.scanBarcode,
          'Scanner',
          () => goToDestination(ref, 'Scanner'),
        ),
      if (rights.canWriteProducts)
        (
          LucideIcons.packagePlus,
          'Ajout rapide produit',
          () => quickAddProduct(context, ref, rights),
        ),
      if (open.contains('Stock'))
        (LucideIcons.boxes, 'Stock', () => goToDestination(ref, 'Stock')),
      if (open.contains('Transferts'))
        (
          LucideIcons.arrowLeftRight,
          'Transferts',
          () => goToDestination(ref, 'Transferts'),
        ),
    ];
  }

  static const _maxTabs = 4;
}

/// Onglets du bas SELON LE RÔLE (bug terrain du 2026-10-05 : admin et vendeur
/// voyaient les trois mêmes onglets « Accueil, Vente, Devis », la différence
/// était cachée dans « Plus »). Les destinations préférées du rôle passent en
/// tête ; toutes les autres restent dans « Plus », dans l'ordre du menu.
/// Cumul de rôles : celui de l'admin, puis du vendeur, puis du magasinier.
List<AppDestination> mobileTabOrder(
  List<AppDestination> destinations,
  AuthUser user,
) {
  final preferred = user.hasRole('ADMIN')
      ? const ['Accueil', 'Vente', 'Catalogue']
      : user.hasRole('VENDEUR')
      ? const ['Accueil', 'Vente', 'Scanner']
      : user.hasRole('MAGASINIER')
      ? const ['Accueil', 'Stock', 'Transferts']
      : const <String>[];
  final first = [
    for (final label in preferred)
      ...destinations.where((d) => d.label == label),
  ];
  return [...first, ...destinations.where((d) => !first.contains(d))];
}

/// Groupes de la page « Plus », comme dans une application bancaire : on
/// trouve une fonctionnalité par son THÈME.
const _groups = [
  ('Ventes', ['Vente', 'Devis', 'Catalogue', 'Scanner']),
  (
    'Stock et achats',
    ['Stock', 'Transferts', 'Achats', 'Réappro', 'Inventaire', 'Fournisseurs'],
  ),
  ('Suivi', ['Accueil', 'Rapports', 'Activité', 'Tâches', 'Historique']),
  ('Équipe', ['Messages', 'Notifications', 'Signalements', 'Utilisateurs']),
  ('Compte', ['Paramètres', 'Mon profil']),
];

/// Page « Plus » : la carte du compte, puis les fonctionnalités par thème,
/// en lignes nettes (icône dans un carré arrondi, libellé, aide, flèche).
class _MorePage extends StatelessWidget {
  const _MorePage({
    super.key,
    required this.user,
    required this.items,
    required this.unread,
    required this.onOpen,
  });

  final AuthUser user;
  final List<(int, AppDestination)> items;
  final int unread;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    // Boutique en ligne : mise en avant à part, en vert (2026-12-07).
    final site = items.where((e) => e.$2.label == siteDestinationLabel);
    final placed = <String>{siteDestinationLabel};
    final sections = <(String, List<(int, AppDestination)>)>[];
    for (final (title, labels) in _groups) {
      final found = [
        for (final e in items)
          if (labels.contains(e.$2.label)) e,
      ];
      placed.addAll(found.map((e) => e.$2.label));
      if (found.isNotEmpty) sections.add((title, found));
    }
    final rest = [
      for (final e in items)
        if (!placed.contains(e.$2.label)) e,
    ];
    if (rest.isNotEmpty) sections.add(('Autres', rest));

    return ListView(
      padding: withNavBar(context, const EdgeInsets.fromLTRB(16, 8, 16, 24)),
      children: [
        // Carte du compte, en dégradé (comme le solde d'une appli bancaire).
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: colors.accentGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.3),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: colors.onAccent.withValues(alpha: 0.18),
                child: Text(
                  user.fullName.isEmpty ? '?' : user.fullName[0].toUpperCase(),
                  style: AmpereType.h4.copyWith(color: colors.onAccent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.h4.copyWith(color: colors.onAccent),
                    ),
                    Text(
                      formatRoles(user.roles),
                      style: AmpereType.meta.copyWith(
                        color: colors.onAccent.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final (i, _) in site)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Appear(child: _SiteBanner(onTap: () => onOpen(i))),
          ),
        for (final (title, entries) in sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Text(
              title.toUpperCase(),
              style: AmpereType.label.copyWith(color: colors.ink3),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.line),
            ),
            child: Column(
              children: [
                for (final (k, (i, d)) in entries.indexed) ...[
                  if (k > 0)
                    Divider(height: 1, indent: 60, color: colors.lineSoft),
                  Appear(
                    delay: Duration(milliseconds: 30 * k),
                    child: _MoreRow(
                      destination: d,
                      badge: d.label == 'Notifications' ? unread : 0,
                      onTap: () => onOpen(i),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Bannière verte de la Boutique en ligne, en tête de « Plus ».
class _SiteBanner extends StatelessWidget {
  const _SiteBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: siteGradient,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x404E6C58),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(LucideIcons.store, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      siteDestinationLabel,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Fiches, commandes et réglages du site',
                      style: TextStyle(
                        color: Color(0xD9FFFFFF),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(LucideIcons.chevronRight, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({
    required this.destination,
    required this.onTap,
    this.badge = 0,
  });

  final AppDestination destination;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final hint = [
      for (final s in destination.sections)
        sectionTabLabels[s.label] ?? s.label,
    ].join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.accentBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Badge.count(
                count: badge,
                isLabelVisible: badge > 0,
                child: Icon(destination.icon, size: 18, color: colors.accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    destination.label,
                    style: AmpereType.bodyStrong.copyWith(
                      color: colors.ink,
                      fontSize: 14,
                    ),
                  ),
                  if (hint.isNotEmpty)
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.meta.copyWith(color: colors.ink3),
                    ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 17, color: colors.ink3),
          ],
        ),
      ),
    );
  }
}
