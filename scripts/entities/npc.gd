class_name Npc
extends CharacterBody3D
## Un passant : il marche sur les trottoirs et réagit à ce que fait le joueur.

const LAYER := 8
const RADIUS := 0.32

const RULES := preload("res://data/rules.gd")

## SEEK : va vers un banc ; SIT : assis ; CHAT : discute avec un autre passant ;
## SHOP : client d'une boutique (mené par ShopLife) ; WORK : docker au travail (mené par PortLife) ;
## BUS : attend, prend ou quitte le bus (mené par BusLine).
enum State { WALK, IDLE, STARTLED, FLEE, KNOCKED, TALK, FIXED, FIGHT, DEAD, CHASE, SEEK, SIT, CHAT, SHOP, WORK, BUS }

const LOOKS := preload("res://data/looks.gd")

var state := State.WALK
var timer := 0.0
## Chemin : point visé et point d'où l'on vient.
var target := ""
var prev := ""
var walk_speed := 1.4
var facing := 0.0
var vel2 := Vector2.ZERO
## Quelqu'un à qui il se tourne pour parler (INF : personne).
var turn_to := Vector2.INF
var bubble_text := ""
var bubble_time := 0.0
var bump_count := 0
var bump_cooldown := 0.0
var say_cooldown := 0.0
var threat := Vector2.ZERO
## 0 = debout, 1 = à terre (animation de chute).
var fall := 0.0
## Son corps qui tombe (Ragdoll), et ce qui l'a frappé en dernier (data/falls.gd).
var doll: Ragdoll
var struck := ""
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
## Passant lointain : mis à jour un tour sur trois (voir NpcManager), il rattrape son retard d'un coup.
var lag := 0.0
var catch_up := 1.0
var skipped := 0
## Sa position à l'écran (étape 34), et s'il y est : hors champ, on ne l'anime pas.
var glide := Glide.new()
var seen := true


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
	collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | LAYER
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


## Assembler une figurine neuve prend plus d'une image : les CAST premières sont toutes différentes (elles
## naissent au chargement), les suivantes reprennent l'une d'elles, déjà prête.
const CAST := 160
static var _cast: Array[Dictionary] = []
static var _cue := 0


## Apparence tirée au hasard (passants, conducteurs).
static func random_look(r: RandomNumberGenerator) -> Dictionary:
	if _cast.size() >= CAST:
		# Chacun son tour : pas deux fois la même figurine avant d'avoir vu toutes les autres.
		_cue += 1
		return _cast[_cue % _cast.size()].duplicate(true)
	var l := LOOKS.random(r)
	if _cast.size() % 12 == 4 and _cast.size() / 12 < LOOKS.WALKERS.size():
		l = LOOKS.WALKERS[_cast.size() / 12]
	_cast.append(l)
	return l.duplicate(true)


## Écart à l'écran quand il est collé au joueur (affichage : voir _elbow_room dans game.gd).
var nudge := Vector2.ZERO
## Banc (affichage) : ce qu'il lui reste de chemin (x, y) et de tour (z) quand il vient de s'asseoir ou de se lever,
## et où il en est (1 : arrivé).
var slip := Vector3.ZERO
var slip_t := 1.0
## Son vrai déplacement (m/s, lissé) : ses jambes suivent ce qu'il parcourt, pas ce qu'il voudrait parcourir.
var pace := 0.0
var _was2 := Vector2.INF
## Temps passé à pousser contre quelque chose sans avancer, et temps où il se faufile (s).
var stuck_t := 0.0
var squeeze := 0.0

var pos2: Vector2:
	get: return Vector2(position.x, position.z)
	set(v): position = Vector3(v.x, 0, v.y)


## Vitesse à montrer : coincé contre quelqu'un ou contre un mur, il ne court pas sur place.
func shown_speed(delta: float) -> float:
	var went := pos2.distance_to(_was2) / maxf(delta, 0.001) if _was2 != Vector2.INF else 0.0
	_was2 = pos2
	var asked := vel2.length()
	if went > 16.0:
		# Posé ailleurs d'un coup.
		went = asked
	pace = lerpf(pace, went, 1.0 - exp(-18.0 * delta))
	return minf(pace, asked * 1.15)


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
	if seen and state in [State.TALK, State.FIXED, State.SHOP, State.CHAT]:
		# Une réplique, un geste.
		model.gestures().say(_id + int(seconds * 10.0))


func busy() -> bool:
	return state in [State.FLEE, State.KNOCKED, State.FIGHT, State.DEAD, State.CHASE]


var alive: bool:
	get: return state != State.DEAD


## Avance en glissant contre les obstacles. Renvoie la normale du choc (ZERO si rien).
func step_move(delta: float) -> Vector2:
	velocity = Vector3(vel2.x, 0, vel2.y) * catch_up
	if not seen and state == State.WALK:
		# Hors de l'écran, il suit son chemin (toujours libre) sans chercher les obstacles.
		position += velocity * get_physics_process_delta_time()
		return Vector2.ZERO
	move_and_slide()
	position.y = 0
	var n := Vector2.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_normal()
		n += Vector2(c.x, c.z)
	return n


# Réponses gardées tant qu'il ne bouge pas : le sol sous ses pieds, le passage piéton de son trajet.
var _ground_pos := Vector2.INF
var _ground_y := 0.0
var _sidewalk := false
## Marin à bord : hauteur du pont (NAN : à terre).
var deck_y := NAN
var _link := ["", "", -1]


func _look_down(world: ZoneWorld) -> void:
	if _ground_pos.distance_squared_to(pos2) > 0.0009:
		_ground_pos = pos2
		_sidewalk = world.is_sidewalk(pos2)
		_ground_y = world.relief_at(pos2) + (ZoneWorld.CURB if _sidewalk else 0.0) + world.sill_at(pos2)


## Hauteur du sol sous ses pieds.
func ground(world: ZoneWorld) -> float:
	if not is_nan(deck_y):
		return deck_y
	_look_down(world)
	return _ground_y


func on_sidewalk(world: ZoneWorld) -> bool:
	_look_down(world)
	return _sidewalk


## Passage piéton entre le point d'où il vient et celui où il va, ou -1.
func crossing(world: ZoneWorld) -> int:
	if _link[0] != prev or _link[1] != target:
		_link = [prev, target, world.crossing_between(prev, target)]
	return _link[2]
