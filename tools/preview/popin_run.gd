extends SceneTree
## Rien n'apparaît ni ne disparaît sous les yeux du joueur : il traverse la ville à bonne allure, et l'on note chaque
## personne et chaque véhicule qui naît ou s'en va alors que sa place est à l'écran.
## godot --headless --fixed-fps 30 --path . -s tools/preview/popin_run.gd -- [secondes par trajet] [allure en m/s] [zoom]

const TRIPS := [[Vector2(10, 40), Vector2(330, 60)], [Vector2(330, 60), Vector2(80, -170)], [Vector2(80, -170), Vector2(-150, 40)],
	[Vector2(-150, 40), Vector2(-120, -160)], [Vector2(560, 60), Vector2(420, 200)], [Vector2(230, -700), Vector2(420, -900)]]

var g: Node
var bad := {}


func _initialize() -> void:
	_go()


func _go() -> void:
	seed(4)
	var a := OS.get_cmdline_user_args()
	var seconds := float(a[0]) if a.size() > 0 else 30.0
	var speed := float(a[1]) if a.size() > 1 else 11.0
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("places") == null:
		await process_frame
	g.saves = SaveManager.new("user://popin_%d.json" % OS.get_process_id())
	Settings.cam_zoom = float(a[2]) if a.size() > 2 else 1.0
	var p: Player = g.player
	for trip: Array in TRIPS:
		var path: Array = g.police.roads.route(trip[0], trip[1])
		if path.size() < 2:
			print("pas de route ", trip)
			continue
		p.pos2 = path[0]
		g.camera.snap(p.pos2)
		g._decor.build_around(p.pos2)
		g.npcs.gather(p.pos2)
		g.traffic.fill(g.vehicles, p.pos2, true)
		for i in 30:
			await physics_frame
		var seen := _census()
		var k := 1
		var born := 0
		for i in int(seconds * 30.0):
			var left := speed / 30.0
			while left > 0.0 and k < path.size():
				var d: float = p.pos2.distance_to(path[k])
				p.pos2 = p.pos2.move_toward(path[k], left)
				left -= d
				if p.pos2.distance_to(path[k]) < 0.01:
					k += 1
			p.health = p.max_health if "max_health" in p else 100
			g.police.stars = 0
			await physics_frame
			var now := _census()
			for o in now:
				if not seen.has(o):
					born += 1
					if _shown(now[o].at):
						_note("naît", now[o], i)
			for o in seen:
				if not now.has(o) and _shown(seen[o].at):
					_note("s'en va", seen[o], i)
			seen = now
			if k >= path.size():
				break
		print("trajet %s → %s : %d arrivées" % [trip[0], trip[1], born])
	for what in bad:
		print("  ✗ %s : %d (par ex. %s)" % [what, bad[what].size(), bad[what][0]])
	print("TOUT VA BIEN" if bad.is_empty() else "À REVOIR")
	quit()


func _census() -> Dictionary:
	var out := {}
	for v: Vehicle in g.vehicles:
		if is_instance_valid(v) and not v.is_queued_for_deletion() and v.visible:
			out[v.get_instance_id()] = {"what": "%s (%s)" % [v.style, v.kind], "sort": "véhicule " + str(v.kind), "at": v.pos2}
	for n: Npc in g.npcs.npcs:
		if is_instance_valid(n) and not n.is_queued_for_deletion() and n.visible:
			out[n.get_instance_id()] = {"what": "%s %s" % [n.person_name, Npc.State.keys()[n.state]], "sort": "personne " + ("de plus" if n.extra else "de la rue"), "at": n.pos2}
	return out


func _shown(at: Vector2) -> bool:
	return ViewFrame.shows(at) and g.world.interior_at(at) == null


func _note(how: String, d: Dictionary, i: int) -> void:
	var key: String = "%s %s" % [d.sort, how]
	if not bad.has(key):
		bad[key] = []
	bad[key].append("%s en %s, à %.0f m du joueur, %.1f s" % [d.what, (d.at as Vector2).round(), (d.at as Vector2).distance_to(g.player.pos2), i / 30.0])
