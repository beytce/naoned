class_name Rooms
extends RefCounted
## Les intérieurs en maison de poupée (étape 33 C) : sol, murs habillés, meubles, lampes. Affichage seulement ;
## l'allure de chaque lieu est dans data/rooms.gd, les modèles dans tools/blender/rooms.py.
##
## Chaque pièce est construite quand on s'en approche (compose, qui peut tourner sur l'autre cœur, puis place),
## et cachée de loin. Vue de dedans : la façade s'efface (WorldBuilder), et avec elle les murs qui gênent la
## caméra (rien ne se replie), un toit invisible arrête le soleil et les lampes prennent le relais.

const D := preload("res://data/rooms.gd")
const FLOOR := 0.3
const WALL := ZoneWorld.WALL
const P := MeshKit.PATTERN
## Distance (m) où une pièce est construite, puis montrée.
const NEAR := 48.0
## Distance (m) à laquelle on devine la salle par la porte.
const PEEK := 14.0
## Hauteur des cloisons : lambris ou acier, puis verre ou barreaux jusqu'en haut.
const LOW := 1.15
const TOP := 2.05
## Vitesse à laquelle façade et murs s'effacent quand on entre, et reviennent quand on sort.
const EASE := 7.0
## Calque des écrans qui n'arrêtent que la lampe principale (elle est plus haut que le toit).
const BLIND_LAYER := 1 << 14
const SHELL_LAYER := 1 << 15
## Calque du décor de la ville : la lampe d'une pièce n'a pas à redessiner toute la rue pour ses ombres.
const DECOR_LAYER := 1 << 13
const OUT := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}

const GESTURES := preload("res://data/gestures.gd")
## Taille des meubles des grandes salles (m, largeur × profondeur) : tools/blender/halls.py.
const SIZES := {"hl_monitors_0": Vector2(3.6, 0.8), "hl_keys_0": Vector2(2.4, 0.5), "hl_pipes_0": Vector2(2.0, 0.7), "hl_cabinet_0": Vector2(2.4, 0.5),
	"hl_coffee_0": Vector2(2.0, 0.8), "hl_column_0": Vector2(0.8, 0.8), "hl_armchairs_0": Vector2(1.7, 0.85), "hl_rope_0": Vector2(2.85, 0.25),
	"hl_atm_0": Vector2(1.0, 0.8), "hl_generator_0": Vector2(2.4, 1.2), "hl_statue_0": Vector2(1.6, 1.6),
	"vl_nightstand_0": Vector2(0.5, 0.44), "vl_dresser_0": Vector2(1.3, 0.54), "vl_cabinet_0": Vector2(1.4, 0.48), "vl_bath_0": Vector2(1.7, 0.94),
	"vl_fireplace_0": Vector2(1.9, 0.7), "vl_piano_0": Vector2(1.55, 2.4), "vl_dining_0": Vector2(2.35, 2.3), "vl_island_0": Vector2(2.24, 0.98),
	"bs_barrel_0": Vector2(1.46, 1.66), "bs_buffet_0": Vector2(3.04, 0.94), "bs_rack_0": Vector2(2.05, 0.4), "bs_crates_0": Vector2(1.7, 0.7),
	"gm_stand_0": Vector2(0.88, 0.88), "gm_stove_0": Vector2(2.44, 1.0), "gm_pass_0": Vector2(2.26, 0.76), "gm_plinth_0": Vector2(0.72, 0.72),
	"gh_reception_0": Vector2(4.16, 0.86), "gh_keys_0": Vector2(3.2, 0.25), "gh_lift_0": Vector2(1.9, 0.2), "gh_trolley_0": Vector2(1.2, 0.65), "gh_armchair_0": Vector2(1.0, 1.0),
	"pl_coats_0": Vector2(2.4, 0.6), "pl_bar_0": Vector2(4.2, 0.75), "pl_sofa_0": Vector2(2.9, 1.45), "pl_mural_0": Vector2(7.2, 0.2), "pl_booth_0": Vector2(3.2, 0.9),
	"pl_speaker_0": Vector2(1.1, 0.84), "pl_shelves_0": Vector2(4.2, 0.34), "pl_table_0": Vector2(0.84, 0.84),
	"gh_barback_0": Vector2(3.0, 0.45), "gh_pool_0": Vector2(7.0, 5.2), "gh_lounger_0": Vector2(0.9, 2.0), "cs_slot_0": Vector2(0.9, 0.75), "cs_stool_0": Vector2(0.48, 0.48), "cs_cage_0": Vector2(3.2, 0.8),
	"cs_roulette_0": Vector2(3.2, 1.5), "cs_cards_0": Vector2(2.72, 1.7),
	"cv_basin_0": Vector2(9.0, 8.4), "cv_pillar_0": Vector2(2.0, 2.0), "cv_spikes_0": Vector2(1.3, 1.2), "cv_lantern_0": Vector2(0.5, 0.5), "cv_chest_0": Vector2(1.24, 0.8)}
var material: ShaderMaterial
var glass: StandardMaterial3D
## {it, theme, y, node, pans: [{node, dress, out, level}], lamps, key, shell, inside (0…1)} ; node null : à construire.
var rooms: Array[Dictionary] = []
## Part de « dedans » du joueur (0 dehors … 1) : le jour baisse, les lampes montent (SkyLight.indoors).
var indoors := 0.0
var shadows := RenderingServer.get_rendering_device() != null
var modern := RenderingServer.get_rendering_device() != null


func _init(decor: ShaderMaterial) -> void:
	material = decor.duplicate()
	# Dedans, les abat-jour sont toujours allumés, et il ne pleut pas.
	material.set_shader_parameter("night", 0.8)
	material.set_shader_parameter("wetness", 0.0)
	glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.92, 0.88, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.15
	glass.metallic_specular = 0.7


func add(it: Dictionary, y: float) -> Dictionary:
	var r := {"it": it, "theme": D.of(it.def), "y": y, "node": null, "parts": {}, "pans": [], "lamps": [], "inside": 0.0,
		"rect": Rect2(it.def.x, it.def.y, it.def.w, it.def.h)}
	rooms.append(r)
	return r


## Une grande salle (étape 41) est « tout près » dès qu'on est devant sa porte, dans la rue.
static func _far(r: Dictionary, p: Vector2) -> float:
	return minf(WorldBuilder._rect_distance(r.rect, p), p.distance_to(r.street) if r.has("street") else INF)


## On vient de passer la porte (room), ou de ressortir (null) : lampes et murs sont tout de suite comme il faut.
func jump(it: Variant) -> void:
	indoors = 0.0 if it == null else 1.0
	for r in rooms:
		if r.node == null:
			continue
		var mine: bool = it != null and is_same(r.it, it)
		r.inside = 1.0 if mine else 0.0
		(r.node as Node3D).visible = mine
		for p: Dictionary in r.pans:
			_fade(p, 0.0 if mine and (p.out as Vector2).y > 0.3 else 1.0)


## Ce qui se voit d'un mur et de tout ce qu'il porte (0 : rien … 1 : plein). shade : son ombre reste (vu de la rue).
func _fade(p: Dictionary, level: float, shade := false) -> void:
	p.level = level
	for n: Node3D in [p.node, p.wall]:
		if n:
			Veil.fade(n, level, shade)
			n.visible = level > 0.01


