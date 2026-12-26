extends SceneTree
## Tests automatiques. Lancer : godot --headless -s tests/run_tests.gd
## Code de sortie 0 si tout passe, 1 sinon.

## La ville entière (tous les quartiers) : les tests vérifient la carte assemblée.
var ZONE: Dictionary = preload("res://data/city.gd").MAP
const RULES := preload("res://data/rules.gd")
const BodyProbe := preload("res://tools/preview/body_probe.gd")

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


## Chaque script du jeu se charge sans erreur (le jeu lui-même n'est pas lancé par les tests :
## une erreur dans game.gd ou l'affichage passerait sinon inaperçue).
func _test_scripts_compile() -> void:
	var dirs := ["res://scripts", "res://data", "res://tools"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		var da := DirAccess.open(d)
		if da == null:
			continue
		for sub in da.get_directories():
			dirs.append(d + "/" + sub)
		for f in da.get_files():
			if f.ends_with(".gd"):
				var sc := load(d + "/" + f) as GDScript
				check(sc != null and sc.can_instantiate(), "le script %s/%s compile" % [d, f])


func _initialize() -> void:
	_run()


## Les groupes de tests : [titre, fonction _test_…]. Tout est lancé par défaut ; « -- 2/4 » ne lance que
## le deuxième quart (quatre lancements en parallèle vont bien plus vite), « -- police jobs » ces groupes (ou « -- police,jobs »).
const GROUPS := [
	["Scripts qui compilent", "scripts_compile"],
	["Carte du Carillon", "zone"],
	["Sauvegarde", "save"],
	["Formes", "shapes"],
	["Voiture (moteur physique)", "vehicle"],
	["Conduite du joueur", "driving"],
	["Voies de circulation", "lanes"],
	["Circulation (conduite des habitants)", "traffic"],
	["Combat", "combat"],
	["Police", "police"],
	["Braquage", "robbery"],
	["Garage clandestin", "chop_shop"],
	["Petits boulots", "jobs"],
	["Mini-carte", "minimap"],
	["Rues refaites (rendu)", "refit"],
	["Le port en jouet (rendu)", "port_look"],
	["Jour et nuit", "daynight"],
	["Les Quais", "quais"],
	["Véhicules et libre-service", "rides"],
	["La grande ville", "city"],
	["Hauts-Pralines", "pralines"],
	["Plantes", "plants"],
	["Sol des rues", "clean_ground"],
	["Façades", "facades"],
	["Maisons et boutiques au bord du trottoir", "street_front"],
	["Figurines", "figurines"],
	["Passants", "crowd"],
	["Taille réelle", "real_scale"],
	["Rues vivantes", "street_life"],
	["Commissariat et vêtements", "station_and_clothes"],
	["Manettes", "gamepads"],
	["Saut", "jump"],
	["Mouvements lissés", "glide"],
	["Caméra fixe : stick, nage, bandeau, façades", "fixed_view"],
	["Rue témoin : vue qui devance, soleil, scènes, écran", "witness"],
	["Gestes : portière, rechargement, armes rangées", "gestures"],
	["Décor sur un autre cœur", "decor_thread"],
	["Intérieurs des boutiques", "rooms"],
	["Voitures abîmées", "car_damage"],
	["Mobilier de rue", "street_props"],
	["Corps et tonneaux", "bodies_and_rolls"],
	["Casses : banques, bijouteries, receleur, masque", "heists"],
	["Grandes salles : passage, infiltration des banques", "halls"],
	["Grands lieux : casino, boîte, station, train, circuit, calanques", "places"],
	["Motos, jet-ski et dépannage", "two_wheels"],
	["Casses : cinq niveaux, gestes, repérage", "heist_ladder"],
	["Tout se voit du sud, zoom, menaces", "south_view"],
	["Sons de la ville", "sounds"],
	["Météo", "weather"],
	["Boutiques vivantes", "shop_life"],
	["Le héros", "hero"],
	["Tous les personnages", "people"],
	["Au volant : têtes et chapeaux sous le toit", "under_roof"],
	["Armes en main : aucune ne traverse le corps", "weapons_held"],
	["Parcours témoin : mains, objets, chutes", "hand_work"],
	["Gestes du quotidien : bateaux, meubles, grues, traces", "daily"],
	["Marche : un pied posé ne bouge plus", "walking_feet"],
	["Image : herbes libres, toits, mairie, voiles", "painting"],
	["Imprévus de la rue et inconnus", "strangers"],
	["Coups : dépanneuse, fourgon, villas, bastide", "coups"],
	["Secours, caméras de rue, radio", "rescue"],
	["Courses et rallye", "races"],
	["Le studio", "home"],
	["Coiffeur, visage et tenues", "salon_and_face"],
	["La ligne de bus", "bus"],
	["Ville dense", "dense_city"],
	["Vie de la rue", "town_life"],
	["Le port", "port"],
	["Navires, grues et bateaux", "harbor"],
	["Contrebande", "smuggling"],
	["La campagne", "country"],
	["La ferme", "farm"],
	["Truffes", "truffles"],
	["Bâtiments transparents", "house_veil"],
	["Argent, commerces et voitures à soi", "economy"],
	["Missions, GPS et réputation", "missions"],
	["Combat élargi", "combat_d"],
	["Barrages, hélicoptère, gangs armés", "police_d"],
	["Retours du film : pieds, chutes, bagarre, peur", "reactions"],
	["Réparations de l'audit", "repairs"],
	["La rue réagit", "street"],
	["Volant, solidité et poursuites", "chase"],
	["Voitures d'aujourd'hui : modèles, pièces, ville", "moderns"],
]


func _wanted() -> Array:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return GROUPS
	if "/" in args[0]:
		var part := int(args[0].get_slice("/", 0)) - 1
		var parts := int(args[0].get_slice("/", 1))
		var out := []
		for i in GROUPS.size():
			if i % parts == part:
				out.append(GROUPS[i])
		return out
	var names := ",".join(args).split(",")
	return GROUPS.filter(func(g): return g[1] in names)


func _run() -> void:
	# L'arbre doit tourner avant le premier groupe (corps physiques), quel que soit ce groupe.
	await process_frame
	for g: Array in _wanted():
		print(g[0])
		var before := root.get_children()
		@warning_ignore("redundant_await")
		await call("_test_" + g[1])
		# Rien ne reste d'un groupe à l'autre (voitures, dockers… gêneraient le suivant).
		for n in root.get_children():
			if not n in before:
				n.queue_free()
		Vehicle.road_wet = 0.0
		await process_frame
		await physics_frame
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
	# (Le village a ses propres rues, on y va par la route ; les chemins de terre des champs aussi.)
	var town := w.nodes.keys().filter(func(id): return not String(id).begins_with("ch_") and not String(id).begins_with("pl_") and not String(id).begins_with("v_") and not String(id).begins_with("gr_") and not String(id).begins_with("cal_"))
	check(town.all(func(id): return seen.has(id)), "tous les chemins de la ville sont reliés (%d/%d)" % [seen.size(), town.size()])
	var inset := w.nodes.keys().filter(func(id): return String(id).begins_with("v_"))
	seen = {inset[0]: true}
	todo = [inset[0]]
	while not todo.is_empty():
		for l in w.nodes[todo.pop_back()].links:
			if not seen.has(l):
				seen[l] = true
				todo.append(l)
	check(seen.size() == inset.size(), "tous les chemins du village sont reliés (%d/%d)" % [seen.size(), inset.size()])
	for v in ZONE.vehicles:
		check(not w.blocked(Vector2(v.x, v.y), 0.9), "véhicule %s garé dans un endroit libre" % v.id)
	for it: Dictionary in w.interiors:
		if it.def.get("shell", false):
			continue  # une façade : on n'y entre pas, on passe dans la grande salle (groupe « halls »)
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
		if it.def.has("hangar"):
			continue  # pas de marchand, et une porte de quai assez large pour un chariot
		var deeper := edge + into * 1.2
		check(not w.clear_path(door, deeper, 0.95), "la voiture ne passe pas la porte : %s" % it.def.name)
		if is_home:
			w.set_door(String(it.def.id) + ":home_door", false)
			continue
		if not it.def.has("keeper"):
			continue
		var k: Dictionary = it.def.keeper
		check(inner.has_point(Vector2(k.x, k.y)), "le marchand est dans sa boutique : %s" % it.def.name)
		# On peut s'approcher du marchand à portée de parole (comptoir entre les deux).
		check(Vector2(k.x, k.y).distance_to(inside) < maxf(6.0, maxf(inner.size.x, inner.size.y) * 0.85), "marchand pas trop loin de la porte : %s" % it.def.name)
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
	# Écriture sûre (étape 20) : copie de secours relue si la partie est abîmée.
	s.write({"zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 7.0, "y": 2.0, "facing": 0.0, "money": 11}})
	s.write({"zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 8.0, "y": 2.0, "facing": 0.0, "money": 12}})
	check(FileAccess.file_exists(path + ".bak") and not FileAccess.file_exists(path + ".tmp"), "garde une copie de secours, sans fichier temporaire")
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("{coupé en pleine écri")
	broken.close()
	back = s.load_game()
	check(not back.is_empty() and back.player.x == 7.0, "partie abîmée : relit la copie de secours")
	check(SaveManager.summary(path).get("money", -1) == 11, "résumé de l'emplacement (écran titre)")
	check(SaveManager.slot_path(1) == SaveManager.DEFAULT_PATH and SaveManager.slot_path(3) != SaveManager.DEFAULT_PATH, "trois emplacements, le premier garde l'ancien fichier")
	s.clear()
	check(not FileAccess.file_exists(path + ".bak") and SaveManager.summary(path).is_empty(), "effacer vide aussi la copie de secours")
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


## Étape 32 : la vraie conduite (CarPhysics) et le caractère de chaque voiture.
func _test_driving() -> void:
	const HANDLING := preload("res://data/handling.gd")
	var specs: Dictionary = preload("res://data/vehicles.gd").STYLES
	var town: ZoneWorld = CarPhysics.world
	CarPhysics.world = null
	var rain := Vehicle.road_wet
	Vehicle.road_wet = 0.0
	var scene := Node3D.new()
	root.add_child(scene)
	var car := func(style: String, speed: float) -> Vehicle:
		var v := Vehicle.new({"id": "t", "style": style, "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
		scene.add_child(v)
		v.occupied = true
		v.speed = speed
		return v
	# Roule n images ; renvoie la plus grande dérive (degrés).
	var go := func(v: Vehicle, n: int, gas: float, steer: float, hb := false) -> float:
		var most := 0.0
		for i in n:
			v.sim.step(1.0 / 60.0, {"throttle": gas, "steer": steer, "handbrake": hb}, float(v.spec.max_speed))
			v.position += Vector3(v.sim.vel.x, 0, v.sim.vel.y) / 60.0
			most = maxf(most, rad_to_deg(absf(v.sim.drift)))
		return most
	var missing := specs.keys().filter(func(s: String) -> bool: return not HANDLING.CARS.has(s) and not s in ["velo", "trottinette", "chariot", "tracteur", "vedette", "douane", "chalutier", "remorqueur", "dorade"])
	check(missing.is_empty(), "chaque voiture a son caractère (%s)" % [missing])
	var own: Vehicle = car.call("berline", 0.0)
	check(own.sim != null, "le joueur au volant a la vraie conduite")
	own.occupied = false
	check(own.sim == null, "la circulation garde la conduite simple")
	# Freinage : plus long sous la pluie, plus long pour le bus.
	var brake := func(style: String, wet: float) -> float:
		Vehicle.road_wet = wet
		var v: Vehicle = car.call(style, 14.0)
		for i in 600:
			go.call(v, 1, -1.0, 0.0)
			if v.speed < 0.2:
				break
		Vehicle.road_wet = 0.0
		return v.pos2.x
	for style: String in ["citadine", "fleche", "camionnette", "bus"]:
		var dry: float = brake.call(style, 0.0)
		var wet: float = brake.call(style, 1.0)
		check(wet > dry * 1.2, "%s : on freine plus long sous la pluie (%.1f puis %.1f m)" % [style, dry, wet])
	check(float(brake.call("bus", 0.0)) > float(brake.call("fleche", 0.0)) * 1.3, "le bus freine bien plus long que la Flèche")
	# Même virage, gaz ouverts : on dérape sous la pluie, bien moins sur le sec.
	for style: String in ["berline", "cabriolet", "fleche"]:
		var a: float = go.call(car.call(style, 13.0), 70, 0.35, 0.7)
		Vehicle.road_wet = 1.0
		var b: float = go.call(car.call(style, 13.0), 70, 1.0, 0.7)
		Vehicle.road_wet = 0.0
		check(b > 15.0 and b > a + 8.0, "%s : elle dérape sous la pluie (%.0f° au sec, %.0f° mouillé)" % [style, a, b])
	# Frein à main : l'arrière part, puis elle se remet droite dès qu'on relâche tout.
	for style: String in ["citadine", "berline", "puce", "fleche"]:
		var v: Vehicle = car.call(style, 15.0)
		var out: float = go.call(v, 35, 0.2, 1.0, true)
		check(out > 18.0, "%s : le frein à main la met en glisse (%.0f°)" % [style, out])
		go.call(v, 110, 0.3, 0.0)
		check(absf(rad_to_deg(v.sim.drift)) < 6.0, "%s : la glisse se rattrape (%.0f°)" % [style, rad_to_deg(absf(v.sim.drift))])
	# Lourde ou vive : au même coup de volant, la Puce tourne plus vite que la camionnette et le bus.
	var react := func(style: String) -> float:
		var v: Vehicle = car.call(style, 11.0)
		go.call(v, 14, 0.3, 1.0)
		return absf(v.heading)
	var quick: float = react.call("puce")
	check(quick > float(react.call("camionnette")) * 1.4 and float(react.call("camionnette")) > float(react.call("bus")), "la Puce est vive, la camionnette lourde, le bus plus encore")
	# L'herbe et le sable glissent plus que le bitume (moins pour le 4×4).
	check(HANDLING.SURFACES.sand.grip < HANDLING.SURFACES.asphalt.grip and HANDLING.of("maquis").loose > HANDLING.of("fleche").loose, "le Maquis est chez lui hors des routes")
	# Choc entre voitures : la légère est emportée.
	var light: Vehicle = car.call("cigale", 12.0)
	var heavy: Vehicle = car.call("maquis", 12.0)
	for v: Vehicle in [light, heavy]:
		go.call(v, 1, 0.0, 0.0)
	light.sim.bump(Vector2(-1, 0), light.pos2 + Vector2(1.9, 0), Vector2.ZERO, HANDLING.mass_of("maquis"))
	heavy.sim.bump(Vector2(-1, 0), heavy.pos2 + Vector2(2.2, 0), Vector2.ZERO, HANDLING.mass_of("cigale"))
	check(heavy.sim.vel.x > light.sim.vel.x + 4.0, "la lourde continue, la légère est arrêtée")
	# Contre un mur à 50 km/h : cabossée, mais on repart. Le long du mur : la tôle racle.
	var bent: Vehicle = car.call("berline", 14.0)
	go.call(bent, 1, 0.0, 0.0)
	bent._bounce_sim(Vector2(-1, 0), bent.pos2 + Vector2(2.2, 0), null)
	check(bent.health > 45.0 and bent.health < 85.0, "un mur à 50 km/h la cabosse sans la détruire (%d %%)" % bent.health)
	var rub: Vehicle = car.call("berline", 14.0)
	rub.sim.vel = Vector2(13.0, 1.0)
	rub._bounce_sim(Vector2(0, -1), rub.pos2 + Vector2(0, 0.9), null)
	check(rub.sim.scrape > 0.5 and rub.sim.vel.x > 11.0 and rub.health > 99.0, "le long d'un mur, elle racle et continue")
	scene.queue_free()
	# Un saut : elle quitte le sol, ne répond plus au volant, puis retombe une seule fois.
	CarPhysics.world = ZoneWorld.new(ZONE)
	var scene2 := Node3D.new()
	root.add_child(scene2)
	var j := Vehicle.new({"id": "j", "style": "berline", "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
	scene2.add_child(j)
	j.occupied = true
	j.speed = 14.0
	j.sim.step(1.0 / 60.0, {"throttle": 1.0}, 23.0)
	j.sim._vz = 5.0
	var high := 0.0
	for i in 90:
		j.sim.step(1.0 / 60.0, {"throttle": 1.0}, 23.0)
		high = maxf(high, j.sim.air)
	check(high > 0.5 and j.sim.air == 0.0 and j.sim.land_count == 1, "elle saute (%.1f m) et retombe (%d fois, %.2f m)" % [high, j.sim.land_count, j.sim.air])
	scene2.queue_free()
	CarPhysics.world = town
	Vehicle.road_wet = rain


func _test_lanes() -> void:
	var w := ZoneWorld.new(ZONE)
	var lanes := TrafficLanes.new(ZONE.traffic, w.crossings)
	check(lanes.lanes.size() == 2 * ZONE.traffic.rings.size(), "deux sens de circulation par quartier")
	check(lanes.length(0) > 60.0 and lanes.length(1) > 60.0, "voies intérieure et extérieure (%.0f m, %.0f m)" % [lanes.length(0), lanes.length(1)])
	var curvy := lanes.lanes.filter(func(L): return L.points.size() > 12)
	check(not curvy.is_empty() and curvy.any(func(L): return L.corners.size() > 0) and curvy.all(func(L): return L.corners.size() < L.points.size() / 2.0), "rues courbes : seuls les vrais virages comptent")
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
				var lat := absf(traffic.lanes.project(d.lane, v.pos2).lat)
				if lat > 2.9 and lat > worst_lat:
					print("    écart %.1f : %s en %s" % [lat, v.style, v.pos2.round()])
				worst_lat = maxf(worst_lat, lat)
	var slowest := INF
	var crashes := 0
	for v in vehicles:
		slowest = minf(slowest, travelled[v])
		if v.health < Vehicle.MAX_HEALTH:
			crashes += 1
	# (Un feu rouge fait attendre jusqu'à une vingtaine de secondes.)
	check(slowest > 100.0, "toutes les voitures roulent (la moins rapide : %.0f m en 40 s)" % slowest)
	check(crashes == 0, "aucun accrochage entre habitants (%d)" % crashes)
	# (Au plus large d'un virage pris juste après un feu, un gros modèle frôle les trois mètres une seconde.)
	check(worst_lat < 3.05, "elles restent sur leur voie (écart max %.2f m)" % worst_lat)

	# Un piéton sur la chaussée : la voiture s'arrête avant lui et klaxonne.
	# (On prend une voiture qui roule : une autre pourrait attendre au feu rouge.)
	var d0: Dictionary = traffic.drivers[0]
	for d: Dictionary in traffic.drivers:
		if d.v.speed > 4.0:
			d0 = d
			break
	var car: Vehicle = d0.v
	var s0: float = traffic.lanes.project(d0.lane, car.pos2).s
	var spot := traffic.lanes.point_at(d0.lane, s0 + 16.0)
	player.pos2 = spot
	var events: Array = await step.call(4.5)
	var gap := car.pos2.distance_to(spot) - Vehicle.SPEC.length / 2.0 - Player.RADIUS
	check(absf(car.speed) < 0.3 and gap > 0.3, "s'arrête devant le joueur (écart %.1f m)" % gap)
	events.append_array(await step.call(2.5))
	check(events.any(func(e): return e.kind == "honk" and e.v == car), "klaxonne quand on lui barre la route")
	# Il ne bouge toujours pas : elle passe à côté, au pas, sans le toucher.
	var closest := INF
	var went_by := false
	for i in 60 * 24:
		await step.call(1.0 / 60 + 0.001)
		var l := car.to_local2(spot)
		closest = minf(closest, Vector2(maxf(0.0, absf(l.x) - float(car.spec.length) / 2.0), maxf(0.0, absf(l.y) - float(car.spec.width) / 2.0)).length())
		if l.x < -float(car.spec.length) / 2.0 - 1.0:
			went_by = true
			break
	check(went_by and closest > Player.RADIUS, "puis elle contourne quelqu'un qui ne bouge pas, sans le toucher (au plus près %.1f m)" % closest)
	player.pos2 = _old(40, 40)

	# Un passant qui s'engage sur un passage piéton : on s'arrête avant les bandes.
	var lane: int = d0.lane
	var cross: Dictionary = traffic.lanes.lanes[lane].crossings[0]
	# (Un passage sans feu : au rouge, la voiture attendrait pour une autre raison.)
	for c: Dictionary in traffic.lanes.lanes[lane].crossings:
		if c.s > 30.0 and not traffic._stops[lane].any(func(st): return absf(st.s - c.s) < 25.0):
			cross = c
			break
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
		if w.kind in ["gun", "spray", "throw"]:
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
	# (Un passant debout : celui qui est assis retourne d'abord à son banc.)
	var tough: Npc = npcs.npcs.filter(func(q: Npc) -> bool: return q != shy and q.alive and q.state == Npc.State.WALK)[0]
	tough.brave = true
	# En terrain dégagé : là où le hasard l'avait mis, un mur pouvait le séparer du joueur.
	tough.pos2 = nf + Vector2(1, 10.2)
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

	# En pleine campagne, retrouver son chemin ne doit pas coûter plus cher que tout le reste du jeu (le jeu tombait à
	# quelques images par seconde pendant une poursuite dans les champs).
	var net := police.roads
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var same := true
	for i in 60:
		var q := Vector2(dice.randf_range(-600, 1000), dice.randf_range(-1290, 330))
		var least := INF
		for e: Array in net.edges:
			least = minf(least, q.distance_to(Geometry2D.get_closest_point_to_segment(q, net.nodes[e[0]].pos, net.nodes[e[1]].pos)))
		same = same and absf(least - float(net.project(q).d)) < 0.01
	check(same, "la route la plus proche est bien la plus proche, même loin de tout")
	var walker: Npc = police.officers()[0]
	# (La meilleure de quatre séries, et de la marge : la machine d'essai va du simple au double. Le défaut d'origine
	# coûtait plus de 100 ms.)
	var series := [0, 0, 0, 0]
	for i in 80:
		walker.pos2 = Vector2(dice.randf_range(-300, 900), dice.randf_range(-1200, -400))
		walker.remove_meta("wp_t")
		var t0 := Time.get_ticks_usec()
		police._toward(walker, walker.pos2 + Vector2.from_angle(dice.randf() * TAU) * 300.0)
		net.route(walker.pos2, walker.pos2 + Vector2(280, 60))
		series[i % 4] += Time.get_ticks_usec() - t0
	var spent: float = series.min() / 20000.0
	check(spent < 16.0, "une poursuite à travers champs reste légère (%.1f ms par recherche de chemin)" % spent)
	print("  chemin en campagne : %.2f ms" % spent)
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


## Étape 33 : les rues refaites existent, chaque maison voisine change de teinte, et rien n'est écrit dans la ville.
func _test_refit() -> void:
	var net: StreetNet = ZONE.net
	var data := Refit.D
	for a: Dictionary in data.AREAS:
		check((a.walls as Array).size() % 3 != 0, "%s : deux maisons voisines n'ont jamais la même couleur" % a.id)
		for id: String in a.setts:
			check(id == "*" or net.streets.any(func(st): return String(st.id).begins_with(id)), "la rue pavée « %s » existe dans la ville" % id)
	for id: String in data.STRINGS:
		check(net.streets.any(func(st): return String(st.id).begins_with(id)), "la rue à guirlandes « %s » existe" % id)
	# Étape 35 : toute la ville et la campagne sont refaites.
	for d: Dictionary in ZoneWorld.districts_of(ZONE):
		var mid := Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0)
		check(Refit.covers(mid), "%s : a son style" % d.name)
	var kinds := {}
	for index in net.streets.size():
		if StreetNet.is_road(net.streets[index]):
			var kind := String(Refit.road(index, net).get("kind", "ancien"))
			kinds[kind] = kinds.get(kind, 0) + 1
	check(kinds.get("setts", 0) > 25 and kinds.get("warm", 0) > 5 and kinds.get("ancien", 0) > 20, "rues : %d pavées, %d en enrobé chaud, %d à refaire" % [kinds.get("setts", 0), kinds.get("warm", 0), kinds.get("ancien", 0)])
	var done := 0
	for b: Dictionary in ZONE.buildings:
		if not Refit.covers(Refit.center(b)):
			continue
		var before := b.duplicate(true)
		var o := Refit.dress(b)
		done += 1
		if b != before or o.get("refit", false) == b.has("use") or o.w != b.w or o.h != b.h or o.x != b.x or o.y != b.y:
			check(false, "maison %s : le rendu ne doit ni la déplacer ni modifier les données" % b.id)
	check(done > 600, "%d maisons repeintes et recoiffées, sans toucher aux données" % done)
	# Chaque commerce a son objet géant : on reconnaît ce qu'il vend sans lire l'enseigne.
	for kind: String in preload("res://data/storefronts.gd").KINDS:
		check(data.SHOPS.has(kind) and PlantKit.has("emblem_%s_0" % data.SHOPS[kind].emblem), "commerce « %s » : son objet géant existe" % kind)
	for it: Dictionary in ZONE.interiors:
		if not Refit.place(it).is_empty():
			check(data.PLACES.has(it.id), "« %s » a ses couleurs et son enseigne" % it.name)
	for id: String in data.PLACES:
		var emblem := String(data.PLACES[id].emblem)
		check(emblem == "" or PlantKit.has("emblem_%s_0" % emblem), "« %s » : son objet géant existe" % id)
	for name: String in ["climb_arch_0", "jar_bush_0", "window_awning_0", "sign_cup_0", "fishnet_0", "traps_0", "rope_lamp_0"]:
		check(PlantKit.has(name), "modèle « %s » présent" % name)


func _test_port_look() -> void:
	var look := preload("res://data/port_look.gd")
	var w := ZoneWorld.new(ZONE)
	var wet := []
	# Ce qui est peint au sol est sur la terre ferme, d'un bord à l'autre.
	for p: Array in look.PADS:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.5)]:
			var at := Vector2(p[0] + p[2] * q.x, p[1] + p[3] * q.y)
			if w.is_sea(at):
				wet.append(at)
	for d: Array in look.DISCS:
		for k in 8:
			var at := Vector2(d[0], d[1]) + Vector2.from_angle(TAU * k / 8.0) * float(d[2])
			if w.is_sea(at):
				wet.append(at)
	check(wet.is_empty(), "port : aucune zone peinte ne dépasse sur l'eau %s" % [wet])
	# La verdure se traverse : elle reste donc hors des passages, au pied d'un mur ou d'un bord.
	var doors: Array[Rect2] = []
	for it: Dictionary in ZONE.interiors:
		if it.has("hangar"):
			var x: float = it.x + it.w * float(it.door.at)
			doors.append(Rect2(x - it.door.width / 2.0, it.y + it.h - 0.5, it.door.width, 6.0))
			var style: Dictionary = look.HANGARS.get(it.id, {})
			check(not style.is_empty() and MeshKit.PATTERN.has(style.get("floor_pattern", "")), "« %s » a ses couleurs et son sol" % it.name)
	check(doors.size() == 2, "deux hangars au port")
	for t: Array in look.THINGS:
		var at := Vector2(t[1], t[2])
		check(PlantKit.has(t[0]), "modèle « %s » présent" % t[0])
		check(not w.is_sea(at) and not doors.any(func(r): return r.has_point(at)), "« %s » en %s : ni dans l'eau ni devant une porte" % [t[0], at])
		check(not w.interiors.any(func(i): return (i.inner as Rect2).has_point(at)), "« %s » en %s : pas dans un hangar" % [t[0], at])
	# Ni bac ni banc ne mord sur la rue du port.
	var port := Rect2(510, 0, 362, 336)
	for p: Dictionary in ZONE.props:
		if p.type in ["tub", "dock_crates", "fish_crates", "cable_drum", "pallet_pile"] and not p.get("generated", false) and port.has_point(Vector2(p.x, p.y)):
			check(not ZONE.net.on_street(Vector2(p.x, p.y), 0.9), "« %s » en %.0f, %.0f : hors de la rue" % [p.type, p.x, p.y])
	for k in 6:
		check(PlantKit.has("cargo_mark_%d" % k), "marque de conteneur %d présente" % k)
	for name: String in ["dock_lamp_0", "dock_crates_0", "emblem_hook_0", "container_20", "silo_0"]:
		check(PlantKit.has(name), "modèle « %s » présent" % name)


func _test_minimap() -> void:
	var places := Minimap.places_of(ZONE)
	check(places.size() == ZONE.interiors.filter(func(i: Dictionary) -> bool: return not i.has("facade")).size() + 3 + preload("res://data/bus.gd").STOPS.size(), "la carte signale commerces, garage, dispensaire, commissariat, arrêts de bus")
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
	check(ZONE.districts.size() == 10, "six quartiers en ville, les calanques, le village, la campagne et la plaine (%d)" % ZONE.districts.size())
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
	check(w.blocked(Vector2(-433.5, -700), 0.5) and w.blocked(Vector2(300, -1297.5), 0.5) and w.blocked(Vector2(1009.5, -700), 0.5) and w.blocked(Vector2(-601.5, 0), 0.5), "la carte a des bords là où il n'y a pas de quartier")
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
	check(top > 3.3 and top < 5.5, "plantes : un platane fait un peu plus de deux fois la taille du héros (%.1f m)" % top)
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
				if int(uv[t].x) in [MeshKit.PATTERN.asphalt, MeshKit.PATTERN.macadam, MeshKit.PATTERN.setts]:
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
	# Chaque zone des données (place, sable, planches…) est dessinée avec sa matière : l'esplanade de la
	# mairie, tracée dans l'autre sens, disparaissait sous l'herbe.
	var wanted := {"plaza": "plaza", "sand": "sand", "yard": "yard", "court": "court", "boardwalk": "planks", "quay": "quay"}
	for l: Dictionary in world.zone.landuse:
		if not wanted.has(l.kind):
			continue
		var c := Vector2.ZERO
		for q in l.poly:
			c += Vector2(q[0], q[1]) / l.poly.size()
		if world.terrain.is_wet(c):
			continue
		city.kit = MeshKit.new()
		city.ground(Rect2((c / 8.0).floor() * 8.0, Vector2(8, 8)), {"n": true, "s": true, "e": true, "w": true})
		var found := false
		for uv: Vector2 in city.kit.build().surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			found = found or int(uv.x) == MeshKit.PATTERN[wanted[l.kind]]
		check(found, "sol : zone « %s » dessinée en %s" % [l.kind, c])
	# Repères de la chaussée : au milieu de la rue, en travers = 0, et loin de la bordure.
	var mid := city.layer_at(c0)
	var at := city._coords(mid, c0, 0.0)
	check(absf(at.y) < 0.05 and at.x > 1.0, "sol : repères de la chaussée (le long %.1f, en travers %.2f)" % [at.x, at.y])
	check(city._curb_near(mid, c0, at) > 0.5, "sol : le milieu de la rue est loin de la bordure")


## Les façades : éléments du kit Blender présents, mur mitoyen aveugle, étages réguliers.
func _test_figurines() -> void:
	const RIG := preload("res://assets/models/vehicles_rig.gd")
	const CARS := preload("res://data/vehicles.gd")
	for style: String in CARS.STYLES:
		# Chariot, tracteur et bateaux ont leurs propres modèles (port_kit, rural_kit), sans charnières.
		if not VehicleModel.is_car(style):
			var engine := VehicleModel.new(Color.RED, style)
			engine.set_driver(Player.LOOK)
			check(engine._driver != null and engine.find_children("*", "MeshInstance3D", true, false).size() > 1, "véhicules : %s se monte, conducteur compris" % style)
			engine.free()
			continue
		var one := VehicleModel.model_of(style)
		var rig: Dictionary = VehicleModel.rig_of(one)
		check(PlantKit.has(one) and not rig.is_empty(), "véhicules : le modèle %s et ses charnières existent" % one)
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
	for one in ["police_bar", "taxi_sign", "crank_velo", "rescue_bar", "amber_bar", "tow_hook_0", "stretcher_0", "stretcher_blanket_0", "fire_nozzle_0"]:
		check(PlantKit.has(one), "véhicules : le modèle %s existe" % one)
	for one in ["phone_0", "umbrella_0", "mask_balaclava_c"]:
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


## Rien de bâti ne mord sur une rue ou un trottoir, les boutiques touchent le trottoir bien parallèles à
## leur rue, les rues de ville sont bordées sans trous, et deux rues qui se suivent ne font pas de coude.
func _test_street_front() -> void:
	var w := ZoneWorld.new(ZONE)
	var net := w.net
	# Distance d'un point au bord extérieur du trottoir le plus proche (négative : dessus).
	var free := func(p: Vector2) -> float:
		var best := 6.0
		for item: Array in net._grid.get(Vector2i(floori(p.x / StreetNet.CELL), floori(p.y / StreetNet.CELL)), []):
			var st: Dictionary = net.streets[item[0]]
			var q := Geometry2D.get_closest_point_to_segment(p, st.points[item[1]], st.points[item[1] + 1])
			# Rue de village : bas-côté pavé au lieu d'un trottoir.
			best = minf(best, q.distance_to(p) - (CityGen.setback(st) if st.rural and st.walk else st.half + (StreetNet.SIDEWALK if StreetNet.has_sidewalk(st) else 0.0)))
		return best
	var polys: Array[PackedVector2Array] = []
	var over: Array[String] = []
	for b: Dictionary in ZONE.buildings:
		polys.append(CityGen.building_poly(b))
	var houses := polys.size()
	for it: Dictionary in ZONE.interiors:
		polys.append(CityGen.rect_poly(it.x, it.y, it.w, it.h))
	var cells := {}
	for i in polys.size():
		var box := Rect2(polys[i][0], Vector2.ZERO)
		for k in 4:
			box = box.expand(polys[i][k])
			for t in 5:
				if free.call(polys[i][k].lerp(polys[i][(k + 1) % 4], t / 5.0)) < -0.2:
					var id: String = ZONE.buildings[i].id if i < houses else ZONE.interiors[i - houses].id
					if not over.has(id):
						over.append(id)
		for x in range(floori(box.position.x / 10.0), floori(box.end.x / 10.0) + 1):
			for y in range(floori(box.position.y / 10.0), floori(box.end.y / 10.0) + 1):
				if not cells.has(Vector2i(x, y)):
					cells[Vector2i(x, y)] = []
				cells[Vector2i(x, y)].append(i)
	check(over.is_empty(), "aucun bâtiment sur un trottoir ou une rue (%s)" % ", ".join(over.slice(0, 8)))
	for it: Dictionary in ZONE.interiors:
		# Le glacier est dans son jardin, les hangars sur le terre-plein du port.
		if it.has("hangar") or it.id == "chamallow" or it.get("on_square", false):
			continue
		var f := ShopSites.front(it)
		var a: float = free.call(f.m - f.along * f.half * 0.8)
		var b: float = free.call(f.m + f.along * f.half * 0.8)
		check(maxf(a, b) < 0.9 and absf(a - b) < 0.45, "boutique au bord du trottoir et parallèle à sa rue : %s (%.1f et %.1f m)" % [it.name, a, b])
	var built := 0
	var total := 0
	for i in net.streets.size():
		var st: Dictionary = net.streets[i]
		if st.rural or not st.build or st.style == "villa" or st.kind != "road":
			continue
		for side: float in [1.0, -1.0]:
			var s := 6.0
			while s < st.length - 6.0:
				var out := StreetNet.left_of(net.dir_at(i, s)) * side
				var edge: Vector2 = net.point_at(i, s) + out * (st.half + (StreetNet.SIDEWALK if StreetNet.has_sidewalk(st) else 0.5))
				s += 2.0
				if w.terrain.is_wet(edge + out * 6.0) or net.clearance(edge + out * 2.0) < 1.6:
					continue
				total += 1
				var p := edge + out * 1.0
				for k: int in cells.get(Vector2i(floori(p.x / 10.0), floori(p.y / 10.0)), []):
					if Geometry2D.is_point_in_polygon(p, polys[k]):
						built += 1
						break
	check(built > total * 0.75, "les rues de ville sont bordées de façades (%d %%)" % (100 * built / maxi(1, total)))
	var kinks: Array[String] = []
	for id: String in net.at_node:
		var list: Array = net.at_node[id].filter(func(i: int) -> bool: return StreetNet.is_road(net.streets[i]) and not net.streets[i].rural)
		if list.size() != 2:
			continue
		var d: Array = list.map(func(i: int) -> Vector2: return net.dir_at(i, 0.5) if net.streets[i].a == id else -net.dir_at(i, net.streets[i].length - 0.5))
		var bend := 180.0 - rad_to_deg(absf((d[0] as Vector2).angle_to(d[1])))
		if bend > 12.0 and bend < 45.0:
			kinks.append("%s %.0f°" % [id, bend])
	check(kinks.is_empty(), "deux rues qui se suivent ne font pas de coude (%s)" % ", ".join(kinks))
	# Le trottoir est continu d'un carrefour à l'autre (pas de sol nu dans une fente).
	var city := CityBuilder.new(w)
	var slits := {}
	for i in net.streets.size():
		var st: Dictionary = net.streets[i]
		if st.rural or not StreetNet.is_road(st):
			continue
		for end: String in ["a", "b"]:
			# Une impasse ou une route de campagne : le trottoir s'arrête là.
			var here: Array = net.at_node[st[end]]
			if here.size() < 2 or here.any(func(o: int) -> bool: return net.streets[o].rural):
				continue
			for k in 16:
				var s := k * 0.25 if end == "a" else float(st.length) - k * 0.25
				for side: float in [1.0, -1.0]:
					var p := net.point_at(i, s) + StreetNet.left_of(net.dir_at(i, s)) * side * (StreetNet.half_at(st, s) + 1.5)
					if not w.terrain.is_wet(p) and city.layer_at(p).is_empty():
						slits[st[end]] = true
	check(slits.is_empty(), "trottoirs continus aux carrefours (%s)" % ", ".join(slits.keys()))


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
	# Une place qui se libère sous ses yeux reste vide ; hors de l'écran, elle se regarnit.
	var gap: int = parked.cars.keys()[0]
	var gone: Vehicle = parked.cars[gap]
	parked.cars.erase(gap)
	remove.call(gone)
	var was := ViewFrame.seen
	var home := Vector2(parked.slots[gap][0], parked.slots[gap][1])
	ViewFrame.seen = func(q: Vector2) -> bool: return q.distance_to(home) < 3.0
	for k in 40:
		parked.update(0.6, here, vehicles)
	var held := not parked.cars.has(gap)
	ViewFrame.seen = func(_q: Vector2) -> bool: return false
	for k in 40:
		parked.update(0.6, here, vehicles)
	ViewFrame.seen = was
	check(held and parked.cars.has(gap), "rien ne se gare d'un coup sous les yeux du joueur")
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
	check(not old.is_empty() and old.player.look.outfit == Player.LOOK.outfit and old.player.look.neck == Player.LOOK.neck and old.impound.is_empty(), "partie d'avant : tenue de départ, consigne vide")
	# Étape 20 : qui portait la tenue de départ d'avant reçoit la nouvelle ; une tenue achetée est gardée.
	var was := {"skin": "#f6c8a4", "shirt": "#5ec4b6", "pants": "#4b5a86", "hair": "#5a3a2a", "hair_style": "short", "hair_base": "short", "scale": 1.0, "backpack": "#ff8f7a"}
	check(SaveManager._look(was) == Player.LOOK, "ancienne tenue de départ → nouvelle")
	# Étape 21 : pareil pour la tenue de l'étape 20 ; une tenue achetée depuis garde ses habits, avec le nouveau visage.
	var was20 := {"skin": "#f0bd94", "shirt": "#5ec4b6", "pants": "#4668a6", "hair": "#7a4527", "hair_style": "short", "hair_base": "short", "backpack": "#f0805c",
		"outfit": "jacket", "coat": "#2fae9f", "under": "#f3ead8", "under_pattern": "stripe", "shoes": "#d2473a", "legs": "cuff", "footwear": "sneaker", "iris": "#6b8f3a"}
	var same := SaveManager._look(was20)
	check(same.head == Player.LOOK.head and same.hair_style == Player.LOOK.hair_style and same.skin == Player.LOOK.skin and same.coat == Player.LOOK.coat and same.outfit == "jacket" and same.under_pattern == "stripe", "tenue de l'étape 20 → celle du nouveau héros")
	check(SaveManager._look({"outfit": "tank", "shirt": "#e4ded0", "pants": "#33466a", "hair_style": "short", "hair_base": "short", "shoes": "#6a4a32", "skin": "#dba47c"}) == Player.LOOK, "premier héros de l'étape 21 → le nouveau")
	was20.outfit = "suit"
	var suited := SaveManager._look(was20)
	check(suited.outfit == "suit" and suited.head == Player.LOOK.head and suited.skin == Player.LOOK.skin and not suited.has("backpack"), "tenue achetée à l'étape 20 → gardée, nouveau visage, sans le sac à dos de départ")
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
				if id != "" and not CharacterModel.has_piece("%s_%s_%s" % [k, id, h]):
					bad.append("pièce %s_%s_%s" % [k, id, h])
	for id: String in SALON.ids("hair"):
		if not CharacterModel.has_piece("hair_" + String(CharacterModel.HAIR_ALIAS.get(id, id))):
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
	check(player.wardrobe.has(["top", 6, 15]) and player.wardrobe.has(["pants", 1, 10]) and player.wardrobe.has(["shoes", 0, 8]), "la tenue de départ est dans la garde-robe")
	var menu := ClothesMenu.new()
	root.add_child(menu)
	await process_frame
	menu.open_salon("Salon", player)
	menu._step("hair", 1)
	check(menu.result().hair_base == "masses" and menu.trial().hair_base == "short", "coupe essayée, pas encore payée")
	menu._buy("hair")
	check(menu.result().hair_base == "short" and menu._money == 15, "coupe payée")
	menu._step("dye", 1)
	menu._buy("dye")
	check(menu._money == 15 and menu.result().hair == Player.LOOK.hair, "pas assez d'argent : pas de couleur")
	menu.close()
	menu.open_face(player)
	menu._step("head", 1)
	check(menu.result().head == "h" and menu.face_mode and not menu._pick.has("hair"), "le visage se change sans payer ; la coupe reste au coiffeur")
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
	check(button.call("ui_accept") == JOY_BUTTON_B and button.call("ui_cancel") == JOY_BUTTON_A and Controls.pad("confirm") == "A",
		"Switch : validation sur « A » (à droite), retour sur « B »")
	check(Controls.pad("action") == "X" and Controls.pad("jump") == "B", "Switch : action sur « X » (en haut), saut sur « B » (en bas)")
	Controls.setup("playstation")
	check(button.call("ui_accept") == JOY_BUTTON_A and button.call("ui_cancel") == JOY_BUTTON_B, "PlayStation : validation sur Croix, retour sur Rond")
	check(button.call("action") == JOY_BUTTON_Y and Controls.pad("action") == "Triangle", "Triangle : monter en voiture et agir")
	check(button.call("jump") == JOY_BUTTON_A and Controls.pad("jump") == "Croix", "Croix : sauter")
	check(button.call("weapon_next") == JOY_BUTTON_LEFT_SHOULDER, "L1 : changer d'arme")
	check(button.call("sprint") == JOY_BUTTON_LEFT_STICK, "clic du stick gauche : courir")
	var trigger := InputMap.action_get_events("attack").filter(func(e): return e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_RIGHT)
	check(trigger.size() == 1, "R2 : frapper")
	# Un clic du stick lance la course, elle tient sans rien appuyer, et s'arrête quand on lâche le stick.
	Input.action_press("move_right")
	await physics_frame
	check(not Controls.running(), "stick poussé : on marche")
	Input.action_press("sprint")
	await physics_frame
	var on := Controls.running()
	Input.action_release("sprint")
	for i in 40:
		await physics_frame
		on = on and Controls.running()
	check(on, "un clic du stick : on court tant qu'on le pousse")
	Input.action_release("move_right")
	for i in 60:
		await physics_frame
		await process_frame
		Controls.running()
		OS.delay_msec(12)
	check(not Controls.running(), "stick lâché : la course s'arrête")
	Controls.setup()


## Étape 39 : la vue devance le personnage en douceur, le soleil reste sur le côté, les scènes composées
## laissent passer tout le monde, et l'écran se vide quand il n'a rien à dire.
## Étape 39, témoin 2 : les durées décidées avec le porteur, et ce qui ne dépend pas de l'écran.
## (Le tout dans le vrai jeu, avec les boutons : tools/preview/gestures_run.gd.)
func _test_gestures() -> void:
	const G := preload("res://data/gestures.gd")
	const WEAPONS := preload("res://data/weapons.gd").WEAPONS
	var sum := func(d: Dictionary) -> float: return d.open + d.sit + d.close
	check(is_equal_approx(sum.call(G.BOARD), 0.7), "monter en voiture : 0,7 s")
	check(is_equal_approx(sum.call(G.BOARD_CHASED), 0.5), "monter en étant poursuivi : 0,5 s")
	for id: String in G.RELOAD:
		var shots: int = G.RELOAD[id].size
		check(shots > 0 and Player.reload_time(id) > 0.5 and Player.reload_time(id) < 3.0, "%s se recharge en un temps raisonnable" % id)
		check(WEAPONS.has(id) and WEAPONS[id].has("ammo_pack"), "%s a des munitions" % id)
	var p := Player.new()
	root.add_child(p)
	p.give_weapon("pistol", 20)
	p.weapon = "pistol"
	check(p.loaded("pistol") == 12 and p.loaded("bat") == -1, "le pistolet est chargé, la batte ne se charge pas")
	for i in 12:
		p.spend("pistol")
	check(p.loaded("pistol") == 0 and int(p.ammo.pistol) == 8, "vide, les huit autres balles sont dans la poche")
	p.step_reload(0.06, true)
	check(p.reload_t >= 0.0 and p.reload_empty, "vide, il recharge de lui-même, même en courant")
	var t := 0.0
	while p.reload_t >= 0.0 and t < 5.0:
		p.step_reload(0.02, true)
		t += 0.02
	check(absf(t - Player.reload_time("pistol")) < 0.05 and p.loaded("pistol") == 8, "huit balles après %.2f s" % t)
	p.spend("pistol")
	check(p.loaded("pistol") == 7, "sept")
	p.ammo.pistol = 20
	p.step_reload(G.RELOAD_AFTER + 0.1, false)
	p.step_reload(0.02, false)
	check(p.reload_t >= 0.0 and not p.reload_empty, "au calme, il complète son arme")
	p.step_reload(0.02, true)
	check(p.reload_t < 0.0 and p.loaded("pistol") == 7, "se mettre à courir interrompt, sans rien perdre")
	p.start_reload("pistol")
	p.weapon = "fists"
	p.step_reload(0.02, false)
	check(p.reload_t < 0.0, "changer d'arme aussi")
	# Assis au volant il est plus petit et incliné : en descendant, il reprend sa taille et se tient droit.
	p.model.basis = Basis(Vector3.RIGHT, 0.4).scaled(Vector3.ONE * 0.96)
	p.show_facing()
	check(p.model.scale.is_equal_approx(Vector3.ONE * CharacterModel.SCALE) and p.model.basis.y.normalized().is_equal_approx(Vector3.UP), "descendu de voiture, il a sa vraie taille")
	p.queue_free()
	# L'arme sort d'un geste et se range à sa place.
	var m := CharacterModel.new(Npc.random_look(RandomNumberGenerator.new()))
	root.add_child(m)
	m.supple = true
	var a := m.gestures()
	m.set_weapon("fists")
	a.set_owned(["fists", "bat", "pistol"])
	m.set_weapon("pistol")
	m.animate(0.0, 0.02)
	check(m.weapon != "pistol" and not a.in_hand(), "l'arme n'apparaît pas d'un coup dans la main")
	for i in 20:
		m.animate(0.0, 0.02)
	check(m.weapon == "pistol" and a.in_hand(), "il l'a sortie")
	m.set_weapon("bat")
	for i in 40:
		m.animate(0.0, 0.02)
	check(m.weapon == "bat" and a._slot_ids.hip == "pistol", "le pistolet est revenu à la ceinture")
	m.queue_free()


## Étape 40 : la figurine du héros, ses coups, sa posture, tomber et se relever, son foulard.
## Étape 40, morceau 2 : payer, ramasser, porter, forcer… et les objets qui répondent (portes, coffres, caisse, barrière).
## Le reste des gestes (étape 40, morceau 4) : ce qui bouge existe, revient à sa place, et ne change pas le jeu.
func _test_daily() -> void:
	const G := preload("res://data/gestures.gd")
	for id: String in ["safe_0", "safe_door_0", "wardrobe_0", "wardrobe_leaf_0", "wardrobe_leaf_1", "fitting_0", "curtain_0", "umbrella_0", "umbrella_top_0",
			"scissors_0", "scissors_1", "phone_1", "vault_handwheel_0"]:
		check(PlantKit.has(id) and not PlantKit.parts(id).is_empty(), "%s est modelé" % id)
	for id: String in ["boat_step", "climb_out", "phone_click", "safe_wheel", "cupboard", "blanket", "scissors", "curtain", "umbrella_open", "whistle", "chain", "shutter",
			"pump", "can_bounce", "ladder"]:
		check(ResourceLoader.exists("res://assets/sounds/%s.wav" % id), "son %s" % id)
	# Culasse, pompe, barillet, verrou : la pièce bouge au coup et revient pile à sa place.
	for id: String in ["pistol", "revolver", "smg", "shotgun", "sniper"]:
		var m := CharacterModel.new(Player.LOOK)
		m.supple = true
		root.add_child(m)
		m.set_weapon(id)
		for i in 60:
			m.animate(0.0, 1.0 / 60.0)
		check(m.moving != null, "%s : une pièce mobile" % id)
		var rest := m.moving.transform
		m.attack("gun")
		var far := 0.0
		for i in 60:
			m.animate(0.0, 1.0 / 60.0)
			far = maxf(far, m.moving.transform.origin.distance_to(rest.origin) + m.moving.transform.basis.x.distance_to(rest.basis.x) + m.moving.transform.basis.y.distance_to(rest.basis.y))
		check(far > 0.008, "%s : elle bouge (%.3f)" % [id, far])
		# (Le barillet, lui, tourne d'un cran : un sixième de tour, il retombe sur la même forme.)
		var turned := rest.basis.y.angle_to(m.moving.transform.basis.y)
		check(m.moving.transform.origin.distance_to(rest.origin) < 0.002 if id != "revolver" else absf(turned - TAU / 6.0) < 0.01, "%s : elle revient" % id)
		m.free()
	# À vélo et en trottinette, à l'arrêt : un pied par terre, ni au-dessus, ni dedans.
	for style: String in ["velo", "trottinette"]:
		var v := Vehicle.new({"id": "essai_" + style, "kind": "extra", "style": style, "color": "#b8322e", "x": 0.0, "y": 0.0, "heading": 0.0})
		root.add_child(v)
		v.occupied = true
		v.model.set_driver(Player.LOOK)
		for i in 60:
			v.model.sync(v, 1.0 / 60.0)
		var d := v.model.driver_figure()
		check(v.model._foot > 0.99 and v.model.body.rotation.x < -0.05, "%s : à l'arrêt il penche et pose un pied" % style)
		var sole: float = (d.shin_l.global_transform * Vector3(0, -CharacterModel.SHIN, 0)).y - v.model.global_position.y
		check(absf(sole) < 0.12, "%s : la semelle au sol (%.0f cm)" % [style, sole * 100.0])
		v.speed = 4.0
		for i in 40:
			v.model.sync(v, 1.0 / 60.0)
		check(v.model._foot < 0.01, "%s : en roulant, les deux pieds en place" % style)
		v.free()
	# Au ralenti, un moteur tremble d'un rien ; une électrique, non.
	for style: String in ["berline", "foudre"]:
		var v := Vehicle.new({"id": "essai_" + style, "kind": "extra", "style": style, "color": "#b8322e", "x": 0.0, "y": 0.0, "heading": 0.0})
		root.add_child(v)
		v.occupied = true
		v.model._puff_t = 0.0
		v.model._idle(v, 1.0 / 60.0)
		check((v.model.puffs > 0) == (style == "berline"), "%s : %s" % [style, "le pot fume" if style == "berline" else "pas de pot"])
		v.free()
	# Fumigène : de la main au sol, deux rebonds, et il reste là où le nuage compte.
	var fx := Effects.new()
	root.add_child(fx)
	var box := Node3D.new()
	var hits := [0]
	var goal := Vector3(6, 0, 0)
	fx.can(box, Vector3(0, 1.4, 0), goal, 3.0, func(_k: int) -> void: hits[0] += 1)
	var high := 0.0
	for i in 90:
		fx._process(1.0 / 60.0)
		high = maxf(high, box.position.y)
	check(hits[0] == 2 and high > 1.6 and high < 3.5, "il vole en cloche et rebondit deux fois")
	check(box.position.y < 0.08 and Vector2(box.position.x, box.position.z).distance_to(Vector2(6, 0)) < 0.8, "il s'arrête là où il fume (%.2f m)" % Vector2(box.position.x, box.position.z).distance_to(Vector2(6, 0)))
	fx.free()
	# Un banc : sa place change d'un coup dans le jeu ; à l'écran, il y va à reculons depuis là où on le voyait.
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	if not npcs.seats.is_empty():
		var st: Dictionary = npcs.seats[0]
		var n: Npc = null
		for k: Npc in npcs.npcs:
			if k.state == Npc.State.WALK and n == null:
				n = k
		if n:
			n.pos2 = st.pos + Vector2.from_angle(st.facing) * 0.9
			n.glide.snap(n.pos2, st.facing)
			n.seen = true
			var from: Vector2 = n.glide.pos
			npcs._sit(n, 0, 9.0)
			check((n.glide.pos + Vector2(n.slip.x, n.slip.y)).distance_to(from) < 0.01, "banc : aucun saut à l'image où il s'assoit")
			n.slip_t = 1.0
			npcs._leave_seat(n)
			check((n.glide.pos + Vector2(n.slip.x, n.slip.y)).distance_to(st.pos) < 0.01, "banc : ni quand il se lève")
	npcs.free()
	# Dans une boutique, les semelles sont sur le plancher : ni dessous, ni au-dessus. Les hangars sont de plain-pied.
	var sunk := []
	for it: Dictionary in w.interiors:
		if it.def.get("shell", false):
			continue
		var mid := (it.inner as Rect2).get_center()
		var boards: float = w.base_at(it.door_outside) + (HeistView.FLOOR if not it.def.has("hangar") else 0.15)
		var gap := w.feet_at(mid) + 0.05 - boards
		if gap < -0.01 or gap > 0.09:
			sunk.append("%s %.2f" % [it.def.id, gap])
	check(sunk.is_empty(), "les pieds sur le plancher des boutiques %s" % [sunk])
	# À la barre, sur le pont : rien au-dessus de sa tête, et ses mains sur la roue.
	for style: String in VehicleModel.BOATS:
		var b := VehicleModel.new(Color.WHITE, style)
		root.add_child(b)
		b.set_boat({"color": "#ffffff"})
		b.set_driver(Player.LOOK)
		var d := b.driver_figure()
		for i in 12:
			d.animate(0.0, 0.05)
		var shell := {}
		var hull: MeshInstance3D = b._hull
		if hull == null:
			# (Le jet-ski : on le chevauche, il n'y a ni pont ni roue.)
			b.queue_free()
			continue
		for si in hull.mesh.get_surface_count():
			for v: Vector3 in hull.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var key := Vector2i(floori(v.x / 0.2), floori(v.z / 0.2))
				shell[key] = maxf(shell.get(key, -9.0), v.y)
		var over := -9.0
		for x in range(-2, 2):
			for z in range(-2, 3):
				over = maxf(over, shell.get(Vector2i(floori(d.position.x / 0.2) + x, floori(d.position.z / 0.2) + z), -9.0))
		check(over < d.position.y + 1.3, "%s : à la barre, rien au-dessus de sa tête (%.2f)" % [style, over - d.position.y])
		if VehicleModel.BOATS[style].has("helm"):
			var hand := (d.transform * d.body.transform * d.arm_r.transform * d.fore_r.transform * CharacterModel.HAND) - d.position
			check(Vector2(hand.x, hand.y).distance_to(VehicleModel.HELM) < 0.14, "%s : les mains à la roue (%s)" % [style, hand])
		b.free()
	# Empreintes : jamais plus que la réserve, rien en qualité basse.
	var g := GroundTouch.new(w)
	root.add_child(g)
	for i in GroundTouch.MAX + 30:
		g._put(Vector2(100 + i % 10, 90), 0.0, Vector2(0.3, 0.2), Color(0, 0, 0, 0.4), 4.0, 0.0)
	check(g.multimesh.visible_instance_count == GroundTouch.MAX, "empreintes : %d au plus" % GroundTouch.MAX)
	g.on = false
	var before := g._next
	g._put(Vector2(100, 90), 0.0, Vector2(0.3, 0.2), Color(0, 0, 0, 0.4), 4.0, 0.0)
	check(g._next == before, "aucune en qualité basse")
	g.free()


func _test_hand_work() -> void:
	const G := preload("res://data/gestures.gd")
	for id: String in G.TASK:
		var a: Array = G.TASK[id]
		check(a.size() == 3 and FigureTasks.length_of(id) > 0.1, "%s a son élan, son action et son retour" % id)
		if not id in ["radio", "peek", "stretch", "admire", "halt", "fist"] + G.SCENE:
			check(a[0] <= 0.2 and FigureTasks.length_of(id) <= 0.75, "%s reste bref (%.2f s)" % [id, FigureTasks.length_of(id)])
	var m := CharacterModel.new(Player.LOOK)
	m.supple = true
	root.add_child(m)
	m.vital().calm = false
	var h := m.hands()
	var run := func(sec: float, speed := 0.0) -> void:
		for i in int(sec * 60.0):
			m.animate(speed, 1.0 / 60.0)
	run.call(0.4)
	check(h.quiet(), "rien à faire : ses mains sont libres")
	# La main touche une seule fois, au bon moment ; coupé, ce qui devait être fait l'est quand même.
	var hits := [0]
	var tick := func() -> void: hits[0] += 1
	h.begin("pay", Vector3.INF, tick, 0.8)
	run.call(0.2)
	check(hits[0] == 0 and h.busy(), "il cherche ses billets")
	run.call(0.6)
	check(hits[0] == 1 and not h.busy(), "les billets sont posés une fois, puis la main retombe")
	h.begin("mask", Vector3.INF, tick, 0.85)
	run.call(0.05)
	h.stop()
	check(hits[0] == 2 and h.what == "", "coupé net, le masque est mis quand même")
	h.begin("grab")
	h.then("receive")
	run.call(FigureTasks.length_of("grab") + 0.1)
	check(h.what == "receive", "un geste attend la fin du précédent")
	h.stop()
	# Une caisse dans les bras : les deux mains dessus, à l'arrêt comme en marchant.
	for speed: float in [0.0, 6.4]:
		var worst := 0.0
		for i in 50:
			h.crate = SmugglingView.hold_at().origin
			m.animate(speed, 1.0 / 60.0)
			if i > 20:
				for side: float in [-1.0, 1.0]:
					var arm: Node3D = m.fore_r if side > 0.0 else m.fore_l
					var hand: Vector3 = m.body.global_transform.affine_inverse() * (arm.global_transform * CharacterModel.HAND)
					worst = maxf(worst, absf(absf(hand.z) - h.crate_half) + maxf(0.0, absf(hand.x - h.crate.x) - 0.2))
		check(worst < 0.09, "les mains tiennent la caisse à %.1f m/s (écart %.0f cm)" % [speed, worst * 183.0])
	h.crate = Vector3.INF
	run.call(0.3)
	# Forcer : le pied-de-biche sort, sert, disparaît.
	h.work = "pry"
	run.call(0.4)
	check(h._bar != null and h._bar.visible and h.busy(), "le pied-de-biche est dans ses mains")
	h.work = ""
	run.call(0.4)
	check(not h._bar.visible and not h.busy(), "puis rangé")
	# Sac de butin : il grossit et tient dans le dos.
	m.set_loot(1.0)
	run.call(0.1)
	check(is_equal_approx(m.loot_size, 1.0), "le sac est sur son dos")
	m.set_loot(0.0)
	m.queue_free()
	# Les habitants refaits tombent, restent un instant à terre et se relèvent à l'heure dite.
	var n := CharacterModel.new(Npc.LOOKS.WALKERS[0])
	root.add_child(n)
	check(n.alive and n.role == "lady", "la passante a son rôle")
	var left := 1.2
	var most := 0.0
	while left > 0.0:
		left -= 1.0 / 60.0
		var k := n.vital().floor_step(1.0 / 60.0, true, left, false)
		n.animate(0.0, 1.0 / 60.0, k)
		most = maxf(most, k)
	check(most >= 1.0 and n.vital().lying < 0.05, "assommée 1,2 s : au sol, puis debout pile (reste %.2f)" % n.vital().lying)
	n.queue_free()
	# Coffres de voiture.
	for style: String in ["berline", "citadine", "taxi", "cabriolet", "police", "camionnette"]:
		var v := VehicleModel.new(Color.RED, style)
		root.add_child(v)
		check(v.has_boot(), "%s : un coffre qui s'ouvre" % style)
		var car := Vehicle.new({"id": "t", "kind": "extra", "style": style, "color": "#ff0000", "x": 0.0, "y": 0.0, "heading": 0.0})
		v.pop_boot()
		var wide := 0.0
		for i in 90:
			v._sync_boot(car, 1.0 / 60.0)
			wide = maxf(wide, absf((v._pivots.boot as Node3D).rotation.z))
		check(wide > 1.0 and v.boot_shut and absf((v._pivots.boot as Node3D).rotation.z) < 0.01, "%s : ouvert en grand puis refermé" % style)
		car.free()
		v.free()
	for sound: String in ["skid_shoe", "till", "radio", "vault_open", "boom_gate", "boot_close"]:
		check(ResourceLoader.exists("res://assets/sounds/%s.wav" % sound), "le son %s existe" % sound)


## Les armes contre le corps, pose après pose (la planche complète : tools/preview/weapon_lab.gd).
func _test_weapons_held() -> void:
	var worst := func(m: CharacterModel, body: Array, id: String, most: Dictionary) -> void:
		if m._held == null or m.weapon != id:
			return
		var c: Dictionary = BodyProbe.crossing(m, body, m._held, id, true)
		for part: String in c:
			if c[part] > most.get("cm", 0.0):
				most.cm = c[part]
				most.part = part
	var says := func(most: Dictionary) -> String:
		return "%.1f cm%s" % [most.get("cm", 0.0), " dans : " + String(most.part) if most.has("part") else ""]
	# Le héros : au repos, en marche, en courant, en visant ou en frappant, puis en la rangeant.
	var m := CharacterModel.new(Player.LOOK)
	m.supple = true
	root.add_child(m)
	m.vital().calm = false
	for i in 20:
		m.animate(0.0, 0.0167)
	var body := BodyProbe.parts(m)
	for id: String in ["bat", "wrench", "knife", "pistol", "revolver", "smg", "shotgun", "sniper"]:
		var a := m.gestures()
		a.set_owned(["fists", id])
		var most := {}
		m.set_weapon(id)
		for i in 150:
			m.animate(0.0 if i < 70 else 6.4 if i < 110 else 9.4, 0.0167)
			if i % 4 == 0:
				worst.call(m, body, id, most)
		check(most.get("cm", 0.0) <= 4.0, "%s : sortie et portée sans traverser le corps (%s)" % [id, says.call(most)])
		most = {}
		if id in CharacterModel.GUNS:
			a.aiming = true
			for i in 60:
				if i == 40:
					a.kick(id)
				m.animate(0.0 if i < 30 else 5.0, 0.0167)
				if i % 3 == 0:
					worst.call(m, body, id, most)
			a.aiming = false
		else:
			m.attack("melee", false, INF)
			for i in 44:
				m.animate(0.0, 0.0167)
				worst.call(m, body, id, most)
		check(most.get("cm", 0.0) <= 6.0, "%s : %s sans traverser le corps (%s)" % [id, "viser" if id in CharacterModel.GUNS else "frapper", says.call(most)])
		for i in 30:
			m.animate(0.0, 0.0167)
		m.set_weapon("fists")
		for i in 40:
			m.animate(0.0, 0.0167)
		if FigureActs.place_of(id) != "":
			most = {}
			for p: String in a._slots:
				if a._slot_ids[p] == id:
					for i in 60:
						m.animate(0.0 if i < 20 else 6.4, 0.0167)
						if i % 6 == 0:
							var c: Dictionary = BodyProbe.crossing(m, body, a._slots[p], id, false)
							for part: String in c:
								if c[part] > most.get("cm", 0.0):
									most.cm = c[part]
									most.part = part
			check(most.get("cm", 0.0) <= 4.0, "%s : rangée sans traverser le corps (%s)" % [id, says.call(most)])
	m.free()
	# Agents et bandes : les mêmes gestes, ils sortent leur arme au lieu de l'avoir d'un coup en main.
	for one: Array in [["officer", "pistol"], ["officer", "taser"], ["member", "bat"], ["member", "knife"]]:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var look: Dictionary = Npc.LOOKS.officer(3, NpcManager.POLICE_LOOK) if one[0] == "officer" else Npc.LOOKS.member(r, Npc.LOOKS.LAPINS)
		var n := CharacterModel.new(look)
		root.add_child(n)
		for i in 20:
			n.animate(0.0, 0.0167)
		var solid := BodyProbe.parts(n)
		var most := {}
		n.set_weapon(one[1])
		var out := 0.0
		while (n._held == null or n.weapon != one[1]) and out < 1.0:
			n.animate(0.0, 0.0167)
			out += 0.0167
		check(out > 0.03 and out <= 0.25, "%s : l'arme sort d'un geste (%.2f s)" % [one[1], out])
		for i in 90:
			if i == 50:
				n.attack("gun" if one[1] in CharacterModel.GUNS else "melee")
			n.animate(0.0 if i < 30 else 4.0, 0.0167)
			if i % 3 == 0:
				worst.call(n, solid, one[1], most)
		check(most.get("cm", 0.0) <= 6.0, "%s dans une autre main : rien ne traverse le corps (%s)" % [one[1], says.call(most)])
		n.set_weapon("")
		for i in 40:
			n.animate(0.0, 0.0167)
		check(n._held == null or n.weapon == "fists", "%s : rangée quand il renonce" % one[1])
		n.free()


## Tous les personnages (étape 40, morceau 3) : chacun a son rôle, ses pièces et son poids ; la garde-robe entière existe.
func _test_people() -> void:
	const G := preload("res://data/gestures.gd")
	const CLOTHES := preload("res://data/clothes.gd")
	const SALON := preload("res://data/salon.gd")
	var L := Npc.LOOKS
	var r := RandomNumberGenerator.new()
	r.seed = 40
	var all := {}
	for name: String in L.NAMED:
		all[name] = L.NAMED[name]
	for i in L.WALKERS.size():
		all["passant témoin %d" % i] = L.WALKERS[i]
	for i in 12:
		for gang: String in L.GANGS:
			all["%s %d" % [gang, i]] = L.member(r, L.GANGS[gang])
		all["agent %d" % i] = L.officer(i, L.POLICE)
		all["douanier %d" % i] = L.officer(i, L.CUSTOMS)
		all["docker %d" % i] = L.docker(i)
		all["marin %d" % i] = L.member(r, L.SAILORS[i % L.SAILORS.size()])
		all["marché %d" % i] = L.worker(r, "apron", ["sunhat", "scarf"][i % 2])
	for i in 200:
		all["passant %d" % i] = L.random(r)
	var lost := {}
	var no_role := []
	var heavy := []
	var total := 0
	CharacterModel.strays.clear()
	for name: String in all:
		var look: Dictionary = all[name]
		if not G.ROLES.has(String(look.get("role", ""))):
			no_role.append(name)
		var m := CharacterModel.new(look)
		var tris := 0
		var wanted := m.pieces.duplicate()
		for n: String in wanted:
			if not PlantKit.has(n):
				lost[n] = name
			for part: Dictionary in PlantKit.parts(n):
				tris += (part.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for expr: String in CharacterModel.EXPRESSIONS:
			for n: String in m._face_parts(expr):
				if not CharacterModel.has_piece(n):
					lost[n] = name
		total += tris
		if tris > 15000:
			heavy.append("%s %d %s" % [name, tris, wanted])
		m.free()
	check(no_role.is_empty(), "chacun a un rôle : posture et petits gestes %s" % [no_role])
	check(lost.is_empty(), "aucune pièce ne manque %s" % [lost])
	check(heavy.is_empty(), "personne au-dessus de 15 000 triangles %s" % [heavy])
	check(total / all.size() < 13000, "un habitant pèse %d triangles en moyenne (%d habitants)" % [total / all.size(), all.size()])
	# Toute la garde-robe et tout le salon, sur les trois silhouettes et les sept visages.
	lost.clear()
	for body: String in SALON.ids("body"):
		var base := Player.LOOK.duplicate(true)
		base.body = body
		for sec: Dictionary in CLOTHES.SECTIONS:
			for i in sec.models.size():
				var look := CLOTHES.apply(base, sec.id, i, 0)
				var m := CharacterModel.new(look)
				for n: String in m.pieces:
					if not PlantKit.has(n):
						lost[n] = "%s %s" % [sec.id, sec.models[i][0]]
				if sec.id == "hat" and i > 0:
					check(m.pieces.any(func(n): return String(n).begins_with("hair_" + sec.models[i][0])), "le chapeau « %s » se porte" % sec.models[i][1])
				m.free()
	for h: String in SALON.ids("head"):
		for sec_id: String in ["eyes", "brows", "mouth", "beard"]:
			for id: String in SALON.ids(sec_id):
				if id != "" and not CharacterModel.has_piece("%s_%s_%s" % [sec_id, id, h]):
					lost["%s_%s_%s" % [sec_id, id, h]] = "visage"
		for id: String in ["bandana", "carnival"]:
			if not CharacterModel.has_piece("mask_%s_%s" % [id, h]):
				lost["mask_%s_%s" % [id, h]] = "masque"
	for id: String in SALON.ids("hair"):
		if not CharacterModel.has_piece("hair_" + String(CharacterModel.HAIR_ALIAS.get(id, id))):
			lost["hair_" + id] = "coupe"
	check(lost.is_empty(), "la garde-robe et le salon sont complets %s" % [lost])
	check(CharacterModel.strays.is_empty(), "chaque matière a sa couleur %s" % [CharacterModel.strays.keys()])
	# Chaque rôle : une posture qui tient, et des petits gestes qui bougent puis reviennent, les pieds au sol.
	var dull := []
	var adrift := []
	for role: String in G.ROLES:
		var look := Player.LOOK.duplicate(true)
		look.role = role
		if role == "customs":
			look.torch = true
		var m := CharacterModel.new(look)
		root.add_child(m)
		var life := m.vital()
		life.calm = false
		for i in 60:
			m.animate(0.0, 0.0167)
		var hands := func() -> Array:
			return [m.fore_l.global_position, m.fore_r.global_position, m.fore_l.global_transform * Vector3(0, -0.17, 0), m.fore_r.global_transform * Vector3(0, -0.17, 0), m.head.global_transform * Vector3(0.3, 0.2, 0), m.shin_r.global_transform * Vector3(0, -0.18, 0)]
		for act: String in G.ROLES[role].idle:
			if not G.IDLE.has(act):
				dull.append(act)
				continue
			var rest: Array = hands.call()
			life.calm = true
			life.begin(act)
			var moved := 0.0
			var d: Array = G.IDLE[act]
			for i in int((d[0] + d[1] + d[2]) * 60.0) + 40:
				m.animate(0.0, 0.0167)
				var now: Array = hands.call()
				for k in now.size():
					moved = maxf(moved, (now[k] as Vector3).distance_to(rest[k]))
				var sole := 9.0
				for shin: Node3D in [m.shin_l, m.shin_r]:
					for at: Vector3 in FigureLife.SOLE:
						sole = minf(sole, (m.global_transform.affine_inverse() * (shin.global_transform * at)).y)
				if sole < -0.03 or sole > 0.06:
					adrift.append("%s/%s %.3f" % [role, act, sole])
			life.calm = false
			for i in 30:
				m.animate(0.0, 0.0167)
			if moved < 0.03:
				dull.append("%s/%s" % [role, act])
		m.queue_free()
	check(dull.is_empty(), "chaque petit geste existe et se voit %s" % [dull])
	check(adrift.is_empty(), "les pieds restent au sol %s" % [adrift.slice(0, 6)])


## Dans chaque véhicule fermé, aucune coiffure ni aucun chapeau ne traverse le toit ou les vitres, tout droit comme en virage.
func _test_under_roof() -> void:
	const MAKE := preload("res://tools/make_cabins.gd")
	var bad := []
	var stale := []
	var closed := 0
	for style: String in preload("res://data/vehicles.gd").STYLES:
		var m := VehicleModel.new(Color.WHITE, style)
		root.add_child(m)
		var planes := MAKE.measure(m)
		if str(planes) != str(VehicleModel.CABINS.get(style, [])):
			stale.append(style)
		if not planes.is_empty():
			closed += 1
			var top := _shell_of(m)
			for hat: String in ["masses", "afro", "bun", "sunhat", "bowler", "police", "cap"]:
				var look: Dictionary = Player.LOOK.duplicate(true)
				look.hair_style = hat
				m.set_driver(look)
				var d := m.driver_figure()
				for turn: float in [0.0, 1.0, -1.0]:
					d.steer = turn
					for i in 12:
						d.animate(0.0, 0.05)
					var n := _over_shell(m, d, top)
					if n > 40:
						bad.append("%s %s %d : %d points" % [style, hat, int(turn), n])
		m.queue_free()
	check(closed >= 17, "%d véhicules fermés mesurés" % closed)
	check(stale.is_empty(), "assets/models/cabins.gd est à jour (sinon : tools/make_cabins.gd) %s" % [stale])
	check(bad.is_empty(), "rien ne dépasse du toit ni des vitres %s" % [bad.slice(0, 8)])


## Hauteur de la carrosserie vue d'en haut, par case de 4 cm.
func _shell_of(m: VehicleModel) -> Dictionary:
	const CELL := 0.04
	var top := {}
	var inv := m.body.global_transform.affine_inverse()
	for mi: MeshInstance3D in m.body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var t := inv * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			for k in range(0, idx.size(), 3):
				var p0 := t * vs[idx[k]]
				var p1 := t * vs[idx[k + 1]]
				var p2 := t * vs[idx[k + 2]]
				if maxf(p0.y, maxf(p1.y, p2.y)) < 0.9:
					continue
				var w := maxi(1, ceili(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / (CELL * 0.6)))
				for x in w + 1:
					for y in w + 1 - x:
						var q := p0 + (p1 - p0) * (float(x) / w) + (p2 - p0) * (float(y) / w)
						var key := Vector2i(floori(q.x / CELL), floori(q.z / CELL))
						top[key] = maxf(top.get(key, -1.0), q.y)
	return top


## Points de la tête du conducteur au-dessus de la carrosserie, une fois tassés comme à l'écran (figure_move.gdshaderinc).
func _over_shell(m: VehicleModel, d: CharacterModel, top: Dictionary) -> int:
	const CELL := 0.04
	var inv := m.body.global_transform.affine_inverse()
	var n := 0
	for mi: MeshInstance3D in d.head.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := inv * mi.global_transform
		var pts := CharacterModel.points_of(mi.mesh)
		for i in range(0, pts.size(), 2):
			var v := pts[i]
			for w: Vector4 in d._walls:
				var way := Vector3(w.x, w.y, w.z)
				v -= way * maxf(0.0, v.dot(way) - w.w) * 0.95
			var q := t * v
			var h := -1.0
			var least := 9.0
			for k in 9:
				var one: float = top.get(Vector2i(floori(q.x / CELL) + k % 3 - 1, floori(q.z / CELL) + k / 3 - 1), -1.0)
				h = maxf(h, one)
				least = minf(least, one)
			# Toit plat : à fleur, c'est déjà trop ; au bord d'une vitre raide, la mesure est moins fine.
			n += 2 * int(q.y > (least - 0.01 if h - least < 0.05 else h + 0.03))
	return n


func _test_hero() -> void:
	const G := preload("res://data/gestures.gd")
	const WEAPONS := preload("res://data/weapons.gd").WEAPONS
	const CLOTHES := preload("res://data/clothes.gd")
	var m := CharacterModel.new(Player.LOOK)
	m.supple = true
	root.add_child(m)
	var tris := 0
	for n: String in m.pieces:
		for part: Dictionary in PlantKit.parts(n):
			tris += (part.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(tris > 6000 and tris <= 15000, "le héros tient en %d triangles" % tris)
	var life := m.vital()
	life.calm = false
	for i in 60:
		m.animate(0.0, 0.0167)
	# En roulade, il roule sur le sol : ni la tête, ni le dos, ni les pieds ne passent dessous. (Les pans du foulard
	# sont du tissu : ils s'étalent, on ne les compte pas.)
	var under := 9.0
	for k in 41:
		m.roll = k / 40.0
		m.animate(0.0, 0.0125)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh and mi.is_visible_in_tree() and not "neck_tails" in str(mi.mesh.get_meta("made_of", [])):
				for at: Vector3 in CharacterModel.points_of(mi.mesh):
					under = minf(under, (mi.global_transform * at).y - m.global_position.y)
	m.roll = 0.0
	check(under > -0.05, "roulade : rien ne passe sous le sol (au plus bas %.3f m)" % under)
	for i in 60:
		m.animate(0.0, 0.0167)
	# Debout ou blessé, ses semelles sont posées sur le sol : ni dedans, ni en l'air.
	for hurt: float in [0.0, 1.0]:
		life.wounded = hurt
		var low := 9.0
		var high := -9.0
		for i in 150:
			m.animate(0.0, 0.0167)
			if i > 70:
				var sole := 9.0
				for shin: Node3D in [m.shin_l, m.shin_r]:
					for at: Vector3 in FigureLife.SOLE:
						sole = minf(sole, (m.body.transform * ((shin.get_parent() as Node3D).transform * (shin.transform * at))).y)
				low = minf(low, sole)
				high = maxf(high, sole)
		check(low > -0.01 and high < 0.015, "%s : ses pieds touchent le sol (de %.3f à %.3f)" % ["blessé" if hurt > 0.0 else "debout", low, high])
	life.wounded = 0.0
	for i in 60:
		m.animate(0.0, 0.0167)
	# Les coups : ils partent à l'appui, portent vite, tiennent la pose, et n'empêchent jamais d'enchaîner.
	for id: String in ["fists", "wrench", "bat", "knife"]:
		check(FigureActs.lands_after(id) <= 0.14 and FigureActs.lands_after(id) < WEAPONS[id].cooldown, "%s : le coup porte en %.2f s" % [id, FigureActs.lands_after(id)])
		check(float(G.BLOW[id][2]) >= 0.2, "%s : la pose se tient assez pour se lire" % id)
	var tip := func(right: bool) -> Vector3:
		var fore: Node3D = m.fore_r if right else m.fore_l
		return m.global_transform.affine_inverse() * (fore.global_transform * Vector3(0, -CharacterModel.FORE, 0))
	var sides := []
	var moves := {}
	for blow in 8:
		m.attack("melee")
		moves[m.acts.brawl.move] = true
		check(m.swing > 0.0, "le bouton répond tout de suite")
		var t := 0.0
		while t < FigureActs.lands_after("fists") + 0.05:
			m.animate(0.0, 0.0083)
			t += 0.0083
		var far: Vector3 = tip.call(true) if tip.call(true).x > tip.call(false).x else tip.call(false)
		sides.append(tip.call(true).x > tip.call(false).x)
		check(far.x > 0.45 and absf(far.z) < 0.32, "%s : le poing part droit devant lui (%.2f, %.2f)" % [m.acts.brawl.move, far.x, far.z])
		for i in 70:
			m.animate(0.0, 0.0083)
		# En garde : les deux poings devant lui, au menton, et il reprend sa posture plus tard.
		var l: Vector3 = tip.call(false)
		var r: Vector3 = tip.call(true)
		check(m.swing == 0.0 and minf(l.x, r.x) > 0.2 and minf(l.y, r.y) > 0.55 and m.acts.brawl.up() > 0.9, "puis il reste en garde, poings levés")
	check(sides[0] != sides[1] and sides[1] != sides[2], "une gauche, une droite")
	check(moves.size() >= 3, "les coups varient : %s" % ", ".join(moves.keys()))
	for i in 60 * 3:
		m.animate(0.0, 0.0167)
	check(m.acts.brawl.quiet() and m.arm_r.scale.is_equal_approx(Vector3.ONE), "la bagarre finie, il baisse les poings (%s, %.2f, %s)" % [m.acts.brawl.quiet(), tip.call(true).y, m.arm_r.scale])
	# Les coups forts, et ce que l'autre encaisse : chacun à sa façon, puis il se redresse.
	for id: String in FigureBrawl.DATA.HEAVY:
		m.acts.brawl.next = id
		m.acts.brawl._tell = 1.0
		m.attack("melee", true)
		check(m.acts.brawl.move == id, "coup fort : %s" % id)
		for i in 80:
			m.animate(0.0, 0.0167)
	for where: String in ["face", "side", "belly", "chin"]:
		life.hit(Vector2(1, 0), 0.5, where, 1.0)
		var most := 0.0
		for i in 90:
			m.animate(0.0, 0.0167)
			most = maxf(most, absf(m.head.rotation.x) + absf(m.head.rotation.y) + absf(m.head.rotation.z) + absf(m.body.rotation.z))
		check(most > 0.35 and not life.reeling(), "touché (%s) : il l'encaisse (%.2f) puis se redresse" % [where, most])
	for i in 60 * 3:
		m.animate(0.0, 0.0167)
	# À l'arrêt, il vit mais ne bouge pas de place.
	life.calm = true
	var acted := {}
	var drift := 0.0
	for i in 60 * 100:
		m.animate(0.0, 0.0167)
		acted[life.waiting()] = true
		drift = maxf(drift, Vector2(m.body.position.x, m.body.position.z).length())
	check(acted.size() >= 4 and drift < 0.05, "à l'arrêt : %d gestes d'attente, sans dériver (%.3f)" % [acted.size() - 1, drift])
	life.begin("scarf")
	for i in 20:
		m.animate(0.0, 0.0167)
	check(life.waiting() == "scarf", "il resserre son foulard")
	for i in 9:
		m.animate(6.4, 0.0167)
	check(life.waiting() == "", "dès qu'il marche, le geste s'arrête")
	# Regard : les yeux d'abord, la tête ensuite, jamais plus loin que le cou ne le permet.
	life.calm = false
	for i in 60:
		m.animate(0.0, 0.0167)
	life.look_at = m.to_global(Vector3(1.0, 1.0, -4.0))
	for i in 3:
		m.animate(0.0, 0.0167)
	var eyes := absf(m.gaze.x)
	for i in 60:
		m.animate(0.0, 0.0167)
	check(eyes > 0.008 and absf(m.gaze.x) < eyes, "les yeux partent avant la tête")
	var turned := m.head.rotation.y + m.body.rotation.y
	check(turned > 0.7 and turned <= deg_to_rad(G.GAZE_TURN) + 0.05, "la tête suit (%.0f°)" % rad_to_deg(turned))
	life.look_at = Vector3.INF
	# Un coup reçu : il part dans le sens du choc, grimace, et se remet.
	life.hit(Vector2(-1, 0), 0.5)
	var back := 0.0
	for i in 12:
		m.animate(0.0, 0.0167)
		back = maxf(back, m.body.rotation.z)
	check(back > 0.12 and m.expression == "pain", "il encaisse (%.2f)" % back)
	for i in 60:
		m.animate(0.0, 0.0167)
	check(absf(m.body.rotation.z) < 0.08 and m.expression == "", "il se remet")
	# Renversé 1,6 s : il tombe vite, et il est debout au moment où l'on reprend la main.
	for stun: float in [1.6, 0.9]:
		var left := stun
		var flat := INF
		var t := 0.0
		while left > 0.0:
			left -= 0.0167
			t += 0.0167
			var k := life.floor_step(0.0167, left > 0.0, maxf(left, 0.0), false)
			m.animate(0.0, 0.0167, k)
			if k >= 1.0:
				flat = minf(flat, t)
		check(flat < 0.25 and life.lying < 0.08, "à terre en %.2f s, relevé pile à temps (%.2f)" % [flat, life.lying])
		life.floor_step(0.1, false, 0.0, true)
	m.queue_free()
	# Le foulard est à lui : garde-robe seulement, et s'il l'enlève il reste enlevé.
	check(not CLOTHES.SECTIONS.any(func(s): return s.id == "neck") and CLOTHES.at_home().any(func(s): return s.id == "neck"), "le foulard ne se vend pas")
	var bare := CLOTHES.apply(Player.LOOK, "neck", 0, 0)
	var kept := SaveManager._look(JSON.parse_string(JSON.stringify(bare)), 17)
	check(CLOTHES.current(kept, "neck")[0] == 0 and CLOTHES.current(CLOTHES.apply(kept, "neck", 1, 0), "neck")[0] == 1, "foulard enlevé puis renoué")
	check(SaveManager._look(JSON.parse_string(JSON.stringify(Player.LOOK)), 17) == Player.LOOK, "le héros se relit tel quel")
	# Les parties d'avant : le héros de départ devient le nouveau ; ce qu'on a choisi reste.
	var was := {"skin": "#e9b48b", "shirt": "#5ec4b6", "pants": "#4668a6", "hair": "#63402a", "hair_style": "short", "hair_base": "short", "scale": 1.0,
		"outfit": "jacket", "coat": "#2fae9f", "under": "#f3ead8", "under_pattern": "stripe", "shoes": "#d2473a", "legs": "cuff",
		"head": "h", "eyes": "grown", "iris": "#5f7f94", "brows": "grown", "mouth": "smirk", "beard": "stubble"}
	check(SaveManager._look(was, 17) == Player.LOOK, "partie d'avant : le héros de départ devient le nouveau")
	var mine := was.duplicate()
	mine.merge({"hair_base": "afro", "hair_style": "afro", "outfit": "hoodie", "shirt": "#a83f3f"}, true)
	mine.erase("coat")
	var same := SaveManager._look(mine, 17)
	check(same.hair_base == "afro" and same.head == "h" and same.beard == "stubble" and same.outfit == "hoodie" and same.pants == "#4668a6" and same.neck == Player.LOOK.neck, "partie d'avant : coupe, visage et habits choisis restent")


func _test_witness() -> void:
	var cam := CameraRig.new()
	root.add_child(cam)
	await process_frame
	var walk := func(vel: Vector2, seconds: float, at: Vector2) -> Array:
		var worst := 0.0
		for i in int(seconds * 60.0):
			var was := cam.focus
			at += vel / 60.0
			cam.follow(at, vel, "foot", 0.0, 1.0 / 60.0)
			worst = maxf(worst, (cam.focus - was - vel / 60.0).length() * 60.0)
		return [at, cam.focus - at, worst]
	cam.snap(Vector2(500, 500))
	var res: Array = walk.call(Vector2.ZERO, 1.0, Vector2(500, 500))
	res = walk.call(Vector2(6.4, 0), 0.3, res[0])
	check(absf(res[1].x) < 0.7, "un petit pas ne déplace pas le cadre (%.2f m)" % res[1].x)
	res = walk.call(Vector2(6.4, 0), 2.5, res[0])
	check(res[1].x > 1.5 and res[1].x < 6.0, "en marchant vers l'est, on voit plus loin devant (%.1f m)" % res[1].x)
	var there: float = res[1].x
	res = walk.call(Vector2(-6.4, 0), 0.25, res[0])
	check(res[1].x > there * 0.6, "un demi-tour bref ne fait pas basculer le cadre")
	res = walk.call(Vector2(-6.4, 0), 2.5, res[0])
	check(res[1].x < -1.5 and res[2] < 14.0, "vers l'ouest il passe devant de l'autre côté, sans à-coup (%.1f m, %.1f m/s au plus)" % [res[1].x, res[2]])
	res = walk.call(Vector2.ZERO, 3.0, res[0])
	check(res[1].length() < 0.4, "à l'arrêt, le personnage revient au centre")
	cam.steady = true
	res = walk.call(Vector2(6.4, 0), 2.0, res[0])
	check(absf(res[1].x) < 0.7, "au combat, le cadre reste sur le personnage")
	cam.free()
	# Le soleil reste sur le côté (il en change vers 13 h) et ne saute pas d'une minute à l'autre.
	var last := SkyLight.azimuth_at(7.0)
	var calm := true
	for i in range(1, 12 * 60):
		var a := SkyLight.azimuth_at(7.0 + i / 60.0)
		calm = calm and absf(angle_difference(deg_to_rad(a), deg_to_rad(last))) < deg_to_rad(3.0)
		last = a
	check(calm, "le soleil glisse sans saut toute la journée")
	# Les scènes composées sont là, entières, et personne ne s'y cogne.
	var scenes := {}
	for p: Dictionary in ZONE.props:
		if p.has("scene"):
			scenes[p.scene] = int(scenes.get(p.scene, 0)) + 1
	for s: Dictionary in preload("res://data/compositions.gd").SCENES:
		check(scenes.get(s.id, 0) == s.props.size(), "scène « %s » entière (%d objets)" % [s.id, scenes.get(s.id, 0)])
		for p: Dictionary in s.props:
			check(p.type != "piece" or PlantKit.has(p.model), "scène « %s » : %s a un modèle" % [s.id, p.get("model", p.type)])
	var E: GDScript = preload("res://data/economy.gd")
	check(absf(E.sign_offset({"at": 0.5, "width": 1.6}).x) >= 2.6, "la pancarte « à vendre » laisse voir la porte")
	# En pleine santé et sans rien faire, les cœurs et les raccourcis s'effacent ; blessé, les cœurs reviennent.
	var g := Gauges.new()
	root.add_child(g)
	for i in 60 * 5:
		g._process(1.0 / 60.0)
	check(g._hearts_a == 0.0 and g._cross_a == 0.0 and g.bottom() == 0.0, "tranquille : rien à l'écran en haut à gauche")
	g.health = 70.0
	for i in 60:
		g._process(1.0 / 60.0)
	check(g._hearts_a == 1.0, "blessé : les cœurs reviennent")
	g.recall()
	for i in 30:
		g._process(1.0 / 60.0)
	check(g._cross_a == 1.0, "on s'en sert : les raccourcis reviennent")
	g.free()
	# Les effets s'éteignent vite, et tout est rendu.
	var fx := Effects.new()
	root.add_child(fx)
	fx.star(Vector2.ZERO)
	for i in 9:
		fx._process(1.0 / 60.0)
	check(fx._live.is_empty(), "l'éclat d'un coup a disparu en 0,15 s")
	fx.twinkle(Vector2.ZERO)
	fx.blades(Vector2.ZERO)
	for i in 60:
		fx._process(1.0 / 60.0)
	check(fx._live.is_empty(), "paillettes et brins d'herbe s'éteignent")
	fx.free()


func _test_fixed_view() -> void:
	# Le stick montre où aller : un véhicule tout simple suit la direction, demi-tour compris.
	var drive := PointDrive.new()
	for want: float in [0.0, 0.7, -1.5, 3.0]:
		var heading := 0.0
		var speed := 0.0
		for i in 60 * 6:
			var out := drive.steer(1.0 / 60, Vector2.from_angle(want), 0.0, heading, speed)
			heading += float(out.get("pivot", 0.0)) * 2.7 / 60.0 * clampf(1.0 - speed / 6.0, 0.0, 1.0) + out.steer * clampf(speed / 6.0, 0.0, 1.0) * 1.6 / 60.0
			speed = move_toward(speed, maxf(0.0, out.throttle) * 14.0, 8.0 / 60.0)
		check(absf(angle_difference(heading, want)) < 0.12 and speed > 5.0, "stick vers %d° : il y va (%d°, %.0f km/h)" % [roundi(rad_to_deg(want)), roundi(rad_to_deg(heading)), speed * 3.6])
	check(drive.steer(0.1, Vector2.ZERO, 0.4, 0.0, 5.0) == {"throttle": 0.4, "steer": 0.0}, "stick lâché : tout droit, à la gâchette")
	# Une voiture ne tourne qu'en roulant (retour du porteur) : demi-tour au large, puis entre deux murs, en trois temps.
	for kind: String in ["puce", "berline", "depanneuse", "velo", "tracteur"]:
		for wall: float in [60.0, 4.2]:
			var car := Vehicle.new({"id": "demi", "style": kind, "x": 0.0, "y": 0.0, "heading": 0.0, "color": "#ffffff"})
			root.add_child(car)
			car.occupied = true
			if CarPhysics.fits(car):
				car.sim = CarPhysics.new(car)
			var sides := StaticBody3D.new()
			for way: float in [-1.0, 1.0]:
				var side := CollisionShape3D.new()
				var slab := BoxShape3D.new()
				slab.size = Vector3(80, 4, 1)
				side.shape = slab
				side.position.z = way * (wall + 0.5)
				sides.add_child(side)
			root.add_child(sides)
			await physics_frame
			var hand := PointDrive.new()
			var spot := 0.0
			var took := INF
			for i in 60 * 12:
				await physics_frame
				var was := car.heading
				var from := car.pos2
				var c := hand.steer(1.0 / 60, Vector2(-1, 0.02), 0.0, car.heading, car.speed, Vector2.ZERO, car.two_wheels)
				c.handbrake = false
				car.drive(1.0 / 60, c)
				if car.pos2.distance_to(from) < 0.004:
					spot += absf(angle_difference(was, car.heading))
				if absf(angle_difference(car.heading, PI)) < 0.2:
					took = i / 60.0
					break
			check(spot < 0.16 and took < (3.6 if wall > 9.0 else 11.0), "%s, demi-tour %s : %.1f s, jamais sur place (%.2f rad)" % [kind, "au large" if wall > 9.0 else "dans une ruelle", took, spot])
			car.queue_free()
			sides.queue_free()
			await physics_frame
	check(drive.steer(0.1, Vector2.from_angle(0.7), 0.0, 0.0, 30.0).throttle < -0.5, "virage serré à 108 km/h : il freine de lui-même")
	check(drive.steer(0.1, Vector2.from_angle(0.7), 0.0, 0.0, 8.0).throttle > 0.3, "le même à 29 km/h : il garde les gaz")
	check(drive.steer(0.1, Vector2.from_angle(0.1), 0.0, 0.0, 30.0).throttle > 0.9, "presque droit : il ne freine pas")
	# À pied : franc et droit (retour du porteur : « la tête est hyper lourde »).
	var stage := Node3D.new()
	root.add_child(stage)
	var h := Player.new()
	stage.add_child(h)
	await physics_frame
	var worst := [0.0, 0.0]
	var go := func(ticks: int, dir: Vector2, done: Callable) -> int:
		for i in ticks:
			await physics_frame
			h.walk(1.0 / 60, dir, false, false)
			h.glide.step(h.pos2, h.facing)
			h.glide.snap(h.pos2, h.facing)
			h.show_facing()
			h.model.animate(h.speed(), 1.0 / 60)
			# Inclinaison du sommet de la tête par rapport à la verticale, et hauteur de la tête.
			var up: Vector3 = h.model.head.global_transform.basis.y.normalized()
			worst[0] = maxf(worst[0], rad_to_deg(up.angle_to(Vector3.UP)))
			if done.call():
				return i + 1
		return ticks
	var never := func() -> bool: return false
	h.facing = 0.0
	var ticks: int = await go.call(30, Vector2.RIGHT, func() -> bool: return h.vel2.x > Player.WALK * 0.98)
	check(ticks <= 9, "départ : à pleine vitesse en %d ms" % roundi(ticks * 16.7))
	await go.call(30, Vector2.RIGHT, never)
	ticks = await go.call(30, Vector2.LEFT, func() -> bool: return absf(angle_difference(h.facing, PI)) < 0.15)
	check(ticks <= 11, "demi-tour : retourné en %d ms" % roundi(ticks * 16.7))
	for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		await go.call(14, dir, never)
	ticks = await go.call(30, Vector2.ZERO, func() -> bool: return h.vel2.length() < 0.05)
	check(ticks <= 9, "arrêt net en %d ms" % roundi(ticks * 16.7))
	check(worst[0] < 6.0, "la tête reste droite dans les virages (%.1f° au plus)" % worst[0])
	# … mais souple (retour suivant : « hyper raide ») : en ligne droite, il se dandine et rebondit.
	await go.call(30, Vector2.DOWN, never)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	var turns := 0.0
	for i in 40:
		var was: float = h.model.phase
		await go.call(1, Vector2.DOWN, never)
		turns += h.model.phase - was
		var at: Vector3 = h.model.head.global_position
		var spot := Vector2(at.x - h.pos2.x, at.y) / (CharacterModel.HEAD_TOP * CharacterModel.SCALE)
		lo = lo.min(spot)
		hi = hi.max(spot)
	var span := (hi - lo) * 100.0
	check(span.x > 3.0 and span.x < 11.0, "en marchant, il se dandine (%.1f %% de sa taille)" % span.x)
	check(span.y > 2.0 and span.y < 7.0, "et rebondit à chaque pas (%.1f %%)" % span.y)
	var steps := turns / PI / (40.0 / 60.0)
	check(steps > 4.3 and steps < 5.7, "cinq pas par seconde (%.1f)" % steps)
	# Un virage s'arrondit : à 60°, le cap passe par au moins trois directions intermédiaires.
	var seen := 0
	for i in 12:
		await go.call(1, Vector2.DOWN.rotated(PI / 3), never)
		var left := absf(angle_difference(h.facing, Vector2.DOWN.rotated(PI / 3).angle()))
		if left > 0.05 and left < PI / 3 - 0.05:
			seen += 1
	check(seen >= 3, "un virage passe par %d directions intermédiaires" % seen)
	stage.queue_free()
	# Nager, plonger, sortir.
	var w := ZoneWorld.new(ZONE)
	var sea := Vector2.INF
	for y in range(200, 330, 4):
		if sea == Vector2.INF and w.sea_depth(Vector2(-100, y)) > 1.6:
			sea = Vector2(-100, y + 8)
	check(sea != Vector2.INF, "il y a de l'eau profonde devant la plage")
	var scene := Node3D.new()
	root.add_child(scene)
	var p := Player.new()
	scene.add_child(p)
	p.pos2 = sea
	var swim := func(frames: int, dir: Vector2) -> void:
		for i in frames:
			await physics_frame
			p.sea = w.sea_depth(p.pos2)
			p.walk(1.0 / 60, dir, false, false)
	await swim.call(30, Vector2.DOWN)
	check(p.swimming and not p.diving, "dans l'eau profonde, il nage")
	var from := p.pos2
	await swim.call(60, Vector2.LEFT)
	check(from.distance_to(p.pos2) > 1.8 and from.distance_to(p.pos2) < 4.0, "il avance en nageant (%.1f m en 1 s)" % from.distance_to(p.pos2))
	p.toggle_dive()
	await swim.call(60, Vector2.ZERO)
	check(p.diving and p.breath < Player.BREATH - 0.8, "sous l'eau, le souffle baisse (%.1f s)" % p.breath)
	p.breath = 0.01
	await swim.call(10, Vector2.ZERO)
	check(not p.diving and p.swimming, "à bout de souffle, il remonte")
	p.leave_water()
	check(not p.swimming, "sorti de l'eau, il marche")
	scene.queue_free()
	# Le bandeau des armes : poings compris, on choisit sans quitter la partie.
	var strip := WeaponStrip.new()
	root.add_child(strip)
	strip.open(["fists", "bat", "knife"], {}, "fists", [])
	strip.shift(1)
	var got := strip.pick()
	check(got in ["bat", "knife"], "bandeau : la case suivante est une autre arme (%s)" % got)
	strip.queue_free()
	# Tout ce qui se visite montre sa porte à la caméra.
	for it: Dictionary in ZONE.interiors:
		check(String(it.door.side) == "s", "« %s » : porte au sud, face à la caméra" % it.name)
	# Au sud de sa rue, une maison est de plain-pied : elle ne cache pas la rue.
	var low: Array = ZONE.buildings.filter(func(b): return b.get("low", false))
	check(low.size() > 150 and low.all(func(b): return WorldBuilder.storeys(b)[0] == 0 and WorldBuilder.storeys(b)[1] < 3.6), "%d maisons basses devant les rues" % low.size())


func _test_jump() -> void:
	var w := ZoneWorld.new(ZONE)
	check(w.colliders.all(func(c): return ZoneWorld.top_of(c) > 1.3 or c.tag != "building"), "on ne saute pas par-dessus une maison")
	var scene := Node3D.new()
	root.add_child(scene)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.8, 6.0)
	shape.shape = box
	shape.position = Vector3(3.0, 0.4, 0)
	wall.add_child(shape)
	scene.add_child(wall)
	var p := Player.new()
	p.footing = func(q: Vector2, h: float) -> float: return 0.8 if absf(q.x - 3.0) < 0.2 and absf(q.y) < 3.0 and h > 0.7 else 0.0
	scene.add_child(p)
	await physics_frame
	var go := func(frames: int, dir: Vector2, held: bool) -> float:
		var top := 0.0
		for i in frames:
			await physics_frame
			p.walk(1.0 / 60, dir, true, held)
			top = maxf(top, p.hop)
		return top
	var tall: float = await go.call(1, Vector2.ZERO, false)
	p.ask_jump()
	tall = await go.call(60, Vector2.ZERO, true)
	check(tall > 1.1 and tall < 1.5 and not p.jumping and p.hop == 0.0, "saut : il monte de %.2f m et retombe sur ses pieds" % tall)
	p.ask_jump()
	await go.call(3, Vector2.ZERO, true)
	var small: float = await go.call(50, Vector2.ZERO, false)
	check(small > 0.25 and small < tall * 0.7, "appui bref : petit saut (%.2f m)" % small)
	p.pos2 = Vector2.ZERO
	p.vel2 = Vector2.ZERO
	await go.call(80, Vector2.RIGHT, false)
	check(p.pos2.x < 2.6, "un muret arrête celui qui court (%.2f m)" % p.pos2.x)
	p.pos2 = Vector2(0.8, 0)
	p.vel2 = Vector2(6, 0)
	p.ask_jump()
	await go.call(50, Vector2.RIGHT, true)
	check(p.pos2.x > 3.6, "en sautant, il passe par-dessus (%.2f m)" % p.pos2.x)
	p.stun_time = 1.0
	p.ask_jump()
	var stuck: float = await go.call(20, Vector2.ZERO, true)
	check(stuck == 0.0, "à terre, on ne saute pas")
	scene.queue_free()


func _test_glide() -> void:
	# Deux tours à 1 m d'écart : à mi-chemin du tour, on le dessine au milieu.
	var g := Glide.new()
	var was := [Glide.tick, Glide.part]
	g.step(Vector2.ZERO, 0.0)
	Glide.tick += 1
	g.step(Vector2(1, 0), 1.0)
	Glide.part = 0.5
	g.show()
	check(g.pos.is_equal_approx(Vector2(0.5, 0)) and is_equal_approx(g.yaw, 0.5), "mouvement lissé : dessiné entre deux tours")
	Glide.part = 1.0
	g.show()
	check(g.pos.is_equal_approx(Vector2(1, 0)), "au bout du tour, il est à sa place")
	Glide.tick += 1
	g.step(Vector2(80, 0), 1.0)
	Glide.part = 0.1
	g.show()
	check(g.pos == Vector2(80, 0), "posé ailleurs : il y apparaît d'un coup, sans traverser la ville")
	# Passant lointain : un pas pour trois tours, étalé sur trois tours.
	Glide.tick += 1
	g.step(Vector2(83, 0), 1.0, 3)
	Glide.tick += 1
	Glide.part = 0.5
	g.show()
	check(g.pos.is_equal_approx(Vector2(81.5, 0)), "un pas sur trois tours avance régulièrement (%.2f)" % g.pos.x)
	Glide.tick = was[0]
	Glide.part = was[1]


## Le décor construit sur un autre cœur est le même que celui construit sur place.
func _test_decor_thread() -> void:
	if not WorldBuilder.threaded():
		return
	var w := ZoneWorld.new(ZONE)
	var at := Vector2(254, 186)
	var count := func(b: WorldBuilder) -> Dictionary:
		var out := {}
		for key: Vector2i in b._built:
			if b._tiles[key].mesh and b._rect_distance(b._tiles[key].rect, at) < 1.0:
				out[key] = (b._tiles[key].mesh.mesh as ArrayMesh).surface_get_array_len(0)
		return out
	var here := WorldBuilder.new(w)
	root.add_child(here.build())
	here.build_around(at)
	var aside := WorldBuilder.new(w)
	root.add_child(aside.build())
	var t0 := Time.get_ticks_msec()
	var worst := 0
	while (count.call(aside) as Dictionary).is_empty() and Time.get_ticks_msec() - t0 < 60000:
		var t1 := Time.get_ticks_usec()
		aside.update(at, 5000)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		await process_frame
	var a: Dictionary = count.call(here)
	var b: Dictionary = count.call(aside)
	check(not b.is_empty() and b.keys().all(func(k): return a[k] == b[k]), "décor construit sur un autre cœur : identique (%s, %s)" % [a, b])
	check(worst < 25000, "pendant ce temps, le jeu n'attend pas (%.1f ms au pire)" % (worst / 1000.0))
	aside.update(at, 5000)
	aside.close()
	check(aside._task < 0, "on quitte en plein travail : le constructeur s'arrête proprement")
	here.root.queue_free()
	aside.root.queue_free()


## Intérieurs en maison de poupée : chaque lieu a son ambiance, ses modèles existent, rien d'affiché ne gêne le
## passage, et les murs s'effacent du côté de la caméra seulement, sans jamais se replier.
func _test_rooms() -> void:
	const D := preload("res://data/rooms.gd")
	PlantKit._load()
	var known := PlantKit._models
	for name: String in D.THEMES:
		var t: Dictionary = D.THEMES[name]
		var list: Array = t.walls + t.tops + t.get("island", []) + t.get("counter", []) + [t.get("back", "rm_shelf_0"), t.get("cold", "rm_fridge_0")]
		check(list.all(func(m): return known.has(m)), "ambiance « %s » : tous ses modèles existent" % name)
		check(t.walls.all(func(m): return D.HANG.has(m)) and MeshKit.PATTERN.has(t.floor), "ambiance « %s » : murs et sol connus" % name)
	for m: String in D.HANG:
		var deep := 0.0
		for part: Dictionary in known[m]:
			for v: Vector3 in part.arrays[Mesh.ARRAY_VERTEX]:
				deep = maxf(deep, v.z)
		check(deep < 0.36, "%s : contre le mur (%.2f m)" % [m, deep])
	var w := ZoneWorld.new(load("res://data/city.gd").build())
	var b := WorldBuilder.new(w)
	root.add_child(b.build())
	# (La façade d'une grande salle n'a pas de pièce derrière elle : la salle est ailleurs, étape 41.)
	var shops := w.interiors.filter(func(it): return not it.def.has("hangar") and not it.def.get("shell", false))
	check(b.rooms.rooms.size() == shops.size() and shops.size() >= 19, "toutes les boutiques ont leur intérieur (%d)" % shops.size())
	var never := func(_k: int) -> float: return 1.0
	for r: Dictionary in b.rooms.rooms:
		var id := String(r.it.def.id)
		check(D.PLACES.has(id) or r.it.def.has("heist"), "%s : une ambiance choisie" % id)
		var t0 := Time.get_ticks_usec()
		b.rooms.compose(r)
		var spent := (Time.get_ticks_usec() - t0) / 1000.0
		var base: Mesh = r.parts.base
		var box := base.get_aabb()
		var rect: Rect2 = (r.rect as Rect2).grow(0.45)
		if r.it.def.has("hall"):
			# Le tambour de l'entrée dépasse au sud : c'est lui qui cache ceux qui passent la porte.
			rect = rect.grow_side(SIDE_BOTTOM, 2.1)
		check(rect.encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)), "%s : rien ne dépasse des murs" % id)
		b.rooms.place(r, b.root)
		check(r.pans.size() == 4 and r.walls.size() == 3, "%s : quatre côtés, façade à part (%.0f ms)" % [id, spent])
	# Vue de dedans, caméra au sud : le mur du sud s'efface, celui du nord reste ; dehors, tout revient.
	var bank: Dictionary = b.rooms.rooms.filter(func(r): return r.it.def.id == "mairie")[0]
	var c: Vector2 = bank.it.inner.get_center()
	for i in 90:
		b.rooms.update(c, bank.it, Vector2(0, 1), never, 1.0 / 60)
	var pan := func(o: Vector2) -> Dictionary: return bank.pans.filter(func(p): return p.out == o)[0]
	check(pan.call(Vector2(0, 1)).level == 0.0 and pan.call(Vector2(0, -1)).level == 1.0, "dedans : le mur côté caméra s'efface, celui du fond reste")
	check(bank.pans.all(func(p): return (p.node as Node3D).scale == Vector3.ONE and (p.wall == null or (p.wall as Node3D).scale == Vector3.ONE)), "aucun mur ne se replie")
	check(bank.lights.visible and b.rooms.indoors == 1.0, "dedans : les lampes de la pièce sont allumées")
	for i in 90:
		b.rooms.update(c + Vector2(0, 30), null, Vector2(0, 1), never, 1.0 / 60)
	check(bank.pans.all(func(p): return p.level == 1.0) and not bank.lights.visible and b.rooms.indoors == 0.0, "dehors : murs revenus, lampes éteintes")
	# De la rue, une boutique qui cache le joueur : ses murs deviennent transparents avec elle, tous ensemble.
	for i in 90:
		b.rooms.update(c + Vector2(0, -12), null, Vector2(0, 1), func(k: int) -> float: return 0.2 if k == int(bank.shop) else 1.0, 1.0 / 60)
	check(bank.pans.all(func(p): return is_equal_approx(p.level, 0.2)), "elle cache le joueur : ses quatre côtés sont transparents")
	for i in 90:
		b.rooms.update(c + Vector2(0, 400), null, Vector2(0, 1), never, 1.0 / 60)
	check(not bank.node.visible and bank.walls.values().all(func(n): return n.visible), "de loin : la pièce est cachée, ses murs restent")
	b.root.queue_free()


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
	check(p.air == 0.0 and p.tumble == 0.0, "il retombe et finit à plat")
	# Un grand vol, avec un tour complet : il finit à plat aussi (sinon l'image le laisse couché).
	Flight.launch(p, Vector2(8, 0), 8.0, 9.0)
	var turned := 0.0
	for i in 240:
		Flight.step(p, 1.0 / 60)
		turned = maxf(turned, absf(p.tumble))
	check(turned > 4.0 and p.tumble == 0.0, "après un tour complet (%.1f rad), il peut se relever" % turned)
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
## Quelqu'un qui réussit tous ses gestes du premier coup (HeistTouch) : renvoie les mains à donner aux casses.
func _sure_hands(t: HeistTouch) -> Dictionary:
	if t == null:
		return {"turn": 0.0, "press": false, "held": false}
	match t.kind:
		"dial":
			return {"turn": clampf((t.goal - t.value) * 14.0, -1.0, 1.0), "press": t.in_zone(), "held": false}
		"pick":
			return {"turn": 0.0, "press": t.in_zone(), "held": false}
	return {"turn": 0.0, "press": false, "held": t.value < t.goal}


func _test_heist_ladder() -> void:
	const D := preload("res://data/heists.gd")
	# Les gestes.
	for one: Array in [[HeistTouch.pick(3, 0.2), 12.0], [HeistTouch.dial(3, 3.0), 25.0], [HeistTouch.hold("drill", 8.0, 0.3), 11.0], [HeistTouch.hold("cut", 3.0, 0.3), 6.0]]:
		var t: HeistTouch = one[0]
		var time := 0.0
		var got := []
		while not got.has("done") and time < 60.0:
			var m := _sure_hands(t)
			got.append_array(t.step(1.0 / 60.0, m.turn, m.press, m.held))
			time += 1.0 / 60.0
		check(got.has("done") and time < one[1] and t.slips == 0, "geste « %s » réussi en %.1f s" % [t.kind, time])
	var bad := HeistTouch.pick(3, 0.2)
	bad.goal = 0.9
	check(bad.step(0.01, 0, true, false) == ["slip"] and bad.stuck > 0.0 and bad.step_at == 0, "appuyer hors du vert : raté, un instant perdu")
	var hot := HeistTouch.hold("drill", 8.0, 0.3)
	var said := []
	for i in 200:
		said.append_array(hot.step(1.0 / 60.0, 0, false, true))
	check(said.has("noise"), "tenir la perceuse à fond : elle chauffe et s'arrête")
	var code := HeistTouch.dial(4, 3.0, 1)
	check(code.step_at == 1, "le code de La Fouine donne le premier chiffre")

	# L'échelle : le gain, les étoiles et les protections montent ensemble.
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var heists := Heists.new(w, npcs)
	check(heists.order.size() == D.SITES.size() and D.ORDER.size() == D.SITES.size(), "sept coups, tous réglés dans data/heists.gd")
	var before := {}
	for id: String in D.ORDER:
		var site: Dictionary = heists.sites[id]
		var take := 0
		for sc: Dictionary in site.showcases:
			take += int(sc.value)
		for l: Dictionary in site.loot:
			take += int(l.value)
		check(absf(take - float(site.cfg.gain)) < site.cfg.gain * 0.25, "%s : environ %d € (%d ici)" % [id, site.cfg.gain, take])
		var now := {"level": site.level, "gain": take, "stars": RULES.CRIMES[site.crime].points, "facts": heists.facts(site).size()}
		if not before.is_empty() and now.level > before.level:
			check(now.gain > before.gain * 1.3 and now.stars >= before.stars and now.facts > before.facts - (2 if now.level == 4 else 0),
				"niveau %d : plus gros butin (%d €), plus de protections (%d)" % [now.level, now.gain, now.facts])
		before = now
	for k in range(2, 6):
		check(D.LEVELS[k].spot < D.LEVELS[k - 1].spot and D.LEVELS[k].green < D.LEVELS[k - 1].green, "niveau %d plus exigeant" % k)
	# Rondes, faisceaux, gardes : posés dans la boutique, sur du libre.
	for id: String in D.ORDER:
		var site: Dictionary = heists.sites[id]
		var inner: Rect2 = site.it.inner
		# (Les vigiles ouvrent les portes avec leur badge.)
		for k in ["staff_door", "sas_door"]:
			w.set_door(id + ":" + k, true)
		for r: Array in site.cfg.rounds:
			for i in r.size():
				var a := Heists.spot(site.origin, site.mirror, r[i])
				var b := Heists.spot(site.origin, site.mirror, r[(i + 1) % r.size()])
				check(inner.has_point(a) and w.clear_path(a, b, 0.3), "%s : la ronde passe (%s → %s)" % [id, r[i], r[(i + 1) % r.size()]])
		for k in ["staff_door", "sas_door"]:
			w.set_door(id + ":" + k, false)
		for g: Array in site.cfg.guards:
			check(not w.blocked(Heists.spot(site.origin, site.mirror, g), 0.3), "%s : garde posé au sol libre" % id)
		for l: Dictionary in site.lasers:
			check(inner.grow(0.1).has_point(l.a) and inner.grow(0.1).has_point(l.b), "%s : faisceau dans la salle" % id)
		if site.cfg.has("backup"):
			check(not w.blocked(Heists.spot(site.origin, site.mirror, site.cfg.backup), Player.RADIUS), "%s : on peut atteindre le groupe de secours" % id)

	# Un coup de bout en bout, la nuit, sans bruit, outils discrets : du niveau 1 au niveau 5.
	var night := {"on": true}
	heists.is_open = func(_h): return not night.on
	var player := Player.new()
	player.tools = ["picks", "cutter", "scope", "drill", "big_bag"]
	var place := {"in": null}
	var log := []
	var run := func(seconds: float) -> void:
		var t := 0.0
		while t < seconds:
			heists.hands = _sure_hands(heists.touch())
			log.append_array(heists.update(1.0 / 30.0, player, place.in))
			t += 1.0 / 30.0
	var spent := {"t": 0.0}
	var doing := func(what: String) -> bool:
		var c := heists._choice(player, place.in)
		if c.is_empty() or c.what != what or not c.can:
			print("    attendu %s, proposé %s" % [what, c])
			return false
		log.append_array(heists.act(player, place.in))
		var t := 0.0
		while not heists.work.is_empty() and t < 60.0:
			run.call(1.0 / 30.0)
			t += 1.0 / 30.0
		spent.t += t
		return t < 60.0
	# (Un vigile assommé dans l'embrasure d'une porte la tient ouverte : on passe.)
	var through := func(site: Dictionary, kind: String, from: Vector2) -> bool:
		player.pos2 = heists.door_rect(site, kind).get_center() + from
		return heists.door_open(site, kind) or doing.call("staff")
	for id: String in D.ORDER:
		var site: Dictionary = heists.sites[id]
		log.clear()
		spent.t = 0.0
		player.loot = {"jewels": 0, "cash": 0, "gold": 0}
		place.in = null
		player.pos2 = site.fuse
		run.call(0.2)
		check(site.guards.size() == site.cfg.rounds.size() + (1 if Infiltration.grand(site) else 0), "%s : %d vigile(s) de nuit" % [id, site.guards.size()])
		# (Ici on teste les serrures : les vigiles dorment ; tools/preview/heist_lab.gd vérifie qu'on peut les éviter.)
		for g: Npc in site.guards:
			g.state = Npc.State.KNOCKED
			g.timer = 9999.0
		var ok: bool = doing.call("fuse")
		spent.t = 0.0
		player.pos2 = site.street
		ok = doing.call("gate") and ok
		place.in = site.it
		if site.cfg.has("backup"):
			ok = through.call(site, "staff_door", Vector2(0, 0.8)) and ok
			ok = through.call(site, "tech_door", Vector2(-0.8, 0)) and ok
			check(spent.t < site.lv.power - 8.0, "%s : le temps d'ouvrir avant le groupe de secours (%.0f s sur %.0f)" % [id, spent.t, site.lv.power])
			player.pos2 = Heists.spot(site.origin, site.mirror, site.cfg.backup)
			ok = doing.call("backup") and ok
			ok = through.call(site, "sas_door", Vector2(0, 0.8)) and ok
			check(site.power_off > 100.0, "groupe de secours éteint : du temps devant soi")
		elif heists.has_door(site, "staff_door"):
			ok = through.call(site, "staff_door", Vector2(0, 0.8)) and ok
		if heists.has_door(site, "vault_door"):
			player.pos2 = heists.door_rect(site, "vault_door").get_center() + Vector2(0, 1.1)
			while not heists.door_open(site, "vault_door") and ok:
				var c := heists._choice(player, site.it)
				if c.what == "drill":
					log.append_array(heists.act(player, site.it))
				else:
					ok = doing.call(c.what) and ok
		for i in site.showcases.size():
			var r: Rect2 = site.showcases[i].rect
			player.pos2 = r.get_center() + (site.center - r.get_center()).normalized() * 1.0
			ok = doing.call("cut") and ok
		for l: Dictionary in site.loot:
			player.pos2 = l.pos
			ok = doing.call("grab") and ok
		check(ok and not site.alarm and not log.any(func(e): return e.kind == "alarm"), "%s : vidé sans une alarme (%.0f s de gestes)" % [id, spent.t])
		check(player.loot_total() > site.cfg.gain * 0.75, "%s : %d € dans le sac" % [id, player.loot_total()])
		check(heists.cooldowns[id] > (float(site.lv.days) - 0.4) * Heists.DAY and heists.done[id] == 1, "%s : vide pour %d jours" % [id, site.lv.days])

	# Être vu : une jauge, pas une alarme immédiate ; et rien derrière un mur.
	player.pos2 = Vector2(-2000, -2000)
	place.in = null
	for id: String in heists.cooldowns:
		heists.cooldowns[id] = 0.05
	run.call(0.2)
	check(heists.cooldowns.is_empty(), "quelques jours après, tout est remis")
	var q: Dictionary = heists.sites["banque_biscuit"]
	place.in = q.it
	player.pos2 = q.origin + Vector2(15.0, 7.6)
	run.call(0.05)
	var g0: Npc = q.guards[0]
	g0.pos2 = player.pos2 + Vector2(-3.0, 0.0)
	g0.facing = 0.0
	heists._patrol(q, g0, 0.3, player, [])
	check(q.heat > 0.1 and not q.alarm, "dans la lumière d'un vigile : la jauge monte, l'alarme attend")
	var blinds := heists._blinds(q)
	check(heists.sight(q, blinds, q.origin + Vector2(2.0, 8.0), -PI / 2.0, 7.0) < 2.0, "une cloison arrête le regard")
	# Faisceaux : bas, on le saute ; en marchant dedans, l'alarme.
	q.heat = 0.0
	for g: Npc in q.guards:
		g.state = Npc.State.KNOCKED
	var low: Dictionary = q.lasers.filter(func(l): return l.get("low", false))[0]
	player.pos2 = (low.a + low.b) / 2.0
	player.hop = 0.8
	var evs := []
	heists._lasers(q, player, true, evs)
	check(not q.alarm, "on saute au-dessus d'un faisceau bas")
	player.hop = 0.0
	heists._lasers(q, player, true, evs)
	check(q.alarm and q.shutter_t > 0.0, "on coupe le faisceau : alarme, et le rideau de fer va tomber")
	player.pos2 = q.origin + Vector2(15.0, 16.5)
	run.call(float(q.lv.shutter) + 0.3)
	check(q.shutter and not heists.door_open(q, "exit") and not heists.door_open(q, "gate"), "le rideau est tombé, l'entrée est fermée")
	player.pos2 = heists.door_rect(q, "exit").get_center() + Vector2(0, -1.0)
	player.tools = ["crowbar"]
	check(heists._choice(player, q.it).what == "lift", "on peut le relever de l'intérieur")
	heists.act(player, q.it)
	run.call(D.LIFT.crowbar + 0.2)
	check(not q.shutter and heists.door_open(q, "exit"), "rideau relevé : on sort")
	# Repérage de jour et tuyaux.
	night.on = false
	place.in = null
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1)
	heists.known.clear()
	place.in = q.it
	player.pos2 = q.origin + Vector2(15.0, 18.0)
	run.call(D.LOOK_TIME * 8.0)
	check(heists.knows(q, "lasers") and heists.knows(q, "shutter") and not heists.knows(q, "rounds"), "visite de jour : on repère tout, sauf les rondes")
	check(not q.alarm, "visiter ne dérange personne")
	check(heists.tip_price(q, "code") == 390 and heists.tip_price(heists.sites["coquillage"], "code") == -1, "le prix des tuyaux monte avec le niveau")
	heists.buy_tip(q, "code")
	heists.buy_tip(q, "rounds")
	player.pos2 = heists.door_rect(q, "staff_door").get_center() + Vector2(0, 0.8)
	check(heists._choice(player, q.it).get("label", "") == "Code" and heists.knows(q, "rounds"), "avec le code, la porte de service s'ouvre toute seule")
	var card := heists.card("banque_biscuit", player)
	check(card.level == 3 and card.facts.all(func(f): return f[1]) and card.need[1][1] == false, "la fiche du coup : tout est connu, il manque un outil")
	# De jour, trafiquer une vitrine sous les yeux de la bijoutière.
	var coq: Dictionary = heists.sites["coquillage"]
	place.in = null
	player.pos2 = coq.it.door_outside
	run.call(0.1)
	place.in = coq.it
	player.tools = ["cutter"]
	player.loot = {"jewels": 0, "cash": 0, "gold": 0}
	var case: Rect2 = coq.showcases[4].rect
	player.pos2 = case.get_center() + Vector2(0, 1.0)
	heists.act(player, coq.it)
	run.call(3.0)
	check(coq.alarm, "de jour, découper une vitrine se voit")
	# Sauvegarde v17.
	var mem := heists.memory()
	var parsed := SaveManager.parse(JSON.stringify({"version": 17, "zone": "port-mirabelle", "vehicles": [], "heists": mem, "player": {"x": 1, "y": 2, "facing": 0}}))
	check(parsed.heists.known.banque_biscuit == mem.known.banque_biscuit and parsed.heists.tips.banque_biscuit == ["code", "rounds"] and int(parsed.heists.done.perle) == 1,
		"repérages, tuyaux et coups réussis sauvegardés")
	parsed = SaveManager.parse(JSON.stringify({"version": 16, "zone": "port-mirabelle", "vehicles": [], "player": {"x": 1, "y": 2, "facing": 0}}))
	check(parsed.heists.known.is_empty(), "une partie v16 se relit")
	player.free()
	npcs.queue_free()


## Étape 41 : les salles plus grandes que leur façade, et l'infiltration des banques.
## Retours du porteur sur le film de l'étape 41 : à l'arrêt les pieds ne bougent plus, chaque chute est différente, on ne
## s'agglutine pas autour du joueur, et une alarme ou une explosion fait vraiment peur.
## Étape 42 : ce que l'audit a trouvé et qui ne doit pas revenir (le reste se joue dans tools/preview/repairs_run.gd).
func _test_repairs() -> void:
	const VEHICLES := preload("res://data/vehicles.gd")
	var scene := Node3D.new()
	root.add_child(scene)
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var npcs := NpcManager.new(world)
	scene.add_child(npcs)
	var player := Player.new()
	scene.add_child(player)
	player.pos2 = _nougat() + Vector2(6, 10.5)
	# Un piéton devant une voiture qui arrive : il la laisse passer, ou presse le pas s'il est déjà devant.
	var car := Vehicle.new({"id": "essai", "kind": "traffic", "style": "berline", "color": "#ffffff", "x": 0.0, "y": 0.0, "heading": 0.0})
	scene.add_child(car)
	car.place(player.pos2 + Vector2(-30, 0), 0.0)
	car.speed = 9.0
	npcs._rolling.assign([car])
	var n: Npc = npcs.npcs.filter(func(q: Npc) -> bool: return q.alive and q.state == Npc.State.WALK)[0]
	var ahead := car.pos2 + Vector2(9.0 * 1.1, 0)
	n.pos2 = ahead + Vector2(0, 3.0)
	check(npcs._mind_traffic(n, Vector2(0, -1.6), player) == 0.0, "un passant laisse passer la voiture avant de traverser")
	n.pos2 = ahead
	check(npcs._mind_traffic(n, Vector2(0, -1.6), player) > 1.5, "déjà devant elle, il presse le pas")
	n.pos2 = car.pos2 + Vector2(-7, 0)
	check(npcs._mind_traffic(n, Vector2(0, -1.6), player) == 1.0, "derrière elle, il marche comme avant")
	car.speed = 0.0
	n.pos2 = car.pos2 + Vector2(9, 3)
	check(npcs._mind_traffic(n, Vector2(0, -1.6), player) == 1.0, "une voiture arrêtée ne le retient pas")
	# Frôlé par le flanc : écarté. Pris par l'avant : renversé.
	for front: bool in [false, true]:
		car.speed = 8.0
		n.state = Npc.State.WALK
		n.stagger = 0.0
		n.doll = null
		n.pos2 = car.pos2 + (Vector2(VEHICLES.spec("berline").length / 2.0 + 0.1, 0) if front else Vector2(0, VEHICLES.spec("berline").width / 2.0 + 0.1))
		npcs._contacts(n, player)
		check((n.state == Npc.State.KNOCKED) == front, "touché par %s d'une voiture qui passe : %s" % ["l'avant" if front else "le flanc", "renversé" if front else "seulement écarté"])
	# Au fond d'un coin : après deux manœuvres pour rien, il recule plus longtemps, droit puis de l'autre côté.
	var point := PointDrive.new()
	var longest := 0.0
	var back := 0.0
	var locks := {}
	for i in 60 * 30:
		var c := point.steer(1.0 / 60, Vector2(0, 1), 0.0, 0.0, -0.5 if point._backing else 0.0)
		if point._backing:
			back += 1.0 / 60
			longest = maxf(longest, back)
			locks[signf(c.steer)] = true
		else:
			back = 0.0
	check(longest > 3.5 and locks.size() == 3, "coincé au fond d'un coin, la voiture recule %.1f s et essaie tout droit, à gauche et à droite" % longest)
	scene.free()


func _test_reactions() -> void:
	const LOOKS := preload("res://data/looks.gd")
	var scene := Node3D.new()
	root.add_child(scene)
	Ragdoll.world = null
	# Les pieds : huit secondes debout sans bouger, puis un demi-tour sur place.
	for who: String in ["", "melon", "police"]:
		var look: Dictionary = Player.LOOK.duplicate(true) if who == "" else (LOOKS.officer(3, LOOKS.POLICE) if who == "police" else LOOKS.member(RandomNumberGenerator.new(), LOOKS.GANGS.melon))
		var m := CharacterModel.new(look)
		m.supple = who == ""
		m.role = who
		scene.add_child(m)
		var slip := 0.0
		var worst := 0.0
		var before := []
		for i in 480:
			m.animate(0.0, 1.0 / 60.0)
			var now := [m.leg_l, m.leg_r].map(func(l: Node3D) -> Vector3: return (m.shin_l if l == m.leg_l else m.shin_r).global_transform * Vector3(0.0, -0.171, 0.0))
			if i > 40 and not m.feet.stepping():
				for k in 2:
					if not m.feet.raised(k):
						var d := Vector2(now[k].x - before[k].x, now[k].z - before[k].z).length()
						slip += d
						worst = maxf(worst, d)
			before = now
		check(slip < 0.02 and worst < 0.003, "%s à l'arrêt : les semelles ne glissent pas (%.1f mm en 8 s)" % ["le héros" if who == "" else who, slip * 1000.0])
		m.free()
	# Les chutes : six fois le même coup, six chutes différentes ; posé vite, rien sous le sol, les os gardent leur longueur.
	for how: String in ["fist", "bat", "car", "blast"]:
		var ends := []
		var long := 0.0
		var low := 9.0
		var stretch := 0.0
		for k in 6:
			var m := CharacterModel.new(LOOKS.random(RandomNumberGenerator.new()))
			scene.add_child(m)
			for i in 10:
				m.animate(0.0, 1.0 / 60.0)
			var d := m.vital().collapse(Vector3(4.0 if how in ["fist", "bat"] else 8.0, 0.0 if how in ["fist", "bat"] else 4.0, 0.0), how, Vector3.ZERO, 0.0, false)
			var t := 0.0
			while d.awake and t < 6.0:
				d.step(1.0 / 60.0)
				t += 1.0 / 60.0
			long = maxf(long, t)
			for i in Ragdoll.COUNT:
				low = minf(low, d.p[i].y)
			for b in Ragdoll.BONES.size():
				stretch = maxf(stretch, absf(d.p[Ragdoll.BONES[b][0]].distance_to(d.p[Ragdoll.BONES[b][1]]) / d._len[b] - 1.0))
			ends.append(d.p.duplicate())
			m.free()
		var alike := 9.0
		for a in ends.size():
			for b in range(a + 1, ends.size()):
				var gap := 0.0
				for i in Ragdoll.COUNT:
					gap += (ends[a][i] as Vector3).distance_to(ends[b][i]) / Ragdoll.COUNT
				alike = minf(alike, gap)
		check(alike > 0.08, "chute « %s » : jamais deux fois la même (au plus proche %.0f cm d'écart)" % [how, alike * 100.0])
		check(long < 3.2 and low > -0.03 and stretch < 0.2, "chute « %s » : posé en %.1f s, rien sous le sol (%.0f cm), membres entiers (%.0f %%)" % [how, long, low * 100.0, stretch * 100.0])
	# La bagarre à cinq contre un : deux au contact au plus, de part et d'autre, les autres en retrait.
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var npcs := NpcManager.new(world)
	scene.add_child(npcs)
	var player := Player.new()
	scene.add_child(player)
	player.pos2 = _nougat() + Vector2(6, 10.5)
	player.health = 100.0
	var band: Array = npcs.npcs.filter(func(q: Npc) -> bool: return q.alive and q.state == Npc.State.WALK).slice(0, 5)
	for i in band.size():
		var q: Npc = band[i]
		q.brave = true
		q.pos2 = player.pos2 + Vector2.from_angle(PI * 0.35 * i) * 4.0
		q.set_meta("arm", "fists")
		q.provoked = true
		q.state = Npc.State.FIGHT
		q.timer = 60.0
	var close := 0
	var crowded := 0
	var nearest := 9.0
	var blows := 0
	var frames := 0
	for i in 600:
		await physics_frame
		blows += npcs.update(1.0 / 60, player, [], false).filter(func(e): return e.npc in band and e.kind == "punch").size()
		player.health = 100.0
		if i < 180:
			continue
		frames += 1
		var ds := band.map(func(q: Npc) -> float: return q.pos2.distance_to(player.pos2))
		ds.sort()
		nearest = minf(nearest, ds[0])
		close = maxi(close, ds.filter(func(d: float) -> bool: return d < 2.4).size())
		for a: Npc in band:
			for b: Npc in band:
				if a.id_number() < b.id_number() and a.pos2.distance_to(b.pos2) < 0.75:
					crowded += 1
	check(blows >= 4, "à cinq contre un, ça cogne (%d coups en 10 s)" % blows)
	check(close <= 3 and nearest > 1.2, "deux ou trois au contact au plus (%d), personne collé au joueur (%.2f m)" % [close, nearest])
	check(crowded < frames / 5, "ils ne s'agglutinent pas (%d images serrées sur %d)" % [crowded, frames])
	# Un motard éjecté : créé à l'instant, il part du sol (pas de dessous), dans le sens du choc, et glisse sur plusieurs mètres.
	for q: Npc in band:
		q.pos2 += Vector2(0, -40)
	var biker := npcs.add_driver(player.pos2 + Vector2(1.5, 0), LOOKS.random(RandomNumberGenerator.new()), player.pos2, NpcManager.LINES.knocked, true)
	var start := biker.pos2
	npcs.knock_flight(biker, Vector2(6.0, 0.0), 3.6)
	var lowest := 9.0
	var highest := 0.0
	for i in 90:
		await physics_frame
		npcs.update(1.0 / 60, player, [], false)
		if biker.doll:
			for i_: int in Ragdoll.COUNT:
				lowest = minf(lowest, biker.doll.p[i_].y - biker.ground(world))
				highest = maxf(highest, biker.doll.p[i_].y - biker.ground(world))
	check(lowest > -0.1 and highest < 3.6 and biker.pos2.x - start.x > 1.5, "un motard éjecté part du sol (%.2f à %.2f m) et roule sur %.1f m" % [lowest, highest, biker.pos2.x - start.x])
	# La banque : on force la porte du personnel sous les yeux d'un garde, puis le coffre saute.
	for why: String in ["alarm", "blast"]:
		var bank := NpcManager.new(world)
		scene.add_child(bank)
		var heists := Heists.new(world, bank)
		heists.is_open = func(_h): return true
		var site: Dictionary = heists.sites["banque_plage"]
		player.pos2 = site.origin + Vector2(15.0, 8.6)
		var pace := {}
		var run := func(seconds: float) -> void:
			var t := 0.0
			while t < seconds:
				player.health = 100.0
				heists.update(1.0 / 30.0, player, site.it)
				bank.fright.update(1.0 / 30.0)
				t += 1.0 / 30.0
				for n: Npc in site.public + site.staff:
					var w: Array = pace.get_or_add(n, [n.pos2, 0.0, 0.0])
					w[1] = w[1] + 1.0 / 30.0 if n.model.hands().haste > 0.0 and n.pos2.distance_to(w[0]) < 0.25 else 0.0
					if w[1] == 0.0:
						w[0] = n.pos2
					w[2] = maxf(w[2], w[1])
		run.call(0.3)
		var public: Array = site.public.duplicate()
		check(public.size() >= 3, "banque : il y a du monde dans le hall (%d clients)" % public.size())
		var from := {}
		for g: Npc in site.guards:
			from[g] = g.pos2.distance_to(player.pos2)
		if why == "blast":
			site.charge = 0.01
		else:
			heists._alarm(site, player, [], "")
		run.call(0.7)
		var all: Array = public + site.staff
		var struck := all.filter(func(n: Npc) -> bool: return n.has_meta("fright") or n.state == Npc.State.KNOCKED or n.has_meta("fled"))
		check(site.alarm and struck.size() >= all.size() - 1, "%s : tout le monde réagit (%d sur %d)" % ["alarme" if why == "alarm" else "explosion", struck.size(), all.size()])
		var startled: Array = site.guards.filter(func(g: Npc) -> bool: return g.state == Npc.State.CHASE or g.state == Npc.State.KNOCKED)
		check(startled.size() == site.guards.size(), "les gardes sont en alerte (%d sur %d)" % [startled.size(), site.guards.size()])
		run.call(12.0)
		check(public.filter(func(n: Npc) -> bool: return n.visible and not n.has_meta("fright")).is_empty(), "le public est sorti ou se cache")
		var worst := 0.0
		for w: Array in pace.values():
			worst = maxf(worst, w[2])
		check(worst < 1.4, "personne ne court sur place contre un mur (%.1f s au pire)" % worst)
		var came: Array = site.guards.filter(func(g: Npc) -> bool: return g.pos2.distance_to(player.pos2) < minf(from[g] - 1.0, 6.0) or from[g] < 5.0)
		check(not came.is_empty(), "un garde au moins a couru sur le voleur (%s)" % ", ".join(site.guards.map(func(g: Npc) -> String: return "%.0f → %.0f m" % [from[g], g.pos2.distance_to(player.pos2)])))
		bank.free()
	scene.queue_free()


func _test_halls() -> void:
	const D := preload("res://data/heists.gd")
	const HALLS := preload("res://data/halls.gd")
	var w := ZoneWorld.new(ZONE)
	for id: String in HALLS.ORDER:
		var hall := w.halls.behind(id)
		check(hall.has("it") and hall.has("shell"), "%s : une façade en ville, une salle derrière" % id)
		if not hall.has("it"):
			continue
		var small := Vector2(hall.shell.def.w, hall.shell.def.h)
		check((hall.rect as Rect2).size.x * (hall.rect as Rect2).size.y > small.x * small.y * 3.0, "%s : au moins trois fois plus grand dedans (%d m² contre %d)" % [
			id, int((hall.rect as Rect2).get_area()), int(small.x * small.y)])
		check(w.halls.street(hall.entry) == hall.street and w.halls.at(hall.street) == -1, "%s : on ressort dans sa rue" % id)
		check(not w.blocked(hall.landing, Player.RADIUS) and not w.blocked(hall.porch, Player.RADIUS), "%s : porche et palier libres" % id)
		check(w.interior_at(hall.landing) == hall.it and w.interior_at((hall.rect as Rect2).get_center()) == hall.it, "%s : dedans dès le palier" % id)
	check(w.halls.street(Vector2(12, 34)) == Vector2(12, 34) and not w.halls.together(Vector2(12, 34), w.halls.list[0].entry), "en ville, on est là où l'on est")

	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var heists := Heists.new(w, npcs)
	var clock := {"night": false}
	heists.is_open = func(_h): return not clock.night
	var player := Player.new()
	var log := []
	var run := func(seconds: float, inside) -> void:
		var t := 0.0
		while t < seconds:
			heists.hands = _sure_hands(heists.touch())
			log.append_array(heists.update(1.0 / 30.0, player, inside))
			t += 1.0 / 30.0
	var site: Dictionary = heists.sites["banque_plage"]
	var spy := heists.spy
	var doing := func(what: String) -> bool:
		var c := heists._choice(player, site.it)
		if c.is_empty() or c.what != what or not c.can:
			print("    attendu %s, proposé %s" % [what, c])
			return false
		log.append_array(heists.act(player, site.it))
		var t := 0.0
		while not heists.work.is_empty() and t < 60.0:
			run.call(1.0 / 30.0, site.it)
			t += 1.0 / 30.0
		return true
	var hall_pt: Vector2 = site.origin + Vector2(15.0, 18.0)
	player.pos2 = hall_pt
	run.call(0.2, site.it)
	check(site.staff.size() == 4 and site.watcher != null, "de jour : quatre employés et un garde devant les écrans")
	for d: Dictionary in site.h.staff + [{"at": site.h.director}]:
		check(not w.blocked(site.origin + Heists._v(d.at), 0.3), "poste libre (%s)" % [d.at])
	for key in ["lockers", "monitors", "computer", "panel", "hatch"]:
		check(not w.blocked(spy.point(site, key), Player.RADIUS), "« %s » : on peut s'en approcher" % key)
	# Un employé à badge fait sa tournée : il passe les portes, elles se referment derrière lui.
	var clerk: Npc = site.staff.filter(func(n): return n.has_meta("badge"))[0]
	var seen_open := 0
	var spots := {}
	for i in 90 * 30:
		heists.update(1.0 / 30.0, player, site.it)
		if heists.door_open(site, "staff_door"):
			seen_open += 1
		spots[Vector2i(clerk.pos2 / 3.0)] = true
	check(seen_open > 30 and seen_open < 90 * 15, "la porte du personnel s'ouvre à son passage puis se referme (%.0f s sur 90)" % (seen_open / 30.0))
	check(spots.size() > 6, "il circule dans toute la banque (%d endroits)" % spots.size())
	# Derrière les guichets, sans rien : on est d'abord prié de sortir ; en restant, l'alarme.
	clerk = site.staff[0]
	log.clear()
	player.pos2 = clerk.pos2 + Vector2.from_angle(clerk.facing) * 0.1 + Vector2(1.2, -0.9)
	clerk.facing = (player.pos2 - clerk.pos2).angle()
	heists.sites[site.id].heat = 0.95
	spy._eyes(site, clerk, 0.6, player, true, log)
	check(site.asked > 0.0 and not site.alarm, "surpris derrière les guichets, sans arme : on est prié de ressortir")
	player.pos2 = hall_pt
	run.call(0.3, site.it)
	check(site.asked < 0.0 and not site.alarm, "ressorti : ils en restent là")
	# La tenue d'employé.
	player.pos2 = spy.point(site, "lockers")
	for n: Npc in site.staff + site.guards + [site.director]:
		n.set_meta("scold", 0.0)
	site.heat = 0.0
	check(doing.call("guise") and log.any(func(e): return e.kind == "guise"), "au vestiaire, on enfile une tenue d'employé")
	player.disguise = "bank"
	site.heat = 0.0
	log.clear()
	player.pos2 = clerk.pos2 + Vector2(1.2, -0.9)
	run.call(3.0, site.it)
	check(site.heat < 0.1 and not site.alarm, "en tenue, les employés nous laissent passer")
	# Le code dans l'ordinateur du directeur, quand il est au café.
	var dir: Npc = site.director
	player.pos2 = spy.point(site, "computer")
	dir.pos2 = spy.point(site, "computer") + Vector2(0.6, 0)
	check(heists._choice(player, site.it).is_empty(), "le directeur est à son bureau : on ne touche pas à son ordinateur")
	dir.pos2 = site.origin + Vector2(25.0, 11.9)
	dir.set_meta("leg", 1)
	check(doing.call("copy") and site.code, "il est au café : on copie le code du coffre")
	player.pos2 = heists.door_rect(site, "vault_door").get_center() + Vector2(0, 1.1)
	check(doing.call("combo") and heists.door_open(site, "vault_door"), "le code ouvre le coffre, sans un bruit")
	check(not site.alarm, "toujours pas d'alarme")
	# Loin : tout se referme. La nuit : les égouts, puis l'alarme débranchée.
	player.disguise = ""
	player.pos2 = Vector2(-2000, -2000)
	run.call(0.1, null)
	check(site.staff.is_empty() and not site.code and not heists.door_open(site, "vault_door"), "parti : le personnel rentre, le coffre se referme")
	clock.night = true
	player.tools = ["crowbar", "charge"]
	player.pos2 = site.hatch_out + Vector2(0, 0.9)
	run.call(0.2, null)
	check(heists._choice(player, null).get("what", "") == "hatch", "la plaque d'égout se soulève au pied-de-biche")
	log.append_array(heists.act(player, null))
	run.call(D.HATCH + 0.1, null)
	log.clear()
	log.append_array(heists.act(player, null))
	check(site.hatch and log.any(func(e): return e.kind == "pass" and e.down), "puis on descend")
	for g: Npc in site.guards:
		g.state = Npc.State.KNOCKED
		g.timer = 999.0
	check(not spy.watched(site), "le garde des écrans est à terre : les caméras tournent pour rien")
	player.pos2 = spy.point(site, "panel")
	check(doing.call("mute") and site.mute, "local technique : l'alarme se débranche")
	# La charge explosive : rapide, mais tout le monde l'entend.
	player.pos2 = heists.door_rect(site, "vault_door").get_center() + Vector2(0, 1.1)
	check(doing.call("plant") and site.charge > 0.0 and not player.tools.has("charge"), "la charge est posée")
	player.pos2 = site.origin + Vector2(3.0, 7.6)
	log.clear()
	run.call(D.CHARGE + 0.2, site.it)
	check(heists.door_open(site, "vault_door") and site.alarm and log.any(func(e): return e.kind == "blast") and log.filter(func(e): return e.kind == "beep").size() >= 8,
		"elle bipe, elle saute, le coffre est ouvert et l'alarme donnée")
	player.free()
	npcs.queue_free()


## Étape 38 : la caméra est fixe, au sud. Ce qui compte se voit, personne ne tire hors de l'écran, la vue se règle.
func _test_south_view() -> void:
	var w := ZoneWorld.new(ZONE)
	var tall := 0
	for one: Dictionary in ZONE.walls:
		if float(one.h) > 1.15:
			tall += 1
	check(tall == 0, "aucun mur de jardin plus haut que la taille (%d)" % tall)
	var backs := 0
	for p: Dictionary in ZONE.props:
		if p.type == "bus_shelter" and Vector2.from_angle(deg_to_rad(float(p.rot)) + PI / 2.0).y < -0.5:
			backs += 1
	check(backs == 0, "aucun abribus ne tourne le dos à la caméra (%d)" % backs)
	# Les gros objets deviennent transparents comme les maisons.
	for type in ["container", "silo", "big_tank", "barn", "farm_shed", "stall", "bus_shelter"]:
		check(WorldBuilder.TALL.has(type), "« %s » devient transparent devant le joueur" % type)
	# Le cadre à pied : 15 m au nord, 9 au sud.
	var was := ViewFrame.seen
	ViewFrame.seen = Callable()
	check(ViewFrame.holds(Vector2.ZERO, Vector2(0, -14)) and not ViewFrame.holds(Vector2.ZERO, Vector2(0, 12)), "on voit plus loin au nord qu'au sud")
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	# Un endroit où rien ne coupe la vue sur 13 m vers le sud.
	var spot := Vector2.INF
	for id: String in w.nodes:
		var p: Vector2 = w.nodes[id].pos
		if w.clear_path(p, p + Vector2(0, 13.0), 0.4):
			spot = p
			break
	var far := Npc.new(1, spot + Vector2(0, 13.0), "", "Loin", Npc.random_look(RandomNumberGenerator.new()))
	npcs.npcs.append(far)
	npcs.add_child(far)
	var combat := Combat.new(w)
	check(combat.auto_target(spot, PI / 2.0, preload("res://data/weapons.gd").WEAPONS.pistol, [far]) != far, "on ne vise pas quelqu'un qui est hors de l'écran")
	ViewFrame.seen = func(_p): return true
	check(combat.auto_target(spot, PI / 2.0, preload("res://data/weapons.gd").WEAPONS.pistol, [far]) == far, "vue de plus loin : on peut le viser")
	ViewFrame.seen = was
	npcs.queue_free()
	# Zoom.
	var kept := Settings.cam_zoom
	Settings.cam_zoom = 1.0
	CameraRig.zoom_by(3.0)
	check(Settings.cam_zoom > 1.5, "trois crans : on voit bien plus loin")
	CameraRig.zoom_by(50.0)
	check(Settings.cam_zoom == CameraRig.ZOOM_OUT, "zoom arrière limité")
	CameraRig.zoom_by(-50.0)
	check(Settings.cam_zoom == CameraRig.ZOOM_IN, "zoom avant limité")
	Settings.cam_zoom = kept
	var big := CityMap.new(ZONE)
	root.add_child(big)
	big.map.size = Vector2(1155, 650)
	big.open({"player": Vector2(209, 214), "facing": 0.0, "places": []}, Vector2.INF)
	big._set_span(99999.0)
	var frame := Rect2(Vector2.ZERO, big.map.size - Vector2(0, CityMap.BAR))
	check(ZoneWorld.districts_of(ZONE).all(func(d): return frame.encloses(Rect2(big.map._to_map(Vector2(d.x, d.y)), Vector2(d.w, d.h) * big.map._scale()))),
		"carte reculée à fond : toute la ville et la campagne tiennent à l'écran")
	big.queue_free()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	check(Controls.typed_zoom(e) == 1.0, "la molette recule la vue")


func _test_heists() -> void:
	const DATA_HEISTS := preload("res://data/heists.gd")
	const CITY := preload("res://data/city.gd")
	var w := ZoneWorld.new(ZONE)
	var banks := w.interiors.filter(func(it): return it.def.get("heist", {}).get("kind", "") == "bank")
	var shops := w.interiors.filter(func(it): return it.def.get("heist", {}).get("kind", "") == "jewelry")
	check(banks.size() == 5, "cinq banques (%d)" % banks.size())
	check(shops.size() == 2, "deux bijouteries à casser (%d)" % shops.size())
	var where := {}
	for b: Dictionary in banks:
		where[CITY.district_at(ZONE, w.halls.street((b.inner as Rect2).get_center()))] = true
	check(where.size() == 5, "une banque dans chaque quartier")
	for it: Dictionary in banks + shops:
		var id: String = it.def.id
		var o := Vector2(it.def.x, it.def.y)
		var h: Dictionary = it.def.heist
		check(w.door_open(id + ":gate"), "entrée ouverte au départ : %s" % it.def.name)
		var fuse := o + Heists._v(h.fuse) if h.has("fuse") else Heists._v(h.fuse_at)
		check(not (it.inner as Rect2).has_point(fuse) and not w.blocked(fuse, Player.RADIUS), "boîtier électrique dehors, accessible : %s" % it.def.name)
		check(DATA_HEISTS.SITES[id].cameras.all(func(c): return (it.inner as Rect2).has_point(Heists.spot(o, float(h.get("mirror", 0.0)), c))), "caméras dans la boutique : %s" % it.def.name)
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
		w.set_door(id + ":sas_door", true)
		check(_walkable(w, it.inner, inside, lp), "coffre ouvert : on atteint le butin (%s)" % it.def.name)
		w.set_door(id + ":staff_door", false)
		w.set_door(id + ":vault_door", false)
		w.set_door(id + ":sas_door", false)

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
	check(bank.guards.size() == 2 and bank.director != null, "de jour : un garde dans le hall, un devant les écrans, et le directeur")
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


## Les sons demandés par leur nom dans les scripts, mais absents du dossier.
func _lost_sounds(dir: String) -> Array:
	var out := []
	var ask := RegEx.create_from_string("\\b(?:sound|city_audio)\\.(?:play|play_at)\\((\"[a-z0-9_]+\"(?: if [^,]*? else \"[a-z0-9_]+\")?)")
	var name := RegEx.create_from_string("(?:^|else )\"([a-z0-9_]+)\"")
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_lost_sounds(dir + "/" + sub))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in ask.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
				for n in name.search_all(m.get_string(1)):
					var id := n.get_string(1)
					if not ResourceLoader.exists("res://assets/sounds/%s.wav" % id) and not Sound.MADE.has(id):
						out.append("%s (%s)" % [id, f])
	return out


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
	var lost := _lost_sounds("res://scripts")
	check(lost.is_empty(), "aucun script ne demande un son qui n'existe pas %s" % [lost])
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
	check(kinds.keys().all(func(k): return k in CityAudio.STEP_KINDS or CityAudio.STEP_LIKE.get(k, "") in CityAudio.STEP_KINDS), "chaque sol a ses bruits de pas")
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
	for i in 60:
		m.animate(1.2, 1.0 / 60)
	check(not m._umbrella.visible, "et le referme (secoué, puis replié)")
	m.queue_free()


func _test_shop_life() -> void:
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var sl := npcs.shop_life
	var tellers := {}
	for it: Dictionary in w.interiors.filter(func(i): return String(i.def.id).begins_with("banque") and not i.def.get("shell", false)):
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
	check(nougat.queue.all(func(n): return n.has_meta("fright") and not n.get_meta("shopper").run), "braquage : les clients sursautent d'abord")
	var ran := true
	for i in 25:
		npcs.fright.update(0.1)
		sl.update(0.1, outside, null)
		if i == 24:
			ran = nougat.queue.all(func(n): return n.get_meta("shopper").stage == "out" and n.get_meta("shopper").run)
	check(ran, "puis ils se sauvent")
	for i in 60:
		npcs.fright.update(0.1)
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
	# Portes vitrées : on les pousse.
	var heist_ids: Array = w.interiors.filter(func(i): return i.def.has("heist")).map(func(i): return i.def.id)
	var doors := ShopDoors.new(w, heist_ids)
	# (Un hangar a ses grandes portes, une grotte n'en a pas.)
	var hangars: int = w.interiors.filter(func(i): return i.def.has("hangar") or i.def.get("facade", "") == "cave" or i.def.get("plan", "") == "grotte").size()
	check(doors.doors.size() == w.interiors.filter(func(i): return not heist_ids.has(i.def.id)).size() - hangars, "une porte par boutique (%d)" % doors.doors.size())
	var d: Dictionary = doors.doors.filter(func(x): return x.it.def.id == "nougat")[0]
	check(not (d.it.inner as Rect2).has_point(d.gap) and d.gap.distance_to(d.it.door_outside) < 1.5, "la porte est dans le mur de façade")
	var half: float = float(d.width) / 2.0
	var in_dir: Vector2 = -d.out
	var axis: Vector2 = (d.out as Vector2).orthogonal()
	var push := func(depth: float, way: float) -> float:
		return ShopDoors.pushed(d.gap + axis * half, -axis, half, in_dir, d.gap + in_dir * depth, in_dir * way)
	check(push.call(-1.2, 1.0) == 0.0 and push.call(-0.3, 1.0) > 0.2, "elle ne s'ouvre pas seule : il faut la pousser de la main")
	check(push.call(0.3, -1.0) < -0.2, "elle s'ouvre aussi vers la rue quand on sort")
	check(push.call(0.0, 1.0) > push.call(-0.35, 1.0) and push.call(half + 0.4, 1.0) == 0.0, "le battant suit la main, et se referme une fois passé")
	root.add_child(doors)
	var walk := func(at: Vector2, dir: Vector2) -> Array[Dictionary]:
		var one: Array[Dictionary] = [{"at": at, "dir": dir, "me": true}]
		return one
	var out_dir: Vector2 = d.out
	for i in 10:
		doors.update(0.1, d.it.door_outside, walk.call(d.gap + out_dir * 1.2, Vector2.ZERO))
	check(d.group != null and doors.sound == "" and d.leaves[0].get("angle", 0.0) == 0.0, "devant la porte sans la pousser : elle reste fermée")
	doors.update(0.05, d.gap, walk.call(d.gap + out_dir * 0.4, in_dir))
	check(doors.sound == "door_bell", "clochette quand on la pousse")
	for i in 8:
		doors.update(0.05, d.gap, walk.call(d.gap, in_dir))
	check(d.leaves.all(func(l: Dictionary) -> bool: return l.angle > 0.6), "les deux battants cèdent")
	for i in 40:
		doors.update(0.1, d.gap, walk.call(d.gap + out_dir * 8.0, out_dir))
	check(d.leaves.all(func(l: Dictionary) -> bool: return l.angle == 0.0), "puis se referment")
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


## Étape 20 : plus de maisons posées dans l'herbe, cœurs de pâtés remplis, rien en travers des chemins.
func _test_dense_city() -> void:
	var w := ZoneWorld.new(ZONE)
	var city := CityBuilder.new(w)
	check(ZONE.buildings.size() > 1000, "une ville dense (%d bâtiments)" % ZONE.buildings.size())
	check(ZONE.lots.size() > 300 and ZONE.walls.size() > 300, "cours et jardins clos (%d sols, %d clôtures)" % [ZONE.lots.size(), ZONE.walls.size()])
	# Au pied des façades sur rue, le sol est construit (trottoir, pavé, gravier), pas une prairie.
	var on_grass := 0
	var tested := 0
	for b: Dictionary in ZONE.buildings:
		if not b.has("rot") or b.get("villa", false):
			continue
		tested += 1
		var c := Vector2(b.cx, b.cy)
		if city.ground_kind(c) == 0:
			on_grass += 1
	check(float(on_grass) / maxf(1.0, tested) < 0.02, "les maisons ne sont pas posées dans l'herbe (%d sur %d)" % [on_grass, tested])
	# Les pâtés sont pleins : le long des rues du centre, peu de terrain vide derrière la façade.
	var kinds := {}
	for p: Dictionary in ZONE.props:
		if p.get("court", false):
			kinds[p.type] = int(kinds.get(p.type, 0)) + 1
	for one in ["laundry", "garden_table", "pot", "pool", "shed", "veg_row", "overhead"]:
		check(int(kinds.get(one, 0)) > 5, "des objets de cour : %s (%d)" % [one, int(kinds.get(one, 0))])
	for one in ["newsstand", "morris", "tub", "bus_shelter", "vespa", "bike_rack", "recycling"]:
		check(ZONE.props.any(func(p): return p.type == one), "mobilier de rue : %s" % one)
	for one in ["laundry_0", "pool_water_0", "shed_0", "stall_0", "stall_1", "stall_2", "shelter_0", "pigeon_0", "gull_wing_0", "dormer_0"]:
		check(PlantKit.has(one), "ville : le modèle %s existe" % one)
	# Les portes des commerces restent dégagées (la porte elle-même est vérifiée par « zone »).
	var streets := {}
	for st: Dictionary in w.net.streets:
		streets[st.id] = true
	# Une ancienne partie dont le joueur ou la voiture se retrouve dans une maison est remise dehors.
	var moved := 0
	var free := 0
	for k in range(0, ZONE.buildings.size(), 40):
		var b: Dictionary = ZONE.buildings[k]
		var c := Vector2(b.cx, b.cy) if b.has("rot") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
		var spot := w.free_spot(c)
		var car := w.free_road_spot(c, 0.0)
		moved += 1
		if not w.blocked(spot, 0.25) and not w.blocked(Vector2(car.x, car.y), 0.8):
			free += 1
	check(moved == free, "une ancienne partie coincée dans une maison repart dehors (%d sur %d)" % [free, moved])
	check(streets.size() > 90, "un vrai réseau de rues et de ruelles (%d)" % streets.size())


func _test_town_life() -> void:
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var vendors := npcs.npcs.filter(func(n): return n.has_meta("market"))
	check(vendors.size() >= 12, "un marchand derrière chaque étal (%d)" % vendors.size())
	var terrace := npcs.seats.filter(func(st): return st.get("terrace", false))
	check(terrace.size() >= 20, "%d chaises de terrasse où s'asseoir" % terrace.size())
	# Une chaise renversée : son client s'en va et la place n'est plus proposée.
	var st: Dictionary = terrace[0]
	var n: Npc = npcs._regulars()[0]
	npcs._leave_seat(n)
	npcs._sit(n, npcs.seats.find(st), 60.0)
	npcs.seat_lost(st.pos)
	check(n.state == Npc.State.FLEE and st.has("broken"), "chaise renversée : le client se sauve")
	npcs.seat_restored(st.pos)
	check(not st.has("broken"), "la chaise remise en place sert de nouveau")
	npcs.queue_free()
	# Oiseaux : posés sur la place, ils s'envolent quand on approche et reviennent.
	var birds := Birds.new(w)
	var fountain := Vector2.ZERO
	for p: Dictionary in ZONE.props:
		if p.type == "fountain":
			fountain = Vector2(p.x, p.y)
			break
	var far := fountain + Vector2(40, 0)
	birds.update(1.0, far, [], true)
	check(birds.birds.size() >= 8, "des pigeons autour de la fontaine (%d)" % birds.birds.size())
	var one: Dictionary = birds.birds[0]
	birds.scare(one.pos, 2.0)
	check(one.state == "fly", "dérangé, l'oiseau s'envole")
	for k in 900:
		birds.update(0.05, far, [], true)
	check(one.state == "peck" and one.h == 0.0, "puis il revient se poser")
	birds.update(1.0, far + Vector2(0, 60), [], false)
	check(birds.birds.is_empty(), "la nuit, plus d'oiseaux")
	# Un personnage : une maille par morceau articulé (coudes et genoux compris), pas une par pièce.
	var m := CharacterModel.new(Npc.random_look(npcs.npcs[0].rng))
	# (et son ombre au sol).
	check(m.find_children("*", "MeshInstance3D", true, false).size() <= 13, "un passant se dessine en peu de morceaux")
	m.free()
	await process_frame


## Le port de commerce (étape 21) : places libres, trajets des chariots, grues, dockers, palettes payées.
func _test_port() -> void:
	var map: Dictionary = ZONE.duplicate()
	map.npc_count = 0
	map.gangs = []
	var w := ZoneWorld.new(map)
	var data: Dictionary = map.port
	var vehicles: Array[Vehicle] = []
	var player := Player.new()
	root.add_child(player)
	player.pos2 = Vector2(612, 203)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var adder := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		vehicles.append(v)
		root.add_child(v)
		return v
	var remover := func(v: Vehicle) -> void:
		vehicles.erase(v)
		v.queue_free()
	var port := PortLife.new(w, npcs, adder, remover)
	root.add_child(port)

	# Le plan : tout ce qui sert au travail est posé sur du sol libre.
	for at: Array in data.job_stock + data.npc_stock:
		check(not w.blocked(Vector2(at[0], at[1]), 0.6), "réserve de palettes libre en %s" % [at])
	for s in port.slot_names("j") + port.slot_names("n"):
		check(not w.blocked(port.slot_pos(s), 0.6), "place de grue %s libre" % s)
	check(w.terrain.is_wet(port.slot_pos("ship")), "la grue à flèche atteint le navire")
	for d: Dictionary in data.dockers:
		for at in [d.get("at"), d.get("a"), d.get("b")] + d.get("spots", []):
			if at != null:
				check(not w.blocked(Vector2(at[0], at[1]), 0.3), "poste de docker libre en %s" % [at])
	for g: Dictionary in data.gantries:
		check(w.terrain.is_wet(Vector2(g.x, float(data.ships[0].y))) and not w.terrain.is_wet(Vector2(g.x, g.y)), "le portique %s va du quai au cargo" % g.id)
	check(w.clear_path(Vector2(647, 150), Vector2(647, 205), 1.1), "une voiture entre par le portail du port")

	# Une heure de travail environ : les navettes ne traversent rien, les grues chargent et déchargent.
	var dt := 1.0 / 30.0
	var blocked := 0
	var moves := {"g1": 0, "g2": 0}
	var last := {}
	var modes := {}
	var in_ground := 0
	var carried := 0
	for i in 30 * 180:
		port.update(dt, player, vehicles, 10.5)
		for f in port.forklifts:
			var v: Vehicle = f.v
			if v.on_rails and v.speed != 0.0 and i % 5 == 0:
				for c in v.contact_circles():
					if w.blocked(c, 0.5):
						blocked += 1
			if v.on_rails and not f.pallet.is_empty():
				carried += 1
		for c in port.gantries:
			if last.has(c.def.id) and last[c.def.id] != c.move:
				moves[c.def.id] += 1
			last[c.def.id] = c.move
			if c.h < 0.5:
				in_ground += 1
		modes[port.jib.mode] = true
	check(blocked == 0, "les chariots des dockers ne traversent aucun obstacle (%d)" % blocked)
	check(carried > 200, "ils portent des palettes")
	check(moves.g1 >= 3 and moves.g2 >= 3, "les portiques déplacent des conteneurs (%s)" % [moves])
	check(in_ground == 0, "le palonnier ne rentre pas dans le quai")
	check(modes.size() == 2, "la grue à flèche charge puis décharge")
	var total := 0
	for c in port.gantries:
		for s in c.stacks:
			total += c.stacks[s].size()
		total += int(c.held != "")
	check(total == 12, "aucun conteneur perdu (%d)" % total)
	check(port.crew.filter(func(d): return d.n != null).size() >= 7, "les dockers sont à leur poste")
	check(npcs.npcs.filter(func(n): return n.has_meta("worker") and n.look.outfit == "hivis" and n.look.hair_style == "helmet").size() >= 7, "ils portent le gilet et le casque")

	# Quelqu'un sous la charge : la grue attend.
	var g1: Dictionary = port.gantries[0]
	var spot := Vector2(g1.pos.x, g1.pos.y + PortLife.QUAY_ROWS[0])
	g1.stacks.q0 = []
	g1.merge({"from": "s0", "to": "q0", "held": "#b8463a", "phase": "down", "h": 9.0, "z": PortLife.QUAY_ROWS[0], "wait": 0.0}, true)
	var people: Array[Vector2] = [spot]
	port._gantry(g1, 0.5, people)
	check(g1.h == 9.0, "la charge ne descend pas sur quelqu'un")
	people.clear()
	port._gantry(g1, 0.5, people)
	check(g1.h < 9.0, "elle descend une fois la place libre")

	# Horaires : pauses et nuit.
	port.hour = 12.5
	check(port.on_break() and port.open(), "pause à midi")
	port.hour = 23.0
	check(not port.open(), "fermé la nuit")
	for i in 60:
		port.update(dt, player, vehicles, 12.5)
	check(not port.working, "à la pause, le port s'arrête")
	for i in 30 * 60:
		port.update(dt, player, vehicles, 23.0)
		if i % 10 == 0:
			npcs.update(dt, player, vehicles, false)
	var still := port.forklifts.filter(func(f): return f.v.on_rails and f.v.speed != 0.0)
	check(still.is_empty(), "la nuit, les navettes sont à l'arrêt")

	# Le petit boulot : prendre une palette, la poser sous la grue, la grue la charge.
	var jobs := Jobs.new(map)
	jobs.port = port
	jobs.wish = "pallets"
	port.harbor.jump(10.5)
	jobs.hour = 12.5
	check(not jobs.available("marius"), "Marius n'embauche pas pendant la pause")
	check(jobs.talk("marius", Vector2(600, 183), Callable()).line == Jobs.DATA.CONTACTS.marius.pause, "il le dit")
	jobs.hour = 10.5
	var r := jobs.talk("marius", Vector2(600, 183), Callable())
	check(jobs.active.get("kind", "") == "pallets" and r.line != "", "Marius embauche en journée")
	check(jobs.target().distance_to(port.forklifts[0].v.pos2) < 0.1 or jobs.target() != Vector2.INF, "le repère montre un chariot")
	var fk: Dictionary = port.forklifts[0]
	var v: Vehicle = fk.v
	jobs.rider = v
	v.occupied = true
	var first: Dictionary = port.pallets.filter(func(p): return p.role == "job")[0]
	v.place(first.pos + Vector2(0.2, PortLife.FORK_REACH), -PI / 2.0)
	check(not port.pallet_ahead(v).is_empty(), "les fourches trouvent la palette")
	port.lift(fk, port.pallet_ahead(v))
	for i in 40:
		port.update(dt, player, vehicles, 10.5)
	check(port.carried(v) == first and absf(first.y - PortLife.FORK_UP) < 0.01, "la palette est levée")
	check(first.pos.distance_to(v.pos2 + v.forward * PortLife.FORK_REACH) < 0.02, "elle est calée sur les fourches")
	check(jobs.target().distance_to(port.slot_pos("j1")) < 6.0, "le repère montre les carrés verts")
	v.place(port.slot_pos("j1") + Vector2(0.5, -PortLife.FORK_REACH - 0.3), PI / 2.0)
	check(port.job_slot_ahead(v) == "j1", "le carré vert est reconnu")
	port.put(fk, "j1")
	var e := jobs.pallet_done()
	check(e.pay == Jobs.DATA.PALLETS.pay and jobs.active.done == 1, "palette payée tout de suite")
	v.place(Vector2(600, 190), 0.0)
	for i in 30 * 30:
		port.update(dt, player, vehicles, 10.5)
	check(not port.pallets.has(first), "la grue a chargé la palette du joueur")
	check(jobs.pallet_broken().kind == "broken", "une palette cassée est retenue")
	for i in 7:
		e = jobs.pallet_done()
	check(e.bonus == Jobs.DATA.PALLETS.bonus and jobs.active.is_empty(), "prime quand tout est à bord")
	jobs.waits.clear()
	jobs.talk("marius", Vector2(600, 183), Callable())
	check(jobs.update(0.1, Vector2(100, 100))[0].kind == "failed", "quitter le port, c'est perdre la place")
	jobs.waits.clear()
	jobs.talk("marius", Vector2(600, 183), Callable())
	jobs.pallet_broken()
	jobs.pallet_broken()
	check(jobs.pallet_broken().kind == "failed", "renvoyé à la troisième palette cassée")

	# On vole un chariot : le docker en descend, la navette s'arrête, il reste conduisible.
	var fs: Dictionary = port.forklifts.filter(func(f): return not f.shuttle.is_empty())[0]
	port.release(fs.v)
	check(not fs.v.on_rails and fs.v.driver.is_empty(), "chariot pris au docker")
	(fs.v as Vehicle).occupied = true
	fs.v.drive(0.1, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
	check(fs.v.speed > 0.0, "il se conduit comme une voiture")
	fs.v.occupied = false
	v.occupied = false
	# Le joueur s'en va : tout reprend sa place, les dockers disparaissent.
	player.pos2 = Vector2(100, 100)
	port.update(dt, player, vehicles, 10.5)
	check(fs.v.on_rails or port.forklifts.filter(func(f): return f.v.on_rails).size() == 2, "la navette reprend quand le joueur est loin")
	check(port.crew.filter(func(d): return d.n != null).is_empty(), "plus de dockers quand personne ne regarde")
	check(port.pallets.filter(func(p): return p.role == "job" and p.slot == "").size() == 8, "la réserve est de nouveau pleine")
	for x in vehicles:
		x.queue_free()
	port.queue_free()
	npcs.queue_free()
	player.queue_free()
	await process_frame


## Étape 22 : navires à l'heure, pont praticable, cabine de grue, boulot des conteneurs, petits bateaux.
func _test_harbor() -> void:
	var map: Dictionary = ZONE.duplicate()
	map.npc_count = 0
	map.gangs = []
	var w := ZoneWorld.new(map)
	var h := Harbor.new(map.port, 10.0)
	check(h.docked(0) and h.docked(1), "à 10 h, les deux navires sont à quai")
	h.jump(14.0)
	check(not h.docked(0) and h.docked(1), "l'après-midi, le porte-conteneurs est en mer")
	h.jump(22.0)
	check(h.docked(0) and not h.docked(1), "la nuit, c'est le caboteur qui est parti")
	check(h.hours_left(0, 10.0) > 2.0 and h.hours_left(0, 10.0) < 2.5, "il reste un peu plus de deux heures à quai")
	# Une journée entière, minute par minute : ils partent et reviennent, sans saut.
	h.jump(10.0)
	var seen := {}
	var jumps := 0
	var before: Vector2 = h.ships[0].pos
	for i in 45 * 24 * 4:
		h.update(0.25, fposmod(10.0 + i * 0.25 / Harbor.HOUR, 24.0))
		seen[h.ships[0].state] = true
		if h.ships[0].state != "away" and before.x < Harbor.FAR_X - 120.0 and before.distance_to(h.ships[0].pos) > 6.0:
			jumps += 1
		before = h.ships[0].pos
	check(seen.has("leaving") and seen.has("arriving") and seen.has("docked"), "il part et revient dans la journée (%s)" % [seen.keys()])
	check(jumps == 0, "sans faire de saut (%d)" % jumps)
	h.jump(10.0)
	for i in 2:
		check(not w.blocked(h.gangway_foot(i) - Vector2(0, 0.8), 0.35), "la passerelle du navire %d part du quai" % i)
		var top := h.gangway_top(i)
		check(Harbor._in_deck(h.ships[i].def, top), "elle arrive sur le pont")
		var at := top
		for k in 1200:
			at = h.deck_step(i, at, Vector2(0.06, 0.0))
		check(at.x > top.x + 22.0, "on longe le navire %d jusqu'à l'avant (%.1f → %.1f)" % [i, top.x, at.x])
		for k in 400:
			at = h.deck_step(i, at, Vector2(0.0, 0.1))
		check(Harbor._in_deck(h.ships[i].def, at), "sans passer par-dessus bord")

	# Les petits bateaux : à flot, avec un bord où monter et descendre.
	var fleet: Array = map.boats
	check(fleet.size() >= 8, "une petite flotte (%d)" % fleet.size())
	for def: Dictionary in fleet:
		var b := Boat.new(def)
		b.world = w
		b.harbor = h
		root.add_child(b)
		check(b._afloat(b.pos2), "%s est à flot" % def.id)
		var shore := false
		for a in 24:
			var q: Vector2 = b.pos2 + Vector2.from_angle(TAU * a / 24.0) * (b.spec.width / 2.0 + 2.6)
			shore = shore or (not w.terrain.is_wet(q) and not w.blocked(q, 0.35))
		check(shore, "on y monte depuis le bord : %s" % def.id)
		if def.id == "bt_port":
			b.occupied = true
			b.place(Vector2(640, 310), 0.0)
			for i in 60:
				b.drive(1.0 / 30.0, {"throttle": 1.0, "steer": 0.0, "handbrake": false})
			check(b.speed > 5.0, "il avance (%.1f m/s)" % b.speed)
			b.damage(1000.0)
			check(b.sinking >= 0.0, "coque percée : il coule")
		b.queue_free()

	# La cabine : le joueur prend la place du grutier, accroche et pose sur le camion.
	var player := Player.new()
	root.add_child(player)
	player.pos2 = Vector2(640, 215)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var vehicles: Array[Vehicle] = []
	var adder := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		vehicles.append(v)
		root.add_child(v)
		return v
	var port := PortLife.new(w, npcs, adder, func(v: Vehicle) -> void:
		vehicles.erase(v)
		v.queue_free())
	root.add_child(port)
	port.hour = 10.5
	port.harbor.jump(10.5)
	port.update(0.1, player, vehicles, 10.5)
	var jobs := Jobs.new(map)
	jobs.port = port
	jobs.hour = 10.5
	jobs.wish = "containers"
	jobs.talk("marius", Vector2(600, 183), Callable())
	check(jobs.active.get("kind", "") == "containers", "Marius propose la grue")
	var c: Dictionary = port.gantries[0]
	var door := Vector2.INF
	for q in [Vector2(-7.5, 7.2), Vector2(-7.5, -7.2), Vector2(9.7, -6.0)]:
		if not w.blocked(c.pos + q, 0.4) and not port.cab_at(c.pos + q).is_empty():
			door = c.pos + q
	check(door != Vector2.INF, "on monte dans la cabine depuis le quai")
	port.enter_cab(port.cab_at(door))
	check(c.manual and not port.cab.is_empty(), "aux commandes")
	c.held = "#3a6a94"
	c.z = PortLife.QUAY_ROWS[0]
	c.sway = 0.0
	var nobody: Array[Vector2] = []
	for i in 30 * 12:
		port.drive_gantry(c, 1.0 / 30.0, 1.0 if i < 60 else 0.0, 0.0)
	check(c.z > PortLife.QUAY_ROWS[0] + 3.0, "le chariot de la grue avance")
	check(absf(c.sway) < 0.4, "et la charge finit de se balancer")
	port.truck_wanted = true
	for i in 30 * 40:
		port.update(1.0 / 30.0, player, vehicles, 10.5)
	check(port.truck.state == "wait", "le camion attend sous la grue")
	port.events.clear()
	c.z = 3.0
	c.sway = 0.0
	c.held = "#3a6a94"
	c.h = port.under_hook(c, port.hook_z(c)).top + PortLife.CONTAINER_H + 0.3
	check(port.gantry_choice(c) == "place", "au-dessus du camion, on peut poser (%s)" % port.gantry_choice(c))
	port.gantry_action(c, nobody)
	check(port.truck.load != "" and port.events.any(func(x): return x.kind == "truck"), "le conteneur est sur le camion")
	var e := jobs.container_done()
	check(e.pay == Jobs.DATA.CONTAINERS.pay and e.done == 1, "il est payé tout de suite")
	c.held = "#b8463a"
	c.h = 11.0
	c.z = 8.6
	port.events.clear()
	port.gantry_action(c, nobody)
	check(port.events.any(func(x): return x.kind in ["broken", "splash"]) and c.held == "", "lâché de haut, il est perdu")
	for i in 4:
		e = jobs.container_done()
	check(e.bonus == Jobs.DATA.CONTAINERS.bonus and jobs.active.is_empty(), "prime au dernier conteneur")
	port.leave_cab()
	check(not c.manual and port.cab.is_empty(), "le grutier reprend sa place")
	for x in vehicles:
		x.queue_free()
	port.queue_free()
	npcs.queue_free()
	player.queue_free()
	await process_frame


## Étape 22 : caisses, douaniers, missions de nuit, revente.
func _test_smuggling() -> void:
	const CB := preload("res://data/contraband.gd")
	var map: Dictionary = ZONE.duplicate()
	map.npc_count = 0
	map.gangs = []
	var w := ZoneWorld.new(map)
	var player := Player.new()
	root.add_child(player)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var police := Police.new(w, npcs, func(_d): return null, func(_v): pass)
	var sm := Smuggling.new(w, npcs, police)
	sm.rng.seed = 3
	var none: Array[Vehicle] = []
	check(CB.GOODS.keys().filter(func(k: String) -> bool: return CB.GOODS[k].weight > 0) == ["cigarettes", "alcohol", "fakes", "guns"], "quatre marchandises")
	check(CB.GOODS.guns.value > CB.GOODS.cigarettes.value, "les armes valent plus que les cigarettes")

	# De nuit, trois conteneurs marqués ; il faut un pied-de-biche.
	player.pos2 = Vector2(612, 203)
	sm.update(0.1, player, none, 23.0, true)
	var shut := sm.boxes.filter(func(b): return b.state == "shut")
	check(shut.size() == 3, "trois conteneurs marqués à la craie (%d)" % shut.size())
	check(sm.guards.size() == 4 and sm.guards.all(func(g): return g.n != null), "quatre douaniers de garde")
	for b in sm.boxes:
		check(not w.blocked(b.pos + b.dir * 0.8, 0.3), "conteneur accessible en %s" % b.pos)
	for g in sm.guards:
		g.n.pos2 = Vector2(560, 100)
	var box: Dictionary = shut[0]
	player.pos2 = box.pos + box.dir * 0.8
	check(sm.act(player, none)[0].kind == "toast" and sm.work.is_empty(), "sans pied-de-biche, il reste fermé")
	player.tools = ["crowbar"]
	sm.act(player, none)
	check(not sm.work.is_empty(), "avec, on le force")
	for i in 60:
		sm._work(0.1, player, [])
	check(box.state == "open" and sm.crates.filter(func(c): return not c.has("ship")).size() == 3, "trois caisses dedans")
	var c: Dictionary = sm.crates.filter(func(x): return not x.has("ship"))[0]
	player.pos2 = c.pos
	sm.act(player, none)
	check(player.carrying != "", "caisse en main")

	# Chargée, déchargée, revendue.
	var van := Vehicle.new({"id": "van", "kind": "extra", "style": "camionnette", "color": "#ffffff", "x": 640, "y": 206, "heading": 0.0})
	root.add_child(van)
	var cars: Array[Vehicle] = [van]
	player.pos2 = van.pos2 + Vector2(-van.spec.length / 2.0 - 0.8, 0)
	check(sm.choice(player, cars).what == "load", "la camionnette se charge")
	sm.act(player, cars)
	check(van.cargo.size() == 1 and player.carrying == "", "caisse à bord")
	var stock := sm.crates.size()
	sm.act(player, cars)
	check(player.carrying != "" and van.cargo.is_empty(), "elle se reprend")
	sm.act(player, cars)
	var good: String = van.cargo[0].good
	var deal := sm.offer(player, cars, van.pos2)
	check(deal.count == 1 and deal.pay == int(CB.GOODS[good].value), "La Fouine fait un prix")
	check(sm.sell(player, cars, van.pos2) == deal.pay and van.cargo.is_empty(), "vendu")
	check(sm.offer(player, cars, van.pos2).count == 0 and sm.crates.size() == stock, "une seule fois")
	van.cargo = [{"good": "guns", "job": true}]
	check(sm.offer(player, cars, van.pos2).count == 0, "les caisses des Chapeaux-Melon ne se revendent pas")
	van.cargo = [{"good": "guns", "job": false}, {"good": "guns", "job": false}]
	check(sm.confiscate(player, van) == 2 and van.cargo.is_empty(), "arrêté : tout est saisi")

	# La mission : charger, livrer, payé ; une caisse perdue, c'est raté.
	for by in ["van", "boat"]:
		sm.crates.clear()
		var j := sm.start_job(by, Callable())
		check(j.pay >= 200 and sm.crates.filter(func(x): return x.job).size() == int(j.total), "livraison en %s : %d caisses, %d €" % [by, j.total, j.pay])
		for x in sm.crates:
			check(not w.blocked(x.pos, 0.3) and not w.terrain.is_wet(x.pos), "caisse posée au sec en %s" % x.pos)
		check(w.terrain.is_wet(j.target) if by == "boat" else not w.terrain.is_wet(j.target), "livraison au bon endroit : %s" % j.place)
		sm.job = j
		check(sm.check_job(player, cars) == "", "la mission est en cours")
		if by == "van":
			van.cargo.clear()
			for x in sm.crates:
				van.cargo.append({"good": x.good, "job": true})
			sm.crates.clear()
			player.vehicle = van
			check(sm.job_target(player, cars) == j.target, "le repère montre la livraison")
			van.place(j.target, 0.0)
			check(sm.check_job(player, cars) == "done", "livré")
			player.vehicle = null
		else:
			sm.crates.pop_back()
			check(sm.check_job(player, cars) != "", "une caisse perdue : raté")
		sm.end_job(cars, player)
		sm.job = {}
	van.queue_free()
	npcs.queue_free()
	player.queue_free()
	await process_frame


func _test_country() -> void:
	const F := preload("res://data/farm.gd")
	var w := ZoneWorld.new(ZONE)
	check(w.surface_at(Vector2(577, -575)) == "field" and w.surface_at(Vector2(472, -505)) == "field", "la parcelle et le chaume sont des champs")
	check(w.is_rural(Vector2(577, -575)) and w.in_city(_old(40, 40)) and not w.in_city(Vector2(235, -742)), "ville, campagne et village se distinguent")
	check(w.district(Vector2(235, -742)).id == "village", "au village, on est au village")
	# On va de la ville au village et au Mas par la route.
	var cops := NpcManager.new(w)
	var graph := Police.new(w, cops, func(_d): return null, func(_v): pass).roads
	cops.free()
	for spot: Array in [["village", Vector2(235, -700)], ["Mas", Vector2(486, -570)]]:
		var trip := graph.route(_old(40, 40), spot[1])
		check(not trip.is_empty() and trip.back().distance_to(spot[1]) < 80.0, "de la ville au %s par la route (%d points)" % [spot[0], trip.size()])
	for h: Dictionary in F.HERDS:
		check(not w.blocked(Vector2(h.x, h.y), 0.3) and w.terrain.height(Vector2(h.x, h.y)) > 0.0, "troupeau (%s) sur un sol libre" % h.kind)
	for p: Dictionary in F.PICKERS:
		check(not w.blocked(Farm.at(p.a), 0.3) and not w.blocked(Farm.at(p.b), 0.3), "le rang de cueillette %s est libre" % [p.a])
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var c := Countryside.new(w, npcs)
	var none: Array[Vehicle] = []
	var by := Vector2(F.HERDS[0].x, F.HERDS[0].y)
	c.update(0.1, by + Vector2(30, 0), none, 9.0)
	var flock := c.animals.size()
	check(flock >= 11, "le troupeau est là quand on approche (%d)" % flock)
	var sheep: Dictionary = c.animals.filter(func(a): return a.kind == "sheep")[0]
	var close: Vector2 = sheep.pos + Vector2(1.0, 0)
	c.update(0.1, close, none, 9.0)
	check(sheep.state == "flee", "un mouton approché s'écarte")
	for k in 40:
		c.update(0.1, close, none, 9.0)
	check(sheep.pos.distance_to(close) > 3.0, "il court se mettre à l'abri")
	check(c.animals.all(func(a): return not w.blocked(a.pos, 0.1)), "aucune bête dans un mur")
	c.update(0.1, Vector2(0, 0), none, 9.0)
	check(c.animals.is_empty(), "loin de tout, il n'y a plus de bêtes à calculer")
	var rows := Farm.at(F.PICKERS[3].a)
	c.update(0.1, rows + Vector2(40, 0), none, 9.5)
	check(c._pickers.size() >= 1, "des cueilleurs dans la lavande le matin")
	c.update(0.1, rows + Vector2(500, 0), none, 9.5)
	check(c._pickers.is_empty(), "ils ne vivent que près du joueur")
	c.update(0.1, rows + Vector2(40, 0), none, 13.0)
	check(c._pickers.is_empty(), "à 13 h, tout le monde mange")
	npcs.free()


func _test_farm() -> void:
	const F := preload("res://data/farm.gd")
	var w := ZoneWorld.new(ZONE)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var jobs := Jobs.new(ZONE)
	var spawned: Array[Vehicle] = []
	var farm := Farm.new(w, func(d):
		var v := Vehicle.new(d)
		root.add_child(v)
		spawned.append(v)
		return v, func(v): spawned.erase(v); v.free())
	var ground := Node3D.new()
	root.add_child(ground)
	farm.host = ground
	jobs.farm = farm
	farm.tend(farm.center(), false)
	check(farm.exists() and farm.tractor != null and not w.blocked(farm.tractor.pos2, 1.0), "le tracteur attend dans la cour")
	check(npcs.contact("honore") != null, "Honoré est au Mas")
	for spot: Array in F.FARM.bales:
		check(not w.blocked(Farm.at(spot), 0.7), "botte accessible en %s" % [spot])
	var kinds := {}
	for hour: float in [9.0, 18.5]:
		for k: String in Jobs.FARM_KINDS:
			jobs.hour = hour
			kinds["%s%d" % [k, int(hour)]] = jobs.possible(k)
	check(kinds.plough9 and kinds.bales9 and kinds.market9 and not kinds.market18 and kinds.plough18, "le marché ne se livre pas en fin de journée")

	# Labour : trois allers-retours sur toute la largeur suffisent à retourner la terre dessous.
	jobs.active = farm.start("plough")
	jobs.active.contact = "honore"
	var t := farm.tractor
	t.place(Vector2(farm.corner.x + 5.0, farm.corner.y + 3.0), 0.0)
	t.speed = 5.0
	check(farm.plough(t) > 0, "la charrue retourne la terre")
	var before := farm.ploughed.size()
	check(farm.plough(t) == 0 and farm.ploughed.size() == before, "deux fois au même endroit ne compte pas")
	t.place(farm.center(), 0.0)
	t.speed = 5.0
	check(farm.plough(t) == 0, "dans la cour, on ne laboure rien")
	var y := farm.corner.y + 1.6
	while y < farm.corner.y + farm.rows * F.PLOUGH.cell[1]:
		for x in 60:
			t.place(Vector2(farm.corner.x + x, y), 0.0)
			t.speed = 5.0
			farm.plough(t)
		y += 3.2
	check(farm.done_share() > F.PLOUGH.enough, "des passages côte à côte suffisent (%d %%)" % int(farm.done_share() * 100.0))
	check(jobs.plough_done().pay == F.PLOUGH.pay and jobs.active.is_empty(), "la parcelle finie est payée")

	# Bottes : piquer, porter, ranger.
	jobs.active = farm.start("bales")
	jobs.active.contact = "honore"
	farm.finish()
	jobs.active = farm.start("bales")
	jobs.active.contact = "honore"
	check(farm.bales.size() == 6, "six bottes dans le chaume")
	var total := 0
	for k in 6:
		var b: Dictionary = farm.bales[k]
		t.place(b.pos - Vector2(F.BALES.ahead, 0), 0.0)
		check(is_same(farm.bale_ahead(t), b), "la botte %d est au bout de la fourche" % k)
		farm.lift(b)
		if k == 0:
			t.place(Vector2(480, -540), 0.0)
			check(not farm.put(t) and b.state == "field", "posée dehors, elle n'est pas rentrée")
			t.place(b.pos - Vector2(F.BALES.ahead, 0), 0.0)
			farm.lift(farm.bale_ahead(t))
		t.place(Vector2(456, -592.5), -PI / 2.0)
		check(farm.put(t), "rangée dans la grange")
		var e := jobs.bale_done()
		total += int(e.pay) + int(e.bonus)
	check(total == 6 * int(F.BALES.pay) + int(F.BALES.bonus) and jobs.active.is_empty(), "six bottes et la prime : %d €" % total)

	# Marché : les chocs coûtent des cageots.
	jobs.active = farm.start("market")
	jobs.active.contact = "honore"
	check(farm.van != null and farm.crates == F.MARKET.crates, "la camionnette est chargée")
	check(farm.shock(1.0) == 0 and farm.shock(4.0) == 1 and farm.shock(14.0) >= 2, "plus le choc est fort, plus il en tombe")
	var left := farm.crates
	check(not w.blocked(farm.market(), 1.0) and w.surface_at(farm.market()) == "asphalt", "on se gare devant le marché")
	check(jobs.crates_delivered(left).pay == left * int(F.MARKET.pay), "payé au cageot entier")
	jobs.active = farm.start("market")
	jobs.active.contact = "honore"
	check(jobs.crates_delivered(10).pay == 10 * int(F.MARKET.pay) + int(F.MARKET.bonus), "tout est entier : la prime")
	farm.clear_bales()
	ground.free()
	for v in spawned:
		v.free()
	npcs.free()


func _test_truffles() -> void:
	const F := preload("res://data/farm.gd")
	var w := ZoneWorld.new(ZONE)
	var map: Dictionary = ZONE.duplicate()
	map.npc_count = 0
	var player := Player.new()
	root.add_child(player)
	var npcs := NpcManager.new(w)
	root.add_child(npcs)
	var police := Police.new(w, npcs, func(_d): return null, func(_v): pass)
	var tr := Truffles.new(w, npcs, police)
	tr.rng.seed = 5
	check(tr.oaks.size() >= 12, "%d chênes truffiers" % tr.oaks.size())
	for o in tr.oaks:
		var reach := false
		for k in 8:
			reach = reach or not w.blocked(o + Vector2.from_angle(k * PI / 4.0) * 2.2, Player.RADIUS)
		check(reach, "on peut creuser au pied du chêne %s" % o)
	# De jour : rien à faire, personne de garde.
	var far := 0
	for i in tr.oaks.size():
		if tr.oaks[i].distance_to(Vector2(F.TRUFFLES.home[0], F.TRUFFLES.home[1])) > tr.oaks[far].distance_to(Vector2(F.TRUFFLES.home[0], F.TRUFFLES.home[1])):
			far = i
	player.pos2 = tr.oaks[far] + Vector2(2.2, 0)
	tr.update(0.1, player, 14.0)
	tr.dig(player)
	check(tr.digging.is_empty() and tr.guard.is_empty(), "en plein jour, on ne creuse pas et le garde dort")
	# De nuit : on creuse, on trouve, une seule fois par chêne.
	tr.update(0.1, player, 23.0)
	check(not tr.guard.is_empty() and not tr.dog.is_empty(), "la nuit, Ferréol et son chien font leur ronde")
	var found := 0
	for i in 40:
		tr.dug.clear()
		tr.digging = {"oak": far, "t": F.TRUFFLES.dig_time, "at": player.pos2}
		var ev := []
		tr._dig(0.1, player, ev)
		if ev[0].kind == "found":
			found += 1
	check(found > 20 and found < 39 and player.truffles > 0, "on trouve souvent, pas toujours (%d fois sur 40)" % found)
	tr.dig(player)
	check(tr.digging.is_empty(), "un chêne fouillé ne donne plus rien cette nuit")
	tr.update(0.1, player, 14.0)
	check(tr.dug.is_empty(), "le lendemain, tout a repoussé")
	# Le chien sent, le garde attrape : truffes saisies, police prévenue.
	tr.update(0.1, player, 23.0)
	player.truffles = 300
	(tr.guard.n as Npc).pos2 = player.pos2 + Vector2(5, 0)
	tr.dog.pos = player.pos2 + Vector2(4, 1)
	var kinds := {}
	for i in 120:
		for e in tr.update(1.0 / 30.0, player, 23.0):
			kinds[e.kind] = true
	check(kinds.has("bark"), "le chien aboie")
	check(kinds.has("caught") and player.truffles == 0, "le garde reprend les truffes")
	check(police.stars >= 1, "et la police est prévenue (%d étoile)" % police.stars)
	# Un coup sur le chien : il détale, sans mal.
	tr.dog.state = "chase"
	tr.dog.pos = player.pos2 + Vector2(1.2, 0)
	check(tr.strike(player.pos2, 0.0, []) and tr.dog.state == "flee", "un coup le fait fuir")
	tr.clear()
	check(tr.guard.is_empty() and tr.dog.is_empty(), "on les range en partant")
	check(FarmGame.price(100) > FarmGame.price(100, F.TRUFFLES.fence), "le courtier paie mieux que le receleur")

	# Sauvegarde v14, et les parties d'avant.
	var s := SaveManager.parse(JSON.stringify({"version": 14, "zone": "port-mirabelle", "vehicles": [], "truffles_dug": [2, 5, "x", -1], "player": {"x": 1, "y": 2, "facing": 0, "truffles": 240}}))
	check(s.player.truffles == 240 and s.truffles_dug == [2, 5], "truffes sauvegardées")
	var old := SaveManager.parse(JSON.stringify({"version": 13, "zone": "port-mirabelle", "vehicles": [], "player": {"x": 1, "y": 2, "facing": 0, "money": 77}}))
	check(old.player.truffles == 0 and old.truffles_dug == [] and old.player.money == 77, "une partie d'avant la campagne se relit")
	npcs.free()
	player.free()


## Les maisons qui cachent le joueur ou sa rue deviennent peu à peu transparentes, et reviennent derrière lui.
## Aucune ne se replie (demande du porteur).
func _test_house_veil() -> void:
	var w := ZoneWorld.new(ZONE)
	var veil := HouseVeil.new()
	# Une maison de trois niveaux au sud du joueur (la caméra est au sud, en hauteur).
	veil.add("m", Vector2(0, 8), 0.0, Vector2(10, 9), 0.0, 9.85, 2.4)
	veil.add("loin", Vector2(0, -12), 0.0, Vector2(10, 9), 0.0, 9.85, 2.4)
	veil.add("shop:0", Vector2(40, 8), 0.0, Vector2(10, 9), 0.0, 6.0, 2.0, 0)
	veil.add("cote", Vector2(-7.7, 8), 0.0, Vector2(5, 9), 0.0, 9.85, 2.4)
	veil.add("abri", Vector2(80, 0), 0.0, Vector2(3.2, 1.6), 0.0, 2.5, 0.1, -1, Vector2.INF, true)
	veil.ready()
	var cam := func(p: Vector2) -> Vector3: return Vector3(p.x, 32.4, p.y + 23.5)
	var street := func(_p: Vector2) -> bool: return true
	var flat := func(_p: Vector2) -> float: return 0.0
	var at := func(p: Vector2, seconds: float) -> void:
		for i in int(seconds * 60):
			veil.update(p, 0.0, Vector2.ZERO, cam.call(p), "foot", street, flat, 1.0 / 60)
	var steps := []
	for i in 40:
		at.call(Vector2(0, 0), 1.01 / 60)
		steps.append(veil.fade[0])
	var jump := 0.0
	for i in range(1, steps.size()):
		jump = maxf(jump, steps[i] - steps[i - 1])
	check(steps[0] < 0.06 and jump < 0.09, "elle s'efface peu à peu (au plus %.0f %% par image)" % (jump * 100.0))
	at.call(Vector2(0, 0), 1.0)
	check(is_equal_approx(veil.opacity_of(0), HouseVeil.GHOST), "elle cache le joueur : la maison devient transparente (%.2f)" % veil.opacity_of(0))
	check(veil.fade[1] == 0.0, "la maison d'en face reste pleine")
	check(veil.opacity_of(3) < 1.0 and veil.opacity_of(3) > HouseVeil.GHOST, "celle qui ne cache que la rue s'efface moins (%.2f)" % veil.opacity_of(3))
	at.call(Vector2(0, 12.9), 0.4)
	check(veil.fade[0] > 0.7, "elle attend un peu avant de revenir")
	at.call(Vector2(-200, 0), 4.0)
	check(veil.fade[0] == 0.0 and veil.faded().is_empty(), "on est loin : elle est de nouveau pleine")
	at.call(Vector2(40, 0), 1.0)
	check(veil.opacity_of(2) < 0.3, "une boutique qui cache le joueur devient transparente aussi")
	veil.home = 0
	at.call(Vector2(40, 0), 3.0)
	check(veil.opacity_of(2) == 1.0, "celle où il est entré s'efface à part (façade seule)")
	veil.home = -1
	# Une porte au sud : au seuil, la salle reste pleine et seule la façade s'efface ; devant, rien.
	veil.houses[2].merge({"front": 12.15, "gate": 40.0})
	veil._gates.append(2)
	at.call(Vector2(40, 14.5), 3.0)
	check(veil.door == -1 and veil.opacity_of(2) == 1.0, "devant la boutique, rien ne s'efface")
	at.call(Vector2(40, 12.4), 1.0)
	check(veil.door == 0 and veil.opacity_of(2) == 1.0, "au seuil : la façade seule s'efface")
	at.call(Vector2(40, 13.5), 0.2)
	check(veil.door == 0, "il ressort : elle attend qu'il ne soit plus sous le store")
	at.call(Vector2(40, 14.2), 0.2)
	check(veil.door == -1, "puis elle revient")
	at.call(Vector2(40, 0), 1.0)
	check(veil.door == -1 and veil.opacity_of(2) < 0.3, "derrière : toute la boutique")
	at.call(Vector2(80, 0), 1.0)
	check(is_equal_approx(veil.opacity_of(4), HouseVeil.GHOST), "sous un auvent, on le voit aussi (%.2f)" % veil.opacity_of(4))
	at.call(Vector2(78.1, -0.9), 1.0)
	check(is_equal_approx(veil.opacity_of(4), HouseVeil.GHOST), "l'auvent ne lui coupe pas la moitié de la tête (%.2f)" % veil.opacity_of(4))
	check(veil.number("m") == 1 and veil.number("inconnue") == 0, "chaque maison a son numéro")
	# Le dessin : une maison qui s'efface n'est ni déplacée ni écrasée, elle passe dans les deux passes transparentes.
	var code := FileAccess.get_file_as_string("res://scripts/render/decor.gdshader")
	check(not code.contains("VERTEX.y = e") and code.contains("#ifdef VEIL"), "aucun étage ne se replie dans le dessin")
	var stuff := ShaderMaterial.new()
	stuff.shader = load("res://scripts/render/decor.gdshader")
	var pair := Veil.twin(stuff)
	check(pair.render_priority < (pair.next_pass as ShaderMaterial).render_priority and pair.shader.code.contains("depth_draw_always"), "la profondeur d'abord, la couleur ensuite : on ne voit que la peau")
	# Une pièce à part (façade, porte) : elle s'efface, garde son ombre, puis retrouve sa matière.
	var part := Node3D.new()
	root.add_child(part)
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	wall.material_override = MeshKit.mat(Color("#d9a060"))
	part.add_child(wall)
	var name_ := Label3D.new()
	part.add_child(name_)
	Veil.fade(part, 0.3, true)
	check(wall.material_override is ShaderMaterial and wall.get_child_count() == 1 and wall.get_child(0).visible and is_equal_approx(name_.modulate.a, 0.3), "une façade s'efface avec son enseigne et garde son ombre")
	Veil.fade(part, 1.0, true)
	check(wall.material_override == MeshKit.mat(Color("#d9a060")) and not wall.get_child(0).visible and name_.modulate.a == 1.0, "puis retrouve sa matière")
	part.queue_free()
	var kit := MeshKit.new()
	kit.box(0, 0, 0, 1, 1, 1, Color.WHITE)
	kit.house = 7
	kit.box(0, 0, 0, 1, 1, 1, Color.WHITE)
	var ids: PackedFloat32Array = kit.build().surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	check(ids[0] == 0.0 and ids[ids.size() - 1] == 7.0, "le numéro est dans le maillage")

	# Dans la vraie ville : en marchant dans des rues étroites, on ne perd presque jamais le joueur de vue.
	var b := WorldBuilder.new(w)
	b._decor_mat = ShaderMaterial.new()
	b._cut_mat = ShaderMaterial.new()
	b._number_houses()
	# La vue fixe (étape 35), de près et de loin.
	# side : au milieu de la rue, puis sur le trottoir sud des rues est-ouest des Quais (toits de tuiles, étape 33.B).
	var walks := [
		[CameraRig.PITCH, 32.0, ["loge", "carmes", "sucre", "jasmin", "sacristie"], false],
		[CameraRig.PITCH, 40.0, ["loge", "carmes", "sucre", "jasmin", "sacristie"], false],
		[CameraRig.PITCH, 32.0, ["bd", "quai_", "docks", "levant", "filets"], true]]
	for view: Array in walks:
		var pitch: float = view[0]
		var dist: float = view[1]
		b.veil.raise_all()
		var before := 0
		var after := 0
		var total := 0
		for i in w.net.streets.size():
			var sid := String(w.net.streets[i].id)
			if not (view[2] as Array).any(func(k: String): return sid.begins_with(k) if view[3] else sid == k):
				continue
			var s := 0.0
			while s < w.net.streets[i].length:
				var p := w.net.point_at(i, s)
				if view[3]:
					var d := w.net.dir_at(i, s)
					if absf(d.x) < 0.8:
						s += 0.15
						continue
					p += Vector2(-d.y, d.x) * signf(d.x) * (StreetNet.half_at(w.net.streets[i], s) + 1.5)
				var y := w.base_at(p)
				var c := Vector3(p.x, y + sin(pitch) * dist, p.y + cos(pitch) * dist)
				b.veil.update(p, y, w.net.dir_at(i, s) * 4.5, c, "foot", b._in_street, w.base_at, 1.0 / 30)
				if s > 6.0:
					total += 1
					var body := Vector3(p.x, y + 1.0, p.y)
					before += 1 if b.veil._near.any(func(k): return HouseVeil.hides(b.veil.houses[k], body, c)) else 0
					after += 1 if b.veil._near.any(func(k): return b.veil.fade[k] < 0.5 and HouseVeil.hides(b.veil.houses[k], body, c)) else 0
				s += 0.15
		# (Trottoir sud : on longe le mur des maisons, seul cas où elles doivent encore s'effacer.)
		check((view[3] or before < total * 0.3) and after < total * 0.03, "vue à %d° : joueur caché par une maison %d %% du chemin, plus que %.1f %% quand elles deviennent transparentes" % [roundi(rad_to_deg(pitch)), 100 * before / total, 100.0 * after / total])
		print("    %s, vue %d° : caché %.1f %% → %.1f %%" % ["trottoir sud des Quais" if view[3] else "rues étroites", roundi(rad_to_deg(pitch)), 100.0 * before / total, 100.0 * after / total])
	# Des rues à taille humaine : trois niveaux au plus pour les maisons générées.
	var tall: Array = ZONE.buildings.filter(func(x): return x.get("generated", false) and not x.has("use") and int(WorldBuilder.storeys(x)[0]) > 2)
	check(tall.is_empty(), "maisons générées : deux étages au plus (%d plus hautes)" % tall.size())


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
				check(not world.blocked(BusLine.door_point(st, along, 0.8), 0.25), "bus : la porte s'ouvre sur un trottoir libre à « %s » (%s)" % [st.name, BusLine.door_point(st, along, 0.8).round()])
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


## Étape 20.6–20.8 : GPS, missions, réputation, sauvegarde v14.
func _test_missions() -> void:
	const MDATA := preload("res://data/missions.gd")
	var w := ZoneWorld.new(ZONE)
	var g := RoadGraph.new(ZONE.get("roads", []))
	g.add_net(w.net)
	var route := g.route(Vector2(-200, -150), Vector2(400, 300))
	check(route.size() > 5, "le GPS trouve une route d'un bout à l'autre de la ville")
	# Réputation.
	var r := Reputation.new()
	check(r.level("melon") == "neutre" and r.hostile_gangs().is_empty(), "au départ, neutre avec tout le monde")
	check(r.change("melon", 35) == "apprécié" and r.liked("melon"), "rendre service fait monter la réputation")
	check(r.change("lapins", -50) == "ennemi" and r.hostile_gangs() == ["lapins"], "frapper une bande la rend hostile")
	r.change("lapins", -500)
	check(r.get_rep("lapins") == -100, "la réputation reste entre -100 et 100")
	# Données : chaque mission a un donneur connu, des étapes connues, des lieux valides.
	var kinds := ["goto", "steal_car", "deliver", "lose_police", "wanted", "knock", "talk"]
	for id: String in MDATA.MISSIONS:
		var m: Dictionary = MDATA.MISSIONS[id]
		var giver := String(m.giver)
		check(Jobs.DATA.CONTACTS.has(giver) or (giver.begins_with("phone:") and MDATA.PHONE.has(giver.substr(6))), "mission %s : donneur connu" % id)
		for st: Dictionary in m.steps:
			check(kinds.has(st.kind), "mission %s : étape « %s » connue" % [id, st.kind])
		for d: String in m.get("requires", {}).get("done", []):
			check(MDATA.MISSIONS.has(d), "mission %s : la mission requise %s existe" % [id, d])
	# Moteur : offre, début, étapes, fin.
	var ms := Missions.new()
	var spots := {}
	ms.resolve = func(at) -> Vector2:
		if not spots.has(str(at)):
			spots[str(at)] = Vector2(spots.size() * 100.0, 0)
		return spots[str(at)]
	var rep0 := Reputation.new()
	check(ms.offers("gaston", rep0) == ["melon_1"], "Gaston propose d'abord le colis")
	var ev := ms.start("melon_1")
	check(ev.size() == 1 and ev[0].kind == "step" and ms.target() != Vector2.INF, "la mission commence par un objectif")
	check(ms.offers("gaston", rep0).is_empty(), "une seule mission à la fois")
	var t := ms.target()
	ev = ms.update(0.5, {"pos": t, "vehicle": null, "stars": 0})
	check(ev.size() == 1 and ev[0].kind == "dialogue", "arrivé : un dialogue")
	check(ms.update(0.5, {"pos": t, "vehicle": null, "stars": 0}).is_empty(), "le moteur attend la fin du dialogue")
	ev = ms.dialogue_done()
	check(ev[0].kind == "step", "puis l'objectif suivant")
	ev = ms.update(0.5, {"pos": ms.target(), "vehicle": null, "stars": 0})
	check(ev.size() == 1 and ev[0].kind == "done" and int(ev[0].reward.money) == 250 and ms.done.has("melon_1"), "mission réussie, récompense")
	check(ms.offers("gaston", rep0).is_empty(), "la suite demande plus de réputation")
	rep0.change("melon", 15)
	check(ms.offers("gaston", rep0) == ["melon_2"], "avec la réputation, la suite s'ouvre")
	# Temps limite.
	ms.start("lapins_1")
	ev = ms.update(999.0, {"pos": Vector2(-9999, 0), "vehicle": null, "stars": 0})
	check(ev.size() == 1 and ev[0].kind == "failed" and ms.active.is_empty(), "trop tard : mission ratée")
	# Étape « wanted » : la police est prévenue, puis il faut la semer.
	var ms2 := Missions.new()
	ms2.resolve = ms.resolve
	ms2.done = ["lapins_1"]
	ms2.start("lapins_2")
	ev = ms2.update(0.1, {"pos": ms2.target(), "vehicle": null, "stars": 0})
	check(ev.any(func(e): return e.kind == "wanted") and ms2.step_def().kind == "lose_police", "« fais du bruit » : la police arrive")
	check(ms2.update(0.1, {"pos": Vector2.ZERO, "vehicle": null, "stars": 2}).is_empty(), "tant que la police suit, rien")
	ev = ms2.update(0.1, {"pos": Vector2.ZERO, "vehicle": null, "stars": 0})
	check(ev[0].kind == "done", "police semée : mission réussie")
	# Téléphone.
	check(ms.add_phone_contact("pivoine") and not ms.add_phone_contact("pivoine") and ms.messages.size() == 1, "un numéro arrive une fois, avec son message")
	# Sauvegarde v14 (et relecture d'une partie v13).
	var back := Missions.new()
	back.from_save(SaveManager.parse(JSON.stringify({"version": 14, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "missions": ms.to_save(), "rep": {"melon": 40, "lapins": "x"}})).missions)
	check(back.done.has("melon_1") and back.phone_contacts == ["pivoine"] and back.messages.size() == 1, "missions et téléphone se sauvegardent")
	var parsed := SaveManager.parse(JSON.stringify({"version": 14, "zone": "carillon", "driving": "", "vehicles": [],
		"player": {"x": 1, "y": 2, "facing": 0}, "rep": {"melon": 40, "lapins": "x"}}))
	check(parsed.rep == {"melon": 40}, "la réputation se relit (valeurs bizarres ignorées)")
	var v13 := SaveManager.parse(JSON.stringify({"version": 13, "zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 1, "y": 2, "facing": 0}}))
	check(not v13.is_empty() and v13.missions.is_empty() and v13.rep.is_empty(), "une partie d'avant se relit (ni mission ni réputation)")


## Lot D : nouvelles armes, bombe au poivre, fumigène, roulade, couverture, combo.
func _test_combat_d() -> void:
	var W = preload("res://data/weapons.gd")
	check(W.ORDER.size() == 12 and W.ORDER.has("smg") and W.ORDER.has("sniper"), "12 armes (lot D)")
	for id in W.ORDER:
		check(W.WEAPONS.has(id), "arme décrite : %s" % id)
		if id != "fists":
			check(PlantKit.has("weapon_" + id), "arme modelée : %s" % id)
	var world := ZoneWorld.new(ZONE)
	var combat := Combat.new(world)
	var nf := _nougat()
	var from := nf + Vector2(6, 7.5)
	# Bombe au poivre : tous ceux qui sont devant, pas ceux qui sont derrière.
	var front := [Npc.new(11, from + Vector2(2.5, 0.4), ""), Npc.new(12, from + Vector2(3.2, -0.6), "")]
	var back := Npc.new(13, from + Vector2(-2.0, 0), "")
	var res := combat.strike(from, 0.0, "pepper", front + [back], [])
	check(res.hits.size() == 2, "la bombe au poivre touche les deux passants devant (%d)" % res.hits.size())
	check(res.hits.all(func(h): return h.npc != back), "pas celui de derrière")
	# Fumigène : il tombe devant, pas à travers le mur de la supérette (au nord).
	var t := combat.strike(nf + Vector2(2, 3), -PI / 2, "smoke", [], [])
	check(t.has("land") and (t.land as Vector2).y > nf.y - 0.5, "le fumigène tombe avant le mur")
	var t2 := combat.strike(from, 0.0, "smoke", [], [])
	check(t2.has("land") and (t2.land as Vector2).distance_to(from) > 3.0 and (t2.land as Vector2).distance_to(from) <= 11.01, "il part à quelques mètres")
	# Nuage : il cache ce qui est dedans et derrière, puis se dissipe.
	var smoke := Smoke.new()
	smoke.add(Vector2(10, 0), 5.0, 6.0)
	smoke.update(2.0)
	check(smoke.inside(Vector2(11, 1)) and smoke.blocks(Vector2(0, 0), Vector2(20, 0)), "le nuage cache le joueur")
	check(not smoke.blocks(Vector2(0, 10), Vector2(20, 10)), "mais pas ce qui passe à côté")
	smoke.update(5.0)
	check(smoke.clouds.is_empty(), "le nuage se dissipe")
	# Roulade et couverture : les balles passent à côté.
	var p := Player.new()
	p.pos2 = Vector2(0, 0)
	check(p.exposure(Vector2(10, 0)) == 1.0, "à découvert, on peut être touché")
	p.cover = true
	p.cover_dir = Vector2(1, 0)
	check(p.exposure(Vector2(10, 1)) < 0.2, "l'abri arrête les balles qui viennent de son côté")
	check(p.exposure(Vector2(-10, 0)) == 1.0, "pas celles qui viennent de derrière")
	p.cover = false
	check(p.start_roll(Vector2(0, 1)) and p.exposure(Vector2(10, 0)) == 0.0, "en pleine roulade, rien ne touche")
	check(not p.start_roll(Vector2(1, 0)), "pas deux roulades à la fois")
	# Coups enchaînés : le troisième est un coup fort.
	var hits := [p.combo_hit(), p.combo_hit(), p.combo_hit()]
	check(hits == [false, false, true], "le troisième coup de suite est un coup fort")
	p.combo_t = 5.0
	check(not p.combo_hit(), "le combo retombe si on attend")
	p.free()
	for n in front + [back]:
		n.free()


## Lot D : barrages, herses, hélicoptère.
func _test_chase() -> void:
	var R = preload("res://data/rules.gd")
	const HANDLING := preload("res://data/handling.gd")
	# Le volant : la droite de la voiture, où qu'elle aille ; plus calme à grande vitesse ; la rue la tient quand on lâche.
	var wheel := WheelDrive.new()
	for heading: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		check(wheel.steer(0.016, 1.0, 1.0, heading, 8.0).steer > 0.9 and wheel.steer(0.016, -1.0, 1.0, heading, 8.0).steer < -0.9, "stick à droite : elle tourne à sa droite (cap %.0f°)" % rad_to_deg(heading))
	check(wheel.steer(0.016, 1.0, 1.0, 0.0, 30.0).steer < 0.85, "le volant est plus calme à grande vitesse")
	check(absf(wheel.steer(0.016, 0.3, 1.0, 0.0, 8.0).steer) < 0.25, "petit mouvement du stick, petite correction")
	check(wheel.steer(0.016, 0.0, 1.0, 0.2, 14.0, Vector2.RIGHT).steer < -0.2, "stick lâché : elle se remet dans l'axe de la rue")
	check(absf(wheel.steer(0.016, 0.0, 1.0, 1.2, 14.0, Vector2.RIGHT).steer) < 0.01, "en travers de la rue : elle n'est pas retenue")
	check(wheel.steer(0.016, 1.0, 1.0, 0.3, 14.0, Vector2.RIGHT).steer > 0.7, "stick à fond : la rue ne contrarie jamais le joueur")
	var keys := WheelDrive.new()
	var first: float = keys.steer(0.016, 1.0, 1.0, 0.0, 8.0, Vector2.ZERO, true).steer
	for i in 60:
		keys.steer(0.016, 1.0, 1.0, 0.0, 8.0, Vector2.ZERO, true)
	check(first < 0.2 and keys.steer(0.016, 1.0, 1.0, 0.0, 8.0, Vector2.ZERO, true).steer > 0.8, "au clavier, le volant se tourne peu à peu")
	check(OptionsMenu != null and Settings.steering in ["wheel", "point"], "les deux conduites sont dans les options")

	# Solidité : selon le modèle, jamais moins qu'avant ; le même choc abîme moins un 4×4 qu'une petite.
	var scene := Node3D.new()
	root.add_child(scene)
	var hurt := func(style: String) -> float:
		var v := Vehicle.new({"id": "t", "style": style, "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
		scene.add_child(v)
		v.damage(10.0)
		return Vehicle.MAX_HEALTH - v.health
	var small: float = hurt.call("puce")
	var plain: float = hurt.call("berline")
	var big: float = hurt.call("maquis")
	check(absf(plain - 24.0) < 2.0, "une berline encaisse deux fois mieux qu'avant (%.0f)" % plain)
	check(small > plain and plain > big, "petite, berline, 4×4 : de la plus fragile à la plus solide (%.0f, %.0f, %.0f)" % [small, plain, big])

	# La police : elle suit, se range quand on arrive de face, et une seule pousse à la fois.
	var w := ZoneWorld.new(ZONE)
	w.build_physics(scene)
	var npcs := NpcManager.new(w)
	scene.add_child(npcs)
	var cars: Array[Vehicle] = []
	var add_car := func(def: Dictionary) -> Vehicle:
		var v := Vehicle.new(def)
		cars.append(v)
		scene.add_child(v)
		return v
	var police := Police.new(w, npcs, add_car, func(v: Vehicle) -> void: cars.erase(v))
	scene.add_child(police)
	var player := Player.new()
	scene.add_child(player)
	police.points = float(R.WANTED_STEPS[2])
	for s in range(2, 6):
		check(float(R.CHASE.speed[s]) > float(R.CHASE.speed[s - 1]), "%d étoiles : la police roule plus vite" % s)
	# Une longue rue droite de la ville.
	var from := Vector2.INF
	var way := Vector2.ZERO
	var longest := 0.0
	for e: Array in police.roads.edges:
		var a: Vector2 = police.roads.nodes[e[0]].pos
		var b: Vector2 = police.roads.nodes[e[1]].pos
		if a.distance_to(b) > longest and w.clear_path(a, b, 1.5):
			longest = a.distance_to(b)
			from = a
			way = (b - a).normalized()
	var place := func(style: String, at: float, turned: bool, speed: float) -> Vehicle:
		var v: Vehicle = add_car.call({"id": "c%d" % cars.size(), "kind": "extra", "style": style, "color": "#3f6fb0", "x": 0, "y": 0, "heading": 0})
		v.place(from + way * at, way.angle() + (PI if turned else 0.0))
		v.speed = speed
		return v
	var mine: Vehicle = place.call("berline", longest * 0.5, false, 14.0)
	mine.occupied = true
	mine.speed = 14.0
	player.vehicle = mine
	player.pos2 = mine.pos2
	var cop: Vehicle = place.call("police", longest * 0.5 + 16.0, true, 14.0)
	var u := {"v": cop, "state": "drive", "aboard": 2, "crew": [], "repath": 0.0, "stuck": 0.0, "reverse": 0.0}
	police.units.append(u)
	check(police._pursue(u, 1.0 / 60, mine, cars) and cop.ai_controls.throttle < 0.0, "de face, la voiture de police freine au lieu de foncer")
	cop.place(mine.pos2 - way * 5.0, way.angle())
	cop.speed = 16.0
	check(police._pursue(u, 1.0 / 60, mine, cars) and cop.ai_controls.throttle < 0.0, "derrière, elle garde sa distance")
	cop.place(mine.pos2 - way * 11.0, way.angle())
	cop.speed = 12.0
	police._ram_t = 0.0
	police._take_turns(0.1, player)
	check(police._rammer == cop, "de temps en temps, une voiture vient pousser")
	police._take_turns(float(R.CHASE.ram_for) + 0.1, player)
	check(police._rammer == null and police._ram_t >= float(R.CHASE.ram_every[0]), "puis elle laisse le joueur respirer (%.0f s)" % police._ram_t)
	check(float(R.ARREST_TIME_CAR) > float(R.ARREST_TIME), "au volant, on a un peu plus de temps pour repartir")
	scene.queue_free()


func _test_police_d() -> void:
	var R = preload("res://data/rules.gd")
	var w := ZoneWorld.new(ZONE)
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
	var player := Player.new()
	scene.add_child(player)
	var car: Vehicle = add_car.call({"id": "fuite", "kind": "extra", "style": "berline", "color": "#3f6fb0", "x": 0, "y": 0, "heading": 0})
	player.vehicle = car
	police.points = float(R.WANTED_STEPS[3])
	# Barrage : on cherche une longue route droite et on se place 90 m avant.
	var made := false
	for e: Array in police.roads.edges:
		var a: Vector2 = police.roads.nodes[e[0]].pos
		var b: Vector2 = police.roads.nodes[e[1]].pos
		if a.distance_to(b) < 2.0:
			continue
		var dir := (b - a).normalized()
		var start := a.lerp(b, 0.5) - dir * 90.0
		if not w.clear_path(start, a, 1.0):
			continue
		if w.blocked(start, 1.0):
			continue
		car.place(start, dir.angle())
		if police.spawn_roadblock(car, cars):
			made = true
			break
	check(made, "un barrage se pose devant la voiture en fuite")
	var blocks := police.units.filter(func(u): return u.get("roadblock", false))
	check(blocks.size() >= 1 and blocks.size() <= 2, "une ou deux voitures en travers (%d)" % blocks.size())
	check(blocks.all(func(u): return u.state == "parked" and not u.crew.is_empty()), "avec un agent chacune")
	check(police.spikes.size() == 1, "à 4 étoiles, une herse avant le barrage")
	# Herse : une voiture qui passe dessus crève, pas la police.
	if not police.spikes.is_empty():
		var sp: Dictionary = police.spikes[0]
		var mid: Vector2 = ((sp.a as Vector2) + (sp.b as Vector2)) / 2.0
		car.place(mid, 0.0)
		car.speed = 10.0
		var ev := []
		police._spikes(0.1, cars, ev)
		check(car.flat.all(func(f): return f) and ev.size() == 1, "la herse crève les quatre pneus")
		var cop: Vehicle = blocks[0].v
		var keep: Vector2 = cop.pos2
		cop.place(mid, 0.0)
		cop.speed = 10.0
		police._spikes(0.1, cars, [])
		check(not cop.flat.has(true), "pas ceux de la police")
		cop.place(keep, 0.0)
		cop.speed = 0.0
		car.speed = 0.0
	# Hélicoptère : il arrive à 4 étoiles et voit le joueur dehors, pas dedans ni dans la fumée.
	player.vehicle = null
	player.pos2 = _street_pt(w, "ring_n", 0.5)
	police.last_known = player.pos2
	var events := []
	for i in 30 * 12:
		events.append_array(police.update(1.0 / 30, player, cars))
	check(events.any(func(e): return e.kind == "heli") and not police.heli.is_empty(), "un hélicoptère arrive à 4 étoiles")
	check(police.heli_sees(player.pos2), "il voit le joueur dehors (à %.0f m)" % (police.heli.pos as Vector2).distance_to(player.pos2))
	var inside: Vector2 = (w.interiors[0].inner as Rect2).get_center()
	check(not police.heli_sees(inside) or (police.heli.pos as Vector2).distance_to(inside) > R.HELI_SIGHT, "pas à l'intérieur")
	police.smoke.add(player.pos2, 6.0, 10.0)
	police.smoke.update(2.0)
	check(not police.heli_sees(player.pos2), "pas dans la fumée")
	police.clear()
	check(police.heli.state == "leave" and police.spikes.is_empty(), "semé : l'hélicoptère s'en va, la herse est ramassée")
	police.points = 0.0
	for i in 30 * 15:
		police.update(1.0 / 30, player, cars)
	check(police.heli.is_empty(), "il disparaît au loin")

	# Gangs armés : chaque membre a son arme ; un Chapeau-Melon au pistolet tire de loin.
	var melons := npcs.npcs.filter(func(n): return n.has_meta("gang") and n.get_meta("gang") == "melon")
	check(melons.any(func(n): return n.get_meta("arm") == "pistol"), "des Chapeaux-Melon ont un pistolet")
	var lapins := npcs.npcs.filter(func(n): return n.has_meta("gang") and n.get_meta("gang") == "lapins")
	check(lapins.any(func(n): return n.get_meta("arm") == "bat"), "des Lapins ont une batte")
	var gunman: Npc = melons.filter(func(n): return n.get_meta("arm") == "pistol")[0]
	var st := w.net.street("ring_n")
	var si := w.net.streets.find(st)
	player.pos2 = w.net.point_at(si, float(st.length) * 0.5)
	gunman.pos2 = w.net.point_at(si, float(st.length) * 0.5 + 8.0)
	gunman.state = Npc.State.FIGHT
	gunman.timer = 20.0
	player.health = 100.0
	var shots := 0
	for i in 30 * 8:
		var ev := []
		npcs._fight(gunman, 1.0 / 30, player, ev)
		shots += ev.filter(func(e): return e.get("kind") == "shot").size()
		gunman.pos2 = w.net.point_at(si, float(st.length) * 0.5 + 8.0)
	check(shots >= 3 and player.health < 100.0, "il tire à 8 m (%d coups, santé %.0f)" % [shots, player.health])
	npcs.smoke = police.smoke
	police.smoke.add(gunman.pos2.lerp(player.pos2, 0.5), 5.0, 10.0)
	police.smoke.update(2.0)
	shots = 0
	for i in 30 * 4:
		var ev := []
		npcs._fight(gunman, 1.0 / 30, player, ev)
		shots += ev.filter(func(e): return e.get("kind") == "shot").size()
	check(shots == 0, "pas à travers la fumée")
	scene.queue_free()
	await process_frame


func _test_economy() -> void:
	var E := preload("res://data/economy.gd")
	var G := preload("res://data/garage.gd")
	const VEHICLES := preload("res://data/vehicles.gd")
	# Porte-monnaie : le sale part d'abord, le notaire n'en veut pas.
	var p := Player.new()
	p.money = 100
	p.dirty = 80
	check(p.pay(120) and p.dirty == 0 and p.money == 60, "l'argent sale part en premier")
	p.dirty = 5000
	check(not p.can_pay(500, true) and not p.pay(500, true) and p.money == 60, "l'argent sale ne paie pas ce qui demande du propre")
	check(not p.pay(9999) and p.dirty == 5000, "rien n'est pris si l'on n'a pas assez")
	# Commerces : achat, recette, blanchiment, plafonds.
	var eco := Economy.new()
	check(eco.buy("nougat", p) != "" and not eco.has("nougat"), "pas de commerce avec de l'argent sale")
	check(eco.buy("laverie", p) == "" and p.dirty == 3500, "sauf la laverie, qui ne regarde pas les billets")
	check(eco.buy("laverie", p) != "", "on n'achète pas deux fois")
	var put := eco.deposit("laverie", p)
	check(put == eco.stock_cap("laverie") and p.dirty == 3500 - put, "on dépose ce que la machine peut contenir (%d €)" % put)
	eco.work(Economy.DAY)
	var o: Dictionary = eco.owned.laverie
	var want := 120.0 + 600.0 * (1.0 - E.WASH_TAX)
	check(absf(float(o.till) - want) < 1.0, "une journée : la recette et l'argent lavé, moins les impôts (%.0f €)" % float(o.till))
	var before := p.money
	var got := eco.collect("laverie", p)
	check(p.money == before + got and got > 600 and int(o.till) == 0, "vider la caisse donne de l'argent propre")
	for i in 400:
		eco.work(Economy.DAY / 40.0)
	check(float(o.stock) <= 0.01 and eco.full("laverie"), "au bout de dix jours tout est lavé et la caisse est pleine")
	check(float(o.till) <= 120.0 * E.TILL_DAYS + 600.0 * E.STOCK_DAYS, "la caisse a une limite (%.0f €)" % float(o.till))
	p.money = 100000
	check(eco.upgrade("laverie", p) == "" and eco.upgrade("laverie", p) == "" and eco.upgrade("laverie", p) != "", "deux travaux, pas trois")
	check(eco.hire("laverie", p) == "" and eco.hire("laverie", p) != "", "un seul gérant")
	eco.collect("laverie", p)
	var paid := eco.work(Economy.DAY * 1.01)
	check(paid > 100, "le gérant verse la recette chaque jour (%d €)" % paid)
	check(is_equal_approx(eco.income("laverie", 0.5), 120.0), "une bande hostile fait fuir la moitié des clients")
	# Dormir ne rapporte jamais plus que le temps joué.
	var idle := Economy.new()
	idle.owned.sardine = {"level": 0, "manager": false, "till": 0.0, "stock": 0.0, "hide": 0.0}
	for i in 20:
		idle.skip(Economy.DAY / 2.0)
	check(float(idle.owned.sardine.till) == 0.0, "dormir sans arrêt ne rapporte rien")
	idle.play(Economy.DAY * 0.25)
	for i in 5:
		idle.skip(Economy.DAY / 2.0)
	check(absf(float(idle.owned.sardine.till) - 740.0 * 0.5) < 2.0, "la nuit rapporte, à hauteur du temps joué")
	# Ennuis : amende selon les étoiles, plafonnée.
	check(Economy.fine(3, 100000) == E.FINES[3] and Economy.fine(5, 100) == 25, "amende selon les étoiles, jamais plus d'un quart")
	check(E.rank_of(0) == 0 and E.rank_of(10000) == 2 and E.rank_of(9999999) == E.RANKS.size() - 1, "titres selon la fortune")
	check(eco.promote(12000) == 2 and eco.promote(50) == -1 and eco.rank == 2, "un titre gagné ne se perd pas")
	# Tarifs : du moins cher au plus cher, tout se rembourse en un temps raisonnable.
	var last := 0
	for id: String in E.BUSINESSES:
		var b: Dictionary = E.BUSINESSES[id]
		check(b.price > last and float(b.price) / b.income > 11.0 and float(b.price) / b.income < 22.0, "%s : remboursé en %.0f journées" % [b.name, float(b.price) / b.income])
		last = b.price
	for e: Array in G.CATALOG:
		check(VEHICLES.STYLES.has(e[0]) and G.resale(e[0], 100.0) < int(e[2]) and G.fee(e[0], G.INSURANCE) < int(e[2]) / 2, "concession : %s" % e[1])
	_balance(E)
	# Les treize commerces et les trois nouveaux lieux existent, avec une place pour leur pancarte.
	var w := ZoneWorld.new(ZONE)
	var found := {}
	for it: Dictionary in w.interiors:
		var id := String(it.def.id)
		if Economy.known(id):
			var at := MoneySigns.spot(it)
			found[id] = true
			check(not w.blocked(at + Vector2(0.2, 0.9), 0.3), "on peut se tenir devant la pancarte : %s" % id)
		if id in ["laverie", "concession", "atelier"]:
			check(w.district(it.door_outside) != {} and it.def.has("keeper"), "%s a sa place en ville et son patron" % it.def.name)
		if id == "atelier":
			var b: Dictionary = it.def.garage.bay
			var c := Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
			check(not w.blocked(c, 1.2) and w.blocked(Vector2(it.def.garage.box.x + 3.0, it.def.garage.box.y + 1.5), 0.3), "la dalle de l'atelier est libre, son box est fermé")
			check(w.clear_path(c, c + Vector2(0, 8.0), 1.0), "une voiture y entre depuis la rue")
	for id: String in E.BUSINESSES:
		check(found.has(id), "le commerce %s est en ville" % id)
	# Voitures à soi.
	var cars := MyCars.new()
	var c1 := cars.add("fleche", "#c5352c")
	var c2 := cars.add("puce", "#e8c33c")
	check(c1.id != c2.id and MyCars.fee(c1) == G.DELIVERY, "deux voitures, le voiturier à prix fixe")
	c1.state = "out"
	c1.tune = {"engine": 3, "tyres": 1, "armor": 2, "brakes": 1}
	var v := Vehicle.new(MyCars.def_of(c1, Vector3(1, 2, 0.5)))
	var stock := Vehicle.new({"id": "s", "kind": "extra", "style": "fleche", "color": "#ffffff", "x": 0.0, "y": 0.0, "heading": 0.0})
	check(v.spec.max_speed > stock.spec.max_speed and v.spec.accel > stock.spec.accel and v.spec.brake > stock.spec.brake, "préparée, elle va plus vite et freine mieux")
	check(VEHICLES.spec("fleche").max_speed == stock.spec.max_speed, "les autres voitures du même modèle ne changent pas")
	v.damage(8.0)
	stock.damage(8.0)
	check(v.health > stock.health, "le blindage encaisse (%.0f contre %.0f)" % [v.health, stock.health])
	v.puncture(0)
	stock.puncture(0)
	check(not v.flat[0] and stock.flat[0], "pneus increvables")
	check(not cars.follow(v) and c1.health == v.health and cars.out() == c1, "la fiche suit la voiture")
	v.health = 0.0
	check(cars.follow(v) and c1.state == "lost" and MyCars.fee(c1) == G.fee("fleche", G.INSURANCE), "détruite : l'assurance la rend")
	v.free()
	stock.free()
	# Sauvegarde : aller-retour, données abîmées, partie d'avant.
	var raw = JSON.parse_string(JSON.stringify({"economy": eco.to_save(), "cars": cars.to_save()}))
	var e2 := Economy.clean(raw.economy)
	check(e2.owned.laverie.level == 2 and e2.owned.laverie.manager and e2.rank == 2, "commerces sauvegardés")
	var l2 := MyCars.clean(raw.cars)
	check(l2.size() == 2 and l2[0].tune.engine == 3 and l2[0].state == "lost", "voitures sauvegardées")
	check(Economy.clean({"owned": {"rien": {}, "nougat": {"level": 99, "till": -5}}}).owned.nougat.level == 2 and MyCars.clean([{"id": 4}, 7]).is_empty(), "une sauvegarde abîmée ne casse rien")
	var old := SaveManager.parse(JSON.stringify({"version": 15, "zone": "port-mirabelle", "player": {"x": 1, "y": 2, "facing": 0, "money": 4200}, "vehicles": []}))
	check(old.player.money == 4200 and old.player.dirty == 0 and old.fortune.economy.owned.is_empty(), "l'argent d'une partie d'avant est propre")
	p.free()


## L'équilibre : on joue la partie en accéléré avec les vrais tarifs et la vraie logique. Chaque journée (18 min)
## rapporte tant de propre et de sale ; tout va dans le commerce suivant, le sale à la lessive.
func _balance(E: GDScript) -> void:
	for kind: Array in [["honnête", 550, 0], ["petit voyou", 150, 700], ["braqueur", 0, 2600]]:
		var p := Player.new()
		var eco := Economy.new()
		p.money = 50
		var first := -1.0
		var all := -1.0
		for day in 200:
			p.money += int(kind[1])
			p.dirty += int(kind[2])
			for id: String in eco.owned:
				eco.collect(id, p)
				eco.deposit(id, p)
			for id: String in E.BUSINESSES:
				if not eco.has(id) and eco.buy(id, p) == "":
					eco.deposit(id, p)
			eco.work(Economy.DAY)
			if first < 0.0 and not eco.owned.is_empty():
				first = (day + 1) * Economy.DAY / 3600.0
			if eco.owned.size() == E.BUSINESSES.size():
				all = (day + 1) * Economy.DAY / 3600.0
				break
		check(first > 0.0 and first <= 1.3, "%s : premier commerce en %.1f h" % [kind[0], first])
		check(all > 10.0 and all < 30.0, "%s : toute la ville en %.0f h" % [kind[0], all])
		p.free()


## Étape 41, lot A : chaque imprévu a sa scène, chaque inconnu son histoire, et on peut les approcher.
func _test_strangers() -> void:
	var w := ZoneWorld.new(ZONE)
	const E := preload("res://data/encounters.gd")
	const D := preload("res://data/strangers.gd")
	for id: String in E.LIST:
		check(StreetSide.SCENES.has(id), "imprévu %s : sa scène existe" % id)
		var e: Dictionary = E.LIST[id]
		check(e["drive"] or e["foot"], "imprévu %s : à pied ou en voiture" % id)
	check(StreetSide.SCENES.size() == E.LIST.size(), "autant de scènes que d'imprévus")
	for id: String in D.WHO:
		var who: Dictionary = D.WHO[id]
		check(StrangersSide.TALES.has(id), "%s : son histoire existe" % who.name)
		check(Npc.LOOKS.NAMED.has(who.name), "%s : son apparence" % who.name)
		var at := Vector2(who.at[0], who.at[1])
		check(not w.is_sea(at) and not w.blocked(at, 0.4), "%s : il ne se tient ni dans un mur ni dans l'eau" % who.name)
		check(who.chapters.size() == 3, "%s : trois chapitres" % who.name)
		for c: Dictionary in who.chapters:
			check(not c.intro.is_empty() and not c.outro.is_empty() and int(c.pay[0]) > 0, "%s, « %s » : il parle et il remercie" % [who.name, c.title])
			for line: String in c.intro + c.outro + c.get("poor", []):
				check(line.length() < 190, "%s : une réplique tient dans la boîte (%d)" % [who.name, line.length()])
	# Un camion et une voiture attelés en travers : on les contourne, on ne court pas sur place contre la tôle.
	var bed := Vector2(54.0, -57.0)
	var truck := Vehicle.new({"id": "t1", "kind": "extra", "style": "depanneuse", "x": bed.x - 1.2, "y": bed.y - 2.5, "heading": -119, "color": "#ffffff"})
	var towed := Vehicle.new({"id": "t2", "kind": "extra", "style": "citadine", "x": bed.x + 1.5, "y": bed.y + 2.5, "heading": -119, "color": "#ffffff"})
	root.add_child(truck)
	root.add_child(towed)
	var pair: Array[Vehicle] = [truck, towed]
	var foot := Vector2(53.05, -56.18)
	var goal := Vector2(55.55, -57.38)
	var clean := true
	var steps := 0
	while foot.distance_to(goal) > 0.3 and steps < 120:
		foot += (Detour.next(w, pair, foot, goal) - foot).limit_length(0.2)
		clean = clean and not Detour._barred(pair, foot, foot)
		steps += 1
	check(foot.distance_to(goal) <= 0.3 and clean, "on contourne deux véhicules attelés sans les traverser (%d pas)" % steps)
	check(Detour.next(w, pair, bed + Vector2(6, 0), bed + Vector2(6, 3)) == bed + Vector2(6, 3), "rien en travers : tout droit")
	# Les secours pressés ne renversent personne : à côté de quelqu'un, ils ne forcent et ne reculent qu'au pas.
	var pilot := RoutePilot.new()
	pilot.set_path([truck.pos2, truck.pos2 + truck.forward * 30.0])
	pilot.bold = true
	pilot._back = 1.0
	truck.speed = -3.5
	var behind := [{"pos": truck.pos2 - truck.forward * 4.0, "r": 0.5, "vel": Vector2.ZERO, "soft": true}]
	check(float(pilot.think(0.016, truck, behind).throttle) > 0.0 and float(pilot.think(0.016, truck, []).throttle) < 0.0, "les secours ne reculent pas sur quelqu'un")
	truck.queue_free()
	towed.queue_free()
	# Rien au milieu d'une rue, d'un quartier à l'autre (une voiture lancée s'y écrasait).
	var stuck := []
	for i in w.net.streets.size():
		var st: Dictionary = w.net.streets[i]
		if not StreetNet.is_road(st) and st.kind != "track":
			continue
		var s := 0.0
		while s < float(st.length):
			for o: float in [-0.6, 0.0, 0.6]:
				var q := w.net.point_at(i, s) + w.net.dir_at(i, s).orthogonal() * StreetNet.half_at(st, s) * o
				if w.blocked(q, 0.5) and not w.is_sea(q):
					stuck.append("%s %s" % [st.id, q.round()])
			s += 1.5
	check(stuck.is_empty(), "aucun obstacle au milieu d'une rue : %s" % [stuck.slice(0, 4)])


## Étape 41, lot B : parcours, adversaires, notes du copilote, palmarès.
func _test_races() -> void:
	const D := preload("res://data/races.gd")
	var w := ZoneWorld.new(ZONE)
	check(D.ORDER.size() == D.RACES.size(), "toutes les courses sont rangées")
	for id: String in D.ORDER:
		var r: Dictionary = D.RACES[id]
		var path := RacePath.build(w, r.via, r.kind == "loop", r.get("track", false), [], Vector2(r.line[0], r.line[1]))
		check(path != null and path.size() > 100, "%s : le parcours se construit" % r.name)
		if path == null:
			continue
		var gap := 0.0
		var wall := 0
		var sea := 0
		for k in path.size():
			if path.loop or k + 1 < path.size():
				gap = maxf(gap, path.at(k).distance_to(path.at(k + 1)))
			wall += 1 if w.blocked(path.at(k), 0.9) else 0
			sea += 1 if w.is_sea(path.at(k)) else 0
		var bends := 0.0
		for k in range(-17, 14):
			bends += absf(path.bend_at(k))
		check(bends < 0.7, "%s : on part en ligne droite (%.2f)" % [r.name, bends])
		check(gap < 3.2, "%s : la piste est continue (%.1f m)" % [r.name, gap])
		check(wall == 0 and sea == 0, "%s : rien sur la piste (%d, %d)" % [r.name, wall, sea])
		check(path.length() * int(r.laps) > 700.0, "%s : assez long (%d m)" % [r.name, int(path.length() * int(r.laps))])
		check(r.rivals.size() <= 5 and r.rivals.all(func(e: String) -> bool: return D.RIVALS.has(e)), "%s : ses adversaires existent" % r.name)
		check(int(r.prize[0]) > int(r.prize[1]) and int(r.prize[1]) > int(r.prize[2]) and int(r.prize[2]) > int(r.fee) * 0.9, "%s : la troisième place rembourse la mise" % r.name)
	for id: String in D.RIVALS:
		var r: Dictionary = D.RIVALS[id]
		check(Npc.LOOKS.NAMED.has(r.name), "%s a son apparence" % r.name)
		check(preload("res://data/vehicles.gd").STYLES.has(r.car), "%s a sa voiture" % r.name)
	for s: Dictionary in D.RALLY.stages:
		var path := RacePath.build(w, s.via, false, true)
		check(path != null and path.length() > 500.0, "spéciale « %s »" % s.name)
		if path:
			check(path.notes.size() >= 4, "« %s » : %d notes" % [s.name, path.notes.size()])
			var pace := path.length() / float(s.par)
			check(pace > 13.0 and pace < 18.0, "« %s » : un temps à battre honnête (%.1f m/s)" % [s.name, pace])
			for k in path.size():
				if w.blocked(path.at(k), 0.9):
					check(false, "« %s » : obstacle en %s" % [s.name, path.at(k)])
					break
	# Le tableau du rallye est classé, et bouge avec le nombre de spéciales courues.
	var a := RaceSide.crews(1)
	var b := RaceSide.crews(3)
	check(float(a[0][1]) < float(a[1][1]) and float(b[0][1]) > float(a[0][1]) * 2.0, "les équipages sont classés")
	# Le palmarès et les histoires passent dans la sauvegarde ; une valeur absurde est écartée.
	var path := "user://test_races.json"
	var sv := SaveManager.new(path)
	sv.write({"zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 1.0, "y": 2.0, "facing": 0.0},
		"races": {"best": {"port": [1, 98.5, 31.2, 2], "lune": [1, 2.0, 3.0, 4]}, "rally": [2, 190.0], "duels": [3, 1]}})
	var back := sv.load_game()
	check(back.races.best.has("port") and int(back.races.best.port[0]) == 1 and not back.races.best.has("lune"), "relit le palmarès")
	check(int(back.races.rally[0]) == 2 and int(back.races.duels[0]) == 3, "relit le rallye et les duels")
	check(SaveManager.parse(JSON.stringify({"version": 17, "zone": "carillon", "driving": "", "vehicles": [], "player": {"x": 1.0, "y": 2.0, "facing": 0.0}})).get("races", {}).get("best", {}).is_empty(), "une partie d'avant n'a couru aucune course")
	for id: String in ["race_beep", "race_go", "race_gate", "race_lap", "race_win", "crowd_cheer"]:
		check(ResourceLoader.exists("res://assets/sounds/%s.wav" % id), "son %s" % id)
	for id: String in ["rc_cone_0", "rc_tyres_0", "rc_bale_0", "rc_arch_0", "rc_board_l", "rc_board_r", "rc_totem_0", "rc_stand_0", "m_checker_0", "m_flag_0", "m_cup_0"]:
		check(PlantKit.has(id), "%s est modelé" % id)


## On peut aller à pied de from à to dans la salle (portes comptées ouvertes), à moins de near mètres.
func _reaches(w: ZoneWorld, from: Vector2, to: Vector2, near := 1.3) -> bool:
	var line := w.halls.path(from, to)
	return line.size() > 1 and line[line.size() - 2].distance_to(to) < near


## Étape 41, lot D : distributeurs, fourgon blindé, villas, réception de la bastide.
func _test_coups() -> void:
	# Distributeurs : contre la vitrine, visibles (ni derrière la pancarte « à vendre », ni devant la porte).
	var streets := ZoneWorld.new(ZONE)
	var seen_atms := 0
	for id: String in TowHook.DATA.ATMS:
		for it: Dictionary in streets.interiors:
			if String(it.def.id) == TowHook.DATA.ATMS[id]:
				var at := TowHook.wall_spot(streets, it)
				var board: float = it.def.x + it.def.w * float(it.def.door.at) + TowHook.ECONOMY.sign_offset(it.def.door).x if TowHook.ECONOMY.BUSINESSES.has(it.def.id) else INF
				if at != Vector2.INF and absf(at.x - (it.door_outside as Vector2).x) >= 1.9 and absf(at.x - board) >= 1.7:
					seen_atms += 1
				else:
					print("  distributeur mal placé : ", id, " ", at)
	check(seen_atms == TowHook.DATA.ATMS.size(), "%d distributeurs bien visibles devant leur boutique" % seen_atms)
	const C := preload("res://data/coups.gd")
	const GALA := preload("res://data/gala.gd")
	const HEISTS := preload("res://data/heists.gd")
	const GRAND := preload("res://data/grand.gd")
	const RULES_ := preload("res://data/rules.gd")
	var w := ZoneWorld.new(ZONE)
	var shops := w.interiors.map(func(it: Dictionary) -> String: return it.def.id)
	for id: String in C.ATMS:
		check(shops.has(C.ATMS[id]), "distributeur %s : sa boutique existe" % id)
	for crime: String in [C.ATM.crime, C.CONVOY.crime, C.VILLA.crime, GALA.CRIME]:
		check(RULES_.CRIMES.has(crime), "le délit « %s » est connu de la police" % crime)
	var last := -1.0
	for stop: Array in C.CONVOY.round:
		check(shops.has(stop[0]) and stop[1] > last, "le fourgon passe à %s à %.1f h" % stop)
		last = stop[1]
	# Les villas : tout ce qui se vole, se fouille ou se tape est à portée de pas depuis la porte.
	for id: String in C.VILLAS:
		var h := w.halls.behind(id)
		check(not h.is_empty(), "%s : une façade et une salle" % id)
		if h.is_empty():
			continue
		var o := Vector2(h.it.def.x, h.it.def.y)
		var sp: Dictionary = h.it.def.spots
		for what: String in ["keypad", "phone", "water", "safe"]:
			check(_reaches(w, h.entry, o + Vector2(sp[what][0], sp[what][1])), "%s : on atteint « %s »" % [id, what])
		var far := []
		for l: Array in sp.loot:
			if not _reaches(w, h.entry, o + Vector2(l[1], l[2]), 1.5):
				far.append(l[0])
		check(far.is_empty(), "%s : tout le butin est à portée : %s" % [id, far])
		check(sp.loot.size() >= 6, "%s : %d objets de valeur" % [id, sp.loot.size()])
	# Le boîtier à code : le voyant dit quelle touche est bonne ; en les essayant toutes, on finit par ouvrir.
	for known in [false, true]:
		var t := HeistTouch.code(known)
		t.rng.seed = 5
		var tries := 0
		var open := false
		for i in 900:
			var press := i % 10 == 5
			if t.step(1.0 / 30.0, 1.0 if i % 10 < 2 and t.tried.has(t.sel) else 0.0, press, press).has("done"):
				open = true
				break
			tries += 1 if press else 0
		check(open and tries <= 40, "code %s : ouvert en %d essais" % ["connu" if known else "à deviner", tries + 1])
	# La bastide.
	var h := w.halls.behind("bastide")
	check(h.has("back") and h.back.has("landing"), "bastide : une porte de service")
	var s: Dictionary = h.it.def.spots
	var o := Vector2(h.it.def.x, h.it.def.y)
	check(w.halls.at(h.back.street) == -1 and (h.back.street as Vector2).distance_to(h.street) > 8.0, "elle donne ailleurs que la grande porte")
	check(not w.blocked(h.back.landing, Player.RADIUS), "palier des cuisines libre")
	for what: String in ["pass", "chef", "desk", "study_door", "cellar_door", "plinth"]:
		check(_reaches(w, h.back.landing + Vector2(0, -2), o + Vector2(s[what][0], s[what][1])), "bastide : on atteint « %s » depuis les cuisines" % what)
	var bad := []
	for list: String in ["host", "guests", "cash"]:
		for q: Array in s[list]:
			if not _reaches(w, h.back.landing + Vector2(0, -2), o + Vector2(q[0], q[1])):
				bad.append("%s %s" % [list, q])
	for route: Array in [s.guard_a, s.guard_b] + s.waiters:
		for q: Array in route:
			if w.blocked(o + Vector2(q[0], q[1]), 0.3):
				bad.append("ronde %s" % [q])
	check(bad.is_empty(), "bastide : personne dans un meuble %s" % [bad])
	# Entre deux passages, le couloir reste assez longtemps sans regard devant la cave et le bureau.
	for spot: String in ["study_door", "cellar_door"]:
		var here := Vector2(s[spot][0], s[spot][1])
		var free := 0.0
		var best := 0.0
		var walkers := [s.guard_a, s.guard_b].map(func(r: Array) -> Dictionary: return {"r": r, "at": Vector2(r[0][0], r[0][1]), "leg": 0, "stay": float(r[0][2]), "way": 0.0})
		for i in 3000:
			var seen := false
			for g: Dictionary in walkers:
				if g.stay > 0.0:
					g.stay -= 1.0 / 30.0
				else:
					var goal := Vector2(g.r[g.leg][0], g.r[g.leg][1])
					if (g.at as Vector2).distance_to(goal) < 0.3:
						g.stay = float(g.r[g.leg][2])
						g.leg = (int(g.leg) + 1) % (g.r as Array).size()
					else:
						g.way = (goal - (g.at as Vector2)).angle()
						g.at = (g.at as Vector2).move_toward(goal, 1.9 / 30.0)
				var rel: Vector2 = here - (g.at as Vector2)
				seen = seen or (rel.length() < GALA.HEAR or rel.length() < GALA.SIGHT and absf(angle_difference(g.way, rel.angle())) < StrangerTale.HALF)
			free = 0.0 if seen else free + 1.0 / 30.0
			best = maxf(best, free)
		check(best > 6.0, "bastide, %s : %.0f s sans regard" % [spot, best])
	for q: Array in GALA.LOOKOUTS:
		check(not w.blocked(Vector2(q[0], q[1]), 0.4) and Vector2(q[0], q[1]).distance_to(h.street) < 60.0, "un point de vue sur la bastide")
	check(GALA.EXCUSES.filter(func(e: Array) -> bool: return e[1]).size() == 1, "une seule bonne excuse")
	var top := 0
	for id: String in HEISTS.SITES:
		top = maxi(top, int(HEISTS.SITES[id].level))
	check(top == 5 and int(StrangersSide.DATA.WHO.seraphin.chapters[2].pay[0]) >= 42000, "le grand coup paie au moins autant que la plus grosse banque")


## Étape 41, lot C : secours, caméras de rue, radio.
func _test_rescue() -> void:
	const R := preload("res://data/rescue.gd")
	const RADIO := preload("res://data/radio.gd")
	const V := preload("res://data/vehicles.gd")
	var w := ZoneWorld.new(ZONE)
	for id: String in R.UNITS:
		var u: Dictionary = R.UNITS[id]
		var spec: Dictionary = V.spec(u.style)
		check(not spec.is_empty() and spec.length > 4.0, "%s : son véhicule existe" % u.label)
		check(R.LOOKS[id].size() >= 1 and not (u.names as Array).is_empty(), "%s : son équipage" % u.label)
		for l: Dictionary in R.LOOKS[id]:
			for k in ["skin", "shirt", "pants", "hair", "outfit"]:
				check(l.has(k), "%s : %s" % [u.label, k])
	for s: Dictionary in RADIO.STATIONS:
		check(ResourceLoader.exists("res://assets/sounds/radio_%s.ogg" % s.id), "%s : sa musique" % s.name)
		check(RADIO.CHAT.has(s.id) and (RADIO.CHAT[s.id] as Array).size() >= 3, "%s : son animateur parle" % s.name)
	for style: String in RADIO.TUNED:
		check(RADIO.STATIONS.any(func(s: Dictionary) -> bool: return s.id == RADIO.TUNED[style]), "%s : réglée sur une vraie station" % style)
	for list: Array in RADIO.NEWS.values():
		for l: String in list:
			check(l.length() < 110, "une brève tient sur la plaque (%d)" % l.length())
	# Les gens arrivent par une rue : partout en ville, une chaussée à moins de ROAD_REACH.
	var far := 0
	var all := 0
	for id: String in w.nodes:
		var at: Vector2 = w.nodes[id].pos
		if at.y < -230.0 or w.is_sea(at):
			continue
		all += 1
		var near: Dictionary = w.net.nearest(at)
		far += 1 if near.is_empty() or float(near.d) > R.ROAD_REACH else 0
	check(all > 100 and far < all * 0.03, "les secours approchent presque partout (%d coins trop loin sur %d)" % [far, all])


## Étape 41, lot E : les grands lieux.
## Le circuit : on y tourne sans obstacle, tout est à sa place, et le chronomètre ne se laisse pas tromper.
## Les Calanques de Candi : les plongeoirs, la corde, l'épave, la grotte.
func _test_coves() -> void:
	const C := preload("res://data/coves.gd")
	var w := ZoneWorld.new(load("res://data/city.gd").MAP)
	# Les plongeoirs : du plus bas au plus haut, il vole assez longtemps pour ses figures et tombe dans l'eau.
	var last := 0.0
	for i in C.LEAPS.size():
		var at := Coves._v(C.LEAPS[i].at)
		var dir := Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir))
		var y0 := w.relief_at(at) + 0.1
		var time := Coves.flight(y0)
		var hit := Coves.arc(at + dir * 1.2, dir, y0, time)
		check(y0 > last + 1.5, "plongeoir %d : à %.1f m" % [i + 1, y0])
		check(time > 0.7 and time < 2.6, "plongeoir %d : %.1f s de vol" % [i + 1, time])
		check(w.is_sea(Vector2(hit.x, hit.z)) and w.relief_at(Vector2(hit.x, hit.z)) < -0.9, "plongeoir %d : on tombe dans l'eau" % (i + 1))
		check(not w.is_sea(at), "plongeoir %d : la dalle est à terre" % (i + 1))
		last = y0
	# La note : droit = une bonne note, de travers = un plat ; plus de tours et plus haut = mieux.
	check(Coves.mark_of(0, 0.0)[2] == "perfect" and float(Coves.mark_of(0, 0.0)[0]) > 5.0, "plongeon droit : bonne note")
	check(Coves.mark_of(2, -TAU * 2.0)[0] > Coves.mark_of(2, -TAU)[0] and Coves.mark_of(2, -TAU)[0] > Coves.mark_of(2, 0.0)[0], "plus de tours, meilleure note")
	check(Coves.mark_of(2, -TAU)[0] > Coves.mark_of(0, -TAU)[0], "plus haut, meilleure note")
	check(Coves.mark_of(1, -PI / 2.0)[2] == "flop" and Coves.mark_of(1, -PI / 2.0)[0] == 0.0, "à plat ventre : zéro")
	check(Coves.mark_of(2, -TAU * 2.0)[0] <= 10.0, "jamais plus de dix")
	# Du plus haut, un double salto est possible en gardant le bouton, puis en le lâchant à temps.
	var top: Vector2 = Coves._v(C.LEAPS[2].at)
	var air := Coves.flight(w.relief_at(top) + 0.1)
	var best := 0.0
	for hold in range(10, 200):
		var l := {"rot": 0.0, "tuck": 0.0, "tucked": false}
		var k := 0.0
		while k < air:
			l.rot = Coves.spin(l, k < hold / 100.0, 1.0 / 60.0)
			k += 1.0 / 60.0
		best = maxf(best, float(Coves.mark_of(2, l.rot)[0]))
	check(best > 8.0, "neuf mètres : %.1f au mieux" % best)
	# La corde ramène en haut ; l'épave est au fond, à portée de souffle.
	check(w.is_sea(Coves._v(C.ROPE.sea)) and not w.is_sea(Coves._v(C.ROPE.land)), "la corde part de l'eau et arrive au sec")
	check(not w.blocked(Coves._v(C.ROPE.land), 0.3), "en haut de la corde, on tient debout")
	for q: Array in C.AMPHORAE:
		var a := Vector2(q[0], q[1])
		check(w.is_sea(a) and w.relief_at(a) < -1.2 and a.distance_to(Coves._v(C.BUOY)) < 30.0, "amphore au fond, pas trop loin du filet")
	check(C.AMPHORAE.size() * int(C.DIVER.pay) + int(C.DIVER.all) in range(300, 700), "la plongée rapporte, sans remplacer les casses")
	for q: Array in [C.DIVER.at, C.PAPE.at, C.CLIMBER.belay]:
		check(not w.is_sea(Coves._v(q)), "chacun à sa place, au sec")
	# La grotte : la malle, les caisses et les rondes sont là où l'on peut marcher.
	var h := w.halls.behind("grotte")
	check(not h.is_empty(), "la grotte a sa salle")
	if h.is_empty():
		return
	var plan: Dictionary = preload("res://data/grand.gd").HALLS.grotte
	var origin := Vector2(h.it.def.x, h.it.def.y)
	var start: Vector2 = h.landing
	var goals: Array = [plan.spots.chest, plan.spots.chief, plan.spots.nap] + plan.spots.boss + plan.spots.crates
	for legs: Array in plan.spots.rounds:
		goals.append_array(legs)
	for q: Array in goals:
		var to := origin + Vector2(q[0], q[1])
		var way := w.halls.path(start, to)
		check(way.size() > 0 and way[-1].distance_to(to) < 1.7, "grotte : on arrive à %s" % str(q))


func _test_circuit() -> void:
	const C := preload("res://data/circuit.gd")
	var w := ZoneWorld.new(ZONE)
	var path := RacePath.build(w, C.VIA, true, false, [], Vector2(C.LINE[0], C.LINE[1]))
	check(path != null and path.length() > 450.0, "le circuit fait %d m" % int(path.length()))
	var steep := 0.0
	for k in path.size():
		steep = maxf(steep, absf(w.base_at(path.at(k + 2)) - w.base_at(path.at(k - 2))) / 8.0)
	check(steep < 0.17, "la piste reste douce (%.0f %%)" % (steep * 100.0))
	for q: Array in C.PIT_IN + C.PIT_OUT + C.STOPS + [C.SCHOOL.at, C.WRECK.at]:
		check(not w.blocked(Vector2(q[0], q[1]), 0.95), "rien n'encombre les stands en %s" % str(q))
	for q: Array in C.CREW_AT + [C.WRECK.fixer, [D_DESK[0], D_DESK[1]]]:
		check(not w.blocked(Vector2(q[0], q[1]), 0.35), "place libre en %s" % str(q))
	for q: Array in C.MARSHALS:
		check(not w.net.on_kind(Vector2(q[0], q[1]), "circuit", 1.0), "un commissaire n'est pas sur la piste")
	check(not w.blocked(Vector2(C.STANDS[0][0] + C.SEAT.foot[0], C.STANDS[0][1] + C.SEAT.foot[1]), 0.4), "on peut approcher de l'escalier de la tribune")
	check(Circuit.tread(9.0) == 0.0 and Circuit.tread(4.0) > 1.2 and Circuit.tread(2.0) > 1.6 and Circuit.tread(2.0) < 1.8, "les marches de la tribune")
	check(float(C.MEDALS[0].time) > float(C.MEDALS[1].time) and float(C.MEDALS[1].time) > float(C.MEDALS[2].time), "les médailles sont de plus en plus dures")
	# Trois tours réguliers : départ, un tour, un meilleur tour ; puis un tour coupé.
	var clock := LapClock.new(path)
	var events := []
	var s := path.size() - 6.0
	for speed: float in [16.0, 20.0]:
		for i in int(path.length() / speed * 60.0) + 60:
			s += speed / 60.0 / RacePath.STEP
			var k := int(s) % path.size()
			var e := clock.step(1.0 / 60.0, path.at(k).lerp(path.at(k + 1), fposmod(s, 1.0)), path.way(k).angle())
			if e != "":
				events.append(e)
	check(events[0] == "start" and "record" in events and clock.best < INF, "le chrono part, compte et garde le meilleur : %s" % str(events))
	check(absf(clock.best - path.length() / 20.0) < path.length() * 0.012, "un tour de %.1f s" % clock.best)
	check(clock.ghost_at(5.0).size() == 2 and clock.ghost_at(500.0).is_empty(), "la voiture fantôme suit le meilleur tour")
	var kept := LapClock.new(path)
	kept.from_save(JSON.parse_string(JSON.stringify(clock.to_save())))
	check(absf(kept.best - clock.best) < 0.02 and kept.ghost.size() == clock.ghost.size(), "le record se relit")
	# Aller-retour sur la ligne, puis un tour dans l'herbe.
	var cheat := LapClock.new(path)
	var out := []
	for i in 240:
		var x := sin(i * 0.08) * 8.0
		out.append(cheat.step(1.0 / 60.0, path.at(0) + path.way(0) * x, path.way(0).angle() + (0.0 if cos(i * 0.08) > 0.0 else PI)))
	check(not "record" in out and not "lap" in out, "passer et repasser la ligne ne fait pas un tour")
	for i in 120:
		out.append(cheat.step(1.0 / 60.0, path.at(4) + path.right(4) * 10.0, 0.0))
	check("void" in out, "dans l'herbe, le tour est annulé")


const D_DESK := [533.0, -793.6]


func _test_places() -> void:
	_test_railway()
	_test_circuit()
	_test_coves()
	const C := preload("res://data/casino.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# Le casino : on peut gagner, mais la maison garde un peu, jamais tout.
	var back := 0
	var hits := 0
	for k in 60000:
		var r := TableGames.spin(rng)
		back += int(r.times)
		hits += 1 if int(r.times) > 0 else 0
	var share := back / 60000.0
	check(share > 0.84 and share < 0.98, "machines : %.1f %% des mises reviennent" % (share * 100.0))
	check(hits > 60000 * 0.12, "machines : on gagne une fois sur %.1f" % (60000.0 / hits))
	for k in C.ROULETTE.size():
		var got := 0
		for n in TableGames.POCKETS:
			got += TableGames.roulette_pays(k, n)
		var rate := got / float(TableGames.POCKETS)
		check(rate > 0.85 and rate < 1.0, "roulette, %s : %.0f %% des mises reviennent" % [C.ROULETTE[k][0], rate * 100.0])
	var game := TableGames.TwentyOne.new(rng)
	var staked := 0.0
	var paid := 0.0
	for k in 12000:
		game.start()
		while game.phase == "play":
			if TableGames.TwentyOne.total(game.you) < 16:
				game.hit()
			else:
				game.stand()
		var guard := 0
		while game.phase == "bank" and guard < 12:
			guard += 1
			game.bank_step()
		check(game.phase == "done", "vingt-et-un : la main se termine") if game.phase != "done" else null
		staked += 1.0
		paid += game.pays()
	check(paid / staked > 0.86 and paid / staked < 1.0, "vingt-et-un, joué simplement : %.1f %% des mises reviennent" % (paid / staked * 100.0))
	check(C.HOUSE_LIMIT <= 10000, "la maison arrête un joueur trop chanceux à %d €" % C.HOUSE_LIMIT)

	# Le Poulpe : la danse. Juste à chaque pas = tout l'or ; jamais de pas = rien ; un pas à côté coûte la série.
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var turn := BeatGame.new(dice, 8.0)
	check(turn.notes.size() >= 20, "danse : au moins vingt pas (%d)" % turn.notes.size())
	for k in range(1, turn.notes.size()):
		check(BeatGame.seconds(float(turn.notes[k].beat) - float(turn.notes[k - 1].beat)) > BeatGame.DATA.GOOD * 1.2, "danse : on a le temps entre deux pas (%d)" % k)
	for n: Dictionary in turn.notes:
		turn.pass_by(n.beat)
		check(turn.step(n.move, n.beat) == "perfect", "danse : dans le temps = parfait")
	check(is_equal_approx(turn.share(), 1.0) and int(turn.prize()[1]) > 0 and turn.best == turn.notes.size(), "danse : sans faute, le grand prix")
	var lazy := BeatGame.new(dice, 8.0)
	lazy.pass_by(lazy.length() + 1.0)
	check(lazy.share() == 0.0 and int(lazy.prize()[1]) == 0 and lazy.over(lazy.length() + 1.0), "danse : sans danser, rien")
	var wrong := BeatGame.new(dice, 8.0)
	var first: Dictionary = wrong.notes[0]
	check(wrong.step("up" if first.move != "up" else "down", first.beat) == "bad" and wrong.combo == 0, "danse : le mauvais pas casse la série")

	# Le Relais du Soleil : des places bien devant leur pompe, un chemin d'arrivée et de départ libre, des prix justes.
	const F := preload("res://data/fuel.gd")
	for s: Array in F.SLOTS:
		var pump: Array = F.PUMPS[s[2]]
		check(absf(s[0] - pump[0]) < 1.6 and signf(s[1] - pump[1]) == float(pump[2]) and absf(s[1] - pump[1]) > 2.4 and absf(s[1] - pump[1]) < 4.0, "station : la place est devant sa pompe (%s)" % str(s))
	var relief := ZoneWorld.new(ZONE)
	var level := relief.relief_at(Vector2(F.HEART[0], F.HEART[1]))
	for q: Array in F.WAY_NORTH.slice(3) + F.SLOTS + [F.POST, F.AIR.spot, [F.WASH.x, F.WASH.spot]] + F.WAY_OUT.slice(0, 1):
		var at := Vector2(q[0], q[1])
		check(not relief.blocked(at, 0.9), "station : rien ne barre la piste en %s" % str(at))
		check(absf(relief.relief_at(at) - level) < 0.25, "station : la piste est plate en %s" % str(at))
	check(relief.surface_at(Vector2(F.POST[0], F.POST[1])) == "asphalt", "station : on roule sur du bitume")
	check(F.PRICES.fuel >= 15 and F.PRICES.fuel <= 40 and F.SUPER.accel < 1.3 and F.MEND_TO < 100.0, "station : un petit plus, pas une triche")


## Le petit train : une voie qu'une crémaillère grimpe, des quais au bon endroit, des barrières qui arrêtent les voitures.
func _test_railway() -> void:
	const R := preload("res://data/rail.gd")
	var city := CityGen.prepare(ZONE)
	var line := RailLine.of(city.net, city.terrain)
	check(line != null and line.length > 700.0, "la voie fait %d m" % line.length)
	var steep := 0.0
	var bend := INF
	for k in range(6, int(line.length) - 6, 3):
		steep = maxf(steep, absf(line.height(k + 3.0) - line.height(k - 3.0)) / 6.0)
		bend = minf(bend, 6.0 / maxf(0.0001, absf(line.dir(k - 3.0).angle_to(line.dir(k + 3.0)))))
	check(steep < 0.16, "pente la plus forte : %.0f %%" % (steep * 100.0))
	check(bend > 14.0, "virage le plus serré : %.0f m de rayon" % bend)
	check(line.gates.size() == 3, "trois passages à niveau")
	for gate: Dictionary in line.gates:
		check(gate.arms.size() >= 2, "passage à niveau %d : une barrière de chaque côté" % int(gate.id))
	for i in R.STOPS.size():
		var st: Dictionary = R.STOPS[i]
		var at := float(st.s) if float(st.s) >= 0.0 else line.length + float(st.s)
		check(at - float(R.CARS[0].half) > 0.0 and at + float(R.CARS[-1].at) + float(R.CARS[-1].half) < line.length + 0.01, "%s : le train tient sur la voie" % st.name)
		for q: Array in st.spots:
			var side := line.project(Vector2(q[0], q[1]))
			check(float(side[1]) > R.WIDTH + 0.5 and float(side[1]) < 9.0, "%s : on attend sur le quai, pas sur la voie (%.1f m)" % [st.name, side[1]])
		for gate: Dictionary in line.gates:
			check(float(gate.s) < at - 6.0 or float(gate.s) > at + 24.0, "%s : le train à quai ne barre pas de route" % st.name)
	# Le feu rouge du train : les voitures s'arrêtent, puis repartent.
	var signals := TrafficSignals.new(ZONE.get("signals", []))
	signals.gates = line.gates
	line.gates[0].closed = true
	check(signals.light(TrafficSignals.GATES, 0) == TrafficSignals.Light.RED, "barrière baissée : feu rouge")
	line.gates[0].closed = false
	check(signals.light(TrafficSignals.GATES, 0) != TrafficSignals.Light.RED, "barrière levée : on passe")


## Étape 41, lot F : scooter, motos, jet-ski, places du trottoir, dépannage.
func _test_two_wheels() -> void:
	const V := preload("res://data/vehicles.gd")
	const H := preload("res://data/handling.gd")
	const G := preload("res://data/garage.gd")
	for style: String in V.BIKES:
		var spec: Dictionary = V.spec(style)
		check(spec.get("two_wheels", false) and H.CARS.has(style) and not G.entry(style).is_empty(), "%s : conduite et prix" % spec.label)
		var v := Vehicle.new({"id": "t_" + style, "kind": "extra", "style": style, "color": "#7c8a96", "x": 0.0, "y": 0.0, "heading": 0.0})
		root.add_child(v)
		check(v.motorbike and v.model.has_rack_lid, "%s : le casque attend sur le porte-bagages" % style)
		v.occupied = true
		var sim: BikePhysics = v.sim
		check(sim != null, "%s : le joueur a la vraie conduite" % style)
		# Trois secondes à fond, puis le bouton tenu : la roue se lève, sans jamais se retourner ; relâché, elle redescend.
		for i in 180:
			sim.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0}, float(spec.max_speed))
		check(sim.vel.length() > 9.0, "%s : %.0f km/h en trois secondes" % [style, sim.vel.length() * 3.6])
		var most := 0.0
		for i in 150:
			sim.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "lift": true}, float(spec.max_speed))
			most = maxf(most, sim.rear_up)
		check(most > 0.25 and most < 0.9, "%s : roue avant levée de %.0f°" % [style, rad_to_deg(most)])
		for i in 60:
			sim.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0}, float(spec.max_speed))
		check(sim.rear_up < 0.02 and sim.wheelie_done > 8.0, "%s : reposée après %.0f m" % [style, sim.wheelie_done])
		# Appui bref : un petit saut.
		var high := 0.0
		for i in 60:
			sim.step(1.0 / 60.0, {"throttle": 0.4, "steer": 0.0, "lift": i < 5}, float(spec.max_speed))
			high = maxf(high, sim.air)
		check(high > 0.25 and high < 1.4 and sim.air < 0.05, "%s : petit saut de %.2f m" % [style, high])
		v.free()
	# Le casque : une pièce par longueur de cheveux, et le visage reste visible dessous.
	for one in ["hair_lid_c", "hair_lid_long_c", "hair_lid_bare_c", "car_libellule", "car_rascasse", "car_chevrette", "car_dorade", "cv_jets_0"]:
		check(PlantKit.has(one), "modèle %s" % one)
	var m := CharacterModel.new(Player.LOOK)
	root.add_child(m)
	check(not m.has_lid(), "le héros est tête nue")
	m.set_lid(Color("#d8b13c"))
	check(m.has_lid(), "casque mis")
	m.set_lid(null)
	check(not m.has_lid(), "casque enlevé")
	m.free()
	# Les places des deux-roues, le long des trottoirs.
	var w := ZoneWorld.new(ZONE)
	var bikes: Array = ZONE.get("bikes", [])
	check(bikes.size() > 60, "%d places de deux-roues" % bikes.size())
	check(bikes.all(func(b: Array) -> bool: return not w.blocked(Vector2(b[0], b[1]), 0.35)), "elles sont toutes libres")
	# Les jet-skis à louer flottent, à portée d'un ponton.
	var jets: Array = ZONE.boats.filter(func(b: Dictionary) -> bool: return b.style == "dorade")
	check(jets.size() >= 4 and jets.all(func(b: Dictionary) -> bool: return w.is_sea(Vector2(b.x, b.y)) and int(b.rent) > 0), "%d jet-skis à louer" % jets.size())
	# Le jet-ski bondit et retombe.
	var j := Boat.new({"id": "t_jet", "kind": "boat", "style": "dorade", "color": "#e5673f", "x": 0.0, "y": 0.0, "heading": 0.0})
	root.add_child(j)
	j.speed = 18.0
	var top := 0.0
	for i in 120:
		j._leap(1.0 / 60.0, {"throttle": 1.0, "lift": i < 5})
		top = maxf(top, j.hop)
	check(top > 0.7 and top < 2.5 and j.hop <= 0.0, "jet-ski : bond de %.2f m" % top)
	j.free()
	# Toinette, sa dépanneuse, la dalle.
	var who: Array = ZONE.jobs.contacts.filter(func(c: Dictionary) -> bool: return c.id == "toinette")
	var truck: Array = ZONE.vehicles.filter(func(c: Dictionary) -> bool: return c.id == "depanneuse_biscuit")
	check(who.size() == 1 and truck.size() == 1, "Toinette et sa dépanneuse sont en ville")
	if who.size() == 1 and truck.size() == 1:
		var a := Vector2(who[0].x, who[0].y)
		var b := Vector2(truck[0].x, truck[0].y)
		check(a.distance_to(b) < 9.0 and not w.blocked(a + Vector2(0, 1.2), 0.35) and not w.blocked(b, 1.0), "côte à côte, et rien ne les coince")
		check(w.clear_path(b, b + Vector2(0, 7.0), 1.05), "la dépanneuse sort dans la rue")
	const T := preload("res://data/jobs.gd").TOW
	for sort: String in ["stuck", "blocked"]:
		check(T.pay[sort] > 40 and (T.offer[sort] % ["ici", T.pay[sort]]).length() > 20, "dépannage : tarif et phrase (%s)" % sort)
		check((T.styles[sort] as Array).all(func(q: String) -> bool: return V.STYLES.has(q)), "dépannage : des modèles qui existent (%s)" % sort)
	check("toinette" in MoneyGame.HONEST, "Toinette paie en argent propre")


## Étape 42, lot 2 : la peur dans la rue (le reste se joue dans tools/preview/street_run.gd).
func _test_street() -> void:
	const FEAR := preload("res://data/street_fear.gd")
	const TALK := preload("res://data/street_talk.gd")
	for k: String in FEAR.CHOICE:
		var sum := 0.0
		for part: float in FEAR.CHOICE[k].values():
			sum += part
		check(absf(sum - 1.0) < 0.001, "les parts font un tout (%s)" % k)
	for k: String in ["front", "side", "hit"]:
		var sum := 0.0
		for part: float in FEAR.CARS[k].values():
			sum += part
		check(absf(sum - 1.0) < 0.001, "les parts font un tout (conducteurs, %s)" % k)
	var names: Array = ZONE.districts.map(func(d: Dictionary) -> String: return d.name)
	for tag: String in TALK.NOW_LINES:
		check(tag == tag.to_lower() or names.has(tag), "phrases d'un vrai quartier : %s" % tag)
	for w: String in FEAR.WALLET_IN:
		check(names.has(w), "porte-monnaie d'un vrai quartier : %s" % w)
	var scene := Node3D.new()
	root.add_child(scene)
	var world := ZoneWorld.new(ZONE)
	world.build_physics(scene)
	var npcs := NpcManager.new(world)
	scene.add_child(npcs)
	var player := Player.new()
	scene.add_child(player)
	var at := _nougat() + Vector2(6, 10.5)
	player.pos2 = at
	# On ne garde que quatre passants : tout près, plus loin, derrière un mur, et un agent.
	for q: Npc in npcs.npcs.duplicate():
		if q.state != Npc.State.FIXED:
			npcs.remove(q)
	var add := func(id: int, where: Vector2) -> Npc:
		var n := Npc.new(id, where, "")
		n.brave = false
		n.state = Npc.State.IDLE
		n.timer = 60.0
		npcs.npcs.append(n)
		npcs.add_child(n)
		return n
	var near: Npc = add.call(5001, at + Vector2(3, 0))
	var hidden: Npc = null
	for i in 32:
		var q := at + Vector2.from_angle(TAU * i / 32.0) * 28.0
		if not world.blocked(q, 0.5) and not world.clear_sight(q, at):
			hidden = add.call(5002, q)
			break
	npcs.alarm(at, 34.0, [], "shot")
	check(near.state == Npc.State.IDLE and npcs.street.phase(near) == "wait", "le temps de comprendre")
	check(hidden != null and not npcs.street.has(hidden), "à 28 m derrière un mur, on n'entend rien")
	var moved := -1.0
	for i in 90:
		await physics_frame
		npcs.update(1.0 / 60, player, [], false)
		if moved < 0.0 and near.state == Npc.State.FLEE:
			moved = i / 60.0
	check(moved > 0.02 and moved < 0.6, "puis il réagit (%.2f s)" % moved)
	check(npcs.street.dangers.size() == 1, "les promeneurs évitent l'endroit un moment")
	# Une arme braquée : les mains en l'air, l'argent de près seulement, une seule fois.
	npcs.remove(near)
	var id := 5010
	while StreetFear._pick(FEAR.TEMPER, fposmod(id * 0.6180339, 1.0)) != "give":
		id += 1
	var victim: Npc = add.call(id, at + Vector2(6, 0))
	victim.facing = PI
	npcs.street.events.clear()
	var given := []
	for i in 60 * 6:
		await physics_frame
		if i == 120:
			check(npcs.street.held(victim) and npcs.street.hands_up(victim) and given.is_empty(), "visé, il lève les mains et n'a rien donné de loin")
			victim.model.hands()
			player.pos2 = victim.pos2 - Vector2(2, 0)
		if i < 60 * 4:
			npcs.street.aimed(victim, true, 1.0 / 60)
		npcs.update(1.0 / 60, player, [], false)
		victim.model.animate(0.0, 1.0 / 60)
		for e in npcs.street.events:
			if e.kind == "mugged":
				given.append(e.amount)
		npcs.street.events.clear()
	check(given.size() == 1 and given[0] > 0, "de près, il donne son argent, une fois (%s)" % str(given))
	check(npcs.street.phase(victim) in ["run", "breath", ""], "puis il s'enfuit")
	check(npcs.crimes.any(func(c: Dictionary) -> bool: return c.kind == "mugging"), "et c'est un vol à main armée")
	for c: String in ["threat", "mugging"]:
		check(preload("res://data/rules.gd").CRIMES.has(c), "crime connu : %s" % c)
	# Les phrases : ce qui presse passe d'abord, et on ne se répète pas.
	npcs.talk.now = ["masked", "night"]
	check(TALK.URGENT.masked.has(npcs.talk.line()), "masqué : on lui en parle")
	npcs.talk.now = ["night"]
	var said := {}
	for i in 12:
		said[npcs.talk.line()] = true
	check(said.size() == 12, "douze réponses, douze phrases")
	scene.free()


## Étape 42, lot 4 : en marche, le pied posé reste sur place pendant que le corps passe au-dessus, sans à-coup des jambes.
func _test_walking_feet() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var h := Player.new()
	stage.add_child(h)
	await physics_frame
	h.model.animate(0.0, 1.0 / 60)
	# [nom, courir, pente]
	for run: Array in [["le héros marche", false, 0.0], ["le héros court", true, 0.0], ["le héros monte une côte", false, -0.2]]:
		h.vel2 = Vector2.ZERO
		h.model.feet.slope = Vector2(-run[2], 0)
		var out: Array = await _feet_walk(h.model, func(_i: int) -> float:
			await physics_frame
			h.walk(1.0 / 60, Vector2.RIGHT, run[1], false)
			h.glide.step(h.pos2, h.facing)
			h.glide.snap(h.pos2, h.facing)
			h.show_facing()
			return h.speed())
		_feet_check(run[0], out)
	var who := Node3D.new()
	stage.add_child(who)
	for kind in ["passant", "agent"]:
		var m := CharacterModel.new(Npc.LOOKS.WALKERS[0] if kind == "passant" else Npc.LOOKS.officer(3, NpcManager.POLICE_LOOK))
		who.add_child(m)
		for pace: float in [1.3, 3.0]:
			var out: Array = await _feet_walk(m, func(_i: int) -> float:
				m.position.x += pace / 60.0
				return pace)
			_feet_check("%s à %.1f m/s" % [kind, pace], out)
		m.queue_free()
	stage.queue_free()


## Fait marcher une figurine 100 images : [glisse du pied posé / allure, plus grand saut d'une jambe (°), pas posés, phase / PI].
func _feet_walk(m: CharacterModel, go: Callable) -> Array:
	var was := {}
	var slid := 0.0
	var went := 0.0
	var jerk := 0.0
	var from := 0
	var phase := 0.0
	for i in 100:
		var v: float = await go.call(i)
		m.animate(v, 1.0 / 60)
		if i == 25:
			from = m.feet.landings
			phase = m.phase
		for k in 2:
			var leg: Node3D = m.leg_l if k == 0 else m.leg_r
			var foot: Transform3D = m.global_transform * m.pivot.transform * m.body.transform * leg.transform * (m.shin_l if k == 0 else m.shin_r).transform
			var turn := leg.quaternion
			var points: Array[Vector3] = []
			for p: Vector3 in FigureLife.SOLE:
				points.append(foot * p)
			if was.has(k) and i > 25:
				jerk = maxf(jerk, rad_to_deg(turn.angle_to(was[k][1])))
				if m.feet._down[k] and was[k][2]:
					# Il bascule du talon à la pointe : un point au moins de la semelle ne bouge pas.
					var still := INF
					for q in points.size():
						still = minf(still, points[q].distance_to(was[k][0][q]))
					slid += still
					went += v / 60.0
			was[k] = [points, turn, m.feet._down[k]]
	return [slid / maxf(0.001, went), jerk, m.feet.landings - from, (m.phase - phase) / PI]


func _feet_check(who: String, out: Array) -> void:
	check(out[0] < 0.27, "%s : son pied posé glisse de %d %% de l'allure" % [who, roundi(out[0] * 100)])
	check(out[1] < 40.0, "%s : jambes sans à-coup (%d° par image au plus)" % [who, roundi(out[1])])
	check(out[2] > 0 and absf(out[2] - out[3]) <= 1.6, "%s : un pas posé par demi-foulée (%d pour %.1f)" % [who, out[2], out[3]])


## Étape 42, lot 5 : ce qui trahissait la grille ou le collage dans l'image.
func _test_painting() -> void:
	# L'herbe haute du parc des Pralines : jamais alignée, en îlots, trois tailles.
	var world := ZoneWorld.new(ZONE)
	var city := CityBuilder.new(world)
	var spots := city.grass_spots(Rect2(-232, -46, 34, 36), 1.2)
	var tall := spots.filter(func(sp): return sp[1] in ["green", "dry"])
	var lines := {}
	var sizes := {}
	for sp: Array in tall:
		var off := fposmod((sp[0] as Vector3).x, 1.2)
		lines[snappedf(off, 0.05)] = true
		sizes[sp[2]] = int(sizes.get(sp[2], 0)) + 1
	check(tall.size() > 120 and tall.size() < spots.size(), "le parc a ses herbes hautes et du sol ras (%d touffes sur %d plantes)" % [tall.size(), spots.size()])
	check(lines.size() > 12, "elles ne suivent plus une grille (%d décalages différents)" % lines.size())
	check(sizes.size() == 3, "trois tailles de touffes (%s)" % [sizes])
	check(spots == city.grass_spots(Rect2(-232, -46, 34, 36), 1.2), "l'herbe repousse toujours au même endroit")
	# Une fenêtre de toit dépasse des tuiles rondes (22 cm).
	var kit := MeshKit.new()
	PlantKit.place(kit, "skylight_0", Vector3.ZERO)
	check(kit.build().get_aabb().end.y > 0.3, "les fenêtres de toit dépassent des tuiles")
	# La mairie : une façade de bâtiment public, qui n'avance pas sur le passage.
	var hall: Dictionary = {}
	for it: Dictionary in world.interiors:
		if it.def.id == "mairie":
			hall = it.def
	check(Refit.place(hall).get("civic", false), "la mairie n'a pas une devanture de boutique")
	var fk := MeshKit.new()
	var edge: float = hall.y + hall.h
	var at := func(t: float, o: float) -> Vector2: return Vector2(hall.x + t, edge + o)
	var slab := func(t: float, o: float, y0: float, w: float, h: float, depth: float, color: Color, r := 0.03) -> void:
		var q: Vector2 = at.call(t, o)
		fk.box(q.x, y0, q.y, w, h, depth, color, r)
	CivicFront.ground(fk, hall, slab, at, hall.w, hall.w * float(hall.door.at))
	var low := 0.0
	for v: Vector3 in fk.build().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y < 2.6:
			low = maxf(low, v.z - edge)
	check(low < 0.35, "rien de sa façade ne gêne la marche (%.2f m au plus)" % low)
	# Trois maisons l'une devant l'autre : ensemble, elles ne cachent pas plus qu'une seule.
	var veil := HouseVeil.new()
	for k in 3:
		veil.add("m%d" % k, Vector2(0, 7 + k * 6), 0.0, Vector2(10, 5), 0.0, 12.0 + k * 6.0, 2.0)
	veil.ready()
	veil.settle(Vector2.ZERO, 0.0, Vector3(0, 32.4, 23.5), "foot", func(_p: Vector2) -> bool: return true, func(_p: Vector2) -> float: return 0.0)
	var through := 1.0
	for k in 3:
		through *= 1.0 - veil.opacity_of(k)
	check(through > 1.0 - HouseVeil.GHOST - 0.02, "trois maisons empilées laissent voir le joueur (%.0f %% de vue)" % (through * 100.0))
	# Les terrasses : on passe entre les tables.
	var tables: Array = ZONE.props.filter(func(q): return q.type == "cafe_table" and q.get("generated", false))
	var near := INF
	for a in tables.size():
		for b in range(a + 1, tables.size()):
			near = minf(near, Vector2(tables[a].x, tables[a].y).distance_to(Vector2(tables[b].x, tables[b].y)))
	check(tables.size() >= 15 and near > 2.0, "%d tables de terrasse, jamais collées (%.1f m au plus près)" % [tables.size(), near])


## Voitures d'aujourd'hui (étape 43) : chacune a ses pièces, sa conduite, son prix et sa place en ville ; aucun vrai nom.
func _test_moderns() -> void:
	var cars_ = preload("res://data/vehicles.gd")
	const H := preload("res://data/handling.gd")
	const G := preload("res://data/garage.gd")
	const RIG := preload("res://assets/models/moderns_rig.gd").RIG
	# Ce qui fait reconnaître chacune : sa calandre, ses optiques, ses protections.
	const SIGNS := {"koa": ["honeycomb", "silver", "clad", "light_front"], "k3": ["honeycomb", "tail_dark", "light_front"], "thalie": ["studs", "light_front", "chrome"],
		"b802": ["studs", "gloss", "light_rear"], "baroud": ["clad", "slats", "light_rear"], "valsette": ["clad", "canvas", "light_turn"], "granit": ["chrome", "light_turn", "mesh"],
		"burrasca": ["honeycomb", "gloss", "light_rear"], "copine": ["clad", "light_front", "light_rear"]}
	var mixes: Array = [cars_.TRAFFIC_MIX]
	for id in ["carillon", "quais", "biscuit", "plage", "pralines"]:
		for loop: Dictionary in load("res://data/zones/%s.gd" % id).ZONE.traffic.get("loops", []):
			if loop.has("mix"):
				mixes.append(loop.mix)
	check(RIG.size() == SIGNS.size(), "%d voitures d'aujourd'hui" % RIG.size())
	for style: String in SIGNS:
		var one := "car_" + style
		var rig: Dictionary = RIG.get(one, {})
		check(cars_.STYLES.has(style) and rig.get("doors", []).size() == 2 and rig.get("bumpers", []).size() == 2 and (rig.get("hood") != null or style == "copine"), "%s : portières, capot, pare-chocs" % style)
		var mats := {}
		var tris := 0
		for part in [one, one + "_door_0", one + "_door_1", one + "_hood", one + "_boot", one + "_bumper_0", one + "_bumper_1"]:
			if PlantKit.has(part):
				for p: Dictionary in PlantKit.parts(part):
					mats[p.material] = true
					tris += (p.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check((SIGNS[style] as Array).all(func(m): return mats.has(m)), "%s : ses traits y sont" % style)
		check(tris > 6000 and tris < 26000, "%s : %d triangles" % [style, tris])
		check(mats.keys().all(func(m): return VehicleModel.KIND.has(m) or m == "glass"), "%s : toutes ses matières sont connues" % style)
		check(H.CARS.has(style) and H.CARS[style].tag != "" and H.TOUGH.has(style) and not G.entry(style).is_empty(), "%s : conduite, solidité, prix" % style)
		check(mixes.any(func(m: Dictionary) -> bool: return m.has(style)), "%s : on la croise en ville" % style)
		var said := (String(cars_.STYLES[style].label) + " " + String(G.entry(style)[1])).to_lower()
		for real in ["audi", "hyundai", "kona", "renault", "clio", "twingo", "peugeot", "dacia", "duster", "mercedes", "lamborghini", "citro", "ami "]:
			check(not real in said, "%s : pas de vraie marque (%s)" % [style, real])
	check(cars_.STYLES.keys().all(func(s): return not VehicleModel.is_car(s) or cars_.spec(s).max_speed <= cars_.spec("burrasca").max_speed), "rien ne double la Burrasca")
	check(float(cars_.spec("copine").max_speed) * 3.6 <= 45.1, "la Copine : 45 km/h, pas un de plus")
	for i in range(1, G.CATALOG.size()):
		check(int(G.CATALOG[i][2]) >= int(G.CATALOG[i - 1][2]), "concession : du moins cher au plus cher (%s)" % G.CATALOG[i][1])
