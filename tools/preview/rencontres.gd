extends "res://tools/preview/quotidien.gd"
## Les imprévus de la rue (étape 41), filmés : chaque scène est montée près du joueur, qui s'en mêle avec les vrais boutons.
## xvfb-run … -s tools/preview/rencontres.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]

const WHERE := {"spill": Vector2(104, 60), "cart": Vector2(104, 60), "breakdown": Vector2(40, 60), "groom": Vector2(40, 60), "hitch": Vector2(40, 60), "drift": Vector2(386, 160)}
const HOUR := {"racket": 21.5, "groom": 15.0}


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	for id: String in ids:
		out = dir if ids.size() == 1 else dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		await _set_up(id, zoom)
		if g.streets.scene:
			await call("_g_" + id, g.streets.scene)
		print("fini %s %d" % [id, n])
	quit()


func _set_up(id: String, zoom: float) -> void:
	RenderingServer.render_loop_enabled = false
	push(0, 0)
	g.streets.stop()
	g.police.clear()
	g._debug_command(["weather clear"])
	g._debug_command(["time %f" % float(HOUR.get(id, 10.5))])
	if p.vehicle:
		p.vehicle = null
	p.weapon = "fists"
	p.health = 100.0
	var at: Vector2 = WHERE.get(id, Vector2(104.0, 93.0))
	put(at, 0.0)
	g.camera.snap(at)
	for x: float in [-45.0, 45.0, 0.0]:
		for y: float in [-45.0, 45.0, 0.0]:
			g._decor.build_around(at + Vector2(x, y))
	for i in 60:
		await process_frame
	g.streets.rng.seed = int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 11
	if not g.streets.start(id, at):
		print("impossible : ", id)
		return
	var s: StreetScene = g.streets.scene
	var q := s.mark()
	var best := q + Vector2(0, 6)
	for a: float in [0.0, PI, 0.5, 2.6, PI / 2.0]:
		var c := q + Vector2.from_angle(a) * 6.5
		if not g.world.blocked(c, 0.5) and not g.world.is_sea(c) and g.world.clear_path(c, q, 0.4):
			best = c
			break
	put(best, (q - best).angle())
	g.camera.snap(best)
	Settings.cam_zoom = 0.62 * zoom
	for i in 24:
		await process_frame


## Va vers un point qui peut bouger, en filmant.
func to(where: Callable, near := 1.4, limit := 200, run := false) -> void:
	var path: Array = []
	for i in limit:
		var q: Vector2 = where.call()
		if p.pos2.distance_to(q) < near:
			break
		if i % 20 == 0:
			path = [] if g.world.clear_path(p.pos2, q, 0.35) else g.streets.scene.way(p.pos2, q)
			while path.size() > 1 and g.world.clear_path(p.pos2, path[1], 0.35):
				path.pop_front()
		if not path.is_empty() and p.pos2.distance_to(path[0]) < 0.8:
			path.pop_front()
		var d: Vector2 = ((q if path.is_empty() else path[0]) - p.pos2).normalized()
		push(d.x, d.y)
		if run and i % 10 == 2 and p.vel2.length() < Player.WALK * 1.15:
			await press("sprint")
		await shoot(1)
	push(0, 0)


func till(cond: Callable, limit := 120) -> void:
	for i in limit:
		if cond.call():
			return
		await shoot(1)


func _g_snatch(s: StreetScene) -> void:
	await till(func() -> bool: return s.phase == "flight", 150)
	await shoot(8)
	await to(func() -> Vector2: return s.thief.pos2 if s.phase == "flight" else p.pos2, 0.5, 260, true)
	await shoot(24)
	await to(func() -> Vector2: return s.bag_at, 1.0, 60)
	await press("action")
	await till(func() -> bool: return s.phase == "carried", 30)
	await shoot(10)
	await to(func() -> Vector2: return s.lady.pos2, 1.6, 240)
	await press("action")
	await shoot(70)


