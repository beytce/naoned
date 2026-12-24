class_name Railway
extends GrandPlace
## La Crémaillère de Calisson (étape 41) : un petit train à vapeur qui va et vient entre la gare et le plateau des Lavandes.
## On y monte pour trois euros, on s'assoit, on regarde passer la campagne ; des voyageurs montent et descendent, le chef de
## gare siffle, les barrières tombent devant lui. Il freine s'il voit quelqu'un sur la voie, et pousse ce qui y reste.
## Tout se règle dans data/rail.gd ; le train à l'écran : TrainView.

const R := preload("res://data/rail.gd")
## Autour du train, d'un quai ou d'un passage à niveau, dans ce rayon : il y a du monde, et l'on s'y cogne.
const NEAR := 105.0

var rails: RailLine
var view: TrainView
## Place de la locomotive (m depuis le bas), vitesse, sens (1 : il monte), et la même place au tour précédent.
var pos := 0.0
var v := 0.0
var up := 1
var _was := 0.0
var run := 0.0
## Arrêt où il est (state « stop ») ou vers lequel il roule (« run »).
var state := "stop"
var stop := 0
var left := 0.0
## Le joueur à bord : {car, seat, path, phase : "on", "ride", "off"} ; {} : à terre.
var me := {}
## La longue-vue : {at, look} ; {} : personne n'y regarde.
var scope := {}
var riders: Array[Dictionary] = []
var chief: Npc
var driver: Npc
var _bodies: Array[AnimatableBody3D] = []
var _posts: StaticBody3D
var _gates: Array = []
var _roll: AudioStreamPlayer
var _bell_loop: AudioStreamPlayer
var _chuff := 0.0
var _smoke := 0.0
var _whistled := false
var _blocked := 0.0
var _hit := {}
var _asleep := false
var _ripple := 0.0
var _said := 0.0
var _mask: ColorRect
var _open := 0.0


func _init(places: Object) -> void:
	super(places, "")
	id = "gare"
	rails = g.world.rail
	if rails == null:
		return
	pos = stop_s(0)
	_was = pos
	left = float(R.STOPS[0].wait)
	for gate in rails.gates:
		_gates.append({"drop": 0.0, "ring": 0.0, "bent": [], "yaw": []})
		for k in gate.arms.size():
			_gates[-1].bent.append(0.0)
			_gates[-1].yaw.append(0.0)


func hook() -> void:
	if rails == null:
		return
	view = TrainView.new()
	g.add_child(view)
	view.build(side, rails, g._decor.decor_material(), g._decor.held_material())
	# On ne traverse ni les voitures du train, ni les pieds des barrières.
	for c: Dictionary in R.CARS:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 0
		b.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(c.half) * 2.0 - 0.1, 2.4, R.WIDTH * 2.0 - 0.15)
		shape.shape = box
		shape.position.y = 1.2
		b.add_child(shape)
		g.add_child(b)
		_bodies.append(b)
	_posts = StaticBody3D.new()
	for gate: Dictionary in rails.gates:
		for arm: Dictionary in gate.arms:
			var shape := CollisionShape3D.new()
			var tube := CylinderShape3D.new()
			tube.radius = 0.3
			tube.height = 2.4
			shape.shape = tube
			shape.position = Vector3(arm.post.x, 1.2, arm.post.y)
			_posts.add_child(shape)
	_posts.collision_mask = 0
	g.add_child(_posts)


func stop_s(i: int) -> float:
	var q := float(R.STOPS[i].s)
	return q if q >= 0.0 else rails.length + q


func inside() -> bool:
	return false


# ————————————————————————— Le train —————————————————————————

func front() -> float:
	return pos + float(R.CARS[-1].at) + float(R.CARS[-1].half) if up > 0 else pos - float(R.CARS[0].half)


func physics(delta: float) -> void:
	if rails == null or view == null:
		return
	_was = pos
	_drive(delta)
	_barriers(delta)
	var near_by := _distance() < NEAR
	if near_by and not live:
		live = true
		mood = ""
		populate()
	elif not near_by and live and me.is_empty() and _distance() > NEAR + 25.0:
		leave()
	for i in _bodies.size():
		var b := _bodies[i]
		b.collision_layer = 1 if live else 0
		if live:
			var xf := rails.stand(pos + float(R.CARS[i].at), float(R.CARS[i].bogie))
			xf.origin.y = 0.0
			b.transform = Transform3D(Basis(Vector3.UP, -rails.dir(pos + float(R.CARS[i].at)).angle()), xf.origin)
	if live:
		_crew(delta)
		_travellers(delta)
		_strike_down()
	_player(delta)
	_look_around(delta)


## Le joueur est-il assez près d'un bout du train, d'une gare ou d'une barrière pour qu'on s'en occupe ?
func _distance() -> float:
	var best := rails.at(pos + 8.0).distance_to(p.pos2)
	for st: Dictionary in R.STOPS:
		best = minf(best, Vector2(st.spots[0][0], st.spots[0][1]).distance_to(p.pos2))
	return best


func _drive(delta: float) -> void:
	if state == "stop":
		v = 0.0
		left -= delta
		if left > 0.0:
			return
		# Personne n'est coincé dans une porte, et la route est fermée : on y va.
		var held: bool = riders.any(func(r: Dictionary) -> bool: return r.phase in ["on", "off", "come"] and r.get("path", []).size() > 0) or me.get("phase", "") in ["on", "off"]
		if held and left > -12.0 or g.races.busy() and live:
			return
		for w in 2:
			if view.wicket[w] > 0.02:
				return
		_depart()
		return
	var goal := stop_s(stop)
	var gap := absf(goal - pos)
	var pace := minf(R.CRUISE, sqrt(2.0 * R.BRAKE * maxf(gap, 0.0)))
	# Quelque chose sur la voie : il siffle et serre les freins.
	var clear := _clear_ahead() if live else INF
	var brake := R.BRAKE * 1.25
	if clear < 24.0:
		if not _whistled:
			_whistled = true
			_sound("train_whistle", 0.0)
			_shout()
		pace = minf(pace, sqrt(2.0 * R.HARD * maxf(0.0, clear - 0.8)))
		if v > 1.0 and v > pace + 0.4:
			brake = R.HARD
		_blocked += delta
		if _blocked > 7.0:
			# Un train ne discute pas : il pousse, doucement.
			pace = maxf(pace, 1.5)
	else:
		_blocked = maxf(0.0, _blocked - delta * 2.0)
		if _blocked <= 0.0:
			_whistled = false
	var was := v
	v = move_toward(v, pace, (R.PULL if pace > v else brake) * delta)
	if gap < 14.0 and was > 3.6 and v <= 3.6:
		_sound("train_brake", -5.0)
	pos += up * minf(v * delta, gap)
	run += up * v * delta
	if gap < 0.02 or gap < 0.4 and v < 0.12:
		pos = goal
		_arrive()


