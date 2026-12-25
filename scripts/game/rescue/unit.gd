class_name RescueUnit
extends StreetScene
## Un véhicule de secours et son équipage (étape 41, lot C) : il part de loin, hors de vue, arrive par les rues, s'arrête
## près du but ; l'équipage descend par les portières, travaille, remonte et repart. Ce qu'ils font sur place est dans
## fire.gd, medic.gd et tow.gd ; qui appelle qui, dans RescueSide ; les réglages, dans data/rescue.gd.

const R := preload("res://data/rescue.gd")

var rescue: Object
var kind := ""
var unit := {}
var v: Vehicle
var pilot := RoutePilot.new()
var target := Vector2.ZERO
## [{npc, seat, move (Passenger), look}]
var crew: Array[Dictionary] = []
var _slow := 0.0
## Le moins qu'il lui soit resté à faire (m), et depuis combien de temps il ne gagne plus rien (s).
var _least := INF
var _held := 0.0
var _out := Vector2.INF
## Combien de temps ils ont été dérangés (frappés, en fuite) : trop longtemps, ils laissent tomber.
var _upset := 0.0
## Là où ils ont renoncé (vide : mission accomplie).
var gave_up := ""


## Part vers where. Faux : aucune rue ne convient.
func send(what: String, where: Vector2) -> bool:
	kind = what
	id = "rescue_" + what
	unit = R.UNITS[what]
	target = where
	at = where
	var path := _path_to(where)
	if path.size() < 2:
		return false
	var from: Vector2 = path[0]
	v = side.car(unit.style, String(preload("res://data/vehicles.gd").spec(unit.style).color), from, ((path[1] as Vector2) - from).angle(), unit.label)
	v.kind = "rescue"
	cars.append(v)
	var looks: Array = R.LOOKS[what]
	v.driver = (looks[0] as Dictionary).duplicate(true)
	if looks.size() > 1:
		v.passenger = (looks[1] as Dictionary).duplicate(true)
	pilot.set_path(path)
	pilot.cruise = unit.cruise
	pilot.nerve = 5.5
	pilot.brakes = 6.0
	pilot.aside = 1.3
	pilot.bold = true
	v.speed = 8.0
	v.siren = unit.siren != ""
	go("drive")
	return true


## Un trajet depuis une rue hors de vue : le départ le plus proche du but qui soit assez loin du joueur.
func _path_to(where: Vector2) -> Array:
	var roads: RoadGraph = g.police.roads
	var list := []
	for e: Array in roads.edges:
		var a: Vector2 = roads.nodes[e[0]].pos
		var b: Vector2 = roads.nodes[e[1]].pos
		var c := a.lerp(b, 0.5)
		var d := c.distance_to(p.pos2)
		if d < R.FROM[0] or d > R.FROM[1] or ViewFrame.shows(c) or g.world.blocked(c, 1.4):
			continue
		if g.vehicles.any(func(o: Vehicle) -> bool: return o.pos2.distance_squared_to(c) < 100.0):
			continue
		list.append([c.distance_to(where) + rng.randf() * 25.0, c])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var best := []
	var least := INF
	for l: Array in list.slice(0, 9):
		var path: Array = [l[1]]
		path.append_array(roads.route(l[1], where))
		var length := 0.0
		for i in range(1, path.size()):
			length += (path[i] as Vector2).distance_to(path[i - 1])
		if length > 320.0 or length < 30.0 or (path[-1] as Vector2).distance_to(where) > R.ROAD_REACH:
			continue
		var cost := length + _tight(path) * 60.0
		if cost < least:
			least = cost
			best = path
	return best


## Combien de fois ça coince sur ce trajet : une rue plus étroite que le camion, une voiture garée en plein passage.
func _tight(path: Array) -> float:
	var wide: float = float(preload("res://data/vehicles.gd").spec(unit.style).width) / 2.0
	var sum := 0.0
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var way := (b - a).normalized()
		var k := 0.0
		while k < a.distance_to(b):
			var q := a + way * k + way.orthogonal() * -1.0
			k += 3.0
			if g.world.blocked(q + way.orthogonal() * wide, 0.25) or g.world.blocked(q - way.orthogonal() * wide, 0.25):
				sum += 1.0
			for o: Vehicle in g.vehicles:
				if absf(o.speed) < 0.3 and o.pos2.distance_squared_to(q) < pow(wide + 1.0, 2.0) and o.pos2.distance_to(target) > 8.0:
					sum += 1.0
	return sum


