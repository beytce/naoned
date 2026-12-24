extends SceneTree
## Joueur simulé pour les casses (étape 38), dans le vrai jeu et avec les vrais boutons : une banque de niveau 3 la nuit,
## crochets, coffre à l'oreille, butin, revente, sauvegarde. Affiche ✓ ou ✗ à chaque étape.
## godot --headless --path . -s tools/preview/heist_run.gd

var g: Node
var h: Heists
var p: Player
var site: Dictionary
var bad := 0


func _initialize() -> void:
	_run()


func ok(what: bool, text: String) -> void:
	print(("  ✓ " if what else "  ✗ ") + text)
	bad += 0 if what else 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func press(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)
	await ticks(2)


func calm() -> void:
	for n: Npc in site.guards:
		n.state = Npc.State.KNOCKED
		n.timer = 9999.0
	site.heat = 0.0


## Tient la manette pendant un geste, jusqu'au bout (faux au bout de 60 s).
func work() -> bool:
	var t := 0
	while not h.work.is_empty() and t < 3600:
		var hand := h.touch()
		if hand:
			var turn := clampf((hand.goal - hand.value) * 14.0, -1.0, 1.0) if hand.kind == "dial" else 0.0
			Input.action_release("move_left")
			Input.action_release("move_right")
			if absf(turn) > 0.05:
				Input.action_press("move_right" if turn > 0 else "move_left", absf(turn))
			if hand.kind in ["drill", "cut"]:
				if hand.value < hand.goal:
					Input.action_press("action")
				else:
					Input.action_release("action")
			elif hand.in_zone() and t % 4 == 0:
				Input.action_press("action")
			elif t % 4 == 2:
				Input.action_release("action")
		calm()
		await physics_frame
		t += 1
	for a in ["action", "move_left", "move_right"]:
		Input.action_release(a)
	await ticks(3)
	return t < 3600


func _run() -> void:
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await ticks(20)
	while g.get("player") == null:
		await process_frame
	g.saves = SaveManager.new("user://heist_run.json")
	h = g.heists
	p = g.player
	site = h.sites["banque_carillon"]
	if p.vehicle:
		g._exit_vehicle()
	h.recall({})
	h.cooldowns.clear()
	p.loot = {"jewels": 0, "cash": 0, "gold": 0}
	p.dirty = 5000
	p.tools = []
	p.weapon = "fists"
	# Les tuyaux chez La Fouine.
	g._debug_command(["time 22"])
	await ticks(10)
	g._debug_command(["fence"])
	await process_frame
	ok(g.shop.is_open, "La Fouine ouvre sa boutique")
	for t in ["picks", "scope", "big_bag"]:
		g._buy_tool(t)
	g._buy_tip("banque_carillon", "plan")
	ok(p.tools.size() == 3 and h.has_tip(site, "plan"), "outils et plan achetés, reste %d €" % p.dirty)
	g.shop.closed.emit()
	await ticks(5)
	# Devant la banque : la fiche, puis la serrure.
	g._debug_command(["tpsite banque_carillon fuse"])
	await ticks(30)
	ok(g.hud._card != null and g.hud._card.visible, "la fiche du coup s'affiche devant la porte")
	await press("action")
	ok(await work() and site.power_off > 0.0, "courant coupé")
	g._debug_command(["tpsite banque_carillon"])
	await ticks(20)
	calm()
	await press("action")
	await process_frame
	ok(h.touch() != null and g.hud.hands.visible, "serrure : le panneau des gestes s'ouvre (%s)" % str(g._context()))
	var at := p.pos2
	Input.action_press("move_down")
	await ticks(10)
	Input.action_release("move_down")
	ok(p.pos2.distance_to(at) < 0.05, "le stick ne fait pas marcher pendant le geste")
	await press("roll")
	ok(h.touch() == null and not g.hud.hands.visible, "Rond / Ctrl : on lâche tout")
	await press("action")
	ok(await work() and h.door_open(site, "gate"), "porte crochetée")
	Input.action_press("move_up")
	for i in 240:
		await physics_frame
		if g.world.halls.at(p.pos2) >= 0:
			break
	Input.action_release("move_up")
	await ticks(50)
	ok(g._interior == site.it and site.open == false, "dans la banque, la nuit (%s)" % str(p.pos2 - site.origin))
	p.pos2 = h.door_rect(site, "staff_door").get_center() + Vector2(0, 0.8)
	await ticks(3)
	calm()
	await press("action")
	ok(await work() and h.door_open(site, "staff_door"), "porte de service crochetée")
	p.pos2 = h.door_rect(site, "vault_door").get_center() + Vector2(0, 1.1)
	await ticks(3)
	calm()
	await press("action")
	ok(await work() and h.door_open(site, "vault_door"), "coffre ouvert à l'oreille")
	for l: Dictionary in site.loot:
		p.pos2 = l.pos
		await ticks(3)
		await press("action")
		await work()
	ok(p.loot_total() > 5000 and not site.alarm, "butin : %d €, aucune alarme" % p.loot_total())
	g._save()
	var s := SaveManager.parse(FileAccess.get_file_as_string("user://heist_run.json"))
	ok(s.version == SaveManager.VERSION and s.heists.done.banque_carillon == 1 and s.heists.tips.is_empty() and s.heists_wait.has("banque_carillon"), "partie sauvegardée et relue (le tuyau a servi)")
	# La Fouine n'est plus collé à la banque des Quais.
	var f: Npc = g.npcs.npcs.filter(func(n): return n.has_meta("fence"))[0]
	ok(f.pos2.distance_to(h.sites["banque_quais"].fuse) > 30.0, "La Fouine à %.0f m du boîtier de la banque" % f.pos2.distance_to(h.sites["banque_quais"].fuse))
	print("%d étape(s) en échec" % bad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://heist_run.json"))
	quit()
