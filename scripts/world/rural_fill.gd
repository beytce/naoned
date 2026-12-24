class_name RuralFill
extends RefCounted
## Remplit la campagne (quartiers « rural ») : parcelles cultivées découpées dans les « terroirs » des
## données, haies de cyprès et murets de pierre sèche entre elles, platanes de la nationale, bois,
## garrigue. Logique seule. Résultat dans la zone :
##   - fields : [{id, kind, rot, poly: PackedVector2Array}] (les rangs sont dessinés d'après ça) ;
##   - landuse : le sol de chaque parcelle (dessin, son des pas, conduite) ;
##   - woods : {essence: PackedFloat32Array x, y, taille, angle …} (des milliers d'arbres : listes compactes) ;
##   - truffle_oaks : les chênes truffiers du bois privé.

## Rayon du tronc (obstacle) à taille 1 ; 0 : on passe au travers.
const TRUNK := {"plane": 0.38, "pine": 0.3, "oak": 0.34, "olive": 0.3, "cypress": 0.3, "fruit": 0.2, "bush": 0.0, "rock": 0.75, "vinepost": 0.0}
## Place prise au sol à taille 1 (deux arbres ne se touchent pas trop).
const ROOM := {"plane": 3.0, "pine": 2.6, "oak": 2.8, "olive": 2.2, "cypress": 1.0, "fruit": 1.8, "bush": 0.9, "rock": 0.9}
## Cultures plantées d'arbres : essence, distance entre rangs, distance dans le rang, taille.
const ORCHARDS := {"olive": ["olive", 7.0, 6.4, 1.05], "fruit": ["fruit", 5.6, 4.6, 1.0]}
## Rien de semé si le terrain penche plus que ça.
const STEEP := 0.26
const PLANE_EVERY := 12.0
## Garrigue : un élément pour tant de mètres carrés, là où rien d'autre ne pousse.
const GARRIGUE := 95.0
const CELL := 6.0

var gen: CityGen
var zone: Dictionary
var net: StreetNet
var terrain: Terrain
var rng := RandomNumberGenerator.new()
var _areas: Array[Rect2] = []
var _town: Array[Rect2] = []
## Emprise des routes élargie d'un bas-côté : {poly, box}.
var _roads: Array[Dictionary] = []
var _fields: Array[Dictionary] = []
var _field_grid := {}
var _plants := {}


## Cours de ferme et parvis : [{poly, box}].
var _yards: Array[Dictionary] = []


func _init(g: CityGen) -> void:
	gen = g
	zone = g.zone
	net = g.net
	terrain = g.terrain
	rng.seed = 2306


func run() -> void:
	for d: Dictionary in zone.get("districts", []):
		var r := Rect2(d.x, d.y, d.w, d.h)
		if d.get("rural", false):
			_areas.append(r)
		else:
			_town.append(r)
	zone.woods = {}
	var drawn: Array = zone.get("fields", [])
	zone.fields = []
	zone.truffle_oaks = []
	if _areas.is_empty():
		return
	_buffer_roads()
	_round_yards()
	for f: Dictionary in drawn:
		_field(String(f.kind), _points(f.poly), float(f.get("rot", 0.0)), String(f.get("id", "")))
	for t: Dictionary in zone.get("terroirs", []):
		_terroir(t)
	_bales()
	_avenues()
	_orchards()
	_cliff()
	for w: Dictionary in zone.get("woods_at", []):
		_wood(w)
	_garrigue()
	zone.erase("terroirs")
	zone.erase("woods_at")


