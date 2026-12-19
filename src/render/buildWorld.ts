// Construit le décor 3D d'une zone à partir de ses données.
import * as THREE from 'three';
import { mulberry32, pick } from '../core/math';
import type { BuildingDef, PropDef } from '../world/types';
import { type Interior, WALL, type World } from '../world/World';
import { PALETTE as C } from './palette';
import { StaticBuilder, gableGeometry, hipGeometry, roundedBox } from './shapes';

export const CURB = 0.15;
const deg = (d: number) => (d * Math.PI) / 180;

export interface InteriorView {
  interior: Interior;
  /** Toit, mur de façade et enseigne : s'effacent quand on est dedans. */
  fade: THREE.Group;
  opacity: number;
}

export interface WorldView {
  root: THREE.Group;
  water: THREE.Mesh;
  interiors: InteriorView[];
}

export function buildWorld(world: World): WorldView {
  const z = world.zone;
  const sb = new StaticBuilder();
  const rng = mulberry32(42);
  const root = new THREE.Group();

  // Le plateau : la maquette posée sur la table.
  const pad = 4;
  sb.box(z.width / 2, -3, z.height / 2, z.width + pad * 2, 3, z.height + pad * 2, C.boardEdge, 0.8);
  sb.box(z.width / 2, -0.05, z.height / 2, z.width + pad * 2 - 0.4, 0.05, z.height + pad * 2 - 0.4, C.asphalt);

  // Marquage au sol : pointillés au milieu des rues.
  for (const r of z.roads) {
    if (r.dir === 'h') {
      for (let x = r.x + 1; x < r.x + r.w - 1; x += 3) sb.box(x + 0.75, 0, r.y + r.h / 2, 1.5, 0.02, 0.18, C.marking);
    } else {
      for (let y = r.y + 1; y < r.y + r.h - 1; y += 3) sb.box(r.x + r.w / 2, 0, y + 0.75, 0.18, 0.02, 1.5, C.marking);
    }
  }
  // Passages piétons : bandes blanches là où le chemin traverse la chaussée.
  for (const [a, b] of world.crossings) {
    const len = Math.hypot(b.x - a.x, b.y - a.y);
    const ang = Math.atan2(b.y - a.y, b.x - a.x);
    for (let d = 0.3; d < len; d += 0.75) {
      const x = a.x + Math.cos(ang) * d;
      const y = a.y + Math.sin(ang) * d;
      if (world.isSidewalk(x, y)) continue;
      sb.add(roundedBox(0.4, 0.02, 2.4, 0), C.marking, { x, y: 0.01, z: y, ry: -ang });
    }
  }

  // Sols : trottoirs et place surélevés, eau en contrebas.
  let water: THREE.Mesh | null = null;
  for (const g of z.ground) {
    if (g.kind === 'water') {
      sb.box(g.x + g.w / 2, -2.9, g.y + g.h / 2, g.w, 2.2, g.h, C.waterDeep);
      const geo = new THREE.PlaneGeometry(g.w, g.h, 1, 1);
      geo.rotateX(-Math.PI / 2);
      water = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ color: C.water, transparent: true, opacity: 0.92 }));
      water.position.set(g.x + g.w / 2, -0.55, g.y + g.h / 2);
      water.receiveShadow = true;
      root.add(water);
      // Mur du quai et garde-corps le long du bord nord de l'eau.
      sb.box(g.x + g.w / 2, -0.9, g.y + 0.25, g.w, 0.9 + CURB, 0.5, C.quayWall);
      for (let x = g.x + 1; x < g.x + g.w; x += 2) sb.cylinder(x, CURB, g.y - 0.15, 0.06, 0.06, 0.9, C.railing, 6);
      sb.box(g.x + g.w / 2, CURB + 0.85, g.y - 0.15, g.w - 1, 0.1, 0.12, C.railing, 0.04);
      continue;
    }
    const color = g.kind === 'plaza' ? C.plaza : g.kind === 'grass' ? C.leaves[0] : C.sidewalk;
    sb.box(g.x + g.w / 2, -0.2, g.y + g.h / 2, g.w, 0.2 + CURB, g.h, C.curb, 0.12);
    sb.box(g.x + g.w / 2, CURB - 0.02, g.y + g.h / 2, g.w - 0.3, 0.03, g.h - 0.3, color, 0);
    if (g.kind === 'plaza') {
      // Dallage clair en rosace.
      const cx = g.x + g.w / 2;
      const cy = g.y + g.h / 2;
      sb.cylinder(cx, CURB, cy, 6.5, 6.5, 0.02, C.plazaTile, 32);
      for (let i = 0; i < 4; i++) {
        const a = (i * Math.PI) / 2;
        sb.add(roundedBox(1.6, 0.02, g.w / 2 - 6.5, 0), C.plazaTile, {
          x: cx + (Math.cos(a) * (g.w / 2 + 6.5)) / 2,
          y: CURB + 0.01,
          z: cy + (Math.sin(a) * (g.h / 2 + 6.5)) / 2,
          ry: -a + Math.PI / 2,
        });
      }
    }
  }

  for (const b of z.buildings) addBuilding(sb, b, rng);
  for (const p of z.props) addProp(sb, p, rng);

  const interiors: InteriorView[] = [];
  for (const it of world.interiors) interiors.push(addInterior(sb, root, it));

  const mesh = sb.build(new THREE.MeshLambertMaterial({ vertexColors: true }));
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  root.add(mesh);

  return { root, water: water ?? new THREE.Mesh(), interiors };
}

