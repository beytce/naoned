class_name BlockFill
extends RefCounted
## Remplit le cœur des pâtés de maisons : derrière les façades, plus de prairie vide.
##   1. on repère le sol de ville (tout ce que les rues entourent, et une bande derrière elles) ;
##   2. les rues de villas : une parcelle par maison (haie, allée, jardin, parfois une piscine) ;
##   3. derrière chaque maison de rue : sa cour, son jardinet, son annexe ou son potager, clos d'un mur ;
##   4. ce qui reste : maisons de cour, ateliers, hangars, avec leur bout de terrain ;
##   5. les trous de façade sont fermés par un mur, une haie ou une palissade (parfois un passage) ;
##   6. les cours se meublent (linge, tables, pots, arbres, scooters) ; hors de la ville : garrigue.
## Travaille avec CityGen (places prises, maisons, tirage au sort commun) ; ne dépend pas de l'affichage.
##
## Écrit dans la zone :
##   urban : {ox, oy, cols, rows, step, kind: PackedByteArray} — sorte de sol nu (GROUND) ;
##   lots  : [{kind, poly}] — sols des parcelles (lawn, tiles, gravel, veg, concrete) ;
##   walls : [{ax, ay, bx, by, h, kind}] — clôtures (wall, hedge, stone, fence).

## Pas de la grille d'analyse (m).
const STEP := 2.0
const GROUND := {"nature": 0, "panier": 1, "cours": 2, "port": 3, "biscuit": 4, "plage": 5, "pralines": 5, "villa": 5, "dock": 3, "village": 1}
## Largeur de ville derrière une rue qui n'entoure rien (bord de la ville).
const EDGE := 27.0

## Sols des données où l'on entre à pied depuis le trottoir : jamais fermés par un mur ou une haie.
const OPEN_GROUND: Array[String] = ["plaza", "quay", "sand", "boardwalk", "grass", "court", "gravel"]

## Hauteur des murs, haies et clôtures des jardins (étape 38) : à la taille. Vus du sud, plus hauts, ils cachaient
## tout ce qui se passe derrière ; on les saute d'un bond (Player.hop).
const GARDEN_WALL := 1.1

## Le terrain derrière une maison : profondeur [min, max], usages [sorte, poids], clôture, hauteur du mur.
const LOTS := {
	"panier": {"depth": [4.0, 9.0], "uses": [["patio", 4], ["garden", 2], ["annex", 5], ["veg", 1]], "wall": "wall", "h": GARDEN_WALL},
	"cours": {"depth": [6.0, 12.0], "uses": [["patio", 3], ["garden", 2], ["annex", 4], ["court", 2]], "wall": "wall", "h": GARDEN_WALL},
	"village": {"depth": [4.0, 9.0], "uses": [["patio", 3], ["garden", 4], ["annex", 3], ["veg", 4]], "wall": "stone", "h": GARDEN_WALL},
	"port": {"depth": [6.0, 13.0], "uses": [["depot", 4], ["annex", 5], ["court", 2]], "wall": "wall", "h": GARDEN_WALL},
	"dock": {"depth": [6.0, 12.0], "uses": [["depot", 6], ["annex", 3], ["court", 2]], "wall": "wall", "h": GARDEN_WALL},
	"biscuit": {"depth": [6.0, 12.0], "uses": [["depot", 2], ["annex", 4], ["veg", 3], ["garden", 2], ["court", 2]], "wall": "wall", "h": GARDEN_WALL},
	"plage": {"depth": [7.0, 15.0], "uses": [["garden", 4], ["pool", 5], ["patio", 3], ["veg", 1]], "wall": "stone", "h": GARDEN_WALL},
	"pralines": {"depth": [8.0, 17.0], "uses": [["garden", 5], ["pool", 6], ["patio", 2]], "wall": "hedge", "h": GARDEN_WALL},
}
## Maisons du cœur des pâtés : [largeur, profondeur, sorte de bâtiment, hauteur min, max, poids].
const INNER := {
	"panier": [[9.0, 8.0, "", 6.0, 8.6, 4], [7.5, 7.0, "", 5.5, 8.0, 4], [6.0, 5.5, "", 3.8, 7.0, 3]],
	"cours": [[12.0, 9.0, "", 7.0, 10.0, 3], [9.0, 8.0, "", 6.0, 8.6, 3], [10.0, 7.0, "workshop", 4.5, 5.5, 2]],
	"port": [[20.0, 13.0, "hangar", 7.0, 9.0, 4], [14.0, 11.0, "hangar", 6.0, 8.0, 4], [9.0, 8.0, "", 6.0, 9.0, 2]],
	"dock": [[22.0, 14.0, "hangar", 7.0, 9.0, 5], [16.0, 12.0, "workshop", 6.0, 8.0, 3], [11.0, 9.0, "hangar", 5.5, 7.0, 3]],
	"biscuit": [[18.0, 12.0, "workshop", 5.5, 7.0, 4], [12.0, 9.0, "workshop", 5.0, 6.0, 3], [9.0, 8.0, "", 6.0, 8.6, 3]],
	"plage": [[11.0, 9.0, "", 6.5, 7.5, 3], [9.0, 8.0, "", 3.8, 7.0, 3]],
	"pralines": [[12.0, 10.0, "", 6.5, 7.5, 3], [10.0, 8.0, "", 6.5, 7.5, 3]],
}

