extends SceneTree
## Joueur simulé pour l'argent (étape 37), dans le vrai jeu : achète, dépose, fait livrer une voiture, la repeint,
## se fait arrêter, sauvegarde et relit. Affiche ✓ ou ✗ à chaque étape.
## godot --headless --path . -s tools/preview/money_run.gd

var g: Node
var bad := 0


func _initialize() -> void:
	_run()


func ok(what: bool, text: String) -> void:
	print(("  ✓ " if what else "  ✗ ") + text)
	bad += 0 if what else 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await ticks(20)
	while g.get("player") == null:
		await process_frame
	g.saves = SaveManager.new("user://money_run.json")
	var m: MoneyGame = g.money_side
	var p: Player = g.player
	# On repart de rien, même si une partie a été reprise.
	if p.vehicle:
		g._exit_vehicle()
	for old: Dictionary in m.cars.list.duplicate():
		m._put_away(old)
	m.cars.list.clear()
	m.eco.from_save({})
	p.money = 100
	p.dirty = 3000
	g._debug_command(["sign laverie"])
	await ticks(5)
	ok(g._context().size() == 2 and "Laverie" in g._context()[1], "pancarte de la laverie : %s" % str(g._context()))
	g._do_action()
	ok(g.deals.is_open and paused, "le menu s'ouvre")
	m._buy_shop("laverie")
	ok(m.eco.has("laverie") and p.dirty == 1500 and not paused, "laverie achetée en argent sale")
	g._do_action()
	m._deposit("laverie")
	ok(p.dirty == 0 and m.eco.owned.laverie.stock == 1500.0, "1 500 € à la lessive")
	m.close()
	g._debug_command(["tpin laverie"])
	await ticks(70)
	ok(m.eco.owned.laverie.till > 0.0, "la caisse se remplit pendant qu'on joue (%.2f €)" % m.eco.owned.laverie.till)
	p.weapon = "fists"
	p.give_weapon("bat", 0)
	p.weapon = "bat"
	ok(g._robbable_keeper() == null, "on ne braque pas sa propre boutique")
	p.weapon = "fists"
	# Une voiture : achat, livraison, conduite.
	g._debug_command(["tpin concession"])
	await ticks(10)
	p.money = 30000
	m._buy_car("berline")
	var c := m.cars.out()
	var v := m.vehicle_of(c)
	ok(p.money == 24000 and v != null and v.pos2.distance_to(p.pos2) < 40.0, "berline achetée, garée à %.0f m" % (v.pos2.distance_to(p.pos2) if v else -1.0))
	ok(v != null and not g.world.blocked(v.pos2, 0.9), "à une place libre")
	g.player.pos2 = v.pos2 + v.left_side() * 1.8
	g._enter(v)
	ok(p.vehicle == v and v.kind == "own", "au volant")
	# Atelier.
	v.damage(9.0, v.pos2 + v.forward * 3.0)
	var hurt := v.health
	v.place(m.bay.get_center(), -PI / 2.0)
	await ticks(3)
	ok(g._context().size() == 2 and g._context()[0] == "Atelier", "sur la dalle : %s" % str(g._context()))
	g._do_action()
	ok(g.deals.is_open, "menu de l'atelier")
	var page: Dictionary = g.deals._page
	var fix: Dictionary = page.rows.filter(func(r): return r.get("key") == "fix")[0]
	var cash := p.money
	fix.run.call()
	ok(hurt < 100.0 and p.vehicle.health == 100.0 and p.money < cash, "réparée : %.0f → %.0f %%, %d €" % [hurt, p.vehicle.health, cash - p.money])
	g.police.points = 60.0
	g.police.seen = false
	g.deals.refresh()
	var paint: Dictionary = g.deals._page.rows.filter(func(r): return r.get("key") == "paint")[0]
	paint.run.call()
	ok(g.police.stars == 0 and p.vehicle.color.is_equal_approx(Color(m.CARS.COLORS[m._shade][1])), "repeinte, la police l'a perdue")
	var engine: Dictionary = g.deals._page.rows.filter(func(r): return r.get("key") == "engine")[0]
	var top: float = p.vehicle.spec.max_speed
	engine.run.call()
	ok(p.vehicle.spec.max_speed > top and m.cars.out().tune.engine == 1, "moteur préparé")
	m.close()
	# Sauvegarde et relecture : même voiture, même commerce.
	g._save()
	var s: Dictionary = g.saves.load_game()
	ok(s.fortune.cars.size() == 1 and s.fortune.cars[0].tune.engine == 1 and s.driving == p.vehicle.id and s.fortune.economy.owned.has("laverie"), "partie sauvegardée et relue")
	g._do_action()
	g.deals._page.rows.filter(func(r): return r.get("key") == "out")[0].run.call()
	ok(p.vehicle == null and not paused, "descendu depuis le menu de l'atelier")
	await ticks(2)
	# Arrestation.
	p.dirty = 800
	p.money = 10000
	g.police.points = float(g.RULES.WANTED_STEPS[2])
	g._busted = 0.0
	await ticks(60 * 4)
	ok(p.dirty == 0 and p.money == 10000 - 350, "arrêté à 3 étoiles : argent sale saisi, 350 € d'amende (reste %d €)" % p.money)
	ok(m.cars.list[0].state == "pound" and m.vehicle_of(m.cars.list[0]) == null, "voiture à la fourrière")
	await ticks(60)
	var fee := MyCars.fee(m.cars.list[0])
	m.call_car(m.cars.list[0].id)
	ok(m.cars.list[0].state == "out" and p.money == 9650 - fee, "récupérée par téléphone pour %d €" % fee)
	# Détruite : l'assurance.
	m.vehicle_of(m.cars.list[0]).health = 0.0
	await ticks(80)
	ok(m.cars.list[0].state == "lost", "détruite : à l'assurance (%d €)" % MyCars.fee(m.cars.list[0]))
	# Se cacher chez soi.
	g._debug_command(["sign laverie"])
	await ticks(5)
	g.police.points = 60.0
	g.police.seen = false
	g._do_action()
	var hide: Array = g.deals._page.rows.filter(func(r): return r.get("key") == "hide")
	ok(hide.size() == 1, "cachette proposée")
	if hide.size() == 1:
		hide[0].run.call()
		await create_timer(1.5, true).timeout
		ok(g.police.stars == 0 and not paused, "une heure plus tard, plus d'étoiles")
	g._open_phone(2)
	ok(g.phone._body.get_child_count() > 10, "téléphone : onglet Affaires")
	g.phone._tab = 3
	g.phone._build()
	ok(g.phone._body.get_child_count() >= 2, "téléphone : onglet Garage")
	g.phone.close()
	print("%d problème(s)" % bad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://money_run.json"))
	quit()
