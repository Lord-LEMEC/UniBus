/* =========================================================
   UniBus — cars 3D sur la carte Mapbox (calque WebGL)
   Même car que car-3d-unibus-seul.html (forme + habillage).
   Fichier GÉNÉRÉ depuis car-3d-unibus-v2.html : ne pas modifier
   la partie « modèle » à la main.
   ========================================================= */
(function (global) {
  "use strict";

  /* ---------- Modèle du car (code repris du fichier 3D) ---------- */
  function makeCarLib(paletteName, texScale) {



// ---------------------------------------------------------------------------
// Maillage : port fidèle de _BusModel (bus_3d.dart). Repère du car :
// x = longueur (avant en +x), y = largeur (y < 0 : côté droit, la porte),
// z = hauteur (0 = sol). Unités : mètres.
// ---------------------------------------------------------------------------
const LEN = 12.5, WID = 2.55, HGT = 3.6, FLOOR = 0.26;
const RC = 0.34, RR = 0.3, RAKE = 0.42, WS_BASE = 1.36;
const CREAM = [0xD9, 0xD2, 0xC2];
const rakeAt = (z) => (z <= WS_BASE ? 0 : RAKE * Math.pow((z - WS_BASE) / (HGT - WS_BASE), 1.35));
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];

class Part {
  constructor(o = {}) {
    this.tex = o.tex || null;
    this.color = o.color || CREAM;
    this.shine = o.shine ?? 0.45;
    this.gloss = o.gloss ?? 30;
    this.rim = o.rim ?? 1;
    this.reflect = o.reflect ?? false;
    this.env = o.env ?? (o.tex ? 1 : 0);   // part de reflet d'environnement (ciel / sol)
    this.p = []; this.n = []; this.uv = []; this.t = [];
  }
  add(p, n, u = 0, v = 0) {
    let [x, y, z] = n;
    const l = Math.hypot(x, y, z);
    if (l > 0) { x /= l; y /= l; z /= l; }
    this.p.push(p[0], p[1], p[2]);
    this.n.push(x, y, z);
    this.uv.push(u, v);
    return this.p.length / 3 - 1;
  }
  tri(a, b, c) { this.t.push(a, b, c); }
  quad(a, b, c, d) { this.tri(a, b, c); this.tri(a, c, d); }
}

function ring(xr, xf, hw, rc, ns, nf, nc) {
  const pts = [], groups = [];
  const line = (x0, y0, x1, y1, n, g) => {
    for (let i = 0; i < n; i++) { const t = i / n; pts.push([x0 + (x1 - x0) * t, y0 + (y1 - y0) * t]); groups.push(g); }
  };
  const arc = (cx, cy, a0, a1, g0, g1) => {
    for (let i = 0; i < nc; i++) {
      const a = a0 + (a1 - a0) * i / nc;
      pts.push([cx + rc * Math.cos(a), cy + rc * Math.sin(a)]);
      groups.push(i < nc / 2 ? g0 : g1);
    }
  };
  const p = Math.PI;
  line(xr + rc, -hw, xf - rc, -hw, ns, "right");
  arc(xf - rc, -hw + rc, -p / 2, 0, "right", "front");
  line(xf, -hw + rc, xf, hw - rc, nf, "front");
  arc(xf - rc, hw - rc, 0, p / 2, "front", "left");
  line(xf - rc, hw, xr + rc, hw, ns, "left");
  arc(xr + rc, hw - rc, p / 2, p, "left", "rear");
  line(xr, hw - rc, xr, -hw + rc, nf, "rear");
  arc(xr + rc, -hw + rc, p, 3 * p / 2, "rear", "right");
  return [pts, groups];
}

function buildModel() {
  const parts = [];

  // Caisse : tranches horizontales, bord du toit arrondi.
  const crown = 6;
  const levels = [];
  for (const z of [FLOOR, 0.55, 0.9, 1.2, WS_BASE, 1.75, 2.15, 2.55, 2.95]) levels.push([z, 0]);
  for (let k = 0; k <= crown; k++) {
    levels.push([HGT - RR + RR * Math.sin(k / crown * Math.PI / 2), RR * (1 - Math.cos(k / crown * Math.PI / 2))]);
  }
  const rings = [], bounds = [];
  let groups = [];
  for (const [z, ins] of levels) {
    const xf = LEN / 2 - rakeAt(z) - ins, xr = -LEN / 2 + ins, hw = WID / 2 - ins;
    const [pts, g] = ring(xr, xf, hw, Math.min(RC, hw - 0.05), 28, 8, 6);
    rings.push(pts.map(([x, y]) => [x, y, z]));
    bounds.push([xr, xf, hw]);
    groups = g;
  }
  const n = rings[0].length, m = rings.length;
  const normal = (k, i) => cross(
    sub(rings[k][(i + 1) % n], rings[k][(i - 1 + n) % n]),
    sub(rings[Math.min(k + 1, m - 1)][i], rings[Math.max(k - 1, 0)][i]),
  );
  const body = {};
  const ids = {};
  for (const t of ["right", "left", "front", "rear"]) {
    body[t] = new Part({ tex: t, shine: 0.42, gloss: 70, rim: 0.7, reflect: true, env: PAL.bodyEnv ?? 1 });
    ids[t] = new Map();
  }
  const clamp01 = (v) => Math.min(1, Math.max(0, v));
  const vtx = (t, k, i) => {
    const key = k * 4096 + i;
    if (ids[t].has(key)) return ids[t].get(key);
    const p = rings[k][i];
    const [x, y, z] = p;
    const [xr, xf, hw] = bounds[k];
    let u, v;
    if (t === "right") { u = (x - xr) / (xf - xr); v = (HGT - z) / HGT; }
    else if (t === "left") { u = (xf - x) / (xf - xr); v = (HGT - z) / HGT; }
    else if (t === "front") { u = (y + hw) / (2 * hw); v = (HGT - z) / (HGT - FLOOR); }
    else { u = (hw - y) / (2 * hw); v = (HGT - z) / (HGT - FLOOR); }
    const id = body[t].add(p, normal(k, i), clamp01(u), clamp01(v));
    ids[t].set(key, id);
    return id;
  };
  for (let k = 0; k < m - 1; k++) {
    for (let j = 0; j < n; j++) {
      const t = groups[j], j2 = (j + 1) % n;
      body[t].quad(vtx(t, k, j), vtx(t, k, j2), vtx(t, k + 1, j2), vtx(t, k + 1, j));
    }
  }
  parts.push(...Object.values(body));

  // Toit plat, raccordé au bord arrondi.
  const roof = new Part({ color: PAL.roof, shine: 0.3, gloss: 40, rim: 0.5, reflect: true, env: PAL.roofEnv ?? 0.55 });
  const top = rings[m - 1];
  const cx = top.reduce((s, p) => s + p[0], 0) / n;
  const c = roof.add([cx, 0, HGT], [0, 0, 1]);
  const rr = top.map((p) => roof.add(p, [0, 0, 1]));
  for (let j = 0; j < n; j++) roof.tri(c, rr[j], rr[(j + 1) % n]);
  parts.push(roof);

  // Trappes de toit.
  const hatches = new Part({ color: PAL.hatch, shine: 0.2, gloss: 12, rim: 0 });
  for (const hx of [-4.6, 3.0]) {
    const z = HGT + 0.004;
    hatches.quad(
      hatches.add([hx, -0.42, z], [0, 0, 1]), hatches.add([hx + 0.8, -0.42, z], [0, 0, 1]),
      hatches.add([hx + 0.8, 0.42, z], [0, 0, 1]), hatches.add([hx, 0.42, z], [0, 0, 1]),
    );
  }
  parts.push(hatches);

  // Climatiseur.
  const ac = new Part({ color: PAL.ac, shine: 0.35, gloss: 40, rim: 0.4, env: 0.45 });
  const acLevels = [[HGT - 0.01, 0], [HGT + 0.17, 0], [HGT + 0.23, 0.04], [HGT + 0.25, 0.1]];
  const acRings = acLevels.map(([z, ins]) => ring(-1.7 + ins, 1.9 - ins, 0.86 - ins, 0.3, 6, 3, 4)[0].map(([x, y]) => [x, y, z]));
  const an = acRings[0].length;
  const acIdx = acRings.map((r, k) => r.map((p, i) => ac.add(p, cross(
    sub(r[(i + 1) % an], r[(i - 1 + an) % an]),
    sub(acRings[Math.min(k + 1, acRings.length - 1)][i], acRings[Math.max(k - 1, 0)][i]),
  ))));
  for (let k = 0; k < acRings.length - 1; k++) {
    for (let j = 0; j < an; j++) ac.quad(acIdx[k][j], acIdx[k][(j + 1) % an], acIdx[k + 1][(j + 1) % an], acIdx[k + 1][j]);
  }
  const acC = ac.add([0.1, 0, HGT + 0.25], [0, 0, 1]);
  const acTop = acRings[acRings.length - 1].map((p) => ac.add(p, [0, 0, 1]));
  for (let j = 0; j < an; j++) ac.tri(acC, acTop[j], acTop[(j + 1) % an]);
  parts.push(ac);

  // Roues : bande de roulement et jante prise sur la photo du flanc.
  const r = 0.5, z0 = 0.5, rPx = 56, cyPx = 345, wn = 28;
  for (const side of [-1, 1]) {
    const tex = side < 0 ? "right" : "left";
    for (const frontAxle of [true, false]) {
      const cxPx = side < 0 ? (frontAxle ? 1117 : 385) : (frontAxle ? 283 : 1015);
      const x = side < 0 ? -LEN / 2 + cxPx / 1400 * LEN : LEN / 2 - cxPx / 1400 * LEN;
      const yOut = side * (WID / 2 + 0.012), yIn = side * (WID / 2 - 0.2);
      const tread = new Part({ color: [0x1A, 0x1C, 0x21], shine: 0.25, gloss: 10, rim: 0.2, reflect: true });
      const disk = new Part({ tex, shine: 0.7, gloss: 40, rim: 0.3, reflect: true });
      const outer = [], inner = [], face = [];
      const center = disk.add([x, yOut, z0], [0, side, 0], cxPx / 1400, cyPx / 400);
      for (let i = 0; i < wn; i++) {
        const a = 2 * Math.PI * i / wn, ca = Math.cos(a), sa = Math.sin(a);
        const px = x + r * ca, pz = z0 + r * sa;
        outer.push(tread.add([px, yOut, pz], [ca, 0, sa]));
        inner.push(tread.add([px, yIn, pz], [ca, 0, sa]));
        const u = (cxPx + (side < 0 ? rPx : -rPx) * ca) / 1400;
        face.push(disk.add([px, yOut, pz], [0, side, 0], u, (cyPx - rPx * sa) / 400));
      }
      for (let i = 0; i < wn; i++) {
        const i2 = (i + 1) % wn;
        tread.quad(outer[i], outer[i2], inner[i2], inner[i]);
        disk.tri(center, face[i], face[i2]);
      }
      parts.push(tread, disk);
    }
  }

  // Rétroviseurs « antennes » : bras courbé (tube) et boîtier.
  for (const s of [-1, 1]) {
    const head = new Part({ color: PAL.mirror || [0x11, 0x14, 0x19], shine: 0.8, gloss: 60, rim: 0.8, env: 0.7 });
    const cx = LEN / 2 + 0.42, cz = 2.3, dx = 0.06, dy = 0.17, dz = 0.3;
    const cy = s * (WID / 2 + 0.16);
    const faces = [
      [[1, 0, 0], [[cx + dx, cy - dy, cz - dz], [cx + dx, cy + dy, cz - dz], [cx + dx, cy + dy, cz + dz], [cx + dx, cy - dy, cz + dz]]],
      [[-1, 0, 0], [[cx - dx, cy + dy, cz - dz], [cx - dx, cy - dy, cz - dz], [cx - dx, cy - dy, cz + dz], [cx - dx, cy + dy, cz + dz]]],
      [[0, 1, 0], [[cx + dx, cy + dy, cz - dz], [cx - dx, cy + dy, cz - dz], [cx - dx, cy + dy, cz + dz], [cx + dx, cy + dy, cz + dz]]],
      [[0, -1, 0], [[cx - dx, cy - dy, cz - dz], [cx + dx, cy - dy, cz - dz], [cx + dx, cy - dy, cz + dz], [cx - dx, cy - dy, cz + dz]]],
      [[0, 0, 1], [[cx - dx, cy - dy, cz + dz], [cx + dx, cy - dy, cz + dz], [cx + dx, cy + dy, cz + dz], [cx - dx, cy + dy, cz + dz]]],
      [[0, 0, -1], [[cx - dx, cy + dy, cz - dz], [cx + dx, cy + dy, cz - dz], [cx + dx, cy - dy, cz - dz], [cx - dx, cy - dy, cz - dz]]],
    ];
    for (const [nrm, pts] of faces) {
      const id = pts.map((p) => head.add(p, nrm));
      head.quad(id[0], id[1], id[2], id[3]);
    }
    parts.push(head);

    const P = [
      [LEN / 2 - 0.5, s * (WID / 2 - 0.12), HGT - 0.12],
      [LEN / 2 - 0.05, s * (WID / 2 + 0.02), 3.18],
      [LEN / 2 + 0.3, s * (WID / 2 + 0.12), 2.85],
      [cx - 0.02, cy, cz + dz - 0.02],
    ];
    parts.push(tube(armPath(P), 0.0375, [0x15, 0x18, 0x1E]));
  }
  if (PAL.bullbar) {
    // Pare-buffle chromé : 2 barres horizontales qui reviennent sur les côtés + 4 montants + 2 fixations
    const X0 = LEN / 2 + 0.03, X1 = LEN / 2 + 0.24, chrome = [0xD6, 0xDA, 0xDF];
    const bar = (path, rad) => { const p = tube(path, rad, chrome); p.shine = 0.85; p.gloss = 60; p.env = 0.85; p.reflect = true; parts.push(p); };
    for (const z of [0.62, 1.04]) bar([[X0, -1.16, z], [X1 - 0.06, -1.08, z], [X1, -0.9, z], [X1, 0.9, z], [X1 - 0.06, 1.08, z], [X0, 1.16, z]], 0.036);
    for (const y of [-0.95, -0.34, 0.34, 0.95]) bar([[X1, y, 0.4], [X1, y, 1.1], [X1 - 0.08, y, 1.17]], 0.03);
    for (const y of [-0.62, 0.62]) bar([[X0, y, 0.5], [X1, y, 0.5]], 0.032);
  }
  return parts;
}

/// Même courbe que le bras dessiné dans l'app : quadratiques par les milieux.
function armPath(P) {
  const lerp = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
  const out = [P[0]];
  let cur = P[0];
  for (let i = 1; i < P.length - 1; i++) {
    const end = lerp(P[i], P[i + 1], 0.5);
    for (let k = 1; k <= 8; k++) {
      const t = k / 8;
      out.push(lerp(lerp(cur, P[i], t), lerp(P[i], end, t), t));
    }
    cur = end;
  }
  out.push(P[P.length - 1]);
  return out;
}

function tube(path, radius, color) {
  const part = new Part({ color, shine: 0.5, gloss: 30, rim: 0.4 });
  const sides = 8, rings = [];
  for (let i = 0; i < path.length; i++) {
    const a = path[Math.max(0, i - 1)], b = path[Math.min(path.length - 1, i + 1)];
    let T = sub(b, a);
    const tl = Math.hypot(...T); T = T.map((v) => v / tl);
    let N = cross(T, Math.abs(T[2]) < 0.9 ? [0, 0, 1] : [1, 0, 0]);
    const nl = Math.hypot(...N); N = N.map((v) => v / nl);
    const B = cross(T, N);
    const ids = [];
    for (let k = 0; k < sides; k++) {
      const ang = 2 * Math.PI * k / sides, c = Math.cos(ang), s = Math.sin(ang);
      const nrm = [N[0] * c + B[0] * s, N[1] * c + B[1] * s, N[2] * c + B[2] * s];
      ids.push(part.add([path[i][0] + nrm[0] * radius, path[i][1] + nrm[1] * radius, path[i][2] + nrm[2] * radius], nrm));
    }
    rings.push(ids);
  }
  for (let i = 0; i < rings.length - 1; i++) {
    for (let k = 0; k < sides; k++) {
      const k2 = (k + 1) % sides;
      part.quad(rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]);
    }
  }
  return part;
}

// ---------------------------------------------------------------------------
// Habillage UniBus dessiné par le code (plus de photos) : couleurs nettes,
// identiques sur tout le car, sans reflets ni défauts. Choix des couleurs :
// paramètre d'adresse ?palette=bleu (défaut) | nuit | campus
// ---------------------------------------------------------------------------
const PALETTES = {
  // Blanc + bleu UniBus (charte du portail : bleu principal, fonds clairs)
  bleu:   { body: "#F6F8FB", bodyLow: "#E3E9F1", band: ["#2563EB", "#1D4ED8"], accent: "#60A5FA", skirt: "#1F2937",
            glass: ["#0E1A2E", "#22324D"], logoBg: "#2563EB", logoFg: "#FFFFFF", word: "#FFFFFF", wordOnBody: "#0F2A5F",
            roof: [0xEE, 0xF2, 0xF7], hatch: [0xC8, 0xD1, 0xDD], ac: [0xF4, 0xF7, 0xFA] },
  // Bleu nuit + liseré bleu clair (plus sombre, plus « premium »)
  nuit:   { body: "#132340", bodyLow: "#0E1B33", band: ["#3B82F6", "#2563EB"], accent: "#93C5FD", skirt: "#0B1220",
            glass: ["#070D18", "#16233A"], logoBg: "#FFFFFF", logoFg: "#1D4ED8", word: "#FFFFFF", wordOnBody: "#FFFFFF",
            roof: [0xD9, 0xE0, 0xEA], hatch: [0xA9, 0xB4, 0xC4], ac: [0xE6, 0xEB, 0xF2] },
  // Blanc + vert campus et bleu (couleurs vives mais sobres)
  campus: { body: "#F7F9F8", bodyLow: "#E4EBE7", band: ["#0F9D6B", "#0B7F57"], accent: "#2563EB", skirt: "#1F2937",
            glass: ["#0E1A2E", "#22324D"], logoBg: "#0F9D6B", logoFg: "#FFFFFF", word: "#FFFFFF", wordOnBody: "#0B5A3F",
            roof: [0xEE, 0xF2, 0xF0], hatch: [0xC6, 0xD2, 0xCC], ac: [0xF4, 0xF7, 0xF5] },
};

const LIV_SCALE = texScale;                     // textures 2× plus fines que les anciennes photos
const SIDE_W = 1400, SIDE_H = 400;       // même repère que les photos (les roues s'y réfèrent)
const END_W = 600, END_H = 540;
const PX_M = SIDE_W / LEN;               // pixels par mètre sur les flancs
const Zs = (z) => (HGT - z) / HGT * SIDE_H;                       // hauteur → y (flancs)
const Ze = (z) => (HGT - z) / (HGT - FLOOR) * END_H;               // hauteur → y (avant / arrière)
const Ye = (y) => (y + WID / 2) / WID * END_W;                     // largeur → x (avant / arrière)

function canvasFor(w, h) {
  const c = document.createElement("canvas");
  c.width = w * LIV_SCALE; c.height = h * LIV_SCALE;
  const g = c.getContext("2d");
  g.scale(LIV_SCALE, LIV_SCALE);
  return [c, g];
}
function rr(g, x, y, w, h, r) {
  r = Math.max(0, Math.min(r, w / 2, h / 2));
  g.beginPath();
  g.moveTo(x + r, y); g.lineTo(x + w - r, y); g.quadraticCurveTo(x + w, y, x + w, y + r);
  g.lineTo(x + w, y + h - r); g.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  g.lineTo(x + r, y + h); g.quadraticCurveTo(x, y + h, x, y + h - r);
  g.lineTo(x, y + r); g.quadraticCurveTo(x, y, x + r, y);
  g.closePath();
}
function lin(g, x0, y0, x1, y1, stops) {
  const gr = g.createLinearGradient(x0, y0, x1, y1);
  stops.forEach(([o, c]) => gr.addColorStop(o, c));
  return gr;
}
// Vitrage : teinte unie + léger dégradé + reflet diagonal doux (pas de décor parasite)
function glass(g, P, x, y, w, h, r) {
  g.save();
  rr(g, x, y, w, h, r); g.clip();
  g.fillStyle = lin(g, 0, y, 0, y + h, [[0, P.glass[1]], [1, P.glass[0]]]);
  g.fillRect(x, y, w, h);
  g.globalAlpha = P.noSheen ? 0 : 0.07; g.fillStyle = "#FFFFFF";
  for (let k = -1; k < w / 160 + 1; k++) {
    g.beginPath();
    const bx = x + k * 160;
    g.moveTo(bx + 30, y); g.lineTo(bx + 75, y); g.lineTo(bx + 15, y + h); g.lineTo(bx - 30, y + h);
    g.fill();
  }
  g.restore();
}
// Logo UniBus : pastille arrondie avec un bus stylisé
function logoBadge(g, P, x, y, s) {
  g.save();
  rr(g, x, y, s, s, s * 0.26); g.fillStyle = P.logoBg; g.fill();
  g.strokeStyle = P.logoFg; g.fillStyle = P.logoFg; g.lineWidth = s * 0.07; g.lineJoin = "round"; g.lineCap = "round";
  const bx = x + s * 0.2, by = y + s * 0.22, bw = s * 0.6, bh = s * 0.5;
  rr(g, bx, by, bw, bh, s * 0.1); g.stroke();
  g.beginPath(); g.moveTo(bx, by + bh * 0.48); g.lineTo(bx + bw, by + bh * 0.48); g.stroke();
  g.beginPath(); g.arc(bx + bw * 0.24, by + bh + s * 0.04, s * 0.06, 0, Math.PI * 2); g.fill();
  g.beginPath(); g.arc(bx + bw * 0.76, by + bh + s * 0.04, s * 0.06, 0, Math.PI * 2); g.fill();
  g.restore();
}
function wordmark(g, x, y, size, color, align) {
  g.save();
  g.font = `800 ${size}px Inter, "Segoe UI", Roboto, Arial, sans-serif`;
  g.textBaseline = "middle"; g.textAlign = align || "left"; g.fillStyle = color;
  g.fillText("UniBus", x, y);
  g.restore();
}
// Jante (les disques des roues lisent cette zone de la texture : centre cy=345, rayon 56 px)
function rim(g, cx, cy) {
  g.save();
  g.fillStyle = "#15181E"; g.beginPath(); g.arc(cx, cy, 58, 0, Math.PI * 2); g.fill();
  g.fillStyle = lin(g, cx - 40, cy - 40, cx + 40, cy + 40, [[0, "#E9EDF2"], [0.5, "#AEB6C2"], [1, "#7D8794"]]);
  g.beginPath(); g.arc(cx, cy, 40, 0, Math.PI * 2); g.fill();
  g.strokeStyle = "#6B7480"; g.lineWidth = 3;
  for (let k = 0; k < 10; k++) { const a = k * Math.PI / 5; g.beginPath(); g.moveTo(cx + 14 * Math.cos(a), cy + 14 * Math.sin(a)); g.lineTo(cx + 36 * Math.cos(a), cy + 36 * Math.sin(a)); g.stroke(); }
  g.fillStyle = "#D5DBE3"; g.beginPath(); g.arc(cx, cy, 12, 0, Math.PI * 2); g.fill();
  g.fillStyle = "#59626E"; g.beginPath(); g.arc(cx, cy, 5, 0, Math.PI * 2); g.fill();
  g.restore();
}

/** Flanc du car. right=true : flanc droit (porte, avant à droite de l'image) ; false : flanc gauche (avant à gauche). */
function drawSide(P, right) {
  const [c, g] = canvasFor(SIDE_W, SIDE_H);
  const X = (m) => (right ? m * PX_M : SIDE_W - m * PX_M);        // mètres depuis l'arrière → x
  const span = (m0, m1) => [Math.min(X(m0), X(m1)), Math.abs(X(m1) - X(m0))];

  // Carrosserie
  g.fillStyle = lin(g, 0, 0, 0, SIDE_H, [[0, P.body], [0.75, P.body], [1, P.bodyLow]]);
  g.fillRect(0, 0, SIDE_W, SIDE_H);
  // Jupe basse
  g.fillStyle = P.skirt; g.fillRect(0, Zs(0.42), SIDE_W, SIDE_H - Zs(0.42));

  // Vague UniBus : bande basse sur toute la longueur, qui remonte en vague vers l'arrière
  g.save();
  g.beginPath();
  const yb0 = Zs(1.08), yb1 = Zs(0.42);
  const pts = [[12.5, yb0], [6.2, yb0], [2.9, Zs(1.25)], [0.9, Zs(3.0)], [0, Zs(3.12)], [0, yb1], [12.5, yb1]];
  g.moveTo(X(pts[0][0]), pts[0][1]);
  g.lineTo(X(6.2), yb0);
  g.bezierCurveTo(X(4.3), yb0, X(3.2), Zs(1.4), X(2.2), Zs(2.2));
  g.bezierCurveTo(X(1.5), Zs(2.75), X(0.9), Zs(3.08), X(0), Zs(3.15));
  g.lineTo(X(0), yb1); g.lineTo(X(12.5), yb1); g.closePath();
  g.fillStyle = lin(g, X(12.5), 0, X(0), 0, [[0, P.band[1]], [1, P.band[0]]]);
  g.fill();
  g.restore();
  // Liseré clair au-dessus de la vague
  g.save();
  g.strokeStyle = P.accent; g.lineWidth = 5; g.lineCap = "round";
  g.beginPath();
  g.moveTo(X(12.35), yb0 - 8); g.lineTo(X(6.2), yb0 - 8);
  g.bezierCurveTo(X(4.25), yb0 - 8, X(3.1), Zs(1.48), X(2.1), Zs(2.3));
  g.bezierCurveTo(X(1.45), Zs(2.85), X(0.95), Zs(3.17), X(0.15), Zs(3.24));
  g.stroke();
  g.restore();

  // Vitres latérales (bandeau continu, montants fins)
  const wz0 = 1.5, wz1 = 3.05;
  const front = right ? 10.55 : 12.2;                      // côté droit : la porte prend l'avant
  const [wx, ww] = span(0.55, front);
  glass(g, P, wx, Zs(wz1), ww, Zs(wz0) - Zs(wz1), 14);
  g.fillStyle = P.glass[0];
  for (let m = 0.55 + 1.45; m < front - 0.6; m += 1.45) g.fillRect(X(m) - 3, Zs(wz1), 6, Zs(wz0) - Zs(wz1));

  if (right) {
    // Porte vitrée à deux battants, devant la roue avant
    const [dx, dw] = span(10.7, 11.85);
    g.fillStyle = P.skirt; rr(g, dx - 4, Zs(3.08), dw + 8, Zs(0.3) - Zs(3.08), 10); g.fill();
    glass(g, P, dx, Zs(3.02), dw / 2 - 2, Zs(0.36) - Zs(3.02), 8);
    glass(g, P, dx + dw / 2 + 2, Zs(3.02), dw / 2 - 2, Zs(0.36) - Zs(3.02), 8);
  } else {
    // Vitre conducteur
    const [vx, vw] = span(11.0, 12.25);
    glass(g, P, vx, Zs(3.05), vw, Zs(1.62) - Zs(3.05), 12);
  }

  // Logo + nom dans la vague, entre les roues
  const lx = right ? X(5.0) : X(8.6), ly = (yb0 + yb1) / 2;
  logoBadge(g, { logoBg: "rgba(255,255,255,0.16)", logoFg: "#FFFFFF" }, lx - 25, ly - 25, 50);
  wordmark(g, lx + 38, ly + 1, 46, P.word);
  g.save(); g.font = `600 15px Inter, "Segoe UI", Roboto, Arial, sans-serif`; g.fillStyle = P.word; g.globalAlpha = 0.85; g.textBaseline = "middle";
  g.fillText("TRANSPORT UNIVERSITAIRE · ABIDJAN", lx + 225, ly + 2); g.restore();

  // Passages de roues + jantes (positions imposées par le modèle 3D)
  const axles = right ? [385, 1117] : [283, 1015];
  for (const ax of axles) {
    g.fillStyle = "#0E1116"; g.beginPath(); g.arc(ax, 345, 68, Math.PI, 0); g.lineTo(ax + 68, SIDE_H); g.lineTo(ax - 68, SIDE_H); g.fill();
    rim(g, ax, 345);
  }
  // Feux de gabarit discrets
  g.fillStyle = "#F59E0B";
  for (const m of [1.7, right ? 12.15 : 11.6]) { rr(g, X(m) - 7, Zs(0.62) - 4, 14, 8, 3); g.fill(); }   // loin du logo
  return c;
}

/** Face avant (x = largeur du car vue de face, y = hauteur). */
function drawFront(P) {
  const [c, g] = canvasFor(END_W, END_H);
  g.fillStyle = lin(g, 0, 0, 0, END_H, [[0, P.body], [1, P.bodyLow]]); g.fillRect(0, 0, END_W, END_H);
  // Girouette lumineuse
  g.fillStyle = "#0A0D12"; rr(g, 70, Ze(3.5), END_W - 140, Ze(3.17) - Ze(3.5), 10); g.fill();
  g.save(); g.font = `700 30px "Consolas", "Courier New", monospace`; g.fillStyle = "#FDBA3B"; g.textAlign = "center"; g.textBaseline = "middle";
  g.shadowColor = "rgba(253,186,59,.55)"; g.shadowBlur = 8; g.fillText("UNIBUS · CAMPUS", END_W / 2, (Ze(3.5) + Ze(3.17)) / 2 + 1); g.restore();
  // Pare-brise
  glass(g, P, 26, Ze(3.12), END_W - 52, Ze(1.42) - Ze(3.12), 26);
  g.strokeStyle = "rgba(0,0,0,.55)"; g.lineWidth = 6; g.beginPath(); g.moveTo(END_W / 2, Ze(3.12)); g.lineTo(END_W / 2, Ze(1.42)); g.stroke();
  g.strokeStyle = "#1A1F27"; g.lineWidth = 5; g.lineCap = "round";
  g.beginPath(); g.moveTo(150, Ze(1.47)); g.lineTo(255, Ze(2.25)); g.stroke();
  g.beginPath(); g.moveTo(420, Ze(1.47)); g.lineTo(525, Ze(2.25)); g.stroke();
  // Bandeau bleu + logo
  g.fillStyle = lin(g, 0, 0, END_W, 0, [[0, P.band[1]], [0.5, P.band[0]], [1, P.band[1]]]);
  g.fillRect(0, Ze(1.28), END_W, Ze(0.62) - Ze(1.28));
  g.fillStyle = P.accent; g.fillRect(0, Ze(1.28) - 6, END_W, 6);
  logoBadge(g, { logoBg: "rgba(255,255,255,0.16)", logoFg: "#FFFFFF" }, END_W / 2 - 92, Ze(1.16), 40);
  wordmark(g, END_W / 2 - 42, Ze(1.16) + 21, 36, P.word);
  // Calandre
  g.fillStyle = "#11151B"; rr(g, END_W / 2 - 120, Ze(0.98) + 6, 240, Ze(0.66) - Ze(0.98) - 6, 10); g.fill();
  g.strokeStyle = "#2B323C"; g.lineWidth = 3;
  for (let k = 1; k < 5; k++) { const yy = Ze(0.98) + 6 + k * (Ze(0.66) - Ze(0.98) - 6) / 5; g.beginPath(); g.moveTo(END_W / 2 - 110, yy); g.lineTo(END_W / 2 + 110, yy); g.stroke(); }
  // Phares
  for (const s of [-1, 1]) {
    const hx = s < 0 ? 22 : END_W - 22 - 120;
    g.fillStyle = "#0F141B"; rr(g, hx, Ze(1.0), 120, Ze(0.7) - Ze(1.0), 16); g.fill();
    g.fillStyle = lin(g, hx, 0, hx + 120, 0, [[0, "#FFFFFF"], [1, "#CFE3FF"]]); rr(g, hx + 10, Ze(0.96), 64, Ze(0.76) - Ze(0.96), 10); g.fill();
    g.fillStyle = "#F59E0B"; rr(g, hx + 82, Ze(0.95), 28, Ze(0.78) - Ze(0.95), 6); g.fill();
  }
  // Pare-chocs + plaque
  g.fillStyle = P.skirt; g.fillRect(0, Ze(0.52), END_W, END_H - Ze(0.52));
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 70, Ze(0.5), 140, 30, 4); g.fill();
  g.save(); g.font = `700 18px "Consolas", monospace`; g.fillStyle = "#111"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("UB · 0001", END_W / 2, Ze(0.5) + 15); g.restore();
  return c;
}

