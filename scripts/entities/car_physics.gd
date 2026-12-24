class_name CarPhysics
extends RefCounted
## La conduite du joueur (étape 32). Chaque voiture a un poids, des pneus et des roues motrices :
## l'avant et l'arrière accrochent chacun de leur côté, et lâchent quand on leur en demande trop.
## De là viennent, sans rien d'écrit d'avance, la voiture qui tire tout droit si l'on entre trop vite
## (traction), l'arrière qui part à l'accélérateur (propulsion), le tête-à-queue au frein à main, les
## glissades sous la pluie, sur l'herbe ou le sable. Le caractère de chacune est dans data/handling.gd.
##
## Les voitures de la circulation gardent la conduite simple de Vehicle.drive : elles suivent leur voie.
## Aucun affichage ici : la voiture (Vehicle) et ses vues lisent ces valeurs.

const HANDLING := preload("res://data/handling.gd")
const SUBSTEPS := 4
const GRAVITY := 9.8
## Sauts : la pesanteur tire un peu plus fort que la vraie, ça retombe net.
const FALL := 15.0
## Dérive (rad) au-delà de laquelle la voiture est rattrapée (sauf au frein à main).
const DRIFT_LIMIT := 0.72
## Glissements (rad) où les pneus avant et arrière accrochent le plus.
const PEAK_F := 0.13
const PEAK_R := 0.11
## En dessous (m/s), on se gare : la voiture suit simplement ses roues avant.
const PARKING := 3.0
## Rayon d'inertie (part de la longueur) : plus petit, elle pivote plus vite.
const GYRATION := 0.265

## La ville (sol, pentes) ; null dans les essais : tout est plat et goudronné.
static var world: ZoneWorld

var car: Vehicle
var h: Dictionary
## Vitesse sur la carte et vitesse de rotation (rad/s).
var vel := Vector2.ZERO
var yaw_rate := 0.0
## Angle des roues avant (rad), volant lissé (-1…1).
var wheel_angle := 0.0
var wheel := 0.0
## Boîte : rapport engagé, régime 0 (ralenti) … 1 (zone rouge), temps de passage restant.
var gear := 1
var rpm := 0.0
var shift := 0.0
## Pour les traces, la fumée et les sons : glissement de chaque roue 0…1 (avant g., avant d., arrière g.,
## arrière d.), patinage des roues motrices, roues bloquées au frein à main.
var marks := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var wheelspin := 0.0
var locked := false
## Dérive : angle entre le capot et la trajectoire (rad), et depuis quand on dérape.
var drift := 0.0
var drift_time := 0.0
## Sol sous la voiture.
var surface := "asphalt"
var grip_now := 1.0
## Sauts : hauteur au-dessus du sol, et force de la retombée (m/s, vidée par le jeu).
var air := 0.0
var landed := 0.0
## Dernière retombée (force et numéro), pour la suspension.
var land_force := 0.0
var land_count := 0
## La tôle racle un mur ou une autre voiture : force 0…1 (retombe seule) et point de contact.
var scrape := 0.0
var scrape_at := Vector2.ZERO
var _y := NAN
var _vz := 0.0
## Point le plus haut du saut en cours.
var _peak := 0.0
## Transfert de poids vers l'avant (+ au freinage).
var _transfer := 0.0
var _gas := 0.0
var _last_speed := 0.0
var _last_heading := 0.0
var _ax := 0.0
var _ay := 0.0
var _look := 0


## Demi-tour au pas (rad/s) quand le stick montre où aller…
const PIVOT := 2.7
## … mais jamais sur place : une voiture ne tourne qu'en roulant. Rayon (m) du plus petit cercle, selon sa longueur.
const CIRCLE := 0.52
const CIRCLE_BIKE := 1.25


static func circle(v: Vehicle) -> float:
	return CIRCLE_BIKE if v.two_wheels else float(v.spec.length) * CIRCLE


## Le coup de volant en plus (rad/s) qu'on peut donner à cette vitesse, celui des roues (turning) déjà compté.
static func pivot_rate(v: Vehicle, asked: float, speed: float, turning := 0.0) -> float:
	if asked == 0.0:
		return 0.0
	var way := signf(asked) * (1.0 if speed >= 0.0 else -1.0)
	var room := maxf(0.0, absf(speed) / circle(v) - maxf(0.0, turning * way))
	return way * minf(absf(asked), room)


