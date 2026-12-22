class_name Npc
extends CharacterBody3D
## Un passant : il marche sur les trottoirs et réagit à ce que fait le joueur.

const LAYER := 8
const RADIUS := 0.32

const RULES := preload("res://data/rules.gd")

## SEEK : va vers un banc ; SIT : assis ; CHAT : discute avec un autre passant ;
## SHOP : client d'une boutique (mené par ShopLife) ; WORK : docker au travail (mené par PortLife).
enum State { WALK, IDLE, STARTLED, FLEE, KNOCKED, TALK, FIXED, FIGHT, DEAD, CHASE, SEEK, SIT, CHAT, SHOP, WORK }

const SKINS := ["#f1d3bb", "#e6bb98", "#cf9a73", "#a8704d", "#7a4b31", "#ecc9aa"]
const SHIRTS := ["#e9e6e0", "#2f3a52", "#8a9aa8", "#a83f3f", "#5f6e4a", "#c9b89a", "#3a3a3d", "#6f88a8",
	"#f2efe8", "#b8784f", "#4f6f6a", "#d0a94f", "#7d4f5f", "#9a9a96"]
const PANTS := ["#3a4a6a", "#2e3038", "#55585e", "#8a7558", "#45526a", "#5a4e44", "#c4b597", "#263248", "#6b6f74"]
const HAIRS := ["#4a3326", "#241e1c", "#8a6440", "#cfb27a", "#6e3a28", "#b8b4b0", "#3a2a22", "#dedbd6", "#a5532e"]
const STYLES := ["short", "bun", "cap", "beret", "long", "short", "long", "sunhat", "beanie"]
## Tenues : t-shirt, robe, manteau long, sweat à capuche, costume.
const OUTFITS := ["tee", "tee", "tee", "dress", "coat", "hoodie", "suit"]
const COATS := ["#a9845a", "#4f5d6e", "#2e2f35", "#8b8f94", "#7a4a3a", "#55624a"]
const BAGS := ["#8a6440", "#6e3a2e", "#2e2f35", "#d8d2c6", "#4f5d6e"]
const SHOES := ["#2e2f35", "#e6e3dc", "#5a3a28", "#3a3a3d", "#8a8780"]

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
## Passant lointain : mis à jour un tour sur trois (voir NpcManager), il rattrape son retard d'un coup.
var lag := 0.0
var catch_up := 1.0
var skipped := 0


func _init(seed_value: int, p: Vector2, target_id: String, who := "Passant", fixed_look := {}) -> void:
	rng.seed = seed_value * 7919 + 13
	_id = seed_value
	person_name = who
	name = "Passant_%d" % seed_value
	target = target_id
	walk_speed = 1.2 + rng.randf() * 0.45
	look = fixed_look if not fixed_look.is_empty() else random_look(rng)
	if fixed_look.is_empty() and rng.randf() < 0.18:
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
	var pick := func(list: Array): return list[r.randi() % list.size()]
	var look := {
		"skin": pick.call(SKINS), "shirt": pick.call(SHIRTS), "pants": pick.call(PANTS), "hair": pick.call(HAIRS),
		"hair_style": pick.call(STYLES), "scale": 0.9 + r.randf() * 0.2, "outfit": pick.call(OUTFITS),
		"build": 0.9 + r.randf() * 0.25, "shoes": pick.call(SHOES),
	}
	if look.outfit == "suit":
		look.shirt = pick.call(["#2e2f35", "#2f3a52", "#55585e", "#4a4a50"])
		look.pants = look.shirt
		look.tie = pick.call(["#8a2f3a", "#2f4060", "#6e6a5a", "#a8843f"])
	if look.outfit == "coat" or look.hair_style == "beanie":
		look.coat = pick.call(COATS)
	if r.randf() < 0.22:
		look.glasses = true
	var extra := r.randf()
	if extra < 0.25:
		look.bag = pick.call(BAGS)
	elif extra < 0.37:
		look.backpack = pick.call(BAGS)
	return look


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
	velocity = Vector3(vel2.x, 0, vel2.y) * catch_up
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
		_ground_y = world.relief_at(pos2) + (ZoneWorld.CURB if _sidewalk else 0.0)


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
