extends "res://tools/preview/daily_run.gd"
## Joueur simulé des imprévus de la rue (étape 41), dans le vrai jeu et avec les vrais boutons : chaque rencontre est montée
## près de lui, il s'en mêle, et l'on vérifie la fin, l'argent, l'absence de téléportation. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/encounters_run.gd -- [scènes]

const PLACE := Vector2(104.0, 93.0)
## Deux tours de jeu par image (--fixed-fps 30) : un pas de course fait 0,31 m.
const LEAP := 0.75


## Compté en tours de jeu, pas en images.
func ticks(count: int) -> void:
	for i in count:
		var had := p.money
		await physics_frame
		if p.money != had and "argent" in OS.get_cmdline_user_args():
			print("  · argent ", had, " → ", p.money, " ", g.streets.scene.phase if g.streets.scene else "")


## Moins de monde et pas de circulation : le banc va plus vite, les scènes amènent leurs gens.
func thin() -> void:
	g.npcs.crowd = 0.08
	g.traffic.near_count = 0
	if g.get("strangers"):
		g.strangers.people.clear()
	for n: Npc in g.npcs.npcs:
		if n.state != Npc.State.FIXED:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n.visible = false
	g.npcs.npcs.assign(g.npcs.npcs.filter(func(n: Npc) -> bool: return n.state == Npc.State.FIXED))


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("streets") == null:
		await process_frame
	g.saves = SaveManager.new("user://encounters_run_%d.json" % OS.get_process_id())
	p = g.player
	g.streets.asleep = true
	thin()
	# Sans affichage, la fenêtre est un carré de 64 points : on compte ce qu'un écran 16/9 montrerait.
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	if "argent" in OS.get_cmdline_user_args():
		print("  · image ", root.get_visible_rect(), " ", g.camera.sees(p.pos2 + Vector2(10, 0), 0.0, -0.6))
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(watch)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for id: String in g.streets.SCENES:
		if on(id):
			print(id)
			g.streets.rng.seed = 11
			await call("_" + id)
			g.streets.stop()
			ok(not p.acting and p.model.hands().work == "" and not p.model.keep_prop, "les mains rendues au joueur")
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Monte la scène id près de where et met le joueur à gap mètres.
func meet(id: String, where: Vector2, gap := 9.0) -> StreetScene:
	g.streets.stop()
	await at(where)
	p.weapon = "fists"
	p.money = 100
	p.dirty = 0
	if not g.streets.start(id, where):
		ok(false, "la scène ne s'installe pas")
		return null
	var s: StreetScene = g.streets.scene
	var q := s.mark()
	var best := q
	for a in 24:
		var c := q + Vector2.from_angle(a * TAU / 24.0) * gap
		if not g.world.blocked(c, 0.5) and not g.world.is_sea(c) and g.world.clear_path(c, q, 0.4) or best == q and a == 23:
			best = c
			break
	p.pos2 = best
	p.facing = (q - best).angle()
	g.camera.snap(best)
	await ticks(4)
	fresh()
	return s


## Va à pied vers un point (qui peut bouger), par les trottoirs s'il le faut. Le temps mis, ou -1.
func walk(to: Callable, close := 1.0, limit := 12.0, run := false) -> float:
	var t := 0.0
	var path: Array = []
	var next := 0.0
	var was := p.pos2
	var dodge := 0.0
	var s := StreetScene.new()
	s.g = g
	while t < limit:
		var q: Vector2 = to.call()
		if p.pos2.distance_to(q) < close:
			push(0, 0)
			return t
		next -= 1.0 / 60.0
		if next <= 0.0:
			next = 0.7
			path = [] if g.world.clear_path(p.pos2, q, 0.35) else s.way(p.pos2, q)
			while path.size() > 1 and g.world.clear_path(p.pos2, path[1], 0.35):
				path.pop_front()
		if not path.is_empty() and p.pos2.distance_to(path[0]) < 0.8:
			path.pop_front()
		var d: Vector2 = ((q if path.is_empty() else path[0]) - p.pos2).normalized()
		# Il bute contre quelque chose : un pas vers la rue, comme un joueur.
		if fmod(t, 0.5) < 1.0 / 60.0:
			dodge = 0.5 if t > 0.6 and p.pos2.distance_to(was) < 0.35 and dodge <= 0.0 else dodge
			was = p.pos2
		if dodge > 0.0:
			dodge -= 1.0 / 60.0
			d = (d * 0.35 + Vector2(0, 1)).normalized()
		push(d.x, d.y)
		if run and not Controls.running() and t > 0.1:
			await press("sprint")
			t += 3.0 / 60.0
		await ticks(1)
		t += 1.0 / 60.0
	push(0, 0)
	return -1.0


