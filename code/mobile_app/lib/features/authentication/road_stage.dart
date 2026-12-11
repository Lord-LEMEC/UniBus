import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';
import '../passager/bus_3d.dart';
import '../passager/student_style.dart';
import 'auth_widgets.dart';

/// Décor des écrans de connexion et d'inscription : une route et le car.
///
/// Ordinateur (écran large) : la route se dessine, le car la parcourt en
/// portant la carte de connexion sur le toit, s'arrête et la déplie à sa
/// place, puis repart. Il repasse ensuite toutes les 5 secondes (derrière
/// la carte en verre, qui le floute). Après une connexion réussie, il
/// revient, replie la carte et repart en marche arrière avec elle.
///
/// Téléphone : la séparation entre le haut de l'écran et le formulaire est
/// une route ondulée ; un car miniature y passe toutes les 10 secondes.
///
/// Mouvements réduits (réglage d'accessibilité) : tout est posé, sans
/// animation.
class RoadStage extends StatefulWidget {
  const RoadStage({
    super.key,
    required this.controller,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
  });

  final RoadStageController controller;
  final String title;
  final String subtitle;

  /// Contenu de la carte (le formulaire).
  final Widget child;

  /// Bouton retour (inscription) ; absent sur la connexion.
  final VoidCallback? onBack;

  /// Largeur à partir de laquelle la mise en page « ordinateur » s'applique.
  static const wideFrom = 880.0;

  @override
  State<RoadStage> createState() => _RoadStageState();
}

/// Pilote de la scène : lance l'animation de départ.
class RoadStageController {
  _RoadStageState? _state;

  /// Le car revient, emporte la carte et repart en marche arrière. Se
  /// termine quand l'animation est finie (tout de suite si les mouvements
  /// sont réduits ou si l'écran est fermé).
  Future<void> leave() => _state?._leave() ?? Future<void>.value();
}

/// Image de la scène à un instant donné.
@immutable
class StageFrame {
  const StageFrame({
    required this.reveal,
    required this.card,
    this.bus,
    this.busOpacity = 1,
    this.reversing = false,
  });

  /// Part de la route déjà dessinée (0 à 1).
  final double reveal;

  /// Position du car sur la route (0 = début, 1 = fin) ; nul = hors champ.
  final double? bus;
  final double busOpacity;

  /// Vrai quand le car roule en marche arrière.
  final bool reversing;

  /// Carte : 0 = repliée sur le toit du car, 1 = dépliée à sa place.
  final double card;
}

/// Chorégraphie de la scène : fonction pure du temps (en secondes).
class StageTimeline {
  /// Ordinateur : [stop] = position de l'arrêt sur la route (0 à 1).
  const StageTimeline.wide({this.stop = 0.5}) : wide = true, period = 5, pass = 3.4;

  /// Téléphone : passage du car miniature toutes les 10 secondes.
  const StageTimeline.narrow() : wide = false, stop = 0.6, period = 10, pass = 4.2;

  final bool wide;
  final double stop;

  /// Écart entre deux passages du car et durée d'un passage.
  final double period;
  final double pass;

  // Ouverture sur ordinateur.
  static const _drawn = 0.9;
  static const _enter = 0.5;
  static const _arrive = 2.3;
  static const _unfolded = 2.95;
  static const _depart = 3.15;
  static const _introEnd = 4.5;

  /// Petit dépassement quand la carte se déplie (environ 5 %).
  static const _pop = Cubic(0.34, 1.36, 0.64, 1);

  /// Premier passage en boucle.
  double get loopStart => wide ? _introEnd + 0.5 : 0.8;

  /// Durée de l'animation de départ.
  double get leaveDuration => wide ? 2.0 : 1.3;

  static double _u(double v) => v.clamp(0.0, 1.0);
  static double _out(double v) => Curves.easeOutCubic.transform(_u(v));
  static double _in(double v) => Curves.easeInCubic.transform(_u(v));

