import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../ui/navigation.dart';
import '../../auth/data/auth_models.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../data/site_api.dart';
import '../data/site_shop_api.dart';
import 'publication_editor.dart';
import 'site_admin_tabs.dart';
import 'site_layout_tab.dart';
import 'site_links_tab.dart';
import 'site_orders_tab.dart';
import 'site_theme.dart';
import 'site_widgets.dart';
import '../../../core/search.dart';

/// BOUTIQUE EN LIGNE : l'espace qui gère le site LOOKMAN ELEC, aux couleurs
/// du site. Plein écran (`onExit`, demande MEDMEDBEN du 2026-12-07) : un
/// « autre espace » du logiciel, avec sa barre verte et le retour au logiciel.
class SiteScreen extends ConsumerWidget {
  const SiteScreen({super.key, required this.user, this.onExit});

  final AuthUser user;

  /// Plein écran : ramène au logiciel (aussi quand une action, comme « Mettre
  /// au panier de vente », demande une autre rubrique).
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exit = onExit;
    if (exit != null) {
      ref.listen(requestedDestinationProvider, (_, next) {
        if (next != null) exit();
      });
    }
    return Theme(
      data: siteTheme(Theme.of(context)),
      child: exit == null
          ? ColoredBox(
              color: SiteColors.bg,
              child: _SiteTabs(user: user),
            )
          : Scaffold(
              backgroundColor: SiteColors.bg,
              body: _SiteTabs(user: user, onExit: exit),
            ),
    );
  }
}

/// Adresse publique du site.
final siteUri = Uri.parse(siteBaseUrl);

enum _Tab {
  fiches,
  commandes,
  liens,
  miseEnPage,
  vitrine,
  indicateurs,
  reglages,
}

/// Onglets : Fiches et Commandes (vendeur, admin) ; Vitrine, Indicateurs,
/// Réglages (admin seul, comme le serveur).
class _SiteTabs extends ConsumerStatefulWidget {
  const _SiteTabs({required this.user, this.onExit});
  final AuthUser user;
  final VoidCallback? onExit;

  @override
  ConsumerState<_SiteTabs> createState() => _SiteTabsState();
}

class _SiteTabsState extends ConsumerState<_SiteTabs> {
  _Tab _tab = _Tab.fiches;

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final admin = u.hasRole('ADMIN') && u.can('site.manage');
    final tabs = [
      (_Tab.fiches, LucideIcons.layoutGrid, 'Fiches'),
      if (u.can('site.orders'))
        (_Tab.commandes, LucideIcons.shoppingBag, 'Commandes'),
      // Liens à copier pour les pubs (2026-12-28) : rien de secret.
      (_Tab.liens, LucideIcons.link, 'Liens'),
      if (admin) ...[
        (_Tab.miseEnPage, LucideIcons.layoutTemplate, 'Mise en page'),
        (_Tab.vitrine, LucideIcons.store, 'Vitrine'),
        (_Tab.indicateurs, LucideIcons.chartLine, 'Indicateurs'),
        (_Tab.reglages, LucideIcons.settings2, 'Réglages'),
      ],
    ];
    final toCall = u.can('site.orders')
        ? (ref.watch(siteOrdersProvider).value ?? const <SiteOrder>[])
              .where(
                (o) =>
                    o.status == OrderStatus.nouvelle ||
                    o.status == OrderStatus.injoignable,
              )
              .length
        : 0;
    final width = MediaQuery.sizeOf(context).width;
    final margin = width >= 768 ? 28.0 : 16.0;
    final full = widget.onExit != null;

