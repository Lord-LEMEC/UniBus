import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:admin_dashboard/providers/providers.dart';

void main() {
  test('Les statistiques du tableau de bord se calculent sur les données démo',
      () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final stats = container.read(dashboardStatsProvider);

    // Cohérence de base des compteurs.
    expect(stats.totalBuses, greaterThan(0));
    expect(stats.activeBuses, lessThanOrEqualTo(stats.totalBuses));
    expect(stats.drivers, greaterThan(0));
    expect(stats.students, greaterThan(0));
  });

  test('La connexion refuse un formulaire vide et accepte un e-mail valide', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final auth = container.read(authProvider.notifier);

    expect(auth.signIn('', ''), isNotNull); // erreur attendue
    expect(container.read(isAuthenticatedProvider), isFalse);

    expect(auth.signIn('admin@unibus.ci', 'secret'), isNull); // succès
    expect(container.read(isAuthenticatedProvider), isTrue);
  });
}
