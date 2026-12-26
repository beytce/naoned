class_name VehicleModel
extends Node3D
## Véhicule (citadine, berline, taxi, camionnette, pick-up, vélo, trottinette). Regarde vers +X. Montre le conducteur derrière les vitres,
## fume quand elle est abîmée et s'assombrit quand elle est en panne.

## Pièces mobiles (portières, capot, pare-chocs) : charnières écrites par tools/blender/vehicles.py.
const RIG_DATA := preload("res://assets/models/vehicles_rig.gd")
## Véhicules de service (étape 41) : pompiers, ambulance, dépanneuse, fourgon blindé.
const RIG_SERVICE := preload("res://assets/models/service_rig.gd")
## Deux-roues à moteur et jet-ski (tools/blender/riders.py).
const RIG_RIDERS := preload("res://assets/models/riders_rig.gd")
## Voitures d'aujourd'hui (étape 43, tools/blender/moderns.py).
const RIG_MODERNS := preload("res://assets/models/moderns_rig.gd")
const VEHICLES := preload("res://data/vehicles.gd")
const CAR_SHADER := preload("res://scripts/render/car.gdshader")
const GLASS_SHADER := preload("res://scripts/render/car_glass.gdshader")
const XRAY_SHADER := preload("res://scripts/render/xray.gdshader")
## Matières du shader (car.gdshader) et couleurs, selon le nom donné dans Blender.
const CABINS := preload("res://assets/models/cabins.gd").CABINS
## Rayon du crâne, visage compris (unités de figurine).
const SKULL := 0.35
const KIND := {"paint": 1, "paint2": 1, "ribbed": 9, "trim": 2, "line": 2, "chrome": 3, "rubber": 4, "interior": 5, "seat": 5, "canvas": 5, "wood": 5,
	"light_front": 6, "light_rear": 7, "light_turn": 12, "plate": 8, "checker": 10, "rim": 11, "alloy": 3, "livery_a": 1, "livery_b": 1, "tyre": 4, "hub": 11, "metal": 3, "plain": 2, "straw": 13, "gloss": 1, "paint3": 1, "sun": 3,
	"clad": 2, "gunmetal": 3, "silver": 11, "honeycomb": 14, "mesh": 14, "slats": 14, "bars": 14, "studs": 14, "tail_dark": 7}
## Motif des calandres (kind 14) : alvéoles, maille fine, lames, barreaux, pointes.
const GRILLE := {"honeycomb": 0, "mesh": 1, "slats": 2, "bars": 3, "studs": 4}
const PART_COLORS := {"trim": "#2a2b30", "line": "#17171a", "chrome": "#e4e4e0", "rubber": "#232429", "interior": "#3c3734", "seat": "#a9845c", "canvas": "#3b3532",
	"wood": "#a5753f", "light_front": "#f6f1da", "light_rear": "#c22a26", "light_turn": "#e88a2a", "plate": "#f4f1e8", "checker": "#f4f1e8", "rim": "#e9e4d8",
	"alloy": "#b9bcc0", "livery_a": "#2b4f9e", "livery_b": "#c23a34", "siren_red": "#e0424f", "siren_blue": "#3f6fe0", "siren_left": "#3f6fe0", "siren_amber": "#f0932b", "sign": "#fffaf0", "tyre": "#26272b", "hub": "#f1efe9", "metal": "#9aa0a4", "plain": "#2f3136", "straw": "#c99a5b", "gloss": "#1b1c21", "paint3": "#f0ebdf", "sun": "#e2b23a",
	"clad": "#43464c", "silver": "#a9adb1", "gunmetal": "#575b61", "honeycomb": "#141518", "mesh": "#141518", "slats": "#1a1b1f", "bars": "#17181b", "studs": "#141518", "tail_dark": "#5e1518"}

## Ce qui se dessine à part : la tôle, les vitres, les lampes des gyrophares, l'enseigne du taxi.
const GROUPS := ["solid", "glass", "siren_red", "siren_left", "siren_blue", "siren_amber", "sign"]
## Rampe lumineuse posée sur le toit.
const BARS := {"police": "police_bar", "taxi": "taxi_sign", "pompiers": "rescue_bar", "ambulance": "rescue_bar", "depanneuse": "amber_bar"}

## Où envoyer une pièce arrachée (portière, pare-chocs…) : f(node, vitesse, taille), réglé par le jeu
## (elle devient un objet physique). Sans lui, la pièce disparaît.
static var debris_sink: Callable

var body := Node3D.new()
var front_wheels: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var _spin := 0.0
var _wheel_r := 0.36
var _turns := [0.0, 0.0, 0.0, 0.0]
## Caractère de la caisse (data/handling.gd) : roulis, tangage, dureté des ressorts.
var _feel := {}
var _lands := 0
var _fall := 0.0
## Suspension : tangage (x) et roulis (y) de la caisse et leurs vitesses ; débattement vertical.
var _susp := Vector2.ZERO
var _susp_v := Vector2.ZERO
const GESTURES := preload("res://data/gestures.gd")
var _heave := 0.0
var _heave_v := 0.0
var _last_impact := 0.0
var _color: Color
var _driver_look := {}
var _driver: CharacterModel
var _smoke: CPUParticles3D
var _wreck_shown := false
## Maillages du véhicule : {mi, arrays, orig, owner (pièce mobile, "" caisse, "-" ne se cabosse pas), own}.
## Tant que la voiture est intacte, ils sont partagés avec les autres voitures de la même couleur.
var _pieces: Array = []
## Pivots des pièces mobiles : "door_0", "door_1", "hood", "bumper_0", "bumper_1".
var _pivots := {}
var _rig: Dictionary = {}
var _glass_parts: Array[MeshInstance3D] = []
var _glass_level := 0
var _fire: CPUParticles3D
var _burnt_shown := false
var _wheel_holders: Array[Node3D] = []
var _flat_shown := [false, false, false, false]
var _broken_shown := {"front": false, "rear": false}
static var _merged := {}
static var _car_mat: ShaderMaterial
static var _car_mat_ghost: ShaderMaterial
var _ghost := false
static var _glass: ShaderMaterial
static var _glass_cracked: ShaderMaterial
static var _sky := Color(0.72, 0.84, 0.95)


var _lights: Array[MeshInstance3D] = []
var _taxi_sign: MeshInstance3D
var _crank: Node3D
var _pedal := 0.0
var _style := "citadine"
static var _night_on := false
## Couleur d'un second ton (toit, bas de caisse) pour les modèles bicolores : clair, sauf sur une voiture claire.
const CREAM := "#efe6d2"


## Engins du port et de la ferme : modèles à part (port.py, rural.py), sans mesures dans vehicles_rig.gd.
## roof 0 : à ciel ouvert, le conducteur se voit en entier.
const ENGINES := {
	"chariot": {"length": 2.6, "width": 1.1, "seat": [-0.1, 1.02, 0.0], "engine": [-0.9, 1.2, 0.0]},
	"tracteur": {"length": 3.6, "width": 1.9, "seat": [-0.62, 1.12, 0.0], "engine": [1.1, 1.35, 0.0]},
}
var _forks: Node3D
var _plough: Node3D
## Roues modelées à part : [nœud qui tourne, rayon].
var _axles: Array = []


