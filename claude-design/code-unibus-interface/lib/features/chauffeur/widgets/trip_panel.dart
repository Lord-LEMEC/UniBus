import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'driver_glass.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/trip.dart';
import '../../../providers/core_providers.dart';
import '../../../widgets/common.dart';
import '../driver_controller.dart';
import '../tracking_controller.dart';

/// Pilotage du trajet : démarrer, suspendre, reprendre, terminer.
class TripPanel extends ConsumerStatefulWidget {
  const TripPanel({super.key, required this.trip});
  final Trip trip;

  @override
  ConsumerState<TripPanel> createState() => _TripPanelState();
}

class _TripPanelState extends ConsumerState<TripPanel> {
  TripAction? _busy;

  Future<void> _run(TripAction action) async {
    if (_busy != null) return;
    if (action == TripAction.end && !await _confirmEnd()) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = action);
    try {
      await ref.read(driverControllerProvider.notifier).perform(action);
      if (!mounted) return;
      showSnack(context, switch (action) {
        TripAction.start => 'Trajet démarré. Votre position est partagée.',
        TripAction.pause => 'Trajet suspendu. La position n\'est plus partagée.',
        TripAction.resume => 'Trajet repris.',
        TripAction.end => 'Trajet terminé. Le suivi GPS est arrêté.',
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      final gpsProblem = ref.read(trackingControllerProvider).gps;
      if (gpsProblem == GpsHealth.denied || gpsProblem == GpsHealth.disabled) {
        await _showGpsDialog(e.message, gpsProblem);
      } else {
        showSnack(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<bool> _confirmEnd() async {
    final pending = ref.read(trackingControllerProvider).pending;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terminer le trajet ?'),
        content: Text(
          'Le partage de votre position s\'arrêtera et les étudiants ne verront '
          'plus ce bus.${pending > 0 ? '\n\n$pending position(s) en attente seront encore envoyées dès que le réseau le permettra.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(120, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _showGpsDialog(String message, GpsHealth gps) async {
    final location = ref.read(locationServiceProvider);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.location_off_outlined, color: AppColors.danger),
        title: const Text('Position indisponible'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Plus tard')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(140, 44)),
            onPressed: () {
              Navigator.pop(ctx);
              gps == GpsHealth.disabled
                  ? location.openLocationSettings()
                  : location.openAppSettings();
            },
            child: const Text('Ouvrir les réglages'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final text = Theme.of(context).textTheme;

    return DriverGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Trajet', style: text.titleMedium),
              const Spacer(),
              _TripBadge(status: trip.status),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          // Pas d'animation côté chauffeur : l'état change net, lisible d'un coup d'œil.
          _body(trip),
        ],
      ),
    );
  }

  Widget _body(Trip trip) {
    switch (trip.status) {
      case TripStatus.scheduled:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Hint(
              icon: Icons.info_outline,
              text:
                  'Au démarrage, votre position GPS sera partagée '
                  'automatiquement jusqu\'à la fin du trajet, même écran éteint.',
            ),
            const SizedBox(height: AppSpacing.lg),
            _ActionButton(
              label: 'Démarrer le trajet',
              icon: Icons.play_arrow_rounded,
              color: AppColors.success,
              busy: _busy == TripAction.start,
              onPressed: () => _run(TripAction.start),
            ),
          ],
        );
      case TripStatus.inProgress:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LiveStats(trip: trip),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    label: 'Suspendre',
                    icon: Icons.pause_rounded,
                    outlined: true,
                    busy: _busy == TripAction.pause,
                    onPressed: () => _run(TripAction.pause),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _ActionButton(
                    label: 'Terminer',
                    icon: Icons.stop_rounded,
                    color: AppColors.danger,
                    busy: _busy == TripAction.end,
                    onPressed: () => _run(TripAction.end),
                  ),
                ),
              ],
            ),
          ],
        );
      case TripStatus.paused:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Hint(
              icon: Icons.pause_circle_outline,
              tone: Tone.warning,
              text:
                  'Trajet suspendu : votre position n\'est plus partagée. '
                  'Les étudiants voient le bus « en pause ».',
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    label: 'Reprendre',
                    icon: Icons.play_arrow_rounded,
                    color: AppColors.success,
                    busy: _busy == TripAction.resume,
                    onPressed: () => _run(TripAction.resume),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _ActionButton(
                    label: 'Terminer',
                    icon: Icons.stop_rounded,
                    outlined: true,
                    busy: _busy == TripAction.end,
                    onPressed: () => _run(TripAction.end),
                  ),
                ),
              ],
            ),
          ],
        );
      case TripStatus.completed:
      case TripStatus.cancelled:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hint(
              icon: trip.status == TripStatus.completed
                  ? Icons.check_circle_outline
                  : Icons.cancel_outlined,
              tone: trip.status == TripStatus.completed ? Tone.success : Tone.neutral,
              text: trip.status == TripStatus.completed
                  ? 'Trajet terminé${trip.endTime != null ? ' à ${formatTime(trip.endTime!)}' : ''}. '
                        'Le suivi GPS est arrêté.'
                  : 'Ce trajet a été annulé par l\'administration.',
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: () => ref.read(driverControllerProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh),
              label: const Text('Voir le prochain trajet'),
            ),
          ],
        );
    }
  }
}

