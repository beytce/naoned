class_name Player
extends CharacterBody3D
## Le joueur à pied. Quand il conduit, c'est le véhicule qui bouge et le joueur suit.

const RULES := preload("res://data/rules.gd")
const CLOTHES := preload("res://data/clothes.gd")
const WEAPON_ORDER: Array = preload("res://data/weapons.gd").ORDER

const LAYER := 2
const RADIUS := 0.35
const WALK := 2.4
const RUN := 6.8

## Blouson turquoise sur marinière, jean retroussé, baskets rouges ; un visage d'adulte (barbe de trois jours).
const LOOK := {
	"skin": "#e9b48b", "shirt": "#5ec4b6", "pants": "#4668a6", "hair": "#63402a",
	"hair_style": "short", "hair_base": "short", "scale": 1.0,
	"outfit": "jacket", "coat": "#2fae9f", "under": "#f3ead8", "under_pattern": "stripe", "shoes": "#d2473a", "legs": "cuff",
	"head": "h", "eyes": "grown", "iris": "#5f7f94", "brows": "grown", "mouth": "smirk", "beard": "stubble",
}
## Quelques affaires pour commencer : tee-shirt blanc, sweat gris, pantalon noir, bermuda beige,
## baskets blanches, casquette marine.
const STARTER := [["top", 0, 0], ["top", 1, 2], ["pants", 0, 1], ["pants", 3, 3], ["shoes", 0, 1], ["hat", 1, 3]]
## Apparence actuelle (le magasin de vêtements la change ; sauvegardée).
var look: Dictionary = LOOK.duplicate(true)

## Direction du regard, radians (0 = est).
var facing := 0.0
var vehicle: Vehicle = null:
	set(v):
		vehicle = v
		if v == null:
			riding = false
## Passager du bus (étape 22) : il est dans le véhicule mais ne le conduit pas.
var riding := false
## Le véhicule qu'il conduit (null à pied ou en passager).
var driven: Vehicle:
	get: return null if riding else vehicle
var model: CharacterModel
var vel2 := Vector2.ZERO

var health := RULES.PLAYER_HEALTH
var money := RULES.START_MONEY
## Armes possédées (identifiants) et munitions par arme à feu.
var weapons: Array = ["fists"]
var ammo := {}
var weapon := "fists"
var attack_cooldown := 0.0
## Temps depuis le dernier coup reçu (pour la santé qui remonte).
var since_hurt := 99.0
## K.-O. : temps écoulé depuis la chute (le joueur se réveille au dispensaire).
var down_time := -1.0
## Paralysé par un taser (secondes restantes).
var stun_time := 0.0
## Ce qui a mis le joueur à terre : "taser", ou "fall" (renversé, éjecté, soufflé).
var stunned_by := "taser"
## Projeté (voir Flight) : hauteur, vitesse verticale, rotation.
var air := 0.0
var vy := 0.0
var spin := 0.0
var tumble := 0.0

## Butin des casses (étape 17), en euros de valeur : il se revend au receleur.
## jewels : bijoux ; cash : billets marqués du coffre ; gold : lingots (gold_piles : piles portées).
var loot := {"jewels": 0, "cash": 0, "gold": 0}
var gold_piles := 0
## Outils achetés au receleur (pied-de-biche, perceuse, grand sac).
var tools: Array = []
## Masque sur le visage (il faut en avoir un : look.mask).
var mask_on := false
## Vêtements possédés : [rayon, modèle, couleur] ; on en change quand on veut (étape 23).
var wardrobe: Array = STARTER.duplicate(true)

## Lot D. Roulade : temps restant et direction (les balles passent à côté pendant la roulade).
const ROLL_TIME := 0.5
const ROLL_SPEED := 7.5
const ROLL_COOLDOWN := 0.35
var roll_time := 0.0
var roll_dir := Vector2.RIGHT
var _roll_wait := 0.0
## À couvert : accroupi contre un mur ou une voiture (cover_dir : direction de l'abri).
var cover := false
var cover_dir := Vector2.ZERO
## Coups enchaînés : nombre de coups portés de suite, et temps depuis le dernier.
var combo := 0
var combo_t := 99.0

