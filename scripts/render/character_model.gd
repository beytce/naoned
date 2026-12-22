class_name CharacterModel
extends Node3D
## Personnage façon figurine : grosse tête, petit corps, membres ronds. Regarde vers +X.

## Taille réelle (1,75 m environ) ; tête un peu grosse, façon figurine.
const SCALE := 1.73
const C_WHITE := "#fffaf3"

var pivot := Node3D.new()
var body := Node3D.new()
var leg_l := Node3D.new()
var leg_r := Node3D.new()
var arm_l := Node3D.new()
var arm_r := Node3D.new()
var phase := randf() * 10.0
var _xray := false
## Arme tenue dans la main droite (identifiant de data/weapons.gd).
var weapon := "fists"
var _held: Node3D
## Animation de coup : 1 → 0 après une attaque. aim : bras tendu (arme à feu) tant que > 0.
var swing := 0.0
var aim := 0.0
var _swing_kind := "melee"
var _alpha := 1.0

static var _meshes := {}
## Pièces modelées dans Blender, partagées par tous les personnages : nom → [mailles, matériaux].
static var _model_meshes := {}
static var _mats := {}


## Assis (0 debout … 1 assis sur un banc) ; téléphone en main (le regarde en marchant).
var sit := 0.0
var _phone: Node3D
## Le téléphone est sorti (rangé quand on court, se bat ou parle).
var phone_out := true


## look : {skin, shirt, pants, hair, hair_style, scale, backpack?, outfit?, coat?, glasses?, bag?,
## phone?, build?, shoes?}. xray : visible à travers les murs.
func _init(look: Dictionary, xray := false) -> void:
	_xray = xray
	_batching = true
	add_child(pivot)
	pivot.add_child(body)
	var outfit: String = look.get("outfit", "tee")
	var shoes: String = look.get("shoes", "#4a4458")
	var coat: String = look.get("coat", look.pants)
	var sleeve: String = coat if outfit == "coat" else look.shirt
	# Pièces modelées dans Blender (tools/blender/characters.py), teintées selon l'apparence.
	for pair in [[leg_l, -0.1], [leg_r, 0.1]]:
		var leg: Node3D = pair[0]
		leg.position = Vector3(0, 0.36, pair[1])
		_model(leg, "leg_0", {"pants": look.skin if outfit == "dress" else look.pants, "shoe": shoes, "white": "#efe9dd"})
		body.add_child(leg)
	var torso := "torso_" + outfit if outfit in ["dress", "coat", "hoodie", "suit"] else "torso_tee"
	_model(body, torso, {"cloth": look.shirt, "pants": look.shirt if outfit == "dress" else look.pants, "cloth2": coat,
		"tie": look.get("tie", "#b8433f"), "white": C_WHITE})
	for pair in [[arm_l, -0.25], [arm_r, 0.25]]:
		var arm: Node3D = pair[0]
		arm.position = Vector3(0, 0.76, pair[1])
		_model(arm, "arm_0", {"cloth": sleeve, "skin": look.skin})
		body.add_child(arm)

	var head := Node3D.new()
	head.position = Vector3(0, 1.12, 0)
	body.add_child(head)
	_model(head, "head_0", {"skin": look.skin, "eye": "#231f2b", "white": C_WHITE, "cheek": "#f0958a", "mouth": "#94434d"})
	var style: String = look.hair_style
	var hair_colors := {"hair": look.hair, "cloth": look.shirt, "white": C_WHITE, "inner": "#ffb3c7"}
	match style:
		"bowler":
			hair_colors.merge({"hat": "#2a2433", "band": "#6e3a44"})
		"beret":
			hair_colors["cloth2"] = look.get("coat", "#3f4a6a")
		"sunhat":
			hair_colors.merge({"hat": "#f1d89c", "band": look.shirt})
		"bunny":
			hair_colors["cloth2"] = look.get("hood", look.shirt)
		"beanie":
			hair_colors["cloth2"] = coat
		"helmet":
			hair_colors["hat"] = look.get("helmet", "#e9b83a")
	var hair_model := "hair_" + style
	if not PlantKit.has(hair_model):
		hair_model = "hair_short"
	_hair = Node3D.new()
	head.add_child(_hair)
	_model(_hair, hair_model, hair_colors)
	if look.get("glasses", false):
		_model(head, "glasses_0", {"frame": "#2f2a3a", "lens": "#a9d4ea"})
	# Masque (étape 17) : posé sur la tête, visible seulement quand on le met (set_mask).
	var mask: String = look.get("mask", "")
	if mask != "" and PlantKit.has("mask_" + mask):
		_mask = Node3D.new()
		_mask.visible = false
		_hides_hair = mask == "balaclava"
		head.add_child(_mask)
		var mc: String = look.get("mask_color", "#2e2f35")
		_model(_mask, "mask_" + mask, {"cloth": mc, "trim": Color(mc).lightened(0.35), "eye": "#231f2b", "white": C_WHITE,
			"gold": "#d8b45a"})
	# Docker (étape 21) : gilet fluorescent, et parfois une planche à pince.
	if look.has("vest"):
		_model(body, "vest_0", {"vest": look.vest, "band": "#eef0e6"})
	if look.get("clipboard", false):
		_model(body, "clipboard_0", GEAR_COLORS)
		pose = "check"
	if look.has("backpack"):
		var pack: Color = Color(look.backpack)
		_model(body, "backpack_0", {"cloth": pack, "strap": pack.darkened(0.35)})
	if look.has("bag"):
		# Sac en bandoulière sur la hanche gauche.
		var bag: Color = Color(look.bag)
		_model(body, "bag_0", {"cloth": bag, "strap": bag.darkened(0.3)})
	if look.get("phone", false):
		_phone = Node3D.new()
		arm_r.add_child(_phone)
		_model(_phone, "phone_0", {"case": "#2f2a3a", "screen": "#8fd6ff"})
	var build: float = look.get("build", 1.0)
	body.scale = Vector3(build, 1, build)
	scale = Vector3.ONE * look.get("scale", 1.0) * SCALE
	_batching = false
	for parent: Node3D in _batch:
		_flush(parent, _batch[parent])
	_batch.clear()


