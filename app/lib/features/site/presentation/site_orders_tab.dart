import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../ui/navigation.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../sales/application/sales_controller.dart';
import '../data/site_shop_api.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

(Color, Color) _statusColors(OrderStatus s) => switch (s) {
  OrderStatus.nouvelle => (SiteColors.gold, Colors.white),
  OrderStatus.injoignable => (const Color(0xFFE9D7C8), SiteColors.danger),
  OrderStatus.confirmee => (SiteColors.sageSoft, SiteColors.sageDeep),
  OrderStatus.preparee => (SiteColors.sage, Colors.white),
  OrderStatus.expediee => (SiteColors.sageDeep, Colors.white),
  OrderStatus.livree => (SiteColors.ink, Colors.white),
  OrderStatus.annulee => (const Color(0xFFEFE3E0), SiteColors.danger),
};

class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill(this.status, {super.key});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _statusColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

enum _OrderFilter { todo, ongoing, delivered, cancelled, all }

/// COMMANDES DU SITE (2026-12-06) : à appeler en tête ; un geste par étape.
class SiteOrdersTab extends ConsumerStatefulWidget {
  const SiteOrdersTab({super.key, required this.margin});
  final double margin;

  @override
  ConsumerState<SiteOrdersTab> createState() => _SiteOrdersTabState();
}

class _SiteOrdersTabState extends ConsumerState<SiteOrdersTab> {
  _OrderFilter _filter = _OrderFilter.todo;

  bool _match(SiteOrder o) => switch (_filter) {
    _OrderFilter.todo =>
      o.status == OrderStatus.nouvelle || o.status == OrderStatus.injoignable,
    _OrderFilter.ongoing => const [
      OrderStatus.confirmee,
      OrderStatus.preparee,
      OrderStatus.expediee,
    ].contains(o.status),
    _OrderFilter.delivered => o.status == OrderStatus.livree,
    _OrderFilter.cancelled => o.status == OrderStatus.annulee,
    _OrderFilter.all => true,
  };

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(siteOrdersProvider);
    final all = data.value ?? const <SiteOrder>[];
    final shown = all.where(_match).toList();
    int count(_OrderFilter f) {
      final prev = _filter;
      _filter = f;
      final n = all.where(_match).length;
      _filter = prev;
      return n;
    }

