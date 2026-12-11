import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';
import 'core_providers.dart';

sealed class AuthState {
  const AuthState();
}

/// Lecture de la session enregistrée en cours (écran de démarrage).
class AuthRestoring extends AuthState {
  const AuthRestoring();
}

class AuthSignedOut extends AuthState {
  const AuthSignedOut({this.expired = false});

  /// Vrai si la session a expiré (refresh refusé) : message à afficher.
  final bool expired;
}

class AuthSignedIn extends AuthState {
  const AuthSignedIn(this.session);
  final AuthSession session;
  AppUser get user => session.user;
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    _restore();
    return const AuthRestoring();
  }

  Future<void> _restore() async {
    final session = await ref.read(sessionStoreProvider).read();
    state = session == null ? const AuthSignedOut() : AuthSignedIn(session);
  }

  /// Lève une ApiException avec un message lisible en cas d'échec.
  ///
  /// [beforeEnter] : attendu une fois la session acceptée et enregistrée,
  /// juste avant d'ouvrir l'espace du rôle (animation de départ de l'écran
  /// de connexion). Jamais appelé en cas d'échec.
  Future<void> login(
    String identifier,
    String password, {
    Future<void> Function()? beforeEnter,
  }) async {
    final session =
        await ref.read(authRepositoryProvider).login(identifier, password);
    await ref.read(sessionStoreProvider).save(session);
    await beforeEnter?.call();
    state = AuthSignedIn(session);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String? studentNumber,
    String? phone,
    Future<void> Function()? beforeEnter,
  }) async {
    final session = await ref.read(authRepositoryProvider).register(
          name: name,
          email: email,
          password: password,
          studentNumber: studentNumber,
          phone: phone,
        );
    await ref.read(sessionStoreProvider).save(session);
    await beforeEnter?.call();
    state = AuthSignedIn(session);
  }

  Future<void> logout() async {
    final current = state;
    if (current is AuthSignedIn) {
      try {
        // Révocation du refresh token côté serveur (cahier 10).
        await ref.read(authRepositoryProvider).logout(current.session.refreshToken);
      } catch (_) {
        // Hors ligne : la session locale est tout de même effacée.
      }
    }
    await ref.read(sessionStoreProvider).clear();
    state = const AuthSignedOut();
  }

  Future<void> sessionExpired() async {
    if (state is! AuthSignedIn) return;
    await ref.read(sessionStoreProvider).clear();
    state = const AuthSignedOut(expired: true);
  }
}
