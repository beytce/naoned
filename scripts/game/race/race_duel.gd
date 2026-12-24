class_name RaceDuel
extends RefCounted
## Le duel au feu rouge (étape 41, lot B) : arrêté à un feu, une voiture vient se ranger à côté ; on klaxonne pour dire
## oui, et au vert on fonce jusqu'à une ligne tracée quelques rues plus loin. Le feu suivant : on l'oublie.

const DATA := preload("res://data/races.gd")
const WHO := ["nino", "lola", "gomme", "crampon", "mado"]
const ASK := ["On voit qui passe le prochain feu en premier ?", "Jolie voiture. Elle roule ?", "Quatre-vingts euros que tu vois mes feux arrière.", "Tu vas rester là longtemps, ou on s'amuse ?"]

var side: Object
var g: Node
var p: Player
var state := ""
var t := 0.0
var v: Vehicle
var who := ""
var _pilot: RoutePilot
var _stop := []
var _seen := ""
var _wait := 60.0
## Il s'arrête d'abord à cette distance derrière le joueur (m), puis il se range à côté.
const BEHIND := 11.0
var _swung := false
var via: Array = []


func _init(s: Object) -> void:
	side = s
	g = s.g
	p = s.p


## Quelqu'un attend une réponse au klaxon.
func asks() -> bool:
	return state == "asks"


## Le feu où le joueur est arrêté : [carrefour, groupe, arrivée], ou [].
func _light() -> Array:
	var car := p.driven
	var s: TrafficSignals = g.world.signals
	for i in s.signals.size():
		if Vector2(s.signals[i].x, s.signals[i].y).distance_squared_to(car.pos2) > 900.0:
			continue
		for arm: Dictionary in s.signals[i].arms:
			var at := Vector2(arm.stop[0], arm.stop[1])
			var dir := Vector2(arm.dir[0], arm.dir[1])
			var d := at - car.pos2
			if car.forward.dot(dir) > 0.8 and d.dot(dir) > -3.0 and d.dot(dir) < 11.0 and absf(d.cross(dir)) < 4.5:
				return [i, int(arm.group), arm]
	return []


## Secondes avant le vert.
func _to_green(i: int, group: int) -> float:
	var s: TrafficSignals = g.world.signals
	var x := fposmod(s.time + s._offsets[i] + (TrafficSignals.CYCLE / 2.0 if group == 1 else 0.0), TrafficSignals.CYCLE)
	return 0.0 if x < TrafficSignals.GREEN else TrafficSignals.CYCLE - x


func green() -> bool:
	return _stop.is_empty() or _to_green(_stop[0], _stop[1]) <= 0.0


func physics(delta: float) -> void:
	t += delta
	match state:
		"":
			_wait -= delta
			if _wait > 0.0 or side.busy() or p.driven == null or absf(p.driven.speed) > 0.6 or not CarPhysics.fits(p.driven) or p.driven.style == "bus" or g.streets.asleep:
				return
			if not g.streets.quiet() or g.streets.scene:
				return
			var l := _light()
			if l.is_empty():
				_seen = ""
				return
			var key := "%d_%d" % [l[0], l[1]]
			if key == _seen or _to_green(l[0], l[1]) < 9.0:
				return
			_seen = key
			if g.streets.rng.randf() < float(DATA.DUEL.chance):
				challenge(l)
		"coming":
			if _lost():
				return
			v.ai_controls = _pilot.think(delta, v, RoutePilot.around(v, g.vehicles, [], p))
			# Il attend derrière que la voie d'en face soit libre, puis il se déporte.
			if not _swung and v.pos2.distance_to(p.driven.pos2) < BEHIND + 5.0 and _side_free():
				_swing()
			if t > 12.0 and v.pos2.distance_to(p.driven.pos2) > 7.0 or not _swung and green():
				stop()
				return
			if _swung and absf(v.speed) < 0.5 and (_pilot.arrived or v.pos2.distance_to(p.driven.pos2) < 5.5) or t > 12.0:
				_go("asks")
				v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
				v.say(ASK[g.streets.rng.randi() % ASK.size()], 4.0)
				g.sound.play("horn", -14.0)
				g.hud.toast("%s te défie : %d €. Klaxonne (%s) pour accepter." % [DATA.RIVALS[who].name, int(DATA.DUEL.bet), Controls.pad("horn") if Controls.last_device == "gamepad" else "H"], 5.0)
		"asks":
			if _lost():
				return
			v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
			if Controls.just("horn"):
				g.hud.hush()
				accept()
			elif green() or t > 12.0:
				v.say("Dégonflé !", 2.4)
				stop()


