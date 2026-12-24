extends "res://tools/preview/encounters_run.gd"
## Joueur simulé du lot C (étape 41) : les secours arrivent-ils vraiment, font-ils leur travail, repartent-ils ? Les badauds,
## la vidéo, les caméras et la radio répondent-ils ? Affiche ✓ ou ✗.
## godot --headless --fixed-fps 15 --path . -s tools/preview/rescue_run.gd -- [scènes]

const SCENES := ["wreck", "burning", "medic", "tow", "film", "grab", "scare", "cams", "camshot", "radio", "siren"]
## Une rue calme du Vieux-Carillon, un bout de quai.
const STREET := Vector2(104.0, 93.0)

var rs: RescueSide
var _last: RescueUnit


func _run() -> void:
	seed(9)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("rescue") == null:
		await process_frame
	g.saves = SaveManager.new("user://rescue_run_%d.json" % OS.get_process_id())
	p = g.player
	rs = g.rescue
	g.streets.asleep = true
	thin()
	g.npcs.crowd = 0.35
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for id: String in SCENES:
		if on(id):
			print(id)
			rs.reset()
			g.police.clear()
			p.health = 100.0
			await call("_" + id)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Une voiture sur la chaussée, à quelques mètres du joueur.
func _car_near(from: Vector2, style := "citadine", gap := 8.0) -> Vehicle:
	var n: Dictionary = g.world.net.nearest(from)
	var at_: Vector2 = n.point
	var dir: Vector2 = n.dir
	for k: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0]:
		var q := at_ + dir * k + dir.orthogonal() * 1.6
		if g.world.net.on_street(q, 0.0) and not g.world.blocked(q, 1.6):
			at_ = q
			break
	var v: Vehicle = g._add_vehicle({"id": "essai%d" % g.vehicles.size(), "kind": "extra", "style": style, "color": "#b6452c", "name": "la voiture", "x": at_.x, "y": at_.y, "heading": rad_to_deg(dir.angle())})
	# Le joueur sur le trottoir d'à côté ; à défaut, sur la chaussée.
	var stood := false
	for a in 72:
		var c := at_ + Vector2.from_angle(a * TAU / 24.0) * (gap + 3.0 * (int(a / 24.0) % 2))
		if not g.world.blocked(c, 0.5) and g.world.clear_path(c, at_, 0.1) and (a >= 48 or not g.world.net.on_street(c, 0.5)):
			p.pos2 = c
			stood = true
			break
	if not stood:
		ok(false, "une place pour le joueur près de la voiture")
	p.facing = (at_ - p.pos2).angle()
	g.camera.snap(p.pos2)
	await ticks(4)
	return v


## Attend que l'équipe ait fini ; écrit quand elle passe d'une étape à l'autre.
func _until_done(kind: String, limit: float) -> Dictionary:
	var t := 0.0
	var seen := {}
	var last := ""
	var was := Vector2.INF
	var jump := 0.0
	while t < limit:
		await ticks(1)
		t += 1.0 / 60.0
		var u: RescueUnit = rs.units.get(kind)
		if u == null:
			if not seen.is_empty():
				print("  · fini à %.1f s (%s)" % [t, "renoncé : " + _last.gave_up if _last.gave_up != "" else "parti"])
				seen["end"] = t
				break
			continue
		_last = u
		if u.v and is_instance_valid(u.v):
			if was != Vector2.INF:
				jump = maxf(jump, u.v.pos2.distance_to(was))
			was = u.v.pos2
		if u.phase in ["drive", "leave"] and fmod(t, 4.0) < 1.0 / 60.0:
			print("  · %.0f s en route %s v %.1f reste %.0f ; %s" % [t, Vector2i(u.v.pos2), u.v.speed, u.pilot.left(), str(u.v.ai_controls).left(60)])
			var hits := []
			for i in u.v.get_slide_collision_count():
				var o := u.v.get_slide_collision(i).get_collider()
				hits.append("%s %s" % [o, (o.pos2 - u.v.pos2) if "pos2" in o else ""])
			var near := []
			for o: Vehicle in g.vehicles:
				if o != u.v and o.pos2.distance_to(u.v.pos2) < 13.0:
					near.append("%s %s cap %.1f v %.1f %s" % [o.id, Vector2i((o.pos2 - u.v.pos2).round()), o.heading, o.speed, "IA" if not o.driver.is_empty() else "vide"])
			print("  · autour (cap %.1f dodge %.1f large %.1f) : " % [u.v.heading, u.pilot._dodge, u.pilot._wide], near)
			if not hits.is_empty():
				print("  · contact ", hits, " cap %.2f joueur %s" % [u.v.heading, p.pos2 - u.v.pos2])
		var now := u.phase + ("/" + String(u.get_meta("step")) if u.phase == "work" and u.has_meta("step") else "")
		if now != last:
			last = now
			seen[now] = t
			print("  · %.1f s : %s (à %.0f m du but, %.1f m/s)" % [t, now, u.v.pos2.distance_to(u.target), u.v.speed])
	seen["jump"] = jump
	await ticks(3)
	return seen


