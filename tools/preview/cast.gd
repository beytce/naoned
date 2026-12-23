extends SceneTree
## Les habitants refaits (étape 40) en studio. godot … -s tools/preview/cast.gd -- <turn|row|game|idle|act|face|roll> <sortie.png> [rôle,rôle…]
## ou -- hands <sortie.png> <geste,geste…> [rôle] [angle] : chaque geste utile (FigureTasks) en trois instants.

const CLOTHES := preload("res://data/clothes.gd")
const SALON := preload("res://data/salon.gd")

var cam := Camera3D.new()


## Tous les rôles : les équipes (deux visages chacune), les personnages nommés (par leur nom), vingt passants (p0 … p19).
static func looks() -> Dictionary:
	var L := Npc.LOOKS
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var out := {"hero": Player.LOOK, "police": L.officer(1, L.POLICE), "police2": L.officer(4, L.POLICE), "melon": L.member(r, L.MELON), "melon2": L.member(r, L.MELON),
		"lapin": L.member(r, L.LAPINS), "lapin2": L.member(r, L.LAPINS), "vigile": L.member(r, L.VIGILES), "vigile2": L.member(r, L.VIGILES),
		"douanier": L.officer(2, L.CUSTOMS), "douanier2": L.officer(3, L.CUSTOMS), "docker": L.docker(0), "docker2": L.docker(1), "docker3": L.docker(2),
		"marin": L.member(r, L.SAILORS[0]), "marin2": L.member(r, L.SAILORS[1]), "marin3": L.member(r, L.SAILORS[2]),
		"marchand": L.worker(r, "apron", "sunhat"), "marchand2": L.worker(r, "apron", "scarf"), "cueilleur": L.worker(r, "overalls", "sunhat"),
		"keeper": L.NAMED["Monsieur Nougat"], "lady": L.WALKERS[0], "elder": L.WALKERS[1], "young": L.WALKERS[2]}
	out.merge(L.NAMED)
	for i in 20:
		out["p%d" % i] = L.random(r)
	# Le héros devant l'armoire et chez le coiffeur : « top3 », « hat5 », « hair12 », « beard4 », « eyes2 »…
	for sec: Dictionary in CLOTHES.SECTIONS:
		for m in sec.models.size():
			var c: int = (m * 3 + 4) % maxi(1, sec.colors.size())
			out[sec.id + str(m)] = CLOTHES.apply(Player.LOOK, sec.id, m, c)
	for sec: Dictionary in SALON.HAIR_SECTIONS + SALON.FACE_SECTIONS:
		for m in sec.models.size():
			out[sec.id + str(m)] = SALON.apply(Player.LOOK, sec.id, m)
	# La barbe de trois jours sur chaque tête : « stub0 » … « stub6 ».
	for h in SALON.ids("head").size():
		var one: Dictionary = SALON.apply(Player.LOOK, "head", h)
		one.beard = "stubble"
		out["stub%d" % h] = one
	return out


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
	# Les couleurs du jeu (étalonnage), sans le flou.
	var post := CanvasLayer.new()
	var lens := ColorRect.new()
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.material = ShaderMaterial.new()
	(lens.material as ShaderMaterial).shader = load("res://scripts/render/tilt_shift.gdshader")
	(lens.material as ShaderMaterial).set_shader_parameter("blur", 0.0)
	(lens.material as ShaderMaterial).set_shader_parameter("soft", 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0)
	post.add_child(lens)
	root.add_child(post)
	await process_frame
	var all := looks()
	var who: Array = Array(args[2].replace("_", " ").split(",")) if args.size() > 2 else all.keys().slice(0, 12)
	match args[0]:
		"turn", "face":
			var angles := [80.0, 35.0, -90.0] if args[0] == "turn" else [80.0, 45.0]
			for i in who.size():
				for j in angles.size():
					_person(all[who[i]], Vector3((i - (who.size() - 1) / 2.0) * 2.5, 0, (j - (angles.size() - 1) / 2.0) * 4.0), angles[j])
			cam.size = 9.0 if args[0] == "turn" else 5.6
			_aim(0.62)
		"row":
			# Par rangées de huit.
			var rows := ceili(who.size() / 8.0)
			for i in who.size():
				var n := mini(8, who.size() - i / 8 * 8)
				_person(all[who[i]], Vector3((i % 8 - (n - 1) / 2.0) * 1.95, 0, (i / 8 - (rows - 1) / 2.0) * 4.6), 68.0)
			cam.size = maxf(3.3 + (rows - 1) * 2.7, minf(8, who.size()) * 1.95 / 2.35)
			_aim(0.5)
			cam.v_offset = 0.33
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
		"act":
			# Un petit geste d'attente en six instants, par rôle : docker:brow,vigile:neck…
			for i in who.size():
				var one: PackedStringArray = who[i].split(":")
				for t in 6:
					var m := _person(all[one[0]], Vector3((t - 2.5) * 2.0, 0, (i - (who.size() - 1) / 2.0) * 3.2), 55.0)
					m.vital().begin(one[1])
					var d: Array = FigureLife.DATA.IDLE[one[1]]
					for k in int(60.0 * (d[0] + d[1] + d[2]) * (t + 0.5) / 6.0):
						m.animate(0.0, 1.0 / 60.0)
			cam.size = 2.6 * who.size() + 0.4
			_aim(0.7)
		"roll":
			# La roulade, image par image, de profil.
			for i in 14:
				var m := _person(all.get(args[2] if args.size() > 2 else "hero", all.hero), Vector3((i % 7 - 3) * 2.6, 0, (i / 7) * 4.0 - 2.0), 0.0)
				m.supple = true
				m.vital()
				for k in 20:
					m.animate(0.0, 1.0 / 60.0)
				for k in i + 1:
					m.roll = (k + 1) / 15.0
					m.animate(0.0, 1.0 / 30.0)
			cam.size = 7.6
			_aim(0.62)
		"hands":
			var look: Dictionary = all[args[3]] if args.size() > 3 else all.hero
			var deg := float(args[4]) if args.size() > 4 else 55.0
			for i in who.size():
				for j in 3:
					var m := _person(look, Vector3(-11.2 + (i % 4) * 6.4 + j * 1.95, 0, (i / 4 - 1) * 3.7), deg)
					_act(m, who[i], [0.4, 0.72, 0.97][j])
			cam.size = 9.6
			_aim(0.62)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	game.free()
	quit()