func _init(v: Vehicle) -> void:
	car = v
	h = HANDLING.of(v.style)
	vel = v.forward * v.speed
	_last_speed = v.speed
	_last_heading = v.heading


## Ce véhicule a-t-il cette conduite ? (les deux-roues, engins et bateaux ont la leur)
static func fits(v: Vehicle) -> bool:
	return HANDLING.CARS.has(v.style)


## Un tour de physique : volant et pédales dans controls. Écrit speed, heading, steer… de la voiture ;
## la voiture se déplace ensuite avec vel et renvoie les chocs à bump().
func step(delta: float, controls: Dictionary, top: float) -> void:
	_sync()
	scrape = maxf(0.0, scrape - delta * 6.0)
	var throttle: float = clampf(controls.get("throttle", 0.0), -1.0, 1.0)
	var steer_in: float = clampf(controls.get("steer", 0.0), -1.0, 1.0)
	# Personne aux commandes (panne, tonneau) : roues freinées.
	var handbrake: bool = controls.get("handbrake", controls.is_empty())
	_look_at_road()
	var fwd := car.forward
	var long := vel.dot(fwd)
	_gearbox(delta, absf(long), throttle, top)
	_steering(delta, steer_in, long, handbrake)
	# L'accélérateur a une course : pas de force pleine en une image (la pédale de frein, elle, mord vite).
	_gas = move_toward(_gas, throttle, delta * (9.0 if absf(throttle) < absf(_gas) or throttle < 0.0 else 5.5))
	if air > 0.05:
		_ax = 0.0
		_ay = 0.0
		for i in 4:
			marks[i] = 0.0
		yaw_rate *= exp(-0.3 * delta)
		car.heading = wrapf(car.heading + yaw_rate * delta, -PI, PI)
	else:
		var before := vel
		var dt := delta / SUBSTEPS
		for i in SUBSTEPS:
			_forces(dt, _gas, handbrake, top)
		var pivot := pivot_rate(car, float(controls.get("pivot", 0.0)) * PIVOT * (1.0 - smoothstep(4.0, 9.5, vel.length())), vel.dot(car.forward), yaw_rate) * delta
		if pivot != 0.0 and not handbrake:
			# Au pas, elle tourne très court vers la direction du stick (PointDrive).
			car.heading = wrapf(car.heading + pivot, -PI, PI)
			vel = vel.rotated(pivot)
		_tyre_marks(delta, handbrake)
		if delta > 0.0:
			var a := (vel - before) / delta
			_ax = a.dot(car.forward)
			_ay = a.dot(car.right_side())
	_vertical(delta)
	_write(delta)


## Le jeu a pu changer la vitesse ou la place de la voiture (choc avec un passant, garage…) : on suit.
func _sync() -> void:
	if absf(angle_difference(_last_heading, car.heading)) > 0.001:
		vel = car.forward * car.speed
		yaw_rate = 0.0
		_y = NAN
	elif absf(car.speed - _last_speed) > 0.0001:
		if car.speed == 0.0:
			vel = Vector2.ZERO
			yaw_rate = 0.0
		else:
			vel += car.forward * (car.speed - _last_speed)


func _look_at_road() -> void:
	if world == null:
		surface = "asphalt"
	else:
		_look -= 1
		if _look <= 0:
			_look = 4
			surface = world.surface_at(car.pos2)
	var s: Dictionary = HANDLING.SURFACES.get(surface, HANDLING.SURFACES.asphalt)
	var loose: float = h.loose
	grip_now = lerpf(float(s.grip), 1.0, loose * 0.75)
	# Pluie : les pneus gardent leur part (wet) ; très vite, l'eau les soulève un peu (aquaplanage).
	var wet := Vehicle.road_wet
	if wet > 0.0:
		var keep: float = h.wet
		keep -= 0.1 * smoothstep(17.0, 28.0, vel.length())
		# La terre et l'herbe détrempées ne perdent pas autant : elles glissaient déjà.
		grip_now *= lerpf(1.0, lerpf(keep, 0.85, 1.0 - float(s.grip)), wet)


