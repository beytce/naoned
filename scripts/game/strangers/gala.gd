class_name Gala
extends RefCounted
## La réception de la bastide (étape 41, lot D) : les invités qui bavardent, rient et lèvent la main, le maître de maison
## et son trousseau, les serveurs, le chef, le pianiste, deux vigiles qui font leur ronde. Tout ce monde n'existe que
## pendant que le joueur est dans la salle ; il arrive et repart dans le noir du passage de la porte. Réglages : data/gala.gd.

const DATA := preload("res://data/gala.gd")
const SAY := DATA.SAY

var tale: StrangerTale
var g: Node
var p: Player
var h: Dictionary
var s: Dictionary
var origin := Vector2.ZERO
var rng := RandomNumberGenerator.new()
## {n, home, look_at, act, thirst, t}
var guests: Array[Dictionary] = []
var host: Npc
var chef: Npc
var pianist: Npc
var waiters: Array[Dictionary] = []
var guards: Array[Dictionary] = []
var porter: Npc
## "party" ou "panic" (l'alarme est donnée).
var mood := "party"
var panic_t := 0.0
## Coupes sur le plateau du joueur (-1 : pas de plateau), invités servis, pourboires.
var glasses := -1
var served := 0
var tips := 0
## Le trousseau est encore à sa ceinture ; le vol en cours (s).
var keys := true
var pilfer := 0.0
var _back := 5.0
var _tell := 0.0
var _host_leg := 0
var _felt := 0
var _shooed := 0
var _shoo := 0.0
var _asked := false
var _chat := 2.0
var _trays := {}
var _murmur: AudioStreamPlayer
var _piano: AudioStreamPlayer
var _bell := 0.0
var _clink := 1.5
## Vrai si le joueur a quelque chose à cacher (la cloche et ce qu'il y a dessous).
var loaded := false
signal alarm


func _init(t: StrangerTale) -> void:
	tale = t
	g = t.g
	p = t.p
	rng.randomize()
	h = g.world.halls.behind("bastide")
	s = h.it.def.spots
	origin = Vector2(h.it.def.x, h.it.def.y)


func at(q: Array) -> Vector2:
	return origin + Vector2(q[0], q[1])


func inside() -> bool:
	return g.world.halls.at(p.pos2) >= 0 and g.world.halls.hall(p.pos2).get("id", "") == "bastide"


## Où est-il ? « salon », « kitchen », « hall » (couloir) ou « private » (bureau, galerie, cave).
func room(q: Vector2) -> String:
	var v := q - origin
	if v.y < 7.15:
		return "private"
	if v.y < 10.05:
		return "hall"
	return "kitchen" if v.x > 23.45 else "salon"


# ————————————————————————— Tout le monde en place —————————————————————————

