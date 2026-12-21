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
## Lot D : roulade (0 → 1 pendant la culbute) et accroupi à couvert (0 debout … 1 accroupi).
var roll := 0.0
var crouch := 0.0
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
	_head = head
	for mi in _model(head, "head_0", {"skin": look.skin, "eye": "#231f2b", "white": C_WHITE, "cheek": "#f0958a", "mouth": "#94434d"}):
		if mi.get_meta("mat", "") in ["eye", "white"]:
			# Yeux : on les écrase verticalement autour de leur centre pour cligner ou plisser.
			var center := mi.mesh.get_aabb().get_center()
			mi.set_meta("center", center)
			_eyes.append(mi)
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
	_build = build
	body.scale = Vector3(build, 1, build)
	scale = Vector3.ONE * look.get("scale", 1.0) * SCALE
	# Ombre de contact douce sous la figurine (posée au sol, ne suit pas le corps qui tombe).
	shadow = BlobShadow.make(Vector2(0.62, 0.56) * build, 0.45)
	add_child(shadow)


## Ombre au sol (cachée pour un conducteur assis dans sa voiture).
var shadow: MeshInstance3D


var _mask: Node3D
var _umbrella: Node3D
var _head: Node3D
var _eyes: Array[MeshInstance3D] = []
var _build := 1.0
var _time := randf() * 10.0
var _was_moving := 0.0
var _jiggle := 0.0
var _jiggle_v := 0.0
var _last_yaw := 0.0
var _lean := 0.0
var _look_timer := 0.0
var _look_goal := 0.0
var _hop := 0.0
var _blink_timer := randf_range(1.0, 4.0)
var _blink := 0.0
var _eye_open := 1.0
var _eye_wide := 1.0
var _prev_expr := ""
## Expression : "" (normale), "fear" (peur), "angry" (colère), "ko" (assommé).
var expression := ""
## Assis au volant d'une voiture (mains sur le volant).
var driving := false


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
func _model(parent: Node3D, name: String, colors: Dictionary, pos := Vector3.ZERO) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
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
	for k in (entry[0] as Array).size():
		var m := MeshInstance3D.new()
		m.mesh = entry[0][k]
		m.material_override = _mat(colors.get(entry[1][k], "#888888"))
		m.position = pos
		m.set_meta("mat", entry[1][k])
		parent.add_child(m)
		made.append(m)
	return made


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
	_time += delta
	var s := sin(phase) * 0.7 * moving
	leg_l.rotation.z = s
	leg_r.rotation.z = -s
	arm_l.rotation.z = -s * 0.9
	arm_r.rotation.z = s * 0.9 + wave * (1.8 + sin(phase * 2) * 0.3)
	arm_r.rotation.x = -wave * 0.4
	# Démarche de figurine (étape 20) : petits sauts à chaque pas, le corps s'écrase en touchant
	# le sol et s'étire en l'air, la tête balance ; au repos, il respire.
	var step := absf(cos(phase))
	var run := minf(1.0, speed / 6.0)
	body.position.y = step * (0.07 + 0.05 * run) * moving
	var stretch := (step - 0.5) * (0.09 + 0.05 * run) * moving
	# Arrêt brusque : petite secousse amortie (ressort).
	if _was_moving > 0.6 and moving < 0.2:
		_jiggle_v -= 2.6 * _was_moving
	_was_moving = lerpf(_was_moving, moving, minf(1.0, delta * 6.0))
	_jiggle_v += (-_jiggle * 220.0 - _jiggle_v * 14.0) * delta
	_jiggle += _jiggle_v * delta
	var breathe := sin(_time * 2.2) * 0.018 * (1.0 - moving)
	var sy := 1.0 + stretch + _jiggle * 0.12 + breathe
	body.scale.y = sy
	var squash := 1.0 / sqrt(maxf(0.6, sy))
	body.scale.x = _build * squash
	body.scale.z = _build * squash
	body.rotation.z = -0.08 * run - 0.1 * run * run
	# Penche dans les virages (selon la vitesse de rotation de la figurine).
	var yaw := rotation.y
	var turn := angle_difference(_last_yaw, yaw) / maxf(delta, 0.001)
	_last_yaw = yaw
	_lean = lerpf(_lean, clampf(turn * 0.06 * moving, -0.3, 0.3), minf(1.0, delta * 8.0))
	body.rotation.x = _lean
	if _head:
		# Tête qui balance en marchant ; au repos, elle regarde parfois autour d'elle.
		_look_timer -= delta
		if _look_timer <= 0.0:
			_look_timer = randf_range(1.5, 4.5)
			_look_goal = randf_range(-0.6, 0.6) if randf() < 0.6 else 0.0
		var look_y := _look_goal * (1.0 - moving)
		_head.rotation.y = lerpf(_head.rotation.y, look_y, minf(1.0, delta * 3.0))
		_head.rotation.x = sin(phase) * 0.07 * moving
		_head.rotation.z = -step * 0.05 * moving
	# Sursaut quand il prend peur.
	if expression == "fear" and _prev_expr != "fear":
		_hop = 1.0
	_prev_expr = expression
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - delta * 3.5)
		body.position.y += sin(_hop * PI) * 0.22
	_face(fall, delta)
	pivot.rotation.z = fall * PI / 2.1 + tumble
	pivot.position.y = fall * 0.15
	if roll > 0.0:
		# Culbute en avant, roulé en boule (le corps tourne autour de son ventre).
		pivot.rotation.z -= roll * TAU
		pivot.position.y += sin(roll * PI) * 0.45
		body.scale.y *= 1.0 - 0.35 * sin(roll * PI)
		leg_l.rotation.z = 1.6 * sin(roll * PI)
		leg_r.rotation.z = 1.6 * sin(roll * PI)
	if crouch > 0.01:
		# Accroupi derrière l'abri : plus bas, genoux pliés, tête rentrée.
		body.position.y -= 0.28 * crouch
		body.scale.y *= 1.0 - 0.18 * crouch
		leg_l.rotation.z = lerpf(leg_l.rotation.z, 1.1, crouch)
		leg_r.rotation.z = lerpf(leg_r.rotation.z, -0.3, crouch)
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
	elif weapon in ["pistol", "shotgun", "taser", "revolver", "smg", "sniper", "pepper"]:
		arm_r.rotation.z = 0.5 + s * 0.3
	if hands_up:
		# Les mains en l'air (braquage), avec un petit tremblement.
		var shake := sin(phase * 6.0) * 0.06
		arm_l.rotation.z = 2.75 + shake
		arm_r.rotation.z = 2.75 - shake
		arm_l.rotation.x = 0.25
		arm_r.rotation.x = -0.25
	elif arm_l.rotation.x != 0.0 and swing <= 0:
		arm_l.rotation.x = 0.0
	if driving:
		# Au volant : assis, les deux mains sur le volant.
		leg_l.rotation.z = 1.35
		leg_r.rotation.z = 1.35
		arm_l.rotation.z = 1.1 + sin(_time * 1.3) * 0.03
		arm_r.rotation.z = 1.1 - sin(_time * 1.3) * 0.03
		arm_l.rotation.x = 0.25
		arm_r.rotation.x = -0.25
		body.position.y = 0.0
		body.scale = Vector3(_build, 1.0, _build)


## Yeux : clignement de temps en temps, grands ouverts de peur, plissés de colère, fermés à terre.
func _face(fall: float, delta: float) -> void:
	if _eyes.is_empty():
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.0, 5.0)
		_blink = 0.14
	var open := 1.0
	var wide := 1.0
	match expression:
		"fear":
			wide = 1.28
		"angry":
			open = 0.5
	if fall > 0.6 or expression == "ko":
		open = 0.12
	if _blink > 0.0:
		_blink -= delta
		open = minf(open, 0.1)
	_eye_open = lerpf(_eye_open, open, minf(1.0, delta * 30.0))
	_eye_wide = lerpf(_eye_wide, wide, minf(1.0, delta * 10.0))
	for mi in _eyes:
		var c: Vector3 = mi.get_meta("center")
		var b := Basis.from_scale(Vector3(_eye_wide, _eye_open * _eye_wide, _eye_wide))
		mi.transform = Transform3D(b, c - b * c)
