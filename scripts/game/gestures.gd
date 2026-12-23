class_name Gestures
extends RefCounted
## Les gestes mis en scène (étape 39, témoin 2) : aller à la portière, l'ouvrir, s'asseoir, la refermer ;
## sortir un conducteur ; descendre ; se tourner vers celui à qui l'on parle ; se faire passer les menottes.
## Une seule action à la fois. Le jeu (crimes, argent, qui conduit) reste dans game.gd : ici, l'ordre et le
## temps des mouvements. step : à chaque tour de jeu ; draw : à chaque image, après la pose du joueur.
## Durées : data/gestures.gd.

const DATA := preload("res://data/gestures.gd")

var g: Node
var p: Player

## Ce qui se fait : "" rien, "board" monter, "leave" descendre, "cuffs" arrestation.
var what := ""
var phase := ""
var t := 0.0
var car: Vehicle
var side := 0
var _path: Array[Vector2] = []
var _quick := false
var _on_way := 0.0
## Conducteur à sortir de son siège ({} : personne), vitre à casser, et peut-on encore renoncer.
var _victim_look := {}
var _smash := false
var _sure := false
## Le stick au moment de l'appui : tant qu'on le tient dans ce sens, ce n'est pas renoncer.
var _stick := Vector2.ZERO
var _from := Transform3D.IDENTITY
var _seat_local := Transform3D.IDENTITY
var _pulled: Npc
var _pulled_from := Transform3D.IDENTITY
var _pull_t := -1.0
## Saut d'un véhicule en marche : le corps rejoint le sol plus vite.
var _out_time := 0.27
var _officer: Npc
var _officer_from := Vector2.ZERO
var _cuff_t := 0.0
var _clicked := false
## Conversation en cours : avec qui, ce qui s'ouvre quand on s'est tourné, et depuis quand.
var _with: Npc
var _then: Callable
var _talk_t := -1.0


func _init(game: Node) -> void:
	g = game
	p = game.player


## Le joueur est pris par un geste : il ne marche pas, ne frappe pas.
func busy() -> bool:
	return what != ""


## Le véhicule obéit-il au joueur ? (Non tant que la portière n'est pas refermée, ou qu'on en sort.)
func holds(v: Vehicle) -> bool:
	return v == car and (what == "board" or what == "leave")


## Pas de silhouette à travers la carrosserie pendant qu'il s'assoit.
func plain() -> bool:
	return what != ""


func _acts() -> FigureActs:
	return p.model.gestures()


func _time(k: String) -> float:
	return float((DATA.BOARD_CHASED if _quick else DATA.BOARD)[k])


# ————————————————————————— Monter —————————————————————————

## Va à la portière la plus proche et monte. victim : apparence du conducteur à sortir ; smash : vitre à
## casser ; sure : déjà payé ou déjà commis, on ne renonce plus.
func board(v: Vehicle, victim := {}, smash := false, sure := false) -> void:
	if g.heists.touch():
		g._enter(v)
		return
	stop()
	what = "board"
	car = v
	_quick = g.police.stars > 0
	_victim_look = victim
	_smash = smash and v.model.has_window(0)
	_sure = sure or not victim.is_empty()
	_stick = Controls.move()
	_seat_local = v.model.global_transform.affine_inverse() * v.model.seat_transform(p.look)
	p.acting = true
	p.vel2 = Vector2.ZERO
	if v is Boat:
		_leap_aboard()
		return
	_choose_side()
	_go("walk")


## Sur l'eau, pas de portière : d'un bond, du quai (ou de l'eau) jusqu'à la barre.
func _leap_aboard() -> void:
	_path = []
	_sure = true
	side = 0 if car.to_local2(p.pos2).y < 0.0 else 1
	var seat := car.model.global_transform * _seat_local
	var gap := Vector2(seat.origin.x, seat.origin.z).distance_to(p.pos2)
	_leap_time(gap)
	p.facing = lerp_angle(p.facing, (car.pos2 - p.pos2).angle(), 1.0)
	p.model.hands().begin("leap", Vector3.INF, Callable(), 0.0, _leap)
	_go("sit")
	_sit_now()


## Durées du saut en cours : [appui, saut, réception].
var _leap: Array = DATA.TASK.leap


