import '../../core/single_stock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/providers.dart';
import '../../features/site/presentation/site_theme.dart';
import '../../features/site/presentation/site_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/catalog/presentation/catalog_screen.dart';
import '../../features/auth/data/auth_models.dart';
import '../../features/home/application/dashboard_controller.dart';
import '../../features/messaging/application/conversations_controller.dart';
import '../../features/notifications/application/notifications_controller.dart';
import '../../features/users/data/user_models.dart';
import '../navigation.dart';
import '../theme/ampere_colors.dart';
import '../theme/ampere_typography.dart';
import '../theme/palettes.dart';
import '../widgets/ambiance_panels.dart';
import '../widgets/glass.dart';
import '../widgets/screen_state.dart';
import '../widgets/section_tabs.dart';
import '../widgets/signal_background.dart';
import '../widgets/sync_panel.dart';
import '../../features/assistant/assistant.dart';

/// Coquille du poste (demande MEDMEDBEN du 2026-10-28) : PAS de menu latéral.
/// À la connexion, un ÉCRAN D'ACCUEIL présente le compte et toutes les
/// fonctionnalités en grandes tuiles (tableau de bord et vente en avant) ;
/// dans une fonctionnalité, la barre du haut porte un bouton « Accueil » qui
/// ramène aux tuiles. Les destinations et leurs droits restent ceux de
/// [destinationsFor] : seule la façon d'y aller change.
class DesktopShell extends ConsumerStatefulWidget {
  const DesktopShell({super.key, required this.user, this.compact = false});

  final AuthUser user;

  /// Écran moyen (768-1180 px) : tuiles sur deux colonnes.
  final bool compact;

  @override
  ConsumerState<DesktopShell> createState() => _DesktopShellState();
}

/// Libellé affiché pour une destination : l'ancien « Accueil » (les chiffres
/// du jour) est le TABLEAU DE BORD ; « Accueil » désigne désormais les tuiles.
String _display(String label) => label == 'Accueil' ? 'Tableau de bord' : label;

class _DesktopShellState extends ConsumerState<DesktopShell> {
  /// Destination ouverte ; `null` = l'écran d'accueil (les tuiles).
  int? _index;

  /// Encoche latérale réduite en languette (2026-10-29).
  bool _islandCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    // Le scanner exige une caméra : il ne s'affiche pas au poste.
    // Rubriques regroupées en sections (2026-10-28) ; droits inchangés.
    final entries = menuFor(widget.user).where((d) => !d.mobileOnly).toList();
    final index = _index?.clamp(0, entries.length - 1);
    _followRequest(entries);
    void open(int? i) => setState(() => _index = i);
    // Boutique en ligne : un autre espace, en PLEIN écran (2026-12-07).
    if (index != null && entries[index].label == siteDestinationLabel) {
      return SiteScreen(user: widget.user, onExit: () => open(null));
    }
    final glass = colors.isGlass;
    final settings = entries.indexWhere((d) => d.label == 'Paramètres');
    final profile = entries.indexWhere((d) => d.label == 'Mon profil');

