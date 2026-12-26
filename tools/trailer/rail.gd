class_name TrailerRail
extends Node
## Une caméra de cinéma pour les plans d'ambiance : elle prend la main après celle du jeu, à chaque image.

var g: Node
var on := false
var at := Vector2.ZERO
var up := 0.0
var dist := 40.0
var pitch := 40.0
var yaw := 0.0
var fov := 28.0


func _init(game: Node) -> void:
	g = game
	process_priority = 10000


func _process(_delta: float) -> void:
	if not on:
		return
	var c: CameraRig = g.camera
	var h: float = maxf(-0.5, g.world.relief_at(at)) if g.world.has_method("relief_at") else 0.0
	up = lerpf(up, h, 0.03) if up != 0.0 else h
	var a := deg_to_rad(pitch)
	var back := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw))) * cos(a) * dist
	c.fov = fov
	c.position = Vector3(at.x + back.x, up + sin(a) * dist, at.y + back.y)
	c.look_at(Vector3(at.x, up + 0.8, at.y), Vector3.UP)
	c._look_over()
	(g._tilt.material as ShaderMaterial).set_shader_parameter("focus", Vector2(0.5, 0.52))
