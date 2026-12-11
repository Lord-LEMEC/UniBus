import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/bus_location.dart';
import '../../models/transit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import 'transit_providers.dart';

/// Onglets de l'espace étudiant.
enum StudentTab { home, map, lines, profile }

final passengerTabProvider = NotifierProvider<PassengerTab, StudentTab>(PassengerTab.new);

class PassengerTab extends Notifier<StudentTab> {
  @override
  StudentTab build() {
    ref.watch(authControllerProvider.select((a) => a is AuthSignedIn ? a.user.id : null));
    return StudentTab.home; // on arrive toujours sur l'accueil (profil + mon car)
  }

  void select(StudentTab tab) => state = tab;
}

/// Ligne mise en avant sur la carte (null = toutes les lignes).
final mapFilterProvider = NotifierProvider<MapFilter, String?>(MapFilter.new);

class MapFilter extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? routeId) => state = routeId;
}

/// « Mon car » : la ligne que l'étudiant prend habituellement.
/// Enregistrée sur le téléphone, par utilisateur.
final myLineProvider = NotifierProvider<MyLine, String?>(MyLine.new);

class MyLine extends Notifier<String?> {
  String get _key {
    final auth = ref.read(authControllerProvider);
    return 'unibus.my_line.${auth is AuthSignedIn ? auth.user.id : 'anonyme'}';
  }

  @override
  String? build() {
    ref.watch(authControllerProvider);
    return ref.read(sharedPreferencesProvider).getString(_key);
  }

  void set(String routeId) {
    state = routeId;
    ref.read(sharedPreferencesProvider).setString(_key, routeId);
  }
}

/// Ligne effective : celle choisie, sinon la première ligne favorite.
final effectiveMyLineProvider = Provider<RouteLine?>((ref) {
  final routes = ref.watch(routesProvider).value ?? const <RouteLine>[];
  if (routes.isEmpty) return null;
  final chosen = ref.watch(myLineProvider);
  final favs = ref.watch(favoritesProvider).routeIds;
  for (final id in [chosen, ...favs]) {
    final match = routes.where((r) => r.id == id);
    if (match.isNotEmpty) return match.first;
  }
  return null;
});

/// Car de « ma ligne » à suivre : de préférence une position en direct et
/// non suspendue, sinon la plus récente connue.
final myBusProvider = Provider<BusLocation?>((ref) {
  final line = ref.watch(effectiveMyLineProvider);
  if (line == null) return null;
  final buses = ref.watch(liveBusesProvider).values.where((b) => b.routeId == line.id).toList()
    ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  if (buses.isEmpty) return null;
  final live = buses.where((b) => b.freshness() == Freshness.live && !b.paused);
  return live.isNotEmpty ? live.first : buses.first;
});

/// Demande de recentrage de la carte (bouton « Où est mon car ? »).
class MapFocusRequest {
  const MapFocusRequest({required this.routeId, this.busId, required this.at});
  final String routeId;
  final String? busId;

  /// Horodatage : deux demandes identiques successives restent distinctes.
  final DateTime at;
}

final mapFocusProvider = NotifierProvider<MapFocus, MapFocusRequest?>(MapFocus.new);

class MapFocus extends Notifier<MapFocusRequest?> {
  @override
  MapFocusRequest? build() => null;

  void request({required String routeId, String? busId}) =>
      state = MapFocusRequest(routeId: routeId, busId: busId, at: DateTime.now());

  void consumed() => state = null;
}
