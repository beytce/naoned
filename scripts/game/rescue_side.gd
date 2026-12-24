class_name RescueSide
extends RefCounted
## La rue réagit (étape 41, lot C). Une voiture brûle, quelqu'un est à terre, une épave traîne : un passant appelle, et les
## pompiers, l'ambulance ou la dépanneuse viennent pour de bon. Autour, on s'arrête et on filme. Les caméras des
## carrefours aussi regardent. Réglages : data/rescue.gd ; ce que font les équipes : scripts/game/rescue/.

const R := preload("res://data/rescue.gd")
const CREWS := {"fire": preload("res://scripts/game/rescue/fire.gd"), "medic": preload("res://scripts/game/rescue/medic.gd"), "tow": preload("res://scripts/game/rescue/tow.gd")}

var g: Node
var p: Player
var rng := RandomNumberGenerator.new()
## Une équipe de chaque sorte au plus : {"fire": RescueUnit, …}
var units := {}
## Appels en cours : {kind, what (Vehicle ou Npc), at, t, who}
var calls: Array[Dictionary] = []
var crowd: StreetCrowd
var cams: StreetCams
var radio: CarRadio
var asleep := false
var _scan := 0.0
## Combien de fois on a essayé sans trouver de rue, par cible.
var _tries := {}
var _cold := {}


func _init(game: Node) -> void:
	g = game
	p = game.player
	rng.randomize()
	crowd = StreetCrowd.new()
	crowd.g = g
	crowd.p = p
	crowd.side = g.streets
	crowd.rescue = self
	crowd.id = "crowd"
	crowd.rng.randomize()
	cams = StreetCams.new(g)
	radio = CarRadio.new(g)
	g.police.on_crime = crime


# ————————————————————————— Tour de jeu —————————————————————————

func physics(delta: float) -> void:
	for kind: String in units.keys():
		var u: RescueUnit = units[kind]
		u.run(delta)
		if u.over:
			units.erase(kind)
			_free(u)
			u.clean()
	_works()
	crowd.step_all(delta)
	cams.physics(delta)
	radio.physics(delta)
	for c in calls.duplicate():
		_ringing(c, delta)
	_scan -= delta
	if _scan <= 0.0 and not asleep:
		_scan = 0.4
		_look_around(0.4)


## Ce qu'une équipe laisse derrière elle quand elle s'en va (ou renonce) : le corps qu'elle attendait s'efface.
func _free(u: RescueUnit) -> void:
	if u is MedicCrew and not (u as MedicCrew).gone_patient():
		_forget((u as MedicCrew).patient)


func _forget(n: Npc) -> void:
	if is_instance_valid(n):
		n.remove_meta("kept")
		n.set_meta("left", true)


func _look_around(dt: float) -> void:
	if g.races.busy() or g._interior != null and units.is_empty():
		return
	var here := p.pos2
	for v: Vehicle in g.vehicles:
		if v.pos2.distance_squared_to(here) > R.NEAR * R.NEAR or v is Boat:
			continue
		var hot: bool = v.burning or v.blaze > 0.2
		if hot:
			crowd.watch("fire%d" % v.get_instance_id(), v.pos2, 6.0, 4.5 if v.burning else 1.5)
			if not v.has_meta("saved") and v != p.driven:
				_call("fire", v, v.pos2)
		elif v.wrecked and not v.towed and not v == p.vehicle and not v.kind in ["own", "home"]:
			var k := v.get_instance_id()
			_cold[k] = float(_cold.get(k, 0.0)) + dt
			if _cold[k] > R.WRECK_WAIT and v.pos2.distance_to(here) < 60.0 and g.world.net.on_street(v.pos2, 2.5, true) and (g.police.stars == 0 or v.pos2.distance_to(here) > 30.0):
				_call("tow", v, v.pos2)
	if p.vehicle and p.vehicle.impact > 5.0:
		crowd.watch("crash", p.vehicle.pos2, 7.0, 2.0)
	for n: Npc in g.npcs.npcs:
		if n.state == Npc.State.FIGHT:
			crowd.watch("brawl", n.pos2, 4.0, 1.0)
		if n.state != Npc.State.DEAD or n.has_meta("left") or n.pos2.distance_squared_to(here) > R.NEAR * R.NEAR:
			continue
		if not n.has_meta("kept"):
			if n.dead_time > 3.0 or g.world.interior_at(n.pos2) != null or g.world.is_sea(n.pos2) or _waiting() >= 3:
				n.set_meta("left", true)
				continue
			n.set_meta("kept", true)
			n.set_meta("since", 0.0)
		n.set_meta("since", float(n.get_meta("since")) + dt)
		if float(n.get_meta("since")) > R.PATIENCE and not _served("medic", n):
			_forget(n)
			continue
		crowd.watch("body%d" % n.get_instance_id(), n.pos2, 4.0)
		# (Tant que ça chauffe autour du corps, personne n'envoie d'équipe.)
		if g.police.stars == 0 or n.pos2.distance_to(here) > 26.0 or float(n.get_meta("since")) > 25.0:
			_call("medic", n, n.pos2)
	for kind: String in units:
		var u: RescueUnit = units[kind]
		if u.phase in ["out", "work"]:
			crowd.watch("crew" + kind, u.target, 5.0, 1.5)


