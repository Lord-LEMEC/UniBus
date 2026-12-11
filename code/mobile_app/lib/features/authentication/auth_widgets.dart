import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';

/// Logo UniBus (original : pastille bleue + bus stylisé). Sur fond sombre
/// ([onDark]), la pastille est en verre liquide.
class UniBusLogo extends StatelessWidget {
  const UniBusLogo({super.key, this.size = 64, this.onDark = false});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onDark)
          LiquidGlass(
            radius: size * 0.3,
            tint: AppColors.primary,
            tintOpacity: 0.45,
            shadow: false,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                Icons.directions_bus_rounded,
                color: Colors.white,
                size: size * 0.55,
              ),
            ),
          )
        else
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.3),
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.navy],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.directions_bus_rounded,
              color: Colors.white,
              size: size * 0.55,
            ),
          ),
        SizedBox(width: size * 0.22),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Uni',
                style: TextStyle(color: onDark ? Colors.white : AppColors.navy),
              ),
              TextSpan(
                text: 'Bus',
                style: TextStyle(
                  color: onDark ? const Color(0xFF8AB0FF) : AppColors.primary,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: size * 0.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

/// En-tête des écrans d'authentification : vague bleue et motif de route.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          MediaQuery.paddingOf(context).top + AppSpacing.xl,
          AppSpacing.xl,
          56,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.navy, AppColors.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Halos lumineux : la matière que le verre liquide floute et ravive.
            const Positioned(
              left: -40,
              top: -50,
              child: _Glow(size: 190, color: AppColors.primary),
            ),
            const Positioned(
              right: -30,
              top: 10,
              child: _Glow(size: 150, color: AppColors.nightInfo),
            ),
            Positioned.fill(child: CustomPaint(painter: _RoadPainter())),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LiquidGlass(
                  radius: 999,
                  tintOpacity: 0.28,
                  padding: EdgeInsets.fromLTRB(8, 8, 20, 8),
                  child: UniBusLogo(size: 44, onDark: true),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  title,
                  style: text.headlineSmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: text.bodyLarge?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Halo flou (lumière derrière le verre de l'en-tête).
class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 30)
    ..quadraticBezierTo(
      size.width * 0.25,
      size.height,
      size.width * 0.55,
      size.height - 22,
    )
    ..quadraticBezierTo(
      size.width * 0.85,
      size.height - 44,
      size.width,
      size.height - 18,
    )
    ..lineTo(size.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Route en pointillés avec arrêts, dessinée en filigrane.
class _RoadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * 0.45, -10)
      ..cubicTo(
        size.width * 0.95,
        size.height * 0.2,
        size.width * 0.55,
        size.height * 0.7,
        size.width * 1.05,
        size.height * 0.9,
      );
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 10), road);
        d += 18;
      }
      final stop = Paint()..color = Colors.white.withValues(alpha: 0.22);
      for (final f in [0.25, 0.6, 0.9]) {
        final t = metric.getTangentForOffset(metric.length * f);
        if (t != null) canvas.drawCircle(t.position, 5, stop);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String? validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Adresse e-mail requise.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
    return 'Adresse e-mail invalide.';
  }
  return null;
}