## Petits bateaux (étape 22) : modèle, place du pilote, caisses à bord. « helm » : on barre debout sur le pont arrière
## (étape 40), jamais dans la cabine — sa tête en crevait le toit, et l'on ne voyait pas qui pilote.
const BOATS := {
	"vedette": {"model": "speedboat_0", "seat": Vector3(-0.6, 0.34, 0.45), "hold": [Vector3(-1.9, 0.36, -0.55), Vector3(-1.9, 0.36, 0.0), Vector3(-1.9, 0.36, 0.55), Vector3(-1.9, 0.78, -0.3), Vector3(-1.9, 0.78, 0.3), Vector3(-1.3, 0.36, 0.0)]},
	"douane": {"model": "customs_boat_0", "seat": Vector3(-2.46, 1.0, 0.0), "helm": true, "hold": [Vector3(-3.42, 1.5, -0.4), Vector3(-3.42, 1.5, 0.4), Vector3(-4.05, 1.5, -0.4), Vector3(-4.05, 1.5, 0.4), Vector3(-3.42, 1.94, 0.0), Vector3(-4.05, 1.94, 0.0)]},
	"chalutier": {"model": "trawler_0", "seat": Vector3(-0.46, 0.96, -0.45), "helm": true, "hold": []},
	"remorqueur": {"model": "tug_0", "seat": Vector3(-3.06, 1.26, 0), "helm": true, "hold": []},
	# Jet-ski (étape 41) : une carrosserie de riders.py ; on l'enfourche.
	"dorade": {"rig": "car_dorade", "seat": Vector3.ZERO, "hold": []},
}
## Les mains sur la roue : devant lui et au-dessus de ses pieds (m).
const HELM := Vector2(0.46, 1.16)
## Matière du décor, donnée par le jeu avant de créer les bateaux.
static var boat_material: Material
var _boat := {}
## Pose du bateau sur l'eau, lissée : hauteur, tangage, roulis.
var _afloat := Vector3.ZERO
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
	if _boat.has("rig"):
		return
	_hull.mesh = _kit_mesh(_boat.model, {"paint": Color(def.color), "paint2": Color(def.get("color2", "#e6e0d0"))})


func _build_boat(style: String) -> void:
	_boat = BOATS[style]
	var spec := preload("res://data/vehicles.gd").spec(style)
	if _boat.has("rig"):
		_rig = rig_of(_boat.rig)
		var s: float = float(spec.length) / float(_rig.length)
		scale = Vector3(s, s, float(spec.width) / float(_rig.width))
		_model(_boat.rig, body, _color)
	else:
		_hull = MeshInstance3D.new()
		_hull.lod_bias = 0.6
		_hull.material_override = boat_material
		body.add_child(_hull)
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
	# Quelqu'un monte ou saute : la coque s'enfonce de ce côté, puis se balance deux ou trois fois.
	var dt := minf(delta, 0.05)
	var heavy := clampf(float(v.spec.length) / 6.0, 1.0, 5.0)
	_susp_v += (-_susp * 24.0 - _susp_v * 2.6) * dt
	_susp += _susp_v * dt
	_heave_v += (-_heave * 34.0 - _heave_v * 4.0) * dt
	_heave += _heave_v * dt
	_afloat = Vector3(lerpf(_afloat.x, y, minf(1.0, delta * 6.0)), lerpf(_afloat.y, pitch, minf(1.0, delta * 4.0)), lerpf(_afloat.z, roll, minf(1.0, delta * 4.0)))
	body.position.y = _afloat.x + _heave / heavy
	body.rotation.z = _afloat.y + _susp.x / heavy
	body.rotation.x = _afloat.z + _susp.y / heavy
	_wake.emitting = absf(v.speed) > 1.0 and b.sinking < 1.0
	_spray.emitting = v.speed > (5.0 if small else 4.0) and b.sinking < 0.0
	_smoke.emitting = v.health < Vehicle.SMOKE_AT and b.sinking < 0.0
	sync_cargo(v.cargo)


## Le jet-ski : le nez se lève quand il accélère, il se couche dans les virages, tape sur les vagues, décolle et retombe
## dans une gerbe ; le pilote se penche avec lui, debout sur ses jambes dès que ça secoue.
func _sync_jet(b: Boat, delta: float) -> void:
	var dt := minf(delta, 0.05)
	var t := Time.get_ticks_msec() / 1000.0 + float(b.get_instance_id() % 97)
	var fast := clampf(absf(b.speed) / float(b.spec.max_speed), 0.0, 1.0)
	var flying := b.hop > 0.05
	var pitch: float = 0.13 * smoothstep(0.05, 0.35, fast) - 0.06 * smoothstep(0.5, 1.0, fast) + clampf(b.accel * 0.014, -0.1, 0.12) + sin(t * 2.3) * 0.015
	if flying:
		pitch = clampf(b.hop_v * 0.075, -0.35, 0.45)
	else:
		# Les vaguelettes : il tape, de plus en plus vite.
		pitch += sin(t * (5.0 + 9.0 * fast)) * 0.045 * smoothstep(0.2, 0.7, fast)
	var roll: float = 0.62 * tanh(b.lateral / 16.0) + sin(t * 1.1) * 0.03 * (1.0 - fast)
	var y := sin(t * 1.3) * 0.05 + 0.13 * fast + b.hop
	if b.sinking >= 0.0:
		var k := clampf(b.sinking / Boat.SINK_TIME, 0.0, 1.0)
		y -= k * k * 3.2
		pitch += k * 0.7
		roll += k * 0.4
	visible = not b.sunk
	if b.land_count != _lands:
		_lands = b.land_count
		_heave_v -= minf(b.land_force, 8.0) * 0.4
		_nod_v -= 0.9
	_susp_v += (-_susp * 24.0 - _susp_v * 3.0) * dt
	_susp += _susp_v * dt
	_heave_v += (-_heave * 60.0 - _heave_v * 6.0) * dt
	_heave = clampf(_heave + _heave_v * dt, -0.45, 0.3)
	_nod_v += ((pitch - _nod) * 55.0 - _nod_v * 9.0) * dt
	_nod += _nod_v * dt
	_bank_v += ((roll - _bank) * 70.0 - _bank_v * 12.0) * dt
	_bank += _bank_v * dt
	body.position.y = (y if flying else lerpf(body.position.y - _heave, y, minf(1.0, delta * 9.0))) + _heave
	body.rotation = Vector3(_bank + _susp.y * 0.5, 0.0, _nod + _susp.x * 0.5)
	_wake.emitting = absf(b.speed) > 1.5 and b.sinking < 1.0 and not flying
	_spray.emitting = absf(b.speed) > 5.0 and b.sinking < 0.0 and not flying
	_smoke.emitting = b.health < Vehicle.SMOKE_AT and b.sinking < 0.0
	if _driver:
		_bar = lerpf(_bar, -b.steer * 0.42, 1.0 - exp(-12.0 * delta))
		_driver.bar = _bar
		_driver.side_lean = clampf(_bank * 0.4, -0.26, 0.26)
		_driver.tucked_low = 0.25 * fast
		_tall = lerpf(_tall, 1.0 if flying or fast > 0.75 else 0.0, 1.0 - exp(-8.0 * delta))
		_driver.stand_tall = _tall
		_driver.animate(0.0, delta)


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
		mi.lod_bias = 0.6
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
	var spec := VEHICLES.spec(style)
	if ENGINES.has(style):
		_rig = ENGINES[style]
		if style == "chariot":
			_build_forklift(color)
		else:
			_build_tractor(color)
		_smoke = _make_smoke()
		_smoke.position = _engine() + Vector3(0, 0.1, 0)
		add_child(_smoke)
		return
	var model := model_of(style)
	_rig = rig_of(model)
	# Le modèle est aux mesures de la vraie voiture : agrandi à la taille du jeu (data/vehicles.gd).
	var s: float = spec.length / float(_rig.length)
	scale = Vector3(s, s, spec.width / float(_rig.width))
	_rigged(model, color)
	if RIG_RIDERS.RIG.has(model):
		_fork = Node3D.new()
		_fork.position = Vector3(_rig.fork[0], _rig.fork[1], 0)
		body.add_child(_fork)
		_model("fork_" + style, _fork, color)
		_prop = Node3D.new()
		_prop.position = _vec(_rig.prop)
		body.add_child(_prop)
		_model("prop_" + style, _prop, color)
		_rack = Node3D.new()
		body.add_child(_rack)
	_make_wheels(color)
	if _rig.has("crank"):
		_crank = Node3D.new()
		_crank.position = Vector3(_rig.crank[0], _rig.crank[1], 0)
		body.add_child(_crank)
		_model("crank_" + style, _crank, color)
	if BARS.has(style):
		_model(BARS[style], body, color, _vec(_rig.bar))
	elif style == "bus":
		_bus_signs()
	# Ombre de contact douce sous la caisse (rectangle arrondi), à la taille du modèle dessiné.
	var two_wheels: bool = spec.get("two_wheels", false)
	add_child(BlobShadow.make(Vector2(float(_rig.length) * 1.06, float(_rig.width) * (0.8 if two_wheels else 1.08)), 0.5, 1.0 if two_wheels else 0.45))
	_smoke = _make_smoke()
	_smoke.position = _engine() + Vector3(0, 0.1, 0)
	if spec.get("two_wheels", false):
		_smoke.amount = 1
	add_child(_smoke)