func _depart() -> void:
	state = "run"
	if stop == 0:
		up = 1
	elif stop == R.STOPS.size() - 1:
		up = -1
	stop += up
	_blocked = 0.0
	_sound("train_whistle", 1.0)


func _arrive() -> void:
	state = "stop"
	v = 0.0
	left = float(R.STOPS[stop].wait)
	if stop == 0 or stop == R.STOPS.size() - 1:
		up = -up
	_said = 0.0
	if live:
		_unload()
		if me.is_empty() and p.pos2.distance_to(rails.at(pos + 10.0)) < 45.0 or not me.is_empty():
			g.sound.play("station_chime", -9.0)
		if not me.is_empty():
			g.hud.toast(R.STOPS[stop].name, 2.2)
	if chief and calm(chief) and stop == 0:
		say(chief, pick(R.SAY.arrive), 2.8)


## Jusqu'où la voie est libre devant lui (m).
func _clear_ahead() -> float:
	var from := front()
	var best := INF
	for q: Vector2 in _on_rails(from):
		var pr := rails.project(q)
		var ahead := (float(pr[0]) - from) * up
		if ahead > -0.5 and absf(pr[1]) < 2.0:
			best = minf(best, maxf(0.0, ahead - 1.0))
	return best


func _on_rails(from: float) -> Array:
	var c := rails.at(from + up * 12.0)
	var out := []
	for o: Vehicle in g.vehicles:
		if o.visible and o.pos2.distance_squared_to(c) < 400.0:
			out.append(o.pos2 + o.forward * float(o.spec.length) * 0.4)
			out.append(o.pos2 - o.forward * float(o.spec.length) * 0.4)
	if me.is_empty() and p.vehicle == null and p.pos2.distance_squared_to(c) < 400.0:
		out.append(p.pos2)
	for n: Npc in g.npcs.npcs:
		if n.alive and n.visible and is_nan(n.deck_y) and n.pos2.distance_squared_to(c) < 256.0 and absf(rails.project(n.pos2)[1]) < 1.3:
			out.append(n.pos2)
	return out


func _shout() -> void:
	if driver and calm(driver) and _distance() < 40.0:
		driver.say(pick(R.SAY.rails), 2.2, true)


func _sound(file: String, db: float) -> void:
	g.city_audio.play_at(file, rails.at(pos), db, p.pos2, 130.0)


# ————————————————————————— Ce qu'il renverse —————————————————————————

func _strike_down() -> void:
	for k in _hit.keys():
		if not is_instance_valid(k):
			_hit.erase(k)
			continue
		_hit[k] = float(_hit[k]) - 1.0 / 60.0
		if float(_hit[k]) <= 0.0:
			_hit.erase(k)
	if v < 0.6:
		return
	for i in R.CARS.size():
		var c := rails.at(pos + float(R.CARS[i].at))
		var d := rails.dir(pos + float(R.CARS[i].at)) * up
		var r := RailLine.right_of(d)
		var half := float(R.CARS[i].half)
		for o: Vehicle in g.vehicles:
			if o.pos2.distance_squared_to(c) > 90.0 or not o.visible:
				continue
			for u: float in [-0.5, 0.0, 0.5]:
				var q := o.pos2 + o.forward * float(o.spec.length) * u - c
				if absf(q.dot(d)) < half + 0.35 and absf(q.dot(r)) < R.WIDTH + 0.55:
					_ram(o, c + q, d, r, q.dot(r))
					break
		if me.is_empty() and p.alive and p.vehicle == null and not _hit.has(p) and v > 2.2 and p.hop < 1.0:
			var q := p.pos2 - c
			if absf(q.dot(d)) < half + 0.45 and absf(q.dot(r)) < R.WIDTH + 0.25:
				_hit[p] = 1.5
				_launch_player(d, r * signf(q.dot(r) + 0.01))
		for n: Npc in g.npcs.npcs:
			if not n.alive or not is_nan(n.deck_y) or _hit.has(n) or n.pos2.distance_squared_to(c) > 30.0 or v < 2.2:
				continue
			var q := n.pos2 - c
			if absf(q.dot(d)) < half + 0.4 and absf(q.dot(r)) < R.WIDTH + 0.2:
				_hit[n] = 1.5
				g.npcs.hurt(n, v * 5.0, c, true, 1.4, false)
				g.npcs.knock_flight(n, d * v * 0.7 + r * signf(q.dot(r) + 0.01) * 3.0, 3.0)
				sound_at("body_fall", n.pos2, -4.0)


func _ram(o: Vehicle, where: Vector2, d: Vector2, r: Vector2, off: float) -> void:
	var along := o.motion.dot(d) if o == p.vehicle else o.forward.dot(d) * o.speed
	var gain := maxf(0.0, v - along)
	var out := r * signf(off if absf(off) > 0.15 else (o.pos2 - where).dot(r) + 0.01)
	if not _hit.has(o):
		_hit[o] = 0.5
		if gain > 2.0:
			o.damage(gain * 1.5, where)
			o.shove(d * gain * 0.9 + out * (2.0 + gain * 0.35), where)
			g.effects.sparks(where, g._ground_at(where) + 0.6, minf(1.0, gain / 9.0))
			if where.distance_to(p.pos2) < 70.0:
				g.sound.play("crash", -3.0 - where.distance_to(p.pos2) * 0.25)
			if o == p.vehicle:
				Controls.rumble(0.8, 1.0, 0.5)
			v = maxf(0.0, v - gain * 0.25)
			return
	o.shove(d * maxf(0.0, v - along) * 0.25 + out * 0.5, where)


