extends "res://tools/preview/places_run.gd"
## Joueur simulé des deux-roues à moteur, du jet-ski et de la dépanneuse (étape 41, lot F), avec les vrais boutons :
## monter (casque), sauter, cabrer, tomber, prendre la moto d'un autre, l'eau. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/riders_run.gd -- [scènes]

const RIDES := ["moto", "roue", "chute", "cavalier", "renverse", "garees", "jet", "depannage", "mal_garee", "gege", "achat"]


func _run() -> void:
	seed(9)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("places") == null:
		await process_frame
	g.saves = SaveManager.new("user://riders_run_%d.json" % OS.get_process_id())
	p = g.player
	c = g.places
	g.streets.asleep = true
	g.rescue.asleep = true
	thin()
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(watch)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for id: String in RIDES:
		if on(id):
			print(id)
			g.police.clear()
			p.health = 100.0
			p.weapon = "fists"
			await call("_" + id)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Le plus long bout droit des routes : on y lance les motos sans finir dans un mur.
var _straight := Vector2.INF


func _long_road() -> Vector2:
	if _straight == Vector2.INF:
		var best := 0.0
		for i in g.world.net.streets.size():
			var st: Dictionary = g.world.net.streets[i]
			if not StreetNet.is_road(st) or float(st.length) < 220.0:
				continue
			var s := 20.0
			while s < float(st.length) - 200.0:
				var a: Vector2 = g.world.net.point_at(i, s)
				var far := a.distance_to(g.world.net.point_at(i, s + 180.0))
				if far > best:
					best = far
					_straight = a
				s += 20.0
		print("  · route droite : ", _straight, " ", best)
	return _straight


## Une machine posée au bord de la rue, le joueur à côté.
func _machine(style: String, where := Vector2.INF) -> Vehicle:
	if where == Vector2.INF:
		where = _long_road()
	await at(where)
	for v in g.vehicles.duplicate():
		if v.pos2.distance_to(where) < 60.0 and not v is Boat:
			if v.kind == "parked":
				g.parked.release(v)
			g._remove_vehicle(v)
	var road: Dictionary = g.world.net.nearest(where, StreetNet.is_road)
	var v: Vehicle = g._add_vehicle({"id": "essai_" + style, "kind": "extra", "style": style, "color": "#c4473a", "x": road.pos.x if road.has("pos") else where.x, "y": road.pos.y if road.has("pos") else where.y,
		"heading": rad_to_deg((road.dir as Vector2).angle())})
	await _beside(v)
	return v


func _beside(v: Vehicle) -> void:
	p.pos2 = v.pos2 + v.left_side() * 1.8
	p.facing = (-v.left_side()).angle()
	p.vel2 = Vector2.ZERO
	g.camera.snap(p.pos2)
	await ticks(30)
	fresh()


## Roule t secondes le long de la rue ; bend : écart demandé au cap de la rue (rad).
func _along(v: Vehicle, seconds: float, bend := Callable()) -> void:
	for i in int(seconds * 60.0):
		var road: Dictionary = g.world.net.nearest(v.pos2 + v.forward * 6.0, StreetNet.is_road)
		var d: Vector2 = road.dir
		if d.dot(v.forward) < 0.0:
			d = -d
		if bend.is_valid():
			d = d.rotated(bend.call(i / 60.0))
		g._debug_push = d
		await ticks(1)


func _stop(v: Vehicle) -> void:
	g._debug_push = Vector2.ZERO
	Input.action_press("brake")
	await until(func() -> bool: return absf(v.speed) < 0.6, 5.0)
	Input.action_release("brake")
	await ticks(20)


