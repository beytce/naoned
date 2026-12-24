class_name SmugglerCave
extends GrandPlace
## La grotte du Mérou (étape 41, lot E) : des contrebandiers sous la falaise. La nuit ils sont quatre et le patron, avec des
## lampes ; le jour, deux et un qui dort. On passe derrière les piliers, on assomme par derrière, ou on fonce. Pas de police
## ici : personne n'ira se plaindre. Au bout : la malle du patron (crochets, ou pied-de-biche et tant pis pour le bruit) et
## six caisses à sortir dans les bras. Réglages : data/coves.gd (CAVE) ; la salle : data/grand.gd (« grotte »).

const C := preload("res://data/coves.gd")
const K := C.CAVE
const LAMP := Color("#ffd9a0")
## Le premier coup de poing d'un garde n'est pas pour tout de suite : le temps de comprendre.
const GASP := 0.7

## La serrure en cours (HeistTouch), et ce qu'on fait des mains : {what « pick » | « force », at, t}
var hand: HeistTouch
var work := {}
## Journées à attendre avant que tout soit de nouveau là ; malle ouverte ; caisses parties ; grotte connue.
var wait := 0.0
var open := false
var carted: Array[bool] = [false, false, false, false, false, false]
var known := false
## Ils savent que quelqu'un est venu (s) : ceux qui restent cherchent dès l'entrée.
var hot := 0.0
## {n, state « round », « nap », « huh », « search », « gasp », « fight », « out », t, leg, stay, goal, seen, lamp, boss}
var crew: Array[Dictionary] = []
var alert := false
var _lid: MeshInstance3D
var _swing := 0.0
var _boxes: Array[MeshInstance3D] = []
var _took := 0
var _thud := 0.0
## Le temps que ses yeux s'habituent : personne ne le remarque à la seconde où il entre.
var _fresh := 0.0
var _drip := 2.0


func _init(places: Object) -> void:
	super(places, "grotte")


static func _v(q: Array) -> Vector2:
	return Vector2(q[0], q[1])


func dark() -> bool:
	return g.clock.is_open(K.night)


func populate() -> void:
	known = true
	alert = false
	_fresh = 1.6
	g.halls.dims[hall_id] = 0.8
	var full := dark()
	for i in C.SMUGGLERS.size():
		if i >= 2 and not full:
			break
		_add((C.SMUGGLERS[i] as Dictionary).duplicate(true), "Contrebandier", {"rounds": s.rounds[i], "lamp": full})
	if full:
		_add((C.MEROU.look as Dictionary).duplicate(true), C.MEROU.name, {"rounds": s.boss, "lamp": false, "boss": true})
	else:
		var n := _add((C.SMUGGLERS[2] as Dictionary).duplicate(true), "Contrebandier", {"rounds": [[s.nap[0], s.nap[1], 1.0]], "state": "nap"})
		n.facing = PI / 2.0
	_lid = piece("cv_chest_lid_0")
	_swing = 1.0 if open else 0.0
	_boxes.clear()
	for i in (s.crates as Array).size():
		var mi := piece("crate_" + String(K.goods[i]))
		put(mi, spot(s.crates[i]), i * 1.9 + 0.3)
		mi.visible = not carted[i]
		_boxes.append(mi)
	loop("cave_air", -10.0)


func _add(l: Dictionary, who: String, q: Dictionary) -> Npc:
	var legs: Array = q.rounds
	# (On n'arrive jamais nez à nez avec l'un d'eux : il commence sa ronde là où elle est le plus loin de l'entrée.)
	var k := 0
	if q.get("state", "") == "" and not q.has("boss"):
		for i in legs.size():
			if spot(legs[i]).distance_to(h.landing) > spot(legs[k]).distance_to(h.landing):
				k = i
	var n := one(spot(legs[k]), l, who, PI / 2.0, ["…"])
	n.set_meta("guard", true)
	n.set_meta("cave", true)
	n.brave = true
	guards.append(n)
	q.merge({"n": n, "state": "round", "t": 0.0, "leg": k, "stay": 1.0, "goal": n.pos2, "seen": 0.0, "body": false})
	if hot > 0.0 and q.state == "round":
		q.state = "search"
		q.goal = h.landing - Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(2.0, 7.0))
	crew.append(q)
	return n


