class_name VillaSide
extends RefCounted
## Les villas des Hauts-Pralines, la nuit (étape 41, lot D) : ouvrir sans bruit, taper le code de l'alarme, avancer sur la
## pointe des pieds, prendre ce qui brille, décrocher le tableau, repartir. Les habitants dorment dans leur lit ; le bruit
## remplit une jauge, ils remuent, se lèvent, cherchent, téléphonent. Plans : data/grand.gd ; réglages : data/coups.gd.

const DATA := preload("res://data/coups.gd")
const D := DATA.VILLA
const SAY := DATA.VILLA_SAY
const DAY := Heists.DAY
## Hauteur du dessus du matelas (celle du lit du studio).
const LAMP := Color(1.0, 0.94, 0.78)

var g: Node
var p: Player
var rng := RandomNumberGenerator.new()
## Villa → {id, h (salle), it, name, def, wait, open, alarm (-1 : coupée ou pas encore déclenchée ; ≥ 0 : secondes restantes),
##   armed, ringing, noise, people, taken, nodes, painting, safe, pot, known, gain, creak, entered}.
var list := {}
var hand: HeistTouch
## Travail en cours : {villa, what, at, t, need}.
var work := {}
var _beep := 0.0
var _bell := 0.0
var _key_day := -1
var _key_at := ""


func _init(game: Node) -> void:
	g = game
	p = game.player
	rng.randomize()
	for id: String in DATA.VILLAS:
		var h: Dictionary = g.world.halls.behind(id)
		if h.is_empty() or not h.has("it"):
			continue
		var v := {"id": id, "h": h, "it": h.it, "s": h.it.def.spots, "name": String(h.it.def.name), "def": DATA.VILLAS[id], "wait": 0.0, "known": false, "gain": 0}
		v.origin = Vector2(h.it.def.x, h.it.def.y)
		_fresh(v)
		list[id] = v


## Tout est en ordre dans la maison : portes fermées, alarme armée, objets en place.
func _fresh(v: Dictionary) -> void:
	_send_away(v)
	v.merge({"open": false, "alarm": -1.0, "armed": true, "ringing": 0.0, "noise": 0.0, "taken": [], "painting": false, "safe": false, "pot": false, "creak": -1, "entered": false,
		"called": false, "bag": 0, "thirst": rng.randf_range(D.thirst[0], D.thirst[1])}, true)
	for i in (v.s.loot as Array).size():
		v.taken.append(false)
	_bolt(v, true)


func _bolt(v: Dictionary, shut: bool) -> void:
	g.world.set_door(String(v.id) + ":gate", not shut)
	if g._shop_doors:
		g._shop_doors.locked[v.id] = shut


func at(v: Dictionary, q: Array) -> Vector2:
	return (v.origin as Vector2) + Vector2(q[0], q[1])


static func night(hour: float) -> bool:
	return hour >= float(D.night[0]) or hour < float(D.night[1])


## La villa où est le joueur, ou {}.
func here() -> Dictionary:
	var h: Dictionary = g.world.halls.hall(p.pos2)
	return list.get(h.get("id", ""), {}) if not h.is_empty() else {}


## La villa devant la porte de laquelle il se tient, ou {}.
func _door() -> Dictionary:
	for id: String in list:
		var v: Dictionary = list[id]
		if p.pos2.distance_to((v.h.street as Vector2) - Vector2(0, 0.4)) < 1.5:
			return v
	return {}


func _pot(v: Dictionary) -> Vector2:
	return (v.h.street as Vector2) + Vector2(-2.6, -0.1)


## Cette nuit, une seule des trois a laissé sa clé sous le pot.
func _has_key(v: Dictionary) -> bool:
	var day: int = int(g.clock.day) if "day" in g.clock else 0
	if day != _key_day:
		_key_day = day
		var ids := list.keys()
		_key_at = ids[absi(hash(day * 7 + 3)) % ids.size()]
	return _key_at == v.id


# ————————————————————————— À chaque tour —————————————————————————

func physics(delta: float) -> void:
	for id: String in list:
		var v: Dictionary = list[id]
		v.wait = maxf(0.0, float(v.wait) - delta)
	var v := here()
	for id: String in list:
		var o: Dictionary = list[id]
		if is_same(o, v) or not o.entered:
			continue
		# Il est ressorti ; loin et tranquille, la maison reprend son sommeil.
		if g.world.halls.at(p.pos2) < 0 and p.pos2.distance_to(o.h.street) > 60.0:
			_leave(o)
	if v.is_empty():
		_hands(delta, {})
		return
	if not v.entered:
		_enter(v)
	_alarm(v, delta)
	_listen(v, delta)
	for q: Dictionary in v.people:
		_live(v, q, delta)
	_hands(delta, v)


func _enter(v: Dictionary) -> void:
	v.entered = true
	v.known = true
	if v.armed and night(g.clock.hour):
		v.alarm = float(D.alarm)
		_beep = 0.0
	var spec: Dictionary = v.def
	v.people = []
	for i in (spec.people as Array).size():
		var bed: Array = v.s.beds[i]
		var where := at(v, [(float(bed[0]) + float(bed[2])) / 2.0, (float(bed[1]) + float(bed[3])) / 2.0])
		var n := _person(v, where, spec.people[i][0], spec.people[i][1], i)
		v.people.append({"n": n, "bed": Rect2(at(v, [bed[0], bed[1]]), Vector2(float(bed[2]) - float(bed[0]), float(bed[3]) - float(bed[1]))),
			"state": "sleep" if night(g.clock.hour) else "awake", "t": 0.0, "lie": 3.0, "zzz": rng.randf() * 3.0, "goal": where, "brave": int(spec.get("brave", -1)) == i, "role": "sleeper"})
	if spec.has("butler"):
		var n := _person(v, at(v, v.s.round[5]), spec.butler, "m", 7)
		n.facing = -PI / 2.0
		v.people.append({"n": n, "state": "round", "t": 0.0, "leg": 5, "stay": 3.0, "lie": 0.0, "goal": n.pos2, "brave": false, "role": "butler", "lamp": true})


