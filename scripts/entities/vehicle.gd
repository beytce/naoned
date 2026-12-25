class_name Vehicle
extends CharacterBody3D
## Véhicule : conduite arcade avec un peu d'inertie. Collisions par le moteur physique.

const LAYER := 4

const VEHICLES := preload("res://data/vehicles.gd")
const HANDLING := preload("res://data/handling.gd")
## Réglages de la citadine (le modèle par défaut) ; chaque véhicule a les siens dans spec.
const SPEC: Dictionary = VEHICLES.STYLES.citadine

const MAX_HEALTH := 100.0
## En dessous, le moteur fume.
const SMOKE_AT := 45.0
## En dessous, le moteur tousse et cale par moments.
const STALL_AT := 25.0
## Une voiture en panne brûle ce temps-là, puis explose (décision du porteur : feu puis explosion).
const FIRE_TIME := 7.0
## Une carcasse brûle encore tant de secondes après l'explosion, si personne ne l'éteint.
const BLAZE := 80.0
## Ouverture d'une portière grande ouverte (radians), butée.
const DOOR_OPEN := 1.1
const DOOR_MAX := 1.3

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
## Quelqu'un à côté du conducteur (étape 41 : auto-stoppeur, marié en retard…), {} : personne.
var passenger := {}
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
## Le joueur est à bord : la voiture prend sa vraie conduite (CarPhysics, étape 32).
var occupied := false:
	set(on):
		if on == occupied:
			return
		occupied = on
		if on and CarPhysics.fits(self):
			sim = BikePhysics.new(self) if two_wheels else CarPhysics.new(self)
		elif sim:
			# Il descend en pleine glissade : elle finit sa course toute seule.
			push = sim.vel - forward * speed
			sim = null
var sim: CarPhysics = null
## Bousculée par une autre voiture : vitesse de côté (m/s) et de rotation (rad/s) qui s'éteignent en frottant.
var push := Vector2.ZERO
var push_spin := 0.0
## Deux-roues couché par terre (lâché hors d'une station, percuté ou touché) ; on le relève en montant dessus.
var fallen := false
## Voiture de police (gyrophare) ; siren : gyrophare allumé.
var police := false
var siren := false
var model: VehicleModel

# ——— Dégâts (étape 16) ———
## Dégâts par côté : 0 neuf … 1 détruit (et un peu au-delà).
var zones := {"front": 0.0, "rear": 0.0, "left": 0.0, "right": 0.0}
## Portières avant (0 : conducteur, à gauche ; 1 : passager) : angle d'ouverture, vitesse angulaire,
## arrachée ; hand ≥ 0 : quelqu'un la tient et l'amène à cet angle (puis then, s'il y en a un).
## Portière qui vient de claquer (-1 : aucune) : le jeu en fait un son, puis l'oublie.
var slammed := -1
var doors := [{"angle": 0.0, "vel": 0.0, "lost": false, "hand": -1.0, "time": 0.0, "then": -1.0},
	{"angle": 0.0, "vel": 0.0, "lost": false, "hand": -1.0, "time": 0.0, "then": -1.0}]
