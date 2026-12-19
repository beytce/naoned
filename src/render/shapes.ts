// Outils de modelage : formes douces et arrondies, fusionnées en un seul objet pour rester fluide sur mobile.
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';

const tmpColor = new THREE.Color();
const tmpMatrix = new THREE.Matrix4();
const tmpQuat = new THREE.Quaternion();
const tmpEuler = new THREE.Euler();

const geoCache = new Map<string, THREE.BufferGeometry>();

/** Boîte aux coins arrondis (géométrie partagée par taille). */
export function roundedBox(w: number, h: number, d: number, radius = 0.12, segments = 2): THREE.BufferGeometry {
  const r = Math.min(radius, w / 2 - 0.001, h / 2 - 0.001, d / 2 - 0.001);
  const key = `rb:${w.toFixed(3)}:${h.toFixed(3)}:${d.toFixed(3)}:${r.toFixed(3)}:${segments}`;
  let g = geoCache.get(key);
  if (!g) {
    g = r > 0.005 ? new RoundedBoxGeometry(w, h, d, segments, r) : new THREE.BoxGeometry(w, h, d);
    geoCache.set(key, g);
  }
  return g;
}

export interface Placement {
  x: number;
  y: number;
  z: number;
  /** Rotation autour de la verticale, en radians (convention three.js). */
  ry?: number;
  rx?: number;
  rz?: number;
  sx?: number;
  sy?: number;
  sz?: number;
}

/**
 * Accumule des formes colorées (couleur par sommet) puis les fusionne en un seul maillage :
 * tout le décor fixe d'une zone se dessine en un seul appel.
 */
export class StaticBuilder {
  private parts: THREE.BufferGeometry[] = [];

  add(geo: THREE.BufferGeometry, color: string, p: Placement): void {
    let g = geo.index ? geo.toNonIndexed() : geo.clone();
    for (const name of Object.keys(g.attributes)) {
      if (name !== 'position' && name !== 'normal') g.deleteAttribute(name);
    }
    tmpEuler.set(p.rx ?? 0, p.ry ?? 0, p.rz ?? 0);
    tmpQuat.setFromEuler(tmpEuler);
    tmpMatrix.compose(
      new THREE.Vector3(p.x, p.y, p.z),
      tmpQuat,
      new THREE.Vector3(p.sx ?? 1, p.sy ?? 1, p.sz ?? 1),
    );
    g.applyMatrix4(tmpMatrix);
    tmpColor.set(color); // déjà converti dans l'espace de travail linéaire
    const n = g.attributes.position.count;
    const colors = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      colors[i * 3] = tmpColor.r;
      colors[i * 3 + 1] = tmpColor.g;
      colors[i * 3 + 2] = tmpColor.b;
    }
    g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    this.parts.push(g);
  }

  /** Boîte posée : (x, z) centre au sol, y0 = bas de la boîte. */
  box(x: number, y0: number, z: number, w: number, h: number, d: number, color: string, radius = 0, ry = 0): void {
    this.add(roundedBox(w, h, d, radius), color, { x, y: y0 + h / 2, z, ry });
  }

  cylinder(x: number, y0: number, z: number, rTop: number, rBottom: number, h: number, color: string, seg = 14): void {
    this.add(cached(`cyl:${rTop}:${rBottom}:${h}:${seg}`, () => new THREE.CylinderGeometry(rTop, rBottom, h, seg)), color, {
      x,
      y: y0 + h / 2,
      z,
    });
  }

  sphere(x: number, y: number, z: number, r: number, color: string, sy = 1, seg = 12): void {
    this.add(cached(`sph:${r}:${seg}`, () => new THREE.SphereGeometry(r, seg, Math.max(6, seg - 4))), color, {
      x,
      y,
      z,
      sy,
    });
  }

  get size(): number {
    return this.parts.length;
  }

  build(material: THREE.Material): THREE.Mesh {
    const merged = this.parts.length ? mergeGeometries(this.parts, false) : new THREE.BufferGeometry();
    for (const p of this.parts) p.dispose();
    this.parts = [];
    merged.computeBoundingSphere();
    return new THREE.Mesh(merged, material);
  }
}

export function cached(key: string, make: () => THREE.BufferGeometry): THREE.BufferGeometry {
  let g = geoCache.get(key);
  if (!g) {
    g = make();
    geoCache.set(key, g);
  }
  return g;
}

const matCache = new Map<string, THREE.MeshLambertMaterial>();

/** Matériau mat partagé par couleur (pour les objets animés). */
export function mat(color: string): THREE.MeshLambertMaterial {
  let m = matCache.get(color);
  if (!m) {
    m = new THREE.MeshLambertMaterial({ color });
    matCache.set(color, m);
  }
  return m;
}

/** Prisme triangulaire (toit à deux pentes) : faîte le long de l'axe X. */
export function gableGeometry(length: number, width: number, height: number): THREE.BufferGeometry {
  return cached(`gable:${length}:${width}:${height}`, () => {
    const shape = new THREE.Shape();
    shape.moveTo(-width / 2, 0);
    shape.lineTo(width / 2, 0);
    shape.lineTo(0, height);
    shape.lineTo(-width / 2, 0);
    const g = new THREE.ExtrudeGeometry(shape, { depth: length, bevelEnabled: false });
    g.translate(0, 0, -length / 2);
    g.rotateY(Math.PI / 2);
    return g;
  });
}

/** Pyramide à base rectangulaire (toit à quatre pans). */
export function hipGeometry(w: number, d: number, h: number): THREE.BufferGeometry {
  return cached(`hip:${w}:${d}:${h}`, () => {
    const g = new THREE.ConeGeometry(Math.SQRT1_2, 1, 4, 1);
    g.rotateY(Math.PI / 4);
    g.scale(w, h, d);
    g.translate(0, h / 2, 0);
    return g;
  });
}
