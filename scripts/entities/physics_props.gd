class_name PhysicsProps
extends Node3D
## Objets qui obéissent à la physique (moteur Jolt) : pièces arrachées aux voitures, et objets de
## rue renversés. Comme le reste du jeu, la physique se joue sur un sol plat (y = 0) et sur les
## obstacles en colonnes de ZoneWorld ; l'affichage pose chaque objet sur le relief.
## Les objets loin du joueur (FAR) sont rangés : débris effacés, objets de rue remis en place.

const LAYER := 16
const FLOOR_LAYER := 32
const MAX_DEBRIS := 40
## Au-delà, hors de vue : rangé.
const FAR := 150.0

var world: ZoneWorld
## Position du joueur (réglée par le jeu) : on range ce qui est loin.
var focus := Vector2.ZERO
## Corps physiques : {body, view (affichage, hors du corps), offset (corps → affichage), kind, on_reset}.
var items: Array[Dictionary] = []


func _init(w: ZoneWorld) -> void:
	world = w
	name = "ObjetsPhysiques"


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "SolPhysique"
	floor_body.collision_layer = FLOOR_LAYER
	floor_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child(floor_body)


## Un nœud affiché devient un objet physique, à sa place actuelle (repère du monde affiché).
## La forme de collision est la boîte qui l'englobe. kind : "debris" (effacé loin du joueur) ou autre.
## on_reset : appelé quand l'objet est rangé (objet de rue remis en place).
func add_body(node: Node3D, vel: Vector3, mass := 15.0, kind := "debris", on_reset := Callable()) -> RigidBody3D:
	var g := node.global_transform if node.is_inside_tree() else node.transform
	var lift := world.ground_at(Vector2(g.origin.x, g.origin.z))
	var body := RigidBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 1 | ZoneWorld.WATER_LAYER | Player.LAYER | Vehicle.LAYER | Npc.LAYER | LAYER | FLOOR_LAYER
	body.mass = mass
	body.continuous_cd = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.15
	body.physics_material_override = mat
	body.transform = Transform3D(g.basis.orthonormalized(), g.origin - Vector3(0, lift, 0))
	# L'affichage garde l'échelle du nœud : il suit le corps avec ce décalage.
	var offset := body.transform.affine_inverse() * Transform3D(g.basis, g.origin - Vector3(0, lift, 0))
	var box := _bounds(node)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sc := offset.basis.get_scale()
	bs.size = (box.size * sc).max(Vector3(0.06, 0.06, 0.06))
	shape.shape = bs
	shape.position = offset * box.get_center()
	body.add_child(shape)
	add_child(body)
	var view := Node3D.new()
	view.name = "Vue"
	add_child(view)
	if node.get_parent():
		node.get_parent().remove_child(node)
	node.transform = Transform3D()
	view.add_child(node)
	body.linear_velocity = vel
	body.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	var item := {"body": body, "view": view, "offset": offset, "kind": kind}
	if on_reset.is_valid():
		item.on_reset = on_reset
	items.append(item)
	_sync(item)
	if kind == "debris":
		var debris := items.filter(func(it): return it.kind == "debris")
		if debris.size() > MAX_DEBRIS:
			_remove(debris[0])
	return body


## Pièce arrachée à une voiture (VehicleModel.debris_sink).
func add_debris(node: Node3D, vel: Vector3, _size: Vector3) -> void:
	add_body(node, vel, 14.0, "debris")


## Souffle d'une explosion : tout ce qui est à portée est projeté.
func blast(at: Vector2, radius: float, force: float) -> void:
	for it in items:
		var b: RigidBody3D = it.body
		var p := Vector2(b.position.x, b.position.z)
		var d := p.distance_to(at)
		if d > radius:
			continue
		var k := 1.0 - d / radius
		var dir := (p - at).normalized() if d > 0.01 else Vector2.RIGHT
		b.sleeping = false
		b.apply_central_impulse((Vector3(dir.x, 0.9, dir.y)) * force * k * b.mass)
		b.angular_velocity += Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6)) * k


func _physics_process(_delta: float) -> void:
	for it in items.duplicate():
		var b: RigidBody3D = it.body
		var p := Vector2(b.position.x, b.position.z)
		if p.distance_to(focus) > FAR:
			_remove(it)
			continue
		# Tombé hors du monde (sous le sol) : on l'efface.
		if b.position.y < -5.0:
			_remove(it)
			continue
		if not b.sleeping:
			_sync(it)


## L'affichage suit le corps, posé sur le relief.
func _sync(it: Dictionary) -> void:
	var b: RigidBody3D = it.body
	var lift := world.ground_at(Vector2(b.position.x, b.position.z))
	(it.view as Node3D).global_transform = Transform3D(Basis(), Vector3(0, lift, 0)) * b.transform * (it.offset as Transform3D) if is_inside_tree() else b.transform


func _remove(it: Dictionary) -> void:
	items.erase(it)
	if it.has("on_reset"):
		(it.on_reset as Callable).call()
	(it.body as Node).queue_free()
	(it.view as Node).queue_free()


## Boîte qui englobe les maillages d'un nœud (dans son repère).
static func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[node, Transform3D()]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0]
		var xf: Transform3D = pair[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var b := xf * (n as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return box if not first else AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
