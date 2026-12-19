// Chef d'orchestre : relie la carte, les entités, l'affichage, l'interface et la sauvegarde.
import * as THREE from 'three';
import { Input } from '../core/input';
import { damp } from '../core/math';
import { NpcManager } from '../entities/Npc';
import { Player } from '../entities/Player';
import { Vehicle } from '../entities/Vehicle';
import { CameraRig } from '../render/CameraRig';
import { CURB, type WorldView, buildWorld } from '../render/buildWorld';
import { CHARACTER_SCALE, type CharacterView, animateCharacter, createCharacter } from '../render/characterModel';
import { type Quality, Renderer } from '../render/Renderer';
import { type VehicleView, createVehicle, syncVehicle } from '../render/vehicleModel';
import { type SaveData, SaveManager } from '../save/save';
import { Hud } from '../ui/hud';
import { Menu } from '../ui/menu';
import { TouchControls } from '../ui/touchControls';
import type { ZoneDef } from '../world/types';
import { type Interior, World } from '../world/World';
import { honk } from './sound';

const PLAYER_LOOK = {
  skin: '#f6c8a4',
  shirt: '#5ec4b6',
  pants: '#4b5a86',
  hair: '#5a3a2a',
  hairStyle: 'short' as const,
  scale: 1,
  backpack: '#ff8f7a',
};

const ENTER_RANGE = 2.6;

export class Game {
  readonly world: World;
  readonly input: Input;
  readonly player: Player;
  readonly vehicles: Vehicle[];
  readonly npcs: NpcManager;
  private readonly gfx: Renderer;
  private readonly rig: CameraRig;
  private readonly view: WorldView;
  private readonly playerView: CharacterView;
  private readonly npcViews: CharacterView[];
  private readonly vehicleViews: VehicleView[];
  private readonly hud: Hud;
  private readonly touch: TouchControls;
  private readonly menu: Menu;
  private readonly saves: SaveManager;

  private interior: Interior | null = null;
  private hornBubble = 0;
  private saveTimer = 0;
  private last = performance.now();
  private time = 0;
  private playerGround = 0;
  private qualityMode: 'auto' | Quality = 'auto';
  private perf = { t: 0, frames: 0, warm: 1.5 };

  constructor(
    root: HTMLElement,
    zone: ZoneDef,
    restored: SaveData | null,
    saves: SaveManager,
  ) {
    this.saves = saves;
    this.world = new World(zone);
    this.input = new Input();
    this.gfx = new Renderer(root.querySelector('canvas')!);
    this.rig = new CameraRig(this.gfx.camera);
    this.hud = new Hud(root);
    this.touch = new TouchControls(root, this.input);
    this.menu = new Menu(root, {
      onResume: () => this.menu.hide(),
      onRestart: () => this.restart(),
      onQuality: (q) => {
        this.qualityMode = q;
        if (q !== 'auto') this.gfx.setQuality(q);
      },
    });

    this.view = buildWorld(this.world);
    this.gfx.scene.add(this.view.root);

    this.player = new Player(zone.spawn.x, zone.spawn.y, zone.spawn.facing);
    this.vehicles = zone.vehicles.map((d) => new Vehicle(d));
    this.npcs = new NpcManager(this.world);

    this.playerView = createCharacter(PLAYER_LOOK);
    addSilhouette(this.playerView.root);
    this.gfx.scene.add(this.playerView.root);
    this.npcViews = this.npcs.npcs.map((n) => {
      const v = createCharacter(n.look);
      this.gfx.scene.add(v.root);
      return v;
    });
    this.vehicleViews = this.vehicles.map((v) => {
      const view = createVehicle(v);
      addSilhouette(view.root);
      this.gfx.scene.add(view.root);
      return view;
    });

    if (restored && restored.zone === zone.id) this.applySave(restored);
    this.rig.snap(this.player.x, this.player.y);
    this.playerGround = this.groundAt(this.player.x, this.player.y);

    const flush = () => this.save();
    window.addEventListener('pagehide', flush);
    document.addEventListener('visibilitychange', () => document.visibilityState === 'hidden' && flush());
    (window as unknown as { claude?: { hot?: { snapshot?: (f: () => unknown) => void } } }).claude?.hot?.snapshot?.(
      () => ({ save: this.snapshot() }),
    );

    this.hud.toast(restored ? 'Partie reprise' : `${zone.city} · ${zone.name}`, 3);
  }

