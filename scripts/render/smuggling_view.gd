class_name SmugglingView
extends Node3D
## Affichage de la contrebande (étape 22) : caisses par terre, dans les bras et à bord, croix à la craie devant
## les conteneurs marqués, portes ouvertes, lampes des douaniers. Rien ne se téléporte (étape 40) : une caisse va du sol
## aux bras, des bras au coffre ; celles d'un conteneur glissent dehors quand ses battants se sont ouverts.

const CURB := ZoneWorld.CURB
const SHOW := 150.0

var smuggling: Smuggling
var world: ZoneWorld
var material: Material
## Celle des caisses : la silhouette du joueur ne se voit pas au travers.
var held: Material
var _crates := {}
var _marks: Array[Node3D] = []
## {node, leaves: [Node3D], rods: [Node3D], k (0 fermé … 1 ouvert), t}
var _doors: Array[Dictionary] = []
const GESTURES := preload("res://data/gestures.gd")
## La caisse dans les bras (posée sur le corps) et son trajet : d'où elle vient, depuis quand, de quel geste.
var _held: MeshInstance3D
var _held_good := ""
var _from := Transform3D()
var _move_t := 9.0
var _times: Array = [0.0, 0.1, 0.0]
## Caisses en route ailleurs que dans les bras : {node, from, to (Transform3D ou Callable), t, times, show (id), end}.
var _trips: Array[Dictionary] = []
var vehicles: Array[Vehicle] = []
var _was_open := {}
var _meshes := {}


func _init(s: Smuggling, w: ZoneWorld, mat: Material) -> void:
	smuggling = s
	world = w
	material = mat
	name = "Contrebande"
	for b in s.boxes:
		_marks.append(_mark(b))
		_doors.append(_open_doors(b))


func mesh(model: String, paint := {}) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _piece(parent: Node3D, model: String, paint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(model, paint)
	mi.material_override = held if held and model.begins_with("crate_") else material
	parent.add_child(mi)
	return mi


## Une croix à la craie au sol, devant les portes : lisible d'en haut.
func _mark(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.97, 0.95, 0.86)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.86, 0.7)
	m.emission_energy_multiplier = 0.45
	for a: float in [PI / 4.0, -PI / 4.0]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 0.012, 0.13)
		mi.mesh = box
		mi.material_override = m
		mi.rotation.y = a
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.position = Vector3(b.pos.x, CURB + 0.02, b.pos.y)
	add_child(root)
	return root


