extends SceneTree
## Tests automatiques. Lancer : godot --headless -s tests/run_tests.gd
## Code de sortie 0 si tout passe, 1 sinon.

## La ville entière (tous les quartiers) : les tests vérifient la carte assemblée.
var ZONE: Dictionary = preload("res://data/city.gd").MAP
const RULES := preload("res://data/rules.gd")

var _failures := 0
var _count := 0


## Point d'une rue dessinée en courbes : t de 0 à 1 le long, off mètres à gauche.
func _street_pt(w: ZoneWorld, id: String, t: float, off := 0.0) -> Vector2:
	var st := w.net.street(id)
	var i := w.net.streets.find(st)
	var s: float = t * float(st.length)
	return w.net.point_at(i, s) + StreetNet.left_of(w.net.dir_at(i, s)) * off


## Réseau des routes des voitures de police (routes droites et rues en courbes).
## Devant la supérette Chez Nougat (porte au sud) : x du milieu de la porte, y de la façade.
## Les essais de combat et de police se placent par rapport à elle.
func _nougat() -> Vector2:
	for it: Dictionary in ZONE.interiors:
		if it.id == "nougat":
			return Vector2(it.x + it.w / 2.0, it.y + it.h)
	return Vector2.ZERO


## Un point de l'ancienne carte (au tiers) en mètres réels : pour les essais posés « en gros ».
func _old(x: float, y: float) -> Vector2:
	return Vector2(x, y) * preload("res://data/city.gd").SCALE


func _roads(w: ZoneWorld) -> RoadGraph:
	var r := RoadGraph.new(ZONE.roads)
	r.add_net(w.net)
	return r


