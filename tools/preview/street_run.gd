extends SceneTree
## Joueur simulé de l'étape 42, lot 2 (la rue réagit) : on tire, on fait exploser, on braque un passant, un conducteur, on tire
## chez un marchand, on laisse quelqu'un à terre ; qui réagit, quand, comment, et sans courir contre un mur.
## godot --headless --fixed-fps 60 --path . -s tools/preview/street_run.gd -- [tir souffle braquage caractere conducteur voiture marchand corps parole]

const NEEDS := {"tir": 9, "souffle": 9}
var g: Node
var p: Player
var bad := 0
var _n := 0


func _initialize() -> void:
	_go()


func ok(good: bool, what: String) -> void:
	print("  ", "✓ " if good else "✗ ", what)
	bad += 0 if good else 1


func _go() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("places") == null:
		await process_frame
	g.saves = SaveManager.new("user://essai_rue_%d.json" % OS.get_process_id())
	p = g.player
	for i in 30:
		await physics_frame
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	g.streets.asleep = true
	g.rescue.asleep = true
	var parts := Array(OS.get_cmdline_user_args())
	if parts.is_empty():
		parts = ["tir", "souffle", "braquage", "caractere", "conducteur", "voiture", "marchand", "corps", "parole"]
	for part: String in parts:
		print(part)
		await call("_" + part)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


func here(at: Vector2) -> void:
	if p.vehicle:
		g._exit_vehicle()
	p.pos2 = at
	p.vel2 = Vector2.ZERO
	p.stun_time = 0.0
	p.weapon = "fists"
	g.camera.snap(at)
	g._decor.build_around(at)
	g.npcs.street.dangers.clear()
	g.npcs.gather(at)
	g.traffic.fill(g.vehicles, at, true)
	g.police.clear()


func wait(t: float) -> void:
	for i in int(t * 60.0):
		p.health = 100.0
		await physics_frame


func gun() -> void:
	p.give_weapon("pistol", 60)
	p.weapon = "pistol"


func walker(at: Vector2, face := 0.0) -> Npc:
	var n := Npc.new(3000 + _n, at, "")
	_n += 1
	n.state = Npc.State.IDLE
	n.timer = 60.0
	n.facing = face
	n.brave = false
	g.npcs.npcs.append(n)
	g.npcs.add_child(n)
	return n


## Ce que fait la rue pendant `seconds` après `act`.
func _measure(at: Vector2, act: Callable, seconds: float, near: float) -> Dictionary:
	var st: StreetFear = g.npcs.street
	var who := {}
	for n: Npc in g.npcs.npcs:
		if n.alive and n.visible and not n.police and n.state != Npc.State.FIXED and not n.busy() and n.pos2.distance_to(at) < near:
			who[n] = {"t": -1.0, "seen": {}, "run": 0, "stuck": 0, "wall": not g.world.clear_sight(n.pos2, at), "from": n.pos2.distance_to(at), "was": n.pos2, "jump": 0.0}
	act.call()
	for i in int(seconds * 60.0):
		p.health = 100.0
		await physics_frame
		for n in who:
			if not is_instance_valid(n) or not n.alive:
				continue
			var w: Dictionary = who[n]
			var ph := st.phase(n)
			if ph != "" and ph != "wait":
				if w.t < 0.0:
					w.t = i / 60.0
				w.seen[ph] = true
			var gone: float = n.pos2.distance_to(w.was)
			if ph == "run":
				w.run += 1
				w.stuck += 1 if gone < 0.02 else 0
				if gone < 0.02 and int(w.stuck) == 15:
					w["where"] = "%s vers %s, tout droit %.1f, coincé %d, cause %s" % [n.pos2, st._of[n].get("goal", "?"), st._of[n].straight, st._of[n].jam, st._of[n].kind]
			# (Quelqu'un qui se lève d'un banc change de place d'un coup dans le jeu ; à l'image, il glisse : Npc.slip.)
			if n.seen and w.get("in_view", false) and gone < 20.0 and n.slip_t >= 1.0:
				w.jump = maxf(w.jump, gone)
			w.was = n.pos2
			w.in_view = n.seen
			w.end = n.pos2.distance_to(at)
	return who


