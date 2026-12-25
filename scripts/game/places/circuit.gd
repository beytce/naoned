class_name Circuit
extends GrandPlace
## Le Circuit des Restanques (étape 41, lot E) : on y roule quand on veut, le chronomètre part tout seul au portique et le
## meilleur tour revient en voiture fantôme. Le jour, deux voitures d'essai tournent et rentrent aux stands se faire
## changer les roues, les commissaires veillent, les tribunes font la vague. L'école prête sa Flèche, qui ne sort pas
## d'ici. Réglages : data/circuit.gd ; chronomètre : LapClock ; affichage : CircuitView ; coupe : RaceSide (« restanques »).

const C := preload("res://data/circuit.gd")
const CUP := "restanques"

var heart := Vector2(C.HEART[0], C.HEART[1])
var path: RacePath
var clock: LapClock
var view: CircuitView
## Médailles déjà gagnées (0 à 3), et la voiture du meilleur tour.
var medals := 0
var best_style := "fleche"
## Annonce au milieu de l'écran : [texte, couleur, secondes].
var shout: Array = ["", Color.WHITE, 0.0]
## Les voitures d'essai : {car, pilot, phase « lap », « in », « work », « rest », « out », t, slot, laps, def}
var tests: Array[Dictionary] = []
var crew: Array[Npc] = []
var fixer: Npc
## [{npc, at, yellow, t}]
var marshals: Array[Dictionary] = []
var wreck: Vehicle
var school: Vehicle
var lent := false
## Tôle froissée la dernière fois : à payer avec la prochaine location.
var owed := 0
var _cut_off := false
## Assis dans la tribune : {phase « up », « sit », « down », path, y}
var stand := {}
var _todo: Array[Callable] = []
## La vague : où elle passe (x), dans quel sens ; et la joie générale (0 à 1).
var _wave := {}
var _next_wave := 12.0
var _joy := 0.0
var _murmur: AudioStreamPlayer
var _share := -1.0
var _whistled := 0.0
var _look := 0.0
var _chat := 9.0


func _init(places: Object) -> void:
	super(places, "circuit")


## Une fois le jeu monté : la piste se peint une bonne fois, elle ne coûte rien ensuite.
func hook() -> void:
	path = RacePath.build(g.world, C.VIA, true, false, [], Vector2(C.LINE[0], C.LINE[1]))
	if path == null:
		push_warning("Circuit introuvable")
		return
	clock = LapClock.new(path)
	clock.out = C.OUT
	clock.out_time = C.OUT_TIME
	view = CircuitView.new()
	view.name = "Circuit"
	g.add_child(view)
	view.build(side, path)
	view.visible = false
	if not _saved.is_empty():
		_restore()


func open_now() -> bool:
	return g.clock.is_open(C.HOURS)


func inside() -> bool:
	return live and p.pos2.distance_to(heart) < 130.0


## La coupe est en train de se courir (ou nulle).
func racing() -> RaceRun:
	return g.races.run if g.races.run != null and g.races._race_id == CUP else null


# ————————————————————————— Qui est là —————————————————————————

func enter() -> void:
	if live or path == null:
		return
	live = true
	mood = ""
	view.visible = true
	populate()


## Chacun à son tour : une figurine neuve prend presque une image à elle seule.
func populate() -> void:
	_todo.clear()
	_seat_crowd()
	_todo.append(_school_home)
	_todo.append(func() -> void:
		wreck = side.g.streets.car(C.WRECK.style, C.WRECK.color, _v(C.WRECK.at), deg_to_rad(C.WRECK.face), "la voiture en panne")
		wreck.zones.front = 0.72
		wreck.occupied = false
		wreck.driver = {}
		wreck.set_meta("broken", true))
	if not open_now():
		return
	for i in C.CREW_AT.size():
		_todo.append(func() -> void:
			var n := one(_v(C.CREW_AT[i]), _paint(C.CREW, i), "Mécanicien", PI / 2.0, C.CREW_SAY)
			n.set_meta("roadside", true)
			crew.append(n))
	_todo.append(func() -> void:
		fixer = one(_v(C.WRECK.fixer), _paint(C.CREW, 4), "Mécanicien", 0.0, C.FIXER_SAY)
		fixer.set_meta("roadside", true))
	for i in C.MARSHALS.size():
		_todo.append(func() -> void:
			var at_: Vector2 = _v(C.MARSHALS[i])
			var n := one(at_, _paint(C.MARSHAL, i + 7), "Commissaire de piste", (heart - at_).angle(), C.MARSHAL_SAY.idle)
			n.deck_y = g._ground_at(at_) + 0.5
			n.set_meta("roadside", true)
			marshals.append({"npc": n, "at": at_, "yellow": false, "t": 0.0}))
	for i in C.CARS.size():
		_todo.append(_add_test.bind(i))


