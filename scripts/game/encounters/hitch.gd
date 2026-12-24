extends StreetScene
## Auto-stoppeur : le pouce levé au bord de la route. On s'arrête, il monte, il parle, on le dépose. L'homme pressé, lui,
## a la police derrière lui.

var who := ""
var rider: Npc
var ride: Passenger
var drop_at := Vector2.INF
var drop_name := ""
var _talk := 4.0
var _said := 0
var _hot := 0.0


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	var roll := rng.randf()
	who = "student" if roll < 0.42 else ("musician" if roll < 0.72 else "runaway")
	var r: Dictionary = DATA.RIDERS[who]
	var q: Vector2 = g.world.free_spot(at + spot.right * (float(spot.half) + 0.9))
	var outfits := {"student": ["hoodie", "jacket", "tee", "shirt"], "musician": ["coat", "vest", "jacket"], "runaway": ["suit", "coat"]}
	rider = actor(q, look(r.sex, "", outfits[who]), r.name, (-spot.dir + Vector2(0, 0.6)).angle())
	at = q
	drop_at = _where()
	if drop_at == Vector2.INF:
		return false
	go("thumb")
	return true


## Un endroit au bord d'une route, assez loin.
func _where() -> Vector2:
	var best := Vector2.INF
	var ids: Array = g.police.roads.nodes.keys()
	for i in 60:
		var n: Dictionary = g.police.roads.nodes[ids[rng.randi() % ids.size()]]
		var d: float = (n.pos as Vector2).distance_to(at)
		if d > 240.0 and d < 620.0 and (n.links as Array).size() == 2:
			var s: Dictionary = g.world.net.nearest(n.pos)
			if not s.is_empty() and StreetNet.half_at(g.world.net.streets[s.street], s.s) > 2.8:
				best = n.pos
				drop_name = String(g.CITY.district_at(g.world.zone, n.pos))
				break
	return best


func update(delta: float) -> void:
	if ride:
		ride.step(delta)
		if ride.done():
			_boarded()
		return
	match phase:
		"thumb":
			if not calm(rider):
				finish(false)
				return
			still(rider, delta)
			var v := p.driven
			var d := rider.pos2.distance_to(v.pos2 if v else p.pos2)
			rider.model.hands().work = "hitch" if d > 5.0 else ""
			face(rider, v.pos2 if v and d < 40.0 else rider.pos2 + Vector2(0, 1).rotated(-0.4), delta, 3.0)
			if d < 16.0 and fmod(t, 5.0) < delta:
				say(rider, line("hitch", "call" if d > 7.0 else "wait"), 2.6, false)
		"road":
			_on_the_road(delta)


func _boarded() -> void:
	var how := ride.phase
	var n := ride.npc
	ride = null
	if how == "in":
		engaged = true
		g.hud.toast("Direction : %s" % drop_name, 3.0)
		go("road")
	elif how == "on_foot":
		rider = n
		people = [n]
		_paid()
	else:
		finish(false)


func _on_the_road(delta: float) -> void:
	var v: Vehicle = cars[0]
	if not is_instance_valid(v) or v.wrecked or v.passenger.is_empty():
		finish(false)
		return
	goal = drop_at
	if p.driven != v:
		# Le conducteur est descendu : il attend un peu, puis s'en va.
		if v.pos2.distance_to(p.pos2) > 25.0:
			_get_down(v)
		return
	var r: Dictionary = DATA.RIDERS[who]
	_talk -= delta
	if _talk < 0.0 and _said < (r.lines as Array).size():
		_talk = 10.0
		v.say("— " + String(r.lines[_said]), 4.2)
		_said += 1
	if who == "runaway":
		# On le cherche : la police s'intéresse à la voiture au bout d'un moment.
		_hot += delta
		if _hot > 24.0 and not has_meta("hunted"):
			set_meta("hunted", true)
			g.police.alarm("fugitive", v.pos2)
			g.hud.toast("La police cherche ton passager. Sème-la, puis dépose-le.", 3.5)
	if v.pos2.distance_to(drop_at) < 14.0 and absf(v.speed) < 1.0 and g.police.stars == 0:
		v.say("— " + String(r.bye), 4.0)
		_get_down(v)


func _get_down(v: Vehicle) -> void:
	ride = Passenger.new(g)
	ride.car = v
	people = [ride.get_out(DATA.RIDERS[who].name)]
	rider = people[0]
	cars.clear()


func _paid() -> void:
	rider.turn_to = p.pos2
	if drop_at.distance_to(rider.pos2) > 30.0:
		say(rider, "C'est pas là ! Bon, tant pis, je marche.", 3.0)
		finish(false)
		return
	match who:
		"student":
			rider.model.gestures().bye()
			side.pay(DATA.PAY.student, true, rider.pos2)
		"musician":
			rider.model.hands().begin("thank")
			side.good["musician"] = 1
		"runaway":
			rider.model.hands().begin("salute")
			side.pay(DATA.PAY.runaway, false, rider.pos2)
	finish(true)


func context() -> Array:
	var v := p.driven
	if phase == "thumb" and v and Passenger.fits(v) and absf(v.speed) < 2.5 and calm(rider) and v.pos2.distance_to(rider.pos2) < 7.5:
		return ["Faire monter", "Faire monter %s" % {"student": "l'étudiante", "musician": "le musicien", "runaway": "l'homme pressé"}[who]]
	return []


func action() -> void:
	rider.model.hands().work = ""
	ride = Passenger.new(g)
	ride.get_in(rider, p.driven)
	cars = [p.driven]
	people.erase(rider)
	go("boarding")


func mark() -> Vector2:
	if phase in ["road", "boarding"] and not cars.is_empty() and is_instance_valid(cars[0]):
		return cars[0].pos2
	return super()


func status() -> String:
	return "Dépose ton passager : %s" % drop_name if phase == "road" else ""


func draw(_delta: float) -> void:
	if ride:
		ride.draw()


func gone() -> void:
	if ride and ride.npc and is_instance_valid(ride.npc) and not people.has(ride.npc):
		people.append(ride.npc)
	for v in cars:
		if is_instance_valid(v):
			v.passenger = {}
	# (La voiture est celle du joueur : on n'y touche pas.)
	cars.clear()
