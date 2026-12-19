// Collisions en 2D vue de dessus : cercles (personnages, voitures) contre rectangles et cercles.
// Aucune dépendance à l'affichage : testable seul.

export interface RectCollider {
  kind: 'rect';
  x: number;
  y: number;
  w: number;
  h: number;
  /** Étiquette libre (ex. 'wall', 'water') pour les réactions. */
  tag?: string;
}

export interface CircleCollider {
  kind: 'circle';
  x: number;
  y: number;
  r: number;
  tag?: string;
}

export type Collider = RectCollider | CircleCollider;

export interface Push {
  dx: number;
  dy: number;
}

/** Vecteur qui sort le cercle (x, y, r) du collider, ou null s'il n'y a pas contact. */
export function pushOut(x: number, y: number, r: number, c: Collider): Push | null {
  if (c.kind === 'circle') {
    const dx = x - c.x;
    const dy = y - c.y;
    const min = r + c.r;
    const d2 = dx * dx + dy * dy;
    if (d2 >= min * min) return null;
    const d = Math.sqrt(d2);
    if (d < 1e-6) return { dx: min, dy: 0 };
    const k = (min - d) / d;
    return { dx: dx * k, dy: dy * k };
  }
  const cx = Math.max(c.x, Math.min(x, c.x + c.w));
  const cy = Math.max(c.y, Math.min(y, c.y + c.h));
  const dx = x - cx;
  const dy = y - cy;
  const d2 = dx * dx + dy * dy;
  if (d2 > 1e-12) {
    if (d2 >= r * r) return null;
    const d = Math.sqrt(d2);
    const k = (r - d) / d;
    return { dx: dx * k, dy: dy * k };
  }
  // Centre à l'intérieur du rectangle : sortir par le côté le plus proche.
  const left = x - c.x;
  const right = c.x + c.w - x;
  const top = y - c.y;
  const bottom = c.y + c.h - y;
  const m = Math.min(left, right, top, bottom);
  if (m === left) return { dx: -(left + r), dy: 0 };
  if (m === right) return { dx: right + r, dy: 0 };
  if (m === top) return { dx: 0, dy: -(top + r) };
  return { dx: 0, dy: bottom + r };
}

/** Grille spatiale pour ne tester que les obstacles proches. */
export class StaticGrid {
  private cells = new Map<number, Collider[]>();
  readonly all: Collider[] = [];

  constructor(private readonly cell = 8) {}

  private key(cx: number, cy: number): number {
    return (cx + 1000) * 4096 + (cy + 1000);
  }

  add(c: Collider): void {
    this.all.push(c);
    const [x0, y0, x1, y1] =
      c.kind === 'rect' ? [c.x, c.y, c.x + c.w, c.y + c.h] : [c.x - c.r, c.y - c.r, c.x + c.r, c.y + c.r];
    for (let cx = Math.floor(x0 / this.cell); cx <= Math.floor(x1 / this.cell); cx++) {
      for (let cy = Math.floor(y0 / this.cell); cy <= Math.floor(y1 / this.cell); cy++) {
        const k = this.key(cx, cy);
        let list = this.cells.get(k);
        if (!list) this.cells.set(k, (list = []));
        list.push(c);
      }
    }
  }

  query(x: number, y: number, r: number, out: Collider[] = []): Collider[] {
    out.length = 0;
    const seen = new Set<Collider>();
    for (let cx = Math.floor((x - r) / this.cell); cx <= Math.floor((x + r) / this.cell); cx++) {
      for (let cy = Math.floor((y - r) / this.cell); cy <= Math.floor((y + r) / this.cell); cy++) {
        const list = this.cells.get(this.key(cx, cy));
        if (!list) continue;
        for (const c of list) {
          if (!seen.has(c)) {
            seen.add(c);
            out.push(c);
          }
        }
      }
    }
    return out;
  }
}

export interface Resolution {
  x: number;
  y: number;
  /** Poussée totale appliquée (direction = normale du choc). */
  dx: number;
  dy: number;
  hit: boolean;
}

const scratch: Collider[] = [];

/**
 * Sort un cercle de tous les obstacles fixes et des obstacles mobiles donnés.
 * Quelques passes suffisent pour les coins.
 */
export function resolveCircle(
  x: number,
  y: number,
  r: number,
  grid: StaticGrid,
  extra: readonly Collider[] = [],
): Resolution {
  let px = x;
  let py = y;
  let hit = false;
  for (let pass = 0; pass < 3; pass++) {
    let moved = false;
    const near = grid.query(px, py, r + 0.5, scratch);
    for (const list of [near, extra]) {
      for (const c of list) {
        const p = pushOut(px, py, r, c);
        if (p) {
          px += p.dx;
          py += p.dy;
          moved = hit = true;
        }
      }
    }
    if (!moved) break;
  }
  return { x: px, y: py, dx: px - x, dy: py - y, hit };
}

export function pointInRect(x: number, y: number, r: { x: number; y: number; w: number; h: number }): boolean {
  return x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h;
}
