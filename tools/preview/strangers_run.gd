extends "res://tools/preview/encounters_run.gd"
## Joueur simulé des inconnus (étape 41), dans le vrai jeu et avec les vrais boutons : il va leur parler, accepte, joue
## chaque chapitre et revient. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/strangers_run.gd -- [celestin_1 ines_2 …]

var _hurt := 0.0
const TALES := ["celestin_1", "celestin_2", "celestin_3", "ines_1", "ines_2", "ines_3", "firmin_1", "firmin_2", "firmin_3", "olympe_1", "olympe_2", "olympe_3", "seraphin_1", "seraphin_2", "seraphin_3", "seraphin_alarm"]


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("strangers") == null:
		await process_frame
	g.saves = SaveManager.new("user://strangers_run_%d.json" % OS.get_process_id())
	p = g.player
	g.streets.asleep = true
	thin()
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(watch)
	g._debug_command(["weather clear"])
	for id: String in TALES:
		if on(id) and has_method("_" + id):
			print(id)
			await call("_" + id)
			g.strangers.reset()
			await ticks(3)
			ok(not p.acting and not p.arms and p.model.hands().work == "" and not p.model.keep_prop, "les mains rendues au joueur")
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Va trouver l'inconnu, écoute, dit oui. Renvoie le chapitre en cours (null : raté).
func meet_up(id: String, number: int, hour: float) -> StrangerTale:
	g.strangers.reset()
	g._debug_command(["time %.1f" % hour])
	g.strangers.steps[id] = number - 1
	g.strangers.waits.clear()
	p.money = 100
	p.dirty = 0
	p.weapon = "fists"
	var home: Vector2 = StrangersSide.spot(id)
	await at(home + Vector2(0, 9) if not g.world.blocked(home + Vector2(0, 9), 0.5) and not g.world.is_sea(home + Vector2(0, 9)) else g.world.free_spot(home + Vector2(5, 0)))
	var t := await until(func() -> bool: return g.strangers.people.has(id), 4.0)
	ok(t >= 0.0, "à sa place")
	if t < 0.0:
		return null
	var n: Npc = g.strangers.people[id]
	t = await walk(func() -> Vector2: return n.pos2, 1.7, 8.0)
	ok(t >= 0.0 and String(g._context()[1]).begins_with("Parler"), "« %s »" % [g._context()])
	await press("action")
	ok(g.dialogue.is_open, "il parle")
	for i in 14:
		if not g.dialogue.is_open:
			break
		await tap("ui_accept" if g.dialogue._choices.get_child_count() > 0 else "action")
	t = 0.0
	ok(g.strangers.tale != null, "accepté : %s" % (g.strangers.tale.status() if g.strangers.tale else "?"))
	await ticks(4)
	fresh()
	return g.strangers.tale


