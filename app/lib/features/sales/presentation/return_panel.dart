import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/quantity.dart';
import '../../../core/search.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../application/sales_controller.dart';
import '../data/sales_api.dart';
import '../data/sales_models.dart';
import 'buyer_picker.dart';
import 'history_colors.dart';

/// Ce que le panneau a enregistré : le retour, et pour un échange la vente
/// des articles pris et la différence (positive : le client a payé).
typedef ReturnPanelResult = ({
  SaleReturn saleReturn,
  Sale? exchangeSale,
  int differenceTtc,
});

/// UN SEUL PANNEAU pour le retour ET l'échange (décision MEDMEDBEN du
/// 2026-12-30) : on part d'un bon (cherché par n° ou client) ou d'articles
/// seuls ; client, articles rendus, articles pris (échange), remboursement,
/// motif et totaux, tout au même endroit. Le serveur vérifie tout et fixe
/// les montants ; le bon imprimé est daté du jour de l'action.
Future<ReturnPanelResult?> showReturnPanel(
  BuildContext context, {
  Sale? sale,
  bool exchange = false,
}) => showDialog<ReturnPanelResult>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ReturnPanel(sale: sale, exchange: exchange),
);

/// Après le panneau : message, et « Imprimer le bon » à portée de main.
Future<void> openReturnPanel(
  BuildContext context,
  WidgetRef ref, {
  Sale? sale,
  bool exchange = false,
}) async {
  final done = await showReturnPanel(context, sale: sale, exchange: exchange);
  if (done == null || !context.mounted) return;
  final r = done.saleReturn;
  final label = r.creditNoteNumber ?? r.number;
  final diff = done.differenceTtc;
  final text = done.exchangeSale == null
      ? 'Retour $label enregistré — ${formatDA(r.totalTtc)} rendus'
      : diff >= 0
      ? 'Échange $label enregistré — le client paie ${formatDA(diff)}'
      : 'Échange $label enregistré — ${formatDA(-diff)} rendus au client';
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(text),
      action: SnackBarAction(
        label: 'Imprimer le bon',
        onPressed: () => ref.read(salesActionsProvider).printReturn(r),
      ),
    ),
  );
}

/// Un article choisi au catalogue : rendu sans bon, ou pris dans un échange.
class _Item {
  _Item(this.product)
    : quantity = TextEditingController(text: '1'),
      price = TextEditingController(
        text: product.prices.isEmpty
            ? ''
            : formatDA(product.prices.first.priceHt, withSymbol: false),
      ),
      _initialPrice = product.prices.isEmpty
          ? null
          : product.prices.first.priceHt;

  final Product product;
  final TextEditingController quantity;
  final TextEditingController price;
  final int? _initialPrice;

  Quantity? get qty => parseQuantity(quantity.text);
  int? get unitPrice => parseDA(price.text);

  /// Prix saisi s'il diffère du tarif proposé (sinon le serveur prend le
  /// tarif du client).
  int? get editedPrice => unitPrice == _initialPrice ? null : unitPrice;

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

class _ReturnPanel extends ConsumerStatefulWidget {
  const _ReturnPanel({this.sale, required this.exchange});

  final Sale? sale;
  final bool exchange;

  @override
  ConsumerState<_ReturnPanel> createState() => _ReturnPanelState();
}

class _ReturnPanelState extends ConsumerState<_ReturnPanel> {
  late bool _exchange = widget.exchange;

  // Bon d'origine (facultatif).
  late Sale? _sale = widget.sale;
  List<SaleReturn> _previous = const [];
  final _saleSearch = TextEditingController();
  List<Sale>? _found;
  bool _searching = false;

  // Quantités rendues, par ligne du bon.
  final _lineQty = <String, TextEditingController>{};

  // Articles rendus sans bon, et articles pris (échange).
  final _back = <_Item>[];
  final _taken = <_Item>[];

  // Client (sans bon) : de la liste, ou saisi.
  Customer? _customer;
  final _customerName = TextEditingController();
  final _customerPhone = TextEditingController();