## La pièce la plus proche encore à construire ({} : aucune).
func next(p: Vector2, reach := NEAR) -> Dictionary:
	var best := {}
	var bd := reach
	for r in rooms:
		if r.node == null and _far(r, p) < bd:
			bd = _far(r, p)
			best = r
	return best


# ———————————————————————— Construction ————————————————————————

## Les sommets de la pièce (aucun nœud : peut tourner sur l'autre cœur).
func compose(r: Dictionary) -> void:
	var d: Dictionary = r.it.def
	var t: Dictionary = r.theme
	var kit := MeshKit.new()
	var panes := MeshKit.new()
	kit.frame = Transform3D(Basis(), Vector3(0, r.y, 0))
	panes.frame = kit.frame
	kit.ground = r.y + FLOOR
	_floor(kit, r.it, t)
	var till: Array = []
	var movers: Array = []
	_furnish(kit, panes, r.it, t, till, movers)
	if d.has("hall"):
		_drum(kit, r.it, t, r.it.door_outside, float(r.it.def.door.width))
		for f: Dictionary in r.it.def.furniture:
			if f.kind == "exit_b":
				_drum(kit, r.it, t, Vector2(f.x + f.w / 2.0, f.y + f.h), f.w)
	var pans := []
	var count := [0]
	# Les tableaux vont d'abord au mur du fond, le mieux vu.
	var sides := ["n", "w", "e", "s"]
	for side: String in sides:
		pans.append(_pan(r.it, t, side, r.y, count))
	r.parts = {"base": kit.build(), "glass": null if panes.is_empty() else panes.build(), "pans": pans, "movers": []}
	# Ce qui s'ouvre à la main (étape 40) : porte du coffre-fort, battants de l'armoire, rideaux des cabines.
	for w: Array in movers:
		var one := MeshKit.new()
		PlantKit.place_xf(one, w[1], Transform3D(), 1.0, w[3])
		r.parts.movers.append({"key": w[0], "mesh": one.build(), "xf": Transform3D(Basis(), Vector3(0, r.y, 0)) * (w[2] as Transform3D), "open": w[4]})
	if not till.is_empty():
		var drawer := MeshKit.new()
		PlantKit.place_xf(drawer, "t_drawer_0", Transform3D(), 1.0, {})
		r.parts.drawer = drawer.build()
		r.parts.till = Transform3D(Basis(Vector3.UP, till[2]), Vector3(till[0].x, r.y + till[1], till[0].y))


## Hauteur du sas d'entrée (m).
const SAS := 0.62


## Le sas de l'entrée : bois verni, laiton et paillasson, posé devant la porte de la salle.
func _drum(kit: MeshKit, it: Dictionary, t: Dictionary, gate: Vector2, wide: float) -> void:
	var w := wide + 0.5
	var deep := 2.05
	var c := Vector2(gate.x, float(it.def.y) + float(it.def.h) + deep / 2.0 - 0.1)
	if t.has("rock"):
		# Une grotte n'a pas de tambour : un boyau de roche, noir au fond.
		kit.box(c.x, FLOOR, c.y, w - 0.1, 0.02, deep, Color("#3b3226"), 0.0)
		kit.box(c.x, 0.0, c.y + deep / 2.0, w, 2.1, 0.3, Color("#17141a"), 0.05)
		for s: float in [-1.0, 1.0]:
			PlantKit.place(kit, "cv_pillar_0", Vector3(c.x + s * (w / 2.0 + 0.55), FLOOR - 0.3, c.y - 0.1), s * 1.3, Vector3(0.75, 1.1, 1.15), t.rock)
		kit.box(c.x, 1.98, c.y + 0.1, w + 0.6, 0.55, deep * 0.9, Color("#8d7d62"), 0.2)
		return
	# Coupé à mi-cuisse, comme tous les murs du côté de la caméra : on voit le héros entrer.
	var wood := Color(String(t.rail)).darkened(0.25)
	var brass := Color("#c79a45")
	kit.pattern = P.wood
	kit.box(c.x, 0.0, c.y + deep / 2.0, w, SAS, 0.14, wood, 0.03)
	for s: float in [-1.0, 1.0]:
		kit.box(c.x + s * w / 2.0, 0.0, c.y, 0.14, SAS, deep, wood, 0.03)
	kit.box(c.x, FLOOR, c.y, w - 0.14, 0.02, deep - 0.14, Color("#5a4632"), 0.0)
	# Les deux battants de la rue, vus par la tranche.
	for x: float in [-0.25, 0.25]:
		kit.box(c.x + x * w, FLOOR + 0.02, c.y + deep / 2.0 - 0.1, w * 0.42, SAS - FLOOR - 0.06, 0.05, wood.lightened(0.14), 0.02)
	kit.pattern = P.plain
	kit.box(c.x, SAS, c.y + deep / 2.0, w + 0.1, 0.05, 0.2, brass, 0.02)
	for s: float in [-1.0, 1.0]:
		kit.box(c.x + s * w / 2.0, SAS, c.y, 0.2, 0.05, deep + 0.1, brass, 0.02)
	_mat(kit, c, Vector2(w - 0.7, deep - 0.8), Color("#7a3b34"), 0.03)


func _floor(kit: MeshKit, it: Dictionary, t: Dictionary) -> void:
	var d: Dictionary = it.def
	var inner: Rect2 = it.inner
	kit.box(d.x + d.w / 2.0, 0, d.y + d.h / 2.0, d.w + 0.2, FLOOR, d.h + 0.2, Color("#c9b592"), 0.05)
	var kind := String(t.floor)
	var a := Color(String(t.tiles[0]))
	var b := Color(String(t.tiles[-1]))
	kit.pattern = P[kind]
	var step: float = {"marble": 0.9, "tiles": 0.5}.get(kind, 0.0)
	if step == 0.0:
		# Le motif est dessiné par le shader ; la 2e couleur des carreaux de ciment entoure la pièce en frise.
		var edge := 0.0
		if t.tiles.size() > 1:
			edge = 0.45
			kit.pattern = P.tiles
			_slab(kit, inner, b)
			kit.pattern = P[kind]
		_slab(kit, inner.grow(-edge), a, 0.004 if edge > 0.0 else 0.0)
	else:
		for ix in range(floori(inner.position.x / step), ceili(inner.end.x / step)):
			for iy in range(floori(inner.position.y / step), ceili(inner.end.y / step)):
				_slab(kit, Rect2(ix * step, iy * step, step, step).intersection(inner), b if posmod(ix + iy, 2) else a)
	# Les pièces au sol différent (cuisine carrelée, cave…) : [u0, v0, u1, v1, motif, couleurs].
	for z: Array in t.get("zones", []):
		var part := Rect2(float(d.x) + float(z[0]), float(d.y) + float(z[1]), float(z[2]) - float(z[0]), float(z[3]) - float(z[1])).intersection(inner)
		var ca := Color(String(z[5][0]))
		var cb := Color(String(z[5][-1]))
		var tile: float = {"marble": 0.9, "tiles": 0.5}.get(String(z[4]), 0.0)
		kit.pattern = P[String(z[4])]
		if tile == 0.0:
			_slab(kit, part, ca, 0.006)
			continue
		for ix in range(floori(part.position.x / tile), ceili(part.end.x / tile)):
			for iy in range(floori(part.position.y / tile), ceili(part.end.y / tile)):
				_slab(kit, Rect2(ix * tile, iy * tile, tile, tile).intersection(part), cb if posmod(ix + iy, 2) else ca, 0.006)
	kit.pattern = P.plain
	# Paillasson, puis chemin de tapis de la porte au comptoir.
	var out: Vector2 = OUT[String(d.door.side)]
	var gate: Vector2 = it.door_outside - out * (0.5 + WALL)
	var across := Vector2(out.y, out.x).abs()
	var w: float = d.door.width
	_mat(kit, gate - out * 0.75, across * (w + 0.1) + out.abs() * 0.8, Color("#6a5236"), 0.02)
	if String(t.get("runner", "")) != "":
		var len := (inner.size.y if out.x == 0.0 else inner.size.x) - 2.4
		for f: Dictionary in d.furniture:
			if String(f.kind) in ["bank_counter", "counter"]:
				var c := Rect2(f.x, f.y, f.w, f.h)
				len = minf(len, absf((c.get_center() - gate).dot(out)) - absf((c.size / 2.0).dot(out)) - 1.5)
		var ry := 0.0 if out.y == 0.0 else PI / 2.0
		var n := maxi(1, roundi(len))
		for k in n:
			var c := gate - out * (1.3 + (k + 0.5) * len / n)
			PlantKit.place(kit, "rm_runner_0", Vector3(c.x, FLOOR, c.y), ry, Vector3(len / n, 1, 1.5), 1.0, {"paint": Color(String(t.runner))})


