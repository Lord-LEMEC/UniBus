import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/session_store.dart';

/// Issue d'un renouvellement de session.
enum RefreshOutcome {
  /// Nouveaux jetons enregistrés.
  refreshed,

  /// Le serveur a refusé le refresh token : la session est réellement finie.
  rejected,

  /// Serveur injoignable ou en erreur : la session reste valable, on
  /// réessaiera plus tard (ne jamais déconnecter pour une panne passagère).
  unreachable,
}

/// Client HTTP de l'API /api/v1.
///
/// - ajoute le jeton d'accès à chaque requête ;
/// - sur une réponse 401, renouvelle la session une seule fois avec le
///   refresh token (rotation), puis rejoue la requête ;
/// - seul un refus explicite du serveur met fin à la session : une panne
///   réseau ou une erreur 5xx pendant le renouvellement ne déconnecte pas.
class ApiClient {
  /// [adapter] : remplace l'accès réseau (tests uniquement).
  ApiClient({
    required SessionStore store,
    required this.onSessionExpired,
    HttpClientAdapter? adapter,
  })
      // ignore: prefer_initializing_formals
      : _store = store {
    dio = Dio(_options());
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
      _refreshDio.httpClientAdapter = adapter;
    }
    dio.interceptors.add(
      QueuedInterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  final SessionStore _store;
  final void Function() onSessionExpired;
  late final Dio dio;

  /// Client séparé, sans intercepteur, pour l'appel de renouvellement.
  final Dio _refreshDio = Dio(_options());

  /// Renouvellement en cours, partagé : plusieurs demandes simultanées
  /// (API REST, socket temps réel) ne consomment qu'un seul refresh token.
  Future<RefreshOutcome>? _refreshing;

  /// Marge avant expiration à partir de laquelle le jeton est renouvelé
  /// d'avance (connexion temps réel).
  static const _expiryMargin = Duration(seconds: 60);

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

  /// Jeton d'accès utilisable tout de suite : renouvelé d'avance s'il expire
  /// dans moins d'une minute, ou si [force] (jeton refusé par la socket).
  /// Null si la session est finie (l'application est alors prévenue).
  Future<String?> freshAccessToken({bool force = false}) async {
    final token = await _store.accessToken();
    if (token == null) return null;
    if (!force && !_expiresSoon(token)) return token;
    final outcome = await refreshSession();
    if (outcome == RefreshOutcome.rejected) {
      onSessionExpired();
      return null;
    }
    // Serveur injoignable : on garde le jeton actuel, nouvel essai plus tard.
    return _store.accessToken();
  }

  /// Renouvelle la session (un seul appel à la fois, résultat partagé).
  Future<RefreshOutcome> refreshSession() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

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

    // Requête partie avec un jeton déjà remplacé (plusieurs 401 simultanés) :
    // inutile de renouveler une seconde fois, on rejoue directement.
    final current = await _store.accessToken();
    final alreadyRenewed =
        current != null && req.headers['Authorization'] != 'Bearer $current';
    if (!alreadyRenewed) {
      switch (await refreshSession()) {
        case RefreshOutcome.refreshed:
          break;
        case RefreshOutcome.rejected:
          onSessionExpired();
          return handler.next(error);
        case RefreshOutcome.unreachable:
          // Session conservée : l'appel échoue comme une panne serveur.
          return handler.next(DioException(
            requestOptions: req,
            error: 'Renouvellement de session impossible pour le moment',
          ));
      }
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

  Future<RefreshOutcome> _refresh() async {
    final refreshToken = await _store.refreshToken();
    if (refreshToken == null) return RefreshOutcome.rejected;
    try {
      final res = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final access = res.data?['accessToken'];
      if (access is! String) return RefreshOutcome.unreachable;
      // Rotation : garder l'ancien refresh token si le serveur n'en renvoie pas.
      await _store.updateTokens(access, res.data!['refreshToken'] as String? ?? refreshToken);
      return RefreshOutcome.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // 400 / 401 / 403 : jeton invalide, expiré ou révoqué.
      if (status == 400 || status == 401 || status == 403) {
        return RefreshOutcome.rejected;
      }
      return RefreshOutcome.unreachable;
    } catch (_) {
      return RefreshOutcome.unreachable;
    }
  }

  /// Lit l'expiration (`exp`) du JWT. Un jeton illisible (mode démo) est
  /// considéré comme valable : le serveur tranchera.
  static bool _expiresSoon(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = (payload as Map)['exp'];
      if (exp is! num) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
      return DateTime.now().add(_expiryMargin).isAfter(expiry);
    } catch (_) {
      return false;
    }
  }
}
