class_name StreetCrowd
extends StreetScene
## Les badauds (étape 41, lot C) : autour d'un incendie, d'un accident, d'une bagarre, quelques passants s'arrêtent en cercle,
## commentent, filment avec leur téléphone, puis s'en vont. Et quand le joueur commet un crime grave, il arrive que
## quelqu'un le filme, lui : si son visage est découvert assez longtemps à l'image, la police le reconnaît. On peut
## l'arrêter : lui faire peur, le frapper, ou lui prendre son téléphone.

const R := preload("res://data/rescue.gd")

var rescue: Object
## {at, ring (m), left (s), key}
var events: Array[Dictionary] = []
## {n, ev, stay, angle, film, there}
var watchers: Array[Dictionary] = []
## Celui qui filme le joueur : {n, got (s de film utile), t, kind, pos} ; {} : personne.
var filmer := {}
var _next_film := 0.0
var _look := 0.0
## Le joueur a déjà appris ce que veut dire être filmé.
var told := false


## Il se passe quelque chose à where : on regarde pendant seconds. Le même événement ne compte qu'une fois.
func watch(key: String, where: Vector2, seconds: float, ring := 0.0) -> void:
	for e in events:
		if e.key == key:
			e.at = where
			e.left = maxf(e.left, seconds)
			return
	events.append({"key": key, "at": where, "left": seconds, "ring": ring})


func step_all(delta: float) -> void:
	_next_film -= delta
	for e in events.duplicate():
		e.left -= delta
		if e.left <= 0.0:
			events.erase(e)
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_recruit()
	for w in watchers.duplicate():
		_watcher(w, delta)
	if not filmer.is_empty():
		_filming(delta)


func _recruit() -> void:
	if watchers.size() >= int(R.GAWK.max):
		return
	for e in events:
		if e.left < 3.0 or (e.at as Vector2).distance_to(p.pos2) > 60.0:
			continue
		for n: Npc in g.npcs.npcs:
			if not _idle(n) or n.pos2.distance_to(e.at) > float(R.GAWK.from) or n.has_meta("watched"):
				continue
			var spot := _place(e, n)
			if spot == Vector2.INF:
				continue
			n.set_meta("watched", true)
			_take(n)
			watchers.append({"n": n, "ev": e, "stay": rng.randf_range(R.GAWK.stay[0], R.GAWK.stay[1]), "spot": spot, "film": rng.randf() < float(R.GAWK.film), "there": 0.0, "said": false})
			return


## Un passant qui se promène, sans rien de prévu.
func _idle(n: Npc) -> bool:
	return n.alive and n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] and not n.police and not n.has_meta("worker") and not n.has_meta("gang") and not n.has_meta("calling") \
		and not n.has_meta("shopper") and not n.has_meta("heist_guard") and g.world.interior_at(n.pos2) == null


func _take(n: Npc) -> void:
	if n.chat_with != null and is_instance_valid(n.chat_with):
		n.chat_with.chat_with = null
	n.chat_with = null
	n.state = Npc.State.WORK
	n.set_meta("worker", true)
	n.set_meta("scene", id)
	people.append(n)


## Une place libre dans le cercle, du côté d'où il vient, à bonne distance des autres.
func _place(e: Dictionary, n: Npc) -> Vector2:
	var from: float = (n.pos2 - (e.at as Vector2)).angle()
	for k: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6]:
		var r: float = float(e.ring) + rng.randf_range(R.GAWK.ring[0], R.GAWK.ring[1])
		var q: Vector2 = (e.at as Vector2) + Vector2.from_angle(from + k) * r
		if g.world.blocked(q, 0.5) or g.world.net.on_street(q, 0.3, false) and k == 0.0 or not g.world.clear_path(q, e.at, 0.05):
			continue
		if watchers.any(func(w: Dictionary) -> bool: return (w.spot as Vector2).distance_to(q) < 1.3):
			continue
		return q
	return Vector2.INF


func _watcher(w: Dictionary, delta: float) -> void:
	var n: Npc = w.n
	if not is_instance_valid(n) or not n.alive or n.busy() or n.state == Npc.State.BUS:
		watchers.erase(w)
		if is_instance_valid(n):
			_drop_phone(n)
			_let_go(n)
		return
	hold(n)
	var hands := n.model.hands()
	w.stay -= delta
	if w.stay <= 0.0 or w.ev.left <= 0.0:
		hands.work = ""
		if hands.quiet():
			watchers.erase(w)
			_let_go(n)
		return
	var hurry := 3.4 if (w.spot as Vector2).distance_to(n.pos2) > 4.0 else 1.6
	var there := travel(n, w.spot, hurry, delta, 0.6) if n.pos2.distance_to(w.spot) > 7.0 else step(n, w.spot, hurry, delta, 0.45)
	if not there and w.there <= 0.0:
		return
	w.there += delta
	still(n, delta)
	face(n, w.ev.at, delta, 6.0)
	if w.film:
		hands.work = "film" if w.there > 0.5 else ""
	if not w.said and w.there > 1.0 + fmod(float(n.id_number()), 4.0):
		w.said = true
		if rng.randf() < 0.6:
			say(n, R.SAY.gawk[rng.randi() % R.SAY.gawk.size()], 2.4, not w.film)


func _let_go(n: Npc) -> void:
	n.model.hands().work = ""
	release(n)


func _drop_phone(n: Npc) -> bool:
	var from: Vector3 = n.model.hands().lose_camera()
	n.model.hands().work = ""
	if from == Vector3.INF:
		return false
	g.effects.dropped(from, Color("#23222b"), g._ground_at(n.pos2))
	g.city_audio.play_at("can_bounce", n.pos2, -8.0, p.pos2, 26.0)
	return true


