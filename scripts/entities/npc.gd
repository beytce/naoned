class_name Npc
extends CharacterBody3D
## Un passant : il marche sur les trottoirs et réagit à ce que fait le joueur.

const LAYER := 8
const RADIUS := 0.32

const RULES := preload("res://data/rules.gd")

## SEEK : va vers un banc ; SIT : assis ; CHAT : discute avec un autre passant.
enum State { WALK, IDLE, STARTLED, FLEE, KNOCKED, TALK, FIXED, FIGHT, DEAD, CHASE, SEEK, SIT, CHAT }

const SKINS := ["#ffe0c7", "#f6c8a4", "#e0a77e", "#b97c55", "#8a5638", "#ffd9b8"]
const SHIRTS := ["#ff9fb2", "#8fd6c9", "#b9a4f0", "#ffd27a", "#9fc8ff", "#ffb38a", "#c6e88f", "#f7a6e0",
	"#fffaf3", "#f26d6d", "#5fb3a8", "#e9c46a", "#7d8fd6", "#3d3550"]
const PANTS := ["#5b6b9a", "#7a6c8f", "#4f8a8b", "#a07a5a", "#6e7f99", "#8d6a9f", "#3b3550", "#d9c7a3", "#2f4f6f"]
const HAIRS := ["#4a3326", "#2d2430", "#c98b4a", "#f2d38a", "#8a4b3a", "#d7d0e0", "#5a3d66", "#f0f0f0", "#e0703a"]
const STYLES := ["short", "bun", "cap", "beret", "long", "short", "long", "sunhat", "beanie"]
## Tenues : t-shirt, robe, manteau long, sweat à capuche, costume.
const OUTFITS := ["tee", "tee", "tee", "dress", "coat", "hoodie", "suit"]
const COATS := ["#c79a6b", "#6e7f99", "#3d3550", "#a8b6c9", "#b5654f", "#7a9a6e"]
const BAGS := ["#c79a6b", "#e9897d", "#3d3550", "#fffaf3", "#8fd6c9"]
const SHOES := ["#4a4458", "#fffaf3", "#8a4b3a", "#3d3550", "#f26d6d"]

var state := State.WALK
var timer := 0.0
## Chemin : point visé et point d'où l'on vient.
var target := ""
var prev := ""
var walk_speed := 1.2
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
	walk_speed = 1.1 + rng.randf() * 0.5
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
		look.shirt = pick.call(["#3d3550", "#5b6b9a", "#a8b6c9", "#7a6c8f"])
		look.pants = look.shirt
		look.tie = pick.call(["#e9897d", "#ffd27a", "#8fd6c9", "#fffaf3"])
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
	velocity = Vector3(vel2.x, 0, vel2.y)
	move_and_slide()
	position.y = 0
	var n := Vector2.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_normal()
		n += Vector2(c.x, c.z)
	return n
