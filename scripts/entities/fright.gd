class_name Fright
extends RefCounted
## La peur dans une grande salle : chacun sursaute, crie ou se jette à terre, puis court dehors ou va se cacher et n'en
## bouge plus. Les casses (Infiltration) et les villas disent qui a peur, de quoi, et par où sortir ; ici, ce que fait
## chacun. Logique seule (les gestes sont dans FigureMoments) ; réglages : data/fright.gd.

const DATA := preload("res://data/fright.gd")

var world: ZoneWorld
var npcs: NpcManager
var rng := RandomNumberGenerator.new()
## Npc → {why, phase, t, from (le danger), out (par où sortir, INF : se cacher), spot, after (appelé avant la fuite), run}
var _of := {}
## Cris à jouer : [où, "cry_high" | "cry_low"] ; vidé par le jeu.
var cries := []
## Ceux qui viennent de nous repérer : Npc → secondes restantes du « ! » au-dessus de leur tête.
var spotters := {}


func _init(w: ZoneWorld, manager: NpcManager) -> void:
	world = w
	npcs = manager


static func able(n: Variant) -> bool:
	return n != null and is_instance_valid(n) and (n as Npc).alive and (n as Npc).visible and not (n as Npc).state in [Npc.State.KNOCKED, Npc.State.DEAD]


func has(n: Npc) -> bool:
	return _of.has(n)


## La peur le prend. out : par où il s'enfuit ; stay : il se cache où il est ; after : ce qui le fait sortir autrement (client
## d'une file, mené par ShopLife).
func start(n: Npc, why: String, from: Vector2, out := Vector2.INF, stay := false, after := Callable()) -> void:
	if not able(n):
		return
	if _of.has(n):
		if why == "blast" and _of[n].why != "blast":
			_of.erase(n)
		else:
			return
	var d: Array = DATA.DELAY[why]
	n.set_meta("fright", why)
	_of[n] = {"why": why, "phase": "wait", "t": rng.randf_range(d[0], d[1]), "from": from, "out": out, "stay": stay, "after": after, "spot": Vector2.INF}


func calm(n: Npc) -> void:
	if not _of.has(n):
		return
	_drop(n)
	if is_instance_valid(n):
		n.remove_meta("mood")


func _drop(n: Npc) -> void:
	_of.erase(n)
	if is_instance_valid(n):
		n.model.hands().work = ""
		n.model.hands().haste = 0.0
		if n.has_meta("fright"):
			n.remove_meta("fright")


## « ! » au-dessus de lui : il vient de nous voir.
func spot(n: Npc) -> void:
	spotters[n] = DATA.MARK


## Le souffle jette à terre ceux qu'il touche vraiment (personne n'est blessé).
func thrown(all: Array, at: Vector2) -> void:
	for n in all:
		if able(n) and (n as Npc).state != Npc.State.FIXED and (n as Npc).pos2.distance_to(at) < DATA.THROWN and world.clear_sight(at, n.pos2):
			var k := 1.0 - (n as Npc).pos2.distance_to(at) / DATA.THROWN
			n.remove_meta("seated")
			n.state = Npc.State.KNOCKED
			n.struck = "blast"
			n.timer = DATA.THROWN_TIME + rng.randf() * 0.8
			npcs.knock_flight(n, (n.pos2 - at).normalized() * (2.5 + 5.0 * k), 2.0 + 3.0 * k)


func clear() -> void:
	for n: Variant in _of.keys():
		if is_instance_valid(n):
			calm(n)
	_of.clear()


func update(delta: float) -> void:
	for n: Variant in spotters.keys():
		spotters[n] = float(spotters[n]) - delta
		if spotters[n] <= 0.0 or not able(n):
			spotters.erase(n)
	for n: Variant in _of.keys():
		if not is_instance_valid(n) or not n.alive:
			_of.erase(n)
			continue
		_live(n, _of[n], delta)


