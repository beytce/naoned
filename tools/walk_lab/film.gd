extends SceneTree
## Film de la démarche, image par image, pour la comparer aux vidéos de référence.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x480 -s tools/walk_lab/film.gd -- <dossier> [avant]
## Écrit aussi sur la console : rebond, dandinement et inclinaison de la tête, en % de la taille.

func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	if args.size() > 1 and args[1] == "avant":
		Gait.pace = 0.75
		Gait.snap = 3.0
		Gait.life = 0.2
	var game: Node = load("res://scripts/game/game.gd").new()
	game._setup_environment()
	var env: Environment = game._env
	var sun: DirectionalLight3D = game._sun
	for c in game.get_children():
		game.remove_child(c)
		root.add_child(c)
	SkyLight.new(env, sun).apply(0.0, 13.0)
	env.fog_enabled = false
	var ground := MeshInstance3D.new()
	var kit := MeshKit.new()
	for i in range(-8, 9):
		for j in range(-8, 9):
			kit.box(i * 2.0, -0.1, j * 2.0, 1.96, 0.1, 1.96, Color("#d8cba8") if (i + j) % 2 else Color("#cdbf9a"))
	ground.mesh = kit.build()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	ground.material_override = m
	root.add_child(ground)
	var p := Player.new()
	root.add_child(p)
	var cam := CameraRig.new()
	root.add_child(cam)
	cam.current = true
	cam.zoom = 0.5
	await process_frame
	var angle := deg_to_rad(155.0)
	var shot := 0
	var tops: Array[Vector3] = []
	var tilt := 0.0
	# Départ vers la gauche, longue courbe jusqu'à « vers la caméra », demi-tour, arrêt.
	for i in 170:
		await physics_frame
		var dir := Vector2.from_angle(angle)
		if i > 40 and i < 90:
			angle = move_toward(angle, deg_to_rad(85.0), deg_to_rad(1.6))
		elif i == 110:
			angle = deg_to_rad(-60.0)
		if i > 145:
			dir = Vector2.ZERO
		p.walk(1.0 / 60, dir, false, false)
		p.glide.snap(p.pos2, p.facing)
		p.show_facing()
		p.model.animate(p.speed(), 1.0 / 60)
		cam.follow(p.pos2, p.vel2, "foot", 0.0, 1.0 / 60)
		if i > 60 and i < 108:
			var side := Vector2.from_angle(p.facing).orthogonal()
			var top := p.model.head.global_position
			var off := Vector2(top.x, top.z) - p.pos2
			tops.append(Vector3(off.dot(side), top.y, off.dot(Vector2.from_angle(p.facing))))
		tilt = maxf(tilt, rad_to_deg(p.model.head.global_transform.basis.y.normalized().angle_to(Vector3.UP)))
		await RenderingServer.frame_post_draw
		if i % 3 == 0:
			var img := root.get_texture().get_image()
			var side := img.get_height() / 3
			img.get_region(Rect2i(img.get_width() / 2 - side / 2, int(img.get_height() * 0.45) - side / 2, side, side)).save_png("%s/%02d.png" % [out, shot])
			shot += 1
	var lo := tops[0]
	var hi := tops[0]
	for t in tops:
		lo = lo.min(t)
		hi = hi.max(t)
	var size := CharacterModel.HEAD_TOP * CharacterModel.SCALE
	print("taille %.2f m | dandinement %.1f %% | rebond %.1f %% | tête penchée %.1f° au plus" % [size, (hi.x - lo.x) / size * 100.0, (hi.y - lo.y) / size * 100.0, tilt])
	quit()