func _leap_time(gap: float) -> void:
	var d: Array = DATA.TASK.leap
	_leap = [d[0], clampf(gap / DATA.LEAP_SPEED, d[1], DATA.LEAP_MAX), d[2]]


## Entre le quai et le pont : il n'est ni dans l'eau, ni à terre.
func afloat() -> bool:
	return is_instance_valid(car) and car is Boat and (what == "board" or what == "leave")


## Durée du trajet du corps jusqu'au siège.
func _sit_time() -> float:
	if car is Boat:
		return _leap[0] + _leap[1]
	return _time("sit") if car.model.has_door(side) else DATA.STRADDLE


## Où en est le corps entre le sol et le siège (0 … 1) : sur un bateau, il prend d'abord son élan.
func _way_there(from_seat := false) -> float:
	if car is Boat:
		return clampf((t - float(_leap[0])) / float(_leap[1]), 0.0, 1.0)
	return clampf(t / (_out_time if from_seat else _sit_time()), 0.0, 1.0)


## La coque prend son poids, l'eau clapote.
func _rock(v: Vehicle, weight: float) -> void:
	v.model.settle(-1.0 if side == 0 else 1.0, weight)
	var rail: Vector2 = v.pos2 + (v.left_side() if side == 0 else -v.left_side()) * float(v.spec.width) * 0.5
	g.effects.droplets(rail, Terrain.WATER, 0.3)
	g.sound.play("boat_step", -9.0, 0.08)
	Controls.rumble(0.25, 0.0, 0.08)


## Côté le plus proche où l'on peut se tenir ; à défaut, on grimpe de là où l'on est.
func _choose_side() -> void:
	var best := INF
	_path = []
	side = 0
	for s: int in ([0, 1] if car.model.has_door(1) or not car.model.has_door(0) else [0]):
		var at := stand(car, s)
		if g.world.blocked(at, 0.3):
			continue
		var way := _way(p.pos2, s)
		var len := 0.0
		var from := p.pos2
		var free := true
		for q in way:
			len += from.distance_to(q)
			free = free and g.world.clear_path(from, q, 0.2)
			from = q
		if free and len < best:
			best = len
			side = s
			_path = way
	_on_way = maxf(DATA.TO_DOOR, best / DATA.TO_DOOR_MAX) if best < INF else 0.0


## Où l'on se tient pour ouvrir : derrière le bord de la portière, hors de son chemin.
static func stand(v: Vehicle, s: int) -> Vector2:
	var out := v.left_side() if s == 0 else -v.left_side()
	if v.model.has_door(s):
		var span: Vector3 = v.model.door_span(s)
		return v.pos2 + v.forward * (span.y - 0.34) + out * (span.z + 0.52)
	return v.pos2 + v.forward * v.model.seat_x() + out * (float(v.spec.width) / 2.0 + 0.5)


## Chemin jusqu'à ce côté : tout droit, ou en contournant un coin de la voiture.
func _way(from: Vector2, s: int) -> Array[Vector2]:
	var to := stand(car, s)
	var out: Array[Vector2] = []
	if not car.two_wheels:
		var a := car.to_local2(from)
		var lat := -1.0 if s == 0 else 1.0
		var half: float = car.spec.width / 2.0 + 0.45
		if a.y * lat < half - 0.3:
			var nose: float = signf(a.x) * (float(car.spec.length) / 2.0 + 0.45)
			if a.y * lat < -half + 0.3 and absf(a.x) < absf(nose):
				out.append(car.pos2 + Vector2(nose, -half * lat).rotated(car.heading))
			out.append(car.pos2 + Vector2(nose, half * lat).rotated(car.heading))
	out.append(to)
	return out


func _go(next: String) -> void:
	phase = next
	t = 0.0


## Plus rien en cours. Le joueur reste où il est.
func stop() -> void:
	if what == "":
		return
	var a := _acts()
	a.goal_l = Vector3.INF
	a.goal_r = Vector3.INF
	a.seat = 0.0
	a.duck = 0.0
	a.elbow = 0.0
	if what == "cuffs":
		a.raised = 0.0
		a.cuffed = 0.0
		if is_instance_valid(_officer):
			_officer.remove_meta("cuffing")
			_officer.model.gestures().goal_l = Vector3.INF
			_officer.model.gestures().goal_r = Vector3.INF
		_officer = null
	if p.model.shadow:
		p.model.shadow.visible = true
	if is_instance_valid(car) and car.model:
		# Lâché avant d'être en selle, un vélo relevé retombe.
		car.model.lifted = false
	p.acting = false
	what = ""
	phase = ""
	car = null


