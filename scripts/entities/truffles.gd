class_name Truffles
extends RefCounted
## Les truffes du Domaine des Truffières (étape 23). La nuit, au pied des chênes cerclés d'herbe brûlée, on
## creuse ; le garde Ferréol fait sa ronde avec une lampe et son chien Mistral, qui sent et entend mieux que lui.
## Pris : les truffes sont saisies et la police est prévenue. Logique seule (affichage : CountryView).

const DATA := preload("res://data/farm.gd")
const T := DATA.TRUFFLES

var world: ZoneWorld
var npcs: NpcManager
var police: Police
## Chênes truffiers : positions.
var oaks: Array[Vector2] = []
## Chênes déjà fouillés cette nuit (indices).
var dug: Array = []
## Fouille en cours : {oak, t} ({} : aucune).
var digging := {}
## Le garde : {n, leg, notice, noise, heard, hunt, calm, stuck} ({} : pas de garde).
var guard := {}
## Le chien : {pos, facing, speed, state "heel"|"chase"|"flee", notice, t, bite, goal} ({} : pas de chien).
var dog := {}
var night := false
var rng := RandomNumberGenerator.new()
var _last := Vector2.INF
var _moving := 0.0


func _init(w: ZoneWorld, n: NpcManager, p: Police) -> void:
	world = w
	npcs = n
	police = p
	rng.randomize()
	for o: Dictionary in w.zone.get("truffle_oaks", []):
		oaks.append(Vector2(o.x, o.y))


static func is_night(hour: float) -> bool:
	return DayClock.open_at(hour, T.hours)


func center() -> Vector2:
	return Vector2(T.center[0], T.center[1])


## Dans le bois (assez près d'un chêne truffier) ?
func in_wood(p: Vector2) -> bool:
	for o in oaks:
		if o.distance_squared_to(p) < 42.0 * 42.0:
			return true
	return false


## Chêne à portée, -1 sinon.
func oak_at(p: Vector2) -> int:
	for i in oaks.size():
		if oaks[i].distance_to(p) < T.reach:
			return i
	return -1


## Ce que ferait le bouton d'action : [libellé, phrase] ou [].
func choice(player: Player) -> Array:
	if player.vehicle or not digging.is_empty():
		return []
	var i := oak_at(player.pos2)
	if i < 0 or dug.has(i):
		return []
	if not night:
		return ["Creuser", "Truffes : en plein jour, tout le monde te verrait"]
	return ["Creuser", "Creuser au pied du chêne"]


func dig(player: Player) -> void:
	var i := oak_at(player.pos2)
	if i >= 0 and night and not dug.has(i):
		digging = {"oak": i, "t": 0.0, "at": player.pos2}


func progress() -> float:
	return float(digging.t) / T.dig_time if not digging.is_empty() else -1.0


## Un tour. Renvoie les événements : {kind: "found", grams} | "empty" | "bark" | "bite" | "seen" | "caught" | "whine".
func update(delta: float, player: Player, hour: float) -> Array:
	var events := []
	night = is_night(hour)
	if hour > 12.0 and hour < 20.0 and not dug.is_empty():
		dug.clear()
	if oaks.is_empty():
		return events
	_moving = lerpf(_moving, player.vel2.length() if player.vehicle == null else 0.0, minf(1.0, delta * 6.0))
	_dig(delta, player, events)
	var near := player.pos2.distance_to(center()) < T.near
	if night and near and player.alive:
		if guard.is_empty():
			_arrive(player.pos2)
	elif not guard.is_empty() and (not near or not night and player.pos2.distance_to(_guard_pos()) > 45.0):
		clear()
	if guard.is_empty():
		return events
	_guard(delta, player, events)
	_dog(delta, player, events)
	return events


func _dig(delta: float, player: Player, events: Array) -> void:
	if digging.is_empty():
		return
	if player.pos2.distance_to(digging.at) > 0.7 or player.vehicle or not player.alive or player.stun_time > 0.0:
		digging = {}
		return
	digging.t += delta
	if digging.t < T.dig_time:
		return
	dug.append(digging.oak)
	digging = {}
	if rng.randf() < T.empty:
		events.append({"kind": "empty"})
		return
	var g := rng.randi_range(T.grams[0] / 5, T.grams[1] / 5) * 5
	player.truffles += g
	events.append({"kind": "found", "grams": g})


# ————————————————————————— Le garde —————————————————————————

func _guard_pos() -> Vector2:
	return (guard.n as Npc).pos2 if not guard.is_empty() and is_instance_valid(guard.n) else center()


