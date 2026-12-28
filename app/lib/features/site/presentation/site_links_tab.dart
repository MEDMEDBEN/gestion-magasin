import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/search.dart';
import '../data/site_api.dart';
import 'site_theme.dart';
import 'site_widgets.dart';

/// LIENS DU SITE (demande MEDMEDBEN du 2026-12-28) : l'adresse de chaque
/// article, catégorie ou page, à copier pour une pub (Facebook, Instagram,
/// Google…). Option : un marqueur de suivi (utm) pour savoir d'où viennent
/// les visites.
enum _Kind { articles, categories, pages }

/// Même règle que le site (`site/src/data/storefront.tsx` → `categorySlug`) :
/// sans accents, minuscules, tirets.
String siteCategorySlug(String name) => foldForSearch(
  name,
).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');

String siteCategoryUrl(String name) =>
    '$siteBaseUrl/boutique/${siteCategorySlug(name)}';

const _pages = [
  ('Accueil', '/', LucideIcons.house),
  ('Boutique (tous les articles)', '/boutique', LucideIcons.store),
  ('En place (réalisations)', '/journal', LucideIcons.images),
];

/// Sources de pub proposées pour le suivi.
const _sources = ['facebook', 'instagram', 'google', 'tiktok', 'whatsapp'];

class SiteLinksTab extends ConsumerStatefulWidget {
  const SiteLinksTab({super.key, required this.margin});
  final double margin;

  @override
  ConsumerState<SiteLinksTab> createState() => _SiteLinksTabState();
}

class _SiteLinksTabState extends ConsumerState<SiteLinksTab> {
  _Kind _kind = _Kind.articles;
  String _query = '';
  String? _source;

  String _withSource(String url) => _source == null
      ? url
      : '$url?utm_source=$_source&utm_medium=pub&utm_campaign=lookman';

  Future<void> _copy(String url) async {
    final link = _withSource(url);
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Lien copié : $link')));
  }

  @override
  Widget build(BuildContext context) {
    final pubs = ref.watch(sitePublicationsProvider);
    final m = widget.margin;
    return pubs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => SiteEmpty(
        icon: LucideIcons.wifiOff,
        title: 'Liens indisponibles',
        message: 'Les fiches du site n’ont pas pu être lues.',
        action: TextButton(
          onPressed: () => ref.invalidate(sitePublicationsProvider),
          child: const Text('Réessayer'),
        ),
      ),
      data: (all) {
        // Seules les fiches PUBLIÉES s'ouvrent sur le site.
        final published = [
          for (final p in all)
            if (p.status == SiteStatus.published) p,
        ];
        final counts = <String, int>{};
        for (final p in published) {
          final c = (p.category?.trim().isNotEmpty ?? false)
              ? p.category!.trim()
              : 'Autres';
          counts[c] = (counts[c] ?? 0) + 1;
        }
        final rows = switch (_kind) {
          _Kind.articles => [
            for (final p in searchFilter(
              published,
              _query,
              (p) => '${p.title} ${p.productSku} ${p.category ?? ''}',
            ))
              _LinkRow(
                leading: SizedBox(
                  width: 44,
                  height: 44,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SitePhoto(
                      imageId: p.imageIds.firstOrNull,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                title: p.title,
                url: siteProductUrl(p.slug),
                onCopy: _copy,
              ),
          ],
          _Kind.categories => [
            for (final c in searchFilter(
              counts.keys.toList()..sort(),
              _query,
              (c) => c,
            ))
              _LinkRow(
                leading: const _IconChip(LucideIcons.tag),
                title: '$c · ${counts[c]} article(s)',
                url: siteCategoryUrl(c),
                onCopy: _copy,
              ),
          ],
          _Kind.pages => [
            for (final (label, path, icon) in searchFilter(
              _pages,
              _query,
              (p) => p.$1,
            ))
              _LinkRow(
                leading: _IconChip(icon),
                title: label,
                url: '$siteBaseUrl$path',
                onCopy: _copy,
              ),
          ],
        };
        return ListView(
          padding: EdgeInsets.fromLTRB(m, 12, m, 24),
          children: [
            Text('Liens du site', style: siteDisplay.copyWith(fontSize: 22)),
            const SizedBox(height: 4),
            const Text(
              'Choisissez un article, une catégorie ou une page, puis copiez '
              'son lien pour une publicité ou un message.',
              style: TextStyle(color: SiteColors.mid, height: 1.4),
            ),
            const SizedBox(height: 14),
            SegmentedButton<_Kind>(
              segments: const [
                ButtonSegment(
                  value: _Kind.articles,
                  icon: Icon(LucideIcons.package, size: 16),
                  label: Text('Articles'),
                ),
                ButtonSegment(
                  value: _Kind.categories,
                  icon: Icon(LucideIcons.tags, size: 16),
                  label: Text('Catégories'),
                ),
                ButtonSegment(
                  value: _Kind.pages,
                  icon: Icon(LucideIcons.fileText, size: 16),
                  label: Text('Pages'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                hintText: switch (_kind) {
                  _Kind.articles => 'Chercher un article…',
                  _Kind.categories => 'Chercher une catégorie…',
                  _Kind.pages => 'Chercher une page…',
                },
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            // Suivi des pubs : la source s'ajoute au lien (utm).
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Suivi de la pub :',
                  style: TextStyle(color: SiteColors.mid, fontSize: 13),
                ),
                ChoiceChip(
                  label: const Text('Aucun'),
                  selected: _source == null,
                  onSelected: (_) => setState(() => _source = null),
                ),
                for (final s in _sources)
                  ChoiceChip(
                    label: Text(s[0].toUpperCase() + s.substring(1)),
                    selected: _source == s,
                    onSelected: (_) => setState(() => _source = s),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (rows.isEmpty)
              const SiteEmpty(
                icon: LucideIcons.searchX,
                title: 'Aucun lien',
                message:
                    'Rien ne correspond, ou aucune fiche n’est encore publiée.',
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  color: SiteColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: SiteColors.line),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      rows[i],
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: SiteColors.sageSoft,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: 20, color: SiteColors.sageDeep),
  );
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.leading,
    required this.title,
    required this.url,
    required this.onCopy,
  });

  final Widget leading;
  final String title;
  final String url;
  final ValueChanged<String> onCopy;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onCopy(url),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: SiteColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  url.replaceFirst('https://', ''),
                  maxLines: 1,
                  style: const TextStyle(
                    color: SiteColors.sageDeep,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: () => onCopy(url),
            icon: const Icon(LucideIcons.copy, size: 16),
            label: const Text('Copier'),
          ),
        ],
      ),
    ),
  );
}
