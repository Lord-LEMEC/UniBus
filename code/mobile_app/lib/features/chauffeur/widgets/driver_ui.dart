import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../passager/student_style.dart';

/// Petits composants de l'espace chauffeur (maquette Claude Design, lot 03) :
/// confirmation, bandeaux d'alerte, barre d'état du trajet, mesures.
/// Aucune animation : tout change net.

/// Verre blanc léger des actions secondaires (« Suspendre »).
const kDriverSoftAction = AppColors.nightSoftAction;

/// Confirmation avant Démarrer / Suspendre / Terminer : pastille d'icône,
/// question, conséquence, bouton plein coloré et « Annuler » en dessous.
Future<bool> confirmDriverAction(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
  required Color color,
  bool softIcon = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: StudentColors.night.withValues(alpha: 0.6),
    builder: (ctx) {
      final text = Theme.of(ctx).textTheme;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: StudentColors.navy,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: StudentColors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: softIcon ? AppColors.nightSoftAction : color.withValues(alpha: 0.22),
                  ),
                  child: Icon(icon, color: softIcon ? Colors.white : _onNight(color), size: 26),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Question et conséquence lues par le lecteur d'écran (sans cela,
              // seuls « Démarrer » et « Annuler » étaient annoncés).
              Semantics(
                header: true,
                namesRoute: true,
                container: true,
                child: Text(title, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                container: true,
                child: Text(message, style: text.bodyLarge?.copyWith(color: StudentColors.muted)),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(58),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                icon: Icon(icon),
                label: Text(confirmLabel),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: StudentColors.hairline),
                ),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler'),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Version claire d'une couleur d'action, pour une icône sur le bleu nuit.
Color _onNight(Color c) => c == AppColors.success
    ? AppColors.nightSuccess
    : c == AppColors.danger
    ? AppColors.nightDanger
    : c;

/// Bandeau d'alerte en haut du tableau de bord.
/// [danger] : rouge plein (GPS refusé ou coupé) ; sinon jaune (attente, envoi).
class DriverBanner extends StatelessWidget {
  const DriverBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.danger = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool danger;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const fg = Colors.white;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: danger ? AppColors.danger : AppColors.nightWarning.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: danger ? null : Border.all(color: AppColors.nightWarning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: danger ? Colors.white : AppColors.nightWarning, size: 26),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleSmall?.copyWith(color: fg, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(message, style: text.bodySmall?.copyWith(color: fg.withValues(alpha: 0.92))),
              ],
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: danger ? Colors.white : AppColors.nightWarning,
                foregroundColor: danger ? AppColors.danger : StudentColors.ink,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Barre d'état pleine dans le panneau Trajet (« Position partagée en direct »).
class TripStateBar extends StatelessWidget {
  const TripStateBar({super.key, required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: label,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Encadré d'information doux (explication, état suspendu, fin de trajet).
class DriverNote extends StatelessWidget {
  const DriverNote({
    super.key,
    required this.icon,
    required this.text,
    required this.fg,
    required this.bg,
  });
  final IconData icon;
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: fg, size: 22),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: fg, height: 1.35),
          ),
        ),
      ],
    ),
  );
}

/// Mesures côte à côte, séparées par un filet vertical.
class DriverMetrics extends StatelessWidget {
  const DriverMetrics({super.key, required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const VerticalDivider(width: 24, thickness: 1, color: StudentColors.hairline),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(items[i].$1, style: text.bodySmall?.copyWith(color: StudentColors.muted)),
                  const SizedBox(height: 2),
                  Text(
                    items[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
