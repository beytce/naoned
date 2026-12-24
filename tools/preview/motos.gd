extends "res://tools/preview/lieux.gd"
## Les véhicules du lot F (étape 41), filmés : monter en scooter, rouler, cabrer, tomber, la circulation, le jet-ski, la dépanneuse.
## xvfb-run … -s tools/preview/motos.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


func _bike(style: String, color: String, at: Vector2, cap: float) -> Vehicle:
	for v in g.vehicles.duplicate():
		if v.pos2.distance_to(at) < 14.0 and not v is Boat:
			g.parked.release(v)
			g._remove_vehicle(v)
	return g._add_vehicle({"id": "film_" + style, "kind": "extra", "style": style, "color": color, "x": at.x, "y": at.y, "heading": rad_to_deg(cap)})


func _hold(images: int) -> void:
	g.camera.snap(p.vehicle.pos2 if p.vehicle else p.pos2)
	for i in images:
		await process_frame
	n = 0


func _ride(v: Vehicle, seconds: float, way := Callable()) -> void:
	for i in int(seconds * 60.0):
		var road: Dictionary = g.world.net.nearest(v.pos2 + v.forward * 6.0, StreetNet.is_road)
		var d: Vector2 = road.dir if not road.is_empty() else v.forward
		if d.dot(v.forward) < 0.0:
			d = -d
		if not road.is_empty():
			# Sur la file de droite.
			var lane: Vector2 = (road.point as Vector2) + d.orthogonal() * -1.7
			d = (d * 7.0 + (lane - (v.pos2 + v.forward * 6.0))).normalized()
		if way.is_valid():
			d = way.call(d, i / 60.0)
		g._debug_push = d
		await shoot(1)


func _s_monter() -> void:
	g._debug_command(["time 17.6"])
	await _there(Vector2(110.6, 219.0), 0.6, 40)
	var v := _bike("libellule", "#6f9a8a", Vector2(114.2, 221.86), deg_to_rad(24.6))
	await _hold(20)
	await shoot(14)
	push(1.0, 0.55)
	await shoot(16)
	push(0, 0)
	await press("action")
	await until(func() -> bool: return p.vehicle == v and not g.gestures.busy(), 90)
	await shoot(30)
	await _ride(v, 4.0)
	g._debug_push = Vector2.ZERO
	Input.action_press("brake")
	await until(func() -> bool: return absf(v.speed) < 0.5, 120)
	Input.action_release("brake")
	await shoot(24)
	await press("action")
	await shoot(60)


func _s_roue() -> void:
	g._debug_command(["time 18.0"])
	var at := Vector2(377.9, -1077.8)
	await _there(at, 0.0, 30)
	var road: Dictionary = g.world.net.nearest(at, StreetNet.is_road)
	var v := _bike("rascasse", "#c4473a", road.pos if road.has("pos") else at, (road.dir as Vector2).angle())
	g._enter(v)
	await _hold(30)
	await _ride(v, 1.6)
	Input.action_press("jump")
	await _ride(v, 2.2)
	Input.action_release("jump")
	await _ride(v, 0.8)
	await _ride(v, 3.0, func(d: Vector2, t: float) -> Vector2: return d.rotated(0.5 * sin(t * 3.4)))


func _s_chute() -> void:
	g._debug_command(["time 16.5"])
	await _there(Vector2(-60, -1.0), 0.0, 30)
	var road: Dictionary = g.world.net.nearest(p.pos2, StreetNet.is_road)
	var v := _bike("rascasse", "#33404f", road.pos if road.has("pos") else p.pos2, (road.dir as Vector2).angle())
	g._enter(v)
	await _hold(30)
	await _ride(v, 1.0)
	var side := v.left_side()
	for i in 240:
		g._debug_push = side
		await shoot(1)
		if p.vehicle == null:
			break
	g._debug_push = Vector2.ZERO
	await shoot(260)


func _s_trafic() -> void:
	g._debug_command(["time 11"])
	await _there(Vector2(-58, 6), 0.0, 60)
	var k := 0
	for v in g.vehicles:
		if v.kind == "traffic" and k < 6 and not v.motorbike and v.pos2.distance_to(p.pos2) < 60.0:
			k += 1
	await shoot(360)


