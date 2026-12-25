class_name StreetFear
extends RefCounted
## La rue réagit (étape 42, lot 2) : un coup de feu, une explosion, une arme braquée, quelqu'un à terre. Chacun met un temps à
## comprendre, fait ce que son caractère lui dicte (détaler, se jeter à terre, rester pétrifié, se cacher, regarder), s'enfuit
## par les trottoirs, puis reste inquiet un moment. Dans les grandes salles, c'est Fright.
## Logique seule ; réglages : data/street_fear.gd.
##
## Tant qu'il a peur, un passant est dans l'état FLEE : NpcManager._move demande ici où il va (`run`), et le temps se compte ici.

const DATA := preload("res://data/street_fear.gd")

var world: ZoneWorld
var npcs: NpcManager
var rng := RandomNumberGenerator.new()
var player: Player
var vehicles: Array[Vehicle] = []
## Npc → {phase, t, do, from, kind, lines…}
var _of := {}
## Zones que les promeneurs évitent : [{at, r, left}].
var dangers: Array[Dictionary] = []
## Pour le jeu, qui les vide : {kind: "mugged", npc, amount} | {kind: "held", npc} | {kind: "cars", at, why} | {kind: "body", npc}.
var events: Array[Dictionary] = []
## Encore inquiets : Npc → secondes.
var _wary := {}
## Marchands dehors et contacts qui se sont baissés : Npc → secondes.
var _ducking := {}
var _aim_at: Npc = null
var _aim_t := 0.0
var _look_t := 0.0


func _init(w: ZoneWorld, manager: NpcManager) -> void:
	world = w
	npcs = manager
	rng.randomize()


func has(n: Npc) -> bool:
	return _of.has(n)


func phase(n: Npc) -> String:
	return _of[n].phase if _of.has(n) else ""


## Les mains en l'air.
func held(n: Npc) -> bool:
	return _of.has(n) and _of[n].phase == "held"


func wary(n: Npc) -> bool:
	return _wary.has(n)


## Son caractère, toujours le même (0…1).
static func temper(n: Npc) -> float:
	return fposmod(n.id_number() * 0.6180339, 1.0)


# ————————————————————————— On entend, on voit —————————————————————————

## Il se passe quelque chose à `at`. radius : au plus loin (0 : la portée de ce genre de bruit). except : celui qu'on braque.
func heard(at: Vector2, kind: String, radius := 0.0, lines: Array = [], except: Npc = null) -> void:
	var def: Dictionary = DATA.KINDS[kind]
	var see: float = minf(def.see, radius) if radius > 0.0 else float(def.see)
	if not (def.danger as Array).is_empty():
		_mark(at, def.danger[0], def.danger[1])
	if lines.is_empty():
		lines = DATA.LINES[kind]
	if kind != "fuss" and world.halls.at(at) < 0:
		events.append({"kind": "cars", "at": at, "why": kind})
		_counters(at, see)
	for n: Npc in npcs.npcs:
		if n == except or not n.alive or not n.visible or n.police or n.state == Npc.State.FIXED or n.has_meta("heist_guard"):
			continue
		var d := n.pos2.distance_to(at)
		if d >= see or (n.has_meta("filmer") and d > 6.5):
			continue
		if _of.has(n):
			_again(n, _of[n], at, kind)
			continue
		if n.busy():
			continue
		if world.halls.at(n.pos2) >= 0 or n.state == Npc.State.SHOP:
			npcs._flee(n, at, lines, 3.0)
			continue
		var sees := d < 4.0 or world.clear_sight(n.pos2, at)
		if not sees and d > float(def.hear):
			continue
		var what := "fuss" if kind == "fuss" else ("blind" if not sees else ("near" if d < DATA.NEAR else "mid"))
		var act := _pick(DATA.CHOICE[what], n.rng.randf())
		if n.has_meta("worker") or n.has_meta("scene") or n.has_meta("gang") or n.has_meta("talk_lines") or n.state == Npc.State.BUS:
			# Il a un métier, un rôle : il file sans se cacher, et y reviendra.
			act = "run"
		_of[n] = {"phase": "wait", "t": rng.randf_range(DATA.DELAY[0], DATA.DELAY[1]) + d * DATA.DELAY_FAR + (0.0 if sees else DATA.DELAY_BLIND),
			"do": act, "from": at, "kind": kind, "lines": lines, "sees": sees}


