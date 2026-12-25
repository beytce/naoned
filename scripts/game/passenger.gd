class_name Passenger
extends RefCounted
## Quelqu'un monte à côté du conducteur, ou en descend (étape 41) : il marche jusqu'à la portière, l'ouvre, s'assoit, la
## referme. Le corps va du trottoir au siège sans jamais disparaître. Sert aux rencontres (auto-stoppeur, marié en
## retard, touriste…) ; une fois assis, on ne garde que son apparence (Vehicle.passenger).

const GESTURES := preload("res://data/gestures.gd")
const SIT := 0.5
const OPEN := 0.3

var g: Node
var npc: Npc
var car: Vehicle
## walk → open → sit → in ; ou open_out → out → on_foot. "lost" : la voiture n'est plus là.
var phase := "walk"
var t := 0.0
## 1 : le passager (par défaut) ; 0 : le conducteur (équipages des secours, étape 41, lot C).
var seat := 1
var _around: Array[Vector2] = []
var _stuck := 0.0
var _look := 0.0
var _turn := Vector2.ZERO
var _turned := Vector2.INF
## Un poteau, un arbre, un banc entre lui et la portière : le point par où il le contourne.
var _by := Vector2.INF
## Depuis combien de temps il ne se rapproche plus de la portière, voiture arrêtée (s).
var late := 0.0
var _least := INF


func _init(game: Node) -> void:
	g = game


static func fits(v: Vehicle) -> bool:
	return is_instance_valid(v) and not v.wrecked and not v.burnt and v.model != null and v.model.has_passenger_seat() and v.passenger.is_empty()


static func spot(v: Vehicle, s := 1) -> Vector2:
	return Gestures.stand(v, s if v.model.has_door(s) else 0)


## n est debout quelque part, v est à l'arrêt (ou presque) : il y va.
func get_in(n: Npc, v: Vehicle, s := 1) -> void:
	seat = s
	npc = n
	car = v
	phase = "walk"
	t = 0.0
	late = 0.0
	_least = INF
	_by = Vector2.INF
	_around = _way(n.pos2)


## Il sort et redevient quelqu'un de la rue ; renvoie son personnage (posé près de la portière).
func get_out(name: String, s := 1) -> Npc:
	seat = s
	var look := car.passenger if s == 1 else car.driver
	if s == 1:
		car.passenger = {}
	else:
		car.driver = {}
		car.ai_controls = {}
	var at: Vector2 = g.world.free_spot(spot(car, s))
	npc = g.npcs.add_worker(at, look, name)
	npc.facing = (at - car.pos2).angle()
	npc.collision_layer = 0
	npc.collision_mask = 0
	npc.model.global_position = Vector3(at.x, g._ground_at(at), at.y)
	phase = "open_out"
	t = 0.0
	_open()
	return npc


