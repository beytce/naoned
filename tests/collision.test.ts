import { describe, expect, it } from 'vitest';
import { StaticGrid, pushOut, resolveCircle } from '../src/physics/collision';

describe('collisions', () => {
  it('sort un cercle d’un rectangle par le côté le plus proche', () => {
    const p = pushOut(1.2, 5, 0.5, { kind: 'rect', x: 0, y: 0, w: 10, h: 10 });
    expect(p).not.toBeNull();
    expect(p!.dx).toBeCloseTo(-1.7);
  });

  it('ne pousse pas quand il n’y a pas contact', () => {
    expect(pushOut(-1, 5, 0.5, { kind: 'rect', x: 0, y: 0, w: 10, h: 10 })).toBeNull();
    expect(pushOut(3, 0, 0.5, { kind: 'circle', x: 0, y: 0, r: 2 })).toBeNull();
  });

  it('bloque contre un mur en laissant glisser le long', () => {
    const grid = new StaticGrid();
    grid.add({ kind: 'rect', x: 0, y: 0, w: 1, h: 10 });
    const r = resolveCircle(1.2, 5, 0.35, grid);
    expect(r.hit).toBe(true);
    expect(r.x).toBeCloseTo(1.35);
    expect(r.y).toBeCloseTo(5);
  });
});
