import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/trip.dart';
import '../../../providers/core_providers.dart';
import '../../../widgets/common.dart';
import '../driver_controller.dart';
import '../tracking_controller.dart';
import '../../passager/student_style.dart';
import 'driver_glass.dart';
import 'driver_ui.dart';

/// Pilotage du trajet : démarrer, suspendre, reprendre, terminer.
/// Maquette Claude Design (lot 03) : une seule action principale par état,
/// confirmation avant Démarrer, Suspendre et Terminer, aucune animation.
class TripPanel extends ConsumerStatefulWidget {
  const TripPanel({super.key, required this.trip});
  final Trip trip;

  @override
  ConsumerState<TripPanel> createState() => _TripPanelState();
}

class _TripPanelState extends ConsumerState<TripPanel> {
  TripAction? _busy;

  Future<bool> _confirm(TripAction action) {
    final pending = ref.read(trackingControllerProvider).pending;
    return switch (action) {
      TripAction.start => confirmDriverAction(
        context,
        icon: Icons.play_arrow_rounded,
        title: 'Démarrer le trajet ?',
        message: 'Votre position sera partagée avec les étudiants jusqu\'à la fin du trajet, même écran éteint.',
        confirmLabel: 'Démarrer',
        color: AppColors.success,
      ),
      TripAction.pause => confirmDriverAction(
        context,
        icon: Icons.pause_rounded,
        title: 'Suspendre le trajet ?',
        message: 'Votre position ne sera plus partagée. Les étudiants verront le bus « en pause ».',
        confirmLabel: 'Suspendre',
        color: kDriverSoftAction,
        softIcon: true,
      ),
      TripAction.end => confirmDriverAction(
        context,
        icon: Icons.stop_rounded,
        title: 'Terminer le trajet ?',
        message:
            'Le partage de votre position s\'arrêtera et les étudiants ne verront plus ce bus.'
            '${pending > 0 ? ' $pending position(s) en attente seront encore envoyées dès que le réseau le permettra.' : ''}',
        confirmLabel: 'Terminer',
        color: AppColors.danger,
      ),
      TripAction.resume => Future.value(true),
    };
  }

  Future<void> _run(TripAction action) async {
    if (_busy != null) return;
    if (!await _confirm(action)) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = action);
    try {
      await ref.read(driverControllerProvider.notifier).perform(action);
      if (!mounted) return;
      showSnack(context, switch (action) {
        TripAction.start => 'Trajet démarré. Votre position est partagée.',
        TripAction.pause => 'Trajet suspendu. La position n\'est plus partagée.',
        TripAction.resume => 'Trajet repris. Votre position est de nouveau partagée.',
        TripAction.end => 'Trajet terminé. Le suivi GPS est arrêté.',
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    return DriverGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Trajet', style: displayStyle(20)),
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
    final gps = ref.watch(trackingControllerProvider.select((s) => s.gps));
    final gpsBlocked = gps == GpsHealth.denied || gps == GpsHealth.disabled;
    const gpsBlockedText =
        'Le trajet ne peut pas démarrer sans GPS : les étudiants ne verraient pas votre bus.';

    switch (trip.status) {
      case TripStatus.scheduled:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            gpsBlocked
                ? const DriverNote(
                    icon: Icons.location_disabled_outlined,
                    text: gpsBlockedText,
                    fg: AppColors.nightDanger,
                    bg: AppColors.nightDangerSoft,
                  )
                : const DriverNote(
                    icon: Icons.info_outline,
                    text:
                        'Au démarrage, votre position GPS sera partagée automatiquement '
                        'jusqu\'à la fin du trajet, même écran éteint.',
                    fg: AppColors.nightInfo,
                    bg: AppColors.nightInfoSoft,
                  ),
            const SizedBox(height: AppSpacing.lg),
            _ActionButton(
              label: 'Démarrer le trajet',
              icon: Icons.play_arrow_rounded,
              color: AppColors.success,
              busy: _busy == TripAction.start,
              onPressed: gpsBlocked ? null : () => _run(TripAction.start),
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
                    color: kDriverSoftAction,
                    foreground: Colors.white,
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
            DriverNote(
              icon: gpsBlocked ? Icons.location_disabled_outlined : Icons.pause_circle_outline,
              text: gpsBlocked
                  ? 'GPS indisponible : réactivez la localisation pour reprendre le trajet.'
                  : 'Trajet suspendu : votre position n\'est plus partagée. '
                        'Les étudiants voient le bus « en pause ».',
              fg: gpsBlocked ? AppColors.nightDanger : AppColors.nightWarning,
              bg: gpsBlocked ? AppColors.nightDangerSoft : AppColors.nightWarningSoft,
            ),
            const SizedBox(height: AppSpacing.lg),
            _PausedStats(trip: trip),
            const SizedBox(height: AppSpacing.lg),
            _ActionButton(
              label: 'Reprendre le trajet',
              icon: Icons.play_arrow_rounded,
              color: AppColors.success,
              busy: _busy == TripAction.resume,
              onPressed: gpsBlocked ? null : () => _run(TripAction.resume),
            ),
            const SizedBox(height: AppSpacing.md),
            _ActionButton(
              label: 'Terminer',
              icon: Icons.stop_rounded,
              color: AppColors.nightDangerSoft,
              foreground: AppColors.nightDanger,
              busy: _busy == TripAction.end,
              onPressed: () => _run(TripAction.end),
            ),
          ],
        );
      case TripStatus.completed:
        final sent = ref.watch(trackingControllerProvider.select((s) => s.sentCount));
        final duration = trip.startTime != null && trip.endTime != null
            ? trip.endTime!.difference(trip.startTime!)
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DriverNote(
              icon: Icons.check_circle_outline,
              text:
                  'Trajet terminé${trip.endTime != null ? ' à ${formatTime(trip.endTime!)}' : ''}. '
                  'Le suivi GPS est arrêté.',
              fg: AppColors.nightSuccess,
              bg: AppColors.nightSuccessSoft,
            ),
            const SizedBox(height: AppSpacing.lg),
            DriverMetrics(
              items: [
                ('Durée totale', duration == null ? '-' : formatDuration(duration)),
                ('Positions envoyées', sent > 0 ? '$sent' : '-'),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _nextTripButton(),
          ],
        );
      case TripStatus.cancelled:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DriverNote(
              icon: Icons.cancel_outlined,
              text: 'Ce trajet a été annulé par l\'administration. Aucune position n\'a été partagée.',
              fg: AppColors.mapOff,
              bg: AppColors.nightSoftAction,
            ),
            const SizedBox(height: AppSpacing.lg),
            _nextTripButton(),
          ],
        );
    }
  }

  Widget _nextTripButton() => _ActionButton(
    label: 'Voir le prochain trajet',
    icon: Icons.refresh_rounded,
    color: AppColors.primary,
    onPressed: () => ref.read(driverControllerProvider.notifier).refresh(),
  );
}

