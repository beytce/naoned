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
const LIMESTONE := Color("#d6ccbb")
const ALLEY := Color("#cfc3b0")
const YARD := Color("#bdb7ad")
const QUAY_FLOOR := Color("#cbc1b1")
const SEABED := Color("#5f7d84")
const ROCKS := [Color("#a9a094"), Color("#9a9286"), Color("#b4ab9e"), Color("#8f8a82")]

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
		_landuse.append({"poly": poly, "kind": String(l.kind), "color": l.get("color", "")})
	_build_corners()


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
	if rd < half - 0.05 or _in_corner(p, 0.05):
		return [hv - 0.25, C.ASPHALT, P.asphalt]
	var y := hv + CURB
	for l in _landuse:
		if Geometry2D.is_point_in_polygon(p, l.poly):
			match l.kind:
				"plaza": return [y, C.PLAZA, P.cobble]
				"sand": return [y, C.SAND, P.plain]
				"yard": return [y, YARD, P.paving]
				"grass": return [y, C.GRASS, P.grass]
				"boardwalk": return [y, C.WOOD, P.wood]
				"court": return [y, Color(l.color) if l.color != "" else C.COURT, P.plain]
				_: return [y, QUAY_FLOOR, P.stone]
	if rd < half + StreetNet.SIDEWALK + 0.8:
		return [y, C.SIDEWALK, P.paving]
	var lane := net.nearest(p)
	if not lane.is_empty() and lane.d < float(net.streets[lane.street].half) + 0.7:
		return [y, ALLEY, P.cobble]
	if terrain.slope(p).length() > 0.55:
		return [y, LIMESTONE, P.stone]
	# Jardins : plus secs en montant (garrigue).
	return [y, C.GRASS.lerp(Color("#a3a36e"), clampf(hv / 6.0, 0.0, 1.0) * 0.7), P.grass]


## Où faire pousser l'herbe dans r : [position 3D, sorte] avec sorte = "garden" (jardins, pelouses)
## ou "dry" (talus de pierre, herbe sèche). Jamais sur une rue, un mur ou dans une boutique.
func grass_spots(r: Rect2, step := 1.05) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(r.position)
	var y := r.position.y + step * 0.5
	while y < r.end.y:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			var p := Vector2(x + rng.randf_range(-0.5, 0.5), y + rng.randf_range(-0.5, 0.5))
			x += step
			var hv := terrain.height(p)
			if hv < Terrain.WET + 0.3:
				continue
			var s := _surface(p, hv)
			var kind := ""
			if s[2] == P.grass:
				kind = "garden"
			elif s[1] == LIMESTONE and rng.randf() < 0.35:
				kind = "dry"
			if kind == "" or world.blocked(p, 0.35) or world.interior_at(p) != null:
				continue
			out.append([Vector3(p.x, s[0], p.y), kind])
		y += step
	return out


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

## Rayon de la bordure arrondie au coin de deux rues.
const CORNER_R := 3.4

## Coins des carrefours : {node, fan: PackedVector2Array (centre, bout de bordure, arc…, bout de
## bordure), arc: PackedVector2Array, o: Vector2 (centre de l'arc), r, box: Rect2}.
var _corners: Array[Dictionary] = []
## Où s'arrête le trottoir droit d'une rue avant l'arc : "indice|bout|côté" → mètres depuis le bout.
var _trims := {}


## Pour chaque carrefour : les rues rangées par angle, et entre deux rues voisines, une bordure en
## arc de cercle tangente aux deux bords de chaussée (comme un vrai coin de trottoir).
func _build_corners() -> void:
	for id in net.nodes:
		var c: Vector2 = net.nodes[id]
		var arms: Array[Dictionary] = []
		for index: int in net.at_node.get(id, []):
			var st: Dictionary = net.streets[index]
			if not StreetNet.is_road(st):
				continue
			var at_a: bool = st.a == id
			var s := minf(4.0, float(st.length) / 2.0)
			var p := net.point_at(index, s if at_a else float(st.length) - s)
			var d := (p - c).normalized()
			arms.append({"index": index, "end": "a" if at_a else "b", "d": d, "half": float(st.half), "ang": d.angle()})
		if arms.size() < 2:
			continue
		arms.sort_custom(func(x, y): return x.ang < y.ang)
		for k in arms.size():
			var ai: Dictionary = arms[k]
			var aj: Dictionary = arms[(k + 1) % arms.size()]
			var gap := wrapf(float(aj.ang) - float(ai.ang), 0.0, TAU)
			var di: Vector2 = ai.d
			var dj: Vector2 = aj.d
			# Normales tournées vers l'intérieur de l'angle.
			var ni := Vector2(-di.y, di.x)
			var nj := Vector2(dj.y, -dj.x)
			var ei := c + ni * float(ai.half)
			var ej := c + nj * float(aj.half)
			var fan := PackedVector2Array([c])
			var arc := PackedVector2Array()
			var o := Vector2.ZERO
			var r := CORNER_R
			if gap > deg_to_rad(20.0) and gap < deg_to_rad(155.0):
				for attempt in 3:
					var oi := c + ni * (float(ai.half) + r)
					var oj := c + nj * (float(aj.half) + r)
					var hit = Geometry2D.line_intersects_line(oi, di, oj, dj)
					if hit == null:
						break
					o = hit
					var ti := o - ni * r
					var tj := o - nj * r
					if (ti - c).dot(di) < 9.0 and (tj - c).dot(dj) < 9.0 and (ti - c).dot(di) > 0.0 and (tj - c).dot(dj) > 0.0:
						var a0 := (ti - o).angle()
						var a1 := (tj - o).angle()
						var span := angle_difference(a0, a1)
						var steps := maxi(3, ceili(absf(span) / 0.2))
						for m in steps + 1:
							arc.append(o + Vector2.from_angle(a0 + span * m / steps) * r)
						break
					r *= 0.55
			if arc.is_empty():
				fan.append(ei)
				fan.append(ej)
			else:
				fan.append_array(arc)
				_trims["%d|%s|%d" % [ai.index, ai.end, _side_of(ai, ni)]] = (arc[0] - c).dot(di)
				_trims["%d|%s|%d" % [aj.index, aj.end, _side_of(aj, nj)]] = (arc[arc.size() - 1] - c).dot(dj)
			var box := Rect2(c, Vector2.ZERO)
			for q in fan:
				box = box.expand(q)
			_corners.append({"node": id, "fan": fan, "arc": arc, "o": o, "r": r, "box": box})


