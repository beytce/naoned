extends "res://tools/preview/gestures_run.gd"
## Joueur simulé du parcours témoin (étape 40, morceau 2), dans le vrai jeu : arrêt net, achat, masque, porte forcée,
## coffre, billets, radio de l'agent, foule, adversaire qui arme son coup, conteneur, caisse, coffre de voiture, barrière.
## Affiche ✓ ou ✗ ; personne ne se téléporte, l'argent et le butin sont comptés comme avant.
## godot --headless --fixed-fps 60 --path . -s tools/preview/parcours_run.gd -- [rue achat client casse radio foule adversaire quai barriere]


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("gestures") == null:
		await process_frame
	g.saves = SaveManager.new("user://parcours_run_%d.json" % OS.get_process_id())
	p = g.player
	await ticks(40)
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	root.add_child(watch)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for part: String in ["rue", "achat", "client", "casse", "radio", "foule", "adversaire", "quai", "barriere"]:
		if on(part):
			print(part)
			await call("_" + part)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Le vrai stick (la course et les arrêts nets le lisent).
## (Au volant : il tourne vers cet endroit de l'écran, avec le stick et les gâchettes, et lève le pied dans les virages.)
func push(x: float, y: float) -> void:
	var car := p.driven
	if car != null and Settings.steering == "wheel" and (x != 0.0 or y != 0.0):
		var off := angle_difference(car.heading, Vector2(x, y).angle())
		var want := lerpf(float(car.spec.max_speed), 5.0, smoothstep(0.2, 1.1, absf(off))) * minf(1.0, Vector2(x, y).length())
		wheel(clampf(off * 1.8, -1.0, 1.0), clampf((want - car.speed) * 0.5, -1.0, 1.0))
		return
	if _wheeling:
		wheel(0.0, 0.0)
		_wheeling = false
	for a: Array in [["move_right", x], ["move_left", -x], ["move_down", y], ["move_up", -y]]:
		if a[1] > 0.01:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])


var _wheeling := false


## Le volant (-1 gauche … 1 droite) et les pédales (-1 frein … 1 gaz), à la manette.
func wheel(side: float, gas: float) -> void:
	_wheeling = true
	Controls.last_device = "gamepad"
	# (La course du stick est adoucie par WheelDrive : on vise le braquage voulu.)
	var stick := signf(side) * pow(absf(side), 1.0 / WheelDrive.CURVE)
	for a: Array in [["move_right", stick], ["move_left", -stick], ["accelerate", gas], ["brake", -gas], ["move_up", 0.0], ["move_down", 0.0]]:
		if a[1] > 0.01:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])


## Vrai : les douaniers restent à l'autre bout du port.
var hush := false


func ticks(count: int) -> void:
	for i in count:
		if hush:
			for q: Dictionary in g.harbor_side.smuggling.guards:
				if is_instance_valid(q.n):
					(q.n as Npc).pos2 = Vector2(553.0, 246.0)
		await process_frame


func at(to: Vector2, facing := 0.0) -> void:
	if p.vehicle:
		g._exit_vehicle()
	p.pos2 = to
	p.facing = facing
	p.vel2 = Vector2.ZERO
	g.camera.snap(to)
	g._decor.build_around(to)
	clear()
	await ticks(12)
	fresh()


## Comme gestures_run, sans toucher aux chariots du port ni aux dépanneuses qui attendent dans leur cour.
func clear() -> void:
	g.traffic.near_count = 0
	for v: Vehicle in g.vehicles.duplicate():
		if v != p.vehicle and v.kind != "port" and not (v.kind == "zone" and v.style == "depanneuse") and not v is Boat and v.pos2.distance_to(p.pos2) < 40.0:
			if v.kind == "parked":
				g.parked.release(v)
			g.traffic.release(v)
			g._remove_vehicle(v)
	for n: Npc in g.npcs.npcs:
		if n.state != Npc.State.FIXED and n.state != Npc.State.WORK and n.pos2.distance_to(p.pos2) < 45.0:
			n.pos2 += Vector2(0, 300)
	g.police.clear()
	p.health = 100.0


