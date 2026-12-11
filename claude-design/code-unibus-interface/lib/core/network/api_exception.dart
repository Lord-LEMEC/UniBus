import 'package:dio/dio.dart';

/// Erreur lisible par l'utilisateur, produite à partir d'une erreur réseau.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.isNetwork = false});

  final String message;
  final int? statusCode;

  /// Vrai quand le serveur n'a pas pu être joint (pas d'Internet, délai).
  final bool isNetwork;

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const ApiException(
            'Le serveur met trop de temps à répondre. Réessayez.',
            isNetwork: true,
          );
        case DioExceptionType.connectionError:
          return const ApiException(
            'Pas de connexion au serveur. Vérifiez votre accès Internet.',
            isNetwork: true,
          );
        default:
          break;
      }
      final status = error.response?.statusCode;
      final serverMessage = _extractMessage(error.response?.data);
      return ApiException(
        serverMessage ?? _defaultMessage(status),
        statusCode: status,
      );
    }
    return const ApiException('Une erreur inattendue est survenue.');
  }

  /// Le backend NestJS renvoie { message: string | string[] }.
  static String? _extractMessage(dynamic data) {
    if (data is Map) {
      final m = data['message'];
      if (m is String && m.isNotEmpty) return m;
      if (m is List && m.isNotEmpty) return m.join('\n');
    }
    return null;
  }

  static String _defaultMessage(int? status) => switch (status) {
        400 => 'Les informations envoyées sont invalides.',
        401 => 'Identifiants incorrects ou session expirée.',
        403 => "Vous n'avez pas l'autorisation d'effectuer cette action.",
        404 => 'Élément introuvable.',
        409 => "Cette action est en conflit avec l'état actuel.",
        429 => 'Trop de tentatives. Patientez quelques instants.',
        _ => 'Le serveur a rencontré un problème. Réessayez plus tard.',
      };

  @override
  String toString() => message;
}
