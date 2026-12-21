class_name StreetPropsView
extends Node3D
## Affichage du mobilier de rue (StreetProps) : ce qui est debout ou plié près du joueur est dessiné
## par une MultiMesh par modèle (un appel de dessin chacun) ; ce qui a été renversé est un nœud à part
## qui suit son corps physique.

const CURB := WorldBuilder.CURB
const REBUILD_STEP := 20.0

var props: StreetProps
var world: ZoneWorld
var material: Material
var _meshes := {}
var _multi := {}
var _built_at := Vector2(INF, INF)
var _built_version := -1


func _init(p: StreetProps, w: ZoneWorld, mat: Material) -> void:
	props = p
	world = w
	material = mat
	name = "MobilierAffiche"
	props.make_node = make_node


## Maillage d'un objet (un par modèle et couleur), fait une fois.
func mesh_of(it: Dictionary) -> Mesh:
	var key := "%s|%s|%.2f" % [it.model, it.paint, it.shade]
	if _meshes.has(key):
		return _meshes[key]
	var kit := MeshKit.new()
	var accent := Color(it.paint) if it.paint != "" else Color.WHITE
	if it.model == "crate":
		kit.shape(MeshKit.rounded_box(0.75, 0.7, 0.75, 0.05, 1), Vector3(0, 0.35, 0), WorldBuilder.shade(accent, it.shade))
	else:
		PlantKit.place_xf(kit, it.model, Transform3D(), 1.0, {"paint": accent} if it.paint != "" else {})
	var mesh := kit.build()
	_meshes[key] = mesh
	return mesh


func make_node(it: Dictionary) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(it)
	mi.material_override = material
	return mi


func _xf(it: Dictionary) -> Transform3D:
	var base := Vector3(it.pos.x, world.relief_at(it.pos) + CURB + (0.7 if it.stack else 0.0), it.pos.y)
	return Transform3D((it.tilt as Basis) * Basis(Vector3.UP, it.ry).scaled_local(it.scale), base)


func update(focus: Vector2) -> void:
	if props.version == _built_version and focus.distance_to(_built_at) < REBUILD_STEP:
		return
	_built_version = props.version
	_built_at = focus
	var groups := {}
	for it: Dictionary in props.near(focus, StreetProps.NEAR):
		if it.state == "moving":
			continue
		var key := "%s|%s|%.2f" % [it.model, it.paint, it.shade]
		if not groups.has(key):
			groups[key] = {"mesh": mesh_of(it), "xfs": []}
		groups[key].xfs.append(_xf(it))
	for key in _multi:
		if not groups.has(key):
			(_multi[key] as MultiMeshInstance3D).multimesh.visible_instance_count = 0
	for key in groups:
		var g: Dictionary = groups[key]
		var mmi: MultiMeshInstance3D = _multi.get(key)
		if mmi == null:
			mmi = MultiMeshInstance3D.new()
			mmi.material_override = material
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = g.mesh
			mmi.multimesh = mm
			add_child(mmi)
			_multi[key] = mmi
		var mm2 := mmi.multimesh
		var xfs: Array = g.xfs
		if mm2.instance_count < xfs.size():
			mm2.instance_count = xfs.size() + 16
		for i in xfs.size():
			mm2.set_instance_transform(i, xfs[i])
		mm2.visible_instance_count = xfs.size()
