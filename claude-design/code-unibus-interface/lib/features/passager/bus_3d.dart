import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'student_style.dart';

/// Car 3D sur plateau tournant, habillé des PHOTOS RÉELLES du car.
///
/// Mini moteur 3D : la caisse est une boîte aux proportions du vrai car
/// (12,5 m × 2,55 m × 3,6 m) qui tourne sur 360° autour de l'axe vertical.
/// Chaque face reçoit sa photo redressée (flancs, avant, arrière), plaquée
/// par transformation affine et éclairée selon l'angle. Faces cachées
/// éliminées, toit et climatiseur dessinés.
///
/// Le même car sert pour toutes les lignes ; [bodyColor] ne colore que le
/// halo et le plateau (couleur de la ligne).
///
/// Interactions : rotation automatique lente, lancer au doigt avec inertie,
/// et [yawOffset] (ex. lié au défilement de la page).
class Bus3DView extends StatefulWidget {
  const Bus3DView({
    super.key,
    this.lineLabel = 'UNIBUS',
    this.bodyColor = StudentColors.cobalt,
    this.height = 230,
    this.moving = true,
    this.autoRotate = true,
    this.interactive = true,
    this.yawOffset = 0,
    this.showStage = true,
  });

  /// Marquage utilisé seulement par le car de secours (photos non chargées).
  final String lineLabel;
  final Color bodyColor;
  final double height;

  /// Vrai si le car circule (léger flottement sur le plateau).
  final bool moving;
  final bool autoRotate;
  final bool interactive;

  /// Rotation ajoutée de l'extérieur (radians), ex. défilement.
  final double yawOffset;
  final bool showStage;

  @override
  State<Bus3DView> createState() => _Bus3DViewState();
}

class _Bus3DViewState extends State<Bus3DView> with SingleTickerProviderStateMixin {
  final _pose = _Pose();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    CarTextures.ensureLoaded();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    _pose.time += dt;
    if (!_dragging) {
      _pose.yaw += _pose.velocity * dt;
      _pose.velocity *= math.pow(0.08, dt).toDouble(); // frottement
      if (widget.autoRotate) _pose.yaw += 0.32 * dt;
    }
    _pose.notify();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = SizedBox(
      width: double.infinity,
      height: widget.height,
      child: CustomPaint(
        painter: _CarPainter(
          pose: _pose,
          body: widget.bodyColor,
          label: widget.lineLabel,
          yawOffset: widget.yawOffset,
          showStage: widget.showStage,
          bob: widget.moving,
        ),
      ),
    );
    if (!widget.interactive) return view;
    return Semantics(
      label: 'Car en 3D, faites glisser pour le faire tourner',
      child: GestureDetector(
        onHorizontalDragStart: (_) => _dragging = true,
        onHorizontalDragUpdate: (d) => _pose.yaw += d.delta.dx / 70,
        onHorizontalDragEnd: (d) {
          _dragging = false;
          _pose.velocity = (d.velocity.pixelsPerSecond.dx / 70).clamp(-14.0, 14.0);
        },
        child: view,
      ),
    );
  }
}

/// Petit car réel immobile, orienté selon un cap (marqueur de carte).
class BusStill extends StatefulWidget {
  const BusStill({super.key, required this.heading, this.dim = false, this.size = const Size(64, 46)});

  /// Cap en degrés (0 = nord, sens horaire).
  final double heading;

  /// Position ancienne ou trajet suspendu : car grisé.
  final bool dim;
  final Size size;

  @override
  State<BusStill> createState() => _BusStillState();
}

class _BusStillState extends State<BusStill> {
  @override
  void initState() {
    super.initState();
    CarTextures.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: widget.size,
    painter: _CarPainter(
      // Cap → lacet du moteur (avant du car en +x).
      fixedYaw: -widget.heading * math.pi / 180 - math.pi / 2,
      body: StudentColors.cobalt,
      label: 'UNIBUS',
      showStage: false,
      showShadow: false,
      dim: widget.dim,
      elevation: 0.78,
      fill: 0.98,
    ),
  );
}

/// Photos redressées du car réel, chargées une seule fois pour toute l'app.
class CarTextures {
  CarTextures._(this.leftFrontLeft, this.rightFrontRight, this.front, this.rear);

  /// Flanc gauche (avant du car à gauche de la photo).
  final ui.Image leftFrontLeft;

  /// Flanc droit (avant du car à droite de la photo).
  final ui.Image rightFrontRight;
  final ui.Image front;
  final ui.Image rear;

  static final ready = ValueNotifier<CarTextures?>(null);
  static Future<void>? _loading;

  static void ensureLoaded() {
    _loading ??= _load().catchError((Object e) {
      debugPrint('Photos du car indisponibles : $e');
      _loading = null;
    });
  }

