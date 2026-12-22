class_name Boat
extends Vehicle
## Petit bateau que l'on pilote (étape 22) : vedette, chalutier, remorqueur, vedette des douanes. Même place
## dans le jeu qu'une voiture (on monte, on descend), mais il glisse sur l'eau, vire large et peut couler.

## Limites de la baie (m) : au-delà, on fait demi-tour.
const BAY := Rect2(-330, 6, 1370, 474)
const SINK_TIME := 6.0

## Où il était amarré (il y revient quand personne ne regarde).
var base := Vector2.ZERO
var base_heading := 0.0
## Dérive (m/s), inclinaison, temps depuis qu'il coule (-1 : à flot).
var drift := Vector2.ZERO
var sinking := -1.0
var world: ZoneWorld
var harbor: Harbor


func _init(def: Dictionary) -> void:
	super(def)
	base = Vector2(def.x, def.y)
	base_heading = heading
	collision_mask = 1 | ZoneWorld.WATER_LAYER | LAYER


static func is_boat(style_name: String) -> bool:
	return VEHICLES.STYLES.get(style_name, {}).get("boat", false)


var sunk: bool:
	get: return sinking >= SINK_TIME


func open_door(_i: int, _close_after := false) -> void:
	pass


func damage(strength: float, _at := Vector2.INF) -> void:
	if strength <= 2.5 or sinking >= 0.0:
		return
	health = maxf(0.0, health - (strength - 2.5) * (3.0 if spec.length > 12.0 else 5.0))
	last_hit = maxf(last_hit, strength)
	_check_hull()


func shot(amount: float, _at := Vector2.INF, by_player := false) -> void:
	if by_player:
		blame = 30.0
	health = maxf(0.0, health - amount * 0.6)
	_check_hull()


func blast(_from: Vector2, force: float) -> void:
	health = maxf(0.0, health - force * 90.0)
	impact = 1.0
	_check_hull()


func push_roll(_side: float, _k: float) -> void:
	pass


func shove(dv: Vector2, _at: Vector2) -> void:
	drift += dv


func _check_hull() -> void:
	if health <= 0.0 and sinking < 0.0:
		sinking = 0.0


## L'eau porte-t-elle le bateau ici ? (trois points le long de la coque)
func _afloat(p: Vector2) -> bool:
	if world == null:
		return true
	var h: float = spec.length / 2.0 - 0.6
	for k: float in [-h, 0.0, h]:
		if not world.is_sea(p + forward * k):
			return false
	return true


func drive(delta: float, controls: Dictionary) -> void:
	if sinking >= 0.0:
		sinking += delta
		controls = {}
	blame = maxf(0.0, blame - delta)
	impact = maxf(0.0, impact - delta * 3.0)
	if bubble_time > 0.0:
		bubble_time -= delta
		if bubble_time <= 0.0:
			bubble_text = ""
	var free := harbor.push_out(pos2, spec.width / 2.0 + 0.6) if harbor and rect_near() else Vector2.ZERO
	if controls.is_empty() and speed == 0.0 and drift == Vector2.ZERO and free == Vector2.ZERO:
		return
	var throttle: float = controls.get("throttle", 0.0)
	var steer_in: float = controls.get("steer", 0.0)
	var before := speed
	var k := 0.5 + 0.5 * clampf(health / 40.0, 0.0, 1.0)
	if throttle > 0.05:
		speed += spec.accel * throttle * maxf(0.0, 1.0 - speed / (spec.max_speed * k)) * delta * (2.0 if speed < 0.0 else 1.0)
	elif throttle < -0.05:
		speed += (spec.brake if speed > 0.0 else spec.reverse_accel) * throttle * delta
		speed = maxf(speed, -spec.max_reverse)
	# L'eau freine : fort quand on va vite, doucement à la fin (il continue sur son erre).
	speed -= speed * (0.16 + absf(speed) * 0.012 + (0.9 if controls.get("handbrake", false) else 0.0)) * delta
	if absf(speed) < 0.06 and absf(throttle) < 0.05:
		speed = 0.0
	steer += (steer_in - steer) * minf(1.0, delta * 3.5)
	# Le safran ne mord que si l'eau file (ou si l'hélice pousse).
	var bite: float = clampf(absf(speed) / 4.0 + absf(throttle) * 0.3, 0.0, 1.0) * (1.0 - absf(speed) / spec.max_speed * 0.3)
	heading = wrapf(heading + steer * spec.turn_rate * bite * (signf(speed) if absf(speed) > 0.4 else 1.0) * delta, -PI, PI)
	heading = wrapf(heading + float(controls.get("pivot", 0.0)) * 0.9 * (1.0 - smoothstep(2.0, 6.0, absf(speed))) * delta, -PI, PI)
	rotation.y = -heading
	# Il dérape sur l'eau : le mouvement rattrape l'étrave avec du retard.
	drift = drift.lerp(forward * speed, minf(1.0, delta * float(spec.get("keel", 1.6))))
	if controls.is_empty() and drift.length() < 0.05 and speed == 0.0:
		drift = Vector2.ZERO
	var from := position
	velocity = Vector3(drift.x, 0, drift.y)
	move_and_slide()
	position.y = 0.0
	var hit := Vector2.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		hit += Vector2(c.get_normal().x, c.get_normal().z)
		if c.get_collider() is Vehicle:
			(c.get_collider() as Vehicle).damage(drift.length() * 0.6, pos2)
	if free != Vector2.ZERO:
		# Contre la coque d'un navire.
		position += Vector3(free.x, 0, free.y)
		hit += free.normalized()
	if not _afloat(pos2) and _afloat(Vector2(from.x, from.z)):
		position = from
		hit -= drift.normalized()
	if hit.length() > 0.05:
		var n := hit.normalized()
		var into := -drift.dot(n)
		if into > 0.0:
			drift += n * into * 1.3
			speed = drift.dot(forward) * 0.7
			impact = maxf(impact, minf(1.0, into / 12.0))
			damage(into)
	var inside := pos2.clamp(BAY.position, BAY.end)
	if inside != pos2:
		position = Vector3(inside.x, 0, inside.y)
		speed *= 0.9
	if delta > 0.0:
		accel = lerpf(accel, (speed - before) / delta, minf(1.0, delta * 5.0))
	lateral = steer * speed


func rect_near() -> bool:
	return pos2.x > 480.0


func at_bay_edge() -> bool:
	return not BAY.grow(-3.0).has_point(pos2)


## Retour au mouillage, réparé.
func moor() -> void:
	place(base, base_heading)
	drift = Vector2.ZERO
	health = MAX_HEALTH
	sinking = -1.0
	driver = {}
	ai_controls = {}
	cargo.clear()