    // Ctrl+K : l'assistant ; Alt+Origine : l'accueil ; Alt+1…9 : les
    // tuiles de l'accueil, dans l'ordre affiché (2026-11-13).
    final order = launcherOrder(entries);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showAssistant(context, ref, widget.user),
        if (index != null)
          const SingleActivator(LogicalKeyboardKey.home, alt: true): () =>
              open(null),
        for (final (n, i) in order.take(9).indexed)
          SingleActivator(_digits[n], alt: true): () => open(i),
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Thème blanc « verre » (iOS/macOS, 2026-10-28) : fond liquide.
            // Les taches bougent quand les lumières sont allumées. Style
            // industriel (2026-11-10) : fond UNI, sans taches de couleur.
            if (glass && !currentPalette(ref).industrial)
              Positioned.fill(
                child: LiquidBackground(
                  animate: ref.watch(signalBackgroundProvider),
                ),
              ),
            // Fond « signal électrique », éteignable (2026-10-28).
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
            AnimatedPadding(
              // L'encoche occupe le bord gauche ; réduite, le contenu
              // glisse et reprend la place (même mouvement qu'elle).
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              padding: glass && _islandCollapsed
                  ? const EdgeInsets.fromLTRB(
                      SideIsland.collapsedWidth + 4,
                      ScreenFrame.width,
                      ScreenFrame.width,
                      ScreenFrame.width,
                    )
                  : glass
                  ? const EdgeInsets.fromLTRB(
                      SideIsland.width + 2,
                      ScreenFrame.width,
                      ScreenFrame.width,
                      ScreenFrame.width,
                    )
                  : EdgeInsets.zero,
              child: Column(
                children: [
                  _TopBar(
                    title: index == null
                        ? 'Accueil'
                        : _display(entries[index].label),
                    user: widget.user,
                    glass: glass,
                    onHome: index == null ? null : () => open(null),
                  ),
                  if (!glass) Divider(height: 1, color: colors.line),
                  Expanded(
                    // Passage fluide entre l'accueil et une fonctionnalité.
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) =>
                          FadeTransition(opacity: animation, child: child),
                      child: index == null
                          ? _Launcher(
                              key: const ValueKey('accueil'),
                              user: widget.user,
                              entries: entries,
                              columns: widget.compact ? 2 : 3,
                              unread:
                                  ref
                                      .watch(unreadNotificationsProvider)
                                      .value ??
                                  0,
                              onOpen: open,
                            )
                          : KeyedSubtree(
                              key: ValueKey(entries[index].label),
                              child: entries[index].builder(
                                context,
                                widget.user,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            // Cadre noir fin autour de l'écran (2026-10-29).
            if (glass) const Positioned.fill(child: ScreenFrame()),
            // Encoche noire iOS : Accueil et Paramètres, toujours à portée.
            if (glass)
              Positioned(
                left: 0,
                top: 150,
                child: SideIsland(
                  collapsed: _islandCollapsed,
                  onToggle: () =>
                      setState(() => _islandCollapsed = !_islandCollapsed),
                  // Demande MEDMEDBEN du 2026-11-10 : l'Accueil va dans la barre
                  // du haut ; l'encoche garde réglages, couleurs et compte.
                  buttons: [
                    if (settings >= 0)
                      (
                        icon: LucideIcons.settings,
                        tooltip: 'Paramètres',
                        active: index == settings,
                        onTap: () => open(settings),
                      ),
                    (
                      icon: LucideIcons.palette,
                      tooltip: 'Palette de couleurs',
                      active: false,
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => const Dialog(child: PalettePanel()),
                      ),
                    ),
                    if (profile >= 0)
                      (
                        icon: LucideIcons.user,
                        tooltip: 'Mon profil',
                        active: index == profile,
                        onTap: () => open(profile),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Suit un raccourci demandé par un écran (tableau de bord, assistant).
  /// Après la frame : changer d'écran PENDANT la construction rejouerait le
  /// build en boucle.
  void _followRequest(List<AppDestination> entries) {
    final requested = ref.watch(requestedDestinationProvider);
    if (requested == null) return;
    final target = locate(entries, requested);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(requestedDestinationProvider.notifier).taken();
      if (target == null) return;
      final entry = entries[target.index];
      if (entry.sections.isNotEmpty) {
        ref
            .read(sectionIndexProvider.notifier)
            .set(entry.label, target.section);
      }
      setState(() => _index = target.index);
    });
  }
}

/// Ce que fait chaque fonctionnalité, en une ligne, sous sa tuile.
const _hints = {
  'Accueil': 'Les chiffres du jour et ce qui demande une action',
  'Vente': 'Encaisser, tickets, clients',
  'Devis': 'Préparer et suivre les devis',
  'Catalogue': 'Produits, prix, catégories',
  'Stock': 'La quantité de chaque produit',
  'Tâches': 'Le planning de l’équipe',
  'Transferts': 'Entre le dépôt et le magasin',
  'Achats': 'Commandes et réceptions fournisseurs',
  'Activité': 'Ce qui s’est passé, au fil de l’eau',
  'Rapports': 'Ventes, marges, produits',
  'Réappro': 'Ce qu’il faut racheter',
  'Inventaire': 'Compter et corriger le stock',
  'Fournisseurs': 'Fiches, dettes, paiements',
  'Utilisateurs': 'Comptes et rôles de l’équipe',
  'Paramètres': 'Magasin, impression, réglages',
  'Historique': 'Journal des opérations',
  'Signalements': 'Problèmes remontés par l’équipe',
  'Messages': 'Discuter avec l’équipe',
  'Notifications': 'Alertes et rappels',
  'Mon profil': 'Mot de passe, sessions, thème',
};

const _digits = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

/// Ordre des tuiles de l'accueil (l'essentiel, puis le reste), sans
/// l'accueil lui-même : Alt+1 est la 1re tuile, Alt+2 la 2e…
List<int> launcherOrder(List<AppDestination> entries) {
  final indexed = [for (final (i, d) in entries.indexed) (i, d)];
  return [
    for (final label in _essentials)
      ...indexed.where((e) => e.$2.label == label).map((e) => e.$1),
    for (final e in indexed)
      if (!_essentials.contains(e.$2.label)) e.$1,
  ].where((i) => entries[i].label != 'Accueil').toList();
}

/// L'essentiel d'un logiciel de vente, en tête et en grand.
const _essentials = [
  'Accueil',
  'Vente',
  'Stock',
  siteDestinationLabel,
  'Catalogue',
  'Transferts',
  'Achats',
];

/// L'écran d'accueil : le compte, puis les fonctionnalités en tuiles.
class _Launcher extends ConsumerWidget {
  const _Launcher({
    super.key,
    required this.user,
    required this.entries,
    required this.columns,
    required this.unread,
    required this.onOpen,
  });

  final AuthUser user;
  final List<AppDestination> entries;
  final int columns;
  final int unread;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AmpereColors.of(context);
    final indexed = [for (final (i, d) in entries.indexed) (i, d)];
    final main = [
      for (final label in _essentials)
        ...indexed.where((e) => e.$2.label == label),
    ];
    final others = [
      for (final e in indexed)
        if (!_essentials.contains(e.$2.label)) e,
    ];
    final profile = entries.indexWhere((d) => d.label == 'Mon profil');
    final order = launcherOrder(entries);

    Widget tile((int, AppDestination) e, {required bool big}) => _Tile(
      shortcut: switch (order.indexOf(e.$1)) {
        final n when n >= 0 && n < 9 => 'Alt+${n + 1}',
        _ => null,
      },
      icon: e.$2.label == 'Accueil' ? LucideIcons.layoutDashboard : e.$2.icon,
      title: _display(e.$2.label),
      hint: e.$2.sections.isEmpty
          ? _hints[e.$2.label] ?? ''
          : [
              for (final s in e.$2.sections)
                sectionTabLabels[s.label] ?? s.label,
            ].join(' · '),
      big: big,
      // Tableau de bord et Vente : mis en avant (demande du 2026-10-28) ;
      // la Boutique en ligne, pleine, en vert sauge (2026-12-03).
      prominent:
          e.$2.label == 'Accueil' ||
          e.$2.label == 'Vente' ||
          e.$2.label == siteDestinationLabel,
      tint: e.$2.label == siteDestinationLabel ? siteGradient : null,
      badge: e.$2.label == 'Notifications' ? unread : 0,
      onTap: () => onOpen(e.$1),
    );

    // La liste occupe TOUTE la largeur : l'ascenseur est au bord droit de
    // l'écran (demande du 2026-10-28), le contenu reste centré à 1120 px.
    return LayoutBuilder(
      builder: (context, box) {
        final side = ((box.maxWidth - 1120) / 2).clamp(32.0, double.infinity);
        return _LedScrollbar(
          child: ListView(
            padding: EdgeInsets.fromLTRB(side, 32, side, 40),
            children: [
              // Le compte : qui est connecté ; toucher ouvre « Mon profil ».
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: profile < 0 ? null : () => onOpen(profile),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.isGlass ? null : colors.accent,
                          gradient: colors.isGlass
                              ? colors.accentGradient
                              : null,
                          border: colors.isGlass
                              ? Border.all(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  width: 2,
                                )
                              : null,
                          boxShadow: colors.isGlass
                              ? const [
                                  BoxShadow(
                                    color: Color(0x40000000),
                                    blurRadius: 20,
                                    offset: Offset(0, 8),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          _initials(user.fullName),
                          style: AmpereType.h4.copyWith(
                            color: colors.isGlass
                                ? Colors.white
                                : colors.onAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bonjour ${user.fullName.split(' ').first}',
                              style: AmpereType.h1.copyWith(color: colors.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${user.fullName} · ${formatRoles(user.roles)} · '
                              '${formatDate(DateTime.now())}',
                              style: AmpereType.bodyDesktop.copyWith(
                                color: colors.ink3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              _Today(
                columns: columns == 2 ? 3 : 6,
                open: (label) {
                  final i = entries.indexWhere((d) => d.label == label);
                  if (i >= 0) onOpen(i);
                },
              ),
              const SizedBox(height: 28),
              _SectionLabel('L’essentiel'),
              const SizedBox(height: 12),
              _Grid(
                columns: columns,
                children: [for (final e in main) tile(e, big: true)],
              ),
              if (others.isNotEmpty) ...[
                const SizedBox(height: 32),
                _SectionLabel('Toutes les fonctionnalités'),
                const SizedBox(height: 12),
                _Grid(
                  columns: columns,
                  children: [for (final e in others) tile(e, big: false)],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AmpereType.label.copyWith(color: AmpereColors.of(context).ink3),
  );
}

/// Grille à colonnes égales, aérée.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = (box.maxWidth - _gap * (columns - 1)) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [for (final c in children) SizedBox(width: width, child: c)],
      );
    },
  );
}

/// Une fonctionnalité en tuile : grande (l'essentiel) ou moyenne (le reste).
/// Mise en avant : pleine (noir en clair, blanc en sombre).
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.hint,
    required this.big,
    required this.prominent,
    required this.onTap,
    this.badge = 0,
    this.shortcut,
    this.tint,
  });

  /// Couleur propre de la tuile, pleine (Boutique en ligne : vert sauge du
  /// site, demande MEDMEDBEN du 2026-12-03).
  final Gradient? tint;

  /// « Alt+3 » : la touche qui ouvre cette tuile.
  final String? shortcut;
  final IconData icon;
  final String title;
  final String hint;
  final bool big;
  final bool prominent;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    // Sur une teinte propre (vert sauge), le texte est blanc.
    final onFill = tint != null ? Colors.white : colors.onAccent;
    final ink = prominent ? onFill : colors.ink;
    final soft = prominent ? onFill.withValues(alpha: 0.7) : colors.ink3;
    final iconBox = Container(
      width: big ? 44 : 36,
      height: big ? 44 : 36,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: prominent ? onFill.withValues(alpha: 0.12) : null,
        border: Border.all(
          color: prominent ? onFill.withValues(alpha: 0.2) : colors.line,
        ),
      ),
      child: Badge.count(
        count: badge,
        isLabelVisible: badge > 0,
        child: Icon(icon, size: big ? 22 : 18, color: ink),
      ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (big ? AmpereType.h3 : AmpereType.rowTitle).copyWith(
                  color: ink,
                ),
              ),
            ),
            if (shortcut != null) ...[
              const SizedBox(width: 8),
              Text(
                shortcut!,
                style: AmpereType.meta.copyWith(
                  color: soft,
                  fontFeatures: AmpereType.tabular,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          hint,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AmpereType.meta.copyWith(color: soft),
        ),
      ],
    );
    if (colors.isGlass) {
      // Thème blanc « verre » : tuile translucide (ou dégradé bleu iOS pour
      // ce qui est mis en avant), coins très arrondis, flèche discrète.
      final light = prominent;
      final glassInk = light ? onFill : colors.ink;
      final glassSoft = light ? onFill.withValues(alpha: 0.8) : colors.ink3;
      final glassIcon = Container(
        width: big ? 44 : 36,
        height: big ? 44 : 36,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: light
              ? onFill.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: colors.isDark ? 0.06 : 0.7),
          border: Border.all(
            color: light
                ? onFill.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: colors.isDark ? 0.1 : 0.9),
          ),
        ),
        child: Badge.count(
          count: badge,
          isLabelVisible: badge > 0,
          child: Icon(
            icon,
            size: big ? 20 : 17,
            color: light ? onFill : colors.accent,
          ),
        ),
      );
      final body = Padding(
        padding: EdgeInsets.all(big ? 22 : 14),
        child: big
            ? SizedBox(
                height: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        glassIcon,
                        const Spacer(),
                        Icon(
                          LucideIcons.arrowUpRight,
                          size: 16,
                          color: glassSoft,
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.h4.copyWith(color: glassInk),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.meta.copyWith(color: glassSoft),
                    ),
                  ],
                ),
              )
            : Row(
                children: [
                  glassIcon,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.rowTitle.copyWith(color: glassInk),
                        ),
                        Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.meta.copyWith(color: glassSoft),
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.chevronRight, size: 16, color: glassSoft),
                ],
              ),
      );
      final tap = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: body,
        ),
      );
      return Semantics(
        button: true,
        label: title,
        child: light
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: tint ?? colors.accentGradient,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: tap,
              )
            : Glass(radius: 22, child: tap),
      );
    }
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: prominent ? colors.accent : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: tint != null
                ? Colors.transparent
                : prominent
                ? colors.accent
                : colors.line,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: tint ?? (prominent ? null : colors.cardGradient),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(big ? 20 : 14),
              child: big
                  ? SizedBox(
                      height: 118,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              iconBox,
                              const Spacer(),
                              Icon(
                                LucideIcons.arrowUpRight,
                                size: 18,
                                color: soft,
                              ),
                            ],
                          ),
                          const Spacer(),
                          text,
                        ],
                      ),
                    )
                  : Row(
                      children: [
                        iconBox,
                        const SizedBox(width: 12),
                        Expanded(child: text),
                        Icon(LucideIcons.chevronRight, size: 16, color: soft),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barre du haut : à l'accueil, le nom du logiciel ; dans une fonctionnalité,
/// le bouton « Accueil » (toujours à gauche) puis le titre. À droite :
/// assistant, synchronisation, thème.
class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.title,
    required this.user,
    this.onHome,
    this.glass = false,
  });

  final String title;
  final AuthUser user;

  /// Thème blanc « verre » : barre flottante translucide, logo en dégradé.
  final bool glass;

  /// Retour aux tuiles ; `null` quand on y est déjà.
  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AmpereColors.of(context);
    final pending = ref.watch(pendingMutationsCountProvider);
    final rejected = ref.watch(rejectedMutationsProvider);
    final reachable = ref.watch(serverReachableProvider);
    final home = onHome;

    final bar = Container(
      height: 50,
      color: glass ? null : colors.bg,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Le LOGO est le bouton Accueil (choix MEDMEDBEN du 2026-11-10) :
          // au survol, l'éclair devient une maison.
          _HomeLogo(onTap: home),
          if (home != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: colors.ink3,
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AmpereType.h4.copyWith(color: colors.ink2),
              ),
            ),
          ],
          if (home == null) const Spacer(),
          // Ajout d'un produit TOUJOURS à portée (demande MEDMEDBEN du
          // 2026-11-15), pour qui a le droit de créer.
          if (CatalogRights(user).canWriteProducts) ...[
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () =>
                  quickAddProduct(context, ref, CatalogRights(user)),
              icon: const Icon(LucideIcons.packagePlus, size: 17),
              label: const Text('Ajouter un produit'),
            ),
            const SizedBox(width: 4),
          ],
          // Assistant (2026-10-05) : actions préparées, Ctrl+K au clavier.
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Assistant (Ctrl+K)',
            onPressed: () => showAssistant(context, ref, user),
            icon: const Icon(LucideIcons.sparkles, size: 17),
          ),
          const SizedBox(width: 6),
          SyncIndicator(
            pendingCount: pending.value ?? 0,
            rejectedCount: rejected.value?.length ?? 0,
            isOffline: !reachable,
            onTap: () => showSyncPanel(context),
          ),
          const SizedBox(width: 6),
          // Lumières (LED de fond) ; la palette est dans l'encoche (thème
          // verre, 2026-11-10), sinon ici.
          const _LightsMenu(),
          if (!glass) const _PaletteMenu(),
        ],
      ),
    );
    if (!glass) return bar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 8, 4),
      child: Glass(radius: 18, child: bar),
    );
  }
}

