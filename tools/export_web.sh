#!/usr/bin/env bash
# Exporte la version navigateur dans build/web, avec le moteur et les données compressés (.gz).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Web" build/web/index.html
# Noms en .wasm : la page en ligne n'accepte pas l'extension .gz (voir web/shell.html).
gzip -9 -n -c build/web/index.wasm > build/web/index.engine-gz.wasm
gzip -9 -n -c build/web/index.pck > build/web/index.data-gz.wasm
rm build/web/index.wasm build/web/index.pck
ls -la build/web