function shade(hex: string, k: number): string {
  const c = new THREE.Color(hex);
  const hsl = { h: 0, s: 0, l: 0 };
  c.getHSL(hsl);
  c.setHSL(hsl.h, hsl.s, Math.max(0, Math.min(1, hsl.l * k)));
  return `#${c.getHexString()}`;
}

/** Fenêtres et porte sur une façade. side : n/s/e/w. */
function facade(
  sb: StaticBuilder,
  b: { x: number; y: number; w: number; h: number; height: number },
  side: 'n' | 's' | 'e' | 'w',
  door: boolean,
  accent: string,
): void {
  const horizontal = side === 'n' || side === 's';
  const len = horizontal ? b.w : b.h;
  const out = 0.06;
  const pos = (t: number, dz: number) => {
    // t : position le long du mur ; dz : décalage vers l'extérieur.
    switch (side) {
      case 's':
        return { x: b.x + t, z: b.y + b.h + dz, ry: 0 };
      case 'n':
        return { x: b.x + t, z: b.y - dz, ry: Math.PI };
      case 'e':
        return { x: b.x + b.w + dz, z: b.y + t, ry: Math.PI / 2 };
      case 'w':
        return { x: b.x - dz, z: b.y + t, ry: -Math.PI / 2 };
    }
  };
  const floors = Math.max(1, Math.floor((b.height - 0.8) / 2.6));
  const cols = Math.max(1, Math.floor((len - 1) / 2.4));
  const step = len / cols;
  const doorCol = door ? Math.floor(cols / 2) : -1;
  for (let f = 0; f < floors; f++) {
    for (let c = 0; c < cols; c++) {
      const t = step * (c + 0.5);
      if (f === 0 && c === doorCol) {
        const p = pos(t, out);
        sb.add(roundedBox(1.25, 2.25, 0.16, 0.06), C.windowFrame, { x: p.x, y: CURB + 1.12, z: p.z, ry: p.ry });
        const q = pos(t, out + 0.05);
        sb.add(roundedBox(1.0, 2.0, 0.14, 0.08), C.door, { x: q.x, y: CURB + 1.05, z: q.z, ry: q.ry });
        const a = pos(t, out + 0.45);
        sb.add(roundedBox(1.7, 0.14, 0.9, 0.06), accent, { x: a.x, y: CURB + 2.45, z: a.z, ry: a.ry });
        continue;
      }
      const y = CURB + 1.5 + f * 2.6;
      if (y + 0.7 > b.height) continue;
      const p = pos(t, out);
      sb.add(roundedBox(1.05, 1.3, 0.14, 0.07), C.windowFrame, { x: p.x, y, z: p.z, ry: p.ry });
      const q = pos(t, out + 0.05);
      sb.add(roundedBox(0.8, 1.05, 0.12, 0.06), C.glass, { x: q.x, y: y + 0.02, z: q.z, ry: q.ry });
      // Petit rebord fleuri une fenêtre sur trois.
      if ((c + f) % 3 === 1) {
        const r = pos(t, out + 0.18);
        sb.add(roundedBox(1.0, 0.22, 0.32, 0.08), C.woodDark, { x: r.x, y: y - 0.72, z: r.z, ry: r.ry });
        sb.add(roundedBox(0.9, 0.18, 0.26, 0.09), accent, { x: r.x, y: y - 0.52, z: r.z, ry: r.ry });
      }
    }
  }
}

