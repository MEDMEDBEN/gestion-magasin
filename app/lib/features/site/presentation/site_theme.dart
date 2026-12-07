import 'package:flutter/material.dart';

/// BOUTIQUE EN LIGNE (demande MEDMEDBEN du 2026-12-03) : l'espace qui gère le
/// site LOOKMAN ELEC porte SON identité — vert sauge, laiton, fonds minéraux
/// clairs — et non le thème sombre du logiciel. Couleurs reprises du site.
const siteDestinationLabel = 'Boutique en ligne';

/// Adresse publique du site, et lien partageable d'une fiche (réseaux).
const siteBaseUrl = 'https://lookmanelec.mohamedbennabi.tech';
String siteProductUrl(String slug) =>
    '$siteBaseUrl/produit/${Uri.encodeComponent(slug)}';

abstract final class SiteColors {
  static const sage = Color(0xFF74967F);
  static const sageDeep = Color(0xFF4E6C58);
  static const sageSoft = Color(0xFFDCE5DE);
  static const gold = Color(0xFFC29B52);
  static const goldHi = Color(0xFFDFC07C);
  static const ink = Color(0xFF1B231E);
  static const mid = Color(0xFF536058);
  static const bg = Color(0xFFEAECE9);
  static const surface = Color(0xFFF7F8F6);
  static const line = Color(0x1F1B231E);
  static const danger = Color(0xFFB4533A);
}

/// Dégradé de l'entrée du menu et des en-têtes.
const siteGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [SiteColors.sageDeep, SiteColors.sage],
);

/// Thème clair, vert, de tout l'espace : il s'applique par-dessus celui du
/// logiciel, le temps de l'écran.
ThemeData siteTheme(ThemeData base) {
  final scheme = ColorScheme.fromSeed(
    seedColor: SiteColors.sage,
    brightness: Brightness.light,
    primary: SiteColors.sageDeep,
    secondary: SiteColors.gold,
    surface: SiteColors.surface,
  );
  // Formes DOUCES partout (demande MEDMEDBEN du 2026-12-07) : jamais les coins
  // droits du style industriel du logiciel dans cet espace.
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: Color(0x141B231E)),
  );
  final soft = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: SiteColors.bg,
    canvasColor: SiteColors.bg,
    cardColor: SiteColors.surface,
    dividerColor: SiteColors.line,
    textTheme: base.textTheme.apply(
      bodyColor: SiteColors.ink,
      displayColor: SiteColors.ink,
    ),
    iconTheme: const IconThemeData(color: SiteColors.sageDeep),
    cardTheme: base.cardTheme.copyWith(
      color: Colors.white,
      elevation: 0,
      shape: soft.copyWith(side: const BorderSide(color: SiteColors.line)),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: SiteColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: SiteColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    listTileTheme: base.listTileTheme.copyWith(shape: const StadiumBorder()),
    tooltipTheme: base.tooltipTheme.copyWith(
      decoration: BoxDecoration(
        color: SiteColors.ink,
        borderRadius: BorderRadius.circular(10),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? SiteColors.sage : null,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? SiteColors.sageDeep : null,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: SiteColors.sage,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: false,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: SiteColors.sage, width: 1.6),
      ),
      labelStyle: const TextStyle(color: SiteColors.mid),
      hintStyle: const TextStyle(color: SiteColors.mid),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SiteColors.sageDeep,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 46),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: SiteColors.sageDeep,
        side: const BorderSide(color: SiteColors.sage),
        minimumSize: const Size(0, 44),
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: SiteColors.sageDeep),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: SiteColors.sageSoft,
      side: const BorderSide(color: SiteColors.line),
      // Même police que le reste de l'appli : on ne fait que recolorer.
      labelStyle: (base.chipTheme.labelStyle ?? base.textTheme.labelLarge)
          ?.copyWith(color: SiteColors.ink),
      secondaryLabelStyle:
          (base.chipTheme.secondaryLabelStyle ?? base.textTheme.labelLarge)
              ?.copyWith(
                color: SiteColors.sageDeep,
                fontWeight: FontWeight.w600,
              ),
      shape: const StadiumBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? SiteColors.sageDeep
              : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? Colors.white : SiteColors.ink,
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      backgroundColor: SiteColors.ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// Titres de l'espace : graisse affirmée, serrés, comme le site.
const siteDisplay = TextStyle(
  fontWeight: FontWeight.w700,
  letterSpacing: -0.6,
  color: SiteColors.ink,
);
