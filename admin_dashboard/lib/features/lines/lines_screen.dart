import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/bus_line.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import 'line_form_dialog.dart';

class LinesScreen extends ConsumerWidget {
  const LinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(linesProvider);
    final stops = ref.watch(stopsProvider);
    String stopName(String id) {
      for (final s in stops) {
        if (s.id == id) return s.name;
      }
      return id;
    }

    return ListView(
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeader(
                title: 'Lignes & arrêts',
                subtitle: 'Itinéraires du réseau et leurs arrêts',
              ),
            ),
            FilledButton.icon(
              onPressed: () => LineFormDialog.show(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Ajouter une ligne'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (lines.isEmpty)
          const SoftCard(
            child: Text('Aucune ligne. Ajoutes-en une.',
                style: TextStyle(color: AppColors.muted)),
          )
        else
          for (final line in lines) ...[
            _LineCard(
              line: line,
              stopNames: line.stopIds.map(stopName).toList(),
              onEdit: () => LineFormDialog.show(context, existing: line),
              onToggle: () {
                final next = line.status == ActivityStatus.inactive
                    ? ActivityStatus.active
                    : ActivityStatus.inactive;
                ref.read(linesProvider.notifier).setStatus(line.id, next);
              },
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 4),
        Text(
          'Arrêts disponibles dans le réseau : ${stops.length}.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.line,
    required this.stopNames,
    required this.onEdit,
    required this.onToggle,
  });

  final BusLine line;
  final List<String> stopNames;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isInactive = line.status == ActivityStatus.inactive;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.skyTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.route_outlined,
                    color: AppColors.skyDeep, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      line.destination,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              ActivityStatusChip(status: line.status),
              const SizedBox(width: 6),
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
          if (stopNames.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (int i = 0; i < stopNames.length; i++)
                  _StopPill(order: i + 1, name: stopNames[i]),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StopPill extends StatelessWidget {
  const _StopPill({required this.order, required this.name});
  final int order;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.snow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.skyTintStrong,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text('$order',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.skyDeep)),
          ),
          const SizedBox(width: 8),
          Text(name,
              style: const TextStyle(fontSize: 13, color: AppColors.ink)),
        ],
      ),
    );
  }
}
