class_name WorldBuilder
extends RefCounted
## Construit le décor 3D d'une zone à partir de ses données.

const CURB := 0.15
const C := preload("res://scripts/render/palette.gd")

var _kit := MeshKit.new()
## Halo au sol sous chaque réverbère, la nuit.
var _pools: Array[Vector2] = []
## Matériaux qui brillent la nuit (lus par render/sky_light.gd).
var glow_materials: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()
var _world: ZoneWorld
var root := Node3D.new()
var water: MeshInstance3D
## Toutes les étendues d'eau (elles ondulent doucement).
var waters: Array[MeshInstance3D] = []
## Intérieurs : {interior, fade: Node3D, mats: Array[StandardMaterial3D], opacity: float}
var interiors: Array[Dictionary] = []
## Herbe spontanée de chaque quartier : maillage à part, sans ombre, masqué en qualité basse.
var grass_meshes: Array[MeshInstance3D] = []
## Style du quartier en cours de construction (choix des essences d'arbres).
var _style := ""

## Essences d'arbres par style de quartier : [famille, poids].
const TREES_BY_STYLE := {
	"panier": [["tree_plane", 5], ["tree_olive", 3], ["tree_cypress", 2]],
	"port": [["tree_plane", 8], ["tree_pine", 2]],
	"biscuit": [["tree_plane", 7], ["tree_olive", 3]],
	"plage": [["tree_pine", 7], ["tree_olive", 3]],
	"pralines": [["tree_cypress", 4], ["tree_pine", 3], ["tree_olive", 3]],
}


func _init(world: ZoneWorld) -> void:
	_world = world
	_rng.seed = 42
	root.name = "Decor"


static func static_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = false
	m.roughness = 0.9
	m.metallic_specular = 0.2
	return m


func build() -> Node3D:
	var z := _world.zone
	var cells := ZoneWorld.districts_of(z)
	# Chaque élément va dans le maillage de son quartier : un maillage par quartier,
	# que le moteur n'affiche pas quand il est hors de l'écran (fluide sur téléphone).
	var buckets := []
	for i in cells.size():
		buckets.append({"roads": [], "crossings": [], "ground": [], "buildings": [], "props": [], "rentals": [], "interiors": [], "chop": []})
	var put := func(key: String, item: Variant, p: Vector2) -> void:
		buckets[ZoneWorld.district_index(z, p)][key].append(item)
	for r in z.roads:
		put.call("roads", r, Vector2(r.x + r.w / 2.0, r.y + r.h / 2.0))
	for pair in _world.crossings:
		put.call("crossings", pair, (pair[0] + pair[1]) / 2.0)
	for g in z.ground:
		put.call("ground", g, Vector2(g.x + g.w / 2.0, g.y + g.h / 2.0))
	for bd in z.buildings:
		put.call("buildings", bd, Vector2(bd.x + bd.w / 2.0, bd.y + bd.h / 2.0))
	for p in z.props:
		put.call("props", p, Vector2(p.x, p.y))
	for st in z.get("rentals", []):
		put.call("rentals", st, Vector2(st.x, st.y))
	for it in _world.interiors:
		put.call("interiors", it, Vector2(it.def.x + it.def.w / 2.0, it.def.y + it.def.h / 2.0))
	if z.has("chop_shop"):
		put.call("chop", z.chop_shop, Vector2(z.chop_shop.x, z.chop_shop.y))
	var decor := ShaderMaterial.new()
	decor.shader = DECOR_SHADER
	glow_materials.append(decor)
	var city := CityBuilder.new(_world)
	for i in cells.size():
		_kit = MeshKit.new()
		var d: Dictionary = cells[i]
		var bk: Dictionary = buckets[i]
		var rect := Rect2(d.x, d.y, d.w, d.h)
		_style = String(d.get("style", ""))
		if int(d.get("format", 1)) == 2 and _world.terrain.active():
			# Quartier en courbes : sol en relief, rues, quais.
			city.kit = _kit
			city.ground(rect, ZoneWorld.neighbours(z, d))
			city.streets(rect)
			city.junctions(rect)
			city.shores(rect)
			# Végétation spontanée : touffes d'herbe, fleurs et buissons dans les jardins et sur les talus.
			var decor_kit := _kit
			_kit = MeshKit.new()
			for spot in city.grass_spots(rect):
				var at: Vector3 = spot[0]
				var roll := absi(hash(Vector2(at.x, at.z))) % 100
				if spot[1] == "dry":
					_plant("tuft_dry", at.x, at.y, at.z, 1.1)
				elif roll < 4 and not _world.blocked(Vector2(at.x, at.z), 1.0):
					_plant("bush", at.x, at.y, at.z, 0.8)
				elif roll < 14:
					_plant("flowers", at.x, at.y, at.z, 1.2)
				else:
					_plant("tuft", at.x, at.y, at.z, 1.15)
			if not _kit.is_empty():
				var grass := MeshInstance3D.new()
				grass.name = "Herbe_%s" % d.id
				grass.mesh = _kit.build()
				grass.material_override = decor
				grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(grass)
				grass_meshes.append(grass)
			_kit = decor_kit
		else:
			_board(rect, ZoneWorld.neighbours(z, d))
		for r in bk.roads:
			_road_marks(r)
		for pair in bk.crossings:
			_lift((pair[0] + pair[1]) / 2.0)
			_crossing(pair)
		_unlift()
		for g in bk.ground:
			_ground(g)
		for bd in bk.buildings:
			_place_building(bd)
		for p in bk.props:
			_lift(Vector2(p.x, p.y), Terrain.WATER - CURB if p.type == "boat" else NAN)
			_prop(p)
		_unlift()
		for st in bk.rentals:
			_lift(Vector2(st.x, st.y))
			_station(st)
		_unlift()
		for it in bk.interiors:
			var dd: Dictionary = it.def
			var at: Vector2 = it.door_outside
			_lift(at)
			var entry := _interior(it)
			(entry.fade as Node3D).position.y = _world.relief_at(at)
			interiors.append(entry)
		_unlift()
		for g in bk.chop:
			_lift(Vector2(g.x + g.w / 2.0, g.y + 0.5))
			_chop_shop(g)
			for ch in root.get_children():
				if ch is Label3D and ch.text == g.sign:
					ch.position.y += _world.relief_at(Vector2(g.x + g.w / 2.0, g.y + 0.5))
		_unlift()
		var mesh := MeshInstance3D.new()
		mesh.name = "Decor_%s" % d.id
		mesh.mesh = _kit.build()
		mesh.material_override = decor
		root.add_child(mesh)
	if not _pools.is_empty():
		root.add_child(_pool_mesh())
	if _world.terrain.active():
		root.add_child(_sea(_world.terrain.bounds.grow(-6.0)))
	return root


