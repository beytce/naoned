class_name VehicleModel
extends Node3D
## Petite citadine ronde. Regarde vers +X. Montre le conducteur derrière les vitres,
## fume quand elle est abîmée et s'assombrit quand elle est en panne.

const C := preload("res://scripts/render/palette.gd")

var body := Node3D.new()
var front_wheels: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var _spin := 0.0
var _color: Color
## Pièces de carrosserie (couleur de la voiture), pour l'aspect « épave ».
var _paint: Array[MeshInstance3D] = []
var _driver_look := {}
var _driver: CharacterModel
var _smoke: CPUParticles3D
var _wreck_shown := false
static var _mats := {}
static var _glass: StandardMaterial3D


var _lights: Array[MeshInstance3D] = []


func _init(color: Color, police := false) -> void:
	_color = color
	add_child(body)
	_paint.append(_part(body, MeshKit.rounded_box(3.0, 0.75, 1.7, 0.32, 3), color, Vector3(0, 0.62, 0)))
	# Vitres teintées, un peu transparentes : on devine le conducteur.
	var glass := _part(body, MeshKit.rounded_box(1.75, 0.7, 1.5, 0.3, 3), C.GLASS, Vector3(-0.2, 1.25, 0))
	glass.material_override = _glass_mat()
	_paint.append(_part(body, MeshKit.rounded_box(1.55, 0.14, 1.45, 0.07, 2), color, Vector3(-0.25, 1.62, 0)))
	for x in [-0.95, 0.55]:
		_paint.append(_part(body, MeshKit.rounded_box(0.12, 0.62, 1.52, 0.05, 1), color, Vector3(x, 1.25, 0)))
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


	if police:
		# Bandes bleues sur les portières et gyrophare sur le toit.
		for z in [-0.86, 0.86]:
			_part(body, MeshKit.rounded_box(1.6, 0.22, 0.04, 0.02, 1), Color("#6f86c9"), Vector3(0.1, 0.72, z))
		_part(body, MeshKit.rounded_box(0.34, 0.12, 1.0, 0.05, 1), C.WHITE, Vector3(-0.25, 1.74, 0))
		for z in [-0.28, 0.28]:
			var l := _part(body, MeshKit.rounded_box(0.3, 0.16, 0.42, 0.06, 1), Color("#ff6b81") if z < 0 else Color("#6f9bff"), Vector3(-0.25, 1.84, z))
			l.material_override = (l.material_override as StandardMaterial3D).duplicate()
			_lights.append(l)
	_smoke = _make_smoke()
	add_child(_smoke)


static func _glass_mat() -> StandardMaterial3D:
	if _glass == null:
		_glass = MeshKit.mat(C.GLASS).duplicate() as StandardMaterial3D
		_glass.albedo_color = Color(C.GLASS, 0.55)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.2
	return _glass


## Fumée sous le capot : quelques boules grises qui montent et s'effacent.
static func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 14
	p.lifetime = 1.4
	p.position = Vector3(1.0, 1.0, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 8
	mesh.rings = 4
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.mesh = mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 18.0
	p.gravity = Vector3(0.4, 1.2, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.83, 0.88, 0.75))
	fade.set_color(1, Color(0.9, 0.88, 0.92, 0.0))
	p.color_ramp = fade
	p.local_coords = false
	return p


## Qui est au volant (apparence de figurine) ; {} = personne.
func set_driver(look: Dictionary) -> void:
	if look == _driver_look:
		return
	_driver_look = look
	if _driver:
		_driver.queue_free()
		_driver = null
	if look.is_empty():
		return
	_driver = CharacterModel.new(look)
	_driver.scale *= 0.78
	_driver.position = Vector3(-0.15, 0.22, -0.34)
	body.add_child(_driver)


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
	# Abîmée : elle fume ; en panne : fumée sombre, peinture ternie, carrosserie affaissée.
	_smoke.emitting = v.health < Vehicle.SMOKE_AT
	if v.wrecked and not _wreck_shown:
		_wreck_shown = true
		_smoke.amount = 24
		_smoke.color_ramp.set_color(0, Color(0.42, 0.4, 0.46, 0.85))
		_smoke.color_ramp.set_color(1, Color(0.6, 0.58, 0.62, 0.0))
		var dull := _mat(_color.darkened(0.45).lerp(Color("#8a8496"), 0.35))
		for part in _paint:
			part.material_override = dull
		body.rotation.z = 0.06
	if v.wrecked:
		body.position.y = -0.08
	# Gyrophare : les deux feux s'allument tour à tour.
	if not _lights.is_empty():
		var on := v.siren and not v.wrecked
		var t := Time.get_ticks_msec() / 160
		for i in _lights.size():
			var m := _lights[i].material_override as StandardMaterial3D
			var lit := on and (t % 2 == i)
			m.emission_enabled = lit
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 2.5 if lit else 0.0
