extends SceneTree
## Le héros en studio (étape 40), éclairé comme en ville à 11 h. Sans la ville : une photo en quelques secondes.
## godot … -s tools/preview/heros.gd -- <quoi> <sortie.png>
##   turn : quatre angles de près ; game : vu par la caméra du jeu ; face : visage et expressions ;
##   wear : le héros habillé autrement (boutique, coiffeur, visage) ; wind : le foulard selon l'allure ; bande:jab,cross,fall… : chaque geste image par image (une ligne par
##   geste ; ajouter @150 pour le voir tourné à 150°) ; armes:bat,pistol… : chaque arme portée, visée, rangée (une ligne par arme) ; tri : nombre de triangles (sans image).

var cam := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind: String = args[0]
	if kind == "tri":
		_count()
		quit()
		return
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
	cam.fov = 20.0
	if kind.begins_with("bande:"):
		var rows := kind.trim_prefix("bande:").split(",")
		for i in rows.size():
			_strip(rows[i], (i - (rows.size() - 1) / 2.0) * 4.5)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 9.6
		_aim(Vector3(0, 30.0 * sin(0.7) + 0.95, 30.0 * cos(0.7)), Vector3(0, 0.95, 0))
	if kind.begins_with("armes:"):
		var list := kind.trim_prefix("armes:").split(",")
		for i in list.size():
			_arms(list[i], (i - (list.size() - 1) / 2.0) * 4.3)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 3.2 * list.size()
		_aim(Vector3(0, 30.0 * sin(0.7) + 0.95, 30.0 * cos(0.7)), Vector3(0, 0.95, 0))
	match kind:
		"turn":
			for i in 5:
				_person(Player.LOOK, Vector3(-5.6 + i * 2.8, 0, 0), [85.0, 40.0, -5.0, -60.0, -115.0][i])
			_aim(Vector3(0, 6.5, 16.5), Vector3(0, 1.15, 0))
		"game":
			for i in 7:
				_person(Player.LOOK, Vector3(-8.4 + i * 2.8, 0, 0), 90.0 - i * 45.0)
			cam.fov = 28.0
			_aim(Vector3(0, 36.0 * sin(PI / 4), 36.0 * cos(PI / 4)), Vector3(0, 0.6, 0))
		"face":
			var list := ["", "effort", "pain", "fear", "angry", "ko"]
			for i in list.size():
				var m := _person(Player.LOOK, Vector3(-5.0 + i * 2.0, 0, 0), 78.0)
				m._put_face(list[i])
				m.expression = list[i]
			_aim(Vector3(0, 3.6, 11.5), Vector3(0, 1.75, 0))
		"wear":
			const W := preload("res://data/clothes.gd")
			const S := preload("res://data/salon.gd")
			var sets := [
				[["top", 1, 4], ["pants", 3, 3], ["shoes", 3, 2]], [["top", 4, 1], ["shoes", 1, 0]], [["top", 2, 8], ["hat", 2, 3], ["glasses", 1, 0]],
				[["top", 0, 7], ["pants", 2, 0], ["bag", 1, 5]], [["top", 8, 12], ["hat", 1, 4]], [["top", 3, 9], ["shoes", 4, 0]], [["mask", 1, 1], ["neck", 0, 0]]]
			var faces := [["a", "afro", "open"], ["b", "side", "half"], ["h", "short", "grown"], ["c", "locks", "set"], ["e", "bald", "grown"], ["d", "long", "lash"], ["j", "masses", "set"]]
			for i in sets.size():
				var look: Dictionary = Player.LOOK
				for it: Array in sets[i]:
					look = W.apply(look, it[0], it[1], it[2])
				look = S.apply(look, "head", S.ids("head").find(faces[i][0]))
				look = S.apply(look, "hair", S.ids("hair").find(faces[i][1]))
				look = S.apply(look, "eyes", S.ids("eyes").find(faces[i][2]))
				if i == 4:
					look = S.apply(look, "beard", 5)
				if i == 5:
					look = S.apply(look, "body", 1)
				_person(look, Vector3(-8.4 + i * 2.8, 0, 0), 70.0)
			cam.fov = 24.0
			_aim(Vector3(0, 7.5, 19.5), Vector3(0, 1.1, 0))
		"wind":
			for i in 6:
				var m := _person(Player.LOOK, Vector3(-7.0 + i * 2.8, 0, 0), [180.0, 180.0, 180.0, -60.0, -60.0, -60.0][i])
				_walk(m, [0.0, 6.4, 9.4][i % 3])
			_aim(Vector3(0, 6.5, 19.5), Vector3(0, 1.15, 0))
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	game.free()
	quit()


## Un geste, huit moments : autant de figurines, chacune arrêtée un peu plus tard que sa voisine.
const TIMES := {
	"near": [0.0, 0.05, 0.14, 0.14, 0.2, 0.2, 0.16, 0.3],
	"jab": [0.0, 0.04, 0.07, 0.11, 0.2, 0.34, 0.41, 0.5], "cross": [0.0, 0.04, 0.07, 0.11, 0.2, 0.34, 0.41, 0.5],
	"upper": [0.0, 0.05, 0.08, 0.12, 0.22, 0.4, 0.5, 0.6], "wrench": [0.0, 0.05, 0.09, 0.13, 0.2, 0.36, 0.45, 0.58],
	"bat": [0.0, 0.05, 0.1, 0.14, 0.2, 0.4, 0.52, 0.65], "knife": [0.0, 0.04, 0.07, 0.1, 0.17, 0.3, 0.38, 0.48],
	"fall": [0.0, 0.03, 0.06, 0.09, 0.12, 0.15, 0.17, 0.4], "rise": [0.0, 0.1, 0.2, 0.32, 0.44, 0.54, 0.64, 0.72],
	"flinch": [0.0, 0.03, 0.07, 0.12, 0.18, 0.26, 0.36, 0.5], "side": [0.0, 0.03, 0.07, 0.12, 0.18, 0.26, 0.36, 0.5],
	"limp": [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7], "run": [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35],
}
const IDLES := [0.0, 0.12, 0.3, 0.5, 0.7, 0.95, 1.2, 1.5]


