extends "res://tools/preview/strangers_run.gd"
## Joueur simulé des courses (étape 41, lot B), dans le vrai jeu et avec les vrais boutons : il s'inscrit au bureau, prend le
## départ, court un tour (tout le parcours avec FULL=1), et l'on mesure chaque adversaire. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 15 --path . -s tools/preview/races_run.gd -- [port plage … rally duel vasco_1 vasco_2 vasco_3]


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("races") == null:
		await process_frame
	g.saves = SaveManager.new("user://races_run_%d.json" % OS.get_process_id())
	p = g.player
	g.streets.asleep = true
	thin()
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 19.0 and absf(q.y - g.camera.focus.y) < 14.0
	await ticks(20)
	g._debug_command(["weather clear"])
	for id: String in RaceSide.DATA.ORDER:
		if on(id):
			print(id)
			await _race(id)
			await _clean()
	for id: String in ["rally", "duel", "vasco_1", "vasco_2", "vasco_3"]:
		if on(id):
			print(id)
			await call("_" + id)
			await _clean()
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


func _clean() -> void:
	g.races.reset()
	g.strangers.reset()
	await ticks(3)
	ok(not p.acting and p.model.hands().work == "" and not p.model.keep_prop and not g.traffic.closed, "tout est rendu au joueur")


func _race(id: String) -> void:
	var r: Dictionary = RaceSide.DATA.RACES[id]
	g._debug_command(["time %.1f" % (14.0 if r.get("clean", false) else 22.5)])
	p.money = 1000
	p.dirty = 0
	if int(r.get("needs", 0)) > 0:
		for o: String in RaceSide.DATA.ORDER.slice(0, 4):
			g.races.best[o] = [1, 90.0, 30.0, 1]
	var l: Dictionary = g.races.lines[id]
	await at((l.desk as Vector2) + Vector2(70, 40))
	await at((l.desk as Vector2) + Vector2.from_angle(l.face) * 2.2)
	g._debug_command(["board citadine %.1f" % rad_to_deg((l.dir as Vector2).angle())])
	var mine: Vehicle = p.vehicle
	var t := await until(func() -> bool: return String(g.races._open_desk.get("id", "")) == id, 3.0)
	ok(t >= 0.0, "le bureau est là, à %.1f m de la ligne" % (l.desk as Vector2).distance_to(l.at))
	await ticks(20)
	ok(String(g._context()[0] if not g._context().is_empty() else "") == "S'inscrire", "« %s »" % [g._context()])
	await press("action")
	ok(g.deals.is_open, "le menu s'ouvre : %s" % g.deals._title.text)
	await tap("ui_accept")
	t = await until(func() -> bool: return g.races.run != null and g.races.run.phase == "grid", 3.0)
	ok(t >= 0.0, "sur la grille en %.1f s" % t)
	if t < 0.0:
		return
	ok(p.money == 1000 - int(r.fee), "mise payée : %d €" % (1000 - p.money))
	var run: RaceRun = g.races.run
	ok(p.driven == mine, "dans sa voiture")
	if OS.get_environment("FULL") == "":
		run.def.laps = 1
	await run_it(run, 0.5, 300.0 if id == "nationale" else (150.0 if r.get("bare", false) else 100.0))
	print("  · longueur %d m" % int(run.path.length()))
	ok(g.races.run == null, "course rangée")
	var clean: bool = r.get("clean", false)
	ok((p.money > 1000 - int(r.fee) and p.dirty == 0 if clean else p.dirty > 0) or run.place > 3, "prime : %d € %s (%de)" % [p.money - 1000 + int(r.fee) if clean else p.dirty, "propres" if clean else "sales", run.place])