## Là où une équipe travaille, la circulation attend au lieu de doubler.
func _works() -> void:
	var out: Array[Vector2] = []
	for kind: String in units:
		var u: RescueUnit = units[kind]
		if kind != "convoy" and is_instance_valid(u.v) and (u.phase != "leave" or u.v.pos2.distance_to(u.target) < 22.0):
			out.append(u.target)
	g.traffic.works = out


func _waiting() -> int:
	var k := 0
	for n: Npc in g.npcs.npcs:
		if n.has_meta("kept"):
			k += 1
	return k


func _served(kind: String, what: Object) -> bool:
	return units.has(kind) and (units[kind] as RescueUnit).get("patient") == what


# ————————————————————————— Appeler —————————————————————————

func _call(kind: String, what: Object, where: Vector2) -> void:
	if units.has(kind) or calls.any(func(c: Dictionary) -> bool: return c.kind == kind):
		return
	if int(_tries.get(what.get_instance_id(), 0)) >= 3:
		return
	var c := {"kind": kind, "what": what, "at": where, "t": float(R.UNITS[kind].call), "who": null}
	# Un passant sort son téléphone (la dépanneuse, c'est la police municipale qui l'envoie).
	if kind != "tow":
		var bd := 26.0
		for n: Npc in g.npcs.npcs:
			var d := n.pos2.distance_to(where)
			if d < bd and d > 4.0 and n.alive and not n.police and not n.has_meta("calling") and not n.has_meta("worker") and n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.FLEE]:
				bd = d
				c.who = n
		if c.who:
			(c.who as Npc).set_meta("calling", true)
			(c.who as Npc).set_meta("helping", true)
			(c.who as Npc).say("Allô, les pompiers ?" if kind == "fire" else "Une ambulance, vite !", 2.6, true)
	calls.append(c)


func _ringing(c: Dictionary, delta: float) -> void:
	c.t -= delta
	if is_instance_valid(c.what) and c.what is Npc:
		c.at = (c.what as Npc).pos2
	if c.t > 0.0 and is_instance_valid(c.what):
		return
	calls.erase(c)
	if is_instance_valid(c.who):
		(c.who as Npc).remove_meta("calling")
		(c.who as Npc).remove_meta("helping")
	if is_instance_valid(c.what):
		if not start(c.kind, c.what, c.at):
			var k: int = (c.what as Object).get_instance_id()
			_tries[k] = int(_tries.get(k, 0)) + 1


## Une équipe part. Vrai : une rue mène jusque-là.
func start(kind: String, what: Object, where: Vector2) -> bool:
	if units.has(kind):
		return false
	var u: RescueUnit = CREWS[kind].new()
	u.g = g
	u.p = p
	u.side = g.streets
	u.rescue = self
	u.rng.seed = rng.randi()
	match kind:
		"fire":
			# Une voiture, ou une pompe de la station (FuelStop.Blaze).
			if what is Vehicle:
				(u as FireCrew).car = what
			else:
				(u as FireCrew).pump = what
		"medic": (u as MedicCrew).patient = what
		"tow": (u as TowCrew).wreck = what
	if not u.send(kind, where):
		return false
	units[kind] = u
	return true


