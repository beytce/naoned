class_name RuralKit
extends RefCounted
## Dessine la campagne (étape 23) : cultures en rangs, bois et vergers, objets de ferme. Modèles :
## tools/blender/rural.py. Ce qui se répète par milliers (rangs, arbres) passe par des MultiMesh, un par
## modèle et par carreau : un seul dessin chacun, avec le matériau du décor (vent, lumière, nuit).

const CURB := ZoneWorld.CURB
const P := MeshKit.PATTERN
## Cultures en rangs : modèles, écart entre rangs, pas dans le rang, marge au bord (m).
const CROPS := {
	"vine": {"models": ["vine_0", "vine_1"], "gap": 2.6, "step": 3.0, "inset": 0.9},
	"lavender": {"models": ["lavender_0", "lavender_1"], "gap": 1.75, "step": 2.0, "inset": 0.7},
	"wheat": {"models": ["wheat_0", "wheat_1"], "gap": 2.0, "step": 2.0, "inset": 0.35},
	"sunflower": {"models": ["sunflower_0", "sunflower_1"], "gap": 1.6, "step": 2.0, "inset": 0.7},
	"salad": {"models": ["salad_0", "salad_1"], "gap": 1.5, "step": 2.0, "inset": 0.8},
	"veg": {"models": ["tomato_0"], "gap": 1.8, "step": 2.0, "inset": 0.8},
	"plough": {"models": ["furrow_0"], "gap": 0.9, "step": 3.0, "inset": 0.5},
}
## Essences des bois : modèles et couleur de la maquette lointaine.
const TREES := {
	"plane": [["r_plane_0", "r_plane_1"], "#6fa040"], "oak": [["r_oak_0", "r_oak_1"], "#587f38"], "pine": [["r_pine_0", "r_pine_1"], "#558a3c"],
	"olive": [["r_olive_0", "r_olive_1"], "#8ba36c"], "cypress": [["r_cypress_0", "r_cypress_1"], "#3f7434"],
	"fruit": [["r_fruit_0", "r_fruit_1"], "#74a847"], "bush": [["r_bush_0", "r_bush_1", "r_bush_2"], "#7c994c"], "rock": [["r_rock_0", "r_rock_1"], "#c9bc9e"],
}
## Forme lointaine : [largeur, hauteur, hauteur du centre] à taille 1.
const FAR_SHAPE := {"plane": [2.3, 2.2, 4.6], "oak": [2.1, 1.7, 2.6], "pine": [2.4, 1.2, 5.2], "olive": [1.6, 1.1, 1.9], "cypress": [0.75, 3.1, 3.2],
	"fruit": [1.4, 1.1, 1.9], "bush": [0.75, 0.6, 0.5], "rock": [0.85, 0.6, 0.3]}
## Couleur d'une parcelle vue de loin (sans ses rangs).
const FAR_CROP := {"vine": "#8f9a50", "lavender": "#8a72b8", "wheat": "#d9b04c", "sunflower": "#c9ac40", "salad": "#7f9a50", "veg": "#76904a"}
## Objets posés tels quels : type → modèle.
const PLAIN := {
	"barn": "barn_0", "farm_shed": "farm_shed_0", "farm_silo": "farm_silo_0", "greenhouse": "greenhouse_0", "windmill": "windmill_0",
	"chapel": "chapel_0", "sheepfold": "sheepfold_0", "borie": "borie_0", "well": "well_0", "hen_house": "hen_house_0", "dung": "dung_0",
	"hay_cart": "hay_cart_0", "farm_trough": "farm_trough_0", "milk_cans": "milk_cans_0", "scarecrow": "scarecrow_0", "firewood": "firewood_0",
	"wine_barrels": "wine_barrels_0", "beehives": "beehives_0", "signpost": "signpost_0", "bale": "bale_0",
}
const PER_STEP := 220

static var _meshes := {}
static var _far_mesh: Mesh