## Court la course en cours jusqu'au bout, et surveille tout le monde.
func run_it(run: RaceRun, nerve := 0.5, limit := 100.0) -> void:
	var pilot := run.path.pilot()
	pilot.bold = true
	var t := 0.0
	var stuck := {}
	var worst := {}
	var hits := 0
	var down := {}
	var open := false
	var walkers := {}
	var far := 0.0
	var backs := 0
	var asked := 0.0
	var health := {}
	var began := false
	while run.phase != "done" and t < limit and p.vehicle:
		var car := p.vehicle
		if run.phase == "count" and run.pt > 2.75:
			push(car.forward.x, car.forward.y)
		elif run.phase == "run":
			if not began:
				began = true
				open = g.npcs.barred.is_empty()
				pilot.find(car.pos2)
				pilot.laps = 0
			pilot.nerve = float(car.sim.h.grip if car.sim else 20.0) * nerve
			pilot.cruise = float(car.spec.max_speed)
			pilot.brakes = 8.0
			var c := pilot.think(1.0 / 60.0, car, RoutePilot.around(car, g.vehicles, [], p))
			car.set_meta("autopilot", c)
			var d := Vector2.from_angle(car.heading + float(c.steer) * 0.9) * (1.0 if float(c.throttle) > 0.05 else 0.3)
			push(d.x, d.y)
			far = maxf(far, car.pos2.distance_to(run.path.at(run.me.k)) - run.path.half_at(run.me.k))
			if run.lost():
				asked += 1.0 / 60.0
				if asked > 0.5:
					asked = 0.0
					backs += 1
					await press("action")
			for e in run.rivals:
				if is_instance_valid(e.v) and e.done == INF:
					var off: float = e.v.pos2.distance_to(run.path.at(e.pilot.k)) - run.path.half_at(e.pilot.k)
					worst[e.id] = maxf(float(worst.get(e.id, 0.0)), off)
					if absf(e.v.speed) < 0.6 and run.time > 3.0:
						stuck[e.id] = float(stuck.get(e.id, 0.0)) + 1.0 / 60.0
			# (Un regard tous les quarts de seconde : chercher sa place sur le parcours coûte plus cher que tout le jeu.)
			for n: Npc in (g.npcs.npcs if fmod(t, 0.25) < 1.0 / 60.0 else []):
				if n.state == Npc.State.KNOCKED and n.pos2.distance_to(p.pos2) < 60.0:
					down[n] = true
				if n.state == Npc.State.WALK and n.pos2.distance_to(p.pos2) < 25.0 and not walkers.has(n):
					var k: int = run.path.index_near(n.pos2)
					if n.pos2.distance_to(run.path.at(k)) < run.path.half_at(k) - 0.8:
						walkers[n] = [n.pos2.round(), n.prev, n.target, g.npcs.barred.has(n.prev + "|" + n.target), snappedf(run.time, 0.1)]
		if OS.get_environment("TRACE") != "":
			for v: Vehicle in [car] + run.rivals.map(func(e: Dictionary) -> Vehicle: return e.v):
				if not is_instance_valid(v):
					continue
				var was: float = health.get(v, 100.0)
				if v.health < was - 3.0:
					var near: Array = g.vehicles.filter(func(o: Vehicle) -> bool: return o != v and o.pos2.distance_to(v.pos2) < 7.0).map(func(o: Vehicle) -> String: return "%s/%s à %.1f" % [o.label, o.kind, o.pos2.distance_to(v.pos2)])
					print("  · choc %.1f s : %s %.0f → %.0f en (%.0f, %.0f) v %.1f k %d, près : %s" % [t, v.label, was, v.health, v.pos2.x, v.pos2.y, v.speed, run.path.index_near(v.pos2), near])
				health[v] = v.health
				if v == car and run.phase == "run" and absf(v.speed) < 0.5 and fmod(t, 2.0) < 1.0 / 60.0:
					var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
					var q := PhysicsShapeQueryParameters3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(6.5, 1.6, 6.5)
					q.shape = box
					q.transform = Transform3D(Basis(), car.global_position + Vector3(0, 0.9, 0))
					q.collision_mask = 0xFFFFFFFF
					print("  · touche : %s" % [space.intersect_shape(q, 12).map(func(h: Dictionary) -> String: return "%s/%s@%s" % [h.collider.name, h.collider.get_class(), h.collider.global_position])])
					print("  · objets : %s, gens : %s" % [g.street.items.filter(func(o: Dictionary) -> bool: return (o.pos as Vector2).distance_to(v.pos2) < 6.0).map(func(o: Dictionary) -> String: return "%s %s" % [o.kind, o.pos]), g.npcs.npcs.filter(func(o: Npc) -> bool: return o.pos2.distance_to(v.pos2) < 6.0).map(func(o: Npc) -> String: return "%s %s état %d" % [o.label, o.pos2, o.state])])
				if run.phase == "run" and absf(v.speed) < 0.5 and fmod(t, 2.0) < 1.0 / 60.0:
					print("  · arrêté %.1f s : %s (%.1f, %.1f) cap %.0f %s devant : %s" % [t, v.label, v.pos2.x, v.pos2.y, rad_to_deg(v.heading), v.ai_controls, g.vehicles.filter(func(o: Vehicle) -> bool: return o != v and o.pos2.distance_to(v.pos2) < 8.0).map(func(o: Vehicle) -> String: return "%s (%.1f, %.1f) %.0f" % [o.label, o.pos2.x, o.pos2.y, rad_to_deg(o.heading)])])
		if OS.get_environment("TRACE") != "" and fmod(t, 3.0) < 1.0 / 60.0:
			print("  · %.0f s %s (%.0f, %.0f) k %d/%d écart %.1f v %.1f cap %.0f route %.0f %s" % [t, run.phase, car.pos2.x, car.pos2.y, run.me.k, run.path.size(), car.pos2.distance_to(run.path.at(run.me.k)), car.speed, rad_to_deg(car.heading), rad_to_deg(run.path.way(run.me.k).angle()), car.get_meta("autopilot", {})])
		await ticks(1)
		t += 1.0 / 60.0
	push(0, 0)
	ok(run.phase == "done" and not run.result.get("out", false), "arrivée : %s" % [run.result])
	if open:
		# (Duel au feu : la rue reste ouverte, on y traverse comme d'habitude.)
		ok(down.is_empty(), "rue ouverte : %d passant·s y traversent, aucun renversé" % walkers.size())
	else:
		ok(walkers.is_empty(), "personne ne traverse la piste %s" % [walkers.values().slice(0, 4)])
	print("  · le joueur sort au plus de %.1f m, remis en piste %d fois, %d renversé(s)" % [far, backs, down.size()])
	# On laisse finir les autres.
	var extra := 0.0
	while run.rivals.any(func(e: Dictionary) -> bool: return is_instance_valid(e.v) and e.done == INF) and extra < 14.0 and g.races.run == run:
		await ticks(6)
		extra += 0.1
	for e in run.rivals:
		var left: float = run.progress_of(e.pilot)
		ok(e.done < INF or extra < 13.9, "%s : %s, sort de %.1f m, arrêté %.1f s%s" % [e.id, "%.1f s" % e.done if e.done < INF else "en route à %d m" % int(left), worst.get(e.id, 0.0), stuck.get(e.id, 0.0), " EN PANNE" if e.out else ""])
	await until(func() -> bool: return g.races.run != run, 5.0)


