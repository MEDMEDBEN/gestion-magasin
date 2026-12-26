import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../data/site_api.dart';
import '../data/site_shop_api.dart';
import 'site_appearance_card.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

Widget _card({required Widget child, EdgeInsets? padding}) => Container(
  margin: const EdgeInsets.only(bottom: 14),
  padding: padding ?? const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: SiteColors.line),
  ),
  child: child,
);

Widget _title(String text, [String? sub]) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text, style: siteDisplay.copyWith(fontSize: 17)),
      if (sub != null)
        Text(
          sub,
          style: const TextStyle(color: SiteColors.mid, fontSize: 12.5),
        ),
    ],
  ),
);

// ─── Vitrine : ordre de la boutique et Tendances ─────────────────────────

class SiteShowcaseTab extends ConsumerStatefulWidget {
  const SiteShowcaseTab({super.key, required this.margin});
  final double margin;

  @override
  ConsumerState<SiteShowcaseTab> createState() => _SiteShowcaseTabState();
}

class _SiteShowcaseTabState extends ConsumerState<SiteShowcaseTab> {
  List<SitePublication>? _order;
  List<String>? _trending;

  /// Ordre sur le site : manual, random (à chaque visite), newest.
  String? _shopOrder;
  bool? _grouped;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final api = ref.read(siteShopApiProvider);
      await api.reorder([for (final p in _order!) p.id]);
      await api.saveSettings({
        'trendingIds': _trending,
        'shopOrder': _shopOrder,
        'shopGrouped': _grouped,
      });
      ref.invalidate(sitePublicationsProvider);
      ref.invalidate(siteSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vitrine enregistrée : le site suit.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pubs = ref.watch(sitePublicationsProvider).value;
    final settings = ref.watch(siteSettingsProvider).value;
    if (pubs == null || settings == null) {
      return const Center(
        child: CircularProgressIndicator(color: SiteColors.sage),
      );
    }
    _order ??= [
      for (final p in pubs)
        if (p.status == SiteStatus.published) p,
    ];
    _trending ??= [for (final id in settings['trendingIds'] as List) '$id'];
    _shopOrder ??= settings['shopOrder'] as String? ?? 'manual';
    _grouped ??= settings['shopGrouped'] as bool? ?? false;
    final order = _order!;
    final trending = _trending!;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Ordre sur le site :',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              for (final (code, label) in const [
                ('manual', 'Mon ordre'),
                ('random', 'Aléatoire à chaque visite'),
                ('newest', 'Plus récentes d’abord'),
              ])
                ChoiceChip(
                  label: Text(label),
                  showCheckmark: false,
                  selected: _shopOrder == code,
                  onSelected: (_) => setState(() => _shopOrder = code),
                ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: const Icon(LucideIcons.layers, size: 16),
                label: const Text('Groupée par catégorie'),
                selected: _grouped!,
                onSelected: (v) => setState(() => _grouped = v),
              ),
              if (_shopOrder == 'manual')
                TextButton.icon(
                  onPressed: order.length < 2
                      ? null
                      : () => setState(() => order.shuffle()),
                  icon: const Icon(LucideIcons.shuffle, size: 17),
                  label: const Text('Mélanger une fois'),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Glissez pour « Mon ordre » ; l’étoile met un produit dans '
                  '« Tendances » à l’accueil.',
                  style: TextStyle(color: SiteColors.mid),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(LucideIcons.check, size: 18),
                label: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
        Expanded(
          child: order.isEmpty
              ? const SiteEmpty(
                  icon: LucideIcons.layoutGrid,
                  title: 'Aucune fiche publiée',
                  message: 'Publiez des fiches pour composer la vitrine.',
                )
              : ReorderableListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    widget.margin,
                    4,
                    widget.margin,
                    32,
                  ),
                  itemCount: order.length,
                  onReorderItem: (from, to) => setState(() {
                    final item = order.removeAt(from);
                    order.insert(to, item);
                  }),
                  itemBuilder: (context, i) {
                    final p = order[i];
                    final star = trending.contains(p.id);
                    return Container(
                      key: ValueKey(p.id),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: SitePhoto(
                              imageId: p.imageIds.isEmpty
                                  ? null
                                  : p.imageIds.first,
                            ),
                          ),
                        ),
                        title: Text(
                          '${i + 1}. ${p.title}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(p.category ?? 'Sans catégorie'),
                        trailing: Padding(
                          padding: const EdgeInsets.only(right: 28),
                          child: IconButton(
                            tooltip: star
                                ? 'Retirer des Tendances'
                                : 'Mettre en Tendances',
                            onPressed: () => setState(
                              () => star
                                  ? trending.remove(p.id)
                                  : trending.add(p.id),
                            ),
                            icon: Icon(
                              LucideIcons.star,
                              color: star ? SiteColors.gold : SiteColors.line,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ─── Indicateurs ─────────────────────────────────────────────────────────

class SiteStatsTab extends ConsumerWidget {
  const SiteStatsTab({super.key, required this.margin});
  final double margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(siteStatsDaysProvider);
    final data = ref.watch(siteStatsProvider);
    String pct(Object? v) => '${(((v as num?) ?? 0) * 100).round()} %';
    Widget kpi(String label, String value, IconData icon, Color tone) =>
        Container(
          width: 170,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: tone, size: 20),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: siteDisplay.copyWith(fontSize: 22)),
              ),
              Text(
                label,
                style: const TextStyle(color: SiteColors.mid, fontSize: 12.5),
              ),
            ],
          ),
        );
    Widget table(
      String title,
      List<dynamic> rows,
      String Function(Map) left,
      String Function(Map) right,
    ) => _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(title),
          if (rows.isEmpty)
            const Text(
              'Pas encore de données.',
              style: TextStyle(color: SiteColors.mid),
            ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(child: Text(left(r as Map))),
                  Text(
                    right(r),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: SiteColors.sageDeep,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(margin, 8, margin, 32),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final d in [7, 30, 90, 365])
              ChoiceChip(
                label: Text(d == 365 ? '1 an' : '$d jours'),
                selected: days == d,
                showCheckmark: false,
                onSelected: (_) =>
                    ref.read(siteStatsDaysProvider.notifier).set(d),
              ),
          ],
        ),
        const SizedBox(height: 14),
        switch (data) {
          AsyncData(value: final s) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  kpi(
                    'Commandes reçues',
                    '${s['orders']}',
                    LucideIcons.inbox,
                    SiteColors.sageDeep,
                  ),
                  kpi(
                    'À appeler',
                    '${s['newOrders']}',
                    LucideIcons.phone,
                    SiteColors.gold,
                  ),
                  kpi(
                    'CA livré',
                    formatDA(s['revenue'] as int),
                    LucideIcons.banknote,
                    SiteColors.sageDeep,
                  ),
                  kpi(
                    'CA confirmé',
                    formatDA(s['confirmedRevenue'] as int),
                    LucideIcons.badgeCheck,
                    SiteColors.sage,
                  ),
                  kpi(
                    'Panier moyen',
                    formatDA(s['averageBasket'] as int),
                    LucideIcons.shoppingBag,
                    SiteColors.sage,
                  ),
                  kpi(
                    'Taux de confirmation',
                    pct(s['confirmationRate']),
                    LucideIcons.percent,
                    SiteColors.sageDeep,
                  ),
                  kpi(
                    'Annulées',
                    '${s['cancelled']}',
                    LucideIcons.ban,
                    SiteColors.danger,
                  ),
                  kpi(
                    'Injoignables',
                    '${s['unreachable']}',
                    LucideIcons.phoneMissed,
                    SiteColors.danger,
                  ),
                  kpi(
                    'Délai avant 1ᵉʳ appel',
                    s['averageFirstActionMinutes'] == null
                        ? '—'
                        : '${s['averageFirstActionMinutes']} min',
                    LucideIcons.timer,
                    SiteColors.mid,
                  ),
                  kpi(
                    'Visites',
                    '${s['visits']}',
                    LucideIcons.eye,
                    SiteColors.sage,
                  ),
                  kpi(
                    'Conversion',
                    pct(s['conversionRate']),
                    LucideIcons.trendingUp,
                    SiteColors.gold,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              table(
                'Les plus commandés',
                s['topProducts'] as List,
                (r) => '${r['title']}',
                (r) => '${r['quantity']} · ${formatDA(r['revenue'] as int)}',
              ),
              table(
                'Commandes par wilaya',
                s['topWilayas'] as List,
                (r) => '${r['wilaya']}',
                (r) => '${r['count']}',
              ),
              table(
                'Les plus vus',
                s['mostViewed'] as List,
                (r) => '${r['title']}',
                (r) => '${r['views']} vues',
              ),
              table(
                'Vus mais jamais commandés',
                s['viewedNotOrdered'] as List,
                (r) => '${r['title']}',
                (r) => '${r['views']} vues',
              ),
            ],
          ),
          AsyncError(:final error) => SiteEmpty(
            icon: LucideIcons.wifiOff,
            title: 'Indicateurs indisponibles',
            message: error is ApiException ? error.userMessage : '$error',
          ),
          _ => const Center(
            child: CircularProgressIndicator(color: SiteColors.sage),
          ),
        },
      ],
    );
  }
}