## Côté (1 : à gauche du sens de la rue, -1 : à droite) d'une normale n au bout d'une rue.
func _side_of(arm: Dictionary, n: Vector2) -> int:
	var d: Vector2 = arm.d if arm.end == "a" else -(arm.d as Vector2)
	return 1 if n.dot(StreetNet.left_of(d)) > 0.0 else -1


func _in_corner(p: Vector2, grow: float) -> bool:
	for k in _corners:
		if not (k.box as Rect2).grow(grow).has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p, k.fan):
			return true
	return false


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, pat: int) -> void:
	var verts := PackedVector3Array([a, b, c])
	if (b - a).cross(c - a).dot(Vector3.UP) > 0.0:
		verts = PackedVector3Array([a, c, b])
	var nrm := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	kit.add_triangles(verts, nrm, PackedColorArray([color, color, color]), PackedFloat32Array([pat, pat, pat]))


## Carrefours dont le centre est dans r : la chaussée remplit les coins jusqu'à la bordure arrondie,
## et le trottoir suit l'arc (bordure comprise).
func junctions(r: Rect2) -> void:
	for k in _corners:
		var c: Vector2 = net.nodes[k.node]
		if not r.has_point(c):
			continue
		var fan: PackedVector2Array = k.fan
		var h := func(p: Vector2) -> float:
			return terrain.height(p) + 0.02
		for m in range(1, fan.size() - 1):
			_tri(Vector3(fan[0].x, h.call(fan[0]), fan[0].y), Vector3(fan[m].x, h.call(fan[m]), fan[m].y),
				Vector3(fan[m + 1].x, h.call(fan[m + 1]), fan[m + 1].y), C.ASPHALT, P.asphalt)
		var arc: PackedVector2Array = k.arc
		if arc.is_empty():
			continue
		var o: Vector2 = k.o
		var inner := maxf(0.2, float(k.r) - StreetNet.SIDEWALK)
		var top := CURB + 0.01
		for m in arc.size() - 1:
			var a := arc[m]
			var b := arc[m + 1]
			var ia := o + (a - o).normalized() * inner
			var ib := o + (b - o).normalized() * inner
			if terrain.is_wet(a) or terrain.is_wet(ia):
				continue
			var ha := terrain.height(a)
			var hb := terrain.height(b)
			_quad(Vector3(a.x, ha + top, a.y), Vector3(b.x, hb + top, b.y), Vector3(ib.x, terrain.height(ib) + top, ib.y),
				Vector3(ia.x, terrain.height(ia) + top, ia.y), Vector3.UP, C.SIDEWALK, P.paving)
			var mid := (a + b) / 2.0
			var face := Vector3(mid.x - o.x, 0, mid.y - o.y).normalized()
			_quad(Vector3(a.x, ha + top, a.y), Vector3(b.x, hb + top, b.y), Vector3(b.x, hb - 0.3, b.y), Vector3(a.x, ha - 0.3, a.y),
				face, C.CURB_SIDE, P.plain)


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
		var cum: PackedFloat32Array = st.cum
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
				var cut_a: float = _trims.get("%d|a|%d" % [index, int(side)], -1.0)
				var cut_b: float = _trims.get("%d|b|%d" % [index, int(side)], -1.0)
				if cut_a >= 0.0 or cut_b >= 0.0:
					# Coin arrondi : le trottoir droit s'arrête où commence l'arc.
					if (cut_a >= 0.0 and cum[k] < cut_a - 0.05) or (cut_b >= 0.0 and cum[k + 1] > float(st.length) - cut_b + 0.05):
						continue
				var hit := net.nearest(mid, other)
				if not hit.is_empty() and hit.d < float(net.streets[hit.street].half) + 0.2 \
						and not (cut_a >= 0.0 and cum[k] < float(st.length) / 2.0) and not (cut_b >= 0.0 and cum[k] >= float(st.length) / 2.0):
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