func cleared() -> void:
	quit()
	crew.clear()
	_boxes.clear()
	_lid = null
	alert = false


func enter() -> void:
	super()
	_took = 0


## Dehors : ils se calment, et on fait les comptes.
func leave() -> void:
	if live:
		hot = 45.0 if alert else 0.0
		if (open or not carted.has(false)) and wait <= 0.0:
			wait = float(K.days) * Heists.DAY
		if _took > 0:
			g._save()
	super()


func skip(seconds: float) -> void:
	hot = 0.0
	if wait > 0.0:
		wait = maxf(0.01, wait - seconds)


func physics(delta: float) -> void:
	hot = maxf(0.0, hot - delta)
	if wait > 0.0:
		wait -= delta
		if wait <= 0.0 and not live:
			open = false
			carted.fill(false)
		elif wait <= 0.0:
			wait = 1.0
	if not live:
		return
	if not inside():
		# (Sorti sans passer par la porte : arrêté, partie rechargée…)
		if g.halls.phase == "":
			leave()
		return
	if _thud > 0.0:
		_thud -= delta
		if _thud <= 0.0:
			noise(p.pos2, 5.0)
	_fresh = maxf(0.0, _fresh - delta)
	_drip -= delta
	if _drip <= 0.0:
		_drip = rng.randf_range(1.2, 4.5)
		sound_at("cave_drip", origin + Vector2(rng.randf_range(2.0, 29.0), rng.randf_range(2.0, 18.0)), -13.0)
	_hands(delta)
	for q in crew:
		_live(q, delta)


# ————————————————————————— Les contrebandiers —————————————————————————

static func _up(n: Variant) -> bool:
	return n != null and is_instance_valid(n) and (n as Npc).alive and not (n as Npc).state in [Npc.State.KNOCKED, Npc.State.DEAD]


func _go(q: Dictionary, state: String) -> void:
	q.state = state
	q.t = 0.0


func _live(q: Dictionary, delta: float) -> void:
	if not is_instance_valid(q.n):
		return
	var n: Npc = q.n
	if not _up(n):
		n.model.hands().work = ""
		if q.state != "out":
			q.state = "out"
		return
	if q.state == "out":
		# Il revient à lui : la tête lourde, et l'envie de savoir qui.
		if n.state in [Npc.State.WORK, Npc.State.WALK, Npc.State.IDLE, Npc.State.FIGHT]:
			_go(q, "search")
			q.goal = p.pos2 if alert else n.pos2
			n.say("Ma tête… Qui a fait ça ?", 2.4, true)
	q.t = float(q.t) + delta
	if q.state == "fight":
		if n.state != Npc.State.FIGHT:
			if p.alive and p.pos2.distance_to(n.pos2) < 26.0 and not Npc.State.KNOCKED == n.state:
				_attack(q)
			else:
				_go(q, "search")
		return
	if n.provoked and q.state != "gasp":
		n.provoked = false
		_spotted(q)
	hold(n)
	n.state = Npc.State.WORK
	_look_out(q, delta)
	match String(q.state):
		"nap":
			n.vel2 = Vector2.ZERO
			n.pos2 = n.get_meta("home")
			n.model.hands().work = "sunbathe"
			q.zzz = float(q.get("zzz", 1.0)) - delta
			if q.zzz <= 0.0:
				q.zzz = 5.5
				n.say("Z z z…", 2.2, true)
				sound_at("snore", n.pos2, -12.0)
		"round":
			n.model.hands().work = ""
			var legs: Array = q.rounds
			var leg: Array = legs[int(q.leg) % legs.size()]
			if float(q.stay) > 0.0:
				q.stay = float(q.stay) - delta
				still(n, delta)
				if q.get("boss", false) and int(q.leg) % legs.size() == 0:
					# Il compte ses billets, penché sur la table basse.
					n.facing = rotate_toward(n.facing, PI / 2.0, 6.0 * delta)
					n.model.hands().work = "count"
				else:
					n.facing += sin(float(q.t) * 1.2 + n.get_instance_id() % 5) * 0.8 * delta
				if float(q.stay) <= 0.0:
					q.leg = (int(q.leg) + 1) % legs.size()
					if n.seen and rng.randf() < 0.16:
						n.say(pick(C.CAVE_SAY.idle), 2.8, true)
			elif walk(n, spot(leg), 1.75, delta):
				q.stay = maxf(0.05, float(leg[2]))
		"huh":
			# Il s'arrête, il tourne la tête et la lampe vers le bruit.
			n.model.hands().work = ""
			still(n, delta)
			face(n, q.goal, delta, 5.0)
			if q.t > 1.1:
				_go(q, "search")
		"search":
			if q.t < 5.0 and not walk(n, q.goal, 3.2, delta, 0.9):
				pass
			else:
				still(n, delta)
				n.facing += sin(float(q.t) * 2.1) * 1.6 * delta
			if q.t > float(K.search):
				if not alert:
					n.say(pick(C.CAVE_SAY.nothing), 2.4, true)
				q.seen = 0.0
				_go(q, "round")
				q.stay = 0.0
		"gasp":
			still(n, delta)
			face(n, p.pos2, delta, 10.0)
			if q.t > GASP:
				_attack(q)