func _person(v: Dictionary, where: Vector2, who: String, sex: String, i: int) -> Npc:
	var look: Dictionary = _night_look(sex, i, String(v.id))
	var n: Npc = g.npcs.add_worker(where, look, who)
	n.set_meta("talk_lines", ["…"])
	n.set_meta("villa", v.id)
	n.facing = PI / 2.0
	return n


## En tenue de nuit : longue chemise pour elle, chemise claire et pieds nus pour lui ; le majordome en costume.
func _night_look(sex: String, i: int, id: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash(id)) + i * 53
	var look: Dictionary = {}
	for k in 200:
		look = Npc.LOOKS.random(r)
		if look.has("lips") == (sex == "f") and (i == 7 or String(look.hair) in Npc.LOOKS.GREYS):
			break
	for k in ["hat", "cap", "gear", "backpack", "bag", "stripes", "pattern", "neck", "apron", "phone", "glasses", "umbrella"]:
		look.erase(k)
	# (On dort tête nue : un chapeau, un bonnet deviennent une vraie coupe.)
	if not String(look.get("hair_style", "")) in ["bun", "bob", "curly", "long", "wavy", "ponytail", "braids", "bald", "side", "buzz", "tousled", "quiff", "slick", "afro", "locks"]:
		look.hair_style = "bun" if sex == "f" else "side"
	if i == 7:
		look.merge({"outfit": "suit", "shirt": "#23262f", "pants": "#23262f", "shoes_color": "#1c1c20", "tie": "#efe6d2"}, true)
	elif sex == "f":
		look.merge({"outfit": "dress", "shirt": "#f0dfe0"}, true)
	else:
		look.merge({"outfit": "tee", "shirt": "#dfe6ea", "pants": "#8fa6b8"}, true)
	return look


func _send_away(v: Dictionary) -> void:
	for q: Dictionary in v.get("people", []):
		if is_instance_valid(q.n):
			g.npcs.remove(q.n)
	v.people = []


## Il est loin : le compte est fait.
func _leave(v: Dictionary) -> void:
	v.entered = false
	_send_away(v)
	if int(v.bag) > 0:
		v.gain = int(v.gain) + int(v.bag)
		g.coups.won("villa", int(v.bag))
		v.wait = float(D.days) * DAY
		if g.police.stars == 0:
			g.hud.notify("%s : %d € envolés, personne n'a rien vu." % [v.name, int(v.bag)] if not v.called else "%s : %d € envolés." % [v.name, int(v.bag)], Color("#6fa35f"))
		_fresh(v)
	elif not night(g.clock.hour) or v.called:
		_fresh(v)


# ————————————————————————— L'alarme —————————————————————————

func _alarm(v: Dictionary, delta: float) -> void:
	if v.alarm >= 0.0:
		v.alarm = float(v.alarm) - delta
		_beep -= delta
		if _beep <= 0.0:
			_beep = clampf(float(v.alarm) * 0.07, 0.16, 1.0)
			g.city_audio.play_at("key_beep", at(v, v.s.keypad), -9.0, p.pos2, 60.0)
		if v.alarm < 0.0:
			v.armed = false
			if work.get("what", "") == "code":
				quit()
			_ring(v)
	if v.ringing > 0.0:
		v.ringing = float(v.ringing) - delta
		_bell -= delta
		if _bell <= 0.0:
			_bell = 1.3
			g.sound.play("alarm_bell", -5.0)


func _ring(v: Dictionary) -> void:
	v.ringing = 24.0
	_bell = 0.0
	v.noise = 1.0
	g.hud.toast("L'alarme sonne ! Toute la rue est réveillée.", 2.6)
	_call_police(v)
	_rouse(v, p.pos2)


func _call_police(v: Dictionary) -> void:
	if v.called:
		return
	v.called = true
	g.police.alarm(D.crime, v.h.street, not p.mask_on)


# ————————————————————————— Le bruit —————————————————————————

## Bruit fait par le joueur, dans la villa où il est (0 … 1).
func make_noise(k: float) -> void:
	var v := here()
	if v.is_empty():
		return
	v.noise = minf(1.0, float(v.noise) + k * _ear(v))
	for q: Dictionary in v.people:
		q.goal = p.pos2


## Plus on est loin des lits, moins on entend.
func _ear(v: Dictionary) -> float:
	var near := INF
	for q: Dictionary in v.people:
		if q.state == "sleep" and _up(q.n):
			near = minf(near, p.pos2.distance_to((q.bed as Rect2).get_center()))
	return clampf(1.35 - near / 13.0, 0.25, 1.0) * float(v.def.light)


## Coup par derrière sur quelqu'un qui ne se doute de rien : assommé, sans réveiller les autres.
func takedown(n: Npc, from: Vector2) -> bool:
	if not n.has_meta("villa") or not list.has(n.get_meta("villa")):
		return false
	for q: Dictionary in list[n.get_meta("villa")].people:
		if q.n == n and q.state in ["round", "search", "thirst", "drink", "back"] and absf(angle_difference(n.facing, (from - n.pos2).angle())) > 1.9:
			n.state = Npc.State.KNOCKED
			n.struck = "drop"
			n.timer = 90.0
			n.vel2 = (n.pos2 - from).normalized() * 1.5
			n.say("Ugh…", 1.2, true)
			_hushed = true
			return true
	return false


var _hushed := false