var gen: CityGen
var zone: Dictionary
var net: StreetNet
var terrain: Terrain
var rng: RandomNumberGenerator
var _o := Vector2.ZERO
var _cols := 0
var _rows := 0
## Par case : distance au bord de la rue la plus proche, et cette rue (indice, segment).
var _dist := PackedFloat32Array()
var _street := PackedInt32Array()
var _seg := PackedInt32Array()
var _kind := PackedByteArray()
var _wall_cells := {}
var _squares: Array[PackedVector2Array] = []


func _init(g: CityGen) -> void:
	gen = g
	zone = g.zone
	net = g.net
	terrain = g.terrain
	rng = g.rng


func run() -> void:
	zone.lots = []
	zone.walls = []
	_survey()
	_villas()
	_yards()
	_inner()
	_close_fronts()
	_over_alleys()
	_furnish_courts()
	_wild()
	zone.urban = {"ox": _o.x, "oy": _o.y, "cols": _cols, "rows": _rows, "step": STEP, "kind": _kind}


# ———————————————————————— Repérage ————————————————————————

func _cell(p: Vector2) -> int:
	var i := floori((p.x - _o.x) / STEP)
	var j := floori((p.y - _o.y) / STEP)
	return -1 if i < 0 or j < 0 or i >= _cols or j >= _rows else j * _cols + i


func _survey() -> void:
	var b := gen._areas[0]
	for a in gen._areas:
		b = b.merge(a)
	_o = b.position
	_cols = ceili(b.size.x / STEP)
	_rows = ceili(b.size.y / STEP)
	var n := _cols * _rows
	_dist.resize(n)
	_dist.fill(INF)
	_street.resize(n)
	_street.fill(-1)
	_seg.resize(n)
	_kind.resize(n)
	_kind.fill(0)
	# Distance aux rues, de proche en proche : chaque case essaie les segments de ses voisines.
	var queue: Array[int] = []
	for si in net.streets.size():
		# Les routes de campagne et les chemins de terre n'entourent pas de ville.
		if _country(net.streets[si]):
			continue
		var pts: PackedVector2Array = net.streets[si].points
		for k in pts.size() - 1:
			var c := _cell(pts[k])
			if c >= 0:
				_offer(c, si, k, queue)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for nb in _around(c):
			_offer(nb, _street[c], _seg[c], queue)
			# Le segment voisin peut être plus proche quand on avance le long d'une courbe.
			for dk: int in [-2, 2]:
				var k := _seg[c] + dk
				if k >= 0 and k < (net.streets[_street[c]].points as PackedVector2Array).size() - 1:
					_offer(nb, _street[c], k, queue)
	# Ce que les rues entourent : tout ce qu'on n'atteint pas depuis le bord de la carte.
	var outside := PackedByteArray()
	outside.resize(n)
	var flood: Array[int] = []
	for i in _cols:
		for c: int in [i, (_rows - 1) * _cols + i]:
			if outside[c] == 0 and not _on_street(c):
				outside[c] = 1
				flood.append(c)
	for j in _rows:
		for c: int in [j * _cols, j * _cols + _cols - 1]:
			if outside[c] == 0 and not _on_street(c):
				outside[c] = 1
				flood.append(c)
	head = 0
	while head < flood.size():
		var c := flood[head]
		head += 1
		for nb in _around(c):
			if outside[nb] == 0 and not _on_street(nb):
				outside[nb] = 1
				flood.append(nb)
	for c in n:
		var p := _center(c)
		if _street[c] < 0 or terrain.is_wet(p) or not _in_town(p):
			continue
		if outside[c] == 0 or _dist[c] < (EDGE if _style(p) != "village" else 13.0) or (gen._style_name(net.streets[_street[c]], p) in ["port", "dock"] and _dist[c] < 110.0):
			_kind[c] = GROUND.get(_style(p), 1)


static func _country(st: Dictionary) -> bool:
	return st.kind == "track" or (st.rural and not st.build)


func _in_town(p: Vector2) -> bool:
	for a in gen._areas:
		if a.has_point(p):
			return true
	return false


func _offer(c: int, si: int, k: int, queue: Array[int]) -> void:
	var pts: PackedVector2Array = net.streets[si].points
	var p := _center(c)
	var d := Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1]).distance_to(p) - float(net.streets[si].half)
	if d < _dist[c] - 0.01:
		_dist[c] = d
		_street[c] = si
		_seg[c] = k
		queue.append(c)


func _center(c: int) -> Vector2:
	return _o + Vector2(c % _cols + 0.5, c / _cols + 0.5) * STEP


func _around(c: int) -> Array[int]:
	var out: Array[int] = []
	var i := c % _cols
	if i > 0:
		out.append(c - 1)
	if i < _cols - 1:
		out.append(c + 1)
	if c >= _cols:
		out.append(c - _cols)
	if c < _cols * (_rows - 1):
		out.append(c + _cols)
	return out


func _on_street(c: int) -> bool:
	return _dist[c] < 0.6


func urban(p: Vector2) -> bool:
	var c := _cell(p)
	return c >= 0 and _kind[c] > 0