func _rally() -> void:
	g._debug_command(["time 10.0"])
	g.strangers.steps["vasco"] = 3
	var l: Dictionary = g.races._rally_desk()
	p.money = 1000
	await at((l.desk as Vector2) + Vector2.from_angle(l.face) * 1.7)
	var t := await until(func() -> bool: return String(g.races._open_desk.get("id", "")) == "rally", 3.0)
	ok(t >= 0.0, "le commissaire est là")
	await ticks(20)
	ok(String(g._context()[1] if not g._context().is_empty() else "").begins_with("Rallye"), "« %s »" % [g._context()])
	await press("action")
	await tap("ui_accept")
	var first := int(OS.get_environment("STAGE"))
	if first > 0:
		g.races.reset()
		await ticks(5)
		g._debug_command(["race rally %d" % first])
	for i in range(first, 3):
		t = await until(func() -> bool: return g.races.run != null and g.races.run.phase in ["grid", "count"] and int(g.races.tour.get("stage", -1)) == i, 14.0)
		ok(t >= 0.0, "spéciale %d" % (i + 1))
		if t < 0.0:
			return
		var run: RaceRun = g.races.run
		print("  · %d m, %d notes : %s" % [int(run.path.length()), run.path.notes.size(), ", ".join(run.path.notes.map(func(o: Dictionary) -> String: return o.text))])
		ok(not p.vehicle.passenger.is_empty(), "Vasco est à côté")
		await run_it(run, 0.55, 150.0)
	t = await until(func() -> bool: return g.races.tour.is_empty() and p.vehicle == null, 12.0)
	ok(t >= 0.0, "podium : %s, %d €" % [g.races.rally, p.money])
	await ticks(240)
	print("  · tableau : %s" % [RaceSide.crews(3)])


