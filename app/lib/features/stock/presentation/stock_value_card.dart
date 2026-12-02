import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/money.dart';
import '../../../core/quantity.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../application/stock_value.dart';

/// Valeur du stock complet, page Stock — ADMIN seul (2026-11-30) : ce que
/// le stock a coûté, ce qu'il rapportera, et l'écart. Rien pour un autre
/// rôle ; rien non plus hors ligne (pas de chiffre périmé affiché).
class StockValueCard extends ConsumerWidget {
  const StockValueCard({super.key, this.compact = false});

  /// Téléphone (2026-12-02) : trois petites tuiles sur une ligne.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isAdminProvider)) return const SizedBox.shrink();
    final value = ref.watch(stockValueProvider).value;
    if (value == null) return const SizedBox.shrink();
    final colors = AmpereColors.of(context);

    Widget figure(String label, int amount, Color tone, IconData icon) =>
        Container(
          constraints: const BoxConstraints(minWidth: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tone.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: tone.withValues(alpha: 0.16),
                child: Icon(icon, size: 17, color: tone),
              ),
              const SizedBox(width: 12),
              // Souple : sur téléphone, le libellé passe à la ligne et le
              // montant rétrécit au lieu de déborder.
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 2,
                      style: AmpereType.meta.copyWith(color: colors.ink3),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatDA(amount),
                        style: AmpereType.numeric.copyWith(color: colors.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    if (compact) {
      Widget mini(String label, int amount, Color tone) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tone.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AmpereType.meta.copyWith(color: colors.ink3)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatDA(amount),
                  style: AmpereType.bodyStrong.copyWith(
                    color: colors.ink,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'VALEUR DU STOCK',
              style: AmpereType.label.copyWith(color: colors.ink3),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                mini('Achat', value.atCost, colors.info),
                const SizedBox(width: 6),
                mini('Vente', value.atSale, colors.accent),
                const SizedBox(width: 6),
                mini(
                  'Marge',
                  value.margin,
                  value.margin >= 0 ? colors.ok : colors.error,
                ),
              ],
            ),
          ],
        ),
      );
    }

    final missing = [
      if (value.withoutCost > 0) '${value.withoutCost} sans prix d’achat',
      if (value.withoutPrice > 0) '${value.withoutPrice} sans prix de vente',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              figure(
                'Valeur du stock · prix d’achat',
                value.atCost,
                colors.info,
                LucideIcons.wallet,
              ),
              figure(
                'Valeur du stock · prix de vente',
                value.atSale,
                colors.accent,
                LucideIcons.coins,
              ),
              figure(
                'Marge potentielle',
                value.margin,
                value.margin >= 0 ? colors.ok : colors.error,
                LucideIcons.trendingUp,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${value.references} produit(s) en stock · quantité × prix'
            '${missing.isEmpty ? '' : ' · hors total : ${missing.join(', ')}'}',
            style: AmpereType.meta.copyWith(color: colors.ink3),
          ),
        ],
      ),
    );
  }
}

/// Valeur d'UN produit en stock (fiche Stock, admin) : quantité × prix de
/// vente (tarif par défaut) et × dernier prix d'achat.
class ProductStockValue extends ConsumerWidget {
  const ProductStockValue({
    super.key,
    required this.product,
    required this.quantity,
  });

  final Product product;
  final Quantity quantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AmpereColors.of(context);
    final tiers = ref.watch(priceTiersProvider).value ?? const <PriceTier>[];
    final price = product.salePriceHt(
      tiers.where((t) => t.isDefault).firstOrNull?.id,
    );
    final cost = product.lastPurchasePriceHt;
    final unit = product.unit.short;
    String line(String what, int? unitPrice) => unitPrice == null
        ? '$what : prix inconnu'
        : '$what : ${formatDA(lineValue(quantity, unitPrice))}'
              '  (${formatQuantity(quantity)} $unit × ${formatDA(unitPrice)})';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          line('Au prix de vente', price),
          style: AmpereType.bodyStrong.copyWith(
            color: colors.ink,
            fontFeatures: AmpereType.tabular,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          line('Au prix d’achat', cost),
          style: AmpereType.body.copyWith(
            color: colors.ink2,
            fontFeatures: AmpereType.tabular,
          ),
        ),
      ],
    );
  }
}
