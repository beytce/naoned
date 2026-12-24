class_name StreetSpots
## Trouve où monter une scène autour du joueur, jamais sous ses yeux (étape 41).

## {at, dir (le long de la rue, du trottoir ou vers le bas de la pente), …} ou {} s'il n'y a rien.
static func find(g: Node, def: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var me: Vector2 = g.player.pos2
	var ahead := Vector2.ZERO
	if g.player.vehicle:
		ahead = g.player.vehicle.forward
	elif g.player.vel2.length() > 1.0:
		ahead = g.player.vel2.normalized()
	var list := []
	for c: Dictionary in _all(g, def, me, float(def.far), rng):
		var d: float = (c.at as Vector2).distance_to(me)
		if d < float(def.near) or d > float(def.far) or ViewFrame.shows(c.at):
			continue
		# De préférence sur son chemin ; en voiture, toujours devant.
		var way: float = ((c.at as Vector2) - me).normalized().dot(ahead)
		if g.player.vehicle and way < 0.35:
			continue
		# Trottoir au sud de la rue : la maison juste derrière cacherait un peu les gens (la caméra regarde du sud).
		var hidden := 0.7 if c.has("right") and (c.right as Vector2).y > 0.35 else 0.0
		list.append([rng.randf() * 0.8 - way + d / 120.0 + hidden, c])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in list.slice(0, 6):
		if _fine(g, def, e[1]):
			return e[1]
	return {}


## Essais : au plus près de at.
static func around(g: Node, def: Dictionary, at: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	var best := {"at": at, "dir": Vector2.RIGHT, "half": 3.0, "right": Vector2.DOWN}
	var bd := INF
	for c: Dictionary in _all(g, def, at, 60.0, rng):
		var d: float = (c.at as Vector2).distance_to(at)
		if d < bd and _fine(g, def, c):
			bd = d
			best = c
	return best


static func _fine(g: Node, def: Dictionary, c: Dictionary) -> bool:
	var w: ZoneWorld = g.world
	if def.where != "sea" and w.interior_at(c.at) != null:
		return false
	match String(def.where):
		"walk", "slope":
			for n: Npc in g.npcs.npcs:
				if n.visible and n.state == Npc.State.FIXED and n.pos2.distance_to(c.at) < 5.0:
					return false
		"road":
			for v: Vehicle in g.vehicles:
				if v.pos2.distance_to(c.at) < 9.0:
					return false
			# Rien ne doit la cacher : la caméra regarde depuis le sud.
			if _behind_tree(w, (c.at as Vector2) + c.right * (float(c.half) - 1.0)):
				return false
	return true


const TREES := ["tree", "palm", "newsstand", "morris", "bus_shelter"]


static func _behind_tree(w: ZoneWorld, q: Vector2) -> bool:
	for t: Dictionary in w.zone.props:
		if t.type in TREES:
			var d := Vector2(t.x, t.y) - q
			if absf(d.x) < 4.2 and d.y > -1.0 and d.y < 7.0:
				return true
	return false


static func _all(g: Node, def: Dictionary, me: Vector2, far: float, rng: RandomNumberGenerator) -> Array:
	var w: ZoneWorld = g.world
	var out := []
	match String(def.where):
		"walk":
			for id: String in w.nodes:
				var q: Vector2 = w.nodes[id].pos
				if absf(q.x - me.x) > far or absf(q.y - me.y) > far or w.is_rural(q) or w.nodes[id].links.size() < 2 or w.surface_at(q) in ["asphalt", "tile", "sand"]:
					continue
				if w.blocked(q, 1.1):
					continue
				var to: Vector2 = w.nodes[w.nodes[id].links[0]].pos
				if to.distance_to(q) > 0.5:
					out.append({"at": q, "dir": (to - q).normalized()})
		"road":
			for id: String in g.police.roads.nodes:
				var n: Dictionary = g.police.roads.nodes[id]
				var q: Vector2 = n.pos
				if absf(q.x - me.x) > far or absf(q.y - me.y) > far or (n.links as Array).size() != 2:
					continue
				var s := w.net.nearest(q)
				if s.is_empty() or float(s.d) > 1.0:
					continue
				var st: Dictionary = w.net.streets[s.street]
				var half := StreetNet.half_at(st, s.s)
				if half < 2.9 or float(s.s) < 14.0 or float(st.length) - float(s.s) < 22.0:
					continue
				# Dans le sens où l'on arrive.
				var dir: Vector2 = s.dir
				if (q - me).dot(dir) < 0.0:
					dir = -dir
				out.append({"at": q, "dir": dir, "right": Vector2(-dir.y, dir.x), "half": half, "street": s.street, "s": s.s})
		"slope":
			for id: String in g.police.roads.nodes:
				var n: Dictionary = g.police.roads.nodes[id]
				var q: Vector2 = n.pos
				if absf(q.x - me.x) > far or absf(q.y - me.y) > far or w.is_rural(q):
					continue
				var fall := -w.terrain.slope(q)
				if fall.length() < 0.055:
					continue
				var s := w.net.nearest(q)
				if s.is_empty() or absf((s.dir as Vector2).dot(fall.normalized())) < 0.8:
					continue
				var dir: Vector2 = s.dir * signf((s.dir as Vector2).dot(fall))
				# Il faut assez de descente devant soi.
				var room := 0.0
				var st: Dictionary = w.net.streets[s.street]
				room = float(st.length) - float(s.s) if dir.dot(s.dir) > 0.0 else float(s.s)
				if room < 26.0:
					continue
				out.append({"at": q, "dir": dir, "right": Vector2(-dir.y, dir.x), "half": StreetNet.half_at(st, s.s), "street": s.street, "s": s.s, "room": room})
		"sea":
			for i in 90:
				var q := me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, far)
				if not w.is_sea(q) or w.sea_depth(q) < 0.6:
					continue
				var shore := Vector2.INF
				for r: float in [10.0, 16.0, 22.0]:
					for a in 12:
						var e := q + Vector2.from_angle(a * TAU / 12.0) * r
						if shore == Vector2.INF and not w.is_sea(e) and w.landing(q.lerp(e, 0.92), e - q, 4.0) != Vector2.INF:
							shore = e
				if shore != Vector2.INF and q.distance_to(shore) > 9.0:
					out.append({"at": q, "dir": (q - shore).normalized(), "shore": shore})
				if out.size() > 8:
					break
		"tree":
			for q: Dictionary in w.zone.get("props", []):
				if not String(q.type) in ["tree", "tree_plane", "tree_olive"]:
					continue
				var at := Vector2(q.x, q.y)
				if absf(at.x - me.x) > far or absf(at.y - me.y) > far or w.is_rural(at) or not w.in_town(at):
					continue
				var foot := at + Vector2(0, 1.1)
				if w.blocked(foot, 0.35) or w.net.on_street(foot, 0.2):
					continue
				out.append({"at": foot, "dir": Vector2.DOWN, "tree": at, "size": float(q.get("size", 1.0))})
	return out


## Un point de trottoir hors de la vue, entre near et far mètres de at (INF : aucun).
static func unseen(g: Node, at: Vector2, near: float, far: float, rng: RandomNumberGenerator) -> Vector2:
	var out: Array[Vector2] = []
	for id: String in g.world.nodes:
		var q: Vector2 = g.world.nodes[id].pos
		var d := q.distance_to(at)
		if d > near and d < far and not ViewFrame.shows(q) and g.world.interior_at(q) == null:
			out.append(q)
	return out[rng.randi() % out.size()] if not out.is_empty() else Vector2.INF
