class_name BirdsView
extends Node3D
## Affichage des oiseaux : deux MultiMesh par espèce (corps, ailes ouvertes en vol).

const CURB := WorldBuilder.CURB

var birds: Birds
var world: ZoneWorld
var _multi := {}


func _init(b: Birds, w: ZoneWorld, material: Material) -> void:
	birds = b
	world = w
	name = "Oiseaux"
	for kind: String in ["pigeon", "gull"]:
		for part: String in ["", "_wing"]:
			var kit := MeshKit.new()
			PlantKit.place_xf(kit, "%s%s_0" % [kind, part], Transform3D())
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kit.build()
			mm.instance_count = Birds.MAX_BIRDS * 2 + 32
			mm.visible_instance_count = 0
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = material
			mmi.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 400, 10000))
			add_child(mmi)
			_multi[kind + part] = mm


func update() -> void:
	var count := {}
	for key: String in _multi:
		count[key] = 0
	for b in birds.birds:
		var flying: bool = b.h > 0.02 or b.state == "fly"
		var ground := world.relief_at(b.pos) + CURB
		# Le modèle regarde vers +Z.
		var basis := Basis(Vector3.UP, PI / 2.0 - float(b.facing))
		if not flying:
			# Picore : le corps bascule vers l'avant par à-coups.
			var peck := maxf(0.0, sin(float(b.phase) * 7.0)) * (1.0 if fmod(float(b.phase), 3.0) < 1.4 else 0.0)
			basis = basis * Basis(Vector3.RIGHT, peck * 0.75)
		var at := Vector3(b.pos.x, ground + float(b.h), b.pos.y)
		_put(count, b.kind, Transform3D(basis, at))
		if flying:
			var big: bool = b.kind == "gull"
			var flap := sin(float(b.phase) * (9.0 if big else 22.0)) * (0.45 if big else 0.8)
			var body := Transform3D(basis, at + Vector3(0, 0.32 if big else 0.18, 0))
			_put(count, b.kind + "_wing", body * Transform3D(Basis(Vector3.BACK, flap), Vector3.ZERO))
			_put(count, b.kind + "_wing", body * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, flap), Vector3.ZERO))
	for key: String in _multi:
		(_multi[key] as MultiMesh).visible_instance_count = count[key]


func _put(count: Dictionary, key: String, xf: Transform3D) -> void:
	var mm: MultiMesh = _multi[key]
	if count[key] < mm.instance_count:
		mm.set_instance_transform(count[key], xf)
		count[key] += 1