func ok(what: bool, text: String) -> void:
	super(what, "%s [%d s]" % [text, Time.get_ticks_msec() / 1000])


func quiet_people() -> void:
	for n: Npc in g.npcs.npcs:
		if not n.has_meta("scene") and not n.has_meta("stranger") and n.state != Npc.State.FIXED and n.pos2.distance_to(p.pos2) < 60.0:
			n.pos2 += Vector2(0, 300)


func _snatch() -> void:
	var s := await meet("snatch", PLACE, 11.0)
	if s == null:
		return
	quiet_people()
	var t := await until(func() -> bool: return s.phase == "flight", 8.0)
	ok(t >= 0.0, "le sac est arraché au bout de %.1f s" % t)
	ok(s.thief.model.keep_prop and not s.lady.model.keep_prop, "le sac a changé de mains")
	fresh()
	t = await walk(func() -> Vector2: return s.thief.pos2 if s.phase == "flight" else p.pos2, 0.5, 30.0, true)
	await ticks(6)
	ok(s.phase == "dropped", "rattrapé à la course en %.1f s (%s)" % [t, s.phase])
	if s.phase != "dropped":
		return
	await walk(func() -> Vector2: return s.bag_at, 1.0, 6.0)
	await press("action")
	t = await until(func() -> bool: return s.phase == "carried", 1.5)
	ok(t >= 0.0 and p.model.keep_prop, "le sac ramassé en %.2f s" % t)
	await walk(func() -> Vector2: return s.lady.pos2, 1.6, 25.0)
	await press("action")
	t = await until(func() -> bool: return p.money > 100, 2.0)
	ok(t >= 0.0 and s.won, "rendu : +%d €" % (p.money - 100))
	ok(jumped < LEAP, "sans saut (%.2f m au plus)" % jumped)


func _tourist() -> void:
	var s := await meet("tourist", PLACE, 6.0)
	if s == null:
		return
	await walk(func() -> Vector2: return s.her.pos2, 1.6)
	await press("action")
	ok(s.phase == "walk", "elle suit : %s" % s.place.name)
	await walk(func() -> Vector2: return s.place.at, 2.0, 5.0)
	ok(s.her.pos2.distance_to(p.pos2) < 6.0, "elle est sur ses talons (%.1f m)" % s.her.pos2.distance_to(p.pos2))
	# Le milieu du chemin se ressemble : on le saute.
	var last: Array = s.way(p.pos2, s.place.at)
	p.pos2 = last[maxi(0, last.size() - 4)]
	s.her.pos2 = p.pos2 + Vector2(1.2, 0)
	g.camera.snap(p.pos2)
	fresh()
	await walk(func() -> Vector2: return s.place.at, 2.0, 12.0)
	var t := await until(func() -> bool: return s.over, 6.0)
	ok(t >= 0.0 and s.won, "arrivés (elle est à %.1f m, le but à %.1f, lui %s, elle %s, but %s)" % [s.her.pos2.distance_to(p.pos2), p.pos2.distance_to(s.place.at), p.pos2, s.her.pos2, s.place.at])
	await ticks(60)
	ok(p.money == 120, "+%d €" % (p.money - 100))


