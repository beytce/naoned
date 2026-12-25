extends SceneTree
## Essai de la conduite « au volant » (étape 42) : un joueur simulé suit une route de la vraie ville avec le stick et les
## gâchettes. Il réagit avec un quart de seconde de retard, revoit sa main dix fois par seconde et vise à peu près.
## godot --headless --fixed-fps 60 --path . -s tools/preview/wheel_test.gd -- ville|campagne berline,puce [s au plus] [part] [tirage] [clavier]

const LAG := 14


func _initialize() -> void:
	_run()


func _press(name: String, k: float) -> void:
	if k > 0.02:
		Input.action_press(name, minf(1.0, k))
	else:
		Input.action_release(name)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.steering = "wheel"
	Settings.boot = "play"
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 30:
		await process_frame
	# (Jamais dans la vraie partie : les autres essais partiraient de là.)
	g.saves = SaveManager.new("user://wheel_test_%d.json" % OS.get_process_id())
	var limit := float(args[2]) if args.size() > 2 else 90.0
	var keys := args.size() > 5 and args[5] == "clavier"
	var net: StreetNet = g.world.net
	var path: Array = []
	if args[0] == "ville":
		var names: Array = preload("res://data/bus.gd").NODES.filter(func(n: String) -> bool: return net.nodes.has(n))
		for i in names.size() - 1:
			path += g.police.roads.route(net.nodes[names[i]], net.nodes[names[i + 1]])
	else:
		path = g.police.roads.route(net.nodes.vr_s, net.nodes.vr_wv) + g.police.roads.route(net.nodes.vr_wv, net.nodes.vr_n1)
	var even := []
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for k in n:
			even.append(a.lerp(b, float(k) / n))
	path = even.slice(int(even.size() * (float(args[3]) if args.size() > 3 else 0.0)))
	g._debug_command(["weather clear"])
	for style: String in args[1].split(","):
		if g.player.vehicle:
			g.player.vehicle.speed = 0.0
			g._exit_vehicle()
		g.player.pos2 = path[0]
		g._debug_command(["board %s %f 0" % [style, rad_to_deg((path[2] - path[0]).angle()) + (180.0 if args.size() < 7 else 0.0)]])
		var v: Vehicle = g.player.vehicle
		v.collision_mask = 1 | ZoneWorld.WATER_LAYER
		var rng := RandomNumberGenerator.new()
		rng.seed = int(args[4]) if args.size() > 4 else 5
		var past := []
		var k := 0
		var t := 0
		var hits := 0
		var calm := 99
		var off := 0
		var slow := 0
		var sum := 0.0
		var sway := 0.0
		var flips := 0
		var last_sign := 0.0
		var stick := 0.0
		var pedal := 0.0
		var back := 0
		var still := 0
		var turned := -1
		while k < path.size() - 6 and t < limit * 60.0:
			Controls.last_device = "keyboard" if keys else "gamepad"
			await physics_frame
			t += 1
			calm += 1
			if v.health < 98.5:
				if calm > 30:
					hits += 1
					if OS.has_environment("TRACE"):
						print("choc à %s, %.0f km/h, dégâts %.0f" % [v.pos2.round(), absf(v.speed) * 3.6, 100.0 - v.health])
				calm = 0
			v.health = 100.0
			if v.overturned:
				v.roll = 0.0
				v.roll_v = 0.0
			while k < path.size() - 6 and v.pos2.distance_to(path[k + 1]) < v.pos2.distance_to(path[k]) + 0.5:
				k += 1
			var s := absf(v.speed)
			sum += s
			if turned < 0 and absf(angle_difference(v.heading, (path[k + 1] - path[k]).angle())) < 0.5 and v.speed > 3.0:
				turned = t
			past.append([v.pos2, v.heading, v.speed])
			if past.size() > LAG:
				past.pop_front()
			if t % 6 == 0:
				var see: Array = past[0]
				var goal: Vector2 = path[mini(path.size() - 1, k + 4 + int(s * 0.32))]
				var err := angle_difference(see[1], (goal - (see[0] as Vector2)).angle())
				# Il ne touche pas au stick pour rien.
				stick = clampf(err * 2.0, -1.0, 1.0) * rng.randf_range(0.8, 1.2) if absf(err) > 0.07 else 0.0
				if keys:
					stick = signf(err) if absf(err) > 0.12 else 0.0
				# Vitesse : il lève le pied avant un virage qu'il voit venir.
				var bend := 0.0
				var p0 := mini(path.size() - 3, k + 1)
				for j in range(1, 4 + int(s * 0.7)):
					var q := mini(path.size() - 2, p0 + j)
					bend = maxf(bend, absf(angle_difference((path[p0 + 1] - path[p0]).angle(), (path[q + 1] - path[q]).angle())))
				var want := lerpf(17.0, 6.5, smoothstep(0.25, 1.1, bend))
				if absf(err) > 1.2:
					want = 5.0
				pedal = clampf((want - v.speed) * 0.4, -1.0, 1.0)
				if keys:
					pedal = signf(pedal) if absf(pedal) > 0.25 else 0.0
				if absf(v.speed) < 0.5 and back <= 0:
					still += 6
					if still > 50:
						back = 80
						still = 0
				else:
					still = 0
			if back > 0:
				back -= 1
				pedal = -0.8
				stick = -signf(stick) if stick != 0.0 else 1.0 if back % 2 else -1.0
			if back > 0:
				stick = -signf(angle_difference(v.heading, (path[mini(path.size() - 1, k + 5)] - v.pos2).angle()))
			_press("move_left", -stick * 0.85)
			_press("move_right", stick * 0.85)
			if keys:
				_press("move_up", pedal)
				_press("move_down", -pedal)
			else:
				_press("accelerate", pedal)
				_press("brake", -pedal)
			sway += absf(v.lateral) / 60.0
			if absf(stick) > 0.15 and signf(stick) != last_sign:
				flips += 1
				last_sign = signf(stick)
			if v.pos2.distance_to(path[k]) > 5.5:
				off += 1
				if OS.has_environment("TRACE") and off % 60 == 1:
					print("hors route à %s, %.0f km/h, cap %.0f" % [v.pos2.round(), s * 3.6, rad_to_deg(v.heading)])
			if s < 1.0:
				slow += 1
		for a in ["move_left", "move_right", "move_up", "move_down", "accelerate", "brake"]:
			Input.action_release(a)
		print("%-10s %d m en %d s, moyenne %.0f km/h, demi-tour %.1f s, chocs %d, hors route %.1f s, arrêté %.1f s, coups de volant %d, secoué %.0f" % [style, k * 2, t / 60, sum / t * 3.6, turned / 60.0, hits, off / 60.0, slow / 60.0, flips, sway])
	quit()
