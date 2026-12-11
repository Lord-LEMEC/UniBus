import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unibus_mobile/features/chauffeur/driver_controller.dart';
import 'package:unibus_mobile/features/chauffeur/tracking_controller.dart';
import 'package:unibus_mobile/features/chauffeur/widgets/trip_panel.dart';
import 'package:unibus_mobile/models/trip.dart';
import 'package:unibus_mobile/models/user.dart';
import 'package:unibus_mobile/providers/auth_provider.dart';
import 'package:unibus_mobile/providers/core_providers.dart';
import 'package:unibus_mobile/services/demo/demo_backend.dart';
import 'package:unibus_mobile/services/location_service.dart';

/// GPS simulé : accès réglable, aucun appel au vrai Geolocator.
class _FakeLocation extends LocationService {
  _FakeLocation(this.access);
  final LocationAccess access;
  final positions = StreamController<Position>.broadcast();
  int accessRequests = 0;

  @override
  Future<LocationAccess> ensureAccess() async {
    accessRequests++;
    return access;
  }

  @override
  Stream<ServiceStatus> serviceStatus() => const Stream.empty();

  @override
  Stream<Position> tripPositions() => positions.stream;

  @override
  Future<Position?> lastKnown() async => null;
}

/// Chauffeur déjà connecté (pas de lecture du stockage chiffré).
class _SignedInDriver extends AuthController {
  @override
  AuthState build() => const AuthSignedIn(
        AuthSession(
          accessToken: 'a',
          refreshToken: 'r',
          user: AppUser(id: 'd1', name: 'Koffi Démo', email: 'chauffeur@demo.unibus', role: UserRole.driver),
        ),
      );
}

/// Panneau de trajet affiché avec le trajet courant du contrôleur.
class _Harness extends ConsumerWidget {
  const _Harness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(driverControllerProvider).value?.trip;
    return trip == null ? const Text('chargement') : TripPanel(trip: trip);
  }
}

Future<(ProviderContainer, DemoDriverRepository, _FakeLocation)> _pumpPanel(
  WidgetTester tester, {
  LocationAccess access = LocationAccess.granted,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = DemoDriverRepository();
  final location = _FakeLocation(access);
  final container = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    authControllerProvider.overrideWith(_SignedInDriver.new),
    driverRepositoryProvider.overrideWithValue(repo),
    locationServiceProvider.overrideWithValue(location),
    onlineProvider.overrideWith((ref) => Stream.value(true)),
  ]);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: _Harness())),
      ),
    ),
  );
  // Affectation de démo (latence simulée de 450 ms).
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
  return (container, repo, location);
}

/// Démonte l'arbre pour libérer les minuteries du suivi GPS.
Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('la confirmation annonce la question et « Annuler » ne démarre rien', (tester) async {
    final handle = tester.ensureSemantics();
    final (container, _, location) = await _pumpPanel(tester);

    expect(find.text('Programmé'), findsWidgets);
    await tester.tap(find.text('Démarrer le trajet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Lisible par le lecteur d'écran, pas seulement à l'écran.
    expect(find.bySemanticsLabel('Démarrer le trajet ?'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('partagée avec les étudiants')), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await _settle(tester);

    expect(find.text('Démarrer le trajet ?'), findsNothing);
    expect(find.text('Programmé'), findsWidgets);
    expect(location.accessRequests, 0, reason: 'aucune demande GPS sans confirmation');
    expect(container.read(trackingControllerProvider).active, isFalse);

    handle.dispose();
    await _teardown(tester, container);
  });

  testWidgets('Démarrer puis confirmer : trajet en cours et suivi GPS actif', (tester) async {
    final (container, _, _) = await _pumpPanel(tester);

    await tester.tap(find.text('Démarrer le trajet'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Démarrer'));
    await _settle(tester);

    expect(find.text('En cours'), findsWidgets);
    expect(find.text('Suspendre'), findsOneWidget);
    expect(find.text('Terminer'), findsOneWidget);
    expect(find.text('Démarrer le trajet'), findsNothing);

    final tracking = container.read(trackingControllerProvider);
    expect(tracking.active, isTrue);
    expect(tracking.tripId, container.read(driverControllerProvider).value!.trip!.id);

    await _teardown(tester, container);
  });

  testWidgets('GPS refusé : le trajet ne démarre pas et le serveur n\'est pas appelé', (tester) async {
    final (container, _, location) = await _pumpPanel(tester, access: LocationAccess.denied);

    await tester.tap(find.text('Démarrer le trajet'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Démarrer'));
    await _settle(tester);

    expect(location.accessRequests, greaterThan(0));
    expect(find.text('Programmé'), findsWidgets);
    expect(find.text('Suspendre'), findsNothing);
    expect(container.read(trackingControllerProvider).active, isFalse);
    expect(container.read(driverControllerProvider).value!.trip!.status, TripStatus.scheduled);

    await _teardown(tester, container);
  });
}
