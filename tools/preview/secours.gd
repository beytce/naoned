extends "res://tools/preview/rencontres.gd"
## La rue réagit (étape 41, lot C), filmée : pompiers, ambulance, dépanneuse, quelqu'un qui filme, une caméra de rue, la radio.
## xvfb-run … -s tools/preview/secours.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]

const AT := Vector2(104.0, 93.0)

var rs: RescueSide
## DRY=1 (sans écran) : la scène se joue sans image et dit où en est l'équipe.


func shoot(frames: int) -> void:
	if not dry:
		await super(frames)
		return
	for i in frames:
		_hold_traffic()
		await process_frame
		if n % every == 0:
			for kind: String in rs.units:
				var u: RescueUnit = rs.units[kind]
				print("%3d %s %s %.1f k %d/%d vitesse %.1f à %.1f m, joueur %s" % [n / every, kind, u.phase, u.pt, u.pilot.k, u.pilot.path.size(), u.v.speed if is_instance_valid(u.v) else -1.0, u.v.pos2.distance_to(p.pos2) if is_instance_valid(u.v) else -1.0, p.pos2])
		n += 1


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	rs = g.rescue
	for id: String in ids:
		out = dir if ids.size() == 1 else dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		RenderingServer.render_loop_enabled = false
		push(0, 0)
		rs.reset()
		g.police.clear()
		g._debug_command(["weather clear"])
		g._debug_command(["time %f" % float({"cams": 10.5}.get(id, 10.5))])
		if p.vehicle:
			p.vehicle = null
		p.weapon = "fists"
		p.health = 100.0
		Settings.cam_zoom = 0.72 * zoom
		_go_to(AT)
		await call("_s_" + id)
		print("fini %s %d" % [id, n])
	quit()


func _go_to(at: Vector2) -> void:
	put(at, 0.0)
	g.camera.snap(at)
	for x: float in [-45.0, 45.0, 0.0]:
		for y: float in [-45.0, 45.0, 0.0]:
			g._decor.build_around(at + Vector2(x, y))


## Avance sans dessiner.
func skip(cond: Callable, limit: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in limit:
		if cond.call():
			break
		await process_frame


func _car(style := "citadine", gap := 7.5) -> Vehicle:
	var near: Dictionary = g.world.net.nearest(AT)
	var q: Vector2 = near.point
	var dir: Vector2 = near.dir
	for k: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0]:
		var c := (near.point as Vector2) + dir * k + dir.orthogonal() * 1.6
		if g.world.net.on_street(c, 0.0) and not g.world.blocked(c, 1.6):
			q = c
			break
	var v: Vehicle = g._add_vehicle({"id": "essai", "kind": "extra", "style": style, "color": "#b6452c", "name": "la voiture", "x": q.x, "y": q.y, "heading": rad_to_deg(dir.angle())})
	for a in 24:
		# (Le joueur au sud ou sur le côté : on voit la scène entière.)
		var c := q + Vector2.from_angle(PI / 2.0 + (a / 2 + 1) * (1 if a % 2 else -1) * TAU / 24.0) * gap
		if not g.world.blocked(c, 0.5) and g.world.clear_path(c, q, 0.1):
			put(c, (q - c).angle())
			break
	print("voiture en %s, joueur en %s" % [q, p.pos2])
	g.camera.snap(p.pos2)
	for i in 20:
		await process_frame
	return v


## L'équipe est déjà presque là (le trajet entier serait long à attendre).
func _soon(kind: String, metres: float) -> void:
	await skip(func() -> bool: return rs.units.has(kind) and (rs.units[kind] as RescueUnit).phase == "drive", 300)
	if not rs.units.has(kind):
		print("pas de ", kind)
		return
	var u: RescueUnit = rs.units[kind]
	u.pilot.k = maxi(1, u.pilot.path.size() - 1 - int(metres / 2.0))
	var spot: Array = u.pilot.place_at(u.pilot.k)
	u.v.place(spot[0], spot[1])
	u.v.speed = 8.0


func _s_fire() -> void:
	var v := await _car()
	# (Entre l'incendie et l'endroit où le camion s'arrête : on voit les deux.)
	var c := g.world.free_spot(v.pos2 + Vector2(-6.0, 5.0)) as Vector2
	put(c, (v.pos2 - c).angle())
	g.camera.snap(p.pos2)
	v.health = 0.0
	v.burnt = true
	v.blaze = 1.0
	await _soon("fire", 20.0)
	await till(func() -> bool: return not rs.units.has("fire") or (rs.units.fire as RescueUnit).phase == "leave", 1500)
	await shoot(50)


func _s_medic() -> void:
	await skip(func() -> bool: return false, 30)
	var one: Npc = g.npcs.add_worker(g.world.free_spot(p.pos2 + Vector2(4.5, -1.0)), look_of(), "Passant")
	await skip(func() -> bool: return false, 10)
	g.npcs.hurt(one, 999.0, one.pos2 + Vector2(1, 0), false, 0.0, false)
	await _soon("medic", 18.0)
	await till(func() -> bool: return not rs.units.has("medic") or (rs.units.medic as RescueUnit).phase == "leave", 1500)
	await shoot(60)


func look_of() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	return Npc.LOOKS.random(r)


func _s_tow() -> void:
	var v := await _car()
	v.health = 0.0
	v.burnt = true
	rs.start("tow", v, v.pos2)
	await _soon("tow", 26.0)
	await till(func() -> bool: return not rs.units.has("tow") or (rs.units.tow as RescueUnit).phase == "leave", 1500)
	await shoot(110)


func _s_film() -> void:
	await skip(func() -> bool: return false, 60)
	for i in 5:
		rs.crowd.crime_seen("gunfire", p.pos2, true)
		if not rs.crowd.filmer.is_empty():
			break
		await skip(func() -> bool: return false, 40)
	await shoot(110)
	if not rs.crowd.filmer.is_empty():
		var f: Npc = rs.crowd.filmer.n
		await to(func() -> Vector2: return f.pos2, 1.5, 90, false)
		await press("action")
		await shoot(60)


func _s_cams() -> void:
	var c := {}
	for o: Dictionary in rs.cams.list:
		if c.is_empty() or (o.pos as Vector2).distance_to(AT) < (c.pos as Vector2).distance_to(AT):
			c = o
	var at: Vector2 = g.world.free_spot((c.at as Vector2) + Vector2.from_angle(c.yaw) * 7.0)
	_go_to(at)
	_arm_pistol()
	await skip(func() -> bool: return false, 40)
	await shoot(90)
	g.police.crime("gunfire", p.pos2)
	await shoot(110)
	p.facing = ((c.at as Vector2) - p.pos2).angle()
	await press("attack")
	await shoot(70)


func _arm_pistol() -> void:
	if not p.weapons.has("pistol"):
		p.weapons.append("pistol")
	p.ammo["pistol"] = 30
	p.weapon = "pistol"


func _s_radio() -> void:
	g._debug_command(["board berline 90"])
	g.hud.visible = true
	await skip(func() -> bool: return false, 30)
	await shoot(50)
	await press("radio")
	await shoot(40)
	rs.news("explosion")
	rs.radio._next = 0.5
	await shoot(120)
