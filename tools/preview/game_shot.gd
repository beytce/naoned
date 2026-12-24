extends SceneTree
## Photos dans le vrai jeu. Lance la partie, joue des commandes d'essai et enregistre des images.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tools/preview/game_shot.gd -- "time 11;wait 40;shot a.png;tp 300 200;wait 40;shot b.png"

func _initialize() -> void:
	_run()


func _run() -> void:
	load("res://scripts/game/game.gd").skip_creator = true
	var game: Node = load("res://scenes/main.tscn").instantiate() if ResourceLoader.exists("res://scenes/main.tscn") else load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	for i in 30:
		await process_frame
	var g := _find(game)
	var steps := OS.get_cmdline_user_args()[0].split(";", false)
	for s in steps:
		var w := s.strip_edges().split(" ", false)
		match w[0]:
			"wait":
				for i in int(w[1]):
					await process_frame
			"side":
				# Se place face aux portes du bus arrêté le plus proche, tout près (sans interface).
				for b in g.line.buses:
					if b.v != null and b.phase == "stop":
						var v: Vehicle = b.v
						var cam := Camera3D.new()
						root.add_child(cam)
						var r := -v.left_side()
						var from := v.pos2 + r * float(w[1]) + v.forward * float(w[2])
						cam.look_at_from_position(Vector3(from.x, v.model.global_position.y + float(w[3]), from.y), v.model.global_position + Vector3(0, 1.2, 0))
						cam.fov = 50
						cam.current = true
						g.hud.visible = false
						break
			"sim":
				# Laisse vivre la ville N images de physique sans rien dessiner (bien plus rapide).
				RenderingServer.render_loop_enabled = false
				for i in int(w[1]):
					await physics_frame
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await process_frame
			"air":
				# air x y distance [inclinaison] : regarde un endroit de plus loin, sans interface (toits, ensembles).
				var cam := Camera3D.new()
				root.add_child(cam)
				var at := Vector3(float(w[1]), g.world.relief_at(Vector2(float(w[1]), float(w[2]))) + 2.0, float(w[2]))
				var tilt := deg_to_rad(float(w[4]) if w.size() > 4 else 40.0)
				cam.look_at_from_position(at + Vector3(0, sin(tilt), cos(tilt)) * float(w[3]), at)
				cam.fov = 40
				cam.far = 2000
				cam.current = true
				g.hud.visible = false
			"bare":
				# Sans l'interface.
				game.hud.visible = false
				for c in game.get_children():
					if c is CanvasLayer:
						c.visible = false
			"mapsize":
				print("joueur : carte %s, largeur %d m, milieu %s" % [g.city_map.map.size, g.city_map.map.span, g.city_map.map.framed])
			"near":
				# near rôle [indice] [écart x] [écart y] : à côté d'un habitant de ce rôle, le plus entouré des siens.
				var those: Array = g.npcs.npcs.filter(func(n): return n.alive and String(n.look.get("role", "")) == w[1])
				var crowd := func(n: Npc) -> int: return those.filter(func(o): return o.pos2.distance_to(n.pos2) < 9.0).size()
				those.sort_custom(func(a, b): return crowd.call(a) > crowd.call(b))
				if those.is_empty():
					print("joueur : personne de ce rôle (%s)" % w[1])
				else:
					var one: Npc = those[mini(int(w[2]) if w.size() > 2 else 0, those.size() - 1)]
					var off := Vector2(float(w[3]) if w.size() > 3 else 1.6, float(w[4]) if w.size() > 4 else 2.2)
					g._debug_command(["tp %.2f %.2f" % [one.pos2.x + off.x, one.pos2.y + off.y]])
					print("joueur : %s en %s (%d du même rôle)" % [w[1], one.pos2, those.size()])
			"level":
				# level 0|1|2 : fixe la qualité (sinon la machine d'essai, trop lente, passe en basse).
				g._on_quality(int(w[1]))
			"lanterns":
				print("joueur : qualité %d, %d lumières allumées" % [g._quality, g._lanterns._pool.filter(func(o): return o.visible).size()])
			"shot":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(w[1])
				print("%s : %d triangles, %d appels" % [w[1], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			"start":
				if g.has_method("_start"):
					g._start()
			_:
				g._debug_command([s.strip_edges()])
	quit()


func _find(n: Node) -> Node:
	if n.has_method("_debug_command"):
		return n
	for c in n.get_children():
		var r := _find(c)
		if r:
			return r
	return null
