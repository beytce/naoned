class_name StreetNet
extends RefCounted
## Le réseau des rues des quartiers dessinés en courbes (format 2 des données) : des carrefours
## (street_nodes) reliés par des rues (streets) qui passent par des points de passage (via).
## Chaque rue devient une ligne dense (un point par mètre) lissée en courbe.
## Ne dépend pas de l'affichage : sert au terrain, aux maisons, à la circulation, à la police, aux passants.
##
## Genres de rues : "road" (chaussée, voitures), "alley" (ruelle pavée, piétons et voitures du joueur),
## "stairs" (escalier : piétons), "track" (chemin de terre, étape 23),
## "rail" (la voie du petit train, étape 41 : ni voitures ni passants), "circuit" (la piste de course : bitume, ni trottoir ni circulation). Une rue a une largeur (chaussée) ;
## les trottoirs sont en plus. « rural » : route de campagne, sans trottoir (un bas-côté à la place).

const SAMPLE := 1.0
## Largeur de trottoir le long d'une chaussée.
const SIDEWALK := 3.0
const CELL := 8.0
## Deux rues dont l'angle au carrefour est plus faible que ça se prolongent : une seule courbe, sans cassure.
const FOLLOW := deg_to_rad(45.0)
## Une rue plus large que celle qu'elle prolonge se resserre entre ces deux distances du carrefour (m).
const TAPER := Vector2(6.0, 18.0)

## id → Vector2
var nodes := {}
## {id, a, b, width, half, kind, name, style, trees, build, crossings, points: PackedVector2Array,
##  cum: PackedFloat32Array, length}
var streets: Array[Dictionary] = []
## id de carrefour → indices des rues qui y arrivent.
var at_node := {}
var _by_id := {}
## Case de la grille → [[indice de rue, indice de segment], …]
var _grid := {}
## Tronçons rangés à plat par case (début, fin, demi-largeur), remplis à la demande : chaussées, puis toutes les voies.
var _flat_road := {}
var _flat_any := {}


func _init(zone: Dictionary) -> void:
	for id in zone.get("street_nodes", {}):
		var p: Array = zone.street_nodes[id]
		nodes[id] = Vector2(p[0], p[1])
	var next := joints(nodes, zone.get("streets", []))
	for raw: Dictionary in zone.get("streets", []):
		assert(nodes.has(raw.a) and nodes.has(raw.b), "Rue %s : carrefour inconnu" % raw.get("id", "?"))
		var ctrl: Array[Vector2] = [nodes[raw.a]]
		for v in raw.get("via", []):
			ctrl.append(Vector2(v[0], v[1]))
		ctrl.append(nodes[raw.b])
		var joint: Dictionary = next.get(raw.id, {})
		var pts := _resample(_spline(ctrl, joint.get("before"), joint.get("after")), SAMPLE)
		var st := {
			"id": raw.id, "a": raw.a, "b": raw.b, "width": float(raw.get("width", 8.0)),
			"half": float(raw.get("width", 8.0)) / 2.0, "kind": raw.get("kind", "road"),
			"name": raw.get("name", ""), "style": raw.get("style", ""), "trees": raw.get("trees", false),
			"build": raw.get("build", true), "rural": raw.get("rural", false), "walk": raw.get("walk", false), "crossings": raw.get("crossings", []), "points": pts,
			# Demi-largeur à chaque bout : celle de la rue la plus étroite des deux qui se prolongent.
			"half_a": minf(float(raw.get("width", 8.0)), float(joint.get("width_a", INF))) / 2.0,
			"half_b": minf(float(raw.get("width", 8.0)), float(joint.get("width_b", INF))) / 2.0,
		}
		var cum := PackedFloat32Array()
		var total := 0.0
		for i in pts.size():
			cum.append(total)
			if i < pts.size() - 1:
				total += pts[i].distance_to(pts[i + 1])
		st.cum = cum
		st.length = total
		var index := streets.size()
		streets.append(st)
		_by_id[st.id] = index
		for end in [st.a, st.b]:
			if not at_node.has(end):
				at_node[end] = []
			at_node[end].append(index)
		for i in pts.size() - 1:
			for key in _cells_of(pts[i], pts[i + 1], st.half + SIDEWALK + 1.0):
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append([index, i])


