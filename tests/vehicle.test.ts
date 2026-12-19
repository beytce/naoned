import { describe, expect, it } from 'vitest';
import { Vehicle } from '../src/entities/Vehicle';
import { StaticGrid } from '../src/physics/collision';

const make = () => new Vehicle({ id: 'v', model: 'bulle', x: 10, y: 10, heading: 0, color: '#fff' });

describe('véhicule', () => {
  it('accélère tout droit vers l’est', () => {
    const v = make();
    const grid = new StaticGrid();
    for (let i = 0; i < 60; i++) v.update(1 / 60, { throttle: 1, steer: 0, handbrake: false }, grid);
    expect(v.speed).toBeGreaterThan(5);
    expect(v.x).toBeGreaterThan(12);
    expect(v.y).toBeCloseTo(10);
  });

  it('ne tourne pas à l’arrêt et tourne en roulant', () => {
    const v = make();
    const grid = new StaticGrid();
    v.update(0.1, { throttle: 0, steer: 1, handbrake: false }, grid);
    expect(v.heading).toBeCloseTo(0);
    for (let i = 0; i < 90; i++) v.update(1 / 60, { throttle: 1, steer: 1, handbrake: false }, grid);
    expect(v.heading).toBeGreaterThan(0.3);
  });

  it('s’arrête contre un mur sans le traverser', () => {
    const v = make();
    const grid = new StaticGrid();
    grid.add({ kind: 'rect', x: 16, y: 0, w: 2, h: 20 });
    for (let i = 0; i < 240; i++) v.update(1 / 60, { throttle: 1, steer: 0, handbrake: false }, grid);
    expect(v.x + v.spec.halfLength + v.spec.radius).toBeLessThanOrEqual(16.01);
  });

  it('une voiture sans conducteur s’immobilise', () => {
    const v = make();
    v.speed = 10;
    const grid = new StaticGrid();
    for (let i = 0; i < 60; i++) v.update(1 / 60, null, grid);
    expect(v.speed).toBe(0);
  });
});