func _launch_player(d: Vector2, out: Vector2) -> void:
	Flight.launch(p, d * v * 0.7 + out * 3.4, 3.2, v)
	p.stun_time = maxf(p.stun_time, 1.6)
	p.stunned_by = "fall"
	p.hurt(8.0 + v * 4.5)
	g.hud.flash_hurt()
	Controls.rumble(0.8, 1.0, 0.5)
	sound_at("body_fall", p.pos2, -3.0)


# ————————————————————————— Les barrières —————————————————————————

func _barriers(delta: float) -> void:
	var tail := pos - float(R.CARS[0].half)
	var nose := pos + float(R.CARS[-1].at) + float(R.CARS[-1].half)
	var ringing := INF
	for i in rails.gates.size():
		var gate: Dictionary = rails.gates[i]
		var q := float(gate.s)
		var on := q > tail - 4.5 and q < nose + 4.5
		var soon := (q - nose if up > 0 else tail - q)
		var comes := soon > 0.0 and soon < float(R.GATE.near)
		# À quai juste devant : elle ne se ferme qu'au moment de partir.
		if comes and state == "stop" and left > 6.0:
			comes = false
		if comes and state == "run" and (stop_s(stop) + (float(R.CARS[-1].at) + float(R.CARS[-1].half) if up > 0 else -float(R.CARS[0].half)) - q) * up < 0.0:
			comes = false
		gate.closed = on or comes
		var a: Dictionary = _gates[i]
		a.ring = float(a.ring) + delta if gate.closed else 0.0
		a.drop = move_toward(float(a.drop), 1.0 if gate.closed and float(a.ring) > R.GATE.ring else 0.0, delta / float(R.GATE.fall))
		var where := Vector2(gate.x, gate.y)
		var d := where.distance_to(p.pos2)
		if gate.closed and d < 62.0:
			ringing = minf(ringing, d)
		if d < 70.0:
			_booms(i, delta)
		elif float(a.drop) <= 0.0:
			for k in a.bent.size():
				a.bent[k] = 0.0
				a.yaw[k] = 0.0
	if ringing < INF and _bell_loop == null:
		_bell_loop = loop("level_bell", -14.0)
	if _bell_loop:
		_bell_loop.volume_db = move_toward(_bell_loop.volume_db, -11.0 - ringing * 0.3 if ringing < INF else -60.0, delta * 60.0)
		if ringing == INF and _bell_loop.volume_db <= -59.0:
			_loops.erase(_bell_loop)
			_bell_loop.queue_free()
			_bell_loop = null


## Une voiture force le passage : le bras plie, tourne et revient en vibrant.
func _booms(i: int, delta: float) -> void:
	var a: Dictionary = _gates[i]
	for k in a.bent.size():
		var arm: Dictionary = rails.gates[i].arms[k]
		var bend: float = a.bent[k]
		a.yaw[k] = float(a.yaw[k]) + ((0.0 - bend) * 60.0 - float(a.yaw[k]) * 5.0) * delta
		a.bent[k] = clampf(bend + float(a.yaw[k]) * delta, -1.0, 1.0)
		if float(a.drop) < 0.55:
			continue
		var tip: Vector2 = arm.post - RailLine.right_of(arm.come) * float(arm.reach)
		for o: Vehicle in g.vehicles:
			if o.pos2.distance_squared_to(arm.post) > 100.0 or absf(o.speed) < 1.0 or absf(bend) > 0.35:
				continue
			var tail := o.pos2 - o.forward * float(o.spec.length) * 0.5
			var nose := o.pos2 + o.forward * float(o.spec.length) * 0.5
			if Geometry2D.segment_intersects_segment(tail, nose, arm.post, tip) != null:
				var way := signf((o.forward * o.speed).dot(arm.come))
				a.yaw[k] = way * clampf(absf(o.speed) * 1.1, 4.0, 11.0)
				a.bent[k] = way * 0.36
				o.damage(3.0, o.pos2 + o.forward * signf(o.speed) * float(o.spec.length) * 0.5)
				sound_at("port_clank", o.pos2, -4.0)


# ————————————————————————— Le personnel —————————————————————————

func populate() -> void:
	chief = one(Vector2(R.STOPS[0].chief[0], R.STOPS[0].chief[1]), R.CHIEF_LOOK, R.CHIEF, -PI / 2.0, R.SAY.chief)
	chief.set_meta("roadside", true)
	driver = one(rails.at(pos), R.DRIVER_LOOK, R.DRIVER, 0.0, R.SAY.driver)
	_embark(driver)
	var many: Array = R.RIDERS.night if g.clock.is_night() else R.RIDERS.day
	var n := rng.randi_range(many[0], many[1])
	if not _in_view(rails.at(pos + 11.0), 3.0):
		for k in n:
			var seat := _free_seat()
			if seat.is_empty():
				break
			var who := one(rails.at(pos), look(), "Voyageur", 0.0, R.SAY.off)
			_embark(who)
			who.set_meta("seated", true)
			who.model.sit = 1.0
			riders.append({"npc": who, "car": seat[0], "seat": seat[1], "local": seat_at(seat[1]), "phase": "ride", "path": []})
	for i in R.STOPS.size():
		_waiters(i, true)
	_roll = loop("train_roll", -60.0)


func cleared() -> void:
	riders.clear()
	chief = null
	driver = null
	_roll = null
	_bell_loop = null


func _embark(n: Npc) -> void:
	n.collision_layer = 0
	n.collision_mask = 0
	n.set_meta("roadside", true)
	n.deck_y = rails.height(pos) + R.FLOOR


func _in_view(q: Vector2, margin: float) -> bool:
	return ViewFrame.shows(q) or ViewFrame.shows(q.move_toward(p.pos2, margin))


