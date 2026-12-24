extends StreetScene
## Une touriste tient son plan à l'envers. On l'accompagne à pied, ou en voiture à côté de soi, jusqu'à un lieu connu.

var her: Npc
var place := {}
var ride: Passenger
var _chat := 6.0
var _aboard := false


func setup() -> bool:
	place = _somewhere()
	if place.is_empty():
		return false
	her = actor(at, look("f", "", ["dress", "shirt", "tee", "jacket"]), "Touriste")
	her.model.hands().work = "map"
	go("lost")
	return true


## Un commerce ou un lieu connu, à une petite marche d'ici.
func _somewhere() -> Dictionary:
	var out := []
	for it: Dictionary in g.world.interiors:
		if it.def.has("hangar") or it.def.get("shop", "") == "home" or it.def.has("hall") and not it.def.get("shell", false):
			continue
		var d: float = (it.door_outside as Vector2).distance_to(at)
		if d > 45.0 and d < 170.0:
			out.append({"name": String(it.def.name), "at": it.door_outside})
	return out[rng.randi() % out.size()] if not out.is_empty() else {}


func update(delta: float) -> void:
	if ride:
		ride.step(delta)
		if ride.done():
			_aboard = ride.phase == "in"
			if ride.phase == "on_foot":
				her = ride.npc
				her.set_meta("scene", id)
				people = [her]
			ride = null
		return
	if _aboard:
		_drive(delta)
		return
	if not calm(her):
		finish(false)
		return
	match phase:
		"lost":
			still(her, delta)
			if her.pos2.distance_to(p.pos2) < 9.0 and pt > 1.0:
				face(her, p.pos2, delta)
				if fmod(t, 9.0) < delta or not has_meta("called"):
					set_meta("called", true)
					say(her, line("tourist", "call"), 4.0, false)
		"walk":
			goal = place.at
			her.model.hands().work = ""
			if p.driven and Passenger.fits(p.driven) and absf(p.driven.speed) < 1.5 and her.pos2.distance_to(p.driven.pos2) < 7.0:
				ride = Passenger.new(g)
				ride.get_in(her, p.driven)
				people.erase(her)
				return
			follow(her, p.pos2, delta, 2.4, 6.4)
			if fmod(pt, 13.0) < delta and pt > 5.0:
				say(her, line("tourist", "chat"), 3.6)
			if her.pos2.distance_to(place.at) < 6.0 and p.pos2.distance_to(place.at) < 8.0:
				_arrived()
			elif her.pos2.distance_to(p.pos2) > 48.0:
				say(her, line("tourist", "lost"), 3.0)
				finish(false)


func _drive(delta: float) -> void:
	goal = place.at
	if p.driven == null or p.driven.passenger.is_empty():
		# Il est descendu : elle aussi.
		var v: Vehicle = cars[0] if not cars.is_empty() else null
		_aboard = false
		if v and is_instance_valid(v) and not v.passenger.is_empty():
			_out(v)
		else:
			finish(false)
		return
	cars = [p.driven]
	_chat -= delta
	if _chat < 0.0:
		_chat = 11.0
		p.driven.say("— " + line("tourist", "chat"), 3.6)
	if p.driven.pos2.distance_to(place.at) < 16.0 and absf(p.driven.speed) < 1.0:
		_aboard = false
		_out(p.driven)
		go("walk")


func _out(v: Vehicle) -> void:
	ride = Passenger.new(g)
	ride.car = v
	people = [ride.get_out("Touriste")]
	her = people[0]
	cars.clear()




func _arrived() -> void:
	say(her, "", 0.1, false)
	her.model.hands().begin("point", here(place.at, 1.0))
	reward(her, DATA.PAY.tourist, line("tourist", "thanks"))
	finish(true)


func context() -> Array:
	return ["Guider", "La guider"] if phase == "lost" and near(her, 2.2) else []


func action() -> void:
	g.gestures.talk(her)
	say(her, line("tourist", "ask") % place.name, 4.5)
	g.hud.toast("Accompagne-la : %s" % place.name, 3.0)
	go("walk")


func mark() -> Vector2:
	return p.pos2 if _aboard or ride else super()


func draw(_delta: float) -> void:
	if ride:
		ride.draw()


func gone() -> void:
	if ride and ride.npc and is_instance_valid(ride.npc) and not people.has(ride.npc):
		people.append(ride.npc)
	for v in cars:
		if is_instance_valid(v):
			v.passenger = {}
	cars.clear()


func status() -> String:
	return "Accompagne la touriste : %s" % place.name if engaged else ""
