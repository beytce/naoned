class_name Countryside
extends RefCounted
## Les bêtes et les gens des champs (étape 23) : moutons, poules, cueilleurs dans les rangs. Ils ne vivent que
## près du joueur. Logique seule (affichage : CountryView).

const DATA := preload("res://data/farm.gd")
const NEAR := 85.0
const FAR := 110.0
const WALK := {"sheep": 0.55, "hen": 0.7}
const FLEE := {"sheep": 4.2, "hen": 3.6}
const FEAR := {"sheep": 3.4, "hen": 2.0}

var world: ZoneWorld
var npcs: NpcManager
## Bêtes présentes : {kind, model, herd, pos, facing, speed, state "graze"|"walk"|"flee", t, goal, phase}.
var animals: Array[Dictionary] = []
## Bruits du tour : {sound, pos, volume}.
var noises: Array = []
var _active := {}
var _pickers := {}
var _rng := RandomNumberGenerator.new()
var _wait := 4.0
var _hour := -1


func _init(w: ZoneWorld, n: NpcManager) -> void:
	world = w
	npcs = n
	_rng.seed = 23


func update(delta: float, player_pos: Vector2, vehicles: Array[Vehicle], hour: float) -> void:
	noises.clear()
	if not world.is_rural(DATA.HERDS[0].x * Vector2.RIGHT + DATA.HERDS[0].y * Vector2.DOWN):
		return
	for i in DATA.HERDS.size():
		var h: Dictionary = DATA.HERDS[i]
		var d := player_pos.distance_to(Vector2(h.x, h.y))
		if d < NEAR and not _active.has(i):
			_active[i] = true
			_gather(i, hour)
		elif d > FAR and _active.has(i):
			_active.erase(i)
			animals = animals.filter(func(a): return a.herd != i)
	if not animals.is_empty():
		var cars := vehicles.filter(func(v): return absf(v.speed) > 1.0 and v.pos2.distance_squared_to(player_pos) < 90.0 * 90.0)
		for a in animals:
			# (Celles qu'une histoire mène, « led », n'en font pas à leur tête : voir drive_beast.)
			if not a.has("led"):
				_live(a, delta, player_pos, cars, hour)
		_wait -= delta
		if _wait <= 0.0:
			_wait = _rng.randf_range(3.0, 9.0)
			var a := animals[_rng.randi() % animals.size()]
			if not _asleep(hour):
				noises.append({"sound": "bleat" if a.kind == "sheep" else "hen", "pos": a.pos, "volume": -9.0})
	_work(delta, player_pos, hour)
	# Le coq à six heures ; la cloche du village à chaque heure du jour.
	var now := floori(hour)
	if now != _hour:
		if _hour >= 0:
			if now == 6:
				noises.append({"sound": "rooster", "pos": Vector2(515, -567), "volume": -2.0, "reach": 220.0})
			if now >= 7 and now <= 22:
				noises.append({"sound": "bell", "pos": Vector2(235, -742), "volume": -4.0, "reach": 260.0})
		_hour = now


func _asleep(hour: float) -> bool:
	return hour < 6.0 or hour > 20.5


func _home(a: Dictionary, hour: float) -> Array:
	var h: Dictionary = DATA.HERDS[a.herd]
	return h.night if _asleep(hour) else [h.x, h.y, h.r]


func _gather(i: int, hour: float) -> void:
	var h: Dictionary = DATA.HERDS[i]
	for k in int(h.count):
		var a := {"kind": h.kind, "model": "sheep_%d" % (_rng.randi() % 2) if h.kind == "sheep" else "hen_%d" % (_rng.randi() % 3), "herd": i,
			"pos": Vector2.ZERO, "facing": _rng.randf() * TAU, "speed": 0.0, "state": "graze", "t": _rng.randf_range(0.5, 6.0), "goal": Vector2.ZERO, "phase": _rng.randf() * 10.0}
		a.pos = _spot(_home(a, hour))
		if a.pos != Vector2.INF:
			animals.append(a)


func _spot(c: Array) -> Vector2:
	for k in 12:
		var p := Vector2(c[0], c[1]) + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(c[2])
		if not world.blocked(p, 0.45):
			return p
	return Vector2.INF


func _live(a: Dictionary, delta: float, player_pos: Vector2, cars: Array, hour: float) -> void:
	a.t -= delta
	a.phase += delta
	var fear: float = FEAR[a.kind]
	var threat := Vector2.INF
	if player_pos.distance_to(a.pos) < fear:
		threat = player_pos
	for v: Vehicle in cars:
		if v.pos2.distance_to(a.pos) < fear + 3.5:
			threat = v.pos2
	if threat != Vector2.INF and a.state != "flee":
		if a.kind == "hen":
			noises.append({"sound": "hen", "pos": a.pos, "volume": -8.0})
		a.state = "flee"
		a.t = _rng.randf_range(1.0, 2.0)
		a.goal = a.pos + ((a.pos as Vector2) - threat).normalized().rotated(_rng.randf_range(-0.5, 0.5)) * 7.0
	elif a.t <= 0.0:
		if a.state == "graze" and not (_asleep(hour) and (a.pos as Vector2).distance_to(Vector2(_home(a, hour)[0], _home(a, hour)[1])) < _home(a, hour)[2]):
			var to := _spot(_home(a, hour))
			if to != Vector2.INF:
				a.state = "walk"
				a.goal = to
				a.t = _rng.randf_range(4.0, 12.0)
		else:
			a.state = "graze"
			a.t = _rng.randf_range(3.0, 11.0)
	var want := 0.0
	if a.state != "graze":
		var gap: Vector2 = (a.goal as Vector2) - (a.pos as Vector2)
		if gap.length() < 0.4:
			a.state = "graze"
			a.t = _rng.randf_range(3.0, 11.0)
		else:
			a.facing = rotate_toward(a.facing, gap.angle(), (7.0 if a.state == "flee" else 2.2) * delta)
			want = FLEE[a.kind] if a.state == "flee" else WALK[a.kind]
	a.speed = lerpf(a.speed, want, minf(1.0, delta * 5.0))
	if a.speed > 0.03:
		_tread(a, delta)


