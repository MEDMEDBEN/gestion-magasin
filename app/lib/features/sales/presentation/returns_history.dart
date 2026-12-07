import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/providers.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/page_kit.dart';
import '../../../ui/widgets/period_filter.dart';
import '../../../ui/widgets/screen_state.dart';
import '../application/sales_controller.dart';
import '../data/sales_api.dart';
import '../data/sales_models.dart';
import 'contact_card.dart';
import 'sale_return_dialog.dart';
import 'sales_screen.dart';

/// Un retour de l'historique (`GET /sales/returns`). Montants en CENTIMES.
class ReturnRecord {
  ReturnRecord.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      number = j['number'] as String,
      creditNoteNumber = j['creditNoteNumber'] as String?,
      saleId = j['saleId'] as String,
      saleRef =
          (j['saleInvoiceNumber'] as String?) ?? (j['saleNumber'] as String),
      customerName = j['customerName'] as String?,
      userName = j['userName'] as String,
      cash = j['refundMethod'] == 'ESPECES',
      totalTtc = j['totalTtc'] as int,
      reason = j['reason'] as String? ?? '',
      createdAt = DateTime.parse(j['createdAt'] as String),
      lines = [
        for (final l in j['lines'] as List)
          (
            name: (l as Map)['productName'] as String,
            quantity: l['quantity'] as String,
            total: l['lineTotalTtc'] as int,
          ),
      ];

  final String id;
  final String number;
  final String? creditNoteNumber;
  final String saleId;
  final String saleRef;
  final String? customerName;
  final String userName;

  /// Remboursé en espèces (sinon : déduit de la dette du client).
  final bool cash;
  final int totalTtc;
  final String reason;
  final DateTime createdAt;
  final List<({String name, String quantity, int total})> lines;

  String get label => creditNoteNumber ?? number;
}

typedef ReturnsFilter = ({String q, HistoryPeriod period});

/// HISTORIQUE DES RETOURS (demande MEDMEDBEN du 2026-12-07) : lu en ligne.
final returnsHistoryProvider = FutureProvider.autoDispose
    .family<List<ReturnRecord>, ReturnsFilter>((ref, f) async {
      ref.watch(currentUserIdProvider);
      final dio = ref.watch(dioClientProvider).dio;
      return guardApi(() async {
        final res = await dio.get<List<dynamic>>(
          '/sales/returns',
          queryParameters: {
            if (f.q.trim().isNotEmpty) 'q': f.q.trim(),
            'from': ?f.period.from,
            'to': ?f.period.to,
          },
        );
        return [
          for (final r in res.data!)
            ReturnRecord.fromJson(r as Map<String, dynamic>),
        ];
      });
    });

/// Onglet « Retours » de la Vente : tous les retours, le bon de chacun à
/// réimprimer, et « Nouveau retour » (ADMIN, comme le serveur).
class ReturnsHistorySection extends ConsumerStatefulWidget {
  const ReturnsHistorySection({
    super.key,
    required this.margin,
    required this.rights,
  });

  final double margin;
  final SalesRights rights;

  @override
  ConsumerState<ReturnsHistorySection> createState() =>
      _ReturnsHistorySectionState();
}

class _ReturnsHistorySectionState extends ConsumerState<ReturnsHistorySection> {
  final _search = TextEditingController();
  String _query = '';
  HistoryPeriod _period = lastDays(30);

