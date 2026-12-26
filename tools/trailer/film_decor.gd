extends "res://tools/trailer/film_lieux.gd"
## Les plans d'ambiance des bandes-annonces : la vraie ville, à la vraie heure, sous une caméra qui glisse.
## … -s tools/trailer/film_decor.gd -- dossier vue[,vue…] [images : 1 = toutes] [recul] [qualité]
const Rail := preload("res://tools/trailer/rail.gd")

## Le joueur attend sous le bord de l'image : la ville vit autour de lui, et rien ne s'efface pour le montrer.
const AWAY := Vector2(0, 34)

## heure, temps, regard de → à, recul de → à, inclinaison, rotation, images.
const VIEWS := {
	"aube": {"h": 6.3, "at": [Vector2(222, -700), Vector2(238, -706)], "d": [66, 56], "p": 34.0, "y": 14.0, "n": 112},
	"marche": {"h": 9.6, "at": [Vector2(98, 141), Vector2(108, 139)], "d": [44, 40], "p": 38.0, "n": 112},
	"port": {"h": 10.5, "at": [Vector2(646, 206), Vector2(664, 208)], "d": [92, 84], "p": 34.0, "n": 112},
	"lavande": {"h": 10.0, "at": [Vector2(250, -960), Vector2(276, -964)], "d": [62, 54], "p": 32.0, "y": -10.0, "n": 112},
	"plage": {"h": 14.6, "at": [Vector2(-176, 196), Vector2(-152, 196)], "d": [66, 60], "p": 36.0, "n": 112},
	"calanque": {"h": 15.0, "at": [Vector2(-392, 244), Vector2(-404, 246)], "d": [66, 58], "p": 36.0, "y": -14.0, "n": 112},
	"orage": {"h": 16.5, "w": "storm", "at": [Vector2(346, 109), Vector2(358, 109)], "d": [48, 44], "p": 38.0, "n": 112},
	"dore": {"h": 18.2, "at": [Vector2(78, 84), Vector2(98, 82)], "d": [46, 42], "p": 37.0, "n": 112},
	"phare": {"h": 20.2, "at": [Vector2(384, 296), Vector2(378, 290)], "d": [70, 60], "p": 32.0, "y": 10.0, "n": 112},
	"quais": {"h": 21.4, "at": [Vector2(334, 143), Vector2(350, 142)], "d": [60, 52], "p": 36.0, "n": 112},
	"mairie": {"h": 12.0, "at": [Vector2(-126, -128), Vector2(-120, -124)], "d": [84, 70], "p": 34.0, "n": 112},
	"biscuit": {"h": 11.0, "at": [Vector2(110, -130), Vector2(126, -126)], "d": [74, 66], "p": 36.0, "n": 112},
	"village": {"h": 12.0, "at": [Vector2(232, -706), Vector2(236, -708)], "d": [46, 40], "p": 40.0, "n": 112},
	"jetee": {"h": 17.6, "at": [Vector2(-128, 236), Vector2(-116, 232)], "d": [66, 58], "p": 34.0, "n": 112},
	"crique": {"h": 11.0, "at": [Vector2(-496, 166), Vector2(-484, 162)], "d": [74, 64], "p": 36.0, "n": 112},
	"cabanon": {"h": 10.0, "at": [Vector2(-384, 160), Vector2(-372, 158)], "d": [60, 54], "p": 36.0, "n": 112},
	"hotel": {"h": 21.6, "at": [Vector2(-130, 60), Vector2(-120, 60)], "d": [70, 62], "p": 36.0, "n": 112},
}


## Les habitants vivent autour du joueur ; ici il est hors champ : on met dans l'image la foule qu'il y verrait.
func _people(at: Vector2, share := 0.34) -> void:
	var m: NpcManager = g.npcs
	var there := PackedVector2Array()
	var all: Array = m._regulars()
	var want := int(all.size() * share)
	for n: Npc in all:
		if want <= 0:
			break
		for k in 12:
			var node: Dictionary = m._node_near(at, 0.0, 34.0)
			if node.is_empty():
				return
			var next: String = node.links[randi() % node.links.size()]
			var q: Vector2 = (node.pos as Vector2).lerp(g.world.nodes[next].pos, randf()) + Vector2(randf() - 0.5, randf() - 0.5)
			if g.world.blocked(q, 0.3) or Array(there).any(func(o: Vector2) -> bool: return o.distance_squared_to(q) < 9.0):
				continue
			m._move_to(n, node)
			n.pos2 = q
			n.target = next
			m._seat_somewhere(n, at, 0.0, 34.0)
			n.glide.snap(n.pos2, n.facing)
			there.append(n.pos2)
			want -= 1
			break


func _all(ids: PackedStringArray, dir: String, zoom: float) -> void:
	g.streets.asleep = true
	var rail := Rail.new(g)
	root.add_child(rail)
	var low := OS.get_environment("LOW") != ""
	for id: String in ids:
		var v: Dictionary = VIEWS[id]
		out = dir.path_join(id)
		DirAccess.make_dir_recursive_absolute(out)
		n = 0
		RenderingServer.render_loop_enabled = false
		rail.on = false
		g._debug_command(["weather clear"])
		g._debug_command(["time %f" % v.h])
		var a: Vector2 = v.at[0]
		var b: Vector2 = v.at[1]
		p.model.visible = false
		put(a + AWAY, 0.0)
		g.camera.snap(a + AWAY)
		for x: float in [-60.0, 60.0, 0.0]:
			for y: float in [-70.0, 40.0, 0.0]:
				g._decor.build_around(a + Vector2(x, y))
		for i in 12:
			await process_frame
		_people(a.lerp(b, 0.5))
		if v.has("w"):
			g._debug_command(["weather " + String(v.w)])
		rail.pitch = v.p
		rail.yaw = v.get("y", 0.0)
		rail.up = 0.0
		rail.at = a
		rail.dist = v.d[0] * zoom
		rail.on = true
		for i in (50 if low else 120):
			p.pos2 = a + AWAY
			p.vel2 = Vector2.ZERO
			p.model.visible = false
			await process_frame
		for i in (1 if low else int(v.n)):
			var k := 0.5 if low else i / float(v.n - 1)
			rail.at = a.lerp(b, k)
			rail.dist = lerpf(v.d[0], v.d[1], k) * zoom
			p.pos2 = a + AWAY
			p.vel2 = Vector2.ZERO
			p.model.visible = false
			await shoot(1)
		print("fini %s %d" % [id, n])
	quit()