func _rue() -> void:
	await at(Vector2(104.0, 93.0), PI)
	var h := p.model.hands()
	push(-1, 0)
	await press("sprint")
	await ticks(40)
	push(0, 0)
	var t := await until(func() -> bool: return h.what == "skid", 0.3)
	ok(t >= 0.0, "course coupée net : il plante les talons (%.2f s après)" % t)
	t = await until(func() -> bool: return h.what == "", 1.0)
	ok(t >= 0.0 and t < 0.35, "et c'est fini en %.2f s" % t)
	push(-1, 0)
	await ticks(25)
	push(0, 0)
	await ticks(10)
	ok(h.what != "skid", "en marchant, il s'arrête sans glisser")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)


func _achat() -> void:
	var keeper: Npc = g.npcs.npcs.filter(func(k: Npc) -> bool: return k.get_meta("interior", "") == "poivre")[0]
	await at(keeper.pos2 + Vector2(0.4, 2.3), -PI / 2.0)
	p.money = 900
	p.dirty = 0
	g._open_shop(keeper)
	await ticks(4)
	g._buy("wrench", false)
	var left := p.money
	ok(left < 900 and p.weapons.has("wrench"), "la clé est payée à l'achat (%d €)" % (900 - left))
	g._close_shop()
	var seen := {}
	for i in 150:
		await ticks(1)
		seen[p.model.hands().what] = true
		seen["m_" + keeper.model.hands().what] = true
		if float(g._decor.rooms.rooms.filter(func(r: Dictionary) -> bool: return String(r.it.def.id) == "poivre")[0].get("till_t", 99.0)) < 0.5:
			seen["till"] = true
	ok(seen.has("pay") and seen.has("receive"), "il pose l'argent et reçoit son achat")
	ok(seen.has("m_cash") and seen.has("m_hand") and seen.has("till"), "la marchande encaisse, le tiroir s'ouvre, elle tend l'objet")
	ok(p.money == left, "rien n'est compté deux fois")
	g._open_shop(keeper)
	await ticks(4)
	g._buy("knife", false)
	g._close_shop()
	await ticks(8)
	push(0, 1)
	await ticks(12)
	push(0, 0)
	ok(p.pos2.distance_to(keeper.pos2) > 2.6 and p.model.hands().what != "pay", "pousser le stick suffit pour s'en aller")


func _client() -> void:
	var life: ShopLife = g.npcs.shop_life
	var shop: Dictionary = life.shops.filter(func(s: Dictionary) -> bool: return s.it.def.id == "nougat")[0]
	await at(shop.keeper.pos2 + Vector2(3.0, 2.4), PI)
	for q: Npc in shop.queue.duplicate():
		life._dismiss(shop, q)
	shop.active = true
	shop.wait = 99.0
	life._add(shop, float(shop.length) - 0.7)
	var q: Npc = shop.queue[0]
	var t := await until(func() -> bool: return q.model.keep_prop, 6.0)
	ok(t > 0.0, "un client paie et prend son sachet (%.1f s)" % t)
	t = await until(func() -> bool: return not is_instance_valid(q) or not q.has_meta("shopper") or q.get_meta("shopper").stage == "out", 6.0)
	ok(t >= 0.0 and is_instance_valid(q) and q.model.keep_prop, "et ressort avec")


