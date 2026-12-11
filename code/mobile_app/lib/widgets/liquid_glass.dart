import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Verre liquide : ce qui est derrière est flouté ET plus saturé (la couleur
/// « transpire » à travers le verre), avec un reflet en haut et un liseré
/// lumineux plus intense sur le bord éclairé.
///
/// À utiliser sur un fond riche (la carte sombre) : sur un fond uni, le
/// verre ne se voit pas.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding = EdgeInsets.zero,
    this.blur = 22,
    this.tint = StudentColors.glassTint,
    this.tintOpacity = 0.38,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;

  /// Teinte du verre (bleu nuit par défaut, pour la carte nocturne).
  final Color tint;
  final double tintOpacity;
  final bool shadow;

  /// Matrice de saturation (1.6 = couleurs plus vives sous le verre).
  static const List<double> _saturate = [
    1.4724, -0.4291, -0.0433, 0, 0, //
    -0.1276, 1.1709, -0.0433, 0, 0, //
    -0.1276, -0.4291, 1.5567, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: shadow
            ? const [
                BoxShadow(color: StudentColors.glassShadow, blurRadius: 30, offset: Offset(0, 14)),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: const ColorFilter.matrix(_saturate),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: CustomPaint(
            foregroundPainter: _GlassEdgePainter(radius: radius),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(tint, Colors.white, 0.22)!.withValues(alpha: tintOpacity + 0.08),
                    tint.withValues(alpha: tintOpacity),
                    tint.withValues(alpha: tintOpacity + 0.12),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Liseré du verre : lumière venant du haut à gauche, reflet en arc.
class _GlassEdgePainter extends CustomPainter {
  _GlassEdgePainter({required this.radius});
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));

    // Bordure dont l'intensité suit la lumière.
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.22),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );

    // Reflet spéculaire : bande claire qui s'estompe vers le bas.
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.5),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.5)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlassEdgePainter old) => old.radius != radius;
}

/// Bouton rond en verre (commandes flottantes de la carte).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 50,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: GestureDetector(
            onTap: onPressed,
            child: LiquidGlass(
              radius: size / 2,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(icon, color: Colors.white.withValues(alpha: active ? 1 : 0.85), size: size * 0.44),
              ),
            ),
          ),
        ),
      );
}
