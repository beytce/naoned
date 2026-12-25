class_name RaceRun
extends RefCounted
## Une course (étape 41, lot B) : la grille, le décompte, les adversaires, les tours, le classement, l'arrivée. Sert aux
## courses de rue, aux spéciales du rallye, aux duels et à l'histoire de Vasco. Elle ne sait rien des mises ni des
## primes : elle rend un résultat à on_end. Montée et démontée à l'écran noir ou hors de vue.

const DATA := preload("res://data/races.gd")

var g: Node
var p: Player
## Prête les personnages et les objets (StreetScene.actor, piece…).
var host: StreetScene
## {via, loop, laps, tracks, rivals: [id], arch, crowd, starter: Npc ou null, solo, cones, from_here}
var def := {}
var on_end := Callable()

var path: RacePath
var phase := ""
var pt := 0.0
## Temps de course, meilleur tour, début du tour.
var time := 0.0
var best_lap := INF
var _lap_from := 0.0
var _laps_seen := 0
var car: Vehicle
var me: RoutePilot
## {id, v, pilot, lane, done (temps, INF), slip, next_slip, gap}
var rivals: Array[Dictionary] = []
var gates: Array[int] = []
var _gate := 0
var place := 1
## Secondes de pénalité (spéciales).
var faults := 0.0
var paint: RacePaint
var arch: Node3D
var _arch_sway := Vector2.ZERO
var _props: Array[Dictionary] = []
var _crowd: Array[Npc] = []
var starter: Npc
var _off := 0.0
var _still := 0.0
var _wrong := 0.0
var _beat := 0
var _gas_at := -INF
var _gassing := false
var _slow := 0.0
var _slot: Array = []
var _numbers: Array[Node3D] = []
var result := {}
## Annonce en grand au milieu de l'écran : [texte, couleur, secondes].
var shout: Array = ["", Color.WHITE, 0.0]


func say_big(text: String, color := Color("#f6ecd2"), seconds := 0.8) -> void:
	shout = [text, color, seconds]


# ————————————————————————— Installer —————————————————————————

## Vrai : tout est en place (la voiture du joueur est sur la grille). À appeler à l'écran noir.
func setup(vehicle: Vehicle) -> bool:
	car = vehicle
	path = RacePath.build(g.world, def.via, def.get("loop", false), def.get("tracks", false), def.get("lead", []), Vector2(def.line[0], def.line[1]) if def.has("line") else Vector2.INF)
	if path == null:
		return false
	if def.has("against"):
		return _from_here()
	_clear_road()
	_clear_folk()
	var grid := _grid(def.get("rivals", []).size() + 1)
	me = path.pilot()
	_slot = grid[-1]
	_seat(car, _slot, me)
	# Les autres devant lui, le plus rapide en tête.
	for i in def.get("rivals", []).size():
		_add_rival(String(def.rivals[i]), grid[i], i)
	paint = RacePaint.new(path, func(q: Vector2) -> float: return g._ground_at(q))
	g.add_child(paint)
	# (Au circuit, la grille, les chevrons et les pneus sont là toute l'année.)
	if not def.get("bare", false):
		paint.lay(grid if not def.get("solo", false) else [grid[-1]], [path.line] if path.loop else [path.line, path.size() - 3])
		_dress()
	_set_gates()
	if def.get("arch", true):
		_raise_arch(path.line, "DÉPART")
	_gather(int(def.get("crowd", 0)))
	number(car, "1", Color("#f6ecd2"), Color("#2a2430"))
	phase = "grid"
	pt = 0.0
	paint.gate(gates[0] if not gates.is_empty() else -1)
	return true


## Un duel : chacun part d'où il est, au feu ; ni barrières ni public, juste une ligne au bout.
func _from_here() -> bool:
	me = path.pilot()
	me.find(car.pos2)
	var v: Vehicle = def.against
	if CarPhysics.fits(v) and v.sim == null:
		v.sim = CarPhysics.new(v)
	_toughen(car)
	_toughen(v)
	var pilot := path.pilot()
	pilot.bold = true
	pilot.find(v.pos2)
	var id: String = def.rivals[0]
	rivals.append({"id": id, "v": v, "pilot": pilot, "lane": float(DATA.RIVALS[id].lane), "done": INF, "slip": 0.0, "next_slip": g.streets.rng.randf_range(10.0, 30.0), "out": false})
	paint = RacePaint.new(path, func(q: Vector2) -> float: return g._ground_at(q))
	g.add_child(paint)
	paint.lay([], [path.size() - 3])
	_set_gates()
	paint.gate(gates[0])
	phase = "armed"
	return true