func _casse() -> void:
	g._debug_command(["time 22"])
	g._debug_command(["tools"])
	g._debug_command(["maskon"])
	p.set_mask(false)
	p.tools.erase("picks")
	p.drop_loot()
	var site: Dictionary = g.heists.sites["banque_carillon"]
	site.power_off = 150.0
	for n: Npc in site.guards:
		if is_instance_valid(n):
			n.set_meta("night", false)
			n.state = Npc.State.KNOCKED
			n.timer = 900.0
	var gate: Rect2 = g.heists.door_rect(site, "gate")
	await at(gate.get_center() + Vector2(0, 1.0), -PI / 2.0)
	await press("mask")
	ok(p.mask_on, "le masque compte dès l'appui")
	ok(p.model.hands().what == "mask", "la main monte au visage")
	await ticks(40)
	var view: HeistView = g._heist_view
	view.update(p.pos2, 0.0)
	var leaf := func(kind: String) -> Dictionary:
		for k: String in view._leaves:
			if k.begins_with("banque_carillon|" + kind + "|"):
				return view._leaves[k]
		return {}
	await press("action")
	await ticks(10)
	ok(p.model.hands().work == "pry", "le pied-de-biche travaille (%s)" % p.model.hands().work)
	if g.heists.work.has("t"):
		g.heists.work.t = float(g.heists.work.total) - 0.5
	var t := await until(func() -> bool: return g.heists.door_open(site, "gate"), 4.0)
	ok(t >= 0.0, "la porte cède")
	await _swings_well("la porte forcée", leaf.bind("gate"), 0.7)
	# (Une porte de service se referme toute seule : quelqu'un la tient ouverte.)
	site.held["staff_door"] = 9.0
	g.heists._open_staff(site)
	await _swings_well("la porte du personnel", leaf.bind("staff_door"), 0.9)
	site.safe_left = ["drill"]
	g.heists._unlocked(site, [])
	ok(g.heists.door_open(site, "vault_door"), "le coffre est ouvert pour le jeu")
	await _swings_well("la porte du coffre", leaf.bind("vault_door"), 2.0)
	# La perceuse : il se tient derrière, jamais dedans.
	g.heists._set_door(site, "vault_door", false)
	site.drill = {"t": 0.0, "total": 30.0, "jams": [], "jammed": false}
	g.heists.version += 1
	var spot: Array = view.drill_spot(site)
	await at(spot[0] + spot[1] * 0.5 + Vector2(0.3, 0), -PI / 2.0)
	await press("action")
	await ticks(45)
	var there := Vector2(p.model.global_position.x, p.model.global_position.z)
	ok(p.model.hands().work == "drill", "il pousse la perceuse (%s)" % p.model.hands().work)
	ok(there.distance_to(spot[0]) > 0.7, "derrière le trépied (%.2f m)" % there.distance_to(spot[0]))
	g.heists.cancel()
	site.drill = {}
	g.heists._set_door(site, "vault_door", true)
	await ticks(30)
	var pile: Dictionary = site.loot[2]
	await at(pile.pos + Vector2(0.5, 0.8), -PI / 2.0)
	var was := p.loot_total()
	await press("action")
	await ticks(12)
	ok(p.model.hands().work == "fill", "il remplit son sac (%s)" % p.model.hands().work)
	t = await until(func() -> bool: return p.loot_total() > was, 8.0)
	ok(t >= 0.0, "les billets sont dans le sac : %d €" % p.loot_total())
	await ticks(4)
	ok(p.model.loot_size > 0.0, "le sac se voit dans son dos")
	await ticks(40)
	ok(g.hands._flying.is_empty(), "plus rien ne vole")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	p.drop_loot()
	g._debug_command(["time 11"])


## Un battant : jamais plus de 20 degrés d'une image à l'autre, et en place dans le temps donné.
func _swings_well(name: String, leaf: Callable, limit: float) -> void:
	var l: Dictionary = leaf.call()
	if l.is_empty():
		ok(false, "%s n'est pas dans la vue" % name)
		return
	var most := 0.0
	var last: float = (l.node as Node3D).rotation.y
	var start := last
	var done := -1.0
	for i in int(60.0 * (limit + 0.6)):
		await ticks(1)
		l = leaf.call()
		var a: float = (l.node as Node3D).rotation.y
		most = maxf(most, absf(angle_difference(last, a)))
		if absf(angle_difference(last, a)) > 0.002:
			done = i / 60.0
		last = a
	ok(absf(angle_difference(start, last)) > 0.8 and most < deg_to_rad(20.0), "%s tourne sur ses gonds (%.0f°, %.0f° par image au plus, %.2f s)" % [name, rad_to_deg(angle_difference(start, last)), rad_to_deg(most), done])


