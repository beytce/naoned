class_name GrandPlace
extends StreetScene
## Un grand lieu où l'on entre (étape 41, lot E) : ce que l'hôtel et la boîte de nuit ont en commun. Le monde qui l'habite
## n'existe que pendant que le joueur est dans la salle : il arrive et repart dans le noir du passage de la porte.
## Poses, verres, musique, marche entre les tables, panique.

var hall_id := ""
var h := {}
var s := {}
var origin := Vector2.ZERO
## Ce que font les mains du joueur (HandWork), et où.
var pose := ""
var pose_at := Vector3.INF
## "" : tout va bien ; "panic" : quelqu'un a sorti une arme.
var mood := ""
var panic_t := 0.0
var live := false
## Les gardes de la maison, et depuis combien de temps une arme est sortie devant eux.
var guards: Array[Npc] = []
var _warned := 0.0
var _bell := 0.0
var _cups := {}
var _loops: Array[AudioStreamPlayer] = []
var _hats: Array[Node3D] = []


func _init(places: Object, id_hall: String) -> void:
	side = places
	g = places.g
	p = places.p
	id = id_hall
	hall_id = id_hall
	rng.randomize()
	h = g.world.halls.behind(id_hall)
	if not h.is_empty():
		s = h.it.def.spots
		origin = Vector2(h.it.def.x, h.it.def.y)


## Une fois le jeu monté : on sera prévenu dans le noir du passage de la porte.
func hook() -> void:
	g.halls.crossed.connect(func(hall: Dictionary, inward: bool, _side: String) -> void:
		if hall.get("id", "") == hall_id:
			if inward:
				enter()
			else:
				leave())


func spot(q: Array) -> Vector2:
	return origin + Vector2(q[0], q[1])


func inside() -> bool:
	return not h.is_empty() and g.world.halls.hall(p.pos2).get("id", "") == hall_id


func enter() -> void:
	if live or h.is_empty():
		return
	live = true
	mood = ""
	panic_t = 0.0
	populate()


func leave() -> void:
	if not live:
		return
	live = false
	pose = ""
	# (Certains sont déjà partis d'eux-mêmes : pas de type ici.)
	for n in people.duplicate():
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			g.npcs.remove(n)
	people.clear()
	for n in _cups:
		if is_instance_valid(_cups[n]):
			_cups[n].queue_free()
	_cups.clear()
	for a in _loops:
		if is_instance_valid(a):
			a.queue_free()
	_loops.clear()
	for t3 in things.duplicate():
		drop(t3)
	things.clear()
	guards.clear()
	_warned = 0.0
	cleared()


## À écrire par chaque lieu : qui est là ; ce qu'il faut oublier en partant ; la vie de tous les jours.
func populate() -> void:
	pass


func cleared() -> void:
	pass


func physics(_delta: float) -> void:
	pass


func reset() -> void:
	leave()


func to_save() -> Dictionary:
	return {}


func from_save(_d: Dictionary) -> void:
	pass


# ————————————————————————— Le monde —————————————————————————

func one(where: Vector2, l: Dictionary, who: String, facing: float, lines: Array = []) -> Npc:
	var n := actor(where, l, who, facing)
	n.set_meta("home", where)
	n.set_meta("way", facing)
	if not lines.is_empty():
		n.set_meta("talk_lines", lines)
	return n


## Tête nue, mains vides.
static func bare(l: Dictionary) -> Dictionary:
	for k in ["hat", "cap", "gear", "backpack", "bag", "stripes", "pattern", "apron", "phone", "umbrella", "neck"]:
		l.erase(k)
	if String(l.get("hair_style", "")) in ["sunhat", "beret", "cap", "beanie", "scarf", "bowler", "straw"]:
		l.hair_style = "bun" if l.has("lips") else "side"
	return l


func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]


## Signes sur la carte : [où, dessin (Minimap._sight)].
func sights() -> Array:
	return []


## Le joueur est occupé ici (table de jeu, piste) : ses boutons sont pour ce lieu.
func playing() -> Object:
	return null


## Où part la vue (m, depuis le joueur ; INF : nulle part) et de combien elle recule.
func outlook() -> Vector2:
	return Vector2.INF


func outlook_far() -> float:
	return 1.3


## Un geste de précision en cours (serrure…), ou nul.
func touch() -> Object:
	return null


## Le temps passe d'un coup (sommeil).
func skip(_seconds: float) -> void:
	pass


func sound_at(file: String, where: Vector2, db: float) -> void:
	g.city_audio.play_at(file, where, db, p.pos2, 30.0)


func loop(file: String, db: float, bus := "Ambiance") -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = Settings.bus(bus)
	if ResourceLoader.exists("res://assets/sounds/%s.ogg" % file):
		var o: AudioStreamOggVorbis = load("res://assets/sounds/%s.ogg" % file).duplicate()
		o.loop = true
		a.stream = o
	else:
		var w: AudioStreamWAV = load("res://assets/sounds/%s.wav" % file).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
		a.stream = w
	a.volume_db = db
	g.add_child(a)
	a.play()
	_loops.append(a)
	return a


## Une coupe à la main droite (elle reste debout, quel que soit le bras).
func cup(n: Npc, on: bool, model := "gm_flute_0") -> void:
	if on and not _cups.has(n):
		var mi := piece(model)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cups[n] = mi
	elif not on and _cups.has(n):
		drop(_cups[n])
		_cups.erase(n)


