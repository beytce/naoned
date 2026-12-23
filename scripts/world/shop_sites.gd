class_name ShopSites
extends RefCounted
## Met chaque boutique (bâtiment où l'on entre) exactement au bord du trottoir de sa rue.
## Une boutique ne se tourne pas (son intérieur est dessiné droit) : c'est elle qui glisse jusqu'au
## trottoir, puis sa rue qui se redresse devant elle pour passer bien parallèle à la façade.
## Travaille sur la carte assemblée, en mètres, avant la génération des maisons et du relief.

## Une rue qui fait un angle plus grand avec la façade n'est pas « sa » rue.
const PARALLEL := deg_to_rad(40.0)
## On ne déplace pas une boutique de plus que ça (m).
const FARTHEST := 18.0
## Longueur sur laquelle la rue reprend sa courbe de chaque côté de la façade (m).
const BLEND := 16.0
## Jeu entre le mur et le trottoir, comme pour les maisons.
const GAP := 0.05


## Déplace une boutique avec tout ce qu'elle contient.
static func move(it: Dictionary, by: Vector2) -> void:
	var all: Array = [it, it.get("wake", {}), it.get("keeper", {})]
	all.append_array(it.get("furniture", []))
	if it.has("garage"):
		all.append_array([it.garage.box, it.garage.bay])
	for d: Dictionary in all:
		if d.has("x"):
			d.x = snappedf(float(d.x) + by.x, 0.01)
			d.y = snappedf(float(d.y) + by.y, 0.01)


static func settle(city: Dictionary) -> void:
	var net := StreetNet.new(city)
	# Tracé de travail des rues que l'on redresse : indice → points.
	var bent := {}
	for it: Dictionary in city.interiors:
		# Les hangars sont sur le terre-plein, la mairie au milieu de son esplanade.
		if it.has("hangar") or it.get("on_square", false):
			continue
		var site := _street_of(it, net, bent)
		if site.is_empty():
			continue
		var by: Vector2 = site.out * site.shift
		# Une autre rue passe sur le côté : on glisse le long de la façade pour la dégager.
		by += _slide(it, by, site, net)
		_shift(city, it, by)
		_straighten(it, site, net, bent)
	for index: int in bent:
		var pts: PackedVector2Array = bent[index]
		var via := []
		var steps := maxi(2, roundi(float(net.streets[index].length) / 2.5))
		for k in range(1, steps):
			var q := pts[roundi(float(k) * (pts.size() - 1) / steps)]
			via.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		city.streets[index].via = via
	# Rien de posé dans une boutique ou un box (un banc de l'ancien jardin, un palmier…).
	var rooms: Array[Rect2] = []
	for it: Dictionary in city.interiors:
		if it.has("hangar"):
			continue
		rooms.append(Rect2(it.x, it.y, it.w, it.h).grow(0.3))
		if it.has("garage"):
			for part: Dictionary in [it.garage.box, it.garage.bay]:
				rooms.append(Rect2(part.x, part.y, part.w, part.h))
	city.props = city.props.filter(func(d: Dictionary) -> bool:
		return d.has("on") or not d.has("x") or not rooms.any(func(r: Rect2): return r.has_point(Vector2(d.x, d.y))))


