class_name Terrain
extends RefCounted
## Le relief de la ville : une grille de hauteurs (un point par mètre) sur les quartiers dessinés
## en courbes. Hors de cette grille, le sol est plat (hauteur 0), comme dans les anciens quartiers.
##
## Construit à partir des données « relief » (collines, eau, replats) et du réseau de rues :
##   1. les collines (la plus haute l'emporte), en pente douce jusqu'à leur pied ;
##   2. les rues sont nivelées en travers (une rue ne penche que dans sa longueur), talus autour ;
##   3. l'eau creuse le sol : quai (mur droit), rochers (pente courte) ou plage (pente longue) ;
##   4. les replats (places, commerces, garage) sont mis à niveau, raccordés en douceur.
## Ne dépend pas de l'affichage.

const STEP := 1.0
## Le niveau de l'eau (la surface que l'on voit) et le fond.
const WATER := -0.55
const FLOOR := -2.6
## Plus bas que ça, c'est de l'eau : on n'y marche pas, on n'y roule pas.
const WET := -0.3
const SHORE := {"quay": 0.35, "rock": 6.0, "beach": 20.0}
## Talus de part et d'autre d'une rue nivelée.
const BANK := 7.0
## Pente la plus forte d'une rue (22 %, comme les rues raides d'une ville de collines).
const MAX_GRADE := 0.22
## La crémaillère grimpe sagement.
const RAIL_GRADE := 0.1

var origin := Vector2.ZERO
var cols := 0
var rows := 0
var h := PackedFloat32Array()
## Étendues d'eau : {poly: PackedVector2Array, kinds: Array[String] (genre de chaque bord)}.
var waters: Array[Dictionary] = []
## Rectangle couvert par la grille (vide : tout est plat).
var bounds := Rect2()


func _init(relief: Dictionary, net: StreetNet, extra_flats: Array = []) -> void:
	if relief.is_empty() or not relief.has("bounds"):
		return
	var b: Array = relief.bounds
	bounds = Rect2(b[0], b[1], b[2], b[3]).grow(6.0)
	origin = bounds.position
	cols = ceili(bounds.size.x / STEP) + 1
	rows = ceili(bounds.size.y / STEP) + 1
	h.resize(cols * rows)
	h.fill(0.0)
	for w: Dictionary in relief.get("water", []):
		var poly := PackedVector2Array()
		for p in w.poly:
			poly.append(Vector2(p[0], p[1]))
		var kinds: Array[String] = []
		for i in poly.size():
			kinds.append(String(w.get("edges", {}).get(str(i), w.get("edge", "quay"))))
		waters.append({"poly": poly, "kinds": kinds})
	_hills(relief.get("hills", []))
	_mesas(relief.get("mesas", []))
	_roll(relief.get("rolling", []))
	if net != null and not net.is_empty():
		_level_streets(net)
	_carve_water()
	var flats: Array = relief.get("flats", []).duplicate()
	flats.append_array(extra_flats)
	for f: Dictionary in flats:
		_flatten(f)
	# Les rues trop raides sont adoucies (pente plafonnée), puis on refait les abords.
	if net != null and not net.is_empty():
		_level_streets(net, _eased_profiles(net))
		_carve_water()
		for f: Dictionary in extra_flats:
			_flatten(f)
	_shoals(relief.get("shoals", []))
	# Au 64e de mètre près : invisible, et la ville préparée à l'avance se compresse bien mieux.
	for i in h.size():
		h[i] = roundf(h[i] * 64.0) / 64.0


## Relief déjà calculé (ville préparée à l'avance, voir data/city.gd) : on reprend la grille telle quelle.
static func from_data(d: Dictionary) -> Terrain:
	var t := Terrain.new({}, null)
	t.origin = d.origin
	t.cols = d.cols
	t.rows = d.rows
	t.h = d.h
	t.bounds = d.bounds
	for w: Dictionary in d.waters:
		var kinds: Array[String] = []
		kinds.assign(w.kinds)
		t.waters.append({"poly": w.poly, "kinds": kinds})
	return t


func to_data() -> Dictionary:
	return {"origin": origin, "cols": cols, "rows": rows, "h": h, "bounds": bounds, "waters": waters}


func active() -> bool:
	return cols > 0


func _idx(i: int, j: int) -> int:
	return j * cols + i


func _pos(i: int, j: int) -> Vector2:
	return origin + Vector2(i, j) * STEP


# ———————————————————————— Construction ————————————————————————