## Il renonce (ou il est touché) avant d'être assis.
func _give_up() -> void:
	var v := car
	if not _victim_look.is_empty():
		_pull_out()
	stop()
	if v and v.model.has_door(side):
		v.close_door(side)


func step(delta: float) -> void:
	if _pull_t >= 0.0:
		_pull_t += delta
		if _pull_t > 0.24:
			_pull_t = -1.0
	_talk_step(delta)
	if what == "":
		return
	if what != "cuffs" or g._lying < 0.15:
		t += delta
	match what:
		"board": _board_step(delta)
		"leave": _leave_step()
		"cuffs": _cuff_step(delta)


func _board_step(delta: float) -> void:
	if not is_instance_valid(car) or not p.alive or p.stun_time > 0.0 or p.air > 0.0 or g._busted >= 0.0 or car.burnt:
		if phase in ["close"]:
			stop()
		else:
			_give_up()
		return
	if phase in ["walk", "open", "raise"] and not _sure:
		# Pousser le stick ailleurs après l'appui : il renonce.
		var s := Controls.move()
		if s.length() < 0.3:
			_stick = Vector2.ZERO
		elif _stick.length() < 0.3 or absf(_stick.angle_to(s)) > 1.0:
			_give_up()
			return
	var doors: bool = car.model.has_door(side) and not car.doors[side].lost
	var a := _acts()
	match phase:
		"walk":
			_walk_on(delta)
			if doors and (_path.is_empty() or p.pos2.distance_to(_path[-1]) < 0.7):
				_hand(a, car.model.door_point(side, 0.88, 0.55, 0.03))
			if _path.is_empty():
				p.vel2 = Vector2.ZERO
				_go("smash" if _smash else ("open" if doors else ("pull" if not _victim_look.is_empty() else ("raise" if car.two_wheels and car.fallen else "sit"))))
				if phase == "raise":
					car.model.lifted = true
					p.model.hands().begin("raise", Vector3.INF, Callable(), 0.0, [0.06, DATA.RAISE * (0.75 if _quick else 1.0) - 0.06, 0.1])
					g.sound.play("cupboard", -16.0, 0.08)
				if phase == "open":
					_open_now(_time("open"))
				elif phase == "pull":
					_pull_out()
				elif phase == "sit":
					_sit_now()
		"raise":
			_face((car.pos2 - p.pos2).angle(), delta)
			if t >= DATA.RAISE * (0.75 if _quick else 1.0):
				_go("sit")
				_sit_now()
		"smash":
			a.goal_l = Vector3.INF
			a.goal_r = Vector3.INF
			var whole: float = DATA.ELBOW[0] + DATA.ELBOW[1]
			_face((car.pos2 - p.pos2).angle(), delta)
			a.elbow = maxf(0.001, 1.0 - t / whole)
			if t >= DATA.ELBOW[0] and car.model.has_window(side):
				car.model.smash_window(side)
				var at: Vector3 = car.model.door_point(side, 0.55, 0.85)
				g.effects.glass(Vector2(at.x, at.z), at.y - 1.0)
				g.sound.play("glass_break", -8.0, 0.05)
				Controls.rumble(0.3, 0.6, 0.1)
			if t >= whole:
				a.elbow = 0.0
				_go("open")
				_open_now(_time("open"))
		"open":
			_face((car.pos2 + car.forward * 0.4 - p.pos2).angle(), delta)
			_hand(a, car.model.door_point(side, 0.88, 0.55, 0.03))
			if t >= _time("open"):
				if _victim_look.is_empty():
					_go("sit")
					_sit_now()
				else:
					_go("pull")
					_pull_out()
		"pull":
			_face((car.pos2 + car.forward * 0.3 - p.pos2).angle(), delta)
			if is_instance_valid(_pulled):
				var at: Vector3 = _pulled.model.global_position + Vector3(0, 0.95, 0)
				a.goal_l = at + Vector3(car.forward.x, 0, car.forward.y) * 0.12
				a.goal_r = at - Vector3(car.forward.x, 0, car.forward.y) * 0.12
			if t >= DATA.PULL * (0.72 if _quick else 1.0):
				_go("sit")
				_sit_now()
		"sit":
			var dur := _sit_time()
			var k := _way_there()
			# La vue glisse avec lui vers la voiture.
			p.pos2 = _stood.lerp(car.pos2, smoothstep(0.0, 1.0, k))
			_sit_pose(a, k)
			if doors and k > 0.45:
				# Il tire la portière derrière lui.
				_shut(_time("close") + dur * 0.4)
			if t >= dur:
				a.seat = 0.0
				a.duck = 0.0
				if p.model.shadow:
					p.model.shadow.visible = true
				var v := car
				g._enter(v)
				if v is Boat:
					_rock(v, 0.5)
				else:
					v.model.settle(-1.0 if side == 0 else 1.0)
				if not doors:
					stop()
				else:
					_go("close")
		"close":
			var d := car.model.driver_figure()
			if d and side == 0:
				d.gestures().goal_l = car.model.door_point(side, 0.7, 0.5, -0.05) if t < _time("close") * 0.8 else Vector3.INF
			if t >= _time("close"):
				if d and d.acts:
					d.acts.goal_l = Vector3.INF
				stop()