## Les battants du conteneur dont les portes sont devant b.pos : invisibles tant qu'il est fermé.
func _open_doors(b: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for p: Dictionary in world.zone.props:
		if p.type == "container" and p.has("levels"):
			var d: float = Vector2(p.x, p.y).distance_to(b.pos - b.dir * 4.0)
			if d < bd:
				bd = d
				best = p
	var root := Node3D.new()
	root.position = Vector3(best.get("x", b.pos.x), CURB, best.get("y", b.pos.y))
	root.rotation.y = -(b.dir as Vector2).angle()
	root.visible = false
	add_child(root)
	_piece(root, "container_dark_0")
	var levels: Array = best.get("levels", [best.get("color", "#b8463a")])
	var paint := {"paint": PortRefit.tone(levels[0])}
	var out := {"node": root, "leaves": [], "rods": [], "t": 0.0}
	for s: float in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(DOOR_AT, 0, 1.12 * s)
		root.add_child(hinge)
		var leaf := _piece(hinge, "container_leaf_0", paint)
		if s < 0.0:
			# L'autre battant : le même, retourné.
			leaf.rotation.x = PI
			leaf.position.y = 2.57
		for z: float in [0.32, 0.8]:
			var rod := _piece(leaf, "container_rod_0")
			rod.position = Vector3(0.12, 0, -z)
			out.rods.append(rod)
		out.leaves.append([hinge, s])
	return out


## Barres tournées, puis les deux battants qui s'écartent lourdement et rebondissent un peu.
func _sync_doors(d: Dictionary, delta: float) -> void:
	d.t = minf(9.0, float(d.t) + delta)
	var times: Array = GESTURES.CONTAINER
	var turn := smoothstep(0.0, float(times[0]), float(d.t))
	for r: Node3D in d.rods:
		r.rotation.y = turn * PI / 2.0
	for i in 2:
		# Le second suit de peu.
		var u := clampf((float(d.t) - float(times[0]) - i * 0.12) / float(times[1]), 0.0, 1.0)
		var after := clampf((float(d.t) - float(times[0]) - i * 0.12 - float(times[1])) / float(times[2]), 0.0, 1.0)
		var k := u * u * (3.0 - 2.0 * u) - sin(after * PI) * 0.05
		(d.leaves[i][0] as Node3D).rotation.y = -float(d.leaves[i][1]) * deg_to_rad(GESTURES.CONTAINER_SWING) * k


## De combien écarter le héros à l'écran (m) : il recule devant les battants qui s'ouvrent, et ne marche pas dans les
## caisses posées à ses pieds. Pour le jeu, il n'a pas bougé (HandWork.stand).
func aside(p: Vector2) -> Vector2:
	for i in _doors.size():
		var b := smuggling.boxes[i]
		var d := _doors[i]
		if b.state != "open" or float(d.t) > 1.7 or p.distance_squared_to(b.pos) > 16.0:
			continue
		var node: Node3D = d.node
		var off := p - Vector2(node.position.x, node.position.z)
		var ahead := off.dot(b.dir) - DOOR_AT
		if ahead > 0.0 and ahead < SWING_ROOM and absf(off.dot((b.dir as Vector2).orthogonal())) < 1.7:
			return b.dir * (SWING_ROOM - ahead)
	var best := Vector2.ZERO
	var near := CRATE_ROOM
	for c in smuggling.crates:
		var off: Vector2 = p - c.pos
		if off.length() < near:
			near = off.length()
			best = (off / near if near > 0.03 else Vector2.DOWN) * (CRATE_ROOM - near)
	return best


## Portes à cette distance du milieu du conteneur ; la place des battants, celle d'une caisse (m).
const DOOR_AT := 3.05
const SWING_ROOM := 1.5
const CRATE_ROOM := 0.62


func update(player: Player, delta := 0.0) -> void:
	var opened := -1
	for i in smuggling.boxes.size():
		var b := smuggling.boxes[i]
		_marks[i].visible = b.state == "shut"
		var d := _doors[i]
		var open: bool = b.state == "open"
		if open and not _was_open.get(i, false):
			# Loin des yeux (partie rechargée), il est déjà ouvert.
			d.t = 0.0 if _was_open.has(i) and b.pos.distance_to(player.pos2) < 6.0 else 9.0
			if d.t == 0.0:
				opened = i
		_was_open[i] = open
		(d.node as Node3D).visible = open
		if open and float(d.t) < 9.0:
			_sync_doors(d, delta)
		elif open and not d.has("set"):
			d.set = true
			_sync_doors(d, delta)
	var h := player.model.hands()
	var picked: bool = player.carrying != "" and _held_good == ""
	var put: bool = player.carrying == "" and _held_good != ""
	var alive := {}
	var landed := -1
	for c in smuggling.crates:
		alive[c.id] = true
		if not _crates.has(c.id):
			var mi := _piece(self, "crate_" + String(c.good))
			var y: float = c.get("y", world.ground_at(c.pos))
			mi.position = Vector3(c.pos.x, y + 0.01, c.pos.y)
			mi.rotation.y = c.ry
			_crates[c.id] = mi
			if put and (c.pos as Vector2).distance_to(player.pos2) < 1.6:
				landed = c.id
			elif opened >= 0:
				# Elle attend au fond du conteneur, puis glisse jusqu'à la lumière.
				var b := smuggling.boxes[opened]
				var inside := mi.transform.translated(Vector3(-b.dir.x, 0, -b.dir.y) * 2.6 + Vector3(0, 0.16, 0))
				_trips.append({"node": mi, "from": inside, "to": mi.transform, "t": -0.12 * _trips.size(), "times": [0.75, 0.5]})
				mi.transform = inside
	var gone := Transform3D(Basis(), Vector3.INF)
	for id in _crates.keys():
		if not alive.has(id):
			var node: Node3D = _crates[id]
			if picked and Vector2(node.position.x, node.position.z).distance_to(player.pos2) < 2.4:
				gone = node.transform
			_trips = _trips.filter(func(t: Dictionary) -> bool: return t.node != node)
			node.queue_free()
			_crates.erase(id)
	if picked and gone.origin == Vector3.INF and _lift.origin != Vector3.INF:
		gone = _lift
	_lift = Transform3D(Basis(), Vector3.INF)
	if player.carrying != _held_good:
		if put:
			_let_go(player, landed)
		_held_good = player.carrying
		if _held_good != "":
			_take(player, gone)
	_carry(player, delta)
	_travel(delta)
	_lamps()


## Une caisse d'ailleurs (la grotte du Mérou) : d'où elle monte jusque dans ses bras.
var _lift := Transform3D(Basis(), Vector3.INF)


func lift_from(where: Transform3D) -> void:
	_lift = where


## Où se tient la caisse, contre le ventre (repère du corps).
static func hold_at() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0).scaled_local(Vector3.ONE / CharacterModel.SCALE), Vector3(0.315, 0.45, 0))


func _take(player: Player, from: Transform3D) -> void:
	if _held:
		_held.queue_free()
	_held = _piece(self, "crate_" + _held_good)
	var h := player.model.hands()
	h.crate_half = (0.44 if _held_good == "guns" else 0.315) / CharacterModel.SCALE
	if from.origin != Vector3.INF:
		_from = from
		h.begin("lift")
	else:
		# Du coffre (ou du plateau) d'un véhicule tout proche.
		var v := _nearest(player)
		_from = _boot_of(v, player) if v else player.model.body.global_transform * hold_at()
		h.begin("unload")
	_times = GESTURES.TASK.lift
	_move_t = 0.0