func open() -> void:
	if host:
		return
	var i := 0
	for q: Array in s.guests:
		var fem := i % 2 == 0
		var l: Dictionary = tale.look("f", "", ["dress", "coat"]) if fem else tale.look("m", "", ["suit", "vest", "jacket"])
		_evening(l, fem)
		var n := _one(at(q), l, "Une invitée" if fem else "Un invité")
		guests.append({"n": n, "home": at(q), "look": at([q[2], q[3]]), "act": "sip", "thirst": 0.0, "t": rng.randf_range(0.0, 6.0)})
		i += 1
	for k in 2:
		var l: Dictionary = tale.look("m" if k == 0 else "f", "", ["suit"] if k == 0 else ["dress"])
		_evening(l, k == 1)
		var c := at([11.7, 17.6])
		var n := _one(c + Vector2(-0.58 if k == 0 else 0.58, 0), l, "Un danseur" if k == 0 else "Une danseuse")
		guests.append({"n": n, "home": n.pos2, "look": c, "act": "slow", "thirst": -1.0, "t": 0.0})
	host = _one(at(s.host[0]), DATA.HOST, DATA.HOST_NAME)
	host.facing = PI / 2.0
	chef = _one(at(s.chef), DATA.CHEF, "Le chef")
	chef.facing = -PI / 2.0
	_toque(chef)
	pianist = _one(at([1.78, 23.42]), tale.look("m", "old", ["suit", "vest"]), "Le pianiste")
	pianist.facing = -PI / 2.0
	for k in 2:
		var l: Dictionary = tale.look("m" if k == 0 else "f", "young")
		_bare(l)
		l.merge(DATA.UNIFORM, true)
		var n := _one(at(s.waiters[k][0]), l, "Un serveur" if k == 0 else "Une serveuse")
		waiters.append({"n": n, "leg": 0, "stay": 1.0 + k * 2.0, "route": s.waiters[k]})
		_tray(n, true)
	for k in 2:
		var r := RandomNumberGenerator.new()
		r.seed = 71 + k
		var route: Array = s.guard_a if k == 0 else s.guard_b
		var n := _one(at(route[0]), Npc.LOOKS.member(r, Npc.LOOKS.VIGILES), "Un vigile")
		n.set_meta("arm", "taser")
		guards.append({"n": n, "leg": 0, "stay": 2.0, "route": route, "eye": 0.0, "cone": tale.fan(StrangerTale.HALF, DATA.SIGHT)})
	var r2 := RandomNumberGenerator.new()
	r2.seed = 99
	porter = _one(at(s.porter), Npc.LOOKS.member(r2, Npc.LOOKS.VIGILES), "Le portier")
	porter.facing = PI
	_murmur = _loop("party_murmur", -15.0)
	_piano = AudioStreamPlayer.new()
	_piano.bus = Settings.bus("Musique")
	_piano.stream = load("res://assets/sounds/radio_mirabelle.ogg")
	(_piano.stream as AudioStreamOggVorbis).loop = true
	_piano.volume_db = -17.0
	g.add_child(_piano)
	_piano.play(rng.randf_range(0.0, 20.0))


func close() -> void:
	set_tray(-1)
	for d: Dictionary in guards:
		if is_instance_valid(d.cone):
			d.cone.queue_free()
	for n: Npc in _trays:
		if is_instance_valid(_trays[n]):
			_trays[n].queue_free()
	_trays.clear()
	for n: Npc in _cups:
		if is_instance_valid(_cups[n]):
			_cups[n].queue_free()
	_cups.clear()
	for n in _all():
		if is_instance_valid(n):
			tale.people.erase(n)
			g.npcs.remove(n)
	guests.clear()
	waiters.clear()
	guards.clear()
	host = null
	chef = null
	pianist = null
	porter = null
	for a: AudioStreamPlayer in [_murmur, _piano]:
		if a and is_instance_valid(a):
			a.queue_free()
	_murmur = null
	_piano = null


func _all() -> Array:
	var out := [host, chef, pianist, porter]
	for list: Array in [guests, waiters, guards]:
		for d: Dictionary in list:
			out.append(d.n)
	return out


func _one(where: Vector2, l: Dictionary, who: String) -> Npc:
	var n := tale.actor(where, l, who, PI / 2.0)
	n.set_meta("talk_lines", SAY.chat)
	return n


