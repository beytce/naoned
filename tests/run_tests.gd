extends SceneTree
## Tests automatiques. Lancer : godot --headless -s tests/run_tests.gd
## Code de sortie 0 si tout passe, 1 sinon.

const ZONE := preload("res://data/zones/carillon.gd").ZONE

var _failures := 0
var _count := 0


func check(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_failures += 1
		printerr("  ✗ ", what)


func _initialize() -> void:
	_run()


func _run() -> void:
	print("Carte du Carillon")
	_test_zone()
	print("Sauvegarde")
	_test_save()
	print("Formes")
	_test_shapes()
	print("Voiture (moteur physique)")
	await _test_vehicle()
	print("Voies de circulation")
	_test_lanes()
	print("Circulation (conduite des habitants)")
	await _test_traffic()
	print("%d vérifications, %d en échec" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


func _test_zone() -> void:
	var w := ZoneWorld.new(ZONE)
	var spawn := Vector2(ZONE.spawn.x, ZONE.spawn.y)
	check(not w.blocked(spawn, Player.RADIUS), "le joueur apparaît dans un endroit libre")
	for id in w.nodes:
		var n: Dictionary = w.nodes[id]
		for l in n.links:
			check(w.clear_path(n.pos, w.nodes[l].pos, Npc.RADIUS), "chemin praticable %s → %s" % [id, l])
	# Tous les chemins sont reliés entre eux.
	var start: String = w.nodes.keys()[0]
	var seen := {start: true}
	var todo := [start]
	while not todo.is_empty():
		for l in w.nodes[todo.pop_back()].links:
			if not seen.has(l):
				seen[l] = true
				todo.append(l)
	check(seen.size() == w.nodes.size(), "tous les chemins sont reliés (%d/%d)" % [seen.size(), w.nodes.size()])
	for v in ZONE.vehicles:
		check(not w.blocked(Vector2(v.x, v.y), 0.9), "véhicule %s garé dans un endroit libre" % v.id)
	var it: Dictionary = w.interiors[0]
	var door: Vector2 = it.door_outside
	var inside := Vector2(door.x, (it.inner as Rect2).end.y - 0.8)
	check(w.clear_path(door, inside, Player.RADIUS), "on entre dans la supérette à pied")
	check(w.interior_at(inside) == it, "à l'intérieur, on est bien chez Nougat")
	check(not w.clear_path(door, Vector2(door.x, (it.inner as Rect2).end.y - 1.2), 0.95), "la voiture ne passe pas par la porte")
	check(w.is_sidewalk(Vector2(40, 40)) and not w.is_sidewalk(Vector2(24, 24)), "trottoir et chaussée bien distingués")


func _test_save() -> void:
	var path := "user://test_save.json"
	var s := SaveManager.new(path)
	s.write({"zone": "carillon", "player": {"x": 1.0, "y": 2.0, "facing": 3.0}, "driving": "bulle",
		"vehicles": [{"id": "bulle", "x": 4.0, "y": 5.0, "heading": 6.0}]})
	var back := s.load_game()
	check(not back.is_empty() and back.player.x == 1.0 and back.player.facing == 3.0, "relit ce qu'elle a écrit")
	check(back.get("driving", "") == "bulle" and back.vehicles[0].heading == 6.0, "relit la voiture et le conducteur")
	check(SaveManager.parse("{pas du json").is_empty(), "ignore une sauvegarde abîmée")
	check(SaveManager.parse(JSON.stringify({"version": 99})).is_empty(), "ignore une autre version")
	check(SaveManager.parse(JSON.stringify({"version": 1, "zone": "c", "player": {"x": "a"}, "vehicles": []})).is_empty(), "ignore des valeurs invalides")
	s.write({"zone": "carillon", "player": {"x": 1.0, "y": 2.0, "facing": 0.0}, "driving": "",
		"vehicles": [{"id": "t7", "kind": "extra", "name": "la voiture", "color": "9fc8ff", "x": 4.0, "y": 5.0, "heading": 1.0, "health": 37.0}]})
	back = s.load_game()
	check(back.vehicles.size() == 1 and back.vehicles[0].kind == "extra" and back.vehicles[0].health == 37.0, "relit une voiture volée et son état")
	var v1 := {"version": 1, "zone": "carillon", "player": {"x": 1, "y": 2, "facing": 0}, "driving": "",
		"vehicles": [{"id": "bulle", "x": 44, "y": 26.3, "heading": 0}]}
	var old := SaveManager.parse(JSON.stringify(v1))
	check(not old.is_empty() and old.vehicles.is_empty(), "relit une partie de l'étape 1 (la Bulle reprend sa nouvelle place)")
	v1.driving = "bulle"
	old = SaveManager.parse(JSON.stringify(v1))
	check(old.vehicles.size() == 1 and old.vehicles[0].health == 100.0, "partie de l'étape 1 au volant : on garde la Bulle")
	s.clear()
	check(s.load_game().is_empty(), "efface la partie")


func _test_shapes() -> void:
	var a := MeshKit.rounded_box(2, 1, 3, 0.2)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var aabb := AABB(v[0], Vector3.ZERO)
	for p in v:
		aabb = aabb.expand(p)
	check(aabb.size.is_equal_approx(Vector3(2, 1, 3)), "boîte arrondie à la bonne taille (%s)" % aabb.size)
	# Faces tournées vers l'extérieur (convention Godot : sens horaire vu de l'extérieur).
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bad := 0
	for i in range(0, idx.size(), 3):
		var cr := (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]])
		if cr.length() > 1e-6 and cr.dot(n[idx[i]]) > 0:
			bad += 1
	check(bad == 0, "toutes les faces regardent dehors (%d à l'envers)" % bad)


