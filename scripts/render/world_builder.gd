class_name WorldBuilder
extends RefCounted
## Construit le décor 3D d'une zone à partir de ses données.

const CURB := 0.15
const C := preload("res://scripts/render/palette.gd")

var _kit := MeshKit.new()
## Halo au sol sous chaque réverbère, la nuit.
var _pools: Array = []
## Points lumineux [position, sorte, …] de ce qui est construit en permanence (boutiques) ; ceux des
## carreaux sont dans t.lamps. Lus par NightLights.
var _fixed_lamps: Array = []
var _lamps: Array = _fixed_lamps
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
## Ce qu'il y a derrière les façades des boutiques (hangars à part).
var rooms: Rooms
## Herbe spontanée de chaque quartier : maillage à part, sans ombre, masqué en qualité basse.
var grass_meshes: Array[MeshInstance3D] = []
## Tuiles sculptées et plantes grimpantes des quartiers refaits (étape 33), cachées en qualité basse.
var dress_meshes: Array[MeshInstance3D] = []
## Style du quartier en cours de construction (choix des essences d'arbres).
var _style := ""

## Essences d'arbres par style de quartier : [famille, poids].
const TREES_BY_STYLE := {
	"panier": [["tree_plane", 5], ["tree_olive", 3], ["tree_cypress", 2]],
	"village": [["tree_plane", 4], ["tree_olive", 4], ["tree_cypress", 3]],
	"campagne": [["tree_olive", 4], ["tree_cypress", 3], ["tree_pine", 4]],
	"port": [["tree_plane", 8], ["tree_pine", 2]],
	"dock": [["tree_plane", 3], ["tree_pine", 2]],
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


# ———————————————————————— Construction par carreaux ————————————————————————
# La ville est découpée en carreaux de TILE mètres. Au chargement : une maquette simplifiée de toute
# la ville (sol grossier, volumes des maisons) et les boutiques. Autour du joueur : le décor détaillé,
# construit un peu à chaque image (update), puis libéré quand on s'éloigne.

const TILE := 64.0
## Le détail est construit jusqu'à cette distance du joueur (bord du carreau), libéré au-delà de FREE_AT.
const DETAIL_AT := 90.0
const FREE_AT := 150.0
## Au chargement, le détail est construit tout de suite jusqu'à cette distance.
const START_AT := 24.0
## Maquettes lointaines de la campagne : construites au chargement jusqu'à FAR_START, puis en route jusqu'à FAR_AT.
const FAR_START := 150.0
const FAR_AT := 210.0
## Côté des morceaux de sol construits d'un coup (m).
const CHUNK := 8.0
## Pas des touffes d'herbe (m) : plus grand = moins de touffes.
const GRASS_STEP := 1.2

var _tiles := {}
## Carreaux dont le détail est construit (ou en cours).
var _built := {}
var _current: Dictionary = {}
## Le travail confié à un autre cœur : {t: carreau, far: maquette lointaine ou détail}, {} si rien.
var _job: Dictionary = {}
var _task := -1
var _stop := false
## Ce que la construction laisse au fil principal pour la fin (étiquettes, listes partagées avec le jeu).
var _late: Array[Callable] = []
var _city: CityBuilder
var _decor_mat: ShaderMaterial
var _pool_mat: ShaderMaterial
var _cut_mat: ShaderMaterial
## Les maisons en train de s'effacer : deux passes (Veil.twin), sur une copie du maillage de leur carreau.
var _veil_mat: ShaderMaterial
var _fixed: MeshInstance3D
## Où vont les nœuds créés pendant la construction (carreau en cours, ou la racine).
var _into: Node3D
## L'herbe en touffes est-elle affichée (qualité) ?
var grass_visible := true
## Le mobilier qui se renverse ou se plie est affiché à part (StreetPropsView), pas dans le décor fusionné.
var loose_props := true


func build() -> Node3D:
	var z := _world.zone
	_into = root
	_decor_mat = ShaderMaterial.new()
	_decor_mat.shader = DECOR_SHADER
	_decor_mat.set_shader_parameter("ground_tex", preload("res://assets/textures/ground_noise.png"))
	glow_materials.append(_decor_mat)
	# Même décor, avec la trouée vers le joueur (seulement pour les carreaux entre lui et la caméra).
	var cut := Shader.new()
	cut.code = "#define CUTAWAY\n" + DECOR_SHADER.code
	_cut_mat = ShaderMaterial.new()
	_cut_mat.shader = cut
	# (Le même grain de sol : sans lui, un carreau percé d'un trou perdait d'un coup ses nuances.)
	_cut_mat.set_shader_parameter("ground_tex", preload("res://assets/textures/ground_noise.png"))
	glow_materials.append(_cut_mat)
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = POOL_SHADER
	glow_materials.append(_pool_mat)
	_city = CityBuilder.new(_world)
	_number_houses()
	_veil_mat = Veil.twin(_decor_mat)
	glow_materials.append(_veil_mat)
	glow_materials.append(_veil_mat.next_pass)
	Veil.lit = glow_materials
	rooms = Rooms.new(_decor_mat)
	if threaded() and _world.net:
		_world.net.settle()
	# Les morceaux de quartier de chaque carreau.
	for d: Dictionary in ZoneWorld.districts_of(z):
		var dr := Rect2(d.x, d.y, d.w, d.h)
		# Un village posé dans la campagne : son sol est celui de la campagne.
		if d.get("inset", false):
			continue
		for ty in range(floori(dr.position.y / TILE), ceili(dr.end.y / TILE)):
			for tx in range(floori(dr.position.x / TILE), ceili(dr.end.x / TILE)):
				var t := _tile(Vector2i(tx, ty))
				var piece := (t.rect as Rect2).intersection(dr)
				if piece.has_area():
					t.pieces.append({"district": d, "rect": piece})
	var put := func(key: String, item: Variant, p: Vector2) -> void:
		_tile(Vector2i(floori(p.x / TILE), floori(p.y / TILE)))[key].append(item)
	for r in z.roads:
		put.call("roads", r, Vector2(r.x + r.w / 2.0, r.y + r.h / 2.0))
	for pair in _world.crossings:
		put.call("crossings", pair, (pair[0] + pair[1]) / 2.0)
	for g in z.ground:
		put.call("ground", g, Vector2(g.x + g.w / 2.0, g.y + g.h / 2.0))
	for bd in z.buildings:
		put.call("buildings", bd, Vector2(bd.cx, bd.cy) if bd.has("cx") else Vector2(bd.x + bd.w / 2.0, bd.y + bd.h / 2.0))
	for p in z.props:
		put.call("props", p, Vector2(p.x, p.y))
	for w in z.get("walls", []):
		put.call("walls", w, Vector2(w.ax + w.bx, w.ay + w.by) / 2.0)
	for st in z.get("rentals", []):
		put.call("rentals", st, Vector2(st.x, st.y))
	# Les boutiques (on y entre) et le garage : construits tout de suite, gardés toujours.
	_kit = MeshKit.new()
	for it in _world.interiors:
		var dd: Dictionary = it.def
		_style = _style_at(Vector2(dd.x + dd.w / 2.0, dd.y + dd.h / 2.0))
		var at: Vector2 = it.door_outside
		_lift(at)
		_kit.house = veil.number("shop:%d" % interiors.size())
		var entry := _interior(it)
		entry.house = _kit.house - 1
		_shop_of[Vector2(dd.x, dd.y)] = interiors.size()
		_kit.house = 0
		(entry.fade as Node3D).position.y = _world.base_at(at)
		interiors.append(entry)
		_unlift()
	if z.has("chop_shop"):
		var g: Dictionary = z.chop_shop
		_lift(Vector2(g.x + g.w / 2.0, g.y + 0.5))
		_chop_shop(g)
		for ch in root.get_children():
			if ch is Label3D and ch.text == g.sign:
				ch.position.y += _world.base_at(Vector2(g.x + g.w / 2.0, g.y + 0.5))
		_unlift()
	if not _kit.is_empty():
		_fixed = MeshInstance3D.new()
		_fixed.layers = Rooms.DECOR_LAYER
		_fixed.name = "Boutiques"
		_fixed.mesh = _kit.build()
		_fixed.material_override = _cut_mat
		root.add_child(_fixed)
	# Cultures et bois de la campagne, par carreau.
	var rural := RuralKit.sort(z, TILE)
	for key: Vector2i in rural:
		_tile(key).rural = rural[key]
	# Maquette simplifiée de chaque carreau (vue de loin, en attendant le détail) : la ville tout de suite,
	# la campagne quand on s'en approche (FAR_AT).
	for key: Vector2i in _tiles:
		if not _tiles[key].pieces.all(func(x): return x.district.get("rural", false)):
			_build_far(_tiles[key])
	if _world.terrain.active():
		_open_sea()
	_signal_lights()
	return root


# ———————————————————————— Maisons qui deviennent transparentes ————————————————————————

## Qui s'efface pour laisser voir le joueur et sa rue (voir HouseVeil).
var veil := HouseVeil.new()
## Carreaux dont une maison est en train de s'effacer.
var _veiled := {}
var _primer: Node3D
## Coin d'une boutique → son rang dans interiors (une banque et sa grande salle portent le même nom).
var _shop_of := {}
## Case de 32 m → arbres (x, z du tronc, hauteur du sol, taille).
var _tree_cells := {}


## Un muret à moins de ça d'une maison est dessous (m).
const UNDER := 0.05
## Objets assez gros pour cacher quelqu'un : largeur, profondeur, hauteur (m).
const TALL := {"container": [6.1, 2.5, 2.6], "silo": [7.4, 7.4, 13.5], "big_tank": [11.8, 11.8, 6.8], "farm_shed": [9.4, 7.4, 4.4],
	"barn": [18.4, 11.4, 8.4], "farm_silo": [3.6, 3.6, 7.4], "windmill": [6.8, 6.8, 8.2], "greenhouse": [8.4, 26.4, 3.4], "borie": [4.4, 4.4, 3.7],
	"shed": [2.4, 1.9, 2.8], "hut": [2.3, 2.3, 2.9], "stall": [2.9, 2.0, 3.0], "bus_shelter": [3.2, 1.6, 2.6], "newsstand": [3.2, 3.2, 3.2],
	"morris": [1.6, 1.6, 3.4], "port_office": [6.4, 2.9, 3.4], "guard_booth": [2.9, 2.3, 3.0], "truck": [7.5, 2.6, 3.4], "logs": [6.2, 3.5, 2.4],
	"icecream": [1.8, 1.4, 2.6], "lighthouse": [4.4, 4.4, 11.7], "billboard": [6.2, 0.6, 5.0], "hen_house": [2.5, 1.9, 2.2],
	"sheepfold": [18.4, 7.4, 4.2], "chapel": [7.0, 11.0, 7.0], "gare": [35.6, 10.4, 12.4],
	"ck_stand": [23.2, 8.0, 7.9], "ck_tower": [6.2, 5.2, 16.4], "ck_pits": [29.8, 8.6, 5.4], "ck_lorry": [8.2, 2.6, 3.4]}


static func _thing(p: Dictionary) -> String:
	return "objet:%s:%.2f:%.2f" % [p.type, p.x, p.y]


func _number_houses() -> void:
	for raw: Dictionary in _world.zone.buildings:
		var b := Refit.dress(raw)
		var c := Vector2(b.cx, b.cy) if b.has("cx") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
		var curved := _world.is_curved(c)
		var base := _door_lift(b, c) if curved else 0.0
		var roof := roof_of(b)
		var rot := deg_to_rad(float(b.get("rot", 0.0))) if curved else 0.0
		var ridge := Vector2.INF
		if b.roof == "hip":
			ridge = Vector2.ZERO
		elif b.roof == "gable":
			# Comme dans _building : faîtage parallèle à la rue.
			var side := String(b.get("door", ""))
			ridge = (Vector2.RIGHT if side in ["s", "n"] or (side == "" and b.w >= b.h) else Vector2.DOWN).rotated(rot)
		veil.add(String(b.id), c, rot, Vector2(b.w, b.h), base, base + float(storeys(b)[1]), roof, -1, ridge)
	for i in _world.interiors.size():
		var d: Dictionary = _world.interiors[i].def
		var y := _world.base_at(_world.interiors[i].door_outside)
		veil.add("shop:%d" % i, Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0), 0.0, Vector2(d.w, d.h), y, y + float(d.height), 2.0, i)
		# Au seuil (portes au sud), la salle reste pleine : elle ne s'effacerait que pour revenir à son pas suivant.
		if d.get("shell", false):
			veil.houses.back().front = float(d.y) + float(d.h) - 2.0
		else:
			veil.gate((_world.interiors[i].door_outside as Vector2).x, float(d.y) + float(d.h) - ZoneWorld.WALL - 0.05)
	# Les gros objets aussi (étape 38) : conteneurs, silos, hangars agricoles, étals, abribus…
	for i in _world.zone.props.size():
		var p: Dictionary = _world.zone.props[i]
		if not TALL.has(p.type):
			continue
		var tall: Array = TALL[p.type]
		var c := Vector2(p.x, p.y)
		var y := _world.base_at(c)
		var size := Vector2(tall[0], tall[1])
		var h: float = tall[2]
		if p.type == "container":
			h = 2.6 * (p.get("levels", [0]) as Array).size()
		veil.add(_thing(p), c, deg_to_rad(float(p.get("rot", 0.0))), size, y, y + h - 0.1, 0.1, -1, Vector2.INF, true)
	# Linge et guirlandes tendus vers une maison, parfois depuis le carreau d'à côté : ils s'effacent avec elle.
	for p: Dictionary in _world.zone.props:
		if p.type == "overhead":
			var q := Vector2(p.x, p.y)
			var n := veil.nearest(q, 4.0)
			if n > 0:
				(veil.houses[n - 1].get_or_add("tied", []) as Array).append(_key(q))
	# Un muret de terrain qui passe sous une maison : il s'efface avec elle (on ne le verrait qu'à travers ses murs).
	for w: Dictionary in _world.zone.get("walls", []):
		var a := Vector2(w.ax, w.ay)
		var b := Vector2(w.bx, w.by)
		var parts := maxi(1, ceili(a.distance_to(b)))
		for k in parts:
			var n := veil.nearest(a.lerp(b, (k + 0.5) / parts), UNDER, true)
			if n > 0:
				(veil.houses[n - 1].get_or_add("tied", []) as Array).append(_key((a + b) / 2.0))
	veil.ready()
	_decor_mat.set_shader_parameter("houses", veil.texture)
	_cut_mat.set_shader_parameter("houses", veil.texture)
	for p: Dictionary in _world.zone.props:
		var q := Vector2(p.x, p.y)
		if p.type in ["tree", "palm"]:
			var k := float(p.get("size", 1.0))
			_cover(q, 2.6 * k, 7.5 * k)
		elif SLIM.has(p.type) and (p.type != "garden_table" or p.get("parasol", false)):
			var m: Array = SLIM[p.type]
			_cover(q, m[0], m[1])
	for kind: String in _world.zone.get("woods", {}):
		if WOODS.has(kind):
			var flat: PackedFloat32Array = _world.zone.woods[kind]
			for i in range(0, flat.size(), 4):
				_cover(Vector2(flat[i], flat[i + 1]), WOODS[kind][0] * flat[i + 2], WOODS[kind][1] * flat[i + 2])


## Quelque chose qui peut passer devant le joueur, à percer (update_cutaway) : rayon, hauteur (m).
func _cover(q: Vector2, r: float, h: float) -> void:
	(_tree_cells.get_or_add(Vector2i(floori(q.x / 32.0), floori(q.y / 32.0)), []) as Array).append([q, _world.base_at(q), r, h])


const SLIM := {"garden_table": [1.5, 2.8], "parasol": [1.4, 2.8], "laundry": [1.8, 2.8], "swing": [1.5, 2.6], "pallets": [1.0, 2.2],
	"boom_gate": [3.0, 3.0], "port_arch": [7.4, 7.7], "port_fence": [2.0, 2.4], "port_depot": [3.2, 4.2], "fishing_nets": [1.6, 2.6],
	"hoop": [1.0, 4.0], "volley": [4.0, 2.6], "lifeguard": [1.4, 4.5], "crane_leg": [1.4, 12.0], "fountain": [2.4, 4.5], "signpost": [0.8, 2.8],
	"scarecrow": [0.8, 2.2], "light_mast": [1.2, 15.0], "ck_mast": [1.0, 11.5], "steel_coils": [2.0, 2.2], "big_bags": [1.4, 2.0], "mural": [3.0, 5.0], "chimney": [2.0, 18.0],
	"ck_arch": [5.4, 7.8], "ck_gantry": [1.4, 7.6]}
