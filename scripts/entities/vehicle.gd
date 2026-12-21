class_name Vehicle
extends CharacterBody3D
## Véhicule : conduite arcade avec un peu d'inertie. Collisions par le moteur physique.

const LAYER := 4

const VEHICLES := preload("res://data/vehicles.gd")
## Réglages de la citadine (le modèle par défaut) ; chaque véhicule a les siens dans spec.
const SPEC: Dictionary = VEHICLES.STYLES.citadine

const MAX_HEALTH := 100.0
## En dessous, le moteur fume.
const SMOKE_AT := 45.0

var id: String
## Nom dans les phrases : « la Bulle », « la voiture ».
var label := "la voiture"
var color: Color
## "zone" (garée dans les données), "traffic" (conduite par un habitant), "extra" (volée puis laissée).
var kind := "zone"
## État : 100 = neuve, 0 = en panne (épave).
var health := MAX_HEALTH
## Apparence du conducteur (habitant) ; vide = personne au volant, ou le joueur.
var driver := {}
## Commandes calculées par la circulation pour ce tour.
var ai_controls := {}
var bubble_text := ""
var bubble_time := 0.0
## Dernier choc subi (force, m/s), lu puis remis à zéro par la circulation.
var last_hit := 0.0
## Cap en radians : 0 = est, PI/2 = sud.
var heading := 0.0
## Vitesse signée le long du cap (m/s).
var speed := 0.0
## Braquage lissé (-1…1), glisse au frein à main, force du dernier choc (pour la caméra).
var steer := 0.0
var slip := 0.0
var impact := 0.0
var occupied := false
## Deux-roues couché par terre (lâché hors d'une station, percuté ou touché) ; on le relève en montant dessus.
var fallen := false
## Voiture de police (gyrophare) ; siren : gyrophare allumé.
var police := false
var siren := false
var model: VehicleModel
## Modèle (data/vehicles.gd) et ses réglages.
var style := "citadine"
var spec: Dictionary = SPEC


func _init(def: Dictionary) -> void:
	id = def.id
	label = def.get("name", "la voiture")
	kind = def.get("kind", "zone")
	color = Color(def.color)
	heading = deg_to_rad(def.heading)
	name = "Vehicule_" + id
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	safe_margin = 0.02
	style = def.get("style", "citadine")
	if not VEHICLES.STYLES.has(style) or style == "":
		style = "citadine"
	spec = VEHICLES.spec(style)
	label = def.get("name", spec.label)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(spec.length, 1.2 if two_wheels else 1.5, spec.width)
	shape.shape = box
	shape.position.y = 0.75
	add_child(shape)
	position = Vector3(def.x, 0, def.y)
	rotation.y = -heading
	police = style == "police"
	model = VehicleModel.new(color, style)
	add_child(model)


var pos2: Vector2:
	get: return Vector2(position.x, position.z)

var forward: Vector2:
	get: return Vector2(cos(heading), sin(heading))

var wrecked: bool:
	get: return health <= 0.0

## Vélo ou trottinette.
var two_wheels: bool:
	get: return spec.get("two_wheels", false)


## « du vélo », « de la voiture » : pour « Descendre … ».
func of_label() -> String:
	if label.begins_with("le "):
		return "du " + label.substr(3)
	return "de " + label


## Choc de force strength (m/s de vitesse perdue contre l'obstacle).
func damage(strength: float) -> void:
	if strength <= 2.0 or wrecked:
		return
	health = maxf(0.0, health - (strength - 2.0) * 6.0)
	last_hit = maxf(last_hit, strength)
	if two_wheels and not occupied:
		fallen = true


## Touchée par une balle.
func shot(damage: float) -> void:
	if wrecked:
		return
	health = maxf(0.0, health - damage)
	last_hit = maxf(last_hit, 3.5)
	if two_wheels and not occupied:
		fallen = true


func say(text: String, seconds := 2.0) -> void:
	bubble_text = text
	bubble_time = seconds


func place(p: Vector2, h: float) -> void:
	position = Vector3(p.x, 0, p.y)
	heading = h
	rotation.y = -h
	speed = 0.0


## controls : {throttle: -1…1, steer: -1…1, handbrake: bool}, ou {} quand personne ne conduit.
func drive(delta: float, controls: Dictionary) -> void:
	if wrecked:
		controls = {}
	var driven := not controls.is_empty()
	# À l'arrêt, sans personne : rien à calculer (les voitures garées sont nombreuses).
	if not driven and speed == 0.0 and impact <= 0.0 and bubble_time <= 0.0:
		return
	var throttle: float = controls.get("throttle", 0.0)
	var steer_in: float = controls.get("steer", 0.0)
	var handbrake: bool = controls.get("handbrake", true) if driven else true

	if throttle > 0.05:
		if speed < -0.2:
			speed += spec.brake * throttle * delta
		else:
			speed += spec.accel * throttle * (1.0 - speed / spec.max_speed * 0.6) * delta
	elif throttle < -0.05:
		if speed > 0.2:
			speed += spec.brake * throttle * delta
		else:
			speed += spec.reverse_accel * throttle * delta
	else:
		var drag := 2.5 + absf(speed) * 0.08
		speed -= signf(speed) * minf(absf(speed), drag * delta)
	if handbrake:
		speed -= signf(speed) * minf(absf(speed), (9.0 if driven else 30.0) * delta)
	speed = clampf(speed, -spec.max_reverse, spec.max_speed)

	# On ne tourne qu'en roulant, un peu moins vite à grande vitesse.
	steer += (steer_in - steer) * minf(1.0, delta * 8.0)
	var grip: float = clampf(absf(speed) / 3.5, 0, 1) * (1.0 - absf(speed) / spec.max_speed * 0.35)
	var boost := 1.6 if handbrake and driven else 1.0
	heading = wrapf(heading + steer * spec.turn_rate * grip * signf(speed) * boost * delta, -PI, PI)
	var target_slip := steer * 0.35 if handbrake and driven and absf(speed) > 4 else 0.0
	slip += (target_slip - slip) * minf(1.0, delta * 6.0)
	rotation.y = -heading

	velocity = Vector3(forward.x, 0, forward.y) * speed
	move_and_slide()
	position.y = 0
	_bounce()
	impact = maxf(0.0, impact - delta * 3.0)
	if bubble_time > 0:
		bubble_time -= delta
		if bubble_time <= 0:
			bubble_text = ""


## Réponse au choc : on retire la vitesse qui rentre dans l'obstacle, avec un petit rebond.
func _bounce() -> void:
	var n := Vector2.ZERO
	var other: Vehicle = null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		n += Vector2(c.get_normal().x, c.get_normal().z)
		if c.get_collider() is Vehicle:
			other = c.get_collider()
	if n.length() < 0.01:
		return
	n = n.normalized()
	var v := forward * speed
	var vn := v.dot(n)
	if vn < 0:
		var strength := -vn
		var r := v - n * vn * 1.25
		speed = r.dot(forward) * 0.8
		if strength > 2:
			impact = minf(1.0, strength / 12.0)
		damage(strength)
		if other:
			other.damage(strength)


## Côté conducteur (gauche) : vecteur unitaire.
func left_side() -> Vector2:
	return Vector2(forward.y, -forward.x)


## Deux cercles (avant, arrière) pour les contacts avec les passants.
func contact_circles() -> Array[Vector2]:
	var h: float = spec.length / 2.0 - spec.width / 2.0 + 0.1
	return [pos2 + forward * h, pos2 - forward * h]