func is_empty() -> bool:
	return streets.is_empty()


func street(id: String) -> Dictionary:
	return streets[_by_id[id]] if _by_id.has(id) else {}


## Une chaussée (les voitures y roulent) ; les ruelles et escaliers sont aux piétons.
static func is_road(st: Dictionary) -> bool:
	return st.kind == "road"


## Une rue de ville, avec bordure et trottoir.
static func has_sidewalk(st: Dictionary) -> bool:
	return st.kind == "road" and not st.get("rural", false)


## Demi-largeur de la chaussée à la distance s du début : constante, sauf près d'un carrefour où la rue
## se prolonge par une rue plus étroite (le trottoir s'élargit d'autant, sans marche).
static func half_at(st: Dictionary, s: float) -> float:
	var h: float = st.half
	if st.half_a < h:
		h = minf(h, lerpf(st.half_a, st.half, smoothstep(TAPER.x, TAPER.y, s)))
	if st.half_b < st.half:
		h = minf(h, lerpf(st.half_b, st.half, smoothstep(TAPER.x, TAPER.y, float(st.length) - s)))
	return h


# ———————————————————————— Courbes ————————————————————————

## Les rues qui se prolongent d'un carrefour à l'autre : pour chaque rue (id), le point de passage de sa
## voisine à chaque bout (before, after), pour que la courbe continue sans angle, et la largeur de cette
## voisine (width_a, width_b). Rues de ville seulement, chaussée avec chaussée, ruelle avec ruelle.
static func joints(at: Dictionary, list: Array) -> Dictionary:
	var arms := {}
	for st: Dictionary in list:
		var kind: String = st.get("kind", "road")
		if st.get("rural", false) and kind != "circuit" or not kind in ["road", "alley", "circuit"] or not at.has(st.a) or not at.has(st.b) or st.a == st.b:
			continue
		var via: Array = st.get("via", [])
		for end: String in ["a", "b"]:
			var node: String = st[end]
			var to: Vector2 = at[st.b if end == "a" else st.a]
			if not via.is_empty():
				var v: Array = via[0] if end == "a" else via[via.size() - 1]
				to = Vector2(v[0], v[1])
			if not arms.has(node):
				arms[node] = []
			arms[node].append({"id": st.id, "end": end, "to": to, "kind": kind, "width": float(st.get("width", 8.0))})
	var out := {}
	for node: String in arms:
		var c: Vector2 = at[node]
		var pairs := []
		var here: Array = arms[node]
		for i in here.size():
			for j in range(i + 1, here.size()):
				if here[i].kind != here[j].kind or here[i].id == here[j].id:
					continue
				var bend := absf((c - (here[i].to as Vector2)).angle_to((here[j].to as Vector2) - c))
				if bend < FOLLOW:
					pairs.append([bend, i, j])
		pairs.sort_custom(func(x, y): return x[0] < y[0])
		var used := {}
		for p: Array in pairs:
			if used.has(p[1]) or used.has(p[2]):
				continue
			used[p[1]] = true
			used[p[2]] = true
			for k: Array in [[here[p[1]], here[p[2]]], [here[p[2]], here[p[1]]]]:
				var o: Dictionary = out.get_or_add(k[0].id, {})
				o["before" if k[0].end == "a" else "after"] = k[1].to
				o["width_" + String(k[0].end)] = k[1].width
	return out


