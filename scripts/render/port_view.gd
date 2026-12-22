class_name PortView
extends Node3D
## Affichage de la vie du port (PortLife) : navires à quai, portiques, grue à flèche, conteneurs qui
## voyagent, palettes. Les modèles viennent de tools/blender/port.py, matière du décor.

const CURB := ZoneWorld.CURB
const DARK := Color("#2b2d31")
## Au-delà, rien n'est mis à jour (et tout est hors de vue).
const SHOW := 190.0

var port: PortLife
var material: Material
var _ships: Array[Node3D] = []
var _gantries: Array[Dictionary] = []
var _jib := {}
var _pallets := {}
var _meshes := {}
var _t := 0.0
static var _cable_mat: StandardMaterial3D


func _init(p: PortLife, mat: Material) -> void:
	port = p
	material = mat
	name = "PortAffiche"
	if port.data.is_empty():
		return
	for i in port.data.ships.size():
		_ships.append(_ship(port.data.ships[i], port.data.deck_cargo if i == 0 else []))
	for w: Array in port.data.get("floor_text", []):
		var l := Label3D.new()
		l.text = w[0]
		l.font_size = 128
		l.pixel_size = float(w[3]) / 128.0
		l.outline_size = 0
		l.modulate = Color("#e8e4d8")
		l.shaded = true
		l.rotation = Vector3(-PI / 2.0, deg_to_rad(float(w[4])), 0)
		l.position = Vector3(w[1], CURB + 0.025, w[2])
		add_child(l)
	for c in port.gantries:
		_gantries.append(_gantry(c))
	var d: Dictionary = port.jib.def
	var root := Node3D.new()
	root.position = Vector3(d.x, CURB, d.y)
	add_child(root)
	var paint := {"paint": Color(d.color), "paint2": Color(d.color2)}
	_piece(root, "jib_base_0", paint)
	var top := _piece(root, "jib_top_0", paint)
	var hook := _piece(self, "jib_hook_0", {})
	_jib = {"top": top, "hook": hook, "cable": _cable(self, 0.05)}


## Un modèle (ou plusieurs, posés par f) fondu en une maille, avec la matière du décor.
func _piece(parent: Node3D, model: String, paint: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(model, paint)
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _mesh(model: String, paint: Dictionary) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _cable(parent: Node3D, width: float) -> MeshInstance3D:
	if _cable_mat == null:
		_cable_mat = MeshKit.mat(DARK).duplicate()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 1.0, width)
	mi.mesh = box
	mi.material_override = _cable_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _stretch(cable: MeshInstance3D, x: float, z: float, low: float, high: float) -> void:
	cable.position = Vector3(x, (low + high) / 2.0, z)
	cable.scale = Vector3(1, maxf(0.05, high - low), 1)


func _ship(s: Dictionary, cargo: Array) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(s.x, Terrain.WATER, s.y)
	root.rotation.y = -deg_to_rad(float(s.rot))
	add_child(root)
	var kit := MeshKit.new()
	PlantKit.place_xf(kit, s.model, Transform3D(), 1.0, {"paint": Color(s.color), "paint2": Color(s.color2)})
	var colors: Array = ["#b8463a", "#3a6a94", "#4a7f64", "#d3a13c", "#8d949a", "#cf7238", "#33455f", "#e6e0d0"]
	var n := 2
	for c: Array in cargo:
		for k in int(c[2]):
			n += 3
			PlantKit.place(kit, "container_20", Vector3(c[0], float(s.deck) - Terrain.WATER + k * PortLife.CONTAINER_H, c[1]), 0.0, Vector3.ONE, 1.0,
				{"paint": Color(colors[n % 8])})
	var mi := MeshInstance3D.new()
	mi.mesh = kit.build()
	mi.material_override = material
	root.add_child(mi)
	# Le nom du navire, à l'avant, sur les deux bords.
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = s.name
		l.font_size = 96
		l.pixel_size = 0.0085
		l.outline_size = 0
		l.modulate = Color("#f3efe4")
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(s.sign[0], s.sign[2], side * float(s.sign[1]))
		l.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(l)
	return root


