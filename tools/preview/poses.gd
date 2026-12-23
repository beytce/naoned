extends SceneTree
## Planche de poses (étape 39) : le héros dans chaque geste, vu comme dans le jeu (45°) et de dos, sans la ville. Très court.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --fixed-fps 60 --resolution 1600x900 -s tools/preview/poses.gd -- sortie.png [cap en degrés]

const ALL := ["fists", "bat", "pistol", "shotgun", "smg", "sniper", "revolver"]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var turn := deg_to_rad(float(args[1]) if args.size() > 1 else 0.0)
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, -0.6, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8a8f98")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	world.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.4
	cam.position = Vector3(0, 20, 20)
	cam.rotation.x = -PI / 4.0
	world.add_child(cam)
	var look: Dictionary = load("res://scripts/entities/player.gd").new().look
	# [arme, réglage à chaque image]
	var poses := [
		["fists", func(_a: FigureActs, _t: float) -> void: pass],
		["bat", func(_a: FigureActs, _t: float) -> void: pass],
		["pistol", func(_a: FigureActs, _t: float) -> void: pass],
		["pistol", func(a: FigureActs, _t: float) -> void: a.aiming = true],
		["shotgun", func(_a: FigureActs, _t: float) -> void: pass],
		["shotgun", func(a: FigureActs, _t: float) -> void: a.aiming = true],
		["sniper", func(a: FigureActs, _t: float) -> void: a.aiming = true],
		["pistol", func(a: FigureActs, _t: float) -> void: a.reload = 0.2],
		["pistol", func(a: FigureActs, _t: float) -> void: a.reload = 0.5],
		["pistol", func(a: FigureActs, _t: float) -> void: a.reload = 0.75],
		["shotgun", func(a: FigureActs, _t: float) -> void: a.reload = 0.5],
		["fists", func(a: FigureActs, _t: float) -> void: a.raised = 1.0],
		["fists", func(a: FigureActs, _t: float) -> void: a.cuffed = 1.0],
		["fists", func(a: FigureActs, _t: float) -> void: a.calling = 1.0],
		["fists", func(a: FigureActs, t: float) -> void: a.say(1) if t < 0.02 else null],
	]
	var figures := []
	for i in poses.size():
		var m := CharacterModel.new(look)
		world.add_child(m)
		m.supple = true
		m.position = Vector3((i % 5 - 2) * 3.1, 0, (i / 5 - 1) * 4.1 + 0.8)
		m.rotation.y = -turn
		m.set_weapon(poses[i][0])
		m.gestures().set_owned(ALL if i < 7 else ["fists", poses[i][0]])
		figures.append(m)
	for f in 45:
		for i in poses.size():
			poses[i][1].call(figures[i].acts, (f - 27) / 60.0 if i == 14 else f / 60.0)
			if i == 14 and f == 27:
				figures[i].acts.say(1)
			figures[i].animate(0.0, 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
