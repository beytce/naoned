class_name Player
extends CharacterBody3D
## Le joueur à pied. Quand il conduit, c'est le véhicule qui bouge et le joueur suit.

const LAYER := 2
const RADIUS := 0.35
const WALK := 3.2
const RUN := 6.2

const LOOK := {
	"skin": "#f6c8a4", "shirt": "#5ec4b6", "pants": "#4b5a86", "hair": "#5a3a2a",
	"hair_style": "short", "scale": 1.0, "backpack": "#ff8f7a",
}

## Direction du regard, radians (0 = est).
var facing := 0.0
var vehicle: Vehicle = null
var model: CharacterModel
var vel2 := Vector2.ZERO


func _init() -> void:
	name = "Joueur"
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = LAYER
	collision_mask = 1 | Vehicle.LAYER
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	model = CharacterModel.new(LOOK, true)
	add_child(model)


var pos2: Vector2:
	get: return Vector2(position.x, position.z)
	set(v): position = Vector3(v.x, 0, v.y)


func speed() -> float:
	return vel2.length()


func walk(delta: float, move: Vector2, run: bool) -> void:
	if vehicle:
		position = vehicle.position
		facing = vehicle.heading
		vel2 = Vector2.ZERO
		return
	var target := move * (RUN if run else WALK)
	vel2 = vel2.lerp(target, 1.0 - exp(-14.0 * delta))
	if move.length() > 0.1:
		facing = rotate_toward(facing, move.angle(), 14.0 * delta)
	velocity = Vector3(vel2.x, 0, vel2.y)
	move_and_slide()
	position.y = 0
	vel2 = Vector2(velocity.x, velocity.z)
	model.rotation.y = -facing
