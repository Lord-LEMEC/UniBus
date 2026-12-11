import 'dart:async';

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

/// Message destiné à l'utilisateur (annonce ou incident).
class ServiceMessage {
  const ServiceMessage({required this.title, required this.message, this.isIncident = false});
  final String title;
  final String message;
  final bool isIncident;
}

/// Passerelle temps réel (cahier 6.3). L'application étudiante ne fait
/// QUE s'abonner : elle ne publie jamais de position.
abstract interface class RealtimeGateway {
  Stream<BusLocation> get locations;
  Stream<TripStatusEvent> get tripStatuses;
  Stream<ServiceMessage> get messages;
  Stream<bool> get connection;
  bool get isConnected;
  void connect(String? accessToken);
  void subscribeRoutes(List<String> routeIds);
  void unsubscribeRoutes(List<String> routeIds);
  void dispose();
}

class SocketRealtimeGateway implements RealtimeGateway {
  io.Socket? _socket;
  final _subscribed = <String>{};

  final _locations = StreamController<BusLocation>.broadcast();
  final _statuses = StreamController<TripStatusEvent>.broadcast();
  final _messages = StreamController<ServiceMessage>.broadcast();
  final _connection = StreamController<bool>.broadcast();

  @override
  Stream<BusLocation> get locations => _locations.stream;
  @override
  Stream<TripStatusEvent> get tripStatuses => _statuses.stream;
  @override
  Stream<ServiceMessage> get messages => _messages.stream;
  @override
  Stream<bool> get connection => _connection.stream;
  @override
  bool get isConnected => _socket?.connected ?? false;

  @override
  void connect(String? accessToken) {
    if (_socket != null) return; // une seule connexion (cahier 12)
    final socket = io.io(
      Env.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': accessToken})
          .enableReconnection()
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      _connection.add(true);
      // Après une reconnexion, les abonnements doivent être rejoués.
      if (_subscribed.isNotEmpty) {
        socket.emit('bus:subscribe', {'routeIds': _subscribed.toList()});
      }
    });
    socket.onDisconnect((_) => _connection.add(false));
    socket.onConnectError((_) => _connection.add(false));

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
    socket.on('service:announcement', (data) {
      if (data is Map) {
        _messages.add(ServiceMessage(
          title: (data['title'] ?? 'Annonce') as String,
          message: (data['message'] ?? '') as String,
        ));
      }
    });
    socket.on('incident:created', (data) {
      if (data is Map) {
        _messages.add(ServiceMessage(
          title: 'Incident signalé',
          message: (data['publicMessage'] ?? data['type'] ?? '').toString(),
          isIncident: true,
        ));
      }
    });

    _socket = socket..connect();
  }

  @override
  void subscribeRoutes(List<String> routeIds) {
    final fresh = routeIds.where(_subscribed.add).toList();
    if (fresh.isNotEmpty && isConnected) {
      _socket!.emit('bus:subscribe', {'routeIds': fresh});
    }
  }

  @override
  void unsubscribeRoutes(List<String> routeIds) {
    final removed = routeIds.where(_subscribed.remove).toList();
    if (removed.isNotEmpty && isConnected) {
      _socket!.emit('bus:unsubscribe', {'routeIds': removed});
    }
  }

  @override
  void dispose() {
    _socket?.dispose();
    _socket = null;
    _locations.close();
    _statuses.close();
    _messages.close();
    _connection.close();
  }
}
