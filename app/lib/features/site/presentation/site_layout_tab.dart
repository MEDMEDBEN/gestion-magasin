import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/photos.dart';
import '../data/site_api.dart';
import '../data/site_shop_api.dart';
import 'site_theme.dart';
import 'site_widgets.dart';
import 'site_zone_visuals.dart';

/// Une sorte de zone : libellé, icône, rôle (miroir de `SECTION_TYPES`).
class _Kind {
  const _Kind(
    this.type,
    this.label,
    this.icon,
    this.help, {
    this.builtIn = false,
  });
  final String type;
  final String label;
  final IconData icon;
  final String help;

  /// Bloc d'origine du site : son contenu se gère ailleurs.
  final bool builtIn;
}

const _kinds = [
  _Kind(
    'hero',
    'Photo d’accueil',
    LucideIcons.sparkles,
    'La photo du salon avec ses luminaires repérés.',
    builtIn: true,
  ),
  _Kind(
    'trending',
    'Tendances',
    LucideIcons.star,
    'Le carrousel des fiches étoilées (onglet Vitrine).',
    builtIn: true,
  ),
  _Kind(
    'shop',
    'Boutique complète',
    LucideIcons.store,
    'Toutes les fiches publiées, avec recherche et filtres.',
    builtIn: true,
  ),
  _Kind(
    'concept',
    'En place',
    LucideIcons.galleryHorizontal,
    'Les produits en situation, en diaporama.',
    builtIn: true,
  ),
  _Kind(
    'banner',
    'Bannière',
    LucideIcons.rectangleHorizontal,
    'Une grande image avec un titre et un bouton.',
  ),
  _Kind(
    'imageText',
    'Image et texte',
    LucideIcons.layoutPanelTop,
    'Une image à côté d’un texte : présentation, atelier…',
  ),
  _Kind(
    'products',
    'Sélection de produits',
    LucideIcons.layoutGrid,
    'Quelques fiches choisies : nouveautés, promos…',
  ),
  _Kind(
    'gallery',
    'Galerie photos',
    LucideIcons.images,
    'Plusieurs photos en mosaïque, chacune à son format.',
  ),
  _Kind(
    'text',
    'Texte',
    LucideIcons.type,
    'Un titre et un paragraphe : annonce, histoire…',
  ),
  _Kind(
    'features',
    'Points forts',
    LucideIcons.listChecks,
    'Livraison, paiement à la livraison, garantie…',
  ),
  _Kind(
    'contact',
    'Contact',
    LucideIcons.phone,
    'Téléphone, WhatsApp, adresse et horaires (onglet Réglages).',
  ),
  _Kind(
    'marquee',
    'Bandeau promo',
    LucideIcons.megaphone,
    'Une bande de messages qui défilent : soldes, livraison…',
  ),
  _Kind(
    'logos',
    'Carrousel de marques',
    LucideIcons.badgeCheck,
    'Les logos de vos marques, qui défilent en continu.',
  ),
  _Kind(
    'slideshow',
    'Diaporama',
    LucideIcons.presentation,
    'Des photos qui défilent seules, avec titre et texte.',
  ),
  _Kind(
    'categories',
    'Catégories',
    LucideIcons.tags,
    'Une vignette par type d’article, qui ouvre la boutique filtrée.',
  ),
  _Kind(
    'categoryCards',
    'Cartes catégories',
    LucideIcons.layoutDashboard,
    'Une image et un nom par catégorie ; ouvre la boutique filtrée.',
  ),
  _Kind(
    'countdown',
    'Compte à rebours',
    LucideIcons.timer,
    'Fin des soldes dans… jours, heures, minutes.',
  ),
  _Kind(
    'testimonials',
    'Avis clients',
    LucideIcons.messageSquareQuote,
    'Quelques avis de clients satisfaits.',
  ),
];

_Kind _kindOf(String type) =>
    _kinds.firstWhere((k) => k.type == type, orElse: () => _kinds.last);

int _seq = 0;
String _newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_seq++}';

Map<String, dynamic> _zone(String type, [Map<String, dynamic>? fields]) => {
  'id': _newId(),
  'type': type,
  'visible': true,
  ...?fields,
};

/// Modèles de départ : on choisit, puis on retouche chaque zone.
final _templates = <(String, String, List<Map<String, dynamic>> Function())>[
  (
    'Classique',
    'La mise en page d’origine du site, plus le contact.',
    () => [
      _zone('hero'),
      _zone('trending'),
      _zone('categoryCards', {'title': 'Nos catégories', 'columns': 4}),
      _zone('shop'),
      _zone('concept'),
      _zone('contact', {'align': 'center', 'tone': 'white'}),
    ],
  ),
  (
    'Vitrine promo',
    'Bandeau promo, bannière, coups de cœur, boutique, marques.',
    () => [
      _zone('marquee', {
        'title': 'Soldes de saison',
        'tone': 'dark',
        'items': [
          {'title': 'Livraison 58 wilayas'},
          {'title': 'Paiement à la livraison'},
        ],
      }),
      _zone('banner', {
        'subtitle': 'Offre de saison',
        'title': 'Éclairez votre intérieur',
        'body': 'Des luminaires choisis avec soin, livrés partout en Algérie.',
        'buttonLabel': 'Voir la boutique',
        'buttonLink': 'boutique',
        'align': 'left',
      }),
      _zone('products', {
        'subtitle': 'Sélection',
        'title': 'Nos coups de cœur',
        'columns': 4,
      }),
      _zone('shop'),
      _zone('features', {
        'title': 'Pourquoi nous choisir',
        'align': 'center',
        'tone': 'white',
        'columns': 3,
        'items': [
          {'title': 'Livraison 58 wilayas', 'text': 'Expédition rapide.'},
          {
            'title': 'Paiement à la livraison',
            'text': 'Vous payez à réception.',
          },
          {'title': 'Conseil d’expert', 'text': 'On vous aide à choisir.'},
        ],
      }),
      _zone('logos', {'title': 'Nos marques', 'tone': 'white'}),
      _zone('contact', {'align': 'center', 'tone': 'dark'}),
    ],
  ),
  (
    'Magazine',
    'Photo d’accueil, histoire de la maison, galerie, sélection.',
    () => [
      _zone('hero'),
      _zone('imageText', {
        'subtitle': 'La maison',
        'title': 'Le savoir-faire LOOKMAN ELEC',
        'body': 'Racontez ici votre histoire et votre conseil.',
        'align': 'left',
        'tone': 'white',
      }),
      _zone('gallery', {'title': 'En situation', 'columns': 3}),
      _zone('products', {'title': 'À découvrir', 'columns': 3}),
      _zone('contact', {'align': 'center', 'tone': 'sage'}),
    ],
  ),
  ('Page vide', 'Partir d’une feuille blanche.', () => []),
];

