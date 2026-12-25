class_name TowJob
extends StreetScene
## Le dépannage (étape 41, lot F), pour Toinette, devant la Carrosserie : aller chercher une voiture avec la dépanneuse,
## l'accrocher, la ramener sans choc. Tantôt une panne (le client monte à côté et commente la conduite), tantôt une voiture
## mal garée (son propriétaire accourt et propose un billet pour qu'on la repose). Textes et tarifs : TOW dans data/jobs.gd.

const JOB := preload("res://data/jobs.gd").TOW

var hook: TowHook
## "stuck" (en panne, avec son client) ou "blocked" (mal garée).
var sort := "stuck"
var car: Vehicle
var client: Npc
var ride: Passenger
var base := Vector2.ZERO
var bumps := 0
var _health := Vector2.ZERO
var _sore := 0.0
var _talk := 6.0
var _said := 0
var _smoke := 0.0
var _start := Vector2.INF
var _bought := false
var _shut := false
## Le client rentre à pied : il ne sera pas à l'arrivée.
var _walks := false


## Monte l'affaire et renvoie le boulot ({} : pas d'endroit libre). wish : une sorte imposée (essais).
func begin(from: Vector2, wish := "") -> Dictionary:
	id = "tow_job"
	base = from
	hook = g.coups.tow
	sort = wish if wish != "" else ("blocked" if rng.randf() < 0.42 else "stuck")
	var spot := StreetSpots.find(g, {"where": "road", "near": JOB.near, "far": JOB.far}, rng)
	if spot.is_empty():
		return {}
	var dir: Vector2 = spot.dir
	var stuck := sort == "stuck"
	at = (spot.at as Vector2) + spot.right * (float(spot.half) - (1.15 if stuck else 0.2))
	side.clear_bays(at, 10.0)
	var styles: Array = JOB.styles[sort]
	car = side.car(styles[rng.randi() % styles.size()], JOB.colors[rng.randi() % JOB.colors.size()], at, dir.angle() + (0.0 if stuck else 0.34), "la voiture en panne" if stuck else "la voiture mal garée")
	cars.append(car)
	if stuck:
		car.health = 38.0
		car.hood = 1.0
		client = actor(g.world.free_spot(_nose()), look(), "Automobiliste", (-dir).angle())
	var where := "%s, %s" % [String(g.world.net.streets[spot.street].get("name", "la rue")), String(g.CITY.district_at(g.ZONE, at))]
	go("fetch")
	return {"kind": "tow", "from": base, "goal": at, "text": "", "place": where, "time_left": JOB.time, "pay": JOB.pay[sort], "offer": JOB.offer[sort] % [where, JOB.pay[sort]]}


func _nose() -> Vector2:
	return car.pos2 + car.forward * (float(car.spec.length) / 2.0 + 0.55)


func mark() -> Vector2:
	return car.pos2 if is_instance_valid(car) else at


func _job() -> Dictionary:
	return g.jobs.active if g.jobs.active.get("kind", "") == "tow" else {}


func _hooked() -> bool:
	return hook.held == "car" and hook.link != null and hook.link.fine() and hook.link.load == car


func _lifted() -> bool:
	return _hooked() and hook.slack <= 0.05 and hook.link.up > 0.95


func _tell(text: String, where: Vector2) -> void:
	var j := _job()
	if not j.is_empty():
		j.text = text
		j.goal = where
	goal = where


## La dépanneuse la plus proche du joueur, libre ou qu'il conduit.
func _truck_at() -> Vector2:
	var best := base
	var bd := INF
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and not v.wrecked and v.kind != "rescue" and (v == p.vehicle or v.driver.is_empty()) and v.pos2.distance_to(p.pos2) < bd:
			bd = v.pos2.distance_to(p.pos2)
			best = v.pos2
	return best


