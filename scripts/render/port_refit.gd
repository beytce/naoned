class_name PortRefit
extends RefCounted
## Le port de commerce en jouet (étape 36, réglages dans data/port_look.gd) : sol peint, hangars en planches
## peintes, marques des conteneurs, verdure. Appelé par WorldBuilder et PortKit ; affichage seulement.

const D := preload("res://data/port_look.gd")
const P := MeshKit.PATTERN
const CURB := 0.15
## Hauteurs (m) de la peinture au sol : zones, puis marques et lignes par-dessus.
const PAINT_Y := 0.012
const MARK_Y := 0.022
## Murs des hangars : ce qui reste debout quand on est dedans, et le muret côté caméra.
const WALL_LOW := 3.3
const STUB := 0.5


## Une couleur des données, en teinte de jouet.
static func tone(c: Variant) -> Color:
	var color: Color = c if c is Color else Color(String(c))
	return Color(String(D.TONES.get("#" + color.to_html(false), "#" + color.to_html(false))))


# ———————————————————————— Sol ————————————————————————

## Disque ou rectangle aux coins ronds, à plat.
static func _patch(kit: MeshKit, c: Vector2, half: Vector2, r: float, y: float, color: Color) -> void:
	r = minf(r, minf(half.x, half.y))
	var rim := PackedVector2Array()
	var steps := 5 if r < minf(half.x, half.y) - 0.01 else 9
	for q in 4:
		var corner: Vector2 = Vector2(half.x - r, half.y - r) * [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][q]
		for k in steps + 1:
			rim.append(c + corner + Vector2.from_angle(PI / 2.0 * (q + float(k) / steps)) * r)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	for k in rim.size():
		var a := rim[k]
		var b := rim[(k + 1) % rim.size()]
		v.append_array([Vector3(c.x, y, c.y), Vector3(a.x, y, a.y), Vector3(b.x, y, b.y)])
		n.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
		col.append_array([color, color, color])
	kit.add_triangles(v, n, col)


## Marque des conteneurs couchée au sol, lisible depuis la caméra.
static func _mark(kit: MeshKit, k: int, c: Vector2, size: float, y: float, color: Color) -> void:
	PlantKit.place_xf(kit, "cargo_mark_%d" % k, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled_local(Vector3(size, size, 0.1)), Vector3(c.x, y, c.y)), 1.0, {"paint": color})


## Tout ce qui habille le port dans le carreau r.
static func dress(kit: MeshKit, r: Rect2, light: Callable) -> void:
	var y := CURB + PAINT_Y
	kit.pattern = P.dock
	for p: Array in D.PADS:
		var c := Vector2(p[0] + p[2] / 2.0, p[1] + p[3] / 2.0)
		if r.has_point(c):
			var half := Vector2(p[2], p[3]) / 2.0
			_patch(kit, c, half, p[5], y - 0.004, D.CREAM)
			_patch(kit, c, half - Vector2(0.16, 0.16), p[5] - 0.16, y, Color(String(p[4])))
	for w: Array in D.WALKS:
		var c := Vector2(w[0], w[1])
		if r.has_point(c):
			var half := Vector2(w[3], w[2]) / 2.0 if w[4] else Vector2(w[2], w[3]) / 2.0
			_patch(kit, c, half, 0.5, y - 0.001, Color("#7fc99a"))
			var n := roundi(float(w[2]) / 2.4)
			for k in n:
				var o := -float(w[2]) / 2.0 + (k + 0.5) * float(w[2]) / n
				_patch(kit, c + (Vector2(0, o) if w[4] else Vector2(o, 0)), Vector2(0.14, 0.42) if not w[4] else Vector2(0.42, 0.14), 0.13, CURB + MARK_Y, D.CREAM)
	for d: Array in D.DISCS:
		var c := Vector2(d[0], d[1])
		if r.has_point(c):
			var big: float = d[2]
			_patch(kit, c, Vector2(big, big), big, y - 0.004, D.CREAM)
			_patch(kit, c, Vector2(big, big) * 0.93, big, y, Color(String(d[3])))
			_mark(kit, d[4], c, big * 0.86, CURB + MARK_Y, D.CREAM)
	kit.pattern = P.inlay
	for b: Array in D.BANDS:
		# Coupées en morceaux : chaque carreau dessine les siens.
		var n := maxi(1, roundi(float(b[2]) / 8.0))
		for k in n:
			var c := Vector2(float(b[0]) - float(b[2]) / 2.0 + (k + 0.5) * float(b[2]) / n, b[1])
			if r.has_point(c):
				_patch(kit, c, Vector2(float(b[2]) / n, b[3]) / 2.0, 0.0, y - 0.002, D.SETTS)
	kit.pattern = P.plain
	for t: Array in D.THINGS:
		if r.has_point(Vector2(t[1], t[2])):
			var paint := {} if t[5] == "" else {"paint": Color(String(t[5]))}
			PlantKit.place(kit, t[0], Vector3(t[1], CURB, t[2]), deg_to_rad(float(t[3])), Vector3.ONE * float(t[4]), 1.0, paint)
	for s: Array in D.STRINGS:
		if r.has_point(Vector2(s[0], s[1])):
			Refit._string(kit, Vector3(s[0], s[2], s[1]), Vector3(s[3], s[5], s[4]), light, false)
	for q: Array in D.POLES:
		if r.has_point(Vector2(q[0], q[1])):
			kit.cylinder(q[0], CURB, q[1], 0.07, 0.1, float(q[2]) - CURB, Color("#a5653a"), 8)
			kit.sphere(q[0], q[2], q[1], 0.13, D.CREAM, 1.0, 8)