func _duel() -> void:
	g._debug_command(["time 23.0"])
	p.money = 200
	p.dirty = 0
	var done := 0
	for s: Dictionary in g.world.signals.signals:
		for arm: Dictionary in s.arms:
			if done:
				break
			var dir := Vector2(arm.dir[0], arm.dir[1])
			await at(Vector2(arm.stop[0], arm.stop[1]) - dir * 3.0)
			g._debug_command(["board citadine %.1f" % rad_to_deg(dir.angle())])
			var i: int = g.world.signals.signals.find(s)
			await until(func() -> bool: return g.races.duel._to_green(i, int(arm.group)) > 14.0, 40.0)
			var l: Array = g.races.duel._light()
			if l.is_empty() or not g.races.duel.challenge(l):
				g._exit_vehicle()
				continue
			done += 1
			print("  · feu %s, vers %s" % [s.id, g.races.duel.via])
			var t := 0.0
			while g.races.duel.state == "coming" and t < 12.0:
				if fmod(t, 1.0) < 1.0 / 60.0:
					print("  · %.0f s : à %.1f m, %.0f km/h" % [t, g.races.duel.v.pos2.distance_to(p.driven.pos2) if p.driven else -1.0, g.races.duel.v.speed * 3.6])
				await ticks(1)
				t += 1.0 / 60.0
			ok(t >= 0.0, "il se range à côté en %.1f s, à %.1f m" % [t, g.races.duel.v.pos2.distance_to(p.driven.pos2) if g.races.duel.v else -1.0])
			await press("horn")
			ok(g.races.run != null and g.races.run.phase == "armed", "accepté")
			if g.races.run == null:
				return
			var run: RaceRun = g.races.run
			t = await until(func() -> bool: return run.phase == "run", 20.0)
			ok(t >= 0.0, "au vert, après %.1f s" % t)
			await run_it(run, 0.5, 80.0)
			ok(g.races.run == null, "duel rangé : %s, %d € et %d € sales" % [g.races.duels, p.money, p.dirty])
	ok(done == 1, "un duel a eu lieu")


func _vasco_1() -> void:
	if await meet_up("vasco", 1, 9.0) == null:
		return
	var t := await until(func() -> bool: return g.races.run != null and g.races.run.phase in ["grid", "count"], 4.0)
	ok(t >= 0.0, "au volant de la Garrigue")
	if t < 0.0:
		return
	await run_it(g.races.run, 0.55, 70.0)
	await finish_talk()
	ok(p.money == 200, "payé : %d €" % (p.money - 100))