func _radio() -> void:
	await at(Vector2(100.0, 92.0), 0.0)
	var cop: Npc = g.npcs.add_officer(p.pos2 + Vector2(9.0, 0.5), 999, true)
	cop.facing = PI
	await ticks(20)
	g.police.points = 40.0
	var mate: Npc = g.npcs.add_officer(p.pos2 + Vector2(11.0, -1.0), 998, true)
	mate.facing = PI
	# Le premier qui le voit crie « Halte ! » (étape 40, morceau 4), son collègue prévient par radio.
	var did := {}
	var t := await until(func() -> bool:
		for c: Npc in [cop, mate]:
			if c.model.hands().what in ["halt", "radio"]:
				did[c.model.hands().what] = c
		return did.size() == 2 and did.halt != did.radio, 3.5)
	ok(t >= 0.0, "l'un crie halte, l'autre parle à sa radio (%.2f s)" % t)
	ok(cop.state == Npc.State.CHASE, "sans cesser de courir")
	clear()
	# Il descend de sa voiture par la portière.
	var u := car("police", p.pos2 + Vector2(-9.0, 0.0), 0.0, "police")
	u.police = true
	var unit := {"v": u, "state": "drive", "aboard": 2, "crew": [], "route": [], "repath": 1.0, "stuck": 0.0, "reverse": 0.0}
	g.police.units.append(unit)
	g.police.points = 40.0
	g.police._deploy(unit)
	await ticks(2)
	ok(not unit.crew.is_empty(), "deux agents descendent")
	var worst := 0.0
	var spots := {}
	for i in 50:
		await ticks(1)
		for n: Npc in unit.crew:
			if not is_instance_valid(n):
				continue
			var here: Vector3 = n.model.global_position
			if spots.has(n):
				if here.distance_to(spots[n]) > 0.3:
					print("   ", i, " ", spots[n], " → ", here, " pos ", n.pos2, " seen ", n.seen, " exits ", g.hands._exits.get(n), " ", n.state, " nudge ", n.nudge)
				worst = maxf(worst, here.distance_to(spots[n]))
			spots[n] = here
	ok(worst < STEP and spots.size() > 0, "ils sortent en marchant (%.2f m par image au plus)" % worst)
	clear()


func _foule() -> void:
	await at(Vector2(98.0, 97.0), 0.0)
	var all: Array = g.npcs.npcs.filter(func(q: Npc) -> bool: return q.visible and q.alive and q.state == Npc.State.WALK and not q.extra)
	var near: Npc = all[0]
	var far: Npc = all[1]
	near.pos2 = p.pos2 + Vector2(3.0, 0.0)
	far.pos2 = p.pos2 + Vector2(18.0, 0.0)
	for q: Npc in [near, far]:
		q.brave = false
		q.state = Npc.State.IDLE
		q.timer = 9.0
		q.glide.snap(q.pos2, PI)
	await ticks(6)
	g.npcs.alarm(p.pos2, 9.0, NpcManager.LINES.brawl)
	# Une bagarre : les uns regardent, les autres filent. On suit ici quelqu'un qui file.
	g.npcs.street._of[near]["do"] = "run"
	var t := await until(func() -> bool: return near.model.hands().what == "startle", 1.0)
	ok(t >= 0.0, "le voisin sursaute")
	t = await until(func() -> bool: return near.state == Npc.State.FLEE and near.model.hands().haste > 0.5, 3.0)
	ok(t >= 0.0, "puis s'enfuit")
	t = await until(func() -> bool: return near.state in [Npc.State.WALK, Npc.State.IDLE], 12.0)
	ok(t >= 0.0, "puis se calme (%.1f s)" % t)
	ok(near.model.hands().haste == 0.0, "les bras retombent")
	ok(far.state != Npc.State.FLEE, "celui qui est loin ne fuit pas")


func _adversaire() -> void:
	await at(Vector2(98.0, 92.0), 0.0)
	var foe: Npc = g.npcs.npcs.filter(func(q: Npc) -> bool: return q.get_meta("gang", "") == "melon")[0]
	foe.pos2 = p.pos2 + Vector2(3.0, 0.0)
	foe.set_meta("turf", Rect2(p.pos2 - Vector2(60, 60), Vector2(120, 120)))
	foe.set_meta("arm", "fists")
	foe.health = 100.0
	foe.provoked = true
	foe.brave = true
	foe.state = Npc.State.FIGHT
	foe.timer = 30.0
	foe.punch_cooldown = 0.8
	await ticks(2)
	var warned := -1.0
	var hurt := -1.0
	for i in 200:
		await ticks(1)
		if warned < 0.0 and (foe.model.hands()._wind > 0.3 or foe.model.gestures().fists()._tell > 0.3):
			warned = i / 60.0
		if p.health < 99.0:
			hurt = i / 60.0
			break
	ok(warned >= 0.0 and hurt - warned > 0.12, "le Chapeau-Melon arme son coup %.2f s avant de toucher" % (hurt - warned))
	# Il tombe et se relève, sans saut.
	foe.state = Npc.State.FIGHT
	g.npcs.hurt(foe, 5.0, p.pos2, true, 0.0)
	var low := 0.0
	var t := 0.0
	while foe.state == Npc.State.KNOCKED and t < 4.0:
		await ticks(1)
		t += 1.0 / 60.0
		low = maxf(low, foe.model.vital().lying)
	ok(low >= 1.0 and foe.model.vital().lying < 0.1, "à terre puis debout quand il reprend la main (%.2f s, reste %.2f)" % [t, foe.model.vital().lying])
	foe.pos2 += Vector2(0, 300)
	clear()


