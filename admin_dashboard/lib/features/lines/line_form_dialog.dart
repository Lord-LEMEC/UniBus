import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../models/bus_line.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';

/// Formulaire d'ajout/modification d'une ligne, avec gestion ordonnée des arrêts.
class LineFormDialog extends ConsumerStatefulWidget {
  const LineFormDialog({super.key, this.existing});

  final BusLine? existing;

  static Future<void> show(BuildContext context, {BusLine? existing}) {
    return showDialog(
      context: context,
      builder: (_) => LineFormDialog(existing: existing),
    );
  }

  @override
  ConsumerState<LineFormDialog> createState() => _LineFormDialogState();
}

class _LineFormDialogState extends ConsumerState<LineFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _destination;
  late ActivityStatus _status;
  late List<String> _stopIds; // itinéraire ordonné

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final l = widget.existing;
    _name = TextEditingController(text: l?.name ?? '');
    _destination = TextEditingController(text: l?.destination ?? '');
    _status = l?.status ?? ActivityStatus.active;
    _stopIds = List.of(l?.stopIds ?? const []);
  }

  @override
  void dispose() {
    _name.dispose();
    _destination.dispose();
    super.dispose();
  }

  void _moveUp(int i) {
    if (i <= 0) return;
    setState(() {
      final s = _stopIds.removeAt(i);
      _stopIds.insert(i - 1, s);
    });
  }

  void _moveDown(int i) {
    if (i >= _stopIds.length - 1) return;
    setState(() {
      final s = _stopIds.removeAt(i);
      _stopIds.insert(i + 1, s);
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(linesProvider.notifier);
    if (_isEdit) {
      notifier.update(widget.existing!.copyWith(
        name: _name.text.trim(),
        destination: _destination.text.trim(),
        status: _status,
        stopIds: _stopIds,
      ));
    } else {
      notifier.add(BusLine(
        id: notifier.nextId(),
        name: _name.text.trim(),
        destination: _destination.text.trim(),
        status: _status,
        stopIds: _stopIds,
      ));
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEdit ? 'Ligne modifiée.' : 'Ligne ajoutée.'),
        backgroundColor: AppColors.liveFg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stops = ref.watch(stopsProvider);
    String stopName(String id) {
      for (final s in stops) {
        if (s.id == id) return s.name;
      }
      return id;
    }

    final available =
        stops.where((s) => !_stopIds.contains(s.id)).toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isEdit ? 'Modifier la ligne' : 'Ajouter une ligne',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink),
                ),
                const SizedBox(height: 20),
                _label('Nom de la ligne'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(hintText: 'Ligne 5'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: 14),
                _label('Destination / description'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _destination,
                  decoration:
                      const InputDecoration(hintText: 'Campus ↔ Plateau'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: 14),
                _label('Statut'),
                const SizedBox(height: 6),
                DropdownButtonFormField<ActivityStatus>(
                  initialValue: _status,
                  items: const [
                    DropdownMenuItem(
                        value: ActivityStatus.active, child: Text('Actif')),
                    DropdownMenuItem(
                        value: ActivityStatus.inactive, child: Text('Désactivé')),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? _status),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Itinéraire (ordre des arrêts)',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink)),
                    ),
                    Text('${_stopIds.length} arrêt${_stopIds.length > 1 ? 's' : ''}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
                const SizedBox(height: 10),
                // Liste ordonnée des arrêts sélectionnés.
                if (_stopIds.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.snow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text('Aucun arrêt. Ajoute-en ci-dessous.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  )
                else
                  for (int i = 0; i < _stopIds.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.snow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.sky,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('${i + 1}',
                                style: const TextStyle(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(stopName(_stopIds[i]),
                                  style:
                                      const TextStyle(color: AppColors.ink))),
                          IconButton(
                            tooltip: 'Monter',
                            visualDensity: VisualDensity.compact,
                            onPressed: i == 0 ? null : () => _moveUp(i),
                            icon: const Icon(Icons.arrow_upward, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Descendre',
                            visualDensity: VisualDensity.compact,
                            onPressed: i == _stopIds.length - 1
                                ? null
                                : () => _moveDown(i),
                            icon: const Icon(Icons.arrow_downward, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Retirer',
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                setState(() => _stopIds.removeAt(i)),
                            icon: const Icon(Icons.close,
                                size: 18, color: AppColors.errorFg),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 6),
                // Ajout d'un arrêt disponible.
                if (available.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: null,
                    decoration: const InputDecoration(
                      hintText: 'Ajouter un arrêt à l\'itinéraire',
                      prefixIcon: Icon(Icons.add_location_alt_outlined),
                    ),
                    items: [
                      for (final s in available)
                        DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _stopIds.add(v));
                    },
                  ),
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
                      child: Text(_isEdit ? 'Enregistrer' : 'Ajouter'),
                    ),
                  ],
                ),
              ],
            ),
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
