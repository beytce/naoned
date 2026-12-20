class_name PlantKit
extends RefCounted
## Végétation modelée dans Blender (tools/blender/plants.py → assets/models/plants.glb).
## Les modèles sont lus une fois puis ajoutés au maillage fusionné du décor (MeshKit) :
## un seul appel de dessin par quartier, comme le reste du décor.

const MODELS := "res://assets/models/plants.glb"
## Motif du shader du décor selon le matériau donné dans Blender.
const PATTERN_OF := {"leaves": 8, "bark": 7, "plain": 0, "flower": 0}

## nom → Array de {arrays, pattern}
static var _models := {}


static func _load() -> void:
	if not _models.is_empty():
		return
	var scene: PackedScene = load(MODELS)
	var root := scene.instantiate()
	for child in root.get_children():
		if not child is MeshInstance3D:
			continue
		var mesh: Mesh = (child as MeshInstance3D).mesh
		var parts := []
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var mname := mat.resource_name if mat else "plain"
			parts.append({"arrays": mesh.surface_get_arrays(i), "pattern": int(PATTERN_OF.get(mname, 0))})
		_models[String(child.name)] = parts
	root.free()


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
## tint multiplie les couleurs (léger écart d'une plante à l'autre).
static func place(kit: MeshKit, name: String, pos: Vector3, ry := 0.0, scale := Vector3.ONE, tint := 1.0) -> void:
	_load()
	var xf := Transform3D(Basis(Vector3.UP, ry).scaled_local(scale), pos)
	var keep := kit.pattern
	for part: Dictionary in _models.get(name, []):
		kit.pattern = part.pattern
		kit.add_vertex_colored(part.arrays, xf, tint)
	kit.pattern = keep
