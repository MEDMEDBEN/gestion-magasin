import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/dates.dart';
import '../../../core/money.dart';
import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';
import '../../../ui/theme/analytics_tokens.dart';
import '../../../ui/widgets/analytics/analytics_charts.dart';
import '../../../ui/widgets/analytics/analytics_kit.dart';
import '../../business_reports/data/business_report_models.dart';
import '../application/dashboard_analysis.dart';

/// « Et si… » (refonte du 2026-12-30) : trois curseurs — prix, volume,
/// remise — et les chiffres de la période se recalculent en direct, la courbe
/// simulée en accent sur la réelle en gris, l'écart chiffré. Rien n'est
/// enregistré : c'est une projection sur la période affichée.
class SalesSimulationCard extends StatefulWidget {
  const SalesSimulationCard({
    super.key,
    required this.report,
    required this.days,
  });

  final SalesReport report;
  final List<String> days;

  @override
  State<SalesSimulationCard> createState() => _SalesSimulationCardState();
}

class _SalesSimulationCardState extends State<SalesSimulationCard> {
  SimulationLevers _levers = const SimulationLevers();

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final p = ChartPalette.of(context);
    final totals = widget.report.totals;
    final real = simulate(totals, const SimulationLevers());
    final sim = simulate(totals, _levers);
    final realDays = seriesOf(
      widget.report.byDay,
      widget.days,
      (d) => d.revenueHt,
    );
    final simDays = [for (final v in realDays) _levers.revenue(v)];
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final sliders = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Lever(
          label: 'Prix de vente',
          value: _levers.price,
          min: -20,
          max: 20,
          onChanged: (v) => setState(() => _levers = _levers.copyWith(price: v)),
        ),
        _Lever(
          label: 'Articles vendus',
          value: _levers.volume,
          min: -30,
          max: 30,
          onChanged: (v) =>
              setState(() => _levers = _levers.copyWith(volume: v)),
        ),
        _Lever(
          label: 'Remise moyenne',
          value: _levers.discount,
          min: 0,
          max: 15,
          signed: false,
          onChanged: (v) =>
              setState(() => _levers = _levers.copyWith(discount: v)),
        ),
      ],
    );

    final figures = Wrap(
      spacing: Space.xl,
      runSpacing: Space.md,
      children: [
        _Outcome(label: 'CA simulé', real: real.revenue, sim: sim.revenue),
        _Outcome(label: 'Marge simulée', real: real.margin, sim: sim.margin),
        _Outcome(label: 'Panier moyen', real: real.basket, sim: sim.basket),
      ],
    );

    final chart = widget.days.length < 2
        ? const SizedBox.shrink()
        : TrendChart(
            height: 180,
            labels: [for (final d in widget.days) shortIsoDay(d)],
            tooltipLabels: [for (final d in widget.days) formatIsoDay(d)],
            format: compactDA,
            semanticLabel: 'Chiffre d’affaires réel et simulé par jour.',
            series: [
              ChartSeries(
                label: 'Simulé',
                values: simDays,
                color: p.accent,
                area: true,
              ),
              ChartSeries(label: 'Réel', values: realDays, color: p.muted),
            ],
          );

    return AnalyticsCard(
      title: 'Simulation',
      subtitle: 'Et si les prix, le volume ou les remises changeaient ?',
      action: TextButton.icon(
        onPressed: _levers.isNeutral
            ? null
            : () => setState(() => _levers = const SimulationLevers()),
        icon: const Icon(LucideIcons.rotateCcw, size: 15),
        label: const Text('Revenir au réel'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: sliders),
                const SizedBox(width: Space.xl),
                Expanded(flex: 7, child: figures),
              ],
            )
          else ...[
            sliders,
            const SizedBox(height: Space.lg),
            figures,
          ],
          const SizedBox(height: Space.lg),
          chart,
          const SizedBox(height: Space.sm),
          Text(
            'Projection sur la période affichée : le coût d’achat suit le '
            'volume, pas le prix. Rien n’est enregistré.',
            style: AmpereType.metaDesktop.copyWith(color: c.ink3),
          ),
        ],
      ),
    );
  }
}

class _Lever extends StatelessWidget {
  const _Lever({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.signed = true,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final bool signed;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final text = '${signed && value > 0 ? '+' : ''}$value %';
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AmpereType.bodyDesktop.copyWith(color: c.ink2),
                ),
              ),
              Text(
                text,
                style: AmpereType.bodyStrong.copyWith(
                  color: value == 0 ? c.ink3 : c.accent,
                  fontFeatures: AmpereType.tabular,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: c.accent,
              inactiveTrackColor: c.surface3,
              thumbColor: c.accent,
              overlayColor: c.accent.withValues(alpha: 0.12),
            ),
            child: Slider(
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              label: text,
              semanticFormatterCallback: (_) => '$label $text',
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Valeur simulée, la réelle dessous et l'écart (montant et %).
class _Outcome extends StatelessWidget {
  const _Outcome({required this.label, required this.real, required this.sim});

  final String label;
  final Money? real;
  final Money? sim;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final r = real, s = sim;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AmpereType.metaDesktop.copyWith(
              color: c.ink3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: Space.xs),
          if (s == null || r == null)
            Text('—', style: AmpereType.numeric.copyWith(color: c.ink))
          else ...[
            CountUpText(
              value: s,
              format: formatDA,
              style: AmpereType.numeric.copyWith(color: c.accent, fontSize: 22),
            ),
            const SizedBox(height: 2),
            Text(
              'réel ${formatDA(r)}',
              style: AmpereType.metaDesktop.copyWith(color: c.ink3),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DeltaBadge(delta: Delta(s, r)),
                const SizedBox(width: Space.xs),
                Text(
                  '${s - r >= 0 ? '+' : ''}${formatDA(s - r)}',
                  style: AmpereType.metaDesktop.copyWith(
                    color: c.ink2,
                    fontFeatures: AmpereType.tabular,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
