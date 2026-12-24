extends StreetScene
## Vol à l'arraché : une dame et son sac, un voleur qui le lui arrache et file. On le rattrape à la course ou d'un coup ;
## le sac tombe, on le rend… ou on le garde.

var lady: Npc
var thief: Npc
var bag: MeshInstance3D
var bag_at := Vector2.INF
var _held := false
var _wind := 1.0
var _run := Vector2.INF
var _asked := false


func setup() -> bool:
	var dir: Vector2 = get_meta("spot").dir
	lady = actor(at, look("f", "", ["dress", "coat", "shirt", "jacket"]), "Passante", dir.angle())
	hold_in(lady.model, "m_handbag_0")
	var from: Vector2 = g.world.free_spot(at - dir * 7.0)
	thief = actor(from, look("m", "young", ["hoodie", "jacket", "tee"]), "Voleur", dir.angle())
	thief.set_meta("outlaw", true)
	go("stroll")
	return true


func mark() -> Vector2:
	return lady.pos2 if is_instance_valid(lady) else at


func update(delta: float) -> void:
	match phase:
		"stroll":
			# Elle regarde une vitrine ; il attend que quelqu'un soit là pour voir ? Non : que le joueur approche.
			still(lady, delta)
			var close := lady.pos2.distance_to(p.pos2) < 15.0 and ViewFrame.shows(lady.pos2)
			if not calm(lady) or not calm(thief):
				finish(false)
			elif close or t > 24.0:
				go("rush")
			else:
				step(thief, at - (get_meta("spot").dir as Vector2) * 5.0, 1.2, delta)
		"rush":
			still(lady, delta)
			if not calm(thief) or not calm(lady):
				finish(false)
			elif step(thief, lady.pos2, 7.4, delta, 0.95) or pt > 4.0:
				face(thief, lady.pos2, 1.0)
				face(lady, thief.pos2, 1.0)
				thief.model.hands().begin("snatch")
				lady.model.hands().begin("tugged")
				g.city_audio.play_at("draw_cloth", at, -4.0, p.pos2, 30.0)
				go("tug")
		"tug":
			still(thief, delta)
			if pt > 0.26 and not _held:
				_held = true
				hold_in(lady.model, "")
				hold_in(thief.model, "m_handbag_0")
			if pt > 0.42:
				say(lady, line("snatch", "victim"), 3.0, false)
				lady.set_meta("mood", "fear")
				engaged = lady.pos2.distance_to(p.pos2) < 30.0
				_run = _escape()
				go("flight")
		"flight":
			_lament(delta)
			if not calm(thief) or thief.state != Npc.State.WORK:
				_let_go()
				return
			_wind = maxf(0.0, _wind - delta / 15.0)
			thief.model.hands().haste = 1.0
			if travel(thief, _run, lerpf(5.4, 7.6, _wind), delta, 2.0):
				_run = _escape()
			goal = thief.pos2
			var d := thief.pos2.distance_to(p.pos2)
			if d < 9.0 and not _asked:
				_asked = true
				say(thief, line("snatch", "thief"), 1.6, false)
			if p.vehicle == null and p.alive and d < 1.2 and p.vel2.length() > 5.0:
				# Il lui tombe dessus en courant.
				g.npcs.hurt(thief, 6.0, p.pos2, true, 0.0)
				g.npcs.knock_flight(thief, p.vel2 * 0.5, 2.2)
				g.sound.play("body_fall", -8.0)
				_let_go()
			elif d > 62.0 or pt > 55.0:
				say(lady, "Il a filé… Tant pis. Merci d'avoir essayé.", 4.0)
				finish(false)
		"dropped":
			_lament(delta)
			goal = bag_at
			_thief_away(delta)
		"carried":
			_lament(delta)
			_thief_away(delta)
			goal = lady.pos2
			if not calm(lady):
				hold_in(p.model, "")
				finish(false)
			elif lady.pos2.distance_to(p.pos2) > 55.0:
				hold_in(p.model, "")
				side.pay(DATA.PAY.purse, false, p.pos2)
				g.hud.toast("Tu gardes le sac. +%d € (argent sale)" % DATA.PAY.purse, 3.0)
				g.police.crime("theft", p.pos2, lady)
				finish(false)
			elif lady.pos2.distance_to(p.pos2) < 7.0 and p.vehicle == null:
				lady.set_meta("mood", "happy")
				lady.model.hands().work = ""
				step(lady, p.pos2, 3.2, delta, 1.25)
				face(lady, p.pos2, delta)


