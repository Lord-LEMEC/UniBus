import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/live_bus_map.dart';
import '../../models/bus.dart';
import '../../models/enums.dart';
import '../../models/incident.dart';
import '../../providers/providers.dart';

class SupervisionScreen extends ConsumerWidget {
  const SupervisionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = MediaQuery.of(context).size.width >= 1000;

    final map = LiveBusMap(
      tag: 'supervision',
      onBusTap: (bus) => _showBusInfo(context, ref, bus),
    );
    final panel = _IncidentsPanel(onTap: (i, s) =>
        ref.read(incidentsProvider.notifier).setStatus(i.id, s));

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: map),
          const SizedBox(width: 20),
          SizedBox(width: 380, child: panel),
        ],
      );
    }
    return Column(
      children: [
        SizedBox(height: 360, child: map),
        const SizedBox(height: 16),
        Expanded(child: panel),
      ],
    );
  }

  void _showBusInfo(BuildContext context, WidgetRef ref, Bus bus) {
    final now = ref.read(clockProvider).value ?? DateTime.now();
    final lines = ref.read(linesProvider);
    String lineName(String? id) {
      for (final l in lines) {
        if (l.id == id) return l.name;
      }
      return '—';
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Bus ${bus.number}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _info('Immatriculation', bus.registrationNumber),
            _info('Ligne', lineName(bus.lineId)),
            _info('Vitesse',
                bus.speedKmh == null ? '—' : '${bus.speedKmh!.round()} km/h'),
            Row(
              children: [
                const SizedBox(width: 120, child: Text('État')),
                FreshnessChip(freshness: bus.freshnessAt(now)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(
                width: 120,
                child: Text(label,
                    style: const TextStyle(color: AppColors.muted))),
            Expanded(
                child: Text(value,
                    style: const TextStyle(
                        color: AppColors.ink, fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

/// Étiquette de fraîcheur (reprise du vocabulaire de l'app étudiant).
class FreshnessChip extends StatelessWidget {
  const FreshnessChip({super.key, required this.freshness});
  final PositionFreshness freshness;

  @override
  Widget build(BuildContext context) {
    final (String label, Color bg, Color fg) = switch (freshness) {
      PositionFreshness.live => ('En direct', AppColors.liveBg, AppColors.liveFg),
      PositionFreshness.stale =>
        ('Non actualisée', AppColors.warnBg, AppColors.warnFg),
      PositionFreshness.unavailable =>
        ('Hors ligne', AppColors.neutralBg, AppColors.neutralFg),
    };
    return StatusChip(label: label, background: bg, foreground: fg, showDot: true);
  }
}

class _IncidentsPanel extends ConsumerWidget {
  const _IncidentsPanel({required this.onTap});
  final void Function(Incident, IncidentStatus) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incidents = ref.watch(incidentsProvider);
    final buses = ref.watch(busesProvider);
    final drivers = ref.watch(driversProvider);

    String busLabel(String id) {
      for (final b in buses) {
        if (b.id == id) return 'Bus ${b.number}';
      }
      return '—';
    }

    String driverName(String id) {
      for (final d in drivers) {
        if (d.id == id) return d.name;
      }
      return '—';
    }

    // Les incidents ouverts d'abord.
    final sorted = [...incidents]..sort((a, b) {
        int rank(IncidentStatus s) => switch (s) {
              IncidentStatus.nouveau => 0,
              IncidentStatus.enCours => 1,
              IncidentStatus.resolu => 2,
            };
        final r = rank(a.status).compareTo(rank(b.status));
        return r != 0 ? r : b.createdAt.compareTo(a.createdAt);
      });

    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.report_gmailerrorred_outlined,
                  color: AppColors.warnFg, size: 22),
              const SizedBox(width: 8),
              const Text('Incidents',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink)),
              const Spacer(),
              StatusChip(
                label:
                    '${incidents.where((i) => i.status != IncidentStatus.resolu).length} ouverts',
                background: AppColors.warnBg,
                foreground: AppColors.warnFg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: sorted.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final inc = sorted[i];
                return _IncidentCard(
                  incident: inc,
                  busLabel: busLabel(inc.busId),
                  driverName: driverName(inc.driverId),
                  onSetStatus: (s) => onTap(inc, s),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({
    required this.incident,
    required this.busLabel,
    required this.driverName,
    required this.onSetStatus,
  });

  final Incident incident;
  final String busLabel;
  final String driverName;
  final void Function(IncidentStatus) onSetStatus;

  (Color, Color) _statusColors(IncidentStatus s) => switch (s) {
        IncidentStatus.nouveau => (AppColors.errorBg, AppColors.errorFg),
        IncidentStatus.enCours => (AppColors.warnBg, AppColors.warnFg),
        IncidentStatus.resolu => (AppColors.liveBg, AppColors.liveFg),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _statusColors(incident.status);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.snow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(incident.type,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink)),
              ),
              StatusChip(
                  label: incident.status.label, background: bg, foreground: fg),
            ],
          ),
          const SizedBox(height: 6),
          Text(incident.description,
              style: const TextStyle(fontSize: 13, color: AppColors.ink)),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.directions_bus_outlined,
                  size: 15, color: AppColors.muted),
              const SizedBox(width: 4),
              Text(busLabel,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              const SizedBox(width: 12),
              const Icon(Icons.person_outline,
                  size: 15, color: AppColors.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(driverName,
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.muted),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          if (incident.status != IncidentStatus.resolu) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (incident.status == IncidentStatus.nouveau)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => onSetStatus(IncidentStatus.enCours),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38)),
                      child: const Text('Prendre en charge',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                if (incident.status == IncidentStatus.enCours)
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onSetStatus(IncidentStatus.resolu),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        backgroundColor: AppColors.liveBg,
                        foregroundColor: AppColors.liveFg,
                      ),
                      child: const Text('Marquer résolu',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