func _wreck() -> void:
	var v := await _car_near(STREET)
	v.health = 0.0
	v.burnt = true
	v.blaze = 1.0
	var r := await _until_done("fire", 75.0)
	ok(r.has("work/spray"), "les pompiers arrivent et arrosent (%.0f s)" % float(r.get("work/spray", -1)))
	ok(is_instance_valid(v) and v.blaze <= 0.0, "le feu est éteint")
	ok(r.has("leave"), "ils remontent et repartent")
	ok(float(r.jump) < 0.5, "le camion ne saute jamais (%.2f m au plus par tour)" % float(r.jump))
	print("  · badauds : ", rs.crowd.watchers.size())


func _burning() -> void:
	var v := await _car_near(STREET)
	v.health = 0.0
	v.fire = -1.0
	rs.start("fire", v, v.pos2)
	await ticks(60)
	v.fire = -20.0
	v.fire = 0.0
	# (Le feu couve plus longtemps, pour qu'ils aient le temps d'arriver.)
	var t := 0.0
	while t < 40.0 and is_instance_valid(v) and v.burning:
		await ticks(1)
		t += 1.0 / 60.0
		if rs.units.has("fire") and String(rs.units.fire.get_meta("step", "")) != "spray":
			v.fire = minf(v.fire, 2.0)
		if fmod(t, 2.0) < 1.0 / 60.0:
			print("  · %.0f s feu %.1f, camion : %s" % [t, v.fire, "%s %s à %.0f m" % [rs.units.fire.phase, rs.units.fire.get_meta("step", ""), rs.units.fire.v.pos2.distance_to(v.pos2)] if rs.units.has("fire") else "aucun"])
			if rs.units.has("fire"):
				var u = rs.units.fire
				print("    ", Vector2i(u.v.pos2), " v %.1f reste %.0f " % [u.v.speed, u.pilot.left()], str(u.v.ai_controls).left(70), " but ", Vector2i(u.pilot.path[-1]) if "path" in u.pilot and not u.pilot.path.is_empty() else "")
	ok(is_instance_valid(v) and not v.burnt and v.fire < 0.0, "prise à temps, la voiture n'explose pas (%.0f s) %s" % [t, [v.burnt, v.fire] if is_instance_valid(v) else "disparue"])


func _medic() -> void:
	await at(STREET)
	var n: Npc = g.npcs.add_worker(g.world.free_spot(p.pos2 + Vector2(5, 0)), Npc.LOOKS.random(RandomNumberGenerator.new()), "Passant")
	await ticks(4)
	g.npcs.hurt(n, 999.0, n.pos2 + Vector2(1, 0), false, 0.0, false)
	var r := await _until_done("medic", 80.0)
	ok(r.has("work/care"), "l'ambulance arrive et le soigne (%.0f s)" % float(r.get("work/care", -1)))
	ok(r.has("work/load") and not is_instance_valid(n), "le blessé part sur la civière")
	ok(r.has("leave") and float(r.jump) < 0.5, "elle repart sans jamais sauter (%.2f m)" % float(r.jump))


func _tow() -> void:
	var v := await _car_near(STREET)
	v.health = 0.0
	v.burnt = true
	var r := await _until_done("tow", 100.0)
	ok(r.has("work/lever"), "la dépanneuse accroche l'épave (%.0f s)" % float(r.get("work/lever", -1)))
	ok(r.has("leave") and not is_instance_valid(v), "l'épave est emmenée")
	ok(float(r.jump) < 0.5, "elle ne saute jamais (%.2f m)" % float(r.jump))


func _bystander(gap: float) -> Npc:
	await at(STREET)
	var q := p.pos2
	for a in 24:
		var c := p.pos2 + Vector2.from_angle(a * TAU / 24.0) * gap
		if not g.world.blocked(c, 0.5) and g.world.clear_path(c, p.pos2, 0.3):
			q = c
			break
	var n: Npc = g.npcs.add_worker(q, Npc.LOOKS.random(RandomNumberGenerator.new()), "Passant")
	n.remove_meta("worker")
	n.state = Npc.State.IDLE
	n.timer = 30.0
	await ticks(4)
	return n


func _film() -> void:
	var n := await _bystander(11.0)
	p.weapon = "fists"
	p.mask_on = false
	rs.crowd.crime_seen("gunfire", p.pos2, true)
	ok(not rs.crowd.filmer.is_empty(), "quelqu'un sort son téléphone")
	await ticks(int(60 * 7.5))
	ok(g.police.identified and g.police.stars > 0, "la vidéo le fait reconnaître (%d étoile)" % g.police.stars)
	g.police.clear()
	if is_instance_valid(n):
		g.npcs.remove(n)