var alive: bool:
	get: return down_time < 0


## Lance une roulade dans la direction voulue (ou devant soi). Renvoie faux si impossible.
func start_roll(dir: Vector2) -> bool:
	if roll_time > 0.0 or _roll_wait > 0.0 or vehicle or not alive or stun_time > 0.0 or air > 0.0:
		return false
	roll_dir = dir.normalized() if dir.length() > 0.2 else Vector2.from_angle(facing)
	facing = roll_dir.angle()
	roll_time = ROLL_TIME
	cover = false
	return true


## Part d'une balle qui touche vraiment, selon d'où elle vient (1 = toutes, 0 = aucune) :
## en pleine roulade, rien ; à couvert, l'abri arrête presque tout ce qui vient de son côté.
func exposure(from: Vector2) -> float:
	if roll_time > 0.0:
		return 0.0
	if cover and cover_dir != Vector2.ZERO:
		var to := (from - pos2).normalized()
		if to.dot(cover_dir) > 0.25:
			return 0.15
	return 1.0


## Un coup vient de porter (corps à corps) : renvoie vrai si c'est le coup fort du combo.
func combo_hit() -> bool:
	combo = combo + 1 if combo_t < Combat.COMBO_GAP else 1
	combo_t = 0.0
	if combo >= Combat.COMBO_HITS:
		combo = 0
		return true
	return false


func owns(id: String) -> bool:
	return weapons.has(id)


## Ajoute une arme (et ses munitions de départ).
func give_weapon(id: String, start_ammo := 0) -> void:
	if not owns(id):
		weapons.append(id)
		weapons.sort_custom(func(a, b): return WEAPON_ORDER.find(a) < WEAPON_ORDER.find(b))
	if start_ammo > 0:
		ammo[id] = int(ammo.get(id, 0)) + start_ammo


## Arme suivante (step = 1) ou précédente (step = -1) parmi celles possédées.
## Arrêté : armes et munitions confisquées (on garde ses poings).
func confiscate() -> void:
	weapons = ["fists"]
	ammo = {}
	weapon = "fists"


func loot_total() -> int:
	return int(loot.jewels) + int(loot.cash) + int(loot.gold)


## Ce que le sac peut encore contenir.
func bag_room() -> int:
	return maxi(0, (RULES.BIG_BAG_CAP if tools.has("big_bag") else RULES.BAG_CAP) - loot_total())


func add_loot(kind: String, value: int) -> int:
	var v := mini(value, bag_room())
	loot[kind] = int(loot[kind]) + v
	if kind == "gold" and v > 0:
		gold_piles += 1
	return v


## Truffes en poche (grammes) : étape 23.
var truffles := 0


## Arrêté ou K.-O. : le butin est perdu.
func drop_loot() -> int:
	var had := loot_total()
	loot = {"jewels": 0, "cash": 0, "gold": 0}
	gold_piles = 0
	return had


func has_mask() -> bool:
	return String(look.get("mask", "")) != ""


## Les lingots ralentissent (1 = normal).
func burden() -> float:
	return 1.0 - minf(RULES.GOLD_SLOW_MAX, RULES.GOLD_SLOW * gold_piles)


func cycle_weapon(step: int) -> void:
	var i := weapons.find(weapon)
	weapon = weapons[posmod(i + step, weapons.size())]


func hurt(damage: float) -> void:
	if not alive:
		return
	health = maxf(0.0, health - damage)
	since_hurt = 0.0
	if health <= 0:
		down_time = 0.0
		vel2 = Vector2.ZERO