## Geste tenu par-dessus la marche : "" (aucun), "carry" (les bras portent), "check" (planche à pince),
## "guide" (grands signes au grutier).
var pose := ""
const GEAR_COLORS := {"wood": "#a87a4c", "plain": "#efe9dd", "metal": "#8f969a"}
var _load: Node3D
var _load_model := ""


## Ce que porte un docker devant lui (« carry_crate_0 », « carry_sack_0 », « clipboard_0 »).
func set_load(model: String, on: bool) -> void:
	if on and model != _load_model:
		if _load:
			_load.queue_free()
		_load = Node3D.new()
		body.add_child(_load)
		_model(_load, model, GEAR_COLORS)
		_load_model = model
	if _load:
		_load.visible = on


var _mask: Node3D
var _umbrella: Node3D


## Parapluie ouvert (pluie) ou rangé ; color : teinte de la toile.
func set_umbrella(on: bool, color := Color("#2f3a52")) -> void:
	if on and _umbrella == null:
		_umbrella = Node3D.new()
		body.add_child(_umbrella)
		_model(_umbrella, "umbrella_0", {"cloth": color, "strap": "#2b2833"})
	if _umbrella:
		_umbrella.visible = on
var _hair: Node3D
var _hides_hair := false


func set_mask(on: bool) -> void:
	if _mask:
		_mask.visible = on
		# La cagoule couvre toute la tête : les cheveux (et le chapeau) disparaissent dessous.
		_hair.visible = not (on and _hides_hair)


## Pièce modelée : une maille par matériau, teinte prise dans colors (nom du matériau → couleur).
func _model(parent: Node3D, name: String, colors: Dictionary, pos := Vector3.ZERO) -> void:
	if not _model_meshes.has(name):
		var list: Array[Mesh] = []
		var mats: Array[String] = []
		for part: Dictionary in PlantKit.parts(name):
			var mesh := ArrayMesh.new()
			var arrays: Array = part.arrays.duplicate()
			arrays[Mesh.ARRAY_COLOR] = null
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			list.append(mesh)
			mats.append(part.material)
		_model_meshes[name] = [list, mats]
	var entry: Array = _model_meshes[name]
	var list := []
	for k in (entry[0] as Array).size():
		var c: Variant = colors.get(entry[1][k], "#888888")
		list.append([name, k, c if c is Color else Color(c), pos])
	if _batching:
		if not _batch.has(parent):
			_batch[parent] = []
		_batch[parent].append_array(list)
	else:
		_flush(parent, list)