func _moto() -> void:
	for style: String in Vehicle.VEHICLES.BIKES:
		var v := await _machine(style)
		ok(v.model.has_rack_lid and not p.model.has_lid(), "%s : le casque attend sur le porte-bagages" % style)
		await press("action")
		var t: float = await until(func() -> bool: return p.vehicle == v)
		ok(t >= 0.0 and t < 1.0, "en selle en %.2f s" % t)
		ok(jumped < LEAP, "sans saut (%.2f m au plus)" % jumped)
		t = await until(func() -> bool: return g.rides.lid == "worn", 2.0)
		var d: CharacterModel = v.model.driver_figure()
		ok(t >= 0.0 and d.has_lid() and not v.model.has_rack_lid, "casque sur la tête %.2f s plus tard" % t)
		ok(d.gestures().goal_l == Vector3.INF, "les mains sur le guidon")
		await _along(v, 4.0)
		var top := absf(v.speed)
		ok(top > 9.0, "lancé à %.0f km/h" % (top * 3.6))
		ok(p.vehicle == v and not v.fallen, "toujours en selle")
		await _stop(v)
		fresh()
		await press("action")
		t = await until(func() -> bool: return p.vehicle == null and not g.gestures.busy())
		ok(t >= 0.0 and t < 1.0 and not v.fallen, "descendu en %.2f s, sur sa béquille" % t)
		ok(jumped < LEAP, "sans saut (%.2f m au plus)" % jumped)
		t = await until(func() -> bool: return g.rides.lid == "", 2.0)
		ok(t >= 0.0 and v.model.has_rack_lid and not p.model.has_lid() and not v.driver, "casque reposé")
		g._remove_vehicle(v)


func _roue() -> void:
	for style: String in Vehicle.VEHICLES.BIKES:
		var v := await _machine(style)
		await press("action")
		await until(func() -> bool: return p.vehicle == v and not g.gestures.busy())
		await _along(v, 3.0)
		var bike := v.sim as BikePhysics
		Input.action_press("jump")
		await _along(v, 0.1)
		Input.action_release("jump")
		var high := 0.0
		for i in 40:
			await _along(v, 1.0 / 60.0)
			high = maxf(high, bike.air)
		ok(high > 0.3 and high < 1.6, "%s : petit saut de %.2f m" % [style, high])
		await _along(v, 0.6)
		# (Personne devant : ce pilote-là ne regarde pas la route.)
		g.traffic.near_count = 0
		for o: Vehicle in g.vehicles.duplicate():
			if o != v and not g.traffic.driver_of(o).is_empty() and o.pos2.distance_to(v.pos2) < 220.0:
				g.traffic.drop(o)
		g.rides.best = 0.0
		Input.action_press("jump")
		await _along(v, 0.35)
		var up := bike.rear_up
		await _along(v, 1.6)
		var held := bike.rear_up
		Input.action_release("jump")
		await _along(v, 0.8)
		ok(up > 0.2 and held > 0.3 and bike.rear_up < 0.02, "roue avant levée de %.0f°, puis reposée" % rad_to_deg(held))
		ok(g.rides.best > 10.0, "roue arrière de %.0f m" % g.rides.best)
		ok(p.vehicle == v, "toujours en selle")
		await _stop(v)
		g._remove_vehicle(v)


func _chute() -> void:
	var v := await _machine("rascasse", Vector2(-60, -1.0))
	await press("action")
	await until(func() -> bool: return g.rides.lid == "worn")
	await _along(v, 1.0)
	# Droit dans le décor.
	var hp := p.health
	var side := v.left_side()
	for i in 400:
		g._debug_push = side
		await ticks(1)
		if p.vehicle == null:
			break
	g._debug_push = Vector2.ZERO
	ok(p.vehicle == null and v.fallen, "un mur : il passe par-dessus le guidon, la moto se couche")
	ok(p.model.has_lid() or g.rides.lid == "worn", "le casque reste sur la tête")
	await ticks(2)
	ok(p.health < hp and p.health > hp - 45.0, "blessé (%.0f), mais vivant" % (hp - p.health))
	var t := await until(func() -> bool: return p.stun_time <= 0.0 and p.air <= 0.0, 5.0)
	ok(t >= 0.0, "il se relève en %.1f s" % t)
	await until(func() -> bool: return g._lying < 0.05, 1.0)
	ok(g._lying < 0.05, "et à l'image aussi, il est debout (%.2f)" % g._lying)
	t = await until(func() -> bool: return g.rides.lid == "", 5.0)
	ok(t >= 0.0 and not p.model.has_lid(), "il enlève le casque et le lâche (%.1f s)" % t)
	ok(v.speed < 0.5 and v.push.length() < 0.5, "la moto a fini de glisser")
	await _beside(v)
	await press("action")
	t = await until(func() -> bool: return p.vehicle == v and not g.gestures.busy(), 4.0)
	ok(t >= 0.0 and not v.fallen, "relevée et remontée en %.1f s, tête nue" % t)
	await _stop(v)
	g._remove_vehicle(v)