## Style au point p : celui de la rue la plus proche (« villa », « cours »…), sinon du quartier.
func _style(p: Vector2) -> String:
	var c := _cell(p)
	if c < 0 or _street[c] < 0:
		return "panier"
	var st: Dictionary = net.streets[_street[c]]
	return "villa" if st.style == "villa" else gen._style_name(st, p)


func _lot_style(p: Vector2) -> String:
	var s := _style(p)
	return "pralines" if s == "villa" else s


# ———————————————————————— Outils ————————————————————————

func _pick(list: Array) -> Variant:
	var total := 0
	for e: Array in list:
		total += int(e[-1])
	var r := rng.randi() % total
	for e: Array in list:
		r -= int(e[-1])
		if r < 0:
			return e
	return list[0]


## Un terrain (parcelle, jardin) tient ici : au sec, hors des rues, libre, pas trop en pente.
func _free(poly: PackedVector2Array, drop := 3.5) -> bool:
	if not gen._in_areas(poly):
		return false
	var lo := INF
	var hi := -INF
	for i in poly.size():
		for p: Vector2 in [poly[i], (poly[i] + poly[(i + 1) % poly.size()]) / 2.0]:
			if gen._margin(p) < -0.02 or terrain.is_wet(p):
				return false
			var h := terrain.height(p)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo <= drop and not gen._overlaps(poly)


func _slope(poly: PackedVector2Array) -> float:
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, terrain.height(p))
		hi = maxf(hi, terrain.height(p))
	return hi - lo


func _lot(kind: String, poly: PackedVector2Array) -> void:
	var pts := []
	for p in poly:
		pts.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
	zone.lots.append({"kind": kind, "poly": pts})


var _open: Array = []


## Les places du village, avec un peu de marge.
func _plazas() -> Array:
	if _open.is_empty():
		_open.append(PackedVector2Array())
		for l: Dictionary in zone.get("landuse", []):
			var at := CityGen.point_of(l.poly[0])
			if l.kind == "plaza" and zone.districts.any(func(d): return d.get("inset", false) and Rect2(d.x, d.y, d.w, d.h).has_point(at)):
				_open.append_array(Geometry2D.offset_polygon(PackedVector2Array(l.poly.map(func(q): return CityGen.point_of(q))), 7.0))
	return _open


## Un morceau de clôture de a à b ; rien s'il y en a déjà un au même endroit (parcelles voisines).
func _wall(a: Vector2, b: Vector2, h: float, kind: String) -> void:
	if a.distance_to(b) < 0.5:
		return
	var mid := (a + b) / 2.0
	# Pas de clôture en travers ni au bord d'une place.
	for pl: PackedVector2Array in _plazas():
		if Geometry2D.is_point_in_polygon(mid, pl):
			return
	for x in range(-1, 2):
		for y in range(-1, 2):
			for w: Dictionary in _wall_cells.get(Vector2i(floori(mid.x / 6.0) + x, floori(mid.y / 6.0) + y), []):
				var wa := Vector2(w.ax, w.ay)
				var wb := Vector2(w.bx, w.by)
				if Geometry2D.get_closest_point_to_segment(mid, wa, wb).distance_to(mid) < 0.45 \
						and absf((b - a).normalized().dot((wb - wa).normalized())) > 0.95:
					return
	var d := {"ax": snappedf(a.x, 0.01), "ay": snappedf(a.y, 0.01), "bx": snappedf(b.x, 0.01), "by": snappedf(b.y, 0.01), "h": h, "kind": kind}
	zone.walls.append(d)
	var steps := maxi(1, ceili(a.distance_to(b) / 3.0))
	for k in steps:
		var q := a.lerp(b, (k + 0.5) / steps)
		var key := Vector2i(floori(q.x / 6.0), floori(q.y / 6.0))
		if not _wall_cells.has(key):
			_wall_cells[key] = []
		_wall_cells[key].append(d)


func _prop(type: String, p: Vector2, rot: float, extra := {}) -> void:
	var d := {"type": type, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "rot": snappedf(rot, 0.1), "generated": true, "court": true}
	d.merge(extra)
	zone.props.append(d)


## Repère d'une parcelle : u le long de la façade, v vers le fond (0 = contre la maison).
class Frame:
	var o: Vector2
	var u: Vector2
	var v: Vector2
	var rot: float

	func _init(origin: Vector2, back: Vector2) -> void:
		o = origin
		v = back
		u = Vector2(-back.y, back.x)
		rot = rad_to_deg(u.angle())

	func at(a: float, b: float) -> Vector2:
		return o + u * a + v * b

	func quad(u0: float, v0: float, u1: float, v1: float) -> PackedVector2Array:
		return PackedVector2Array([at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1)])


# ———————————————————————— Derrière chaque maison ————————————————————————

func _yards() -> void:
	for b: Dictionary in zone.buildings.duplicate():
		if b.get("generated", false) and not b.has("villa"):
			_yard(b)


