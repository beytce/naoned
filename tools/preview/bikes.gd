extends SceneTree
## Planche des deux-roues (étape 41) : chaque machine dans chaque pose, avec ou sans pilote.
## godot --path . -s tools/preview/bikes.gd -- sortie.png style[,style…] pose[,pose…] [cap°] [inclinaison°] [case m]
## poses : park, idle, ride, fast, left, right, wheelie, air, fallen, stand

const PLAYER := preload("res://scripts/entities/player.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var styles: PackedStringArray = a[1].split(",")
	var poses: PackedStringArray = a[2].split(",")
	var turn := float(a[3]) if a.size() > 3 else 30.0
	var tilt := float(a[4]) if a.size() > 4 else 25.0
	var cell := float(a[5]) if a.size() > 5 else 3.4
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
	VehicleModel.boat_material = mat
	var paints := {"libellule": "#7fb3a4", "rascasse": "#b8322a", "chevrette": "#e0912f", "dorade": "#e8662f"}
	var made := []
	for r in styles.size():
		for c in poses.size():
			var style := styles[r]
			var def := {"id": "t%d_%d" % [r, c * 2], "style": style, "color": paints.get(style, "#4f6f8f"), "x": (c - (poses.size() - 1) / 2.0) * cell, "y": (r - (styles.size() - 1) / 2.0) * cell, "heading": turn}
			var v: Vehicle = Boat.new(def) if Boat.is_boat(style) else Vehicle.new(def)
			world.add_child(v)
			var look: Dictionary = PLAYER.LOOK.duplicate(true)
			if style != "dorade" and "helmet_ride" in OS.get_cmdline_user_args():
				look["hair_style"] = "lid"
			_pose(v, poses[c], look)
			made.append([v, poses[c]])
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 80.0
	floor_mesh.mesh = plane
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("#a9a49a")
	floor_mesh.material_override = grey
	world.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var view := root.get_visible_rect().size
	cam.size = maxf(styles.size() * cell * maxf(sin(deg_to_rad(tilt)), 0.35) + 2.6 * cos(deg_to_rad(tilt)), poses.size() * cell * view.y / view.x)
	cam.rotation_degrees.x = -tilt
	cam.position = cam.basis.z * 60.0 + Vector3(0, 1.0, 0)
	cam.far = 200.0
	world.add_child(cam)
	cam.make_current()
	for i in 150:
		for m: Array in made:
			_hold(m[0], m[1])
			(m[0] as Vehicle).model.sync(m[0], 1.0 / 60.0)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	print("planche : %d machines" % made.size())
	quit()


func _pose(v: Vehicle, pose: String, look: Dictionary) -> void:
	if pose == "park" or pose == "fallen":
		v.fallen = pose == "fallen"
		return
	v.occupied = true
	v.model.set_driver(look)


func _hold(v: Vehicle, pose: String) -> void:
	v.speed = {"park": 0.0, "idle": 0.0, "fallen": 0.0, "ride": 9.0, "fast": 26.0, "left": 14.0, "right": 14.0, "wheelie": 12.0, "air": 16.0, "stand": 9.0}[pose]
	v.lateral = {"left": -20.0, "right": 20.0}.get(pose, 0.0)
	v.steer = {"left": -0.25, "right": 0.25}.get(pose, 0.0)
	var b := v.sim as BikePhysics
	if b:
		b.rear_up = 0.6 if pose == "wheelie" else 0.0
		b.air = 0.8 if pose == "air" else 0.0
		b.nose = 0.15 if pose == "air" else 0.0
		b.surface = "dirt" if pose == "stand" else "asphalt"
	v.position.y = 0.8 if pose == "air" else 0.0