func _grab() -> void:
	await _bystander(9.0)
	p.weapon = "fists"
	rs.crowd.crime_seen("gunfire", p.pos2, true)
	var f: Npc = rs.crowd.filmer.get("n")
	ok(f != null, "quelqu'un filme")
	if f == null:
		return
	var t := await walk(func() -> Vector2: return f.pos2, 1.5, 5.0, true)
	ok(t >= 0.0 and g._context()[1] == "Prendre le téléphone", "tout près : « Prendre le téléphone » (%s)" % str(g._context()))
	await press("action")
	await ticks(30)
	ok(rs.crowd.filmer.is_empty() and not g.police.identified, "plus de vidéo")


func _arm() -> void:
	if not p.weapons.has("pistol"):
		p.weapons.append("pistol")


func _scare() -> void:
	await _bystander(9.0)
	_arm()
	p.ammo["pistol"] = 12
	p.weapon = "pistol"
	rs.crowd.crime_seen("gunfire", p.pos2, true)
	var f: Npc = rs.crowd.filmer.get("n")
	if f == null:
		ok(false, "quelqu'un filme")
		return
	p.facing = (f.pos2 - p.pos2).angle()
	Input.action_press("aim")
	await ticks(70)
	Input.action_release("aim")
	ok(rs.crowd.filmer.is_empty(), "visé, il lâche son téléphone et se sauve")
	p.weapon = "fists"


func _cam() -> Dictionary:
	var best := {}
	for c: Dictionary in rs.cams.list:
		if best.is_empty() or (c.pos as Vector2).distance_to(STREET) < (best.pos as Vector2).distance_to(STREET):
			best = c
	return best


func _cams() -> void:
	print("  · %d caméras : %s" % [rs.cams.list.size(), str(rs.cams.list.map(func(c: Dictionary) -> Vector2i: return Vector2i(c.pos)))])
	ok(rs.cams.list.size() >= 5, "plusieurs carrefours sont filmés")
	var c := _cam()
	if c.is_empty():
		return
	await at((c.at as Vector2) + Vector2.from_angle(c.yaw) * 9.0)
	for n: Npc in g.npcs.npcs.duplicate():
		if n.state != Npc.State.FIXED:
			g.npcs.remove(n)
	p.mask_on = false
	c.phase = 0.0
	rs.cams._t = 0.0
	c.dir = c.yaw
	g.police.crime("gunfire", p.pos2)
	ok(rs.cams.reports.size() == 1, "le crime est dans son champ")
	await ticks(60 * 3)
	ok(g.police.stars > 0 and g.police.identified, "le central réagit : %d étoile(s)" % g.police.stars)
	g.police.seen = false
	await ticks(90)
	ok(float(c.see) > 0.8 and g.police.last_known.distance_to(p.pos2) < 2.0, "elle le suit pendant la poursuite")


func _camshot() -> void:
	var c := _cam()
	if c.is_empty():
		return
	await at((c.at as Vector2) + Vector2.from_angle(c.yaw) * 8.0)
	p.ammo["pistol"] = 20
	_arm()
	p.weapon = "pistol"
	p.facing = ((c.at as Vector2) - p.pos2).angle()
	await ticks(10)
	await press("attack")
	await ticks(12)
	ok(float(c.broken) > 0.0, "une balle la met hors service")
	ok(not rs.cams.sees(c, p.pos2), "elle ne voit plus rien")
	p.weapon = "fists"


func _radio() -> void:
	var v := await _car_near(STREET, "berline", 5.0)
	g._enter_vehicle(v) if g.has_method("_enter_vehicle") else g.gestures.board(v)
	await ticks(70)
	ok(p.vehicle == v and rs.radio.on(), "la radio s'allume (%s)" % str(rs.radio.station().get("name", "—")))
	var seen := {}
	for i in 6:
		seen[rs.radio.index] = true
		await press("radio")
		await ticks(8)
	ok(seen.size() == 6, "cinq stations et le silence (%s)" % str(seen.keys()))
	rs.radio._switch(1)
	rs.news("explosion")
	await until(func() -> bool: return rs.radio._said.has("explosion"), 50.0)
	ok(rs.radio.line.begins_with("Flash info") or rs.radio._said.has("explosion"), "le flash parle de l'explosion")
	g._exit_vehicle()
	await ticks(60)
	ok(not rs.radio.on() and rs.radio._level < 0.05, "à pied, elle s'éteint")


func _siren() -> void:
	var v := await _car_near(STREET, "ambulance", 5.0)
	g.gestures.board(v)
	await ticks(110)
	ok(p.vehicle == v, "le joueur prend le volant de l'ambulance")
	await press("horn")
	await ticks(5)
	ok(v.siren, "le klaxon allume la sirène")
	await press("horn")
	await ticks(5)
	ok(not v.siren, "et la coupe")
	g._exit_vehicle()