## Un petit geste des mains, puis ce qui en découle ; hors de l'écran, personne n'anime : l'effet arrive tout de suite.
func act(n: Npc, id_: String, where: Vector3, then: Callable) -> void:
	if n.seen:
		n.model.hands().begin(id_, where, then)
	else:
		then.call()


## Le bruit de sa sirène (vide : pas de sirène, ou coupée une fois sur place).
func wail() -> String:
	return String(unit.siren) if v != null and is_instance_valid(v) and v.siren and phase in ["drive", "leave"] else ""


func run(delta: float) -> void:
	t += delta
	pt += delta
	if not is_instance_valid(v) or v.wrecked or v.burning:
		abort("")
		return
	if v == p.vehicle:
		abort(line_of("stolen"))
		return
	for n in people:
		if is_instance_valid(n):
			hold(n)
	match phase:
		"drive":
			_drive(delta)
		"stop":
			v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
			if absf(v.speed) < 0.3 or pt > 3.0:
				_climb_down()
		"out":
			if _moved(delta):
				go("work")
				arrived()
		"work":
			if _fine(delta):
				work(delta)
		"back":
			_climb_up(delta)
		"leave":
			_leave(delta)


func _drive(delta: float) -> void:
	var left := pilot.left()
	var short: float = unit.short
	var here := v.pos2.distance_to(target)
	_slow = _slow + delta if absf(v.speed) < 0.8 else maxf(0.0, _slow - delta)
	if left < _least - 3.0:
		_least = left
		_held = 0.0
	else:
		_held += delta
	if pilot.arrived or left < short + absf(v.speed) * 0.5 or (_slow > 4.0 and here < 24.0) or (maxf(_slow, _held) > 12.0 and here < 45.0):
		go("stop")
		return
	if _held > 7.0 and _squeeze():
		_held = 0.0
		return
	if _slow > 16.0 or _held > 22.0 or t > 75.0:
		# Bouchon ou route coupée : personne ne viendra.
		abort("")
		return
	if kind in ["convoy", "medic"] and left < 24.0:
		# Il se range le long du trottoir : on peut encore passer à côté.
		pilot.aside = lerpf(1.3, _curb(), clampf(1.0 - (left - short) / 18.0, 0.0, 1.0))
	v.ai_controls = pilot.think(delta, v, _others())


## Une voiture o prend-elle de la place là où l'on se mettrait (en q, dans ce sens) ?
func _overlaps(o: Vehicle, q: Vector2, way: float) -> bool:
	var rel := (o.pos2 - q).rotated(-way)
	var tilt := absf(sin(o.heading - way))
	var long := lerpf(float(o.spec.length), float(o.spec.width), tilt)
	var wide := lerpf(float(o.spec.width), float(o.spec.length), tilt)
	return absf(rel.x) < (float(v.spec.length) + long) / 2.0 + 0.6 and absf(rel.y) < (float(v.spec.width) + wide) / 2.0 + 0.1


## Coincé dans une rue trop étroite, loin des yeux du joueur : il reprend sa route au premier endroit libre devant lui.
func _squeeze() -> bool:
	if ViewFrame.shows(v.pos2) or v.pos2.distance_to(p.pos2) < 34.0:
		return false
	for i in range(3, 16):
		var spot := pilot.place_at(pilot.k + i)
		var q: Vector2 = spot[0]
		if pilot.k + i >= pilot.path.size() - 2 or ViewFrame.shows(q) or q.distance_to(p.pos2) < 34.0:
			return false
		if g.world.blocked(q, float(v.spec.width) / 2.0) or g.vehicles.any(func(o: Vehicle) -> bool: return o != v and _overlaps(o, q, spot[1])):
			continue
		v.place(q, spot[1])
		v.speed = 3.0
		pilot.find(q)
		return true
	return false


## Écart à l'axe de la rue quand on est rangé contre le trottoir de droite.
func _curb() -> float:
	var n: Dictionary = g.world.net.nearest(v.pos2)
	if n.is_empty():
		return 1.3
	return clampf(g.world.net.half_at(g.world.net.streets[n.street], n.s) - float(v.spec.width) / 2.0 - 0.3, 1.3, 4.5)


## Ce que le conducteur doit éviter.
func _others() -> Array:
	return RoutePilot.around(v, g.vehicles, g.npcs.npcs, p)


func _climb_down() -> void:
	v.speed = 0.0
	v.ai_controls = {}
	for i in R.LOOKS[kind].size():
		var m := Passenger.new(g)
		m.car = v
		var n := m.get_out(String(unit.names[i]), i)
		n.walk_speed = 2.4
		n.set_meta("rescue", true)
		people.append(n)
		n.set_meta("roadside", true)
		crew.append({"npc": n, "seat": i, "move": m})
	go("out")
	say(crew[0].npc, line_of(kind + "_out"), 2.6, false)


