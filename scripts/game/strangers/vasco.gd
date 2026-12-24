extends StrangerTale
## Vasco, le vieux pilote du Val-Réglisse. 1. Jusqu'au village avant que son café refroidisse, lui à côté. 2. Il monte
## avec vous et veut voir trois choses : une glissade, une pointe de vitesse, un arrêt au pouce. 3. À la régulière.

const CAR := "garrigue"
const PAINT := "#c4a24a"
const COUSIN := "#7f9a8a"
const LIMIT := 52.0
## Secondes de glissade à réunir : deux bons dérapages au frein à main (une demi-seconde chacun), ou un très long.
const SLIDE := 0.85
const TOP_KMH := 72
## Sa vieille Garrigue, préparée par ses soins.
const TUNE := {"engine": 3, "brakes": 2, "tyres": 1}

const TALK := {
	"slide": "Première chose. Fais-la glisser. Une vraie, longue, sans avoir peur.",
	"more": "Pas mal ! Encore une comme ça, et j'y crois.",
	"slid": "Ah ! Voilà ! L'arrière qui passe devant !",
	"fast": "Maintenant, tout droit, à fond. Soixante-douze au compteur ! Dans celle-là, ça compte triple.",
	"flew": "Soixante-douze ! J'ai vu ma grand-mère !",
	"stop": "Dernière chose : l'arrêt. Le rectangle, au bord. Dedans. Du premier coup.",
	"missed": "Trop long. Fais demi-tour, on recommence.",
	"stopped": "Au centimètre. Descends-moi là, mes jambes tremblent.",
	"scratch": ["Ma peinture !", "Doucement avec l'aile, c'est de l'origine !"],
}

var car: Vehicle
var _ride: Passenger
var _slide := 0.0
var _fast := 0.0
var _box := Vector2.ZERO
var _way := Vector2.RIGHT
var _health := 100.0
var _in := 0.0
var _miss := 0.0


func begin() -> bool:
	goal = Vector2.INF
	match chapter:
		0: g.races._cut(_drive_me)
		1: g.races._cut(_passenger)
		2: g.races._cut(_duel)
	go("cut")
	return true


## La Garrigue de Vasco, le joueur au volant ; avec lui à côté si beside.
func _seat(where: Vector2, heading: float, beside: bool) -> void:
	car = side.car(CAR, PAINT, where, heading, "la Garrigue de Vasco")
	car.set_tune(TUNE.duplicate())
	car.kind = "extra"
	car.set_meta("loan", true)
	g.races._board(car)
	if beside:
		g.strangers.lend("vasco", true)
		car.passenger = (Npc.LOOKS.NAMED.Vasco as Dictionary).duplicate(true)
	_health = car.health


func _race(def: Dictionary) -> bool:
	var r: RaceRun = g.races._new_run(def)
	g.races._race_id = ""
	g.races.run = r
	r.on_end = _over
	if not r.setup(car):
		g.races.run = null
		lose("La route est coupée.")
		return false
	return true


func _drive_me() -> void:
	_seat(at, 0.0, true)
	if _race({"via": ["nat10@0.6", "vr_s", "vr_foot", "v_gate", "v_p"], "loop": false, "solo": true, "rivals": [], "notes": true, "limit": LIMIT, "title": "Montre-moi", "arch": false}):
		go("race")


func _duel() -> void:
	_seat(at, 0.0, false)
	g.strangers.lend("vasco", true)
	if _race({"via": ["vr_mid", "vr_se", "vr_e", "vr_mas", "vr_mid"], "loop": true, "laps": 1, "rivals": ["vasco"], "level": 3, "title": "À la régulière", "arch": false, "crowd": 6}):
		go("race")
		for r in g.races.run.rivals:
			(r.v as Vehicle).set_meta("cousin", true)


func _over(r: Dictionary) -> void:
	var good: bool = not r.get("out", false) and (chapter == 0 or int(r.place) == 1)
	if good and chapter == 0:
		g.races._close(true)
		car.say("— Arrête-toi là. Je sens l'odeur du café.", 3.0)
		go("down")
		return
	if good:
		g.races._close(true)
		win()
		return
	g.races._close(true)
	lose(String(r.get("why", "")) if r.get("out", false) else "Vasco finit devant. « On recommence quand tu veux. »")


# ————————————————————————— 2. Le passager —————————————————————————