func run(delta: float) -> void:
	t += delta
	pt += delta
	people.assign(people.filter(func(n) -> bool: return is_instance_valid(n)))
	for n in people:
		hold(n)
	if phase == "over":
		_leave(delta)
		return
	if _job().is_empty():
		# Abandon, arrestation, temps écoulé : le jeu l'a déjà dit.
		_end()
		return
	if not is_instance_valid(car) or car.burnt or car.burning:
		_lose(JOB.lost.wreck if is_instance_valid(car) else JOB.lost.gege)
		return
	if p.vehicle == car:
		if client and ride == null:
			say(client, "Eh ! Au voleur !", 3.0)
		_lose(JOB.lost.taken)
		return
	if client and is_instance_valid(client) and (not client.alive or client.busy()) and ride == null:
		_lose(JOB.lost.client)
		return
	if ride:
		ride.step(delta)
		if ride.done():
			_boarded()
		elif ride.phase == "walk" and (ride.late > 9.0 or phase == "unhook"):
			_stays()
	_steam(delta)
	match phase:
		"fetch": _fetch(delta)
		"hook": _hooking(delta)
		"drive": _drive(delta)
		"unhook": _unhook(delta)
		"sold": _sold(delta)


func _steam(delta: float) -> void:
	_smoke -= delta
	if sort == "stuck" and not _shut and _smoke < 0.0 and ViewFrame.shows(car.pos2):
		_smoke = 0.55
		g.effects.smoke_puff(car.pos2 + car.forward * (float(car.spec.length) / 2.0 - 0.7), g._ground_at(car.pos2) + 0.9, 0.7)


# ————————————————————————— Aller chercher —————————————————————————

func _fetch(delta: float) -> void:
	var truck := p.vehicle if p.vehicle and p.vehicle.style == "depanneuse" else null
	var close := p.pos2.distance_to(car.pos2)
	if truck or close < 22.0:
		_tell(("la panne, %s" if sort == "stuck" else "la voiture mal garée, %s") % _job().place, car.pos2)
	else:
		_tell("prends la dépanneuse", _truck_at())
	if client:
		if close < 26.0:
			client.model.hands().work = "hail" if close > 7.0 else ""
			still(client, delta)
			face(client, p.pos2, delta)
			if fmod(t, 7.0) < delta:
				say(client, JOB.say.call[rng.randi() % JOB.say.call.size()], 3.2, false)
		else:
			client.model.hands().work = "mend"
			if step(client, _nose(), 1.6, delta, 0.3):
				face(client, car.pos2, delta)
	if hook.held == "hand" or _hooked():
		_engage()


func _engage() -> void:
	engaged = true
	if client:
		client.model.hands().work = ""
	go("hook")


func _hooking(delta: float) -> void:
	if hook.held == "":
		_tell("prends le crochet, à l'arrière de la dépanneuse", _truck_at())
	elif hook.held == "hand":
		_tell("accroche le câble à la voiture", car.pos2)
	elif not _lifted():
		_tell("treuille-la, à l'arrière de la dépanneuse", hook.truck.pos2)
	if client and ride == null:
		_shut_hood(delta)
	if _lifted():
		if client:
			ride = Passenger.new(g)
			ride.get_in(client, hook.truck)
			say(client, JOB.say.board[rng.randi() % JOB.say.board.size()], 3.0, false)
		_start = hook.truck.pos2
		_health = Vector2(car.health, hook.truck.health)
		go("drive")


## Il referme son capot, puis se range sur le trottoir.
func _shut_hood(delta: float) -> void:
	if not _shut:
		var by := _nose() + car.right_side() * 0.35
		if step(client, by, 2.4, delta, 0.35) or pt > 4.0:
			face(client, car.pos2, delta, 12.0)
			if client.model.hands().quiet():
				_shut = true
				var lid := car.pos2 + car.forward * (float(car.spec.length) / 2.0 - 0.35)
				client.model.hands().begin("grab", here(lid, 1.0), func() -> void:
					if is_instance_valid(car):
						car.hood = 0.0
						g.city_audio.play_at("boot_close", car.pos2, -6.0, p.pos2, 30.0))
		return
	if client.model.hands().quiet() and step(client, car.pos2 + car.right_side() * (float(car.spec.width) / 2.0 + 1.5), 2.0, delta, 0.4):
		face(client, p.pos2, delta)


