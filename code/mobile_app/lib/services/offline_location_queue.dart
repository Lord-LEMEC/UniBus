import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';
import '../models/gps_point.dart';

/// File locale des positions non encore acceptées par le serveur
/// (cahier 4.2 : coupure réseau, limite de stockage, déduplication).
///
/// - persistée sur le téléphone : survit à une fermeture de l'application ;
/// - limitée à [Env.offlineQueueLimit] points : les plus anciens sont
///   abandonnés en premier (la position récente compte plus que l'ancienne) ;
/// - dédupliquée par trajet + horodatage.
class OfflineLocationQueue {
  OfflineLocationQueue(this._prefs, {this.limit = Env.offlineQueueLimit}) {
    _load();
  }

  static const _key = 'unibus.pending_locations';

  final SharedPreferences _prefs;
  final int limit;
  final List<GpsPoint> _items = [];
  final Set<String> _keys = {};

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      for (final j in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
        final p = GpsPoint.fromJson(j);
        if (_keys.add(p.dedupKey)) _items.add(p);
      }
    } catch (_) {
      _prefs.remove(_key);
    }
  }

  Future<void> _persist() =>
      _prefs.setString(_key, jsonEncode(_items.map((p) => p.toJson()).toList()));

  /// Ajoute un point. Retourne false s'il s'agit d'un doublon.
  Future<bool> add(GpsPoint point) async {
    if (!_keys.add(point.dedupKey)) return false;
    _items.add(point);
    while (_items.length > limit) {
      _keys.remove(_items.removeAt(0).dedupKey);
    }
    await _persist();
    return true;
  }

  /// Point le plus ancien / le plus récent (la file est chronologique : les
  /// mesures GPS y entrent dans l'ordre). À n'appeler que si la file n'est
  /// pas vide.
  GpsPoint get oldest => _items.first;
  GpsPoint get newest => _items.last;

  /// Les [count] plus anciens points, dans l'ordre chronologique.
  List<GpsPoint> peek(int count) =>
      List.unmodifiable(_items.take(count));

  /// Retire les points effectivement acceptés par le serveur.
  Future<void> remove(Iterable<GpsPoint> points) async {
    final keys = points.map((p) => p.dedupKey).toSet();
    _items.removeWhere((p) => keys.contains(p.dedupKey));
    _keys.removeAll(keys);
    await _persist();
  }

  /// Supprime les points d'un trajet (ex. trajet annulé côté serveur).
  Future<void> dropTrip(String tripId) async {
    _items.removeWhere((p) {
      final match = p.tripId == tripId;
      if (match) _keys.remove(p.dedupKey);
      return match;
    });
    await _persist();
  }
}
