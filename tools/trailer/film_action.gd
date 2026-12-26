extends "res://tools/trailer/film_lieux.gd"
## Les scènes d'action propres aux bandes-annonces : la poursuite, l'explosion dans le dos, le casino, la boîte de nuit.
## … -s tools/trailer/film_action.gd -- dossier scène[,scène…] 1 [zoom] [qualité]


var hud := false


## L'interface du jeu reste à l'écran quand la scène le demande.
func _hold_traffic() -> void:
	super()
	g.hud.visible = hud


func _route(names: Array) -> Array:
	var net: StreetNet = g.world.net
	var path: Array = []
	for i in names.size() - 1:
		path += g.police.roads.route(net.nodes[names[i]], net.nodes[names[i + 1]])
	return path


## Au volant, il suit ce trajet à fond ; done : ce qu'on fait à chaque image.
func _drive(pilot: RoutePilot, frames: int, nerve: float, each := Callable()) -> void:
	for i in frames:
		var v := p.driven
		if v == null:
			break
		pilot.nerve = float(v.sim.h.grip if v.sim else 20.0) * nerve
		pilot.cruise = float(v.spec.max_speed)
		pilot.brakes = 8.0
		var q := pilot.think(1.0 / 30.0, v, RoutePilot.around(v, g.vehicles, [], p))
		var d := Vector2.from_angle(v.heading + float(q.steer) * 0.9) * (1.0 if float(q.throttle) > 0.05 else 0.3)
		push(d.x, d.y)
		if each.is_valid():
			each.call(i)
		await shoot(1)


func _units(k: int, behind: float) -> void:
	var v := p.driven
	for i in k:
		var at := v.pos2 - v.forward * (behind + i * 9.0)
		var road: Dictionary = g.world.net.nearest(at, StreetNet.is_road)
		var d: Vector2 = road.dir if (road.dir as Vector2).dot(v.forward) > 0.0 else -(road.dir as Vector2)
		var u := car("police", "#ffffff", road.point, rad_to_deg(d.angle()), "police")
		u.police = true
		u.siren = true
		u.driver = Npc.LOOKS.officer(12 + i, NpcManager.POLICE_LOOK)
		u.speed = 12.0
		g.police.units.append({"v": u, "state": "drive", "aboard": 2, "crew": [], "route": [], "repath": 0.0, "stuck": 0.0, "reverse": 0.0})


func _pursuit(hour: float, style: String, color: String, names: Array, skip_m: int, stars: int, frames: int, heli := false) -> void:
	g._debug_command(["time %f" % hour])
	var path := _route(names)
	var pilot := RoutePilot.new()
	pilot.set_path(path)
	pilot.bold = true
	pilot.k = skip_m / 2
	var at: Vector2 = pilot.path[pilot.k]
	var dir := (pilot.path[pilot.k + 2] - at).angle()
	await _there(at, dir, 40)
	var v := car(style, color, at, rad_to_deg(dir))
	g._enter(v, false)
	v.speed = 12.0
	p.health = 900.0
	hud = true
	for i in 6:
		await process_frame
	g._debug_command(["wanted %d" % stars])
	_units(3, 11.0)
	if heli:
		g._debug_command(["heli"])
	n = 0
	await _drive(pilot, frames, 0.5, func(i: int) -> void:
		g.police.points = maxf(g.police.points, float(g.RULES.WANTED_STEPS[stars - 1]))
		g.police.last_known = v.pos2
		v.health = maxf(v.health, 60.0)
		if heli and not g.police.heli.is_empty():
			# Il serre la voiture de près : on le garde dans l'image.
			g.police.heli.pos = v.pos2 + Vector2(-1.0 + 2.5 * sin(i * 0.05), 1.5) - v.forward * 1.5
			g.police.heli.vel = v.vel2 if "vel2" in v else v.forward * v.speed)
	push(0, 0)


func _s_poursuite() -> void:
	var names: Array = preload("res://data/bus.gd").NODES.filter(func(x: String) -> bool: return g.world.net.nodes.has(x))
	await _pursuit(18.7, "fleche", "#c8412f", names, 60, 3, 420)


func _s_helico() -> void:
	var names: Array = preload("res://data/bus.gd").NODES.filter(func(x: String) -> bool: return g.world.net.nodes.has(x))
	names.reverse()
	await _pursuit(22.5, "comtesse", "#d9b13b", names, 120, 4, 420, true)


## Il s'éloigne sans se retourner ; la voiture brûle, puis saute.
func _s_boum() -> void:
	hud = false
	g._debug_command(["time 18.4"])
	await _there(Vector2(96.0, 86.5), 0.0, 60)
	for q: Vehicle in g.vehicles.duplicate():
		if q.pos2.distance_to(p.pos2) < 26.0:
			g._remove_vehicle(q)
	var v := car("berline", "#5f7d8c", Vector2(92.6, 86.2), 8.0)
	put(Vector2(95.4, 88.6), 0.2)
	# La caméra ne bouge presque pas : lui vient vers nous, la voiture reste derrière.
	var rail: Node = preload("res://tools/trailer/rail.gd").new(g)
	root.add_child(rail)
	rail.pitch = 40.0
	rail.at = Vector2(95.6, 88.6)
	rail.dist = 25.0
	rail.on = true
	v.health = 0.0
	v._check_fire()
	for i in 130:
		await process_frame
	n = 0
	push(0.24, 0.3)
	for i in 215:
		rail.at = Vector2(95.6 + i * 0.006, 88.6)
		await shoot(1)
	push(0, 0)
	rail.on = false
	rail.queue_free()


## Il fait descendre une conductrice, prend sa place et file.
func _s_vol() -> void:
	hud = true
	g._debug_command(["time 11"])
	var here := Vector2(96.0, 86.5)
	await _there(here, PI, 60)
	for q: Vehicle in g.vehicles.duplicate():
		if q.pos2.distance_to(here) < 24.0:
			g._remove_vehicle(q)
	var v := car("citadine", "#e8b53a", here + Vector2(-3.0, 0.0), 180.0)
	v.driver = Npc.random_look(RandomNumberGenerator.new())
	put(here + Vector2(1.4, 3.0), PI)
	for i in 30:
		await process_frame
	n = 0
	for i in 18:
		var to := v.pos2 + Vector2(0.9, 1.6) - p.pos2
		if to.length() < 0.5:
			break
		push(to.normalized().x, to.normalized().y)
		await shoot(1)
	push(0, 0)
	await press("action")
	for i in 70:
		if p.vehicle == v and not p.get("acting"):
			break
		await shoot(1)
	push(-1.0, 0.0)
	await shoot(70)
	push(0, 0)


func _s_boite() -> void:
	g._debug_command(["time 23.5"])
	g._debug_command(["place poulpe floor"])
	for i in 90:
		await process_frame
	n = 0
	await shoot(30)
	g._debug_command(["place poulpe go"])
	for k in 9:
		g._debug_command(["place poulpe " + ["left", "right", "up", "down"][k % 4]])
		await shoot(24)


func _s_machine() -> void:
	g._debug_command(["time 22.0"])
	p.money = 4000
	g._debug_command(["place grand_hotel slot"])
	for i in 90:
		await process_frame
	n = 0
	await shoot(20)
	await press("action")
	await shoot(40)
	await press("action")
	await shoot(150)


func _s_roulette() -> void:
	g._debug_command(["time 22.0"])
	p.money = 4000
	g._debug_command(["place grand_hotel roulette"])
	for i in 90:
		await process_frame
	n = 0
	await shoot(20)
	await press("action")
	await shoot(40)
	await press("action")
	await shoot(200)
