import 'package:flutter/material.dart';

import 'ampere_colors.dart';

/// Jetons des pages d'analyse (Tableau de bord, Rapports) — demande MEDMEDBEN
/// du 2026-12-30 : sobre, aéré, UNE couleur d'accent, le reste en neutres.
///
/// Tout dérive d'[AmpereColors] : les mêmes règles en clair et en sombre, et
/// aucune couleur écrite en dur dans un écran.
class Space {
  const Space._();

  /// Échelle fixe d'espacements (4/8/12/16/24/32) : aucune autre valeur.
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Mouvement des pages d'analyse : court (150 à 300 ms), jamais en boucle.
class AnalyticsMotion {
  const AnalyticsMotion._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration count = Duration(milliseconds: 300);
  static const Curve curve = Curves.easeOutCubic;

  /// Rien ne bouge quand le système demande moins d'animations.
  static Duration of(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

/// Palette des graphiques : l'accent pour la série mise en avant, des neutres
/// pour le reste, et 6 teintes catégorielles douces de luminosité proche
/// (choisies dans la famille Okabe-Ito, lisible par les daltoniens).
@immutable
class ChartPalette {
  const ChartPalette._(this._c, this.categorical);

  final AmpereColors _c;

  /// 6 couleurs catégorielles, dans l'ordre d'usage.
  final List<Color> categorical;

  factory ChartPalette.of(BuildContext context) {
    final c = AmpereColors.of(context);
    return ChartPalette._(c, c.isDark ? _dark : _light);
  }

  // Clair : teintes moyennes (contraste ≥ 3:1 sur blanc).
  static const _light = [
    Color(0xFF3B7DD8), // bleu
    Color(0xFFD58A1F), // orange
    Color(0xFF239B7E), // vert bleuté
    Color(0xFFB45C9A), // pourpre
    Color(0xFF4FA3C7), // ciel
    Color(0xFFB9A22B), // jaune olive
  ];

  // Sombre : mêmes teintes, éclaircies (contraste ≥ 3:1 sur la nuit).
  static const _dark = [
    Color(0xFF6FA3F0),
    Color(0xFFF0AE52),
    Color(0xFF4CC7A6),
    Color(0xFFD68CC2),
    Color(0xFF7CC3E3),
    Color(0xFFD9C45A),
  ];

  /// Série mise en avant.
  Color get accent => _c.accent;

  /// Séries de fond (comparaison, réel sous une simulation).
  Color get muted => _c.ink3;

  /// Fond d'une barre, case vide d'une carte de chaleur.
  Color get track => _c.surface2;

  /// Grille horizontale très légère.
  Color get grid => _c.lineSoft;

  /// i-ème couleur catégorielle (bouclée).
  Color category(int i) => categorical[i % categorical.length];

  /// Séquentielle (une teinte, du clair au foncé) : `t` de 0 à 1.
  Color sequential(double t) => Color.lerp(
    Color.lerp(_c.surface2, _c.accent, 0.18)!,
    _c.accent,
    t.clamp(0, 1).toDouble(),
  )!;

  /// Divergente autour d'un neutre : `t` de -1 (danger) à +1 (succès).
  Color diverging(double t) {
    final v = t.clamp(-1, 1).toDouble();
    return v >= 0
        ? Color.lerp(_c.neutralBg, _c.ok, v)!
        : Color.lerp(_c.neutralBg, _c.error, -v)!;
  }
}