## La mer des quartiers en relief : un seul plan au niveau de l'eau ; la terre le recouvre.
func _sea(r: Rect2) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = r.size
	var sea := MeshInstance3D.new()
	sea.name = "Mer"
	sea.mesh = plane
	var m := StandardMaterial3D.new()
	# En mode navigateur, les surfaces transparentes ressortent trop claires : on passe la teinte en linéaire.
	m.albedo_color = Color(C.WATER.srgb_to_linear(), 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Reflet discret : une vraie mer vue d'en haut reste sombre, sans grosse tache de soleil.
	m.roughness = 0.65
	m.metallic_specular = 0.25
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	sea.material_override = m
	sea.position = Vector3(r.get_center().x, Terrain.WATER, r.get_center().y)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waters.append(sea)
	if water == null:
		water = sea
	return sea


## Ce qui est ajouté ensuite est posé sur le relief en p (rien ne change dans les quartiers plats).
func _lift(p: Vector2, h := NAN) -> void:
	var y := _world.relief_at(p) if is_nan(h) else h
	_kit.frame = Transform3D(Basis(), Vector3(0, y, 0))
	_kit.ground = y


func _unlift() -> void:
	_kit.frame = Transform3D.IDENTITY
	_kit.ground = 0.0


## Le plateau de la maquette sous un quartier ; il déborde un peu sur les côtés sans voisin.
func _board(r: Rect2, near: Dictionary) -> void:
	var pad := 4.0
	var x0 := r.position.x - (0.0 if near.w else pad)
	var x1 := r.end.x + (0.0 if near.e else pad)
	var y0 := r.position.y - (0.0 if near.n else pad)
	var y1 := r.end.y + (0.0 if near.s else pad)
	var cx := (x0 + x1) / 2.0
	var cz := (y0 + y1) / 2.0
	_kit.box(cx, -3.1, cz, x1 - x0, 3, y1 - y0, C.BOARD_EDGE, 0.0 if near.values().has(true) else 0.8)
	_kit.pattern = P.asphalt
	_kit.box(cx, -0.05, cz, x1 - x0 - (0.0 if near.w or near.e else 0.4), 0.05, y1 - y0 - (0.0 if near.n or near.s else 0.4), C.ASPHALT)
	_kit.pattern = P.plain


## Pointillés au milieu d'une rue.
func _road_marks(r: Dictionary) -> void:
	if r.dir == "h":
		var x: float = r.x + 1
		while x < r.x + r.w - 1:
			_kit.box(x + 0.75, 0, r.y + r.h / 2.0, 1.5, 0.02, 0.18, C.MARKING)
			x += 3
	else:
		var y: float = r.y + 1
		while y < r.y + r.h - 1:
			_kit.box(r.x + r.w / 2.0, 0, y + 0.75, 0.18, 0.02, 1.5, C.MARKING)
			y += 3


## Passage piéton : bandes là où le chemin traverse la chaussée.
func _crossing(pair: Array) -> void:
	var a: Vector2 = pair[0]
	var b: Vector2 = pair[1]
	var ang := (b - a).angle()
	var d := 0.3
	while d < a.distance_to(b):
		var p := a + Vector2.from_angle(ang) * d
		if not _world.is_sidewalk(p):
			_kit.box(p.x, 0, p.y, 0.4, 0.02, 2.4, C.MARKING, 0.0, -ang)
		d += 0.75


const DECOR_SHADER := preload("res://scripts/render/decor.gdshader")
const P := MeshKit.PATTERN
const POOL_SHADER := preload("res://scripts/render/lamp_pool.gdshader")


## Halos des réverbères : un carré par réverbère, dessiné en un seul maillage.
func _pool_mesh() -> MeshInstance3D:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var r := 4.2
	for p in _pools:
		var y := _world.ground_at(p) + 0.03
		var a := Vector3(p.x - r, y, p.y - r)
		var b := Vector3(p.x + r, y, p.y - r)
		var c := Vector3(p.x + r, y, p.y + r)
		var d := Vector3(p.x - r, y, p.y + r)
		verts.append_array([a, b, c, a, c, d])
		uvs.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "HalosReverberes"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = POOL_SHADER
	mi.material_override = m
	glow_materials.append(m)
	return mi


## Garage clandestin : rideau de fer et enseigne sur la façade, aire peinte où se garer.
func _chop_shop(g: Dictionary) -> void:
	# L'aire : sol plus clair, bordure à rayures roses et jaunes.
	var cx: float = g.x + g.w / 2.0
	var cz: float = g.y + g.h / 2.0
	_kit.box(cx, 0.0, cz, g.w, 0.025, g.h, Color("#b5b0a7"))
	var t := 0.0
	var i := 0
	while t < g.w:
		var col := C.FLOWERS[0] if i % 2 == 0 else C.FLOWERS[1]
		_kit.box(g.x + t + 0.5, 0.0, g.y + 0.2, 1.0, 0.035, 0.4, col)
		_kit.box(g.x + t + 0.5, 0.0, g.y + g.h - 0.2, 1.0, 0.035, 0.4, col)
		t += 1.0
		i += 1
	# Rideau de fer (sur la façade sud du bâtiment derrière le garagiste).
	var face := 49.5
	for b in _world.zone.buildings:
		if Rect2(b.x, b.y, b.w, b.h).has_point(Vector2(g.door.x + 0.5, g.keeper.y - 1.0)):
			face = b.y + b.h
	var dx: float = g.door.x + g.door.w / 2.0
	_kit.box(dx, CURB, face + 0.06, g.door.w, 3.0, 0.14, Color("#9a9a96"), 0.04)
	var y := CURB + 0.3
	while y < CURB + 3.0:
		_kit.box(dx, y, face + 0.14, g.door.w - 0.2, 0.05, 0.04, Color("#7f7f7b"))
		y += 0.35
	# Enseigne
	_kit.box(dx, CURB + 3.25, face + 0.12, g.door.w * 0.8, 0.8, 0.16, Color("#3e434b"), 0.08)
	var label := Label3D.new()
	label.text = g.sign
	label.font_size = 96
	label.pixel_size = 0.0055
	label.modulate = Color("#ffe08a")
	label.outline_size = 0
	label.position = Vector3(dx, CURB + 3.65, face + 0.22)
	root.add_child(label)


func _ground(g: Dictionary) -> void:
	var cx: float = g.x + g.w / 2.0
	var cz: float = g.y + g.h / 2.0
	if g.kind == "water":
		_kit.box(cx, -2.9, cz, g.w, 2.2, g.h, C.WATER_DEEP)
		var plane := PlaneMesh.new()
		plane.size = Vector2(g.w, g.h)
		water = MeshInstance3D.new()
		water.mesh = plane
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(C.WATER.srgb_to_linear(), 0.92)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.65
		m.metallic_specular = 0.25
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		water.material_override = m
		water.position = Vector3(cx, -0.55, cz)
		root.add_child(water)
		waters.append(water)
		if g.get("shore", "") == "beach":
			# Plage : le sable descend en pente douce dans l'eau, avec un liseré d'écume.
			_kit.box(cx, -1.2, g.y + 0.6, g.w, 1.35, 1.6, C.SAND_WET, 0.6)
			_kit.box(cx, -0.5, g.y + 1.6, g.w, 0.04, 0.35, C.FOAM, 0.15)
			return
		# Mur du quai et garde-corps le long du bord nord
		_kit.box(cx, -0.9, g.y + 0.25, g.w, 0.9 + CURB, 0.5, C.QUAY_WALL)
		var x: float = g.x + 1
		while x < g.x + g.w:
			_kit.cylinder(x, CURB, g.y - 0.15, 0.06, 0.06, 0.9, C.RAILING, 6)
			x += 2
		_kit.box(cx, CURB + 0.85, g.y - 0.15, g.w - 1, 0.1, 0.12, C.RAILING, 0.04)
		return
	if g.kind == "grass":
		# Pelouse bordée : herbe, touffes et quelques fleurs.
		_kit.box(cx, -0.2, cz, g.w, 0.2 + CURB, g.h, C.CURB_SIDE, 0.12)
		_kit.pattern = P.grass
		_kit.box(cx, CURB - 0.02, cz, g.w - 0.3, 0.05, g.h - 0.3, C.GRASS)
		_kit.pattern = P.plain
		for k in int(g.w * g.h * 0.35):
			_plant("tuft", g.x + 0.4 + _rng.randf() * (g.w - 0.8), CURB, g.y + 0.4 + _rng.randf() * (g.h - 0.8))
		for k in int(g.w * g.h * 0.06):
			_plant("flowers", g.x + 0.5 + _rng.randf() * (g.w - 1.0), CURB, g.y + 0.5 + _rng.randf() * (g.h - 1.0))
		return
	if g.kind == "sand":
		_kit.box(cx, -0.25, cz, g.w, 0.25 + CURB, g.h, C.SAND_WET, 0.3)
		_kit.box(cx, CURB - 0.03, cz, g.w - 0.2, 0.04, g.h - 0.2, C.SAND)
		# Petits creux, coquillages et galets.
		for k in int(g.w * g.h * 0.05):
			var sx: float = g.x + 0.5 + _rng.randf() * (g.w - 1.0)
			var sz: float = g.y + 0.5 + _rng.randf() * (g.h - 1.0)
			_kit.sphere(sx, CURB, sz, 0.06 + _rng.randf() * 0.06, [C.SAND_WET, C.WHITE, Color("#d8c3b4")][_rng.randi() % 3], 0.5, 6)
		return
	if g.kind == "court":
		_kit.box(cx, -0.2, cz, g.w, 0.2 + CURB, g.h, C.CURB_SIDE, 0.12)
		_kit.box(cx, CURB - 0.02, cz, g.w - 0.3, 0.04, g.h - 0.3, Color(g.get("color", C.COURT)))
		var lw := 0.12
		for side in [[cx, g.y + 1.0, g.w - 2.0, lw], [cx, g.y + g.h - 1.0, g.w - 2.0, lw], [g.x + 1.0, cz, lw, g.h - 2.0], [g.x + g.w - 1.0, cz, lw, g.h - 2.0], [cx, cz, g.w - 2.0, lw]]:
			_kit.box(side[0], CURB + 0.01, side[1], side[2], 0.02, side[3], C.COURT_LINE)
		_kit.cylinder(cx, CURB + 0.01, cz, 1.8, 1.8, 0.02, C.COURT_LINE, 24)
		_kit.cylinder(cx, CURB + 0.02, cz, 1.65, 1.65, 0.02, Color(g.get("color", C.COURT)), 24)
		return
	if g.kind == "boardwalk":
		_kit.box(cx, -0.25, cz, g.w, 0.25 + CURB, g.h, C.WOOD_DARK, 0.05)
		_kit.pattern = P.wood
		_kit.box(cx, CURB - 0.02, cz, g.w - 0.1, 0.05, g.h - 0.1, C.WOOD)
		_kit.pattern = P.plain
		return
	var color: Color = C.PLAZA if g.kind == "plaza" else C.SIDEWALK
	_kit.box(cx, -0.2, cz, g.w, 0.2 + CURB, g.h, C.CURB_SIDE, 0.12)
	_kit.pattern = P.cobble if g.kind == "plaza" else P.paving
	_kit.box(cx, CURB - 0.02, cz, g.w - 0.3, 0.03, g.h - 0.3, color)
	_kit.pattern = P.plain
	if g.kind == "plaza":
		# Dallage clair en rosace
		_kit.cylinder(cx, CURB, cz, 6.5, 6.5, 0.02, C.PLAZA_TILE, 32)
		for i in 4:
			var a := i * PI / 2
			var len: float = g.w / 2.0 - 6.5
			_kit.box(cx + cos(a) * (g.w / 2.0 + 6.5) / 2, CURB + 0.0, cz + sin(a) * (g.h / 2.0 + 6.5) / 2,
				1.6, 0.025, len, C.PLAZA_TILE, 0.0, -a + PI / 2)


static func shade(c: Variant, k: float) -> Color:
	var col: Color = c if c is Color else Color(c)
	return Color.from_hsv(col.h, col.s, clampf(col.v * k, 0, 1))


## Fenêtres et porte sur une façade.
func _facade(b: Dictionary, side: String, door: bool, accent: Color) -> void:
	var horizontal := side == "n" or side == "s"
	var length: float = b.w if horizontal else b.h
	var pos := func(t: float, dz: float) -> Array:
		match side:
			"s": return [b.x + t, b.y + b.h + dz, 0.0]
			"n": return [b.x + t, b.y - dz, PI]
			"e": return [b.x + b.w + dz, b.y + t, PI / 2]
			_: return [b.x - dz, b.y + t, -PI / 2]
	var floors := maxi(1, floori((b.height - 0.8) / 2.6))
	var cols := maxi(1, floori((length - 1) / 2.4))
	var step := length / cols
	var door_col := floori(cols / 2.0) if door else -1
	var out := 0.06
	var shutters: bool = b.get("shutters", absi(hash(b.id)) % 2 == 0)
	var balcony: bool = absi(hash(b.id + side)) % 3 == 0
	var shutter_color: Color = [Color("#6f8a6a"), Color("#7f93a3"), Color("#b9b6ad"), Color("#8a6a4f"), Color("#9aab8c")][absi(hash(b.id)) % 5]
	# Maisons générées (des dizaines) : mêmes façades, en formes simples (moins de triangles).
	var lite: bool = b.get("generated", false)
	var rb := func(w: float, h: float, d: float, r: float, seg := 1) -> Array:
		return MeshKit.rounded_box(w, h, d, 0.0 if lite else r, seg)
	for f in floors:
		for c in cols:
			var t := step * (c + 0.5)
			if f == 0 and c == door_col:
				var p: Array = pos.call(t, out)
				_kit.shape(rb.call(1.25, 2.25, 0.16, 0.06), Vector3(p[0], CURB + 1.12, p[1]), C.WINDOW_FRAME, Vector3(0, p[2], 0))
				p = pos.call(t, out + 0.05)
				_kit.shape(rb.call(1.0, 2.0, 0.14, 0.08), Vector3(p[0], CURB + 1.05, p[1]), C.DOOR, Vector3(0, p[2], 0))
				p = pos.call(t, out + 0.45)
				_kit.shape(rb.call(1.7, 0.14, 0.9, 0.06), Vector3(p[0], CURB + 2.45, p[1]), accent, Vector3(0, p[2], 0))
				continue
			var y := CURB + 1.5 + f * 2.6
			if y + 0.7 > b.height:
				continue
			var p: Array = pos.call(t, out)
			_kit.shape(rb.call(1.05, 1.3, 0.14, 0.07, 1), Vector3(p[0], y, p[1]), C.WINDOW_FRAME, Vector3(0, p[2], 0))
			p = pos.call(t, out + 0.05)
			# Un peu plus d'une fenêtre sur deux s'allume le soir.
			_kit.glow = 1.0 if _rng.randf() < 0.55 else 0.0
			_kit.shape(rb.call(0.8, 1.05, 0.12, 0.06, 1), Vector3(p[0], y + 0.02, p[1]), C.WINDOW_GLASS, Vector3(0, p[2], 0))
			_kit.glow = 0.0
			# Volets de couleur de part et d'autre, une maison sur deux.
			if shutters:
				for sx in [-0.62, 0.62]:
					var q: Array = pos.call(t + sx, out + 0.04)
					_kit.shape(rb.call(0.34, 1.12, 0.08, 0.04, 1), Vector3(q[0], y + 0.02, q[1]), shutter_color, Vector3(0, q[2], 0))
			# Balconnet en fer forgé au premier étage.
			if f == 1 and balcony:
				var q: Array = pos.call(t, out + 0.35)
				_kit.shape(rb.call(1.4, 0.1, 0.6, 0.03, 1), Vector3(q[0], y - 0.62, q[1]), C.STONE, Vector3(0, q[2], 0))
				q = pos.call(t, out + 0.62)
				_kit.shape(rb.call(1.4, 0.5, 0.05, 0.02, 1), Vector3(q[0], y - 0.32, q[1]), C.METAL, Vector3(0, q[2], 0))
			if (c + f) % 3 == 1 and not lite:
				p = pos.call(t, out + 0.18)
				_kit.shape(rb.call(1.0, 0.22, 0.32, 0.08, 1), Vector3(p[0], y - 0.72, p[1]), C.WOOD_DARK, Vector3(0, p[2], 0))
				_kit.shape(rb.call(0.9, 0.18, 0.26, 0.08, 1), Vector3(p[0], y - 0.52, p[1]), accent, Vector3(0, p[2], 0))


## Pose une maison : tournée le long de sa rue s'il le faut, sur le relief, avec un soubassement
## de pierre jusqu'au point le plus bas du terrain.
func _place_building(b: Dictionary) -> void:
	var c := Vector2(b.cx, b.cy) if b.has("cx") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
	if not _world.is_curved(c):
		_building(b)
		return
	var rot := deg_to_rad(float(b.get("rot", 0.0)))
	var off: Vector2 = {"s": Vector2(0, b.h / 2.0 + 0.6), "n": Vector2(0, -b.h / 2.0 - 0.6),
		"e": Vector2(b.w / 2.0 + 0.6, 0), "w": Vector2(-b.w / 2.0 - 0.6, 0)}.get(String(b.get("door", "s")), Vector2.ZERO)
	var lift := _world.relief_at(c + off.rotated(rot))
	var lo := lift
	for p in CityGen.building_poly(b):
		lo = minf(lo, _world.relief_at(p))
	var local := b.duplicate()
	local.x = c.x - b.w / 2.0
	local.y = c.y - b.h / 2.0
	_kit.frame = Transform3D(Basis(Vector3.UP, -rot), Vector3(c.x, lift, c.y)) * Transform3D(Basis(), Vector3(-c.x, 0, -c.y))
	_kit.ground = lo
	if lo < lift - 0.05:
		_kit.pattern = P.stone
		_kit.box(c.x, lo - lift - 0.4, c.y, b.w + 0.3, lift - lo + 0.5, b.h + 0.3, Color("#e3d6c6"))
		_kit.pattern = P.plain
	_building(local)
	_unlift()


func _building(b: Dictionary) -> void:
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	var color := Color(b.color)
	var roof_color := Color(b.roof_color)
	_kit.pattern = P.plaster
	_kit.box(cx, 0, cz, b.w + 0.2, 0.6, b.h + 0.2, shade(color, 0.82), 0.12)
	_kit.box(cx, 0.1, cz, b.w, b.height - 0.1, b.h, color, 0.28)
	# Bandeau d'étage et corniche : la façade se lit en étages, comme une vraie maison.
	_kit.pattern = P.plain
	if b.height > 5.5:
		_kit.box(cx, 2.55, cz, b.w + 0.14, 0.16, b.h + 0.14, shade(color, 1.08), 0.05)
	_kit.box(cx, b.height - 0.3, cz, b.w + 0.24, 0.3, b.h + 0.24, shade(color, 1.1), 0.08)
	for side in ["n", "s", "e", "w"]:
		_facade(b, side, b.get("door", "") == side, roof_color)
	var top: float = b.height
	var over := 0.35
	match b.roof:
		"gable":
			var along_x: bool = b.w >= b.h
			var length: float = (b.w if along_x else b.h) + over * 2
			var width: float = (b.h if along_x else b.w) + over * 2
			var h := minf(3.2, width * 0.42)
			_kit.pattern = P.roof
			_kit.shape(MeshKit.gable_arrays(length, width, h), Vector3(cx, top, cz), roof_color, Vector3(0, 0.0 if along_x else PI / 2, 0))
			_kit.pattern = P.plaster
			if _rng.randf() < 0.6:
				_kit.box(cx + (b.w * 0.25 if along_x else 0.0), top + h * 0.3, cz + (0.0 if along_x else b.h * 0.25), 0.7, 1.4, 0.7, shade(color, 0.8), 0.1)
		"spire":
			var r := minf(b.w, b.h) * 0.62
			_kit.pattern = P.roof
			_kit.cylinder(cx, top, cz, 0.0, r, r * 3.2, roof_color, 8)
			_kit.pattern = P.plain
			_kit.sphere(cx, top + r * 3.2 + 0.15, cz, 0.18, Color("#ffd25e"), 1, 8)
		"hip":
			var h := minf(3.4, minf(b.w, b.h) * 0.45)
			_kit.pattern = P.roof
			_kit.shape(MeshKit.hip_arrays(b.w + over * 2, b.h + over * 2, h), Vector3(cx, top, cz), roof_color)
			_kit.pattern = P.plain
		_:
			_kit.box(cx, top - 0.05, cz, b.w + 0.3, 0.35, b.h + 0.3, roof_color, 0.12)
			_kit.box(cx, top + 0.3, cz, b.w - 0.6, 0.05, b.h - 0.6, shade(roof_color, 1.12))
			_kit.box(cx + b.w * 0.2, top + 0.3, cz - b.h * 0.15, 1.6, 1.0, 1.2, C.STONE, 0.15)
			_kit.cylinder(cx - b.w * 0.22, top + 0.3, cz + b.h * 0.1, 0.6, 0.6, 1.4, shade(roof_color, 0.9), 12)
			# Toit-terrasse : quelques bacs de plantes.
			for k in 3:
				PlantKit.place(_kit, "planter_0", Vector3(cx - b.w * 0.3 + k * 0.9, top + 0.3, cz + b.h * 0.32), k * 1.7, Vector3.ONE * 0.8)


## Arbre modelé dans Blender : essence choisie selon le quartier (ou imposée), taille et teinte variées.
func _tree(x: float, z: float, species := "") -> void:
	var h := absi(hash(Vector2(snappedf(x, 0.01), snappedf(z, 0.01))))
	if species == "":
		var table: Array = TREES_BY_STYLE.get(_style, [["tree_plane", 1]])
		var total := 0
		for e in table:
			total += int(e[1])
		var pick := h % total
		for e in table:
			pick -= int(e[1])
			if pick < 0:
				species = e[0]
				break
	var names := PlantKit.variants(species)
	if names.is_empty():
		return
	var s := 0.88 + float((h / 7) % 100) / 100.0 * 0.3
	var tint := 0.9 + float((h / 13) % 100) / 100.0 * 0.2
	PlantKit.place(_kit, names[(h / 3) % names.size()], Vector3(x, CURB, z), float(h % 628) / 100.0, Vector3.ONE * s, tint)


## Plante basse (buisson, touffe, fleurs) d'une famille, variante et orientation tirées de la position.
func _plant(family: String, x: float, y: float, z: float, scale := 1.0) -> void:
	var names := PlantKit.variants(family)
	if names.is_empty():
		return
	var h := absi(hash(Vector2(snappedf(x, 0.01), snappedf(z, 0.01))))
	PlantKit.place(_kit, names[h % names.size()], Vector3(x, y, z), float(h % 628) / 100.0, Vector3.ONE * scale * (0.85 + float((h / 11) % 30) / 100.0), 0.92 + float((h / 5) % 16) / 100.0)


## Station de libre-service : bande au sol, arceau par place, borne à la couleur de la flotte.
func _station(st: Dictionary) -> void:
	const VEHICLES := preload("res://data/vehicles.gd")
	var a := deg_to_rad(float(st.get("rot", 0.0)))
	var axis := Vector2(cos(a), sin(a))
	var n := int(st.get("count", 4))
	var half := (n - 1) / 2.0 * Rentals.SPACING
	var color := Color(VEHICLES.RENTAL[st.kind].color)
	var c := Vector2(st.x, st.y)
	var y0 := CURB if _world.is_sidewalk(c) else 0.0
	_kit.box(c.x, y0, c.y, half * 2.0 + 0.9, 0.03, 1.9, Color("#77777a"), 0.1, -a)
	for s in Rentals.slots(st):
		var p := Vector2(s.x, s.y) + Vector2.from_angle(a + PI / 2.0) * 0.62
		_kit.box(p.x, y0, p.y, 0.06, 0.6, 0.5, C.METAL, 0.03, -a)
	# La borne, au bout de la rangée.
	var t := c + axis * (half + 0.75)
	_kit.box(t.x, y0, t.y, 0.32, 1.55, 0.22, color, 0.08, -a)
	_kit.glow = 0.7
	_kit.box(t.x, y0 + 1.0, t.y, 0.34, 0.4, 0.18, C.WHITE, 0.04, -a)
	_kit.glow = 0.0


func _prop(p: Dictionary) -> void:
	var ry := -deg_to_rad(p.get("rot", 0.0))
	var px: float = p.x
	var pz: float = p.y
	# Position d'un point exprimé dans le repère de l'objet.
	var local := func(lx: float, lz: float) -> Vector3:
		return Vector3(px + lx * cos(ry) + lz * sin(ry), 0, pz - lx * sin(ry) + lz * cos(ry))
	var rot := Vector3(0, ry, 0)
	var accent := Color(p.get("color", C.CORAL))
	match p.type:
		"tree":
			_tree(px, pz, String(p.get("species", "")))
		"lamp":
			_kit.cylinder(px, CURB, pz, 0.22, 0.26, 0.3, C.METAL, 10)
			_kit.cylinder(px, CURB, pz, 0.07, 0.09, 3.6, C.METAL, 8)
			_kit.glow = 1.0
			_kit.sphere(px, CURB + 3.75, pz, 0.32, C.LAMP_GLOW, 1, 12)
			_kit.glow = 0.0
			_pools.append(Vector2(px, pz))
			_kit.cylinder(px, CURB + 3.95, pz, 0.05, 0.36, 0.22, C.METAL, 10)
		"bench":
			for lx in [-0.75, 0.75]:
				var l: Vector3 = local.call(lx, 0.0)
				_kit.shape(MeshKit.rounded_box(0.12, 0.45, 0.5, 0.03, 1), l + Vector3(0, CURB + 0.22, 0), C.METAL, rot)
			_kit.pattern = P.wood
			_kit.shape(MeshKit.rounded_box(1.8, 0.1, 0.55, 0.04), local.call(0.0, 0.0) + Vector3(0, CURB + 0.48, 0), C.WOOD, rot)
			_kit.shape(MeshKit.rounded_box(1.8, 0.45, 0.08, 0.04), local.call(0.0, -0.27) + Vector3(0, CURB + 0.8, 0), C.WOOD, rot)
			_kit.pattern = P.plain
		"fountain":
			var r: float = p.get("size", 3.0)
			_kit.cylinder(px, CURB, pz, r, r + 0.15, 0.6, C.STONE, 32)
			_kit.cylinder(px, CURB + 0.6, pz, r - 0.25, r - 0.25, 0.02, C.WATER, 32)
			_kit.cylinder(px, CURB, pz, 0.45, 0.6, 1.8, C.STONE, 16)
			_kit.cylinder(px, CURB + 1.8, pz, 1.1, 0.4, 0.35, C.STONE, 20)
			_kit.sphere(px, CURB + 2.35, pz, 0.45, C.WATER, 1.3, 14)
			_kit.sphere(px, CURB + 2.9, pz, 0.22, C.WHITE, 1, 10)
		"flowerbed":
			var r: float = p.get("size", 1.0)
			_kit.cylinder(px, CURB, pz, r, r, 0.4, C.STONE, 18)
			_kit.cylinder(px, CURB + 0.4, pz, r - 0.12, r - 0.12, 0.04, Color("#a3876c"), 18)
			_plant("bush", px, CURB + 0.42, pz, r * 0.55)
			for i in 9:
				var a := i / 9.0 * TAU + _rng.randf()
				var d := 0.35 + _rng.randf() * (r - 0.5)
				_plant("flowers", px + cos(a) * d, CURB + 0.42, pz + sin(a) * d, 1.3)
		"stall":
			for c in [[-1.1, -0.7], [1.1, -0.7], [-1.1, 0.7], [1.1, 0.7]]:
				var l: Vector3 = local.call(c[0], c[1])
				_kit.cylinder(l.x, CURB, l.z, 0.05, 0.05, 2.2, C.WOOD_DARK, 6)
			_kit.shape(MeshKit.rounded_box(2.4, 0.7, 1.4, 0.08), local.call(0.0, 0.0) + Vector3(0, CURB + 0.6, 0), C.WOOD, rot)
			for i in 6:
				_kit.shape(MeshKit.rounded_box(0.4, 0.12, 1.8, 0.05, 1), local.call(-1.0 + i * 0.4, 0.0) + Vector3(0, CURB + 2.25, 0), C.WHITE if i % 2 else accent, rot)
			var fruits := [Color("#ff8a7a"), Color("#ffd25e"), Color("#9ad97e"), Color("#ffa95e")]
			for i in 8:
				var l: Vector3 = local.call(-0.9 + (i % 4) * 0.6, -0.3 if i < 4 else 0.3)
				_kit.sphere(l.x, CURB + 1.08, l.z, 0.17, fruits[_rng.randi() % 4], 1, 8)
		"bus_stop":
			_kit.shape(MeshKit.rounded_box(3, 2.1, 0.12, 0.05, 1), local.call(0.0, -0.35) + Vector3(0, CURB + 1.15, 0), C.GLASS, rot)
			_kit.shape(MeshKit.rounded_box(3.3, 0.14, 1.3, 0.06), local.call(0.0, 0.1) + Vector3(0, CURB + 2.3, 0), C.METAL, rot)
			for lx in [-1.5, 1.5]:
				var l: Vector3 = local.call(lx, -0.35)
				_kit.cylinder(l.x, CURB, l.z, 0.06, 0.06, 2.3, C.METAL, 6)
			_kit.shape(MeshKit.rounded_box(2.2, 0.1, 0.4, 0.04), local.call(0.0, -0.12) + Vector3(0, CURB + 0.5, 0), C.WOOD, rot)
			var s: Vector3 = local.call(1.9, 0.2)
			_kit.cylinder(s.x, CURB, s.z, 0.05, 0.05, 2.6, C.METAL, 6)
			_kit.shape(MeshKit.cylinder_arrays(0.4, 0.4, 0.08, 16), s + Vector3(0, CURB + 2.7, 0), Color("#ffd25e"), Vector3(PI / 2, ry, 0))
		"barrier":
			var size: float = p.get("size", 4.0)
			var n := maxi(2, roundi(size / 0.8))
			for i in n:
				var l: Vector3 = local.call(-size / 2 + (i + 0.5) * (size / n), 0.0)
				_kit.shape(MeshKit.rounded_box(size / n - 0.02, 0.35, 0.12, 0.04, 1), l + Vector3(0, 0.75, 0), C.WHITE if i % 2 else C.CORAL, rot)
			for lx in [-size / 2 + 0.2, size / 2 - 0.2, 0.0]:
				_kit.shape(MeshKit.rounded_box(0.12, 1.0, 0.5, 0.04, 1), local.call(lx, 0.0) + Vector3(0, 0.5, 0), C.METAL, rot)
		"container":
			# Conteneur de port : caisse rainurée, portes au bout.
			_kit.shape(MeshKit.rounded_box(6.0, 2.6, 2.5, 0.08, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 1.3, 0), accent, rot)
			for i in 9:
				var lx := -2.6 + i * 0.65
				for side in [-1.27, 1.27]:
					_kit.shape(MeshKit.rounded_box(0.14, 2.3, 0.06, 0.02, 1), local.call(lx, side) + Vector3(0, CURB + 1.3, 0), shade(accent, 0.85), rot)
			_kit.shape(MeshKit.rounded_box(0.06, 2.4, 2.3, 0.02, 1), local.call(3.02, 0.0) + Vector3(0, CURB + 1.3, 0), shade(accent, 0.75), rot)
		"crates":
			for k in 3:
				var off: Vector2 = [Vector2(-0.4, -0.35), Vector2(0.4, 0.3), Vector2(-0.1, 0.1)][k]
				var y0 := CURB + (0.0 if k < 2 else 0.7)
				_kit.shape(MeshKit.rounded_box(0.75, 0.7, 0.75, 0.05, 1), local.call(off.x, off.y) + Vector3(0, y0 + 0.35, 0), shade(accent, 1.0 - k * 0.08), rot)
		"bush":
			var r: float = p.get("size", 0.7)
			if p.has("color"):
				# Buisson fleuri : bougainvillier (couleur vive) ou laurier blanc (couleur claire).
				var fam := "bush_flower_1" if accent.get_luminance() > 0.6 else "bush_flower_0"
				PlantKit.place(_kit, fam, Vector3(px, CURB, pz), float(absi(hash(Vector2(px, pz))) % 628) / 100.0, Vector3.ONE * r / 0.7)
			else:
				_plant("bush", px, CURB, pz, r / 0.7)
		"hedge":
			# Haie taillée : segments d'un mètre mis bout à bout le long de l'axe de l'objet.
			var size: float = p.get("size", 4.0)
			var n := maxi(1, roundi(size / 0.9))
			for k in n:
				var lx := -size / 2.0 + (k + 0.5) * size / n
				var at: Vector3 = local.call(lx, 0.0)
				PlantKit.place(_kit, "hedge_0", Vector3(at.x, CURB, at.z), ry + (PI if k % 2 else 0.0), Vector3(size / n / 0.9 * 1.05, 1.0, 1.0))
		"planter":
			# Jardinière en pierre avec ses plantes, ou pot en terre cuite.
			_kit.shape(MeshKit.rounded_box(1.2, 0.5, 1.2, 0.08, 1), Vector3(px, CURB + 0.25, pz), C.STONE, rot)
			_plant("bush", px, CURB + 0.45, pz, 0.55)
			for k in 3:
				_plant("flowers", px + cos(k * 2.1) * 0.35, CURB + 0.5, pz + sin(k * 2.1) * 0.35, 1.2)
		"bollard":
			_kit.cylinder(px, CURB, pz, 0.16, 0.2, 0.8, C.METAL, 10)
			_kit.sphere(px, CURB + 0.8, pz, 0.16, C.METAL, 1, 8)
		"palm":
			_tree(px, pz, "palm")
		"parasol":
			_kit.cylinder(px, CURB, pz, 0.04, 0.04, 2.3, C.WHITE, 6)
			for k in 8:
				var a := k * TAU / 8.0
				_kit.shape(MeshKit.cylinder_arrays(0.0, 1.35, 0.45, 3), Vector3(px, CURB + 2.15, pz), C.WHITE if k % 2 else accent, Vector3(0, a, 0), Vector3(1, 1, 1))
			_kit.sphere(px, CURB + 2.4, pz, 0.08, accent, 1, 6)
		"towel":
			_kit.shape(MeshKit.rounded_box(1.8, 0.03, 0.9, 0.02, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.01, 0), accent, rot)
			for lx in [-0.5, 0.0, 0.5]:
				_kit.shape(MeshKit.rounded_box(0.18, 0.035, 0.92, 0.0, 1), local.call(lx, 0.0) + Vector3(0, CURB + 0.012, 0), C.WHITE, rot)
		"lifeguard":
			# Poste de surveillance sur pilotis, rouge et blanc.
			for c in [[-0.8, -0.8], [0.8, -0.8], [-0.8, 0.8], [0.8, 0.8]]:
				var l: Vector3 = local.call(c[0], c[1])
				_kit.cylinder(l.x, CURB, l.z, 0.08, 0.1, 2.2, C.WHITE, 6)
			_kit.shape(MeshKit.rounded_box(2.0, 0.15, 2.0, 0.05, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 2.25, 0), C.WOOD, rot)
			_kit.shape(MeshKit.rounded_box(1.6, 1.2, 1.4, 0.08, 1), local.call(0.0, -0.15) + Vector3(0, CURB + 2.9, 0), Color("#f26d6d"), rot)
			_kit.shape(MeshKit.rounded_box(1.65, 0.25, 1.45, 0.04, 1), local.call(0.0, -0.15) + Vector3(0, CURB + 3.1, 0), C.WHITE, rot)
			_kit.shape(MeshKit.hip_arrays(2.1, 2.0, 0.6), local.call(0.0, -0.1) + Vector3(0, CURB + 3.5, 0), C.WHITE, rot)
			for k in 6:
				_kit.shape(MeshKit.rounded_box(0.9, 0.06, 0.18, 0.02, 1), local.call(0.0, 1.05 + k * 0.22) + Vector3(0, CURB + 2.1 - k * 0.36, 0), C.WOOD, rot)
			_kit.cylinder(local.call(0.85, -0.85).x, CURB + 2.3, local.call(0.85, -0.85).z, 0.03, 0.03, 2.0, C.METAL, 4)
			_kit.shape(MeshKit.rounded_box(0.05, 0.5, 0.8, 0.0, 1), local.call(0.85, -0.45) + Vector3(0, CURB + 4.0, 0), Color("#ffd25e"), rot)
		"volley":
			var size: float = p.get("size", 7.0)
			for lx in [-size / 2.0, size / 2.0]:
				var l: Vector3 = local.call(lx, 0.0)
				_kit.cylinder(l.x, CURB, l.z, 0.06, 0.06, 2.5, C.WHITE, 6)
			_kit.shape(MeshKit.rounded_box(size, 0.7, 0.03, 0.0, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 2.0, 0), Color("#5d5672"), rot)
			_kit.shape(MeshKit.rounded_box(size, 0.08, 0.05, 0.0, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 2.38, 0), C.WHITE, rot)
		"icecream":
			# Triporteur à glaces avec son parasol.
			_kit.shape(MeshKit.rounded_box(1.5, 0.9, 0.85, 0.12, 2), local.call(0.0, 0.0) + Vector3(0, CURB + 0.7, 0), C.WHITE, rot)
			_kit.shape(MeshKit.rounded_box(1.52, 0.25, 0.87, 0.06, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.45, 0), accent, rot)
			for lx in [-0.5, 0.5]:
				var w: Vector3 = local.call(lx, 0.45)
				_kit.shape(MeshKit.cylinder_arrays(0.22, 0.22, 0.08, 12), w + Vector3(0, CURB + 0.22, 0), C.METAL, Vector3(PI / 2, ry, 0))
			for k in 3:
				_kit.sphere(local.call(-0.4 + k * 0.4, 0.0).x, CURB + 1.25, local.call(-0.4 + k * 0.4, 0.0).z, 0.13, [Color("#d9a0aa"), Color("#e2d39a"), Color("#a9c4ad")][k], 1, 8)
			_kit.cylinder(px, CURB + 1.1, pz, 0.03, 0.03, 1.4, C.WHITE, 6)
			for k in 8:
				_kit.shape(MeshKit.cylinder_arrays(0.0, 0.9, 0.3, 3), Vector3(px, CURB + 2.4, pz), C.WHITE if k % 2 else accent, Vector3(0, k * TAU / 8.0, 0))
		"hut":
			# Cabine de plage rayée.
			_kit.shape(MeshKit.rounded_box(2.0, 2.2, 2.0, 0.06, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 1.1, 0), C.WHITE, rot)
			for i in 5:
				_kit.shape(MeshKit.rounded_box(0.2, 2.2, 2.04, 0.0, 1), local.call(-0.8 + i * 0.4, 0.0) + Vector3(0, CURB + 1.1, 0), accent, rot)
			_kit.shape(MeshKit.gable_arrays(2.3, 2.3, 0.7), local.call(0.0, 0.0) + Vector3(0, CURB + 2.2, 0), shade(accent, 0.85), rot)
			_kit.shape(MeshKit.rounded_box(0.8, 1.6, 0.06, 0.04, 1), local.call(0.0, 1.03) + Vector3(0, CURB + 0.85, 0), C.WOOD, rot)
		"chimney":
			var h: float = p.get("size", 14.0)
			var base: float = p.get("base", 0.0)
			_kit.cylinder(px, base, pz, 0.7, 0.95, h, C.BRICK, 14)
			for k in 2:
				_kit.cylinder(px, base + h - 2.2 + k * 1.0, pz, 0.74, 0.74, 0.4, C.WHITE, 14)
			_kit.cylinder(px, base + h, pz, 0.75, 0.75, 0.25, C.METAL, 14)
		"fence":
			# Grillage : poteaux, lisses, croisillons.
			var size: float = p.get("size", 6.0)
			var n := maxi(1, roundi(size / 2.0))
			for i in n + 1:
				var l: Vector3 = local.call(-size / 2.0 + i * size / n, 0.0)
				_kit.cylinder(l.x, CURB, l.z, 0.05, 0.05, 2.0, C.METAL, 6)
			for hgt in [0.3, 1.0, 1.9]:
				_kit.shape(MeshKit.rounded_box(size, 0.05, 0.05, 0.0, 1), local.call(0.0, 0.0) + Vector3(0, CURB + hgt, 0), C.METAL, rot)
			for i in n:
				var mid: Vector3 = local.call(-size / 2.0 + (i + 0.5) * size / n, 0.0)
				for sgn in [-1.0, 1.0]:
					_kit.shape(MeshKit.rounded_box(size / n * 1.15, 0.03, 0.03, 0.0, 1), mid + Vector3(0, CURB + 1.0, 0), Color("#a9b2c8"), Vector3(0, ry, sgn * 0.75))
		"dumpster":
			_kit.shape(MeshKit.rounded_box(1.8, 1.1, 1.1, 0.08, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.6, 0), accent, rot)
			_kit.shape(MeshKit.rounded_box(1.86, 0.1, 1.16, 0.04, 1), local.call(0.0, -0.05) + Vector3(0, CURB + 1.2, 0), shade(accent, 0.75), Vector3(0.12, ry, 0))
			for lx in [-0.65, 0.65]:
				var w: Vector3 = local.call(lx, 0.5)
				_kit.sphere(w.x, CURB + 0.1, w.z, 0.1, C.METAL, 1, 6)
		"hoop":
			var l: Vector3 = local.call(0.0, 0.0)
			_kit.cylinder(l.x, CURB, l.z, 0.08, 0.1, 3.0, C.METAL, 8)
			_kit.shape(MeshKit.rounded_box(0.1, 1.0, 1.6, 0.04, 1), local.call(0.35, 0.0) + Vector3(0, CURB + 3.2, 0), C.WHITE, rot)
			_kit.shape(MeshKit.rounded_box(0.11, 0.4, 0.5, 0.0, 1), local.call(0.36, 0.0) + Vector3(0, CURB + 3.05, 0), accent, rot)
			var ring: Vector3 = local.call(0.7, 0.0)
			_kit.cylinder(ring.x, CURB + 2.95, ring.z, 0.25, 0.25, 0.04, Color("#ff8a4a"), 12)
		"ramp":
			# Rampe de skate en marches arrondies.
			for k in 5:
				_kit.shape(MeshKit.rounded_box(0.6, 0.3 + k * 0.28, 3.0, 0.05, 1), local.call(-1.2 + k * 0.6, 0.0) + Vector3(0, CURB + (0.3 + k * 0.28) / 2.0, 0), shade(accent, 1.0 - k * 0.04), rot)
			_kit.shape(MeshKit.rounded_box(0.08, 0.08, 3.0, 0.03, 1), local.call(1.5, 0.0) + Vector3(0, CURB + 1.75, 0), C.METAL, rot)
		"mural":
			# Grande fresque peinte sur un mur (bulles de couleur, à plat contre la façade).
			var size: float = p.get("size", 6.0)
			var hgt: float = p.get("height", 3.0)
			_kit.shape(MeshKit.rounded_box(size, hgt, 0.05, 0.0, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.3 + hgt / 2.0, 0), Color("#3d3550"), rot)
			var palette := [Color("#b8574f"), Color("#d6a84a"), Color("#4f8a7a"), Color("#6a5f8e"), Color("#4f6f96"), Color("#a83f3f")]
			var r2 := RandomNumberGenerator.new()
			r2.seed = absi(hash(Vector2(px, pz)))
			for k in int(size * 2.5):
				var lx := -size / 2.0 + 0.4 + r2.randf() * (size - 0.8)
				var ly := 0.6 + r2.randf() * (hgt - 0.6)
				var rr := 0.25 + r2.randf() * 0.45
				_kit.shape(MeshKit.sphere_arrays(rr, 8), local.call(lx, 0.04) + Vector3(0, CURB + ly, 0), palette[r2.randi() % palette.size()], rot, Vector3(1, 1, 0.12))
		"billboard":
			var size: float = p.get("size", 6.0)
			for lx in [-size / 3.0, size / 3.0]:
				var l: Vector3 = local.call(lx, 0.0)
				_kit.cylinder(l.x, CURB, l.z, 0.1, 0.12, 4.0, C.METAL, 8)
			_kit.shape(MeshKit.rounded_box(size, 2.6, 0.2, 0.06, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 5.2, 0), C.WHITE, rot)
			_kit.glow = 0.35
			_kit.shape(MeshKit.rounded_box(size - 0.4, 2.2, 0.05, 0.04, 1), local.call(0.0, 0.12) + Vector3(0, CURB + 5.2, 0), accent, rot)
			_kit.glow = 0.0
			_kit.shape(MeshKit.sphere_arrays(0.7, 10), local.call(-size / 4.0, 0.16) + Vector3(0, CURB + 5.2, 0), C.WHITE, rot, Vector3(1, 1, 0.1))
			for k in 3:
				_kit.shape(MeshKit.rounded_box(size * 0.35, 0.22, 0.05, 0.05, 1), local.call(size / 6.0, 0.16) + Vector3(0, CURB + 5.8 - k * 0.45, 0), C.WHITE, rot)
		"picnic":
			_kit.pattern = P.wood
			_kit.shape(MeshKit.rounded_box(1.8, 0.08, 0.8, 0.03, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.75, 0), C.WOOD, rot)
			for lz in [-0.7, 0.7]:
				_kit.shape(MeshKit.rounded_box(1.8, 0.07, 0.3, 0.03, 1), local.call(0.0, lz) + Vector3(0, CURB + 0.45, 0), C.WOOD, rot)
			_kit.pattern = P.plain
			for lx in [-0.7, 0.7]:
				_kit.shape(MeshKit.rounded_box(0.08, 0.75, 1.6, 0.02, 1), local.call(lx, 0.0) + Vector3(0, CURB + 0.37, 0), C.WOOD_DARK, rot)
		"boat":
			# Barque de pêche (pointu) : coque arrondie, liseré blanc, petite cabine.
			var len: float = p.get("size", 5.0)
			_kit.shape(MeshKit.rounded_box(len, 0.8, 1.9, 0.35, 2), local.call(0.0, 0.0) + Vector3(0, CURB + 0.15, 0), accent, rot)
			_kit.shape(MeshKit.rounded_box(len * 0.9, 0.12, 1.7, 0.05, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.58, 0), C.WHITE, rot)
			_kit.pattern = P.wood
			_kit.shape(MeshKit.rounded_box(len * 0.8, 0.06, 1.4, 0.02, 1), local.call(0.0, 0.0) + Vector3(0, CURB + 0.5, 0), C.WOOD, rot)
			_kit.pattern = P.plain
			_kit.shape(MeshKit.rounded_box(1.2, 0.8, 1.1, 0.1, 1), local.call(-len * 0.15, 0.0) + Vector3(0, CURB + 0.95, 0), C.WHITE, rot)
			_kit.shape(MeshKit.rounded_box(1.35, 0.1, 1.25, 0.04, 1), local.call(-len * 0.15, 0.0) + Vector3(0, CURB + 1.4, 0), shade(accent, 0.8), rot)
			var m: Vector3 = local.call(len * 0.2, 0.0)
			_kit.cylinder(m.x, CURB + 0.5, m.z, 0.04, 0.05, 2.2, C.WOOD_DARK, 6)
		"lighthouse":
			# Phare au bout du môle : tour blanche à bandes, lanterne qui brille la nuit.
			var h: float = p.get("size", 9.0)
			_kit.cylinder(px, CURB, pz, 1.3, 1.6, 0.6, C.STONE, 16)
			_kit.cylinder(px, CURB + 0.6, pz, 0.85, 1.15, h, C.WHITE, 16)
			for k in 3:
				_kit.cylinder(px, CURB + 1.8 + k * (h / 3.2), pz, 1.12 - k * 0.1, 1.12 - k * 0.1, 0.9, Color("#f26d6d"), 16)
			_kit.cylinder(px, CURB + 0.6 + h, pz, 1.25, 1.25, 0.18, C.METAL, 16)
			_kit.glow = 1.0
			_kit.cylinder(px, CURB + 0.78 + h, pz, 0.6, 0.6, 1.0, C.LAMP_GLOW, 12)
			_kit.glow = 0.0
			_kit.cylinder(px, CURB + 1.78 + h, pz, 0.0, 0.85, 0.8, Color("#f26d6d"), 12)
		"kiosk":
			var r: float = p.get("size", 1.2)
			_kit.cylinder(px, CURB, pz, r, r, 2.2, accent, 16)
			_kit.cylinder(px, CURB + 2.2, pz, 0.2, r + 0.35, 0.9, C.WHITE, 16)
			_kit.sphere(px, CURB + 3.15, pz, 0.18, C.CORAL, 1, 8)


func _interior(it: Dictionary) -> Dictionary:
	var d: Dictionary = it.def
	var fade := Node3D.new()
	fade.name = "Facade_" + d.id
	root.add_child(fade)
	var mats: Array[StandardMaterial3D] = []
	var fade_mat := func(color: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mats.append(m)
		return m
	var wall_color := Color(d.color)
	var roof_color := Color(d.roof_color)
	var front_mat: StandardMaterial3D = fade_mat.call(wall_color)
	var inner: Rect2 = it.inner

	# Sol à carreaux
	var x := inner.position.x
	while x < inner.end.x - 0.01:
		var y := inner.position.y
		while y < inner.end.y - 0.01:
			var w := minf(1.0, inner.end.x - x)
			var h := minf(1.0, inner.end.y - y)
			var odd := (roundi(x - inner.position.x) + roundi(y - inner.position.y)) % 2
			_kit.box(x + w / 2, CURB - 0.02, y + h / 2, w, 0.04, h, Color("#ddd6c9") if odd else Color("#e8e2d6"))
			y += 1.0
		x += 1.0
	_kit.box(d.x + d.w / 2.0, 0, d.y + d.h / 2.0, d.w + 0.2, 0.3, d.h + 0.2, Color("#cfc6b8"), 0.1)

	# Murs : la façade côté porte s'efface ; les autres restent (maison de poupée).
	for wall in it.walls:
		var r: Rect2 = wall.rect
		if wall.side == d.door.side:
			var m := MeshInstance3D.new()
			m.mesh = MeshKit.mesh_from(MeshKit.rounded_box(r.size.x, d.height, r.size.y, 0.08))
			m.material_override = front_mat
			m.position = Vector3(r.get_center().x, d.height / 2.0, r.get_center().y)
			fade.add_child(m)
		else:
			_kit.box(r.get_center().x, 0, r.get_center().y, r.size.x, d.height, r.size.y, wall_color, 0.08)

	var door_side: String = d.door.side
	var horizontal := door_side == "n" or door_side == "s"
	var door_out: Vector2 = it.door_outside
	var wall_y: float = d.y + d.h - ZoneWorld.WALL / 2 if door_side == "s" else (d.y + ZoneWorld.WALL / 2 if door_side == "n" else door_out.y)
	var wall_x: float = d.x + d.w - ZoneWorld.WALL / 2 if door_side == "e" else (d.x + ZoneWorld.WALL / 2 if door_side == "w" else door_out.x)
	# Linteau au-dessus de la porte
	var lintel := MeshInstance3D.new()
	lintel.mesh = MeshKit.mesh_from(MeshKit.rounded_box(d.door.width + 0.2 if horizontal else ZoneWorld.WALL, d.height - 2.4, ZoneWorld.WALL if horizontal else d.door.width + 0.2, 0.05))
	lintel.material_override = front_mat
	lintel.position = Vector3(wall_x, 2.4 + (d.height - 2.4) / 2, wall_y)
	fade.add_child(lintel)
	# Store rayé
	var out := 1.0 if door_side == "s" else (-1.0 if door_side == "n" else 0.0)
	var stripe_white: StandardMaterial3D = fade_mat.call(C.WHITE)
	var stripe_color: StandardMaterial3D = fade_mat.call(roof_color)
	var stripe := MeshKit.mesh_from(MeshKit.rounded_box(0.5, 0.12, 1.2, 0.04, 1))
	for i in 7:
		var m := MeshInstance3D.new()
		m.mesh = stripe
		m.material_override = stripe_white if i % 2 else stripe_color
		m.position = Vector3(door_out.x - 1.5 + i * 0.5, 2.75, wall_y + out * 0.6)
		m.rotation.x = out * 0.25
		fade.add_child(m)
	# Enseigne
	if d.has("sign"):
		var plate := MeshInstance3D.new()
		plate.mesh = MeshKit.mesh_from(MeshKit.rounded_box(5.2, 0.95, 0.12, 0.3))
		plate.material_override = stripe_color
		plate.position = Vector3(door_out.x, d.height - 0.6, wall_y + out * 0.2)
		fade.add_child(plate)
		var label := Label3D.new()
		label.text = d.sign
		label.font_size = 96
		label.pixel_size = 0.006
		label.modulate = C.WHITE
		label.outline_size = 0
		label.position = Vector3(door_out.x, d.height - 0.6, wall_y + out * 0.28)
		if out < 0:
			label.rotation.y = PI
		fade.add_child(label)
		fade.set_meta("label", label)
	# Toit plat avec rebord
	var roof := MeshInstance3D.new()
	roof.mesh = MeshKit.mesh_from(MeshKit.rounded_box(d.w + 0.4, 0.35, d.h + 0.4, 0.12))
	roof.material_override = fade_mat.call(Color("#a39e95"))
	roof.position = Vector3(d.x + d.w / 2.0, d.height + 0.17, d.y + d.h / 2.0)
	fade.add_child(roof)

	# Mobilier
	var stock := [Color("#ff9fb2"), Color("#ffd27a"), Color("#8fd6c9"), Color("#b9a4f0"), Color("#9fc8ff")]
	for f in d.furniture:
		var fx: float = f.x + f.w / 2.0
		var fz: float = f.y + f.h / 2.0
		match f.kind:
			"shelf":
				_kit.box(fx, CURB, fz, f.w, 1.7, f.h, C.WOOD, 0.06)
				for level in 3:
					for k in floori(f.h / 0.5):
						_kit.box(fx, CURB + 0.25 + level * 0.52, f.y + 0.25 + k * 0.5, f.w + 0.12, 0.34, 0.38, stock[(k + level * 2) % 5], 0.05)
			"rack":
				# Présentoir mural : panneau de bois, armes en silhouette.
				_kit.box(fx, CURB, fz, f.w, 2.0, f.h, C.WOOD_DARK, 0.05)
				var k := 0.0
				var tones := [Color("#5d5672"), Color("#7a7190"), Color("#b88462")]
				while k < f.h - 0.6:
					var len := 0.5 + fmod(k * 1.7, 0.5)
					for level in 2:
						_kit.box(fx, CURB + 0.6 + level * 0.7, f.y + 0.4 + k + len / 2.0, f.w + 0.1, 0.12, len, tones[int(k * 3 + level) % 3], 0.04)
					k += 0.9
			"fridge":
				_kit.box(fx, CURB, fz, f.w, 2.1, f.h, C.WHITE, 0.1)
				_kit.box(fx - f.w / 2.0 - 0.02, CURB + 0.2, fz, 0.06, 1.7, f.h - 0.4, C.WINDOW_GLASS, 0.03)
			_:
				_kit.box(fx, CURB, fz, f.w, 1.0, f.h, Color("#ffb3a7"), 0.1)
				_kit.box(fx, CURB + 1.0, fz, f.w + 0.1, 0.08, f.h + 0.1, C.WHITE, 0.04)
				_kit.box(fx + f.w * 0.3, CURB + 1.08, fz, 0.6, 0.35, 0.45, C.METAL, 0.06)
	return {"interior": it, "fade": fade, "mats": mats, "opacity": 1.0}