/** Face arrière. */
function drawRear(P) {
  const [c, g] = canvasFor(END_W, END_H);
  g.fillStyle = lin(g, 0, 0, 0, END_H, [[0, P.body], [1, P.bodyLow]]); g.fillRect(0, 0, END_W, END_H);
  // Lunette arrière
  glass(g, P, 46, Ze(3.32), END_W - 92, Ze(2.28) - Ze(3.32), 22);
  // Vague bleue (raccord avec les flancs, qui finissent en bleu à l'arrière)
  g.fillStyle = lin(g, 0, 0, END_W, 0, [[0, P.band[0]], [1, P.band[0]]]);
  g.fillRect(0, Ze(2.05), END_W, Ze(0.42) - Ze(2.05));
  g.fillStyle = P.accent; g.fillRect(0, Ze(2.05) - 6, END_W, 6);
  // Logo
  logoBadge(g, { logoBg: "rgba(255,255,255,0.16)", logoFg: "#FFFFFF" }, END_W / 2 - 120, Ze(1.82), 56);
  wordmark(g, END_W / 2 - 50, Ze(1.82) + 29, 54, P.word);
  // Capot moteur (grille)
  g.fillStyle = "rgba(0,0,0,.22)"; rr(g, END_W / 2 - 150, Ze(1.3), 300, Ze(0.7) - Ze(1.3), 12); g.fill();
  g.strokeStyle = "rgba(255,255,255,.18)"; g.lineWidth = 3;
  for (let k = 1; k < 7; k++) { const yy = Ze(1.3) + k * (Ze(0.7) - Ze(1.3)) / 7; g.beginPath(); g.moveTo(END_W / 2 - 135, yy); g.lineTo(END_W / 2 + 135, yy); g.stroke(); }
  // Feux arrière verticaux
  for (const s of [-1, 1]) {
    const tx = s < 0 ? 14 : END_W - 14 - 44;
    g.fillStyle = "#0F141B"; rr(g, tx, Ze(2.2), 44, Ze(0.62) - Ze(2.2), 12); g.fill();
    g.fillStyle = lin(g, 0, Ze(2.15), 0, Ze(0.68), [[0, "#FF4D4D"], [0.6, "#D91E1E"], [1, "#F59E0B"]]);
    rr(g, tx + 6, Ze(2.14), 32, Ze(0.68) - Ze(2.14), 9); g.fill();
  }
  // Pare-chocs + plaque
  g.fillStyle = P.skirt; g.fillRect(0, Ze(0.48), END_W, END_H - Ze(0.48));
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 70, Ze(0.46), 140, 30, 4); g.fill();
  g.save(); g.font = `700 18px "Consolas", monospace`; g.fillStyle = "#111"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("UB · 0001", END_W / 2, Ze(0.46) + 15); g.restore();
  return c;
}