## Pare-chocs (0 avant, 1 arrière) : 0 en place … 1 pend ; tombé ensuite.
var bumpers := [0.0, 0.0]
var bumper_lost := [false, false]
## Capot : 0 fermé … 1 soulevé de travers.
var hood := 0.0
## Vitres : fêlées de 0 à 1, brisées à 1.
var glass := 0.0
var lights_broken := {"front": false, "rear": false}
## Pneus crevés : avant gauche, avant droit, arrière gauche, arrière droit.
var flat := [false, false, false, false]
## Feu : secondes depuis qu'il a pris (-1 : pas de feu). burnt : carcasse calcinée après l'explosion.
var fire := -1.0
var burnt := false
## Carcasse qui brûle encore : 1 tout juste explosée … 0 éteinte (seule, ou sous la lance des pompiers).
var blaze := 0.0
## Remorquée (TowLink) : le bout levé, 1 le nez, -1 l'arrière, 0 posée.
var towed := false
var hoist := 0.0
## Pour l'affichage et le jeu, vidés par eux : chocs à cabosser (repère de la voiture, en mètres),
## pièces arrachées (« door_0 », « bumper_1 », « hood »), explosion qui vient d'avoir lieu.
var dents: Array = []
var detached: Array[String] = []
var exploded := false
## Temps pendant lequel le joueur est tenu pour responsable de l'état de la voiture (explosion).
var blame := 0.0
## Accélération le long de la voiture et en travers (m/s², lissées) : portières, suspension.
var accel := 0.0
var lateral := 0.0
var _stall := 0.0
## Bus de la ligne (BusLine) : passagers assis [{look, seat, …}] et portes coulissantes (0 fermées … 1 ouvertes).
var riders: Array = []
var service_door := 0.0
var service_want := 0.0
## Tonneau : angle de la caisse autour de son axe (0 sur ses roues, ±PI/2 sur le flanc, ±PI sur le toit),
## et sa vitesse. Positif : la voiture bascule vers sa droite.
var roll := 0.0
var roll_v := 0.0
## Temps passé sur le toit (au bout de ROOF_FIRE, le moteur prend feu).
var _on_roof := 0.0
const ROOF_FIRE := 5.0
## Angle à partir duquel la voiture tombe sur le flanc au lieu de revenir sur ses roues.
const TIP_ANGLE := 0.95
## Deux-roues : force du choc qui vient de faire tomber son pilote (0 : rien).
var thrown := 0.0
## Modèle (data/vehicles.gd) et ses réglages.
var style := "citadine"
## Route mouillée 0…1 (météo, étape 18) : la voiture du joueur glisse dans les virages et freine moins.
static var road_wet := 0.0
## Sa position à l'écran (étape 34), et s'il y est ; images passées hors champ depuis la dernière mise à jour.
var glide := Glide.new()
var seen := true
var unseen_t := 0.0
## Sens réel du déplacement (il rattrape le capot plus lentement sur route mouillée).
var _travel := Vector2.ZERO
var spec: Dictionary = SPEC
## Caisses de contrebande à bord (Smuggling) : [{good, job}].
var cargo: Array = []
## Navette du port (PortLife) : elle suit un trajet tracé d'avance, la conduite ordinaire ne la bouge pas.
var on_rails := false
## Fourches du chariot élévateur : 0 au sol … 1 levées.
var forks := 0.0
## Outil du tracteur montré (travail à la ferme) : "", "fork", "plough".
var tool := ""
## Hors des routes à la campagne : les voitures peinent dans les champs et l'herbe (0 route … 1 labour).
var rough := 0.0
## Préparation d'une voiture à soi (étape 37, data/garage.gd) : {partie: niveau}. armor : part des dégâts reçus.
var tune := {}
var armor := 1.0


func _init(def: Dictionary) -> void:
	id = def.id
	label = def.get("name", "la voiture")
	kind = def.get("kind", "zone")
	color = Color(def.color)
	heading = deg_to_rad(def.heading)
	name = "Vehicule_" + id
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = LAYER
	collision_mask = 1 | ZoneWorld.WATER_LAYER | LAYER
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
	set_tune(def.get("tune", {}))


## Un plein de Super Soleil (data/fuel.gd) : {speed, accel} tant qu'il en reste.
var juice := {}


## Pose la préparation : la fiche du modèle est recopiée, jamais modifiée.
func set_tune(parts: Dictionary) -> void:
	tune = parts
	var t: Dictionary = preload("res://data/garage.gd").TUNING
	spec = VEHICLES.spec(style)
	armor = 1.0
	if parts.is_empty() and juice.is_empty():
		return
	spec = spec.duplicate()
	spec.max_speed = float(spec.max_speed) * float(juice.get("speed", 1.0))
	spec.accel = float(spec.accel) * float(juice.get("accel", 1.0))
	var engine := int(parts.get("engine", 0))
	spec.max_speed = float(spec.max_speed) * (1.0 + float(t.engine.speed) * engine)
	spec.accel = float(spec.accel) * (1.0 + float(t.engine.accel) * engine)
	spec.brake = float(spec.brake) * (1.0 + float(t.brakes.brake) * int(parts.get("brakes", 0)))
	armor = 1.0 - float(t.armor.guard) * int(parts.get("armor", 0))


## Crève un pneu (sauf les increvables).
func puncture(wheel: int) -> void:
	if int(tune.get("tyres", 0)) == 0:
		flat[wheel] = true


var pos2: Vector2:
	get: return Vector2(position.x, position.z)

var forward: Vector2:
	get: return Vector2(cos(heading), sin(heading))