## Chariot élévateur : mât fixe, fourches qui montent (sync), petites roues.
func _build_forklift(color: Color) -> void:
	_model("forklift_body", body, color)
	_model("forklift_mast", body, color)
	_forks = Node3D.new()
	body.add_child(_forks)
	_model("forklift_forks", _forks, color)
	for x: float in [0.62, -0.86]:
		for side: float in [-1.0, 1.0]:
			var axle := _axle(Vector3(x, 0.27, side * 0.45), 0.27, x > 0.0)
			axle.rotation.y = PI if side > 0 else 0.0
			var k := 0.27 / float(RIG_DATA.RIG.car_citadine.wheels[3])
			axle.scale = Vector3(k, k, k)
			axle.set_meta("way", 1.0 if side > 0 else -1.0)
			_model("wheel_" + String(RIG_DATA.RIG.car_citadine.wheel), axle, color)


## Une roue : porteur (braquage, pneu à plat) et moyeu qui tourne.
func _axle(at: Vector3, r: float, front: bool) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	holder.set_meta("base", at)
	add_child(holder)
	_wheel_holders.append(holder)
	if front:
		front_wheels.append(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	_axles.append([turn, r])
	return turn


## Tracteur : petites roues devant, grandes derrière ; fourche et charrue montrées pendant un travail (sync).
func _build_tractor(color: Color) -> void:
	_model("tractor_body", body, color)
	for spot: Array in [["tractor_wheel_small", 1.25, 0.46, 0.62], ["tractor_wheel_big", -0.85, 0.78, 0.7]]:
		for side: float in [-1.0, 1.0]:
			_model(spot[0], _axle(Vector3(spot[1], spot[2], side * float(spot[3])), spot[2], spot[1] > 0.0), color)
	_forks = Node3D.new()
	_forks.visible = false
	body.add_child(_forks)
	_model("tractor_fork", _forks, color)
	_plough = Node3D.new()
	_plough.visible = false
	body.add_child(_plough)
	_model("tractor_plough", _plough, Color("#d8492e"))


## Girouettes du bus : ligne et destination, devant, sur le flanc et derrière.
func _bus_signs() -> void:
	var l: float = float(_rig.length) / 2.0
	for t: Array in [["7  CARILLON", Vector3(l - 0.02, 2.6, 0), 90.0, 0.0042], ["7", Vector3(-l - 0.01, 2.62, 0), -90.0, 0.0045], ["7  CARILLON", Vector3(2.2, 2.62, 1.13), 0.0, 0.0026]]:
		var sign_ := Label3D.new()
		sign_.text = t[0]
		sign_.font_size = 48
		sign_.outline_size = 0
		sign_.pixel_size = t[3]
		sign_.modulate = Color("#ffb53a") if t[2] != 0.0 else Color("#1f5f5d")
		sign_.position = t[1]
		sign_.rotation.y = deg_to_rad(t[2])
		sign_.visibility_range_end = 70.0
		body.add_child(sign_)


## Le style a-t-il une carrosserie sculptée (vehicles.py) ? Sinon : bateau, chariot ou tracteur.
static func is_car(style: String) -> bool:
	return not BOATS.has(style) and not ENGINES.has(style)


## Nom du modèle Blender d'un style (data/vehicles.gd).
static func rig_of(model: String) -> Dictionary:
	return RIG_DATA.RIG.get(model, RIG_SERVICE.RIG.get(model, RIG_RIDERS.RIG.get(model, RIG_MODERNS.RIG.get(model, {}))))


static func model_of(style: String) -> String:
	return "car_" + (style if VEHICLES.STYLES.has(style) else "citadine")


static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Où fume (et brûle) le moteur : sous le capot.
func _engine() -> Vector3:
	if _rig.has("engine"):
		return _vec(_rig.engine)
	if _rig.get("hood") != null:
		return Vector3(minf(float(_rig.hood.hinge[0]) + 0.4, float(_rig.length) / 2 - 0.3), float(_rig.hood.hinge[1]) - 0.05, 0)
	return Vector3(float(_rig.length) * 0.35, 0.8, 0)


## Pose un modèle Blender : un seul maillage pour la tôle et les détails, un pour les vitres, et les
## lampes de police ou l'enseigne à part (elles clignotent).
func _model(name: String, parent: Node3D, color: Color, pos := Vector3.ZERO, owner := "-") -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for group: String in GROUPS:
		var mesh := _merge(name, group, color)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.lod_bias = 0.6
		mi.mesh = mesh
		mi.position = pos
		match group:
			"solid":
				mi.material_override = _car_material()
				_pieces.append({"mi": mi, "owner": owner, "own": false})
			"glass":
				mi.material_override = _glass_mat()
				_glass_parts.append(mi)
			_:
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(PART_COLORS[group])
				m.roughness = 0.25
				m.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
				m.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				m.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				m.stencil_reference = 1
				mi.material_override = m
				if group == "sign":
					_taxi_sign = mi
				else:
					_lights.append(mi)
		parent.add_child(mi)
		out.append(mi)
	return out


static func _group_of(mat: String) -> String:
	return mat if mat != "solid" and mat in GROUPS else "solid"


static var ENGINE_PART := RegEx.create_from_string("^(forklift|tractor)_")


## Ce qui ne dépend pas de la couleur (sommets, triangles, versions allégées) : calculé une fois par modèle.
static var _built := {}


## Assemble les morceaux d'un modèle ; partagé entre les véhicules de la même couleur.
static func _merge(name: String, group: String, color: Color) -> ArrayMesh:
	var key := "%s|%s|%s" % [name, group, color.to_html(false) if group == "solid" else ""]
	if _merged.has(key):
		return _merged[key]
	var shape := "%s|%s" % [name, group]
	if not _built.has(shape):
		_built[shape] = _assemble(name, group)
	var built: Dictionary = _built[shape]
	var mesh: ArrayMesh = null
	if not built.is_empty():
		var cols := PackedColorArray()
		for run: Array in built.runs:
			var mname: String = run[0]
			var tint := color
			if mname == "paint2":
				tint = Color(CREAM) if color.get_luminance() < 0.75 else color.darkened(0.55)
			elif not mname in ["paint", "ribbed"]:
				tint = Color(PART_COLORS.get(mname, "#888888"))
			var c := PackedColorArray()
			c.resize(run[1])
			c.fill(tint)
			cols.append_array(c)
		var arrays: Array = built.arrays.duplicate()
		arrays[Mesh.ARRAY_COLOR] = cols
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], built.lods)
	_merged[key] = mesh
	return mesh


## {arrays (sans les couleurs), lods, runs: [[matériau, nombre de sommets], …]}, vide si rien dans ce groupe.
static func _assemble(name: String, group: String) -> Dictionary:
	var runs := []
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	var parts := []
	for part: Dictionary in PlantKit.parts(name):
		var mname: String = part.material
		if _group_of(mname) != group:
			continue
		var a: Array = part.arrays
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := verts.size()
		parts.append([name + "|" + mname, base, a])
		verts.append_array(v)
		norms.append_array(a[Mesh.ARRAY_NORMAL])
		var uv: Variant = a[Mesh.ARRAY_TEX_UV]
		if uv == null or ENGINE_PART.search(name) != null:
			# Engins du port et de la ferme : pas d'ombre de creux sculptée.
			uv = PackedVector2Array()
			uv.resize(v.size())
			uv.fill(Vector2(0, 1))
		uvs.append_array(uv)
		runs.append([mname, v.size()])
		var k := PackedVector2Array()
		k.resize(v.size())
		k.fill(Vector2(KIND.get(mname, 2), GRILLE.get(mname, 0)))
		uv2s.append_array(k)
		for i: int in a[Mesh.ARRAY_INDEX]:
			idx.append(base + i)
	if verts.is_empty():
		return {}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = idx
	return {"arrays": arrays, "lods": MeshLod.lighter(parts), "runs": runs}


