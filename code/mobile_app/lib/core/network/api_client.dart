import 'dart:async';

import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/session_store.dart';

/// Client HTTP de l'API /api/v1.
///
/// - ajoute le jeton d'accès à chaque requête ;
/// - sur une réponse 401, renouvelle la session une seule fois avec le
///   refresh token (rotation), puis rejoue la requête ;
/// - si le renouvellement échoue, prévient l'application (déconnexion).
class ApiClient {
  ApiClient({required SessionStore store, required this.onSessionExpired})
      // ignore: prefer_initializing_formals
      : _store = store {
    dio = Dio(_options());
    dio.interceptors.add(
      QueuedInterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  final SessionStore _store;
  final void Function() onSessionExpired;
  late final Dio dio;

  /// Client séparé, sans intercepteur, pour l'appel de renouvellement.
  final Dio _refreshDio = Dio(_options());

  static BaseOptions _options() => BaseOptions(
        baseUrl: Env.apiUrl,
        // Le serveur (offre gratuite Render) s'endort : le premier appel
        // peut attendre ~50 s le temps du réveil.
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 30),
        contentType: Headers.jsonContentType,
      );

  /// Options à passer aux appels publics (connexion, inscription...).
  static Options get public => Options(extra: {'auth': false});

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['auth'] != false) {
      final token = await _store.accessToken();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final req = error.requestOptions;
    final unauthorized = error.response?.statusCode == 401;
    if (!unauthorized ||
        req.extra['auth'] == false ||
        req.extra['retried'] == true) {
      return handler.next(error);
    }
    final refreshed = await _refresh();
    if (!refreshed) {
      onSessionExpired();
      return handler.next(error);
    }
    try {
      final token = await _store.accessToken();
      req.headers['Authorization'] = 'Bearer $token';
      req.extra['retried'] = true;
      final response = await _refreshDio.fetch<dynamic>(req);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<bool> _refresh() async {
    final refreshToken = await _store.refreshToken();
    if (refreshToken == null) return false;
    try {
      final res = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = res.data;
      if (data == null) return false;
      final access = data['accessToken'];
      if (access is! String) return false;
      // Rotation : garder l'ancien refresh token si le serveur n'en renvoie pas.
      await _store.updateTokens(access, data['refreshToken'] as String? ?? refreshToken);
      return true;
    } catch (_) {
      return false;
    }
  }
}