## Santé qui remonte doucement quand on ne prend plus de coups.
func recover(delta: float) -> void:
	since_hurt += delta
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	stun_time = maxf(0.0, stun_time - delta)
	combo_t += delta
	_roll_wait = maxf(0.0, _roll_wait - delta)
	if alive and since_hurt > RULES.REGEN_DELAY:
		health = minf(RULES.PLAYER_HEALTH, health + RULES.REGEN_PER_SECOND * delta)


func _init() -> void:
	name = "Joueur"
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = LAYER
	collision_mask = 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	model = CharacterModel.new(look, true)
	model.set_mask(false)
	add_child(model)


## Ce qu'on porte fait partie de la garde-robe : on ne le perd pas en se changeant.
func keep_worn() -> void:
	for s: Dictionary in CLOTHES.SECTIONS:
		var it := CLOTHES.worn(look, s.id)
		if not it.is_empty() and not wardrobe.has(it):
			wardrobe.append(it)


## Change de tenue : le modèle est refait (même position, même arme).
func set_look(l: Dictionary) -> void:
	look = l.duplicate(true)
	var old := model
	model = CharacterModel.new(look, true)
	model.set_mask(mask_on)
	model.position = old.position
	model.rotation = old.rotation
	model.visible = old.visible
	model.set_weapon(weapon)
	add_child(model)
	old.queue_free()


var pos2: Vector2:
	get: return Vector2(position.x, position.z)
	set(v): position = Vector3(v.x, 0, v.y)


## Met ou retire le masque (rien si on n'en a pas).
func set_mask(on: bool) -> void:
	mask_on = on and has_mask()
	model.set_mask(mask_on)


func speed() -> float:
	return vel2.length()


## Étape 22. Porté par autre chose (pont d'un navire, cabine de grue) : PortGame le déplace, la marche
## ordinaire ne fait rien. deck_y : hauteur du sol sous lui (NAN : celle de la ville). carrying : la caisse
## de contrebande dans ses bras ("" : rien), il ne court plus.
var carried := false
var deck_y := NAN
var carrying := ""


func walk(delta: float, move: Vector2, run: bool) -> void:
	if carried:
		velocity = Vector3.ZERO
		return
	run = run and carrying == ""
	if vehicle:
		position = vehicle.position
		facing = vehicle.heading
		vel2 = Vector2.ZERO
		return
	if not alive or stun_time > 0:
		move = Vector2.ZERO
		roll_time = 0.0
	var target := move * (RUN * burden() if run else WALK)
	if roll_time > 0.0 and air <= 0.0:
		# Roulade : élan fixe, qui retombe à la fin.
		roll_time = maxf(0.0, roll_time - delta)
		if roll_time == 0.0:
			_roll_wait = ROLL_COOLDOWN
		vel2 = roll_dir * ROLL_SPEED * (0.55 + 0.45 * (roll_time / ROLL_TIME))
		velocity = Vector3(vel2.x, 0, vel2.y)
		move_and_slide()
		position.y = 0
		vel2 = Vector2(velocity.x, velocity.z)
		model.rotation.y = -facing
		return
	if Flight.step(self, delta):
		# En l'air : on ne dirige plus rien.
		vel2 *= exp(-0.4 * delta)
	elif not alive or stun_time > 0:
		# À terre : on glisse et on s'arrête.
		vel2 *= exp(-5.0 * delta)
	else:
		# Élan (étape 20) : on prend de la vitesse en un quart de seconde, on s'arrête un peu plus
		# vite, et un demi-tour franc casse l'élan au lieu de glisser.
		var rate := 7.0 if target.length() > vel2.length() + 0.1 else 11.0
		if target.length() > 0.1 and vel2.length() > 1.0 and vel2.dot(target) < 0.0:
			rate = 16.0
		vel2 = vel2.lerp(target, 1.0 - exp(-rate * delta))
	if move.length() > 0.1:
		facing = rotate_toward(facing, move.angle(), 14.0 * delta)
	velocity = Vector3(vel2.x, 0, vel2.y)
	move_and_slide()
	position.y = 0
	vel2 = Vector2(velocity.x, velocity.z)
	model.rotation.y = -facing
