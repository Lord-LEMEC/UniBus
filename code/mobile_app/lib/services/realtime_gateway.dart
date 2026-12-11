import 'dart:async';
import 'dart:math';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../core/config/env.dart';
import '../models/bus_location.dart';

/// Événement `trip:status` diffusé par le serveur.
class TripStatusEvent {
  const TripStatusEvent({
    required this.tripId,
    required this.busId,
    required this.routeId,
    required this.status,
  });
  final String tripId;
  final String busId;
  final String routeId;
  final String status;

  factory TripStatusEvent.fromJson(Map<String, dynamic> j) => TripStatusEvent(
        tripId: j['tripId'].toString(),
        busId: j['busId'].toString(),
        routeId: j['routeId'].toString(),
        status: j['status'].toString(),
      );
}

/// Fournit le jeton d'accès de la connexion temps réel. [forceRefresh] :
/// le serveur a refusé ou expiré le jeton précédent, il faut en obtenir un
/// neuf. Null si la session est finie.
typedef AccessTokenProvider = Future<String?> Function({bool forceRefresh});

/// Passerelle temps réel (cahier 6.3). L'application étudiante ne fait
/// QUE s'abonner : elle ne publie jamais de position.
abstract interface class RealtimeGateway {
  Stream<BusLocation> get locations;
  Stream<TripStatusEvent> get tripStatuses;
  Stream<bool> get connection;
  bool get isConnected;
  void connect();
  /// Abonnement bus par bus : le backend attend `bus:subscribe` { busId }.
  void subscribeBuses(List<String> busIds);
  void unsubscribeBuses(List<String> busIds);
  void dispose();
}

class SocketRealtimeGateway implements RealtimeGateway {
  SocketRealtimeGateway({required AccessTokenProvider token})
      // ignore: prefer_initializing_formals
      : _token = token;

  final AccessTokenProvider _token;
  io.Socket? _socket;
  final _subscribed = <String>{};

  /// Le prochain jeton doit être renouvelé (refus ou expiration côté serveur).
  bool _forceRefresh = false;
  Timer? _reconnectTimer;
  int _attempts = 0;
  bool _disposed = false;

  final _locations = StreamController<BusLocation>.broadcast();
  final _statuses = StreamController<TripStatusEvent>.broadcast();
  final _connection = StreamController<bool>.broadcast();

  @override
  Stream<BusLocation> get locations => _locations.stream;
  @override
  Stream<TripStatusEvent> get tripStatuses => _statuses.stream;
  @override
  Stream<bool> get connection => _connection.stream;
  @override
  bool get isConnected => _socket?.connected ?? false;

  @override
  void connect() {
    if (_socket != null || _disposed) return; // une seule connexion (cahier 12)
    final socket = io.io(
      Env.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          // Le jeton est relu à CHAQUE poignée de main : une reconnexion
          // repart toujours avec un jeton valable (il expire après 15 min).
          .setAuthFn(_authenticate)
          .enableReconnection()
          .disableAutoConnect()
          // Pas de réutilisation du cache de la bibliothèque : un autre
          // compte sur le même téléphone aurait l'ancienne socket.
          .enableForceNew()
          .build(),
    );

    socket.onConnect((_) {
      _attempts = 0;
      _connection.add(true);
      // Après une reconnexion, les abonnements doivent être rejoués.
      for (final id in _subscribed) {
        socket.emit('bus:subscribe', {'busId': id});
      }
    });

    // Le serveur prévient puis coupe la connexion à l'expiration du jeton.
    socket.on('auth:expired', (_) => _forceRefresh = true);

    socket.onDisconnect((reason) {
      _connection.add(false);
      // Coupure décidée par le serveur : la bibliothèque ne se reconnecte
      // pas d'elle-même, on relance avec un jeton neuf.
      if (reason == 'io server disconnect') {
        _forceRefresh = true;
        _scheduleReconnect();
      }
    });

    socket.onConnectError((_) {
      _connection.add(false);
      // Socket inactive = connexion refusée par le serveur (jeton invalide
      // ou expiré). Sinon, c'est le réseau : la bibliothèque réessaie seule.
      if (!socket.active) {
        _forceRefresh = true;
        _scheduleReconnect();
      }
    });

    socket.on('bus:location', (data) {
      if (data is Map) {
        try {
          _locations.add(BusLocation.fromJson(Map<String, dynamic>.from(data)));
        } catch (_) {/* message mal formé : ignoré */}
      }
    });
    socket.on('trip:status', (data) {
      if (data is Map) {
        _statuses.add(TripStatusEvent.fromJson(Map<String, dynamic>.from(data)));
      }
    });

    _socket = socket..connect();
  }

  void _authenticate(void Function(Map auth) send) {
    final force = _forceRefresh;
    _forceRefresh = false;
    _token(forceRefresh: force).then(
      (token) {
        if (!_disposed) send({'token': token});
      },
      onError: (Object _) {
        if (!_disposed) send({'token': null});
      },
    );
  }

  /// Reconnexion manuelle, espacée progressivement (1 s, 2 s, 4 s... 60 s).
  void _scheduleReconnect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    final delay = Duration(seconds: min(60, 1 << min(_attempts, 6)));
    _attempts++;
    _reconnectTimer = Timer(delay, () {
      final socket = _socket;
      if (_disposed || socket == null || socket.connected) return;
      socket.connect();
    });
  }

  @override
  void subscribeBuses(List<String> busIds) {
    final fresh = busIds.where(_subscribed.add).toList();
    if (!isConnected) return; // rejoués à la connexion
    for (final id in fresh) {
      _socket!.emit('bus:subscribe', {'busId': id});
    }
  }

  @override
  void unsubscribeBuses(List<String> busIds) {
    final removed = busIds.where(_subscribed.remove).toList();
    if (!isConnected) return;
    for (final id in removed) {
      _socket!.emit('bus:unsubscribe', {'busId': id});
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _socket?.dispose();
    _socket = null;
    _locations.close();
    _statuses.close();
    _connection.close();
  }
}
