// Interface à l'écran : titre, aide contextuelle, bulles de dialogue, menu.
import * as THREE from 'three';

export class Hud {
  private readonly prompt: HTMLElement;
  private readonly bubbles: HTMLElement;
  private readonly toastEl: HTMLElement;
  private readonly pool: HTMLElement[] = [];
  private used = 0;
  private toastTimer = 0;
  private readonly v = new THREE.Vector3();

  constructor(root: HTMLElement) {
    this.prompt = root.querySelector('#prompt')!;
    this.bubbles = root.querySelector('#bubbles')!;
    this.toastEl = root.querySelector('#toast')!;
  }

  setPrompt(text: string | null): void {
    if (!text) {
      this.prompt.classList.remove('show');
      return;
    }
    if (this.prompt.textContent !== text) this.prompt.textContent = text;
    this.prompt.classList.add('show');
  }

  toast(text: string, seconds = 2.5): void {
    this.toastEl.textContent = text;
    this.toastEl.classList.add('show');
    this.toastTimer = seconds;
  }

  tick(dt: number): void {
    if (this.toastTimer > 0 && (this.toastTimer -= dt) <= 0) this.toastEl.classList.remove('show');
  }

  beginBubbles(): void {
    this.used = 0;
  }

  /** Bulle au-dessus d'un point du monde (x, hauteur, y carte). */
  bubble(camera: THREE.Camera, x: number, h: number, y: number, text: string, kind: 'talk' | 'shout'): void {
    this.v.set(x, h, y).project(camera);
    if (this.v.z > 1 || Math.abs(this.v.x) > 1.1 || Math.abs(this.v.y) > 1.1) return;
    let el = this.pool[this.used];
    if (!el) {
      el = document.createElement('div');
      el.className = 'bubble';
      this.bubbles.appendChild(el);
      this.pool.push(el);
    }
    this.used++;
    if (el.textContent !== text) el.textContent = text;
    el.dataset.kind = kind;
    el.style.display = 'block';
    const w = this.bubbles.clientWidth;
    const hh = this.bubbles.clientHeight;
    el.style.transform = `translate(${((this.v.x + 1) / 2) * w}px, ${((1 - this.v.y) / 2) * hh}px) translate(-50%, -100%)`;
  }

  endBubbles(): void {
    for (let i = this.used; i < this.pool.length; i++) this.pool[i].style.display = 'none';
  }
}
