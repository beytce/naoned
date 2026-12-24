extends "res://tools/preview/encounters_run.gd"
## Joueur simulé des nouveaux coups (étape 41, lot D), avec les vrais boutons : le crochet de la dépanneuse, le distributeur
## arraché, le fourgon blindé (le sac arraché, puis le fourgon arrêté et vidé). Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/coups_run.gd -- [scènes]

const SCENES := ["hook", "atm", "bag", "van", "charge", "villa", "wake", "butler", "alarm", "thirst"]

var c: CoupSide


func _run() -> void:
	seed(9)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("coups") == null:
		await process_frame
	g.saves = SaveManager.new("user://coups_run_%d.json" % OS.get_process_id())
	p = g.player
	c = g.coups
	g.streets.asleep = true
	g.rescue.asleep = true
	thin()
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	g._debug_command(["weather clear"])
	g._debug_command(["time 7"])
	for id: String in SCENES:
		if on(id):
			print(id)
			c.reset()
			g.police.clear()
			p.health = 100.0
			p.loot = {"cash": 0, "gold": 0, "jewels": 0}
			p.weapon = "fists"
			await call("_" + id)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


func _word() -> String:
	var x: Array = g._context()
	return String(x[1]) if x.size() > 1 else ""


## Conduit droit devant (gaz), avec le vrai stick : pousse vers où va le nez.
func _gas(v: Vehicle, way: Vector2, seconds: float) -> void:
	for i in int(seconds * 60.0):
		push(way.x, way.y)
		await ticks(1)
	push(0, 0)
	if v:
		pass


func _hook() -> void:
	p.pos2 = Vector2(104.0, 93.0)
	await ticks(4)
	c.trial("tow", "")
	var truck: Vehicle = g.vehicles[-1]
	var other: Vehicle = g.streets.car("citadine", "#b6452c", truck.pos2 - truck.forward * 10.5, truck.heading, "la citadine")
	other.kind = "extra"
	await ticks(4)
	fresh()
	await walk(func() -> Vector2: return truck.pos2 - truck.forward * 4.0 + truck.forward.orthogonal() * 0.6, 0.5, 10.0)
	ok(_word() == "Prendre le crochet", "derrière la dépanneuse : « %s »" % _word())
	await press("action")
	await ticks(20)
	ok(c.tow.held == "hand", "le crochet est dans sa main")
	await walk(func() -> Vector2: return other.pos2 + other.forward * 2.6 + other.forward.orthogonal() * 0.5, 0.5, 8.0)
	ok(_word().begins_with("Accrocher"), "à la voiture : « %s »" % _word())
	await press("action")
	await ticks(20)
	ok(c.tow.held == "car", "elle est accrochée (câble dehors %.1f m)" % c.tow.slack)
	await walk(func() -> Vector2: return truck.pos2 - truck.forward * 3.4 + truck.forward.orthogonal() * 1.5, 0.5, 8.0)
	ok(_word().begins_with("Treuiller"), "au treuil : « %s »" % _word())
	await press("action")
	var t := await until(func() -> bool: return c.tow.slack <= 0.0 and c.tow.work.is_empty(), 12.0)
	ok(t >= 0.0 and other.hoist > 0.9 or other.hoist < -0.9, "treuillée et levée en %.1f s (%.2f)" % [t, other.hoist])
	var from := other.pos2
	g._enter(truck, false)
	await ticks(10)
	await _gas(truck, truck.forward, 3.0)
	ok(other.pos2.distance_to(from) > 8.0 and other.pos2.distance_to(truck.pos2) < 9.0, "elle suit le camion (%.0f m, à %.1f m derrière)" % [other.pos2.distance_to(from), other.pos2.distance_to(truck.pos2)])
	print("  · vitesse ", truck.speed)
	truck.speed = 0.0
	if truck.sim:
		truck.sim.vel = Vector2.ZERO
	g._exit_vehicle()
	await ticks(60)
	await walk(func() -> Vector2: return truck.pos2 - truck.forward * 3.4 + truck.forward.orthogonal() * 1.5, 0.6, 8.0)
	ok(_word() == "Décrocher", "au crochet : « %s »" % _word())
	await press("action")
	await ticks(20)
	ok(c.tow.held == "" and not other.towed, "décrochée")
	g._remove_vehicle(other)
	if p.vehicle:
		g._exit_vehicle()
		await ticks(3)
	g._remove_vehicle(truck)


