class_name Refit
extends RefCounted
## Quartiers refaits (étape 33, data/refit.gd) : sol pavé, maisons repatinées, toits en vraies tuiles canal,
## plantes grimpantes, jarres, stores, enseignes, linge et guirlandes. Affichage seulement.

const D := preload("res://data/refit.gd")
const C := preload("res://scripts/render/palette.gd")
const P := MeshKit.PATTERN
const CURB_H := 0.15
## Pas des rangs de tuiles (m) : en travers de la pente et dans la pente.
const TILE_W := 0.46
const TILE_L := 0.7

static var _tile: Array = []
static var _bead: Array = []


## La zone refaite qui contient p ({} : aucune).
static func area(p: Vector2) -> Dictionary:
	for a: Dictionary in D.AREAS:
		if (a.rect as Rect2).has_point(p):
			return a
	return {}


static func covers(p: Vector2, margin := 0.0) -> bool:
	for a: Dictionary in D.AREAS:
		if (a.rect as Rect2).grow(margin).has_point(p):
			return true
	return false


## Dans la rue témoin (étape 39) ?
static func witness(p: Vector2) -> bool:
	return (D.WITNESS.rect as Rect2).has_point(p)


static func witness_street(st: Dictionary) -> bool:
	return (D.WITNESS.streets as Array).any(func(s: String) -> bool: return String(st.id).begins_with(s))


## Façade d'une maison de la rue témoin : la même, un ton en dessous (la boutique doit ressortir).
static func hushed(c: Color) -> Color:
	var out := Color.from_hsv(c.h, c.s * float(D.WITNESS.calm), c.v)
	return out * Color(D.WITNESS.light, D.WITNESS.light, D.WITNESS.light) if out.get_luminance() > 0.62 else out


## Revêtement d'une rue refaite : {kind: "setts" (calade) ou "warm" (enrobé chaud), area}, {} pour les autres.
static var _roads := {}


static func road(index: int, net: StreetNet) -> Dictionary:
	var st: Dictionary = net.streets[index]
	var id := String(st.id)
	if not _roads.has(id):
		var pts: PackedVector2Array = st.points
		var a := area(pts[pts.size() / 2]) if not pts.is_empty() else {}
		var out := {}
		if not a.is_empty() and not st.get("rural", false):
			var old: bool = float(st.width) <= float(a.wide) and (a.setts as Array).any(func(s): return s == "*" or id.begins_with(String(s)))
			out = {"kind": "setts" if old else "warm", "area": a}
		_roads[id] = out
	return _roads[id]


## Cette surface du sol (CityBuilder) : revêtement et zone de sa rue, comme road().
static func ground(sh: Dictionary, net: StreetNet) -> Dictionary:
	if sh.has("street"):
		return road(sh.street, net)
	if sh.has("streets"):
		# Coin de carrefour : pavé seulement si toutes ses rues le sont.
		var out := {}
		for index: int in sh.streets:
			var r := road(index, net)
			if r.is_empty():
				return {}
			if out.is_empty() or r.kind == "warm":
				out = r
		return out
	var c: Vector2 = (sh.box as Rect2).get_center()
	var a := area(c)
	return {} if a.is_empty() else {"kind": "warm", "area": a}


static func center(b: Dictionary) -> Vector2:
	return Vector2(b.cx, b.cy) if b.has("cx") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)


static func _num(b: Dictionary) -> int:
	var s := String(b.id)
	var digits := ""
	for ch in s:
		if ch.is_valid_int():
			digits += ch
	return int(digits) if digits != "" else absi(hash(s))


