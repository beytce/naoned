// Menu pause : reprendre, qualité graphique, recommencer (avec confirmation intégrée).
import type { Quality } from '../render/Renderer';

export interface MenuHandlers {
  onResume(): void;
  onRestart(): void;
  onQuality(q: Quality | 'auto'): void;
}

export class Menu {
  private readonly el: HTMLElement;
  private readonly confirmEl: HTMLElement;
  open = false;

  constructor(root: HTMLElement, h: MenuHandlers) {
    this.el = root.querySelector('#menu')!;
    this.confirmEl = root.querySelector('#confirm')!;
    root.querySelector('#btn-menu')!.addEventListener('click', () => (this.open ? h.onResume() : this.show()));
    root.querySelector('#m-resume')!.addEventListener('click', () => h.onResume());
    root.querySelector('#m-restart')!.addEventListener('click', () => this.confirmEl.classList.add('on'));
    root.querySelector('#m-no')!.addEventListener('click', () => this.confirmEl.classList.remove('on'));
    root.querySelector('#m-yes')!.addEventListener('click', () => h.onRestart());
    const select = root.querySelector<HTMLSelectElement>('#m-quality')!;
    select.addEventListener('change', () => {
      const v = select.value;
      h.onQuality(v === 'auto' ? 'auto' : (Number(v) as Quality));
    });
  }

  show(): void {
    this.open = true;
    this.confirmEl.classList.remove('on');
    this.el.classList.add('on');
  }

  hide(): void {
    this.open = false;
    this.el.classList.remove('on');
  }
}
