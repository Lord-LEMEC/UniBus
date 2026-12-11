import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';

/// Identité de l'espace étudiant : « Abidjan la nuit ».
///
/// La carte bleu nuit est le décor de toute l'expérience ; les éléments
/// flottent dessus en verre liquide. Accent blanc réservé à l'action
/// principale et au temps d'attente. Titres en Unbounded.
class StudentColors {
  StudentColors._();

  static const night = Color(0xFF050D24);
  static const navy = Color(0xFF0B1C45);
  static const surface = Color(0xFF0F2150);
  static const cobalt = Color(0xFF4C83FF);
  static const sky = Color(0xFF8FB4FF);

  /// Accent : blanc pur (choix d'Elisé, à la place du jaune doré), avec
  /// une nuance bleutée pour donner du relief aux dégradés.
  static const accent = Colors.white;
  static const accentDeep = Color(0xFFD6E2FF);
  static const text = Colors.white;
  static const muted = Color(0xFF9DB0D9);
  static const hairline = Color(0x26FFFFFF);

  /// Encre sombre, pour le texte posé sur l'accent blanc.
  static const ink = Color(0xFF0E1B33);
  static const live = Color(0xFF3DDC97);

  /// Route des écrans de connexion : asphalte bleu nuit et liseré.
  static const asphalt = Color(0xFF0A1636);
  static const asphaltEdge = Color(0xFF1B3168);

  /// Ciel du haut de l'écran de connexion sur téléphone.
  static const dusk = Color(0xFF1A3A8F);

  /// Palettes proposées pour la carte du profil (texte blanc lisible sur
  /// chacune : contraste vérifié sur la teinte la plus claire).
  static const cardPalettes = [
    CardPalette('Cobalt', Color(0xFF2563EB), Color(0xFF1E3A8A)),
    CardPalette('Lagune', Color(0xFF0D9488), Color(0xFF0E4F7A)),
    CardPalette('Aurore', Color(0xFF9333EA), Color(0xFFC0267A)),
    CardPalette('Savane', Color(0xFFC2410C), Color(0xFF7C2D12)),
    CardPalette('Forêt', Color(0xFF15803D), Color(0xFF064E3B)),
    CardPalette('Corail', Color(0xFFE11D48), Color(0xFF881337)),
  ];
}

/// Dégradé nommé de la carte du profil.
class CardPalette {
  const CardPalette(this.name, this.from, this.to);
  final String name;
  final Color from;
  final Color to;
}

/// Thème des écrans de connexion et d'inscription : bleu nuit, champs en
/// verre léger posés sur la carte en verre liquide.
ThemeData authTheme() {
  final base = studentTheme();
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: color, width: width),
  );
  return base.copyWith(
    scaffoldBackgroundColor: StudentColors.night,
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: Colors.white.withValues(alpha: 0.06),
      labelStyle: const TextStyle(color: StudentColors.muted),
      floatingLabelStyle: const TextStyle(color: StudentColors.sky, fontWeight: FontWeight.w600),
      prefixIconColor: StudentColors.sky,
      suffixIconColor: StudentColors.muted,
      helperStyle: const TextStyle(color: StudentColors.muted),
      border: border(StudentColors.hairline),
      enabledBorder: border(StudentColors.hairline),
      focusedBorder: border(StudentColors.sky, 1.6),
      errorBorder: border(AppColors.nightDanger),
      focusedErrorBorder: border(AppColors.nightDanger, 1.6),
      errorStyle: const TextStyle(color: AppColors.nightDanger),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: Colors.white,
        foregroundColor: StudentColors.ink,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: Colors.white,
        side: const BorderSide(color: StudentColors.hairline, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: StudentColors.sky)),
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: StudentColors.muted, width: 1.4),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(StudentColors.ink),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: StudentColors.ink),
  );
}

/// Thème Material de l'espace étudiant (onglets Lignes, Profil, fiches).
ThemeData studentTheme() {
  final base = AppTheme.dark();
  final scheme = base.colorScheme.copyWith(
    primary: StudentColors.cobalt,
    onPrimary: Colors.white,
    surface: StudentColors.navy,
    onSurface: Colors.white,
    onSurfaceVariant: StudentColors.muted,
    secondary: StudentColors.accent,
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: StudentColors.night,
    canvasColor: StudentColors.night,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: StudentColors.night,
      foregroundColor: Colors.white,
      titleTextStyle: displayStyle(20),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: StudentColors.surface.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: StudentColors.hairline),
      ),
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: StudentColors.navy,
      dragHandleColor: Colors.white38,
    ),
    listTileTheme: const ListTileThemeData(textColor: Colors.white, iconColor: StudentColors.sky),
    dividerTheme: const DividerThemeData(color: StudentColors.hairline, space: 1),
  );
}

/// Titre d'affichage (Unbounded).
TextStyle displayStyle(double size, {Color color = StudentColors.text, FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.unbounded(fontSize: size, fontWeight: weight, color: color, height: 1.05, letterSpacing: -0.4);

/// Apparition en cascade : chaque élément glisse et se dévoile avec un
/// décalage [index] (une seule orchestration au chargement).
class StaggeredIn extends StatefulWidget {
  const StaggeredIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<StaggeredIn> createState() => _StaggeredInState();
}

class _StaggeredInState extends State<StaggeredIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 90 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, child) => Opacity(
      opacity: _t.value,
      child: Transform.translate(
        offset: Offset(0, 32 * (1 - _t.value)),
        child: Transform.scale(scale: 0.96 + 0.04 * _t.value, child: child),
      ),
    ),
    child: widget.child,
  );
}

/// Bouton principal : blanc lumineux qui s'enfonce au toucher.
class PressableButton extends StatefulWidget {
  const PressableButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.caption,
  });

  final String label;
  final String? caption;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  State<PressableButton> createState() => _PressableButtonState();
}

class _PressableButtonState extends State<PressableButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        // onTap porte l'action (doigt ET lecteur d'écran) ; les autres
        // rappels ne servent qu'à l'effet d'enfoncement.
        onTap: widget.onPressed,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 16, 12, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, StudentColors.accent, StudentColors.accentDeep],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: StudentColors.accent.withValues(alpha: _down ? 0.12 : 0.22),
                  blurRadius: _down ? 14 : 28,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.label, style: displayStyle(19, color: StudentColors.ink)),
                      if (widget.caption != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.caption!,
                          style: const TextStyle(color: StudentColors.ink, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(color: StudentColors.ink, shape: BoxShape.circle),
                  child: Icon(widget.icon, color: StudentColors.accent),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Petit titre de section en capitales espacées.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: displayStyle(10.5, color: StudentColors.muted, weight: FontWeight.w600).copyWith(letterSpacing: 2.2),
  );
}