static func _points(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(Vector2(p[0], p[1]))
	return out


static func _box(poly: PackedVector2Array) -> Rect2:
	var b := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		b = b.expand(p)
	return b


static func area_of(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		s += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(s) / 2.0


func _rural(p: Vector2, margin := 0.0) -> bool:
	for t in _town:
		if t.grow(margin).has_point(p):
			return false
	for a in _areas:
		if a.has_point(p):
			return true
	return false


## Cours de ferme aux bords adoucis (dessinées à gros traits dans les données) ; rien n'y pousse tout seul.
func _round_yards() -> void:
	for l: Dictionary in zone.landuse:
		if not l.kind in ["farmyard", "gravel", "plaza", "forecourt"]:
			continue
		var poly := _points(l.poly)
		if not _rural(poly[0]) and not _rural(poly[poly.size() / 2]):
			continue
		if not l.kind in ["plaza", "forecourt"]:
			for k in 2:
				var smooth := PackedVector2Array()
				for i in poly.size():
					var a := poly[i]
					var b := poly[(i + 1) % poly.size()]
					var cut := minf(0.25, 5.0 / maxf(1.0, a.distance_to(b)))
					smooth.append(a.lerp(b, cut))
					smooth.append(a.lerp(b, 1.0 - cut))
				poly = smooth
			l.poly = poly
		_yards.append({"poly": poly, "box": _box(poly).grow(1.0)})


# ———————————————————————— Parcelles ————————————————————————

func _buffer_roads() -> void:
	for st: Dictionary in net.streets:
		var pts: PackedVector2Array = st.points
		var near := false
		for p in [pts[0], pts[pts.size() / 2], pts[pts.size() - 1]]:
			near = near or _rural(p, 0.0)
		if not near:
			continue
		var line := PackedVector2Array()
		for k in range(0, pts.size(), 5):
			line.append(pts[k])
		line.append(pts[pts.size() - 1])
		var margin := 4.4 if st.trees else (1.6 if st.kind == "track" else (3.2 if st.kind == "rail" else (6.0 if st.kind == "circuit" else 2.4)))
		# Par tronçons : de petits contours, découpe rapide.
		for k in range(0, line.size() - 1, 6):
			for poly in Geometry2D.offset_polyline(line.slice(k, mini(k + 7, line.size())), float(st.half) + margin, Geometry2D.JOIN_MITER, Geometry2D.END_SQUARE):
				_roads.append({"poly": poly, "box": _box(poly)})


func _terroir(t: Dictionary) -> void:
	var poly := _points(t.poly)
	var crops: Array = []
	for k: String in t.crops:
		crops.append([k, t.crops[k]])
	var rot := deg_to_rad(float(t.get("rot", 0.0)))
	var u := Vector2.from_angle(rot)
	var v := Vector2(-u.y, u.x)
	var c := _box(poly).get_center()
	var cw: float = t.cell[0]
	var ch: float = t.cell[1]
	var reach := _box(poly).size.length() / 2.0
	var before := ""
	for j in range(floori(-reach / ch), ceili(reach / ch)):
		# Rangées décalées, parcelles de largeurs inégales : pas un quadrillage.
		var s := -reach + rng.randf_range(-0.5, 0.0) * cw
		while s < reach:
			var w := cw * rng.randf_range(0.7, 1.3)
			var gap := 1.5
			var quad := PackedVector2Array([c + u * (s + gap) + v * (j * ch + gap), c + u * (s + w - gap) + v * (j * ch + gap),
				c + u * (s + w - gap) + v * ((j + 1) * ch - gap), c + u * (s + gap) + v * ((j + 1) * ch - gap)])
			s += w
			var kind: String = _weighted(crops)
			if kind == before and rng.randf() < 0.5:
				kind = _weighted(crops)
			before = kind
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(quad, poly):
				for part: PackedVector2Array in _free_parts(piece):
					if area_of(part) < 190.0 or _too_steep(part):
						continue
					var turn := 90.0 if kind in ["vine", "lavender", "salad", "veg"] and rng.randf() < 0.3 else 0.0
					_field(kind, part, float(t.get("rot", 0.0)) + turn, "")
					_edges(part, u, v, String(t.get("edge", "")))


## La parcelle moins les routes, les cours, les bâtiments et les parcelles déjà posées.
func _free_parts(poly: PackedVector2Array) -> Array:
	var parts: Array = [poly]
	var box := _box(poly)
	var cuts: Array = []
	for r in _roads:
		if (r.box as Rect2).intersects(box):
			cuts.append(r.poly)
	for f in _fields:
		if (f.box as Rect2).intersects(box):
			cuts.append(f.poly)
	for l: Dictionary in zone.landuse:
		var lp := _points(l.poly) if not l.poly is PackedVector2Array else l.poly as PackedVector2Array
		if _box(lp).grow(2.0).intersects(box):
			for g in Geometry2D.offset_polygon(lp, 2.0, Geometry2D.JOIN_MITER):
				cuts.append(g)
	for b: Dictionary in zone.buildings:
		var bp := CityGen.building_poly(b, 4.0)
		if _box(bp).intersects(box):
			cuts.append(bp)
	for p: Dictionary in zone.props:
		if p.has("generated") or not box.grow(6.0).has_point(Vector2(p.x, p.y)):
			continue
		cuts.append(CityGen.circle_poly(Vector2(p.x, p.y), {"windmill": 9.0, "chapel": 10.0, "borie": 5.0, "beehives": 3.5}.get(p.type, 2.0)))
	for w in terrain.waters:
		if (_box(w.poly) as Rect2).grow(9.0).intersects(box):
			for g in Geometry2D.offset_polygon(w.poly, 9.0, Geometry2D.JOIN_MITER):
				cuts.append(g)
	for cut: PackedVector2Array in cuts:
		var next: Array = []
		for part: PackedVector2Array in parts:
			var got := Geometry2D.clip_polygons(part, cut)
			var holed := false
			for g in got:
				holed = holed or Geometry2D.is_polygon_clockwise(g) != Geometry2D.is_polygon_clockwise(part)
			# Un trou au milieu : on renonce à cette parcelle plutôt que de la dessiner fausse.
			if holed:
				continue
			for g in got:
				if area_of(g) > 120.0:
					next.append(g)
		parts = next
	var out: Array = []
	for part: PackedVector2Array in parts:
		var slim := PackedVector2Array()
		for q in part:
			if slim.is_empty() or slim[slim.size() - 1].distance_to(q) > 0.8:
				slim.append(q.snapped(Vector2(0.01, 0.01)))
		# Une lanière trop étroite n'est pas une parcelle.
		if slim.size() < 3 or Geometry2D.offset_polygon(slim, -4.5).is_empty():
			continue
		var inside := true
		for q in slim:
			inside = inside and _rural(q, 3.0)
		if inside:
			out.append(slim)
	return out


func _too_steep(poly: PackedVector2Array) -> bool:
	var s := 0.0
	var c := Vector2.ZERO
	for q in poly:
		s = maxf(s, terrain.slope(q).length())
		c += q
	return maxf(s * 0.8, terrain.slope(c / poly.size()).length()) > STEEP


func _field(kind: String, poly: PackedVector2Array, rot: float, id: String) -> void:
	var f := {"id": id if id != "" else "f%d" % _fields.size(), "kind": kind, "rot": snappedf(rot, 0.1), "poly": poly}
	zone.fields.append(f)
	zone.landuse.append({"kind": "crop_" + kind, "poly": poly, "field": f.id})
	var box := _box(poly)
	_fields.append({"poly": poly, "box": box, "kind": kind, "rot": rot})
	for x in range(floori(box.position.x / 32.0), floori(box.end.x / 32.0) + 1):
		for y in range(floori(box.position.y / 32.0), floori(box.end.y / 32.0) + 1):
			var key := Vector2i(x, y)
			if not _field_grid.has(key):
				_field_grid[key] = []
			_field_grid[key].append(_fields.size() - 1)


func _in_field(p: Vector2, margin := 0.0) -> bool:
	for i: int in _field_grid.get(Vector2i(floori(p.x / 32.0), floori(p.y / 32.0)), []):
		var f := _fields[i]
		if not (f.box as Rect2).grow(margin).has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p, f.poly):
			return true
		if margin > 0.0:
			for e in f.poly.size():
				if Geometry2D.get_closest_point_to_segment(p, f.poly[e], f.poly[(e + 1) % f.poly.size()]).distance_to(p) < margin:
					return true
	return false


## Bords d'une parcelle : muret, haie ou cyprès, sur un ou deux côtés, avec des passages.
func _edges(poly: PackedVector2Array, u: Vector2, v: Vector2, edge: String) -> void:
	if edge == "":
		return
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + n * 0.5, poly):
			n = -n
		if a.distance_to(b) < 9.0:
			continue
		# Cyprès au nord et à l'ouest (contre le mistral) ; murets au sud et le long des chemins.
		if edge == "cypress":
			if n.dot(v) > -0.6 or rng.randf() < 0.3:
				continue
			var m := int(a.distance_to(b) / 2.1)
			for k in m:
				_grow("cypress", a + d * (k + 0.5) * 2.1 + n * 0.9, rng.randf_range(0.8, 1.0), 0.0, false)
			continue
		if rng.randf() < 0.42 or absf(n.dot(v)) < 0.2 and rng.randf() < 0.4:
			continue
		var kind := "drystone" if edge == "wall" else "hedge"
		var s := rng.randf_range(0.0, 3.0)
		var length := a.distance_to(b)
		while s < length - 3.0:
			var e := minf(length, s + rng.randf_range(12.0, 26.0))
			var p0 := a + d * s + n * 0.8
			var p1 := a + d * e + n * 0.8
			if _wall_ok(p0, p1):
				zone.walls.append({"ax": snappedf(p0.x, 0.01), "ay": snappedf(p0.y, 0.01), "bx": snappedf(p1.x, 0.01), "by": snappedf(p1.y, 0.01),
					"h": 0.75 if kind == "drystone" else BlockFill.GARDEN_WALL, "kind": kind})
			s = e + rng.randf_range(3.5, 6.0)


