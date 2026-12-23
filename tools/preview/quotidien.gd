extends "res://tools/preview/parcours.gd"
## Les gestes du quotidien (étape 40, morceau 4), filmés avec les vrais boutons, les mêmes avant et après.
## Marche aussi sur une version plus ancienne du jeu.
## xvfb-run … -s tools/preview/quotidien.gd -- dossier scène[,scène…] [une image sur N] [zoom × celui de la scène] [qualité]
## Scènes : bateau, eau, studio, coiffeur, cabine, grue, passerelle, rue, pluie, plage, champ, police.

const SPOTS := {"bateau": [Vector2(792.0, 95.0), 11.0, 0.62], "eau": [Vector2(361.0, 140.4), 11.0, 0.45], "studio": [Vector2.INF, 10.0, 0.42],
	"coiffeur": [Vector2.INF, 11.0, 0.42], "cabine": [Vector2.INF, 11.0, 0.42], "grue": [Vector2(691.0, 226.0), 14.0, 0.62], "passerelle": [Vector2(659.6, 225.5), 11.9, 0.8],
	"rue": [Vector2(104.0, 93.0), 11.0, 0.5], "pluie": [Vector2(112.0, 110.9), 11.0, 0.5], "plage": [Vector2(-196.0, 214.0), 17.2, 0.5],
	"champ": [Vector2.INF, 17.0, 0.5], "police": [Vector2(116.0, 87.5), 11.0, 0.85]}


func _run() -> void:
	seed(40)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	every = int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 12:
		await process_frame
	p = g.player
	g.saves = SaveManager.new("user://quotidien_%d.json" % OS.get_process_id())
	g._on_quality(int(args[4]) if args.size() > 4 else 2)
	call_deferred("_all", args[1].split(","), args[0], float(args[3]) if args.size() > 3 else 1.0)


## Les scènes l'une après l'autre dans la même partie (le lancement du jeu coûte plus cher qu'elles). Une seule : ses
## images vont dans le dossier donné ; plusieurs : un sous-dossier chacune.
func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	for id: String in ids:
		out = dir if ids.size() == 1 else dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		await _place(id, zoom)
		await call("_f_" + id)
		print("fini %s %d" % [id, n])
	quit()


func _place(id: String, zoom: float) -> void:
	RenderingServer.render_loop_enabled = false
	push(0, 0)
	g.police.clear()
	g._debug_command(["weather clear"])
	g.weather.rain = 0.0
	if p.vehicle:
		g._exit_vehicle()
	p.weapon = "fists"
	p.health = 100.0
	p.stun_time = 0.0
	var place: Array = SPOTS[id]
	g._debug_command(["time %f" % place[1]])
	var at: Vector2 = place[0]
	match id:
		"studio":
			g._debug_command(["home buy"])
			at = g.home.spot("safe") + Vector2(0.2, 1.7)
		"coiffeur", "cabine":
			at = _keeper("salon" if id == "coiffeur" else "clothes").pos2 + Vector2(0.4, 2.0)
		"champ":
			at = _open_ground("field", Vector2(180.0, -420.0), 160.0)
		"plage":
			at = _open_ground("sand", at, 10.0)
	put(at, PI / 2.0)
	g.camera.snap(p.pos2)
	# Tout le décor de la scène d'avance : il se construit d'ordinaire pendant qu'on marche.
	for x: float in [-45.0, 45.0, 0.0]:
		for y: float in [-45.0, 45.0, 0.0]:
			g._decor.build_around(at + Vector2(x, y))
	for i in 110:
		await process_frame
	g.traffic.near_count = 0
	for v: Vehicle in g.vehicles.duplicate():
		if not v is Boat and v.kind != "parked" and v.kind != "port" and v.kind != "home" and v.pos2.distance_to(p.pos2) < 45.0:
			g.traffic.release(v)
			g._remove_vehicle(v)
	Settings.cam_zoom = float(place[2]) * zoom
	put(at, PI / 2.0)


