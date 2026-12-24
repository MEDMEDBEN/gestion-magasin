import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/money.dart';
import '../data/site_api.dart';
import 'site_theme.dart';

/// En-tête de l'espace : dégradé sauge, chiffres clés, « Nouvelle fiche ».
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, required this.publications, this.onCreate});

  final List<SitePublication> publications;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    int count(bool Function(SitePublication) test) =>
        publications.where(test).length;
    final figures = [
      ('Publiées', count((p) => p.status == SiteStatus.published)),
      ('Brouillons', count((p) => p.status == SiteStatus.draft)),
      ('En promo', count((p) => p.activePromo != null)),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        gradient: siteGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: SiteColors.sageDeep.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(LucideIcons.store, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Boutique en ligne',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      'LOOKMAN ELEC · fiches produit du site',
                      style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (label, value) in figures)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$value ',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        TextSpan(
                          text: label,
                          style: const TextStyle(
                            color: Color(0xDDFFFFFF),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (onCreate != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: SiteColors.sageDeep,
                  ),
                  onPressed: onCreate,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Nouvelle fiche'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pastille d'état (Publié / Brouillon / Masqué).
class SiteStatusPill extends StatelessWidget {
  const SiteStatusPill({super.key, required this.status});

  final SiteStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      SiteStatus.published => (SiteColors.sageDeep, Colors.white),
      SiteStatus.draft => (Colors.white, SiteColors.mid),
      SiteStatus.hidden => (SiteColors.ink, Colors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6)],
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Photo d'une fiche (chargée à la demande), ou un fond sauge. ENTIÈRE sur
/// fond blanc par défaut, comme le site l'affiche (2026-12-24).
class SitePhoto extends ConsumerWidget {
  const SitePhoto({
    super.key,
    required this.imageId,
    this.fit = BoxFit.contain,
  });

  final String? imageId;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = imageId;
    final placeholder = Container(
      color: SiteColors.sageSoft,
      alignment: Alignment.center,
      child: const Icon(LucideIcons.image, color: SiteColors.sage, size: 32),
    );
    if (id == null) return placeholder;
    return switch (ref.watch(siteImageProvider(id))) {
      AsyncData(:final value) => ColoredBox(
        color: Colors.white,
        child: Image.memory(value, fit: fit, gaplessPlayback: true),
      ),
      AsyncError() => placeholder,
      _ => Container(
        color: SiteColors.sageSoft,
        alignment: Alignment.center,
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: SiteColors.sage,
          ),
        ),
      ),
    };
  }
}

/// Une fiche en carte : photo, état, promo, titre, prix.
class PublicationCard extends StatelessWidget {
  const PublicationCard({
    super.key,
    required this.publication,
    required this.onTap,
  });

  final SitePublication publication;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = publication;
    final promo = p.activePromo;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SitePhoto(
                    imageId: p.imageIds.isEmpty ? null : p.imageIds.first,
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: SiteStatusPill(status: p.status),
                  ),
                  if (promo != null)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SiteColors.gold,
                          borderRadius: BorderRadius.circular(20),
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
                    ),
                  // Lien de la page, à poster sur les réseaux.
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: IconButton.filled(
                      tooltip: 'Copier le lien de la page',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.92),
                        foregroundColor: SiteColors.sageDeep,
                      ),
                      onPressed: () => copySiteLink(context, p),
                      icon: const Icon(LucideIcons.link, size: 17),
                    ),
                  ),
                  if (!p.productActive)
                    Positioned(
                      left: 10,
                      bottom: 10,
                      child: _warn('Article désactivé'),
                    )
                  else if (p.price == null)
                    Positioned(left: 10, bottom: 10, child: _warn('Sans prix')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: siteDisplay.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.category ?? 'Sans catégorie',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SiteColors.mid,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Prix barré DESSOUS : il ne se coupe jamais sur téléphone.
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.price == null
                            ? '—'
                            : formatDA(p.promoPrice ?? p.price!),
                        style: const TextStyle(
                          color: SiteColors.sageDeep,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (promo != null && p.price != null)
                        Text(
                          formatDA(p.price!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SiteColors.mid,
                            fontSize: 12,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _warn(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: SiteColors.danger,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// État vide / erreur de l'espace.
class SiteEmpty extends StatelessWidget {
  const SiteEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: SiteColors.sageSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: SiteColors.sageDeep, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: siteDisplay.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: SiteColors.mid, height: 1.45),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    ),
  );
}

/// Copie le lien de la page de l'article (à poster sur les réseaux).
Future<void> copySiteLink(BuildContext context, SitePublication p) async {
  await Clipboard.setData(ClipboardData(text: siteProductUrl(p.slug)));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        p.status == SiteStatus.published
            ? 'Lien copié : ${siteProductUrl(p.slug)}'
            : 'Lien copié — publiez la fiche pour qu’il s’ouvre sur le site.',
      ),
    ),
  );
}
