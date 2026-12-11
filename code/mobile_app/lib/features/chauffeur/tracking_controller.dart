import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../models/gps_point.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../services/location_service.dart';

/// État du GPS tel qu'affiché au chauffeur (cahier 4.2 : « état du GPS »).
enum GpsHealth { idle, searching, good, weak, disabled, denied }

class TrackingState {
  const TrackingState({
    this.tripId,
    this.active = false,
    this.gps = GpsHealth.idle,
    this.lastFix,
    this.lastSentAt,
    this.pending = 0,
    this.sentCount = 0,
    this.lastError,
    this.pausedAt,
  });

  /// Trajet suivi (conservé pendant une pause).
  final String? tripId;

  /// Vrai quand le flux GPS tourne et que les positions sont transmises.
  final bool active;
  final GpsHealth gps;
  final Position? lastFix;

  /// Dernière fois que le serveur a accepté des positions.
  final DateTime? lastSentAt;

  /// Positions en attente dans la file hors ligne.
  final int pending;
  final int sentCount;
  final String? lastError;

  /// Moment de la mise en pause (affiché « En pause depuis … »). Connu
  /// seulement si la pause a été faite depuis ce téléphone.
  final DateTime? pausedAt;

  TrackingState copyWith({
    String? tripId,
    bool clearTrip = false,
    bool? active,
    GpsHealth? gps,
    Position? lastFix,
    DateTime? lastSentAt,
    int? pending,
    int? sentCount,
    String? lastError,
    bool clearError = false,
    DateTime? pausedAt,
    bool clearPause = false,
  }) => TrackingState(
    tripId: clearTrip ? null : (tripId ?? this.tripId),
    active: active ?? this.active,
    gps: gps ?? this.gps,
    lastFix: lastFix ?? this.lastFix,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    pending: pending ?? this.pending,
    sentCount: sentCount ?? this.sentCount,
    lastError: clearError ? null : (lastError ?? this.lastError),
    pausedAt: clearPause ? null : (pausedAt ?? this.pausedAt),
  );
}

final trackingControllerProvider = NotifierProvider<TrackingController, TrackingState>(
  TrackingController.new,
);

/// Suivi GPS du trajet : récupère les positions, applique la fréquence
/// adaptative, les place dans la file locale puis les transmet au backend.
///
/// Chaîne : GPS → file locale (persistée) → POST /tracking/locations.
/// Toute position passe par la file : rien n'est perdu pendant une coupure,
/// et l'horodatage d'origine est conservé (cahier 4.2).
///
/// Ordre d'envoi : la position la plus récente d'abord (c'est elle que
/// voient les étudiants), puis l'arriéré du plus ancien au plus récent, à
/// un rythme qui laisse passer le direct sous la limite du serveur.
class TrackingController extends Notifier<TrackingState> {
  StreamSubscription<Position>? _positions;
  StreamSubscription<ServiceStatus>? _service;
  Timer? _retryTimer;
  Timer? _searchTimer;
  DateTime? _lastAccepted;

  /// Envoi en cours, partagé : un seul à la fois.
  Future<void>? _flushTask;

  /// Heure de mesure de la dernière position transmise « en direct » : tout
  /// point plus récent passe avant l'arriéré.
  DateTime? _liveSentAt;

  LocationService get _location => ref.read(locationServiceProvider);

