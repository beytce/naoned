class_name BusLine
extends RefCounted
## La ligne de bus (étape 22) : plusieurs bus font le tour de la ville dans chaque sens, tout le temps.
## Loin du joueur, un bus n'est qu'une position sur sa boucle qui avance d'arrêt en arrêt ; près de lui,
## c'est un vrai véhicule conduit par la circulation (Traffic), avec ses passagers assis. À l'arrêt, les
## portes coulissent, des passagers descendent, ceux qui attendaient montent.
## Logique seule : l'affichage lit Vehicle.riders et Vehicle.service_door.

## Bus par sens, vitesse moyenne loin du joueur (m/s) et temps d'arrêt loin de lui (s).
const PER_WAY := 4
const SPEED := 6.5
const HOLD := 8.0
## Un bus devient un vrai véhicule entre HIDDEN et NEAR du joueur, et ne l'est plus au-delà de AWAY (m).
const NEAR := 112.0
const HIDDEN := 45.0
const AWAY := 150.0
## Loin du joueur, un bus ne rattrape pas celui de devant (m).
const SPACING := 110.0
## À l'arrêt : temps minimal et maximal, portes comprises (s).
const STAY := 6.0
const STAY_MAX := 16.0
## Le bus volé ou en panne est remplacé au bout de (s).
const REPLACE := 90.0
## (Les deux places du fond restent vides : les têtes toucheraient la lunette.)
const SEATS: int = 13
## Passagers (hors joueur) au plus : au-delà, ceux qui attendent prennent le suivant.
const MAX_ABOARD := 9
## Portes, dans le repère du bus (x vers l'avant) ; bord du trottoir à CURB_GAP du flanc.
const FRONT_DOOR := 3.46
const MID_DOOR := 0.82
const CURB_GAP := 0.32
## Où l'on attend : [le long (vers l'avant du bus), depuis le bord du trottoir].
const WAIT_SPOTS := [[2.3, 0.8], [-1.0, 0.42], [-1.8, 0.42], [-2.6, 0.42], [1.6, 1.45]]
## Les gens attendent aux arrêts à moins de STOP_NEAR du joueur, et s'effacent au-delà de STOP_AWAY.
const STOP_NEAR := 85.0
const STOP_AWAY := 105.0
const STOP_HIDDEN := 32.0
const WALK := 1.35

const LINES := {
	"hello": ["Bonjour !", "Bonjour, chauffeur.", "Ah, enfin !", "Un ticket, s'il vous plaît."],
	"bye": ["Merci, au revoir !", "Bonne journée !", "À demain !"],
	"wait": ["Il est encore en retard…", "La 7, elle passe quand elle veut.", "Il fait bon attendre à l'ombre.", "Vous avez l'heure ?"],
	"stolen": ["Au secours !", "Il vole le bus !", "Laissez-moi descendre !", "Mais c'est mon arrêt !"],
}

var world: ZoneWorld
var traffic: Traffic
var npcs: NpcManager
## Un bus : {way, lane, s, next (index dans stops[way]), v (Vehicle ou null), phase: "run"|"stop", time, gone,
## riders: [{look, seat, left (arrêts restants), player}], asked, wait_for (Npc qui montent)}.
var buses: Array[Dictionary] = []
## Par sens, dans l'ordre de passage : [{key, stop (index dans la ligne), id, name, s, curb, dir, right, pull}].
var stops: Array = [[], []]
## Arrêts habités : clé → [Npc].
var waiting := {}
## Bus volés ou perdus dont les passagers sautent dès que ça ralentit : [{v, t}].
var _fleeing: Array[Dictionary] = []
## Ceux qui marchent vers le bus, vers leur place d'attente ou qui viennent de descendre :
## Npc → {path: Array[Vector2], then: "wait"|"board"|"leave", bus, face}.
var _people := {}
var crowd := 1.0
## Rues fermées (course) : aucun bus n'apparaît.
var closed := false
var rng := RandomNumberGenerator.new()
var _tick := 0.0