## Ceux qui attendent sur le quai : ils y sont déjà si on ne regarde pas, sinon ils arrivent à pied.
func _waiters(i: int, there: bool) -> void:
	var st: Dictionary = R.STOPS[i]
	if Vector2(st.spots[0][0], st.spots[0][1]).distance_to(p.pos2) > NEAR:
		return
	for q: Array in st.spots:
		var spot_at := Vector2(q[0], q[1])
		var taken: bool = riders.any(func(r: Dictionary) -> bool: return r.phase in ["wait", "walk"] and (r.spot as Vector2) == spot_at)
		if taken or rng.randf() < (0.75 if g.clock.is_night() else 0.35):
			continue
		var from := spot_at if there and not _in_view(spot_at, 2.0) else Vector2(st.exit[0], st.exit[1])
		if from != spot_at and _in_view(from, 2.0):
			continue
		var n := one(from, look(), "Voyageur", 0.0, R.SAY.off)
		riders.append({"npc": n, "phase": "walk", "spot": spot_at, "stop": i, "car": 0, "seat": -1, "local": Vector2.ZERO, "path": []})
		if not there:
			return


func seat_at(k: int) -> Vector2:
	return Vector2(float(R.ROWS[k / 2]), R.ACROSS * (1.0 if k % 2 == 0 else -1.0))


## [voiture, siège] libre, ou [].
func _free_seat() -> Array:
	var free := []
	for car: int in [1, 2]:
		for k in R.ROWS.size() * 2:
			if me.get("car", -1) == car and me.get("seat", -1) == k:
				continue
			if not riders.any(func(r: Dictionary) -> bool: return r.phase in ["ride", "on", "come"] and r.car == car and r.seat == k):
				free.append([car, k])
	return pick(free) if not free.is_empty() else []


## Du siège à la porte, dans l'allée ; et le pas jusqu'au quai.
func _way_out(k: int) -> Array:
	var q := seat_at(k)
	return [Vector2(q.x + 0.28, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 1.05), Vector2(0.0, 2.35)]


## La porte d'une voiture, sur le quai.
func door(car: int, out := 2.35) -> Vector2:
	var q := pos + float(R.CARS[car].at)
	return rails.at(q) + RailLine.right_of(rails.dir(q)) * out


## Un pas dans le train, le long de son chemin. Vrai : arrivé.
func _pace(r: Dictionary, speed: float, delta: float) -> bool:
	var path: Array = r.path
	if path.is_empty():
		return true
	var to: Vector2 = path[0]
	r.local = (r.local as Vector2).move_toward(to, speed * delta)
	r.dir = to - (r.local as Vector2) if (r.local as Vector2).distance_to(to) > 0.05 else r.get("dir", Vector2.RIGHT)
	if (r.local as Vector2).distance_to(to) < 0.02:
		path.pop_front()
	return path.is_empty()


## Hauteur des pieds selon qu'on est dedans, sur le marchepied ou sur le quai.
func _foot(local: Vector2) -> float:
	return R.FLOOR if local.y < 1.02 else lerpf(R.STEP + 0.12, 0.0, smoothstep(1.35, 1.75, local.y))


func _put(r: Dictionary) -> Vector2:
	var q := pos + float(R.CARS[r.car].at)
	var d := rails.dir(q)
	return rails.at(q) + d * (r.local as Vector2).x + RailLine.right_of(d) * (r.local as Vector2).y


func _heading(r: Dictionary) -> float:
	return rails.dir(pos + float(R.CARS[r.car].at)).angle()


func _crew(delta: float) -> void:
	_said += delta
	if chief and calm(chief):
		hold(chief)
		still(chief, delta)
		var here_now := state == "stop" and stop == 0
		face(chief, p.pos2 if p.pos2.distance_to(chief.pos2) < 4.0 else rails.at(pos + 8.0), delta, 4.0)
		if here_now and left < 5.0 and left > 0.0 and not chief.has_meta("called"):
			chief.set_meta("called", true)
			g.city_audio.play_at("whistle", chief.pos2, -7.0, p.pos2, 60.0)
			say(chief, pick(R.SAY.aboard), 2.6, false)
			chief.model.hands().begin("halt")
		elif not here_now:
			chief.remove_meta("called")
	if driver and is_instance_valid(driver):
		var r := {"car": 0, "local": R.DRIVER_AT}
		driver.pos2 = _put(r)
		driver.deck_y = rails.height(pos) + R.CAB
		driver.vel2 = Vector2.ZERO
		if calm(driver):
			hold(driver)
			var look_at := _heading(r) if up > 0 or state == "stop" else _heading(r) + PI
			if state == "stop" and p.vehicle == null and me.is_empty() and p.pos2.distance_to(driver.pos2) < 5.0:
				look_at = (p.pos2 - driver.pos2).angle()
			driver.facing = rotate_toward(driver.facing, look_at, 3.0 * delta)
			driver.model.hands().work = "crank" if state == "run" and v < R.CRUISE * 0.6 else ""


# ————————————————————————— Les voyageurs —————————————————————————

func _unload() -> void:
	# Au bout de la ligne tout le monde descend ; à la halte, un sur trois.
	var last := stop == 0 or stop == R.STOPS.size() - 1
	var k := 0
	for r in riders:
		if r.phase == "ride" and (last or rng.randf() < 0.35):
			r.phase = "rise"
			r.wait = 0.5 + 0.9 * k
			k += 1
	left = maxf(left, 5.0 + k * 1.0)


