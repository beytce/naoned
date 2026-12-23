extends SceneTree
## Les habitants refaits (étape 40) en studio. godot … -s tools/preview/cast.gd -- <turn|game|idle|face> <sortie.png> [rôle,rôle…]

var cam := Camera3D.new()


static func looks() -> Dictionary:
	var L := Npc.LOOKS
	var r := RandomNumberGenerator.new()
	r.seed = 11
	return {"hero": Player.LOOK, "police": L.officer(1, L.POLICE), "police2": L.officer(4, L.POLICE), "melon": L.member(r, L.MELON), "melon2": L.member(r, L.MELON), "keeper": L.NAMED["Monsieur Nougat"],
		"lady": L.WALKERS[0], "elder": L.WALKERS[1], "young": L.WALKERS[2]}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var game: Node = load("res://scripts/game/game.gd").new()
	game._setup_environment()
	var env: Environment = game._env
	var sun: DirectionalLight3D = game._sun
	for c in game.get_children():
		game.remove_child(c)
		root.add_child(c)
	SkyLight.new(env, sun).apply(0.0, 11.0)
	env.fog_enabled = false
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	ground.mesh = plane
	ground.material_override = MeshKit.mat(Color("#cbb594"))
	root.add_child(ground)
	root.add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var all := looks()
	var who: Array = Array(args[2].split(",")) if args.size() > 2 else all.keys()
	match args[0]:
		"turn", "face":
			var angles := [80.0, 35.0, -90.0] if args[0] == "turn" else [80.0, 45.0]
			for i in who.size():
				for j in angles.size():
					_person(all[who[i]], Vector3((i - (who.size() - 1) / 2.0) * 2.5, 0, (j - (angles.size() - 1) / 2.0) * 4.0), angles[j])
			cam.size = 9.0 if args[0] == "turn" else 5.6
			_aim(0.62)
		"game":
			for i in who.size():
				_person(all[who[i]], Vector3((i - (who.size() - 1) / 2.0) * 2.5, 0, 0), 75.0 - (i % 3) * 40.0)
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 28.0
			var to := Vector3(0, 0.6, 0)
			cam.look_at_from_position(Vector3(0, 36.0 * sin(PI / 4), 36.0 * cos(PI / 4)), to)
		"idle":
			for i in who.size():
				var acts: Array = FigureLife.DATA.ROLES[all[who[i]].role].idle
				var seen := []
				for a: String in acts:
					if not a in seen:
						seen.append(a)
				for j in seen.size():
					for t in 2:
						var m := _person(all[who[i]], Vector3(-7.0 + j * 5.2 + t * 2.4, 0, (i - (who.size() - 1) / 2.0) * 3.6), 55.0)
						m.vital().begin(seen[j])
						for k in int(60 * [0.45, 0.8][t]):
							m.animate(0.0, 1.0 / 60.0)
			cam.size = 2.75 * who.size()
			_aim(0.7)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	game.free()
	quit()


func _person(look: Dictionary, at: Vector3, deg: float) -> CharacterModel:
	var m := CharacterModel.new(look)
	m.supple = not look.has("role")
	m.position = at
	m.rotation.y = deg_to_rad(deg - 180.0 if deg < 0.0 else deg - 180.0 + 180.0) - PI
	m.rotation.y = -deg_to_rad(deg)
	root.add_child(m)
	m.vital().calm = false
	for i in 50:
		m.animate(0.0, 1.0 / 60.0)
	m.vital().calm = true
	return m


func _aim(pitch: float) -> void:
	cam.look_at_from_position(Vector3(0, 30.0 * sin(pitch) + 0.95, 30.0 * cos(pitch)), Vector3(0, 0.95, 0))
