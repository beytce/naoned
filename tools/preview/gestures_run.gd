extends SceneTree
## Joueur simulé pour les gestes (étape 39, témoin 2), dans le vrai jeu et avec les vrais boutons : la porte de Chez
## Nougat, monter, renoncer, sortir un conducteur, casser une vitre, descendre, sauter en marche, recharger, menottes.
## Affiche ✓ ou ✗. Aucun déplacement de plus de STEP mètres entre deux tours : personne ne se téléporte.
## godot --headless --fixed-fps 60 --path . -s tools/preview/gestures_run.gd -- [porte monter renoncer jack vitre armes menottes] [modèles de véhicules]
## (Sans rien : tout. Plusieurs lancements en même temps, une partie chacun, vont bien plus vite.)

const STEP := 0.45
var g: Node
var p: Player
var bad := 0
var _was := Vector3.INF
var jumped := 0.0


func _initialize() -> void:
	_run()


func on(part: String) -> bool:
	var args := OS.get_cmdline_user_args()
	return args.is_empty() or args.has(part)


var styles: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return preload("res://data/vehicles.gd").STYLES.has(a))


func ok(what: bool, text: String) -> void:
	print(("  ✓ " if what else "  ✗ ") + text)
	bad += 0 if what else 1


## Où l'on voit le corps du héros (sur ses pieds ou à sa place dans la voiture).
func _body() -> Vector3:
	if p.vehicle and p.vehicle.model.driver_figure():
		return p.vehicle.model.driver_figure().body.global_position
	return p.model.body.global_position


func ticks(n: int) -> void:
	for i in n:
		await process_frame


## Passe après tout le monde à chaque image : ce qu'on y lit est ce qui sera dessiné.
class Watch extends Node:
	var run: SceneTree
	func _process(_d: float) -> void:
		var at: Vector3 = run._body()
		if not at.is_finite() and run.bad < 100:
			run.bad += 100
			print("  ✗ position invalide : ", run.g.gestures.what, " ", run.g.gestures.phase)
			run.quit(1)
		if run.bad < 100:
			var m := _broken(run.g)
			if m:
				run.bad += 100
				print("  ✗ transformation invalide : ", m.get_path(), " ", m.transform, " geste ", run.g.gestures.what, " ", run.g.gestures.phase)
		if run._was != Vector3.INF:
			run.jumped = maxf(run.jumped, at.distance_to(run._was))
		run._was = at


	func _broken(n: Node) -> Node3D:
		if n is Node3D and not (n as Node3D).transform.is_finite():
			return n
		for c in n.get_children():
			var b := _broken(c)
			if b:
				return b
		return null


func fresh() -> void:
	_was = Vector3.INF
	jumped = 0.0


func press(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)
	await ticks(1)


## Attend que cond soit vraie ; renvoie le temps passé (s), ou -1 au bout de limit.
func until(cond: Callable, limit := 4.0) -> float:
	var t := 0
	while not cond.call():
		await ticks(1)
		t += 1
		if t > limit * 60.0:
			return -1.0
	return t / 60.0


func car(style: String, at: Vector2, heading := 0.0, kind := "extra") -> Vehicle:
	var v: Vehicle = g._add_vehicle({"id": "essai_%d" % g.vehicles.size(), "kind": kind, "style": style, "color": "#b8433f",
		"x": at.x, "y": at.y, "heading": heading})
	v.glide.snap(v.pos2, v.heading)
	return v


## Rien autour : ni voiture, ni passant, ni police.
func clear() -> void:
	g.traffic.near_count = 0
	for v: Vehicle in g.vehicles.duplicate():
		if v != p.vehicle and v.pos2.distance_to(p.pos2) < 40.0:
			if v.kind == "parked":
				g.parked.release(v)
			g.traffic.release(v)
			g._remove_vehicle(v)
	for n: Npc in g.npcs.npcs:
		if n.state != Npc.State.FIXED and n.pos2.distance_to(p.pos2) < 45.0:
			n.pos2 += Vector2(0, 300)
	g.police.clear()
	p.health = 100.0


