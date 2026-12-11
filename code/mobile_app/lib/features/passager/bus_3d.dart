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
/// Faces du car proposées en vues rapides (Avant / Droit / Arrière / Gauche).
/// [degrees] : angle affiché, 0° = l'avant face à l'étudiant, 90° = flanc
/// droit (côté porte), 180° = arrière, 270° = flanc gauche.
enum BusFace {
  front('Avant', 'Avant', 0),
  right('Droit', 'Flanc droit', 90),
  rear('Arrière', 'Arrière', 180),
  left('Gauche', 'Flanc gauche', 270);

  const BusFace(this.short, this.label, this.degrees);
  final String short;
  final String label;
  final double degrees;

  /// Décalage des vues rapides : un trois-quarts lit mieux le volume qu'une
  /// face plate.
  static const viewOffset = 35.0;

  static BusFace nearest(double degrees) {
    final d = (degrees - viewOffset) % 360;
    return values.reduce((a, b) => _gap(d, a.degrees) <= _gap(d, b.degrees) ? a : b);
  }

  static double _gap(double a, double b) {
    final g = (a - b).abs() % 360;
    return g > 180 ? 360 - g : g;
  }
}

/// Pilote du car 3D : angle courant (pour l'afficher) et vues rapides.
class Bus3DController extends ChangeNotifier {
  double _degrees = 0;
  double get degrees => _degrees;
  BusFace get face => BusFace.nearest(_degrees);

  void Function(double degrees)? _snap;

  /// Tourne le car en douceur vers [face] (vue de trois-quarts).
  void snapTo(BusFace face) => _snap?.call(face.degrees + BusFace.viewOffset);

  void _report(double degrees) {
    final d = degrees % 360;
    if ((d - _degrees).abs() >= 1) {
      _degrees = d;
      notifyListeners();
    }
  }
}

class Bus3DView extends StatefulWidget {
  const Bus3DView({
    this.controller,
    this.dim = false,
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

  /// Angle affiché et vues rapides (facultatif).
  final Bus3DController? controller;

  /// Aucun car en service : car grisé.
  final bool dim;

  @override
  State<Bus3DView> createState() => _Bus3DViewState();
}

class _Bus3DViewState extends State<Bus3DView> with SingleTickerProviderStateMixin {
  final _pose = _Pose();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _dragging = false;

  /// Vue rapide demandée (lacet cible) et pause de la rotation automatique.
  double? _target;
  double _holdAuto = 0;

  @override
  void initState() {
    super.initState();
    CarTextures.ensureLoaded();
    widget.controller?._snap = _snapTo;
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(Bus3DView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._snap = null;
      widget.controller?._snap = _snapTo;
    }
  }

  // Angle affiché (degrés) = lacet total − 90° : voir BusFace.
  double _displayDegrees() => ((_pose.yaw + widget.yawOffset) * 180 / math.pi - 90) % 360;

  void _snapTo(double degrees) {
    final wanted = (degrees + 90) * math.pi / 180 - widget.yawOffset;
    // Chemin le plus court autour du cercle.
    var delta = (wanted - _pose.yaw) % (2 * math.pi);
    if (delta > math.pi) delta -= 2 * math.pi;
    _target = _pose.yaw + delta;
    _pose.velocity = 0;
    _holdAuto = 5;
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    _pose.time += dt;
    if (_holdAuto > 0) _holdAuto -= dt;
    if (_dragging) {
      _target = null;
    } else if (_target != null) {
      // Approche douce vers la vue demandée.
      final gap = _target! - _pose.yaw;
      _pose.yaw += gap * math.min(1.0, dt * 6);
      if (gap.abs() < 0.002) _target = null;
    } else {
      _pose.yaw += _pose.velocity * dt;
      _pose.velocity *= math.pow(0.08, dt).toDouble(); // frottement
      if (widget.autoRotate && _holdAuto <= 0) _pose.yaw += 0.32 * dt;
    }
    widget.controller?._report(_displayDegrees());
    _pose.notify();
  }

  @override
  void dispose() {
    widget.controller?._snap = null;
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
          dim: widget.dim,
        ),
      ),
    );
    if (!widget.interactive) return view;
    return Semantics(
      label: 'Car en 3D, faites glisser pour le faire tourner',
      child: GestureDetector(
        onHorizontalDragStart: (_) {
          _dragging = true;
          _holdAuto = 5;
        },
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
      detailed: false,
      fill: 0.98,
    ),
  );
}

/// Photos redressées du car réel, chargées une seule fois pour toute l'app.
class CarTextures {
  CarTextures._(this.leftFrontLeft, this.rightFrontRight, this.front, this.rear)
    : _shaders = {
        for (final (t, img) in [
          (_Tex.left, leftFrontLeft),
          (_Tex.right, rightFrontRight),
          (_Tex.front, front),
          (_Tex.rear, rear),
        ])
          t: ImageShader(
            img,
            TileMode.clamp,
            TileMode.clamp,
            Matrix4.identity().storage,
            filterQuality: FilterQuality.medium,
          ),
      };