func _arrive(player_pos: Vector2) -> void:
	# Il commence sa ronde loin des yeux du joueur.
	var from := Vector2(T.home[0], T.home[1])
	if from.distance_to(player_pos) < 40.0:
		for o in oaks:
			if o.distance_to(player_pos) > from.distance_to(player_pos):
				from = o + Vector2(2.4, 0)
	from = world.free_spot(from)
	var n := npcs.add_worker(from, T.guard.look, T.guard.name)
	n.set_meta("talk_lines", T.lines.calm)
	n.brave = false
	guard = {"n": n, "leg": rng.randi() % oaks.size(), "notice": 0.0, "noise": Vector2.INF, "heard": 0.0, "hunt": 0.0, "calm": 0.0, "stuck": 0.0, "side": 0.0}
	dog = {"pos": from + Vector2(1.2, 0.6), "facing": 0.0, "speed": 0.0, "state": "heel", "notice": 0.0, "t": 0.0, "bite": 0.0, "goal": from, "phase": 0.0}


func clear() -> void:
	if not guard.is_empty() and is_instance_valid(guard.n):
		npcs.remove(guard.n)
	guard = {}
	dog = {}


## Le joueur est-il à portée de reproche ? (à pied dans le bois, la nuit)
func _prowling(player: Player) -> bool:
	return player.alive and player.vehicle == null and in_wood(player.pos2) and float(guard.calm) <= 0.0


func _guard(delta: float, player: Player, events: Array) -> void:
	var n = guard.n
	if not is_instance_valid(n) or not n.alive:
		guard.hunt = 0.0
		return
	guard.calm = maxf(0.0, float(guard.calm) - delta)
	if n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.SEEK, Npc.State.CHAT]:
		n.state = Npc.State.WORK
	if n.state != Npc.State.WORK:
		guard.notice = 0.0
		return
	var speed: float = T.guard.walk
	var to := oaks[int(guard.leg) % oaks.size()]
	guard.heard = maxf(0.0, float(guard.heard) - delta)
	var rel := player.pos2 - (n as Npc).pos2
	var sees: bool = _prowling(player) and (rel.length() < T.guard.close or rel.length() < T.guard.sight and absf(angle_difference(n.facing, rel.angle())) < T.guard.half) \
		and world.clear_sight(n.pos2, player.pos2)
	if float(guard.hunt) > 0.0:
		guard.hunt = float(guard.hunt) - delta
		if sees or not dog.is_empty() and dog.state == "chase":
			_last = player.pos2
			guard.hunt = maxf(guard.hunt, 4.0)
		if player.vehicle or not in_wood(player.pos2) and rel.length() > 25.0:
			guard.hunt = minf(guard.hunt, 0.5)
		to = _last
		speed = T.guard.run
		if rel.length() < T.guard.reach and player.alive and player.vehicle == null and float(guard.calm) <= 0.0:
			_catch(player, events)
			return
		if guard.hunt <= 0.0:
			n.say(n.pick_line(T.lines.calm), 2.4)
	else:
		guard.notice = float(guard.notice) + delta if sees else maxf(0.0, float(guard.notice) - delta)
		if guard.notice > T.guard.notice:
			_alert(player, events)
			return
		if guard.heard > 0.0:
			to = guard.noise
			speed = 2.6
	var gap: Vector2 = to - (n as Npc).pos2
	if gap.length() < (2.6 if guard.hunt <= 0.0 else 0.8):
		guard.heard = 0.0
		if guard.hunt <= 0.0:
			_next_leg(player.pos2)
	var want := _around(n.pos2, gap).rotated(guard.side) * speed if gap.length() > 0.6 else Vector2.ZERO
	n.vel2 = n.vel2.lerp(want, 1.0 - exp(-7.0 * delta))
	if want != Vector2.ZERO:
		n.facing = rotate_toward(n.facing, want.angle(), (7.0 if guard.hunt > 0.0 else 3.5) * delta)
	n.step_move(delta)
	guard.stuck = float(guard.stuck) + delta if want != Vector2.ZERO and Vector2(n.velocity.x, n.velocity.z).length() < speed * 0.3 else maxf(0.0, float(guard.stuck) - delta * 2.0)
	if guard.stuck > 0.6:
		# Un tronc en travers : il le contourne.
		guard.stuck = 0.0
		guard.side = [-1.2, 1.2][rng.randi() % 2]
	guard.side = move_toward(guard.side, 0.0, delta * 1.2)


## Il va d'un chêne à l'autre, plutôt du côté où quelqu'un remue.
func _next_leg(player_pos: Vector2) -> void:
	var here := _guard_pos()
	var best := 0
	var bd := INF
	for i in oaks.size():
		if oaks[i].distance_to(here) < 8.0:
			continue
		var score := oaks[i].distance_to(here) * rng.randf_range(0.6, 1.6)
		# Chaque trou frais qu'il trouve le rend plus méfiant.
		if rng.randf() < 0.45 + 0.05 * dug.size():
			score += oaks[i].distance_to(player_pos) * 1.6
		if score < bd:
			bd = score
			best = i
	guard.leg = best


## Direction qui évite les troncs droit devant.
func _around(from: Vector2, gap: Vector2) -> Vector2:
	var dir := gap.normalized()
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var d := dir.rotated(turn)
		if not world.blocked(from + d * 1.1, 0.35) and not world.blocked(from + d * 2.0, 0.3):
			return d
	return dir