// ---------------------------------------------------------------------------
// Style « iua » : habillage fidèle au car réel de l'Institut Universitaire
// d'Abidjan (Zhong Tong) — argent métallisé, bandeau noir, éclair argenté à
// l'avant, logo IUA étoilé, flèche rose à l'arrière — redessiné proprement.
// ---------------------------------------------------------------------------
PALETTES.iua = { style: "iua", roof: [0xEC, 0xEE, 0xF1], hatch: [0xC4, 0xC9, 0xD0], ac: [0xE4, 0xE7, 0xEB],
  silver: ["#F1F3F5", "#DADDE1", "#C7CBD1"], black: ["#05070A", "#1A1F27"], blue: "#1971C2", blueLight: "#3A9BDC",
  pink: ["#F06AA8", "#D9488C"], line: "#AEB4BC", glass: ["#05070A", "#1C222B"], noSheen: true };

function silverBody(g, w, h) {
  g.fillStyle = lin(g, 0, 0, 0, h, [[0, "#EEF1F4"], [0.45, "#DDE1E6"], [0.78, "#C8CDD3"], [1, "#A9AFB7"]]);
  g.fillRect(0, 0, w, h);
  // grain métallisé : milliers de points très discrets (rendu « peinture métal » au lieu d'aplat)
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < w * h / 9; i++) {
    const v = rnd();
    g.fillStyle = v > 0.5 ? "rgba(255,255,255,0.06)" : "rgba(60,66,74,0.05)";
    g.fillRect(rnd() * w, rnd() * h, 1, 1);
  }
}
// Étoiles du logo IUA (petites étoiles en arc)
function star(g, x, y, r, fill) {
  g.beginPath();
  for (let k = 0; k < 10; k++) { const a = -Math.PI / 2 + k * Math.PI / 5, rr2 = k % 2 ? r * 0.45 : r; g.lineTo(x + rr2 * Math.cos(a), y + rr2 * Math.sin(a)); }
  g.closePath(); fill ? g.fill() : g.stroke();
}
function iuaLogo(g, P, x, y, size) {   // x,y = début du texte « IUA » (milieu vertical)
  g.save();
  g.strokeStyle = P.blue; g.fillStyle = P.blue; g.lineWidth = Math.max(1.2, size * 0.045);
  const cx = x - size * 0.35, cy = y + size * 0.05;
  for (let k = 0; k < 5; k++) { const a = Math.PI * (0.62 + k * 0.19); star(g, cx + Math.cos(a) * size * 0.55, cy - Math.sin(a) * size * 0.55 - size * 0.05, size * 0.13, k === 2); }
  g.font = `900 ${size}px "Arial Black", Arial, "Segoe UI", sans-serif`; g.textBaseline = "middle"; g.textAlign = "left";
  g.fillText("IUA", x, y);
  g.restore();
  return x + g.measureText ? x + size * 2.05 : x;
}
function iuaName(g, P, x, y, size, align) {
  g.save();
  g.font = `700 ${size}px Arial, "Segoe UI", sans-serif`; g.fillStyle = P.blueLight; g.textBaseline = "middle"; g.textAlign = align || "left";
  g.fillText("Institut Universitaire d’Abidjan", x, y);
  g.restore();
}

