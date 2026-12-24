extends SceneTree
## Banc des chutes (retour du porteur) : chaque façon d'être frappé, plusieurs fois de suite.
## Mesures, sans affichage : godot --headless --path . -s tools/preview/falls.gd
## Planche, image par image : … -s tools/preview/falls.gd -- sheet /chemin/planche.png [fist bat car…]

const KINDS := {"fist": [3.5, 0.0], "wrench": [3.5, 0.0], "bat": [3.5, 0.0], "bullet": [3.0, 0.0], "taser": [1.0, 0.0], "bump": [3.6, 0.0], "car": [9.0, 3.0], "blast": [7.0, 6.0], "throw": [6.0, 3.6], "drop": [1.5, 0.0]}


func _initialize() -> void:
	_run()


func _run() -> void:
	seed(5)
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 and args[0] == "sheet":
		await _sheet(args[1], args.slice(2))
	else:
		await _measure()
	quit()


func _figure(at: Vector3, who := "") -> CharacterModel:
	var look: Dictionary = preload("res://data/looks.gd").NAMED[who].duplicate(true) if who != "" else preload("res://data/looks.gd").random(_rng)
	var m := CharacterModel.new(look)
	root.add_child(m)
	m.position = at
	return m


var _rng := RandomNumberGenerator.new()


## Le point le plus bas de la figurine, et la partie du corps.
func _under(m: CharacterModel) -> Array:
	var low := 9.0
	var part := ""
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi == m.shadow or mi.mesh == null or not mi.is_visible_in_tree() or "neck_tails" in str(mi.mesh.get_meta("made_of", [])):
			continue
		var made := str(mi.mesh.get_meta("made_of", []))
		if "torso" in made or "hair" in made or "hat" in made or "cap" in made or "neck" in made:
			# (Le tissu et les mèches s'écrasent sur le sol, dans la matière : figure_move.gdshaderinc.)
			continue
		for at: Vector3 in CharacterModel.points_of(mi.mesh):
			var y := (mi.global_transform * at).y
			if y < low:
				low = y
				part = str(mi.mesh.get_meta("made_of", [])).left(60)
	return [low, part]


func _measure() -> void:
	await process_frame
	for how: String in KINDS:
		var times := []
		var lows := []
		var prone := 0
		var ways := []
		var far := []
		var cost := 0
		var ticks := 0
		var worst_part := ""
		var stretch := 0.0
		for k in 12:
			var m := _figure(Vector3(k * 6.0, 0, 0))
			m.rotation.y = _rng.randf() * TAU
			for i in 20:
				m.animate(0.0, 1.0 / 60.0)
			var push := Vector2.from_angle(_rng.randf() * TAU) * float(KINDS[how][0])
			var d := m.vital().collapse(Vector3(push.x, KINDS[how][1], push.y), how, Vector3.ZERO, 0.0, how == "bullet" and k % 2 == 0)
			var t := 0.0
			while d.awake and t < 6.0:
				var t0 := Time.get_ticks_usec()
				d.step(1.0 / 60.0)
				cost += Time.get_ticks_usec() - t0
				ticks += 1
				t += 1.0 / 60.0
			times.append(t)
			for b in Ragdoll.BONES.size():
				stretch = maxf(stretch, absf(d.p[Ragdoll.BONES[b][0]].distance_to(d.p[Ragdoll.BONES[b][1]]) / d._len[b] - 1.0))
			m.life.floor_step(1.0, true, INF, false)
			m.animate(0.0, 1.0 / 60.0)
			var u := _under(m)
			lows.append(u[0])
			if u[0] <= lows.min():
				worst_part = u[1]
			var c := d.pelvis()
			far.append(Vector2(c.x - k * 6.0, c.z).length())
			var h := d.get_up()
			prone += 1 if d.prone else 0
			ways.append(absf(angle_difference(h, push.angle())))
			m.queue_free()
		times.sort()
		print("%-7s posé en %.1f à %.1f s · au plus bas %.3f m (%s) · %2d/12 sur le ventre · glisse %.1f à %.1f m · os étirés %.0f %% · %d µs par tour" % [how, times[0], times[-1], lows.min(), worst_part, prone, far.min(), far.max(), stretch * 100.0, cost / maxi(1, ticks)])


func _sheet(path: String, only: Array) -> void:
	await process_frame
	var kinds := only if not only.is_empty() else KINDS.keys()
	var vp := root
	root.size = Vector2i(1920, 1080)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8fb0a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#b9c4d6")
	env.environment.ambient_light_energy = 0.5
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(200, 200)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#5d5648")
	floor_mesh.material_override = mat
	root.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 28.0
	root.add_child(cam)
	# Une ligne par chute, une colonne par instant : les mêmes corps, photographiés six fois.
	var times := [0.0, 0.1, 0.2, 0.3, 0.45, 0.7, 1.1, 1.65, 1.8, 1.95, 2.1, 2.2]
	var rows := kinds.size()
	var figures := []
	var gap := Vector2(3.4, 3.4)
	for r in rows:
		var m := _figure(Vector3.ZERO, ["", "Gaston", "", "Basile", "Norbert"][r % 5])
		m.rotation.y = _rng.randf_range(-0.6, 0.6) - PI / 2.0
		figures.append(m)
	cam.position = Vector3(0, 7.0, 7.0)
	cam.rotation.x = -PI / 4.0
	var cell := Vector2i(160, 170)
	var out := Image.create(cell.x * times.size(), cell.y * rows, false, Image.FORMAT_RGB8)
	root.size = cell * 2
	for r in rows:
		for o: CharacterModel in figures:
			o.visible = false
		var m: CharacterModel = figures[r]
		m.visible = true
		var how: String = kinds[r]
		for i in 30:
			m.animate(0.0, 1.0 / 60.0)
		var way := Vector2(1, 0).rotated(_rng.randf_range(-0.4, 0.4)) if r % 2 else Vector2(-1, 0).rotated(_rng.randf_range(-0.4, 0.4))
		var d := m.vital().collapse(Vector3(way.x * KINDS[how][0], KINDS[how][1], way.y * KINDS[how][0]), how, Vector3.ZERO, 0.0, how == "bullet")
		var t := 0.0
		for c in times.size():
			while t < times[c] - 0.001:
				d.step(1.0 / 60.0)
				var here := Vector2(m.position.x, m.position.z)
				here += d.lead(here, 1.0 / 60.0) / 60.0
				m.position = Vector3(here.x, 0, here.y)
				m.life.floor_step(1.0 / 60.0, t < 2.2, 2.2 - t if how != "bullet" else INF, false)
				if not is_nan(m.life.new_heading):
					m.basis = Basis(Vector3.UP, -m.life.new_heading).scaled(Vector3.ONE * m.size)
					m.life.new_heading = NAN
				m.animate(0.0, 1.0 / 60.0)
				t += 1.0 / 60.0
			var at := d.pelvis()
			cam.position = Vector3(at.x * 0.7, 6.9, at.z * 0.7 + 6.1)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(c * cell.x, r * cell.y))
	out.save_png(path)
