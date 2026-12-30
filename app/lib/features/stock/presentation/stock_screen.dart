import 'stock_mobile.dart';
import 'stock_value_card.dart';
import '../application/stock_value.dart';
import '../../../core/single_stock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../home/presentation/home_screen.dart';
import '../../catalog/presentation/catalog_screen.dart';
import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/quantity.dart';
import '../../../ui/breakpoints.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/ampere_controls.dart';
import '../../../ui/widgets/form_panel.dart';
import '../../../ui/widgets/export_button.dart';
import '../../../ui/navigation.dart';
import '../../../ui/widgets/page_kit.dart';
import '../../../ui/widgets/pill_tabs.dart';
import '../../../ui/widgets/screen_state.dart';
import '../../auth/data/auth_models.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/product_photo.dart';
import '../../catalog/presentation/product_views.dart';
import '../application/stock_controller.dart';
import '../data/stock_api.dart';
import '../data/stock_models.dart';
import '../../scan/presentation/scan_screen.dart';
import 'loss_form.dart';
import 'stock_status.dart';
import '../../catalog/presentation/requested_search.dart';

/// Droits du stock, MIROIRS des guards serveur (`docs/permissions.md`).
class StockRights {
  StockRights(AuthUser user)
    : canDeclareLoss =
          (user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
          user.can('stock.loss'),
      canValidateLoss =
          user.hasRole('ADMIN') && user.can('stock.adjust.validate'),
      // `POST /stock/entries` : ADMIN|MAGASINIER + stock.adjust.
      canAddStock =
          (user.hasRole('ADMIN') || user.hasRole('MAGASINIER')) &&
          user.can('stock.adjust');

  final bool canDeclareLoss;
  final bool canAddStock;
  final bool canValidateLoss;
}

enum _Section { levels, losses }

/// Filtre des niveaux, porté par les tuiles colorées.
enum _Filter { all, out, low, ok }

_Filter _filterOf(StockState state) => switch (state) {
  StockState.out => _Filter.out,
  StockState.low => _Filter.low,
  StockState.inStock => _Filter.ok,
};

/// Stock : niveaux par produit (magasin · dépôt · transit · total · disponible)
/// et pertes / casse. Lu EN LIGNE — un stock périmé affiché comme vrai
/// tromperait une vente (docs/context.md).
///
/// Refonte du 2026-10-13 (MEDMEDBEN) : chiffres clés colorés qui filtrent, les
/// actions du stock en boutons expliqués, et un guide quand tout est vide.
class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key, required this.user});

  final AuthUser user;

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  _Section _section = _Section.levels;

  @override
  Widget build(BuildContext context) {
    final rights = StockRights(widget.user);
    final isDesktop = isDesktopWidth(MediaQuery.sizeOf(context).width);
    final margin = isDesktop
        ? AmpereGeometry.screenMarginDesktop
        : AmpereGeometry.screenMarginMobile;
    final pending = rights.canDeclareLoss
        ? ref.watch(stockLossesProvider(StockLossStatus.pending)).value?.length
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rights.canDeclareLoss)
          Padding(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PillTabs<_Section>(
                items: [
                  (_Section.levels, LucideIcons.layers, 'Niveaux'),
                  (
                    _Section.losses,
                    LucideIcons.triangleAlert,
                    pending == null || pending == 0
                        ? 'Pertes'
                        : 'Pertes · $pending',
                  ),
                ],
                selected: _section,
                onSelect: (s) => setState(() => _section = s),
              ),
            ),
          ),
        Expanded(
          child: _section == _Section.losses && rights.canDeclareLoss
              ? _LossesSection(margin: margin, rights: rights)
              : _LevelsSection(
                  margin: margin,
                  isDesktop: isDesktop,
                  user: widget.user,
                  rights: rights,
                ),
        ),
      ],
    );
  }
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(label: 'Fermer', onPressed: () {}),
      ),
    );
}

ScreenStateView _errorView(Object error, VoidCallback retry) => ScreenStateView(
  status: error is ApiException && error.isOffline
      ? ScreenStatus.offline
      : ScreenStatus.error,
  message: error is ApiException ? error.userMessage : null,
  onRetry: retry,
);

/// Identifiants du magasin, du dépôt et du transit (emplacements uniques).
Map<String, String> _stockLocationIds(List<StorageLocation> locations) => {
  for (final l in locations)
    if (!l.isBin) l.type: l.id,
};

/// Entrée de stock sans achat (depuis l'écran ou la fiche d'un produit).
Future<void> _addStock(BuildContext context, [Product? product]) async {
  final movement = await openFormPanel<StockMovementEntry>(
    context,
    LossForm.entry(product: product),
  );
  if (movement == null || !context.mounted) return;
  _snack(
    context,
    'Stock ajouté : +${formatQuantity(movement.quantity)}, à votre nom.',
  );
}

