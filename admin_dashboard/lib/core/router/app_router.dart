import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/login_screen.dart';
import '../../features/authentication/register_screen.dart';
import '../../features/buses/buses_screen.dart';
import '../../features/dashboard/admin_shell.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/lines/lines_screen.dart';
import '../../features/supervision/supervision_screen.dart';
import '../../features/trips/trips_screen.dart';
import '../../features/users/users_screen.dart';
import '../../providers/providers.dart';

/// Routeur de l'application. Redirige vers /login tant qu'aucun admin n'est
/// connecté, et vers /dashboard une fois la connexion faite.
final routerProvider = Provider<GoRouter>((ref) {
  // Pont entre l'état d'authentification Riverpod et le refresh de GoRouter.
  final refresh = ValueNotifier<bool>(ref.read(isAuthenticatedProvider));
  ref.onDispose(refresh.dispose);
  ref.listen<bool>(isAuthenticatedProvider, (_, next) => refresh.value = next);

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = ref.read(isAuthenticatedProvider);
      final loc = state.matchedLocation;
      final onAuthPage = loc == '/login' || loc == '/inscription';
      if (!loggedIn) return onAuthPage ? null : '/login';
      if (onAuthPage) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/inscription',
        builder: (context, state) => const RegisterScreen(),
      ),
      // Ossature commune (barre latérale + en-tête) autour des pages internes.
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/bus',
            builder: (context, state) => const BusesScreen(),
          ),
          GoRoute(
            path: '/utilisateurs',
            builder: (context, state) => const UsersScreen(),
          ),
          GoRoute(
            path: '/lignes',
            builder: (context, state) => const LinesScreen(),
          ),
          GoRoute(
            path: '/trajets',
            builder: (context, state) => const TripsScreen(),
          ),
          GoRoute(
            path: '/supervision',
            builder: (context, state) => const SupervisionScreen(),
          ),
        ],
      ),
    ],
  );
});