function addBuilding(sb: StaticBuilder, b: BuildingDef, rng: () => number): void {
  const cx = b.x + b.w / 2;
  const cz = b.y + b.h / 2;
  sb.box(cx, 0, cz, b.w + 0.2, 0.6, b.h + 0.2, shade(b.color, 0.86), 0.12);
  sb.box(cx, 0.1, cz, b.w, b.height - 0.1, b.h, b.color, 0.28);
  for (const side of ['n', 's', 'e', 'w'] as const) facade(sb, b, side, b.door === side, b.roofColor);

  const top = b.height;
  const over = 0.35;
  if (b.roof === 'gable') {
    const alongX = b.w >= b.h;
    const len = (alongX ? b.w : b.h) + over * 2;
    const wid = (alongX ? b.h : b.w) + over * 2;
    const h = Math.min(3.2, wid * 0.42);
    sb.add(gableGeometry(len, wid, h), b.roofColor, { x: cx, y: top, z: cz, ry: alongX ? 0 : Math.PI / 2 });
    if (rng() < 0.6) sb.box(cx + (alongX ? b.w * 0.25 : 0), top + h * 0.3, cz + (alongX ? 0 : b.h * 0.25), 0.7, 1.4, 0.7, shade(b.color, 0.8), 0.1);
  } else if (b.roof === 'hip') {
    const h = Math.min(3.4, Math.min(b.w, b.h) * 0.45);
    sb.add(hipGeometry(b.w + over * 2, b.h + over * 2, h), b.roofColor, { x: cx, y: top, z: cz });
  } else {
    sb.box(cx, top - 0.05, cz, b.w + 0.3, 0.35, b.h + 0.3, b.roofColor, 0.12);
    sb.box(cx, top + 0.3, cz, b.w - 0.6, 0.05, b.h - 0.6, shade(b.roofColor, 1.15));
    sb.box(cx + b.w * 0.2, top + 0.3, cz - b.h * 0.15, 1.6, 1.0, 1.2, C.stone, 0.15);
    sb.cylinder(cx - b.w * 0.22, top + 0.3, cz + b.h * 0.1, 0.6, 0.6, 1.4, shade(b.roofColor, 0.9), 12);
  }
}

function addTree(sb: StaticBuilder, x: number, z: number, rng: () => number): void {
  const s = 0.9 + rng() * 0.3;
  sb.cylinder(x, CURB, z, 0.18 * s, 0.26 * s, 2.0 * s, C.trunk, 8);
  const g1 = pick(rng, C.leaves);
  const g2 = pick(rng, C.leaves);
  sb.sphere(x, 2.6 * s, z, 1.25 * s, g1, 0.9, 14);
  sb.sphere(x + 0.6 * s, 2.3 * s, z + 0.3 * s, 0.85 * s, g2, 0.9, 12);
  sb.sphere(x - 0.5 * s, 2.4 * s, z - 0.35 * s, 0.8 * s, g2, 0.9, 12);
  sb.sphere(x - 0.1 * s, 3.4 * s, z + 0.1 * s, 0.75 * s, g1, 0.9, 12);
}

