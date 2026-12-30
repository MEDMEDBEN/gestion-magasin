import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/providers.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../data/catalog_models.dart';
import 'product_photo.dart';

/// Trois façons de voir les produits (demande MEDMEDBEN du 2026-12-30),
/// partagées par la caisse et le stock : ligne (liste avec photo), carré
/// (tuiles compactes avec photo), grille (cartes à grande photo).
enum ProductView {
  list('Ligne', LucideIcons.list),
  square('Carré', LucideIcons.square),
  grid('Grille', LucideIcons.layoutGrid);

  const ProductView(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Vue choisie par écran (`vente`, `stock`), gardée sur ce poste.
class ProductViewController extends Notifier<Map<String, ProductView>> {
  final _chosen = <String>{};

  static String _key(String screen) => 'product_view.$screen';

  @override
  Map<String, ProductView> build() {
    _chosen.clear();
    for (final screen in const ['vente', 'stock']) {
      _restore(screen);
    }
    return const {};
  }

  Future<void> _restore(String screen) async {
    final stored = await ref.read(localSettingsStoreProvider).read(_key(screen));
    final view = ProductView.values.where((v) => v.name == stored).firstOrNull;
    if (view == null || _chosen.contains(screen)) return;
    state = {...state, screen: view};
  }

  Future<void> set(String screen, ProductView view) async {
    _chosen.add(screen);
    state = {...state, screen: view};
    await ref.read(localSettingsStoreProvider).write(_key(screen), view.name);
  }
}

final productViewProvider =
    NotifierProvider<ProductViewController, Map<String, ProductView>>(
      ProductViewController.new,
    );

/// Vue de l'écran ; [fallback] tant que rien n'est choisi.
ProductView productViewOf(
  WidgetRef ref,
  String screen, {
  ProductView fallback = ProductView.square,
}) => ref.watch(productViewProvider)[screen] ?? fallback;

/// Sélecteur Ligne / Carré / Grille.
class ProductViewToggle extends ConsumerWidget {
  const ProductViewToggle({
    super.key,
    required this.screen,
    this.fallback = ProductView.square,
    this.showLabels = true,
  });

  final String screen;
  final ProductView fallback;
  final bool showLabels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = productViewOf(ref, screen, fallback: fallback);
    return SegmentedButton<ProductView>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: [
        for (final v in ProductView.values)
          ButtonSegment(
            value: v,
            tooltip: v.label,
            icon: Icon(v.icon, size: 16),
            label: showLabels ? Text(v.label) : null,
          ),
      ],
      selected: {current},
      onSelectionChanged: (s) =>
          ref.read(productViewProvider.notifier).set(screen, s.first),
    );
  }
}

/// Mise en grille de chaque vue (la ligne est une liste, pas une grille).
SliverGridDelegate productGridDelegate(ProductView view) => switch (view) {
  // Carré : tuiles basses, photo à gauche du nom.
  ProductView.square || ProductView.list =>
    const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 200,
      mainAxisExtent: 76,
      crossAxisSpacing: 6,
      mainAxisSpacing: 6,
    ),
  // Grille : grande photo en haut, nom et chiffres dessous.
  ProductView.grid => const SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 190,
    mainAxisExtent: 236,
    crossAxisSpacing: 8,
    mainAxisSpacing: 8,
  ),
};

/// Carte « grille » : grande photo, nom, puis une ligne de chiffres.
/// [badge] en haut à droite de la photo (quantité au panier…), [actions]
/// en haut à gauche (bouton infos…).
class ProductPhotoCard extends StatelessWidget {
  const ProductPhotoCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.footer,
    this.subtitle,
    this.badge,
    this.action,
    this.highlighted = false,
    this.borderColor,
  });

  final Product product;
  final VoidCallback onTap;
  final Widget footer;
  final String? subtitle;
  final Widget? badge;
  final Widget? action;
  final bool highlighted;

  /// Bordure d'alerte (rupture, stock faible) ; sinon la ligne normale.
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlighted ? colors.accent : borderColor ?? colors.line,
          width: highlighted || borderColor != null ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductThumbnail.fill(product: product),
                    if (badge != null)
                      Positioned(top: 6, right: 6, child: badge!),
                    if (action != null)
                      Positioned(top: 2, left: 2, child: action!),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 33,
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                          fontSize: 13,
                          height: 1.25,
                        ),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.meta.copyWith(color: colors.ink3),
                      ),
                    const SizedBox(height: 4),
                    footer,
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
