class_name PortView
extends Node3D
## Affichage de la vie du port (PortLife) : navires à quai, portiques, grue à flèche, conteneurs qui
## voyagent, palettes. Les modèles viennent de tools/blender/port.py, matière du décor.

const CURB := ZoneWorld.CURB
const DARK := Color("#2b2d31")
## Au-delà, rien n'est mis à jour (et tout est hors de vue).
const SHOW := 190.0

var port: PortLife
var material: Material
var _ships: Array[Node3D] = []
var _gantries: Array[Dictionary] = []
var _jib := {}
var _pallets := {}
var _meshes := {}
## Passerelles, repère sous le crochet quand le joueur conduit, camion à charger, objets qui tombent.
var _gangways: Array[Node3D] = []
var _aim: MeshInstance3D
var _truck: Node3D
var _truck_id := -1
var _truck_box: MeshInstance3D
var _falling: Array = []
var _splashes: Array = []
## f(position, couleur) : le jeu fait éclater ce qui vient de toucher le sol.
var on_break: Callable
var on_splash: Callable
var _t := 0.0
## Portes coulissantes des hangars : deux battants par hangar.
var _doors: Array = []
## Ce qui se voit des battants de chaque hangar (0 … 1), et f(intérieur) : ce qui se voit du hangar, vu de la rue.
var _seen := PackedFloat32Array()
var shop_seen := Callable()
## Barrières de l'entrée (étape 40) : {pos, arm, k (0 baissée … 1 levée), t}. vehicles : ceux du voisinage.
var _booms: Array[Dictionary] = []
var vehicles: Array[Vehicle] = []
var on_boom := Callable()
const GESTURES := preload("res://data/gestures.gd")
static var _cable_mat: StandardMaterial3D


func _init(p: PortLife, mat: Material) -> void:
	port = p
	material = mat
	name = "PortAffiche"
	if port.data.is_empty():
		return
	for i in port.data.ships.size():
		_ships.append(_ship(port.data.ships[i], port.data.deck_cargo if i == 0 else []))
		_gangways.append(_gangway(port.data.ships[i]))
	_aim = _aim_mark()
	for b: Dictionary in port.world.zone.props:
		if b.type == "boom_gate":
			var post := Node3D.new()
			post.position = Vector3(b.x, CURB, b.y)
			post.rotation.y = -deg_to_rad(float(b.get("rot", 0)))
			add_child(post)
			var arm := _piece(post, "boom_arm_0", {})
			arm.position = Vector3(0, 0.95, 0.3 if absf(float(b.get("rot", 0))) < 90.0 else -0.3)
			_booms.append({"pos": Vector2(b.x, b.y), "way": Vector2.from_angle(deg_to_rad(float(b.get("rot", 0)))), "arm": arm, "k": 0.0, "t": 0.0, "up": false})
	for w: Array in port.data.get("floor_text", []):
		var l := Label3D.new()
		l.text = w[0]
		l.font_size = 128
		l.pixel_size = float(w[3]) / 128.0
		l.outline_size = 0
		l.modulate = PortRefit.D.CREAM
		l.shaded = true
		l.rotation = Vector3(-PI / 2.0, deg_to_rad(float(w[4])), 0)
		l.position = Vector3(w[1], CURB + 0.034, w[2])
		add_child(l)
	for c in port.gantries:
		_gantries.append(_gantry(c))
	for h in port.hangars:
		_doors.append(_sliding_doors(h))
		_seen.append(1.0)
	var d: Dictionary = port.jib.def
	var root := Node3D.new()
	root.position = Vector3(d.x, CURB, d.y)
	add_child(root)
	var paint := {"paint": PortRefit.tone(d.color), "paint2": PortRefit.tone(d.color2)}
	_piece(root, "jib_base_0", paint)
	var top := _piece(root, "jib_top_0", paint)
	var hook := _piece(self, "jib_hook_0", {})
	_jib = {"top": top, "hook": hook, "cable": _cable(self, 0.05)}