// ─── Réglages ────────────────────────────────────────────────────────────

class SiteSettingsTab extends ConsumerStatefulWidget {
  const SiteSettingsTab({super.key, required this.margin});
  final double margin;

  @override
  ConsumerState<SiteSettingsTab> createState() => _SiteSettingsTabState();
}

class _SiteSettingsTabState extends ConsumerState<SiteSettingsTab> {
  final _c = <String, TextEditingController>{};
  bool _announcement = false;
  bool _closed = false;
  bool _loaded = false;
  bool _busy = false;
  final _blockPhone = TextEditingController();
  final _blockReason = TextEditingController();

  static const _textKeys = [
    'phone',
    'whatsapp',
    'email',
    'address',
    'hours',
    'facebook',
    'instagram',
    'announcement',
    'closedMessage',
  ];

  TextEditingController _ctl(String key) =>
      _c.putIfAbsent(key, TextEditingController.new);

  void _load(Map<String, dynamic> s) {
    for (final k in _textKeys) {
      _ctl(k).text = (s[k] as String?) ?? '';
    }
    _ctl('globalPromoPercent').text = s['globalPromoPercent']?.toString() ?? '';
    final free = s['freeShippingFrom'] as int?;
    _ctl('freeShippingFrom').text = free == null
        ? ''
        : (free ~/ 100).toString();
    _announcement = s['announcementActive'] as bool? ?? false;
    _closed = s['closed'] as bool? ?? false;
    _loaded = true;
  }