func _g_tourist(s: StreetScene) -> void:
	await shoot(30)
	await to(func() -> Vector2: return s.her.pos2, 1.6)
	await press("action")
	await shoot(30)
	await to(func() -> Vector2: return s.place.at, 2.0, 90)
	var last: Array = s.way(p.pos2, s.place.at)
	put(last[maxi(0, last.size() - 3)], 0.0)
	s.her.pos2 = p.pos2 + Vector2(1.2, 0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in 20:
		await process_frame
	await to(func() -> Vector2: return s.place.at, 2.0, 120)
	await shoot(80)


func _g_snapshot(s: StreetScene) -> void:
	await shoot(24)
	await to(func() -> Vector2: return s.a.pos2, 1.8)
	await press("action")
	await shoot(24)
	push(0.2, 1)
	await shoot(24)
	push(0, 0)
	await shoot(10)
	await press("action")
	await shoot(60)
	await press("action")
	await shoot(100)


func _g_brawl(s: StreetScene) -> void:
	await shoot(50)
	s.pt = 9.5
	await shoot(80)
	await to(func() -> Vector2: return s.at, 1.7)
	await press("action")
	await shoot(110)


func _g_racket(s: StreetScene) -> void:
	await shoot(70)
	await to(func() -> Vector2: return s.at, 3.4)
	await press("action")
	for i in 24:
		if s.phase != "fight":
			break
		p.health = maxf(p.health, 60.0)
		var near: Npc = null
		for n_: Npc in s.thugs:
			if is_instance_valid(n_) and n_.alive and n_.state == Npc.State.FIGHT and (near == null or n_.pos2.distance_to(p.pos2) < near.pos2.distance_to(p.pos2)):
				near = n_
		if near == null:
			break
		await to(func() -> Vector2: return near.pos2 if is_instance_valid(near) else p.pos2, 1.8, 30)
		p.facing = (near.pos2 - p.pos2).angle()
		await press("attack")
		# Deux coups qui s'enchaînent, puis un temps.
		await shoot(9 if i % 3 != 2 else 26)
	await till(func() -> bool: return s.over, 200)
	await shoot(70)


func _g_cat(s: StreetScene) -> void:
	await shoot(30)
	await to(func() -> Vector2: return s.at, 1.2)
	await press("action")
	await till(func() -> bool: return s.phase == "holding", 120)
	await shoot(20)
	await to(func() -> Vector2: return s.man.pos2, 1.6)
	await press("action")
	await shoot(50)
	push(1, 0.2)
	await shoot(60)
	push(0, 0)
	await shoot(30)


func _g_spill(s: StreetScene) -> void:
	await till(func() -> bool: return s.phase == "roll", 90)
	await shoot(20)
	for i in 14:
		if s.phase != "roll":
			break
		await to(func() -> Vector2: return s.goal if s.goal != Vector2.INF and s.phase == "roll" else p.pos2, 0.8, 50, true)
	await to(func() -> Vector2: return s.man.pos2, 1.6, 200)
	await press("action")
	await shoot(70)


func _g_fugitive(s: StreetScene) -> void:
	await till(func() -> bool: return s.man.pos2.distance_to(p.pos2) < 2.3, 120)
	await shoot(16)
	await press("action")
	await till(func() -> bool: return s.phase == "free", 130)
	await shoot(90)


func _g_briefcase(s: StreetScene) -> void:
	await till(func() -> bool: return s.phase == "alone", 100)
	await shoot(16)
	await to(func() -> Vector2: return s._case_at, 1.1)
	await press("action")
	await till(func() -> bool: return s.phase == "mine", 40)
	await to(func() -> Vector2: return s.man.pos2, 1.7, 260, true)
	await press("action")
	await shoot(80)


func _g_bags(s: StreetScene) -> void:
	await shoot(30)
	await to(func() -> Vector2: return s.lady.pos2, 1.7)
	await press("action")
	await shoot(40)
	for i in 6:
		await to(func() -> Vector2: return s.lady.pos2 + Vector2(0.4, 1.5), 0.9, 30)
		await shoot(12)
	var last: Array = s.way(s.lady.pos2, s._home)
	s.lady.pos2 = last[maxi(0, last.size() - 2)]
	put(s.lady.pos2 + Vector2(0.4, 1.4), 0.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in 20:
		await process_frame
	for i in 9:
		if s.over:
			break
		await to(func() -> Vector2: return s.lady.pos2 + Vector2(0.4, 1.5), 0.9, 30)
		await shoot(12)
	await shoot(80)


func _g_cart(s: StreetScene) -> void:
	await till(func() -> bool: return s.phase == "runaway", 90)
	await shoot(6)
	await to(func() -> Vector2: return s._pos, 1.8, 160, true)
	await press("action")
	await till(func() -> bool: return s.over, 260)
	await shoot(70)


func _g_breakdown(s: StreetScene) -> void:
	s._lucky = false
	await shoot(40)
	await to(func() -> Vector2: return s._nose() + s.car.forward * 0.25, 1.0)
	await press("action")
	await till(func() -> bool: return s.phase == "push", 160)
	var tail := func() -> Vector2: return s.car.pos2 - s.car.forward * (float(s.car.spec.length) / 2.0 + 0.42)
	var side_: Vector2 = s.car.right_side() * (float(s.car.spec.width) / 2.0 + 0.9)
	await to(func() -> Vector2: return s.car.pos2 + side_ + s.car.forward * 2.0, 0.6, 60)
	await to(func() -> Vector2: return tail.call() + side_ - s.car.forward * 0.6, 0.6, 60)
	await to(tail, 0.6, 60)
	push(s.car.forward.x, s.car.forward.y)
	await till(func() -> bool: return s.over, 300)
	push(0, 0)
	await shoot(80)


func _g_groom(s: StreetScene) -> void:
	await shoot(40)
	await to(func() -> Vector2: return s.man.pos2, 1.7)
	await press("action")
	await shoot(50)
	await to(func() -> Vector2: return Gestures.stand(s.car, 0), 0.8, 120)
	await press("action")
	await till(func() -> bool: return s.phase == "drive", 160)
	await shoot(30)
	var home: Vector2 = s.to
	RenderingServer.render_loop_enabled = false
	s.car.place(home + Vector2(0, 60), 0.0)
	for i in 30:
		await process_frame
	s.car.place(home + Vector2(-1, 9), 0.0)
	g.camera.snap(s.car.pos2)
	g._decor.build_around(home)
	await till(func() -> bool: return s.over, 260)
	await shoot(110)


func _g_hitch(s: StreetScene) -> void:
	var spot: Dictionary = s.get_meta("spot")
	put((spot.at as Vector2) - spot.dir * 9.0 + spot.right * 1.2, 0.0)
	g._debug_command(["board berline %f 6" % rad_to_deg((spot.dir as Vector2).angle())])
	g.camera.snap(p.pos2)
	g._debug_command(["pedal -0.35 0"])
	await till(func() -> bool: return absf(p.vehicle.speed) < 0.4, 90)
	g._debug_command(["pedal 0 0"])
	await shoot(6)
	await press("action")
	await till(func() -> bool: return s.phase == "road", 200)
	s.drop_at = p.vehicle.pos2 + p.vehicle.forward * 16.0
	g._debug_command(["pedal 0.4 0"])
	await shoot(40)
	g._debug_command(["pedal -1 0"])
	await till(func() -> bool: return s.over, 200)
	g._debug_command(["pedal 0 0"])
	await shoot(70)


func _g_drift(s: StreetScene) -> void:
	put(s.pos + (s.pos - s.shore).normalized() * 3.0, 0.0)
	g.camera.snap(p.pos2)
	await shoot(50)
	for i in 60:
		if s.phase != "adrift":
			break
		var behind: Vector2 = s.pos + (s.pos - s.shore).normalized() * 1.6
		var d: Vector2 = ((behind if p.pos2.distance_to(behind) > 1.6 else s.shore) - p.pos2).normalized()
		push(d.x, d.y)
		await shoot(5)
	push(0, 0)
	await shoot(120)