## La voiture s'abîme : elle prend sa propre copie du maillage.
func _own(e: Dictionary) -> void:
	if e.own:
		return
	e.own = true
	e.arrays = (e.mi.mesh as ArrayMesh).surface_get_arrays(0)
	e.orig = (e.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	e.mi.mesh = ArrayMesh.new()
	_refresh(e)


func _refresh(e: Dictionary) -> void:
	var mesh := e.mi.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e.arrays)


## Repeint ce qui est d'une des matières kinds (épave ternie, carcasse brûlée, phares cassés).
func _repaint(kinds: Array, tint: Color, mix := 1.0, as_kind := -1) -> void:
	for e: Dictionary in _pieces:
		if not is_instance_valid(e.mi):
			continue
		_own(e)
		var cols: PackedColorArray = e.arrays[Mesh.ARRAY_COLOR]
		var k: PackedVector2Array = e.arrays[Mesh.ARRAY_TEX_UV2]
		for i in cols.size():
			if int(k[i].x) in kinds:
				cols[i] = cols[i].lerp(tint, mix)
				if as_kind >= 0:
					k[i].x = as_kind
		e.arrays[Mesh.ARRAY_COLOR] = cols
		e.arrays[Mesh.ARRAY_TEX_UV2] = k
		_refresh(e)


## Carrosserie (qui se cabosse) et ses pièces mobiles posées sur leurs charnières.
func _rigged(name: String, color: Color) -> void:
	_model(name, body, color, Vector3.ZERO, "" if not _rig.get("doors", []).is_empty() else "-")
	for i in _rig.get("doors", []).size():
		_pivot("door_%d" % i, _rig.doors[i].hinge, name, color)
	if _rig.has("seats"):
		for i in 2:
			_pivot("leaf_%d" % i, [0.0, 0.0, 0.0], name, color)
	if _rig.get("hood") != null:
		_pivot("hood", _rig.hood.hinge, name, color)
	if _rig.get("boot") != null:
		_pivot("boot", _rig.boot.hinge, name, color)
	for k in _rig.get("bumpers", []).size():
		_pivot("bumper_%d" % k, _rig.bumpers[k].at, name, color)


## Coffre (étape 40) : ouvert le temps d'y poser ou d'en sortir une caisse. Celles qui y sont se voient alors.
var _boot_t := 9.0
var _boot_boxes: Array[MeshInstance3D] = []
## Caisses encore dans les mains de celui qui charge (SmugglingView) : pas encore dans le coffre à l'écran.
var boot_coming := 0
const BOOT_ANGLE := {true: 1.12, false: 1.42}


func has_boot() -> bool:
	return _pivots.has("boot") and not (_pivots.boot as Node3D).get_meta("torn", false)


func pop_boot() -> void:
	if not has_boot():
		return
	var a: Array = GESTURES.BOOT
	# Déjà ouvert : il le reste un peu plus.
	_boot_t = float(a[0]) + float(a[1]) if _boot_t > float(a[0]) + float(a[1]) and _boot_t < float(a[0]) + float(a[1]) + GESTURES.BOOT_OPEN + 0.1 else 0.0


## Où l'on pose la caisse : au fond du coffre, sur la benne, ou derrière la voiture (monde).
func boot_point() -> Vector3:
	if _rig.get("boot") != null:
		return body.global_transform * Vector3(float(_rig.boot.x), float(_rig.boot.floor), 0)
	if _style == "pickup":
		return body.global_transform * PICKUP_BED[mini(_cargo_shown, PICKUP_BED.size() - 1)]
	return body.global_transform * Vector3(float(_rig.wheels[1]) if _rig.has("wheels") else -1.2, 0.7, 0)


func _sync_boot(v: Vehicle, delta: float) -> void:
	if _boot_t > 4.0:
		return
	_boot_t += delta
	var a: Array = GESTURES.BOOT
	var up := clampf((_boot_t - float(a[0])) / float(a[1]), 0.0, 1.0)
	var down := clampf((_boot_t - float(a[0]) - float(a[1]) - GESTURES.BOOT_OPEN) / float(a[2]), 0.0, 1.0)
	var k := (1.0 - pow(1.0 - up, 3.0) + sin(up * PI) * 0.06) * (1.0 - down * down)
	(_pivots.boot as Node3D).rotation.z = -float(BOOT_ANGLE[bool(_rig.boot.top)]) * k
	var shown := clampi(v.cargo.size() - boot_coming, 0, 2) if k > 0.02 and not v.cargo.is_empty() else 0
	while _boot_boxes.size() > shown:
		_boot_boxes.pop_back().queue_free()
	while _boot_boxes.size() < shown:
		var mi := MeshInstance3D.new()
		mi.mesh = _kit_mesh("crate_" + String(v.cargo[_boot_boxes.size()].good), {})
		mi.material_override = boat_material
		mi.scale = Vector3.ONE / scale
		mi.position = Vector3(float(_rig.boot.x), float(_rig.boot.floor), -0.33 + 0.66 * _boot_boxes.size() if v.cargo.size() > 1 else 0.0)
		mi.rotation.y = PI / 2.0
		body.add_child(mi)
		_boot_boxes.append(mi)
	if down >= 1.0:
		_boot_t = 9.0
		_heave_v -= 0.12
		boot_shut = true


## Le coffre vient de claquer (le jeu y met le bruit).
var boot_shut := false


## Quelqu'un monte, descend ou charge : la caisse s'enfonce de ce côté sur ses ressorts. side : -1 gauche … 1 droite.
func settle(side: float, weight := 0.3) -> void:
	_heave_v -= weight
	_susp_v.y += side * weight * 1.3


func _pivot(part: String, at: Array, name: String, color: Color) -> void:
	var pv := Node3D.new()
	pv.position = _vec(at)
	pv.set_meta("base", pv.position)
	body.add_child(pv)
	_model("%s_%s" % [name, part], pv, color, Vector3.ZERO, part)
	_pivots[part] = pv


## Roues : modèle propre à chaque véhicule, face extérieure tournée vers le dehors.
func _make_wheels(color: Color) -> void:
	var w: Array = _rig.wheels
	var two: bool = VEHICLES.spec(_style).get("two_wheels", false)
	_wheel_r = float(w[3]) * scale.x
	for front in [true, false]:
		for side in ([0.0] if two else [-1.0, 1.0]):
			var holder := Node3D.new()
			holder.position = Vector3(w[0] if front else w[1], w[3], side * float(w[2] if front or w.size() < 5 else w[4]))
			var on: Node3D = body if two else self as Node3D
			if front and _fork:
				# La roue avant tourne avec la fourche.
				on = _fork
				holder.position -= _fork.position
			on.add_child(holder)
			var turn := Node3D.new()
			turn.rotation.y = PI if side > 0 else 0.0
			holder.add_child(turn)
			var mi: MeshInstance3D = _model("wheel_" + String(_rig.wheel if front else _rig.get("wheel2", _rig.wheel)), turn, color)[0]
			mi.set_meta("way", 1.0 if side > 0 else -1.0)
			wheels.append(mi)
			holder.set_meta("base", holder.position)
			_wheel_holders.append(holder)
			if front and _fork == null:
				front_wheels.append(holder)


## Phares et feux de tous les véhicules : allumés la nuit (matière partagée).
static func set_night(on: bool) -> void:
	if on == _night_on:
		return
	_night_on = on
	_shared("night", 1.0 if on else 0.0)


## Couleur du ciel dans les reflets (jour, soir, nuit).
static func set_sky(c: Color) -> void:
	_sky = c
	_shared("sky", c)
	_glass_mat().set_shader_parameter("sky", c)
	if _glass_cracked:
		_glass_cracked.set_shader_parameter("sky", c)


## ghost : la voiture du joueur, dont la silhouette se voit à travers les murs.
static func _car_material(ghost := false) -> ShaderMaterial:
	if _car_mat == null:
		_car_mat = ShaderMaterial.new()
		_car_mat.shader = CAR_SHADER
		_car_mat_ghost = ShaderMaterial.new()
		var marked := Shader.new()
		marked.code = CAR_SHADER.code.replace("cull_back;", "cull_back;\nstencil_mode write, compare_always, 1;")
		_car_mat_ghost.shader = marked
		var pass_ := ShaderMaterial.new()
		pass_.shader = XRAY_SHADER
		_car_mat_ghost.next_pass = pass_
		_shared("sky", _sky)
	return _car_mat_ghost if ghost else _car_mat