## Pas d'interface, mais le fondu entre deux plans reste.
func _hold_traffic() -> void:
	super()
	for m: String in ["hud", "shop", "clothes", "phone", "strip", "touch"]:
		if g.get(m) != null and "visible" in g.get(m):
			g.get(m).visible = false
	if _dark == null:
		var over := CanvasLayer.new()
		over.layer = 50
		root.add_child(over)
		_dark = ColorRect.new()
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		over.add_child(_dark)
	_dark.color = g.hud._blackout.color


var _dark: ColorRect


func _keeper(shop: String) -> Npc:
	for k: Npc in g.npcs.npcs:
		if k.get_meta("shop", "") == shop:
			return k
	return null


func _open_ground(kind: String, near: Vector2, reach: float) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 6000:
		var q := near + Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
		var free := true
		for d in 9:
			free = free and g.world.surface_at(q + Vector2(d - 4, 0)) == kind and not g.world.blocked(q + Vector2(d - 4, 0), 0.6)
		if free:
			return q
	return near


## Un bateau à quai, une vedette de préférence, et où se tenir pour y monter.
## Un bateau de cette sorte, tourné vers le nord (son pont arrière vers la caméra), et la place sur le quai pour y monter.
func _boat(style: String) -> Array:
	var best := []
	for v: Vehicle in g.vehicles:
		if v is Boat and v.style == style and sin(v.heading) < 0.5:
			for side: int in [-1, 1]:
				var q: Vector2 = v.pos2 + v.forward * -0.6 + v.left_side() * side * (float(v.spec.width) * 0.5 + 1.5)
				if not g.world.is_sea(q) and not g.world.blocked(q, 0.4):
					best = [v, q]
	return best


func _f_bateau() -> void:
	var b := _boat("chalutier")
	put(b[1], ((b[0] as Vehicle).pos2 - (b[1] as Vector2)).angle())
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	await _settle(60)
	await shoot(8)
	await press("action")
	await shoot(36)
	push(0.0, -1.0)
	await shoot(40)
	push(0, 0)
	await shoot(24)
	await press("action")
	await shoot(34)


func _f_eau() -> void:
	await _settle(50)
	push(0.0, -0.5)
	await shoot(10)
	push(0, 0)
	put(Vector2(361.0, 140.2), -PI / 2.0)
	await shoot(8)
	await press("action")
	await shoot(48)
	push(0.3, -0.5)
	await shoot(40)
	push(0, 0)
	await shoot(10)


func _f_studio() -> void:
	put(g.home.spot("safe") + Vector2(0.0, 0.85), -PI / 2.0)
	await _settle()
	await shoot(6)
	await press("action")
	await until(func() -> bool: return g.shop.is_open, 40)
	await shoot(24)
	g._close_shop()
	await shoot(20)
	await go(g.home.spot("wardrobe") + Vector2(0.0, 0.85), 60)
	push(0, 0)
	await shoot(3)
	await press("action")
	await until(func() -> bool: return g.clothes.is_open, 40)
	await shoot(24)
	g._close_clothes()
	await shoot(20)
	await go(g.home.spot("bed") + Vector2(1.25, 0.2), 70)
	push(0, 0)
	await shoot(3)
	await press("action")
	await shoot(180)


func _buy(shop: String) -> void:
	var k := _keeper(shop)
	put(k.pos2 + Vector2(0.4, 2.0), -PI / 2.0)
	p.money = 900
	await _settle()
	await shoot(6)
	g._open_shop(k)
	await shoot(3)
	var look: Dictionary = p.look.duplicate(true)
	if shop == "salon":
		look.hair_style = "crest"
		look.hair = "#c98a3c"
	else:
		look.top_kind = "suit"
		look.top = "#3a4a66"
	g._bought_clothes(look, 20)
	g._close_clothes()


func _f_coiffeur() -> void:
	await _buy("salon")
	await shoot(110)


func _f_cabine() -> void:
	await _buy("clothes")
	await shoot(90)