func _passenger() -> void:
	var net: StreetNet = g.world.net
	var near: Dictionary = net.nearest(at, StreetNet.is_road)
	var dir: Vector2 = near.dir
	_seat(near.point + dir.orthogonal() * -1.7, dir.angle(), true)
	if CarPhysics.fits(car) and car.sim == null:
		car.sim = CarPhysics.new(car)
	var s := int(near.street)
	# Le rectangle : sur la même route, cent vingt mètres plus loin.
	var st: Dictionary = net.streets[s]
	var q := clampf(float(near.s) + (120.0 if float(near.s) < float(st.length) * 0.5 else -120.0), 12.0, float(st.length) - 12.0)
	_way = net.dir_at(s, q)
	_box = net.point_at(s, q) + Vector2(-_way.y, _way.x) * (StreetNet.half_at(st, q) - 1.4)
	car.say("— " + String(TALK.slide), 4.5)
	go("slide")


func status() -> String:
	match phase:
		"slide": return "Fais une belle glissade (frein à main dans un virage)"
		"fast": return "À fond : %d km/h sur %d" % [int(absf(car.speed) * 3.6) if is_instance_valid(car) else 0, TOP_KMH]
		"stop": return "Arrête-toi pile dans le rectangle"
	return ""


func update(delta: float) -> void:
	if phase == "race" and g.races.run == null and not over:
		lose("Course interrompue.")
		return
	if phase == "down":
		_step_down(delta)
		return
	if not phase in ["slide", "fast", "stop"]:
		return
	if not is_instance_valid(car) or car.wrecked:
		lose("La Garrigue ne roulera plus aujourd'hui.")
		return
	if p.driven != car:
		if car.pos2.distance_to(p.pos2) > 20.0:
			lose("Tu l'as planté là, au bord de la route.")
		return
	if car.health < _health - 4.0:
		_health = car.health
		car.say("— " + String(TALK.scratch[rng.randi() % 2]), 2.4)
	if car.health < 55.0:
		lose("« Ma peinture ! Tu rentres à pied. »")
		return
	match phase:
		"slide":
			var on: bool = car.sim != null and absf(car.sim.drift) > 0.24 and car.sim.vel.length() > 6.0
			_slide = _slide + delta if on else maxf(0.0, _slide - delta * 0.03)
			if not on and _slide > 0.3 and not has_meta("half"):
				set_meta("half", true)
				car.say("— " + String(TALK.more), 2.8)
			if _slide > SLIDE:
				car.say("— " + String(TALK.slid), 3.0)
				g.sound.play("race_gate", -6.0)
				go("fast")
		"fast":
			if pt > 3.2 and pt - delta <= 3.2:
				car.say("— " + String(TALK.fast), 4.0)
			if absf(car.speed) * 3.6 > TOP_KMH:
				_fast += delta
				if _fast > 0.5:
					car.say("— " + String(TALK.flew), 3.0)
					g.sound.play("race_gate", -6.0)
					_paint_box()
					go("stop")
			else:
				_fast = 0.0
		"stop":
			goal = _box
			if pt > 3.2 and pt - delta <= 3.2:
				car.say("— " + String(TALK.stop), 4.5)
			var d := car.pos2 - _box
			var inside := absf(d.dot(_way)) < 1.5 and absf(d.cross(_way)) < 1.1
			if absf(car.speed) < 0.4 and d.length() < 14.0:
				_in += delta
				if _in > 0.35:
					if inside:
						car.say("— " + String(TALK.stopped), 3.5)
						g.sound.play("race_lap", -4.0)
						goal = Vector2.INF
						go("down")
					elif _miss <= 0.0:
						_miss = 5.0
						car.say("— " + String(TALK.missed), 3.0)
			else:
				_in = 0.0
			_miss -= delta


func _paint_box() -> void:
	var r := RacePath.new()
	var pts := RacePaint.new(r, func(q: Vector2) -> float: return g._ground_at(q))
	g.add_child(pts)
	pts.frame(_box, _way, 5.2, 2.5)
	things.append(pts)


# ————————————————————————— Il descend —————————————————————————

func _step_down(delta: float) -> void:
	if not is_instance_valid(car) or car.passenger.is_empty() and _ride == null:
		win()
		return
	if _ride == null:
		if absf(car.speed) > 0.5 or pt < 0.8:
			return
		_ride = Passenger.new(g)
		_ride.car = car
		people.append(_ride.get_out("Vasco"))
		return
	_ride.step(delta)
	if _ride.done():
		win()


func gift() -> void:
	if chapter != 2:
		return
	# La voiture de la course devient la sienne pour de bon.
	var c: Dictionary = g.money_side.cars.add(CAR, PAINT)
	c.tune = TUNE.duplicate()
	if is_instance_valid(car):
		g.money_side.cars.take_over(c, car)
	g.hud.toast("La Garrigue de Vasco est à toi.", 4.0)


func gone() -> void:
	super()
	if g.races.run and g.races._race_id == "" and g.races.tour.is_empty():
		g.races._close(false)
	g.strangers.lend("vasco", false)
	if is_instance_valid(car) and _ride == null:
		car.passenger = {}
