class_name RailLine
extends RefCounted
## La voie du petit train (étape 41) : les rues de genre « rail » mises bout à bout, un point par mètre avec sa hauteur, et
## les passages à niveau là où une route la coupe. Ne dépend pas de l'affichage.

var points := PackedVector2Array()
var heights := PackedFloat32Array()
var length := 0.0
## [{id, x, y, s, dir, closed, arms: [{stop, dir, group, post, reach}]}] : un tableau partagé avec les feux (TrafficSignals).
var gates: Array = []


## La ligne de cette ville, ou null s'il n'y en a pas.
static func of(net: StreetNet, terrain: Terrain) -> RailLine:
	var list: Array = net.streets.filter(func(st: Dictionary) -> bool: return st.kind == "rail")
	if list.is_empty():
		return null
	# Le bout du bas : un carrefour où n'arrive qu'une voie, et rien d'autre.
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.id) < String(b.id))
	var line := RailLine.new()
	var nodes := []
	for st: Dictionary in list:
		nodes.append([st.b, line.length + float(st.length)])
		var pts: PackedVector2Array = st.points
		for i in range(0 if line.points.is_empty() else 1, pts.size()):
			line.points.append(pts[i])
		line.length += float(st.length)
	# Un point par mètre exactement.
	line.points = _even(line.points, line.length)
	line.length = float(line.points.size() - 1)
	for q in line.points:
		line.heights.append(terrain.height(q) if terrain else 0.0)
	line._smooth()
	for n: Array in nodes:
		line._gate(net, String(n[0]))
	if terrain:
		for gate: Dictionary in line.gates:
			line._ease_over(gate, terrain)
	return line


## Au passage à niveau, la route est parfois un peu plus haute que la voie : les rails montent jusqu'à elle, en douceur.
func _ease_over(gate: Dictionary, terrain: Terrain) -> void:
	const WIDE := 6
	const SPAN := 22
	var mid := int(gate.s)
	var lift := PackedFloat32Array()
	for k in range(-SPAN, SPAN + 1):
		var up := 0.0
		if absi(k) <= WIDE:
			var side := right_of(dir(mid + k))
			for off: float in [-0.9, 0.0, 0.9]:
				up = maxf(up, terrain.height(at(mid + k) + side * off) - height(mid + k))
		lift.append(minf(up, 0.4))
	# Le plus haut des alentours, puis une pente régulière de part et d'autre.
	for k in range(1, lift.size()):
		lift[k] = maxf(lift[k], lift[k - 1] - 0.03)
	for k in range(lift.size() - 2, -1, -1):
		lift[k] = maxf(lift[k], lift[k + 1] - 0.03)
	for k in lift.size():
		var i := mid - SPAN + k
		if i >= 0 and i < heights.size():
			heights[i] += lift[k] * smoothstep(0.0, 6.0, minf(k, lift.size() - 1 - k))


static func _even(pts: PackedVector2Array, total: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0
	var done := 0.0
	for s in int(total) + 1:
		while i < pts.size() - 2 and done + pts[i].distance_to(pts[i + 1]) < s:
			done += pts[i].distance_to(pts[i + 1])
			i += 1
		var d := pts[i].distance_to(pts[i + 1])
		out.append(pts[i].lerp(pts[i + 1], clampf((s - done) / maxf(d, 0.001), 0.0, 1.0)))
	return out


## Le terrain est en facettes de quelques mètres : la voie passe au milieu, sans cassure.
func _smooth() -> void:
	for turn in 2:
		var sum := PackedFloat32Array([0.0])
		for v in heights:
			sum.append(sum[-1] + v)
		for k in heights.size():
			var r := mini(3, mini(k, heights.size() - 1 - k))
			heights[k] = (sum[k + r + 1] - sum[k - r]) / float(2 * r + 1)


func at(s: float) -> Vector2:
	var q := clampf(s, 0.0, length - 0.001)
	var i := int(q)
	return points[i].lerp(points[i + 1], q - i)


func height(s: float) -> float:
	var q := clampf(s, 0.0, length - 0.001)
	var i := int(q)
	return lerpf(heights[i], heights[i + 1], q - i)


func dir(s: float) -> Vector2:
	return (at(s + 0.6) - at(s - 0.6)).normalized()


static func right_of(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


## Le point de la voie le plus proche : [s, écart (m, positif à droite en montant)].
func project(p: Vector2) -> Array:
	var best := INF
	var bi := 0
	for i in range(0, points.size(), 8):
		var d := points[i].distance_squared_to(p)
		if d < best:
			best = d
			bi = i
	var out := [0.0, INF]
	for i in range(maxi(0, bi - 8), mini(points.size() - 1, bi + 8)):
		var q := Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1])
		if q.distance_to(p) < absf(out[1]):
			var side := signf((points[i + 1] - points[i]).cross(p - points[i]))
			out = [i + points[i].distance_to(q), q.distance_to(p) * (side if side != 0.0 else 1.0)]
	return out


## Un véhicule posé sur ses deux essieux porteurs : centre au sol, inclinaison comprise. +x : vers la montagne.
func stand(s: float, bogie: float, sink := 0.0) -> Transform3D:
	var a := at(s - bogie)
	var b := at(s + bogie)
	var pa := Vector3(a.x, height(s - bogie) - sink, a.y)
	var pb := Vector3(b.x, height(s + bogie) - sink, b.y)
	var x := (pb - pa).normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), (pa + pb) / 2.0)


const RAIL := preload("res://data/rail.gd")


func _gate(net: StreetNet, node: String) -> void:
	var c: Vector2 = net.nodes[node]
	var here := project(c)
	var arms := []
	for i: int in net.at_node.get(node, []):
		var st: Dictionary = net.streets[i]
		if not StreetNet.is_road(st):
			continue
		var from_a: bool = st.a == node
		# On s'éloigne le long de la route jusqu'à être à bonne distance de la voie.
		var s := 2.0
		var q := c
		while s < 14.0:
			q = net.point_at(i, s if from_a else float(st.length) - s)
			if absf(project(q)[1]) >= float(RAIL.GATE.back):
				break
			s += 0.25
		var out: Vector2 = net.dir_at(i, s if from_a else float(st.length) - s) * (1.0 if from_a else -1.0)
		var half := StreetNet.half_at(st, s if from_a else float(st.length) - s)
		var come := -out
		var stop := q + out * 1.6
		arms.append({"stop": [stop.x, stop.y], "dir": [come.x, come.y], "group": 0,
			"post": q + right_of(come) * (half + 0.75), "come": come, "reach": half + 0.5})
	if not arms.is_empty():
		gates.append({"id": "pn_" + node, "x": c.x, "y": c.y, "s": float(here[0]), "closed": false, "arms": arms})