## Ce qu'il voit, ce qu'il entend.
func _look_out(q: Dictionary, delta: float) -> void:
	if q.state in ["gasp", "fight", "out"]:
		return
	var n: Npc = q.n
	var off := p.pos2 - n.pos2
	var d := off.length()
	var nap: bool = q.state == "nap"
	if not nap and _sees(n, off, d):
		# De tout près, tout de suite ; au loin, on a le temps de repasser derrière le pilier.
		q.seen = float(q.seen) + delta / (float(K.spot if dark() else K.alone) * clampf(d / 6.0, 0.18, 1.3)) * (0.6 if p.cover else 1.0)
		if q.seen >= 1.0:
			_spotted(q)
			return
		if q.seen > 0.35 and q.state == "round":
			q.goal = p.pos2
			n.say(pick(C.CAVE_SAY.huh), 2.0, true)
			sound_at("huh", n.pos2, -8.0)
			_go(q, "huh")
		elif q.state in ["huh", "search"]:
			q.goal = p.pos2
	else:
		q.seen = maxf(0.0, float(q.seen) - delta * 0.35)
	# Des pas de course résonnent.
	if p.vel2.length() > Player.WALK + 0.6 and p.hop <= 0.05 and d < float(K.hear) * (0.6 if nap else 1.0):
		_heard(q, p.pos2)
	# Un des leurs par terre.
	if not nap and q.state == "round":
		for o in crew:
			if o.state == "out" and not o.body and is_instance_valid(o.n) and (o.n as Npc).pos2.distance_to(n.pos2) < 6.5 and _sees(n, (o.n as Npc).pos2 - n.pos2, (o.n as Npc).pos2.distance_to(n.pos2)):
				o.body = true
				n.say("Mimile ? MIMILE !", 2.4, true)
				sound_at("huh", n.pos2, -5.0)
				q.goal = (o.n as Npc).pos2
				_go(q, "search")
				for e in crew:
					if e.state == "round" and not is_same(e, q):
						e.goal = (o.n as Npc).pos2
						_go(e, "huh")
				return


func _sees(n: Npc, off: Vector2, d: float) -> bool:
	if d > float(K.sight) or not p.alive or _fresh > 0.0:
		return false
	if absf(angle_difference(n.facing, off.angle())) > (float(K.half) if d > 1.6 else 1.7):
		return false
	return g.world.clear_sight(n.pos2, n.pos2 + off)