const _tones = {
  'light': ('Clair', SiteColors.bg),
  'white': ('Blanc', SiteColors.surface),
  'sage': ('Sauge', SiteColors.sageDeep),
  'dark': ('Sombre', Color(0xFF212B25)),
  'gold': ('Or', SiteColors.gold),
};

const _links = {
  '': 'Aucun bouton',
  'boutique': 'Vers la boutique',
  'journal': 'Vers « En place »',
  'contact': 'Vers le contact',
  'produit': 'Vers une fiche',
};

// ─── Onglet ────────────────────────────────────────────────────────────

/// MISE EN PAGE (2026-12-24) : l'accueil du site en zones qu'on ajoute,
/// range, masque et remplit — comme un thème Shopify. Admin seul.
class SiteLayoutTab extends ConsumerStatefulWidget {
  const SiteLayoutTab({super.key, required this.margin});
  final double margin;

  @override
  ConsumerState<SiteLayoutTab> createState() => _SiteLayoutTabState();
}

class _SiteLayoutTabState extends ConsumerState<SiteLayoutTab> {
  List<Map<String, dynamic>>? _zones;

  /// Vrai tant que le site garde sa mise en page d'origine (rien d'enregistré).
  bool _original = false;
  String? _selected;
  bool _dirty = false;
  bool _busy = false;