/// Déclaration d'une perte (depuis l'écran ou la fiche d'un produit).
Future<void> _declareLoss(
  BuildContext context,
  StockRights rights, [
  Product? product,
]) async {
  final loss = await openFormPanel<StockLoss>(
    context,
    // Perte appliquée aussitôt pour tous depuis le 2026-11-07.
    LossForm(appliesImmediately: true, product: product),
  );
  if (loss == null || !context.mounted) return;
  _snack(
    context,
    loss.status == StockLossStatus.pending
        ? 'Perte envoyée à l’administrateur pour validation.'
        : 'Perte enregistrée, stock mis à jour.',
  );
}

class _LevelsSection extends ConsumerStatefulWidget {
  const _LevelsSection({
    required this.margin,
    required this.isDesktop,
    required this.user,
    required this.rights,
  });

  final double margin;
  final bool isDesktop;
  final AuthUser user;
  final StockRights rights;

  @override
  ConsumerState<_LevelsSection> createState() => _LevelsSectionState();
}

class _LevelsSectionState extends ConsumerState<_LevelsSection>
    with FollowsRequestedSearch {
  final _search = SearchField();
  _Filter _filter = _Filter.all;

  @override
  TextEditingController get searchField => _search;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Les actions du stock, chacune vers l'écran qui la fait — seulement
  /// celles que le menu de ce compte propose (mêmes droits).
  List<Widget> _actions(Set<String> menu) => [
    // Nouveau produit ici aussi (2026-11-15) : on le crée là où on range.
    if (CatalogRights(widget.user).canWriteProducts)
      ActionTile(
        icon: LucideIcons.packageOpen,
        title: 'Nouveau produit',
        subtitle: 'Nom, prix d’achat et de vente, stock de départ.',
        tone: StatusTone.info,
        onTap: () => quickAddProduct(context, ref, CatalogRights(widget.user)),
      ),
    if (widget.rights.canAddStock)
      ActionTile(
        icon: LucideIcons.packagePlus,
        title: 'Ajouter du stock',
        subtitle: 'Stock déjà là, sans achat : à votre nom, avec un motif.',
        tone: StatusTone.ok,
        prominent: true,
        onTap: () => _addStock(context),
      ),
    if (widget.rights.canDeclareLoss)
      ActionTile(
        icon: LucideIcons.triangleAlert,
        title: 'Déclarer une perte',
        subtitle: 'Casse, vol, produit abîmé : le stock sera corrigé.',
        tone: StatusTone.error,
        onTap: () => _declareLoss(context, widget.rights),
      ),
    if (menu.contains('Inventaire'))
      ActionTile(
        icon: LucideIcons.clipboardCheck,
        title: 'Compter le stock',
        subtitle: 'Inventaire : comparer le réel au théorique.',
        tone: StatusTone.info,
        onTap: () => goToDestination(ref, 'Inventaire'),
      ),
    if (menu.contains('Transferts'))
      ActionTile(
        icon: LucideIcons.arrowLeftRight,
        title: 'Transférer',
        subtitle: 'Déplacer de la marchandise entre dépôt et magasin.',
        tone: StatusTone.neutral,
        onTap: () => goToDestination(ref, 'Transferts'),
      ),
    if (menu.contains('Réappro'))
      ActionTile(
        icon: LucideIcons.shoppingBasket,
        title: 'À racheter',
        subtitle: 'Produits sous le seuil minimum, prêts à commander.',
        tone: StatusTone.warn,
        onTap: () => goToDestination(ref, 'Réappro'),
      ),
    if (menu.contains('Achats'))
      ActionTile(
        icon: LucideIcons.truck,
        title: 'Réceptionner',
        subtitle: 'Entrer en stock une livraison fournisseur.',
        tone: StatusTone.ok,
        onTap: () => goToDestination(ref, 'Achats'),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    followRequestedSearch();
    final colors = AmpereColors.of(context);
    final stock = ref.watch(stockByProductProvider);
    final products = ref.watch(productsProvider).value ?? const <Product>[];
    final locations = ref.watch(locationsProvider).value ?? const [];
    final ids = _stockLocationIds(locations);
    final sold = ref.watch(soldByProductProvider).value ?? const {};
    final search = ref.watch(productFilterProvider).search;
    final menu = {for (final d in destinationsFor(widget.user)) d.label};

    final searchBar = Row(
      children: [
        Expanded(
          child: TextField(
            controller: _search,
            autocorrect: false,
            style: AmpereType.input.copyWith(color: colors.ink),
            decoration: InputDecoration(
              hintText: 'Chercher un produit : nom, référence, code-barres',
              prefixIcon: const Icon(LucideIcons.search, size: 17),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CameraScanButton(
                    onCode: (code) {
                      _search.text = code;
                      ref.read(productFilterProvider.notifier).setSearch(code);
                    },
                  ),
                  IconButton(
                    tooltip: 'Actualiser le stock',
                    icon: const Icon(LucideIcons.refreshCw, size: 17),
                    onPressed: () => ref.invalidate(stockByProductProvider),
                  ),
                ],
              ),
            ),
            onChanged: ref.read(productFilterProvider.notifier).setSearch,
          ),
        ),
        const SizedBox(width: 8),
        ExportButton(
          targets: [
            ExportTarget('Stock', ref.read(stockApiProvider).exportLevels),
            ExportTarget(
              'Mouvements (30 jours)',
              ref.read(stockApiProvider).exportMovements,
            ),
          ],
        ),
        // Ligne / Carré / Grille (2026-12-30) ; téléphone : sous la recherche.
        if (widget.isDesktop) ...[
          const SizedBox(width: 8),
          const ProductViewToggle(screen: 'stock', fallback: ProductView.list),
        ],
      ],
    );
    final view = productViewOf(ref, 'stock', fallback: ProductView.list);

    return stock.when(
      loading: () => const AmpereSkeletonList(rows: 6),
      error: (error, _) =>
          _errorView(error, () => ref.invalidate(stockByProductProvider)),
      data: (byProduct) {
        StockState stateOf(Product p) => stockStateOf(
          (byProduct[p.id] ?? const ProductStock([])).total,
          p.minThreshold,
        );
        final counts = {for (final f in _Filter.values) f: 0};
        for (final p in products) {
          final f = _filterOf(stateOf(p));
          counts[f] = counts[f]! + 1;
        }
        counts[_Filter.all] = products.length;
        final shown = [
          for (final p in products)
            if (_filter == _Filter.all || _filterOf(stateOf(p)) == _filter) p,
        ];
        // Ce qui manque en premier : rupture, puis faible, puis le reste.
        shown.sort((a, b) => stateOf(b).index.compareTo(stateOf(a).index));

        StatTile tile(
          _Filter f,
          IconData icon,
          String label,
          StatusTone tone,
        ) => StatTile(
          icon: icon,
          label: label,
          value: '${counts[f]}',
          tone: tone,
          selected: _filter == f,
          onTap: () => setState(() => _filter = _filter == f ? _Filter.all : f),
        );

        StockKpi kpi(_Filter f, IconData icon, String label, StatusTone tone) =>
            (
              icon: icon,
              label: label,
              value: counts[f]!,
              tone: tone,
              selected: f != _Filter.all && _filter == f,
              onTap: () =>
                  setState(() => _filter = _filter == f ? _Filter.all : f),
            );

        final catalogEmpty = products.isEmpty && search.isEmpty;
        final actions = _actions(menu);
        return ListView(
          padding: withNavBar(
            context,
            EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 16),
          ),
          children: [
            if (catalogEmpty) ...[
              const GuideSteps(
                title: 'POUR AVOIR DU STOCK ICI',
                current: 0,
                steps: [
                  (
                    'Créer les produits',
                    'Dans Catalogue : nom, unité, prix, seuil minimum.',
                  ),
                  (
                    'Les faire entrer',
                    'Une réception fournisseur (Achats) ou un premier '
                        'inventaire compte ce qui est déjà en rayon.',
                  ),
                  (
                    'Suivre ici',
                    'La quantité de chaque produit, en couleur selon son '
                        'état.',
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (!widget.isDesktop) ...[
              // TÉLÉPHONE (2026-12-02) : les chiffres d'abord, en cartes ;
              // la valeur (admin) ; la recherche ; les gestes en pastilles.
              if (!catalogEmpty) ...[
                StockKpiGrid(
                  kpis: [
                    kpi(
                      _Filter.all,
                      LucideIcons.package,
                      'Produits',
                      StatusTone.info,
                    ),
                    kpi(
                      _Filter.ok,
                      LucideIcons.circleCheck,
                      'En stock',
                      StatusTone.ok,
                    ),
                    kpi(
                      _Filter.low,
                      LucideIcons.triangleAlert,
                      'Faible',
                      StatusTone.warn,
                    ),
                    kpi(
                      _Filter.out,
                      LucideIcons.circleX,
                      'Rupture',
                      StatusTone.error,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const StockValueCard(compact: true),
                searchBar,
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerRight,
                  child: ProductViewToggle(
                    screen: 'stock',
                    fallback: ProductView.list,
                    showLabels: false,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (actions.isNotEmpty) ...[
                StockActionStrip(actions: [...actions.whereType<ActionTile>()]),
                const SizedBox(height: 10),
              ],
            ],
            if (widget.isDesktop && actions.isNotEmpty) ...[
              ActionGrid(children: actions),
              const SizedBox(height: 8),
            ],
            if (!catalogEmpty) ...[
              // Valeur du stock complet (ADMIN seul, 2026-11-30).
              if (widget.isDesktop) const StockValueCard(),
              // Poste : recherche et filtres sur UNE rangée (2026-11-10).
              if (widget.isDesktop)
                Flex(
                  direction: widget.isDesktop ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: widget.isDesktop
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.stretch,
                  children: [
                    Flexible(flex: widget.isDesktop ? 1 : 0, child: searchBar),
                    SizedBox(
                      width: widget.isDesktop ? 12 : 0,
                      height: widget.isDesktop ? 0 : 8,
                    ),
                    StatGrid(
                      children: [
                        tile(
                          _Filter.all,
                          LucideIcons.package,
                          'Produits suivis',
                          StatusTone.info,
                        ),
                        tile(
                          _Filter.out,
                          LucideIcons.circleX,
                          'En rupture',
                          StatusTone.error,
                        ),
                        tile(
                          _Filter.low,
                          LucideIcons.triangleAlert,
                          'Stock faible',
                          StatusTone.warn,
                        ),
                        tile(
                          _Filter.ok,
                          LucideIcons.circleCheck,
                          'En stock',
                          StatusTone.ok,
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              if (_filter != _Filter.all)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${shown.length} produit(s) · ${switch (_filter) {
                            _Filter.out => 'en rupture',
                            _Filter.low => 'sous le seuil minimum',
                            _Filter.ok => 'en stock',
                            _Filter.all => '',
                          }}',
                          style: AmpereType.meta.copyWith(color: colors.ink2),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() => _filter = _Filter.all),
                        icon: const Icon(LucideIcons.x, size: 15),
                        label: const Text('Tout afficher'),
                      ),
                    ],
                  ),
                ),
              if (shown.isEmpty)
                search.isNotEmpty
                    ? ScreenStateView(
                        status: ScreenStatus.noResults,
                        searchTerm: search,
                      )
                    : ScreenStateView(
                        status: ScreenStatus.empty,
                        title: switch (_filter) {
                          _Filter.out => 'Aucune rupture',
                          _Filter.low => 'Aucun produit sous son seuil',
                          _ => 'Aucun produit',
                        },
                        message: 'Rien à traiter de ce côté : tout va bien.',
                      )
              else if (view != ProductView.list)
                // Carré / Grille : la photo de chaque produit (2026-12-30).
                GridView.builder(
                  shrinkWrap: true,
                  primary: false,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: productGridDelegate(view),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final p = shown[i];
                    final level = byProduct[p.id] ?? const ProductStock([]);
                    void open() => openFormPanel<void>(
                      context,
                      _ProductStockPanel(
                        product: p,
                        onDeclareLoss: widget.rights.canDeclareLoss
                            ? () => _declareLoss(context, widget.rights, p)
                            : null,
                        onAddStock: widget.rights.canAddStock
                            ? () => _addStock(context, p)
                            : null,
                      ),
                    );
                    return view == ProductView.grid
                        ? _StockPhotoCard(
                            product: p,
                            stock: level,
                            onTap: open,
                          )
                        : _StockTile(product: p, stock: level, onTap: open);
                  },
                )
              else if (widget.isDesktop)
                // Poste : un TABLEAU dense, en-têtes une seule fois.
                _LevelTable(
                  rows: [
                    for (final p in shown)
                      _LevelRow(
                        product: p,
                        stock: byProduct[p.id] ?? const ProductStock([]),
                        sold: sold[p.id],
                        locationIds: ids,
                        isDesktop: true,
                        onTap: () => openFormPanel<void>(
                          context,
                          _ProductStockPanel(
                            product: p,
                            onDeclareLoss: widget.rights.canDeclareLoss
                                ? () => _declareLoss(context, widget.rights, p)
                                : null,
                            onAddStock: widget.rights.canAddStock
                                ? () => _addStock(context, p)
                                : null,
                          ),
                        ),
                      ),
                  ],
                )
              else
                for (final p in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: StockProductCard(
                      product: p,
                      stock: byProduct[p.id] ?? const ProductStock([]),
                      sold: sold[p.id],
                      onTap: () => openFormPanel<void>(
                        context,
                        _ProductStockPanel(
                          product: p,
                          onDeclareLoss: widget.rights.canDeclareLoss
                              ? () => _declareLoss(context, widget.rights, p)
                              : null,
                          onAddStock: widget.rights.canAddStock
                              ? () => _addStock(context, p)
                              : null,
                        ),
                      ),
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.product,
    required this.stock,
    required this.locationIds,
    required this.isDesktop,
    required this.onTap,
    this.sold,
  });

  final Product product;
  final ProductStock stock;

  /// Vendu depuis sa création ; `null` = aucune vente (ou hors ligne).
  final Quantity? sold;
  final Map<String, String> locationIds;
  final bool isDesktop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final unit = product.unit.short;
    final alert = switch (stockStateOf(stock.total, product.minThreshold)) {
      StockState.out => colors.error,
      StockState.low => colors.warn,
      StockState.inStock => null,
    };

    String at(String type) =>
        formatQuantity(stock.ofType(type, {locationIds[type]}));

    final figures = [
      if (depotEnabled) ...[
        ('Magasin', at('MAGASIN')),
        ('Dépôt', at('DEPOT')),
        ('Transit', at('TRANSIT')),
        ('Total', formatQuantity(stock.total)),
      ] else
        ('Quantité', formatQuantity(stock.total)),
      ('Disponible', formatQuantity(stock.available)),
      ('Vendu', formatQuantity(sold ?? Quantity.zero)),
    ];

    if (isDesktop) {
      return InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.only(left: 12, right: 14),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: alert ?? Colors.transparent, width: 3),
              bottom: BorderSide(color: colors.lineSoft),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    // Photo visible sans cliquer (2026-12-30).
                    ProductThumbnail(product: product, size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: product.name,
                          style: AmpereType.bodyStrong.copyWith(
                            color: colors.ink,
                          ),
                          children: [
                            TextSpan(
                              text: '   ${product.sku}',
                              style: AmpereType.meta.copyWith(
                                color: colors.ink3,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 150,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StockStatusBadge(product: product, stock: stock),
                ),
              ),
              for (final (label, value) in figures)
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Acheté « en total » (2026-11-19) : à répartir — un
                      // repère discret, pas une alerte.
                      if (product.splitPending &&
                          (label == 'Magasin' || label == 'Dépôt')) ...[
                        const _SplitMark(),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          '$value $unit',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.bodyStrong.copyWith(
                            color: label == 'Disponible'
                                ? colors.ink
                                : colors.ink2,
                            fontFeatures: AmpereType.tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return AmpereTappable(
      onTap: onTap,
      borderRadius: AmpereGeometry.cardRadiusMobile,
      color: colors.surface,
      child: Container(
        constraints: const BoxConstraints(minHeight: AmpereGeometry.listRowMin),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          border: Border.all(
            color: alert?.withValues(alpha: 0.55) ?? colors.line,
            width: alert == null ? AmpereGeometry.borderWidth : 1.4,
          ),
          borderRadius: BorderRadius.circular(AmpereGeometry.cardRadiusMobile),
        ),
        child: Flex(
          direction: isDesktop ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: isDesktop
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.stretch,
          children: [
            Flexible(
              flex: isDesktop ? 3 : 0,
              fit: FlexFit.tight,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AmpereType.rowTitle.copyWith(
                            color: colors.ink,
                          ),
                        ),
                        Text(
                          product.sku,
                          style: AmpereType.mono.copyWith(color: colors.ink3),
                        ),
                      ],
                    ),
                  ),
                  StockStatusBadge(product: product, stock: stock),
                ],
              ),
            ),
            SizedBox(width: isDesktop ? 16 : 0, height: isDesktop ? 0 : 8),
            Flexible(
              flex: isDesktop ? 4 : 0,
              fit: FlexFit.tight,
              child: Row(
                children: [
                  for (final (label, value) in figures)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            // Téléphone : « DISPO. » tient sur une ligne.
                            (!isDesktop && label == 'Disponible'
                                    ? 'Dispo.'
                                    : label)
                                .toUpperCase(),
                            maxLines: 1,
                            style: AmpereType.label.copyWith(
                              color: colors.ink3,
                            ),
                          ),
                          Text(
                            '$value $unit',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AmpereType.bodyStrong.copyWith(
                              color: label == 'Disponible'
                                  ? colors.ink
                                  : colors.ink2,
                              fontFeatures: AmpereType.tabular,
                            ),
                          ),
                          if (product.splitPending &&
                              (label == 'Magasin' || label == 'Dépôt'))
                            const _SplitMark(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Couleur de la quantité selon l'état (rupture, faible, en stock).
Color _stockTone(AmpereColors colors, Product p, ProductStock stock) =>
    switch (stockStateOf(stock.total, p.minThreshold)) {
      StockState.out => colors.error,
      StockState.low => colors.warn,
      StockState.inStock => colors.ok,
    };

/// Vue « carré » du stock : tuile compacte, photo à gauche.
class _StockTile extends StatelessWidget {
  const _StockTile({
    required this.product,
    required this.stock,
    required this.onTap,
  });

  final Product product;
  final ProductStock stock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final tone = _stockTone(colors, product, stock);
    final out = stockStateOf(stock.total, product.minThreshold);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: out == StockState.inStock
              ? colors.line
              : tone.withValues(alpha: 0.55),
          width: out == StockState.inStock ? 1 : 1.4,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Row(
            children: [
              ProductThumbnail(product: product, size: 56),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                          fontSize: 13,
                          height: 1.2,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            out == StockState.out
                                ? 'Rupture'
                                : '${formatQuantity(stock.total)} '
                                      '${product.unit.short}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AmpereType.bodyStrong.copyWith(
                              fontSize: 13,
                              color: out == StockState.inStock
                                  ? colors.ink
                                  : tone,
                              fontFeatures: AmpereType.tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vue « grille » du stock : grande photo, état et quantité dessous.
class _StockPhotoCard extends StatelessWidget {
  const _StockPhotoCard({
    required this.product,
    required this.stock,
    required this.onTap,
  });

  final Product product;
  final ProductStock stock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final tone = _stockTone(colors, product, stock);
    final state = stockStateOf(stock.total, product.minThreshold);
    return ProductPhotoCard(
      product: product,
      onTap: onTap,
      subtitle: product.sku,
      borderColor: state == StockState.inStock
          ? null
          : tone.withValues(alpha: 0.6),
      footer: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              switch (state) {
                StockState.out => 'Rupture',
                StockState.low => 'Stock faible',
                StockState.inStock => 'En stock',
              },
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AmpereType.meta.copyWith(color: tone),
            ),
          ),
          Text(
            '${formatQuantity(stock.total)} ${product.unit.short}',
            style: AmpereType.bodyStrong.copyWith(
              fontSize: 13,
              color: state == StockState.inStock ? colors.ink : tone,
              fontFeatures: AmpereType.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tableau des niveaux (poste) : en-têtes une fois, lignes fines.
class _LevelTable extends StatelessWidget {
  const _LevelTable({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    Widget head(String text, {TextAlign align = TextAlign.end}) => Text(
      text.toUpperCase(),
      textAlign: align,
      style: AmpereType.label.copyWith(color: colors.ink3),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 34,
            padding: const EdgeInsets.only(left: 15, right: 14),
            color: colors.surface2,
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: head('Produit', align: TextAlign.start),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 150,
                  child: head('État', align: TextAlign.start),
                ),
                for (final label in [
                  if (depotEnabled) ...[
                    'Magasin',
                    'Dépôt',
                    'Transit',
                    'Total',
                  ] else
                    'Quantité',
                  'Disponible',
                  'Vendu',
                ])
                  Expanded(child: head(label)),
              ],
            ),
          ),
          ...rows,
        ],
      ),
    );
  }
}

/// Fiche de stock d'un produit : niveaux par emplacement + journal récent.
class _ProductStockPanel extends ConsumerWidget {
  const _ProductStockPanel({
    required this.product,
    this.onDeclareLoss,
    this.onAddStock,
  });

  final Product product;

  /// `null` : ce compte n'ajoute pas de stock à la main.
  final VoidCallback? onAddStock;

  /// `null` : ce compte ne déclare pas de perte.
  final VoidCallback? onDeclareLoss;

  static const _movementLabels = {
    'RECEPTION': 'Réception',
    'VENTE': 'Vente',
    'RETOUR_CLIENT': 'Retour client',
    'RETOUR_FOURNISSEUR': 'Retour fournisseur',
    'TRANSFERT_SORTIE': 'Transfert (sortie)',
    'TRANSFERT_ENTREE': 'Transfert (entrée)',
    'AJUSTEMENT_INVENTAIRE': 'Ajustement d’inventaire',
    'PERTE_CASSE': 'Perte / casse',
    'ENTREE_MANUELLE': 'Entrée manuelle',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AmpereColors.of(context);
    final stock = ref.watch(stockByProductProvider).value?[product.id];
    final movements = ref.watch(productMovementsProvider(product.id));
    final locationNames = {
      for (final l in ref.watch(locationsProvider).value ?? const [])
        l.id: l.name,
    };
    final unit = product.unit.short;

    return FormPanelFrame(
      formKey: GlobalKey<FormState>(),
      title: product.name,
      children: [
        Row(
          children: [
            if (stock != null) StockStatusBadge(product: product, stock: stock),
            const Spacer(),
            Text(
              product.minThreshold > Quantity.zero
                  ? 'Seuil minimum : ${formatQuantity(product.minThreshold)} $unit'
                  : 'Pas de seuil minimum',
              style: AmpereType.meta.copyWith(color: colors.ink3),
            ),
          ],
        ),
        if (depotEnabled && product.splitPending) ...[
          const SizedBox(height: 12),
          Text(
            'Acheté en total : à répartir entre le magasin et le dépôt (un '
            'transfert le fait ; sinon, marquez-le réparti).',
            style: AmpereType.meta.copyWith(color: colors.info),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(catalogActionsProvider).splitDone(product.id);
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(LucideIcons.check, size: 16),
            label: const Text('C’est réparti'),
          ),
        ],
        if (onAddStock != null) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: colors.ok,
              foregroundColor: colors.bg,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              onAddStock!();
            },
            icon: const Icon(LucideIcons.packagePlus, size: 16),
            label: const Text('Ajouter du stock'),
          ),
        ],
        if (onDeclareLoss != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              side: BorderSide(color: colors.error.withValues(alpha: 0.6)),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              onDeclareLoss!();
            },
            icon: const Icon(LucideIcons.triangleAlert, size: 16),
            label: const Text('Déclarer une perte sur ce produit'),
          ),
        ],
        const SizedBox(height: 16),
        // Quantité unique (2026-11-23) : une seule valeur, sans les lieux.
        if (!depotEnabled) ...[
          const AmpereFieldLabel('Quantité'),
          Text(
            '${formatQuantity(stock?.total ?? Quantity.zero)} $unit'
            '${(stock?.total ?? Quantity.zero) != (stock?.available ?? Quantity.zero) ? ' · ${formatQuantity(stock!.available)} disponible' : ''}',
            style: AmpereType.bodyStrong.copyWith(
              color: colors.ink,
              fontFeatures: AmpereType.tabular,
            ),
          ),
          // Valeur de CE produit en stock (ADMIN seul, 2026-11-30).
          if (ref.watch(isAdminProvider) &&
              (stock?.total ?? Quantity.zero) > Quantity.zero) ...[
            const SizedBox(height: 12),
            const AmpereFieldLabel('Valeur en stock'),
            ProductStockValue(product: product, quantity: stock!.total),
          ],
        ] else ...[
          const AmpereFieldLabel('Par emplacement'),
          if (stock == null || stock.levels.isEmpty)
            Text(
              'Aucun stock enregistré pour ce produit.',
              style: AmpereType.body.copyWith(color: colors.ink3),
            )
          else
            for (final level in stock.levels)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        locationNames[level.locationId] ?? 'Emplacement',
                        style: AmpereType.body.copyWith(color: colors.ink),
                      ),
                    ),
                    Text(
                      '${formatQuantity(level.quantity)} $unit'
                      '${level.reservedQuantity > Quantity.zero ? ' · ${formatQuantity(level.reservedQuantity)} réservé' : ''}',
                      style: AmpereType.bodyStrong.copyWith(
                        color: colors.ink,
                        fontFeatures: AmpereType.tabular,
                      ),
                    ),
                  ],
                ),
              ),
        ],
        const SizedBox(height: 20),
        const AmpereFieldLabel('Derniers mouvements'),
        movements.when(
          loading: () =>
              const SizedBox(height: 120, child: AmpereSkeletonList(rows: 3)),
          error: (error, _) => AmpereInlineAlert(
            message: error is ApiException
                ? error.userMessage
                : 'Journal indisponible',
          ),
          data: (entries) => entries.isEmpty
              ? Text(
                  'Aucun mouvement.',
                  style: AmpereType.body.copyWith(color: colors.ink3),
                )
              : Column(
                  children: [
                    for (final m in entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _movementLabels[m.type] ?? m.type,
                                    style: AmpereType.body.copyWith(
                                      color: colors.ink,
                                    ),
                                  ),
                                  if (m.comment != null)
                                    Text(
                                      m.comment!,
                                      style: AmpereType.meta.copyWith(
                                        color: colors.ink2,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  Text(
                                    '${formatDateTime(m.createdAt)} · '
                                    '${locationNames[m.locationId] ?? ''}'
                                    '${m.userName == null ? '' : ' · par ${m.userName}'}',
                                    style: AmpereType.meta.copyWith(
                                      color: colors.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${m.quantity > Quantity.zero ? '+' : ''}'
                              '${formatQuantity(m.quantity)} $unit',
                              style: AmpereType.bodyStrong.copyWith(
                                // Entrée verte, sortie rouge.
                                color: m.quantity < Quantity.zero
                                    ? colors.error
                                    : colors.ok,
                                fontFeatures: AmpereType.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _LossesSection extends ConsumerStatefulWidget {
  const _LossesSection({required this.margin, required this.rights});

  final double margin;
  final StockRights rights;

  @override
  ConsumerState<_LossesSection> createState() => _LossesSectionState();
}

class _LossesSectionState extends ConsumerState<_LossesSection> {
  // Pertes appliquées aussitôt depuis le 2026-11-07 : plus de filtre « en
  // attente », toutes les pertes (les anciennes en attente gardent leurs boutons).
  final StockLossStatus? _status = null;
  final _busy = <String>{};

  Future<void> _decide(StockLoss loss, {required bool validate}) async {
    if (!validate) {
      final confirmed = await showAmpereConfirmDialog(
        context,
        title: 'Refuser la déclaration ?',
        body: 'Le stock ne sera pas modifié. Le déclarant verra le refus.',
        confirmLabel: 'Refuser',
      );
      if (!confirmed) return;
    }
    setState(() => _busy.add(loss.id));
    try {
      final actions = ref.read(stockActionsProvider);
      validate
          ? await actions.validate(loss.id)
          : await actions.reject(loss.id);
      if (mounted) {
        _snack(
          context,
          validate
              ? 'Perte validée, stock mis à jour.'
              : 'Déclaration refusée.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) _snack(context, error.userMessage);
    } finally {
      if (mounted) setState(() => _busy.remove(loss.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final losses = ref.watch(stockLossesProvider(_status));
    final products = {
      for (final p
          in ref.watch(activeProductsProvider).value ?? const <Product>[])
        p.id: p,
    };
    final locationNames = {
      for (final l in ref.watch(locationsProvider).value ?? const [])
        l.id: l.name,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(widget.margin, 14, widget.margin, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => _declareLoss(context, widget.rights),
                icon: const Icon(LucideIcons.plus, size: 17),
                label: const Text('Déclarer une perte'),
              ),
            ],
          ),
        ),
        Expanded(
          child: losses.when(
            loading: () => const AmpereSkeletonList(rows: 5),
            error: (error, _) =>
                _errorView(error, () => ref.invalidate(stockLossesProvider)),
            data: (items) {
              if (items.isEmpty) {
                return ListView(
                  padding: withNavBar(
                    context,
                    EdgeInsets.fromLTRB(widget.margin, 0, widget.margin, 24),
                  ),
                  children: [
                    AmpereInlineAlert(
                      tone: StatusTone.ok,
                      message: 'Aucune perte déclarée pour l’instant.',
                    ),
                    const SizedBox(height: 12),
                    GuideSteps(
                      title: 'UNE CASSE, UN VOL, UN PRODUIT ABÎMÉ ?',
                      steps: [
                        (
                          'Déclarer',
                          '« Déclarer une perte » : produit, quantité, lieu '
                              'et ce qui s’est passé.',
                        ),
                        (
                          'Le stock baisse',
                          'La perte est appliquée aussitôt, sans validation.',
                        ),
                        (
                          'Tracé',
                          'La perte reste dans le journal du produit '
                              '(Niveaux → fiche du produit).',
                        ),
                      ],
                    ),
                  ],
                );
              }
              return ListView.separated(
                padding: withNavBar(
                  context,
                  EdgeInsets.fromLTRB(widget.margin, 0, widget.margin, 24),
                ),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final loss = items[i];
                  final product = products[loss.productId];
                  final pending = loss.status == StockLossStatus.pending;
                  final busy = _busy.contains(loss.id);
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.line),
                      borderRadius: BorderRadius.circular(
                        AmpereGeometry.cardRadiusMobile,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                product?.name ?? 'Produit',
                                style: AmpereType.rowTitle.copyWith(
                                  color: colors.ink,
                                ),
                              ),
                            ),
                            AmpereBadge(
                              label: loss.status.label,
                              tone: switch (loss.status) {
                                StockLossStatus.pending => StatusTone.warn,
                                StockLossStatus.validated => StatusTone.ok,
                                StockLossStatus.rejected => StatusTone.neutral,
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '−${formatQuantity(loss.quantity)} ${product?.unit.short ?? ''}'
                          ' · ${locationNames[loss.locationId] ?? ''}'
                          ' · ${formatDateTime(loss.createdAt)}',
                          style: AmpereType.meta.copyWith(color: colors.ink2),
                        ),
                        if (loss.comment != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            loss.comment!,
                            style: AmpereType.body.copyWith(color: colors.ink),
                          ),
                        ],
                        if (loss.decisionNote != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Motif : ${loss.decisionNote}',
                            style: AmpereType.meta.copyWith(color: colors.ink3),
                          ),
                        ],
                        if (pending && widget.rights.canValidateLoss) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              // Un seul bouton plein par écran (§6) : « Valider »
                              // reste en contour, la déclaration est l'action principale.
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.ok,
                                  side: BorderSide(
                                    color: colors.ok.withValues(alpha: 0.6),
                                  ),
                                ),
                                onPressed: busy
                                    ? null
                                    : () => _decide(loss, validate: true),
                                icon: const Icon(LucideIcons.check, size: 16),
                                label: const Text('Valider'),
                              ),
                              AmpereDangerButton(
                                onPressed: busy
                                    ? null
                                    : () => _decide(loss, validate: false),
                                label: 'Refuser',
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Repère « à répartir » (2026-11-19) : discret, bleu information.
class _SplitMark extends StatelessWidget {
  const _SplitMark();

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    return Tooltip(
      message: 'Acheté en total : à répartir entre magasin et dépôt',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: colors.infoBg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          'à répartir',
          style: AmpereType.meta.copyWith(color: colors.info, fontSize: 10),
        ),
      ),
    );
  }
}