## De nouveau : celui qui regardait détale, celui qui court repart de plus belle, celui qui est à terre y reste.
func _again(n: Npc, s: Dictionary, at: Vector2, kind: String) -> void:
	if s.phase == "held" or kind == "fuss":
		return
	s.from = at
	match String(s.phase):
		"look", "shock", "breath":
			_of[n] = {"phase": "wait", "t": rng.randf_range(DATA.DELAY[0], DATA.DELAY[1]), "do": "run", "from": at, "kind": kind, "lines": DATA.LINES[kind], "sees": true}
		"run":
			s.t = maxf(s.t, DATA.KINDS[kind].run[0])
		"duck":
			s.t = minf(s.t + 0.8, DATA.DUCK[1])
		"hidden":
			s.t = maxf(s.t, DATA.HIDDEN[0])


## Marchands et contacts à portée : dehors, ils se baissent où ils sont ; dans leur boutique, ils se cachent.
func _counters(at: Vector2, see: float) -> void:
	for shop: Dictionary in npcs.shop_life.shops:
		var it: Dictionary = shop.it
		var here: Variant = world.interior_at(at)
		var inside: bool = here != null and is_same(here, it)
		if inside:
			npcs.shop_life.scare(it, "blast", at)
		elif (it.door_outside as Vector2).distance_to(at) < DATA.SHOP_DOOR:
			npcs.shop_life.scare(it, "blast", at, DATA.SHOP_SCARED, true)
	for n: Npc in npcs.npcs:
		if n.state != Npc.State.FIXED or not n.alive or not n.visible or n.has_meta("scene") or n.has_meta("hands_up") or npcs.fright.has(n):
			continue
		if world.halls.at(n.pos2) >= 0 or world.interior_at(n.pos2) != null or n.pos2.distance_to(at) > see or n.model.hands().work != "":
			continue
		npcs.fright.start(n, "blast", at, Vector2.INF, true)
		_ducking[n] = rng.randf_range(DATA.STALL[0], DATA.STALL[1])


func _mark(at: Vector2, r: float, seconds: float) -> void:
	for d in dangers:
		if (d.at as Vector2).distance_to(at) < 6.0:
			d.at = at
			d.r = maxf(d.r, r)
			d.left = maxf(d.left, seconds)
			return
	dangers.append({"at": at, "r": r, "left": seconds})
	if dangers.size() > 6:
		dangers.pop_front()


## Le danger connu le plus proche de p (sinon, celui qu'on suppose).
func near_danger(p: Vector2, otherwise: Vector2) -> Vector2:
	var best := otherwise
	var bd := 30.0
	for d in dangers:
		if (d.at as Vector2).distance_to(p) < bd:
			bd = (d.at as Vector2).distance_to(p)
			best = d.at
	return best


## Un promeneur approche d'un endroit où l'on vient de tirer : il fait demi-tour.
func shy(n: Npc) -> void:
	for d in dangers:
		npcs._give_room(n, d.at, d.r)


static func _pick(parts: Dictionary, r: float) -> String:
	for k: String in parts:
		r -= float(parts[k])
		if r <= 0.0:
			return k
	return parts.keys()[0]


# ————————————————————————— Vivre sa peur —————————————————————————

func update(delta: float, who: Player, cars: Array[Vehicle]) -> void:
	player = who
	vehicles = cars
	for d in dangers.duplicate():
		d.left -= delta
		if d.left <= 0.0:
			dangers.erase(d)
	for n: Variant in _wary.keys():
		_wary[n] = float(_wary[n]) - delta
		if not is_instance_valid(n) or _wary[n] <= 0.0:
			_wary.erase(n)
	for n: Variant in _ducking.keys():
		_ducking[n] = float(_ducking[n]) - delta
		if not is_instance_valid(n):
			_ducking.erase(n)
		elif _ducking[n] <= 0.0:
			npcs.fright.calm(n)
			_ducking.erase(n)
	for n: Variant in _of.keys():
		if not is_instance_valid(n) or not n.alive:
			_of.erase(n)
			continue
		_live(n, _of[n], delta)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.35
		_look_around()


func face(n: Npc) -> String:
	return "angry" if held(n) and _of[n].who == "defy" else "fear"


