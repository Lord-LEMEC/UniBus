import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unibus_mobile/features/passager/line_detail_screen.dart';
import 'package:unibus_mobile/features/passager/map_screen.dart';
import 'package:unibus_mobile/features/passager/passenger_shell.dart';
import 'package:unibus_mobile/features/passager/student_home_screen.dart';
import 'package:unibus_mobile/features/passager/student_providers.dart';
import 'package:unibus_mobile/features/passager/student_style.dart';
import 'package:unibus_mobile/widgets/liquid_glass.dart';
import 'package:unibus_mobile/models/user.dart';
import 'package:unibus_mobile/providers/auth_provider.dart';
import 'package:unibus_mobile/providers/core_providers.dart';
import 'package:unibus_mobile/services/demo/demo_backend.dart';
import 'package:unibus_mobile/services/location_service.dart';

/// Localisation refusée : la carte ne dépend d'aucun GPS.
class _NoLocation extends LocationService {
  @override
  Future<LocationAccess> ensureAccess() async => LocationAccess.denied;
  @override
  Future<Position?> current() async => null;
  @override
  Stream<Position> passengerPositions() => const Stream.empty();
}

/// Localisation accordée : l'étudiant est à Abidjan (le cas de la capture).
class _AtAbidjan extends LocationService {
  final _here = Position(
    latitude: 5.3460,
    longitude: -3.9880,
    timestamp: DateTime(2026, 12, 4),
    accuracy: 12,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
  @override
  Future<LocationAccess> ensureAccess() async => LocationAccess.granted;
  @override
  Future<Position?> current() async => _here;
  @override
  Stream<Position> passengerPositions() => Stream.value(_here);
}

class _Student extends AuthController {
  @override
  AuthState build() => const AuthSignedIn(
    AuthSession(
      accessToken: 'a',
      refreshToken: 'r',
      user: AppUser(id: 'e1', name: 'Awa Démo', email: 'etudiant@demo.unibus', role: UserRole.student),
    ),
  );
}

void main() {
  for (final (size, located) in [
    (const Size(390, 844), false),
    (const Size(1920, 1000), false),
    (const Size(390, 844), true),
    (const Size(1920, 1000), true),
  ]) {
    final where = located ? 'position connue' : 'localisation refusée';
    testWidgets('carte étudiant : panneau du bas sans erreur (${size.width.toInt()} px, $where)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authControllerProvider.overrideWith(_Student.new),
            transitRepositoryProvider.overrideWithValue(DemoTransitRepository()),
            realtimeGatewayProvider.overrideWith((ref) {
              final g = DemoRealtimeGateway();
              ref.onDispose(g.dispose);
              return g;
            }),
            locationServiceProvider.overrideWithValue(located ? _AtAbidjan() : _NoLocation()),
            onlineProvider.overrideWith((ref) => Stream.value(true)),
          ],
          child: MaterialApp(theme: studentTheme(), home: const Scaffold(body: PassengerMapScreen())),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      FlutterError.onError = previous;
      // Ignorés : tuiles de carte non chargées hors réseau, et débordements
      // dus à la police des tests (chaque lettre y est un carré plein).
      final relevant = errors
          .where((e) => !e.toString().contains('HTTP request failed') && !e.toString().contains('overflowed'))
          .toList();
      expect(relevant, isEmpty, reason: relevant.map((e) => e.exceptionAsString()).join('\n---\n'));
      expect(find.text('Cars en route'), findsOneWidget);
      expect(find.text('Autour de moi'), findsNothing);
      expect(find.byType(ErrorWidget), findsNothing);

      // Fermeture : les minuteries de la démo s'arrêtent avec l'écran.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('bouton « ⋮ » : sort les commandes, puis les range', (tester) async {
    var zooms = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: studentTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: MapToolsDial(
              children: [
                GlassIconButton(icon: Icons.add_rounded, tooltip: 'Zoomer', onPressed: () => zooms++),
                GlassIconButton(icon: Icons.refresh_rounded, tooltip: 'Actualiser', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );

    // Fermé : la carte est dégagée, rien à toucher.
    expect(find.byTooltip('Zoomer').hitTestable(), findsNothing);

    await tester.tap(find.byTooltip('Afficher les commandes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zoomer'));
    expect(zooms, 1);
    expect(find.byTooltip('Actualiser').hitTestable(), findsOneWidget);

    await tester.tap(find.byTooltip('Ranger les commandes'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Zoomer').hitTestable(), findsNothing);
    expect(find.byTooltip('Afficher les commandes'), findsOneWidget);
  });

  testWidgets('bouton « ⋮ » en bas : les commandes montent au-dessus de lui', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: studentTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomRight,
            child: MapToolsDial(
              upward: true,
              children: [
                GlassIconButton(icon: Icons.add_rounded, tooltip: 'Zoomer', onPressed: () {}),
                GlassIconButton(icon: Icons.refresh_rounded, tooltip: 'Actualiser', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('Zoomer').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('Afficher les commandes'));
    await tester.pumpAndSettle();
    final button = tester.getCenter(find.byTooltip('Ranger les commandes'));
    final zoom = tester.getCenter(find.byTooltip('Zoomer'));
    final refresh = tester.getCenter(find.byTooltip('Actualiser'));
    expect(zoom.dy, lessThan(refresh.dy));
    expect(refresh.dy, lessThan(button.dy));
    expect(find.byTooltip('Zoomer').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Ranger les commandes'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Zoomer').hitTestable(), findsNothing);
  });

  testWidgets("la page d'une ligne a aussi le décor de Mon car", (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(_Student.new),
        transitRepositoryProvider.overrideWithValue(DemoTransitRepository()),
        realtimeGatewayProvider.overrideWith((ref) {
          final g = DemoRealtimeGateway();
          ref.onDispose(g.dispose);
          return g;
        }),
        locationServiceProvider.overrideWithValue(_NoLocation()),
        onlineProvider.overrideWith((ref) => Stream.value(true)),
      ],
    );
    for (final id in ['demo-l1', 'inconnue']) {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: studentTheme(), home: LineDetailScreen(routeId: id)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CityBackdrop), findsOneWidget, reason: id);
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, Colors.transparent);
    }
    expect(find.text('Ligne introuvable'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('Lignes et Profil ont le même décor que Mon car', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(_Student.new),
        transitRepositoryProvider.overrideWithValue(DemoTransitRepository()),
        realtimeGatewayProvider.overrideWith((ref) {
          final g = DemoRealtimeGateway();
          ref.onDispose(g.dispose);
          return g;
        }),
        locationServiceProvider.overrideWithValue(_NoLocation()),
        onlineProvider.overrideWith((ref) => Stream.value(true)),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MaterialApp(home: PassengerShell())),
    );
    await tester.pump(const Duration(milliseconds: 500));
    // Mon car dessine son propre décor (avec la parallaxe).
    expect(find.byType(CityBackdrop), findsOneWidget);

    for (final (tab, expected) in [
      (StudentTab.lines, findsNWidgets(2)),
      (StudentTab.profile, findsNWidgets(2)),
      (StudentTab.map, findsOneWidget),
    ]) {
      container.read(passengerTabProvider.notifier).select(tab);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CityBackdrop, skipOffstage: false), expected, reason: '$tab');
    }

    FlutterError.onError = previous;
    final relevant = errors
        .where((e) => !e.toString().contains('HTTP request failed') && !e.toString().contains('overflowed'))
        .toList();
    expect(relevant, isEmpty, reason: relevant.map((e) => e.exceptionAsString()).join('\n---\n'));
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 30));
  });
}
