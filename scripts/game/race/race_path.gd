class_name RacePath
extends RefCounted
## Le parcours d'une course (étape 41, lot B) : on donne les carrefours, il trouve les rues, arrondit les coudes, choisit
## une ligne droite pour le départ et prépare les notes du copilote (virages, bosses). Un point tous les deux mètres.

const STEP := RoutePilot.STEP

var points := PackedVector2Array()
## Demi-largeur de la chaussée, courbure (+ : à droite) à chaque point.
var half := PackedFloat32Array()
var bend := PackedFloat32Array()
var loop := false
## Carrefours traversés : {id, k}. Rues empruntées (numéros).
var nodes: Array[Dictionary] = []
var used := {}
## Notes : {k, end, side (+1 droite), grade (1 épingle … 5 rapide), angle, text} ; « jump » : une bosse.
var notes: Array[Dictionary] = []
## Ligne de départ (indice).
var line := 0


## Les rues entre deux carrefours, par le plus court ; chemins de terre si tracks. [[rue, à l'envers]…]
static func between(net: StreetNet, a: String, b: String, tracks: bool) -> Array:
	var dist := {a: 0.0}
	var from := {}
	var open := [a]
	var done := {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var id: String = open.pop_at(best)
		if done.has(id):
			continue
		done[id] = true
		if id == b:
			break
		for i: int in net.at_node.get(id, []):
			var st: Dictionary = net.streets[i]
			if st.kind in ["stairs", "alley", "rail"] or st.kind == "circuit" and not a.begins_with("ck_") or st.kind == "track" and not tracks:
				continue
			var to: String = st.b if st.a == id else st.a
			var d: float = dist[id] + float(st.length)
			if not dist.has(to) or d < dist[to]:
				dist[to] = d
				from[to] = [id, i]
				open.append(to)
	var out := []
	var at := b
	while at != a:
		if not from.has(at):
			return []
		var e: Array = from[at]
		out.push_front([e[1], net.streets[e[1]].b == e[0]])
		at = e[0]
	return out


## lead : des points avant le premier carrefour (duel : on part d'où l'on est).
## start : où tracer la ligne (sinon, la plus belle ligne droite du tour).
static func build(world: ZoneWorld, via: Array, looped: bool, tracks := false, lead := [], start := Vector2.INF) -> RacePath:
	var net := world.net
	var r := RacePath.new()
	r.loop = looped
	var raw: Array = []
	var wide: Array[float] = []
	var marks: Array[Dictionary] = []
	for q: Vector2 in lead:
		raw.append(q)
		wide.append(4.0)
	for v in via.size() - 1:
		for e: Array in between(net, via[v], via[v + 1], tracks):
			var st: Dictionary = net.streets[e[0]]
			r.used[e[0]] = true
			marks.append({"id": st.b if e[1] else st.a, "at": raw.size()})
			var n: int = st.points.size()
			for j in n - 1:
				var i := n - 1 - j if e[1] else j
				raw.append(st.points[i])
				wide.append(StreetNet.half_at(st, st.cum[i]))
	if raw.size() < 4:
		return null
	if not looped:
		raw.append(net.nodes[via[-1]])
		wide.append(wide[-1])
		marks.append({"id": via[-1], "at": raw.size() - 1})
	var pilot := RoutePilot.new()
	pilot.set_path(raw, looped)
	r.points = pilot.path
	# La largeur de chaque point : celle de la rue sous lui.
	var j := 0
	r.half.resize(r.points.size())
	for i in r.points.size():
		while j < raw.size() - 1 and r.points[i].distance_squared_to(raw[j + 1]) <= r.points[i].distance_squared_to(raw[j]):
			j += 1
		r.half[i] = wide[j]
	r._bends()
	if looped:
		r._turn_to(r._best_line() if start == Vector2.INF else r.index_near(start))
	else:
		r.line = 15 if lead.is_empty() else 0
	for m in marks:
		r.nodes.append({"id": m.id, "k": r.index_near(raw[m.at])})
	r._read(world)
	return r


func size() -> int:
	return points.size()


func length() -> float:
	return points.size() * STEP


func at(i: int) -> Vector2:
	return points[posmod(i, points.size())] if loop else points[clampi(i, 0, points.size() - 1)]


func way(i: int) -> Vector2:
	var d := at(i + 1) - at(i - 1)
	return d.normalized() if d.length() > 0.01 else Vector2.RIGHT


## À sa droite, quand on roule dans le sens de la course.
func right(i: int) -> Vector2:
	var w := way(i)
	return Vector2(-w.y, w.x)


func half_at(i: int) -> float:
	return half[posmod(i, half.size())] if loop else half[clampi(i, 0, half.size() - 1)]


func bend_at(i: int) -> float:
	return bend[posmod(i, bend.size())] if loop else bend[clampi(i, 0, bend.size() - 1)]


func index_near(p: Vector2) -> int:
	var best := 0
	for i in points.size():
		if points[i].distance_squared_to(p) < points[best].distance_squared_to(p):
			best = i
	return best


## Un pilote sur ce parcours.
func pilot() -> RoutePilot:
	var r := RoutePilot.new()
	r.path = points
	r.loop = loop
	r._bend = PackedFloat32Array()
	r._bend.resize(bend.size())
	for i in bend.size():
		r._bend[i] = absf(bend[i])
	return r


func _bends() -> void:
	bend.resize(points.size())
	for i in points.size():
		bend[i] = angle_difference((at(i) - at(i - 3)).angle(), (at(i + 3) - at(i)).angle()) / (3.0 * STEP) if loop or (i > 2 and i < points.size() - 3) else 0.0


## La plus belle ligne droite : trente mètres avant pour la grille, vingt-cinq après.
func _best_line() -> int:
	var best := 0
	var least := INF
	for i in range(0, points.size(), 2):
		var bad := 0.0
		for j in range(-17, 14):
			bad += absf(bend_at(i + j)) + (0.02 if half_at(i + j) < 4.1 else 0.0)
		if bad < least:
			least = bad
			best = i
	return best


func _turn_to(k: int) -> void:
	points = points.slice(k) + points.slice(0, k)
	half = half.slice(k) + half.slice(0, k)
	bend = bend.slice(k) + bend.slice(0, k)
	line = 0


## Lit le parcours comme un copilote : les virages, leur sévérité, et les bosses.
func _read(world: ZoneWorld) -> void:
	notes = []
	var i := 0
	var n := points.size()
	while i < n:
		if absf(bend_at(i)) < 0.022:
			i += 1
			continue
		var side := signf(bend_at(i))
		var from := i
		var sum := 0.0
		var most := 0.0
		while i < n and bend_at(i) * side > 0.014:
			sum += absf(bend_at(i)) * STEP
			most = maxf(most, absf(bend_at(i)))
			i += 1
		if sum < 0.3:
			continue
		var r := 1.0 / most
		var grade := 1 if r < 9.5 else (2 if r < 13.0 else (3 if r < 19.0 else (4 if r < 28.0 else 5)))
		var where := "droite" if side > 0.0 else "gauche"
		var text: String = ["", "%s serrée", "%s serrée", "%s", "%s", "%s rapide"][grade] % where
		if sum > 2.0:
			text = "épingle à %s" % where
			grade = 1
		notes.append({"k": from, "end": i, "side": side, "grade": grade, "angle": sum, "text": text.substr(0, 1).to_upper() + text.substr(1), "jump": false})
	if not loop:
		for q in range(6, n - 8, 2):
			var hump := world.base_at(at(q - 4)) - 2.0 * world.base_at(at(q)) + world.base_at(at(q + 4))
			if hump < -1.1 and (notes.is_empty() or notes.all(func(o: Dictionary) -> bool: return absi(int(o.k) - q) > 12)):
				notes.append({"k": q, "end": q + 2, "side": 0.0, "grade": 4, "angle": 0.0, "text": "Bosse", "jump": true})
		notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.k < b.k)


## La prochaine note après l'indice k : {note, far (m)} ; vide s'il n'y en a pas à moins de reach.
func ahead(k: int, reach := 90.0) -> Dictionary:
	var best := {}
	for o in notes:
		var d: float = (posmod(int(o.k) - k, points.size()) if loop else int(o.k) - k) * STEP
		if d >= 0.0 and d < reach and (best.is_empty() or d < best.far):
			best = {"note": o, "far": d}
		# On est dedans.
		elif not loop and k >= int(o.k) and k < int(o.end) or loop and k >= int(o.k) and k < int(o.end):
			return {"note": o, "far": 0.0}
	return best