func _snapshot() -> void:
	var s := await meet("snapshot", PLACE, 5.0)
	if s == null:
		return
	await walk(func() -> Vector2: return s.a.pos2, 1.8)
	await press("action")
	await ticks(30)
	ok(s.phase == "pose" and p.model.keep_prop, "l'appareil est en main")
	push(0, 1)
	await ticks(40)
	push(0, 0)
	await ticks(20)
	await press("action")
	ok(g.viewfinder.is_open, "l'œil au viseur")
	await ticks(40)
	ok(g.viewfinder.note() > 0.4, "bien cadrés (%.2f)" % g.viewfinder.note())
	await press("action")
	var t := await until(func() -> bool: return s.over, 4.0)
	await ticks(40)
	ok(t >= 0.0 and s.won and p.money == 110, "photo prise, +%d €" % (p.money - 100))


func _brawl() -> void:
	var s := await meet("brawl", PLACE, 6.0)
	if s == null:
		return
	await ticks(60)
	await walk(func() -> Vector2: return s.at, 1.7)
	await press("action")
	ok(s.phase == "parted", "séparés dès l'appui")
	var t := await until(func() -> bool: return s.over, 3.0)
	await ticks(40)
	ok(t >= 0.0 and s.won and p.money == 120, "calmés en %.1f s, +%d €" % [t, p.money - 100])
	s = await meet("brawl", PLACE, 6.0)
	await ticks(90)
	s.pt = 9.0
	await until(func() -> bool: return s.phase == "blows", 1.0)
	await ticks(150)
	s.pt = 10.6
	t = await until(func() -> bool: return s.over, 26.0)
	ok(t >= 0.0 and not s.won, "personne ne s'en mêle : l'un des deux finit au tapis (%.0f s)" % t)


func _racket() -> void:
	g._debug_command(["time 22"])
	var s := await meet("racket", PLACE, 9.0)
	if s == null:
		return
	quiet_people()
	await ticks(60)
	await walk(func() -> Vector2: return s.at, 3.4)
	await press("action")
	ok(s.phase == "fight", "ils se retournent contre lui")
	var t := 0.0
	while t < 25.0 and s.phase == "fight":
		p.health = 100.0
		var near: Npc = null
		for n: Npc in s.thugs:
			if is_instance_valid(n) and n.alive and n.state == Npc.State.FIGHT and (near == null or n.pos2.distance_to(p.pos2) < near.pos2.distance_to(p.pos2)):
				near = n
		if near == null:
			break
		if Engine.get_process_frames() % 10 == 0:
			print("  · ", t, " ", s.thugs.map(func(n: Npc) -> String: return "%s %.0f à %.1f m" % [Npc.State.keys()[n.state], n.health, n.pos2.distance_to(p.pos2)] if is_instance_valid(n) else "parti"))
		await walk(func() -> Vector2: return near.pos2 if is_instance_valid(near) else p.pos2, 1.1, 1.0)
		if is_instance_valid(near):
			p.facing = (near.pos2 - p.pos2).angle()
		await press("attack")
		await ticks(14)
		t += 0.6
	t = await until(func() -> bool: return s.over, 20.0)
	await ticks(60)
	print("  · ", s.phase, " ", t, " victime ", s.victim.pos2.distance_to(p.pos2) if is_instance_valid(s.victim) else -1.0, " ", s.thugs.map(func(n: Npc) -> String: return "%s %.0f à %.1f m" % [Npc.State.keys()[n.state], n.health, n.pos2.distance_to(p.pos2)] if is_instance_valid(n) else "parti"))
	ok(s.won and p.money == 160, "chassés, +%d €, %d étoile(s)" % [p.money - 100, g.police.stars])
	ok(g.police.stars == 0, "se défendre n'est pas un crime")
	g.police.clear()
	s = await meet("racket", PLACE, 8.0)
	quiet_people()
	p.weapons.append("pistol")
	p.ammo["pistol"] = 20
	p.weapon = "pistol"
	p.facing = (s.at - p.pos2).angle()
	Input.action_press("aim")
	t = await until(func() -> bool: return s.phase == "safe", 4.0)
	Input.action_release("aim")
	ok(t >= 0.0, "une arme pointée suffit")
	p.weapon = "fists"
	p.weapons.erase("pistol")
	g._debug_command(["time 11"])


