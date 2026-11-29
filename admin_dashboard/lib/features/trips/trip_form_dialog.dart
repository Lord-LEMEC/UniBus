import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../models/enums.dart';
import '../../models/trip.dart';
import '../../providers/providers.dart';

/// Formulaire d'ajout/modification d'un trajet : affecte une ligne, un bus,
/// un chauffeur et une heure de départ (cahier des charges, §5.5).
class TripFormDialog extends ConsumerStatefulWidget {
  const TripFormDialog({super.key, this.existing});

  final Trip? existing;

  static Future<void> show(BuildContext context, {Trip? existing}) {
    return showDialog(
      context: context,
      builder: (_) => TripFormDialog(existing: existing),
    );
  }

  @override
  ConsumerState<TripFormDialog> createState() => _TripFormDialogState();
}

class _TripFormDialogState extends ConsumerState<TripFormDialog> {
  String? _lineId;
  String? _busId;
  String? _driverId;
  late DateTime _start;
  late TripStatus _status;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _lineId = t?.lineId;
    _busId = t?.busId;
    _driverId = t?.driverId;
    _start = t?.startTime ?? DateTime.now().add(const Duration(minutes: 15));
    _status = t?.status ?? TripStatus.scheduled;
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (time == null) return;
    setState(() {
      _start = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  void _save() {
    if (_lineId == null || _busId == null || _driverId == null) {
      setState(() => _error = 'Choisis une ligne, un bus et un chauffeur.');
      return;
    }
    final notifier = ref.read(tripsProvider.notifier);
    if (_isEdit) {
      notifier.update(widget.existing!.copyWith(
        lineId: _lineId,
        busId: _busId,
        driverId: _driverId,
        startTime: _start,
        status: _status,
      ));
    } else {
      notifier.add(Trip(
        id: notifier.nextId(),
        lineId: _lineId!,
        busId: _busId!,
        driverId: _driverId!,
        startTime: _start,
        status: _status,
      ));
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEdit ? 'Trajet modifié.' : 'Trajet programmé.'),
        backgroundColor: AppColors.liveFg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(linesProvider)
        .where((l) => l.status == ActivityStatus.active)
        .toList();
    final buses = ref.watch(busesProvider)
        .where((b) => b.status != ActivityStatus.inactive)
        .toList();
    final drivers = ref.watch(driversProvider)
        .where((d) => d.status == ActivityStatus.active)
        .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isEdit ? 'Modifier le trajet' : 'Programmer un trajet',
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
              const SizedBox(height: 20),
              _label('Ligne'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _lineId,
                decoration: const InputDecoration(hintText: 'Choisir une ligne'),
                items: [
                  for (final l in lines)
                    DropdownMenuItem(
                        value: l.id, child: Text('${l.name} — ${l.destination}')),
                ],
                onChanged: (v) => setState(() => _lineId = v),
              ),
              const SizedBox(height: 14),
              _label('Bus'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _busId,
                decoration: const InputDecoration(hintText: 'Choisir un bus'),
                items: [
                  for (final b in buses)
                    DropdownMenuItem(
                        value: b.id,
                        child: Text('Bus ${b.number} — ${b.registrationNumber}')),
                ],
                onChanged: (v) => setState(() => _busId = v),
              ),
              const SizedBox(height: 14),
              _label('Chauffeur'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _driverId,
                decoration:
                    const InputDecoration(hintText: 'Choisir un chauffeur'),
                items: [
                  for (final d in drivers)
                    DropdownMenuItem(value: d.id, child: Text(d.name)),
                ],
                onChanged: (v) => setState(() => _driverId = v),
              ),
              const SizedBox(height: 14),
              _label('Départ prévu'),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _pickDateTime,
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.schedule, size: 20),
                label: Text(
                  DateFormat('EEEE d MMM yyyy, HH:mm', 'fr_FR').format(_start),
                ),
              ),
              const SizedBox(height: 14),
              _label('Statut'),
              const SizedBox(height: 6),
              DropdownButtonFormField<TripStatus>(
                initialValue: _status,
                items: [
                  for (final s in TripStatus.values)
                    DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!,
                    style: const TextStyle(
                        color: AppColors.errorFg, fontSize: 13)),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(120, 48)),
                    child: Text(_isEdit ? 'Enregistrer' : 'Programmer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
      );
}
