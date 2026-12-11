import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../models/bus_location.dart';
import '../../models/service_message.dart';
import '../../models/transit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../services/realtime_gateway.dart';

/// Lignes actives (GET /routes).
final routesProvider = FutureProvider<List<RouteLine>>((ref) async {
  final routes = await ref.watch(transitRepositoryProvider).routes();
  return routes.where((r) => r.active).toList();
});

/// Arrêts de toutes les lignes, indexés par ligne (GET /routes/:id/stops).
final stopsByRouteProvider = FutureProvider<Map<String, List<Stop>>>((ref) async {
  final routes = await ref.watch(routesProvider.future);
  final repo = ref.watch(transitRepositoryProvider);
  final lists = await Future.wait(routes.map((r) => repo.stopsOf(r.id)));
  return {for (var i = 0; i < routes.length; i++) routes[i].id: lists[i]};
});

/// État de la connexion temps réel (Socket.IO).
final realtimeConnectedProvider = StreamProvider<bool>((ref) async* {
  final gateway = ref.watch(realtimeGatewayProvider);
  yield gateway.isConnected;
  yield* gateway.connection;
});

/// Annonces et incidents adressés à l'étudiant : notifications non lues
/// enregistrées par le serveur (GET /notifications), relevées à
/// intervalle régulier puis marquées comme lues une fois affichées.
final serviceMessagesProvider = StreamProvider<ServiceMessage>((ref) {
  final userId = ref.watch(authControllerProvider.select((a) => a is AuthSignedIn ? a.user.id : null));
  if (userId == null) return const Stream.empty();
  final repo = ref.watch(transitRepositoryProvider);
  final seen = <String>{};
  final out = StreamController<ServiceMessage>();

  Future<void> poll() async {
    try {
      final unread = await repo.unreadNotifications();
      // Le serveur renvoie la plus récente en premier : on affiche dans
      // l'ordre d'arrivée, la plus récente reste donc à l'écran.
      for (final m in unread.reversed) {
        final id = m.id;
        if (id != null && !seen.add(id)) continue;
        if (out.isClosed) return;
        out.add(m);
        if (id != null) unawaited(repo.markNotificationRead(id).catchError((Object _) {}));
      }
    } catch (_) {
      /* hors ligne : nouvel essai au prochain relevé */
    }
  }

  unawaited(poll());
  final timer = Timer.periodic(Env.notificationsPollInterval, (_) => poll());
  ref.onDispose(() {
    timer.cancel();
    out.close();
  });
  return out.stream;
});

final liveBusesProvider = NotifierProvider<LiveBusesController, Map<String, BusLocation>>(LiveBusesController.new);

/// Positions des bus en circulation, indexées par bus.
///
/// 1. instantané REST (GET /buses/active) ;
/// 2. connexion Socket.IO unique et abonnement à chaque bus (le backend
///    s'abonne bus par bus) ;
/// 3. mise à jour à chaque `bus:location`, retrait à la fin du trajet ;
/// 4. après une reconnexion, nouvel instantané REST (rien n'est manqué).
class LiveBusesController extends Notifier<Map<String, BusLocation>> {
  @override
  Map<String, BusLocation> build() {
    final gateway = ref.watch(realtimeGatewayProvider);
    gateway.connect();

    final subs = <StreamSubscription<dynamic>>[
      gateway.locations.listen(_onLocation),
      gateway.tripStatuses.listen(_onStatus),
      gateway.connection.listen((connected) {
        if (connected) _loadSnapshot();
      }),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });

    _subscribeAll(gateway);
    _loadSnapshot();
    return const {};
  }

  /// Abonnement à tous les bus : un trajet qui démarre plus tard est ainsi
  /// signalé par `trip:status`, sans attendre un rafraîchissement.
  Future<void> _subscribeAll(RealtimeGateway gateway) async {
    try {
      final ids = await ref.read(transitRepositoryProvider).busIds();
      if (ref.mounted) gateway.subscribeBuses(ids);
    } catch (_) {
      /* nouvel essai au prochain instantané */
    }
  }

  Future<void> _loadSnapshot() async {
    try {
      final buses = await ref.read(transitRepositoryProvider).activeBuses();
      if (!ref.mounted) return;
      final merged = {for (final b in buses) b.busId: b};
      // Conserver une position reçue en direct plus récente que l'instantané.
      for (final current in state.values) {
        final snap = merged[current.busId];
        if (snap == null || current.recordedAt.isAfter(snap.recordedAt)) {
          merged[current.busId] = current;
        }
      }
      state = merged;
      ref.read(realtimeGatewayProvider).subscribeBuses(buses.map((b) => b.busId).toList());
    } catch (_) {
      /* l'état réseau est affiché par ailleurs */
    }
  }

  void _onLocation(BusLocation loc) {
    final previous = state[loc.busId];
    // Un point plus ancien (renvoi hors ligne du chauffeur) ne remplace pas
    // une position plus récente.
    if (previous != null && previous.recordedAt.isAfter(loc.recordedAt)) return;
    // `bus:location` ne porte pas le numéro du bus : on garde celui connu,
    // sinon l'instantané REST le complète.
    state = {
      ...state,
      loc.busId: loc.busNumber == null && previous?.busNumber != null ? loc.withBusNumber(previous!.busNumber) : loc,
    };
    if (previous == null) _loadSnapshot();
  }

  void _onStatus(TripStatusEvent e) {
    final bus = state[e.busId];
    if (e.status == 'COMPLETED' || e.status == 'CANCELLED') {
      state = {...state}..remove(e.busId);
    } else if (bus != null) {
      state = {...state, e.busId: bus.copyWith(paused: e.status == 'PAUSED')};
    } else if (e.status == 'ACTIVE' || e.status == 'IN_PROGRESS') {
      _loadSnapshot();
    }
  }

  Future<void> refresh() => _loadSnapshot();
}

// ---------------------------------------------------------------------------
// Favoris (lignes et arrêts)
// ---------------------------------------------------------------------------

class Favorites {
  const Favorites({this.routeIds = const {}, this.stopIds = const {}});
  final Set<String> routeIds;
  final Set<String> stopIds;

  bool get isEmpty => routeIds.isEmpty && stopIds.isEmpty;
}

final favoritesProvider = NotifierProvider<FavoritesController, Favorites>(FavoritesController.new);

/// Favoris enregistrés sur le téléphone, par utilisateur. La synchronisation
/// avec la table `favorites` du serveur sera branchée quand l'API exposera
/// les routes correspondantes (voir DECISIONS.md, D-07).
class FavoritesController extends Notifier<Favorites> {
  String get _key {
    final auth = ref.read(authControllerProvider);
    final id = auth is AuthSignedIn ? auth.user.id : 'anonyme';
    return 'unibus.favorites.$id';
  }

  @override
  Favorites build() {
    ref.watch(authControllerProvider);
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const Favorites();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return Favorites(
        routeIds: (j['routes'] as List).cast<String>().toSet(),
        stopIds: (j['stops'] as List).cast<String>().toSet(),
      );
    } catch (_) {
      return const Favorites();
    }
  }

  void toggleRoute(String id) => _save(Favorites(routeIds: _toggle(state.routeIds, id), stopIds: state.stopIds));

  void toggleStop(String id) => _save(Favorites(routeIds: state.routeIds, stopIds: _toggle(state.stopIds, id)));

  static Set<String> _toggle(Set<String> set, String id) => set.contains(id) ? ({...set}..remove(id)) : {...set, id};

  void _save(Favorites f) {
    state = f;
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode({'routes': f.routeIds.toList(), 'stops': f.stopIds.toList()}));
  }
}
