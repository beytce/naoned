extends "res://tools/preview/encounters_run.gd"
## Joueur simulé des banques (étape 41, lot D), avec les vrais boutons : passer la porte, l'infiltration de jour, l'entrée
## par les égouts la nuit, et le coup bruyant (guichetier, charge, police qui entre). Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/bank_run.gd -- [door,quiet,sewer,loud]

const SCENES := ["door", "quiet", "sewer", "loud"]
const BANK := "banque_plage"

var h: Heists
var site: Dictionary
var hall: Dictionary
var spy: Infiltration


func _run() -> void:
	seed(12)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("halls") == null:
		await process_frame
	g.saves = SaveManager.new("user://bank_run_%d.json" % OS.get_process_id())
	p = g.player
	h = g.heists
	spy = h.spy
	g.streets.asleep = true
	thin()
	await ticks(20)
	g._debug_command(["weather clear"])
	for id: String in SCENES:
		if on(id):
			print(id)
			g.police.clear()
			p.health = 100.0
			p.weapon = "fists"
			p.loot = {"jewels": 0, "cash": 0, "gold": 0}
			h.cooldowns.clear()
			g._debug_command(["time 11"])
			await call("_" + id)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://bank_run_%d.json" % OS.get_process_id()))
	quit(0 if bad == 0 else 1)


func _to_bank(id: String, hour: float) -> void:
	site = h.sites[id]
	hall = g.world.halls.behind(id)
	g._debug_command(["time %f" % hour])
	p.pos2 = site.street + Vector2(0, 1.4)
	p.facing = -PI / 2.0
	g.camera.snap(p.pos2)
	await ticks(30)


## Marche par la salle, en contournant les meubles.
func stroll(to: Vector2, close := 0.35, limit := 25.0, run := false) -> float:
	var t := 0.0
	if run:
		await press("sprint")
	while t < limit:
		if p.pos2.distance_to(to) < close:
			break
		var way: Vector2 = (g.world.halls.toward(p.pos2, to) - p.pos2)
		way = way.normalized() * (1.0 if p.pos2.distance_to(to) > 1.0 else 0.55)
		push(way.x, way.y)
		await ticks(1)
		t += dt()
	push(0, 0)
	await ticks(6)
	return t if t < limit else -1.0


func dt() -> float:
	return 1.0 / Engine.physics_ticks_per_second


func enter() -> float:
	push(0, -1)
	var t := await until(func() -> bool: return g.halls.inside(), 5.0)
	await until(func() -> bool: return g.halls.phase == "", 2.0)
	push(0, 0)
	return t


## Tient la manette pendant un geste.
func work(limit := 60.0) -> bool:
	var t := 0
	while not h.work.is_empty() and t < limit / dt():
		var hand := h.touch()
		if hand:
			var turn := clampf((hand.goal - hand.value) * 14.0, -1.0, 1.0) if hand.kind == "dial" else 0.0
			push(turn if absf(turn) > 0.05 else 0.0, 0)
			if hand.kind in ["drill", "cut"]:
				if hand.value < hand.goal:
					Input.action_press("action")
				else:
					Input.action_release("action")
			elif hand.in_zone() and t % 4 == 0:
				Input.action_press("action")
			elif t % 4 == 2:
				Input.action_release("action")
		await ticks(1)
		t += 1
	Input.action_release("action")
	push(0, 0)
	await ticks(3)
	return h.work.is_empty()


func act(what: String) -> bool:
	var c := h._choice(p, g._interior)
	if c.get("what", "") != what:
		print("  · attendu %s, proposé %s, à %s" % [what, c.get("text", "rien"), p.pos2 - site.origin])
		return false
	await press("action")
	return await work()


