// Passants : ils marchent sur les trottoirs et réagissent à ce que fait le joueur.
import { clamp, mulberry32, pick, turnTowards } from '../core/math';
import { type Collider, resolveCircle } from '../physics/collision';
import type { Point } from '../world/types';
import type { World } from '../world/World';
import { PLAYER_RADIUS, type Player } from './Player';
import type { Vehicle } from './Vehicle';

export const NPC_RADIUS = 0.32;

export type NpcState = 'walk' | 'idle' | 'startled' | 'flee' | 'knocked' | 'talk' | 'fixed';

export interface NpcLook {
  skin: string;
  shirt: string;
  pants: string;
  hair: string;
  hairStyle: 'short' | 'bun' | 'cap' | 'beret' | 'long';
  scale: number;
}

const SKINS = ['#ffe0c7', '#f6c8a4', '#e0a77e', '#b97c55', '#8a5638', '#ffd9b8'];
const SHIRTS = ['#ff9fb2', '#8fd6c9', '#b9a4f0', '#ffd27a', '#9fc8ff', '#ffb38a', '#c6e88f', '#f7a6e0'];
const PANTS = ['#5b6b9a', '#7a6c8f', '#4f8a8b', '#a07a5a', '#6e7f99', '#8d6a9f'];
const HAIRS = ['#4a3326', '#2d2430', '#c98b4a', '#f2d38a', '#8a4b3a', '#d7d0e0', '#5a3d66'];
const STYLES: NpcLook['hairStyle'][] = ['short', 'bun', 'cap', 'beret', 'long'];

export const LINES = {
  talk: [
    'Nouveau en ville ? Méfie-toi des Chapeaux-Melon.',
    'Le maire veut raser tout le quartier. Tu le crois, ça ?',
    'Belle journée, hein ? Profites-en.',
    'Chez Nougat, les prix ont encore grimpé.',
    'Ne traîne pas sur les quais la nuit.',
    'Tu cherches du boulot ? Ici, personne n’embauche.',
    'J’ai vu un Lapin taguer la fontaine ce matin.',
    '« Mirabelle Nouvelle »… mon œil.',
    'On dit que tout s’achète, à Port-Mirabelle.',
    'Tu as une tête de quelqu’un qui fuit quelque chose.',
  ],
  bump: ['Hé !', 'Attention !', 'Ça va pas ?!', 'Pardon ?!', 'Oh !', 'Regarde devant toi !'],
  angry: ['Lâche-moi !', 'Mais il est fou !', 'Arrête ça !'],
  flee: ['Aaah !', 'Au secours !', 'Sauve qui peut !', 'Au fou !', 'Il roule sur le trottoir !'],
  knocked: ['Aïe !', 'Ouille !', 'Mon dos !'],
  horn: ['Oh, ça va !', 'Du calme !', 'On a entendu !'],
};

export class Npc {
  x: number;
  y: number;
  facing = 0;
  vx = 0;
  vy = 0;
  state: NpcState = 'walk';
  timer = 0;
  /** Chemin : point visé et point d'où l'on vient. */
  target: string;
  prev = '';
  walkSpeed: number;
  bubble: { text: string; t: number } | null = null;
  bumpCount = 0;
  bumpCooldown = 0;
  sayCooldown = 0;
  threat: Point = { x: 0, y: 0 };
  /** 0 = debout, 1 = à terre (animation de chute). */
  fall = 0;
  readonly look: NpcLook;
  readonly name: string;
  readonly rng: () => number;

  constructor(seed: number, x: number, y: number, target: string, name = 'Passant') {
    this.rng = mulberry32(seed * 7919 + 13);
    const r = this.rng;
    this.x = x;
    this.y = y;
    this.target = target;
    this.name = name;
    this.walkSpeed = 1.1 + r() * 0.5;
    this.look = {
      skin: pick(r, SKINS),
      shirt: pick(r, SHIRTS),
      pants: pick(r, PANTS),
      hair: pick(r, HAIRS),
      hairStyle: pick(r, STYLES),
      scale: 0.9 + r() * 0.2,
    };
  }