## Vitesse réelle sur la carte (en glissade, elle n'est pas dans l'axe du capot).
var motion: Vector2:
	get: return sim.vel if sim else forward * speed + push

var wrecked: bool:
	get: return health <= 0.0

var burning: bool:
	get: return fire >= 0.0 and not burnt

## Vélo, trottinette, scooter ou moto.
var two_wheels: bool:
	get: return spec.get("two_wheels", false)

## Scooter ou moto : il a un moteur, une vraie conduite (BikePhysics), et son pilote porte un casque.
var motorbike: bool:
	get: return two_wheels and spec.get("motor", false)

## Couchée sur le flanc ou sur le toit : elle ne roule plus.
var overturned: bool:
	get: return absf(roll) > 1.2


## Remise sur ses roues (course : remise en piste).
func upright() -> void:
	roll = 0.0
	roll_v = 0.0
	_on_roof = 0.0


## « du vélo », « de la voiture » : pour « Descendre … ».
func of_label() -> String:
	if label.begins_with("le "):
		return "du " + label.substr(3)
	return "de " + label


## Choc de force strength (m/s de vitesse perdue contre l'obstacle). at : point du choc (carte),
## INF si on ne sait pas (le choc est alors mis devant).
func damage(strength: float, at := Vector2.INF) -> void:
	if strength <= 2.0 or burnt:
		return
	if not wrecked:
		health = maxf(0.0, health - (strength - 2.0) * 6.0 * armor / HANDLING.tough(style))
	last_hit = maxf(last_hit, strength)
	if two_wheels:
		if not occupied:
			fallen = true
		return
	var local := to_local2(at) if at != Vector2.INF else Vector2(spec.length / 2.0, 0.0)
	_hit_zone(local, (strength - 2.0) * 0.045, clampf((strength - 2.0) * 0.016, 0.0, 0.26), 0.8)
	if strength > 7.0:
		glass += (strength - 7.0) * 0.035
	_check_fire()


## Une balle vient de la toucher (lu et effacé par la circulation : son conducteur panique).
var bullet := false


## Touchée par une balle (at : point d'impact sur la carte, by_player : tirée par le joueur).
func shot(damage: float, at := Vector2.INF, by_player := false) -> void:
	if burnt:
		return
	if by_player:
		blame = 30.0
	if not wrecked:
		health = maxf(0.0, health - damage * armor / HANDLING.bullet_guard(style))
	last_hit = maxf(last_hit, 3.5)
	bullet = true
	if two_wheels:
		if not occupied:
			fallen = true
		return
	var local := to_local2(at) if at != Vector2.INF else Vector2(spec.length / 2.0, 0.0)
	_hit_zone(local, 0.03, 0.025, 0.25)
	glass += 0.12
	# Une balle près d'une roue crève le pneu (une fois sur deux).
	var hw: float = spec.width / 2.0
	var wx: float = spec.length * 0.31
	var wheels := [Vector2(wx, -hw), Vector2(wx, hw), Vector2(-wx, -hw), Vector2(-wx, hw)]
	for i in 4:
		if local.distance_to(wheels[i]) < 0.75 and randf() < 0.5:
			puncture(i)
	_check_fire()


## Souffle d'une explosion venue de from (carte), force 0…1.
func blast(from: Vector2, force: float) -> void:
	if burnt or force <= 0.0:
		return
	var local := to_local2(from)
	var edge := Vector2(clampf(local.x, -spec.length / 2.0, spec.length / 2.0), clampf(local.y, -spec.width / 2.0, spec.width / 2.0))
	if not two_wheels:
		_hit_zone(edge, force * 0.8, force * 0.3, 1.2)
		glass += force * 2.0
		if force > 0.5:
			for i in 2:
				_lose_door(i)
	if not wrecked:
		health = maxf(0.0, health - force * 110.0 * armor)
	if two_wheels:
		fallen = true
	else:
		# Le souffle soulève la voiture du côté de l'explosion : elle peut se retourner.
		push_roll(signf(-local.y) if absf(local.y) > 0.1 else 1.0, force * 9.0)
	impact = 1.0
	_check_fire()


## Point de la carte dans le repère de la voiture : x vers l'avant, y vers la droite.
func to_local2(p: Vector2) -> Vector2:
	return (p - pos2).rotated(-heading)