## La maison telle qu'elle est dessinée : la même, repeinte et recoiffée si son quartier est refait.
static func dress(b: Dictionary) -> Dictionary:
	var a := area(center(b))
	if a.is_empty():
		return b
	var o := b.duplicate()
	var n := _num(b)
	var h := absi(hash(String(b.id) + "refonte"))
	if b.has("use"):
		# Ateliers et hangars : même forme, briques et tôles patinées.
		o.color = a.works[n % a.works.size()]
		o.roof_color = D.TIN[h % D.TIN.size()]
		return o
	o.color = a.walls[(n * 3) % a.walls.size()]
	o.refit = true
	if b.roof == "mansard":
		o.roof = "hip"
	elif b.roof not in ["gable", "hip", "spire"]:
		# Plus de dalle nue : un toit de tuiles, ou une terrasse habitée une fois sur quatre.
		o.roof = "terrace" if h % 4 == 0 and minf(b.w, b.h) > 6.0 else ("hip" if h % 4 == 1 else "gable")
	o.roof_color = a.roofs[(n * 2) % a.roofs.size()]
	if witness(center(b)):
		o.color = "#" + hushed(Color(String(o.color))).to_html(false)
	return o


## Souche de cheminée à la couleur de la maison, chapeau de terre cuite éteinte.
static func chimney(wall: Color) -> Dictionary:
	return {"plain": wall.lerp(Color("#d8c2a0"), 0.35), "stone": Color("#c9ab86"), "tile": Color(0.84, 1.03, 1.26)}


# ———————————————————————— Toits en tuiles canal ————————————————————————

## Une tuile : demi-tube couché dans la pente (z vers le bas), bout bas ouvert et sombre.
static func _tile_arrays() -> Array:
	if _tile.is_empty():
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		var seg := 3
		for e in 2:
			# Le bout bas est un peu plus large et posé sur la tuile d'en dessous.
			var r := 0.19 if e == 0 else 0.235
			for k in seg + 1:
				var a := PI * k / seg
				v.append(Vector3(-cos(a) * r, sin(a) * r * 0.86 + (0.0 if e == 0 else 0.055), -TILE_L * 0.56 if e == 0 else TILE_L * 0.56))
				n.append(Vector3(-cos(a), sin(a), 0.1).normalized())
				var g := (0.62 + 0.4 * sin(a)) * (0.88 if e == 0 else 1.06)
				c.append(Color(g, g, g))
		for k in seg:
			idx.append_array([k, k + 1, seg + 1 + k, k + 1, seg + 2 + k, seg + 1 + k])
		var base := v.size()
		for k in seg + 1:
			v.append(v[seg + 1 + k])
			n.append(Vector3(0, 0, 1))
			c.append(Color(0.3, 0.27, 0.27))
		for k in range(1, seg):
			idx.append_array([base, base + k, base + k + 1])
		_tile = [v, n, c, idx]
	return _tile


## Ajoute n tuiles (repères xfs, teintes) en un bloc.
static func _lay(kit: MeshKit, at: Transform3D, xfs: Array[Transform3D], tints: PackedColorArray) -> void:
	var t := _tile_arrays()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var tv: PackedVector3Array = t[0]
	var tn: PackedVector3Array = t[1]
	var shade: PackedColorArray = t[2]
	var ti: PackedInt32Array = t[3]
	for k in xfs.size():
		var base := v.size()
		v.append_array(xfs[k] * tv)
		n.append_array(Transform3D(xfs[k].basis, Vector3.ZERO) * tn)
		var tint := tints[k]
		for g in shade:
			c.append(Color(tint.r * g.r, tint.g * g.g, tint.b * g.b))
		for i in ti:
			idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	kit.pattern = P.clay
	kit.add_vertex_colored(arrays, at)
	kit.pattern = P.plain


static func _tint(color: Color, rng: RandomNumberGenerator) -> Color:
	var c := color
	var roll := rng.randf()
	if roll < 0.1:
		c = c.lerp(Color("#d3a77d"), 0.5)
	elif roll < 0.2:
		c = c.lerp(Color("#6f3a30"), 0.45)
	c = c.srgb_to_linear()
	var k := rng.randf_range(0.82, 1.14)
	return Color(c.r * k, c.g * k, c.b * k)