  say(text: string, seconds = 2.2, force = false): void {
    if (!force && this.sayCooldown > 0) return;
    this.bubble = { text, t: seconds };
    this.sayCooldown = 1.2;
  }

  get busy(): boolean {
    return this.state === 'flee' || this.state === 'knocked';
  }
}

export interface NpcEvents {
  horn: boolean;
}

export class NpcManager {
  readonly npcs: Npc[] = [];
  private readonly obstacles: Collider[] = [];

  constructor(private readonly world: World) {
    const rng = mulberry32(2026);
    const nodes = [...world.nodes.values()];
    for (let i = 0; i < world.zone.npcCount; i++) {
      const n = nodes[Math.floor(rng() * nodes.length)];
      const npc = new Npc(i + 1, n.x + (rng() - 0.5), n.y + (rng() - 0.5), n.id);
      npc.prev = n.id;
      npc.target = pick(rng, n.links);
      this.npcs.push(npc);
    }
    for (const it of world.interiors) {
      const k = it.def.keeper;
      if (!k) continue;
      const keeper = new Npc(900, k.x, k.y, '', k.name);
      keeper.state = 'fixed';
      keeper.facing = Math.PI / 2;
      this.npcs.push(keeper);
    }
  }

  /** Le passant le plus proche à portée de parole. */
  nearestTalkable(p: Point, range = 1.8): Npc | null {
    let best: Npc | null = null;
    let bd = range;
    for (const n of this.npcs) {
      if (n.busy) continue;
      // Le marchand se parle par-dessus son comptoir : un peu plus loin.
      const d = Math.hypot(n.x - p.x, n.y - p.y) - (n.state === 'fixed' ? 1.4 : 0);
      if (d < bd) {
        bd = d;
        best = n;
      }
    }
    return best;
  }

  talkTo(n: Npc, player: Player): void {
    n.facing = Math.atan2(player.y - n.y, player.x - n.x);
    if (n.state === 'fixed') {
      n.say(
        pick(n.rng, [
          'Pas un sou en poche ? Reviens quand tu en auras.',
          'Regarde tant que tu veux, mais ne touche à rien.',
          'Les rayons ne vont pas se vider tout seuls.',
        ]),
        3,
        true,
      );
      return;
    }
    n.state = 'talk';
    n.timer = 3;
    n.vx = n.vy = 0;
    n.say(pick(n.rng, LINES.talk), 3.2, true);
  }

  update(dt: number, player: Player, vehicles: readonly Vehicle[], ev: NpcEvents): void {
    const driven = player.vehicle;
    for (const n of this.npcs) {
      if (n.bubble && (n.bubble.t -= dt) <= 0) n.bubble = null;
      n.sayCooldown = Math.max(0, n.sayCooldown - dt);
      n.bumpCooldown = Math.max(0, n.bumpCooldown - dt);
      if (n.bumpCooldown === 0) n.bumpCount = 0;
      if (n.state === 'fixed') continue;

      this.perceive(n, driven, ev);
      this.think(n, dt);
      this.move(n, dt, vehicles);
      this.contacts(n, player, vehicles);
    }
    this.separate();
  }

  private flee(n: Npc, from: Point, line: readonly string[], seconds = 4): void {
    if (n.state !== 'flee') n.say(pick(n.rng, line), 1.8, true);
    n.state = 'flee';
    n.timer = seconds;
    n.threat = { x: from.x, y: from.y };
  }

