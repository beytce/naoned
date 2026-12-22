class_name RoadGraph
extends RefCounted
## Le réseau des chaussées, tiré des données de la zone : carrefours et bouts de rue reliés par
## l'axe de chaque route. Sert aux voitures de police pour trouver leur chemin.
## nodes : id → {id, pos, links} (même forme que les chemins des passants).

const MERGE := 4.5

var nodes := {}
## Segments [a_id, b_id] le long des routes.
var edges: Array = []


func _init(roads: Array) -> void:
	var axes := []
	for r: Dictionary in roads:
		if r.dir == "h":
			var y: float = r.y + r.h / 2.0
			axes.append({"dir": "h", "c": y, "from": float(r.x) + r.h / 2.0, "to": float(r.x + r.w) - r.h / 2.0, "half": r.h / 2.0, "rect": r})
		else:
			var x: float = r.x + r.w / 2.0
			axes.append({"dir": "v", "c": x, "from": float(r.y) + r.w / 2.0, "to": float(r.y + r.h) - r.w / 2.0, "half": r.w / 2.0, "rect": r})
	# Points sur chaque axe : carrefours, puis bouts de rue.
	var on_axis := []
	for a in axes:
		on_axis.append([])
	for i in axes.size():
		for j in range(i + 1, axes.size()):
			var a: Dictionary = axes[i]
			var b: Dictionary = axes[j]
			if a.dir == b.dir:
				continue
			var h: Dictionary = a if a.dir == "h" else b
			var v: Dictionary = b if a.dir == "h" else a
			var p := Vector2(v.c, h.c)
			var hr: Dictionary = h.rect
			var vr: Dictionary = v.rect
			if p.x < hr.x or p.x > hr.x + hr.w or p.y < vr.y or p.y > vr.y + vr.h:
				continue
			var id := _add(p)
			on_axis[i].append(id)
			on_axis[j].append(id)
	for i in axes.size():
		var a: Dictionary = axes[i]
		for t: float in [a.from, a.to]:
			var p := Vector2(t, a.c) if a.dir == "h" else Vector2(a.c, t)
			var near := false
			for id: String in on_axis[i]:
				if nodes[id].pos.distance_to(p) < MERGE:
					near = true
			if not near:
				on_axis[i].append(_add(p))
	# On relie les points voisins le long de chaque axe.
	for i in axes.size():
		var ids: Array = on_axis[i]
		var horizontal: bool = axes[i].dir == "h"
		ids.sort_custom(func(x, y): return nodes[x].pos.x < nodes[y].pos.x if horizontal else nodes[x].pos.y < nodes[y].pos.y)
		for k in ids.size() - 1:
			_link(ids[k], ids[k + 1])


## Ajoute les rues dessinées en courbes (chaussées seulement) : un point tous les ~6 m le long
## de chaque rue ; les bouts de rue rejoignent les routes droites des anciens quartiers.
func add_net(net: StreetNet) -> void:
	if net == null or net.is_empty():
		return
	var old := nodes.keys()
	for st in net.streets:
		if not StreetNet.is_road(st):
			continue
		var pts: PackedVector2Array = st.points
		var cum: PackedFloat32Array = st.cum
		var prev := _add(pts[0])
		var last_s := 0.0
		for k in range(1, pts.size()):
			if k < pts.size() - 1 and cum[k] - last_s < 6.0:
				continue
			var id := _add(pts[k])
			_link(prev, id)
			prev = id
			last_s = cum[k]
	# Bouts de rue isolés (entrées des quartiers) : reliés à l'ancienne route la plus proche.
	for id: String in nodes.keys():
		if nodes[id].links.size() != 1 or id in old:
			continue
		var p: Vector2 = nodes[id].pos
		var best := ""
		var bd := 9.0
		for other: String in old:
			if other == id or other in nodes[id].links:
				continue
			var d: float = (nodes[other].pos as Vector2).distance_to(p)
			if d < bd:
				bd = d
				best = other
		if best != "":
			_link(id, best)


var _by_cell := {}