## Le feu est éteint ; car peut ne plus exister.
func fire_out(car: Vehicle, _at: Vector2) -> void:
	if car != null and is_instance_valid(car):
		car.set_meta("saved", true)
		if not car.burnt:
			g.hud.toast("Les pompiers l'ont sauvée à temps.", 2.6)


## Le blessé part avec l'ambulance.
func taken_away(n: Npc) -> void:
	if is_instance_valid(n):
		g.npcs.remove(n)


# ————————————————————————— Ce que fait le joueur —————————————————————————

func crime(kind: String, pos: Vector2) -> void:
	if asleep:
		return
	news(kind)
	crowd.crime_seen(kind, pos)
	cams.crime(kind, pos)


## La radio en parlera.
func news(kind: String) -> void:
	radio.tell(kind)


func strike(from: Vector2, facing: float, traces: Array, weapon: String) -> void:
	cams.strike(from, facing, traces, weapon)


func context() -> Array:
	return crowd.grab_context()


func action() -> bool:
	if crowd.grab_context().is_empty():
		return false
	crowd.grab()
	return true


## Essais (commandes « rescue … ») : provoque la situation tout de suite.
func trial(what: String, arg := "") -> void:
	asleep = false
	match what:
		"fire", "tow":
			var best: Vehicle = null
			for v: Vehicle in g.vehicles:
				if v == p.vehicle or v is Boat or v.two_wheels or v.wrecked or v.police:
					continue
				if best == null or v.pos2.distance_squared_to(p.pos2) < best.pos2.distance_squared_to(p.pos2):
					best = v
			if best:
				if best.kind == "parked":
					g.parked.release(best)
				g.traffic.release(best)
				best.kind = "extra"
				best.driver = {}
				best.health = 0.0
				if what == "tow":
					best.burnt = true
				elif arg == "wreck":
					best.burnt = true
					best.blaze = 1.0
				else:
					best.fire = 0.0
		"medic":
			var one: Npc = null
			for n: Npc in g.npcs.npcs:
				if n.alive and not n.police and not n.has_meta("worker") and n.state != Npc.State.FIXED and (one == null or n.pos2.distance_squared_to(p.pos2) < one.pos2.distance_squared_to(p.pos2)):
					one = n
			if one:
				g.npcs.hurt(one, 999.0, one.pos2 + Vector2(1, 0), false, 0.0, false)
		"film":
			crowd.crime_seen("gunfire", p.pos2, true)
		"radio":
			radio._switch(int(arg))
		"off":
			reset()


# ————————————————————————— Affichage et sons —————————————————————————

func draw(delta: float) -> void:
	for kind: String in units:
		(units[kind] as RescueUnit).draw(delta)
	cams.draw(delta)
	var near := {"fire": INF, "medic": INF}
	var flames := INF
	var water := INF
	for kind: String in units:
		var u: RescueUnit = units[kind]
		if u.wail() != "":
			near[u.wail()] = u.v.pos2.distance_to(p.pos2)
		if u is FireCrew and (u as FireCrew)._water > 0.4:
			water = u.target.distance_to(p.pos2)
	# Un véhicule de secours que le joueur conduit, sirène allumée.
	if p.driven and p.driven.siren and p.driven.spec.get("rescue", false):
		near["fire" if p.driven.style == "pompiers" else "medic"] = 0.0
	for v: Vehicle in g.vehicles:
		if v.burning or v.blaze > 0.05:
			flames = minf(flames, v.pos2.distance_to(p.pos2))
	g.sound.drone("siren_fire", near.fire, -13.0, 75.0)
	g.sound.drone("siren_medic", near.medic, -14.0, 75.0)
	g.sound.drone("fire_crackle", flames, -9.0, 32.0)
	g.sound.drone("water_jet", water, -10.0, 34.0)


## Points bleus de la mini-carte : les véhicules de secours en route.
func marks() -> Array:
	var out := []
	for kind: String in units:
		var u: RescueUnit = units[kind]
		if is_instance_valid(u.v):
			out.append(u.v.pos2)
	return out


func reset() -> void:
	for kind: String in units.keys():
		var u: RescueUnit = units[kind]
		units.erase(kind)
		_free(u)
		u.clean()
	for c in calls:
		if is_instance_valid(c.who):
			(c.who as Npc).remove_meta("calling")
	calls.clear()
	crowd.clear_all()
	cams.reset()
