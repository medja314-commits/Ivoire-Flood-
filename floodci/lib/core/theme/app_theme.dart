import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

/// Thème unique de l'application, refonte « lagune ».
///
/// - Police Atkinson Hyperlegible, intégrée (lisibilité, hors connexion).
///   Deux graisses seulement : 400 pour lire, 700 pour hiérarchiser.
/// - Structure en « nuit lagune » : en-têtes et barre du bas.
/// - Surfaces plates : trait fin, pas d'ombre, pas de dégradé.
/// - Zones tactiles d'au moins 56 px (section 4.4 du cahier des charges).
abstract final class AppTheme {
  static const double zoneTactile = 56;
  static const double rayon = 16;

  /// Arrondi des barres (en-têtes et barre du bas).
  static const double rayonBarre = 24;
  static const police = 'Atkinson';

  static ThemeData clair() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaire,
      primary: AppColors.primaire,
      onPrimary: Colors.white,
      secondary: AppColors.donnee,
      error: AppColors.urgence,
      surface: AppColors.surface,
      onSurface: AppColors.texte,
    );
    const titre = TextStyle(fontWeight: FontWeight.w700, color: AppColors.texte, height: 1.2);
    return ThemeData(
      colorScheme: scheme,
      fontFamily: police,
      scaffoldBackgroundColor: AppColors.fond,
      // Écrans secondaires : même bandeau nuit que les onglets.
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.texte,
        elevation: 1,
        scrolledUnderElevation: 1,
        shadowColor: Color(0x33000000),
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(rayonBarre))),
        titleTextStyle: TextStyle(fontFamily: police, color: AppColors.texte, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      textTheme: TextTheme(
        // Échelle compacte (mobile) : titre de page 22, section 16-18,
        // titre de carte 15, texte 14, secondaire 12, mention 11.
        headlineMedium: titre.copyWith(fontSize: 22, letterSpacing: -0.2),
        headlineSmall: titre.copyWith(fontSize: 20, letterSpacing: -0.1),
        titleLarge: titre.copyWith(fontSize: 18),
        titleMedium: titre.copyWith(fontSize: 16),
        titleSmall: titre.copyWith(fontSize: 15),
        bodyLarge: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.texte),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.texte),
        bodySmall: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.texteSecondaire),
        labelSmall: const TextStyle(fontSize: 11, height: 1.3, color: AppColors.texteSecondaire),
      ),
      // Cartes plates : un trait fin, pas d'ombre.
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rayon),
          side: const BorderSide(color: AppColors.bordure),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.bordure, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaire,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(zoneTactile),
          textStyle: const TextStyle(fontFamily: police, fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rayon)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaire,
          minimumSize: const Size.fromHeight(zoneTactile),
          textStyle: const TextStyle(fontFamily: police, fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rayon)),
          side: const BorderSide(color: AppColors.bordure, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaire,
          textStyle: const TextStyle(fontFamily: police, fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primaire,
        side: const BorderSide(color: AppColors.bordure),
        shape: const StadiumBorder(),
        // Texte blanc sur une pastille sélectionnée (bleu profond), foncé sinon.
        labelStyle: TextStyle(
          fontFamily: police,
          fontSize: 14,
          color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.texte),
        ),
        secondaryLabelStyle: const TextStyle(fontFamily: police, fontSize: 14, color: Colors.white, fontWeight: FontWeight.w700),
        checkmarkColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rayon),
          borderSide: const BorderSide(color: AppColors.bordure),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rayon),
          borderSide: const BorderSide(color: AppColors.bordure),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(rayon),
          borderSide: const BorderSide(color: AppColors.primaire, width: 2),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.nuit,
        contentTextStyle: TextStyle(fontFamily: police, color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.donnee),
      // Barre du bas en nuit lagune : l'onglet actif est une pastille blanche.
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primaire,
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? Colors.white : AppColors.texteSecondaire,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: police,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? AppColors.primaire : AppColors.texteSecondaire,
          ),
        ),
      ),
    );
  }
}
