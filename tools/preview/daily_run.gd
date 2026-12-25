extends "res://tools/preview/parcours_run.gd"
## Joueur simulé du reste des gestes (étape 40, morceau 4), dans le vrai jeu et avec les vrais boutons : bateau, sortie de
## l'eau, téléphone, coffre-fort, armoire, lit, coiffeur, cabine, grue, passerelle, banc, parapluie, sommations, fumigène.
## Affiche ✓ ou ✗ ; personne ne se téléporte sans fondu, argent, heure et sauvegarde sont comptés comme avant.
## godot --headless --fixed-fps 60 --path . -s tools/preview/daily_run.gd -- [parties]

const PARTS := ["bateau", "eau", "telephone", "coffre", "armoire", "lit", "coiffeur", "cabine", "traces", "grue", "passerelle", "banc", "parapluie", "halte", "abri", "fumigene", "velo", "ralenti", "rideau"]


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("days") == null:
		await process_frame
	g.saves = SaveManager.new("user://daily_run_%d.json" % OS.get_process_id())
	p = g.player
	await ticks(40)
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(watch)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for part: String in PARTS:
		if on(part):
			print(part)
			await call("_" + part)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


var _found: Array = []


## Le bateau le plus proche d'un quai où l'on se tient debout.
func _moored() -> Array:
	if not _found.is_empty():
		return _found
	for v: Vehicle in g.vehicles:
		if v is Boat and v.kind != "police":
			for d in 24:
				var q: Vector2 = v.pos2 + Vector2.from_angle(d * TAU / 24.0) * (float(v.spec.width) * 0.5 + 1.0)
				if not g.world.is_sea(q) and not g.world.blocked(q, 0.4):
					_found = [v, q]
					return _found
	return []


func _bateau() -> void:
	var found := _moored()
	if found.is_empty():
		ok(false, "un bateau à quai")
		return
	var b: Boat = found[0]
	await at(found[1], (b.pos2 - (found[1] as Vector2)).angle())
	await press("action")
	ok(p.model.hands().what == "leap", "il prend son élan dès l'appui")
	var t := await until(func() -> bool: return p.vehicle == b, 2.0)
	ok(t >= 0.0 and t < 0.8, "à la barre en %.2f s" % t)
	var rock := 0.0
	for i in 40:
		await ticks(1)
		rock = maxf(rock, absf(b.model._heave))
	ok(rock > 0.004, "la coque s'enfonce et se balance (%.3f)" % rock)
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	fresh()
	await press("action")
	t = await until(func() -> bool: return p.vehicle == null and not p.acting, 2.0)
	ok(t >= 0.0 and t < 0.9, "à terre en %.2f s" % t)
	await ticks(20)
	ok(not g.world.is_sea(p.pos2) and jumped < STEP, "sur le quai, sans saut (%.2f m au plus)" % jumped)


func _eau() -> void:
	# Le bassin du Vieux-Port, loin de tout bateau : là, le bouton hisse.
	var sea := Vector2(386.0, 153.2)
	await at(sea, PI)
	await ticks(30)
	ok(p.swimming, "il nage")
	fresh()
	await press("action")
	ok(p.climbing and p.model.hands().what == "climb", "les mains sur le bord dès l'appui")
	var t := await until(func() -> bool: return not p.climbing, 2.0)
	ok(t >= 0.0 and t < 0.75, "debout sur le quai en %.2f s" % t)
	var shook := false
	for i in 40:
		await ticks(1)
		shook = shook or p.model.hands().what == "shake"
	ok(shook, "il s'ébroue")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	var before: int = g.prints._count
	push(-1 if g.world.is_sea(p.pos2 + Vector2(2, 0)) else 1, 0)
	await ticks(60)
	push(0, 0)
	ok(g.prints._count > before + 2, "et laisse des pas mouillés (%d)" % (g.prints._count - before))