## Contourner la voiture si l'on est du mauvais côté.
func _way(from: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a := car.to_local2(from)
	var lat := 1.0 if seat == 1 else -1.0
	var half: float = float(car.spec.width) / 2.0 + 0.5
	if a.y * lat < half - 0.3:
		var nose := (1.0 if a.x > 0.0 else -1.0) * (float(car.spec.length) / 2.0 + 0.6)
		if a.y * lat < -half + 0.3 and absf(a.x) < absf(nose):
			out.append(car.pos2 + Vector2(nose, -half * lat).rotated(car.heading))
		out.append(car.pos2 + Vector2(nose, half * lat).rotated(car.heading))
	out.append(spot(car, seat))
	return out


func _open() -> void:
	if car.model.has_door(seat):
		car.open_door(seat)
		car.doors[seat].time = 3.0
		g.city_audio.play_at("car_door_open", car.pos2, -10.0, g.player.pos2, 26.0)


func step(delta: float) -> void:
	t += delta
	if not is_instance_valid(car) or car.burnt or (npc != null and not is_instance_valid(npc)):
		phase = "lost"
		return
	match phase:
		"walk":
			var goal: Vector2 = _around[0] if _around.size() > 1 else spot(car, seat)
			var to := goal - npc.pos2
			# Une autre voiture en travers (la dépanneuse attelée, un bouchon) : on la contourne aussi.
			_look -= delta
			if _look <= 0.0:
				_look = 0.2
				_turn = Detour.next(g.world, g.vehicles, npc.pos2, goal)
				_turned = goal
			if _by != Vector2.INF and (npc.pos2.distance_to(_by) < 0.25 or _stuck > 0.6):
				_by = Vector2.INF
			elif _by == Vector2.INF and _stuck > 0.35 and to.length() > 0.5:
				_by = _sidestep(_turn if _turned == goal else goal)
				_stuck = 0.0
			var go_to := (_by if _by != Vector2.INF else (_turn if _turned == goal else goal)) - npc.pos2
			if absf(car.speed) > 2.5:
				# Il repart sans lui : il attend.
				npc.vel2 = npc.vel2.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
				_around = _way(npc.pos2)
				_by = Vector2.INF
				_least = INF
				late = 0.0
			else:
				npc.vel2 = npc.vel2.lerp(go_to.normalized() * 3.4, 1.0 - exp(-8.0 * delta))
			if npc.vel2.length() > 0.2:
				npc.facing = rotate_toward(npc.facing, npc.vel2.angle(), 9.0 * delta)
			var was := npc.pos2
			npc.step_move(delta)
			_stuck = _stuck + delta if npc.pos2.distance_to(was) < 0.4 * delta else 0.0
			var far := npc.pos2.distance_to(spot(car, seat)) + 50.0 * _around.size()
			if far < _least - 0.3:
				_least = far
				late = 0.0
			else:
				late += delta
			if late > 6.0 and absf(car.speed) < 1.0 and not npc.seen:
				# Personne ne regarde : il a trouvé un passage.
				npc.pos2 = spot(car, seat)
				_around.assign([npc.pos2])
				to = Vector2.ZERO
			if to.length() < 0.35 or _stuck > 1.2 and to.length() < 2.0:
				if _around.size() > 1:
					_around.pop_front()
				elif absf(car.speed) < 1.0:
					_go("open")
					npc.vel2 = Vector2.ZERO
					npc.collision_layer = 0
					_open()
		"open":
			npc.facing = rotate_toward(npc.facing, (car.pos2 + car.forward * 0.4 - npc.pos2).angle(), 9.0 * delta)
			if t >= OPEN:
				_go("sit")
		"sit":
			if t >= SIT:
				if seat == 1:
					car.passenger = npc.look
				else:
					car.driver = npc.look
				g.npcs.remove(npc)
				npc = null
				_shut()
				_go("in")
		"open_out":
			if t >= OPEN:
				_go("out")
		"out":
			if t >= SIT:
				_shut()
				npc.collision_layer = Npc.LAYER
				npc.collision_mask = 1 | Vehicle.LAYER
				_go("on_foot")


## De quel côté passer ce qui barre le chemin tout droit : le plus court détour en deux lignes droites. On essaie avec
## son propre corps, pour tenir compte aussi de ce que la carte ne connaît pas (poubelle, chaise, quelqu'un).
func _sidestep(goal: Vector2) -> Vector2:
	var best := Vector2.INF
	var least := INF
	for ring: float in [0.8, 1.5, 2.4, 3.4]:
		for i in 16:
			var q := npc.pos2 + Vector2.from_angle(i * TAU / 16.0) * ring
			var way := ring + q.distance_to(goal)
			if way < least and _walkable(npc.pos2, q) and _walkable(q, goal):
				least = way
				best = q
	return best


func _walkable(a: Vector2, b: Vector2) -> bool:
	var from := npc.global_transform
	from.origin += Vector3(a.x - npc.pos2.x, 0.0, a.y - npc.pos2.y)
	return not npc.test_move(from, Vector3(b.x - a.x, 0.0, b.y - a.y))


func _shut() -> void:
	car.model.settle(1.0 if seat == 1 else -1.0, 0.25)
	if car.model.has_door(seat):
		car.close_door(seat)
		car.doors[seat].slam = true


func _go(next: String) -> void:
	phase = next
	t = 0.0


func done() -> bool:
	return phase in ["in", "on_foot", "lost"]


## Après la mise en place des figurines : le trajet du corps entre le sol et le siège.
func draw() -> void:
	if npc == null or not is_instance_valid(npc) or not is_instance_valid(car) or not phase in ["sit", "open_out", "out"]:
		return
	var k := 0.0
	match phase:
		"sit": k = clampf(t / SIT, 0.0, 1.0)
		"open_out": k = 1.0
		"out": k = 1.0 - clampf(t / SIT, 0.0, 1.0)
	npc.model.sit = smoothstep(0.35, 0.9, k)
	var ground := npc.model.global_transform
	var chair := car.model.seat_transform(npc.look)
	# Le siège du passager : le même, de l'autre côté de la voiture.
	var local: Transform3D = car.model.global_transform.affine_inverse() * chair
	if seat == 1:
		local.origin.z = -local.origin.z
	chair = car.model.global_transform * local
	var e := smoothstep(0.0, 1.0, k)
	var via := ground.origin.lerp(chair.origin, 0.5)
	if car.model.has_door(seat):
		var span: Vector3 = car.model.door_span(seat)
		var q := car.pos2 + car.forward * lerpf(span.x, span.y, 0.62) - car.left_side() * (span.z + 0.12) * (1.0 if seat == 1 else -1.0)
		via = Vector3(q.x, lerpf(ground.origin.y, chair.origin.y, 0.35), q.y)
	var out := Gestures._blend(ground, chair, e, Vector3.ZERO)
	out.origin = ground.origin * (1.0 - e) * (1.0 - e) + via * 2.0 * e * (1.0 - e) + chair.origin * e * e
	npc.model.global_transform = out