func _alert(player: Player, events: Array) -> void:
	var n: Npc = guard.n
	guard.notice = 0.0
	guard.hunt = 9.0
	_last = player.pos2
	n.say(n.pick_line(T.lines.halt), 2.4, true)
	if not dog.is_empty() and dog.state == "heel":
		_loose(events)
	events.append({"kind": "seen"})


func _catch(player: Player, events: Array) -> void:
	var n: Npc = guard.n
	n.say(n.pick_line(T.lines.caught), 4.0, true)
	n.facing = (player.pos2 - n.pos2).angle()
	guard.hunt = 0.0
	guard.calm = T.guard.calm
	digging = {}
	if not dog.is_empty() and dog.state == "chase":
		dog.state = "heel"
	events.append({"kind": "caught", "grams": player.truffles})
	player.truffles = 0
	police.alarm("poaching", player.pos2)


# ————————————————————————— Le chien —————————————————————————

func _loose(events: Array) -> void:
	dog.state = "chase"
	dog.t = 0.0
	dog.notice = 0.0
	events.append({"kind": "bark", "pos": dog.pos})


func _dog(delta: float, player: Player, events: Array) -> void:
	if dog.is_empty():
		return
	var d: Dictionary = T.dog
	var rel: Vector2 = player.pos2 - dog.pos
	var home := _guard_pos()
	var to: Vector2 = dog.goal
	var speed: float = d.walk
	dog.t += delta
	dog.bite = maxf(0.0, float(dog.bite) - delta)
	match String(dog.state):
		"heel":
			# Il trottine et renifle autour de son maître.
			if (dog.goal as Vector2).distance_to(dog.pos) < 0.8 or dog.t > 3.5 or (dog.goal as Vector2).distance_to(home) > 8.0:
				dog.goal = home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.2, 6.0)
				dog.t = 0.0
			if (dog.pos as Vector2).distance_to(home) > 9.0:
				speed = d.run * 0.8
			var loud: bool = _moving > Player.WALK * 1.1 or not digging.is_empty()
			if _prowling(player) and rel.length() < (d.hear if loud else d.smell):
				dog.notice += delta
				to = dog.pos + rel.normalized() * 0.1
				if dog.notice > d.notice:
					var n = guard.n
					if is_instance_valid(n) and n.alive and n.state == Npc.State.WORK:
						n.say(n.pick_line(T.lines.hear), 2.0, true)
						guard.noise = player.pos2
						guard.heard = 7.0
						guard.hunt = maxf(guard.hunt, 3.0)
						_last = player.pos2
					_loose(events)
			else:
				dog.notice = maxf(0.0, float(dog.notice) - delta)
		"chase":
			to = player.pos2
			speed = d.run * (0.6 if dog.bite > 0.9 else 1.0)
			if fmod(dog.t, 1.6) < delta:
				events.append({"kind": "bark", "pos": dog.pos})
			if rel.length() < 1.15 and dog.bite <= 0.0 and player.vehicle == null and player.alive:
				dog.bite = d.every
				events.append({"kind": "bite", "damage": d.bite, "from": dog.pos})
			if player.vehicle or dog.t > d.tired or (dog.pos as Vector2).distance_to(home) > d.away or not player.alive:
				dog.state = "heel"
				dog.t = 0.0
				dog.goal = home
				guard.calm = maxf(guard.calm, 2.0)
		"flee":
			to = dog.pos - rel.normalized() * 6.0
			speed = d.run if dog.t < 6.0 else 0.0
			if dog.t > d.flee:
				dog.state = "heel"
				dog.goal = home
	var gap: Vector2 = to - (dog.pos as Vector2)
	var want := 0.0
	if gap.length() > 0.5:
		var dir := _around(dog.pos, gap)
		dog.facing = rotate_toward(dog.facing, dir.angle(), 9.0 * delta)
		want = speed
	elif dog.notice > 0.0 and rel.length() > 0.1:
		dog.facing = rotate_toward(dog.facing, rel.angle(), 6.0 * delta)
	dog.speed = lerpf(dog.speed, want, minf(1.0, delta * 6.0))
	var next: Vector2 = (dog.pos as Vector2) + Vector2.from_angle(dog.facing) * float(dog.speed) * delta
	if not world.blocked(next, 0.22) and world.terrain.height(next) > 0.05:
		dog.pos = next
	dog.phase += float(dog.speed) * delta


## Un coup ou une balle près du chien : il détale en couinant (jamais blessé). Renvoie vrai s'il a été touché.
func strike(from: Vector2, facing: float, traces: Array) -> bool:
	if dog.is_empty() or dog.state == "flee":
		return false
	var hit := false
	if traces.is_empty():
		var rel: Vector2 = (dog.pos as Vector2) - from
		hit = rel.length() < 2.1 and absf(angle_difference(facing, rel.angle())) < 1.0
	for t: Array in traces:
		if Geometry2D.get_closest_point_to_segment(dog.pos, t[0], t[1]).distance_to(dog.pos) < 0.7:
			hit = true
	if hit:
		dog.state = "flee"
		dog.t = 0.0
	return hit