func _tell(who: Dictionary, what: String) -> void:
	var all := who.values()
	var moved := all.filter(func(w: Dictionary) -> bool: return w.t >= 0.0)
	var times := moved.map(func(w: Dictionary) -> float: return w.t)
	times.sort()
	var kinds := {}
	for w in moved:
		for k in w.seen:
			kinds[k] = kinds.get(k, 0) + 1
	var run := 0
	var stuck := 0
	var jump := 0.0
	for w in moved:
		run += w.run
		stuck += w.stuck
		jump = maxf(jump, w.jump)
	print("    ", moved.size(), " sur ", all.size(), " réagissent, de ", times[0] if times else 0.0, " à ", times[-1] if times else 0.0, " s ; ", kinds, " ; sur place en courant ", 100 * stuck / maxi(run, 1), " % ; plus grand pas ", snappedf(jump, 0.01), " m")
	for n in who:
		if int(who[n].stuck) > 20 and is_instance_valid(n):
			print("      bloqué ", snappedf(who[n].stuck / 60.0, 0.1), " s vers ", (n.pos2 as Vector2).round(), " ", who[n].get("where", ""))
	ok(moved.size() >= 6, "%s : la rue réagit (%d)" % [what, moved.size()])
	ok(times.size() > 1 and float(times[-1]) - float(times[0]) > 0.3, "chacun à son moment")
	ok(kinds.size() >= 4, "et pas tous pareil (%d façons)" % kinds.size())
	ok(run == 0 or float(stuck) / run < 0.06, "personne ne court contre un mur (%d %% du temps)" % (100 * stuck / maxi(run, 1)))
	ok(jump < 0.5, "personne ne saute d'un endroit à l'autre (%.2f m)" % jump)


func _tir() -> void:
	var at := Vector2(104, 93)
	here(at)
	await wait(2.0)
	gun()
	p.facing = -PI / 2.0
	var who: Dictionary = await _measure(at, func() -> void: g._attack(), 16.0, 34.0)
	_tell(who, "un coup de feu")
	var near := who.values().filter(func(w: Dictionary) -> bool: return w.t >= 0.0 and w.from < 20.0)
	var away := near.filter(func(w: Dictionary) -> bool: return w.end > 14.0).size()
	ok(away >= near.size() * 0.6, "seize secondes après, la place s'est vidée (%d sur %d à plus de 14 m)" % [away, near.size()])


func _souffle() -> void:
	var at := Vector2(336, 80)
	here(at)
	await wait(2.0)
	_tell(await _measure(at + Vector2(9, 0), func() -> void: g.blow_up(at + Vector2(9, 0), true), 12.0, 50.0), "une explosion")


## Un passant ordinaire : mains en l'air, il donne son argent si l'on s'approche, il s'enfuit, il appelle.
func _braquage() -> void:
	var st: StreetFear = g.npcs.street
	var at: Vector2 = g.world.nearest_node(Vector2(104, 93)).pos
	here(at)
	await wait(0.5)
	var n: Npc = null
	for k in 60:
		n = walker(at + Vector2(6, 0), PI)
		if StreetFear.temper(n) < 0.5:
			break
		g.npcs.remove(n)
	for o: Npc in g.npcs.npcs.duplicate():
		if o != n and o.state != Npc.State.FIXED and o.pos2.distance_to(at) < 25.0:
			g.npcs._move_to(o, g.npcs._node_near(at, 45.0, 75.0))
	gun()
	p.facing = 0.0
	g._debug_aim = true
	var t := 0.0
	while not st.held(n) and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	ok(st.held(n) and t > 0.2 and t < 1.2, "visé, il s'arrête au bout de %.2f s" % t)
	await wait(0.6)
	ok(st.hands_up(n), "les mains en l'air")
	var had := p.dirty
	await wait(1.5)
	ok(p.dirty == had and st.held(n), "de loin, il attend, et ne donne rien")
	p.pos2 = n.pos2 - Vector2(2.4, 0)
	await wait(1.6)
	var sum := p.dirty - had
	ok(sum >= 10 and sum <= 120, "tout près, il donne ce qu'il a (%d €)" % sum)
	await wait(1.6)
	ok(st.phase(n) == "run", "puis il se sauve (%s)" % st.phase(n))
	g._debug_aim = false
	p.weapon = "fists"
	var called := false
	for i in 60 * 8:
		await physics_frame
		called = called or g.police.stars > 0
	ok(called, "et prévient la police (%d étoile)" % g.police.stars)
	g.police.clear()
	var again := p.dirty
	if is_instance_valid(n) and n.alive:
		n.pos2 = p.pos2 + Vector2(2.5, 0)
		st.drop(n)
		n.state = Npc.State.IDLE
		n.timer = 30.0
		p.weapon = "pistol"
		p.facing = 0.0
		g._debug_aim = true
		await wait(4.0)
		g._debug_aim = false
		ok(p.dirty == again, "braqué une deuxième fois, il n'a plus rien")
	p.weapon = "fists"