func _loop(file: String, db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = Settings.bus("Ambiance")
	var w: AudioStreamWAV = load("res://assets/sounds/%s.wav" % file).duplicate()
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	a.stream = w
	a.volume_db = db
	g.add_child(a)
	a.play()
	return a


static func _bare(l: Dictionary) -> void:
	for k in ["hat", "cap", "gear", "backpack", "bag", "stripes", "pattern", "apron", "phone", "umbrella", "neck"]:
		l.erase(k)
	if String(l.get("hair_style", "")) in ["sunhat", "beret", "cap", "beanie", "scarf", "bowler", "straw"]:
		l.hair_style = "bun" if l.has("lips") else "side"


## Tenue du soir : tissus sombres ou précieux, tête nue.
func _evening(l: Dictionary, fem: bool) -> void:
	_bare(l)
	if fem:
		var c: String = ["#7a2f4a", "#2f4a7a", "#c79a45", "#2f6b5b", "#8a4f9a", "#c4574a", "#e8dcc4"][rng.randi() % 7]
		l.merge({"outfit": "dress", "shirt": c, "pants": c, "footwear": "flat", "shoes": "#2c2430"}, true)
	else:
		var c: String = ["#2a2c38", "#3a2f3a", "#26364a", "#5a4a3a"][rng.randi() % 4]
		l.merge({"outfit": "suit", "coat": c, "pants": c, "shirt": c, "tie": ["#7a2f4a", "#c79a45", "#2f4a7a"][rng.randi() % 3], "footwear": "dress", "shoes": "#1c1a20"}, true)


func _toque(n: Npc) -> void:
	var hat := MeshInstance3D.new()
	hat.mesh = tale.side.mesh("gm_toque_0", {})
	hat.material_override = g._decor.decor_material()
	hat.scale = Vector3.ONE * 0.92
	hat.position = Vector3(0.0, 0.44, 0.0)
	n.model.head.add_child(hat)


# ————————————————————————— Plateaux —————————————————————————

func _tray(n: Npc, on: bool) -> void:
	if on and not _trays.has(n):
		_trays[n] = _tray_mesh(false)
	elif not on and _trays.has(n):
		_trays[n].queue_free()
		_trays.erase(n)


## Une coupe à la main droite (elle reste debout, quel que soit le bras).
var _cups := {}


func _cup(n: Npc, on: bool) -> void:
	if on and not _cups.has(n):
		var mi := MeshInstance3D.new()
		mi.mesh = tale.side.mesh("gm_flute_0", {})
		mi.material_override = g._decor.decor_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
		_cups[n] = mi
	elif not on and _cups.has(n):
		_cups[n].queue_free()
		_cups.erase(n)


func _tray_mesh(held: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = tale.side.mesh("bs_tray_0", {})
	mi.material_override = g._decor.held_material() if held else g._decor.decor_material()
	g.add_child(mi)
	return mi


var _mine: MeshInstance3D


## Le plateau du joueur : n coupes (-1 : rien en main).
func set_tray(n: int) -> void:
	glasses = n
	if n < 0:
		if _mine:
			_mine.queue_free()
			_mine = null
			p.arms = false
			if tale.pose == "tray":
				tale.pose = ""
		return
	if _mine == null:
		_mine = _tray_mesh(true)
		p.arms = true
	tale.pose = "tray"


func _place(mi: MeshInstance3D, m: CharacterModel) -> void:
	var at3 := m.body.global_transform * FigureMoments.TRAY
	mi.global_transform = Transform3D(Basis(Vector3.UP, -m.rotation.y).scaled(Vector3.ONE * 1.25), at3)
	mi.visible = m.is_visible_in_tree()


# ————————————————————————— À chaque tour —————————————————————————

func physics(delta: float) -> void:
	if host == null:
		return
	if mood == "panic":
		_panic(delta)
		return
	_company(delta)
	_the_host(delta)
	_staff(delta)
	_guards(delta)
	if mood != "panic":
		_staff_eyes(delta)
	_service(delta)


func _company(delta: float) -> void:
	var asking := guests.filter(func(d: Dictionary) -> bool: return float(d.thirst) > 0.0).size()
	_chat -= delta
	for d: Dictionary in guests:
		var n: Npc = d.n
		if not tale.calm(n):
			continue
		d.t = float(d.t) - delta
		if n.pos2.distance_to(d.home) > 0.9:
			walk(n, d.home, 1.6, delta)
			continue
		tale.still(n, delta)
		if float(d.thirst) > 0.0:
			d.thirst = float(d.thirst) + delta
			n.model.hands().work = "hail"
			tale.face(n, p.pos2 if p.pos2.distance_to(n.pos2) < 6.0 else d.look, delta, 4.0)
			continue
		tale.face(n, d.look, delta, 3.0)
		n.model.hands().work = d.act
		if d.act == "sip":
			_cup(n, true)
			if float(d.t) <= 0.0:
				d.t = rng.randf_range(5.0, 11.0)
				if asking < DATA.THIRSTY and room(p.pos2) == "salon" and rng.randf() < 0.8:
					asking += 1
					d.thirst = 0.01
					_cup(n, false)
					n.say(SAY.thirst[rng.randi() % SAY.thirst.size()], 2.4, true)
		if _chat <= 0.0 and n.seen and rng.randf() < 0.12:
			_chat = rng.randf_range(3.5, 6.5)
			n.say(SAY.chat[rng.randi() % SAY.chat.size()], 3.6, true)
	_clink -= delta
	if _clink <= 0.0:
		_clink = rng.randf_range(1.6, 5.0)
		g.sound.play("clink", -24.0, 0.15)
	if pianist and tale.calm(pianist):
		tale.still(pianist, delta)
		pianist.facing = -PI / 2.0
		pianist.model.sit = 1.0
		pianist.model.hands().work = "piano"


func _the_host(delta: float) -> void:
	if not tale.calm(host):
		return
	var spot := at(s.host[_host_leg % s.host.size()])
	if host.pos2.distance_to(spot) > 0.8:
		walk(host, spot, 1.5, delta)
		_back = rng.randf_range(DATA.BACK[0], DATA.BACK[1])
		host.set_meta("way", (at([11.7, 17.6]) - spot).angle())
		return
	tale.still(host, delta)
	# Il parle à ses invités, dos au joueur ou non, puis se retourne : un petit « Hm ? » l'annonce.
	_back -= delta
	var way: float = host.get_meta("way", 0.0)
	host.facing = rotate_toward(host.facing, way, 7.0 * delta)
	if _back < DATA.TELL and _tell == 0.0:
		_tell = 1.0
		host.say(SAY.tell[rng.randi() % SAY.tell.size()], 1.0, true)
	if _back <= 0.0:
		_tell = 0.0
		_back = rng.randf_range(DATA.BACK[0], DATA.BACK[1])
		host.set_meta("way", way + PI * rng.randf_range(0.75, 1.25))
		host.set_meta("turns", int(host.get_meta("turns", 0)) + 1)
		if int(host.get_meta("turns")) % 3 == 0:
			_host_leg += 1
		elif host.seen:
			host.say(SAY.host[rng.randi() % SAY.host.size()], 3.4, true)


## Dans son dos, à portée de ceinture ?
func behind_host() -> bool:
	return host != null and keys and tale.calm(host) and host.pos2.distance_to(p.pos2) < 1.45 and absf(angle_difference(host.facing, (p.pos2 - host.pos2).angle())) > 1.75


## Les doigts sur le trousseau. Rend « done », « felt » ou "".
func reach_for_keys(delta: float) -> String:
	pilfer += delta
	if host == null or not behind_host():
		pilfer = 0.0
		_felt += 1
		if host:
			host.say(SAY.felt, 2.4, true)
			tale.face(host, p.pos2, 1.0)
			host.set_meta("way", (p.pos2 - host.pos2).angle())
			_back = 5.0
			host.model.hands().begin("startle")
		if _felt > 1:
			raise(host.pos2 if host else p.pos2)
		return "felt"
	if pilfer >= DATA.PILFER:
		keys = false
		pilfer = 0.0
		return "done"
	return ""


func _staff(delta: float) -> void:
	for d: Dictionary in waiters:
		var n: Npc = d.n
		if not tale.calm(n):
			continue
		if float(d.stay) > 0.0:
			d.stay = float(d.stay) - delta
			tale.still(n, delta)
			var by := _nearest_guest(n.pos2)
			if by != null and by.pos2.distance_to(n.pos2) < 3.0:
				tale.face(n, by.pos2, delta, 4.0)
		else:
			var leg: Array = d.route[int(d.leg) % d.route.size()]
			if walk(n, at(leg), 2.4, delta):
				d.stay = float(leg[2])
				d.leg = int(d.leg) + 1
		n.model.hands().work = "tray"
	if tale.calm(chef):
		tale.still(chef, delta)
		var near := chef.pos2.distance_to(p.pos2) < 3.4
		if near and chef.model.hands().quiet() and glasses < 0 and not loaded:
			tale.face(chef, p.pos2, delta, 5.0)
			chef.model.hands().work = ""
		else:
			chef.facing = rotate_toward(chef.facing, -PI / 2.0, 5.0 * delta)
			chef.model.hands().work = "stir"
		chef.set_meta("quip", float(chef.get_meta("quip", 1.0)) - delta)
		if float(chef.get_meta("quip")) <= 0.0 and room(p.pos2) == "kitchen":
			chef.set_meta("quip", rng.randf_range(6.0, 11.0))
			var k: int = chef.get_meta("said", 0)
			chef.set_meta("said", k + 1)
			chef.say(SAY.chef[0] if k == 0 else (SAY.chef[4] if k == 1 or k % 4 == 0 else SAY.chef[1 + k % 3]), 3.4, true)
	if tale.calm(porter):
		tale.still(porter, delta)


func _nearest_guest(q: Vector2) -> Npc:
	var best: Npc = null
	var bd := 1e9
	for d: Dictionary in guests:
		if is_instance_valid(d.n) and d.n.pos2.distance_squared_to(q) < bd:
			bd = d.n.pos2.distance_squared_to(q)
			best = d.n
	return best


# ————————————————————————— Servir —————————————————————————

## L'invité assoiffé à portée de bras, ou null.
func asking() -> Dictionary:
	var best := {}
	var bd := 1.9
	for d: Dictionary in guests:
		if float(d.thirst) > 0.0 and tale.calm(d.n) and d.n.pos2.distance_to(p.pos2) < bd:
			bd = d.n.pos2.distance_to(p.pos2)
			best = d
	return best


## Le plus proche à servir (pour la flèche).
func next_to_serve() -> Vector2:
	var best := Vector2.INF
	for d: Dictionary in guests:
		if float(d.thirst) > 0.0 and tale.calm(d.n) and (best == Vector2.INF or d.n.pos2.distance_to(p.pos2) < best.distance_to(p.pos2)):
			best = d.n.pos2
	return best


func serve(d: Dictionary) -> void:
	var n: Npc = d.n
	d.thirst = 0.0
	d.t = rng.randf_range(9.0, 16.0)
	n.turn_to = p.pos2
	p.model.hands().begin("hand_over", Vector3.INF, func() -> void:
		glasses -= 1
		served += 1
		g.sound.play("clink", -10.0, 0.1)
		if is_instance_valid(n):
			n.model.hands().work = ""
			n.model.hands().begin("receive", Vector3.INF, func() -> void: _cup(n, true))
			n.model.vital().feel("happy")
			n.say(SAY.thanks[rng.randi() % SAY.thanks.size()], 2.2, true)
		if rng.randf() < 0.34:
			var tip := rng.randi_range(DATA.TIP[0], DATA.TIP[1])
			tips += tip
			tale.side.pay(tip, true, p.pos2)
		if glasses <= 0:
			set_tray(-1)
			g.hud.toast("Plateau vide : retourne en cuisine.", 2.0))


## Le plateau reste en main ; bousculé, il tombe.
func _service(_delta: float) -> void:
	if glasses < 0:
		return
	if p.stun_time > 0.0 or p.swimming:
		spill()


func spill() -> void:
	var q := p.pos2 + Vector2.from_angle(p.facing) * 0.8
	set_tray(-1)
	g.sound.play("tray_fall", -4.0)
	g.effects.puff(q, g._ground_at(q))
	var n := _nearest_guest(p.pos2)
	if n and n.pos2.distance_to(p.pos2) < 6.0:
		n.say(SAY.spill[rng.randi() % SAY.spill.size()], 2.0, true)
		n.model.hands().begin("startle")


# ————————————————————————— Les vigiles —————————————————————————

func _guards(delta: float) -> void:
	var where := room(p.pos2)
	_shoo = maxf(0.0, _shoo - delta)
	for d: Dictionary in guards:
		var n: Npc = d.n
		if n.state == Npc.State.KNOCKED or not n.alive:
			# Quelqu'un finira par le trouver, mais pas tout de suite.
			d.eye = 0.0
			continue
		if not tale.calm(n):
			continue
		var rel := p.pos2 - n.pos2
		var off := rel.length()
		var see: bool = p.alive and off < DATA.SIGHT and g.world.clear_sight(n.pos2, p.pos2) and (absf(angle_difference(n.facing, rel.angle())) < StrangerTale.HALF or off < 1.7 or p.vel2.length() > Player.WALK + 0.6 and off < 6.0)
		var wrong := where == "private" or where == "hall" and (not loaded or off < 3.4)
		if where == "hall" and _shoo > 0.0 and not loaded:
			wrong = false
		if p.weapon != "fists" and see:
			raise(n.pos2)
			return
		# La main dans le sac (une serrure, le coffre) : plus question de le renvoyer gentiment au salon.
		var red: bool = see and tale.forcing()
		wrong = wrong or red
		var need := lerpf(DATA.NOTICE[1], DATA.NOTICE[0], clampf(off / DATA.SIGHT, 0.0, 1.0)) * (0.55 if red else 1.0)
		var was: float = d.eye
		d.eye = clampf(was + (delta / need if see and wrong else -delta * 0.7), 0.0, 1.0)
		# Il tourne le dos à la porte qu'on force ? Il entend la serrure et se retourne.
		var hears: bool = not see and tale.forcing() and off < DATA.HEAR and g.world.clear_sight(n.pos2, p.pos2)
		d.ear = float(d.get("ear", 0.0)) + delta if hears or see and red and float(d.get("ear", 0.0)) > 0.0 else 0.0
		if hears and float(d.ear) > DATA.HEAR_TIME and float(d.ear) - delta <= DATA.HEAR_TIME:
			n.say(SAY.hear[g.npcs.fright.rng.randi() % SAY.hear.size()], 1.4, true)
		if float(d.ear) > DATA.HEAR_TIME:
			tale.still(n, delta)
			tale.face(n, p.pos2, delta, 5.0)
			if hears:
				continue
		if was < 0.35 and float(d.eye) >= 0.35:
			g.sound.play("phone_click", -12.0)
			n.model.vital().feel("angry")
		if float(d.eye) > 0.3:
			# Il s'arrête et regarde de son côté.
			tale.still(n, delta)
			tale.face(n, p.pos2, delta, 3.5)
		elif float(d.stay) > 0.0:
			d.stay = float(d.stay) - delta
			tale.still(n, delta)
			n.facing += sin(float(d.stay) * 1.7) * 0.8 * delta
		else:
			var leg: Array = d.route[int(d.leg) % d.route.size()]
			if walk(n, at(leg), 1.9, delta):
				d.stay = float(leg[2])
				d.leg = int(d.leg) + 1
		if float(d.eye) >= 1.0:
			d.eye = 0.0
			if red:
				_red_handed(n, SAY.red)
			else:
				_seen(n, where)
			return


## Pris sur le fait : il sursaute, crie, et toute la maison le sait.
func _red_handed(n: Npc, lines: Array) -> void:
	g.npcs.fright.spot(n)
	n.vel2 = Vector2.ZERO
	n.facing = (p.pos2 - n.pos2).angle()
	n.model.hands().begin("startle")
	n.model.vital().feel("fear" if n in [chef] or waiters.any(func(d: Dictionary) -> bool: return d.n == n) else "angry")
	g.sound.play("whistle", -10.0)
	raise(n.pos2)
	n.bubble_time = 0.0
	n.say(lines[rng.randi() % lines.size()], 2.6, true)


## Le chef et les serveurs aussi ont des yeux : quelqu'un qui force une serrure devant eux, ils appellent les gardes.
func _staff_eyes(delta: float) -> void:
	var seen_by: Npc = null
	if tale.forcing() and p.alive:
		for n: Npc in [chef] + waiters.map(func(d: Dictionary) -> Npc: return d.n):
			if is_instance_valid(n) and tale.calm(n) and n.pos2.distance_to(p.pos2) < 7.0 and absf(angle_difference(n.facing, (p.pos2 - n.pos2).angle())) < 1.3 and g.world.clear_sight(n.pos2, p.pos2):
				seen_by = n
				tale.face(n, p.pos2, delta, 5.0)
				break
	_stare = _stare + delta if seen_by else maxf(0.0, _stare - delta)
	if _stare > 0.9:
		_stare = 0.0
		_red_handed(seen_by, SAY.staff)


var _stare := 0.0


func _seen(n: Npc, where: String) -> void:
	if loaded and where == "hall" and not _asked:
		_asked = true
		n.turn_to = p.pos2
		g._say([{"who": "player", "text": "Un vigile lève la main : « %s »" % SAY.cloche, "choices": EXCUSES_LINES()}], func(c: String) -> void:
			if c == "ok":
				if is_instance_valid(n):
					n.say("Ah. Elle n'aime pas attendre. File.", 2.6, true)
				_shoo = 30.0
			else:
				raise(n.pos2))
		return
	if where == "hall" and _shooed < 2 and not loaded:
		_shoo = DATA.SHOO
		n.say(SAY.shoo[_shooed] if _shooed == 0 else SAY.last, 3.0, true)
		n.model.hands().begin("halt")
		g.sound.play("whistle", -12.0)
		_shooed += 1
		g.hud.toast("Il t'a repéré : retourne au salon ou en cuisine.", 2.4)
		return
	raise(n.pos2)


static func EXCUSES_LINES() -> Array:
	return DATA.EXCUSES.map(func(e: Array) -> Array: return [e[0], "ok" if e[1] else "no"])


## L'alarme : les invités se sauvent, les vigiles dégainent, la police est en route.
func raise(where: Vector2) -> void:
	if mood == "panic":
		return
	mood = "panic"
	panic_t = 0.0
	_bell = 0.0
	pilfer = 0.0
	if glasses >= 0:
		spill()
	g.sound.play("wake_up", -3.0)
	g._impact(0.05, 0.3)
	if _piano:
		_piano.stop()
	if _murmur:
		_murmur.stop()
	for d: Dictionary in guards:
		if is_instance_valid(d.cone):
			d.cone.visible = false
	var first := true
	for n in [guards[0].n, guards[1].n, porter]:
		if not is_instance_valid(n) or not n.alive or n.state == Npc.State.KNOCKED:
			continue
		if first:
			n.say(SAY.halt[rng.randi() % SAY.halt.size()], 2.6, true)
			first = false
		n.set_meta("arm", "taser")
		n.brave = true
		n.provoked = true
		n.threat = where
		n.state = Npc.State.FIGHT
		n.timer = 60.0
	alarm.emit()


func _panic(delta: float) -> void:
	var was := panic_t
	panic_t += delta
	_bell -= delta
	if _bell <= 0.0 and panic_t < 40.0:
		_bell = 1.3
		g.sound.play("alarm_bell", -7.0)
	if was < DATA.POLICE_IN and panic_t >= DATA.POLICE_IN:
		g.police.alarm(DATA.CRIME, h.street, not p.mask_on)
		g.hud.toast("La police est prévenue !", 2.2)
	var i := 0
	for d: Dictionary in guests:
		var n: Npc = d.n
		i += 1
		if not is_instance_valid(n) or not n.alive or n.state == Npc.State.KNOCKED:
			continue
		if n.has_meta("gone"):
			continue
		tale.hold(n)
		if d.act != "run":
			d.act = "run"
			_cup(n, false)
			n.model.hands().work = ""
			n.model.vital().feel("fear")
			if i % 3 == 0:
				n.say(SAY.panic[rng.randi() % SAY.panic.size()], 2.2, true)
			if i % 2:
				n.model.hands().begin("startle")
		if i % 4 == 0:
			# Un sur quatre se fait tout petit sur place.
			tale.still(n, delta)
			n.model.hands().work = "cower"
		elif panic_t > 0.4 + 0.12 * i:
			# Dehors ! Jusqu'à la porte, puis tout droit dans le tambour, où il disparaît.
			var gate: Vector2 = h.landing
			if absf(n.pos2.x - gate.x) < 0.75 and n.pos2.y > gate.y - 2.6:
				n.vel2 = Vector2((gate.x - n.pos2.x) * 2.0, 4.2)
				n.facing = rotate_toward(n.facing, PI / 2.0, 9.0 * delta)
				n.step_move(delta)
				if n.pos2.y > gate.y - 0.75:
					n.set_meta("gone", true)
					n.pos2 = gate + Vector2(0, 0.6)
					n.collision_layer = 0
					n.collision_mask = 0
					g.npcs.set_present(n, false)
			else:
				walk(n, gate + Vector2(0, -2.2), 5.0, delta, 0.3)
	for n in [host, chef, pianist]:
		if is_instance_valid(n) and n.alive and n.state != Npc.State.KNOCKED:
			tale.hold(n)
			n.model.sit = 0.0
			tale.still(n, delta)
			_scared(n, was)
	for d: Dictionary in waiters:
		var n: Npc = d.n
		if is_instance_valid(n) and n.alive and n.state != Npc.State.KNOCKED:
			if _trays.has(n):
				_tray(n, false)
				g.sound.play("tray_fall", -10.0)
			tale.hold(n)
			tale.still(n, delta)
			_scared(n, was)


## Il sursaute, crie, puis se fait tout petit.
func _scared(n: Npc, was: float) -> void:
	var late := 0.1 + 0.13 * (n.id_number() % 5)
	if was <= late and panic_t > late:
		n.model.hands().work = ""
		n.model.hands().begin("startle")
		n.model.vital().feel("fear")
		g.npcs.fright.cries.append([n.pos2, "cry_high" if n.look.get("fem", false) or n.look.has("lips") else "cry_low"])
	elif panic_t > late + 0.55:
		n.model.hands().work = "scream" if panic_t < late + 1.7 else "cower"


# ————————————————————————— À l'écran —————————————————————————

func draw(_delta: float) -> void:
	for d: Dictionary in guards:
		var n: Npc = d.n
		if not is_instance_valid(n):
			continue
		var c: MeshInstance3D = d.cone
		c.visible = mood == "party" and tale.calm(n) and room(p.pos2) != "salon"
		c.global_transform = Transform3D(Basis(Vector3.UP, -n.facing), tale.here(n.pos2, 0.09))
		(c.material_override as StandardMaterial3D).albedo_color = Color("#ffe08a").lerp(Color("#ff6a4a"), float(d.eye)) * Color(1, 1, 1, 0.28 + 0.25 * float(d.eye))
	for n in _trays:
		if is_instance_valid(n) and is_instance_valid(_trays[n]):
			_place(_trays[n], n.model)
	for n in _cups:
		if is_instance_valid(n) and is_instance_valid(_cups[n]):
			var c: MeshInstance3D = _cups[n]
			c.visible = n.model.is_visible_in_tree() and n.seen
			if c.visible:
				c.global_transform = Transform3D(Basis(Vector3.UP, -n.model.rotation.y).scaled(Vector3.ONE * 1.5), n.model.fore_r.global_transform * Vector3(0.05, -0.23, 0.0))
	if _mine:
		_place(_mine, p.model)


## Marcher dans la salle, en contournant meubles et gens. Vrai : arrivé.
func walk(n: Npc, to: Vector2, speed: float, delta: float, close := 0.55) -> bool:
	var left := n.pos2.distance_to(to)
	if left < close:
		tale.still(n, delta)
		return true
	# Le prochain coin à contourner ne se recalcule que quatre fois par seconde.
	var turn: Dictionary = n.get_meta("turn", {})
	if turn.is_empty() or (turn.to as Vector2).distance_to(to) > 0.6 or float(turn.t) <= 0.0 or n.pos2.distance_to(turn.via) < 0.35:
		turn = {"to": to, "via": g.world.halls.toward(n.pos2, to), "t": 0.25 + 0.01 * (n.get_instance_id() % 9)}
		n.set_meta("turn", turn)
	turn.t = float(turn.t) - delta
	var way: Vector2 = (turn.via as Vector2) - n.pos2
	n.vel2 = n.vel2.lerp(way.normalized() * minf(speed, left * 3.0 + 0.5), 1.0 - exp(-7.0 * delta))
	n.facing = rotate_toward(n.facing, n.vel2.angle(), 9.0 * delta)
	n.step_move(delta)
	return false
