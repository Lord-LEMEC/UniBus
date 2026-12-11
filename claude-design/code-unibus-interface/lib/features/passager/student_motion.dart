import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'student_style.dart';

/// Effets de mouvement de l'espace étudiant, inspirés des sites primés
/// (Awwwards) : typographie cinétique, chiffres qui roulent, bandeau défilant,
/// grain de pellicule, transition circulaire. Réservés aux moments clés
/// (accueil, action principale), jamais au texte courant.

/// Texte dont chaque lettre monte depuis un masque, l'une après l'autre.
class KineticText extends StatefulWidget {
  const KineticText(this.text, {super.key, required this.style, this.delay = Duration.zero});
  final String text;
  final TextStyle style;
  final Duration delay;

  @override
  State<KineticText> createState() => _KineticTextState();
}

class _KineticTextState extends State<KineticText> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 500 + 55 * widget.text.length),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chars = widget.text.characters.toList();
    final n = chars.length;
    return Semantics(
      label: widget.text,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => Wrap(
            children: [
              for (var i = 0; i < n; i++)
                ClipRect(
                  child: Builder(
                    builder: (_) {
                      final start = n <= 1 ? 0.0 : (i / n) * 0.55;
                      final t = Curves.easeOutExpo.transform(((_c.value - start) / 0.45).clamp(0.0, 1.0));
                      return Transform.translate(
                        offset: Offset(0, (widget.style.fontSize ?? 20) * 1.1 * (1 - t)),
                        child: Transform.rotate(
                          angle: 0.25 * (1 - t),
                          alignment: Alignment.bottomLeft,
                          child: Text(chars[i], style: widget.style),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nombre dont chaque chiffre roule verticalement quand la valeur change.
class RollingText extends StatelessWidget {
  const RollingText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final chars = text.characters.toList();
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < chars.length; i++)
              ClipRect(
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: 420 + i * 70),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, a) {
                    final incoming = child.key == ValueKey('$i-${chars[i]}');
                    return SlideTransition(
                      position: Tween(begin: Offset(0, incoming ? 1 : -1), end: Offset.zero).animate(a),
                      child: child,
                    );
                  },
                  child: Text(chars[i], key: ValueKey('$i-${chars[i]}'), style: style),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau qui défile sans fin (incliné, façon affiche).
class Marquee extends StatefulWidget {
  const Marquee({
    super.key,
    required this.items,
    this.speed = 38,
    this.angle = -0.045,
    this.background = StudentColors.accent,
    this.foreground = StudentColors.ink,
  });

  final List<String> items;

  /// Pixels par seconde.
  final double speed;
  final double angle;
  final Color background;
  final Color foreground;

  @override
  State<Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _offset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _offset.value = e.inMicroseconds / 1e6 * widget.speed)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = displayStyle(15, color: widget.foreground, weight: FontWeight.w700);
    final unit = '${widget.items.join('   ✦   ')}   ✦   ';
    final tp = TextPainter(
      text: TextSpan(text: unit, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = tp.width;
    return Semantics(
      label: widget.items.join(', '),
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: widget.angle,
          child: OverflowBox(
            maxWidth: double.infinity,
            child: Container(
              height: 44,
              color: widget.background,
              alignment: Alignment.centerLeft,
              child: ClipRect(
                child: ValueListenableBuilder<double>(
                  valueListenable: _offset,
                  builder: (_, o, _) => Transform.translate(
                    offset: Offset(-(o % w), 0),
                    child: Text(unit * 6, style: style, maxLines: 1, softWrap: false, overflow: TextOverflow.visible),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grain de pellicule très léger : casse l'aspect « dégradé numérique lisse ».
class GrainOverlay extends StatelessWidget {
  const GrainOverlay({super.key, this.opacity = 0.05});
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _GrainPainter(opacity), size: Size.infinite),
    ),
  );
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.opacity);
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7); // graine fixe : grain stable, pas de scintillement
    final light = Paint()..color = Colors.white.withValues(alpha: opacity);
    final dark = Paint()..color = Colors.black.withValues(alpha: opacity * 1.6);
    final count = (size.width * size.height / 90).clamp(0, 9000).toInt();
    final pts = <Offset>[];
    final pts2 = <Offset>[];
    for (var i = 0; i < count; i++) {
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      (i.isEven ? pts : pts2).add(o);
    }
    canvas.drawPoints(ui.PointMode.points, pts, light..strokeWidth = 1);
    canvas.drawPoints(ui.PointMode.points, pts2, dark..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant _GrainPainter old) => old.opacity != opacity;
}

/// Transition circulaire : un disque part du point touché et couvre l'écran,
/// [onCovered] change d'écran, puis le disque s'efface.
Future<void> circularReveal(
  BuildContext context, {
  required Offset origin,
  required VoidCallback onCovered,
  Color color = StudentColors.night,
}) async {
  final overlay = Overlay.of(context);
  final controller = AnimationController(vsync: overlay, duration: const Duration(milliseconds: 820));
  final size = MediaQuery.sizeOf(context);
  final maxR = [
    origin.distance,
    (origin - Offset(size.width, 0)).distance,
    (origin - Offset(0, size.height)).distance,
    (origin - Offset(size.width, size.height)).distance,
  ].reduce(math.max);

  var covered = false;
  final entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        builder: (_, _) {
          final v = controller.value;
          final grow = Curves.easeInOutCubic.transform((v / 0.55).clamp(0.0, 1.0));
          final fade = 1 - Curves.easeOut.transform(((v - 0.6) / 0.4).clamp(0.0, 1.0));
          return CustomPaint(
            size: size,
            painter: _RevealPainter(
              center: origin,
              radius: maxR * grow,
              color: color.withValues(alpha: fade),
            ),
          );
        },
      ),
    ),
  );
  controller.addListener(() {
    if (!covered && controller.value >= 0.55) {
      covered = true;
      onCovered();
    }
  });
  overlay.insert(entry);
  await controller.forward();
  entry.remove();
  controller.dispose();
}

class _RevealPainter extends CustomPainter {
  _RevealPainter({required this.center, required this.radius, required this.color});
  final Offset center;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(center, radius, Paint()..color = color);
    // Liseré lumineux sur le bord du disque.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.5 * color.a),
    );
  }

  @override
  bool shouldRepaint(covariant _RevealPainter old) => old.radius != radius || old.color != color;
}
