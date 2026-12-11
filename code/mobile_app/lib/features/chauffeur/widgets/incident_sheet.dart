import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/incident.dart';
import '../../../widgets/common.dart';
import '../../passager/student_style.dart';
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
    final assignment = ref.watch(driverControllerProvider).value;
    final missingType = _error != null && _type == null;
    // Contexte joint au signalement, affiché pour rassurer le chauffeur.
    final joined = [
      if (assignment != null) assignment.bus.busNumber,
      if (assignment != null) assignment.route.name,
      formatTime(DateTime.now()),
      'position jointe',
    ].join(' · ');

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Signaler un incident',
                    style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Fermer',
                  onPressed: _sending ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Votre position actuelle et le trajet en cours sont joints automatiquement.',
              style: text.bodyMedium?.copyWith(color: StudentColors.muted),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.my_location_rounded, size: 18, color: StudentColors.sky),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      joined,
                      style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              "Type d'incident",
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: missingType ? AppColors.nightDanger : null,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Grille de grandes cases (56 px) : faciles à toucher en situation.
            LayoutBuilder(
              builder: (context, c) {
                final half = (c.maxWidth - AppSpacing.sm) / 2;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final t in IncidentType.values)
                      SizedBox(
                        width: t == IncidentType.other ? c.maxWidth : half,
                        child: _TypeTile(
                          type: t,
                          selected: _type == t,
                          invalid: missingType,
                          onTap: _sending
                              ? null
                              : () => setState(() {
                                  _type = t;
                                  _error = null;
                                }),
                        ),
                      ),
                  ],
                );
              },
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
              Text(_error!, style: text.bodyMedium?.copyWith(color: AppColors.nightDanger)),
              const SizedBox(height: AppSpacing.md),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                minimumSize: const Size.fromHeight(58),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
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

/// Case d'un type d'incident : blanc plein (accent étudiant) quand elle est choisie.
class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.type, required this.selected, required this.invalid, this.onTap});
  final IncidentType type;
  final bool selected;
  final bool invalid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: type.label,
    child: Material(
      color: selected ? Colors.white : Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: selected
              ? Colors.white
              : invalid
              ? AppColors.nightDanger.withValues(alpha: 0.6)
              : StudentColors.hairline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.check_circle_rounded : type.icon,
                  size: 22,
                  color: selected ? StudentColors.ink : StudentColors.sky,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: selected ? StudentColors.ink : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
