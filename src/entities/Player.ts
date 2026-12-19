// Le joueur à pied. Quand il conduit, c'est le véhicule qui bouge et le joueur suit.
import { damp, turnTowards } from '../core/math';
import { type Collider, type StaticGrid, resolveCircle } from '../physics/collision';
import type { Vehicle } from './Vehicle';

export const PLAYER_RADIUS = 0.35;
const WALK = 3.2;
const RUN = 6.2;

export class Player {
  x: number;
  y: number;
  /** Direction du regard, radians (0 = est). */
  facing: number;
  vx = 0;
  vy = 0;
  vehicle: Vehicle | null = null;

  constructor(x: number, y: number, facingDeg: number) {
    this.x = x;
    this.y = y;
    this.facing = (facingDeg * Math.PI) / 180;
  }

  get speed(): number {
    return Math.hypot(this.vx, this.vy);
  }

  update(
    dt: number,
    move: { x: number; y: number },
    run: boolean,
    grid: StaticGrid,
    extra: readonly Collider[],
  ): void {
    if (this.vehicle) {
      this.x = this.vehicle.x;
      this.y = this.vehicle.y;
      this.facing = this.vehicle.heading;
      this.vx = this.vy = 0;
      return;
    }
    const max = run ? RUN : WALK;
    this.vx = damp(this.vx, move.x * max, 14, dt);
    this.vy = damp(this.vy, move.y * max, 14, dt);
    if (Math.hypot(move.x, move.y) > 0.1) {
      this.facing = turnTowards(this.facing, Math.atan2(move.y, move.x), 14 * dt);
    }
    const r = resolveCircle(this.x + this.vx * dt, this.y + this.vy * dt, PLAYER_RADIUS, grid, extra);
    this.x = r.x;
    this.y = r.y;
  }
}
