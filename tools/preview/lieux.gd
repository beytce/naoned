extends "res://tools/preview/coups.gd"
## Les grands lieux (étape 41, lot E), filmés : l'hôtel, la boîte de nuit, la station-service, le train, le circuit, les calanques.
## xvfb-run … -s tools/preview/lieux.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


func _there(at: Vector2, facing: float, settle := 60) -> void:
	g._debug_push = Vector2.ZERO
	put(at, facing)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in settle:
		await process_frame
	n = 0


func _s_gare() -> void:
	g._debug_command(["time 10.4"])
	var r: Railway = g.places.rail
	r.pos = r.stop_s(0)
	r.state = "stop"
	r.stop = 0
	r.left = 13.0
	await _there(Vector2(126.0, -270.4), -PI / 2.0)
	await shoot(20)
	await _to(r.door(2, 2.2), 0.6)
	await press("action")
	await until(func() -> bool: return r.me.get("phase", "") == "ride", 120)
	await until(func() -> bool: return r.state == "run", 600)
	await shoot(330)


func _s_voyage() -> void:
	g._debug_command(["time 18.4"])
	g.places.rail.trial("voyage")
	await _there(p.pos2, 0.0, 30)
	await shoot(420)


func _s_halte() -> void:
	g._debug_command(["time 17.2"])
	var r: Railway = g.places.rail
	r.trial("voyage")
	r.pos = r.stop_s(1) - 26.0
	r.v = 6.0
	await _there(p.pos2, 0.0, 10)
	await until(func() -> bool: return r.state == "stop", 300)
	await shoot(30)
	await press("action")
	await until(func() -> bool: return r.me.is_empty(), 90)
	await _to(p.pos2 + Vector2(2.5, 2.0))
	await shoot(260)


func _s_passage() -> void:
	g._debug_command(["time 11"])
	var r: Railway = g.places.rail
	var gate: Dictionary = r.rails.gates[1]
	r.pos = 88.0
	r.state = "run"
	r.stop = 1
	r.up = 1
	r.v = 8.0
	await _there(Vector2(gate.x, gate.y) + Vector2(4.0, 9.0), -PI / 2.0, 20)
	await shoot(330)


func _s_belvedere() -> void:
	g._debug_command(["time 19.2"])
	await _there(Vector2(382.0, -930.5), PI / 2.0, 30)
	await _to(Vector2(382.0, -928.6), 0.5)
	await press("action")
	await shoot(20)
	push(-0.6, 1.0)
	await shoot(200)
	push(0, 0)
	await press("roll")
	await shoot(30)


# ————————————————————————— Le circuit —————————————————————————

func _track(at: Vector2, hour := 15.0) -> Circuit:
	g._debug_command(["time %.1f" % hour])
	await _there(at, -PI / 2.0, 30)
	var r: Circuit = g.places.track
	await until(func() -> bool: return r.live and r._todo.is_empty(), 200)
	return r


func _s_stands() -> void:
	var r: Circuit = await _track(Vector2(503.0, -787.6), 10.5)
	var e: Dictionary = r.tests[0]
	e.car.place(Vector2(470.0, -784.6), 0.5)
	e.pilot = r._lane([e.car.pos2, Vector2(478, -787.6), Vector2(486, -790.4), Vector2(498, -791.4)], 8.0)
	e.car.speed = 7.0
	e.phase = "in"
	await shoot(420)


## Un tour au volant, avec la voiture fantôme devant ou derrière.
func _s_tour() -> void:
	var r: Circuit = await _track(Vector2(505.0, -771.0))
	g._debug_command(["board fleche 0 0"])
	await until(func() -> bool: return false, 3)
	var v: Vehicle = p.vehicle
	v.place(r.path.at(-20), 0.0)
	# Un meilleur tour un rien plus lent, pour la voir.
	var pilot := r.path.pilot()
	pilot.find(v.pos2)
	pilot.bold = true
	for pass_ in 2:
		var s := 0
		while s < 1100:
			s += 1
			pilot.nerve = float(v.sim.h.grip) * (0.42 if pass_ == 0 else 0.56)
			pilot.cruise = float(v.spec.max_speed)
			pilot.brakes = 8.0
			var q := pilot.think(1.0 / 30.0, v, RoutePilot.around(v, g.vehicles, [], p))
			var d := Vector2.from_angle(v.heading + float(q.steer) * 0.9) * (1.0 if float(q.throttle) > 0.05 else 0.3)
			push(d.x, d.y)
			if pass_ == 0:
				await process_frame
				if r.clock.last > 0.0:
					break
			else:
				await shoot(1)
				if s > 420:
					break
	push(0, 0)


func _s_tribune() -> void:
	var r: Circuit = await _track(Vector2(555.0, -786.6))
	await shoot(10)
	await _to(Vector2(555.0, -790.2))
	r._next_wave = 3.4
	await press("action")
	await shoot(400)
	push(0, 1)
	await shoot(70)
	push(0, 0)