func _live(n: Npc, s: Dictionary, delta: float) -> void:
	if n.has_meta("hands_up"):
		# On le braque : il ne pense plus qu'à lever les mains.
		_drop(n)
		return
	if n.state == Npc.State.KNOCKED:
		# Jeté à terre par le souffle : la suite quand il se relève.
		if s.phase != "hide":
			s.phase = "up"
		n.model.hands().work = ""
		return
	var hands := n.model.hands()
	s.t = float(s.t) - delta
	var gone_by := (n.pos2 - (s.from as Vector2))
	match String(s.phase):
		"wait":
			if s.t > 0.0:
				return
			_startle(n, s)
		"jolt":
			_still(n)
			if s.t > 0.0:
				return
			if s.why == "blast":
				hands.work = "duck"
				s.phase = "down"
				s.t = rng.randf_range(DATA.DOWN[0], DATA.DOWN[1])
			elif rng.randf() < DATA.SCREAM:
				hands.work = "scream"
				s.phase = "down"
				s.t = rng.randf_range(DATA.SCREAM_TIME[0], DATA.SCREAM_TIME[1])
			else:
				_away(n, s)
		"down":
			_still(n)
			if s.t <= 0.0:
				_away(n, s)
		"up":
			_away(n, s)
		"run":
			var to: Vector2 = s.out if s.out != Vector2.INF else s.spot
			hands.work = ""
			hands.haste = 1.0
			if n.pos2.distance_to(s.get("was", Vector2.INF)) > 0.25:
				s.was = n.pos2
				s.slow = 0.0
			s.slow = float(s.get("slow", 0.0)) + delta
			# Arrivé, ou coincé derrière un meuble : il ne court pas sur place.
			if n.pos2.distance_to(to) < 0.5 or s.t <= 0.0 or s.slow > (1.2 if s.out != Vector2.INF else 0.4):
				hands.haste = 0.0
				if s.out != Vector2.INF and n.pos2.distance_to(to) < 2.0:
					_drop(n)
					n.set_meta("fled", true)
					# Il est dehors : il ne bouche pas la porte à ceux qui entrent.
					n.collision_layer = 0
					n.collision_mask = 0
					npcs.set_present(n, false)
					return
				s.phase = "hide"
				n.facing = (-gone_by).angle()
				return
			var way := world.halls.toward(n.pos2, to) - n.pos2
			n.vel2 = n.vel2.lerp(way.normalized() * DATA.RUN, 1.0 - exp(-8.0 * delta))
			n.facing = rotate_toward(n.facing, n.vel2.angle(), 11.0 * delta)
			n.step_move(delta)
		"hide":
			_still(n)
			hands.work = "cower"


func _still(n: Npc) -> void:
	n.vel2 = Vector2.ZERO


func _startle(n: Npc, s: Dictionary) -> void:
	n.set_meta("mood", "fear")
	n.remove_meta("seated")
	n.model.hands().work = ""
	n.model.hands().begin("startle")
	s.phase = "jolt"
	s.t = DATA.JOLT[s.why]
	n.facing = ((s.from as Vector2) - n.pos2).angle() if (s.from as Vector2).distance_to(n.pos2) > 0.2 else n.facing
	if rng.randf() < 0.55:
		n.say(n.pick_line(DATA.LINES[s.why]), 1.8, true)
	if cries.size() < 3:
		cries.append([n.pos2, "cry_high" if n.look.get("fem", false) or n.look.has("lips") else "cry_low"])


## Il file : dehors, à l'abri, ou il reste caché là.
func _away(n: Npc, s: Dictionary) -> void:
	n.model.hands().work = ""
	if (s.after as Callable).is_valid():
		_drop(n)
		(s.after as Callable).call()
		return
	s.t = 14.0
	if s.out == Vector2.INF:
		if s.stay:
			s.phase = "hide"
			return
		s.spot = world.halls.shelter(n.pos2, s.from)
	elif rng.randf() < 0.4:
		n.say(n.pick_line(DATA.LINES.run), 1.6, true)
	s.phase = "run"
