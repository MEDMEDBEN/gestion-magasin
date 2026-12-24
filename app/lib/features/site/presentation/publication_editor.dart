import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../core/money.dart';
import '../../../core/photos.dart';
import '../../../ui/widgets/search_picker.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../data/site_api.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

/// Ouvre l'éditeur d'une fiche, plein écran, aux couleurs du site.
Future<void> openPublicationEditor(
  BuildContext context,
  SitePublication publication,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (context) => Theme(
      data: siteTheme(Theme.of(context)),
      child: PublicationEditor(publication: publication),
    ),
  ),
);

/// Teintes proposées pour une couleur (reprises du site), plus la saisie libre.
const _swatches = [
  '#74967F', // sauge
  '#4E6C58', // sauge profond
  '#C29B52', // laiton
  '#1B231E', // obsidienne
  '#F4F6F4', // blanc minéral
  '#8A8F8C', // aluminium
  '#B87333', // cuivre
];

/// Caractéristiques fréquentes, ajoutées d'un geste.
const _specSuggestions = [
  'Puissance',
  'Flux lumineux',
  'Température',
  'IRC',
  'Indice IP',
  'Culot',
  'Tension',
  'Garantie',
];

Color _hex(String hex) =>
    Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

class _VariantRow {
  _VariantRow(SiteVariant v)
    : name = TextEditingController(text: v.name),
      hex = v.colorHex,
      productId = v.productId,
      imageId = v.imageId;

  final TextEditingController name;
  String hex;
  String? productId;
  String? imageId;
}

class _SpecRow {
  _SpecRow(String label, String value)
    : label = TextEditingController(text: label),
      value = TextEditingController(text: value);

  final TextEditingController label;
  final TextEditingController value;
}

/// ÉDITEUR D'UNE FICHE (2026-12-03) : tout ce que montre la page produit du
/// site — photos, textes, couleurs, caractéristiques, promo —, avec un
/// aperçu en direct. Le prix vient du tarif du logiciel.
class PublicationEditor extends ConsumerStatefulWidget {
  const PublicationEditor({super.key, required this.publication});

  final SitePublication publication;

  @override
  ConsumerState<PublicationEditor> createState() => _PublicationEditorState();
}

class _PublicationEditorState extends ConsumerState<PublicationEditor> {
  late SitePublication _p = widget.publication;
  late final _title = TextEditingController(text: _p.title);
  late final _tagline = TextEditingController(text: _p.tagline ?? '');
  late final _category = TextEditingController(text: _p.category ?? '');
  late final _description = TextEditingController(text: _p.description ?? '');
  late final _promo = TextEditingController(
    text: _p.promoPercent?.toString() ?? '',
  );
  late final _dimensions = TextEditingController(text: _p.dimensions ?? '');

