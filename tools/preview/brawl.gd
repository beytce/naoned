extends SceneTree
## Planche de la bagarre à mains nues : chaque coup image par image, l'autre l'encaisse.
## xvfb-run … -s tools/preview/brawl.gd -- sortie.png [coups…] [jeu]   (« jeu » : l'angle de la caméra du jeu)

const LOOKS := preload("res://data/looks.gd")
const TIMES := [-0.1, 0.03, 0.06, 0.09, 0.12, 0.16, 0.22, 0.3, 0.4, 0.55]
const CELL := Vector2i(192, 170)

var stage: SubViewport


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front() if not args.is_empty() else "bagarre.png"
	var game := args.has("jeu")
	args.erase("jeu")
	var moves: Array = args if not args.is_empty() else ["guard", "jab", "cross", "hook", "body"]
	stage = SubViewport.new()
	stage.size = CELL
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var cam := Camera3D.new()
	cam.fov = 28.0
	stage.add_child(cam)
	var mid := Vector3(0.95, 1.05, 0)
	if game:
		cam.look_at_from_position(mid + Vector3(0, 7.2, 7.2), mid)
	else:
		cam.look_at_from_position(mid + Vector3(0.6, 2.2, 8.6), mid)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.9
	stage.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8c8576")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#cfd6e6")
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#5d5648")
	floor_mi.material_override = mat
	stage.add_child(floor_mi)
	var sheet := Image.create(CELL.x * TIMES.size(), CELL.y * moves.size(), false, Image.FORMAT_RGB8)
	for r in moves.size():
		await _row(sheet, r, moves[r])
	sheet.save_png(out)
	print("planche : ", out)
	quit()


func _row(sheet: Image, r: int, what: String) -> void:
	var a := CharacterModel.new(Player.LOOK.duplicate(true), true)
	var b := CharacterModel.new(LOOKS.NAMED["Basile" if r % 2 else "Gégé"].duplicate(true))
	b.role = "docker"
	a.supple = true
	for m: CharacterModel in [a, b]:
		stage.add_child(m)
	b.position = Vector3(FigureBrawl.DATA.SPACE, 0, 0)
	b.basis = Basis(Vector3.UP, PI).scaled(Vector3.ONE * b.size)
	var fists := a.gestures().fists()
	var other := b.gestures().fists()
	var t := -0.7
	var land := FigureActs.lands_after("fists", what in FigureBrawl.DATA.HEAVY)
	var hit := false
	var speed := 0.0
	var dt := 1.0 / 120.0
	var spec: Dictionary = FigureBrawl.DATA.MOVES.get(what, {})
	for i in TIMES.size():
		while t < float(TIMES[i]):
			t += dt
			fists.ready = 0.5
			other.ready = 0.5
			if t >= 0.0 and t - dt < 0.0 and not spec.is_empty():
				fists.next = what
				fists._tell = 1.0
				a.attack("melee", what in FigureBrawl.DATA.HEAVY, FigureBrawl.DATA.SPACE)
				a.acts._blow_t = 0.0
			if t >= land and not hit and not spec.is_empty():
				hit = true
				b.vital().hit(Vector2(1, 0), 0.5, spec.where, spec.side)
				speed = 2.0
			speed = maxf(0.0, speed - dt * 9.0)
			b.position.x += speed * dt
			a.animate(0.0, dt)
			b.animate(speed, dt)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := stage.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, r * CELL.y))
	a.queue_free()
	b.queue_free()
	await process_frame
