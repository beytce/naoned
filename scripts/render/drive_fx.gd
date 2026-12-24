class_name DriveFx
extends RefCounted
## Ce qu'on voit et ressent au volant (étape 32) : fumée des pneus qui glissent, gerbes d'eau sous la
## pluie, terre et sable projetés, herbe arrachée, retombée d'un saut, vibrations de la manette.
## Lit la conduite (CarPhysics), n'y change rien.

const SMOKE := Color(0.95, 0.94, 0.93, 0.62)
const SPRAY := Color(0.86, 0.92, 0.96, 0.5)
## Ce que les roues projettent sur chaque sol meuble.
const DIRT := {"dirt": Color(0.72, 0.6, 0.45, 0.75), "sand": Color(0.93, 0.84, 0.64, 0.8), "field": Color(0.55, 0.43, 0.31, 0.8), "grass": Color(0.55, 0.62, 0.36, 0.75)}

## Roues à regarder : les quatre, ou une par essieu pour un deux-roues.
const FOUR := [0, 1, 2, 3]
const TWO := [0, 2]

var _t := 0.0
var _rumble_t := 0.0
var _spark_t := 0.0


## Position d'une roue (0 avant gauche, 1 avant droite, 2 arrière gauche, 3 arrière droite).
static func wheel_at(v: Vehicle, i: int) -> Vector2:
	var x: float = v.spec.length * 0.31
	var y: float = v.spec.width / 2.0 - 0.18 if not v.two_wheels else 0.0
	return v.pos2 + v.forward * (x if i < 2 else -x) + v.left_side() * (y if i % 2 == 0 else -y)


## Une image. Renvoie la force d'une retombée de saut (0 : rien), pour le son et la secousse.
func update(delta: float, v: Vehicle, effects: Effects, ground: Callable) -> float:
	if v == null or v.sim == null:
		return 0.0
	var sim := v.sim
	var speed := sim.vel.length()
	_t -= delta
	_spark_t -= delta
	if sim.scrape > 0.15 and _spark_t <= 0.0:
		_spark_t = 0.09
		effects.sparks(sim.scrape_at, ground.call(sim.scrape_at), 0.4 * sim.scrape)
	if _t <= 0.0 and sim.air < 0.05:
		_t = 0.045
		var loose: bool = DIRT.has(sim.surface)
		for i: int in (TWO if v.two_wheels else FOUR):
			var m := maxf(sim.marks[i], sim.marks[i + 1]) if v.two_wheels else sim.marks[i]
			var p := wheel_at(v, i)
			var back := -sim.vel * 0.12
			if loose:
				# Sol meuble : tout ce qui roule vite soulève de la terre, et bien plus en glissant.
				var k := maxf(m, smoothstep(5.0, 18.0, speed) * 0.45)
				if randf() < k * (1.0 if i > 1 else 0.35):
					effects.tyre_cloud(p, ground.call(p), DIRT[sim.surface], 0.35 + 0.5 * k, back)
			elif Vehicle.road_wet > 0.35:
				# Route mouillée : pas de fumée, des gerbes derrière les roues.
				var k := maxf(m * 0.8, smoothstep(6.0, 20.0, speed)) * Vehicle.road_wet
				if randf() < k * (0.8 if i > 1 else 0.3):
					effects.wheel_spray(p, ground.call(p), SPRAY, k, back + v.left_side() * (0.9 if i % 2 == 0 else -0.9) * k)
			elif m > 0.3 and randf() < (m - 0.15):
				effects.tyre_cloud(p, ground.call(p), Color(SMOKE, SMOKE.a * clampf(m, 0.4, 1.0)), 0.4 + 0.55 * m, back)
	# La manette raconte la route : ronronnement des pneus qui lâchent, cahots hors du bitume.
	_rumble_t -= delta
	if _rumble_t <= 0.0:
		_rumble_t = 0.12
		var slide := maxf(maxf(sim.marks[0], sim.marks[1]), maxf(sim.marks[2], sim.marks[3]))
		var rough := 0.0 if not DIRT.has(sim.surface) else smoothstep(3.0, 15.0, speed) * 0.35
		var weak := maxf(maxf(slide * 0.28, rough * 0.6), sim.scrape * 0.5)
		if weak > 0.08 and sim.air < 0.05:
			Controls.rumble(weak, rough * 0.4, 0.14)
	var land := sim.landed
	sim.landed = 0.0
	if land > (1.2 if not v.two_wheels else 2.4):
		for i: int in (TWO if v.two_wheels else FOUR):
			var p := wheel_at(v, i)
			effects.tyre_cloud(p, ground.call(p), DIRT.get(sim.surface, Color(0.88, 0.85, 0.8, 0.7)), 0.6, Vector2.ZERO)
		Controls.rumble(clampf(land * 0.12, 0.2, 0.7), clampf(land * 0.16, 0.2, 1.0), 0.18)
		return land
	return 0.0