## Herbes hautes et buissons fleuris au pied des clôtures.
static func wild(kit: MeshKit, r: Rect2) -> void:
	for h: Array in D.HEDGES:
		var n := roundi((float(h[1]) - float(h[0])) / 1.15)
		for k in n:
			var seed_k := absi(hash(Vector2i(roundi(float(h[0])) + k, roundi(float(h[2]) * 10.0))))
			var q := Vector2(float(h[0]) + (k + 0.5) * (float(h[1]) - float(h[0])) / n, float(h[2]) + float(seed_k % 7 - 3) * 0.05)
			if not r.has_point(q) or seed_k % 6 == 0:
				continue
			var kind: String = ["tallgrass", "tallgrass", "bush_flower", "flowers", "bush", "tallgrass", "flowers"][seed_k / 7 % 7]
			var all := PlantKit.variants(kind)
			var size := {"tallgrass": 0.8, "bush_flower": 0.62, "bush": 0.6, "flowers": 1.0}[kind] as float
			PlantKit.place(kit, all[seed_k / 50 % all.size()], Vector3(q.x, CURB - 0.02, q.y),
				# (Les herbes hautes n'ont qu'une face, tournée vers la caméra.)
				float(seed_k % 60) * (0.1 if kind != "tallgrass" else 0.01) - (0.3 if kind == "tallgrass" else 0.0), Vector3.ONE * size * (0.85 + 0.05 * (seed_k % 6)))


# ———————————————————————— Conteneurs ————————————————————————

## Marques peintes d'un conteneur (at : au sol, sous lui) : au flanc sud, et sur le toit s'il est en haut de la pile.
static func cargo_marks(kit: MeshKit, at: Vector3, ry: float, color: Color, seed_k: int, on_top: bool) -> void:
	var h := absi(hash("caisse%d" % seed_k))
	var ink := {"paint": Color("#ecd9b4") if color.s > 0.3 else Color("#d9694c")}
	# Toujours à l'endroit pour la caméra, même si les portes du conteneur sont de l'autre côté.
	var turn := Basis(Vector3.UP, ry if cos(ry) > -0.01 else ry + PI)
	var k := h % 6
	if h % 5 < 3:
		PlantKit.place_xf(kit, "cargo_mark_%d" % k, Transform3D(turn.scaled_local(Vector3(1.05, 1.05, 1.0)), at + turn * Vector3(0, 1.3, 1.185)), 1.0, ink)
	if on_top:
		PlantKit.place_xf(kit, "cargo_mark_%d" % ((k + h / 9) % 6), Transform3D(turn * Basis(Vector3.RIGHT, -PI / 2.0).scaled_local(Vector3(1.15, 1.15, 1.0)), at + turn * Vector3(0, 2.555, 0)), 1.0, ink)


# ———————————————————————— Hangars ————————————————————————