function drawSideIUA(P, right) {
  const [c, g] = canvasFor(SIDE_W, SIDE_H);
  const X = (m) => (right ? m * PX_M : SIDE_W - m * PX_M);       // m = mètres depuis l'arrière
  const F = LEN;                                                   // avant = 12,5 m
  const poly = (pts, fill) => { g.beginPath(); pts.forEach(([m, z], i) => (i ? g.lineTo(X(m), Zs(z)) : g.moveTo(X(m), Zs(z)))); g.closePath(); g.fillStyle = fill; g.fill(); };

  silverBody(g, SIDE_W, SIDE_H);

  // Bandeau noir des vitres sur toute la longueur + masque noir à l'avant (descend plus bas)
  g.fillStyle = lin(g, 0, Zs(3.35), 0, Zs(1.95), [[0, P.black[1]], [1, P.black[0]]]);
  poly([[0.18, 3.32], [F, 3.32], [F, 1.22], [F - 2.25, 1.22], [F - 2.25, 1.95], [0.18, 1.95]], g.fillStyle);
  // Reflets doux sur le vitrage (diagonales légères, pas de décor parasite)
  // Ombre portée sous le bandeau noir + jonc chromé
  g.fillStyle = lin(g, 0, Zs(1.95), 0, Zs(1.95) + 14, [[0, "rgba(0,0,0,0.22)"], [1, "rgba(0,0,0,0)"]]);
  g.fillRect(Math.min(X(0.18), X(F - 2.25)), Zs(1.95), Math.abs(X(F - 2.25) - X(0.18)), 14);
  // Montants de vitres
  g.fillStyle = "#2A3038";
  for (let m = 1.55; m < F - 3.6; m += 1.62) g.fillRect(X(m) - 2, Zs(3.2), 4, Zs(2.05) - Zs(3.2));
  g.fillStyle = lin(g, 0, Zs(1.97) - 3, 0, Zs(1.97) + 3, [[0, "#FFFFFF"], [0.5, "#C9CED5"], [1, "#7E858F"]]);
  g.fillRect(Math.min(X(0.18), X(F - 3.3)), Zs(1.97) - 3, Math.abs(X(F - 3.3) - X(0.18)), 6);

  // Éclair argenté à l'avant : monte en diagonale et pointe vers l'arrière
  poly([[F - 1.3, 1.22], [F - 2.45, 2.92], [F - 4.7, 3.12], [F - 3.05, 2.6], [F - 2.15, 1.22]], lin(g, 0, Zs(3.06), 0, Zs(1.22), [[0, "#FFFFFF"], [1, "#D6DADF"]]));
  g.save(); g.strokeStyle = "rgba(0,0,0,.12)"; g.lineWidth = 1.5; g.beginPath();
  [[F - 1.3, 1.22], [F - 2.45, 2.92], [F - 4.7, 3.12], [F - 3.05, 2.6], [F - 2.15, 1.22]].forEach(([m, z], i) => (i ? g.lineTo(X(m), Zs(z)) : g.moveTo(X(m), Zs(z)))); g.closePath(); g.stroke(); g.restore();

  if (right) {
    // Porte avant (côté droit), vitrée, dans le masque noir
    g.strokeStyle = "#59606B"; g.lineWidth = 3; rr(g, Math.min(X(F - 1.9), X(F - 0.8)), Zs(3.1), Math.abs(X(F - 0.8) - X(F - 1.9)), Zs(0.32) - Zs(3.1), 8); g.stroke();
    g.fillStyle = P.black[0]; rr(g, Math.min(X(F - 1.86), X(F - 0.84)), Zs(1.22), Math.abs(X(F - 0.84) - X(F - 1.86)), Zs(0.36) - Zs(1.22), 6); g.fill();
  } else {
    // Vitre conducteur (contour discret) + petite trappe argentée
    g.strokeStyle = "#3A414B"; g.lineWidth = 3; rr(g, Math.min(X(F - 1.35), X(F - 0.35)), Zs(2.9), Math.abs(X(F - 0.35) - X(F - 1.35)), Zs(1.75) - Zs(2.9), 10); g.stroke();
    g.strokeStyle = P.line; g.lineWidth = 2; rr(g, Math.min(X(F - 1.15), X(F - 0.55)), Zs(0.95), Math.abs(X(F - 0.55) - X(F - 1.15)), Zs(0.55) - Zs(0.95), 4); g.stroke();
  }

  // Ligne de caisse + soutes à bagages
  const seamH = (z) => { g.fillStyle = "rgba(70,76,85,0.55)"; g.fillRect(0, Zs(z), SIDE_W, 1.6); g.fillStyle = "rgba(255,255,255,0.75)"; g.fillRect(0, Zs(z) + 1.6, SIDE_W, 1.2); };
  seamH(1.18); seamH(0.5);
  const bays = [1.15, 3.3, 5.0, 6.7, 8.4];
  for (const m of bays) {
    g.fillStyle = "rgba(70,76,85,0.55)"; g.fillRect(X(m) - 0.8, Zs(1.16), 1.6, Zs(0.52) - Zs(1.16));
    g.fillStyle = "rgba(255,255,255,0.7)"; g.fillRect(X(m) + (right ? 0.8 : -2), Zs(1.16), 1.2, Zs(0.52) - Zs(1.16));
  }
  // bas de caisse légèrement plus sombre (occlusion près du sol)
  g.fillStyle = lin(g, 0, Zs(0.5), 0, SIDE_H, [[0, "rgba(0,0,0,0)"], [1, "rgba(0,0,0,0.22)"]]);
  g.fillRect(0, Zs(0.5), SIDE_W, SIDE_H - Zs(0.5));
  g.fillStyle = "#4A515B";
  for (let i = 0; i < bays.length - 1; i++) { const mid = (bays[i] + bays[i + 1]) / 2; rr(g, X(mid) - 8, Zs(0.86) - 4, 16, 8, 3); g.fill(); }

  // Logo IUA + nom (sous les vitres, comme sur le car)
  const tz = 1.62, ty = Zs(tz);
  if (right) { iuaLogo(g, P, X(3.1), ty, 46); iuaName(g, P, X(4.55), ty + 1, 34); }
  else { iuaLogo(g, P, X(9.05), ty, 46); iuaName(g, P, X(7.6), ty + 1, 34); }
  // Marque du constructeur (petit, gris)
  g.save(); g.font = "700 11px Arial, sans-serif"; g.fillStyle = "#6B727C"; g.textBaseline = "middle";
  g.fillText("ZHONG TONG", right ? X(F - 4.55) : X(F - 3.75), Zs(1.86)); g.restore();

  // Flèche rose à deux pointes, vers l'arrière
  const pink = lin(g, X(3.6), 0, X(0.3), 0, [[0, P.pink[1]], [1, P.pink[0]]]);
  poly([[0.28, 1.93], [2.55, 1.42], [2.05, 1.36], [0.8, 1.58]], pink);          // grande lame (pointe en haut, vers l'arrière)
  poly([[0.62, 1.52], [4.4, 1.31], [1.45, 1.2]], pink);                          // longue lame basse vers l'avant

  // Feux de gabarit orange
  g.fillStyle = "#F08C00";
  for (const m of [0.6, 4.15, 7.55, F - 2.6]) { rr(g, X(m) - 6, Zs(0.72) - 4, 12, 8, 3); g.fill(); }

  // Passages de roues + jantes chromées
  const axles = right ? [385, 1117] : [283, 1015];
  for (const ax of axles) {
    g.fillStyle = "#2B3038"; g.beginPath(); g.arc(ax, 345, 66, Math.PI, 0); g.lineTo(ax + 66, SIDE_H); g.lineTo(ax - 66, SIDE_H); g.fill();
    rim(g, ax, 345);
  }
  return c;
}

