// Transforme les données d'une zone en monde jouable : obstacles, chemins, intérieurs.
import { type Collider, type RectCollider, StaticGrid, pointInRect, pushOut } from '../physics/collision';
import type { InteriorDef, Point, PropDef, Rect, ZoneDef } from './types';

export interface WalkGraphNode extends Point {
  id: string;
  links: string[];
}

export interface Interior {
  def: InteriorDef;
  /** Espace intérieur (sans les murs). */
  inner: Rect;
  /** Murs (avec l'ouverture de la porte). */
  walls: Array<RectCollider & { side: 'n' | 's' | 'e' | 'w' }>;
  /** Point juste devant la porte, dehors. */
  doorOutside: Point;
}

export const WALL = 0.3;

/** Tourne un décalage local de `rot` degrés (0 = rien). Multiples de 90 attendus pour les rectangles. */
export function rotateLocal(lx: number, ly: number, rotDeg: number): Point {
  const a = (rotDeg * Math.PI) / 180;
  const c = Math.cos(a);
  const s = Math.sin(a);
  return { x: lx * c - ly * s, y: lx * s + ly * c };
}

function rectAround(cx: number, cy: number, w: number, h: number, rot = 0, tag?: string): RectCollider {
  const quarter = Math.round(rot / 90) % 2 !== 0;
  const W = quarter ? h : w;
  const H = quarter ? w : h;
  return { kind: 'rect', x: cx - W / 2, y: cy - H / 2, w: W, h: H, tag };
}

/** Obstacles d'un objet du décor (null si on passe à travers). */
export function propColliders(p: PropDef): Collider[] {
  const rot = p.rot ?? 0;
  switch (p.type) {
    case 'tree':
      return [{ kind: 'circle', x: p.x, y: p.y, r: 0.45, tag: 'tree' }];
    case 'lamp':
      return [{ kind: 'circle', x: p.x, y: p.y, r: 0.16, tag: 'lamp' }];
    case 'bollard':
      return [{ kind: 'circle', x: p.x, y: p.y, r: 0.2, tag: 'bollard' }];
    case 'fountain':
      return [{ kind: 'circle', x: p.x, y: p.y, r: p.size ?? 3, tag: 'fountain' }];
    case 'flowerbed':
      return [{ kind: 'circle', x: p.x, y: p.y, r: p.size ?? 1, tag: 'flowerbed' }];
    case 'kiosk':
      return [{ kind: 'circle', x: p.x, y: p.y, r: p.size ?? 1.2, tag: 'kiosk' }];
    case 'bench':
      return [rectAround(p.x, p.y, 1.8, 0.6, rot, 'bench')];
    case 'stall':
      return [rectAround(p.x, p.y, 2.4, 1.6, rot, 'stall')];
    case 'barrier':
      return [rectAround(p.x, p.y, p.size ?? 4, 0.4, rot, 'barrier')];
    case 'busStop': {
      // Le dos de l'abri : à l'opposé de la direction où il regarde.
      const back = rotateLocal(0, -0.35, rot);
      return [rectAround(p.x + back.x, p.y + back.y, 3, 0.3, rot, 'busStop')];
    }
  }
}

function buildInterior(def: InteriorDef): Interior {
  const { x, y, w, h } = def;
  const t = WALL;
  const walls: Interior['walls'] = [];
  const sides: Array<{ side: 'n' | 's' | 'e' | 'w'; r: Rect }> = [
    { side: 'n', r: { x, y, w, h: t } },
    { side: 's', r: { x, y: y + h - t, w, h: t } },
    { side: 'w', r: { x, y, w: t, h } },
    { side: 'e', r: { x: x + w - t, y, w: t, h } },
  ];
  let doorOutside: Point = { x: x + w / 2, y: y + h + 1 };
  for (const { side, r } of sides) {
    if (side !== def.door.side) {
      walls.push({ kind: 'rect', ...r, tag: 'wall', side });
      continue;
    }
    const horizontal = side === 'n' || side === 's';
    const len = horizontal ? r.w : r.h;
    const start = (horizontal ? r.x : r.y) + len * def.door.at - def.door.width / 2;
    const end = start + def.door.width;
    if (horizontal) {
      walls.push({ kind: 'rect', x: r.x, y: r.y, w: start - r.x, h: r.h, tag: 'wall', side });
      walls.push({ kind: 'rect', x: end, y: r.y, w: r.x + r.w - end, h: r.h, tag: 'wall', side });
      doorOutside = { x: (start + end) / 2, y: side === 's' ? y + h + 0.8 : y - 0.8 };
    } else {
      walls.push({ kind: 'rect', x: r.x, y: r.y, w: r.w, h: start - r.y, tag: 'wall', side });
      walls.push({ kind: 'rect', x: r.x, y: end, w: r.w, h: r.y + r.h - end, tag: 'wall', side });
      doorOutside = { x: side === 'e' ? x + w + 0.8 : x - 0.8, y: (start + end) / 2 };
    }
  }
  return { def, inner: { x: x + t, y: y + t, w: w - 2 * t, h: h - 2 * t }, walls, doorOutside };
}

