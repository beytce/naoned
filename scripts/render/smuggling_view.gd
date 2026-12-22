class_name SmugglingView
extends Node3D
## Affichage de la contrebande (étape 22) : caisses par terre, dans les bras et à bord, croix à la craie devant
## les conteneurs marqués, portes ouvertes, lampes des douaniers.

const CURB := ZoneWorld.CURB
const SHOW := 150.0

var smuggling: Smuggling
var world: ZoneWorld
var material: Material
var _crates := {}
var _marks: Array[Node3D] = []
var _doors: Array[MeshInstance3D] = []
var _held: MeshInstance3D
var _held_good := ""
var _meshes := {}


func _init(s: Smuggling, w: ZoneWorld, mat: Material) -> void:
	smuggling = s
	world = w
	material = mat
	name = "Contrebande"
	for b in s.boxes:
		_marks.append(_mark(b))
		_doors.append(_open_doors(b))


func mesh(model: String, paint := {}) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _piece(parent: Node3D, model: String, paint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(model, paint)
	mi.material_override = material
	parent.add_child(mi)
	return mi


## Une croix à la craie au sol, devant les portes : lisible d'en haut.
func _mark(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.97, 0.95, 0.86)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.86, 0.7)
	m.emission_energy_multiplier = 0.45
	for a: float in [PI / 4.0, -PI / 4.0]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 0.012, 0.13)
		mi.mesh = box
		mi.material_override = m
		mi.rotation.y = a
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.position = Vector3(b.pos.x, CURB + 0.02, b.pos.y)
	add_child(root)
	return root


## Les battants ouverts, sur le conteneur dont les portes sont devant b.pos.
func _open_doors(b: Dictionary) -> MeshInstance3D:
	var best := {}
	var bd := INF
	for p: Dictionary in world.zone.props:
		if p.type == "container" and p.has("levels"):
			var d: float = Vector2(p.x, p.y).distance_to(b.pos - b.dir * 4.0)
			if d < bd:
				bd = d
				best = p
	var mi := _piece(self, "container_doors_0", {"paint": Color(best.get("color", "#b8463a"))})
	mi.position = Vector3(best.get("x", b.pos.x), CURB, best.get("y", b.pos.y))
	mi.rotation.y = -(b.dir as Vector2).angle()
	return mi


func update(player: Player) -> void:
	for i in smuggling.boxes.size():
		var b := smuggling.boxes[i]
		_marks[i].visible = b.state == "shut"
		_doors[i].visible = b.state == "open"
	var alive := {}
	for c in smuggling.crates:
		alive[c.id] = true
		if not _crates.has(c.id):
			var mi := _piece(self, "crate_" + String(c.good))
			var y: float = c.get("y", world.ground_at(c.pos))
			mi.position = Vector3(c.pos.x, y + 0.01, c.pos.y)
			mi.rotation.y = c.ry
			_crates[c.id] = mi
	for id in _crates.keys():
		if not alive.has(id):
			(_crates[id] as Node).queue_free()
			_crates.erase(id)
	# Dans les bras du joueur.
	if player.carrying != _held_good:
		_held_good = player.carrying
		if _held:
			_held.queue_free()
			_held = null
		if _held_good != "":
			_held = _piece(player.model.body, "crate_" + _held_good)
			_held.position = Vector3(0.42, 0.72, 0)
			_held.rotation.y = PI / 2.0
			_held.scale = Vector3.ONE / CharacterModel.SCALE
	player.model.pose = "carry" if player.carrying != "" else ""
	_lamps()


func _lamps() -> void:
	for g in smuggling.guards:
		if not is_instance_valid(g.n):
			continue
		var n: Npc = g.n
		var lamp: SpotLight3D = n.get_node_or_null("Lampe")
		if lamp == null:
			lamp = SpotLight3D.new()
			lamp.name = "Lampe"
			lamp.light_color = Color(1.0, 0.95, 0.8)
			lamp.light_energy = 5.0
			lamp.spot_range = Smuggling.DATA.SIGHT + 3.0
			lamp.spot_angle = rad_to_deg(Smuggling.DATA.HALF_ANGLE)
			lamp.position = Vector3(0, 1.5, 0)
			n.add_child(lamp)
		lamp.visible = n.alive and n.state != Npc.State.KNOCKED
		lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.22, 0))