    Widget pills({required bool onDark}) => SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (tab, icon, label) in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Pill(
                icon: icon,
                label: label,
                selected: _tab == tab,
                onDark: onDark,
                badge: tab == _Tab.commandes ? toCall : 0,
                onTap: () => setState(() => _tab = tab),
              ),
            ),
        ],
      ),
    );

    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(_tab),
        child: switch (_tab) {
          _Tab.fiches => const _Publications(),
          _Tab.commandes => SiteOrdersTab(margin: margin),
          _Tab.liens => SiteLinksTab(margin: margin),
          _Tab.miseEnPage => SiteLayoutTab(margin: margin),
          _Tab.vitrine => SiteShowcaseTab(margin: margin),
          _Tab.indicateurs => SiteStatsTab(margin: margin),
          _Tab.reglages => SiteSettingsTab(margin: margin),
        },
      ),
    );

    if (!full) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(margin, 12, margin, 4),
            child: pills(onDark: false),
          ),
          Expanded(child: body),
        ],
      );
    }

    // Barre de l'espace : marque, onglets, voir le site, retour au logiciel.
    final wide = width >= 980;
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(LucideIcons.store, color: Colors.white, size: 19),
        ),
        const SizedBox(width: 10),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'LOOKMAN ELEC',
              style: siteDisplay.copyWith(
                color: Colors.white,
                fontSize: 16,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              'Gestion du site',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
    final visit = TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      onPressed: () => launchUrl(siteUri, mode: LaunchMode.externalApplication),
      icon: const Icon(LucideIcons.externalLink, size: 16),
      label: const Text('Voir le site'),
    );
    final back = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: SiteColors.sageDeep,
        minimumSize: const Size(0, 40),
        shape: const StadiumBorder(),
      ),
      onPressed: widget.onExit,
      icon: const Icon(LucideIcons.arrowLeft, size: 17),
      label: const Text('Retour au logiciel'),
    );
    final bar = Container(
      decoration: const BoxDecoration(
        gradient: siteGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x334E6C58),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(margin, 12, margin, 14),
          child: wide
              ? Row(
                  children: [
                    brand,
                    const SizedBox(width: 28),
                    Expanded(child: pills(onDark: true)),
                    visit,
                    const SizedBox(width: 8),
                    back,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Retour au logiciel',
                          color: Colors.white,
                          onPressed: widget.onExit,
                          icon: const Icon(LucideIcons.arrowLeft),
                        ),
                        const SizedBox(width: 4),
                        brand,
                        const Spacer(),
                        IconButton(
                          tooltip: 'Voir le site',
                          color: Colors.white,
                          onPressed: () => launchUrl(
                            siteUri,
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(LucideIcons.externalLink, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    pills(onDark: true),
                  ],
                ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bar,
        Expanded(child: body),
      ],
    );
  }
}