func _cat() -> void:
	var s := await meet("cat", PLACE, 5.0)
	if s == null:
		return
	await walk(func() -> Vector2: return s.at, 1.2)
	await press("action")
	ok(s.phase == "climb" and p.model.hands().what == "ladder", "les mains au tronc dès l'appui (%s)" % p.model.hands().what)
	var top := 0.0
	for i in 60:
		await ticks(1)
		top = maxf(top, p.model.position.y - g._ground_at(p.pos2))
	ok(top > 1.0, "il monte à %.1f m" % top)
	var t := await until(func() -> bool: return s.phase == "holding", 3.0)
	ok(t >= 0.0, "redescendu avec le chat")
	ok(jumped < LEAP, "sans saut (%.2f m au plus)" % jumped)
	await walk(func() -> Vector2: return s.man.pos2, 1.6)
	await press("action")
	await ticks(60)
	ok(p.money == 115 and s.phase == "friends", "rendu : +%d €, et le chat suit" % (p.money - 100))


func _spill() -> void:
	var s := await meet("spill", Vector2(104, 60), 12.0)
	if s == null:
		return
	var t := await until(func() -> bool: return s.phase == "roll", 5.0)
	ok(t >= 0.0, "le cageot se renverse")
	if t < 0.0:
		print("  · ", s.phase, " ", s.t, " à ", s.at, " homme ", s.man.pos2, " joueur ", p.pos2, " vu ", ViewFrame.shows(s.man.pos2))
	t = 0.0
	while t < 40.0 and s.phase == "roll":
		t += await walk(func() -> Vector2: return s.goal if s.goal != Vector2.INF else p.pos2, 0.8, 1.0, true) + 0.05
		await ticks(3)
	ok(s.got >= 4, "%d oranges rattrapées en %.0f s" % [s.got, t])
	t = await walk(func() -> Vector2: return s.man.pos2, 1.6, 30.0)
	await press("action")
	await ticks(40)
	ok(s.won and p.money == 115, "+%d €" % (p.money - 100))


func _fugitive() -> void:
	var s := await meet("fugitive", PLACE, 8.0)
	if s == null:
		return
	quiet_people()
	var t := await until(func() -> bool: return s.man.pos2.distance_to(p.pos2) < 2.3, 8.0)
	ok(t >= 0.0, "il accourt")
	await press("action")
	ok(s.phase == "cut", "au travail dès l'appui")
	t = await until(func() -> bool: return s.over, 4.0)
	await ticks(50)
	ok(t >= 0.0 and p.dirty == 150, "libre en %.1f s, +%d € d'argent sale" % [t, p.dirty])
	g.police.clear()
	s = await meet("fugitive", PLACE, 6.0)
	quiet_people()
	await until(func() -> bool: return s.man.pos2.distance_to(p.pos2) < 2.0, 6.0)
	for i in 4:
		p.facing = (s.man.pos2 - p.pos2).angle()
		await press("attack")
		await ticks(24)
	ok(s.phase == "held", "un coup : il est à terre (%s)" % s.phase)
	t = await until(func() -> bool: return s.over, 30.0)
	await ticks(50)
	ok(t >= 0.0 and s.won, "les agents l'embarquent en %.0f s, +%d €, %d étoile(s)" % [t, p.money - 100, g.police.stars])
	g.police.clear()


func _briefcase() -> void:
	var s := await meet("briefcase", PLACE, 9.0)
	if s == null:
		return
	quiet_people()
	var t := await until(func() -> bool: return s.phase == "alone", 6.0)
	ok(t >= 0.0, "la mallette oubliée")
	if t < 0.0:
		print("  · ", s.phase, " ", s.t, " à ", s.at, " homme ", s.man.pos2, " joueur ", p.pos2, " vu ", ViewFrame.shows(s.man.pos2))
	await walk(func() -> Vector2: return s._case_at, 1.1)
	await press("action")
	await until(func() -> bool: return s.phase == "mine", 1.5)
	ok(p.model.keep_prop, "ramassée")
	t = await walk(func() -> Vector2: return s.man.pos2, 1.7, 25.0, true)
	await press("action")
	await ticks(50)
	ok(s.won and p.money == 150, "rendue : +%d €" % (p.money - 100))
	s = await meet("briefcase", PLACE, 9.0)
	quiet_people()
	await until(func() -> bool: return s.phase == "alone", 6.0)
	await walk(func() -> Vector2: return s._case_at, 1.1)
	await press("action")
	await ticks(60)
	s._kept = 25.0
	t = await until(func() -> bool: return s.phase == "goons" or s.over, 4.0)
	ok(p.dirty == 400 and s.goons.size() == 2, "gardée : %d € d'argent sale, %d gêneurs" % [p.dirty, s.goons.size()])
	t = await until(func() -> bool: return s.goons.any(func(n: Npc) -> bool: return is_instance_valid(n) and n.state == Npc.State.FIGHT), 25.0)
	ok(t >= 0.0, "ils le trouvent en %.0f s" % t)