## Le modèle en un seul maillage (motif du shader et couleurs dans les sommets).
static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		var kit := MeshKit.new()
		PlantKit.place(kit, name, Vector3.ZERO)
		# UV2.y : le shader prend le sol de chaque exemplaire (1), et balance les cultures basses au vent (2).
		kit.mark_instanced(1.0 if name.begins_with("r_") else 2.0)
		_meshes[name] = kit.build()
	return _meshes[name]


static func prop(kit: MeshKit, p: Dictionary, ry: float) -> bool:
	if not PLAIN.has(p.type):
		return false
	var h := absi(hash(Vector2(p.x, p.y)))
	PlantKit.place(kit, PLAIN[p.type], Vector3(p.x, CURB, p.y), ry, Vector3.ONE * float(p.get("size", 1.0)), 0.95 + float(h % 11) / 100.0,
		{"paint": Color(String(p.get("color", "#e8e2d2")))}, p.type in ["windmill", "chapel"])
	return true


# ———————————————————————— Rangement par carreau ————————————————————————

## Range parcelles et arbres par carreau : {Vector2i: {fields: [], woods: {essence: PackedFloat32Array}}}.
static func sort(zone: Dictionary, tile: float) -> Dictionary:
	var out := {}
	var at := func(key: Vector2i) -> Dictionary:
		if not out.has(key):
			out[key] = {"fields": [], "woods": {}}
		return out[key]
	for f: Dictionary in zone.get("fields", []):
		if not CROPS.has(f.kind):
			continue
		var box := Rect2(f.poly[0], Vector2.ZERO)
		for q: Vector2 in f.poly:
			box = box.expand(q)
		for x in range(floori(box.position.x / tile), floori(box.end.x / tile) + 1):
			for y in range(floori(box.position.y / tile), floori(box.end.y / tile) + 1):
				at.call(Vector2i(x, y)).fields.append(f)
	for kind: String in zone.get("woods", {}):
		var flat: PackedFloat32Array = zone.woods[kind]
		for i in range(0, flat.size(), 4):
			var woods: Dictionary = at.call(Vector2i(floori(flat[i] / tile), floori(flat[i + 1] / tile))).woods
			if not woods.has(kind):
				woods[kind] = PackedFloat32Array()
			woods[kind].append_array(flat.slice(i, i + 4))
	return out


## Rangs d'une parcelle (calculés une fois, gardés).
static var _rows := {}


static func field_rows(f: Dictionary) -> PackedVector2Array:
	if not _rows.has(f.id):
		var c: Dictionary = CROPS[f.kind]
		_rows[f.id] = RuralFill.rows(f.poly, deg_to_rad(float(f.rot)), c.gap, c.step, c.inset)
	return _rows[f.id]


## Étapes de construction d'un carreau : chaque étape remplit t.multi {modèle: PackedFloat32Array}.
static func jobs(t: Dictionary, world: ZoneWorld) -> Array:
	var out := []
	var data: Dictionary = t.rural
	for f: Dictionary in data.fields:
		var mine := []
		out.append(["rural", func() -> void:
			for p in field_rows(f):
				if (t.rect as Rect2).has_point(p):
					mine.append(p)])
		# Assez d'étapes pour la plus grande parcelle ; celles en trop ne font rien.
		var box := (t.rect as Rect2).get_area()
		var c: Dictionary = CROPS[f.kind]
		var most := ceili(minf(RuralFill.area_of(f.poly), box) / (float(c.gap) * float(c.step)) / PER_STEP) + 1
		for k in most:
			out.append(["rural", func() -> void: _plant_rows(t, world, f, mine, k * PER_STEP)])
	for kind: String in data.woods:
		var flat: PackedFloat32Array = data.woods[kind]
		for k in range(0, flat.size(), PER_STEP * 4):
			out.append(["rural", func() -> void: _plant_trees(t, world, kind, flat, k)])
	return out


static func _put(t: Dictionary, model: String, xf: Transform3D, tint: Color) -> void:
	if not t.multi.has(model):
		t.multi[model] = PackedFloat32Array()
	var b := xf.basis
	t.multi[model].append_array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y,
		b.x.z, b.y.z, b.z.z, xf.origin.z, tint.r, tint.g, tint.b, 1.0])