## Courbe de Catmull-Rom (centripète) passant par les points de contrôle, échantillonnée finement.
## before, after : point de passage de la rue qui la prolonge à chaque bout (null : aucune).
static func _spline(ctrl: Array[Vector2], before: Variant = null, after: Variant = null) -> Array[Vector2]:
	if ctrl.size() == 2 and before == null and after == null:
		return ctrl
	var out: Array[Vector2] = []
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector2 = ctrl[maxi(0, i - 1)] if i > 0 else (before if before != null else ctrl[0] * 2.0 - ctrl[1])
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[i + 2] if i + 2 < n else (after if after != null else ctrl[n - 1] * 2.0 - ctrl[n - 2])
		var steps := maxi(4, ceili(p1.distance_to(p2) / 0.5))
		for k in steps:
			out.append(_catmull(p0, p1, p2, p3, float(k) / steps))
	out.append(ctrl[n - 1])
	return out


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var a := 0.5
	var t0 := 0.0
	var t1 := t0 + pow(maxf(p0.distance_to(p1), 0.01), a)
	var t2 := t1 + pow(maxf(p1.distance_to(p2), 0.01), a)
	var t3 := t2 + pow(maxf(p2.distance_to(p3), 0.01), a)
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * (t1 - tt) / (t1 - t0) + p1 * (tt - t0) / (t1 - t0)
	var a2 := p1 * (t2 - tt) / (t2 - t1) + p2 * (tt - t1) / (t2 - t1)
	var a3 := p2 * (t3 - tt) / (t3 - t2) + p3 * (tt - t2) / (t3 - t2)
	var b1 := a1 * (t2 - tt) / (t2 - t0) + a2 * (tt - t0) / (t2 - t0)
	var b2 := a2 * (t3 - tt) / (t3 - t1) + a3 * (tt - t1) / (t3 - t1)
	return b1 * (t2 - tt) / (t2 - t1) + b2 * (tt - t1) / (t2 - t1)


## Points régulièrement espacés le long d'une ligne (les deux bouts gardés tels quels).
static func _resample(line: Array[Vector2], step: float) -> PackedVector2Array:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var count := maxi(1, roundi(total / step))
	var out := PackedVector2Array()
	out.append(line[0])
	var seg := 0
	var seg_start := 0.0
	for k in range(1, count):
		var want := total * k / count
		while seg < line.size() - 2 and seg_start + line[seg].distance_to(line[seg + 1]) < want:
			seg_start += line[seg].distance_to(line[seg + 1])
			seg += 1
		var len := line[seg].distance_to(line[seg + 1])
		out.append(line[seg].lerp(line[seg + 1], clampf((want - seg_start) / maxf(len, 1e-6), 0.0, 1.0)))
	out.append(line[line.size() - 1])
	return out


# ———————————————————————— Questions ————————————————————————

static func _key(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)


func _cells_of(a: Vector2, b: Vector2, pad: float) -> Array:
	var x0 := floori((minf(a.x, b.x) - pad) / CELL)
	var x1 := floori((maxf(a.x, b.x) + pad) / CELL)
	var y0 := floori((minf(a.y, b.y) - pad) / CELL)
	var y1 := floori((maxf(a.y, b.y) + pad) / CELL)
	var out := []
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			out.append(_key(x, y))
	return out


