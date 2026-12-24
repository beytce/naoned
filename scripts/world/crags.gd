class_name Crags
extends RefCounted
## Les falaises des calanques (étape 41) : le long des plateaux du relief (« mesas ») et des côtes abruptes, des rochers
## empilés du pied au bord, et une limite que ni un promeneur ni une voiture ne franchit, sauf là où passe un chemin.
## Logique seule, à la génération : tout finit dans zone.props et zone.limits.

## Un rocher tous les tant de mètres, et par tranche de tant de mètres de haut (modèles de 4,6 × 3 m).
const EVERY := 3.9
const TALL := 2.7
## Falaise : à partir de cette hauteur.
const DROP := 1.5
## Un chemin passe : ni rocher, ni limite à moins de tant de mètres de son bord.
const PATH := 1.1

var zone: Dictionary
var net: StreetNet
var terrain: Terrain
var rng := RandomNumberGenerator.new()


## Les bouches de grotte : ni rocher ni limite devant.
var mouths: Array[Vector2] = []
## Les plongeoirs : aucun rocher ne dépasse de leur dalle.
var leaps: Array[Vector2] = []


func _init(g: CityGen) -> void:
	zone = g.zone
	net = g.net
	terrain = g.terrain
	rng.seed = 4141
	for it: Dictionary in zone.get("interiors", []):
		if it.get("facade", "") == "cave":
			mouths.append(Vector2(float(it.x) + float(it.w) / 2.0, float(it.y) + float(it.h)))
	for q: Dictionary in zone.props:
		if q.type == "piece" and String(q.model).begins_with("cv_leap"):
			leaps.append(Vector2(q.x, q.y) + Vector2.from_angle(deg_to_rad(90.0 + float(q.get("rot", 0.0)))) * 0.9)


## Une paroi laissée nue (voie d'escalade, corde des plongeurs) : [x, y, rayon].
func _bare(p: Vector2) -> bool:
	return zone.get("relief", {}).get("bare", []).any(func(b: Array) -> bool: return p.distance_to(Vector2(b[0], b[1])) < float(b[2]))


func _by_mouth(p: Vector2, wide: float) -> bool:
	return mouths.any(func(m: Vector2) -> bool: return absf(p.x - m.x) < wide and p.y > m.y - 2.6 and p.y < m.y + 5.0)


func run() -> void:
	var mesas: Array = zone.get("relief", {}).get("mesas", [])
	if mesas.is_empty():
		return
	for m: Dictionary in mesas:
		_rim(Terrain.mesa_poly(m, terrain.waters), float(m.get("edge", 3.0)))
	var home := Rect2()
	for d: Dictionary in zone.districts:
		if d.get("style", "") == "calanques":
			home = Rect2(d.x, d.y, d.w, d.h)
	for w: Dictionary in terrain.waters:
		_coast(w.poly, home)


## Le bord d'un plateau : du bord vers le vide, le sol descend de sa hauteur au pied.
func _rim(poly: PackedVector2Array, edge: float) -> void:
	for at: Array in _walk(poly, true):
		var p: Vector2 = at[0]
		var n: Vector2 = at[1]
		var top := terrain.height(p - n * 0.4)
		var foot := top
		var reach := 0.0
		for k in 8:
			var d := edge * (k + 1) / 7.0 + 0.3
			var h := terrain.height(p + n * d)
			if h > foot - 0.05 and k > 3:
				break
			foot = minf(foot, h)
			reach = d
		if top - foot < DROP:
			continue
		var line := p + n * 0.2
		if not _by_mouth(line, 1.6) and net.clearance(line) > PATH and net.clearance(p + n * edge * 0.6) > PATH:
			_bar(line, n)
		if n.y > -0.45:
			_pile(p, n, foot, top, reach)


## Une côte où la terre tombe droit dans l'eau.
func _coast(poly: PackedVector2Array, home: Rect2) -> void:
	for at: Array in _walk(poly, false):
		var p: Vector2 = at[0]
		var n: Vector2 = at[1]
		if not home.grow(-4.0).has_point(p):
			continue
		var top := terrain.height(p - n * 1.6)
		if top < DROP + 0.4:
			continue
		if net.clearance(p - n * 0.8) > -0.4:
			_bar(p - n * 0.9, n)
		if n.y > -0.45:
			_pile(p - n * 0.7, n, -0.9, top, 1.6)


## Le contour, point par point : [place, normale vers le vide].
func _walk(poly: PackedVector2Array, outward: bool) -> Array:
	var out := []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var len := a.distance_to(b)
		var dir := (b - a) / maxf(0.01, len)
		var n := Vector2(dir.y, -dir.x)
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + n * 0.4, poly) == outward:
			n = -n
		var count := maxi(1, roundi(len / EVERY))
		for k in count:
			out.append([a.lerp(b, (k + 0.5) / count), n, len / count])
	return out


func _bar(p: Vector2, n: Vector2) -> void:
	var side := n.orthogonal() * (EVERY * 0.5 + 0.35)
	zone.limits.append([[p.x - side.x, p.y - side.y], [p.x + side.x, p.y + side.y]])


## Les rochers, du pied au bord ; chacun est posé là où le sol a la bonne hauteur.
func _pile(p: Vector2, n: Vector2, foot: float, top: float, reach: float) -> void:
	var rise := top - foot
	var rows := maxi(1, roundi(rise / TALL))
	var step := rise / rows
	for k in rows:
		var want := foot + step * k + 0.15
		var d := reach
		while d > 0.0 and terrain.height(p + n * d) < want:
			d -= 0.2
		var q := p + n * (d + 0.1) + n.orthogonal() * rng.randf_range(-0.45, 0.45)
		if _by_mouth(q, 4.6) and q.y > mouths[0].y - 2.6 or net.clearance(q) < PATH + 0.4 or terrain.height(q) > top - 0.9 and rows > 1:
			continue
		if _bare(q):
			continue
		if want + step > top - 1.2 and leaps.any(func(l: Vector2) -> bool: return l.distance_to(q) < 3.7):
			continue
		zone.props.append({"type": "piece", "model": "cv_crag_%d" % rng.randi_range(0, 3), "crag": true,
			"x": snappedf(q.x, 0.01), "y": snappedf(q.y, 0.01), "r": 0.0,
			"rot": snappedf(rad_to_deg(n.angle()) - 90.0 + rng.randf_range(-7.0, 7.0), 0.1),
			"stretch": [snappedf(rng.randf_range(0.94, 1.12), 0.01), snappedf((step + 0.35) / 3.0 * rng.randf_range(0.96, 1.08), 0.01), 0.9]})