  /// Flanc gauche (avant du car à gauche de la photo).
  final ui.Image leftFrontLeft;

  /// Flanc droit (avant du car à droite de la photo).
  final ui.Image rightFrontRight;
  final ui.Image front;
  final ui.Image rear;
  final Map<_Tex, ImageShader> _shaders;

  ui.Image _image(_Tex t) => switch (t) {
    _Tex.left => leftFrontLeft,
    _Tex.right => rightFrontRight,
    _Tex.front => front,
    _Tex.rear => rear,
  };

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
// Moteur 3D : repère du car x = longueur (avant en +x), y = largeur (y < 0 =
// côté droit du car, celui de la porte), z = hauteur (0 = sol).
//
// Le car est un vrai maillage (et non plus une boîte de quatre photos) :
// caisse aux coins arrondis, pare-brise incliné, bord du toit arrondi, roues
// en volume, rétroviseurs « antennes ». Les photos sont plaquées triangle par
// triangle sur la forme, puis éclairées sommet par sommet (diffus, reflet
// spéculaire qui glisse quand le car tourne, liseré à la couleur de la
// ligne). Perspective réelle ; faces tournées vers l'arrière éliminées.
// ---------------------------------------------------------------------------

typedef _V3 = (double, double, double);

/// Photo plaquée sur une partie du maillage.
enum _Tex { right, left, front, rear }

// Dimensions du vrai car (mètres).
const _len = 12.5, _wid = 2.55, _hgt = 3.6, _floor = 0.26;

const _cream = BusLiveryColors.cream;

_V3 _sub(_V3 a, _V3 b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
_V3 _cross(_V3 a, _V3 b) => (a.$2 * b.$3 - a.$3 * b.$2, a.$3 * b.$1 - a.$1 * b.$3, a.$1 * b.$2 - a.$2 * b.$1);

/// Morceau de maillage : sommets (position, normale, coordonnées de texture
/// de 0 à 1) et triangles. [tex] nul : couleur unie [color].
class _Part {
  _Part({this.tex, this.color = _cream, this.shine = 0.45, this.gloss = 30, this.rim = 1});

  final _Tex? tex;
  final Color color;

  /// Force et finesse du reflet spéculaire ; [rim] : liseré de contour.
  final double shine, gloss, rim;

  final _p = <double>[], _n = <double>[], _uv = <double>[], _t = <int>[];

  int add(_V3 p, _V3 n, [double u = 0, double v = 0]) {
    var (nx, ny, nz) = n;
    final l = math.sqrt(nx * nx + ny * ny + nz * nz);
    if (l > 0) {
      nx /= l;
      ny /= l;
      nz /= l;
    }
    _p.addAll([p.$1, p.$2, p.$3]);
    _n.addAll([nx, ny, nz]);
    _uv.addAll([u, v]);
    return _p.length ~/ 3 - 1;
  }

  /// Triangle orienté vers l'extérieur (d'après les normales des sommets),
  /// quel que soit l'ordre donné.
  void tri(int a, int b, int c) {
    double at(int i, int k) => _p[3 * i + k];
    final e1 = (at(b, 0) - at(a, 0), at(b, 1) - at(a, 1), at(b, 2) - at(a, 2));
    final e2 = (at(c, 0) - at(a, 0), at(c, 1) - at(a, 1), at(c, 2) - at(a, 2));
    final g = _cross(e1, e2);
    var dot = 0.0;
    for (final i in [a, b, c]) {
      dot += g.$1 * _n[3 * i] + g.$2 * _n[3 * i + 1] + g.$3 * _n[3 * i + 2];
    }
    _t.addAll(dot >= 0 ? [a, b, c] : [a, c, b]);
  }

  void quad(int a, int b, int c, int d) {
    tri(a, b, c);
    tri(a, c, d);
  }

  late final Float64List pos = Float64List.fromList(_p);
  late final Float64List nrm = Float64List.fromList(_n);
  late final Uint16List tris = Uint16List.fromList(_t);

  /// Par triangle : normale géométrique (x, y, z) puis centre (x, y, z).
  /// Sert à éliminer exactement les faces tournées vers l'arrière.
  late final Float64List faces = () {
    final f = Float64List(_t.length * 2);
    for (var t = 0, o = 0; t < _t.length; t += 3, o += 6) {
      final a = _t[t] * 3, b = _t[t + 1] * 3, c = _t[t + 2] * 3;
      final g = _cross(
        (_p[b] - _p[a], _p[b + 1] - _p[a + 1], _p[b + 2] - _p[a + 2]),
        (_p[c] - _p[a], _p[c + 1] - _p[a + 1], _p[c + 2] - _p[a + 2]),
      );
      f
        ..[o] = g.$1
        ..[o + 1] = g.$2
        ..[o + 2] = g.$3
        ..[o + 3] = (_p[a] + _p[b] + _p[c]) / 3
        ..[o + 4] = (_p[a + 1] + _p[b + 1] + _p[c + 1]) / 3
        ..[o + 5] = (_p[a + 2] + _p[b + 2] + _p[c + 2]) / 3;
    }
    return f;
  }();
  int get length => pos.length ~/ 3;

  ui.Image? _uvImage;
  Float32List? _uvPx;

  /// Coordonnées de texture en pixels de [img].
  Float32List uvFor(ui.Image img) {
    if (_uvImage != img) {
      final w = img.width.toDouble(), h = img.height.toDouble();
      _uvPx = Float32List(_uv.length);
      for (var i = 0; i < _uv.length; i += 2) {
        _uvPx![i] = _uv[i] * (w - 1);
        _uvPx![i + 1] = _uv[i + 1] * (h - 1);
      }
      _uvImage = img;
    }
    return _uvPx!;
  }
}

/// Une roue : bande de roulement (caoutchouc) et flanc (jante de la photo).
class _Wheel {
  _Wheel(this.side, this.tread, this.disk);

  /// −1 : côté droit (porte), +1 : côté gauche.
  final double side;
  final _Part tread, disk;
}

/// Rétroviseur « antenne » : bras courbé et boîtier.
class _Mirror {
  _Mirror(this.arm, this.head);
  final List<_V3> arm;
  final _Part head;
}

/// Maillage du car, construit une fois (version fine pour l'accueil, légère
/// pour les marqueurs de carte).
class _BusModel {
  _BusModel(bool hi) {
    _buildBody(hi);
    _buildRoofTop(hi);
    _buildWheels(hi);
    _buildMirrors();
  }

  static final _cache = <bool, _BusModel>{};
  static _BusModel of({required bool detailed}) => _cache[detailed] ??= _BusModel(detailed);

  /// Caisse convexe (4 photos + toit) : l'élimination des faces arrière suffit.
  final body = <_Part>[];

  /// Au-dessus du toit (trappes, climatiseur) : jamais cachés par la caisse.
  final roofTop = <_Part>[];
  final wheels = <_Wheel>[];
  final mirrors = <_Mirror>[];

  // Rayon des coins (vue de dessus), du bord du toit, recul du haut du
  // pare-brise, hauteur du bas du pare-brise.
  static const _rc = 0.34, _rr = 0.3, _rake = 0.42, _wsBase = 1.36;

  static double _rakeAt(double z) =>
      z <= _wsBase ? 0 : _rake * math.pow((z - _wsBase) / (_hgt - _wsBase), 1.35).toDouble();

  /// Contour d'une tranche horizontale (sens trigonométrique vu de dessus),
  /// avec la photo de chaque segment. Même nombre de points à chaque hauteur.
  static (List<(double, double)>, List<_Tex>) _ring(
    double xr,
    double xf,
    double hw,
    double rc,
    int ns,
    int nf,
    int nc,
  ) {
    final pts = <(double, double)>[];
    final groups = <_Tex>[];
    void line(double x0, double y0, double x1, double y1, int n, _Tex g) {
      for (var i = 0; i < n; i++) {
        final t = i / n;
        pts.add((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t));
        groups.add(g);
      }
    }

    void arc(double cx, double cy, double a0, double a1, _Tex g0, _Tex g1) {
      for (var i = 0; i < nc; i++) {
        final a = a0 + (a1 - a0) * i / nc;
        pts.add((cx + rc * math.cos(a), cy + rc * math.sin(a)));
        groups.add(i < nc / 2 ? g0 : g1);
      }
    }

    const p = math.pi;
    line(xr + rc, -hw, xf - rc, -hw, ns, _Tex.right);
    arc(xf - rc, -hw + rc, -p / 2, 0, _Tex.right, _Tex.front);
    line(xf, -hw + rc, xf, hw - rc, nf, _Tex.front);
    arc(xf - rc, hw - rc, 0, p / 2, _Tex.front, _Tex.left);
    line(xf - rc, hw, xr + rc, hw, ns, _Tex.left);
    arc(xr + rc, hw - rc, p / 2, p, _Tex.left, _Tex.rear);
    line(xr, hw - rc, xr, -hw + rc, nf, _Tex.rear);
    arc(xr + rc, -hw + rc, p, 3 * p / 2, _Tex.rear, _Tex.right);
    return (pts, groups);
  }

  void _buildBody(bool hi) {
    final crown = hi ? 6 : 3;
    final levels = <(double, double)>[
      for (final z in hi ? [_floor, 0.55, 0.9, 1.2, _wsBase, 1.75, 2.15, 2.55, 2.95] : [_floor, 0.8, _wsBase, 2.3])
        (z, 0.0),
      for (var k = 0; k <= crown; k++)
        (_hgt - _rr + _rr * math.sin(k / crown * math.pi / 2), _rr * (1 - math.cos(k / crown * math.pi / 2))),
    ];
    final rings = <List<_V3>>[];
    final bounds = <(double, double, double)>[];
    var groups = const <_Tex>[];
    for (final (z, ins) in levels) {
      final xf = _len / 2 - _rakeAt(z) - ins, xr = -_len / 2 + ins, hw = _wid / 2 - ins;
      final (pts, g) = _ring(xr, xf, hw, math.min(_rc, hw - 0.05), hi ? 28 : 10, hi ? 8 : 3, hi ? 6 : 2);
      rings.add([for (final (x, y) in pts) (x, y, z)]);
      bounds.add((xr, xf, hw));
      groups = g;
    }
    final n = rings.first.length, m = rings.length;

    _V3 normal(int k, int i) {
      final t = _sub(rings[k][(i + 1) % n], rings[k][(i - 1 + n) % n]);
      final u = _sub(rings[math.min(k + 1, m - 1)][i], rings[math.max(k - 1, 0)][i]);
      return _cross(t, u);
    }

    final parts = {for (final t in _Tex.values) t: _Part(tex: t, shine: 0.28, gloss: 44, rim: 0.7)};
    final ids = {for (final t in _Tex.values) t: <int, int>{}};
    int vtx(_Tex t, int k, int i) => ids[t]!.putIfAbsent(k * 4096 + i, () {
      final p = rings[k][i];
      final (x, y, z) = p;
      final (xr, xf, hw) = bounds[k];
      final (u, v) = switch (t) {
        _Tex.right => ((x - xr) / (xf - xr), (_hgt - z) / _hgt),
        _Tex.left => ((xf - x) / (xf - xr), (_hgt - z) / _hgt),
        _Tex.front => ((y + hw) / (2 * hw), (_hgt - z) / (_hgt - _floor)),
        _Tex.rear => ((hw - y) / (2 * hw), (_hgt - z) / (_hgt - _floor)),
      };
      return parts[t]!.add(p, normal(k, i), u.clamp(0.0, 1.0), v.clamp(0.0, 1.0));
    });

    for (var k = 0; k < m - 1; k++) {
      for (var j = 0; j < n; j++) {
        final t = groups[j], j2 = (j + 1) % n;
        parts[t]!.quad(vtx(t, k, j), vtx(t, k, j2), vtx(t, k + 1, j2), vtx(t, k + 1, j));
      }
    }
    body.addAll(parts.values);

    // Toit : plat au centre, raccordé par le bord arrondi ci-dessus.
    final roof = _Part(color: BusLiveryColors.roof, shine: 0.18, gloss: 22, rim: 0.5);
    final top = rings.last;
    final cx = top.fold(0.0, (s, p) => s + p.$1) / n;
    final c = roof.add((cx, 0, _hgt), (0, 0, 1));
    final ring = [for (final p in top) roof.add(p, (0, 0, 1))];
    for (var j = 0; j < n; j++) {
      roof.tri(c, ring[j], ring[(j + 1) % n]);
    }
    body.add(roof);
  }

  void _buildRoofTop(bool hi) {
    // Trappes de toit, légèrement en creux (teinte plus sombre).
    final hatches = _Part(color: BusLiveryColors.hatches, shine: 0.2, gloss: 12, rim: 0);
    for (final hx in [-4.6, 3.0]) {
      const z = _hgt + 0.004;
      hatches.quad(
        hatches.add((hx, -0.42, z), (0, 0, 1)),
        hatches.add((hx + 0.8, -0.42, z), (0, 0, 1)),
        hatches.add((hx + 0.8, 0.42, z), (0, 0, 1)),
        hatches.add((hx, 0.42, z), (0, 0, 1)),
      );
    }
    roofTop.add(hatches);

    // Climatiseur : bloc arrondi au centre du toit.
    final ac = _Part(color: BusLiveryColors.airCon, shine: 0.3, gloss: 30, rim: 0.4);
    final levels = [(_hgt - 0.01, 0.0), (_hgt + 0.17, 0.0), (_hgt + 0.23, 0.04), (_hgt + 0.25, 0.1)];
    final rings = <List<_V3>>[];
    for (final (z, ins) in levels) {
      final (pts, _) = _ring(-1.7 + ins, 1.9 - ins, 0.86 - ins, 0.3, hi ? 6 : 2, hi ? 3 : 1, hi ? 4 : 2);
      rings.add([for (final (x, y) in pts) (x, y, z)]);
    }
    final n = rings.first.length;
    final idx = <List<int>>[];
    for (var k = 0; k < rings.length; k++) {
      idx.add([
        for (var i = 0; i < n; i++)
          ac.add(
            rings[k][i],
            _cross(
              _sub(rings[k][(i + 1) % n], rings[k][(i - 1 + n) % n]),
              _sub(rings[math.min(k + 1, rings.length - 1)][i], rings[math.max(k - 1, 0)][i]),
            ),
          ),
      ]);
    }
    for (var k = 0; k < rings.length - 1; k++) {
      for (var j = 0; j < n; j++) {
        ac.quad(idx[k][j], idx[k][(j + 1) % n], idx[k + 1][(j + 1) % n], idx[k + 1][j]);
      }
    }
    final c = ac.add((0.1, 0, _hgt + 0.25), (0, 0, 1));
    final top = [for (final p in rings.last) ac.add(p, (0, 0, 1))];
    for (var j = 0; j < n; j++) {
      ac.tri(c, top[j], top[(j + 1) % n]);
    }
    roofTop.add(ac);
  }

  void _buildWheels(bool hi) {
    // Centres des roues sur les photos des flancs (pixels, photo 1400 × 400),
    // rayon 56 px ≈ 0,5 m : la jante photographiée habille la roue en volume.
    const r = 0.5, z0 = 0.5, rPx = 56.0, cyPx = 345.0;
    final n = hi ? 28 : 12;
    for (final side in [-1.0, 1.0]) {
      final tex = side < 0 ? _Tex.right : _Tex.left;
      for (final frontAxle in [true, false]) {
        // Photo du flanc droit : avant à droite ; flanc gauche : avant à gauche.
        final cxPx = side < 0 ? (frontAxle ? 1117.0 : 385.0) : (frontAxle ? 283.0 : 1015.0);
        final x = side < 0 ? -_len / 2 + cxPx / 1400 * _len : _len / 2 - cxPx / 1400 * _len;
        final yOut = side * (_wid / 2 + 0.012), yIn = side * (_wid / 2 - 0.2);
        final tread = _Part(color: BusLiveryColors.tyre, shine: 0.25, gloss: 10, rim: 0.2);
        final disk = _Part(tex: tex, shine: 0.7, gloss: 40, rim: 0.3);
        final outer = <int>[], inner = <int>[], face = <int>[];
        final center = disk.add((x, yOut, z0), (0, side, 0), cxPx / 1400, cyPx / 400);
        for (var i = 0; i < n; i++) {
          final a = 2 * math.pi * i / n;
          final ca = math.cos(a), sa = math.sin(a);
          final px = x + r * ca, pz = z0 + r * sa;
          outer.add(tread.add((px, yOut, pz), (ca, 0, sa)));
          inner.add(tread.add((px, yIn, pz), (ca, 0, sa)));
          // u suit x sur le flanc droit, l'inverse sur le flanc gauche.
          final u = (cxPx + (side < 0 ? rPx : -rPx) * ca) / 1400;
          face.add(disk.add((px, yOut, pz), (0, side, 0), u, (cyPx - rPx * sa) / 400));
        }
        for (var i = 0; i < n; i++) {
          final i2 = (i + 1) % n;
          tread.quad(outer[i], outer[i2], inner[i2], inner[i]);
          disk.tri(center, face[i], face[i2]);
        }
        wheels.add(_Wheel(side, tread, disk));
      }
    }
  }

  void _buildMirrors() {
    for (final s in [-1.0, 1.0]) {
      final head = _Part(color: BusLiveryColors.headlight, shine: 0.8, gloss: 40, rim: 0.8);
      const cx = _len / 2 + 0.42, cz = 2.3, dx = 0.06, dy = 0.17, dz = 0.3;
      final cy = s * (_wid / 2 + 0.16);
      final faces = <(_V3, List<_V3>)>[
        (
          (1, 0, 0),
          [
            (cx + dx, cy - dy, cz - dz),
            (cx + dx, cy + dy, cz - dz),
            (cx + dx, cy + dy, cz + dz),
            (cx + dx, cy - dy, cz + dz),
          ],
        ),
        (
          (-1, 0, 0),
          [
            (cx - dx, cy + dy, cz - dz),
            (cx - dx, cy - dy, cz - dz),
            (cx - dx, cy - dy, cz + dz),
            (cx - dx, cy + dy, cz + dz),
          ],
        ),
        (
          (0, 1, 0),
          [
            (cx + dx, cy + dy, cz - dz),
            (cx - dx, cy + dy, cz - dz),
            (cx - dx, cy + dy, cz + dz),
            (cx + dx, cy + dy, cz + dz),
          ],
        ),
        (
          (0, -1, 0),
          [
            (cx - dx, cy - dy, cz - dz),
            (cx + dx, cy - dy, cz - dz),
            (cx + dx, cy - dy, cz + dz),
            (cx - dx, cy - dy, cz + dz),
          ],
        ),
        (
          (0, 0, 1),
          [
            (cx - dx, cy - dy, cz + dz),
            (cx + dx, cy - dy, cz + dz),
            (cx + dx, cy + dy, cz + dz),
            (cx - dx, cy + dy, cz + dz),
          ],
        ),
        (
          (0, 0, -1),
          [
            (cx - dx, cy + dy, cz - dz),
            (cx + dx, cy + dy, cz - dz),
            (cx + dx, cy - dy, cz - dz),
            (cx - dx, cy - dy, cz - dz),
          ],
        ),
      ];
      for (final (nrm, pts) in faces) {
        final ids = [for (final p in pts) head.add(p, nrm)];
        head.quad(ids[0], ids[1], ids[2], ids[3]);
      }
      mirrors.add(
        _Mirror([
          (_len / 2 - 0.5, s * (_wid / 2 - 0.12), _hgt - 0.12),
          (_len / 2 - 0.05, s * (_wid / 2 + 0.02), 3.18),
          (_len / 2 + 0.3, s * (_wid / 2 + 0.12), 2.85),
          (cx - 0.02, cy, cz + dz - 0.02),
        ], head),
      );
    }
  }
}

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
    this.detailed = true,
    double elevation = 0.42,
    this.fill = 0.88,
  }) : _ce = math.cos(elevation),
       _se = math.sin(elevation),
       super(repaint: Listenable.merge([?pose, CarTextures.ready]));

  final _Pose? pose;
  final double fixedYaw;
  final Color body;

  /// Gardé pour la compatibilité (le car réel porte son propre marquage).
  final String label;
  final double yawOffset;
  final bool showStage;
  final bool showShadow;
  final bool bob;
  final bool dim;

  /// Maillage fin (accueil) ou léger (marqueurs de carte).
  final bool detailed;

  /// Part de la largeur disponible occupée par le car.
  final double fill;

  /// Distance de la caméra (mètres) : perspective marquée mais naturelle.
  static const _dist = 30.0;

  final double _ce, _se;
  double _cos = 1, _sin = 0, _s = 1, _cx = 0, _cy = 0;

  /// Caméra dans le repère du car (pour éliminer les faces arrière).
  _V3 _cam = (0, 0, 0);

  // Lumière principale (haut gauche de la caméra) et demi-vecteur du reflet,
  // dans le repère tourné (a, b, z).
  static const _lx = 0.4566, _ly = 0.5581, _lz = 0.7103;
  double _hx = 0, _hy = 0, _hz = 1;

  static const _grey = ColorFilter.matrix([
    0.13, 0.45, 0.05, 0, 14, //
    0.13, 0.45, 0.05, 0, 20,
    0.13, 0.45, 0.05, 0, 34,
    0, 0, 0, 1, 0,
  ]);

  /// Rotation (lacet), perspective puis projection à l'écran.
  Offset _p(_V3 v) {
    final (x, y, z) = v;
    final a = x * _cos - y * _sin;
    final b = x * _sin + y * _cos;
    final f = _dist / (_dist - (b * _ce + z * _se));
    // « −a » : repère direct (droite, haut, vers la caméra) ; sans ce signe
    // l'image serait le reflet du car et les textes seraient inversés.
    return Offset(_cx - a * _s * f, _cy + (-z * _ce + b * _se) * _s * f);
  }

  /// Point du sol dans le repère tourné (plateau, anneaux).
  Offset _ground(double a, double b) {
    final f = _dist / (_dist - b * _ce);
    return Offset(_cx - a * _s * f, _cy + b * _se * _s * f);
  }

  /// Vrai si la face de normale [n] passant par [p] regarde la caméra.
  bool _sees(_V3 p, _V3 n) {
    final (cx, cy, cz) = _cam;
    return (cx - p.$1) * n.$1 + (cy - p.$2) * n.$2 + (cz - p.$3) * n.$3 > 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final yaw = (pose?.yaw ?? fixedYaw) + yawOffset;
    _cos = math.cos(yaw);
    _sin = math.sin(yaw);
    // Caméra vers (0, cos e, sin e) dans le repère tourné : élévation e.
    _cam = (_dist * _ce * _sin, _dist * _ce * _cos, _dist * _se);
    final hx = _lx, hy = _ly + _ce, hz = _lz + _se;
    final hl = math.sqrt(hx * hx + hy * hy + hz * hz);
    _hx = hx / hl;
    _hy = hy / hl;
    _hz = hz / hl;

    final halfDiag = math.sqrt(_len * _len + _wid * _wid) / 2;
    // La perspective grossit l'avant du car : marge de 14 %.
    final room = showStage ? 0.72 : 0.96;
    _s = math.min(size.width * fill / (2 * halfDiag), size.height * room / (_hgt * _ce + 2 * halfDiag * _se)) / 1.14;
    _cx = size.width / 2;
    _cy = size.height * 0.5 + (_hgt * _ce * _s) / 2 + (showStage ? 0 : halfDiag * _se * _s * 0.05);
    final lift = bob && pose != null ? math.sin(pose!.time * 2.2) * 0.05 : 0.0;
    final model = _BusModel.of(detailed: detailed);
    final tex = CarTextures.ready.value;

    if (showStage) _stage(canvas, back: true, halfDiag: halfDiag);
    if (showShadow) _shadow(canvas, halfDiag, model);
    if (showStage) _reflection(canvas, size, model, tex);

    canvas.save();
    canvas.translate(0, -lift * _s);
    // Rétroviseurs dessinés seulement quand l'avant est visible : vus de
    // l'arrière, ils seraient cachés par la caisse (sinon ils « dépassent »).
    final frontSeen = _sees((_len / 2, 0, 2), (1, 0, 0));
    for (final part in model.body) {
      _draw(canvas, part, tex);
    }
    for (final part in model.roofTop) {
      _draw(canvas, part, tex);
    }
    for (final w in model.wheels) {
      if (!_sees((0, w.side * _wid / 2, 0.5), (0, w.side, 0))) continue;
      _draw(canvas, w.tread, tex);
      _draw(canvas, w.disk, tex);
    }
    if (frontSeen) _mirrors(canvas, model);
    if (showStage && !dim) _lamps(canvas);
    canvas.restore();

    if (showStage) _stage(canvas, back: false, halfDiag: halfDiag);
  }

  /// Dessine un morceau du maillage : photo (ou couleur) éclairée, puis
  /// reflet spéculaire et liseré ajoutés par-dessus.
  void _draw(Canvas canvas, _Part part, CarTextures? tex, {bool mirrored = false}) {
    final nv = part.length;
    final pos = part.pos, nrm = part.nrm, tris = part.tris, faces = part.faces;
    final zs = mirrored ? -1.0 : 1.0;

    // Triangles visibles : normale géométrique tournée vers la caméra.
    final (camX, camY, camZ) = _cam;
    final visible = <int>[];
    for (var t = 0, o = 0; t < tris.length; t += 3, o += 6) {
      final nx = faces[o], ny = faces[o + 1], nz = faces[o + 2] * zs;
      final px = faces[o + 3], py = faces[o + 4], pz = faces[o + 5] * zs;
      if ((camX - px) * nx + (camY - py) * ny + (camZ - pz) * nz > 1e-9) {
        visible.addAll([tris[t], tris[t + 1], tris[t + 2]]);
      }
    }
    if (visible.isEmpty) return;

    final xy = Float32List(nv * 2);
    final base = Int32List(nv);
    final spec = Int32List(nv);
    final img = part.tex != null && tex != null ? tex._image(part.tex!) : null;
    final solid = part.tex == null ? part.color : _cream;
    final rimR = body.r * 255, rimG = body.g * 255, rimB = body.b * 255;
    for (var i = 0; i < nv; i++) {
      final o = _p((pos[3 * i], pos[3 * i + 1], pos[3 * i + 2] * zs));
      xy[2 * i] = o.dx;
      xy[2 * i + 1] = o.dy;

      final nx = nrm[3 * i], ny = nrm[3 * i + 1], nz = nrm[3 * i + 2] * zs;
      final na = nx * _cos - ny * _sin, nb = nx * _sin + ny * _cos;
      final dif = math.max(0.0, na * _lx + nb * _ly + nz * _lz);
      final facing = math.max(0.0, nb * _ce + nz * _se);
      // Occlusion douce près du sol : le car « pèse » sur le plateau.
      final z = pos[3 * i + 2];
      final ao = 0.72 + 0.28 * math.min(1.0, z / 1.3);
      var k = (0.36 + 0.72 * dif) * ao;
      var sp = math.pow(math.max(0.0, na * _hx + nb * _hy + nz * _hz), part.gloss) * part.shine;
      if (k > 1) sp += (k - 1) * 0.3;
      k = math.min(k, 1.0);
      var fr = math.pow(1 - facing, 4) * 0.45 * part.rim;
      if (dim) {
        k *= 0.78;
        sp *= 0.3;
        fr = 0;
      }
      if (mirrored) k *= 0.85;

      if (img != null) {
        // Teinte légèrement froide de la scène de nuit.
        base[i] = _argb(k * 0.95 * 255, k * 255, math.min(255.0, k * 1.05 * 255));
      } else {
        base[i] = _argb(solid.r * 255 * k * 0.95, solid.g * 255 * k, math.min(255.0, solid.b * 255 * k * 1.05));
      }
      final w = sp * 235;
      spec[i] = _argb(w + rimR * fr, w + rimG * fr, w + rimB * fr);
    }

    final indices = Uint16List.fromList(visible);
    final paint = Paint();
    if (img != null) {
      paint.shader = tex!._shaders[part.tex!];
      if (dim) paint.colorFilter = _grey;
      canvas.drawVertices(
        ui.Vertices.raw(VertexMode.triangles, xy, textureCoordinates: part.uvFor(img), colors: base, indices: indices),
        BlendMode.modulate,
        paint,
      );
    } else {
      canvas.drawVertices(
        ui.Vertices.raw(VertexMode.triangles, xy, colors: base, indices: indices),
        BlendMode.dst,
        paint,
      );
    }
    if (!mirrored) {
      canvas.drawVertices(
        ui.Vertices.raw(VertexMode.triangles, xy, colors: spec, indices: indices),
        BlendMode.dst,
        Paint()..blendMode = BlendMode.plus,
      );
    }
  }

  static int _argb(double r, double g, double b) =>
      0xFF000000 | (r.clamp(0, 255).toInt() << 16) | (g.clamp(0, 255).toInt() << 8) | b.clamp(0, 255).toInt();

  void _mirrors(Canvas canvas, _BusModel model) {
    for (final m in model.mirrors) {
      final pts = [for (final p in m.arm) _p(p)];
      final path = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (var i = 1; i < pts.length - 1; i++) {
        final mid = Offset.lerp(pts[i], pts[i + 1], 0.5)!;
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(pts.last.dx, pts.last.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = math.max(1.4, 0.075 * _s)
          ..color = dim ? BusLiveryColors.windowDim : BusLiveryColors.window,
      );
      _draw(canvas, m.head, null);
    }
  }

  /// Reflet du car sur le sol brillant du plateau, qui s'efface en descendant.
  void _reflection(Canvas canvas, Size size, _BusModel model, CarTextures? tex) {
    final rect = Offset.zero & size;
    final top = _cy - 0.3 * _s;
    final bottom = _cy + _hgt * _ce * _s * 0.75;
    canvas.save();
    // Rien au-delà de la fin du dégradé : sur le web, le masque « dstIn » ne
    // s'appliquait pas partout et le toit du car inversé restait visible,
    // détaché sous le plateau.
    canvas.clipRect(Rect.fromLTRB(0, top, size.width, bottom));
    canvas.saveLayer(rect, Paint());
    for (final part in model.body) {
      _draw(canvas, part, tex, mirrored: true);
    }
    for (final w in model.wheels) {
      if (!_sees((0, w.side * _wid / 2, -0.5), (0, w.side, 0))) continue;
      _draw(canvas, w.tread, tex, mirrored: true);
      _draw(canvas, w.disk, tex, mirrored: true);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [
          Colors.white.withValues(alpha: dim ? 0.12 : 0.3),
          Colors.white.withValues(alpha: 0),
        ]),
    );
    canvas.restore(); // calque du reflet
    canvas.restore(); // découpe
  }

  /// Phares (blanc chaud) et feux arrière (rouge) allumés, vus de face.
  void _lamps(Canvas canvas) {
    void glow(_V3 p, _V3 n, Color color, double radius, double strength) {
      final (cx, cy, cz) = _cam;
      final dx = cx - p.$1, dy = cy - p.$2, dz = cz - p.$3;
      final d = math.sqrt(dx * dx + dy * dy + dz * dz);
      final facing = (dx * n.$1 + dy * n.$2 + dz * n.$3) / d;
      // Seulement quand le feu regarde vraiment la caméra : vu de biais, le
      // halo flotterait hors de la silhouette du car.
      if (facing <= 0.35) return;
      final k = (facing - 0.35) / 0.65;
      final c = _p(p);
      final r = radius * _s * (0.6 + 0.4 * k);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: strength * k),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    for (final y in [-1.0, 1.0]) {
      glow((_len / 2 + 0.02, y, 0.82), (1, 0, 0), BusLiveryColors.headlightGlow, 0.55, 0.75);
      glow((-_len / 2 - 0.02, y * 1.12, 1.02), (-1, 0, 0), BusLiveryColors.taillight, 0.42, 0.55);
    }
  }

  void _shadow(Canvas canvas, double halfDiag, _BusModel model) {
    final c = Offset(_cx, _cy);
    final rect = Rect.fromCenter(center: c, width: halfDiag * 2.3 * _s, height: halfDiag * 2.3 * _s * _se);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [body.withValues(alpha: 0.5), body.withValues(alpha: 0)]).createShader(rect),
    );
    // Ombre de contact, orientée comme le car.
    const x0 = -_len / 2, x1 = _len / 2, y0 = -_wid / 2, y1 = _wid / 2;
    final pts = [_p((x0, y0, 0)), _p((x1, y0, 0)), _p((x1, y1, 0)), _p((x0, y1, 0))];
    canvas.drawPath(
      Path()..addPolygon(pts, true),
      Paint()
        ..color = StudentColors.shade.withValues(alpha: 0.65)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(2, 0.35 * _s)),
    );
  }

  /// Plateau de showroom : anneaux lumineux et comète qui en fait le tour.
  void _stage(Canvas canvas, {required bool back, required double halfDiag}) {
    final r = halfDiag * 1.12;
    Path ring(double radius) {
      final path = Path();
      for (var i = 0; i <= 48; i++) {
        final t = (back ? math.pi : 0) + math.pi * i / 48;
        final o = _ground(math.cos(t) * radius, math.sin(t) * radius);
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      return path;
    }

    canvas.drawPath(
      ring(r),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: back ? 0.16 : 0.36),
    );
    canvas.drawPath(
      ring(r * 0.88),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = body.withValues(alpha: back ? 0.25 : 0.55),
    );
    final t = ((pose?.time ?? 0) * 0.9) % (2 * math.pi);
    final inFront = math.sin(t) > 0;
    if (inFront != back) {
      final p = _ground(math.cos(t) * r, math.sin(t) * r);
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

  @override
  bool shouldRepaint(covariant _CarPainter old) =>
      old.body != body ||
      old.label != label ||
      old.yawOffset != yawOffset ||
      old.fixedYaw != fixedYaw ||
      old.showStage != showStage ||
      old.detailed != detailed ||
      old.dim != dim;
}
