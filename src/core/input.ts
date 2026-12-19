// Entrées unifiées : clavier (QWERTY et AZERTY via les touches physiques) et tactile.

export type ActionName = 'action' | 'horn' | 'menu';

export class Input {
  /** Direction voulue, repère carte : x vers l'est, y vers le sud. Longueur ≤ 1. */
  readonly move = { x: 0, y: 0 };
  run = false;
  handbrake = false;
  /** Vrai si la dernière entrée venait du tactile (pour l'affichage des aides). */
  usingTouch = false;

  private readonly keys = new Set<string>();
  private readonly edges = new Set<ActionName>();
  /** Joystick tactile, écrit par TouchControls. */
  readonly stick = { x: 0, y: 0, active: false };
  touchHandbrake = false;

  constructor(target: Window = window) {
    target.addEventListener('keydown', (e) => {
      if (e.repeat) return;
      this.usingTouch = false;
      this.keys.add(e.code);
      if (e.code === 'KeyE' || e.code === 'Enter' || e.code === 'KeyF') this.edges.add('action');
      if (e.code === 'KeyH') this.edges.add('horn');
      if (e.code === 'Escape' || e.code === 'KeyP') this.edges.add('menu');
      if (e.code.startsWith('Arrow') || e.code === 'Space') e.preventDefault();
    });
    target.addEventListener('keyup', (e) => this.keys.delete(e.code));
    target.addEventListener('blur', () => this.keys.clear());
  }

  press(a: ActionName): void {
    this.edges.add(a);
  }

  /** Vrai une seule fois par appui. */
  consume(a: ActionName): boolean {
    return this.edges.delete(a);
  }

  /** À appeler une fois par image, avant la logique. */
  update(): void {
    const k = this.keys;
    let x = 0;
    let y = 0;
    if (k.has('KeyA') || k.has('ArrowLeft')) x -= 1;
    if (k.has('KeyD') || k.has('ArrowRight')) x += 1;
    if (k.has('KeyW') || k.has('ArrowUp')) y -= 1;
    if (k.has('KeyS') || k.has('ArrowDown')) y += 1;

    if (this.stick.active) {
      x = this.stick.x;
      y = this.stick.y;
      const len = Math.hypot(x, y);
      this.run = len > 0.85;
      this.handbrake = this.touchHandbrake;
    } else {
      const len = Math.hypot(x, y);
      if (len > 1) {
        x /= len;
        y /= len;
      }
      this.run = k.has('ShiftLeft') || k.has('ShiftRight');
      this.handbrake = k.has('Space') || this.touchHandbrake;
    }
    this.move.x = x;
    this.move.y = y;
  }
}
