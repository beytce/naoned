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
	p.weapons = ["fists", "pistol"]
	p.ammo["pistol"] = 60
	p.weapon = "pistol"
	p.model.set_weapon("pistol")
	for q: Npc in site.guards:
		q.state = Npc.State.KNOCKED
		q.timer = 999.0
	h._open_staff(site)
	await _settle(8)
	await shoot(10)
	await press("action")
	await shoot(58)
	await stroll(site.origin + Vector2(20.4, 7.7), 0.4)
	p.facing = PI
	await until(func() -> bool: return h.door_open(site, "vault_door"), 160)
	await shoot(70)
	await stroll(site.loot[1].pos + Vector2(0, 0.7), 0.4)
	await press("action")
	await shoot(40)


func _s_centrale() -> void:
	await _bank("banque_mirabelle", 11.0, h.sites["banque_mirabelle"].origin + Vector2(22.0, 29.0))
	await stroll(site.origin + Vector2(19.0, 24.0), 0.5)
	await stroll(site.origin + Vector2(38.0, 25.0), 0.5)
	await shoot(20)