## Volant : il a un poids. Il tourne plus lentement sur une voiture lourde, revient plus vite qu'il ne part,
## et l'angle utile diminue avec la vitesse (le stick à fond demande toujours le virage le plus serré que
## les pneus peuvent prendre, un rien de plus : on sent l'avant qui frotte).
func _steering(delta: float, steer_in: float, long: float, handbrake: bool) -> void:
	var rate: float = 6.5 * float(h.response)
	if absf(steer_in) < absf(wheel) or steer_in * wheel < 0.0:
		rate *= 1.6
	wheel = move_toward(wheel, steer_in, delta * rate)
	var base := _wheelbase()
	var lock := 0.78 if base < 4.0 else 0.72
	var s := maxf(absf(long), 0.1)
	var limit := minf(lock, atan(base * float(h.grip) * grip_now * 1.0 / (s * s)) + PEAK_F * 1.15)
	var angle := wheel * limit
	# Contre-braquage : pendant une glissade, les roues avant cherchent d'elles-mêmes la trajectoire.
	if long > 4.0:
		var beta := atan2(vel.dot(car.right_side()), long)
		# (Beaucoup moins quand le joueur braque exprès dans le sens de la glisse : il veut la tenir.)
		var held := clampf(-wheel * signf(beta), 0.0, 1.0)
		var help := float(h.assist) * (1.0 - lerpf(0.55, 0.85, float(h.tail)) * held) * (0.25 if handbrake else 1.0)
		angle += clampf(beta, -0.6, 0.6) * help * smoothstep(0.06, 0.25, absf(beta))
	wheel_angle = clampf(angle, -lock, lock)


func _wheelbase() -> float:
	return float(car.spec.length) * 0.6


## Boîte automatique : le régime suit la vitesse du rapport, retombe au passage du suivant pendant que
## la poussée se coupe un instant (à-coup sur une vieille boîte, presque rien sur une sportive).
func _gearbox(delta: float, s: float, throttle: float, top: float) -> void:
	var n: int = h.gears
	var full: float = car.spec.max_speed
	shift = maxf(0.0, shift - delta)
	var want := 0.0
	if n <= 1:
		gear = 1
		want = s / full
	else:
		var hi := full * _gear_top(gear, n)
		var lo := full * _gear_top(gear - 1, n) if gear > 1 else 0.0
		if gear < n and s > hi * 0.97 and shift <= 0.0:
			gear += 1
			shift = float(h.shift)
			hi = full * _gear_top(gear, n)
		elif gear > 1 and s < lo * 0.78:
			gear -= 1
			hi = full * _gear_top(gear, n)
		want = s / hi
	want = clampf(want + wheelspin * 0.5, 0.0, 1.0)
	if s < 1.5 and throttle > 0.1:
		# Au démarrage, l'embrayage patine : le moteur monte avant la voiture.
		want = maxf(want, throttle * 0.35)
	rpm = lerpf(rpm, want, 1.0 - exp(-(14.0 if want > rpm else 9.0) * delta))


## Vitesse atteinte à la fin d'un rapport (part de la vitesse de pointe) : le premier est court.
static func _gear_top(g: int, n: int) -> float:
	return pow(float(g) / float(n), 0.82)


## Poussée du moteur (m/s²) à cette vitesse.
func _engine(s: float, top: float) -> float:
	var f := clampf(s / maxf(top, 1.0), 0.0, 1.2)
	var a: float = float(car.spec.accel) * (1.0 - f * f * f)
	if int(h.gears) > 1:
		# Creux en bas du régime, pleine force aux trois quarts, un peu moins dans le rouge.
		a *= 0.86 + 0.26 * sin(clampf(rpm, 0.0, 1.0) * 2.3)
		if shift > 0.0:
			a *= 0.2
	else:
		# Électrique : tout, tout de suite.
		a *= 1.0 + 0.25 * (1.0 - smoothstep(0.0, 0.5, f))
	return a


## Accroche d'un pneu selon son glissement x (1 = au mieux) : elle monte, culmine, puis retombe un peu.
static func tyre(x: float, fall := 1.42) -> float:
	return sin(fall * atan(x * tan(PI / 2.0 / fall)))


