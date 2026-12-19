// Véhicule : conduite arcade avec un peu d'inertie, collisions par deux cercles (avant / arrière).
import { clamp } from '../core/math';
import { type CircleCollider, type StaticGrid, resolveCircle } from '../physics/collision';
import type { VehicleDef } from '../world/types';

export interface DriveControls {
  /** -1 (frein / marche arrière) … 1 (accélérer). */
  throttle: number;
  /** -1 (gauche) … 1 (droite). */
  steer: number;
  handbrake: boolean;
}

export interface VehicleSpec {
  maxSpeed: number;
  maxReverse: number;
  accel: number;
  brake: number;
  reverseAccel: number;
  /** Vitesse de rotation max (rad/s). */
  turnRate: number;
  halfLength: number;
  radius: number;
}

export const BULLE: VehicleSpec = {
  maxSpeed: 15,
  maxReverse: 5,
  accel: 8,
  brake: 20,
  reverseAccel: 6,
  turnRate: 2.3,
  halfLength: 0.95,
  radius: 0.95,
};

export class Vehicle {
  readonly id: string;
  readonly model: VehicleDef['model'];
  readonly color: string;
  readonly spec: VehicleSpec;
  x: number;
  y: number;
  /** Cap en radians : 0 = est, π/2 = sud. */
  heading: number;
  /** Vitesse signée le long du cap (m/s). */
  speed = 0;
  /** Braquage lissé (-1…1), pour l'affichage des roues. */
  steer = 0;
  /** Glisse visuelle (frein à main). */
  slip = 0;
  /** Force du dernier choc (pour secouer la caméra), décroît. */
  impact = 0;
  occupied = false;

  readonly circles: [CircleCollider, CircleCollider];

  constructor(def: VehicleDef, spec: VehicleSpec = BULLE) {
    this.id = def.id;
    this.model = def.model;
    this.color = def.color;
    this.spec = spec;
    this.x = def.x;
    this.y = def.y;
    this.heading = (def.heading * Math.PI) / 180;
    this.circles = [
      { kind: 'circle', x: 0, y: 0, r: spec.radius, tag: 'vehicle' },
      { kind: 'circle', x: 0, y: 0, r: spec.radius, tag: 'vehicle' },
    ];
    this.syncCircles();
  }

  get forwardX(): number {
    return Math.cos(this.heading);
  }
  get forwardY(): number {
    return Math.sin(this.heading);
  }

  syncCircles(): void {
    const hl = this.spec.halfLength;
    this.circles[0].x = this.x + this.forwardX * hl;
    this.circles[0].y = this.y + this.forwardY * hl;
    this.circles[1].x = this.x - this.forwardX * hl;
    this.circles[1].y = this.y - this.forwardY * hl;
  }

  update(dt: number, c: DriveControls | null, grid: StaticGrid): void {
    const s = this.spec;
    const throttle = c?.throttle ?? 0;
    const steerIn = c?.steer ?? 0;
    const handbrake = c ? c.handbrake : true; // garée = frein serré

    // Accélération / freinage
    if (throttle > 0.05) {
      if (this.speed < -0.2) this.speed += s.brake * throttle * dt;
      else this.speed += s.accel * throttle * (1 - (this.speed / s.maxSpeed) * 0.6) * dt;
    } else if (throttle < -0.05) {
      if (this.speed > 0.2) this.speed += s.brake * throttle * dt;
      else this.speed += s.reverseAccel * throttle * dt;
    } else {
      const drag = 2.5 + Math.abs(this.speed) * 0.08;
      this.speed -= Math.sign(this.speed) * Math.min(Math.abs(this.speed), drag * dt);
    }
    if (handbrake) {
      this.speed -= Math.sign(this.speed) * Math.min(Math.abs(this.speed), (c ? 9 : 30) * dt);
    }
    this.speed = clamp(this.speed, -s.maxReverse, s.maxSpeed);

    // Direction : on ne tourne qu'en roulant, un peu moins vite à grande vitesse.
    this.steer += (steerIn - this.steer) * Math.min(1, dt * 8);
    const v = this.speed;
    const grip = clamp(Math.abs(v) / 3.5, 0, 1) * (1 - (Math.abs(v) / s.maxSpeed) * 0.35);
    const turnBoost = handbrake && c ? 1.6 : 1;
    this.heading += this.steer * s.turnRate * grip * Math.sign(v) * turnBoost * dt;
    this.slip += ((handbrake && c && Math.abs(v) > 4 ? this.steer * 0.35 : 0) - this.slip) * Math.min(1, dt * 6);

    // Déplacement
    this.x += this.forwardX * v * dt;
    this.y += this.forwardY * v * dt;
    this.syncCircles();
    this.collide(grid);
    this.impact = Math.max(0, this.impact - dt * 3);
  }

  private collide(grid: StaticGrid): void {
    let px = 0;
    let py = 0;
    for (const circle of this.circles) {
      const r = resolveCircle(circle.x + px, circle.y + py, circle.r, grid);
      if (r.hit) {
        px += r.dx;
        py += r.dy;
      }
    }
    if (px === 0 && py === 0) return;
    this.x += px;
    this.y += py;
    this.syncCircles();
    // Réponse au choc : on retire la vitesse qui rentre dans l'obstacle, avec un petit rebond.
    const len = Math.hypot(px, py);
    const nx = px / len;
    const ny = py / len;
    const vx = this.forwardX * this.speed;
    const vy = this.forwardY * this.speed;
    const vn = vx * nx + vy * ny;
    if (vn < 0) {
      const strength = -vn;
      const rvx = vx - 1.25 * vn * nx;
      const rvy = vy - 1.25 * vn * ny;
      this.speed = (rvx * this.forwardX + rvy * this.forwardY) * 0.8;
      if (strength > 2) this.impact = Math.min(1, strength / 12);
    }
  }

  /** Côté gauche (conducteur) : vecteur unitaire. */
  leftSide(): { x: number; y: number } {
    return { x: this.forwardY, y: -this.forwardX };
  }
}
