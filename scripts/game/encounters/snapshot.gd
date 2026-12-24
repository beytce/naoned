extends StreetScene
## Un couple veut une photo : on cadre dans le viseur (le même que celui d'Inès), clic, ils viennent la regarder.

var a: Npc
var b: Npc
var _shown := false


func setup() -> bool:
	var dir: Vector2 = get_meta("spot").dir
	a = actor(at + dir * 0.45, look("f"), "Passante")
	b = actor(at - dir * 0.45, look("m"), "Passant")
	hold_in(a.model, "m_camera_0")
	go("wait")
	return true


func update(delta: float) -> void:
	if not calm(a) or not calm(b):
		finish(false)
		return
	match phase:
		"wait":
			for n: Npc in [a, b]:
				still(n, delta)
				face(n, p.pos2, delta)
			if a.pos2.distance_to(p.pos2) < 9.0 and fmod(t, 8.0) < delta or not _shown and a.pos2.distance_to(p.pos2) < 8.0:
				_shown = true
				a.model.gestures().bye()
				say(a, line("snapshot", "call"), 4.0, false)
		"pose":
			for n: Npc in [a, b]:
				still(n, delta)
				# Ils font face à l'objectif : la caméra regarde du sud.
				n.facing = rotate_toward(n.facing, (p.pos2 - n.pos2).angle(), 6.0 * delta)
			make_room((a.pos2 + b.pos2) / 2.0, 5.5)
			a.model.hands().work = "cheer" if fmod(pt, 5.0) > 2.5 else ""
			b.model.hands().work = "cheer" if fmod(pt + 1.7, 5.0) > 2.9 else ""
			if p.pos2.distance_to(a.pos2) > 14.0:
				hold_in(p.model, "")
				g.hud.toast("Tu es parti avec leur appareil… puis tu l'as reposé sur un banc.", 3.0)
				finish(false)


func context() -> Array:
	if phase == "wait" and near(a, 2.4):
		return ["Aider", "Prendre l'appareil"]
	if phase == "pose" and free_hands():
		return ["Cadrer", "Regarder dans le viseur"]
	return []


func action() -> void:
	if phase == "wait":
		a.model.hands().begin("give", Vector3.INF, func() -> void:
			hold_in(a.model, "")
			hold_in(p.model, "m_camera_0"))
		p.model.hands().begin("receive")
		say(b, line("snapshot", "pose"), 3.0)
		go("pose")
	elif phase == "pose":
		var mid := (a.pos2 + b.pos2) / 2.0
		g.viewfinder.open({"subjects": [a, b], "at": mid, "title": "Pour eux"}, _taken)


## La photo est prise (score 0 … 1) ; négatif : il a reposé l'appareil.
func _taken(score: float) -> void:
	if score < 0.0:
		return
	hold_in(p.model, "")
	a.model.hands().work = ""
	b.model.hands().work = ""
	reward(a, DATA.PAY.snapshot if score > 0.4 else 0, line("snapshot", "thanks" if score > 0.4 else "poor"))
	b.model.hands().begin("salute")
	finish(score > 0.4)


func status() -> String:
	return "Recule un peu et cadre-les bien" if phase == "pose" else ""


func gone() -> void:
	hold_in(p.model, "")
	for n: Npc in [a, b]:
		if is_instance_valid(n):
			hold_in(n.model, "")
