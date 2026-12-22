class_name VehicleModel
extends Node3D
## Véhicule (citadine, berline, taxi, camionnette, pick-up, vélo, trottinette). Regarde vers +X. Montre le conducteur derrière les vitres,
## fume quand elle est abîmée et s'assombrit quand elle est en panne.

const C := preload("res://scripts/render/palette.gd")
## Pièces mobiles (portières, capot, pare-chocs) : charnières écrites par tools/blender/vehicles.py.
const RIG_DATA := preload("res://assets/models/vehicles_rig.gd")
const MODEL_OF := {"citadine": "car_citadine", "police": "car_citadine", "berline": "car_berline", "taxi": "car_berline",
	"camionnette": "car_camionnette", "pickup": "car_pickup", "cabriolet": "car_cabriolet"}

## Où envoyer une pièce arrachée (portière, pare-chocs…) : f(node, vitesse, taille), réglé par le jeu
## (elle devient un objet physique). Sans lui, la pièce disparaît.
static var debris_sink: Callable

var body := Node3D.new()
var front_wheels: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var _spin := 0.0
var _fall := 0.0
## Suspension : tangage (x) et roulis (y) de la caisse et leurs vitesses ; débattement vertical.
var _susp := Vector2.ZERO
var _susp_v := Vector2.ZERO
var _heave := 0.0
var _heave_v := 0.0
var _last_impact := 0.0
var _color: Color
## Pièces de carrosserie (couleur de la voiture), pour l'aspect « épave ».
var _paint: Array[MeshInstance3D] = []
var _driver_look := {}
var _driver: CharacterModel
var _smoke: CPUParticles3D
var _wreck_shown := false
## Pièces qui se cabossent : {mi, arrays, orig, owner (pièce mobile ou "")}.
var _deform: Array = []
## Pivots des pièces mobiles : "door_0", "door_1", "hood", "bumper_0", "bumper_1".
var _pivots := {}
var _rig: Dictionary = {}
var _front_lamps: Array[MeshInstance3D] = []
var _rear_lamps: Array[MeshInstance3D] = []
var _glass_parts: Array[MeshInstance3D] = []
var _glass_level := 0
var _fire: CPUParticles3D
var _burnt_shown := false
var _wheel_holders: Array[Node3D] = []
var _flat_shown := [false, false, false, false]
var _broken_shown := {"front": false, "rear": false}
static var _mats := {}
static var _glass: StandardMaterial3D


var _lights: Array[MeshInstance3D] = []
var _lamp_parts: Array[MeshInstance3D] = []
var _taxi_sign: MeshInstance3D
var _forks: Node3D
var _plough: Node3D
## Roues modelées à part (tracteur) : [nœud qui tourne, rayon].
var _axles: Array = []
var _style := "citadine"
static var _night_on := false
## Taille des modèles tels qu'ils sont dessinés (longueur, largeur) : le modèle est étiré
## à la taille réelle donnée dans data/vehicles.gd (longueur et hauteur ensemble, largeur à part).
const DRAWN := {"citadine": [3.0, 1.7], "police": [3.0, 1.7], "berline": [3.6, 1.75], "taxi": [3.6, 1.75],
	"camionnette": [3.9, 1.9], "pickup": [3.8, 1.85], "cabriolet": [3.7, 1.75], "chariot": [2.6, 1.1], "tracteur": [3.6, 1.9], "velo": [1.7, 0.6],
	"trottinette": [1.2, 0.5]}
## Taille du conducteur dessinée avec les modèles (échelle des figurines à l'époque).
const DRAWN_FIGURE := 1.25
## Où s'assoit (ou se tient) le conducteur, et à quelle échelle.
const SEATS := {
	"citadine": [Vector3(-0.15, 0.22, -0.34), 0.78], "police": [Vector3(-0.15, 0.22, -0.34), 0.78],
	"berline": [Vector3(-0.05, 0.12, -0.36), 0.78], "taxi": [Vector3(-0.05, 0.12, -0.36), 0.78],
	"camionnette": [Vector3(0.95, 0.45, -0.4), 0.78], "pickup": [Vector3(0.3, 0.2, -0.36), 0.78],
	"cabriolet": [Vector3(-0.35, -0.02, -0.38), 0.78],
	"chariot": [Vector3(-0.1, 0.42, 0), 1.0], "tracteur": [Vector3(-0.62, 0.52, 0), 1.0],
	"velo": [Vector3(-0.12, 0.38, 0), 1.0], "trottinette": [Vector3(-0.08, 0.34, 0), 1.0],
}