const WOODS := {"plane": [3.0, 8.5], "pine": [3.0, 8.0], "oak": [2.8, 6.5], "olive": [2.2, 4.5], "cypress": [0.9, 8.0], "fruit": [1.8, 4.0]}


## Hauteur du sol devant la porte d'une maison tournée le long de sa rue : elle y est posée.
func _door_lift(b: Dictionary, c: Vector2) -> float:
	var off: Vector2 = {"s": Vector2(0, b.h / 2.0 + 0.6), "n": Vector2(0, -b.h / 2.0 - 0.6),
		"e": Vector2(b.w / 2.0 + 0.6, 0), "w": Vector2(-b.w / 2.0 - 0.6, 0)}.get(String(b.get("door", "s")), Vector2.ZERO)
	return _world.base_at(c + off.rotated(deg_to_rad(float(b.get("rot", 0.0)))))


# ———————————————————————— Feux tricolores ————————————————————————
# Les feux éteints font partie du décor ; le feu allumé de chaque tête est une petite boule
# lumineuse (une seule MultiMesh pour toute la ville), déplacée quand la couleur change.

const SEA_SHADER := preload("res://scripts/render/sea.gdshader")
const LIGHT_HEIGHTS := [2.3, 2.6, 2.9]
const LIGHT_COLORS := [Color(0.25, 1.6, 0.6), Color(2.0, 1.25, 0.15), Color(2.2, 0.25, 0.2)]
var _heads: Array = []
var _lights: MultiMeshInstance3D
var _shown: PackedInt32Array


func _signal_lights() -> void:
	var props: Array = _world.zone.props
	for i in props.size():
		var p: Dictionary = props[i]
		if p.type != "traffic_light":
			continue
		var ry := -deg_to_rad(float(p.get("rot", 0.0)))
		var base := Vector3(p.x, _world.base_at(Vector2(p.x, p.y)) + CURB, p.y)
		_heads.append({"signal": int(p.signal), "group": int(p.group), "xf": Transform3D(Basis(Vector3.UP, ry), base),
			"prop": i, "ry": ry})
	if _heads.is_empty():
		return
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.26
	sphere.radial_segments = 10
	sphere.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	sphere.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sphere
	mm.instance_count = _heads.size()
	_lights = MultiMeshInstance3D.new()
	_lights.layers = Rooms.DECOR_LAYER
	_lights.name = "FeuxAllumes"
	_lights.multimesh = mm
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_lights)
	_shown.resize(_heads.size())
	_shown.fill(-1)


## Un feu plié (StreetProps) : sa lumière suit le poteau.
func tilt_signal(prop: int, tilt: Basis) -> void:
	for i in _heads.size():
		var h: Dictionary = _heads[i]
		if h.prop == prop:
			h.xf = Transform3D(tilt * Basis(Vector3.UP, h.ry), (h.xf as Transform3D).origin)
			_shown[i] = -1


## Matériau du décor (partagé par le mobilier de rue affiché à part).
func decor_material() -> ShaderMaterial:
	return _decor_mat


## La même matière pour ce que le héros tient ou enjambe (caisses) : elle se marque à l'écran comme les figurines,
## sa silhouette violette ne se dessine donc pas à travers.
func held_material() -> ShaderMaterial:
	var m := _decor_mat.duplicate() as ShaderMaterial
	var marked := Shader.new()
	marked.code = DECOR_SHADER.code.replace("specular_schlick_ggx;", "specular_schlick_ggx;\nstencil_mode write, compare_always, 1;")
	m.shader = marked
	glow_materials.append(m)
	return m


## Allume la bonne couleur de chaque feu (vert, orange, rouge).
func update_signals(signals: TrafficSignals) -> void:
	if _lights == null:
		return
	var mm := _lights.multimesh
	for i in _heads.size():
		var h: Dictionary = _heads[i]
		var l := int(signals.light(h.signal, h.group))
		if l == _shown[i]:
			continue
		_shown[i] = l
		var xf: Transform3D = h.xf
		mm.set_instance_transform(i, xf * Transform3D(Basis(), Vector3(0, LIGHT_HEIGHTS[l], 0.115)))
		mm.set_instance_color(i, LIGHT_COLORS[l])


static func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func _tile(key: Vector2i) -> Dictionary:
	if not _tiles.has(key):
		_tiles[key] = {"key": key, "rect": Rect2(Vector2(key) * TILE, Vector2(TILE, TILE)), "pieces": [], "roads": [],
			"crossings": [], "ground": [], "buildings": [], "props": [], "walls": [], "rentals": [], "far": null, "node": null, "mesh": null, "dress": null, "multi": {}, "rural": {},
			"steps": [], "step": 0, "kit": null, "grass_kit": null, "roof_kit": null, "pools": [], "lamps": []}
	return _tiles[key]


## Style (quartier) au point p.
func _style_at(p: Vector2) -> String:
	var list := ZoneWorld.districts_of(_world.zone)
	return String(list[ZoneWorld.district_index(_world.zone, p)].get("style", ""))


## Distance de p au carreau (0 dedans).
static func _rect_distance(r: Rect2, p: Vector2) -> float:
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))


# Le décor se construit sur un autre cœur que le jeu, un carreau à la fois (étape 34) : les sommets et le
# maillage là-bas, la pose dans la scène ici. Le constructeur ne lit que des données qui ne changent plus ;
# ce qui est partagé avec le jeu (veil, waters, étiquettes) passe par _late.

## Un seul cœur disponible, ou navigateur sans fils : tout se fait ici, un peu à chaque image.
static func threaded() -> bool:
	return OS.has_feature("threads") and OS.get_processor_count() > 2


func _launch(t: Dictionary, far: bool) -> void:
	_job = {"t": t, "far": far}
	if not far:
		_start(t)
	_task = WorkerThreadPool.add_task(_work, false, "Décor")


## Sur l'autre cœur.
func _work() -> void:
	if _job.has("room"):
		rooms.compose(_job.room)
		return
	if _job.far:
		_model_far(_job.t)
		return
	while not _stop and _current.step < _current.steps.size():
		_one_step()
	if not _stop:
		_model_tile(_current)


## Le travail en cours est-il rendu ? wait : l'attendre.
func _collect(wait := false) -> bool:
	if _task < 0:
		return true
	if not wait and not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _job.has("room"):
		rooms.place(_job.room, root)
		_job = {}
		return true
	var t: Dictionary = _job.t
	if _job.far:
		_place_far(t)
	else:
		_finish(t)
		_current = {}
	_job = {}
	return true


## On quitte la partie : le carreau en cours est abandonné, on ne libère rien sous les pieds du constructeur.
func close() -> void:
	if _task >= 0:
		_stop = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _current.get("node") != null:
			(_current.node as Node).free()
			_current.node = null
	_current = {}
	_job = {}


## Construit tout de suite le détail autour de p (au chargement).
func build_around(p: Vector2) -> void:
	# On finit d'abord le carreau commencé.
	_collect(true)
	while not _current.is_empty():
		_step()
	_build_rooms(p, START_AT)
	for key: Vector2i in _keys_near(p, FAR_START):
		if _tiles[key].far == null:
			_build_far(_tiles[key])
	for key: Vector2i in _keys_near(p, START_AT):
		var t: Dictionary = _tiles[key]
		if t.node == null and _rect_distance(t.rect, p) <= START_AT:
			_start(t)
			while is_same(_current, t):
				_step()


## À chaque image : construit le détail des carreaux proches (au plus budget_usec microsecondes),
## libère celui des carreaux éloignés.
func update(p: Vector2, budget_usec: int) -> void:
	var t0 := Time.get_ticks_usec()
	for key: Vector2i in _built.keys():
		var t: Dictionary = _tiles[key]
		if t.node != null and not is_same(t, _current) and _rect_distance(t.rect, p) > FREE_AT:
			_free(t)
	if threaded():
		if not _collect():
			return
		var room := rooms.next(p)
		if not room.is_empty():
			_job = {"room": room}
			_task = WorkerThreadPool.add_task(_work, false, "Boutique")
			return
		# Le détail tout proche passe avant les maquettes lointaines, elles-mêmes avant le détail plus loin.
		var next := _next_tile(p)
		if next.is_empty() or _rect_distance(next.rect, p) > DETAIL_AT * 0.5:
			for key: Vector2i in _keys_near(p, FAR_AT):
				if _tiles[key].far == null:
					_launch(_tiles[key], true)
					return
		if not next.is_empty():
			_launch(next, false)
		return
	_build_rooms(p, Rooms.NEAR, 1)
	# Une maquette lointaine au plus par image, avant qu'on la voie.
	for key: Vector2i in _keys_near(p, FAR_AT):
		if _tiles[key].far == null:
			_build_far(_tiles[key])
			break
	while true:
		if _current.is_empty():
			var best := _next_tile(p)
			if best.is_empty():
				return
			_start(best)
		if Time.get_ticks_usec() - t0 >= budget_usec:
			return
		_step()


## Construit tout de suite les intérieurs à moins de reach mètres (au plus count).
func _build_rooms(p: Vector2, reach: float, count := 99) -> void:
	while count > 0:
		var r := rooms.next(p, reach)
		if r.is_empty():
			return
		rooms.compose(r)
		rooms.place(r, root)
		count -= 1


