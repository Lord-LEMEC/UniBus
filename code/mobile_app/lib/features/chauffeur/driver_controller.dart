import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../models/incident.dart';
import '../../models/trip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../services/location_service.dart';
import 'tracking_controller.dart';

final driverControllerProvider = AsyncNotifierProvider<DriverController, DriverAssignment?>(
  DriverController.new,
);

/// Affectation du chauffeur et cycle de vie du trajet
/// (démarrer, suspendre, reprendre, terminer : cahier 4.2).
class DriverController extends AsyncNotifier<DriverAssignment?> {
  @override
  Future<DriverAssignment?> build() async {
    // Rechargée à chaque changement d'utilisateur connecté.
    final userId = ref.watch(
      authControllerProvider.select((a) => a is AuthSignedIn ? a.session.user.id : null),
    );
    if (userId == null) return null;
    final assignment = await ref.read(driverRepositoryProvider).myAssignment();
    // Application relancée pendant un trajet en cours : le suivi reprend.
    final trip = assignment?.trip;
    if (trip != null && trip.status == TripStatus.inProgress) {
      unawaited(_resumeTrackingSilently(trip.id));
    }
    return assignment;
  }

  Future<void> _resumeTrackingSilently(String tripId) async {
    final tracking = ref.read(trackingControllerProvider.notifier);
    if (await tracking.ensureAccess() == LocationAccess.granted) {
      await tracking.start(tripId);
    }
  }

  Future<void> refresh() async {
    // Recharge en conservant l'affectation affichée pendant le chargement.
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {
      /* l'erreur est exposée par l'état */
    }
  }

  /// Exécute une action sur le trajet. Lève une [ApiException] lisible.
  Future<void> perform(TripAction action) async {
    final assignment = state.value;
    final trip = assignment?.trip;
    if (assignment == null || trip == null) {
      throw const ApiException('Aucun trajet ne vous est attribué.');
    }
    final tracking = ref.read(trackingControllerProvider.notifier);

    // Le GPS doit être disponible AVANT de démarrer ou reprendre : sinon le
    // trajet serait « en cours » sans aucune position partagée.
    if (action == TripAction.start || action == TripAction.resume) {
      final access = await tracking.ensureAccess();
      if (access != LocationAccess.granted) {
        throw ApiException(_accessMessage(access));
      }
    }
    if (action == TripAction.pause || action == TripAction.end) {
      // Dernières positions AVANT le changement d'état : une fois le trajet
      // suspendu ou clos, le serveur les refuserait.
      await tracking.flushNow();
    }

    final updated = await ref.read(driverRepositoryProvider).changeTripState(trip.id, action);
    state = AsyncData(assignment.withTrip(updated));

    switch (action) {
      case TripAction.start:
      case TripAction.resume:
        await tracking.start(updated.id);
      case TripAction.pause:
        await tracking.pause();
      case TripAction.end:
        await tracking.stop();
    }
  }

  Future<void> reportIncident(IncidentType type, String description) async {
    final tracking = ref.read(trackingControllerProvider);
    final fix = tracking.lastFix ?? await ref.read(locationServiceProvider).lastKnown();
    final trip = state.value?.trip;
    await ref
        .read(driverRepositoryProvider)
        .reportIncident(
          IncidentDraft(
            type: type,
            description: description.trim(),
            tripId: trip != null && trip.status.isRunning ? trip.id : null,
            latitude: fix?.latitude,
            longitude: fix?.longitude,
          ),
        );
  }

  static String _accessMessage(LocationAccess access) => switch (access) {
    LocationAccess.serviceDisabled =>
      'Activez la localisation (GPS) du téléphone pour démarrer le trajet.',
    LocationAccess.deniedForever =>
      "UniBus n'a pas accès à la position. Autorisez-la dans les réglages du téléphone.",
    _ => 'UniBus a besoin de votre position pour partager le trajet.',
  };
}
