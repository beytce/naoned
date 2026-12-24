extends StreetScene
## Un homme en costume, les menottes aux poignets, déboule et supplie. On force la chaîne (il paie), ou on le retient d'un
## coup : les agents qui le cherchent arrivent et disent merci.

const CUT := 2.6

var man: Npc
var agents: Array[Npc] = []
var _cut := 0.0
var _begged := 0.0


func setup() -> bool:
	man = actor(at, look("m", "", ["suit", "shirt", "vest", "coat"]), "Homme aux menottes")
	man.set_meta("outlaw", true)
	man.set_meta("mood", "fear")
	go("come")
	return true


func update(delta: float) -> void:
	if not is_instance_valid(man) or not man.alive:
		finish(false)
		return
	if man.state == Npc.State.KNOCKED or man.busy():
		if phase != "held":
			man.model.hands().work = ""
			say(man, line("fugitive", "caught"), 3.0, false)
			_agents()
			engaged = true
			go("held")
	match phase:
		"come":
			man.model.hands().work = "cuffed"
			if p.vehicle or man.pos2.distance_to(p.pos2) > 30.0:
				travel(man, at, 2.0, delta)
			elif travel(man, p.pos2, 5.6, delta, 2.0):
				face(man, p.pos2, delta)
				_begged -= delta
				if _begged < 0.0:
					_begged = 6.0
					say(man, line("fugitive", "call"), 4.0, false)
			if pt > 32.0:
				# Trop tard : ils l'ont vu.
				_agents()
				g.npcs._flee(man, p.pos2, [], 10.0)
				finish(false)
		"cut":
			still(man, delta)
			man.facing = rotate_toward(man.facing, p.facing, 8.0 * delta)
			man.model.hands().work = "cuffed"
			p.vel2 = Vector2.ZERO
			p.model.hands().work = "heave"
			p.model.hands().work_at = here(man.pos2, 0.75)
			_cut += delta
			if fmod(_cut, 0.5) < delta:
				g.sound.play("cuffs", -10.0, 0.2)
				Controls.rumble(0.2, 0.1, 0.06)
			if _cut > 1.2 and not has_meta("hurry"):
				set_meta("hurry", true)
				say(man, line("fugitive", "work"), 2.4, false)
			if Controls.move().length() > 0.5 and _cut > 0.3 or p.stun_time > 0.0:
				p.model.hands().work = ""
				go("come")
			elif _cut >= CUT:
				p.model.hands().work = ""
				man.model.hands().work = ""
				g.sound.play("chain", -8.0)
				g.effects.sparks(man.pos2, g._ground_at(man.pos2) + 0.8)
				man.remove_meta("mood")
				g.police.crime("fugitive", man.pos2)
				man.turn_to = p.pos2
				say(man, line("fugitive", "thanks"), 4.0, false)
				man.model.hands().begin("give", Vector3.INF, func() -> void: side.pay(DATA.PAY.fugitive, false, man.pos2))
				finish(true)
				go("free")
		"free":
			if pt > 1.6:
				man.model.hands().haste = 1.0
				travel(man, at + (man.pos2 - p.pos2).normalized() * 60.0, 6.8, delta)
		"held":
			for a in agents:
				if calm(a):
					if travel(a, man.pos2, 6.4, delta, 1.2):
						face(a, man.pos2, delta)
			var there := agents.filter(func(a: Npc) -> bool: return calm(a) and a.pos2.distance_to(man.pos2) < 2.2)
			if man.state in [Npc.State.WORK, Npc.State.WALK, Npc.State.FLEE] and pt > 1.0:
				man.state = Npc.State.WORK
				man.vel2 = Vector2.ZERO
				man.model.hands().work = "cuffed"
				still(man, delta)
			if not there.is_empty() and pt > 2.0 or pt > 22.0:
				var a: Npc = there[0] if not there.is_empty() else null
				if a and p.pos2.distance_to(a.pos2) < 9.0:
					reward(a, 80, line("fugitive", "agent"))
				finish(true)


## Deux agents arrivent au pas de course, hors champ d'abord. Ils ne s'intéressent qu'à lui.
func _agents() -> void:
	for i in 2:
		var node := StreetSpots.unseen(g, man.pos2, 16.0, 34.0, rng)
		if node == Vector2.INF:
			continue
		var a := actor(node, LOOKS.officer(rng.randi(), NpcManager.POLICE_LOOK), "Agent")
		a.set_meta("friendly", true)
		agents.append(a)


func context() -> Array:
	return ["Libérer", "Forcer ses menottes"] if phase == "come" and near(man, 2.4) and free_hands() else []


func action() -> void:
	_cut = 0.0
	var behind := man.pos2 - Vector2.from_angle(man.facing) * 0.7
	p.facing = (man.pos2 - p.pos2).angle()
	if g.world.clear_path(p.pos2, behind, 0.25):
		man.facing = p.facing
	go("cut")


func status() -> String:
	return "Tu forces les menottes… %d %%" % int(100.0 * minf(1.0, _cut / CUT)) if phase == "cut" else ""


func gone() -> void:
	p.model.hands().work = ""