## Le côté de la voiture où tombe un point de son repère.
func zone_of(local: Vector2) -> String:
	if absf(local.x) / (spec.length / 2.0) > absf(local.y) / (spec.width / 2.0):
		return "front" if local.x > 0 else "rear"
	return "left" if local.y < 0 else "right"


func _hit_zone(local: Vector2, wear: float, dent: float, radius: float) -> void:
	var z := zone_of(local)
	zones[z] = minf(1.2, zones[z] + wear)
	var inward := Vector3(-local.x, 0, -local.y).normalized()
	match z:
		"front": inward = Vector3(-1, -0.15, 0)
		"rear": inward = Vector3(1, -0.15, 0)
		"left": inward = Vector3(0, -0.1, 1)
		"right": inward = Vector3(0, -0.1, -1)
	var at := Vector3(clampf(local.x, -spec.length / 2.0, spec.length / 2.0), 0.65, clampf(local.y, -spec.width / 2.0, spec.width / 2.0))
	if dents.size() < 8:
		dents.append({"at": at, "dir": inward.normalized(), "amount": dent, "radius": radius})
	# Une portière ouverte prise dans le choc est arrachée.
	if z in ["left", "right"]:
		var i := 0 if z == "left" else 1
		if doors[i].angle > 0.3 and wear > 0.1:
			_lose_door(i)
	elif z == "front" and wear > 0.15:
		for i in 2:
			if doors[i].angle > 0.8:
				_lose_door(i)
	_wear_effects()


## Ce que les dégâts de chaque côté font aux pièces.
func _wear_effects() -> void:
	for pair in [["front", 0], ["rear", 1]]:
		var w: float = zones[pair[0]]
		var k: int = pair[1]
		if w >= 0.35:
			lights_broken[pair[0]] = true
		bumpers[k] = clampf((w - 0.3) / 0.5, 0.0, 1.0)
		if w >= 0.95 and not bumper_lost[k]:
			bumper_lost[k] = true
			detached.append("bumper_%d" % k)
	hood = clampf((zones.front - 0.45) / 0.4, 0.0, 1.0)
	if zones.front >= 1.15 and not detached.has("hood") and hood >= 1.0 and randf() < 0.3:
		detached.append("hood")
	for i in 2:
		var w: float = zones["left" if i == 0 else "right"]
		if w >= 0.9:
			_lose_door(i)
		elif w >= 0.5 and doors[i].angle == 0.0 and not doors[i].lost:
			# La serrure saute : la portière s'entrouvre et bat.
			doors[i].vel = 3.0


## Pousse la caisse à basculer vers side (+1 : vers la droite), à la vitesse k (rad/s).
func push_roll(side: float, k: float) -> void:
	if two_wheels:
		return
	roll_v += side * k


## Le tonneau : la caisse revient sur ses roues sous TIP_ANGLE, sinon tombe sur le flanc, ou continue
## jusque sur le toit si elle tourne assez vite. Chaque retombée cabosse le côté qui touche.
func _tumble(delta: float) -> void:
	if roll == 0.0 and roll_v == 0.0:
		return
	var a := absf(roll)
	var s := signf(roll) if roll != 0.0 else signf(roll_v)
	var acc := 0.0
	if a < TIP_ANGLE:
		acc = -s * 16.0 * sin(TIP_ANGLE - a)
	elif a < 2.2:
		acc = s * 14.0 * cos(a)
	else:
		acc = s * 10.0
	roll_v += acc * delta
	roll_v *= exp(-1.2 * delta)
	var before := roll
	roll += roll_v * delta
	# Retombées : sur les roues, sur le flanc, sur le toit.
	if signf(roll) != signf(before) and before != 0.0 and absf(before) < 0.5:
		roll = 0.0
		roll_v = -roll_v * 0.2 if absf(roll_v) > 1.0 else 0.0
		if absf(roll_v) < 0.05:
			roll_v = 0.0
	elif absf(roll) >= PI:
		roll = s * PI
		_land(-roll_v * 0.25, "top")
	elif (absf(before) < PI / 2.0) != (absf(roll) < PI / 2.0):
		# Le flanc touche le sol : elle s'y couche, ou passe par-dessus si elle tourne vite.
		var flank := "right" if s > 0 else "left"
		if absf(roll_v) < 3.0:
			roll = s * PI / 2.0
			_land(-roll_v * 0.2, flank)
		else:
			_hit_zone(Vector2(0, s * spec.width / 2.0), absf(roll_v) * 0.03, absf(roll_v) * 0.01, 1.4)
	elif a < 0.02 and absf(roll_v) < 0.05:
		roll = 0.0
		roll_v = 0.0
	if absf(roll) > 2.5:
		_on_roof += delta
		if _on_roof > ROOF_FIRE and not wrecked:
			health = 0.0
			_check_fire()
	else:
		_on_roof = 0.0