func _atm() -> void:
	c.trial("atm", "laverie")
	var truck: Vehicle = g.vehicles[-1]
	var a: Dictionary = c.tow.atms.filter(func(x: Dictionary) -> bool: return x.id == "laverie")[0]
	truck.place(a.pos + Vector2(3.0, 6.6), 0.0)
	for v: Vehicle in g.vehicles.duplicate():
		if v != truck and v.pos2.distance_to(truck.pos2) < 40.0:
			v.position.x += 400.0
	p.pos2 = a.pos + Vector2(-1.0, 2.2)
	g.camera.snap(p.pos2)
	await ticks(6)
	fresh()
	await walk(func() -> Vector2: return truck.pos2 - truck.forward * 3.8 + Vector2(0, -0.6), 0.5, 10.0)
	await press("action")
	await ticks(20)
	ok(c.tow.held == "hand", "le crochet en main")
	await walk(func() -> Vector2: return a.pos + Vector2(0, 1.1), 0.5, 8.0)
	ok(_word() == "Accrocher le câble au distributeur", "« %s »" % _word())
	await press("action")
	await ticks(20)
	ok(c.tow.held == "atm", "le câble tient le distributeur (%.1f m)" % c.tow._length)
	g._enter(truck, false)
	var t := 0.0
	var way := Vector2(1, 0)
	while a.state == "up" and t < 25.0:
		await _gas(truck, way, 0.5)
		t += 0.5
		if int(t * 2) % 4 == 0:
			print("  · %.1f s effort %.1f vitesse %.1f" % [t, a.strain, truck.speed])
	ok(a.state == "torn", "arraché en %.1f s" % t)
	ok(g.police.stars >= 1, "l'alarme a prévenu la police (%d étoile·s)" % g.police.stars)
	g.police.clear()
	await _gas(truck, way, 2.0)
	ok((a.body as Vector2).distance_to(a.pos) > 5.0 and (a.body as Vector2).distance_to(truck.pos2) < 9.0, "il traîne derrière (%.0f m)" % (a.body as Vector2).distance_to(a.pos))
	await until(func() -> bool: return absf(truck.speed) < 0.2, 6.0)
	g._exit_vehicle()
	await ticks(60)
	await walk(func() -> Vector2: return a.body + Vector2(0, 1.0), 0.5, 10.0)
	ok(_word() == "Forcer le distributeur", "« %s »" % _word())
	await press("action")
	t = await until(func() -> bool: return a.state == "open", 14.0)
	ok(t > 0.0 and int(p.loot.cash) >= 1900, "forcé en %.1f s : %d € dans le sac" % [t, int(p.loot.cash)])
	ok(c.tow.held == "" and float(a.wait) > 100.0, "le crochet est rangé, distributeur vide pour longtemps")
	var saved: Dictionary = c.to_save()
	ok(saved.atm.has("laverie"), "c'est sauvegardé")
	if p.vehicle:
		g._exit_vehicle()
		await ticks(3)
	g._remove_vehicle(truck)


func _convoy(id: String) -> ConvoyUnit:
	c.convoy.wait = 0.0
	var b := c.convoy.stop_of(id)
	p.pos2 = g.world.free_spot(b.door + Vector2(5.0, 2.0))
	g.camera.snap(p.pos2)
	await ticks(10)
	var good := false
	for i in 12:
		good = c.convoy.start(id, "")
		if good:
			break
		await ticks(20)
	ok(good, "le fourgon est en route")
	return c.convoy.unit if good else null


