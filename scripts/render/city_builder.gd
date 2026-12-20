class_name CityBuilder
extends RefCounted
## Affichage des quartiers dessinés en courbes (format 2) : le sol en relief (jardins, rochers,
## places, sable), les rues qui suivent leurs courbes (chaussée, trottoirs, bordures, pointillés,
## ruelles pavées, escaliers), les murs de quai et les rochers du rivage.
## Tout s'ajoute au maillage du quartier (un seul maillage : fluide sur téléphone).

const C := preload("res://scripts/render/palette.gd")
const P := MeshKit.PATTERN
const CURB := ZoneWorld.CURB
## Fond de la maquette sous la mer et sur les bords.
const BOTTOM := -3.6
const LIMESTONE := Color("#ecdcc8")
const ALLEY := Color("#f1dfcf")
const YARD := Color("#d9d3e3")
const QUAY_FLOOR := Color("#ece0d2")
const SEABED := Color("#9fb7c4")
const ROCKS := [Color("#d8cbbb"), Color("#cbbfb3"), Color("#e2d6c6"), Color("#bfb6b0")]

var kit: MeshKit
var world: ZoneWorld
var net: StreetNet
var terrain: Terrain
var _landuse: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(w: ZoneWorld) -> void:
	world = w
	net = w.net
	terrain = w.terrain
	_rng.seed = 7
	for l: Dictionary in w.zone.get("landuse", []):
		var poly := PackedVector2Array()
		for p in l.poly:
			poly.append(Vector2(p[0], p[1]))
		_landuse.append({"poly": poly, "kind": String(l.kind)})


# ———————————————————————— Le sol ————————————————————————

## Ce qui recouvre le sol en p (hauteur du terrain nu hv) : [hauteur affichée, couleur, motif].
func _surface(p: Vector2, hv: float) -> Array:
	if hv < Terrain.WET:
		return [hv, C.SAND_WET.lerp(SEABED, clampf((Terrain.WET - hv) / 1.6, 0.0, 1.0)), P.plain]
	var road := net.nearest(p, Callable(StreetNet, "is_road"))
	var rd := INF
	var half := 0.0
	if not road.is_empty():
		rd = road.d
		half = net.streets[road.street].half
	# Sous la chaussée : le sol passe dessous (la chaussée est dessinée à part).
	if rd < half - 0.05:
		return [hv - 0.25, C.ASPHALT, P.asphalt]
	var y := hv + CURB
	for l in _landuse:
		if Geometry2D.is_point_in_polygon(p, l.poly):
			match l.kind:
				"plaza": return [y, C.PLAZA, P.cobble]
				"sand": return [y, C.SAND, P.plain]
				"yard": return [y, YARD, P.paving]
				_: return [y, QUAY_FLOOR, P.stone]
	if rd < half + StreetNet.SIDEWALK + 0.8:
		return [y, C.SIDEWALK, P.paving]
	var lane := net.nearest(p)
	if not lane.is_empty() and lane.d < float(net.streets[lane.street].half) + 0.7:
		return [y, ALLEY, P.cobble]
	if terrain.slope(p).length() > 0.55:
		return [y, LIMESTONE, P.stone]
	# Jardins : plus secs en montant (garrigue).
	return [y, C.GRASS.lerp(Color("#c8d68c"), clampf(hv / 6.0, 0.0, 1.0) * 0.7), P.grass]


