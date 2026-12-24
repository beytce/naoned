class_name CameraRig
extends Camera3D
## Caméra fixe (étape 35) : elle regarde toujours vers le nord, inclinée à 45°, et suit le joueur sans
## jamais tourner. Haut de l'écran = nord, droite = est : une direction du stick est une direction de la carte.
## Seule la vue « vitrine » des menus (écran titre) tourne encore.

const PITCH := deg_to_rad(45.0)
## Champ vertical étroit : peu de perspective, comme une maquette vue d'un peu loin.
const FOV := 28.0
## Recul (m) selon ce qu'on fait. À pied, le personnage occupe un huitième de la hauteur de l'écran.
const FAR_BY_MODE := {"foot": 36.0, "swim": 34.0, "car": 41.0, "inside": 24.0, "hall": 38.0, "great": 32.0, "crane": 66.0, "boat": 52.0}
## Le joueur est un peu au-dessus du milieu de l'image : on voit mieux devant quand on descend.
const LOW := 0.7

## Avance à pied (étape 39) : quand on garde la même direction, le cadre glisse vers là où l'on va, d'un seul
## mouvement. Part de l'image laissée devant : sur les côtés (largeur), vers le bas et vers le haut (hauteur).
const AHEAD_SIDE := 0.12
const AHEAD_DOWN := 0.10
const AHEAD_UP := 0.04
## Il faut tenir la même direction ce temps-là (s) : un virage ou un pas de côté ne fait pas tanguer l'image.
const AHEAD_AFTER := 0.35
## Durée du glissement (s), et du retour au centre quand on s'arrête.
const AHEAD_TIME := 0.7
const AHEAD_BACK := 1.2
## Écart d'angle au-delà duquel on a changé de direction.
const SAME_WAY := deg_to_rad(38.0)

var focus := Vector2.ZERO
var _dist := 27.0
var _pitch := PITCH
var _lead := Vector2.ZERO
## Avance à pied : direction tenue, depuis combien de temps, repos, but et vitesse du glissement.
var _way := Vector2.ZERO
var _held := 0.0
var _rest := 0.0
var _ahead_to := Vector2.ZERO
var _ahead := Vector2.ZERO
var _ahead_v := Vector2.ZERO
## Vrai quand on se bat : le cadre revient sur le joueur et n'en bouge plus.
var steady := false
## Hauteur du sol sous le joueur (lissée) : la caméra monte avec les collines.
var _height := 0.0
## Essais : rapproche la caméra (1 = normal).
var zoom := 1.0
## Zoom du joueur (stick droit, molette, + et -) : 1 normal, plus grand = plus loin. Gardé dans les options.
const ZOOM_IN := 0.8
const ZOOM_OUT := 2.4
## Jamais plus loin que ça (m) : au-delà, le décor détaillé n'est plus construit.
const DIST_MAX := 100.0
var _zoom := 1.0
## En visant : décalage vers la cible (m), et recul en plus (fusil de précision). À zéro sinon.
var aim := Vector2.ZERO
var aim_far := 1.0
var _aim := Vector2.ZERO
## On est poursuivi : la vue recule un peu, pour voir venir.
var tense := false
const TENSE := 1.18
var _tense := 1.0
## Angle de la vue : 0 en jeu, toujours. (La vue vitrine s'en sert.)
var yaw := 0.0
## Vue « vitrine » des menus (écran titre, création du personnage) : la caméra tourne seule autour
## de showcase_at, même jeu en pause. dist et pitch en mètres / radians, spin en radians par seconde.
var showcase := false:
	set(v):
		showcase = v
		if not v:
			yaw = 0.0
var showcase_at := Vector3.ZERO
## Viseur photo (étape 41) : le cadre se pose là, à cette distance ; INF : pas de photo en cours.
var photo_at := Vector2.INF
var photo_dist := 26.0
var showcase_dist := 60.0
var showcase_pitch := deg_to_rad(40.0)
var showcase_spin := 0.06
var _t := 0.0


func _init() -> void:
	name = "Camera"
	near = 1.0
	far = 260.0
	fov = FOV


