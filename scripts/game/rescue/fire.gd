class_name FireCrew
extends RescueUnit
## Les pompiers : l'un tire la lance depuis le dévidoir, l'autre ouvre la vanne ; l'eau gonfle le tuyau, le jet part, le feu
## baisse et fume. Ensuite ils remballent : le tuyau se rembobine pendant qu'ils reviennent.

var car: Vehicle
## Ou une pompe en feu (FuelStop.Blaze : blaze de 1 à 0).
var pump: Object
## Le tuyau posé par terre : par où l'homme est passé, depuis le dévidoir.
var _trail := PackedVector2Array()
var _hose: HoseLine
var _jet: HoseLine
var _drops: CPUParticles3D
var _nozzle: MeshInstance3D
var _water := 0.0
var _post := Vector2.INF
var _hiss := 0.0
var _valve := 0.0


func _nose_man() -> Npc:
	return crew[1].npc if is_instance_valid(crew[1].npc) else null


func _valve_man() -> Npc:
	return crew[0].npc if is_instance_valid(crew[0].npc) else null


func _reel() -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + 0.12)


func arrived() -> void:
	_hose = HoseLine.new(HoseLine.cloth(Color("#c9b27a")))
	_jet = HoseLine.new(HoseLine.water())
	g.add_child(_hose)
	g.add_child(_jet)
	things.append(_hose)
	things.append(_jet)
	_drops = _spray()
	g.add_child(_drops)
	things.append(_drops)
	_nozzle = piece("fire_nozzle_0", {"chrome": Color("#d9d5c8"), "trim": Color("#2a2b30")}, true)
	_nozzle.visible = false
	at = target
	go("work")
	set_meta("step", "reel")


func _spot() -> Vector2:
	# À bonne distance du feu, du côté du camion, sans mur entre eux et lui, et de préférence au sud (on voit le feu).
	if _post != Vector2.INF and g.world.clear_path(_post, _edge(_post), 0.1):
		return _post
	var best := v.pos2
	var top := -INF
	for i in 16:
		var out := Vector2.from_angle(TAU * i / 16.0)
		var q := target + out * R.SPRAY_FROM
		if g.world.blocked(q, 0.45) or not g.world.clear_path(q, _edge(q), 0.1):
			continue
		var score := -q.distance_to(_reel()) * 0.4 + absf(out.x) * 1.5 - (3.0 if out.y < -0.6 else 0.0)
		if q.distance_to(v.pos2) < float(v.spec.length) / 2.0 + 0.6:
			score -= 6.0
		if score > top:
			top = score
			best = q
	_post = best
	return best


## Jusqu'où le jet doit passer librement : une pompe est elle-même un obstacle, une voiture non.
func _edge(from: Vector2) -> Vector2:
	return target if pump == null else target + (from - target).normalized() * 1.1