## Un appui pendant que le jeu est en pause (dialogue).
func tap(name: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = name
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await process_frame


func finish_talk() -> void:
	var t := await until(func() -> bool: return g.dialogue.is_open, 5.0)
	ok(t >= 0.0, "il remercie")
	for i in 14:
		if not g.dialogue.is_open:
			break
		await tap("action")
	await ticks(30)


## Conduit jusqu'à un point par les rues. soft : allure (0…1).
func drive(to: Vector2, limit := 60.0, soft := 1.0, close := 10.0) -> bool:
	var pilot := RoutePilot.new()
	pilot.cruise = 15.0 * soft
	pilot.nerve = 4.0 * soft + 1.0
	var line: Array = [p.vehicle.pos2] + g.police.roads.route(p.vehicle.pos2, to) + [to]
	pilot.set_path(line)
	var t := 0.0
	while t < limit and p.vehicle and p.vehicle.pos2.distance_to(to) > close:
		var c := pilot.think(1.0 / 60.0, p.vehicle, [])
		p.vehicle.set_meta("autopilot", c)
		var d := Vector2.from_angle(p.vehicle.heading + float(c.steer) * 0.9) * (1.0 if float(c.throttle) > 0.05 else 0.35)
		push(d.x, d.y)
		await ticks(1)
		t += 1.0 / 60.0
	push(0, 0)
	return p.vehicle != null and p.vehicle.pos2.distance_to(to) <= close


func _celestin_1() -> void:
	var s = await meet_up("celestin", 1, 11.0)
	if s == null:
		return
	await at(s.at + Vector2(3, 3))
	await walk(func() -> Vector2: return s.at, 1.5)
	ok(g._context().size() > 0 and g._context()[0] == "Prendre", "la caisse est là : %s" % [g._context()])
	await press("action")
	await until(func() -> bool: return s.phase == "carry", 3.0)
	ok(s.phase == "carry" and p.arms and p.model.pose == "carry", "à deux mains")
	await ticks(20)
	# Une voiture : la caisse va dans le coffre.
	var v: Vehicle = g._add_vehicle({"id": "essai", "style": "berline", "x": p.pos2.x + 3.0, "y": p.pos2.y + 1.0, "heading": 0, "color": "#33455f", "kind": "extra"})
	await ticks(6)
	g._enter(v, false)
	await ticks(6)
	ok(s.phase == "ride" and not p.arms, "dans le coffre")
	var near_home: Vector2 = g.world.nearest_node(StrangersSide.spot("celestin")).pos
	v.place(near_home + Vector2(6, 0), 0.0)
	await ticks(10)
	print("  · secousses ", s._crack)
	s._jolt(0.3)
	await ticks(10)
	g._exit_vehicle()
	await until(func() -> bool: return p.vehicle == null and p.stun_time <= 0.0 and not g.gestures.busy(), 4.0)
	await ticks(20)
	await walk(func() -> Vector2: return v.pos2, 2.6, 4.0)
	ok(g._context().size() > 0 and "caisse" in String(g._context()[1]), "on la ressort : %s" % [g._context()])
	await press("action")
	await until(func() -> bool: return s.phase == "carry", 3.0)
	var t := await walk(func() -> Vector2: return s.host.pos2, 1.8, 30.0)
	ok(t >= 0.0, "rapportée en %.0f s" % t)
	await press("action")
	await finish_talk()
	ok(p.money == 220 and g.strangers.chapter("celestin") == 1, "payé : %d €" % p.money)


func _celestin_2() -> void:
	var s = await meet_up("celestin", 2, 22.0)
	if s == null:
		return
	ok(is_instance_valid(s._boat), "une barque au pied du môle (%s)" % s._boat.pos2)
	g._enter(s._boat, false)
	await ticks(5)
	ok(p.driven is Boat, "à la barre")
	for i in 3:
		var to: Vector2 = s._next()
		var t := 0.0
		while p.driven.pos2.distance_to(to) > 5.0 and t < 50.0:
			var far: float = p.driven.pos2.distance_to(to)
			if fmod(t, 6.0) < 1.0 / 60.0:
				print("  · %.0f s %s cap %.0f vitesse %.1f vers %s" % [t, p.driven.pos2.round(), rad_to_deg(p.driven.heading), p.driven.speed, to])
			var fast: bool = p.driven.speed > maxf(2.2, (far - 5.0) * 0.4)
			var d: Vector2 = (to - p.driven.pos2).normalized() * (0.0 if fast else (1.0 if far > 22.0 else 0.32))
			if fast:
				Input.action_press("brake")
			else:
				Input.action_release("brake")
			push(d.x, d.y)
			await ticks(1)
			t += 1.0 / 60.0
		push(0, 0)
		Input.action_release("brake")
		var w := await until(func() -> bool: return g._context().size() > 0 and g._context()[0] == "Allumer", 6.0)
		ok(w >= 0.0, "lanterne %d en %.0f s, %.0f m/s, à %.1f m, %s" % [i + 1, t, p.driven.speed, p.driven.pos2.distance_to(to), g._context()])
		if w < 0.0:
			return
		await press("action")
		await ticks(20)
	ok(s._lit.size() == 3 and s.phase == "pass", "les trois brillent, à %.0f s sur %.0f" % [s.pt, s.TIME])
	var t2 := await until(func() -> bool: return s.phase == "home", 60.0)
	ok(t2 >= 0.0, "le caboteur est passé en %.0f s" % t2)
	g._exit_vehicle()
	await ticks(30)
	await at(StrangersSide.spot("celestin") + Vector2(-3, 0))
	await finish_talk()
	ok(p.money == 260 and g._sky.mist == 0.0, "payé : %d €" % p.money)


func _celestin_3() -> void:
	var s = await meet_up("celestin", 3, 23.0)
	if s == null:
		return
	var t := await until(func() -> bool: return s.phase == "beam", 3.0)
	ok(t >= 0.0 and p.acting, "la main sur la lampe")
	# Il va chercher la barque du bout du faisceau, puis la ramène en passant au large des vedettes.
	t = 0.0
	while s.phase == "beam" and t < 110.0 and not s.over:
		var b: Vector2 = s._brother.pos
		var to: Vector2 = s.MOLE + Vector2(-4, 6)
		var way := (to - b).normalized()
		for c: Dictionary in s._cutters:
			var rel: Vector2 = b - (c.pos as Vector2)
			if rel.length() < 34.0:
				way += rel.normalized() * (34.0 - rel.length()) / 11.0
		var aim: Vector2 = b + way.normalized() * 15.0
		var d: Vector2 = (aim - s._spot).limit_length(1.0) if aim.distance_to(s._spot) > 1.0 else Vector2.ZERO
		push(d.x, d.y)
		await ticks(1)
		t += 1.0 / 60.0
		if fmod(t, 10.0) < 1.0 / 60.0:
			print("  · %.0f s barque %s  vus %.2f %.2f" % [t, b.round(), s._cutters[0].see, s._cutters[1].see])
	push(0, 0)
	ok(s.phase == "ashore", "la barque touche le môle en %.0f s (%s)" % [t, s.get_meta("why", "")])
	await until(func() -> bool: return g.dialogue.is_open, 9.0)
	await finish_talk()
	ok(p.dirty == 380, "payé : %d € sales" % p.dirty)


func _frame(s, wait_open := true) -> void:
	await press("action")
	var t := await until(func() -> bool: return g.viewfinder.is_open, 2.0)
	if wait_open:
		ok(t >= 0.0, "le viseur s'ouvre")
	await ticks(24)
	await press("action")
	await until(func() -> bool: return not g.viewfinder.is_open, 4.0)
	await ticks(6)


func _ines_1() -> void:
	var s = await meet_up("ines", 1, 11.0)
	if s == null:
		return
	for i in 3:
		var q: Vector2 = s._card_at([0, 1, 2][i])
		await at(g.world.free_spot(q + Vector2(3, 9)))
		await ticks(20)
		ok(g._context().size() > 0 and g._context()[0] == "Cadrer", "devant %s : %s" % [s.CARDS[i].name, g._context()])
		await _frame(s)
		print("  · note %.2f" % g.viewfinder._score)
	ok(s._done.size() == 3, "%d cartes sur 3" % s._done.size())
	await at(StrangersSide.spot("ines") + Vector2(0, 5))
	await until(func() -> bool: return g.strangers.people.has("ines"), 3.0)
	await walk(func() -> Vector2: return s.host.pos2, 1.8)
	await press("action")
	await finish_talk()
	ok(p.money == 190, "payé : %d €" % p.money)


func _ines_2() -> void:
	var s = await meet_up("ines", 2, 11.0)
	if s == null:
		return
	await at(Vector2(-120, 243))
	await ticks(10)
	# D'abord en courant : il s'envole.
	var from: Vector2 = s._bird.pos
	await walk(func() -> Vector2: return s._bird.pos, 5.0, 6.0, true)
	await ticks(200)
	ok(s._bird.pos.distance_to(from) > 6.0, "en courant, il s'envole")
	await until(func() -> bool: return s._bird.fly < 0.0, 6.0)
	# Puis en s'arrêtant dès qu'il relève la tête.
	var t := 0.0
	while t < 60.0 and s._bird.pos.distance_to(p.pos2) > 8.5:
		var d: Vector2 = (s._bird.pos - p.pos2).normalized() if not s._bird.look and s._bird.fly < 0.0 and s._bird.beat > 0.25 else Vector2.ZERO
		push(d.x, d.y)
		await ticks(1)
		t += 1.0 / 60.0
		if fmod(t, 5.0) < 1.0 / 60.0:
			print("  · %.0f s à %.1f m, nerfs %.2f" % [t, s._bird.pos.distance_to(p.pos2), s._bird.nerves])
	push(0, 0)
	ok(t < 60.0, "approché en %.0f s, nerfs %.2f" % [t, s._bird.nerves])
	await _frame(s)
	ok(s.phase == "back", "la photo est bonne (%.2f)" % g.viewfinder._score)
	await at(StrangersSide.spot("ines") + Vector2(0, 5))
	await until(func() -> bool: return g.strangers.people.has("ines"), 3.0)
	await walk(func() -> Vector2: return s.host.pos2, 1.8)
	await press("action")
	await finish_talk()
	ok(p.money == 220, "payé : %d €" % p.money)


func _ines_3() -> void:
	var s = await meet_up("ines", 3, 18.0)
	if s == null:
		return
	ok("21 h" in s.status(), s.status())
	g._debug_command(["time 22"])
	await at(Vector2(258, 292))
	await ticks(20)
	ok(s.phase == "spy", "ils sont là (%s)" % s.phase)
	if s.phase != "spy":
		return
	print("  · eux ", s._men[0].pos2, s._men[1].pos2, " guetteurs ", s._guards[0].pos2, s._guards[1].pos2)
	# Il s'approche par l'ouest, à l'écart des guetteurs.
	var best := Vector2.INF
	var most := 0.0
	for a in 72:
		var q: Vector2 = s.FORT + Vector2.from_angle(a * TAU / 36.0) * (19.0 if a < 36 else 22.5)
		if g.world.blocked(q, 0.5) or g.world.is_sea(q):
			continue
		# Loin des rondes des guetteurs, pas seulement de là où ils sont maintenant.
		var safe := INF
		for d: Vector2 in [Vector2(-15, -15), Vector2(-3, -20), Vector2(-13, -5), Vector2(9, -8), Vector2(9, -22), Vector2(3, -14)]:
			safe = minf(safe, (s.FORT + d).distance_to(q))
		if safe > most:
			most = safe
			best = q
	print("  · poste ", best, " à ", most, " m des rondes")
	await at(best)
	var t := await until(func() -> bool: return s._deal == "case" and s._dt > 0.6 or s.over, 26.0)
	ok(t >= 0.0 and not s.over, "la mallette passe au bout de %.0f s" % t)
	await _frame(s)
	print("  · note %.2f" % g.viewfinder._score)
	ok(s.phase in ["escape", "back"], "photo prise, ils courent (%s) %s" % [s.phase, s.get_meta("why", "")])
	if s.over:
		return
	await at(Vector2(200, 200))
	await until(func() -> bool: return s.phase == "back", 5.0)
	await at(StrangersSide.spot("ines") + Vector2(0, 5))
	await until(func() -> bool: return g.strangers.people.has("ines"), 3.0)
	await walk(func() -> Vector2: return s.host.pos2, 1.8)
	await press("action")
	await finish_talk()
	ok(p.money == 420, "payé : %d €" % p.money)


func _firmin_1() -> void:
	var s = await meet_up("firmin", 1, 11.0)
	if s == null:
		return
	# Le banc commence quand elles sont déjà près du bercail : le geste est le même, l'attente en moins.
	for a: Dictionary in s._flock:
		a.pos = s.solid(s.FOLD + ((a.pos as Vector2) - s.FOLD).normalized() * 15.0)
	await at(s.FOLD + Vector2(0, 24))
	var t := 0.0
	var side := 0.0
	var last := p.pos2
	var held := 0
	while t < 90.0 and s._flock.any(func(a: Dictionary) -> bool: return not a.home):
		var a: Dictionary = {}
		for o: Dictionary in s._flock:
			if not o.home and (a.is_empty() or (o.pos as Vector2).distance_to(p.pos2) < (a.pos as Vector2).distance_to(p.pos2)):
				a = o
		var behind: Vector2 = (a.pos as Vector2) + ((a.pos as Vector2) - s.FOLD).normalized() * 3.4
		var off: Vector2 = p.pos2 - (a.pos as Vector2)
		var turn := angle_difference(off.angle(), (behind - (a.pos as Vector2)).angle())
		# On la contourne au large (plus de 6 m : elle ne bouge pas), puis on se met derrière elle.
		var d := behind - p.pos2
		# (Un arbre ou un muret sur le tour : il repart dans l'autre sens, comme n'importe qui.)
		held = held + 1 if p.pos2.distance_to(last) < 0.01 else 0
		last = p.pos2
		if held > 12:
			side = -signf(turn) if side == 0.0 else -side
			held = 0
		if absf(turn) <= 0.45:
			side = 0.0
		if absf(turn) > 0.45:
			d = off.normalized().rotated(PI / 2.0 * (side if side != 0.0 else signf(turn))) + off.normalized() * clampf(7.0 - off.length(), -1.0, 1.0)
		push(d.normalized().x, d.normalized().y)
		await ticks(1)
		t += 1.0 / 60.0
	push(0, 0)
	print("  · ", s._flock.map(func(a: Dictionary) -> String: return "%s %s" % [(a.pos as Vector2).round(), a.home]))
	ok(t < 90.0, "les cinq sont rentrées en %.0f s" % t)
	await walk(func() -> Vector2: return s.host.pos2, 3.0)
	await finish_talk()
	ok(p.money == 190, "payé : %d €" % p.money)


func _firmin_2() -> void:
	var s = await meet_up("firmin", 2, 22.0)
	if s == null:
		return
	await at(s.FOLD + Vector2(4, -3))
	var t := await until(func() -> bool: return s.phase == "raid", 45.0)
	ok(t >= 0.0, "ils descendent de la camionnette au bout de %.0f s" % t)
	t = await until(func() -> bool: return s._thieves.any(func(n: Npc) -> bool: return n.has_meta("sheep")), 14.0)
	ok(t >= 0.0, "l'un d'eux porte une brebis (%.0f s)" % t)
	p.weapons = ["fists", "bat"]
	p.weapon = "bat"
	t = 0.0
	while t < 40.0 and not s.has_meta("free") and not s.over:
		var who: Npc = null
		for n: Npc in s._thieves:
			if is_instance_valid(n) and n.alive and n.state != Npc.State.FLEE and n.state != Npc.State.KNOCKED and (who == null or n.pos2.distance_to(p.pos2) < who.pos2.distance_to(p.pos2)):
				who = n
		if who == null:
			await ticks(5)
			t += 5.0 / 60.0
			continue
		if p.health < 60.0:
			_hurt += 60.0 - p.health
			p.health = 60.0
		await walk(func() -> Vector2: return who.pos2 if is_instance_valid(who) else p.pos2, 1.3, 1.2)
		await press("attack")
		await ticks(20)
		t += 0.6
	ok(s.has_meta("free"), "ils ont détalé (%d chargées, coups reçus %d)" % [s._loaded, _hurt])
	await walk(func() -> Vector2: return s.host.pos2, 3.0)
	await finish_talk()
	ok(p.money == 280, "payé : %d €" % p.money)


func _firmin_3() -> void:
	var s = await meet_up("firmin", 3, 9.0)
	if s == null:
		return
	var t := 0.0
	while t < 200.0 and not s.over and g.strangers.tale == s:
		var c: Array = g._context()
		if c.size() > 0 and c[0] == "Siffler":
			push(0, 0)
			await press("action")
			await ticks(20)
			t += 0.4
		var d: Vector2 = s.goal - p.pos2
		var close: int = s.get_meta("close", 0)
		# Il attend les retardataires.
		if close < 10 and s._flock.any(func(a: Dictionary) -> bool: return a.idle <= 0.0 and (a.pos as Vector2).distance_to(p.pos2) > 12.0):
			d = Vector2.ZERO
		d = d.limit_length(1.0) * 0.62
		push(d.x, d.y)
		await ticks(1)
		t += 1.0 / 60.0
		if fmod(t, 15.0) < 1.0 / 60.0:
			print("  · %.0f s à %s, %d brebis près de lui" % [t, p.pos2.round(), close])
	push(0, 0)
	ok(s.won, "au pré d'en haut en %.0f s (%s)" % [t, s.get_meta("why", "")])
	await finish_talk()
	ok(p.money == 320, "payé : %d €" % p.money)


func _olympe_1() -> void:
	var s = await meet_up("olympe", 1, 11.0)
	if s == null:
		return
	ok(s._walls.size() == 5, "affiches : %s" % [s._walls.map(func(w: Dictionary) -> Vector2: return (w.at as Vector2).round())])
	for i in 5:
		var best: Dictionary = {}
		for w: Dictionary in s._walls:
			if not w.done and (best.is_empty() or (w.foot as Vector2).distance_to(p.pos2) < (best.foot as Vector2).distance_to(p.pos2)):
				best = w
		await at(g.world.nearest_node(best.foot).pos)
		await walk(func() -> Vector2: return best.foot, 1.0, 6.0)
		var c: Array = g._context()
		ok(c.size() > 0 and c[0] == "Arracher", "affiche %d : %s" % [i + 1, c])
		await press("action")
		ok(p.model.hands().what == "tear", "le geste part tout de suite")
		await until(func() -> bool: return s._torn == i + 1, 3.0)
	ok(s._torn == 5 and s.phase == "back", "arrachées : %d" % s._torn)
	await at(StrangersSide.spot("olympe") + Vector2(4, 0))
	await until(func() -> bool: return g.strangers.people.has("olympe"), 3.0)
	await walk(func() -> Vector2: return s.host.pos2, 1.8)
	await press("action")
	await finish_talk()
	ok(p.money >= 120, "payé : %d €" % p.money)


func _olympe_2() -> void:
	var s = await meet_up("olympe", 2, 11.0)
	if s == null:
		return
	print("  · lunette ", s._tripod, " plans ", s._table, " hommes ", s._men[0].pos2, s._men[1].pos2)
	await at(g.world.free_spot(s._table + Vector2(7, 5)))
	var t := 0.0
	while t < 60.0 and s.phase == "sneak":
		var both: bool = s._looks_away(0) and s._looks_away(1)
		if p.pos2.distance_to(s._table) < 1.6:
			if both:
				await press("action")
				await ticks(30)
			else:
				push(0, 0)
				await ticks(1)
			t += 1.0 / 60.0
			continue
		var d: Vector2 = (s._table - p.pos2).normalized() if both or p.pos2.distance_to(s._table) > 5.6 else (p.pos2 - s._table).normalized()
		push(d.x, d.y)
		await ticks(1)
		t += 1.0 / 60.0
	push(0, 0)
	ok(s.phase == "back", "plans pris en %.0f s" % t)
	t = await walk(func() -> Vector2: return s.host.pos2, 1.8, 14.0, true)
	ok(t >= 0.0 and g.strangers.tale == s, "de retour en %.0f s" % t)
	await press("action")
	await finish_talk()
	ok(p.money == 240, "payé : %d €" % p.money)


func _olympe_3() -> void:
	var s = await meet_up("olympe", 3, 8.0)
	if s == null:
		return
	p.weapons = ["fists", "bat"]
	p.weapon = "bat"
	ok(s._folk.size() == 6 and s._thugs.size() == 3, "six voisins, trois gros bras")
	await until(func() -> bool: return s.phase == "fight", 8.0)
	var t := 0.0
	while t < 60.0 and s.phase in ["stand", "fight"]:
		var who: Npc = null
		for n: Npc in s._thugs:
			if is_instance_valid(n) and n.alive and not n.state in [Npc.State.FLEE, Npc.State.KNOCKED] and (who == null or n.pos2.distance_to(p.pos2) < who.pos2.distance_to(p.pos2)):
				who = n
		if who == null:
			await ticks(5)
			t += 5.0 / 60.0
			continue
		p.health = maxf(p.health, 60.0)
		await walk(func() -> Vector2: return who.pos2 if is_instance_valid(who) else p.pos2, 1.3, 1.2)
		await press("attack")
		await ticks(20)
		t += 0.6
	ok(s.phase == "stop", "les gros bras sont partis en %.0f s" % t)
	await walk(func() -> Vector2: return s.DIGGER + Vector2(0, 2.4), 1.2, 12.0)
	ok(g._context().size() > 0 and g._context()[0] == "Monter", "au pied de l'engin : %s" % [g._context()])
	await press("action")
	t = await until(func() -> bool: return s.phase == "won", 6.0)
	ok(t >= 0.0 and s._engine < 0.1, "moteur coupé")
	await finish_talk()
	ok(p.money == 360, "payé : %d €" % p.money)


# ————————————————————————— Séraphin et la bastide —————————————————————————

func _word() -> String:
	var x: Array = g._context()
	return String(x[1]) if x.size() > 1 else ""


func _seraphin_1() -> void:
	var s = await meet_up("seraphin", 1, 10.0)
	if s == null:
		return
	var door: Vector2 = s._shop_door()
	await at(door + Vector2(0, 2))
	await walk(func() -> Vector2: return door + Vector2(0, -2.2), 0.4, 4.0)
	ok(g._interior != null and not g._interior.is_empty() and g._interior.def.id == "laverie", "dans la laverie")
	await stroll_in(s._rail() + Vector2(0.1, 3.2), 0.5)
	await stroll_in(s._rail() + Vector2(0, 0.5), 0.8)
	ok("tenue" in _word() or "pressing" in _word(), "la tenue est là : %s" % _word())
	var paid: int = p.money
	await press("action")
	await until(func() -> bool: return s.outfit, 4.0)
	ok(s.outfit, "la tenue est à lui (%d €)" % (paid - p.money))
	for i in 2:
		var q := Vector2(s.D.LOOKOUTS[i][0], s.D.LOOKOUTS[i][1])
		await at(g.world.free_spot(q) if g.world.blocked(q, 0.4) else q)
		print("  · point de vue ", i, " ", p.pos2, " libre ", not g.world.blocked(q, 0.4))
		ok("jumelles" in _word(), "point de vue %d : %s" % [i + 1, _word()])
		await press("action")
		await ticks(20)
		ok(p.model.hands().work == "binoculars", "aux jumelles")
		await until(func() -> bool: return s.looked[i], 5.0)
		ok(s.looked[i], "vu")
	await at(StrangersSide.spot("seraphin") + Vector2(0, 5))
	await walk(func() -> Vector2: return StrangersSide.spot("seraphin"), 1.6, 6.0)
	await finish_talk()
	ok(g.strangers.chapter("seraphin") == 1, "chapitre fini")


## Marche dans une petite boutique, en ligne droite puis en se décalant.
func stroll_in(to: Vector2, close := 0.5) -> void:
	await walk(func() -> Vector2: return to, close, 5.0)


## Entre dans la bastide par la porte de service.
func _to_service(s) -> void:
	var b: Dictionary = g.world.halls.behind("bastide").back
	await at((b.street as Vector2) + Vector2(0, 3))
	await walk(func() -> Vector2: return b.street, 0.9, 5.0)
	push(0, -1)
	var t := await until(func() -> bool: return s.gala != null and s.gala.inside(), 4.0)
	push(0, 0)
	ok(t >= 0.0, "entré par les cuisines")
	await ticks(30)


func _seraphin_2() -> void:
	var s = await meet_up("seraphin", 2, 19.0)
	if s == null:
		return
	await _to_service(s)
	if s.gala == null:
		return
	var gl: Gala = s.gala
	ok(p.look.outfit == "vest" and p.disguise == "waiter", "en tenue de serveur")
	print("  · monde : ", gl._all().size(), " personnes")
	var spent := 0.0
	while gl.served < s.D.SERVE[0] and spent < 100.0 and gl.mood == "party":
		if gl.glasses < 0:
			spent += maxf(0.0, await stroll(gl.at(gl.s.pass) + Vector2(0.2, 0.0), 1.3, 20.0))
			await press("action")
			await until(func() -> bool: return gl.glasses > 0, 1.5)
			await ticks(4)
			ok(gl.glasses == s.D.GLASSES and p.model.hands().work == "tray", "un plateau de %d coupes" % gl.glasses)
		var q := gl.next_to_serve()
		if q == Vector2.INF:
			await stroll(gl.at([11.0, 18.5]), 1.5, 8.0)
			await ticks(30)
			spent += 1.0
			continue
		await stroll(q, 1.7, 12.0)
		spent += 1.0
		if _word().begins_with("Servir"):
			var was := gl.served
			await press("action")
			await until(func() -> bool: return gl.served > was, 1.5)
			await ticks(12)
		else:
			await ticks(10)
			spent += 0.3
	ok(gl.served >= s.D.SERVE[0], "%d invités servis en %d s, %d € de pourboire, humeur %s" % [gl.served, roundi(spent), gl.tips, gl.mood])
	await stroll(gl.at([7.7, 10.9]), 0.8, 20.0)
	ok("bureau" in _word(), _word())
	await press("action")
	await ticks(20)
	await stroll(gl.at([27.3, 10.9]), 0.8, 25.0)
	ok("cave" in _word(), _word())
	await press("action")
	await ticks(20)
	for i in 6:
		if s.seen.keys:
			break
		await stroll(gl.host.pos2, 2.2, 15.0)
		if "trousseau" in _word():
			await press("action")
		await ticks(20)
	ok(s.seen.keys, "le trousseau est repéré")
	await _out_by_kitchen(s)
	ok(s.phase == "tell", "service fini")
	await at(StrangersSide.spot("seraphin") + Vector2(0, 5))
	await walk(func() -> Vector2: return StrangersSide.spot("seraphin"), 1.6, 6.0)
	await finish_talk()
	ok(g.strangers.chapter("seraphin") == 2, "chapitre fini")


func _out_by_kitchen(s) -> void:
	var h: Dictionary = g.world.halls.behind("bastide")
	await stroll(h.back.landing + Vector2(0, -1.9), 0.4, 25.0)
	push(0, 1)
	await until(func() -> bool: return not s.gala.inside(), 4.0)
	push(0, 0)
	await ticks(30)
	ok(not s.gala.inside(), "ressorti par les cuisines")


## Où en sont les vigiles : le couloir est-il libre devant q ?
func _coast_clear(gl: Gala, q: Vector2) -> bool:
	for d: Dictionary in gl.guards:
		if is_instance_valid(d.n) and d.n.pos2.distance_to(q) < 9.5 and d.n.state != Npc.State.KNOCKED:
			return false
	return true


func _seraphin_3() -> void:
	var s = await meet_up("seraphin", 3, 21.0)
	if s == null:
		return
	var b: Dictionary = g.world.halls.behind("bastide").back
	await at((b.street as Vector2) + Vector2(0, 3))
	await _to_service(s)
	var v: Vehicle = g._add_vehicle({"id": "essai", "style": "berline", "x": b.street.x + 7.0, "y": b.street.y + 5.0, "heading": 0, "color": "#33455f", "kind": "extra"})
	if s.gala == null:
		return
	var gl: Gala = s.gala
	var t := 0.0
	# Dans le dos du patron.
	while gl.keys and t < 90.0 and gl.mood == "party":
		var hb: Vector2 = gl.host.pos2 - Vector2.from_angle(gl.host.facing) * 0.95
		await stroll(hb, 0.5, 1.0)
		t += 1.0
		if "trousseau" in _word() and gl._back > s.D.PILFER + 0.5:
			await press("action")
			ok(p.model.hands().work == "pilfer", "les doigts sur le trousseau")
			await until(func() -> bool: return not gl.keys or s._work == "", 3.0)
	ok(not gl.keys, "le trousseau est pris (%d s, humeur %s)" % [roundi(t), gl.mood])
	# Attendre que le couloir soit libre.
	await stroll(gl.at([8.6, 11.2]), 0.6, 25.0)
	t = await until(func() -> bool: return _coast_clear(gl, gl.at([5.7, 7.9])), 40.0)
	print("  · couloir libre après ", t, " vigiles ", gl.guards.map(func(d: Dictionary) -> Vector2: return d.n.pos2 - gl.origin))
	await stroll(gl.at(gl.s.study_door), 0.5, 12.0)
	ok(_word() == "Ouvrir avec le trousseau", _word())
	await press("action")
	await until(func() -> bool: return s.study_open, 3.0)
	await ticks(30)
	await stroll(gl.at(gl.s.desk) + Vector2(0, 0.4), 0.4, 10.0)
	print("  · au bureau : ", p.pos2 - gl.origin, " porte ouverte ", g.world.door_open("bastide:staff_door"))
	ok("carnet" in _word(), _word())
	await press("action")
	await until(func() -> bool: return s.code, 5.0)
	ok(s.code and gl.mood == "party", "le code est lu, humeur %s" % gl.mood)
	t = await until(func() -> bool: return _coast_clear(gl, gl.at([7.0, 8.6])), 40.0)
	print("  · couloir libre après ", t)
	t = await stroll(gl.at([8.2, 11.4]), 0.8, 15.0)
	print("  · au salon en ", t, " ", p.pos2 - gl.origin)
	t = await stroll(gl.at([27.3, 11.4]), 0.8, 25.0)
	print("  · aux cuisines en ", t, " ", p.pos2 - gl.origin)
	t = await until(func() -> bool: return _coast_clear(gl, gl.at([31.0, 8.4])), 45.0)
	print("  · couloir libre après ", t)
	await stroll(gl.at(gl.s.cellar_door), 0.6, 15.0)
	ok(_word().begins_with("Taper"), _word())
	await press("action")
	await ticks(4)
	ok(g.coups.touch() != null, "les touches sous les doigts")
	await fiddle(25.0)
	ok(s.gate_open, "la cave est ouverte, humeur %s" % gl.mood)
	await ticks(30)
	for i in 2:
		await stroll(gl.at(gl.s.cash[i]) + Vector2(0, 0.7), 0.9, 10.0)
		if "caisses" in _word():
			await press("action")
			await until(func() -> bool: return s.cash[i], 4.0)
	ok(not s.cash.has(false), "%d € dans le sac" % s.got)
	await stroll(gl.at(gl.s.plinth) + Vector2(0, 0.4), 0.7, 10.0)
	ok("Mirabelle" in _word(), _word())
	await press("action")
	t = await until(func() -> bool: return s.plum, 4.0)
	ok(s.plum and p.arms, "la prune sous cloche en %.1f s" % t)
	# Ressortir, en marchant ; on répond au vigile s'il demande.
	var h: Dictionary = g.world.halls.behind("bastide")
	t = 0.0
	while s.gala.inside() and t < 60.0 and gl.mood == "party":
		if g.dialogue.is_open:
			print("  · le vigile : ", gl._asked)
			for i in 6:
				if g.dialogue.is_open:
					await tap("ui_accept" if g.dialogue._choices.get_child_count() > 0 else "action")
		if await stroll(h.back.landing + Vector2(0, -1.9), 0.4, 3.0) >= 0.0:
			push(0, 1)
			await until(func() -> bool: return not s.gala.inside(), 3.0)
			push(0, 0)
		t += 3.0
	ok(not s.gala.inside() and gl.mood == "party", "dehors, au nez de tout le monde (%s, humeur %s)" % [p.pos2, gl.mood])
	await ticks(20)
	await walk(func() -> Vector2: return v.pos2, 2.2, 8.0)
	ok("cloche" in _word(), _word())
	await press("action")
	await until(func() -> bool: return s.stowed != null, 3.0)
	ok(s.stowed == v and not p.arms, "dans la voiture")
	await ticks(20)
	g._enter(v, false)
	await ticks(20)
	v.place(StrangersSide.spot("seraphin") + Vector2(-9, 2), 0.0)
	await ticks(10)
	g._exit_vehicle()
	await until(func() -> bool: return p.vehicle == null and not g.gestures.busy(), 4.0)
	await ticks(20)
	ok("cloche" in _word(), _word())
	await press("action")
	await until(func() -> bool: return s.phase == "hand", 3.0)
	ok(p.arms, "la cloche ressort")
	await walk(func() -> Vector2: return StrangersSide.spot("seraphin"), 1.6, 12.0)
	await finish_talk()
	ok(g.strangers.finished("seraphin") and p.dirty >= 45000, "histoire finie : %d € sales, étoiles %d" % [p.dirty, g.police.stars])


## Vu dans le bureau : l'alarme, la fuite des invités, les vigiles, puis dehors.
func _seraphin_alarm() -> void:
	var s = await meet_up("seraphin", 3, 21.0)
	if s == null:
		return
	await _to_service(s)
	if s.gala == null:
		return
	var gl: Gala = s.gala
	p.pos2 = gl.at([12.0, 8.6])
	var t := await until(func() -> bool: return gl._shooed > 0, 20.0)
	ok(t >= 0.0, "un vigile le renvoie au salon après %.1f s" % t)
	await until(func() -> bool: return gl.mood == "panic", 25.0)
	ok(gl.mood == "panic", "il insiste : l'alarme (%d avertissement(s))" % gl._shooed)
	await ticks(90)
	ok(gl.guards.any(func(d: Dictionary) -> bool: return d.n.state == Npc.State.FIGHT), "les vigiles arrivent")
	p.health = 100.0
	await until(func() -> bool: return gl.panic_t > s.D.POLICE_IN + 0.5, 14.0)
	var left := gl.guests.filter(func(d: Dictionary) -> bool: return d.n.has_meta("gone")).size()
	print("  · santé ", p.health, " debout ", p.alive, " étoiles ", g.police.stars, ", sortis ", left, "/", gl.guests.size())
	ok(g.police.stars >= 3 or not p.alive, "la police est prévenue : %d étoiles" % g.police.stars)
	print("  · où : ", gl.guests.filter(func(d: Dictionary) -> bool: return not d.n.has_meta("gone")).map(func(d: Dictionary) -> String: return "%.1f %.1f" % [d.n.pos2.x - gl.origin.x, d.n.pos2.y - gl.origin.y]))
	ok(left >= 6, "les invités se sauvent")
