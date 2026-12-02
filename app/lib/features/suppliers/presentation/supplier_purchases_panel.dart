import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/money.dart';
import '../../../core/quantity.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/ampere_controls.dart';
import '../../catalog/data/catalog_models.dart';
import '../../purchases/application/purchase_history.dart';
import '../../receptions/data/receptions_models.dart';
import '../data/suppliers_models.dart';

/// HISTORIQUE DES ACHATS d'un fournisseur (demande MEDMEDBEN du 2026-12-02) :
/// une carte par JOUR, et dans chacune les produits achetés — quantité,
/// prix unitaire, montant —, avec le total du jour.
Future<void> showSupplierPurchases(
  BuildContext context, {
  required Supplier supplier,
}) => showAmpereSidePanel<void>(
  context: context,
  width: 520,
  builder: (_) => _SupplierPurchases(supplier: supplier),
);

class _SupplierPurchases extends ConsumerWidget {
  const _SupplierPurchases({required this.supplier});

  final Supplier supplier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AmpereColors.of(context);
    final data = ref.watch(purchaseHistoryProvider(supplier.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 8, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.accentBg, colors.surface],
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: colors.accent,
                child: Icon(
                  LucideIcons.shoppingBag,
                  size: 20,
                  color: colors.onAccent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Historique des achats',
                      style: AmpereType.h3.copyWith(color: colors.ink),
                    ),
                    Text(
                      supplier.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.meta.copyWith(color: colors.ink3),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 19),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (data) {
            AsyncData(value: (:final days, products: _)) when days.isEmpty =>
              _Empty(colors: colors),
            AsyncData(value: (:final days, :final products)) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                _Summary(days: days),
                const SizedBox(height: 14),
                for (final day in days)
                  PurchaseDayCard(day: day, products: products),
              ],
            ),
            AsyncError() => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Historique indisponible (hors ligne ?). Réessayez une fois '
                  'connecté.',
                  textAlign: TextAlign.center,
                  style: AmpereType.body.copyWith(color: colors.ink3),
                ),
              ),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.colors});

  final AmpereColors colors;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.packageOpen, size: 40, color: colors.ink3),
        const SizedBox(height: 10),
        Text(
          'Rien encore acheté à ce fournisseur.',
          style: AmpereType.body.copyWith(color: colors.ink3),
        ),
      ],
    ),
  );
}

/// En tête : combien d'achats, pour combien, depuis quand.
class _Summary extends StatelessWidget {
  const _Summary({required this.days});

  final List<PurchaseDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final total = days.fold(0, (sum, d) => sum + d.total);
    Widget figure(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AmpereType.meta.copyWith(color: colors.ink3)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AmpereType.numeric.copyWith(color: colors.ink),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          figure('Total acheté', formatDA(total)),
          figure('Jours d’achat', '${days.length}'),
          figure('Dernier achat', formatDate(days.first.day)),
        ],
      ),
    );
  }
}

/// Un jour : la date, le total, puis chaque produit acheté. `suppliers` :
/// nom de chaque fournisseur (écran Achats, tous fournisseurs) — absent dans
/// la fiche d'UN fournisseur.
class PurchaseDayCard extends StatelessWidget {
  const PurchaseDayCard({
    super.key,
    required this.day,
    required this.products,
    this.suppliers,
  });

  final PurchaseDay day;
  final Map<String, Product> products;
  final Map<String, String>? suppliers;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final lines = day.lines.toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Bandeau du jour.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            color: colors.surface2,
            child: Row(
              children: [
                Icon(LucideIcons.calendarDays, size: 16, color: colors.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        longDay(day.day),
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                        ),
                      ),
                      Text(
                        [
                          if (suppliers case final names?)
                            {
                              for (final r in day.receptions)
                                names[r.supplierId] ?? 'Fournisseur',
                            }.join(', '),
                          '${lines.length} produit(s)',
                          day.receptions.map((r) => r.number).join(', '),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.meta.copyWith(color: colors.ink3),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatDA(day.total),
                  style: AmpereType.bodyStrong.copyWith(
                    color: colors.accent,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
              ],
            ),
          ),
          for (final (i, line) in lines.indexed) ...[
            if (i > 0) Divider(height: 1, color: colors.lineSoft),
            _LineRow(line: line, product: products[line.productId]),
          ],
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.product});

  final ReceptionLine line;
  final Product? product;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final unit = product?.unit.short ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product?.name ?? 'Produit retiré du catalogue',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AmpereType.body.copyWith(color: colors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatQuantity(line.receivedQuantity)} $unit × '
                  '${formatDA(line.unitPriceHt)}',
                  style: AmpereType.meta.copyWith(
                    color: colors.ink3,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatDA(line.lineTotalTtc),
            style: AmpereType.bodyStrong.copyWith(
              color: colors.ink,
              fontFeatures: AmpereType.tabular,
            ),
          ),
        ],
      ),
    );
  }
}
