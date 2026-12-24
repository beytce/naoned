class_name TrainView
extends Node3D
## Le petit train à l'écran : la locomotive et ses voitures posées sur la voie, roues et bielles qui tournent, portillons,
## voie, barrières des passages à niveau. Affichage seulement : tout vient de Railway.

const RAIL := preload("res://data/rail.gd")

## Longueur d'une pièce de voie ; une centaine de mètres par paquet.
const PIECE := 1.4
const BUNDLE := 45

var line: RailLine
var side: Object
var solid: ShaderMaterial
var held: ShaderMaterial
var cars: Array[Node3D] = []
var roof: MeshInstance3D
var _axles: Array = []
var _rod: MeshInstance3D
var _wickets: Array[Node3D] = []
## 0 fermé, 1 ouvert (par voiture).
var wicket := [0.0, 0.0]
## Passages à niveau : [{arms: [{boom, blink: [a, b], way}]}]
var gates: Array = []
## Aiguilles de l'horloge de la gare : [des minutes, des heures].
var hands: Array[Node3D] = []
## Têtes des longues-vues.
var scopes: Array[Node3D] = []
## La nuit : le phare et les lanternes des voitures.
var lamps: Array[OmniLight3D] = []


func build(places: Object, rail_line: RailLine, decor: ShaderMaterial, held_mat: ShaderMaterial) -> void:
	side = places
	line = rail_line
	solid = decor
	held = held_mat
	_track()
	_train()
	for gate: Dictionary in line.gates:
		gates.append(_crossing(gate))
	_clock()
	for q: Array in RAIL.SCOPE.at:
		var head := _mesh("rw_viewer_1", self, {}, held)
		head.position = Vector3(q[0], side.g.world.ground_at(Vector2(q[0], q[1])) + 1.14, q[1])
		scopes.append(head)


## L'horloge de la gare donne l'heure du jeu.
func _clock() -> void:
	var at := Vector2(RAIL.CLOCK[0], RAIL.CLOCK[1])
	for model: String in ["rw_hand_0", "rw_hand_1"]:
		var hand := _mesh(model, self)
		hand.position = Vector3(at.x, side.g.world.ground_at(at) + RAIL.CLOCK[2], at.y + RAIL.CLOCK[3])
		hands.append(hand)


func tell(hour: float) -> void:
	hands[0].rotation.z = -fposmod(hour, 1.0) * TAU
	hands[1].rotation.z = -fposmod(hour, 12.0) / 12.0 * TAU


func shine(dark: float) -> void:
	for l in lamps:
		l.light_energy = dark * float(l.get_meta("power"))
		l.visible = dark > 0.02