func _slab(kit: MeshKit, r: Rect2, color: Color, up := 0.0) -> void:
	if not r.has_area():
		return
	var v := PackedVector3Array()
	var y := FLOOR + 0.012 + up
	for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)]:
		v.append(Vector3(q.x, y, q.y))
	var n := PackedVector3Array()
	n.resize(6)
	n.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	kit.add_arrays(arrays, Transform3D.IDENTITY, color)


func _mat(kit: MeshKit, c: Vector2, size: Vector2, color: Color, h: float) -> void:
	kit.box(c.x, FLOOR, c.y, size.x, h + 0.012, size.y, color, 0.01)
	kit.box(c.x, FLOOR, c.y, size.x - 0.16, h + 0.016, size.y - 0.16, color.lightened(0.14), 0.01)


## Un mur vu de dedans, dans son propre repère (x le long du mur, z vers la salle, y = 0 au bas du mur).
func _pan(it: Dictionary, t: Dictionary, side: String, y0: float, count: Array) -> Dictionary:
	var d: Dictionary = it.def
	var inner: Rect2 = it.inner
	var out: Vector2 = OUT[side]
	var into := -out
	var ry := atan2(into.x, into.y)
	var along := Vector2(cos(ry), -sin(ry))
	var mid := inner.get_center() + out * absf((inner.size / 2.0).dot(out))
	var L := absf(inner.size.dot(along))
	var H := float(d.height)
	var kit := MeshKit.new()
	kit.ground = y0 + FLOOR
	var put := func(model: String, x: float, y := FLOOR, paint := {}) -> void:
		PlantKit.place(kit, model, Vector3(x, y, 0.0), 0.0, Vector3.ONE, 1.0, paint)
	# Porte : le lambris s'arrête à ses bords, le mur passe au-dessus.
	var gap := Vector2(INF, INF)
	if side == String(d.door.side):
		var g: float = (it.door_outside - mid).dot(along)
		gap = Vector2(g - float(d.door.width) / 2.0 - 0.06, g + float(d.door.width) / 2.0 + 0.06)
	var spans: Array[Vector2] = [Vector2(-L / 2.0, L / 2.0)]
	if gap.x != INF:
		spans = [Vector2(-L / 2.0, gap.x), Vector2(gap.y, L / 2.0)]
	if t.has("rock"):
		# La roche brute, pan par pan ; rien ne pend à ces murs-là.
		for s in spans:
			var n := maxi(1, roundi((s.y - s.x) / 2.6))
			var w := (s.y - s.x) / n
			for k in n:
				PlantKit.place(kit, "cv_wall_%d" % ((k * 7 + count[0]) % 3 % 2), Vector3(s.x + (k + 0.5) * w, FLOOR - 0.02, 0.0), 0.0, Vector3(w / 2.6 * 1.04, H / 4.5, 1.0), float(t.rock) * (0.94 + 0.06 * (k % 3)))
			count[0] += 1
		return {"mesh": kit.build(), "ry": ry, "mid": mid, "out": out, "side": side, "len": L, "lamps": [] as Array[Vector3]}
	var wall := Color(String(t.wall))
	var trim := Color(String(t.rail))
	var low: float = LOW if String(t.wains) != "" else 0.0
	for s in spans:
		var w := s.y - s.x
		if w < 0.05:
			continue
		var c := (s.x + s.y) / 2.0
		kit.pattern = P.plaster
		kit.box(c, FLOOR + low, 0.0, w, H - FLOOR - low, 0.04, wall)
		kit.pattern = P.plain
		if t.has("stripe"):
			var n := maxi(1, roundi(w / 0.36))
			for k in range(0, n, 2):
				kit.box(s.x + (k + 0.5) * w / n, FLOOR + low, 0.004, w / n, H - FLOOR - low - 0.1, 0.04, Color(String(t.stripe)))
		if low > 0.0:
			var wains := Color(String(t.wains))
			kit.pattern = P.wood
			kit.box(c, FLOOR, 0.0, w, low, 0.09, wains)
			var n := maxi(1, roundi(w / 0.95))
			for k in n:
				kit.box(s.x + (k + 0.5) * w / n, FLOOR + 0.26, 0.05, w / n - 0.16, low - 0.42, 0.03, wains.lightened(0.09), 0.012)
				kit.box(s.x + (k + 0.5) * w / n, FLOOR + 0.34, 0.066, w / n - 0.32, low - 0.58, 0.02, wains.darkened(0.12), 0.008)
			kit.box(c, FLOOR + low - 0.04, 0.03, w, 0.09, 0.14, trim, 0.02)
			kit.pattern = P.plain
		kit.box(c, FLOOR, 0.03, w, 0.15, 0.12, (Color(String(t.wains)) if low > 0.0 else trim).darkened(0.2), 0.02)
		kit.box(c, H - 0.24, 0.04, w, 0.09, 0.14, trim, 0.02)
		kit.box(c, H - 0.12, 0.07, w, 0.12, 0.22, trim.lightened(0.08), 0.03)
	if gap.x != INF:
		var c := (gap.x + gap.y) / 2.0
		var w := gap.y - gap.x
		kit.box(c, 2.55, 0.0, w, H - 2.55, 0.04, wall)
		kit.box(c, H - 0.12, 0.07, w, 0.12, 0.22, trim.lightened(0.08), 0.03)
		for x: float in [gap.x, gap.y]:
			kit.box(x, FLOOR, 0.05, 0.14, 2.35, 0.16, trim, 0.02)
		kit.box(c, 2.5, 0.05, w + 0.3, 0.16, 0.18, trim, 0.02)
		_shop_windows(kit, spans, trim)
	var lamps: Array[Vector3] = []
	_hang(kit, it, t, mid, along, into, L, gap, put, count, lamps)
	return {"mesh": kit.build(), "ry": ry, "mid": mid, "out": out, "side": side, "len": L, "lamps": lamps}


