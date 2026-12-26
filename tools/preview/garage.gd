extends SceneTree
## Vitrine : une ou plusieurs voitures de près, vues de face trois quarts, de profil et de dos, à la lumière du jeu.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1500x1000 -s tools/preview/garage.gd -- koa,k3 dossier/ [couleur] [heure]
## Une image par voiture (dossier/koa.png). « sheet » en 5e : toutes sur une seule planche, à la distance du jeu ; « big » : deux fois plus grand.

var cam := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var list := args[0].split(",")
	var hour := float(args[3]) if args.size() > 3 else 13.0
	var game: Node = load("res://scripts/game/game.gd").new()
	game._setup_environment()
	var env: Environment = game._env
	var sun: DirectionalLight3D = game._sun
	for c in game.get_children():
		game.remove_child(c)
		root.add_child(c)
	SkyLight.new(env, sun).apply(1.0 if hour > 20.0 else 0.0, hour)
	env.fog_enabled = false
	VehicleModel.set_night(hour > 20.0)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	floor_m.mesh = pm
	floor_m.material_override = MeshKit.mat(Color("#c9bfae"))
	root.add_child(floor_m)
	root.add_child(cam)
	cam.current = true
	var sheet := args.size() > 4 and args[4] == "sheet"
	var tints := ["#6f88a8", "#2b3f66", "#df7a34", "#e8c33c", "#5f6f52", "#2f9aa6", "#26282d", "#8fc63d", "#7fb4d6", "#c5352c", "#f0ede2", "#aeb4b8"]
	if sheet:
		var per := ceili(list.size() / 2.0)
		for i in list.size():
			for back in 2:
				_car(list[i], tints[i % tints.size()], Vector3((i % per - (per - 1) / 2.0) * 6.2, 0, (-3.4 if i < per else 9.0) + back * 5.6 - 5.0), -50.0 if back == 0 else 130.0)
		cam.fov = 28.0
		_look(Vector3(0, 32, 34), Vector3(0, 0, 0.4))
		await _shot(args[1] + "sheet.png")
	else:
		# Quatre vues sur une même planche : trois quarts avant, trois quarts arrière, profil, face.
		var pane := Vector2i(800, 520) * (2 if args.size() > 4 and args[4] == "big" else 1)
		var vp := SubViewport.new()
		vp.size = pane
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		root.remove_child(cam)
		vp.add_child(cam)
		cam.current = true
		cam.fov = 15.0
		for style in list:
			var tint: String = args[2] if args.size() > 2 and args[2] != "" else tints[list.find(style) % tints.size()]
			var car := _car(style, tint, Vector3.ZERO, 0.0)
			var out := Image.create(pane.x * 2, pane.y * 2, false, Image.FORMAT_RGBA8)
			var far := 11.6 + maxf(0.0, float(preload("res://data/vehicles.gd").spec(style).length) - 4.0) * 3.0
			for i in 4:
				car.rotation.y = deg_to_rad([-48.0, 130.0, 0.0, -90.0][i])
				_look(Vector3(0, [3.6, 3.6, 1.6, 2.0][i], far), Vector3(0, 0.68, 0))
				for k in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				out.blit_rect(img, Rect2i(Vector2i.ZERO, pane), Vector2i(i % 2, i / 2) * pane)
			out.save_png(args[1] + style + ".png")
			car.free()
	game.free()
	quit()


func _car(style: String, tint: String, at: Vector3, deg: float) -> Node3D:
	var v := VehicleModel.new(Color(tint), style)
	v.position = at
	v.rotation.y = deg_to_rad(deg)
	root.add_child(v)
	return v


func _shot(path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _look(from: Vector3, at: Vector3) -> void:
	cam.position = from
	cam.look_at_from_position(from, at)
