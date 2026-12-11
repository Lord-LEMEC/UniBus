import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/demo/demo_backend.dart';
import '../../widgets/common.dart';
import '../passager/student_style.dart';
import 'road_stage.dart';

/// Connexion commune : l'espace affiché dépend du rôle (cahier 3.2).
///
/// Décor : la route et le car ([RoadStage]). Après une connexion réussie,
/// le car emporte la carte, puis l'espace du rôle s'ouvre.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _stage = RoadStageController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(
            _identifier.text,
            _password.text,
            beforeEnter: () async {
              HapticFeedback.lightImpact();
              await _stage.leave();
            },
          );
      // La redirection vers l'espace du rôle est faite par le routeur.
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fillDemo(String login) {
    _identifier.text = login;
    _password.text = demoPassword;
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final expired = auth is AuthSignedOut && auth.expired;

    return RoadStage(
      controller: _stage,
      title: 'Connexion',
      subtitle: 'Suivez les bus universitaires en temps réel.',
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (Env.demo) ...[
                ClipRRect(borderRadius: BorderRadius.circular(AppRadius.sm), child: const DemoBanner()),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (expired && _error == null)
                const AuthNotice(text: 'Votre session a expiré. Reconnectez-vous.', tone: Tone.warning),
              if (_error != null) AuthNotice(text: _error!, tone: Tone.danger),
              TextFormField(
                controller: _identifier,
                enabled: !_loading,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username, AutofillHints.email],
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: Env.demo ? 'E-mail ou identifiant' : 'E-mail',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? (Env.demo ? 'Saisissez votre e-mail ou identifiant.' : 'Saisissez votre e-mail.')
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _password,
                enabled: !_loading,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Afficher' : 'Masquer',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Saisissez votre mot de passe.' : null,
              ),
              // Le backend n'a pas de route « mot de passe oublié » :
              // lien affiché en démo seulement (pas de bouton factice).
              if (Env.demo)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : () => context.push('/mot-de-passe-oublie'),
                    child: const Text('Mot de passe oublié ?'),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.6),
                      )
                    : const Text('Se connecter'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Étudiant sans compte ?', style: text.bodyMedium?.copyWith(color: StudentColors.muted)),
                  TextButton(
                    onPressed: _loading ? null : () => context.push('/inscription'),
                    child: const Text('Créer un compte'),
                  ),
                ],
              ),
              Text(
                'Les comptes chauffeurs sont créés par l\'administration.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: StudentColors.muted),
              ),
              if (Env.demo) ...[
                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Comptes de démonstration (fictifs)',
                  textAlign: TextAlign.center,
                  style: text.labelLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : () => _fillDemo(demoDriverLogin),
                        icon: const Icon(Icons.badge_outlined),
                        label: const Text('Chauffeur'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : () => _fillDemo(demoStudentLogin),
                        icon: const Icon(Icons.school_outlined),
                        label: const Text('Étudiant'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Message posé sur le bleu nuit (session expirée, erreur du serveur).
class AuthNotice extends StatelessWidget {
  const AuthNotice({super.key, required this.text, required this.tone});
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.lg),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: tone == Tone.danger ? AppColors.nightDangerSoft : AppColors.nightWarningSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: tone.night.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: tone.night),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(text, style: TextStyle(color: tone.night, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
