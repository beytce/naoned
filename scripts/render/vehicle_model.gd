class_name VehicleModel
extends Node3D
## Véhicule (citadine, berline, taxi, camionnette, pick-up, vélo, trottinette). Regarde vers +X. Montre le conducteur derrière les vitres,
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
var _lamp_parts: Array[MeshInstance3D] = []
var _taxi_sign: MeshInstance3D
var _style := "citadine"
static var _night_on := false
## Où s'assoit (ou se tient) le conducteur, et à quelle échelle.
const SEATS := {
	"citadine": [Vector3(-0.15, 0.22, -0.34), 0.78], "police": [Vector3(-0.15, 0.22, -0.34), 0.78],
	"berline": [Vector3(-0.05, 0.12, -0.36), 0.78], "taxi": [Vector3(-0.05, 0.12, -0.36), 0.78],
	"camionnette": [Vector3(0.95, 0.45, -0.4), 0.78], "pickup": [Vector3(0.3, 0.2, -0.36), 0.78],
	"cabriolet": [Vector3(-0.35, -0.02, -0.38), 0.78],
	"velo": [Vector3(-0.12, 0.38, 0), 1.0], "trottinette": [Vector3(-0.08, 0.34, 0), 1.0],
}


func _init(color: Color, style := "citadine") -> void:
	_color = color
	_style = style
	add_child(body)
	match style:
		"velo":
			_build_bike(color)
		"trottinette":
			_build_scooter(color)
		"berline", "taxi":
			_build_sedan(color, style == "taxi")
		"camionnette":
			_build_van(color)
		"pickup":
			_build_pickup(color)
		"cabriolet":
			_build_cabriolet(color)
		_:
			_build_city(color, style == "police")
	_smoke = _make_smoke()
	if style in ["velo", "trottinette"]:
		_smoke.amount = 1
	add_child(_smoke)


## Petite citadine ronde (et sa version police).
func _build_city(color: Color, police: bool) -> void:
	_paint.append(_part(body, MeshKit.rounded_box(3.0, 0.75, 1.7, 0.32, 3), color, Vector3(0, 0.62, 0)))
	# Vitres teintées, un peu transparentes : on devine le conducteur.
	_glass_part(MeshKit.rounded_box(1.75, 0.7, 1.5, 0.3, 3), Vector3(-0.2, 1.25, 0))
	_paint.append(_part(body, MeshKit.rounded_box(1.55, 0.14, 1.45, 0.07, 2), color, Vector3(-0.25, 1.62, 0)))
	for x in [-0.95, 0.55]:
		_paint.append(_part(body, MeshKit.rounded_box(0.12, 0.62, 1.52, 0.05, 1), color, Vector3(x, 1.25, 0)))
	_bumpers(1.45, 1.6)
	_lamps(1.48, 0.72, 0.55)
	_part(body, MeshKit.cylinder_arrays(0.02, 0.02, 0.5, 4), C.METAL, Vector3(-0.8, 1.9, 0.5))
	_part(body, MeshKit.sphere_arrays(0.09, 10), C.CORAL, Vector3(-0.8, 2.15, 0.5))
	_wheels([1.0, -1.0], 0.78, 0.36)
	if police:
		# Bandes bleues sur les portières et gyrophare sur le toit.
		for z in [-0.86, 0.86]:
			_part(body, MeshKit.rounded_box(1.6, 0.22, 0.04, 0.02, 1), Color("#6f86c9"), Vector3(0.1, 0.72, z))
		_part(body, MeshKit.rounded_box(0.34, 0.12, 1.0, 0.05, 1), C.WHITE, Vector3(-0.25, 1.74, 0))
		for z in [-0.28, 0.28]:
			var l := _part(body, MeshKit.rounded_box(0.3, 0.16, 0.42, 0.06, 1), Color("#ff6b81") if z < 0 else Color("#6f9bff"), Vector3(-0.25, 1.84, z))
			l.material_override = (l.material_override as StandardMaterial3D).duplicate()
			_lights.append(l)