  @override
  void dispose() {
    for (final c in [..._c.values, _blockPhone, _blockReason]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final promo = _ctl('globalPromoPercent').text.trim();
    final free = _ctl('freeShippingFrom').text.trim();
    final promoValue = promo.isEmpty ? null : int.tryParse(promo);
    if (promo.isNotEmpty &&
        (promoValue == null || promoValue < 1 || promoValue > 90)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Promo générale : entre 1 et 90 %.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(siteShopApiProvider).saveSettings({
        for (final k in _textKeys)
          k: _ctl(k).text.trim().isEmpty ? null : _ctl(k).text.trim(),
        'announcementActive': _announcement,
        'closed': _closed,
        'globalPromoPercent': promoValue,
        // Saisi en dinars, envoyé en centimes (règle 4).
        'freeShippingFrom': free.isEmpty
            ? null
            : (int.tryParse(free) ?? 0) * 100,
      });
      ref.invalidate(siteSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Réglages enregistrés : le site suit.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _block() async {
    try {
      await ref
          .read(siteShopApiProvider)
          .blockPhone(
            _blockPhone.text.trim(),
            _blockReason.text.trim().isEmpty ? null : _blockReason.text.trim(),
          );
      _blockPhone.clear();
      _blockReason.clear();
      ref.invalidate(siteBlockedProvider);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Widget _field(
    String key,
    String label, {
    String? hint,
    int lines = 1,
    TextInputType? type,
    String? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: _ctl(key),
      maxLines: lines,
      keyboardType: type,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(siteSettingsProvider);
    final blocked = ref.watch(siteBlockedProvider).value ?? const [];
    if (settings.value == null) {
      return const Center(
        child: CircularProgressIndicator(color: SiteColors.sage),
      );
    }
    if (!_loaded) _load(settings.value!);
    return ListView(
      padding: EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 32),
      children: [
        // Couleurs et textes de la photo d'accueil (2026-12-26) ; enregistrés
        // à part, par leur propre bouton.
        SiteAppearanceCard(settings: settings.value!),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(
                'Boutique ouverte ?',
                'Fermée : les commandes sont bloquées et un message s’affiche.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: SiteColors.danger,
                value: _closed,
                title: Text(_closed ? 'Boutique FERMÉE' : 'Boutique ouverte'),
                onChanged: (v) => setState(() => _closed = v),
              ),
              _field(
                'closedMessage',
                'Message de fermeture',
                hint: 'Fermé pour inventaire jusqu’au 15',
              ),
            ],
          ),
        ),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title('Bandeau d’annonce', 'La ligne dorée en haut du site.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: SiteColors.sageDeep,
                value: _announcement,
                title: const Text('Afficher le bandeau'),
                onChanged: (v) => setState(() => _announcement = v),
              ),
              _field(
                'announcement',
                'Texte',
                hint: 'Livraison offerte dès 18 000 DA',
              ),
            ],
          ),
        ),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(
                'Promo et livraison',
                'La promo générale s’applique aux fiches sans promo propre.',
              ),
              _field(
                'globalPromoPercent',
                'Promo générale',
                type: TextInputType.number,
                suffix: '%',
              ),
              _field(
                'freeShippingFrom',
                'Livraison offerte dès',
                type: TextInputType.number,
                suffix: 'DA',
              ),
            ],
          ),
        ),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title('Coordonnées', 'Affichées dans le pied de page du site.'),
              _field('phone', 'Téléphone'),
              _field('whatsapp', 'WhatsApp'),
              _field('email', 'E-mail'),
              _field('address', 'Adresse'),
              _field('hours', 'Horaires', hint: 'Sam — Jeu · 9 h — 19 h'),
              _field('facebook', 'Facebook (lien)'),
              _field('instagram', 'Instagram (lien)'),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: const Icon(LucideIcons.check, size: 18),
          label: const Text('Enregistrer les réglages'),
        ),
        const SizedBox(height: 20),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(
                'Liste noire',
                'Ces numéros ne peuvent plus commander sur le site.',
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _blockPhone,
                      decoration: const InputDecoration(labelText: 'Numéro'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _blockReason,
                      decoration: const InputDecoration(labelText: 'Motif'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Bloquer',
                    onPressed: _block,
                    icon: const Icon(LucideIcons.ban),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final b in blocked)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    LucideIcons.phoneOff,
                    color: SiteColors.danger,
                  ),
                  title: Text('${b['phone']}'),
                  subtitle: b['reason'] == null ? null : Text('${b['reason']}'),
                  trailing: IconButton(
                    tooltip: 'Débloquer',
                    icon: const Icon(LucideIcons.x),
                    onPressed: () async {
                      await ref
                          .read(siteShopApiProvider)
                          .unblockPhone('${b['id']}');
                      ref.invalidate(siteBlockedProvider);
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