func _land(rebound: float, side: String) -> void:
	var hit := absf(roll_v)
	roll_v = rebound if absf(rebound) > 0.6 else 0.0
	if hit > 1.0:
		impact = 1.0
		last_hit = maxf(last_hit, hit * 2.0)
		var local := Vector2.ZERO
		match side:
			"left": local = Vector2(0, -spec.width / 2.0)
			"right": local = Vector2(0, spec.width / 2.0)
		if side != "top":
			_hit_zone(local, hit * 0.06, hit * 0.02, 1.4)
		else:
			glass += hit * 0.3
		if not wrecked:
			health = maxf(0.0, health - hit * 3.0)


func _lose_door(i: int) -> void:
	if doors[i].lost or two_wheels:
		return
	doors[i].lost = true
	detached.append("door_%d" % i)


func _check_fire() -> void:
	if wrecked and fire < 0.0 and not two_wheels and not burnt:
		fire = 0.0


## Ouvre une portière (quelqu'un la tient un instant) ; close_after : on la referme ensuite.
func open_door(i: int, close_after := false) -> void:
	if two_wheels or doors[i].lost:
		return
	var d: Dictionary = doors[i]
	d.hand = DOOR_OPEN
	d.erase("rate")
	d.time = 0.45
	d.then = 0.0 if close_after else -1.0


func slide_doors(delta: float) -> void:
	service_door = move_toward(service_door, service_want, delta * 1.25)


func close_door(i: int) -> void:
	if two_wheels or doors[i].lost:
		return
	doors[i].hand = 0.0
	doors[i].erase("rate")
	doors[i].time = 0.4
	doors[i].then = -1.0


## Une portière bouge (tenue, ou libre et pas encore immobile) : la voiture doit être calculée.
func _doors_busy() -> bool:
	for d: Dictionary in doors:
		if not d.lost and (d.hand >= 0.0 or absf(d.vel) > 0.01):
			return true
	return false


## Portières : tenues par une main, ou libres. Libres, elles suivent la voiture : charnière à l'avant,
## l'accélération et le vent les referment, le freinage les ouvre, les virages les poussent.
func _swing_doors(delta: float) -> void:
	for i in 2:
		var d: Dictionary = doors[i]
		if d.lost:
			continue
		if d.hand >= 0.0:
			d.angle = move_toward(d.angle, d.hand, delta * float(d.get("rate", 4.0)))
			if d.angle <= 0.0 and d.get("slam", false):
				d.slam = false
				slammed = i
			d.vel = 0.0
			d.time -= delta
			if d.time <= 0.0 and absf(d.angle - d.hand) < 0.02:
				if d.then >= 0.0:
					d.hand = d.then
					d.time = 0.35
					d.then = -1.0
				else:
					d.hand = -1.0
			continue
		if d.angle <= 0.0 and d.vel <= 0.0:
			d.angle = 0.0
			d.vel = 0.0
			continue
		var side := -1.0 if i == 0 else 1.0
		var a: float = d.angle
		var torque := -accel * 1.9 * sin(maxf(a, 0.12))
		torque += lateral * side * 1.9 * cos(a)
		torque -= signf(speed) * speed * speed * 0.025 * sin(maxf(a, 0.05))
		torque -= d.vel * (2.5 if absf(speed) > 0.5 else 6.0)
		d.vel += torque * delta
		d.angle = a + d.vel * delta
		if d.angle >= DOOR_MAX:
			d.angle = DOOR_MAX
			d.vel = -absf(d.vel) * 0.3
		elif d.angle <= 0.0:
			# Elle claque et se referme, ou rebondit si elle arrive doucement de travers.
			d.angle = 0.0
			d.vel = 0.0 if d.vel < -0.4 or zones["left" if i == 0 else "right"] < 0.5 else absf(d.vel) * 0.25
		if absf(d.vel) < 0.01 and absf(speed) < 0.1:
			d.vel = 0.0


func say(text: String, seconds := 2.0) -> void:
	bubble_text = text
	bubble_time = seconds