/// Logo + nom du magasin, qui ramène à l'accueil (`onTap` null : on y est).
class _HomeLogo extends StatefulWidget {
  const _HomeLogo({required this.onTap});

  final VoidCallback? onTap;

  @override
  State<_HomeLogo> createState() => _HomeLogoState();
}

class _HomeLogoState extends State<_HomeLogo> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final active = widget.onTap != null;
    final house = active && _hover;
    final logo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: colors.accentGradient,
            borderRadius: BorderRadius.circular(11),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: Icon(
              // `zap` est le SEUL éclair du système (§5).
              house ? LucideIcons.house : LucideIcons.zap,
              key: ValueKey(house),
              size: 16,
              color: colors.onAccent,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'Shino Lighting',
          style: AmpereType.h4.copyWith(
            color: house ? colors.accent : colors.ink,
          ),
        ),
      ],
    );
    if (!active) return logo;
    return Tooltip(
      message: 'Accueil (Alt+Origine)',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(onTap: widget.onTap, child: logo),
      ),
    );
  }
}

/// « Aujourd'hui » (demande MEDMEDBEN du 2026-10-28) : l'essentiel à savoir
/// AVANT d'ouvrir une fonctionnalité — caisse, messages, tâches, alerte, plus
/// les ventes du jour et ce qui arrive (transferts, livraisons). Une ligne de
/// petites cartes, chacune cliquable vers l'écran où agir. Un bloc que le
/// serveur n'envoie pas (droits) n'est pas affiché ; rien à montrer : rien.
class _Today extends ConsumerWidget {
  const _Today({required this.columns, required this.open});

