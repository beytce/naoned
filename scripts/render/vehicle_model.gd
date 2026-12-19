class_name VehicleModel
extends Node3D
## La Bulle : petite citadine ronde. Regarde vers +X.

const C := preload("res://scripts/render/palette.gd")

var body := Node3D.new()
var front_wheels: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var _spin := 0.0
static var _mats := {}


func _init(color: Color) -> void:
	add_child(body)
	_part(body, MeshKit.rounded_box(3.0, 0.75, 1.7, 0.32, 3), color, Vector3(0, 0.62, 0))
	_part(body, MeshKit.rounded_box(1.75, 0.7, 1.5, 0.3, 3), C.GLASS, Vector3(-0.2, 1.25, 0))
	_part(body, MeshKit.rounded_box(1.55, 0.14, 1.45, 0.07, 2), color, Vector3(-0.25, 1.62, 0))
	for x in [-0.95, 0.55]:
		_part(body, MeshKit.rounded_box(0.12, 0.62, 1.52, 0.05, 1), color, Vector3(x, 1.25, 0))
	_part(body, MeshKit.rounded_box(0.25, 0.28, 1.6, 0.12), C.WHITE, Vector3(1.45, 0.42, 0))
	_part(body, MeshKit.rounded_box(0.25, 0.28, 1.6, 0.12), C.WHITE, Vector3(-1.45, 0.42, 0))
	for z in [-0.55, 0.55]:
		_part(body, MeshKit.sphere_arrays(0.15, 12), Color("#fffbe0"), Vector3(1.48, 0.72, z))
		_part(body, MeshKit.sphere_arrays(0.15, 12), Color("#ff8a8a"), Vector3(-1.48, 0.72, z))
	_part(body, MeshKit.cylinder_arrays(0.02, 0.02, 0.5, 4), C.METAL, Vector3(-0.8, 1.9, 0.5))
	_part(body, MeshKit.sphere_arrays(0.09, 10), C.CORAL, Vector3(-0.8, 2.15, 0.5))
	for x in [1.0, -1.0]:
		for z in [-0.78, 0.78]:
			var holder := Node3D.new()
			holder.position = Vector3(x, 0.36, z)
			add_child(holder)
			var w := _part(holder, MeshKit.cylinder_arrays(0.36, 0.36, 0.32, 16), Color("#4a4560"), Vector3.ZERO)
			w.rotation.x = PI / 2
			var hub := _part(w, MeshKit.cylinder_arrays(0.16, 0.16, 0.34, 10), C.WHITE, Vector3.ZERO)
			hub.rotation = Vector3.ZERO
			wheels.append(w)
			if x > 0:
				front_wheels.append(holder)


func _part(parent: Node3D, arrays: Array, color: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = MeshKit.mesh_from(arrays)
	m.material_override = _mat(color)
	m.position = pos
	parent.add_child(m)
	return m


static func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _mats.has(key):
		var m := MeshKit.mat(color).duplicate() as StandardMaterial3D
		m.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
		m.stencil_color = Color(0.48, 0.36, 1.0, 0.4)
		_mats[key] = m
	return _mats[key]


func sync(v: Vehicle, delta: float) -> void:
	for fw in front_wheels:
		fw.rotation.y = -v.steer * 0.5
	_spin += v.speed * delta / 0.36
	for w in wheels:
		w.rotation = Vector3(PI / 2, 0, 0)
		w.rotate_object_local(Vector3.UP, -_spin)
	# Roulis et tangage façon jouet
	var roll := -v.steer * minf(1.0, absf(v.speed) / 10.0) * 0.12
	body.rotation.x = lerpf(body.rotation.x, roll, minf(1.0, delta * 8.0))
	body.rotation.y = v.slip
	body.position.y = sin(Time.get_ticks_msec() / 90.0) * 0.012 * minf(1.0, absf(v.speed))
