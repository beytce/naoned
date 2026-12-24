class_name HoseLine
extends MeshInstance3D
## Un tuyau, un câble, un jet d'eau : un tube souple refait quand sa ligne change (étape 41, lot C).

const SIDES := 6

var _arr := ArrayMesh.new()
var _seen := PackedVector3Array()


func _init(mat: Material) -> void:
	mesh = _arr
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Matière unie et un peu brillante (tuyau de toile, câble).
static func cloth(color: Color, shine := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0 - shine
	return m


## L'eau du jet : blanche et bleue, translucide.
static func water() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.93, 1.0, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## pts : la ligne (monde) ; wide : rayon au départ et à l'arrivée ; pulse : ondulation du rayon (eau sous pression).
func line(pts: PackedVector3Array, wide: Vector2, pulse := 0.0) -> void:
	visible = pts.size() > 1
	if not visible or (pulse == 0.0 and pts == _seen):
		return
	_seen = pts
	global_transform = Transform3D()
	var time := Time.get_ticks_msec() / 1000.0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in pts.size():
		var way := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if way.length_squared() < 0.5:
			way = Vector3.RIGHT
		var a := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
		var b := way.cross(a)
		var u := float(i) / (pts.size() - 1)
		var r := lerpf(wide.x, wide.y, u) * (1.0 + pulse * sin(u * 26.0 - time * 22.0))
		for k in SIDES:
			var ang := TAU * k / SIDES
			var out := a * cos(ang) + b * sin(ang)
			v.append(pts[i] + out * r)
			n.append(out)
			if i > 0:
				var here := i * SIDES + k
				var next := i * SIDES + (k + 1) % SIDES
				idx.append_array([here - SIDES, here, next, here - SIDES, next, next - SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	_arr.clear_surfaces()
	_arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