## Personne sur la voie d'en face, à côté du joueur et un peu plus loin.
func _side_free() -> bool:
	var car := p.driven
	var from := car.pos2 + car.forward.orthogonal() * 3.1 - car.forward * 9.0
	for o: Vehicle in g.vehicles:
		if o != car and o != v and Geometry2D.get_closest_point_to_segment(o.pos2, from, from + car.forward * 30.0).distance_to(o.pos2) < 3.2:
			return false
	return true


func _swing() -> void:
	_swung = true
	var car := p.driven
	var to := car.pos2 + car.forward.orthogonal() * 3.1 + car.forward * 0.4
	var line := []
	var reach := v.pos2.distance_to(to)
	for i in 9:
		var u := i / 8.0
		var along := v.pos2 + v.forward * reach * u
		line.append(along.lerp(to - car.forward * reach * (1.0 - u), smoothstep(0.0, 0.8, u)))
	_pilot.set_path(line)
	_pilot.cruise = 6.0


## Le joueur est parti, ou la voiture n'en est plus une.
func _lost() -> bool:
	if not is_instance_valid(v) or v.wrecked or p.driven == null or v == p.vehicle or g.police.stars > 0 or p.driven.pos2.distance_to(v.pos2) > 75.0 or state == "asks" and absf(p.driven.speed) > 3.0:
		stop()
		return true
	return false


func _go(s: String) -> void:
	state = s
	t = 0.0


## Une voiture arrive par derrière et se range sur la file d'à côté. Vrai : elle est en route.
func challenge(l: Array) -> bool:
	var net: StreetNet = g.world.net
	var car := p.driven
	var near := net.nearest(car.pos2, StreetNet.is_road)
	if near.is_empty():
		return false
	var st: Dictionary = net.streets[near.street]
	var forth: bool = (near.dir as Vector2).dot(car.forward) > 0.0
	var room: float = float(near.s) if forth else float(st.length) - float(near.s)
	if room < 30.0:
		return false
	_stop = l
	var node := String(g.world.signals.signals[l[0]].id)
	if not net.at_node.has(node):
		node = st.b if forth else st.a
	via = _run_from(net, node, int(near.street))
	if via.is_empty():
		return false
	# Il vient derrière lui, sur sa file ; il se déportera à gauche le moment venu.
	_swung = false
	var far := minf(room - 2.0, 62.0)
	var line := []
	for i in range(int(far / 2.0), int(BEHIND / 2.0) - 1, -1):
		var s: float = float(near.s) - i * 2.0 * (1.0 if forth else -1.0)
		var q := net.point_at(near.street, s)
		var d := net.dir_at(near.street, s) * (1.0 if forth else -1.0)
		line.append(q - d.orthogonal() * 1.7)
	if line.size() < 8 or ViewFrame.shows(line[0]) or g.vehicles.any(func(o: Vehicle) -> bool: return o != car and line.any(func(q: Vector2) -> bool: return o.pos2.distance_to(q) < 2.6)):
		return false
	who = WHO[g.streets.rng.randi() % WHO.size()]
	var spec: Dictionary = DATA.RIVALS[who]
	v = g.streets.car(spec.car, spec.color, line[0], ((line[2] as Vector2) - line[0]).angle(), spec.name)
	v.driver = (Npc.LOOKS.NAMED[spec.name] as Dictionary).duplicate(true)
	v.speed = 7.0
	_pilot = RoutePilot.new()
	_pilot.set_path(line)
	_pilot.cruise = 9.0
	_pilot.bold = true
	_go("coming")
	return true