func _bags() -> void:
	var s := await meet("bags", PLACE, 5.0)
	if s == null:
		return
	await walk(func() -> Vector2: return s.lady.pos2, 1.7)
	await press("action")
	await ticks(40)
	ok(s.phase == "walk" and p.model.keep_prop and not s.lady.model.keep_prop, "les cabas dans ses bras")
	fresh()
	p.health = 50.0
	var t := 0.0
	var from: Vector2 = s.lady.pos2
	while t < 30.0 and not s.over:
		if t > 5.0 and from != Vector2.INF:
			ok(s.lady.pos2.distance_to(from) > 6.0, "elle avance à son pas (%.1f m en %.0f s)" % [s.lady.pos2.distance_to(from), t])
			from = Vector2.INF
			var last: Array = s.way(s.lady.pos2, s._home)
			s.lady.pos2 = last[maxi(0, last.size() - 3)]
			p.pos2 = s.lady.pos2 + Vector2(1.2, 0)
			fresh()
		var a: float = await walk(func() -> Vector2: return s.lady.pos2, 1.8, 1.0)
		t += maxf(a, 0.2) if a >= 0.0 else 1.0
		await ticks(12)
	await ticks(50)
	ok(s.won and p.money == 112 and p.health > 80.0, "à sa porte en %.0f s, +%d €, santé %d" % [t, p.money - 100, p.health])


func _cart() -> void:
	var s := await meet("cart", Vector2(104, 60), 10.0)
	if s == null:
		return
	quiet_people()
	var t := await until(func() -> bool: return s.phase == "runaway", 5.0)
	ok(t >= 0.0, "elle s'échappe")
	t = await walk(func() -> Vector2: return s._pos, 1.9, 12.0, true)
	fresh()
	await press("action")
	ok(s.phase == "brake", "saisie en %.1f s (%.1f m/s)" % [t, s.v])
	t = await until(func() -> bool: return s.phase == "stopped", 4.0)
	ok(t >= 0.0, "arrêtée en %.1f s" % t)
	ok(jumped < LEAP + 1.4, "sans saut (%.2f m au plus)" % jumped)
	t = await until(func() -> bool: return s.over, 14.0)
	await ticks(50)
	ok(s.won and p.money == 130, "+%d €" % (p.money - 100))
	s = await meet("cart", Vector2(104, 60), 10.0)
	t = await until(func() -> bool: return s.over, 40.0)
	ok(t >= 0.0 and s._crash, "sans lui, elle finit en miettes")


func drive_to(v: Vehicle, to: Vector2, speed: float, limit: float) -> float:
	var pilot := RoutePilot.new()
	var path := PackedVector2Array([v.pos2])
	for q in g.police.roads.route(v.pos2, to):
		path.append(q)
	pilot.set_path(path, false)
	pilot.cruise = speed
	var t := 0.0
	while t < limit and v.pos2.distance_to(to) > 11.0:
		var c := pilot.think(1.0 / 60.0, v, [])
		g._debug_pedal = Vector2(c.throttle, c.steer)
		await ticks(1)
		t += 1.0 / 60.0
		if pilot.arrived:
			break
	g._debug_pedal = Vector2(-1, 0)
	await until(func() -> bool: return absf(v.speed) < 0.6, 5.0)
	g._debug_pedal = Vector2.ZERO
	return t