func _forces(dt: float, gas: float, handbrake: bool, top: float) -> void:
	var fwd := car.forward
	var right := car.right_side()
	var long := vel.dot(fwd)
	var lat := vel.dot(right)
	var mu: float = float(h.grip) * grip_now
	var base := _wheelbase()
	var a := base * 0.48
	var b := base * 0.52
	# Poids sur chaque essieu : il passe à l'avant quand on freine, à l'arrière quand on accélère.
	_transfer = lerpf(_transfer, clampf(-_ax / GRAVITY * 0.075 * float(h.pitch), -0.16, 0.16), minf(1.0, dt * 9.0))
	var cap_f := mu * (0.52 + _transfer)
	var cap_r := mu * (0.48 - _transfer)
	# Sous la pluie, l'arrière lâche le premier (moins sur quatre roues motrices).
	var tail: float = h.tail
	if Vehicle.road_wet > 0.0:
		cap_r *= lerpf(1.0, 0.82 if h.drive == "awd" else (0.74 if h.drive == "fwd" else 0.9), Vehicle.road_wet)
		tail = minf(1.0, tail + 0.3 * Vehicle.road_wet)
	# ——— Le long : moteur, freins, frottements ———
	var push := 0.0
	var brake_f := 0.0
	var brake_r := 0.0
	var brake: float = car.spec.brake
	if gas > 0.02:
		if long < -0.3:
			brake_f = brake * gas * 0.6
			brake_r = brake * gas * 0.4
		else:
			push = _engine(maxf(long, 0.0), top) * gas
			if long > top:
				push = 0.0
	elif gas < -0.02:
		if long > 0.3:
			brake_f = brake * -gas * 0.62
			brake_r = brake * -gas * 0.38
		elif long > -float(car.spec.max_reverse) * 1.25:
			push = float(car.spec.reverse_accel) * gas
	var push_f := 0.0
	var push_r := 0.0
	match String(h.drive):
		"fwd": push_f = push
		"rwd": push_r = push
		_:
			push_f = push * 0.42
			push_r = push * 0.58
	# Les roues motrices ne passent pas plus que leur accroche ; le reste part en fumée. Les roues qui
	# patinent tiennent moins de côté : l'arrière d'une propulsion s'échappe, l'avant d'une traction élargit.
	var use_f := absf(push_f) / maxf(cap_f, 0.1)
	var use_r := absf(push_r) / maxf(cap_r, 0.1)
	wheelspin = lerpf(wheelspin, clampf((maxf(use_f, use_r) - 0.92) * 1.6, 0.0, 1.0) * smoothstep(top * 0.75, 0.0, absf(long)), minf(1.0, dt * 14.0))
	push_f = clampf(push_f, -cap_f * 0.95, cap_f * 0.95)
	push_r = clampf(push_r, -cap_r * 0.95, cap_r * 0.95)
	brake_f = minf(brake_f, cap_f * 0.95)
	brake_r = minf(brake_r, cap_r * 0.9)
	locked = handbrake and absf(long) > 0.5
	if handbrake:
		brake_r = maxf(brake_r, cap_r * (0.42 - 0.2 * tail))
		push_r = 0.0
	var side_f := sqrt(maxf(0.36, 1.0 - pow(minf(1.0, maxf(use_f * 0.8, brake_f / maxf(cap_f, 0.1))), 2.0)))
	var side_r := sqrt(maxf(lerpf(0.72, 0.3, tail), 1.0 - pow(minf(1.0, maxf(use_r * (0.8 + (0.95 if h.drive == "rwd" else 0.6) * tail), brake_r / maxf(cap_r, 0.1) * 0.8)), 2.0)))
	if handbrake:
		side_r = lerpf(0.42, 0.1, tail)
	# ——— De côté : chaque essieu glisse d'un angle, le pneu répond ———
	var s := maxf(absf(long), PARKING)
	var dir := 1.0 if long >= 0.0 else -1.0
	# (Roues braquées à l'arrêt : elles ne poussent la voiture de côté qu'une fois qu'elle roule.)
	var slip_f := atan2(lat + yaw_rate * a, s) - wheel_angle * dir * minf(1.0, absf(long) / PARKING)
	var slip_r := atan2(lat - yaw_rate * b, s)
	var fall := lerpf(1.38, 1.5, Vehicle.road_wet)
	var fy_f := -cap_f * side_f * tyre(slip_f / PEAK_F, fall)
	var fy_r := -cap_r * side_r * tyre(slip_r / PEAK_R, fall + 0.06 * tail)
	var fx := push_f * cos(wheel_angle) + push_r
	var drag := 0.5 + absf(long) * 0.035 + float(HANDLING.SURFACES.get(surface, HANDLING.SURFACES.asphalt).drag) * (1.0 - 0.7 * float(h.loose))
	if absf(gas) < 0.03:
		# Pied levé : le frein moteur (les électriques récupèrent, elles ralentissent plus).
		drag += 2.0 + (1.4 if int(h.gears) == 1 else 0.0)
	var resist := brake_f + brake_r + drag
	if absf(car.roll) > 0.3:
		resist += 14.0
	# Pente : on peine en montée, on prend de l'élan en descente ; à l'arrêt, le frein tient.
	if world != null and world.is_curved(car.pos2) and (absf(long) > 0.6 or absf(gas) > 0.03):
		fx -= world.terrain.slope(car.pos2).dot(fwd) * GRAVITY * 0.55
	var stop := signf(long) * minf(absf(long), resist * dt)
	# Virage serré : les roues avant braquées freinent un peu la voiture ; en glisse, on lui rend une part
	# de sa vitesse pour que le dérapage soit un plaisir et pas une punition.
	var scrub := fy_f * sin(wheel_angle)
	var beta := atan2(lat, maxf(absf(long), 0.5)) if absf(long) > 1.0 else 0.0
	vel += (fwd * (fx - scrub * 0.55) + right * (fy_f * cos(wheel_angle * 0.6) + fy_r)) * dt - fwd * stop
	if absf(beta) > 0.2 and long > 3.0 and (gas > 0.3 or handbrake):
		vel += vel.normalized() * minf(6.5, absf(beta) * 10.0) * dt * (0.4 + 0.8 * tail)
	# ——— Rotation ———
	var gyr := pow(float(car.spec.length) * GYRATION, 2.0) * float(h.inertia)
	var turn := (a * fy_f * cos(wheel_angle * 0.6) - b * fy_r) / gyr
	if absf(beta) > DRIFT_LIMIT and not handbrake and long > 0.0:
		turn += (beta - signf(beta) * DRIFT_LIMIT) * 60.0
	yaw_rate += turn * dt
	yaw_rate *= exp(-lerpf(1.6, 0.6, tail) * dt)
	yaw_rate = clampf(yaw_rate, -5.0, 5.0)
	# Au pas (et en marche arrière), elle suit ses roues sans glisser.
	var park := 1.0 - smoothstep(PARKING * 0.6, PARKING * 1.8, absf(long))
	if long < 0.0:
		park = maxf(park, 0.85)
	if handbrake and vel.length() > 3.0:
		park *= 0.1
	if park > 0.0:
		var k := minf(1.0, park * dt * 26.0)
		yaw_rate = lerpf(yaw_rate, long * tan(wheel_angle) / base, k)
		vel -= right * vel.dot(right) * k
	car.heading = wrapf(car.heading + yaw_rate * dt, -PI, PI)
	if absf(gas) < 0.03 and vel.length() < 0.25:
		vel = Vector2.ZERO
		yaw_rate = 0.0
	drift = beta


