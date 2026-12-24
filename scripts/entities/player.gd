class_name Player
extends CharacterBody3D
## Le joueur à pied. Quand il conduit, c'est le véhicule qui bouge et le joueur suit.

const RULES := preload("res://data/rules.gd")
const CLOTHES := preload("res://data/clothes.gd")
const WEAPON_ORDER: Array = preload("res://data/weapons.gd").ORDER

const GESTURES := preload("res://data/gestures.gd")
const LAYER := 2
const RADIUS := 0.35
## Ce qui l'arrête : décor, véhicules, mobilier fixe, rebord des quais (pas l'eau : il nage).
const MASK := 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER | ZoneWorld.QUAY_LAYER
## Stick à fond : pas vif (mesuré sur la vidéo du porteur) ; à moitié : on flâne. Clic du stick gauche : course.
## (La façon de partir, de tourner et de s'arrêter est dans Gait.)
const WALK := 6.4
const RUN := 9.4

## Étape 40 : blouson bleu pétrole sur marinière, jean sombre retroussé, baskets brique, et sa signature, un foulard
## garance noué sur la nuque (« neck », « » : sans).
const LOOK := {
	"skin": "#d9a077", "shirt": "#5ec4b6", "pants": "#2c3448", "hair": "#22150f",
	"hair_style": "masses", "hair_base": "masses", "scale": 1.0,
	"outfit": "jacket", "coat": "#153f49", "under": "#efe6d2", "under_pattern": "stripe", "shoes": "#7a2f26", "legs": "cuff",
	"head": "j", "eyes": "set", "iris": "#5f7f94", "brows": "set", "mouth": "set", "neck": "#b3322a",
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
		else:
			land()
## Passager du bus (étape 22) : il est dans le véhicule mais ne le conduit pas.
var riding := false
## Le véhicule qu'il conduit (null à pied ou en passager).
var driven: Vehicle:
	get: return null if riding else vehicle
var model: CharacterModel
var vel2 := Vector2.ZERO

var health := RULES.PLAYER_HEALTH
## Argent propre, et argent sale (vols, casses, trafics) à blanchir dans un commerce (étape 37).
var money := RULES.START_MONEY
var dirty := 0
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
## Son corps qui tombe (Ragdoll), et ce qui l'a frappé en dernier (data/falls.gd).
var doll: Ragdoll
var struck := ""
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

## Saut (étape 34). hop : hauteur des pieds au-dessus du sol (m) ; on peut retomber sur un banc ou un
## muret et y rester debout. À part du vol plané d'un corps projeté (air), qui lui échappe au joueur.
const JUMP_SPEED := 6.3
## On monte moins vite qu'on ne retombe, et un appui bref fait un petit saut.
const JUMP_RISE := 15.0
const JUMP_FALL := 23.0
const JUMP_CUT := 34.0
## Un appui juste avant de toucher terre compte encore (s).
const JUMP_BUFFER := 0.13
var hop := 0.0
## Au tour d'avant (l'image se dessine entre deux tours), et ce qu'il y a sous les pieds.
var hop_before := 0.0
var air_before := 0.0
var under := 0.0
var hop_v := 0.0
var jumping := false
var _jump_wait := 0.0
## Vitesse de chute au dernier contact avec le sol (m/s), 0 sinon : lue puis remise à zéro par le jeu.
var landed := 0.0
## Hauteur de ce sur quoi on peut se tenir en un point : (position, hauteur des pieds) → m (0 : le sol).
var footing: Callable
var _shape: CollisionShape3D


## Tout ce qu'on a en poche.
func purse() -> int:
	return money + dirty


func can_pay(price: int, clean := false) -> bool:
	return (money if clean else purse()) >= price


## Paie : l'argent sale part d'abord (clean : seul l'argent propre est accepté). Faux si on n'a pas assez.
func pay(price: int, clean := false) -> bool:
	if not can_pay(price, clean):
		return false
	var from_dirty := 0 if clean else mini(dirty, price)
	dirty -= from_dirty
	money -= price - from_dirty
	return true


## Demande un saut ; il part tout de suite, ou dès que les pieds touchent terre si c'est imminent.
func ask_jump() -> void:
	_jump_wait = JUMP_BUFFER


## Les deux pieds par terre, sans élan (monter en voiture, tomber, être déplacé).
func land() -> void:
	hop = 0.0
	hop_before = 0.0
	under = 0.0
	hop_v = 0.0
	jumping = false
	_jump_wait = 0.0
	if _shape:
		_place_shape()


func _can_jump() -> bool:
	return alive and not jumping and not swimming and vehicle == null and stun_time <= 0.0 and air <= 0.0 and roll_time <= 0.0 and carrying == "" and not arms


## Un pas du saut. held : le bouton est encore enfoncé.
func _step_hop(delta: float, held: bool) -> void:
	under = float(footing.call(pos2, hop)) if footing.is_valid() and not carried else 0.0
	if _jump_wait > 0.0:
		_jump_wait -= delta
		if _can_jump():
			_jump_wait = 0.0
			jumping = true
			cover = false
			hop_v = JUMP_SPEED
	if not jumping:
		if hop <= under + 0.02:
			hop = under
			_place_shape()
			return
		# On a quitté le bord d'un banc : on tombe.
		jumping = true
		hop_v = 0.0
	var pull := JUMP_FALL if hop_v <= 0.0 else (JUMP_RISE if held else JUMP_CUT)
	hop_v -= pull * delta
	hop += hop_v * delta
	if hop_v <= 0.0 and hop <= under:
		landed = -hop_v
		hop = under
		hop_v = 0.0
		jumping = false
	_place_shape()


## La forme qui cogne contre les obstacles monte avec les pieds : on passe au-dessus de ce qui est bas.
func _place_shape() -> void:
	_shape.position.y = 0.8 + (hop + 0.03 if hop > 0.0 else 0.0)


# ————————————————————————— Dans l'eau (étape 35) —————————————————————————

## On perd pied à partir de cette profondeur, on le retrouve un peu avant (m).
const SWIM_FROM := 0.75
const SWIM_UNTIL := 0.55
const SWIM := 3.0
const SWIM_FAST := 4.6
const DIVE := 3.6
## Souffle sous l'eau (s), et combien de fois plus vite il revient à la surface.
const BREATH := 9.0
const BREATH_BACK := 3.5
## Profondeur de l'eau sous lui (le jeu la donne à chaque tour ; 0 : à sec).
var sea := 0.0
var swimming := false
var diving := false
var breath := BREATH
## Ce que le masque et les palmes changent (Coves) : souffle entier (s), vitesse à la nage (×).
var lungs := BREATH
var fins := 1.0
## Ce qui vient de se passer dans l'eau ("in", "out", "dive", "rise") : lu puis vidé par le jeu.
var splash := ""


## Croix dans l'eau : plonger, ou remonter.
func toggle_dive() -> void:
	if not swimming or not alive or stun_time > 0.0:
		return
	if diving:
		diving = false
		splash = "rise"
	elif breath > 1.5:
		diving = true
		splash = "dive"


## Il se hisse sur un quai (SwimSide le déplace).
var climbing := false


func leave_water() -> void:
	climbing = false
	swimming = false
	diving = false
	sea = 0.0


func _step_swim(delta: float) -> void:
	var was := swimming
	if vehicle or carried:
		swimming = false
	elif swimming:
		swimming = sea > SWIM_UNTIL
	elif sea > SWIM_FROM and air <= 0.0 and hop <= 0.05 and hop_v <= 0.0:
		swimming = true
		land()
		roll_time = 0.0
		cover = false
	if swimming != was and vehicle == null and not carried:
		splash = "in" if swimming else "out"
	if not swimming:
		diving = false
	if diving:
		breath = maxf(0.0, breath - delta)
		if breath <= 0.0 or not alive or stun_time > 0.0:
			diving = false
			splash = "rise"
	else:
		breath = minf(lungs, breath + delta * BREATH_BACK)


var alive: bool:
	get: return down_time < 0


## Lance une roulade dans la direction voulue (ou devant soi). Renvoie faux si impossible.
func start_roll(dir: Vector2) -> bool:
	if roll_time > 0.0 or _roll_wait > 0.0 or vehicle or not alive or stun_time > 0.0 or air > 0.0 or jumping or sea > 0.35:
		return false
	roll_dir = dir.normalized() if dir.length() > 0.2 else Vector2.from_angle(facing)
	facing = roll_dir.angle()
	roll_time = ROLL_TIME
	cover = false
	return true


## Part d'une balle qui touche vraiment, selon d'où elle vient (1 = toutes, 0 = aucune) :
## en pleine roulade, rien ; à couvert, l'abri arrête presque tout ce qui vient de son côté.
func exposure(from: Vector2) -> float:
	if roll_time > 0.0 or diving:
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


## — Recharger (étape 39) : balles dans chaque arme. Le total reste dans ammo ; rien de tout ça n'est sauvegardé.
var mags := {}
## Temps passé à recharger (négatif : non), quelle arme, et si l'arme est vide (on ne peut pas tirer).
var reload_t := -1.0
var reload_id := ""
var reload_empty := false
var since_shot := 99.0


## Balles prêtes à tirer ; -1 : cette arme ne se recharge pas.
func loaded(id: String) -> int:
	if not GESTURES.RELOAD.has(id):
		return -1
	return mini(int(mags.get(id, GESTURES.RELOAD[id].size)), int(ammo.get(id, 0)))


static func reload_time(id: String) -> float:
	var s: Array = GESTURES.RELOAD[id].time
	return s[0] + s[1] + s[2]


## Une balle part.
func spend(id: String) -> void:
	var n := loaded(id)
	ammo[id] = int(ammo[id]) - 1
	since_shot = 0.0
	if n >= 0:
		mags[id] = n - 1


## Commence à recharger, s'il y a de quoi.
func start_reload(id: String) -> bool:
	var n := loaded(id)
	if n < 0 or reload_t >= 0.0 or n >= mini(int(GESTURES.RELOAD[id].size), int(ammo.get(id, 0))):
		return false
	reload_t = 0.0
	reload_id = id
	reload_empty = n <= 0
	return true


## Un tour de rechargement. moved : il court ou roule. Renvoie "start", "in" (le chargeur est en place) ou "".
func step_reload(delta: float, moved: bool) -> String:
	since_shot += delta
	if reload_t >= 0.0 and (weapon != reload_id or roll_time > 0.0 or stun_time > 0.0 or not alive or (moved and not reload_empty)):
		reload_t = -1.0
	if reload_t < 0.0:
		var n := loaded(weapon)
		if n < 0 or roll_time > 0.0 or stun_time > 0.0 or not alive:
			return ""
		if (n == 0 and since_shot > 0.05) or (since_shot > GESTURES.RELOAD_AFTER and not moved):
			return "start" if start_reload(weapon) else ""
		return ""
	var before := reload_t
	reload_t += delta
	var s: Array = GESTURES.RELOAD[reload_id].time
	var at: float = s[0] + s[1] * 0.85
	if before < at and reload_t >= at:
		mags[reload_id] = mini(int(GESTURES.RELOAD[reload_id].size), int(ammo.get(reload_id, 0)))
		return "in"
	if reload_t >= reload_time(reload_id):
		reload_t = -1.0
	return ""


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
	collision_mask = MASK
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	_shape = shape
	model = CharacterModel.new(look, true)
	model.supple = true
	model.set_mask(false)
	add_child(model)


## Ce qu'on porte fait partie de la garde-robe : on ne le perd pas en se changeant.
func keep_worn() -> void:
	for s: Dictionary in CLOTHES.SECTIONS:
		var it := CLOTHES.worn(look, s.id)
		if not it.is_empty() and not wardrobe.has(it):
			wardrobe.append(it)


## Change de tenue : le modèle est refait (même position, même arme).
## Où il est dans la ville : lui-même, ou le trottoir devant l'immeuble quand il est dans un grand intérieur (étape 41).
static var halls: Halls
var street: Vector2:
	get:
		return pos2 if halls == null else halls.street(pos2)
## La tenue empruntée : "" ou "bank" (employé de banque), "waiter" (serveur de la bastide). Voir HallSide.
var disguise := ""


func set_look(l: Dictionary) -> void:
	look = l.duplicate(true)
	var old := model
	model = CharacterModel.new(look, true)
	model.supple = true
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
## Pris par un geste (monter en voiture, menottes) : Gestures le déplace, le stick ne fait rien.
var acting := false
## Il porte quelque chose de fragile à deux mains (une lentille, une bête) : ni course, ni saut, ni arme.
var arms := false
var deck_y := NAN
var carrying := ""


## Sa position à l'écran (étape 34).
var glide := Glide.new()




## jump_held : bouton de saut enfoncé (un appui bref fait un petit saut).
func walk(delta: float, move: Vector2, run: bool, jump_held := false) -> void:
	hop_before = hop
	air_before = air
	if climbing:
		vel2 = Vector2.ZERO
		return
	if acting and air <= 0.0:
		return
	if carried:
		velocity = Vector3.ZERO
		_step_hop(delta, jump_held)
		return
	run = run and carrying == "" and not arms
	if vehicle:
		position = vehicle.position
		facing = vehicle.heading
		vel2 = Vector2.ZERO
		return
	if not alive or stun_time > 0:
		move = Vector2.ZERO
		roll_time = 0.0
	if air > 0.0:
		land()
	_step_swim(delta)
	if not swimming:
		_step_hop(delta, jump_held)
	var target := move * (RUN * burden() if run else WALK) * Gait.pace
	if swimming:
		target = move * (DIVE if diving else (SWIM_FAST if run else SWIM)) * burden() * fins
	elif sea > 0.05 and not jumping:
		# De l'eau jusqu'aux genoux : on avance moins vite.
		target *= 1.0 - 0.5 * minf(1.0, sea / SWIM_FROM)
	if roll_time > 0.0 and air <= 0.0:
		# Roulade : élan fixe, qui retombe à la fin.
		roll_time = maxf(0.0, roll_time - delta)
		if roll_time == 0.0:
			_roll_wait = ROLL_COOLDOWN
		vel2 = roll_dir * ROLL_SPEED * (0.55 + 0.45 * (roll_time / ROLL_TIME))
		_slide()
		return
	if Flight.step(self, delta):
		# En l'air : on ne dirige plus rien.
		vel2 *= exp(-0.4 * delta)
	elif not alive or stun_time > 0:
		# À terre : on glisse et on s'arrête.
		vel2 *= exp(-5.0 * delta)
		if doll and vel2.length() < 0.05:
			vel2 = Vector2.ZERO
	else:
		# Départ, arrêt et virages arrondis mais vite faits (un dixième de seconde) : rien ne claque, rien ne traîne.
		if swimming:
			vel2 = vel2.lerp(target, 1.0 - exp(-7.0 * delta))
		else:
			vel2 = Gait.velocity(vel2, target, jumping, delta)
		if move.length() > 0.1:
			facing = Gait.heading(facing, move.angle(), 0.4 if swimming else 1.0, delta)
	if doll:
		# Le corps qui tombe mène : le joueur est là où est son bassin.
		doll.step(delta)
		vel2 = doll.lead(pos2, delta)
	_slide()


func _slide() -> void:
	velocity = Vector3(vel2.x, 0, vel2.y)
	move_and_slide()
	position.y = 0
	vel2 = Vector2(velocity.x, velocity.z)


## La figurine à l'écran : là où il est, tournée vers où il regarde (sans retard ajouté).
func show_facing() -> void:
	# (Un geste peut l'avoir incliné ou rapetissé, assis au volant : il repart toujours debout, à sa taille.)
	model.basis = Basis(Vector3.UP, -glide.yaw).scaled(Vector3.ONE * model.size)
	model.position.x = glide.pos.x - position.x
	model.position.z = glide.pos.y - position.z
