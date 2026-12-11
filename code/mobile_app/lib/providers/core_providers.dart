import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';
import '../core/network/api_client.dart';
import '../core/storage/session_store.dart';
import '../services/demo/demo_backend.dart';
import '../services/location_service.dart';
import '../services/offline_location_queue.dart';
import '../services/realtime_gateway.dart';
import '../services/repositories.dart';
import 'auth_provider.dart';

/// Fourni dans main() une fois SharedPreferences chargé.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Surchargé dans main()'),
);

final sessionStoreProvider = Provider<SessionStore>((ref) => SessionStore());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    store: ref.watch(sessionStoreProvider),
    onSessionExpired: () =>
        ref.read(authControllerProvider.notifier).sessionExpired(),
  );
});

// Choix de l'implémentation : API réelle ou démonstration isolée.

final authRepositoryProvider = Provider<AuthRepository>((ref) => Env.demo
    ? DemoAuthRepository()
    : ApiAuthRepository(ref.watch(apiClientProvider).dio));

final driverRepositoryProvider = Provider<DriverRepository>((ref) => Env.demo
    ? DemoDriverRepository()
    : ApiDriverRepository(ref.watch(apiClientProvider).dio));

final transitRepositoryProvider = Provider<TransitRepository>((ref) => Env.demo
    ? DemoTransitRepository()
    : ApiTransitRepository(ref.watch(apiClientProvider).dio));

/// Une connexion par session : changer d'utilisateur ferme l'ancienne socket.
final realtimeGatewayProvider = Provider<RealtimeGateway>((ref) {
  ref.watch(authControllerProvider.select(
      (a) => a is AuthSignedIn ? a.session.user.id : null));
  final gateway = Env.demo
      ? DemoRealtimeGateway()
      : SocketRealtimeGateway(
          // Jeton relu (et renouvelé si besoin) à chaque connexion.
          token: ({bool forceRefresh = false}) =>
              ref.read(apiClientProvider).freshAccessToken(force: forceRefresh),
        );
  ref.onDispose(gateway.dispose);
  return gateway;
});

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

final offlineQueueProvider = Provider<OfflineLocationQueue>(
  (ref) => OfflineLocationQueue(ref.watch(sharedPreferencesProvider)),
);

/// Vrai si le téléphone a une interface réseau active (Wi-Fi, données...).
final onlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  bool hasNetwork(List<ConnectivityResult> r) =>
      r.any((c) => c != ConnectivityResult.none);
  yield hasNetwork(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(hasNetwork);
});
