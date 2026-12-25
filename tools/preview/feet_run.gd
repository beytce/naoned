extends "res://tools/preview/parcours_run.gd"
## Les pieds à l'arrêt (retour du porteur), dans le vrai jeu : le joueur marche, s'arrête, se tourne, pousse un mur, parle ;
## la foule vit autour. On suit la semelle de chaque figurine à l'écran : arrêtée, elle ne glisse pas et ne marche pas sur
## place. Affiche ✓ ou ✗, et les pires glissades par rôle et par état.
## godot --headless --fixed-fps 60 --path . -s tools/preview/feet_run.gd -- [repos heros place banque port nuit scene]

const SOLE := Vector3(0.0, -0.171, 0.0)
var tally := {}
var _seen := {}


func _run() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("gestures") == null:
		await process_frame
	g.saves = SaveManager.new("user://feet_run_%d.json" % OS.get_process_id())
	p = g.player
	g.streets.asleep = true
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 17.0 and absf(q.y - g.camera.focus.y) < 12.5
	await ticks(40)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	for part: String in ["repos", "heros", "place", "banque", "port", "nuit", "scene"]:
		if on(part):
			tally = {}
			_seen = {}
			await call("_" + part)
			_report(part)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


## Suit chaque semelle pendant tant d'images.
func watch_feet(frames: int, hero_only := false) -> void:
	for f in frames:
		await process_frame
		_look("héros", p.model, p.glide.pos, p.vehicle == null)
		if hero_only:
			continue
		for n: Npc in g.npcs.npcs:
			if n.model.alive and n.seen and n.visible and n.alive and n.pos2.distance_to(p.pos2) < 19.0:
				_look("%s %s" % [n.model.role, Npc.State.keys()[n.state]], n.model, Vector2(n.model.global_position.x, n.model.global_position.z), n.state != Npc.State.KNOCKED)


func _look(who: String, m: CharacterModel, at: Vector2, good: bool) -> void:
	var key := m.get_instance_id()
	var w: Dictionary = _seen.get(key, {})
	var soles := []
	for t: Array in [[m.leg_l, m.shin_l], [m.leg_r, m.shin_r]]:
		soles.append(m.global_transform * (m.pivot.transform * (m.body.transform * (t[0].transform * (t[1].transform * SOLE)))))
	at = Vector2(m.global_position.x, m.global_position.z)
	var still: bool = w.has("at") and at.distance_to(w.at) < 0.25 / 60.0 * 1.2
	var calm: int = int(w.get("calm", 0)) + 1 if still else 0
	if good and m.sit < 0.01 and m.visible and calm > 12:
		var t: Dictionary = tally.get_or_add(who, {"frames": 0, "slip": 0.0, "worst": 0.0, "lift": 0, "who": {}})
		t.frames += 1
		t.who[key] = true
		# (Le dernier centimètre d'un pas, au moment où le pied se pose, en fait encore partie.)
		var steps_now: bool = m.get("feet") != null and m.feet.stepping()
		var busy: bool = steps_now or w.get("stepped", false)
		for i in 2:
			var d: Vector3 = soles[i] - (w.soles[i] as Vector3)
			var side := Vector2(d.x, d.z).length()
			if m.get("feet") != null and m.feet.raised(i):
				continue
			if side > 0.0025 and not busy:
				t.slip += side
				if OS.get_environment("TELL") != "" and side > 0.01:
					print("        %s pied %d : %.1f cm, calme %d, verrou %s, geste %s %s, vie %s" % [who, i, side * 100.0, calm, m.feet._k if m.get("feet") else "—", m.acts._phase if m.acts else "", m.tasks.work if m.tasks else "", m.life.waiting() if m.life else ""], " pas ", m.feet.steps if m.get("feet") else 0, " ancre ", m.feet._at[i] if m.get("feet") else 0, " semelle ", soles[i], " avant ", w.soles[i], " image ", Engine.get_process_frames())
				t.worst = maxf(t.worst, side)
			if absf(d.y) > 0.012 and not busy:
				t.lift += 1
	_seen[key] = {"at": at, "soles": soles, "calm": calm, "stepped": m.get("feet") != null and m.feet.stepping()}


func _report(part: String) -> void:
	var slip := 0.0
	var time := 0.0
	var rows := []
	for who: String in tally:
		var t: Dictionary = tally[who]
		slip += t.slip
		time += t.frames / 60.0
		if t.slip > 0.03 or t.lift > 3:
			rows.append([t.slip, "      %-22s %5.1f s à l'arrêt, %2d figurines, glissé %.2f m, au pire %.1f cm par image, %d battements" % [who, t.frames / 60.0, t.who.size(), t.slip, t.worst * 100.0, t.lift]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 9):
		print(r[1])
	ok(slip < 0.004 * time + 0.02, "%s : %.0f s de gens arrêtés, semelles qui glissent %.2f m en tout" % [part, time, slip])


## Personne ne touche à la manette pendant une minute : aucun pied ne bouge, quel que soit le petit geste d'attente.
func _repos() -> void:
	await at(Vector2(104, 93), 0.0)
	await watch_feet(60, true)
	var before: int = p.model.feet.steps
	var acts := {}
	for i in 60:
		await watch_feet(60, true)
		if p.model.life.waiting() != "":
			acts[p.model.life.waiting()] = p.model.feet.steps - before
	print("      gestes d'attente et pas faits jusque-là : ", acts)
	ok(p.model.feet.steps == before, "une minute sans rien toucher : %d pas sur place" % (p.model.feet.steps - before))


func _heros() -> void:
	await at(Vector2(104, 93), 0.0)
	await watch_feet(540, true)
	for way: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, -0.4), Vector2(0.3, -1)]:
		push(way.x, way.y)
		await watch_feet(26, true)
		push(0, 0)
		await watch_feet(100, true)
	for turn: float in [0.4, 1.6, -2.0, PI]:
		p.facing = turn
		await watch_feet(50, true)
	p.health = 20.0
	await watch_feet(120, true)
	p.health = 100.0


func _place() -> void:
	for q: Vector2 in [Vector2(104, 93), Vector2(104, 60), Vector2(336, 80)]:
		await at(q, 0.0)
		await ticks(60)
		_seen = {}
		await watch_feet(420)


func _banque() -> void:
	g._debug_command(["tpsite banque_carillon in"])
	await ticks(60)
	g.camera.snap(p.pos2)
	_seen = {}
	await watch_feet(480)


func _port() -> void:
	await at(Vector2(650, 190), 0.0)
	await ticks(90)
	_seen = {}
	await watch_feet(480)


func _nuit() -> void:
	g._debug_command(["time 22"])
	await at(Vector2(104, 60), 0.0)
	await ticks(60)
	_seen = {}
	await watch_feet(300)
	await at(Vector2(150, -60), 0.0)
	await ticks(60)
	_seen = {}
	await watch_feet(300)
	g._debug_command(["time 11"])


## Les imprévus de la rue : montés puis regardés sans s'en mêler.
func _scene() -> void:
	g.streets.asleep = false
	for id: String in ["snatch", "brawl", "tourist", "racket", "groom"]:
		await at(Vector2(104, 93) if id in ["snatch", "brawl", "racket"] else Vector2(40, 60), 0.0)
		g.streets.rng.seed = 11
		if g.streets.start(id, p.pos2):
			await ticks(30)
			_seen = {}
			await watch_feet(330)
			g.streets.stop()
	g.streets.asleep = true