/// Onglet en pastille : plein quand il est choisi ; sur la barre verte, en
/// verre clair.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onDark,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool onDark;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (onDark ? Colors.white : SiteColors.sageDeep)
        : (onDark ? Colors.white.withValues(alpha: 0.14) : Colors.white);
    final fg = selected
        ? (onDark ? SiteColors.sageDeep : Colors.white)
        : (onDark ? Colors.white : SiteColors.ink);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(21),
        boxShadow: selected
            ? const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(21),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(fontWeight: FontWeight.w600, color: fg),
                ),
                if (badge > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: SiteColors.gold,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _Filter { all, published, draft, hidden, promo }

class _Publications extends ConsumerStatefulWidget {
  const _Publications();

  @override
  ConsumerState<_Publications> createState() => _PublicationsState();
}

class _PublicationsState extends ConsumerState<_Publications> {
  _Filter _filter = _Filter.all;
  String _search = '';

  /// Vue « Ajouter un article du stock » (sinon : les fiches du site).
  bool _adding = false;
  String _articleSearch = '';
  String? _busy;

  bool _matches(SitePublication p) {
    if (!matchesSearch(
      '${p.title} ${p.productName} ${p.productSku} ${p.category ?? ''}',
      _search,
    )) {
      return false;
    }
    return switch (_filter) {
      _Filter.all => true,
      _Filter.published => p.status == SiteStatus.published,
      _Filter.draft => p.status == SiteStatus.draft,
      _Filter.hidden => p.status == SiteStatus.hidden,
      _Filter.promo => p.activePromo != null,
    };
  }

  /// Un geste : la fiche est créée (brouillon) puis l'éditeur s'ouvre.
  Future<void> _publish(Product product) async {
    setState(() => _busy = product.id);
    try {
      final created = await ref.read(siteApiProvider).create({
        'productId': product.id,
      });
      ref.invalidate(sitePublicationsProvider);
      if (!mounted) return;
      setState(() => _adding = false);
      await openPublicationEditor(context, created);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.userMessage)));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Articles du stock pas encore sur le site, filtrés par la recherche.
  List<Widget> _articleSlivers(
    List<Product> products,
    List<SitePublication> all,
    double margin,
    bool loading,
  ) {
    final taken = {for (final p in all) p.productId};
    final q = _articleSearch.trim();
    final free = searchFilter(
      products.where((p) => !taken.contains(p.id)),
      _articleSearch,
      (p) => '${p.name} ${p.sku} ${p.barcode}',
    );
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(margin, 8, margin, 10),
        sliver: SliverToBoxAdapter(
          child: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Chercher un article du stock (nom, référence, code)',
              prefixIcon: Icon(LucideIcons.search, size: 18),
            ),
            onChanged: (v) => setState(() => _articleSearch = v),
          ),
        ),
      ),
      if (loading)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(color: SiteColors.sage),
          ),
        )
      else if (free.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: SiteEmpty(
            icon: LucideIcons.packageCheck,
            title: q.isEmpty ? 'Tout est déjà sur le site' : 'Aucun article',
            message: q.isEmpty
                ? 'Chaque article actif du stock a déjà sa fiche.'
                : 'Aucun article du stock ne correspond à « $_articleSearch ».',
          ),
        )
      // Liste déroulante (demande MEDMEDBEN du 2026-12-07) : rien tant qu'on
      // ne tape pas, puis 8 propositions au plus, dans un seul cadre.
      else if (q.isEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin + 6, 0, margin, 32),
          sliver: SliverToBoxAdapter(
            child: Text(
              '${free.length} article${free.length > 1 ? 's' : ''} du stock '
              'pas encore sur le site : tapez son nom pour le trouver.',
              style: const TextStyle(color: SiteColors.mid),
            ),
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, 0, margin, 32),
          sliver: SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: SiteColors.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x141B231E),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, p) in free.take(8).indexed) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: 66,
                        color: SiteColors.line,
                      ),
                    _ArticleRow(
                      product: p,
                      busy: _busy == p.id,
                      onAdd: _busy == null ? () => _publish(p) : null,
                    ),
                  ],
                  if (free.length > 8)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '… et ${free.length - 8} autres : précisez la recherche.',
                        style: const TextStyle(
                          color: SiteColors.mid,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(sitePublicationsProvider);
    final productsAsync = ref.watch(activeProductsProvider);
    final products = productsAsync.value ?? const <Product>[];
    final width = MediaQuery.sizeOf(context).width;
    final margin = width >= 768 ? 28.0 : 16.0;
    final all = data.value ?? const <SitePublication>[];
    final shown = all.where(_matches).toList();

    return RefreshIndicator(
      color: SiteColors.sageDeep,
      onRefresh: () async => ref.invalidate(sitePublicationsProvider),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(margin, 16, margin, 8),
            sliver: SliverToBoxAdapter(
              child: SiteHeader(
                publications: all,
                onCreate: () => setState(() => _adding = true),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(margin, 6, margin, 4),
            sliver: SliverToBoxAdapter(
              child: _ModeSwitch(
                adding: _adding,
                count: all.length,
                onChanged: (v) => setState(() => _adding = v),
              ),
            ),
          ),
          if (!_adding)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
              sliver: SliverToBoxAdapter(
                // Téléphone : filtres sur UNE ligne qui défile, recherche
                // dessous ; poste : tout sur une rangée.
                child: Flex(
                  direction: width >= 768 ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: width >= 768
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.stretch,
                  children: [
                    // Poste : la place restante à côté de la recherche.
                    Flexible(
                      flex: width >= 768 ? 1 : 0,
                      child: SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final (f, label) in [
                              (_Filter.all, 'Toutes'),
                              (_Filter.published, 'Publiées'),
                              (_Filter.draft, 'Brouillons'),
                              (_Filter.hidden, 'Masquées'),
                              (_Filter.promo, 'En promo'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: _filter == f,
                                  showCheckmark: false,
                                  onSelected: (_) =>
                                      setState(() => _filter = f),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: width >= 768 ? 12 : 0,
                      height: width >= 768 ? 0 : 10,
                    ),
                    SizedBox(
                      width: width >= 768 ? 280 : double.infinity,
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Chercher une fiche',
                          prefixIcon: Icon(LucideIcons.search, size: 17),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_adding)
            ..._articleSlivers(products, all, margin, !productsAsync.hasValue)
          else
            switch (data) {
              AsyncError(:final error) => SliverFillRemaining(
                hasScrollBody: false,
                child: SiteEmpty(
                  icon: LucideIcons.wifiOff,
                  title: 'Fiches indisponibles',
                  message: error is ApiException
                      ? error.userMessage
                      : 'Réessayez dans un instant.',
                ),
              ),
              AsyncData() when all.isEmpty => SliverFillRemaining(
                hasScrollBody: false,
                child: SiteEmpty(
                  icon: LucideIcons.store,
                  title: 'Aucune fiche pour le moment',
                  message:
                      'Choisissez un article du stock, donnez-lui ses photos, '
                      'sa description et ses couleurs : il apparaîtra sur le '
                      'site dès que vous le publiez.',
                  action: FilledButton.icon(
                    onPressed: () => setState(() => _adding = true),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('Ajouter un article du stock'),
                  ),
                ),
              ),
              AsyncData() => SliverPadding(
                padding: EdgeInsets.fromLTRB(margin, 4, margin, 32),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: width >= 768 ? 260 : 220,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.66,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => PublicationCard(
                      publication: shown[i],
                      onTap: () => openPublicationEditor(context, shown[i]),
                    ),
                    childCount: shown.length,
                  ),
                ),
              ),
              _ => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: SiteColors.sage),
                ),
              ),
            },
        ],
      ),
    );
  }
}