func _s_coupe() -> void:
	var r: Circuit = await _track(Vector2(533.0, -791.8))
	p.money = 900
	await until(func() -> bool: return String(g.races._open_desk.get("id", "")) == "restanques", 90)
	g._debug_command(["board berline 0 0"])
	await until(func() -> bool: return false, 3)
	p.vehicle.place(Vector2(531.0, -789.6), 0.0)
	await shoot(20)
	g.races._sign("restanques", false)
	await until(func() -> bool: return g.races.run != null, 90)
	var run: RaceRun = g.races.run
	var pilot := run.path.pilot()
	pilot.bold = true
	for i in 520:
		if run.phase == "run":
			if pilot.k == 0:
				pilot.find(p.vehicle.pos2)
			pilot.nerve = 11.0
			pilot.cruise = 40.0
			pilot.brakes = 8.0
			var q := pilot.think(1.0 / 30.0, p.vehicle, RoutePilot.around(p.vehicle, g.vehicles, [], p))
			var d := Vector2.from_angle(p.vehicle.heading + float(q.steer) * 0.9) * (1.0 if float(q.throttle) > 0.05 else 0.3)
			push(d.x, d.y)
		elif run.phase == "count" and run.pt > 2.75:
			push(1, 0)
		await shoot(1)
	push(0, 0)


# ————————————————————————— Les calanques —————————————————————————

func _cove(at: Vector2, facing: float, hour := 15.0, settle := 150) -> Coves:
	g._debug_command(["time %.1f" % hour])
	g._debug_command(["weather clear"])
	await _there(at, facing, settle)
	return g.places.coves


## Neuf mètres, deux tours, tout droit dans l'eau.
func _s_plongeoir() -> void:
	var b: Coves = await _cove(Vector2(-432.0, 260.2), PI / 2.0)
	await shoot(10)
	await _to(Vector2(-432.0, 263.9), 0.3)
	await shoot(24)
	await press("action")
	var done := false
	for k in 90:
		if not b.leap.is_empty() and b.leap.phase == "fly":
			var left: float = float(b.leap.total) - float(b.leap.t)
			var hold: bool = float(b.leap.t) > 0.1 and not done
			if left < 0.62 and Coves.off(float(b.leap.rot) - 0.75) < 0.25:
				done = true
				hold = false
			if hold:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		await shoot(1)
	Input.action_release("jump")
	await shoot(50)


func _s_plongeurs() -> void:
	await _cove(Vector2(-401.6, 236.4), -0.6)
	await shoot(560)


func _s_corde() -> void:
	var b: Coves = await _cove(Vector2(-388.4, 231.0), PI)
	p.sea = 2.0
	p.swimming = true
	await shoot(20)
	await _to(Vector2(-391.4, 228.4), 0.5)
	await press("action")
	await until(func() -> bool: return b.leap.is_empty(), 90)
	await shoot(40)


func _s_epave() -> void:
	var b: Coves = await _cove(Vector2(-484.0, 212.4), 2.2, 14.0)
	b.kit = true
	p.sea = 2.0
	p.swimming = true
	p.breath = 20.0
	await shoot(24)
	await press("jump")
	await _to(Vector2(-485.8, 213.8), 0.7)
	await press("action")
	await shoot(20)
	await _to(Vector2(-479.6, 224.6), 0.8)
	await press("action")
	await shoot(60)


func _s_crique() -> void:
	await _cove(Vector2(-479.0, 151.0), -PI / 2.0, 11.0)
	await shoot(24)
	await _to(Vector2(-476.2, 146.2), 0.4)
	await shoot(60)
	await _to(Vector2(-492.0, 141.0), 0.6)
	await shoot(90)


func _s_cabanon() -> void:
	await _cove(Vector2(-372.0, 156.0), PI, 10.0)
	await shoot(24)
	await _to(Vector2(-383.6, 154.4), 0.6)
	await shoot(110)


## La nuit : derrière un pilier, un garde passe ; par derrière, puis la malle.
func _s_grotte() -> void:
	g._debug_command(["time 13"])
	var b: SmugglerCave = g.places.cave
	b.rng.seed = 4
	p.tools.append("picks")
	await _there(b.h.street + Vector2(0, 2.6), -PI / 2.0, 90)
	await shoot(20)
	push(0, -1)
	await until(func() -> bool: return b.live and g.halls.phase == "", 160)
	push(0, 0)
	await shoot(40)
	for q in b.crew:
		if q.state == "nap":
			continue
		for k in 900:
			var m: Npc = q.n
			if m.state == Npc.State.KNOCKED or b.alert:
				break
			var back := m.pos2 - Vector2.from_angle(m.facing) * 1.0
			var seen: bool = absf(angle_difference(m.facing, (p.pos2 - m.pos2).angle())) < 1.6 and p.pos2.distance_to(m.pos2) < 11.0 and g.world.clear_sight(m.pos2, p.pos2)
			var way: Vector2 = (p.pos2 - m.pos2) if seen and p.pos2.distance_to(m.pos2) > 3.0 else g.world.halls.toward(p.pos2, back) - p.pos2
			push(way.normalized().x, way.normalized().y)
			if p.pos2.distance_to(m.pos2) < 1.5 and not seen and p.attack_cooldown <= 0.0:
				p.facing = (m.pos2 - p.pos2).angle()
				Input.action_press("attack")
			else:
				Input.action_release("attack")
			await shoot(1)
		Input.action_release("attack")
		push(0, 0)
	await _to(b._chest() + Vector2(0, 0.85), 0.35)
	await press("action")
	for k in 200:
		if b.hand == null:
			break
		if b.hand.in_zone() and k % 4 == 0:
			Input.action_press("action")
		elif k % 4 == 2:
			Input.action_release("action")
		await shoot(1)
	Input.action_release("action")
	await shoot(80)