class _LiveStats extends ConsumerWidget {
  const _LiveStats({required this.trip});
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final tracking = ref.watch(trackingControllerProvider);
    final text = Theme.of(context).textTheme;
    final speed = tracking.lastFix?.speed;
    final sent = tracking.lastSentAt;

    // Le chauffeur ne doit pas croire qu'il est visible si rien ne part.
    final sharing = sent != null && now.difference(sent).inSeconds <= 30;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: sharing ? AppColors.successSoft : AppColors.warningSoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sharing ? AppColors.success : AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sharing
                      ? 'Position partagée en direct'
                      : sent == null
                      ? 'En attente de la première position...'
                      : 'Position non transmise depuis ${formatAgo(sent, now).replaceFirst('il y a ', '')}',
                  style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: sharing ? AppColors.success : AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            _Metric(
              label: 'Durée',
              value: trip.startTime == null ? '-' : formatDuration(now.difference(trip.startTime!)),
            ),
            _Metric(
              label: 'Vitesse',
              value: speed == null || speed < 0 ? '-' : '${(speed * 3.6).round()} km/h',
            ),
            _Metric(label: 'Dernier envoi', value: sent == null ? '-' : formatAgo(sent, now)),
          ],
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text, this.tone = Tone.info});
  final IconData icon;
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(AppRadius.md)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone.fg, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tone.fg),
          ),
        ),
      ],
    ),
  );
}

class _TripBadge extends StatelessWidget {
  const _TripBadge({required this.status});
  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      TripStatus.scheduled => Tone.info,
      TripStatus.inProgress => Tone.success,
      TripStatus.paused => Tone.warning,
      TripStatus.completed => Tone.neutral,
      TripStatus.cancelled => Tone.danger,
    };
    final icon = switch (status) {
      TripStatus.scheduled => Icons.schedule_rounded,
      TripStatus.inProgress => Icons.route_rounded,
      TripStatus.paused => Icons.pause_rounded,
      TripStatus.completed => Icons.flag_rounded,
      TripStatus.cancelled => Icons.cancel_outlined,
    };
    return StatusPill(icon: icon, label: status.label, tone: tone);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.color,
    this.outlined = false,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;
  final bool outlined;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6))
        // Le libellé se réduit plutôt que d'être coupé (« Suspen… » illisible).
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(icon, size: 24), const SizedBox(width: 8), Text(label, maxLines: 1)],
            ),
          );
    if (outlined) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(60),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: busy ? null : onPressed,
        child: child,
      );
    }
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        minimumSize: const Size.fromHeight(60),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: busy ? null : onPressed,
      child: child,
    );
  }
}
