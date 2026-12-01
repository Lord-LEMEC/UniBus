import 'package:latlong2/latlong.dart';

/// Configuration du portail administrateur. Les valeurs sensibles (clés API,
/// URL de production) ne doivent jamais être écrites ici : les injecter avec
/// `--dart-define` au lancement (cahier des charges, §10).
class AppConfig {
  const AppConfig._();

  static const String appName = 'UniBus';
  static const String appSubtitle = 'Administration';

  /// URL de base de l'API backend (Membre 1). Branchée dans une étape ultérieure.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/api/v1',
  );

  // ── Fonds de carte (type Google Maps : Par défaut / Satellite / Relief) ──
  // Tous servis par Esri, libres et SANS clé API — fiables pour la démo.
  // En production, le fond « Par défaut » peut être remplacé via
  // `--dart-define=TILE_URL=...` (cahier des charges, §3.1).

  /// Par défaut : carte « nocturne » de l'app étudiant (tuiles vectorielles).
  /// Source des tuiles vectorielles MapTiler (clé de l'équipe, surchargée en
  /// production via `--dart-define=VECTOR_TILES_URL=...`).
  static const String vectorTilesUrl = String.fromEnvironment(
    'VECTOR_TILES_URL',
    defaultValue:
        'https://api.maptiler.com/tiles/v3/{z}/{x}/{y}.pbf?key=SVXYtA6VUhm3al05nxhi',
  );

  /// Fichier de style « nocturne » (repris du zip de l'équipe).
  static const String nocturneStyleAsset = 'assets/map/unibus_nocturne.json';

  /// Clé MapTiler de l'équipe (fonds de carte premium, très détaillés :
  /// rues, POI, bâtiments). Surchargeable via `--dart-define=MAPTILER_KEY=...`.
  static const String mapTilerKey = String.fromEnvironment(
    'MAPTILER_KEY',
    defaultValue: 'SVXYtA6VUhm3al05nxhi',
  );

  /// Par défaut « Nocturne » : MapTiler sombre et détaillé (rues + POI + bâtiments).
  static const String mapNocturneUrl =
      'https://api.maptiler.com/maps/streets-v2-dark/256/{z}/{x}/{y}.png?key=$mapTilerKey';

  /// Variante « Clair » : MapTiler plan de ville détaillé.
  static const String mapLightUrl =
      'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}.png?key=$mapTilerKey';

  /// Satellite : imagerie aérienne.
  static const String mapSatelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

  /// Libellés (villes/lieux) posés par-dessus le satellite pour la lisibilité.
  static const String mapSatelliteLabelsUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';

  /// Relief : carte topographique (terrain + rues).
  static const String mapReliefUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}';

  /// Attribution obligatoire du fond de carte.
  static const String mapAttribution = '© Esri';

  static const String userAgentPackage = 'com.unibus.admin';

  /// Centre initial de la carte (coordonnées de l'exemple du cahier des charges).
  static const LatLng initialMapCenter = LatLng(5.3097, -4.0127);
  static const double initialMapZoom = 13.5;

  /// Au-delà de ce délai sans nouvelle position, le bus n'est plus « en direct »
  /// (cahier des charges, §6.4 : seuil initial de 30 secondes).
  static const Duration livePositionMaxAge = Duration(seconds: 30);

  /// Au-delà de ce délai, la position est considérée comme indisponible.
  static const Duration staleCutoff = Duration(minutes: 10);
}
