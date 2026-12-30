import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../theme/ampere_colors.dart';
import '../../theme/ampere_typography.dart';
import '../../theme/analytics_tokens.dart';
import '../period_filter.dart';

/// Briques des pages d'analyse (Tableau de bord, Rapports — demande MEDMEDBEN
/// du 2026-12-30) : cartes à bord fin sans ombre, KPI avec variation et
/// sparkline, barre de filtres collante, grille de 12 colonnes, squelettes.

/// Carte d'analyse : bordure de 1 px, coins moyens, aucun relief. Titre et
/// action discrète en haut à droite.
class AnalyticsCard extends StatelessWidget {
  const AnalyticsCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.action,
    this.padding = const EdgeInsets.all(Space.xl),
  });

  final String? title;
  final String? subtitle;
  final Widget? action;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AmpereGeometry.cardRadiusDesktop),
        border: Border.all(color: c.line, width: AmpereGeometry.borderWidth),
      ),
      child: Padding(
        padding: compact ? const EdgeInsets.all(Space.lg) : padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title!, style: AmpereType.h4.copyWith(color: c.ink)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: AmpereType.metaDesktop.copyWith(
                              color: c.ink3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(width: Space.sm),
                    action!,
                  ],
                ],
              ),
              const SizedBox(height: Space.lg),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Titre de section de page (au-dessus d'un groupe de cartes).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm, bottom: Space.md),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: AmpereType.h3.copyWith(color: c.ink)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Grille de 12 colonnes : chaque enfant occupe `span` colonnes au poste ;
/// sous 900 px, toute la largeur (les graphiques prennent la ligne).
class GridItem {
  const GridItem(this.child, {this.span = 12});

  final Widget child;
  final int span;
}

class Grid12 extends StatelessWidget {
  const Grid12({super.key, required this.items, this.gap = Space.lg});

  final List<GridItem> items;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 900;
      final column = (box.maxWidth - gap * 11) / 12;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(
              width: wide
                  ? column * item.span + gap * (item.span - 1)
                  : box.maxWidth,
              child: item.child,
            ),
        ],
      );
    },
  );
}

/// Variation d'une grandeur par rapport à la période précédente.
///
/// `higherIsBetter` dit le SENS réel : une baisse des retours est verte.
/// La couleur ne porte jamais seule l'information : flèche et signe aussi.
class Delta {
  const Delta(this.current, this.previous, {this.higherIsBetter = true});

  final int current;
  final int previous;
  final bool higherIsBetter;

  /// Pourcentage arrondi, `null` sans base (période précédente à 0).
  int? get percent => previous == 0
      ? null
      : ((current - previous) * 100 / previous.abs()).round();

  bool get up => current > previous;
  bool get flat => current == previous;
  bool get good => flat || (up == higherIsBetter);
}

class DeltaBadge extends StatelessWidget {
  const DeltaBadge({super.key, required this.delta, this.suffix});

  final Delta delta;