## La vitrine vue de dedans : petits bois et brise-bise de lin.
func _shop_windows(kit: MeshKit, spans: Array[Vector2], trim: Color) -> void:
	for s in spans:
		var w := s.y - s.x - 0.8
		if w < 0.9:
			continue
		var c := (s.x + s.y) / 2.0
		kit.box(c, 0.95, 0.03, w, 1.65, 0.1, trim, 0.02)
		var n := maxi(1, roundi(w / 0.9))
		for k in n:
			kit.box(c - w / 2.0 + (k + 0.5) * w / n, 1.03, 0.06, w / n - 0.12, 1.49, 0.06, Color("#a9c4c8"))
			kit.box(c - w / 2.0 + (k + 0.5) * w / n, 1.03, 0.075, w / n - 0.1, 0.62, 0.06, Color("#efe4cc"), 0.02)


## Ce qui pend au mur : on avance le long du mur, une place tous les 1,9 m, appliques entre deux places.
func _hang(kit: MeshKit, it: Dictionary, t: Dictionary, mid: Vector2, along: Vector2, into: Vector2, L: float, gap: Vector2, put: Callable, count: Array, lamps: Array[Vector3]) -> void:
	# Ce qui est contre ce mur : [début, fin, haut ?].
	var taken := []
	for f: Dictionary in it.def.furniture:
		var r := Rect2(f.x, f.y, f.w, f.h)
		var c := r.get_center() - mid
		var half := absf((r.size / 2.0).dot(into))
		if c.dot(into) - half < 0.75 and String(f.kind) != "rug":
			var a := absf((r.size / 2.0).dot(along))
			var tall: bool = f.kind in D.TALL or (f.kind == "shelf" and c.dot(into) - half < 0.55) or f.kind in ["wall", "staff_door", "vault_door"]
			taken.append([c.dot(along) - a, c.dot(along) + a, tall])
	if gap.x != INF:
		taken.append([gap.x - 0.1, gap.y + 0.1, true])
		# La vitrine prend tout le mur de façade : ni tableau ni radiateur.
		taken.append([-L / 2.0, L / 2.0, true])
	var clear := func(x: float, half: float, foot: bool) -> bool:
		if absf(x) + half > L / 2.0 - 0.1:
			return false
		for k: Array in taken:
			if (k[2] or foot) and x + half > k[0] and x - half < k[1]:
				return false
		return true
	for q: Array in it.def.get("spots", {}).get("bare", []):
		# Place gardée pour un objet de la salle (le tableau à décrocher…).
		if into == Vector2(0, 1) and gap.x == INF:
			var x := (Vector2(float(it.def.x) + float(q[0]), 0) - mid).dot(along)
			taken.append([x - float(q[1]), x + float(q[1]), true])
	if t.get("crest", false) and into == Vector2(0, 1) and gap.x == INF:
		put.call("w_crest_0", 0.0, FLOOR, {"paint": Color(String(t.paint))})
		taken.append([-0.7, 0.7, true])
	var n := maxi(1, floori((L - 0.4) / 1.9))
	var step := (L - 0.4) / n
	var list: Array = t.walls
	var order := range(n)
	# Du milieu vers les bords : le plus beau au centre.
	order.sort_custom(func(a, b): return absf(a - (n - 1) / 2.0) < absf(b - (n - 1) / 2.0))
	for k: int in order:
		var x := -L / 2.0 + 0.2 + (k + 0.5) * step
		for shot in list.size():
			var model := String(list[(count[0] + shot) % list.size()])
			var h: Array = D.HANG[model]
			if clear.call(x, h[0], h[1] == "foot"):
				put.call(model, x, FLOOR, {"paint": Color(String(t.paint))})
				count[0] += shot + 1
				taken.append([x - h[0], x + h[0], true])
				break
	for k in n + 1:
		var x := -L / 2.0 + 0.2 + k * step
		x = clampf(x, -L / 2.0 + 0.45, L / 2.0 - 0.45)
		if k % 2 == 1 and clear.call(x, 0.17, false):
			put.call("w_sconce_0", x)
			lamps.append(Vector3(x, FLOOR + 2.2, 0.35))


# ———————————————————————— Meubles ————————————————————————

## Modules de 1 m bout à bout, façade tournée vers toward. pick(k, n) donne le modèle du k-ième module.
## Renvoie {n, at: Callable(k) → centre, ry, front: Vector2, along: Vector2, step}.
func _run(kit: MeshKit, f: Dictionary, toward: Vector2, pick: Callable, paint: Dictionary) -> Dictionary:
	var r := Rect2(f.x, f.y, f.w, f.h)
	var along_x := r.size.x >= r.size.y
	var long := maxf(r.size.x, r.size.y)
	var depth := minf(r.size.x, r.size.y)
	var c := r.get_center()
	var front := Vector2(0, 1.0 if toward.y > c.y else -1.0) if along_x else Vector2(1.0 if toward.x > c.x else -1.0, 0)
	var ry := atan2(front.x, front.y)
	var along := Vector2(cos(ry), -sin(ry))
	var n := maxi(1, roundi(long))
	var step := long / n
	var at := func(k: float) -> Vector2: return c + along * (-long / 2.0 + (k + 0.5) * step)
	for k in n:
		var p: Vector2 = at.call(k)
		if pick.call(k, n) != "":
			PlantKit.place(kit, pick.call(k, n), Vector3(p.x, FLOOR, p.y), ry, Vector3(step, 1, depth), 1.0, paint)
	return {"n": n, "at": at, "ry": ry, "front": front, "along": along, "step": step, "depth": depth}


func _put(kit: MeshKit, model: String, p: Vector2, y: float, ry: float, paint := {}, k := 1.0) -> void:
	PlantKit.place(kit, model, Vector3(p.x, y, p.y), ry, Vector3.ONE * k, 1.0, paint)


