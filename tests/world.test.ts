import { describe, expect, it } from 'vitest';
import { NPC_RADIUS } from '../src/entities/Npc';
import { PLAYER_RADIUS } from '../src/entities/Player';
import { pushOut } from '../src/physics/collision';
import { World } from '../src/world/World';
import { carillon } from '../src/world/zones/carillon';

const world = new World(carillon);
const blocked = (x: number, y: number, r: number) =>
  world.grid.query(x, y, r).some((c) => pushOut(x, y, r, c) !== null);

describe('zone du Carillon', () => {
  it('le joueur apparaît dans un endroit libre', () => {
    expect(blocked(carillon.spawn.x, carillon.spawn.y, PLAYER_RADIUS)).toBe(false);
  });

  it('chaque chemin de passant est praticable', () => {
    for (const n of world.nodes.values()) {
      for (const id of n.links) {
        const m = world.nodes.get(id)!;
        expect(world.clearPath(n, m, NPC_RADIUS), `${n.id} → ${m.id}`).toBe(true);
      }
    }
  });

  it('tous les chemins sont reliés entre eux', () => {
    const start = world.nodes.keys().next().value!;
    const seen = new Set([start]);
    const todo = [start];
    while (todo.length) for (const l of world.nodes.get(todo.pop()!)!.links) if (!seen.has(l)) seen.add(l), todo.push(l);
    expect(seen.size).toBe(world.nodes.size);
  });

  it('les véhicules sont garés dans un endroit libre', () => {
    for (const v of carillon.vehicles) expect(blocked(v.x, v.y, 0.9), v.id).toBe(false);
  });

  it('on peut entrer dans la supérette à pied', () => {
    const it = world.interiors[0];
    const inside = { x: it.doorOutside.x, y: it.inner.y + it.inner.h - 0.8 };
    expect(world.clearPath(it.doorOutside, inside, PLAYER_RADIUS)).toBe(true);
    expect(world.interiorAt(inside.x, inside.y)).toBe(it);
  });

  it('la voiture ne passe pas par la porte', () => {
    const it = world.interiors[0];
    const inside = { x: it.doorOutside.x, y: it.inner.y + it.inner.h - 1.2 };
    expect(world.clearPath(it.doorOutside, inside, 0.95)).toBe(false);
  });
});