function drawFrontIUA(P) {
  const [c, g] = canvasFor(END_W, END_H);
  silverBody(g, END_W, END_H);
  // Grand pare-brise noir (avec girouette intégrée en haut)
  g.fillStyle = P.black[0]; rr(g, 14, Ze(3.42), END_W - 28, Ze(1.5) - Ze(3.42), 28); g.fill();
  glass(g, P, 30, Ze(3.05), END_W - 60, Ze(1.6) - Ze(3.05), 22);
  g.save(); g.font = `700 26px "Consolas", "Courier New", monospace`; g.fillStyle = "#FDBA3B"; g.textAlign = "center"; g.textBaseline = "middle";
  g.shadowColor = "rgba(253,186,59,.5)"; g.shadowBlur = 7; g.fillText("IUA · CAMPUS", END_W / 2, (Ze(3.38) + Ze(3.1)) / 2); g.restore();
  g.strokeStyle = "#11151B"; g.lineWidth = 5; g.lineCap = "round";
  g.beginPath(); g.moveTo(160, Ze(1.66)); g.lineTo(265, Ze(2.4)); g.stroke();
  g.beginPath(); g.moveTo(420, Ze(1.66)); g.lineTo(525, Ze(2.4)); g.stroke();
  // Calandre chromée
  g.fillStyle = lin(g, 0, Ze(1.25), 0, Ze(0.7), [[0, "#F7F8FA"], [1, "#B8BEC6"]]); rr(g, END_W / 2 - 135, Ze(1.25), 270, Ze(0.68) - Ze(1.25), 12); g.fill();
  g.strokeStyle = "#7F8792"; g.lineWidth = 3;
  for (let k = 1; k < 6; k++) { const yy = Ze(1.25) + k * (Ze(0.68) - Ze(1.25)) / 6; g.beginPath(); g.moveTo(END_W / 2 - 120, yy); g.lineTo(END_W / 2 + 120, yy); g.stroke(); }
  g.save(); g.font = `900 26px "Arial Black", Arial, sans-serif`; g.fillStyle = P.blue; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("IUA", END_W / 2, Ze(1.38)); g.restore();
  // Phares (boîtier noir + LED)
  for (const s of [-1, 1]) {
    const hx = s < 0 ? 18 : END_W - 18 - 118;
    g.fillStyle = "#0E1218"; rr(g, hx, Ze(1.08), 118, Ze(0.8) - Ze(1.08), 14); g.fill();
    g.fillStyle = lin(g, hx, 0, hx + 118, 0, [[0, "#FFFFFF"], [1, "#D8E6F7"]]); rr(g, hx + 10, Ze(1.03), 70, Ze(0.86) - Ze(1.03), 9); g.fill();
    g.fillStyle = "#F08C00"; rr(g, hx + 86, Ze(1.02), 24, Ze(0.87) - Ze(1.02), 6); g.fill();
  }
  // Pare-chocs argenté + plaque
  g.fillStyle = "#AEB4BC"; g.fillRect(0, Ze(0.55), END_W, 5);
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 70, Ze(0.5), 140, 30, 4); g.fill();
  g.strokeStyle = "#1971C2"; g.lineWidth = 2; rr(g, END_W / 2 - 70, Ze(0.5), 140, 30, 4); g.stroke();
  g.save(); g.font = `700 18px "Consolas", monospace`; g.fillStyle = "#111"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("IUA · 01", END_W / 2, Ze(0.5) + 15); g.restore();
  return c;
}