## Le carreau le plus proche dont le détail manque ({} : aucun).
func _next_tile(p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := DETAIL_AT
	for key: Vector2i in _keys_near(p, DETAIL_AT):
		var t: Dictionary = _tiles[key]
		if t.node == null:
			var d := _rect_distance(t.rect, p)
			if d <= bd:
				bd = d
				best = t
	return best


# ———————————————————————— Le joueur derrière une maison ————————————————————————

## Rayon de la trouée autour du joueur (m), à pied et en voiture.
const CUT_RADIUS := {"foot": 4.2, "car": 6.5, "inside": 9.0}
var _cut := 0.0
var _cut_check := 0
var _hidden := false
var _room_rect := Rect2()


## Ce qui cache le joueur à la caméra : les maisons deviennent transparentes (veil), le feuillage s'efface autour de
## lui. p : joueur, y : hauteur du sol, vel : sa vitesse au sol.
func update_cutaway(p: Vector2, y: float, vel: Vector2, cam: Vector3, mode: String, delta: float) -> void:
	veil.update(p, y, vel, cam, mode, _in_room if mode == "inside" else _in_street, _world.base_at, delta)
	_spread_veils()
	RenderingServer.global_shader_parameter_set("veil_focus", Vector3(p.x, y + 0.9, p.y))
	_cut_check -= 1
	if _cut_check <= 0:
		_cut_check = 6
		_hidden = mode == "inside" or (mode != "hall" and _under_tree(p, y + 0.9, cam))
	_cut = move_toward(_cut, 1.0 if _hidden else 0.0, delta * 4.0)
	_cut_mat.set_shader_parameter("cut_focus", Vector3(p.x, y + 0.9, p.y))
	_cut_mat.set_shader_parameter("cut_cam", cam)
	_cut_mat.set_shader_parameter("cut_radius", float(CUT_RADIUS.get(mode, 4.2)) * smoothstep(0.0, 1.0, _cut))
	var reach := p + (Vector2(cam.x, cam.z) - p).limit_length(22.0)
	var zone := Rect2(p, Vector2.ZERO).expand(reach).grow(8.0)
	for key: Vector2i in _built:
		var t: Dictionary = _tiles[key]
		if is_same(t, _current):
			continue
		# Un carreau en travaux n'a pas encore de maillage ; les autres le gardent sous la main.
		if t.mesh:
			var want := _cut_mat if _cut > 0.0 and zone.intersects(t.rect) else _decor_mat
			if (t.mesh as MeshInstance3D).material_override != want:
				(t.mesh as MeshInstance3D).material_override = want
				for one: Node in (t.node as Node3D).get_children():
					if one is MultiMeshInstance3D and (one.material_override == _decor_mat or one.material_override == _cut_mat):
						one.material_override = want


## Montre la copie transparente des carreaux où une maison s'efface, et la range quand elles sont toutes revenues.
func _spread_veils() -> void:
	if _primer:
		_primer.queue_free()
		_primer = null
	var now := {}
	var shops := false
	for i: int in veil.faded():
		var h: Dictionary = veil.houses[i]
		shops = shops or h.has("fixed")
		if int(h.shop) >= 0:
			shops = true
		else:
			now[_key(h.c)] = true
		for k: Vector2i in h.get("tied", []):
			now[k] = true
	for key: Vector2i in _veiled:
		if not now.has(key):
			_veil_tile(key, false)
	for key: Vector2i in now:
		_veil_tile(key, true)
	_veiled = now
	_ghost(_fixed, shops)


## Les boutiques où l'on entre : transparentes quand elles cachent le joueur, façade effacée quand on est dedans.
func dress_shops(inside: Variant, delta: float) -> void:
	veil.home = -1
	for k in interiors.size():
		var iv: Dictionary = interiors[k]
		var mine: bool = is_same(iv.interior, inside) if inside != null else k == veil.door
		if mine:
			veil.home = k
		var target := 0.0 if mine else veil.opacity_of(iv.house)
		# Pleine, comme presque toutes : rien à changer.
		if target == 1.0 and iv.opacity == 1.0:
			continue
		iv.opacity = lerpf(iv.opacity, target, minf(1.0, delta * Rooms.EASE))
		if absf(iv.opacity - target) < 0.003:
			iv.opacity = target
		Veil.fade(iv.fade, iv.opacity, not mine)
		iv.fade.visible = iv.opacity > 0.01


## Ce qui se voit de la boutique k, sa façade à part : quand il en ressort, la façade revient, le reste n'a pas bougé.
func shop_opacity(k: int) -> float:
	return 1.0 if k == veil.home else veil.opacity_of(interiors[k].house)


## Ce qui se voit de la boutique où est cet intérieur, pour ce qui y est accroché (portes, grilles) : 1 pleine ou dedans.
func shop_seen(it: Dictionary) -> float:
	var k: int = _shop_of.get(Vector2(it.def.x, it.def.y), -1)
	return 1.0 if k < 0 else shop_opacity(k)


func _veil_tile(key: Vector2i, on: bool) -> void:
	if not _tiles.has(key):
		return
	var t: Dictionary = _tiles[key]
	for one: String in ["far", "mesh", "dress"]:
		_ghost(t[one], on)


func _ghost(of: Variant, on: bool) -> void:
	if not is_instance_valid(of) or not of is MeshInstance3D:
		return
	var g: MeshInstance3D = of.get_node_or_null("Voile")
	if g == null:
		if not on:
			return
		g = MeshInstance3D.new()
		g.name = "Voile"
		g.mesh = of.mesh
		g.layers = Rooms.DECOR_LAYER
		g.material_override = _veil_mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		of.add_child(g)
	g.visible = on


## Au chargement : le dessin des maisons transparentes est préparé d'avance (sinon la première maison qui s'efface
## ferait hésiter l'image). Rien ne se voit : aucune n'est encore effacée ; tout est rangé dès la première image de jeu.
func warm(at: Vector2) -> void:
	_ghost(_fixed, true)
	for key: Vector2i in _built:
		_veil_tile(key, true)
		_veiled[key] = true
	_primer = Node3D.new()
	_primer.position = Vector3(at.x, _world.base_at(at) - 3.0, at.y)
	for m: Material in [MeshKit.mat(Color.WHITE), _decor_mat]:
		var one := MeshInstance3D.new()
		var kit := MeshKit.new()
		kit.box(0, 0, 0, 0.1, 0.1, 0.1, Color.WHITE)
		one.mesh = kit.build()
		one.material_override = m
		_primer.add_child(one)
	root.add_child(_primer)
	Veil.fade(_primer, 0.5, true)


## La salle où est le joueur (ses voisines s'effacent pour qu'on la voie toute).
func set_room(inner: Rect2) -> void:
	_room_rect = inner.grow(-0.2)


## Plus de trouée dans le feuillage (vues de la ville derrière les menus).
func clear_cutaway() -> void:
	_cut = 0.0
	_cut_mat.set_shader_parameter("cut_radius", 0.0)


## Un point de la boutique où se trouve le joueur ?
func _in_room(p: Vector2) -> bool:
	return _room_rect.has_point(p)


func _in_street(p: Vector2) -> bool:
	return _world.net != null and _world.net.on_street(p, 1.0, true)


## Un arbre, un parasol, un mât… coupe-t-il la ligne du joueur (hauteur y) à la caméra ?
func _under_tree(p: Vector2, y: float, cam: Vector3) -> bool:
	var to := Vector2(cam.x, cam.z) - p
	var rise := (cam.y - y) / maxf(0.1, to.length())
	var dir := to.normalized()
	for x in range(floori((p.x - 16.0) / 32.0), floori((p.x + 16.0) / 32.0) + 1):
		for yy in range(floori((p.y - 16.0) / 32.0), floori((p.y + 16.0) / 32.0) + 1):
			for t: Array in _tree_cells.get(Vector2i(x, yy), []):
				var r: Vector2 = t[0] - p
				var along := r.dot(dir)
				var wide: float = t[2]
				if along > -0.6 * wide and along < 16.0 and absf(r.cross(dir)) < wide + 0.2 and y + rise * maxf(0.0, along - 0.8 * wide) < t[1] + t[3]:
					return true
	return false


## Nombre de carreaux dont le détail est construit (pour les tests et le débogage).
func detailed_count() -> int:
	var n := 0
	for key: Vector2i in _tiles:
		if _tiles[key].node != null and not is_same(_tiles[key], _current):
			n += 1
	return n


## Les carreaux à moins de d mètres de p (la carte en a des centaines : on ne les parcourt pas tous).
func _keys_near(p: Vector2, d: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(floori((p.y - d) / TILE), floori((p.y + d) / TILE) + 1):
		for x in range(floori((p.x - d) / TILE), floori((p.x + d) / TILE) + 1):
			if _tiles.has(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


func _start(t: Dictionary) -> void:
	_current = t
	_built[t.key] = true
	t.multi = {}
	t.node = Node3D.new()
	t.node.name = "Carreau_%d_%d" % [t.key.x, t.key.y]
	t.kit = MeshKit.new()
	t.grass_kit = MeshKit.new()
	t.roof_kit = MeshKit.new()
	t.pools = []
	t.lamps = []
	t.step = 0
	t.steps = _plan(t)


## Un point lumineux, donné dans le repère de l'objet en cours de construction.
func _light(at: Vector3, kind: String) -> void:
	_lamps.append([_kit.frame * at, kind])


## Tous les points lumineux des carreaux construits.
func near_lamps() -> Array:
	var out := [_fixed_lamps]
	for key: Vector2i in _built:
		# Le carreau en construction n'est pas à nous : il s'écrit encore.
		if not is_same(_tiles[key], _current):
			out.append(_tiles[key].lamps)
	return out


## Qualité basse : ni herbe en touffes, ni tuiles une à une (la pente du dessous, éclaircie, les remplace).
func set_fine_detail(on: bool) -> void:
	grass_visible = on
	for g: MeshInstance3D in grass_meshes + dress_meshes:
		g.visible = on
	for m: ShaderMaterial in [_decor_mat, _cut_mat, _veil_mat.next_pass]:
		m.set_shader_parameter("bare_roofs", 0.0 if on else 1.0)


## Matières dont l'herbe et les feuilles s'écartent sous les pas (GroundTouch).
func trodden_materials() -> Array[ShaderMaterial]:
	return [_decor_mat, _cut_mat, _veil_mat, _veil_mat.next_pass]


## Taches peintes sous les réverbères : pleines sans vraies lumières, à peine visibles avec.
func soften_pools(k: float) -> void:
	_pool_mat.set_shader_parameter("strength", k)


## Une étape de construction du carreau en cours.
func _step() -> void:
	var t := _current
	_one_step()
	if t.step >= t.steps.size():
		_model_tile(t)
		_finish(t)
		_current = {}


func _one_step() -> void:
	var t := _current
	var job: Array = t.steps[t.step]
	t.step += 1
	_into = t.node
	_kit = t.grass_kit if job[0] == "grass" else t.kit
	_pools = t.pools
	_lamps = t.lamps
	_rng.seed = hash(Vector3i(t.key.x, t.key.y, t.step))
	(job[1] as Callable).call()
	_unlift()
	_into = root
	_lamps = _fixed_lamps


## La liste des étapes d'un carreau : sol par morceaux, marquages, maisons une à une, objets par petits lots.
func _plan(t: Dictionary) -> Array:
	var jobs := []
	var z := _world.zone
	for piece: Dictionary in t.pieces:
		var d: Dictionary = piece.district
		var pr: Rect2 = piece.rect
		var style := String(d.get("style", ""))
		var dr := Rect2(d.x, d.y, d.w, d.h)
		var near := ZoneWorld.neighbours(z, d)
		if int(d.get("format", 1)) == 2 and _world.terrain.active():
			var y := pr.position.y
			while y < pr.end.y - 0.01:
				var x := pr.position.x
				while x < pr.end.x - 0.01:
					var sub := Rect2(x, y, minf(CHUNK, pr.end.x - x), minf(CHUNK, pr.end.y - y))
					# Flancs de la maquette : seulement sur les bords du quartier sans voisin.
					var sn := {"n": near.n or sub.position.y > dr.position.y + 0.01, "s": near.s or sub.end.y < dr.end.y - 0.01,
						"w": near.w or sub.position.x > dr.position.x + 0.01, "e": near.e or sub.end.x < dr.end.x - 0.01}
					jobs.append(["ground", func() -> void:
						_city.kit = _kit
						_city.ground(sub, sn)])
					jobs.append(["grass", func() -> void:
						_style = style
						_grass(sub)
						_litter(sub)])
					x += CHUNK
				y += CHUNK
			jobs.append(["streets", func() -> void:
				_city.kit = _kit
				_city._rng.seed = hash(pr.position)
				_city.lantern = func(at: Vector3, water: Vector3) -> void:
					_lamps.append([at, "quay"])
					_pools.append([water, 0.9, 3.4])
				_city.streets(pr)
				_city.shores(pr)])
		else:
			jobs.append(["", func() -> void: _board(pr, near)])
		if _world.terrain.active():
			jobs.append(["streets", func() -> void: _covers(pr)])
			if Refit.covers(pr.get_center(), pr.size.length() / 2.0):
				jobs.append(["overhead", func() -> void: _strings(pr)])
			jobs.append(["grass", func() -> void: _fallen_leaves(t.props)])
			if String(d.get("id", "")) == "port":
				jobs.append(["overhead", func() -> void: PortRefit.dress(_kit, pr, _light)])
				jobs.append(["grass", func() -> void: PortRefit.wild(_kit, pr)])
	jobs.append(["marks", func() -> void:
		for r in t.roads:
			_road_marks(r)
		var drawn: Array[Vector2] = []
		for pair in t.crossings:
			var mid: Vector2 = (pair[0] + pair[1]) / 2.0
			if drawn.any(func(q): return q.distance_to(mid) < 1.5):
				continue
			drawn.append(mid)
			if _world.is_curved(mid) and _world.terrain.active():
				_crossing_draped(_city, pair)
				continue
			_lift(mid)
			_crossing(pair)
			_unlift()
		for g in t.ground:
			_ground(g)])
	for bd: Dictionary in t.buildings:
		jobs.append(["building", func() -> void:
			_style = _style_at(Vector2(bd.cx, bd.cy) if bd.has("cx") else Vector2(bd.x + bd.w / 2.0, bd.y + bd.h / 2.0))
			_kit.house = veil.number(String(bd.id))
			_place_building(bd)
			_kit.house = 0])
	for k in range(0, t.walls.size(), 12):
		var row: Array = t.walls.slice(k, k + 12)
		jobs.append(["walls", func() -> void:
			for w: Dictionary in row:
				YardKit.fence(_kit, _world, w, _style_at(Vector2(w.ax, w.ay)), func(p: Vector2) -> int: return veil.nearest(p, UNDER, true))
				_kit.house = 0])
	for k in range(0, t.props.size(), 8):
		var batch: Array = t.props.slice(k, k + 8)
		jobs.append(["props", func() -> void:
			for p: Dictionary in batch:
				_style = _style_at(Vector2(p.x, p.y))
				_lift(Vector2(p.x, p.y), _float_height(p))
				# Linge et guirlandes tendus d'un mur à l'autre : transparents avec la maison.
				_kit.house = veil.nearest(Vector2(p.x, p.y), 4.0) if p.type == "overhead" else (veil.number(_thing(p)) if TALL.has(p.type) else 0)
				_prop(p)
				_kit.house = 0
				_unlift()])
	if not t.rural.is_empty():
		jobs.append_array(RuralKit.jobs(t, _world))
	if not t.rentals.is_empty():
		jobs.append(["rentals", func() -> void:
			for st in t.rentals:
				_lift(Vector2(st.x, st.y))
				_station(st)
				_unlift()])
	return jobs


## Guirlandes d'ampoules tendues entre les façades d'une rue refaite.
func _strings(r: Rect2) -> void:
	# Mur le plus proche depuis p dans la direction d (à 13 m au plus).
	var wall := func(p: Vector2, d: Vector2) -> Vector2:
		for k in range(4, 27):
			var q := p + d * k * 0.5
			for c in _world.colliders_near(q, 0.1):
				if c.tag == "building" and ZoneWorld.push_out(q, 0.05, c) != Vector2.ZERO:
					return p + d * (k * 0.5 - 0.35)
		return Vector2.INF
	var light := func(at: Vector3, kind: String) -> void: _lamps.append([at, kind])
	Refit.overhead(_kit, r, _world.net, _world.base_at, wall, light)
	Refit.garland(_kit, r, _plaza_lamps(), _world.base_at, light)


var _posts: Array[Vector2] = []
var _posts_known := false


## Réverbères plantés sur une place refaite, dans l'ordre du tour de la place.
func _plaza_lamps() -> Array[Vector2]:
	if not _posts_known:
		_posts_known = true
		for p: Dictionary in _world.zone.props:
			var q := Vector2(p.x, p.y)
			if p.type == "lamp" and Refit.covers(q) and _city.layer_at(q).get("layer", "") == "plaza":
				_posts.append(q)
		var mid := Vector2.ZERO
		for q in _posts:
			mid += q / _posts.size()
		_posts.sort_custom(func(a, b): return (a - mid).angle() < (b - mid).angle())
	return _posts


## Le maillage du carreau qui ne porte pas d'ombre (tuiles : le toit lisse, dessous, la porte ; plantes
## grimpantes), réglé sur la maison en cours.
func _roofs() -> MeshKit:
	if _current.is_empty():
		return _kit
	var k: MeshKit = _current.roof_kit
	k.frame = _kit.frame
	k.ground = _kit.ground
	k.house = _kit.house
	return k


## Végétation spontanée d'un morceau : touffes d'herbe, fleurs et buissons dans les jardins et sur les talus.
func _grass(r: Rect2) -> void:
	for spot in _city.grass_spots(r, GRASS_STEP):
		var at: Vector3 = spot[0]
		var roll := absi(hash(Vector2(at.x, at.z)))
		match String(spot[1]):
			"green", "dry":
				# (Peu tournées : les lames regardent la caméra..)
				var grown := 0.86 + float(roll % 29) / 100.0
				PlantKit.place(_kit, "%s_%d" % ["tallgrass" if spot[1] == "green" else "drygrass", int(spot[2])], at,
					float((roll / 31) % 60 - 30) / 100.0, Vector3(grown, grown * (0.9 + float((roll / 11) % 23) / 100.0), grown), 0.9 + float((roll / 7) % 21) / 100.0)
			"weed":
				_plant("seaweed", at.x, at.y, at.z, 1.5)
			_:
				match roll % 7:
					0, 1, 2: _plant("daisies", at.x, at.y, at.z, 1.7)
					3, 4: _plant("flowers", at.x, at.y, at.z, 1.4)
					5: _plant("poppies", at.x, at.y, at.z, 1.3)
					_: _plant("bush", at.x, at.y, at.z, 0.8)


## Sur la chaussée : plaques d'égout en fonte au milieu d'une voie, grilles d'évacuation contre la bordure.
func _covers(r: Rect2) -> void:
	for index in _city.net.streets.size():
		var st: Dictionary = _city.net.streets[index]
		if not StreetNet.is_road(st):
			continue
		var s := 9.0 + float(hash(st.id) % 7)
		var n := 0
		while s < float(st.length) - 9.0:
			var p := _city.net.point_at(index, s)
			var d := _city.net.dir_at(index, s)
			var left := StreetNet.left_of(d)
			var side := 1.0 if n % 2 == 0 else -1.0
			var q := p + left * side * float(st.half) * (0.5 if n % 3 else 0.12)
			if n % 3 != 2 and r.has_point(q):
				_flat(q, d, func(k: MeshKit) -> void:
					k.cylinder(0, 0.0, 0, 0.43, 0.45, 0.014, Color("#8b877d"), 20)
					k.cylinder(0, 0.0, 0, 0.36, 0.36, 0.022, Color("#4b4a4a"), 20)
					for a in 3:
						k.box(0, 0.02, 0, 0.56 if a == 1 else 0.42, 0.012, 0.05, Color("#6a6866"), 0.0, 0.0)
						k.frame = k.frame * Transform3D(Basis(), Vector3(0, 0, 0.14 if a == 0 else -0.28)))
			var g := p + left * -side * (float(st.half) - 0.27)
			if n % 2 == 1 and r.has_point(g):
				_flat(g, d, func(k: MeshKit) -> void:
					k.box(0, 0.0, 0, 0.86, 0.014, 0.44, Color("#77736a"))
					k.box(0, 0.0, 0, 0.74, 0.018, 0.34, Color("#1d1d1f"))
					for b in 7:
						k.box(-0.32 + b * 0.107, 0.012, 0, 0.045, 0.014, 0.34, Color("#5b5a59")))
			s += 11.0
			n += 1


## Modèle posé à plat sur la rue en q : il suit la pente, tourné dans le sens d.
func _flat(q: Vector2, d: Vector2, draw: Callable) -> void:
	var sl := _world.terrain.slope(q)
	var up := Vector3(-sl.x, 1.0, -sl.y).normalized()
	var x := Vector3(d.x, 0, d.y)
	x = (x - up * x.dot(up)).normalized()
	var y := _world.terrain.height(q)
	_kit.frame = Transform3D(Basis(x, up, x.cross(up)), Vector3(q.x, y, q.y))
	_kit.ground = y - 1.0
	draw.call(_kit)
	_unlift()


const DEAD_LEAVES := [Color("#b5702c"), Color("#c99a3a"), Color("#8a4f2a"), Color("#7d8a3a"), Color("#a8492b")]
const PEBBLES := [Color("#b8b0a2"), Color("#97928a"), Color("#d6cbb8"), Color("#8c7f70")]


## Ce qui traîne par terre : feuilles mortes sous les arbres et contre les murs, brins d'herbe entre
## les dalles, cailloux au pied des talus, galets, coquillages et bois flotté sur le sable.
## Dans le maillage de l'herbe : sans ombre portée, masqué en qualité basse.
func _litter(r: Rect2) -> void:
	for k in int(r.get_area() * 0.3):
		var q := r.position + Vector2(_rng.randf(), _rng.randf()) * r.size
		var hv := _world.terrain.height(q)
		if hv < Terrain.WET + 0.1:
			continue
		var layer := String(_city.layer_at(q).get("layer", ""))
		var roll := _rng.randf()
		match layer:
			"sidewalk", "alley", "plaza", "quay", "yard", "stairs":
				var wall := _city._wall_near(q)
				if wall <= 0.0 or _world.blocked(q, 0.05):
					continue
				if wall < 0.3 and roll < 0.55:
					# Herbe folle qui pousse contre le mur.
					_plant("tuft", q.x, hv + CURB - 0.02, q.y, 0.45 + 0.3 * _rng.randf())
				elif wall < 0.3 or roll < 0.05:
					_leaf(q)
				elif roll < 0.09:
					_pebble(q, 0.03 + 0.03 * _rng.randf())
			"sand":
				if roll < 0.2:
					_pebble(q, 0.05 + 0.07 * _rng.randf() * _rng.randf())
				elif roll < 0.25:
					# Coquillage : petit éventail clair.
					_kit.shape(MeshKit.sphere_arrays(0.09, 8), Vector3(q.x, hv + CURB + 0.02, q.y),
						[Color("#f3e6d8"), Color("#eac3b0"), Color("#f5efe6")][_rng.randi() % 3], Vector3(0.3, _rng.randf() * TAU, 0), Vector3(1.0, 0.4, 0.8))
				elif roll < 0.262 and hv < 0.9:
					# Bois flotté.
					_kit.shape(MeshKit.cylinder_arrays(0.04, 0.07, 1.0, 7), Vector3(q.x, hv + CURB + 0.05, q.y), Color("#a39684"),
						Vector3(PI / 2.0, _rng.randf() * TAU, 0))
			"":
				if _world.blocked(q, 0.1):
					continue
				if _world.terrain.slope(q).length() > 0.5:
					if roll < 0.5:
						_pebble(q, 0.08 + 0.2 * _rng.randf() * _rng.randf())
				elif roll < 0.05:
					_pebble(q, 0.05 + 0.08 * _rng.randf())
				elif roll < 0.09:
					_leaf(q)


## Un tapis clairsemé de feuilles sous chaque arbre.
func _fallen_leaves(props: Array) -> void:
	for p: Dictionary in props:
		if String(p.type).begins_with("tree"):
			for k in 14:
				_leaf(Vector2(p.x, p.y) + Vector2.from_angle(_rng.randf() * TAU) * (0.5 + 3.2 * sqrt(_rng.randf())))


func _leaf(q: Vector2) -> void:
	var y := _world.terrain.height(q)
	if y < Terrain.WET + 0.1 or _city._wall_near(q) <= 0.0:
		return
	if String(_city.layer_at(q).get("layer", "")) != "road":
		y += CURB
	var s := 0.7 + 0.6 * _rng.randf()
	_kit.shape(MeshKit.sphere_arrays(0.1, 6), Vector3(q.x, y + 0.02, q.y), DEAD_LEAVES[_rng.randi() % DEAD_LEAVES.size()],
		Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)), Vector3(s, 0.14, s * 0.6))


func _pebble(q: Vector2, size: float) -> void:
	_kit.shape(MeshKit.sphere_arrays(1.0, 6), Vector3(q.x, _world.terrain.height(q) + CURB + size * 0.15, q.y), PEBBLES[_rng.randi() % PEBBLES.size()],
		Vector3(0, _rng.randf() * TAU, 0), Vector3(size, size * 0.6, size * (0.7 + 0.4 * _rng.randf())))


## Les étapes sont finies : les maillages du carreau, encore hors de la scène.
func _model_tile(t: Dictionary) -> void:
	var node: Node3D = t.node
	for part: Array in [["Decor", t.kit], ["Habillage", t.roof_kit], ["Herbe", t.grass_kit]]:
		if (part[1] as MeshKit).is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.layers = Rooms.DECOR_LAYER
		mi.name = part[0]
		mi.mesh = (part[1] as MeshKit).build()
		mi.material_override = _decor_mat
		if part[0] != "Decor":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	RuralKit.finish(t, node, _decor_mat)
	t.multi = {}
	if not (t.pools as Array).is_empty():
		_pools = t.pools
		node.add_child(_pool_mesh())
	t.kit = null
	t.grass_kit = null
	t.roof_kit = null
	t.steps = []


## Le carreau est prêt : ses maillages remplacent la maquette simplifiée.
func _finish(t: Dictionary) -> void:
	var node: Node3D = t.node
	for part: Array in [["Habillage", dress_meshes], ["Herbe", grass_meshes]]:
		var mi := node.get_node_or_null(String(part[0])) as MeshInstance3D
		if mi:
			mi.visible = grass_visible
			(part[1] as Array).append(mi)
	t.mesh = node.get_node_or_null("Decor")
	t.dress = node.get_node_or_null("Habillage")
	root.add_child(node)
	if t.far:
		(t.far as Node3D).visible = false
	_settle_late()


func _settle_late() -> void:
	for c in _late:
		c.call()
	_late.clear()


## Le carreau est loin : on libère son détail et la maquette simplifiée revient.
func _free(t: Dictionary) -> void:
	var node: Node3D = t.node
	grass_meshes = grass_meshes.filter(func(g): return is_instance_valid(g) and not node.is_ancestor_of(g))
	dress_meshes = dress_meshes.filter(func(g): return is_instance_valid(g) and not node.is_ancestor_of(g))
	waters = waters.filter(func(w): return is_instance_valid(w) and not node.is_ancestor_of(w))
	node.queue_free()
	t.node = null
	t.mesh = null
	t.dress = null
	_built.erase(t.key)
	if t.far:
		(t.far as Node3D).visible = true


## Maquette simplifiée d'un carreau : sol tous les FAR_STEP mètres (couleur de la surface),
## et un bloc par maison (murs, toit).
const FAR_STEP := 4.0


func _build_far(t: Dictionary) -> void:
	_model_far(t)
	_place_far(t)


func _place_far(t: Dictionary) -> void:
	root.add_child(t.far)
	(t.far as Node3D).visible = t.node == null
	_settle_late()


## La maquette, encore hors de la scène.
func _model_far(t: Dictionary) -> void:
	_kit = MeshKit.new()
	for piece: Dictionary in t.pieces:
		var pr: Rect2 = piece.rect
		var nx := maxi(1, ceili(pr.size.x / FAR_STEP))
		var ny := maxi(1, ceili(pr.size.y / FAR_STEP))
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var col := PackedColorArray()
		var pat := PackedFloat32Array()
		var shapes := []
		for j in ny + 1:
			for i in nx + 1:
				var q := Vector2(minf(pr.position.x + i * FAR_STEP, pr.end.x), minf(pr.position.y + j * FAR_STEP, pr.end.y))
				var hv := _world.terrain.height(q) if _world.terrain.active() else 0.0
				var sl := _world.terrain.slope(q) if _world.terrain.active() else Vector2.ZERO
				var sh := _city.layer_at(q)
				var look: Array
				if sh.is_empty():
					look = _city._ground_look(q, hv, sl.length(), _world.curb_at(q))
				else:
					var l := _city._layer_look(sh)
					var c: Color = l[0]
					if String(sh.layer).begins_with("crop_"):
						c = Color(String(RuralKit.FAR_CROP.get(String(sh.layer).trim_prefix("crop_"), "#" + c.to_html(false))))
					look = [hv + float(l[2]) * _world.curb_at(q), c, l[1]]
				look[2] = MeshKit.FAR_PATTERN.get(look[2], look[2])
				pos.append(Vector3(q.x, look[0], q.y))
				nrm.append(Vector3(-sl.x, 1.0, -sl.y).normalized())
				col.append(look[1])
				pat.append(look[2])
				shapes.append(sh)
		var verts := PackedVector3Array()
		var vn := PackedVector3Array()
		var vc := PackedColorArray()
		var vp := PackedFloat32Array()
		var va := PackedVector3Array()
		var w := nx + 1
		for j in ny:
			for i in nx:
				var a := j * w + i
				var local: bool = pat[a] == P.plaza or pat[a] == P.court
				for k: int in [a, a + 1, a + w + 1, a, a + w + 1, a + w]:
					va.append(_city._coords(shapes[a], Vector2(pos[k].x, pos[k].z), pos[k].y) if local else Vector3(0.0, pos[k].y, 0.0))
					verts.append(pos[k])
					vn.append(nrm[k])
					vc.append(col[k])
					vp.append(pat[a])
		_kit.add_triangles(verts, vn, vc, vp, PackedFloat32Array(), va)
	for raw: Dictionary in t.buildings:
		var b := Refit.dress(raw)
		var c := Vector2(b.cx, b.cy) if b.has("cx") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
		var rot := deg_to_rad(float(b.get("rot", 0.0))) if _world.is_curved(c) else 0.0
		var lo := _world.base_at(c)
		if _world.is_curved(c):
			for q in CityGen.building_poly(b):
				lo = minf(lo, _world.base_at(q))
		var top: float = storeys(b)[1]
		var wall := Color(b.color)
		_kit.house = veil.number(String(b.id))
		_kit.frame = Transform3D(Basis(Vector3.UP, -rot), Vector3(c.x, 0, c.y))
		_kit.ground = lo
		if b.has("model"):
			var light := String(b.model).trim_suffix("_0") + "_far_0"
			PlantKit.place(_kit, light if PlantKit.has(light) else String(b.model), Vector3(0, _world.base_at(c), 0))
			continue
		_kit.box(0, lo - 0.3, 0, b.w, top + 0.3 + (_world.base_at(c) - lo), b.h, wall.darkened(0.05))
		var ry0 := lo + top + (_world.base_at(c) - lo)
		if b.roof == "gable" or b.roof == "hip":
			var rise := minf(2.6, b.h * 0.27)
			var arr: Array = MeshKit.gable_arrays(b.w + 0.5, b.h + 0.5, rise) if b.roof == "gable" else MeshKit.hip_arrays(b.w + 0.5, b.h + 0.5, rise)
			_kit.pattern = P.roof
			_kit.shape(arr, Vector3(0, ry0 - 0.1, 0), Color(b.roof_color))
			_kit.pattern = P.plain
		elif b.roof == "mansard":
			_kit.shape(MeshKit.frustum_arrays(b.w + 0.2, b.h + 0.2, 2.5, 0.95), Vector3(0, ry0, 0), Color(b.roof_color))
			_kit.box(0, ry0 + 2.3, 0, b.w - 1.7, 0.3, b.h - 1.7, Color("#98a2a8"))
		else:
			_kit.box(0, ry0, 0, b.w, 0.5, b.h, Color(b.roof_color))
	_kit.house = 0
	_unlift()
	for p: Dictionary in t.props:
		if p.type in ["container", "silo", "big_tank", "trawler", "tug", "truck"]:
			_lift(Vector2(p.x, p.y), _float_height(p))
			_kit.house = veil.number(_thing(p))
			PortKit.far(_kit, p, -deg_to_rad(float(p.get("rot", 0.0))))
			_kit.house = 0
			_unlift()
	if _kit.is_empty():
		t.far = Node3D.new()
		return
	var far := MeshInstance3D.new()
	far.layers = Rooms.DECOR_LAYER
	far.name = "Loin_%d_%d" % [t.key.x, t.key.y]
	far.mesh = _kit.build()
	far.material_override = _decor_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not t.rural.is_empty():
		RuralKit.far(t, _world, far, _decor_mat)
	t.far = far


var _water_mat: ShaderMaterial


## La matière de la mer, la même partout (vagues, scintillements) : scripts/render/sea.gdshader.
## L'écume, elle, est peinte par decor.gdshader là où le décor entre dans l'eau.
func _water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = SEA_SHADER
		var chart := SeaMap.texture()
		_water_mat.set_shader_parameter("plain_screen", 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0)
		if chart:
			_water_mat.set_shader_parameter("sea_map", chart)
			_water_mat.set_shader_parameter("area", Vector4(SeaMap.AREA.position.x, SeaMap.AREA.position.y, SeaMap.AREA.size.x, SeaMap.AREA.size.y))
		glow_materials.append(_water_mat)
	return _water_mat


## La mer des quartiers en relief : un seul plan au niveau de l'eau ; la terre le recouvre.
## Le large (étape 22) : une seule nappe d'eau pour les quartiers et la mer autour, là où les bateaux
## vont ; sous elle, un fond de la couleur de celui des quartiers.
const SEA := Rect2(-820, -1460, 2160, 2240)
const SEA_BED := [Rect2(-820, 336, 2160, 444), Rect2(870, -1460, 470, 1796), Rect2(-820, -1460, 580, 1796), Rect2(-820, -1460, 2160, 164)]


func _open_sea() -> void:
	var bed := StandardMaterial3D.new()
	bed.albedo_color = Color("#8f8a78")
	bed.roughness = 1.0
	for r: Rect2 in SEA_BED:
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = r.size
		var mi := MeshInstance3D.new()
		mi.layers = Rooms.DECOR_LAYER
		mi.mesh = floor_mesh
		mi.material_override = bed
		mi.position = Vector3(r.get_center().x, -3.2, r.get_center().y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.add_child(_sea(SEA))


func _sea(r: Rect2) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = r.size
	var sea := MeshInstance3D.new()
	sea.layers = Rooms.DECOR_LAYER
	sea.name = "Mer"
	sea.mesh = plane
	sea.material_override = _water_material()
	sea.position = Vector3(r.get_center().x, Terrain.WATER, r.get_center().y)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waters.append(sea)
	if water == null:
		water = sea
	return sea


## Ce qui est ajouté ensuite est posé sur le relief en p (rien ne change dans les quartiers plats).
func _lift(p: Vector2, h := NAN) -> void:
	var y := _world.base_at(p) if is_nan(h) else h
	_kit.frame = Transform3D(Basis(), Vector3(0, y, 0))
	_kit.ground = y


## Hauteur forcée des objets qui flottent (NAN : posé sur le relief).
static func _float_height(p: Dictionary) -> float:
	if p.type == "boat":
		return Terrain.WATER - CURB
	return Terrain.WATER if p.type in PortKit.AFLOAT else NAN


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


## Passage piéton peint sur la chaussée en relief : bandes seulement sur l'asphalte.
func _crossing_draped(city: CityBuilder, pair: Array) -> void:
	var a: Vector2 = pair[0]
	var b: Vector2 = pair[1]
	var dir := (b - a).normalized()
	var along := StreetNet.left_of(dir)
	var d := 0.3
	while d < a.distance_to(b):
		var p := a + dir * d
		var under := city.layer_at(p)
		if not under.is_empty() and under.layer == "road":
			var look := city._layer_look(under)
			if look[1] == P.setts or look[1] == P.slabs:
				city.paint(p, along, 2.4, 0.42, Refit.D.INLAY, P.inlay)
			else:
				city.paint(p, along, 2.4, 0.4, Refit.D.PAINT if look[1] == P.macadam else C.MARKING)
		d += 0.75


const DECOR_SHADER := preload("res://scripts/render/decor.gdshader")
const P := MeshKit.PATTERN
const POOL_SHADER := preload("res://scripts/render/lamp_pool.gdshader")


## Halos des réverbères : un carré par réverbère, dessiné en un seul maillage.
func _pool_mesh() -> MeshInstance3D:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for q in _pools:
		if q is Array:
			# Reflet dans l'eau : [centre, demi-largeur, demi-longueur], étiré vers la caméra.
			var m: Vector3 = q[0]
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				verts.append(m + Vector3((c.x * 2.0 - 1.0) * float(q[1]), 0, (c.y * 2.0 - 1.0) * float(q[2])))
				uvs.append(c)
				cols.append(Color(1, 0, 0))
			continue
		# Vector3 : x, rayon, y (mâts du port, plus larges qu'un réverbère).
		var p := Vector2(q.x, q.z) if q is Vector3 else q as Vector2
		var r: float = q.y if q is Vector3 else 4.2
		var y := _world.ground_at(p) + 0.03
		var a := Vector3(p.x - r, y, p.y - r)
		var b := Vector3(p.x + r, y, p.y - r)
		var c := Vector3(p.x + r, y, p.y + r)
		var d := Vector3(p.x - r, y, p.y + r)
		verts.append_array([a, b, c, a, c, d])
		uvs.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
		for k in 6:
			cols.append(Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.layers = Rooms.DECOR_LAYER
	mi.name = "HalosReverberes"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _pool_mat
	return mi


## Garage clandestin : rideau de fer et enseigne sur la façade, aire peinte où se garer.
func _chop_shop(g: Dictionary) -> void:
	# L'aire : sol plus clair, bordure à rayures roses et jaunes.
	var cx: float = g.x + g.w / 2.0
	var cz: float = g.y + g.h / 2.0
	_kit.pattern = P.yard
	_kit.box(cx, 0.0, cz, g.w, 0.025, g.h, Color("#b5b0a7"))
	_kit.pattern = P.plain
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
	# Le rideau et l'enseigne s'effacent avec la maison qui les porte.
	_kit.house = veil.nearest(Vector2(g.door.x + 0.5, face - 1.0), 1.0)
	if _kit.house > 0:
		veil.houses[_kit.house - 1].fixed = true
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
	if Refit.covers(Vector2(cx, cz)):
		PlantKit.place(_kit, "emblem_wrench_0", Vector3(dx + g.door.w * 0.33, CURB + 4.0, face + 0.3), 0.0, Vector3.ONE * 1.8, 1.0, {"paint": Color("#a63a2c")})
	_into.add_child(label)
	veil.add_label(_kit.house, label)
	_kit.house = 0


func _ground(g: Dictionary) -> void:
	var cx: float = g.x + g.w / 2.0
	var cz: float = g.y + g.h / 2.0
	if g.kind == "water":
		_kit.box(cx, -2.9, cz, g.w, 2.2, g.h, C.WATER_DEEP)
		var plane := PlaneMesh.new()
		plane.size = Vector2(g.w, g.h)
		var into := _into
		_late.append(func() -> void:
			water = MeshInstance3D.new()
			water.layers = Rooms.DECOR_LAYER
			water.mesh = plane
			water.material_override = _water_material()
			water.position = Vector3(cx, -0.55, cz)
			into.add_child(water)
			waters.append(water))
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


# ———————————————————————— Les maisons ————————————————————————
# Règles d'une façade crédible : rez-de-chaussée de 3,4 m puis étages de 3 m, fenêtres alignées en
# travées régulières, porte sur la rue, mur aveugle là où une autre maison est collée (mitoyen),
# faîtage parallèle à la rue, génoise sous les tuiles, gouttières aux angles. Éléments modelés
# dans Blender (tools/blender/buildings.py).

const GROUND_FLOOR := 3.4
const FLOOR := 3.0
const BAY := 2.5
## Teintes de volets par style de quartier (vert provençal, gris bleuté, gris clair, brun, sauge…).
const SHUTTER_COLORS := {
	"village": ["#8fa8b0", "#7f9a86", "#b0a58c", "#6f8fa8", "#a4794f"],
	"panier": ["#4f8f5a", "#5f8fb3", "#d4d0c6", "#94603e", "#86a865", "#3f8a8f"],
	"port": ["#6f8fb0", "#d4d0c6", "#8c938f"],
	"cours": ["#d4d0c6", "#a7b0b3"],
	"biscuit": ["#8c938f", "#6f8fb0"],
	"pralines": ["#d4d0c6", "#a7b0b3", "#eeeae2"],
	"plage": ["#4f8fc0", "#f2efe8", "#86a865", "#3f7fb8"],
}
const DOOR_COLORS := ["#7a4a2c", "#35506a", "#4f7a5a", "#9a3f30", "#2f4a66", "#a0703f"]

## Centre et angle (radians) de la maison en cours : pour retrouver les positions dans le monde.
var _bc := Vector2.ZERO
var _brot := 0.0
var _bid := ""


## Vrai si, à l'endroit local p (devant un mur), une autre maison ou un mur est collé.
func _blind(p: Vector2) -> bool:
	var w := _bc + (p - _bc).rotated(_brot)
	for c in _world.colliders_near(w, 0.55):
		if (c.tag == "building" or c.tag == "wall") and ZoneWorld.push_out(w, 0.55, c) != Vector2.ZERO:
			return true
	return false


## Étages au-dessus du rez-de-chaussée et hauteur des murs d'une maison.
static func storeys(b: Dictionary) -> Array:
	if b.get("low", false):
		# De plain-pied, au sud de sa rue (étape 35) : murs bas, la caméra voit la rue par-dessus.
		return [0, CURB + 2.9]
	var up := float(b.height) - CURB - GROUND_FLOOR - 0.3
	var n := maxi(0, roundi(up / FLOOR)) if b.get("generated", false) else maxi(0, floori(up / FLOOR + 0.25))
	var top: float = CURB + GROUND_FLOOR + n * FLOOR + 0.3 if b.get("generated", false) else float(b.height)
	return [n, top]


## Ce qui dépasse au-dessus des murs (toit, dômes, enseigne).
static func roof_of(b: Dictionary) -> float:
	return float(b.model_roof) if b.has("model_roof") else {"gable": 2.4, "hip": 2.6, "mansard": 2.7, "shed": 2.0, "spire": 6.0}.get(String(b.roof), 0.6)


## Une façade : travées régulières, porte au milieu côté rue, rien du tout sur un mur mitoyen.
func _facade(b: Dictionary, side: String, door: bool, look: Dictionary) -> void:
	var horizontal := side == "n" or side == "s"
	var length: float = b.w if horizontal else b.h
	var place := func(t: float, out: float) -> Array:
		match side:
			"s": return [Vector2(b.x + t, b.y + b.h + out), 0.0]
			"n": return [Vector2(b.x + b.w - t, b.y - out), PI]
			"e": return [Vector2(b.x + b.w + out, b.y + b.h - t), PI / 2]
			_: return [Vector2(b.x - out, b.y + t), -PI / 2]
	var put := func(model: String, t: float, y: float, paint := {}, lit := false, out := 0.0) -> void:
		var at: Array = place.call(t, out)
		var q: Vector2 = at[0]
		PlantKit.place(_kit, model, Vector3(q.x, y, q.y), at[1], Vector3.ONE, 1.0, paint, lit)
	var n_bays := maxi(1, floori((length - 1.0) / BAY))
	var span := (length - 1.0) / n_bays
	var bays: Array[float] = []
	for k in n_bays:
		bays.append(0.5 + span * (k + 0.5))
	var levels: int = look.floors
	var y0 := CURB
	var door_bay := n_bays / 2 if door else -1
	var shutters: bool = look.shutters and span >= 2.2
	var paint := {"shutter": look.shutter_color, "door": look.door_color}
	var blind := 0
	for k in n_bays:
		var t: float = bays[k]
		var probe: Array = place.call(t, 1.0)
		if not door and _blind(probe[0]):
			blind += 1
			continue
		# Rez-de-chaussée : la porte, ou une fenêtre haute à volets pleins (un commerce : sa devanture).
		if door and not look.shop.is_empty():
			pass
		elif k == door_bay:
			put.call("door_1" if look.wide_door else "door_0", t, y0, paint)
			put.call("lantern_0", t + (0.95 if look.wide_door else 0.8), y0 + 2.5, {}, true)
			var lq: Vector2 = place.call(t + 0.9, 0.55)[0]
			_light(Vector3(lq.x, y0 + 2.5, lq.y), "wall")
		else:
			put.call("window_0", t, y0 + 1.0, paint, _rng.randf() < 0.6)
			if shutters:
				put.call("shutters_flat_0", t, y0 + 1.0, paint)
		# Étages.
		for f in levels:
			var level := y0 + GROUND_FLOOR + f * FLOOR
			var tall: bool = look.tall_windows and f < 2
			var lit := _rng.randf() < 0.65
			var balcony: bool = f == 0 and door and look.balcony and (k == door_bay or (n_bays >= 4 and (k == 0 or k == n_bays - 1)))
			if tall or balcony:
				put.call("window_1", t, level + 0.1, paint, lit)
				if shutters:
					put.call("shutters_1", t, level + 0.1, paint)
				if balcony:
					put.call("balcony_0", t, level + 0.02)
			else:
				put.call("window_0", t, level + 0.9, paint, lit)
				if shutters:
					put.call("shutters_0", t, level + 0.9, paint)
				var roll := absi(hash(_bid + side + str(k) + str(f))) % 100
				if roll < look.flowers:
					put.call("flowerbox_0" if roll % 2 == 0 else "flowerbox_1", t, level + 0.9)
				elif roll > 93 and not door:
					put.call("ac_0", t, level + 0.05)
	if door and not look.shop.is_empty():
		_shop_ground(b, side, length, bays[door_bay], look)
	if door and look.has("refit"):
		var dress := func(model: String, t: float, y: float, colors := {}, scale := 1.0, out := 0.0) -> void:
			var at: Array = place.call(t, out)
			# Plantes plaquées au mur : dans le maillage sans ombre portée (elles s'y dessinent pour la moitié du prix).
			var into := _roofs() if model.begins_with("climb_") or model.begins_with("spill_") else _kit
			PlantKit.place(into, model, Vector3(at[0].x, y, at[0].y), Refit.face_viewer(at[1], _brot) if model.begins_with("emblem_") else at[1], Vector3.ONE * scale, 1.0, colors, true)
		Refit.facade(b, length, bays, door_bay, look, dress, func(t: float, y: float, out: float, kind: String) -> void:
			var q: Vector2 = place.call(t, out)[0]
			_light(Vector3(q.x, y, q.y), kind))
	# Gouttières aux deux angles de la façade sur rue.
	if door:
		for t in [0.12, length - 0.12]:
			var at: Array = place.call(t, 0.08)
			var q: Vector2 = at[0]
			_kit.cylinder(q.x, 0.0, q.y, 0.055, 0.055, look.top - 0.1, Color("#8e8e89"), 6)


const SHOPS := preload("res://data/storefronts.gd")


## Rez-de-chaussée commerçant d'une maison (décor) : bandeau à la couleur du commerce avec son
## nom, grandes vitrines éclairées le soir, porte vitrée, store rayé, enseigne en drapeau.
func _shop_ground(b: Dictionary, side: String, length: float, t_door: float, look: Dictionary) -> void:
	var def: Dictionary = SHOPS.KINDS.get(String(look.shop.kind), SHOPS.KINDS.epicerie)
	var color := Color(String(Refit.D.SHOPS.get(String(look.shop.kind), def).color)) if look.has("refit") else Color(def.color)
	var frame := color.darkened(0.3)
	var horizontal := side == "s" or side == "n"
	var out_dir: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[side]
	var along: Vector2 = {"s": Vector2(1, 0), "n": Vector2(-1, 0), "e": Vector2(0, -1), "w": Vector2(0, 1)}[side]
	var origin: Vector2 = {"s": Vector2(b.x, b.y + b.h), "n": Vector2(b.x + b.w, b.y), "e": Vector2(b.x + b.w, b.y + b.h), "w": Vector2(b.x, b.y)}[side]
	var at := func(t: float, o: float) -> Vector2:
		return origin + along * t + out_dir * o
	var slab := func(t: float, o: float, y0: float, w: float, h: float, depth: float, c: Color, r := 0.03) -> void:
		var q: Vector2 = at.call(t, o)
		_kit.box(q.x, y0, q.y, w if horizontal else depth, h, depth if horizontal else w, c, r)
	var top := CURB + GROUND_FLOOR - 0.2
	var dw := 1.3
	# Bandeau d'enseigne.
	slab.call(length / 2.0, 0.07, top - 0.75, length - 0.3, 0.68, 0.14, color, 0.05)
	slab.call(length / 2.0, 0.1, top - 0.82, length - 0.2, 0.08, 0.18, frame, 0.02)
	# Vitrines de part et d'autre de la porte.
	for seg in [[0.35, t_door - dw / 2.0 - 0.2], [t_door + dw / 2.0 + 0.2, length - 0.35]]:
		var t0: float = seg[0]
		var t1: float = seg[1]
		if t1 - t0 < 0.8:
			continue
		var mid := (t0 + t1) / 2.0
		slab.call(mid, 0.04, CURB, t1 - t0, 0.5, 0.12, frame, 0.03)
		_kit.glow = 1.0
		slab.call(mid, 0.025, CURB + 0.5, t1 - t0, top - 0.9 - CURB - 0.5, 0.04, C.WINDOW_GLASS.lightened(0.12), 0.0)
		_kit.glow = 0.0
		var n := maxi(1, roundi((t1 - t0) / 1.6))
		for k in n + 1:
			slab.call(t0 + (t1 - t0) * k / n, 0.05, CURB + 0.5, 0.08, top - 0.9 - CURB - 0.5, 0.08, frame, 0.02)
	# Vitrines éclairées la nuit : flaques de lumière chaude sur le trottoir (étape 20).
	var pk := 0.0
	while pk < length:
		_pools.append(at.call(minf(length / 2.0, 2.0) + pk, 2.0))
		var lit: Vector2 = at.call(minf(length / 2.0, 2.0) + pk, 1.5)
		_light(Vector3(lit.x, CURB + 2.0, lit.y), "shop")
		pk += 5.0
	# Porte vitrée dans son encadrement.
	_kit.glow = 1.0
	slab.call(t_door, 0.025, CURB, dw - 0.1, 2.3, 0.04, C.WINDOW_GLASS.lightened(0.05), 0.0)
	_kit.glow = 0.0
	for sx in [-1.0, 1.0]:
		slab.call(t_door + sx * dw / 2.0, 0.05, CURB, 0.1, 2.4, 0.1, frame, 0.02)
	slab.call(t_door, 0.05, CURB + 2.35, dw + 0.1, 0.1, 0.1, frame, 0.02)
	# Store en toile rayée, au-dessus des vitrines.
	if def.get("awning", false) or look.has("refit"):
		var stripes := maxi(2, floori((length - 0.6) / 0.5))
		var sw := (length - 0.6) / stripes
		var tilt := Vector3(out_dir.y * 0.3, 0, -out_dir.x * 0.3)
		for k in stripes:
			var t := 0.3 + sw * (k + 0.5)
			var col := color if k % 2 == 0 else Color("#ecdcbc" if look.has("refit") else "#f3eee2")
			var q: Vector2 = at.call(t, 0.6)
			_kit.shape(MeshKit.rounded_box(sw if horizontal else 1.2, 0.05, 1.2 if horizontal else sw, 0.0, 1), Vector3(q.x, top - 0.95, q.y), col, tilt)
			var e: Vector2 = at.call(t, 1.17)
			_kit.box(e.x, top - 1.36, e.y, sw if horizontal else 0.04, 0.22, 0.04 if horizontal else sw, col, 0.0)
	# Enseigne en drapeau : croix verte de la pharmacie, losange rouge du tabac.
	var flag := String(def.get("flag", ""))
	if flag != "" and not look.has("refit"):
		var q: Vector2 = at.call(0.5, 0.45)
		var y := top + 0.35
		_kit.box(q.x, y - 0.03, q.y, 0.06 if horizontal else 0.5, 0.06, 0.5 if horizontal else 0.06, Color("#3a3a3a"))
		var f: Vector2 = at.call(0.5, 0.75)
		_kit.glow = 1.0
		if flag == "cross":
			var g := Color("#2fc36a")
			_kit.box(f.x, y, f.y, 0.12 if horizontal else 0.6, 0.6, 0.6 if horizontal else 0.12, g, 0.02)
			_kit.box(f.x, y + 0.2, f.y, 0.12 if horizontal else 0.2, 0.2, 0.2 if horizontal else 0.12, g, 0.0)
			_kit.box(f.x, y + 0.2, f.y, 0.13 if horizontal else 0.6, 0.2, 0.6 if horizontal else 0.13, g, 0.0)
			_kit.box(f.x, y, f.y, 0.14 if horizontal else 0.2, 0.6, 0.2 if horizontal else 0.14, g, 0.0)
		else:
			var rot := Vector3(PI / 4, 0, 0) if horizontal else Vector3(0, 0, PI / 4)
			_kit.shape(MeshKit.rounded_box(0.12 if horizontal else 0.45, 0.45, 0.45 if horizontal else 0.12, 0.03, 1), Vector3(f.x, y + 0.3, f.y), Color("#d8382c"), rot)
		_kit.glow = 0.0
	# Nom du commerce sur le bandeau.
	var lp: Vector2 = at.call(length / 2.0, 0.16)
	var xf := _kit.frame * Transform3D(Basis(Vector3.UP, {"s": 0.0, "n": PI, "e": PI / 2, "w": -PI / 2}[side]), Vector3(lp.x, top - 0.41, lp.y))
	var into := _into
	var house := _kit.house
	var sign_text := String(look.shop.name)
	_late.append(func() -> void:
		var label := Label3D.new()
		label.text = sign_text
		label.font_size = 80
		label.pixel_size = 0.0055
		label.modulate = Color("#fbf6ea")
		label.outline_size = 0
		label.transform = xf
		into.add_child(label)
		veil.add_label(house, label))


## Pose une maison : tournée le long de sa rue s'il le faut, sur le relief, avec un soubassement
## de pierre jusqu'au point le plus bas du terrain.
func _place_building(raw: Dictionary) -> void:
	var b := Refit.dress(raw)
	var c := Vector2(b.cx, b.cy) if b.has("cx") else Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0)
	_bc = c
	_brot = 0.0
	if not _world.is_curved(c):
		_building(b)
		return
	var rot := deg_to_rad(float(b.get("rot", 0.0)))
	_brot = rot
	var lift := _door_lift(b, c)
	var lo := lift
	for p in CityGen.building_poly(b):
		lo = minf(lo, _world.base_at(p))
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
	var h := absi(hash(b.id))
	# Tuiles plus ou moins neuves, délavées ou foncées d'une maison à l'autre (vu du dessus, ce sont
	# les toits qu'on voit le plus).
	var roof_color := Color(b.roof_color)
	roof_color = roof_color.lightened(((h / 11) % 5) * 0.035) if (h / 5) % 2 == 0 else roof_color.darkened(((h / 11) % 5) * 0.04)
	roof_color.s *= 0.9 + ((h / 13) % 4) * 0.06
	_bid = String(b.id)
	var st: Array = storeys(b)
	var top: float = st[1]
	var style := _style if SHUTTER_COLORS.has(_style) else "panier"
	var shutter_list: Array = SHUTTER_COLORS[style]
	var look := {
		"floors": st[0], "top": top,
		"shutters": b.get("shutters", style != "biscuit" and h % 5 != 0),
		"shutter_color": Color(shutter_list[(h / 7) % shutter_list.size()]),
		"door_color": Color(DOOR_COLORS[(h / 3) % DOOR_COLORS.size()]),
		"wide_door": b.w >= 9.0 and h % 2 == 0,
		"tall_windows": style in ["cours", "pralines"] or (style in ["panier", "village"] and h % 3 == 0),
		"balcony": style != "biscuit" and h % 3 != 1,
		"flowers": 16 if style in ["panier", "plage", "pralines", "village"] else 5,
		"shop": b.get("shop", {}),
	}
	var refit: bool = b.get("refit", false)
	if refit:
		roof_color = Color(b.roof_color)
		look.shutters = true
		look.balcony = h % 4 != 1
		look.flowers = 0
		var blinds: Array = Refit.area(_bc if b.has("cx") else Vector2(cx, cz)).get("shutters", ["#3f6b6e"])
		look.shutter_color = Color(blinds[(h / 7) % blinds.size()])
		look.door_color = Color(Refit.D.DOORS[(h / 3) % Refit.D.DOORS.size()])
		look.refit = true
	if b.has("use"):
		YardKit.work_building(_kit, b, top, _blind)
		return
	if b.has("model"):
		# Étape 41 : un monument sculpté d'un bloc dans Blender (façade vers le sud).
		PlantKit.place(_kit, String(b.model), Vector3(cx, 0.0, cz), 0.0, Vector3.ONE, 1.0, {}, true)
		return
	# Murs : arêtes nettes, soubassement de pierre, bandeau au-dessus du rez-de-chaussée.
	var brick: bool = style == "biscuit" and color.s > 0.45
	_kit.pattern = P.brick if brick else P.plaster
	# Arêtes adoucies, comme une maison de maquette moulée.
	_kit.box(cx, 0.1, cz, b.w, top - 0.1, b.h, color, 0.14)
	_kit.pattern = P.stone
	_kit.box(cx, -0.3, cz, b.w + 0.08, 0.3 + CURB + 0.55, b.h + 0.08, shade(color, 0.78).lerp(C.STONE, 0.5))
	_kit.pattern = P.plain
	var band := shade(color, 1.07).lerp(C.STONE, 0.3)
	if st[0] > 0:
		_kit.box(cx, CURB + GROUND_FLOOR - 0.12, cz, b.w + 0.1, 0.14, b.h + 0.1, band)
	# Beaux immeubles : chaînes d'angle en pierre et bandeau à chaque étage.
	if b.roof == "mansard" or (style == "pralines" and h % 2 == 0) or (style == "panier" and h % 6 == 0):
		if b.roof == "mansard":
			for f in range(1, int(st[0])):
				_kit.box(cx, CURB + GROUND_FLOOR + f * FLOOR - 0.08, cz, b.w + 0.08, 0.1, b.h + 0.08, band)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_kit.box(cx + sx * (b.w / 2.0 - 0.2), CURB + 0.55, cz + sz * (b.h / 2.0 - 0.2), 0.5, top - 1.1, 0.5, band)
	if refit and String(b.get("door", "")) != "":
		Refit.trim(_kit, b, String(b.door), cx, cz, top, color)
	for side in ["n", "s", "e", "w"]:
		_facade(b, side, b.get("door", "") == side, look)
	var over := 0.35
	match b.roof:
		"gable":
			# Faîtage parallèle à la rue (à la façade de la porte).
			var door_side := String(b.get("door", ""))
			var along_x: bool = door_side in ["s", "n"] or (door_side == "" and b.w >= b.h)
			var length: float = (b.w if along_x else b.h) + over * 2
			var half: float = (b.h if along_x else b.w) / 2.0
			var rise := minf(2.6, half * 0.55)
			# Le toit est abaissé pour que sa sous-face touche le haut des murs (pas de jour).
			var drop := rise * over / (half + over)
			var base := top - drop
			_genoise(cx, cz, b.w, b.h, top, along_x, roof_color)
			_kit.pattern = P.roof
			_kit.shape(MeshKit.gable_arrays(length, (half + over) * 2, rise, false), Vector3(cx, base, cz), Refit.under_tiles(roof_color) if refit else roof_color, Vector3(0, 0.0 if along_x else PI / 2, 0))
			if refit:
				Refit.tiles(_roofs(), Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI / 2), Vector3(cx, base, cz)), length, (half + over) * 2, rise, roof_color, false, _bid)
			# Pignons : le mur monte en triangle sous le toit.
			_kit.pattern = P.plaster
			_kit.shape(MeshKit.gable_ends(length - over * 2, half * 2, rise - drop - 0.02), Vector3(cx, top, cz), color, Vector3(0, 0.0 if along_x else PI / 2, 0))
			_kit.pattern = P.plain
			var cs := Vector2((b.w * 0.28) if along_x else 0.0, 0.0 if along_x else b.h * 0.28) * (1.0 if h % 2 == 0 else -1.0)
			PlantKit.place(_kit, "chimney_0", Vector3(cx + cs.x, base + rise * 0.55, cz + cs.y), 0.0 if along_x else PI / 2, Vector3.ONE, 1.0, Refit.chimney(color) if refit else {})
			YardKit.pitched_extras(_kit, b, base, rise, half, over, along_x)
		"mansard":
			YardKit.mansard(_kit, b, top, _blind)
		"spire":
			var r := minf(b.w, b.h) * 0.62
			_kit.pattern = P.roof
			_kit.cylinder(cx, top, cz, 0.0, r, r * 3.2, roof_color, 8)
			_kit.pattern = P.plain
			_kit.sphere(cx, top + r * 3.2 + 0.15, cz, 0.18, Color("#c9a44a"), 1, 8)
		"hip":
			var half := minf(b.w, b.h) / 2.0
			var rise := minf(3.0, half * 0.55)
			var drop := rise * over / (half + over)
			_genoise(cx, cz, b.w, b.h, top, true, roof_color)
			_genoise(cx, cz, b.w, b.h, top, false, roof_color)
			_kit.pattern = P.roof
			_kit.shape(MeshKit.hip_arrays(b.w + over * 2, b.h + over * 2, rise), Vector3(cx, top - drop, cz), Refit.under_tiles(roof_color) if refit else roof_color)
			if refit:
				var wide: bool = b.w >= b.h
				Refit.tiles(_roofs(), Transform3D(Basis(Vector3.UP, 0.0 if wide else PI / 2), Vector3(cx, top - drop, cz)),
					maxf(b.w, b.h) + over * 2, minf(b.w, b.h) + over * 2, rise, roof_color, true, _bid)
			_kit.pattern = P.plain
			PlantKit.place(_kit, "chimney_0", Vector3(cx + b.w * 0.2, top - drop + rise * 0.45, cz - b.h * 0.12), 0.0, Vector3.ONE, 1.0, Refit.chimney(color) if refit else {})
		"terrace":
			Refit.terrace(_kit, b, cx, cz, top, color)
		_:
			# Toit-terrasse : acrotère avec couvertine de pierre, sol gravillonné, quelques équipements.
			var gravel := Color("#a19d95")
			_kit.box(cx, top - 0.05, cz, b.w - 0.1, 0.06, b.h - 0.1, gravel)
			_kit.pattern = P.plaster
			for e in [[0.0, -b.h / 2.0 + 0.1, b.w, 0.2], [0.0, b.h / 2.0 - 0.1, b.w, 0.2], [-b.w / 2.0 + 0.1, 0.0, 0.2, b.h], [b.w / 2.0 - 0.1, 0.0, 0.2, b.h]]:
				_kit.box(cx + e[0], top, cz + e[1], e[2], 0.5, e[3], color)
			_kit.pattern = P.plain
			_kit.box(cx, top + 0.5, cz, b.w + 0.08, 0.06, b.h + 0.08, C.STONE)
			_kit.box(cx, top + 0.5, cz, b.w - 0.32, 0.07, b.h - 0.32, gravel)
			if b.w > 5.0 and b.h > 5.0:
				YardKit.terrace_extras(_kit, b, top + 0.07, style in ["panier", "plage", "pralines", "village"])