func place(p: Vector2, h: float) -> void:
	position = Vector3(p.x, 0, p.y)
	heading = h
	rotation.y = -h
	speed = 0.0
	push = Vector2.ZERO
	push_spin = 0.0


## controls : {throttle: -1…1, steer: -1…1, handbrake: bool}, ou {} quand personne ne conduit.
func drive(delta: float, controls: Dictionary) -> void:
	_tumble(delta)
	if wrecked or overturned:
		controls = {}
	var driven := not controls.is_empty()
	if blame > 0.0:
		blame -= delta
	if burning:
		fire += delta
		if fire >= FIRE_TIME:
			burnt = true
			blaze = 1.0
			exploded = true
	if blaze > 0.0:
		blaze = maxf(0.0, blaze - delta / BLAZE)
	if towed:
		impact = 0.0
		return
	if on_rails and not wrecked:
		impact = maxf(0.0, impact - delta * 3.0)
		return
	# À l'arrêt, sans personne : rien à calculer (les voitures garées sont nombreuses).
	if not driven and speed == 0.0 and impact <= 0.0 and bubble_time <= 0.0 and not _doors_busy() and roll_v == 0.0 and push == Vector2.ZERO \
			and not (sim and sim.vel != Vector2.ZERO):
		accel = 0.0
		lateral = 0.0
		return
	var throttle: float = controls.get("throttle", 0.0)
	var steer_in: float = controls.get("steer", 0.0)
	var handbrake: bool = controls.get("handbrake", true) if driven else true
	# Moteur malade : il tousse et cale par moments.
	if health < STALL_AT and driven:
		_stall -= delta
		if _stall < -0.6 and randf() < delta * (1.5 + (STALL_AT - health) * 0.1):
			_stall = randf_range(0.15, 0.5)
		if _stall > 0.0:
			throttle *= 0.1
	# Pneus crevés : la voiture tire du côté crevé.
	var flats_l := int(flat[0]) + int(flat[2])
	var flats_r := int(flat[1]) + int(flat[3])
	if driven and flats_l != flats_r:
		steer_in = clampf(steer_in + (flats_r - flats_l) * 0.16 * clampf(absf(speed) / 8.0, 0.0, 1.0), -1.0, 1.0)
	var top: float = spec.max_speed * (0.55 + 0.45 * clampf(health / 40.0, 0.0, 1.0)) * (1.0 - 0.12 * (flats_l + flats_r))
	if rough > 0.0 and not spec.get("offroad", false):
		top *= 1.0 - (0.28 if style == "pickup" else 0.5) * rough
	if sim:
		controls = controls.duplicate()
		if driven:
			controls.merge({"throttle": throttle, "steer": steer_in}, true)
		sim.step(delta, controls, top)
		velocity = Vector3(sim.vel.x, 0, sim.vel.y)
		move_and_slide()
		position.y = 0
		_bounce()
		_swing_doors(delta)
		_fade(delta)
		return
	var before := speed
	var heading_before := heading

	# Sous la pluie, le joueur freine moins fort (les autres conducteurs ont levé le pied).
	var brake_k := 1.0 - 0.32 * road_wet if occupied else 1.0
	if throttle > 0.05:
		if speed < -0.2:
			speed += spec.brake * brake_k * throttle * delta
		else:
			speed += spec.accel * throttle * (1.0 - speed / spec.max_speed * 0.6) * delta
	elif throttle < -0.05:
		if speed > 0.2:
			speed += spec.brake * brake_k * throttle * delta
		else:
			speed += spec.reverse_accel * throttle * delta
	else:
		var drag := 2.5 + absf(speed) * 0.08
		speed -= signf(speed) * minf(absf(speed), drag * delta)
	if handbrake:
		# (Un deux-roues couché glisse sur le flanc avant de s'arrêter.)
		speed -= signf(speed) * minf(absf(speed), (9.0 if driven or fallen else 30.0) * delta)
	if absf(roll) > 0.3:
		# Sur deux roues ou couchée : elle frotte et s'arrête.
		speed -= signf(speed) * minf(absf(speed), 14.0 * delta)
	speed = clampf(speed, -spec.max_reverse, maxf(top, absf(before) - 8.0 * delta) if before > top else top)

	# On ne tourne qu'en roulant, un peu moins vite à grande vitesse.
	steer += (steer_in - steer) * minf(1.0, delta * 8.0)
	var grip: float = clampf(absf(speed) / 3.5, 0, 1) * (1.0 - absf(speed) / spec.max_speed * 0.35)
	var boost := 1.6 if handbrake and driven else 1.0
	var turning: float = steer * spec.turn_rate * grip * signf(speed) * boost
	# Le stick montre où aller (PointDrive) : au pas, il tourne très court vers cette direction, jamais sur place.
	turning += CarPhysics.pivot_rate(self, float(controls.get("pivot", 0.0)) * CarPhysics.PIVOT * (1.0 - smoothstep(3.0, 7.0, absf(speed))), speed, turning)
	heading = wrapf(heading + turning * delta, -PI, PI)
	var target_slip := steer * 0.35 if handbrake and driven and absf(speed) > 4 else 0.0
	slip += (target_slip - slip) * minf(1.0, delta * 6.0)
	rotation.y = -heading

	var fwd := forward
	if occupied and road_wet > 0.05 and absf(speed) > 3.0:
		# Route mouillée : le déplacement suit le capot avec retard, la voiture glisse dans le virage.
		if _travel == Vector2.ZERO:
			_travel = fwd
		var k := lerpf(22.0, 2.6, road_wet) * (1.0 + (0.0 if handbrake else 0.6))
		_travel = _travel.lerp(fwd, minf(1.0, delta * k)).normalized()
		var drift := _travel.angle_to(fwd)
		if absf(drift) > 0.08 and absf(drift) > absf(slip):
			slip = drift
		velocity = Vector3(_travel.x, 0, _travel.y) * speed
	else:
		_travel = fwd
		velocity = Vector3(fwd.x, 0, fwd.y) * speed
	if push != Vector2.ZERO:
		# Bousculée : elle ripe sur ses pneus, et tourne un peu sur elle-même.
		velocity += Vector3(push.x, 0, push.y)
		heading = wrapf(heading + push_spin * delta, -PI, PI)
		push = push.move_toward(Vector2.ZERO, 13.0 * delta)
		push_spin *= exp(-3.5 * delta)
		if push == Vector2.ZERO:
			push_spin = 0.0
	move_and_slide()
	position.y = 0
	_bounce()
	if delta > 0.0:
		accel = lerpf(accel, (speed - before) / delta, minf(1.0, delta * 10.0))
		lateral = lerpf(lateral, wrapf(heading - heading_before, -PI, PI) / delta * speed, minf(1.0, delta * 10.0))
	_swing_doors(delta)
	_fade(delta)