func check(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_failures += 1
		printerr("  ✗ ", what)


func _initialize() -> void:
	_run()


## Essais, dans l'ordre : [nom, titre affiché]. « -- zone,save » ne lance que ceux-là ;
## « -- 2/4 » lance la deuxième part sur quatre (tests/run_all.sh les lance ensemble).
const TESTS := [
	["zone", "Carte du Carillon"],
	["save", "Sauvegarde"],
	["shapes", "Formes"],
	["vehicle", "Voiture (moteur physique)"],
	["lanes", "Voies de circulation"],
	["traffic", "Circulation (conduite des habitants)"],
	["combat", "Combat"],
	["police", "Police"],
	["robbery", "Braquage"],
	["chop_shop", "Garage clandestin"],
	["jobs", "Petits boulots"],
	["minimap", "Mini-carte"],
	["daynight", "Jour et nuit"],
	["quais", "Les Quais"],
	["rides", "Véhicules et libre-service"],
	["city", "La grande ville"],
	["pralines", ""],
	["plants", ""],
	["clean_ground", ""],
	["facades", ""],
	["figurines", ""],
	["crowd", "Passants"],
	["real_scale", ""],
	["street_life", ""],
	["station_and_clothes", ""],
	["salon_and_face", ""],
	["gamepads", ""],
	["car_damage", ""],
	["street_props", ""],
	["bodies_and_rolls", ""],
	["heists", "Casses : banques, bijouteries, receleur, masque"],
	["sounds", "Sons de la ville"],
	["weather", "Météo"],
	["shop_life", "Boutiques vivantes"],
	["home", "Le studio"],
	["bus", "La ligne de bus"],
]


func _run() -> void:
	# La racine n'est dans l'arbre qu'à la première image.
	await process_frame
	var only: Array = []
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.contains("/"):
			part = int(a.get_slice("/", 0)) - 1
			parts = int(a.get_slice("/", 1))
		else:
			only = Array(a.split(","))
	for i in TESTS.size():
		var t: Array = TESTS[i]
		if (not only.is_empty() and not t[0] in only) or i % parts != part:
			continue
		var start := Time.get_ticks_msec()
		await call("_test_" + t[0])
		print("%s — %.1f s" % [t[1] if t[1] != "" else t[0], (Time.get_ticks_msec() - start) / 1000.0])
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
	for it: Dictionary in w.interiors:
		var door: Vector2 = it.door_outside
		var inner: Rect2 = it.inner
		var side: String = it.def.door.side
		var into: Vector2 = {"n": Vector2(0, 1), "s": Vector2(0, -1), "e": Vector2(-1, 0), "w": Vector2(1, 0)}[side]
		var edge := door
		match side:
			"n": edge.y = inner.position.y
			"s": edge.y = inner.end.y
			"e": edge.x = inner.end.x
			"w": edge.x = inner.position.x
		var inside := edge + into * 0.8
		var is_home: bool = it.def.get("home", false)
		if is_home:
			# Le studio est fermé à clé tant qu'on ne l'a pas acheté.
			check(not w.clear_path(door, inside, Player.RADIUS), "studio fermé à clé avant l'achat")
			w.set_door(String(it.def.id) + ":home_door", true)
		check(w.clear_path(door, inside, Player.RADIUS), "on entre à pied : %s" % it.def.name)
		check(w.interior_at(inside) == it, "à l'intérieur : %s" % it.def.name)
		var deeper := edge + into * 1.2
		check(not w.clear_path(door, deeper, 0.95), "la voiture ne passe pas la porte : %s" % it.def.name)
		if is_home:
			w.set_door(String(it.def.id) + ":home_door", false)
			continue
		var k: Dictionary = it.def.keeper
		check(inner.has_point(Vector2(k.x, k.y)), "le marchand est dans sa boutique : %s" % it.def.name)
		# On peut s'approcher du marchand à portée de parole (comptoir entre les deux).
		check(Vector2(k.x, k.y).distance_to(inside) < 6.0, "marchand pas trop loin de la porte : %s" % it.def.name)
	var h := Vector2(ZONE.hospital.x, ZONE.hospital.y)
	check(not w.blocked(h, Player.RADIUS) and w.is_sidewalk(h), "le dispensaire (réveil) est sur un trottoir libre")
	check(w.is_sidewalk(Vector2(40, 40)) and not w.is_sidewalk(_street_pt(w, "ring_n", 0.5))
		and w.is_sidewalk(_street_pt(w, "ring_n", 0.5, 3.0 + StreetNet.SIDEWALK / 2.0)), "trottoir et chaussée bien distingués")
	# Le relief : la place du Carillon est en haut de la colline, le port au niveau de la mer.
	check(w.relief_at(_old(34, 42)) > 4.0 and absf(w.relief_at(_street_pt(w, "quai_o", 0.5))) < 1.0, "la place est en hauteur, les quais en bas")
	check(w.terrain.is_wet(_old(110, 70)) and w.blocked(_old(110, 70), 0.3), "on ne marche pas dans le port")
	var steep := 0.0
	for st in w.net.streets:
		if StreetNet.is_road(st):
			var pts: PackedVector2Array = st.points
			for k in pts.size() - 1:
				steep = maxf(steep, absf(w.terrain.height(pts[k + 1]) - w.terrain.height(pts[k])) / maxf(0.01, pts[k].distance_to(pts[k + 1])))
	check(steep < 0.5, "pas de marche brutale dans les rues (pente max %.0f %%)" % (steep * 100.0))
	var gen: Array = ZONE.buildings.filter(func(b): return b.get("generated", false))
	check(gen.size() > 30, "des maisons le long des rues (%d)" % gen.size())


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
	check(old.vehicles.is_empty() and old.driving == "" and old.map_moved, "partie de l'étape 1 au volant : la carte a changé, on repart à pied du départ")
	s.write({"zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1.0, "y": 2.0, "facing": 0.0, "money": 321, "health": 55.0, "weapons": ["fists", "pistol", "inconnue"], "ammo": {"pistol": 7}, "weapon": "pistol"}})
	back = s.load_game()
	check(back.player.money == 321 and back.player.health == 55.0 and back.player.weapon == "pistol", "relit l'argent, la santé et l'arme tenue")
	check(back.player.weapons == ["fists", "pistol"] and back.player.ammo.pistol == 7, "relit les armes (et ignore une arme inconnue)")
	var v2 := {"version": 2, "zone": "carillon", "player": {"x": 1, "y": 2, "facing": 0}, "driving": "", "vehicles": []}
	var older := SaveManager.parse(JSON.stringify(v2))
	check(older.player.money == preload("res://data/rules.gd").START_MONEY and older.player.weapons == ["fists"], "partie de l'étape 2 : argent de départ et poings")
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
	check(lanes.lanes.size() == 2 * ZONE.traffic.rings.size(), "deux sens de circulation par quartier")
	check(lanes.length(0) > 60.0 and lanes.length(1) > 60.0, "voies intérieure et extérieure (%.0f m, %.0f m)" % [lanes.length(0), lanes.length(1)])
	var curvy := lanes.lanes.filter(func(L): return L.points.size() > 12)
	check(not curvy.is_empty() and curvy.all(func(L): return L.corners.size() > 0 and L.corners.size() < L.points.size()), "rues courbes : seuls les vrais virages comptent")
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
		check(absf(q.s - 30.0) < 0.1 and absf(q.lat - 0.7) < 0.05, "voie %d : position et écart retrouvés" % li)
	# On roule à droite : en allant vers l'est sur la rue du nord, on est du côté sud.
	var lp := lanes.point_at(0, 20.0)
	var ld := lanes.dir_at(0, 20.0)
	var li_c := 4
	lp = lanes.point_at(li_c, 20.0)
	ld = lanes.dir_at(li_c, 20.0)
	var mid: Dictionary = w.net.nearest(lp, Callable(StreetNet, "is_road"))
	check(not mid.is_empty() and (lp - (mid.point as Vector2)).dot(TrafficLanes._right(ld)) > 1.0, "on roule à droite")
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
	player.pos2 = _old(40, 40)
	var npcs: Array[Npc] = []
	traffic.fill(vehicles, player.pos2, true)
	check(traffic.drivers.size() == traffic.wanted() and traffic.wanted() >= 12, "%d voitures en circulation" % traffic.drivers.size())
	var step := func(seconds: float) -> Array:
		var events := []
		for i in int(seconds * 60):
			await physics_frame
			events.append_array(traffic.update(1.0 / 60, player, vehicles, npcs))
			for v in vehicles:
				v.drive(1.0 / 60, v.ai_controls if not v.driver.is_empty() else {})
			world.signals.advance(1.0 / 60)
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
	# (Un feu rouge fait attendre jusqu'à une vingtaine de secondes.)
	check(slowest > 100.0, "toutes les voitures roulent (la moins rapide : %.0f m en 40 s)" % slowest)
	check(crashes == 0, "aucun accrochage entre habitants (%d)" % crashes)
	check(worst_lat < 2.9, "elles restent sur leur voie (écart max %.2f m)" % worst_lat)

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
	player.pos2 = _old(40, 40)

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
	var before := traffic.lanes.ahead(lane, front, cross.s)
	check(absf(car.speed) < 0.3 and before > 1.2 and before < 20.0, "laisse passer le piéton (avant à %.1f m des bandes)" % before)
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


func _test_combat() -> void:
	var W = preload("res://data/weapons.gd")
	for id in W.ORDER:
		var w: Dictionary = W.WEAPONS[id]
		check(w.has_all(["name", "kind", "price", "damage", "range", "arc", "cooldown"]), "arme complète : %s" % id)
		if w.kind == "gun":
			check(w.has_all(["ammo_start", "ammo_pack", "ammo_price"]), "munitions définies : %s" % id)
	var scene := Node3D.new()
	root.add_child(scene)
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var combat := Combat.new(world)
	var nf := _nougat()
	var a := Npc.new(1, nf + Vector2(6, 10), "")
	var b := Npc.new(2, nf + Vector2(2, 7), "")
	scene.add_child(a)
	scene.add_child(b)
	var list: Array = [a, b]
	# Visée : devant soi oui, derrière non.
	check(combat.auto_target(nf + Vector2(6, 7.5), PI / 2, W.WEAPONS.pistol, list) == a, "vise le passant devant soi")
	check(combat.auto_target(nf + Vector2(6, 7.5), -PI / 2, W.WEAPONS.pistol, list) == null, "ne vise pas derrière soi")
	check(combat.auto_target(nf + Vector2(6, 7.5), PI / 2, W.WEAPONS.fists, list) == null, "les poings ne portent pas à 2,5 m")
	# Une balle s'arrête au premier mur (la supérette est au nord de la rue).
	var hit := combat.trace(nf + Vector2(2, 3), Vector2(0, -1), 22.0, [], [])
	check(hit.end.y > nf.y - 1.0 and hit.end.y < nf.y + 0.5, "la balle s'arrête sur le mur (y = %.1f)" % (hit.end.y - nf.y))
	check(combat.auto_target(nf + Vector2(2, 3), -PI / 2, W.WEAPONS.pistol, [Npc.new(3, nf + Vector2(2, -7), "")]) == null, "on ne vise pas à travers un mur")
	# Deux balles de pistolet : le passant tombe et ne se relève pas.
	var npcs := NpcManager.new(world)
	scene.add_child(npcs)
	var target: Npc = npcs.npcs[0]
	target.brave = false
	target.pos2 = nf + Vector2(6, 11)
	var from := nf + Vector2(6, 8)
	for k in 2:
		var res := combat.strike(from, PI / 2, "pistol", [target], [])
		check(res.hits.size() == 1 and res.hits[0].npc == target, "le tir %d touche" % (k + 1))
		for h in res.hits:
			npcs.hurt(h.npc, h.damage, from)
	check(not target.alive, "deux balles : le passant meurt")
	check(combat.auto_target(from, PI / 2, W.WEAPONS.pistol, [target]) == null, "on ne vise plus un corps")
	# Le corps s'efface puis disparaît.
	var player := Player.new()
	scene.add_child(player)
	player.pos2 = nf + Vector2(30, 0)
	for i in int((NpcManager.BODY_TIME + NpcManager.FADE_TIME + 0.5) * 30):
		npcs.update(1.0 / 30, player, [], false)
	check(not npcs.npcs.has(target), "le corps s'efface et disparaît")
	npcs.cull(player.pos2)
	check(npcs._regulars().size() == ZONE.npc_count, "un nouveau passant arrive")
	# Un passant peureux fuit, un courageux se bat et frappe le joueur.
	var shy: Npc = npcs.npcs[1]
	shy.brave = false
	npcs.hurt(shy, 9, shy.pos2 + Vector2(1, 0))
	check(shy.state == Npc.State.FLEE, "un passant peureux s'enfuit")
	var tough: Npc = npcs.npcs[2]
	tough.brave = true
	player.pos2 = tough.pos2 + Vector2(2.5, 0)
	npcs.hurt(tough, 9, player.pos2)
	check(tough.state == Npc.State.FIGHT, "un passant courageux rend les coups")
	var punches := 0
	for i in 120:
		await physics_frame
		punches += npcs.update(1.0 / 60, player, [], false).filter(func(e): return e.npc == tough).size()
	check(punches >= 1, "il s'approche et frappe (%d coups)" % punches)
	player.pos2 = tough.pos2 + Vector2(20, 0)
	for i in 10:
		npcs.update(1.0 / 60, player, [], false)
	check(tough.state != Npc.State.FIGHT, "il abandonne quand le joueur s'éloigne")
	# Taser : immobilise sans blesser.
	var calm: Npc = npcs.npcs[3]
	calm.pos2 = nf + Vector2(1, 10.2)
	calm.state = Npc.State.IDLE
	var before := calm.health
	var zap := combat.strike(calm.pos2 + Vector2(-4, 0), 0.0, "taser", [calm], [])
	for h in zap.hits:
		npcs.hurt(h.npc, h.damage, calm.pos2 + Vector2(-4, 0), false, W.WEAPONS.taser.stun)
	check(calm.state == Npc.State.KNOCKED and calm.health == before, "le taser immobilise sans blesser")
	# Le joueur : coups, K.-O., armes.
	player.hurt(150)
	check(not player.alive, "le joueur peut être mis K.-O.")
	var p2 := Player.new()
	p2.give_weapon("shotgun", 8)
	p2.give_weapon("bat")
	check(p2.weapons == ["fists", "bat", "shotgun"] and p2.ammo.shotgun == 8, "armes rangées dans l'ordre, munitions fournies")
	p2.cycle_weapon(-1)
	check(p2.weapon == "shotgun", "changer d'arme fait le tour")
	p2.free()
	scene.queue_free()


func _test_police() -> void:
	var R = preload("res://data/rules.gd")
	# Réseau des routes : carrefours reliés, chemins qui restent sur la chaussée.
	var w := ZoneWorld.new(ZONE)
	var roads := _roads(w)
	check(roads.nodes.size() >= 4 and roads.edges.size() >= 4, "réseau des routes construit (%d points)" % roads.nodes.size())
	for pair in [[_street_pt(w, "ring_n", 0.5), _street_pt(w, "corniche2", 0.5)], [_street_pt(w, "accoules", 0.3), _street_pt(w, "quai_e1", 0.6)], [_street_pt(w, "bd2", 0.5), _street_pt(w, "ring_s1", 0.5)]]:
		var r := roads.route(pair[0], pair[1])
		var ok := r.size() >= 1 and (r.back() as Vector2).distance_to(pair[1]) < 1.0
		var prev: Vector2 = pair[0]
		for q: Vector2 in r:
			ok = ok and w.clear_path(prev, q, 1.0)
			prev = q
		check(ok, "chemin par les routes de %s à %s" % [pair[0], pair[1]])

	var scene := Node3D.new()
	root.add_child(scene)
	w.build_physics(scene)
	var npcs := NpcManager.new(w)
	scene.add_child(npcs)
	var cars: Array[Vehicle] = []
	var add_car := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		cars.append(v)
		scene.add_child(v)
		return v
	var remove_car := func(v: Vehicle) -> void:
		cars.erase(v)
		v.queue_free()
	var police := Police.new(w, npcs, add_car, remove_car)
	scene.add_child(police)
	check(police.officers().size() == ZONE.police.patrols, "des agents patrouillent")
	police.points = float(preload("res://data/rules.gd").WANTED_STEPS[2])
	police.drop_star()
	var two := police.stars
	police.drop_star()
	var one := police.stars
	police.drop_star()
	check(two == 2 and one == 1 and police.stars == 0, "changer de tenue fait perdre une étoile (3 → 2 → 1 → 0)")
	var player := Player.new()
	scene.add_child(player)
	var nf := _nougat()
	var far := nf + Vector2(60, 40)
	var hide_all := func() -> void:
		for n in npcs.npcs:
			if n.state != Npc.State.FIXED:
				n.pos2 = far
	var run := func(seconds: float) -> Array:
		var ev := []
		for i in int(seconds * 30):
			ev.append_array(police.update(1.0 / 30, player, cars))
		return ev

	# Personne ne voit : rien ne se passe.
	hide_all.call()
	player.pos2 = nf + Vector2(6, 7)
	police.crime("assault", player.pos2)
	run.call(5.0)
	check(police.stars == 0 and police.pending.is_empty(), "sans témoin, la police ne sait rien")

	# Un témoin voit, appelle au bout de quelques secondes.
	var civ: Npc = npcs.npcs.filter(func(n): return not n.police and n.state != Npc.State.FIXED)[0]
	civ.pos2 = nf + Vector2(10, 7)
	police.crime("assault", player.pos2)
	check(police.pending.size() == 1 and police.stars == 0, "le témoin part appeler")
	var ev: Array = run.call(R.CALL_DELAY + 0.3)
	check(police.stars == 1 and ev.any(func(e): return e.kind == "called"), "après l'appel : 1 étoile")
	police.clear()

	# Le témoin est réduit au silence avant d'appeler.
	police.crime("gunfire", player.pos2)
	check(police.pending.size() == 1, "un témoin entend les coups de feu")
	npcs.hurt(civ, 999, player.pos2)
	npcs.crimes.clear()
	run.call(R.CALL_DELAY + 0.3)
	check(police.stars == 0, "témoin mort avant d'appeler : pas d'étoile")

	# Un témoin derrière un mur ne voit rien (le joueur est dans la supérette, porte au sud).
	var other: Npc = npcs.npcs.filter(func(n): return n.alive and not n.police and n.state != Npc.State.FIXED)[0]
	other.pos2 = nf + Vector2(2, -4)
	police.crime("assault", nf + Vector2(2, -14))
	check(police.pending.is_empty(), "pas de témoin à travers un mur")
	other.pos2 = far

	# Un agent voit la scène : tout de suite recherché, il poursuit.
	var cop: Npc = police.officers()[0]
	cop.pos2 = nf + Vector2(12, 7)
	police.crime("assault", player.pos2)
	check(police.stars >= 1 and cop.state == Npc.State.CHASE, "un agent voit : recherché tout de suite")

	# Arrestation : l'agent est contre le joueur.
	cop.pos2 = player.pos2 + Vector2(0.8, 0)
	var busted := false
	for i in 90:
		await physics_frame
		for e in police.update(1.0 / 60, player, cars):
			busted = busted or e.kind == "busted"
	check(busted, "l'agent au contact arrête le joueur")
	police.clear()
	check(police.stars == 0 and cop.state != Npc.State.CHASE, "fin de poursuite : l'agent reprend sa ronde")
	var p2 := Player.new()
	p2.give_weapon("pistol", 24)
	p2.confiscate()
	check(p2.weapons == ["fists"] and p2.ammo.is_empty(), "arrêté : armes confisquées")
	p2.free()

	# On sème la police quand plus personne ne nous voit.
	for o in police.officers():
		o.pos2 = far
	police.points = R.WANTED_STEPS[0]
	police.last_known = player.pos2
	ev = run.call(R.LOSE_BASE + R.LOSE_PER_STAR + 1.0)
	check(police.stars == 0 and ev.any(func(e): return e.kind == "lost"), "hors de vue assez longtemps : semé")
	for v in cars.duplicate():
		remove_car.call(v)
	police.units.clear()

	# Une voiture de police vient par les routes jusqu'au joueur et les agents descendent.
	player.pos2 = _street_pt(w, "ring_n", 0.5, 3.0 + StreetNet.SIDEWALK / 2.0)
	# Les agents à pied sont loin : c'est la voiture qui doit venir.
	for o in police.officers():
		o.pos2 = far
	police.points = R.WANTED_STEPS[1]
	police.last_known = player.pos2
	police.seen = false
	police.unseen_time = 0.0
	var deployed := false
	var start_d := INF
	for i in 60 * 30:
		await physics_frame
		police.update(1.0 / 60, player, cars)
		for v in cars:
			v.drive(1.0 / 60, v.ai_controls if not v.driver.is_empty() else {})
		if i == 30 and not police.units.is_empty():
			start_d = (police.units[0].v as Vehicle).pos2.distance_to(player.pos2)
		if police.units.any(func(u): return u.state == "parked"):
			deployed = true
			break
	check(start_d >= Police.SPAWN_MIN - 3.0, "la voiture de police arrive de loin (%.0f m)" % start_d)
	check(deployed, "la voiture de police rejoint le joueur et les agents descendent")
	if deployed:
		var u: Dictionary = police.units.filter(func(u): return u.state == "parked")[0]
		check(u.crew.size() == 2 and u.crew.all(func(o): return o.state == Npc.State.CHASE), "deux agents à pied poursuivent")
	# Taser jusqu'à 2 étoiles : le joueur finit paralysé ou arrêté.
	var stunned := false
	for i in 60 * 8:
		await physics_frame
		for e in police.update(1.0 / 60, player, cars):
			busted = e.kind == "busted"
		stunned = stunned or player.stun_time > 0
	check(stunned, "les agents utilisent le taser")
	scene.queue_free()

	# Sauvegarde : une voiture de police volée le reste.
	var back := SaveManager.parse(JSON.stringify({"version": 9, "zone": "carillon", "driving": "p1",
		"player": {"x": 1, "y": 2, "facing": 0},
		"vehicles": [{"id": "p1", "kind": "extra", "x": 3, "y": 4, "heading": 0, "style": "police"}]}))
	check(back.vehicles[0].style == "police", "la voiture de police volée est sauvegardée")


func _test_robbery() -> void:
	var R = preload("res://data/rules.gd")
	var w := ZoneWorld.new(ZONE)
	var shop: Dictionary = w.interiors.filter(func(i): return i.def.id == "nougat")[0]
	var guns: Dictionary = w.interiors.filter(func(i): return i.def.id == "poivre")[0]
	var rob := Robbery.new()
	check(rob.robbable(shop) and not rob.robbable(guns), "on braque la supérette, pas l'armurerie")
	var keeper := Npc.new(1, Vector2(36.4, 13.7), "", "Monsieur Nougat")
	var player := Player.new()
	player.give_weapon("knife")
	player.weapon = "knife"
	rob.start(shop, keeper)
	check(keeper.has_meta("hands_up"), "le marchand lève les mains")
	var cash := 0
	var alarm_at := -1.0
	var done := false
	var t := 0.0
	while t < R.ROBBERY_TIME + 1.0 and not done:
		t += 0.1
		for e in rob.update(0.1, player, shop):
			match e.kind:
				"cash": cash += e.amount
				"alarm": alarm_at = t
				"done": done = true
	check(done and cash >= shop.def.robbery.cash_min and cash <= shop.def.robbery.cash_max, "la caisse est vidée (%d €)" % cash)
	check(absf(alarm_at - R.ROBBERY_ALARM) < 0.15, "l'alarme sonne au bout de %.1f s" % alarm_at)
	check(rob.empty(shop) and not keeper.has_meta("hands_up"), "ensuite la caisse est vide")
	rob.update(R.ROBBERY_COOLDOWN + 1.0, player, null)
	check(not rob.empty(shop), "la caisse se remplit avec le temps")
	# Partir en courant : on garde ce qu'on a déjà.
	rob.start(shop, keeper)
	cash = 0
	for e in rob.update(2.0, player, shop):
		if e.kind == "cash":
			cash += e.amount
	var left := rob.update(0.1, player, null)
	check(cash > 0 and cash < shop.def.robbery.cash_max and left.any(func(e): return e.kind == "left"), "partir tôt : on part avec moins (%d €)" % cash)
	# Ranger son arme arrête aussi le braquage.
	rob.update(R.ROBBERY_COOLDOWN + 1.0, player, null)
	rob.start(shop, keeper)
	player.weapon = "fists"
	check(rob.update(0.1, player, shop).any(func(e): return e.kind == "left") and rob.active.is_empty(), "sans arme, le braquage s'arrête")
	check(R.START_MONEY <= 100, "argent de départ : presque rien")
	# Sauvegarde v4 : caisses vides.
	var back := SaveManager.parse(JSON.stringify({"version": 4, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "shops_empty": {"nougat": 120.0, "bad": "x"}}))
	check(back.shops_empty == {"nougat": 120.0}, "la sauvegarde garde les caisses vides")
	var old := SaveManager.parse(JSON.stringify({"version": 3, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0, "money": 1500}}))
	check(old.shops_empty.is_empty() and old.player.money == 1500, "une partie de l'étape 4 garde son argent")
	keeper.free()
	player.free()


func _test_chop_shop() -> void:
	var w := ZoneWorld.new(ZONE)
	var chop := ChopShop.new(ZONE)
	check(chop.enabled(), "le quartier a un garage clandestin")
	var c := chop.area.get_center()
	check(not w.blocked(c, 1.6) and not w.is_sidewalk(c), "l'aire du garage est sur la chaussée, dégagée")
	var roads := _roads(w)
	var from := _street_pt(w, "ring_e1", 0.5)
	var r := roads.route(from, c)
	var prev := from
	var ok := true
	for q: Vector2 in r:
		ok = ok and w.clear_path(prev, q, 1.0)
		prev = q
	check(ok and prev.distance_to(c) < 3.5, "on rejoint le garage en voiture")
	var lanes := TrafficLanes.new(ZONE.traffic, w.crossings)
	var off_lane := true
	for i in lanes.lanes.size():
		off_lane = off_lane and lanes.point_at(i, lanes.project(i, c).s).distance_to(c) > 4.0
	check(off_lane, "le garage est hors de la circulation")
	var k: Dictionary = ZONE.chop_shop.keeper
	check(w.is_sidewalk(Vector2(k.x, k.y)), "le garagiste est sur le trottoir")
	var near_k: Dictionary = w.nearest_node(Vector2(k.x, k.y))
	var free_k := true
	for l: String in near_k.links:
		free_k = free_k and w.clear_path(near_k.pos, w.nodes[l].pos, Npc.RADIUS)
	check(free_k, "le garagiste ne bloque pas les passants")
	var npcs := NpcManager.new(w)
	check(npcs.garage_keeper() != null and npcs.garage_keeper().person_name == k.name, "le garagiste est là")
	npcs.free()
	var stolen := Vehicle.new({"id": "x1", "kind": "extra", "x": c.x, "y": c.y, "heading": 0, "color": "#ffffff"})
	check(chop.in_area(stolen) and chop.refusal(stolen, 0) == "", "il achète une voiture volée")
	check(chop.price(stolen) == ZONE.chop_shop.price, "prix d'une voiture intacte : %d €" % chop.price(stolen))
	stolen.health = 50.0
	check(chop.price(stolen) == int(ZONE.chop_shop.price / 2.0 / 10.0 + 0.5) * 10, "abîmée de moitié : moitié prix")
	stolen.health = 0.0
	check(chop.price(stolen) == ZONE.chop_shop.price_min, "une épave vaut le minimum")
	var cop := Vehicle.new({"id": "p1", "kind": "extra", "style": "police", "x": c.x, "y": c.y, "heading": 0, "color": "#ffffff"})
	check(chop.price(cop) == ZONE.chop_shop.price_police, "une voiture de police vaut plus")
	var cab := Vehicle.new({"id": "c1", "kind": "extra", "style": "cabriolet", "x": c.x, "y": c.y, "heading": 0, "color": "#ffffff"})
	check(chop.price(cab) == 600 and cab.spec.max_speed > stolen.spec.max_speed, "le cabriolet, plus rapide, vaut 600 €")
	cab.free()
	var bulle := Vehicle.new({"id": "bulle", "kind": "zone", "x": c.x, "y": c.y, "heading": 0, "color": "#ffffff"})
	check(chop.refusal(bulle, 0) != "", "il refuse les voitures du quartier")
	check(chop.refusal(cop, 2) != "", "il refuse si la police te poursuit")
	chop.sell(cop)
	check(chop.refusal(stolen, 0) != "", "ensuite, l'atelier est plein un moment")
	chop.update(ZONE.chop_shop.wait + 1.0)
	check(chop.refusal(stolen, 0) == "", "puis il reprend des voitures")
	for v in [stolen, cop, bulle]:
		v.free()
	var back := SaveManager.parse(JSON.stringify({"version": 5, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "garage_wait": 75.0}))
	check(back.garage_wait == 75.0, "la sauvegarde garde l'attente du garage")
	var old := SaveManager.parse(JSON.stringify({"version": 4, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}}))
	check(old.garage_wait == 0.0, "une partie de l'étape précédente se relit")


func _test_jobs() -> void:
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	var data := preload("res://data/jobs.gd")
	for c in ZONE.jobs.contacts:
		check(data.CONTACTS.has(c.id), "%s a une fiche de boulots" % c.name)
		check(w.is_sidewalk(Vector2(c.x, c.y)), "%s est sur le trottoir" % c.name)
		check(npcs.contact(c.id) != null, "%s est là" % c.name)
	check(npcs.contact(ZONE.chop_shop.keeper.contact) == npcs.garage_keeper(), "Gégé propose aussi des commandes")
	for d in ZONE.jobs.drops:
		check(not w.blocked(Vector2(d.x, d.y), 0.5), "lieu de livraison dégagé : " + d.name)
	for hex in data.ORDER.colors:
		check(ZONE.traffic.colors.has(hex), "la couleur commandée existe dans la circulation : " + data.ORDER.colors[hex])

	var jobs := Jobs.new(ZONE)
	# Le soir : Basile est là (Gégé, lui, prend ses commandes en journée).
	jobs.hour = 18.0
	var basile := Vector2(ZONE.jobs.contacts[0].x, ZONE.jobs.contacts[0].y)
	var spawn := func(from: Vector2, who: String): return npcs.add_debtor(from, who, data.DEBT.talk)
	# Livraison
	jobs.rng.seed = 1
	var r := {}
	for i in 20:
		r = jobs.talk("basile", basile, spawn)
		if r.job.kind == "delivery":
			break
		jobs.abandon()
		jobs.waits.clear()
	check(r.job.kind == "delivery" and r.line != "", "Basile propose une livraison")
	check(not jobs.available("basile") and not jobs.available("gege"), "un seul boulot à la fois")
	check(jobs.talk("gege", basile, spawn).job.is_empty(), "les autres contacts attendent")
	var t: Vector2 = jobs.target()
	check(t.distance_to(basile) > 25.0, "on livre loin de Basile")
	check(jobs.update(1.0, basile).is_empty(), "rien tant qu'on n'est pas arrivé")
	var ev := jobs.update(0.1, t)
	check(ev.size() == 1 and ev[0].kind == "paid" and ev[0].pay > 0, "paquet livré : payé %d €" % (ev[0].pay if ev.size() > 0 else 0))
	check(not jobs.available("basile"), "Basile se repose un peu ensuite")
	jobs.update(data.CONTACT_WAIT + 1.0, basile)
	check(jobs.available("basile"), "puis il a du boulot à nouveau")
	# Livraison trop lente
	jobs.active = {}
	for i in 20:
		r = jobs.talk("basile", basile, spawn)
		if r.job.kind == "delivery":
			break
		jobs.abandon()
		jobs.waits.clear()
	ev = jobs.update(r.job.time_left + 1.0, basile)
	check(ev.size() == 1 and ev[0].kind == "failed", "trop tard : le boulot est raté")
	# Dette
	jobs.waits.clear()
	for i in 20:
		r = jobs.talk("basile", basile, spawn)
		if r.job.kind == "debt":
			break
		jobs.abandon()
		jobs.waits.clear()
	check(r.job.kind == "debt", "Basile envoie secouer un débiteur")
	var debtor: Npc = r.job.debtor
	check(debtor != null and not debtor.brave and debtor.pos2.distance_to(basile) >= 22.0, "le débiteur se promène plus loin et ne se bat pas")
	check(jobs.target() == debtor.pos2, "la carte suit le débiteur")
	npcs.hurt(debtor, 8.0, debtor.pos2 + Vector2(1, 0))
	ev = jobs.update(0.1, basile)
	check(ev.size() == 1 and ev[0].kind == "paid" and ev[0].pay >= data.DEBT.pay_min, "un coup et il paie")
	check(debtor.extra and not debtor.has_meta("talk_lines"), "ensuite c'est un passant comme les autres")
	jobs.waits.clear()
	for i in 20:
		r = jobs.talk("basile", basile, spawn)
		if r.job.kind == "debt":
			break
		jobs.abandon()
		jobs.waits.clear()
	npcs.hurt(r.job.debtor, 999.0, basile)
	ev = jobs.update(0.1, basile)
	check(ev.size() == 1 and ev[0].kind == "failed", "débiteur tué : boulot raté")
	# Commande du garage
	jobs.waits.clear()
	r = jobs.talk("gege", basile, spawn)
	check(r.job.kind == "order", "Gégé commande une voiture")
	var chop := ChopShop.new(ZONE)
	var c := chop.area.get_center()
	var good := Vehicle.new({"id": "x1", "kind": "extra", "x": c.x, "y": c.y, "heading": 0, "color": r.job.color})
	var other := "#ff9fb2" if r.job.color != "#ff9fb2" else "#9fc8ff"
	var bad := Vehicle.new({"id": "x2", "kind": "extra", "x": c.x, "y": c.y, "heading": 0, "color": other})
	check(jobs.order_matches(good.color) and not jobs.order_matches(bad.color), "il reconnaît la couleur commandée")
	chop.sell(bad)
	check(chop.refusal(good, 0, true) == "" and chop.refusal(bad, 0) != "", "la commande passe même si l'atelier est plein")
	check(jobs.complete_order() == data.ORDER.bonus and jobs.active.is_empty(), "commande livrée : bonus payé")
	good.free()
	bad.free()
	npcs.free()
	# Sauvegarde
	var back := SaveManager.parse(JSON.stringify({"version": 6, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "jobs_wait": {"basile": 30.0, "bad": "x"}}))
	check(back.jobs_wait == {"basile": 30.0}, "la sauvegarde garde l'attente des contacts")
	var old := SaveManager.parse(JSON.stringify({"version": 5, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "garage_wait": 10.0}))
	check(old.jobs_wait.is_empty() and old.garage_wait == 10.0, "une partie de l'étape précédente se relit")


func _test_minimap() -> void:
	var places := Minimap.places_of(ZONE)
	check(places.size() == ZONE.interiors.size() + 3 + preload("res://data/bus.gd").STOPS.size(), "la carte signale commerces, garage, dispensaire, commissariat, arrêts de bus")
	var m := Minimap.new(ZONE)
	m.set_state({"player": Vector2(40, 40), "heading": 0.0})
	check(m._to_map(Vector2(40, 40)).is_equal_approx(m.size / 2.0), "le joueur est au centre de la carte")
	check(m._to_map(Vector2(40, 30)).y < m.size.y / 2.0, "le nord est en haut")
	m.free()


func _test_daynight() -> void:
	var c := DayClock.new()
	check(c.hour == RULES.START_HOUR and c.darkness() == 0.0 and not c.is_night(), "une partie commence en plein jour")
	c.advance(RULES.DAY_LENGTH / 2.0)
	check(is_equal_approx(c.hour, fposmod(RULES.START_HOUR + 12.0, 24.0)), "une demi-journée passe en %d s" % int(RULES.DAY_LENGTH / 2.0))
	check(DayClock.darkness_at(23.0) == 1.0 and DayClock.darkness_at(3.0) == 1.0, "il fait nuit à 23 h et à 3 h")
	var dusk := DayClock.darkness_at(RULES.NIGHT_FROM - RULES.DUSK / 2.0)
	check(dusk > 0.3 and dusk < 0.7, "au crépuscule, entre les deux")
	check(DayClock.open_at(10.0, [8, 20]) and not DayClock.open_at(22.0, [8, 20]), "l'armurerie ouvre en journée")
	check(DayClock.open_at(23.0, [17, 5]) and DayClock.open_at(2.0, [17, 5]) and not DayClock.open_at(12.0, [17, 5]), "Basile sort le soir et la nuit")
	check(DayClock.open_at(3.0, []), "sans horaires : ouvert tout le temps")
	c.hour = 21.75
	check(c.text() == "21 h 45", "l'heure s'affiche : " + c.text())
	var jobs := Jobs.new(ZONE)
	jobs.hour = 12.0
	check(not jobs.available("basile") and jobs.available("gege"), "à midi, Basile n'est pas là, Gégé prend des commandes")
	jobs.hour = 22.0
	check(jobs.available("basile") and not jobs.available("gege"), "à 22 h, c'est l'inverse")
	check(jobs.talk("gege", Vector2.ZERO, func(_a, _b): return null).line != "", "Gégé explique que les commandes, c'est en journée")
	var back := SaveManager.parse(JSON.stringify({"version": 7, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "hour": 22.5}))
	check(back.hour == 22.5, "la sauvegarde garde l'heure")
	var old := SaveManager.parse(JSON.stringify({"version": 6, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}}))
	check(old.hour == RULES.START_HOUR, "une ancienne partie reprend le matin")
	var before_map := SaveManager.parse(JSON.stringify({"version": 7, "zone": "port-mirabelle", "driving": "bulle",
		"vehicles": [{"id": "bulle", "x": 40, "y": 40, "heading": 0}], "player": {"x": 40, "y": 40, "facing": 0, "money": 900}, "hour": 14.0}))
	check(before_map.map_moved and before_map.vehicles.is_empty() and before_map.driving == "" and before_map.player.money == 900,
		"partie d'avant la nouvelle carte : on repart du départ, l'argent est gardé")
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	npcs.crowd = RULES.NIGHT_CROWD
	for i in 6:
		npcs.cull(Vector2(-500, -500))
	check(npcs._regulars().size() == npcs._crowd_target(), "la nuit, des passants rentrent chez eux (%d dehors)" % npcs._regulars().size())
	npcs.free()


