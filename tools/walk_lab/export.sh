#!/usr/bin/env bash
# Page d'essai de la démarche, pour téléphone, dans build/walk_lab (seulement le personnage et une petite place).
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
rm -rf build/walk_lab && mkdir -p build/walk_lab
"$GODOT" --headless --export-release "Essai marche" build/walk_lab/index.html
gzip -9 -n -c build/walk_lab/index.wasm > build/walk_lab/index.engine-gz.wasm
gzip -9 -n -c build/walk_lab/index.pck > build/walk_lab/index.data-gz.wasm
rm build/walk_lab/index.wasm build/walk_lab/index.pck
ls -la build/walk_lab
