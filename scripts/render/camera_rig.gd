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
## Rotation autour du joueur (radians, 0 = on regarde vers le nord). Seulement à l'horizontale :
## la hauteur et l'inclinaison ne changent pas.
var yaw := 0.0
var _yaw_goal := 0.0
const TURN_SPEED := 2.4


func _init() -> void:
	name = "Camera"
	near = 1.0
	far = 260.0
	fov = 34.0


## Tourne la caméra (amount : -1…1 par seconde de rotation, pleine vitesse à 1).
func turn(amount: float, delta: float) -> void:
	_yaw_goal += amount * TURN_SPEED * delta


## Tourne la caméra d'un angle donné (souris).
func turn_by(angle: float) -> void:
	_yaw_goal += angle


## Remet la vue face au nord (le plus court chemin).
func recenter() -> void:
	_yaw_goal = yaw + angle_difference(yaw, 0.0)


## Direction « vers le haut de l'écran », sur la carte (x est, y sud).
func forward2() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


## Direction « vers la droite de l'écran », sur la carte.
func right2() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


## Une direction de manette (x droite, y bas de l'écran) traduite sur la carte selon la vue.
func to_map(v: Vector2) -> Vector2:
	return right2() * v.x - forward2() * v.y


func snap(p: Vector2) -> void:
	focus = p
	_lead = Vector2.ZERO


## mode : "foot", "car", "inside", "hall" (hangar du port) ou "crane" (cabine de grue). vel : vitesse au sol (pour regarder un peu devant).
func follow(target: Vector2, vel: Vector2, mode: String, shake: float, delta: float, height := 0.0) -> void:
	_height = lerpf(_height, height, 1.0 - exp(-4.0 * delta))
	var size := get_viewport().get_visible_rect().size
	var portrait := size.x < size.y
	# Téléphone en portrait : champ plus large et caméra plus haute pour voir assez de rue.
	fov = 46.0 if portrait else 34.0
	var lead: float = {"car": 0.55, "boat": 0.7, "inside": 0.0, "hall": 0.15, "crane": 0.4}.get(mode, 0.35)
	_lead = _lead.lerp(vel * lead, 1.0 - exp(-3.0 * delta))
	focus = focus.lerp(target + _lead, 1.0 - exp(-6.0 * delta))
	var wanted: float = {"car": 50.0 + vel.length() * 0.6, "inside": 27.0, "hall": 40.0, "crane": 62.0, "boat": 58.0 + vel.length() * 0.7}.get(mode, 40.0)
	if portrait:
		wanted *= 1.55
	wanted *= zoom
	_dist = lerpf(_dist, wanted, 1.0 - exp(-2.5 * delta))
	# À l'intérieur, vue plus plongeante : les toits voisins ne cachent pas le joueur.
	_pitch = lerpf(_pitch, deg_to_rad({"inside": 74.0, "hall": 66.0}.get(mode, 54.0)), 1.0 - exp(-3.0 * delta))
	var s := shake * 0.35
	var o := Vector2(randf() - 0.5, randf() - 0.5) * s
	var f := focus + o
	yaw = lerp_angle(yaw, _yaw_goal, 1.0 - exp(-10.0 * delta))
	var back := -forward2() * cos(_pitch) * _dist
	position = Vector3(f.x + back.x, sin(_pitch) * _dist + _height, f.y + back.y)
	look_at(Vector3(f.x, 0.8 + _height, f.y), Vector3.UP)
