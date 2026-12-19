// Personnages façon figurine : grosse tête, petit corps, membres ronds.
import * as THREE from 'three';
import type { NpcLook } from '../entities/Npc';
import { cached, mat } from './shapes';

/** Les personnages sont un peu plus grands que nature, comme des figurines. */
export const CHARACTER_SCALE = 1.25;

export interface CharacterLook extends NpcLook {
  backpack?: string;
}

export interface CharacterView {
  root: THREE.Group;
  /** Pivot de chute (bascule en arrière). */
  pivot: THREE.Group;
  body: THREE.Group;
  legL: THREE.Object3D;
  legR: THREE.Object3D;
  armL: THREE.Object3D;
  armR: THREE.Object3D;
  phase: number;
}

const capsule = (r: number, l: number) => cached(`cap:${r}:${l}`, () => new THREE.CapsuleGeometry(r, l, 4, 10));
const sphere = (r: number) => cached(`csph:${r}`, () => new THREE.SphereGeometry(r, 16, 12));
const halfSphere = (r: number) =>
  cached(`chalf:${r}`, () => new THREE.SphereGeometry(r, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2));

function mesh(geo: THREE.BufferGeometry, color: string, x = 0, y = 0, z = 0): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat(color));
  m.position.set(x, y, z);
  m.castShadow = true;
  return m;
}

/** Le modèle regarde vers +X (convention : cap 0 = est). */
export function createCharacter(look: CharacterLook): CharacterView {
  const root = new THREE.Group();
  const pivot = new THREE.Group();
  const body = new THREE.Group();
  root.add(pivot);
  pivot.add(body);

  const legL = new THREE.Group();
  const legR = new THREE.Group();
  for (const [leg, z] of [[legL, -0.1], [legR, 0.1]] as const) {
    leg.position.set(0, 0.36, z);
    leg.add(mesh(capsule(0.085, 0.16), look.pants, 0, -0.14, 0));
    leg.add(mesh(sphere(0.1), '#4a4458', 0.04, -0.3, 0));
    body.add(leg);
  }
  body.add(mesh(capsule(0.2, 0.22), look.shirt, 0, 0.6, 0));

  const armL = new THREE.Group();
  const armR = new THREE.Group();
  for (const [arm, z] of [[armL, -0.25], [armR, 0.25]] as const) {
    arm.position.set(0, 0.76, z);
    arm.add(mesh(capsule(0.065, 0.16), look.shirt, 0, -0.13, 0));
    arm.add(mesh(sphere(0.075), look.skin, 0, -0.27, 0));
    body.add(arm);
  }

  const head = new THREE.Group();
  head.position.set(0, 1.12, 0);
  body.add(head);
  head.add(mesh(sphere(0.3), look.skin));
  for (const z of [-0.1, 0.1]) head.add(mesh(sphere(0.045), '#2f2a3a', 0.27, 0.02, z));
  head.add(mesh(sphere(0.05), '#ffb3a7', 0.27, -0.09, 0.17));
  head.add(mesh(sphere(0.05), '#ffb3a7', 0.27, -0.09, -0.17));

  const hair = mat(look.hair);
  const cap = new THREE.Mesh(halfSphere(0.315), hair);
  cap.castShadow = true;
  cap.rotation.z = 0.35;
  cap.position.set(-0.02, 0.02, 0);
  switch (look.hairStyle) {
    case 'short':
      head.add(cap);
      break;
    case 'bun':
      head.add(cap);
      head.add(mesh(sphere(0.13), look.hair, -0.15, 0.3, 0));
      break;
    case 'long': {
      head.add(cap);
      const back = mesh(capsule(0.2, 0.25), look.hair, -0.17, -0.12, 0);
      back.scale.set(0.6, 1, 1.25);
      head.add(back);
      break;
    }
    case 'cap': {
      const c = new THREE.Mesh(halfSphere(0.32), mat(look.shirt));
      c.castShadow = true;
      c.position.y = 0.04;
      head.add(c);
      const brim = mesh(cached('brim', () => new THREE.CylinderGeometry(0.2, 0.2, 0.04, 16)), look.shirt, 0.25, 0.06, 0);
      brim.scale.set(1.3, 1, 1.2);
      head.add(brim);
      break;
    }
    case 'beret': {
      head.add(cap);
      const b = mesh(cached('beret', () => new THREE.CylinderGeometry(0.28, 0.3, 0.1, 18)), '#e9897d', -0.03, 0.27, 0);
      b.rotation.z = 0.2;
      head.add(b);
      break;
    }
  }

  if (look.backpack) {
    const bag = mesh(cached('bag', () => new THREE.CapsuleGeometry(0.14, 0.12, 4, 8)), look.backpack, -0.22, 0.65, 0);
    bag.scale.set(0.8, 1, 1.2);
    body.add(bag);
  }

  root.scale.setScalar(look.scale * CHARACTER_SCALE);
  return { root, pivot, body, legL, legR, armL, armR, phase: Math.random() * 10 };
}

/** Anime la marche (selon la vitesse) et la chute (0 debout … 1 à terre). */
export function animateCharacter(v: CharacterView, speed: number, dt: number, fall = 0, wave = 0): void {
  const moving = Math.min(1, speed / 2);
  v.phase += dt * (4 + speed * 2.4);
  const s = Math.sin(v.phase) * 0.7 * moving;
  v.legL.rotation.z = s;
  v.legR.rotation.z = -s;
  v.armL.rotation.z = -s * 0.9;
  v.armR.rotation.z = s * 0.9 + wave * (1.8 + Math.sin(v.phase * 2) * 0.3);
  v.armR.rotation.x = -wave * 0.4;
  v.body.position.y = Math.abs(Math.cos(v.phase)) * 0.06 * moving;
  v.body.rotation.z = -0.08 * Math.min(1, speed / 6);
  v.pivot.rotation.z = (fall * Math.PI) / 2.1;
  v.pivot.position.y = fall * 0.15;
}
