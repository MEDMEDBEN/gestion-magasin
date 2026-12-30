import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/error/api_exception.dart';
import '../../../ui/breakpoints.dart';
import '../../../ui/navigation.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/theme/analytics_tokens.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart';
import '../../../ui/widgets/form_panel.dart';
import '../../../ui/widgets/page_kit.dart';
import '../../../ui/widgets/screen_state.dart';
import '../../auth/data/auth_models.dart';
import '../../catalog/application/catalog_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/catalog_screen.dart';
import '../../catalog/presentation/product_form.dart';
import '../../inventory/presentation/inventory_screen.dart';
import '../../scan/presentation/scan_screen.dart';
import '../application/dashboard_controller.dart';
import 'dashboard_sections.dart';

/// Tableau de bord (spec §21), refait le 2026-12-30 (demande MEDMEDBEN) :
/// barre de filtres collante, rangée de KPI, graphiques en grand, puis le
/// détail. L'essentiel se lit en 5 secondes.
///
/// Ce que l'écran affiche vient du serveur : un bloc absent est un bloc que ce
/// compte n'a pas le droit de voir, jamais remplacé par un zéro. Le CA et la
/// marge d'une PÉRIODE ne sont lus que par l'admin (rapport d'activité) ; les
/// autres comptes gardent le résumé du jour. Les raccourcis restent proposés
/// hors réseau (la vente hors ligne fonctionne).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desktop = isDesktopWidth(MediaQuery.sizeOf(context).width);
    final margin = desktop ? Space.xl : Space.lg;
    final summary = ref.watch(dashboardSummaryProvider);
    final admin = user.hasRole('ADMIN');
    final colors = AmpereColors.of(context);
    final first = user.fullName.split(' ').first;

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          desktop ? 'Tableau de bord' : 'Bonjour $first',
          style: (desktop ? AmpereType.h1 : AmpereType.h3).copyWith(
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          desktop
              ? 'Bonjour $first · ${formatDate(DateTime.now())}'
              : formatDate(DateTime.now()),
          style: AmpereType.bodyDesktop.copyWith(color: colors.ink3),
        ),
      ],
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, Space.xl, margin, Space.sm),
          sliver: SliverToBoxAdapter(
            child: desktop
                ? Row(
                    children: [
                      Expanded(child: title),
                      _Shortcuts(user: user, desktop: desktop),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      const SizedBox(height: Space.md),
                      _Shortcuts(user: user, desktop: desktop),
                    ],
                  ),
          ),
        ),
        // Période et comparaison : l'admin seul a des chiffres de période.
        if (admin)
          SliverPersistentHeader(
            pinned: true,
            delegate: PinnedBarDelegate(
              padding: EdgeInsets.symmetric(horizontal: margin),
              child: AnalyticsFilterBar(
                period: ref.watch(dashboardPeriodProvider),
                onPeriod: ref.read(dashboardPeriodProvider.notifier).set,
                compare: ref.watch(dashboardCompareProvider),
                onCompare: ref.read(dashboardCompareProvider.notifier).set,
              ),
            ),
          ),
        SliverPadding(
          padding: withNavBar(
            context,
            EdgeInsets.fromLTRB(margin, Space.md, margin, Space.xxl),
          ),
          sliver: SliverList.list(
            children: [
              // Rôle STOCK (demande MEDMEDBEN du 2026-11-15) : ce qu'il faut
              // compter aujourd'hui, en tête du tableau de bord.
              if (InventoryRights(user).canCount) ...[
                CountSuggestionsCard(rights: InventoryRights(user)),
                const SizedBox(height: Space.lg),
              ],
              switch (summary) {
                AsyncLoading() => const Column(
                  children: [
                    KpiSkeletonRow(count: 4),
                    SizedBox(height: Space.lg),
                    AnalyticsCard(child: ChartSkeleton()),
                  ],
                ),
                AsyncError(:final error) => _SummaryError(error: error),
                AsyncValue(:final value?) =>
                  admin
                      ? AdminDashboard(summary: value, user: user)
                      : StaffDashboard(summary: value, user: user),
              },
            ],
          ),
        ),
      ],
    );
  }
}

/// Le résumé n'a pas pu être lu. Il manque des CHIFFRES, pas l'application :
/// les raccourcis au-dessus restent utilisables.
class _SummaryError extends ConsumerWidget {
  const _SummaryError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = error;
    final offline = failure is ApiException && failure.isOffline;
    return AmpereInlineAlert(
      tone: offline ? StatusTone.warn : StatusTone.error,
      message: offline
          ? 'Hors ligne : le résumé du jour n’est pas à jour. Les raccourcis '
                'ci-dessus fonctionnent, ce qui est saisi partira à la '
                'synchronisation.'
          : failure is ApiException
          ? failure.userMessage
          // Jamais le `toString()` d'une exception à l'écran (§8).
          : 'Le résumé du jour n’a pas pu être chargé.',
      action: TextButton(
        onPressed: () => ref.invalidate(dashboardSummaryProvider),
        child: const Text('Réessayer'),
      ),
    );
  }
}

