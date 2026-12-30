import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/providers.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../application/sales_controller.dart';
import 'history_colors.dart';

/// Une MODIFICATION de bon (`GET /sales/edits`, décision MEDMEDBEN du
/// 2026-12-30) : une action à part, à son propre jour, avec un renvoi vers le
/// bon d'origine. Montants en CENTIMES, signés.
class EditRecord {
  EditRecord.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      saleId = j['saleId'] as String,
      saleRef =
          (j['saleInvoiceNumber'] as String?) ?? (j['saleNumber'] as String),
      saleSoldAt = DateTime.parse(j['saleSoldAt'] as String),
      customerName = j['customerName'] as String?,
      userName = j['userName'] as String,
      kind = j['kind'] as String,
      totalTtcDelta = j['totalTtcDelta'] as int,
      cashDelta = j['cashDelta'] as int? ?? 0,
      createdAt = DateTime.parse(j['createdAt'] as String),
      lines = [
        for (final l in j['lines'] as List)
          (
            name: (l as Map)['productName'] as String,
            quantity: l['quantityDelta'] as String,
            total: l['amountTtcDelta'] as int,
          ),
      ];

  final String id;
  final String saleId;
  final String saleRef;
  final DateTime saleSoldAt;
  final String? customerName;
  final String userName;

  /// AJOUT, ECHANGE, RETRAIT ou PRIX.
  final String kind;
  final int totalTtcDelta;
  final int cashDelta;
  final DateTime createdAt;
  final List<({String name, String quantity, int total})> lines;

  HistoryAction get action => switch (kind) {
    'AJOUT' => HistoryAction.ajout,
    'ECHANGE' => HistoryAction.echange,
    'RETRAIT' => HistoryAction.retrait,
    _ => HistoryAction.prix,
  };
}

/// Modifications de la période : relues avec l'historique des ventes (même
/// filtre), donc rafraîchies avec lui.
final editsHistoryProvider = FutureProvider.autoDispose
    .family<List<EditRecord>, SalesHistoryFilter>((ref, f) async {
      ref.watch(currentUserIdProvider);
      await ref.watch(salesHistoryProvider(f).future);
      final dio = ref.watch(dioClientProvider).dio;
      return guardApi(() async {
        final res = await dio.get<List<dynamic>>(
          '/sales/edits',
          queryParameters: {
            if (f.q.trim().isNotEmpty) 'q': f.q.trim(),
            'from': ?f.period.from,
            'to': ?f.period.to,
          },
        );
        return [
          for (final r in res.data!)
            EditRecord.fromJson(r as Map<String, dynamic>),
        ];
      });
    });

String _signed(int cents) =>
    cents >= 0 ? '+${formatDA(cents)}' : '−${formatDA(-cents)}';

String _qty(String q) => q.replaceFirst(RegExp(r'\.?0+$'), '');

/// Une modification dans l'historique : sa couleur, l'écart du jour, les
/// articles en plus ou en moins, et le renvoi vers le bon d'origine.
class EditTile extends StatelessWidget {
  const EditTile({super.key, required this.e, required this.onOpen});

  final EditRecord e;

  /// Ouvre le bon d'origine.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final tone = e.action.color(context);
    return Material(
      color: e.action.background(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tone, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  switch (e.action) {
                    HistoryAction.echange => LucideIcons.arrowLeftRight,
                    HistoryAction.ajout => LucideIcons.packagePlus,
                    HistoryAction.retrait => LucideIcons.packageMinus,
                    _ => LucideIcons.pencil,
                  },
                  size: 20,
                  color: tone,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.action.label.toUpperCase()} · bon ${e.saleRef}',
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.rowTitle.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        formatTime(e.createdAt),
                        e.customerName ?? 'Client de passage',
                        e.userName,
                        'vente du ${formatDate(e.saleSoldAt.toLocal())}',
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.meta.copyWith(color: colors.ink2),
                    ),
                    const SizedBox(height: 6),
                    for (final l in e.lines)
                      Text(
                        '${l.quantity.startsWith('-') ? '−${_qty(l.quantity.substring(1))}' : '+${_qty(l.quantity)}'}'
                        ' × ${l.name} — ${_signed(l.total)}',
                        style: AmpereType.meta.copyWith(color: colors.ink2),
                      ),
                    if (e.cashDelta != 0)
                      Text(
                        e.cashDelta > 0
                            ? 'Encaissé ${formatDA(e.cashDelta)}'
                            : 'Rendu au client ${formatDA(-e.cashDelta)}',
                        style: AmpereType.meta.copyWith(color: colors.ink3),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _signed(e.totalTtcDelta),
                style: AmpereType.bodyStrong.copyWith(
                  color: tone,
                  fontFeatures: AmpereType.tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