## Un parcours au hasard depuis ce carrefour, sans demi-tour : [carrefours].
func _run_from(net: StreetNet, node: String, came: int) -> Array:
	var ids: Array = net.nodes.keys()
	var here: Vector2 = net.nodes[node]
	for i in 40:
		var to: String = ids[g.streets.rng.randi() % ids.size()]
		var d := (net.nodes[to] as Vector2).distance_to(here)
		if d < 230.0 or d > 620.0:
			continue
		var streets := RacePath.between(net, node, to, false)
		if streets.is_empty() or int(streets[0][0]) == came:
			continue
		var sum := 0.0
		var at := node
		var out := [node]
		for e: Array in streets:
			var st: Dictionary = net.streets[e[0]]
			sum += float(st.length)
			at = st.a if e[1] else st.b
			out.append(at)
		if sum >= float(DATA.DUEL.run[0]) and sum <= float(DATA.DUEL.run[1]):
			return out
	return []


func accept() -> void:
	if not p.can_pay(int(DATA.DUEL.bet)):
		v.say("Reviens quand tu auras de quoi parier.", 3.0)
		stop()
		return
	g.streets.stop()
	var car := p.driven
	var lead := [car.pos2, car.pos2 + car.forward * 4.0]
	var run: RaceRun = side._new_run({"via": via, "lead": lead, "loop": false, "rivals": [who], "against": v, "level": 2, "title": "Duel", "go": green, "arch": false})
	side._race_id = ""
	side.run = run
	run.on_end = _ended
	if not run.setup(car):
		side.run = null
		stop()
		return
	state = "race"
	v.say("Au vert !", 2.2)
	run.say_big("Au vert !", Color("#ffcf5a"), 1.6)


func _ended(r: Dictionary) -> void:
	var bet := int(DATA.DUEL.bet)
	var won: bool = not r.get("out", false) and int(r.place) == 1
	side.duels[0 if won else 1] += 1
	if won:
		p.dirty += bet
		g.sound.play("buy")
		g.hud.recap("Duel gagné", ["%s range sa fierté." % DATA.RIVALS[who].name, "+%d € (argent sale)" % bet], Color("#3e9f62"))
	else:
		p.pay(mini(bet, p.purse()))
		g.hud.recap("Duel perdu", [String(r.get("why", "%s était déjà là." % DATA.RIVALS[who].name)), "−%d €" % bet], Color("#d4475a"))
	if is_instance_valid(v):
		v.say(DATA.RIVALS[who].lose if won else DATA.RIVALS[who].win, 3.4)
	side._close(true)
	state = ""
	v = null
	_wait = float(DATA.DUEL.every)
	g._save()


## Il s'en va : au vert, sans se retourner.
func stop() -> void:
	if v and is_instance_valid(v) and state != "race" and v != p.vehicle:
		var pilot := RoutePilot.new()
		var pts := RacePath.build(g.world, via, false, false, [v.pos2, v.pos2 + v.forward * 5.0]) if not via.is_empty() else null
		if pts:
			pilot = pts.pilot()
			pilot.find(v.pos2)
			pilot.cruise = 12.0
			side._going.append({"v": v, "pilot": pilot, "wait": 0.4})
		else:
			v.kind = "extra"
	if state != "race":
		v = null
	state = ""
	_wait = float(DATA.DUEL.every) * 0.5


## Le jeu demande si la voiture du joueur est tenue : jamais avant le feu.
func drives(_v: Vehicle) -> Dictionary:
	return {}
