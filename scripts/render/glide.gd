class_name Glide
extends RefCounted
## Mouvement à l'écran, lissé (étape 34). Le jeu calcule 60 tours par seconde, l'écran dessine à son rythme
## (60, 100, 120 images) : sans rien faire, un corps avance par saccades. Ici on retient ses deux dernières
## positions calculées et on dessine l'entre-deux. Affichage seulement : la logique garde ses positions.

## Au-delà (m par tour), ce n'est pas un déplacement : on l'a posé ailleurs, il y apparaît d'un coup.
const JUMP := 2.0

## Numéro du tour de jeu, et part du tour suivant déjà écoulée à l'image dessinée (0 à 1).
static var tick := 0
static var part := 1.0

## Là où on le dessine.
var pos := Vector2.ZERO
var yaw := 0.0
var _from := Vector2.ZERO
var _to := Vector2.INF
var _yaw_from := 0.0
var _yaw_to := 0.0
var _at := 0
var _span := 1.0


## À la fin de chaque tour : p, cap, et le nombre de tours que ce pas couvre (les passants lointains ne
## bougent qu'un tour sur trois).
func step(p: Vector2, heading: float, span := 1) -> void:
	if p == _to and heading == _yaw_to:
		return
	if p.distance_squared_to(_to) > JUMP * JUMP * span * span:
		snap(p, heading)
		return
	var k := minf(1.0, float(tick - _at) / _span)
	_from = _from.lerp(_to, k)
	_yaw_from = lerp_angle(_yaw_from, _yaw_to, k)
	_to = p
	_yaw_to = heading
	_at = tick
	_span = span


func snap(p: Vector2, heading: float) -> void:
	_from = p
	_to = p
	pos = p
	_yaw_from = heading
	_yaw_to = heading
	yaw = heading
	_at = tick


## À chaque image.
func show() -> void:
	if not _to.is_finite():
		# Arrivé depuis le dernier tour : on ne sait pas encore où il est.
		return
	var k := minf(1.0, (float(tick - _at) + part) / _span)
	pos = _from.lerp(_to, k)
	yaw = lerp_angle(_yaw_from, _yaw_to, k)