## Point de rue le plus proche (parmi les rues à moins de ~10 m) :
## {street (indice), d, point, s (distance le long de la rue), dir, side (+1 à gauche… selon le sens)}.
## Vide s'il n'y a pas de rue près de p.
func nearest(p: Vector2, filter := Callable()) -> Dictionary:
	var key := _key(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(key):
		return {}
	var best := {}
	var bd := INF
	for item: Array in _grid[key]:
		var st: Dictionary = streets[item[0]]
		if filter.is_valid() and not filter.call(st):
			continue
		var pts: PackedVector2Array = st.points
		var i: int = item[1]
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var q := a + ab * t
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			var dir := ab.normalized()
			best = {"street": item[0], "d": d, "point": q, "s": st.cum[i] + ab.length() * t, "dir": dir,
				"side": signf(dir.cross(p - q))}
	return best


func _flatten(key: Vector2i) -> void:
	var road := PackedVector2Array()
	var any := PackedVector2Array()
	for item: Array in _grid[key]:
		var st: Dictionary = streets[item[0]]
		var three := PackedVector2Array([st.points[item[1]], st.points[item[1] + 1], Vector2(half_at(st, st.cum[item[1]]), 0)])
		any.append_array(three)
		if is_road(st):
			road.append_array(three)
	_flat_road[key] = road
	_flat_any[key] = any


## Range toutes les cases d'avance : ensuite plus rien n'est écrit, on peut lire de plusieurs cœurs à la fois.
func settle() -> void:
	for key in _grid:
		if not _flat_any.has(key):
			_flatten(key)


## Sur une chaussée (ou une ruelle, un escalier si any_kind) ? margin élargit la rue.
## (Question posée des milliers de fois par seconde : les tronçons de chaque case sont rangés à plat.)
func on_street(p: Vector2, margin := 0.0, any_kind := false) -> bool:
	var key := _key(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(key):
		return false
	var flat: Dictionary = _flat_any if any_kind else _flat_road
	if not flat.has(key):
		_flatten(key)
	var list: PackedVector2Array = flat[key]
	var best := INF
	var half := 0.0
	for i in range(0, list.size(), 3):
		var d := Geometry2D.get_closest_point_to_segment(p, list[i], list[i + 1]).distance_squared_to(p)
		if d < best:
			best = d
			half = list[i + 2].x
	return best < INF and sqrt(best) < half + margin


## Sur une voie de cette sorte (« circuit ») ?
func on_kind(p: Vector2, kind: String, margin := 0.0) -> bool:
	for item: Array in _grid.get(_key(floori(p.x / CELL), floori(p.y / CELL)), []):
		var st: Dictionary = streets[item[0]]
		if st.kind == kind and Geometry2D.get_closest_point_to_segment(p, st.points[item[1]], st.points[item[1] + 1]).distance_to(p) < float(st.half) + margin:
			return true
	return false


## Distance au bord de la rue la plus proche (négative sur la chaussée) ; INF si aucune rue près.
func clearance(p: Vector2) -> float:
	var key := _key(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(key):
		return INF
	var best := INF
	for item: Array in _grid[key]:
		var st: Dictionary = streets[item[0]]
		var pts: PackedVector2Array = st.points
		var i: int = item[1]
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		best = minf(best, q.distance_to(p) - half_at(st, st.cum[i]))
	return best


## Point et direction à la distance s le long d'une rue.
func point_at(index: int, s: float) -> Vector2:
	var st: Dictionary = streets[index]
	var pts: PackedVector2Array = st.points
	var cum: PackedFloat32Array = st.cum
	s = clampf(s, 0.0, st.length)
	var lo := 0
	var hi := pts.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := cum[hi] - cum[lo]
	return pts[lo].lerp(pts[hi], (s - cum[lo]) / seg if seg > 1e-6 else 0.0)


func dir_at(index: int, s: float) -> Vector2:
	var st: Dictionary = streets[index]
	var a := point_at(index, maxf(0.0, s - 0.75))
	var b := point_at(index, minf(st.length, s + 0.75))
	return (b - a).normalized()


## Normale à gauche du sens de la rue (vue de dessus, y vers le sud : la gauche est (dir.y, -dir.x)).
static func left_of(dir: Vector2) -> Vector2:
	return Vector2(dir.y, -dir.x)


## Rue qui relie directement deux carrefours (indice, et vrai si on la prend à l'envers) ; -1 sinon.
func street_between(a: String, b: String) -> Array:
	for i: int in at_node.get(a, []):
		var st: Dictionary = streets[i]
		if st.a == a and st.b == b:
			return [i, false]
		if st.b == a and st.a == b:
			return [i, true]
	return [-1, false]


## Le tracé d'une boucle de circulation qui passe par ces carrefours (dans l'ordre, refermée).
## Les longues lignes droites gardent peu de points ; les courbes en gardent assez.
func loop_path(ids: Array) -> Array[Vector2]:
	var dense: Array[Vector2] = []
	for k in ids.size():
		var a: String = ids[k]
		var b: String = ids[(k + 1) % ids.size()]
		var found := street_between(a, b)
		assert(found[0] >= 0, "Boucle de circulation : pas de rue entre %s et %s" % [a, b])
		var pts: PackedVector2Array = streets[found[0]].points
		var line := Array(pts)
		if found[1]:
			line.reverse()
		for i in line.size() - 1:
			dense.append(line[i])
	# On garde un point quand la direction a tourné de plus de 3° ou tous les 8 m, et chaque carrefour.
	var out: Array[Vector2] = []
	var corners := {}
	for id in ids:
		corners[nodes[id]] = true
	var last_dir := Vector2.ZERO
	var since := 0.0
	for i in dense.size():
		var p := dense[i]
		var nxt := dense[(i + 1) % dense.size()]
		var dir := (nxt - p).normalized()
		if out.is_empty() or corners.has(p) or since >= 8.0 or (last_dir != Vector2.ZERO and last_dir.angle_to(dir) * last_dir.angle_to(dir) > 0.0028):
			out.append(p)
			last_dir = dir
			since = 0.0
		since += p.distance_to(nxt)
	return out
