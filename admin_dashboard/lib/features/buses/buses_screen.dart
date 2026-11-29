import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/bus.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import 'bus_form_dialog.dart';

/// Largeur en dessous de laquelle on passe en affichage « cartes » (mobile).
const double _kTableBreakpoint = 720;

class BusesScreen extends ConsumerStatefulWidget {
  const BusesScreen({super.key});

  @override
  ConsumerState<BusesScreen> createState() => _BusesScreenState();
}

class _BusesScreenState extends ConsumerState<BusesScreen> {
  String _query = '';
  ActivityStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final buses = ref.watch(busesProvider);
    final lines = ref.watch(linesProvider);
    String lineName(String? id) {
      if (id == null) return '—';
      for (final l in lines) {
        if (l.id == id) return l.name;
      }
      return '—';
    }

    final filtered = buses.where((b) {
      final q = _query.trim().toLowerCase();
      final matchQuery = q.isEmpty ||
          b.number.toLowerCase().contains(q) ||
          b.registrationNumber.toLowerCase().contains(q);
      final matchStatus = _statusFilter == null || b.status == _statusFilter;
      return matchQuery && matchStatus;
    }).toList();

    return ListView(
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeader(
                title: 'Gestion des bus',
                subtitle: 'Parc de véhicules du réseau',
              ),
            ),
            FilledButton.icon(
              onPressed: () => BusFormDialog.show(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Rechercher (numéro, immatriculation)',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            _FilterChip(
              label: 'Tous',
              selected: _statusFilter == null,
              onTap: () => setState(() => _statusFilter = null),
            ),
            for (final s in ActivityStatus.values)
              _FilterChip(
                label: s.label,
                selected: _statusFilter == s,
                onTap: () => setState(() => _statusFilter = s),
              ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            if (filtered.isEmpty) {
              return const SoftCard(
                child: Text('Aucun bus ne correspond.',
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
                      _BusRow(
                        bus: filtered[i],
                        lineName: lineName(filtered[i].lineId),
                        onEdit: () =>
                            BusFormDialog.show(context, existing: filtered[i]),
                        onToggle: () => _toggleStatus(filtered[i]),
                      ),
                      if (i < filtered.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              );
            }
            // Mobile : cartes empilées.
            return Column(
              children: [
                for (final bus in filtered) ...[
                  _BusMobileCard(
                    bus: bus,
                    lineName: lineName(bus.lineId),
                    onEdit: () => BusFormDialog.show(context, existing: bus),
                    onToggle: () => _toggleStatus(bus),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          '${filtered.length} bus affiché${filtered.length > 1 ? 's' : ''} sur ${buses.length}.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
      ],
    );
  }

  void _toggleStatus(Bus bus) {
    final next = bus.status == ActivityStatus.inactive
        ? ActivityStatus.active
        : ActivityStatus.inactive;
    ref.read(busesProvider.notifier).setStatus(bus.id, next);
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

class _BusNumberBadge extends StatelessWidget {
  const _BusNumberBadge({required this.number});
  final String number;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.skyTint,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        number,
        style: const TextStyle(
            fontWeight: FontWeight.w800, color: AppColors.skyDeep, fontSize: 13),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Affichage TABLEAU (PC)
// ---------------------------------------------------------------------------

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
          Expanded(flex: 2, child: Text('NUMÉRO', style: style)),
          Expanded(flex: 3, child: Text('IMMATRICULATION', style: style)),
          Expanded(flex: 2, child: Text('CAPACITÉ', style: style)),
          Expanded(flex: 3, child: Text('LIGNE', style: style)),
          Expanded(flex: 3, child: Text('STATUT', style: style)),
          SizedBox(width: 96, child: Text('ACTIONS', style: style)),
        ],
      ),
    );
  }
}

class _BusRow extends StatelessWidget {
  const _BusRow({
    required this.bus,
    required this.lineName,
    required this.onEdit,
    required this.onToggle,
  });

  final Bus bus;
  final String lineName;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isInactive = bus.status == ActivityStatus.inactive;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Expanded(flex: 2, child: _BusNumberBadge(number: bus.number)),
          Expanded(
            flex: 3,
            child: Text(bus.registrationNumber,
                style: const TextStyle(color: AppColors.ink)),
          ),
          Expanded(
            flex: 2,
            child: Text('${bus.capacity} places',
                style: const TextStyle(color: AppColors.ink)),
          ),
          Expanded(
            flex: 3,
            child:
                Text(lineName, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ActivityStatusChip(status: bus.status),
            ),
          ),
          SizedBox(
            width: 96,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Modifier',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  color: AppColors.skyDeep,
                ),
                IconButton(
                  tooltip: isInactive ? 'Réactiver' : 'Désactiver',
                  onPressed: onToggle,
                  icon: Icon(
                      isInactive ? Icons.toggle_off_outlined : Icons.toggle_on,
                      size: 22),
                  color: isInactive ? AppColors.muted : AppColors.liveFg,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Affichage CARTE (mobile)
// ---------------------------------------------------------------------------

class _BusMobileCard extends StatelessWidget {
  const _BusMobileCard({
    required this.bus,
    required this.lineName,
    required this.onEdit,
    required this.onToggle,
  });

  final Bus bus;
  final String lineName;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isInactive = bus.status == ActivityStatus.inactive;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _BusNumberBadge(number: bus.number),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  bus.registrationNumber,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
              ActivityStatusChip(status: bus.status),
            ],
          ),
          const SizedBox(height: 12),
          _InfoLine(label: 'Capacité', value: '${bus.capacity} places'),
          const SizedBox(height: 6),
          _InfoLine(label: 'Ligne', value: lineName),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modifier'),
              ),
              IconButton(
                tooltip: isInactive ? 'Réactiver' : 'Désactiver',
                onPressed: onToggle,
                icon: Icon(
                    isInactive ? Icons.toggle_off_outlined : Icons.toggle_on,
                    size: 24),
                color: isInactive ? AppColors.muted : AppColors.liveFg,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ligne « libellé : valeur » pour les cartes mobiles.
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
