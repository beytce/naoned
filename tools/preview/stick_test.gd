extends SceneTree
## Essai de « le stick montre où aller » (étape 35) : un joueur simulé suit une route de la vraie ville en
## poussant le stick, comme on le fait à la main : une direction approximative, revue huit fois par seconde.
## godot --headless --fixed-fps 60 --path . -s tools/preview/stick_test.gd -- ville|campagne berline [secondes au plus] [part de la boucle] [tirage]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	load("res://scripts/game/game.gd").skip_creator = true
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 30:
		await process_frame
	# (Jamais dans la vraie partie : les autres essais partiraient de là.)
	g.saves = SaveManager.new("user://stick_test_%d.json" % OS.get_process_id())
	var limit := float(args[2]) if args.size() > 2 else 90.0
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
		for k in maxi(1, int(a.distance_to(b) / 2.0)):
			even.append(a.lerp(b, float(k) / maxi(1, int(a.distance_to(b) / 2.0))))
	path = even.slice(int(even.size() * (float(args[3]) if args.size() > 3 else 0.0)))
	g._debug_command(["weather clear"])
	for style: String in args[1].split(","):
		if g.player.vehicle:
			g.player.vehicle.speed = 0.0
			g._exit_vehicle()
		g.player.pos2 = path[0]
		# Le nez à l'envers : il faut d'abord faire demi-tour.
		g._debug_command(["board %s %f 0" % [style, rad_to_deg((path[2] - path[0]).angle()) + 180.0]])
		var v: Vehicle = g.player.vehicle
		v.collision_mask = 1 | ZoneWorld.WATER_LAYER
		var k := 0
		var t := 0
		var hits := 0
		var rolls := 0
		var calm := 99
		var was := 0.0
		var off := 0
		var slow := 0
		var turned := -1
		var sum := 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = int(args[4]) if args.size() > 4 else 5
		while k < path.size() - 6 and t < limit * 60.0:
			await physics_frame
			t += 1
			# Un choc se lit aux dégâts (last_hit est vidé par le jeu avant qu'on le voie).
			calm += 1
			var s_was := was
			was = absf(v.speed)
			if v.health < 98.5:
				if calm > 30:
					hits += 1
					if OS.has_environment("TRACE"):
						var near: Array = g.vehicles.filter(func(o: Vehicle) -> bool: return o != v and o.pos2.distance_to(v.pos2) < 8.0)
						print("choc à %s, %.0f km/h, dégâts %.0f, contre %s" % [v.pos2.round(), s_was * 3.6, 100.0 - v.health, "une voiture" if near else "le décor"])
				calm = 0
			v.health = 100.0
			# Sur le toit : le joueur descendrait. On la remet sur ses roues, et on le compte.
			if v.overturned:
				rolls += 1
				v.roll = 0.0
				v.roll_v = 0.0
			while k < path.size() - 6 and v.pos2.distance_to(path[k + 1]) < v.pos2.distance_to(path[k]) + 0.5:
				k += 1
			var s := absf(v.speed)
			sum += s
			if turned < 0 and absf(angle_difference(v.heading, (path[k + 1] - path[k]).angle())) < 0.5 and v.speed > 3.0:
				turned = t
			if t % 8 == 0:
				var goal: Vector2 = path[mini(path.size() - 1, k + 4 + int(s * 0.35))]
				g._debug_push = (goal - v.pos2).normalized().rotated(rng.randf_range(-0.16, 0.16))
			if v.pos2.distance_to(path[k]) > 5.5:
				off += 1
			if t % 60 == 0 and OS.has_environment("TRACE"):
				print("km/h %d s : %s cap %.0f, voulu %.0f, %.1f m/s, écart %.1f" % [t / 60, v.pos2.round(), rad_to_deg(v.heading), rad_to_deg(g._debug_push.angle()), v.speed, v.pos2.distance_to(path[k])])
			if s < 1.0:
				slow += 1
		g._debug_push = Vector2.ZERO
		print("%-10s %d m en %d s, moyenne %.0f km/h, demi-tour %.1f s, chocs %d, tonneaux %d, hors route %.1f s, arrêté %.1f s" % [style, k * 2, t / 60, sum / t * 3.6, turned / 60.0, hits, rolls, off / 60.0, slow / 60.0])
	quit()
