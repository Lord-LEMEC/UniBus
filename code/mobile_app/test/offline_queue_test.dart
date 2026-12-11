import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unibus_mobile/models/gps_point.dart';
import 'package:unibus_mobile/services/offline_location_queue.dart';

GpsPoint _p(int ms, {String trip = 't1'}) => GpsPoint(
      tripId: trip,
      latitude: 5.3,
      longitude: -4.0,
      recordedAt: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('ignore les doublons (même trajet, même horodatage)', () async {
    final q = OfflineLocationQueue(await SharedPreferences.getInstance());
    expect(await q.add(_p(1000)), isTrue);
    expect(await q.add(_p(1000)), isFalse);
    expect(await q.add(_p(1000, trip: 't2')), isTrue);
    expect(q.length, 2);
  });

  test('respecte la limite en abandonnant les plus anciens points', () async {
    final q = OfflineLocationQueue(await SharedPreferences.getInstance(), limit: 3);
    for (var i = 1; i <= 5; i++) {
      await q.add(_p(i * 1000));
    }
    expect(q.length, 3);
    expect(q.peek(10).first.recordedAt.millisecondsSinceEpoch, 3000);
  });

  test('persiste entre deux ouvertures et conserve l\'horodatage', () async {
    final prefs = await SharedPreferences.getInstance();
    final q1 = OfflineLocationQueue(prefs);
    await q1.add(_p(1000));
    await q1.add(_p(2000));

    final q2 = OfflineLocationQueue(prefs);
    expect(q2.length, 2);
    expect(q2.peek(1).single.recordedAt, DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true));
  });

  test('retire uniquement les points acceptés par le serveur', () async {
    final q = OfflineLocationQueue(await SharedPreferences.getInstance());
    await q.add(_p(1000));
    await q.add(_p(2000));
    await q.add(_p(3000));
    await q.remove(q.peek(2));
    expect(q.length, 1);
    expect(q.peek(1).single.recordedAt.millisecondsSinceEpoch, 3000);
    // Un point retiré peut être de nouveau accepté (pas bloqué par la déduplication).
    expect(await q.add(_p(1000)), isTrue);
  });

  test('le JSON envoyé suit le contrat du cahier (6.2)', () {
    final json = GpsPoint(
      tripId: 'trip_001',
      latitude: 5.3097,
      longitude: -4.0127,
      speed: 35.54,
      heading: 180.4,
      accuracy: 8.2,
      recordedAt: DateTime.utc(2026, 11, 25, 12, 30),
    ).toJson();
    expect(json, {
      'tripId': 'trip_001',
      'latitude': 5.3097,
      'longitude': -4.0127,
      'speed': 35.5,
      'heading': 180,
      'accuracy': 8,
      'recordedAt': '2026-11-25T12:30:00.000Z',
    });
    expect(json.containsKey('busId'), isFalse, reason: 'le serveur déduit le bus du trajet');
  });
}
