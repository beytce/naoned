#!/usr/bin/env bash
# Refait les modèles Blender du jeu (végétation, façades, véhicules, personnages) dans assets/models/.
# Il faut le module Python de Blender : python3 -m venv .blender && .blender/bin/pip install bpy scikit-image fast-simplification pyfqmr
# (ou BLENDER_PY=/chemin/vers/python qui a ces modules).
set -euo pipefail
cd "$(dirname "$0")/../.."
PY="${BLENDER_PY:-.blender/bin/python}"
mkdir -p assets/models
"$PY" tools/blender/plants.py assets/models/plants.glb
"$PY" tools/blender/buildings.py assets/models/building_kit.glb
"$PY" tools/blender/vehicles.py assets/models/vehicles.glb
"$PY" tools/blender/moderns.py assets/models/moderns.glb
"$PY" tools/blender/service.py assets/models/service.glb
"$PY" tools/blender/riders.py assets/models/riders.glb
"$PY" tools/blender/watch.py assets/models/watch_kit.glb
"$PY" tools/blender/accessories.py assets/models/held_kit.glb
"$PY" tools/blender/people.py assets/models/people_kit.glb
"$PY" tools/blender/street.py assets/models/street_kit.glb
"$PY" tools/blender/city.py assets/models/city_kit.glb
"$PY" tools/blender/port.py assets/models/port_kit.glb
"$PY" tools/blender/rural.py assets/models/rural_kit.glb
"$PY" tools/blender/police_kit.py assets/models/police_kit.glb
"$PY" tools/blender/refit.py assets/models/refit_kit.glb
"$PY" tools/blender/rooms.py assets/models/rooms_kit.glb
"$PY" tools/blender/halls.py assets/models/halls_kit.glb
"$PY" tools/blender/estates.py assets/models/estates_kit.glb
"$PY" tools/blender/gala.py assets/models/gala_kit.glb
"$PY" tools/blender/palace.py assets/models/palace_kit.glb
"$PY" tools/blender/nightclub.py assets/models/nightclub_kit.glb
"$PY" tools/blender/fuel.py assets/models/fuel_kit.glb
"$PY" tools/blender/railway.py assets/models/railway_kit.glb
"$PY" tools/blender/circuit.py assets/models/circuit_kit.glb
"$PY" tools/blender/coves.py assets/models/coves_kit.glb
"$PY" tools/blender/moments.py assets/models/moments_kit.glb
"$PY" tools/blender/race.py assets/models/race_kit.glb
godot --headless --import > /dev/null 2>&1 || true
echo "Modèles refaits dans assets/models/"
