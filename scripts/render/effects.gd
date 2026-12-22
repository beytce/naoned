class_name Effects
extends Node3D
## Petits effets de combat, sobres : traits de balle, éclair au bout du canon, « pouf » à l'impact,
## étoile quand un coup porte, arc bleu du taser. Aucun sang.

var _live: Array[Dictionary] = []   # {node, life, max, grow}
static var _mats := {}
static var _sphere: SphereMesh
static var _box: BoxMesh


func _init() -> void:
	name = "Effets"


static func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		_mats[key] = m
	return _mats[key]


func _add(mesh: Mesh, color: Color, pos: Vector3, life: float, grow: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	add_child(m)
	_live.append({"node": m, "life": life, "max": life, "grow": grow})
	return m


static func _ball() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 10
		_sphere.rings = 5
	return _sphere


static func _bar() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3(1, 1, 1)
	return _box


## Trait de balle entre deux points au sol (à hauteur de main).
func tracer(a: Vector2, b: Vector2, color := Color(1.0, 0.95, 0.7, 0.9), height := 1.0) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var m := _add(_bar(), color, Vector3((a.x + b.x) / 2, height, (a.y + b.y) / 2), 0.09, 0.0)
	m.scale = Vector3(len, 0.05, 0.05)
	m.rotation.y = -(b - a).angle()


func muzzle(p: Vector2, height := 1.0) -> void:
	var m := _add(_ball(), Color(1.0, 0.92, 0.55, 0.95), Vector3(p.x, height, p.y), 0.07, 2.0)
	m.scale = Vector3.ONE * 0.3


## Petit nuage clair à l'impact (balle dans un mur, une voiture, une figurine).
func puff(p: Vector2, height := 0.9) -> void:
	var m := _add(_ball(), Color(1, 1, 1, 0.8), Vector3(p.x, height, p.y), 0.35, 2.5)
	m.scale = Vector3.ONE * 0.25


## Étoile jaune quand un coup de poing ou de batte porte.
func star(p: Vector2) -> void:
	var m := _add(_ball(), Color(1.0, 0.88, 0.35, 0.9), Vector3(p.x, 1.3, p.y), 0.25, 3.0)
	m.scale = Vector3.ONE * 0.2


func zap(a: Vector2, b: Vector2) -> void:
	tracer(a, b, Color(0.55, 0.8, 1.0, 0.95), 1.0)
	var m := _add(_ball(), Color(0.6, 0.85, 1.0, 0.85), Vector3(b.x, 1.0, b.y), 0.3, 2.0)
	m.scale = Vector3.ONE * 0.35


## Gerbe d'eau (un conteneur tombe à la mer).
func splash(p: Vector2) -> void:
	for i in 14:
		var ball := SphereMesh.new()
		ball.radius = randf_range(0.25, 0.7)
		ball.height = ball.radius * 2.0
		_add(ball, Color(0.88, 0.95, 0.98, 0.75), Vector3(p.x + randf_range(-3, 3), randf_range(-0.4, 1.6), p.y + randf_range(-1.6, 1.6)), randf_range(0.5, 1.0), 1.4)


## Explosion d'une voiture : éclair, boules de feu qui gonflent, fumée sombre qui monte.
## ground : hauteur du sol à cet endroit.
func explosion(p: Vector2, ground := 0.0) -> void:
	var c := Vector3(p.x, ground + 1.0, p.y)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.7, 0.35)
	flash.light_energy = 6.0
	flash.omni_range = 18.0
	flash.position = c + Vector3(0, 1.5, 0)
	add_child(flash)
	_live.append({"node": flash, "life": 0.45, "max": 0.45, "grow": 0.0, "light": 6.0})
	for k in 7:
		var off := Vector3(randf_range(-1.2, 1.2), randf_range(0.0, 1.2), randf_range(-1.2, 1.2))
		var col: Color = [Color(1.0, 0.95, 0.6, 0.95), Color(1.0, 0.6, 0.15, 0.9), Color(0.95, 0.35, 0.08, 0.85)][k % 3]
		var m := _add(_ball(), col, c + off, randf_range(0.45, 0.8), 2.2)
		m.scale = Vector3.ONE * randf_range(1.2, 2.2)
	for k in 9:
		var off := Vector3(randf_range(-2.0, 2.0), randf_range(0.5, 2.5), randf_range(-2.0, 2.0))
		var m := _add(_ball(), Color(0.2, 0.19, 0.21, 0.7), c + off, randf_range(1.6, 2.6), 0.6)
		m.scale = Vector3.ONE * randf_range(1.0, 1.8)
		_live[-1]["rise"] = randf_range(1.0, 2.2)


func _process(delta: float) -> void:
	for e in _live.duplicate():
		e.life -= delta
		var node: Node3D = e.node
		if e.life <= 0:
			_live.erase(e)
			node.queue_free()
			continue
		var m := node as MeshInstance3D
		var t: float = e.life / e.max
		if e.has("light"):
			(e.node as OmniLight3D).light_energy = e.light * t
			continue
		if e.has("rise"):
			m.position.y += e.rise * delta
		m.transparency = 1.0 - t
		if e.grow > 0:
			m.scale *= 1.0 + e.grow * delta