/// Trajet en cours : barre d'état (jamais « en direct » si rien ne part)
/// et mesures.
class _LiveStats extends ConsumerWidget {
  const _LiveStats({required this.trip});
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final online = ref.watch(onlineProvider).value ?? true;
    final tracking = ref.watch(trackingControllerProvider);
    final speed = tracking.lastFix?.speed;
    final sent = tracking.lastSentAt;

    // Le chauffeur ne doit pas croire qu'il est visible si rien ne part.
    final sharing = sent != null && now.difference(sent).inSeconds <= 30;
    final (icon, label, color) = !online
        ? (Icons.portable_wifi_off_rounded, 'Hors ligne : positions gardées', AppColors.warning)
        : sharing
        ? (Icons.sensors_rounded, 'Position partagée en direct', AppColors.success)
        : sent == null
        ? (Icons.gps_not_fixed_rounded, 'En attente de la première position…', AppColors.warning)
        : (
            Icons.portable_wifi_off_rounded,
            'Position non transmise depuis ${formatAgo(sent, now).replaceFirst('il y a ', '')}',
            AppColors.warning,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TripStateBar(icon: icon, label: label, color: color),
        const SizedBox(height: AppSpacing.lg),
        DriverMetrics(
          items: [
            (
              'Durée',
              trip.startTime == null ? '-' : formatDuration(now.difference(trip.startTime!)),
            ),
            ('Vitesse', speed == null || speed < 0 ? '-' : '${(speed * 3.6).round()} km/h'),
            (
              'Dernier envoi',
              sent == null ? '-' : (sharing ? formatAgo(sent, now) : 'à ${formatTime(sent)}'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PausedStats extends ConsumerWidget {
  const _PausedStats({required this.trip});
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final pausedAt = ref.watch(trackingControllerProvider.select((s) => s.pausedAt));
    final start = trip.startTime;
    return DriverMetrics(
      items: [
        ('Durée', start == null ? '-' : formatDuration((pausedAt ?? now).difference(start))),
        ('En pause depuis', pausedAt == null ? '-' : formatDuration(now.difference(pausedAt))),
      ],
    );
  }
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

/// Bouton d'action : plein, 60 px de haut. Désactivé = gris (GPS absent).
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.color,
    this.foreground = Colors.white,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final Color foreground;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.6, color: foreground),
          )
        // Le libellé se réduit plutôt que d'être coupé (« Suspen… » illisible).
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(icon, size: 24), const SizedBox(width: 10), Text(label, maxLines: 1)],
            ),
          );
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foreground,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
        disabledForegroundColor: Colors.white38,
        minimumSize: const Size.fromHeight(60),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      onPressed: busy ? null : onPressed,
      child: child,
    );
  }
}
