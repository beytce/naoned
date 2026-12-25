extends StreetScene
## Deux petites frappes et un passant dos au mur. Les cogner, ou leur montrer une arme à feu : ils détalent.

var victim: Npc
var thugs: Array[Npc] = []
var _word := 2.0
## La victime laisse cette place à la bagarre (m).
const AWAY := 3.4


func setup() -> bool:
	var dir: Vector2 = get_meta("spot").dir
	victim = actor(at, look("", "old"), "Passant", dir.angle())
	for i in 2:
		var q: Vector2 = g.world.free_spot(at + dir * 1.25 + dir.orthogonal() * (0.75 if i == 0 else -0.75))
		var n := actor(q, look("m", "young", ["hoodie", "jacket", "tank", "tee"]), "Petite frappe", (at - q).angle())
		n.set_meta("outlaw", true)
		n.brave = true
		thugs.append(n)
	hold_in(victim.model, "m_shopping_0")
	go("threat")
	return true


func update(delta: float) -> void:
	match phase:
		"threat":
			if not calm(victim):
				finish(false)
				return
			still(victim, delta)
			victim.model.hands().work = "cower"
			victim.set_meta("mood", "fear")
			for n in thugs:
				if not calm(n):
					_turn_on_him()
					return
				still(n, delta)
				face(n, victim.pos2, delta)
			thugs[0].model.hands().work = "aim_at"
			thugs[1].model.hands().work = "argue"
			_word -= delta
			if _word < 0.0 and at.distance_to(p.pos2) < 22.0:
				_word = 3.2
				if rng.randf() < 0.55:
					say(thugs[0], line("racket", "thug"), 2.4, false)
				else:
					say(victim, line("racket", "victim"), 2.4, false)
			if g._debug_aim or Input.is_action_pressed("aim") and preload("res://data/weapons.gd").WEAPONS[p.weapon].kind == "gun":
				if p.vehicle == null and p.pos2.distance_to(at) < 11.0 and Vector2.from_angle(p.facing).dot((at - p.pos2).normalized()) > 0.6:
					_scatter()
					return
			if pt > 26.0 and at.distance_to(p.pos2) < 40.0 and not engaged:
				# Personne n'est venu : ils prennent tout et s'en vont.
				hold_in(victim.model, "")
				hold_in(thugs[1].model, "m_shopping_0")
				for n in thugs:
					g.npcs._flee(n, victim.pos2, [], 8.0)
				say(victim, "Mes économies…", 3.0)
				finish(false)
		"fight":
			_brace()
			_out_of_the_way(delta)
			var left := thugs.filter(func(n: Npc) -> bool: return is_instance_valid(n) and n.alive and n.state == Npc.State.FIGHT)
			for n in thugs:
				# Un seul debout : il perd courage. Relevé, il s'enfuit.
				if is_instance_valid(n) and n.alive and (n.health < 40.0 and n.state == Npc.State.FIGHT or n.state in [Npc.State.WORK, Npc.State.WALK]):
					g.npcs._flee(n, p.pos2, DATA.SAY.racket.scared, 9.0)
			if left.is_empty() and pt > 0.6:
				go("safe")
		"safe":
			_brace()
			if not calm(victim):
				finish(false)
				return
			victim.model.hands().work = ""
			victim.set_meta("mood", "happy")
			goal = victim.pos2
			if p.vehicle == null and victim.pos2.distance_to(p.pos2) < 34.0:
				if travel(victim, p.pos2, 4.6, delta, 1.8) and pt > 0.8:
					reward(victim, DATA.PAY.racket, line("racket", "thanks"))
					finish(true)
			else:
				still(victim, delta)
			if pt > 30.0:
				finish(true)


## Il laisse la place aux coups : quelques pas en arrière, puis il se fait tout petit.
func _out_of_the_way(delta: float) -> void:
	if not calm(victim):
		return
	var off := Vector2.ZERO
	var near := INF
	for where: Vector2 in thugs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.alive).map(func(n: Npc) -> Vector2: return n.pos2) + [p.pos2]:
		var d := victim.pos2 - where
		near = minf(near, d.length())
		off += d.normalized() / maxf(0.4, d.length())
	if near < AWAY and off.length() > 0.01 and not (near > AWAY * 0.7 and victim.model.hands().work == "cower"):
		var to := victim.pos2 + off.normalized() * 2.0
		if not g.world.blocked(to, 0.35):
			victim.model.hands().work = ""
			victim.model.hands().haste = 1.0
			step(victim, to, 3.4, delta, 0.2)
			return
	victim.model.hands().haste = 0.0
	victim.model.hands().work = "cower"
	still(victim, delta)
	face(victim, p.pos2, delta)


## Les coups l'effraient, mais il reste là, dos au mur : c'est de lui qu'il s'agit.
func _brace() -> void:
	if is_instance_valid(victim) and victim.alive and victim.state == Npc.State.FLEE:
		victim.state = Npc.State.WORK
		victim.vel2 = Vector2.ZERO


func _turn_on_him() -> void:
	engaged = true
	for n in thugs:
		if not is_instance_valid(n) or not n.alive:
			continue
		n.model.hands().work = ""
		n.provoked = true
		n.threat = p.pos2
		if n.state != Npc.State.KNOCKED:
			n.state = Npc.State.FIGHT
			n.timer = 20.0
	say(thugs[1] if calm(thugs[1]) or is_instance_valid(thugs[1]) else thugs[0], line("racket", "turn"), 2.2, false)
	go("fight")


func _scatter() -> void:
	engaged = true
	for n in thugs:
		if is_instance_valid(n) and n.alive:
			n.model.hands().work = ""
			g.npcs._flee(n, p.pos2, DATA.SAY.racket.scared, 9.0)
	go("safe")


func strike(from: Vector2, _facing: float) -> void:
	if phase == "threat" and from.distance_to(at) < 5.0:
		_turn_on_him()


func context() -> Array:
	return ["Défier", "« Laissez-le tranquille »"] if phase == "threat" and p.vehicle == null and p.alive and p.pos2.distance_to(at) < 4.0 else []


func action() -> void:
	p.model.hands().begin("point", here(at, 1.2))
	_turn_on_him()


func status() -> String:
	return "Mets-les en fuite" if phase == "fight" else ""


func gone() -> void:
	for n in thugs + [victim]:
		if is_instance_valid(n):
			hold_in(n.model, "")