  @override
  TrackingState build() {
    final queue = ref.read(offlineQueueProvider);

    // Relance de l'envoi dès que le réseau revient.
    ref.listen(onlineProvider, (prev, next) {
      if (next.value == true && prev?.value != true) _flush();
    });

    // Filet de sécurité : nouvelle tentative régulière tant que la file
    // n'est pas vide (même après la fin du trajet).
    _retryTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!queue.isEmpty) _flush();
    });

    // Session terminée (déconnexion, session expirée, autre compte) : le
    // GPS s'arrête, plus aucune position n'est partagée. La file est gardée
    // et sera renvoyée si le même chauffeur se reconnecte.
    final signedInUser = authControllerProvider.select(
      (a) => a is AuthSignedIn ? a.user.id : null,
    );
    ref.listen(signedInUser, (prev, next) {
      if (prev != null && next != prev) unawaited(_endSession());
    });

    ref.onDispose(() {
      _positions?.cancel();
      _service?.cancel();
      _retryTimer?.cancel();
      _searchTimer?.cancel();
    });

    if (!queue.isEmpty) Future.microtask(_flush);
    return TrackingState(pending: queue.length);
  }

  /// Vérifie et demande l'accès à la localisation. Met à jour l'état GPS.
  Future<LocationAccess> ensureAccess() async {
    final access = await _location.ensureAccess();
    _applyAccess(access);
    return access;
  }

  void _applyAccess(LocationAccess access) {
    switch (access) {
      case LocationAccess.serviceDisabled:
        state = state.copyWith(gps: GpsHealth.disabled);
      case LocationAccess.denied:
      case LocationAccess.deniedForever:
        state = state.copyWith(gps: GpsHealth.denied);
      case LocationAccess.granted:
        if (state.gps == GpsHealth.disabled || state.gps == GpsHealth.denied) {
          state = state.copyWith(gps: state.active ? GpsHealth.searching : GpsHealth.idle);
        }
    }
  }

  /// Démarre (ou reprend) la transmission pour [tripId].
  Future<void> start(String tripId) async {
    if (state.active && state.tripId == tripId) return;
    await _stopStream();
    _lastAccepted = null;
    // Nouveau trajet : le compteur « positions envoyées » repart de zéro
    // (une reprise après pause garde le même trajet et le même compteur).
    final newTrip = state.tripId != tripId;
    state = state.copyWith(
      tripId: tripId,
      sentCount: newTrip ? 0 : null,
      active: true,
      gps: GpsHealth.searching,
      clearError: true,
      clearPause: true,
    );

    _service = _location.serviceStatus().listen((status) {
      state = state.copyWith(
        gps: status == ServiceStatus.disabled ? GpsHealth.disabled : GpsHealth.searching,
      );
    });

    _positions = _location.tripPositions().listen(
      _onPosition,
      onError: (Object e) {
        state = state.copyWith(
          gps: e is LocationServiceDisabledException
              ? GpsHealth.disabled
              : e is PermissionDeniedException
              ? GpsHealth.denied
              : GpsHealth.weak,
        );
      },
    );
    _armSearchWatchdog();
  }

  /// Pause : le flux GPS est coupé, plus aucune position n'est partagée.
  Future<void> pause() async {
    await _stopStream();
    state = state.copyWith(active: false, gps: GpsHealth.idle, pausedAt: DateTime.now());
    unawaited(_flush());
  }

  /// Fin du trajet : coupe le flux et tente un dernier envoi.
  Future<void> stop() async {
    await _stopStream();
    state = state.copyWith(active: false, gps: GpsHealth.idle, clearTrip: true, clearPause: true);
    await flushNow();
  }

  /// Envoi immédiat de la file, avant de suspendre ou terminer. Attente
  /// bornée : un gros arriéré (envoi espacé) ne bloque pas le chauffeur, la
  /// suite continue en arrière-plan.
  Future<void> flushNow({Duration maxWait = const Duration(seconds: 10)}) =>
      _flush().timeout(maxWait, onTimeout: () {});

  Future<void> _endSession() async {
    await _stopStream();
    _lastAccepted = null;
    _liveSentAt = null;
    if (!ref.mounted) return;
    state = state.copyWith(
      active: false,
      gps: GpsHealth.idle,
      clearTrip: true,
      clearPause: true,
      clearError: true,
    );
  }

  Future<void> _stopStream() async {
    _searchTimer?.cancel();
    await _positions?.cancel();
    await _service?.cancel();
    _positions = null;
    _service = null;
  }

  /// Si aucune mesure n'arrive pendant 20 s, le GPS est signalé « en recherche ».
  void _armSearchWatchdog() {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(seconds: 20), () {
      if (state.active && state.gps != GpsHealth.disabled) {
        state = state.copyWith(gps: GpsHealth.searching);
      }
    });
  }

  Future<void> _onPosition(Position p) async {
    final tripId = state.tripId;
    if (!state.active || tripId == null) return;
    _armSearchWatchdog();

    final weak = p.accuracy > 30;
    state = state.copyWith(lastFix: p, gps: weak ? GpsHealth.weak : GpsHealth.good);

    // Mesure trop imprécise : affichée au chauffeur mais non transmise.
    if (p.accuracy > Env.maxAccuracyMeters) return;

    // Fréquence adaptative (cahier 4.2) : 4 s en mouvement, 12 s à l'arrêt.
    final moving = p.speed >= Env.movingSpeedMs;
    final interval = moving ? Env.sendIntervalMoving : Env.sendIntervalStopped;
    final now = DateTime.now();
    if (_lastAccepted != null && now.difference(_lastAccepted!) < interval) return;
    _lastAccepted = now;

    final point = GpsPoint(
      tripId: tripId,
      latitude: p.latitude,
      longitude: p.longitude,
      speed: p.speed >= 0 ? p.speed * 3.6 : null,
      // Le cap n'a de sens qu'en mouvement.
      heading: moving && p.heading >= 0 ? p.heading : null,
      accuracy: p.accuracy,
      recordedAt: p.timestamp.toUtc(),
    );
    final queue = ref.read(offlineQueueProvider);
    await queue.add(point);
    state = state.copyWith(pending: queue.length);
    unawaited(_flush());
  }

  Future<void> _flush() => _flushTask ??= _drain().whenComplete(() => _flushTask = null);

  Future<void> _drain() async {
    final queue = ref.read(offlineQueueProvider);
    if (queue.isEmpty) return;
    if (ref.read(onlineProvider).value == false) return;
    // Hors session, l'envoi échouerait (401) : la file attend la reconnexion.
    if (ref.read(authControllerProvider) is! AuthSignedIn) return;

    while (!queue.isEmpty) {
      // Le serveur range un point plus ancien que le dernier reçu dans
      // l'historique, sans le diffuser : le direct peut passer devant.
      final newest = queue.newest;
      final live = _liveSentAt == null || newest.recordedAt.isAfter(_liveSentAt!);
      final point = live ? newest : queue.oldest;
      try {
        await ref.read(driverRepositoryProvider).sendLocation(point);
        await queue.remove([point]);
        if (live) _liveSentAt = point.recordedAt;
        if (!ref.mounted) return;
        state = state.copyWith(
          pending: queue.length,
          lastSentAt: DateTime.now(),
          sentCount: state.sentCount + 1,
          clearError: true,
        );
      } on ApiException catch (e) {
        if (!ref.mounted) return;
        final rejected =
            !e.isNetwork &&
            e.statusCode != null &&
            e.statusCode! >= 400 &&
            e.statusCode! < 500 &&
            e.statusCode != 401 &&
            e.statusCode != 429;
        if (rejected) {
          // Point refusé définitivement (trajet clos, position trop
          // ancienne...) : seul CE point est écarté, les autres restent.
          await queue.remove([point]);
          state = state.copyWith(pending: queue.length, lastError: e.message);
          continue;
        }
        state = state.copyWith(lastError: e.message);
        break; // réseau, session, limite atteinte : on réessaiera plus tard
      }
      // Arriéré : envoi espacé pour rester sous la limite du serveur.
      if (!live && !queue.isEmpty) {
        await Future<void>.delayed(Env.backlogSendInterval);
        if (!ref.mounted) return;
      }
    }
  }
}
