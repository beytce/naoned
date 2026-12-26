class_name PlantKit
extends RefCounted
## Modèles faits dans Blender : végétation (tools/blender/plants.py → assets/models/plants.glb) et
## éléments de façade (tools/blender/buildings.py → assets/models/building_kit.glb), véhicules, personnages,
## mobilier urbain et intérieurs (tools/blender/street.py → assets/models/street_kit.glb), cours, jardins, toits
## et ruelles (tools/blender/city.py → assets/models/city_kit.glb), port de commerce (tools/blender/port.py →
## assets/models/port_kit.glb), campagne (tools/blender/rural.py → assets/models/rural_kit.glb).
## habillage des rues refaites (tools/blender/refit.py → assets/models/refit_kit.glb).
## intérieurs en maison de poupée (tools/blender/rooms.py → assets/models/rooms_kit.glb),
## figurines « trois formes » (tools/blender/people.py → assets/models/people_kit.glb).
## objets des rencontres de rue (tools/blender/moments.py → assets/models/moments_kit.glb), balisage des courses
## (tools/blender/race.py → assets/models/race_kit.glb), grandes salles (tools/blender/halls.py → assets/models/halls_kit.glb).
## Les modèles sont lus une fois puis ajoutés au maillage fusionné du décor (MeshKit) :
## un seul appel de dessin par quartier, comme le reste du décor.

const MODELS := ["res://assets/models/plants.glb", "res://assets/models/building_kit.glb", "res://assets/models/vehicles.glb",
	"res://assets/models/held_kit.glb", "res://assets/models/people_kit.glb", "res://assets/models/street_kit.glb",
	"res://assets/models/city_kit.glb", "res://assets/models/port_kit.glb",
	"res://assets/models/rural_kit.glb", "res://assets/models/police_kit.glb",
	"res://assets/models/refit_kit.glb", "res://assets/models/rooms_kit.glb", "res://assets/models/halls_kit.glb",
	"res://assets/models/moments_kit.glb", "res://assets/models/race_kit.glb", "res://assets/models/service.glb",
	"res://assets/models/watch_kit.glb", "res://assets/models/estates_kit.glb", "res://assets/models/gala_kit.glb",
	"res://assets/models/palace_kit.glb", "res://assets/models/nightclub_kit.glb", "res://assets/models/fuel_kit.glb",
	"res://assets/models/railway_kit.glb", "res://assets/models/circuit_kit.glb", "res://assets/models/coves_kit.glb", "res://assets/models/riders.glb",
	"res://assets/models/moderns.glb"]
## Motif du shader du décor selon le matériau donné dans Blender.
const PATTERN_OF := {"leaves": 8, "blade": 39, "pebble": 40, "bark": 7, "plain": 0, "flower": 0, "stone": 0, "joinery": 0, "glass": 0,
	"shutter": 0, "door": 7, "metal": 0, "tile": 5, "wood": 7,
	# Campagne (tools/blender/rural.py)
	"soil": 12, "rock": 9, "stonewall": 9, "concrete": 14, "plaster": 6, "roof": 5, "straw": 0, "wool": 0, "film": 0, "corrugated": 15}

## nom → Array de {arrays, pattern, material}
static var _models := {}


static func _load() -> void:
	if not _models.is_empty():
		return
	for path: String in MODELS:
		# (La page d'essai de la marche n'emporte que les modèles dont elle a besoin.)
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path)
		var root := scene.instantiate()
		for child in root.get_children():
			if not child is MeshInstance3D:
				continue
			var mesh: Mesh = (child as MeshInstance3D).mesh
			var parts := []
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				var mname := mat.resource_name if mat else "plain"
				parts.append({"arrays": mesh.surface_get_arrays(i), "pattern": int(PATTERN_OF.get(mname, 0)), "material": mname})
			_models[String(child.name)] = parts
		root.free()


## Parties d'un modèle : Array de {arrays, pattern, material}.
static func parts(name: String) -> Array:
	_load()
	return _models.get(name, [])


static func has(name: String) -> bool:
	_load()
	return _models.has(name)


## Noms des variantes d'une famille (« tree_plane » → tree_plane_0, tree_plane_1…).
static func variants(prefix: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	for k: String in _models:
		if k.begins_with(prefix + "_") and k.trim_prefix(prefix + "_").is_valid_int():
			out.append(k)
	out.sort()
	return out


## Ajoute le modèle name au maillage, posé en pos, tourné de ry autour de la verticale.
## tint multiplie les couleurs (léger écart d'une plante à l'autre). paint : matériau → couleur (sRGB)
## qui teinte cette partie (volets, porte). lit : les vitres s'allument la nuit.
static func place(kit: MeshKit, name: String, pos: Vector3, ry := 0.0, scale := Vector3.ONE, tint := 1.0, paint := {}, lit := false) -> void:
	place_xf(kit, name, Transform3D(Basis(Vector3.UP, ry).scaled_local(scale), pos), tint, paint, lit)


static func place_xf(kit: MeshKit, name: String, xf: Transform3D, tint := 1.0, paint := {}, lit := false) -> void:
	_load()
	var keep := kit.pattern
	var keep_glow := kit.glow
	for part: Dictionary in _models.get(name, []):
		kit.pattern = part.pattern
		# Vitres allumées à la demande ; lanternes des réverbères et éclairages toujours prêts pour la nuit.
		kit.glow = 1.0 if (lit and part.material == "glass") or part.material == "lamp" else 0.0
		var c: Color = paint.get(part.material, Color.WHITE)
		kit.add_vertex_colored(part.arrays, xf, tint, c.srgb_to_linear())
	kit.pattern = keep
	kit.glow = keep_glow