  StageFrame at(double t) {
    if (!wide) return StageFrame(reveal: _out(t / 0.8), bus: _loop(t), card: 1);
    final reveal = _out(t / _drawn);
    if (t < _enter) return StageFrame(reveal: reveal, card: 0);
    if (t < _arrive) {
      return StageFrame(reveal: reveal, bus: stop * _out((t - _enter) / (_arrive - _enter)), card: 0);
    }
    if (t < _depart) {
      final k = _pop.transform(_u((t - _arrive) / (_unfolded - _arrive)));
      return StageFrame(reveal: 1, bus: stop, card: k);
    }
    if (t < _introEnd) {
      return StageFrame(reveal: 1, bus: stop + (1 - stop) * _in((t - _depart) / (_introEnd - _depart)), card: 1);
    }
    return StageFrame(reveal: 1, bus: _loop(t), card: 1);
  }

  double? _loop(double t) {
    if (t < loopStart) return null;
    final c = (t - loopStart) % period;
    if (c >= pass) return null;
    return Curves.easeInOutSine.transform(c / pass);
  }

  /// Image pendant le départ, lancé à [leftAt] ; [t] = temps courant.
  StageFrame leaving(double t, double leftAt) {
    final from = at(leftAt);
    final l = t - leftAt;
    final s0 = from.bus;
    if (!wide) {
      final u = _u(l / leaveDuration);
      final start = s0 ?? 0.8;
      return StageFrame(
        reveal: 1,
        bus: start * (1 - _in(u)),
        busOpacity: (s0 == null ? _u(l / 0.2) : 1) * (1 - _u((u - 0.85) / 0.15)),
        reversing: true,
        card: 1 - _in(l / 0.9),
      );
    }
    const arrive = 0.45, folded = 0.95;
    if (l < arrive) {
      final u = _out(l / arrive);
      final start = s0 ?? stop;
      return StageFrame(
        reveal: 1,
        bus: start + (stop - start) * u,
        busOpacity: s0 == null ? u : 1,
        reversing: s0 != null && s0 > stop,
        card: from.card,
      );
    }
    if (l < folded) {
      return StageFrame(reveal: 1, bus: stop, card: from.card * (1 - _in((l - arrive) / (folded - arrive))));
    }
    final u = _u((l - folded) / (leaveDuration - folded));
    return StageFrame(
      reveal: 1,
      bus: stop * (1 - _in(u)),
      busOpacity: 1 - _u((u - 0.75) / 0.25),
      reversing: true,
      card: 0,
    );
  }

  /// Scène posée (mouvements réduits) : car à l'arrêt, carte en place.
  StageFrame get still => StageFrame(reveal: 1, bus: wide ? stop : null, card: 1);
}