## Pente posée sous les tuiles sculptées : sombre (l'ombre entre les tuiles), repérée par sa transparence
## pour que le shader l'éclaircisse quand les tuiles sont cachées (qualité basse).
static func under_tiles(color: Color) -> Color:
	return Color(color.darkened(0.45), 0.5)


## Tuiles d'un toit à deux ou quatre pentes (faîte le long de x, posé à y = 0 aux égouts) :
## length le long du faîte, width en travers, rise la hauteur, hip : croupes aux deux bouts.
static func tiles(kit: MeshKit, at: Transform3D, length: float, width: float, rise: float, color: Color, hip: bool, id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "tuiles")
	var xfs: Array[Transform3D] = []
	var tints := PackedColorArray()
	var half := width / 2.0
	var ridge := maxf(0.0, length / 2.0 - half) if hip else length / 2.0
	var slope := sqrt(half * half + rise * rise)
	var rows := maxi(2, roundi(slope / TILE_L))
	var pitch := atan2(rise, half)
	# Une pente : axe a (le long de l'égout), demi-longueurs à l'égout et au faîte, sens de la descente.
	var sides := [[0.0, length / 2.0, ridge], [PI, length / 2.0, ridge]]
	if hip:
		sides.append_array([[PI / 2.0, half, 0.0], [-PI / 2.0, half, 0.0]])
	for s: Array in sides:
		var turn := Basis(Vector3.UP, s[0])
		var end: float = (length / 2.0 - ridge) if (absf(float(s[0])) > 0.1 and absf(float(s[0])) < 3.0) else half
		var shift: float = ridge if absf(float(s[0])) > 0.1 and absf(float(s[0])) < 3.0 else 0.0
		var cols := maxi(1, floori(float(s[1]) * 2.0 / TILE_W))
		for r in rows:
			var u := (r + 0.5) / rows
			var reach: float = lerpf(s[1], s[2], u - 0.35 / rows)
			for k in cols:
				var x := -float(s[1]) + float(s[1]) * 2.0 * (k + 0.5) / cols
				if absf(x) > reach:
					continue
				var tilt := Basis(Vector3.RIGHT, pitch)
				var wob := Basis(Vector3.UP, rng.randf_range(-0.045, 0.045))
				var o := Vector3(x + rng.randf_range(-0.015, 0.015), rise * u + 0.03, shift + end * (1.0 - u))
				xfs.append(Transform3D(turn * tilt * wob, turn * o))
				tints.append(_tint(color, rng))
	# Faîtage et arêtiers : une file de tuiles à cheval.
	var lines := [[Vector3(-ridge - (0.0 if hip else 0.05), rise + 0.05, 0), Vector3(ridge + (0.0 if hip else 0.05), rise + 0.05, 0)]]
	if hip:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				lines.append([Vector3(sx * ridge, rise + 0.04, 0), Vector3(sx * length / 2.0, 0.06, sz * half)])
	for l: Array in lines:
		var a: Vector3 = l[0]
		var d: Vector3 = l[1] - a
		if d.length() < 0.4:
			continue
		var n := maxi(1, roundi(d.length() / 0.5))
		var z := d.normalized()
		var x := Vector3.UP.cross(z).normalized()
		var basis := Basis(x, z.cross(x), z).scaled_local(Vector3(1.25, 1.15, 1.0))
		for k in n:
			xfs.append(Transform3D(basis, a + d * (k + 0.5) / n))
			tints.append(_tint(color.darkened(0.05), rng))
	_lay(kit, at, xfs, tints)


# ———————————————————————— Façades ————————————————————————