func _test_quais() -> void:
	var city := preload("res://data/city.gd")
	check(ZONE.districts.size() == 5, "la ville a cinq quartiers")
	check(city.district_at(ZONE, _old(40, 40)) == "Vieux-Carillon" and city.district_at(ZONE, _old(120, 40)) == "Les Quais", "on sait dans quel quartier on est")
	var w := ZoneWorld.new(ZONE)
	var roads := _roads(w)
	var goal := _street_pt(w, "quai_e1", 0.5)
	var r := roads.route(_street_pt(w, "ring_w1", 0.5), goal)
	check(not r.is_empty() and r[-1].distance_to(goal) < 6.0, "la police peut rouler jusqu'aux Quais")
	var nougat: Dictionary = w.interiors.filter(func(it): return it.def.id == "nougat")[0]
	var door_node: String = w.nearest_node(nougat.door_outside).id
	var start := RoadGraph.shortest(w.nodes, door_node, "mole_c")
	check(not start.is_empty(), "à pied, on va de Chez Nougat au bout de la jetée")
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var melons := npcs.npcs.filter(func(n): return n.has_meta("gang") and n.get_meta("gang") == "melon")
	check(melons.size() == ZONE.gangs[0].count, "%d Chapeaux-Melon dans les Quais" % melons.size())
	var turf: Rect2 = melons[0].get_meta("turf")
	var p := Player.new()
	p.pos2 = Vector2(-50, -50)
	for i in 600:
		npcs.update(1.0 / 30, p, [], false)
	check(melons.all(func(n): return turf.grow(2.0).has_point(n.pos2)), "ils ne quittent pas leur territoire")
	var a: Npc = melons[0]
	var b: Npc = melons[1]
	b.pos2 = a.pos2 + Vector2(3, 0)
	npcs.hurt(a, 5.0, a.pos2 + Vector2(-1, 0))
	check(b.state == Npc.State.FIGHT, "frapper un Melon, c'est se battre avec ses amis")
	check(npcs.contact("gaston") != null and preload("res://data/jobs.gd").CONTACTS.has("gaston"), "Gaston propose des boulots")
	check(ZONE.interiors.any(func(it): return it.id == "sardine" and it.has("robbery")), "la poissonnerie se braque")
	p.free()
	npcs.free()


func _test_rides() -> void:
	const VEHICLES := preload("res://data/vehicles.gd")
	var w := ZoneWorld.new(ZONE)
	# Modèles : chaque véhicule a sa taille et sa conduite.
	var van := Vehicle.new({"id": "tv", "style": "camionnette", "color": "#ffffff", "x": 40, "y": 24, "heading": 0})
	var bike := Vehicle.new({"id": "tb", "style": "velo", "color": "#7ccfb9", "x": 40, "y": 24, "heading": 0})
	var odd := Vehicle.new({"id": "tx", "style": "soucoupe", "color": "#ffffff", "x": 40, "y": 24, "heading": 0})
	check(van.label == "la camionnette" and van.spec.length > Vehicle.SPEC.length, "la camionnette est plus longue que la citadine")
	check(bike.two_wheels and bike.spec.max_speed < Vehicle.SPEC.max_speed, "le vélo est un deux-roues, plus lent")
	check(odd.style == "citadine", "un modèle inconnu redevient une citadine")
	check(bike.of_label() == "du vélo" and van.of_label() == "de la camionnette", "« Descendre du vélo », « de la camionnette »")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for i in 200:
		seen[VEHICLES.pick(VEHICLES.TRAFFIC_MIX, rng)] = true
	check(seen.size() == VEHICLES.TRAFFIC_MIX.size(), "la circulation mélange %d modèles" % seen.size())
	check(ZONE.traffic.mixes.size() == ZONE.traffic.rings.size(), "chaque boucle de circulation a son mélange")
	# Stations : places libres, sur le trottoir, remplies au chargement, louées contre quelques euros.
	check(ZONE.rentals.size() >= 4, "des stations de vélos et de trottinettes dans la ville")
	for st in ZONE.rentals:
		for sl in Rentals.slots(st):
			var p := Vector2(sl.x, sl.y)
			check(w.is_sidewalk(p) and not w.blocked(p, 0.3), "place %s libre sur le trottoir" % sl.id)
	var made: Array[Vehicle] = []
	var r := Rentals.new(ZONE.rentals, func(def): var v := Vehicle.new(def); made.append(v); return v)
	r.refill(made, Vector2(40, 30), true)
	var total := 0
	for st in ZONE.rentals:
		total += int(st.count)
	check(made.size() == total, "toutes les places sont remplies au départ (%d)" % made.size())
	var first: Vehicle = made[0]
	var price := r.price(first)
	check(first.kind == "rental" and price >= 1, "louer coûte %d €" % price)
	var old_id := first.id
	r.rent(first)
	check(first.kind == "extra" and first.id != old_id and r.price(first) == 0, "une fois loué, il est à nous jusqu'à ce qu'on le laisse")
	var st0: Dictionary = ZONE.rentals[0]
	r.refill(made, Vector2(st0.x, st0.y))
	check(made.size() == total, "pas de nouveau vélo sous les yeux du joueur")
	r.refill(made, Vector2(st0.x + 200, st0.y))
	check(made.size() == total + 1, "la place vide se remplit quand le joueur est loin")
	var chop := ChopShop.new(ZONE)
	check(chop.refusal(first, 0) != "", "le garagiste ne rachète pas les deux-roues")
	# Rendre un deux-roues : rangé à une place libre de sa station, il reste debout ; ailleurs, il tombe.
	var slot0: Dictionary = Rentals.slots(st0)[1]
	for o in made:
		if o.id == slot0.id:
			o.place(Vector2(st0.x + 300, st0.y), 0.0)
			o.id = "parti"
	var loose := Vehicle.new({"id": "lache", "kind": "extra", "style": st0.kind, "color": "#ffffff", "x": st0.x + 60, "y": st0.y, "heading": 0.0})
	check(r.dock(loose, made).is_empty(), "loin d'une station, rien pour le ranger (il tombera)")
	loose.place(Vector2(slot0.x + 0.6, slot0.y), 1.0)
	var docked := r.dock(loose, made)
	check(not docked.is_empty() and loose.kind == "rental" and loose.id == slot0.id and loose.pos2.distance_to(Vector2(slot0.x, slot0.y)) < 0.01,
		"posé près d'une place libre, il se range sur l'arceau et retourne à la station")
	var other := Vehicle.new({"id": "deux", "kind": "extra", "style": st0.kind, "color": "#ffffff", "x": slot0.x + 0.3, "y": slot0.y, "heading": 0.0})
	check(r.dock(other, made + [loose]).get("id", "") != slot0.id, "une place déjà prise ne se partage pas")
	other.free()
	loose.damage(6.0)
	check(loose.fallen, "un deux-roues garé que l'on percute tombe")
	loose.free()
	# Sauvegarde : le modèle est gardé.
	var saved := SaveManager.parse(JSON.stringify({"version": 9, "zone": "port", "player": {"x": 1, "y": 2, "facing": 0, "money": 5, "health": 50},
		"vehicles": [{"id": "x1", "kind": "extra", "x": 3, "y": 4, "heading": 0, "style": "trottinette"}]}))
	check(not saved.is_empty() and saved.vehicles[0].style == "trottinette", "la sauvegarde garde le modèle (trottinette)")
	for v in made:
		v.free()
	for v in [van, bike, odd]:
		v.free()


func _test_crowd() -> void:
	# Apparences variées.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var outfits := {}
	var hats := {}
	var extras := 0
	for i in 200:
		var l := Npc.random_look(rng)
		outfits[l.outfit] = true
		hats[l.hair_style] = true
		if l.has("bag") or l.has("backpack") or l.get("glasses", false):
			extras += 1
	check(outfits.size() >= 9, "%d tenues différentes chez les passants" % outfits.size())
	check(hats.size() >= 7 and extras > 40, "coiffures, chapeaux, sacs et lunettes variés")
	var model := CharacterModel.new(Npc.random_look(rng))
	model.sit = 1.0
	model.animate(0.0, 0.1)
	check(model.leg_l.rotation.z > 1.0, "assis : les jambes sont en avant")
	model.free()
	# Bancs et conversations.
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	check(npcs.seats.size() >= 8, "%d places assises sur les bancs" % npcs.seats.size())
	for st in npcs.seats:
		check(not w.blocked(st.approach, Npc.RADIUS) and not st.nodes.is_empty(), "on peut rejoindre la place en %s" % st.pos)
	var sitters := npcs.npcs.filter(func(n): return n.state == Npc.State.SIT)
	check(not sitters.is_empty(), "des habitants sont déjà assis au départ (%d)" % sitters.size())
	var s0: Npc = sitters[0]
	var seat: Dictionary = npcs.seats[s0.seat]
	check(s0.collision_mask == 0 and s0.collision_layer == Npc.LAYER and seat.taken == s0, "assis : il occupe la place et reste touchable")
	npcs.hurt(s0, 1.0, s0.pos2 + Vector2(1, 0))
	var player := Player.new()
	root.add_child(player)
	player.pos2 = Vector2(5, 5)
	npcs.update(0.05, player, [] as Array[Vehicle], false)
	check(s0.seat == -1 and seat.taken == null and s0.collision_mask != 0, "frappé, il se lève et libère le banc")
	# Deux passants qui se croisent peuvent discuter.
	var walkers := npcs.npcs.filter(func(n): return n.state == Npc.State.WALK and npcs._idler(n))
	var a: Npc = walkers[0]
	var b: Npc = walkers[1]
	b.pos2 = a.pos2 + Vector2(1.5, 0)
	for o in npcs.npcs:
		if o != a and o != b and o.state == Npc.State.WALK:
			o.state = Npc.State.IDLE
			o.timer = 99.0
	check(npcs._start_chat(a) and a.state == Npc.State.CHAT and b.chat_with == a, "deux passants s'arrêtent pour discuter")
	var ended := false
	for k in 300:
		npcs.update(0.05, player, [] as Array[Vehicle], false)
		if a.state != Npc.State.CHAT and a.chat_with == null:
			ended = true
			break
	check(ended, "puis ils reprennent leur chemin")
	player.queue_free()
	npcs.queue_free()
	await process_frame