func _hills(hills: Array) -> void:
	# Chaque colline n'est calculée que sur son emprise (la carte est grande) ; la plus haute l'emporte.
	for hl: Dictionary in hills:
		var sc: Array = hl.get("scale", [1.0, 1.0])
		var sx := float(sc[0])
		var sy := float(sc[1])
		var hx := float(hl.x)
		var hy := float(hl.y)
		var flat := float(hl.get("flat", 0.0))
		var radius := float(hl.radius)
		var span := maxf(0.1, radius - flat)
		var top := float(hl.top)
		var i0 := maxi(0, floori((hx - radius * sx - origin.x) / STEP))
		var i1 := mini(cols - 1, ceili((hx + radius * sx - origin.x) / STEP))
		var j0 := maxi(0, floori((hy - radius * sy - origin.y) / STEP))
		var j1 := mini(rows - 1, ceili((hy + radius * sy - origin.y) / STEP))
		for j in range(j0, j1 + 1):
			var dy := (origin.y + j * STEP - hy) / sy
			for i in range(i0, i1 + 1):
				var dx := (origin.x + i * STEP - hx) / sx
				var d := sqrt(dx * dx + dy * dy)
				if d >= radius:
					continue
				var v := top * (1.0 - smoothstep(0.0, 1.0, (d - flat) / span))
				var id := j * cols + i
				if v > h[id]:
					h[id] = v