## Dessine le hangar d. low : maillage du décor, toujours là (sol, bas des murs) ; high : ce qui s'efface
## quand on entre (façade, haut des murs, toit). light(position, sorte) : lampes.
static func hangar(low: MeshKit, high: MeshKit, d: Dictionary, light: Callable) -> void:
	var look: Dictionary = D.HANGARS[d.id]
	var wall := Color(String(look.wall))
	var wall2 := Color(String(look.wall2))
	var x0: float = d.x
	var z0: float = d.y
	var w: float = d.w
	var h: float = d.h
	var cx := x0 + w / 2.0
	var cz := z0 + h / 2.0
	var top: float = d.height
	var t := ZoneWorld.WALL
	var fz := z0 + h
	var door_x: float = x0 + w * float(d.door.at)
	var dw: float = float(d.door.width) / 2.0
	var terra := Color("#c98a6a")
	# Sol : plancher ou terre cuite, allée claire bordée de couleur, de la porte au fond.
	# (Il reste plein quand le hangar devient transparent : on marche dessus.)
	var house := low.house
	low.house = 0
	low.pattern = P[look.floor_pattern]
	low.box(cx, 0.0, cz, w, CURB + 0.006, h, Color(String(look.floor)))
	low.pattern = P.dock
	_patch(low, Vector2(door_x, cz + 0.6), Vector2(dw - 0.1, h / 2.0 - 1.7), 1.2, CURB + 0.014, Color(String(look.edge)))
	_patch(low, Vector2(door_x, cz + 0.6), Vector2(dw - 0.32, h / 2.0 - 1.92), 1.0, CURB + 0.018, Color(String(look.aisle)))
	_mark(low, 2 if look.emblem == "hook" else 0, Vector2(door_x, cz + 1.0), 1.9, CURB + 0.024, Color(String(look.edge)))
	low.pattern = P.plain
	low.house = house
	# Murs du fond et des côtés : muret de brique, planches peintes, main courante crème ; au-dessus, ce qui s'efface.
	var skin := func(kit: MeshKit, along_x: bool, c: Vector2, length: float, y0: float, y1: float, a: Color, b: Color) -> void:
		var n := maxi(1, roundi(length / 0.62))
		for k in n:
			var o := -length / 2.0 + (k + 0.5) * length / n
			kit.shape(MeshKit.rounded_box(length / n - 0.015, y1 - y0, t + 0.04, 0.045, 1), Vector3(c.x + (o if along_x else 0.0), (y0 + y1) / 2.0, c.y + (0.0 if along_x else o)),
				a if k % 2 else b, Vector3(0, 0.0 if along_x else PI / 2.0, 0))
	var inside := Color(String(look.inside))
	for side: Array in [[true, Vector2(cx, z0 + t / 2.0), w], [false, Vector2(x0 + t / 2.0, cz), h - t * 2.0], [false, Vector2(x0 + w - t / 2.0, cz), h - t * 2.0]]:
		var along_x: bool = side[0]
		var c: Vector2 = side[1]
		var length: float = side[2]
		low.pattern = P.brick
		low.box(c.x, 0.0, c.y, length if along_x else t + 0.14, 1.0, t + 0.14 if along_x else length, Color("#cf7a58"))
		low.pattern = P.plain
		low.box(c.x, 1.0, c.y, length if along_x else t + 0.24, 0.12, t + 0.24 if along_x else length, D.CREAM, 0.04)
		skin.call(low, along_x, c, length, 1.12, WALL_LOW, wall, wall2)
		low.box(c.x, WALL_LOW, c.y, length + 0.1 if along_x else t + 0.2, 0.16, t + 0.2 if along_x else length + 0.1, D.CREAM, 0.05)
		skin.call(high, along_x, c, length, WALL_LOW + 0.16, top, wall, wall2)
		# Poteaux crème, dehors et dedans.
		var bays := maxi(2, roundi(length / 5.0))
		for k in bays + 1:
			var o := (-0.5 + float(k) / bays) * (length - 0.2)
			var q := c + (Vector2(o, 0) if along_x else Vector2(0, o))
			low.box(q.x, 0.0, q.y, 0.42, WALL_LOW + 0.2, 0.62 if along_x else 0.42, D.CREAM, 0.06)
			high.box(q.x, WALL_LOW + 0.1, q.y, 0.4, top - WALL_LOW - 0.1, 0.56 if along_x else 0.4, D.CREAM, 0.05)
	# Doublage clair des murs, vu de l'intérieur.
	low.box(cx, 1.12, z0 + t + 0.03, w - t * 2.0, WALL_LOW - 1.2, 0.06, inside)
	_inside(low, d, look, light)
	# Côté caméra : un muret, percé de la porte.
	for s: float in [-1.0, 1.0]:
		var a := door_x + s * dw
		var b := x0 if s < 0.0 else x0 + w
		low.pattern = P.brick
		low.box((a + b) / 2.0, 0.0, fz - t / 2.0, absf(b - a), STUB, t + 0.1, Color("#cf7a58"))
		low.pattern = P.plain
		low.box((a + b) / 2.0, STUB, fz - t / 2.0, absf(b - a), 0.1, t + 0.2, D.CREAM, 0.04)
		low.box(a + s * 0.12, 0.0, fz - t / 2.0, 0.5, STUB + 0.14, t + 0.34, Color(String(look.door)), 0.05)
	_front(high, d, look, terra, skin, light)
	_roof(high, d, look)