function addProp(sb: StaticBuilder, p: PropDef, rng: () => number): void {
  const ry = -deg(p.rot ?? 0);
  const local = (lx: number, lz: number) => ({
    x: p.x + lx * Math.cos(ry) + lz * Math.sin(ry),
    z: p.y - lx * Math.sin(ry) + lz * Math.cos(ry),
  });
  switch (p.type) {
    case 'tree':
      addTree(sb, p.x, p.y, rng);
      break;
    case 'lamp':
      sb.cylinder(p.x, CURB, p.y, 0.22, 0.26, 0.3, C.metal, 10);
      sb.cylinder(p.x, CURB, p.y, 0.07, 0.09, 3.6, C.metal, 8);
      sb.sphere(p.x, CURB + 3.75, p.y, 0.32, C.lampGlow, 1, 12);
      sb.cylinder(p.x, CURB + 3.95, p.y, 0.05, 0.36, 0.22, C.metal, 10);
      break;
    case 'bench': {
      for (const lx of [-0.75, 0.75]) {
        const l = local(lx, 0);
        sb.add(roundedBox(0.12, 0.45, 0.5, 0.03), C.metal, { x: l.x, y: CURB + 0.22, z: l.z, ry });
      }
      const seat = local(0, 0);
      sb.add(roundedBox(1.8, 0.1, 0.55, 0.04), C.wood, { x: seat.x, y: CURB + 0.48, z: seat.z, ry });
      const back = local(0, -0.27);
      sb.add(roundedBox(1.8, 0.45, 0.08, 0.04), C.wood, { x: back.x, y: CURB + 0.8, z: back.z, ry });
      break;
    }
    case 'fountain': {
      const r = p.size ?? 3;
      sb.cylinder(p.x, CURB, p.y, r, r + 0.15, 0.6, C.stone, 32);
      sb.cylinder(p.x, CURB + 0.6, p.y, r - 0.25, r - 0.25, 0.02, C.water, 32);
      sb.cylinder(p.x, CURB, p.y, 0.45, 0.6, 1.8, C.stone, 16);
      sb.cylinder(p.x, CURB + 1.8, p.y, 1.1, 0.4, 0.35, C.stone, 20);
      sb.sphere(p.x, CURB + 2.35, p.y, 0.45, C.water, 1.3, 14);
      sb.sphere(p.x, CURB + 2.9, p.y, 0.22, C.white, 1, 10);
      break;
    }
    case 'flowerbed': {
      const r = p.size ?? 1;
      sb.cylinder(p.x, CURB, p.y, r, r, 0.4, C.stone, 18);
      sb.cylinder(p.x, CURB + 0.4, p.y, r - 0.12, r - 0.12, 0.04, '#a3876c', 18);
      for (let i = 0; i < 7; i++) {
        const a = (i / 7) * Math.PI * 2 + rng();
        const d = rng() * (r - 0.35);
        sb.sphere(p.x + Math.cos(a) * d, CURB + 0.62, p.y + Math.sin(a) * d, 0.22, i % 2 ? (p.color ?? C.coral) : C.leaves[1], 1, 8);
      }
      break;
    }
    case 'stall': {
      const color = p.color ?? C.coral;
      for (const [lx, lz] of [[-1.1, -0.7], [1.1, -0.7], [-1.1, 0.7], [1.1, 0.7]]) {
        const l = local(lx, lz);
        sb.cylinder(l.x, CURB, l.z, 0.05, 0.05, 2.2, C.woodDark, 6);
      }
      const t = local(0, 0);
      sb.add(roundedBox(2.4, 0.7, 1.4, 0.08), C.wood, { x: t.x, y: CURB + 0.6, z: t.z, ry });
      for (let i = 0; i < 6; i++) {
        const l = local(-1.0 + i * 0.4, 0);
        sb.add(roundedBox(0.4, 0.12, 1.8, 0.05), i % 2 ? C.white : color, { x: l.x, y: CURB + 2.25, z: l.z, ry });
      }
      for (let i = 0; i < 8; i++) {
        const l = local(-0.9 + (i % 4) * 0.6, i < 4 ? -0.3 : 0.3);
        sb.sphere(l.x, CURB + 1.08, l.z, 0.17, pick(rng, ['#ff8a7a', '#ffd25e', '#9ad97e', '#ffa95e']), 1, 8);
      }
      break;
    }
    case 'busStop': {
      const back = local(0, -0.35);
      sb.add(roundedBox(3, 2.1, 0.12, 0.05), C.glass, { x: back.x, y: CURB + 1.15, z: back.z, ry });
      const roof = local(0, 0.1);
      sb.add(roundedBox(3.3, 0.14, 1.3, 0.06), C.metal, { x: roof.x, y: CURB + 2.3, z: roof.z, ry });
      for (const lx of [-1.5, 1.5]) {
        const l = local(lx, -0.35);
        sb.cylinder(l.x, CURB, l.z, 0.06, 0.06, 2.3, C.metal, 6);
      }
      const seat = local(0, -0.12);
      sb.add(roundedBox(2.2, 0.1, 0.4, 0.04), C.wood, { x: seat.x, y: CURB + 0.5, z: seat.z, ry });
      const sign = local(1.9, 0.2);
      sb.cylinder(sign.x, CURB, sign.z, 0.05, 0.05, 2.6, C.metal, 6);
      sb.add(new THREE.CylinderGeometry(0.4, 0.4, 0.08, 16), '#ffd25e', { x: sign.x, y: CURB + 2.7, z: sign.z, rx: Math.PI / 2, ry });
      break;
    }
    case 'barrier': {
      const size = p.size ?? 4;
      const n = Math.max(2, Math.round(size / 0.8));
      for (let i = 0; i < n; i++) {
        const l = local(-size / 2 + (i + 0.5) * (size / n), 0);
        sb.add(roundedBox(size / n - 0.02, 0.35, 0.12, 0.04), i % 2 ? C.white : C.coral, { x: l.x, y: 0.75, z: l.z, ry });
      }
      for (const lx of [-size / 2 + 0.2, size / 2 - 0.2, 0]) {
        const l = local(lx, 0);
        sb.add(roundedBox(0.12, 1.0, 0.5, 0.04), C.metal, { x: l.x, y: 0.5, z: l.z, ry });
      }
      break;
    }
    case 'bollard':
      sb.cylinder(p.x, CURB, p.y, 0.16, 0.2, 0.8, C.metal, 10);
      sb.sphere(p.x, CURB + 0.8, p.y, 0.16, C.metal, 1, 8);
      break;
    case 'kiosk': {
      const r = p.size ?? 1.2;
      sb.cylinder(p.x, CURB, p.y, r, r, 2.2, p.color ?? C.coral, 16);
      sb.cylinder(p.x, CURB + 2.2, p.y, 0.2, r + 0.35, 0.9, C.white, 16);
      sb.sphere(p.x, CURB + 3.15, p.y, 0.18, C.coral, 1, 8);
      break;
    }
  }
}