func _heard(q: Dictionary, where: Vector2) -> void:
	if q.state not in ["round", "nap"]:
		if q.state in ["huh", "search"]:
			q.goal = where
		return
	q.goal = where
	(q.n as Npc).model.hands().work = ""
	(q.n as Npc).say(pick(C.CAVE_SAY.huh), 2.0, true)
	sound_at("huh", (q.n as Npc).pos2, -8.0)
	_go(q, "huh")


## Un bruit : ceux qui sont à portée viennent voir.
func noise(where: Vector2, reach: float) -> void:
	for q in crew:
		if _up(q.n) and (q.n as Npc).pos2.distance_to(where) < reach:
			_heard(q, where)


func _spotted(q: Dictionary) -> void:
	var n: Npc = q.n
	q.seen = 1.0
	n.say(pick(C.CAVE_SAY.boss if q.get("boss", false) else C.CAVE_SAY.seen), 2.4, true)
	n.model.hands().work = ""
	n.model.hands().begin("startle")
	if not alert:
		alert = true
		g.sound.play("wake_up", -4.0)
		g._impact(0.04, 0.2)
		g.halls.dims[hall_id] = 1.0
	_go(q, "gasp")
	for o in crew:
		if is_same(o, q) or not _up(o.n) or o.state in ["gasp", "fight"]:
			continue
		o.seen = 1.0
		_go(o, "gasp")
		# (Chacun son tour : ils n'arrivent pas tous ensemble.)
		o.t = -0.35 * crew.find(o)


const ARMS := ["bat", "fists", "knife", "pistol"]


func _attack(q: Dictionary) -> void:
	var n: Npc = q.n
	_go(q, "fight")
	n.model.hands().work = ""
	n.model.sit = 0.0
	sic(n, p.pos2, "fists" if q.get("boss", false) else ARMS[crew.find(q) % ARMS.size()])


## Coup par derrière sur quelqu'un qui ne se doute de rien.
func takedown(n: Npc, from: Vector2) -> bool:
	if not n.has_meta("cave"):
		return false
	for q in crew:
		if is_same(q.n, n) and q.state in ["round", "huh", "search", "nap"] and (q.state == "nap" or absf(angle_difference(n.facing, (from - n.pos2).angle())) > 1.75):
			n.state = Npc.State.KNOCKED
			n.struck = "drop"
			n.timer = 100.0
			n.vel2 = (n.pos2 - from).normalized() * 1.5
			n.say("Glub…", 1.2, true)
			_thud = 0.0
			return true
	return false


## Un coup, un tir : dans une grotte, ça s'entend.
func blow(traces: Array) -> void:
	if not live or not inside():
		return
	# (Le coup de poing arrive un dixième de seconde plus tard : on attend de savoir s'il a assommé quelqu'un.)
	if traces.is_empty():
		_thud = 0.4
	else:
		noise(p.pos2, 60.0)


# ————————————————————————— La malle et les caisses —————————————————————————

func _chest() -> Vector2:
	return spot(s.chest)


func _box_near() -> int:
	for i in _boxes.size():
		if not carted[i] and p.pos2.distance_to(spot(s.crates[i])) < 1.35:
			return i
	return -1


func context() -> Array:
	if not live or not inside() or not p.alive or p.stun_time > 0.0:
		return []
	if work.get("what", "") == "force":
		return ["Arrêter", "Arrêter"]
	if not work.is_empty() or p.carrying != "" or not free_hands():
		return []
	if not open and p.pos2.distance_to(_chest() + Vector2(0, 0.85)) < 0.95:
		if p.tools.has("picks"):
			return ["Crocheter", "Crocheter la malle (sans bruit)"]
		if p.tools.has("crowbar"):
			return ["Forcer", "Forcer la malle (bruyant)"]
		return ["Malle", "Cadenassée : crochets ou pied-de-biche"]
	if _box_near() >= 0:
		return ["Prendre", "Prendre une caisse %s" % SMUG.GOODS[K.goods[_box_near()]].of]
	return []