func _telephone() -> void:
	await at(Vector2(104.0, 93.0), PI / 2.0)
	await press("phone")
	ok(p.model.hands().what == "phone" and not g.phone.is_open, "la main va à la poche")
	var t := await until(func() -> bool: return g.phone.is_open, 1.0)
	ok(t >= 0.0 and t < 0.3, "le téléphone s'ouvre %.2f s après" % t)
	g.phone.close()
	await ticks(30)
	ok(not g.phone.is_open and p.model.hands().what == "", "rangé ensuite")


func _home(where: String) -> void:
	g._debug_command(["home buy"])
	var f: Vector2 = g.home.spot(where)
	await at(f + ({"bed": Vector2(1.25, 0.2), "safe": Vector2(0.0, 0.85), "wardrobe": Vector2(0.0, 0.85)}[where] as Vector2), PI)
	await ticks(10)


func _swing(key: String) -> float:
	for r: Dictionary in g._decor.rooms.rooms:
		if String(r.it.def.id) == "studio" and r.has("movers"):
			return float(r.movers[key].k)
	return -1.0


func _coffre() -> void:
	await _home("safe")
	ok(g.home.furniture_at(p.pos2) == "safe", "devant le coffre")
	await press("action")
	ok(p.model.hands().what == "safe" and not g.shop.is_open, "la main tourne le volant")
	var t := await until(func() -> bool: return g.shop.is_open, 2.0)
	ok(t >= 0.0 and t < 0.9 and _swing("safe") > 0.6, "porte ouverte puis contenu, en %.2f s (battant %.2f)" % [t, _swing("safe")])
	g._close_shop()
	t = await until(func() -> bool: return _swing("safe") <= 0.01, 2.0)
	ok(t >= 0.0, "refermé en %.2f s" % t)
	await ticks(30)
	# Il renonce.
	await press("action")
	await ticks(3)
	push(0, 1)
	await ticks(25)
	push(0, 0)
	await ticks(40)
	ok(not g.shop.is_open and _swing("safe") <= 0.05, "pousser le stick : il renonce, la porte se referme")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)


func _armoire() -> void:
	await _home("wardrobe")
	ok(g.home.furniture_at(p.pos2) == "wardrobe", "devant l'armoire")
	await press("action")
	var t := await until(func() -> bool: return g.clothes.is_open, 2.0)
	ok(t >= 0.0 and t < 0.9 and _swing("wardrobe_0") > 0.6 and _swing("wardrobe_1") > 0.6, "les deux battants ouverts puis les habits, en %.2f s" % t)
	g._close_clothes()
	t = await until(func() -> bool: return _swing("wardrobe_1") <= 0.01, 2.0)
	ok(t >= 0.0, "refermée en %.2f s" % t)
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)


func _lit() -> void:
	await _home("bed")
	ok(g.home.furniture_at(p.pos2) == "bed", "près du lit")
	var hour: float = g.clock.hour
	p.health = 40.0
	var here := p.pos2
	await press("action")
	ok(g.days.scene == "bed", "il va vers le lit")
	var t := await until(func() -> bool: return paused, 4.0)
	ok(t >= 0.0 and t < 2.0, "couché en %.2f s" % t)
	ok(absf(p.model.global_basis.y.normalized().y) < 0.2, "sur le dos, la tête sur l'oreiller")
	t = await until(func() -> bool: return not paused, 4.0)
	ok(g.clock.hour != hour and p.health >= 99.0, "la nuit a passé (%.0f h), en pleine forme" % g.clock.hour)
	t = await until(func() -> bool: return not p.acting, 4.0)
	ok(t >= 0.0 and t < 2.2, "debout en %.2f s" % t)
	await ticks(4)
	ok(p.pos2 == here and p.model.global_basis.y.normalized().y > 0.95, "à sa place, bien droit")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)


func _buy_look(shop: String) -> Npc:
	var keeper: Npc = g.npcs.npcs.filter(func(k: Npc) -> bool: return k.get_meta("shop", "") == shop)[0]
	await at(keeper.pos2 + Vector2(0.4, 2.0), -PI / 2.0)
	p.money = 900
	p.dirty = 0
	g._open_shop(keeper)
	await ticks(4)
	var look: Dictionary = p.look.duplicate(true)
	g._bought_clothes(look, 20)
	g._close_clothes()
	return keeper


