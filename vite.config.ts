import { defineConfig } from 'vite';

// base './' : le jeu marche servi depuis n'importe quel dossier (artifact, Pages…).
export default defineConfig({
  base: './',
  build: { target: 'es2020', chunkSizeWarningLimit: 900 },
  test: { environment: 'node' },
} as never);