  final _reason = TextEditingController();
  String _method = 'ESPECES';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final sale = widget.sale;
    if (sale != null) {
      _lineQty.addAll({
        for (final l in sale.lines) l.id: TextEditingController(),
      });
      _method = sale.remainingAmount > 0 ? 'DETTE' : 'ESPECES';
      _loadPrevious(sale);
    }
  }

  /// Retours déjà faits sur le bon (non annulés) : ce qui reste rendable.
  Future<void> _loadPrevious(Sale sale) async {
    final previous = await ref
        .read(salesApiProvider)
        .saleReturns(sale.id)
        .catchError((_) => <SaleReturn>[]);
    if (mounted && _sale?.id == sale.id) {
      setState(
        () => _previous = previous.where((r) => r.cancelledAt == null).toList(),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [
      _saleSearch,
      _customerName,
      _customerPhone,
      _reason,
      ..._lineQty.values,
    ]) {
      c.dispose();
    }
    for (final i in [..._back, ..._taken]) {
      i.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- bon ---

  Future<void> _useSale(Sale sale) async {
    for (final c in _lineQty.values) {
      c.dispose();
    }
    _lineQty
      ..clear()
      ..addAll({for (final l in sale.lines) l.id: TextEditingController()});
    setState(() {
      _sale = sale;
      _found = null;
      _previous = const [];
      // Bon à crédit : la déduction de la dette est proposée d'abord.
      _method = sale.remainingAmount > 0 ? 'DETTE' : 'ESPECES';
    });
    await _loadPrevious(sale);
  }

  void _dropSale() {
    for (final c in _lineQty.values) {
      c.dispose();
    }
    _lineQty.clear();
    setState(() {
      _sale = null;
      _previous = const [];
      _method = 'ESPECES';
    });
  }

  Future<void> _findSale(String q) async {
    if (q.trim().isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(salesApiProvider)
          .sales(q: q.trim(), limit: 8);
      if (mounted) {
        setState(
          () => _found = page.data
              .where((s) => s.status != 'ANNULEE')
              .toList(),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// Quantité encore rendable d'une ligne du bon.
  Quantity _left(SaleLine line) {
    var back = Quantity.zero;
    for (final r in _previous) {
      for (final l in r.lines) {
        if (l.saleLineId == line.id) back = back + l.quantity;
      }
    }
    return line.quantity - back;
  }

  /// Montant rendu estimé d'une ligne : au prorata de la ligne vendue (le
  /// serveur fait le calcul exact).
  int _lineBack(SaleLine line) {
    final q = parseQuantity(_lineQty[line.id]?.text ?? '');
    if (q == null || q <= Quantity.zero || line.quantity <= Quantity.zero) {
      return 0;
    }
    return (Decimal.fromInt(line.lineTotalTtc) * q / line.quantity)
        .round()
        .toInt();
  }

  // ------------------------------------------------------------- totaux ---

  int get _backTotal => _sale == null
      ? _back.fold(0, (s, i) => s + i.total)
      : _sale!.lines.fold(0, (s, l) => s + _lineBack(l));

  int get _takenTotal => _taken.fold(0, (s, i) => s + i.total);

  // ------------------------------------------------------------- envoi ---

  String? _typed(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  /// Vérifie le formulaire ; renvoie le message d'erreur, ou `null`.
  String? _check(Map<String, Quantity> asked) {
    final sale = _sale;
    if (sale != null) {
      for (final line in sale.lines) {
        final raw = _lineQty[line.id]!.text.trim();
        if (raw.isEmpty) continue;
        final q = parseQuantity(raw);
        if (q == null || q <= Quantity.zero || q > _left(line)) {
          return 'Quantité rendue invalide sur une ligne du bon '
              '(au plus ce qui reste rendable).';
        }
        asked[line.id] = q;
      }
      if (asked.isEmpty) return 'Indiquez au moins une quantité rendue.';
    } else {
      if (_back.isEmpty) return 'Ajoutez au moins un article rendu.';
      for (final i in _back) {
        if (i.qty == null || i.qty! <= Quantity.zero || i.unitPrice == null) {
          return 'Quantité ou prix invalide pour ${i.product.name}.';
        }
      }
    }
    if (_exchange) {
      if (_taken.isEmpty) return 'Ajoutez au moins un article pris.';
      for (final i in _taken) {
        if (i.qty == null || i.qty! <= Quantity.zero || i.unitPrice == null) {
          return 'Quantité ou prix invalide pour ${i.product.name}.';
        }
      }
    }
    return null;
  }

  Future<void> _save() async {
    final asked = <String, Quantity>{};
    final problem = _check(asked);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final actions = ref.read(salesActionsProvider);
    final sale = _sale;
    final reason = _reason.text.trim();
    final free = [
      for (final i in _back)
        (productId: i.product.id, quantity: i.qty!, unitPrice: i.unitPrice!),
    ];
    try {
      final ReturnPanelResult result;
      if (_exchange) {
        final done = await actions.exchange(
          saleId: sale?.id,
          saleLines: asked,
          freeLines: free,
          taken: [
            for (final i in _taken)
              (
                productId: i.product.id,
                quantity: i.qty!,
                unitPriceHt: i.editedPrice,
              ),
          ],
          refundMethod: _method,
          reason: reason,
          customerId: _customer?.id,
          customerName: _customer == null ? _typed(_customerName) : null,
          customerPhone: _customer == null ? _typed(_customerPhone) : null,
        );
        result = (
          saleReturn: done.saleReturn,
          exchangeSale: done.sale,
          differenceTtc: done.differenceTtc,
        );
      } else {
        final done = sale != null
            ? await actions.returnItems(
                sale.id,
                quantities: asked,
                refundMethod: _method,
                reason: reason,
              )
            : await actions.freeReturn(
                lines: free,
                reason: reason,
                customerId: _customer?.id,
                customerName: _customer == null ? _typed(_customerName) : null,
                customerPhone: _customer == null
                    ? _typed(_customerPhone)
                    : null,
              );
        result = (
          saleReturn: done,
          exchangeSale: null,
          differenceTtc: -done.totalTtc,
        );
      }
      if (mounted) Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------------- écran ---

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final products =
        ref.watch(activeProductsProvider).value ?? const <Product>[];
    final byId = {for (final p in products) p.id: p};
    final action = _exchange ? HistoryAction.echange : HistoryAction.retour;
    final tone = action.color(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: wide ? 820 : 600,
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // En-tête : retour ou échange, en couleur.
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              color: action.background(context),
              child: Row(
                children: [
                  Icon(
                    _exchange ? LucideIcons.arrowLeftRight : LucideIcons.undo2,
                    color: tone,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _exchange ? 'Échange' : 'Retour',
                      style: AmpereType.rowTitle.copyWith(
                        color: colors.ink,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Retour')),
                      ButtonSegment(value: true, label: Text('Échange')),
                    ],
                    selected: {_exchange},
                    onSelectionChanged: _saving
                        ? null
                        : (v) => setState(() => _exchange = v.first),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _step('1', 'Bon d’origine', 'facultatif'),
                    _saleSection(colors),
                    const SizedBox(height: 16),
                    _step('2', 'Client', _sale == null ? 'facultatif' : null),
                    _customerSection(colors),
                    const SizedBox(height: 16),
                    _step('3', 'Articles rendus', null),
                    if (_sale != null)
                      _saleLines(colors, byId)
                    else
                      _items(colors, products, _back, 'Article rapporté'),
                    if (_exchange) ...[
                      const SizedBox(height: 16),
                      _step('4', 'Articles pris à la place', null),
                      _items(colors, products, _taken, 'Article pris'),
                    ],
                    const SizedBox(height: 16),
                    _step(
                      _exchange ? '5' : '4',
                      _exchange ? 'Règlement' : 'Remboursement',
                      null,
                    ),
                    _moneySection(colors),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _reason,
                      enabled: !_saving,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'Motif (facultatif)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Pied : totaux et boutons, toujours visibles.
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _totals(colors, tone),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Annuler'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: tone),
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(LucideIcons.check, size: 18),
                        label: Text(
                          _exchange
                              ? 'Enregistrer l’échange'
                              : 'Enregistrer le retour',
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
    );
  }

  /// Titre d'une étape : numéro, nom, mention.
  Widget _step(String n, String title, String? note) {
    final colors = AmpereColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: colors.surface3,
            child: Text(n, style: AmpereType.label.copyWith(color: colors.ink)),
          ),
          const SizedBox(width: 8),
          Text(title, style: AmpereType.bodyStrong.copyWith(color: colors.ink)),
          if (note != null) ...[
            const SizedBox(width: 6),
            Text(
              '($note)',
              style: AmpereType.meta.copyWith(color: colors.ink3),
            ),
          ],
        ],
      ),
    );
  }

  Widget _saleSection(AmpereColors colors) {
    final sale = _sale;
    if (sale != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: colors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.receipt, size: 18, color: colors.ink2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${sale.invoiceNumber ?? sale.number} · '
                '${formatDateTime(sale.soldAt)} · ${formatDA(sale.totalTtc)}',
                overflow: TextOverflow.ellipsis,
                style: AmpereType.bodyStrong,
              ),
            ),
            if (widget.sale == null)
              TextButton(
                onPressed: _saving ? null : _dropSale,
                child: const Text('Sans bon'),
              ),
          ],
        ),
      );
    }
    final found = _found;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _saleSearch,
          enabled: !_saving,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'N° du bon, de la facture ou nom du client, puis Entrée',
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
          onSubmitted: _findSale,
        ),
        if (found != null && found.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Aucun bon trouvé : vous pouvez continuer sans bon.',
              style: AmpereType.meta.copyWith(color: colors.ink3),
            ),
          ),
        if (found != null)
          for (final s in found)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(s.invoiceNumber ?? s.number),
              subtitle: Text(
                '${formatDateTime(s.soldAt)} · '
                '${s.customerName ?? 'Client de passage'}',
              ),
              trailing: Text(formatDA(s.totalTtc)),
              onTap: _saving ? null : () => _useSale(s),
            ),
        if (found == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Sans bon : ajoutez directement les articles rapportés plus bas.',
              style: AmpereType.meta.copyWith(color: colors.ink3),
            ),
          ),
      ],
    );
  }

  Widget _customerSection(AmpereColors colors) {
    final sale = _sale;
    if (sale != null) {
      return Text(
        sale.customerName ?? 'Client de passage (celui du bon)',
        style: AmpereType.body.copyWith(color: colors.ink2),
      );
    }
    final customer = _customer;
    if (customer != null) {
      return Row(
        children: [
          Icon(Icons.person, size: 18, color: colors.ink2),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              customer.phone == null
                  ? customer.name
                  : '${customer.name} · ${customer.phone}',
              overflow: TextOverflow.ellipsis,
              style: AmpereType.bodyStrong,
            ),
          ),
          IconButton(
            tooltip: 'Retirer le client',
            onPressed: _saving ? null : () => setState(() => _customer = null),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: _customerName,
            enabled: !_saving,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Nom',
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
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: _saving
              ? null
              : () async {
                  final picked = await pickCustomer(context, ref);
                  if (picked != null && mounted) {
                    setState(() => _customer = picked);
                  }
                },
          icon: const Icon(Icons.people_outline, size: 18),
          label: const Text('Mes clients'),
        ),
      ],
    );
  }

  /// Lignes du bon : vendu, encore rendable, quantité rendue, montant.
  Widget _saleLines(AmpereColors colors, Map<String, Product> byId) {
    final sale = _sale!;
    return Column(
      children: [
        for (final line in sale.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        byId[line.productId]?.name ?? 'Produit',
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.body.copyWith(color: colors.ink),
                      ),
                      Text(
                        'vendu ${formatQuantity(line.quantity)} · '
                        'rendable ${formatQuantity(_left(line))} · '
                        '${formatDA(line.lineTotalTtc)}',
                        style: AmpereType.meta.copyWith(color: colors.ink3),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _lineQty[line.id],
                    enabled: !_saving && _left(line) > Quantity.zero,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Rendu',
                      hintText: '0',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: Text(
                    formatDA(_lineBack(line)),
                    textAlign: TextAlign.right,
                    style: AmpereType.body.copyWith(
                      color: colors.ink2,
                      fontFeatures: AmpereType.tabular,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Articles choisis au catalogue (rendus sans bon, ou pris).
  Widget _items(
    AmpereColors colors,
    List<Product> products,
    List<_Item> items,
    String hint,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Autocomplete<Product>(
          displayStringForOption: (p) => p.name,
          optionsBuilder: (value) {
            if (value.text.trim().isEmpty) {
              return const Iterable<Product>.empty();
            }
            return searchFilter(
              products.where((p) => !items.any((i) => i.product.id == p.id)),
              value.text,
              (p) => '${p.name} ${p.sku} ${p.barcode}',
            ).take(8);
          },
          onSelected: (p) => setState(() => items.add(_Item(p))),
          fieldViewBuilder: (context, controller, focus, submit) => TextField(
            controller: controller,
            focusNode: focus,
            enabled: !_saving,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '$hint (nom, réf. ou code-barres)',
            ),
            onSubmitted: (_) {
              submit();
              controller.clear();
            },
          ),
        ),
        const SizedBox(height: 8),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${i.product.name} (${i.product.unit.label})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: i.quantity,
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
                    controller: i.price,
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
                SizedBox(
                  width: 110,
                  child: Text(
                    formatDA(i.total),
                    textAlign: TextAlign.right,
                    style: AmpereType.body.copyWith(
                      color: colors.ink2,
                      fontFeatures: AmpereType.tabular,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Retirer',
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          items.remove(i);
                          i.dispose();
                        }),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Remboursement (retour) ou règlement (échange).
  Widget _moneySection(AmpereColors colors) {
    final sale = _sale;
    final credit = sale != null && sale.remainingAmount > 0;
    if (!credit) {
      return Text(
        _exchange
            ? 'La différence se règle en espèces (caisse ouverte).'
            : 'Remboursé en espèces (caisse ouverte).',
        style: AmpereType.body.copyWith(color: colors.ink2),
      );
    }
    return RadioGroup<String>(
      groupValue: _method,
      onChanged: (v) {
        if (!_saving && v != null) setState(() => _method = v);
      },
      child: Column(
        children: [
          RadioListTile(
            dense: true,
            value: 'DETTE',
            title: Text(
              _exchange
                  ? 'Déduire le rendu du reste dû, les articles pris restent à payer'
                  : 'Déduire de ce qui reste dû '
                        '(reste dû ${formatDA(sale.remainingAmount)})',
            ),
          ),
          RadioListTile(
            dense: true,
            value: 'ESPECES',
            title: Text(
              _exchange
                  ? 'Régler la différence en espèces'
                  : 'Rembourser en espèces (caisse ouverte)',
            ),
          ),
        ],
      ),
    );
  }

  /// Rendu, pris, différence : ce que le client paie ou reçoit.
  Widget _totals(AmpereColors colors, Color tone) {
    final back = _backTotal;
    final taken = _takenTotal;
    Widget row(String label, String value, {Color? color, bool big = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: (big ? AmpereType.bodyStrong : AmpereType.body)
                      .copyWith(color: colors.ink2),
                ),
              ),
              Text(
                value,
                style: (big ? AmpereType.rowTitle : AmpereType.body).copyWith(
                  color: color ?? colors.ink,
                  fontFeatures: AmpereType.tabular,
                ),
              ),
            ],
          ),
        );
    if (!_exchange) {
      return row(
        'Total rendu au client',
        formatDA(back),
        color: tone,
        big: true,
      );
    }
    final diff = taken - back;
    return Column(
      children: [
        row('Articles rendus', '− ${formatDA(back)}'),
        row('Articles pris', formatDA(taken)),
        row(
          diff >= 0 ? 'Le client paie' : 'À rendre au client',
          formatDA(diff.abs()),
          color: tone,
          big: true,
        ),
      ],
    );
  }
}