func _fade(delta: float) -> void:
	impact = maxf(0.0, impact - delta * 3.0)
	if bubble_time > 0:
		bubble_time -= delta
		if bubble_time <= 0:
			bubble_text = ""


## Une autre voiture la pousse de dv (m/s), touchée au point at (carte).
func shove(dv: Vector2, at: Vector2) -> void:
	if two_wheels and (occupied or not driver.is_empty()) and dv.length() > THROWN_BY:
		thrown = maxf(thrown, dv.length() + 1.0)
	if sim:
		sim.shove(dv, at)
	elif not on_rails:
		push = (push + dv).limit_length(18.0)
		push_spin = clampf(push_spin + (at - pos2).cross(dv) * 0.5 / pow(float(spec.length) * 0.31, 2.0), -3.0, 3.0)


## Réponse au choc : on retire la vitesse qui rentre dans l'obstacle, avec un petit rebond.
func _bounce() -> void:
	var n := Vector2.ZERO
	var other: Vehicle = null
	var at := Vector2.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		n += Vector2(c.get_normal().x, c.get_normal().z)
		at += Vector2(c.get_position().x, c.get_position().z)
		if c.get_collider() is Vehicle:
			other = c.get_collider()
	if get_slide_collision_count() > 0:
		at /= get_slide_collision_count()
	if n.length() < 0.01:
		return
	n = n.normalized()
	if push != Vector2.ZERO and push.dot(n) < 0.0:
		push -= n * push.dot(n)
	if sim:
		_bounce_sim(n, at, other)
		return
	var v := forward * speed
	var vn := v.dot(n)
	if vn < 0:
		var strength := -vn
		var r := v - n * vn * 1.25
		speed = r.dot(forward) * 0.8
		if strength > 2:
			impact = minf(1.0, strength / 12.0)
		if two_wheels and occupied and strength > 5.0:
			thrown = strength
		# Gros choc de côté à pleine vitesse : la voiture part en tonneau.
		var side_hit := absf(n.dot(Vector2(forward.y, -forward.x)))
		if strength > 13.0 and side_hit > 0.6 and not two_wheels:
			push_roll(signf(n.dot(left_side())), (strength - 11.0) * 0.9)
		# Deux voitures de la circulation qui se touchent dans un bouchon : ça frotte, sans rien casser.
		if other and strength < 5.0 and not occupied and not other.occupied:
			return
		damage(strength, at)
		if other:
			other.damage(strength, at)
			# Percutée de côté très fort : l'autre voiture peut basculer.
			var o_side := other.to_local2(other.pos2 + n * -1.0)
			if strength > 14.0 and absf(o_side.y) > 0.6 and not other.two_wheels:
				other.push_roll(signf(o_side.y), (strength - 12.0) * 0.7)
			if occupied:
				other.blame = 30.0
			if other.sim and strength > 2.0:
				# Une voiture de police qui nous tamponne : on encaisse la poussée.
				var m := HANDLING.mass_of(style)
				other.shove(-n * strength * 0.8 * m / (m + HANDLING.mass_of(other.style)), at)