func _hitch() -> void:
	for who: String in ["student", "runaway"]:
		var s: StreetScene
		for k in 12:
			g.streets.rng.seed = 100 + k
			s = await meet("hitch", Vector2(40, 60), 12.0)
			if s and s.who == who:
				break
		if s == null or s.who != who:
			ok(false, "pas de %s" % who)
			return
		var spot: Dictionary = s.get_meta("spot")
		var v := car("berline", (spot.at as Vector2) - spot.dir * 4.0 + spot.right * 1.4, (spot.dir as Vector2).angle())
		p.vehicle = v
		v.driver = {}
		g._enter_vehicle(v) if false else null
		await ticks(10)
		await press("action")
		ok(s.phase == "boarding", "%s : « Faire monter »" % who)
		var t := await until(func() -> bool: return s.phase == "road", 6.0)
		await ticks(6)
		ok(t >= 0.0 and v.model.passenger_figure() != null, "à bord en %.1f s, vers %s" % [t, s.drop_name])
		if t < 0.0:
			return
		s.drop_at = v.pos2 + v.forward * 6.0
		t = await until(func() -> bool: return s.over, 8.0)
		await ticks(20)
		ok(t >= 0.0 and s.won and (p.money + p.dirty) - 100 > 10, "déposé en %.1f s, +%d €" % [t, (p.money + p.dirty) - 100])
		p.vehicle = null
		g._remove_vehicle(v)


func _breakdown() -> void:
	for lucky: bool in ([false] if on("pousser") and not on("tout") else [true, false]):
		var s := await meet("breakdown", Vector2(40, 60), 7.0)
		if s == null:
			return
		s._lucky = lucky
		await ticks(20)
		await walk(func() -> Vector2: return s._nose() + s.car.forward * 0.25, 1.0)
		await press("action")
		ok(s.phase == "mending", "les mains dans le moteur")
		var t := await until(func() -> bool: return s.phase == "push" or s.over, 7.0)
		if lucky:
			await ticks(50)
			ok(s.won and p.money == 135, "réparée en %.1f s, +%d €" % [t, p.money - 100])
			continue
		ok(s.phase == "push", "rien n'y fait : il faut pousser")
		fresh()
		var tail := func() -> Vector2: return s.car.pos2 - s.car.forward * (float(s.car.spec.length) / 2.0 + 0.42)
		# (Le tour de la voiture, à la main.)
		var out: Vector2 = s.car.right_side() * (float(s.car.spec.width) / 2.0 + 0.9)
		await walk(func() -> Vector2: return s.car.pos2 + out + s.car.forward * 2.0, 0.6, 3.0)
		await walk(func() -> Vector2: return tail.call() + out - s.car.forward * 0.6, 0.6, 3.0)
		t = await walk(tail, 0.6, 3.0)
		print("  · voiture ", s.car.pos2, " cap ", s.car.heading, " joueur ", p.pos2, " derrière ", tail.call(), " lui ", s.owner_.pos2, " autres ", g.vehicles.filter(func(o: Vehicle) -> bool: return o != s.car and o.pos2.distance_to(p.pos2) < 7.0).map(func(o: Vehicle) -> String: return o.kind + str(o.pos2)))
		if t < 0.0:
			p.pos2 = tail.call()
		print("  · derrière en ", t, " à ", p.pos2.distance_to(tail.call()), " bloqué ", g.world.blocked(tail.call(), 0.3))
		var from: Vector2 = s.car.pos2
		push(s.car.forward.x, s.car.forward.y)
		t = await until(func() -> bool: return s.over, 25.0)
		push(0, 0)
		await ticks(50)
		ok(t >= 0.0 and s.won, "poussée de %.1f m en %.0f s, +%d €" % [s.car.pos2.distance_to(from), t, p.money - 100])
		ok(jumped < LEAP, "sans saut (%.2f m au plus)" % jumped)


