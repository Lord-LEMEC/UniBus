import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/common.dart';

/// Un administrateur qui se connecte sur mobile est renvoyé vers le tableau
/// de bord web (cahier 3.2 : application Flutter Web distincte).
class AdminNoticeScreen extends ConsumerWidget {
  const AdminNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MessageState(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Compte administrateur',
                    message: "L'administration d'UniBus se fait depuis le tableau "
                        'de bord web. Cette application est réservée aux '
                        'chauffeurs et aux étudiants.',
                  ),
                  OutlinedButton.icon(
                    onPressed: () => ref.read(authControllerProvider.notifier).logout(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Se déconnecter'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