func _add(p: Vector2) -> String:
	# Rangés par case d'un mètre : on ne compare qu'aux points voisins.
	var key := Vector2i(floori(p.x), floori(p.y))
	for x in range(key.x - 1, key.x + 2):
		for y in range(key.y - 1, key.y + 2):
			for near: String in _by_cell.get(Vector2i(x, y), []):
				if nodes[near].pos.distance_to(p) < 0.5:
					return near
	var id := "r%d" % nodes.size()
	if not _by_cell.has(key):
		_by_cell[key] = []
	_by_cell[key].append(id)
	nodes[id] = {"id": id, "pos": p, "links": []}
	return id


func _link(a: String, b: String) -> void:
	if a == b or b in nodes[a].links:
		return
	nodes[a].links.append(b)
	nodes[b].links.append(a)
	edges.append([a, b])


## Point le plus proche sur le réseau : {point, a, b} (segment a-b).
func project(p: Vector2) -> Dictionary:
	var best := {"point": Vector2.ZERO, "a": "", "b": "", "d": INF}
	for e in edges:
		var pa: Vector2 = nodes[e[0]].pos
		var pb: Vector2 = nodes[e[1]].pos
		var q := Geometry2D.get_closest_point_to_segment(p, pa, pb)
		var d := q.distance_to(p)
		if d < best.d:
			best = {"point": q, "a": e[0], "b": e[1], "d": d}
	return best


## Chemin par les routes de from à to : liste de points à suivre (le dernier est to projeté sur la route).
func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var s := project(from)
	var g := project(to)
	var out: Array[Vector2] = []
	if s.a == "" or g.a == "":
		out.append(to)
		return out
	var same: bool = (s.a == g.a and s.b == g.b) or (s.a == g.b and s.b == g.a)
	if same:
		out.append(g.point)
		return out
	# Dijkstra avec deux départs (les bouts du segment de départ) et deux arrivées.
	var dist := {}
	var prev := {}
	var open := []
	for id: String in [s.a, s.b]:
		dist[id] = (s.point as Vector2).distance_to(nodes[id].pos)
		open.append(id)
	var goal_cost := {g.a: (g.point as Vector2).distance_to(nodes[g.a].pos), g.b: (g.point as Vector2).distance_to(nodes[g.b].pos)}
	var done := {}
	while not open.is_empty():
		open.sort_custom(func(x, y): return dist[x] < dist[y])
		var cur: String = open.pop_front()
		if done.has(cur):
			continue
		done[cur] = true
		# Les deux bouts d'arrivée sont atteints : inutile de parcourir le reste de la carte.
		if done.has(g.a) and done.has(g.b):
			break
		for nb: String in nodes[cur].links:
			var nd: float = dist[cur] + (nodes[cur].pos as Vector2).distance_to(nodes[nb].pos)
			if nd < dist.get(nb, INF):
				dist[nb] = nd
				prev[nb] = cur
				open.append(nb)
	var end := ""
	var best := INF
	for id: String in goal_cost:
		var c: float = dist.get(id, INF) + goal_cost[id]
		if c < best:
			best = c
			end = id
	if end == "":
		out.append(g.point)
		return out
	var chain := []
	var cur := end
	while cur != "":
		chain.push_front(cur)
		cur = prev.get(cur, "")
	for id: String in chain:
		out.append(nodes[id].pos)
	out.append(g.point)
	return out


## Chemin le plus court entre deux points d'un graphe {id: {pos, links}} (passants, policiers à pied).
static func shortest(graph: Dictionary, start: String, goal: String) -> Array:
	var dist := {start: 0.0}
	var prev := {}
	var open := [start]
	var done := {}
	while not open.is_empty():
		open.sort_custom(func(x, y): return dist[x] < dist[y])
		var cur: String = open.pop_front()
		if cur == goal:
			break
		if done.has(cur):
			continue
		done[cur] = true
		for nb: String in graph[cur].links:
			var nd: float = dist[cur] + (graph[cur].pos as Vector2).distance_to(graph[nb].pos)
			if nd < dist.get(nb, INF):
				dist[nb] = nd
				prev[nb] = cur
				open.append(nb)
	if not dist.has(goal):
		return []
	var chain := []
	var cur := goal
	while cur != "":
		chain.push_front(cur)
		cur = prev.get(cur, "")
	return chain
