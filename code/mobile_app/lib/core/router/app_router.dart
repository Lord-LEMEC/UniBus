import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin_notice_screen.dart';
import '../../features/authentication/forgot_password_screen.dart';
import '../../features/authentication/login_screen.dart';
import '../../features/authentication/register_screen.dart';
import '../../features/authentication/splash_screen.dart';
import '../../features/chauffeur/driver_home_screen.dart';
import '../../features/passager/line_detail_screen.dart';
import '../../features/passager/passenger_shell.dart';
import '../../features/passager/student_style.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';

/// Espace d'accueil selon le rôle (cahier 3.2).
String homeFor(UserRole role) => switch (role) {
      UserRole.driver => '/chauffeur',
      UserRole.student => '/passager',
      UserRole.admin => '/admin',
    };

const _publicRoutes = {'/connexion', '/inscription', '/mot-de-passe-oublie'};

/// Où envoyer l'utilisateur qui demande [loc] avec la session [auth]
/// (`null` = il peut y aller). Fonction pure, testée sans lancer l'app.
String? redirectFor(AuthState auth, String loc) {
  if (auth is AuthRestoring) return loc == '/demarrage' ? null : '/demarrage';

  if (auth is AuthSignedOut) {
    return _publicRoutes.contains(loc) ? null : '/connexion';
  }

  final home = homeFor((auth as AuthSignedIn).user.role);
  // Connecté : pas d'accès aux écrans publics ni aux espaces d'un autre
  // rôle. Le serveur vérifie aussi chaque permission (cahier 10).
  if (loc == '/demarrage' || _publicRoutes.contains(loc)) return home;
  if (loc != home && !loc.startsWith('$home/')) return home;
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // Pont Riverpod → GoRouter : le routeur réévalue la redirection à chaque
  // changement de session.
  final refresh = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/demarrage',
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(refresh.value, state.matchedLocation),
    routes: [
      GoRoute(path: '/demarrage', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/connexion', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/inscription', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/mot-de-passe-oublie',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      // Même identité que l'espace étudiant : bleu nuit et verre liquide.
      GoRoute(
        path: '/chauffeur',
        builder: (_, _) => Theme(data: studentTheme(), child: const DriverHomeScreen()),
      ),
      GoRoute(
        path: '/passager',
        builder: (_, _) => const PassengerShell(),
        routes: [
          GoRoute(
            path: 'ligne/:id',
            builder: (_, state) => Theme(
              data: studentTheme(),
              child: LineDetailScreen(routeId: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminNoticeScreen()),
    ],
  );
});
