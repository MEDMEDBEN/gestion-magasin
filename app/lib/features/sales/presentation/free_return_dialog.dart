import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/quantity.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../application/sales_controller.dart';
import '../data/sales_models.dart';
import '../../../core/search.dart';
import 'buyer_picker.dart';

/// RETOUR LIBRE, sans bon (demande MEDMEDBEN du 2026-12-08) : le client
/// rapporte un article, on choisit le produit, la quantité, le prix rendu et
/// le JOUR D'ACHAT — le CA de ce jour-là baisse, le stock remonte, l'argent
/// sort de la caisse. Le CLIENT (décision MEDMEDBEN du 2026-12-26) : choisi
/// dans la liste ou saisi (nom, téléphone), il figure sur le bon de retour.
Future<SaleReturn?> showFreeReturnDialog(BuildContext context) =>
    showDialog<SaleReturn>(
      context: context,
      builder: (_) => const _FreeReturnDialog(),
    );

class _Line {
  _Line(this.product)
    : quantity = TextEditingController(text: '1'),
      price = TextEditingController(
        text: product.prices.isEmpty
            ? ''
            : formatDA(product.prices.first.priceHt, withSymbol: false),
      );

  final Product product;
  final TextEditingController quantity;
  final TextEditingController price;

  Quantity? get qty => parseQuantity(quantity.text);
  int? get unitPrice => parseDA(price.text);
  int get total {
    final q = qty;
    final p = unitPrice;
    if (q == null || p == null) return 0;
    return (q * Decimal.fromInt(p)).round().toBigInt().toInt();
  }

  void dispose() {
    quantity.dispose();
    price.dispose();
  }
}

class _FreeReturnDialog extends ConsumerStatefulWidget {
  const _FreeReturnDialog();

  @override
  ConsumerState<_FreeReturnDialog> createState() => _FreeReturnDialogState();
}

class _FreeReturnDialogState extends ConsumerState<_FreeReturnDialog> {
  final _lines = <_Line>[];
  final _reason = TextEditingController();
  final _customerName = TextEditingController();
  final _customerPhone = TextEditingController();
  Customer? _customer;
  DateTime _purchasedAt = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _reason.dispose();
    _customerName.dispose();
    _customerPhone.dispose();
    super.dispose();
  }

  Future<void> _pickCustomer() async {
    final picked = await pickCustomer(context, ref);
    if (picked != null && mounted) setState(() => _customer = picked);
  }

  String? _typed(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchasedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: 'Date d’achat',
    );
    if (picked != null) setState(() => _purchasedAt = picked);
  }

  Future<void> _save() async {
    if (_lines.isEmpty) {
      setState(() => _error = 'Ajoutez au moins un produit.');
      return;
    }
    for (final l in _lines) {
      if (l.qty == null || l.qty! <= Decimal.zero || l.unitPrice == null) {
        setState(
          () => _error = 'Quantité ou prix invalide pour ${l.product.name}.',
        );
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final done = await ref
          .read(salesActionsProvider)
          .freeReturn(
            lines: [
              for (final l in _lines)
                (
                  productId: l.product.id,
                  quantity: l.qty!,
                  unitPrice: l.unitPrice!,
                ),
            ],
            purchasedAt:
                '${_purchasedAt.year.toString().padLeft(4, '0')}-'
                '${_purchasedAt.month.toString().padLeft(2, '0')}-'
                '${_purchasedAt.day.toString().padLeft(2, '0')}',
            reason: _reason.text.trim(),
            customerId: _customer?.id,
            customerName: _customer == null ? _typed(_customerName) : null,
            customerPhone: _customer == null ? _typed(_customerPhone) : null,
          );
      if (mounted) Navigator.of(context).pop(done);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Client du retour : choisi dans la liste, ou nom + téléphone saisis.
  Widget _customerSection(AmpereColors colors) {
    final customer = _customer;
    if (customer != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: colors.info),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.person, size: 18, color: colors.info),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                customer.phone == null
                    ? 'Client : ${customer.name}'
                    : 'Client : ${customer.name} · ${customer.phone}',
                style: AmpereType.bodyStrong,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: _saving ? null : _pickCustomer,
              child: const Text('Changer'),
            ),
            IconButton(
              tooltip: 'Retirer le client',
              onPressed: _saving
                  ? null
                  : () => setState(() => _customer = null),
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Client (facultatif)',
              style: AmpereType.bodyStrong.copyWith(color: colors.ink2),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _saving ? null : _pickCustomer,
              icon: const Icon(Icons.people_outline, size: 18),
              label: const Text('Choisir dans mes clients'),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _customerName,
                enabled: !_saving,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Nom du client',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _customerPhone,
                enabled: !_saving,
                maxLength: 30,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final products =
        ref.watch(activeProductsProvider).value ?? const <Product>[];
    final total = _lines.fold<int>(0, (sum, l) => sum + l.total);
    return AlertDialog(
      title: const Text('Retour sans bon'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Le produit revient en stock, le prix est rendu en espèces et '
                'le chiffre d’affaires baisse au jour d’achat choisi.',
                style: AmpereType.meta.copyWith(color: colors.ink3),
              ),
              const SizedBox(height: 12),
              _customerSection(colors),
              const SizedBox(height: 12),
              Autocomplete<Product>(
                displayStringForOption: (p) => p.name,
                optionsBuilder: (value) {
                  if (value.text.trim().isEmpty) {
                    return const Iterable<Product>.empty();
                  }
                  return searchFilter(
                    products.where(
                      (p) => !_lines.any((l) => l.product.id == p.id),
                    ),
                    value.text,
                    (p) => '${p.name} ${p.sku} ${p.barcode}',
                  ).take(8);
                },
                onSelected: (p) => setState(() => _lines.add(_Line(p))),
                fieldViewBuilder: (context, controller, focus, submit) =>
                    TextField(
                      controller: controller,
                      focusNode: focus,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Produit rapporté (nom, réf. ou code-barres)',
                      ),
                      onSubmitted: (_) => submit(),
                    ),
              ),
              const SizedBox(height: 10),
              for (final l in _lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l.product.name} (${l.product.unit.label})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: l.quantity,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(labelText: 'Qté'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: l.price,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Prix unitaire',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Retirer',
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                _lines.remove(l);
                                l.dispose();
                              }),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Text('Date d’achat : '),
                  TextButton.icon(
                    onPressed: _saving ? null : _pickDate,
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(formatDate(_purchasedAt)),
                  ),
                  const Spacer(),
                  Text(
                    'À rendre : ${formatDA(total)}',
                    style: AmpereType.bodyStrong.copyWith(color: colors.info),
                  ),
                ],
              ),
              TextField(
                controller: _reason,
                enabled: !_saving,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Motif (facultatif)',
                ),
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: colors.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colors.info),
          onPressed: _saving ? null : _save,
          child: Text('Enregistrer le retour (${formatDA(total)})'),
        ),
      ],
    );
  }
}