  start(): void {
    const frame = (now: number) => {
      const dt = Math.min(0.05, (now - this.last) / 1000);
      this.last = now;
      this.tick(dt);
      requestAnimationFrame(frame);
    };
    requestAnimationFrame(frame);
  }

  // ————————————————————————— Logique —————————————————————————

  private tick(dt: number): void {
    this.input.update();
    if (this.input.consume('menu')) {
      if (this.menu.open) this.menu.hide();
      else this.menu.show();
    }
    if (!this.menu.open) this.update(dt);
    this.draw(dt);
    this.autoQuality(dt);
  }

  private update(dt: number): void {
    this.time += dt;
    const p = this.player;
    const inp = this.input;

    if (inp.consume('action')) this.doAction();
    let horn = false;
    if (inp.consume('horn') && p.vehicle) {
      horn = true;
      this.hornBubble = 1;
      honk();
    }

    for (const v of this.vehicles) {
      const controls = p.vehicle === v ? { throttle: -inp.move.y, steer: inp.move.x, handbrake: inp.handbrake } : null;
      // Sous-pas pour les collisions à grande vitesse.
      const steps = Math.abs(v.speed) > 8 ? 2 : 1;
      for (let i = 0; i < steps; i++) v.update(dt / steps, controls, this.world.grid);
    }

    const parked = this.vehicles.flatMap((v) => v.circles);
    p.update(dt, inp.move, inp.run, this.world.grid, parked);
    this.npcs.update(dt, p, this.vehicles, { horn });

    const inside = p.vehicle ? null : this.world.interiorAt(p.x, p.y);
    if (inside !== this.interior) {
      this.interior = inside;
      if (inside) {
        this.hud.toast(inside.def.name, 2);
        const keeper = this.npcs.npcs.find((n) => n.state === 'fixed' && n.name === inside.def.keeper?.name);
        keeper?.say(inside.def.keeper?.greeting ?? 'Bonjour !', 2.5, true);
      }
    }
    this.hornBubble = Math.max(0, this.hornBubble - dt);

    this.saveTimer += dt;
    if (this.saveTimer > 4) {
      this.saveTimer = 0;
      this.save();
    }
  }

  private nearestFreeVehicle(): Vehicle | null {
    let best: Vehicle | null = null;
    let bd = ENTER_RANGE;
    for (const v of this.vehicles) {
      if (v.occupied) continue;
      const d = Math.hypot(v.x - this.player.x, v.y - this.player.y);
      if (d < bd) {
        bd = d;
        best = v;
      }
    }
    return best;
  }

  /** Ce que ferait le bouton d'action maintenant. */
  private context(): { label: string; verb: string } | null {
    const p = this.player;
    if (p.vehicle) return { label: 'Descendre', verb: 'Descendre de la Bulle' };
    if (this.nearestFreeVehicle()) return { label: 'Monter', verb: 'Monter dans la Bulle' };
    const n = this.npcs.nearestTalkable(p);
    if (n) return { label: 'Parler', verb: n.state === 'fixed' ? `Parler à ${n.name}` : 'Parler' };
    return null;
  }

  private doAction(): void {
    const p = this.player;
    if (p.vehicle) {
      this.exitVehicle();
      return;
    }
    const v = this.nearestFreeVehicle();
    if (v) {
      p.vehicle = v;
      v.occupied = true;
      return;
    }
    const n = this.npcs.nearestTalkable(p);
    if (n) this.npcs.talkTo(n, p);
  }

