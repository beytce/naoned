extends SceneTree
## Les gestes à l'écran (étape 39, témoin 2) : quatre petites scènes devant Chez Nougat, jouées avec les vrais
## boutons, toujours les mêmes, pour comparer avant et après. Marche aussi sur une version plus ancienne du jeu.
## xvfb-run -a godot --path . --rendering-method forward_plus --fixed-fps 30 --resolution 1280x720 -s tools/preview/gestes.gd -- dossier parler|tirer|voler|arrestation [une image sur N] [zoom] [qualité]

const ROAD := Vector2(96.0, 86.5)
var g: Node
var p: Player
var out := ""
var n := 0
var every := 1


func _initialize() -> void:
	_run()


func shoot(frames: int) -> void:
	for i in frames:
		var on := n % every == 0
		RenderingServer.render_loop_enabled = on
		await process_frame
		if on:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d.png" % [out, n / every])
		n += 1


func press(action: String, frames := 2) -> void:
	Input.action_press(action)
	await shoot(frames)
	Input.action_release(action)


func push(x: float, y: float) -> void:
	g._debug_command(["push %f %f" % [x, y]])


func until(cond: Callable, limit: int) -> void:
	for i in limit:
		if cond.call():
			return
		await shoot(1)


func put(at: Vector2, facing: float) -> void:
	p.pos2 = at
	p.facing = facing
	p.vel2 = Vector2.ZERO


func car(style: String, color: String, at: Vector2, heading: float, kind := "extra") -> Vehicle:
	var v: Vehicle = g._add_vehicle({"id": "film_%d" % g.vehicles.size(), "kind": kind, "style": style, "color": color, "x": at.x, "y": at.y, "heading": heading})
	v.glide.snap(v.pos2, v.heading)
	return v


## Un passant ordinaire posé là.
func walker(i: int, at: Vector2, facing: float) -> Npc:
	var all: Array = g.npcs.npcs.filter(func(q: Npc) -> bool: return q.visible and q.alive and q.state == Npc.State.WALK and not q.extra)
	var q: Npc = all[i]
	q.pos2 = at
	q.facing = facing
	q.state = Npc.State.IDLE
	q.timer = 30.0
	q.glide.snap(at, facing)
	return q


func _run() -> void:
	seed(39)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	every = int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 12:
		await process_frame
	p = g.player
	g.saves = SaveManager.new("user://gestes_%s.json" % args[1])
	g._debug_command(["weather clear"])
	g._on_quality(int(args[4]) if args.size() > 4 else 2)
	g._debug_command(["time 11"])
	g._debug_command(["zoomout %s" % (args[3] if args.size() > 3 else "0.8")])
	var door: Dictionary = g._shop_doors.doors.filter(func(d: Dictionary) -> bool: return d.it.def.id == "nougat")[0]
	put(ROAD, 0.0)
	RenderingServer.render_loop_enabled = false
	for i in 150:
		await process_frame
	g.traffic.near_count = 0
	for v: Vehicle in g.vehicles.duplicate():
		if v.kind != "parked" and v.pos2.distance_to(p.pos2) < 45.0:
			g.traffic.release(v)
			g._remove_vehicle(v)
	# La place est libre : seuls les figurants de la scène, et la terrasse au fond.
	for q: Npc in g.npcs.npcs:
		if q.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] and q.pos2.distance_to(p.pos2) < 60.0 and q.pos2.y > 81.0:
			q.pos2 += Vector2(0, -60) if q.pos2.y < 60.0 else Vector2(0, 60)
			q.state = Npc.State.WALK
	match args[1]:
		"parler": await _talk(door)
		"tirer": await _guns(door)
		"voler": await _steal(door)
		"arrestation": await _arrest()
	print("fini ", n)
	quit()


func _settle(frames := 50) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await process_frame
	await shoot(10)


