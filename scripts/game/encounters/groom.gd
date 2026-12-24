extends StreetScene
## Un marié en retard. Sa voiture à rubans est là, il est trop nerveux pour conduire : on prend le volant, il s'assoit à
## côté, et on a deux minutes pour l'emmener devant la mairie ou l'église. La mariée et les invités attendent.

var man: Npc
var bride: Npc
var car: Vehicle
var ride: Passenger
var left := 0.0
var to := Vector2.INF
var to_name := ""
var _talk := 8.0
var _guests: Array[Npc] = []


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	for it: Dictionary in g.world.interiors:
		if String(it.def.id) == "mairie":
			to = it.door_outside
			to_name = "la mairie"
	if to == Vector2.INF or to.distance_to(at) < 180.0:
		return false
	at = at + spot.right * (float(spot.half) - 1.15)
	side.clear_bays(at, 9.0)
	car = side.car("cabriolet", "#f2ede2", at, spot.dir.angle(), "la voiture du marié")
	cars.append(car)
	var l: Dictionary = look("m", "young", ["suit"])
	l.outfit = "suit"
	l.shirt = "#26262e"
	l.pants = "#26262e"
	l.tie = "#f2ede2"
	l.shoes = "#17171c"
	man = actor(g.world.free_spot(at + spot.right * 2.4), l, "Le marié")
	hold_in(man.model, "m_bouquet_0")
	go("panic")
	return true


func mark() -> Vector2:
	if phase == "drive" or ride:
		return car.pos2 if is_instance_valid(car) else at
	return man.pos2 if is_instance_valid(man) else at


func update(delta: float) -> void:
	if ride:
		ride.step(delta)
		if ride.done():
			var how := ride.phase
			var n := ride.npc
			ride = null
			if how == "in":
				go("drive")
			elif how == "on_foot":
				man = n
				people.append(n)
				hold_in(man.model, "m_bouquet_0")
				go("vows")
			else:
				finish(false)
		if left > 0.0:
			left -= delta
		return
	if not is_instance_valid(car) or car.burnt or car.wrecked:
		finish(false)
		return
	match phase:
		"panic":
			if not calm(man):
				finish(false)
				return
			still(man, delta)
			var d := man.pos2.distance_to(p.pos2)
			man.model.hands().work = "wave" if d > 6.0 and d < 45.0 else ""
			face(man, p.pos2, delta)
			if d < 24.0 and fmod(t, 6.0) < delta:
				say(man, line("groom", "call"), 3.6, false)
			if p.driven == car:
				_leave_with_him()
		"drive":
			left -= delta
			goal = to
			_talk -= delta
			if _talk < 0.0 and p.driven == car:
				_talk = 13.0
				car.say("— " + line("groom", "drive"), 3.4)
			_welcome(delta)
			if left <= 0.0:
				car.say("— " + line("groom", "late"), 4.0)
				g.hud.toast("Trop tard pour la cérémonie.", 3.0)
				finish(false)
			elif car.pos2.distance_to(to) < 17.0 and absf(car.speed) < 1.2:
				ride = Passenger.new(g)
				ride.car = car
				var n := ride.get_out("Le marié")
				people.append(n)
				man = n
		"vows":
			goal = Vector2.INF
			_welcome(delta)
			if not calm(man) or not is_instance_valid(bride):
				finish(true)
				return
			step(bride, man.pos2, 4.2, delta, 0.85)
			if travel(man, bride.pos2, 5.0, delta, 0.9):
				man.facing = (bride.pos2 - man.pos2).angle()
				bride.facing = (man.pos2 - bride.pos2).angle()
				man.model.hands().begin("hug")
				bride.model.hands().begin("hug")
				hold_in(man.model, "")
				go("kiss")
		"kiss":
			_welcome(delta)
			for n: Npc in [man, bride]:
				if calm(n):
					still(n, delta)
			if pt > 1.6:
				hold_in(bride.model, "m_bouquet_0")
				reward(man, DATA.PAY.groom, line("groom", "thanks"))
				finish(true)


## La noce reste là, à applaudir, tant qu'on ne s'éloigne pas.
func after(delta: float) -> void:
	if won and is_instance_valid(bride):
		_welcome(delta)
		for n: Npc in [man, bride]:
			if calm(n):
				still(n, delta)
				n.model.hands().work = "wave" if fmod(pt, 6.0) < 2.5 else ""
	else:
		super(delta)


## Devant la porte, à l'approche : la mariée et quatre invités (posés hors de la vue, donc à l'avance).
func _welcome(delta: float) -> void:
	if _guests.is_empty():
		if car.pos2.distance_to(to) > 130.0 or ViewFrame.shows(to):
			return
		var l: Dictionary = look("f", "young", ["dress"])
		l.outfit = "dress"
		l.shirt = "#f7f3ea"
		l.pants = "#f7f3ea"
		l.shoes = "#f2ede2"
		l.erase("pattern")
		bride = actor(g.world.free_spot(to + Vector2(0, 1.2)), l, "La mariée", PI / 2.0)
		for i in 4:
			var q: Vector2 = g.world.free_spot(to + Vector2(-3.4 + i * 2.2 + (0.8 if i > 1 else 0.0), 0.7 + 0.5 * (i % 2)))
			_guests.append(actor(q, look("m" if i % 2 else "f"), "Invité", PI / 2.0))
		return
	var party := phase in ["vows", "kiss"] or over
	for n in _guests:
		if calm(n):
			still(n, delta)
			face(n, man.pos2 if party and is_instance_valid(man) else car.pos2, delta, 3.0)
			n.model.hands().work = ("clap" if n.id_number() % 2 else "cheer") if party else ""
	if phase == "drive" and is_instance_valid(bride):
		still(bride, delta)
		face(bride, car.pos2, delta)
	if phase == "vows" and pt < delta * 1.5:
		say(_guests[0], line("groom", "guests"), 3.0, false)
		say(_guests[2], line("groom", "guests"), 3.0, false)


func _leave_with_him() -> void:
	engaged = true
	man.model.hands().work = ""
	hold_in(man.model, "")
	left = clampf(to.distance_to(at) / 5.2, 75.0, 170.0)
	ride = Passenger.new(g)
	ride.get_in(man, car)
	people.erase(man)
	go("boarding")
	g.hud.toast("Emmène-le à %s : %d s." % [to_name, int(left)], 3.5)


func context() -> Array:
	if phase == "panic" and near(man, 2.2):
		return ["Accepter", "Accepter de le conduire"]
	return []


func action() -> void:
	g.gestures.talk(man)
	say(man, "Prenez le volant, moi je tremble trop !", 3.5)


func status() -> String:
	if phase == "panic" and engaged:
		return "Prends le volant de la voiture blanche"
	return "Emmène le marié à %s : %d s" % [to_name, maxi(0, int(ceil(left)))] if phase in ["drive", "boarding"] else ""


func draw(_delta: float) -> void:
	if ride:
		ride.draw()


func gone() -> void:
	if ride and ride.npc and is_instance_valid(ride.npc) and not people.has(ride.npc):
		people.append(ride.npc)
	if is_instance_valid(man) and man != null:
		hold_in(man.model, "")
