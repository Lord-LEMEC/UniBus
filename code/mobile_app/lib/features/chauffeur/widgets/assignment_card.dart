import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/trip.dart';
import '../../passager/student_style.dart';
import 'driver_glass.dart';

/// Carte principale : bus, ligne et trajet attribués par l'administration.
class AssignmentCard extends StatelessWidget {
  const AssignmentCard({super.key, required this.assignment, this.compact = false});
  final DriverAssignment assignment;

  /// Pendant le trajet : une seule ligne (bus | ligne → destination), pour
  /// laisser la place au panneau Trajet et à la carte.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final trip = assignment.trip;
    final route = assignment.route;
    if (compact) return _compact(context);
    // Verre bleu nuit, très opaque : texte blanc lisible d'un coup d'œil.
    return DriverGlass(
      highlight: true,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BUS ATTRIBUÉ',
                style: text.labelMedium?.copyWith(
                  color: Colors.white70,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                assignment.bus.busNumber,
                style: text.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontSize: 34,
                  height: 1.1,
                ),
              ),
              Text(
                assignment.bus.registrationNumber,
                style: text.bodyMedium?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        route.name,
                        style: text.labelLarge?.copyWith(color: StudentColors.ink),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (route.startPoint != null)
                            Text(
                              'Depuis ${route.startPoint}',
                              style: text.bodySmall?.copyWith(color: Colors.white70),
                              overflow: TextOverflow.ellipsis,
                            ),
                          Row(
                            children: [
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  route.destination,
                                  style: text.titleSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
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
              if (trip?.scheduledStart != null && trip!.status == TripStatus.scheduled) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, color: Colors.white70, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Départ prévu à ${formatTime(trip.scheduledStart!)}',
                      style: text.bodyMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _compact(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final route = assignment.route;
    return DriverGlass(
      highlight: true,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'BUS ATTRIBUÉ',
                  style: text.labelSmall?.copyWith(
                    color: Colors.white70,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  assignment.bus.busNumber,
                  style: text.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const VerticalDivider(width: 28, thickness: 1, color: Colors.white24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      route.name,
                      style: text.labelMedium?.copyWith(color: StudentColors.ink),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '→ ${route.destination}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
