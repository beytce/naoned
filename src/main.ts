import { Game } from './game/Game';
import { SaveManager, parseSave } from './save/save';
import { carillon } from './world/zones/carillon';
import './style.css';

type Hot = { ready?: (f: (d: unknown) => void) => void; data?: unknown };
const hot = (window as unknown as { claude?: { hot?: Hot } }).claude?.hot;

function start(data: unknown): void {
  const saves = new SaveManager();
  // Une nouvelle version de la page garde la partie en cours ; sinon, la sauvegarde locale.
  const fromHot = parseSave(JSON.stringify((data as { save?: unknown } | null)?.save ?? null));
  const local = saves.load();
  const restored =
    fromHot && local ? (fromHot.savedAt >= local.savedAt ? fromHot : local) : (fromHot ?? local);
  const game = new Game(document.getElementById('app')!, carillon, restored, saves);
  game.start();
  if (new URLSearchParams(location.search).has('debug')) (window as unknown as { game: Game }).game = game;
  const splash = document.getElementById('splash');
  if (splash) {
    const hide = () => splash.classList.add('off');
    setTimeout(hide, 1800);
    splash.addEventListener('pointerdown', hide);
  }
}

if (hot?.ready) hot.ready(start);
else start(hot?.data ?? null);