static func _shared(param: String, value: Variant) -> void:
	for m in [_car_material(), _car_mat_ghost]:
		(m as ShaderMaterial).set_shader_parameter(param, value)


## Le joueur monte (ou descend) : silhouette à travers les murs, conducteur compris.
func set_ghost(on: bool) -> void:
	if on == _ghost:
		return
	_ghost = on
	for e: Dictionary in _pieces:
		if is_instance_valid(e.mi):
			e.mi.material_override = _car_material(on)
	if _driver:
		_driver.set_xray(on)


static func _glass_mat() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = GLASS_SHADER
		_glass.set_shader_parameter("sky", _sky)
	return _glass


static func _cracked_mat() -> ShaderMaterial:
	if _glass_cracked == null:
		_glass_cracked = _glass_mat().duplicate() as ShaderMaterial
		_glass_cracked.set_shader_parameter("cracked", 1.0)
	return _glass_cracked


## Fumée sous le capot : quelques boules grises qui montent et s'effacent.
## Hauteur du toit (m), pour ce qui se pose dessus (mousse du lavage).
func roof_height() -> float:
	return maxf(1.0, float(_rig.get("roof", 1.3))) * scale.y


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
	_driver = CharacterModel.new(look, _ghost)
	_driver.shadow.visible = false
	place_in_seat(_driver, look)
	body.add_child(_driver)
	if _boat.is_empty():
		_driver.animate(0.0, 0.0)
		_tuck(_driver)


var _passenger: CharacterModel
var _passenger_look := {}


## Qui est assis à côté du conducteur ({} : personne) : la même place, de l'autre côté de la voiture.
func set_passenger(look: Dictionary) -> void:
	if look == _passenger_look:
		return
	_passenger_look = look
	if _passenger:
		_passenger.queue_free()
		_passenger = null
	if look.is_empty() or not has_passenger_seat():
		return
	_passenger = CharacterModel.new(look)
	_passenger.shadow.visible = false
	place_in_seat(_passenger, look)
	_passenger.position.z = -_passenger.position.z
	_passenger.driving = false
	_passenger.sit = 1.0
	body.add_child(_passenger)
	_passenger.animate(0.0, 0.0)
	_tuck(_passenger)


func has_passenger_seat() -> bool:
	return _boat.is_empty() and sits() and not ENGINES.has(_style) and _style != "bus"


func passenger_figure() -> CharacterModel:
	return _passenger


## L'habitacle autour d'une tête (assets/models/cabins.gd, écrit par tools/make_cabins.gd) : ce qui dépasserait du
## toit ou des vitres se tasse dessous.
func _tuck(figure: CharacterModel) -> void:
	var out := PackedVector4Array()
	# La tête tourne dans les virages : les parois proches comptent aussi vues de ces deux positions.
	for look: float in [0.0, 1.0, -1.0]:
		var turned := figure.head.transform.rotated_local(Vector3.UP, look * deg_to_rad(CharacterModel.GESTURES.HEAD_TURN))
		var t := figure.transform * figure.body.transform * turned
		for w: Array in CABINS.get(_style, []):
			var n := Vector3(w[0], w[1], w[2])
			var local := t.basis.transposed() * n
			var far := (float(w[3]) - 0.06 - n.dot(t.origin)) / local.length()
			local = local.normalized()
			if far > (1.0 if look == 0.0 else 0.5) or (look != 0.0 and n.y > 0.95) or out.size() >= 40:
				continue
			# Arrondi : les conducteurs de même taille partagent leur matière.
			out.append(Vector4(snappedf(local.x, 0.01), snappedf(local.y, 0.01), snappedf(local.z, 0.01), snappedf(far - 0.005, 0.01)))
	if not out.is_empty():
		figure.tuck(out)


## Met une figurine à la place du conducteur (repère de la caisse) : taille, place, mains et pieds.
func place_in_seat(_driver: CharacterModel, look: Dictionary) -> void:
	if _boat.has("rig"):
		var fit := CharacterModel.SCALE * float(look.get("scale", 1.0)) / scale.x
		_driver.scale = Vector3(fit, fit, fit * scale.x / scale.z)
		_driver.position = _vec(_rig.seat) - Vector3(0, CharacterModel.HIP.y * fit, 0)
		_driver.astride = _straddling(_driver.position, fit)
		return
	if not _boat.is_empty():
		_driver.position = _boat.seat
		_driver.driving = _style == "vedette"
		_driver.scooting = _boat.has("helm")
		_driver.grip = HELM / _driver.scale.x
		return
	var two: bool = VEHICLES.spec(_style).get("two_wheels", false)
	var seat := _vec(_rig.seat)
	var size := CharacterModel.SCALE * float(look.get("scale", 1.0)) / scale.x
	if not two and float(_rig.get("roof", 0.0)) > 0.0:
		# La tête reste sous le toit.
		size = minf(size, (float(_rig.roof) - 0.08 - seat.y) / (CharacterModel.HEAD_TOP + (0.16 if look.get("hair_style", "") == "bun" or _rig.has("seats") else 0.0) - CharacterModel.HIP.y))
	elif not two and not ENGINES.has(_style):
		# Décapotable : un peu plus petit, à la mesure du pare-brise.
		size *= 0.78
	_driver.scale = Vector3(size, size, size * scale.x / scale.z)
	_driver.driving = not two
	_driver.riding = _style == "velo"
	_driver.scooting = _style == "trottinette"
	_driver.position = seat - Vector3(0, CharacterModel.HIP.y * size, 0) if _style != "trottinette" else seat
	if _rig.has("pegs"):
		_driver.astride = _straddling(_driver.position, size)
		return
	if not two:
		_driver.position += _clear(_driver.transform * Vector3(0, CharacterModel.HEAD_Y + 0.02, 0), SKULL * size)
	if two:
		var feet := Vector2(_driver.position.x, _driver.position.y)
		_driver.grip = (Vector2(_rig.grip[0], _rig.grip[1]) - feet) / size
		if _rig.has("crank"):
			_driver.pedals = (Vector2(_rig.crank[0], _rig.crank[1]) - feet) / size
			_driver.crank_r = float(_rig.crank[2]) / size


## Où vont les mains et les pieds sur un deux-roues à moteur ou un jet-ski, depuis les pieds de la figurine, à son échelle.
func _straddling(feet: Vector3, size: float) -> Dictionary:
	var f: Array = _rig.get("fork", [_rig.grip[0], _rig.grip[1], 0.0])
	return {"grip": (Vector3(_rig.grip[0], _rig.grip[1], _rig.grip[2]) - Vector3(feet.x, feet.y, 0)) / size,
		"peg": (Vector3(_rig.pegs[0], _rig.pegs[1], _rig.pegs[2]) - Vector3(feet.x, feet.y, 0)) / size,
		"pivot": (Vector3(f[0], f[1], 0) - Vector3(feet.x, feet.y, 0)) / size, "axis": Vector3(-sin(float(f[2])), cos(float(f[2])), 0),
		"lean": float(_rig.get("lean", 0.2)), "knees": 0.12 if _style == "libellule" else 0.6}


## Le crâne ne touche ni le pare-brise ni la vitre : de combien reculer ou se pousser.
func _clear(at: Vector3, r: float) -> Vector3:
	var out := Vector3.ZERO
	for w: Array in CABINS.get(_style, []):
		var over := Vector3(w[0], w[1], w[2]).dot(at + out) + r - float(w[3]) + 0.02
		if over > 0.0:
			var flat := Vector3(w[0], 0, w[2])
			if flat.length() > 0.5:
				out -= flat / flat.length_squared() * over
	return out.limit_length(0.3)


## Où s'assoit un conducteur, dans le monde (échelle comprise) : le geste de monter y mène (Gestures).
## Où se pose le casque (monde), à l'échelle d'une tête.
func rack_transform() -> Transform3D:
	return _rack.global_transform


func seat_transform(look: Dictionary) -> Transform3D:
	var probe := CharacterModel.new(look)
	place_in_seat(probe, look)
	var t := probe.transform
	probe.free()
	return body.global_transform * t


