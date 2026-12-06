import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../ui/widgets/search_picker.dart';
import '../../auth/data/auth_models.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../data/site_api.dart';
import '../data/site_shop_api.dart';
import 'publication_editor.dart';
import 'site_admin_tabs.dart';
import 'site_orders_tab.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

/// BOUTIQUE EN LIGNE (demande MEDMEDBEN du 2026-12-03) : les fiches produit du
/// site LOOKMAN ELEC, aux couleurs du site. Étape 1 : les publications.
class SiteScreen extends StatelessWidget {
  const SiteScreen({super.key, required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) => Theme(
    data: siteTheme(Theme.of(context)),
    child: ColoredBox(
      color: SiteColors.bg,
      child: _SiteTabs(user: user),
    ),
  );
}

enum _Tab { fiches, commandes, vitrine, indicateurs, reglages }

/// Onglets : Fiches et Commandes (vendeur, admin) ; Vitrine, Indicateurs,
/// Réglages (admin seul, comme le serveur).
class _SiteTabs extends ConsumerStatefulWidget {
  const _SiteTabs({required this.user});
  final AuthUser user;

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
      if (admin) ...[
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
    final margin = MediaQuery.sizeOf(context).width >= 768 ? 28.0 : 16.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(margin, 12, margin, 4),
          child: SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (tab, icon, label) in tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Material(
                      color: _tab == tab ? SiteColors.sageDeep : Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => setState(() => _tab = tab),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 17,
                                color: _tab == tab
                                    ? Colors.white
                                    : SiteColors.sageDeep,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _tab == tab
                                      ? Colors.white
                                      : SiteColors.ink,
                                ),
                              ),
                              if (tab == _Tab.commandes && toCall > 0) ...[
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
                                    '$toCall',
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
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: switch (_tab) {
            _Tab.fiches => const _Publications(),
            _Tab.commandes => SiteOrdersTab(margin: margin),
            _Tab.vitrine => SiteShowcaseTab(margin: margin),
            _Tab.indicateurs => SiteStatsTab(margin: margin),
            _Tab.reglages => SiteSettingsTab(margin: margin),
          },
        ),
      ],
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

  bool _matches(SitePublication p) {
    final q = _search.trim().toLowerCase();
    if (q.isNotEmpty &&
        !'${p.title} ${p.productName} ${p.productSku} ${p.category ?? ''}'
            .toLowerCase()
            .contains(q)) {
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

  Future<void> _create(List<SitePublication> existing) async {
    final taken = {for (final p in existing) p.productId};
    // Articles du stock : attendus s'ils ne sont pas encore chargés.
    final products = [
      for (final p in await ref.read(activeProductsProvider.future))
        if (!taken.contains(p.id)) p,
    ];
    if (!mounted) return;
    final chosen = await showDialog<Product>(
      context: context,
      builder: (context) => _ChooseArticle(products: products),
    );
    if (chosen == null || !mounted) return;
    try {
      final created = await ref.read(siteApiProvider).create({
        'productId': chosen.id,
      });
      ref.invalidate(sitePublicationsProvider);
      if (mounted) await openPublicationEditor(context, created);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(sitePublicationsProvider);
    // Garde la liste des articles chargée pour « Nouvelle fiche ».
    ref.watch(activeProductsProvider);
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
                onCreate: data.hasValue ? () => _create(all) : null,
              ),
            ),
          ),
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
                                onSelected: (_) => setState(() => _filter = f),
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
                  onPressed: () => _create(all),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Créer la première fiche'),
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

/// Choix de l'article du stock à publier.
class _ChooseArticle extends StatefulWidget {
  const _ChooseArticle({required this.products});

  final List<Product> products;

  @override
  State<_ChooseArticle> createState() => _ChooseArticleState();
}

class _ChooseArticleState extends State<_ChooseArticle> {
  String? _id;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle fiche du site'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Quel article du stock voulez-vous présenter sur le site ? Son '
              'prix suit le tarif du logiciel.',
              style: TextStyle(color: SiteColors.mid),
            ),
            const SizedBox(height: 14),
            if (widget.products.isEmpty)
              const Text('Tous les articles actifs ont déjà leur fiche.')
            else
              SearchPickerField<Product>(
                options: widget.products,
                idOf: (p) => p.id,
                labelOf: (p) => '${p.name} · ${p.sku}',
                searchTextOf: (p) => '${p.name} ${p.sku} ${p.barcode}',
                value: _id,
                hint: 'Article du stock',
                onChanged: (v) => setState(() => _id = v),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _id == null
              ? null
              : () => Navigator.of(
                  context,
                ).pop(widget.products.firstWhere((p) => p.id == _id)),
          child: const Text('Créer la fiche'),
        ),
      ],
    );
  }
}

/// Prix d'une fiche : promo (et prix barré) si active.
String sitePriceLabel(SitePublication p) =>
    p.priceHt == null ? 'Sans prix' : formatDA(p.promoPrice ?? p.priceHt!);