function drawRearIUA(P) {
  const [c, g] = canvasFor(END_W, END_H);
  silverBody(g, END_W, END_H);
  // Lunette arrière noire
  g.fillStyle = P.black[0]; rr(g, 30, Ze(3.36), END_W - 60, Ze(2.15) - Ze(3.36), 20); g.fill();
  glass(g, P, 44, Ze(3.28), END_W - 88, Ze(2.25) - Ze(3.28), 16);
  // Logo IUA + nom
  iuaLogo(g, P, END_W / 2 - 40, Ze(1.82), 50);
  iuaName(g, P, END_W / 2, Ze(1.5), 22, "center");
  // Flèche rose (rappel des flancs)
  g.fillStyle = lin(g, 0, 0, END_W, 0, [[0, P.pink[1]], [1, P.pink[0]]]);
  g.beginPath(); g.moveTo(END_W - 60, Ze(1.32)); g.lineTo(END_W - 230, Ze(1.12)); g.lineTo(END_W - 150, Ze(1.12)); g.lineTo(END_W - 300, Ze(1.0)); g.lineTo(END_W - 120, Ze(1.0)); g.closePath(); g.fill();
  // Grille moteur
  g.fillStyle = "rgba(0,0,0,.10)"; rr(g, END_W / 2 - 150, Ze(0.95), 300, Ze(0.62) - Ze(0.95), 10); g.fill();
  g.strokeStyle = "#9AA1AA"; g.lineWidth = 2;
  for (let k = 1; k < 5; k++) { const yy = Ze(0.95) + k * (Ze(0.62) - Ze(0.95)) / 5; g.beginPath(); g.moveTo(END_W / 2 - 135, yy); g.lineTo(END_W / 2 + 135, yy); g.stroke(); }
  // Feux arrière verticaux
  for (const s of [-1, 1]) {
    const tx = s < 0 ? 12 : END_W - 12 - 42;
    g.fillStyle = "#0F141B"; rr(g, tx, Ze(2.05), 42, Ze(0.6) - Ze(2.05), 12); g.fill();
    g.fillStyle = lin(g, 0, Ze(2.0), 0, Ze(0.66), [[0, "#FF4D4D"], [0.65, "#D91E1E"], [1, "#F08C00"]]);
    rr(g, tx + 6, Ze(1.99), 30, Ze(0.66) - Ze(1.99), 9); g.fill();
  }
  // Pare-chocs + plaque
  g.fillStyle = "#AEB4BC"; g.fillRect(0, Ze(0.52), END_W, 5);
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 70, Ze(0.48), 140, 30, 4); g.fill();
  g.strokeStyle = "#1971C2"; g.lineWidth = 2; rr(g, END_W / 2 - 70, Ze(0.48), 140, 30, 4); g.stroke();
  g.save(); g.font = `700 18px "Consolas", monospace`; g.fillStyle = "#111"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("IUA · 01", END_W / 2, Ze(0.48) + 15); g.restore();
  return c;
}

// ---------------------------------------------------------------------------
// Style « blanc » : autocar moderne blanc brillant (inspiré de la photo fournie)
// — bandeau vitré noir, face avant noire, aile argentée, calandre chromée,
// phares LED à liseré orange, rétroviseurs blancs. Sans marque d'un constructeur.
// ---------------------------------------------------------------------------
PALETTES.blanc = { style: "coach", brand: "iua", blue: "#1971C2", blueLight: "#3A9BDC", pink: ["#F06AA8", "#D9488C"], amb: 0.5, tint: [1, 1, 1], bodyEnv: 0.6, roofEnv: 0.35, roof: [0xDA, 0xDE, 0xE3], hatch: [0xB4, 0xBA, 0xC2], ac: [0xD3, 0xD8, 0xDE], bullbar: true,
  mirror: [0xD1, 0xD6, 0xDC], glass: ["#06080B", "#1B2129"], noSheen: true, wing: ["#C3C9D0", "#9EA5AE"] };

function whiteBody(g, w, h) {
  g.fillStyle = lin(g, 0, 0, 0, h, [[0, "#E3E6EA"], [0.5, "#D2D7DD"], [0.82, "#BCC2CA"], [1, "#9BA2AC"]]);   // gris argenté métallisé clair
  g.fillRect(0, 0, w, h);
  let seed = 11;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < w * h / 14; i++) { g.fillStyle = rnd() > 0.5 ? "rgba(255,255,255,0.05)" : "rgba(80,86,94,0.03)"; g.fillRect(rnd() * w, rnd() * h, 1, 1); }
}
function seamV(g, x, y0, y1, right) {
  g.fillStyle = "rgba(90,96,105,0.55)"; g.fillRect(x - 0.8, y0, 1.6, y1 - y0);
  g.fillStyle = "rgba(255,255,255,0.9)"; g.fillRect(x + (right ? 0.8 : -2), y0, 1.2, y1 - y0);
}
function seamHz(g, x0, x1, y) {
  g.fillStyle = "rgba(90,96,105,0.5)"; g.fillRect(x0, y, x1 - x0, 1.6);
  g.fillStyle = "rgba(255,255,255,0.9)"; g.fillRect(x0, y + 1.6, x1 - x0, 1.2);
}

function drawSideCoach(P, right) {
  const [c, g] = canvasFor(SIDE_W, SIDE_H);
  const X = (m) => (right ? m * PX_M : SIDE_W - m * PX_M);
  const F = LEN;
  const poly = (pts, fill) => { g.beginPath(); pts.forEach(([m, z], i) => (i ? g.lineTo(X(m), Zs(z)) : g.moveTo(X(m), Zs(z)))); g.closePath(); g.fillStyle = fill; g.fill(); };
  const xs = (a, b) => [Math.min(X(a), X(b)), Math.abs(X(b) - X(a))];

  whiteBody(g, SIDE_W, SIDE_H);

  // Bandeau vitré noir (avec coin arrière arrondi) + partie avant noire qui descend
  const blk = lin(g, 0, Zs(3.34), 0, Zs(1.95), [[0, "#1D232B"], [0.35, "#0B0E12"], [1, "#05070A"]]);
  poly([[0.25, 3.28], [F, 3.3], [F, 1.3], [F - 1.55, 1.3], [F - 1.55, 1.98], [0.25, 1.98]], blk);
  // Montants (joints entre vitres, très discrets)
  g.fillStyle = "#20262E";
  for (let m = 1.85; m < F - 2.4; m += 1.68) g.fillRect(X(m) - 1.5, Zs(3.22), 3, Zs(2.03) - Zs(3.22));
  // Joint caoutchouc bas des vitres
  g.fillStyle = "#0A0C0F"; g.fillRect(xs(0.25, F - 1.55)[0], Zs(1.98), xs(0.25, F - 1.55)[1], 3);

  // Aile argentée : naît sous les vitres au milieu et s'élargit vers l'avant
  poly([[F - 6.4, 1.98], [F - 1.55, 2.32], [F - 1.55, 1.72], [F - 2.3, 1.74]],
    lin(g, X(F - 6.4), 0, X(F - 1.6), 0, [[0, P.wing[0]], [1, P.wing[1]]]));
  g.save(); g.globalAlpha = 0.5; g.fillStyle = "#FFFFFF"; g.fillRect(xs(F - 6.2, F - 1.6)[0], Zs(1.99) + 1, xs(F - 6.2, F - 1.6)[1], 1.2); g.restore();

  // Vitre de la partie avant (porte côté droit / vitre conducteur côté gauche) : reflet un peu plus clair
  glass(g, P, xs(F - 1.42, F - 0.2)[0], Zs(3.12), xs(F - 1.42, F - 0.2)[1], Zs(1.46) - Zs(3.12), 10);
  if (right) {
    // Porte du milieu (un vantail) + joints
    const [dx, dw] = xs(8.25, 9.1);
    seamV(g, dx, Zs(1.95), Zs(0.36), right); seamV(g, dx + dw, Zs(1.95), Zs(0.36), right);
    g.fillStyle = "#9AA1AA"; rr(g, dx + dw - 14, Zs(1.15), 6, 26, 2); g.fill();
  }

  // Panneaux de soutes (joints en relief) + ligne de caisse
  seamHz(g, 0, SIDE_W, Zs(1.42));
  seamHz(g, 0, SIDE_W, Zs(0.42));
  const bays = right ? [0.95, 2.6, 4.05, 6.4, 7.95] : [0.95, 2.6, 4.05, 5.6, 7.15, 8.75];
  for (const m of bays) seamV(g, X(m), Zs(1.4), Zs(0.44), right);
  // Poignées de soutes
  g.fillStyle = "#A7AEB6";
  for (let i = 0; i < bays.length - 1; i++) { const mid = (bays[i] + bays[i + 1]) / 2; if (Math.abs(mid - 3.3) < 0.1) continue; rr(g, X(mid) - 9, Zs(0.75), 18, 5, 2); g.fill(); }
  // Grille d'aération (près de la roue avant)
  { const [vx, vw] = xs(F - 3.75, F - 3.2); g.fillStyle = "#C5CAD0"; rr(g, vx, Zs(1.25), vw, Zs(0.85) - Zs(1.25), 3); g.fill();
    g.fillStyle = "#6E757E"; for (let k = 1; k < 7; k++) g.fillRect(vx + 3, Zs(1.25) + k * (Zs(0.85) - Zs(1.25)) / 7, vw - 6, 1.6); }

  // Feux de gabarit orange (avec reflet)
  for (const m of [0.55, 2.0, 4.6, 7.4, F - 2.55, F - 0.9]) {
    g.fillStyle = "#C2410C"; rr(g, X(m) - 6, Zs(1.08) - 4, 12, 9, 3); g.fill();
    g.fillStyle = "#FDBA74"; rr(g, X(m) - 4, Zs(1.08) - 3, 5, 3, 1.5); g.fill();
  }
  // Bas de caisse (occlusion près du sol)
  g.fillStyle = lin(g, 0, Zs(0.42), 0, SIDE_H, [[0, "rgba(0,0,0,0)"], [1, "rgba(0,0,0,0.3)"]]);
  g.fillRect(0, Zs(0.42), SIDE_W, SIDE_H - Zs(0.42));

  if (P.brand === "iua") {
    // Flèche rose à deux lames, vers l'arrière
    const pink = lin(g, X(4.0), 0, X(0.3), 0, [[0, P.pink[1]], [1, P.pink[0]]]);
    poly([[0.28, 1.93], [2.55, 1.46], [2.05, 1.44], [0.8, 1.62]], pink);
    poly([[0.62, 1.54], [4.3, 1.47], [1.45, 1.44]], pink);
    // Logo IUA étoilé + nom de l'institut, sous les vitres
    const ty = Zs(1.67);
    if (right) { iuaLogo(g, P, X(3.05), ty, 40); iuaName(g, P, X(4.25), ty + 1, 28); }
    else { iuaLogo(g, P, X(8.55), ty, 40); iuaName(g, P, X(7.35), ty + 1, 28); }
  }

  // Passages de roues + jantes
  const axles = right ? [385, 1117] : [283, 1015];
  for (const ax of axles) {
    g.fillStyle = "#1E232A"; g.beginPath(); g.arc(ax, 345, 66, Math.PI, 0); g.lineTo(ax + 66, SIDE_H); g.lineTo(ax - 66, SIDE_H); g.fill();
    g.strokeStyle = "rgba(255,255,255,0.6)"; g.lineWidth = 1.5; g.beginPath(); g.arc(ax, 345, 67.5, Math.PI, 0); g.stroke();
    rim(g, ax, 345);
  }
  return c;
}

