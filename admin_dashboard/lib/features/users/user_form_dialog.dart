import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../models/app_user.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';

/// Formulaire d'ajout ou de modification d'un utilisateur (chauffeur/étudiant).
/// [existing] null => création (avec le rôle [role]) ; sinon => modification.
class UserFormDialog extends ConsumerStatefulWidget {
  const UserFormDialog({super.key, this.existing, required this.role});

  final AppUser? existing;
  final UserRole role;

  static Future<void> show(
    BuildContext context, {
    AppUser? existing,
    required UserRole role,
  }) {
    return showDialog(
      context: context,
      builder: (_) => UserFormDialog(existing: existing, role: role),
    );
  }

  @override
  ConsumerState<UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends ConsumerState<UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _idNumber; // n° étudiant ou permis
  late ActivityStatus _status;

  bool get _isEdit => widget.existing != null;
  UserRole get _role => widget.existing?.role ?? widget.role;
  bool get _isDriver => _role == UserRole.driver;

  @override
  void initState() {
    super.initState();
    final u = widget.existing;
    _name = TextEditingController(text: u?.name ?? '');
    _email = TextEditingController(text: u?.email ?? '');
    _phone = TextEditingController(text: u?.phone ?? '');
    _idNumber = TextEditingController(
        text: (_isDriver ? u?.licenseNumber : u?.studentNumber) ?? '');
    _status = u?.status ?? ActivityStatus.active;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(usersProvider.notifier);
    final idNum = _idNumber.text.trim().isEmpty ? null : _idNumber.text.trim();

    if (_isEdit) {
      notifier.update(
        widget.existing!.copyWith(
          name: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
          status: _status,
          studentNumber: _isDriver ? null : idNum,
          licenseNumber: _isDriver ? idNum : null,
        ),
      );
    } else {
      notifier.add(
        AppUser(
          id: notifier.nextId(_role),
          name: _name.text.trim(),
          email: _email.text.trim(),
          role: _role,
          status: _status,
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          studentNumber: _isDriver ? null : idNum,
          licenseNumber: _isDriver ? idNum : null,
          createdAt: DateTime.now(),
        ),
      );
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEdit ? 'Compte modifié.' : 'Compte ajouté.'),
        backgroundColor: AppColors.liveFg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleLabel = _isDriver ? 'chauffeur' : 'étudiant';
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
                  _isEdit
                      ? 'Modifier le $roleLabel'
                      : 'Ajouter un $roleLabel',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 20),
                _field(
                  label: 'Nom complet',
                  controller: _name,
                  hint: 'Prénom Nom',
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: 14),
                _field(
                  label: 'Adresse e-mail',
                  controller: _email,
                  hint: 'exemple@unibus.ci',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return 'Requis';
                    if (!t.contains('@')) return 'E-mail invalide';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _field(
                  label: _isDriver ? 'Numéro de permis' : 'Numéro étudiant',
                  controller: _idNumber,
                  hint: _isDriver ? 'CI-DRV-0001' : 'L3-2024-0001',
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: 14),
                _field(
                  label: 'Téléphone (optionnel)',
                  controller: _phone,
                  hint: '+225 07 00 00 00',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 14),
                _label('Statut'),
                const SizedBox(height: 6),
                DropdownButtonFormField<ActivityStatus>(
                  initialValue: _status,
                  items: [
                    DropdownMenuItem(
                        value: ActivityStatus.active,
                        child: Text(ActivityStatus.active.label)),
                    DropdownMenuItem(
                        value: ActivityStatus.inactive,
                        child: Text(ActivityStatus.inactive.label)),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? _status),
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