## Le sol d'un quartier : une grille de triangles qui suit le relief, et les flancs de la maquette
## là où le quartier ne touche pas un autre quartier.
func ground(r: Rect2, near: Dictionary) -> void:
	var o := terrain.origin
	var st := Terrain.STEP
	var i0 := maxi(0, roundi((r.position.x - o.x) / st))
	var i1 := mini(terrain.cols - 1, roundi((r.end.x - o.x) / st))
	var j0 := maxi(0, roundi((r.position.y - o.y) / st))
	var j1 := mini(terrain.rows - 1, roundi((r.end.y - o.y) / st))
	var nx := i1 - i0 + 1
	var ny := j1 - j0 + 1
	var ys := PackedFloat32Array()
	var cols := PackedColorArray()
	var pats := PackedInt32Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var s := _surface(o + Vector2(i, j) * st, terrain.at(i, j))
			ys.append(s[0])
			cols.append(s[1])
			pats.append(s[2])
	var vy := func(i: int, j: int) -> float:
		return ys[clampi(j, 0, ny - 1) * nx + clampi(i, 0, nx - 1)]
	var normals := PackedVector3Array()
	for j in ny:
		for i in nx:
			var dx: float = vy.call(i + 1, j) - vy.call(i - 1, j)
			var dz: float = vy.call(i, j + 1) - vy.call(i, j - 1)
			normals.append(Vector3(-dx, 2.0 * st, -dz).normalized())
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var colors := PackedColorArray()
	var tpat := PackedFloat32Array()
	for j in ny - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			for tri in [[a, b, d], [a, d, c]]:
				var pa: int = pats[tri[0]]
				var pb: int = pats[tri[1]]
				var pc: int = pats[tri[2]]
				# Un seul motif par triangle (le plus fréquent) : pas de motif « entre deux ».
				var tp := pa if (pa == pb or pa == pc) else (pb if pb == pc else pa)
				for k: int in tri:
					var gi := i0 + k % nx
					var gj := j0 + k / nx
					verts.append(Vector3(o.x + gi * st, ys[k], o.y + gj * st))
					nrm.append(normals[k])
					colors.append(cols[k])
					tpat.append(tp)
	kit.add_triangles(verts, nrm, colors, tpat)
	# Flancs de la maquette (bleu sous la mer, bord du plateau ailleurs).
	for side in ["n", "s", "e", "w"]:
		if near.get(side, false):
			continue
		var line: Array[Vector2i] = []
		match side:
			"n": for i in nx: line.append(Vector2i(i, 0))
			"s": for i in nx: line.append(Vector2i(i, ny - 1))
			"w": for j in ny: line.append(Vector2i(0, j))
			"e": for j in ny: line.append(Vector2i(nx - 1, j))
		var out: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0), "e": Vector3(1, 0, 0)}[side]
		for k in line.size() - 1:
			var ka := line[k].y * nx + line[k].x
			var kb := line[k + 1].y * nx + line[k + 1].x
			var pa := Vector2(o.x + (i0 + line[k].x) * st, o.y + (j0 + line[k].y) * st)
			var pb := Vector2(o.x + (i0 + line[k + 1].x) * st, o.y + (j0 + line[k + 1].y) * st)
			var wet := ys[ka] < Terrain.WATER or ys[kb] < Terrain.WATER
			var ta := maxf(ys[ka], Terrain.WATER) if wet else ys[ka]
			var tb := maxf(ys[kb], Terrain.WATER) if wet else ys[kb]
			_quad(Vector3(pa.x, ta, pa.y), Vector3(pb.x, tb, pb.y), Vector3(pb.x, BOTTOM, pb.y), Vector3(pa.x, BOTTOM, pa.y),
				out, C.WATER_DEEP if wet else C.BOARD_EDGE, P.plain)


## Quadrilatère (a, b, c, d dans l'ordre du tour), tourné vers n.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color, pat: int) -> void:
	var verts := PackedVector3Array([a, b, c, a, c, d])
	# Godot montre la face dont les sommets tournent dans le sens des aiguilles d'une montre.
	if (b - a).cross(c - a).dot(n) > 0.0:
		verts = PackedVector3Array([a, c, b, a, d, c])
	var nrm := PackedVector3Array()
	var colors := PackedColorArray()
	var pats := PackedFloat32Array()
	for k in 6:
		nrm.append(n)
		colors.append(color)
		pats.append(pat)
	kit.add_triangles(verts, nrm, colors, pats)


# ———————————————————————— Les rues ————————————————————————

## Carrefours : un disque de chaussée qui suit la pente (il cache les raccords entre rues).
func junctions(r: Rect2) -> void:
	for id in net.nodes:
		var c: Vector2 = net.nodes[id]
		if not r.has_point(c):
			continue
		var radius := 0.0
		var count := 0
		for item in net.at_node.get(id, []):
			var st: Dictionary = net.streets[item[0]] if item is Array else net.streets[item]
			if StreetNet.is_road(st):
				radius = maxf(radius, float(st.half))
				count += 1
		if count < 2:
			continue
		radius += 0.3
		var verts := PackedVector3Array()
		var nrm := PackedVector3Array()
		var colors := PackedColorArray()
		var seg := 20
		var hc := terrain.height(c) + 0.02
		for k in seg:
			var a := c + Vector2.from_angle(TAU * k / seg) * radius
			var b := c + Vector2.from_angle(TAU * (k + 1) / seg) * radius
			# Sens des aiguilles d'une montre vu du dessus : face visible.
			verts.append_array([Vector3(c.x, hc, c.y), Vector3(a.x, terrain.height(a) + 0.02, a.y), Vector3(b.x, terrain.height(b) + 0.02, b.y)])
			for m in 3:
				nrm.append(Vector3.UP)
				colors.append(C.ASPHALT)
		var pats := PackedFloat32Array()
		pats.resize(verts.size())
		pats.fill(P.asphalt)
		kit.add_triangles(verts, nrm, colors, pats)


