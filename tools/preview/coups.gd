extends "res://tools/preview/banques.gd"
## Les nouveaux coups (étape 41, lot D), filmés : le crochet de la dépanneuse, le distributeur arraché, le fourgon blindé,
## une villa la nuit, la bastide.
## xvfb-run … -s tools/preview/coups.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


func _gas(way: Vector2, frames: int) -> void:
	push(way.x, way.y)
	await shoot(frames)
	push(0, 0)


func _to(to: Vector2, close := 0.35, limit := 150) -> void:
	for i in limit:
		if p.pos2.distance_to(to) < close:
			break
		var way := (to - p.pos2).normalized()
		push(way.x, way.y)
		await shoot(1)
	push(0, 0)
	await shoot(3)


func _s_atm() -> void:
	var c: CoupSide = g.coups
	g._debug_command(["time 17.6"])
	c.trial("atm", "laverie")
	var truck: Vehicle = g.vehicles[-1]
	var a: Dictionary = c.tow.atms.filter(func(x: Dictionary) -> bool: return x.id == "laverie")[0]
	truck.place(a.pos + Vector2(4.6, 6.2), 0.0)
	put(a.pos + Vector2(-1.4, 2.6), 0.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in 60:
		await process_frame
	n = 0
	await shoot(8)
	await _to(truck.pos2 - truck.forward * 3.7 + Vector2(0, -0.7))
	await press("action")
	await shoot(16)
	await _to(a.pos + Vector2(0.1, 1.1))
	await press("action")
	await shoot(18)
	await _to(truck.pos2 + Vector2(0.4, -1.7))
	await press("action")
	await until(func() -> bool: return p.vehicle == truck, 90)
	await shoot(8)
	await _gas(Vector2(-1, 0.1), 16)
	await _gas(Vector2(1, 0.05), 40)
	for i in 6:
		if a.state != "up":
			break
		await _gas(Vector2(1, 0.05), 22)
	await _gas(Vector2(1, 0.12), 70)
	await shoot(50)
	await press("action")
	await until(func() -> bool: return p.vehicle == null, 60)
	await _to(a.body + Vector2(0.2, 1.0))
	await press("action")
	await shoot(110)


func _s_crochet() -> void:
	var c: CoupSide = g.coups
	g._debug_command(["time 10"])
	put(Vector2(104.0, 93.0), 0.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	c.trial("tow", "")
	var truck: Vehicle = g.vehicles[-1]
	var other: Vehicle = g.streets.car("garrigue", "#5f7d8c", truck.pos2 - truck.forward * 10.0, truck.heading, "la Garrigue")
	other.kind = "extra"
	put(truck.pos2 - truck.forward * 4.4 + truck.forward.orthogonal() * 1.2, 0.0)
	for i in 60:
		await process_frame
	n = 0
	await _to(truck.pos2 - truck.forward * 3.7 + truck.forward.orthogonal() * 0.7)
	await press("action")
	await shoot(16)
	await _to(other.pos2 + other.forward * 2.6 + other.forward.orthogonal() * 0.6)
	await press("action")
	await shoot(16)
	await _to(truck.pos2 - truck.forward * 3.4 + truck.forward.orthogonal() * 1.4)
	await press("action")
	await until(func() -> bool: return c.tow.work.is_empty(), 300)
	g._enter(truck, false)
	await _gas(truck.forward, 80)


func _convoy(id: String, at: Vector2) -> ConvoyUnit:
	var c: ConvoySide = g.coups.convoy
	c.wait = 0.0
	var b := c.stop_of(id)
	put(b.door + at, -PI / 2.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in 60:
		await process_frame
	for i in 12:
		if c.start(id, ""):
			break
		await process_frame
	return c.unit


func _s_sac() -> void:
	g._debug_command(["time 9.7"])
	var u := await _convoy("banque_quais", Vector2(-6.0, 1.6))
	n = 0
	await until(func() -> bool: return u.v.pos2.distance_to(p.pos2) < 26.0, 600)
	n = 0
	await until(func() -> bool: return u.phase == "work" and u._step == "inside", 700)
	await until(func() -> bool: return u.phase == "work" and u._step == "carry", 260)
	for i in 90:
		if not g.coups.convoy.bags.is_empty() or u.courier() == null:
			break
		var d := u.courier().pos2 - p.pos2
		push(d.normalized().x, d.normalized().y)
		if d.length() < 1.2:
			push(0, 0)
			p.facing = d.angle()
			await press("attack")
			await shoot(8)
		else:
			await shoot(1)
	push(0, 0)
	if not g.coups.convoy.bags.is_empty():
		await _to(g.coups.convoy.bags[0].at, 0.8, 40)
		await press("action")
	await shoot(70)


func _s_fourgon() -> void:
	g._debug_command(["time 11.2"])
	var u := await _convoy("banque_carillon", Vector2(-3.0, 9.0))
	n = 0
	await until(func() -> bool: return u.v.pos2.distance_to(p.pos2) < 24.0, 600)
	u.v.puncture(2)
	u.v.puncture(3)
	p.tools = ["charge"]
	await until(func() -> bool: return u.phase == "siege" and not u.crew.is_empty(), 200)
	await shoot(110)
	p.health = 100.0
	for x in u.crew:
		if is_instance_valid(x.npc):
			g.npcs.hurt(x.npc, 5.0, p.pos2, true)
	await shoot(24)
	var v := u.v
	put(v.pos2 - v.forward * 4.6 + v.forward.orthogonal() * 0.8, v.heading)
	await _to(v.pos2 - v.forward * 3.8)
	await press("action")
	await shoot(14)
	await _to(v.pos2 - v.forward * 11.0, 0.5, 60)
	p.facing = v.heading
	await until(func() -> bool: return v.get_meta("open", false), 160)
	await shoot(30)
	await _to(v.pos2 - v.forward * 3.8)
	for i in 5:
		await press("action")
		await shoot(16)
	await shoot(20)
