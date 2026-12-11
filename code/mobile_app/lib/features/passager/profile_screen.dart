import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../widgets/common.dart';
import 'profile_card.dart';
import 'student_layout.dart';
import 'student_style.dart';

/// Profil étudiant : la carte (et son rendu) d'un côté, les réglages
/// groupés de l'autre (assistance, confidentialité, session). Deux colonnes
/// sur grand écran, une seule sur téléphone.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is AuthSignedIn ? auth.user : null;
    final cardStyle = ref.watch(profileCardStyleProvider);
    final width = MediaQuery.sizeOf(context).width;
    final gutter = studentGutter(width);

    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(padding: EdgeInsets.only(left: 4), child: SectionLabel('Ma carte')),
        const SizedBox(height: 10),
        ProfileCard(user: user, style: cardStyle),
        const SizedBox(height: 28),
        const Padding(padding: EdgeInsets.only(left: 4), child: SectionLabel('Apparence de la carte')),
        const SizedBox(height: 10),
        ProfileCardPicker(style: cardStyle, onChanged: ref.read(profileCardStyleProvider.notifier).choose),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Votre choix est enregistré sur cet appareil.',
            style: TextStyle(color: StudentColors.muted, fontSize: 12.5),
          ),
        ),
      ],
    );

    final settings = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassGroup(
          label: 'Assistance',
          children: [
            GlassRow(
              icon: Icons.feedback_outlined,
              title: 'Signaler un problème',
              subtitle: 'Bus, arrêt, application...',
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => const _ReportSheet(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        GlassGroup(
          label: 'Confidentialité',
          footer: "Votre position reste sur votre téléphone : elle n'est jamais envoyée au serveur.",
          children: [
            GlassRow(
              icon: Icons.privacy_tip_outlined,
              title: 'Mes données',
              subtitle: "Ce qu'UniBus utilise, et pourquoi",
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Utilisation de vos données'),
                  content: const Text(
                    'UniBus utilise votre nom, votre e-mail et votre numéro '
                    'étudiant uniquement pour le service de suivi des bus. '
                    "Votre position n'est utilisée que sur votre téléphone, "
                    "pour vous situer sur la carte : elle n'est jamais envoyée "
                    "au serveur depuis l'espace étudiant.",
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Compris'))],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        GlassGroup(
          label: 'Session',
          children: [
            GlassRow(
              icon: Icons.logout_rounded,
              title: 'Se déconnecter',
              danger: true,
              onTap: () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
      ],
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(0, 28, 0, 32),
        children: [
          StudentContent(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: LayoutBuilder(
                builder: (context, box) {
                  final twoColumns = box.maxWidth >= 860;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StudentPageHeader(eyebrow: 'Compte', title: 'Profil'),
                      const SizedBox(height: 28),
                      if (twoColumns)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: (box.maxWidth * 0.44).clamp(360.0, 460.0), child: card),
                            const SizedBox(width: 40),
                            Expanded(child: settings),
                          ],
                        )
                      else ...[
                        card,
                        const SizedBox(height: 32),
                        settings,
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet();

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_message.text.trim().length < 10) {
      setState(() => _error = 'Décrivez le problème (10 caractères minimum).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(transitRepositoryProvider).reportProblem(_message.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Merci, votre signalement a été transmis.');
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Signaler un problème', style: text.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _message,
            enabled: !_sending,
            minLines: 4,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ex. : le bus UB-12 n\'est pas passé à l\'arrêt A.'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6))
                : const Text('Envoyer'),
          ),
        ],
      ),
    );
  }
}