func _follow(u: ConvoyUnit, stop: Callable, limit: float) -> float:
	var t := 0.0
	var last := ""
	while t < limit and not stop.call():
		await ticks(1)
		t += 1.0 / 60.0
		if u.over:
			break
		var now := u.phase + ("/" + u._step if u.phase == "work" else "")
		if now != last:
			last = now
			print("  · %.1f s %s, à %.0f m de la porte %s %.0f" % [t, now, u.v.pos2.distance_to(u.target), u.cause, u.v.health])
	return t if stop.call() else -1.0


## On arrache le sac au convoyeur, sans arme.
func _bag() -> void:
	var u := await _convoy("banque_quais")
	if u == null:
		return
	var t := await _follow(u, func() -> bool: return u.phase == "work" and u._step == "carry", 90.0)
	ok(t > 0.0, "un sac sort de la banque (%.0f s)" % t)
	if t < 0.0:
		return
	ok(c.convoy.known, "la tournée est notée")
	fresh()
	await walk(func() -> Vector2: return u.courier().pos2 if u.courier() else p.pos2, 0.9, 6.0, true)
	for i in 5:
		p.facing = (u.courier().pos2 - p.pos2).angle()
		await press("attack")
		await ticks(18)
		if not c.convoy.bags.is_empty():
			break
	ok(not c.convoy.bags.is_empty(), "le sac tombe")
	if c.convoy.bags.is_empty():
		return
	await walk(func() -> Vector2: return c.convoy.bags[0].at if not c.convoy.bags.is_empty() else p.pos2, 0.9, 5.0)
	ok(_word() == "Ramasser le sac de billets", "« %s »" % _word())
	await press("action")
	await ticks(20)
	ok(int(p.loot.cash) >= 1500, "%d € dans le sac" % int(p.loot.cash))
	ok(u.alert, "ils sont en alerte")
	await ticks(60 * 5)
	ok(g.police.stars >= 3, "la radio prévient la police (%d étoiles)" % g.police.stars)
	print("  · santé ", p.health)


## On crève deux pneus en route, on met les deux convoyeurs à terre, on prend les clés, on vide le fourgon.
func _van() -> void:
	var u := await _convoy("banque_carillon")
	if u == null:
		return
	await ticks(90)
	u.v.puncture(2)
	u.v.puncture(3)
	var t := await _follow(u, func() -> bool: return u.phase == "siege" and not u.crew.is_empty(), 30.0)
	ok(t >= 0.0, "pneus crevés : il s'arrête et ils sortent (%.0f s)" % t)
	if t < 0.0:
		return
	p.pos2 = g.world.free_spot(u.v.pos2 - u.v.forward * 9.0)
	g.camera.snap(p.pos2)
	p.health = 100.0
	await ticks(200)
	ok(u.crew.any(func(x: Dictionary) -> bool: return is_instance_valid(x.npc) and x.npc.state == Npc.State.FIGHT), "ils tirent (santé %d)" % int(p.health))
	for x in u.crew:
		g.npcs.hurt(x.npc, 5.0, p.pos2, true)
	p.health = 100.0
	await ticks(20)
	var body: Npc = u.crew[0].npc
	ok(body.state == Npc.State.KNOCKED and body.timer > 20.0, "à terre pour longtemps (%.0f s)" % body.timer)
	var v := u.v
	p.pos2 = body.pos2 + Vector2(0.7, 0.6)
	await ticks(4)
	print("  · ", body.state, " ", body.get_meta_list(), " ", body.pos2.distance_to(p.pos2), " ", c.convoy._bodies.size(), " ", c.convoy.unit)
	ok(_word() == "Prendre les clés du fourgon", "« %s »" % _word())
	await press("action")
	await ticks(30)
	ok(c.convoy.keys, "il a les clés")
	p.pos2 = v.pos2 - v.forward * 3.9
	await ticks(4)
	ok(_word() == "Ouvrir avec les clés", "« %s »" % _word())
	await press("action")
	t = await until(func() -> bool: return v.get_meta("open", false), 5.0)
	ok(t > 0.0, "ouvert en %.1f s" % t)
	var had := int(v.get_meta("bags"))
	for i in had:
		await press("action")
		await ticks(30)
	ok(int(v.get_meta("bags")) == 0 and int(p.loot.cash) > 7000, "%d sacs : %d €" % [had, int(p.loot.cash)])
	ok(c.convoy.unit == null and c.convoy.wait > 100.0, "pas d'autre fourgon aujourd'hui")
	g._remove_vehicle(v)