func _listen(v: Dictionary, delta: float) -> void:
	var asleep: Array = v.people.filter(func(q: Dictionary) -> bool: return q.state == "sleep" and _up(q.n))
	if asleep.is_empty():
		v.noise = maxf(0.0, float(v.noise) - float(D.calm) * delta)
		return
	var ear := _ear(v)
	# Une fois par nuit, quelqu'un a soif et traverse la maison : on se cache.
	if v.thirst > 0.0 and v.alarm < 0.0:
		v.thirst = float(v.thirst) - delta
		if v.thirst <= 0.0 and not v.people.any(func(q: Dictionary) -> bool: return q.role == "butler"):
			var q: Dictionary = asleep[rng.randi() % asleep.size()]
			(q.n as Npc).say(SAY.thirst[rng.randi() % SAY.thirst.size()], 2.6, true)
			q.next = "thirst"
			_go(q, "rise")
			q.t = -1.2
	var s := p.vel2.length()
	var add := 0.0
	if s > Player.WALK + 0.6:
		add = float(D.run)
	elif s > Player.WALK * 0.55:
		add = float(D.walk)
	# Les lattes qui grincent : une fois en posant le pied dessus.
	var on := -1
	for i in (v.s.creaks as Array).size():
		if p.pos2.distance_to(at(v, v.s.creaks[i])) < 0.55:
			on = i
	if on != int(v.creak):
		v.creak = on
		if on >= 0 and s > 0.5:
			var k := 1.0 if s > Player.WALK * 0.55 else 0.45
			v.noise = minf(1.0, float(v.noise) + float(D.creak) * ear * k)
			g.sound.play("cable_creak", -10.0, 0.12)
			Controls.rumble(0.25, 0.0, 0.1)
	var was: float = v.noise
	v.noise = clampf(was + (add * ear if add > 0.0 else -float(D.calm)) * delta, 0.0, 1.0)
	if was < float(D.stir) and float(v.noise) >= float(D.stir) or was < 0.8 and float(v.noise) >= 0.8:
		# Quelqu'un remue dans son lit : c'est le moment de ne plus bouger.
		var q: Dictionary = asleep[rng.randi() % asleep.size()]
		q.stir = 1.6
		(q.n as Npc).say(SAY.stir[rng.randi() % SAY.stir.size()], 2.2, true)
	if float(v.noise) >= 1.0:
		_rouse(v, p.pos2)


## La maison se réveille.
func _rouse(v: Dictionary, noise_at: Vector2) -> void:
	var said := false
	for q: Dictionary in v.people:
		if not _up(q.n) or q.state not in ["sleep", "round"]:
			continue
		q.goal = noise_at
		if q.state == "sleep":
			q.state = "rise"
			q.t = -0.5 * v.people.find(q)
			if not said:
				said = true
				(q.n as Npc).say(SAY.wake[rng.randi() % SAY.wake.size()], 2.4, true)
				g.sound.play("wake_up", -6.0)
		else:
			_go(q, "search")


static func _up(n: Variant) -> bool:
	return n != null and is_instance_valid(n) and (n as Npc).alive and not (n as Npc).state in [Npc.State.KNOCKED, Npc.State.DEAD]


# ————————————————————————— Ceux qui vivent là —————————————————————————

func _go(q: Dictionary, state: String) -> void:
	q.state = state
	q.t = 0.0
	q.slow = 0.0
	q.was = Vector2.INF


