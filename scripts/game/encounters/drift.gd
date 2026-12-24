extends StreetScene
## Une barque à la dérive, le moteur mort, un homme qui fait de grands signes. On la pousse à la nage, ou avec l'étrave
## d'un bateau, jusqu'à toucher le quai.

## Rayon de la coque pour un nageur (m).
const HULL := 1.45

var man: Npc
var boat: Node3D
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var yaw := 0.0
var shore := Vector2.INF
var _bob := 0.0
var _pushed := false
var _hop := -1.0
var _land := Vector2.INF


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	if not spot.has("shore"):
		return false
	pos = at
	shore = spot.shore
	yaw = rng.randf() * TAU
	boat = piece("boat_0", {"paint": Color("#e9e2d0"), "paint2": Color("#2f7f96")})
	man = actor(pos, look("m", "old"), "Pêcheur")
	man.collision_layer = 0
	man.collision_mask = 0
	go("adrift")
	return true


func mark() -> Vector2:
	return pos


func update(delta: float) -> void:
	if not is_instance_valid(man) or not man.alive:
		finish(false)
		return
	_bob += delta
	match phase:
		"adrift":
			# Le courant l'emporte doucement vers le large, jamais bien loin.
			var out := (pos - shore).normalized()
			vel = vel.lerp(out * (0.35 if pos.distance_to(shore) < 42.0 else 0.0), 1.0 - exp(-0.7 * delta))
			_shove(delta)
			var next := pos + vel * delta
			if g.world.is_sea(next + vel.normalized() * 1.4):
				pos = next
			else:
				vel = -vel * 0.2
			yaw += vel.length() * 0.05 * delta
			var d := pos.distance_to(p.pos2)
			man.model.hands().work = "wave" if fmod(t, 7.0) < 4.2 else ""
			if d < 36.0 and fmod(t, 9.0) < delta:
				say(man, line("drift", "help" if d < 9.0 else "call"), 3.6, false)
			_land = g.world.landing(pos, shore - pos, 3.4)
			if _land != Vector2.INF and t > 3.0 and _pushed:
				say(man, "", 0.1, false)
				man.model.hands().work = ""
				man.model.hands().begin("leap", Vector3.INF, Callable(), 0.0, [0.12, 0.5, 0.2])
				_hop = 0.0
				go("ashore")
		"ashore":
			_hop = minf(1.0, _hop + delta / 0.62)
			vel = vel.lerp(Vector2.ZERO, 1.0 - exp(-2.0 * delta))
			if _hop >= 1.0:
				man.collision_layer = Npc.LAYER
				man.collision_mask = 1
				man.pos2 = _land
				g.sound.play("boat_step", -9.0)
				go("thanks")
		"thanks":
			still(man, delta)
			face(man, p.pos2, delta)
			if (p.vehicle == null and not g.swim_side.wet() and man.pos2.distance_to(p.pos2) < 3.2) or pt > 16.0:
				reward(man, DATA.PAY.drift, line("drift", "thanks"))
				finish(true)
			elif man.pos2.distance_to(p.pos2) < 14.0 and p.vehicle == null and not g.swim_side.wet():
				step(man, p.pos2, 2.6, delta, 1.4)
			elif pt < delta * 1.5:
				say(man, "Par ici ! Remontez, que je vous remercie !", 4.0)
	_float(delta)


## Le nageur pousse de l'épaule ; un bateau pousse de l'étrave.
func _shove(delta: float) -> void:
	var by := Vector2.INF
	var force := 0.0
	var v: Vehicle = p.driven
	if v is Boat:
		var nose := v.pos2 + v.forward * float(v.spec.length) * 0.5
		if nose.distance_to(pos) < 3.0 and absf(v.speed) > 0.3:
			by = v.pos2
			force = clampf(absf(v.speed), 1.0, 4.0)
			v.speed *= exp(-1.2 * delta)
	elif g.swim_side.wet() and p.pos2.distance_to(pos) < 2.6:
		by = p.pos2
		# Contre la coque, pas au travers ; elle ne bouge que s'il nage vers elle.
		var off := p.pos2 - pos
		if off.length() < HULL:
			p.pos2 = pos + (off.normalized() if off.length() > 0.05 else (pos - shore).normalized()) * HULL
		force = 1.9 if Controls.move().dot((pos - p.pos2).normalized()) > 0.2 and p.pos2.distance_to(pos) < HULL + 0.45 else 0.0
	if by == Vector2.INF or force <= 0.0:
		return
	engaged = true
	_pushed = true
	goal = shore
	var push := (pos - by).normalized()
	# On l'aide un peu : la poussée se redresse vers le quai.
	push = push.lerp((shore - pos).normalized(), 0.45).normalized()
	vel = vel.lerp(push * force, 1.0 - exp(-2.2 * delta))
	if rng.randf() < delta * 3.0:
		g.effects.droplets(by.lerp(pos, 0.5), Terrain.WATER, 0.3)


func _float(_delta: float) -> void:
	if not is_instance_valid(boat):
		return
	boat.position = Vector3(pos.x, Terrain.WATER + 0.05 + sin(_bob * 1.4) * 0.05, pos.y)
	boat.rotation = Vector3(sin(_bob * 1.1) * 0.05, -yaw, sin(_bob * 1.7 + 0.8) * 0.04)
	if phase == "adrift":
		man.position = Vector3(pos.x, 0, pos.y)
		man.facing = rotate_toward(man.facing, (p.pos2 - pos).angle(), 0.08)
		man.vel2 = Vector2.ZERO


## Debout dans la barque, puis d'un bond sur le quai : la hauteur n'est qu'à l'écran.
func draw(_delta: float) -> void:
	if not is_instance_valid(man) or not is_instance_valid(boat) or not phase in ["adrift", "ashore"]:
		return
	var deck := boat.position + Vector3(0, 0.42, 0)
	if phase == "adrift":
		man.model.global_position = deck
	else:
		var u := smoothstep(0.15, 0.85, _hop)
		man.model.global_position = deck.lerp(here(_land), u) + Vector3(0, sin(u * PI) * 0.7, 0)


func status() -> String:
	return "Pousse la barque jusqu'au quai" if phase == "adrift" and engaged else ""
