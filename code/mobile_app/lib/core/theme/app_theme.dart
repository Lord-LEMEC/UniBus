import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs de la marque UniBus (cahier 11.1 : bleu principal, fonds clairs,
/// pas de couleurs agressives).
class AppColors {
  AppColors._();

  static const primary = Color(0xFF1D4ED8);
  static const primaryDark = Color(0xFF173A9E);
  static const navy = Color(0xFF0F2747);
  static const sky = Color(0xFFE8EFFF);
  static const background = Color(0xFFF4F6FA);
  static const surface = Colors.white;
  static const border = Color(0xFFE2E7F0);
  static const textMuted = Color(0xFF64748B);

  static const success = Color(0xFF15803D);
  static const successSoft = Color(0xFFDCFCE7);
  static const warning = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFEF3C7);
  static const danger = Color(0xFFB91C1C);
  static const dangerSoft = Color(0xFFFEE2E2);
  static const neutral = Color(0xFF475569);
  static const neutralSoft = Color(0xFFEEF1F6);

  /// Couleurs des lignes sur la carte (attribuées selon l'ordre des lignes).
  static const lines = [
    Color(0xFF1D4ED8),
    Color(0xFF0E9F6E),
    Color(0xFF9333EA),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
  ];

  static Color lineColor(int index) => lines[index % lines.length];

  /// Légende des états de position sur la carte (kit carte Mapbox).
  static const mapLive = Color(0xFF3DDC97);
  static const mapStale = Color(0xFFFFB86B);
  static const mapOff = Color(0xFF94A3B8);

  /// États posés sur le bleu nuit (espace chauffeur aux couleurs de
  /// l'espace étudiant) : teintes claires, lisibles sur fond sombre.
  static const nightSuccess = Color(0xFF3DDC97);
  static const nightWarning = Color(0xFFFFB86B);
  static const nightDanger = Color(0xFFFF7A7A);
  static const nightInfo = Color(0xFF8FB4FF);
  static const nightSuccessSoft = Color(0x293DDC97);
  static const nightWarningSoft = Color(0x29FFB86B);
  static const nightDangerSoft = Color(0x2EFF7A7A);
  static const nightInfoSoft = Color(0x298FB4FF);

  /// Action secondaire (« Suspendre ») : verre blanc léger.
  static const nightSoftAction = Color(0x2EFFFFFF);
}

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

  /// Verre liquide : teinte par défaut, teinte « hors ligne », ombre portée.
  static const glassTint = Color(0xFF0B1A3F);
  static const glassTintOffline = Color(0xFF3A1027);
  static const glassShadow = Color(0x66000614);

  /// Position de l'étudiant : point « vous êtes ici », cône et halo.
  static const userDot = Color(0xFF6EA8FF);
  static const userCone = Color(0xFF4C8DFF);

  /// Car hors direct (position ancienne ou indisponible).
  static const busIdle = Color(0xFF5B6B8C);

  /// Étiquette sombre posée sur la carte, mention des contributeurs OSM.
  static const mapLabel = Color(0xE6101A33);
  static const attribution = Color(0x99A9C1FF);

  /// Texte secondaire clair (états vides, recherche).
  static const mutedLight = Color(0xFFC9D4EE);

  /// Filet de séparation très léger.
  static const divider = Color(0x14FFFFFF);

  /// Lien sur fond sombre.
  static const link = Color(0xFF8AB0FF);

  /// Fond de la carte d'incident (texte blanc).
  static const incident = Color(0xFFB8540E);

  /// Texte d'erreur sur fond sombre.
  static const errorText = Color(0xFFFF8A8A);

  /// Ombres portées : noir et opacités usuelles.
  static const shade = Color(0xFF000000);
  static const shadowSoft = Color(0x33000000);
  static const shadow = Color(0x66000000);
  static const shadowMedium = Color(0x73000000);
  static const shadowStrong = Color(0x80000000);

  /// Voiles bleu nuit des dégradés posés sur la carte (du transparent au dense).
  static const veilClear = Color(0x00050D24);
  static const veilMedium = Color(0x99050D24);
  static const veilLight = Color(0xAA050D24);
  static const veil = Color(0xCC050D24);
  static const veilStrong = Color(0xF2050D24);
  static const veilDense = Color(0xF7050D24);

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

/// Catégories de lieux « Autour de moi ».
class PlaceColors {
  PlaceColors._();
  static const pharmacy = Color(0xFF3DDC97);
  static const health = Color(0xFFFF6B81);
  static const food = Color(0xFFFFB547);
  static const shop = Color(0xFF8FB4FF);
  static const bank = Color(0xFFB892FF);
  static const school = Color(0xFF5AD1FF);
  static const fuel = Color(0xFFFF8A5B);
}

/// Matériaux du car 3D, d'après la livrée du vrai car IUA.
class BusLiveryColors {
  BusLiveryColors._();
  static const cream = Color(0xFFD9D2C2);
  static const roof = Color(0xFFDCD5C6);
  static const hatches = Color(0xFFB9B3A6);
  static const airCon = Color(0xFFE6E2D8);
  static const tyre = Color(0xFF1A1C21);
  static const headlight = Color(0xFF111419);
  static const windowDim = Color(0xFF3A404C);
  static const window = Color(0xFF15181E);
  static const headlightGlow = Color(0xFFFFF4E0);
  static const taillight = Color(0xFFFF2A2A);
}

class AppSpacing {
  AppSpacing._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class AppRadius {
  AppRadius._();
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFF8AB0FF) : AppColors.primary,
      onPrimary: isDark ? const Color(0xFF0B1A3A) : Colors.white,
      surface: isDark ? const Color(0xFF111827) : AppColors.surface,
      error: isDark ? const Color(0xFFF87171) : AppColors.danger,
    );
    final background = isDark ? const Color(0xFF0B1220) : AppColors.background;
    final border = isDark ? const Color(0xFF1F2A3D) : AppColors.border;

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
    );
    final text = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    return base.copyWith(
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF162033) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          side: BorderSide(color: border, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1),
    );
  }
}
