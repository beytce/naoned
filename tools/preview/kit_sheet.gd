extends SceneTree
## Planche de modèles : chaque objet posé sur une table grise, avec la matière du décor ou, pour ceux qu'on tient (« m_ »,
## « weapon_ »), dans la main d'une figurine. Rapide : pour regarder ce qui sort de Blender.
## godot --path . -s tools/preview/kit_sheet.gd -- sortie.png préfixe[,préfixe…] [colonnes] [taille de case en m] [inclinaison°]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var names: Array[String] = []
	PlantKit._load()
	for pre: String in a[1].split(","):
		for k: String in PlantKit._models:
			if k.begins_with(pre):
				names.append(k)
	var cols := int(a[2]) if a.size() > 2 else 6
	var cell := float(a[3]) if a.size() > 3 else 2.4
	var tilt := float(a[4]) if a.size() > 4 else 45.0
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#b9b4aa")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#cfd6e6")
	env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	world.add_child(sun)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/render/decor.gdshader")
	mat.set_shader_parameter("ground_tex", load("res://assets/textures/ground_noise.png"))
	var rows := ceili(names.size() / float(cols))
	for i in names.size():
		var at := Vector3((i % cols - (cols - 1) / 2.0) * cell, 0, (i / cols - (rows - 1) / 2.0) * cell)
		if names[i].begins_with("m_") or names[i].begins_with("weapon_"):
			var m := CharacterModel.new(load("res://scripts/entities/player.gd").LOOK)
			world.add_child(m)
			m.position = at
			m.rotation.y = -PI / 2.0 + 0.7
			m.animate(0.0, 0.016)
			m.hold_prop(names[i], true, Color("#a8483a"))
			m.gestures().reach(true, Vector3(0.36, 0.62, 0.16), 1.0, Vector3(-0.3, -0.5, 1.0))
		else:
			var kit := MeshKit.new()
			PlantKit.place(kit, names[i], Vector3.ZERO)
			var mi := MeshInstance3D.new()
			mi.mesh = kit.build()
			mi.material_override = mat
			mi.position = at
			mi.rotation.y = -0.6
			world.add_child(mi)
		var l := Label3D.new()
		l.text = names[i]
		l.font_size = 40
		l.pixel_size = cell * 0.0022
		l.modulate = Color("#2a2730")
		l.outline_size = 0
		l.position = at + Vector3(0, 0.02, cell * 0.42)
		l.rotation.x = -PI / 2.0
		world.add_child(l)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * cell * maxf(cols, rows) * 3.0
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.01
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("#a9a49a")
	floor_mesh.material_override = grey
	world.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var view := root.get_visible_rect().size
	cam.size = maxf(rows * cell * sin(deg_to_rad(tilt)) + cell * 0.9, cols * cell * view.y / view.x * 1.02)
	cam.rotation_degrees.x = -tilt
	cam.position = cam.basis.z * 60.0 + Vector3(0, cell * 0.2, 0)
	cam.far = 200.0
	world.add_child(cam)
	cam.make_current()
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	print("planche : %d modèles" % names.size())
	quit()