static func _v(q: Array) -> Vector2:
	return Vector2(q[0], q[1])


## La même combinaison, chacun sa tête.
func _paint(suit: Dictionary, seed_: int) -> Dictionary:
	var l := suit.duplicate(true)
	l.skin = ["#e2b48e", "#c68c62", "#8d5a3a", "#d9a27c", "#a86c46"][seed_ % 5]
	l.head = ["a", "b", "c", "d", "e"][(seed_ * 3) % 5]
	l.eyes = "set"
	l.brows = "set"
	l.mouth = "setsmile" if seed_ % 2 else "set"
	l.body = "m"
	l.under = "#efe9dd"
	l.footwear = "boot"
	l.role = "mechanic" if suit == C.CREW else "adult"
	return l


func cleared() -> void:
	for e in tests:
		_scrap(e.car)
	tests.clear()
	_scrap(wreck)
	_scrap(school)
	wreck = null
	school = null
	lent = false
	crew.clear()
	marshals.clear()
	fixer = null
	_todo.clear()
	_murmur = null
	_wave = {}
	_joy = 0.0
	if view:
		view.visible = false
		view.ghost("", [])


func _scrap(v: Variant) -> void:
	if is_instance_valid(v) and v != p.vehicle and (v as Vehicle).kind == "scene":
		g._remove_vehicle(v)


func reset() -> void:
	_down_now()
	super()
	if clock:
		clock.stop()


# ————————————————————————— Tour de jeu —————————————————————————

func physics(delta: float) -> void:
	if path == null:
		return
	var d := p.pos2.distance_to(heart)
	if not live:
		if d < C.NEAR:
			enter()
		return
	if d > C.FAR and stand.is_empty():
		leave()
		return
	if not _todo.is_empty() and Engine.get_physics_frames() % 4 == 0:
		(_todo.pop_front() as Callable).call()
	shout[2] = maxf(0.0, float(shout[2]) - delta)
	_timing(delta)
	_school(delta)
	for e in tests.duplicate():
		_test(e, delta)
	_crew(delta)
	_mend(delta)
	for m in marshals:
		_marshal(m, delta)
	_crowd(delta)
	_sit(delta)


func say_big(text: String, color := Color("#f6ecd2"), seconds := 1.2) -> void:
	shout = [text, color, seconds]


## Raoul, à sa table, quand il est là.
func _chief(text: String) -> void:
	var d: Dictionary = g.races._open_desk
	if d.get("id", "") == CUP and is_instance_valid(d.get("npc")) and calm(d.npc):
		(d.npc as Npc).say(text, 3.2, true)
		(d.npc as Npc).model.hands().begin("thank")


# ————————————————————————— Le chronomètre —————————————————————————

func _timing(delta: float) -> void:
	var v: Vehicle = p.driven
	if v == null or g.races.busy() or not CarPhysics.fits(v) or v.wrecked:
		clock.stop()
		return
	match clock.step(delta, v.pos2, v.heading):
		"start":
			say_big("Chrono !", Color("#f6ecd2"), 0.9)
			g.sound.play("race_beep", -6.0)
		"void":
			say_big("Hors piste : tour annulé", Color("#e2512f"), 1.5)
			g.sound.play("denied", -10.0)
		"lap":
			say_big("%s   +%.1f" % [RaceSide.clock_text(clock.last), clock.last - clock.best], Color("#f6ecd2"), 2.4)
			g.sound.play("race_lap", -4.0)
			_joy = maxf(_joy, 0.35)
		"record":
			best_style = v.style
			_record()


func _record() -> void:
	_joy = 1.0
	g.sound.play("race_win", -4.0)
	var won := 0
	for i in C.MEDALS.size():
		if clock.best <= float(C.MEDALS[i].time):
			won = i + 1
	if won > medals:
		var gain := 0
		for i in range(medals, won):
			gain += int(C.MEDALS[i].gain)
		medals = won
		var m: Dictionary = C.MEDALS[won - 1]
		say_big("%s !   %s" % [m.name, RaceSide.clock_text(clock.best)], Color(String(m.color)), 3.0)
		side.pay(gain, true, p.pos2)
		g.hud.toast("Tour de %s : +%d €." % [String(m.name).to_lower(), gain], 3.4)
		_chief(String(C.CHIEF.medal[0]) % String(m.name).to_lower())
		g.effects.confetti(path.at(0), g._ground_at(path.at(0)), 5.0)
	else:
		say_big("Record : " + RaceSide.clock_text(clock.best), Color("#ffcf5a"), 2.6)
		_chief(pick(C.CHIEF.record))
	g._save()


