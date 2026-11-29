import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';

/// Boutons flottants superposés sur la carte (zoom, recentrage).
class MapControlButtons extends StatelessWidget {
  const MapControlButtons({
    super.key,
    required this.onCenterBus,
    required this.onCenterStudent,
    required this.onZoomIn,
    required this.onZoomOut,
    this.studentPositionAvailable = false,
  });

  final VoidCallback onCenterBus;
  final VoidCallback onCenterStudent;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final bool studentPositionAvailable;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Recentrer sur le car
        _MapFAB(
          icon: Icons.directions_bus_rounded,
          tooltip: 'Centrer sur le car',
          onTap: onCenterBus,
          primary: true,
        ),
        const SizedBox(height: 8),
        // Recentrer sur l'étudiant
        _MapFAB(
          icon: Icons.my_location,
          tooltip: 'Ma position',
          onTap: onCenterStudent,
          primary: false,
          enabled: studentPositionAvailable,
        ),
        const SizedBox(height: 16),
        // Zoom +
        _MapFAB(
          icon: Icons.add,
          tooltip: 'Zoom avant',
          onTap: onZoomIn,
        ),
        const SizedBox(height: 4),
        // Zoom -
        _MapFAB(
          icon: Icons.remove,
          tooltip: 'Zoom arrière',
          onTap: onZoomOut,
        ),
      ],
    );
  }
}

class _MapFAB extends StatelessWidget {
  const _MapFAB({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.primary = false,
    this.enabled = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool primary;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: primary
            ? (enabled ? AppColors.primary : AppColors.outlineVariant)
            : AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.15),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: primary
                  ? Colors.white
                  : (enabled
                      ? AppColors.textPrimary
                      : AppColors.outlineVariant),
            ),
          ),
        ),
      ),
    );
  }
}