  final int columns;
  final ValueChanged<String> open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider).value;
    final conversations = ref.watch(conversationsProvider(false)).value;
    final unreadMessages = conversations?.data.fold<int>(
      0,
      (sum, c) => sum + c.unread,
    );

    final cash = summary?.cash;
    final tasks = summary?.tasks;
    final stock = summary?.stock;
    final customers = summary?.customers;
    final sales = summary?.sales;
    final transfers = depotEnabled ? summary?.transfers : null;
    final purchases = summary?.purchases;

    // L'alerte la plus grave du moment, une seule.
    final alert = stock != null && stock.outOfStockCount > 0
        ? (StatusTone.error, '${stock.outOfStockCount} en rupture', 'Stock')
        : customers != null && customers.overdue > 0
        ? (StatusTone.error, 'Créances ${formatDA(customers.overdue)}', 'Vente')
        : stock != null && stock.lowCount > 0
        ? (StatusTone.warn, '${stock.lowCount} sous le seuil', 'Stock')
        : (stock != null || customers != null)
        ? (StatusTone.ok, 'Aucune alerte', 'Stock')
        : null;

    final items = <_TodayItem>[
      if (cash != null)
        _TodayItem(
          icon: cash.open ? LucideIcons.wallet : LucideIcons.lock,
          label: 'Caisse',
          value: cash.open ? formatDA(cash.currentAmount) : 'Fermée',
          tone: cash.open ? StatusTone.ok : StatusTone.warn,
          target: 'Vente',
        ),
      if (unreadMessages != null)
        _TodayItem(
          icon: LucideIcons.messagesSquare,
          label: 'Messages',
          value: unreadMessages == 0
              ? 'Rien de nouveau'
              : '$unreadMessages non lu${unreadMessages > 1 ? 's' : ''}',
          tone: unreadMessages == 0 ? StatusTone.neutral : StatusTone.info,
          target: 'Messages',
        ),
      if (tasks != null)
        _TodayItem(
          icon: LucideIcons.listChecks,
          label: 'Tâches',
          value: tasks.late > 0
              ? '${tasks.open} à faire · ${tasks.late} en retard'
              : '${tasks.open} à faire',
          tone: tasks.late > 0
              ? StatusTone.error
              : tasks.open > 0
              ? StatusTone.info
              : StatusTone.ok,
          target: 'Tâches',
        ),
      if (alert case (final tone, final text, final target))
        _TodayItem(
          icon: LucideIcons.triangleAlert,
          label: 'Alerte',
          value: text,
          tone: tone,
          target: target,
        ),
      if (sales != null)
        _TodayItem(
          icon: LucideIcons.banknote,
          label: 'Ventes du jour',
          value:
              '${formatDA(sales.revenueTtc)} · ${sales.count} vente${sales.count > 1 ? 's' : ''}',
          tone: StatusTone.neutral,
          target: 'Accueil',
        ),
      if (transfers != null || purchases != null)
        _TodayItem(
          icon: LucideIcons.truck,
          label: 'À traiter',
          value: [
            if (transfers != null) '${transfers.toPrepare} transfert(s)',
            if (purchases != null) '${purchases.toReceive} livraison(s)',
          ].join(' · '),
          tone: (transfers?.toPrepare ?? 0) + (purchases?.toReceive ?? 0) > 0
              ? StatusTone.info
              : StatusTone.neutral,
          target: transfers != null ? 'Transferts' : 'Achats',
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Aujourd’hui'),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 10.0;
            final perRow = columns.clamp(1, items.length);
            final width = (box.maxWidth - gap * (perRow - 1)) / perRow;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in items)
                  SizedBox(
                    width: width,
                    child: _TodayCard(item: item, onTap: open),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TodayItem {
  const _TodayItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
    required this.target,
  });

  final IconData icon;
  final String label;
  final String value;
  final StatusTone tone;

  /// Destination ouverte au clic (libellé de [destinationsFor]).
  final String target;
}