  void _touch(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  void _snack(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// Champs vides retirés : le serveur refuse un identifiant vide.
  static Map<String, dynamic> _clean(Map<String, dynamic> z) => {
    for (final e in z.entries)
      if (e.value != null &&
          !(e.value is String && (e.value as String).trim().isEmpty) &&
          !(e.value is List && (e.value as List).isEmpty))
        e.key: e.value is String ? (e.value as String).trim() : e.value,
    'visible': z['visible'] ?? true,
  };

  Future<void> _save({bool reset = false}) async {
    setState(() => _busy = true);
    try {
      await ref.read(siteShopApiProvider).saveSettings({
        'sections': reset ? null : [for (final z in _zones!) _clean(z)],
      });
      ref.invalidate(siteSettingsProvider);
      setState(() {
        _dirty = false;
        if (reset) {
          _zones = null;
          _selected = null;
        } else {
          _original = false;
        }
      });
      _snack(
        reset
            ? 'Mise en page d’origine remise sur le site.'
            : 'Mise en page enregistrée : le site suit.',
      );
    } on ApiException catch (e) {
      _snack(e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continuer'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _chooseTemplate() async {
    final chosen = await showDialog<List<Map<String, dynamic>> Function()>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Partir d’un modèle'),
        children: [
          for (final (name, help, build) in _templates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, build),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.layoutTemplate),
                title: Text(name),
                subtitle: Text(help),
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    if ((_zones ?? const []).isNotEmpty &&
        !await _confirm(
          'Remplacer la mise en page ?',
          'Les zones actuelles seront remplacées par le modèle '
              '(rien n’est en ligne avant « Enregistrer »).',
        )) {
      return;
    }
    _touch(() {
      _zones = chosen();
      _selected = _zones!.isEmpty ? null : _zones!.first['id'] as String;
    });
  }

  Future<void> _addZone() async {
    final kind = await showDialog<_Kind>(
      context: context,
      builder: (context) => const _ZonePicker(),
    );
    if (kind == null) return;
    _touch(() {
      final z = _zone(kind.type, {
        if (kind.type == 'products') 'columns': 4,
        if (kind.type == 'gallery' || kind.type == 'features') 'columns': 3,
        if (kind.type == 'contact') 'align': 'center',
        if (const [
          'categories',
          'testimonials',
          'categoryCards',
        ].contains(kind.type))
          'columns': 3,
        if (kind.type == 'marquee') 'tone': 'dark',
        if (kind.type == 'marquee') 'title': 'Livraison partout en Algérie',
        if (kind.type == 'countdown')
          'endsAt': DateTime.now()
              .add(const Duration(days: 7))
              .toUtc()
              .toIso8601String(),
      });
      final at = _selected == null
          ? _zones!.length
          : _zones!.indexWhere((x) => x['id'] == _selected) + 1;
      _zones!.insert(at, z);
      _selected = z['id'] as String;
    });
    _openOnNarrow();
  }

  /// Écran étroit : l'éditeur s'ouvre en plein écran.
  void _openOnNarrow() {
    if (MediaQuery.sizeOf(context).width >= 1000 || _selected == null) return;
    final zone = _zones!.firstWhere((z) => z['id'] == _selected);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          backgroundColor: SiteColors.bg,
          appBar: AppBar(title: Text(_kindOf(zone['type'] as String).label)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ZoneEditor(
                key: ValueKey(zone['id']),
                zone: zone,
                onChanged: () => _touch(() {}),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(siteSettingsProvider);
    if (_zones == null) {
      final s = settings.value;
      if (s == null) {
        return settings.hasError
            ? const SiteEmpty(
                icon: LucideIcons.wifiOff,
                title: 'Réglages indisponibles',
                message: 'Vérifiez la connexion puis rouvrez l’onglet.',
              )
            : const Center(
                child: CircularProgressIndicator(color: SiteColors.sage),
              );
      }
      final raw = s['sections'];
      _original = raw is! List;
      _zones = raw is List
          ? [for (final z in raw) Map<String, dynamic>.from(z as Map)]
          : [
              for (final t in ['hero', 'trending', 'shop', 'concept']) _zone(t),
            ];
    }
    final zones = _zones!;
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final selected = zones.where((z) => z['id'] == _selected).firstOrNull;

    final toolbar = Padding(
      padding: EdgeInsets.fromLTRB(widget.margin, 8, widget.margin, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _addZone,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Ajouter une zone'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _chooseTemplate,
            icon: const Icon(LucideIcons.layoutTemplate, size: 18),
            label: const Text('Modèles'),
          ),
          if (!_original)
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (await _confirm(
                        'Revenir à la mise en page d’origine ?',
                        'Le site retrouve son accueil de départ. Les zones '
                            'composées ici seront oubliées.',
                      )) {
                        await _save(reset: true);
                      }
                    },
              icon: const Icon(LucideIcons.rotateCcw, size: 17),
              label: const Text('Origine'),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _dirty ? SiteColors.gold : SiteColors.sageDeep,
              foregroundColor: _dirty ? SiteColors.ink : Colors.white,
            ),
            onPressed: _busy || (!_dirty && !_original) ? null : _save,
            icon: const Icon(LucideIcons.check, size: 18),
            label: Text(_dirty ? 'Enregistrer' : 'Enregistré'),
          ),
        ],
      ),
    );

    final hint = Padding(
      padding: EdgeInsets.fromLTRB(widget.margin, 0, widget.margin, 8),
      child: Text(
        _original
            ? 'Le site affiche sa mise en page d’origine. Ajoutez, rangez ou '
                  'choisissez un modèle, puis enregistrez.'
            : 'Glissez les zones pour les ranger ; l’œil les masque sans les '
                  'supprimer. Rien ne change en ligne avant « Enregistrer ».',
        style: const TextStyle(color: SiteColors.mid, fontSize: 13),
      ),
    );

    final list = zones.isEmpty
        ? const SiteEmpty(
            icon: LucideIcons.layoutTemplate,
            title: 'Page vide',
            message: 'Ajoutez une première zone ou partez d’un modèle.',
          )
        : ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: EdgeInsets.fromLTRB(
              widget.margin,
              4,
              wide ? 8 : widget.margin,
              32,
            ),
            itemCount: zones.length,
            onReorderItem: (from, to) => _touch(() {
              zones.insert(to, zones.removeAt(from));
            }),
            itemBuilder: (context, i) {
              final z = zones[i];
              return _ZoneTile(
                key: ValueKey(z['id']),
                index: i,
                zone: z,
                selected: z['id'] == _selected,
                onTap: () {
                  setState(() => _selected = z['id'] as String);
                  _openOnNarrow();
                },
                onToggle: () => _touch(
                  () => z['visible'] = !((z['visible'] as bool?) ?? true),
                ),
                onDuplicate: () => _touch(() {
                  final copy = _zone(z['type'] as String, {
                    ...Map<String, dynamic>.from(z),
                  })..['id'] = _newId();
                  zones.insert(i + 1, copy);
                  _selected = copy['id'] as String;
                }),
                onDelete: () => _touch(() {
                  zones.removeAt(i);
                  if (_selected == z['id']) _selected = null;
                }),
              );
            },
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        toolbar,
        hint,
        Expanded(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 400, child: list),
                    Expanded(
                      child: selected == null
                          ? const SiteEmpty(
                              icon: LucideIcons.mousePointerClick,
                              title: 'Choisissez une zone',
                              message: 'Ses réglages s’affichent ici.',
                            )
                          : ListView(
                              padding: EdgeInsets.fromLTRB(
                                8,
                                4,
                                widget.margin,
                                32,
                              ),
                              children: [
                                _ZoneEditor(
                                  key: ValueKey(selected['id']),
                                  zone: selected,
                                  onChanged: () => _touch(() {}),
                                ),
                              ],
                            ),
                    ),
                  ],
                )
              : list,
        ),
      ],
    );
  }
}

// ─── Une zone dans la liste ─────────────────────────────────────────────

class _ZoneTile extends StatelessWidget {
  const _ZoneTile({
    super.key,
    required this.index,
    required this.zone,
    required this.selected,
    required this.onTap,
    required this.onToggle,
    required this.onDuplicate,
    required this.onDelete,
  });