/// Actions du quotidien, dérivées des DROITS comme le menu (§6) : le scanner
/// n'apparaît que là où il y a une caméra.
class _Shortcuts extends ConsumerWidget {
  const _Shortcuts({required this.user, required this.desktop});

  final AuthUser user;
  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = destinationsFor(
      user,
    ).where((d) => !(desktop && d.mobileOnly)).map((d) => d.label).toSet();
    // Seulement ce qu'on COMMENCE ici (spec §21 : nouvelle vente, scanner).
    // Le reste du menu est déjà à une tape, et les chiffres ci-dessous sont
    // eux-mêmes cliquables : rejouer toute la navigation ici la surchargerait.
    // Téléphone : le Stock aussi, à une tape (demande MEDMEDBEN du
    // 2026-12-02).
    final wanted = ['Vente', 'Scanner', if (!desktop) 'Stock'];
    final shortcuts = [
      for (final label in wanted)
        if (available.contains(label)) label,
    ];
    // Ajout rapide d'un produit (demande MEDMEDBEN du 2026-10-05) : mêmes
    // droits que la création au catalogue (ADMIN + product.write).
    final rights = CatalogRights(user);
    final canAdd = rights.canWriteProducts;
    if (shortcuts.isEmpty && !canAdd) return const SizedBox.shrink();

    // Téléphone : des boutons RONDS avec leur libellé dessous, comme les
    // actions d'une application bancaire (« Envoyer », « Recevoir »…).
    if (!desktop) {
      return Row(
        children: [
          for (final label in shortcuts)
            Expanded(
              child: _RoundAction(
                icon: switch (label) {
                  'Vente' => LucideIcons.plus,
                  'Stock' => LucideIcons.boxes,
                  _ => LucideIcons.scanBarcode,
                },
                label: label == 'Vente' ? 'Nouvelle vente' : label,
                primary: label == 'Vente',
                onTap: () => goToDestination(ref, label),
              ),
            ),
          if (canAdd)
            Expanded(
              child: _RoundAction(
                icon: LucideIcons.packagePlus,
                label: 'Ajout rapide produit',
                onTap: () => quickAddProduct(context, ref, rights),
              ),
            ),
        ],
      );
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final label in shortcuts)
          if (label == 'Vente')
            FilledButton.icon(
              onPressed: () => goToDestination(ref, label),
              icon: const Icon(LucideIcons.plus, size: 17),
              label: const Text('Nouvelle vente'),
            )
          else
            // Action secondaire : une seule action PRINCIPALE par écran (§7).
            OutlinedButton.icon(
              onPressed: () => goToDestination(ref, label),
              icon: const Icon(LucideIcons.scanBarcode, size: 17),
              label: Text(label),
            ),
        if (canAdd)
          OutlinedButton.icon(
            onPressed: () => quickAddProduct(context, ref, rights),
            icon: const Icon(LucideIcons.packagePlus, size: 17),
            label: const Text('Ajout rapide produit'),
          ),
      ],
    );
  }
}

/// Ajout rapide : sur téléphone, on scanne d'abord le code-barres (un produit
/// déjà connu s'ouvre au lieu d'être recréé) ; sinon, ou si l'on préfère, la
/// fiche s'ouvre directement pour saisir le nom.
Future<void> quickAddProduct(
  BuildContext context,
  WidgetRef ref,
  CatalogRights rights,
) async {
  String? barcode;
  if (scannerSupported) {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.scanBarcode),
              title: const Text('Scanner le code-barres'),
              onTap: () => Navigator.of(context).pop('scan'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.pencil),
              title: const Text('Saisir le nom'),
              onTap: () => Navigator.of(context).pop('name'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'scan') {
      barcode = await scanWithCamera(context);
      if (barcode == null || !context.mounted) return;
    }
  }
  final products = ref.read(activeProductsProvider).value ?? const [];
  final known = barcode == null
      ? null
      : products.where((p) => p.barcode == barcode).firstOrNull;
  if (known != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Déjà au catalogue : ${known.name}')),
    );
  }
  final saved = await openFormPanel<Product>(
    context,
    ProductForm(
      existing: known,
      initialBarcode: barcode,
      canEdit: rights.canWriteProducts,
      canDisable: rights.canDisableProducts,
      canReadStock: rights.canReadStock,
      canReadSuppliers: rights.canReadSuppliers,
      canSetPrices: rights.canSetPrices,
    ),
    centered: true,
  );
  if (saved == null || saved == known || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        known == null
            ? '${saved.name} créé — code-barres ${saved.barcode}.'
            : '${saved.name} mis à jour.',
      ),
    ),
  );
}

/// Action ronde (téléphone) : pastille, libellé court dessous.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary ? colors.accent : colors.surface,
                border: primary ? null : Border.all(color: colors.line),
              ),
              child: Icon(
                icon,
                size: 22,
                color: primary ? colors.onAccent : colors.accent,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AmpereType.meta.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
