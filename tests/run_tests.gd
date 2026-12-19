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
	scene.queue_free()