func _test_city() -> void:
	var city := preload("res://data/city.gd")
	check(city.district_at(ZONE, _old(-40, 40)) == "Plage des Guimauves" and city.district_at(ZONE, _old(40, -40)) == "Zone Biscuit", "la Plage à l'ouest, la Zone Biscuit au nord")
	var w := ZoneWorld.new(ZONE)
	var west_ok := true
	for id in ["petitpuits", "corail"]:
		# Du début de la rue (côté Vieux-Carillon) jusqu'à 30 m dans la Plage, en suivant la rue qui la prolonge.
		var edge := _street_pt(w, id, 0.0)
		var ok := w.clear_path(_street_pt(w, id, 0.2), edge, 1.0)
		var node: String = w.net.street(id).a
		var through := false
		for j: int in w.net.at_node.get(node, []):
			var st: Dictionary = w.net.streets[j]
			if st.id == id or not StreetNet.is_road(st):
				continue
			var pts: PackedVector2Array = st.points
			var line := Array(pts)
			if st.b == node:
				line.reverse()
			var good := true
			var last: Vector2 = line[0]
			var gone := 0.0
			for q: Vector2 in line:
				if gone > 30.0:
					break
				good = good and w.clear_path(last, q, 1.0)
				gone += last.distance_to(q)
				last = q
			through = through or (good and last.x < edge.x - 15.0)
		west_ok = west_ok and ok and through
	check(west_ok, "deux rues relient le Vieux-Carillon à la Plage")
	check(w.clear_path(_old(24, 2), _old(24, -10), 1.0) and w.clear_path(_old(56, 2), _old(56, -10), 1.0), "deux rues relient le Vieux-Carillon à la Zone Biscuit")
	check(w.blocked(Vector2(312, -1.5), 0.5) and w.blocked(Vector2(-120, -241.5), 0.5) and w.blocked(Vector2(-241.5, 120), 0.5), "la ville a des bords là où il n'y a pas de quartier")
	check(w.is_sidewalk(_old(-40, 68)) and w.blocked(_old(-60, 84), 0.3) and not w.blocked(_old(-40, 84), 0.3), "la plage se parcourt à pied, la mer non, la jetée oui")
	var roads := _roads(w)
	for goal in [_street_pt(w, "prom2", 0.5), _street_pt(w, "gaufrettes1", 0.6)]:
		var r := roads.route(_street_pt(w, "ring_n", 0.5), goal)
		check(not r.is_empty() and r[-1].distance_to(goal) < 6.0, "la police roule jusqu'à %s" % city.district_at(ZONE, goal))
	var nougat: Dictionary = w.interiors.filter(func(it): return it.def.id == "nougat")[0]
	var door_node: String = w.nearest_node(nougat.door_outside).id
	check(not RoadGraph.shortest(w.nodes, door_node, "g_pier").is_empty() and not RoadGraph.shortest(w.nodes, door_node, "bnm_mid").is_empty(), "à pied : de Chez Nougat à la jetée de la plage et au Terrier")
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var lapins := npcs.npcs.filter(func(n): return n.has_meta("gang") and n.get_meta("gang") == "lapins")
	check(lapins.size() == 5, "%d Lapins dans la Zone Biscuit" % lapins.size())
	check(lapins.all(func(n): return city.district_at(ZONE, n.pos2) == "Zone Biscuit"), "les Lapins commencent chez eux")
	check(w.terrain.height(_old(8, -58)) > 3.0 and w.terrain.height(_old(-42, 8)) > 3.0, "la butte des barres et la colline des villas sont en hauteur")
	for dn in ["Zone Biscuit", "Plage des Guimauves"]:
		var gen: Array = ZONE.buildings.filter(func(b): return b.get("generated", false) and city.district_at(ZONE, Vector2(b.cx, b.cy)) == dn)
		check(gen.size() > 15, "%s : %d maisons générées le long des rues" % [dn, gen.size()])
	var names: Array = w.interiors.map(func(it): return it.def.name)
	check(names.has("Glacier Chamallow") and names.has("L'Épicerie Sablée"), "deux nouveaux commerces : le glacier et l'épicerie de nuit")
	npcs.queue_free()
	await process_frame


func _test_pralines() -> void:
	var city := preload("res://data/city.gd")
	var R = preload("res://data/rules.gd")
	var w := ZoneWorld.new(ZONE)
	check(city.district_at(ZONE, Vector2(-40, -40)) == "Hauts-Pralines", "les Hauts-Pralines au nord-ouest")
	var top := w.terrain.height(Vector2(-42, -42))
	check(top > w.terrain.height(Vector2(34, 42)) and top > w.terrain.height(Vector2(8, -58)), "la mairie est sur le point le plus haut de la ville (%.1f m)" % top)
	var roads := _roads(w)
	for goal in [_street_pt(w, "esp_ne", 0.5), _street_pt(w, "vigie", 0.5)]:
		var r := roads.route(_street_pt(w, "ring_n", 0.5), goal)
		check(not r.is_empty() and r[-1].distance_to(goal) < 6.0, "la route monte jusqu'aux Hauts-Pralines")
	var perle: Dictionary = w.interiors.filter(func(i): return i.def.id == "perle")[0]
	var door_node: String = w.nearest_node(perle.door_outside).id
	var nougat: Dictionary = w.interiors.filter(func(i): return i.def.id == "nougat")[0]
	check(not RoadGraph.shortest(w.nodes, w.nearest_node(nougat.door_outside).id, door_node).is_empty(), "à pied : de Chez Nougat à la bijouterie")
	# Le braquage de la bijouterie : gros butin, alarme rapide, 3 étoiles, vigiles.
	var rob := Robbery.new()
	var keeper := Npc.new(1, Vector2(perle.def.keeper.x, perle.def.keeper.y), "", "Monsieur Fondant")
	var player := Player.new()
	player.give_weapon("knife")
	player.weapon = "knife"
	rob.start(perle, keeper)
	var cash := 0
	var alarm := {}
	var alarm_at := -1.0
	var done := false
	var t := 0.0
	while t < 12.0 and not done:
		t += 0.1
		for e in rob.update(0.1, player, perle):
			match e.kind:
				"cash": cash += e.amount
				"alarm":
					alarm = e
					alarm_at = t
				"done": done = true
	check(done and cash >= 400 and cash <= 700, "la bijouterie rapporte gros (%d €)" % cash)
	check(absf(alarm_at - 2.0) < 0.15 and alarm.get("crime") == "robbery_big" and alarm.get("guards") == "vigiles", "l'alarme sonne vite (%.1f s) et prévient les vigiles" % alarm_at)
	var steps: Array = R.WANTED_STEPS
	check(R.CRIMES.robbery_big.points >= steps[2] and R.CRIMES.robbery_big.points < steps[3], "un braquage de bijouterie vaut 3 étoiles")
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var guards := npcs.npcs.filter(func(n): return n.has_meta("gang") and n.get_meta("gang") == "vigiles")
	check(guards.size() == 4 and guards.all(func(n): return city.district_at(ZONE, n.pos2) == "Hauts-Pralines"), "%d vigiles dans les Hauts-Pralines" % guards.size())
	var near := keeper.pos2
	for g in guards:
		g.pos2 = near + Vector2(randf_range(-10, 10), randf_range(4, 12))
	check(npcs.gang_alert("vigiles", near, near) == 4 and guards.all(func(n): return n.state == Npc.State.FIGHT), "à l'alarme, les vigiles accourent")
	npcs.queue_free()
	keeper.free()
	player.free()
	await process_frame


## Végétation modelée dans Blender : chaque famille utilisée par le décor existe dans plants.glb.
func _test_plants() -> void:
	for fam in ["tree_plane", "tree_pine", "tree_olive", "tree_cypress", "palm", "bush", "tuft", "flowers"]:
		check(not PlantKit.variants(fam).is_empty(), "plantes : la famille %s existe" % fam)
	for one in ["hedge_0", "planter_0", "bush_flower_0", "bush_flower_1", "tuft_dry_0"]:
		check(PlantKit.has(one), "plantes : le modèle %s existe" % one)
	var kit := MeshKit.new()
	PlantKit.place(kit, "tree_plane_0", Vector3.ZERO)
	var arrays := kit.build().surface_get_arrays(0)
	var top := 0.0
	var green := 0
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		top = maxf(top, arrays[Mesh.ARRAY_VERTEX][i].y)
		var c: Color = arrays[Mesh.ARRAY_COLOR][i]
		if c.g > c.r and c.g > c.b:
			green += 1
	check(top > 4.0 and top < 9.0, "plantes : un platane mesure entre 4 et 9 m (%.1f m)" % top)
	check(green > 100, "plantes : le feuillage a ses couleurs (sommets verts : %d)" % green)


## Le sol des rues : chaque case est partagée entre les surfaces sans trou ni chevauchement.
func _test_clean_ground() -> void:
	var world := ZoneWorld.new(load("res://data/city.gd").MAP)
	var city := CityBuilder.new(world)
	var bad := 0
	var tested := 0
	var roads := 0
	# Des cases le long des rues (là où tout se croise) : aires des morceaux = aire de la case.
	for st: Dictionary in world.net.streets.slice(0, 40):
		var pts: PackedVector2Array = st.points
		for k in range(0, pts.size(), 7):
			var cell := Rect2(Vector2(floorf(pts[k].x), floorf(pts[k].y)), Vector2.ONE)
			city.kit = MeshKit.new()
			city._cell(cell)
			if city.kit.is_empty():
				bad += 1
				continue
			var arrays := city.kit.build().surface_get_arrays(0)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var area := 0.0
			for t in range(0, v.size(), 3):
				# Seulement les morceaux couchés (les bordures debout n'ont pas d'aire au sol).
				var a := Vector2(v[t].x, v[t].z)
				var b := Vector2(v[t + 1].x, v[t + 1].z)
				var c := Vector2(v[t + 2].x, v[t + 2].z)
				area += absf((b - a).cross(c - a)) / 2.0
				if int(uv[t].x) == MeshKit.PATTERN.asphalt:
					roads += 1
			tested += 1
			if absf(area - 1.0) > 0.02:
				bad += 1
	check(tested > 50, "sol : %d cases vérifiées le long des rues" % tested)
	check(bad == 0, "sol : aucune case avec trou ou chevauchement (%d en défaut)" % bad)
	check(roads > 0, "sol : la chaussée est dessinée")
	var c0: Vector2 = world.net.streets[0].points[world.net.streets[0].points.size() / 2]
	var under := city.layer_at(c0)
	check(not under.is_empty() and under.layer == "road", "sol : le milieu d'une rue est de la chaussée")


## Les façades : éléments du kit Blender présents, mur mitoyen aveugle, étages réguliers.
func _test_figurines() -> void:
	const RIG := preload("res://assets/models/vehicles_rig.gd")
	const CARS := preload("res://data/vehicles.gd")
	for style: String in CARS.STYLES:
		var one := VehicleModel.model_of(style)
		check(PlantKit.has(one) and RIG.RIG.has(one), "véhicules : le modèle %s et ses charnières existent" % one)
		var rig: Dictionary = RIG.RIG.get(one, {})
		check(PlantKit.has("wheel_" + String(rig.get("wheel", ""))), "véhicules : %s a ses roues" % style)
		for i in rig.get("doors", []).size():
			check(PlantKit.has("%s_door_%d" % [one, i]), "véhicules : %s a sa portière %d" % [style, i])
		var v := VehicleModel.new(Color.RED, style)
		v.set_driver(Player.LOOK)
		check(v._driver != null and v.wheels.size() == (2 if CARS.spec(style).get("two_wheels", false) else 4), "véhicules : %s se monte, conducteur compris" % style)
		v.free()
	# Le bus : on y monte tout du long, et il ne se gare pas sur une place de voiture.
	var coach := Vehicle.new({"id": "tb", "style": "bus", "color": "#2f8f8c", "x": 0, "y": 0, "heading": 0})
	check(coach.reach(Vector2(2.2, 1.8)) < 2.6 and coach.reach(Vector2(0, 1.8)) < 2.6 and coach.reach(Vector2(8, 0)) > 2.6, "bus : on monte à hauteur de la portière")
	coach.free()
	check(not ParkedCars.MIX.has("bus"), "pas de bus sur les places de stationnement")
	for one in ["police_bar", "taxi_sign", "crank_velo"]:
		check(PlantKit.has(one), "véhicules : le modèle %s existe" % one)
	for one in ["phone_0", "umbrella_0", "mask_balaclava", "mask_bandana", "mask_carnival"]:
		check(PlantKit.has(one), "personnages : le modèle %s existe" % one)
	# Toutes les pièces demandées par une apparence existent (visage, coiffure, tenue, accessoires).
	var asked := {}
	var looks: Array = Npc.LOOKS.NAMED.values() + [Player.LOOK]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 150:
		looks.append(Npc.random_look(rng))
	const WEAR := preload("res://data/clothes.gd")
	for s: Dictionary in WEAR.SECTIONS:
		for m in s.models.size():
			looks.append(WEAR.apply(Player.LOOK, s.id, m, 0))
	for l: Dictionary in looks:
		var who := CharacterModel.new(l)
		for n: String in who.pieces:
			asked[n] = true
		who.free()
	var lost := asked.keys().filter(func(n): return not PlantKit.has(n))
	check(asked.size() > 90 and lost.is_empty(), "personnages : %d pièces utilisées, manquantes : %s" % [asked.size(), lost])
	# Les personnages nommés de la carte ont chacun leur apparence.
	for who: String in ["Gégé", "Basile", "Gaston", "Monsieur Nougat", "La Fouine", "Brigadière Mistral"]:
		check(Npc.LOOKS.NAMED.has(who), "personnages : %s a son apparence" % who)
	for one in ["lamp_0", "bench_0", "fountain_0", "bollard_0", "boat_0", "parasol_0", "shelf_0", "fridge_0", "counter_0",
			"register_0", "rack_0"]:
		check(PlantKit.has(one), "mobilier : le modèle %s existe" % one)
	# Chaque arme achetable a son modèle en main.
	for id: String in preload("res://data/weapons.gd").ORDER:
		if id != "fists":
			check(PlantKit.has("weapon_" + id), "armes : %s a un modèle" % id)


## Taille réelle : la ville préparée à l'avance est à jour, le décor se construit par carreaux.
func _test_real_scale() -> void:
	var CITY = preload("res://data/city.gd")
	var baked: Dictionary = CITY.load_baked()
	check(not baked.is_empty() and baked.get("key", "") == CITY.source_key(CITY.build(false)),
		"la ville préparée (data/generated/city.bin) est à jour : sinon lancer tools/bake_city.gd")
	check(ZONE.width > 450.0 and ZONE.height > 300.0, "la ville fait plusieurs centaines de mètres (%d × %d m)" % [ZONE.width, ZONE.height])
	var berline: Dictionary = preload("res://data/vehicles.gd").spec("berline")
	check(berline.length > 4.3 and berline.length < 5.0, "une berline mesure entre 4,3 et 5 m")
	check(CharacterModel.SCALE > 1.6 and CharacterModel.SCALE < 1.9, "un personnage mesure environ 1,75 m")
	var w := ZoneWorld.new(ZONE)
	var wb := WorldBuilder.new(w)
	var root := wb.build()
	var spawn := Vector2(ZONE.spawn.x, ZONE.spawn.y)
	wb.build_around(spawn)
	check(wb.detailed_count() >= 1, "le décor détaillé est construit autour du départ (%d carreaux)" % wb.detailed_count())
	var far_count := 0
	for c in root.get_children():
		if c.name.begins_with("Loin_"):
			far_count += 1
	check(far_count > 20, "toute la ville a sa maquette simplifiée (%d carreaux)" % far_count)
	# Un pas de construction reste court ; loin du départ, le détail est libéré.
	var worst := 0
	for i in 40:
		var t0 := Time.get_ticks_usec()
		wb.update(spawn, 4000)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
	check(worst < 60000, "construire le décor ne bloque pas le jeu (%.0f ms au pire)" % (worst / 1000.0))
	var away := spawn + Vector2(0, -300) if spawn.y > 0 else spawn + Vector2(0, 300)
	wb.update(away, 0)
	var near_start := false
	for key: Vector2i in wb._tiles:
		var t: Dictionary = wb._tiles[key]
		if t.node != null and not is_same(t, wb._current) and WorldBuilder._rect_distance(t.rect, spawn) < 10.0:
			near_start = true
	check(not near_start, "loin du départ, son décor détaillé est libéré")
	root.free()


func _test_facades() -> void:
	for one in ["window_0", "window_1", "shutters_0", "door_0", "door_1", "balcony_0", "chimney_0", "flowerbox_0"]:
		check(PlantKit.has(one), "façades : le modèle %s existe" % one)
	var st := WorldBuilder.storeys({"height": 10.0, "generated": true})
	check(st[0] == 2 and is_equal_approx(st[1], 0.15 + 3.4 + 6.0 + 0.3), "façades : une maison de 10 m a un rez-de-chaussée et deux étages")
	# Deux maisons collées : pas de fenêtre sur le mur entre les deux.
	var zone: Dictionary = ZONE.duplicate(true)
	zone.buildings = [
		{"id": "a", "x": 5, "y": 5, "w": 8, "h": 8, "height": 7, "color": "#e0d0b0", "roof": "flat", "roof_color": "#777777", "door": "s"},
		{"id": "b", "x": 13.3, "y": 5, "w": 8, "h": 8, "height": 7, "color": "#e0d0b0", "roof": "flat", "roof_color": "#777777", "door": "s"}]
	var wb := WorldBuilder.new(ZoneWorld.new(zone))
	wb._bc = Vector2(9, 9)
	check(wb._blind(Vector2(14.0, 9)), "façades : le mur collé à la maison voisine est aveugle")
	check(not wb._blind(Vector2(9, 14.0)), "façades : le mur sur la rue garde ses fenêtres")