## Génoise : deux rangs de tuiles en encorbellement sous l'avancée du toit, le long des deux murs
## parallèles au faîtage (along_x : murs nord et sud).
func _genoise(cx: float, cz: float, w: float, d: float, top: float, along_x: bool, roof_color: Color) -> void:
	var tile := roof_color.lerp(Color("#c9a58a"), 0.35)
	for sgn in [-1.0, 1.0]:
		if along_x:
			var z: float = cz + sgn * d / 2.0
			_kit.box(cx, top - 0.3, z + sgn * 0.05, w + 0.1, 0.13, 0.12, tile.darkened(0.08))
			_kit.box(cx, top - 0.17, z + sgn * 0.11, w + 0.22, 0.13, 0.24, tile)
		else:
			var x: float = cx + sgn * w / 2.0
			_kit.box(x + sgn * 0.05, top - 0.3, cz, 0.12, 0.13, d + 0.1, tile.darkened(0.08))
			_kit.box(x + sgn * 0.11, top - 0.17, cz, 0.24, 0.13, d + 0.22, tile)


## Arbre modelé dans Blender : essence choisie selon le quartier (ou imposée), taille et teinte variées.
func _tree(x: float, z: float, species := "", size := 1.0) -> void:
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
	var s := (0.88 + float((h / 7) % 100) / 100.0 * 0.3) * size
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


