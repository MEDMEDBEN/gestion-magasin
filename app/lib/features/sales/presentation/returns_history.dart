import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/providers.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/period_filter.dart';
import '../application/sales_controller.dart';
import '../data/sales_api.dart';
import '../data/sales_models.dart';
import 'free_return_dialog.dart';
import 'history_colors.dart';
import 'sale_return_dialog.dart';

/// Un retour de l'historique (`GET /sales/returns`). Montants en CENTIMES.
class ReturnRecord {
  ReturnRecord.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      number = j['number'] as String,
      creditNoteNumber = j['creditNoteNumber'] as String?,
      saleId = j['saleId'] as String?,
      saleRef =
          (j['saleInvoiceNumber'] as String?) ?? (j['saleNumber'] as String?),
      saleSoldAt = j['saleSoldAt'] == null
          ? null
          : DateTime.parse(j['saleSoldAt'] as String),
      customerName = j['customerName'] as String?,
      userName = j['userName'] as String,
      cash = j['refundMethod'] == 'ESPECES',
      totalTtc = j['totalTtc'] as int,
      reason = j['reason'] as String? ?? '',
      createdAt = DateTime.parse(j['createdAt'] as String),
      revenueAt = DateTime.parse((j['revenueAt'] ?? j['createdAt']) as String),
      cancelledAt = j['cancelledAt'] == null
          ? null
          : DateTime.parse(j['cancelledAt'] as String),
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

  /// Null : retour LIBRE, sans bon.
  final String? saleId;
  final String? saleRef;

  /// Jour de la vente d'origine : un simple renvoi, le retour compte à SON jour.
  final DateTime? saleSoldAt;
  final String? customerName;
  final String userName;

  /// Remboursé en espèces (sinon : déduit de la dette du client).
  final bool cash;
  final int totalTtc;
  final String reason;
  final DateTime createdAt;

  /// Jour où il baisse le CA : celui du retour (2026-12-30).
  final DateTime revenueAt;

  /// Retour annulé par l'admin (2026-12-19) : il ne compte plus.
  final DateTime? cancelledAt;
  final List<({String name, String quantity, int total})> lines;

  String get label => creditNoteNumber ?? number;
  bool get cancelled => cancelledAt != null;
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

/// Réimprime le bon de retour d'une ligne de l'historique.
Future<void> printReturnRecord(
  BuildContext context,
  WidgetRef ref,
  ReturnRecord r,
) async {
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
    if (context.mounted) _say(context, e.userMessage);
  } on Exception {
    if (context.mounted) _say(context, 'Impression impossible sur ce poste.');
  }
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// ANNULER UN RETOUR (ADMIN, décision MEDMEDBEN du 2026-12-19) : le serveur
/// ressort les articles du stock et remet l'argent (caisse ou dette).
Future<void> cancelReturnRecord(
  BuildContext context,
  WidgetRef ref,
  ReturnRecord r,
) async {
  final money = r.cash
      ? 'les ${formatDA(r.totalTtc)} rendus reviennent dans la caisse ouverte'
      : 'la dette du client remonte de ${formatDA(r.totalTtc)}';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Annuler le retour ${r.label} ?'),
      content: Text(
        'Les articles ressortent du stock et $money. '
        'Le retour reste dans l’historique, marqué annulé.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Garder le retour'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Annuler le retour'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(salesApiProvider).cancelReturn(r.id);
    ref
      ..invalidate(returnsHistoryProvider)
      ..invalidate(salesHistoryProvider)
      ..invalidate(currentCashSessionProvider);
    if (context.mounted) _say(context, 'Retour ${r.label} annulé.');
  } on ApiException catch (e) {
    if (context.mounted) _say(context, e.userMessage);
  }
}

/// « Nouveau retour » (ADMIN) depuis l'historique des ventes.
Future<void> newSaleReturn(BuildContext context, WidgetRef ref) async {
  final done = await startSaleReturn(context, ref);
  if (done == null || !context.mounted) return;
  ref.invalidate(returnsHistoryProvider);
  ref.invalidate(salesHistoryProvider);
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

/// Un RETOUR dans l'historique des ventes : une action à part, à SON jour,
/// en ROUGE (sa couleur, 2026-12-30), montant en moins, renvoi vers le bon.
class ReturnTile extends StatelessWidget {
  const ReturnTile({
    super.key,
    required this.r,
    required this.onPrint,
    this.onCancel,
  });

  final ReturnRecord r;
  final VoidCallback onPrint;

  /// ADMIN seulement ; jamais sur un retour déjà annulé.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    // Annulé : gris, il ne compte plus.
    final action = r.cancelled ? HistoryAction.annule : HistoryAction.retour;
    final tone = action.color(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: action.background(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone, width: 1.5),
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
                        r.saleRef == null
                            ? 'RETOUR ${r.label} · sans bon'
                            : 'RETOUR ${r.label} · bon ${r.saleRef}',
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '−${formatDA(r.totalTtc)}',
                      style: AmpereType.bodyStrong.copyWith(
                        color: tone,
                        decoration: r.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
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
                    if (r.saleSoldAt case final at?)
                      'vente du ${formatDate(at)}',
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
                if (r.cancelledAt case final at?)
                  Text(
                    'Annulé le ${formatDateTime(at.toLocal())}',
                    style: AmpereType.meta.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Imprimer le bon de retour',
            onPressed: onPrint,
            icon: const Icon(LucideIcons.printer, size: 18),
          ),
          if (onCancel != null && !r.cancelled)
            IconButton(
              tooltip: 'Annuler le retour',
              onPressed: onCancel,
              icon: Icon(LucideIcons.undo2, size: 18, color: colors.error),
            ),
        ],
      ),
    );
  }
}

/// « Nouveau retour » : retrouver la vente (n° ou client), puis le retour
/// habituel (quantités au plus ce qui reste, remboursement ou dette).
Future<SaleReturn?> startSaleReturn(BuildContext context, WidgetRef ref) async {
  // `false` : « Retour sans bon » choisi dans la recherche.
  final picked = await showDialog<Object>(
    context: context,
    builder: (_) => const _FindSale(),
  );
  if (!context.mounted) return null;
  if (picked == false) return showFreeReturnDialog(context);
  if (picked is! Sale) return null;
  final sale = picked;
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
        // Rien à retrouver : retour libre (2026-12-08).
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(false),
          icon: const Icon(LucideIcons.packageOpen, size: 18),
          label: const Text('Retour sans bon'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}