func _wall_ok(a: Vector2, b: Vector2) -> bool:
	var n := maxi(2, ceili(a.distance_to(b) / 1.5))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if net.clearance(p) < 0.9 or gen._point_taken(p) or _in_field(p) or not _rural(p, 1.0):
			return false
	return true


func _weighted(list: Array) -> String:
	var total := 0.0
	for e in list:
		total += e[1]
	var r := rng.randf() * total
	for e in list:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return list[-1][0]


# ———————————————————————— Arbres ————————————————————————

## Plante une essence en p si la place est libre (spaced : pas trop près d'un autre arbre).
func _grow(kind: String, p: Vector2, size: float, room := -1.0, wild := true, clear := 1.7) -> bool:
	if not _rural(p, 0.8) or terrain.height(p) < 0.25:
		return false
	for o: Array in zone.get("open", []):
		if Rect2(o[0], o[1], o[2], o[3]).has_point(p):
			return false
	if net.clearance(p) < clear or gen._inside_taken(p):
		return false
	var need: float = (ROOM[kind] * size) if room < 0.0 else room
	if wild and _in_field(p, minf(need * 0.5, 1.4)):
		return false
	if wild:
		for y: Dictionary in _yards:
			if (y.box as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, y.poly):
				return false
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if need > 0.0:
		for x in range(key.x - 1, key.x + 2):
			for y in range(key.y - 1, key.y + 2):
				for q: Vector3 in _plants.get(Vector2i(x, y), []):
					if Vector2(q.x, q.y).distance_to(p) < (need + q.z) * 0.62:
						return false
	if not _plants.has(key):
		_plants[key] = []
	_plants[key].append(Vector3(p.x, p.y, need))
	if not zone.woods.has(kind):
		zone.woods[kind] = PackedFloat32Array()
	zone.woods[kind].append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(size, 0.01), snappedf(rng.randf() * TAU, 0.01)])
	return true