func _travellers(delta: float) -> void:
	var at_quay := state == "stop"
	# Chacun son tour à la porte.
	var busy := [false, false]
	for r in riders:
		if r.phase in ["off", "on"] and absf((r.local as Vector2).x) < 1.3:
			busy[int(r.car) - 1] = true
	if me.get("phase", "") in ["on", "off"]:
		busy[int(me.car) - 1] = true
	for r in riders.duplicate():
		var n: Npc = r.npc if is_instance_valid(r.npc) else null
		if n == null or n.is_queued_for_deletion():
			riders.erase(r)
			continue
		if not n.alive or n.state == Npc.State.KNOCKED:
			if r.phase in ["ride", "on", "off", "rise"]:
				n.pos2 = _put(r)
			continue
		if n.busy() and r.phase in ["walk", "wait", "come", "leave"]:
			riders.erase(r)
			continue
		hold(n)
		match String(r.phase):
			"walk":
				if n.pos2.distance_to(r.spot) < 1.0:
					r.phase = "wait"
				elif travel(n, r.spot, 1.7, delta, 0.6):
					r.phase = "wait"
			"wait":
				var track := rails.project(n.pos2)
				if n.pos2.distance_to(r.spot) > 1.2:
					step(n, r.spot, 1.5, delta, 0.5)
				else:
					still(n, delta)
					face(n, rails.at(pos + 8.0) if absf(float(track[0]) - pos) < 60.0 else rails.at(float(track[0])), delta, 2.5)
				if at_quay and stop == int(r.stop) and left > 5.0 and not riders.any(func(o: Dictionary) -> bool: return o.phase in ["rise", "off"]):
					var seat := _free_seat()
					if not seat.is_empty():
						r.car = seat[0]
						r.seat = seat[1]
						r.phase = "come"
						r.path = [Vector2.ZERO]
			"come":
				if not at_quay:
					r.phase = "wait"
					r.path = []
					continue
				var foot := door(r.car, 2.5)
				if n.pos2.distance_to(foot) < 0.55 and not busy[int(r.car) - 1]:
					r.phase = "on"
					r.local = Vector2(0.0, 2.5)
					var back := _way_out(r.seat)
					back.pop_back()
					back.reverse()
					back.append(seat_at(r.seat))
					r.path = back
					_embark(n)
					busy[int(r.car) - 1] = true
				elif busy[int(r.car) - 1] and n.pos2.distance_to(foot) < 1.6:
					still(n, delta)
					face(n, rails.at(pos + float(R.CARS[r.car].at)), delta)
				else:
					step(n, foot, 1.7, delta, 0.4)
			"on":
				var there := _pace(r, 1.7, delta)
				_stand(n, r, 1.7)
				if there:
					r.phase = "ride"
					n.vel2 = Vector2.ZERO
			"ride":
				n.vel2 = Vector2.ZERO
				n.pos2 = _put(r)
				n.deck_y = rails.height(pos + float(R.CARS[r.car].at)) + R.FLOOR
				n.facing = rotate_toward(n.facing, _heading(r), 6.0 * delta)
				n.set_meta("seated", true)
				_enjoy(n, r, delta)
			"rise":
				r.wait = float(r.wait) - delta
				n.pos2 = _put(r)
				if float(r.wait) <= 0.0 and not busy[int(r.car) - 1]:
					r.phase = "off"
					r.path = _way_out(r.seat)
					n.remove_meta("seated")
					n.model.hands().work = ""
			"off":
				var there := _pace(r, 1.8, delta)
				_stand(n, r, 1.8)
				if there:
					_step_off(n)
					r.phase = "leave"
					r.stop = stop
					if rng.randf() < 0.3:
						say(n, pick(R.SAY.off), 2.6)
			"leave":
				var e: Array = R.STOPS[int(r.stop)].exit
				if travel(n, Vector2(e[0], e[1]), 1.8, delta, 1.2) or not _in_view(n.pos2, 3.0) and n.pos2.distance_to(door(1)) > 9.0:
					if _in_view(n.pos2, 1.0):
						release(n)
					else:
						people.erase(n)
						g.npcs.remove(n)
					riders.erase(r)
	for w in 2:
		var open := false
		if at_quay:
			for r in riders:
				if int(r.car) == w + 1 and (r.phase in ["on", "off", "rise"] or r.phase == "come" and (r.npc as Npc).pos2.distance_to(door(w + 1)) < 2.6):
					open = true
			if me.get("car", -1) == w + 1 and me.phase in ["on", "off"]:
				open = true
		var was: float = view.wicket[w]
		view.wicket[w] = move_toward(was, 1.0 if open else 0.0, delta / 0.45)
		if was <= 0.0 and open or was > 0.0 and view.wicket[w] <= 0.0:
			sound_at("chain", door(w + 1), -12.0)
	# De nouveaux voyageurs arrivent pendant que le train est au loin.
	_ripple -= delta
	if _ripple <= 0.0:
		_ripple = rng.randf_range(5.0, 11.0)
		for i in R.STOPS.size():
			if not (at_quay and stop == i):
				_waiters(i, false)


func _stand(n: Npc, r: Dictionary, speed: float) -> void:
	n.pos2 = _put(r)
	n.deck_y = rails.height(pos + float(R.CARS[r.car].at)) + _foot(r.local)
	var d: Vector2 = r.get("dir", Vector2.RIGHT)
	if d.length() > 0.01:
		n.facing = rotate_toward(n.facing, _heading(r) + d.angle(), 9.0 / 60.0)
	n.vel2 = Vector2.from_angle(n.facing) * speed


func _step_off(n: Npc) -> void:
	n.deck_y = NAN
	n.collision_layer = Npc.LAYER
	n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER
	n.vel2 = Vector2.ZERO


## Assis : on regarde le paysage, on montre du doigt, on salue ceux qu'on dépasse.
func _enjoy(n: Npc, r: Dictionary, delta: float) -> void:
	var hands := n.model.hands()
	if mood == "panic":
		hands.work = "cower"
		n.model.vital().feel("fear")
		return
	r.idle = float(r.get("idle", rng.randf_range(1.0, 8.0))) - delta
	if float(r.idle) > 0.0:
		return
	r.idle = rng.randf_range(4.0, 11.0)
	var near_me := me.is_empty() and p.vehicle == null and n.pos2.distance_to(p.pos2) < 16.0
	if v > 2.0 and near_me and hands.work == "" and hands.quiet():
		hands.work = "wave"
		r.idle = 1.8
	elif hands.work == "wave":
		hands.work = ""
	elif rng.randf() < 0.3 and hands.quiet():
		n.model.gestures().say(n.id_number() + int(t))


## Une balle, une explosion tout près : on se couche entre les bancs.
func _spook() -> void:
	if live and mood == "" and p.alive and p.pos2.distance_to(rails.at(pos + 9.0)) < 22.0:
		mood = "panic"
		panic_t = 0.0
		for r in riders:
			if r.phase == "ride" and is_instance_valid(r.npc) and rng.randf() < 0.4:
				(r.npc as Npc).say(pick(R.SAY.scared), 2.0, true)


func bullets(traces: Array) -> void:
	if not traces.is_empty():
		_spook()


func blast(where: Vector2, _radius: float, _by_player: bool) -> void:
	if rails and where.distance_to(rails.at(pos + 9.0)) < 30.0:
		_spook()


