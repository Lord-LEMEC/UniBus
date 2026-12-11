import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/core_providers.dart';
import '../../../widgets/common.dart';
import '../tracking_controller.dart';

/// État du GPS, du réseau et de l'envoi (cahier 4.2 : tableau de bord).
class DriverStatusRow extends ConsumerWidget {
  const DriverStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracking = ref.watch(trackingControllerProvider);
    final online = ref.watch(onlineProvider).value ?? true;

    final accuracy = tracking.lastFix?.accuracy;
    final gps = switch (tracking.gps) {
      GpsHealth.good => (Icons.gps_fixed, 'GPS ±${accuracy?.round() ?? '-'} m', Tone.success),
      GpsHealth.weak => (Icons.gps_not_fixed, 'GPS faible', Tone.warning),
      GpsHealth.searching => (Icons.gps_not_fixed, 'GPS en recherche', Tone.warning),
      GpsHealth.disabled => (Icons.gps_off, 'GPS désactivé', Tone.danger),
      GpsHealth.denied => (Icons.location_disabled, 'GPS refusé', Tone.danger),
      GpsHealth.idle => (Icons.gps_not_fixed, 'GPS en veille', Tone.neutral),
    };
    final net = online
        ? (Icons.wifi_rounded, 'En ligne', Tone.success)
        : (Icons.wifi_off_rounded, 'Hors ligne', Tone.danger);
    final queue = tracking.pending == 0
        ? (Icons.cloud_done_outlined, 'Envoi à jour', Tone.success)
        : (Icons.cloud_upload_outlined, '${tracking.pending} en attente', Tone.warning);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        StatusPill(icon: gps.$1, label: gps.$2, tone: gps.$3),
        StatusPill(icon: net.$1, label: net.$2, tone: net.$3),
        if (tracking.tripId != null || tracking.pending > 0)
          StatusPill(icon: queue.$1, label: queue.$2, tone: queue.$3),
      ],
    );
  }
}
