class_name Flight
extends RefCounted
## Corps projeté (passant renversé, joueur éjecté de son vélo, souffle d'une explosion) : il vole,
## tourne sur lui-même, retombe, rebondit une fois et roule. Le corps (Npc ou Player) porte
## air (hauteur, m), vy (vitesse verticale), spin (vitesse de rotation) et tumble (angle).

const GRAVITY := 22.0


## Lance le corps à la vitesse vel (au sol), up vers le haut (m/s).
static func launch(b: Object, vel: Vector2, up: float, spin: float) -> void:
	b.vel2 = vel
	b.vy = maxf(b.vy, up)
	b.spin = spin
	b.air = maxf(b.air, 0.02)


## Un pas de vol. Renvoie vrai tant que le corps est en l'air (il glisse ensuite au sol).
static func step(b: Object, delta: float) -> bool:
	if b.air <= 0.0 and b.vy <= 0.0:
		# Au sol : la rotation revient au tour complet le plus proche (le corps finit à plat).
		var whole := roundf(b.tumble / TAU) * TAU
		b.tumble = move_toward(b.tumble, whole, delta * 9.0)
		if is_equal_approx(b.tumble, whole):
			# (Un tour complet, c'est zéro : sinon il passerait pour toujours en train de rouler, et resterait couché.)
			b.tumble = 0.0
		return false
	b.vy -= GRAVITY * delta
	b.air += b.vy * delta
	b.tumble += b.spin * delta
	if b.air <= 0.0:
		b.air = 0.0
		if b.vy < -4.0:
			# Rebond : il retombe, moins haut, et roule.
			b.vy = -b.vy * 0.3
			b.vel2 *= 0.6
			b.spin *= 0.5
		else:
			b.vy = 0.0
			b.spin = 0.0
	return true