function addInterior(sb: StaticBuilder, root: THREE.Group, it: Interior): InteriorView {
  const d = it.def;
  const fade = new THREE.Group();
  root.add(fade);
  const wallMat = new THREE.MeshLambertMaterial({ color: d.color });
  const fadeMats: THREE.MeshLambertMaterial[] = [];
  const fadeMat = (color: string) => {
    const m = new THREE.MeshLambertMaterial({ color, transparent: true });
    fadeMats.push(m);
    return m;
  };
  const frontWallMat = fadeMat(d.color);

  // Sol à carreaux
  const tile = 1;
  for (let x = it.inner.x; x < it.inner.x + it.inner.w - 0.01; x += tile) {
    for (let y = it.inner.y; y < it.inner.y + it.inner.h - 0.01; y += tile) {
      const w = Math.min(tile, it.inner.x + it.inner.w - x);
      const h = Math.min(tile, it.inner.y + it.inner.h - y);
      const odd = (Math.round(x - it.inner.x) + Math.round(y - it.inner.y)) % 2;
      sb.box(x + w / 2, CURB - 0.02, y + h / 2, w, 0.04, h, odd ? '#f3e9ff' : '#fffaf3');
    }
  }
  sb.box(d.x + d.w / 2, 0, d.y + d.h / 2, d.w + 0.2, 0.3, d.h + 0.2, '#d8cbe6', 0.1);

  // Murs : façade côté porte → s'efface ; les autres restent (maison de poupée).
  for (const w of it.walls) {
    const mesh = new THREE.Mesh(roundedBox(w.w, d.height, w.h, 0.08), w.side === d.door.side ? frontWallMat : wallMat);
    mesh.position.set(w.x + w.w / 2, d.height / 2, w.y + w.h / 2);
    mesh.castShadow = mesh.receiveShadow = true;
    (w.side === d.door.side ? fade : root).add(mesh);
  }
  // Linteau au-dessus de la porte
  const horizontal = d.door.side === 'n' || d.door.side === 's';
  const doorCx = it.doorOutside.x;
  const doorCy = it.doorOutside.y;
  const wallY = d.door.side === 's' ? d.y + d.h - WALL / 2 : d.door.side === 'n' ? d.y + WALL / 2 : doorCy;
  const wallX = d.door.side === 'e' ? d.x + d.w - WALL / 2 : d.door.side === 'w' ? d.x + WALL / 2 : doorCx;
  const lintel = new THREE.Mesh(
    roundedBox(horizontal ? d.door.width + 0.2 : WALL, d.height - 2.4, horizontal ? WALL : d.door.width + 0.2, 0.05),
    frontWallMat,
  );
  lintel.position.set(wallX, 2.4 + (d.height - 2.4) / 2, wallY);
  fade.add(lintel);

  // Store rayé au-dessus de la porte
  const out = d.door.side === 's' ? 1 : d.door.side === 'n' ? -1 : 0;
  for (let i = 0; i < 7; i++) {
    const m = new THREE.Mesh(roundedBox(0.5, 0.12, 1.2, 0.04), fadeMat(i % 2 ? C.white : d.roofColor));
    m.position.set(doorCx - 1.5 + i * 0.5, 2.75, wallY + out * 0.6);
    m.rotation.x = out * 0.25;
    m.castShadow = true;
    fade.add(m);
  }

  // Enseigne peinte (texture dessinée en code)
  if (d.sign) {
    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 96;
    const g = canvas.getContext('2d')!;
    const paint = () => {
      g.clearRect(0, 0, 512, 96);
      g.fillStyle = d.roofColor;
      g.beginPath();
      g.roundRect(4, 4, 504, 88, 40);
      g.fill();
      g.fillStyle = '#fffaf3';
      g.font = '700 58px Fredoka, "Arial Rounded MT Bold", system-ui, sans-serif';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      g.fillText(d.sign!, 256, 52);
    };
    paint();
    const tex = new THREE.CanvasTexture(canvas);
    // La police arrive parfois après la construction : on repeint l'enseigne.
    document.fonts?.ready.then(() => {
      paint();
      tex.needsUpdate = true;
    });
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 4;
    const signMat = new THREE.MeshBasicMaterial({ map: tex, transparent: true });
    fadeMats.push(signMat as unknown as THREE.MeshLambertMaterial);
    const sign = new THREE.Mesh(new THREE.PlaneGeometry(5, 0.94), signMat);
    sign.position.set(doorCx, d.height - 0.6, wallY + out * 0.2);
    if (out < 0) sign.rotation.y = Math.PI;
    fade.add(sign);
  }

  // Toit plat avec rebord
  const roof = new THREE.Mesh(roundedBox(d.w + 0.4, 0.35, d.h + 0.4, 0.12), fadeMat(d.roofColor));
  roof.position.set(d.x + d.w / 2, d.height + 0.17, d.y + d.h / 2);
  roof.castShadow = true;
  fade.add(roof);

  // Mobilier
  for (const f of d.furniture) {
    const cx = f.x + f.w / 2;
    const cz = f.y + f.h / 2;
    if (f.kind === 'shelf') {
      sb.box(cx, CURB, cz, f.w, 1.7, f.h, C.wood, 0.06);
      for (let level = 0; level < 3; level++) {
        for (let k = 0; k < Math.floor(f.h / 0.5); k++) {
          const color = ['#ff9fb2', '#ffd27a', '#8fd6c9', '#b9a4f0', '#9fc8ff'][(k + level * 2) % 5];
          sb.box(cx, CURB + 0.25 + level * 0.52, f.y + 0.25 + k * 0.5, f.w + 0.12, 0.34, 0.38, color, 0.05);
        }
      }
    } else if (f.kind === 'fridge') {
      sb.box(cx, CURB, cz, f.w, 2.1, f.h, C.white, 0.1);
      sb.box(cx - f.w / 2 - 0.02, CURB + 0.2, cz, 0.06, 1.7, f.h - 0.4, C.glass, 0.03);
    } else {
      sb.box(cx, CURB, cz, f.w, 1.0, f.h, '#ffb3a7', 0.1);
      sb.box(cx, CURB + 1.0, cz, f.w + 0.1, 0.08, f.h + 0.1, C.white, 0.04);
      sb.box(cx + f.w * 0.3, CURB + 1.08, cz, 0.6, 0.35, 0.45, C.metal, 0.06);
    }
  }

  fade.userData.mats = fadeMats;
  return { interior: it, fade, opacity: 1 };
}