## Ce qui est accroché aux murs, dedans : lampes d'atelier, ardoise, horloge, filets, bouées.
static func _inside(low: MeshKit, d: Dictionary, look: Dictionary, light: Callable) -> void:
	var t := ZoneWorld.WALL
	var x0: float = d.x
	var z := float(d.y) + t + 0.08
	var w: float = d.w
	var y := CURB
	var a: bool = look.emblem == "hook"
	var mid: float = x0 + w / 2.0
	# Médaillon à la lettre du hangar, au fond de l'allée : la marque peinte et son cadre.
	low.shape(MeshKit.cylinder_arrays(1.05, 1.05, 0.1, 24), Vector3(mid, 2.15, z + 0.04), D.CREAM, Vector3(PI / 2.0, 0, 0))
	low.shape(MeshKit.cylinder_arrays(0.92, 0.92, 0.12, 24), Vector3(mid, 2.15, z + 0.05), Color(String(look.edge)), Vector3(PI / 2.0, 0, 0))
	PlantKit.place_xf(low, "cargo_mark_%d" % (2 if a else 0), Transform3D(Basis.IDENTITY.scaled(Vector3(0.95, 0.95, 1.0)), Vector3(mid, 2.15, z + 0.12)), 1.0, {"paint": D.CREAM})
	var things := [["w_clock_0", -2.4, 0.0], ["w_board_0", 3.2, 0.0], ["w_hooks_0", -4.6, 0.0], ["w_net_0", 5.6, 0.0], ["w_ring_0", -6.4, 0.0], ["w_slate_0", 7.8, 0.0]]
	for i: Array in things:
		var x: float = mid + float(i[1])
		if absf(x - mid) < w / 2.0 - 1.4:
			PlantKit.place(low, i[0], Vector3(x, y, z), 0.0)
	var shade := {"paint": Color(String(look.door))}
	for k in 4:
		var x := x0 + w * (k + 0.5) / 4.0
		PlantKit.place(low, "dock_lamp_0", Vector3(x, 3.0, z), 0.0, Vector3.ONE * 1.15, 1.0, shade)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var q := Vector3(x0 + (t + 0.05 if s < 0.0 else w - t - 0.05), 3.0, float(d.y) + float(d.h) * (0.45 + 0.35 * k))
			PlantKit.place(low, "dock_lamp_0", q, -s * PI / 2.0, Vector3.ONE * 1.15, 1.0, shade)
	# Trois lumières seulement, larges et chaudes : l'allée, puis chaque côté.
	var zc := float(d.y) + float(d.h) / 2.0
	light.call(Vector3(mid, 4.4, zc), "hangar")
	for s: float in [-1.0, 1.0]:
		light.call(Vector3(mid + s * w * 0.32, 4.4, zc - 1.0), "hangar")