## Les mains en l'air (pas celui qui tient tête, ni pendant qu'il tend son argent, ni recroquevillé).
func hands_up(n: Npc) -> bool:
	if not held(n) or _of[n].who in ["defy", "dash"]:
		return false
	return n.model.hands().work == "" and not (float(_of[n].gave) >= 0.0 and float(_of[n].gave) < 1.0)


## Il redevient comme avant (ou quelqu'un d'autre le mène).
func drop(n: Npc) -> void:
	if not _of.has(n):
		return
	_of.erase(n)
	if is_instance_valid(n):
		var hands := n.model.hands()
		if hands.work in ["duck", "scream", "cower", "argue"]:
			hands.work = ""
		hands.haste = 0.0
		if n.collision_mask != 0 and not n.collision_mask & Npc.LAYER:
			if _alone(n):
				n.collision_mask |= Npc.LAYER
			else:
				# Encore dans la cohue : la règle des passants coincés le lui rendra dans un instant.
				n.squeeze = maxf(n.squeeze, 0.6)
		if String(n.get_meta("mood", "")) == "fear":
			n.remove_meta("mood")


func _live(n: Npc, s: Dictionary, delta: float) -> void:
	s.t = float(s.t) - delta
	match String(s.phase):
		"wait":
			if n.busy() or n.has_meta("fright") or world.halls.at(n.pos2) >= 0:
				_of.erase(n)
			elif s.t <= 0.0:
				_begin(n, s)
			return
		"look", "shock", "breath":
			if n.state != Npc.State.IDLE:
				drop(n)
				return
			n.timer = 0.5
			if s.t <= 0.0:
				_go_on(n, s)
			return
	# Bousculé, frappé, monté dans un bus : ce n'est plus à nous.
	if n.state != Npc.State.FLEE:
		drop(n)
		return
	n.timer = 0.5
	match String(s.phase):
		"jolt":
			_turn(n, s.from, delta)
			if s.t <= 0.0:
				_act(n, s)
		"duck":
			n.model.hands().work = "duck"
			if s.t <= 0.0:
				_bolt(n, s)
		"freeze":
			n.model.hands().work = "scream" if temper(n) < 0.5 else "cower"
			_turn(n, s.from, delta)
			if s.t <= 0.0:
				_bolt(n, s)
		"hidden":
			n.model.hands().work = "cower"
			_turn(n, s.from, delta)
			if player.pos2.distance_to(n.pos2) < 3.2 and player.weapon != "fists" and player.vehicle == null:
				# Trouvé.
				n.say(n.pick_line(DATA.LINES.found), 1.6, true)
				s.from = player.pos2
				_bolt(n, s)
			elif s.t <= 0.0:
				_calm_down(n, s)
		"run":
			_run(n, s, delta)
		"held":
			_hold(n, s, delta)


func _turn(n: Npc, to: Vector2, delta: float) -> void:
	if to.distance_to(n.pos2) > 0.2:
		n.facing = rotate_toward(n.facing, (to - n.pos2).angle(), 11.0 * delta)


## Il vient de comprendre.
func _begin(n: Npc, s: Dictionary) -> void:
	if s.do == "look" or s.do == "shock":
		s.phase = s.do
		n.state = Npc.State.IDLE
		n.vel2 = Vector2.ZERO
		n.turn_to = s.from
		var span: Array = DATA.LOOK if s.do == "look" else DATA.BODY.shock
		s.t = rng.randf_range(span[0], span[1])
		n.timer = 0.5
		if s.do == "shock":
			n.model.hands().begin("startle")
			n.set_meta("mood", "fear")
			_cry(n, 0.3)
		if rng.randf() < 0.45:
			n.say(n.pick_line(DATA.LINES["look" if s.do == "look" else "body"]), 2.2, true)
		return
	n.state = Npc.State.FLEE
	n.threat = s.from
	n.timer = 0.5
	n.vel2 *= 0.3
	n.model.hands().begin("startle")
	s.phase = "jolt"
	s.t = rng.randf_range(DATA.JOLT[0], DATA.JOLT[1])
	# Tous ne crient pas : la rue resterait illisible.
	if rng.randf() < 0.3:
		n.say(n.pick_line(s.lines), 1.8, true)
	if s.kind != "fuss":
		_cry(n, 0.22)