func _live(v: Dictionary, q: Dictionary, delta: float) -> void:
	if not is_instance_valid(q.n):
		return
	var n: Npc = q.n
	if not _up(n):
		n.model.hands().work = ""
		n.timer = maxf(n.timer, 20.0)
		q.lie = 0.0 if q.state != "sleep" else q.lie
		n.remove_meta("mood")
		if q.state != "out":
			q.state = "out"
			v.noise = minf(1.0, float(v.noise) + 0.3)
		return
	if q.state == "out":
		# Il se relève, tout étourdi : il téléphone.
		_go(q, "call")
	q.t = float(q.t) + delta
	if q.state != "fight":
		if n.state == Npc.State.FIGHT and not q.brave:
			n.provoked = false
		if n.state != Npc.State.WORK:
			n.state = Npc.State.WORK
	if q.state not in ["sleep", "rise", "caught", "scream", "phone", "call", "hide", "cower", "fight", "bed"] and _sees(q, v):
		_caught(v, q)
	match String(q.state):
		"sleep":
			n.vel2 = Vector2.ZERO
			n.model.hands().work = "asleep"
			q.zzz = float(q.zzz) - delta
			if q.zzz <= 0.0:
				q.zzz = 5.2
				if float(v.noise) < float(D.stir):
					n.say("Z z z…", 2.2, true)
					g.city_audio.play_at("snore", n.pos2, -10.0, p.pos2, 16.0)
			if n.provoked:
				_rouse(v, p.pos2)
		"rise":
			# Réveillé par un cri, il se dresse d'un coup ; sinon il se lève à moitié endormi.
			var leap: bool = q.get("alert", false)
			q.lie = clampf(3.0 - 3.0 * float(q.t) / float(D.leap if leap else D.up), 0.0, 3.0)
			if q.t > 0.0:
				n.model.hands().work = "scream" if leap and float(q.lie) < 2.0 and float(q.lie) > 0.4 else ""
				if leap and not q.get("yelled", false):
					q.yelled = true
					_cry(n)
					n.say(SAY.wake[rng.randi() % SAY.wake.size()], 2.0, true)
			if q.lie <= 0.0:
				n.pos2 = _edge(q.bed) + Vector2(0.15, 0.2)
				n.glide.snap(n.pos2, 0.0)
				n.model.hands().work = ""
				if q.get("next", "") == "thirst" and v.ringing <= 0.0 and float(v.noise) < 1.0:
					_go(q, "thirst")
				elif leap:
					# Il a compris : il voit l'intrus et hurle, ou il file se cacher.
					n.facing = (p.pos2 - n.pos2).angle()
					if _sees(q, v):
						_caught(v, q)
					elif q.brave:
						q.goal = p.pos2
						_go(q, "search")
					else:
						_run_off(v, q)
				else:
					_go(q, "call" if v.ringing > 0.0 or v.called and not q.brave else "search")
				q.next = ""
		"thirst":
			# Il va boire à la cuisine, à moitié endormi.
			if _walk(n, at(v, v.s.water), 2.1, delta):
				_go(q, "drink")
				n.model.hands().begin("grab", _at3(at(v, v.s.water) + Vector2(0.6, 0) * (1.0 if (v.s.water[0] as float) > 13.0 else -1.0), 1.2), Callable())
				g.city_audio.play_at("tap_water", n.pos2, -20.0, p.pos2, 18.0)
		"drink":
			_still(n, delta)
			_face(n, at(v, v.s.water) + Vector2(1.0 if (v.s.water[0] as float) > 13.0 else -1.0, 0), delta)
			if q.t > 3.4:
				_go(q, "back")
		"search":
			if _walk(n, q.goal, 3.4, delta) or q.t > float(D.search):
				_still(n, delta)
				n.facing += sin(q.t * 2.2) * 1.4 * delta
				if q.t > float(D.search):
					n.say(SAY.nothing[rng.randi() % SAY.nothing.size()], 2.6, true)
					v.noise = 0.25
					_go(q, "back" if q.role == "sleeper" else "round")
		"back":
			if _walk(n, _edge(q.bed), 2.6, delta):
				_go(q, "bed")
		"bed":
			n.remove_meta("mood")
			q.lie = clampf(3.0 * float(q.t) / float(D.up), 0.0, 3.0)
			if q.lie >= 3.0:
				n.pos2 = (q.bed as Rect2).get_center()
				_go(q, "sleep")
		"round":
			_round(v, q, delta)
		"caught":
			_still(n, delta)
			_face(n, p.pos2, delta)
			if q.t > float(D.jolt):
				if q.brave and p.weapon in ["fists", "bat", "wrench", "knife"]:
					n.say(SAY.brave[rng.randi() % SAY.brave.size()], 2.4, true)
					n.set_meta("arm", "bat")
					n.brave = true
					n.provoked = true
					n.state = Npc.State.FIGHT
					_go(q, "fight")
				else:
					_go(q, "scream")
					q.yell = rng.randf_range(D.scream[0], D.scream[1])
					n.say(SAY.scream[rng.randi() % SAY.scream.size()], 2.0, true)
		"scream":
			# Figé, les mains sur les joues ; si l'intrus avance, il recule.
			_face(n, p.pos2, delta)
			if n.pos2.distance_to(p.pos2) < float(D.near):
				_back_off(q, delta)
			else:
				_still(n, delta)
				n.model.hands().work = "scream"
			if q.t > float(q.yell):
				_run_off(v, q)
		"phone":
			# Il court au téléphone.
			n.model.hands().haste = 1.0
			if _walk(n, at(v, v.s.phone) + Vector2(0.7, 0.4) * float(v.people.find(q)), float(D.flee), delta) or _stuck(q, delta) or q.t > 7.0:
				n.model.hands().haste = 0.0
				if _stuck(q, 0.0):
					# Coincé derrière un meuble : tant pis pour le téléphone.
					n.vel2 = Vector2.ZERO
					_go(q, "cower")
					return
				_go(q, "call")
				if v.called:
					_run_off(v, q)
				else:
					n.say(SAY.call[rng.randi() % SAY.call.size()], 3.0, true)
		"hide":
			# Il se sauve au fond de la maison et n'en bouge plus.
			n.model.hands().haste = 1.0
			if _walk(n, q.goal, float(D.flee), delta) or _stuck(q, delta) or q.t > 7.0:
				n.model.hands().haste = 0.0
				n.vel2 = Vector2.ZERO
				_go(q, "cower")
		"call":
			_still(n, delta)
			_face(n, p.pos2, delta)
			if n.pos2.distance_to(p.pos2) < (5.0 if p.weapon != "fists" else 1.9) and g.world.clear_sight(n.pos2, p.pos2):
				_go(q, "cower")
				n.say(SAY.cower[rng.randi() % SAY.cower.size()], 2.6, true)
			elif q.t > float(D.call):
				if not v.called:
					g.hud.toast("La police est prévenue !", 2.2)
				_call_police(v)
				_go(q, "cower")
		"cower":
			# Tout petit dans son coin ; si l'intrus s'approche, il recule, les mains devant lui.
			if n.pos2.distance_to(p.pos2) < float(D.near) and g.world.clear_sight(n.pos2, p.pos2):
				_face(n, p.pos2, delta)
				_back_off(q, delta)
				q.beg = float(q.get("beg", 0.6)) - delta
				if q.beg <= 0.0:
					q.beg = rng.randf_range(2.6, 4.5)
					n.say(SAY.ward[rng.randi() % SAY.ward.size()], 2.0, true)
			else:
				n.vel2 = Vector2.ZERO
				q.pinned = 0.0
				n.model.hands().work = "cower"
				# Pas le nez au mur : il guette par où l'autre peut arriver.
				_face(n, p.pos2, delta * 0.4)
				# L'intrus s'est éloigné : il prend son courage à deux mains et file au téléphone.
				q.dare = float(q.get("dare", 0.0)) + delta if n.pos2.distance_to(p.pos2) > float(D.dare_far) or not g.world.clear_sight(n.pos2, p.pos2) else 0.0
				if q.dare > float(D.dare):
					q.dare = 0.0
					if _line_free(v, q):
						n.model.hands().work = ""
						_go(q, "phone")
		"fight":
			if n.state != Npc.State.FIGHT:
				_go(q, "call")
		"awake":
			# En plein jour, ils sont debout : autant dire qu'on est pris.
			_go(q, "caught" if _sees(q, v) else "awake")
	# Le téléphone à l'oreille (NpcManager._on_the_phone).
	if q.state != "call" and n.has_meta("calling"):
		n.remove_meta("calling")
	elif q.state == "call" and q.t > 0.3:
		n.set_meta("calling", true)


## Le cri qui lui échappe.
func _cry(n: Npc) -> void:
	g.npcs.fright.cries.append([n.pos2, "cry_high" if n.look.get("fem", false) or n.look.has("lips") else "cry_low"])