static func _plant_rows(t: Dictionary, world: ZoneWorld, f: Dictionary, pts: Array, from: int) -> void:
	var u := Vector2.from_angle(deg_to_rad(float(f.rot)))
	var v := Vector2(-u.y, u.x)
	var models: Array = CROPS[f.kind].models
	for i in range(from, mini(from + PER_STEP, pts.size())):
		var p: Vector2 = pts[i]
		var h := absi(hash(p))
		var s := world.terrain.slope(p)
		var grow := 0.9 + float(h % 21) / 100.0
		var turn := -1.0 if h % 2 else 1.0
		if f.kind == "sunflower":
			turn = 1.0
		elif f.kind == "wheat":
			grow = 1.0
		# Le rang suit la pente (cisaillement : les plants restent droits).
		var b := Basis(Vector3(u.x, s.dot(u), u.y) * turn, Vector3(0, grow, 0), Vector3(v.x, s.dot(v), v.y) * turn)
		var tone := 0.92 + float((h / 21) % 17) / 100.0 if f.kind != "wheat" else 1.0
		_put(t, models[(h / 7) % models.size()], Transform3D(b, Vector3(p.x, world.base_at(p) + CURB, p.y)), Color(tone, tone, tone * 0.98))


static func _plant_trees(t: Dictionary, world: ZoneWorld, kind: String, flat: PackedFloat32Array, from: int) -> void:
	var models: Array = TREES[kind][0]
	for i in range(from, mini(from + PER_STEP * 4, flat.size()), 4):
		var p := Vector2(flat[i], flat[i + 1])
		var h := absi(hash(p))
		var size := flat[i + 2]
		var tone := 0.88 + float(h % 25) / 100.0
		_put(t, models[(h / 25) % models.size()], Transform3D(Basis(Vector3.UP, flat[i + 3]).scaled(Vector3(size, size * (0.92 + float(h % 17) / 100.0), size)),
			Vector3(p.x, world.base_at(p) + CURB - 0.06, p.y)), Color(tone, tone, tone * 0.96))


## Pose les MultiMesh d'un carreau terminé.
static func finish(t: Dictionary, node: Node3D, mat: Material) -> void:
	for model: String in t.multi:
		var mi := _instances(mesh(model), t.multi[model], mat)
		mi.name = "Rang_" + model
		# L'ombre des herbes hautes ne se voit pas : seuls arbres et vignes en portent.
		if not (model.begins_with("r_") or model.begins_with("vine")):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)


static func _instances(m: Mesh, buffer: PackedFloat32Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = buffer.size() / 16
	mm.buffer = buffer
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	return mi


## Maquette lointaine des arbres d'un carreau : une boule par arbre.
static func far(t: Dictionary, world: ZoneWorld, node: Node3D, mat: Material) -> void:
	if _far_mesh == null:
		var kit := MeshKit.new()
		kit.pattern = P.leaves
		kit.shape(_ball(), Vector3.ZERO, Color.WHITE)
		_far_mesh = kit.build()
	var buffer := PackedFloat32Array()
	for kind: String in t.rural.woods:
		if kind == "bush":
			continue
		var flat: PackedFloat32Array = t.rural.woods[kind]
		var c := Color(String(TREES[kind][1])).srgb_to_linear()
		var s: Array = FAR_SHAPE[kind]
		for i in range(0, flat.size(), 4):
			var k := flat[i + 2]
			var y := world.terrain.height(Vector2(flat[i], flat[i + 1]))
			buffer.append_array([s[0] * k, 0, 0, flat[i], 0, s[1] * k, 0, y + s[2] * k, 0, 0, s[0] * k, flat[i + 1], c.r, c.g, c.b, 1.0])
	if buffer.is_empty():
		return
	var mi := _instances(_far_mesh, buffer, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


static func _ball() -> Array:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 7
	m.rings = 3
	return m.get_mesh_arrays()