# ————————————————————————— Le joueur —————————————————————————

func _near_door() -> int:
	if state != "stop" or not live or not free_hands():
		return -1
	for car: int in [1, 2]:
		if p.pos2.distance_to(door(car, 2.2)) < 2.1:
			return car
	return -1


## L'arrêt où il attend, ou -1.
func _at_stop() -> int:
	for i in R.STOPS.size():
		var q := stop_s(i) + 11.0
		var pr := rails.project(p.pos2)
		if absf(float(pr[0]) - q) < 15.0 and float(pr[1]) > 1.4 and float(pr[1]) < 7.0:
			return i
	return -1


func _near_scope() -> int:
	for i in R.SCOPE.at.size():
		if p.pos2.distance_to(Vector2(R.SCOPE.at[i][0], R.SCOPE.at[i][1])) < 1.5:
			return i
	return -1


## Dans combien de secondes le train sera à cet arrêt.
func eta(i: int) -> float:
	if state == "stop" and stop == i:
		return 0.0
	var total := maxf(left, 0.0) if state == "stop" else 0.0
	var way := up
	var at_ := stop
	var here_s := pos
	if state == "stop":
		if at_ == 0:
			way = 1
		elif at_ == R.STOPS.size() - 1:
			way = -1
		at_ += way
	for k in 8:
		total += absf(stop_s(at_) - here_s) / R.CRUISE + 5.0
		if at_ == i:
			return total
		here_s = stop_s(at_)
		total += float(R.STOPS[at_].wait)
		if at_ == 0:
			way = 1
		elif at_ == R.STOPS.size() - 1:
			way = -1
		at_ += way
	return total


func _next_name() -> String:
	var n := stop
	if state == "stop":
		n += 1 if stop == 0 else (-1 if stop == R.STOPS.size() - 1 else up)
	return R.STOPS[n].name


func context() -> Array:
	if rails == null or not p.alive:
		return []
	if not scope.is_empty():
		return ["Lâcher", "Lâcher la longue-vue"]
	if not me.is_empty():
		if me.phase != "ride":
			return []
		if state == "stop":
			return ["Descendre", "Descendre : %s" % R.STOPS[stop].name]
		return ["Dormir", "Fermer les yeux jusqu'à : %s" % _next_name()]
	if p.vehicle or g._interior != null:
		return []
	if _near_door() > 0 and left > 1.0:
		if g.police.stars > 0:
			return []
		return ["Train", "Monter pour %s (%d €)" % [_next_name(), R.FARE]]
	if free_hands() and _near_scope() >= 0:
		return ["Longue-vue", "Regarder la ville dans la longue-vue (%d €)" % R.SCOPE.fare]
	var i := _at_stop()
	if i >= 0 and free_hands() and g.police.stars == 0 and p.weapon == "fists" and eta(i) > 14.0:
		return ["Attendre", "Attendre le train"]
	return []


func action() -> void:
	if not scope.is_empty():
		_close_scope()
	elif not me.is_empty():
		if state == "stop":
			_get_off()
		else:
			_doze()
	elif _near_door() > 0:
		_get_on(_near_door())
	elif _near_scope() >= 0:
		_open_scope(_near_scope())
	else:
		_wait(_at_stop())


func _get_on(car: int) -> void:
	if not p.pay(R.FARE):
		g.hud.toast("Il te faut %d €." % R.FARE, 2.0)
		return
	var seat := -1
	# De préférence côté quai, pour voir le paysage (et qu'on le voie).
	for k: int in [0, 2, 4, 6, 1, 3, 5, 7]:
		if not riders.any(func(r: Dictionary) -> bool: return r.phase in ["ride", "on", "come", "rise"] and r.car == car and r.seat == k):
			seat = k
			break
	if seat < 0:
		p.money += R.FARE
		g.hud.toast("Plus une place : essaie l'autre voiture.", 2.0)
		return
	g.sound.play("buy", -6.0)
	left = maxf(left, 4.0)
	p.weapon = "fists"
	p.acting = true
	p.vel2 = Vector2.ZERO
	p.collision_layer = 0
	p.collision_mask = 0
	var q := pos + float(R.CARS[car].at)
	var d := rails.dir(q)
	var by := p.pos2 - rails.at(q)
	var back := _way_out(seat)
	back.pop_back()
	back.reverse()
	back.append(seat_at(seat))
	me = {"car": car, "seat": seat, "phase": "on", "path": [Vector2(0.0, 1.75)] + back, "local": Vector2(by.dot(d), by.dot(RailLine.right_of(d))), "t": 0.0}


func _get_off() -> void:
	me.phase = "off"
	me.path = _way_out(me.seat)
	left = maxf(left, 3.0)
	p.model.sit = 0.0


func _player(delta: float) -> void:
	if me.is_empty():
		return
	if not p.alive or g._busted >= 0.0:
		_ashore(false)
		return
	me.t = float(me.t) + delta
	p.collision_layer = 0
	p.collision_mask = 0
	p.acting = true
	match String(me.phase):
		"on", "off":
			# Deux foulées, une marche, une place : le stick n'attend jamais plus que ça.
			var there := _pace(me, 3.4, delta)
			var d: Vector2 = me.get("dir", Vector2.RIGHT)
			p.facing = rotate_toward(p.facing, _heading(me) + d.angle(), 13.0 * delta)
			p.vel2 = Vector2.from_angle(p.facing) * 3.4
			if there:
				p.vel2 = Vector2.ZERO
				if me.phase == "off":
					_ashore(true)
					return
				me.phase = "ride"
		"ride":
			p.vel2 = Vector2.ZERO
			p.facing = rotate_toward(p.facing, _heading(me), 8.0 * delta)
			p.model.sit = move_toward(p.model.sit, 1.0, delta * 4.0)
			if Controls.just("jump") and v > 0.8:
				_leap()
				return
			if state == "stop" and (Controls.move().length() > 0.6 and float(me.t) > 1.2):
				_get_off()
	p.pos2 = _put(me)
	p.deck_y = rails.height(pos + float(R.CARS[me.car].at)) + _foot(me.local)


