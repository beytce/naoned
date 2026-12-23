class_name Gait
extends RefCounted
## Démarche du joueur (étape 35, deuxième retouche) : à quelle allure il va, comment il part, tourne et
## s'arrête, et combien son corps bouge en marchant. Tout est réuni ici pour se régler d'un seul endroit.
## Mesuré image par image sur les vidéos du porteur : trois hauteurs de personnage par seconde, cinq pas par
## seconde, le corps qui se dandine d'une jambe sur l'autre (3 % de sa hauteur) et rebondit à chaque pas (3 %).

## Les trois réglages (1 = le jeu). La page d'essai de la démarche les change ; le jeu n'y touche pas.
static var pace := 1.0        # allure
static var snap := 1.0        # vivacité : départ, arrêt, virages
static var life := 1.0        # souplesse : rebond, dandinement, bras

## Départ et arrêt en douceur mais vite faits : part de l'écart comblée chaque seconde (1/s).
const GO := 21.0
const STOP := 24.0
const AIR := 8.0
## Fin de l'élan : sans ce petit coup de pouce (m/s²), l'arrivée à la vitesse voulue traînerait.
const TAIL := 7.0
## Virage : il s'arrondit au lieu de sauter d'une direction à l'autre (1/s), 34° par tour de jeu au plus.
const TURN := 24.0
const TURN_MOST := 36.0


## Vitesse au tour suivant, en route vers target.
static func velocity(now: Vector2, target: Vector2, in_air: bool, delta: float) -> Vector2:
	var rate := AIR if in_air else (GO if target.length() > 0.1 else STOP)
	return now.lerp(target, 1.0 - exp(-rate * snap * delta)).move_toward(target, TAIL * delta)


## Cap au tour suivant, en route vers want (radians). slow : dans l'eau, on tourne moins vite.
static func heading(now: float, want: float, slow: float, delta: float) -> float:
	var off := angle_difference(now, want)
	var most := TURN_MOST * slow * snap * delta
	return wrapf(now + clampf(off * (1.0 - exp(-TURN * slow * snap * delta)), -most, most), -PI, PI)
