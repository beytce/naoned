extends SceneTree
## Studio photo : rend une planche de personnages ou de véhicules avec la lumière du jeu.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x900 -s tools/preview/studio.gd -- <planche> <sortie.png> [heure]
## Planches : heroes, crowd, faces, hats, cars, cars_back, game (à la distance du jeu).

const VEHICLES := preload("res://data/vehicles.gd")
var cam := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind: String = args[0] if args.size() > 0 else "heroes"
	var out: String = args[1] if args.size() > 1 else "studio.png"
	var hour := float(args[2]) if args.size() > 2 else 13.0
	var game: Node = load("res://scripts/game/game.gd").new()
	game._setup_environment()
	var env: Environment = game._env
	var sun: DirectionalLight3D = game._sun
	for c in game.get_children():
		game.remove_child(c)
		root.add_child(c)
	var sky := SkyLight.new(env, sun)
	sky.apply(1.0 if hour > 20.0 else 0.0, hour)
	env.fog_enabled = false
	VehicleModel.set_night(hour > 20.0)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	floor_m.mesh = pm
	floor_m.material_override = MeshKit.mat(Color("#c9bfae"))
	root.add_child(floor_m)
	root.add_child(cam)
	cam.fov = 24.0
	cam.current = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	match kind:
		"heroes":
			for i in 4:
				_person(Player.LOOK, Vector3(-3.3 + i * 2.2, 0, 0), [90.0, 45.0, 0.0, -90.0][i])
			_look(Vector3(0, 2.2, 10.5), Vector3(0, 0.95, 0))
		"hero":
			# Le héros : de face, de dos, puis son visage de près.
			_person(Player.LOOK, Vector3(-2.2, 0, 0), 65.0)
			_person(Player.LOOK, Vector3(-0.6, 0, 0), -80.0)
			var big := Player.LOOK.duplicate()
			big.scale = 2.0
			_person(big, Vector3(1.7, -2.3, 0), 78.0)
			_look(Vector3(0, 1.7, 8.6), Vector3(0, 1.2, 0))
		"hero_hair":
			for i in 5:
				var one := Player.LOOK.duplicate()
				one.hair_style = ["short", "tousled", "side", "quiff", "buzz"][i]
				_person(one, Vector3(-2.8 + i * 1.4, 0, 0), 80.0)
			_look(Vector3(0, 2.4, 8.2), Vector3(0, 1.2, 0))
		"cuts":
			# Toutes les coupes du coiffeur (étape 23).
			var cuts: Array = preload("res://data/salon.gd").ids("hair")
			for i in cuts.size():
				var one := Player.LOOK.duplicate()
				one.hair_style = cuts[i]
				_person(one, Vector3(-4.8 + (i % 9) * 1.2, 1.9 if i < 9 else 0.0, 0), 65.0)
			_look(Vector3(0, 4.2, 27.0), Vector3(0, 1.85, 0))
			cam.fov = 21.0
		"newcuts":
			# Quelques coupes de près, de trois quarts et de profil arrière.
			var list: Array = args[3].split(",") if args.size() > 3 else ["afro", "mohawk", "locks", "slick"]
			for i in list.size() * 2:
				var one := Player.LOOK.duplicate()
				one.hair_style = list[i / 2]
				_person(one, Vector3(-3.7 + i * 1.05, 0, 0), 60.0 if i % 2 == 0 else -40.0)
			_look(Vector3(0, 2.6, 11.0), Vector3(0, 1.35, 0))
		"heads":
			# Les six visages : yeux posés et barbe de trois jours, puis d'autres traits.
			var kinds := ["h", "a", "b", "c", "d", "e"]
			for i in 12:
				var one := Player.LOOK.duplicate()
				one.head = kinds[i % 6]
				if i >= 6:
					one.merge({"eyes": ["open", "lash", "half", "happy", "lash", "grown"][i % 6], "mouth": ["smile", "lips", "flat", "grin", "frown", "smile"][i % 6],
						"beard": ["", "", "full", "goatee", "", "long"][i % 6], "skin": ["#7d4e33", "#f0c8a6", "#c98d62", "#a96f47", "#5f3a28", "#efbf9a"][i % 6]}, true)
				_person(one, Vector3(-3.0 + (i % 6) * 1.2, 1.9 if i < 6 else 0.0, 0), 80.0)
			_look(Vector3(0, 4.0, 19.0), Vector3(0, 1.85, 0))
			cam.fov = 21.0
		"crowd":
			for r in 2:
				for i in 7:
					_person(Npc.random_look(rng), Vector3(-5.1 + i * 1.7, 0, -r * 2.4), 90.0 + rng.randf_range(-35, 35))
			_look(Vector3(0, 4.6, 14.5), Vector3(0, 0.75, -0.8))
		"faces":
			for i in 4:
				_person(Npc.random_look(rng), Vector3(-2.1 + i * 1.4, 0, 0), 90.0 + (i - 1.5) * 18.0)
			_look(Vector3(0, 1.9, 7.0), Vector3(0, 1.25, 0))
		"hats":
			var styles := ["side", "quiff", "curly", "buzz", "bald", "ponytail", "wavy", "bob", "braids"]
			for i in styles.size():
				var l := Npc.random_look(rng)
				l.hair_style = styles[i]
				_person(l, Vector3(-6.0 + i * 1.5, 0, 0), 60.0)
			_look(Vector3(0, 3.4, 14.5), Vector3(0, 0.9, 0))
		"named", "named2":
			var names: Array = Npc.LOOKS.NAMED.keys()
			names = names.slice(0, 8) if kind == "named" else names.slice(8)
			for i in names.size():
				_person(Npc.LOOKS.NAMED[names[i]], Vector3(-6.3 + i * 1.8, 0, 0), 90.0 - (i - 3.5) * 6.0)
			_look(Vector3(0, 3.2, 18.5), Vector3(0, 1.1, 0))
		"cars", "cars_back":
			var list: Array = args[3].split(",") if args.size() > 3 else ["citadine", "berline", "taxi", "police", "camionnette", "pickup", "cabriolet"]
			var cols := ["#a83f3f", "#e9e6e0", "#e0c25a", "#f2efe8", "#8fb6d8", "#4f6f5a", "#b8322e", "#2f3a52", "#c9b89a", "#6f88a8"]
			var per := ceili(list.size() / 2.0) if list.size() > 3 else list.size()
			for i in list.size():
				var st: String = list[i]
				var spec := VEHICLES.spec(st)
				var v := VehicleModel.new(Color(spec.get("color", cols[i % cols.size()])), st)
				v.position = Vector3((i % per - (per - 1) / 2.0) * 5.6, 0, -(i / per) * 6.4)
				v.rotation.y = deg_to_rad((-50.0 if kind == "cars" else 130.0))
				root.add_child(v)
			if list.has("bus") and per == 1:
				_look(Vector3(0, 6.0, 25.0), Vector3(0, 1.0, 0))
			elif per == 2 and list.size() == 4:
				cam.fov = 17.0
				_look(Vector3(0, 10.0, 25.0), Vector3(0, 0.2, -2.8))
			elif per <= 2:
				_look(Vector3(0, 5.0, 9.5 if per == 1 else 17.0), Vector3(0, 0.6, 0))
			else:
				_look(Vector3(0, 13.0, 34.0 if per == 4 else 38.0), Vector3(0, 0.2, -2.6))
		"ride":
			# Avec leur conducteur : deux-roues et voitures, de profil.
			var list: Array = args[3].split(",") if args.size() > 3 else ["velo", "trottinette", "cabriolet", "citadine"]
			for i in list.size():
				var v := Vehicle.new({"id": "s%d" % i, "x": 0.0, "y": 0.0, "heading": 0.0, "kind": "extra", "style": list[i], "color": ["#4f8a7a", "#c4566a", "#b8322e", "#8fb6d8"][i % 4]})
				v.driver = Player.LOOK if i % 2 == 0 else Npc.random_look(rng)
				v.speed = 3.0
				root.add_child(v)
				v.set_physics_process(false)
				v.model.set_driver(v.driver)
				v.model.sync(v, 0.35)
				v.position = Vector3(-6.0 + i * 4.0, 0, 0)
				v.rotation.y = deg_to_rad(-25.0)
			_look(Vector3(0, 4.0, 19.0), Vector3(0, 0.9, 0))
		"wreck":
			# Abîmées : chocs avant, côté, arrière, puis carcasse brûlée.
			var hits := [Vector2(3, 0), Vector2(0, 2), Vector2(-3, 0), Vector2(3, 0)]
			var list: Array = args[3].split(",") if args.size() > 3 else ["citadine", "comtesse", "puce", "camionnette"]
			for i in list.size():
				var v := Vehicle.new({"id": "w%d" % i, "kind": "extra", "style": list[i], "x": 0.0, "y": 0.0, "heading": 0.0, "color": ["#8fb6d8", "#4f6f5a", "#b8322e", "#8fb6d8"][i % 4]})
				root.add_child(v)
				v.set_physics_process(false)
				for k in 4:
					v.damage(16.0 if i < 3 else 60.0, hits[i % 4] + Vector2(0, 0.3 * k - 0.4))
				if i == 3:
					v.burnt = true
				for k in 30:
					v.model.sync(v, 0.1)
				v.position = Vector3(-7.0 + i * 4.8, 0, 0)
				v.rotation.y = deg_to_rad(-50.0 if i != 2 else 130.0)
			_look(Vector3(0, 6.0, 22.0), Vector3(0, 0.7, 0))
		"game":
			for i in 7:
				_person(Player.LOOK if i == 3 else Npc.random_look(rng), Vector3(-6 + i * 2, 0, 2), rng.randf() * 360)
			for i in 4:
				var st: String = ["citadine", "berline", "cabriolet", "camionnette"][i]
				var v := VehicleModel.new(Color(["#a83f3f", "#e9e6e0", "#2f3a52", "#8fb6d8"][i]), st)
				v.position = Vector3(-9 + i * 6, 0, -4)
				root.add_child(v)
			cam.fov = 34.0
			_look(Vector3(0, sin(0.942) * 40.0, cos(0.942) * 40.0), Vector3(0, 0.8, 0))
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	game.free()
	quit()


func _person(look: Dictionary, pos: Vector3, deg: float) -> CharacterModel:
	var m := CharacterModel.new(look)
	m.position = pos
	# deg : 90 = face à l'objectif (le modèle regarde vers +X).
	m.rotation.y = deg_to_rad(-deg)
	root.add_child(m)
	m.animate(0.0, 0.0)
	return m


func _look(from: Vector3, at: Vector3) -> void:
	cam.position = from
	cam.look_at_from_position(from, at)