## Ce que vend un étal de marché : 0 fruits et légumes, 1 fleurs, 2 fromages.
static func stall_kind(p: Dictionary) -> int:
	return absi(hash(Vector2(snappedf(p.x, 0.1), snappedf(p.y, 0.1)))) % 3


func _prop(p: Dictionary) -> void:
	var ry := -deg_to_rad(p.get("rot", 0.0))
	var px: float = p.x
	var pz: float = p.y
	# Position d'un point exprimé dans le repère de l'objet.
	var local := func(lx: float, lz: float) -> Vector3:
		return Vector3(px + lx * cos(ry) + lz * sin(ry), 0, pz - lx * sin(ry) + lz * cos(ry))
	var rot := Vector3(0, ry, 0)
	if YardKit.prop(_kit, _world, p, ry, _style):
		return
	if RuralKit.prop(_kit, p, ry):
		return
	if PortKit.prop(_kit, p, ry):
		if p.type in ["light_mast", "ck_mast"]:
			_light(Vector3(p.x + 1.5, 9.0, p.y + 5.0), "mast")
			_pools.append(Vector3(px, 17.0, pz))
		return
	var accent := Color(p.get("color", C.CORAL))
	match p.type:
		"tree":
			_tree(px, pz, String(p.get("species", "")), float(p.get("size", 1.0)))
		"lamp":
			# Réverbère en fonte modelé (street_kit) ; sa lanterne s'allume la nuit.
			# Comme le mobilier qu'on renverse, il est affiché à part (StreetPropsView) : il peut plier.
			if not loose_props:
				PlantKit.place(_kit, "lamp_0", Vector3(px, CURB, pz), ry)
			_pools.append(Vector2(px, pz))
			_light(Vector3(px, CURB + 3.4, pz), "lamp")
		"bench":
			PlantKit.place(_kit, "bench_0", Vector3(px, CURB, pz), ry)
		"traffic_light":
			if not loose_props:
				PlantKit.place(_kit, "traffic_light_0", Vector3(px, CURB, pz), ry)
		"sign":
			if not loose_props:
				PlantKit.place(_kit, "sign_%s_0" % p.get("sign", "priority"), Vector3(px, CURB, pz), ry)
		"bin":
			if not loose_props:
				PlantKit.place(_kit, "bin_0", Vector3(px, CURB, pz), ry)
		"cafe_table":
			if not loose_props:
				PlantKit.place(_kit, "cafe_table_0", Vector3(px, CURB, pz), ry, Vector3.ONE, 1.0, {"paint": accent})
				if p.get("parasol", false):
					PlantKit.place(_kit, "parasol_0", Vector3(px, CURB, pz), ry, Vector3(0.95, 1.0, 0.95), 1.0, {"paint": accent})
		"fountain":
			# Fontaine modelée pour 3 m de rayon, mise à l'échelle (la hauteur suit moins).
			var r: float = p.get("size", 3.0)
			PlantKit.place(_kit, "fountain_0", Vector3(px, CURB, pz), ry, Vector3(r / 3.0, clampf(r / 3.0, 0.75, 1.2), r / 3.0))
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
			var cloth := {"paint": accent}
			if Refit.covers(Vector2(px, pz)):
				# Toiles teintes et écrues, jamais blanc pur.
				cloth = {"paint": accent.lerp(Color("#8a4a34"), 0.3), "white": Color("#e8d5b0")}
			PlantKit.place(_kit, "stall_%d" % stall_kind(p), Vector3(px, CURB, pz), ry, Vector3.ONE, 1.0, cloth)
		"bus_shelter":
			PlantKit.place(_kit, "bus_shelter_0", Vector3(px, CURB, pz), ry)
			_pools.append(Vector2(px, pz))
			_light(Vector3(px, CURB + 2.1, pz), "shelter")
		"bus_pole":
			if not loose_props:
				PlantKit.place(_kit, "bus_pole_0", Vector3(px, CURB, pz), ry)
		"barrier":
			var size: float = p.get("size", 4.0)
			var n := maxi(2, roundi(size / 0.8))
			for i in n:
				var l: Vector3 = local.call(-size / 2 + (i + 0.5) * (size / n), 0.0)
				_kit.shape(MeshKit.rounded_box(size / n - 0.02, 0.35, 0.12, 0.04, 1), l + Vector3(0, 0.75, 0), C.WHITE if i % 2 else C.CORAL, rot)
			for lx in [-size / 2 + 0.2, size / 2 - 0.2, 0.0]:
				_kit.shape(MeshKit.rounded_box(0.12, 1.0, 0.5, 0.04, 1), local.call(lx, 0.0) + Vector3(0, 0.5, 0), C.METAL, rot)
		"crates":
			if loose_props:
				return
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
			PlantKit.place(_kit, "bollard_0", Vector3(px, CURB, pz), ry)
		"palm":
			_tree(px, pz, "palm")
		"parasol":
			if not loose_props:
				PlantKit.place(_kit, "parasol_0", Vector3(px, CURB, pz), ry, Vector3.ONE, 1.0, {"paint": accent})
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
			# Pointu (barque marseillaise) modelé pour 5 m, étiré à la longueur voulue.
			var len: float = p.get("size", 5.0)
			PlantKit.place(_kit, "boat_0", Vector3(px, CURB, pz), ry, Vector3(len / 5.0, 1, 1), 1.0,
				{"paint": accent, "paint2": shade(accent, 0.8)})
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


