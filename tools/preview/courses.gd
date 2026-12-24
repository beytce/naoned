extends "res://tools/preview/quotidien.gd"
## Les courses et le rallye (étape 41, lot B), filmés avec leur interface : un pilote simulé tient le volant.
## xvfb-run … -s tools/preview/courses.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]
## Scènes : bureau, depart, virage, arrivee, rallye, podium, duel.

var pilot: RoutePilot
var nerve := 0.5


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	Settings.cam_zoom = zoom
	for id: String in ids:
		out = dir if ids.size() == 1 else dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		RenderingServer.render_loop_enabled = false
		if g.deals.visible:
			g.deals.close()
		g.races.reset()
		g._debug_command(["weather clear"])
		p.money = 1000
		print("scène ", id, " ", Time.get_ticks_msec())
		await call("_c_" + id)
		print("fini %s %d" % [id, n])
	quit()


## L'interface reste (on veut la voir), le fondu aussi.
func _hold_traffic() -> void:
	pass


func _build(at: Vector2, wide := 45.0) -> void:
	for x: float in [-wide, wide, 0.0]:
		for y: float in [-wide, wide, 0.0]:
			g._decor.build_around(at + Vector2(x, y))


func _grid(id: String, hour: float, car := "citadine") -> RaceRun:
	g._debug_command(["time %f" % hour])
	put(g.races.lines[id].at, 0.0)
	g._debug_command(["board " + car])
	g._debug_command(["race " + id])
	for i in 200:
		await process_frame
		if g.races.run and g.races.run.phase == "grid":
			break
	_build(p.pos2)
	for i in 20:
		await process_frame
	return g.races.run


func _hold() -> void:
	var run: RaceRun = g.races.run
	var car := p.vehicle
	if run == null or car == null:
		push(0, 0)
		return
	if run.phase == "count" and run.pt > 2.75:
		push(car.forward.x, car.forward.y)
	elif run.phase == "run":
		if pilot == null:
			pilot = run.path.pilot()
			pilot.bold = true
			pilot.find(car.pos2)
			pilot.laps = 0
		pilot.nerve = float(car.sim.h.grip if car.sim else 20.0) * nerve
		pilot.cruise = float(car.spec.max_speed)
		pilot.brakes = 8.0
		var c := pilot.think(1.0 / 60.0, car, RoutePilot.around(car, g.vehicles, [], p))
		var d := Vector2.from_angle(car.heading + float(c.steer) * 0.9) * (1.0 if float(c.throttle) > 0.05 else 0.3)
		push(d.x, d.y)
	else:
		push(0, 0)


## Joue sans filmer jusqu'à ce que la condition soit vraie.
func skip(until: Callable, limit := 3000) -> void:
	RenderingServer.render_loop_enabled = false
	for i in limit:
		if until.call():
			break
		if i % 600 == 599:
			print("  … %d images d'attente (%d ms)" % [i + 1, Time.get_ticks_msec()])
		_hold()
		await process_frame


func film(frames: int, stop := Callable()) -> void:
	for i in frames:
		if stop.is_valid() and stop.call():
			break
		_hold()
		await shoot(1)


func _c_bureau() -> void:
	g._debug_command(["time 22.5"])
	var l: Dictionary = g.races.lines["port"]
	put((l.desk as Vector2) + Vector2(70, 40), 0.0)
	for i in 30:
		await process_frame
	put((l.desk as Vector2) + Vector2.from_angle(l.face) * 1.9, (l.face as float) + PI)
	g.camera.snap(p.pos2)
	_build(p.pos2)
	for i in 60:
		await process_frame
	await shoot(60)
	await press("action")
	await shoot(40)


func _c_depart() -> void:
	pilot = null
	await _grid("port", 22.5)
	await film(330)


func _c_virage() -> void:
	pilot = null
	var run := await _grid("plage", 22.0)
	await skip(func() -> bool: return run.phase == "run" and run.time > 7.0)
	_build(p.pos2, 60.0)
	await film(300)


func _c_arrivee() -> void:
	pilot = null
	var run := await _grid("port", 22.5, "fleche")
	nerve = 0.62
	run.def.laps = 1
	await skip(func() -> bool: return run.phase == "run" and run.path.length() - run.progress_of(run.me) < 70.0 and run.time > 5.0)
	_build(p.pos2, 60.0)
	await film(300)


func _c_rallye() -> void:
	pilot = null
	g._debug_command(["time 10.0"])
	g._debug_command(["rally"] if false else ["race rally"])
	for i in 400:
		await process_frame
		if g.races.run and g.races.run.phase == "grid":
			break
	_build(p.pos2)
	nerve = 0.55
	await film(150)
	var run: RaceRun = g.races.run
	await skip(func() -> bool: return run.phase == "run" and run.time > 9.0)
	_build(p.pos2, 60.0)
	await film(300)


func _c_podium() -> void:
	pilot = null
	g._debug_command(["time 10.0"])
	g._debug_command(["race rally 2"])
	await skip(func() -> bool: return g.races.run != null and g.races.run.phase == "grid", 400)
	# (Les trois temps sont donnés : on ne rejoue pas tout le rallye pour voir la remise des prix.)
	g.races.tour.times = [55.0, 58.0]
	g.races._stage_done({"time": 56.0, "faults": 0.0})
	g.races._after = 1.5
	await skip(func() -> bool: return p.vehicle == null, 300)
	_build(p.pos2)
	await film(300)


func _c_duel() -> void:
	pilot = null
	g._debug_command(["time 23.0"])
	for s: Dictionary in g.world.signals.signals:
		for arm: Dictionary in s.arms:
			if s == g.world.signals.signals[0] and s.arms.find(arm) < 2:
				continue  # (Pas la place d'arriver derrière lui, à ces deux feux-là.)
			var dir := Vector2(arm.dir[0], arm.dir[1])
			put(Vector2(arm.stop[0], arm.stop[1]) - dir * 3.0, dir.angle())
			g._debug_command(["board citadine %.1f" % rad_to_deg(dir.angle())])
			var i: int = g.world.signals.signals.find(s)
			g.camera.snap(p.pos2)
			g._decor.build_around(p.pos2)
			await skip(func() -> bool: return false, 24)
			g.world.signals.time += fposmod(g.races.duel._to_green(i, int(arm.group)) - 20.0, TrafficSignals.CYCLE)
			for o: Vehicle in g.vehicles.duplicate():
				if o != p.vehicle and not o is Boat and o.pos2.distance_to(p.pos2) < 60.0:
					if o.kind == "parked":
						g.parked.release(o)
					g.traffic.release(o)
					g._remove_vehicle(o)
			var l: Array = g.races.duel._light()
			if l.is_empty() or not g.races.duel.challenge(l):
				print("  pas ici : ", s.id, " ", l.size(), " ", p.driven)
				g._exit_vehicle()
				await skip(func() -> bool: return p.vehicle == null, 90)
				continue
			_build(p.pos2)
			await film(400, func() -> bool: return g.races.duel.state == "asks")
			await shoot(20)
			await press("horn")
			await film(700, func() -> bool: return g.races.run == null or g.races.run.phase == "run")
			await film(150)
			return