## Façade d'une boutique : {m : milieu, out : vers la rue, along : le long du mur, half : demi-longueur}.
static func front(it: Dictionary) -> Dictionary:
	var c := Vector2(it.x + it.w / 2.0, it.y + it.h / 2.0)
	var out: Vector2 = {"n": Vector2(0, -1), "s": Vector2(0, 1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(it.door.side)]
	var size := Vector2(it.w, it.h)
	return {"m": c + out * absf(out.dot(size)) / 2.0, "out": out, "along": Vector2(-out.y, out.x), "half": absf(out.orthogonal().dot(size)) / 2.0}


## La rue d'une boutique : la plus proche qui longe sa façade (du côté de la porte), et de combien il faut
## avancer pour toucher le trottoir. Vide : aucune (boutique dans un jardin, village).
static func _street_of(it: Dictionary, net: StreetNet, bent: Dictionary) -> Dictionary:
	var f := front(it)
	var best := {}
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if (st.rural and not st.get("walk", false)) or not st.kind in ["road", "alley"]:
			continue
		# Une boutique d'en face a déjà pu redresser cette rue.
		var pts: PackedVector2Array = bent.get(index, st.points)
		var sum := 0.0
		var n := 0
		for k in pts.size() - 1:
			var rel := pts[k] - (f.m as Vector2)
			if absf(rel.dot(f.along)) > f.half or absf(rel.dot(f.out)) > FARTHEST + 16.0:
				continue
			if absf((pts[k + 1] - pts[k]).normalized().dot(f.along)) < cos(PARALLEL):
				continue
			sum += rel.dot(f.out) - CityGen.setback(st) - GAP
			n += 1
		if n < 3:
			continue
		var shift := sum / n
		# Une vraie rue plutôt qu'une ruelle, à distance égale.
		var cost := absf(shift) + (0.0 if StreetNet.is_road(st) else 6.0)
		if absf(shift) <= FARTHEST and (best.is_empty() or cost < best.cost):
			best = {"street": index, "shift": shift, "cost": cost, "out": f.out}
	return best


## Décalage le long de la façade qui dégage les autres rues (nul s'il n'y en a pas besoin).
static func _slide(it: Dictionary, by: Vector2, site: Dictionary, net: StreetNet) -> Vector2:
	var along: Vector2 = front(it).along
	for k in 25:
		for sgn: float in ([1.0] if k == 0 else [1.0, -1.0]):
			var d := along * sgn * k * 0.5
			if _clear(it, by + d, site.street, net):
				return d
	return Vector2.ZERO


static func _clear(it: Dictionary, by: Vector2, but: int, net: StreetNet) -> bool:
	var r := Rect2(it.x, it.y, it.w, it.h)
	if it.has("garage"):
		for key in ["box", "bay"]:
			var g: Dictionary = it.garage[key]
			if key == "box":
				r = r.merge(Rect2(g.x, g.y, g.w, g.h))
	r.position += by
	var cells := {}
	var x := r.position.x
	while x <= r.end.x + 0.01:
		var y := r.position.y
		while y <= r.end.y + 0.01:
			var p := Vector2(x, y)
			for item: Array in net._grid.get(Vector2i(floori(p.x / StreetNet.CELL), floori(p.y / StreetNet.CELL)), []):
				if item[0] == but:
					continue
				var st: Dictionary = net.streets[item[0]]
				var q := Geometry2D.get_closest_point_to_segment(p, st.points[item[1]], st.points[item[1] + 1])
				# La rue qui prolonge la sienne passe au même endroit : seulement ce qui vient de côté.
				if q.distance_to(p) < CityGen.setback(st) - 0.4:
					return false
			y += r.size.y / 4.0
		x += r.size.x / 4.0
	return true


## Déplace la boutique, et ce qui est posé devant ou dedans (comme City.to_real).
static func _shift(city: Dictionary, it: Dictionary, by: Vector2) -> void:
	if by.length() < 0.02:
		return
	var near := Rect2(it.x, it.y, it.w, it.h).grow(2.5)
	move(it, by)
	var items: Array = city.props + city.vehicles + city.rentals + city.jobs.contacts + city.jobs.drops
	for key in ["spawn", "hospital", "police_station"]:
		items.append(city.get(key, {}))
	for d: Dictionary in items:
		if d.has("x") and not d.has("on") and near.has_point(Vector2(d.x, d.y)):
			d.x = snappedf(float(d.x) + by.x, 0.01)
			d.y = snappedf(float(d.y) + by.y, 0.01)
	for id: String in city.walk_nodes:
		var q: Array = city.walk_nodes[id]
		if near.has_point(Vector2(q[0], q[1])):
			city.walk_nodes[id] = [snappedf(q[0] + by.x, 0.01), snappedf(q[1] + by.y, 0.01)]


## Redresse la rue devant la façade ; de chaque côté, elle rejoint sa courbe en douceur. Ses deux
## carrefours ne bougent pas.
static func _straighten(it: Dictionary, site: Dictionary, net: StreetNet, bent: Dictionary) -> void:
	var st: Dictionary = net.streets[site.street]
	var pts: PackedVector2Array = bent.get(site.street, (st.points as PackedVector2Array).duplicate())
	var f := front(it)
	var want := CityGen.setback(st) + GAP
	for k in range(1, pts.size() - 1):
		var rel := pts[k] - (f.m as Vector2)
		var v := rel.dot(f.out)
		if v < 0.0 or v > want + 12.0:
			continue
		var w := 1.0 - smoothstep(0.0, BLEND, absf(rel.dot(f.along)) - f.half - 1.5)
		var from_end := minf(st.cum[k], float(st.length) - st.cum[k])
		pts[k] += (f.out as Vector2) * (want - v) * w * smoothstep(0.0, 6.0, from_end)
	bent[site.street] = pts
