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

  /// Fond de carte SOMBRE « nocturne » (Esri Dark Gray), dans l'esprit de la
  /// carte de l'app étudiant. Libre et SANS clé API — fiable pour la démo.
  /// En production, un autre fournisseur peut être injecté via
  /// `--dart-define=TILE_URL=...` (cahier des charges, §3.1).
  static const String tileUrl = String.fromEnvironment(
    'TILE_URL',
    defaultValue:
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
  );

  /// Couche de libellés (noms de rues / lieux) posée par-dessus le fond sombre.
  static const String tileLabelsUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}';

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