  private exitVehicle(): void {
    const p = this.player;
    const v = p.vehicle!;
    const left = v.leftSide();
    const spots = [
      { x: v.x + left.x * 1.7, y: v.y + left.y * 1.7 },
      { x: v.x - left.x * 1.7, y: v.y - left.y * 1.7 },
      { x: v.x + v.forwardX * 2.6, y: v.y + v.forwardY * 2.6 },
      { x: v.x - v.forwardX * 2.6, y: v.y - v.forwardY * 2.6 },
    ];
    const free = spots.find((s) => this.world.clearPath(s, s, 0.4)) ?? spots[0];
    p.vehicle = null;
    v.occupied = false;
    p.x = free.x;
    p.y = free.y;
    p.facing = Math.atan2(free.y - v.y, free.x - v.x);
  }

  private groundAt(x: number, y: number): number {
    return this.world.isSidewalk(x, y) ? CURB : 0;
  }

  // ————————————————————————— Affichage —————————————————————————

  private draw(dt: number): void {
    const p = this.player;
    const car = p.vehicle;
    const pv = this.playerView;

    this.playerGround = damp(this.playerGround, this.groundAt(p.x, p.y), 20, dt);
    pv.root.visible = !car;
    pv.root.position.set(p.x, this.playerGround + 0.05, p.y);
    pv.root.rotation.y = -p.facing;
    animateCharacter(pv, p.speed, dt);

    this.npcs.npcs.forEach((n, i) => {
      const v = this.npcViews[i];
      v.root.position.set(n.x, this.groundAt(n.x, n.y) + 0.05, n.y);
      v.root.rotation.y = -n.facing;
      const speed = n.state === 'knocked' ? 0 : Math.hypot(n.vx, n.vy);
      animateCharacter(v, speed, dt, n.fall, n.state === 'talk' ? 1 : 0);
    });

    this.vehicles.forEach((v, i) => {
      const view = this.vehicleViews[i];
      syncVehicle(view, v, dt);
      view.root.position.y = damp(view.root.position.y, this.groundAt(v.x, v.y), 12, dt);
    });

    // Intérieurs : le toit et la façade s'effacent quand on est dedans.
    for (const iv of this.view.interiors) {
      const target = this.interior === iv.interior ? 0 : 1;
      iv.opacity = damp(iv.opacity, target, 8, dt);
      for (const m of iv.fade.userData.mats as THREE.Material[]) {
        m.opacity = iv.opacity;
        m.depthWrite = iv.opacity > 0.95;
      }
      iv.fade.visible = iv.opacity > 0.03;
    }

    this.view.water.position.y = -0.55 + Math.sin(this.time * 1.2) * 0.04;

    const focus = this.rig.update(
      {
        x: p.x,
        y: p.y,
        vx: car ? car.forwardX * car.speed : p.vx,
        vy: car ? car.forwardY * car.speed : p.vy,
        mode: car ? 'car' : this.interior ? 'inside' : 'foot',
        shake: car?.impact ?? 0,
      },
      dt,
    );
    this.gfx.followSun(focus.x, focus.z);

    // Interface
    const ctx = this.menu.open ? null : this.context();
    this.hud.setPrompt(ctx && !this.input.usingTouch ? `E · ${ctx.verb}` : null);
    this.touch.setContext(ctx?.label ?? null, !!car);
    this.hud.tick(dt);
    this.hud.beginBubbles();
    for (const n of this.npcs.npcs) {
      if (!n.bubble) continue;
      const h = (n.fall > 0.5 ? 1.0 : 1.75) * n.look.scale * CHARACTER_SCALE + 0.2;
      this.hud.bubble(this.gfx.camera, n.x, h, n.y, n.bubble.text, n.bubble.text.endsWith('!') ? 'shout' : 'talk');
    }
    if (car && this.hornBubble > 0) this.hud.bubble(this.gfx.camera, car.x, 2.4, car.y, 'Tuut tuut !', 'shout');
    this.hud.endBubbles();

    this.gfx.render();
  }