## Le terrain derrière une maison (à l'opposé de sa porte) : le plus profond qui tienne.
func _yard(b: Dictionary) -> bool:
	var c := Vector2(b.cx, b.cy)
	var back := Vector2(0, -1).rotated(deg_to_rad(b.rot))
	var style := _lot_style(c)
	var def: Dictionary = LOTS.get(style, LOTS.panier)
	var f := Frame.new(c + back * (float(b.h) / 2.0), back)
	var half := float(b.w) / 2.0
	var want := rng.randf_range(def.depth[0], def.depth[1])
	for k: float in [1.0, 0.8, 0.6, 0.45, 0.3]:
		var depth := want * k
		if depth < 2.4:
			return false
		var poly := f.quad(-half + 0.1, 0.12, half - 0.1, depth)
		if not _free(poly):
			continue
		var use: String = _pick(def.uses)[0]
		if depth < 4.2 and use in ["annex", "pool", "veg"]:
			use = "patio"
		gen._take(f.quad(-half + 0.15, 0.15, half - 0.15, depth - 0.05))
		_use(use, f, half, depth, b, style)
		var h: float = def.h
		var wall: String = def.wall
		_wall(f.at(-half, 0.0), f.at(-half, depth), h, wall)
		_wall(f.at(half, 0.0), f.at(half, depth), h, wall)
		_wall(f.at(-half, depth), f.at(half, depth), h, wall)
		return true
	return false


func _use(use: String, f: Frame, half: float, depth: float, b: Dictionary, style: String) -> void:
	var inner := half - 0.35
	match use:
		"patio":
			_lot("tiles", f.quad(-half, 0.0, half, depth))
			if depth > 3.2 and inner > 1.6:
				_prop("garden_table", f.at(rng.randf_range(-inner + 1.2, inner - 1.2), depth * 0.5), f.rot,
					{"parasol": rng.randf() < 0.5, "color": ["#b8574f", "#4f8a7a", "#d6a84a", "#4f6f96", "#efe6d4"][rng.randi() % 5]})
			_pots(f, inner, depth)
			if depth > 5.0 and rng.randf() < 0.5:
				_tree(f.at(inner * (1.0 if rng.randf() < 0.5 else -1.0) * 0.6, depth - 1.4), "tree_olive", 0.6)
			elif rng.randf() < 0.5:
				_prop("laundry", f.at(0.0, depth - 0.8), f.rot, {"size": minf(inner * 2.0 - 0.6, 4.5)})
		"garden":
			var deck := minf(2.0, depth * 0.35)
			_lot("tiles", f.quad(-half, 0.0, half, deck))
			_lot("lawn", f.quad(-half, deck, half, depth))
			_garden(f, inner, deck, depth, style)
		"pool":
			var pl := minf(inner * 2.0 - 1.6, 8.0)
			var pw := minf(depth - 4.0, 4.0)
			# Parcelle étroite : un couloir de nage dans la longueur du jardin.
			if pl < 4.0 and pl >= 2.4 and depth > 7.5:
				pw = minf(depth - 4.0, 7.0)
			var rect := f.quad(-pl / 2.0, 2.2, pl / 2.0, 2.2 + pw)
			if minf(pl, pw) < 2.4 or maxf(pl, pw) < 3.5 or _slope(rect) > 0.45:
				_use("garden", f, half, depth, b, style)
				return
			_lot("tiles", f.quad(-half, 0.0, half, 3.2 + pw))
			_lot("lawn", f.quad(-half, 3.2 + pw, half, depth))
			_prop("pool", f.at(0.0, 2.2 + pw / 2.0), f.rot, {"w": snappedf(pl, 0.1), "h": snappedf(pw, 0.1)})
			_prop("lounger", f.at(-pl / 2.0 + 0.6, 1.1), f.rot, {"color": "#f2efe8"})
			_prop("lounger", f.at(-pl / 2.0 + 2.0, 1.1), f.rot, {"color": "#f2efe8"})
			if depth - 3.2 - pw > 1.6:
				_garden(f, inner, 3.2 + pw, depth, style)
		"annex":
			# Un bâtiment plus bas collé derrière la maison ; le reste en petite cour.
			var full := rng.randf() < 0.45
			var aw := half * 2.0 - 0.1 if full else half * rng.randf_range(0.95, 1.25)
			var ad := clampf(depth * rng.randf_range(0.5, 0.75), 3.2, 7.0)
			var side := 0.0 if full else (half - aw / 2.0 - 0.05) * (1.0 if rng.randf() < 0.5 else -1.0)
			var c := f.at(side, ad / 2.0 + 0.02)
			var h := rng.randf_range(3.6, maxf(4.0, float(b.height) - 2.6))
			var kind := "workshop" if style in ["biscuit", "port", "dock"] and rng.randf() < 0.6 else ""
			_house(c, aw, ad, float(b.rot), h, style, String(b.street), kind)
			gen._take(CityGen.obox_poly(c.x, c.y, aw, ad, b.rot, -0.1), true)
			_lot("concrete" if style in ["biscuit", "port", "dock"] else "tiles", f.quad(-half, 0.0, half, depth))
			if depth - ad > 1.8:
				_prop("pot", f.at(-side * 0.5, ad + 1.0), f.rot)
			if not full and inner > 1.8:
				_prop("pot", f.at(-signf(side) * (inner - 0.5), 1.0), f.rot)
		"veg":
			_lot("gravel", f.quad(-half, 0.0, half, 1.6))
			_lot("veg", f.quad(-half, 1.6, half, depth))
			var v := 2.4
			while v < depth - 0.8:
				_prop("veg_row", f.at(0.0, v), f.rot, {"size": snappedf(maxf(1.0, inner * 2.0 - 0.6), 0.1), "crop": rng.randi() % 4})
				v += 1.3
			if inner > 2.0:
				_prop("shed", f.at(inner - 1.1, 1.0), f.rot)
		"depot":
			_lot("concrete", f.quad(-half, 0.0, half, depth))
			for k in 1 + int(half * depth / 14.0):
				var p := f.at(rng.randf_range(-inner + 0.9, inner - 0.9), rng.randf_range(1.2, depth - 1.1))
				if gen._overlaps(CityGen.circle_poly(p, 0.05)) and not _spot(p, 1.1):
					continue
				_prop(["pallets", "drums", "pallets", "dumpster"][rng.randi() % 4], p, f.rot + 90.0 * (rng.randi() % 2),
					{"color": ["#4f8a7a", "#6e7f99", "#a83f3f"][rng.randi() % 3]})
		_:
			_lot("gravel", f.quad(-half, 0.0, half, depth))
			if depth > 5.0:
				_tree(f.at(0.0, depth * 0.6), "", 0.85)
			_pots(f, inner, depth)
			if inner > 2.5:
				_prop("vespa", f.at(inner - 1.0, 1.2), f.rot + 90.0, {"color": _paint()})