func _coiffeur() -> void:
	var keeper := await _buy_look("salon")
	ok(p.money == 880, "la coupe est payée")
	ok(g.days.scene == "hair", "la scène commence")
	var t := await until(func() -> bool: return g.days.t >= 0.3, 2.0)
	var chair: Vector2 = g.days._spot
	ok(Vector2(p.model.global_position.x, p.model.global_position.z).distance_to(chair) < 0.4 and p.model.sit > 0.9, "assis dans le fauteuil")
	ok(keeper.model.hands().work == "haircut" and Vector2(keeper.model.global_position.x, keeper.model.global_position.z).distance_to(chair) < 1.3, "le coiffeur derrière lui, ciseaux en main")
	t = await until(func() -> bool: return g.days.scene == "", 6.0)
	ok(t >= 0.0, "fini en %.1f s" % t)
	await ticks(3)
	ok(Vector2(p.model.global_position.x, p.model.global_position.z).distance_to(p.pos2) < 0.6 and p.model.sit == 0.0, "de retour au comptoir")
	t = await until(func() -> bool: return p.model.hands().what == "pay", 1.0)
	ok(t >= 0.0, "il règle")
	await _buy_look("salon")
	await ticks(30)
	push(0, 1)
	t = await until(func() -> bool: return g.days.scene == "", 2.0)
	push(0, 0)
	ok(t >= 0.0 and t < 0.35, "le stick coupe la scène (%.2f s)" % t)


func _cabine() -> void:
	await _buy_look("clothes")
	ok(g.days.scene == "cabin", "il est dans la cabine")
	var seen := false
	var t := 0.0
	while g.days.scene != "" and t < 5.0:
		await ticks(1)
		t += 1 / 60.0
		seen = seen or p.model.hands().what == "admire"
	ok(seen and t < 2.6, "il sort et se regarde (%.1f s)" % t)
	t = await until(func() -> bool: return p.model.hands().what == "pay", 1.0)
	ok(t >= 0.0, "puis règle")


## Le sable garde ses pas ; l'herbe s'écarte.
func _traces() -> void:
	var sand := Vector2.INF
	for k in 4000:
		var q := Vector2(randf_range(-230.0, 0.0), randf_range(200.0, 330.0))
		if g.world.surface_at(q) == "sand" and g.world.surface_at(q + Vector2(5, 0)) == "sand" and not g.world.blocked(q, 0.5) and not g.world.blocked(q + Vector2(4, 0), 0.8):
			sand = q
			break
	await at(sand)
	var before: int = g.prints._next
	var steps: int = p.model.feet.landings
	push(1, 0)
	await ticks(50)
	push(0, 0)
	var marks := posmod(g.prints._next - before, GroundTouch.MAX)
	steps = p.model.feet.landings - steps
	ok(marks >= 3 and absi(marks - steps) <= 1, "une empreinte dans le sable à chaque pas (%d pour %d pas)" % [marks, steps])
	var mat: ShaderMaterial = g._decor.decor_material()
	ok(int(mat.get_shader_parameter("tread_count")) > 0, "le décor sait où il marche")


# ————————————————————————— Le port —————————————————————————

