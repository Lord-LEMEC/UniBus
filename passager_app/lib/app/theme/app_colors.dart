import 'package:flutter/material.dart';

/// Tokens de couleur de la direction artistique « Ciel & Or » (spec.md)
/// harmonisés avec le système de design Stitch (unicar_design_system.md).
abstract final class AppColors {
  // Marque & Surfaces principales (spec.md 6.1.2)
  static const Color brandSky = Color(0xFF78BFE8);
  static const Color primary = Color(0xFF006591);
  static const Color primaryContainer = Color(0xFF0EA5E9);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF003751);

  static const Color surfaceCloud = Color(0xFFF8FBFD);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF2F4F6);
  static const Color surfaceContainer = Color(0xFFECEEF0);
  static const Color surfaceVariant = Color(0xFFDAE4EE);

  // Accent Or (spec.md + Stitch)
  static const Color accentGold = Color(0xFFC6A15B);
  static const Color goldBright = Color(0xFFD4AF37);
  static const Color goldText = Color(0xFF735C00);
  static const Color goldBorder = Color(0xFFCCA830);

  // Textes & Bordures
  static const Color textPrimary = Color(0xFF243746);
  static const Color textSecondary = Color(0xFF647786);
  static const Color borderSoft = Color(0xFFE3EBF0);
  static const Color outline = Color(0xFF6E7881);
  static const Color outlineVariant = Color(0xFFBEC8D2);

  // États sémantiques
  static const Color success = Color(0xFF23865A);
  static const Color successContainer = Color(0xFFDCFCE7);
  static const Color onSuccessContainer = Color(0xFF14532D);

  static const Color warning = Color(0xFFB7791F);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);

  static const Color error = Color(0xFFC44747);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // Carte nocturne & états temps réel (theme.dart)
  static const Color night = Color(0xFF0F172A);
  static const Color nightCard = Color(0xFF1B2540);
  static const Color route = Color(0xFF60A5FA);
  static const Color live = Color(0xFF2BB673);
  static const Color stale = Color(0xFFF59E0B);
  static const Color off = Color(0xFF6B7280);
  static const Color bg = Color(0xFFF4F6FA);
}