func _furnish(kit: MeshKit, panes: MeshKit, it: Dictionary, t: Dictionary, till: Array, movers: Array) -> void:
	var d: Dictionary = it.def
	var inner: Rect2 = it.inner
	var middle := inner.get_center()
	var door: Vector2 = it.door_outside
	var paint := {"paint": Color(String(t.paint))}
	var keeper := Vector2(d.keeper.x, d.keeper.y) if d.has("keeper") else middle
	var vault := Rect2()
	for f: Dictionary in d.furniture:
		if f.kind == "vault_door":
			vault = Rect2(f.x, f.y, f.w, f.h)
	var tops: Array = t.tops
	var turn := 0
	for f: Dictionary in d.furniture:
		var r := Rect2(f.x, f.y, f.w, f.h)
		var c := r.get_center()
		match String(f.kind):
			"showcase", "gate", "exit", "exit_b", "staff_door", "vault_door", "guard_door", "tech_door", "sas_door":
				pass
			"prop":
				# Étape 41 : un meuble des grandes salles, étiré à sa place, tourné vers « rot ».
				var cap := deg_to_rad(float(f.get("rot", 90.0)))
				var across := absf(sin(cap)) > 0.7
				var size: Vector2 = SIZES[f.model]
				var fit := Vector3((r.size.x if across else r.size.y) / size.x, 1.0, (r.size.y if across else r.size.x) / size.y)
				if String(f.model) in ["hl_column_0", "hl_statue_0"]:
					fit.y = lerpf(1.0, fit.x, 0.5)
				PlantKit.place(kit, String(f.model), Vector3(c.x, FLOOR, c.y), PI / 2.0 - cap, fit, 1.0, {"paint": Color(String(f.get("tint", t.get("sofa", t.paint))))})
			"run":
				_run(kit, f, middle, func(_k, _n): return String(f.model), paint)
			"hl_hatch":
				_put(kit, "hl_hatch_0", c, FLOOR, 0.0)
			"hl_chair":
				_put(kit, "hl_chair_0", c, FLOOR, PI / 2.0 - deg_to_rad(float(f.get("rot", 90.0))), {"paint": Color(String(t.paint)).darkened(0.1)})
			"counter", "bank_counter":
				var bank: bool = f.kind == "bank_counter"
				var kinds: Array = t.get("counter", ["rm_counter_0"])
				var along0 := Vector2(1, 0) if r.size.x >= r.size.y else Vector2(0, 1)
				# La caisse : le module devant le marchand.
				var front := Vector2(door - c)
				var at_till := func(k: int, n: int) -> bool:
					var long := maxf(r.size.x, r.size.y)
					var ry0 := atan2(0.0, signf(front.y)) if along0.x > 0.0 else atan2(signf(front.x), 0.0)
					var al := Vector2(cos(ry0), -sin(ry0))
					var x := (keeper - c).dot(al) + long / 2.0
					return k == clampi(floori(x / (long / n)), 0, n - 1)
				var pick := func(k: int, n: int) -> String:
					if bank:
						return "rm_bank_counter_1" if at_till.call(k, n) or (k + 1) % 3 == 0 else "rm_bank_counter_0"
					return kinds[0] if at_till.call(k, n) else kinds[-1]
				var run := _run(kit, f, door, pick, paint)
				var top := FLOOR + (1.09 if bank else 1.03)
				for k: int in run.n:
					var p: Vector2 = run.at.call(k)
					if at_till.call(k, run.n):
						if d.id in ["mairie", "commissariat"]:
							_put(kit, "t_papers_0", p + run.front * 0.05, top, run.ry)
						elif not bank:
							_put(kit, "t_till_0", p - run.front * 0.05, top, run.ry + PI)
							till.assign([p - run.front * 0.05, top, run.ry + PI])
						continue
					var model := String(tops[turn % tops.size()]) if not tops.is_empty() else ""
					if model == "" or (kinds.size() > 1 and kinds[-1] == "rm_ice_0") or (not bank and k % 2 == 1 and run.n > 3):
						continue
					turn += 1
					# Au guichet : du côté de l'employé, derrière la grille.
					_put(kit, model, p - run.front * (0.24 if bank else -0.05), top, run.ry + (PI if bank else 0.0), paint)
			"shelf":
				var gapw := minf(minf(r.position.x - inner.position.x, inner.end.x - r.end.x), minf(r.position.y - inner.position.y, inner.end.y - r.end.y))
				if gapw < 0.55 and t.has("back"):
					_run(kit, f, middle, func(_k, _n): return t.back, paint)
				else:
					var kinds: Array = t.get("island", ["rm_shelf_0"])
					_run(kit, f, middle, func(k, _n): return kinds[k % kinds.size()], paint)
			"rack":
				_run(kit, f, middle, func(_k, _n): return "rm_gunrack_0", paint)
			"fridge":
				_run(kit, f, middle, func(_k, _n): return t.get("cold", "rm_fridge_0"), paint)
			"lockers":
				_run(kit, f, middle, func(_k, _n): return "rm_lockers_0", paint)
			"desk":
				var run := _run(kit, f, door if d.get("id") != "mairie" else middle, func(_k, _n): return "rm_desk_0", paint)
				var set := ["t_banker_0", "t_papers_0", "t_typewriter_0", "t_globe_0"] if not d.has("hall") else ["hl_computer_0", "t_papers_0", "hl_computer_0", "t_banker_0"]
				for k: int in run.n:
					if run.n > 3 and k % 2 == 1:
						continue
					_put(kit, set[(turn + k) % set.size()], (run.at as Callable).call(k), FLOOR + 0.797, run.ry + PI)
				turn += 1
			"bench":
				_run(kit, f, middle, func(_k, _n): return "rm_bench_0", paint)
			"cot":
				_run(kit, f, middle, func(_k, _n): return "cot_0", {"paint": Color("#6f7a70")})
			"bars":
				_run(kit, f, middle, func(_k, _n): return "cell_bars_0", {})
			"clothes":
				_run(kit, f, middle, func(_k, _n): return "clothes_rack_0", {})
			"fitting":
				var run := _run(kit, f, middle, func(_k, _n): return "fitting_0", paint)
				for k: int in run.n:
					var p: Vector2 = (run.at as Callable).call(k)
					var box := Transform3D(Basis(Vector3.UP, run.ry).scaled_local(Vector3(run.step, 1, run.depth)), Vector3(p.x, FLOOR, p.y))
					movers.append(["curtain_%d" % k, "curtain_0", box * Transform3D(Basis(), Vector3(-0.46, 0, 0.47)), paint, 0.17])
			"plant":
				_put(kit, "rm_plant_%d" % (1 if String(t.floor) == "marble" else 0), c, FLOOR, c.x * 1.7)
			"rug":
				var wide := r.size.x >= r.size.y
				PlantKit.place(kit, "rm_rug_0", Vector3(c.x, FLOOR + 0.012, c.y), 0.0 if wide else PI / 2.0,
					Vector3(maxf(r.size.x, r.size.y) / 2.1, 1, minf(r.size.x, r.size.y) / 1.4), 1.0, {"paint": Color(String(t.get("rug", t.paint)))})
			"wall":
				_partition(kit, panes, r, vault, t)
			"table":
				if d.id == "mairie":
					PlantKit.place(kit, "rm_model_0", Vector3(c.x, FLOOR, c.y), 0.0, Vector3(r.size.x / 3.1, 1, r.size.y / 2.1), 1.0, {"paint": Color("#3f5a48")})
				else:
					_put(kit, "cafe_table_0", c, FLOOR, PI / 2.0 - _face(f).angle())
			"washer":
				# La laverie (étape 37) : une machine tous les 90 cm, hublot vers la salle.
				var run := _run(kit, f, middle, func(_k, _n): return "", paint)
				for k: int in run.n:
					_put(kit, "emblem_bubbles_0", (run.at as Callable).call(k), FLOOR + 0.02, run.ry, {"paint": Color(["#2f6480", "#c98a4a", "#7fae9c"][k % 3])}, 0.98)
			"show_car":
				# La concession : un plateau clair ; la voiture exposée est un vrai modèle (MoneySigns).
				kit.box(c.x, FLOOR, c.y, r.size.x + 0.3, 0.1, r.size.y + 0.3, Color("#f3e6cf"), 0.04)
				kit.box(c.x, FLOOR, c.y, r.size.x + 0.5, 0.05, r.size.y + 0.5, Color("#c9973f"), 0.02)
			"paint_pots":
				# La carrosserie : pots de peinture de toutes les couleurs, empilés.
				var tints := ["#c5352c", "#e8c33c", "#2f9aa6", "#2f5a44", "#dd8fa4", "#6b4f94", "#df7a34", "#f0ede2"]
				for k in 8:
					var p := Vector2(r.position.x + 0.28 + 0.52 * (k % 2), r.position.y + 0.35 + 0.66 * (k / 2))
					for floor_no in 1 + (k * 5 + 1) % 3:
						var y: float = FLOOR + floor_no * 0.4
						var tint := Color(tints[(k * 3 + floor_no) % tints.size()])
						kit.cylinder(p.x, y, p.y, 0.2, 0.2, 0.37, Color("#d9dde0"))
						kit.cylinder(p.x, y + 0.1, p.y, 0.205, 0.205, 0.18, tint)
						kit.cylinder(p.x, y + 0.37, p.y, 0.17, 0.17, 0.015, tint)
			_:
				# Meubles à leur taille (studio, coiffeur), tournés comme le plan l'indique.
				var colors: Dictionary = {"bed": {"paint": Color("#4f7480")}, "sofa": {"paint": Color("#a8603c")},
					"barber_chair": {"paint": Color("#8a2f38")}}.get(f.kind, {})
				if f.kind == "sofa" and t.has("sofa"):
					colors = {"paint": Color(String(t.sofa))}
				if f.kind == "barber_chair":
					# Il tourne sur son pied.
					movers.append(["chair_%d" % movers.size(), "barber_chair_0", Transform3D(Basis(Vector3.UP, PI / 2.0 - _face(f).angle()), Vector3(c.x, FLOOR, c.y)), colors, 1.0])
					continue
				_put(kit, String(f.kind) + "_0", c, FLOOR, PI / 2.0 - _face(f).angle(), colors)
				var set_down := Transform3D(Basis(Vector3.UP, PI / 2.0 - _face(f).angle()), Vector3(c.x, FLOOR, c.y))
				if f.kind == "safe":
					movers.append(["safe", "safe_door_0", set_down * Transform3D(Basis(), Vector3(-0.33, 0, 0.32)), {}, -deg_to_rad(GESTURES.SAFE_OPEN)])
				elif f.kind == "wardrobe":
					for k in 2:
						var s := -1.0 if k == 0 else 1.0
						movers.append(["wardrobe_%d" % k, "wardrobe_leaf_%d" % k, set_down * Transform3D(Basis(), Vector3(s * 0.595, 0, 0.29)), {}, s * deg_to_rad(GESTURES.WARDROBE_OPEN)])
	# Tapis au milieu de la salle, là où rien n'est posé.
	if t.has("rug") and not d.furniture.any(func(f): return f.kind == "rug"):
		_free_rug(kit, it, Color(String(t.rug)))
	if d.get("home", false):
		_put(kit, "rm_floorlamp_0", Vector2(inner.position.x + 0.4, inner.end.y - 0.4) if not _busy(d, Vector2(inner.position.x + 0.4, inner.end.y - 0.4), 0.3) else Vector2(inner.end.x - 0.4, inner.end.y - 0.4), FLOOR, 0.0)