func _moved(delta: float) -> bool:
	var all := true
	for c in crew:
		var m: Passenger = c.move
		if not m.done():
			m.step(delta)
			all = false
	return all


## Tout l'équipage est en état de travailler. Dérangé, il attend que ça se calme ; trop longtemps, il s'en va.
func _fine(delta: float) -> bool:
	for c in crew:
		if not calm(c.npc):
			_upset += delta
			if _upset > 14.0 or not is_instance_valid(c.npc) or not (c.npc as Npc).alive:
				abort("")
			return false
	return true


## Sur place : à redéfinir. work() appelle done() quand tout est fait.
func arrived() -> void:
	pass


func work(_delta: float) -> void:
	done()


func done() -> void:
	for c in crew:
		var n: Npc = c.npc
		n.model.hands().work = ""
		(c.move as Passenger).get_in(n, v, c.seat)
	go("back")


func _climb_up(delta: float) -> void:
	var all := true
	for c in crew:
		var m: Passenger = c.move
		if not m.done():
			m.step(delta)
			all = false
		elif m.phase == "lost":
			abort("")
			return
	if all:
		people.clear()
		crew.clear()
		_set_off()
	elif pt > 25.0:
		abort("")


## Demi-tour interdit : il repart devant lui, vers une rue lointaine.
func _set_off() -> void:
	var roads: RoadGraph = g.police.roads
	var best := []
	var top := -INF
	for id_: String in roads.nodes:
		var q: Vector2 = roads.nodes[id_].pos
		var d := q.distance_to(v.pos2)
		if d < 90.0 or d > 210.0:
			continue
		var score := (q - v.pos2).normalized().dot(v.forward) * 40.0 + rng.randf() * 12.0 - absf(d - 130.0) * 0.1
		if score > top:
			top = score
			best = [q]
	if best.is_empty():
		over = true
		return
	var path: Array = [v.pos2]
	for q: Vector2 in roads.route(v.pos2 + v.forward * 8.0, best[0]):
		path.append(q)
	pilot = RoutePilot.new()
	pilot.set_path(path)
	pilot.cruise = 11.0
	pilot.aside = 1.6
	pilot.bold = true
	_slow = 0.0
	_least = INF
	_held = 0.0
	go("leave")


func _leave(delta: float) -> void:
	v.ai_controls = pilot.think(delta, v, _others())
	_slow = _slow + delta if absf(v.speed) < 0.6 else 0.0
	# Pris dans un bouchon, il avance et recule sans rien gagner : hors de la vue, on ne l'attend pas.
	if pilot.left() < _least - 3.0:
		_least = pilot.left()
		_held = 0.0
	else:
		_held += delta
	if not ViewFrame.shows(v.pos2) and (v.pos2.distance_to(p.pos2) > 62.0 or pilot.arrived or _slow > 8.0 or _held > 9.0):
		over = true


func line_of(key: String) -> String:
	var l: Array = R.SAY[key]
	return l[rng.randi() % l.size()]


## Ils laissent tomber : l'équipage à pied devient des passants, le véhicule reste là.
func abort(text: String) -> void:
	if over:
		return
	gave_up = phase
	if text != "" and not crew.is_empty() and is_instance_valid(crew[0].npc):
		say(crew[0].npc, text, 3.0)
	over = true


## Range tout (appelé par RescueSide quand over).
func clean() -> void:
	gone()
	for n in people.duplicate():
		if not is_instance_valid(n):
			continue
		n.collision_layer = Npc.LAYER
		n.collision_mask = 1 | Vehicle.LAYER
		if n.alive and ViewFrame.shows(n.pos2):
			release(n)
		elif n.alive:
			g.npcs.remove(n)
	if v != null and is_instance_valid(v):
		v.siren = false
		v.passenger = {}
		v.driver = {}
		v.ai_controls = {}
		if v == p.vehicle or ViewFrame.shows(v.pos2):
			v.kind = "extra"
		else:
			g._remove_vehicle(v)
	for o in things:
		if is_instance_valid(o):
			o.queue_free()


func draw(delta: float) -> void:
	for c in crew:
		(c.move as Passenger).draw()
	show(delta)


## Après la mise en place des figurines : tuyau, civière, câble (à redéfinir).
func show(_delta: float) -> void:
	pass