## Il recule à petits pas sans quitter l'intrus des yeux ; dos au mur, il se ratatine, un bras devant le visage.
func _back_off(q: Dictionary, delta: float) -> void:
	var n: Npc = q.n
	n.model.hands().haste = 0.0
	n.model.shuffle = true
	var went := n.pos2.distance_to(q.get("stood", n.pos2))
	q.stood = n.pos2
	var pinned := float(q.get("pinned", 0.0))
	q.pinned = pinned + delta if pinned > float(D.pinned) or n.vel2.length() > 0.5 and went < 0.4 * float(D.back) * delta else maxf(0.0, pinned - delta)
	if q.pinned > float(D.pinned):
		n.vel2 = Vector2.ZERO
		n.model.hands().work = "corner"
		return
	n.model.hands().work = "ward"
	var away := (n.pos2 - p.pos2).normalized()
	n.vel2 = n.vel2.lerp(away * float(D.back), 1.0 - exp(-8.0 * delta))
	n.step_move(delta)


## Où court-il ? Au téléphone si l'intrus n'est pas sur le chemin et que personne n'a encore appelé ; sinon se cacher.
func _run_off(v: Dictionary, q: Dictionary) -> void:
	var n: Npc = q.n
	n.model.hands().work = ""
	n.set_meta("mood", "fear")
	if _line_free(v, q):
		_go(q, "phone")
	else:
		q.goal = g.world.halls.shelter(n.pos2, p.pos2)
		_go(q, "hide")
	if rng.randf() < 0.6:
		n.say(SAY.flee[rng.randi() % SAY.flee.size()], 1.8, true)


## Le téléphone est-il à lui : personne n'a appelé, personne n'y va, et l'intrus n'est ni devant, ni sur le chemin ?
func _line_free(v: Dictionary, q: Dictionary) -> bool:
	if v.called or p.weapon != "fists" or v.people.any(func(o: Dictionary) -> bool: return not is_same(o, q) and o.state in ["phone", "call"]):
		return false
	var phone := at(v, v.s.phone)
	if phone.distance_to(p.pos2) < 2.5:
		return false
	var line: PackedVector2Array = g.world.halls.path((q.n as Npc).pos2, phone)
	return not line.is_empty() and not Array(line).any(func(w: Vector2) -> bool: return w.distance_to(p.pos2) < 1.8)


func _caught(v: Dictionary, q: Dictionary) -> void:
	var n: Npc = q.n
	n.say(SAY.see[rng.randi() % SAY.see.size()], 2.4, true)
	n.set_meta("mood", "angry" if q.brave else "fear")
	g.npcs.fright.spot(n)
	_cry(n)
	n.model.hands().work = ""
	n.model.hands().begin("startle")
	g.sound.play("wake_up", -4.0)
	_go(q, "caught")
	for o: Dictionary in v.people:
		if not is_same(o, q) and o.state == "sleep":
			# Son cri réveille toute la maison.
			o.goal = p.pos2
			o.alert = true
			_go(o, "rise")
			o.t = -0.35


## Voit-il le joueur ? Devant lui, sans mur entre eux ; de tout près, dans n'importe quel sens.
func _sees(q: Dictionary, v: Dictionary) -> bool:
	var n: Npc = q.n
	var off := p.pos2 - n.pos2
	var d := off.length()
	if d > float(D.sight) or not p.alive:
		return false
	var half := 0.95 if d > 1.7 else 1.8
	# Des pas de course dans son dos : il se retourne.
	if p.vel2.length() > Player.WALK + 0.6 and d < 6.0:
		half = PI
	if absf(angle_difference(n.facing, off.angle())) > half:
		return false
	return g.world.clear_sight(n.pos2, p.pos2)


func _round(v: Dictionary, q: Dictionary, delta: float) -> void:
	var n: Npc = q.n
	var legs: Array = v.s.round
	var leg: Array = legs[int(q.leg) % legs.size()]
	if q.stay > 0.0:
		q.stay = float(q.stay) - delta
		_still(n, delta)
		n.facing += sin(float(q.t) * 1.3) * 0.9 * delta
		return
	if _walk(n, at(v, leg), 1.9, delta):
		q.stay = float(leg[2])
		q.leg = (int(q.leg) + 1) % legs.size()


func _still(n: Npc, delta: float) -> void:
	n.vel2 = n.vel2.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	n.step_move(delta)


func _face(n: Npc, to: Vector2, delta: float) -> void:
	n.facing = rotate_toward(n.facing, (to - n.pos2).angle(), 8.0 * delta)


func _walk(n: Npc, to: Vector2, speed: float, delta: float) -> bool:
	if n.pos2.distance_to(to) < 0.6:
		_still(n, delta)
		return true
	n.model.hands().work = ""
	var way: Vector2 = g.world.halls.toward(n.pos2, to) - n.pos2
	n.vel2 = n.vel2.lerp(way.normalized() * speed, 1.0 - exp(-7.0 * delta))
	n.facing = rotate_toward(n.facing, n.vel2.angle(), 9.0 * delta)
	n.step_move(delta)
	return false


## Il court et n'avance plus depuis un moment (un meuble, un mur, l'autre).
func _stuck(q: Dictionary, delta: float) -> bool:
	var n: Npc = q.n
	if n.pos2.distance_to(q.get("was", Vector2.INF)) > 0.25:
		q.was = n.pos2
		q.slow = 0.0
	q.slow = float(q.get("slow", 0.0)) + delta
	return q.slow > 0.35


static func _edge(bed: Rect2) -> Vector2:
	return Vector2(bed.end.x + 0.34, bed.end.y - 0.62)


# ————————————————————————— Le bouton —————————————————————————

func _free() -> bool:
	return p.alive and p.vehicle == null and p.stun_time <= 0.0 and work.is_empty() and p.hop <= 0.05