/// Bascule « Sur le site » / « Ajouter un article du stock ».
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.adding,
    required this.count,
    required this.onChanged,
  });

  final bool adding;
  final int count;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget half(bool value, IconData icon, String label) => Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: adding == value ? SiteColors.sageDeep : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: adding == value ? Colors.white : SiteColors.sageDeep,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: adding == value ? Colors.white : SiteColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: SiteColors.line),
      ),
      child: Row(
        children: [
          half(false, LucideIcons.layoutGrid, 'Sur le site ($count)'),
          half(true, LucideIcons.plus, 'Ajouter un article'),
        ],
      ),
    );
  }
}

/// Un article du stock, prêt à passer sur le site d'un geste.
class _ArticleRow extends StatelessWidget {
  const _ArticleRow({required this.product, required this.busy, this.onAdd});

  final Product product;
  final bool busy;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 560;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: SiteColors.sageSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              LucideIcons.package,
              size: 19,
              color: SiteColors.sageDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: SiteColors.ink,
                  ),
                ),
                Text(
                  product.sku,
                  style: const TextStyle(color: SiteColors.mid, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: SiteColors.sage,
              ),
            )
          else if (narrow)
            IconButton.filled(
              tooltip: 'Mettre sur le site',
              style: IconButton.styleFrom(
                backgroundColor: SiteColors.sageDeep,
                foregroundColor: Colors.white,
              ),
              onPressed: onAdd,
              icon: const Icon(LucideIcons.plus, size: 18),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                shape: const StadiumBorder(),
              ),
              onPressed: onAdd,
              icon: const Icon(LucideIcons.plus, size: 17),
              label: const Text('Mettre sur le site'),
            ),
        ],
      ),
    );
  }
}

/// Prix d'une fiche : promo (et prix barré) si active.
String sitePriceLabel(SitePublication p) =>
    p.price == null ? 'Sans prix' : formatDA(p.promoPrice ?? p.price!);