  /** Baisse la qualité si le téléphone peine (jamais l'inverse en cours de partie). */
  private autoQuality(dt: number): void {
    if (this.qualityMode !== 'auto' || this.gfx.quality === 0) return;
    const s = this.perf;
    if (s.warm > 0) {
      s.warm -= dt;
      return;
    }
    s.t += dt;
    s.frames++;
    if (s.t >= 2) {
      const fps = s.frames / s.t;
      s.t = 0;
      s.frames = 0;
      if (fps < 40) {
        this.gfx.setQuality((this.gfx.quality - 1) as Quality);
        s.warm = 1.5;
      }
    }
  }

  // ————————————————————————— Sauvegarde —————————————————————————

  private snapshot(): Omit<SaveData, 'version' | 'savedAt'> {
    return {
      zone: this.world.zone.id,
      player: { x: this.player.x, y: this.player.y, facing: this.player.facing },
      driving: this.player.vehicle?.id ?? null,
      vehicles: this.vehicles.map((v) => ({ id: v.id, x: v.x, y: v.y, heading: v.heading })),
    };
  }

  private save(): void {
    this.saves.write(this.snapshot());
  }

  private applySave(s: SaveData): void {
    for (const sv of s.vehicles) {
      const v = this.vehicles.find((x) => x.id === sv.id);
      if (!v) continue;
      v.x = sv.x;
      v.y = sv.y;
      v.heading = sv.heading;
      v.syncCircles();
    }
    this.player.x = s.player.x;
    this.player.y = s.player.y;
    this.player.facing = s.player.facing;
    const driving = this.vehicles.find((v) => v.id === s.driving);
    if (driving) {
      this.player.vehicle = driving;
      driving.occupied = true;
    }
  }

  /** Nouvelle partie : tout revient au point de départ, la sauvegarde est effacée. */
  private restart(): void {
    const z = this.world.zone;
    this.saves.clear();
    if (this.player.vehicle) this.player.vehicle.occupied = false;
    this.player.vehicle = null;
    this.player.x = z.spawn.x;
    this.player.y = z.spawn.y;
    this.player.facing = (z.spawn.facing * Math.PI) / 180;
    this.player.vx = this.player.vy = 0;
    for (const v of this.vehicles) {
      const d = z.vehicles.find((x) => x.id === v.id)!;
      v.x = d.x;
      v.y = d.y;
      v.heading = (d.heading * Math.PI) / 180;
      v.speed = 0;
      v.syncCircles();
    }
    this.rig.snap(this.player.x, this.player.y);
    this.menu.hide();
    this.saveTimer = 0;
    this.hud.toast(`${z.city} · ${z.name}`, 3);
  }
}

/**
 * Ombre colorée du joueur visible à travers les murs (pour ne jamais le perdre de vue).
 * Ordre de dessin : le décor, puis la silhouette (cachée là où rien ne masque), puis le joueur
 * lui-même — ainsi le joueur ne se masque pas lui-même.
 */
function addSilhouette(root: THREE.Object3D): void {
  const silhouette = new THREE.MeshBasicMaterial({
    color: '#7a5cff',
    opacity: 0.4,
    blending: THREE.CustomBlending,
    blendSrc: THREE.SrcAlphaFactor,
    blendDst: THREE.OneMinusSrcAlphaFactor,
    depthFunc: THREE.GreaterDepth,
    depthWrite: false,
  });
  const meshes: THREE.Mesh[] = [];
  root.traverse((o) => {
    if ((o as THREE.Mesh).isMesh) meshes.push(o as THREE.Mesh);
  });
  for (const m of meshes) {
    const s = new THREE.Mesh(m.geometry, silhouette);
    s.renderOrder = 1;
    m.renderOrder = 2;
    m.add(s);
  }
}