## Deux-roues à moteur : choc (m/s) qui jette le pilote à terre, de face, de côté, ou poussé par une voiture.
const THROWN_FACE := 9.0
const THROWN_SIDE := 14.0
const THROWN_BY := 4.5
## Usure de la voiture du joueur dans un choc (part de l'usure ordinaire).
const WEAR := 0.6


## Le même choc avec la vraie conduite : chacun encaisse selon son poids, et pivote si le coup est de travers.
func _bounce_sim(n: Vector2, at: Vector2, other: Vehicle) -> void:
	var m := HANDLING.mass_of(style)
	var om := HANDLING.mass_of(other.style) if other else 0.0
	if other and other.on_rails:
		om = 0.0
	var before := sim.vel
	var strength := sim.bump(n, at, other.motion if other else Vector2.ZERO, om)
	if two_wheels:
		# De face, on passe par-dessus le guidon ; un mur frotté de côté ne fait que pousser.
		var head_on := absf(n.dot(forward))
		if strength > lerpf(THROWN_SIDE, THROWN_FACE, smoothstep(0.25, 0.8, head_on)):
			thrown = maxf(strength, before.length() * 0.7)
	if strength > 2.0:
		impact = minf(1.0, strength / 12.0)
	# On dérape pour le plaisir : un mur touché en glissant ne doit pas ruiner la partie.
	var wear := 2.0 + (strength - 2.0) * WEAR
	if other and strength > 0.3 and om > 0.0:
		other.shove(-n * strength * 1.15 * m / (m + om), at)
	var side_hit := absf(n.dot(left_side()))
	if strength > 13.0 and side_hit > 0.6:
		push_roll(signf(n.dot(left_side())), (strength - 11.0) * 0.9)
	if other == null:
		damage(wear, at)
		return
	# Entre voitures, la plus légère souffre le plus.
	damage(wear * clampf(2.0 * om / (m + om), 0.4, 1.3) if om > 0.0 else wear, at)
	other.damage(wear * clampf(2.0 * m / (m + om), 0.4, 1.3) if om > 0.0 else wear, at)
	other.blame = 30.0
	var o_side := other.to_local2(other.pos2 - n)
	if strength > 14.0 and absf(o_side.y) > 0.6 and not other.two_wheels and om < m * 2.0:
		other.push_roll(signf(o_side.y), (strength - 12.0) * 0.7)


## Côté conducteur (gauche) : vecteur unitaire.
## Distance pour monter à bord : au centre d'une voiture, le long d'un véhicule long (bus).
func reach(p: Vector2) -> float:
	var half := maxf(0.0, spec.length / 2.0 - 2.35)
	return p.distance_to(pos2 + forward * clampf((p - pos2).dot(forward), -half, half))


func left_side() -> Vector2:
	return Vector2(forward.y, -forward.x)


func right_side() -> Vector2:
	return Vector2(-forward.y, forward.x)


## Deux cercles (avant, arrière) pour les contacts avec les passants.
func contact_circles() -> Array[Vector2]:
	var h: float = spec.length / 2.0 - spec.width / 2.0 + 0.1
	return [pos2 + forward * h, pos2 - forward * h]