func _strip(what: String, z: float) -> void:
	var name := what.get_slice("@", 0)
	var deg := float(what.get_slice("@", 1)) if "@" in what else 35.0
	var times: Array = TIMES.get(name, IDLES)
	for i in 8:
		var m := _person(Player.LOOK, Vector3(-9.8 + i * 2.8, 0, z), deg)
		var life := m.vital()
		life.calm = false
		match name:
			"bat", "wrench", "knife":
				m.set_weapon(name)
				for k in 40:
					m.animate(0.0, 1.0 / 60.0)
		var left := 3.0
		var t := 0.0
		match name:
			"jab": m.attack("melee")
			"near":
				var foe := _person(Npc.LOOKS.NAMED["Gaston"], m.position + Vector3(cos(m.rotation.y), 0, -sin(m.rotation.y)) * 1.15, deg + 180.0)
				foe.supple = false
				m.gestures()._blow_side = -1.0 if i % 2 == 0 else 1.0
				m.attack("melee", i >= 6, 1.15)
			"cross":
				m.gestures()._blow_side = -1.0
				m.attack("melee")
			"upper": m.attack("melee", true)
			"bat", "wrench", "knife": m.attack("melee")
			"flinch": life.hit(Vector2.from_angle(-m.rotation.y) * -1.0, 0.5)
			"side": life.hit(Vector2.from_angle(-m.rotation.y + PI / 2), 0.5)
			"limp":
				life.wounded = 1.0
				for k in 40:
					m.animate(6.4, 1.0 / 60.0)
			"run": _walk(m, 9.4)
			"rise":
				for k in 40:
					m.animate(0.0, 1.0 / 60.0, life.floor_step(1.0 / 60.0, true, 3.0, false))
				left = FigureLife.DATA.GET_UP
			"fall": pass
			_:
				life.calm = true
				life.begin(name)
				life._act_dir = 1.0
		while t < times[i] - 0.001:
			var dt := minf(1.0 / 120.0, times[i] - t)
			t += dt
			var lying := 0.0
			if name == "fall":
				lying = life.floor_step(dt, true, 3.0, false)
			elif name == "rise":
				left -= dt
				lying = life.floor_step(dt, left > 0.0, left, false)
			m.animate({"limp": 6.4, "run": 9.4}.get(name, 0.0), dt, lying)
		# Le visage ne se remodèle qu'une fois par image : ici on le pose à la main.
		m._put_face(m.expression)


## Une arme : au repos (de face, de trois quarts, de dos), en marchant, en courant, en visant ou en frappant (deux
## moments), rechargée ou accroupi, rangée (de dos, de côté).
func _arms(id: String, z: float) -> void:
	var gun: bool = id in CharacterModel.GUNS
	for i in 10:
		var m := _person(Player.LOOK, Vector3(-12.6 + i * 2.8, 0, z), [80.0, 20.0, -110.0, 35.0, -30.0, 35.0, -60.0, 60.0, -110.0, 20.0][i])
		var a := m.gestures()
		m.vital().calm = false
		a.set_owned(["fists", id])
		if i < 8:
			m.set_weapon(id)
		for k in 50:
			m.animate(0.0, 1.0 / 60.0)
		match i:
			3: _walk(m, 6.4)
			4: _walk(m, 9.4)
			5, 6:
				if gun:
					a.aiming = true
				else:
					m.attack("melee")
				for k in 20 if gun else [6, 11][i - 5]:
					m.animate(0.0, 1.0 / 60.0)
			7:
				for k in 30:
					if gun:
						a.reload = 0.35
					else:
						m.crouch = minf(1.0, m.crouch + 0.1)
					m.animate(0.0, 1.0 / 60.0)
		m._put_face(m.expression)


## Marche sur place : le corps avance puis on le remet à sa place, tissu compris.
func _walk(m: CharacterModel, speed: float) -> void:
	var at := m.position
	var dir := Vector3(cos(m.rotation.y), 0, -sin(m.rotation.y))
	m.phase = 0.6
	m.position = at - dir * speed
	for i in 60:
		m.position += dir * speed / 60.0
		m.animate(speed, 1.0 / 60.0)
	m.position = at


func _person(look: Dictionary, pos: Vector3, deg: float) -> CharacterModel:
	var m := CharacterModel.new(look)
	m.supple = true
	m.position = pos
	m.rotation.y = deg_to_rad(-deg)
	root.add_child(m)
	for i in 30:
		m.animate(0.0, 1.0 / 60.0)
	return m


func _aim(from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(from, at)


func _count() -> void:
	var m := CharacterModel.new(Player.LOOK)
	var total := 0
	var lines := []
	for n: String in m.pieces:
		var t := 0
		for p: Dictionary in PlantKit.parts(n):
			t += (p.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		total += t
		lines.append("%s %d" % [n, t])
	print(" · ".join(lines))
	print("total ", total, " triangles")
	m.free()
