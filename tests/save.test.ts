import { describe, expect, it } from 'vitest';
import { type KeyValueStore, SAVE_KEY, SaveManager, parseSave } from '../src/save/save';

function memory(): KeyValueStore & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return { data, getItem: (k) => data.get(k) ?? null, setItem: (k, v) => void data.set(k, v), removeItem: (k) => void data.delete(k) };
}

describe('sauvegarde', () => {
  it('relit ce qu’elle a écrit', () => {
    const store = memory();
    const s = new SaveManager(store);
    s.write({ zone: 'carillon', player: { x: 1, y: 2, facing: 3 }, driving: 'bulle', vehicles: [{ id: 'bulle', x: 4, y: 5, heading: 6 }] });
    const back = s.load()!;
    expect(back.player).toEqual({ x: 1, y: 2, facing: 3 });
    expect(back.driving).toBe('bulle');
    expect(back.vehicles[0].heading).toBe(6);
  });

  it('ignore une sauvegarde abîmée ou d’une autre version', () => {
    expect(parseSave('{pas du json')).toBeNull();
    expect(parseSave(JSON.stringify({ version: 99 }))).toBeNull();
    expect(parseSave(JSON.stringify({ version: 1, zone: 'c', player: { x: 'a' }, vehicles: [] }))).toBeNull();
  });

  it('efface la partie', () => {
    const store = memory();
    const s = new SaveManager(store);
    s.write({ zone: 'c', player: { x: 0, y: 0, facing: 0 }, driving: null, vehicles: [] });
    s.clear();
    expect(store.data.has(SAVE_KEY)).toBe(false);
  });
});