var _stood := Vector2.ZERO
var _shutting := false


func _sit_now() -> void:
	_stood = p.pos2
	_shutting = false
	_from = p.model.global_transform
	_from.origin.y -= p.model.position.y - g._floor_y
	var a := _acts()
	a.goal_l = Vector3.INF
	a.goal_r = Vector3.INF
	if p.model.shadow:
		p.model.shadow.visible = false


func _sit_pose(a: FigureActs, k: float) -> void:
	var low: bool = car.model.has_door(side) and not car.model.is_open()
	a.duck = sin(clampf(k * 1.15, 0.0, 1.0) * PI) if low else 0.0
	a.seat = smoothstep(0.3, 0.9, k) if car.model.sits() else 0.0


func _open_now(time: float) -> void:
	car.open_door(side)
	car.doors[side].time = maxf(1.0, time * 3.0)
	car.doors[side].rate = Vehicle.DOOR_OPEN / maxf(0.05, time - 0.03)
	g.sound.play("car_door_open", -9.0, 0.06)


func _shut(time: float) -> void:
	if _shutting:
		return
	_shutting = true
	car.close_door(side)
	car.doors[side].rate = Vehicle.DOOR_OPEN / maxf(0.05, time * 0.85)
	car.doors[side].slam = true


func _hand(a: FigureActs, at: Vector3) -> void:
	# Portière gauche : la charnière est à sa gauche, il l'ouvre de la main gauche ; à droite, l'inverse.
	if side == 0:
		a.goal_l = at
	else:
		a.goal_r = at


func _face(to: float, delta: float) -> void:
	p.facing = lerp_angle(p.facing, to, 1.0 - exp(-22.0 * delta))


func _walk_on(delta: float) -> void:
	if _path.is_empty():
		return
	var left := _on_way * delta
	var dir := Vector2.ZERO
	var from := p.pos2
	while left > 0.0 and not _path.is_empty():
		var d := from.distance_to(_path[0])
		dir = (_path[0] - from).normalized() if d > 0.01 else dir
		if d <= left:
			from = _path.pop_front()
			left -= d
		else:
			from = from.move_toward(_path[0], left)
			left = 0.0
	p.pos2 = from
	p.vel2 = dir * _on_way
	if dir != Vector2.ZERO:
		_face(dir.angle(), delta)


## Le conducteur est tiré de son siège : il tombe à côté, puis s'enfuit en criant.
func _pull_out() -> void:
	var out := car.left_side() if side == 0 else -car.left_side()
	var spot := p.pos2 + out * 0.75 - car.forward * 1.05
	if g.world.blocked(spot, 0.35):
		spot = g._door_spot(car)
	var d := car.model.driver_figure()
	_pulled_from = d.global_transform if d else p.model.global_transform
	_pulled = g._driver_out(car, spot, _victim_look)
	_victim_look = {}
	_pull_t = 0.0


# ————————————————————————— Descendre —————————————————————————

