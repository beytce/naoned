class_name CameraRig
extends Camera3D
## Caméra qui suit le joueur, vue du dessus inclinée, avec un peu d'avance dans la direction du mouvement.

## Vue basse (étape 33) : on voit les façades, leurs plantes et le bout de la rue.
const PITCH := deg_to_rad(47.0)
## L'ancienne vue, plus plongeante et plus proche (menu Options).
const HIGH_PITCH := deg_to_rad(57.0)

var focus := Vector2.ZERO
var _dist := 31.0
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
## Vue « vitrine » des menus (écran titre, création du personnage) : la caméra tourne seule autour
## de showcase_at, même jeu en pause. dist et pitch en mètres / radians, spin en radians par seconde.
var showcase := false
var showcase_at := Vector3.ZERO
var showcase_dist := 60.0
var showcase_pitch := deg_to_rad(40.0)
var showcase_spin := 0.06
## Secondes depuis le dernier coup de stick : la caméra ne se recale pas derrière la voiture juste après.
var manual_t := 99.0
var _t := 0.0


func _init() -> void:
	name = "Camera"
	near = 1.0
	far = 260.0
	fov = 34.0


## Tourne la caméra (amount : -1…1 par seconde de rotation, pleine vitesse à 1).
func turn(amount: float, delta: float) -> void:
	_yaw_goal += amount * TURN_SPEED * delta
	if absf(amount) > 0.05:
		manual_t = 0.0


## Ramène doucement la vue vers l'angle goal (derrière la voiture), sauf juste après un réglage à la main.
func ease_yaw(goal: float, rate: float, delta: float) -> void:
	manual_t += delta
	if manual_t < 2.5:
		return
	_yaw_goal = _yaw_goal + angle_difference(_yaw_goal, goal) * (1.0 - exp(-rate * delta))


## L'angle de vue qui place la caméra derrière une direction de marche (heading, radians, 0 = est).
static func yaw_behind(heading: float) -> float:
	return atan2(-cos(heading), -sin(heading))


func _process(delta: float) -> void:
	_t += delta
	if not showcase:
		return
	yaw += showcase_spin * delta
	_yaw_goal = yaw
	var back := -forward2() * cos(showcase_pitch) * showcase_dist
	position = showcase_at + Vector3(back.x, sin(showcase_pitch) * showcase_dist, back.y)
	look_at(showcase_at, Vector3.UP)


## Tourne la caméra d'un angle donné (souris).
func turn_by(angle: float) -> void:
	_yaw_goal += angle
	manual_t = 0.0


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


## Les quatre bords de l'image (plans), relevés une fois par image.
var _edges: Array[Plane] = []


func _look_over() -> void:
	_edges.clear()
	var all := get_frustum()
	for i in range(2, all.size()):
		_edges.append(all[i])


## Le point p (à la hauteur y) est-il à l'écran, à margin mètres près ?
func sees(p: Vector2, y: float, margin := 4.0) -> bool:
	var q := Vector3(p.x, y + 1.0, p.y)
	for e in _edges:
		if e.distance_to(q) > margin:
			return false
	return true


func snap(p: Vector2) -> void:
	focus = p
	_lead = Vector2.ZERO


## mode : "foot", "car", "inside", "hall" (hangar du port) ou "crane" (cabine de grue). vel : vitesse au sol (pour regarder un peu devant).
func follow(target: Vector2, vel: Vector2, mode: String, shake: float, delta: float, height := 0.0) -> void:
	_height = lerpf(_height, height, 1.0 - exp(-4.0 * delta))
	var size := get_viewport().get_visible_rect().size
	var portrait := size.x < size.y
	# Téléphone en portrait : champ plus large et caméra plus haute pour voir assez de rue.
	# Vite, le champ s'ouvre un peu : on sent la vitesse et on voit venir les carrefours.
	var rush := smoothstep(10.0, 32.0, vel.length()) if mode == "car" else 0.0
	fov = lerpf(fov, (46.0 if portrait else 34.0) + 5.0 * rush, 1.0 - exp(-3.0 * delta))
	var lead: float = {"boat": 0.7, "inside": 0.0, "hall": 0.15, "crane": 0.4}.get(mode, 0.35)
	var look := vel * lead
	if mode == "car":
		# On compense le retard de la caméra, puis on regarde devant, sans jamais pousser la voiture au bord de l'écran.
		var v := vel.length()
		look = vel / 6.0 + vel.normalized() * 7.0 * (1.0 - exp(-v * 0.09))
	_lead = _lead.lerp(look, 1.0 - exp(-3.0 * delta))
	focus = focus.lerp(target + _lead, 1.0 - exp(-6.0 * delta))
	var wanted: float = {"car": 42.0 + vel.length() * 0.6, "inside": 22.5, "hall": 36.0, "crane": 58.0, "boat": 50.0 + vel.length() * 0.7}.get(mode, 31.0)
	var low := Settings.view == "low"
	if low and mode in ["foot", "car", "boat"]:
		wanted *= 1.1
	if portrait:
		wanted *= 1.55
	wanted *= zoom
	_dist = lerpf(_dist, wanted, 1.0 - exp(-2.5 * delta))
	# À l'intérieur, vue de maison de poupée : on voit les murs du fond (ceux de devant s'abaissent, Rooms).
	_pitch = lerpf(_pitch, deg_to_rad({"inside": 51.0, "hall": 66.0}.get(mode, rad_to_deg(PITCH if low else HIGH_PITCH))), 1.0 - exp(-3.0 * delta))
	# Secousse lissée (bruit de sinus plutôt qu'un saut au hasard à chaque image).
	var s := shake * 0.35
	var o := Vector2(sin(_t * 31.0) + sin(_t * 17.3), cos(_t * 27.0) + sin(_t * 13.1)) * 0.5 * s
	var f := focus + o
	yaw = lerp_angle(yaw, _yaw_goal, 1.0 - exp(-10.0 * delta))
	var back := -forward2() * cos(_pitch) * _dist
	position = Vector3(f.x + back.x, sin(_pitch) * _dist + _height, f.y + back.y)
	look_at(Vector3(f.x, 0.8 + _height, f.y), Vector3.UP)
	_look_over()