  private perceive(n: Npc, car: Vehicle | null, ev: NpcEvents): void {
    if (n.state === 'knocked') return;
    if (car) {
      const dx = n.x - car.x;
      const dy = n.y - car.y;
      const d = Math.hypot(dx, dy);
      const speed = Math.abs(car.speed);
      if (ev.horn && d < 10) {
        if (this.world.isSidewalk(car.x, car.y) && d < 6) this.flee(n, car, LINES.flee, 2.5);
        else if (n.state === 'walk' || n.state === 'idle') {
          n.state = 'startled';
          n.timer = 1;
          n.threat = { x: car.x, y: car.y };
          n.say(pick(n.rng, LINES.horn));
        }
      }
      if (speed > 2) {
        // La voiture fonce vers moi ?
        const dir = Math.sign(car.speed);
        const ahead = (dx * car.forwardX + dy * car.forwardY) * dir;
        const lateral = Math.abs(-dx * car.forwardY + dy * car.forwardX);
        if (ahead > 0 && ahead < 3 + speed * 0.7 && lateral < 2.2) {
          // On plonge sur le côté où l'on se trouve déjà.
          const side = Math.sign(-dx * car.forwardY + dy * car.forwardX) || 1;
          this.flee(n, { x: n.x + car.forwardY * side * 3, y: n.y - car.forwardX * side * 3 }, LINES.flee, 1.6);
        } else if (d < 11 && this.world.isSidewalk(car.x, car.y)) {
          this.flee(n, car, LINES.flee, 4);
        }
      }
    }
  }

  private think(n: Npc, dt: number): void {
    n.timer -= dt;
    switch (n.state) {
      case 'idle':
      case 'startled':
      case 'talk':
        if (n.timer <= 0) n.state = 'walk';
        break;
      case 'flee':
      case 'knocked':
        if (n.state === 'knocked') n.fall = Math.min(1, n.fall + dt * 6);
        if (n.timer <= 0) {
          if (n.state === 'knocked') {
            this.flee(n, n.threat, LINES.angry, 3);
            break;
          }
          // Retour au trottoir le plus proche.
          const back = this.world.nearestNode(n.x, n.y, true);
          n.state = 'walk';
          n.target = back.id;
          n.prev = '';
        }
        break;
      case 'walk': {
        const t = this.world.nodes.get(n.target);
        if (!t) break;
        if (Math.hypot(t.x - n.x, t.y - n.y) < 0.4) {
          const options = t.links.filter((l) => l !== n.prev);
          n.prev = t.id;
          n.target = pick(n.rng, options.length ? options : t.links);
          if (n.rng() < 0.12) {
            n.state = 'idle';
            n.timer = 1 + n.rng() * 2.5;
          }
        }
        break;
      }
    }
    if (n.state !== 'knocked') n.fall = Math.max(0, n.fall - dt * 2.5);
  }

  private move(n: Npc, dt: number, vehicles: readonly Vehicle[]): void {
    let wantX = 0;
    let wantY = 0;
    let speed = 0;
    if (n.state === 'walk') {
      const t = this.world.nodes.get(n.target);
      if (t) {
        const dx = t.x - n.x;
        const dy = t.y - n.y;
        const d = Math.hypot(dx, dy) || 1;
        wantX = dx / d;
        wantY = dy / d;
        speed = n.walkSpeed;
      }
    } else if (n.state === 'flee') {
      const dx = n.x - n.threat.x;
      const dy = n.y - n.threat.y;
      const d = Math.hypot(dx, dy) || 1;
      wantX = dx / d;
      wantY = dy / d;
      speed = 4.3;
    }

    if (n.state === 'knocked') {
      // Glisse après le choc.
      n.vx *= Math.exp(-4 * dt);
      n.vy *= Math.exp(-4 * dt);
    } else {
      const k = 1 - Math.exp(-10 * dt);
      n.vx += (wantX * speed - n.vx) * k;
      n.vy += (wantY * speed - n.vy) * k;
      if (speed > 0) n.facing = turnTowards(n.facing, Math.atan2(wantY, wantX), 10 * dt);
      else if (n.state === 'startled') {
        n.facing = turnTowards(n.facing, Math.atan2(n.threat.y - n.y, n.threat.x - n.x), 10 * dt);
      }
    }

    this.obstacles.length = 0;
    for (const v of vehicles) if (Math.abs(v.speed) < 2) this.obstacles.push(...v.circles);
    const r = resolveCircle(n.x + n.vx * dt, n.y + n.vy * dt, NPC_RADIUS, this.world.grid, this.obstacles);
    // Bloqué contre un mur en fuyant : on longe.
    if (r.hit && n.state === 'flee') {
      const len = Math.hypot(r.dx, r.dy) || 1;
      n.threat.x -= (r.dy / len) * 2;
      n.threat.y += (r.dx / len) * 2;
    }
    n.x = r.x;
    n.y = r.y;
  }