## Un motard dans la circulation.
func _rider(style := "libellule") -> Vehicle:
	var v := await _machine(style)
	v.kind = "traffic"
	v.driver = Npc.random_look(g.traffic.rng)
	g.traffic._helmet(v)
	await ticks(10)
	fresh()
	return v


func _cavalier() -> void:
	var v := await _rider()
	ok(v.model.driver_figure().has_lid(), "le conducteur porte un casque")
	ok(_word().begins_with("Voler"), "« %s »" % _word())
	await press("action")
	var t := await until(func() -> bool: return p.vehicle == v and not g.gestures.busy(), 4.0)
	ok(t >= 0.0 and t < 1.6, "pris en %.2f s" % t)
	var out: Array = g.npcs.npcs.filter(func(n: Npc) -> bool: return n.role == "Conducteur" and n.pos2.distance_to(v.pos2) < 8.0) if g.npcs.npcs[0].get("role") != null else []
	ok(out.is_empty() or (out[0] as Npc).model.has_lid(), "le volé garde son casque")
	ok(not v.model.driver_figure().has_lid(), "le voleur roule tête nue")
	await _stop(v)
	g._remove_vehicle(v)


func _renverse() -> void:
	var v := await _rider("chevrette")
	var had: int = g.npcs.npcs.size()
	v.shove(Vector2(6.0, 3.0), v.pos2)
	await ticks(3)
	ok(v.driver.is_empty() and v.fallen, "bousculé par une voiture : la moto se couche")
	ok(g.npcs.npcs.size() == had + 1, "le motard vole")
	var n: Npc = g.npcs.npcs[-1]
	var far := 0.0
	var from := n.pos2
	for i in 90:
		await ticks(1)
		far = maxf(far, n.pos2.distance_to(from))
	ok(n.alive and n.model.has_lid() and far > 1.0, "il roule sur %.1f m, casque sur la tête, vivant" % far)
	g._remove_vehicle(v)


## Les vraies places du trottoir : un scooter garé, qu'on prend (effraction).
func _garees() -> void:
	await at(Vector2(114.2, 219.0))
	await ticks(90)
	var bikes: Array = g.vehicles.filter(func(v: Vehicle) -> bool: return v.motorbike and v.kind == "parked")
	ok(bikes.size() > 0, "%d deux-roues garés autour" % bikes.size())
	var all: Array = g.ZONE.bikes
	var free := 0
	for b: Array in all:
		free += 1 if not g.world.blocked(Vector2(b[0], b[1]), 0.35) else 0
	ok(free == all.size() and all.size() > 60, "%d places, toutes libres" % all.size())
	if bikes.is_empty():
		return
	var v: Vehicle = bikes[0]
	await _beside(v)
	ok(_word().begins_with("Monter sur"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return p.vehicle == v and not g.gestures.busy(), 3.0) >= 0.0, "en selle")
	# Du trottoir à la chaussée : on vise la rue devant soi, comme un joueur.
	for i in 120:
		var road: Dictionary = g.world.net.nearest(v.pos2 + v.forward * 5.0, StreetNet.is_road)
		g._debug_push = (g.world.net.point_at(road.street, road.s) - v.pos2).normalized()
		await ticks(1)
	ok(absf(v.speed) > 5.0, "parti du trottoir à %.0f km/h" % (v.speed * 3.6))
	await _stop(v)