  /// « vs période préc. » (masqué sur les cartes étroites).
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final pct = delta.percent;
    final color = delta.flat
        ? c.ink3
        : delta.good
        ? c.ok
        : c.error;
    final icon = delta.flat
        ? Icons.remove_rounded
        : delta.up
        ? Icons.arrow_upward_rounded
        : Icons.arrow_downward_rounded;
    final text = pct == null
        ? (delta.flat ? '=' : 'nouveau')
        : '${pct > 0 ? '+' : ''}$pct %';
    return Semantics(
      label:
          '${delta.flat ? 'Stable' : delta.up ? 'En hausse' : 'En baisse'} '
          '${pct == null ? '' : '${pct.abs()} pour cent'}'
          '${suffix == null ? '' : ' $suffix'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 2),
          Text(
            text,
            style: AmpereType.metaDesktop.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontFeatures: AmpereType.tabular,
            ),
          ),
          if (suffix != null) ...[
            const SizedBox(width: Space.xs),
            Flexible(
              child: Text(
                suffix!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AmpereType.metaDesktop.copyWith(color: c.ink3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Entier qui compte jusqu'à sa valeur (300 ms), puis d'une valeur à l'autre.
/// Entier de bout en bout : un montant ne passe jamais par un `double`.
class CountUpText extends StatelessWidget {
  const CountUpText({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });

  final int value;
  final String Function(int value) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    tween: IntTween(begin: 0, end: value),
    duration: AnalyticsMotion.of(context, AnalyticsMotion.count),
    curve: AnalyticsMotion.curve,
    builder: (context, v, _) =>
        Text(format(v), maxLines: 1, style: style, semanticsLabel: format(value)),
  );
}

/// Courbe fine sans axes ni interaction (tendance d'un KPI).
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.color, this.height = 28});

  final List<int> values;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    final c = AmpereColors.of(context);
    final stroke = color ?? c.accent;
    var lo = values.first, hi = values.first;
    for (final v in values) {
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    final pad = hi == lo ? 1.0 : (hi - lo) * 0.1;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: LineChart(
          duration: AnalyticsMotion.of(context, AnalyticsMotion.base),
          LineChartData(
            minY: lo - pad,
            maxY: hi + pad,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: const FlTitlesData(show: false),
            lineTouchData: const LineTouchData(enabled: false),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (final (i, v) in values.indexed)
                    FlSpot(i.toDouble(), v.toDouble()),
                ],
                isCurved: true,
                preventCurveOverShooting: true,
                barWidth: 1.5,
                color: stroke,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: stroke.withValues(alpha: 0.08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Carte KPI : libellé court, grande valeur qui compte, variation vs la
/// période précédente, sparkline fine. Cliquable si `onTap`.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.format,
    this.delta,
    this.trend = const [],
    this.hint,
    this.hintTone,
    this.highlight = false,
    this.onTap,
    this.valueText,
  });

  final String label;

  /// Valeur entière (centimes, nombre…) formatée par [format].
  final int value;
  final String Function(int value) format;

  /// Remplace la valeur (ex. « — » quand elle est inconnue, jamais « 0 »).
  final String? valueText;
  final Delta? delta;
  final List<int> trend;
  final String? hint;

  /// Couleur d'état du texte d'aide (sens seulement, jamais décoratif).
  final StatusTone? hintTone;

  /// La valeur clé de la rangée, en accent.
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final valueStyle = AmpereType.numeric.copyWith(
      color: highlight ? c.accent : c.ink,
      fontSize: 26,
      letterSpacing: -0.5,
    );
    final body = Padding(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AmpereType.metaDesktop.copyWith(
              color: c.ink3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: Space.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: valueText != null
                ? Text(valueText!, style: valueStyle)
                : CountUpText(value: value, format: format, style: valueStyle),
          ),
          const SizedBox(height: Space.xs),
          SizedBox(
            height: 18,
            child: Row(
              children: [
                if (delta != null)
                  Flexible(
                    child: DeltaBadge(delta: delta!, suffix: 'vs préc.'),
                  )
                else if (hint != null)
                  Flexible(
                    child: Text(
                      hint!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.metaDesktop.copyWith(
                        color: hintTone?.foreground(c) ?? c.ink3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (delta != null && hint != null)
            Text(
              hint!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AmpereType.metaDesktop.copyWith(
                color: hintTone?.foreground(c) ?? c.ink3,
              ),
            ),
          const SizedBox(height: Space.sm),
          Sparkline(values: trend, color: highlight ? c.accent : c.ink3),
        ],
      ),
    );
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AmpereGeometry.cardRadiusDesktop),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Rangée de KPI : 6 au plus par ligne au poste, 2 colonnes puis 1 sur petit
/// écran. Les plus importants d'abord (à gauche).
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = children.length;
      final perRow = box.maxWidth >= 1100
          ? (n > 6 ? 6 : n)
          : box.maxWidth >= 720
          ? (n > 3 ? 3 : n)
          : box.maxWidth >= 340
          ? 2
          : 1;
      const gap = Space.md;
      final width = (box.maxWidth - gap * (perRow - 1)) / perRow;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final c in children) SizedBox(width: width, child: c)],
      );
    },
  );
}

/// Bloc gris immobile (chargement) : pas de scintillement en boucle.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.height = 16, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(
      color: AmpereColors.of(context).surface2,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

/// Squelette d'une carte de graphique.
class ChartSkeleton extends StatelessWidget {
  const ChartSkeleton({super.key, this.height = 220});

  final double height;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SkeletonBlock(width: 140),
      const SizedBox(height: Space.lg),
      SkeletonBlock(height: height),
    ],
  );
}

/// Squelette de la rangée de KPI.
class KpiSkeletonRow extends StatelessWidget {
  const KpiSkeletonRow({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) => KpiGrid(
    children: [
      for (var i = 0; i < count; i++)
        const AnalyticsCard(
          padding: EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(height: 10, width: 80),
              SizedBox(height: Space.md),
              SkeletonBlock(height: 24, width: 120),
              SizedBox(height: Space.md),
              SkeletonBlock(height: 28),
            ],
          ),
        ),
    ],
  );
}