func _groom() -> void:
	var s := await meet("groom", Vector2(40, 60), 7.0)
	if s == null:
		return
	await ticks(30)
	await walk(func() -> Vector2: return s.man.pos2, 1.7)
	await press("action")
	ok(s.engaged, "accepté")
	var v: Vehicle = s.car
	await until(func() -> bool: return not p.acting, 2.0)
	p.vehicle = v
	v.driver = {}
	var t := await until(func() -> bool: return s.phase == "drive", 6.0)
	ok(t >= 0.0, "il monte en %.1f s ; %.0f s pour y aller" % [t, s.left])
	if t < 0.0:
		return
	var home: Vector2 = s.to
	# On le pose à quelques rues, le reste se conduit pareil.
	v.place(home + Vector2(0, 60), 0.0)
	await ticks(20)
	print("  · ", s.phase, " voiture ", v.pos2, " but ", home, " vu ", ViewFrame.shows(home), " joueur ", p.pos2)
	ok(s._guests.size() == 4, "la noce attend devant la porte")
	v.place(home + Vector2(0, 8), 0.0)
	t = await until(func() -> bool: return s.over, 16.0)
	await ticks(50)
	ok(t >= 0.0 and s.won and p.money == 220, "les voilà réunis en %.1f s, +%d €" % [t, p.money - 100])
	p.vehicle = null


func _drift() -> void:
	var s := await meet("drift", Vector2(386, 160), 9.0)
	if s == null:
		return
	p.pos2 = s.pos + (s.pos - s.shore).normalized() * 2.2
	g.camera.snap(p.pos2)
	await ticks(30)
	ok(p.swimming, "il nage")
	fresh()
	var t := 0.0
	while t < 25.0 and s.phase == "adrift":
		var behind: Vector2 = s.pos + (s.pos - s.shore).normalized() * 1.6
		var to: Vector2 = (behind if p.pos2.distance_to(behind) > 1.6 else s.shore) - p.pos2
		push(to.normalized().x, to.normalized().y)
		await ticks(6)
		t += 0.1
	push(0, 0)
	ok(s.phase == "ashore", "au quai en %.0f s" % t)
	await until(func() -> bool: return s.phase == "thanks", 2.0)
	p.pos2 = s._land + (s._land - s.pos).normalized() * 3.0
	g.camera.snap(p.pos2)
	t = await until(func() -> bool: return s.over, 20.0)
	await ticks(50)
	ok(t >= 0.0 and s.won and p.money == 150, "à terre, +%d €" % (p.money - 100))


## Marche dans la salle en contournant les meubles, sur la pointe des pieds (soft) ou non.
func stroll(to: Vector2, close := 0.4, limit := 25.0, soft := false, run := false) -> float:
	var t := 0.0
	if run:
		await press("sprint")
	while t < limit:
		if p.pos2.distance_to(to) < close:
			break
		var way: Vector2 = (g.world.halls.toward(p.pos2, to) - p.pos2).normalized()
		way *= 0.42 if soft else (1.0 if run or p.pos2.distance_to(to) > 1.0 else 0.6)
		push(way.x, way.y)
		await ticks(1)
		t += 1.0 / Engine.physics_ticks_per_second
	push(0, 0)
	await ticks(6)
	return t if t < limit else -1.0


## Joue le geste en cours comme une vraie personne : dans le vert, au bon cran, ou en essayant les touches.
func fiddle(limit := 40.0) -> bool:
	var t := 0
	while g.coups.touch() and t < limit * Engine.physics_ticks_per_second:
		var hand: HeistTouch = g.coups.touch()
		match hand.kind:
			"pick", "dial":
				var turn := clampf((hand.goal - hand.value) * 14.0, -1.0, 1.0) if hand.kind == "dial" else 0.0
				push(turn if absf(turn) > 0.05 else 0.0, 0)
				if hand.in_zone() and t % 4 == 0:
					Input.action_press("action")
				elif t % 4 == 2:
					Input.action_release("action")
			"code":
				# Il essaie les touches l'une après l'autre.
				var k := t % 46
				push(1.0 if k < 3 and hand.tried.has(hand.sel) else 0.0, 0)
				if k == 12:
					Input.action_press("action")
				elif k == 15:
					Input.action_release("action")
		await ticks(1)
		t += 1
	Input.action_release("action")
	push(0, 0)
	await ticks(4)
	return g.coups.touch() == null
