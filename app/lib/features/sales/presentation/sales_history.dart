import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/quantity.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../ui/widgets/page_kit.dart';

import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/widgets/screen_state.dart';
import '../../catalog/application/catalog_controller.dart';
import '../application/sales_controller.dart';
import '../data/sales_api.dart';
import '../data/sales_models.dart';
import '../../../ui/widgets/period_filter.dart';
import '../../../ui/navigation.dart';
import '../../../ui/widgets/ampere_controls.dart';
import '../../../ui/widgets/amount_dialog.dart';
import 'contact_card.dart';
import 'edits_history.dart';
import 'history_colors.dart';
import 'returns_history.dart';
import 'return_panel.dart';
import 'sales_screen.dart';

/// Historique des ventes (spec §8, P1 bis n°21d) : retrouver une vente passée,
/// la réimprimer, facturer un ticket après coup, l'annuler (ADMIN). Le vendeur
/// ne voit que SES ventes (le serveur filtre). Les ventes encore en file sur ce
/// poste n'y sont pas : elles ne sont pas définitives (règle 8).
class SalesHistorySection extends ConsumerStatefulWidget {
  const SalesHistorySection({
    required this.margin,
    required this.rights,
    this.initialPeriod,
    super.key,
  });

  final double margin;
  final SalesRights rights;

  /// Période ouverte d'emblée (détail d'un rapport) ; sinon 7 jours.
  final HistoryPeriod? initialPeriod;

  @override
  ConsumerState<SalesHistorySection> createState() =>
      _SalesHistorySectionState();
}