## Petits bateaux (étape 22) : modèle, place du pilote, caisses à bord.
const BOATS := {
	"vedette": {"model": "speedboat_0", "seat": Vector3(-0.6, 0.34, 0.45), "hold": [Vector3(-1.9, 0.36, -0.55), Vector3(-1.9, 0.36, 0.0), Vector3(-1.9, 0.36, 0.55), Vector3(-1.9, 0.78, -0.3), Vector3(-1.9, 0.78, 0.3), Vector3(-1.3, 0.36, 0.0)]},
	"douane": {"model": "customs_boat_0", "seat": Vector3(0.2, 1.0, 0.3), "hold": [Vector3(-2.2, 1.0, -0.6), Vector3(-2.2, 1.0, 0.0), Vector3(-2.2, 1.0, 0.6), Vector3(-4.4, 1.0, -0.4), Vector3(-4.4, 1.0, 0.4), Vector3(-2.2, 1.45, 0.0)]},
	"chalutier": {"model": "trawler_0", "seat": Vector3(2.6, 1.9, 0), "hold": []},
	"remorqueur": {"model": "tug_0", "seat": Vector3(2.2, 3.2, 0), "hold": []},
}
## Matière du décor, donnée par le jeu avant de créer les bateaux.
static var boat_material: Material
var _boat := {}
var _hull: MeshInstance3D
var _wake: CPUParticles3D
var _spray: CPUParticles3D
var _cargo_shown := -1
var _cargo_nodes: Array[Node3D] = []


static func _kit_mesh(model: String, paint: Dictionary) -> Mesh:
	var kit := MeshKit.new()
	PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
	return kit.build()


## Couleurs du bateau (données du port).
func set_boat(def: Dictionary) -> void:
	_hull.mesh = _kit_mesh(_boat.model, {"paint": Color(def.color), "paint2": Color(def.get("color2", "#e6e0d0"))})


func _build_boat(style: String) -> void:
	_boat = BOATS[style]
	_hull = MeshInstance3D.new()
	_hull.material_override = boat_material
	body.add_child(_hull)
	var spec := preload("res://data/vehicles.gd").spec(style)
	_wake = _foam(130, 3.4, 0.75 if spec.length > 12.0 else 0.5)
	_wake.position = Vector3(-spec.length / 2.0, 0.03, 0)
	_wake.emission_box_extents = Vector3(0.3, 0.0, spec.width * 0.4)
	_wake.gravity = Vector3.ZERO
	add_child(_wake)
	_spray = _foam(40, 0.7, 0.16)
	_spray.position = Vector3(spec.length * 0.28, 0.1, 0)
	_spray.emission_box_extents = Vector3(0.5, 0.0, spec.width * 0.45)
	_spray.direction = Vector3(-0.3, 1, 0)
	_spray.spread = 50.0
	_spray.initial_velocity_min = 1.0
	_spray.initial_velocity_max = 2.4
	_spray.gravity = Vector3(0, -7.0, 0)
	add_child(_spray)


## Écume : petits ronds blancs à plat qui s'étalent et s'effacent.
static func _foam(amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	var mesh := CylinderMesh.new()
	mesh.top_radius = size
	mesh.bottom_radius = size
	mesh.height = 0.02
	mesh.radial_segments = 8
	mesh.rings = 0
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.direction = Vector3(-1, 0, 0)
	p.spread = 18.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.95, 0.98, 1.0, 0.7))
	ramp.set_color(1, Color(0.8, 0.93, 0.97, 0.0))
	p.color_ramp = ramp
	p.local_coords = false
	p.emitting = false
	return p


## Le bateau sur l'eau : il se cabre en accélérant, se penche dans les virages, roule avec la houle.
func _sync_boat(v: Vehicle, delta: float) -> void:
	var b := v as Boat
	var t := Time.get_ticks_msec() / 1000.0 + float(v.get_instance_id() % 97)
	var small: bool = v.spec.length < 12.0
	var fast := clampf(absf(v.speed) / float(v.spec.max_speed), 0.0, 1.0)
	var pitch: float = (0.1 if small else 0.03) * fast * signf(v.speed) + clampf(v.accel * 0.012, -0.05, 0.07) + sin(t * 1.3) * (0.012 + 0.02 * fast)
	var roll: float = clampf(v.lateral * (0.016 if small else 0.006), -0.24, 0.24) + sin(t * 0.9) * 0.022
	var y := sin(t * 1.1) * 0.05 + (0.12 * fast if small else 0.0)
	if b.sinking >= 0.0:
		var k := clampf(b.sinking / Boat.SINK_TIME, 0.0, 1.0)
		y -= k * k * (4.0 + v.spec.length * 0.25)
		pitch += k * 0.5
		roll += k * 0.35
	visible = not b.sunk
	body.position.y = lerpf(body.position.y, y, minf(1.0, delta * 6.0))
	body.rotation.z = lerpf(body.rotation.z, pitch, minf(1.0, delta * 4.0))
	body.rotation.x = lerpf(body.rotation.x, roll, minf(1.0, delta * 4.0))
	_wake.emitting = absf(v.speed) > 1.0 and b.sinking < 1.0
	_spray.emitting = v.speed > (5.0 if small else 4.0) and b.sinking < 0.0
	_smoke.emitting = v.health < Vehicle.SMOKE_AT and b.sinking < 0.0
	sync_cargo(v.cargo)


