#!/usr/bin/env bash
# Exporte la version navigateur dans build/web, avec le moteur et les données compressés (.gz).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Web" build/web/index.html
for f in build/web/index.wasm build/web/index.pck; do
  gzip -9 -n -c "$f" > "$f.gz"
  rm "$f"
done
ls -la build/web