## Ce que montre le panneau de course pendant un tour chronométré.
func info() -> Dictionary:
	if not live or not clock.running and float(shout[2]) <= 0.0 or g.races.busy():
		return {}
	return {"phase": "run", "place": 1, "count": 1, "lap": 0, "laps": 0, "time": clock.time, "faults": 0.0, "list": [], "note": path.ahead(clock.k) if clock.running else {}, "shout": shout,
		"left": 0.0, "title": C.NAME, "limit": 0.0, "clock": true, "best": clock.best, "delta": clock.delta_now(), "void": not clock.valid}


# ————————————————————————— La Flèche de l'école —————————————————————————

func fee() -> int:
	return int(C.SCHOOL.fee) + owed


func _school_home() -> void:
	if is_instance_valid(school) or not live:
		return
	school = g.streets.car(C.SCHOOL.style, C.SCHOOL.color, _v(C.SCHOOL.at), deg_to_rad(C.SCHOOL.face), C.SCHOOL.label)
	school.driver = {}
	lent = false
	_cut_off = false


func _school(_delta: float) -> void:
	if not is_instance_valid(school):
		if live and _todo.is_empty() and not ViewFrame.shows(_v(C.SCHOOL.at)) and p.pos2.distance_to(_v(C.SCHOOL.at)) > 40.0:
			_school_home()
		return
	if school == p.vehicle:
		if not lent:
			lent = true
		if not _cut_off and school.pos2.distance_to(heart) > float(C.SCHOOL.leave):
			_cut_off = true
			g.hud.toast("Raoul, à la radio : « %s »" % C.CHIEF.back, 4.0)
			g.sound.play("denied", -6.0)
		return
	if not lent:
		return
	# Rendue où on veut : on la ramène au box dès qu'on ne la voit plus.
	if school.wrecked or p.pos2.distance_to(school.pos2) > 26.0 and not ViewFrame.shows(school.pos2) and not ViewFrame.shows(_v(C.SCHOOL.at)):
		var hurt := int((100.0 - school.health) * 1.4 / 10.0) * 10
		if hurt >= 30:
			owed = mini(hurt, 150)
			_chief(C.CHIEF.crash[0])
		if school.wrecked and ViewFrame.shows(school.pos2):
			return
		g._remove_vehicle(school)
		school = null


func _by_school() -> bool:
	return is_instance_valid(school) and not lent and p.vehicle == null and p.alive and p.carrying == "" and stand.is_empty() and school.reach(p.pos2) < g.ENTER_RANGE and not school.wrecked


## La voiture qu'on conduit n'obéit plus : le contact est coupé. {} : tout va bien.
func drives(v: Vehicle) -> Dictionary:
	return {"throttle": 0.0, "steer": 0.0, "handbrake": true} if _cut_off and v == school else {}


func context() -> Array:
	if not live or path == null:
		return []
	if not stand.is_empty():
		return ["Descendre", "Quitter la tribune"] if stand.phase == "sit" else []
	if _by_school():
		return ["Essayer", "Essayer %s (%d €)" % [C.SCHOOL.label, fee()]]
	if _by_stand():
		return ["S'asseoir", "S'asseoir dans la tribune"]
	return []


func action() -> void:
	if not stand.is_empty():
		if stand.phase == "sit":
			_climb_down()
	elif _by_school():
		if not p.pay(fee()):
			g.hud.toast("Il te faut %d €." % fee(), 2.0)
			return
		if owed > 0:
			g.hud.toast("Dont %d € de tôle de la dernière fois." % owed, 3.0)
		else:
			_chief(C.CHIEF.school)
		owed = 0
		lent = true
		g.sound.play("buy")
		g.gestures.board(school, {}, false, true)
	elif _by_stand():
		_climb_up()


# ————————————————————————— Les voitures d'essai et leurs mécaniciens —————————————————————————

func _add_test(i: int) -> void:
	var d: Dictionary = C.CARS[i]
	var at_: Vector2 = _v(C.STOPS[i])
	var v: Vehicle = g.streets.car(d.style, d.color, at_, 0.0, "la voiture de " + String(d.driver))
	v.driver = look("f" if d.driver == "Aglaé" else "m")
	v.sim = CarPhysics.new(v)
	tests.append({"car": v, "pilot": null, "phase": "rest", "t": 2.0 + i * 6.0, "slot": i, "laps": 0, "def": d})


## La piste doit rester libre : le joueur y roule, on y court, ou c'est l'heure de fermer.
func _clear() -> bool:
	return g.races.busy() or not open_now() or p.vehicle != null and g.world.net.on_kind(p.pos2, "circuit", 3.0)