## Ce qu'on peut faire ici : {what, short, text, at, …} ou {}.
func _choice() -> Dictionary:
	if not _free():
		return {}
	var v := here()
	if v.is_empty():
		return _outside()
	if p.carrying != "":
		return {}
	if v.alarm >= 0.0 and p.pos2.distance_to(at(v, v.s.keypad) + Vector2(0, 0.55)) < 1.3:
		return {"what": "code", "v": v, "short": "Code", "text": "Taper le code de l'alarme", "at": at(v, v.s.keypad)}
	var best := {}
	var bd := 1.6
	for i in (v.s.loot as Array).size():
		var q := at(v, [v.s.loot[i][1], v.s.loot[i][2]])
		if not v.taken[i] and p.pos2.distance_to(q) < bd:
			bd = p.pos2.distance_to(q)
			best = {"what": "take", "v": v, "i": i, "short": "Prendre", "text": "Prendre %s" % NAMES[v.s.loot[i][0]], "at": q}
	if not best.is_empty():
		return best
	var frame := at(v, v.s.painting)
	if not v.painting and p.pos2.distance_to(frame + Vector2(0, 1.0)) < 1.2:
		return {"what": "painting", "v": v, "short": "Décrocher", "text": "Décrocher le tableau (dans les bras)", "at": frame}
	var safe := at(v, v.s.safe)
	if not v.safe and p.pos2.distance_to(safe) < 1.1:
		var ear: bool = p.tools.has("scope")
		return {"what": "safe", "v": v, "short": "Coffre", "text": "Ouvrir le coffre à l'oreille" if ear else "Coffre : il faut un stéthoscope", "at": safe - Vector2(0, 0.9), "no": not ear}
	return {}


const NAMES := {"lo_necklace_0": "le collier", "lo_jewels_0": "la boîte à bijoux", "lo_vase_0": "le vase", "lo_candles_0": "le chandelier",
	"lo_silver_0": "l'argenterie", "lo_bust_0": "le buste"}


func _outside() -> Dictionary:
	var dark := night(g.clock.hour)
	for id: String in list:
		var v: Dictionary = list[id]
		if dark and not v.open and not v.pot and v.wait <= 0.0 and p.pos2.distance_to(_pot(v)) < 1.1 and p.carrying == "":
			return {"what": "pot", "v": v, "short": "Regarder", "text": "Regarder sous le pot", "at": _pot(v)}
	var v := _door()
	if v.is_empty() or v.open or p.carrying != "":
		return {}
	var face: Vector2 = (v.h.street as Vector2) - Vector2(0, 1.0)
	if not dark:
		return {"what": "bell", "v": v, "short": "Sonner", "text": "Sonner : %s" % v.name, "at": face}
	if v.wait > 0.0:
		return {"what": "empty", "v": v, "short": "Fermé", "text": "%s : verrous neufs, rien à prendre pour l'instant" % v.name, "at": face, "no": true}
	if p.tools.has("picks"):
		return {"what": "pick", "v": v, "short": "Crocheter", "text": "Crocheter la serrure (sans bruit)", "at": face}
	if p.tools.has("crowbar"):
		return {"what": "force", "v": v, "short": "Forcer", "text": "Forcer la porte au pied-de-biche (bruyant)", "at": face}
	return {"what": "none", "v": v, "short": "Fermé", "text": "Fermé à clé : crochets, pied-de-biche… ou la clé sous le pot", "at": face, "no": true}


func context() -> Array:
	var c := _choice()
	return [] if c.is_empty() else [c.short, c.text]


func action() -> bool:
	var c := _choice()
	if c.is_empty():
		return false
	var v: Dictionary = c.v
	p.facing = ((c.at as Vector2) - p.pos2).angle()
	p.vel2 = Vector2.ZERO
	var m := p.model.hands()
	if c.get("no", false):
		g.hud.toast("%s." % c.text, 2.6)
		return true
	match String(c.what):
		"bell":
			g.sound.play("door_bell", -6.0)
			m.begin("grab", _at3(c.at, 1.3), Callable())
			v.known = true
			g.hud.toast(SAY.day[rng.randi() % SAY.day.size()], 2.6)
		"pot":
			v.pot = true
			m.begin("stoop", _at3(c.at, 0.2), func() -> void:
				if _has_key(v):
					g.sound.play("cuffs", -10.0)
					g.effects.twinkle(c.at, g._ground_at(c.at) + 0.5)
					g.hud.toast("La clé était dessous ! La porte est ouverte.", 2.6)
					_unlock(v)
				else:
					g.hud.toast("Rien, à part un cloporte.", 2.0))
		"pick":
			_begin(v, "pick", HeistTouch.pick(int(D.pins), float(D.green)), "pick")
		"force":
			work = {"v": v, "what": "force", "at": p.pos2, "t": 0.0, "need": float(D.crowbar)}
			work.pose = "pry"
		"code":
			_begin(v, "code", HeistTouch.code(), "tap")
			work.pose_at = _at3(c.at, 1.25)
		"safe":
			_begin(v, "safe", HeistTouch.dial(int(D.dial), float(D.near_dial)), "listen")
			work.pose_at = _at3(c.at, 0.7)
		"take":
			_take(v, int(c.i), c.at)
		"painting":
			v.painting = true
			m.begin("lift", _at3(c.at, 1.5), Callable())
			g.sound.play("draw_cloth", -6.0)
			make_noise(float(D.take))
			p.carrying = "art"
			p.set_meta("crate_job", false)
	return true


func _at3(q: Vector2, up: float) -> Vector3:
	return Vector3(q.x, g._ground_at(q) + up, q.y)


func _begin(v: Dictionary, what: String, touch: HeistTouch, gesture: String) -> void:
	hand = touch
	hand.rng.randomize()
	work = {"v": v, "what": what, "at": p.pos2, "t": 0.0, "need": 0.0, "pose": gesture}


