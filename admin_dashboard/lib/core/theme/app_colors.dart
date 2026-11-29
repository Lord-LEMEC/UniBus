import 'package:flutter/material.dart';

/// Palette UniBus, REPRISE À L'IDENTIQUE de l'app mobile de l'équipe
/// (bleu ciel principale, blanc neige secondaire, or tertiaire).
/// Ne pas diverger de ces valeurs : le dashboard doit rester « en accord
/// avec le CSS » du reste de l'équipe.
class AppColors {
  const AppColors._();

  // Principale : bleu ciel. Texte et icônes posés dessus : [ink].
  static const sky = Color(0xFF2A9DF0);
  // Variante foncée, pour le texte et les liens sur fond blanc.
  static const skyDeep = Color(0xFF0A78C2);
  static const skyTint = Color(0xFFE6F4FE);
  static const skyTintStrong = Color(0xFFCFE9FC);

  // Secondaire : blanc neige.
  static const snow = Color(0xFFF6F9FC);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE3E7EF);
  static const borderStrong = Color(0xFFD5DBE7);

  // Tertiaire : or. Jamais utilisé comme couleur de texte sur fond clair.
  static const gold = Color(0xFFF2C230);
  static const goldDeep = Color(0xFFB8860B);
  static const unread = Color(0xFFE0A800);

  // Texte.
  static const ink = Color(0xFF0F1B33);
  static const muted = Color(0xFF5B6577);

  // États.
  static const liveBg = Color(0xFFE3F5EC);
  static const liveFg = Color(0xFF0B6B44);
  static const warnBg = Color(0xFFFFE9D6);
  static const warnFg = Color(0xFF7A3300);
  static const warnFgStrong = Color(0xFF5C2800);
  static const errorBg = Color(0xFFFDE6E4);
  static const errorFg = Color(0xFFA3231B);
  static const neutralBg = Color(0xFFEEF0F4);
  static const neutralFg = Color(0xFF4A5468);
  static const stale = Color(0xFF8892A4);
  static const staleSoft = Color(0xFFC9D0DC);

  static const mapBackground = Color(0xFFE4F1FA);
}
