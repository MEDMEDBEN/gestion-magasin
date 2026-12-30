import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../theme/ampere_colors.dart';
import '../../theme/ampere_typography.dart';
import '../../theme/analytics_tokens.dart';
import 'analytics_kit.dart';

/// Graphiques des pages d'analyse : axes discrets (pas de cadre, grille
/// horizontale très légère), lignes de 2 px, points au survol seulement,
/// comparaison en pointillés gris, légende qui masque une série au clic.
/// Les montants restent des entiers ; les `double` ne servent qu'au tracé.

/// Une série d'une courbe.
class ChartSeries {
  const ChartSeries({
    required this.label,
    required this.values,
    required this.color,
    this.dashed = false,
    this.area = false,
  });

  final String label;
  final List<int> values;
  final Color color;

  /// Comparaison (période précédente) : pointillés.
  final bool dashed;

  /// Aire légère sous la courbe (série principale).
  final bool area;
}

/// Courbe d'évolution, plusieurs séries alignées sur les mêmes jours.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.labels,
    required this.series,
    required this.format,
    this.height = 240,
    this.tooltipLabels,
    this.semanticLabel,
  });

  /// Étiquette de l'axe horizontal de chaque point (« 30/12 »).
  final List<String> labels;

  /// Titre de l'infobulle de chaque point (« Lun. 30/12/2026 »).
  final List<String>? tooltipLabels;
  final List<ChartSeries> series;
  final String Function(int value) format;
  final double height;
  final String? semanticLabel;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  final _hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final visible = [
      for (final s in widget.series)
        if (!_hidden.contains(s.label)) s,
    ];
    final n = widget.labels.length;
    var lo = 0, hi = 0;
    for (final s in visible) {
      for (final v in s.values) {
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
    }
    final maxY = hi <= 0 ? 100.0 : hi * 1.15;
    final minY = lo < 0 ? lo * 1.15 : 0.0;
    final span = maxY - minY;
    final step = n <= 7 ? 1 : (n / 6).ceil();
    final titles = widget.tooltipLabels ?? widget.labels;

    return Semantics(
      label: widget.semanticLabel,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.series.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.md),
              child: Wrap(
                spacing: Space.md,
                runSpacing: Space.xs,
                children: [
                  for (final s in widget.series)
                    LegendToggle(
                      label: s.label,
                      color: s.color,
                      dashed: s.dashed,
                      active: !_hidden.contains(s.label),
                      onTap: () => setState(() {
                        if (_hidden.contains(s.label)) {
                          _hidden.remove(s.label);
                        } else if (visible.length > 1) {
                          _hidden.add(s.label);
                        }
                      }),
                    ),
                ],
              ),
            ),
          SizedBox(
            height: widget.height,
            child: n == 0
                ? const AnalyticsEmpty(message: 'Aucune donnée sur la période.')
                : Padding(
                    padding: const EdgeInsets.only(right: Space.md),
                    child: LineChart(
                      duration: AnalyticsMotion.of(context, AnalyticsMotion.base),
                      curve: AnalyticsMotion.curve,
                      LineChartData(
                        minX: 0,
                        maxX: n < 2 ? 1.0 : (n - 1).toDouble(),
                        minY: minY,
                        maxY: maxY,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: span / 4,
                          getDrawingHorizontalLine: (_) =>
                              FlLine(color: c.lineSoft, strokeWidth: 1),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(),
                          rightTitles: const AxisTitles(),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 48,
                              interval: span / 4,
                              getTitlesWidget: (value, meta) =>
                                  value == meta.max
                                  ? const SizedBox.shrink()
                                  : Text(
                                      widget.format(value.round()),
                                      style: AmpereType.metaDesktop.copyWith(
                                        color: c.ink3,
                                        fontFeatures: AmpereType.tabular,
                                      ),
                                    ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 1,
                              reservedSize: 26,
                              getTitlesWidget: (value, meta) {
                                final i = value.round();
                                final last = i == n - 1;
                                final shown =
                                    last ||
                                    (i % step == 0 &&
                                        (step == 1 || n - 1 - i > step ~/ 2));
                                if (i < 0 || i >= n || !shown) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    widget.labels[i],
                                    style: AmpereType.metaDesktop.copyWith(
                                      color: c.ink3,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineTouchData: LineTouchData(
                          getTouchedSpotIndicator: (bar, indexes) => [
                            for (final _ in indexes)
                              TouchedSpotIndicatorData(
                                FlLine(color: c.line, strokeWidth: 1),
                                FlDotData(
                                  getDotPainter: (spot, _, bar, _) =>
                                      FlDotCirclePainter(
                                        radius: 4,
                                        color: bar.color ?? c.accent,
                                        strokeWidth: 2,
                                        strokeColor: c.surface,
                                      ),
                                ),
                              ),
                          ],
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (_) => c.surface3,
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            tooltipPadding: const EdgeInsets.symmetric(
                              horizontal: Space.md,
                              vertical: Space.sm,
                            ),
                            getTooltipItems: (spots) => [
                              for (final (k, s) in spots.indexed)
                                LineTooltipItem(
                                  k == 0 ? '${titles[s.x.round()]}\n' : '',
                                  AmpereType.metaDesktop.copyWith(color: c.ink3),
                                  textAlign: TextAlign.left,
                                  children: [
                                    TextSpan(
                                      text: '${visible[s.barIndex].label} : ',
                                      style: AmpereType.metaDesktop.copyWith(
                                        color: c.ink2,
                                      ),
                                    ),
                                    TextSpan(
                                      text: widget.format(s.y.round()),
                                      style: AmpereType.bodyStrong.copyWith(
                                        color: visible[s.barIndex].dashed
                                            ? c.ink2
                                            : c.ink,
                                        fontFeatures: AmpereType.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        lineBarsData: [
                          for (final s in visible)
                            LineChartBarData(
                              spots: [
                                for (final (i, v) in s.values.indexed)
                                  if (i < n) FlSpot(i.toDouble(), v.toDouble()),
                              ],
                              isCurved: true,
                              curveSmoothness: 0.2,
                              preventCurveOverShooting: true,
                              barWidth: 2,
                              color: s.color,
                              dashArray: s.dashed ? const [5, 4] : null,
                              dotData: const FlDotData(show: false),
                              belowBarData: BarAreaData(
                                show: s.area,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    s.color.withValues(alpha: 0.14),
                                    s.color.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Élément de légende : pastille (pleine ou pointillée) et libellé ; un clic
/// masque ou remontre la série.
class LegendToggle extends StatelessWidget {
  const LegendToggle({
    super.key,
    required this.label,
    required this.color,
    required this.active,
    this.dashed = false,
    this.onTap,
  });

  final String label;
  final Color color;
  final bool active;
  final bool dashed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return Semantics(
      button: onTap != null,
      toggled: onTap == null ? null : active,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.xs,
            vertical: Space.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 16,
                height: 10,
                child: CustomPaint(
                  painter: _SwatchPainter(
                    color: active ? color : c.line,
                    dashed: dashed,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AmpereType.metaDesktop.copyWith(
                  color: active ? c.ink2 : c.ink3,
                  decoration: active ? null : TextDecoration.lineThrough,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 6) {
      final end = x + 3 > size.width ? size.width : x + 3;
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.color != color || old.dashed != dashed;
}

/// Une ligne de classement.
class RankItem {
  const RankItem({
    required this.label,
    required this.value,
    this.detail,
    this.onTap,
  });

  final String label;
  final int value;
  final String? detail;
  final VoidCallback? onTap;
}

/// Classement en barres horizontales : la première en accent, les autres en
/// gris ; chiffres alignés à droite.
class RankBars extends StatelessWidget {
  const RankBars({
    super.key,
    required this.items,
    required this.format,
    this.emptyMessage = 'Rien sur la période.',
  });

  final List<RankItem> items;
  final String Function(int value) format;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    if (items.isEmpty) return AnalyticsEmpty(message: emptyMessage, height: 120);
    final top = items.map((i) => i.value).fold<int>(0, (m, v) => v > m ? v : m);
    return Column(
      children: [
        for (final (i, item) in items.indexed)
          Semantics(
            label: '${i + 1}. ${item.label} : ${format(item.value)}'
                '${item.detail == null ? '' : ', ${item.detail}'}',
            excludeSemantics: true,
            button: item.onTap != null,
            child: InkWell(
              onTap: item.onTap,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AmpereType.bodyDesktop.copyWith(
                              color: c.ink,
                            ),
                          ),
                        ),
                        if (item.detail case final d?) ...[
                          Text(
                            d,
                            style: AmpereType.metaDesktop.copyWith(
                              color: c.ink3,
                              fontFeatures: AmpereType.tabular,
                            ),
                          ),
                          const SizedBox(width: Space.md),
                        ],
                        Text(
                          format(item.value),
                          style: AmpereType.bodyStrong.copyWith(
                            color: c.ink,
                            fontFeatures: AmpereType.tabular,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    MiniBar(
                      share: top <= 0 ? 0 : item.value / top,
                      color: i == 0 ? p.accent : p.muted.withValues(alpha: 0.55),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Barre fine aux bouts arrondis, qui s'allonge à l'apparition.
class MiniBar extends StatelessWidget {
  const MiniBar({super.key, required this.share, this.color, this.height = 6});

  final double share;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: share.clamp(0, 1).toDouble()),
      duration: AnalyticsMotion.of(context, AnalyticsMotion.base),
      curve: AnalyticsMotion.curve,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Stack(
          children: [
            Container(height: height, color: c.surface2),
            FractionallySizedBox(
              widthFactor: v,
              child: Container(height: height, color: color ?? c.accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une part d'une répartition.
class SharePart {
  const SharePart(this.label, this.value, {this.color, this.detail});

  final String label;
  final int value;
  final Color? color;
  final String? detail;
}

/// Répartition à 100 % en une barre empilée, puis la légende chiffrée.
/// Au-delà de 5 parts, les plus petites sont regroupées en « Autres ».
class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.parts,
    required this.format,
    this.maxParts = 6,
  });

  final List<SharePart> parts;
  final String Function(int value) format;
  final int maxParts;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    final positive = parts.where((x) => x.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (positive.isEmpty) {
      return const AnalyticsEmpty(message: 'Rien sur la période.', height: 120);
    }
    final shown = positive.length <= maxParts
        ? positive
        : [
            ...positive.take(maxParts - 1),
            SharePart(
              'Autres',
              positive.skip(maxParts - 1).fold(0, (s, x) => s + x.value),
              color: c.ink3,
            ),
          ];
    final total = shown.fold<int>(0, (s, x) => s + x.value);
    Color colorOf(int i) => shown[i].color ?? p.category(i);
    String pct(int v) => '${(v * 100 / total).round()} %';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  for (final (i, part) in shown.indexed) ...[
                    if (i > 0) SizedBox(width: 2, child: ColoredBox(color: c.surface)),
                    Expanded(
                      flex: (part.value * 1000 ~/ total).clamp(1, 1000),
                      child: ColoredBox(color: colorOf(i)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.lg),
        for (final (i, part) in shown.indexed)
          Semantics(
            label: '${part.label} : ${format(part.value)}, ${pct(part.value)}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colorOf(i),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      part.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AmpereType.bodyDesktop.copyWith(color: c.ink),
                    ),
                  ),
                  if (part.detail case final d?) ...[
                    Text(
                      d,
                      style: AmpereType.metaDesktop.copyWith(
                        color: c.ink3,
                        fontFeatures: AmpereType.tabular,
                      ),
                    ),
                    const SizedBox(width: Space.md),
                  ],
                  SizedBox(
                    width: 44,
                    child: Text(
                      pct(part.value),
                      textAlign: TextAlign.right,
                      style: AmpereType.metaDesktop.copyWith(
                        color: c.ink3,
                        fontFeatures: AmpereType.tabular,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  Text(
                    format(part.value),
                    style: AmpereType.bodyStrong.copyWith(
                      color: c.ink,
                      fontFeatures: AmpereType.tabular,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Anneau (2 à 5 parts) : total au centre, légende chiffrée dessous.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.parts,
    required this.centerLabel,
    this.size = 160,
  });

  final List<SharePart> parts;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    final total = parts.fold<int>(0, (s, x) => s + x.value);
    Color colorOf(int i) => parts[i].color ?? p.category(i);
    return Semantics(
      label:
          '$centerLabel : $total. ${parts.map((x) => '${x.label} ${x.value}').join(', ')}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  duration: AnalyticsMotion.of(context, AnalyticsMotion.base),
                  curve: AnalyticsMotion.curve,
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: size * 0.33,
                    startDegreeOffset: -90,
                    sections: [
                      if (total == 0)
                        PieChartSectionData(
                          value: 1,
                          color: c.surface2,
                          radius: size * 0.14,
                          showTitle: false,
                        )
                      else
                        for (final (i, part) in parts.indexed)
                          if (part.value > 0)
                            PieChartSectionData(
                              value: part.value.toDouble(),
                              color: colorOf(i),
                              radius: size * 0.14,
                              showTitle: false,
                            ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CountUpText(
                      value: total,
                      format: (v) => '$v',
                      style: AmpereType.h2.copyWith(
                        color: c.ink,
                        fontFeatures: AmpereType.tabular,
                      ),
                    ),
                    Text(
                      centerLabel,
                      style: AmpereType.metaDesktop.copyWith(color: c.ink3),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
          for (final (i, part) in parts.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colorOf(i),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      part.label,
                      style: AmpereType.bodyDesktop.copyWith(color: c.ink2),
                    ),
                  ),
                  Text(
                    '${part.value}',
                    style: AmpereType.bodyStrong.copyWith(
                      color: c.ink,
                      fontFeatures: AmpereType.tabular,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Carte de chaleur sur une ligne (ex. jours de la semaine) : intensité en
/// couleur séquentielle ET valeur écrite dans la case.
class HeatStrip extends StatelessWidget {
  const HeatStrip({
    super.key,
    required this.labels,
    required this.values,
    required this.format,
  });

  final List<String> labels;
  final List<int> values;
  final String Function(int value) format;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    final top = values.fold<int>(0, (m, v) => v > m ? v : m);
    final best = top <= 0 ? -1 : values.indexOf(top);
    return Row(
      children: [
        for (final (i, v) in values.indexed) ...[
          if (i > 0) const SizedBox(width: Space.xs),
          Expanded(
            child: Semantics(
              label: '${labels[i]} : ${format(v)}${i == best ? ', le plus fort' : ''}',
              excludeSemantics: true,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: AnalyticsMotion.of(context, AnalyticsMotion.base),
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: top <= 0 ? p.track : p.sequential(v / top),
                      borderRadius: BorderRadius.circular(8),
                      border: i == best
                          ? Border.all(color: c.ink, width: 1.5)
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          format(v),
                          style: AmpereType.metaDesktop.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: AmpereType.tabular,
                            color: top > 0 && v / top > 0.55
                                ? c.onAccent
                                : c.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    labels[i],
                    style: AmpereType.metaDesktop.copyWith(
                      color: i == best ? c.ink : c.ink3,
                      fontWeight: i == best ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
