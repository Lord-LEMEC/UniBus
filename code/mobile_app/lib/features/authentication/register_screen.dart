import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import '../passager/student_style.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';
import 'road_stage.dart';

/// Création d'un compte étudiant (les chauffeurs sont créés par l'admin).
/// Même décor que la connexion : la route et le car.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _studentNumber = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _stage = RoadStageController();
  bool _accepted = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _studentNumber, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    if (!_accepted) {
      setState(() => _error = 'Vous devez accepter l\'utilisation de vos données pour créer un compte.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
            studentNumber: _studentNumber.text,
            phone: _phone.text,
            beforeEnter: _stage.leave,
          );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    InputDecoration deco(String label, IconData icon, {String? helper}) =>
        InputDecoration(labelText: label, prefixIcon: Icon(icon), helperText: helper);

    return RoadStage(
      controller: _stage,
      title: 'Créer un compte',
      subtitle: 'Compte étudiant, prêt en une minute.',
      onBack: () {
        if (!_loading) context.pop();
      },
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (Env.demo) ...[
              ClipRRect(borderRadius: BorderRadius.circular(AppRadius.sm), child: const DemoBanner()),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (_error != null) AuthNotice(text: _error!, tone: Tone.danger),
            TextFormField(
              controller: _name,
              enabled: !_loading,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: deco('Nom et prénoms', Icons.person_outline),
              validator: (v) => (v == null || v.trim().length < 3) ? 'Nom trop court.' : null,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _email,
              enabled: !_loading,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: deco('Adresse e-mail', Icons.alternate_email),
              validator: validateEmail,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _studentNumber,
              enabled: !_loading,
              textInputAction: TextInputAction.next,
              decoration: deco('Numéro étudiant', Icons.badge_outlined),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Numéro étudiant requis.' : null,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _phone,
              enabled: !_loading,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: deco('Téléphone (facultatif)', Icons.phone_outlined),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _password,
              enabled: !_loading,
              obscureText: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: deco('Mot de passe', Icons.lock_outline, helper: '8 caractères minimum, avec un chiffre.'),
              validator: (v) {
                final value = v ?? '';
                if (value.length < 8) return '8 caractères minimum.';
                if (!RegExp(r'\d').hasMatch(value)) return 'Ajoutez au moins un chiffre.';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _confirm,
              enabled: !_loading,
              obscureText: true,
              onFieldSubmitted: (_) => _submit(),
              decoration: deco('Confirmer le mot de passe', Icons.lock_outline),
              validator: (v) => v != _password.text ? 'Les mots de passe ne correspondent pas.' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            // Information des utilisateurs (cahier 10, données personnelles).
            CheckboxListTile(
              value: _accepted,
              onChanged: _loading ? null : (v) => setState(() => _accepted = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'J\'accepte que mes données (nom, e-mail, numéro étudiant) '
                'soient utilisées uniquement pour le service UniBus.',
                style: text.bodySmall?.copyWith(color: StudentColors.muted),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6))
                  : const Text('Créer mon compte'),
            ),
          ],
        ),
      ),
    );
  }
}