## Berline allongée, plus basse, avec un coffre (et le taxi, enseigne sur le toit).
func _build_sedan(color: Color, taxi: bool) -> void:
	_paint.append(_part(body, MeshKit.rounded_box(3.6, 0.62, 1.75, 0.26, 3), color, Vector3(0, 0.58, 0)))
	_glass_part(MeshKit.rounded_box(1.85, 0.58, 1.55, 0.26, 3), Vector3(-0.15, 1.12, 0))
	_paint.append(_part(body, MeshKit.rounded_box(1.6, 0.12, 1.5, 0.06, 2), color, Vector3(-0.2, 1.43, 0)))
	for x in [-0.95, 0.65]:
		_paint.append(_part(body, MeshKit.rounded_box(0.12, 0.52, 1.56, 0.05, 1), color, Vector3(x, 1.12, 0)))
	# Bas de caisse plus sombre et chrome sous les vitres.
	_part(body, MeshKit.rounded_box(3.4, 0.14, 1.8, 0.06, 1), color.darkened(0.35), Vector3(0, 0.34, 0))
	_part(body, MeshKit.rounded_box(1.9, 0.05, 1.6, 0.02, 1), C.METAL, Vector3(-0.15, 0.86, 0))
	_bumpers(1.75, 1.66)
	_lamps(1.78, 0.68, 0.6)
	_wheels([1.15, -1.15], 0.8, 0.34)
	if taxi:
		var sign := _part(body, MeshKit.rounded_box(0.32, 0.22, 0.8, 0.08, 2), Color("#fffaf0"), Vector3(-0.2, 1.6, 0))
		sign.material_override = (sign.material_override as StandardMaterial3D).duplicate()
		_taxi_sign = sign
		# Damier sur les portières.
		for z in [-0.89, 0.89]:
			for i in 6:
				_part(body, MeshKit.rounded_box(0.2, 0.1, 0.03, 0.0, 1), Color("#3d3550") if i % 2 == 0 else C.WHITE, Vector3(-0.5 + i * 0.2, 0.7, z))


## Camionnette : petit capot devant, grande caisse derrière.
func _build_van(color: Color) -> void:
	_paint.append(_part(body, MeshKit.rounded_box(3.9, 0.7, 1.9, 0.26, 3), color, Vector3(0, 0.6, 0)))
	_paint.append(_part(body, MeshKit.rounded_box(2.7, 1.45, 1.86, 0.3, 3), color, Vector3(-0.55, 1.55, 0)))
	_glass_part(MeshKit.rounded_box(0.5, 0.6, 1.7, 0.2, 2), Vector3(0.88, 1.45, 0))
	_paint.append(_part(body, MeshKit.rounded_box(0.9, 0.95, 1.86, 0.3, 3), color, Vector3(1.15, 1.1, 0)))
	# Bande de couleur et porte arrière.
	for z in [-0.95, 0.95]:
		_part(body, MeshKit.rounded_box(2.4, 0.3, 0.03, 0.02, 1), color.darkened(0.25), Vector3(-0.6, 1.45, z))
	_part(body, MeshKit.rounded_box(0.03, 1.1, 0.04, 0.0, 1), color.darkened(0.3), Vector3(-1.92, 1.45, 0))
	_bumpers(1.9, 1.8)
	_lamps(1.96, 0.75, 0.62)
	_wheels([1.25, -1.2], 0.86, 0.38)


## Cabriolet : long et bas, capot allongé, pare-brise seul, deux sièges à l'air libre.
func _build_cabriolet(color: Color) -> void:
	_paint.append(_part(body, MeshKit.rounded_box(3.7, 0.58, 1.75, 0.28, 3), color, Vector3(0, 0.55, 0)))
	# Capot bombé et coffre arrondi.
	_paint.append(_part(body, MeshKit.rounded_box(1.3, 0.16, 1.6, 0.08, 2), color, Vector3(1.05, 0.88, 0)))
	_paint.append(_part(body, MeshKit.rounded_box(0.9, 0.14, 1.6, 0.07, 2), color, Vector3(-1.3, 0.87, 0)))
	# Habitacle ouvert : fond sombre, deux sièges crème, pare-brise incliné.
	_part(body, MeshKit.rounded_box(1.3, 0.06, 1.5, 0.02, 1), Color("#4a4060"), Vector3(-0.3, 0.84, 0))
	for z in [-0.38, 0.38]:
		_part(body, MeshKit.rounded_box(0.42, 0.5, 0.56, 0.12, 2), Color("#fff3e2"), Vector3(-0.62, 1.05, z))
	var shield := _glass_part(MeshKit.rounded_box(0.08, 0.42, 1.55, 0.04, 1), Vector3(0.38, 1.08, 0))
	shield.rotation.z = 0.45
	_part(body, MeshKit.rounded_box(1.7, 0.05, 1.8, 0.02, 1), C.METAL, Vector3(0, 0.6, 0))
	_bumpers(1.85, 1.66)
	_lamps(1.88, 0.62, 0.58)
	_wheels([1.2, -1.15], 0.8, 0.34)


