import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

final _hm = DateFormat('HH:mm');
final _hms = DateFormat('HH:mm:ss');

String formatTime(DateTime t) => _hm.format(t.toLocal());
String formatTimeSeconds(DateTime t) => _hms.format(t.toLocal());

String formatLongDate(DateTime t) {
  final s = DateFormat('EEEE d MMMM', 'fr_FR').format(t);
  return s[0].toUpperCase() + s.substring(1);
}

/// « à l'instant », « il y a 12 s », « il y a 3 min », « à 14:05 ».
String formatAgo(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inSeconds < 3) return "à l'instant";
  if (d.inSeconds < 60) return 'il y a ${d.inSeconds} s';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  return 'à ${formatTime(t)}';
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  if (h > 0) return '$h h ${m.toString().padLeft(2, '0')}';
  if (m > 0) return '$m min ${s.toString().padLeft(2, '0')}';
  return '$s s';
}

String formatDistance(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

/// Horloge partagée (1 battement par seconde) pour les libellés relatifs.
final clockProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
);
