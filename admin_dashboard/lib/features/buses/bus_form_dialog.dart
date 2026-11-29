import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../models/bus.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';

/// Formulaire d'ajout ou de modification d'un bus.
/// [existing] null => création ; sinon => modification.
class BusFormDialog extends ConsumerStatefulWidget {
  const BusFormDialog({super.key, this.existing});

  final Bus? existing;

  static Future<void> show(BuildContext context, {Bus? existing}) {
    return showDialog(
      context: context,
      builder: (_) => BusFormDialog(existing: existing),
    );
  }

  @override
  ConsumerState<BusFormDialog> createState() => _BusFormDialogState();
}

class _BusFormDialogState extends ConsumerState<BusFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _number;
  late final TextEditingController _registration;
  late final TextEditingController _capacity;
  late final TextEditingController _description;
  late ActivityStatus _status;
  String? _lineId;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    _number = TextEditingController(text: b?.number ?? '');
    _registration = TextEditingController(text: b?.registrationNumber ?? '');
    _capacity = TextEditingController(text: b?.capacity.toString() ?? '');
    _description = TextEditingController(text: b?.description ?? '');
    _status = b?.status ?? ActivityStatus.active;
    _lineId = b?.lineId;
  }

  @override
  void dispose() {
    _number.dispose();
    _registration.dispose();
    _capacity.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(busesProvider.notifier);
    final capacity = int.parse(_capacity.text.trim());

    if (_isEdit) {
      notifier.update(
        widget.existing!.copyWith(
          number: _number.text.trim(),
          registrationNumber: _registration.text.trim(),
          capacity: capacity,
          status: _status,
          description: _description.text.trim(),
          lineId: _lineId,
        ),
      );
    } else {
      notifier.add(
        Bus(
          id: notifier.nextId(),
          number: _number.text.trim(),
          registrationNumber: _registration.text.trim(),
          capacity: capacity,
          status: _status,
          description:
              _description.text.trim().isEmpty ? null : _description.text.trim(),
          lineId: _lineId,
        ),
      );
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEdit ? 'Bus modifié.' : 'Bus ajouté.'),
        backgroundColor: AppColors.liveFg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(linesProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isEdit ? 'Modifier le bus' : 'Ajouter un bus',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        label: 'Numéro',
                        controller: _number,
                        hint: '12',
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requis' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        label: 'Capacité',
                        controller: _capacity,
                        hint: '45',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n <= 0) return 'Nombre > 0';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _field(
                  label: 'Immatriculation',
                  controller: _registration,
                  hint: '1234 AB 01',
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: 14),
                _label('Statut'),
                const SizedBox(height: 6),
                DropdownButtonFormField<ActivityStatus>(
                  initialValue: _status,
                  items: [
                    for (final s in ActivityStatus.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? _status),
                ),
                const SizedBox(height: 14),
                _label('Ligne affectée (optionnel)'),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  initialValue: _lineId,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Aucune')),
                    for (final l in lines)
                      DropdownMenuItem(
                          value: l.id, child: Text('${l.name} — ${l.destination}')),
                  ],
                  onChanged: (v) => setState(() => _lineId = v),
                ),
                const SizedBox(height: 14),
                _field(
                  label: 'Description (optionnel)',
                  controller: _description,
                  hint: 'Révision moteur, etc.',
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
                        minimumSize: const Size(120, 48),
                      ),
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

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