## Pendant la construction : les pièces d'un même membre attendent d'être fondues en une seule maille
## (couleur par sommet) — une dizaine d'appels de dessin de moins par personnage.
var _batching := false
var _batch := {}
static var _merged := {}
static var _paint_mats := {}


func _flush(parent: Node3D, list: Array) -> void:
	var key := str(list)
	if not _merged.has(key):
		if _merged.size() > 600:
			_merged.clear()
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for e: Array in list:
			var arrays: Array = (_model_meshes[e[0]][0][e[1]] as Mesh).surface_get_arrays(0)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var base := verts.size()
			verts.append_array(Transform3D(Basis(), e[3]) * v if e[3] != Vector3.ZERO else v)
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			var fill := PackedColorArray()
			fill.resize(v.size())
			fill.fill((e[2] as Color).srgb_to_linear())
			colors.append_array(fill)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in idx.size():
				idx[i] += base
			indices.append_array(idx)
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = verts
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_INDEX] = indices
		_merged[key] = MeshKit.mesh_from(out)
	var m := MeshInstance3D.new()
	m.mesh = _merged[key]
	m.material_override = _paint_mat()
	parent.add_child(m)


## Matériau commun des personnages : la couleur vient des sommets.
func _paint_mat() -> StandardMaterial3D:
	if not _paint_mats.has(_xray):
		var m := MeshKit.mat(Color.WHITE).duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = false
		if _xray:
			m.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
			m.stencil_color = Color(0.48, 0.36, 1.0, 0.45)
		_paint_mats[_xray] = m
	return _paint_mats[_xray]


func _part(parent: Node3D, mesh: Mesh, color: Variant, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(color)
	m.position = pos
	parent.add_child(m)
	return m


func _mat(color: Variant) -> StandardMaterial3D:
	if not _xray:
		return MeshKit.mat(color)
	var key := str(color)
	if not _mats.has(key):
		var m := MeshKit.mat(color).duplicate() as StandardMaterial3D
		# Silhouette visible à travers les murs, sans se teinter soi-même.
		m.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
		m.stencil_color = Color(0.48, 0.36, 1.0, 0.45)
		_mats[key] = m
	return _mats[key]


static func _capsule(r: float, length: float) -> Mesh:
	var key := "cap:%s:%s" % [r, length]
	if not _meshes.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = length + 2 * r
		m.radial_segments = 12
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]


static func _sphere(r: float) -> Mesh:
	var key := "sph:%s" % r
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = 2 * r
		m.radial_segments = 16
		m.rings = 8
		_meshes[key] = m
	return _meshes[key]


static func _hemisphere(r: float) -> Mesh:
	var key := "half:%s" % r
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r
		m.is_hemisphere = true
		m.radial_segments = 16
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]


static func _cone(r_top: float, r_bottom: float, h: float) -> Mesh:
	var key := "cone:%s:%s:%s" % [r_top, r_bottom, h]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r_top
		m.bottom_radius = r_bottom
		m.height = h
		m.radial_segments = 16
		_meshes[key] = m
	return _meshes[key]


static func _cylinder(r: float, h: float) -> Mesh:
	var key := "cyl:%s:%s" % [r, h]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 16
		_meshes[key] = m
	return _meshes[key]


## Couleurs des armes modelées (tools/blender/characters.py), par matériau.
const WEAPON_COLORS := {"wood": "#c48e63", "grip": "#3b3550", "metal": "#4a4a55", "blade": "#dfe3ee", "accent": "#ffd84a"}


## Change l'objet tenu en main.
func set_weapon(id: String) -> void:
	if id == weapon and _held != null:
		return
	weapon = id
	if _held:
		_held.queue_free()
	_held = Node3D.new()
	_held.position = Vector3(0, -0.3, 0)
	arm_r.add_child(_held)
	if PlantKit.has("weapon_" + id):
		_model(_held, "weapon_" + id, WEAPON_COLORS)


## Lance l'animation d'attaque. kind : "melee", "stun" ou "gun".
func attack(kind: String) -> void:
	_swing_kind = kind
	if kind == "melee":
		swing = 1.0
	else:
		aim = 0.7


## Opacité (0 → 1) : pour faire disparaître doucement une figurine.
func set_alpha(a: float) -> void:
	if is_equal_approx(a, _alpha):
		return
	_alpha = a
	_fade_children(self, 1.0 - a)