## A-t-il une vraie portière de ce côté (0 : conducteur, 1 : passager) ?
func has_door(i: int) -> bool:
	return _pivots.has("door_%d" % i) and _rig.has("doors") and not (_style == "bus" and i == 1)


## La vitre de cette portière est-elle entière ?
func has_window(i: int) -> bool:
	return has_door(i) and _glass_level < 2 and _window_of(i) != null


func _window_of(i: int) -> MeshInstance3D:
	for mi in _glass_parts:
		if is_instance_valid(mi) and mi.visible and mi.get_parent() == _pivots["door_%d" % i]:
			return mi
	return null


## Coup de coude : la vitre de la portière disparaît (affichage seulement : la voiture ne perd pas de valeur).
func smash_window(i: int) -> void:
	var w := _window_of(i)
	if w:
		w.visible = false


func driver_figure() -> CharacterModel:
	return _driver


## Conducteur assis (voiture, tracteur…) ou debout et en selle (vélo, trottinette).
func sits() -> bool:
	return not VEHICLES.spec(_style).get("two_wheels", false)


## Décapotable ou engin sans toit : rien à éviter de la tête.
func is_open() -> bool:
	return float(_rig.get("roof", 0.0)) <= 0.0


## Le siège, le long de la voiture (m).
func seat_x() -> float:
	return float(_rig.seat[0]) * scale.x if _rig.has("seat") else 0.0


## Un point de la portière i dans le monde : along de 0 (charnière) à 1 (bord), up de 0 (bas) à 1 (haut).
func door_point(i: int, along: float, up: float, out := 0.0) -> Vector3:
	var d: Dictionary = _rig.doors[i]
	var p: Node3D = _pivots["door_%d" % i]
	return p.global_transform * Vector3(-float(d.length) * along, lerpf(float(d.z0), float(d.z1), up) - (p.get_meta("base") as Vector3).y, float(d.side) * out)


## Le bord de l'ouverture (repère de la voiture, en mètres) : x de la charnière, x du bord, écart au milieu.
func door_span(i: int) -> Vector3:
	var d: Dictionary = _rig.doors[i]
	return Vector3(float(d.hinge[0]) * scale.x, (float(d.hinge[0]) - float(d.length)) * scale.x, absf(float(d.hinge[2])) * scale.z)


## Passagers du bus : place → {look, model}.
var _riders := {}


## Fait asseoir ou se lever les passagers (vus de près seulement : on ne les voit pas de loin).
func _sync_riders(v: Vehicle, delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var close := cam == null or cam.global_position.distance_to(global_position) < 75.0
	var wanted := {}
	if close:
		for r: Dictionary in v.riders:
			wanted[int(r.seat)] = r.look
	for seat: int in _riders.keys():
		if not wanted.has(seat) or not is_same(_riders[seat].look, wanted[seat]):
			_riders[seat].model.queue_free()
			_riders.erase(seat)
	for seat: int in wanted:
		if not _riders.has(seat):
			var mine: bool = v.riders.any(func(r): return int(r.seat) == seat and r.get("player", false))
			var c := CharacterModel.new(wanted[seat], mine)
			var size := CharacterModel.SCALE * float(wanted[seat].get("scale", 1.0)) / scale.x
			var at := _vec(_rig.seats[seat])
			# Têtes et chapeaux restent sous le toit, loin des vitres et de la lunette arrière.
			size = minf(size, (float(_rig.roof) - 0.08 - at.y) / (CharacterModel.HEAD_TOP + 0.12 - CharacterModel.HIP.y))
			at.x = maxf(at.x, 0.55 - float(_rig.length) / 2.0)
			at.z *= 0.86
			c.scale = Vector3(size, size, size * scale.x / scale.z)
			c.position = at - Vector3(0, CharacterModel.HIP.y * size, 0)
			c.sit = 1.0
			body.add_child(c)
			c.animate(0.0, 0.0)
			_tuck(c)
			_riders[seat] = {"look": wanted[seat], "model": c}
		elif Engine.get_process_frames() % 3 == seat % 3:
			(_riders[seat].model as CharacterModel).animate(0.0, delta * 3.0)


## Portes coulissantes du bus : elles s'écartent un peu, puis glissent le long de la caisse.
func _sync_service(v: Vehicle) -> void:
	var out := smoothstep(0.0, 0.25, v.service_door) * 0.09
	var along := smoothstep(0.2, 1.0, v.service_door)
	for t: Array in [["door_1", -0.92], ["leaf_0", 0.62], ["leaf_1", -0.62]]:
		if _pivots.has(t[0]):
			var pv: Node3D = _pivots[t[0]]
			pv.position = (pv.get_meta("base") as Vector3) + Vector3(float(t[1]) * along, 0, out)


func sync(v: Vehicle, delta: float) -> void:
	if not _boat.is_empty():
		if _boat.has("rig"):
			_sync_jet(v as Boat, delta)
			set_ghost(v.occupied)
			return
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
	for ax: Array in _axles:
		(ax[0] as Node3D).rotation.z += v.speed * delta / float(ax[1]) * float((ax[0] as Node3D).get_meta("way", -1.0))
	if _rig.has("seats"):
		_sync_riders(v, delta)
		_sync_service(v)
	set_ghost(v.occupied)
	for fw in front_wheels:
		fw.rotation.y = -v.steer * 0.5
	_spin = fmod(_spin + v.speed * delta / _wheel_r, TAU)
	if v.sim and wheels.size() == 4:
		# Conduite du joueur : roues arrière bloquées au frein à main, roues motrices qui patinent.
		var extra := v.sim.wheelspin * 22.0 * delta / _wheel_r
		for i in 4:
			var driven: bool = v.sim.h.drive == "awd" or (v.sim.h.drive == "fwd") == (i < 2)
			var turn := 0.0 if v.sim.locked and i > 1 else v.speed * delta / _wheel_r + (extra if driven else 0.0)
			_turns[i] = fmod(_turns[i] + turn, TAU)
			wheels[i].rotation.z = _turns[i] * float(wheels[i].get_meta("way"))
	else:
		for i in wheels.size():
			wheels[i].rotation.z = _spin * float(wheels[i].get_meta("way"))
			_turns[i % 4] = _spin
	# Roulis et tangage façon jouet ; un deux-roues penche dans les virages (sur sa béquille à l'arrêt).
	var roll := -v.steer * minf(1.0, absf(v.speed) / 10.0) * 0.12
	if _prop:
		_sync_bike(v, delta)
	elif v.two_wheels:
		var ridden := v.occupied or not v.driver.is_empty()
		# (Vers l'intérieur du virage.)
		roll = v.steer * minf(1.0, absf(v.speed) / 4.0) * 0.35 if ridden else 0.12
		# À l'arrêt, il penche de son côté et pose un pied (étape 40).
		if _driver:
			_foot = move_toward(_foot, 1.0 if absf(v.speed) < GESTURES.FOOT_DOWN and not v.fallen else 0.0, delta / GESTURES.FOOT_TIME)
			_driver.foot_down = _foot
			_driver.foot_floor = -_driver.position.y / _driver.scale.y
			roll -= (0.17 if _style == "velo" else 0.1) * smoothstep(0.0, 1.0, _foot)
		# Couché : bascule de plus en plus vite (comme un vrai poids qui tombe), petit rebond au sol.
		_fall = minf(1.0, _fall + delta * (1.6 + _fall * 5.0)) if v.fallen and not lifted else maxf(0.0, _fall - delta * 3.0)
		if _fall > 0.0:
			var side := 1.0 if hash(v.id) % 2 == 0 else -1.0
			var bounce := sin(clampf((_fall - 0.85) / 0.15, 0.0, 1.0) * PI) * 0.06 if v.fallen and not lifted else 0.0
			roll = lerpf(roll, side * (1.42 - bounce), _fall * _fall)
		if _crank and v.speed > 0.2:
			# Le pédalier tourne moins vite que la roue (petit braquet), roue libre en reculant.
			_pedal = fmod(_pedal + v.speed * delta / _wheel_r * 0.42, TAU)
			_crank.rotation.z = -_pedal
		if _driver:
			_driver.crank = -_pedal
			_driver.animate(0.0, delta)
	elif _driver and _driver.driving and v.sim:
		_driver.steer = lerpf(_driver.steer, v.steer, 1.0 - exp(-14.0 * delta))
		_driver.animate(0.0, delta)
	if _prop:
		pass
	elif v.two_wheels:
		body.rotation.x = roll if _fall > 0.0 else lerpf(body.rotation.x, roll, minf(1.0, delta * 8.0))
	else:
		_suspension(v, delta)
	if _prop == null:
		# La circulation triche (la caisse tourne sur ses roues) ; la voiture du joueur glisse pour de bon.
		body.rotation.y = 0.0 if v.sim else v.slip
		body.position.y = sin(Time.get_ticks_msec() / 90.0) * 0.012 * minf(1.0, absf(v.speed)) + _fall * _fall * 0.16
	# Abîmée : elle fume ; en panne : fumée sombre, peinture ternie, carrosserie affaissée.
	_smoke.emitting = v.health < Vehicle.SMOKE_AT
	if v.wrecked and not _wreck_shown:
		_wreck_shown = true
		_smoke.amount = 24
		_smoke.color_ramp.set_color(0, Color(0.42, 0.4, 0.46, 0.85))
		_smoke.color_ramp.set_color(1, Color(0.6, 0.58, 0.62, 0.0))
		_repaint([1, 9], _color.darkened(0.45).lerp(Color("#77767a"), 0.35), 0.75)
	if v.wrecked:
		body.position.y = -0.08
	_idle(v, delta)
	_sync_damage(v, delta)
	if _boot_t < 4.0 and _rig.get("boot") != null:
		_sync_boot(v, delta)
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
			_repaint([6] if side == "front" else [7], Color("#3b3a3e"), 1.0, 2)
	# Vitres fêlées (blanchies), puis brisées (éclats).
	var level := 0 if v.glass < 0.35 else (1 if v.glass < 1.0 else 2)
	if level > _glass_level:
		_glass_level = level
		if level == 1:
			for g in _glass_parts:
				if is_instance_valid(g):
					g.material_override = _cracked_mat()
		else:
			_hide_glass()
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
	if (v.burning or v.blaze > 0.03) and _fire == null:
		_fire = _make_fire()
		_fire.position = _engine()
		add_child(_fire)
		_smoke.amount = 30
		_smoke.color_ramp.set_color(0, Color(0.16, 0.15, 0.17, 0.9))
		_smoke.color_ramp.set_color(1, Color(0.35, 0.34, 0.36, 0.0))
		_smoke.emitting = true
	if _fire:
		_fire.emitting = v.burning or v.blaze > 0.03
		if v.burnt:
			# La carcasse entière flambe, puis les flammes baissent (seules, ou sous la lance).
			if not _fire.has_meta("wreck"):
				_fire.set_meta("wreck", true)
				_fire.amount = 34
				_fire.position = Vector3(0.1, 0.62, 0)
				_fire.emission_box_extents = Vector3(float(v.spec.length) * 0.32, 0.12, float(v.spec.width) * 0.3)
			_fire.scale_amount_min = lerpf(0.35, 1.0, v.blaze)
			_fire.scale_amount_max = lerpf(0.6, 2.3, v.blaze)
			_smoke.emitting = v.blaze > 0.03
	if v.burnt and not _burnt_shown:
		_burnt_shown = true
		_repaint([1, 9, 10, 11, 3, 6, 7, 8, 12, 5], Color("#2a2826"), 0.9, 4)
		_hide_glass()
		for w in wheels:
			w.scale *= Vector3(0.82, 0.82, 1.0)
		body.position.y = -0.16


## Le haut de la potence d'une dépanneuse (monde).
func tow_point() -> Vector3:
	if not _rig.has("boom"):
		return global_position + Vector3.UP
	return body.global_transform * _point(_rig.boom)


## Un point du modèle (mètres du modèle → caisse étirée à sa taille).
func _point(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])


