// Sauvegarde locale. Format versionné pour pouvoir l'enrichir sans casser les anciennes parties.

export const SAVE_KEY = 'port-mirabelle.save';
export const SAVE_VERSION = 1;

export interface SaveData {
  version: number;
  savedAt: number;
  zone: string;
  player: { x: number; y: number; facing: number };
  /** Identifiant du véhicule conduit, ou null à pied. */
  driving: string | null;
  vehicles: Array<{ id: string; x: number; y: number; heading: number }>;
}

/** Stockage minimal (localStorage ou équivalent en test). */
export interface KeyValueStore {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

/** localStorage peut être absent ou refusé (navigation privée, cadre protégé) : on retombe sur la mémoire. */
export function defaultStore(): KeyValueStore {
  try {
    const ls = window.localStorage;
    const probe = '__pm_probe__';
    ls.setItem(probe, '1');
    ls.removeItem(probe);
    return ls;
  } catch {
    const mem = new Map<string, string>();
    return {
      getItem: (k) => mem.get(k) ?? null,
      setItem: (k, v) => void mem.set(k, v),
      removeItem: (k) => void mem.delete(k),
    };
  }
}

const isNum = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);

/** Vérifie qu'une sauvegarde lue est exploitable ; renvoie null sinon. */
export function parseSave(raw: string | null): SaveData | null {
  if (!raw) return null;
  try {
    const d = JSON.parse(raw) as Partial<SaveData>;
    if (d.version !== SAVE_VERSION || typeof d.zone !== 'string') return null;
    const p = d.player;
    if (!p || !isNum(p.x) || !isNum(p.y) || !isNum(p.facing)) return null;
    if (!Array.isArray(d.vehicles)) return null;
    const vehicles = d.vehicles.filter(
      (v) => v && typeof v.id === 'string' && isNum(v.x) && isNum(v.y) && isNum(v.heading),
    );
    return {
      version: SAVE_VERSION,
      savedAt: isNum(d.savedAt) ? d.savedAt : 0,
      zone: d.zone,
      player: { x: p.x, y: p.y, facing: p.facing },
      driving: typeof d.driving === 'string' ? d.driving : null,
      vehicles,
    };
  } catch {
    return null;
  }
}

export class SaveManager {
  constructor(private readonly store: KeyValueStore = defaultStore()) {}

  load(): SaveData | null {
    return parseSave(this.store.getItem(SAVE_KEY));
  }

  write(data: Omit<SaveData, 'version' | 'savedAt'>): void {
    const full: SaveData = { version: SAVE_VERSION, savedAt: Date.now(), ...data };
    try {
      this.store.setItem(SAVE_KEY, JSON.stringify(full));
    } catch {
      // Stockage plein ou refusé : le jeu continue sans sauvegarder.
    }
  }

  clear(): void {
    try {
      this.store.removeItem(SAVE_KEY);
    } catch {
      /* rien */
    }
  }
}
