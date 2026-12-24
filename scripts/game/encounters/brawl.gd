extends StreetScene
## Deux hommes se disputent une place de stationnement. Le ton monte. On s'interpose, ou on les laisse se battre.

var a: Npc
var b: Npc
var _word := 0.0
var _turn := false
var _punch := 0.0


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
				still(e[0], delta)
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
				if _punch < 0.0:
					_punch = 0.95
					_turn = not _turn
					var h := a if _turn else b
					var v := b if _turn else a
					h.model.hands().begin("shove")
					v.stagger = 0.5
					v.vel2 = (v.pos2 - h.pos2).normalized() * 1.6
					g.sound.play("punch", -14.0 - at.distance_to(p.pos2) * 0.4, 0.1)
				if pt > 11.0:
					# L'un des deux va au tapis.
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
	for n: Npc in [a, b]:
		if is_instance_valid(n):
			n.model.hands().work = ""
			n.stagger = 0.45
			n.vel2 = (n.pos2 - at).normalized() * 3.0
	go("parted")