## Ce qui habille la façade sur rue. put(modèle, t, y, paint, lit, out, scale) pose un modèle contre le mur ;
## light(t, y, out, sorte) ajoute un point lumineux.
static func facade(b: Dictionary, length: float, bays: Array[float], door_bay: int, look: Dictionary, put: Callable, light: Callable) -> void:
	var h := absi(hash(String(b.id) + "façade"))
	var bloom := {"flower": Color(D.BLOOMS[(h / 5) % D.BLOOMS.size()])}
	var shop: bool = not look.shop.is_empty()
	var y0 := CURB_H
	var levels: int = look.floors
	var t_door: float = bays[door_bay]
	# Grimpante : arche au-dessus de la porte, ou colonne à l'angle ; lierre quelquefois.
	match h % 5:
		0, 1:
			if shop or levels == 0:
				put.call("climb_tall_%d" % (h / 7 % 2), 0.45, y0, bloom, 1.0)
			else:
				put.call("climb_arch_0", maxf(0.35, t_door - 1.25), y0, bloom, clampf(length / 8.5, 0.8, 1.1))
		2:
			put.call("climb_tall_0", length - 0.55, y0, bloom, 0.95)
		3:
			put.call("climb_ivy_0", 0.7, y0, {}, 1.0)
	# Jarres au pied du mur, de part et d'autre de la porte.
	if not shop:
		var jars := ["jar_bush_0", "jar_bush_1", "jar_bush_2", "citrus_0", "citrus_1"]
		var side := 1.0 if h % 2 == 0 else -1.0
		put.call(jars[(h / 3) % jars.size()], clampf(t_door + side * 1.35, 0.4, length - 0.4), y0, bloom, 0.92, 0.42)
		if length > 6.0:
			put.call(jars[(h / 11) % 3], clampf(t_door + side * 1.95, 0.4, length - 0.4), y0, {"flower": Color("#e9c04a")}, 0.7, 0.38)
		if h % 4 == 1:
			put.call("cat_%d" % (h / 13 % 2), clampf(t_door - side * 1.5, 0.5, length - 0.5), y0, {}, 1.0, 0.5)
	else:
		for t: float in [0.35, length - 0.35]:
			put.call("citrus_%d" % ((h + int(t)) % 2), t, y0, {}, 0.9, 0.5)
	# Étages : balcons et fenêtres qui débordent de fleurs, petits stores de toile.
	for f in levels:
		var level := y0 + 3.4 + f * 3.0
		for k in bays.size():
			var roll := absi(hash("%s%d%d" % [b.id, f, k])) % 100
			if f == 0 and look.balcony and k == door_bay:
				put.call("spill_%d" % (roll % 2), bays[k], level + 0.2, bloom, 1.0, 0.62)
			elif roll < 28:
				put.call("spill_1", bays[k], level + 0.86, {"flower": Color(D.BLOOMS[roll % D.BLOOMS.size()])}, 0.8, 0.2)
			elif roll > 72:
				put.call("window_awning_0", bays[k], level + 2.42, {"paint": Color(D.CLOTHS[(h / 3) % D.CLOTHS.size()])}, 1.0, 0.03)
	# Rez-de-chaussée des maisons : un store de toile au-dessus d'une fenêtre, une lanterne de plus.
	if not shop:
		for k in bays.size():
			if k != door_bay and absi(hash("%s-%d" % [b.id, k])) % 3 == 0:
				put.call("window_awning_0", bays[k], y0 + 2.62, {"paint": Color(D.CLOTHS[(h / 9 + k) % D.CLOTHS.size()])}, 1.05, 0.03)
	else:
		var def: Dictionary = D.SHOPS.get(String(look.shop.kind), {})
		if def.has("sign"):
			put.call("sign_%s_0" % def.sign, 0.4, y0 + 4.15, {"paint": Color(String(def.color))}, 1.15, 0.0)
		if def.has("emblem"):
			put.call("emblem_%s_0" % def.emblem, length - 0.95, y0 + 3.3, {"paint": Color(String(def.color))}, 1.35, 0.42)
		for t: float in [0.25, length - 0.25]:
			put.call("lantern_0", t, y0 + 2.75, {}, 1.1, 0.0)
			light.call(t, y0 + 2.0, 1.5, "wall")


