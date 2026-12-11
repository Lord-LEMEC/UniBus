import 'package:flutter_test/flutter_test.dart';
import 'package:unibus_mobile/core/router/app_router.dart';
import 'package:unibus_mobile/models/user.dart';
import 'package:unibus_mobile/providers/auth_provider.dart';

AuthSignedIn _signedIn(UserRole role) => AuthSignedIn(
      AuthSession(
        accessToken: 'a',
        refreshToken: 'r',
        user: AppUser(id: '1', name: 'Test', email: 't@demo.unibus', role: role),
      ),
    );

void main() {
  group('Redirections par rôle (cahier 3.2)', () {
    test('session en cours de lecture : tout passe par le démarrage', () {
      const auth = AuthRestoring();
      expect(redirectFor(auth, '/demarrage'), isNull);
      expect(redirectFor(auth, '/chauffeur'), '/demarrage');
      expect(redirectFor(auth, '/connexion'), '/demarrage');
    });

    test('déconnecté : seuls les écrans publics sont accessibles', () {
      const auth = AuthSignedOut();
      expect(redirectFor(auth, '/connexion'), isNull);
      expect(redirectFor(auth, '/inscription'), isNull);
      expect(redirectFor(auth, '/mot-de-passe-oublie'), isNull);
      expect(redirectFor(auth, '/demarrage'), '/connexion');
      expect(redirectFor(auth, '/chauffeur'), '/connexion');
      expect(redirectFor(auth, '/passager'), '/connexion');
      expect(redirectFor(auth, '/admin'), '/connexion');
    });

    test('chauffeur connecté : envoyé vers son espace, jamais celui des étudiants', () {
      final auth = _signedIn(UserRole.driver);
      expect(redirectFor(auth, '/demarrage'), '/chauffeur');
      expect(redirectFor(auth, '/connexion'), '/chauffeur');
      expect(redirectFor(auth, '/chauffeur'), isNull);
      expect(redirectFor(auth, '/passager'), '/chauffeur');
      expect(redirectFor(auth, '/passager/ligne/l1'), '/chauffeur');
      expect(redirectFor(auth, '/admin'), '/chauffeur');
    });

    test('étudiant connecté : son espace et ses sous-pages seulement', () {
      final auth = _signedIn(UserRole.student);
      expect(redirectFor(auth, '/inscription'), '/passager');
      expect(redirectFor(auth, '/passager'), isNull);
      expect(redirectFor(auth, '/passager/ligne/l1'), isNull);
      expect(redirectFor(auth, '/chauffeur'), '/passager');
      expect(redirectFor(auth, '/admin'), '/passager');
    });

    test('administrateur : renvoyé vers la page admin', () {
      final auth = _signedIn(UserRole.admin);
      expect(redirectFor(auth, '/connexion'), '/admin');
      expect(redirectFor(auth, '/chauffeur'), '/admin');
      expect(redirectFor(auth, '/admin'), isNull);
    });

    test('un chemin qui commence seulement comme un espace ne passe pas', () {
      expect(redirectFor(_signedIn(UserRole.driver), '/chauffeurX'), '/chauffeur');
    });
  });
}