## Il n'arrive pas à la portière, ou l'on est reparti sans lui : il rentrera à pied. Le travail, lui, continue.
func _stays() -> void:
	var n := ride.npc
	ride = null
	client = null
	_walks = true
	if n and is_instance_valid(n):
		n.collision_layer = Npc.LAYER
		n.collision_mask = 1 | Vehicle.LAYER
		say(n, JOB.say.walks[rng.randi() % JOB.say.walks.size()], 3.4, false)
		n.model.hands().begin("wave")
		release(n)


func _boarded() -> void:
	var how := ride.phase
	var n := ride.npc
	ride = null
	client = n if how == "on_foot" else null
	if how == "on_foot":
		people = [n]
		if phase == "unhook":
			_pay_day()


# ————————————————————————— Ramener —————————————————————————

func _drive(delta: float) -> void:
	if not _hooked():
		if ride and ride.npc:
			client = ride.npc
			ride = null
		_start = Vector2.INF
		go("hook")
		return
	var truck := hook.truck
	_tell("ramène-la à la Carrosserie", base)
	_shocks(delta, truck)
	_talk -= delta
	if _talk < 0.0 and not truck.passenger.is_empty() and p.vehicle == truck and _said < JOB.say.road.size():
		_talk = 11.0
		truck.say("— " + String(JOB.say.road[_said]), 4.0)
		_said += 1
	if sort == "blocked":
		_owner(delta, truck)
	if phase == "drive" and minf(car.pos2.distance_to(base), truck.pos2.distance_to(base)) < JOB.reach and absf(truck.speed) < 0.6:
		go("unhook")


## Chaque coup compte : la prime fond.
func _shocks(delta: float, truck: Vehicle) -> void:
	_sore = maxf(0.0, _sore - delta)
	var now := Vector2(car.health, truck.health)
	if (_health.x - now.x > 1.0 or _health.y - now.y > 2.0) and _sore <= 0.0:
		_sore = 2.5
		bumps += 1
		if not truck.passenger.is_empty():
			truck.say("— " + String(JOB.say.shock[rng.randi() % JOB.say.shock.size()]), 2.6)
	_health = now


func _unhook(delta: float) -> void:
	var truck := hook.truck if hook.truck else null
	if _hooked():
		_tell("décroche-la, à l'arrière de la dépanneuse", truck.pos2)
		if minf(car.pos2.distance_to(base), truck.pos2.distance_to(base)) > JOB.reach + 6.0:
			go("drive")
		return
	if car.pos2.distance_to(base) > JOB.reach + 8.0:
		_lose(JOB.lost.dropped)
		return
	_tell("c'est fait", base)
	if ride:
		return
	if sort == "stuck" and client == null and not _walks:
		# Le client descend, fait le tour et vient remercier.
		var by: Vehicle = null
		for v: Vehicle in g.vehicles:
			if v.style == "depanneuse" and not v.passenger.is_empty() and v.pos2.distance_to(base) < 30.0:
				by = v
		if by:
			ride = Passenger.new(g)
			ride.car = by
			people = [ride.get_out("Automobiliste")]
			return
	_pay_day()


func _pay_day() -> void:
	var clean := bumps == 0
	var j := _job()
	j.pay = int(j.pay) + (int(JOB.bonus) if clean else 0)
	if client and is_instance_valid(client):
		client.turn_to = p.pos2
		client.model.hands().begin("thank")
		client.model.vital().feel("happy" if clean else "")
		say(client, JOB.say.thanks[0 if clean else 1], 4.0, false)
	g._job_event(g.jobs.tow_done(JOB.thanks.clean if clean else JOB.thanks.bumped))
	won = true
	_end()


# ————————————————————————— Le propriétaire de la voiture mal garée —————————————————————————

