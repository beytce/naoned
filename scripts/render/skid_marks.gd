class_name SkidMarks
extends MultiMeshInstance3D
## Traces de pneus sur la chaussée : dérapage au frein à main, freinage brusque, virage serré,
## démarrage en trombe. Des bouts de bande sombre posés sous les roues ; les plus anciens
## laissent la place aux nouveaux (MAX traces en tout).

const MAX := 900
## Longueur d'un bout de trace (m).
const STEP := 0.35

var world: ZoneWorld
var _next := 0
var _count := 0
## Par voiture (id de l'instance) : dernières positions des roues marquées.
var _last := {}


func _init(w: ZoneWorld) -> void:
	world = w
	name = "TracesDePneus"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.06, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = -1
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm


## La voiture laisse-t-elle des traces ? Renvoie les roues qui marquent : "rear" ou "all", ou "".
static func marking(v: Vehicle) -> String:
	if v is Boat or v.two_wheels or v.overturned or v.burnt or absf(v.speed) < 3.0:
		return ""
	if v.accel < -14.0 and absf(v.speed) > 5.0:
		return "all"
	if absf(v.slip) > 0.12 or absf(v.lateral) > 11.0:
		return "rear"
	if v.accel > 8.5 and absf(v.speed) < 9.0:
		return "rear"
	if v.flat.has(true) and absf(v.speed) > 6.0:
		return "flat"
	return ""


func update(vehicles: Array) -> void:
	for v: Vehicle in vehicles:
		var key := v.get_instance_id()
		var mode := marking(v)
		if mode == "":
			_last.erase(key)
			continue
		var wx: float = v.spec.length * 0.31
		var hw: float = v.spec.width / 2.0 - 0.18
		var f := v.forward
		var l := v.left_side()
		var wheels: Array[Vector2] = []
		for i in 4:
			var front := i < 2
			if mode == "rear" and front:
				continue
			if mode == "flat" and not v.flat[i]:
				continue
			wheels.append(v.pos2 + f * (wx if front else -wx) + l * (hw if i % 2 == 0 else -hw))
		var prev: Array = _last.get(key, [])
		if prev.size() != wheels.size():
			_last[key] = wheels
			continue
		if (wheels[0] as Vector2).distance_to(prev[0]) < STEP:
			continue
		for i in wheels.size():
			_mark(prev[i], wheels[i])
		_last[key] = wheels
	for key in _last.keys():
		if not is_instance_id_valid(key):
			_last.erase(key)


func _mark(a: Vector2, b: Vector2) -> void:
	var mid := (a + b) / 2.0
	var d := b - a
	var len := d.length()
	if len > 3.0:
		return
	var y := world.ground_at(mid) + 0.025
	var basis := Basis(Vector3.UP, -d.angle()).scaled_local(Vector3(len + 0.04, 1.0, 0.2))
	multimesh.set_instance_transform(_next, Transform3D(basis, Vector3(mid.x, y, mid.y)))
	_next = (_next + 1) % MAX
	_count = mini(_count + 1, MAX)
	multimesh.visible_instance_count = _count
