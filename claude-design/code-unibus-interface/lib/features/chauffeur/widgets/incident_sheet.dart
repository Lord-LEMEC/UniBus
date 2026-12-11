import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/incident.dart';
import '../../../widgets/common.dart';
import '../driver_controller.dart';

Future<void> showIncidentSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _IncidentSheet(),
);

/// Signalement d'un incident par le chauffeur (cahier 2.1 et 16.2 scénario 5).
class _IncidentSheet extends ConsumerStatefulWidget {
  const _IncidentSheet();

  @override
  ConsumerState<_IncidentSheet> createState() => _IncidentSheetState();
}

class _IncidentSheetState extends ConsumerState<_IncidentSheet> {
  IncidentType? _type;
  final _description = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final desc = _description.text.trim();
    if (_type == null) {
      setState(() => _error = 'Choisissez le type d\'incident.');
      return;
    }
    if (desc.length < 5) {
      setState(() => _error = 'Décrivez brièvement la situation (5 caractères minimum).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(driverControllerProvider.notifier).reportIncident(_type!, desc);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
      showSnack(context, 'Incident transmis à l\'administration.');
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
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Signaler un incident', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Votre position actuelle et le trajet en cours sont joints automatiquement.',
              style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in IncidentType.values)
                  ChoiceChip(
                    avatar: Icon(t.icon, size: 18),
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: _sending ? null : (_) => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _description,
              enabled: !_sending,
              minLines: 3,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ex. : crevaison au carrefour, bus immobilisé.',
              ),
            ),
            if (_error != null) ...[
              Text(_error!, style: text.bodyMedium?.copyWith(color: AppColors.danger)),
              const SizedBox(height: AppSpacing.md),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    )
                  : const Icon(Icons.campaign_outlined),
              label: const Text('Envoyer le signalement'),
            ),
          ],
        ),
      ),
    );
  }
}
