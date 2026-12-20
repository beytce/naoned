class_name CharacterModel
extends Node3D
## Personnage façon figurine : grosse tête, petit corps, membres ronds. Regarde vers +X.

## Les personnages sont un peu plus grands que nature, comme des figurines.
const SCALE := 1.25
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
static var _mats := {}


## Assis (0 debout … 1 assis sur un banc) ; téléphone en main (le regarde en marchant).
var sit := 0.0
var _phone: MeshInstance3D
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
	for pair in [[leg_l, -0.1], [leg_r, 0.1]]:
		var leg: Node3D = pair[0]
		leg.position = Vector3(0, 0.36, pair[1])
		_part(leg, _capsule(0.085, 0.16), look.skin if outfit == "dress" else look.pants, Vector3(0, -0.14, 0))
		_part(leg, _sphere(0.1), shoes, Vector3(0.04, -0.3, 0))
		body.add_child(leg)
	_part(body, _capsule(0.2, 0.22), look.shirt, Vector3(0, 0.6, 0))
	match outfit:
		"dress":
			# Jupe évasée sous le buste.
			_part(body, _cone(0.2, 0.3, 0.3), look.shirt, Vector3(0, 0.38, 0))
		"coat":
			# Manteau long, ouvert sur le haut : le haut reste visible au col.
			var coat := _part(body, _capsule(0.215, 0.34), look.get("coat", look.pants), Vector3(-0.01, 0.52, 0))
			coat.scale = Vector3(1, 1, 1.02)
			_part(body, _cylinder(0.12, 0.06), look.shirt, Vector3(0.12, 0.82, 0))
		"hoodie":
			_part(body, _sphere(0.17), look.shirt, Vector3(-0.2, 0.92, 0))
			for z in [-0.06, 0.06]:
				_part(body, _capsule(0.012, 0.12), C_WHITE, Vector3(0.18, 0.66, z))
		"suit":
			_part(body, _capsule(0.035, 0.16), look.get("tie", "#e9897d"), Vector3(0.19, 0.66, 0))
			_part(body, _sphere(0.06), C_WHITE, Vector3(0.17, 0.8, 0))
	for pair in [[arm_l, -0.25], [arm_r, 0.25]]:
		var arm: Node3D = pair[0]
		arm.position = Vector3(0, 0.76, pair[1])
		_part(arm, _capsule(0.065, 0.16), look.shirt, Vector3(0, -0.13, 0))
		_part(arm, _sphere(0.075), look.skin, Vector3(0, -0.27, 0))
		body.add_child(arm)

	var head := Node3D.new()
	head.position = Vector3(0, 1.12, 0)
	body.add_child(head)
	_part(head, _sphere(0.3), look.skin, Vector3.ZERO)
	for z in [-0.1, 0.1]:
		_part(head, _sphere(0.045), "#2f2a3a", Vector3(0.27, 0.02, z))
	for z in [-0.17, 0.17]:
		_part(head, _sphere(0.05), "#ffb3a7", Vector3(0.27, -0.09, z))

	var style: String = look.hair_style
	if style != "cap":
		var cap := _part(head, _hemisphere(0.315), look.hair, Vector3(-0.02, 0.02, 0))
		cap.rotation.z = 0.35
	match style:
		"bun":
			_part(head, _sphere(0.13), look.hair, Vector3(-0.15, 0.3, 0))
		"long":
			var back := _part(head, _capsule(0.2, 0.25), look.hair, Vector3(-0.17, -0.12, 0))
			back.scale = Vector3(0.6, 1, 1.25)
		"cap":
			_part(head, _hemisphere(0.32), look.shirt, Vector3(0, 0.04, 0))
			var brim := _part(head, _cylinder(0.2, 0.04), look.shirt, Vector3(0.25, 0.06, 0))
			brim.scale = Vector3(1.3, 1, 1.2)
		"bowler":
			# Chapeau melon : bord rond et calotte bombée, noirs.
			_part(head, _cylinder(0.36, 0.04), "#2a2433", Vector3(-0.02, 0.2, 0))
			var crown := _part(head, _hemisphere(0.25), "#2a2433", Vector3(-0.02, 0.22, 0))
			crown.scale = Vector3(1, 1.25, 1)
			_part(head, _cylinder(0.255, 0.05), "#b98aa0", Vector3(-0.02, 0.25, 0))
		"beret":
			var b := _part(head, _cylinder(0.29, 0.1), "#e9897d", Vector3(-0.03, 0.27, 0))
			b.rotation.z = 0.2
		"sunhat":
			# Chapeau de paille à large bord, ruban de couleur.
			_part(head, _cylinder(0.5, 0.03), "#f3dca2", Vector3(-0.02, 0.2, 0))
			var top := _part(head, _hemisphere(0.25), "#f3dca2", Vector3(-0.02, 0.2, 0))
			top.scale = Vector3(1, 1.1, 1)
			_part(head, _cylinder(0.255, 0.05), look.shirt, Vector3(-0.02, 0.23, 0))
		"bunny":
			# Capuche à oreilles de lapin (le gang des Lapins).
			var hood := _part(head, _hemisphere(0.33), look.get("hood", look.shirt), Vector3(-0.03, 0.03, 0))
			hood.scale = Vector3(1, 1.1, 1)
			for z in [-0.12, 0.12]:
				var ear := _part(head, _capsule(0.07, 0.3), look.get("hood", look.shirt), Vector3(-0.08, 0.5, z))
				ear.rotation.x = z * 1.6
				ear.scale = Vector3(0.6, 1, 1)
				var inner := _part(head, _capsule(0.035, 0.22), "#ffb3c7", Vector3(-0.04, 0.5, z * 1.05))
				inner.rotation.x = z * 1.6
		"beanie":
			var bn := _part(head, _hemisphere(0.325), look.get("coat", look.pants), Vector3(-0.02, 0.05, 0))
			bn.scale = Vector3(1, 1.15, 1)
			_part(head, _sphere(0.08), C_WHITE, Vector3(-0.04, 0.42, 0))
	if look.get("glasses", false):
		for z in [-0.1, 0.1]:
			var lens := _part(head, _cylinder(0.075, 0.02), "#3b3550", Vector3(0.29, 0.03, z))
			lens.rotation.z = PI / 2
		_part(head, _capsule(0.012, 0.06), "#3b3550", Vector3(0.3, 0.05, 0)).rotation.x = PI / 2
	if look.has("backpack"):
		var bag := _part(body, _capsule(0.14, 0.12), look.backpack, Vector3(-0.22, 0.65, 0))
		bag.scale = Vector3(0.8, 1, 1.2)
	if look.has("bag"):
		# Sac en bandoulière sur la hanche gauche.
		var strap := _part(body, _capsule(0.018, 0.5), look.bag, Vector3(0.02, 0.66, -0.02))
		strap.rotation.x = 0.75
		var sb := _part(body, _capsule(0.1, 0.06), look.bag, Vector3(0.02, 0.42, -0.26))
		sb.scale = Vector3(0.7, 1, 1.1)
	if look.get("phone", false):
		_phone = _part(arm_r, _capsule(0.035, 0.06), "#3b3550", Vector3(0.05, -0.32, 0))
		_phone.rotation.z = PI / 2
	var build: float = look.get("build", 1.0)
	body.scale = Vector3(build, 1, build)
	scale = Vector3.ONE * look.get("scale", 1.0) * SCALE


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
	match id:
		"bat":
			var b := _part(_held, _capsule(0.045, 0.62), "#d9a77c", Vector3(0, -0.3, 0))
			b.scale = Vector3(1, 1, 1)
			_part(_held, _capsule(0.07, 0.3), "#c48e63", Vector3(0, -0.6, 0))
		"knife":
			var blade := _part(_held, _capsule(0.025, 0.2), "#dfe3ee", Vector3(0.0, -0.2, 0))
			blade.scale = Vector3(1, 1, 0.5)
			_part(_held, _capsule(0.035, 0.06), "#5a4a6a", Vector3(0, -0.05, 0))
		"taser":
			var t := _part(_held, _capsule(0.06, 0.12), "#ffd84a", Vector3(0.08, -0.04, 0))
			t.rotation.z = PI / 2
		"pistol":
			var g := _part(_held, _capsule(0.045, 0.16), "#4a4560", Vector3(0.1, -0.02, 0))
			g.rotation.z = PI / 2
		"shotgun":
			var g := _part(_held, _capsule(0.05, 0.62), "#4a4560", Vector3(0.3, -0.02, 0))
			g.rotation.z = PI / 2
			var stock := _part(_held, _capsule(0.07, 0.16), "#b88462", Vector3(-0.06, -0.04, 0))
			stock.rotation.z = PI / 2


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
func animate(speed: float, delta: float, fall := 0.0, wave := 0.0, hands_up := false) -> void:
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
	pivot.rotation.z = fall * PI / 2.1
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
	if _phone:
		_phone.visible = phone_out
	if _phone and phone_out and fall < 0.1 and swing <= 0 and aim <= 0:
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
	if hands_up:
		# Les mains en l'air (braquage), avec un petit tremblement.
		var shake := sin(phase * 6.0) * 0.06
		arm_l.rotation.z = 2.75 + shake
		arm_r.rotation.z = 2.75 - shake
		arm_l.rotation.x = 0.25
		arm_r.rotation.x = -0.25
	elif arm_l.rotation.x != 0.0 and swing <= 0:
		arm_l.rotation.x = 0.0