## Angle d'un objet posé sur une façade d'angle ry (maison tournée de rot) : dans une rue nord-sud, il pivote
## vers le sud, d'où regarde la caméra ; sinon on n'en verrait que la tranche.
static func face_viewer(ry: float, rot := 0.0) -> float:
	var world := wrapf(ry - rot, -PI, PI)
	return ry - (signf(world) * 0.85 if absf(world) > 0.7 and absf(world) < 2.3 else 0.0)


## Une boutique où l'on entre, si elle est dans un quartier refait : murs, enseigne, volets, tuiles ({} sinon).
static func place(d: Dictionary) -> Dictionary:
	if d.get("facade", "") == "cave":
		return {}  # (Une grotte n'a ni store ni enseigne.)
	var a := area(Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0))
	if a.is_empty() or d.has("hangar"):
		return {}
	var h := absi(hash(String(d.id)))
	var out := {"wall": a.walls[h % a.walls.size()], "color": "#6a3a30", "emblem": "", "shutter": a.shutters[h % a.shutters.size()], "roof": a.roofs[h % a.roofs.size()]}
	out.merge(D.PLACES.get(String(d.id), {}), true)
	return out


## Ce qui habille une boutique où l'on entre : l'objet géant sur le store, jarres et lanternes aux angles,
## stores et fleurs à l'étage. Tout s'efface avec la façade quand on est dedans.
static func shop_dress(kit: MeshKit, d: Dictionary, fit: Dictionary, light: Callable) -> void:
	var side := String(d.door.side)
	var along: Vector2 = {"s": Vector2(1, 0), "n": Vector2(-1, 0), "e": Vector2(0, -1), "w": Vector2(0, 1)}[side]
	var out: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[side]
	var ry: float = {"s": 0.0, "n": PI, "e": PI / 2, "w": -PI / 2}[side]
	var length: float = d.w if side in ["s", "n"] else d.h
	var mid: Vector2 = Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0) + out * (d.h if side in ["s", "n"] else d.w) / 2.0
	var h := absi(hash(String(d.id)))
	var bloom := {"flower": Color(D.BLOOMS[h % D.BLOOMS.size()])}
	var paint := {"paint": Color(String(fit.color))}
	var put := func(model: String, t: float, y: float, o: float, colors := {}, k := 1.0) -> void:
		var q: Vector2 = mid + along * t + out * o
		PlantKit.place(kit, model, Vector3(q.x, y, q.y), face_viewer(ry) if model.begins_with("emblem_") else ry, Vector3.ONE * k, 1.0, colors, true)
	var home: bool = d.get("home", false) or d.has("facade")
	if witness(mid):
		# L'entrée se voit de loin : seuil de pierre claire, paillasson.
		var t_door := (float(d.door.at) - 0.5) * length
		var door := mid + along * t_door + out * 0.5
		var wide: float = d.door.width
		kit.shape(MeshKit.rounded_box(wide + 0.9, 0.1, 0.95, 0.05, 2), Vector3(door.x, CURB_H + 0.05, door.y), Color("#dcc8a0"), Vector3(0, ry, 0))
		kit.shape(MeshKit.rounded_box(wide - 0.1, 0.03, 0.5, 0.015, 1), Vector3(door.x, CURB_H + 0.115, door.y), Color("#8d5c36"), Vector3(0, ry, 0))
	var civic: bool = fit.get("civic", false)
	if String(fit.emblem) != "" and not civic:
		# Au bout du store, côté opposé à la porte : on ne cache ni l'enseigne ni l'entrée.
		var end := 1.0 if float(d.door.at) <= 0.55 else -1.0
		put.call("emblem_%s_0" % fit.emblem, end * (length / 2.0 - 1.5), d.height - 0.1, 0.5 if side in ["s", "n"] else 1.0, paint, 2.1)
	for s: float in [-1.0, 1.0]:
		var t := s * (length / 2.0 - 0.42)
		put.call("citrus_%d" % (h % 2) if not home else "jar_bush_%d" % (h % 3), t, CURB_H, 0.5, bloom, 0.92)
		put.call("lantern_0", s * (length / 2.0 - 0.28), CURB_H + 2.2, 0.0, {}, 1.15)
		var q: Vector2 = mid + along * s * (length / 2.0 - 0.28) + out * 1.5
		light.call(Vector3(q.x, CURB_H + 2.0, q.y), "wall")
	var n := maxi(1, floori((length - 1.0) / 2.5))
	for k in n:
		var t := -length / 2.0 + 0.5 + (length - 1.0) * (k + 0.5) / n
		if civic:
			continue
		if String(fit.emblem) != "" and absf(t - (1.0 if float(d.door.at) <= 0.55 else -1.0) * (length / 2.0 - 1.5)) < 1.3:
			continue
		if (k + h) % 2 == 0:
			put.call("spill_1", t, d.height + 0.82, 0.2, bloom, 0.8)
		else:
			put.call("window_awning_0", t, d.height + 2.38, 0.03, paint)
	if home:
		put.call("climb_arch_0", -length / 2.0 + 0.7, CURB_H, 0.0, bloom, 0.95)