## Elle court un peu derrière, s'arrête, les mains sur la tête.
func _lament(delta: float) -> void:
	if not calm(lady):
		return
	if phase == "carried" and lady.pos2.distance_to(p.pos2) < 7.0:
		return
	still(lady, delta)
	face(lady, goal if goal != Vector2.INF else p.pos2, delta)
	lady.model.hands().work = "hail" if fmod(t, 6.0) < 3.4 else ""
	if fmod(t, 6.0) < delta and lady.pos2.distance_to(p.pos2) < 26.0 and phase == "flight":
		say(lady, line("snatch", "victim"), 2.4, false)


func _escape() -> Vector2:
	var away := (thief.pos2 - p.pos2).normalized()
	var best := thief.pos2 + away * 30.0
	var bs := -INF
	for id: String in g.world.nodes:
		var q: Vector2 = g.world.nodes[id].pos
		var d := q.distance_to(thief.pos2)
		if d < 22.0 or d > 55.0 or g.world.is_rural(q):
			continue
		var s := (q - thief.pos2).normalized().dot(away) + rng.randf() * 0.5
		if s > bs:
			bs = s
			best = q
	return best


## Il lâche tout.
func _let_go() -> void:
	thief.model.hands().haste = 0.0
	hold_in(thief.model, "")
	bag_at = g.world.free_spot(thief.pos2)
	bag = piece("o_handbag_0")
	put(bag, bag_at, rng.randf() * TAU)
	g.effects.dust(bag_at, g._ground_at(bag_at))
	if is_instance_valid(thief) and thief.alive:
		say(thief, line("snatch", "caught"), 2.4, false)
	engaged = true
	go("dropped")


func _thief_away(delta: float) -> void:
	if not is_instance_valid(thief) or not thief.alive or not people.has(thief):
		return
	if thief.state == Npc.State.WORK:
		thief.model.hands().haste = 1.0
		if travel(thief, _escape() if _run == Vector2.INF else _run, 6.6, delta, 2.0) or thief.pos2.distance_to(p.pos2) > 45.0:
			release(thief)


func context() -> Array:
	if phase == "dropped" and free_hands() and p.pos2.distance_to(bag_at) < 1.5:
		return ["Ramasser", "Ramasser le sac"]
	if phase == "carried" and near(lady, 2.4):
		return ["Rendre", "Rendre le sac"]
	return []


func action() -> void:
	if phase == "dropped":
		go("lifting")
		p.facing = (bag_at - p.pos2).angle()
		p.model.hands().begin("stoop", Vector3.INF, func() -> void:
			drop(bag)
			hold_in(p.model, "m_handbag_0")
			g.sound.play("draw_cloth", -12.0)
			go("carried"), 0.5)
	elif phase == "carried":
		hold_in(p.model, "")
		hold_in(lady.model, "m_handbag_0")
		lady.model.hands().work = ""
		g.gestures.talk(lady)
		reward(lady, DATA.PAY.snatch, line("snatch", "thanks"))
		finish(true)


func status() -> String:
	return {"flight": "Rattrape le voleur : cours-lui dedans, ou frappe-le", "dropped": "Ramasse le sac", "carried": "Rends le sac à la dame"}.get(phase, "") if engaged else ""


func gone() -> void:
	hold_in(p.model, "")
	for n: Npc in [lady, thief]:
		if is_instance_valid(n):
			hold_in(n.model, "")
			n.model.hands().haste = 0.0
