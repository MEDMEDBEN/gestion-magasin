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
import 'history_colors.dart';
import 'return_panel.dart';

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
      ],
      exchangeSaleRef = j['exchangeSaleNumber'] as String?,
      exchangeTotalTtc = j['exchangeTotalTtc'] as int? ?? 0,
      exchangeLines = [
        for (final l in (j['exchangeLines'] as List?) ?? const [])
          (
            name: (l as Map)['productName'] as String,
            quantity: l['quantityDelta'] as String,
            total: l['amountTtcDelta'] as int,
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

  /// ÉCHANGE (2026-12-30) : la vente des articles pris, son total, ses lignes.
  final String? exchangeSaleRef;
  final int exchangeTotalTtc;
  final List<({String name, String quantity, int total})> exchangeLines;
  bool get isExchange => exchangeSaleRef != null;

  /// Pris − rendu : positif, le client a payé ; négatif, on lui a rendu.
  int get differenceTtc => exchangeTotalTtc - totalTtc;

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
        'Le retour reste dans l’historique, marqué annulé.'
        '${r.isExchange ? ' La vente des articles pris (bon ${r.exchangeSaleRef}) reste : annulez-la à part si besoin.' : ''}',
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

/// « Nouveau retour » / « Nouvel échange » depuis l'historique des ventes :
/// le panneau unique (2026-12-30), puis l'historique relu.
Future<void> newSaleReturn(
  BuildContext context,
  WidgetRef ref, {
  bool exchange = false,
}) async {
  await openReturnPanel(context, ref, exchange: exchange);
  ref
    ..invalidate(returnsHistoryProvider)
    ..invalidate(salesHistoryProvider);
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
    final action = r.cancelled
        ? HistoryAction.annule
        : r.isExchange
        ? HistoryAction.echange
        : HistoryAction.retour;
    String qty(String q) => q.replaceFirst(RegExp(r'\.?0+$'), '');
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
                        '${r.isExchange ? 'ÉCHANGE' : 'RETOUR'} ${r.label} · '
                        '${r.saleRef == null ? 'sans bon' : 'bon ${r.saleRef}'}',
                        overflow: TextOverflow.ellipsis,
                        style: AmpereType.bodyStrong.copyWith(
                          color: colors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      r.isExchange
                          ? (r.differenceTtc >= 0
                                ? '+${formatDA(r.differenceTtc)}'
                                : '−${formatDA(-r.differenceTtc)}')
                          : '−${formatDA(r.totalTtc)}',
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
                    if (!r.isExchange)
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
                    '${r.isExchange ? 'Rendu −' : ''}${qty(l.quantity)} × '
                    '${l.name} — ${formatDA(l.total)}',
                    style: AmpereType.meta.copyWith(color: colors.ink2),
                  ),
                for (final l in r.exchangeLines)
                  Text(
                    'Pris +${qty(l.quantity)} × ${l.name} — '
                    '${formatDA(l.total)}',
                    style: AmpereType.meta.copyWith(color: colors.ink2),
                  ),
                if (r.isExchange)
                  Text(
                    r.differenceTtc >= 0
                        ? 'Le client a payé ${formatDA(r.differenceTtc)} · '
                              'nouveau bon ${r.exchangeSaleRef}'
                        : 'Rendu au client ${formatDA(-r.differenceTtc)} · '
                              'nouveau bon ${r.exchangeSaleRef}',
                    style: AmpereType.meta.copyWith(color: colors.ink3),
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
            tooltip: r.isExchange
                ? 'Imprimer le bon d’échange'
                : 'Imprimer le bon de retour',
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