func _let_go(player: Player, landed: int) -> void:
	var h := player.model.hands()
	h.crate = Vector3.INF
	if _held == null:
		return
	var node := _held
	_held = null
	var trip := {"node": node, "from": node.global_transform, "t": 0.0, "times": [GESTURES.TASK.drop[0], GESTURES.TASK.drop[1]], "hand": player.model, "end": true}
	if landed >= 0:
		h.begin("drop")
		trip.show = landed
		trip.to = (_crates[landed] as Node3D).transform
		(_crates[landed] as Node3D).visible = false
	else:
		var v := _nearest(player)
		if v == null or not player.alive:
			node.queue_free()
			return
		if player.vehicle == null:
			h.begin("load")
		trip.to = _boot_of(v, player)
		trip.into = v
		v.model.boot_coming += 1
	_trips.append(trip)


## Le véhicule (ou le bateau) contre lequel il se tient.
func _nearest(player: Player) -> Vehicle:
	if player.vehicle:
		return player.vehicle
	var best: Vehicle = null
	var bd := 5.0
	for v in vehicles:
		if int(Smuggling.DATA.ROOM.get(v.style, 0)) == 0:
			continue
		var d := Smuggling.hull_distance(v, player.pos2)
		if d < bd:
			bd = d
			best = v
	return best


func _boot_of(v: Vehicle, player: Player) -> Transform3D:
	v.model.pop_boot()
	v.model.settle(0.0, 0.16)
	var at: Vector3 = v.model.boot_point()
	if v is Boat:
		# Au-dessus du pont, du côté où l'on se tient.
		at = v.model.global_position + Vector3(0, 1.1, 0)
	return Transform3D(Basis(Vector3.UP, v.model.global_rotation.y + PI / 2.0), at)


func _carry(player: Player, delta: float) -> void:
	if player.arms:
		return
	var h := player.model.hands()
	player.model.pose = "carry" if player.carrying != "" else ("" if player.model.pose == "carry" else player.model.pose)
	if _held == null:
		h.crate = Vector3.INF
		return
	_move_t += delta
	var body := player.model.body.global_transform
	var u := clampf((_move_t - float(_times[0])) / float(_times[1]), 0.0, 1.0)
	var goal := body * hold_at()
	_held.visible = player.model.visible
	_held.global_transform = goal if u >= 1.0 else _between(_from, goal, u, 0.12)
	h.crate = body.affine_inverse() * _held.global_position


static func _between(a: Transform3D, b: Transform3D, u: float, arc: float) -> Transform3D:
	var e := smoothstep(0.0, 1.0, u)
	var qa := a.basis.orthonormalized().get_rotation_quaternion()
	var qb := b.basis.orthonormalized().get_rotation_quaternion()
	# (Une caisse se prend par un côté ou par l'autre : elle tourne au plus court.)
	if absf(qa.angle_to(qb)) > PI / 2.0:
		qa = qa * Quaternion(Vector3.UP, PI)
	return Transform3D(Basis(qa.slerp(qb, e)), a.origin.lerp(b.origin, e) + Vector3(0, arc * sin(u * PI), 0))


func _travel(delta: float) -> void:
	for t in _trips.duplicate():
		if not is_instance_valid(t.node):
			_trips.erase(t)
			continue
		t.t += delta
		var u := clampf((float(t.t) - float(t.times[0])) / float(t.times[1]), 0.0, 1.0)
		var node: Node3D = t.node
		node.global_transform = _between(t.from, t.to, u, 0.1 if t.has("end") else 0.0)
		if t.has("hand") and is_instance_valid(t.hand):
			# Les mains l'accompagnent jusqu'au bout.
			var m: CharacterModel = t.hand
			var q := m.body.global_transform.affine_inverse() * node.global_position
			m.hands().crate = q if u < 1.0 and q.length() < 0.75 else Vector3.INF
		if u >= 1.0:
			_trips.erase(t)
			if t.has("into") and is_instance_valid(t.into):
				(t.into as Vehicle).model.boot_coming -= 1
			if t.has("end"):
				node.queue_free()
				if t.has("show") and _crates.has(t.show):
					(_crates[t.show] as Node3D).visible = true


func _lamps() -> void:
	for g in smuggling.guards:
		if not is_instance_valid(g.n):
			continue
		var n: Npc = g.n
		var lamp: SpotLight3D = n.get_node_or_null("Lampe")
		if lamp == null:
			lamp = SpotLight3D.new()
			lamp.name = "Lampe"
			lamp.light_color = Color(1.0, 0.95, 0.8)
			lamp.light_energy = 5.0
			lamp.spot_range = Smuggling.DATA.SIGHT + 3.0
			lamp.spot_angle = rad_to_deg(Smuggling.DATA.HALF_ANGLE)
			lamp.position = Vector3(0, 1.5, 0)
			n.add_child(lamp)
		lamp.visible = n.alive and n.state != Npc.State.KNOCKED
		lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.22, 0))
