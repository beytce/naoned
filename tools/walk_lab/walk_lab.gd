extends Node3D
## Page d'essai de la démarche (demande du porteur : « tester ce point uniquement, facilement sur téléphone »).
## Une petite place, le vrai personnage, sa vraie marche (Player, Gait, CharacterModel) et la vraie caméra :
## ce qu'on règle ici se reporte tel quel dans le jeu. Rien d'autre n'est chargé.
## Dans le navigateur, les pouces et les réglages sont dessinés par la page (shell.html, objet window.lab) ;
## ailleurs, manette ou clavier comme dans le jeu.

const HALF := 27.0
const PIECES := [
	# modèle, x, z, taille, demi-tour (rad), rayon ou demi-côtés qui arrêtent, hauteur (0 : on ne monte pas dessus)
	["fountain_0", 0.0, -2.0, 1.0, 0.0, 0.0, 0.0],
	["tree_plane_0", -17.0, -13.0, 1.0, 0.4, 0.5, 0.0], ["tree_plane_1", 16.0, -15.0, 1.0, 2.0, 0.5, 0.0],
	["tree_plane_2", -20.0, 8.0, 1.0, 1.1, 0.5, 0.0], ["tree_pine_0", 21.0, 5.0, 1.0, 0.0, 0.5, 0.0],
	["tree_olive_0", -8.0, -20.0, 1.0, 0.0, 0.5, 0.0], ["tree_olive_1", 7.0, -21.0, 1.0, 1.0, 0.5, 0.0],
	["tree_cypress_0", -24.0, -20.0, 1.0, 0.0, 0.5, 0.0], ["tree_cypress_1", 24.0, -21.0, 1.0, 0.0, 0.5, 0.0],
	["bush_flower_0", -14.0, -19.0, 1.0, 0.0, 0.8, 0.0], ["bush_flower_1", 13.0, -20.0, 1.0, 0.6, 0.8, 0.0],
	["bush_0", 24.0, -8.0, 1.0, 0.0, 0.8, 0.0], ["bush_1", -24.5, -4.0, 1.0, 0.0, 0.8, 0.0],
	["pot_0", -9.0, 12.0, 1.6, 0.0, 0.45, 0.0], ["pot_1", -5.4, 12.0, 1.6, 0.0, 0.45, 0.0], ["pot_2", -1.8, 12.0, 1.6, 0.0, 0.45, 0.0],
	["pot_3", 1.8, 12.0, 1.6, 0.0, 0.45, 0.0], ["pot_0", 5.4, 12.0, 1.6, 0.0, 0.45, 0.0], ["pot_1", 9.0, 12.0, 1.6, 0.0, 0.45, 0.0],
]
## Obstacles bas à sauter : x, z, largeur, profondeur, hauteur.
const LOW := [[14.5, -4.0, 5.0, 0.6, 0.6], [14.5, 1.0, 5.0, 0.6, 0.8], [-15.0, -3.0, 2.4, 2.4, 0.55], [-13.2, 0.4, 2.0, 2.0, 0.9]]

var player := Player.new()
var camera := CameraRig.new()
var _page: JavaScriptObject
var _floor := []
var _acc := 0.0
var _jumped := 0
var _env := Environment.new()
var _sun := DirectionalLight3D.new()


func _ready() -> void:
	Controls.setup()
	_light()
	_place()
	add_child(player)
	player.pos2 = Vector2(0, 6)
	player.facing = PI / 2
	player.footing = _footing
	player.glide.snap(player.pos2, player.facing)
	player.model.position.y = 0.05
	add_child(camera)
	camera.current = true
	camera.snap(player.pos2)
	if OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("lab")
	for i in 60:
		_follow(0.1)
	if _page:
		_page.ready = true


func _light() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 4.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 2.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 70.0
	add_child(_sun)
	var sky := SkyLight.new(_env, _sun)
	add_child(sky.fill)
	sky.apply(0.0, 15.5)
	_env.fog_enabled = false
	# (Pas de réglage de couleurs après coup ici : un peu plus de ciel dans les ombres.)
	_env.ambient_light_energy = 0.95