## Le terrain plat et vide le plus dégagé du voisinage du port, des docks ou de la campagne.
func _wide_open() -> Vector2:
	var best := Vector2(690, 196)
	var most := 0.0
	for x in range(520, 860, 10):
		for y in range(20, 330, 10):
			var c := Vector2(x, y)
			var r := 0.0
			while r < 34.0:
				var open := true
				for a in 16:
					var q := c + Vector2.from_angle(a * TAU / 16.0) * r
					open = open and not g.world.blocked(q, 1.6) and not g.vehicles.any(func(v: Vehicle) -> bool: return v.pos2.distance_to(q) < 4.0)
				if not open:
					break
				r += 3.0
			if r > most:
				most = r
				best = c
	print("  · terrain libre %s, rayon %.0f m" % [best, most])
	return best


func _vasco_2() -> void:
	var tale := await meet_up("vasco", 2, 9.0)
	if tale == null:
		return
	var t := await until(func() -> bool: return tale.phase == "slide", 4.0)
	ok(t >= 0.0, "il est monté : %s" % tale.status())
	if t < 0.0:
		return
	var car: Vehicle = p.vehicle
	var from := car.pos2
	var cap := car.heading
	# Un grand terrain vide, pour l'essai : le terre-plein du port.
	var open := _wide_open()
	# Ce que ferait un joueur au virage : lancé à 55 km/h, un coup de frein à main en braquant, puis on relance.
	t = 0.0
	var tries := 0
	while tale.phase == "slide" and tries < 5:
		tries += 1
		car.place(open - Vector2(14, 0), 0.0)
		await ticks(2)
		car.sim.vel = car.forward * 15.5
		var most := 0.0
		var held := 0.0
		while tale.phase == "slide" and held < 2.6:
			var d := Vector2.from_angle(car.heading + (0.9 if held < 0.9 else 0.5))
			push(d.x, d.y)
			if held < 0.45:
				Input.action_press("handbrake")
			else:
				Input.action_release("handbrake")
			await ticks(1)
			held += 1.0 / 60.0
			most = maxf(most, tale._slide)
		t += held
		print("  · essai %d : glissade de %.2f s, santé %.0f" % [tries, most, car.health])
	Input.action_release("handbrake")
	ok(tale.phase == "fast", "glissade validée au bout de %d essai(s)" % tries)
	if tale.phase != "fast":
		return
	car.place(from, cap)
	await ticks(4)
	tale.car.sim.vel = car.forward * 33.0
	push(car.forward.x, car.forward.y)
	t = await until(func() -> bool: return tale.phase == "stop", 4.0)
	ok(t >= 0.0, "pointe de vitesse validée")
	push(0, 0)
	# (Les essais de glissade ont cabossé la voiture, et le banc arrive à 120 km/h : il repart d'une allure de route.)
	car.health = 100.0
	tale._health = 100.0
	car.sim.vel = car.forward * 9.0
	await drive(tale.goal, 40.0, 0.6, 9.0)
	await until(func() -> bool: return p.vehicle.speed < 0.5, 3.0)
	p.vehicle.place(tale.goal, tale._way.angle())
	t = await until(func() -> bool: return tale.phase in ["down", "over"], 3.0)
	ok(t >= 0.0, "arrêt dans le rectangle")
	await finish_talk()
	ok(p.money == 250, "payé : %d €" % (p.money - 100))


func _vasco_3() -> void:
	if await meet_up("vasco", 3, 9.0) == null:
		return
	var t := await until(func() -> bool: return g.races.run != null and g.races.run.phase in ["grid", "count"], 4.0)
	ok(t >= 0.0, "sur la ligne")
	if t < 0.0:
		return
	var run: RaceRun = g.races.run
	await run_it(run, 0.62, 100.0)
	if run.place == 1:
		await finish_talk()
		ok(g.money_side.cars.list.size() == 1 and p.vehicle and p.vehicle.kind == "own", "la Garrigue est à lui : %s, %d voiture(s)" % [p.vehicle.kind if p.vehicle else "à pied", g.money_side.cars.list.size()])
