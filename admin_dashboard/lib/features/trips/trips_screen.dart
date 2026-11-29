import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/enums.dart';
import '../../models/trip.dart';
import '../../providers/providers.dart';
import 'trip_form_dialog.dart';

const double _kTableBreakpoint = 760;

(Color, Color) _statusColors(TripStatus s) => switch (s) {
      TripStatus.scheduled => (AppColors.skyTint, AppColors.skyDeep),
      TripStatus.active => (AppColors.liveBg, AppColors.liveFg),
      TripStatus.completed => (AppColors.neutralBg, AppColors.neutralFg),
      TripStatus.cancelled => (AppColors.errorBg, AppColors.errorFg),
    };

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  TripStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripsProvider);
    final lines = ref.watch(linesProvider);
    final buses = ref.watch(busesProvider);
    final drivers = ref.watch(driversProvider);

    String lineName(String id) {
      for (final l in lines) {
        if (l.id == id) return l.name;
      }
      return '—';
    }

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

    final filtered = _filter == null
        ? trips
        : trips.where((t) => t.status == _filter).toList();

    void setStatus(Trip t, TripStatus s) =>
        ref.read(tripsProvider.notifier).setStatus(t.id, s);

    return ListView(
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeader(
                title: 'Gestion des trajets',
                subtitle: 'Affectation ligne + bus + chauffeur',
              ),
            ),
            FilledButton.icon(
              onPressed: () => TripFormDialog.show(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Programmer'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _FilterChip(
              label: 'Tous',
              selected: _filter == null,
              onTap: () => setState(() => _filter = null),
            ),
            for (final s in TripStatus.values)
              _FilterChip(
                label: s.label,
                selected: _filter == s,
                onTap: () => setState(() => _filter = s),
              ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            if (filtered.isEmpty) {
              return const SoftCard(
                child: Text('Aucun trajet.',
                    style: TextStyle(color: AppColors.muted)),
              );
            }
            final wide = constraints.maxWidth >= _kTableBreakpoint;
            if (wide) {
              return SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    const _TableHeader(),
                    const Divider(height: 1),
                    for (int i = 0; i < filtered.length; i++) ...[
                      _TripRow(
                        trip: filtered[i],
                        lineName: lineName(filtered[i].lineId),
                        busLabel: busLabel(filtered[i].busId),
                        driverName: driverName(filtered[i].driverId),
                        onEdit: () =>
                            TripFormDialog.show(context, existing: filtered[i]),
                        onSetStatus: (s) => setStatus(filtered[i], s),
                      ),
                      if (i < filtered.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              );
            }
            return Column(
              children: [
                for (final t in filtered) ...[
                  _TripMobileCard(
                    trip: t,
                    lineName: lineName(t.lineId),
                    busLabel: busLabel(t.busId),
                    driverName: driverName(t.driverId),
                    onEdit: () => TripFormDialog.show(context, existing: t),
                    onSetStatus: (s) => setStatus(t, s),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.sky : AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? AppColors.sky : AppColors.borderStrong),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.ink : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusActionsMenu extends StatelessWidget {
  const _StatusActionsMenu({required this.onEdit, required this.onSetStatus});
  final VoidCallback onEdit;
  final void Function(TripStatus) onSetStatus;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Actions',
      icon: const Icon(Icons.more_vert, color: AppColors.muted),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            onEdit();
          case 'active':
            onSetStatus(TripStatus.active);
          case 'completed':
            onSetStatus(TripStatus.completed);
          case 'cancelled':
            onSetStatus(TripStatus.cancelled);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'edit', child: Text('Modifier')),
        PopupMenuItem(value: 'active', child: Text('Marquer en cours')),
        PopupMenuItem(value: 'completed', child: Text('Terminer')),
        PopupMenuItem(value: 'cancelled', child: Text('Annuler')),
      ],
    );
  }
}

// --- Tableau (PC) ---

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.muted,
      letterSpacing: 0.3,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: const [
          Expanded(flex: 3, child: Text('LIGNE', style: style)),
          Expanded(flex: 2, child: Text('BUS', style: style)),
          Expanded(flex: 3, child: Text('CHAUFFEUR', style: style)),
          Expanded(flex: 4, child: Text('DÉPART', style: style)),
          Expanded(flex: 2, child: Text('STATUT', style: style)),
          SizedBox(width: 56, child: Text('', style: style)),
        ],
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.lineName,
    required this.busLabel,
    required this.driverName,
    required this.onEdit,
    required this.onSetStatus,
  });

  final Trip trip;
  final String lineName;
  final String busLabel;
  final String driverName;
  final VoidCallback onEdit;
  final void Function(TripStatus) onSetStatus;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _statusColors(trip.status);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(lineName,
                style: const TextStyle(
                    color: AppColors.ink, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            flex: 2,
            child: Text(busLabel, style: const TextStyle(color: AppColors.ink)),
          ),
          Expanded(
            flex: 3,
            child: Text(driverName,
                style: const TextStyle(color: AppColors.muted),
                overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 4,
            child: Text(
              DateFormat('d MMM yyyy, HH:mm', 'fr_FR').format(trip.startTime),
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(
                  label: trip.status.label, background: bg, foreground: fg),
            ),
          ),
          SizedBox(
            width: 56,
            child: _StatusActionsMenu(onEdit: onEdit, onSetStatus: onSetStatus),
          ),
        ],
      ),
    );
  }
}

// --- Carte (mobile) ---

class _TripMobileCard extends StatelessWidget {
  const _TripMobileCard({
    required this.trip,
    required this.lineName,
    required this.busLabel,
    required this.driverName,
    required this.onEdit,
    required this.onSetStatus,
  });

  final Trip trip;
  final String lineName;
  final String busLabel;
  final String driverName;
  final VoidCallback onEdit;
  final void Function(TripStatus) onSetStatus;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _statusColors(trip.status);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$lineName · $busLabel',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink)),
              ),
              StatusChip(
                  label: trip.status.label, background: bg, foreground: fg),
            ],
          ),
          const SizedBox(height: 10),
          _InfoLine(label: 'Chauffeur', value: driverName),
          const SizedBox(height: 6),
          _InfoLine(
            label: 'Départ',
            value:
                DateFormat('d MMM yyyy, HH:mm', 'fr_FR').format(trip.startTime),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _StatusActionsMenu(onEdit: onEdit, onSetStatus: onSetStatus),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(label,
              style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}