func _hide_glass() -> void:
	for g in _glass_parts:
		if is_instance_valid(g):
			g.visible = false


## Suspension à ressort : la caisse plonge au freinage, se cabre à l'accélération, penche vers
## l'extérieur des virages, et rebondit après un choc ou une bordure.
## Quelqu'un redresse ce deux-roues couché (Gestures) ; pied à terre du cycliste ; bouffées d'échappement à montrer
## (1 : au ralenti, 2 : au démarrage).
var lifted := false
var _foot := 0.0
var puffs := 0
var _puff_t := 0.0
var _starts := 0.0


# ———————————————————————— Scooters et motos (étape 41) ————————————————————————

var _fork: Node3D
## Béquille : 0 dépliée … 1 repliée le long du cadre.
var _prop: Node3D
var _kicked := 0.0
## Le casque posé sur le porte-bagages : sa couleur, et s'il y est (RideSide l'enlève et l'y remet).
const LID_COLORS := ["#c94f3a", "#2f6f86", "#e6dcc4", "#33363d", "#d9a13b", "#5d8a5a", "#8d3f55"]
var _rack: Node3D
var lid_color := Color("#c94f3a")
var has_rack_lid := true
## Penché (rad, + à droite) et sa vitesse ; tangage (rad, + nez en l'air) et sa vitesse ; guidon ; crispation du pilote.
var _bank := 0.0
var _bank_v := 0.0
var _nod := 0.0
var _nod_v := 0.0
var _bar := 0.0
var _tall := 0.0
## Inclinaison la plus forte (rad), et angle où elle repose une fois couchée.
const BANK_MAX := 0.7
const LAID := 1.2


