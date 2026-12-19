// La Bulle : petite citadine ronde. Le modèle regarde vers +X.
import * as THREE from 'three';
import type { Vehicle } from '../entities/Vehicle';
import { PALETTE as C } from './palette';
import { cached, mat, roundedBox } from './shapes';

export interface VehicleView {
  root: THREE.Group;
  body: THREE.Group;
  frontWheels: THREE.Group[];
  wheels: THREE.Mesh[];
  spin: number;
}

function part(geo: THREE.BufferGeometry, color: string, x: number, y: number, z: number): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat(color));
  m.position.set(x, y, z);
  m.castShadow = true;
  return m;
}

export function createVehicle(v: Vehicle): VehicleView {
  const root = new THREE.Group();
  const body = new THREE.Group();
  root.add(body);
  const color = v.color;

  body.add(part(roundedBox(3.0, 0.75, 1.7, 0.32, 3), color, 0, 0.62, 0));
  body.add(part(roundedBox(1.75, 0.7, 1.5, 0.3, 3), C.glass, -0.2, 1.25, 0));
  body.add(part(roundedBox(1.55, 0.14, 1.45, 0.07, 2), color, -0.25, 1.62, 0));
  // Montants entre les vitres
  for (const x of [-0.95, 0.55]) body.add(part(roundedBox(0.12, 0.62, 1.52, 0.05), color, x, 1.25, 0));
  // Pare-chocs
  body.add(part(roundedBox(0.25, 0.28, 1.6, 0.12), C.white, 1.45, 0.42, 0));
  body.add(part(roundedBox(0.25, 0.28, 1.6, 0.12), C.white, -1.45, 0.42, 0));
  // Phares et feux
  const light = cached('vlight', () => new THREE.SphereGeometry(0.15, 12, 8));
  for (const z of [-0.55, 0.55]) {
    body.add(part(light, '#fffbe0', 1.48, 0.72, z));
    body.add(part(light, '#ff8a8a', -1.48, 0.72, z));
  }
  // Petite antenne à pompon
  body.add(part(cached('ant', () => new THREE.CylinderGeometry(0.02, 0.02, 0.5, 4)), C.metal, -0.8, 1.9, 0.5));
  body.add(part(cached('pompon', () => new THREE.SphereGeometry(0.09, 10, 8)), C.coral, -0.8, 2.15, 0.5));

  const wheelGeo = cached('wheel', () => {
    const g = new THREE.CylinderGeometry(0.36, 0.36, 0.32, 16);
    g.rotateX(Math.PI / 2);
    return g;
  });
  const hubGeo = cached('hub', () => {
    const g = new THREE.CylinderGeometry(0.16, 0.16, 0.34, 10);
    g.rotateX(Math.PI / 2);
    return g;
  });
  const frontWheels: THREE.Group[] = [];
  const wheels: THREE.Mesh[] = [];
  for (const x of [1.0, -1.0]) {
    for (const z of [-0.78, 0.78]) {
      const holder = new THREE.Group();
      holder.position.set(x, 0.36, z);
      const w = part(wheelGeo, '#4a4560', 0, 0, 0);
      w.add(part(hubGeo, C.white, 0, 0, 0));
      holder.add(w);
      root.add(holder);
      wheels.push(w);
      if (x > 0) frontWheels.push(holder);
    }
  }
  return { root, body, frontWheels, wheels, spin: 0 };
}

export function syncVehicle(view: VehicleView, v: Vehicle, dt: number): void {
  view.root.position.set(v.x, 0, v.y);
  view.root.rotation.y = -v.heading;
  for (const fw of view.frontWheels) fw.rotation.y = -v.steer * 0.5;
  view.spin += (v.speed * dt) / 0.36;
  for (const w of view.wheels) w.rotation.z = -view.spin;
  // Roulis et tangage façon jouet
  const roll = -v.steer * Math.min(1, Math.abs(v.speed) / 10) * 0.12;
  view.body.rotation.x += (roll - view.body.rotation.x) * Math.min(1, dt * 8);
  view.body.rotation.y = v.slip;
  view.body.position.y = Math.sin(performance.now() / 90) * 0.012 * Math.min(1, Math.abs(v.speed));
}