## Pick-up : cabine et benne ouverte.
func _build_pickup(color: Color) -> void:
	_paint.append(_part(body, MeshKit.rounded_box(3.8, 0.72, 1.85, 0.26, 3), color, Vector3(0, 0.66, 0)))
	_glass_part(MeshKit.rounded_box(1.2, 0.62, 1.6, 0.24, 2), Vector3(0.25, 1.3, 0))
	_paint.append(_part(body, MeshKit.rounded_box(1.1, 0.12, 1.6, 0.06, 2), color, Vector3(0.2, 1.64, 0)))
	_paint.append(_part(body, MeshKit.rounded_box(0.12, 0.6, 1.62, 0.04, 1), color, Vector3(-0.35, 1.3, 0)))
	# Benne : fond sombre et rebords.
	_part(body, MeshKit.rounded_box(1.55, 0.06, 1.6, 0.02, 1), Color("#5a5068"), Vector3(-1.05, 1.03, 0))
	for z in [-0.88, 0.88]:
		_paint.append(_part(body, MeshKit.rounded_box(1.6, 0.32, 0.1, 0.04, 1), color, Vector3(-1.05, 1.18, z)))
	_paint.append(_part(body, MeshKit.rounded_box(0.1, 0.32, 1.85, 0.04, 1), color, Vector3(-1.85, 1.18, 0)))
	_part(body, MeshKit.rounded_box(0.6, 0.35, 0.7, 0.1, 2), Color("#c79a6b"), Vector3(-1.1, 1.25, 0.3))
	_bumpers(1.85, 1.75)
	_lamps(1.88, 0.8, 0.6)
	_wheels([1.2, -1.2], 0.84, 0.4)


## Vélo en libre-service, version jouet : gros pneus, cadre épais, garde-boue et panier.
func _build_bike(color: Color) -> void:
	_two_wheel(0.68, 0.4, 0.16)
	var frame := color
	_paint.append(_stick(Vector3(0.6, 0.45, 0), Vector3(-0.05, 0.82, 0), 0.075, frame))
	_paint.append(_stick(Vector3(-0.05, 0.82, 0), Vector3(-0.12, 0.4, 0), 0.075, frame))
	_paint.append(_stick(Vector3(-0.12, 0.4, 0), Vector3(-0.68, 0.4, 0), 0.06, frame))
	_paint.append(_stick(Vector3(-0.05, 0.82, 0), Vector3(-0.68, 0.4, 0), 0.06, frame))
	_paint.append(_stick(Vector3(0.68, 0.4, 0), Vector3(0.52, 1.08, 0), 0.07, frame))
	_stick(Vector3(0.52, 1.1, -0.34), Vector3(0.52, 1.1, 0.34), 0.05, C.METAL)
	for z in [-0.34, 0.34]:
		_part(body, MeshKit.sphere_arrays(0.07, 8), Color("#4a4560"), Vector3(0.52, 1.1, z))
	# Garde-boue à la couleur de la flotte.
	for x in [0.68, -0.68]:
		_paint.append(_part(body, MeshKit.rounded_box(0.62, 0.08, 0.22, 0.04, 1), color.lightened(0.15), Vector3(x, 0.84, 0)))
	_part(body, MeshKit.rounded_box(0.38, 0.12, 0.22, 0.06, 2), Color("#4a4560"), Vector3(-0.08, 0.94, 0))
	_part(body, MeshKit.rounded_box(0.42, 0.3, 0.46, 0.06, 1), C.WHITE, Vector3(0.88, 0.98, 0))
	_paint.append(_part(body, MeshKit.rounded_box(0.44, 0.12, 0.48, 0.04, 1), color, Vector3(0.88, 1.0, 0)))
	_part(body, MeshKit.sphere_arrays(0.07, 8), Color("#fffbe0"), Vector3(0.66, 1.0, 0))


