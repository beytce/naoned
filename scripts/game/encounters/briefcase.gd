extends StreetScene
## Un homme pressé oublie sa mallette sur le trottoir. La rendre : cinquante euros. La garder : quatre cents… et deux
## Chapeaux-Melon qui la cherchaient aussi.

var man: Npc
var case_: MeshInstance3D
var goons: Array[Npc] = []
var _case_at := Vector2.ZERO
var _to := Vector2.ZERO
var _kept := 0.0


func setup() -> bool:
	var dir: Vector2 = get_meta("spot").dir
	_to = at + dir * 34.0
	man = actor(at, look("m", "", ["suit", "coat"]), "Homme pressé", dir.angle())
	hold_in(man.model, "m_briefcase_0")
	go("rush")
	return true


func mark() -> Vector2:
	return _case_at if phase == "alone" else (man.pos2 if is_instance_valid(man) else at)


func update(delta: float) -> void:
	match phase:
		"rush":
			if not calm(man):
				finish(false)
				return
			still(man, delta)
			man.model.hands().work = "hail" if fmod(t, 5.0) < 2.5 else ""
			if fmod(t, 7.0) < delta and at.distance_to(p.pos2) < 26.0:
				say(man, line("briefcase", "owner"), 2.6, false)
			if man.pos2.distance_to(p.pos2) < 14.0 and ViewFrame.shows(man.pos2) and pt > 1.6 or t > 45.0:
				man.model.hands().work = ""
				_case_at = g.world.free_spot(man.pos2 + Vector2(0.45, 0.35))
				hold_in(man.model, "")
				case_ = piece("o_briefcase_0")
				put(case_, _case_at, 0.6)
				g.sound.play("skid_shoe", -18.0)
				say(man, "Zut, mon taxi !", 2.2, false)
				go("alone")
		"alone":
			_walk_off(delta)
			if pt > 38.0:
				finish(false)
		"mine":
			_walk_off(delta)
			goal = man.pos2 if calm(man) else Vector2.INF
			_kept += delta
			if _kept > 26.0 or not calm(man) or man.pos2.distance_to(p.pos2) > 75.0:
				_keep()
		"goons":
			var up := goons.filter(func(n: Npc) -> bool: return is_instance_valid(n) and n.alive and not n.state in [Npc.State.FLEE, Npc.State.DEAD])
			for n in goons:
				if not is_instance_valid(n) or not n.alive or n.state != Npc.State.WORK:
					continue
				if travel(n, p.pos2, 6.0, delta, 5.0) and pt > 1.0:
					say(n, line("briefcase", "goons"), 2.0, false)
					n.provoked = true
					n.threat = p.pos2
					n.state = Npc.State.FIGHT
					n.timer = 22.0
			if up.is_empty() or pt > 40.0:
				finish(false)


func _walk_off(delta: float) -> void:
	if not calm(man):
		return
	if travel(man, _to, 3.1, delta, 1.5):
		man.model.hands().work = "hail" if fmod(t, 4.0) < 2.0 else ""


## Il l'a gardée : elle s'ouvre, l'argent est à lui, et on l'a vu.
func _keep() -> void:
	hold_in(p.model, "")
	side.pay(DATA.PAY.stolen_case, false, p.pos2)
	g.hud.toast(line("briefcase", "kept"), 4.0)
	g.sound.play("cupboard", -8.0)
	for i in 2:
		var q := StreetSpots.unseen(g, p.pos2, 20.0, 40.0, rng)
		if q == Vector2.INF:
			continue
		var n := actor(q, LOOKS.member(rng, LOOKS.MELON), "Chapeau-Melon")
		n.set_meta("outlaw", true)
		n.brave = true
		goons.append(n)
	goal = Vector2.INF
	if goons.is_empty():
		finish(false)
	else:
		go("goons")


func context() -> Array:
	if phase == "alone" and free_hands() and p.pos2.distance_to(_case_at) < 1.5:
		return ["Ramasser", "Ramasser la mallette"]
	if phase == "mine" and near(man, 2.4):
		return ["Rendre", "Lui rendre sa mallette"]
	return []


func action() -> void:
	if phase == "alone":
		go("lift")
		p.facing = (_case_at - p.pos2).angle()
		p.model.hands().begin("stoop", Vector3.INF, func() -> void:
			drop(case_)
			hold_in(p.model, "m_briefcase_0")
			g.sound.play("draw_cloth", -12.0)
			g.hud.toast("Une mallette. Elle est lourde. Son propriétaire est encore en vue.", 3.5)
			go("mine"), 0.5)
	elif phase == "mine":
		hold_in(p.model, "")
		man.model.hands().work = ""
		hold_in(man.model, "m_briefcase_0")
		g.gestures.talk(man)
		reward(man, DATA.PAY.briefcase, line("briefcase", "thanks"))
		finish(true)


func status() -> String:
	match phase:
		"mine": return "Rends la mallette, ou garde-la (%d s)" % maxi(0, int(26.0 - _kept))
		"goons": return "Deux Chapeaux-Melon veulent la mallette"
	return ""


func gone() -> void:
	hold_in(p.model, "")
	if is_instance_valid(man):
		hold_in(man.model, "")
