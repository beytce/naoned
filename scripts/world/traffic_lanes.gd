class_name TrafficLanes
extends RefCounted
## Voies de circulation tirées des données de la zone (« traffic ») : des boucles fermées,
## une par sens, décalées à droite du milieu de la rue (on roule à droite).
## Ne dépend pas de l'affichage : uniquement de la géométrie, pour les conducteurs et les tests.

## Une voie : {points: Array[Vector2], cum: Array[float] (distance au début de chaque point),
## length: float, crossings: Array[{index, s, point}]}.
var lanes: Array[Dictionary] = []


func _init(traffic: Dictionary, crossings: Array) -> void:
	# Une boucle par quartier (« rings ») ; une zone seule peut n'en donner qu'une (« ring »).
	var rings: Array = traffic.get("rings", [traffic.ring] if traffic.has("ring") else [])
	var offset: float = traffic.get("lane_offset", 2.0)
	for raw in rings:
		var ring: Array[Vector2] = []
		for p in raw:
			ring.append(Vector2(p[0], p[1]))
		var reversed := ring.duplicate()
		reversed.reverse()
		for path in [ring, reversed]:
			lanes.append(_make_lane(_offset_loop(path, offset), crossings))


## Décale une boucle vers la droite du sens de marche (coins en onglet).
static func _offset_loop(path: Array, d: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := path.size()
	for i in n:
		var prev: Vector2 = path[(i - 1 + n) % n]
		var cur: Vector2 = path[i]
		var next: Vector2 = path[(i + 1) % n]
		var r_in := _right((cur - prev).normalized())
		var r_out := _right((next - cur).normalized())
		var miter := (r_in + r_out) / (1.0 + r_in.dot(r_out))
		out.append(cur + miter * d)
	return out


## Droite du sens de marche (vue de dessus, y vers le sud).
static func _right(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)


func _make_lane(points: Array[Vector2], crossings: Array) -> Dictionary:
	var cum: Array[float] = []
	var total := 0.0
	for i in points.size():
		cum.append(total)
		total += points[i].distance_to(points[(i + 1) % points.size()])
	var lane := {"points": points, "cum": cum, "length": total, "crossings": [], "corners": []}
	# Virages : là où la voie tourne nettement sur quelques mètres (les rues courbes ont des
	# points tous les quelques mètres, qui ne sont pas tous des virages).
	var n := points.size()
	for i in n:
		var back := _walk(points, i, -1, 4.0)
		var front := _walk(points, i, 1, 4.0)
		var d_in := (points[i] - back).normalized()
		var d_out := (front - points[i]).normalized()
		if absf(d_in.angle_to(d_out)) > 0.35:
			lane.corners.append(cum[i])
	# Où la voie coupe chaque passage piéton.
	for ci in crossings.size():
		var a: Vector2 = crossings[ci][0]
		var b: Vector2 = crossings[ci][1]
		for i in points.size():
			var p: Vector2 = points[i]
			var q: Vector2 = points[(i + 1) % points.size()]
			var hit = Geometry2D.segment_intersects_segment(p, q, a, b)
			if hit != null:
				lane.crossings.append({"index": ci, "s": cum[i] + p.distance_to(hit), "point": hit})
	return lane


## Point de la boucle à au moins dist mètres de points[i], en avançant (step 1) ou en reculant (-1).
static func _walk(points: Array[Vector2], i: int, step: int, dist: float) -> Vector2:
	var n := points.size()
	var k := i
	for m in n - 1:
		k = (k + step + n) % n
		if points[k].distance_to(points[i]) >= dist:
			return points[k]
	return points[(i + step + n) % n]


func length(lane: int) -> float:
	return lanes[lane].length


## Position sur la voie : {s (distance le long de la voie), lat (écart, positif à droite), dir}.
func project(lane: int, p: Vector2) -> Dictionary:
	var L: Dictionary = lanes[lane]
	var pts: Array = L.points
	var best := INF
	var out := {}
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var c := a + ab * t
		var d := p.distance_squared_to(c)
		if d < best:
			best = d
			var dir := ab.normalized()
			out = {"s": L.cum[i] + ab.length() * t, "lat": (p - c).dot(_right(dir)), "dir": dir}
	return out


## Comme project, mais seulement sur la portion de voie entre s0 et s0 + span (bien plus rapide sur
## une longue boucle) ; {} si cette portion est vide.
func project_ahead(lane: int, p: Vector2, s0: float, span: float) -> Dictionary:
	var L: Dictionary = lanes[lane]
	var pts: Array = L.points
	var cum: Array = L.cum
	var n := pts.size()
	var total: float = L.length
	s0 = fposmod(s0, total)
	# Premier segment qui contient s0 (recherche par dichotomie).
	var lo := _segment(cum, s0)
	var best := INF
	var bi := -1
	var bt := 0.0
	var covered := 0.0
	var reach := span + (s0 - float(cum[lo]))
	var i := lo
	var steps := 0
	var a: Vector2 = pts[i]
	while covered <= reach and steps < n:
		var k := i + 1 if i + 1 < n else 0
		var b: Vector2 = pts[k]
		var ab := b - a
		var len2 := ab.length_squared()
		if len2 > 1e-10:
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var d := p.distance_squared_to(a + ab * t)
			if d < best:
				best = d
				bi = i
				bt = t
			covered += sqrt(len2)
		a = b
		i = k
		steps += 1
	if bi < 0:
		return {}
	a = pts[bi]
	var ab: Vector2 = pts[(bi + 1) % n] - a
	var seg := ab.length()
	var dir := ab / seg
	return {"s": float(cum[bi]) + seg * bt, "lat": (p - a - ab * bt).dot(_right(dir)), "dir": dir}


## Point de la voie à la distance s (la boucle se referme).
func point_at(lane: int, s: float) -> Vector2:
	var L: Dictionary = lanes[lane]
	s = fposmod(s, L.length)
	var pts: Array = L.points
	var i := _segment(L.cum, s)
	var a: Vector2 = pts[i]
	var b: Vector2 = pts[(i + 1) % pts.size()]
	var seg := a.distance_to(b)
	return a.lerp(b, minf(1.0, (s - float(L.cum[i])) / seg)) if seg > 1e-6 else a


## Numéro du segment qui contient s (recherche par dichotomie).
static func _segment(cum: Array, s: float) -> int:
	var lo := 0
	var hi := cum.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if float(cum[mid]) <= s:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Rectangle qui entoure la portion de voie entre s0 et s0 + span : ce qui est dehors ne la touche pas.
func corridor(lane: int, s0: float, span: float) -> Rect2:
	var L: Dictionary = lanes[lane]
	var pts: Array = L.points
	s0 = fposmod(s0, L.length)
	var i := _segment(L.cum, s0)
	var r := Rect2(point_at(lane, s0), Vector2.ZERO).expand(point_at(lane, s0 + span))
	var covered := float(L.cum[i]) - s0
	for k in pts.size():
		covered += (pts[i] as Vector2).distance_to(pts[(i + 1) % pts.size()])
		i = (i + 1) % pts.size()
		if covered >= span:
			break
		r = r.expand(pts[i])
	return r


## Sens de marche à la distance s.
func dir_at(lane: int, s: float) -> Vector2:
	return (point_at(lane, s + 0.5) - point_at(lane, s - 0.5)).normalized()


## Distance jusqu'au prochain virage, devant s.
func to_next_corner(lane: int, s: float) -> float:
	var L: Dictionary = lanes[lane]
	var best := INF
	for c in L.corners:
		best = minf(best, fposmod(c - s, L.length))
	return best


## Distance de a vers b en avançant sur la boucle (toujours ≥ 0).
func ahead(lane: int, from_s: float, to_s: float) -> float:
	return fposmod(to_s - from_s, lanes[lane].length)
