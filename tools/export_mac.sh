#!/usr/bin/env bash
# Exporte la version Mac (application universelle, signée « ad hoc ») dans build/mac/Port-Mirabelle.zip.
# Modèle d'export nécessaire : macos.zip dans ~/.local/share/godot/export_templates/4.5.1.stable/.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/mac && mkdir -p build/mac
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "macOS" build/mac/Port-Mirabelle.zip
ls -la build/mac
