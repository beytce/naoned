extends "res://tools/preview/coups.gd"
## Les grands lieux (étape 41, lot E), filmés : l'hôtel, la boîte de nuit, la station-service, le train, le circuit, les calanques.
## xvfb-run … -s tools/preview/lieux.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


func _there(at: Vector2, facing: float, settle := 60) -> void:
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