  static Future<void> _load() async {
    Future<ui.Image> img(String name) async {
      final data = await rootBundle.load('assets/cars/$name');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    }

    final r = await Future.wait([
      img('flanc_avant_gauche.webp'),
      img('flanc_avant_droite.webp'),
      img('avant.webp'),
      img('arriere.webp'),
    ]);
    ready.value = CarTextures._(r[0], r[1], r[2], r[3]);
  }
}

/// État d'animation partagé avec le peintre (repeint sans reconstruire).
class _Pose extends ChangeNotifier {
  double yaw = -0.75;
  double velocity = 0;
  double time = 0;
  void notify() => notifyListeners();
}

// ---------------------------------------------------------------------------
// Moteur : repère du car x = longueur (avant en +x), y = largeur (y0 = côté
// droit du car, celui de la porte), z = hauteur.
// ---------------------------------------------------------------------------

typedef _V3 = (double, double, double);

class _CarPainter extends CustomPainter {
  _CarPainter({
    this.pose,
    this.fixedYaw = 0,
    required this.body,
    required this.label,
    this.yawOffset = 0,
    this.showStage = true,
    this.showShadow = true,
    this.bob = false,
    this.dim = false,
    double elevation = 0.42,
    this.fill = 0.88,
  }) : _ce = math.cos(elevation),
       _se = math.sin(elevation),
       super(repaint: Listenable.merge([?pose, CarTextures.ready]));

  final _Pose? pose;
  final double fixedYaw;
  final Color body;
  final String label;
  final double yawOffset;
  final bool showStage;
  final bool showShadow;
  final bool bob;
  final bool dim;

  /// Part de la largeur disponible occupée par le car.
  final double fill;

  // Dimensions du vrai car (mètres). Le bas des faces avant/arrière est le
  // pare-chocs ; les flancs descendent jusqu'au sol (roues).
  static const L = 12.5, W = 2.55, H = 3.6, floor = 0.26;

  final double _ce, _se;
  double _cos = 1, _sin = 0, _s = 1, _cx = 0, _cy = 0;

  /// Rotation (lacet) puis projection à l'écran.
  Offset _p(_V3 v) {
    final (x, y, z) = v;
    final a = x * _cos - y * _sin;
    final b = x * _sin + y * _cos;
    // « −a » : repère direct (droite, haut, vers la caméra) ; sans ce signe
    // l'image serait le reflet du car et les textes seraient inversés.
    return Offset(_cx - a * _s, _cy + (-z * _ce + b * _se) * _s);
  }

  /// Normale après rotation, scalaire avec la direction de la caméra.
  double _facing(_V3 n) {
    final (nx, ny, nz) = n;
    final b = nx * _sin + ny * _cos;
    return b * _se + nz * _ce;
  }

  /// Éclairage : lumière fixe, en haut à gauche de la caméra.
  double _lambert(_V3 n) {
    final (nx, ny, nz) = n;
    final a = nx * _cos - ny * _sin;
    final b = nx * _sin + ny * _cos;
    return (a * 0.45 + b * 0.55 + nz * 0.7).clamp(0.0, 1.0);
  }

  Color _shade(_V3 n, Color base) {
    final k = 0.42 + 0.7 * _lambert(n);
    return k <= 1 ? Color.lerp(const Color(0xFF02060F), base, k)! : Color.lerp(base, Colors.white, k - 1)!;
  }

  /// Filtre d'éclairage appliqué à une photo : assombrit la face à
  /// contre-jour, éclaircit la face exposée, teinte froide de la scène.
  ColorFilter _photoLight(_V3 n) {
    final k = 0.58 + 0.52 * _lambert(n);
    final add = k > 1 ? (k - 1) * 120 : 0.0;
    final m = math.min(k, 1.0);
    if (dim) {
      // Gris bleuté : position ancienne.
      const g = [0.2126, 0.7152, 0.0722];
      final d = m * 0.62;
      return ColorFilter.matrix([
        g[0] * d, g[1] * d, g[2] * d, 0, 18, //
        g[0] * d, g[1] * d, g[2] * d, 0, 24,
        g[0] * d, g[1] * d, g[2] * d, 0, 40,
        0, 0, 0, 1, 0,
      ]);
    }
    return ColorFilter.matrix([
      m * 0.97, 0, 0, 0, add, //
      0, m, 0, 0, add,
      0, 0, m * 1.05, 0, add + 4,
      0, 0, 0, 1, 0,
    ]);
  }

  /// Matrice affine : repère 2D d'une face (u vers la droite du regard,
  /// v vers le bas, en mètres) → écran.
  Float64List _plane(_V3 origin, _V3 uDir) {
    final o = _p(origin);
    final (ox, oy, oz) = origin;
    final (ux, uy, uz) = uDir;
    final u = _p((ox + ux, oy + uy, oz + uz)) - o;
    final v = _p((ox, oy, oz - 1)) - o;
    return Float64List.fromList([u.dx, u.dy, 0, 0, v.dx, v.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]);
  }