func _quai() -> void:
	g._debug_command(["time 21.5"])
	g._debug_command(["tools"])
	var s: Smuggling = g.harbor_side.smuggling
	var b: Dictionary = s.boxes[1]
	for x: Dictionary in s.boxes:
		x.state = ""
	b.state = "shut"
	b.good = "cigarettes"
	hush = true
	await at(b.pos + b.dir * 0.35, (-(b.dir as Vector2)).angle())
	var v := car("berline", b.pos + (b.dir as Vector2) * 4.4 + Vector2(-0.6, 3.6), PI)
	await ticks(4)
	await press("action")
	await ticks(10)
	ok(p.model.hands().work == "pry", "il force le conteneur (%s)" % p.model.hands().work)
	if not s.work.is_empty():
		s.work.t = float(s.work.total) - 0.3
	var t := await until(func() -> bool: return b.state == "open", 3.0)
	ok(t >= 0.0, "il cède")
	await ticks(95)
	await press("action")
	await ticks(3)
	ok(p.carrying == "cigarettes" and p.model.hands().what == "lift", "la caisse compte dès l'appui, il se baisse pour la prendre")
	var view: SmugglingView = g._smuggling_view
	var most := 0.0
	var last: Vector3 = view._held.global_position
	for i in 40:
		await ticks(1)
		most = maxf(most, view._held.global_position.distance_to(last))
		last = view._held.global_position
	ok(most < 0.16, "la caisse suit ses mains (%.2f m par image au plus)" % most)
	if not is_instance_valid(v):
		v = car("berline", p.pos2 + Vector2(3.0, 5.0), PI)
	var tail: Vector2 = v.pos2 - v.forward * (float(v.spec.length) / 2.0 + 0.7)
	p.pos2 = tail
	p.facing = v.heading
	await ticks(20)
	await press("action")
	await ticks(2)
	ok(p.carrying == "" and v.cargo.size() == 1, "la caisse est dans la voiture pour le jeu")
	ok(v.model._boot_t < 1.0, "le coffre s'ouvre")
	t = await until(func() -> bool: return v.model._boot_t > 4.0, 3.0)
	ok(t >= 0.0 and t < 2.0, "et se referme (%.2f s)" % t)
	hush = false
	ok(view._trips.is_empty() and v.model.boot_coming == 0, "plus aucune caisse en l'air")
	g._debug_command(["time 11"])


func _barriere() -> void:
	var view: PortView = g._port_view
	if view._booms.is_empty():
		ok(false, "pas de barrière")
		return
	var b: Dictionary = view._booms[0]
	var mid: Vector2 = b.pos + b.way * 2.8
	await at(mid + Vector2(0.0, 26.0), -PI / 2.0)
	await ticks(90)
	ok(not b.up and b.k <= 0.0, "la barrière est baissée")
	var v := car("berline", mid + Vector2(0.0, 24.0), -PI / 2.0)
	g._enter(v)
	v.heading = -PI / 2.0
	await ticks(3)
	push(0, -1)
	var most := 0.0
	var last: float = (b.arm as Node3D).rotation.z
	var over := -1.0
	for i in 400:
		await ticks(1)
		var a: float = (b.arm as Node3D).rotation.z
		most = maxf(most, absf(a - last))
		last = a
		if over < 0.0 and p.vehicle and absf(p.pos2.y - mid.y) < 1.5:
			over = a
			break
	push(0, 0)
	ok(over > 1.1, "elle est levée quand la voiture passe (%.0f°)" % rad_to_deg(over))
	ok(most < 0.12, "sans à-coup (%.1f° par image au plus)" % rad_to_deg(most))
