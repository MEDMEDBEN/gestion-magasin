import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/photos.dart';
import '../data/site_shop_api.dart';
import 'site_theme.dart';
import 'site_zone_visuals.dart';

/// Une couleur réglable du site : clé envoyée au serveur, libellé, aide et
/// couleur d'origine (celle du site quand rien n'est réglé).
class _PaletteEntry {
  const _PaletteEntry(this.key, this.label, this.help, this.fallback);
  final String key;
  final String label;
  final String help;
  final String fallback;
}

const _palette = <_PaletteEntry>[
  _PaletteEntry('background', 'Fond des pages', 'Derrière tout le site', '#EAECE9'),
  _PaletteEntry('surface', 'Cartes et panneaux', 'Cartes produit, filtres, encadrés', '#F7F8F6'),
  _PaletteEntry('primary', 'Couleur principale', 'Boutons, rayon choisi, liens', '#1E3328'),
  _PaletteEntry('accent', 'Accent', 'Bouton Acheter, promos, repères', '#E2603F'),
  _PaletteEntry('secondary', 'Secondaire', 'Filets et détails dorés', '#C29B52'),
  _PaletteEntry('text', 'Texte', 'Titres et textes', '#1B231E'),
  _PaletteEntry('muted', 'Texte secondaire', 'Prix barrés, petites lignes', '#536058'),
  _PaletteEntry('dark', 'Fond sombre', 'Pied de page', '#212B25'),
];

/// Textes de la photo d'accueil : clé, libellé, texte d'origine, longueur max.
const _heroFields = <(String, String, String, int)>[
  ('title', 'Titre', 'Boutique d’éclairage & matériel électrique', 120),
  ('lead', 'Sous-titre', 'Luminaires, appareillage et conseil…', 300),
  ('primaryButton', 'Bouton principal', 'Boutique', 40),
  ('secondaryButton', 'Second bouton', 'À propos', 40),
];

/// APPARENCE DU SITE (2026-12-26, demande MEDMEDBEN) : la palette (8 couleurs)
/// et les textes de la photo d'accueil, réglés ici et lus par le site.
/// Une valeur laissée vide garde celle d'origine.
class SiteAppearanceCard extends ConsumerStatefulWidget {
  const SiteAppearanceCard({super.key, required this.settings});
  final Map<String, dynamic> settings;

  @override
  ConsumerState<SiteAppearanceCard> createState() => _SiteAppearanceCardState();
}