## Tout le monde aux stands d'un coup (dans le noir, avant la coupe).
func make_way() -> void:
	for e in tests:
		if is_instance_valid(e.car):
			(e.car as Vehicle).place(_v(C.STOPS[e.slot]), 0.0)
			(e.car as Vehicle).sim = CarPhysics.new(e.car)
			e.phase = "rest"
			e.t = 6.0
			e.car.hoist = 0.0
	if is_instance_valid(school) and school != p.vehicle and school.pos2.distance_to(_v(C.SCHOOL.at)) > 3.0:
		g._remove_vehicle(school)
		school = null
		_school_home()
	_down_now()


func _test(e: Dictionary, delta: float) -> void:
	var v: Vehicle = e.car if is_instance_valid(e.car) else null
	if v == null or v.wrecked or v == p.vehicle or v.driver.is_empty() or v.kind != "scene":
		tests.erase(e)
		if v:
			v.hoist = 0.0
			v.ai_controls = {}
			v.kind = "extra"
		return
	e.t = float(e.t) - delta
	var hold_still := {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	match String(e.phase):
		"rest":
			v.ai_controls = hold_still
			v.hoist = move_toward(v.hoist, 0.0, delta * 2.0)
			if e.t < 0.0 and not _clear() and mood == "":
				# Personne devant, personne qui arrive au bout de la voie des stands.
				if g.vehicles.any(func(o: Vehicle) -> bool: return o != v and (o.pos2.distance_to(v.pos2 + Vector2(7, 1)) < 5.0 or o.pos2.x > 505.0 and o.pos2.x < 560.0 and absf(o.pos2.y - path.at(0).y) < 7.0 and absf(o.speed) > 3.0)):
					e.t = 1.0
				else:
					e.pilot = _lane([v.pos2, v.pos2 + Vector2(6, 0)] + C.PIT_OUT.map(_v), 7.5)
					e.phase = "out"
					e.laps = int(e.def.laps)
		"out":
			v.ai_controls = (e.pilot as RoutePilot).think(delta, v, RoutePilot.around(v, g.vehicles, g.npcs.npcs, p))
			if v.pos2.x > 566.0 or (e.pilot as RoutePilot).arrived:
				e.pilot = path.pilot()
				(e.pilot as RoutePilot).find(v.pos2)
				e.phase = "lap"
		"lap":
			var pilot: RoutePilot = e.pilot
			var grip: float = v.sim.h.grip * lerpf(1.0, float(v.sim.h.wet), g.weather.wet)
			pilot.cruise = float(v.spec.max_speed) * float(e.def.pace)
			pilot.nerve = grip * float(e.def.nerve)
			pilot.brakes = 7.0
			var b := path.bend_at(pilot.k + 5 + int(absf(v.speed) * 0.25))
			pilot.aside = move_toward(pilot.aside, signf(b) * smoothstep(0.02, 0.07, absf(b)) * 2.6, delta * 3.0)
			pilot.bold = true
			var others := RoutePilot.around(v, g.vehicles, g.npcs.npcs, p)
			v.ai_controls = pilot.think(delta, v, others)
			var near := path.at(pilot.k).distance_to(_v(C.PIT_AT))
			if pilot.laps >= int(e.laps) - 1 or _clear():
				# Il se range à droite… et rentre.
				if near < 5.0 and not tests.any(func(o: Dictionary) -> bool: return o != e and o.phase in ["in", "out"]):
					e.pilot = _lane([v.pos2] + C.PIT_IN.slice(1).map(_v) + [_v(C.STOPS[e.slot])], 8.0)
					e.phase = "in"
		"in":
			var pilot: RoutePilot = e.pilot
			var stop := _v(C.STOPS[e.slot])
			v.ai_controls = pilot.think(delta, v, RoutePilot.around(v, g.vehicles, g.npcs.npcs, p))
			var left := stop.x - v.pos2.x
			if left < 7.0 and absf(stop.y - v.pos2.y) < 3.0 and v.forward.x > 0.4:
				var slow := clampf(left * 1.1, 0.0, 5.0)
				var turn := angle_difference(v.heading, Vector2(maxf(left, 0.0) + 2.5, stop.y - v.pos2.y).angle())
				v.ai_controls = {"throttle": clampf((slow - v.speed) * 0.9, -1.0, 0.6), "steer": clampf(turn * 2.4, -1.0, 1.0), "handbrake": left < 0.25}
			if left < 0.3 or pilot.arrived or left < 2.0 and absf(v.speed) < 0.15:
				v.ai_controls = hold_still
				if absf(v.speed) < 0.3:
					e.phase = "work"
					e.t = float(C.STOP.work)
					e.begun = false
		"work":
			v.ai_controls = hold_still
			# Le compte à rebours ne part qu'une fois les deux mécaniciens à genoux.
			if not e.begun:
				e.t = float(C.STOP.work)
				e.wait = float(e.get("wait", 0.0)) + delta
				if crew.is_empty() or _kneeling(e) or float(e.wait) > 9.0:
					e.begun = true
					e.wait = 0.0
			else:
				v.hoist = move_toward(v.hoist, 0.55 if e.t > 0.7 else 0.0, delta * 1.8)
				if int(float(e.t) * 2.2) != int((float(e.t) + delta) * 2.2) and e.t > 0.5:
					sound_at("air_wrench", v.pos2, -7.0)
				if e.t < 0.0:
					v.hoist = 0.0
					e.phase = "rest"
					e.t = 1.2 if not _clear() else rng.randf_range(C.STOP.rest[0], C.STOP.rest[1])
					for n in crew:
						if calm(n) and n.pos2.distance_to(v.pos2) < 6.0:
							n.model.hands().begin("thank")


func _lane(points: Array, speed: float) -> RoutePilot:
	var r := RoutePilot.new()
	r.set_path(points)
	r.cruise = speed
	r.nerve = 5.0
	r.brakes = 5.0
	return r


## Où se tient le mécanicien i pour la voiture v : devant chaque roue, du côté qu'on voit.
func _wheel_spot(v: Vehicle, i: int) -> Vector2:
	var l := float(v.spec.length)
	return v.pos2 + Vector2((0.31 if i == 0 else -0.31) * l, float(v.spec.width) * 0.5 + 0.62)


## Pour y aller (ou en revenir), on contourne la voiture par l'avant ou par l'arrière.
func _around(n: Npc, v: Vehicle, i: int, to: Vector2) -> Vector2:
	var side_ := float(v.spec.width) * 0.5 + 0.45
	var from := n.pos2.y - v.pos2.y
	if (from < -side_) == (to.y - v.pos2.y < -side_):
		return to
	var x := v.pos2.x + (1.0 if i == 0 else -1.0) * (float(v.spec.length) * 0.5 + 0.75)
	if absf(from) >= side_ - 0.1 and absf(n.pos2.x - x) > 0.4:
		return Vector2(x, v.pos2.y + signf(from) * (side_ + 0.5))
	return Vector2(x, v.pos2.y - signf(from if absf(from) >= side_ - 0.1 else v.pos2.y - to.y) * (side_ + 0.5))


func _kneeling(e: Dictionary) -> bool:
	for i in crew.size():
		var n := crew[i]
		if calm(n) and n.pos2.distance_to(_wheel_spot(e.car, i)) > 0.35:
			return false
	return true


func _crew(delta: float) -> void:
	var job := {}
	for e in tests:
		if e.phase == "work" and is_instance_valid(e.car):
			job = e
	for i in crew.size():
		var n := crew[i]
		if not calm(n):
			continue
		hold(n)
		if job.is_empty():
			n.model.hands().work = ""
			var home: Vector2 = n.get_meta("home")
			var by := home
			for e in tests:
				if is_instance_valid(e.car) and (e.car as Vehicle).pos2.distance_to(n.pos2) < 4.6 and absf((e.car as Vehicle).speed) < 0.5:
					by = _around(n, e.car, i, home)
			if step(n, by, 2.6, delta, 0.3) and by == home:
				still(n, delta)
				# Ils suivent des yeux ce qui passe.
				var look_at_ := _passing(n.pos2, 60.0)
				face(n, look_at_ if look_at_ != Vector2.INF else n.pos2 + Vector2(0, 5), delta, 3.0)
			continue
		var v: Vehicle = job.car
		var to := _wheel_spot(v, i)
		if n.pos2.distance_to(to) > 0.3:
			n.model.hands().work = ""
			step(n, _around(n, v, i, to), 4.8, delta, 0.22)
		else:
			still(n, delta)
			# De trois quarts : on voit ses mains.
			n.facing = rotate_toward(n.facing, -PI / 2.0 + (0.6 if i == 0 else -0.6), 9.0 * delta)
			n.model.hands().work = "tyre" if job.t > 0.35 else ""


## La voiture la plus proche qui roule, à moins de r mètres.
func _passing(at_: Vector2, r: float) -> Vector2:
	var best := r
	var out := Vector2.INF
	for v: Vehicle in g.vehicles:
		if absf(v.speed) > 4.0 and v.pos2.distance_to(at_) < best:
			best = v.pos2.distance_to(at_)
			out = v.pos2
	return out


## Le mécanicien du troisième box : il tape, il écoute, il soupire, il retape.
func _mend(delta: float) -> void:
	if not calm(fixer):
		return
	hold(fixer)
	if not step(fixer, fixer.get_meta("home"), 1.8, delta, 0.3):
		fixer.model.hands().work = ""
		return
	still(fixer, delta)
	var beat := fposmod(t, 9.0)
	fixer.facing = rotate_toward(fixer.facing, 0.25, 5.0 * delta)
	fixer.model.hands().work = "mallet" if beat < 4.2 else ("peer" if beat < 6.6 else "")
	if beat < 4.2 and int(beat / 0.52) != int((beat - delta) / 0.52) and beat > 0.6:
		sound_at("port_clank", fixer.pos2, -19.0)
	_chat -= delta
	if beat > 6.7 and _chat < 0.0 and fixer.pos2.distance_to(p.pos2) < 14.0:
		_chat = rng.randf_range(16.0, 30.0)
		fixer.say(pick(C.FIXER_SAY), 3.6, true)


# ————————————————————————— Les commissaires —————————————————————————

func _marshal(m: Dictionary, delta: float) -> void:
	var n: Npc = m.npc
	if not is_instance_valid(n) or not n.alive or n.state == Npc.State.KNOCKED:
		return
	if not calm(n):
		n.deck_y = NAN
		return
	hold(n)
	if n.pos2.distance_to(m.at) > 0.7:
		# Bousculé : il remonte sur son estrade.
		n.deck_y = NAN
		step(n, m.at, 2.0, delta, 0.4)
		return
	n.deck_y = g._ground_at(m.at) + 0.5
	still(n, delta)
	_whistled -= delta / maxf(1.0, marshals.size())
	m.t = float(m.t) - delta
	if m.t <= 0.0:
		m.t = 0.35
		var where := _trouble(m.at)
		if (where != Vector2.INF) != bool(m.yellow):
			m.yellow = where != Vector2.INF
			StreetScene.hold_in(n.model, "m_flag_0" if m.yellow else "", Color("#f2c233"))
			if m.yellow:
				sound_at("whistle", n.pos2, -5.0)
				if ViewFrame.shows(n.pos2):
					n.say(C.MARSHAL_SAY.spin[0], 1.8, true)
		m.where = where
		m.end = racing() != null and racing().phase == "done"
		# À pied sur la piste : on se fait siffler.
		if p.vehicle == null and _whistled <= 0.0 and p.alive and g.world.net.on_kind(p.pos2, "circuit", -0.6) and n.pos2.distance_to(p.pos2) < 85.0 and marshals.all(func(o: Dictionary) -> bool: return o == m or (o.at as Vector2).distance_to(p.pos2) >= (m.at as Vector2).distance_to(p.pos2)):
			_whistled = 11.0
			sound_at("whistle", n.pos2, 0.0)
			n.model.hands().begin("halt")
			if ViewFrame.shows(n.pos2):
				n.say(pick(C.MARSHAL_SAY.walk), 2.8, true)
			else:
				g.hud.toast("Un commissaire siffle : « %s »" % pick(C.MARSHAL_SAY.walk), 3.0)
	var eye: Vector2 = m.where if m.yellow else _passing(n.pos2, 90.0)
	face(n, eye if eye != Vector2.INF else heart, delta, 4.0)
	n.model.hands().work = "checker" if m.yellow else ("cheer" if _joy > 0.7 else "")


## Une voiture arrêtée, à l'envers ou en travers sur la piste, dans son secteur.
func _trouble(at_: Vector2) -> Vector2:
	for v: Vehicle in g.vehicles:
		if v.pos2.distance_to(at_) > 95.0 or v is Boat or v.two_wheels:
			continue
		if marshals.any(func(o: Dictionary) -> bool: return (o.at as Vector2).distance_to(v.pos2) < at_.distance_to(v.pos2)):
			continue
		if not g.world.net.on_kind(v.pos2, "circuit", 1.5) or racing() != null and racing().phase in ["grid", "count", "done"]:
			continue
		if v.overturned or absf(v.speed) < 0.8 or path.way(path.index_near(v.pos2)).dot(v.forward) < -0.1:
			return v.pos2
	return Vector2.INF


# ————————————————————————— Les tribunes —————————————————————————

func _seat_crowd() -> void:
	_share = 0.0
	if open_now():
		_share = C.CROWD_CUP if racing() != null else C.CROWD * (0.35 if g.weather.wet > 0.4 else 1.0)
	view.fill(_share, rng, [C.SEAT.row, C.SEAT.at[0]])


## La coupe remplit les tribunes ; à la fermeture, tout le monde rentre (hors de la vue).
func fill_up() -> void:
	_seat_crowd()


func _crowd(delta: float) -> void:
	var c := racing()
	if c == null and _share > 0.0 and not open_now() and not ViewFrame.shows(_v(C.STANDS[0])) and not ViewFrame.shows(_v(C.STANDS[1])):
		_seat_crowd()
	if _share <= 0.0:
		if _murmur:
			_murmur.volume_db = -60.0
		return
	_joy = move_toward(_joy, 0.0, delta * (0.16 if c == null or c.phase != "done" else 0.05))
	if c != null and c.phase == "done" and c.pt < 0.1:
		_joy = 1.0
	# La vague.
	if _wave.is_empty():
		_next_wave -= delta
		if _next_wave <= 0.0:
			_next_wave = rng.randf_range(C.WAVE.every[0], C.WAVE.every[1])
			_wave = {"x": 546.0, "way": 1.0, "back": rng.randf() < 0.45} if rng.randf() < 0.6 else {"x": 603.0, "way": -1.0, "back": false}
			sound_at("crowd_cheer", _v(C.STANDS[0]) + Vector2(13, 6), -9.0)
	else:
		_wave.x = float(_wave.x) + float(_wave.way) * float(C.WAVE.speed) * delta
		if _wave.x > 604.0 or _wave.x < 545.0:
			_wave = {"x": 603.0, "way": -1.0, "back": false} if _wave.back else {}
	if _murmur == null:
		_murmur = loop("party_murmur", -60.0)
	var far := p.pos2.distance_to(Vector2(574, -795))
	_murmur.volume_db = linear_to_db(maxf(0.0005, 0.32 * clampf(1.0 - far / 75.0, 0.0, 1.0) * (0.4 + _share)))


## À quel point on se lève, à cet endroit de la tribune.
func _want(x: float, _s: int) -> float:
	var up := 0.0
	if not _wave.is_empty():
		up = 1.0 - smoothstep(0.5, 1.0, absf(x - float(_wave.x)) / float(C.WAVE.wide))
	if _joy > 0.05:
		# (Les plus enthousiastes restent debout le plus longtemps.)
		up = maxf(up, 1.0 if fposmod(x * 7.13, 1.0) < _joy else 0.0)
	return up


# ————————————————————————— S'asseoir dans la tribune —————————————————————————

func _by_stand() -> bool:
	if p.vehicle != null or not p.alive or p.carrying != "" or racing() != null or g.police.stars > 0:
		return false
	return p.pos2.distance_to(_v(C.STANDS[0]) + _v(C.SEAT.foot)) < 1.5


## Hauteur des pieds sur les marches, à z (repère de la tribune : + vers la piste).
static func tread(z: float) -> float:
	if z > 6.0:
		return 0.0
	if z > 4.5:
		return lerpf(1.3, 0.0, (z - 4.5) / 1.5)
	if z > 3.4:
		return 1.3
	return float(C.ROW.up) + float(C.ROW.rise) * floorf((3.4 - z) / float(C.ROW.deep))


func _climb_up() -> void:
	p.weapon = "fists"
	p.acting = true
	p.vel2 = Vector2.ZERO
	p.collision_layer = 0
	p.collision_mask = 0
	var c := _v(C.STANDS[0])
	g._decor.veil.pinned = view._stands[0]
	stand = {"phase": "up", "y": 0.0, "path": [c + _v(C.SEAT.foot), c + _v(C.SEAT.steps), c + _v(C.SEAT.aisle), c + _v(C.SEAT.at) + Vector2(0, 0.36), c + _v(C.SEAT.at)]}


func _climb_down() -> void:
	var c := _v(C.STANDS[0])
	stand.phase = "down"
	stand.path = [c + _v(C.SEAT.at) + Vector2(0, 0.36), c + _v(C.SEAT.aisle), c + _v(C.SEAT.steps), c + _v(C.SEAT.foot)]


func _sit(delta: float) -> void:
	if stand.is_empty():
		return
	if not p.alive or g._busted >= 0.0:
		_down_now()
		return
	p.collision_layer = 0
	p.collision_mask = 0
	p.acting = true
	if stand.phase == "sit":
		p.vel2 = Vector2.ZERO
		p.facing = rotate_toward(p.facing, PI / 2.0, 7.0 * delta)
		p.model.sit = move_toward(p.model.sit, 1.0, delta * 4.0)
		stand.t = float(stand.get("t", 0.0)) + delta
		# La vague l'emporte, lui aussi.
		pose = "cheer" if _want(p.pos2.x, 0) > 0.5 else ""
		if Controls.move().length() > 0.6 and float(stand.t) > 0.8:
			_climb_down()
			return
	else:
		pose = ""
		p.model.sit = move_toward(p.model.sit, 0.0, delta * 5.0)
		var way: Array = stand.path
		var to: Vector2 = way[0]
		var by := to - p.pos2
		p.pos2 = p.pos2.move_toward(to, 3.2 * delta)
		if by.length() > 0.08:
			# (Le dernier demi-pas se fait à reculons, vers le banc.)
			var back: bool = stand.phase == "up" and way.size() == 1
			p.facing = rotate_toward(p.facing, by.angle() + (PI if back else 0.0), 12.0 * delta)
			p.vel2 = by.normalized() * 3.2
		if p.pos2.distance_to(to) < 0.03:
			way.pop_front()
		if way.is_empty():
			if stand.phase == "up":
				stand.phase = "sit"
				stand.t = 0.0
			else:
				_down_now()
				return
	var c := _v(C.STANDS[0])
	stand.y = move_toward(float(stand.y), tread(p.pos2.y - c.y), delta * 3.4)
	p.deck_y = g._ground_at(c + Vector2(0, 7.4)) + float(stand.y)


func _down_now() -> void:
	if stand.is_empty():
		return
	stand = {}
	g._decor.veil.pinned = -1
	pose = ""
	p.acting = false
	p.model.sit = 0.0
	p.deck_y = NAN
	p.pos2 = _v(C.STANDS[0]) + _v(C.SEAT.foot) + Vector2(0, 0.2)
	p.collision_layer = Player.LAYER
	p.collision_mask = Player.MASK


## Assis : la vue s'ouvre sur la piste et suit les voitures.
func outlook_far() -> float:
	return 1.5


func outlook() -> Vector2:
	if stand.get("phase", "") != "sit":
		return Vector2.INF
	var v := _passing(p.pos2, 120.0)
	var to := Vector2(3, 9) if v == Vector2.INF else Vector2(clampf((v.x - p.pos2.x) * 0.3, -9.0, 14.0), 9.0)
	_eye = _eye.lerp(to, 0.02)
	return _eye


var _eye := Vector2(0, 9)


# ————————————————————————— Affichage —————————————————————————

func draw(delta: float) -> void:
	if not live or view == null:
		return
	super(delta)
	view.cheer(delta, _want, t)
	view.fade_stands()
	# La voiture fantôme du meilleur tour.
	view.ghost(best_style, clock.ghost_at(clock.time) if clock.running and not g.races.busy() else [])
	var c := racing()
	var red := 0
	var green := false
	if c:
		if c.phase == "count":
			red = clampi(ceili(c.pt / (c.DATA.BEAT * 3.0) * 5.0), 1, 5)
		green = c.phase == "run" and c.pt < 5.0
	elif open_now():
		green = not marshals.any(func(m: Dictionary) -> bool: return m.yellow)
		red = 0 if green else 5
	view.lights(red, green)
	_look -= delta
	if _look <= 0.0:
		_look = 0.1
		_tell()


## Le tableau de la tour : ce qu'il faut battre, son record, le chrono en cours.
func _tell() -> void:
	var next := mini(medals, C.MEDALS.size() - 1)
	var m: Dictionary = C.MEDALS[next]
	var now := "—"
	var c := racing()
	if c and c.phase in ["run", "done"]:
		now = "%.1f" % c.time
	elif clock.running:
		now = "%.1f" % clock.time
	elif clock.last > 0.0:
		now = "%.1f" % clock.last
	view.board([String(m.name).to_upper(), "%.1f" % float(m.time), "RECORD", "—" if clock.best == INF else "%.1f" % clock.best, "CHRONO", now])


## Sur la page de la coupe : les temps à battre, son record, l'école.
func notes() -> Array:
	var out := [{"k": "note", "text": "Piste libre : le chrono part tout seul sous le portique. " + " · ".join(range(C.MEDALS.size()).map(func(i: int) -> String: return "%s %.0f s%s" % [C.MEDALS[i].name, C.MEDALS[i].time, " ✓" if i < medals else " (+%d €)" % C.MEDALS[i].gain]))}]
	if clock.best < INF:
		out.append({"k": "note", "text": "Ton meilleur tour : %s. La voiture fantôme, c'est lui." % RaceSide.clock_text(clock.best)})
	out.append({"k": "note", "text": "Dans le box 4, l'école prête sa Flèche : %d €. Elle ne sort pas d'ici." % fee()})
	return out


func sights() -> Array:
	return [[Vector2(533, -793), "track"]]


func status() -> String:
	return ""


# ————————————————————————— Sauvegarde, essais —————————————————————————

var _saved := {}


func to_save() -> Dictionary:
	if clock == null:
		return _saved
	return {"clock": clock.to_save(), "style": best_style, "medals": medals, "owed": owed}


func from_save(d: Dictionary) -> void:
	_saved = d
	if clock:
		_restore()


func _restore() -> void:
	clock.from_save(_saved.get("clock", {}))
	best_style = String(_saved.get("style", "fleche"))
	medals = int(_saved.get("medals", 0))
	owed = int(_saved.get("owed", 0))


## « place circuit desk|school|stand|track|pits »
func trial(where: String) -> void:
	var to: Vector2 = {"desk": Vector2(533, -791.6), "school": _v(C.SCHOOL.at) + Vector2(-1.6, 2.6), "stand": _v(C.STANDS[0]) + _v(C.SEAT.foot), "track": path.at(-14), "pits": Vector2(505, -789)}.get(where, Vector2(533, -790))
	if p.vehicle:
		g._exit_vehicle()
	p.pos2 = to
	g._decor.build_around(to)
	g.camera.snap(to)