function drawFrontCoach(P) {
  const [c, g] = canvasFor(END_W, END_H);
  whiteBody(g, END_W, END_H);
  // Face avant noire (pare-brise + masque) jusqu'à la calandre
  g.fillStyle = lin(g, 0, 0, 0, Ze(1.3), [[0, "#20262E"], [0.2, "#0B0E12"], [1, "#06080B"]]);
  rr(g, 0, 0, END_W, Ze(1.3), 0); g.fill();
  glass(g, P, 24, Ze(3.28), END_W - 48, Ze(1.72) - Ze(3.28), 20);
  g.fillStyle = "#06080B"; g.fillRect(END_W / 2 - 3, Ze(3.28), 6, Ze(1.72) - Ze(3.28));      // montant central
  g.strokeStyle = "#0E1116"; g.lineWidth = 5; g.lineCap = "round";                             // essuie-glaces
  g.beginPath(); g.moveTo(165, Ze(1.76)); g.lineTo(240, Ze(2.55)); g.stroke();
  g.beginPath(); g.moveTo(430, Ze(1.76)); g.lineTo(505, Ze(2.55)); g.stroke();
  // Prise d'air sous le pare-brise
  g.fillStyle = "#151A20"; rr(g, END_W / 2 - 140, Ze(1.62), 280, Ze(1.4) - Ze(1.62), 10); g.fill();
  g.strokeStyle = "#2A313A"; g.lineWidth = 2; for (let k = 1; k < 4; k++) { const yy = Ze(1.62) + k * (Ze(1.4) - Ze(1.62)) / 4; g.beginPath(); g.moveTo(END_W / 2 - 128, yy); g.lineTo(END_W / 2 + 128, yy); g.stroke(); }
  // Calandre chromée trapézoïdale
  g.save();
  g.beginPath(); g.moveTo(END_W / 2 - 150, Ze(1.27)); g.lineTo(END_W / 2 + 150, Ze(1.27)); g.lineTo(END_W / 2 + 118, Ze(0.78)); g.lineTo(END_W / 2 - 118, Ze(0.78)); g.closePath();
  g.fillStyle = lin(g, 0, Ze(1.27), 0, Ze(0.78), [[0, "#FFFFFF"], [0.5, "#C7CCD3"], [1, "#8E959E"]]); g.fill(); g.clip();
  g.fillStyle = "#59606A"; for (let k = 1; k < 8; k++) g.fillRect(0, Ze(1.27) + k * (Ze(0.78) - Ze(1.27)) / 8, END_W, 2.2);
  g.restore();
  g.fillStyle = "#E9ECEF"; g.beginPath(); g.ellipse(END_W / 2, Ze(1.1), 26, 18, 0, 0, Math.PI * 2); g.fill();     // emblème neutre
  g.strokeStyle = "#8E959E"; g.lineWidth = 3; g.beginPath(); g.ellipse(END_W / 2, Ze(1.1), 26, 18, 0, 0, Math.PI * 2); g.stroke();
  // Phares LED étirés + liseré orange
  for (const s of [-1, 1]) {
    g.save(); if (s > 0) { g.translate(END_W, 0); g.scale(-1, 1); }
    g.fillStyle = "#0E1218"; g.beginPath(); g.moveTo(10, Ze(1.22)); g.lineTo(150, Ze(1.12)); g.lineTo(140, Ze(0.9)); g.lineTo(14, Ze(0.95)); g.closePath(); g.fill();
    g.fillStyle = lin(g, 20, 0, 140, 0, [[0, "#FFFFFF"], [1, "#CFE0F5"]]);
    g.beginPath(); g.moveTo(22, Ze(1.16)); g.lineTo(80, Ze(1.12)); g.lineTo(78, Ze(0.98)); g.lineTo(24, Ze(1.0)); g.closePath(); g.fill();
    g.fillStyle = "#EEF4FB"; g.beginPath(); g.arc(110, Ze(1.03), 15, 0, Math.PI * 2); g.fill();
    g.strokeStyle = "#F97316"; g.lineWidth = 5; g.lineCap = "round"; g.beginPath(); g.moveTo(12, Ze(1.27)); g.lineTo(158, Ze(1.16)); g.stroke();
    g.fillStyle = "#D7DCE2"; g.beginPath(); g.arc(70, Ze(0.62), 13, 0, Math.PI * 2); g.fill();     // antibrouillard
    g.restore();
  }
  // Pare-chocs + plaque
  seamHz(g, 0, END_W, Ze(0.74));
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 66, Ze(0.6), 132, 28, 4); g.fill();
  g.strokeStyle = "#B7BDC4"; g.lineWidth = 2; rr(g, END_W / 2 - 66, Ze(0.6), 132, 28, 4); g.stroke();
  g.fillStyle = lin(g, 0, Ze(0.42), 0, END_H, [[0, "rgba(0,0,0,0)"], [1, "rgba(0,0,0,0.28)"]]); g.fillRect(0, Ze(0.42), END_W, END_H - Ze(0.42));
  return c;
}