class _SalesHistorySectionState extends ConsumerState<SalesHistorySection> {
  final _search = SearchField();
  String _query = '';
  // Vendeur : le jour même seulement, sans choix de période (le serveur
  // l'impose aussi, décision MEDMEDBEN du 2026-12-19).
  late HistoryPeriod _period = widget.rights.canBrowseHistory
      ? widget.initialPeriod ?? lastDays(7)
      : lastDays(1);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  SalesHistoryFilter get _filter => (q: _query, period: _period);

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(salesHistoryProvider(_filter));
    // Les RETOURS de la période, mêlés aux ventes (en bleu).
    final returns =
        ref.watch(returnsHistoryProvider((q: _query, period: _period))).value ??
        const <ReturnRecord>[];
    // Les MODIFICATIONS de bons, chacune à son jour (2026-12-30).
    final edits =
        ref.watch(editsHistoryProvider(_filter)).value ?? const <EditRecord>[];
    final margin = widget.margin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(margin, 14, margin, 8),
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
                    hintText: 'N° de bon, de facture ou client',
                  ),
                  onSubmitted: (value) => setState(() => _query = value),
                ),
              ),
              if (widget.rights.canBrowseHistory)
                PeriodFilter(
                  value: _period,
                  onChanged: (p) => setState(() => _period = p),
                ),
              if (widget.rights.canReturn) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: HistoryAction.retour.color(context),
                  ),
                  onPressed: () => newSaleReturn(context, ref),
                  icon: const Icon(LucideIcons.undo2, size: 18),
                  label: const Text('Nouveau retour'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: HistoryAction.echange.color(context),
                  ),
                  onPressed: () =>
                      newSaleReturn(context, ref, exchange: true),
                  icon: const Icon(LucideIcons.arrowLeftRight, size: 18),
                  label: const Text('Nouvel échange'),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: history.when(
            loading: () => const AmpereSkeletonList(rows: 6),
            error: (error, _) => ScreenStateView(
              status: error is ApiException && error.isOffline
                  ? ScreenStatus.offline
                  : ScreenStatus.error,
              message: error is ApiException ? error.userMessage : '$error',
              onRetry: () => ref.invalidate(salesHistoryProvider(_filter)),
            ),
            data: (page) => page.data.isEmpty && returns.isEmpty && edits.isEmpty
                ? ScreenStateView(
                    status: ScreenStatus.empty,
                    title: 'Aucune vente',
                    message: _query.isEmpty
                        ? 'Aucune vente sur cette période.'
                        : 'Aucune vente ne correspond à « $_query ».',
                  )
                : ListView(
                    padding: withNavBar(
                      context,
                      EdgeInsets.fromLTRB(margin, 0, margin, 24),
                    ),
                    children: [
                      if (page.meta.total > page.data.length)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            '${page.data.length} ventes les plus récentes sur '
                            '${page.meta.total} — affinez la période ou la '
                            'recherche.',
                          ),
                        ),
                      _summary(page),
                      const SizedBox(height: 14),
                      const HistoryLegend(),
                      const SizedBox(height: 10),
                      // Ventes, retours ET modifications, chacun à SON jour
                      // (2026-12-30), le plus récent d'abord.
                      for (final (day, items) in _byDay(
                        page.data,
                        returns,
                        edits,
                      )) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                          child: Text(
                            day,
                            style: AmpereType.label.copyWith(
                              color: AmpereColors.of(context).ink3,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        for (final item in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: switch (item) {
                              final Sale sale => _SaleTile(
                                sale: sale,
                                profit: widget.rights.canSeeProfit
                                    ? sale.profitHt
                                    : null,
                                seller:
                                    widget.rights.canSeeAllCash &&
                                        sale.sellerName.isNotEmpty
                                    ? sale.sellerName
                                    : null,
                                onTap: () => showSaleDetail(
                                  context,
                                  sale: sale,
                                  rights: widget.rights,
                                ),
                              ),
                              final ReturnRecord r => ReturnTile(
                                r: r,
                                onPrint: () =>
                                    printReturnRecord(context, ref, r),
                                // Annuler un retour : ADMIN (2026-12-19).
                                onCancel: widget.rights.canReturn
                                    ? () => cancelReturnRecord(context, ref, r)
                                    : null,
                              ),
                              final EditRecord e => EditTile(
                                e: e,
                                onOpen: () => _openSale(page.data, e.saleId),
                              ),
                              _ => const SizedBox.shrink(),
                            },
                          ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

extension on _SalesHistorySectionState {
  /// Ouvre le bon d'une modification : celui de la page, sinon relu.
  Future<void> _openSale(List<Sale> page, String saleId) async {
    final found = page.where((s) => s.id == saleId).firstOrNull;
    final Sale sale;
    try {
      sale = found ?? await ref.read(salesApiProvider).sale(saleId);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
      return;
    }
    if (!mounted) return;
    await showSaleDetail(context, sale: sale, rights: widget.rights);
  }

  /// Chiffres de la période : ceux du RAPPORT des ventes (même calcul
  /// serveur) — chaque vente, retour et modification à SON jour.
  Widget _summary(SalePage page) {
    final colors = AmpereColors.of(context);
    final s = page.summary;
    if (s == null) return const SizedBox.shrink();
    return SummaryStrip(
      items: [
        ('Ventes', '${s.count}', colors.accentHi),
        ('Chiffre d’affaires', formatDA(s.revenueTtc), colors.ok),
        if (s.returnsTtc > 0)
          ('Retours', '−${formatDA(s.returnsTtc)}', colors.error),
        if (s.cancelledCount > 0)
          ('Annulées', '${s.cancelledCount}', colors.error),
        if (s.remainingAmount > 0)
          ('Reste à encaisser', formatDA(s.remainingAmount), colors.warn),
        if (widget.rights.canSeeProfit)
          if (s.marginHt case final m?)
            ('Marge', formatDA(m), m >= 0 ? colors.ok : colors.error),
      ],
    );
  }
}

/// « AUJOURD'HUI », « HIER » ou la date : ventes et retours d'un même jour
/// ensemble, le plus récent d'abord.
List<(String, List<Object>)> _byDay(
  List<Sale> sales,
  List<ReturnRecord> returns,
  List<EditRecord> edits,
) {
  final now = DateTime.now();
  String label(DateTime at) {
    final d = DateUtils.dateOnly(at.toLocal());
    final today = DateUtils.dateOnly(now);
    if (d == today) return 'AUJOURD’HUI';
    if (d == today.subtract(const Duration(days: 1))) return 'HIER';
    return formatDate(d);
  }

  final items = <(DateTime, Object)>[
    // La vente d'un ÉCHANGE est montrée dans la ligne de l'échange.
    for (final s in sales)
      if (s.exchangeReturnId == null) (s.soldAt, s),
    for (final r in returns) (r.revenueAt, r),
    for (final e in edits) (e.createdAt, e),
  ]..sort((a, b) => b.$1.compareTo(a.$1));
  final groups = <(String, List<Object>)>[];
  for (final (at, item) in items) {
    final day = label(at);
    if (groups.isEmpty || groups.last.$1 != day) groups.add((day, []));
    groups.last.$2.add(item);
  }
  return groups;
}

/// Une vente en mini-ticket : nature (ticket, facture, annulée) en couleur,
/// heure, client, montant et état du paiement.
class _SaleTile extends StatelessWidget {
  const _SaleTile({
    required this.sale,
    required this.onTap,
    this.seller,
    this.profit,
  });

  final Sale sale;
  final String? seller;

  /// Profit de la vente ; `null` : inconnu ou non autorisé.
  final int? profit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    final cancelled = sale.status == 'ANNULEE';
    final invoice = sale.invoiceNumber != null || sale.type == 'FACTURE';
    // La vente garde SON montant du jour : retours et modifications faits
    // ensuite sont des lignes à part, à leur propre jour (2026-12-30).
    final amount = sale.originalTotalTtc ?? sale.totalTtc;
    final (IconData icon, Color tone, String state) = cancelled
        ? (LucideIcons.ban, colors.error, 'Annulée')
        : sale.remainingAmount > 0
        ? (
            invoice ? LucideIcons.fileText : LucideIcons.receipt,
            colors.warn,
            'Reste ${formatDA(sale.remainingAmount)}',
          )
        : (
            invoice ? LucideIcons.fileText : LucideIcons.receipt,
            colors.ok,
            'Payée',
          );
    final action = cancelled ? HistoryAction.annule : HistoryAction.vente;
    final border = action.color(context);
    return Material(
      color: cancelled ? colors.surface : action.background(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: tone),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            saleTitle(sale),
                            overflow: TextOverflow.ellipsis,
                            style: AmpereType.rowTitle.copyWith(
                              color: colors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: invoice ? colors.accentBg : colors.surface3,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            invoice ? 'Facture' : 'Bon',
                            style: AmpereType.label.copyWith(
                              color: invoice ? colors.accentHi : colors.ink2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        formatTime(sale.soldAt),
                        sale.customerName ?? 'Client de passage',
                        ?seller,
                        if (sale.editCount > 0)
                          sale.editCount == 1
                              ? 'modifié ensuite'
                              : 'modifié ${sale.editCount} fois ensuite',
                        if (sale.returnedTtc > 0) 'retour fait ensuite',
                        if (sale.discountTotal > 0)
                          'remise ${formatDA(sale.discountTotal)}',
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.meta.copyWith(color: colors.ink2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDA(amount),
                    style: AmpereType.bodyStrong.copyWith(
                      color: cancelled ? colors.ink3 : colors.ink,
                      fontFeatures: AmpereType.tabular,
                      decoration: cancelled ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(state, style: AmpereType.label.copyWith(color: tone)),
                  if (profit case final p? when !cancelled)
                    Text(
                      'profit ${formatDA(p)}',
                      style: AmpereType.meta.copyWith(
                        color: p >= 0 ? colors.ok : colors.error,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// « FA-2026-000012 (TK-2026-000042) » pour une vente facturée, sinon le
/// numéro du ticket.
String saleTitle(Sale sale) => sale.invoiceNumber == null
    ? sale.number
    : '${sale.invoiceNumber} (${sale.number})';

/// Détail d'une vente : lignes, totaux, et les gestes permis.
Future<void> showSaleDetail(
  BuildContext context, {
  required Sale sale,
  required SalesRights rights,
}) => showDialog<void>(
  context: context,
  builder: (context) => _SaleDetailDialog(sale: sale, rights: rights),
);

class _SaleDetailDialog extends ConsumerStatefulWidget {
  const _SaleDetailDialog({required this.sale, required this.rights});

  final Sale sale;
  final SalesRights rights;

  @override
  ConsumerState<_SaleDetailDialog> createState() => _SaleDetailDialogState();
}

class _SaleDetailDialogState extends ConsumerState<_SaleDetailDialog> {
  late Sale _sale = widget.sale;
  late Future<List<SaleReturn>> _returns = ref
      .read(salesApiProvider)
      .saleReturns(widget.sale.id);
  // Règlements faits sur ce bon après la vente (son propre historique).
  late Future<List<Map<String, dynamic>>> _payments = ref
      .read(salesApiProvider)
      .salePayments(widget.sale.id);
  // Des articles déjà revenus : la vente ne se facture ni ne s'annule plus
  // (miroir des gardes serveur).
  bool _hasReturns = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _watchReturns();
  }

  void _watchReturns() => _returns.then((r) {
    // Un retour annulé (2026-12-19) ne compte plus.
    if (mounted) {
      setState(() => _hasReturns = r.any((x) => x.cancelledAt == null));
    }
  }, onError: (_) {});

  /// Retour ou échange sur ce bon (panneau unique, 2026-12-30), puis vente
  /// et retours relus.
  Future<void> _returnItems({bool exchange = false}) async {
    final result = await showReturnPanel(
      context,
      sale: _sale,
      exchange: exchange,
    );
    if (result == null || !mounted) return;
    final done = result.saleReturn;
    ref.invalidate(returnsHistoryProvider);
    final api = ref.read(salesApiProvider);
    final fresh = await api.sale(_sale.id).catchError((_) => _sale);
    if (!mounted) return;
    setState(() {
      _sale = fresh;
      _returns = api.saleReturns(_sale.id);
    });
    _watchReturns();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.exchangeSale == null
              ? 'Retour ${done.creditNoteNumber ?? done.number} enregistré — '
                    '${formatDA(done.totalTtc)}'
              : result.differenceTtc >= 0
              ? 'Échange ${done.number} enregistré — le client paie '
                    '${formatDA(result.differenceTtc)}'
              : 'Échange ${done.number} enregistré — '
                    '${formatDA(-result.differenceTtc)} rendus au client',
        ),
        action: SnackBarAction(
          label: 'Imprimer le bon',
          onPressed: () => ref.read(salesActionsProvider).printReturn(done),
        ),
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Impression impossible sur ce poste.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// CORRIGER L'ENCAISSÉ (ADMIN, décision MEDMEDBEN du 2026-12-19) : à toute
  /// date, même avec des retours ; 0 = le client n'a rien versé. L'écart
  /// passe par la caisse ouverte, le reste devient une dette.
  Future<void> _correctPaid() async {
    final amount = await askAmount(
      context,
      title: 'Corriger l’encaissé de ${_sale.invoiceNumber ?? _sale.number}',
      label: 'Argent réellement versé à la vente',
      confirm: 'Corriger',
      help:
          'Enregistré : ${formatDA(_sale.paidAmount)} sur '
          '${formatDA(_sale.totalTtc)}. 0 = rien versé. L’écart passe par la '
          'caisse ouverte ; le reste devient une dette.',
      initial: _sale.paidAmount,
    );
    if (amount == null || amount == _sale.paidAmount || !mounted) return;
    await _run(() async {
      final fresh = await ref
          .read(salesApiProvider)
          .correctPaid(_sale.id, amount);
      ref
        ..invalidate(salesHistoryProvider)
        ..invalidate(currentCashSessionProvider);
      if (mounted) {
        setState(() {
          _sale = fresh;
          _payments = ref.read(salesApiProvider).salePayments(_sale.id);
        });
      }
    });
  }

  /// ANNULER UN RETOUR de ce bon (ADMIN, 2026-12-19).
  Future<void> _cancelReturn(SaleReturn r) async {
    if (!await showAmpereConfirmDialog(
      context,
      title: 'Annuler le retour ${r.creditNoteNumber ?? r.number} ?',
      body:
          'Les articles ressortent du stock et '
          '${r.refundMethod == 'ESPECES' ? 'les ${formatDA(r.totalTtc)} rendus reviennent dans la caisse ouverte' : 'la dette remonte de ${formatDA(r.totalTtc)}'}. '
          'Le retour reste dans l’historique, marqué annulé.',
      confirmLabel: 'Annuler le retour',
    )) {
      return;
    }
    await _run(() async {
      final api = ref.read(salesApiProvider);
      await api.cancelReturn(r.id);
      final fresh = await api.sale(_sale.id);
      ref
        ..invalidate(salesHistoryProvider)
        ..invalidate(returnsHistoryProvider)
        ..invalidate(currentCashSessionProvider);
      if (mounted) {
        setState(() {
          _sale = fresh;
          _returns = api.saleReturns(_sale.id);
          _payments = api.salePayments(_sale.id);
        });
        _watchReturns();
      }
    });
  }

  /// Régler le reste dû du bon — client ou client de passage.
  Future<void> _settle() async {
    final amount = await askAmount(
      context,
      title: 'Régler ${_sale.invoiceNumber ?? _sale.number}',
      label: 'Montant reçu',
      confirm: 'Encaisser',
      help: 'Reste dû : ${formatDA(_sale.remainingAmount)}',
      initial: _sale.remainingAmount,
    );
    if (amount == null || amount <= 0 || !mounted) return;
    if (amount > _sale.remainingAmount) {
      setState(
        () => _error =
            'Au plus le reste dû (${formatDA(_sale.remainingAmount)}).',
      );
      return;
    }
    await _run(() async {
      await ref.read(salesActionsProvider).paySale(_sale, amount);
      final fresh = await ref.read(salesApiProvider).sale(_sale.id);
      if (mounted) {
        setState(() {
          _sale = fresh;
          _payments = ref.read(salesApiProvider).salePayments(_sale.id);
        });
      }
    });
  }

  Future<void> _edit() async {
    final cart = ref.read(cartProvider);
    if (!cart.isEmpty &&
        !await showAmpereConfirmDialog(
          context,
          title: 'Remplacer le panier ?',
          body:
              'Le panier contient une vente en cours : il sera remplacé par '
              'les lignes de ${_sale.number}.',
          confirmLabel: 'Remplacer',
        )) {
      return;
    }
    await _run(() async {
      await ref.read(salesActionsProvider).startEdit(_sale);
      if (!mounted) return;
      Navigator.of(context).pop();
      goToDestination(ref, 'Vente');
    });
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Annuler ${_sale.number} ?'),
        content: const Text(
          'Les articles reviennent en stock et les espèces encaissées sortent '
          'de la caisse. La vente reste dans l’historique, marquée annulée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Garder la vente'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Annuler la vente'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final cancelled = await ref.read(salesActionsProvider).cancel(_sale.id);
      if (mounted) setState(() => _sale = cancelled);
    });
  }

  /// SUPPRESSION du bon (ADMIN, toute date, 2026-12-08) : stock, argent et
  /// dette contre-passés ; il quitte l'historique et les chiffres.
  Future<void> _delete() async {
    final ok = await showAmpereConfirmDialog(
      context,
      title: 'Supprimer ${saleTitle(_sale)} ?',
      body:
          'Les articles encore chez le client reviennent en stock, l’argent '
          'encore gardé sort de la caisse (rendu au client), la dette éventuelle '
          'disparaît. Le bon quitte l’historique et le chiffre d’affaires de '
          'son jour est recalculé. Le journal d’audit en garde la trace.',
      confirmLabel: 'Supprimer le bon',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      final refunded = await ref
          .read(salesActionsProvider)
          .deleteSale(_sale.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            refunded > 0
                ? 'Bon supprimé — ${formatDA(refunded)} à rendre au client.'
                : 'Bon supprimé.',
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final sale = _sale;
    final cancelled = sale.status == 'ANNULEE';
    final products = {
      for (final p
          in ref.watch(activeProductsProvider).value ?? const <Never>[])
        p.id: p,
    };
    final actions = ref.read(salesActionsProvider);
    final colors = AmpereColors.of(context);
    return AlertDialog(
      title: Text(saleTitle(sale)),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                [
                  formatDateTime(sale.soldAt),
                  sale.customerName ?? 'Client de passage',
                  if (sale.sellerName.isNotEmpty) 'vendeur ${sale.sellerName}',
                ].join(' · '),
              ),
              if (cancelled)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Annulée${sale.cancelledAt == null ? '' : ' le ${formatDateTime(sale.cancelledAt!)}'}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (!cancelled)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    [
                      if (sale.editedAt case final at?)
                        'Modifié le ${formatDateTime(at.toLocal())}',
                      if (widget.rights.canEditSale(sale))
                        'modifiable'
                      else
                        'bon définitif',
                    ].join(' · '),
                    style: AmpereType.meta.copyWith(
                      color: widget.rights.canEditSale(sale)
                          ? AmpereColors.of(context).warn
                          : AmpereColors.of(context).ink3,
                    ),
                  ),
                ),
              const Divider(height: 20),
              for (final line in sale.lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${products[line.productId]?.name ?? 'Produit retiré du catalogue'}'
                          ' × ${formatQuantity(line.quantity)}'
                          ' à ${formatDA(line.unitPriceHt)}'
                          '${line.tariffPriceHt != null && line.tariffPriceHt != line.unitPriceHt ? ' (prix modifié, tarif ${formatDA(line.tariffPriceHt!)})' : ''}'
                          '${line.discountAmount > 0 ? ' · remise ${formatDA(line.discountAmount)}' : ''}',
                        ),
                      ),
                      Text(formatDA(line.lineTotalTtc)),
                    ],
                  ),
                ),
              const Divider(height: 20),
              // Vente d'avant le retrait de la TVA (2026-10-05) : ventilée.
              if (sale.totalTax > 0) ...[
                Text('Total HT : ${formatDA(sale.totalHt)}'),
                Text('TVA : ${formatDA(sale.totalTax)}'),
              ],
              Text(
                '${sale.totalTax > 0 ? 'Total TTC' : 'Total'} : '
                '${formatDA(sale.totalTtc)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text('Encaissé à la vente : ${formatDA(sale.paidAmount)}'),
              if (sale.returnedTtc > 0)
                Text(
                  'Retourné : −${formatDA(sale.returnedTtc)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AmpereColors.of(context).error,
                  ),
                ),
              if (!cancelled && sale.remainingAmount > 0)
                Text(
                  'Reste dû : ${formatDA(sale.remainingAmount)}'
                  '${sale.dueDate == null ? '' : ' · échéance ${formatDate(sale.dueDate!)}'}',
                ),
              if (sale.discountAmount > 0)
                Text('Remise sur facture : ${formatDA(sale.discountAmount)}'),
              // Profit (net − coût figé à la vente), admin et vendeur.
              if (widget.rights.canSeeProfit)
                if (sale.profitHt case final profit?)
                  Text(
                    'Profit : ${formatDA(profit)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: profit >= 0
                          ? AmpereColors.of(context).ok
                          : AmpereColors.of(context).error,
                    ),
                  ),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _payments,
                builder: (context, snapshot) {
                  final rows = snapshot.data ?? const [];
                  if (rows.isEmpty) return const SizedBox.shrink();
                  final colors = AmpereColors.of(context);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 20),
                      const Text(
                        'Règlements du bon',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      for (final p in rows)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${formatDateTime(DateTime.parse(p['paidAt'] as String).toLocal())}'
                                  ' · ${p['userName']}'
                                  '${p['fromReturn'] == true ? ' · avoir de retour' : ''}',
                                ),
                              ),
                              Text(
                                '${(p['amount'] as int) >= 0 ? '+' : ''}'
                                '${formatDA(p['amount'] as int)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: (p['amount'] as int) >= 0
                                      ? colors.ok
                                      : colors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              FutureBuilder<List<SaleReturn>>(
                future: _returns,
                builder: (context, snapshot) {
                  final returns = snapshot.data ?? const <SaleReturn>[];
                  if (returns.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 20),
                      const Text('Retours'),
                      for (final r in returns)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${r.creditNoteNumber ?? r.number} · '
                                '${formatDateTime(r.createdAt)} · '
                                '${formatDA(r.totalTtc)} · '
                                '${r.refundMethod == 'ESPECES' ? 'remboursé' : 'déduit de la dette'}'
                                '${r.cancelledAt == null ? '' : ' · ANNULÉ'}',
                                style: r.cancelledAt == null
                                    ? null
                                    : TextStyle(
                                        color: AmpereColors.of(context).ink3,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                              ),
                            ),
                            if (widget.rights.canReturn &&
                                r.cancelledAt == null)
                              IconButton(
                                tooltip: 'Annuler ce retour',
                                icon: Icon(
                                  LucideIcons.undo2,
                                  size: 18,
                                  color: AmpereColors.of(context).error,
                                ),
                                onPressed: _busy
                                    ? null
                                    : () => _cancelReturn(r),
                              ),
                            IconButton(
                              tooltip: 'Imprimer l’avoir',
                              icon: const Icon(Icons.print_outlined, size: 18),
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                      () => ref
                                          .read(salesActionsProvider)
                                          .printReturn(r),
                                    ),
                            ),
                          ],
                        ),
                    ],
                  );
                },
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        // Gestes en COULEUR (demande du 2026-12-07) : bleu retour, rouge
        // annulation, orange modification, vert impression.
        if (widget.rights.canReturn && !cancelled)
          _ColoredAction(
            color: HistoryAction.retour.color(context),
            icon: LucideIcons.undo2,
            label: 'Retour d’articles',
            onPressed: _busy ? null : _returnItems,
          ),
        if (widget.rights.canReturn && !cancelled)
          _ColoredAction(
            color: HistoryAction.echange.color(context),
            icon: LucideIcons.arrowLeftRight,
            label: 'Échange',
            onPressed: _busy ? null : () => _returnItems(exchange: true),
          ),
        // Miroir des gardes serveur : annulation ADMIN + sale.cancel ; une
        // vente facturée ne s'annule pas (elle passe par un avoir).
        if (widget.rights.canCancelSales &&
            !cancelled &&
            !_hasReturns &&
            sale.invoiceNumber == null)
          _ColoredAction(
            color: colors.error,
            icon: LucideIcons.ban,
            label: 'Annuler la vente',
            onPressed: _busy ? null : _cancel,
          ),
        // Régler le reste dû (client ou passager, 2026-12-07).
        if (widget.rights.canSell && !cancelled && sale.remainingAmount > 0)
          _ColoredAction(
            color: colors.ok,
            icon: LucideIcons.handCoins,
            label: 'Régler ${formatDA(sale.remainingAmount)}',
            onPressed: _busy ? null : _settle,
          ),
        // Modification du bon : 3 jours pour le vendeur (2026-12-07), toute
        // date pour l'admin (2026-12-19).
        if (widget.rights.canSell &&
            widget.rights.canEditSale(sale) &&
            !_hasReturns)
          _ColoredAction(
            color: colors.warn,
            icon: LucideIcons.pencilLine,
            label: 'Modifier le bon',
            onPressed: _busy ? null : _edit,
          ),
        // Corriger l'argent versé : qui vend, toute date, même avec retours.
        if (widget.rights.canReturn && !cancelled)
          _ColoredAction(
            color: colors.warn,
            icon: LucideIcons.banknote,
            label: 'Corriger l’encaissé',
            onPressed: _busy ? null : _correctPaid,
          ),
        if (widget.rights.canCancelSales)
          _ColoredAction(
            color: colors.error,
            icon: LucideIcons.trash2,
            label: 'Supprimer le bon',
            onPressed: _busy ? null : _delete,
          ),
        _ColoredAction(
          color: colors.accent,
          icon: LucideIcons.printer,
          label: sale.invoiceNumber == null
              ? 'Réimprimer le bon'
              : 'Réimprimer la facture',
          onPressed: _busy
              ? null
              : () => _run(() => actions.printDocument(sale)),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

/// Bouton d'action teinté de sa couleur de sens (fond pâle, texte et icône
/// colorés) : on comprend le geste avant de lire.
class _ColoredAction extends StatelessWidget {
  const _ColoredAction({
    required this.color,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: color.withValues(alpha: 0.14),
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.5)),
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
    label: Text(label),
  );
}