  Path _quad(List<_V3> pts) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = _p(pts[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final yaw = (pose?.yaw ?? fixedYaw) + yawOffset;
    _cos = math.cos(yaw);
    _sin = math.sin(yaw);
    final halfDiag = math.sqrt(L * L + W * W) / 2;
    _s = math.min(size.width * fill / (2 * halfDiag), size.height * 0.72 / (H * _ce + 2 * halfDiag * _se));
    if (!showStage) {
      // Marqueur : le car remplit sa boîte.
      _s = math.min(size.width * fill / (2 * halfDiag), size.height * 0.96 / (H * _ce + 2 * halfDiag * _se));
    }
    _cx = size.width / 2;
    _cy = size.height * 0.5 + (H * _ce * _s) / 2 + (showStage ? 0 : halfDiag * _se * _s * 0.05);
    final lift = bob && pose != null ? math.sin(pose!.time * 2.2) * 0.05 : 0.0;

    if (showStage) _stage(canvas, back: true, halfDiag: halfDiag);
    if (showShadow) _shadow(canvas, halfDiag);
    canvas.save();
    canvas.translate(0, -lift * _s);
    final tex = CarTextures.ready.value;
    tex == null ? _drawnBus(canvas) : _photoBus(canvas, tex);
    canvas.restore();
    if (showStage) _stage(canvas, back: false, halfDiag: halfDiag);
  }

  void _shadow(Canvas canvas, double halfDiag) {
    final c = Offset(_cx, _cy);
    final rect = Rect.fromCenter(center: c, width: halfDiag * 2.3 * _s, height: halfDiag * 2.3 * _s * _se);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [body.withValues(alpha: 0.5), body.withValues(alpha: 0)]).createShader(rect),
    );
    // Ombre de contact, orientée comme le car.
    canvas.drawPath(
      _quad([(-L / 2, -W / 2, 0), (L / 2, -W / 2, 0), (L / 2, W / 2, 0), (-L / 2, W / 2, 0)]),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
  }

  /// Plateau de showroom : anneaux lumineux et comète qui en fait le tour.
  void _stage(Canvas canvas, {required bool back, required double halfDiag}) {
    final r = halfDiag * 1.12 * _s;
    final ry = r * _se;
    final c = Offset(_cx, _cy);
    final arc = Rect.fromCenter(center: c, width: 2 * r, height: 2 * ry);
    final start = back ? math.pi : 0.0;
    canvas.drawArc(
      arc,
      start,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: back ? 0.16 : 0.36),
    );
    canvas.drawArc(
      arc.deflate(r * 0.12),
      start,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = body.withValues(alpha: back ? 0.25 : 0.55),
    );
    final t = ((pose?.time ?? 0) * 0.9) % (2 * math.pi);
    final inFront = math.sin(t) > 0;
    if (inFront != back) {
      final p = c + Offset(math.cos(t) * r, math.sin(t) * ry);
      canvas.drawCircle(
        p,
        7,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(p, 2.6, Paint()..color = Colors.white);
    }
  }

  // ------------------------------------------------------------ car réel

  void _photoBus(Canvas canvas, CarTextures t) {
    const x0 = -L / 2, x1 = L / 2, y0 = -W / 2, y1 = W / 2;
    final faces = <(_V3, ui.Image, Float64List Function(), double, double)>[
      // Flanc droit (porte) : vu de l'extérieur, avant du car à droite.
      ((0, -1, 0), t.rightFrontRight, () => _plane((x0, y0, H), (1, 0, 0)), L, H),
      // Flanc gauche : avant du car à gauche.
      ((0, 1, 0), t.leftFrontLeft, () => _plane((x1, y1, H), (-1, 0, 0)), L, H),
      ((1, 0, 0), t.front, () => _plane((x1, y0, H), (0, 1, 0)), W, H - floor),
      ((-1, 0, 0), t.rear, () => _plane((x0, y1, H), (0, -1, 0)), W, H - floor),
    ];

    for (final (n, img, plane, w, h) in faces) {
      if (_facing(n) <= 0.002) continue; // face cachée
      canvas.save();
      canvas.transform(plane());
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..isAntiAlias = true
          ..colorFilter = _photoLight(n),
      );
      canvas.restore();
    }