func _take(v: Dictionary, i: int, q: Vector2) -> void:
	var l: Array = v.s.loot[i]
	p.model.hands().begin("grab", _at3(q, float(l[3]) + 0.2), func() -> void:
		if v.taken[i]:
			return
		var value := rng.randi_range(l[4], l[5])
		var got := p.add_loot("jewels", value)
		if got <= 0:
			g.hud.toast("Ton sac est plein.", 2.0)
			return
		v.taken[i] = true
		v.bag = int(v.bag) + got
		g.effects.twinkle(q, g._ground_at(q) + float(l[3]) + 0.2)
		g.sound.play("bag_drop", -14.0, 0.1)
		g.hud.toast("+%d € dans le sac" % got, 1.5)
		make_noise(float(D.take)))


func _unlock(v: Dictionary) -> void:
	v.open = true
	_bolt(v, false)
	g.sound.play("door_swing", -8.0)
	g.police.crime("burglary", v.h.street)


## Un geste en cours : crochets, clavier, molette, pied-de-biche.
func _hands(delta: float, _v: Dictionary) -> void:
	if work.is_empty():
		return
	if not p.alive or p.vehicle or p.stun_time > 0.0 or p.pos2.distance_to(work.at) > 0.5 or hand != null and Controls.just("roll"):
		quit()
		return
	var v: Dictionary = work.v
	work.t = float(work.t) + delta
	if work.what == "force":
		if fposmod(float(work.t), 0.7) < delta:
			g.sound.play("metal_tear", -16.0, 0.2)
		if work.t >= float(work.need):
			quit()
			_unlock(v)
			g.sound.play("crash", -8.0)
			v.noise = float(D.crowbar_noise)
			g.effects.puff(v.h.street)
		return
	var fresh: bool = work.t > delta * 1.5
	for e: String in hand.step(delta, Controls.move().x if g._debug_push == Vector2.ZERO else g._debug_push.x, fresh and Controls.just("action"), Input.is_action_pressed("action")):
		match e:
			"tick":
				g.sound.play("phone_click", -18.0)
			"click":
				g.sound.play("key_beep" if work.what == "code" else "gear_shift", -8.0)
				g.hud.hands.blink(true)
				Controls.rumble(0.6, 0.1, 0.1)
			"slip":
				g.sound.play("port_forks", -14.0)
				g.hud.hands.blink(false)
				Controls.rumble(0.2, 0.6, 0.12)
				if work.what == "code":
					v.alarm = maxf(0.2, float(v.alarm) - 0.6)
				elif work.what == "safe":
					make_noise(0.08)
			"done":
				var what: String = work.what
				quit()
				_done(v, what)
				return


func _done(v: Dictionary, what: String) -> void:
	match what:
		"pick":
			_unlock(v)
		"code":
			v.alarm = -1.0
			v.armed = false
			g.sound.play("phone_click", -4.0)
			g.hud.toast("Alarme coupée. Ils dorment : pas un bruit.", 2.6)
		"safe":
			v.safe = true
			g._decor.rooms.swing(String(v.id), "safe", true)
			g.sound.play("vault_open", -12.0)
			var got := p.add_loot("cash", rng.randi_range(D.safe[0], D.safe[1]))
			v.bag = int(v.bag) + got
			p.model.hands().begin("grab", _at3(at(v, v.s.safe) - Vector2(0, 0.8), 0.6), func() -> void:
				g.hud.toast("Le coffre : +%d €" % got, 2.0))


func quit() -> void:
	if work.is_empty():
		return
	work = {}
	hand = null


func progress() -> Array:
	if work.is_empty() or work.what != "force":
		return []
	return [float(work.t) / float(work.need), "Tu forces la porte…"]


func status() -> String:
	var v := here()
	if v.is_empty():
		return ""
	var parts: Array[String] = [String(v.name)]
	if v.alarm >= 0.0:
		parts.append("ALARME dans %d s" % ceili(float(v.alarm)))
	elif v.called:
		parts.append("La police arrive : file !")
	elif v.people.any(func(q: Dictionary) -> bool: return q.state == "sleep"):
		var k := roundi(float(v.noise) * 8.0)
		parts.append("Bruit " + "▮".repeat(k) + "▯".repeat(8 - k))
	if int(v.bag) > 0:
		parts.append("%d €" % int(v.bag))
	return "  ·  ".join(parts)


## Lumière de la maison : presque rien quand tout dort, grand allumée au réveil. -1 : pas une villa.
func lamps() -> float:
	var v := here()
	if v.is_empty():
		return -1.0
	if not night(g.clock.hour):
		return 1.0
	return 0.85 if v.people.any(func(q: Dictionary) -> bool: return q.state not in ["sleep", "round", "rise", "out", "thirst", "drink", "back", "bed"]) or v.ringing > 0.0 else 0.32


## Le joueur frappe ou tire dans la maison.
func strike(_from: Vector2, traces: Array) -> void:
	if _hushed:
		_hushed = false
		return
	make_noise(1.0 if not traces.is_empty() else float(D.blow))


## Sur la carte : les villas que l'on connaît.
func marks() -> Array:
	return list.values().filter(func(v: Dictionary) -> bool: return v.known and v.wait <= 0.0).map(func(v: Dictionary) -> Vector2: return v.h.street)


# ————————————————————————— À l'écran —————————————————————————

