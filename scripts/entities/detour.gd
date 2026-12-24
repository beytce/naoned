class_name Detour
extends RefCounted
## Contourner à pied les véhicules arrêtés (étape 41) : les chemins des passants ne connaissent que les murs, et quelqu'un
## qui rejoint le joueur de l'autre côté d'un camion courait sur place contre sa tôle.
## On cherche le plus court par les coins des véhicules gênants ; sans rien en travers, on va tout droit.

## Épaisseur d'une figurine autour de la tôle, et distance à laquelle on passe les coins.
const BODY := 0.28
const CORNER := 0.55
const REACH := 14.0


## Le prochain point à viser pour aller de from à to.
static func next(world: ZoneWorld, vehicles: Array[Vehicle], from: Vector2, to: Vector2) -> Vector2:
	var near: Array[Vehicle] = []
	var middle := (from + to) / 2.0
	var wide := minf(REACH, from.distance_to(to) / 2.0) + 6.0
	for v in vehicles:
		if absf(v.speed) < 1.0 and not v is Boat and v.pos2.distance_squared_to(middle) < wide * wide:
			near.append(v)
	if not _barred(near, from, to):
		return to
	# Les coins de ce qui gêne, puis le plus court chemin de coin en coin.
	var points := PackedVector2Array([from, to])
	for v in near:
		var hx: float = float(v.spec.length) / 2.0 + CORNER
		var hy: float = float(v.spec.width) / 2.0 + CORNER
		for c: Vector2 in [Vector2(hx, hy), Vector2(hx, -hy), Vector2(-hx, hy), Vector2(-hx, -hy)]:
			var q := v.pos2 + c.rotated(v.heading)
			if not world.blocked(q, 0.3) and not _inside(near, q):
				points.append(q)
	var cost := PackedFloat32Array()
	cost.resize(points.size())
	cost.fill(INF)
	cost[0] = 0.0
	var came := PackedInt32Array()
	came.resize(points.size())
	came.fill(-1)
	var done := {}
	while true:
		var k := -1
		for i in points.size():
			if not done.has(i) and cost[i] < INF and (k < 0 or cost[i] < cost[k]):
				k = i
		if k < 0:
			return to
		if k == 1:
			break
		done[k] = true
		for i in points.size():
			if done.has(i):
				continue
			var c := cost[k] + points[k].distance_to(points[i])
			if c < cost[i] and not _barred(near, points[k], points[i]) and world.clear_path(points[k], points[i], 0.3):
				cost[i] = c
				came[i] = k
	var at := 1
	while came[at] > 0:
		at = came[at]
	return points[at]


static func _inside(vehicles: Array[Vehicle], q: Vector2) -> bool:
	for v in vehicles:
		var a := v.to_local2(q)
		if absf(a.x) < float(v.spec.length) / 2.0 + BODY and absf(a.y) < float(v.spec.width) / 2.0 + BODY:
			return true
	return false


## Un véhicule est-il en travers ? (Contre sa tôle, au départ ou à l'arrivée, seule la tôle elle-même compte.)
static func _barred(vehicles: Array[Vehicle], from: Vector2, to: Vector2) -> bool:
	for v in vehicles:
		var a := v.to_local2(from)
		var b := v.to_local2(to)
		var half := Vector2(float(v.spec.length), float(v.spec.width)) / 2.0
		var grown := half + Vector2(BODY, BODY)
		if absf(a.x) < grown.x and absf(a.y) < grown.y or absf(b.x) < grown.x and absf(b.y) < grown.y:
			grown = half - Vector2(0.05, 0.05)
		if _crosses(a, b, grown):
			return true
	return false


## Le segment a–b passe-t-il dans le rectangle centré de demi-côtés half ?
static func _crosses(a: Vector2, b: Vector2, half: Vector2) -> bool:
	var lo := 0.0
	var hi := 1.0
	var d := b - a
	for i in 2:
		if absf(d[i]) < 1e-5:
			if absf(a[i]) >= half[i]:
				return false
			continue
		var s := (-half[i] - a[i]) / d[i]
		var e := (half[i] - a[i]) / d[i]
		lo = maxf(lo, minf(s, e))
		hi = minf(hi, maxf(s, e))
	return lo < hi