  final int index;
  final Map<String, dynamic> zone;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final kind = _kindOf(zone['type'] as String);
    final visible = (zone['visible'] as bool?) ?? true;
    final title = (zone['title'] as String?)?.trim();
    final media = [
      ...?(zone['mediaIds'] as List?)?.cast<String>(),
      for (final i in (zone['items'] as List?) ?? const [])
        if ((i as Map)['mediaId'] case final String id) id,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? SiteColors.sageDeep : SiteColors.line,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      LucideIcons.gripVertical,
                      color: SiteColors.mid,
                    ),
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 40,
                    child: media.isNotEmpty
                        ? _MediaThumb(id: media.first)
                        : ColoredBox(
                            color: SiteColors.sageSoft,
                            child: Icon(
                              kind.icon,
                              size: 19,
                              color: SiteColors.sageDeep,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Opacity(
                    opacity: visible ? 1 : 0.45,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kind.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          title?.isNotEmpty == true
                              ? title!
                              : visible
                              ? kind.help
                              : 'Masquée sur le site',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SiteColors.mid,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: visible ? 'Masquer' : 'Afficher',
                  onPressed: onToggle,
                  icon: Icon(
                    visible ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 18,
                    color: visible ? SiteColors.sageDeep : SiteColors.mid,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Plus',
                  icon: const Icon(LucideIcons.ellipsisVertical, size: 18),
                  onSelected: (v) => v == 'copy' ? onDuplicate() : onDelete(),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'copy', child: Text('Dupliquer')),
                    PopupMenuItem(value: 'delete', child: Text('Supprimer')),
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

// ─── Réglages d'une zone ────────────────────────────────────────────────

class _ZoneEditor extends ConsumerStatefulWidget {
  const _ZoneEditor({super.key, required this.zone, required this.onChanged});
  final Map<String, dynamic> zone;
  final VoidCallback onChanged;

  @override
  ConsumerState<_ZoneEditor> createState() => _ZoneEditorState();
}

class _ZoneEditorState extends ConsumerState<_ZoneEditor> {
  Map<String, dynamic> get z => widget.zone;

  void _set(String key, Object? value) {
    setState(() => z[key] = value);
    widget.onChanged();
  }

  Widget _text(
    String key,
    String label, {
    int max = 120,
    int lines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      initialValue: z[key] as String? ?? '',
      maxLength: max,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 4,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: lines > 1,
        counterText: '',
      ),
      onChanged: (v) {
        z[key] = v;
        widget.onChanged();
      },
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        color: SiteColors.ink,
      ),
    ),
  );

  Widget _choices<T>(String key, Map<T, String> options, T fallback) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value),
            showCheckmark: false,
            selected: (z[key] ?? fallback) == e.key,
            onSelected: (_) => _set(key, e.key),
          ),
      ],
    ),
  );

  Widget _tone() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: code, value: (label, color)) in _tones.entries)
          Tooltip(
            message: label,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _set('tone', code),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: (z['tone'] ?? 'light') == code
                        ? SiteColors.ink
                        : SiteColors.line,
                    width: (z['tone'] ?? 'light') == code ? 3 : 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _button(List<SitePublication> pubs) {
    final link = z['buttonLink'] as String? ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Bouton'),
        _choices<String>('buttonLink', _links, ''),
        if (link.isNotEmpty) _text('buttonLabel', 'Texte du bouton', max: 40),
        if (link == 'produit')
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: pubs.any((p) => p.id == z['buttonPublicationId'])
                  ? z['buttonPublicationId'] as String
                  : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Fiche visée'),
              items: [
                for (final p in pubs)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(p.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => _set('buttonPublicationId', v),
            ),
          ),
      ],
    );
  }

  Future<void> _pickMedia({required bool multiple}) async {
    final current = [...(z['mediaIds'] as List?)?.cast<String>() ?? <String>[]];
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => _MediaPicker(initial: current, multiple: multiple),
    );
    if (result != null) _set('mediaIds', result);
  }

  /// Couleurs : palette, « aucune » et une couleur libre (#RRGGBB).
  Widget _swatches(String key, {required bool allowNone}) {
    final current = z[key] as String?;
    Widget dot(String? hex, String label, {Widget? child}) {
      final selected = current?.toUpperCase() == hex?.toUpperCase();
      return Tooltip(
        message: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _set(key, hex),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: hexColor(hex) ?? Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? SiteColors.ink : SiteColors.line,
                width: selected ? 3 : 1,
              ),
            ),
            child: child,
          ),
        ),
      );
    }

    final custom =
        current != null &&
        !zoneSwatches.keys.any((h) => h.toUpperCase() == current.toUpperCase());
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (allowNone)
            dot(
              null,
              'Aucune',
              child: const Icon(
                LucideIcons.ban,
                size: 16,
                color: SiteColors.mid,
              ),
            ),
          for (final e in zoneSwatches.entries) dot(e.key, e.value),
          if (custom) dot(current, current),
          Tooltip(
            message: 'Couleur libre',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _customColor(key),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const SweepGradient(
                    colors: [
                      Colors.red,
                      Colors.yellow,
                      Colors.green,
                      Colors.cyan,
                      Colors.blue,
                      Colors.purple,
                      Colors.red,
                    ],
                  ),
                  border: Border.all(color: SiteColors.line),
                ),
                child: const Icon(
                  LucideIcons.plus,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _customColor(String key) async {
    var text = (z[key] as String?) ?? '#';
    final hex = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          final color = hexColor(text);
          return AlertDialog(
            title: const Text('Couleur libre'),
            content: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color ?? Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SiteColors.line),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: text,
                    autofocus: true,
                    maxLength: 7,
                    decoration: const InputDecoration(
                      labelText: 'Code couleur',
                      hintText: '#C29B52',
                      counterText: '',
                    ),
                    onChanged: (v) => setLocal(() => text = v.trim()),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: color == null
                    ? null
                    : () => Navigator.pop(context, text.toUpperCase()),
                child: const Text('Appliquer'),
              ),
            ],
          );
        },
      ),
    );
    if (hex != null) _set(key, hex);
  }

  /// Cadre, couleurs du panneau, coins, espacement, ombre (2026-12-24).
  List<Widget> _styleControls() {
    final frame = (z['frame'] as String?) ?? 'none';
    final framed =
        frame != 'none' || z['panelColor'] != null || z['shadow'] == true;
    return [
      const Divider(height: 28),
      Row(
        children: [
          const Icon(LucideIcons.palette, size: 18, color: SiteColors.gold),
          const SizedBox(width: 8),
          Text('Style du panneau', style: siteDisplay.copyWith(fontSize: 16)),
        ],
      ),
      const SizedBox(height: 10),
      _label('Cadre'),
      _choices<String>('frame', const {
        'none': 'Aucun',
        'thin': 'Trait fin',
        'thick': 'Trait épais',
        'double': 'Double',
        'dashed': 'Tirets',
      }, 'none'),
      if (frame != 'none') ...[
        _label('Couleur du cadre'),
        _swatches('frameColor', allowNone: false),
      ],
      _label('Couleur du panneau'),
      _swatches('panelColor', allowNone: true),
      if (framed) ...[
        _label('Coins'),
        _choices<String>('corners', const {
          'square': 'Droits',
          'soft': 'Arrondis',
          'round': 'Très arrondis',
        }, 'soft'),
      ],
      _label('Espacement'),
      _choices<String>('spacing', const {
        'compact': 'Serré',
        'normal': 'Normal',
        'large': 'Aéré',
      }, 'normal'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ombre portée'),
        subtitle: const Text('Le panneau se détache du fond.'),
        value: z['shadow'] == true,
        onChanged: (v) => _set('shadow', v ? true : null),
      ),
    ];
  }

  /// Zone « Cartes catégories » : une image et un nom par carte (12 au plus).
  /// Le nom doit être celui d'une catégorie de la boutique pour la filtrer.
  List<Widget> _categoryCards(List<SitePublication> pubs) {
    final items = [
      for (final i in (z['items'] as List?) ?? const [])
        Map<String, dynamic>.from(i as Map),
    ];
    final known = {
      for (final p in pubs)
        if (p.category?.trim() case final c? when c.isNotEmpty) c,
    }.toList()..sort();
    final unused = [
      for (final c in known)
        if (!items.any((i) => i['title'] == c)) c,
    ];
    Future<void> pick(int i) async {
      final id = items[i]['mediaId'] as String?;
      final result = await showDialog<List<String>>(
        context: context,
        builder: (context) => _MediaPicker(initial: [?id], multiple: false),
      );
      if (result == null) return;
      items[i]['mediaId'] = result.firstOrNull;
      _set('items', items);
    }

    return [
      _label('Cartes (${items.length}/12)'),
      for (final (i, item) in items.indexed)
        Padding(
          key: ValueKey('card-${z['id']}-$i-${items.length}'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => pick(i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 80,
                    child: switch (item['mediaId']) {
                      final String id => _MediaThumb(id: id),
                      _ => const ColoredBox(
                        color: SiteColors.sageSoft,
                        child: Icon(
                          LucideIcons.imagePlus,
                          color: SiteColors.sageDeep,
                        ),
                      ),
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: item['title'] as String? ?? '',
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Nom de la catégorie',
                    counterText: '',
                  ),
                  onChanged: (v) {
                    items[i]['title'] = v;
                    z['items'] = items;
                    widget.onChanged();
                  },
                ),
              ),
              IconButton(
                tooltip: 'Retirer',
                onPressed: () => _set('items', [...items]..removeAt(i)),
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
        ),
      if (items.length < 12) ...[
        if (unused.isNotEmpty) ...[
          const Text(
            'Ajouter une catégorie de la boutique :',
            style: TextStyle(color: SiteColors.mid, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in unused)
                ActionChip(
                  avatar: const Icon(LucideIcons.plus, size: 15),
                  label: Text(c),
                  onPressed: () => _set('items', [
                    ...items,
                    {'title': c},
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _set('items', [
              ...items,
              {'title': 'Catégorie'},
            ]),
            icon: const Icon(LucideIcons.plus, size: 17),
            label: const Text('Ajouter une carte'),
          ),
        ),
      ],
      const SizedBox(height: 6),
      const Text(
        'Touchez la vignette pour choisir l’image (médiathèque).',
        style: TextStyle(color: SiteColors.mid, fontSize: 12),
      ),
      const SizedBox(height: 14),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final type = z['type'] as String;
    final kind = _kindOf(type);
    final pubs = [
      for (final p
          in ref.watch(sitePublicationsProvider).value ??
              const <SitePublication>[])
        if (p.status == SiteStatus.published) p,
    ];
    final media = (z['mediaIds'] as List?)?.cast<String>() ?? const [];
    final cols = {2: '2', 3: '3', 4: '4'};

    final children = <Widget>[
      Row(
        children: [
          CircleAvatar(
            backgroundColor: SiteColors.sageSoft,
            foregroundColor: SiteColors.sageDeep,
            child: Icon(kind.icon, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kind.label, style: siteDisplay.copyWith(fontSize: 18)),
                Text(
                  kind.help,
                  style: const TextStyle(color: SiteColors.mid, fontSize: 12.5),
                ),
              ],
            ),
          ),
          Switch(
            value: (z['visible'] as bool?) ?? true,
            onChanged: (v) => _set('visible', v),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          const Icon(LucideIcons.eye, size: 16, color: SiteColors.sageDeep),
          const SizedBox(width: 6),
          const Text(
            'Aperçu sur le site',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Text(
            'se met à jour en direct',
            style: TextStyle(color: SiteColors.mid, fontSize: 12),
          ),
        ],
      ),
      const SizedBox(height: 8),
      ZonePreview(
        zone: z,
        publications: pubs,
        media: (id, fit) => _MediaThumb(id: id, fit: fit),
      ),
      const Divider(height: 32),
    ];

    if (kind.builtIn) {
      children.add(
        Text(switch (type) {
          'trending' => 'Les produits viennent de l’onglet Vitrine (étoile).',
          'shop' => 'Toutes les fiches publiées, dans l’ordre de la Vitrine.',
          'concept' => 'Les produits publiés, en diaporama.',
          _ => 'Bloc d’origine du site : on peut le ranger ou le masquer.',
        }, style: const TextStyle(color: SiteColors.mid)),
      );
    } else {
      // Images
      const multi = ['gallery', 'logos', 'slideshow'];
      if (const [
        'banner',
        'imageText',
        'gallery',
        'logos',
        'slideshow',
      ].contains(type)) {
        children.addAll([
          _label(switch (type) {
            'logos' => 'Logos (24 au plus, PNG détouré conseillé)',
            'gallery' || 'slideshow' => 'Photos (24 au plus)',
            _ => 'Image',
          }),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in media)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 96,
                    height: 72,
                    child: _MediaThumb(id: id),
                  ),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(96, 72),
                ),
                onPressed: () => _pickMedia(multiple: multi.contains(type)),
                icon: const Icon(LucideIcons.image, size: 18),
                label: Text(media.isEmpty ? 'Choisir' : 'Changer'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Les images s’affichent entières, à leur format.',
            style: TextStyle(color: SiteColors.mid, fontSize: 12),
          ),
          const SizedBox(height: 14),
        ]);
      }
      if (type != 'contact' && type != 'marquee') {
        children.add(
          _text('subtitle', 'Surtitre', max: 200, hint: 'Ex. Nouveautés'),
        );
      }
      children.add(
        _text(
          'title',
          type == 'marquee' ? 'Premier message' : 'Titre',
          max: 120,
        ),
      );
      if (const [
        'banner',
        'imageText',
        'text',
        'contact',
        'countdown',
      ].contains(type)) {
        children.add(_text('body', 'Texte', max: 3000, lines: 4));
      }
      if (type == 'products') {
        final chosen =
            (z['publicationIds'] as List?)?.cast<String>() ?? const <String>[];
        children.addAll([
          _label('Fiches affichées (${chosen.length}/24)'),
          if (pubs.isEmpty)
            const Text(
              'Aucune fiche publiée pour le moment.',
              style: TextStyle(color: SiteColors.mid),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in pubs)
                FilterChip(
                  label: Text(p.title, overflow: TextOverflow.ellipsis),
                  selected: chosen.contains(p.id),
                  onSelected: (on) {
                    final next = [...chosen];
                    on ? next.add(p.id) : next.remove(p.id);
                    if (next.length <= 24) _set('publicationIds', next);
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
        ]);
      }
      if (type == 'countdown') {
        final end = DateTime.tryParse('${z['endsAt'] ?? ''}')?.toLocal();
        children.addAll([
          _label('Fin du compte à rebours'),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(LucideIcons.calendarClock, size: 17),
              label: Text(
                end == null
                    ? 'Choisir la date'
                    : '${end.day.toString().padLeft(2, '0')}/'
                          '${end.month.toString().padLeft(2, '0')}/${end.year} à '
                          '${end.hour.toString().padLeft(2, '0')} h '
                          '${end.minute.toString().padLeft(2, '0')}',
              ),
              onPressed: () async {
                final now = DateTime.now();
                final day = await showDatePicker(
                  context: context,
                  initialDate: end ?? now.add(const Duration(days: 7)),
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 730)),
                );
                if (day == null || !context.mounted) return;
                final time = await showTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 23, minute: 59),
                );
                final at = DateTime(
                  day.year,
                  day.month,
                  day.day,
                  time?.hour ?? 23,
                  time?.minute ?? 59,
                );
                _set('endsAt', at.toUtc().toIso8601String());
              },
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Une fois la date passée, la zone disparaît seule du site.',
            style: TextStyle(color: SiteColors.mid, fontSize: 12),
          ),
          const SizedBox(height: 14),
        ]);
      }
      if (type == 'categoryCards') children.addAll(_categoryCards(pubs));
      final itemsLabels = switch (type) {
        'features' => ('Points', 'Titre', 'Texte', 'Ajouter un point'),
        'testimonials' => ('Avis', 'Nom du client', 'Avis', 'Ajouter un avis'),
        'marquee' => ('Autres messages', 'Message', null, 'Ajouter un message'),
        'slideshow' => (
          'Légendes, dans l’ordre des photos',
          'Titre',
          'Texte',
          'Ajouter une légende',
        ),
        _ => null,
      };
      if (itemsLabels != null) {
        final (itemsTitle, titleLabel, textLabel, addLabel) = itemsLabels;
        final items = [
          for (final i in (z['items'] as List?) ?? const [])
            Map<String, dynamic>.from(i as Map),
        ];
        children.addAll([
          _label('$itemsTitle (12 au plus)'),
          for (final (i, item) in items.indexed)
            Padding(
              key: ValueKey('item-${z['id']}-$i-${items.length}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: item['title'] as String? ?? '',
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: titleLabel,
                        counterText: '',
                      ),
                      onChanged: (v) {
                        items[i]['title'] = v;
                        z['items'] = items;
                        widget.onChanged();
                      },
                    ),
                  ),
                  if (textLabel != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        initialValue: item['text'] as String? ?? '',
                        maxLength: 300,
                        decoration: InputDecoration(
                          labelText: textLabel,
                          counterText: '',
                        ),
                        onChanged: (v) {
                          items[i]['text'] = v;
                          z['items'] = items;
                          widget.onChanged();
                        },
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Retirer',
                    onPressed: () => _set('items', [...items]..removeAt(i)),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
          if (items.length < 12)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _set('items', [
                  ...items,
                  {'title': titleLabel, 'text': ''},
                ]),
                icon: const Icon(LucideIcons.plus, size: 17),
                label: Text(addLabel),
              ),
            ),
          const SizedBox(height: 8),
        ]);
      }
      if (const [
        'products',
        'gallery',
        'features',
        'categories',
        'testimonials',
        'categoryCards',
      ].contains(type)) {
        children.addAll([
          _label('Colonnes (ordinateur)'),
          _choices<int>('columns', cols, 3),
        ]);
      }
      children.addAll([
        if (multi.contains(type) && type != 'gallery' || type == 'marquee') ...[
          _label('Vitesse de défilement'),
          _choices<String>('speed', const {
            'slow': 'Lente',
            'normal': 'Normale',
            'fast': 'Rapide',
          }, 'normal'),
        ],
        if (type != 'marquee' && type != 'logos') ...[
          _label(type == 'imageText' ? 'Côté de l’image' : 'Alignement'),
          _choices<String>(
            'align',
            type == 'imageText'
                ? const {'left': 'Image à gauche', 'right': 'Image à droite'}
                : const {
                    'left': 'Gauche',
                    'center': 'Centre',
                    'right': 'Droite',
                  },
            'left',
          ),
        ],
        if (type != 'banner') ...[_label('Fond de la zone'), _tone()],
        if (type != 'marquee' && type != 'logos') ..._styleControls(),
        if (const [
          'banner',
          'imageText',
          'products',
          'text',
          'countdown',
        ].contains(type))
          _button(pubs),
      ]);
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SiteColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