func _init(w: ZoneWorld, t: Traffic, n: NpcManager) -> void:
	world = w
	traffic = t
	npcs = n
	rng.seed = 722
	var defs: Array = w.zone.get("bus_stops", [])
	if not t.enabled() or t.bus_ring < 0 or defs.is_empty():
		return
	for i in defs.size():
		var d: Dictionary = defs[i]
		var curb := Vector2(d.x, d.y)
		var dir := Vector2(d.dx, d.dy).normalized()
		for way in 2:
			var lane := t.bus_ring * 2 + way
			var q := t.lanes.project(lane, curb)
			if q.is_empty() or (q.dir as Vector2).dot(dir) < 0.7 or q.lat < 0.0:
				continue
			var half: float = Vehicle.VEHICLES.spec("bus").width / 2.0
			stops[way].append({"key": i, "stop": int(d.stop), "id": d.id, "name": d.name, "s": q.s, "curb": curb, "dir": dir,
				"right": Vector2(-dir.y, dir.x), "pull": maxf(0.0, q.lat - half - CURB_GAP)})
	var spots := {}
	for st: Dictionary in stops[0] + stops[1]:
		if not spots.has(st.key):
			spots[st.key] = _find_spots(st)
		st.spots = spots[st.key]
	for way in 2:
		if stops[way].is_empty():
			continue
		stops[way].sort_custom(func(a, b): return a.s < b.s)
		var lane := t.bus_ring * 2 + way
		for k in PER_WAY:
			var s := t.lanes.length(lane) * (k + 0.5 * way) / PER_WAY
			var b := {"way": way, "lane": lane, "s": s, "next": 0, "v": null, "phase": "run", "time": 0.0, "gone": 0.0,
				"riders": [], "asked": false, "swap": 0.0, "out": []}
			b.next = _next_after(b)
			for r in rng.randi_range(2, 6):
				_add_rider(b, Npc.random_look(rng))
			buses.append(b)