func leave() -> void:
	var v := p.vehicle
	if v == null:
		g._exit_vehicle()
		return
	stop()
	car = v
	_quick = g.police.stars > 0
	_stick = Controls.move()
	var spot: Vector2 = g._door_spot(v)
	side = 0 if v.to_local2(spot).y < 0.0 else 1
	if v is Boat:
		what = "leave"
		p.acting = true
		_leap_ashore()
		return
	_seat_local = v.model.global_transform.affine_inverse() * v.model.seat_transform(p.look)
	what = "leave"
	p.acting = true
	if absf(v.speed) > 3.0:
		# En marche : il saute et roule sur lui-même.
		_out(true)
		return
	if v.model.has_door(side) and not v.doors[side].lost and not v.overturned:
		_go("open")
		_open_now(DATA.LEAVE.open)
	else:
		_out(false)


func _out(jump: bool) -> void:
	var v := car
	var speed := v.motion
	var doors: bool = v.model.has_door(side)
	var at := stand(v, side)
	if doors and jump:
		v.open_door(side)
	g._exit_vehicle()
	v.model.settle(-0.6 if side == 0 else 0.6, -0.26)
	if not jump and not g.world.blocked(at, 0.3) and side_is_near(at):
		p.pos2 = at
	_stood = p.pos2
	_out_time = 0.12 if jump else float(DATA.LEAVE.out)
	if jump:
		p.start_roll((p.pos2 - v.pos2).normalized() + speed.normalized() * 0.9)
	p.facing = (p.pos2 - v.pos2).angle() if jump or not doors else (v.pos2 + v.forward * 0.8 - p.pos2).angle()
	car = v
	what = "leave"
	p.acting = not jump
	_go("out")
	if p.model.shadow:
		p.model.shadow.visible = false


## Il quitte la barre d'un bond : sur le quai s'il y en a un, sinon à l'eau.
func _leap_ashore() -> void:
	var v := car
	_seat_local = v.model.global_transform.affine_inverse() * v.model.seat_transform(p.look)
	var seat := v.model.global_transform * _seat_local
	g._exit_vehicle()
	car = v
	_leap_time(Vector2(seat.origin.x, seat.origin.z).distance_to(p.pos2))
	_stood = p.pos2
	_out_time = _leap[0] + _leap[1]
	p.model.hands().begin("leap", Vector3.INF, Callable(), 0.0, _leap)
	_go("out")
	_rock(v, 0.4)
	if p.model.shadow:
		p.model.shadow.visible = false


func side_is_near(at: Vector2) -> bool:
	return at.distance_to(p.pos2) < 2.4


func _leave_step() -> void:
	if not is_instance_valid(car) or (phase != "open" and not p.alive):
		stop()
		return
	var a := _acts()
	match phase:
		"open":
			if p.vehicle != car:
				stop()
				return
			var d := car.model.driver_figure()
			if d and side == 0:
				d.gestures().goal_l = car.model.door_point(side, 0.7, 0.5, -0.05)
			if t >= DATA.LEAVE.open:
				_out(false)
		"out":
			_sit_pose(a, 1.0 - _way_there(true))
			if t >= _out_time:
				a.seat = 0.0
				a.duck = 0.0
				if p.model.shadow:
					p.model.shadow.visible = true
				if car is Boat:
					var sea: bool = g.world.is_sea(p.pos2)
					stop()
					if not sea:
						g.effects.dust(p.pos2, g._ground_at(p.pos2))
						g.sound.play("body_fall", -20.0, 0.1)
					return
				var doors: bool = car.model.has_door(side) and not car.doors[side].lost
				# En fuite, ou s'il part déjà : la portière reste ouverte derrière lui.
				if not doors or not p.acting or g.police.stars > 0 or Controls.move().length() > 0.3 or p.stun_time > 0.0:
					stop()
				else:
					_go("shut")
		"shut":
			_hand(a, car.model.door_point(side, 0.88, 0.6, 0.03))
			_shutting = _shutting and t > 0.05
			if t > 0.04:
				_shut(DATA.LEAVE.close)
			if t >= DATA.LEAVE.close or Controls.move().length() > 0.3:
				stop()


# ————————————————————————— Arrestation —————————————————————————