## Les platanes de la nationale, de chaque côté.
func _avenues() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if not st.rural or not st.trees:
			continue
		var s := gen._trim(index, st.a) + 9.0
		var end: float = float(st.length) - gen._trim(index, st.b) - 9.0
		var n := maxi(1, int((end - s) / PLANE_EVERY))
		for k in n + 1:
			var at := s + (end - s) * float(k) / n
			var p := net.point_at(index, at)
			var side := StreetNet.left_of(net.dir_at(index, at)) * (float(st.half) + 2.3)
			for q: Vector2 in [p + side, p - side]:
				if rng.randf() < 0.93:
					_grow("plane", q, rng.randf_range(1.15, 1.4), 2.0, false, 1.5)


## Oliviers et arbres fruitiers, en rangs dans leurs parcelles.
func _orchards() -> void:
	for f in _fields:
		if not ORCHARDS.has(f.kind):
			continue
		var o: Array = ORCHARDS[f.kind]
		for p in rows(f.poly, deg_to_rad(f.rot), o[1], o[2], 1.6):
			if rng.randf() < 0.95:
				_grow(o[0], p + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)), o[3] * rng.randf_range(0.88, 1.12), 0.5, false)


## Points en rangs dans un contour : rangs orientés selon angle, écartés de gap, un point tous les step.
static func rows(poly: PackedVector2Array, angle: float, gap: float, step: float, inset := 0.6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var u := Vector2.from_angle(angle)
	var v := Vector2(-u.y, u.x)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in poly:
		var l := Vector2(q.dot(u), q.dot(v))
		lo = lo.min(l)
		hi = hi.max(l)
	var y := lo.y + inset + gap * 0.25
	while y < hi.y - inset * 0.5:
		# Le rang coupe le contour en segments : on y répartit les points.
		var xs := PackedFloat32Array()
		for i in poly.size():
			var a := Vector2(poly[i].dot(u), poly[i].dot(v))
			var b := Vector2(poly[(i + 1) % poly.size()].dot(u), poly[(i + 1) % poly.size()].dot(v))
			if (a.y > y) != (b.y > y):
				xs.append(a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y))
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			var x := xs[i] + inset + step * 0.5
			while x <= xs[i + 1] - inset - step * 0.5 + 0.01:
				out.append(u * x + v * y)
				x += step
		y += gap
	return out


