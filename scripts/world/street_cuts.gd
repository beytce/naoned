class_name StreetCuts
extends RefCounted
## Jonctions au milieu d'une rue. Dans les données d'un quartier, une rue peut commencer ou finir
## « sur » une autre : {"a": "bd2@0.4", …} = à 40 % de la rue bd2. Ici, chaque rue visée est coupée
## à cet endroit (un vrai carrefour y apparaît) sans changer de tracé. Suivent tout seuls : les
## objets posés « on » cette rue, ses passages piétons et les boucles de circulation.
## Le premier morceau garde le nom de la rue ; les suivants s'appellent « rue+2 », « rue+3 »…

## Un passage piéton plus près que ça d'une nouvelle jonction disparaît (le carrefour a les siens).
const CROSSING_AWAY := 4.0
## Les quartiers sont dessinés au tiers, la campagne en mètres (data/city.gd).
const SCALE := 3.0


## Les quartiers (dictionnaires de data/zones/, déjà dupliqués), modifiés sur place. others : ce qui suit
## les rues sans appartenir à un quartier (la ligne de bus : traffic.loops et objets « on »).
static func apply(zones: Array, others := []) -> void:
	var nodes := {}
	var streets := {}
	var owner := {}
	# Vrai : ce carrefour est dessiné en mètres ; faux : au tiers (une route de campagne peut partir d'un quartier).
	var real := {}
	for z: Dictionary in zones:
		for id: String in z.get("street_nodes", {}):
			nodes[id] = Vector2(z.street_nodes[id][0], z.street_nodes[id][1])
			real[id] = z.get("metres", false)
		for st: Dictionary in z.get("streets", []):
			streets[st.id] = st
			owner[st.id] = z
	# Les coupures demandées, par rue.
	var cuts := {}
	for id: String in streets:
		for end: String in [streets[id].a, streets[id].b]:
			if not "@" in end:
				continue
			var on := end.get_slice("@", 0)
			assert(streets.has(on), "Jonction sur une rue inconnue : " + end)
			if not cuts.has(on):
				cuts[on] = {}
			cuts[on][end] = float(end.get_slice("@", 1))
	if cuts.is_empty():
		return
	# Tracé de chaque rue dès que ses deux bouts sont connus (une rue peut partir d'une rue qui part d'une rue).
	var lines := {}
	var next := StreetNet.joints(nodes, streets.values())
	var progress := true
	while progress:
		progress = false
		for id: String in streets:
			var st: Dictionary = streets[id]
			if lines.has(id) or not nodes.has(st.a) or not nodes.has(st.b):
				continue
			var metres: bool = owner[id].get("metres", false)
			var place := func(node: String) -> Vector2: return nodes[node] * (1.0 if real[node] == metres else (SCALE if metres else 1.0 / SCALE))
			var ctrl: Array[Vector2] = [place.call(st.a)]
			for v in st.get("via", []):
				ctrl.append(Vector2(v[0], v[1]))
			ctrl.append(place.call(st.b))
			lines[id] = StreetNet._resample(StreetNet._spline(ctrl, next.get(id, {}).get("before"), next.get(id, {}).get("after")), 0.25)
			for key: String in cuts.get(id, {}):
				nodes[key] = _at(lines[id], cuts[id][key])
				real[key] = metres
				owner[id].street_nodes[key] = [snappedf(nodes[key].x, 0.01), snappedf(nodes[key].y, 0.01)]
			progress = true
	assert(lines.size() == streets.size(), "Jonctions en boucle : une rue n'a pas pu être placée")
	# Coupe : morceaux {id, t0, t1} de chaque rue touchée.
	var pieces := {}
	for id: String in cuts:
		var st: Dictionary = streets[id]
		var keys: Array = cuts[id].keys()
		keys.sort_custom(func(x, y): return cuts[id][x] < cuts[id][y])
		var line: PackedVector2Array = lines[id]
		var length := _length(line)
		var list := []
		var stops := [[0.0, st.a]]
		for k: String in keys:
			stops.append([cuts[id][k], k])
		stops.append([1.0, st.b])
		var crossings: Array = st.get("crossings", [])
		var made := []
		for k in stops.size() - 1:
			var t0: float = stops[k][0]
			var t1: float = stops[k + 1][0]
			var p := st.duplicate(true)
			p.id = id if k == 0 else "%s+%d" % [id, k + 1]
			p.a = stops[k][1]
			p.b = stops[k + 1][1]
			var via := []
			var n := maxi(1, roundi((t1 - t0) * length / 2.5))
			for m in range(1, n):
				var q := _at(line, lerpf(t0, t1, float(m) / n))
				via.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
			p.via = via
			var cr := []
			for f in crossings:
				var t := float(f)
				if t > t0 and t < t1 and (k == 0 or (t - t0) * length > CROSSING_AWAY) and (k == stops.size() - 2 or (t1 - t) * length > CROSSING_AWAY):
					cr.append(snappedf((t - t0) / (t1 - t0), 0.001))
			p.crossings = cr
			made.append(p)
			list.append({"id": p.id, "t0": t0, "t1": t1})
		pieces[id] = {"list": list, "a": st.a, "b": st.b, "keys": keys}
		var all: Array = owner[id].streets
		var at := all.find(st)
		all.remove_at(at)
		for k in range(made.size() - 1, -1, -1):
			all.insert(at, made[k])
	# Objets posés le long d'une rue coupée : ils passent sur le bon morceau.
	for z: Dictionary in zones + others:
		_remap(z, pieces)
		for lp: Dictionary in z.get("traffic", {}).get("loops", []):
			lp.nodes = _loop(lp.nodes, pieces)


static func _remap(v: Variant, pieces: Dictionary) -> void:
	if v is Array:
		for x in v:
			_remap(x, pieces)
	elif v is Dictionary:
		if v.has("on") and pieces.has(v.on):
			var t := float(v.get("at", 0.5))
			for p: Dictionary in pieces[v.on].list:
				if t <= float(p.t1) or p.t1 == 1.0:
					v.on = p.id
					v.at = clampf((t - p.t0) / (p.t1 - p.t0), 0.0, 1.0)
					break
		for k in v:
			if v[k] is Array or v[k] is Dictionary:
				_remap(v[k], pieces)


## Une boucle de circulation passe par les nouveaux carrefours des rues qu'elle emprunte.
static func _loop(ids: Array, pieces: Dictionary) -> Array:
	var out := []
	for k in ids.size():
		var a: String = ids[k]
		var b: String = ids[(k + 1) % ids.size()]
		out.append(a)
		for id: String in pieces:
			var p: Dictionary = pieces[id]
			if p.a == a and p.b == b:
				out.append_array(p.keys)
				break
			if p.a == b and p.b == a:
				var back: Array = p.keys.duplicate()
				back.reverse()
				out.append_array(back)
				break
	return out


static func _length(line: PackedVector2Array) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


static func _at(line: PackedVector2Array, t: float) -> Vector2:
	# Points régulièrement espacés : l'indice suit la distance.
	var x := clampf(t, 0.0, 1.0) * (line.size() - 1)
	var i := mini(floori(x), line.size() - 2)
	return line[i].lerp(line[i + 1], x - i)