## La lisse se lève pour qui approche, et se rabaisse derrière lui. Un décor : elle n'arrête personne.
func _sync_booms(delta: float, focus: Vector2) -> void:
	for b in _booms:
		var mid: Vector2 = b.pos + b.way * 2.8
		var want := focus.distance_to(mid) < GESTURES.BARRIER_WALK
		if not want:
			for v in vehicles:
				if absf(v.speed) < 0.4 and not v.occupied:
					continue
				# D'autant plus tôt qu'il roule vite.
				if v.pos2.distance_to(mid) < maxf(GESTURES.BARRIER_NEAR, absf(v.speed) * 1.9):
					want = true
					break
		if want != b.up:
			b.up = want
			b.t = 0.0
			if on_boom.is_valid():
				on_boom.call(mid)
		b.t += delta
		if b.t > float(GESTURES.BARRIER[0]):
			b.k = move_toward(b.k, 1.0 if b.up else 0.0, delta / float(GESTURES.BARRIER[1]))
		var over := float(b.t) - float(GESTURES.BARRIER[0]) - float(GESTURES.BARRIER[1])
		var sway := sin(over * 16.0) * 0.03 * exp(-over * 7.0) if over > 0.0 and over < 0.8 else 0.0
		(b.arm as Node3D).rotation.z = smoothstep(0.0, 1.0, float(b.k)) * 1.32 + sway


## Deux grands battants de tôle qui coulissent le long de la façade (porte au sud).
func _sliding_doors(h: Dictionary) -> Array:
	var d: Dictionary = h.it.def
	var half: float = float(d.door.width) / 2.0
	var out := []
	for s: float in [-1.0, 1.0]:
		var kit := MeshKit.new()
		var color := Color(String(PortRefit.D.HANGARS[d.id].door))
		kit.box(0, 0.05, 0, half + 0.1, 4.95, 0.1, color)
		# Planches bombées, cadre et croix crème, comme une porte de grange de jouet.
		for k in 5:
			kit.box(-half / 2.0 + half * (k + 0.5) / 5.0, 0.12, 0.02, half / 5.0 - 0.03, 4.8, 0.14, color if k % 2 else color.lightened(0.07), 0.04)
		var cream := PortRefit.D.CREAM
		for y: float in [0.05, 2.4, 4.75]:
			kit.box(0, y, 0.03, half + 0.12, 0.24, 0.2, cream, 0.05)
		for e: float in [-1.0, 1.0]:
			kit.box(e * half / 2.0, 0.05, 0.03, 0.24, 4.95, 0.2, cream, 0.05)
			kit.shape(MeshKit.rounded_box(0.2, Vector2(half, 2.2).length() - 0.1, 0.12, 0.04, 1), Vector3(0, 2.4 + e * 1.2, 0.07), cream, Vector3(0, 0, e * s * atan2(half, 2.2)))
		kit.box(-s * (half / 2.0 - 0.42), 1.3, 0.14, 0.12, 0.7, 0.14, Color("#5b3a2c"), 0.04)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.build()
		mi.material_override = material
		add_child(mi)
		out.append(mi)
	return out


## Temps depuis que chaque porte de hangar est arrivée en butée.
var _bumps := {}


func _sync_doors(delta: float, focus: Vector2) -> void:
	for i in _doors.size():
		var h := port.hangars[i]
		var d: Dictionary = h.it.def
		var half: float = float(d.door.width) / 2.0
		var x: float = d.x + d.w * float(d.door.at)
		var end: bool = h.slide <= 0.0 or h.slide >= 1.0
		if not end:
			_bumps[i] = -1.0
		elif _bumps.has(i):
			_bumps[i] = 0.0 if _bumps[i] < 0.0 else _bumps[i] + delta
		# Dedans, les battants s'effacent comme la façade : ils ne cachent plus la salle.
		var want := 0.0 if Rect2(d.x, d.y, d.w, d.h).has_point(focus) else (float(shop_seen.call(h.it)) if shop_seen.is_valid() else 1.0)
		_seen[i] = lerpf(_seen[i], want, minf(1.0, delta * Rooms.EASE))
		if absf(_seen[i] - want) < 0.003:
			_seen[i] = want
		for k in 2:
			var s := -1.0 if k == 0 else 1.0
			# En bout de course, le battant tape sa butée et revient d'un doigt.
			var over: float = _bumps.get(i, 9.0)
			var bump := 0.05 * absf(sin(over * 16.0)) * exp(-over * 9.0) if over < 0.8 else 0.0
			Veil.fade(_doors[i][k], _seen[i], want > 0.0)
			(_doors[i][k] as Node3D).visible = _seen[i] > 0.01
			(_doors[i][k] as Node3D).position = Vector3(x + s * (half / 2.0 + (half + 0.1) * smoothstep(0.0, 1.0, float(h.slide)) + bump * (1.0 if h.slide <= 0.0 else -1.0)), CURB, d.y + d.h + 0.16)


