import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../providers/core_providers.dart';
import '../../../widgets/common.dart';
import '../tracking_controller.dart';
import '../../passager/student_style.dart';
import 'driver_glass.dart';

/// État du GPS, du réseau et de l'envoi (cahier 4.2 : tableau de bord).
/// Lisible sans lire : couleur + icône ronde + mot (maquette lot 03).
class DriverStatusRow extends ConsumerWidget {
  const DriverStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracking = ref.watch(trackingControllerProvider);
    final online = ref.watch(onlineProvider).value ?? true;

    final accuracy = tracking.lastFix?.accuracy;
    final gps = switch (tracking.gps) {
      GpsHealth.good => (Icons.gps_fixed, 'GPS\n±${accuracy?.round() ?? '-'} m', Tone.success),
      GpsHealth.weak => (Icons.gps_not_fixed, 'GPS faible', Tone.warning),
      GpsHealth.searching => (Icons.gps_not_fixed, 'GPS en recherche', Tone.warning),
      GpsHealth.disabled => (Icons.gps_off, 'GPS désactivé', Tone.danger),
      GpsHealth.denied => (Icons.location_disabled, 'GPS refusé', Tone.danger),
      GpsHealth.idle => (Icons.gps_not_fixed, 'GPS en veille', Tone.neutral),
    };
    final net = online
        ? (Icons.wifi_rounded, 'En ligne', Tone.success)
        : (Icons.wifi_off_rounded, 'Hors\nligne', Tone.danger);
    final showQueue = tracking.tripId != null || tracking.pending > 0;
    final queue = tracking.pending == 0
        ? (Icons.cloud_done_rounded, 'Envoi à\njour', Tone.success)
        : (Icons.cloud_upload_rounded, '${tracking.pending} en\nattente', Tone.warning);

    return DriverGlass(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          Expanded(child: _Chip(item: gps)),
          const SizedBox(width: 6),
          Expanded(child: _Chip(item: net)),
          if (showQueue) ...[const SizedBox(width: 6), Expanded(child: _Chip(item: queue))],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.item});
  final (IconData, String, Tone) item;

  @override
  Widget build(BuildContext context) {
    final (icon, label, tone) = item;
    // Teintes claires sur le verre bleu nuit (comme l'espace étudiant).
    final badge = tone.night;
    return Semantics(
      label: label.replaceAll('\n', ' '),
      child: ExcludeSemantics(
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: badge.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: badge, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: StudentColors.ink),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tone == Tone.neutral ? Colors.white : badge,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