## Ce que chaque roue laisse au sol : glissement de côté, patinage, blocage.
func _tyre_marks(delta: float, handbrake: bool) -> void:
	var long := vel.dot(car.forward)
	var lat := vel.dot(car.right_side())
	var a := _wheelbase() * 0.48
	var speedy := smoothstep(2.5, 6.0, vel.length())
	var side_f := smoothstep(PEAK_F * 1.25, PEAK_F * 3.0, absf(atan2(lat + yaw_rate * a, maxf(absf(long), PARKING)) - wheel_angle * (1.0 if long >= 0.0 else -1.0)))
	var side_r := smoothstep(PEAK_R * 1.15, PEAK_R * 2.6, absf(atan2(lat - yaw_rate * a, maxf(absf(long), PARKING))))
	var hard := smoothstep(0.86, 1.0, -_ax / maxf(float(h.grip) * grip_now * 0.9, 1.0)) if _gas < -0.5 else 0.0
	var f := maxf(side_f * 0.8, hard) * speedy
	var r := maxf(maxf(side_r, hard * 0.8), 1.0 if handbrake else 0.0) * speedy
	var spin := wheelspin * smoothstep(0.1, 0.5, _gas)
	if h.drive != "rwd":
		f = maxf(f, spin)
	if h.drive != "fwd":
		r = maxf(r, spin)
	var k := minf(1.0, delta * 18.0)
	for i in 4:
		var flat_mark := 0.7 * speedy if car.flat[i] else 0.0
		marks[i] = lerpf(marks[i], maxf(f if i < 2 else r, flat_mark), k)
	if absf(drift) > 0.2 and long > 5.0:
		drift_time += delta
	else:
		drift_time = 0.0