## En course, les carrosseries encaissent : on se frotte sans finir à pied.
## (Les caisses sont déjà deux fois plus solides qu'avant l'étape 42 : data/handling.gd, TOUGH.)
const TOUGH := 0.76
var _armor := {}
func _toughen(v: Vehicle) -> void:
	_armor[v] = v.armor
	v.armor *= TOUGH


## Une voiture à sa place, moteur en marche, conduite complète.
func _seat(v: Vehicle, slot: Array, pilot: RoutePilot) -> void:
	v.place(slot[0], slot[1])
	_toughen(v)
	if CarPhysics.fits(v):
		v.sim = CarPhysics.new(v)
	pilot.find(v.pos2)
	pilot.laps = -1 if path.loop and pilot.k > path.size() / 2 else 0


func _grid(count: int) -> Array:
	var out := []
	for i in count:
		var k := path.line - 3 - i * 3 if path.loop else maxi(1, path.line - 3 - i * 3)
		var side := (-1.0 if i % 2 == 0 else 1.0) if count > 1 else 0.0
		out.append([path.at(k) + path.right(k) * side * minf(1.75, path.half_at(k) - 1.2), path.way(k).angle()])
	return out


func _add_rival(id: String, slot: Array, i: int) -> void:
	var r: Dictionary = DATA.RIVALS[id]
	var v := host.side.car(r.car, r.color, slot[0], slot[1], r.name) as Vehicle
	v.driver = (Npc.LOOKS.NAMED[r.name] as Dictionary).duplicate(true)
	if r.has("tune"):
		v.set_tune((r.tune as Dictionary).duplicate())
	host.cars.append(v)
	var pilot := path.pilot()
	pilot.bold = true
	_seat(v, slot, pilot)
	number(v, str(i + 2), Color(String(r.color)).lightened(0.55), Color("#2a2430"))
	rivals.append({"id": id, "v": v, "pilot": pilot, "lane": float(r.lane), "done": INF, "slip": 0.0, "next_slip": g.streets.rng.randf_range(12.0, 40.0), "out": false})


## Les rues du parcours sont vides : ni circulation ni bus pendant la course.
func _clear_road() -> void:
	g.traffic.closed = true
	g.line.closed = true
	# Le bus de la ligne repasse au loin, comme quand on s'éloigne.
	for b: Dictionary in g.line.buses:
		if b.v != null and b.v != p.vehicle:
			g.line._vanish(b)
	for i in g.parked.slots.size():
		var q := Vector2(g.parked.slots[i][0], g.parked.slots[i][1])
		if q.distance_to(p.pos2) < 900.0 and _on_path(q, 5.2):
			if g.parked.cars.has(i):
				if is_instance_valid(g.parked.cars[i]) and g.parked.cars[i] != p.vehicle:
					g._remove_vehicle(g.parked.cars[i])
				g.parked.cars.erase(i)
			g.parked.shut[i] = true
	for d: Dictionary in g.traffic.drivers.duplicate():
		var v: Vehicle = d.v
		if v == car or v == p.vehicle or d.has("halt"):
			continue
		if _on_path(v.pos2, 16.0):
			g.traffic.drivers.erase(d)
			g._remove_vehicle(v)