/// Petite carte : un point d'état, le libellé, la valeur. Discrète.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.item, required this.onTap});

  final _TodayItem item;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    if (colors.isGlass) {
      final dot = item.tone.foreground(colors);
      return Glass(
        radius: 16,
        opacity: 0.5,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onTap(item.target),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  // Point lumineux d'état.
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: dot.withValues(alpha: 0.7),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(item.icon, size: 15, color: colors.ink3),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.bodyStrong.copyWith(
                            color: colors.ink,
                          ),
                        ),
                        Text(
                          item.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.meta.copyWith(
                            color: colors.ink3,
                            fontFeatures: AmpereType.tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: colors.cardGradient),
        child: InkWell(
          onTap: () => onTap(item.target),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(item.icon, size: 16, color: colors.ink2),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: item.tone.foreground(colors),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AmpereType.meta.copyWith(
                                color: colors.ink3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        item.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                          fontFeatures: AmpereType.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton qui ouvre un panneau sous lui (palettes, lumières).
class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.icon,
    required this.tooltip,
    required this.panel,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final Widget panel;
  final Color? color;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    alignmentOffset: const Offset(-240, 6),
    style: MenuStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    menuChildren: [panel],
    builder: (context, controller, _) => IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: tooltip,
      onPressed: () =>
          controller.isOpen ? controller.close() : controller.open(),
      icon: Icon(icon, size: 17, color: color),
    ),
  );
}

/// Palettes : une barre de pastilles, clairs puis sombres.
class _PaletteMenu extends ConsumerWidget {
  const _PaletteMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _PanelButton(
    icon: LucideIcons.palette,
    tooltip: 'Palette de couleurs',
    panel: const PalettePanel(),
  );
}

/// Lumières : allumer/éteindre les LED, leur couleur, l'ambiance.
class _LightsMenu extends ConsumerWidget {
  const _LightsMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _PanelButton(
    icon: LucideIcons.lightbulb,
    tooltip: 'Lumières (LED de fond)',
    color: ref.watch(signalBackgroundProvider)
        ? AmpereColors.of(context).accent
        : AmpereColors.of(context).ink3,
    panel: const LightsPanel(),
  );
}

/// Ascenseur « LED » (2026-10-28) : un tube fin aux couleurs de l'accent sur un
/// rail à peine allumé, toujours visible, au bord de l'écran.
class _LedScrollbar extends StatefulWidget {
  const _LedScrollbar({required this.child});

  final Widget child;

  @override
  State<_LedScrollbar> createState() => _LedScrollbarState();
}

class _LedScrollbarState extends State<_LedScrollbar> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    return RawScrollbar(
      controller: _controller,
      thumbVisibility: true,
      trackVisibility: true,
      thickness: 5,
      radius: const Radius.circular(3),
      trackRadius: const Radius.circular(3),
      thumbColor: colors.accent.withValues(alpha: 0.85),
      trackColor: colors.accent.withValues(alpha: 0.08),
      trackBorderColor: Colors.transparent,
      crossAxisMargin: 3,
      mainAxisMargin: 6,
      child: PrimaryScrollController(
        controller: _controller,
        // Au poste aussi (par défaut, seul le mobile en hérite).
        automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
        child: ScrollConfiguration(
          // L'ascenseur par défaut ferait doublon.
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: widget.child,
        ),
      ),
    );
  }
}