func _place() -> void:
	var kit := MeshKit.new()
	kit.pattern = MeshKit.PATTERN.grass
	kit.box(0, -0.4, 0, HALF * 2 + 60, 0.4, HALF * 2 + 60, Color("#70a75c"))
	kit.pattern = 0
	# Un anneau clair à suivre du pouce, pour sentir les courbes, et deux lignes droites pour les départs.
	var ring := 72
	for i in ring:
		var a := TAU * i / ring
		kit.box(cos(a) * 8.6, 0.0, -2.0 + sin(a) * 8.6, 1.5, 0.02 + 0.004 * (i % 2), 0.86, Color("#d3c7ac") if i % 2 else Color("#c6b898"), 0.0, -a)
	kit.cylinder(0, 0, -2.0, 4.4, 4.4, 0.03, Color("#c4b594"), 40)
	for i in 14:
		kit.box(-13.0 + i * 2.0, 0.0, 15.0, 1.8, 0.02, 1.7, Color("#d3c7ac") if i % 2 else Color("#c6b898"))
		kit.box(-13.0 + i * 2.0, 0.0, 9.0, 1.8, 0.02, 1.7, Color("#d3c7ac") if i % 2 else Color("#c6b898"))
	var body := StaticBody3D.new()
	for b: Array in LOW:
		kit.box(b[0], 0.0, b[1], b[2], b[4] - 0.12, b[3], Color("#b39a78"), 0.12)
		kit.box(b[0], b[4] - 0.14, b[1], b[2] + 0.12, 0.14, b[3] + 0.12, Color("#d8ccb4"), 0.06)
		_floor.append(Rect2(b[0] - b[2] / 2.0, b[1] - b[3] / 2.0, b[2], b[3]).grow(0.2))
		_block(body, Vector3(b[0], b[4] / 2.0, b[1]), Vector3(b[2], b[4], b[3]))
	for t: Array in PIECES:
		PlantKit.place(kit, t[0], Vector3(t[1], 0, t[2]), t[4], Vector3.ONE * float(t[3]))
		var r: float = t[5] if t[5] > 0.0 else 2.2
		_block(body, Vector3(t[1], 1.5, t[2]), Vector3(r * 2, 3, 0), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 70:
		var p := Vector2(rng.randf_range(-HALF, HALF), rng.randf_range(-HALF, HALF))
		if p.distance_to(Vector2(0, -2)) < 11.0 or (absf(p.x) < 15.0 and p.y > 7.0 and p.y < 17.0):
			continue
		PlantKit.place(kit, "daisies_%d" % (i % 3), Vector3(p.x, 0, p.y), rng.randf() * TAU)
	for side in 4:
		# Le tour de la place : une haie.
		var d := Vector2.from_angle(side * PI / 2)
		for i in range(-13, 14):
			var q := d * HALF + d.orthogonal() * i * 2.0
			PlantKit.place(kit, "hedge_0", Vector3(q.x, 0, q.y), -d.angle() + PI / 2, Vector3(1.0, 1.0, 1.0))
		var wall := Vector3(1.4, 4, HALF * 2) if side % 2 == 0 else Vector3(HALF * 2, 4, 1.4)
		_block(body, Vector3(d.x * HALF, 2, d.y * HALF), wall)
	add_child(body)
	var decor := MeshInstance3D.new()
	decor.mesh = kit.build()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/render/decor.gdshader")
	mat.set_shader_parameter("ground_tex", preload("res://assets/textures/ground_noise.png"))
	decor.material_override = mat
	add_child(decor)


func _block(body: StaticBody3D, at: Vector3, size: Vector3, round := false) -> void:
	var c := CollisionShape3D.new()
	if round:
		var s := CylinderShape3D.new()
		s.radius = size.x / 2.0
		s.height = size.y
		c.shape = s
	else:
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
	c.position = at
	body.add_child(c)


func _footing(p: Vector2, h: float) -> float:
	var best := 0.0
	for i in LOW.size():
		var top: float = LOW[i][4]
		if h > 0.0 and top <= h + 0.12 and top > best and (_floor[i] as Rect2).has_point(p):
			best = top
	return best


func _physics_process(delta: float) -> void:
	var move := Controls.move()
	var run := Controls.running()
	var held := Input.is_action_pressed("jump")
	if Input.is_action_just_pressed("jump"):
		player.ask_jump()
	if _page:
		var stick := Vector2(float(_page.x), float(_page.y))
		if stick != Vector2.ZERO:
			move = stick
		run = run or bool(_page.run)
		held = held or bool(_page.held)
		if int(_page.jumps) != _jumped:
			_jumped = int(_page.jumps)
			player.ask_jump()
		Gait.pace = float(_page.pace)
		Gait.snap = float(_page.snap)
		Gait.life = float(_page.life)
	player.walk(delta, move, run, held)
	if player.landed > 0.0:
		player.model.bounce(clampf(player.landed / 7.5, 0.0, 1.0))
		player.landed = 0.0
	Glide.tick += 1
	player.glide.step(player.pos2, player.facing)


func _follow(delta: float) -> void:
	var size := get_viewport().get_visible_rect().size
	# Sur un téléphone tenu debout, la caméra du jeu recule beaucoup : ici on garde le personnage bien visible.
	var near := 0.66 if size.x < size.y else 1.0
	camera.zoom = near * (0.55 if _page and bool(_page.close) else 1.0)
	camera.follow(player.glide.pos, player.vel2, "foot", 0.0, delta, 0.0)


func _process(delta: float) -> void:
	Glide.part = Engine.get_physics_interpolation_fraction()
	player.glide.show()
	var hop := lerpf(player.hop_before, player.hop, Glide.part)
	player.model.position.y = 0.05 + hop
	player.model.lift = maxf(0.0, hop - player.under)
	player.model.airborne = player.jumping
	player.model.rise = player.hop_v
	player.show_facing()
	player.model.animate(player.speed(), delta)
	_follow(delta)
	_acc += delta
	if _page and _acc > 0.5:
		_acc = 0.0
		_page.fps = Engine.get_frames_per_second()