## Le contour d'un plateau. « coast » : il suit la côte, à tant de mètres du bord (la falaise tombe dans l'eau).
static func mesa_poly(m: Dictionary, seas: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for q: Array in m.poly:
		poly.append(Vector2(q[0], q[1]))
	if m.has("coast"):
		for w: Dictionary in seas:
			for grown: PackedVector2Array in Geometry2D.offset_polygon(w.poly, float(m.coast), Geometry2D.JOIN_ROUND):
				if Geometry2D.is_polygon_clockwise(grown):
					continue
				var best := PackedVector2Array()
				for piece: PackedVector2Array in Geometry2D.clip_polygons(poly, grown):
					if RuralFill.area_of(piece) > RuralFill.area_of(best):
						best = piece
				if not best.is_empty():
					poly = best
	return poly


## Hauts-fonds : l'eau y est claire. {poly, h : le fond, blend : raccord (m)} ; seul le fond de la mer remonte.
func _shoals(list: Array) -> void:
	for s: Dictionary in list:
		var poly := PackedVector2Array()
		for q: Array in s.poly:
			poly.append(Vector2(q[0], q[1]))
		var blend := float(s.get("blend", 10.0))
		var box := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			box = box.expand(q)
		box = box.grow(blend)
		for j in range(maxi(0, floori((box.position.y - origin.y) / STEP)), mini(rows - 1, ceili((box.end.y - origin.y) / STEP)) + 1):
			for i in range(maxi(0, floori((box.position.x - origin.x) / STEP)), mini(cols - 1, ceili((box.end.x - origin.x) / STEP)) + 1):
				var id := _idx(i, j)
				if h[id] >= float(s.h):
					continue
				var p := _pos(i, j)
				var d := 0.0
				if not Geometry2D.is_point_in_polygon(p, poly):
					d = INF
					for e in poly.size():
						d = minf(d, Geometry2D.get_closest_point_to_segment(p, poly[e], poly[(e + 1) % poly.size()]).distance_to(p))
				if d < blend:
					h[id] = maxf(h[id], lerpf(float(s.h), h[id], smoothstep(0.0, blend, d)))


## Plateaux à bord franc (étape 41, les calanques) : {poly, top (m), edge : largeur de la falaise (m)}.
## Le plus haut l'emporte, comme pour les collines.
func _mesas(mesas: Array) -> void:
	for m: Dictionary in mesas:
		var poly := mesa_poly(m, waters)
		var box := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			box = box.expand(q)
		var edge := float(m.get("edge", 3.0))
		box = box.grow(edge)
		var top := float(m.top)
		for j in range(maxi(0, floori((box.position.y - origin.y) / STEP)), mini(rows - 1, ceili((box.end.y - origin.y) / STEP)) + 1):
			for i in range(maxi(0, floori((box.position.x - origin.x) / STEP)), mini(cols - 1, ceili((box.end.x - origin.x) / STEP)) + 1):
				var p := _pos(i, j)
				var d := 0.0
				if not Geometry2D.is_point_in_polygon(p, poly):
					d = INF
					for e in poly.size():
						d = minf(d, Geometry2D.get_closest_point_to_segment(p, poly[e], poly[(e + 1) % poly.size()]).distance_to(p))
					if d >= edge:
						continue
				var id := _idx(i, j)
				h[id] = maxf(h[id], top * (1.0 - smoothstep(0.0, 1.0, d / edge)))


## Terrain vallonné de la campagne : {rect, amp (m), size (m), fade (m : s'efface vers le bord), seed}.
func _roll(list: Array) -> void:
	for n: Dictionary in list:
		var noise := FastNoiseLite.new()
		noise.seed = int(n.get("seed", 5))
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 1.0 / float(n.size)
		noise.fractal_octaves = 2
		var r: Array = n.rect
		var amp := float(n.amp)
		var fade := float(n.get("fade", 60.0))
		var i0 := maxi(0, ceili((float(r[0]) - origin.x) / STEP))
		var i1 := mini(cols - 1, floori((float(r[0]) + float(r[2]) - origin.x) / STEP))
		var j0 := maxi(0, ceili((float(r[1]) - origin.y) / STEP))
		var j1 := mini(rows - 1, floori((float(r[1]) + float(r[3]) - origin.y) / STEP))
		for j in range(j0, j1 + 1):
			var y := origin.y + j * STEP
			var ey := minf(y - float(r[1]), float(r[1]) + float(r[3]) - y)
			for i in range(i0, i1 + 1):
				var x := origin.x + i * STEP
				var edge := minf(ey, minf(x - float(r[0]), float(r[0]) + float(r[2]) - x))
				h[j * cols + i] += amp * (noise.get_noise_2d(x, y) * 0.5 + 0.5) * smoothstep(0.0, fade, edge)


## Chaque point près d'une rue prend la hauteur du milieu de la rue le plus proche (la rue ne penche
## pas en travers), puis on rejoint le terrain naturel en pente douce.
func _level_streets(net: StreetNet, profiles := {}) -> void:
	var base := h.duplicate()
	var near_d := PackedFloat32Array()
	near_d.resize(h.size())
	near_d.fill(INF)
	var near_h := PackedFloat32Array()
	near_h.resize(h.size())
	var near_half := PackedFloat32Array()
	near_half.resize(h.size())
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var pts: PackedVector2Array = st.points
		var half: float = st.half
		var reach := half + StreetNet.SIDEWALK + BANK
		var prof: PackedFloat32Array = profiles.get(index, PackedFloat32Array())
		# Les longues routes de campagne : un tronçon tous les 4 m suffit (quatre fois moins de calcul).
		var stride := 4 if st.rural or st.kind == "track" else 1
		for k in range(0, pts.size() - 1, stride):
			var k1 := mini(k + stride, pts.size() - 1)
			var a := pts[k]
			var b := pts[k1]
			var ha := _sample(base, a) if prof.is_empty() else prof[k]
			var hb := _sample(base, b) if prof.is_empty() else prof[k1]
			var i0 := maxi(0, floori((minf(a.x, b.x) - reach - origin.x) / STEP))
			var i1 := mini(cols - 1, ceili((maxf(a.x, b.x) + reach - origin.x) / STEP))
			var j0 := maxi(0, floori((minf(a.y, b.y) - reach - origin.y) / STEP))
			var j1 := mini(rows - 1, ceili((maxf(a.y, b.y) + reach - origin.y) / STEP))
			var ab := b - a
			var len2 := maxf(ab.length_squared(), 1e-9)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var p := _pos(i, j)
					var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
					var d := p.distance_to(a + ab * t) - half
					var id := _idx(i, j)
					if d < near_d[id]:
						near_d[id] = d
						near_h[id] = lerpf(ha, hb, t)
						near_half[id] = half
	for id in h.size():
		var d := near_d[id]
		if d == INF:
			continue
		var w := smoothstep(StreetNet.SIDEWALK, StreetNet.SIDEWALK + BANK, d)
		h[id] = lerpf(near_h[id], base[id], w)


## Hauteur le long de chaque rue, bouts fixés, pente plafonnée à MAX_GRADE (aller puis retour).
func _eased_profiles(net: StreetNet) -> Dictionary:
	var out := {}
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var pts: PackedVector2Array = st.points
		var n := pts.size()
		var prof := PackedFloat32Array()
		var steepest := RAIL_GRADE if st.kind in ["rail", "circuit"] else MAX_GRADE
		for p in pts:
			prof.append(_sample(h, p))
		for k in range(1, n - 1):
			var g := steepest * pts[k].distance_to(pts[k - 1])
			prof[k] = clampf(prof[k], prof[k - 1] - g, prof[k - 1] + g)
		for k in range(n - 2, 0, -1):
			var g := steepest * pts[k].distance_to(pts[k + 1])
			prof[k] = clampf(prof[k], prof[k + 1] - g, prof[k + 1] + g)
		if st.kind in ["rail", "circuit"] and n > 30:
			# Un train n'aime pas les bosses : la voie est lissée sur une vingtaine de mètres (bouts fixes).
			for turn in 3:
				var sum := PackedFloat32Array([0.0])
				for v in prof:
					sum.append(sum[-1] + v)
				for k in range(1, n - 1):
					var r := mini(12, mini(k, n - 1 - k))
					prof[k] = (sum[k + r + 1] - sum[k - r]) / float(2 * r + 1)
		out[index] = prof
	return out


func _carve_water() -> void:
	for w in waters:
		var poly: PackedVector2Array = w.poly
		var box := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			box = box.expand(p)
		var i0 := maxi(0, floori((box.position.x - origin.x) / STEP))
		var i1 := mini(cols - 1, ceili((box.end.x - origin.x) / STEP))
		var j0 := maxi(0, floori((box.position.y - origin.y) / STEP))
		var j1 := mini(rows - 1, ceili((box.end.y - origin.y) / STEP))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := _pos(i, j)
				if not Geometry2D.is_point_in_polygon(p, poly):
					continue
				# Bord le plus proche : son genre décide de la pente.
				var bd := INF
				var kind := "quay"
				for e in poly.size():
					var q := Geometry2D.get_closest_point_to_segment(p, poly[e], poly[(e + 1) % poly.size()])
					var d := q.distance_to(p)
					if d < bd:
						bd = d
						kind = w.kinds[e]
				var id := _idx(i, j)
				var depth := FLOOR
				if kind == "quay":
					depth = h[id] if bd < SHORE.quay else FLOOR
				else:
					depth = lerpf(minf(h[id], 0.0), FLOOR, smoothstep(0.0, SHORE[kind], bd))
				h[id] = minf(h[id], depth)


## Replat : {rect: [x, y, w, h]} ou {poly: [[x, y], …]} ; hauteur « h », ou prise au point « at »
## (sinon au centre) ; raccord « blend » mètres autour.
func _flatten(f: Dictionary) -> void:
	var poly := PackedVector2Array()
	if f.has("rect"):
		var r: Array = f.rect
		poly = PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[0] + r[2], r[1]), Vector2(r[0] + r[2], r[1] + r[3]), Vector2(r[0], r[1] + r[3])])
	else:
		for p in f.poly:
			poly.append(Vector2(p[0], p[1]))
	var center := Vector2.ZERO
	for p in poly:
		center += p
	center /= poly.size()
	var level: float
	if f.has("h"):
		level = f.h
	else:
		var at: Array = f.get("at", [center.x, center.y])
		level = height(Vector2(at[0], at[1]))
	var blend: float = f.get("blend", 3.0)
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	box = box.grow(blend)
	var i0 := maxi(0, floori((box.position.x - origin.x) / STEP))
	var i1 := mini(cols - 1, ceili((box.end.x - origin.x) / STEP))
	var j0 := maxi(0, floori((box.position.y - origin.y) / STEP))
	var j1 := mini(rows - 1, ceili((box.end.y - origin.y) / STEP))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := _pos(i, j)
			var d := 0.0
			if not Geometry2D.is_point_in_polygon(p, poly):
				d = INF
				for e in poly.size():
					d = minf(d, Geometry2D.get_closest_point_to_segment(p, poly[e], poly[(e + 1) % poly.size()]).distance_to(p))
			if d > blend:
				continue
			var id := _idx(i, j)
			if h[id] < WET:
				continue
			h[id] = lerpf(level, h[id], smoothstep(0.0, maxf(blend, 0.01), d))