func _cry(n: Npc, share: float) -> void:
	if rng.randf() < share and npcs.fright.cries.size() < 2:
		npcs.fright.cries.append([n.pos2, "cry_high" if n.look.get("fem", false) or n.look.has("lips") else "cry_low"])


func _act(n: Npc, s: Dictionary) -> void:
	match String(s.do):
		"duck":
			s.phase = "duck"
			s.t = rng.randf_range(DATA.DUCK[0], DATA.DUCK[1])
			return
		"freeze":
			s.phase = "freeze"
			s.t = rng.randf_range(DATA.FREEZE[0], DATA.FREEZE[1])
			return
		"hide":
			var spot := cover(n, s.from)
			if spot != Vector2.INF:
				_bolt(n, s)
				s.goal = spot
				s.hide = true
				return
	_bolt(n, s)


## Un endroit d'où l'on ne voit pas le danger, tout près et qu'il peut atteindre en courant : derrière une voiture, un mur.
func cover(n: Npc, from: Vector2) -> Vector2:
	var best := Vector2.INF
	var bs := INF
	for v in vehicles:
		if v is Boat or v.two_wheels or absf(v.speed) > 0.3 or v.pos2.distance_squared_to(n.pos2) > DATA.COVER * DATA.COVER:
			continue
		var away := (v.pos2 - from).normalized()
		# Du côté de la voiture opposé au danger, contre la tôle.
		var local := Vector2(away.dot(v.forward), away.dot(v.right_side()))
		var half := Vector2(float(v.spec.length), float(v.spec.width)) / 2.0 + Vector2(0.55, 0.55)
		var k := minf(half.x / maxf(absf(local.x), 0.01), half.y / maxf(absf(local.y), 0.01))
		var q := v.pos2 + away * k
		var d := q.distance_to(n.pos2)
		if d < bs and q.distance_to(from) > 4.0 and not world.blocked(q, 0.35) and world.clear_path(n.pos2, q, 0.3) and not Detour._crosses(v.to_local2(n.pos2), v.to_local2(q), half - Vector2(0.4, 0.4)):
			bs = d
			best = q
	if best != Vector2.INF:
		return best
	for ring: float in [4.0, 8.0]:
		for i in 10:
			var q := n.pos2 + Vector2.from_angle(TAU * i / 10.0 + temper(n)) * ring
			if q.distance_to(from) < n.pos2.distance_to(from) - 1.0 or world.blocked(q, 0.4) or world.net.on_street(q, 0.0, false) or world.clear_sight(q, from) or not world.clear_path(n.pos2, q, 0.3):
				continue
			return q
	return Vector2.INF


# ————————————————————————— Courir —————————————————————————

## Il s'enfuit loin de `from` pendant `seconds` (NpcManager._flee) ; ce qu'il faisait n'a plus d'importance.
func bolt(n: Npc, from: Vector2, seconds: float) -> void:
	if _of.has(n) and _of[n].phase == "run":
		_of[n].from = from
		_of[n].t = maxf(_of[n].t, seconds)
		return
	drop(n)
	_of[n] = {"phase": "run", "t": seconds, "from": from, "kind": "fuss", "lines": [], "do": "run", "short": true}
	_set_off(n, _of[n])


func _bolt(n: Npc, s: Dictionary) -> void:
	var span: Array = DATA.KINDS[s.kind].run
	s.phase = "run"
	s.t = rng.randf_range(span[0], span[1])
	n.model.hands().work = ""
	_set_off(n, s)


func _set_off(n: Npc, s: Dictionary) -> void:
	n.threat = s.from
	s.erase("node")
	s.erase("goal")
	s["hide"] = false
	s["was"] = n.pos2
	s["check"] = 0.5
	s["jam"] = 0
	s["straight"] = 0.0


## Il débouche au milieu de gens qui courent : on se faufile, personne n'est repoussé d'un coup.
func jostle(n: Npc) -> void:
	n.collision_mask &= ~Npc.LAYER
	for o: Npc in npcs.npcs:
		if _of.has(o) and _of[o].phase == "run" and o.pos2.distance_squared_to(n.pos2) < 0.8:
			o.collision_mask &= ~Npc.LAYER


