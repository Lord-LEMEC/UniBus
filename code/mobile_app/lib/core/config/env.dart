/// Configuration de l'application, injectée au lancement avec --dart-define.
///
/// Par défaut : le backend de l'équipe hébergé sur Render (adresses
/// publiques). Backend local sur émulateur Android :
///   flutter run --dart-define=API_URL=http://10.0.2.2:3000/api/v1 \
///               --dart-define=SOCKET_URL=http://10.0.2.2:3000
///
/// Mode démonstration (aucun backend, données fictives clairement signalées) :
///   flutter run --dart-define=DEMO=true
///
/// Aucun secret ne doit être placé ici : seules des adresses publiques.
class Env {
  Env._();

  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://unibus-backend-dhhh.onrender.com/api/v1',
  );

  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: 'https://unibus-backend-dhhh.onrender.com',
  );

  /// Mode démonstration : données fictives isolées, bandeau visible partout.
  static const bool demo = bool.fromEnvironment('DEMO', defaultValue: false);

  /// Fournisseur de tuiles OpenStreetMap. En production, utiliser un
  /// fournisseur adapté (la politique d'usage des tuiles OSM publiques
  /// interdit un usage intensif).
  static const String tileUrl = String.fromEnvironment(
    'TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Jeton PUBLIC Mapbox (pk.…) pour les fonds de carte (Nocturne, Clair,
  /// Satellite, Relief). Jamais écrit dans le code : il vient de
  /// --dart-define-from-file=mapbox.local.json (fichier ignoré par git).
  /// Vide : repli sur les tuiles OpenStreetMap.
  static const String mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

  static bool get hasMapbox => mapboxToken.startsWith('pk.');

  static const String packageName = 'ci.unibus.unibus_mobile';

  /// Seuil au-delà duquel une position n'est plus « en direct » (cahier 6.4).
  static const Duration staleAfter = Duration(seconds: 30);

  /// Seuil au-delà duquel une position est considérée indisponible.
  static const Duration unavailableAfter = Duration(minutes: 5);

  /// Fréquences d'envoi GPS (cahier 4.2), à ajuster après essais terrain.
  static const Duration sendIntervalMoving = Duration(seconds: 4);
  static const Duration sendIntervalStopped = Duration(seconds: 12);

  /// Vitesse (m/s) au-dessus de laquelle le bus est considéré en mouvement.
  static const double movingSpeedMs = 1.5;

  /// Précision (m) au-delà de laquelle une mesure GPS est rejetée.
  static const double maxAccuracyMeters = 150;

  /// File locale hors ligne : nombre maximum de positions conservées.
  static const int offlineQueueLimit = 1000;

  /// Rythme de renvoi de l'arriéré hors ligne : ~100 points/min, ce qui
  /// laisse de la place aux positions en direct sous la limite du serveur
  /// (120 envois/min par chauffeur).
  static const Duration backlogSendInterval = Duration(milliseconds: 600);

  /// Fréquence de relevé des annonces et alertes (GET /notifications).
  static const Duration notificationsPollInterval = Duration(seconds: 60);
}