func _f_grue() -> void:
	var c: Dictionary = g.port.gantries[1]
	put(c.pos + Vector2(-6.2, 7.2), PI)
	await _settle(60)
	await shoot(8)
	await press("action")
	await shoot(40)
	push(0, 1.0)
	await shoot(40)
	push(0, 0)
	await shoot(20)
	await press("horn")
	await shoot(44)


func _f_passerelle() -> void:
	# Loin des portiques, qui déchargent plus à l'est.
	put(g.port.harbor.gangway_foot(0) + Vector2(-4.0, -1.4), 0.6)
	g.camera.snap(p.pos2)
	await _settle(60)
	g.clock.hour = 12.24
	await until(func() -> bool: return g.port.harbor.ships[0].state == "leaving", 130)
	await shoot(80)


func _f_rue() -> void:
	# Un banc, un téléphone, un vélo couché.
	g._debug_command(["board velo 0"])
	var v := p.vehicle
	for i in 5:
		await process_frame
	g._exit_vehicle()
	put(v.pos2 + Vector2(-0.5, -1.7), PI / 2.0)
	v.fallen = true
	await _settle(70)
	await press("phone")
	await until(func() -> bool: return g.phone.is_open, 12)
	await shoot(20)
	g.phone.close()
	await shoot(14)
	await press("action")
	await shoot(48)
	push(1.0, 0.0)
	await shoot(34)
	push(-0.2, 0.0)
	await shoot(8)
	push(0, 0)
	await shoot(40)


const BENCH := Vector2(109.4, 109.3)


func _f_pluie() -> void:
	# Le banc de la place du Carillon : tourné vers la caméra, rien devant.
	var seats: Array = g.npcs.seats.duplicate()
	seats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector2).distance_to(BENCH) < (b.pos as Vector2).distance_to(BENCH))
	var seat: Dictionary = seats[0]
	put(seat.pos + Vector2(2.6, 1.6), PI - 0.4)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	var folk: Array = g.npcs.npcs.filter(func(q: Npc) -> bool: return q.state == Npc.State.WALK and g.npcs._idler(q) and q.id_number() % 10 < 6)
	var sits: Npc = folk[0]
	var front := Vector2.from_angle(seat.facing)
	for i in 3:
		var q: Npc = folk[i]
		q.pos2 = seat.pos + front * 0.9 if i == 0 else p.pos2 + Vector2(1.9 * i - 0.4, -1.2)
		q.facing = seat.facing if i == 0 else 1.2
		q.state = Npc.State.IDLE
		q.timer = 30.0
		q.glide.snap(q.pos2, q.facing)
	await _settle(40)
	await shoot(8)
	g.npcs._sit(sits, g.npcs.seats.find(seat), 1.6)
	await shoot(56)
	g._debug_command(["weather rain"])
	g.weather.rain = 0.9
	await shoot(50)
	g._debug_command(["weather clear"])
	g.weather.rain = 0.0
	await shoot(40)


func _f_plage() -> void:
	await _settle(40)
	push(1.0, 0.0)
	await shoot(50)
	push(-0.6, 0.7)
	await press("sprint")
	await shoot(40)
	push(0, 0)
	await shoot(24)


func _f_champ() -> void:
	await _settle(40)
	push(1.0, 0.0)
	await shoot(40)
	push(-0.8, 0.5)
	await shoot(44)
	push(0, 0)
	await shoot(24)


func _f_police() -> void:
	# En pleine rue : l'agent crie « Halte ! », on lui lance un fumigène, on file. La vue reste entre eux deux.
	var o: Npc = g.npcs.add_officer(p.pos2 + Vector2(7.0, 0.8), 991, true)
	o.facing = PI
	p.ammo["smoke"] = 3
	if not p.weapons.has("smoke"):
		p.weapons.append("smoke")
	p.weapon = "smoke"
	p.facing = 0.0
	await _settle(24)
	await shoot(6)
	g.police.crime("robbery", p.pos2)
	await shoot(16)
	await press("attack")
	await shoot(26)
	push(-1.0, 0.0)
	await shoot(44)
	push(0, 0)
	await shoot(10)