func _jet() -> void:
	await at(Vector2(-125.4, 246.0), PI)
	p.money = 100
	p.dirty = 0
	var jets: Array = g.harbor_side.boats.filter(func(b: Boat) -> bool: return b.spec.get("jet", false))
	ok(jets.size() == 5 and jets.all(func(b: Boat) -> bool: return g.world.is_sea(b.pos2)), "cinq jet-skis à flot")
	ok(_word().begins_with("Louer"), "« %s »" % _word())
	fresh()
	await press("action")
	var t := await until(func() -> bool: return p.vehicle != null and not g.gestures.busy(), 3.0)
	var b := p.vehicle as Boat
	ok(t >= 0.0 and b != null and p.money == 85, "à bord en %.2f s, 15 € payés" % t)
	ok(jumped < 1.2, "sans saut (%.2f m au plus)" % jumped)
	if b == null:
		return
	for i in 300:
		g._debug_push = Vector2(-0.35, 1.0).normalized() if i < 90 else Vector2(-1, 0.05)
		await ticks(1)
	ok(b.speed > 14.0, "lancé à %.0f km/h" % (b.speed * 3.6))
	var high := 0.0
	var falls := b.land_count
	Input.action_press("jump")
	for i in 100:
		await ticks(1)
		high = maxf(high, b.hop)
		if i == 6:
			Input.action_release("jump")
	ok(high > 0.8 and high < 2.2 and b.land_count > falls, "il décolle de %.2f m et retombe" % high)
	var turn := b.heading
	for i in 60:
		g._debug_push = Vector2(0, 1)
		await ticks(1)
	ok(absf(angle_difference(turn, b.heading)) > 1.0, "un quart de tour en une seconde (%.0f°)" % rad_to_deg(absf(angle_difference(turn, b.heading))))
	# Droit sur la plage.
	for i in 900:
		g._debug_push = Vector2(0.1, -1)
		await ticks(1)
		if p.vehicle == null:
			break
	g._debug_push = Vector2.ZERO
	ok(p.vehicle == null, "lancé sur le rivage, il passe par-dessus")
	await until(func() -> bool: return p.stun_time <= 0.0 and p.air <= 0.0, 5.0)
	await ticks(30)
	ok(p.alive and p.health > 40.0, "vivant (%.0f), %s" % [p.health, "dans l'eau" if p.swimming else "sur le sable"])


# ————————————————————————— La dépanneuse —————————————————————————

func _in_job() -> bool:
	return g.jobs.active.get("kind", "") == "tow"


## Toinette donne le boulot ; la dépanneuse est posée devant la voiture à prendre.
func _take_job(sort: String) -> TowJob:
	var toinette: Npc = g.npcs.contact("toinette")
	ok(toinette != null and not g.world.blocked(toinette.pos2 + Vector2(0, 1.2), 0.35), "Toinette est à son poste")
	await at(toinette.pos2 + Vector2(0, 1.4), -PI / 2.0)
	ok(_word().contains("Toinette"), "« %s »" % _word())
	g.jobs.tow = func(from: Vector2) -> Dictionary: return g.coups.start_tow(from, sort)
	await press("action")
	await until(_in_job, 2.0)
	ok(_in_job(), "boulot pris : %s" % g._job_title())
	g.jobs.tow = g.coups.start_tow
	var job: TowJob = g.coups.rescue
	return job if _in_job() else null


func _truck() -> Vehicle:
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and v.kind == "zone" and v.color.is_equal_approx(Color("#b9543f")):
			return v
	return null


## Tout le travail du câble : prendre le crochet, l'accrocher, treuiller.
func _tow(truck: Vehicle, load_: Vehicle) -> void:
	g._exit_vehicle() if p.vehicle else null
	await ticks(10)
	p.pos2 = truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.8)
	await ticks(6)
	ok(_word().begins_with("Prendre le crochet"), "« %s »" % _word())
	await press("action")
	await until(func() -> bool: return g.coups.tow.held == "hand", 2.0)
	p.pos2 = load_.pos2 + load_.forward * (float(load_.spec.length) / 2.0 + 0.7)
	await ticks(8)
	ok(_word().begins_with("Accrocher"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return g.coups.tow.held == "car", 2.0) >= 0.0, "accrochée")
	p.pos2 = truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.5) + truck.left_side() * 1.0
	await ticks(8)
	ok(_word().begins_with("Treuiller"), "« %s »" % _word())
	await press("action")
	var t := await until(func() -> bool: return g.coups.tow.slack <= 0.05 and g.coups.tow.link != null and g.coups.tow.link.up > 0.95, 9.0)
	ok(t >= 0.0, "levée en %.1f s" % t)


func _park_ahead(truck: Vehicle, load_: Vehicle) -> void:
	truck.place(load_.pos2 + load_.forward * (float(load_.spec.length) / 2.0 + float(truck.spec.length) / 2.0 + 2.6), load_.heading)
	truck.glide.snap(truck.pos2, truck.heading)