class _RoadStageState extends State<RoadStage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _clock = ValueNotifier<double>(0);
  double? _leftAt;
  Completer<void>? _leaving;
  bool _still = false;
  bool _wide = false;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    CarTextures.ensureLoaded();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(RoadStage old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller._state == this) old.controller._state = null;
      widget.controller._state = this;
    }
  }

  void _tick(Duration elapsed) {
    _clock.value = elapsed.inMicroseconds / 1e6;
    final left = _leftAt;
    final duration = _wide ? const StageTimeline.wide().leaveDuration : const StageTimeline.narrow().leaveDuration;
    if (left != null && _clock.value - left >= duration) _finishLeaving();
  }

  void _finishLeaving() {
    final c = _leaving;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> _leave() {
    if (_still || !mounted) return Future<void>.value();
    final current = _leaving;
    if (current != null) return current.future;
    _leftAt = _clock.value;
    return (_leaving = Completer<void>()).future;
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    _finishLeaving();
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  StageFrame _frame(StageTimeline timeline) {
    if (_still) return timeline.still;
    final left = _leftAt;
    final t = _clock.value;
    return left == null ? timeline.at(t) : timeline.leaving(t, left);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: authTheme(),
      child: Scaffold(
        backgroundColor: StudentColors.night,
        body: LayoutBuilder(
          builder: (context, box) {
            _wide = box.maxWidth >= RoadStage.wideFrom && box.maxHeight >= 520;
            final size = Size(box.maxWidth, box.maxHeight);
            return _wide ? _wideLayout(context, size) : _narrowLayout(context, size);
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Ordinateur

  Widget _wideLayout(BuildContext context, Size size) {
    final scene = _WideScene(size);
    final timeline = StageTimeline.wide(stop: scene.stop);
    final text = Theme.of(context).textTheme;
    const busSize = Size(150, 108);

    final card = SizedBox(
      width: scene.cardWidth,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size.height - 48),
        child: LiquidGlass(
          radius: 30,
          tintOpacity: 0.46,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (widget.onBack != null) ...[
                      GlassIconButton(icon: Icons.arrow_back_rounded, onPressed: widget.onBack!, tooltip: 'Retour', size: 42),
                      const SizedBox(width: 14),
                    ],
                    Expanded(child: Text(widget.title, style: displayStyle(26))),
                  ],
                ),
                const SizedBox(height: 8),
                Text(widget.subtitle, style: text.bodyMedium?.copyWith(color: StudentColors.muted)),
                const SizedBox(height: AppSpacing.xl),
                widget.child,
              ],
            ),
          ),
        ),
      ),
    );

    final taglineSize = (size.width * 0.034).clamp(32.0, 52.0) * (size.height < 700 ? 0.8 : 1);
    final brand = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LiquidGlass(
          radius: 999,
          tintOpacity: 0.28,
          padding: EdgeInsets.fromLTRB(8, 8, 20, 8),
          child: UniBusLogo(size: 40, onDark: true),
        ),
        const SizedBox(height: 32),
        Text('Votre car,\nen temps réel.', style: displayStyle(taglineSize)),
        const SizedBox(height: 14),
        Text(
          'Où il est, dans combien de temps il arrive et les arrêts autour de vous.',
          style: text.titleMedium?.copyWith(color: StudentColors.muted, fontWeight: FontWeight.w500),
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        const ExcludeSemantics(child: CustomPaint(painter: _SkyPainter())),
        AnimatedBuilder(
          animation: _clock,
          // Le formulaire n'est pas reconstruit à chaque image : seule sa
          // position change.
          child: card,
          builder: (context, card) {
            final f = _frame(timeline);
            final bus = f.bus == null ? null : scene.road.at(f.bus!);
            final center = scene.cardCenter;
            final k = f.card;
            final ghost = bus == null ? center : bus.pos + Offset(0, -busSize.height * 0.62);
            final opacity = k >= 1 ? 1.0 : (bus == null ? 0.0 : f.busOpacity * (0.9 + 0.1 * k.clamp(0.0, 1.0)));
            return Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  child: CustomPaint(painter: _WideRoadPainter(scene, f, bus, busSize.width * 0.9)),
                ),
                Positioned(
                  left: size.width * 0.06,
                  top: size.height * 0.1,
                  width: size.width * 0.42,
                  child: Opacity(opacity: f.reveal, child: brand),
                ),
                if (bus != null) _busAt(bus, f, busSize),
                Positioned(
                  left: center.dx - scene.cardWidth / 2,
                  width: scene.cardWidth,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: k < 0.999,
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset.lerp(ghost - center, Offset.zero, k)!,
                        child: Transform.scale(
                          scale: ui.lerpDouble(0.13, 1, k)!,
                          child: Center(child: card),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- Téléphone

  Widget _narrowLayout(BuildContext context, Size size) {
    final top = MediaQuery.paddingOf(context).top;
    final heroHeight = (size.height * 0.34).clamp(230.0, 320.0) + top;
    final sceneHeight = heroHeight + 40;
    final scene = _NarrowScene(Size(size.width, sceneHeight), heroHeight);
    const timeline = StageTimeline.narrow();
    const busSize = Size(64, 46);
    final text = Theme.of(context).textTheme;

    return SingleChildScrollView(
      child: Column(
        children: [
          SizedBox(
            height: sceneHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (context, _) {
                      final f = _frame(timeline);
                      final bus = f.bus == null ? null : scene.road.at(f.bus!);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: ExcludeSemantics(
                              child: CustomPaint(painter: _NarrowPainter(scene, f, bus, busSize.width * 0.9)),
                            ),
                          ),
                          if (bus != null) _busAt(bus, f, busSize),
                        ],
                      );
                    },
                  ),
                ),
                Positioned(
                  left: AppSpacing.xl,
                  right: AppSpacing.xl,
                  top: top + AppSpacing.lg,
                  height: heroHeight - top - AppSpacing.lg - 44,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (widget.onBack != null) ...[
                            GlassIconButton(icon: Icons.arrow_back_rounded, onPressed: widget.onBack!, tooltip: 'Retour', size: 44),
                            const SizedBox(width: 12),
                          ],
                          const LiquidGlass(
                            radius: 999,
                            tintOpacity: 0.28,
                            padding: EdgeInsets.fromLTRB(6, 6, 16, 6),
                            child: UniBusLogo(size: 34, onDark: true),
                          ),
                        ],
                      ),
                      const Spacer(),
                      SizedBox(
                        width: size.width * 0.66,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.title, style: displayStyle(30)),
                            const SizedBox(height: 8),
                            Text(widget.subtitle, style: text.bodyLarge?.copyWith(color: StudentColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AnimatedBuilder(
            animation: _clock,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xxl),
              child: widget.child,
            ),
            builder: (context, form) {
              final k = _frame(timeline).card;
              return IgnorePointer(
                ignoring: k < 0.999,
                child: Opacity(
                  opacity: k.clamp(0.0, 1.0),
                  child: Transform.translate(offset: Offset(0, 48 * (1 - k)), child: form),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Le car réel (le même que sur les cartes), orienté selon la route.
  Widget _busAt(_RoadPoint p, StageFrame f, Size busSize) => Positioned(
    left: p.pos.dx - busSize.width / 2,
    top: p.pos.dy - busSize.height * 0.6,
    width: busSize.width,
    height: busSize.height,
    child: ExcludeSemantics(
      child: Opacity(
        opacity: f.busOpacity.clamp(0.0, 1.0),
        child: BusStill(heading: p.heading, size: busSize),
      ),
    ),
  );
}

// ------------------------------------------------------------------ Géométrie

/// Point de la route : position, direction (vecteur unitaire) et cap du car
/// (degrés, 0 = haut de l'écran, sens horaire).
class _RoadPoint {
  _RoadPoint(this.pos, this.dir) : heading = math.atan2(dir.dx, -dir.dy) * 180 / math.pi;
  final Offset pos;
  final Offset dir;
  final double heading;
}

/// Route mesurée : tracé, longueur et pointillés du milieu.
class _Road {
  _Road(this.path, {double dash = 18, double gap = 16})
    : metric = path.computeMetrics().first,
      dashes = Path() {
    for (var d = 0.0; d < metric.length; d += dash + gap) {
      dashes.addPath(metric.extractPath(d, math.min(d + dash, metric.length)), Offset.zero);
    }
  }

  final Path path;
  final ui.PathMetric metric;
  final Path dashes;

  double get length => metric.length;

  _RoadPoint at(double s) {
    final t = metric.getTangentForOffset(length * s.clamp(0.0, 1.0))!;
    return _RoadPoint(t.position, t.vector);
  }

  Path visible(double reveal) => reveal >= 1 ? path : metric.extractPath(0, length * reveal);
}

/// Mise en page ordinateur : la route serpente sous le titre, passe par
/// l'arrêt à gauche de la carte, puis file derrière la carte.
class _WideScene {
  factory _WideScene(Size size) {
    final w = size.width, h = size.height;
    final cardWidth = (w * 0.34).clamp(380.0, 460.0);
    final margin = math.max(48.0, w * 0.07);
    final cardLeft = w - margin - cardWidth;
    final stopPoint = Offset(cardLeft - w * 0.055, h * 0.66);

    // Première partie (jusqu'à l'arrêt), mesurée à part pour situer l'arrêt.
    void toStop(Path p) => p
      ..moveTo(-w * 0.08, h * 0.56)
      ..cubicTo(w * 0.08, h * 1.0, w * 0.22, h * 0.98, w * 0.31, h * 0.74)
      ..cubicTo(w * 0.38, h * 0.54, cardLeft - w * 0.2, h * 0.47, stopPoint.dx, stopPoint.dy);
    final first = Path();
    toStop(first);
    final full = Path();
    toStop(full);
    full.cubicTo(cardLeft + w * 0.12, h * 0.82, w * 0.98, h * 0.78, w * 1.12, h * 0.22);

    final road = _Road(full);
    final stop = first.computeMetrics().first.length / road.length;
    return _WideScene._(road, stop, cardWidth, Offset(cardLeft + cardWidth / 2, h / 2));
  }

  _WideScene._(this.road, this.stop, this.cardWidth, this.cardCenter);

  final _Road road;
  final double stop;
  final double cardWidth;
  final Offset cardCenter;
}

/// Mise en page téléphone : ciel en haut, bordé par la route ondulée ; une
/// petite route descend du ciel et rejoint la grande.
class _NarrowScene {
  factory _NarrowScene(Size size, double y0) {
    final w = size.width;
    void wave(Path p) => p
      ..cubicTo(w * 0.14, y0 + 26, w * 0.24, y0 - 24, w * 0.4, y0 - 2)
      ..cubicTo(w * 0.54, y0 + 18, w * 0.62, y0 - 22, w * 0.75, y0 - 6)
      ..cubicTo(w * 0.87, y0 + 10, w * 0.95, y0 - 4, w + 44, y0 - 2);

    final road = Path()..moveTo(-44, y0 + 4);
    wave(road);
    final sky = Path()
      ..moveTo(-44, -1)
      ..lineTo(-44, y0 + 4);
    wave(sky);
    sky
      ..lineTo(w + 44, -1)
      ..close();

    final main = _Road(road, dash: 10, gap: 9);
    final join = main.at(0.66).pos;
    final branch = Path()
      ..moveTo(w * 0.94, -12)
      ..cubicTo(w * 1.02, y0 * 0.4, w * 0.6, y0 * 0.5, join.dx, join.dy);
    return _NarrowScene._(main, sky, _Road(branch, dash: 8, gap: 10));
  }

  _NarrowScene._(this.road, this.sky, this.branch);

  final _Road road;
  final Path sky;
  final _Road branch;
}

// -------------------------------------------------------------------- Dessin

/// Asphalte : halo, bord, chaussée, lignes de rive et pointillés.
void _paintRoad(Canvas canvas, _Road road, {required double width, double reveal = 1}) {
  final visible = road.visible(reveal);
  Paint stroke(double w, Color c) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = c;

  canvas.drawPath(
    visible,
    stroke(width + 34, StudentColors.cobalt.withValues(alpha: 0.13))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
  );
  canvas.drawPath(visible, stroke(width + 4, StudentColors.asphaltEdge));
  canvas.drawPath(visible, stroke(width, StudentColors.asphalt));
  canvas.drawPath(visible, stroke(width * 0.78, Colors.white.withValues(alpha: 0.14)));
  canvas.drawPath(visible, stroke(width * 0.78 - 2.4, StudentColors.asphalt));
  final dashAlpha = 0.6 * math.pow(reveal, 3).toDouble();
  if (dashAlpha > 0) {
    canvas.drawPath(road.dashes, stroke(math.max(1.6, width * 0.04), Colors.white.withValues(alpha: dashAlpha)));
  }
}

/// Phares quand le car avance, feux de recul quand il recule.
void _paintLights(Canvas canvas, _RoadPoint p, StageFrame f, double busLength) {
  void glow(Offset c, double r, Color color, double alpha) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: alpha * f.busOpacity), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  if (f.reversing) {
    glow(p.pos - p.dir * (busLength * 0.55), busLength * 0.22, Colors.white, 0.35);
  } else {
    glow(p.pos + p.dir * (busLength * 0.85), busLength * 0.55, StudentColors.accentDeep, 0.16);
  }
}

void _halo(Canvas canvas, Offset c, double r, Color color, double alpha) {
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

/// Points lumineux fixes (même tirage à chaque dessin).
void _cityLights(Canvas canvas, Size size, int count) {
  final rnd = math.Random(7);
  final paint = Paint();
  for (var i = 0; i < count; i++) {
    final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
    paint.color = Colors.white.withValues(alpha: 0.04 + rnd.nextDouble() * 0.16);
    canvas.drawCircle(o, 0.6 + rnd.nextDouble() * 1.1, paint);
  }
}

/// Ciel de nuit : halos de couleur et lumières de la ville.
class _SkyPainter extends CustomPainter {
  const _SkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [StudentColors.navy, StudentColors.night, StudentColors.night],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    _halo(canvas, Offset(size.width * 0.12, size.height * 0.18), size.width * 0.42, StudentColors.cobalt, 0.32);
    _halo(canvas, Offset(size.width * 0.78, size.height * 0.5), size.width * 0.34, StudentColors.dusk, 0.55);
    _halo(canvas, Offset(size.width * 0.4, size.height * 1.02), size.width * 0.38, StudentColors.cobalt, 0.18);
    _cityLights(canvas, size, 90);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}

class _WideRoadPainter extends CustomPainter {
  _WideRoadPainter(this.scene, this.frame, this.bus, this.busLength);
  final _WideScene scene;
  final StageFrame frame;
  final _RoadPoint? bus;
  final double busLength;

  @override
  void paint(Canvas canvas, Size size) {
    _paintRoad(canvas, scene.road, width: 66, reveal: frame.reveal);

    // Arrêt du car, au bord de la route.
    if (frame.reveal >= scene.stop) {
      final p = scene.road.at(scene.stop);
      final side = Offset(p.dir.dy, -p.dir.dx);
      final base = p.pos + side * 50;
      final alpha = ((frame.reveal - scene.stop) / (1 - scene.stop)).clamp(0.0, 1.0);
      final lamp = base + const Offset(0, -38);
      canvas.drawLine(
        base,
        base + const Offset(0, -34),
        Paint()
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.5 * alpha),
      );
      _halo(canvas, lamp, 26, StudentColors.sky, 0.5 * alpha);
      canvas.drawCircle(lamp, 7, Paint()..color = Colors.white.withValues(alpha: alpha));
      canvas.drawCircle(
        lamp,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = StudentColors.cobalt.withValues(alpha: alpha),
      );
    }
    final b = bus;
    if (b != null) _paintLights(canvas, b, frame, busLength);
  }

  @override
  bool shouldRepaint(covariant _WideRoadPainter old) => true;
}

class _NarrowPainter extends CustomPainter {
  _NarrowPainter(this.scene, this.frame, this.bus, this.busLength);
  final _NarrowScene scene;
  final StageFrame frame;
  final _RoadPoint? bus;
  final double busLength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipPath(scene.sky);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [StudentColors.dusk, StudentColors.navy, StudentColors.night],
          stops: [0, 0.6, 1],
        ).createShader(rect),
    );
    _halo(canvas, Offset(size.width * 0.1, size.height * 0.05), size.width * 0.6, StudentColors.cobalt, 0.4);
    _halo(canvas, Offset(size.width * 0.95, size.height * 0.55), size.width * 0.5, StudentColors.sky, 0.14);
    _cityLights(canvas, size, 46);

    // Petite route qui descend du ciel, plus large en se rapprochant.
    final m = scene.branch.metric;
    const steps = 36;
    for (var i = 0; i < steps; i++) {
      final a = m.length * i / steps, b = m.length * (i + 1) / steps;
      final k = i / steps;
      canvas.drawPath(
        m.extractPath(a, b + 0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 + 16 * k
          ..color = Color.lerp(StudentColors.navy, StudentColors.asphalt, k)!.withValues(alpha: 0.35 + 0.65 * k),
      );
    }
    canvas.drawPath(
      scene.branch.dashes,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.restore();

    _paintRoad(canvas, scene.road, width: 24, reveal: frame.reveal);
    final b = bus;
    if (b != null) _paintLights(canvas, b, frame, busLength);
  }

  @override
  bool shouldRepaint(covariant _NarrowPainter old) => true;
}