  ReturnsFilter get _filter => (q: _query, period: _period);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _print(ReturnRecord r) async {
    try {
      await ref
          .read(salesActionsProvider)
          .printReturn(
            SaleReturn(
              id: r.id,
              number: r.number,
              creditNoteNumber: r.creditNoteNumber,
              saleId: r.saleId,
              refundMethod: r.cash ? 'ESPECES' : 'DETTE',
              totalHt: r.totalTtc,
              totalTtc: r.totalTtc,
              reason: r.reason,
              createdAt: r.createdAt,
              lines: const [],
            ),
          );
    } on ApiException catch (e) {
      _say(e.userMessage);
    } on Exception {
      _say('Impression impossible sur ce poste.');
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _newReturn() async {
    final done = await startSaleReturn(context, ref);
    if (done == null || !mounted) return;
    ref.invalidate(returnsHistoryProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Retour ${done.creditNoteNumber ?? done.number} enregistré — '
          '${formatDA(done.totalTtc)}',
        ),
        action: SnackBarAction(
          label: 'Imprimer le bon',
          onPressed: () => ref.read(salesActionsProvider).printReturn(done),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final data = ref.watch(returnsHistoryProvider(_filter));
    final m = widget.margin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(m, 14, m, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'N° de retour, de vente ou client',
                  ),
                  onSubmitted: (v) => setState(() => _query = v),
                ),
              ),
              PeriodFilter(
                value: _period,
                onChanged: (p) => setState(() => _period = p),
              ),
              if (widget.rights.canCancelSales)
                FilledButton.icon(
                  onPressed: _newReturn,
                  icon: const Icon(LucideIcons.undo2, size: 18),
                  label: const Text('Nouveau retour'),
                ),
            ],
          ),
        ),
        Expanded(
          child: data.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ScreenStateView(
              status: e is ApiException && e.isOffline
                  ? ScreenStatus.offline
                  : ScreenStatus.error,
              message: e is ApiException ? e.userMessage : '$e',
              onRetry: () => ref.invalidate(returnsHistoryProvider(_filter)),
            ),
            data: (rows) => rows.isEmpty
                ? ScreenStateView(
                    status: ScreenStatus.empty,
                    title: 'Aucun retour',
                    message: _query.isEmpty
                        ? 'Aucun retour sur cette période.'
                        : 'Aucun retour ne correspond à « $_query ».',
                  )
                : ListView(
                    padding: withNavBar(
                      context,
                      EdgeInsets.fromLTRB(m, 0, m, 24),
                    ),
                    children: [
                      SummaryStrip(
                        items: [
                          ('Retours', '${rows.length}', colors.accentHi),
                          (
                            'Remboursé en espèces',
                            formatDA(
                              rows
                                  .where((r) => r.cash)
                                  .fold(0, (s, r) => s + r.totalTtc),
                            ),
                            colors.warn,
                          ),
                          (
                            'Déduit des dettes',
                            formatDA(
                              rows
                                  .where((r) => !r.cash)
                                  .fold(0, (s, r) => s + r.totalTtc),
                            ),
                            colors.ok,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ReturnTile(r: r, onPrint: () => _print(r)),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _ReturnTile extends StatelessWidget {
  const _ReturnTile({required this.r, required this.onPrint});

  final ReturnRecord r;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final tone = r.cash ? colors.warn : colors.ok;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: tone, width: 3),
          top: BorderSide(color: colors.line),
          right: BorderSide(color: colors.line),
          bottom: BorderSide(color: colors.line),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${r.label} · vente ${r.saleRef}',
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '−${formatDA(r.totalTtc)}',
                      style: AmpereType.bodyStrong.copyWith(color: tone),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    formatDateTime(r.createdAt),
                    r.customerName ?? 'Client de passage',
                    r.cash ? 'remboursé en espèces' : 'déduit de la dette',
                    r.userName,
                  ].join(' · '),
                  style: AmpereType.meta.copyWith(color: colors.ink3),
                ),
                const SizedBox(height: 6),
                for (final l in r.lines)
                  Text(
                    '${l.quantity.replaceFirst(RegExp(r'\.?0+$'), '')} × '
                    '${l.name} — ${formatDA(l.total)}',
                    style: AmpereType.meta.copyWith(color: colors.ink2),
                  ),
                if (r.reason.trim().isNotEmpty)
                  Text(
                    'Motif : ${r.reason}',
                    style: AmpereType.meta.copyWith(color: colors.ink3),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Imprimer le bon de retour',
            onPressed: onPrint,
            icon: const Icon(LucideIcons.printer, size: 18),
          ),
        ],
      ),
    );
  }
}

/// « Nouveau retour » : retrouver la vente (n° ou client), puis le retour
/// habituel (quantités au plus ce qui reste, remboursement ou dette).
Future<SaleReturn?> startSaleReturn(BuildContext context, WidgetRef ref) async {
  final sale = await showDialog<Sale>(
    context: context,
    builder: (_) => const _FindSale(),
  );
  if (sale == null || !context.mounted) return null;
  final api = ref.read(salesApiProvider);
  final previous = await api
      .saleReturns(sale.id)
      .catchError((_) => <SaleReturn>[]);
  if (!context.mounted) return null;
  final done = await showSaleReturnDialog(
    context,
    sale: sale,
    previous: previous,
  );
  if (done != null) {
    ref.invalidate(salesHistoryProvider);
    ref.invalidate(currentCashSessionProvider);
  }
  return done;
}

class _FindSale extends ConsumerStatefulWidget {
  const _FindSale();

  @override
  ConsumerState<_FindSale> createState() => _FindSaleState();
}

class _FindSaleState extends ConsumerState<_FindSale> {
  List<Sale>? _found;
  bool _busy = false;
  String? _error;

  Future<void> _find(String q) async {
    if (q.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(salesApiProvider)
          .sales(q: q.trim(), limit: 8);
      if (mounted) {
        setState(
          () => _found = page.data.where((s) => s.status != 'ANNULEE').toList(),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final found = _found;
    return AlertDialog(
      title: const Text('Nouveau retour'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Quelle vente le client rapporte-t-il ? Tapez le n° du ticket, '
              'de la facture, ou le nom du client, puis Entrée.',
              style: AmpereType.meta.copyWith(color: colors.ink3),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'FA-2026-… ou nom du client',
                suffixIcon: _busy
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
              onSubmitted: _find,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            if (found != null) ...[
              const SizedBox(height: 10),
              if (found.isEmpty)
                Text(
                  'Aucune vente trouvée.',
                  style: AmpereType.meta.copyWith(color: colors.ink3),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final s in found)
                        ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          title: Text(s.invoiceNumber ?? s.number),
                          subtitle: Text(
                            '${formatDateTime(s.soldAt)} · '
                            '${s.customerName ?? 'Client de passage'}',
                          ),
                          trailing: Text(formatDA(s.totalTtc)),
                          onTap: () => Navigator.of(context).pop(s),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}
