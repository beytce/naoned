// Commandes tactiles : joystick à gauche (apparaît sous le pouce), boutons à droite.
import type { Input } from '../core/input';

export class TouchControls {
  private readonly el: HTMLElement;
  private readonly base: HTMLElement;
  private readonly knob: HTMLElement;
  private readonly actionBtn: HTMLButtonElement;
  private readonly carBtns: HTMLElement;
  private pointer: number | null = null;
  private ox = 0;
  private oy = 0;
  private readonly radius = 56;

  constructor(root: HTMLElement, input: Input) {
    this.el = root.querySelector('#touch')!;
    this.base = root.querySelector('#stick')!;
    this.knob = root.querySelector('#knob')!;
    this.actionBtn = root.querySelector('#btn-action')!;
    this.carBtns = root.querySelector('#car-btns')!;
    const zone = root.querySelector<HTMLElement>('#stick-zone')!;

    const show = () => {
      this.el.classList.add('on');
      input.usingTouch = true;
    };
    if (matchMedia('(pointer: coarse)').matches) show();
    window.addEventListener('touchstart', show, { passive: true });

    zone.addEventListener('pointerdown', (e) => {
      if (this.pointer !== null) return;
      show();
      this.pointer = e.pointerId;
      zone.setPointerCapture(e.pointerId);
      this.ox = e.clientX;
      this.oy = e.clientY;
      this.base.style.transform = `translate(${this.ox}px, ${this.oy}px)`;
      this.base.classList.add('on');
      this.moveKnob(0, 0);
      input.stick.active = true;
      e.preventDefault();
    });
    zone.addEventListener('pointermove', (e) => {
      if (e.pointerId !== this.pointer) return;
      let dx = e.clientX - this.ox;
      let dy = e.clientY - this.oy;
      const len = Math.hypot(dx, dy);
      if (len > this.radius) {
        dx = (dx / len) * this.radius;
        dy = (dy / len) * this.radius;
      }
      this.moveKnob(dx, dy);
      // Zone morte au centre, puis 0 → 1 jusqu'au bord du cercle.
      const dead = 0.12;
      const m = Math.min(1, len / this.radius);
      const k = m < dead ? 0 : (m - dead) / (1 - dead);
      const n = Math.hypot(dx, dy) || 1;
      input.stick.x = (dx / n) * k;
      input.stick.y = (dy / n) * k;
    });
    const end = (e: PointerEvent) => {
      if (e.pointerId !== this.pointer) return;
      this.pointer = null;
      this.base.classList.remove('on');
      input.stick.active = false;
      input.stick.x = input.stick.y = 0;
    };
    zone.addEventListener('pointerup', end);
    zone.addEventListener('pointercancel', end);

    const tap = (id: string, fn: () => void) => {
      root.querySelector(id)!.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        fn();
      });
    };
    tap('#btn-action', () => input.press('action'));
    tap('#btn-horn', () => input.press('horn'));
    const hb = root.querySelector<HTMLElement>('#btn-brake')!;
    hb.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      input.touchHandbrake = true;
    });
    for (const ev of ['pointerup', 'pointercancel', 'pointerleave']) {
      hb.addEventListener(ev, () => (input.touchHandbrake = false));
    }
  }

  private moveKnob(dx: number, dy: number): void {
    this.knob.style.transform = `translate(${dx}px, ${dy}px)`;
  }

  /** Libellé du bouton d'action selon le contexte, et boutons de conduite. */
  setContext(actionLabel: string | null, driving: boolean): void {
    const label = actionLabel ?? '•';
    if (this.actionBtn.textContent !== label) this.actionBtn.textContent = label;
    this.actionBtn.classList.toggle('idle', !actionLabel);
    this.carBtns.classList.toggle('on', driving);
  }
}
