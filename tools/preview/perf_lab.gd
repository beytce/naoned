extends SceneTree
## Banc de fluidité (sans affichage) : temps de calcul par tour de jeu et par image, à-coups compris,
## quand le joueur court dans la ville puis roule.
## godot --headless --path . -s tools/preview/perf_lab.gd [-- secondes [heure]]
## « -- 4 21 gala » : la réception de la bastide, ses vingt-deux personnes, le joueur au milieu.

var game: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args.size() > 0 else 12.0
	load("res://scripts/game/game.gd").skip_creator = true
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 60:
		await process_frame
	# (Le banc n'écrit pas dans la partie en cours.)
	game.saves = SaveManager.new("user://perf_lab.json")
	if args.size() > 1:
		game._debug_command(["time " + args[1]])
	# On mène le jeu à la main : un tour, une image, en boucle ; chacun chronométré.
	game.set_physics_process(false)
	game.set_process(false)
	var spots := [["à pied", "tp 300 200"], ["en voiture", "board berline 193 12"]]
	if args.size() > 2 and args[2] == "gala":
		spots = [["à la réception", "tale seraphin 2"]]
	for spot: Array in spots:
		game._debug_command([spot[1]])
		if spot[0] == "à la réception":
			var h: Dictionary = game.world.halls.behind("bastide")
			game.player.pos2 = h.landing + Vector2(0, -8)
			game.halls.settle(h, true)
			game.halls.crossed.emit(h, true, "back")
			for i in 30:
				await physics_frame
		var phys := []
		var draw := []
		var t := 0.0
		while t < seconds:
			var a: float = game.camera.yaw + sin(t * 0.7) * 2.0
			game.player.vel2 = Vector2.from_angle(a) * 5.0 if game.player.vehicle == null else game.player.vel2
			if game.player.vehicle:
				game._debug_gas = 0.6
				game._debug_steer = sin(t) * 0.3
			var t0 := Time.get_ticks_usec()
			game._physics_process(1.0 / 60.0)
			var t1 := Time.get_ticks_usec()
			game._process(1.0 / 60.0)
			var t2 := Time.get_ticks_usec()
			phys.append((t1 - t0) / 1000.0)
			draw.append((t2 - t1) / 1000.0)
			t += 1.0 / 60.0
			await physics_frame
		_tell(spot[0] + ", tour", phys)
		_tell(spot[0] + ", image", draw)
	quit()


func _tell(what: String, a: Array) -> void:
	var sum := 0.0
	for v: float in a:
		sum += v
	var s := a.duplicate()
	s.sort()
	print("%-22s moyenne %5.2f ms · médiane %5.2f · 95 %% %5.2f · 99 %% %5.2f · pire %6.2f" % [what, sum / a.size(), s[a.size() / 2],
		s[int(a.size() * 0.95)], s[int(a.size() * 0.99)], s[-1]])
