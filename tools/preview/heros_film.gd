extends "res://tools/preview/gestes.gd"
## Le héros vivant (étape 40) : quatre petites scènes sur la place, jouées avec les vrais boutons, les mêmes avant et
## après. xvfb-run … -s tools/preview/heros_film.gd -- dossier vivre|boxer|batte|encaisser [une image sur N] [zoom] [qualité]

const SPOT := Vector2(92.0, 88.0)


func _run() -> void:
	seed(40)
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
	g.saves = SaveManager.new("user://heros_%s.json" % args[1])
	g._debug_command(["weather clear"])
	g._on_quality(int(args[4]) if args.size() > 4 else 2)
	g._debug_command(["time 11"])
	put(SPOT, 1.2)
	RenderingServer.render_loop_enabled = false
	for i in 60:
		await process_frame
	g.traffic.near_count = 0
	for q: Npc in g.npcs.npcs:
		if q.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] and q.pos2.distance_to(p.pos2) < 60.0:
			q.pos2 += Vector2(0, -70)
	put(SPOT, 1.2)
	# De plus près que le jeu, sous le même angle, pour bien voir les gestes.
	Settings.cam_zoom = float(args[3]) if args.size() > 3 else 0.42
	g.hud.visible = false
	await _settle(40)
	match args[1]:
		"vivre": await _live()
		"boxer": await _box()
		"batte": await _bat()
		"encaisser": await _suffer()
		"chutes": await _falls()
	print("fini ", n)
	quit()


func _settle(frames := 50) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await process_frame
	n = 0


## Rester là, marcher, courir, s'arrêter net.
func _live() -> void:
	await shoot(30)
	# Deux de ses gestes d'attente (le jeu les tire au hasard ; ici toujours les mêmes).
	for what: String in ["scarf", "look"]:
		if p.model.has_method("vital"):
			p.model.vital().begin(what)
			p.model.vital()._act_dir = 1.0
		await shoot(58)
	push(0.8, 0.35)
	await shoot(28)
	push(-0.2, 1.0)
	await shoot(20)
	Input.action_press("run")
	push(-1.0, 0.1)
	await shoot(3)
	Input.action_release("run")
	await shoot(30)
	push(0.0, 0.0)
	await shoot(45)


func _rival(at: Vector2) -> Npc:
	var q := walker(0, at, (p.pos2 - at).angle())
	q.health = 400.0
	return q


## Trois coups : gauche, droite, et le troisième qui met à terre.
func _box() -> void:
	var q := _rival(p.pos2 + Vector2.from_angle(0.12) * 1.15)
	p.facing = 0.12
	await shoot(16)
	for i in 3:
		await press("attack", 2)
		for k in 13 + 4 * i:
			if i < 2:
				q.state = Npc.State.IDLE
				q.timer = 9.0
			await shoot(1)
	await shoot(34)


func _bat() -> void:
	p.give_weapon("bat")
	p.weapon = "bat"
	var q := _rival(p.pos2 + Vector2.from_angle(0.12) * 1.45)
	p.facing = 0.12
	await shoot(34)
	await press("attack", 2)
	await shoot(42)
	q.timer = 9.0


## Trois façons de tomber, jamais la même : à la batte, renversés par une voiture, soufflés par une explosion.
func _falls() -> void:
	await _bat()
	p.weapon = "fists"
	put(SPOT + Vector2(0, 2.2), 0.0)
	var two := [_rival(SPOT + Vector2(1.2, -1.2)), walker(1, SPOT + Vector2(3.4, -0.8), PI)]
	await shoot(20)
	var v := car("berline", "#c9c4b6", SPOT + Vector2(-13, -1.0), 0.0)
	for i in 75:
		if i < 34:
			v.speed = 9.0
		await shoot(1)
	v.pos2 += Vector2(0, -70)
	for q: Npc in two:
		q.pos2 += Vector2(0, -70)
	var three := [_rival(SPOT + Vector2(-2.2, -0.4)), walker(1, SPOT + Vector2(2.4, 0.6), PI), walker(2, SPOT + Vector2(0.4, -2.6), 1.5)]
	put(SPOT + Vector2(0.5, 5.5), -PI / 2.0)
	await shoot(24)
	g.blow_up(SPOT + Vector2(0.2, -0.4), false)
	await shoot(95)
	print(three.size())


## Un coup de poing reçu, une voiture qui le renverse, il se relève et repart en boitant.
func _suffer() -> void:
	var q := _rival(p.pos2 + Vector2.from_angle(0.12) * 1.1)
	p.facing = 0.12
	q.state = Npc.State.FIGHT
	q.punch_cooldown = 0.5
	q.timer = 20.0
	var was := p.health
	await until(func() -> bool: return p.health < was, 90)
	await shoot(24)
	q.pos2 += Vector2(0, -60)
	q.state = Npc.State.WALK
	await shoot(8)
	var v := car("berline", "#c9c4b6", p.pos2 + Vector2(-13, 0), 0.0)
	await until(func() -> bool:
		v.speed = 9.0
		return p.stun_time > 0.0, 60)
	for i in 100:
		v.speed = move_toward(v.speed, 0.0, 0.5)
		await shoot(1)
	push(0.3, 0.9)
	for i in 90:
		# Il reste mal en point (la santé remonte seule, sinon).
		p.health = 20.0
		if i == 50:
			push(0.0, 0.0)
		await shoot(1)