## Bottes de paille rondes dans les chaumes (sauf dans les parcelles du travail à la ferme).
func _bales() -> void:
	for f: Dictionary in zone.fields:
		if f.kind != "stubble" or f.id in ["labour", "paille"]:
			continue
		for p in rows(f.poly, deg_to_rad(f.rot), 13.0, 11.0, 3.0):
			if rng.randf() < 0.75:
				var q := p + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0))
				zone.props.append({"type": "bale", "x": snappedf(q.x, 0.01), "y": snappedf(q.y, 0.01), "rot": snappedf(float(f.rot) + rng.randf_range(-25.0, 25.0), 0.1), "generated": true})


## Les gros rochers au pied de la crête (là où l'on ne passe plus).
func _cliff() -> void:
	for line: Array in zone.get("limits", []):
		var pts := _points(line)
		for i in pts.size() - 1:
			var n := ceili(pts[i].distance_to(pts[i + 1]) / 2.6)
			for k in n:
				var p := pts[i].lerp(pts[i + 1], float(k) / n) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.8, 0.8))
				_grow("rock", p, rng.randf_range(1.6, 2.9), 0.0, false)
				if rng.randf() < 0.5:
					_grow("rock", p + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-6.0, -2.5)), rng.randf_range(1.8, 3.4), 0.0, false)


func _wood(w: Dictionary) -> void:
	var poly := _points(w.poly)
	var box := _box(poly)
	var mix: Array = []
	for k: String in w.mix:
		mix.append([k, w.mix[k]])
	var count := int(area_of(poly) / float(w.density) * 1.7)
	for i in count:
		var p := box.position + Vector2(rng.randf() * box.size.x, rng.randf() * box.size.y)
		if not Geometry2D.is_point_in_polygon(p, poly):
			continue
		var kind := _weighted(mix)
		_grow(kind, p, rng.randf_range(0.85, 1.3), -1.0, true, 2.0)
		if rng.randf() < float(w.get("bush", 0.3)):
			_grow("bush", p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.8, 3.4), rng.randf_range(0.7, 1.3))
	# Chênes truffiers : espacés, loin de la bastide et du bord, cerclés d'herbe brûlée.
	var tries := 0
	var want := int(w.get("truffles", 0))
	while zone.truffle_oaks.size() < want and tries < 4000:
		tries += 1
		var oaks: PackedFloat32Array = zone.woods.get("oak", PackedFloat32Array())
		var i := rng.randi_range(0, oaks.size() / 4 - 1) * 4
		var p := Vector2(oaks[i], oaks[i + 1])
		if not Geometry2D.is_point_in_polygon(p, poly) or net.clearance(p) < 6.0 or _in_field(p, 5.0) or _yard_near(p, 16.0) \
				or Geometry2D.offset_polygon(poly, -12.0).all(func(q): return not Geometry2D.is_point_in_polygon(p, q)):
			continue
		var ok := true
		for o: Dictionary in zone.truffle_oaks:
			ok = ok and Vector2(o.x, o.y).distance_to(p) > 24.0
		if not ok:
			continue
		zone.truffle_oaks.append({"x": oaks[i], "y": oaks[i + 1]})
		zone.landuse.append({"kind": "burnt", "poly": CityGen.circle_poly(p, 3.1)})


func _yard_near(p: Vector2, d: float) -> bool:
	for b: Dictionary in zone.buildings:
		var bp := CityGen.building_poly(b, d)
		if _box(bp).has_point(p):
			return true
	return false


## Ce qui reste : buissons, rochers, pins et chênes isolés, plus serrés par endroits.
func _garrigue() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 1.0 / 60.0
	for a in _areas:
		for i in int(a.get_area() / GARRIGUE):
			var p := a.position + Vector2(rng.randf() * a.size.x, rng.randf() * a.size.y)
			var dense := noise.get_noise_2dv(p) * 0.5 + 0.5
			if rng.randf() > 0.25 + dense or p.y < -1262.0:
				continue
			var r := rng.randf()
			if r < 0.52:
				_grow("bush", p, rng.randf_range(0.6, 1.35))
			elif r < 0.62:
				_grow("rock", p, rng.randf_range(0.5, 1.3), -1.0, true, 2.2)
			elif r < 0.78:
				_grow("pine", p, rng.randf_range(0.8, 1.2), -1.0, true, 2.4)
			elif r < 0.92:
				_grow("oak", p, rng.randf_range(0.7, 1.1), -1.0, true, 2.4)
			else:
				_grow("olive", p, rng.randf_range(0.8, 1.1), -1.0, true, 2.2)