const SMUG := preload("res://data/contraband.gd")


func action() -> void:
	match String(context()[0]):
		"Arrêter":
			quit()
		"Malle":
			g.hud.toast("Un cadenas gros comme le poing. La Fouine vend de quoi l'ouvrir.", 2.6)
		"Crocheter":
			_face_chest()
			hand = HeistTouch.pick(int(K.pins), float(K.green))
			work = {"what": "pick", "at": p.pos2, "t": 0.0}
			pose = "pick"
			pose_at = here(_chest(), 0.5)
		"Forcer":
			_face_chest()
			work = {"what": "force", "at": p.pos2, "t": 0.0}
			pose = "pry"
			pose_at = here(_chest(), 0.5)
		"Prendre":
			var i := _box_near()
			carted[i] = true
			_took += 1
			p.facing = (spot(s.crates[i]) - p.pos2).angle()
			_boxes[i].visible = false
			# (La vue du port l'attend au sol pour l'animer jusque dans ses bras.)
			g._smuggling_view.lift_from(_boxes[i].global_transform)
			p.carrying = K.goods[i]
			p.set_meta("crate_job", false)
			if not alert and _took == 1:
				g.hud.toast("Sors-la d'ici : dehors, elle se charge dans un véhicule ou un bateau.", 3.2)


func _face_chest() -> void:
	p.facing = -PI / 2.0
	p.vel2 = Vector2.ZERO


func touch() -> Object:
	return hand


func quit() -> void:
	if work.is_empty():
		return
	work = {}
	hand = null
	pose = ""
	pose_at = Vector3.INF


func _hands(delta: float) -> void:
	if work.is_empty():
		return
	if not p.alive or p.vehicle or p.stun_time > 0.0 or p.pos2.distance_to(work.at) > 0.5 or hand != null and Controls.just("roll"):
		quit()
		return
	work.t = float(work.t) + delta
	if work.what == "force":
		if fposmod(float(work.t), 0.7) < delta:
			g.sound.play("metal_tear", -16.0, 0.2)
			noise(p.pos2, 11.0)
		if work.t >= float(K.crowbar):
			quit()
			g.sound.play("crash", -9.0)
			noise(p.pos2, 60.0)
			_lift_lid()
		return
	var fresh: bool = work.t > delta * 1.5
	for e: String in hand.step(delta, Controls.move().x if g._debug_push == Vector2.ZERO else g._debug_push.x, fresh and Controls.just("action"), Input.is_action_pressed("action")):
		match e:
			"tick":
				g.sound.play("phone_click", -18.0)
			"click":
				g.sound.play("gear_shift", -8.0)
				g.hud.hands.blink(true)
				Controls.rumble(0.6, 0.1, 0.1)
			"slip":
				g.sound.play("port_forks", -14.0)
				g.hud.hands.blink(false)
				Controls.rumble(0.2, 0.6, 0.12)
				noise(p.pos2, 5.0)
			"done":
				quit()
				_lift_lid()
				return


func _lift_lid() -> void:
	open = true
	known = true
	g.sound.play("vault_open", -12.0)
	p.model.hands().begin("grab", here(_chest(), 0.5), func() -> void:
		var sum := rng.randi_range(K.cash[0], K.cash[1])
		_took += 1
		side.pay(sum, false, _chest())
		g.effects.twinkle(_chest(), here(_chest(), 0.7).y)
		g.hud.toast("La malle du Mérou : %d €, tous salés." % sum, 3.0))


func progress() -> Array:
	return [float(work.t) / float(K.crowbar), "Tu forces la malle…"] if work.get("what", "") == "force" else []