## Un modèle (ou plusieurs, posés par f) fondu en une maille, avec la matière du décor.
func _piece(parent: Node3D, model: String, paint: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(model, paint)
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _mesh(model: String, paint: Dictionary) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _cable(parent: Node3D, width: float) -> MeshInstance3D:
	if _cable_mat == null:
		_cable_mat = MeshKit.mat(DARK).duplicate()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 1.0, width)
	mi.mesh = box
	mi.material_override = _cable_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _stretch(cable: MeshInstance3D, x: float, z: float, low: float, high: float) -> void:
	cable.position = Vector3(x, (low + high) / 2.0, z)
	cable.scale = Vector3(1, maxf(0.05, high - low), 1)


func _ship(s: Dictionary, cargo: Array) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(s.x, Terrain.WATER, s.y)
	root.rotation.y = -deg_to_rad(float(s.rot))
	add_child(root)
	var kit := MeshKit.new()
	PlantKit.place_xf(kit, s.model, Transform3D(), 1.0, {"paint": PortRefit.tone(s.color), "paint2": PortRefit.tone(s.color2)})
	var colors: Array = ["#b8463a", "#3a6a94", "#4a7f64", "#d3a13c", "#8d949a", "#cf7238", "#33455f", "#e6e0d0"]
	var n := 2
	for c: Array in cargo:
		for k in int(c[2]):
			n += 3
			PlantKit.place(kit, "container_20", Vector3(c[0], float(s.deck) - Terrain.WATER + k * PortLife.CONTAINER_H, c[1]), 0.0, Vector3.ONE, 1.0,
				{"paint": PortRefit.tone(colors[n % 8])})
			PortRefit.cargo_marks(kit, Vector3(c[0], float(s.deck) - Terrain.WATER + k * PortLife.CONTAINER_H, c[1]), 0.0, PortRefit.tone(colors[n % 8]), n, k == int(c[2]) - 1)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.build()
	mi.material_override = material
	root.add_child(mi)
	# Le nom du navire, à l'avant, sur les deux bords.
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = s.name
		l.font_size = 96
		l.pixel_size = 0.0085
		l.outline_size = 0
		l.modulate = Color("#f3efe4")
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(s.sign[0], s.sign[2], side * float(s.sign[1]))
		l.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(l)
	return root


func _gangway(d: Dictionary) -> Node3D:
	var g := _piece(self, "gangway_0", {})
	var rise := float(d.plank) - CURB
	var x0: float = float(d.x) + float(d.gangway[1])
	var x1: float = float(d.x) + float(d.gangway[0])
	var run := absf(x1 - x0)
	g.scale.x = Vector2(run, rise).length() / 8.0
	g.position = Vector3((x0 + x1) / 2.0, CURB + rise / 2.0 + 0.1, (228.0 + float(d.y) - float(d.half)) / 2.0)
	g.rotation.z = atan2(rise, run) * signf(x1 - x0)
	return g


## Rectangle de lumière posé sous le crochet : vert quand on peut prendre ou poser.
func _aim_mark() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1, 0.03, 1)
	mi.mesh = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.4)
	m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _sync_aim() -> void:
	_aim.visible = not port.cab.is_empty()
	if not _aim.visible:
		return
	var c: Dictionary = port.cab.crane
	var good := false
	if port.cab.jib:
		var at := port.jib_hook()
		var what := port.jib_choice()
		good = what in ["grab", "place", "stow"]
		_aim.scale = Vector3(1.7, 1, 1.5)
		_aim.position = Vector3(at.x, maxf(CURB, CURB + port._jib_floor()) + 0.06, at.y)
	else:
		var z := port.hook_z(c)
		var spot := port.under_hook(c, z)
		good = port.gantry_choice(c) in ["grab", "place"]
		_aim.scale = Vector3(6.1, 1, 2.5)
		_aim.position = Vector3(c.pos.x, float(spot.top) + 0.06, float(c.pos.y) + (float(spot.z) if good else z))
	(_aim.material_override as StandardMaterial3D).albedo_color = Color(0.35, 0.95, 0.4, 0.5) if good else Color(1, 0.95, 0.7, 0.3)


