class_name Npc
extends CharacterBody3D
## Un passant : il marche sur les trottoirs et réagit à ce que fait le joueur.

const LAYER := 8
const RADIUS := 0.32

const RULES := preload("res://data/rules.gd")

## SEEK : va vers un banc ; SIT : assis ; CHAT : discute avec un autre passant ;
## SHOP : client d'une boutique (mené par ShopLife) ; BUS : attend, prend ou quitte le bus (mené par BusLine).
enum State { WALK, IDLE, STARTLED, FLEE, KNOCKED, TALK, FIXED, FIGHT, DEAD, CHASE, SEEK, SIT, CHAT, SHOP, BUS }

const LOOKS := preload("res://data/looks.gd")

var state := State.WALK
var timer := 0.0
## Chemin : point visé et point d'où l'on vient.
var target := ""
var prev := ""
var walk_speed := 1.4
var facing := 0.0
var vel2 := Vector2.ZERO
var bubble_text := ""
var bubble_time := 0.0
var bump_count := 0
var bump_cooldown := 0.0
var say_cooldown := 0.0
var threat := Vector2.ZERO
## 0 = debout, 1 = à terre (animation de chute).
var fall := 0.0
## Bousculé : il titube (secondes restantes).
var stagger := 0.0
## Projeté (voir Flight) : hauteur, vitesse verticale, rotation.
var air := 0.0
var vy := 0.0
var spin := 0.0
var tumble := 0.0
var person_name := "Passant"
var health := RULES.NPC_HEALTH
## Rend les coups au lieu de fuir.
var brave := false
## S'en est pris au joueur (ou l'inverse) : se défend ou fuit en le voyant.
var provoked := false
## Ajouté en cours de partie (conducteur descendu) : disparaît une fois loin du joueur.
var extra := false
## Agent de police (CHASE : en poursuite, piloté par la police et non par les passants).
var police := false
var punch_cooldown := 0.0
## Temps passé à terre une fois mort (la figurine s'efface ensuite).
var dead_time := 0.0
var _id := 0
var look := {}
var rng := RandomNumberGenerator.new()
var model: CharacterModel
## Banc visé ou occupé (index dans NpcManager.seats, -1 = aucun) ; partenaire de discussion.
var seat := -1
var chat_with: Npc


func _init(seed_value: int, p: Vector2, target_id: String, who := "Passant", fixed_look := {}) -> void:
	rng.seed = seed_value * 7919 + 13
	_id = seed_value
	person_name = who
	name = "Passant_%d" % seed_value
	target = target_id
	walk_speed = 1.2 + rng.randf() * 0.45
	look = fixed_look if not fixed_look.is_empty() else random_look(rng)
	if LOOKS.NAMED.has(who):
		look = LOOKS.NAMED[who].duplicate(true)
	elif fixed_look.is_empty() and rng.randf() < 0.18:
		# Le nez sur son téléphone : marche plus lentement.
		look.phone = true
		walk_speed *= 0.75
	brave = rng.randf() < RULES.BRAVE_SHARE
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = LAYER
	collision_mask = 1 | Vehicle.LAYER | LAYER
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.5
	shape.shape = cap
	shape.position.y = 0.75
	add_child(shape)
	position = Vector3(p.x, 0, p.y)
	model = CharacterModel.new(look)
	add_child(model)


## Apparence tirée au hasard (passants, conducteurs).
static func random_look(r: RandomNumberGenerator) -> Dictionary:
	return LOOKS.random(r)


## Temps passé à pousser contre quelque chose sans avancer, et temps où il se faufile (s).
var stuck_t := 0.0
var squeeze := 0.0

var pos2: Vector2:
	get: return Vector2(position.x, position.z)
	set(v): position = Vector3(v.x, 0, v.y)


func id_number() -> int:
	return _id


func pick_line(lines: Array) -> String:
	return lines[rng.randi() % lines.size()]


func say(text: String, seconds := 2.2, force := false) -> void:
	if not force and say_cooldown > 0:
		return
	bubble_text = text
	bubble_time = seconds
	say_cooldown = 1.2


func busy() -> bool:
	return state in [State.FLEE, State.KNOCKED, State.FIGHT, State.DEAD, State.CHASE]


var alive: bool:
	get: return state != State.DEAD


## Avance en glissant contre les obstacles. Renvoie la normale du choc (ZERO si rien).
func step_move(delta: float) -> Vector2:
	velocity = Vector3(vel2.x, 0, vel2.y)
	move_and_slide()
	position.y = 0
	var n := Vector2.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_normal()
		n += Vector2(c.x, c.z)
	return n