## Les autres caractères : pétrifié, il détale, il tient tête.
func _caractere() -> void:
	var st: StreetFear = g.npcs.street
	var at: Vector2 = g.world.nearest_node(Vector2(104, 93)).pos
	var seen := {}
	for k in 9:
		here(at)
		g.npcs.street._of.clear()
		var n := walker(at + Vector2(2.9, 0), PI)
		n.brave = k % 3 == 0
		while n.brave and fposmod(StreetFear.temper(n) * 7.0, 1.0) >= StreetFear.DATA.DEFY_GUN:
			# (Un courageux sur deux seulement tient tête à une arme à feu.)
			g.npcs.remove(n)
			n = walker(at + Vector2(2.9, 0), PI)
			n.brave = true
		gun()
		p.facing = 0.0
		g._debug_aim = true
		g._lock = n
		var who := ""
		for i in 100:
			p.health = 100.0
			p.facing = 0.0
			await physics_frame
			if st._of.has(n) and st._of[n].has("who"):
				who = st._of[n].who
		seen[who] = seen.get(who, 0) + 1
		g._debug_aim = false
		p.weapon = "fists"
		if is_instance_valid(n):
			g.npcs.remove(n)
	print("    ", seen)
	ok(seen.has("give") and seen.has("defy") and seen.size() >= 3, "chacun son caractère (%d vus)" % seen.size())


func _lane_car() -> Vehicle:
	for k in 40:
		var best: Vehicle = null
		for d in g.traffic.drivers:
			var v: Vehicle = d.v
			if d.has("halt") or v.two_wheels or not is_instance_valid(v):
				continue
			if best == null or v.pos2.distance_to(p.pos2) < best.pos2.distance_to(p.pos2):
				best = v
		if best:
			return best
		await wait(0.5)
	return null


## On vise un conducteur : il s'arrête ; le plus souvent il laisse sa voiture.
func _conducteur() -> void:
	var out := 0
	var other := 0
	for k in 6:
		here(Vector2(336, 80))
		await wait(1.0)
		var v: Vehicle = await _lane_car()
		if v == null:
			continue
		here(v.pos2 + v.forward * 6.5)
		gun()
		for i in 60 * 6:
			p.health = 100.0
			g.police.clear()
			p.pos2 = p.pos2
			p.facing = (v.pos2 - p.pos2).angle()
			g._debug_aim = true
			g._lock = null
			g.traffic.hold_up(v, p.pos2, 1.0 / 60.0)
			await physics_frame
			if not is_instance_valid(v) or v.driver.is_empty() and v.kind == "extra":
				break
		g._debug_aim = false
		if is_instance_valid(v) and v.driver.is_empty():
			out += 1
			g._remove_vehicle(v)
		else:
			other += 1
		g.traffic._left = 0
	ok(out >= 2, "conducteur visé : il laisse sa voiture %d fois sur %d" % [out, out + other])