## Les rues dont le milieu est dans r.
func streets(r: Rect2) -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var pts: PackedVector2Array = st.points
		if pts.size() < 2 or not r.has_point(pts[pts.size() / 2]):
			continue
		var half := float(st.half)
		var road := StreetNet.is_road(st)
		var own: String = st.id
		var other := func(s: Dictionary) -> bool:
			return StreetNet.is_road(s) and s.id != own
		var lefts: Array[Vector2] = []
		for k in pts.size():
			var dir := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
			lefts.append(StreetNet.left_of(dir))
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var la := lefts[k]
			var lb := lefts[k + 1]
			var ha := terrain.height(a)
			var hb := terrain.height(b)
			var n := (Vector3(b.x - a.x, hb - ha, b.y - a.y)).cross(Vector3(la.x, 0, la.y)).normalized()
			if n.y < 0:
				n = -n
			if not road:
				var lift := CURB + 0.03
				var stairs: bool = st.kind == "stairs"
				_quad(Vector3(a.x + la.x * half, ha + lift, a.y + la.y * half), Vector3(b.x + lb.x * half, hb + lift, b.y + lb.y * half),
					Vector3(b.x - lb.x * half, hb + lift, b.y - lb.y * half), Vector3(a.x - la.x * half, ha + lift, a.y - la.y * half),
					n, C.STONE if stairs else ALLEY, P.steps if stairs else P.cobble)
				continue
			_quad(Vector3(a.x + la.x * half, ha, a.y + la.y * half), Vector3(b.x + lb.x * half, hb, b.y + lb.y * half),
				Vector3(b.x - lb.x * half, hb, b.y - lb.y * half), Vector3(a.x - la.x * half, ha, a.y - la.y * half),
				n, C.ASPHALT, P.asphalt)
			# Trottoirs et bordures, sauf là où passe une autre rue (carrefours) ou dans l'eau.
			for side: float in [1.0, -1.0]:
				var ia := a + la * side * half
				var ib := b + lb * side * half
				var oa := a + la * side * (half + StreetNet.SIDEWALK)
				var ob := b + lb * side * (half + StreetNet.SIDEWALK)
				var mid := (ia + ob) / 2.0
				if terrain.is_wet(mid) or terrain.is_wet(oa) or terrain.is_wet(ob):
					continue
				var hit := net.nearest(mid, other)
				if not hit.is_empty() and hit.d < float(net.streets[hit.street].half) + 0.2:
					continue
				var top := CURB + 0.01
				_quad(Vector3(ia.x, ha + top, ia.y), Vector3(ib.x, hb + top, ib.y), Vector3(ob.x, hb + top, ob.y), Vector3(oa.x, ha + top, oa.y),
					n, C.SIDEWALK, P.paving)
				var face := Vector3(-la.x * side, 0, -la.y * side)
				_quad(Vector3(ia.x, ha + top, ia.y), Vector3(ib.x, hb + top, ib.y), Vector3(ib.x, hb - 0.3, ib.y), Vector3(ia.x, ha - 0.3, ia.y),
					face, C.CURB_SIDE, P.plain)
		# Pointillés au milieu, sauf aux abords des carrefours.
		if road and half >= 2.8:
			var s := 5.0
			while s < float(st.length) - 6.0:
				var p := net.point_at(index, s + 0.75)
				var d := net.dir_at(index, s + 0.75)
				kit.box(p.x, terrain.height(p) + 0.005, p.y, 1.5, 0.02, 0.18, C.MARKING, 0.0, -d.angle())
				s += 3.0


# ———————————————————————— Le rivage ————————————————————————

## Murs de quai (pierre, bornes d'amarrage) et rochers le long de l'eau, dans r.
func shores(r: Rect2) -> void:
	for w in terrain.waters:
		var poly: PackedVector2Array = w.poly
		for e in poly.size():
			var kind: String = w.kinds[e]
			if kind == "beach":
				continue
			var a := poly[e]
			var b := poly[(e + 1) % poly.size()]
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var dir := (b - a) / len
			var into := StreetNet.left_of(dir)
			if not Geometry2D.is_point_in_polygon((a + b) / 2.0 + into * 0.5, poly):
				into = -into
			var steps := maxi(1, ceili(len / 2.0))
			for k in steps:
				var t0 := k * len / steps
				var t1 := (k + 1) * len / steps
				var p := a + dir * (t0 + t1) / 2.0
				if not r.has_point(p):
					continue
				var land := terrain.height(p - into * 1.2)
				if land < Terrain.WET:
					continue
				if kind == "quay":
					var top := land + CURB
					var c := p + into * 0.15
					_kit_stone(c, t1 - t0 + 0.05, top, -dir.angle())
					if k % 4 == 1:
						var q := p - into * 0.45
						kit.cylinder(q.x, top, q.y, 0.13, 0.17, 0.5, C.METAL, 8)
						kit.sphere(q.x, top + 0.5, q.y, 0.13, C.METAL, 1, 8)
				else:
					for n in 2:
						var rp := a + dir * (t0 + _rng.randf() * (t1 - t0)) + into * _rng.randf_range(0.2, 2.2)
						var rr := _rng.randf_range(0.45, 1.05)
						kit.pattern = P.stone
						kit.sphere(rp.x, maxf(terrain.height(rp), Terrain.FLOOR) + rr * 0.25, rp.y, rr, ROCKS[_rng.randi() % ROCKS.size()], 0.7, 7)
						kit.pattern = P.plain


func _kit_stone(c: Vector2, length: float, top: float, ry: float) -> void:
	kit.pattern = P.stone
	kit.box(c.x, Terrain.FLOOR - 0.3, c.y, length, top - (Terrain.FLOOR - 0.3), 0.6, C.QUAY_WALL, 0.0, ry)
	kit.pattern = P.plain
	kit.box(c.x, top, c.y, length, 0.08, 0.75, C.STONE, 0.0, ry)
