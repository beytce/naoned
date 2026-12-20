#!/usr/bin/env bash
# Refait les modèles Blender du jeu (végétation, éléments de façade) dans assets/models/.
# Il faut le module Python de Blender : python3 -m venv .blender && .blender/bin/pip install bpy
# (ou BLENDER_PY=/chemin/vers/python qui a bpy).
set -euo pipefail
cd "$(dirname "$0")/../.."
PY="${BLENDER_PY:-.blender/bin/python}"
mkdir -p assets/models
"$PY" tools/blender/plants.py assets/models/plants.glb
"$PY" tools/blender/buildings.py assets/models/building_kit.glb
godot --headless --import > /dev/null 2>&1 || true
echo "Modèles refaits dans assets/models/"