func work(delta: float) -> void:
	var a := _nose_man()
	var b := _valve_man()
	var step_ := String(get_meta("step"))
	var hands := a.model.hands()
	match step_:
		"reel":
			# Il va au dévidoir, à l'arrière ; l'autre ouvre le coffre et se met à la vanne.
			_to_valve(b, delta)
			if step(a, _reel() - v.forward * 0.5, 3.6, delta, 0.4) or pt > 9.0:
				a.facing = v.heading
				act(a, "grab", here(_reel(), 1.0), _unhook)
				set_meta("step", "wait")
				pt = 0.0
		"wait":
			_to_valve(b, delta)
			if pt > 1.2 and not _nozzle.visible:
				_unhook()
			if (hands.quiet() or pt > 1.4) and _nozzle.visible:
				set_meta("step", "pull")
				pt = 0.0
		"pull":
			_to_valve(b, delta)
			var there := travel(a, _spot(), 4.4, delta, 0.6) if a.pos2.distance_to(_spot()) > 5.0 else step(a, _spot(), 4.0, delta, 0.4)
			if _trail[-1].distance_to(a.pos2) > 0.55:
				_trail.append(a.pos2)
			if there or pt > 14.0:
				set_meta("step", "ready")
				pt = 0.0
				say(a, "De l'eau !", 1.6, false)
				hands.work = "hose"
		"ready":
			face(a, target, delta)
			still(a, delta)
			b.model.hands().work = "crank"
			b.model.hands().turn = fmod(b.model.hands().turn + delta * 1.3, 1.0)
			_valve += delta
			_water = move_toward(_water, 0.5, delta * 0.5)
			if _valve > 1.1 or pt > 5.0:
				b.model.hands().work = ""
				set_meta("step", "spray")
				pt = 0.0
		"spray":
			face(a, target, delta, 5.0)
			still(a, delta)
			hands.work = "hose"
			_water = move_toward(_water, 1.0, delta * 2.4)
			# L'autre vient tenir le tuyau derrière lui.
			var back := a.pos2 - Vector2.from_angle(a.facing) * 1.35
			if step(b, back, 3.4, delta, 0.35):
				b.facing = rotate_toward(b.facing, a.facing, 8.0 * delta)
				b.model.hands().work = "hose_back"
			if pt > 0.5:
				_douse(delta)
			if pt > 1.6 and _cold():
				set_meta("step", "shut")
				pt = 0.0
				say(a, line_of("fire_done"), 2.4, false)
		"shut":
			_water = move_toward(_water, 0.0, delta * 1.8)
			still(a, delta)
			still(b, delta)
			if pt > 0.7:
				hands.work = ""
				b.model.hands().work = ""
			if pt > 1.4:
				set_meta("step", "roll")
				pt = 0.0
				g.city_audio.play_at("reel_out", v.pos2, -8.0, p.pos2, 40.0)
		"roll":
			# Il revient le long du tuyau, qui se rembobine devant lui.
			_to_valve(b, delta, true)
			while _trail.size() > 1 and _trail[-1].distance_to(a.pos2) < 0.9:
				_trail.remove_at(_trail.size() - 1)
			var home := step(a, _trail[-1] if _trail.size() > 1 else _reel() - v.forward * 0.5, 3.8, delta, 0.5)
			if home and _trail.size() <= 1 or pt > 16.0:
				_trail = PackedVector2Array()
				_nozzle.visible = false
				hands.begin("grab", here(_reel(), 1.0))
				b.model.hands().work = ""
				set_meta("step", "end")
				pt = 0.0
		"end":
			if pt > 0.5:
				v.siren = false
				rescue.fire_out(car, target)
				done()


func _unhook() -> void:
	if _nozzle.visible:
		return
	_nozzle.visible = true
	_trail = PackedVector2Array([_reel()])
	g.city_audio.play_at("reel_out", v.pos2, -8.0, p.pos2, 40.0)


## Au panneau de commande, sur le flanc du camion.
func _to_valve(b: Npc, delta: float, back := false) -> void:
	var q := v.pos2 - v.forward * 0.1 + v.left_side() * (float(v.spec.width) / 2.0 + 0.55)
	if step(b, q, 3.2, delta, 0.35):
		b.facing = rotate_toward(b.facing, (v.pos2 - v.forward * 0.1 - q).angle(), 9.0 * delta)
		b.model.hands().work = "crank" if back else ""
		b.model.hands().turn = fmod(b.model.hands().turn - delta * 1.2 + 1.0, 1.0)


func _cold() -> bool:
	if pump:
		return pump.blaze <= 0.0
	return car == null or not is_instance_valid(car) or (not car.burning and car.blaze <= 0.0)


func _douse(delta: float) -> void:
	if pump:
		pump.blaze = maxf(0.0, pump.blaze - delta / R.DOUSE)
	elif car == null or not is_instance_valid(car):
		return
	elif car.burning:
		# Pris à temps : elle n'explosera pas.
		car.fire = maxf(-1.0, car.fire - delta * 3.0)
		if car.fire <= 0.0:
			car.fire = -1.0
			car.health = maxf(car.health, 6.0)
	else:
		car.blaze = maxf(0.0, car.blaze - delta / R.DOUSE)
	_hiss -= delta
	if _hiss <= 0.0:
		_hiss = 0.16
		g.effects.steam(target + Vector2(randf_range(-0.9, 0.9), randf_range(-0.7, 0.7)), g._ground_at(target) + 0.7)