func _run() -> void:
	seed(7)
	if styles.is_empty():
		styles = ["berline", "citadine", "camionnette", "cabriolet", "tramontane", "velo", "trottinette", "tracteur"]
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("gestures") == null:
		await process_frame
	g.saves = SaveManager.new("user://gestures_run_%d.json" % OS.get_process_id())
	p = g.player
	for i in 60:
		await process_frame
	var watch := Watch.new()
	watch.run = self
	watch.process_priority = 1000
	root.add_child(watch)
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	var road := Vector2(96.0, 86.5)
	g._debug_command(["tp %f %f" % [road.x, road.y]])
	for i in 60:
		await process_frame

	if on("porte"):
		await _porte(road)
	if on("monter"):
		await _monter(road)
	if on("renoncer"):
		await _renoncer(road)
	if on("jack"):
		await _jack(road)
	if on("vitre"):
		await _vitre(road)
	if on("armes"):
		await _armes(road)
	if on("menottes"):
		await _menottes(road)
	print("fini, %d défaut(s)" % bad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://gestures_run_%d.json" % OS.get_process_id()))
	quit(1 if bad else 0)


func _porte(road: Vector2) -> void:
	print("La porte de Chez Nougat")
	clear()
	var door: Dictionary = g._shop_doors.doors.filter(func(d: Dictionary) -> bool: return d.it.def.id == "nougat")[0]
	var out: Vector2 = door.out
	p.pos2 = door.gap + out * 2.6 + Vector2(0.25, 0)
	g._floor_y = g._ground_at(p.pos2)
	await ticks(30)
	fresh()
	ok(door.leaves.all(func(l: Dictionary) -> bool: return absf(l.get("angle", 0.0)) < 0.01), "à 2,6 m, la porte est fermée")
	var touched := false
	var gap := 9.0
	g._debug_command(["push %f %f" % [-out.x, -out.y]])
	for i in 60:
		await ticks(1)
		var a: FigureActs = p.model.acts
		if a.goal_l != Vector3.INF or a.goal_r != Vector3.INF:
			touched = true
			var hand: Vector3 = p.model.fore_r.global_transform * CharacterModel.HAND if a.goal_r != Vector3.INF else p.model.fore_l.global_transform * CharacterModel.HAND
			gap = minf(gap, hand.distance_to(a.goal_r if a.goal_r != Vector3.INF else a.goal_l))
		if (p.pos2 - (door.gap as Vector2)).dot(out) < -1.4:
			break
	g._debug_command(["push 0 0"])
	ok(touched and gap < 0.16, "ses mains poussent les battants (à %.2f m)" % gap)
	ok(g._interior != null and g._interior.def.id == "nougat", "il est entré")
	await ticks(110)
	ok(door.leaves.all(func(l: Dictionary) -> bool: return absf(l.get("angle", 0.0)) < 0.01), "la porte s'est refermée")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)


func _monter(road: Vector2) -> void:
	for style: String in styles:
		for from: Array in [["à gauche", Vector2(0.0, -1.9)], ["à droite", Vector2(0.0, 1.9)]]:
			print("Monter : %s, %s" % [style, from[0]])
			if p.vehicle:
				g._exit_vehicle()
			p.pos2 = road
			await ticks(2)
			clear()
			var v := car(style, road, 0.0)
			p.pos2 = road + (from[1] as Vector2) * (0.6 if v.two_wheels else 1.0)
			p.facing = 0.0
			g._floor_y = g._ground_at(p.pos2)
			await ticks(20)
			fresh()
			await press("action")
			var t: float = await until(func() -> bool: return p.vehicle == v and not g.gestures.busy())
			ok(t > 0.25 and t < 1.3, "au volant en %.2f s" % (t + 0.05))
			ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
			await ticks(30)
			ok(v.doors.all(func(d: Dictionary) -> bool: return d.angle < 0.05), "portières refermées")
			fresh()
			await press("action")
			t = await until(func() -> bool: return p.vehicle == null and not g.gestures.busy())
			ok(t > 0.1 and t < 1.0, "descendu en %.2f s" % (t + 0.05))
			ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
			await ticks(20)
			ok(v.doors.all(func(d: Dictionary) -> bool: return d.angle < 0.05), "portières refermées derrière lui")
			ok(not g.world.blocked(p.pos2, 0.2) and p.pos2.distance_to(v.pos2) < 3.2, "debout à côté")
			ok(p.model.scale.is_equal_approx(Vector3.ONE * p.model.size), "à sa taille (%.2f)" % p.model.scale.x)
			if v.kind == "parked":
				g.parked.release(v)
			g._remove_vehicle(v)


func _renoncer(road: Vector2) -> void:
	print("Renoncer")
	clear()
	var b := car("berline", road, 0.0)
	p.pos2 = road + Vector2(-0.8, -1.7)
	await ticks(20)
	await press("action")
	await ticks(3)
	Input.action_press("move_up")
	await ticks(12)
	Input.action_release("move_up")
	await ticks(30)
	ok(p.vehicle == null and not p.acting, "stick poussé avant de s'asseoir : il reste dehors")
	ok(b.doors[0].angle < 0.05, "la portière se referme")

	print("Poursuivi")
	clear()
	b = car("berline", road, 0.0)
	p.pos2 = b.pos2 + Vector2(-0.8, -1.6)
	await ticks(10)
	g.police._report("carjack", p.pos2, false)
	await ticks(5)
	var t0: float = 0.0
	await press("action")
	await until(func() -> bool: return g.gestures.phase != "walk")
	t0 = await until(func() -> bool: return p.vehicle == b and not g.gestures.busy())
	ok(t0 > 0.35 and t0 < 0.62, "de la portière au volant en %.2f s (0,5 voulu)" % t0)
	b.speed = 9.0
	fresh()
	await press("action")
	await ticks(1)
	ok(p.vehicle == null and p.roll_time > 0.0, "en marche, il saute et roule")
	ok(jumped < 0.7, "sans saut (%.2f m au plus)" % jumped)
	await ticks(60)


