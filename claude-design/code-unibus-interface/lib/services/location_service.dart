import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Résultat de la vérification des autorisations de localisation.
enum LocationAccess {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
}

/// Accès au GPS du téléphone (paquet Geolocator).
class LocationService {
  /// Vérifie le service et demande l'autorisation si nécessaire.
  ///
  /// Sur le web (Safari iPhone notamment), la vérification préalable peut
  /// échouer : on passe alors directement par la demande d'autorisation.
  Future<LocationAccess> ensureAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _toAccess(permission);
    } catch (_) {
      try {
        return _toAccess(await Geolocator.requestPermission());
      } catch (_) {
        return LocationAccess.denied;
      }
    }
  }

  static LocationAccess _toAccess(LocationPermission p) => switch (p) {
        LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };

  Future<LocationAccess> currentAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    return switch (await Geolocator.checkPermission()) {
      LocationPermission.always ||
      LocationPermission.whileInUse =>
        LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  /// Activation/désactivation du GPS du téléphone. N'existe pas dans un
  /// navigateur (version web de démo) : flux vide plutôt qu'une erreur.
  Stream<ServiceStatus> serviceStatus() =>
      kIsWeb ? const Stream<ServiceStatus>.empty() : Geolocator.getServiceStatusStream();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  /// Flux de positions pour un trajet.
  ///
  /// Sur Android, un service au premier plan avec notification persistante
  /// garde le suivi actif quand l'écran est éteint ou l'application en
  /// arrière-plan (cahier 4.2). Sur iOS, la mise à jour en arrière-plan est
  /// activée avec l'indicateur bleu visible.
  Stream<Position> tripPositions() {
    late final LocationSettings settings;
    if (!kIsWeb && Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 3),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'UniBus · trajet en cours',
          notificationText:
              'Votre position est partagée avec les étudiants jusqu\'à la fin du trajet.',
          notificationChannelName: 'Suivi du trajet',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else if (!kIsWeb && Platform.isIOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.high);
    }
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  Future<Position?> lastKnown() async {
    if (kIsWeb) return null; // non disponible dans un navigateur
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  /// Position actuelle : d'abord précise, puis, si le GPS tarde (intérieur
  /// d'un bâtiment), une position approximative plutôt que rien.
  Future<Position?> current() async {
    for (final (accuracy, seconds) in [(LocationAccuracy.high, 10), (LocationAccuracy.low, 15)]) {
      try {
        return await Geolocator.getCurrentPosition(locationSettings: _settings(accuracy, seconds));
      } catch (_) {
        // essai suivant
      }
    }
    return lastKnown();
  }

  /// Positions successives de l'étudiant (point « vous êtes ici »).
  Stream<Position> passengerPositions() => Geolocator.getPositionStream(
        locationSettings: kIsWeb
            ? WebSettings(accuracy: LocationAccuracy.high, maximumAge: const Duration(seconds: 30))
            : const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 8),
      );

  LocationSettings _settings(LocationAccuracy accuracy, int seconds) => kIsWeb
      ? WebSettings(
          accuracy: accuracy,
          timeLimit: Duration(seconds: seconds),
          maximumAge: const Duration(minutes: 1),
        )
      : LocationSettings(accuracy: accuracy, timeLimit: Duration(seconds: seconds));
}