## Un deux-roues à moteur : il penche selon la force du virage (plus il va vite, plus il se couche), plonge au freinage,
## se cabre, garde le nez sur sa trajectoire en l'air ; le guidon et la roue tournent ensemble, le pilote suit.
func _sync_bike(v: Vehicle, delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _rack.get_child_count() == 0:
		lid_color = Color(LID_COLORS[absi(hash(v.id)) % LID_COLORS.size()])
		_rack.add_child(CharacterModel.loose_lid(lid_color))
		_rack.scale = Vector3(1.0 / scale.x, 1.0 / scale.y, 1.0 / scale.z) * CharacterModel.SCALE
		_rack.position = Vector3(_rig.lid[0], float(_rig.lid[1]) + 0.13 * CharacterModel.SCALE / scale.y, 0)
	_rack.visible = has_rack_lid
	var ridden := v.occupied or not v.driver.is_empty()
	var bike := v.sim as BikePhysics
	var fast := absf(v.speed)
	var side := 1.0 if hash(v.id) % 2 == 0 else -1.0
	# À l'arrêt et sur sa béquille, il penche à gauche ; un pied au sol quand on attend.
	_foot = move_toward(_foot, 1.0 if _driver and fast < GESTURES.FOOT_DOWN and not v.fallen and not (bike and (bike.air > 0.05 or bike.rear_up > 0.08)) else 0.0, delta / GESTURES.FOOT_TIME)
	var foot := smoothstep(0.0, 1.0, _foot)
	var want := -float(_rig.get("stand", 0.15))
	if ridden:
		want = BANK_MAX * tanh(v.lateral / 15.0) * smoothstep(0.5, 4.0, fast) - 0.09 * foot
		if bike and bike.air > 0.05:
			want = _bank * 0.9
	# Ressort vif : elle bascule d'un appui à l'autre, avec un rien d'élan.
	_bank_v += ((want - _bank) * 130.0 - _bank_v * 17.0) * dt
	_bank += _bank_v * dt
	var pitch := clampf(v.accel * 0.0052, -0.11, 0.07) if ridden else 0.0
	if bike:
		pitch += bike.nose - bike.stoppie
		if bike.land_count != _lands:
			_lands = bike.land_count
			_heave_v -= minf(bike.land_force, 8.0) * 0.36
			_nod_v += randf_range(-0.4, 0.4)
		if DriveFx.DIRT.has(bike.surface) and bike.air < 0.05:
			var rough := minf(1.0, fast / 12.0)
			_nod_v += randf_range(-1.0, 1.0) * rough * 0.16
			_heave_v += randf_range(-1.0, 1.0) * rough * 0.14
	if v.impact > _last_impact + 0.2:
		_nod_v -= v.impact * 2.2
	_last_impact = v.impact
	_nod_v += ((pitch - _nod) * 150.0 - _nod_v * 15.0) * dt
	_nod += _nod_v * dt
	_heave_v += (-_heave * 150.0 - _heave_v * 11.0) * dt
	_heave = clampf(_heave + _heave_v * dt, -0.12, 0.16)
	_fall = minf(1.0, _fall + delta * (1.6 + _fall * 5.0)) if v.fallen and not lifted else maxf(0.0, _fall - delta * 3.0)
	var roll := _bank
	if _fall > 0.0:
		var bounce := sin(clampf((_fall - 0.85) / 0.15, 0.0, 1.0) * PI) * 0.06 if v.fallen and not lifted else 0.0
		roll = lerpf(roll, side * (LAID - bounce), _fall * _fall)
	var up := _nod + (bike.rear_up if bike else 0.0)
	# Cabré, tout tourne autour du point où la roue arrière touche le sol ; sur la roue avant, autour de l'autre.
	var px := float(_rig.wheels[1] if up >= 0.0 else _rig.wheels[0])
	body.rotation = Vector3(roll, 0.0, up)
	body.position = Vector3(px * (1.0 - cos(up)), -px * sin(up) * cos(roll) + _heave + _fall * _fall * 0.1 + 0.05 * absf(sin(roll)) * (1.0 - _fall), -px * sin(up) * sin(roll))
	if v.wrecked:
		body.position.y -= 0.03
	# Au pas, le guidon tourne beaucoup ; lancé, à peine : c'est le corps qui fait tourner.
	var steer_to := -v.steer * lerpf(0.62, 0.1, smoothstep(2.0, 12.0, fast)) if ridden else (0.38 if not v.fallen else 0.5 * side)
	_bar = lerpf(_bar, steer_to, 1.0 - exp(-12.0 * delta))
	var axis := Vector3(-sin(float(_rig.fork[2])), cos(float(_rig.fork[2])), 0)
	_fork.basis = Basis(axis, _bar)
	_kicked = move_toward(_kicked, 1.0 if ridden or v.fallen else 0.0, delta * 4.0)
	_prop.rotation.z = -1.25 * smoothstep(0.0, 1.0, _kicked)
	if _driver == null:
		return
	_driver.foot_down = _foot
	# Le sol, vu de ses pieds (la machine penche de son côté : il touche plus tôt).
	_driver.foot_floor = (-_driver.position.y + 0.02) / _driver.scale.y
	_driver.bar = _bar
	_driver.side_lean = clampf(_bank * 0.28, -0.24, 0.24) * (1.0 - foot)
	_driver.tucked_low = smoothstep(14.0, 27.0, fast) * (0.35 if _style == "libellule" else 1.0) * (1.0 - smoothstep(0.1, 0.4, bike.rear_up if bike else 0.0))
	var shaky := bike != null and (bike.air > 0.12 or DriveFx.DIRT.has(bike.surface) and fast > 4.0)
	_tall = lerpf(_tall, 1.0 if shaky and _style != "libellule" else 0.0, 1.0 - exp(-9.0 * delta))
	_driver.stand_tall = _tall
	_driver.animate(0.0, delta)


## Où le pot souffle, et de quel côté le flanc frotte par terre (monde).
func exhaust_point() -> Vector3:
	return body.global_transform * _vec(_rig.exhaust) if _rig.has("exhaust") else tail()[0]


## Moteur au ralenti (étape 40) : la caisse tremble un peu, le pot fume doucement ; il tousse plus fort au démarrage.
## Les électriques ne tremblent pas.
func _idle(v: Vehicle, delta: float) -> void:
	if not (v.occupied or not v.driver.is_empty()) or (v.two_wheels and not v.motorbike) or v.wrecked or v.spec.get("electric", false):
		_starts = 0.0
		return
	var slow := 1.0 - smoothstep(0.3, 3.0, absf(v.speed))
	if slow > 0.0:
		body.position.y += sin(Time.get_ticks_msec() * 0.052) * GESTURES.IDLE_SHAKE * slow
		_starts = 0.9
	else:
		_starts = maxf(0.0, _starts - delta)
	_puff_t -= delta
	if _puff_t <= 0.0:
		if slow > 0.0:
			_puff_t = randf_range(0.45, 0.7)
			puffs = 1
		elif _starts > 0.0:
			_puff_t = 0.13
			puffs = 2


## [bout du pot d'échappement, vers l'arrière], dans le monde.
func tail() -> Array:
	var back := -body.global_basis.x.normalized()
	if _rig.has("exhaust"):
		return [exhaust_point(), back]
	return [body.global_transform * Vector3(-float(_rig.length) * 0.5, 0.26, float(_rig.width) * 0.27), back]


func _suspension(v: Vehicle, delta: float) -> void:
	var dt := minf(delta, 0.05)
	var target := Vector2.ZERO
	if _feel.is_empty():
		_feel = Vehicle.HANDLING.of(v.style)
	var stiff: float = _feel.stiff
	if not v.overturned and not v.burnt:
		# Chaque modèle penche et plonge à sa façon : la Cigale se couche, la Flèche ne bouge pas.
		var kp: float = _feel.pitch
		var kr: float = _feel.roll
		target = Vector2(clampf(v.accel * 0.0036 * kp, -0.09 * kp, 0.065 * kp), clampf(-v.lateral * 0.0042 * kr, -0.085 * kr, 0.085 * kr))
	if v.impact > _last_impact + 0.2:
		# Choc : le nez pique, la caisse se tord un peu.
		_susp_v += Vector2(-v.impact * 1.6, randf_range(-1.0, 1.0) * v.impact)
		_heave_v -= v.impact * 0.6
	_last_impact = v.impact
	if v.sim:
		if v.sim.land_count != _lands:
			_lands = v.sim.land_count
			# Retombée d'un saut : la caisse s'écrase sur ses ressorts.
			_heave_v -= minf(v.sim.land_force, 7.0) * 0.32
			_susp_v.x += randf_range(-0.5, 0.5)
		# Sol inégal : elle tressaute.
		if DriveFx.DIRT.has(v.sim.surface) and v.sim.air < 0.05:
			var rough := minf(1.0, absf(v.speed) / 12.0) * (1.0 if v.sim.surface == "field" else 0.55)
			_susp_v += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * rough * 0.12
			_heave_v += randf_range(-1.0, 1.0) * rough * 0.12
	_susp_v += ((target - _susp) * 90.0 * stiff - _susp_v * 9.0 * sqrt(stiff)) * dt
	_susp += _susp_v * dt
	_heave_v += (-_heave * 140.0 * stiff - _heave_v * 10.0 * sqrt(stiff)) * dt
	_heave = clampf(_heave + _heave_v * dt, -0.16, 0.22)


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
	for e: Dictionary in _pieces:
		var mi: MeshInstance3D = e.mi
		if e.owner == "-" or not is_instance_valid(mi):
			continue
		var xf := _xf_to_model(mi).affine_inverse()
		var p := xf * p_model
		var r := radius / s
		if not mi.get_aabb().grow(r).has_point(p):
			continue
		_own(e)
		var dirl := (xf.basis * d_model).normalized()
		var push := amount / s
		var verts: PackedVector3Array = e.arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = e.arrays[Mesh.ARRAY_NORMAL]
		var orig: PackedVector3Array = e.orig
		var cols: PackedColorArray = e.arrays[Mesh.ARRAY_COLOR]
		var changed := false
		for k in verts.size():
			var gap := p - verts[k]
			var dist := gap.length()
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
			# La tôle enfoncée accroche la lumière autrement : la pente tourne vers le creux.
			norms[k] = (norms[k] + gap / maxf(dist, 0.01) * push / r * 3.0 * (1.0 - dist / r) * noise).normalized()
			cols[k] = cols[k].darkened(minf(0.4, w * amount * 1.6))
			changed = true
		if changed:
			e.arrays[Mesh.ARRAY_VERTEX] = verts
			e.arrays[Mesh.ARRAY_NORMAL] = norms
			e.arrays[Mesh.ARRAY_COLOR] = cols
			_refresh(e)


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
	_pieces = _pieces.filter(func(e): return e.owner != part)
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