func _bring_home(truck: Vehicle, base: Vector2) -> void:
	truck.place(base + Vector2(3.0, 12.2), PI)
	truck.speed = 0.0
	truck.glide.snap(truck.pos2, truck.heading)


func _depannage() -> void:
	var job := await _take_job("stuck")
	if job == null:
		return
	var car := job.car
	ok(car.pos2.distance_to(job.base) > 100.0 and car.hood > 0.9, "une voiture en panne à %.0f m, capot ouvert" % car.pos2.distance_to(job.base))
	var truck := _truck()
	ok(truck != null and truck.pos2.distance_to(job.base) < 14.0, "la dépanneuse est à côté (%s, %s)" % [truck.pos2 if truck else null, job.base])
	await ticks(2)
	ok(g.jobs.target().distance_to(truck.pos2) < 1.0, "le repère montre d'abord la dépanneuse")
	await _go(car.pos2 + Vector2(0, 3.0))
	_park_ahead(truck, car)
	await ticks(60)
	ok(g.jobs.target().distance_to(car.pos2) < 1.0, "puis la voiture")
	ok(is_instance_valid(job.client) and job.client.model.hands().work == "hail" or p.pos2.distance_to(car.pos2) < 7.0, "le client fait signe")
	await _tow(truck, car)
	ok(car.hood < 0.05, "il a refermé son capot")
	var t := await until(func() -> bool: return not truck.passenger.is_empty(), 14.0)
	ok(t >= 0.0, "le client monte à côté en %.1f s" % t)
	g._enter(truck)
	await ticks(10)
	_bring_home(truck, job.base)
	await ticks(50)
	ok(job.phase == "unhook", "arrivé : %s" % g._job_title())
	var clean := p.money
	g._exit_vehicle()
	await ticks(20)
	p.pos2 = truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.5) + truck.left_side() * 1.0
	await ticks(10)
	ok(_word().begins_with("Décrocher"), "« %s »" % _word())
	await press("action")
	t = await until(func() -> bool: return not _in_job(), 8.0)
	ok(t >= 0.0 and p.money - clean == 130, "payé %d € (propre) %.1f s après" % [p.money - clean, t])
	ok(is_instance_valid(job.client) and truck.passenger.is_empty(), "le client est redescendu et remercie")
	await ticks(200)
	await _go(Vector2(60, -30))
	ok(await until(func() -> bool: return g.coups.rescue == null, 5.0) >= 0.0, "la scène est rangée")
	await ticks(3)
	ok(not is_instance_valid(car), "la voiture aussi")


func _go(q: Vector2) -> void:
	p.pos2 = g.world.free_spot(q)
	g.camera.snap(p.pos2)
	await ticks(30)


func _mal_garee() -> void:
	for x in g.jobs.waits:
		g.jobs.waits[x] = 0.0
	var job := await _take_job("blocked")
	if job == null:
		return
	var car := job.car
	var truck := _truck()
	await _go(car.pos2 + Vector2(0, 3.0))
	_park_ahead(truck, car)
	await ticks(30)
	await _tow(truck, car)
	var t := await until(func() -> bool: return job.client != null, 8.0)
	ok(t >= 0.0 and not ViewFrame.shows(job.client.pos2), "le propriétaire arrive de hors de l'écran, %.1f s après" % t)
	p.pos2 = g.world.free_spot(truck.pos2 + truck.left_side() * -2.6)
	t = await until(func() -> bool: return job.client == null or job.client.pos2.distance_to(p.pos2) < 2.3, 16.0)
	ok(t >= 0.0 and job.client != null, "il rattrape la dépanneuse en %.1f s" % t)
	ok(await until(func() -> bool: return _word().begins_with("Prendre ses"), 3.0) >= 0.0, "« %s »" % _word())
	var dirty := p.dirty
	await press("action")
	ok(await until(func() -> bool: return p.dirty - dirty == 120, 3.0) >= 0.0, "120 € de la main à la main")
	p.pos2 = truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.5) + truck.left_side() * 1.0
	await ticks(10)
	await press("action")
	t = await until(func() -> bool: return is_instance_valid(car) and not car.driver.is_empty(), 14.0)
	ok(t >= 0.0 and not _in_job(), "décrochée, il remonte dans sa voiture en %.1f s" % t)


