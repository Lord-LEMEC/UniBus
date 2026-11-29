import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/data/models.dart';
import '../../../core/widgets/status_badge.dart';
import '../services/bus_tracking_service.dart';

/// Fiche d'information flottante en bas de la carte.
/// Design inspiré des applications de mobilité (Yango, inDrive).
class BusInfoCard extends StatelessWidget {
  const BusInfoCard({
    super.key,
    required this.data,
    required this.onExpand,
  });

  final BusTrackingData data;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onExpand,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.space12,
          0,
          AppSpacing.space12,
          AppSpacing.space16,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.space12),
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderSoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.space20,
                AppSpacing.space12,
                AppSpacing.space20,
                AppSpacing.space20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Titre : code + ligne + badge état GPS
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Icône du car
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: _busColor(data.freshness),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        child: const Icon(
                          Icons.directions_bus_rounded,
                          size: 24,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.busCode,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              data.direction,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      StatusBadge.fromGpsFreshness(data.freshness),
                    ],
                  ),

                  // Avertissement si position non fraîche
                  if (data.freshness != GpsFreshness.fresh) ...[
                    const SizedBox(height: AppSpacing.space12),
                    _StalePositionBanner(
                      freshness: data.freshness,
                      secondsAgo: data.secondsAgo,
                    ),
                  ],

                  const SizedBox(height: AppSpacing.space16),

                  // Statut du trajet + vitesse + MAJ
                  Wrap(
                    spacing: AppSpacing.space8,
                    runSpacing: AppSpacing.space8,
                    children: [
                      StatusBadge.fromTripStatus(data.tripStatus),
                      if (data.speedKmh != null &&
                          data.freshness == GpsFreshness.fresh)
                        _Chip(
                          icon: Icons.speed,
                          label: '${data.speedKmh!.round()} km/h',
                        ),
                      _Chip(
                        icon: Icons.access_time,
                        label: 'MAJ ${data.lastUpdatedLabel}',
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.space16),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.space16),

                  // ETA et prochain arrêt
                  _InfoRow(
                    icon: Icons.location_on_rounded,
                    iconColor: AppColors.primary,
                    label: 'Prochain arrêt',
                    value: data.nextStopName,
                  ),
                  const SizedBox(height: AppSpacing.space12),
                  _InfoRow(
                    icon: Icons.flag_rounded,
                    iconColor: AppColors.goldText,
                    label: 'Votre arrêt',
                    value: data.studentStopName,
                    valueColor: AppColors.goldText,
                  ),
                  const SizedBox(height: AppSpacing.space12),
                  _InfoRow(
                    icon: Icons.schedule,
                    iconColor: data.isEtaReliable
                        ? AppColors.success
                        : AppColors.warning,
                    label: 'Arrivée estimée',
                    value: data.isEtaReliable
                        ? 'Dans ${data.etaMinutes} min (${data.etaClock})'
                        : 'Position non récente',
                    valueColor: data.isEtaReliable
                        ? AppColors.primary
                        : AppColors.warning,
                  ),

                  // Note GPS stale
                  if (data.freshness == GpsFreshness.stale ||
                      data.freshness == GpsFreshness.unavailable) ...[
                    const SizedBox(height: AppSpacing.space12),
                    Text(
                      'ⓘ L\'ETA n\'est pas fiable tant que la position GPS n\'est pas récente.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.space12),
                  Row(
                    children: [
                      const Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Appuyer pour plus de détails',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _busColor(GpsFreshness freshness) {
    return switch (freshness) {
      GpsFreshness.fresh => AppColors.primary,
      GpsFreshness.stale => AppColors.warning,
      GpsFreshness.unavailable => AppColors.outline,
    };
  }
}

/// Bannière d'alerte position ancienne / indisponible.
class _StalePositionBanner extends StatelessWidget {
  const _StalePositionBanner({
    required this.freshness,
    required this.secondsAgo,
  });

  final GpsFreshness freshness;
  final int secondsAgo;

  @override
  Widget build(BuildContext context) {
    final isUnavailable = freshness == GpsFreshness.unavailable;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space12,
        vertical: AppSpacing.space8,
      ),
      decoration: BoxDecoration(
        color: isUnavailable
            ? AppColors.errorContainer
            : AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          Icon(
            isUnavailable ? Icons.gps_off : Icons.schedule,
            size: 16,
            color: isUnavailable
                ? AppColors.onErrorContainer
                : AppColors.onWarningContainer,
          ),
          const SizedBox(width: AppSpacing.space8),
          Expanded(
            child: Text(
              isUnavailable
                  ? 'Position GPS indisponible. La position affichée peut être inexacte.'
                  : 'Position reçue il y a ${secondsAgo}s — données potentiellement obsolètes.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isUnavailable
                    ? AppColors.onErrorContainer
                    : AppColors.onWarningContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: AppSpacing.space8),
        Text(
          '$label : ',
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space12,
        vertical: AppSpacing.space4,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget pour l'état "aucun trajet actif" sur la carte.
class MapNoTripOverlay extends StatelessWidget {
  const MapNoTripOverlay({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.space12,
          0,
          AppSpacing.space12,
          AppSpacing.space16,
        ),
        padding: const EdgeInsets.all(AppSpacing.space20),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.space12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.directions_bus_outlined,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.space16),
            Expanded(
              child: Text(
                message ?? 'Aucun trajet actif pour le moment.',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