## Feux tricolores, stationnement, commerces de rez-de-chaussée, voitures garées.
func _test_street_life() -> void:
	var w := ZoneWorld.new(ZONE)
	var sig := w.signals
	check(sig.signals.size() >= 8, "des feux tricolores aux grands carrefours (%d)" % sig.signals.size())
	var both_green := false
	var cycles_ok := true
	for i in sig.signals.size():
		var groups := {}
		for arm in sig.signals[i].arms:
			groups[int(arm.group)] = true
		cycles_ok = cycles_ok and groups.size() == 2
		for k in 80:
			sig.time = k * 0.5
			if sig.light(i, 0) != TrafficSignals.Light.RED and sig.light(i, 1) != TrafficSignals.Light.RED:
				both_green = true
	check(cycles_ok, "chaque carrefour à feux a deux groupes d'arrivées")
	check(not both_green, "jamais deux axes au vert (ou à l'orange) en même temps")
	sig.time = 0.0
	var seen := {}
	for k in 40:
		sig.time = k
		seen[sig.light(0, 0)] = true
	check(seen.size() == 3, "un feu passe au vert, à l'orange et au rouge")
	var lanes := TrafficLanes.new(ZONE.traffic, w.crossings)
	var stops := sig.stops_on(lanes)
	var count := 0
	for li in stops:
		count += li.size()
	check(count >= sig.signals.size(), "les voies ont leurs lignes d'arrêt aux feux (%d)" % count)
	# Places de stationnement : libres, hors des voies de circulation, au bord de la chaussée.
	var slots: Array = ZONE.get("parking", [])
	check(slots.size() > 100, "des places de stationnement le long des rues (%d)" % slots.size())
	var free_ok := true
	var lane_ok := true
	for sl in slots:
		var p := Vector2(sl[0], sl[1])
		if w.blocked(p, 0.9):
			free_ok = false
		for li in lanes.lanes.size():
			var q := lanes.project(li, p)
			if not q.is_empty() and absf(q.lat) < 1.9 and lanes.point_at(li, q.s).distance_to(p) < 1.9:
				lane_ok = false
	check(free_ok, "les places de stationnement sont libres (ni mur ni objet)")
	check(lane_ok, "aucune place sur une voie de circulation")
	# Commerces et mobilier.
	var shops := 0
	var known := true
	for b in ZONE.buildings:
		if b.has("shop"):
			shops += 1
			known = known and preload("res://data/storefronts.gd").KINDS.has(b.shop.kind)
	check(shops > 50 and known, "des commerces au rez-de-chaussée des maisons (%d)" % shops)
	var types := {}
	for p in ZONE.props:
		types[p.type] = types.get(p.type, 0) + 1
	check(types.get("traffic_light", 0) >= sig.signals.size() * 2 and types.get("bin", 0) > 30 and types.get("sign", 0) > 10 and types.get("cafe_table", 0) >= 15,
		"feux, poubelles, panneaux et terrasses dans les rues (%s, %d feux)" % [types, sig.signals.size()])
	# Voitures garées : près du joueur seulement, la place reste vide quand on en prend une.
	var vehicles: Array[Vehicle] = []
	var scene := Node3D.new()
	root.add_child(scene)
	var spawn := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		vehicles.append(v)
		scene.add_child(v)
		return v
	var remove := func(v: Vehicle) -> void:
		vehicles.erase(v)
		v.queue_free()
	var parked := ParkedCars.new(slots, spawn, remove)
	var here := Vector2(slots[0][0], slots[0][1])
	parked.update(0.0, here, vehicles, true)
	var near_ok := parked.cars.size() > 0 and parked.cars.size() <= ParkedCars.MAX_CARS
	for v in vehicles:
		near_ok = near_ok and v.pos2.distance_to(here) < ParkedCars.NEAR and v.kind == "parked"
	check(near_ok, "des voitures garées autour du joueur (%d)" % parked.cars.size())
	var taken: Vehicle = vehicles[0]
	parked.release(taken)
	check(taken.kind == "extra" and parked.emptied.size() == 1, "une voiture garée prise devient une voiture ordinaire")
	parked.update(0.0, here + Vector2(5000, 0), vehicles, true)
	await process_frame
	check(parked.cars.is_empty() and vehicles.size() == 1, "loin, les voitures garées disparaissent (sauf celle qu'on a prise)")
	scene.queue_free()


## Étape 15 : commissariat (réveil, consigne) et magasin de vêtements.
func _test_station_and_clothes() -> void:
	var w := ZoneWorld.new(ZONE)
	var st: Dictionary = ZONE.police_station
	var com: Dictionary = {}
	for it: Dictionary in w.interiors:
		if it.def.id == "commissariat":
			com = it
	check(not com.is_empty() and com.def.get("shop", "") == "impound", "le commissariat est visitable, avec sa consigne")
	check(not com.is_empty() and com.inner.has_point(Vector2(st.x, st.y)) and not w.blocked(Vector2(st.x, st.y), Player.RADIUS),
		"on se réveille dans le hall du commissariat, sur un endroit libre")
	var bob: Dictionary = {}
	for it: Dictionary in w.interiors:
		if it.def.get("shop", "") == "clothes":
			bob = it
	check(not bob.is_empty(), "un magasin de vêtements dans la ville")
	# Vêtements : chaque article s'applique et se relit.
	const CLOTHES := preload("res://data/clothes.gd")
	var ok := true
	for s: Dictionary in CLOTHES.SECTIONS:
		for m in s.models.size():
			for c in maxi(1, s.colors.size()):
				if s.models[m][0] == "" and c > 0:
					continue
				var look := CLOTHES.apply(Player.LOOK, s.id, m, c)
				var cur: Array = CLOTHES.current(look, s.id)
				if cur[0] != m or (s.models[m][0] != "" and not s.colors.is_empty() and cur[1] != c):
					ok = false
					print("    article mal relu : %s %d %d → %s" % [s.id, m, c, cur])
	check(ok, "chaque vêtement s'essaie et se relit")
	var bare := CLOTHES.apply(CLOTHES.apply(Player.LOOK, "hat", 3, 0), "hat", 0, 0)
	check(bare.hair_style == Player.LOOK.hair_base, "ôter le chapeau rend la coiffure")
	# Sauvegarde : tenue et consigne relues, valeurs inconnues écartées.
	var save := SaveManager.new("user://test_save15.json")
	var look := CLOTHES.apply(CLOTHES.apply(Player.LOOK, "top", 2, 3), "bag", 1, 2)
	look["bizarre"] = "#000000"
	save.write({"zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1.0, "y": 2.0, "facing": 0.0, "look": look},
		"impound": {"weapons": ["pistol", "fists", "inconnue"], "ammo": {"pistol": 12}, "time": 99999.0}})
	var back := save.load_game()
	check(back.player.look.outfit == "coat" and back.player.look.has("backpack") and not back.player.look.has("bizarre"), "relit la tenue du joueur")
	check(back.impound.weapons == ["pistol"] and back.impound.ammo.pistol == 12 and back.impound.time <= preload("res://data/rules.gd").IMPOUND_TIME,
		"relit la consigne (armes connues, délai borné)")
	save.clear()
	var old := SaveManager.parse(JSON.stringify({"version": 9, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}}))
	check(not old.is_empty() and old.player.look.outfit == Player.LOOK.outfit and old.player.look.beard == "stubble" and old.impound.is_empty(), "partie d'avant : tenue de départ, consigne vide")
	# Étape 20 : qui portait la tenue de départ d'avant reçoit la nouvelle ; une tenue achetée est gardée.
	var was := {"skin": "#f6c8a4", "shirt": "#5ec4b6", "pants": "#4b5a86", "hair": "#5a3a2a", "hair_style": "short", "hair_base": "short", "scale": 1.0, "backpack": "#ff8f7a"}
	check(SaveManager._look(was) == Player.LOOK, "ancienne tenue de départ → nouvelle")
	# Étape 21 : pareil pour la tenue de l'étape 20 ; une tenue achetée depuis garde ses habits, avec le nouveau visage.
	var was20 := {"skin": "#f0bd94", "shirt": "#5ec4b6", "pants": "#4668a6", "hair": "#7a4527", "hair_style": "short", "hair_base": "short", "backpack": "#f0805c",
		"outfit": "jacket", "coat": "#2fae9f", "under": "#f3ead8", "under_pattern": "stripe", "shoes": "#d2473a", "legs": "cuff", "footwear": "sneaker", "iris": "#6b8f3a"}
	var same := SaveManager._look(was20)
	check(same.head == "h" and same.beard == "stubble" and same.skin == Player.LOOK.skin and same.coat == Player.LOOK.coat and same.outfit == "jacket" and same.under_pattern == "stripe", "tenue de l'étape 20 → même tenue, visage d'adulte")
	check(SaveManager._look({"outfit": "tank", "shirt": "#e4ded0", "pants": "#33466a", "hair_style": "short", "hair_base": "short", "shoes": "#6a4a32", "skin": "#dba47c"}) == Player.LOOK, "premier héros de l'étape 21 → le nouveau")
	was20.outfit = "suit"
	var suited := SaveManager._look(was20)
	check(suited.outfit == "suit" and suited.head == "h" and suited.skin == Player.LOOK.skin and not suited.has("backpack"), "tenue achetée à l'étape 20 → gardée, nouveau visage, sans le sac à dos de départ")
	var kept := was.duplicate()
	kept.merge({"outfit": "suit", "shirt": "#2e2f35", "tie": "#8a2f3a", "glasses": true}, true)
	var worn := SaveManager._look(kept)
	check(worn.outfit == "suit" and worn.glasses == true and not worn.has("coat") and not worn.has("legs"), "ancienne tenue achetée → gardée")
	var fresh := CLOTHES.apply(CLOTHES.apply(CLOTHES.apply(CLOTHES.apply(Player.LOOK, "top", 8, 2), "shoes", 2, 1), "hat", 1, 3), "glasses", 3, 0)
	var again := SaveManager._look(JSON.parse_string(JSON.stringify(fresh)))
	for s: Dictionary in CLOTHES.SECTIONS:
		check(CLOTHES.current(again, s.id) == CLOTHES.current(fresh, s.id), "nouveaux vêtements relus : " + s.name)
	check(ShopMenu.reclaim_price("pistol") == roundi(400 * 0.3), "racheter une arme coûte 30 % de son prix")


## Étape 23 : coiffeur, choix du visage, se changer n'importe où.
func _test_salon_and_face() -> void:
	const SALON := preload("res://data/salon.gd")
	const CLOTHES := preload("res://data/clothes.gd")
	check(not Player.LOOK.has("backpack"), "le héros part sans sac à dos")
	var w := ZoneWorld.new(ZONE)
	var it: Dictionary = {}
	for i: Dictionary in w.interiors:
		if i.def.get("shop", "") == "salon":
			it = i
	check(not it.is_empty() and w.blocked(Vector2(it.def.furniture[3].x + 0.4, it.def.furniture[3].y + 0.5), 0.1), "un coiffeur dans la ville, avec ses fauteuils")
	# Chaque choix s'applique, se relit, survit à la sauvegarde, et sa pièce existe dans les modèles.
	var bad := []
	for s: Dictionary in SALON.HAIR_SECTIONS + SALON.FACE_SECTIONS:
		for m in s.models.size():
			var look := SALON.apply(Player.LOOK, s.id, m)
			var back := SaveManager._look(JSON.parse_string(JSON.stringify(look)), 14)
			if SALON.current(look, s.id)[0] != m or SALON.current(back, s.id)[0] != m:
				bad.append("%s %s" % [s.id, s.models[m][0]])
	for h: String in SALON.ids("head"):
		for k: String in ["eyes", "brows", "mouth", "beard"]:
			for id: String in SALON.ids(k):
				if id != "" and not PlantKit.has("%s_%s_%s" % [k, id, h]):
					bad.append("pièce %s_%s_%s" % [k, id, h])
	for id: String in SALON.ids("hair"):
		if not PlantKit.has("hair_" + String(CharacterModel.HAIR_ALIAS.get(id, id))):
			bad.append("coupe " + id)
	check(bad.is_empty(), "visages et coupes : tout s'applique, se sauvegarde et existe %s" % str(bad))
	# Sous un chapeau : la coupe change, le chapeau reste.
	var hatted := SALON.apply(CLOTHES.apply(Player.LOOK, "hat", 1, 3), "hair", SALON.ids("hair").find("long"))
	check(hatted.hair_style == "cap" and hatted.hair_base == "long" and hatted.hat_hair == "long" and SALON.bareheaded(hatted).hair_style == "long", "coiffeur : le chapeau est rendu en sortant")
	check(CLOTHES.apply(hatted, "hat", 0, 0).hair_style == "long", "tête nue : la nouvelle coupe")
	# Le menu : payant chez le coiffeur, gratuit pour le visage et la garde-robe.
	var player := Player.new()
	root.add_child(player)
	player.money = 40
	player.keep_worn()
	check(player.wardrobe.has(["top", 6, 12]) and player.wardrobe.has(["pants", 1, 8]) and player.wardrobe.has(["shoes", 0, 6]), "la tenue de départ est dans la garde-robe")
	var menu := ClothesMenu.new()
	root.add_child(menu)
	await process_frame
	menu.open_salon("Salon", player)
	menu._step("hair", 1)
	check(menu.result().hair_base == "short" and menu.trial().hair_base == "buzz", "coupe essayée, pas encore payée")
	menu._buy("hair")
	check(menu.result().hair_base == "buzz" and menu._money == 25, "coupe payée")
	menu._step("dye", 1)
	menu._buy("dye")
	check(menu._money == 25 and menu.result().hair == Player.LOOK.hair, "pas assez d'argent : pas de couleur")
	menu.close()
	menu.open_face(player)
	menu._step("head", 1)
	check(menu.result().head == "a" and menu.face_mode and not menu._pick.has("hair"), "le visage se change sans payer ; la coupe reste au coiffeur")
	menu.close()
	menu.open_face(player, true)
	menu._shuffle()
	check(menu._pick.has("hair") and menu._pick.has("beard"), "nouvelle partie : cheveux et barbe au choix aussi")
	menu.close()
	menu.open("Ta tenue", player, player.wardrobe)
	for i in menu.choices("top").size():
		menu._step("top", 1)
	check(str(menu.result()) == str(player.look), "faire le tour de ses vêtements rend la même tenue")
	menu._step("top", 1)
	check(menu.result().outfit != "jacket" and menu.result().legs == "cuff", "un autre haut, même pantalon")
	menu.queue_free()
	player.queue_free()
	# Costume : son pantalon assorti n'est pas un article gagné.
	check(CLOTHES.worn(CLOTHES.apply(Player.LOOK, "top", 4, 4), "pants").is_empty(), "le pantalon du costume ne compte pas à part")
	# Sauvegarde : anciennes parties.
	var old := SaveManager.parse(JSON.stringify({"version": 13, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0, "look": Player.LOOK.merged({"backpack": "#f0805c"}), "wardrobe": [["hat", 2, 1]]}}))
	check(not old.player.look.has("backpack") and old.player.wardrobe.has(["hat", 2, 1]) and old.player.wardrobe.has(["top", 0, 0]), "partie d'avant : sac de départ retiré, quelques vêtements offerts")
	var bought := SaveManager._look(Player.LOOK.merged({"backpack": "#2e2f35"}), 13)
	check(bought.has("backpack"), "un sac acheté reste")
	var shaved := SaveManager._look(SALON.apply(Player.LOOK, "beard", 0), 14)
	check(not shaved.has("beard"), "rasé, il le reste")


## Manettes : famille reconnue, noms des boutons, « A » à droite chez Nintendo.
func _test_gamepads() -> void:
	check(Controls.family_of("DualSense Wireless Controller") == "playstation" and Controls.family_of("PS4 Controller") == "playstation",
		"manette PlayStation reconnue à son nom")
	check(Controls.family_of("Nintendo Switch 2 Pro Controller") == "nintendo" and Controls.family_of("Pro Controller") == "nintendo",
		"manette Switch reconnue à son nom")
	check(Controls.family_of("Manette", 0x054c) == "playstation" and Controls.family_of("Manette", 0x057e) == "nintendo"
		and Controls.family_of("Xbox Wireless Controller") == "xbox", "manette reconnue à son fabricant, Xbox par défaut")
	var button := func(action: String) -> int:
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton:
				return e.button_index
		return -1
	Controls.setup("nintendo")
	check(button.call("action") == JOY_BUTTON_B and button.call("ui_accept") == JOY_BUTTON_B and button.call("ui_cancel") == JOY_BUTTON_A
		and Controls.pad("action") == "A", "Switch : action et validation sur « A » (à droite), retour sur « B »")
	Controls.setup("playstation")
	check(button.call("action") == JOY_BUTTON_A and button.call("ui_cancel") == JOY_BUTTON_B and Controls.pad("action") == "Croix",
		"PlayStation : action sur Croix, retour sur Rond")
	Controls.setup()