## Coup de feu devant des voitures qui roulent, puis dans une carrosserie.
func _voiture() -> void:
	var did := {}
	for k in 5:
		var t0 := Time.get_ticks_msec()
		here([Vector2(336, 80), Vector2(104, 93), Vector2(-120, 60)][k % 3])
		await wait(1.0)
		var v: Vehicle = await _lane_car()
		if v == null:
			continue
		here(v.pos2 + v.forward * (12.0 if k % 2 == 0 else -9.0))
		g.traffic._left = 0
		g.npcs.alarm(p.pos2, 34.0, [], "shot")
		if k > 2:
			v.shot(10.0, v.pos2, true)
		for i in 60 * 4:
			p.health = 100.0
			await physics_frame
			var d: Dictionary = g.traffic.driver_of(v) if is_instance_valid(v) else {}
			if d.has("fear") and d.fear.phase != "wait":
				did[d.fear.phase] = did.get(d.fear.phase, 0) + 1
			elif is_instance_valid(v) and v.kind == "extra":
				did["sorti"] = 1
		print("    ", v.style if is_instance_valid(v) else "?", " ", did, " ", Time.get_ticks_msec() - t0, " ms")
	print("    ", did)
	ok(did.size() >= 2, "les conducteurs reculent, se baissent, sortent ou accélèrent (%s)" % ", ".join(did.keys()))


## Un coup de feu dans la boutique : le marchand plonge, puis revient.
func _marchand() -> void:
	g._debug_command(["tpin nougat"])
	await wait(1.0)
	var it: Dictionary = g._interior
	var k: Npc = g.npcs.keeper_of(it)
	gun()
	p.facing = -PI / 2.0
	g._attack()
	await wait(2.5)
	ok(k.has_meta("fright"), "Monsieur Nougat se cache")
	p.weapon = "fists"
	await wait(ShopLife.SCARED)
	ok(not k.has_meta("fright") and k.model.hands().work == "", "et revient derrière son comptoir")


## Quelqu'un à terre dans la rue : on s'arrête, on s'exclame.
func _corps() -> void:
	var at: Vector2 = g.world.nearest_node(Vector2(104, 93)).pos
	here(at + Vector2(0, 14))
	await wait(1.0)
	var n := walker(at)
	g.npcs.hurt(n, 500.0, at + Vector2(1, 0), false, 0.0, false)
	var who := {}
	for i in 60 * 5:
		await physics_frame
		for o: Npc in g.npcs.npcs:
			if g.npcs.street.phase(o) == "shock":
				who[o] = true
	ok(who.size() >= 2 and who.size() <= 6, "%d passants s'arrêtent, saisis" % who.size())


## Les phrases : selon le moment, sans se répéter.
func _parole() -> void:
	var talk: StreetTalk = g.npcs.talk
	var said := {}
	for k in 40:
		said[talk.line()] = true
	ok(said.size() >= 18, "quarante questions, %d réponses différentes" % said.size())
	talk.now = ["wanted"]
	ok(StreetTalk.DATA.URGENT.wanted.has(talk.line()), "recherché : on ne parle que de ça")
	var at: Vector2 = g.world.nearest_node(Vector2(104, 93)).pos
	here(at + Vector2(0, 5))
	await wait(0.5)
	talk.now = ["noon"]
	var a := walker(at + Vector2(0.6, 0), PI)
	var b := walker(at - Vector2(0.6, 0), 0.0)
	for n: Npc in [a, b]:
		n.state = Npc.State.CHAT
		n.timer = 30.0
	a.chat_with = b
	b.chat_with = a
	var long := talk.begin(a, b)
	var heard := [[], []]
	for i in int(long * 60.0):
		await physics_frame
		for k in 2:
			var t: String = [a, b][k].bubble_text
			if t != "" and not heard[k].has(t):
				heard[k].append(t)
	ok(heard[0].size() >= 1 and heard[1].size() >= 1 and heard[0].size() + heard[1].size() >= 3, "deux passants se répondent (%s)" % " / ".join(heard[0] + heard[1]))
