extends "res://tools/preview/rencontres.gd"
## Les grandes banques (étape 41, lot D), filmées : passer la porte, voler un badge et se changer, l'échelle des égouts, le
## coffre qui saute, la police qui entre.
## xvfb-run … -s tools/preview/banques.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]

const Bank := "banque_plage"

var h: Heists
var site: Dictionary
var hall: Dictionary


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	h = g.heists
	for id: String in ids:
		out = dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		RenderingServer.render_loop_enabled = false
		push(0, 0)
		g.police.clear()
		h.cooldowns.clear()
		g._debug_command(["weather clear"])
		if p.vehicle:
			p.vehicle = null
		p.weapon = "fists"
		p.health = 100.0
		Settings.cam_zoom = 0.85 * zoom
		await call("_s_" + id)
		print("fini %s %d" % [id, n])
	quit()


## DRY=1 en --headless : la scène sans image, avec ce que fait chacun autour du joueur (pour la régler en une minute).
func shoot(frames: int) -> void:
	if not dry:
		await super(frames)
		return
	for i in frames:
		await process_frame
		if n % 30 == 0:
			var line := []
			for q: Npc in g.npcs.npcs:
				if q.visible and q.alive and g.world.halls.at(p.pos2) >= 0 and g.world.halls.together(q.pos2, p.pos2) and q.pos2.distance_to(p.pos2) < 16.0:
					var f: Dictionary = g.npcs.fright._of.get(q, {})
					line.append("%s (%.0f %.0f) %s%s%s" % [q.person_name, q.pos2.x - p.pos2.x, q.pos2.y - p.pos2.y, Npc.State.keys()[q.state], " " + q.model.hands().work if q.model.hands().work != "" else "", " " + f.phase if not f.is_empty() else ""])
			print("%.1f s  santé %d  héros %s œuvre %s vu par %s %.2f | %s" % [n / 60.0, p.health, p.pos2, g.heists.work.get("what", "") if g.get("heists") else "", site.get("seen_by", ""), site.get("heat", 0.0), " ; ".join(line)])
		n += 1


func _bank(id: String, hour: float, at := Vector2.INF) -> void:
	site = h.sites[id]
	hall = g.world.halls.behind(id)
	g._debug_command(["time %f" % hour])
	put(site.street + Vector2(0, 3.0) if at == Vector2.INF else at, -PI / 2.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.street)
	if g.world.halls.at(p.pos2) >= 0:
		g.halls.settle(hall, true)
	for i in 50:
		await process_frame
	n = 0


func stroll(to: Vector2, close := 0.35, limit := 240) -> void:
	for i in limit:
		if p.pos2.distance_to(to) < close:
			break
		var way: Vector2 = (g.world.halls.toward(p.pos2, to) - p.pos2).normalized()
		push(way.x, way.y)
		await shoot(1)
	push(0, 0)
	await shoot(4)


func _s_porte() -> void:
	await _bank(Bank, 11.0)
	await shoot(12)
	push(0, -1)
	await shoot(48)
	push(0, 0)
	await shoot(30)
	push(0, 1)
	await shoot(44)
	push(0, 0)
	await shoot(16)


func _s_badge() -> void:
	await _bank(Bank, 11.0, h.sites[Bank].origin + Vector2(22.6, 18.4))
	var clerk: Npc = site.staff.filter(func(q: Npc) -> bool: return q.has_meta("badge"))[0]
	clerk.pos2 = site.origin + Vector2(24.6, 18.4)
	clerk.facing = 0.0
	clerk.set_meta("leg", 2)
	clerk.set_meta("stay", 3.0)
	await _settle(4)
	await shoot(10)
	await stroll(clerk.pos2 - Vector2(0.95, 0), 0.2, 40)
	await press("action")
	await shoot(34)
	await stroll(site.origin + Vector2(25.2, 16.6), 0.3, 60)
	await until(func() -> bool: return clerk.pos2.y < site.origin.y + 13.0, 200)
	await stroll(h.door_rect(site, "staff_door").get_center() + Vector2(0, 0.95), 0.3)
	if not h.door_open(site, "staff_door"):
		await press("action")
		await shoot(24)
	await stroll(h.spy.point(site, "lockers"), 0.5)
	await press("action")
	await shoot(70)


func _s_egouts() -> void:
	await _bank("banque_biscuit", 22.5, h.sites["banque_biscuit"].hatch_out + Vector2(0.3, 1.05))
	p.tools = ["crowbar"]
	await _settle(4)
	await shoot(8)
	await press("action")
	await shoot(90)
	await press("action")
	await shoot(46)
	await stroll(h.spy.point(site, "panel"), 0.5)
	await press("action")
	await shoot(100)


func _s_charge() -> void:
	await _bank(Bank, 12.0, h.sites[Bank].origin + Vector2(15.0, 7.9))
	p.tools = ["charge"]
	# En tenue de la maison, caméras coupées : personne ne se doute de rien.
	g.halls.dress_up("bank", site)
	site.cams_off = true
	p.health = 900.0
	h._open_staff(site)
	await _settle(8)
	await shoot(10)
	await press("action")
	await until(func() -> bool: return h.work.is_empty(), 400)
	await stroll(site.origin + Vector2(19.6, 10.4), 0.4)
	await until(func() -> bool: return h.door_open(site, "vault_door"), 400)
	await shoot(150)
	# Il va voir la salle : le public court dehors, les gardes arrivent.
	await stroll(site.origin + Vector2(15.0, 10.4), 0.5)
	await shoot(120)
	await stroll(site.loot[1].pos + Vector2(0, 0.7), 0.4)
	await press("action")
	await shoot(40)


## Pris en train de crocheter la porte du personnel, sous les yeux du garde.
func _s_pris() -> void:
	await _bank("banque_biscuit", 11.0, h.sites["banque_biscuit"].origin + Vector2(18.0, 18.4))
	p.tools = ["picks"]
	p.health = 900.0
	await _settle(8)
	await shoot(20)
	await stroll(h.door_rect(site, "staff_door").get_center() + Vector2(0, 0.95), 0.3)
	await press("action")
	await shoot(90)
	# Repéré : il lâche tout et file vers la sortie.
	await press("roll")
	await stroll(site.origin + Vector2(15.0, 20.2), 0.5, 200)
	await shoot(120)


func _s_centrale() -> void:
	await _bank("banque_mirabelle", 11.0, h.sites["banque_mirabelle"].origin + Vector2(22.0, 29.0))
	await stroll(site.origin + Vector2(19.0, 24.0), 0.5)
	await stroll(site.origin + Vector2(38.0, 25.0), 0.5)
	await shoot(20)