func _grue() -> void:
	g._debug_command(["time 11"])
	var c: Dictionary = g.port.gantries[0]
	var spot := Vector2.INF
	for x: float in [-7.5, 7.5]:
		for y: float in [7.4, 7.2, 4.6]:
			var q: Vector2 = c.pos + Vector2(x, y) + Vector2(1.2, 0)
			if spot == Vector2.INF and not g.world.blocked(q, 0.4) and not g.port.cab_at(q).is_empty() and q.distance_to(g.port.harbor.gangway_foot(0)) > 3.0:
				spot = q
	await at(spot, PI)
	await press("action")
	ok(g.days.scene == "ladder", "il va à l'échelle")
	var top := 0.0
	var t := 0.0
	var before_dark := 0.0
	while g.port.cab.is_empty() and t < 2.0:
		await ticks(1)
		t += 1 / 60.0
		top = maxf(top, p.model.global_position.y - g._floor_y)
		if g.port.cab.is_empty():
			before_dark = jumped
	ok(t < 1.1 and top > 0.8, "aux commandes en %.2f s, après %.1f m d'échelle" % [t, top])
	ok(before_dark < STEP, "sans saut avant le fondu (%.2f m au plus)" % before_dark)
	await ticks(20)
	push(0, -1)
	await ticks(50)
	var view: Dictionary = g._port_view._gantries[0]
	ok((view.lamp as Node3D).get_parent() != null and absf(float(view.tz) - float(c.z)) < 0.6, "le chariot suit en douceur (%.2f m d'écart)" % absf(float(view.tz) - float(c.z)))
	push(0, 0)
	await ticks(100)
	ok(absf(float(view.tz) - float(c.z)) < 0.02, "et s'arrête pile au même endroit")
	fresh()
	await press("horn")
	ok(g.port.cab.is_empty() and g.days.scene == "ladder", "il redescend")
	t = await until(func() -> bool: return g.days.scene == "", 2.0)
	await ticks(3)
	ok(t >= 0.0 and t < 1.1 and Vector2(p.model.global_position.x, p.model.global_position.z).distance_to(p.pos2) < 0.5, "au pied de la grue en %.2f s" % t)


func _passerelle() -> void:
	var harbor: Harbor = g.port.harbor
	g._debug_command(["time 10"])
	await at(harbor.gangway_foot(0) + Vector2(0, -8), PI / 2.0)
	# Le temps qu'elle finisse de se poser.
	await until(func() -> bool: return not g._port_view._planks.is_empty() and g._port_view._planks[0] == 0.0, 8.0)
	await ticks(30)
	var plank: Node3D = g._port_view._gangways[0]
	var flat := plank.rotation.z
	ok(plank.visible and absf(flat) > 0.05, "la passerelle est posée")
	var heard: Array = []
	var was: Callable = g._port_view.on_chain
	g._port_view.on_chain = func(q: Vector2) -> void:
		heard.append(q)
		was.call(q)
	var worst := 0.0
	g.clock.hour = 12.24
	var left := await until(func() -> bool: return harbor.ships[0].state == "leaving", 14.0)
	var before := plank.position
	for i in 110:
		await ticks(1)
		worst = maxf(worst, plank.position.distance_to(before))
		before = plank.position
	ok(left >= 0.0 and heard.size() == 1, "le navire part : la chaîne remonte la passerelle")
	ok(absf(plank.rotation.z) < 0.03 and plank.visible, "à plat contre la coque, elle part avec lui")
	ok(worst < 0.25, "sans saut (%.2f m par image au plus)" % worst)


# ————————————————————————— La rue —————————————————————————