func _gantry(c: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(c.pos.x, 0.0, c.pos.y)
	add_child(root)
	var paint := {"paint": Color(c.def.color), "paint2": Color(c.def.color2)}
	_piece(root, "crane_gantry_0", paint).position.y = CURB
	var g := {"root": root, "trolley": _piece(root, "crane_trolley_0", paint), "spreader": _piece(root, "crane_spreader_0", {}), "held": _box(root),
		"cables": [], "stacks": {}, "shown": {}}
	g.trolley.position.y = CURB + 14.12
	for i in 4:
		g.cables.append(_cable(root, 0.06))
	for s: String in ["s0", "s1", "s2", "s3", "q0", "q1"]:
		g.stacks[s] = [_box(root), _box(root)]
		g.shown[s] = null
	return g


func _box(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = material
	mi.visible = false
	parent.add_child(mi)
	return mi


func _container(mi: MeshInstance3D, color: String) -> void:
	mi.visible = color != ""
	if color != "":
		mi.mesh = _mesh("container_20", {"paint": Color(color)})


func update(delta: float, focus: Vector2) -> void:
	if port.data.is_empty():
		return
	visible = port.rect.grow(SHOW).has_point(focus)
	if not visible:
		return
	_t += delta
	for i in _ships.size():
		# Les navires respirent avec la houle.
		_ships[i].position.y = Terrain.WATER + sin(_t * 0.7 + i * 1.7) * 0.05
		_ships[i].rotation.x = sin(_t * 0.5 + i) * 0.004
	for i in _gantries.size():
		_sync_gantry(_gantries[i], port.gantries[i])
	_sync_jib()
	_sync_pallets()


func _sync_gantry(g: Dictionary, c: Dictionary) -> void:
	g.trolley.position.z = c.z
	g.spreader.position = Vector3(0, c.h, c.z)
	_container(g.held, c.held)
	g.held.position = Vector3(0, float(c.h) - PortLife.CONTAINER_H, c.z)
	for i in 4:
		_stretch(g.cables[i], -0.75 + 1.5 * (i % 2), float(c.z) + (-0.55 if i < 2 else 0.55), float(c.h) + 0.7, CURB + 13.7)
	for s: String in g.stacks:
		var list: Array = c.stacks[s]
		if g.shown[s] == list:
			continue
		g.shown[s] = list.duplicate()
		for k in 2:
			var mi: MeshInstance3D = g.stacks[s][k]
			_container(mi, list[k] if k < list.size() else "")
			mi.position = Vector3(0, port.stack_top(c, s, k), port.row_z(c, s))


func _sync_jib() -> void:
	var j := port.jib
	var a: float = j.angle
	(_jib.top as Node3D).rotation.y = -a
	var at := port.jib_hook()
	var y: float = CURB + float(j.h)
	var hook: Node3D = _jib.hook
	hook.position = Vector3(at.x, y, at.y)
	hook.rotation.y = -(a - PI / 2.0)
	_stretch(_jib.cable, at.x, at.y, y + 3.3, CURB + 19.0)


func _sync_pallets() -> void:
	var seen := {}
	for p in port.pallets:
		seen[p.id] = true
		var mi: MeshInstance3D = _pallets.get(p.id)
		if mi == null:
			mi = _piece(self, "pallet_" + String(p.good), {})
			_pallets[p.id] = mi
		mi.position = Vector3(p.pos.x, CURB + 0.005 + float(p.y), p.pos.y)
		mi.rotation.y = p.ry
	for id in _pallets.keys():
		if not seen.has(id):
			(_pallets[id] as Node).queue_free()
			_pallets.erase(id)


## Morceaux d'une palette cassée : des planches et des caisses (corps physiques, voir PhysicsProps).
func wreckage(at: Vector2) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshKit.mesh_from(MeshKit.rounded_box(1.1, 0.04, 0.12, 0.01, 1) if i < 3 else MeshKit.rounded_box(0.36, 0.3, 0.36, 0.03, 1))
		mi.material_override = MeshKit.mat(Color("#b98d5c") if i < 3 else Color("#c9a06b"))
		mi.position = Vector3(at.x + randf_range(-0.4, 0.4), 0.4 + i * 0.12, at.y + randf_range(-0.4, 0.4))
		mi.rotation.y = randf() * TAU
		out.append(mi)
	return out