func draw(_delta: float) -> void:
	for id: String in list:
		var v: Dictionary = list[id]
		if p.pos2.distance_to(v.h.street) < 60.0 and not v.has("potted"):
			_set_pot(v)
	var v := here()
	if v.is_empty():
		return
	if not v.has("nodes"):
		_dress(v)
	for i in (v.nodes as Array).size():
		(v.nodes[i] as Node3D).visible = not v.taken[i]
	(v.frame as Node3D).visible = not v.painting
	(v.moon as Node3D).visible = lamps() < 0.5
	(v.led as StandardMaterial3D).emission = Color("#ff4433") if v.alarm >= 0.0 and fposmod(float(v.alarm), 0.5) < 0.25 or v.ringing > 0.0 else (Color("#59d36c") if not v.armed else Color("#5a1512"))
	for q: Dictionary in v.people:
		if not is_instance_valid(q.n):
			continue
		var n: Npc = q.n
		if q.state in ["sleep", "rise", "bed"] or q.state == "out" and float(q.lie) > 2.0:
			DayScenes.bed_pose(n.model, q.bed, _edge(q.bed), _edge(q.bed) + Vector2(0.15, 0.2), float(q.lie), g._ground_at(_edge(q.bed)), 0.0)
			n.model.vital().feel("asleep" if q.state == "sleep" else "")
			if float(q.get("stir", 0.0)) > 0.0:
				# Il se retourne à moitié sur l'oreiller.
				q.stir = float(q.stir) - _delta
				n.model.rotate_object_local(Vector3.UP, sin(float(q.stir) * 4.0) * 0.22)
		if q.has("lamp"):
			var lamp: SpotLight3D = n.get_node_or_null("Lampe")
			if lamp == null:
				lamp = SpotLight3D.new()
				lamp.name = "Lampe"
				lamp.light_color = LAMP
				lamp.light_energy = 3.0
				lamp.spot_range = 12.0
				lamp.spot_angle = 30.0
				n.add_child(lamp)
			lamp.position = Vector3(0, n.model.position.y + 1.3, 0)
			lamp.visible = _up(n)
			lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.3, 0))


func _thing(model: String, where: Vector2, up: float, yaw := 0.0, paint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = g.streets.mesh(model, paint)
	mi.material_override = g._decor.rooms.material
	mi.position = Vector3(where.x, g._ground_at(where) + up, where.y)
	mi.rotation.y = yaw
	g.add_child(mi)
	return mi


## Le pot de géranium où l'on cache la clé.
func _set_pot(v: Dictionary) -> void:
	v.potted = _thing("jar_bush_0", _pot(v), 0.0)
	(v.potted as MeshInstance3D).material_override = g._decor.decor_material()


## Les objets de la maison, la nuit où l'on y entre.
func _dress(v: Dictionary) -> void:
	v.nodes = []
	var floor_y := 0.0
	for l: Array in v.s.loot:
		var q := at(v, [l[1], l[2]])
		var mi := _thing(l[0], q, 0.0)
		mi.position.y = g.world.base_at(q) + Rooms.FLOOR + float(l[3])
		floor_y = mi.position.y - float(l[3])
		v.nodes.append(mi)
	var f := at(v, v.s.painting)
	v.frame = _thing("lo_painting_0", f + Vector2(0, 0.04), 0.0)
	(v.frame as Node3D).position.y = floor_y + 1.95
	# Le clavier, sur son petit montant près de l'entrée.
	var k := at(v, v.s.keypad)
	var post := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.34, 1.5, 0.12)
	post.mesh = body
	post.material_override = MeshKit.mat(Color("#6a3f26"))
	post.position = Vector3(k.x, floor_y + 0.75, k.y - 0.08)
	g.add_child(post)
	v.pad = _thing("vl_keypad_0", k, 0.0)
	(v.pad as Node3D).position.y = floor_y + 1.08
	v.led = StandardMaterial3D.new()
	(v.led as StandardMaterial3D).emission_enabled = true
	(v.led as StandardMaterial3D).emission_energy_multiplier = 2.5
	(v.led as StandardMaterial3D).albedo_color = Color("#20242c")
	var dot := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.03
	ball.height = 0.06
	dot.mesh = ball
	dot.material_override = v.led
	dot.position = Vector3(k.x, floor_y + 1.42, k.y + 0.02)
	g.add_child(dot)
	_moon(v, floor_y)
	# Les lattes qui grincent : un peu plus sombres, disjointes.
	for c: Array in v.s.creaks:
		var q := at(v, c)
		for i in 3:
			var plank := MeshInstance3D.new()
			var slab := BoxMesh.new()
			slab.size = Vector3(0.92, 0.012, 0.2)
			plank.mesh = slab
			plank.material_override = MeshKit.mat(Color("#5d3a22") if i != 1 else Color("#6e4629"))
			plank.position = Vector3(q.x + (0.05 if i == 1 else 0.0), floor_y + 0.014, q.y - 0.23 + 0.23 * i)
			plank.rotation.y = 0.03 * (i - 1)
			plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(plank)


## La lune entre par les fenêtres de la façade : carreaux de lumière pâle couchés sur le parquet.
func _moon(v: Dictionary, floor_y: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.42, 0.56, 0.95, 0.17)
	v.moon = Node3D.new()
	v.moon.position = Vector3(v.origin.x, floor_y + 0.016, v.origin.y)
	g.add_child(v.moon)
	var w: float = v.it.def.w
	var dep: float = v.it.def.h
	var door: float = w * float(v.it.def.door.at)
	var n := floori(w / 3.6)
	for i in n:
		var u := (i + 0.5) * w / n
		if absf(u - door) < 1.6:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for a in 2:
			for b in 3:
				# Un carreau, penché comme la lumière.
				var x0 := u - 0.62 + a * 0.66
				var z0 := dep - 1.1 - b * 0.82
				var q: Array[Vector3] = []
				for c: Vector2 in [Vector2(0, 0), Vector2(0.58, 0), Vector2(0.58, 0.74), Vector2(0, 0.74)]:
					q.append(Vector3(x0 + c.x + (dep - z0 + c.y) * 0.34, 0, z0 - c.y))
				for k: int in [0, 2, 1, 0, 3, 2]:
					st.set_normal(Vector3.UP)
					st.add_vertex(q[k])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.moon.add_child(mi)


func reset() -> void:
	quit()
	for id: String in list:
		var v: Dictionary = list[id]
		v.entered = false
		_fresh(v)


func to_save() -> Dictionary:
	var out := {}
	for id: String in list:
		out[id] = {"wait": roundi(list[id].wait), "known": list[id].known, "gain": list[id].gain}
	return out


func from_save(s: Dictionary) -> void:
	for id: String in list:
		var o: Dictionary = s.get(id, {})
		list[id].wait = float(o.get("wait", 0.0))
		list[id].known = bool(o.get("known", false))
		list[id].gain = int(o.get("gain", 0))
