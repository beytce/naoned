// Sons synthétisés (aucun fichier audio) : pour l'instant, le klaxon.
let ctx: AudioContext | null = null;

export function honk(): void {
  try {
    ctx ??= new AudioContext();
    if (ctx.state === 'suspended') void ctx.resume();
    const t = ctx.currentTime;
    for (const [start, f] of [[0, 520], [0.16, 520]] as const) {
      const o = ctx.createOscillator();
      const g = ctx.createGain();
      o.type = 'square';
      o.frequency.value = f;
      o.connect(g).connect(ctx.destination);
      g.gain.setValueAtTime(0.0001, t + start);
      g.gain.exponentialRampToValueAtTime(0.06, t + start + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, t + start + 0.13);
      o.start(t + start);
      o.stop(t + start + 0.14);
    }
  } catch {
    // Pas de son disponible : tant pis.
  }
}
