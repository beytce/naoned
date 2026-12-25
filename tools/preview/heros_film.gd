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
		"duel": await _duel()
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


## Un contre un, en plein jour, sur un terrain dégagé : garde, coups qui s'enchaînent, l'autre rend les siens et tombe.
func _duel() -> void:
	var c := _open_ground()
	g._debug_command(["time 10.5"])
	put(c, 0.1)
	_clear_all([])
	await _settle(120)
	_clear_all([])
	var q := _place(0, c + Vector2.from_angle(0.15) * 2.6, PI)
	_told = [q]
	await _hold([q], 14)
	q.brave = true
	q.state = Npc.State.FIGHT
	q.timer = 30.0
	for i in 40:
		if q.pos2.distance_to(p.pos2) < 1.5:
			break
		await shoot(1)
	await shoot(16)
	for i in 9:
		p.health = 100.0
		p.facing = (q.pos2 - p.pos2).angle()
		if q.state != Npc.State.KNOCKED:
			await press("attack", 2)
		await shoot(15 if i % 3 < 2 else 34)
	await shoot(40)


func _bat() -> void:
	p.give_weapon("bat")
	p.weapon = "bat"
	var q := _rival(p.pos2 + Vector2.from_angle(0.12) * 1.45)
	p.facing = 0.12
	await shoot(34)
	await press("attack", 2)
	await shoot(42)
	q.timer = 9.0


## DRY=1 en --headless : la scène sans image, avec l'état de chacun (pour la régler en une minute).
var dry := OS.get_environment("DRY") != ""
var _told: Array[Npc] = []


func shoot(frames: int) -> void:
	if not dry:
		await super(frames)
		return
	for i in frames:
		await process_frame
		if n % 10 == 0:
			print("%.1f s  héros %s | %s" % [n / 30.0, p.pos2.snappedf(0.1), " ; ".join(_told.map(func(q: Npc) -> String:
				return "%s %s" % [(q.pos2 - p.pos2).snappedf(0.1), Npc.State.keys()[q.state]]))])
		n += 1


## Un grand espace vide (terre-plein du port, à l'heure de la pause) : rien ne cache ceux qui tombent.
func _open_ground() -> Vector2:
	g._debug_command(["time 12.4"])
	var best := Vector2(700, 200)
	var most := 0.0
	for x in range(560, 830, 6):
		for y in range(60, 300, 6):
			var q := Vector2(x, y)
			var free := 4.0
			while free < 16.0 and not g.world.blocked(q, free):
				free += 1.0
			if free > most:
				most = free
				best = q
	print("place libre ", best, " sur ", most, " m")
	return best


func _place(i: int, at: Vector2, facing: float) -> Npc:
	var q := walker(i, at, facing)
	q.health = 400.0
	return q


## Entre deux plans : la caméra se pose, sans image.
func _pause(frames: int) -> void:
	var was := n
	await _settle(frames)
	n = was


## Personne ne se sauve avant d'être touché, et personne d'autre ne traverse la scène.
func _hold(them: Array, frames: int, each := Callable()) -> void:
	for i in frames:
		for q: Npc in them:
			if q.state != Npc.State.KNOCKED:
				q.state = Npc.State.IDLE
				q.timer = 9.0
				q.vel2 = Vector2.ZERO
		if each.is_valid():
			each.call(i)
		await shoot(1)


func _clear_all(but: Array) -> void:
	for q: Npc in g.npcs.npcs:
		if not q in but and q.pos2.distance_to(p.pos2) < 40.0:
			q.pos2 += Vector2(0, -80)
			q.glide.snap(q.pos2, q.facing)
	for v: Vehicle in g.vehicles:
		if v.pos2.distance_to(p.pos2) < 26.0:
			v.pos2 += Vector2(0, -90)


## Tomber, jamais deux fois pareil : à la batte, trois personnes renversées par la même voiture, quatre soufflées par la
## même explosion.
func _falls() -> void:
	var c := _open_ground()
	put(c, 0.1)
	var near: float = Settings.cam_zoom
	_clear_all([])
	await _settle(120)
	_clear_all([])
	await _settle(20)
	# 1. Un coup de batte.
	p.give_weapon("bat")
	p.weapon = "bat"
	var one := _place(0, c + Vector2.from_angle(0.12) * 1.45, PI)
	_told = [one]
	p.facing = 0.12
	await _hold([one], 30)
	await press("attack", 2)
	await shoot(62)
	# 2. Trois personnes, une voiture.
	p.weapons.erase("bat")
	p.weapon = "fists"
	one.pos2 += Vector2(0, -80)
	Settings.cam_zoom = near * 1.25
	put(c + Vector2(4.0, 4.4), -PI / 2.0)
	var row := [_place(1, c + Vector2(0.0, 0.3), 1.9), _place(2, c + Vector2(3.2, -0.4), 0.4), _place(3, c + Vector2(6.6, 0.4), 2.8)]
	_told.assign(row)
	await _pause(40)
	await _hold(row, 20)
	var v := car("berline", "#c9c4b6", c + Vector2(-15, 0.0), 0.0)
	await _hold(row, 72, func(_i: int) -> void: v.speed = maxf(v.speed, 10.0))
	for i in 60:
		v.speed = move_toward(v.speed, 0.0, 0.4)
		await shoot(1)
	v.pos2 += Vector2(0, -90)
	for q: Npc in row:
		q.pos2 += Vector2(0, -80)
	# 3. Quatre personnes et le héros, une explosion.
	p.health = 900.0
	Settings.cam_zoom = near * 1.6
	put(c + Vector2(-2.2, 2.0), -0.6)
	var ring := []
	for i in 4:
		var a := -PI * (-0.12 + 0.33 * i)
		ring.append(_place(4 + i, c + Vector2.from_angle(a) * 2.5, a + PI))
	_told.assign(ring)
	await _pause(40)
	await _hold(ring, 24)
	g.blow_up(c + Vector2(0.4, -0.3), false)
	await shoot(130)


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
