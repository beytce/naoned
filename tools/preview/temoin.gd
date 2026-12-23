extends SceneTree
## Rue témoin (étape 39) : mêmes endroits, mêmes heures, même trajet à chaque fois, pour comparer avant et après.
## xvfb-run -a godot --path . --rendering-method forward_plus --fixed-fps 30 --resolution 1280x720 -s tools/preview/temoin.gd -- dossier photos|film [endroit] [heure]
## photos : trois heures, avec et sans interface ; film : une image par image de jeu (30 par seconde), et le journal
## des positions (image, moment, joueur, joueur à l'écran, vitesse).

const START := Vector2(92.0, 84.0)
## Le trajet : [direction du stick, images, course, nom].
const ROUTE := [
	[Vector2.ZERO, 24, false, "repos"], [Vector2(1, 0.02), 75, false, "est"], [Vector2(0.8, 0.6), 30, false, "sud-est"],
	[Vector2(-1, 0.1), 60, false, "ouest"], [Vector2(-0.5, -0.9), 24, false, "nord"], [Vector2.ZERO, 36, false, "arrêt"],
	[Vector2(1, 0.02), 66, true, "course"], [Vector2.ZERO, 45, false, "arrêt"],
]
const HOURS := [11, 18, 22]
var g: Node
var out := ""
var n := 0


func _initialize() -> void:
	_run()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Ce que coûte l'image : décor seul, puis avec les figurines, puis avec les véhicules (la foule change un peu
## d'un essai à l'autre : on compare à nombre égal).
func _count() -> void:
	paused = true
	var figures: Array = g.npcs.npcs.filter(func(n: Npc) -> bool: return n.visible)
	var cars: Array = g.vehicles.filter(func(v: Vehicle) -> bool: return v.visible)
	for step: Array in [["décor", false, false], ["+ figurines", true, false], ["+ véhicules", true, true]]:
		for n: Npc in figures:
			n.visible = step[1]
		for v: Vehicle in cars:
			v.visible = step[2]
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		print("%s : %d triangles, %d appels (%d figurines, %d à l'écran)" % [step[0], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), figures.size(), figures.filter(func(n: Npc) -> bool: return g.camera.sees(n.pos2, 0.0, 0.0)).size()])


func _run() -> void:
	seed(39)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _wait(12)
	g._debug_command(["weather clear"])
	g._on_quality(2)
	g._debug_command(["time 11"])
	g._debug_command(["tp %f %f" % [START.x, START.y]])
	RenderingServer.render_loop_enabled = false
	for i in 240:
		await physics_frame
	RenderingServer.render_loop_enabled = true
	await _wait(3)
	if args[1] == "photos":
		for spot: Array in [["rue", Vector2(100.5, 84.0)], ["ouest", Vector2(84.0, 86.0)]]:
			if args.size() > 2 and args[2] != spot[0]:
				continue
			g._debug_command(["tp %f %f" % [spot[1].x, spot[1].y]])
			g.player.facing = 1.2
			for h: int in HOURS:
				if args.size() > 3 and int(args[3]) != h:
					continue
				g._debug_command(["time %d" % h])
				# (Le temps passe sans dessiner : beaucoup plus court sur une machine sans carte graphique.)
				RenderingServer.render_loop_enabled = false
				await _wait(22)
				RenderingServer.render_loop_enabled = true
				await _wait(3)
				await _save("%s_%dh" % [spot[0], h])
				g.hud.visible = false
				await _wait(2)
				await _save("%s_%dh_nu" % [spot[0], h])
				g.hud.visible = true
		if args.size() > 3:
			await _count()
		print("triangles %d, appels %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	else:
		var journal := FileAccess.open(out + "/journal.txt", FileAccess.WRITE)
		for leg: Array in ROUTE:
			var d: Vector2 = leg[0]
			g._debug_command(["push %f %f" % [d.x, d.y]])
			if leg[2]:
				Input.action_press("run")
			for i in int(leg[1]):
				await process_frame
				await _save("%04d" % n)
				var p: Player = g.player
				var s: Vector2 = g.camera.unproject_position(p.model.global_position + Vector3(0, 1.0, 0))
				journal.store_line("%d %s %.3f %.3f %.1f %.1f %.2f" % [n, leg[3], p.pos2.x, p.pos2.y, s.x, s.y, p.speed()])
				n += 1
			Input.action_release("run")
		journal.close()
	print("fini ", n)
	quit()