## Mains en l'air ; l'agent le plus proche passe derrière lui et lui met les menottes.
func cuffs() -> void:
	stop()
	what = "cuffs"
	phase = "up"
	t = 0.0
	_clicked = false
	p.acting = true
	p.vel2 = Vector2.ZERO
	# De profil pour la caméra : on voit les deux.
	var east := Vector2.RIGHT.dot(Vector2.from_angle(p.facing)) >= 0.0
	_officer = null
	var bd := 9.0
	for o: Npc in g.police.officers():
		if o.state != Npc.State.KNOCKED and o.alive and o.visible and o.pos2.distance_to(p.pos2) < bd:
			bd = o.pos2.distance_to(p.pos2)
			_officer = o
	if _officer:
		# Dos à l'agent, il a moins de chemin à faire.
		east = _officer.pos2.x < p.pos2.x
		if g.world.blocked(p.pos2 + Vector2(-APART if east else APART, 0), 0.25):
			east = not east
		_officer_from = _officer.pos2
		_officer.set_meta("cuffing", true)
	p.facing = lerp_angle(p.facing, 0.0 if east else PI, 0.0)
	_cuff_t = 0.0 if east else PI


## Arrêté au volant : l'agent le tire dehors (à appeler avant qu'il ne quitte la voiture).
func yanked() -> void:
	var d := p.vehicle.model.driver_figure()
	if d:
		_yank = d.global_transform


var _yank := Transform3D(Basis(), Vector3.INF)


## Distance entre les deux corps : leurs grosses têtes ne se touchent pas.
const APART := 0.95


func _cuff_step(delta: float) -> void:
	var a := _acts()
	_face(_cuff_t, delta)
	var down: float = DATA.HANDS_UP + DATA.BEHIND
	a.raised = smoothstep(0.0, DATA.HANDS_UP, t) * (1.0 - smoothstep(down, down + 0.22, t))
	a.cuffed = smoothstep(down + 0.04, down + 0.28, t)
	p.model.vital().feel("fear")
	if t >= DATA.CUFF_CLICK and not _clicked:
		_clicked = true
		g.sound.play("cuffs", -6.0)
		Controls.rumble(0.5, 0.2, 0.12)
	if not is_instance_valid(_officer):
		return
	var back := -Vector2.from_angle(_cuff_t)
	var goal := p.pos2 + back * APART
	var k := smoothstep(0.0, down, t)
	# Il le contourne au lieu de lui passer à travers.
	var straight := _officer_from.lerp(goal, k)
	var off := straight - p.pos2
	if off.length() < APART:
		var way := off.normalized() if off.length() > 0.05 else back.orthogonal()
		straight = p.pos2 + way * APART
	straight = _officer.pos2.move_toward(straight, 4.5 * delta)
	var moved := straight - _officer.pos2
	_officer.pos2 = straight
	_officer.vel2 = moved / maxf(delta, 0.001) if k < 0.98 else Vector2.ZERO
	_officer.facing = lerp_angle(_officer.facing, (p.pos2 - straight).angle() if k > 0.55 or moved.length() < 0.004 else moved.angle(), 1.0 - exp(-14.0 * delta))
	var oa := _officer.model.gestures()
	if t > down + 0.05:
		var wrist: Vector3 = p.model.body.global_transform * Vector3(-0.21, 0.43, 0)
		oa.goal_l = wrist - Vector3(0, 0, 0.06)
		oa.goal_r = wrist + Vector3(0, 0, 0.06)


# ————————————————————————— Portes —————————————————————————

## Devant une porte de boutique : on est doucement ramené vers le milieu, et en marchant on ralentit un peu,
## le temps de la pousser. dir : la direction demandée ; renvoie celle qu'il suit.
func guide(dir: Vector2) -> Vector2:
	if dir.length() < 0.3 or p.vehicle or p.jumping or Controls.running():
		return dir
	var d: Dictionary = g._shop_doors.facing_door(p.pos2, dir.normalized())
	if d.is_empty():
		return dir
	var along: Vector2 = (d.out as Vector2).orthogonal()
	var rel: Vector2 = d.gap - p.pos2
	var out := dir + along * clampf(rel.dot(along) * 2.0, -DATA.DOOR_GUIDE, DATA.DOOR_GUIDE)
	return out * (DATA.DOOR_PACE if absf(rel.dot(d.out)) < 1.0 else 1.0)


# ————————————————————————— Parler —————————————————————————