func _paint() -> String:
	return ["#b8574f", "#6f9a8a", "#e2d39a", "#4f6f96", "#efe6d4", "#2f3a4a"][rng.randi() % 6]


## Places prises par le mobilier posé dans cette parcelle (évite les objets l'un dans l'autre).
var _spots: Array[Vector3] = []


func _spot(p: Vector2, r: float) -> bool:
	for i in range(maxi(0, _spots.size() - 60), _spots.size()):
		var q := _spots[i]
		if Vector2(q.x, q.y).distance_to(p) < r + q.z:
			return false
	_spots.append(Vector3(p.x, p.y, r))
	return true


func _pots(f: Frame, inner: float, depth: float) -> void:
	for k in rng.randi_range(1, 3):
		var p := f.at((inner - 0.15) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(0.5, depth - 0.5))
		if _spot(p, 0.45):
			_prop("pot", p, rng.randf() * 360.0)


func _garden(f: Frame, inner: float, v0: float, depth: float, style: String) -> void:
	# Un massif le long du fond, un ou deux arbres, de quoi vivre dehors.
	var u := -inner + 0.7
	while u < inner - 0.4:
		if rng.randf() < 0.75:
			_prop("bush", f.at(u, depth - 0.75), 0.0, {"size": snappedf(rng.randf_range(0.5, 0.8), 0.01)}.merged(
				{"color": "#c4566a" if rng.randf() < 0.5 else "#f2efe8"} if rng.randf() < 0.4 else {}))
		u += rng.randf_range(1.2, 1.9)
	var room := depth - v0
	if room < 3.0:
		return
	var species: Array = [["tree_olive", 3], ["tree_plane", 2], ["tree_cypress", 1]] if style != "plage" else [["tree_pine", 2], ["tree_olive", 3], ["palm", 2]]
	var su := 1.0 if rng.randf() < 0.5 else -1.0
	var s: String = _pick(species)[0]
	_tree(f.at(su * inner * 0.55, v0 + room * 0.5), s, 0.8)
	var what := rng.randf()
	var q := f.at(-su * inner * 0.45, v0 + room * 0.45)
	if inner < 2.4:
		return
	if what < 0.35:
		_prop("laundry", q, f.rot, {"size": minf(inner, 3.6)})
	elif what < 0.6:
		_prop("garden_table", q, f.rot, {"parasol": true, "color": _paint()})
	elif what < 0.75:
		_prop("swing", q, f.rot)
	elif what < 0.9:
		_prop("shed", q, f.rot)


func _tree(p: Vector2, species: String, size: float) -> void:
	if species == "palm":
		_prop("palm", p, 0.0)
		return
	var extra := {"size": snappedf(size, 0.01)}
	if species != "":
		extra.species = species
	_prop("tree", p, 0.0, extra)


# ———————————————————————— Maisons du cœur des pâtés ————————————————————————

func _house(c: Vector2, w: float, d: float, rot: float, h: float, style: String, street: String, use := "") -> Dictionary:
	gen._add_house(c, w, d, rot, CityGen.STYLES.get(style, CityGen.STYLES.panier), {"id": street})
	var b: Dictionary = zone.buildings.back()
	b.height = snappedf(h, 0.1)
	b.inner = true
	if use != "":
		b.use = use
		b.color = CityGen.USE_COLORS[use][rng.randi() % CityGen.USE_COLORS[use].size()]
		b.roof = "shed" if use == "workshop" and w >= 9.0 else "gable"
		b.roof_color = ["#7d838c", "#8a8f92", "#6e7f86", "#9a7a66"][rng.randi() % 4]
	return b