func _banc() -> void:
	await at(Vector2(104.0, 93.0), PI / 2.0)
	var free: Array = g.npcs.seats.filter(func(q: Dictionary) -> bool: return (q.pos as Vector2).distance_to(p.pos2) < 60.0) if g.npcs.get("seats") != null else []
	if free.is_empty():
		ok(false, "un banc")
		return
	free.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector2).distance_to(p.pos2) < (b.pos as Vector2).distance_to(p.pos2))
	var seat: Dictionary = free[0]
	await at(g.world.nearest_node(seat.pos).pos)
	var n: Npc = null
	for k: Npc in g.npcs.npcs:
		if k.state == Npc.State.WALK and not k.police and k.get_meta("gang", "") == "":
			n = k
			break
	if n == null:
		ok(false, "un passant")
		return
	n.pos2 = seat.pos + Vector2.from_angle(seat.facing) * 0.9
	await ticks(20)
	# On lit la figurine telle qu'elle est dessinée : une fois l'image faite, pas entre deux calculs.
	await process_frame
	var worst := 0.0
	var last := Vector2(n.model.global_position.x, n.model.global_position.z)
	g.npcs._sit(n, g.npcs.seats.find(seat), 20.0)
	for i in 60:
		await ticks(1)
		await process_frame
		var now := Vector2(n.model.global_position.x, n.model.global_position.z)
		worst = maxf(worst, now.distance_to(last))
		last = now
	ok(n.model.sit > 0.9, "il s'assoit")
	ok(worst < 0.12, "à reculons, sans saut (%.2f m par image au plus)" % worst)
	fresh()
	worst = 0.0
	last = Vector2(n.model.global_position.x, n.model.global_position.z)
	g.npcs._leave_seat(n)
	n.state = Npc.State.WALK
	for i in 60:
		await ticks(1)
		await process_frame
		var now := Vector2(n.model.global_position.x, n.model.global_position.z)
		worst = maxf(worst, now.distance_to(last))
		last = now
	ok(worst < 0.12 and n.model.sit < 0.1, "et se relève de même (%.2f m)" % worst)


func _parapluie() -> void:
	await at(Vector2(104.0, 93.0), PI / 2.0)
	var n: Npc = g.npcs.npcs.filter(func(k: Npc) -> bool: return k.state == Npc.State.WALK and g.npcs._idler(k) and k.id_number() % 10 < 6)[0]
	n.pos2 = p.pos2 + Vector2(1.6, 0.6)
	await ticks(4)
	g._debug_command(["weather rain"])
	g.weather.rain = 0.9
	var small := 9.0
	var wide := 0.0
	for i in 90:
		await ticks(1)
		if n.model._canopy:
			small = minf(small, n.model._canopy.scale.x)
			wide = maxf(wide, n.model._canopy.scale.x)
	ok(small < 0.6 and wide > 0.9, "il se déploie (%.2f puis %.2f)" % [small, wide])
	g._debug_command(["weather clear"])
	g.weather.rain = 0.0
	await ticks(3)
	ok(n.model._umbrella.visible, "il ne disparaît pas d'un coup")
	await ticks(60)
	ok(not n.model._umbrella.visible, "secoué, puis replié")


func _agent(where: Vector2) -> Npc:
	var o: Npc = g.npcs.add_officer(where, 990 + randi() % 9, true)
	o.facing = (p.pos2 - where).angle()
	return o


func _halte() -> void:
	await at(Vector2(104.0, 93.0), PI / 2.0)
	g.hands._halt_t = 0.0
	var o := _agent(p.pos2 + Vector2(-7.0, 0.5))
	await ticks(10)
	g.police.crime("robbery", p.pos2)
	var t := await until(func() -> bool: return o.model.hands().what == "halt", 1.5)
	ok(t >= 0.0, "l'agent tend le bras : « Halte ! » (%.2f s après)" % t)
	var here := o.pos2
	await ticks(20)
	ok(o.pos2.distance_to(here) > 0.5, "sans s'arrêter de courir")
	g.police.clear()
	# (Sinon il reprend la poursuite dans la partie suivante, où l'on arrive encore sonné par son taser.)
	g.npcs.remove(o)
	await until(func() -> bool: return p.stun_time <= 0.0, 4.0)


func _abri() -> void:
	# Contre un mur au nord, dans une rue du Vieux-Carillon.
	var wall := Vector2.INF
	for q: Vector2 in [Vector2(86, 80), Vector2(90, 79), Vector2(83, 67), Vector2(90, 62)]:
		if wall == Vector2.INF and g.world.interior_at(q) == null and not g.world.blocked(q, 0.42):
			wall = q
	await at(wall, -PI / 2.0)
	g.police.alarm("robbery", p.pos2)
	await ticks(50)
	ok(p.cover and p.model.crouch > 0.9, "accroupi contre le mur")
	var face := -p.model.global_rotation.y
	ok(absf(angle_difference(face, (-p.cover_dir).angle())) < 0.9, "l'épaule au mur, tourné vers la rue")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	g.police.clear()