## Façade sur le quai : muret, planches, hublots, montants de la grande porte, store, bandeau, objet géant.
static func _front(kit: MeshKit, d: Dictionary, look: Dictionary, terra: Color, skin: Callable, light: Callable) -> void:
	var t := ZoneWorld.WALL
	var x0: float = d.x
	var w: float = d.w
	var fz: float = float(d.y) + float(d.h)
	var top: float = d.height
	var door_x: float = x0 + w * float(d.door.at)
	var dw: float = float(d.door.width) / 2.0
	var door := Color(String(look.door))
	var z := fz - t / 2.0
	var door_h := 5.0
	for s: float in [-1.0, 1.0]:
		var a := door_x + s * dw
		var b := x0 if s < 0.0 else x0 + w
		var mid := (a + b) / 2.0
		var long := absf(b - a)
		# Soubassement en gros blocs de terre cuite.
		var n := maxi(1, roundi(long / 0.95))
		for row in 2:
			for k in n:
				kit.shape(MeshKit.rounded_box(long / n - 0.03, 0.48, t + 0.16, 0.06, 1), Vector3(minf(a, b) + (k + 0.5) * long / n, 0.36 + row * 0.5, z),
					terra.lightened(0.06 * ((k * 3 + row * 2) % 3)))
		kit.box(mid, 1.1, z, long, 0.14, t + 0.3, D.CREAM, 0.04)
		skin.call(kit, true, Vector2(mid, z), long, 1.24, top, Color(String(look.wall)), Color(String(look.wall2)))
		# Poteaux d'angle et de porte, hublot au milieu du panneau que la porte ouverte ne couvre pas.
		for x: float in [b - s * 0.24, a + s * 0.24]:
			kit.box(x, 0.1, z, 0.5, top - 0.1, t + 0.3, D.CREAM, 0.07)
			kit.box(x, 0.1, z, 0.66, 0.5, t + 0.44, D.CREAM, 0.07)
		var free := (a + s * (dw + 0.3) + b - s * 0.5) / 2.0
		if absf(b - a) > dw + 2.0:
			for part: Array in [[0.86, 0.1, D.CREAM], [0.68, 0.14, Color("#8fd0d8")]]:
				kit.shape(MeshKit.cylinder_arrays(part[0], part[0], part[1], 24), Vector3(free, 2.75, fz + 0.06), part[2], Vector3(PI / 2.0, 0, 0))
			kit.box(free, 2.75 - 0.68, fz + 0.13, 0.09, 1.36, 0.06, D.CREAM)
			kit.box(free, 2.75 - 0.045, fz + 0.13, 1.36, 0.09, 0.06, D.CREAM)
		PlantKit.place(kit, "dock_lamp_0", Vector3(b - s * 0.24, 3.9, fz + 0.12), 0.0, Vector3.ONE * 1.3, 1.0, {"paint": door})
		light.call(Vector3(b - s * 0.24, 3.4, fz + 1.3), "lamp")
	# Linteau, rail des portes, store rayé festonné.
	kit.box(door_x, CURB + door_h, z, dw * 2.0, top - door_h - CURB, t, Color(String(look.wall)))
	kit.box(door_x, CURB + door_h - 0.04, fz + 0.16, dw * 4.0 + 0.6, 0.26, 0.36, D.CREAM, 0.06)
	var stripes := roundi(dw * 4.0 / 0.8)
	for k in stripes:
		var x := door_x + (-0.5 + (k + 0.5) / stripes) * dw * 4.0
		var c: Color = door if k % 2 else D.CREAM
		kit.shape(MeshKit.rounded_box(dw * 4.0 / stripes, 0.08, 1.35, 0.0, 1), Vector3(x, CURB + door_h + 0.42, fz + 0.72), c, Vector3(0.42, 0, 0))
		kit.shape(MeshKit.cylinder_arrays(dw * 2.0 / stripes, dw * 2.0 / stripes, 0.07, 12), Vector3(x, CURB + door_h + 0.12, fz + 1.33), c, Vector3(PI / 2.0, 0, 0))
	# Bandeau de l'enseigne (le nom est une étiquette posée par WorldBuilder) et corniche.
	kit.box(door_x, top - 1.5, fz + 0.08, dw * 3.0, 1.05, 0.3, door, 0.12)
	kit.box(x0 + w / 2.0, top - 0.12, float(d.y) + float(d.h) / 2.0, w + 0.5, 0.3, float(d.h) + 0.5, D.CREAM, 0.08)
	# L'objet géant, sur le bord du toit : on sait de loin quel hangar c'est.
	kit.box(door_x, top + 0.1, fz + 0.05, 2.2, 0.34, 0.7, D.CREAM, 0.08)
	if look.emblem == "hook":
		PlantKit.place(kit, "emblem_hook_0", Vector3(door_x, top + 0.4, fz + 0.05), 0.0, Vector3.ONE * 2.6, 1.0, {"paint": Color("#e2553f")})
	else:
		PlantKit.place(kit, "barrel_0", Vector3(door_x, top + 0.4, fz + 0.05), 0.0, Vector3.ONE * 2.4)


