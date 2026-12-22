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
# Les données en deux morceaux : 32 Mo au plus par fichier en ligne.
gzip -9 -n -c build/web/index.pck > build/web/data.gz
split -n 2 -d build/web/data.gz build/web/part
mv build/web/part00 build/web/index.data-gz.wasm
mv build/web/part01 build/web/index.data2-gz.wasm
rm build/web/data.gz
rm build/web/index.wasm build/web/index.pck
ls -la build/web
