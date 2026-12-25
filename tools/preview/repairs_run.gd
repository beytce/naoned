extends SceneTree
## Joueur simulé des réparations de l'étape 42 : le bouton d'action vise le véhicule le plus proche, on descend toujours
## à un endroit d'où l'on peut repartir, le client d'un dépannage contourne un poteau.
## godot --headless --fixed-fps 60 --path . -s tools/preview/repairs_run.gd -- [viser descendre client]

const VEHICLES := preload("res://data/vehicles.gd")
var g: Node
var p: Player
var bad := 0
var _n := 0


func _initialize() -> void:
	_go()


func ok(good: bool, what: String) -> void:
	print("  ", "✓ " if good else "✗ ", what)
	bad += 0 if good else 1


func _go() -> void:
	seed(7)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("places") == null:
		await process_frame
	g.saves = SaveManager.new("user://essai_reparations_%d.json" % OS.get_process_id())
	p = g.player
	for i in 30:
		await physics_frame
	g._debug_command(["weather clear"])
	g._debug_command(["time 11"])
	g.streets.asleep = true
	g.rescue.asleep = true
	var parts := Array(OS.get_cmdline_user_args())
	if parts.is_empty():
		parts = ["viser", "descendre", "client"]
	for part: String in parts:
		print(part)
		await call("_" + part)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


func here(at: Vector2) -> void:
	if p.vehicle:
		g._exit_vehicle()
	p.pos2 = at
	p.vel2 = Vector2.ZERO
	p.stun_time = 0.0
	g.camera.snap(at)
	g._decor.build_around(at)


func car(style: String, at: Vector2, heading: float) -> Vehicle:
	_n += 1
	return g._add_vehicle({"id": "essai%d" % _n, "kind": "extra", "style": style, "color": "#b8433f", "x": at.x, "y": at.y, "heading": rad_to_deg(heading)})


## Un scooter garé et une voiture arrêtée avec son conducteur : le bouton d'action prend le plus proche.
func _viser() -> void:
	var at: Vector2 = g.world.nearest_node(Vector2(104, 93)).pos
	here(at)
	for v: Vehicle in g.vehicles.duplicate():
		if v.pos2.distance_to(at) < 14.0:
			v.place(v.pos2 + Vector2(0, 60), v.heading)
	var scooter := car("libellule", at + Vector2(0, 1.9), 0.0)
	var driven := car("citadine", at + Vector2(0, -1.5), 0.0)
	driven.driver = {"look": {}, "seat": 0}
	p.facing = -PI / 2.0
	ok(g._nearest_free_vehicle() == null and g._nearest_jackable() == driven, "tourné vers la voiture conduite, plus proche : c'est elle")
	scooter.place(at + Vector2(0, 0.9), 0.0)
	driven.place(at + Vector2(0, -2.2), 0.0)
	p.facing = PI / 2.0
	ok(g._nearest_free_vehicle() == scooter, "tourné vers le scooter garé, plus proche : c'est lui")
	driven.driver = {}
	g._remove_vehicle(scooter)
	g._remove_vehicle(driven)


## Des voitures collées aux murs, aux clôtures et entre elles, partout en ville : où pose-t-on le pied ?
func _descendre() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tried := 0
	var walls := 0
	var across := 0
	var inside := 0
	for k in 4000:
		if tried >= 400:
			break
		var at := Vector2(rng.randf_range(-240, 860), rng.randf_range(-240, 330))
		if g.world.terrain.is_wet(at) or not g.world.net.on_street(at):
			continue
		var style: String = ["citadine", "berline", "camionnette", "pickup"][rng.randi() % 4]
		var h := rng.randf() * TAU
		if g.world.blocked(at, 1.6):
			continue
		var side := Vector2.from_angle(h + PI / 2.0)
		for i in 40:
			if g.world.blocked(at + side * 0.2, float(VEHICLES.spec(style).width) / 2.0):
				break
			at += side * 0.2
		var v := car(style, at, h)
		var next := car("citadine", at - side * 2.3, h) if tried % 2 == 0 else null
		var s: Vector2 = g._door_spot(v)
		tried += 1
		if g.world.blocked(s, 0.3):
			walls += 1
		elif not g.world.clear_path(at, s, 0.05):
			across += 1
		if next and Detour._inside([next] as Array[Vehicle], s):
			inside += 1
		g._remove_vehicle(v)
		if next:
			g._remove_vehicle(next)
	ok(tried >= 300 and walls == 0, "%d descentes de voiture : jamais dans un mur (%d)" % [tried, walls])
	ok(across <= tried / 100, "ni de l'autre côté d'une clôture (%d)" % across)
	ok(inside == 0, "ni dans la voiture d'à côté (%d)" % inside)


## Le client d'un dépannage rejoint la portière, même avec un poteau sur le chemin.
func _client() -> void:
	var done := 0
	var asked := 0
	for k in 4:
		var helper: Npc = g.npcs.contact("toinette")
		here(helper.pos2 + Vector2(0, 1.4))
		await physics_frame
		if (g.coups.start_tow(helper.pos2 + Vector2(0, 1.4), "stuck") as Dictionary).is_empty():
			continue
		var job: Object = g.coups.rescue
		var broken: Vehicle = job.car
		var n: Npc = job.client
		here(g.world.free_spot(broken.pos2 + Vector2(0, 3)))
		g.coups.rescue = null
		var truck: Vehicle = null
		for v: Vehicle in g.vehicles:
			if v.style == "depanneuse" and v.kind == "zone" and v.driver.is_empty():
				truck = v
		truck.passenger = {}
		truck.place(broken.pos2 + broken.forward * (broken.spec.length / 2.0 + truck.spec.length / 2.0 + 2.6), broken.heading)
		n.pos2 = g.world.free_spot(broken.pos2 + broken.right_side() * (broken.spec.width / 2.0 + 1.5))
		n.state = Npc.State.WORK
		asked += 1
		var ride := Passenger.new(g)
		ride.get_in(n, truck)
		for i in 60 * 14:
			if ride.done():
				break
			n.state = Npc.State.WORK
			ride.step(1.0 / 60.0)
			await physics_frame
		done += int(ride.done())
		job.client = null
		if is_instance_valid(n):
			g.npcs.remove(n)
		job.people.clear()
		g._remove_vehicle(broken)
		g.jobs.active = {}
		truck.passenger = {}
	ok(asked >= 3 and done == asked, "le client monte à chaque fois (%d sur %d)" % [done, asked])