func _jack(road: Vector2) -> void:
	print("Sortir un conducteur")
	p.pos2 = road
	clear()
	var j := car("citadine", road, 0.0)
	j.driver = Npc.random_look(RandomNumberGenerator.new())
	p.pos2 = road + Vector2(-0.6, -1.6)
	await ticks(20)
	var before: int = g.npcs.npcs.size()
	fresh()
	await press("action")
	await until(func() -> bool: return g.npcs.npcs.size() > before, 2.0)
	var victim: Npc = g.npcs.npcs[-1]
	ok(victim.extra and victim.state == Npc.State.KNOCKED, "le conducteur est tiré dehors")
	var tj: float = await until(func() -> bool: return p.vehicle == j and not g.gestures.busy())
	ok(tj > 0.3 and tj < 1.4 and j.driver.is_empty(), "puis il prend sa place (%.2f s)" % tj)
	ok(not is_instance_valid(victim) or victim.model.scale.is_equal_approx(Vector3.ONE * victim.model.size), "le conducteur tiré dehors garde sa taille")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	g._exit_vehicle()
	g._remove_vehicle(j)


func _vitre(road: Vector2) -> void:
	print("Voiture fermée à clé")
	p.pos2 = road
	clear()
	var k := car("berline", road, 0.0, "parked")
	p.pos2 = road + Vector2(-0.6, -1.7)
	await ticks(20)
	ok(k.model.has_window(0), "vitre entière")
	await press("action")
	await until(func() -> bool: return p.vehicle == k and not g.gestures.busy())
	ok(not k.model.has_window(0) and k.model.has_window(1), "un coup de coude, la vitre du conducteur est cassée")
	g._exit_vehicle()
	g._remove_vehicle(k)


func _armes(road: Vector2) -> void:
	print("Armes")
	p.pos2 = road
	clear()
	p.give_weapon("pistol", 20)
	p.give_weapon("bat")
	p.weapon = "fists"
	await ticks(30)
	p.weapon = "pistol"
	g._drew_weapon()
	await ticks(1)
	ok(p.model.weapon == "fists", "le pistolet n'apparaît pas tout de suite dans sa main")
	var td: float = await until(func() -> bool: return p.model.weapon == "pistol")
	ok(td > 0.05 and td < 0.25, "il le sort en %.2f s" % td)
	await ticks(20)
	Input.action_press("attack")
	await until(func() -> bool: return p.loaded("pistol") == 0, 12.0)
	ok(int(p.ammo.pistol) == 8, "douze balles tirées, il en reste %d" % int(p.ammo.pistol))
	var tr: float = await until(func() -> bool: return int(p.ammo.pistol) < 8, 3.0)
	Input.action_release("attack")
	ok(tr > 0.7 and tr < 1.1, "il recharge : %.2f s sans pouvoir tirer" % tr)
	p.weapon = "bat"
	g._drew_weapon()
	await ticks(50)
	ok(p.model.weapon == "bat" and p.model.acts._slot_ids.hip == "pistol", "la batte en main, le pistolet à la ceinture")
	var tip: Vector3 = p.model._held.global_transform * Vector3(0, -0.9, 0)
	ok(tip.y > p.model.global_position.y + 0.8, "la batte ne traverse plus le sol")
	p.weapon = "fists"
	await ticks(50)
	ok(p.model.weapon == "fists" and p.model.acts._slot_ids.back == "bat", "tout est rangé, la batte dans le dos")


func _menottes(road: Vector2) -> void:
	print("Arrestation")
	clear()
	p.pos2 = road
	await ticks(10)
	var cop: Npc = g.npcs.add_officer(p.pos2 + Vector2(1.4, 0.4), 999, true)
	g.police.points = 30.0
	cop.state = Npc.State.CHASE
	g._busted = 0.0
	fresh()
	await ticks(16)
	ok(p.model.acts.raised > 0.9, "mains en l'air")
	await ticks(50)
	ok(p.model.acts.cuffed > 0.9 and p.model.acts.raised < 0.1, "menotté")
	var behind := (cop.pos2 - p.pos2).dot(Vector2.from_angle(p.facing))
	ok(behind < -0.4 and cop.pos2.distance_to(p.pos2) < 1.1, "l'agent est derrière lui")
	ok(jumped < STEP, "sans saut (%.2f m au plus)" % jumped)
	await until(func() -> bool: return g._busted < 0.0, 6.0)
	await ticks(5)
	ok(not p.acting and p.model.acts.cuffed == 0.0 and not cop.has_meta("cuffing"), "réveil au commissariat, tout est relâché")