## Pousser la porte, parler au marchand, ressortir, saluer un passant.
func _talk(door: Dictionary) -> void:
	var gap: Vector2 = door.gap
	put(gap + Vector2(-2.6, 3.4), -0.6)
	var q := walker(0, gap + Vector2(3.4, 2.6), PI)
	await _settle()
	push(0.62, -0.78)
	await until(func() -> bool: return p.pos2.x > gap.x - 0.15, 30)
	push(0.0, -1.0)
	await until(func() -> bool: return p.pos2.y < gap.y - 2.0, 45)
	var keeper: Npc = g.npcs.npcs.filter(func(k: Npc) -> bool: return k.get_meta("interior", "") == "nougat")[0]
	for i in 40:
		var to := keeper.pos2 - p.pos2
		if to.length() < 2.0:
			break
		push(to.normalized().x, to.normalized().y)
		await shoot(1)
	push(0, 0)
	await shoot(8)
	await press("action")
	await shoot(34)
	g._debug_command(["closemenu"])
	await shoot(8)
	for i in 60:
		var to: Vector2 = gap + Vector2(0.1, -1.2) - p.pos2
		if to.length() < 0.35:
			break
		push(to.normalized().x, to.normalized().y)
		await shoot(1)
	push(0.0, 1.0)
	await until(func() -> bool: return p.pos2.y > gap.y + 1.6, 45)
	for i in 40:
		var to := q.pos2 - p.pos2
		if to.length() < 1.5:
			break
		push(to.normalized().x, to.normalized().y)
		await shoot(1)
	push(0, 0)
	await shoot(5)
	await press("action")
	await shoot(50)
	push(-0.9, 0.4)
	await shoot(28)
	push(0, 0)
	await shoot(8)


## Sortir une arme, viser, tirer, recharger, ranger ; un témoin appelle.
func _guns(_door: Dictionary) -> void:
	p.give_weapon("bat")
	p.give_weapon("pistol", 24)
	p.weapon = "fists"
	put(ROAD + Vector2(0, 1.0), 0.0)
	var target := walker(0, ROAD + Vector2(9.0, -0.5), PI)
	var seen := walker(1, ROAD + Vector2(-6.5, -2.2), 0.2)
	seen.set_meta("brave", false)
	await _settle()
	await press("weapon_prev")
	await shoot(18)
	target.timer = 30.0
	Input.action_press("aim")
	await shoot(14)
	Input.action_press("attack")
	await shoot(50)
	Input.action_release("attack")
	await shoot(6)
	Input.action_release("aim")
	Input.action_press("attack")
	await until(func() -> bool: return int(p.ammo.pistol) <= 11, 150)
	Input.action_release("attack")
	await shoot(30)
	await press("weapon_prev")
	await shoot(24)
	await press("weapon_prev")
	await shoot(20)
	await until(func() -> bool: return g.police.pending.is_empty(), 60)


## Sortir un conducteur, prendre sa place, rouler, se garer, descendre ; puis une voiture fermée à clé.
func _steal(_door: Dictionary) -> void:
	var v := car("citadine", "#e8b53a", ROAD + Vector2(-1.0, 0.0), PI)
	v.driver = Npc.random_look(RandomNumberGenerator.new())
	var k := car("berline", "#3f7f8c", ROAD + Vector2(-15.0, 1.0), PI, "parked")
	put(ROAD + Vector2(0.3, 2.0), PI)
	await _settle()
	await press("action")
	await until(func() -> bool: return p.vehicle == v and not p.get("acting"), 60)
	await shoot(12)
	push(-1.0, 0.0)
	await shoot(26)
	push(0, 0)
	Input.action_press("handbrake")
	await shoot(24)
	Input.action_release("handbrake")
	await press("action")
	await until(func() -> bool: return p.vehicle == null and not p.get("acting"), 40)
	await shoot(10)
	for i in 70:
		var to := k.pos2 + Vector2(0.9, 1.7) - p.pos2
		if to.length() < 0.5:
			break
		push(to.normalized().x, to.normalized().y)
		await shoot(1)
	push(0, 0)
	await shoot(4)
	await press("action")
	await until(func() -> bool: return p.vehicle == k and not p.get("acting"), 60)
	await shoot(20)


## Poursuivi, rattrapé, mains en l'air, menottes.
func _arrest() -> void:
	put(ROAD + Vector2(-11, 1.6), 0.0)
	var cop: Npc = g.npcs.add_officer(p.pos2 + Vector2(-2.6, 0.5), 999, true)
	cop.glide.snap(cop.pos2, 0.0)
	await _settle(20)
	g.police.points = 30.0
	cop.state = Npc.State.CHASE
	Input.action_press("run")
	push(1.0, 0.0)
	await shoot(30)
	push(0, 0)
	Input.action_release("run")
	for i in 60:
		if cop.pos2.distance_to(p.pos2) < 1.7:
			break
		await shoot(1)
	g._busted = 0.0
	await shoot(110)
