extends StreetScene
## La charrette d'un marchand dévale la rue. On la rattrape, on la saisit par les brancards et on freine des quatre fers.

var man: Npc
var cart: MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var fruit: Array[MeshInstance3D] = []

var s := 0.0
var v := 0.0
var line_ := PackedVector2Array()
var _spin := 0.0
var _held := 0.0
var _dir := Vector2.RIGHT
var _pos := Vector2.ZERO
var _crash := false
var _rumble := 0.0


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	if not spot.has("room"):
		return false
	var net: StreetNet = g.world.net
	var way := signf((spot.dir as Vector2).dot(net.dir_at(spot.street, spot.s)))
	var room := minf(float(spot.room) - 6.0, 70.0)
	for i in int(room / 1.0):
		var u: float = float(spot.s) + way * i
		line_.append(net.point_at(spot.street, u) + Vector2(-net.dir_at(spot.street, u).y, net.dir_at(spot.street, u).x) * way * (float(spot.half) - 1.6) * 0.6)
	cart = piece("o_cart_0")
	for i in 2:
		wheels.append(piece("o_cart_wheel_0"))
	for i in 10:
		var o := piece("o_orange_0")
		fruit.append(o)
	_pos = line_[0]
	_dir = (line_[2] - line_[0]).normalized()
	man = actor(g.world.free_spot(line_[0] - _dir * 1.3), look("m", "", ["apron", "vest", "shirt"]), "Marchand", _dir.angle())
	go("ready")
	_place()
	return true


func mark() -> Vector2:
	return _pos


func update(delta: float) -> void:
	if not calm(man):
		finish(false)
		return
	match phase:
		"ready":
			still(man, delta)
			man.model.hands().work = "push"
			if man.pos2.distance_to(p.pos2) < 19.0 and ViewFrame.shows(man.pos2) or t > 40.0:
				man.model.hands().work = ""
				man.model.hands().begin("startle")
				say(man, line("cart", "call"), 3.4, false)
				v = 1.4
				engaged = man.pos2.distance_to(p.pos2) < 26.0
				go("runaway")
		"runaway":
			v = minf(v + 1.15 * delta, 7.6)
			_advance(delta)
			goal = _pos
			travel(man, _pos, 5.2, delta, 3.0)
			if fmod(pt, 5.0) < delta:
				man.model.hands().haste = 1.0
			for n: Npc in g.npcs.npcs:
				if n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] and n.pos2.distance_to(_pos + _dir * 2.0) < 2.6:
					g.npcs._flee(n, _pos, NpcManager.LINES.bump, 1.6)
			if s >= line_.size() - 2.0:
				_smash()
			elif p.vehicle == null and p.pos2.distance_to(_pos) < 1.0 and (p.pos2 - _pos).dot(_dir) > 0.4 and p.alive and p.stun_time <= 0.0 and v > 3.0:
				# En travers de sa route : elle le bouscule, mais il la ralentit.
				v *= 0.5
				g.sound.play("body_fall", -8.0)
				Controls.rumble(0.5, 0.4, 0.15)
		"brake":
			_held += delta
			v = move_toward(v, 0.0, 5.2 * delta)
			_advance(delta)
			p.pos2 = _grip()
			p.vel2 = _dir * v
			p.facing = _dir.angle()
			p.model.hands().work = "push"
			if fmod(_held, 0.09) < delta and v > 0.8:
				g.effects.dust(p.pos2, g._ground_at(p.pos2))
			if v <= 0.02:
				p.model.hands().work = ""
				p.acting = false
				g.sound.play("body_fall", -14.0)
				go("stopped")
		"stopped":
			goal = Vector2.INF
			man.model.hands().haste = 0.0
			if travel(man, _pos - _dir * 1.6, 5.0, delta, 1.3) or pt > 12.0:
				face(man, p.pos2, delta, 14.0)
				if p.pos2.distance_to(man.pos2) < 4.0 or pt > 12.0:
					reward(man, DATA.PAY.cart, line("cart", "thanks"))
					finish(true)
	_place()


## Entre les brancards, derrière elle.
func _grip() -> Vector2:
	return _pos - _dir * 1.55


func _advance(delta: float) -> void:
	s = minf(s + v * delta, line_.size() - 1.01)
	var i := int(s)
	_pos = line_[i].lerp(line_[mini(i + 1, line_.size() - 1)], s - i)
	_dir = _dir.lerp((line_[mini(i + 3, line_.size() - 1)] - line_[i]).normalized(), 1.0 - exp(-7.0 * delta)).normalized()
	_spin += v * delta / 0.43
	_rumble -= delta * v
	if _rumble < 0.0:
		_rumble = 1.4
		g.city_audio.play_at("port_clank", _pos, -20.0, p.pos2, 26.0)


func _place() -> void:
	if not is_instance_valid(cart):
		return
	var jolt := 0.02 * sin(s * 9.0) * clampf(v / 4.0, 0.0, 1.0)
	var ahead: float = g._ground_at(_pos + _dir * 0.8)
	var behind: float = g._ground_at(_pos - _dir * 0.8)
	var pitch := atan2(ahead - behind, 1.6)
	var basis := Basis(Vector3.UP, -_dir.angle()) * Basis(Vector3.BACK, pitch + (0.5 if _crash else 0.0) + jolt)
	cart.transform = Transform3D(basis, here(_pos, 0.0 if not _crash else 0.1))
	for i in 2:
		wheels[i].transform = cart.transform * Transform3D(Basis(Vector3.BACK, -_spin), Vector3(0.0, 0.42, 0.62 if i == 0 else -0.62))
	if _crash:
		return
	for i in fruit.size():
		fruit[i].transform = cart.transform * Transform3D(Basis().scaled(Vector3.ONE * 1.6), Vector3(-0.5 + 0.25 * (i % 5), 0.86 + 0.05 * absf(sin(s * 6.0 + i)) * clampf(v / 5.0, 0.0, 1.0), -0.22 + 0.4 * (i / 5)))


func _smash() -> void:
	_crash = true
	v = 0.0
	g.sound.play("crash", -6.0)
	g.effects.dust(_pos, g._ground_at(_pos))
	g.effects.sparks(_pos, g._ground_at(_pos))
	for i in fruit.size():
		var o := fruit[i]
		var to := _pos + _dir * rng.randf_range(0.6, 3.4) + _dir.orthogonal() * rng.randf_range(-1.6, 1.6)
		var tw := o.create_tween()
		tw.tween_property(o, "position", here(to, 0.07), 0.5 + rng.randf() * 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	say(man, line("cart", "crash"), 4.0, false)
	man.model.hands().begin("despair")
	finish(false)


func context() -> Array:
	if phase == "runaway" and free_hands() and p.pos2.distance_to(_pos) < 2.3:
		return ["Retenir", "Retenir la charrette"]
	return []


func action() -> void:
	p.acting = true
	_held = 0.0
	g.sound.play("skid_shoe", -6.0)
	Controls.rumble(0.4, 0.3, 0.4)
	go("brake")


func status() -> String:
	return "Rattrape la charrette !" if phase == "runaway" and engaged else ""


func gone() -> void:
	if phase == "brake":
		p.acting = false
	p.model.hands().work = ""
	if is_instance_valid(man):
		man.model.hands().haste = 0.0