## Places où attendre à un arrêt : celles de WAIT_SPOTS, décalées un peu si l'abri (dans une rue courbe) gêne.
func _find_spots(st: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w: Array in WAIT_SPOTS:
		var best := Vector2.INF
		var bd := INF
		for i in range(-5, 6):
			for j in range(-2, 5):
				var off := Vector2(i * 0.1, j * 0.06)
				var p := door_point(st, w[0] + off.x, w[1] + off.y)
				if off.length() < bd and world.is_sidewalk(p) and not world.blocked(p, 0.22) \
						and out.all(func(q): return q.distance_to(p) > 0.62):
					bd = off.length()
					best = p
		if best != Vector2.INF:
			out.append(best)
	return out


func enabled() -> bool:
	return not buses.is_empty()


func _next_after(b: Dictionary) -> int:
	var best := 0
	var bd := INF
	for i in stops[b.way].size():
		var d := traffic.lanes.ahead(b.lane, b.s, stops[b.way][i].s)
		if d < bd:
			bd = d
			best = i
	return best


func next_stop(b: Dictionary) -> Dictionary:
	return stops[b.way][b.next]


func bus_of(v: Vehicle) -> Dictionary:
	if v != null:
		for b in buses:
			if b.v == v:
				return b
	return {}


## Le bus où se trouve le joueur, {} sinon.
func player_bus() -> Dictionary:
	for b in buses:
		for r: Dictionary in b.riders:
			if r.get("player", false):
				return b
	return {}


# ———————————————————————— Passagers ————————————————————————

func _free_seat(riders: Array) -> int:
	var free := range(SEATS)
	for r: Dictionary in riders:
		free.erase(int(r.seat))
	return -1 if free.is_empty() else free[rng.randi() % free.size()]


func _add_rider(b: Dictionary, look: Dictionary) -> Dictionary:
	var seat := _free_seat(b.riders)
	if seat < 0:
		return {}
	var r := {"look": look, "seat": seat, "left": rng.randi_range(1, 5)}
	b.riders.append(r)
	return r


func _others(b: Dictionary) -> int:
	return b.riders.filter(func(r): return not r.get("player", false)).size()


# ———————————————————————— Chaque image ————————————————————————

## Renvoie ce qui arrive au joueur et ce qui s'entend : [{kind: "bell"|"doors"|"stop"|"off"|"lost", v, bus}].
func update(delta: float, player: Player) -> Array:
	var events := []
	if not enabled():
		return events
	for b in buses:
		if b.v != null:
			_run(b, delta, player, events)
		else:
			_glide(b, delta, player.pos2)
			_appear(b, player.pos2)
	_let_out(delta)
	_tick += delta
	if _tick > 1.0:
		_tick = 0.0
		_populate(player.pos2)
	_walk(delta)
	return events


## Début de partie ou fin d'un trajet rapide : les arrêts du coin sont déjà habités.
func settle(player_pos: Vector2) -> void:
	if enabled():
		_populate(player_pos, true)


## Loin du joueur : la position avance, on compte les montées et les descentes.
func _glide(b: Dictionary, delta: float, player_pos := Vector2.INF) -> void:
	if b.gone > 0.0:
		b.gone -= delta
		return
	if b.phase == "stop":
		b.time -= delta
		if b.time <= 0.0:
			b.phase = "run"
			b.next = (b.next + 1) % stops[b.way].size()
		return
	for o in buses:
		if o != b and o.lane == b.lane and o.gone <= 0.0 and traffic.lanes.ahead(b.lane, b.s, o.s) < SPACING:
			# Deux bus au même endroit : le plus loin dans la liste laisse passer l'autre.
			if o.s != b.s or buses.find(o) < buses.find(b):
				return
	var to := traffic.lanes.ahead(b.lane, b.s, next_stop(b).s)
	var step := SPEED * delta
	if step < to:
		b.s = fposmod(b.s + step, traffic.lanes.length(b.lane))
		return
	b.s = next_stop(b).s
	b.phase = "stop"
	b.time = HOLD
	_count_down(b)
	b.riders = b.riders.filter(func(r): return r.get("player", false) or r.left > 0)
	for k in rng.randi_range(0, 2):
		if _others(b) < MAX_ABOARD:
			_add_rider(b, Npc.random_look(rng))


func _count_down(b: Dictionary) -> void:
	for r: Dictionary in b.riders:
		if not r.get("player", false):
			r.left -= 1


## Un bus tout proche devient un vrai véhicule, hors de la vue du joueur (near_ok : écran noir, où l'on veut).
func _appear(b: Dictionary, player_pos: Vector2, near_ok := false) -> bool:
	if b.gone > 0.0 or closed:
		return false
	var d := traffic.lanes.point_at(b.lane, b.s).distance_to(player_pos)
	if d > NEAR:
		return false
	if d < HIDDEN and not near_ok:
		# Le joueur vient d'arriver ici : le bus repart d'un peu plus loin derrière.
		b.s = fposmod(b.s - 12.0, traffic.lanes.length(b.lane))
		b.phase = "run"
		b.next = _next_after(b)
		return false
	var v := traffic.add_bus(b.lane, b.s)
	if v == null:
		return false
	b.v = v
	b.phase = "run"
	b.time = 0.0
	b.asked = false
	b.out = []
	v.riders = b.riders
	return true


## Le bus redevient une simple position (trop loin, ou voyage rapide).
func _vanish(b: Dictionary) -> void:
	var v: Vehicle = b.v
	b.v = null
	b.out = []
	if b.phase == "stop":
		b.time = 2.0
	if is_instance_valid(v):
		traffic.drop(v)


func _run(b: Dictionary, delta: float, player: Player, events: Array) -> void:
	var v: Vehicle = b.v
	if not is_instance_valid(v):
		b.v = null
		return
	var d := traffic.driver_of(v)
	var mine: bool = player.vehicle == v and player.riding
	if d.is_empty() or v.wrecked or v.burning:
		_lose(b)
		if mine:
			events.append({"kind": "lost", "v": v, "bus": b})
		return
	b.s = float(d.get("s", b.s))
	if not mine and v.pos2.distance_to(player.pos2) > AWAY:
		_vanish(b)
		return
	v.slide_doors(delta)
	var stop := next_stop(b)
	var total := traffic.lanes.length(b.lane)
	var to := traffic.lanes.ahead(b.lane, b.s, stop.s)
	if b.phase == "run":
		if to > total - 3.0:
			to = 0.0
		elif to > total - 30.0:
			# Arrêt manqué (poussé, dévié) : on vise le suivant.
			b.next = _next_after(b)
			return
		d.halt = stop.s if to < 60.0 else -1.0
		d.pull = stop.pull
		if to < 1.2 and absf(v.speed) < 0.25:
			b.phase = "stop"
			b.time = 0.0
			b.swap = 1.1
			v.service_want = 1.0
			d.dwell = true
			_count_down(b)
			b.out = b.riders.filter(func(r): return not r.get("player", false) and r.left <= 0)
			_call_waiters(b, stop)
			events.append({"kind": "doors", "v": v, "bus": b})
			if mine:
				events.append({"kind": "stop", "v": v, "bus": b})
		return
	# À l'arrêt, portes ouvertes.
	b.time += delta
	b.swap -= delta
	if b.swap <= 0.0 and v.service_door > 0.95 and not b.out.is_empty():
		b.swap = 0.9
		var r: Dictionary = b.out.pop_front()
		b.riders.erase(r)
		_get_off(b, stop, r.look)
	if mine and b.asked and v.service_door > 0.95:
		b.asked = false
		events.append({"kind": "off", "v": v, "bus": b})
		return
	var coming := false
	for n: Npc in _people:
		if _people[n].get("bus") == b and _people[n].then == "board":
			coming = true
	var at_door: bool = player.vehicle == null and player.pos2.distance_to(door_point(stop, FRONT_DOOR, 0.6)) < 3.0
	if b.time > STAY_MAX or (b.time > STAY and b.out.is_empty() and not coming and not (at_door and b.time < STAY_MAX - 4.0)):
		if v.service_want > 0.0:
			v.service_want = 0.0
			events.append({"kind": "doors", "v": v, "bus": b})
		if v.service_door <= 0.02:
			b.phase = "run"
			d.dwell = false
			d.halt = -1.0
			b.next = (b.next + 1) % stops[b.way].size()


## Point du trottoir à un arrêt : along vers l'avant du bus, across depuis le bord.
static func door_point(stop: Dictionary, along: float, across: float) -> Vector2:
	return stop.curb + stop.dir * along + stop.right * across


## Volé, en panne ou en feu : le bus quitte la ligne ; les passagers sauteront dès qu'il ralentit.
func _lose(b: Dictionary) -> void:
	var v: Vehicle = b.v
	v.service_want = 1.0
	b.riders = b.riders.filter(func(r): return not r.get("player", false))
	v.riders = b.riders
	_fleeing.append({"v": v, "t": 0.3})
	for n: Npc in _people.keys():
		if _people[n].get("bus") == b:
			_people[n].then = "leave"
	b.v = null
	b.riders = []
	b.gone = REPLACE
	b.phase = "run"
	b.asked = false


func _let_out(delta: float) -> void:
	for f in _fleeing.duplicate():
		# Vérifié avant de le typer : le bus a pu disparaître pendant que ses passagers se sauvaient.
		if not is_instance_valid(f.v):
			_fleeing.erase(f)
			continue
		var v: Vehicle = f.v
		v.slide_doors(delta)
		if v.riders.is_empty():
			v.service_want = 0.0
			if v.service_door <= 0.0:
				_fleeing.erase(f)
			continue
		f.t -= delta
		if f.t > 0.0 or (absf(v.speed) > 4.0 and not v.burnt):
			continue
		f.t = 0.28
		var r: Dictionary = v.riders.pop_back()
		var side := -v.left_side()
		var along := MID_DOOR if v.riders.size() % 2 == 0 else FRONT_DOOR
		var spot := v.pos2 + v.forward * along + side * (float(v.spec.width) / 2.0 + 0.7)
		if world.blocked(spot, 0.35):
			spot = v.pos2 + v.forward * along - side * (float(v.spec.width) / 2.0 + 0.7)
		npcs.add_driver(spot, r.look, v.pos2, LINES.stolen if not v.wrecked else NpcManager.LINES.flee, false)


# ———————————————————————— Aux arrêts ————————————————————————

func _all_stops() -> Array:
	return stops[0] + stops[1]


## Près du joueur, quelques personnes attendent à chaque arrêt ; des passants les rejoignent.
## initial : écran noir ou début de partie, les gens peuvent être déjà là sous nos yeux.
func _populate(player_pos: Vector2, initial := false) -> void:
	for st: Dictionary in _all_stops():
		var d: float = (st.curb as Vector2).distance_to(player_pos)
		if d > STOP_AWAY:
			if waiting.has(st.key):
				for n: Npc in waiting[st.key]:
					_people.erase(n)
					if is_instance_valid(n):
						npcs.remove(n)
				waiting.erase(st.key)
			continue
		if d > STOP_NEAR:
			continue
		if not waiting.has(st.key):
			waiting[st.key] = []
			if d > STOP_HIDDEN or initial:
				for k in mini(st.spots.size(), roundi(rng.randf_range(0.6, 3.4) * crowd)):
					var n := npcs.add_traveller(_spot(st, k))
					_hold(n, st, k)
		elif waiting[st.key].size() < 3 and rng.randf() < 0.07 * crowd:
			_recruit(st)


func _spot(st: Dictionary, k: int) -> Vector2:
	return st.spots[k]


## Une place libre à l'arrêt, -1 si c'est plein.
func _free_spot(st: Dictionary) -> int:
	var free := range(st.spots.size())
	for n: Npc in waiting[st.key]:
		if is_instance_valid(n) and n.has_meta("bus_spot"):
			free.erase(int(n.get_meta("bus_spot")))
	return -1 if free.is_empty() else free[0]


func _hold(n: Npc, st: Dictionary, k: int) -> void:
	n.set_meta("bus_spot", k)
	n.state = Npc.State.BUS
	n.collision_mask = 0
	n.vel2 = Vector2.ZERO
	n.facing = (-(st.right as Vector2)).angle() + rng.randf_range(-0.5, 0.5)
	waiting[st.key].append(n)


## Un passant tout proche décide de prendre le bus.
func _recruit(st: Dictionary) -> void:
	var k := _free_spot(st)
	if k < 0:
		return
	var goal := _spot(st, k)
	for n in npcs.npcs:
		if n.state != Npc.State.WALK or not npcs._idler(n) or n.pos2.distance_to(goal) > 9.0:
			continue
		var via := door_point(st, 1.2, 1.7)
		if not npcs._clear_line(n.pos2, via):
			continue
		_hold(n, st, k)
		_people[n] = {"path": [via, goal], "then": "wait", "bus": null, "face": (-(st.right as Vector2)).angle()}
		return


## Le bus est là : ceux qui attendent montent, tant qu'il y a de la place.
func _call_waiters(b: Dictionary, st: Dictionary) -> void:
	var room: int = MAX_ABOARD - _others(b) + b.out.size()
	var delay := 0.0
	for n: Npc in waiting.get(st.key, []).duplicate():
		if room <= 0 or not is_instance_valid(n):
			break
		if n.state != Npc.State.BUS or (_people.has(n) and _people[n].then == "wait"):
			continue
		room -= 1
		_people[n] = {"path": [door_point(st, FRONT_DOOR, 0.75), door_point(st, FRONT_DOOR, -0.3)], "then": "board", "bus": b, "face": 0.0, "delay": 0.7 + delay}
		delay += 0.8


func _get_off(b: Dictionary, st: Dictionary, look: Dictionary) -> void:
	var n := npcs.add_traveller(door_point(st, MID_DOOR, -0.25), look)
	n.facing = (st.right as Vector2).angle()
	if rng.randf() < 0.3:
		n.say(n.pick_line(LINES.bye), 1.8)
	_people[n] = {"path": [door_point(st, MID_DOOR, 0.8), door_point(st, MID_DOOR + rng.randf_range(-0.3, 0.5), 1.9)], "then": "leave", "bus": b, "face": 0.0}


## Rend quelqu'un à la rue.
func _free(n: Npc) -> void:
	_people.erase(n)
	for key in waiting:
		waiting[key].erase(n)
	if not is_instance_valid(n):
		return
	n.remove_meta("bus_spot")
	n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER
	if n.state == Npc.State.BUS:
		n.state = Npc.State.WALK
		n.target = world.nearest_node(n.pos2, true).id
		n.prev = ""


func _walk(delta: float) -> void:
	# Ceux que quelque chose a fait fuir ou tomber ne sont plus à nous.
	for key in waiting:
		for n in waiting[key].duplicate():
			if not is_instance_valid(n):
				waiting[key].erase(n)
			elif n.state != Npc.State.BUS:
				_free(n)
			elif not _people.has(n) and rng.randf() < 0.0004:
				n.say(n.pick_line(LINES.wait), 2.6)
	for n in _people.keys():
		if not is_instance_valid(n) or n.state != Npc.State.BUS:
			_free(n)
			continue
		var p: Dictionary = _people[n]
		if p.get("delay", 0.0) > 0.0:
			p.delay -= delta
			continue
		if p.then == "board" and (p.bus.v == null or p.bus.phase != "stop" or p.bus.v.service_want < 1.0):
			# Trop tard : les portes se ferment.
			if n.pos2.distance_to(p.path.back()) > 0.6:
				_free(n)
				continue
		var goal: Vector2 = p.path[0]
		var to: Vector2 = goal - n.pos2
		var step := WALK * delta
		if to.length() > step:
			n.vel2 = to.normalized() * WALK
			n.pos2 += to.normalized() * step
			n.facing = rotate_toward(n.facing, to.angle(), 9.0 * delta)
			continue
		n.pos2 = goal
		p.path.pop_front()
		if not p.path.is_empty():
			continue
		n.vel2 = Vector2.ZERO
		match String(p.then):
			"wait":
				n.facing = p.face
				_people.erase(n)
			"leave":
				_free(n)
			"board":
				_people.erase(n)
				for key in waiting:
					waiting[key].erase(n)
				_add_rider(p.bus, n.look)
				npcs.remove(n)


# ———————————————————————— Le joueur ————————————————————————

## Bus arrêté, portes ouvertes, où le joueur (à pied, côté trottoir) peut monter ; {} sinon.
func boardable(p: Vector2) -> Dictionary:
	for b in buses:
		if b.v == null or b.phase != "stop" or (b.v as Vehicle).service_want < 1.0:
			continue
		var v: Vehicle = b.v
		var q := v.to_local2(p)
		if q.y > 0.0 and q.y < float(v.spec.width) / 2.0 + 2.2 and absf(q.x) < float(v.spec.length) / 2.0 + 0.6:
			return b
	return {}


func board(b: Dictionary, look: Dictionary) -> bool:
	var r := _add_rider(b, look)
	if r.is_empty():
		return false
	r.player = true
	b.asked = false
	return true


## Le joueur quitte le bus (à l'arrêt ou parce qu'il est perdu).
func leave() -> void:
	for b in buses:
		for r: Dictionary in b.riders.duplicate():
			if r.get("player", false):
				b.riders.erase(r)


## L'arrêt où se trouve le joueur (à moins de reach m du poteau ou de l'abri) ; {} sinon.
func stop_at(p: Vector2, reach := 5.5) -> Dictionary:
	var best := {}
	for way in 2:
		for st: Dictionary in stops[way]:
			var d := p.distance_to(door_point(st, 0.8, 1.0))
			if d < reach:
				reach = d
				best = st.duplicate()
				best.way = way
	return best


## Secondes avant qu'un bus atteigne la position s de son sens (en comptant les arrêts d'ici là).
func _time_to(b: Dictionary, s: float) -> float:
	var dist := traffic.lanes.ahead(b.lane, b.s, s)
	var t := dist / SPEED + maxf(0.0, b.gone)
	if b.phase == "stop":
		if traffic.lanes.ahead(b.lane, next_stop(b).s, s) < 0.5:
			return 0.0
		t += HOLD / 2.0
	for st: Dictionary in stops[b.way]:
		var d := traffic.lanes.ahead(b.lane, b.s, st.s)
		if d > 1.5 and d < dist - 1.0:
			t += HOLD
	return t


## Le prochain bus à un arrêt : {bus, time}.
func next_bus(st: Dictionary) -> Dictionary:
	var best := {"bus": {}, "time": INF}
	for b in buses:
		if b.way != st.way:
			continue
		var t := _time_to(b, st.s)
		if t < best.time:
			best = {"bus": b, "time": t}
	return best


## Les arrêts à venir depuis le bus b : [{index, name, time}] (le premier est le prochain).
func ahead_of(b: Dictionary) -> Array:
	var out := []
	var n: int = stops[b.way].size()
	var first: int = b.next + (1 if b.phase == "stop" else 0)
	for k in n - 1:
		var i := (first + k) % n
		out.append({"index": i, "name": stops[b.way][i].name, "time": _time_to(b, stops[b.way][i].s)})
	return out


func _hide_all() -> void:
	for b in buses:
		if b.v != null:
			_vanish(b)


## On laisse passer le temps à l'arrêt (écran noir) : le prochain bus arrive.
func wait_at(st: Dictionary, player_pos: Vector2) -> float:
	var found := next_bus(st)
	var seconds: float = maxf(0.0, found.time - 4.0)
	_hide_all()
	var b: Dictionary = found.bus
	var t := 0.0
	while t < seconds:
		for o in buses:
			_glide(o, 0.5)
		t += 0.5
	b.gone = 0.0
	b.phase = "run"
	_place_before(b, st, player_pos)
	return seconds


## Pose le bus b un peu avant un arrêt, là où la voie est libre.
func _place_before(b: Dictionary, st: Dictionary, player_pos: Vector2) -> void:
	for o in buses:
		# Les autres bus du même sens laissent la place.
		if o != b and o.lane == b.lane:
			var gap := traffic.lanes.ahead(b.lane, o.s, st.s)
			if gap < 70.0 or gap > traffic.lanes.length(b.lane) - 30.0:
				o.s = fposmod(st.s - 70.0 - SPACING / 2.0, traffic.lanes.length(b.lane))
				o.phase = "run"
				o.next = _next_after(o)
	for back: float in [26.0, 30.0, 22.0, 35.0, 18.0, 40.0, 46.0, 14.0]:
		b.s = fposmod(st.s - back, traffic.lanes.length(b.lane))
		b.next = _next_after(b)
		if _appear(b, player_pos, true):
			return


## Durée du trajet du bus b jusqu'à un arrêt (s).
func wait_time(b: Dictionary, index: int) -> float:
	return _time_to(b, stops[b.way][index].s)


## Trajet rapide (écran noir) : le bus du joueur arrive un peu avant l'arrêt choisi.
## Faux si le bus n'a pas pu s'y poser.
func ride_to(b: Dictionary, index: int) -> bool:
	var st: Dictionary = stops[b.way][index]
	var seconds := _time_to(b, st.s)
	_hide_all()
	b.phase = "run"
	for o in buses:
		if o != b:
			var t := 0.0
			while t < seconds:
				_glide(o, 0.5)
				t += 0.5
	# D'autres passagers sont montés et descendus entre-temps.
	for r: Dictionary in b.riders.duplicate():
		if not r.get("player", false) and rng.randf() < 0.5:
			b.riders.erase(r)
	for k in rng.randi_range(0, 3):
		if _others(b) < MAX_ABOARD:
			_add_rider(b, Npc.random_look(rng))
	_place_before(b, st, st.curb)
	b.asked = true
	return b.v != null