static func _face(f: Dictionary) -> Vector2:
	return Vector2(f.face[0], f.face[1]) if f.has("face") else Vector2(0, 1)


static func _busy(d: Dictionary, p: Vector2, half: float) -> bool:
	return d.furniture.any(func(f): return Rect2(f.x, f.y, f.w, f.h).grow(half).has_point(p))


func _free_rug(kit: MeshKit, it: Dictionary, color: Color) -> void:
	var inner: Rect2 = it.inner
	for size: Vector2 in [Vector2(3.2, 2.2), Vector2(2.2, 3.2), Vector2(2.4, 1.7), Vector2(1.7, 2.4)]:
		var best := Vector2.INF
		var bd := INF
		var x := inner.position.x + size.x / 2.0 + 0.3
		while x < inner.end.x - size.x / 2.0 - 0.3:
			var y := inner.position.y + size.y / 2.0 + 0.3
			while y < inner.end.y - size.y / 2.0 - 0.3:
				var r := Rect2(Vector2(x, y) - size / 2.0, size)
				var dd := Vector2(x, y).distance_to(inner.get_center().lerp(it.door_outside, 0.25))
				if dd < bd and not it.def.furniture.any(func(f): return r.intersects(Rect2(f.x, f.y, f.w, f.h).grow(0.15))):
					bd = dd
					best = Vector2(x, y)
				y += 0.25
			x += 0.25
		if best != Vector2.INF:
			var wide := size.x > size.y
			PlantKit.place(kit, "rm_rug_0", Vector3(best.x, FLOOR + 0.012, best.y), 0.0 if wide else PI / 2.0,
				Vector3(maxf(size.x, size.y) / 2.1, 1, minf(size.x, size.y) / 1.4), 1.0, {"paint": color})
			return


## Cloison : lambris à mi-hauteur puis verre (bureaux), ou acier puis barreaux (salle des coffres) : on voit
## toujours ce qu'il y a derrière.
func _partition(kit: MeshKit, panes: MeshKit, r: Rect2, vault: Rect2, t: Dictionary) -> void:
	var c := r.get_center()
	var along_x := r.size.x >= r.size.y
	var long := maxf(r.size.x, r.size.y)
	var thick := minf(r.size.x, r.size.y)
	var box := func(x: float, y: float, w: float, h: float, dd: float, color: Color, round := 0.0) -> void:
		var q := c + (Vector2(x, 0) if along_x else Vector2(0, x))
		kit.box(q.x, y, q.y, w if along_x else dd, h, dd if along_x else w, color, round)
	var steel: bool = vault.has_area() and (absf(vault.get_center().y - c.y) < 0.3 if along_x else absf(vault.get_center().x - c.x) < 0.3)
	var body := Color("#7d8688") if steel else Color(String(t.wains) if String(t.wains) != "" else String(t.rail))
	var trim := Color("#c79a45")
	var n := maxi(1, roundi(long / 1.1))
	kit.pattern = P.plain if steel else P.wood
	box.call(0.0, FLOOR, long, LOW, thick, body)
	for k in n:
		var x := -long / 2.0 + (k + 0.5) * long / n
		box.call(x, FLOOR + 0.24, long / n - 0.18, LOW - 0.42, thick + 0.05, body.lightened(0.1), 0.015)
	box.call(0.0, FLOOR, long, 0.14, thick + 0.08, body.darkened(0.3), 0.015)
	box.call(0.0, FLOOR + LOW, long, 0.07, thick + 0.1, Color(String(t.rail)) if not steel else body.darkened(0.25), 0.02)
	kit.pattern = P.plain
	if steel:
		# Rivets, puis barreaux de laiton.
		for k in n + 1:
			var x := clampf(-long / 2.0 + k * long / n, -long / 2.0 + 0.05, long / 2.0 - 0.05)
			box.call(x, FLOOR + LOW, 0.07, TOP - LOW + 0.05, 0.07, body.darkened(0.3))
		var m := maxi(2, roundi(long / 0.16))
		for k in m:
			box.call(-long / 2.0 + (k + 0.5) * long / m, FLOOR + LOW, 0.026, TOP - LOW, 0.026, trim)
	else:
		for k in n + 1:
			var x := clampf(-long / 2.0 + k * long / n, -long / 2.0 + 0.03, long / 2.0 - 0.03)
			box.call(x, FLOOR + LOW, 0.05, TOP - LOW, 0.06, trim)
		panes.box(c.x, FLOOR + LOW, c.y, long if along_x else 0.03, TOP - LOW, 0.03 if along_x else long, Color.WHITE)
	box.call(0.0, FLOOR + TOP, long, 0.07, 0.12, trim if not steel else body.darkened(0.25), 0.02)