func draw(_delta: float) -> void:
	for n in _cups:
		if is_instance_valid(n) and is_instance_valid(_cups[n]):
			var c: MeshInstance3D = _cups[n]
			c.visible = n.model.is_visible_in_tree() and n.seen
			if c.visible:
				c.global_transform = Transform3D(Basis(Vector3.UP, -n.model.rotation.y).scaled(Vector3.ONE * 1.5), n.model.fore_r.global_transform * Vector3(0.05, -0.23, 0.0))


## Marcher dans la salle, en contournant meubles et gens. Vrai : arrivé.
func walk(n: Npc, to: Vector2, speed: float, delta: float, close := 0.55) -> bool:
	var left := n.pos2.distance_to(to)
	if left < close:
		still(n, delta)
		return true
	# Le prochain coin à contourner ne se recalcule que quatre fois par seconde.
	var turn: Dictionary = n.get_meta("turn", {})
	if turn.is_empty() or (turn.to as Vector2).distance_to(to) > 0.6 or float(turn.t) <= 0.0 or n.pos2.distance_to(turn.via) < 0.35:
		turn = {"to": to, "via": g.world.halls.toward(n.pos2, to), "t": 0.25 + 0.01 * (n.get_instance_id() % 9)}
		n.set_meta("turn", turn)
	turn.t = float(turn.t) - delta
	var by: Vector2 = (turn.via as Vector2) - n.pos2
	n.vel2 = n.vel2.lerp(by.normalized() * minf(speed, left * 3.0 + 0.5), 1.0 - exp(-7.0 * delta))
	n.facing = rotate_toward(n.facing, n.vel2.angle(), 9.0 * delta)
	n.step_move(delta)
	return false


## Il est assis : à sa place, tourné comme son siège.
func seated(n: Npc, delta: float) -> void:
	n.pos2 = n.pos2.move_toward(n.get_meta("home"), delta * 1.5)
	n.vel2 = Vector2.ZERO
	n.facing = rotate_toward(n.facing, float(n.get_meta("way")), 6.0 * delta)
	n.set_meta("seated", true)


# ————————————————————————— La panique —————————————————————————

func scare(from: Vector2, lines: Array) -> void:
	if mood == "panic" or not live:
		return
	mood = "panic"
	panic_t = 0.0
	_bell = 0.0
	g._impact(0.05, 0.3)
	var i := 0
	for n in people:
		if not is_instance_valid(n) or not n.alive or n.has_meta("guard"):
			continue
		i += 1
		cup(n, false)
		n.model.hands().work = ""
		n.model.vital().feel("fear")
		n.set_meta("run", i)
		n.remove_meta("seated")
		if i % 3 == 0:
			n.say(pick(lines), 2.2, true)
		if i % 2:
			n.model.hands().begin("startle")
	alarmed(from)


func alarmed(_from: Vector2) -> void:
	pass


## Trois sur quatre se sauvent par la porte (un tambour sombre où ils disparaissent), les autres se font tout petits.
func flee(delta: float, bell := true) -> void:
	panic_t += delta
	_bell -= delta
	if bell and _bell <= 0.0 and panic_t < 40.0:
		_bell = 1.3
		g.sound.play("alarm_bell", -7.0)
	for n in people:
		if not is_instance_valid(n) or not n.alive or not n.has_meta("run") or n.state == Npc.State.KNOCKED or n.has_meta("gone"):
			continue
		var i: int = n.get_meta("run")
		hold(n)
		if n.state != Npc.State.WORK:
			continue
		n.model.sit = move_toward(n.model.sit, 0.0, delta * 5.0)
		if i % 4 == 0 or n.has_meta("stays"):
			still(n, delta)
			n.model.hands().work = "cower"
		elif panic_t > 0.4 + 0.1 * i:
			var gate: Vector2 = h.landing
			if absf(n.pos2.x - gate.x) < 0.75 and n.pos2.y > gate.y - 2.6:
				n.vel2 = Vector2((gate.x - n.pos2.x) * 2.0, 4.2)
				n.facing = rotate_toward(n.facing, PI / 2.0, 9.0 * delta)
				n.step_move(delta)
				if n.pos2.y > gate.y - 0.75:
					n.set_meta("gone", true)
					n.pos2 = gate + Vector2(0, 0.6)
					g.npcs.set_present(n, false)
			else:
				walk(n, gate + Vector2(0, -2.2), 5.0, delta, 0.3)


## Une arme sortie devant un garde : on le prie de la ranger, puis c'est la panique.
func watch(delta: float, line: String, panic: Array) -> void:
	if p.weapon == "fists" or not p.alive:
		_warned = maxf(0.0, _warned - delta)
		return
	var close: Npc = null
	for n in guards:
		if calm(n) and n.pos2.distance_to(p.pos2) < 13.0 and g.world.clear_sight(n.pos2, p.pos2):
			close = n
	if close == null:
		return
	if _warned <= 0.0:
		close.say(line, 3.0, true)
		close.model.hands().begin("halt")
	_warned += delta
	face(close, p.pos2, delta)
	if _warned > 4.0:
		scare(p.pos2, panic)


## Les vigiles passent à l'action.
func sic(n: Npc, where: Vector2, arm := "taser") -> void:
	if not is_instance_valid(n) or not n.alive or n.state == Npc.State.KNOCKED:
		return
	n.model.sit = 0.0
	n.set_meta("arm", arm)
	n.brave = true
	n.provoked = true
	n.threat = where
	n.state = Npc.State.FIGHT
	n.timer = 60.0