## Personne ne le touche : on peut lui rendre son épaisseur sans qu'il soit repoussé d'un coup.
func _alone(n: Npc) -> bool:
	for o: Npc in npcs.npcs:
		if o != n and (o.collision_layer != 0 or o.has_meta("shopper")) and o.pos2.distance_squared_to(n.pos2) < 0.45:
			return false
	return true


func _run(n: Npc, s: Dictionary, delta: float) -> void:
	n.model.hands().work = ""
	n.model.hands().haste = 1.0
	s.check = float(s.check) - delta
	# Une poubelle, une voiture, quelqu'un devant lui : il le contourne tout de suite, d'un côté puis de l'autre.
	s.dodge = maxf(0.0, float(s.get("dodge", 0.0)) - delta)
	s.slow = float(s.get("slow", 0.0)) + delta if n.pos2.distance_to(s.get("last", Vector2.INF)) < 1.6 * delta * n.catch_up else 0.0
	s.last = n.pos2
	if s.slow > 0.1 and s.dodge <= 0.0:
		s.slow = 0.0
		s.dodge = 0.35
		s.side = -float(s.get("side", 1.0 if temper(n) < 0.5 else -1.0))
	if n.collision_mask != 0:
		# Dans la cohue, on se faufile entre les autres au lieu de rester épaule contre épaule.
		if s.dodge > 0.0:
			n.collision_mask &= ~Npc.LAYER
		elif not n.collision_mask & Npc.LAYER and _alone(n):
			n.collision_mask |= Npc.LAYER
	s.straight = maxf(0.0, float(s.straight) - delta)
	if s.check <= 0.0:
		s.check = 0.5
		if n.pos2.distance_to(s.was) < 0.7:
			s.jam = int(s.jam) + 1
			s.erase("goal")
			s.erase("node")
			if int(s.jam) == 1:
				s.straight = 0.5
			elif int(s.jam) > 2:
				# Acculé : il se recroqueville au lieu de courir contre le mur.
				s.phase = "hidden"
				s.t = rng.randf_range(2.0, 4.0)
				n.model.hands().haste = 0.0
				return
		s.was = n.pos2
		# Le danger s'est déplacé et lui barre la route : il change d'idée.
		var d0 := n.pos2.distance_to(s.from)
		if s.has("goal") and not s.hide and d0 < 14.0 and ((s.goal as Vector2) - n.pos2).normalized().dot(((s.from as Vector2) - n.pos2).normalized()) > 0.6:
			s.erase("goal")
			s.erase("node")
	if s.has("goal") and n.pos2.distance_to(s.goal) < 0.6:
		if s.hide:
			s.phase = "hidden"
			s.t = rng.randf_range(DATA.HIDDEN[0], DATA.HIDDEN[1])
			n.model.hands().haste = 0.0
			if rng.randf() < 0.25:
				n.say(n.pick_line(DATA.LINES.hidden), 1.8, true)
			return
		s.erase("goal")
	if not s.has("goal") and s.straight <= 0.0:
		_next(n, s)
	if s.t <= 0.0 or n.pos2.distance_to(s.from) > DATA.FAR:
		_calm_down(n, s)


## Le prochain point de trottoir, en s'éloignant ; s'il n'y en a pas, il court droit devant lui.
func _next(n: Npc, s: Dictionary) -> void:
	var from: Vector2 = s.from
	var best := ""
	var bs := -INF
	if s.has("node"):
		var here: Dictionary = world.nodes[s.node]
		for l: String in here.links:
			if l == s.get("came", "") or npcs.barred.has(s.node + "|" + l):
				continue
			var q: Vector2 = world.nodes[l].pos
			var score := q.distance_to(from) + n.rng.randf() * 5.0
			if score > bs and _leaves(n.pos2, q, from):
				bs = score
				best = l
		if best != "":
			s.came = s.node
	else:
		var near := []
		var c := Vector2i(floori(n.pos2.x / ZoneWorld.CELL), floori(n.pos2.y / ZoneWorld.CELL))
		for x in range(-2, 3):
			for y in range(-2, 3):
				for id: String in world._node_cells.get(c + Vector2i(x, y), []):
					var q: Vector2 = world.nodes[id].pos
					var way := q - n.pos2
					if way.length() < 1.0 or not _leaves(n.pos2, q, from):
						continue
					near.append([q.distance_to(from) - 0.35 * way.length() + n.rng.randf() * 3.0, id])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for i in mini(6, near.size()):
			if world.clear_path(n.pos2, world.nodes[near[i][1]].pos, 0.28):
				best = near[i][1]
				break
		s.came = ""
	if best == "":
		s.erase("node")
		s.straight = 0.7
		n.threat = from
		return
	s.node = best
	s.goal = (world.nodes[best].pos as Vector2) + Vector2(n.rng.randf() - 0.5, n.rng.randf() - 0.5) * 0.6