## Le joueur s'adresse à quelqu'un : ils se tournent l'un vers l'autre ; then : ce qui s'ouvre ensuite.
func talk(n: Npc, then := Callable()) -> void:
	_with = n
	_then = then
	_talk_t = 0.0
	n.turn_to = p.pos2
	_acts().say(n.id_number())


func _talk_step(delta: float) -> void:
	if _talk_t < 0.0:
		return
	_talk_t += delta
	var there: bool = is_instance_valid(_with) and _with.alive and not _with.busy() and p.vehicle == null and p.alive and not busy()
	if not there:
		_talk_t = -1.0
		_acts().listening = false
		return
	var gap := _with.pos2.distance_to(p.pos2)
	if p.vel2.length() < 0.5:
		var to := (_with.pos2 - p.pos2).angle()
		p.facing = rotate_toward(p.facing, to, PI / DATA.TURN * delta)
	_acts().listening = gap < 2.6 and _talk_t > DATA.TALK
	if _then.is_valid() and _talk_t >= DATA.TURN:
		var f := _then
		_then = Callable()
		f.call()
	if gap > 2.6 or _talk_t > 5.0:
		if gap > 2.6 and gap < 6.0 and _talk_t < 5.0:
			# Un petit salut en partant.
			_with.model.gestures().bye()
			if p.weapon == "fists":
				_acts().bye()
		_acts().listening = false
		_talk_t = -1.0


# ————————————————————————— À l'écran —————————————————————————

## Après la pose du joueur : pendant qu'il s'assoit ou se relève, son corps va du sol au siège.
func draw() -> void:
	if _pull_t >= 0.0 and is_instance_valid(_pulled):
		var k := smoothstep(0.0, 0.24, _pull_t)
		_pulled.model.global_transform = _blend(_pulled_from, _pulled.model.global_transform, k, Vector3(0, 0.25 * sin(k * PI), 0))
	if what == "cuffs" and _yank.origin != Vector3.INF:
		if t < 0.26:
			p.model.global_transform = _blend(_yank, p.model.global_transform, smoothstep(0.0, 0.26, t), Vector3.ZERO)
		else:
			_yank.origin = Vector3.INF
	if what == "" or not is_instance_valid(car):
		return
	if phase == "sit":
		_place(_from, _way_there())
	elif phase == "out":
		_place(p.model.global_transform, 1.0 - _way_there(true))


## k : 0 debout à côté, 1 assis. Le corps passe par l'ouverture, pas à travers la tôle.
func _place(ground: Transform3D, k: float) -> void:
	var seat: Transform3D = car.model.global_transform * _seat_local
	var e := smoothstep(0.0, 1.0, k)
	var via := ground.origin.lerp(seat.origin, 0.5)
	if car.model.has_door(side):
		var span: Vector3 = car.model.door_span(side)
		var q := car.pos2 + car.forward * lerpf(span.x, span.y, 0.62) + (car.left_side() if side == 0 else -car.left_side()) * (span.z + 0.12)
		via = Vector3(q.x, lerpf(ground.origin.y, seat.origin.y, 0.35), q.y)
	elif car is Boat:
		# Par le flanc, à hauteur de la barre : jamais à travers la cabine, d'où que l'on parte.
		var out_to := car.left_side() if side == 0 else -car.left_side()
		var rail := Vector2(seat.origin.x, seat.origin.z) + out_to * (float(car.spec.width) * 0.5 + 0.6)
		via = Vector3(rail.x, maxf(ground.origin.y, seat.origin.y) + 1.1, rail.y)
	else:
		via.y = maxf(ground.origin.y, seat.origin.y) + 0.3
	var out := _blend(ground, seat, e, Vector3.ZERO)
	out.origin = ground.origin * (1.0 - e) * (1.0 - e) + via * 2.0 * e * (1.0 - e) + seat.origin * e * e
	p.model.global_transform = out


static func _blend(a: Transform3D, b: Transform3D, k: float, lift: Vector3) -> Transform3D:
	var qa := a.basis.orthonormalized().get_rotation_quaternion()
	var qb := b.basis.orthonormalized().get_rotation_quaternion()
	var s := a.basis.get_scale().lerp(b.basis.get_scale(), k)
	return Transform3D(Basis(qa.slerp(qb, k)).scaled_local(s), a.origin.lerp(b.origin, k) + lift)