  private contacts(n: Npc, player: Player, vehicles: readonly Vehicle[]): void {
    // Voitures qui roulent
    for (const v of vehicles) {
      const speed = Math.abs(v.speed);
      if (speed < 2) continue;
      for (const c of v.circles) {
        const dx = n.x - c.x;
        const dy = n.y - c.y;
        const d = Math.hypot(dx, dy);
        const min = c.r + NPC_RADIUS;
        if (d >= min) continue;
        const nx = d > 1e-4 ? dx / d : 1;
        const ny = d > 1e-4 ? dy / d : 0;
        n.x += nx * (min - d);
        n.y += ny * (min - d);
        if (n.state !== 'knocked' && speed > 3) {
          n.state = 'knocked';
          n.timer = 1.6;
          n.threat = { x: v.x, y: v.y };
          const push = clamp(speed, 4, 9);
          n.vx = nx * push * 0.6 + v.forwardX * Math.sign(v.speed) * push * 0.5;
          n.vy = ny * push * 0.6 + v.forwardY * Math.sign(v.speed) * push * 0.5;
          n.say(pick(n.rng, LINES.knocked), 1.6, true);
          v.speed *= 0.85;
        }
      }
    }
    // Le joueur à pied qui bouscule
    if (player.vehicle || n.state === 'knocked') return;
    const dx = n.x - player.x;
    const dy = n.y - player.y;
    const d = Math.hypot(dx, dy);
    const min = PLAYER_RADIUS + NPC_RADIUS;
    if (d >= min) return;
    const nx = d > 1e-4 ? dx / d : 1;
    const ny = d > 1e-4 ? dy / d : 0;
    n.x += nx * (min - d);
    n.y += ny * (min - d);
    if (player.speed > 1.5 && n.bumpCooldown < 1.4) {
      n.bumpCount += 1;
      n.bumpCooldown = 6;
      n.threat = { x: player.x, y: player.y };
      if (n.bumpCount >= 3) {
        this.flee(n, player, LINES.angry, 3.5);
      } else if (n.state !== 'flee') {
        n.state = 'startled';
        n.timer = 1.3;
        n.vx = nx * (player.speed > 4 ? 3 : 1.5);
        n.vy = ny * (player.speed > 4 ? 3 : 1.5);
        n.say(pick(n.rng, LINES.bump), 1.8, true);
      }
    }
  }

  private separate(): void {
    const list = this.npcs;
    for (let i = 0; i < list.length; i++) {
      for (let j = i + 1; j < list.length; j++) {
        const a = list[i];
        const b = list[j];
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const d = Math.hypot(dx, dy);
        const min = NPC_RADIUS * 2;
        if (d >= min || d < 1e-4) continue;
        const k = (min - d) / d / 2;
        const aFixed = a.state === 'fixed';
        const bFixed = b.state === 'fixed';
        if (!aFixed) {
          a.x -= dx * k * (bFixed ? 2 : 1);
          a.y -= dy * k * (bFixed ? 2 : 1);
        }
        if (!bFixed) {
          b.x += dx * k * (aFixed ? 2 : 1);
          b.y += dy * k * (aFixed ? 2 : 1);
        }
      }
    }
  }
}
