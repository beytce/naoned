extends StreetScene
## Un cageot se renverse en haut d'une rue en pente : les oranges roulent, rebondissent sur le trottoir, et il faut courir.

const COUNT := 9

var man: Npc
var crate: MeshInstance3D
## {node, at, vel, got}
var balls: Array[Dictionary] = []
var got := 0
var _spilled := false
var _down := Vector2.RIGHT


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	if not spot.has("room"):
		return false
	_down = spot.dir
	at = at + spot.right * maxf(0.0, float(spot.half) - 1.2)
	man = actor(at - _down * 0.9, look("", "", ["apron", "overalls", "shirt", "vest"]), "Livreur", _down.angle())
	crate = piece("o_crate_0", {}, true)
	go("carry")
	return true


func mark() -> Vector2:
	return man.pos2 if is_instance_valid(man) else at


func update(delta: float) -> void:
	if not calm(man):
		finish(false)
		return
	match phase:
		"carry":
			still(man, delta)
			man.model.pose = "carry"
			put(crate, man.pos2 + Vector2.from_angle(man.facing) * 0.5, man.facing, 0.75)
			if man.pos2.distance_to(p.pos2) < 17.0 and ViewFrame.shows(man.pos2) or t > 40.0:
				_spill()
		"roll":
			_roll(delta)
			man.model.hands().work = "hail" if fmod(pt, 5.0) < 2.5 and man.pos2.distance_to(p.pos2) > 6.0 else ""
			still(man, delta)
			face(man, p.pos2, delta)
			var moving := balls.filter(func(b: Dictionary) -> bool: return not b.got)
			if not moving.is_empty():
				var near_one: Dictionary = moving[0]
				for b: Dictionary in moving:
					if (b.at as Vector2).distance_to(p.pos2) < (near_one.at as Vector2).distance_to(p.pos2):
						near_one = b
				goal = near_one.at
			if got >= COUNT - 2 or moving.is_empty() or pt > 45.0 and got > 0:
				go("back")
			elif pt > 45.0:
				finish(false)
		"back":
			_roll(delta)
			goal = man.pos2
			still(man, delta)
			face(man, p.pos2, delta)
			man.model.hands().work = ""


func _spill() -> void:
	man.model.pose = ""
	man.model.hands().begin("despair")
	say(man, line("spill", "call"), 3.6, false)
	g.sound.play("body_fall", -12.0)
	var from := man.pos2 + _down * 0.7
	drop(crate)
	crate = piece("o_crate_1")
	put(crate, from, _down.angle() + 0.5)
	for i in COUNT:
		balls.append({"node": piece("o_orange_0"), "at": from + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.4, "h": 0.5 + rng.randf() * 0.3, "vh": 1.0 + rng.randf(),
			"vel": _down.rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(1.2, 3.0), "got": false, "spin": 0.0})
	engaged = man.pos2.distance_to(p.pos2) < 24.0
	go("roll")


## Elles dévalent : la pente les pousse, le pavé les freine, les murs les renvoient.
func _roll(delta: float) -> void:
	for b in balls:
		if b.got:
			continue
		var q: Vector2 = b.at
		var fall: Vector2 = -g.world.terrain.slope(q) if g.world.is_curved(q) else Vector2.ZERO
		b.vel = ((b.vel as Vector2) + fall * 9.8 * delta) * exp(-(0.42 if b.h <= 0.01 else 0.0) * delta)
		if (b.vel as Vector2).length() > 5.2:
			b.vel = (b.vel as Vector2).normalized() * 5.2
		if fall.length() < 0.03:
			b.vel = (b.vel as Vector2).move_toward(Vector2.ZERO, 1.1 * delta)
		var next: Vector2 = q + b.vel * delta
		if g.world.blocked(next, 0.12):
			var v: Vector2 = b.vel
			if not g.world.blocked(Vector2(next.x, q.y), 0.12):
				v.y = -v.y * 0.4
			elif not g.world.blocked(Vector2(q.x, next.y), 0.12):
				v.x = -v.x * 0.4
			else:
				v = -v * 0.3
			b.vel = v
			next = q
		b.at = next
		b.vh -= 9.8 * delta
		b.h = float(b.h) + float(b.vh) * delta
		if b.h < 0.0:
			b.h = 0.0
			b.vh = -float(b.vh) * 0.35 if absf(b.vh) > 1.0 else 0.0
		b.spin += (b.vel as Vector2).length() * delta / 0.075
		var node: Node3D = b.node
		node.position = here(next, float(b.h))
		var ax := Vector3(-(b.vel as Vector2).y, 0, (b.vel as Vector2).x)
		if ax.length() > 0.05:
			node.basis = Basis(ax.normalized(), -float(b.spin)).scaled(Vector3.ONE * 1.5)
		# On les ramasse en passant : une main se tend.
		if p.vehicle == null and p.alive and next.distance_to(p.pos2) < 0.95 and p.hop < 0.5:
			b.got = true
			got += 1
			engaged = true
			p.model.hands().begin("grab", node.global_position, Callable(), 0.0, [0.04, 0.12, 0.08])
			g.sound.play("phone_click", -8.0, 0.12)
			g.effects.twinkle(next, g._ground_at(next))
			drop(node)


func context() -> Array:
	return ["Rendre", "Rendre les oranges (%d)" % got] if phase in ["back", "roll"] and got > 0 and near(man, 2.2) else []


func action() -> void:
	reward(man, DATA.PAY.spill if got >= COUNT / 2 else 5, line("spill", "thanks" if got >= COUNT / 2 else "few"))
	if got >= COUNT / 2 and p.health < 100.0:
		p.health = minf(100.0, p.health + 25.0)
	for i in got:
		var o := piece("o_orange_0")
		var a := i * 2.4
		o.position = crate.position + Vector3(cos(a) * 0.16, 0.12 + 0.05 * (i / 4), sin(a) * 0.1)
		o.scale = Vector3.ONE * 1.4
	finish(got >= COUNT / 2)


func status() -> String:
	if not engaged:
		return ""
	return {"roll": "Rattrape les oranges : %d / %d" % [got, COUNT], "back": "Rapporte-les-lui"}.get(phase, "")


func gone() -> void:
	if is_instance_valid(man):
		man.model.pose = ""