## Il sort d'un immeuble hors de la vue, court derrière, et propose un billet si l'on s'arrête.
func _owner(delta: float, truck: Vehicle) -> void:
	if client == null:
		if pt < 1.2 or has_meta("owner"):
			return
		var spot := _corner(truck.pos2)
		if spot == Vector2.INF:
			return
		set_meta("owner", true)
		client = actor(spot, look(), "Le propriétaire", (truck.pos2 - spot).angle())
		say(client, JOB.say.owner[0], 3.4, false)
		return
	if ride:
		return
	var d := client.pos2.distance_to(truck.pos2)
	if d > 46.0 or _said > 3 and truck.speed > 6.0 and d > 18.0:
		# À bout de souffle : il renonce.
		client.model.hands().begin("despair")
		say(client, JOB.say.owner[3], 3.0, false)
		var n := client
		client = null
		release(n)
		return
	var me := p.pos2
	var gap := 1.7 if p.vehicle == null else 2.6
	if absf(truck.speed) < 1.0 and client.pos2.distance_to(me) < gap + (0.8 if p.vehicle else 0.45):
		still(client, delta)
		face(client, me, delta)
		if client.model.hands().quiet() and client.model.hands().work == "":
			client.model.hands().begin("plead")
	else:
		follow(client, me, delta, gap, 7.6)
	_talk -= delta
	if _talk < 0.0:
		_talk = 4.6
		_said += 1
		var close := absf(truck.speed) < 1.0 and d < 8.0
		say(client, JOB.say.owner[2] % JOB.bribe if close else JOB.say.owner[1], 3.6, false)
		if not close:
			client.model.hands().begin("fist")


func _corner(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	for k: String in g.world.nodes:
		var q: Vector2 = g.world.nodes[k].pos
		var d := q.distance_to(from)
		if d > 12.0 and d < 48.0 and d < bd and not ViewFrame.shows(q) and not g.world.blocked(q, 0.45):
			bd = d
			best = q
	return best


func context() -> Array:
	if phase == "drive" and sort == "blocked" and client and ride == null and near(client, 2.4) and free_hands():
		return ["Accepter", "Prendre ses %d € et reposer la voiture" % JOB.bribe]
	return []


func action() -> void:
	_bought = true
	p.facing = (client.pos2 - p.pos2).angle()
	reward(client, JOB.bribe, JOB.say.deal, false)
	go("sold")


func _sold(delta: float) -> void:
	if client == null or ride:
		return
	still(client, delta)
	if _hooked():
		_tell("décroche sa voiture", hook.truck.pos2)
		face(client, p.pos2, delta)
		if pt > 60.0 or hook.truck.pos2.distance_to(client.pos2) > 30.0:
			_lose(JOB.lost.cheat)
		return
	# Elle est par terre : il remonte dedans.
	ride = Passenger.new(g)
	ride.get_in(client, car, 0)
	_lose(JOB.lost.sold)


# ————————————————————————— Fin —————————————————————————

func _lose(reason: String) -> void:
	g._job_event_if(g.jobs.farm_failed(reason) if not _job().is_empty() else {})
	_end()


func _end() -> void:
	goal = Vector2.INF
	over = true
	if ride and phase != "sold":
		if ride.npc and is_instance_valid(ride.npc):
			client = ride.npc
			client.collision_layer = Npc.LAYER
			client.collision_mask = 1 | Vehicle.LAYER
		ride = null
	go("over")


## Tout reste en place tant qu'on regarde ; ensuite, chacun repart.
func _leave(delta: float) -> void:
	if ride:
		ride.step(delta)
		if ride.done():
			ride = null
			client = null
			people.clear()
	elif client and is_instance_valid(client):
		if calm(client):
			still(client, delta)
			if pt > 5.0 and client.model.hands().quiet():
				release(client)
				client = null


func finished() -> bool:
	return over and ride == null and pt > 6.0 and (not is_instance_valid(car) or not ViewFrame.shows(car.pos2) and car != p.vehicle)


## Après la mise en place des figurines.
func draw(_delta: float) -> void:
	if ride:
		ride.draw()


func gone() -> void:
	for n in people.duplicate():
		if is_instance_valid(n):
			release(n)
	# Le client encore assis dans la dépanneuse s'en va avec l'affaire.
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and not v.passenger.is_empty() and v != p.vehicle and not ViewFrame.shows(v.pos2):
			v.passenger = {}
	if not is_instance_valid(car) or car == p.vehicle or _hooked():
		return
	if ViewFrame.shows(car.pos2):
		car.kind = "extra"
	else:
		g._remove_vehicle(car)
