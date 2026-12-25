extends SceneTree
## Essai de conduite dans la vraie ville, sans affichage : un pilote simple suit une route avec les mêmes
## commandes que le joueur, à bonne allure. On mesure s'il tient la route (écart, dérive, chocs).
## godot --headless --fixed-fps 60 --path . -s tools/preview/road_test.gd -- ville|campagne berline,fleche sec|pluie [allure] [secondes au plus]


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
	g.saves = SaveManager.new("user://road_test_%d.json" % OS.get_process_id())
	var pace := float(args[3]) if args.size() > 3 else 1.0
	var limit := float(args[4]) if args.size() > 4 else 240.0
	var net: StreetNet = g.world.net
	var path: Array = []
	if args[0] == "ville":
		# De la place du Carillon aux Quais, à la Zone Biscuit, aux Hauts-Pralines et à la Plage.
		var names: Array = preload("res://data/bus.gd").NODES.filter(func(n: String) -> bool: return net.nodes.has(n))
		for i in names.size() - 1:
			path += g.police.roads.route(net.nodes[names[i]], net.nodes[names[i + 1]])
	else:
		path = g.police.roads.route(net.nodes.vr_s, net.nodes.vr_wv) + g.police.roads.route(net.nodes.vr_wv, net.nodes.vr_n1)
	path = _even(path)
	print("%s, %s : %d m" % [args[0], args[2], path.size() * 2])
	for style: String in args[1].split(","):
		g._debug_command(["weather %s" % ("rain" if args[2] == "pluie" else "clear")])
		Vehicle.road_wet = 1.0 if args[2] == "pluie" else 0.0
		if g.player.vehicle:
			g.player.vehicle.speed = 0.0
			g._exit_vehicle()
		g.player.pos2 = path[0]
		g._debug_command(["board %s %f 0" % [style, rad_to_deg((path[2] - path[0]).angle())]])
		var v: Vehicle = g.player.vehicle
		# Seul sur la route : on juge la voiture, pas les embouteillages.
		v.collision_mask = 1
		var k := 0
		var t := 0
		var hits := 0
		var worst := 0.0
		var off := 0.0
		var spin := 0.0
		var last := 100.0
		var why := "arrivée"
		while k < path.size() - 6:
			await physics_frame
			t += 1
			Vehicle.road_wet = 1.0 if args[2] == "pluie" else 0.0
			while k < path.size() - 6 and v.pos2.distance_to(path[k + 1]) < v.pos2.distance_to(path[k]):
				k += 1
			var s := v.sim.vel.length()
			var goal: Vector2 = path[mini(path.size() - 1, k + 2 + int(s * 0.28))]
			var turn := angle_difference(v.heading, (goal - v.pos2).angle())
			# Vitesse tenable d'après le virage le plus serré qui arrive.
			var want := 40.0
			for j in range(k, mini(path.size() - 4, k + 5 + int(s * s / 12.0)), 1):
				var bend := absf(angle_difference((path[j + 2] - path[j]).angle(), (path[j + 4] - path[j + 2]).angle())) / 4.0
				var here := sqrt(float(v.sim.h.grip) * 0.8 * (0.62 if args[2] == "pluie" else 1.0) / maxf(bend, 0.002))
				var room := maxf(0.0, (j - k - 1) * 2.0)
				want = minf(want, sqrt(here * here + 2.0 * 5.0 * room))
			want *= pace
			g._debug_steer = clampf(turn * 2.6, -1.0, 1.0)
			g._debug_gas = clampf((want - s) * 0.6, -1.0, 1.0)
			worst = maxf(worst, _off(v.pos2, path, k))
			off += _off(v.pos2, path, k)
			spin = maxf(spin, absf(v.sim.drift))
			if v.health < last - 0.5:
				hits += 1
			last = v.health
			if v.wrecked or t > 60 * int(limit):
				why = "arrêt à %s" % v.pos2
				break
		print("%-12s %-22s %5.1f s  %4.1f km/h de moyenne  écart moyen %.2f max %.1f m  dérive max %2.0f°  chocs %d  état %d %%" % [style, why, t / 60.0,
			k * 2.0 / (t / 60.0) * 3.6, off / t, worst, rad_to_deg(spin), hits, v.health])
		g._debug_gas = 0.0
		g._debug_steer = 0.0
	quit()


func _off(p: Vector2, path: Array, k: int) -> float:
	var best := INF
	for j in range(maxi(0, k - 3), mini(path.size() - 1, k + 4)):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[j], path[j + 1])))
	return best


## Points tous les 2 m.
func _even(line: Array) -> Array:
	var out: Array = [line[0]]
	for i in range(1, line.size()):
		while (out[-1] as Vector2).distance_to(line[i]) > 2.0:
			out.append((out[-1] as Vector2).move_toward(line[i], 2.0))
	return out