## Sur le quai (ou jeté dehors, s'il n'est plus en état).
func _ashore(walks: bool) -> void:
	var car: int = me.car
	me = {}
	p.acting = false
	p.model.sit = 0.0
	p.deck_y = NAN
	p.pos2 = door(car, 2.45)
	p.collision_layer = Player.LAYER
	p.collision_mask = Player.MASK
	if walks:
		g._save()


## Croix en marche : il saute du train et roule dans l'herbe.
func _leap() -> void:
	var q := pos + float(R.CARS[me.car].at)
	var d := rails.dir(q) * up
	var r := RailLine.right_of(rails.dir(q))
	_ashore(false)
	_hit[p] = 1.5
	Flight.launch(p, d * v * 0.75 + r * 3.6, 3.4, v * 0.9)
	p.facing = (d * v + r * 3.0).angle()
	p.stun_time = 0.5 + v * 0.05
	p.stunned_by = "fall"
	if v > 5.0:
		p.hurt(6.0)
	g.sound.play("swing_light", -8.0)


## Le trajet passe d'un coup : noir, le temps du voyage, et l'on arrive.
func _doze() -> void:
	if me.get("dark", false):
		return
	me.dark = true
	var seconds := absf(stop_s(stop) - pos) / R.CRUISE
	await _dark(seconds, func() -> void:
		pos = stop_s(stop) - up * 34.0
		_was = pos
		v = 6.0
		p.pos2 = _put(me)
		p.glide.snap(p.pos2, _heading(me)))
	if not me.is_empty():
		me.erase("dark")


func _wait(i: int) -> void:
	var seconds := eta(i) - 9.0
	await _dark(seconds, func() -> void:
		# Il arrive dans dix secondes, du côté d'où il viendra.
		var from := -1 if i == R.STOPS.size() - 1 or i == 1 and up > 0 else 1
		stop = i
		state = "run"
		up = -from
		pos = clampf(stop_s(i) + from * 62.0, stop_s(0), stop_s(R.STOPS.size() - 1))
		_was = pos
		v = 7.0)


func _dark(seconds: float, move: Callable) -> void:
	g.hud.blackout(true)
	g.get_tree().paused = true
	await g.get_tree().create_timer(0.9, true).timeout
	# Le monde du train se refait là où il sera.
	var ride := not me.is_empty()
	leave_people()
	move.call()
	# (Les barrières devant lui sont déjà baissées quand l'image revient.)
	_barriers(0.0)
	for i in _gates.size():
		_gates[i].ring = 99.0 if rails.gates[i].closed else 0.0
		_gates[i].drop = 1.0 if rails.gates[i].closed else 0.0
	g._skip(maxf(0.0, seconds))
	if ride:
		g._decor.build_around(p.pos2)
		g.npcs.gather(p.pos2)
		g.traffic.fill(g.vehicles, p.pos2, true)
		g.camera.snap(p.pos2)
	live = false
	g.get_tree().paused = false
	g.hud.blackout(false)


## Tout son petit monde, sauf le joueur.
func leave_people() -> void:
	var keep := me
	leave()
	me = keep


func reset() -> void:
	if not me.is_empty():
		_ashore(false)
	if not scope.is_empty():
		_close_scope()
	leave()


## Où reprendre la partie si l'on sauvegarde à bord (Vector2.INF : rien de spécial).
func save_spot() -> Vector2:
	if me.is_empty():
		return Vector2.INF
	var q := stop_s(stop) + float(R.CARS[me.car].at)
	return rails.at(q) + RailLine.right_of(rails.dir(q)) * 3.0


## À bord, la vue va vers le milieu du train, puis devant lui quand il file.
func outlook() -> Vector2:
	return rails.at(pos + 8.0) - p.pos2 + rails.dir(pos + 8.0) * up * 5.0 * v / R.CRUISE


func status() -> String:
	if not scope.is_empty():
		return "Longue-vue · le stick pour regarder ailleurs   ·   %s Lâcher" % (("(%s)" % Controls.pad("roll")) if Controls.last_device == "gamepad" else "E ·")
	if me.is_empty():
		var i := _at_stop() if live and p.vehicle == null else -1
		if i < 0:
			return ""
		if state == "stop" and stop == i:
			return "%s · départ dans %d s" % [R.STOPS[i].name, maxi(1, ceili(left))]
		return "%s · train dans %d s" % [R.STOPS[i].name, ceili(eta(i))]
	if state == "stop":
		return "Crémaillère · arrêt : %s" % R.STOPS[stop].name
	return "Crémaillère · prochain arrêt : %s   ·   %s Sauter" % [_next_name(), ("(%s)" % Controls.pad("jump")) if Controls.last_device == "gamepad" else "Espace ·"]


# ————————————————————————— La longue-vue —————————————————————————

func playing() -> Object:
	return self if not scope.is_empty() else null


func _open_scope(i: int) -> void:
	if not p.pay(R.SCOPE.fare):
		g.hud.toast("Il te faut une pièce.", 2.0)
		return
	g.sound.play("buy", -8.0)
	p.weapon = "fists"
	p.acting = true
	p.vel2 = Vector2.ZERO
	p.facing = PI / 2.0
	pose = "peer"
	scope = {"at": i, "look": p.pos2 + Vector2(0, 60), "from": p.pos2}


func _close_scope() -> void:
	var far: bool = (scope.look as Vector2).distance_to(p.pos2) > 60.0
	scope = {}
	pose = ""
	p.acting = false
	if far:
		# Il relève la tête : la vue est de nouveau sur lui.
		g._decor.build_around(p.pos2)
		g.camera.snap(p.pos2)


## Les deux ronds de la longue-vue.
func _eyes(delta: float) -> void:
	var want := 1.0 if not scope.is_empty() else 0.0
	if want == 0.0 and _mask == null:
		return
	if _mask == null:
		_mask = ColorRect.new()
		_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/render/scope_mask.gdshader")
		_mask.material = mat
		g.hud.add_child(_mask)
		g.hud.move_child(_mask, 0)
		_open = 0.0
	if want == 0.0:
		_mask.queue_free()
		_mask = null
		return
	_open = move_toward(_open, 1.0, delta / 0.35)
	(_mask.material as ShaderMaterial).set_shader_parameter("open", _open)
	(_mask.material as ShaderMaterial).set_shader_parameter("aspect", _mask.size.x / maxf(1.0, _mask.size.y))


