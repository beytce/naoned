extends "res://tools/preview/rencontres.gd"
## La réception de la bastide (étape 41, lot D), filmée : le service, le trousseau, le bureau, la cave et la prune, la panique.
## xvfb-run … -s tools/preview/bastide.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]

var tale
var gala: Gala


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	g.rescue.asleep = true
	for id: String in ids:
		out = dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		await _open(id, zoom)
		await call("_b_" + id)
		print("fini %s %d" % [id, n])
	quit()


func _open(id: String, zoom: float) -> void:
	RenderingServer.render_loop_enabled = false
	push(0, 0)
	g.strangers.reset()
	g.police.clear()
	g._debug_command(["weather clear"])
	g._debug_command(["time 21.5"])
	p.weapon = "fists"
	p.health = 100.0
	var h: Dictionary = g.world.halls.behind("bastide")
	var door: Vector2 = h.back.street
	put(door + Vector2(0, 5), -PI / 2.0)
	g.camera.snap(p.pos2)
	for x: float in [-45.0, 45.0, 0.0]:
		for y: float in [-45.0, 45.0, 0.0]:
			g._decor.build_around(door + Vector2(x, y))
	for i in 40:
		await process_frame
	g.strangers.start("seraphin", 1 if id == "service" else 2)
	tale = g.strangers.tale
	Settings.cam_zoom = 0.62 * zoom
	if id != "service":
		p.pos2 = h.back.landing + Vector2(0, -2.0)
		g.halls.settle(h, true)
		g.halls.crossed.emit(h, true, "back")
		gala = tale.gala
	g.camera.snap(p.pos2)
	for i in 30:
		await process_frame


func at(q: Array) -> Vector2:
	return gala.at(q)


## DRY=1 en --headless : la scène sans image, avec ce que voit et fait chacun (pour la régler en une minute).
func shoot(frames: int) -> void:
	if not dry:
		await super(frames)
		return
	for i in frames:
		await process_frame
		if n % 30 == 0 and gala:
			var line := []
			for d: Dictionary in gala.guards:
				var off: Vector2 = d.n.pos2 - p.pos2
				line.append("garde %s " % d.n.pos2 + "%.1f m cap %.2f vers lui %.2f calme %s arrêt %.1f œil %.2f %s%s%s" % [off.length(), d.n.facing, (-off).angle(), tale.calm(d.n), d.stay, d.eye, "voit " if g.world.clear_sight(d.n.pos2, p.pos2) else "", Npc.State.keys()[d.n.state], " " + d.n.model.hands().work])
			for q: Npc in [gala.chef] + gala.waiters.map(func(d: Dictionary) -> Npc: return d.n):
				line.append("%.0f m %s" % [q.pos2.distance_to(p.pos2), q.model.hands().work])
			print("%.1f s  force %s panique %s | %s" % [n / 60.0, tale.forcing(), gala.get("red"), " ; ".join(line)])
		n += 1


## Marche dans la salle en contournant les meubles, en filmant.
func roam(q: Vector2, near := 0.4, limit := 160) -> void:
	for i in limit:
		if p.pos2.distance_to(q) < near:
			break
		var d: Vector2 = (g.world.halls.toward(p.pos2, q) - p.pos2).normalized()
		d *= 1.0 if p.pos2.distance_to(q) > 1.2 else 0.6
		push(d.x, d.y)
		await shoot(1)
	push(0, 0)


func hop(q: Vector2, look := -PI / 2.0) -> void:
	put(q, look)
	g.camera.snap(q)
	for i in 20:
		await process_frame


func _b_service() -> void:
	for i in 40:
		push(0, -1)
		await shoot(1)
		if tale.gala and tale.gala.inside() and g.halls.phase == "":
			break
	push(0, 0)
	gala = tale.gala
	await shoot(8)
	await roam(at(gala.s.pass) + Vector2(0.4, 0.1), 0.8)
	await press("action")
	await shoot(24)
	for k in 3:
		for i in 200:
			if gala.next_to_serve() != Vector2.INF:
				break
			await process_frame
		await roam(gala.next_to_serve(), 1.55, 220)
		await press("action")
		await shoot(26)


func _b_trousseau() -> void:
	await hop(gala.host.pos2 + Vector2(3.0, 2.0))
	for k in 4:
		for i in 200:
			if gala._back > 3.4:
				break
			await process_frame
		await roam(gala.host.pos2 - Vector2.from_angle(gala.host.facing) * 0.95, 0.35, 60)
		if gala.behind_host():
			await press("action")
			await shoot(60)
		if not gala.keys:
			break
	await shoot(20)


func _b_bureau() -> void:
	gala.keys = false
	await hop(at([7.7, 11.8]))
	await roam(at(gala.s.study_door), 0.45)
	await press("action")
	await shoot(26)
	await roam(at(gala.s.desk) + Vector2(0, 0.3), 0.4)
	await press("action")
	await shoot(80)


func _b_cave() -> void:
	tale.study_open = true
	tale.code = true
	await hop(at([27.3, 11.4]))
	await roam(at(gala.s.cellar_door), 0.5)
	await press("action")
	await shoot(20)
	for i in 160:
		var hand: HeistTouch = g.coups.touch()
		if hand == null:
			break
		var k := i % 24
		push(1.0 if k < 3 and hand.tried.has(hand.sel) else 0.0, 0)
		if k == 8:
			Input.action_press("action")
		elif k == 11:
			Input.action_release("action")
		await shoot(1)
	push(0, 0)
	await shoot(14)
	await roam(at(gala.s.plinth) + Vector2(0, 0.35), 0.5)
	await press("action")
	await shoot(52)
	await roam(at([30.2, 8.6]), 0.6)
	await roam(at([28.0, 12.6]), 0.6)
	await roam(gala.h.back.landing + Vector2(0, -2.0), 0.5, 200)
	await shoot(10)


## Le vigile est à trois mètres : il entend la serrure, se retourne, et toute la maison le sait.
func _b_prise() -> void:
	tale.study_open = true
	tale.code = true
	await hop(at([27.3, 11.4]))
	await roam(at(gala.s.cellar_door), 0.5)
	await press("action")
	for i in 200:
		if not tale.forcing() and i > 8:
			break
		await shoot(1)
	push(0, 0)
	await shoot(44)
	# Il file par les cuisines.
	p.health = 300.0
	await roam(at([28.0, 12.6]), 0.7, 90)
	await roam(gala.h.back.landing + Vector2(0, -2.0), 0.5, 160)
	await shoot(20)


func _b_panique() -> void:
	await hop(at([12.0, 13.0]))
	await shoot(10)
	gala.raise(p.pos2)
	await shoot(110)
