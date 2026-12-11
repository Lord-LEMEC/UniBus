import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/user.dart';

/// Stockage chiffré de la session (Keystore Android / Keychain iOS).
/// Les jetons ne sont jamais écrits dans SharedPreferences.
class SessionStore {
  SessionStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kAccess = 'unibus.access_token';
  static const _kRefresh = 'unibus.refresh_token';
  static const _kUser = 'unibus.user';

  Future<void> save(AuthSession session) async {
    await _storage.write(key: _kAccess, value: session.accessToken);
    await _storage.write(key: _kRefresh, value: session.refreshToken);
    await _storage.write(key: _kUser, value: jsonEncode(session.user.toJson()));
  }

  Future<void> updateTokens(String access, String refresh) async {
    await _storage.write(key: _kAccess, value: access);
    await _storage.write(key: _kRefresh, value: refresh);
  }

  Future<AuthSession?> read() async {
    try {
      final access = await _storage.read(key: _kAccess);
      final refresh = await _storage.read(key: _kRefresh);
      final user = await _storage.read(key: _kUser);
      if (access == null || refresh == null || user == null) return null;
      return AuthSession(
        accessToken: access,
        refreshToken: refresh,
        user: AppUser.fromJson(jsonDecode(user) as Map<String, dynamic>),
      );
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<String?> accessToken() => _storage.read(key: _kAccess);
  Future<String?> refreshToken() => _storage.read(key: _kRefresh);

  Future<void> clear() async {
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
    await _storage.delete(key: _kUser);
  }
}