func _fumigene() -> void:
	await at(Vector2(104.0, 93.0), 0.0)
	g._debug_command(["give smoke"])
	if not p.weapons.has("smoke"):
		p.weapons.append("smoke")
	p.ammo["smoke"] = 3
	p.weapon = "smoke"
	await ticks(40)
	var clouds: int = g.police.smoke.clouds.size()
	Input.action_press("attack")
	await ticks(2)
	Input.action_release("attack")
	ok(p.model.hands().what == "toss", "le bras part en arrière")
	ok(g.police.smoke.clouds.size() == clouds + 1, "le nuage compte tout de suite, comme avant")
	await ticks(12)
	var flying: Array = g.effects._live.filter(func(e: Dictionary) -> bool: return e.has("can"))
	ok(flying.size() == 1, "la boîte est en l'air")
	var hits := 0
	for i in 60:
		await ticks(1)
		hits = maxi(hits, int(flying[0].hits))
	ok(hits == 3, "elle rebondit deux fois et roule")
	p.weapon = "fists"


func _velo() -> void:
	await at(Vector2(104.0, 93.0), 0.0)
	g._debug_command(["board velo 90"])
	await ticks(30)
	var v := p.vehicle
	ok(v.model._foot > 0.9 and v.model._driver.foot_down > 0.9, "à l'arrêt, un pied par terre")
	await press("action")
	await until(func() -> bool: return p.vehicle == null and not p.acting, 2.0)
	await ticks(30)
	v.fallen = true
	await ticks(50)
	ok(v.model._fall > 0.95, "le vélo est couché")
	fresh()
	await press("action")
	var raised := false
	var t := 0.0
	while p.vehicle != v and t < 2.0:
		await ticks(1)
		t += 1 / 60.0
		raised = raised or p.model.hands().what == "raise"
	ok(raised and t < 1.4, "il le relève et monte dessus en %.2f s" % t)
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	push(1, 0)
	await ticks(50)
	push(0, 0)
	ok(v.model._foot < 0.1, "les pieds sur les pédales en roulant")
	await press("action")
	await until(func() -> bool: return p.vehicle == null and not p.acting, 3.0)


func _ralenti() -> void:
	await at(Vector2(104.0, 93.0), 0.0)
	g._debug_command(["board berline 90"])
	await ticks(20)
	var shake := 0.0
	var smoke := 0
	var last: float = p.vehicle.model.body.position.y
	for i in 90:
		await ticks(1)
		shake = maxf(shake, absf(p.vehicle.model.body.position.y - last))
		last = p.vehicle.model.body.position.y
		smoke = maxi(smoke, g.effects._live.size())
	ok(shake > 0.0005 and shake < 0.02, "le moteur au ralenti fait trembler la caisse (%.1f mm)" % (shake * 1000.0))
	ok(smoke > 0, "le pot fume")


func _rideau() -> void:
	var site: Dictionary = {}
	for id: String in g.heists.order:
		if id.contains("quais"):
			site = g.heists.sites[id]
			break
	var r: Rect2 = g.heists.door_rect(site, "gate")
	await at(r.get_center() + Vector2(0, 5.0), -PI / 2.0)
	await ticks(40)
	var told: Array = []
	var was: Callable = g._heist_view.on_swing
	g._heist_view.on_swing = func(kind: String, q: Vector2, hard: bool) -> void:
		told.append(kind)
		was.call(kind, q, hard)
	site.alarm = true
	site.shutter_t = 0.01
	await ticks(4)
	var f: Dictionary = g._heist_view._falls.get(String(site.id), {})
	ok(not f.is_empty() and (f.node as Node3D).scale.y < 0.3, "le rideau part du linteau")
	await ticks(60)
	f = g._heist_view._falls[String(site.id)]
	ok(absf((f.node as Node3D).scale.y - 1.0) < 0.01 and told.has("shutter"), "il frappe le sol et se cale")
	site.shutter = false
	g.heists.version += 1
	await ticks(5)
