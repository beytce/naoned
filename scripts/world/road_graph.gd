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
## On cherche par cases, de plus en plus loin : en pleine campagne, tout parcourir coûtait plus cher que le reste du jeu.
func project(p: Vector2) -> Dictionary:
	if _boxed != edges.size():
		_box_edges()
	var best := {"point": Vector2.ZERO, "a": "", "b": "", "d": INF}
	var c := Vector2i((p / BOX).floor())
	var ring := 0
	# (Une case de plus que la meilleure distance trouvée : rien de plus près ne peut rester.)
	while ring <= RINGS and best.d > (ring - 1) * BOX:
		for x in range(c.x - ring, c.x + ring + 1):
			var edge := x == c.x - ring or x == c.x + ring
			for y in range(c.y - ring, c.y + ring + 1, 1 if edge or ring == 0 else 2 * ring):
				for i: int in _boxes.get(Vector2i(x, y), []):
					_closer(p, edges[i], best)
		ring += 1
	# Rien dans les environs (au large) : tout le réseau.
	if best.d > RINGS * BOX:
		for e in edges:
			_closer(p, e, best)
	return best


const BOX := 24.0
const RINGS := 16
var _boxes := {}
var _boxed := -1


func _box_edges() -> void:
	_boxes.clear()
	_boxed = edges.size()
	for i in edges.size():
		var pa: Vector2 = nodes[edges[i][0]].pos
		var pb: Vector2 = nodes[edges[i][1]].pos
		var lo := Vector2i((pa.min(pb) / BOX).floor())
		var hi := Vector2i((pa.max(pb) / BOX).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var key := Vector2i(x, y)
				if not _boxes.has(key):
					_boxes[key] = []
				_boxes[key].append(i)


func _closer(p: Vector2, e: Array, best: Dictionary) -> void:
	var q := Geometry2D.get_closest_point_to_segment(p, nodes[e[0]].pos, nodes[e[1]].pos)
	var d := q.distance_to(p)
	if d < best.d:
		best.point = q
		best.a = e[0]
		best.b = e[1]
		best.d = d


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
	# Deux départs (les bouts du segment de départ), deux arrivées : le plus court des quatre trajets.
	var chain := []
	var best := INF
	for from_id: String in [s.a, s.b]:
		for to_id: String in [g.a, g.b]:
			var ids := shortest(nodes, from_id, to_id)
			if ids.is_empty():
				continue
			var long: float = (s.point as Vector2).distance_to(nodes[from_id].pos) + (g.point as Vector2).distance_to(nodes[to_id].pos)
			for i in range(1, ids.size()):
				long += (nodes[ids[i - 1]].pos as Vector2).distance_to(nodes[ids[i]].pos)
			if long < best:
				best = long
				chain = ids
	if chain.is_empty():
		out.append(g.point)
		return out
	for id: String in chain:
		out.append(nodes[id].pos)
	out.append(g.point)
	return out


## Les graphes déjà passés au chercheur de chemin du moteur : [{graph, size, star, num, names}].
static var _known := []


## Le chercheur de chemin (AStar2D) d'un graphe {id: {pos, links}}, préparé une fois ; refait si le graphe a grandi.
static func prepare(graph: Dictionary) -> Dictionary:
	for k in _known:
		if is_same(k.graph, graph):
			if k.size == graph.size():
				return k
			_known.erase(k)
			break
	var star := AStar2D.new()
	star.reserve_space(maxi(1, graph.size()))
	var num := {}
	var names := graph.keys()
	for i in names.size():
		num[names[i]] = i
		star.add_point(i, graph[names[i]].pos)
	for i in names.size():
		for nb: String in graph[names[i]].links:
			if num.has(nb):
				star.connect_points(i, num[nb], false)
	var made := {"graph": graph, "size": graph.size(), "star": star, "num": num, "names": names}
	_known.append(made)
	# (Une ville neuve chasse les anciennes : rechargements, essais.)
	if _known.size() > 4:
		_known.pop_front()
	return made


## Chemin le plus court entre deux points d'un graphe {id: {pos, links}} (passants, policiers à pied, voitures).
static func shortest(graph: Dictionary, start: String, goal: String) -> Array:
	var k := prepare(graph)
	if not k.num.has(start) or not k.num.has(goal):
		return []
	var out := []
	for i in (k.star as AStar2D).get_id_path(k.num[start], k.num[goal]):
		out.append(k.names[i])
	return out