    // Toit beige, légèrement bombé (reflet), avec climatiseur.
    const inset = 0.06;
    final roof = _quad([
      (x0 + 0.25, y0 + inset, H),
      (x1 - 0.35, y0 + inset, H),
      (x1 - 0.35, y1 - inset, H),
      (x0 + 0.25, y1 - inset, H),
    ]);
    final roofBase = dim ? const Color(0xFF7D8597) : const Color(0xFFD9D2C2);
    canvas.drawPath(roof, Paint()..color = _shade((0, 0, 1), roofBase));
    // Climatiseur : bloc blanc au centre du toit, et sa face visible.
    const ax0 = -1.2, ax1 = 2.2, ay = 0.95, ah = 0.22;
    for (final (n, pts) in <(_V3, List<_V3>)>[
      ((0, -1, 0), [(ax0, -ay, H), (ax1, -ay, H), (ax1, -ay, H + ah), (ax0, -ay, H + ah)]),
      ((0, 1, 0), [(ax1, ay, H), (ax0, ay, H), (ax0, ay, H + ah), (ax1, ay, H + ah)]),
      ((1, 0, 0), [(ax1, -ay, H), (ax1, ay, H), (ax1, ay, H + ah), (ax1, -ay, H + ah)]),
      ((-1, 0, 0), [(ax0, ay, H), (ax0, -ay, H), (ax0, -ay, H + ah), (ax0, ay, H + ah)]),
    ]) {
      if (_facing(n) <= 0) continue;
      canvas.drawPath(_quad(pts), Paint()..color = _shade(n, const Color(0xFFE9E6DF)));
    }
    canvas.drawPath(
      _quad([(ax0, -ay, H + ah), (ax1, -ay, H + ah), (ax1, ay, H + ah), (ax0, ay, H + ah)]),
      Paint()..color = _shade((0, 0, 1), dim ? const Color(0xFF9AA2B3) : const Color(0xFFF4F2EC)),
    );
    // Trappes de toit.
    for (final hx in [-4.2, 4.0]) {
      canvas.drawPath(
        _quad([(hx, -0.45, H), (hx + 0.8, -0.45, H), (hx + 0.8, 0.45, H), (hx, 0.45, H)]),
        Paint()..color = Colors.black.withValues(alpha: 0.12),
      );
    }
    // Liseré lumineux du toit (détache le car du fond nuit).
    canvas.drawPath(
      roof,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.28),
    );
  }

  // ------------------------------------------- car dessiné (secours)

  static const _glass = Color(0xFF071022);

  void _drawnBus(Canvas canvas) {
    const x0 = -L / 2, x1 = L / 2, y0 = -W / 2, y1 = W / 2;
    final faces = <(_V3, List<_V3>, void Function())>[
      (
        (0, -1, 0),
        [(x0, y0, floor), (x1, y0, floor), (x1, y0, H), (x0, y0, H)],
        () => _sideDecals(canvas, _plane((x0, y0, H), (1, 0, 0)), frontAtRight: true),
      ),
      (
        (0, 1, 0),
        [(x1, y1, floor), (x0, y1, floor), (x0, y1, H), (x1, y1, H)],
        () => _sideDecals(canvas, _plane((x1, y1, H), (-1, 0, 0)), frontAtRight: false),
      ),
      ((1, 0, 0), [(x1, y0, floor), (x1, y1, floor), (x1, y1, H), (x1, y0, H)], () {}),
      ((-1, 0, 0), [(x0, y1, floor), (x0, y0, floor), (x0, y0, H), (x0, y1, H)], () {}),
    ];
    for (final (n, pts, decals) in faces) {
      if (_facing(n) <= 0) continue;
      canvas.drawPath(_quad(pts), Paint()..color = _shade(n, body));
      decals();
    }
    canvas.drawPath(
      _quad([(x0, y0, H), (x1, y0, H), (x1, y1, H), (x0, y1, H)]),
      Paint()..color = _shade((0, 0, 1), body),
    );
  }

  void _sideDecals(Canvas canvas, Float64List m, {required bool frontAtRight}) {
    double fx(double x, double w) => frontAtRight ? x : L - x - w;
    canvas.save();
    canvas.transform(m);
    for (var i = 0; i < 6; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(fx(0.6 + i * 1.75, 1.5), 0.3, 1.5, 1.3), const Radius.circular(0.18)),
        Paint()..color = _glass,
      );
    }
    _text(canvas, label, Offset(frontAtRight ? 3.4 : 4.6, 2.0), 0.5, Colors.white, FontWeight.w900);
    canvas.restore();
  }

  /// Texte composé en grand puis réduit : une police de moins d'un pixel
  /// est mal rendue.
  void _text(Canvas canvas, String text, Offset at, double size, Color color, FontWeight weight) {
    const k = 40.0;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size * k, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1 / k);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CarPainter old) =>
      old.body != body ||
      old.label != label ||
      old.yawOffset != yawOffset ||
      old.fixedYaw != fixedYaw ||
      old.showStage != showStage ||
      old.dim != dim;
}