## La charge : posée, on s'éloigne, les portes sautent.
func _charge() -> void:
	p.pos2 = Vector2(104.0, 93.0)
	await ticks(4)
	var n: Dictionary = g.world.net.nearest(p.pos2)
	var v: Vehicle = g.streets.car("blinde", "#d9d2bf", n.point, (n.dir as Vector2).angle())
	v.kind = "extra"
	v.set_meta("bags", 5)
	p.tools.append("charge")
	await ticks(4)
	fresh()
	await walk(func() -> Vector2: return v.pos2 - v.forward * 3.7, 0.6, 10.0)
	ok(_word() == "Poser la charge sur les portes", "« %s »" % _word())
	await press("action")
	await ticks(20)
	ok(not c.convoy.fuse.is_empty() and not p.tools.has("charge"), "la charge est posée")
	var away: Vector2 = v.pos2 - v.forward * 11.0
	await walk(func() -> Vector2: return away, 0.8, 4.0, true)
	var t := await until(func() -> bool: return v.get_meta("open", false), 6.0)
	ok(t >= 0.0 and p.health > 90.0, "les portes sautent, il n'a rien (santé %d)" % int(p.health))
	g._remove_vehicle(v)


# ————————————————————————— Les villas —————————————————————————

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
	while c.touch() and t < limit * Engine.physics_ticks_per_second:
		var hand := c.touch()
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
	return c.touch() == null


func _villa_door(id: String) -> Dictionary:
	c.villas.reset()
	for q: String in list_ids():
		c.villas.list[q].wait = 0.0
	c.trial("villa", id)
	await ticks(12)
	fresh()
	return c.villas.list[id]


func list_ids() -> Array:
	return c.villas.list.keys()


func _into(v: Dictionary) -> bool:
	push(0, -1)
	var t := await until(func() -> bool: return g.halls.inside(), 5.0)
	await until(func() -> bool: return g.halls.phase == "", 2.0)
	push(0, 0)
	return t >= 0.0


