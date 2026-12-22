class_name MeshLod
extends RefCounted
## Versions allégées des maillages assemblés en code (personnages, véhicules) : le moteur en choisit
## une selon la taille à l'écran. Calculées une fois par pièce sculptée, puis recollées à chaque
## assemblage (les couleurs n'y changent rien).

## Niveaux gardés par maillage.
const LEVELS := 4

static var _cache := {}


## arrays : le maillage assemblé. parts : [[nom de la pièce, premier sommet, tableaux de la pièce], …]
## dans l'ordre d'assemblage.
static func build(arrays: Array, parts: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lighter(parts))
	return mesh


## Les versions allégées d'un assemblage : {écart: triangles}.
static func lighter(parts: Array) -> Dictionary:
	var lods := {}
	var last := 0.0
	for level in LEVELS:
		var idx := PackedInt32Array()
		var error := 0.0
		for p: Array in parts:
			var steps := _levels(p[0], p[2])
			var one: PackedInt32Array = p[2][Mesh.ARRAY_INDEX]
			if not steps.is_empty():
				var s: Array = steps[mini(level, steps.size() - 1)]
				error = maxf(error, s[0])
				one = s[1]
			var from := idx.size()
			idx.append_array(one)
			var base: int = p[1]
			for i in range(from, idx.size()):
				idx[i] += base
		if error <= last:
			break
		last = error
		lods[error] = idx
	return lods


## [[écart avec l'original (m), triangles], …] de plus en plus léger.
static func _levels(key: String, arrays: Array) -> Array:
	if _cache.has(key):
		return _cache[key]
	var out := []
	if (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= 180:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		im.generate_lods(25.0, 60.0, [])
		for i in im.get_surface_lod_count(0):
			var error := im.get_surface_lod_size(0, i)
			# Au-delà, la forme se défait : on garde le niveau d'avant.
			if error > 0.12 or i >= LEVELS:
				break
			out.append([error, im.get_surface_lod_indices(0, i)])
	_cache[key] = out
	return out