## Le relief : la voiture suit le sol, et le quitte quand une bosse prise vite se dérobe sous elle.
func _vertical(delta: float) -> void:
	if world == null:
		air = 0.0
		return
	var ground := world.relief_at(car.pos2)
	if is_nan(_y) or absf(_y - ground) > 6.0:
		_y = ground
		_vz = 0.0
		air = 0.0
		return
	var climb := world.terrain.slope(car.pos2).dot(vel) if world.is_curved(car.pos2) else 0.0
	_vz -= FALL * delta
	_y += _vz * delta
	if _y <= ground:
		if _peak > 0.08:
			land_force = climb - _vz
			land_count += 1
			landed = maxf(landed, land_force)
		_y = ground
		_vz = climb
		air = 0.0
		_peak = 0.0
	else:
		air = _y - ground
		_peak = maxf(_peak, air)


func _write(delta: float) -> void:
	car.speed = vel.dot(car.forward)
	_last_speed = car.speed
	_last_heading = car.heading
	car.rotation.y = -car.heading
	car.steer = wheel_angle / 0.5
	car.slip = clampf(-drift, -1.2, 1.2)
	car.accel = lerpf(car.accel, _ax, minf(1.0, delta * 12.0))
	car.lateral = lerpf(car.lateral, _ay, minf(1.0, delta * 12.0))


## Après le déplacement : la voiture a touché quelque chose. normal sort de l'obstacle, at est le point touché.
## other_vel / other_mass : l'autre voiture (0 : un mur). Renvoie la force du choc (m/s perdus).
func bump(normal: Vector2, at: Vector2, other_vel := Vector2.ZERO, other_mass := 0.0) -> float:
	var into := -(vel - other_vel).dot(normal)
	if into <= 0.0:
		return 0.0
	var mass: float = h.mass
	var share := 1.0 if other_mass <= 0.0 else other_mass / (other_mass + mass)
	vel += normal * into * 1.22 * share
	# Elle racle : un peu de vitesse perdue le long du mur, surtout si elle tape fort.
	var along := vel - normal * vel.dot(normal)
	scrape = maxf(scrape, smoothstep(2.0, 14.0, (along - other_vel).length()))
	scrape_at = at
	vel -= along * clampf(0.02 + into * 0.012, 0.0, 0.3)
	# Touchée loin de son centre, elle pivote.
	var arm := at - car.pos2
	var gyr := pow(float(car.spec.length) * GYRATION, 2.0) * float(h.inertia)
	yaw_rate = clampf(yaw_rate + arm.cross(normal) * into * share * 0.42 / gyr, -4.5, 4.5)
	car.speed = vel.dot(car.forward)
	_last_speed = car.speed
	return into


## Poussée venue d'une autre voiture (m/s) au point at.
func shove(dv: Vector2, at: Vector2) -> void:
	vel += dv
	var gyr := pow(float(car.spec.length) * GYRATION, 2.0) * float(h.inertia)
	yaw_rate = clampf(yaw_rate + (at - car.pos2).cross(dv) * 0.5 / gyr, -4.5, 4.5)
	car.speed = vel.dot(car.forward)
	_last_speed = car.speed


## Vitesse au compteur (km/h).
func kmh() -> int:
	return roundi(vel.length() * 3.6)