func _villa() -> void:
	var v: Dictionary = await _villa_door("villa_cedres")
	ok(_word().begins_with("Crocheter"), "la nuit, à la porte : « %s »" % _word())
	await press("action")
	ok(await fiddle() and v.open, "serrure ouverte sans bruit")
	ok(await _into(v), "il pousse la porte et il est dedans")
	ok(v.alarm > 10.0 and v.people.size() == 2, "l'alarme compte (%.0f s), deux dormeurs" % v.alarm)
	await stroll(c.villas.at(v, v.s.keypad) + Vector2(0, 0.6), 0.35, 8.0)
	ok(_word().begins_with("Taper le code"), "au clavier : « %s »" % _word())
	await press("action")
	ok(await fiddle(16.0) and v.alarm < 0.0 and not v.called, "code trouvé, alarme coupée")
	v.thirst = -1.0
	var most := 0.0
	var spots: Array = v.s.loot
	for i in spots.size():
		var q: Vector2 = c.villas.at(v, [spots[i][1], spots[i][2]])
		var near: Vector2 = g.world.halls.clear_of(q) if g.world.halls.has_method("clear_of") else q
		var t := await stroll(near, 0.45, 40.0, true)
		for k in 20:
			if p.pos2.distance_to(q) < 1.25 or t < 0.0:
				break
			push((q - p.pos2).normalized().x * 0.4, (q - p.pos2).normalized().y * 0.4)
			await ticks(4)
		push(0, 0)
		var word := _word()
		await press("action")
		await until(func() -> bool: return v.taken[i], 2.0)
		most = maxf(most, v.noise)
		ok(v.taken[i], "%s (%.0f s, bruit %.2f)%s" % [spots[i][0], t, v.noise, "" if v.taken[i] else " — à %s, « %s »" % [p.pos2 - v.origin, word]])
	ok(not v.called and v.people.all(func(q: Dictionary) -> bool: return q.state in ["sleep", "rise", "thirst", "drink", "back", "bed"]), "personne ne se doute de rien (bruit au plus %.2f) : %s" % [most, v.people.map(func(q: Dictionary) -> String: return q.state)])
	await stroll(c.villas.at(v, v.s.safe) + Vector2(0, 0.1), 0.35, 30.0, true)
	ok(_word().begins_with("Ouvrir le coffre"), "« %s »" % _word())
	await press("action")
	ok(await fiddle(60.0) and v.safe, "coffre ouvert à l'oreille")
	await ticks(40)
	await stroll(c.villas.at(v, v.s.painting) + Vector2(0, 1.0), 0.35, 20.0, true)
	ok(_word().begins_with("Décrocher"), "« %s »" % _word())
	await press("action")
	await ticks(40)
	ok(p.carrying == "art" and v.painting, "le tableau dans les bras")
	print("  · butin %d €, bruit %.2f" % [v.bag, v.noise])
	await stroll(v.h.landing + Vector2(0, 0.5), 0.5, 30.0, true)
	push(0, 1)
	await until(func() -> bool: return not g.halls.inside(), 5.0)
	await until(func() -> bool: return g.halls.phase == "", 2.0)
	push(0, 0)
	ok(not g.halls.inside() and g.police.stars == 0, "dehors, personne n'a rien vu (%d étoile·s)" % g.police.stars)
	var van: Vehicle = g.streets.car("camionnette", "#f3dca2", p.pos2 + Vector2(2.0, 5.0), 0.0, "la camionnette")
	van.kind = "extra"
	await walk(func() -> Vector2: return van.pos2 - van.forward * 3.0, 0.5, 8.0)
	await ticks(4)
	ok(_word().begins_with("Charger le tableau"), "« %s »" % _word())
	await press("action")
	await ticks(50)
	ok(p.carrying == "" and van.cargo.size() == 1, "le tableau est dans la camionnette")
	p.pos2 += Vector2(0, 90)
	await ticks(10)
	ok(v.wait > 0.0 and int(c.gains.get("villa", 0)) > 1500, "le compte est fait : %d € ; la villa se referme" % int(c.gains.get("villa", 0)))
	var s := c.to_save()
	c.from_save(JSON.parse_string(JSON.stringify(s)))
	ok(c.villas.list.villa_cedres.wait > 100.0, "sauvegardé")
	g._remove_vehicle(van)


## On court partout : ils se réveillent, cherchent, téléphonent.
func _wake() -> void:
	var v: Dictionary = await _villa_door("villa_lauriers")
	await press("action")
	await fiddle()
	await _into(v)
	v.alarm = -1.0
	v.armed = false
	var t := 0.0
	await stroll(c.villas.at(v, [21.0, 8.5]), 0.5, 10.0, false, true)
	while t < 14.0 and v.people.all(func(q: Dictionary) -> bool: return q.state == "sleep"):
		await stroll(c.villas.at(v, [6.0 if fmod(t, 2.0) < 1.0 else 20.0, 8.5]), 0.6, 4.0, false, true)
		t += 1.0
	ok(v.people.any(func(q: Dictionary) -> bool: return q.state != "sleep"), "courir les réveille (bruit %.2f)" % v.noise)
	var seen := await until(func() -> bool: return v.people.any(func(q: Dictionary) -> bool: return q.state in ["caught", "phone", "call"]), 20.0)
	ok(seen >= 0.0, "ils le trouvent en %.1f s : %s" % [seen, v.people.map(func(q: Dictionary) -> String: return q.state)])
	var rung := await until(func() -> bool: return v.called, 20.0)
	ok(rung > 2.0, "ils appellent la police (%.1f s pour les en empêcher ou filer)" % rung)
	await ticks(30)
	ok(g.police.stars >= 2, "%d étoiles" % g.police.stars)
	print("  · ", v.people.map(func(q: Dictionary) -> String: return q.state), " lampes ", c.villas.lamps())