func _s_jet() -> void:
	g._debug_command(["time 17.2"])
	await _there(Vector2(-122.0, 246.6), PI, 40)
	await shoot(10)
	push(-1.0, 0.0)
	await shoot(24)
	push(0, 0)
	await press("action")
	await until(func() -> bool: return p.vehicle != null and not g.gestures.busy(), 90)
	var b := p.vehicle as Boat
	for i in 420:
		g._debug_push = Vector2(-0.35, 1.0).normalized() if i < 80 else (Vector2(-1, 0.1) if i < 200 else (Vector2(-0.3, 1.0) if i < 270 else Vector2(-1, -0.35)))
		if i in [150, 330]:
			Input.action_press("jump")
		if i in [160, 340]:
			Input.action_release("jump")
		await shoot(1)
	g._debug_push = Vector2.ZERO


## Le dépannage : la voiture qui fume, le crochet, le treuil, le client qui monte, l'arrivée chez Toinette.
func _tow_job(sort: String, hour: float) -> Array:
	g._debug_command(["time %.1f" % hour])
	await _there(Vector2(162.4, -118.6), -PI / 2.0, 30)
	var job: Dictionary = g.coups.start_tow(p.pos2, sort)
	job.contact = "toinette"
	g.jobs.active = job
	var s: TowJob = g.coups.rescue
	var truck: Vehicle
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and v.pos2.distance_to(s.base) < 14.0:
			truck = v
	var car := s.car
	var at := car.pos2 + car.forward * (float(car.spec.length) / 2.0 + float(truck.spec.length) / 2.0 + 2.6)
	truck.place(at, car.heading)
	truck.glide.snap(truck.pos2, truck.heading)
	return [s, truck]


func _s_depannage() -> void:
	var r := await _tow_job("stuck", 16.6)
	var s: TowJob = r[0]
	var truck: Vehicle = r[1]
	await _there(truck.pos2 + truck.right_side() * 3.2 - truck.forward * 1.0, truck.heading, 60)
	await shoot(40)
	await _to(truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.7) + truck.right_side() * 0.5, 0.35)
	await press("action")
	await until(func() -> bool: return g.coups.tow.held == "hand", 60)
	await shoot(8)
	var car := s.car
	await _to(car.pos2 + car.forward * (float(car.spec.length) / 2.0 + 0.7) + car.right_side() * 0.3, 0.35)
	await press("action")
	await until(func() -> bool: return g.coups.tow.held == "car", 60)
	await shoot(8)
	await _to(truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.4) + truck.right_side() * 1.25, 0.35)
	await press("action")
	await until(func() -> bool: return not truck.passenger.is_empty(), 420)
	await shoot(20)
	g._enter(truck)
	await _ride(truck, 5.0)


func _s_arrivee() -> void:
	var r := await _tow_job("stuck", 11.0)
	var s: TowJob = r[0]
	var truck: Vehicle = r[1]
	g.coups.tow.truck = truck
	g.coups.tow.held = "hand"
	g.coups.tow._hook_up(s.car)
	g.coups.tow.slack = 0.0
	g.coups.tow.link.up = 1.0
	s.car.hood = 0.0
	truck.passenger = s.client.look
	g.npcs.remove(s.client)
	s.client = null
	s.people.clear()
	s.go("drive")
	truck.place(s.base + Vector2(16.0, 9.6), PI)
	truck.glide.snap(truck.pos2, truck.heading)
	g._enter(truck)
	await _hold(40)
	for i in 130:
		g._debug_push = Vector2(-1, 0) if truck.pos2.x > s.base.x + 3.0 else Vector2.ZERO
		if g._debug_push == Vector2.ZERO:
			Input.action_press("brake")
		await shoot(1)
	Input.action_release("brake")
	await press("action")
	await shoot(30)
	await _to(truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.4) + truck.right_side() * 1.25, 0.35)
	await press("action")
	await shoot(260)