export class World {
  readonly grid = new StaticGrid(8);
  readonly nodes = new Map<string, WalkGraphNode>();
  readonly crossings: Array<[Point, Point]> = [];
  readonly interiors: Interior[];
  private readonly walkable: Rect[];

  constructor(readonly zone: ZoneDef) {
    const { width: W, height: H } = zone;
    // Bords de la zone
    for (const r of [
      { x: -2, y: -2, w: W + 4, h: 2 },
      { x: -2, y: H, w: W + 4, h: 2 },
      { x: -2, y: 0, w: 2, h: H },
      { x: W, y: 0, w: 2, h: H },
    ]) {
      this.grid.add({ kind: 'rect', ...r, tag: 'bounds' });
    }
    for (const b of zone.buildings) this.grid.add({ kind: 'rect', x: b.x, y: b.y, w: b.w, h: b.h, tag: 'building' });
    for (const g of zone.ground) if (g.kind === 'water') this.grid.add({ kind: 'rect', x: g.x, y: g.y, w: g.w, h: g.h, tag: 'water' });
    for (const r of zone.extraWalls ?? []) this.grid.add({ kind: 'rect', ...r, tag: 'wall' });
    for (const p of zone.props) for (const c of propColliders(p)) this.grid.add(c);

    this.interiors = zone.interiors.map(buildInterior);
    for (const it of this.interiors) {
      for (const w of it.walls) this.grid.add(w);
      for (const f of it.def.furniture) this.grid.add({ kind: 'rect', x: f.x, y: f.y, w: f.w, h: f.h, tag: f.kind });
      if (it.def.keeper) this.grid.add({ kind: 'circle', x: it.def.keeper.x, y: it.def.keeper.y, r: 0.35, tag: 'keeper' });
    }

    this.walkable = zone.ground.filter((g) => g.kind === 'sidewalk' || g.kind === 'plaza');

    for (const n of zone.walk.nodes) this.nodes.set(n.id, { ...n, links: [] });
    for (const raw of zone.walk.links) {
      const [a, b, mark] = raw.trim().split(/\s+/);
      const na = this.nodes.get(a);
      const nb = this.nodes.get(b);
      if (!na || !nb) throw new Error(`Chemin inconnu dans la zone ${zone.id} : "${raw}"`);
      na.links.push(b);
      nb.links.push(a);
      if (mark === '=') this.crossings.push([na, nb]);
    }
  }

  /** Trottoir ou place (là où les passants se sentent en sécurité). */
  isSidewalk(x: number, y: number): boolean {
    return this.walkable.some((r) => pointInRect(x, y, r));
  }

  interiorAt(x: number, y: number): Interior | null {
    return this.interiors.find((it) => pointInRect(x, y, it.inner)) ?? null;
  }

  /** Vrai si un cercle de rayon r peut aller en ligne droite de a à b sans rien heurter. */
  clearPath(a: Point, b: Point, r = 0.3): boolean {
    const len = Math.hypot(b.x - a.x, b.y - a.y);
    const steps = Math.max(1, Math.ceil(len / 0.5));
    const near: Collider[] = [];
    for (let i = 0; i <= steps; i++) {
      const x = a.x + ((b.x - a.x) * i) / steps;
      const y = a.y + ((b.y - a.y) * i) / steps;
      for (const c of this.grid.query(x, y, r, near)) if (pushOut(x, y, r, c)) return false;
    }
    return true;
  }

  /** Point de chemin le plus proche, de préférence atteignable en ligne droite. */
  nearestNode(x: number, y: number, mustBeVisible = false): WalkGraphNode {
    const sorted = [...this.nodes.values()]
      .map((n) => ({ n, d: (n.x - x) ** 2 + (n.y - y) ** 2 }))
      .sort((a, b) => a.d - b.d);
    if (mustBeVisible) {
      for (const { n } of sorted.slice(0, 6)) if (this.clearPath({ x, y }, n)) return n;
    }
    return sorted[0].n;
  }
}