func status() -> String:
	if not live or not inside():
		return ""
	if not progress().is_empty():
		return "Tu forces la malle… %d %%" % roundi(clampf(float(progress()[0]), 0.0, 1.0) * 100.0)
	if alert and crew.any(func(q: Dictionary) -> bool: return q.state == "fight"):
		return "Grotte du Mérou  ·  REPÉRÉ"
	var most := 0.0
	for q in crew:
		if _up(q.n):
			most = maxf(most, 0.5 if q.state in ["huh", "search"] else 0.0)
			most = maxf(most, float(q.seen))
	if most > 0.05:
		var k := clampi(roundi(most * 8.0), 1, 8)
		return "Grotte du Mérou  ·  On te cherche " + "▮".repeat(k) + "▯".repeat(8 - k)
	var left := carted.count(false)
	return "Grotte du Mérou" + ("" if wait > 0.0 and left == 0 else "  ·  %d caisse%s%s" % [left, "s" if left > 1 else "", "" if open else " et une malle"])


func sights() -> Array:
	return [[_v(preload("res://data/grand.gd").SHELLS.grotte.door), "cave"]] if known else []


# ————————————————————————— À l'écran —————————————————————————

func draw(delta: float) -> void:
	super(delta)
	if not live:
		return
	if _lid:
		# La charnière est au fond du coffre ; il retombe un peu en arrière, puis se pose.
		_swing = move_toward(_swing, 1.0 if open else 0.0, delta * 1.7)
		var u := 1.0 - pow(1.0 - _swing, 3.0)
		_lid.position = here(_chest() + Vector2(0, -0.4), 0.55)
		_lid.rotation = Vector3(-1.95 * u + 0.12 * sin(_swing * PI * 3.0) * (1.0 - _swing), 0, 0)
	for q in crew:
		if not is_instance_valid(q.n):
			continue
		var n: Npc = q.n
		if q.state == "nap":
			_lay_down(n)
		if q.get("lamp", false):
			var lamp: SpotLight3D = n.get_node_or_null("Lampe")
			if lamp == null:
				lamp = SpotLight3D.new()
				lamp.name = "Lampe"
				lamp.light_color = LAMP
				lamp.light_energy = 3.4
				lamp.spot_range = 12.0
				lamp.spot_angle = 32.0
				n.add_child(lamp)
			lamp.position = Vector3(0, n.model.position.y + 1.3, 0)
			lamp.visible = _up(n)
			lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.3, 0))


## Il dort à même le sable, les mains sous la nuque.
func _lay_down(n: Npc) -> void:
	var m := n.model
	var size := m.scale.x
	var b := Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.BACK, PI / 2.0 - 0.1)
	m.global_transform = Transform3D(b.scaled_local(Vector3.ONE * size), here(n.get_meta("home"), 0.22 * size) - b * Vector3(0, 0.36 * size, 0))


# ————————————————————————— Sauvegarde et essais —————————————————————————

func to_save() -> Dictionary:
	return {"wait": roundi(wait), "open": open, "gone": carted.duplicate(), "known": known}


func from_save(d: Dictionary) -> void:
	wait = float(d.get("wait", 0.0))
	open = bool(d.get("open", false))
	known = bool(d.get("known", false))
	hot = 0.0
	var q: Array = d.get("gone", []) if d.get("gone") is Array else []
	for i in carted.size():
		carted[i] = bool(q[i]) if i < q.size() else false
	if (open or carted.has(true)) and wait <= 0.0:
		wait = float(K.days) * Heists.DAY


## Commande d'essai : « place grotte [chest|chief|crate|nap|door] ».
func trial(where: String) -> void:
	var to: Vector2 = {"chest": _chest() + Vector2(0, 0.8), "chief": spot(s.chief) + Vector2(0, 2.4), "crate": spot(s.crates[0]) + Vector2(0.9, 0), "nap": spot(s.nap) + Vector2(-1.4, 0)}.get(where, h.landing + Vector2(0, -1.4))
	p.pos2 = to
	g.halls.settle(h, true)
	enter()