## Honorin fait sa ronde avec sa lampe.
func _butler() -> void:
	var v: Dictionary = await _villa_door("villa_bellevue")
	await press("action")
	await fiddle()
	await _into(v)
	v.alarm = -1.0
	v.armed = false
	p.pos2 = c.villas.at(v, [1.4, 3.0])
	var b: Dictionary = v.people.filter(func(q: Dictionary) -> bool: return q.role == "butler")[0]
	var legs := {}
	var t := 0.0
	while t < 90.0 and legs.size() < v.s.round.size():
		await ticks(6)
		t += 6.0 / Engine.physics_ticks_per_second
		legs[b.leg] = true
		if b.state != "round":
			break
	ok(legs.size() == v.s.round.size(), "il fait tout le tour en %.0f s (%d étapes sur %d, %s)" % [t, legs.size(), v.s.round.size(), b.state])
	# Assommé par derrière, il ne donne pas l'alerte.
	b.state = "round"
	b.stay = 3.0
	var n: Npc = b.n
	p.pos2 = n.pos2 - Vector2.from_angle(n.facing) * 1.1
	p.facing = n.facing
	await ticks(2)
	await press("attack")
	await ticks(40)
	print("  · majordome : %s, %s" % [b.state, n.state])
	ok(b.state == "out" or n.state == Npc.State.KNOCKED, "assommé d'un coup par derrière")


## Le code n'est pas trouvé à temps.
func _alarm() -> void:
	var v: Dictionary = await _villa_door("villa_cedres")
	p.tools.erase("picks")
	if not p.tools.has("crowbar"):
		p.tools.append("crowbar")
	await ticks(3)
	ok(_word().contains("pied-de-biche"), "« %s »" % _word())
	await press("action")
	var t := await until(func() -> bool: return v.open, 6.0)
	ok(t > 1.0, "porte forcée en %.1f s, bruit %.2f" % [t, v.noise])
	await _into(v)
	var r := await until(func() -> bool: return v.ringing > 0.0, 20.0)
	ok(r > 8.0 and v.called, "l'alarme sonne au bout de %.0f s et prévient la police" % r)
	await ticks(90)
	ok(g.police.stars >= 2 and v.people.any(func(q: Dictionary) -> bool: return q.state != "sleep"), "%d étoiles, la maison est debout : %s" % [g.police.stars, v.people.map(func(q: Dictionary) -> String: return q.state)])


## Quelqu'un se lève pour boire, traverse la maison et retourne se coucher sans rien voir.
func _thirst() -> void:
	var v: Dictionary = await _villa_door("villa_cedres")
	await press("action")
	await fiddle()
	await _into(v)
	v.alarm = -1.0
	v.armed = false
	v.thirst = 0.5
	p.pos2 = c.villas.at(v, [1.2, 17.0])
	var seen := {}
	var t := 0.0
	while t < 60.0:
		await ticks(6)
		t += 6.0 / Engine.physics_ticks_per_second
		for q: Dictionary in v.people:
			seen[q.state] = true
		if seen.has("bed") and v.people.all(func(q: Dictionary) -> bool: return q.state == "sleep"):
			break
	ok(seen.has("thirst") and seen.has("drink") and seen.has("back") and seen.has("bed") and not seen.has("caught"), "il boit et se recouche en %.0f s (%s)" % [t, ", ".join(seen.keys())])