## Et les passants restent sur les trottoirs : aucun ne traverse la piste tant que la course dure.
func _clear_folk() -> void:
	var near := {}
	for i in path.size():
		var c := Vector2i((path.points[i] / 12.0).floor())
		if not near.has(c):
			near[c] = []
		near[c].append(i)
	var on_track := func(q: Vector2) -> bool:
		var c := Vector2i((q / 12.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for i: int in near.get(c + Vector2i(x, y), []):
					if path.points[i].distance_to(q) < path.half_at(i) - 0.4:
						return true
		return false
	var nodes: Dictionary = g.world.nodes
	for id: String in nodes:
		var a: Vector2 = nodes[id].pos
		var cell := Vector2i((a / 12.0).floor())
		if on_track.call(a):
			# (Un carrefour de chemins en pleine piste : personne n'y attend ni n'y arrive.)
			g.npcs.barred[id] = true
		if not [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(o: Vector2i) -> bool: return near.has(cell + o)):
			continue
		for l: String in nodes[id].links:
			var b: Vector2 = nodes[l].pos
			for k in range(1, 6):
				if on_track.call(a.lerp(b, k / 6.0)):
					g.npcs.barred[id + "|" + l] = true
					g.npcs.barred[l + "|" + id] = true
					break
	# (Écran noir : ceux qui étaient en train de traverser sont déjà de l'autre côté.)
	for n: Npc in g.npcs.npcs:
		if n.state in [Npc.State.FIXED, Npc.State.KNOCKED, Npc.State.DEAD] or not nodes.has(n.target):
			continue
		if on_track.call(n.pos2) or g.npcs.barred.has(n.target):
			var aside := _way_off(n.target)
			if aside != "":
				n.pos2 = nodes[aside].pos
				n.prev = aside
				n.target = g.npcs._way_from(nodes[aside])
		elif not g.npcs.barred.has(n.prev + "|" + n.target):
			continue
		elif n.pos2.distance_to(nodes[n.prev].pos) < n.pos2.distance_to(nodes[n.target].pos):
			# (Pas encore engagé : il renonce.)
			var back := n.prev
			n.prev = n.target
			n.target = back


## Le point de chemin le plus proche hors de la piste, en suivant les chemins ("" : aucun à trente pas).
func _way_off(from: String) -> String:
	var nodes: Dictionary = g.world.nodes
	var todo: Array[String] = [from]
	var seen := {from: true}
	while not todo.is_empty() and seen.size() < 60:
		var id: String = todo.pop_front()
		if not g.npcs.barred.has(id):
			return id
		for l: String in nodes[id].links:
			if not seen.has(l):
				seen[l] = true
				todo.append(l)
	return ""


func _on_path(q: Vector2, r: float) -> bool:
	for i in range(0, path.size(), 4):
		if path.points[i].distance_squared_to(q) < r * r:
			return true
	return false


# ————————————————————————— Le décor de la course —————————————————————————

## Rues de côté fermées, panneaux dans les virages, oriflammes le long du parcours.
func _dress() -> void:
	var net: StreetNet = g.world.net
	var rural: bool = g.world.is_rural(path.at(path.size() / 2))
	for n in path.nodes:
		for i: int in net.at_node.get(n.id, []):
			var st: Dictionary = net.streets[i]
			if path.used.has(i) or st.kind in ["stairs", "rail", "circuit"]:
				continue
			var out: bool = st.a == n.id
			var width := StreetNet.half_at(st, 0.0 if out else float(st.length))
			var s: float = path.half_at(n.k) + 4.0
			if s > float(st.length) * 0.6:
				continue
			var at := net.point_at(i, s if out else float(st.length) - s)
			var dir := net.dir_at(i, s if out else float(st.length) - s)
			var side := Vector2(-dir.y, dir.x)
			var count := maxi(2, int(floor((width * 2.0 + 0.6) / (1.35 if rural else 0.95))))
			for k in count:
				var q := at + side * (k - (count - 1) / 2.0) * (width * 2.0 / count)
				if _on_path(q, path.half_at(n.k) + 0.6):
					continue
				if rural:
					_prop("bale", "rc_bale_0", q, -side.angle() + PI / 2.0)
				else:
					_prop("tyres", "rc_tyres_0", q, k * 0.7, "#e4483a" if k % 2 == 0 else "#f3ead6")
	for o in path.notes:
		if o.jump or int(o.grade) > 3 or float(o.angle) < 0.7:
			continue
		# Le panneau est au bout de la ligne droite, dehors, face à qui arrive ; des cônes tiennent la corde.
		var k: int = (int(o.k) + int(o.end)) / 2
		var way := path.way(int(o.k) - 1)
		var far := path.at(k) - path.right(k) * float(o.side) * (path.half_at(k) + 1.3)
		if not g.world.blocked(far, 0.5) and not g.world.is_sea(far):
			_prop("board", "rc_board_r" if float(o.side) > 0.0 else "rc_board_l", far, -way.angle())
		for j in [-2, 0, 2]:
			var c := path.at(k + j) + path.right(k + j) * float(o.side) * (path.half_at(k + j) - 0.25)
			_prop("cone", "rc_cone_0", c, j * 1.0)


func _prop(kind: String, model: String, at: Vector2, ry: float, tint := "") -> void:
	var it: Dictionary = g.street._add(kind, model, at, ry, -1, tint)
	it.race = true
	_props.append(it)
	g.street.version += 1
	g.street._shapes_near = Vector2(INF, INF)


## Une porte tous les cent mètres environ : deux oriflammes au bord de la route.
func _set_gates() -> void:
	gates = []
	var step := 48
	var n := path.size()
	var k := path.line + step
	var last := n - 24 if path.loop else n - 26
	while k < last:
		# Pas au milieu d'un virage.
		var best := k
		for j in range(-8, 9):
			if absf(path.bend_at(k + j)) < absf(path.bend_at(best)) - 0.004:
				best = k + j
		gates.append(best)
		k = best + step
	for i in gates.size():
		for s: float in [-1.0, 1.0] if not def.has("against") and not def.get("bare", false) else []:
			var q := path.at(gates[i]) + path.right(gates[i]) * s * (path.half_at(gates[i]) + 0.7)
			if not g.world.blocked(q, 0.35) and not g.world.is_sea(q):
				_prop("totem", "rc_totem_0", q, -path.way(gates[i]).angle() + (PI / 2.0 if s > 0.0 else -PI / 2.0), "#e4483a" if i % 2 == 0 else "#e9b45a")
	gates.append(n - 1 if path.loop else n - 3)


func _raise_arch(k: int, text: String) -> void:
	arch = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = host.side.mesh("rc_arch_0", {"paint": Color("#e4483a")})
	mi.material_override = g._decor.decor_material()
	arch.add_child(mi)
	for s: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 120
		l.pixel_size = 0.0092
		l.outline_size = 0
		l.modulate = Color("#f6ecd2")
		l.position = Vector3(0.7 * s, 4.7, 0)
		l.rotation.y = PI / 2.0 * s
		arch.add_child(l)
	var way := path.way(k)
	if absf(way.x) > 0.75:
		# Rue d'est en ouest : l'arche se voit de profil, le mot est couché sur le dessus, le haut des lettres vers le nord.
		var top := Label3D.new()
		top.text = text
		top.font_size = 120
		top.pixel_size = 0.0078
		top.outline_size = 0
		top.modulate = Color("#f6ecd2")
		top.position = Vector3(0, 5.4, 0)
		top.rotation = Vector3(-PI / 2.0, 0, -PI / 2.0 if way.y < 0.0 or absf(way.y) < 0.2 and way.x > 0.0 else PI / 2.0)
		arch.add_child(top)
	g.add_child(arch)
	var c := path.at(k)
	arch.position = Vector3(c.x, g._ground_at(c), c.y)
	arch.rotation.y = -way.angle()
	arch.scale = Vector3(1, 1, (path.half_at(k) * 2.0 + 2.6) / 10.0)
	arch.set_meta("at", c)


## Le numéro sur le toit, lisible d'en haut.
func number(v: Vehicle, text: String, back: Color, ink: Color) -> void:
	var node := Node3D.new()
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.46
	cyl.bottom_radius = 0.5
	cyl.height = 0.03
	cyl.radial_segments = 24
	disc.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = back
	m.roughness = 0.6
	disc.material_override = m
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc)
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.0072
	l.outline_size = 0
	l.modulate = ink
	l.position.y = 0.022
	l.rotation = Vector3(-PI / 2.0, 0, -PI / 2.0)
	node.add_child(l)
	node.set_meta("car", v)
	v.model.add_child(node)
	# Sur le toit ; une décapotable le porte sur le capot.
	var roof := float(v.model._rig.get("roof", 1.4))
	node.position = Vector3(-0.12, roof + 0.012, 0) if roof > 0.1 else Vector3(float(v.spec.length) * 0.33, 0.93, 0)
	_numbers.append(node)


## Le public, des deux côtés de la ligne.
func _gather(count: int) -> void:
	var tries := 0
	while _crowd.size() < count and tries < count * 4:
		var k := path.line - 12 + (tries * 5) % 27
		var s := 1.0 if tries % 2 == 0 else -1.0
		var q := path.at(k) + path.right(k) * s * (path.half_at(k) + 1.5 + (tries % 3) * 0.75)
		tries += 1
		if g.world.blocked(q, 0.4) or g.world.is_sea(q) or _crowd.any(func(o: Npc) -> bool: return o.pos2.distance_to(q) < 1.0):
			continue
		var n := host.actor(q, host.look(), "Spectateur", (-path.right(k) * s).angle())
		n.set_meta("cheer", ["cheer", "clap", "hail", "cheer"][_crowd.size() % 4])
		n.set_meta("calls", g.streets.rng.randf_range(0.0, 6.0))
		_crowd.append(n)


# ————————————————————————— Courir —————————————————————————

## Le jeu demande qui conduit la voiture du joueur : {} : lui.
func drives(v: Vehicle, stick: float) -> Dictionary:
	if v != car:
		return {}
	if phase in ["grid", "count", "armed"]:
		# Le pied s'impatiente : c'est noté pour le départ, la voiture ne bouge pas.
		var on := stick > 0.4 or Controls.throttle() > 0.4
		if on and not _gassing:
			_gas_at = pt
		if not on:
			_gas_at = -INF
		_gassing = on
		return {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	if phase == "run" and _slow > 0.0:
		return {"throttle": 0.3, "steer": 0.0, "handbrake": false}
	if phase == "done":
		# Il lève le pied et se laisse glisser jusqu'à l'arrêt.
		var c := me.think(1.0 / 60.0, car, [])
		c.throttle = clampf((maxf(0.0, 9.0 - pt * 4.5) - car.speed) * 0.5, -0.6, 0.4)
		c.handbrake = pt > 2.4 and car.speed < 1.0
		return c
	return {}


func physics(delta: float) -> void:
	pt += delta
	shout[2] = maxf(0.0, float(shout[2]) - delta)
	for n in _crowd:
		_cheer(n, delta)
	match phase:
		"armed":
			if fmod(pt, 0.22) < 1.0 / 60.0:
				_fumes(rivals[0].v)
			if (def.go as Callable).call():
				_start()
		"grid":
			_wait(delta)
			if pt > 0.7 and pt - delta <= 0.7 and not rivals.is_empty():
				var r: Dictionary = rivals[g.streets.rng.randi() % rivals.size()]
				var lines: Array = DATA.RIVALS[r.id].grid
				r.v.say(lines[g.streets.rng.randi() % lines.size()], 2.6)
			if starter and pt > 0.5 and starter.model.hands().work == "":
				starter.model.hands().work = "flag"
			if pt > 2.4:
				go("count")
		"count":
			_wait(delta)
			var beat := int(floor(pt / DATA.BEAT))
			if beat != _beat - 1 and beat < 3:
				_beat = beat + 1
				say_big(["3", "2", "1"][beat], Color("#f6ecd2"), DATA.BEAT * 0.9)
				g.sound.play("race_beep", -3.0)
			if pt >= DATA.BEAT * 3.0:
				_start()
		"run", "done":
			_race(delta)
	for r in rivals:
		_drive(r, delta)


func go(next: String) -> void:
	phase = next
	if next != "count":
		pt = 0.0
	else:
		# (L'appui pris pendant la grille compte depuis son début.)
		_gas_at = _gas_at - pt if _gas_at > -INF else -INF
		pt = 0.0
		_beat = 0


## Sur la grille : tout le monde tient au frein, les pots fument, les caisses tremblent.
func _wait(_delta: float) -> void:
	car.place(_slot[0], _slot[1])
	if car.sim:
		car.sim.vel = Vector2.ZERO
		car.sim.rpm = 0.85 if _gassing else 0.12
	for r in rivals:
		r.v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	if fmod(pt, 0.22) < 1.0 / 60.0:
		for v: Vehicle in [car] + rivals.map(func(r: Dictionary) -> Vehicle: return r.v):
			if v != car or _gassing:
				_fumes(v)


func _fumes(v: Vehicle) -> void:
	var tail := v.pos2 - v.forward * float(v.spec.length) * 0.5
	g.effects.tyre_cloud(tail, g._ground_at(tail), Color(0.86, 0.84, 0.82, 0.5), 0.35, -v.forward * 1.5)


func _start() -> void:
	say_big("PARTEZ !", Color("#ffcf5a"), 0.9)
	g.sound.play("race_go", -1.0)
	if starter:
		starter.model.hands().work = ""
		starter.model.hands().begin("flagdrop")
	var lead := _gas_at - pt
	phase = "run"
	pt = 0.0
	time = 0.0
	_lap_from = 0.0
	if _gas_at == -INF:
		_gas_at = INF
	elif lead < DATA.EARLY:
		_slow = 0.75
		say_big("Trop tôt : ça patine !", Color("#ea7a2d"), 1.2)
		for s: float in [1.0, -1.0]:
			var w := car.pos2 - car.forward * 1.3 + Vector2(-car.forward.y, car.forward.x) * s * 0.7
			g.effects.tyre_cloud(w, g._ground_at(w), Color(0.95, 0.95, 0.95, 0.8), 1.3, -car.forward * 3.0)
		g.sound.play("tire_skid", -4.0)
	elif lead >= DATA.PERFECT[0]:
		_launch()


func _launch() -> void:
	if car.sim:
		car.sim.vel += car.forward * DATA.BOOST
	else:
		car.speed += DATA.BOOST
	say_big("Départ canon !", Color("#ffcf5a"), 1.0)
	g.effects.exhaust(Vector3(car.pos2.x, g._ground_at(car.pos2) + 0.35, car.pos2.y) - Vector3(car.forward.x, 0, car.forward.y) * float(car.spec.length) * 0.5,
		-Vector3(car.forward.x, 0, car.forward.y), true)
	g.sound.play("backfire", -2.0)


func _race(delta: float) -> void:
	time += delta if phase == "run" else 0.0
	_slow = maxf(0.0, _slow - delta)
	# Appuyé juste après le top : c'est encore un départ canon.
	if phase == "run" and _gas_at == INF:
		if pt > DATA.PERFECT[1]:
			_gas_at = 0.0
		elif Controls.throttle() > 0.4 or Controls.move().length() > 0.4:
			_gas_at = 0.0
			_launch()
	if phase == "run":
		_follow(delta)
	_rank()
	_arch(delta)
	if phase == "done" and result.is_empty() == false and on_end.is_valid() and pt > 2.6 and absf(car.speed) < 0.6:
		var f := on_end
		on_end = Callable()
		f.call(result)


func _follow(delta: float) -> void:
	if not is_instance_valid(car) or p.driven != car or car.wrecked or not p.alive:
		end({"out": true, "why": "Ta voiture n'ira pas plus loin." if is_instance_valid(car) and car.wrecked else "Tu as quitté la course."})
		return
	var was_laps := me.laps
	var here := path.at(me.k)
	var gap := car.pos2.distance_to(here)
	var lim := path.half_at(me.k) + DATA.OFF
	if gap < lim + 6.0:
		me.advance(car.pos2)
	# Sorti large ou coupé un peu : on reprend au plus près, sans laisser gagner plus de trente mètres.
	elif gap < 60.0:
		for j in range(-10, 16):
			if path.at(me.k + j).distance_to(car.pos2) < path.half_at(me.k + j) + 2.0 and (path.loop or me.k + j < path.size() - 2) and j != 0:
				me.k = posmod(me.k + j, path.size()) if path.loop else clampi(me.k + j, 0, path.size() - 2)
				break
	var off := car.pos2.distance_to(path.at(me.k)) > lim
	_off = _off + delta if off else 0.0
	if def.has("limit") and time > float(def.limit):
		end({"out": true, "why": "Trop tard : le café est froid."})
		return
	if _off > 14.0:
		end({"out": true, "why": "Tu as quitté le parcours."})
		return
	_still = _still + delta if absf(car.speed) < 0.8 or car.overturned else 0.0
	var way := path.way(me.k)
	_wrong = _wrong + delta if car.speed > 3.0 and car.forward.dot(way) < -0.35 else 0.0
	if _wrong > 1.2:
		say_big("Demi-tour !", Color("#e2512f"), 0.3)
	if def.get("notes", false):
		_read_notes()
	# Portes et tours.
	var pos := me.laps * path.size() + me.k
	if _gate < gates.size():
		var need := maxi(0, _laps_seen) * path.size() + gates[_gate]
		if pos >= need:
			_gate += 1
			paint.passed()
			if _gate < gates.size():
				g.sound.play("race_gate", -10.0)
				paint.gate(gates[_gate])
	if path.loop and me.laps != was_laps and me.laps > _laps_seen:
		_laps_seen = me.laps
		_gate = 0
		paint.gate(gates[0])
		var lap := time - _lap_from
		_lap_from = time
		if lap < best_lap:
			best_lap = lap
		if me.laps >= int(def.get("laps", 1)):
			_finish()
		elif me.laps > 0:
			var left: int = int(def.laps) - me.laps
			say_big("Dernier tour !" if left == 1 else "Tour %d" % (me.laps + 1), Color("#ffcf5a"), 1.4)
			g.sound.play("race_lap", -4.0)
			if left == 1 and starter:
				host.hold_in(starter.model, "m_checker_0")
	elif not path.loop and me.k >= path.size() - 4:
		_finish()
	# Les cônes et les panneaux renversés coûtent cher dans une spéciale.
	if def.get("cones", false):
		for it in _props:
			if it.state != "up" and not it.get("counted", false) and it.kind in ["cone", "totem", "board"]:
				it.counted = true
				if (it.pos as Vector2).distance_to(car.pos2) < 9.0:
					faults += DATA.FAULT
					say_big("+%d s" % int(DATA.FAULT), Color("#e2512f"), 0.7)


## Le copilote annonce le virage qui vient, assez tôt pour freiner.
var _told := -1
func _read_notes() -> void:
	var a := path.ahead(me.k, 18.0 + absf(car.speed) * 2.4)
	if a.is_empty() or a.far <= 0.0 or int(a.note.k) == _told:
		return
	_told = int(a.note.k)
	car.say(String(a.note.text) + (" !" if int(a.note.grade) < 3 else "."), 1.5)


func _finish() -> void:
	faults = snappedf(faults, 0.1)
	var ahead := rivals.filter(func(r: Dictionary) -> bool: return r.done < INF).size()
	place = ahead + 1
	paint.gate(-1)
	say_big(["", "Premier !", "Deuxième", "Troisième"][place] if place < 4 and not rivals.is_empty() else ("Arrivée !" if rivals.is_empty() else "%de" % place), Color("#ffcf5a"), 2.2)
	g.sound.play("race_win" if place == 1 else "race_lap", -2.0)
	g.effects.confetti(path.at(path.line if path.loop else path.size() - 3), g._ground_at(car.pos2), path.half_at(0) + 1.0)
	end({"out": false, "place": place, "time": time + faults, "raw": time, "faults": faults, "best_lap": best_lap if path.loop else time})
	if starter:
		starter.model.hands().work = "checker"


func end(r: Dictionary) -> void:
	if phase == "done":
		return
	result = r
	phase = "done"
	pt = 0.0
	if r.get("out", false) and on_end.is_valid():
		var f := on_end
		on_end = Callable()
		f.call(r)


# ————————————————————————— Les adversaires —————————————————————————

func progress_of(pilot: RoutePilot) -> float:
	return (pilot.laps * path.size() + pilot.k) * RacePath.STEP


func _drive(r: Dictionary, delta: float) -> void:
	var v: Vehicle = r.v
	if not is_instance_valid(v) or phase in ["grid", "count", "armed"]:
		return
	var pilot: RoutePilot = r.pilot
	if v.wrecked or v == p.vehicle:
		r.out = true
		return
	var spec: Dictionary = DATA.RIVALS[r.id]
	var hard: float = [0.0, 0.92, 0.97, 1.0, 1.04][clampi(int(def.get("level", 2)), 1, 4)]
	# Un élastique discret : personne ne s'envole, personne ne s'endort.
	var gap := clampf((progress_of(me) - progress_of(pilot)) / DATA.LEASH, -1.0, 1.0) if phase == "run" else 0.0
	var grip: float = float(v.sim.h.grip) if v.sim else 20.0
	if g.weather.wet > 0.4 and v.sim:
		grip *= lerpf(1.0, float(v.sim.h.wet), g.weather.wet)
	pilot.nerve = grip * float(spec.nerve) * hard * (1.0 + DATA.BAND[0] * gap)
	pilot.cruise = float(v.spec.max_speed) * float(spec.pace) * hard * (1.0 + DATA.BAND[1] * gap)
	pilot.brakes = 9.0
	# De temps en temps, il freine trop tard et élargit.
	r.next_slip -= delta
	if r.next_slip <= 0.0:
		r.next_slip = 60.0 / maxf(0.1, float(spec.slip)) * g.streets.rng.randf_range(0.6, 1.4)
		r.slip = 1.3
	if r.slip > 0.0:
		r.slip -= delta
		pilot.nerve *= 1.7
	# La corde dans les virages, sa ligne dans les lignes droites.
	var b := path.bend_at(pilot.k + 5 + int(absf(v.speed) * 0.25))
	var room := maxf(0.0, path.half_at(pilot.k + 4) - float(v.spec.width) * 0.5 - 0.35)
	var want := clampf(signf(b) * smoothstep(0.02, 0.07, absf(b)) + float(r.lane) * 0.55 * (1.0 - smoothstep(0.02, 0.07, absf(b))), -1.0, 1.0) * minf(room, 2.4)
	pilot.aside = move_toward(pilot.aside, want, delta * 3.0)
	if r.done < INF:
		# Il a fini : il roule encore un peu, puis se range.
		pilot.cruise = maxf(0.0, 10.0 - (time + (pt if phase == "done" else 0.0) - float(r.done)) * 2.2)
		pilot.aside = move_toward(pilot.aside, minf(room, 2.6), delta * 2.0)
		if pilot.cruise < 0.5:
			v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
			return
	v.ai_controls = pilot.think(delta, v, RoutePilot.around(v, g.vehicles, [], p))
	if v.overturned and not v.seen:
		v.place(path.at(pilot.k), path.way(pilot.k).angle())
	if r.done == INF and (path.loop and pilot.laps >= int(def.get("laps", 1)) or not path.loop and pilot.k >= path.size() - 4):
		r.done = time + (pt if phase == "done" else 0.0)


func _rank() -> void:
	if phase != "run":
		return
	var mine := progress_of(me)
	var ahead := 0
	for r in rivals:
		if r.done < INF or not r.out and progress_of(r.pilot) > mine:
			ahead += 1
	if ahead + 1 != place and time > 2.0:
		if ahead + 1 < place:
			g.sound.play("race_gate", -6.0)
	place = ahead + 1


# ————————————————————————— Le public et l'arche —————————————————————————

func _cheer(n: Npc, delta: float) -> void:
	if not host.calm(n):
		return
	host.still(n, delta)
	var near := INF
	var at := path.at(path.line)
	for v in [car] + rivals.map(func(r: Dictionary) -> Vehicle: return r.v):
		if is_instance_valid(v) and v.pos2.distance_to(n.pos2) < near and (absf(v.speed) > 2.0 or phase in ["grid", "count"]):
			near = v.pos2.distance_to(n.pos2)
			at = v.pos2
	host.face(n, at, delta, 5.0)
	var hot := phase == "count" or phase == "run" and near < 30.0 or phase == "done" and pt < 9.0
	n.model.hands().work = String(n.get_meta("cheer")) if hot else ""
	if hot and n.seen:
		var c: float = float(n.get_meta("calls")) - delta
		if c < 0.0:
			c = g.streets.rng.randf_range(4.0, 11.0)
			n.say(["Allez !", "Plus vite !", "Ouaiiis !", "Vas-y !", "Il arrive !", "Oh là là !"][g.streets.rng.randi() % 6], 1.2, true)
		n.set_meta("calls", c)


## L'arche gonflable se balance quand on passe dessous à toute allure.
func _arch(delta: float) -> void:
	if arch == null:
		return
	if car.pos2.distance_to(arch.get_meta("at")) < 3.0 and absf(car.speed) > 6.0:
		_arch_sway.y += absf(car.speed) * 0.05 * delta * 20.0
	_arch_sway.y += (-_arch_sway.x * 30.0 - _arch_sway.y * 2.2) * delta
	_arch_sway.x = clampf(_arch_sway.x + _arch_sway.y * delta, -0.2, 0.2)
	arch.rotation.z = -_arch_sway.x + 0.012 * sin(g._time * 1.7)


# ————————————————————————— Remettre en piste, ranger —————————————————————————

var _again := 0
var _last_back := -99


## Coincé, renversé ou perdu : on peut se faire remettre en piste.
func lost() -> bool:
	return phase == "run" and time > 3.0 and (_off > DATA.OFF_WAIT or _still > 1.4)


func put_back() -> void:
	# Remis deux fois au même endroit : on recule davantage, quelque chose y gêne.
	_again = _again + 1 if absi(me.k - _last_back) < 8 else 0
	_last_back = me.k
	var k := me.k - _again * 5
	if not path.loop:
		k = maxi(k, 1)
	for j in 14:
		if not g.vehicles.any(func(v: Vehicle) -> bool: return v != car and v.pos2.distance_to(path.at(k)) < 4.5):
			break
		k = k - 2 if path.loop else maxi(1, k - 2)
	car.upright()
	car.place(path.at(k), path.way(k).angle())
	if car.sim:
		car.sim = CarPhysics.new(car)
	me.k = posmod(k, path.size()) if path.loop else k
	_off = 0.0
	_still = 0.0
	_wrong = 0.0
	if def.get("cones", false):
		faults += DATA.RESET


## Ce que montre le panneau de course.
func info() -> Dictionary:
	var list := []
	var mine := progress_of(me)
	for r in rivals:
		if is_instance_valid(r.v):
			list.append({"name": String(DATA.RIVALS[r.id].name).get_slice(" ", 0) if not String(DATA.RIVALS[r.id].name).begins_with("La ") and not String(DATA.RIVALS[r.id].name).begins_with("Les ") and not String(DATA.RIVALS[r.id].name).begins_with("Prof") else String(DATA.RIVALS[r.id].name).get_slice(" ", 1),
				"color": Color(String(DATA.RIVALS[r.id].color)), "s": progress_of(r.pilot) if r.done == INF else 1e6 - float(r.done), "out": r.out})
	list.append({"name": "Toi", "color": Color("#f6ecd2"), "s": mine if phase != "done" else 1e6 - time, "me": true, "out": false})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.s > b.s)
	for e in list:
		e.gap = (e.s - mine) / maxf(6.0, absf(car.speed)) if phase == "run" and e.s < 9e5 else 0.0
	# (Sur la grille, la place est celle du tableau : personne n'a encore bougé.)
	var rank := place
	if phase not in ["run", "done"]:
		rank = 1 + list.find_custom(func(e: Dictionary) -> bool: return e.has("me"))
	return {"phase": phase, "place": rank, "count": rivals.size() + 1, "lap": clampi(me.laps + 1, 1, int(def.get("laps", 1))), "laps": int(def.get("laps", 1)) if path.loop else 0,
		"time": time, "faults": faults, "list": list, "note": path.ahead(me.k) if phase in ["run", "count"] else {}, "shout": shout, "left": (path.size() - me.k) * RacePath.STEP,
		"title": String(def.get("title", "")), "limit": float(def.get("limit", 0.0))}


## Démonte tout. Ce qui se voit encore reste jusqu'à ce qu'il quitte l'écran (RaceSide.leave).
func close(leave: Callable) -> void:
	for it in _props:
		leave.call({"prop": it, "at": it.pos})
	_props = []
	for n in _numbers:
		if is_instance_valid(n):
			leave.call({"node": n, "at": null, "car": n.get_meta("car")})
	_numbers = []
	if paint:
		leave.call({"node": paint, "at": path.at(path.line), "wide": true})
	if arch:
		leave.call({"node": arch, "at": arch.get_meta("at")})
	arch = null
	# Les places restent vides jusqu'à ce qu'il s'éloigne : aucune voiture ne se gare d'un coup sous ses yeux.
	for i in g.parked.shut:
		g.parked.emptied[i] = true
	g.parked.shut.clear()
	for v in _armor:
		if is_instance_valid(v):
			v.armor = _armor[v]
	g.police.behind = Vector2.ZERO
	g.npcs.barred.clear()
	g.traffic.closed = false
	g.line.closed = false