func _inner() -> void:
	var spots: Array[Vector2] = []
	for c in _kind.size():
		if _kind[c] > 0 and _dist[c] > 1.0:
			spots.append(_center(c))
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t := spots[i]
		spots[i] = spots[j]
		spots[j] = t
	# D'abord les grands bâtiments, puis de plus petits dans ce qui reste.
	for pass_i in 3:
		for p in spots:
			if gen._point_taken(p):
				continue
			var style := _style(p)
			if style == "villa":
				style = "pralines"
			var list: Array = INNER.get(style, INNER.panier)
			var e: Array = _pick(list)
			var k: float = [1.0, 0.75, 0.55][pass_i]
			if style in ["plage", "pralines"] and pass_i == 2:
				continue
			var w: float = e[0] * k * rng.randf_range(0.88, 1.12)
			var d: float = e[1] * k * rng.randf_range(0.88, 1.12)
			if w < 3.6 or d < 3.4:
				continue
			var ci := _cell(p)
			var pts: PackedVector2Array = net.streets[_street[ci]].points
			var dir := (pts[_seg[ci] + 1] - pts[_seg[ci]]).normalized()
			var rot := rad_to_deg(dir.angle())
			if rng.randf() < 0.5:
				rot += 180.0
			var gap := 0.5 if style in ["panier", "cours"] else (1.6 if style in ["plage", "pralines"] else 0.9)
			if not gen._fits(CityGen.obox_poly(p.x, p.y, w, d, rot, gap)):
				continue
			var use := String(e[2])
			var h := rng.randf_range(e[3], e[4])
			var b := _house(p, w, d, rot, h, style, String(net.streets[_street[ci]].id), use)
			gen._take(CityGen.obox_poly(p.x, p.y, w, d, rot, 0.1))
			gen._take(CityGen.obox_poly(p.x, p.y, w, d, rot, -0.08), true)
			if style in ["plage", "pralines"] or (use == "" and rng.randf() < 0.5):
				_yard(b)


# ———————————————————————— Rues de villas ————————————————————————

## Une parcelle par villa : haie et portillon sur la rue, allée, maison en retrait, jardin, piscine.
func _villas() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if st.style != "villa":
			continue
		for side: float in [1.0, -1.0]:
			var s := gen._trim(index, st.a) + 0.5
			var end: float = st.length - gen._trim(index, st.b) - 0.5
			while s < end - 11.0:
				var w := rng.randf_range(14.0, 19.0)
				if end - s - w < 11.0:
					w = minf(end - s, 22.0)
				if _villa(index, st, side, s, w):
					s += w + 0.1
				elif _villa(index, st, side, s, w * 0.72):
					s += w * 0.72 + 0.1
				else:
					s += 1.5


func _villa(index: int, st: Dictionary, side: float, s: float, w: float) -> bool:
	var a := net.point_at(index, s)
	var b := net.point_at(index, s + w)
	var dir := (b - a).normalized()
	var n: Vector2 = StreetNet.left_of(dir) * side
	var mid := (a + b) / 2.0
	var bulge := maxf(0.0, (net.point_at(index, s + w / 2.0) - mid).dot(n))
	var f := Frame.new(mid + n * (CityGen.setback(st) + bulge + 0.1), n)
	var half := w / 2.0
	var depth := 0.0
	for d: float in [27.0, 23.0, 19.0, 16.0]:
		if _free(f.quad(-half, 0.05, half, d), 7.0):
			depth = d
			break
	if depth == 0.0:
		return false
	var hw := minf(w - 3.5, rng.randf_range(9.0, 12.5))
	var hd := rng.randf_range(7.5, 9.5)
	var front := rng.randf_range(3.5, 5.0)
	var su := 1.0 if rng.randf() < 0.5 else -1.0
	var hu := su * (half - hw / 2.0 - 1.2)
	var c := f.at(hu, front + hd / 2.0)
	var rot := rad_to_deg(atan2(n.x, -n.y))
	if not gen._fits(CityGen.obox_poly(c.x, c.y, hw, hd, rot)):
		return false
	var house := _house(c, hw, hd, rot, [3.9, 6.9, 6.9, 7.2][rng.randi() % 4], "pralines", String(st.id))
	house.villa = true
	house.erase("inner")
	house.roof = "hip" if rng.randf() < 0.75 else "gable"
	house.roof_color = CityGen.STYLES.panier.roof_colors[rng.randi() % 5]
	gen._take(CityGen.obox_poly(c.x, c.y, hw, hd, rot, -0.08), true)
	# Allée du portillon à la porte, terrasse derrière, pelouse partout ailleurs.
	_lot("tiles", f.quad(hu - 0.8, 0.0, hu + 0.8, front))
	_lot("tiles", f.quad(hu - hw / 2.0, front + hd, hu + hw / 2.0, front + hd + 2.6))
	# L'allée de la voiture, du côté libre.
	var gu := -su * (half - 1.9)
	_lot("gravel", f.quad(gu - 1.5, 0.0, gu + 1.5, front + hd))
	_lot("lawn", f.quad(-half, 0.0, half, depth))
	gen._take(f.quad(-half + 0.05, 0.05, half - 0.05, depth - 0.05))
	var kind := "hedge" if rng.randf() < 0.6 else "stone"
	var h := GARDEN_WALL
	# Clôture sur rue, ouverte au portillon et à l'allée de la voiture.
	var cuts := [[hu - 0.8, hu + 0.8], [gu - 1.5, gu + 1.5]]
	cuts.sort_custom(func(x, y): return x[0] < y[0])
	var u := -half
	for k: Array in cuts:
		_wall(f.at(u, 0.15), f.at(k[0], 0.15), h, kind)
		u = maxf(u, k[1])
	_wall(f.at(u, 0.15), f.at(half, 0.15), h, kind)
	_wall(f.at(-half, 0.15), f.at(-half, depth), h, kind)
	_wall(f.at(half, 0.15), f.at(half, depth), h, kind)
	_wall(f.at(-half, depth), f.at(half, depth), h, kind)
	# Jardin de derrière.
	var v0 := front + hd + 2.6
	var gf := Frame.new(f.at(0, 0), n)
	_prop("garden_table", f.at(hu, front + hd + 1.4), f.rot, {"parasol": true, "color": _paint()})
	var pw := 3.6
	var pl := minf(8.0, w - 5.0)
	if depth - v0 > pw + 2.0 and rng.randf() < 0.6 and _slope(f.quad(-pl / 2.0, v0 + 0.8, pl / 2.0, v0 + 0.8 + pw)) < 0.5:
		_lot_first("tiles", f.quad(-pl / 2.0 - 1.0, v0, pl / 2.0 + 1.0, v0 + pw + 1.6))
		_prop("pool", f.at(0.0, v0 + 0.8 + pw / 2.0), f.rot, {"w": snappedf(pl, 0.1), "h": pw})
		_prop("lounger", f.at(-pl / 2.0 + 0.4, v0 + pw + 1.7), f.rot, {"color": "#f2efe8"})
		v0 += pw + 1.8
	if depth - v0 > 2.0:
		_garden(gf, half - 0.4, v0, depth, "pralines")
	# Arbres et fleurs devant.
	_tree(f.at(gu * 0.45, front * 0.5 + 0.6), ["tree_olive", "tree_cypress", "tree_pine"][rng.randi() % 3], 0.75)
	for k in 3:
		_prop("bush", f.at(hu + (k - 1) * hw * 0.36 + 0.9, front - 0.7), 0.0, {"size": 0.55, "color": "#c4566a" if k % 2 else "#f2efe8"})
	return true