## Matériel de pêche posé au bord d'un quai (p : bord, into : vers l'eau) : un petit groupe tous les 7 m environ.
static func quayside(kit: MeshKit, p: Vector2, into: Vector2, y: float) -> void:
	var h := absi(hash(Vector2i(roundi(p.x * 4.0), roundi(p.y * 4.0))))
	var along := into.orthogonal()
	var ry := -along.angle()
	var put := func(model: String, t: float, back: float, turn := 0.0, k := 1.0) -> void:
		var q := p + along * t - into * back
		PlantKit.place(kit, model, Vector3(q.x, y, q.y), ry + turn, Vector3.ONE * k)
	match h % 7:
		0:
			put.call("fishnet_%d" % (h / 7 % 2), 0.0, 0.8, 0.4)
			put.call("buoys_0", 1.1, 0.75, 1.0)
		1:
			put.call("traps_0", 0.0, 0.8, 0.1)
			put.call("rope_0", 1.0, 0.7, 2.0)
		2:
			put.call("catch_0", 0.0, 0.75, 0.1)
			put.call("catch_0", 0.95, 0.8, -0.2, 0.92)
		3:
			put.call("barrel_0", 0.0, 0.7)
			put.call("barrel_0", 0.72, 0.85, 1.0, 0.95)
			put.call("fishnet_%d" % (h / 7 % 2), -1.05, 0.8, 1.2, 0.85)
		4:
			put.call("traps_1", 0.0, 0.7, 0.3)
			put.call("buoys_1", 0.85, 0.65)
		5:
			put.call("rope_0", 0.0, 0.65, float(h % 6))
			put.call("anchor_0", 1.1, 0.9, 0.5)
		_:
			put.call("fishnet_%d" % (h / 7 % 2), 0.0, 0.8, 2.0)
			put.call("traps_1", 1.15, 0.75, 0.2)


## Lanterne sur potence au bord d'un quai, penchée vers l'eau. Renvoie l'endroit de la lumière.
static func quay_lantern(kit: MeshKit, p: Vector2, into: Vector2, y: float) -> Vector3:
	var q := p - into * 0.45
	var iron := Color("#3a2f33")
	kit.cylinder(q.x, y, q.y, 0.05, 0.08, 2.75, iron, 7)
	kit.cylinder(q.x, y, q.y, 0.12, 0.15, 0.22, iron, 8)
	var h := p + into * 0.25
	kit.shape(MeshKit.rounded_box(0.05, 0.05, 1.0, 0.0, 1), Vector3((q.x + h.x) / 2.0, y + 2.7, (q.y + h.y) / 2.0), iron, Vector3(0, atan2(into.x, into.y), 0), Vector3(1, 1, 0.8))
	PlantKit.place(kit, "rope_lamp_0", Vector3(h.x, y + 2.7, h.y), 0.0, Vector3.ONE * 1.3)
	return Vector3(h.x, y + 1.95, h.y)


