extends StreetScene
## Deux hommes se disputent une place de stationnement. Le ton monte. On s'interpose, ou on les laisse se battre.

var a: Npc
var b: Npc
var _word := 0.0
var _turn := false
var _punch := 0.0
## Le coup parti : qui le prend, dans combien de temps.
var _lands := {}


func setup() -> bool:
	var dir: Vector2 = get_meta("spot").dir
	a = actor(at + dir * 0.62, look("m", "", ["shirt", "tee", "tank", "vest", "overalls"]), "Automobiliste", (-dir).angle())
	b = actor(at - dir * 0.62, look("m", "", ["shirt", "suit", "coat", "jacket"]), "Automobiliste", dir.angle())
	for n: Npc in [a, b]:
		n.set_meta("outlaw", true)
	go("words")
	return true


func update(delta: float) -> void:
	var up := calm(a) and calm(b)
	match phase:
		"words", "blows":
			if not up:
				_one_down()
				return
			for e: Array in [[a, b], [b, a]]:
				if phase == "words":
					still(e[0], delta)
				else:
					_spar(e[0], e[1], delta)
				face(e[0], e[1].pos2, delta)
				e[0].model.hands().work = "argue" if phase == "words" else ""
			_word -= delta
			if _word < 0.0 and a.pos2.distance_to(p.pos2) < 22.0:
				_word = 2.6
				_turn = not _turn
				say(a if _turn else b, line("brawl", "a" if _turn else "b"), 2.3, false)
			if phase == "words" and a.pos2.distance_to(p.pos2) < 14.0 and pt > 9.0:
				go("blows")
				g.npcs._gather_round(at, 11.0)
			if phase == "blows":
				_punch -= delta
				if _punch < 0.0 and pt < 10.4:
					_punch = rng.randf_range(0.75, 1.25)
					_turn = not _turn if rng.randf() < 0.75 else _turn
					var h := a if _turn else b
					var v := b if _turn else a
					h.model.gestures().strike("fists", false, h.pos2.distance_to(v.pos2))
					_lands = {"by": h, "on": v, "t": FigureActs.lands_after("fists")}
				if not _lands.is_empty():
					_lands.t = float(_lands.t) - delta
					if _lands.t <= 0.0:
						_struck(_lands.by, _lands.on)
						_lands = {}
				if pt > 11.0:
					# L'un des deux va au tapis.
					a.model.gestures().strike("fists", true, a.pos2.distance_to(b.pos2))
					b.struck = "upper"
					g.sound.play("punch", -9.0 - at.distance_to(p.pos2) * 0.4)
					g.npcs.hurt(b, 20.0, a.pos2, true, 0.0, false)
					g.npcs.knock_flight(b, (b.pos2 - a.pos2).normalized() * 3.0, 1.0)
					say(a, "Voilà. La place est à moi.", 3.0)
					finish(false)
		"parted":
			for e: Array in [[a, b], [b, a]]:
				if calm(e[0]):
					var back: Vector2 = at + (e[0].pos2 - at).normalized() * 1.7
					step(e[0], back, 2.4, delta, 0.2)
					face(e[0], p.pos2, delta, 12.0)
			if pt > 0.9 and up:
				say(b, line("brawl", "calm"), 3.0)
				reward(a, DATA.PAY.brawl, line("brawl", "thanks"))
				finish(true)


## En garde, à distance de bras : chacun son côté, à petits pas.
func _spar(n: Npc, other: Npc, delta: float) -> void:
	var way := (n.pos2 - other.pos2).normalized()
	var mid := (n.pos2 + other.pos2) * 0.5
	var to := mid.lerp(at, 0.5) + way.rotated(delta * 0.5) * MeleeRing.RING.hit * 0.52
	n.model.shuffle = true
	n.vel2 = n.vel2.lerp(((to - n.pos2) * 6.0).limit_length(1.9), 1.0 - exp(-12.0 * delta))
	n.step_move(delta)
	n.model.gestures().fists().ready = 0.4


func _struck(h: Npc, v: Npc) -> void:
	if not calm(h) or not calm(v):
		return
	var move: Dictionary = FigureBrawl.DATA.MOVES.get(h.model.gestures().fists().move, {})
	v.model.vital().hit(v.pos2 - h.pos2, 0.5, move.get("where", ""), move.get("side", 0.0))
	v.vel2 += (v.pos2 - h.pos2).normalized() * 2.2
	g.sound.play("punch", -12.0 - at.distance_to(p.pos2) * 0.4, 0.12)
	g.effects.star(v.pos2, g._ground_at(v.pos2))


## Le joueur (ou un autre) a tranché à sa façon.
func _one_down() -> void:
	for n: Npc in [a, b]:
		if calm(n):
			n.model.hands().work = ""
			n.set_meta("mood", "fear")
			say(n, "Hé ! On discutait !", 2.5)
	finish(false)


func context() -> Array:
	return ["Séparer", "S'interposer"] if phase in ["words", "blows"] and p.vehicle == null and p.alive and p.pos2.distance_to(at) < 2.4 else []


func action() -> void:
	p.facing = (at - p.pos2).angle() if p.pos2.distance_to(at) > 0.3 else p.facing
	p.model.hands().begin("shove")
	g.sound.play("draw_cloth", -8.0)
	Controls.rumble(0.3, 0.2, 0.1)
	for n in [a, b]:
		if is_instance_valid(n):
			n.model.hands().work = ""
			n.stagger = 0.45
			n.vel2 = (n.pos2 - at).normalized() * 3.0
	go("parted")