func _door() -> void:
	await _to_bank(BANK, 11)
	var out := p.pos2
	var open := 1.0
	push(0, -1)
	var t := 0.0
	var jump := 0.0
	var was: Vector2 = p.pos2
	while t < 5.0 and not (g.halls.inside() and g.halls.phase == ""):
		await ticks(1)
		t += dt()
		var moved := p.pos2.distance_to(was)
		if moved > 1.0:
			jump = g.halls.iris.open
		open = minf(open, g.halls.iris.open)
		was = p.pos2
	push(0, 0)
	ok(g.halls.inside() and t < 2.5, "entré dans la banque en %.1f s" % t)
	ok(jump < 0.05, "le changement se fait dans le noir (%.2f)" % jump)
	ok(g._interior == site.it and g.camera.focus.distance_to(p.pos2) < 6.0, "la caméra est dans la salle")
	await ticks(20)
	ok(site.staff.size() == 4 and g.halls.iris.open >= 1.0, "les employés sont là, l'image est rouverte")
	await stroll(site.origin + Vector2(15, 17.5))
	ok(p.street.distance_to(site.street) < 0.1 and g.world.halls.at(p.pos2) >= 0, "pour la ville, il est devant la porte")
	await stroll(site.origin + Vector2(15, 20.4))
	push(0, 1)
	t = await until(func() -> bool: return not g.halls.inside(), 4.0)
	await until(func() -> bool: return g.halls.phase == "", 2.0)
	await ticks(10)
	push(0, 0)
	await ticks(12)
	ok(t >= 0.0 and p.pos2.distance_to(out) < 4.5 and not g.world.blocked(p.pos2, 0.3), "ressorti sur son trottoir en %.1f s (%.1f m)" % [t, p.pos2.distance_to(out)])
	ok(g._interior == null, "dehors")


func _quiet() -> void:
	await _to_bank(BANK, 11)
	h.recall({})
	p.tools = []
	ok(await enter() >= 0.0, "il entre")
	await stroll(site.origin + Vector2(22.2, 18.2))
	# L'employé au badge vient dans le hall : on le suit par derrière.
	var clerk: Npc = site.staff.filter(func(n: Npc) -> bool: return n.has_meta("badge"))[0]
	var t := await until(func() -> bool: return clerk.pos2.distance_to(site.origin + Vector2(24.6, 18.4)) < 0.6 and clerk.vel2.length() < 0.2, 60.0)
	ok(t >= 0.0, "l'employé au badge vient dans le hall (%.0f s)" % t)
	await stroll(clerk.pos2 - Vector2.from_angle(clerk.facing) * 0.95, 0.25, 4.0)
	ok(await act("badge") and site.badge, "badge pris par derrière")
	ok(not site.alarm, "personne n'a rien vu")
	# Il attend que l'employé soit reparti, puis passe la porte du personnel.
	await until(func() -> bool: return clerk.pos2.y < site.origin.y + 12.0, 15.0)
	await stroll(h.door_rect(site, "staff_door").get_center() + Vector2(0, 0.95))
	if not h.door_open(site, "staff_door"):
		ok(await act("handle"), "le badge ouvre la porte du personnel")
	await stroll(spy.point(site, "lockers"), 0.6)
	ok(not site.alarm, "dans le vestiaire (jauge %.2f)" % site.heat)
	ok(await act("guise") and p.disguise == "bank", "en tenue d'employé")
	ok(p.look.get("outfit", "") == "vest" and p.look.get("hair_style", "") == g.halls.own_look().get("hair_style", ""), "la tenue change, pas la coiffure")
	await stroll(site.origin + Vector2(15.0, 7.7))
	var dir: Npc = site.director
	t = await until(func() -> bool: return dir.pos2.x > site.origin.x + 14.0, 45.0)
	ok(t >= 0.0, "le directeur part au café (%.0f s)" % t)
	await until(func() -> bool: return dir.pos2.x > site.origin.x + 20.0, 15.0)
	await stroll(spy.point(site, "computer"), 0.7)
	ok(await act("copy") and site.code, "code copié pendant le café")
	await stroll(h.door_rect(site, "vault_door").get_center() + Vector2(0, 1.0))
	ok(await act("combo") and h.door_open(site, "vault_door"), "le coffre s'ouvre au code")
	for l: Dictionary in site.loot:
		if site.alarm:
			break
		await stroll(l.pos + Vector2(0, 0.6), 0.5)
		await act("grab")
	ok(p.loot_total() > 5000, "%d € dans le sac (alarme : %s)" % [p.loot_total(), site.alarm])
	if site.alarm:
		return
	await stroll(h.door_rect(site, "tech_door").get_center() + Vector2(0, 0.95))
	if not h.door_open(site, "tech_door"):
		ok(await act("handle"), "le badge ouvre le local technique")
	await stroll(spy.point(site, "hatch"), 0.5)
	await press("action")
	t = await until(func() -> bool: return not g.halls.inside() and g.halls.phase == "", 4.0)
	ok(t >= 0.0 and p.pos2.distance_to(site.hatch_out) < 2.0, "ressorti par la plaque d'égout, sans une alarme")
	await ticks(6)
	print("  · ", p.model.hands().what, " ", g.halls._sink, " ", p.model.position.y, " sol ", g._ground_at(p.pos2))
	ok(p.model.hands().what != "ladder" and g.halls._sink == 0.0 and p.model.position.y > g._ground_at(p.pos2) - 0.2, "debout sur le trottoir")
	p.pos2 += Vector2(0, 62)
	await ticks(10)
	ok(p.disguise == "" and p.look.get("outfit", "") != "vest", "loin de la banque, il a retiré la tenue")