## Chaînes d'angle en pierre des deux coins de la façade sur rue : ce qui sort la maison de la boîte.
static func trim(kit: MeshKit, b: Dictionary, side: String, cx: float, cz: float, top: float, color: Color) -> void:
	var stone := Color("#dcc6a0").lerp(color, 0.25)
	kit.pattern = P.clay
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			if (side == "s" and sz < 0) or (side == "n" and sz > 0) or (side == "e" and sx < 0) or (side == "w" and sx > 0):
				continue
			var y := CURB_H + 0.5
			var k := 0
			while y < top - 0.6:
				var long := k % 2 == 0
				kit.box(cx + sx * (b.w / 2.0 - (0.26 if long else 0.17)), y, cz + sz * (b.h / 2.0 - (0.17 if long else 0.26)), 0.6 if long else 0.42, 0.42, 0.42 if long else 0.6,
					stone.darkened(0.05 * ((k * 7 + int(sx + sz)) % 3)), 0.0)
				y += 0.48
				k += 1
	kit.pattern = P.plain


## Terrasse habitée : carreaux de terre cuite, muret, pergola, jarres, plantes qui débordent.
static func terrace(kit: MeshKit, b: Dictionary, cx: float, cz: float, top: float, color: Color) -> void:
	var h := absi(hash(String(b.id) + "terrasse"))
	var bloom := {"flower": Color(D.BLOOMS[h % D.BLOOMS.size()])}
	kit.pattern = P.terracotta
	kit.box(cx, top - 0.05, cz, b.w - 0.1, 0.1, b.h - 0.1, Color("#bd7650"))
	kit.pattern = P.plaster
	for e in [[0.0, -b.h / 2.0 + 0.13, b.w, 0.26], [0.0, b.h / 2.0 - 0.13, b.w, 0.26], [-b.w / 2.0 + 0.13, 0.0, 0.26, b.h], [b.w / 2.0 - 0.13, 0.0, 0.26, b.h]]:
		kit.box(cx + e[0], top, cz + e[1], e[2], 0.75, e[3], color, 0.05)
	kit.pattern = P.clay
	for e in [[0.0, -b.h / 2.0 + 0.13, b.w + 0.1, 0.4], [0.0, b.h / 2.0 - 0.13, b.w + 0.1, 0.4], [-b.w / 2.0 + 0.13, 0.0, 0.4, b.h + 0.1], [b.w / 2.0 - 0.13, 0.0, 0.4, b.h + 0.1]]:
		kit.box(cx + e[0], top + 0.75, cz + e[1], e[2], 0.1, e[3], Color("#b4573a"), 0.04)
	kit.pattern = P.plain
	PlantKit.place(kit, "pergola_0", Vector3(cx + b.w * 0.14, top + 0.05, cz + b.h * 0.1), 0.0, Vector3.ONE, 1.0, {"paint": Color("#8a5b3a")})
	for k in 6:
		var side := k % 2 * 2 - 1
		PlantKit.place(kit, ["jar_bush_0", "citrus_0", "jar_bush_2", "jar_bush_1"][(h + k) % 4], Vector3(cx + (k - 2.5) * (b.w - 1.4) / 6.0, top + 0.05, cz + side * (b.h / 2.0 - 0.75)), k * 1.3, Vector3.ONE * 0.95, 1.0, bloom)
	for k in 3:
		var x: float = cx + (k - 1) * b.w * 0.3
		PlantKit.place(kit, "spill_%d" % (k % 2), Vector3(x, top + 0.8, cz + b.h / 2.0), 0.0, Vector3.ONE, 1.0, bloom)
		PlantKit.place(kit, "spill_%d" % ((k + 1) % 2), Vector3(x, top + 0.8, cz - b.h / 2.0), PI, Vector3.ONE, 1.0, bloom)


