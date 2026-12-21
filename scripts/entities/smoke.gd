class_name Smoke
extends RefCounted
## Nuages de fumigène (lot D) : tant qu'un nuage est là, on ne voit pas à travers.
## La police, les témoins et les gangs perdent de vue le joueur caché dedans ou derrière.
## Pas d'affichage ici : le jeu lit `clouds` pour dessiner les bouffées.

## [{pos: Vector2, radius: float, t: float (secondes restantes), max: float}]
var clouds: Array = []


func add(pos: Vector2, radius: float, seconds: float) -> void:
	clouds.append({"pos": pos, "radius": radius, "t": seconds, "max": seconds})


func update(delta: float) -> void:
	for c in clouds.duplicate():
		c.t -= delta
		if c.t <= 0.0:
			clouds.erase(c)


## Rayon actuel : le nuage gonfle en 1,5 s puis s'amincit pendant ses 3 dernières secondes.
static func radius_of(c: Dictionary) -> float:
	var age: float = c.max - c.t
	return float(c.radius) * minf(1.0, age / 1.5) * clampf(c.t / 3.0, 0.35, 1.0)


func inside(p: Vector2) -> bool:
	for c in clouds:
		if p.distance_to(c.pos) < radius_of(c):
			return true
	return false


## Le regard de a vers b traverse un nuage (ou l'un des deux est dedans).
func blocks(a: Vector2, b: Vector2) -> bool:
	for c in clouds:
		var r := radius_of(c)
		if r < 0.5:
			continue
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0001:
			t = clampf((c.pos - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (a + ab * t).distance_to(c.pos) < r:
			return true
	return false