func _test_car_damage() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var make := func(style: String) -> Vehicle:
		var v := Vehicle.new({"id": "dmg", "style": style, "x": 10, "y": 10, "heading": 0, "color": "#ffffff"})
		scene.add_child(v)
		return v
	var go := func(v: Vehicle, frames: int, c: Dictionary) -> void:
		for i in frames:
			await physics_frame
			v.drive(1.0 / 60, c)
	# Portière laissée ouverte : elle reste ouverte à l'arrêt, se referme quand on accélère.
	var v: Vehicle = make.call("berline")
	v.open_door(0)
	await go.call(v, 90, {})
	check(v.doors[0].angle > 1.0, "portière laissée ouverte : elle reste ouverte (%.2f rad)" % v.doors[0].angle)
	await go.call(v, 120, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(v.doors[0].angle < 0.2, "on démarre : la portière claque (%.2f rad)" % v.doors[0].angle)
	# Ouvrir pour monter, puis refermer derrière soi
	v.open_door(1, true)
	await go.call(v, 120, {})
	check(v.doors[1].angle == 0.0, "portière ouverte puis refermée en montant")
	# Choc à l'avant : phares cassés, pare-chocs qui pend puis tombe, capot qui se soulève
	var f: Vehicle = make.call("citadine")
	f.damage(14.0, f.pos2 + Vector2(3, 0))
	check(f.lights_broken.front and not f.lights_broken.rear, "choc à l'avant : phares avant cassés, pas les feux arrière")
	check(f.dents.size() == 1 and f.dents[0].at.x > 1.5, "un enfoncement à l'avant")
	check(f.bumpers[0] > 0.0 and f.hood > 0.0, "pare-chocs qui pend, capot soulevé")
	for k in 3:
		f.damage(14.0, f.pos2 + Vector2(3, 0))
	check(f.bumper_lost[0] and f.detached.has("bumper_0"), "à force, le pare-chocs avant tombe")
	# Choc sur le côté gauche : la portière gauche finit arrachée, la droite tient
	var s: Vehicle = make.call("citadine")
	for k in 3:
		s.damage(14.0, s.pos2 + Vector2(0, -2))
	check(s.doors[0].lost and not s.doors[1].lost, "choc à gauche : portière gauche arrachée, la droite tient")
	# Balle dans une roue : pneu crevé, la voiture tire de ce côté
	var t: Vehicle = make.call("berline")
	seed(3)
	for k in 6:
		t.shot(5.0, t.pos2 + Vector2(t.spec.length * 0.31, -t.spec.width / 2.0))
	check(t.flat[0] and not t.flat[1], "balles dans la roue avant gauche : pneu crevé")
	t.place(Vector2(10, 40), 0.0)
	await go.call(t, 120, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(t.heading < -0.05, "pneu gauche crevé : la voiture tire à gauche (%.2f rad)" % t.heading)
	check(t.glass > 0.5, "les balles fêlent les vitres")
	# Épave : elle prend feu, puis explose après quelques secondes
	var e: Vehicle = make.call("citadine")
	e.damage(40.0)
	check(e.wrecked and e.burning, "une voiture détruite prend feu")
	await go.call(e, int(Vehicle.FIRE_TIME * 60) + 10, {})
	check(e.exploded and e.burnt and not e.burning, "elle explose au bout de %d s" % Vehicle.FIRE_TIME)
	e.damage(30.0)
	check(e.dents.size() <= 8, "une carcasse brûlée ne s'abîme plus")
	# Le souffle d'une explosion abîme ce qui est autour
	var b: Vehicle = make.call("berline")
	b.place(Vector2(30, 10), 0.0)
	b.blast(Vector2(30, 13), 0.8)
	check(b.health < 30.0 and b.doors[1].lost and b.glass > 1.0, "souffle : voiture voisine soufflée (%d %%)" % b.health)
	# Un vélo ne prend pas feu
	var bk: Vehicle = make.call("velo")
	bk.damage(40.0)
	check(not bk.burning and bk.fallen, "un vélo détruit tombe, sans feu")
	scene.queue_free()


func _test_street_props() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var w := ZoneWorld.new(ZONE)
	var phys := PhysicsProps.new(w)
	scene.add_child(phys)
	var street := StreetProps.new(w, phys)
	scene.add_child(street)
	var view := StreetPropsView.new(street, w, StandardMaterial3D.new())
	scene.add_child(view)
	var kinds := {}
	for it in street.items:
		kinds[it.kind] = kinds.get(it.kind, 0) + 1
	check(kinds.get("bin", 0) > 10 and kinds.get("chair", 0) >= 2 * kinds.get("table", 0) and kinds.get("lamp", 0) > 20,
		"mobilier de rue repéré : %s" % str(kinds))
	var bin: Dictionary = street.items.filter(func(it): return it.kind == "bin")[0]
	var lamp: Dictionary = street.items.filter(func(it): return it.kind == "lamp")[0]
	var car := Vehicle.new({"id": "sp", "style": "berline", "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
	scene.add_child(car)
	# Voiture lancée sur une poubelle : elle vole, la voiture passe.
	car.place(bin.pos - Vector2(3.0, 0), 0.0)
	car.speed = 10.0
	for i in 30:
		street.before_vehicles([car], 1.0 / 60)
		car.position += Vector3(car.speed / 60.0, 0, 0)
	check(bin.state == "moving" and phys.items.size() == 1, "une voiture renverse une poubelle (corps physique)")
	var body: RigidBody3D = phys.items[0].body
	check(body.linear_velocity.x > 8.0 and body.linear_velocity.y > 1.0, "la poubelle part devant, soulevée (%.1f m/s)" % body.linear_velocity.length())
	check(car.speed > 9.0, "la voiture perd peu de vitesse (%.1f m/s)" % car.speed)
	# Réverbère : lentement, il ne bouge pas ; vite, il plie et la voiture ralentit, abîmée.
	car.place(lamp.pos - Vector2(3.0, 0), 0.0)
	car.health = Vehicle.MAX_HEALTH
	car.speed = 3.0
	for i in 40:
		street.before_vehicles([car], 1.0 / 60)
		car.position += Vector3(car.speed / 60.0, 0, 0)
	check(lamp.state == "up", "à 3 m/s, le réverbère tient")
	car.place(lamp.pos - Vector2(3.0, 0), 0.0)
	car.speed = 14.0
	for i in 20:
		street.before_vehicles([car], 1.0 / 60)
		car.position += Vector3(car.speed / 60.0, 0, 0)
	check(lamp.state == "bent" and (lamp.tilt as Basis).y.y < 0.95, "à 50 km/h, le réverbère plie")
	check(car.speed < 9.0 and car.health < Vehicle.MAX_HEALTH and car.zones.front > 0.0, "la voiture est freinée et abîmée à l'avant")
	# Explosion : les chaises s'envolent.
	var chair: Dictionary = street.items.filter(func(it): return it.kind == "chair")[0]
	street.blast(chair.pos + Vector2(1, 0), 10.0, 9.0)
	check(chair.state == "moving", "le souffle d'une explosion emporte les chaises")
	view.update(chair.pos)
	check(view.get_child_count() > 2, "mobilier affiché par modèle (%d groupes)" % view.get_child_count())
	# Loin du joueur, tout est remis en place.
	street.update(Vector2(100000, 100000))
	phys._physics_process(0.016)
	check(bin.state == "up" and chair.state == "up" and lamp.state == "up" and phys.items.is_empty(), "loin du joueur, tout est remis en place")
	scene.queue_free()


func _test_bodies_and_rolls() -> void:
	# Un corps projeté vole, tourne, retombe et finit à plat.
	var p := Player.new()
	Flight.launch(p, Vector2(8, 0), 5.0, 9.0)
	var top := 0.0
	var t := 0.0
	while Flight.step(p, 1.0 / 60) and t < 5.0:
		top = maxf(top, p.air)
		t += 1.0 / 60
	check(top > 0.4 and top < 1.0 and t > 0.4 and t < 2.0, "projeté : il vole (%.2f m de haut, %.1f s en l'air)" % [top, t])
	for i in 120:
		Flight.step(p, 1.0 / 60)
	check(p.air == 0.0 and is_zero_approx(fposmod(p.tumble + 0.001, TAU) - 0.001), "il retombe et finit à plat")
	p.free()
	# Tonneaux : un petit souffle fait pencher la voiture qui retombe sur ses roues ; un gros la couche.
	var scene := Node3D.new()
	root.add_child(scene)
	var v := Vehicle.new({"id": "roll", "style": "citadine", "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
	scene.add_child(v)
	v.push_roll(1.0, 2.0)
	var most := 0.0
	for i in 180:
		v.drive(1.0 / 60, {})
		most = maxf(most, absf(v.roll))
	check(most > 0.1 and v.roll == 0.0 and not v.overturned, "poussée un peu : elle penche (%.2f rad) et retombe sur ses roues" % most)
	v.blast(v.pos2 + Vector2(0, -2.5), 0.9)
	for i in 240:
		v.drive(1.0 / 60, {})
	check(v.overturned and v.roll > 0.0, "explosion à sa gauche : elle se couche sur la droite (%.2f rad)" % v.roll)
	check(v.zones.right > 0.0, "en retombant, elle s'abîme du côté qui touche")
	v.place(Vector2(30, 0), 0.0)
	var x0 := v.pos2.x
	for i in 60:
		v.drive(1.0 / 60, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(absf(v.pos2.x - x0) < 0.01, "couchée, elle ne roule plus")
	# Sur le toit, le moteur finit par prendre feu.
	var r := Vehicle.new({"id": "roof", "style": "berline", "x": 0, "y": 20, "heading": 0, "color": "#ffffff"})
	scene.add_child(r)
	r.push_roll(1.0, 9.0)
	for i in int((Vehicle.ROOF_FIRE + 2.0) * 60):
		r.drive(1.0 / 60, {})
	check(absf(r.roll) > 3.0, "très fort : elle finit sur le toit (%.2f rad)" % r.roll)
	check(r.burning or r.exploded, "sur le toit, le moteur prend feu au bout de %d s" % Vehicle.ROOF_FIRE)
	# Traces de pneus au freinage brusque.
	var skid := SkidMarks.new(ZoneWorld.new(ZONE))
	scene.add_child(skid)
	var b := Vehicle.new({"id": "skid", "style": "berline", "x": 0, "y": 40, "heading": 0, "color": "#ffffff"})
	scene.add_child(b)
	b.speed = 18.0
	for i in 60:
		b.drive(1.0 / 60, {"throttle": -1.0, "steer": 0.0, "handbrake": false})
		skid.update([b])
	check(skid.multimesh.visible_instance_count >= 8, "freinage brusque : traces de pneus (%d)" % skid.multimesh.visible_instance_count)
	# Suspension : la caisse plonge au freinage.
	var m := VehicleModel.new(Color.WHITE, "berline")
	scene.add_child(m)
	b.place(Vector2(0, 60), 0.0)
	b.speed = 15.0
	var dive := 0.0
	for i in 30:
		b.drive(1.0 / 60, {"throttle": -1.0, "steer": 0.0, "handbrake": false})
		m.sync(b, 1.0 / 60)
		dive = minf(dive, m.body.rotation.z)
	check(dive < -0.03, "freinage : le nez de la voiture plonge (%.3f rad)" % dive)
	scene.queue_free()


## Peut-on aller à pied de a à b dans la boutique (grille de 25 cm, portes comprises) ?
func _walkable(w: ZoneWorld, inner: Rect2, a: Vector2, b: Vector2) -> bool:
	var step := 0.25
	var cell := func(p: Vector2) -> Vector2i: return Vector2i(floori((p.x - inner.position.x) / step), floori((p.y - inner.position.y) / step))
	var goal: Vector2i = cell.call(b)
	var seen := {cell.call(a): true}
	var todo: Array[Vector2i] = [cell.call(a)]
	var area := inner.grow(1.0)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if (c - goal).length() < 3.0:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			seen[n] = true
			var p := inner.position + (Vector2(n) + Vector2(0.5, 0.5)) * step
			if area.has_point(p) and not w.blocked(p, Player.RADIUS * 0.9):
				todo.append(n)
	return false


## Étape 17 : banques et bijouteries à casser, receleur, masque, voiture repérée.
func _test_heists() -> void:
	const CITY := preload("res://data/city.gd")
	var w := ZoneWorld.new(ZONE)
	var banks := w.interiors.filter(func(it): return it.def.get("heist", {}).get("kind", "") == "bank")
	var shops := w.interiors.filter(func(it): return it.def.get("heist", {}).get("kind", "") == "jewelry")
	check(banks.size() == 5, "cinq banques (%d)" % banks.size())
	check(shops.size() == 2, "deux bijouteries à casser (%d)" % shops.size())
	var where := {}
	for b: Dictionary in banks:
		where[CITY.district_at(ZONE, (b.inner as Rect2).get_center())] = true
	check(where.size() == 5, "une banque dans chaque quartier")
	for it: Dictionary in banks + shops:
		var id: String = it.def.id
		var o := Vector2(it.def.x, it.def.y)
		var h: Dictionary = it.def.heist
		check(w.door_open(id + ":gate"), "entrée ouverte au départ : %s" % it.def.name)
		var fuse := o + Heists._v(h.fuse)
		check(not (it.inner as Rect2).has_point(fuse) and not w.blocked(fuse, Player.RADIUS), "boîtier électrique dehors, accessible : %s" % it.def.name)
		check(h.cameras.all(func(c): return (it.inner as Rect2).has_point(o + Vector2(c[0], c[1]))), "caméras dans la boutique : %s" % it.def.name)
		var inside: Vector2 = it.door_outside + ((it.inner as Rect2).get_center() - it.door_outside).normalized() * 1.6
		for f: Dictionary in it.def.furniture:
			if f.kind == "showcase":
				var r := Rect2(f.x, f.y, f.w, f.h)
				check(_walkable(w, it.inner, inside, r.get_center() + (it.inner.get_center() - r.get_center()).normalized() * 1.0),
					"on peut s'approcher de chaque vitrine : %s" % it.def.name)
	for it: Dictionary in banks:
		var id: String = it.def.id
		var o := Vector2(it.def.x, it.def.y)
		var inside: Vector2 = it.door_outside + ((it.inner as Rect2).get_center() - it.door_outside).normalized() * 1.6
		var l: Array = it.def.heist.loot[0]
		var lp := o + Vector2(l[1], l[2])
		var dp := o + Heists._v(it.def.heist.director)
		check((it.inner as Rect2).has_point(lp) and not w.blocked(lp, Player.RADIUS), "le butin du coffre est posé au sol libre : %s" % it.def.name)
		check(not _walkable(w, it.inner, inside, lp), "porte du personnel et coffre fermés : on n'atteint pas le butin (%s)" % it.def.name)
		w.set_door(id + ":staff_door", true)
		check(_walkable(w, it.inner, inside, dp + Vector2(0, 0)) or _walkable(w, it.inner, inside, dp + (it.inner.get_center() - dp).normalized()),
			"porte du personnel ouverte : on rejoint le bureau du directeur (%s)" % it.def.name)
		check(not _walkable(w, it.inner, inside, lp), "le coffre fermé bloque encore (%s)" % it.def.name)
		w.set_door(id + ":vault_door", true)
		check(_walkable(w, it.inner, inside, lp), "coffre ouvert : on atteint le butin (%s)" % it.def.name)
		w.set_door(id + ":staff_door", false)
		w.set_door(id + ":vault_door", false)

	# Logique des casses, avec des gens.
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var heists := Heists.new(w, npcs)
	var clock := {"night": false}
	heists.is_open = func(_h): return not clock.night
	var player := Player.new()
	var run := func(seconds: float, inside) -> Array:
		var all := []
		var t := 0.0
		while t < seconds:
			all.append_array(heists.update(1.0 / 30.0, player, inside))
			npcs.update(1.0 / 30.0, player, [], false)
			t += 1.0 / 30.0
		return all
	var has := func(events: Array, kind: String) -> bool: return events.any(func(e): return e.kind == kind)
	# Bijouterie la nuit : fermée à clé.
	clock.night = true
	var coq: Dictionary = heists.sites["coquillage"]
	player.pos2 = coq.it.door_outside
	run.call(0.2, null)
	check(not w.door_open("coquillage:gate"), "la nuit, l'entrée de la bijouterie est fermée à clé")
	var ctx := heists.context(player, null)
	check(not ctx.is_empty() and not ctx[2], "sans pied-de-biche, on ne force pas la porte")
	# Couper le courant, puis forcer la porte : pas d'alarme.
	player.tools = ["crowbar", "drill"]
	player.pos2 = coq.fuse
	heists.act(player, null)
	var ev: Array = run.call(RULES.FUSE_WORK + 0.2, null)
	check(coq.power_off > 0.0 and has.call(ev, "crime"), "boîtier : courant coupé (et c'est une effraction si on est vu)")
	player.pos2 = coq.it.door_outside
	heists.act(player, null)
	ev = run.call(RULES.CROWBAR_TIME + 0.2, null)
	check(w.door_open("coquillage:gate") and not coq.alarm and not has.call(ev, "alarm"), "porte forcée courant coupé : pas d'alarme")
	# Casser une vitrine : bijoux dans le sac.
	var sc: Dictionary = coq.showcases[0]
	var r: Rect2 = sc.rect
	var c: Vector2 = (coq.it.inner as Rect2).get_center()
	player.pos2 = r.get_center() + (c - r.get_center()).normalized() * 1.0
	player.facing = (r.get_center() - player.pos2).angle()
	var value: int = sc.value
	ev = heists.strike(player, coq.it, [])
	check(sc.broken and player.loot.jewels == value and has.call(ev, "loot"), "vitrine cassée : %d € de bijoux dans le sac" % value)
	check(not coq.alarm, "la nuit, courant coupé, la vitrine ne déclenche pas d'alarme")
	check(heists.cooldowns.has("coquillage"), "la bijouterie est vidée pour un moment")
	# Le courant revient avec le joueur dedans : l'alarme sonne.
	coq.power_off = 0.05
	ev = run.call(0.2, coq.it)
	check(coq.alarm and has.call(ev, "alarm"), "le courant revient pendant qu'on est dedans : alarme")
	var alarm_ev: Dictionary = ev.filter(func(e): return e.kind == "alarm")[0]
	check(not alarm_ev.face or not player.mask_on, "visage vu seulement sans masque")
	# Le joueur s'en va loin : tout est remis en ordre, mais la vitrine reste vide.
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1, null)
	check(not coq.alarm and coq.showcases.all(func(s2): return s2.broken), "loin : l'alarme s'arrête, les vitrines restent vides")
	heists.cooldowns["coquillage"] = 0.01
	run.call(0.1, null)
	check(coq.showcases.all(func(s2): return not s2.broken), "plus tard, la bijouterie a de nouveaux bijoux")

	# Banque de jour : un garde armé remarque une arme sortie.
	clock.night = false
	var bank: Dictionary = heists.sites["banque_carillon"]
	var inside_pt: Vector2 = bank.it.door_outside + ((bank.it.inner as Rect2).get_center() - bank.it.door_outside).normalized() * 1.6
	player.pos2 = inside_pt
	run.call(0.2, bank.it)
	check(bank.guards.size() == 1 and bank.director != null, "de jour : un garde et le directeur")
	var guard: Npc = bank.guards[0]
	check(guard.get_meta("heist_guard") == "banque_carillon", "le garde est celui de la banque")
	player.weapon = "pistol"
	player.pos2 = guard.pos2 + Vector2.from_angle(guard.facing) * 3.0
	ev = run.call(0.5, bank.it)
	check(bank.alarm and guard.state == Npc.State.CHASE, "arme sortie devant le garde : alarme, il attaque")
	ev = run.call(2.0, bank.it)
	check(has.call(ev, "shot"), "le garde tire")
	# Assommer un garde par derrière, sans alerte.
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1, null)
	player.pos2 = inside_pt
	player.weapon = "fists"
	run.call(0.2, bank.it)
	guard = bank.guards[0]
	check(not bank.alarm and guard.state == Npc.State.WALK, "revenu plus tard : le garde est calme")
	check(heists.takedown(guard, guard.pos2 - Vector2.from_angle(guard.facing) * 0.8) and guard.state == Npc.State.KNOCKED,
		"par derrière, d'un coup, il est assommé")
	# Masqué devant un garde : il le remarque.
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1, null)
	player.pos2 = inside_pt
	var mlook := preload("res://data/clothes.gd").apply(player.look, "mask", 1, 1)
	player.set_look(mlook)
	player.set_mask(true)
	check(player.has_mask() and player.mask_on, "le masque se met")
	run.call(0.2, bank.it)
	guard = bank.guards[0]
	player.pos2 = guard.pos2 + Vector2.from_angle(guard.facing) * 3.0
	ev = run.call(RULES.MASK_NOTICE_TIME + 0.5, bank.it)
	check(bank.alarm, "masqué dans la banque : le garde donne l'alarme")
	alarm_ev = ev.filter(func(e): return e.kind == "alarm")[0] if has.call(ev, "alarm") else {"face": true}
	check(not alarm_ev.face, "masqué (et pas filmé avant) : visage inconnu")
	# Le coffre : perceuse, coincée, débloquée, puis le butin.
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1, null)
	clock.night = true
	var vr := heists.door_rect(bank, "vault_door")
	player.pos2 = vr.get_center() + (bank.center - vr.get_center()).normalized() * 1.1
	ctx = heists.context(player, bank.it)
	check(not ctx.is_empty() and ctx[0] == "Percer", "devant le coffre, avec la perceuse : « Percer »")
	heists.act(player, bank.it)
	var jams := 0
	var t := 0.0
	while not heists.door_open(bank, "vault_door") and t < 60.0:
		run.call(0.5, bank.it)
		t += 0.5
		if not bank.drill.is_empty() and bank.drill.jammed:
			jams += 1
			heists.act(player, bank.it)
	check(heists.door_open(bank, "vault_door") and jams >= 1, "la perceuse ouvre le coffre (coincée %d fois)" % jams)
	var pile: Dictionary = bank.loot[0]
	player.pos2 = pile.pos + Vector2(0, 0.5)
	var before := player.loot_total()
	heists.act(player, bank.it)
	run.call(RULES.GRAB_TIME + 0.2, bank.it)
	check(pile.taken and player.loot_total() > before, "on prend une pile du coffre")
	# Le sac a une limite ; le grand sac en tient plus.
	player.loot = {"jewels": 0, "cash": 0, "gold": 0}
	player.tools = []
	check(player.add_loot("cash", 99999) == RULES.BAG_CAP and player.bag_room() == 0, "le sac est plein à %d €" % RULES.BAG_CAP)
	player.tools = ["big_bag"]
	check(player.bag_room() == RULES.BIG_BAG_CAP - RULES.BAG_CAP, "le grand sac en tient plus")
	player.add_loot("gold", 3000)
	check(player.burden() < 1.0, "les lingots ralentissent")
	check(ShopMenu.fence_price(player) == int(round(player.loot_total() * RULES.FENCE_SHARE)), "le receleur paie 60 %")
	check(player.drop_loot() > 0 and player.loot_total() == 0 and player.burden() == 1.0, "arrêté : le butin est perdu")
	check(npcs.npcs.any(func(n): return n.has_meta("fence")), "le receleur est dans la ville")
	var fence: Npc = npcs.npcs.filter(func(n): return n.has_meta("fence"))[0]
	check(not w.blocked(fence.pos2 + Vector2.from_angle(fence.facing) * 1.2, Player.RADIUS), "on peut approcher le receleur")

	# Police : visage reconnu, masque retiré, voiture repérée.
	var police := Police.new(w, npcs, func(_d): return null, func(_v): pass)
	police.masked = true
	police.alarm("bank_heist", Vector2.ZERO, false)
	check(police.stars == 3 and not police.identified, "braquage masqué : 3 étoiles, visage inconnu")
	var base := police.lose_time(player)
	check(police.unmasked() == 2 and police.stars == 1, "masque retiré hors de vue : deux étoiles de moins")
	police.clear()
	police.masked = false
	police.alarm("bank_heist", Vector2.ZERO)
	check(police.identified and police.lose_time(player) > base, "visage vu : reconnu, plus long à semer")
	check(police.unmasked() == 0, "reconnu : retirer le masque ne sert à rien")
	police.clear()
	check(not police.identified and police.known_car == null, "semé : on repart de zéro")
	police.free()

	# Sauvegarde v11.
	var data := {"version": 11, "zone": "port-mirabelle", "vehicles": [], "heists_wait": {"perle": 300.0},
		"player": {"x": 1, "y": 2, "facing": 0, "loot": {"jewels": 1200, "cash": 0, "gold": 2500}, "gold_piles": 1,
			"tools": ["crowbar", "bidon"], "mask_on": true, "look": mlook}}
	var parsed := SaveManager.parse(JSON.stringify(data))
	check(parsed.player.loot.jewels == 1200 and parsed.player.loot.gold == 2500 and parsed.player.gold_piles == 1, "le butin est sauvegardé")
	check(parsed.player.tools == ["crowbar"] and parsed.player.mask_on and parsed.player.look.get("mask", "") == "balaclava",
		"outils, masque et sa couleur sauvegardés")
	check(parsed.heists_wait.perle == 300.0, "les vitrines vides sont sauvegardées")
	var old := SaveManager.parse(JSON.stringify({"version": 10, "zone": "port-mirabelle", "vehicles": [], "player": {"x": 1, "y": 2, "facing": 0}}))
	check(old.player.loot.jewels == 0 and old.player.tools.is_empty() and not old.player.mask_on, "une partie v10 se relit (sac vide)")
	heists.apply_save({"perle": 300.0})
	check(heists.sites.perle.showcases.all(func(s2): return s2.broken), "au chargement, les vitrines vidées restent vides")
	player.free()
	npcs.queue_free()
	await process_frame


func _test_sounds() -> void:
	var w := ZoneWorld.new(ZONE)
	check(CityAudio.engine_of("velo") == "bike_freewheel" and CityAudio.engine_of("camionnette") == "engine_diesel"
		and CityAudio.engine_of("citadine") == "engine_car"
		and CityAudio.engine_of("foudre") == "engine_whine" and CityAudio.engine_of("bus") == "engine_diesel", "chaque véhicule a son bruit de moteur")
	var idle := CityAudio.rpm_pitch(0.0, 30.0, 0.0)
	check(idle < CityAudio.rpm_pitch(7.0, 30.0, 1.0), "le moteur monte dans les tours en accélérant")
	check(CityAudio.rpm_pitch(7.4, 30.0, 1.0) > CityAudio.rpm_pitch(7.6, 30.0, 1.0), "le régime retombe au passage de la vitesse")
	var audio := CityAudio.new(w)
	check(audio.step_file("sand", 0.0).begins_with("step_sand_") and audio.step_file("grass", 1.0).begins_with("step_grass_"), "pas dans le sable, dans l'herbe")
	var puddles := 0
	for i in 200:
		if audio.step_file("stone", 1.0).begins_with("step_puddle_"):
			puddles += 1
	check(puddles > 30 and puddles < 150, "sous la pluie, des pas dans les flaques (%d sur 200)" % puddles)
	var files: Array = []
	for k: String in CityAudio.STEP_KINDS:
		for i in 3:
			files.append("step_%s_%d" % [k, i])
	for f in ["engine_car", "engine_diesel", "engine_sport", "engine_whine", "bike_freewheel", "tire_skid", "tire_wet",
			"amb_city", "amb_port", "amb_beach", "amb_birds", "amb_industry", "amb_night", "amb_indoor", "rain", "wind",
			"thunder", "door_bell", "door_swing"]:
		files.append(f)
	check(files.all(func(f): return ResourceLoader.exists("res://assets/sounds/%s.wav" % f)), "tous les sons existent (%d)" % files.size())
	audio.free()
	# Sols : l'intérieur d'une boutique est carrelé, la ville a ses rues, ses places, son sable, son herbe.
	var shop: Dictionary = w.interiors.filter(func(i): return i.def.id == "nougat")[0]
	check(w.surface_at((shop.inner as Rect2).get_center()) == "tile", "carrelage dans la supérette")
	var kinds := {}
	var y := -280.0
	while y < 300.0:
		var x := -360.0
		while x < 360.0:
			kinds[w.surface_at(Vector2(x, y))] = true
			x += 7.0
		y += 7.0
	for k in ["asphalt", "stone", "grass", "sand", "wood"]:
		check(kinds.has(k), "on trouve du sol « %s » en ville" % k)
	check(kinds.keys().all(func(k): return k in CityAudio.STEP_KINDS), "chaque sol a ses bruits de pas")
	for d: Dictionary in ZONE.get("districts", []):
		check(CityAudio.DISTRICT_LAYERS.has(String(d.get("id", ""))), "ambiance sonore du quartier %s" % d.get("id", ""))


func _test_weather() -> void:
	var w := Weather.new(7)
	var seen := {}
	for i in 3000:
		var k := w._next()
		seen[k] = seen.get(k, 0) + 1
	check(seen.size() == 4 and seen.clear > seen.rain and seen.rain > seen.storm, "le plus souvent beau, parfois de l'orage")
	w = Weather.new(7)
	w.force("rain")
	var started := -1.0
	var clouds_then := 0.0
	var t := 0.0
	while t < 300.0 and started < 0.0:
		t += 0.5
		if w.advance(0.5) == "start_rain":
			started = t
			clouds_then = w.clouds
	check(started > 10.0 and clouds_then > 0.6, "les nuages arrivent d'abord, puis la pluie (%.0f s)" % started)
	for i in 240:
		w.advance(0.5)
	check(w.wet > 0.9, "le sol se mouille sous la pluie (%.2f)" % w.wet)
	check(w.crowd() < 0.85, "la pluie fait rentrer des passants")
	w.force("clear")
	var stopped := false
	for i in 400:
		if w.advance(0.5) == "stop_rain":
			stopped = true
	check(stopped and w.wet < 1.0, "la pluie s'arrête, le sol sèche")
	for i in 2400:
		w.advance(0.5)
	check(w.wet == 0.0 and w.rain == 0.0, "au bout d'un moment, tout est sec")
	w.force("storm", true)
	check(w.rain == 1.0 and w.wet == 1.0 and w.wind > 0.8, "orage imposé d'un coup (commande d'essai)")
	var back := Weather.new(1)
	back.apply_save(w.snapshot())
	check(back.kind == "storm" and back.rain == 1.0 and back.wet == 1.0, "la météo se sauvegarde")
	# Sauvegarde v12, et les parties d'avant.
	var base := {"zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 1, "y": 2, "facing": 0}}
	var v12 := base.duplicate(true)
	v12.version = 12
	v12.weather = w.snapshot()
	check(SaveManager.parse(JSON.stringify(v12)).weather.kind == "storm", "la sauvegarde relit la météo")
	v12.weather = {"kind": "neige", "clouds": 1, "rain": 1, "wind": 1, "wet": 1, "left": 10}
	check(SaveManager.parse(JSON.stringify(v12)).weather.is_empty(), "un temps inconnu est ignoré")
	var v11 := base.duplicate(true)
	v11.version = 11
	var old := SaveManager.parse(JSON.stringify(v11))
	check(not old.is_empty() and old.weather.is_empty(), "une partie de l'étape 17 se relit (beau temps)")
	# Freinage sur route mouillée : plus long.
	var scene := Node3D.new()
	root.add_child(scene)
	var stops := []
	for wet in [0.0, 1.0]:
		Vehicle.road_wet = wet
		var v := Vehicle.new({"id": "t", "model": "bulle", "x": 10, "y": 300 + wet * 40, "heading": 0, "color": "#ffffff"})
		scene.add_child(v)
		v.occupied = true
		v.speed = 14.0
		var from := v.pos2.x
		for i in 400:
			await physics_frame
			v.drive(1.0 / 60, {"throttle": -1.0, "steer": 0.0, "handbrake": false})
			if v.speed <= 0.05:
				break
		stops.append(v.pos2.x - from)
	Vehicle.road_wet = 0.0
	scene.queue_free()
	check(stops[1] > stops[0] * 1.15, "on freine plus long sur route mouillée (%.1f m au lieu de %.1f m)" % [stops[1], stops[0]])
	# Parapluie modelé et porté par les passants.
	var m := CharacterModel.new(Npc.random_look(RandomNumberGenerator.new()))
	root.add_child(m)
	m.set_umbrella(true, Color("#2f3a52"))
	m.animate(1.2, 0.1)
	check(m._umbrella != null and m._umbrella.visible, "un passant ouvre son parapluie")
	m.set_umbrella(false, Color.BLACK)
	check(not m._umbrella.visible, "et le referme")
	m.queue_free()


func _test_shop_life() -> void:
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var sl := npcs.shop_life
	var tellers := {}
	for it: Dictionary in w.interiors.filter(func(i): return String(i.def.id).begins_with("banque")):
		var k := npcs.keeper_of(it)
		tellers[k] = true
		check(k != null and k.pos2.distance_to(Vector2(it.def.keeper.x, it.def.keeper.y)) < 0.1, "chaque agence a son guichetier : %s" % it.def.id)
	check(tellers.size() == 5, "cinq guichetiers différents")
	for shop: Dictionary in sl.shops:
		var def: Dictionary = shop.it.def
		if String(def.get("shop", "")) == "impound":
			check(shop.path.is_empty(), "pas de clients au commissariat")
			continue
		var path: PackedVector2Array = shop.path
		check(path.size() >= 4 and not (shop.it.inner as Rect2).has_point(path[0]) and (shop.it.inner as Rect2).has_point(path[path.size() - 1]),
			"chemin du trottoir au comptoir : %s" % def.id)
		var ok := true
		for i in range(3, path.size()):
			ok = ok and sl._clear(path[i - 1], path[i], shop.keeper.pos2)
		check(ok, "le chemin évite les meubles : %s" % def.id)
		check(sl._capacity(shop) >= 2, "on peut faire la queue à deux au moins : %s" % def.id)
	# Une journée chez Nougat, le joueur sur le trottoir d'en face.
	var nougat: Dictionary = sl.shops.filter(func(s): return s.it.def.id == "nougat")[0]
	var keeper: Npc = nougat.keeper
	var home := keeper.pos2
	var outside: Vector2 = nougat.it.door_outside + ShopLife.outward(nougat.it.def) * 14.0
	var paid := 0
	var left := 0
	var queued := 0
	var strolled := 0.0
	var seen := {}
	for i in 1800:
		sl.update(0.1, outside, null)
		queued = maxi(queued, nougat.queue.size())
		strolled = maxf(strolled, keeper.pos2.distance_to(home))
		for n: Npc in nougat.queue:
			var v: Dictionary = n.get_meta("shopper")
			if v.stage == "pay" and not seen.has(n):
				seen[n] = true
				paid += 1
		for n: Npc in seen:
			if is_instance_valid(n) and not n.has_meta("shopper") and seen[n] == true:
				seen[n] = false
				left += 1
	check(paid >= 4 and left >= 3, "des clients entrent, paient et ressortent (%d payés, %d sortis)" % [paid, left])
	check(queued >= 2, "il arrive qu'on fasse la queue (%d à la fois)" % queued)
	check(strolled > 0.3 and strolled <= ShopLife.STROLL + 0.01, "le marchand va et vient derrière son comptoir (%.1f m)" % strolled)
	var walkers := npcs.npcs.filter(func(n): return n.extra and n.state == Npc.State.WALK)
	check(not walkers.is_empty() and walkers.all(func(n): return not (nougat.it.inner as Rect2).has_point(n.pos2)), "ressortis, ils repartent dans la rue")
	# Le joueur s'approche du comptoir : le marchand revient à sa place.
	for i in 30:
		sl.update(0.1, home + Vector2.from_angle(keeper.facing) * 1.6, null)
	check(keeper.pos2.distance_to(home) < 0.05, "le marchand revient servir le joueur")
	# Un braquage : les clients se sauvent en courant.
	while nougat.queue.is_empty():
		sl.update(0.1, outside, null)
	keeper.set_meta("hands_up", true)
	sl.update(0.1, outside, null)
	check(nougat.queue.all(func(n): return n.get_meta("shopper").stage == "out" and n.get_meta("shopper").run), "braquage : les clients se sauvent")
	for i in 60:
		sl.update(0.1, outside, null)
	check(nougat.queue.is_empty(), "ils sont sortis")
	keeper.remove_meta("hands_up")
	# Un client bousculé quitte la file et redevient un passant.
	while nougat.queue.is_empty():
		sl.update(0.1, outside, null)
	var c: Npc = nougat.queue[0]
	npcs._flee(c, c.pos2 + Vector2(1, 0), [])
	check(c.state == Npc.State.SHOP and c.get_meta("shopper").run, "effrayé, le client file vers la porte")
	c.state = Npc.State.KNOCKED
	sl.release(c)
	check(not nougat.queue.has(c) and c.collision_layer == Npc.LAYER, "frappé, il n'est plus client")
	# Le joueur s'éloigne : les clients s'effacent.
	for i in 3:
		sl.update(0.1, outside + Vector2(500, 0), null)
	check(sl.shoppers() == 0, "loin du joueur, plus de clients")
	npcs.queue_free()
	# Portes vitrées : elles s'ouvrent quand on approche.
	var heist_ids: Array = w.interiors.filter(func(i): return i.def.has("heist")).map(func(i): return i.def.id)
	var doors := ShopDoors.new(w, heist_ids)
	check(doors.doors.size() == w.interiors.size() - heist_ids.size(), "une porte par boutique (%d)" % doors.doors.size())
	var d: Dictionary = doors.doors.filter(func(x): return x.it.def.id == "nougat")[0]
	check(not (d.it.inner as Rect2).has_point(d.gap) and d.gap.distance_to(d.it.door_outside) < 1.5, "la porte est dans le mur de façade")
	check(ShopDoors.wanted(d.gap, [d.gap + Vector2(1.2, 0)]) == 1.0 and ShopDoors.wanted(d.gap, [d.gap + Vector2(4, 0)]) == 0.0, "elle s'ouvre quand quelqu'un approche")
	root.add_child(doors)
	doors.update(0.1, d.it.door_outside, true, [])
	check(doors.sound == "door_bell" and d.group != null, "clochette en entrant")
	for i in 20:
		doors.update(0.1, d.it.door_outside, true, [])
	check(d.open > 0.9, "la porte s'ouvre")
	for i in 40:
		doors.update(0.1, d.it.door_outside + ShopLife.outward(d.it.def) * 8.0, true, [])
	check(d.open == 0.0, "puis se referme")
	doors.queue_free()


func _test_home() -> void:
	const HOME_DATA := preload("res://data/home.gd")
	var w := ZoneWorld.new(ZONE)
	var home := Home.new(w)
	check(home.enabled() and preload("res://data/city.gd").district_at(ZONE, (home.it.inner as Rect2).get_center()).contains("Carillon"), "un studio au Vieux-Carillon")
	var it: Dictionary = home.it
	var inner: Rect2 = it.inner
	# Placé proprement : porte sur la rue, rien d'autre dessus, garage à côté sur la rue.
	check(not w.blocked(it.door_outside, Player.RADIUS), "devant la porte, on passe")
	var door := ZoneWorld.door_rect(it).get_center()
	check(w.blocked(door, 0.3) and not w.door_open(home.key()), "porte fermée à clé tant qu'il n'est pas acheté")
	var bay := home.bay()
	check(not w.blocked(bay.get_center(), 1.0) and bay.size.x > 5.5 and bay.size.y > 5.5, "place de garage libre, assez grande pour une voiture")
	check(absf(w.relief_at(bay.get_center()) - w.relief_at(it.door_outside)) < 0.4, "place de garage au niveau de la rue")
	var node := w.nearest_node(bay.get_center())
	check(not node.is_empty() and bay.get_center().distance_to(node.pos) < 16.0, "la place donne sur la rue")
	for kind in ["bed", "wardrobe", "safe", "kitchen", "sofa"]:
		check(inner.has_point(home.spot(kind)), "meuble dans le studio : %s" % kind)
	var entry: Vector2 = it.door_outside - ShopLife.outward(it.def) * 1.4
	w.set_door(home.key(), true)
	home.owned = true
	for kind in ["bed", "wardrobe", "safe"]:
		var f := home.spot(kind)
		var ok := false
		for a in 24:
			var p := f + Vector2.from_angle(a * TAU / 24.0) * 1.2
			if inner.has_point(p) and not w.blocked(p, Player.RADIUS) and home.furniture_at(p) == kind and _walkable(w, inner, entry, p):
				ok = true
				break
		check(ok, "on atteint le meuble depuis la porte : %s" % kind)
	home.owned = false
	check(home.furniture_at(home.spot("bed")) == "", "pas à soi : on ne s'en sert pas")
	w.set_door(home.key(), false)
	check(not w.blocked(home.spot("rug"), 0.3), "on marche sur le tapis")
	# Achat.
	var player := Player.new()
	player.money = 2000
	check(home.buy(player) != "" and not home.owned and player.money == 2000, "trop cher : on ne l'a pas")
	player.money = HOME_DATA.PRICE + 10
	check(home.buy(player) == "" and home.owned and player.money == 10, "acheté une fois pour toutes (%d €)" % HOME_DATA.PRICE)
	check(home.buy(player) != "" and player.money == 10, "on ne le paie pas deux fois")
	# Sommeil.
	check(is_equal_approx(Home.sleep_hours(23.0), 8.0) and is_equal_approx(Home.sleep_hours(9.0), 11.0) and is_equal_approx(Home.sleep_hours(7.2), 12.8), "on se réveille à 7 h ou à 20 h")
	check(Home.sleep_hours(6.9) > 1.0, "pas de sieste de cinq minutes")
	# Coffre-fort.
	player.give_weapon("pistol", 12)
	player.weapon = "pistol"
	player.loot = {"jewels": 500, "cash": 1000, "gold": 2400}
	player.gold_piles = 1
	check(home.store_weapon(player, "pistol") and not player.owns("pistol") and player.weapon == "fists" and home.stash.weapons.pistol == 12, "on range le pistolet et ses balles")
	check(not home.store_weapon(player, "fists"), "on garde ses poings")
	check(home.store_loot(player) == 3900 and player.loot_total() == 0 and home.stash_loot() == 3900 and player.gold_piles == 0, "on range le butin")
	player.confiscate()
	player.drop_loot()
	check(home.stash.weapons.has("pistol") and home.stash_loot() == 3900, "arrêté : ce qui est au coffre ne se perd pas")
	check(home.take_weapon(player, "pistol") and player.owns("pistol") and player.ammo.pistol == 12 and home.stash.weapons.is_empty(), "on reprend le pistolet")
	check(home.take_loot(player) == 3900 and home.stash_loot() == 0 and player.gold_piles == 1, "on reprend le butin")
	# Sauvegarde v13.
	home.store_weapon(player, "pistol")
	var back := Home.new(w)
	back.apply_save(home.snapshot())
	check(back.owned and back.stash.weapons.pistol == 12, "le studio se sauvegarde")
	var base := {"zone": "carillon", "driving": "", "player": {"x": 1, "y": 2, "facing": 0,
		"wardrobe": [["top", 1, 2], ["hat", 99, 0], ["nope", 0, 0], ["top", 1, 2]]},
		"vehicles": [{"id": "h1", "kind": "home", "x": 1, "y": 2, "heading": 0}]}
	var v13 := base.duplicate(true)
	v13.version = 13
	v13.home = {"owned": true, "stash": {"weapons": {"pistol": 7, "bazooka": 1}, "loot": {"cash": 50}, "gold_piles": 0}}
	var parsed := SaveManager.parse(JSON.stringify(v13))
	check(parsed.home.owned and parsed.home.stash.weapons == {"pistol": 7} and parsed.home.stash.loot.cash == 50, "la sauvegarde relit le studio (et ignore une arme inconnue)")
	check(parsed.player.wardrobe == Player.STARTER, "la garde-robe se relit (articles inconnus ignorés)")
	check(parsed.vehicles.size() == 1 and parsed.vehicles[0].kind == "home", "la voiture du garage se relit")
	var v12 := base.duplicate(true)
	v12.version = 12
	var old := SaveManager.parse(JSON.stringify(v12))
	check(not old.is_empty() and old.home.is_empty(), "une partie d'avant se relit (pas de studio)")
	# Garde-robe : seulement ce qu'on a acheté (et les articles gratuits).
	var menu := ClothesMenu.new()
	root.add_child(menu)
	await process_frame
	menu.open("Armoire", player, [["top", 1, 3]])
	var tops := menu.choices("top")
	check(tops.has([1, 3]) and tops.size() == 2 and menu.wardrobe_mode, "l'armoire propose ce qu'on porte et ce qu'on a acheté")
	var hats := menu.choices("hat")
	check(hats.has([0, 0]) and hats.size() == 1, "tête nue toujours possible, pas de chapeau qu'on n'a pas acheté")
	menu.close()
	menu.open("Maison Bobine", player)
	check(not menu.wardrobe_mode, "au magasin, tout est à vendre")
	menu.queue_free()
	player.free()


## La ligne 7 (étape 22) : arrêts, tournée des bus, passagers, le joueur à bord, vol du bus.
func _test_bus() -> void:
	const BUS := preload("res://data/bus.gd")
	var stops: Array = ZONE.bus_stops
	check(stops.size() == BUS.STOPS.size() * 2, "bus : chaque arrêt existe des deux côtés de la rue (%d)" % stops.size())
	check(PlantKit.has("bus_shelter_0") and PlantKit.has("bus_pole_0"), "bus : abri et poteau modelés")
	for i in 2:
		check(PlantKit.has("car_bus_leaf_%d" % i), "bus : battant %d de la porte du milieu" % i)
	var scene := Node3D.new()
	root.add_child(scene)
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var vs: Array[Vehicle] = []
	var traffic := Traffic.new(world, func(def):
		var v := Vehicle.new(def)
		vs.append(v)
		scene.add_child(v)
		return v)
	traffic.remove_vehicle = func(v): vs.erase(v); v.queue_free()
	scene.add_child(traffic)
	var npcs := NpcManager.new(world)
	scene.add_child(npcs)
	var player := Player.new()
	scene.add_child(player)
	var line := BusLine.new(world, traffic, npcs)
	check(line.enabled() and line.buses.size() == BusLine.PER_WAY * 2, "bus : des bus roulent dans les deux sens")
	var served := {}
	for way in 2:
		check(line.stops[way].size() == BUS.STOPS.size(), "bus : le sens %d dessert tous les arrêts" % way)
		for st: Dictionary in line.stops[way]:
			served[st.key] = true
			check(st.spots.size() >= 4, "bus : de la place pour attendre à « %s » (%d)" % [st.name, st.spots.size()])
			for k in st.spots.size():
				var p := line._spot(st, k)
				check(world.is_sidewalk(p), "bus : place %d de « %s » (sens %d) sur le trottoir" % [k, st.name, way])
				check(not world.blocked(p, 0.2), "bus : place %d de « %s » (sens %d) libre" % [k, st.name, way])
			for along: float in [BusLine.FRONT_DOOR, BusLine.MID_DOOR]:
				check(not world.blocked(BusLine.door_point(st, along, 0.8), 0.25), "bus : la porte s'ouvre sur un trottoir libre à « %s »" % st.name)
	check(served.size() == stops.size(), "bus : tous les abris servent")

	# Loin du joueur : les bus tournent, restent espacés et ne débordent pas.
	var wait_max := 0.0
	var from: Array = line.buses.map(func(b): return b.next)
	for i in 1200:
		for b in line.buses:
			line._glide(b, 0.5)
		if i % 40 == 0:
			for st: Dictionary in line.stops[0]:
				var s2 := st.duplicate()
				s2.way = 0
				wait_max = maxf(wait_max, line.next_bus(s2).time)
	check(line.buses.map(func(b): return b.next) != from, "bus : ils passent d'arrêt en arrêt")
	check(line.buses.all(func(b): return b.riders.size() <= BusLine.MAX_ABOARD), "bus : jamais trop de monde")
	check(wait_max < 200.0, "bus : on n'attend pas plus de 200 s (%d)" % int(wait_max))

	# À l'arrêt : le bus vient, ouvre, embarque ; le joueur monte et descend à l'arrêt suivant.
	var st0: Dictionary = line.stops[1].filter(func(s): return s.id == "corniche")[0].duplicate()
	st0.way = 1
	player.pos2 = BusLine.door_point(st0, 0.8, 1.3)
	line.settle(player.pos2)
	check(not line.stop_at(player.pos2).is_empty(), "bus : on reconnaît l'arrêt où l'on est")
	line.wait_at(st0, player.pos2)
	var here: Array = line.buses.filter(func(b): return b.v != null)
	check(here.size() == 1 and vs.size() == 1, "bus : le bus attendu arrive en vrai")
	if here.is_empty():
		scene.queue_free()
		return
	var b: Dictionary = here[0]
	var expected: int = line.waiting[st0.key].size()
	var before := line._others(b)
	var leaving: int = b.riders.filter(func(r): return r.left <= 1).size()
	var dt := 1.0 / 60.0
	var kinds := []
	var boarded := false
	for i in 1500:
		await physics_frame
		traffic.update(dt, player, vs, npcs.npcs)
		for v in vs.duplicate():
			v.drive(dt, v.ai_controls)
		npcs.update(dt, player, vs, false)
		for e in line.update(dt, player):
			kinds.append(e.kind)
		if b.phase == "stop" and b.time > 3.0 and b.out.is_empty() and line._people.values().all(func(q): return q.then != "board"):
			boarded = true
			break
	check(boarded and b.v.service_door > 0.95, "bus : il s'arrête et ouvre ses portes")
	check(absf(b.s - st0.s) < 1.0 and b.v.to_local2(st0.curb).y < 1.9, "bus : il est à sa place, le long du trottoir")
	check(line._others(b) == mini(BusLine.MAX_ABOARD, before - leaving + expected), "bus : ceux qui attendaient montent, d'autres descendent (%d)" % line._others(b))
	check(line.boardable(player.pos2) == b, "bus : on peut monter côté trottoir")
	check(line.boardable(b.v.pos2 + b.v.left_side() * 2.2).is_empty(), "bus : on ne monte pas côté rue")
	var seated: Array = b.riders.map(func(r): return r.seat)
	check(seated.all(func(x): return seated.count(x) == 1), "bus : une place par passager")
	check(line.board(b, player.look), "bus : le joueur monte")
	player.vehicle = b.v
	player.riding = true
	check(player.driven == null and line.player_bus() == b, "bus : passager, pas conducteur")
	var plan := line.ahead_of(b)
	check(plan.size() == BUS.STOPS.size() - 1 and plan[0].time < plan[-1].time, "bus : le plan donne les arrêts à venir dans l'ordre")
	# Trajet rapide : le bus se pose un peu avant l'arrêt choisi, le joueur toujours à bord.
	check(line.ride_to(b, plan[3].index), "bus : le trajet rapide pose le bus")
	if b.v != null:
		player.vehicle = b.v
		player.riding = true
		var goal: Dictionary = line.stops[1][plan[3].index]
		check(line.next_stop(b).id == goal.id and b.v.pos2.distance_to(goal.curb) < 60.0, "bus : il arrive à l'arrêt choisi")
		check(line.player_bus() == b, "bus : le joueur est resté à bord")
		# Volé : le bus quitte la ligne, ses passagers se sauvent.
		line.leave()
		player.vehicle = null
		check(not player.riding, "bus : descendu, on n'est plus passager")
		var stolen: Vehicle = b.v
		var scared := stolen.riders.size()
		var people := npcs.npcs.size()
		stolen.speed = 0.0
		traffic.release(stolen)
		for i in 300:
			line.update(dt, player)
		check(b.v == null and b.gone > 0.0, "bus : volé, il quitte la ligne et sera remplacé")
		check(stolen.riders.is_empty() and npcs.npcs.size() >= people + scared, "bus : les passagers du bus volé se sauvent (%d)" % scared)
	# Priorité : la circulation ordinaire ne roule pas sur la boucle du bus.
	traffic.fill(vs, player.pos2, true)
	check(traffic.cars() > 0 and traffic.drivers.all(func(d): return d.has("halt") or d.lane < traffic.bus_ring * 2), "bus : sa boucle lui est réservée")
	scene.queue_free()
