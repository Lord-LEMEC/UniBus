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

  /// URL des tuiles de la carte. Le serveur public d'OpenStreetMap est limité
  /// aux tests : en production, utiliser un fournisseur de tuiles adapté
  /// (cahier des charges, §3.1) via `--dart-define=TILE_URL=...`.
  static const String tileUrl = String.fromEnvironment(
    'TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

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