## Toit : le hangar A a deux grandes pentes en panneaux de deux tons, le B une voûte ; faîtière crème, verrières.
static func _roof(kit: MeshKit, d: Dictionary, look: Dictionary) -> void:
	var w: float = float(d.w) + 0.9
	var cx: float = float(d.x) + float(d.w) / 2.0
	var cz: float = float(d.y) + float(d.h) / 2.0
	var half: float = float(d.h) / 2.0 + 0.5
	var y0: float = float(d.height) + 0.12
	var rise := 3.0
	# Profil : (distance au faîte, hauteur), du faîte vers l'égout.
	var prof: Array[Vector2] = [Vector2(0, rise), Vector2(half, 0)]
	if look.emblem == "barrel":
		prof = []
		for k in 6:
			var a := PI / 2.0 * k / 5.0
			prof.append(Vector2(half * sin(a), rise * (0.12 + 0.88 * cos(a)) if k < 5 else 0.0))
	var n := roundi(w / 2.0)
	var tris := []
	for s: float in [-1.0, 1.0]:
		for i in prof.size() - 1:
			var p := prof[i]
			var q := prof[i + 1]
			var run := p.distance_to(q)
			var tilt := atan2(p.y - q.y, q.x - p.x)
			for k in n:
				var x := cx + (-0.5 + (k + 0.5) / n) * w
				var mid := Vector3(x, y0 + (p.y + q.y) / 2.0, cz + s * (p.x + q.x) / 2.0)
				kit.shape(MeshKit.rounded_box(w / n - 0.02, 0.2, run + 0.12, 0.06, 1), mid, Color(String(look.roof if k % 2 else look.roof2)), Vector3(s * tilt, 0, 0))
				# Grosse nervure ronde à chaque joint.
				if k > 0:
					kit.shape(MeshKit.rounded_box(0.2, 0.2, run + 0.14, 0.08, 1), mid + Vector3(-w / n / 2.0, 0.1, 0), Color(String(look.roof)).darkened(0.08), Vector3(s * tilt, 0, 0))
			for e: float in [-1.0, 1.0]:
				var ex := e * (float(d.w) / 2.0 - 0.05)
				tris.append([Vector3(ex, 0, s * p.x), Vector3(ex, 0, s * q.x), Vector3(ex, q.y, s * q.x)])
				tris.append([Vector3(ex, 0, s * p.x), Vector3(ex, q.y, s * q.x), Vector3(ex, p.y, s * p.x)])
	kit.shape(MeshKit._flat_triangles(tris.filter(func(tri): return (tri[1] - tri[0]).cross(tri[2] - tri[0]).length() > 0.001), Vector3(0, 0.5, 0)), Vector3(cx, y0, cz), Color(String(look.wall)))
	kit.shape(MeshKit.cylinder_arrays(0.26, 0.26, w + 0.1, 12), Vector3(cx, y0 + rise + 0.14, cz), D.CREAM, Vector3(0, 0, PI / 2.0))
	# Verrières sur la pente sud, bouches d'aération sur le faîte.
	var g := prof[0] if prof.size() == 2 else prof[2]
	var v := prof[1] if prof.size() == 2 else prof[3]
	var slope := atan2(g.y - v.y, v.x - g.x)
	var at := g.lerp(v, 0.5)
	for k in 3:
		var x := cx + (k - 1) * w * 0.3
		for part: Array in [[2.3, 0.3, 2.1, D.CREAM], [1.9, 0.36, 1.7, Color("#9fdbe0")]]:
			kit.shape(MeshKit.rounded_box(part[0], part[1], part[2], 0.06, 1), Vector3(x, y0 + at.y + 0.1, cz + at.x), part[3], Vector3(slope, 0, 0))
	for k in 2:
		PlantKit.place(kit, "vent_0", Vector3(cx + (k - 0.5) * w * 0.55, y0 + rise + 0.1, cz), 0.0, Vector3.ONE * 1.3)
	if look.emblem == "barrel":
		PlantKit.place(kit, "wind_sock_0", Vector3(cx + w * 0.4, y0 + rise * 0.9, cz), 0.0, Vector3.ONE * 0.8)