  /// Promo : pourcentage, ou nouveau prix (ancien prix barré).
  late bool _promoFixed = _p.promoFixedPrice != null;
  late final _promoNew = TextEditingController(
    text: _p.promoFixedPrice == null
        ? ''
        : formatDA(_p.promoFixedPrice!, withSymbol: false),
  );
  late final _sitePrice = TextEditingController(
    text: _p.sitePrice == null
        ? ''
        : formatDA(_p.sitePrice!, withSymbol: false),
  );
  late final _slug = TextEditingController(text: _p.slug);
  late final _seoTitle = TextEditingController(text: _p.seoTitle ?? '');
  late final _seoDescription = TextEditingController(
    text: _p.seoDescription ?? '',
  );
  late SiteStatus _status = _p.status;
  late DateTime? _promoStart = _p.promoStartsAt;
  late DateTime? _promoEnd = _p.promoEndsAt;
  late final Set<String> _badges = {..._p.badges};
  late List<String> _images = [..._p.imageIds];
  late final List<_VariantRow> _variants = [
    for (final v in _p.variants) _VariantRow(v),
  ];
  late final List<_SpecRow> _specs = [
    for (final s in _p.specs) _SpecRow(s.label, s.value),
  ];
  late List<String> _related = [..._p.relatedIds];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _tagline, _promo, _sitePrice, _promoNew]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _tagline,
      _category,
      _description,
      _promo,
      _sitePrice,
      _promoNew,
      _dimensions,
      _slug,
      _seoTitle,
      _seoDescription,
      for (final v in _variants) v.name,
      for (final s in _specs) ...[s.label, s.value],
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _nullIfEmpty(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  int? get _promoValue => int.tryParse(_promo.text.trim());

  /// Prix du site saisi (centimes) ; vide = le tarif.
  int? get _sitePriceValue => parseDA(_sitePrice.text);

  /// Prix que le site affichera (saisi, sinon le tarif).
  int? get _shownPrice => _sitePriceValue ?? _p.priceHt;

  int? get _promoNewValue => parseDA(_promoNew.text);

  /// Promo telle que le site l'affichera (sans les dates : aperçu).
  ({int price, int percent})? get _sale => siteSale(
    _shownPrice,
    promoPercent: _promoFixed ? null : _promoValue,
    promoFixedPrice: _promoFixed ? _promoNewValue : null,
  );

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final promo = _promoFixed ? null : _promoValue;
    final promoNew = _promoFixed ? _promoNewValue : null;
    if (_promoFixed &&
        _promoNew.text.trim().isNotEmpty &&
        (promoNew == null ||
            promoNew <= 0 ||
            (_shownPrice != null &&
                (promoNew >= _shownPrice! || promoNew * 10 < _shownPrice!)))) {
      setState(
        () => _error =
            'Nouveau prix : sous le prix actuel, et au moins 10 % de celui-ci.',
      );
      return;
    }
    if (!_promoFixed &&
        _promo.text.trim().isNotEmpty &&
        (promo == null || promo < 1 || promo > 90)) {
      setState(() => _error = 'Promo : un pourcentage entre 1 et 90.');
      return;
    }
    if (_title.text.trim().length < 2) {
      setState(() => _error = 'Donnez un nom à la fiche.');
      return;
    }
    if (_sitePrice.text.trim().isNotEmpty && (_sitePriceValue ?? 0) <= 0) {
      setState(() => _error = 'Prix du site : un montant en DA (ex. 4 500).');
      return;
    }
    await _run(() async {
      final saved = await ref.read(siteApiProvider).update(_p.id, {
        'title': _title.text.trim(),
        'slug': _slug.text.trim(),
        'tagline': _nullIfEmpty(_tagline),
        'category': _nullIfEmpty(_category),
        'description': _nullIfEmpty(_description),
        'status': _status.code,
        'promoPercent': promo,
        'sitePrice': _sitePriceValue,
        'promoFixedPrice': promoNew,
        'promoStartsAt': _promoStart?.toUtc().toIso8601String(),
        'promoEndsAt': _promoEnd?.toUtc().toIso8601String(),
        'badges': [..._badges],
        'dimensions': _nullIfEmpty(_dimensions),
        'specs': [
          for (final s in _specs)
            if (s.label.text.trim().isNotEmpty &&
                s.value.text.trim().isNotEmpty)
              {'label': s.label.text.trim(), 'value': s.value.text.trim()},
        ],
        'variants': [
          for (final v in _variants)
            if (v.name.text.trim().isNotEmpty)
              {
                'name': v.name.text.trim(),
                'colorHex': v.hex,
                'productId': v.productId,
                'imageId': v.imageId,
              },
        ],
        'imageOrder': _images,
        'relatedIds': _related,
        'seoTitle': _nullIfEmpty(_seoTitle),
        'seoDescription': _nullIfEmpty(_seoDescription),
      });
      ref.invalidate(sitePublicationsProvider);
      if (!mounted) return;
      setState(() => _p = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _status == SiteStatus.published
                ? 'Fiche enregistrée : elle est en ligne.'
                : 'Fiche enregistrée.',
          ),
        ),
      );
    });
  }

  Future<void> _addPhoto() async {
    final bytes = await ref.read(pickSitePhotoProvider)();
    if (bytes == null) return;
    await _run(() async {
      final updated = await ref.read(siteApiProvider).addImage(_p.id, bytes);
      final added = updated.imageIds.where((id) => !_images.contains(id));
      setState(() => _images = [..._images, ...added]);
      ref.invalidate(sitePublicationsProvider);
    });
  }

  Future<void> _removePhoto(String imageId) async {
    await _run(() async {
      await ref.read(siteApiProvider).removeImage(_p.id, imageId);
      setState(() {
        _images = [..._images]..remove(imageId);
        for (final v in _variants) {
          if (v.imageId == imageId) v.imageId = null;
        }
      });
      ref.invalidate(sitePublicationsProvider);
    });
  }

  void _movePhoto(int from, int to) {
    if (to < 0 || to >= _images.length) return;
    setState(() {
      final list = [..._images];
      final id = list.removeAt(from);
      list.insert(to, id);
      _images = list;
    });
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette fiche ?'),
        content: const Text(
          'Elle disparaît du site. L’article du stock, lui, reste intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SiteColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await ref.read(siteApiProvider).remove(_p.id);
      ref.invalidate(sitePublicationsProvider);
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<DateTime?> _pickDate(DateTime? current) => showDatePicker(
    context: context,
    initialDate: current ?? DateTime.now(),
    firstDate: DateTime.now().subtract(const Duration(days: 365)),
    lastDate: DateTime.now().add(const Duration(days: 730)),
  );

  Future<void> _chooseRelated() async {
    final others = [
      for (final p
          in ref.read(sitePublicationsProvider).value ??
              const <SitePublication>[])
        if (p.id != _p.id) p,
    ];
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (context) => _RelatedDialog(options: others, selected: _related),
    );
    if (chosen != null) setState(() => _related = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final form = _form();
    final preview = _Preview(
      title: _title.text,
      tagline: _tagline.text,
      imageId: _images.isEmpty ? null : _images.first,
      priceHt: _shownPrice,
      sale: _sale,
      colors: [for (final v in _variants) v.hex],
      status: _status,
    );
    return Scaffold(
      backgroundColor: SiteColors.bg,
      appBar: AppBar(
        backgroundColor: SiteColors.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: SiteColors.ink,
        title: Text(
          _p.title,
          style: siteDisplay.copyWith(fontSize: 19),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton.icon(
            onPressed: () => copySiteLink(context, _p),
            icon: const Icon(LucideIcons.link, size: 17),
            label: const Text('Copier le lien'),
          ),
          IconButton(
            tooltip: 'Supprimer la fiche',
            onPressed: _busy ? null : _delete,
            icon: const Icon(LucideIcons.trash2, color: SiteColors.danger),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: form),
                SizedBox(
                  width: 360,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(0, 16, 24, 24),
                    child: preview,
                  ),
                ),
              ],
            )
          : form,
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(
            color: SiteColors.surface,
            border: Border(top: BorderSide(color: SiteColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _error == null
                    ? Text(
                        '${_p.productName} · ${_p.productSku}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: SiteColors.mid),
                      )
                    : Text(
                        _error!,
                        maxLines: 2,
                        style: const TextStyle(color: SiteColors.danger),
                      ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 18),
                label: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final products =
        ref.watch(activeProductsProvider).value ?? const <Product>[];
    final narrow = MediaQuery.sizeOf(context).width < 1000;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _Section(
          icon: LucideIcons.radioTower,
          title: 'Sur le site',
          child: SegmentedButton<SiteStatus>(
            segments: [
              for (final s in SiteStatus.values)
                ButtonSegment(value: s, label: Text(s.label)),
            ],
            selected: {_status},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _status = v.first),
          ),
        ),
        if (narrow)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _Preview(
              title: _title.text,
              tagline: _tagline.text,
              imageId: _images.isEmpty ? null : _images.first,
              priceHt: _shownPrice,
              sale: _sale,
              colors: [for (final v in _variants) v.hex],
              status: _status,
              compact: true,
            ),
          ),
        _Section(
          icon: LucideIcons.images,
          title: 'Photos',
          subtitle: 'La première est la photo principale.',
          child: SizedBox(
            height: 132,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, id) in _images.indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _PhotoTile(
                      imageId: id,
                      main: i == 0,
                      onLeft: i > 0 ? () => _movePhoto(i, i - 1) : null,
                      onRight: i < _images.length - 1
                          ? () => _movePhoto(i, i + 1)
                          : null,
                      onRemove: _busy ? null : () => _removePhoto(id),
                    ),
                  ),
                if (_images.length < 20)
                  _AddTile(
                    label: 'Ajouter',
                    icon: LucideIcons.imagePlus,
                    onTap: _busy ? null : _addPhoto,
                  ),
              ],
            ),
          ),
        ),
        _Section(
          icon: LucideIcons.type,
          title: 'Présentation',
          child: Column(
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Nom sur le site'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _tagline,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Accroche (une phrase sous le nom)',
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _category,
                decoration: const InputDecoration(
                  labelText: 'Catégorie du site',
                  hintText: 'Suspensions, Appliques, Spots…',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                minLines: 4,
                maxLines: 10,
                maxLength: 5000,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        _Section(
          icon: LucideIcons.badgePercent,
          title: 'Prix et promo',
          subtitle:
              'Prix libre pour le site ; vide = le prix de vente du magasin.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _sitePrice,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Prix sur le site',
                        suffixText: 'DA',
                        hintText: _p.priceHt == null
                            ? null
                            : formatDA(_p.priceHt!, withSymbol: false),
                      ),
                    ),
                  ),
                  Text(
                    _p.priceHt == null
                        ? 'Prix magasin : aucun'
                        : 'Prix magasin : ${formatDA(_p.priceHt!)}',
                    style: const TextStyle(color: SiteColors.mid),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _shownPrice == null
                    ? 'Sans prix : la fiche n’apparaîtra pas sur le site.'
                    : 'Affiché sur le site : ${formatDA(_shownPrice!)}',
                style: TextStyle(
                  color: _shownPrice == null
                      ? SiteColors.danger
                      : SiteColors.sageDeep,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('En %')),
                      ButtonSegment(value: true, label: Text('Nouveau prix')),
                    ],
                    selected: {_promoFixed},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setState(() => _promoFixed = v.first),
                  ),
                  SizedBox(
                    width: _promoFixed ? 170 : 130,
                    child: _promoFixed
                        ? TextField(
                            controller: _promoNew,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Nouveau prix',
                              suffixText: 'DA',
                            ),
                          )
                        : TextField(
                            controller: _promo,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Promo',
                              suffixText: '%',
                            ),
                          ),
                  ),
                  for (final (label, value, set) in [
                    (
                      'Début',
                      _promoStart,
                      (DateTime? d) => setState(() => _promoStart = d),
                    ),
                    (
                      'Fin',
                      _promoEnd,
                      (DateTime? d) => setState(() => _promoEnd = d),
                    ),
                  ])
                    InputChip(
                      avatar: const Icon(LucideIcons.calendar, size: 15),
                      label: Text(
                        value == null
                            ? '$label : —'
                            : '$label : ${formatDate(value)}',
                      ),
                      onPressed: () async => set(await _pickDate(value)),
                      onDeleted: value == null ? null : () => set(null),
                    ),
                ],
              ),
              if (_sale != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Ancien prix ${formatDA(_shownPrice!)} barré → '
                  '${formatDA(_sale!.price)} (−${_sale!.percent} %)',
                  style: const TextStyle(
                    color: SiteColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        _Section(
          icon: LucideIcons.palette,
          title: 'Couleurs et finitions',
          subtitle: 'Chacune peut renvoyer à son propre article du stock.',
          child: Column(
            children: [
              for (final (i, v) in _variants.indexed)
                _VariantEditor(
                  row: v,
                  products: products,
                  images: _images,
                  onChanged: () => setState(() {}),
                  onRemove: () => setState(() => _variants.removeAt(i)),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(
                    () => _variants.add(
                      _VariantRow(
                        const SiteVariant(name: '', colorHex: '#74967F'),
                      ),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 17),
                  label: const Text('Ajouter une couleur'),
                ),
              ),
            ],
          ),
        ),
        _Section(
          icon: LucideIcons.listChecks,
          title: 'Caractéristiques',
          child: Column(
            children: [
              for (final (i, s) in _specs.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: s.label,
                          decoration: const InputDecoration(
                            hintText: 'Libellé',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: s.value,
                          decoration: const InputDecoration(
                            hintText: 'Valeur',
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Retirer',
                        onPressed: () => setState(() => _specs.removeAt(i)),
                        icon: const Icon(LucideIcons.x, size: 18),
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final label in _specSuggestions)
                    if (!_specs.any((s) => s.label.text == label))
                      ActionChip(
                        avatar: const Icon(LucideIcons.plus, size: 14),
                        label: Text(label),
                        onPressed: () =>
                            setState(() => _specs.add(_SpecRow(label, ''))),
                      ),
                  ActionChip(
                    avatar: const Icon(LucideIcons.plus, size: 14),
                    label: const Text('Autre'),
                    onPressed: () =>
                        setState(() => _specs.add(_SpecRow('', ''))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dimensions,
                decoration: const InputDecoration(
                  labelText: 'Dimensions',
                  hintText: 'Ø 120 × H 340 mm',
                ),
              ),
            ],
          ),
        ),
        _Section(
          icon: LucideIcons.sparkles,
          title: 'Mise en avant',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final e in siteBadges.entries)
                    FilterChip(
                      label: Text(e.value),
                      selected: _badges.contains(e.key),
                      onSelected: (on) => setState(
                        () => on ? _badges.add(e.key) : _badges.remove(e.key),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _chooseRelated,
                icon: const Icon(LucideIcons.link, size: 17),
                label: Text(
                  _related.isEmpty
                      ? 'Produits associés'
                      : 'Produits associés (${_related.length})',
                ),
              ),
            ],
          ),
        ),
        _Section(
          icon: LucideIcons.globe,
          title: 'Référencement',
          subtitle: 'Adresse de la page et aperçu sur Google / WhatsApp.',
          child: Column(
            children: [
              TextField(
                controller: _slug,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixText: '/produit/',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _seoTitle,
                maxLength: 70,
                decoration: const InputDecoration(
                  labelText: 'Titre pour Google (sinon : le nom)',
                ),
              ),
              TextField(
                controller: _seoDescription,
                maxLength: 160,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description pour Google (sinon : l’accroche)',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Une section de l'éditeur : carte blanche, icône sauge, titre.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: SiteColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: SiteColors.sageSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 16, color: SiteColors.sageDeep),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: siteDisplay.copyWith(fontSize: 16)),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: SiteColors.mid,
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.imageId,
    required this.main,
    this.onLeft,
    this.onRight,
    this.onRemove,
  });

  final String imageId;
  final bool main;
  final VoidCallback? onLeft;
  final VoidCallback? onRight;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    Widget mini(IconData icon, VoidCallback? onTap, String tip) => Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tip,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Icon(
              icon,
              size: 14,
              color: onTap == null ? SiteColors.line : SiteColors.ink,
            ),
          ),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 104,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SitePhoto(imageId: imageId),
            if (main)
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: SiteColors.sageDeep,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Principale',
                    style: TextStyle(color: Colors.white, fontSize: 10.5),
                  ),
                ),
              ),
            Positioned(
              right: 4,
              top: 4,
              child: mini(LucideIcons.x, onRemove, 'Retirer la photo'),
            ),
            Positioned(
              left: 4,
              bottom: 4,
              right: 4,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  mini(LucideIcons.chevronLeft, onLeft, 'Avancer'),
                  mini(LucideIcons.chevronRight, onRight, 'Reculer'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.label, required this.icon, this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: SiteColors.sageSoft,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 104,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: SiteColors.sageDeep),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: SiteColors.sageDeep,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _VariantEditor extends StatelessWidget {
  const _VariantEditor({
    required this.row,
    required this.products,
    required this.images,
    required this.onChanged,
    required this.onRemove,
  });

  final _VariantRow row;
  final List<Product> products;
  final List<String> images;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SiteColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SiteColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _hex(row.hex),
                  shape: BoxShape.circle,
                  border: Border.all(color: SiteColors.line, width: 2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: row.name,
                  decoration: const InputDecoration(
                    hintText: 'Nom (ex. Laiton brossé)',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Retirer la couleur',
                onPressed: onRemove,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hex in _swatches)
                GestureDetector(
                  onTap: () {
                    row.hex = hex;
                    onChanged();
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: _hex(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: row.hex == hex
                            ? SiteColors.sageDeep
                            : SiteColors.line,
                        width: row.hex == hex ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 120,
                child: TextFormField(
                  initialValue: row.hex,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '#RRGGBB',
                  ),
                  onChanged: (v) {
                    final hex = v.trim().toUpperCase();
                    if (RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex)) {
                      row.hex = hex;
                      onChanged();
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SearchPickerField<Product>(
            options: products,
            idOf: (p) => p.id,
            labelOf: (p) => '${p.name} · ${p.sku}',
            searchTextOf: (p) => '${p.name} ${p.sku} ${p.barcode}',
            value: row.productId,
            hint: 'Article du stock de cette couleur (facultatif)',
            noneLabel: 'Aucun',
            onChanged: (v) {
              row.productId = v;
              onChanged();
            },
          ),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final id in images)
                    GestureDetector(
                      onTap: () {
                        row.imageId = row.imageId == id ? null : id;
                        onChanged();
                      },
                      child: Container(
                        width: 56,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: row.imageId == id
                                ? SiteColors.sageDeep
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SitePhoto(imageId: id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Aperçu en direct, comme une carte du site.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.title,
    required this.tagline,
    required this.imageId,
    required this.priceHt,
    required this.sale,
    required this.colors,
    required this.status,
    this.compact = false,
  });

  final String title;
  final String tagline;
  final String? imageId;
  final int? priceHt;
  final ({int price, int percent})? sale;
  final List<String> colors;
  final SiteStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final promo = sale?.percent;
    final price = priceHt;
    final shown = sale?.price ?? price;
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: compact ? 1 : 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SitePhoto(imageId: imageId),
            Positioned(
              left: 10,
              top: 10,
              child: SiteStatusPill(status: status),
            ),
          ],
        ),
      ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'APERÇU SUR LE SITE',
          style: TextStyle(
            color: SiteColors.sage,
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title.trim().isEmpty ? 'Nom du produit' : title,
          style: siteDisplay.copyWith(fontSize: compact ? 18 : 22),
        ),
        if (tagline.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            tagline,
            style: const TextStyle(color: SiteColors.mid, height: 1.4),
          ),
        ],
        const SizedBox(height: 10),
        // Prix, ancien prix et badge passent à la ligne plutôt que déborder.
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              shown == null ? 'Sans prix' : formatDA(shown),
              style: const TextStyle(
                color: SiteColors.sageDeep,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (promo != null && price != null) ...[
              Text(
                formatDA(price),
                style: const TextStyle(
                  color: SiteColors.mid,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SiteColors.gold,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '−$promo %',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (colors.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              for (final c in colors)
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: _hex(c),
                    shape: BoxShape.circle,
                    border: Border.all(color: SiteColors.line),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: SiteColors.sageDeep.withValues(alpha: 0.12),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: compact
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 110, child: photo),
                const SizedBox(width: 14),
                Expanded(child: text),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [photo, const SizedBox(height: 14), text],
            ),
    );
  }
}

class _RelatedDialog extends StatefulWidget {
  const _RelatedDialog({required this.options, required this.selected});

  final List<SitePublication> options;
  final List<String> selected;

  @override
  State<_RelatedDialog> createState() => _RelatedDialogState();
}

class _RelatedDialogState extends State<_RelatedDialog> {
  late final List<String> _chosen = [...widget.selected];

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Produits associés'),
    content: SizedBox(
      width: 420,
      child: widget.options.isEmpty
          ? const Text('Aucune autre fiche pour le moment.')
          : ListView(
              shrinkWrap: true,
              children: [
                for (final p in widget.options)
                  CheckboxListTile(
                    value: _chosen.contains(p.id),
                    title: Text(p.title),
                    subtitle: Text(p.category ?? ''),
                    activeColor: SiteColors.sageDeep,
                    onChanged: (on) => setState(() {
                      if (on == true && _chosen.length < 8) {
                        _chosen.add(p.id);
                      } else {
                        _chosen.remove(p.id);
                      }
                    }),
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_chosen),
        child: const Text('Valider'),
      ),
    ],
  );
}