func _look_around(delta: float) -> void:
	if scope.is_empty():
		return
	scope.t = float(scope.get("t", 0.0)) + delta
	if not p.alive or p.stun_time > 0.0 or g.police.stars > 0 or float(scope.t) > 0.25 and (Controls.just("roll") or Controls.just("action") or Controls.just("jump")):
		_close_scope()
		return
	var spot_at := Vector2(R.SCOPE.at[scope.at][0], R.SCOPE.at[scope.at][1])
	p.pos2 = p.pos2.move_toward(spot_at + Vector2(0, -0.62), delta * 2.0)
	var move := Controls.move()
	var to: Vector2 = scope.look + move * R.SCOPE.speed * delta
	scope.look = Vector2(clampf(to.x, spot_at.x - R.SCOPE.reach.x, spot_at.x + R.SCOPE.reach.x), clampf(to.y, spot_at.y + 12.0, spot_at.y + R.SCOPE.reach.y))


# ————————————————————————— À l'écran —————————————————————————

func sights() -> Array:
	return [] if rails == null else [[Vector2(124, -274), "train"], [Vector2(400, -662), "train"], [Vector2(378, -940), "train"]]


func draw(delta: float) -> void:
	super(delta)
	if view == null:
		return
	var seen := rails.at(pos + 9.0).distance_to(g.camera.focus) < 210.0
	for c in view.cars:
		c.visible = seen
	var sd := lerpf(_was, pos, Glide.part)
	var pull := 0.0
	if state == "run":
		pull = clampf(1.0 - v / R.CRUISE, 0.0, 1.0) * 0.6 + 0.4
	elif left < 1.5:
		pull = 0.25
	if seen:
		view.shine(g.clock.darkness())
		view.pose(sd, run - up * (pos - sd) * signf(up), pull, t)
		view.roof.visible = true
		_puff(delta)
		# Ceux qui sont à bord suivent la voiture dessinée, au centimètre.
		if v > 0.02:
			for r in riders:
				if r.phase == "ride" and is_instance_valid(r.npc) and (r.npc as Npc).seen:
					_glue(r.npc, r.npc.model, r)
			if driver and is_instance_valid(driver) and driver.seen:
				_glue(driver, driver.model, {"car": 0, "local": R.DRIVER_AT}, R.CAB)
		if not me.is_empty() and me.phase == "ride":
			_glue(p, p.model, me)
	view.tell(g.clock.hour)
	_eyes(delta)
	for i in view.scopes.size():
		var mine: bool = scope.get("at", -1) == i
		# Elle suit son œil : baissée vers la ville, tournée avec le buste.
		view.scopes[i].rotation = Vector3(0.0, lerp_angle(view.scopes[i].rotation.y, sin(t * 0.55) * 0.12 if mine else 0.35 - 0.6 * i, minf(1.0, delta * 6.0)), 0.0)
	for i in rails.gates.size():
		var where := Vector2(rails.gates[i].x, rails.gates[i].y)
		if where.distance_to(g.camera.focus) < 130.0:
			view.show_gate(i, ease(float(_gates[i].drop), -1.6), rails.gates[i].closed, t, _gates[i].bent)
	if _roll:
		var d := rails.at(pos + 8.0).distance_to(p.pos2)
		_roll.volume_db = lerpf(_roll.volume_db, -60.0 if v < 0.4 else -9.0 - d * 0.28 - (1.0 - v / R.CRUISE) * 9.0, minf(1.0, delta * 5.0))
		_roll.pitch_scale = clampf(0.55 + 0.45 * v / R.CRUISE, 0.5, 1.05)


func _glue(body: Node3D, model: Node3D, r: Dictionary, floor_up := R.FLOOR) -> void:
	var q := view.at(int(r.car), r.local, floor_up)
	model.position = Vector3(q.x - body.position.x, q.y + 0.03, q.z - body.position.z)


## Un panache à chaque coup de piston ; à l'arrêt, elle respire.
func _puff(delta: float) -> void:
	_chuff += absf(v) * delta
	_smoke -= delta
	var where := view.chimney()
	var beat := 1.3 if v < 5.0 else 2.6
	if v > 0.1 and _chuff > beat:
		_chuff = fmod(_chuff, beat)
		var hard := state == "run" and v < R.CRUISE - 0.2 or rails.height(pos + 4.0) > rails.height(pos) + 0.25
		g.city_audio.play_at("train_chuff", rails.at(pos), -6.0 if hard else -13.0, p.pos2, 80.0)
		if ViewFrame.shows(Vector2(where.x, where.z)):
			g.effects.smoke_puff(Vector2(where.x, where.z), where.y - 0.3, 1.1 if hard else 0.75)
	elif v <= 0.1 and _smoke <= 0.0:
		_smoke = 0.9
		if ViewFrame.shows(Vector2(where.x, where.z)):
			g.effects.steam(Vector2(where.x, where.z), where.y)


## Commandes d'essai : « place gare [quai|bord|part|halte|haut|vue|barriere] ».
func trial(where: String) -> void:
	match where:
		"quai":
			p.pos2 = Vector2(120.0, -271.8)
		"halte":
			p.pos2 = Vector2(403.0, -662.0)
		"haut":
			p.pos2 = Vector2(379.0, -938.0)
		"barriere":
			p.pos2 = Vector2(204.5, -268.0)
		"part":
			left = 0.0
		"bord":
			p.pos2 = door(2, 2.3)
		"voyage", "monte":
			state = "run"
			stop = 1 if where == "voyage" else 2
			up = 1
			pos = 175.0 if where == "voyage" else stop_s(2) - 150.0
			_was = pos
			v = R.CRUISE
			p.acting = true
			p.weapon = "fists"
			me = {"car": 1, "seat": 4, "phase": "ride", "path": [], "local": seat_at(4), "t": 0.0}
			p.pos2 = _put(me)
		"vue":
			p.pos2 = Vector2(R.SCOPE.at[0][0], R.SCOPE.at[0][1] - 0.7)
			_open_scope(0)
	p.glide.snap(p.pos2, p.facing)