## Ce trajet ne le rapproche pas du danger, à aucun moment.
static func _leaves(here: Vector2, to: Vector2, from: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(from, here, to).distance_to(from) > here.distance_to(from) - 1.0


## Où il court (m/s) ; INF : tout droit, à l'opposé de n.threat (NpcManager s'en charge).
func run(n: Npc) -> Vector2:
	if not _of.has(n):
		return Vector2.INF
	var s: Dictionary = _of[n]
	if s.phase != "run":
		return Vector2.ZERO
	if not s.has("goal"):
		return Vector2.INF
	var way := ((s.goal as Vector2) - n.pos2).normalized()
	if s.get("dash", false):
		# Il court en zigzag.
		way = way.rotated(sin(float(s.t) * 5.0) * 0.45)
	if float(s.get("dodge", 0.0)) > 0.0:
		way = way.rotated(1.25 * float(s.side))
	return way * DATA.RUN * (0.92 + 0.18 * temper(n))


## Assez loin : il s'arrête, se retourne, reprend son souffle ; ou il sort de sa cachette.
func _calm_down(n: Npc, s: Dictionary) -> void:
	var worried: bool = s.kind != "fuss"
	var from: Vector2 = s.from
	drop(n)
	if worried:
		_wary[n] = rng.randf_range(DATA.WARY[0], DATA.WARY[1])
	_rejoin(n)
	if n.has_meta("worker") or n.has_meta("scene") or n.has_meta("gang") or s.get("short", false) or n.extra and not n.seen:
		return
	n.state = Npc.State.IDLE
	n.timer = 0.5
	n.turn_to = from
	_of[n] = {"phase": "breath", "t": rng.randf_range(DATA.BREATH[0], DATA.BREATH[1]), "from": from, "kind": s.kind, "lines": [], "do": ""}
	n.set_meta("mood", "fear")
	if rng.randf() < 0.3:
		n.say(n.pick_line(DATA.LINES.breath), 2.4, true)


func _rejoin(n: Npc) -> void:
	n.state = Npc.State.WALK
	n.target = world.nearest_node(n.pos2, true).id
	n.prev = ""


func _go_on(n: Npc, s: Dictionary) -> void:
	var was: String = s.phase
	drop(n)
	n.state = Npc.State.WALK
	n.timer = 0.0
	if was != "breath":
		_wary[n] = rng.randf_range(DATA.WARY[0], DATA.WARY[1]) * 0.5
		# Il s'en va, et pas du côté du bruit.
		npcs._give_room(n, s.from, 60.0)


# ————————————————————————— Braquer —————————————————————————

## Le joueur vise n (null : personne). gun : arme à feu ; sinon une batte, un couteau levé tout près.
func aimed(n: Npc, gun: bool, delta: float) -> void:
	if n != _aim_at:
		_aim_at = n
		_aim_t = 0.0
	if n == null or not is_instance_valid(n):
		return
	_aim_t += delta
	if held(n):
		_of[n].free = 0.0
		_of[n].gun = gun
		return
	if not n.alive or n.police or n.has_meta("heist_guard") or n.has_meta("scene") or n.has_meta("outlaw") or world.halls.at(n.pos2) >= 0:
		return
	var d := n.pos2.distance_to(player.pos2)
	if d > (DATA.AIM.gun if gun else DATA.AIM.blade):
		return
	var faces := absf(angle_difference(n.facing, (player.pos2 - n.pos2).angle())) < 1.9 or d < 1.6
	if _aim_t < (DATA.AIM.front if faces else DATA.AIM.back) + temper(n) * 0.2 or not world.clear_sight(n.pos2, player.pos2):
		return
	if n.has_meta("gang"):
		# On ne braque pas un membre de gang : il répond.
		if not n.busy():
			n.provoked = true
			n.threat = player.pos2
			n.state = Npc.State.FIGHT
			n.timer = 20.0
			n.say(n.pick_line(n.get_meta("defend")), 1.8, true)
			npcs._gang_defends(n, player.pos2)
		return
	if n.state == Npc.State.SHOP or n.has_meta("worker") or n.has_meta("talk_lines"):
		if not n.busy():
			npcs._flee(n, player.pos2, DATA.LINES.gun, 5.0)
		return
	if n.state in [Npc.State.KNOCKED, Npc.State.FIGHT, Npc.State.CHASE, Npc.State.BUS, Npc.State.WORK, Npc.State.FIXED]:
		return
	if n.state == Npc.State.FLEE and (n.get_meta("held_up", false) or d > 8.0):
		# Il court déjà, ou il a déjà donné : il ne s'arrête pas deux fois.
		return
	_hold_up(n, gun)


func _hold_up(n: Npc, gun: bool) -> void:
	drop(n)
	n.state = Npc.State.FLEE
	n.threat = player.pos2
	n.timer = 0.5
	n.vel2 = Vector2.ZERO
	var who: String
	if n.brave and (not gun or fposmod(temper(n) * 7.0, 1.0) < DATA.DEFY_GUN):
		who = "defy"
	else:
		who = _pick(DATA.TEMPER, temper(n))
	if n.get_meta("held_up", false) and who == "give":
		# Il n'a plus rien.
		who = "freeze"
	n.set_meta("held_up", true)
	_of[n] = {"phase": "held", "who": who, "t": 0.0, "from": player.pos2, "kind": "gun", "lines": [], "do": "", "free": 0.0, "gun": gun, "for": 0.0, "gave": -1.0}
	n.set_meta("mood", "" if who == "defy" else "fear")
	n.say(n.pick_line(DATA.LINES[who]), 2.4, true)
	if who != "defy":
		n.model.hands().begin("startle")
		_cry(n, 0.5 if who == "dash" else 0.15)
	events.append({"kind": "held", "npc": n})
	heard(n.pos2, "gun", 0.0, [], n)


func _hold(n: Npc, s: Dictionary, delta: float) -> void:
	s["for"] = float(s["for"]) + delta
	s.free = float(s.free) + delta
	var t: float = s["for"]
	var d := n.pos2.distance_to(player.pos2)
	s.from = player.pos2
	# Face à l'arme, mais de trois quarts vers la caméra (au sud) : sinon sa grosse tête cache ses mains.
	var way := (player.pos2 - n.pos2).angle()
	way += clampf(angle_difference(way, PI / 2.0), -DATA.AIM.turned, DATA.AIM.turned)
	n.facing = rotate_toward(n.facing, way, 11.0 * delta)
	var hands := n.model.hands()
	if s.who == "dash":
		if t > 0.45:
			s.dash = true
			_escape(n, s, false)
		return
	if s.who == "defy":
		hands.work = "argue" if t > 0.3 else ""
		if d < DATA.AIM.defy and t > 0.8 and player.vehicle == null:
			drop(n)
			n.provoked = true
			n.state = Npc.State.FIGHT
			n.timer = 20.0
			n.say(n.pick_line(NpcManager.LINES.fight), 1.8, true)
			return
		if s.free > DATA.AIM.free:
			drop(n)
			_rejoin(n)
			npcs._give_room(n, player.pos2, 30.0)
			_wary[n] = DATA.WARY[0]
			_tell(n, "threat", DATA.TELLS)
			return
		if t > DATA.AIM.defy_for and s.gun:
			# Le canon toujours sous le nez : il finit par lever les mains.
			s.who = "give"
			s["for"] = 0.6
			hands.work = ""
			n.set_meta("mood", "fear")
			n.say(n.pick_line(DATA.LINES.yield), 2.0, true)
		return
	if s.who == "freeze":
		hands.work = "cower" if t > 1.4 else ""
	if float(s.gave) >= 0.0:
		s.gave = float(s.gave) + delta
		if s.gave > 1.5:
			_escape(n, s, true)
		return
	if s.who == "give" and t > 1.0 and d < DATA.AIM.give and player.vehicle == null:
		s.gave = 0.0
		n.say(n.pick_line(DATA.LINES.giving), 2.2, true)
		var sum := wallet(n)
		hands.begin("give", Vector3.INF, func() -> void:
			if is_instance_valid(n) and n.alive:
				events.append({"kind": "mugged", "npc": n, "amount": sum}), 0.6)
		return
	if s.free > DATA.AIM.free or d > DATA.AIM.gun * 1.5 or player.vehicle != null or not player.alive:
		if rng.randf() < 0.5:
			n.say(n.pick_line(DATA.LINES.spared), 1.8, true)
		_escape(n, s, false)
	elif t > DATA.AIM.long + 4.0 * temper(n):
		s.dash = true
		n.say(n.pick_line(DATA.LINES.dash), 1.6, true)
		_escape(n, s, false)


## Ce qu'il a sur lui (toujours la même somme pour la même personne).
func wallet(n: Npc) -> int:
	var i := ZoneWorld.district_index(world.zone, n.pos2)
	var where: String = world.zone.districts[i].name if world.zone.has("districts") else ""
	return int(round(lerpf(DATA.WALLET[0], DATA.WALLET[1], fposmod(temper(n) * 13.0, 1.0)) * float(DATA.WALLET_IN.get(where, 1.0))))


## Il détale, et préviendra la police s'il en a le temps.
func _escape(n: Npc, s: Dictionary, robbed: bool) -> void:
	_bolt(n, s)
	if robbed:
		_tell(n, "mugging", 1.0)
	elif float(s["for"]) > 0.8:
		_tell(n, "threat", DATA.TELLS)


func _tell(n: Npc, crime: String, share: float) -> void:
	if temper(n) * 3.0 - floorf(temper(n) * 3.0) <= share:
		npcs.crimes.append({"kind": crime, "pos": n.pos2, "npc": n})


# ————————————————————————— Ce qu'on remarque en passant —————————————————————————

func _look_around() -> void:
	var down: Array[Npc] = []
	for n in npcs.npcs:
		if (n.state == Npc.State.DEAD or n.state == Npc.State.KNOCKED and n.timer > 0.4) and n.visible and world.halls.at(n.pos2) < 0:
			if not n.has_meta("lying"):
				n.set_meta("lying", 0)
				events.append({"kind": "body", "npc": n})
			if int(n.get_meta("lying")) < int(DATA.BODY.most):
				down.append(n)
		elif n.has_meta("lying"):
			n.remove_meta("lying")
	var shown: bool = player.alive and player.vehicle == null and player.weapon != "fists" and world.interior_at(player.pos2) == null
	if down.is_empty() and not shown:
		return
	for n in npcs.npcs:
		if not n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] or not npcs._idler(n) or _of.has(n) or n.has_meta("calling") or n.has_meta("scene") or n.has_meta("worker"):
			continue
		for b in down:
			var d := n.pos2.distance_to(b.pos2)
			if d > DATA.BODY.see or n.get_meta("saw", 0) == b.get_instance_id() or d > 5.0 and absf(angle_difference(n.facing, (b.pos2 - n.pos2).angle())) > 1.4 or not world.clear_sight(n.pos2, b.pos2):
				continue
			n.set_meta("saw", b.get_instance_id())
			b.set_meta("lying", int(b.get_meta("lying")) + 1)
			# L'assassin est encore là, l'arme à la main : on ne reste pas regarder.
			var killer := shown and player.pos2.distance_to(b.pos2) < 9.0
			_of[n] = {"phase": "wait", "t": rng.randf_range(DATA.BODY.delay[0], DATA.BODY.delay[1]), "do": "run" if killer else "shock",
				"from": player.pos2 if killer else b.pos2, "kind": "gun", "lines": DATA.LINES.body, "sees": true}
			break
		if _of.has(n) or not shown or n.has_meta("eyed"):
			continue
		var to := player.pos2 - n.pos2
		if to.length() < DATA.SHOWN and absf(angle_difference(n.facing, to.angle())) < 1.2 and world.clear_sight(n.pos2, player.pos2):
			n.set_meta("eyed", true)
			n.state = Npc.State.WALK
			npcs._give_room(n, player.pos2, DATA.SHOWN + 1.0)
			_wary[n] = maxf(float(_wary.get(n, 0.0)), 8.0)
			if n.rng.randf() < 0.5:
				n.say(n.pick_line(DATA.LINES.shown), 1.8)