## Une bête de plus, menée par une histoire ; elle ne s'en va pas quand le troupeau du coin se couche.
func stray(at: Vector2) -> Dictionary:
	var a := {"kind": "sheep", "model": "sheep_%d" % (_rng.randi() % 2), "herd": -1, "led": true, "pos": at, "facing": _rng.randf() * TAU, "speed": 0.0,
		"state": "graze", "t": 0.0, "goal": at, "phase": _rng.randf() * 10.0}
	animals.append(a)
	return a


## La mène vers un point à telle allure (0 : elle broute).
func drive_beast(a: Dictionary, to: Vector2, speed: float, delta: float) -> void:
	a.phase += delta
	var gap := to - (a.pos as Vector2)
	var want := speed if gap.length() > 0.3 else 0.0
	a.state = "flee" if speed > 2.6 else ("walk" if want > 0.0 else "graze")
	if want > 0.0:
		a.facing = rotate_toward(a.facing, gap.angle(), (6.0 if speed > 2.6 else 3.0) * delta)
	a.speed = lerpf(a.speed, want, minf(1.0, delta * 4.0))
	if a.speed > 0.03:
		_tread(a, delta)


func _tread(a: Dictionary, delta: float) -> void:
	var next: Vector2 = (a.pos as Vector2) + Vector2.from_angle(a.facing) * float(a.speed) * delta
	# Les bêtes ne se marchent pas dessus.
	for o in animals:
		if is_same(o, a):
			continue
		var away: Vector2 = next - (o.pos as Vector2)
		var room := 0.95 if a.kind == "sheep" else 0.4
		if away.length_squared() < room * room and away != Vector2.ZERO:
			next += away.normalized() * (room - away.length()) * 0.5
	var size := 0.35 if a.kind == "sheep" else 0.12
	if not world.blocked(next, size):
		a.pos = next
		return
	a.t = 0.0
	# Devant un muret, elle le longe au lieu de rester le nez dessus.
	for turn in [0.7, -0.7, 1.3, -1.3]:
		var along: Vector2 = (a.pos as Vector2) + Vector2.from_angle(float(a.facing) + turn) * float(a.speed) * delta
		if not world.blocked(along, size):
			a.pos = along
			return


# ————————————————————————— Cueilleurs —————————————————————————

static func at_work(hour: float) -> bool:
	for h: Array in DATA.FIELD_HOURS:
		if hour >= h[0] and hour < h[1]:
			return true
	return false


func _work(delta: float, player_pos: Vector2, hour: float) -> void:
	for i in DATA.PICKERS.size():
		var p: Dictionary = DATA.PICKERS[i]
		var a := Farm.at(p.a)
		var b := Farm.at(p.b)
		var d := player_pos.distance_to(a)
		var w: Dictionary = _pickers.get(i, {})
		if w.is_empty():
			if at_work(hour) and d < 65.0 and d > 28.0 or at_work(hour) and _hour < 0 and d < 65.0:
				_hire(i, a)
			continue
		var n = w.n
		if not is_instance_valid(n) or not n.alive:
			if d > 90.0:
				_pickers.erase(i)
			continue
		if d > 80.0 or not at_work(hour) and n.pos2.distance_to(player_pos) > 30.0:
			npcs.remove(n)
			_pickers.erase(i)
			continue
		if n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.SEEK, Npc.State.CHAT]:
			n.state = Npc.State.WORK
		if n.state != Npc.State.WORK:
			continue
		# Il cueille, avance de deux pas, cueille encore ; au bout du rang il emporte son cageot.
		w.t -= delta
		var to: Vector2 = a.lerp(b, w.k)
		var gap: Vector2 = to - n.pos2
		var want := gap.normalized() * 1.1 if gap.length() > 0.25 else Vector2.ZERO
		n.vel2 = n.vel2.lerp(want, 1.0 - exp(-8.0 * delta))
		if want != Vector2.ZERO:
			n.facing = rotate_toward(n.facing, want.angle(), 5.0 * delta)
			n.step_move(delta)
		elif w.t <= 0.0:
			w.t = _rng.randf_range(2.5, 6.0)
			w.k += w.dir * 0.2
			if w.k > 1.01 or w.k < -0.01:
				w.dir = -w.dir
				w.k = clampf(w.k, 0.0, 1.0)
		n.model.pose = "carry" if w.dir < 0 else ("pick" if want == Vector2.ZERO else "")


func _hire(i: int, at: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + i
	var look := Npc.LOOKS.worker(rng, ["tee", "overalls", "shirt"][i % 3], ["sunhat", "sunhat", "cap", "scarf"][i % 4])
	var n := npcs.add_worker(at, look, "Cueilleuse" if i % 2 else "Cueilleur")
	n.set_meta("talk_lines", DATA.PICKER_LINES)
	_pickers[i] = {"n": n, "k": 0.0, "dir": 1, "t": 2.0 + i % 3}