# ———————————————————————— Pose dans la scène ————————————————————————

## Les trois murs pleins (la façade est à WorldBuilder), visibles de loin : posés dès le chargement.
func raise(r: Dictionary, root: Node3D, wall_mat: Material) -> void:
	var rect: Rect2 = r.rect
	var h: float = r.it.def.height
	r.walls = {}
	for side: String in OUT:
		if side == String(r.it.def.door.side):
			continue
		var o: Vector2 = OUT[side]
		var c := rect.get_center() + o * (absf((rect.size / 2.0).dot(o)) - WALL / 2.0)
		var pivot := Node3D.new()
		pivot.position = Vector3(c.x, r.y, c.y)
		var m := MeshInstance3D.new()
		var body := BoxMesh.new()
		body.size = Vector3(rect.size.x if o.x == 0.0 else WALL, h, rect.size.y if o.y == 0.0 else WALL)
		m.mesh = body
		m.material_override = wall_mat
		m.position.y = h / 2.0
		pivot.add_child(m)
		root.add_child(pivot)
		r.walls[side] = pivot


func place(r: Dictionary, root: Node3D) -> void:
	var d: Dictionary = r.it.def
	var inner: Rect2 = r.it.inner
	var node := Node3D.new()
	node.name = "Piece_" + String(d.id)
	var solid := func(mesh: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		parent.add_child(m)
		return m
	solid.call(r.parts.base, material, node)
	if r.parts.glass:
		(solid.call(r.parts.glass, glass, node) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.lamps = []
	for p: Dictionary in r.parts.pans:
		var pan := Node3D.new()
		pan.position = Vector3(p.mid.x, r.y, p.mid.y)
		pan.rotation.y = p.ry
		node.add_child(pan)
		solid.call(p.mesh, material, pan)
		for l: Vector3 in p.lamps:
			r.lamps.append([pan.transform * l, p.out])
		r.pans.append({"node": pan, "out": p.out, "level": 1.0, "wall": r.walls.get(p.side)})
	if r.parts.has("drawer"):
		r.till = r.parts.till
		r.drawer = solid.call(r.parts.drawer, material, node)
		(r.drawer as Node3D).transform = r.till
		r.till_t = 9.0
	r.movers = {}
	for w: Dictionary in r.parts.movers:
		var n: Node3D = solid.call(w.mesh, material, node)
		n.transform = w.xf
		r.movers[w.key] = {"node": n, "xf": w.xf, "open": w.open, "goal": 0.0, "from": 0.0, "k": 0.0, "t": 9.0, "key_is_cloth": String(w.key).begins_with("curtain")}
	if r.has("street"):
		_around(node, r)
	_lights(r, node, inner, float(d.height))
	r.parts = {}
	r.node = node
	node.visible = false
	root.add_child(node)


## Le tiroir-caisse (étape 40) : il jaillit, reste ouvert le temps d'y ranger les billets, se referme.
func ring(id: String) -> void:
	for r in rooms:
		if r.has("drawer") and String(r.it.def.id) == id:
			r.till_t = 0.0


func _slide(r: Dictionary, delta: float) -> void:
	r.till_t += delta
	var a: Array = GESTURES.TILL
	var t: float = float(r.till_t) - float(a[0])
	var k := 1.0 - pow(1.0 - clampf(t / float(a[1]), 0.0, 1.0), 3.0)
	k *= 1.0 - smoothstep(0.0, float(a[2]), t - float(a[1]) - GESTURES.TILL_OPEN)
	(r.drawer as Node3D).transform = (r.till as Transform3D).translated_local(Vector3(0, 0, 0.24 * k))


## Ouvre ou ferme à la main un battant ou un rideau ("safe", "wardrobe_0", "curtain_1"…).
func swing(id: String, key: String, open: bool) -> void:
	for r in rooms:
		if String(r.it.def.id) == id and r.has("movers") and r.movers.has(key):
			var w: Dictionary = r.movers[key]
			w.from = w.k
			w.goal = 1.0 if open else 0.0
			w.t = 0.0


## Fait pivoter un fauteuil sur son pied (rad, depuis sa place).
func turn(id: String, key: String, angle: float) -> void:
	for r in rooms:
		if String(r.it.def.id) == id and r.has("movers") and r.movers.has(key):
			(r.movers[key].node as Node3D).transform = (r.movers[key].xf as Transform3D) * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)


func _swinging(w: Dictionary, delta: float) -> void:
	w.t += delta
	var a: Array = GESTURES.CURTAIN if w.key_is_cloth else GESTURES.SAFE_DOOR
	var u := clampf((float(w.t) - float(a[0])) / float(a[1]), 0.0, 1.0)
	# Il dépasse un peu, puis se pose.
	var over := sin(clampf((float(w.t) - float(a[0]) - float(a[1])) / float(a[2]), 0.0, 1.0) * PI) * 0.04 * signf(float(w.goal) - float(w.from))
	w.k = lerpf(w.from, w.goal, smoothstep(0.0, 1.0, u))
	var node: Node3D = w.node
	if w.key_is_cloth:
		node.transform = (w.xf as Transform3D) * Transform3D(Basis.from_scale(Vector3(lerpf(1.0, float(w.open), float(w.k)), 1, 1.0 + 0.6 * float(w.k))), Vector3.ZERO)
	else:
		node.transform = (w.xf as Transform3D) * Transform3D(Basis(Vector3.UP, float(w.open) * (float(w.k) + over)), Vector3.ZERO)


## Où va la main qui range les billets (monde) ; INF sans tiroir.
func till_at(id: String) -> Vector3:
	for r in rooms:
		if r.has("drawer") and String(r.it.def.id) == id:
			return (r.till as Transform3D) * Vector3(0, 0.1, 0.34)
	return Vector3.INF


## Autour d'une grande salle, rien : un fond sombre et mat, comme la table noire sous une maison de poupée ; et le tambour
## de bois derrière la porte, d'où l'on entre et par où l'on ressort (il cache ceux qui passent).
func _around(node: Node3D, r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var c := rect.get_center()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("#17131c")
	dark.disable_fog = true
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 320)
	m.mesh = plane
	m.material_override = dark
	m.position = Vector3(c.x, r.y - 0.02, c.y)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(m)


## Lampes de la pièce : quelques halos chauds, une lampe principale qui porte les ombres, et la coquille
## invisible qui arrête le soleil (toit, murs, façade percée de sa vitrine).
func _lights(r: Dictionary, node: Node3D, inner: Rect2, h: float) -> void:
	var d: Dictionary = r.it.def
	var warm := Color(String(r.theme.light))
	var lights := Node3D.new()
	lights.name = "Lampes"
	lights.visible = false
	node.add_child(lights)
	var c := inner.get_center()
	var long_x := inner.size.x >= inner.size.y
	var n := clampi(roundi(maxf(inner.size.x, inner.size.y) / 4.5), 2, 4)
	var great := r.has("street")
	var own: Array = r.theme.get("lamps", [])
	for q: Array in own:
		# Des lampes posées une à une : [u, v, hauteur, couleur, portée, force] (la grotte : lanternes et reflets de l'eau).
		var o := OmniLight3D.new()
		o.light_color = Color(String(q[3]))
		o.omni_range = float(q[4])
		o.omni_attenuation = 1.2
		o.light_specular = 0.25
		o.position = Vector3(float(d.x) + float(q[0]), r.y + float(q[2]), float(d.y) + float(q[1]))
		o.set_meta("power", float(q[5]))
		lights.add_child(o)
	if not own.is_empty():
		n = 0
	elif great:
		# Une grande salle : un damier de lustres (le navigateur n'en éclaire que huit à la fois).
		var nx := clampi(roundi(inner.size.x / 9.0), 2, 5 if modern else 4)
		var ny := clampi(roundi(inner.size.y / 8.0), 2, 4 if modern else 2)
		for ix in nx:
			for iy in ny:
				var o := OmniLight3D.new()
				o.light_color = warm
				o.omni_range = maxf(inner.size.x / nx, inner.size.y / ny) * 1.15
				o.omni_attenuation = 1.0
				o.light_specular = 0.25
				o.position = Vector3(inner.position.x + (ix + 0.5) * inner.size.x / nx, r.y + 3.3, inner.position.y + (iy + 0.5) * inner.size.y / ny)
				o.set_meta("power", 0.75)
				lights.add_child(o)
		n = 0
	for k in n:
		var o := OmniLight3D.new()
		o.light_color = warm
		o.omni_range = maxf(6.5, minf(inner.size.x, inner.size.y) * 0.85)
		o.omni_attenuation = 1.1
		o.light_specular = 0.3
		var off := (-0.5 + (k + 0.5) / n) * (inner.size.x if long_x else inner.size.y)
		o.position = Vector3(c.x + (off if long_x else 0.0), r.y + 2.7, c.y + (0.0 if long_x else off))
		o.set_meta("power", 0.6)
		lights.add_child(o)
	var key := SpotLight3D.new()
	key.name = "Principale"
	key.light_color = warm.lerp(Color("#fff2dc"), 0.45) if own.is_empty() else warm
	var up := 12.0 if not great else inner.size.length() * 0.75
	key.position = Vector3(c.x - up * 0.25, r.y + up, c.y + up * 0.17)
	key.spot_range = up * 2.0
	key.spot_angle = rad_to_deg(atan(inner.size.length() * 0.62 / (up - 1.0)))
	key.spot_attenuation = 0.4
	key.spot_angle_attenuation = 0.3
	key.light_specular = 0.35
	key.set_meta("power", float(r.theme.get("key", 2.4)))
	key.shadow_blur = 1.6
	key.shadow_bias = 0.04
	key.shadow_caster_mask = 0xFFFFF & ~(SHELL_LAYER | DECOR_LAYER)
	lights.add_child(key)
	key.look_at_from_position(key.position, Vector3(c.x, r.y, c.y), Vector3(0, 0, -1))
	# Coquille pour le soleil ; paravents au-dessus des murs pour la lampe principale.
	var shell := MeshKit.new()
	var rect: Rect2 = r.rect
	var full := rect.get_center()
	shell.box(full.x, r.y + h, full.y, rect.size.x, 0.1, rect.size.y, Color.WHITE)
	var blind := MeshKit.new()
	for side: String in OUT:
		var o: Vector2 = OUT[side]
		var m := full + o * (absf((rect.size / 2.0).dot(o)) - WALL / 2.0)
		var w := absf(rect.size.dot(Vector2(o.y, o.x).abs()))
		var box := func(kit: MeshKit, x: float, y: float, ww: float, hh: float) -> void:
			var al := Vector2(absf(o.y), absf(o.x))
			var q: Vector2 = m + al * x
			kit.box(q.x, r.y + y, q.y, ww if al.x > 0.0 else WALL, hh, WALL if al.x > 0.0 else ww, Color.WHITE)
		if side == String(d.door.side) and not great:
			box.call(shell, 0.0, 2.6, w, h - 2.6)
			var posts := maxi(2, roundi(w / 2.2))
			for k in posts + 1:
				box.call(shell, -w / 2.0 + w * k / posts, 0.0, 0.3, 2.6)
		else:
			box.call(shell, 0.0, 0.0, w, h)
			box.call(blind, 0.0, 0.0, w, 12.0)
	# (Navigateur : la lampe principale n'y porte pas d'ombre, les paravents ne servent à rien.)
	for pair: Array in ([[shell, SHELL_LAYER], [blind, BLIND_LAYER]] if modern else [[shell, SHELL_LAYER]]):
		var m := MeshInstance3D.new()
		m.mesh = (pair[0] as MeshKit).build()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.layers = pair[1]
		lights.add_child(m)
	r.lights = lights


## À chaque image. at : joueur ; inside : l'intérieur où il est (null dehors) ; back : vers la caméra ;
## seen(k) : ce qui se voit de la boutique k (0 … 1), moins de 1 quand elle cache le joueur dans la rue ; door : la
## boutique dont il passe le seuil (−1 : aucune).
func update(at: Vector2, inside: Variant, back: Vector2, seen: Callable, delta: float, door := -1) -> void:
	var ease := minf(1.0, delta * EASE)
	var here := inside != null and not (inside.def as Dictionary).has("hangar")
	indoors = move_toward(indoors, 1.0 if here else 0.0, delta * 2.5)
	for k in rooms.size():
		var r := rooms[k]
		if r.node == null:
			continue
		var node: Node3D = r.node
		# Dès le seuil, il y est : sinon les murs du fond s'effaceraient avec la façade.
		var mine: bool = is_same(r.it, inside) if here else (inside == null and int(r.shop) == door)
		var whole: float = seen.call(int(r.shop)) if not mine and _far(r, at) < NEAR else 1.0
		var aside := whole < 1.0
		# Façade fermée, on ne voit la salle que par la porte vitrée : inutile de la dessiner de loin.
		node.visible = mine or not r.has("street") and (aside or r.inside > 0.0 or _far(r, at) < PEEK or r.pans.any(func(p): return p.level < 1.0))
		if not node.visible:
			continue
		r.inside = move_toward(r.inside, 1.0 if mine else 0.0, delta * 2.5)
		if r.has("drawer") and float(r.till_t) < 5.0:
			_slide(r, delta)
		for w: Dictionary in r.get("movers", {}).values():
			if float(w.t) < 2.0:
				_swinging(w, delta)
		for p: Dictionary in r.pans:
			var near: float = (p.out as Vector2).dot(back)
			var want := 0.0 if mine and near > 0.3 else whole
			if p.level == want:
				continue
			# (De la rue, elle suit la maison ; dedans, elle s'efface avec la façade.)
			var next := lerpf(p.level, want, ease)
			_fade(p, want if absf(next - want) < 0.004 else next, not mine)
		if r.has("dim_to"):
			r.dim = move_toward(float(r.get("dim", 1.0)), float(r.dim_to), delta * 1.6)
		var lights: Node3D = r.lights
		lights.visible = r.inside > 0.0
		if lights.visible:
			for l in lights.get_children():
				if l is Light3D:
					(l as Light3D).light_energy = float(l.get_meta("power")) * r.inside * float(r.get("dim", 1.0))
					if l is SpotLight3D and l.shadow_enabled != shadows:
						l.shadow_enabled = shadows