func _sync_truck() -> void:
	var t := port.truck
	if t.is_empty():
		if _truck:
			_truck.queue_free()
			_truck = null
			_truck_id = -1
		return
	if _truck_id != int(t.id):
		if _truck:
			_truck.queue_free()
		_truck_id = t.id
		_truck = Node3D.new()
		add_child(_truck)
		_piece(_truck, "truck_flat_0", {"paint": PortRefit.tone(t.color), "paint2": PortRefit.tone(t.color2)})
		_truck_box = _box(_truck)
		_truck_box.position = Vector3(-2.0, PortLife.TRUCK_BED, 0)
	_truck.position = Vector3(t.pos.x, CURB, t.pos.y)
	_truck.rotation.y = -float(t.heading)
	_container(_truck_box, t.load)


## Un conteneur (ou une palette) lâché de haut : il tombe, puis éclate au sol ou disparaît dans l'eau.
func drop(e: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.material_override = material
	mi.mesh = _mesh("pallet_boxes", {}) if e.get("pallet", false) else _mesh("container_20", {"paint": PortRefit.tone(e.color)})
	mi.position = Vector3(e.pos.x, float(e.from) + (CURB if e.get("pallet", false) else 0.0), e.pos.y)
	add_child(mi)
	_falling.append({"mi": mi, "v": 0.0, "e": e, "sink": 0.0})


func _sync_falling(delta: float) -> void:
	for f in _falling.duplicate():
		var mi: MeshInstance3D = f.mi
		if f.sink > 0.0:
			# Il s'enfonce en se couchant.
			f.sink += delta
			mi.position.y -= delta * 0.9
			mi.rotation.x += delta * 0.16
			if f.sink > 5.0:
				mi.queue_free()
				_falling.erase(f)
			continue
		f.v += 9.8 * delta
		mi.position.y -= f.v * delta
		var sea: bool = f.e.kind == "splash"
		if mi.position.y > (Terrain.WATER if sea else float(f.e.to)):
			continue
		if sea:
			f.sink = 0.01
			if on_splash.is_valid():
				on_splash.call(f.e.pos)
			continue
		mi.queue_free()
		_falling.erase(f)
		if on_break.is_valid():
			on_break.call(f.e)


func _gantry(c: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(c.pos.x, 0.0, c.pos.y)
	add_child(root)
	var paint := {"paint": PortRefit.tone(c.def.color), "paint2": PortRefit.tone(c.def.color2)}
	_piece(root, "crane_gantry_0", paint).position.y = CURB
	var g := {"root": root, "trolley": _piece(root, "crane_trolley_0", paint), "spreader": _piece(root, "crane_spreader_0", {}), "held": _box(root),
		"cables": [], "stacks": {}, "shown": {}}
	g.trolley.position.y = CURB + 14.12
	g.lamp = _lamp(root)
	for i in 4:
		g.cables.append(_cable(root, 0.06))
	for s: String in ["s0", "s1", "s2", "s3", "q0", "q1"]:
		g.stacks[s] = [_box(root), _box(root)]
		g.shown[s] = null
	return g


## Gyrophare orange du chariot.
func _lamp(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.22
	ball.height = 0.44
	ball.radial_segments = 10
	ball.rings = 5
	mi.mesh = ball
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#ff9a2e")
	m.emission_enabled = true
	m.emission = Color("#ff8a1e")
	m.emission_energy_multiplier = 2.4
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return mi


func _box(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = material
	mi.visible = false
	parent.add_child(mi)
	return mi


func _container(mi: MeshInstance3D, color: String) -> void:
	mi.visible = color != ""
	if color != "":
		mi.mesh = _mesh("container_20", {"paint": PortRefit.tone(color)})


func update(delta: float, focus: Vector2) -> void:
	if port.data.is_empty():
		return
	visible = port.rect.grow(SHOW).has_point(focus)
	if not visible:
		return
	_t += delta
	_sync_booms(delta, focus)
	for i in _ships.size():
		# Les navires respirent avec la houle.
		var s := port.harbor.ships[i]
		_ships[i].visible = s.state != "away"
		_ships[i].position = Vector3(s.pos.x, Terrain.WATER + sin(_t * 0.7 + i * 1.7) * 0.05, s.pos.y)
		_ships[i].rotation.y = -float(s.heading)
		_sync_gangway(i, s, delta)
		_ships[i].rotation.x = sin(_t * 0.5 + i) * 0.004
	for i in _gantries.size():
		_sync_gantry(_gantries[i], port.gantries[i], delta)
	_sync_jib(delta)
	_sync_pallets()
	_sync_doors(delta, focus)
	_sync_truck()
	_sync_aim()
	_sync_falling(delta)


## Passerelle : elle pend au bord du navire. À quai, son bas se pose sur le quai ; avant de partir elle se relève
## contre la coque, au bout de sa chaîne, et s'en va avec lui. Pour le jeu, on monte comme avant.
var _planks: Array[float] = []
var on_chain := Callable()


func _sync_gangway(i: int, s: Dictionary, delta: float) -> void:
	while _planks.size() <= i:
		_planks.append(0.0 if port.harbor.ships[_planks.size()].state == "docked" else 1.0)
	var g := _gangways[i]
	var d: Dictionary = s.def
	g.visible = s.state != "away"
	var goal := 0.0 if s.state == "docked" else 1.0
	if (_planks[i] == 0.0 or _planks[i] == 1.0) and _planks[i] != goal and g.visible and on_chain.is_valid():
		on_chain.call(Vector2(float(d.x) + float(d.gangway[1]), 228.0))
	_planks[i] = move_toward(_planks[i], goal, delta / float(GESTURES.GANGWAY[1]))
	var k := smoothstep(0.0, 1.0, _planks[i])
	var rise := float(d.plank) - CURB
	var top := Vector3(float(d.gangway[0]), CURB + rise + 0.1, lerpf((228.0 + float(d.y) - float(d.half)) / 2.0 - float(d.y), 0.55 - float(d.half), k))
	var low_x := float(d.gangway[1])
	var run := absf(top.x - low_x)
	var side := signf(top.x - low_x)
	var slope := atan2(rise, run) * (1.0 - k)
	var half := Vector2(run, rise).length() / 2.0
	var middle := top - Vector3(side * cos(slope) * half, sin(slope) * half, 0)
	var ship: Node3D = _ships[i]
	g.transform = Transform3D(Basis(Vector3.UP, -float(s.heading)) * Basis(Vector3.BACK, slope * side), Vector3(s.pos.x, 0, s.pos.y) + Vector3(middle.x, middle.y, middle.z).rotated(Vector3.UP, -float(s.heading)))
	g.position.y += (ship.position.y - Terrain.WATER) * k
	g.scale = Vector3(half * 2.0 / 8.0, 1, 1)


## La mécanique d'une grue a du poids : à l'écran, elle part et s'arrête en douceur. Pour le jeu, rien ne change.
func _eased(g: Dictionary, key: String, to: float, delta: float) -> float:
	var was: float = g.get(key, to)
	if absf(was - to) > 6.0:
		was = to
	var now := lerpf(was, to, 1.0 - exp(-delta / (GESTURES.CRANE_EASE * 0.45)))
	g[key] = now
	return now


func _sync_gantry(g: Dictionary, c: Dictionary, delta: float) -> void:
	# La charge se balance sous le chariot quand le joueur conduit.
	var tz := _eased(g, "tz", float(c.z), delta)
	var z := _eased(g, "hz", port.hook_z(c), delta)
	var h := _eased(g, "hy", float(c.h), delta)
	var held_was: String = g.get("load", "")
	g.load = c.held
	# Conteneur posé : celui de la pile part d'où l'on voyait la charge, et se cale.
	if held_was != "" and String(c.held) == "":
		g.drop = {"at": (g.held as Node3D).position, "t": 0.0}
	g.trolley.position.z = tz
	g.spreader.position = Vector3(0, h, z)
	g.spreader.rotation.x = -float(c.sway) * 0.05
	_container(g.held, c.held)
	g.held.position = Vector3(0, h - PortLife.CONTAINER_H, z)
	# Feu orange qui clignote tant que le chariot ou le crochet bouge.
	var works := absf(tz - float(c.z)) > 0.004 or absf(h - float(c.h)) > 0.004
	(g.lamp as Node3D).visible = works and fmod(_t * 1.6, 1.0) < 0.5
	(g.lamp as Node3D).position = Vector3(1.25, CURB + 14.2, tz)
	g.held.rotation.x = g.spreader.rotation.x
	for i in 4:
		var top := Vector3(-0.75 + 1.5 * (i % 2), CURB + 13.7, tz + (-0.55 if i < 2 else 0.55))
		var low := Vector3(top.x, h + 0.7, z + (-0.55 if i < 2 else 0.55))
		_stretch(g.cables[i], top.x, (top.z + low.z) / 2.0, low.y, top.y)
		(g.cables[i] as Node3D).rotation.x = atan2(top.z - low.z, top.y - low.y)
	# Les conteneurs du bord suivent le navire quand il s'en va.
	var ship: Dictionary = port.harbor.ships[0]
	var home := Vector2(ship.def.x, ship.def.y)
	for s: String in g.stacks:
		var list: Array = c.stacks[s]
		var on_ship := s.begins_with("s")
		if g.shown[s] == list and not on_ship and not g.has("drop"):
			continue
		g.shown[s] = list.duplicate()
		for k in 2:
			var mi: MeshInstance3D = g.stacks[s][k]
			_container(mi, list[k] if k < list.size() else "")
			mi.position = Vector3(0, port.stack_top(c, s, k), port.row_z(c, s))
			if on_ship and ship.state != "docked":
				var at := port.harbor.to_world(0, Vector2(c.pos.x, c.pos.y + port.row_z(c, s)) - home) - (c.pos as Vector2)
				mi.position = Vector3(at.x, mi.position.y, at.y)
				mi.rotation.y = -float(ship.heading)
				mi.visible = mi.visible and ship.state != "away"
			elif on_ship:
				mi.rotation.y = 0.0
			if g.has("drop") and mi.visible and k == list.size() - 1:
				var gap: Vector3 = g.drop.at - mi.position
				if gap.length() < 1.2 and absf(gap.z) < 0.6:
					mi.position += gap * (1.0 - smoothstep(0.0, GESTURES.CRANE_EASE, float(g.drop.t)))
	if g.has("drop"):
		g.drop.t += delta
		if g.drop.t > GESTURES.CRANE_EASE:
			g.erase("drop")
			# Les piles du quai ne sont replacées que lorsqu'elles changent : on les remet juste.
			for s: String in g.stacks:
				g.shown[s] = []


func _sync_jib(delta: float) -> void:
	var j := port.jib
	var a: float = j.angle
	(_jib.top as Node3D).rotation.y = -a
	var at := port.jib_hook()
	var y: float = CURB + _eased(_jib, "hy", float(j.h), delta)
	var hook: Node3D = _jib.hook
	hook.position = Vector3(at.x, y, at.y)
	hook.rotation.y = -(a - PI / 2.0)
	_stretch(_jib.cable, at.x, at.y, y + 3.3, CURB + 19.0)


func _sync_pallets() -> void:
	var seen := {}
	for p in port.pallets:
		seen[p.id] = true
		var mi: MeshInstance3D = _pallets.get(p.id)
		if mi == null:
			mi = _piece(self, "pallet_" + String(p.good), {})
			_pallets[p.id] = mi
		mi.position = Vector3(p.pos.x, CURB + 0.005 + float(p.y), p.pos.y)
		mi.rotation.y = p.ry
	for id in _pallets.keys():
		if not seen.has(id):
			(_pallets[id] as Node).queue_free()
			_pallets.erase(id)


## Morceaux d'une palette cassée : des planches et des caisses (corps physiques, voir PhysicsProps).
func wreckage(at: Vector2) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshKit.mesh_from(MeshKit.rounded_box(1.1, 0.04, 0.12, 0.01, 1) if i < 3 else MeshKit.rounded_box(0.36, 0.3, 0.36, 0.03, 1))
		mi.material_override = MeshKit.mat(Color("#b98d5c") if i < 3 else Color("#c9a06b"))
		mi.position = Vector3(at.x + randf_range(-0.4, 0.4), 0.4 + i * 0.12, at.y + randf_range(-0.4, 0.4))
		mi.rotation.y = randf() * TAU
		out.append(mi)
	return out