## Caisses visibles à bord (bateaux) ou dans la benne (pick-up).
func sync_cargo(cargo: Array) -> void:
	if cargo.size() == _cargo_shown:
		return
	_cargo_shown = cargo.size()
	for n in _cargo_nodes:
		n.queue_free()
	_cargo_nodes.clear()
	var spots: Array = _boat.get("hold", []) if not _boat.is_empty() else PICKUP_BED
	if _style in ["chalutier", "remorqueur"]:
		var x := -2.6 if _style == "chalutier" else -7.2
		for k in 12:
			spots = spots + [Vector3(x - 0.7 * (k / 6), (0.98 if _style == "chalutier" else 1.28) + 0.42 * ((k / 3) % 2), -0.7 + 0.7 * (k % 3))]
	for k in mini(cargo.size(), spots.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = _kit_mesh("crate_" + String(cargo[k].good), {})
		mi.material_override = boat_material
		mi.position = spots[k]
		mi.scale = Vector3.ONE / scale
		body.add_child(mi)
		_cargo_nodes.append(mi)


const PICKUP_BED := [Vector3(-1.45, 0.62, -0.32), Vector3(-1.45, 0.62, 0.32), Vector3(-0.85, 0.62, -0.32), Vector3(-0.85, 0.62, 0.32), Vector3(-1.45, 0.95, 0.0), Vector3(-0.85, 0.95, 0.0)]


func _init(color: Color, style := "citadine") -> void:
	_color = color
	_style = style
	add_child(body)
	if BOATS.has(style):
		_build_boat(style)
		_smoke = _make_smoke()
		add_child(_smoke)
		return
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
		"chariot":
			_build_forklift(color)
		"tracteur":
			_build_tractor(color)
		_:
			_build_city(color, style == "police")
	var spec := preload("res://data/vehicles.gd").spec(style)
	var drawn: Array = DRAWN.get(style, DRAWN.citadine)
	var s: float = spec.length / drawn[0]
	scale = Vector3(s, s, spec.width / drawn[1])
	_smoke = _make_smoke()
	if style in ["velo", "trottinette"]:
		_smoke.amount = 1
	add_child(_smoke)


## Couleurs des matériaux des modèles Blender (tools/blender/vehicles.py), sauf la peinture.
const PART_COLORS := {"trim": "#2b2c30", "chrome": "#dcdcd8", "light_front": "#fffbe0", "light_rear": "#ff8a8a",
	"interior": "#3a3634", "plain": "#2f3136", "metal": "#9aa0a4", "seat": "#d8c3a0", "plate": "#f4f1e8", "hub": "#f1efe9", "paint2": "#e8c95a", "wood": "#a9794a", "tyre": "#26272b",
	"siren_red": "#e0424f", "siren_blue": "#3f6fe0", "sign": "#fffaf0", "basket": "#f2eadb"}


## Pose un modèle Blender : une pièce par matériau (peinture teintée, vitres, feux…).
func _model(name: String, parent: Node3D, color: Color, pos := Vector3.ZERO, deform_owner := "-") -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for part: Dictionary in PlantKit.parts(name):
		var mi := MeshInstance3D.new()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays)
		mi.mesh = mesh
		mi.position = pos
		var mname: String = part.material
		if deform_owner != "-":
			var arrays: Array = part.arrays.duplicate()
			arrays[Mesh.ARRAY_VERTEX] = (part.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			if arrays[Mesh.ARRAY_COLOR] != null:
				arrays[Mesh.ARRAY_COLOR] = (part.arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			_deform.append({"mi": mi, "arrays": arrays, "orig": part.arrays[Mesh.ARRAY_VERTEX], "owner": deform_owner})
		if mname == "light_front":
			_front_lamps.append(mi)
		elif mname == "light_rear":
			_rear_lamps.append(mi)
		match mname:
			"paint":
				mi.material_override = _mat(color)
				_paint.append(mi)
			"glass":
				mi.material_override = _glass_mat()
				_glass_parts.append(mi)
			"siren_red", "siren_blue", "sign":
				mi.material_override = _mat(Color(PART_COLORS[mname])).duplicate()
				if mname == "sign":
					_taxi_sign = mi
				else:
					_lights.append(mi)
			_:
				mi.material_override = _mat(Color(PART_COLORS.get(mname, "#888888")))
				if mname.begins_with("light"):
					_lamp_parts.append(mi)
		parent.add_child(mi)
		out.append(mi)
	return out


## Citadine ronde (et sa version police : bandes bleues et rampe lumineuse).
func _build_city(color: Color, police: bool) -> void:
	_rigged("car_citadine", color)
	_wheels([1.0, -1.0], 0.79, 0.36)
	if police:
		for z in [-0.86, 0.86]:
			_part(body, MeshKit.rounded_box(1.6, 0.2, 0.03, 0.01, 1), Color("#2f4a8a"), Vector3(0.05, 0.7, z))
		_model("police_bar", body, color, Vector3(-0.2, 1.7, 0))


## Carrosserie (qui se cabosse) et ses pièces mobiles posées sur leurs charnières.
func _rigged(name: String, color: Color) -> void:
	_model(name, body, color, Vector3.ZERO, "")
	_rig = RIG_DATA.RIG.get(name, {})
	for i in _rig.get("doors", []).size():
		var dd: Dictionary = _rig.doors[i]
		var pv := Node3D.new()
		pv.position = Vector3(dd.hinge[0], dd.hinge[1], dd.hinge[2])
		body.add_child(pv)
		_model("%s_door_%d" % [name, i], pv, color, Vector3.ZERO, "door_%d" % i)
		_pivots["door_%d" % i] = pv
	if _rig.get("hood") != null:
		var pv := Node3D.new()
		var h: Array = _rig.hood.hinge
		pv.position = Vector3(h[0], h[1], h[2])
		body.add_child(pv)
		_model(name + "_hood", pv, color, Vector3.ZERO, "hood")
		_pivots["hood"] = pv
	for k in _rig.get("bumpers", []).size():
		var pv := Node3D.new()
		var a: Array = _rig.bumpers[k].at
		pv.position = Vector3(a[0], a[1], a[2])
		pv.set_meta("base", pv.position)
		body.add_child(pv)
		_model("%s_bumper_%d" % [name, k], pv, color, Vector3.ZERO, "bumper_%d" % k)
		_pivots["bumper_%d" % k] = pv


## Berline allongée avec un coffre (et le taxi, enseigne sur le toit et damier).
func _build_sedan(color: Color, taxi: bool) -> void:
	_rigged("car_berline", color)
	_wheels([1.15, -1.15], 0.8, 0.34)
	if taxi:
		_model("taxi_sign", body, color, Vector3(-0.15, 1.53, 0))
		for z in [-0.885, 0.885]:
			for i in 6:
				_part(body, MeshKit.rounded_box(0.2, 0.1, 0.02, 0.0, 1), Color("#2b2c30") if i % 2 == 0 else C.WHITE, Vector3(-0.55 + i * 0.2, 0.62, z))


## Camionnette : petit capot devant, grande caisse derrière.
func _build_van(color: Color) -> void:
	_rigged("car_camionnette", color)
	_wheels([1.25, -1.2], 0.88, 0.38)


## Cabriolet : long et bas, sièges à l'air libre.
func _build_cabriolet(color: Color) -> void:
	_rigged("car_cabriolet", color)
	_wheels([1.2, -1.15], 0.8, 0.34)


## Pick-up : cabine et benne ouverte.
func _build_pickup(color: Color) -> void:
	_rigged("car_pickup", color)
	_part(body, MeshKit.rounded_box(0.6, 0.35, 0.7, 0.1, 2), Color("#c79a6b"), Vector3(-1.1, 1.22, 0.3))
	_wheels([1.2, -1.2], 0.86, 0.4)


## Chariot élévateur : mât fixe, fourches qui montent (sync), petites roues.
func _build_forklift(color: Color) -> void:
	_model("forklift_body", body, color)
	_model("forklift_mast", body, color)
	_forks = Node3D.new()
	body.add_child(_forks)
	_model("forklift_forks", _forks, color)
	_wheels([0.62, -0.86], 0.45, 0.27)


## Tracteur : petites roues devant, grandes derrière ; fourche et charrue montrées pendant un travail (sync).
func _build_tractor(color: Color) -> void:
	_model("tractor_body", body, color)
	for spot: Array in [["tractor_wheel_small", 1.25, 0.46, 0.62], ["tractor_wheel_big", -0.85, 0.78, 0.7]]:
		for side in [-1.0, 1.0]:
			var holder := Node3D.new()
			holder.position = Vector3(spot[1], spot[2], side * float(spot[3]))
			holder.set_meta("base", holder.position)
			add_child(holder)
			var axle := Node3D.new()
			holder.add_child(axle)
			_model(spot[0], axle, color)
			_axles.append([axle, float(spot[2])])
			_wheel_holders.append(holder)
			if spot[1] > 0.0:
				front_wheels.append(holder)
	_forks = Node3D.new()
	_forks.visible = false
	body.add_child(_forks)
	_model("tractor_fork", _forks, color)
	_plough = Node3D.new()
	_plough.visible = false
	body.add_child(_plough)
	_model("tractor_plough", _plough, Color("#d8492e"))


## Vélo en libre-service, version jouet (modèle Blender « bike_0 ») : cadre à la couleur de la flotte.
func _build_bike(color: Color) -> void:
	_two_wheel(0.68, 0.4, 0.16)
	_model("bike_0", body, color)


## Trottinette électrique (modèle Blender « scooter_0 ») : plateau, colonne, guidon, petites roues.
func _build_scooter(color: Color) -> void:
	_two_wheel(0.48, 0.2, 0.14)
	_model("scooter_0", body, color)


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
	# Roue modelée (pneu bombé, jante, enjoliveur), axe le long de la voiture puis tournée.
	var parts := _model("wheel", holder, _color)
	var w: MeshInstance3D = parts[0]
	for k in range(1, parts.size()):
		parts[k].reparent(w, false)
	w.scale = Vector3(r, width, r)
	w.rotation.x = PI / 2
	wheels.append(w)
	holder.set_meta("base", at)
	_wheel_holders.append(holder)
	if front:
		front_wheels.append(holder)


func _two_wheel(x: float, r: float, width: float) -> void:
	_wheel(Vector3(x, r, 0), r, width, true)
	_wheel(Vector3(-x, r, 0), r, width, false)


## Phares et feux arrière de tous les véhicules : allumés la nuit (matériaux partagés).
static func set_night(on: bool) -> void:
	if on == _night_on:
		return
	_night_on = on
	for pair in [["#fffbe0", 2.2], ["#ff8a8a", 1.4]]:
		for police: bool in [false, true]:
			var m := _shared_mat(Color(pair[0]), police)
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
	if not _boat.is_empty():
		# À la barre : assis dans la vedette, debout dans une timonerie.
		_driver.position = _boat.seat
		_driver.sit = 1.0 if _style == "vedette" else 0.0
		body.add_child(_driver)
		return
	var seat: Array = SEATS.get(_style, SEATS.citadine)
	_driver.scale *= seat[1]
	# Le modèle est étiré : en voiture, le conducteur garde ses proportions d'origine avec l'habitacle ;
	# sur un deux-roues, il garde sa vraie taille.
	if _style in ["velo", "trottinette", "chariot", "tracteur"]:
		_driver.scale /= scale.x
	else:
		_driver.scale *= DRAWN_FIGURE / CharacterModel.SCALE
	_driver.scale.z *= scale.x / scale.z
	_driver.position = seat[0]
	if _style in ["chariot", "tracteur"]:
		# Assis au volant, à l'air libre : on le voit en entier.
		_driver.sit = 1.0
	body.add_child(_driver)


func _part(parent: Node3D, arrays: Array, color: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = MeshKit.mesh_from(arrays)
	m.material_override = _mat(color)
	m.position = pos
	parent.add_child(m)
	return m


## Silhouette visible à travers les murs : seulement les voitures de police (dans une ville dense,
## voir toutes les voitures derrière les immeubles brouillait l'image).
func _mat(color: Color) -> StandardMaterial3D:
	return _shared_mat(color, _style == "police")


static func _shared_mat(color: Color, seen := false) -> StandardMaterial3D:
	var key := color.to_html() + ("*" if seen else "")
	if not _mats.has(key):
		var m := MeshKit.mat(color).duplicate() as StandardMaterial3D
		if seen:
			m.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
			m.stencil_color = Color(0.48, 0.36, 1.0, 0.4)
		_mats[key] = m
	return _mats[key]


func sync(v: Vehicle, delta: float) -> void:
	if not _boat.is_empty():
		if _driver:
			_driver.animate(0.0, delta)
		_sync_boat(v, delta)
		return
	if _style == "pickup":
		sync_cargo(v.cargo)
	if _forks:
		_forks.position.y = v.forks * PortLife.FORK_UP
		if _plough:
			_forks.visible = v.tool == "fork"
			_plough.visible = v.tool == "plough"
			_plough.position.y = 0.3 * (1.0 - v.forks)
		if _driver:
			_driver.animate(0.0, delta)
	for fw in front_wheels:
		fw.rotation.y = -v.steer * 0.5
	_spin += v.speed * delta / 0.36
	for ax: Array in _axles:
		(ax[0] as Node3D).rotation.z -= v.speed * delta / float(ax[1])
	for w in wheels:
		w.rotation = Vector3(PI / 2, 0, 0)
		w.rotate_object_local(Vector3.UP, -_spin)
	# Roulis et tangage façon jouet ; un deux-roues penche dans les virages (sur sa béquille à l'arrêt).
	var roll := -v.steer * minf(1.0, absf(v.speed) / 10.0) * 0.12
	if v.two_wheels:
		roll = -v.steer * minf(1.0, absf(v.speed) / 4.0) * 0.35 if v.occupied or not v.driver.is_empty() else 0.12
		# Couché : bascule de plus en plus vite (comme un vrai poids qui tombe), petit rebond au sol.
		_fall = minf(1.0, _fall + delta * (1.6 + _fall * 5.0)) if v.fallen else maxf(0.0, _fall - delta * 3.0)
		if _fall > 0.0:
			var side := 1.0 if hash(v.id) % 2 == 0 else -1.0
			var bounce := sin(clampf((_fall - 0.85) / 0.15, 0.0, 1.0) * PI) * 0.06 if v.fallen else 0.0
			roll = lerpf(roll, side * (1.42 - bounce), _fall * _fall)
		if _driver:
			_driver.animate(absf(v.speed) * 0.6 if _style == "velo" else 0.0, delta)
	if v.two_wheels:
		body.rotation.x = roll if _fall > 0.0 else lerpf(body.rotation.x, roll, minf(1.0, delta * 8.0))
	else:
		_suspension(v, delta)
	body.rotation.y = v.slip
	body.position.y = sin(Time.get_ticks_msec() / 90.0) * 0.012 * minf(1.0, absf(v.speed)) + _fall * _fall * 0.16
	# Abîmée : elle fume ; en panne : fumée sombre, peinture ternie, carrosserie affaissée.
	_smoke.emitting = v.health < Vehicle.SMOKE_AT
	if v.wrecked and not _wreck_shown:
		_wreck_shown = true
		_smoke.amount = 24
		_smoke.color_ramp.set_color(0, Color(0.42, 0.4, 0.46, 0.85))
		_smoke.color_ramp.set_color(1, Color(0.6, 0.58, 0.62, 0.0))
		var dull := _mat(_color.darkened(0.45).lerp(Color("#77767a"), 0.35))
		for part in _paint:
			part.material_override = dull
	if v.wrecked:
		body.position.y = -0.08
	_sync_damage(v, delta)
	if not v.two_wheels:
		body.position.y += _heave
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


# ———————————————————————— Dégâts (étape 16) ————————————————————————

func _sync_damage(v: Vehicle, delta: float) -> void:
	for d: Dictionary in v.dents:
		_dent(d.at, d.dir, d.amount, d.radius)
	v.dents.clear()
	for part: String in v.detached:
		_detach(part, v)
	v.detached.clear()
	# Portières, capot, pare-chocs.
	for i in 2:
		var key := "door_%d" % i
		if _pivots.has(key):
			(_pivots[key] as Node3D).rotation.y = float(_rig.doors[i].side) * float(v.doors[i].angle)
	if _pivots.has("hood"):
		var lift := v.hood * 0.42
		if v.hood > 0.0 and absf(v.speed) > 3.0:
			lift += sin(Time.get_ticks_msec() / 55.0) * 0.05 * v.hood
		(_pivots.hood as Node3D).rotation.z = lerpf((_pivots.hood as Node3D).rotation.z, lift, minf(1.0, delta * 10.0))
	for k in 2:
		var key := "bumper_%d" % k
		if _pivots.has(key):
			var pv: Node3D = _pivots[key]
			var hang: float = v.bumpers[k]
			var sway := sin(Time.get_ticks_msec() / 120.0 + k) * 0.08 * hang * minf(1.0, absf(v.speed) / 6.0)
			pv.rotation = Vector3(hang * 0.32 + sway, 0.0, (-1.0 if k == 0 else 1.0) * hang * 0.18)
			pv.position = (pv.get_meta("base") as Vector3) + Vector3(0, -hang * 0.14, 0)
	# Phares et feux cassés : éteints, verre sombre.
	for side: String in ["front", "rear"]:
		if v.lights_broken[side] and not _broken_shown[side]:
			_broken_shown[side] = true
			for mi: MeshInstance3D in (_front_lamps if side == "front" else _rear_lamps):
				mi.material_override = _mat(Color("#3b3a3e"))
	# Vitres fêlées (blanchies), puis brisées (éclats).
	var level := 0 if v.glass < 0.35 else (1 if v.glass < 1.0 else 2)
	if level > _glass_level:
		_glass_level = level
		if level == 1:
			var m := _glass_mat().duplicate() as StandardMaterial3D
			m.albedo_color = Color(0.86, 0.9, 0.95, 0.78)
			m.roughness = 0.8
			for g in _glass_parts:
				g.material_override = m
		else:
			for g in _glass_parts:
				g.visible = false
			_shards(v)
	# Pneus crevés : la roue s'écrase, la caisse penche de ce côté.
	var tilt := Vector2.ZERO
	for i in mini(4, _wheel_holders.size()):
		if v.flat[i]:
			tilt += Vector2(1.0 if i < 2 else -1.0, -1.0 if i % 2 == 0 else 1.0)
			if not _flat_shown[i]:
				_flat_shown[i] = true
				var h := _wheel_holders[i]
				h.scale = Vector3(1.0, 0.72, 1.0)
				h.position = (h.get_meta("base") as Vector3) * Vector3(1, 0.72, 1)
	if not v.two_wheels:
		body.rotation.z = (0.06 if v.wrecked else 0.0) - tilt.x * 0.02 + _susp.x
		body.rotation.x = tilt.y * 0.025 + _susp.y
	# Feu sous le capot, puis carcasse calcinée.
	if v.burning and _fire == null:
		_fire = _make_fire()
		add_child(_fire)
		_smoke.amount = 30
		_smoke.color_ramp.set_color(0, Color(0.16, 0.15, 0.17, 0.9))
		_smoke.color_ramp.set_color(1, Color(0.35, 0.34, 0.36, 0.0))
		_smoke.emitting = true
	if _fire:
		_fire.emitting = v.burning or (v.burnt and v.fire < Vehicle.FIRE_TIME + 25.0)
		if v.burnt:
			v.fire += delta
			_fire.amount = 10
	if v.burnt and not _burnt_shown:
		_burnt_shown = true
		var char_mat := _mat(Color("#2a2826"))
		for part in _paint:
			part.material_override = char_mat
		for g in _glass_parts:
			g.visible = false
		for w in wheels:
			w.scale.x *= 0.82
			w.scale.z *= 0.82
		body.position.y = -0.16


## Suspension à ressort : la caisse plonge au freinage, se cabre à l'accélération, penche vers
## l'extérieur des virages, et rebondit après un choc ou une bordure.
func _suspension(v: Vehicle, delta: float) -> void:
	var dt := minf(delta, 0.05)
	var target := Vector2.ZERO
	if not v.overturned and not v.burnt:
		target = Vector2(clampf(v.accel * 0.0035, -0.08, 0.06), clampf(-v.lateral * 0.004, -0.09, 0.09))
	if v.impact > _last_impact + 0.2:
		# Choc : le nez pique, la caisse se tord un peu.
		_susp_v += Vector2(-v.impact * 1.6, randf_range(-1.0, 1.0) * v.impact)
		_heave_v -= v.impact * 0.6
	_last_impact = v.impact
	_susp_v += ((target - _susp) * 90.0 - _susp_v * 9.0) * dt
	_susp += _susp_v * dt
	_heave_v += (-_heave * 140.0 - _heave_v * 10.0) * dt
	_heave += _heave_v * dt


## La roue passe une marche (bordure de trottoir) de dy mètres : la caisse rebondit.
func kick(dy: float, speed: float) -> void:
	if absf(dy) < 0.03 or absf(speed) < 1.5:
		return
	_heave_v += dy * 7.0
	_susp_v.x += signf(speed) * dy * 6.0
	_susp_v.y += randf_range(-1.0, 1.0) * absf(dy) * 4.0


## Cabosse : les sommets proches du point (repère de la voiture, mètres) s'enfoncent vers dir, et
## s'assombrissent un peu (tôle froissée).
func _dent(at: Vector3, dir: Vector3, amount: float, radius: float) -> void:
	if amount <= 0.0:
		return
	var inv := transform.basis.inverse()
	var p_model := inv * at
	var d_model := (inv * dir).normalized()
	var s := absf(scale.x)
	for e: Dictionary in _deform:
		var mi: MeshInstance3D = e.mi
		if not is_instance_valid(mi):
			continue
		var xf := _xf_to_model(mi).affine_inverse()
		var p := xf * p_model
		var dirl := (xf.basis * d_model).normalized()
		var r := radius / s
		var push := amount / s
		var verts: PackedVector3Array = e.arrays[Mesh.ARRAY_VERTEX]
		var orig: PackedVector3Array = e.orig
		var cols = e.arrays[Mesh.ARRAY_COLOR]
		var changed := false
		for k in verts.size():
			var dist := verts[k].distance_to(p)
			if dist >= r:
				continue
			var w := 1.0 - dist / r
			w *= w
			var o := orig[k]
			var noise := 0.7 + 0.6 * fposmod(sin(o.x * 12.9898 + o.y * 78.233 + o.z * 37.719) * 43758.5453, 1.0)
			var nv := verts[k] + dirl * push * w * noise
			var off := nv - o
			if off.length() > 0.32 / s:
				nv = o + off.normalized() * (0.32 / s)
			verts[k] = nv
			if cols != null:
				var c: Color = cols[k]
				cols[k] = c.darkened(minf(0.4, w * amount * 1.6))
			changed = true
		if changed:
			e.arrays[Mesh.ARRAY_VERTEX] = verts
			if cols != null:
				e.arrays[Mesh.ARRAY_COLOR] = cols
			var mesh := mi.mesh as ArrayMesh
			mesh.clear_surfaces()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e.arrays)


func _xf_to_model(n: Node3D) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur != null and cur != self:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## Une pièce s'arrache : elle devient un débris physique (ou disparaît s'il n'y a pas de physique).
func _detach(part: String, v: Vehicle) -> void:
	if not _pivots.has(part):
		return
	var pv: Node3D = _pivots[part]
	_pivots.erase(part)
	_deform = _deform.filter(func(e): return e.owner != part)
	if not debris_sink.is_valid() or not pv.is_inside_tree():
		pv.queue_free()
		return
	var out := Vector3.ZERO
	match part:
		"door_0": out = -v.global_basis.z
		"door_1": out = v.global_basis.z
		"bumper_0": out = v.global_basis.x
		"bumper_1": out = -v.global_basis.x
		"hood": out = Vector3.UP
	var vel := Vector3(v.forward.x, 0, v.forward.y) * v.speed * 0.8 + out * randf_range(1.5, 3.5) + Vector3.UP * randf_range(1.0, 3.0)
	var size := Vector3(1.0, 0.6, 0.12)
	match part:
		"bumper_0", "bumper_1": size = Vector3(0.3, 0.25, float(_rig.bumpers[0].width))
		"hood": size = Vector3(0.9, 0.08, 1.4)
		_: size = Vector3(float(_rig.doors[0].length), 0.6, 0.08)
	size *= Vector3(absf(scale.x), absf(scale.y), absf(scale.z))
	debris_sink.call(pv, vel, size)


## Éclats de verre qui tombent quand les vitres se brisent.
func _shards(v: Vehicle) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 40
	p.lifetime = 0.9
	p.position = Vector3(0, 1.2, 0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, 0.01, 0.05)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.93, 1.0, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 1.0
	m.roughness = 0.1
	mesh.material = m
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.3, 0.7)
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	p.local_coords = false
	add_child(p)
	p.emitting = true
	if is_inside_tree():
		get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## Flammes sous le capot : boules orange et jaunes qui montent vite et rapetissent.
static func _make_fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 0.7
	p.position = Vector3(0.95, 0.95, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	mesh.radial_segments = 8
	mesh.rings = 4
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.1, 0.5)
	p.direction = Vector3(0, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0, 3.0, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.35, 0.95))
	ramp.set_color(1, Color(0.9, 0.25, 0.05, 0.0))
	ramp.add_point(0.4, Color(1.0, 0.5, 0.1, 0.8))
	p.color_ramp = ramp
	p.local_coords = false
	return p