# ———————————————————————— Questions ————————————————————————

func _sample(grid: PackedFloat32Array, p: Vector2) -> float:
	var x := (p.x - origin.x) / STEP
	var y := (p.y - origin.y) / STEP
	if x < 0 or y < 0 or x > cols - 1 or y > rows - 1:
		return 0.0
	var i := mini(floori(x), cols - 2)
	var j := mini(floori(y), rows - 2)
	var fx := x - i
	var fy := y - j
	var a := grid[_idx(i, j)]
	var b := grid[_idx(i + 1, j)]
	var c := grid[_idx(i, j + 1)]
	var d := grid[_idx(i + 1, j + 1)]
	# Même découpage en triangles que le maillage affiché (diagonale a–d).
	if fx >= fy:
		return a + (b - a) * fx + (d - b) * fy
	return a + (d - c) * fx + (c - a) * fy


## Hauteur du sol (0 hors de la grille).
func height(p: Vector2) -> float:
	if cols == 0:
		return 0.0
	return _sample(h, p)


## De l'eau sous ce point.
func is_wet(p: Vector2) -> bool:
	return cols > 0 and bounds.has_point(p) and _sample(h, p) < WET


## Pente du sol (vecteur 2D : de combien on monte par mètre vers x et vers y).
func slope(p: Vector2) -> Vector2:
	var e := 0.6
	return Vector2(height(p + Vector2(e, 0)) - height(p - Vector2(e, 0)), height(p + Vector2(0, e)) - height(p - Vector2(0, e))) / (2.0 * e)


## Hauteur au sommet (i, j) de la grille.
func at(i: int, j: int) -> float:
	return h[_idx(clampi(i, 0, cols - 1), clampi(j, 0, rows - 1))]