/// Message clair quand il n'y a rien à montrer.
class AnalyticsEmpty extends StatelessWidget {
  const AnalyticsEmpty({super.key, required this.message, this.height = 160});

  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return SizedBox(
      height: height,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.chartNoAxesColumn, size: 22, color: c.ink3),
            const SizedBox(height: Space.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AmpereType.bodyDesktop.copyWith(color: c.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Raccourcis de période de la barre de filtres.
List<(String, HistoryPeriod)> periodPresets() {
  final today = DateUtils.dateOnly(DateTime.now());
  return [
    ('Aujourd’hui', singleDay(today)),
    ('7 j', lastDays(7)),
    ('30 j', lastDays(30)),
    (
      'Ce mois',
      (from: isoDay(DateTime(today.year, today.month)), to: isoDay(today)),
    ),
    ('12 mois', lastDays(365)),
  ];
}

/// La période juste avant `period`, de même longueur (comparaison).
HistoryPeriod previousPeriod(HistoryPeriod period) {
  final from = DateTime.tryParse(period.from ?? '');
  final to = DateTime.tryParse(period.to ?? '') ?? from;
  if (from == null || to == null) return period;
  final days = to.difference(from).inDays + 1;
  final end = from.subtract(const Duration(days: 1));
  final start = end.subtract(Duration(days: days - 1));
  return (from: isoDay(start), to: isoDay(end));
}

/// Barre de filtres compacte : période (raccourcis + dates précises),
/// comparaison avec la période précédente, puis les actions (export…).
class AnalyticsFilterBar extends StatelessWidget {
  const AnalyticsFilterBar({
    super.key,
    required this.period,
    required this.onPeriod,
    this.compare,
    this.onCompare,
    this.trailing = const [],
  });

  final HistoryPeriod period;
  final ValueChanged<HistoryPeriod> onPeriod;
  final bool? compare;
  final ValueChanged<bool>? onCompare;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final presets = periodPresets();
    final custom = !presets.any((p) => p.$2 == period);
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (label, value) in presets) ...[
                    _PeriodChip(
                      label: label,
                      selected: value == period,
                      onTap: () => onPeriod(value),
                    ),
                    const SizedBox(width: Space.xs),
                  ],
                  const SizedBox(width: Space.xs),
                  Theme(
                    data: Theme.of(context).copyWith(
                      outlinedButtonTheme: OutlinedButtonThemeData(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          foregroundColor: custom ? c.accent : c.ink2,
                          side: BorderSide(color: custom ? c.accent : c.line),
                        ),
                      ),
                    ),
                    child: PeriodFilter(
                      value: period,
                      allowAll: false,
                      onChanged: onPeriod,
                    ),
                  ),
                  if (compare != null && onCompare != null) ...[
                    const SizedBox(width: Space.sm),
                    FilterChip(
                      avatar: Icon(
                        LucideIcons.arrowLeftRight,
                        size: 14,
                        color: compare! ? c.accent : c.ink3,
                      ),
                      label: const Text('Comparer'),
                      tooltip: 'Comparer à la période précédente',
                      selected: compare!,
                      showCheckmark: false,
                      onSelected: onCompare,
                    ),
                  ],
                ],
              ),
            ),
          ),
          ...trailing,
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.accentBg : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.accent : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AnalyticsMotion.of(context, AnalyticsMotion.fast),
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AmpereType.bodyStrong.copyWith(
                color: selected ? c.accent : c.ink2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// En-tête collant (barre de filtres) d'un `CustomScrollView`.
class PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  PinnedBarDelegate({required this.child, required this.padding});

  final Widget child;
  final EdgeInsets padding;

  static const double height = 64;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final c = AmpereColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(
          bottom: BorderSide(
            color: overlaps || shrinkOffset > 0 ? c.line : Colors.transparent,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(padding.left, 4, padding.right, 4),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(PinnedBarDelegate old) =>
      old.child != child || old.padding != padding;
}

/// « 12,5 k », « 1,2 M » (DA) pour les axes. Affichage seul.
String compactDA(int centimes) {
  final da = centimes / 100;
  String one(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  if (da.abs() >= 1000000) return '${one(da / 1000000)} M';
  if (da.abs() >= 1000) return '${one(da / 1000)} k';
  return da.toStringAsFixed(0);
}

/// « 30/12 » depuis « 2026-12-30 ».
String shortIsoDay(String day) =>
    formatIsoDay(day).split('/').take(2).join('/');
