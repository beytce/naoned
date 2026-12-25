class_name PointDrive
extends RefCounted
## « Le stick montre où aller » (étape 35) : avec une caméra fixe, on pousse le stick vers un endroit de
## l'écran et le véhicule s'y dirige de lui-même. Cette classe ne fait que tourner le volant et doser les
## pédales : la physique (poids, glisse, pluie) reste celle du véhicule.
##
## Au pas, le véhicule tourne très court vers la direction montrée (« pivot »), mais toujours en roulant : un
## demi-tour prend deux secondes. S'il manque de place, il le fait en trois temps, tout seul.
## Gâchettes : R2 accélère à fond, L2 freine puis recule (le stick montre alors où va l'arrière).

## Derrière soi (on freine d'abord), et à peu près en face.
const BEHIND := deg_to_rad(118.0)
const READY := deg_to_rad(72.0)
## La voiture suit la rue quand le stick la montre à peu près (moins de FOLLOW).
const FOLLOW := deg_to_rad(32.0)

var _backing := false
var _back_time := 0.0
var _stuck := 0.0
## Il a roulé depuis le dernier arrêt (s'il ne bouge plus, c'est que quelque chose le bloque, pas qu'il démarre).
var _rolled := false
## Marches arrière faites sans avoir pu repartir, et depuis combien de temps il roule librement.
var _tries := 0
var _free := 0.0
## Retenu par un câble (crochet de dépannage) : il tire, il ne manœuvre pas.
var held := false


## stick : direction voulue sur la carte (longueur 0…1). pedals : gâchettes (-1 frein … 1 accélérateur).
## heading, speed : du véhicule. road : direction de la rue sous lui (Vector2.ZERO : hors d'une rue).
## tight : tourne court (deux-roues). Rend {throttle, steer, pivot}.
func steer(delta: float, stick: Vector2, pedals: float, heading: float, speed: float, road := Vector2.ZERO, tight := false) -> Dictionary:
	var push := clampf(stick.length(), 0.0, 1.0)
	if push < 0.15:
		_backing = false
		_stuck = 0.0
		_rolled = false
		_tries = 0
		return {"throttle": pedals, "steer": 0.0}
	var want := stick.angle()
	# Marche arrière demandée à la gâchette : le stick montre où va l'arrière.
	if pedals < -0.1 and speed < 1.0:
		_backing = false
		var tail := angle_difference(heading + PI, want)
		# (Montré droit devant : on recule simplement tout droit.)
		return {"throttle": pedals, "steer": 0.0 if absf(tail) > BEHIND else clampf(-tail * 1.8, -1.0, 1.0)}
	want = _along(want, road)
	var off := angle_difference(heading, want)
	var turn := absf(off)
	# Coincé contre un mur, roues qui poussent dans le vide : un coup de marche arrière.
	_stuck = _stuck + delta if not _backing and absf(speed) < 0.4 and pedals > -0.1 else 0.0
	_rolled = _rolled or absf(speed) > 1.0
	_free = _free + delta if speed > 2.0 else 0.0
	if _free > 1.2:
		_tries = 0
	# Deux manœuvres pour rien : il est au fond d'un coin. Il ressort comme il est entré, en reculant plus loin,
	# tout droit puis en braquant de l'autre côté.
	var cornered := _tries > 2
	if _backing:
		_back_time += delta
		# (Assez tourné, ou plus de place derrière : on repart vers l'avant.)
		if not cornered and turn < READY * 0.8 and _stuck_free() or _back_time > (4.0 if cornered else 2.2) or _back_time > 0.6 and absf(speed) < 0.15:
			_backing = false
			_stuck = 0.0
			_rolled = false
	elif not held and turn > 0.15 and _stuck > (0.25 if _rolled and turn > READY * 0.8 else 0.9):
		_backing = true
		_back_time = 0.0
		_tries += 1
	if _backing:
		if speed > 0.6:
			return {"throttle": -1.0, "steer": signf(off)}
		var lock := -signf(off)
		if cornered:
			lock = [0.0, -lock, lock][_tries % 3]
		return {"throttle": -0.75, "steer": lock}
	var gas := maxf(push, pedals) if pedals > -0.1 else pedals
	if pedals > -0.1:
		# Virage serré : on lève le pied, et on freine si l'on arrive bien trop vite.
		var room := clampf(1.25 - (turn - 0.45) * 1.1, 0.15, 1.0)
		gas *= room
		if turn > READY and absf(speed) < 5.0:
			# Il tourne court : juste assez de gaz pour rouler au pas.
			gas = clampf((4.6 - speed) * 0.5, 0.0, 0.8)
		elif turn > BEHIND and not tight:
			gas = -1.0
		elif not tight and speed > safe_speed(turn):
			# Trop vite pour tourner autant : on freine d'autant plus fort qu'on dépasse.
			gas = -clampf((speed - safe_speed(turn)) / 5.0, 0.15, 1.0)
		elif tight and turn > 0.8 and speed > 13.0:
			gas = -0.5
	return {"throttle": gas, "steer": clampf(off * 2.4, -1.0, 1.0), "pivot": clampf(off * 1.6, -1.0, 1.0) * smoothstep(0.12, 0.6, turn) * push}


## Vitesse (m/s) à laquelle on peut encore tourner de « turn » radians sans sortir de la rue.
static func safe_speed(turn: float) -> float:
	return lerpf(34.0, 8.0, smoothstep(0.2, 1.0, turn))


func _stuck_free() -> bool:
	return _back_time > 0.35


## Le stick montre à peu près la rue : on prend sa direction exacte (elle tourne, on n'a pas à corriger).
static func _along(want: float, road: Vector2) -> float:
	if road == Vector2.ZERO:
		return want
	var dir := road if road.dot(Vector2.from_angle(want)) >= 0.0 else -road
	var gap := angle_difference(want, dir.angle())
	if absf(gap) > FOLLOW:
		return want
	return want + gap * smoothstep(1.0, 0.55, absf(gap) / FOLLOW) * 0.92