// ─── Médiathèque ───────────────────────────────────────────────────────

class _MediaThumb extends ConsumerWidget {
  const _MediaThumb({required this.id, this.fit = BoxFit.contain});
  final String id;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(siteMediaImageProvider(id))) {
        AsyncData(:final value) => ColoredBox(
          color: Colors.white,
          child: Image.memory(value, fit: fit, gaplessPlayback: true),
        ),
        AsyncError() => const ColoredBox(
          color: SiteColors.sageSoft,
          child: Icon(LucideIcons.imageOff, color: SiteColors.mid, size: 18),
        ),
        _ => const ColoredBox(color: SiteColors.sageSoft),
      };
}

/// Choisir dans la médiathèque, y envoyer une image, en supprimer.
class _MediaPicker extends ConsumerStatefulWidget {
  const _MediaPicker({required this.initial, required this.multiple});
  final List<String> initial;
  final bool multiple;

  @override
  ConsumerState<_MediaPicker> createState() => _MediaPickerState();
}

class _MediaPickerState extends ConsumerState<_MediaPicker> {
  late final List<String> _chosen = [...widget.initial];
  bool _busy = false;
  String? _error;

  Future<void> _upload() async {
    try {
      final bytes = await ref.read(pickSitePhotoProvider)();
      if (bytes == null) return;
      setState(() {
        _busy = true;
        _error = null;
      });
      final id = await ref.read(siteShopApiProvider).addMedia(bytes);
      ref.invalidate(siteMediaProvider);
      setState(() {
        if (!widget.multiple) _chosen.clear();
        if (_chosen.length < 24) _chosen.add(id);
      });
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(String id) async {
    setState(() => _busy = true);
    try {
      await ref.read(siteShopApiProvider).removeMedia(id);
      _chosen.remove(id);
      ref.invalidate(siteMediaProvider);
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(siteMediaProvider);
    final size = MediaQuery.sizeOf(context);
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Médiathèque')),
          FilledButton.icon(
            onPressed: _busy ? null : _upload,
            icon: const Icon(LucideIcons.upload, size: 17),
            label: const Text('Envoyer'),
          ),
        ],
      ),
      content: SizedBox(
        width: size.width < 720 ? size.width : 680,
        height: size.height * 0.55,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.multiple
                  ? 'Touchez les images à afficher, dans l’ordre voulu.'
                  : 'Touchez l’image à afficher.',
              style: const TextStyle(color: SiteColors.mid),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: const TextStyle(color: SiteColors.danger),
                ),
              ),
            if (_busy) const LinearProgressIndicator(color: SiteColors.sage),
            const SizedBox(height: 10),
            Expanded(
              child: switch (all) {
                AsyncData(value: final ids) when ids.isEmpty => const SiteEmpty(
                  icon: LucideIcons.images,
                  title: 'Médiathèque vide',
                  message: 'Envoyez une première image.',
                ),
                AsyncData(value: final ids) => GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 150,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 4 / 3,
                  ),
                  itemCount: ids.length,
                  itemBuilder: (context, i) {
                    final id = ids[i];
                    final rank = _chosen.indexOf(id);
                    return InkWell(
                      onTap: () => setState(() {
                        if (rank >= 0) {
                          _chosen.remove(id);
                        } else {
                          if (!widget.multiple) _chosen.clear();
                          if (_chosen.length < 24) _chosen.add(id);
                        }
                      }),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: _MediaThumb(id: id),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: rank >= 0
                                    ? SiteColors.sageDeep
                                    : SiteColors.line,
                                width: rank >= 0 ? 3 : 1,
                              ),
                            ),
                          ),
                          if (rank >= 0)
                            Positioned(
                              left: 6,
                              top: 6,
                              child: CircleAvatar(
                                radius: 11,
                                backgroundColor: SiteColors.sageDeep,
                                child: Text(
                                  '${rank + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            right: 2,
                            top: 2,
                            child: IconButton(
                              tooltip: 'Supprimer de la médiathèque',
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white70,
                              ),
                              onPressed: _busy ? null : () => _delete(id),
                              icon: const Icon(LucideIcons.trash2, size: 15),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                AsyncError() => const SiteEmpty(
                  icon: LucideIcons.wifiOff,
                  title: 'Médiathèque indisponible',
                  message: 'Vérifiez la connexion.',
                ),
                _ => const Center(
                  child: CircularProgressIndicator(color: SiteColors.sage),
                ),
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _chosen),
          child: Text('Utiliser (${_chosen.length})'),
        ),
      ],
    );
  }
}