## Sol prioritaire sur ceux déjà posés (la plage de la piscine sur la pelouse).
func _lot_first(kind: String, poly: PackedVector2Array) -> void:
	_lot(kind, poly)
	zone.lots.push_front(zone.lots.pop_back())


# ———————————————————————— Trous de façade ————————————————————————

## Le long de chaque rue, là où aucune maison ne borde le trottoir : un mur, une haie, une
## palissade. De temps en temps un passage reste ouvert vers la cour.
func _close_fronts() -> void:
	_squares.clear()
	for l: Dictionary in zone.get("landuse", []):
		if l.kind in OPEN_GROUND:
			_squares.append(PackedVector2Array(Array(l.poly).map(func(q): return CityGen.point_of(q))))
	# On vient chercher un vélo ou une trottinette depuis la rue.
	for r: Dictionary in zone.get("rentals", []):
		if r.has("x"):
			_squares.append(CityGen.circle_poly(Vector2(r.x, r.y), 6.0))
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if st.kind == "stairs" or _country(st):
			continue
		var back := CityGen.setback(st) + 0.25
		for side: float in [1.0, -1.0]:
			var s := 0.5
			var end: float = st.length - 0.5
			var from := INF
			while s <= end + 0.5:
				var p := net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * back
				var open := s <= end and urban(p) and not gen._point_taken(p) and not terrain.is_wet(p) and gen._margin(p) > 0.05
				# Rien derrière (la mer, un quai) : on laisse la vue.
				if open:
					var deep := net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * (back + 9.0)
					open = not terrain.is_wet(deep) and not _on_square(index, s, side, back)
				if open and from == INF:
					from = s
				elif not open and from != INF:
					_front(index, st, side, back, from, s - 0.5)
					from = INF
				s += 0.5


## Une place, un quai ou une cour dessinés dans les données bordent le trottoir : on y entre à pied,
## rien ne les ferme.
func _on_square(index: int, s: float, side: float, back: float) -> bool:
	var out := StreetNet.left_of(net.dir_at(index, s)) * side
	for deep: float in [0.3, 3.0, 6.0]:
		var p := net.point_at(index, s) + out * (back + deep)
		for sq: PackedVector2Array in _squares:
			if Geometry2D.is_point_in_polygon(p, sq):
				return true
	return false


func _front(index: int, st: Dictionary, side: float, back: float, s0: float, s1: float) -> void:
	if s1 - s0 < 0.4 or (s1 - s0 > 2.4 and s1 - s0 < 7.0 and rng.randf() < 0.3):
		return
	var style := _style(net.point_at(index, (s0 + s1) / 2.0) + StreetNet.left_of(net.dir_at(index, (s0 + s1) / 2.0)) * side * back)
	var kind := "wall"
	var h := GARDEN_WALL
	if style == "village":
		kind = "stone"
	elif style in ["plage", "pralines", "villa"]:
		kind = "hedge" if style != "plage" else "stone"
	elif style in ["biscuit", "port", "dock"] and s1 - s0 > 6.0:
		kind = "fence"
	var at := func(s: float) -> Vector2:
		return net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * back
	# Jusqu'au mur de la maison voisine : pas de jour entre les deux.
	var e0 := s0 - 0.3
	var e1 := s1 + 0.3
	while e0 > maxf(0.0, s0 - 1.2) and not gen._inside_taken(at.call(e0)):
		e0 -= 0.1
	while e1 < minf(st.length, s1 + 1.2) and not gen._inside_taken(at.call(e1)):
		e1 += 0.1
	var n := maxi(1, ceili((e1 - e0) / 4.0))
	for k in n:
		_wall(at.call(lerpf(e0, e1, float(k) / n)), at.call(lerpf(e0, e1, float(k + 1) / n)), h, kind)


