class_name CameraRig
extends Camera3D
## Caméra qui suit le joueur, vue du dessus inclinée, avec un peu d'avance dans la direction du mouvement.

const PITCH := deg_to_rad(54.0)

var focus := Vector2.ZERO
var _dist := 40.0
var _pitch := PITCH
var _lead := Vector2.ZERO
## Hauteur du sol sous le joueur (lissée) : la caméra monte avec les collines.
var _height := 0.0
## Essais : rapproche la caméra (1 = normal).
var zoom := 1.0


func _init() -> void:
	name = "Camera"
	near = 1.0
	far = 260.0
	fov = 34.0


func snap(p: Vector2) -> void:
	focus = p
	_lead = Vector2.ZERO


## mode : "foot", "car" ou "inside". vel : vitesse au sol (pour regarder un peu devant).
func follow(target: Vector2, vel: Vector2, mode: String, shake: float, delta: float, height := 0.0) -> void:
	_height = lerpf(_height, height, 1.0 - exp(-4.0 * delta))
	var size := get_viewport().get_visible_rect().size
	var portrait := size.x < size.y
	# Téléphone en portrait : champ plus large et caméra plus haute pour voir assez de rue.
	fov = 46.0 if portrait else 34.0
	var lead := 0.55 if mode == "car" else (0.0 if mode == "inside" else 0.35)
	_lead = _lead.lerp(vel * lead, 1.0 - exp(-3.0 * delta))
	focus = focus.lerp(target + _lead, 1.0 - exp(-6.0 * delta))
	var wanted := (50.0 + vel.length() * 0.6) if mode == "car" else (27.0 if mode == "inside" else 40.0)
	if portrait:
		wanted *= 1.55
	wanted *= zoom
	_dist = lerpf(_dist, wanted, 1.0 - exp(-2.5 * delta))
	# À l'intérieur, vue plus plongeante : les toits voisins ne cachent pas le joueur.
	_pitch = lerpf(_pitch, deg_to_rad(74.0) if mode == "inside" else PITCH, 1.0 - exp(-3.0 * delta))
	var s := shake * 0.35
	var o := Vector2(randf() - 0.5, randf() - 0.5) * s
	var f := focus + o
	position = Vector3(f.x, sin(_pitch) * _dist + _height, f.y + cos(_pitch) * _dist)
	look_at(Vector3(f.x, 0.8 + _height, f.y), Vector3.UP)