class _SiteAppearanceCardState extends ConsumerState<SiteAppearanceCard> {
  final _colors = <String, String?>{};
  final _hero = <String, TextEditingController>{};
  final _benefits = TextEditingController();
  // Photo d'accueil : image de la médiathèque (null = photo d'origine).
  String? _imageId;
  bool _busy = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.settings['appearance'];
    final appearance = raw is Map ? raw : const {};
    final colors = appearance['colors'];
    final hero = appearance['hero'];
    for (final p in _palette) {
      final v = colors is Map ? colors[p.key] : null;
      _colors[p.key] = hexColor(v) != null ? v as String : null;
    }
    for (final f in _heroFields) {
      final v = hero is Map ? hero[f.$1] : null;
      _hero[f.$1] = TextEditingController(text: v is String ? v : '');
    }
    final image = hero is Map ? hero['imageId'] : null;
    _imageId = image is String && image.isNotEmpty ? image : null;
    final benefits = hero is Map ? hero['benefits'] : null;
    _benefits.text = benefits is List ? benefits.whereType<String>().join('\n') : '';
  }

  @override
  void dispose() {
    for (final c in [..._hero.values, _benefits]) {
      c.dispose();
    }
    super.dispose();
  }

  Color _colorOf(String key) {
    final entry = _palette.firstWhere((p) => p.key == key);
    return hexColor(_colors[key]) ?? hexColor(entry.fallback)!;
  }

  Future<void> _save() async {
    final colors = <String, String>{
      for (final e in _colors.entries)
        if (e.value != null) e.key: e.value!.toUpperCase(),
    };
    final hero = <String, Object>{
      for (final f in _heroFields)
        if (_hero[f.$1]!.text.trim().isNotEmpty) f.$1: _hero[f.$1]!.text.trim(),
    };
    final benefits = _benefits.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => l.length > 40 ? l.substring(0, 40) : l)
        .take(6)
        .toList();
    if (benefits.isNotEmpty) hero['benefits'] = benefits;
    if (_imageId != null) hero['imageId'] = _imageId!;
    setState(() => _busy = true);
    try {
      await ref.read(siteShopApiProvider).saveSettings({
        // Rien de réglé : retour à l'apparence d'origine.
        'appearance': colors.isEmpty && hero.isEmpty
            ? null
            : {'colors': colors, 'hero': hero},
      });
      ref.invalidate(siteSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Apparence enregistrée : le site suit.')),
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

  /// Importe une photo de l'appareil dans la médiathèque du site ; elle
  /// devient la photo d'accueil à l'enregistrement.
  Future<void> _pickHeroPhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _uploading = true);
    try {
      final bytes = await ref.read(pickSitePhotoProvider)();
      if (bytes == null) return;
      final id = await ref.read(siteShopApiProvider).addMedia(bytes);
      ref.invalidate(siteMediaProvider);
      if (mounted) setState(() => _imageId = id);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.userMessage)));
    } on FormatException {
      messenger.showSnackBar(
        const SnackBar(content: Text('Image illisible, choisissez-en une autre.')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Widget _heroPhoto() {
    final id = _imageId;
    final preview = id == null
        ? const Center(
            child: Text(
              'Photo d’origine du site',
              style: TextStyle(color: SiteColors.mid, fontSize: 12.5),
            ),
          )
        : ref.watch(siteMediaImageProvider(id)).when(
            data: (bytes) => Image.memory(bytes, fit: BoxFit.cover),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Center(child: Icon(LucideIcons.imageOff)),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 150,
            color: SiteColors.line.withValues(alpha: 0.35),
            child: preview,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _uploading ? null : _pickHeroPhoto,
                icon: _uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.imagePlus, size: 18),
                label: Text(id == null ? 'Importer une photo' : 'Changer la photo'),
              ),
            ),
            if (id != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => setState(() => _imageId = null),
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
                label: const Text('Photo d’origine'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _pick(_PaletteEntry entry) async {
    var text = _colors[entry.key] ?? entry.fallback;
    // Change seulement au clic sur une pastille : le champ se remplit sans
    // perdre la saisie en cours.
    var gen = 0;
    final swatches = <String>{
      entry.fallback,
      for (final p in _palette) p.fallback,
      ...zoneSwatches.keys,
    }.toList();
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          final color = hexColor(text);
          return AlertDialog(
            title: Text(entry.label),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final hex in swatches)
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setLocal(() {
                            text = hex;
                            gen++;
                          }),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: hexColor(hex),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: text.toUpperCase() == hex.toUpperCase()
                                    ? SiteColors.ink
                                    : SiteColors.line,
                                width: text.toUpperCase() == hex.toUpperCase() ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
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
                          key: ValueKey(gen),
                          initialValue: text,
                          decoration: const InputDecoration(
                            labelText: 'Code couleur',
                            hintText: '#RRGGBB',
                          ),
                          onChanged: (v) => setLocal(() => text = v.trim()),
                        ),
                      ),
                    ],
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
                onPressed: color == null ? null : () => Navigator.pop(context, text),
                child: const Text('Choisir'),
              ),
            ],
          );
        },
      ),
    );
    if (picked != null) {
      setState(() => _colors[entry.key] =
          picked.toUpperCase() == entry.fallback.toUpperCase() ? null : picked);
    }
  }

  Widget _colorRow(_PaletteEntry entry) {
    final custom = _colors[entry.key] != null;
    final hex = (_colors[entry.key] ?? entry.fallback).toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _pick(entry),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _colorOf(entry.key),
                shape: BoxShape.circle,
                border: Border.all(color: SiteColors.line),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  '${entry.help} · $hex${custom ? '' : ' (origine)'}',
                  style: const TextStyle(color: SiteColors.mid, fontSize: 12),
                ),
              ],
            ),
          ),
          if (custom)
            IconButton(
              tooltip: 'Couleur d’origine',
              onPressed: () => setState(() => _colors[entry.key] = null),
              icon: const Icon(LucideIcons.rotateCcw, size: 18),
            ),
          TextButton(onPressed: () => _pick(entry), child: const Text('Changer')),
        ],
      ),
    );
  }

  /// Aperçu : le fond, une carte, les deux boutons et les textes.
  Widget _preview() {
    final text = _colorOf('text');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _colorOf('background'),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SiteColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _colorOf('surface'),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'APPLIQUES',
                  style: TextStyle(
                    color: _colorOf('primary'),
                    fontSize: 10.5,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Applique murale laiton',
                  style: TextStyle(color: text, fontSize: 16, fontFamily: 'serif'),
                ),
                Text(
                  'Prix barré 5 900 DA',
                  style: TextStyle(color: _colorOf('muted'), fontSize: 12),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _chip('Acheter', _colorOf('accent')),
                    const SizedBox(width: 8),
                    _chip('Boutique', _colorOf('primary')),
                    const Spacer(),
                    Container(width: 28, height: 2, color: _colorOf('secondary')),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _colorOf('dark'),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Pied de page',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: isDarkColor(color) ? Colors.white : SiteColors.ink,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SiteColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Apparence du site', style: siteDisplay.copyWith(fontSize: 17)),
          const Text(
            'Couleurs, photo et textes de l’accueil. Vide = valeur d’origine.',
            style: TextStyle(color: SiteColors.mid, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          _preview(),
          const SizedBox(height: 14),
          for (final p in _palette) _colorRow(p),
          const Divider(height: 28),
          Text('Photo d’accueil', style: siteDisplay.copyWith(fontSize: 15)),
          const SizedBox(height: 8),
          _heroPhoto(),
          for (final f in _heroFields)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _hero[f.$1],
                maxLength: f.$4,
                maxLines: f.$1 == 'lead' ? 3 : 1,
                decoration: InputDecoration(labelText: f.$2, hintText: f.$3),
              ),
            ),
          TextField(
            controller: _benefits,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Petites lignes sous les boutons',
              hintText: 'Une par ligne (6 au plus, 40 caractères chacune)',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(LucideIcons.palette, size: 18),
            label: const Text('Enregistrer l’apparence'),
          ),
        ],
      ),
    );
  }
}