# ———————————————————————— Ruelles ————————————————————————

## Linge et guirlandes tendus d'une façade à l'autre au-dessus des ruelles.
func _over_alleys() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if StreetNet.is_road(st) or st.kind in ["track", "rail", "circuit"]:
			continue
		var s := gen._trim(index, st.a) + 3.0
		while s < float(st.length) - gen._trim(index, st.b) - 2.0:
			var c := net.point_at(index, s)
			var dir := net.dir_at(index, s)
			var out := StreetNet.left_of(dir)
			var reach := float(st.half) + 1.1
			if gen._inside_taken(c + out * reach) and gen._inside_taken(c - out * reach):
				_prop("overhead", c, rad_to_deg(out.angle()), {"size": snappedf(reach * 2.0 - 0.9, 0.1), "what": "garland" if rng.randf() < 0.4 else "laundry"})
			# Pots de fleurs au pied des façades.
			for sd: float in [1.0, -1.0]:
				var q := c + dir * 2.0 + out * sd * (float(st.half) - 0.15)
				if rng.randf() < 0.55 and st.kind != "stairs" and float(st.half) > 1.6:
					_prop("pot", q, rng.randf() * 360.0, {"size": 0.8})
			s += rng.randf_range(6.0, 10.0)


# ———————————————————————— Cours et alentours ————————————————————————

## Ce qui reste libre dans la ville se meuble selon la place : arbre et bancs, linge, scooters, pots.
func _furnish_courts() -> void:
	for c in _kind.size():
		if _kind[c] == 0 or _dist[c] < 3.6 or rng.randf() > 0.5:
			continue
		var p := _center(c) + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
		var style := _style(p)
		if gen._point_taken(p) or terrain.is_wet(p):
			continue
		var rot := 90.0 * (rng.randi() % 4)
		if not gen._overlaps(CityGen.circle_poly(p, 3.4)):
			if style in ["port", "dock"] and rng.randf() < 0.8:
				_prop(["pallets", "drums", "crates", "pallets"][rng.randi() % 4], p, rot, {"color": "#9c7a5a"})
				gen._take(CityGen.circle_poly(p, 2.6))
				continue
			# Une placette : un arbre dans son carré de terre, deux bancs.
			_lot("lawn", CityGen.obox_poly(p.x, p.y, 3.4, 3.4, rot))
			_tree(p, "", 0.95)
			gen._take(CityGen.circle_poly(p, 3.0))
		elif not gen._overlaps(CityGen.circle_poly(p, 1.7)):
			var r := rng.randf()
			if r < 0.35:
				_tree(p, "tree_olive" if style != "biscuit" else "tree_plane", 0.7)
			elif r < 0.5:
				_prop("laundry", p, rot, {"size": 2.8})
			elif r < 0.68:
				_prop("vespa", p, rot, {"color": _paint()})
			elif r < 0.8:
				_prop("dumpster" if style in ["biscuit", "port", "dock"] else "garden_table", p, rot, {"color": "#4f8a7a", "parasol": false})
			else:
				_prop("pallets" if style in ["biscuit", "port", "dock"] else "bush", p, rot, {} if style in ["biscuit", "port", "dock"] else {"size": 0.9})
			gen._take(CityGen.circle_poly(p, 1.6))
		elif not gen._overlaps(CityGen.circle_poly(p, 0.6)) and rng.randf() < 0.5:
			_prop("pot", p, rot)
			gen._take(CityGen.circle_poly(p, 0.9))


## Hors de la ville : garrigue et pinède (arbres, buissons, rochers).
func _wild() -> void:
	for c in _kind.size():
		if _kind[c] != 0 or rng.randf() > 0.085:
			continue
		var p := _center(c) + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		if terrain.height(p) < 0.0 or gen._overlaps(CityGen.circle_poly(p, 1.2)) or gen._margin(p) < 1.5:
			continue
		var inside := false
		for a in gen._areas:
			inside = inside or a.grow(-1.0).has_point(p)
		if not inside:
			continue
		var r := rng.randf()
		if r < 0.42:
			_tree(p, "tree_pine", snappedf(rng.randf_range(0.8, 1.15), 0.01))
		elif r < 0.55:
			_tree(p, "tree_olive", 0.9)
		elif r < 0.62:
			_tree(p, "tree_cypress", 0.95)
		elif r < 0.85:
			_prop("bush", p, 0.0, {"size": snappedf(rng.randf_range(0.6, 1.2), 0.01)})
		else:
			_prop("rock", p, rng.randf() * 360.0, {"size": snappedf(rng.randf_range(0.6, 1.5), 0.01)})
		gen._take(CityGen.circle_poly(p, 1.0))