func show(_delta: float) -> void:
	if _hose == null or crew.size() < 2 or not is_instance_valid(_nose_man()):
		return
	var a := _nose_man()
	if not _nozzle.visible:
		_hose.visible = false
		_jet.visible = false
		_drops.emitting = false
		return
	# La lance suit ses mains.
	var m := a.model
	var fwd := Vector3(cos(a.facing), 0, sin(a.facing))
	var grip: Vector3 = m.fore_r.global_transform * CharacterModel.HAND
	var left: Vector3 = m.fore_l.global_transform * CharacterModel.HAND
	var spraying := m.hands().work == "hose"
	var way := fwd
	if spraying:
		way = (left - grip).normalized() if left.distance_to(grip) > 0.08 and (left - grip).dot(fwd) > 0.0 else fwd
	else:
		way = (fwd + Vector3(0, -0.5, 0)).normalized()
	var z := way.cross(Vector3.UP).normalized()
	_nozzle.global_transform = Transform3D(Basis(way, z.cross(way), z), grip - way * 0.12)
	# Le tuyau : du dévidoir au sol, le long de son passage, puis jusqu'à la lance.
	var pts := PackedVector3Array()
	var reel := _reel()
	pts.append(here(reel, 0.98))
	pts.append(here(reel - v.forward * 0.22, 0.45))
	for i in range(1, _trail.size()):
		var wob := sin(i * 1.7) * 0.07
		var q := _trail[i] + ((_trail[i] - _trail[i - 1]).orthogonal().normalized() * wob if _trail[i].distance_to(a.pos2) > 0.7 else Vector2.ZERO)
		if q.distance_to(a.pos2) > 0.6:
			pts.append(here(q, 0.05))
	var hip := here(a.pos2 - Vector2(fwd.x, fwd.z) * 0.42, 0.34)
	pts.append(hip)
	pts.append(grip - way * 0.12)
	_hose.line(_smooth(pts), Vector2(0.034, 0.034) * lerpf(0.75, 1.25, _water), 0.0001 if _water > 0.02 and _water < 1.0 else 0.0)
	# Le jet : une courbe d'eau de la lance au feu.
	var on := _water > 0.55
	_jet.visible = on
	_drops.emitting = on
	if on:
		var from := grip + way * 0.36
		var to := here(target, 0.55)
		var arc := PackedVector3Array()
		var reach := smoothstep(0.55, 1.0, _water)
		for i in 13:
			var u := reach * i / 12.0
			arc.append(from.lerp(to, u) + Vector3(0, sin(u * PI) * from.distance_to(to) * 0.13, 0))
		_jet.line(arc, Vector2(0.03, 0.15), 0.12)
		_drops.global_position = from
		_drops.direction = ((to - from) + Vector3(0, from.distance_to(to) * 0.42, 0)).normalized()
		_drops.initial_velocity_min = from.distance_to(to) * 1.35
		_drops.initial_velocity_max = from.distance_to(to) * 1.75


static func _smooth(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		out.append(pts[i])
		if i > 0 and i < pts.size() - 2:
			out.append(pts[i].cubic_interpolate(pts[i + 1], pts[i - 1], pts[i + 2], 0.5))
	out.append(pts[-1])
	return out


static func _spray() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 90
	c.lifetime = 0.62
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	ball.radial_segments = 6
	ball.rings = 3
	ball.material = HoseLine.water()
	c.mesh = ball
	c.spread = 5.0
	c.gravity = Vector3(0, -9.0, 0)
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.9
	c.local_coords = false
	c.emitting = false
	return c