## Meuble de boutique en modules de 1 m le long de son grand côté ; la façade des modules regarde
## vers « toward ». Renvoie l'endroit pour la caisse (x, z) et l'angle (w).
func _furnish(f: Dictionary, model: String, toward: Vector2, paint := {}) -> Vector4:
	var w: float = f.w
	var h: float = f.h
	var along_x := w >= h
	var long := w if along_x else h
	var depth := h if along_x else w
	var n := maxi(1, roundi(long))
	var step := long / n
	var fx: float = f.x + w / 2.0
	var fz: float = f.y + h / 2.0
	var ry: float
	if along_x:
		ry = 0.0 if toward.y > fz else PI
	else:
		ry = PI / 2 if toward.x > fx else -PI / 2
	for k in n:
		var o := -long / 2.0 + (k + 0.5) * step
		var p := Vector3(fx + (o if along_x else 0.0), CURB, fz + (0.0 if along_x else o))
		PlantKit.place(_kit, model, p, ry, Vector3(step, 1, depth), 1.0, paint)
	var off := long * 0.25 if n > 1 else 0.0
	return Vector4(fx + (off if along_x else 0.0), 0.0, fz + (0.0 if along_x else off), ry)


## Devanture d'une boutique sur le mur de la porte, et un étage d'habitation au-dessus.
## panes : reçoit les vitres qui éclairent (rue témoin).
func _shopfront(fk: MeshKit, d: Dictionary, wall_color: Color, shop_color: Color, panes: MeshKit) -> void:
	var side: String = d.door.side
	var horizontal := side == "s" or side == "n"
	var length: float = d.w if horizontal else d.h
	var out_dir: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[side]
	var origin := Vector2(d.x, d.y)
	match side:
		"s": origin = Vector2(d.x, d.y + d.h)
		"e": origin = Vector2(d.x + d.w, d.y)
	var along := Vector2(1, 0) if horizontal else Vector2(0, 1)
	var at := func(t: float, o: float) -> Vector2:
		return origin + along * t + out_dir * o
	# Pavé le long du mur : t (centre, le long du mur), o (vers la rue), largeur, hauteur, épaisseur.
	var slab := func(t: float, o: float, y0: float, w: float, h: float, depth: float, color: Color, r := 0.03) -> void:
		var q: Vector2 = at.call(t, o)
		fk.box(q.x, y0, q.y, w if horizontal else depth, h, depth if horizontal else w, color, r)
	var t_door: float = float(d.door.at) * length
	var dw: float = d.door.width
	var frame := shop_color.darkened(0.25)
	if d.get("facade", "") == "villa":
		_villa_front(fk, d, wall_color, shop_color, slab, at, length, t_door)
		return
	if d.get("facade", "") == "porch":
		_porch(fk, d, slab, at, t_door)
		return
	if d.get("facade", "") == "club":
		_club_front(fk, d, wall_color, slab, length)
		return
	if d.get("facade", "") == "relais":
		# Le Relais du Soleil : un toit-terrasse bordé de bleu canard ; la façade et ses lampes sont posées par _neon.
		var mid := Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0)
		fk.box(mid.x, d.height - 0.05, mid.y, d.w + 0.2, 0.2, d.h + 0.2, Color("#e9d6ae"), 0.05)
		for sz: float in [-1.0, 1.0]:
			fk.box(mid.x, d.height + 0.1, mid.y + sz * (d.h / 2.0 + 0.02), d.w + 0.3, 0.3, 0.26, Color("#2f9aa0"), 0.05)
		for sx: float in [-1.0, 1.0]:
			fk.box(mid.x + sx * (d.w / 2.0 + 0.02), d.height + 0.1, mid.y, 0.26, 0.3, d.h + 0.3, Color("#2f9aa0"), 0.05)
		PlantKit.place(fk, "ac_0", Vector3(mid.x + 3.6, d.height + 0.1, mid.y - 1.4), 0.0, Vector3.ONE * 1.6)
		return
	if d.get("facade", "") == "cave":
		return
	if d.get("facade", "") == "service":
		_service_front(fk, d, wall_color, shop_color, slab, at, length, t_door)
		return
	if d.get("home", false):
		# Le studio (étape 19) : une façade d'habitation, pas de vitrine. Fenêtres à volets, porte en bois.
		for t in [t_door - 2.6, t_door + 2.6]:
			if t > 0.9 and t < length - 0.9:
				var q: Vector2 = at.call(t, 0.0)
				var r: float = {"s": 0.0, "n": PI, "e": PI / 2, "w": -PI / 2}[side]
				var paint := {"shutter": Color("#4f8f5a") if Refit.place(d).is_empty() else shop_color}
				PlantKit.place(fk, "window_0", Vector3(q.x, CURB + 0.85, q.y), r, Vector3.ONE, 1.0, paint)
				PlantKit.place(fk, "shutters_0", Vector3(q.x, CURB + 0.85, q.y), r, Vector3.ONE, 1.0, paint)
		for sx in [-1.0, 1.0]:
			slab.call(t_door + sx * (dw / 2.0 + 0.08), 0.05, CURB, 0.16, 2.4, 0.14, Color("#d8cdb8"), 0.03)
		slab.call(t_door, 0.05, CURB + 2.3, dw + 0.32, 0.18, 0.16, Color("#d8cdb8"), 0.03)
		_upper_floor(fk, d, wall_color)
		return
	if Refit.place(d).get("civic", false):
		# Un bâtiment public n'a ni vitrine ni store (étape 42).
		CivicFront.ground(fk, d, slab, at, length, t_door)
		_upper_floor(fk, d, wall_color)
		CivicFront.pediment(fk, at, t_door, d.height + 3.0, {"paint": shop_color})
		return
	# Bandeau de l'enseigne sur toute la largeur.
	slab.call(length / 2.0, 0.08, d.height - 1.05, length - 0.2, 0.9, 0.16, shop_color, 0.06)
	slab.call(length / 2.0, 0.12, d.height - 1.12, length - 0.1, 0.1, 0.2, frame, 0.03)
	# Vitrines de part et d'autre de la porte : soubassement, glace, montants.
	var h_goods := absi(hash(String(d.id)))
	for seg in [[0.45, t_door - dw / 2.0 - 0.35], [t_door + dw / 2.0 + 0.35, length - 0.45]]:
		var t0: float = seg[0]
		var t1: float = seg[1]
		if t1 - t0 < 0.9:
			continue
		var mid := (t0 + t1) / 2.0
		slab.call(mid, 0.04, CURB, t1 - t0, 0.55, 0.12, frame, 0.03)
		# Rue témoin (étape 39) : la boutique est éclairée même en plein jour, le verre a la couleur de ses lampes.
		var lit_up := Refit.witness(Vector2(d.x, d.y))
		if lit_up:
			var glass: Vector2 = at.call(mid, 0.03)
			panes.box(glass.x, CURB + 0.55, glass.y, t1 - t0 if horizontal else 0.05, 1.95, 0.05 if horizontal else t1 - t0, Color("#ffcf80"), 0.0)
			var spill: Vector2 = at.call(mid, 1.6)
			_light(Vector3(spill.x, CURB + 1.7, spill.y), "shop")
			_window_goods(slab, t0, t1, h_goods + int(t0 * 10.0))
		else:
			slab.call(mid, 0.03, CURB + 0.55, t1 - t0, 1.95, 0.05, C.WINDOW_GLASS.lightened(0.08), 0.0)
		slab.call(mid, 0.05, CURB + 2.45, t1 - t0 + 0.1, 0.12, 0.1, frame, 0.03)
		var n := maxi(1, roundi((t1 - t0) / 1.3))
		for k in n + 1:
			slab.call(t0 + (t1 - t0) * k / n, 0.06, CURB + 0.55, 0.09, 1.95, 0.09, frame, 0.02)
	# Encadrement de la porte.
	for sx in [-1.0, 1.0]:
		slab.call(t_door + sx * (dw / 2.0 + 0.06), 0.05, CURB, 0.12, 2.35, 0.12, frame, 0.03)
	# Store en toile rayée : pente vers la rue, festons au bord (pas au commissariat).
	var stripes := maxi(2, floori((length - 0.6) / 0.5)) if d.get("awning", true) else 0
	var sw := (length - 0.6) / stripes
	var tilt := Vector3(out_dir.y * 0.32, 0, -out_dir.x * 0.32)
	for k in stripes:
		var t := 0.3 + sw * (k + 0.5)
		var col := shop_color if k % 2 == 0 else Color("#f6f1e6" if Refit.place(d).is_empty() else "#ecdcbc")
		var q: Vector2 = at.call(t, 0.62)
		fk.shape(MeshKit.rounded_box(sw if horizontal else 1.25, 0.05, 1.25 if horizontal else sw, 0.0, 1), Vector3(q.x, CURB + 2.72, q.y), col, tilt)
		var e: Vector2 = at.call(t, 1.22)
		fk.box(e.x, CURB + 2.3, e.y, sw if horizontal else 0.04, 0.24, 0.04 if horizontal else sw, col, 0.0)
		fk.sphere(e.x, CURB + 2.3, e.y, sw * 0.5, col, 0.45, 10)
	_upper_floor(fk, d, wall_color)