func _fade_children(n: Node, t: float) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).transparency = t
		_fade_children(c, t)


## Anime la marche (selon la vitesse) et la chute (0 debout … 1 à terre). wave : salut de la main.
## tumble : rotation en plus (corps projeté qui tourne, ou qui titube).
func animate(speed: float, delta: float, fall := 0.0, wave := 0.0, hands_up := false, tumble := 0.0) -> void:
	var moving := minf(1.0, speed / 2.0)
	phase += delta * (4.0 + speed * 2.4)
	var s := sin(phase) * 0.7 * moving
	leg_l.rotation.z = s
	leg_r.rotation.z = -s
	arm_l.rotation.z = -s * 0.9
	arm_r.rotation.z = s * 0.9 + wave * (1.8 + sin(phase * 2) * 0.3)
	arm_r.rotation.x = -wave * 0.4
	body.position.y = absf(cos(phase)) * 0.06 * moving
	body.rotation.z = -0.08 * minf(1.0, speed / 6.0)
	pivot.rotation.z = fall * PI / 2.1 + tumble
	pivot.position.y = fall * 0.15
	if sit > 0.0:
		# Assis au bord du banc : jambes en avant, pieds qui pendent et se balancent un peu.
		var swing_feet := sin(phase * 0.4) * 0.12
		leg_l.rotation.z = lerpf(leg_l.rotation.z, 1.35 + swing_feet, sit)
		leg_r.rotation.z = lerpf(leg_r.rotation.z, 1.35 - swing_feet, sit)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.5, sit)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.5, sit)
		pivot.position.y += sit * 0.2
		pivot.position.x = -sit * 0.12
	else:
		pivot.position.x = 0.0
	if _umbrella and _umbrella.visible:
		# Sous le parapluie : bras droit tendu devant, il ne balance plus ; pas de téléphone.
		arm_r.rotation.z = 0.9
		arm_r.rotation.x = 0.0
		if fall > 0.1 or sit > 0.5:
			_umbrella.visible = false
	if _phone:
		_phone.visible = phone_out and not (_umbrella and _umbrella.visible)
	if _phone and _phone.visible and fall < 0.1 and swing <= 0 and aim <= 0:
		# Le nez sur son téléphone.
		arm_r.rotation.z = 1.25 + s * 0.05
		arm_r.rotation.x = 0.35
	# Coups et visée par-dessus la marche
	if swing > 0:
		swing = maxf(0.0, swing - delta * 4.0)
		# Bras levé en arrière puis abattu vers l'avant.
		var t := 1.0 - swing
		arm_r.rotation.z = lerpf(-1.2, 1.9, minf(1.0, t * 1.6))
		arm_r.rotation.x = -0.5 * swing
	elif aim > 0:
		aim = maxf(0.0, aim - delta)
		arm_r.rotation.z = PI / 2
		arm_r.rotation.x = 0.0
	elif weapon in ["pistol", "shotgun", "taser"]:
		arm_r.rotation.z = 0.5 + s * 0.3
	match pose:
		"carry":
			arm_l.rotation.z = 1.15
			arm_r.rotation.z = 1.15
		"check":
			arm_l.rotation.z = 1.0
			arm_r.rotation.z = 0.85 + sin(phase * 1.3) * 0.12
		"pick":
			# Penché sur la terre ou sur le rang : les mains travaillent l'une après l'autre.
			arm_l.rotation.z = 0.75 + sin(phase * 2.6) * 0.35
			arm_r.rotation.z = 0.75 - sin(phase * 2.6) * 0.35
		"guide":
			# Grands signes : les deux bras montent et descendent ensemble.
			arm_l.rotation.z = 2.1 + sin(phase * 0.55) * 0.55
			arm_r.rotation.z = 2.1 + sin(phase * 0.55) * 0.55
	if hands_up:
		# Les mains en l'air (braquage), avec un petit tremblement.
		var shake := sin(phase * 6.0) * 0.06
		arm_l.rotation.z = 2.75 + shake
		arm_r.rotation.z = 2.75 - shake
		arm_l.rotation.x = 0.25
		arm_r.rotation.x = -0.25
	elif arm_l.rotation.x != 0.0 and swing <= 0:
		arm_l.rotation.x = 0.0