func _process(delta: float) -> void:
	_t += delta
	if not showcase:
		return
	yaw += showcase_spin * delta
	var back := -forward2() * cos(showcase_pitch) * showcase_dist
	fov = 34.0
	position = showcase_at + Vector3(back.x, sin(showcase_pitch) * showcase_dist, back.y)
	look_at(showcase_at, Vector3.UP)


## Direction « vers le haut de l'écran », sur la carte (x est, y sud).
func forward2() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


## Direction « vers la droite de l'écran », sur la carte.
func right2() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


## Une direction de manette (x droite, y bas de l'écran) sur la carte : la même, la vue ne tourne pas.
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


## Le joueur change le zoom : by en « crans » (positif = plus loin). Renvoie vrai s'il a bougé.
static func zoom_by(by: float) -> bool:
	var was := Settings.cam_zoom
	Settings.cam_zoom = clampf(was * pow(1.18, by), ZOOM_IN, ZOOM_OUT)
	return Settings.cam_zoom != was


## Recul de la caméra (m).
func distance() -> float:
	return _dist


func snap(p: Vector2) -> void:
	focus = p
	_lead = Vector2.ZERO
	_ahead = Vector2.ZERO
	_ahead_v = Vector2.ZERO
	_ahead_to = Vector2.ZERO
	_held = 0.0


## Coupe franche : le cadre est tout de suite à sa place (on passe la porte d'un grand intérieur, l'image est fermée).
func cut(p: Vector2, height: float, mode: String) -> void:
	_height = height
	_dist = float(FAR_BY_MODE.get(mode, 32.0)) * Settings.cam_zoom
	_pitch = _pitch_of(mode)
	snap(_frame(p, mode))


## La grande salle où l'on est (étape 41) : le cadre reste sur elle, on ne regarde pas le noir autour.
var room := Rect2()


func _frame(p: Vector2, mode: String) -> Vector2:
	if mode != "great" or not room.has_area():
		return p
	var size := get_viewport().get_visible_rect().size
	var wide := minf(room.size.x / 2.0, tan(deg_to_rad(fov / 2.0)) * size.x / maxf(1.0, size.y) * _dist - 3.0)
	var tall := tan(deg_to_rad(fov / 2.0)) * _dist
	return Vector2(clampf(p.x, room.position.x + wide, room.end.x - wide),
		clampf(p.y, minf(room.position.y + tall * 0.8, room.get_center().y), maxf(room.end.y - tall * 0.75, room.get_center().y)))


static func _pitch_of(mode: String) -> float:
	return deg_to_rad(float({"inside": 52.0, "hall": 62.0, "great": 50.0, "crane": 52.0}.get(mode, rad_to_deg(PITCH))))


## Où glisse le cadre à pied (m au sol). La direction doit être tenue un instant ; en changer garde l'avance
## d'avant le temps que la nouvelle s'installe, s'arrêter la rend doucement.
func _look_where_we_go(vel: Vector2, on: bool, delta: float) -> Vector2:
	if not on:
		_ahead_to = Vector2.ZERO
		_held = 0.0
	elif vel.length() > 1.5:
		_rest = 0.0
		if _way != Vector2.ZERO and absf(_way.angle_to(vel)) < SAME_WAY:
			_held += delta
			_way = _way.slerp(vel.normalized(), minf(1.0, delta * 4.0))
		else:
			_way = vel.normalized()
			_held = 0.0
		if _held >= AHEAD_AFTER:
			var tall := 2.0 * _dist * tan(deg_to_rad(fov) / 2.0)
			var view := get_viewport().get_visible_rect().size
			var wide := tall * view.x / maxf(1.0, view.y)
			_ahead_to = Vector2(_way.x * wide * AHEAD_SIDE, _way.y * tall / sin(_pitch) * (AHEAD_DOWN if _way.y > 0.0 else AHEAD_UP))
	else:
		_held = 0.0
		_rest += delta
		if _rest > 0.4:
			_ahead_to = Vector2.ZERO
	# Ressort sans rebond : départ et arrivée en douceur.
	var rate := 4.6 / (AHEAD_TIME if _ahead_to != Vector2.ZERO or not on else AHEAD_BACK)
	var dt := minf(delta, 0.05)
	_ahead_v += ((_ahead_to - _ahead) * rate * rate - _ahead_v * 2.0 * rate) * dt
	_ahead += _ahead_v * dt
	return _ahead