## Une villa (étape 41) : perron à colonnes et balcon au-dessus de la porte, fenêtres à volets, étage, plaque de laiton.
func _villa_front(fk: MeshKit, d: Dictionary, wall_color: Color, trim: Color, slab: Callable, at: Callable, length: float, t_door: float) -> void:
	var stone := Color("#e9dcc2")
	var dw: float = d.door.width
	var paint := {"shutter": trim}
	slab.call(length / 2.0, 0.04, CURB, length, 0.5, 0.12, stone.darkened(0.12), 0.03)
	var n := maxi(1, floori((length - 1.0) / 2.5))
	for k in n:
		var t := 0.5 + (length - 1.0) * (k + 0.5) / n
		if absf(t - t_door) < dw / 2.0 + 1.35:
			continue
		var q: Vector2 = at.call(t, 0.0)
		PlantKit.place(fk, "window_0", Vector3(q.x, CURB + 0.85, q.y), 0.0, Vector3.ONE, 1.0, paint)
		PlantKit.place(fk, "shutters_0", Vector3(q.x, CURB + 0.85, q.y), 0.0, Vector3.ONE, 1.0, paint)
	# Le perron : deux colonnes, une dalle, la balustrade du balcon.
	for sx: float in [-1.0, 1.0]:
		slab.call(t_door + sx * (dw / 2.0 + 0.08), 0.05, CURB, 0.16, 2.4, 0.14, stone, 0.03)
		var c: Vector2 = at.call(t_door + sx * 1.35, 0.72)
		fk.box(c.x, CURB, c.y, 0.42, 0.28, 0.42, stone.darkened(0.08), 0.04)
		fk.cylinder(c.x, CURB + 0.28, c.y, 0.15, 0.13, 2.35, stone)
		fk.box(c.x, CURB + 2.6, c.y, 0.4, 0.14, 0.4, stone, 0.04)
	slab.call(t_door, 0.05, CURB + 2.3, dw + 0.32, 0.18, 0.16, stone, 0.03)
	slab.call(t_door, 0.52, CURB + 2.72, 3.4, 0.2, 1.05, stone, 0.05)
	for k in 9:
		var b: Vector2 = at.call(t_door - 1.5 + 0.375 * k, 0.95)
		fk.cylinder(b.x, CURB + 2.92, b.y, 0.055, 0.055, 0.5, stone.lightened(0.1))
	slab.call(t_door, 0.95, CURB + 3.4, 3.3, 0.1, 0.16, stone, 0.03)
	# Plaque de laiton et lanternes.
	slab.call(t_door + dw / 2.0 + 0.42, 0.06, CURB + 1.35, 0.42, 0.26, 0.05, Color("#c79a45"), 0.02)
	_upper_floor(fk, d, wall_color)


## Le Poulpe : son toit-terrasse ; la façade, l'enseigne et la pieuvre sont posées par _neon.
func _club_front(fk: MeshKit, d: Dictionary, wall_color: Color, slab: Callable, length: float) -> void:
	var cx: float = d.x + d.w / 2.0
	var cz: float = d.y + d.h / 2.0
	# Le toit : une terrasse bordée d'un bandeau d'émail, la pieuvre assise dessus (_neon).
	fk.box(cx, d.height - 0.05, cz, d.w + 0.2, 0.2, d.h + 0.2, wall_color.darkened(0.3), 0.05)
	for sz: float in [-1.0, 1.0]:
		fk.box(cx, d.height + 0.1, cz + sz * (d.h / 2.0 + 0.02), d.w + 0.3, 0.42, 0.26, Color("#2f8f92"), 0.05)
	for sx: float in [-1.0, 1.0]:
		fk.box(cx + sx * (d.w / 2.0 + 0.02), d.height + 0.1, cz, 0.26, 0.42, d.h + 0.3, Color("#2f8f92"), 0.05)
	slab.call(length / 2.0, 0.02, d.height - 0.5, length + 0.1, 0.1, 0.16, Color("#e0b04a"), 0.03)


## Enseignes et lettres lumineuses d'une façade : la matière du décor les fait briller la nuit (celle des boutiques, non).
func _neon(fade: Node3D, d: Dictionary) -> void:
	var nk := MeshKit.new()
	var door := Vector2(d.x + d.w * float(d.door.at), d.y + d.h)
	if d.facade == "cave":
		# (La bouche de la grotte : tout est dans le modèle.)
		PlantKit.place(nk, "cv_cave_0", Vector3(door.x, CURB, door.y - 0.6), 0.0)
	elif d.facade == "club":
		PlantKit.place(nk, "pl_front_0", Vector3(door.x, CURB, door.y), 0.0)
		PlantKit.place(nk, "pl_octopus_0", Vector3(d.x + d.w / 2.0, d.height + 0.1, d.y + d.h / 2.0 + 0.6), 0.0)
	elif d.facade == "relais":
		PlantKit.place(nk, "fs_front_0", Vector3(door.x, CURB, door.y), 0.0, Vector3.ONE, 1.0, {}, true)
	else:
		PlantKit.place(nk, "gh_porch_0", Vector3(door.x, CURB, door.y), 0.0, Vector3.ONE, 1.0, {}, true)
	var m := MeshInstance3D.new()
	m.layers = Rooms.DECOR_LAYER
	m.mesh = nk.build()
	m.material_override = _decor_mat
	fade.add_child(m)
	fade.set_meta("neon", m)


## Le porche du Grand Hôtel : la marquise et ses colonnes (posées par _neon), la terrasse et sa balustrade.
func _porch(fk: MeshKit, d: Dictionary, slab: Callable, at: Callable, t_door: float) -> void:
	var stone := Color("#fbf3e2")
	var cx: float = d.x + d.w / 2.0
	var cz: float = d.y + d.h / 2.0
	fk.box(cx, d.height - 0.05, cz, d.w + 0.3, 0.2, d.h + 0.3, stone, 0.05)
	for k in int(d.w / 0.5):
		var t: float = 0.3 + 0.5 * k
		var b: Vector2 = at.call(t, -0.1)
		if absf(t - t_door) > 2.5:
			fk.cylinder(b.x, d.height + 0.15, b.y, 0.07, 0.07, 0.55, stone)
	for sx: float in [-1.0, 1.0]:
		slab.call(t_door + sx * (d.w / 4.0 + 1.3), -0.1, d.height + 0.7, d.w / 2.0 - 2.5, 0.12, 0.22, stone, 0.03)


## L'entrée du personnel (étape 41) : un mur simple, une fenêtre de cuisine, la porte sous son auvent de tuiles, une lanterne.
func _service_front(fk: MeshKit, d: Dictionary, wall_color: Color, trim: Color, slab: Callable, at: Callable, length: float, t_door: float) -> void:
	var stone := Color("#d9c9a8")
	var dw: float = d.door.width
	slab.call(length / 2.0, 0.04, CURB, length, 0.4, 0.1, stone.darkened(0.12), 0.03)
	for t: float in [t_door - 3.6, t_door + 2.4]:
		if t > 0.8 and t < length - 0.8:
			var q: Vector2 = at.call(t, 0.0)
			PlantKit.place(fk, "window_0", Vector3(q.x, CURB + 0.85, q.y), 0.0, Vector3.ONE, 1.0, {"shutter": trim})
			PlantKit.place(fk, "shutters_0", Vector3(q.x, CURB + 0.85, q.y), 0.0, Vector3.ONE, 1.0, {"shutter": trim})
	for sx: float in [-1.0, 1.0]:
		slab.call(t_door + sx * (dw / 2.0 + 0.08), 0.05, CURB, 0.16, 2.3, 0.14, stone, 0.03)
	slab.call(t_door, 0.05, CURB + 2.25, dw + 0.32, 0.16, 0.16, stone, 0.03)
	slab.call(t_door, 0.5, CURB + 2.62, dw + 1.0, 0.1, 1.1, Color(String(d.roof_color)).lerp(Color("#b96a42"), 0.7), 0.04)
	slab.call(t_door + dw / 2.0 + 0.5, 0.12, CURB + 1.75, 0.2, 0.32, 0.2, Color("#ffd98a"), 0.04)
	slab.call(t_door + dw / 2.0 + 0.5, 0.12, CURB + 2.05, 0.28, 0.06, 0.28, Color("#2c3340"), 0.03)
	_upper_floor(fk, d, wall_color, 0.0)


## Ce qu'on devine derrière la vitre : une étagère, des boîtes et des bocaux en ombres chaudes.
func _window_goods(slab: Callable, t0: float, t1: float, draw: int) -> void:
	var tones := [Color("#b5552f"), Color("#7f8f3c"), Color("#d08a35"), Color("#8c4a3a"), Color("#c9a15a")]
	for row in 2:
		var y := 0.55 + 0.12 + row * 0.85
		slab.call((t0 + t1) / 2.0, 0.045, CURB + y - 0.08, t1 - t0 - 0.1, 0.07, 0.04, Color("#9a6237"), 0.0)
		var t := t0 + 0.28
		var k := draw + row * 3
		while t < t1 - 0.25:
			var w: float = [0.26, 0.4, 0.2, 0.32][k % 4]
			var tall: float = [0.34, 0.24, 0.44, 0.3][(k / 2) % 4]
			slab.call(t, 0.045, CURB + y, w, tall, 0.04, tones[k % tones.size()], 0.02)
			t += w + 0.14
			k += 1