func _test_vehicle() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var make := func() -> Vehicle:
		var v := Vehicle.new({"id": "t", "model": "bulle", "x": 10, "y": 10, "heading": 0, "color": "#ffffff"})
		scene.add_child(v)
		return v
	# Accélère tout droit vers l'est
	var v: Vehicle = make.call()
	for i in 60:
		await physics_frame
		v.drive(1.0 / 60, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(v.speed > 5 and v.pos2.x > 12 and absf(v.pos2.y - 10) < 0.01, "accélère tout droit (%.1f m/s)" % v.speed)
	# Tourne en roulant
	for i in 60:
		await physics_frame
		v.drive(1.0 / 60, {"throttle": 1.0, "steer": 1.0, "handbrake": false})
	check(v.heading > 0.3, "tourne en roulant")
	v.queue_free()
	# S'arrête contre un mur sans le traverser
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 3, 20)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(17, 1.5, 10)
	scene.add_child(wall)
	var w: Vehicle = make.call()
	for i in 240:
		await physics_frame
		w.drive(1.0 / 60, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(w.pos2.x + Vehicle.SPEC.length / 2.0 <= 16.1, "bloquée par le mur (avant à x=%.2f)" % (w.pos2.x + Vehicle.SPEC.length / 2.0))
	# Sans conducteur, elle s'immobilise
	w.place(Vector2(5, 30), 0.0)
	w.speed = 10.0
	for i in 60:
		await physics_frame
		w.drive(1.0 / 60, {})
	check(w.speed == 0.0, "sans conducteur, elle s'arrête")
	# Les chocs abîment, jusqu'à la panne
	w.health = Vehicle.MAX_HEALTH
	for k in 6:
		w.place(Vector2(5, 10), 0.0)
		w.speed = 0.0
		for i in 150:
			await physics_frame
			w.drive(1.0 / 60, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(w.health < Vehicle.MAX_HEALTH, "le mur l'a abîmée (%d %%)" % w.health)
	w.health = 0.0
	w.place(Vector2(5, 30), 0.0)
	for i in 60:
		await physics_frame
		w.drive(1.0 / 60, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(w.wrecked and w.pos2.distance_to(Vector2(5, 30)) < 0.05, "en panne, elle ne roule plus")
	scene.queue_free()


func _test_lanes() -> void:
	var w := ZoneWorld.new(ZONE)
	var lanes := TrafficLanes.new(ZONE.traffic, w.crossings)
	check(lanes.lanes.size() == 2, "deux sens de circulation")
	check(is_equal_approx(lanes.length(0), 112.0) and is_equal_approx(lanes.length(1), 144.0), "voies intérieure et extérieure (%.0f m, %.0f m)" % [lanes.length(0), lanes.length(1)])
	for li in 2:
		var free := true
		var s := 0.0
		while s < lanes.length(li):
			if w.blocked(lanes.point_at(li, s), 1.0):
				free = false
			s += 1.0
		check(free, "voie %d dégagée de tout obstacle" % li)
		check(lanes.lanes[li].crossings.size() >= 6, "voie %d : passages piétons repérés (%d)" % [li, lanes.lanes[li].crossings.size()])
		var p := lanes.point_at(li, 30.0)
		var q := lanes.project(li, p + TrafficLanes._right(lanes.dir_at(li, 30.0)) * 0.7)
		check(absf(q.s - 30.0) < 0.01 and absf(q.lat - 0.7) < 0.01, "voie %d : position et écart retrouvés" % li)
	# On roule à droite : en allant vers l'est sur la rue du nord, on est du côté sud.
	var east := lanes.project(0, Vector2(40, 26))
	check(east.dir.x > 0.9 and absf(east.lat) < 0.01, "on roule à droite")
	for v in ZONE.vehicles:
		for li in 2:
			var pv := Vector2(v.x, v.y)
			check(lanes.point_at(li, lanes.project(li, pv).s).distance_to(pv) > 3.0, "voiture %s garée hors des voies" % v.id)


func _test_traffic() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var vehicles: Array[Vehicle] = []
	var spawner := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		vehicles.append(v)
		scene.add_child(v)
		return v
	var traffic := Traffic.new(world, spawner)
	scene.add_child(traffic)
	var player := Player.new()
	scene.add_child(player)
	player.pos2 = Vector2(40, 40)
	var npcs: Array[Npc] = []
	traffic.fill(vehicles, player.pos2, true)
	check(traffic.drivers.size() == ZONE.traffic.cars, "%d voitures en circulation" % traffic.drivers.size())
	var step := func(seconds: float) -> Array:
		var events := []
		for i in int(seconds * 60):
			await physics_frame
			events.append_array(traffic.update(1.0 / 60, player, vehicles, npcs))
			for v in vehicles:
				v.drive(1.0 / 60, v.ai_controls if not v.driver.is_empty() else {})
		return events
	# 40 s de circulation libre
	var travelled := {}
	var last := {}
	var worst_lat := 0.0
	for v in vehicles:
		travelled[v] = 0.0
		last[v] = v.pos2
	for k in 40:
		await step.call(1.0)
		for d in traffic.drivers:
			var v: Vehicle = d.v
			travelled[v] += v.pos2.distance_to(last[v])
			last[v] = v.pos2
			if k > 3:
				worst_lat = maxf(worst_lat, absf(traffic.lanes.project(d.lane, v.pos2).lat))
	var slowest := INF
	var crashes := 0
	for v in vehicles:
		slowest = minf(slowest, travelled[v])
		if v.health < Vehicle.MAX_HEALTH:
			crashes += 1
	check(slowest > 150.0, "toutes les voitures roulent (la moins rapide : %.0f m en 40 s)" % slowest)
	check(crashes == 0, "aucun accrochage entre habitants (%d)" % crashes)
	check(worst_lat < 1.6, "elles restent sur leur voie (écart max %.2f m)" % worst_lat)

	# Un piéton sur la chaussée : la voiture s'arrête avant lui et klaxonne.
	var d0: Dictionary = traffic.drivers[0]
	var car: Vehicle = d0.v
	var s0: float = traffic.lanes.project(d0.lane, car.pos2).s
	var spot := traffic.lanes.point_at(d0.lane, s0 + 16.0)
	player.pos2 = spot
	var events: Array = await step.call(7.0)
	var gap := car.pos2.distance_to(spot) - Vehicle.SPEC.length / 2.0 - Player.RADIUS
	check(absf(car.speed) < 0.3 and gap > 0.3, "s'arrête devant le joueur (écart %.1f m)" % gap)
	check(events.any(func(e): return e.kind == "honk" and e.v == car), "klaxonne quand on lui barre la route")
	player.pos2 = Vector2(40, 40)

	# Un passant qui s'engage sur un passage piéton : on s'arrête avant les bandes.
	var lane: int = d0.lane
	var cross: Dictionary = traffic.lanes.lanes[lane].crossings[0]
	var ids := ""
	for key: String in world.crossing_links:
		if world.crossing_links[key] == cross.index:
			ids = key
	var a: String = ids.split("|")[0]
	var b: String = ids.split("|")[1]
	var walker := Npc.new(5, world.nodes[a].pos, b)
	walker.prev = a
	scene.add_child(walker)
	npcs.append(walker)
	car.place(traffic.lanes.point_at(lane, cross.s - 22.0), traffic.lanes.dir_at(lane, cross.s - 22.0).angle())
	car.speed = 7.0
	# Les autres voitures sont mises de côté pour ce test.
	for v in vehicles:
		if v != car:
			v.place(Vector2(-50 - vehicles.find(v) * 5, -50), 0)
	await step.call(6.0)
	var front: float = traffic.lanes.project(lane, car.pos2).s + Vehicle.SPEC.length / 2.0
	check(absf(car.speed) < 0.3 and front < cross.s - 1.2, "laisse passer le piéton (avant à %.1f m des bandes)" % (cross.s - front))
	npcs.clear()
	walker.queue_free()
	await step.call(4.0)
	check(car.speed > 3.0, "repart une fois le passage libre")

	# Une voiture abandonnée en pleine voie : on attend un peu, puis on la contourne par la gauche.
	var s1: float = traffic.lanes.project(lane, car.pos2).s
	var wreck: Vehicle = spawner.call({"id": "x1", "kind": "extra", "color": "#888888", "x": 0, "y": 0, "heading": 0})
	var ws := s1 + 18.0
	# Placée sur une ligne droite, loin des virages.
	while traffic.lanes.to_next_corner(lane, ws) < 12.0 or traffic.lanes.to_next_corner(lane, ws - 14.0) < 14.0:
		ws += 2.0
	wreck.place(traffic.lanes.point_at(lane, ws), traffic.lanes.dir_at(lane, ws).angle())
	await step.call(20.0)
	var passed := traffic.lanes.ahead(lane, ws, traffic.lanes.project(lane, car.pos2).s)
	check(passed > 5.0 and passed < traffic.lanes.length(lane) - 5.0, "contourne une voiture abandonnée (%.0f m après)" % passed)
	check(car.health == Vehicle.MAX_HEALTH and wreck.health == Vehicle.MAX_HEALTH, "sans la toucher")
	scene.queue_free()