    return RefreshIndicator(
      color: SiteColors.sageDeep,
      onRefresh: () async => ref.invalidate(siteOrdersProvider),
      child: ListView(
        padding: EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 32),
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (f, label) in [
                  (_OrderFilter.todo, 'À traiter'),
                  (_OrderFilter.ongoing, 'En cours'),
                  (_OrderFilter.delivered, 'Livrées'),
                  (_OrderFilter.cancelled, 'Annulées'),
                  (_OrderFilter.all, 'Toutes'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$label (${count(f)})'),
                      selected: _filter == f,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          switch (data) {
            AsyncError(:final error) => SiteEmpty(
              icon: LucideIcons.wifiOff,
              title: 'Commandes indisponibles',
              message: error is ApiException
                  ? error.userMessage
                  : 'Réessayez dans un instant.',
            ),
            AsyncData() when shown.isEmpty => const SiteEmpty(
              icon: LucideIcons.inbox,
              title: 'Rien ici',
              message: 'Les commandes passées sur le site arrivent ici.',
            ),
            AsyncData() => Column(
              children: [
                for (final o in shown)
                  _OrderCard(order: o, onTap: () => showSiteOrder(context, o)),
              ],
            ),
            _ => const Padding(
              padding: EdgeInsets.all(40),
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

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final SiteOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final items = o.lines.fold(0, (s, l) => s + l.quantity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _statusColors(o.status).$1,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    LucideIcons.shoppingBag,
                    color: _statusColors(o.status).$2,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.customerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: siteDisplay.copyWith(fontSize: 15.5),
                      ),
                      Text(
                        '${o.number} · ${o.wilaya} · $items article(s) · '
                        '${formatDateTime(o.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SiteColors.mid,
                          fontSize: 12.5,
                        ),
                      ),
                      if (o.callAttempts > 0)
                        Text(
                          '${o.callAttempts} appel(s) sans réponse',
                          style: const TextStyle(
                            color: SiteColors.danger,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatDA(o.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: SiteColors.sageDeep,
                      ),
                    ),
                    const SizedBox(height: 4),
                    OrderStatusPill(o.status),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Détail d'une commande : client, lignes, historique, gestes.
Future<void> showSiteOrder(BuildContext context, SiteOrder order) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SiteColors.surface,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => Theme(
        data: siteTheme(Theme.of(context)),
        child: _OrderSheet(order: order),
      ),
    );

class _OrderSheet extends ConsumerStatefulWidget {
  const _OrderSheet({required this.order});
  final SiteOrder order;

  @override
  ConsumerState<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<_OrderSheet> {
  late SiteOrder _o = widget.order;
  late final _note = TextEditingController(text: _o.internalNote ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _update(Map<String, Object?> body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(siteShopApiProvider)
          .updateOrder(_o.id, body);
      ref.invalidate(siteOrdersProvider);
      if (mounted) setState(() => _o = saved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la commande ?'),
        content: TextField(
          controller: reason,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Motif'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Retour'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiteColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Annuler la commande'),
          ),
        ],
      ),
    );
    if (ok == true && reason.text.trim().isNotEmpty) {
      await _update({'status': 'ANNULEE', 'cancelReason': reason.text.trim()});
    }
    reason.dispose();
  }

  /// Remplit le panier de la caisse avec la commande, au prix du site.
  void _toSale() {
    final products = {
      for (final p in ref.read(activeProductsProvider).value ?? const [])
        p.id: p,
    };
    final cart = ref.read(cartProvider.notifier);
    var added = 0;
    for (final l in _o.lines) {
      final p = products[l.productId];
      if (p == null) continue;
      cart.add(p, Decimal.fromInt(l.quantity));
      cart.setPrice(p.id, l.unitPrice);
      added++;
    }
    Navigator.of(context).pop();
    goToDestination(ref, 'Vente');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added == _o.lines.length
              ? '${_o.number} au panier : encaissez à la livraison.'
              : '$added article(s) sur ${_o.lines.length} au panier '
                    '(un article n’existe plus au catalogue).',
        ),
      ),
    );
  }

  Future<void> _open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final intl = '213${o.phone.substring(1)}';
    final next = o.status.next;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  o.number,
                  style: siteDisplay.copyWith(fontSize: 22),
                ),
              ),
              OrderStatusPill(o.status),
            ],
          ),
          Text(
            'Reçue le ${formatDateTime(o.createdAt)}',
            style: const TextStyle(color: SiteColors.mid),
          ),
          const SizedBox(height: 16),
          // Client et gestes d'appel.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.customerName, style: siteDisplay.copyWith(fontSize: 17)),
                const SizedBox(height: 2),
                Text(
                  [o.phone, o.wilaya, ?o.commune, ?o.address].join(' · '),
                  style: const TextStyle(color: SiteColors.mid),
                ),
                if (o.note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '« ${o.note} »',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _open(Uri(scheme: 'tel', path: o.phone)),
                      icon: const Icon(LucideIcons.phone, size: 17),
                      label: const Text('Appeler'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _open(Uri.parse('https://wa.me/$intl')),
                      icon: const Icon(LucideIcons.messageCircle, size: 17),
                      label: const Text('WhatsApp'),
                    ),
                    if (o.status == OrderStatus.nouvelle ||
                        o.status == OrderStatus.injoignable)
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _update({'callFailed': true}),
                        icon: const Icon(LucideIcons.phoneMissed, size: 17),
                        label: Text('Pas de réponse (${o.callAttempts})'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Lignes.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (final l in o.lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${l.quantity} × ${formatDA(l.unitPrice)}'
                                '${l.variantName == null ? '' : ' · ${l.variantName}'}',
                                style: const TextStyle(
                                  color: SiteColors.mid,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(formatDA(l.lineTotal)),
                      ],
                    ),
                  ),
                const Divider(),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total (paiement à la livraison)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      formatDA(o.total),
                      style: siteDisplay.copyWith(
                        fontSize: 18,
                        color: SiteColors.sageDeep,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Étape suivante, en un geste.
          if (next != null)
            FilledButton.icon(
              onPressed: _busy ? null : () => _update({'status': next.code}),
              icon: const Icon(LucideIcons.arrowRight, size: 18),
              label: Text('Passer à « ${next.label} »'),
            ),
          if (o.status == OrderStatus.expediee ||
              o.status == OrderStatus.livree) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _toSale,
              icon: const Icon(LucideIcons.shoppingCart, size: 18),
              label: const Text('Mettre au panier de vente (encaisser)'),
            ),
          ],
          if (o.status != OrderStatus.annulee &&
              o.status != OrderStatus.livree) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: SiteColors.danger),
              onPressed: _busy ? null : _cancel,
              icon: const Icon(LucideIcons.ban, size: 17),
              label: const Text('Annuler la commande'),
            ),
          ],
          if (o.cancelReason != null)
            Text(
              'Annulée : ${o.cancelReason}',
              style: const TextStyle(color: SiteColors.danger),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Note interne',
              suffixIcon: IconButton(
                tooltip: 'Enregistrer la note',
                onPressed: _busy
                    ? null
                    : () => _update({'internalNote': _note.text.trim()}),
                icon: const Icon(LucideIcons.check),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: SiteColors.danger)),
          ],
          const SizedBox(height: 16),
          const Text(
            'HISTORIQUE',
            style: TextStyle(
              color: SiteColors.sage,
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (final e in o.events.reversed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.circleDot, size: 16),
              title: Text(e.note ?? e.status.label),
              subtitle: Text(formatDateTime(e.at)),
            ),
        ],
      ),
    );
  }
}