// ─── Boîte à outils ────────────────────────────────────────────────────

/// Rangement des composants par usage, comme l'éditeur de thème Shopify.
const _groups = <(String, List<String>)>[
  ('Mise en avant', ['banner', 'slideshow', 'countdown', 'marquee']),
  ('Produits', ['products', 'categoryCards', 'categories', 'trending', 'shop']),
  ('Contenu', ['text', 'imageText', 'features', 'testimonials', 'contact']),
  ('Images', ['gallery', 'logos', 'concept', 'hero']),
];

class _ZonePicker extends StatefulWidget {
  const _ZonePicker();

  @override
  State<_ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends State<_ZonePicker> {
  _Kind _hovered = _kinds.firstWhere((k) => k.type == 'banner');

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final grid = ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        for (final (group, types) in _groups) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 10),
            child: Text(
              group.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w700,
                color: Color(0xFF9A7A3C),
              ),
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final t in types)
                _PickerCard(
                  kind: _kindOf(t),
                  width: wide ? 176 : (size.width - 88) / 2,
                  hovered: _hovered.type == t,
                  onHover: () => setState(() => _hovered = _kindOf(t)),
                  onTap: () => Navigator.pop(context, _kindOf(t)),
                ),
            ],
          ),
        ],
      ],
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: wide ? 1120 : size.width,
        height: size.height * 0.86,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
              child: Row(
                children: [
                  const Icon(LucideIcons.blocks, color: SiteColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ajouter une zone',
                      style: siteDisplay.copyWith(fontSize: 20),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                wide
                    ? 'Survolez un composant pour le voir en grand, cliquez pour l’ajouter.'
                    : 'Touchez un composant pour l’ajouter.',
                style: const TextStyle(color: SiteColors.mid, fontSize: 13),
              ),
            ),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: grid),
                        Container(
                          width: 360,
                          margin: const EdgeInsets.fromLTRB(0, 12, 20, 20),
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: SiteColors.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: ZoneMockup(
                                    key: ValueKey(_hovered.type),
                                    type: _hovered.type,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: SiteColors.sageSoft,
                                    foregroundColor: SiteColors.sageDeep,
                                    child: Icon(_hovered.icon, size: 19),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _hovered.label,
                                      style: siteDisplay.copyWith(fontSize: 18),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _hovered.help,
                                style: const TextStyle(
                                  color: SiteColors.mid,
                                  height: 1.45,
                                ),
                              ),
                              if (_hovered.builtIn) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  'Bloc d’origine du site : son contenu se gère '
                                  'dans les autres onglets.',
                                  style: TextStyle(
                                    color: SiteColors.mid,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                              const Spacer(),
                              FilledButton.icon(
                                onPressed: () =>
                                    Navigator.pop(context, _hovered),
                                icon: const Icon(LucideIcons.plus, size: 18),
                                label: const Text('Ajouter cette zone'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : grid,
            ),
          ],
        ),
      ),
    );
  }
}

/// Un composant dans la boîte à outils : schéma, icône, nom ; s'anime au survol.
class _PickerCard extends StatelessWidget {
  const _PickerCard({
    required this.kind,
    required this.width,
    required this.hovered,
    required this.onHover,
    required this.onTap,
  });

  final _Kind kind;
  final double width;
  final bool hovered;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => onHover(),
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: hovered ? 1.03 : 1,
        duration: const Duration(milliseconds: 150),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: width,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hovered ? SiteColors.gold : SiteColors.line,
              width: hovered ? 2 : 1,
            ),
            boxShadow: hovered
                ? const [
                    BoxShadow(
                      color: Color(0x261B231E),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZoneMockup(type: kind.type),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                child: Row(
                  children: [
                    Icon(kind.icon, size: 16, color: SiteColors.sageDeep),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        kind.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
