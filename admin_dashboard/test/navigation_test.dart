import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_dashboard/core/router/app_router.dart';
import 'package:admin_dashboard/core/theme/app_theme.dart';
import 'package:admin_dashboard/providers/providers.dart';

/// Vérifie qu'on peut naviguer entre TOUS les écrans sans erreur grave
/// (notamment plus de « Duplicate GlobalKey » avec les cartes).
///
/// Les cartes essaient de charger des tuiles réseau, ce qui échoue en test
/// (erreur 400). On IGNORE ces erreurs de tuiles et on ne retient que les
/// vraies erreurs de framework.
void main() {
  testWidgets('Navigation entre tous les écrans sans crash grave',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // On collecte toutes les erreurs au lieu de laisser le test échouer dessus.
    final errors = <String>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      errors.add(details.exception.toString());
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    bool isSerious(String e) {
      // Les erreurs réseau de tuiles de carte sont attendues en test.
      if (e.contains('tile.openstreetmap.org') ||
          e.contains('ClientException') ||
          e.contains('HttpException') ||
          e.contains('status 400')) {
        return false;
      }
      // Ce qui nous intéresse : conflits d'arbre de widgets.
      return e.contains('GlobalKey') ||
          e.contains('deactivated') ||
          e.contains('_elements.contains') ||
          e.contains('Duplicate') ||
          e.contains('framework.dart') ||
          e.contains('navigator.dart') ||
          e.contains('Assertion failed');
    }

    final container = ProviderContainer(overrides: [
      clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
    ]);
    addTearDown(container.dispose);

    container.read(authProvider.notifier).signIn('admin@unibus.ci', 'secret');
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    const parcours = [
      '/bus',
      '/utilisateurs',
      '/lignes',
      '/trajets',
      '/supervision',
      '/dashboard',
      '/supervision',
      '/dashboard',
      '/trajets',
      '/supervision',
      '/bus',
    ];

    for (final path in parcours) {
      router.go(path);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    // On vide les exceptions attrapées par le harnais (tuiles réseau).
    while (tester.takeException() != null) {}

    final serious = errors.where(isSerious).toList();
    expect(
      serious,
      isEmpty,
      reason: 'Erreurs graves détectées pendant la navigation :\n'
          '${serious.join('\n')}',
    );
  });
}