## Une voiture volée au bout du câble se vend aussi à Gégé.
func _gege() -> void:
	var chop: Dictionary = g.ZONE.chop_shop
	var yard := Vector2(chop.x + chop.w / 2.0, chop.y + chop.h / 2.0)
	await at(yard + Vector2(0, -16.0))
	g.chop.wait = 0.0
	var truck: Vehicle = g._add_vehicle({"id": "run_truck", "kind": "extra", "style": "depanneuse", "color": "#4f8a7a", "x": yard.x, "y": yard.y - 14.0, "heading": 90})
	var stolen: Vehicle = g._add_vehicle({"id": "run_car", "kind": "extra", "style": "berline", "color": "#7c8a96", "x": yard.x, "y": yard.y - 21.5, "heading": 90})
	await ticks(6)
	await _tow(truck, stolen)
	g._enter(truck)
	truck.place(yard + Vector2(0, 1.5), PI / 2.0)
	await ticks(30)
	var dirty := p.dirty
	ok(_word().begins_with("Vendre"), "« %s »" % _word())
	await press("action")
	await ticks(20)
	ok(p.dirty > dirty and not is_instance_valid(stolen) and p.vehicle == truck and g.coups.tow.held == "", "Gégé la décroche et paie %d €, on garde la dépanneuse" % (p.dirty - dirty))
	g._exit_vehicle()
	await ticks(5)


## Une moto à soi : la concession, la dalle de la carrosserie, la place du studio, la sauvegarde.
func _achat() -> void:
	var m: MoneyGame = g.money_side
	g._debug_command(["tpin concession"])
	await ticks(30)
	p.money = 30000
	p.dirty = 0
	m._buy_car("rascasse")
	var card := m.cars.out()
	var v := m.vehicle_of(card)
	ok(v != null and v.motorbike and p.money == 30000 - 9800, "Rascasse achetée, %d € en poche" % p.money)
	if v == null:
		return
	ok(not g.world.blocked(v.pos2, 0.5) and v.pos2.distance_to(p.pos2) < 45.0, "elle attend à %.0f m" % v.pos2.distance_to(p.pos2))
	await _beside(v)
	ok(_word().contains("Rascasse"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return p.vehicle == v and not g.gestures.busy(), 3.0) >= 0.0, "en selle")
	# La carrosserie : repeinte et préparée, il reste en selle.
	v.place(m.bay.get_center(), -PI / 2.0)
	v.glide.snap(v.pos2, v.heading)
	g.camera.snap(v.pos2)
	await ticks(20)
	await press("action")
	ok(g.deals.is_open, "menu de la carrosserie")
	var rows: Array = g.deals._page.rows
	ok(not rows.any(func(r: Dictionary) -> bool: return r.get("key") == "armor"), "pas de blindage pour une moto")
	for r: Dictionary in rows:
		if r.get("key") in ["paint", "engine"]:
			r.run.call()
	ok(p.vehicle != null and p.vehicle.motorbike and p.vehicle.kind == "own" and p.vehicle.tune.get("engine", 0) == 1, "repeinte et préparée, toujours en selle")
	await ticks(10)
	m.close()
	v = p.vehicle
	await ticks(60)
	ok(v != null and absf(v.rotation.z) < 0.5 and p.vehicle == v, "elle tient debout")
	# La place du studio.
	g._debug_command(["home", "buy"])
	await ticks(5)
	v.place(g.home.bay().get_center(), 0.0)
	v.glide.snap(v.pos2, v.heading)
	g.camera.snap(v.pos2)
	await ticks(20)
	ok(_word() != "", "sur la place privée : « %s »" % _word())
	g._exit_vehicle()
	ok(await until(func() -> bool: return p.vehicle == null and not g.gestures.busy(), 4.0) >= 0.0, "descendu")
	g._save()
	var s: Dictionary = g.saves.load_game()
	ok(s.fortune.cars.size() == 1 and s.fortune.cars[0].style == "rascasse" and s.fortune.cars[0].tune.engine == 1, "gardée dans la partie")