# ———————————————————————— Au-dessus de la rue ————————————————————————

## Guirlandes d'ampoules tendues d'une façade à l'autre, dans le carreau r.
## base : hauteur du sol en un point ; wall(p, direction) : le mur d'en face ; light(position monde, sorte).
static func overhead(kit: MeshKit, r: Rect2, net: StreetNet, base: Callable, wall: Callable, light: Callable) -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var gap := 0.0
		for id: String in D.STRINGS:
			if String(st.id).begins_with(id):
				gap = D.STRINGS[id]
		if gap == 0.0 or road(index, net).is_empty():
			continue
		var n := floori(float(st.length) / gap)
		for i in range(1, n + 1):
			var d := float(st.length) * (i - 0.5) / n
			var p := net.point_at(index, d)
			if not r.has_point(p):
				continue
			var across := net.dir_at(index, d).orthogonal().rotated(0.25 * (1 if i % 2 else -1))
			var pa: Vector2 = wall.call(p, across)
			var pb: Vector2 = wall.call(p, -across)
			if pa == Vector2.INF or pb == Vector2.INF:
				continue
			_string(kit, Vector3(pa.x, base.call(pa) + 5.7, pa.y), Vector3(pb.x, base.call(pb) + 5.7, pb.y), light)


## Guirlandes de réverbère en réverbère autour d'une place.
static func garland(kit: MeshKit, r: Rect2, posts: Array[Vector2], base: Callable, light: Callable) -> void:
	for k in posts.size():
		var a := posts[k]
		var b := posts[(k + 1) % posts.size()]
		if r.has_point((a + b) / 2.0) and a.distance_to(b) < 26.0:
			_string(kit, Vector3(a.x, base.call(a) + 3.75, a.y), Vector3(b.x, base.call(b) + 3.75, b.y), light, false)


## Câble qui pend entre deux mâts posés contre les façades (ils restent pleins quand une maison
## devient transparente), ampoules de verre miel.
static func _string(kit: MeshKit, a: Vector3, b: Vector3, light: Callable, masts := true) -> void:
	for e: Vector3 in ([a, b] if masts else []):
		kit.cylinder(e.x, e.y - 5.7, e.z, 0.045, 0.07, 5.85, Color("#3a2f33"), 6)
		kit.sphere(e.x, e.y + 0.2, e.z, 0.1, Color("#8a6a3a"), 1.0, 6)
	var length := a.distance_to(b)
	var n := maxi(4, roundi(length / 1.05))
	var sag := length * 0.075
	var last := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var q := a.lerp(b, t) - Vector3(0, 4.0 * sag * t * (1.0 - t), 0)
		var d := q - last
		kit.shape(MeshKit.rounded_box(0.035, 0.035, 1.0, 0.0, 1), (last + q) / 2.0, Color("#3a2f33"),
			Basis.looking_at(d.normalized()).get_euler(), Vector3(1, 1, d.length()))
		if k < n:
			kit.cylinder(q.x, q.y - 0.14, q.z, 0.035, 0.035, 0.12, Color("#3a2f33"), 5)
			kit.glow = 1.0
			kit.shape(MeshKit.sphere_arrays(0.095, 7), q - Vector3(0, 0.2, 0), Color("#ffd590"), Vector3.ZERO, Vector3(1, 1.2, 1))
			kit.glow = 0.0
		last = q
	light.call(a.lerp(b, 0.5) - Vector3(0, sag + 0.5, 0), "bulbs")