function drawRearCoach(P) {
  const [c, g] = canvasFor(END_W, END_H);
  whiteBody(g, END_W, END_H);
  // Haut arrière noir (lunette) qui raccorde le bandeau des flancs
  g.fillStyle = lin(g, 0, 0, 0, Ze(1.98), [[0, "#20262E"], [0.3, "#0B0E12"], [1, "#06080B"]]);
  rr(g, 0, 0, END_W, Ze(1.98), 0); g.fill();
  glass(g, P, 40, Ze(3.25), END_W - 80, Ze(2.25) - Ze(3.25), 18);
  if (P.brand === "iua") { iuaLogo(g, P, END_W / 2 - 30, Ze(1.87), 34); }
  // Capot moteur (joints) + grille
  seamHz(g, 20, END_W - 20, Ze(1.75));
  seamV(g, 60, Ze(1.75), Ze(0.62), true); seamV(g, END_W - 60, Ze(1.75), Ze(0.62), true);
  g.fillStyle = "#C5CAD0"; rr(g, END_W / 2 - 130, Ze(1.5), 260, Ze(1.05) - Ze(1.5), 8); g.fill();
  g.fillStyle = "#6E757E"; for (let k = 1; k < 8; k++) g.fillRect(END_W / 2 - 122, Ze(1.5) + k * (Ze(1.05) - Ze(1.5)) / 8, 244, 1.8);
  // Feux arrière verticaux
  for (const s of [-1, 1]) {
    const tx = s < 0 ? 10 : END_W - 10 - 40;
    g.fillStyle = "#0F141B"; rr(g, tx, Ze(1.95), 40, Ze(0.7) - Ze(1.95), 12); g.fill();
    g.fillStyle = lin(g, 0, Ze(1.9), 0, Ze(0.76), [[0, "#FF4D4D"], [0.65, "#C81E1E"], [1, "#F97316"]]);
    rr(g, tx + 6, Ze(1.89), 28, Ze(0.76) - Ze(1.89), 9); g.fill();
  }
  // Pare-chocs + plaque
  seamHz(g, 0, END_W, Ze(0.66));
  g.fillStyle = "#FFFFFF"; rr(g, END_W / 2 - 66, Ze(0.6), 132, 28, 4); g.fill();
  g.strokeStyle = "#B7BDC4"; g.lineWidth = 2; rr(g, END_W / 2 - 66, Ze(0.6), 132, 28, 4); g.stroke();
  g.fillStyle = lin(g, 0, Ze(0.42), 0, END_H, [[0, "rgba(0,0,0,0)"], [1, "rgba(0,0,0,0.28)"]]); g.fillRect(0, Ze(0.42), END_W, END_H - Ze(0.42));
  return c;
}


    const PAL = PALETTES[paletteName] || PALETTES.blanc;
    const LIVERY = PAL.style === 'coach'
      ? { right: drawSideCoach(PAL, true), left: drawSideCoach(PAL, false), front: drawFrontCoach(PAL), rear: drawRearCoach(PAL) }
      : PAL.style === 'iua'
        ? { right: drawSideIUA(PAL, true), left: drawSideIUA(PAL, false), front: drawFrontIUA(PAL), rear: drawRearIUA(PAL) }
        : { right: drawSide(PAL, true), left: drawSide(PAL, false), front: drawFront(PAL), rear: drawRear(PAL) };
    return { parts: buildModel(), LIVERY: LIVERY, LEN: LEN, WID: WID, HGT: HGT, CREAM: CREAM };
  }

  /* ---------- Petites maths ---------- */
  function mul4(a, b) { // a*b, matrices 4x4 en colonnes
    const o = new Float32Array(16);
    for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) {
      o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
    }
    return o;
  }

  const VS = `
attribute vec3 aPos; attribute vec3 aNrm; attribute vec2 aUv;
uniform mat4 uMVP; uniform mat3 uNM;
varying vec3 vN; varying vec2 vUv; varying float vZ;
void main() {
  gl_Position = uMVP * vec4(aPos, 1.0);
  vN = normalize(uNM * aNrm); vUv = aUv; vZ = aPos.z;
}`;
  const FS = `
precision mediump float;
uniform sampler2D uTex; uniform float uHasTex; uniform vec3 uColor; uniform vec3 uSun;
uniform float uShine; uniform float uAlpha;
varying vec3 vN; varying vec2 vUv; varying float vZ;
void main() {
  if (uAlpha < 0.99) { gl_FragColor = vec4(0.0, 0.0, 0.0, uAlpha); return; }   // ombre au sol
  vec3 n = normalize(vN);
  float dif = max(0.0, dot(n, uSun));
  float ao = 0.74 + 0.26 * min(1.0, vZ / 1.3);
  vec3 base = uHasTex > 0.5 ? texture2D(uTex, vUv).rgb : uColor;
  vec3 col = base * (0.52 + 0.58 * dif) * ao + vec3(uShine * 0.18 * max(0.0, n.z));
  gl_FragColor = vec4(min(col, vec3(1.0)), 1.0);
}`;

  /**
   * Crée le calque Mapbox des cars 3D.
   * opts.getBuses() → [{ lngLat:[lng,lat], heading: degrés (0 = nord, sens horaire), visible: bool }]
   * opts.palette    → 'blanc' (défaut, logo IUA) | 'iua' | 'bleu' | 'nuit' | 'campus'
   * opts.lengthPx   → longueur minimale d'un car à l'écran (agrandi quand on dézoome), 48 par défaut
   */
  function createLayer(opts) {
    opts = opts || {};
    const lengthPx = opts.lengthPx === undefined ? 48 : opts.lengthPx;   // 0 = taille réelle (12,5 m)
    let map = null, prog = null, U = {}, A = {}, meshes = [], textures = {}, shadow = null, lib = null, vaoExt = null;

    function shader(gl, type, src) {
      const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
      return s;
    }
    function buf(gl, data, Type, target) {
      const b = gl.createBuffer(); gl.bindBuffer(target, b); gl.bufferData(target, new Type(data), gl.STATIC_DRAW); return b;
    }

    return {
      id: opts.id || 'unibus-cars-3d',
      type: 'custom',
      renderingMode: '3d',
      onAdd: function (m, gl) {
        map = m;
        lib = makeCarLib(opts.palette || 'blanc', opts.texScale || 1);
        prog = gl.createProgram();
        gl.attachShader(prog, shader(gl, gl.VERTEX_SHADER, VS));
        gl.attachShader(prog, shader(gl, gl.FRAGMENT_SHADER, FS));
        gl.linkProgram(prog);
        if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(prog));
        ['uMVP', 'uNM', 'uTex', 'uHasTex', 'uColor', 'uSun', 'uShine', 'uAlpha'].forEach(function (n) { U[n] = gl.getUniformLocation(prog, n); });
        A = { pos: gl.getAttribLocation(prog, 'aPos'), nrm: gl.getAttribLocation(prog, 'aNrm'), uv: gl.getAttribLocation(prog, 'aUv') };
        vaoExt = gl.getExtension('OES_vertex_array_object');
        meshes = lib.parts.map(function (p) {
          return { part: p, pos: buf(gl, p.p, Float32Array, gl.ARRAY_BUFFER), nrm: buf(gl, p.n, Float32Array, gl.ARRAY_BUFFER),
                   uv: buf(gl, p.uv, Float32Array, gl.ARRAY_BUFFER), idx: buf(gl, p.t, Uint16Array, gl.ELEMENT_ARRAY_BUFFER), count: p.t.length };
        });
        // Ombre de contact : rectangle sous le car
        const L = lib.LEN / 2 + 0.15, W = lib.WID / 2 + 0.12;
        shadow = { pos: buf(gl, [-L, -W, 0.02, L, -W, 0.02, L, W, 0.02, -L, W, 0.02], Float32Array, gl.ARRAY_BUFFER),
                   nrm: buf(gl, [0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1], Float32Array, gl.ARRAY_BUFFER),
                   uv: buf(gl, [0, 0, 0, 0, 0, 0, 0, 0], Float32Array, gl.ARRAY_BUFFER),
                   idx: buf(gl, [0, 1, 2, 0, 2, 3], Uint16Array, gl.ELEMENT_ARRAY_BUFFER), count: 6 };
        Object.keys(lib.LIVERY).forEach(function (k) {
          const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
          gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
          gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, lib.LIVERY[k]);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
          textures[k] = t;
        });
      },
      render: function (gl, matrix) {
        const list = (opts.getBuses ? opts.getBuses() : []).filter(function (b) { return b && b.visible !== false && b.lngLat; });
        if (!list.length || !prog) return;
        if (gl.bindVertexArray) gl.bindVertexArray(null); else if (vaoExt) vaoExt.bindVertexArrayOES(null);
        gl.useProgram(prog);
        gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.depthMask(true);
        gl.disable(gl.CULL_FACE);
        gl.enableVertexAttribArray(A.pos); gl.enableVertexAttribArray(A.nrm); gl.enableVertexAttribArray(A.uv);
        const sun = [-0.35, 0.45, 0.82], sl = Math.hypot(sun[0], sun[1], sun[2]);
        gl.uniform3f(U.uSun, sun[0] / sl, sun[1] / sl, sun[2] / sl);
        gl.activeTexture(gl.TEXTURE0); gl.uniform1i(U.uTex, 0);
        const zoom = map.getZoom();
        const draw = function (m) {
          gl.bindBuffer(gl.ARRAY_BUFFER, m.pos); gl.vertexAttribPointer(A.pos, 3, gl.FLOAT, false, 0, 0);
          gl.bindBuffer(gl.ARRAY_BUFFER, m.nrm); gl.vertexAttribPointer(A.nrm, 3, gl.FLOAT, false, 0, 0);
          gl.bindBuffer(gl.ARRAY_BUFFER, m.uv); gl.vertexAttribPointer(A.uv, 2, gl.FLOAT, false, 0, 0);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.idx); gl.drawElements(gl.TRIANGLES, m.count, gl.UNSIGNED_SHORT, 0);
        };
        list.forEach(function (b) {
          const mc = mapboxgl.MercatorCoordinate.fromLngLat(b.lngLat, 0);
          const mpp = 40075016.686 * Math.cos(b.lngLat[1] * Math.PI / 180) / (512 * Math.pow(2, zoom));
          const k = Math.max(1, (lengthPx * mpp) / lib.LEN);                  // agrandi quand on dézoome
          const s = mc.meterInMercatorCoordinateUnits() * k;
          const h = (b.heading || 0) * Math.PI / 180;
          const f = [Math.sin(h), -Math.cos(h), 0], l = [-Math.cos(h), -Math.sin(h), 0];   // avant / gauche (repère Mercator : y vers le sud)
          const M = new Float32Array([f[0] * s, f[1] * s, 0, 0, l[0] * s, l[1] * s, 0, 0, 0, 0, s, 0, mc.x, mc.y, mc.z, 1]);
          gl.uniformMatrix4fv(U.uMVP, false, mul4(matrix, M));
          gl.uniformMatrix3fv(U.uNM, false, new Float32Array([f[0], f[1], 0, l[0], l[1], 0, 0, 0, 1]));
          // ombre
          gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false);
          gl.uniform1f(U.uAlpha, 0.32); draw(shadow);
          gl.disable(gl.BLEND); gl.depthMask(true); gl.uniform1f(U.uAlpha, 1);
          meshes.forEach(function (m) {
            const p = m.part, tex = p.tex && textures[p.tex];
            gl.uniform1f(U.uHasTex, tex ? 1 : 0);
            if (tex) gl.bindTexture(gl.TEXTURE_2D, tex);
            const c = p.tex ? lib.CREAM : p.color;
            gl.uniform3f(U.uColor, c[0] / 255, c[1] / 255, c[2] / 255);
            gl.uniform1f(U.uShine, p.shine || 0);
            draw(m);
          });
        });
        gl.disableVertexAttribArray(A.pos); gl.disableVertexAttribArray(A.nrm); gl.disableVertexAttribArray(A.uv);
      }
    };
  }

  global.UniBusCar3D = { createLayer: createLayer, version: '1.0.0' };
})(window);
