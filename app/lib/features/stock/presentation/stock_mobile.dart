import 'package:flutter/material.dart';

import '../../../core/quantity.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/ampere_controls.dart';
import '../../../ui/widgets/page_kit.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/product_photo.dart';
import '../application/stock_controller.dart';
import 'stock_status.dart';

/// Page Stock sur TÉLÉPHONE (demande MEDMEDBEN du 2026-12-02) : les chiffres
/// en tête, les gestes en petites pastilles, puis les produits comme au
/// catalogue (photo, nom, état, quantité en grand).

/// Un indicateur : icône, nombre, libellé. Touché : filtre la liste (touché
/// encore : tout réafficher) — mais il RESSEMBLE à un chiffre, pas à un bouton.
typedef StockKpi = ({
  IconData icon,
  String label,
  int value,
  StatusTone tone,
  bool selected,
  VoidCallback onTap,
});

/// Les indicateurs du stock : QUATRE petites cartes sur une ligne.
class StockKpiGrid extends StatelessWidget {
  const StockKpiGrid({super.key, required this.kpis});

  final List<StockKpi> kpis;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    Widget card(StockKpi k) {
      final tone = k.tone.foreground(colors);
      return Expanded(
        child: Material(
          color: k.selected ? tone.withValues(alpha: 0.14) : colors.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: k.onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: k.selected ? tone : colors.line,
                  width: k.selected ? 1.4 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(k.icon, size: 14, color: tone),
                      const SizedBox(width: 5),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${k.value}',
                            style: AmpereType.h4.copyWith(
                              color: colors.ink,
                              fontFeatures: AmpereType.tabular,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    k.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AmpereType.meta.copyWith(color: colors.ink3),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        for (final (i, k) in kpis.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          card(k),
        ],
      ],
    );
  }
}

/// Les gestes du stock en pastilles qui défilent (une ligne, pas une page).
class StockActionStrip extends StatelessWidget {
  const StockActionStrip({super.key, required this.actions});

  final List<ActionTile> actions;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final a = actions[i];
          final tone = a.tone.foreground(colors);
          return ActionChip(
            avatar: Icon(a.icon, size: 16, color: tone),
            label: Text(a.title),
            labelStyle: AmpereType.bodyStrong.copyWith(color: colors.ink),
            backgroundColor: a.prominent
                ? tone.withValues(alpha: 0.14)
                : colors.surface,
            side: BorderSide(color: a.prominent ? tone : colors.line),
            onPressed: a.onTap,
          );
        },
      ),
    );
  }
}

/// Un produit, comme au catalogue : photo, nom, référence, état ; la
/// quantité en grand à droite, le disponible et le vendu en petit.
class StockProductCard extends StatelessWidget {
  const StockProductCard({
    super.key,
    required this.product,
    required this.stock,
    required this.onTap,
    this.sold,
  });

  final Product product;
  final ProductStock stock;
  final Quantity? sold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final unit = product.unit.short;
    final state = stockStateOf(stock.total, product.minThreshold);
    final qtyColor = switch (state) {
      StockState.out => colors.error,
      StockState.low => colors.warn,
      StockState.inStock => colors.ink,
    };
    return AmpereTappable(
      onTap: onTap,
      borderRadius: AmpereGeometry.cardRadiusMobile,
      color: colors.surface,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(AmpereGeometry.cardRadiusMobile),
        ),
        child: Row(
          children: [
            ProductThumbnail(product: product, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AmpereType.rowTitle.copyWith(color: colors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.sku,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AmpereType.meta.copyWith(color: colors.ink3),
                  ),
                  const SizedBox(height: 6),
                  StockStatusBadge(product: product, stock: stock),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatQuantity(stock.total),
                  style: AmpereType.numeric.copyWith(
                    color: qtyColor,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
                Text(unit, style: AmpereType.meta.copyWith(color: colors.ink3)),
                const SizedBox(height: 4),
                Text(
                  'vendu ${formatQuantity(sold ?? Quantity.zero)}',
                  style: AmpereType.meta.copyWith(
                    color: colors.ink3,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