## Le geste arrêté à cette part de lui-même ; les boucles (« pry », « listen »…) à trois moments différents.
func _act(m: CharacterModel, id: String, part: float) -> void:
	var h := m.hands()
	if id == "wind":
		h.wind = 1.0
	elif id == "flee":
		h.haste = 1.0
	elif id == "calm":
		h.relief = FigureTasks.DATA.CALM_DOWN
		h.behind = 1.0
	elif id == "carry":
		_crate(m, 1.0)
		return
	elif FigureTasks.DATA.TASK.has(id):
		m.phone_out = id == "peek" and part > 0.5
		h.begin(id, m.global_transform * Vector3(0.95, 1.15, 0.0) if id in ["pay", "receive", "cash"] else Vector3.INF)
	else:
		h.work = id
		h.turn = part
	var whole := FigureTasks.length_of(id) if FigureTasks.DATA.TASK.has(id) else (FigureTasks.DATA.CALM_DOWN if id == "calm" else 0.9)
	var a: Array = FigureTasks.DATA.TASK.get(id, [0, 0, 0])
	var until := (float(a[0]) + float(a[1]) * (part - 0.4) / 0.57) if FigureTasks.DATA.TASK.has(id) else whole * part
	for k in int(60 * until):
		if id in ["lift", "drop", "load", "unload"]:
			_crate(m, h.go() if id in ["lift", "unload"] else 1.0 - h.go())
		m.animate(5.0 if id == "flee" else 0.0, 1.0 / 60.0)


func _crate(m: CharacterModel, k: float) -> void:
	var box: Node3D = m.get_node_or_null("Caisse")
	if box == null:
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, "crate_cigarettes", Transform3D(), 1.0, {})
		var mi := MeshInstance3D.new()
		mi.mesh = kit.build()
		mi.material_override = MeshKit.mat(Color.WHITE)
		mi.name = "Caisse"
		m.add_child(mi)
		box = mi
	var low := Transform3D(Basis(Vector3.UP, PI / 2.0), m.global_transform * Vector3(0.78, 0.0, 0.0))
	var up := m.body.global_transform * SmugglingView.hold_at()
	box.global_transform = SmugglingView._between(low, up, k, 0.1)
	m.hands().crate = m.body.global_transform.affine_inverse() * box.global_position
	if k >= 1.0:
		for i in 3:
			m.animate(0.0, 1.0 / 60.0)
			box.global_transform = m.body.global_transform * SmugglingView.hold_at()
			m.hands().crate = m.body.global_transform.affine_inverse() * box.global_position


func _person(look: Dictionary, at: Vector3, deg: float) -> CharacterModel:
	var m := CharacterModel.new(look)
	m.supple = look.get("role", "") == ""
	m.position = at
	m.rotation.y = deg_to_rad(deg - 180.0 if deg < 0.0 else deg - 180.0 + 180.0) - PI
	m.rotation.y = -deg_to_rad(deg)
	root.add_child(m)
	m.set_mask(true)
	m.vital().calm = false
	for i in 50:
		m.animate(0.0, 1.0 / 60.0)
	m.vital().calm = true
	return m


func _aim(pitch: float) -> void:
	cam.look_at_from_position(Vector3(0, 30.0 * sin(pitch) + 0.95, 30.0 * cos(pitch)), Vector3(0, 0.95, 0))
