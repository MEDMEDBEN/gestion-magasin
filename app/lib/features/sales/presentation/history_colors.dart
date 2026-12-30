import 'package:flutter/material.dart';

import '../../../ui/theme/ampere_colors.dart';
import '../../../ui/theme/ampere_typography.dart';

/// Une couleur PAR ACTION dans l'historique des ventes (décision MEDMEDBEN du
/// 2026-12-30) : chaque vente, retour ou modification est une ligne à part,
/// comptée à son propre jour, reconnaissable d'un coup d'œil.
enum HistoryAction {
  vente('Vente'),
  ajout('Ajout sur un bon'),
  echange('Échange'),
  retrait('Retrait sur un bon'),
  prix('Prix modifié'),
  retour('Retour'),
  annule('Annulé');

  const HistoryAction(this.label);
  final String label;

  Color color(BuildContext context) {
    final c = AmpereColors.of(context);
    return switch (this) {
      HistoryAction.vente => c.ok,
      HistoryAction.ajout => c.accent,
      // Violet : aucune couleur du thème ne s'en approche.
      HistoryAction.echange =>
        c.isDark ? const Color(0xFFC084FC) : const Color(0xFF9333EA),
      HistoryAction.retrait => c.warn,
      HistoryAction.prix => c.warn,
      HistoryAction.retour => c.error,
      HistoryAction.annule => c.ink3,
    };
  }

  /// Fond de la carte : la couleur, très légère.
  Color background(BuildContext context) => Color.alphaBlend(
    color(context).withValues(alpha: 0.10),
    AmpereColors.of(context).surface,
  );
}

/// Ce que veulent dire les couleurs de la liste.
class HistoryLegend extends StatelessWidget {
  const HistoryLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AmpereColors.of(context);
    Widget dot(HistoryAction a) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: a.color(context).withValues(alpha: 0.25),
            border: Border.all(color: a.color(context), width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(a.label, style: AmpereType.meta.copyWith(color: colors.ink2)),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final a in const [
          HistoryAction.vente,
          HistoryAction.ajout,
          HistoryAction.echange,
          HistoryAction.retrait,
          HistoryAction.retour,
          HistoryAction.annule,
        ])
          dot(a),
      ],
    );
  }
}