## Trottinette électrique : plateau large, colonne, guidon, petites roues pleines.
func _build_scooter(color: Color) -> void:
	_two_wheel(0.48, 0.2, 0.14)
	_paint.append(_part(body, MeshKit.rounded_box(1.05, 0.14, 0.34, 0.06, 2), color, Vector3(0, 0.26, 0)))
	_part(body, MeshKit.rounded_box(0.85, 0.03, 0.28, 0.01, 1), Color("#4a4560"), Vector3(-0.02, 0.33, 0))
	_paint.append(_stick(Vector3(0.48, 0.28, 0), Vector3(0.42, 1.22, 0), 0.06, color))
	_stick(Vector3(0.42, 1.22, -0.3), Vector3(0.42, 1.22, 0.3), 0.045, C.METAL)
	for z in [-0.3, 0.3]:
		_part(body, MeshKit.sphere_arrays(0.065, 8), Color("#4a4560"), Vector3(0.42, 1.22, z))
	_part(body, MeshKit.sphere_arrays(0.08, 8), Color("#fffbe0"), Vector3(0.5, 1.02, 0))
	_paint.append(_part(body, MeshKit.rounded_box(0.36, 0.08, 0.2, 0.04, 1), color.lightened(0.15), Vector3(-0.48, 0.44, 0)))


func _glass_part(arrays: Array, pos: Vector3) -> MeshInstance3D:
	var glass := _part(body, arrays, C.GLASS, pos)
	glass.material_override = _glass_mat()
	return glass


func _bumpers(x: float, width: float) -> void:
	_part(body, MeshKit.rounded_box(0.25, 0.28, width, 0.12), C.WHITE, Vector3(x, 0.42, 0))
	_part(body, MeshKit.rounded_box(0.25, 0.28, width, 0.12), C.WHITE, Vector3(-x, 0.42, 0))


## Phares (devant) et feux arrière, qui s'allument la nuit.
func _lamps(x: float, y: float, z: float) -> void:
	for side in [-z, z]:
		var head := _part(body, MeshKit.sphere_arrays(0.15, 12), Color("#fffbe0"), Vector3(x, y, side))
		var tail := _part(body, MeshKit.sphere_arrays(0.15, 12), Color("#ff8a8a"), Vector3(-x, y, side))
		_lamp_parts.append(head)
		_lamp_parts.append(tail)


func _wheels(xs: Array, z: float, r: float) -> void:
	for x in xs:
		for side in [-z, z]:
			_wheel(Vector3(x, r, side), r, 0.32, x > 0)


func _wheel(at: Vector3, r: float, width: float, front: bool) -> void:
	var holder := Node3D.new()
	holder.position = at
	if _style in ["velo", "trottinette"]:
		body.add_child(holder)
	else:
		add_child(holder)
	var w := _part(holder, MeshKit.cylinder_arrays(r, r, width, 16), Color("#4a4560"), Vector3.ZERO)
	w.rotation.x = PI / 2
	_part(w, MeshKit.cylinder_arrays(r * 0.45, r * 0.45, width + 0.02, 10), C.WHITE, Vector3.ZERO)
	wheels.append(w)
	if front:
		front_wheels.append(holder)


func _two_wheel(x: float, r: float, width: float) -> void:
	_wheel(Vector3(x, r, 0), r, width, true)
	_wheel(Vector3(-x, r, 0), r, width, false)


## Tube droit entre deux points (cadre, guidon).
func _stick(a: Vector3, b: Vector3, r: float, color: Color) -> MeshInstance3D:
	var m := _part(body, MeshKit.cylinder_arrays(r, r, a.distance_to(b), 6), color, (a + b) / 2.0)
	var dir := (b - a).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		m.basis = Basis(Quaternion(Vector3.UP, dir))
	return m


## Phares et feux arrière de tous les véhicules : allumés la nuit (matériaux partagés).
static func set_night(on: bool) -> void:
	if on == _night_on:
		return
	_night_on = on
	for pair in [["#fffbe0", 2.2], ["#ff8a8a", 1.4]]:
		var m := _mat(Color(pair[0]))
		m.emission_enabled = on
		m.emission = Color(pair[0])
		m.emission_energy_multiplier = pair[1]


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
	var seat: Array = SEATS.get(_style, SEATS.citadine)
	_driver.scale *= seat[1]
	_driver.position = seat[0]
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
	# Roulis et tangage façon jouet ; un deux-roues penche dans les virages (sur sa béquille à l'arrêt).
	var roll := -v.steer * minf(1.0, absf(v.speed) / 10.0) * 0.12
	if v.two_wheels:
		roll = -v.steer * minf(1.0, absf(v.speed) / 4.0) * 0.35 if v.occupied or not v.driver.is_empty() else 0.12
		if _driver:
			_driver.animate(absf(v.speed) * 0.6 if _style == "velo" else 0.0, delta)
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
	if _taxi_sign:
		var sm := _taxi_sign.material_override as StandardMaterial3D
		sm.emission_enabled = _night_on and not v.wrecked
		sm.emission = Color("#ffe27a")
		sm.emission_energy_multiplier = 1.6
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