## mode : une clé de FAR_BY_MODE. vel : vitesse au sol (pour regarder un peu devant, en véhicule seulement).
func follow(target: Vector2, vel: Vector2, mode: String, shake: float, delta: float, height := 0.0) -> void:
	if not target.is_finite():
		# Un véhicule tout juste créé n'a pas encore de position à l'écran.
		return
	_height = lerpf(_height, height, 1.0 - exp(-5.0 * delta))
	if photo_at != Vector2.INF:
		focus = focus.lerp(photo_at, 1.0 - exp(-11.0 * delta))
		_dist = lerpf(_dist, photo_dist, 1.0 - exp(-10.0 * delta))
		_pitch = lerpf(_pitch, deg_to_rad(40.0), 1.0 - exp(-4.0 * delta))
		position = Vector3(focus.x, sin(_pitch) * _dist + _height, focus.y + cos(_pitch) * _dist)
		look_at(Vector3(focus.x, 0.9 + _height, focus.y), Vector3.UP)
		_look_over()
		return
	var size := get_viewport().get_visible_rect().size
	var portrait := size.x < size.y
	var look := Vector2.ZERO
	var wanted: float = FAR_BY_MODE.get(mode, 32.0)
	match mode:
		"car", "boat":
			# On regarde devant, plus loin vers le bas de l'écran (la vue inclinée y montre moins de rue),
			# et on recule avec la vitesse. Le recul remplace la caméra tournante d'avant.
			var v := vel.length()
			look = vel / 6.0 + vel.normalized() * 8.0 * (1.0 - exp(-v * 0.08))
			look.y *= 1.25 if look.y > 0.0 else 0.8
			wanted += v * 0.75
	_zoom = lerpf(_zoom, Settings.cam_zoom, 1.0 - exp(-9.0 * delta))
	var indoors := mode in ["inside", "hall", "great"]
	_tense = lerpf(_tense, (TENSE if mode == "foot" and tense else 1.0) * aim_far, 1.0 - exp(-2.0 * delta))
	wanted *= (minf(_zoom, 1.6) if indoors else _zoom) * _tense * zoom * (1.45 if portrait else 1.0)
	wanted = minf(wanted, DIST_MAX)
	fov = lerpf(fov, FOV + (12.0 if portrait else 0.0), 1.0 - exp(-3.0 * delta))
	_lead = _lead.lerp(look, 1.0 - exp(-(3.0 if mode in ["car", "boat"] else 6.0) * delta))
	_aim = _aim.lerp(aim, 1.0 - exp(-4.0 * delta))
	var ahead := _look_where_we_go(vel, mode in ["foot", "great"] and Settings.cam_ahead and not steady and aim == Vector2.ZERO, delta)
	focus = focus.lerp(_frame(target + _lead + _aim + ahead, mode), 1.0 - exp(-(6.0 if mode in ["car", "boat"] else 18.0) * delta))
	_dist = lerpf(_dist, wanted, 1.0 - exp(-(8.0 if absf(_zoom - Settings.cam_zoom) > 0.01 else 2.5) * delta))
	# À l'intérieur, un peu plus plongeant : on voit la salle entière, murs du fond compris.
	_pitch = lerpf(_pitch, _pitch_of(mode), 1.0 - exp(-3.0 * delta))
	# Secousse lissée (bruit de sinus plutôt qu'un saut au hasard à chaque image).
	var s := shake * 0.35
	var o := Vector2(sin(_t * 31.0) + sin(_t * 17.3), cos(_t * 27.0) + sin(_t * 13.1)) * 0.5 * s
	var f := focus + o + Vector2(0, LOW if mode != "inside" else 0.0)
	var back := -forward2() * cos(_pitch) * _dist
	position = Vector3(f.x + back.x, sin(_pitch) * _dist + _height, f.y + back.y)
	look_at(Vector3(f.x, 0.8 + _height, f.y), Vector3.UP)
	_look_over()
