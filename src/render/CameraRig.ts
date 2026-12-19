// Caméra qui suit le joueur, vue du dessus inclinée, avec un peu d'avance dans la direction du mouvement.
import * as THREE from 'three';
import { damp } from '../core/math';

export interface CameraGoal {
  x: number;
  y: number;
  /** Vitesse (repère carte) pour regarder un peu devant. */
  vx: number;
  vy: number;
  mode: 'foot' | 'car' | 'inside';
  shake: number;
}

export class CameraRig {
  private fx = 0;
  private fz = 0;
  private dist = 31;
  private leadX = 0;
  private leadZ = 0;
  private readonly pitch = (54 * Math.PI) / 180;

  constructor(private readonly camera: THREE.PerspectiveCamera) {}

  snap(x: number, y: number): void {
    this.fx = x;
    this.fz = y;
    this.leadX = this.leadZ = 0;
  }

  update(g: CameraGoal, dt: number): { x: number; z: number } {
    const lead = g.mode === 'car' ? 0.55 : g.mode === 'inside' ? 0 : 0.35;
    this.leadX = damp(this.leadX, g.vx * lead, 3, dt);
    this.leadZ = damp(this.leadZ, g.vy * lead, 3, dt);
    this.fx = damp(this.fx, g.x + this.leadX, 6, dt);
    this.fz = damp(this.fz, g.y + this.leadZ, 6, dt);
    const speed = Math.hypot(g.vx, g.vy);
    const wanted = g.mode === 'car' ? 38 + speed * 0.6 : g.mode === 'inside' ? 22 : 31;
    // Téléphone en portrait : on recule pour voir assez de rue autour de soi.
    const portrait = this.camera.aspect < 1 ? 1.3 : 1;
    this.dist = damp(this.dist, wanted * portrait, 2.5, dt);

    const sh = g.shake * 0.35;
    const ox = (Math.random() - 0.5) * sh;
    const oz = (Math.random() - 0.5) * sh;
    this.camera.position.set(
      this.fx + ox,
      Math.sin(this.pitch) * this.dist,
      this.fz + Math.cos(this.pitch) * this.dist + oz,
    );
    this.camera.lookAt(this.fx + ox, 0.8, this.fz + oz);
    return { x: this.fx, z: this.fz };
  }
}