func _mesh(model: String, parent: Node3D, paint := {}, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = side.mesh(model, paint)
	mi.material_override = mat if mat else solid
	parent.add_child(mi)
	return mi


# ————————————————————————— La voie —————————————————————————

func _track() -> void:
	var count := int(line.length / PIECE)
	var from := 0
	while from < count:
		var n := mini(BUNDLE, count - from)
		var mid := line.at((from + n / 2.0) * PIECE)
		var c := Vector3(mid.x, line.height((from + n / 2.0) * PIECE), mid.y)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = side.mesh("rw_track_0")
		mm.instance_count = n
		for k in n:
			var xf := line.stand((from + k + 0.5) * PIECE, PIECE / 2.0, RAIL.SINK)
			xf.origin -= c
			mm.set_instance_transform(k, xf)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = solid
		mi.position = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 170.0
		add_child(mi)
		from += n


# ————————————————————————— Le train —————————————————————————

func _train() -> void:
	for i in RAIL.CARS.size():
		var car := Node3D.new()
		add_child(car)
		cars.append(car)
		var paint: Dictionary = RAIL.PAINT_LOCO if i == 0 else RAIL.PAINT_CARS[i - 1]
		_mesh(String(RAIL.CARS[i].model), car, paint, held)
		var axles := []
		if i == 0:
			roof = _mesh("rw_locoroof_0", car, paint, held)
			for x: float in [-0.9, 0.9]:
				axles.append([_mesh("rw_axle_0", car, {}, held), Vector3(x, 0.585, 0.0), 0.415])
			_rod = _mesh("rw_rod_0", car, {}, held)
		else:
			for x: float in [-2.95, -2.05, 2.05, 2.95]:
				axles.append([_mesh("rw_axle_1", car, {}, held), Vector3(x, 0.46, 0.0), 0.29])
			var w := _mesh("rw_wicket_0", car, {}, held)
			w.position = Vector3(-0.62, 0.62, 1.08)
			_wickets.append(w)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffd9a0")
		lamp.omni_range = 13.0 if i == 0 else 7.5
		lamp.shadow_enabled = false
		lamp.position = Vector3(5.2, 1.5, 0.0) if i == 0 else Vector3(0.0, 3.0, 0.0)
		lamp.set_meta("power", 2.6 if i == 0 else 1.1)
		lamp.visible = false
		car.add_child(lamp)
		lamps.append(lamp)
		for a: Array in axles:
			(a[0] as Node3D).position = a[1]
		_axles.append(axles)


## s : place de la locomotive ; run : mètres parcourus depuis toujours (pour les roues) ; shake : au départ, en côte.
func pose(s: float, run: float, shake: float, time: float) -> void:
	for i in cars.size():
		var xf := line.stand(s + float(RAIL.CARS[i].at), float(RAIL.CARS[i].bogie), RAIL.SINK)
		if shake > 0.0:
			xf.basis = xf.basis * Basis(Vector3.RIGHT, sin(time * 11.0 + i * 1.9) * 0.012 * shake) * Basis(Vector3.BACK, sin(time * 8.3 + i) * 0.006 * shake)
			xf.origin.y += absf(sin(time * 9.0 + i * 2.1)) * 0.018 * shake
		cars[i].transform = xf
		for a: Array in _axles[i]:
			(a[0] as Node3D).rotation.z = -run / float(a[2])
	var turn := -run / 0.415
	_rod.position = Vector3(cos(turn) * 0.16, 0.585 + sin(turn) * 0.16, 0.0)
	for i in _wickets.size():
		_wickets[i].rotation.y = -1.75 * ease(float(wicket[i]), -1.8)


## La bouche de la cheminée.
func chimney() -> Vector3:
	return cars[0].transform * Vector3(1.92, 2.95, 0.0)


## Un point de la voiture i (le long, vers la droite, hauteur au-dessus du sol) → monde.
func at(i: int, local: Vector2, up: float) -> Vector3:
	return cars[i].transform * Vector3(local.x, up + RAIL.SINK, local.y)


# ————————————————————————— Les passages à niveau —————————————————————————

func _crossing(gate: Dictionary) -> Dictionary:
	# Le platelage : des planches entre et autour des rails, sur la largeur de la route.
	var wide := 0.0
	for arm: Dictionary in gate.arms:
		wide = maxf(wide, float(arm.reach))
	var n := int(ceilf(wide * 2.0 + 1.6))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = side.mesh("rw_planks_0")
	mm.instance_count = n
	for k in n:
		mm.set_instance_transform(k, line.stand(float(gate.s) + k + 0.5 - n / 2.0, 0.5, RAIL.SINK - 0.05))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = solid
	mi.visibility_range_end = 170.0
	add_child(mi)
	var arms := []
	for arm: Dictionary in gate.arms:
		var node := Node3D.new()
		var post: Vector2 = arm.post
		var come: Vector2 = arm.come
		var ground := line.height(float(gate.s))
		node.position = Vector3(post.x, ground - 0.05, post.y)
		# Le pied regarde les voitures qui arrivent.
		node.rotation.y = -((-come).angle() - PI / 2.0)
		add_child(node)
		_mesh("rw_barrier_0", node)
		var blink := []
		for x: float in [-0.25, 0.25]:
			var b := _mesh("rw_blink_0", node)
			b.position = Vector3(x, 2.02, -0.04)
			b.visible = false
			blink.append(b)
		var boom := _mesh("rw_boom_0", node, {}, held)
		boom.position = Vector3(0.0, 1.0, 0.3)
		boom.scale = Vector3(float(arm.reach) / 4.72, 1, 1)
		arms.append({"boom": boom, "blink": blink, "node": node})
	return {"arms": arms, "planks": mi}


## drop : 0 levée, 1 baissée ; ring : la cloche sonne ; bent : bras plié par une voiture (0 à 1, avec son sens).
func show_gate(i: int, drop: float, ring: bool, time: float, bent: Array) -> void:
	for k in gates[i].arms.size():
		var a: Dictionary = gates[i].arms[k]
		var boom: Node3D = a.boom
		# Le pied regarde les voitures : à l'écran, le bras part vers le milieu de la route.
		var bend: float = bent[k]
		boom.rotation = Vector3(0.0, PI + bend * 1.25, lerpf(1.42, 0.0, drop) if absf(bend) < 0.01 else lerpf(1.42, 0.05, drop))
		for b in 2:
			(a.blink[b] as Node3D).visible = ring and (fposmod(time * 1.6, 1.0) < 0.5) == (b == 0)