func _sewer() -> void:
	await _to_bank("banque_biscuit", 23)
	p.tools = ["crowbar", "scope"]
	p.pos2 = site.hatch_out + Vector2(0.4, 1.1)
	await ticks(20)
	ok(await act("hatch") and site.hatch, "plaque soulevée")
	await press("action")
	var low := 0.0
	var t := 0.0
	while t < 4.0 and not (g.halls.inside() and g.halls.phase == ""):
		await ticks(1)
		t += dt()
		low = minf(low, g.halls._sink)
	ok(g.halls.inside() and low < -1.2, "descendu par l'échelle (%.1f s, %.1f m)" % [t, low])
	await stroll(spy.point(site, "panel"), 0.6)
	ok(await act("mute") and site.mute, "alarme et faisceaux débranchés")
	ok(not range(site.lasers.size()).any(func(i: int) -> bool: return h.beam(site, i).on), "plus aucun faisceau")
	await stroll(h.door_rect(site, "tech_door").get_center() + Vector2(0, -0.9))
	ok(await act("handle") and h.door_open(site, "tech_door"), "de l'intérieur, la porte s'ouvre à la poignée")


func _loud() -> void:
	await _to_bank("banque_plage", 12)
	p.tools = ["charge"]
	p.weapons = ["fists", "pistol"]
	p.ammo["pistol"] = 60
	await enter()
	await stroll(site.origin + Vector2(15, 15.0))
	p.weapon = "pistol"
	p.model.set_weapon("pistol")
	await ticks(20)
	var clerk: Npc = site.staff[0]
	ok(clerk.has_meta("cowed") and clerk.model.hands().work == "cower", "arme sortie : les guichetiers se baissent")
	var t := await until(func() -> bool: return site.alarm, 18.0)
	ok(t >= 0.0 and g.police.stars >= 3, "alarme en %.1f s, %d étoiles" % [t, g.police.stars])
	for n: Npc in site.guards:
		n.state = Npc.State.KNOCKED
		n.timer = 9999.0
	# La porte du personnel ouverte (badge du garde), jusqu'au coffre, et la charge.
	h._open_staff(site)
	await stroll(h.door_rect(site, "vault_door").get_center() + Vector2(0, 1.0), 0.4, 25.0, true)
	ok(await act("plant"), "charge posée")
	await stroll(site.origin + Vector2(4.0, 7.6), 0.5, 6.0, true)
	t = await until(func() -> bool: return h.door_open(site, "vault_door"), 8.0)
	ok(t >= 0.0 and site.blown, "le coffre a sauté")
	# Les agents passent la porte de la rue et entrent.
	var cops := func() -> Array: return g.npcs.npcs.filter(func(n: Npc) -> bool: return n.police and n.alive and g.world.halls.at(n.pos2) >= 0)
	t = 0.0
	while t < 70.0 and cops.call().is_empty():
		p.health = 100.0
		await ticks(5)
		t += 5 * dt()
	ok(not cops.call().is_empty(), "la police entre dans la banque (%.0f s)" % t)
	for i in 300:
		p.health = 100.0
		await ticks(1)
	var near: Array = cops.call()
	ok(not near.is_empty() and near.any(func(n: Npc) -> bool: return n.pos2.y < site.origin.y + 20.0), "%d agent(s) dans la salle, ils avancent" % near.size())
	# Il file par les égouts : eux ressortent par la porte.
	p.pos2 = spy.point(site, "hatch")
	await ticks(4)
	p.health = 100.0
	await press("action")
	await until(func() -> bool: return not g.halls.inside() and g.halls.phase == "", 4.0)
	ok(not g.halls.inside(), "enfui par les égouts")
	t = 0.0
	while t < 40.0 and not cops.call().is_empty():
		p.health = 100.0
		await ticks(5)
		t += 5 * dt()
	ok(cops.call().is_empty(), "les agents sont ressortis (%.0f s)" % t)