# ————————————————————————— On te filme —————————————————————————

## Un crime grave vient d'avoir lieu : quelqu'un sort-il son téléphone ?
func crime_seen(kind: String, _pos: Vector2, sure := false) -> void:
	if not filmer.is_empty() or (_next_film > 0.0 and not sure) or not kind in R.FILM_CRIMES or g._interior != null:
		return
	if not sure and rng.randf() > float(R.FILM.chance):
		_next_film = 8.0
		return
	var best: Npc = null
	var bd := INF
	for n: Npc in g.npcs.npcs:
		var d := n.pos2.distance_to(p.pos2)
		if d < float(R.FILM.from[0]) or d > float(R.FILM.from[1]) or d >= bd:
			continue
		if not (_idle(n) or n.state == Npc.State.FLEE and not n.police and not n.has_meta("gang") and not n.has_meta("worker") and not n.has_meta("calling")):
			continue
		if ViewFrame.shows(n.pos2) and g.world.clear_sight(n.pos2, p.pos2):
			bd = d
			best = n
	if best == null:
		return
	_next_film = float(R.FILM.every)
	_take(best)
	best.vel2 *= 0.3
	best.set_meta("filmer", true)
	best.set_meta("watched", true)
	filmer = {"n": best, "got": 0.0, "t": 0.0, "kind": kind, "blind": 0.0}


## Où elle en est : 0 … 1.
func film_share() -> float:
	return 0.0 if filmer.is_empty() else clampf(filmer.got / float(R.FILM.need), 0.0, 1.0)


func _filming(delta: float) -> void:
	var n: Npc = filmer.n
	if not is_instance_valid(n) or not n.alive or n.busy():
		if is_instance_valid(n):
			n.remove_meta("filmer")
			if _drop_phone(n) and not told:
				g.hud.toast("Le téléphone est tombé : plus de vidéo.", 2.6)
			_let_go(n)
		filmer = {}
		return
	hold(n)
	filmer.t += delta
	still(n, delta)
	face(n, p.pos2, delta, 7.0)
	n.model.hands().work = "film"
	if n.model.life:
		n.model.vital().feel("scared")
	var d := n.pos2.distance_to(p.pos2)
	# Il voit le joueur arriver sur lui, ou une arme pointée sur lui : il lâche tout et se sauve.
	var aimed: bool = p.vehicle == null and p.model.gestures().aiming and absf(angle_difference(p.facing, (n.pos2 - p.pos2).angle())) < 0.16 and d < 16.0
	if aimed or (d < 3.4 and p.weapon != "fists" and p.vehicle == null):
		n.remove_meta("filmer")
		_drop_phone(n)
		_let_go(n)
		say(n, "D'accord, d'accord ! Je filme pas !", 2.4, false)
		g.npcs._flee(n, p.pos2, [], 5.0)
		filmer = {}
		g.hud.toast("Il a lâché son téléphone.", 2.2)
		return
	var clear: bool = d < 26.0 and g.world.clear_sight(n.pos2, p.pos2) and not g.police.smoke.blocks(n.pos2, p.pos2)
	if filmer.t > 0.7 and clear:
		filmer.got += delta
	elif not clear:
		filmer.blind += delta
	if not told and filmer.t > 0.9:
		told = true
		g.hud.toast("Quelqu'un te filme ! Fais-lui lâcher son téléphone, ou cache-toi.", 4.0)
	if filmer.got >= float(R.FILM.need):
		_posted(n)
	elif filmer.blind > 6.0 or d > 45.0:
		n.remove_meta("filmer")
		_let_go(n)
		filmer = {}


## La vidéo est en ligne.
func _posted(n: Npc) -> void:
	var police: Police = g.police
	var kind: String = filmer.kind
	filmer = {}
	n.remove_meta("filmer")
	if p.mask_on:
		say(n, "Zut, il est masqué…", 2.6, false)
	else:
		say(n, "C'est en ligne !", 2.6, false)
		if police.stars == 0:
			police.alarm(kind, p.pos2, true)
		police.identified = true
		if p.vehicle:
			police.known_car = p.vehicle
		g.hud.toast("La vidéo tourne partout : la police connaît ton visage.", 4.0)
		rescue.news("video")
	_let_go(n)
	g.npcs._flee(n, p.pos2, [], 4.0)


## Le joueur, tout près, peut lui prendre son téléphone.
func grab_context() -> Array:
	if filmer.is_empty() or p.vehicle or not is_instance_valid(filmer.n) or (filmer.n as Npc).pos2.distance_to(p.pos2) > 1.9:
		return []
	return ["Prendre", "Prendre le téléphone"]


func grab() -> void:
	var n: Npc = filmer.n
	filmer = {}
	n.remove_meta("filmer")
	p.facing = (n.pos2 - p.pos2).angle()
	p.model.hands().begin("snatch", hands_of(n))
	n.model.hands().lose_camera()
	n.model.hands().work = ""
	n.model.hands().begin("despair", Vector3.INF)
	g.sound.play("snatch", -14.0, 0.1)
	say(n, "Hé ! Mon téléphone !", 2.4, false)
	g.hud.toast("Vidéo effacée.", 2.2)
	_let_go(n)
	g.npcs._flee(n, p.pos2, [], 5.0)


func clear_all() -> void:
	for w in watchers:
		if is_instance_valid(w.n):
			_let_go(w.n)
	watchers.clear()
	events.clear()
	if not filmer.is_empty() and is_instance_valid(filmer.n):
		(filmer.n as Npc).remove_meta("filmer")
		_let_go(filmer.n)
	filmer = {}
