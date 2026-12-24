extends StreetScene
## Un chat perché. On grimpe au tronc, on le prend contre soi, on redescend : il ronronne et suit le joueur un moment.

const UP := 0.9

var man: Npc
var cat: MeshInstance3D
var _tree := Vector2.ZERO
var _high := 2.7
var _climb := 0.0
var _mew := 2.0
var _tag := 0.0
var _cat_at := Vector2.ZERO


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	if not spot.has("tree"):
		return false
	_tree = spot.tree
	cat = piece("cat_%d" % (rng.randi() % 2), {}, true)
	man = actor(g.world.free_spot(at + Vector2(1.6, 0.6)), look("", "old"), "Voisin")
	go("up_there")
	return true


func mark() -> Vector2:
	return man.pos2 if is_instance_valid(man) else at


func _perch() -> Vector3:
	return here(_tree) + Vector3(0.35, _high, 0.75)


func update(delta: float) -> void:
	if not calm(man) and phase != "friends":
		finish(false)
		return
	_mew -= delta
	if _mew < 0.0 and man.pos2.distance_to(p.pos2) < 18.0 and phase != "friends":
		_mew = rng.randf_range(4.0, 7.0)
		g.city_audio.play_at("meow", _tree, -9.0, p.pos2, 26.0)
	match phase:
		"up_there":
			still(man, delta)
			var d := man.pos2.distance_to(p.pos2)
			face(man, p.pos2 if d < 8.0 else _tree, delta)
			man.model.hands().work = "hail" if d < 16.0 and d > 5.0 and fmod(t, 6.0) < 3.0 else ""
			man.model.vital().look_at = _perch() if d > 6.0 else Vector3.INF
			if d < 14.0 and fmod(t, 9.0) < delta:
				say(man, line("cat", "call"), 4.0, false)
			cat.position = _perch() + Vector3(0, 0.02 * sin(t * 3.0), 0)
			cat.rotation.y = 0.4 * sin(t * 0.8) - 1.2
		"climb":
			p.vel2 = Vector2.ZERO
			p.acting = true
			_climb += delta / UP
			if fmod(_climb, 0.25) < delta / UP:
				g.sound.play("draw_cloth", -14.0, 0.15)
			if p.model.hands().what != "ladder":
				p.model.hands().begin("ladder", Vector3.INF, Callable(), 0.0, [0.05, UP * 2.0 + 0.5, 0.1])
			if _climb >= 1.0:
				g.city_audio.play_at("meow", _tree, -8.0, p.pos2, 26.0)
				g.effects.dust(_tree + Vector2(0, 0.8), g._ground_at(_tree) + _high, Color("#6f9a45"))
				go("down")
		"down":
			p.vel2 = Vector2.ZERO
			_climb -= delta / (UP * 0.9) if pt > 0.35 else 0.0
			if _climb <= 0.0:
				p.model.hands().stop()
				p.acting = false
				p.model.set_xray(true)
				g.sound.play("body_fall", -16.0)
				go("holding")
		"holding":
			p.model.hands().work = "cradle"
			goal = man.pos2
			step(man, p.pos2, 2.4, delta, 1.5)
			face(man, p.pos2, delta)
		"friends":
			_trot(delta)


func context() -> Array:
	if phase == "up_there" and free_hands() and p.pos2.distance_to(at) < 1.5:
		return ["Grimper", "Grimper à l'arbre"]
	if phase == "holding" and near(man, 2.4):
		return ["Rendre", "Lui rendre son chat"]
	return []


func action() -> void:
	if phase == "up_there":
		p.pos2 = p.pos2.lerp(at, 0.5) if g.world.blocked(at, 0.3) else at.lerp(p.pos2, 0.4)
		p.facing = (_tree - p.pos2).angle()
		say(man, line("cat", "wait"), 3.0)
		_climb = 0.0
		p.model.set_xray(false)
		go("climb")
	elif phase == "holding":
		p.model.hands().work = ""
		_cat_at = p.pos2 + Vector2.from_angle(p.facing + 0.6) * 0.8
		reward(man, DATA.PAY.cat, line("cat", "thanks"))
		won = true
		side.helped(id)
		go("friends")


## Il reste avec celui qui l'a sauvé, une quarantaine de secondes, puis rentre.
func _trot(delta: float) -> void:
	if calm(man):
		still(man, delta)
	var home := pt > 40.0 or p.vehicle != null
	var to := (man.pos2 if is_instance_valid(man) else at) if home else p.pos2
	var d := _cat_at.distance_to(to)
	var run := clampf((d - 1.3) * 1.8, 0.0, 7.0)
	if run > 0.1:
		var next := _cat_at + (to - _cat_at).normalized() * run * delta
		if not g.world.blocked(next, 0.15) or d > 6.0:
			_cat_at = next
		cat.rotation.y = lerp_angle(cat.rotation.y, -(to - _cat_at).angle(), minf(1.0, 9.0 * delta))
	cat.position = here(_cat_at, absf(sin(t * 13.0)) * 0.07 * clampf(run / 3.0, 0.0, 1.0))
	if fmod(pt, 11.0) < delta and d < 3.0:
		g.city_audio.play_at("purr", _cat_at, -12.0, p.pos2, 12.0)
	if home and d < 1.6 or d > 40.0:
		drop(cat)
		finish(true)


## À l'écran : il monte le long du tronc, le chat dans les bras en redescendant.
func draw(_delta: float) -> void:
	if phase in ["climb", "down"]:
		var k := smoothstep(0.0, 1.0, clampf(_climb, 0.0, 1.0))
		var foot := Vector3(_tree.x, 0.0, _tree.y + 0.62)
		var now := p.model.global_position
		var close := smoothstep(0.0, 0.3, clampf(_climb, 0.0, 1.0))
		p.model.global_position = Vector3(lerpf(now.x, foot.x, close), lerpf(now.y, here(_tree).y, close) + k * (_high - 1.15), lerpf(now.z, foot.z, close))
	if phase in ["down", "holding"] and is_instance_valid(cat):
		var m := p.model
		cat.global_transform = m.body.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * 0.8), Vector3(0.24, 0.42, -0.02))


func status() -> String:
	return "Rends-lui son chat" if phase == "holding" else ""


func gone() -> void:
	if phase in ["climb", "down"]:
		p.model.set_xray(true)
		p.acting = false
		p.model.hands().stop()
	p.model.hands().work = ""