## Étage d'habitation : murs, bandeau, fenêtres à volets, toit de tuiles à quatre pans.
## L'étage et son toit ; storey 0 : le toit seul, posé sur le rez-de-chaussée.
func _upper_floor(fk: MeshKit, d: Dictionary, wall_color: Color, storey := 3.0) -> void:
	var cx: float = d.x + d.w / 2.0
	var cz: float = d.y + d.h / 2.0
	var top: float = d.height + storey
	if storey > 0.0:
		fk.box(cx, d.height - 0.05, cz, d.w, storey + 0.05, d.h, wall_color, 0.1)
	fk.box(cx, d.height - 0.1, cz, d.w + 0.12, 0.14, d.h + 0.12, wall_color.lightened(0.12), 0.03)
	var shutter := Color(["#4f8f5a", "#5f8fb3", "#d4d0c6", "#94603e"][absi(hash(d.id)) % 4])
	var fit := Refit.place(d)
	if not fit.is_empty():
		shutter = Color(String(fit.shutter))
	for sd in (["s", "n", "e", "w"] if storey > 0.0 else []):
		var hz: bool = sd == "s" or sd == "n"
		var l: float = d.w if hz else d.h
		var n := maxi(1, floori((l - 1.0) / 2.5))
		var span := (l - 1.0) / n
		for k in n:
			var t := 0.5 + span * (k + 0.5)
			var p: Vector2
			var r := 0.0
			match sd:
				"s": p = Vector2(d.x + t, d.y + d.h)
				"n":
					p = Vector2(d.x + d.w - t, d.y)
					r = PI
				"e":
					p = Vector2(d.x + d.w, d.y + d.h - t)
					r = PI / 2
				_:
					p = Vector2(d.x, d.y + t)
					r = -PI / 2
			var paint := {"shutter": shutter}
			PlantKit.place(fk, "window_0", Vector3(p.x, d.height + 0.85, p.y), r, Vector3.ONE, 1.0, paint)
			if span >= 2.2:
				PlantKit.place(fk, "shutters_0", Vector3(p.x, d.height + 0.85, p.y), r, Vector3.ONE, 1.0, paint)
			if (k + absi(hash(String(d.id) + sd))) % 3 == 0:
				PlantKit.place(fk, "flowerbox_0", Vector3(p.x, d.height + 0.85, p.y), r)
	var over := 0.35
	var half := minf(d.w, d.h) / 2.0
	var rise := minf(2.6, half * 0.5)
	var drop := rise * over / (half + over)
	var tile := Color("#c97d52") if fit.is_empty() else Color(String(fit.roof))
	fk.box(cx, top - 0.3, cz, d.w + 0.12, 0.13, d.h + 0.12, tile.lerp(Color("#d8b090"), 0.3))
	fk.box(cx, top - 0.17, cz, d.w + 0.26, 0.13, d.h + 0.26, tile.lerp(Color("#d8b090"), 0.4))
	var keep_pattern := fk.pattern
	fk.pattern = P.roof
	fk.shape(MeshKit.hip_arrays(d.w + over * 2, d.h + over * 2, rise), Vector3(cx, top - drop, cz), tile if fit.is_empty() else tile.darkened(0.45))
	fk.pattern = keep_pattern
	PlantKit.place(fk, "chimney_0", Vector3(cx - d.w * 0.22, top - drop + rise * 0.4, cz + d.h * 0.1), 0.0, Vector3.ONE, 1.0, {} if fit.is_empty() else Refit.chimney(wall_color))
	if not fit.is_empty():
		var wide: bool = d.w >= d.h
		Refit.tiles(fk, Transform3D(Basis(Vector3.UP, 0.0 if wide else PI / 2), Vector3(cx, top - drop, cz)),
			maxf(d.w, d.h) + over * 2, minf(d.w, d.h) + over * 2, rise, tile, true, String(d.id))
		Refit.trim(fk, {"w": d.w, "h": d.h}, String(d.door.side), cx, cz, top, wall_color)
		Refit.shop_dress(fk, d, fit, _light)


## Dessus du sol des boutiques (le socle sur lequel elles sont posées).
const FLOOR_TOP := 0.3
## Un hangar du port (étape 22, redessiné à l'étape 36 : PortRefit.hangar) ; la façade, le haut des murs et
## le toit s'effacent quand on est dedans. Les portes coulissantes sont dans PortView.
func _hangar(it: Dictionary) -> Dictionary:
	var d: Dictionary = it.def
	var fade := Node3D.new()
	fade.name = "Facade_" + d.id
	_into.add_child(fade)
	var see := func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		return m
	var cx: float = d.x + d.w / 2.0
	var cz: float = d.y + d.h / 2.0
	var top: float = d.height
	var fz: float = d.y + d.h
	var door_x: float = d.x + d.w * float(d.door.at)
	var front := MeshKit.new()
	PortRefit.hangar(_kit, front, d, _light)
	var fm := MeshInstance3D.new()
	fm.layers = Rooms.DECOR_LAYER
	fm.mesh = front.build()
	var vm: StandardMaterial3D = see.call()
	fm.material_override = vm
	fade.add_child(fm)
	var label := Label3D.new()
	label.text = String(d.name).to_upper()
	label.font_size = 160
	label.pixel_size = 0.0075
	label.outline_size = 0
	label.modulate = PortRefit.D.CREAM
	label.shaded = true
	label.position = Vector3(door_x, top - 0.98, fz + 0.27)
	fade.add_child(label)
	fade.set_meta("label", label)
	# Ce qu'il y a dedans.
	for f in d.furniture:
		var c := Vector2(f.x + f.w / 2.0, f.y + f.h / 2.0)
		match String(f.kind):
			"pallet_rack":
				var along_x: bool = f.w > f.h
				var long: float = maxf(f.w, f.h)
				var n := maxi(1, roundi(long / 3.0))
				for k in n:
					var o := -long / 2.0 + (k + 0.5) * long / n
					var at := Vector3(c.x + (o if along_x else 0.0), CURB, c.y + (0.0 if along_x else o))
					PlantKit.place(_kit, "rack_%d" % ((k + int(f.x)) % 3), at, 0.0 if along_x else PI / 2.0, Vector3(long / n / 3.0, 1, 1), 1.0)
			"workbench":
				PlantKit.place(_kit, "workbench_0", Vector3(c.x, CURB, c.y), 0.0)
			"prop":
				PlantKit.place(_kit, f.model, Vector3(c.x, CURB, c.y), deg_to_rad(float(f.get("rot", 0.0))))
			"wall":
				_kit.box(c.x, CURB, c.y, f.w, 1.0, f.h, Color("#e0704f"), 0.0)
				_kit.box(c.x, CURB + 1.0, c.y, maxf(0.05, f.w - 0.06), 1.1, maxf(0.05, f.h - 0.06), Color("#9fdbe0"), 0.0)
				_kit.box(c.x, CURB + 2.1, c.y, f.w + 0.04, 0.1, f.h + 0.04, PortRefit.D.CREAM, 0.04)
			"desk":
				_furnish(f, "rm_desk_0", Vector2(cx, cz))
			"lockers":
				_furnish(f, "rm_lockers_0", Vector2(cx, cz))
	return {"interior": it, "fade": fade, "opacity": 1.0}


func _interior(it: Dictionary) -> Dictionary:
	var d: Dictionary = it.def
	if d.has("hangar"):
		return _hangar(it)
	if d.has("hall") and not d.get("shell", false):
		return _great_room(it)
	var fade := Node3D.new()
	fade.name = "Facade_" + d.id
	_into.add_child(fade)
	var fade_mat := func(color: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		return m
	# Quartier refait (étape 33) : murs et enseigne de la palette, objet géant sur le store.
	var fit := Refit.place(d)
	var wall_color := Color(String(fit.get("wall", d.color)))
	var roof_color := Color(String(fit.get("color", d.roof_color)))
	var front_mat: StandardMaterial3D = fade_mat.call(wall_color)
	# La façade côté porte s'efface quand on entre. Le sol, les autres murs et les meubles : Rooms.
	for wall in it.walls:
		var r: Rect2 = wall.rect
		if wall.side == d.door.side:
			var m := MeshInstance3D.new()
			m.layers = Rooms.DECOR_LAYER
			m.mesh = MeshKit.mesh_from(MeshKit.rounded_box(r.size.x, d.height, r.size.y, 0.08))
			m.material_override = front_mat
			m.position = Vector3(r.get_center().x, d.height / 2.0, r.get_center().y)
			fade.add_child(m)

	var door_side: String = d.door.side
	var horizontal := door_side == "n" or door_side == "s"
	var door_out: Vector2 = it.door_outside
	var wall_y: float = d.y + d.h - ZoneWorld.WALL / 2 if door_side == "s" else (d.y + ZoneWorld.WALL / 2 if door_side == "n" else door_out.y)
	var wall_x: float = d.x + d.w - ZoneWorld.WALL / 2 if door_side == "e" else (d.x + ZoneWorld.WALL / 2 if door_side == "w" else door_out.x)
	# Linteau au-dessus de la porte
	var lintel := MeshInstance3D.new()
	lintel.layers = Rooms.DECOR_LAYER
	lintel.mesh = MeshKit.mesh_from(MeshKit.rounded_box(d.door.width + 0.2 if horizontal else ZoneWorld.WALL, d.height - 2.4, ZoneWorld.WALL if horizontal else d.door.width + 0.2, 0.05))
	lintel.material_override = front_mat
	lintel.position = Vector3(wall_x, 2.4 + (d.height - 2.4) / 2, wall_y)
	fade.add_child(lintel)
	# Devanture, store, enseigne, étage d'habitation et toit : un maillage qui s'efface avec la façade.
	var fk := MeshKit.new()
	var panes := MeshKit.new()
	_shopfront(fk, d, wall_color, roof_color, panes)
	var front := MeshInstance3D.new()
	front.layers = Rooms.DECOR_LAYER
	front.mesh = fk.build()
	var vm := StandardMaterial3D.new()
	vm.vertex_color_use_as_albedo = true
	vm.roughness = 0.5 if fit.is_empty() else 0.85
	vm.metallic_specular = 0.5 if fit.is_empty() else 0.25
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	front.material_override = vm
	fade.add_child(front)
	if not panes.is_empty():
		# Les lampes de la boutique, vues à travers la vitre : discrètes le jour, le point clair de la rue la nuit.
		var lit_glass := MeshInstance3D.new()
		lit_glass.layers = Rooms.DECOR_LAYER
		lit_glass.mesh = panes.build()
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.roughness = 0.5
		gm.emission_enabled = true
		gm.emission = Color(1.0, 0.68, 0.3)
		gm.emission_energy_multiplier = 0.55
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		lit_glass.material_override = gm
		fade.add_child(lit_glass)
	if d.has("sign"):
		var out_dir: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[door_side]
		var label := Label3D.new()
		label.text = d.sign
		label.font_size = 96
		label.pixel_size = 0.0055
		label.modulate = C.WHITE if not fit.get("civic", false) else Color("#4a3a2a")
		label.outline_size = 0
		var face := {"s": Vector2(door_out.x, d.y + d.h), "n": Vector2(door_out.x, d.y), "e": Vector2(d.x + d.w, door_out.y), "w": Vector2(d.x, door_out.y)}
		var lp: Vector2 = face[door_side] + out_dir * 0.2
		label.position = Vector3(lp.x, d.height - 0.62, lp.y)
		label.rotation.y = {"s": 0.0, "n": PI, "e": PI / 2, "w": -PI / 2}[door_side]
		fade.add_child(label)
		fade.set_meta("label", label)

	if d.get("shop", "") == "salon":
		# L'enseigne rayée du barbier, au bout de la façade, au-dessus du store.
		var wall_out := ShopLife.outward(d)
		var side_dir := Vector2(-wall_out.y, wall_out.x)
		var mid := Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0)
		var half := Vector2(d.w / 2.0, d.h / 2.0)
		var pole: Vector2 = mid + wall_out * (absf(wall_out.dot(half)) + 0.42) - side_dir * (absf(side_dir.dot(half)) - 0.55)
		PlantKit.place(_kit, "barber_pole_0", Vector3(pole.x, CURB + 4.0, pole.y), PI / 2.0 - wall_out.angle(), Vector3.ONE * 1.7)
	if d.has("garage"):
		_home_garage(d, wall_color)
	if d.get("facade", "") in ["club", "porch", "relais", "cave"]:
		_neon(fade, d)
	if d.get("shell", false):
		_shell_walls(it, fade, fade_mat.call(wall_color))
		return {"interior": it, "fade": fade, "opacity": 1.0}
	var room := rooms.add(it, _world.base_at(it.door_outside))
	rooms.raise(room, root, MeshKit.mat(wall_color))
	room.shop = interiors.size()
	return {"interior": it, "fade": fade, "opacity": 1.0}


## Une salle plus grande que sa façade (étape 41) : la pièce seule (Rooms), posée loin de la ville ; rien à voir dehors.
func _great_room(it: Dictionary) -> Dictionary:
	var room := rooms.add(it, _world.base_at(it.door_outside))
	room.street = _world.halls.behind(String(it.def.id)).get("street", it.door_outside)
	rooms.raise(room, root, MeshKit.mat(Color(String(it.def.color)).darkened(0.35)))
	room.shop = interiors.size()
	var fade := Node3D.new()
	root.add_child(fade)
	return {"interior": it, "fade": fade, "opacity": 1.0}


## Les trois murs aveugles de la façade d'une grande salle, et l'ombre du porche derrière la porte.
func _shell_walls(it: Dictionary, fade: Node3D, mat: Material) -> void:
	var d: Dictionary = it.def
	var h: float = d.height
	for wall in it.walls:
		var r: Rect2 = wall.rect
		if wall.side == d.door.side:
			continue
		var m := MeshInstance3D.new()
		m.layers = Rooms.DECOR_LAYER
		var body := BoxMesh.new()
		body.size = Vector3(r.size.x, h, r.size.y)
		m.mesh = body
		m.material_override = mat
		m.position = Vector3(r.get_center().x, h / 2.0, r.get_center().y)
		fade.add_child(m)
	# Le porche : un sol, et le noir du hall au fond.
	var gate := _world.door_rect(it)
	var deep: float = Halls.DATA.PORCH
	_kit.box(gate.get_center().x, 0.0, gate.position.y - deep / 2.0 + 0.1, gate.size.x + 0.6, Rooms.FLOOR, deep + 0.6, Color("#b7a284"), 0.02)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("#1d1820")
	for part: Array in [[Vector3(gate.get_center().x, 1.5, gate.position.y - deep), Vector3(gate.size.x + 0.2, 3.0, 0.1)],
			[Vector3(gate.position.x - 0.05, 1.5, gate.position.y - deep / 2.0), Vector3(0.1, 3.0, deep)],
			[Vector3(gate.end.x + 0.05, 1.5, gate.position.y - deep / 2.0), Vector3(0.1, 3.0, deep)]]:
		var m := MeshInstance3D.new()
		var body := BoxMesh.new()
		body.size = part[1]
		m.mesh = body
		m.material_override = dark
		m.position = part[0]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fade.add_child(m)


## On passe la porte d'une grande salle (null : on en ressort) : la pièce doit être prête tout de suite.
func enter(it: Variant) -> void:
	if it != null:
		for r in rooms.rooms:
			if is_same(r.it, it) and r.node == null:
				_collect(true)
				if r.node == null:
					rooms.compose(r)
					rooms.place(r, root)
		set_room(it.inner)
	rooms.jump(it)


## Le box du studio (étape 19) et de la carrosserie (étape 37) : murs à la couleur de la maison, toit de tuiles, porte basculante
## côté rue ; devant, la place privée marquée au sol.
func _home_garage(d: Dictionary, wall_color: Color) -> void:
	var b: Dictionary = d.garage.box
	var bay: Dictionary = d.garage.bay
	var out := Vector2(d.garage.out[0], d.garage.out[1])
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	_kit.box(cx, 0.0, cz, b.w, 3.0, b.h, wall_color, 0.08)
	_kit.box(cx, 3.0, cz, b.w + 0.2, 0.14, b.h + 0.2, wall_color.lightened(0.12), 0.03)
	_kit.shape(MeshKit.hip_arrays(b.w + 0.5, b.h + 0.5, 0.9), Vector3(cx, 3.12, cz), Color("#c97d52"))
	var face: Vector2 = Vector2(cx, cz) + out * (b.w if absf(out.x) > 0.5 else b.h) / 2.0
	PlantKit.place(_kit, "garage_door_0", Vector3(face.x, CURB, face.y), PI / 2.0 - out.angle(), Vector3.ONE, 1.0, {"paint": Color("#e8e4da")})
	# Place privée : sol de béton clair bordé de lignes blanches.
	var px: float = bay.x + bay.w / 2.0
	var pz: float = bay.y + bay.h / 2.0
	_kit.pattern = P.yard
	_kit.box(px, 0.0, pz, bay.w, CURB + 0.02, bay.h, Color("#bdb6aa"))
	_kit.pattern = P.plain
	var along_x: bool = absf(out.x) > 0.5
	for k in [-1.0, 1.0]:
		var o: float = (bay.h if along_x else bay.w) / 2.0 - 0.1
		if along_x:
			_kit.box(px, CURB + 0.02, pz + k * o, bay.w, 0.01, 0.12, Color("#f2efe8"))
		else:
			_kit.box(px + k * o, CURB + 0.02, pz, 0.12, 0.01, bay.h, Color("#f2efe8"))
	var label := Label3D.new()
	label.text = String(d.garage.get("text", "PRIVÉ"))
	label.font_size = 120
	label.pixel_size = 0.009
	label.modulate = Color("#f2efe8")
	label.outline_size = 0
	label.position = Vector3(px, CURB + 0.05 + _world.base_at(Vector2(px, pz)), pz)
	label.rotation = Vector3(-PI / 2, -out.angle() + PI / 2, 0)
	_into.add_child(label)
