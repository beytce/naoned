extends StrangerTale
## Inès, photographe. 1. Trois cartes postales. 2. Le goéland blanc, qu'on approche seulement quand il picore.
## 3. La preuve : l'adjoint au maire et sa mallette, derrière le vieux fort, sans se faire voir.

const CARDS := [
	{"name": "le moulin", "at": Vector2(735, -845), "tall": 9.0, "want": 0.42},
	{"name": "les brebis", "at": Vector2(774, -772), "tall": 1.1, "want": 0.05},
	{"name": "la fontaine de Calisson", "at": Vector2(222, -716), "tall": 3.0, "want": 0.13},
]
const ROOSTS := [Vector2(-120, 262), Vector2(-120, 284), Vector2(-108, 242)]
const FORT := Vector2(284, 326)

var _done := {}
var _gull: Node3D
var _wings: Array[Node3D] = []
var _bird := {}
var _men: Array[Npc] = []
var _guards: Array[Npc] = []
var _deal := ""
var _dt := 0.0
var _proof := false


func begin() -> bool:
	match chapter:
		0:
			go("cards")
		1:
			_bird = {"pos": ROOSTS[0], "to": ROOSTS[0], "from": ROOSTS[0], "h": 0.0, "fly": -1.0, "yaw": 0.0, "nerves": 0.0, "leg": 0, "look": false, "beat": 2.0}
			_gull = piece("gull_0")
			for i in 2:
				_wings.append(piece("gull_wing_0"))
			go("stalk")
		2:
			go("wait_night")
	hold_in(p.model, "m_camera_0")
	if host:
		host.model.hands().begin("give")
		p.model.hands().begin("receive")
	return true


func update(delta: float) -> void:
	# L'appareil : à la main quand on est à pied, au cou sinon.
	if p.vehicle == null and not p.model.keep_prop and p.weapon == "fists" and phase != "back" and not g.swim_side.wet():
		hold_in(p.model, "m_camera_0")
	match chapter:
		0: _postcards()
		1: _stalk(delta)
		2: _watch(delta)
	if phase == "back":
		goal = host.pos2 if host and is_instance_valid(host) else StrangersSide.spot(who)


# ————————————————————————— 1. Cartes postales —————————————————————————

func _postcards() -> void:
	if phase != "cards":
		return
	if _done.size() == CARDS.size():
		go("back")
		g.hud.toast("Les trois sont dans la boîte. Retourne voir Inès.", 3.0)
		return
	goal = Vector2.INF
	for i in CARDS.size():
		if not _done.has(i) and (goal == Vector2.INF or _card_at(i).distance_to(p.pos2) < goal.distance_to(p.pos2)):
			goal = _card_at(i)


func _card_at(i: int) -> Vector2:
	if i != 1:
		return CARDS[i].at
	# Les brebis se promènent : la plus proche du milieu du pré.
	var best: Vector2 = CARDS[1].at
	var d := 40.0
	for a: Dictionary in g.farm_side.country.animals:
		if a.kind == "sheep" and (a.pos as Vector2).distance_to(CARDS[1].at) < d:
			d = (a.pos as Vector2).distance_to(CARDS[1].at)
			best = a.pos
	return best


func _card_near() -> int:
	for i in CARDS.size():
		if not _done.has(i) and _card_at(i).distance_to(p.pos2) < 22.0:
			return i
	return -1


# ————————————————————————— 2. Le goéland —————————————————————————

func _stalk(delta: float) -> void:
	if phase != "stalk":
		_fly(delta)
		return
	var b := _bird
	goal = b.to
	if b.fly >= 0.0:
		_fly(delta)
		return
	b.beat -= delta
	if b.beat <= 0.0:
		b.look = not b.look
		b.beat = rng.randf_range(1.5, 2.4) if b.look else rng.randf_range(1.7, 3.2)
	var d := p.pos2.distance_to(b.pos)
	if b.look:
		b.yaw = rotate_toward(b.yaw, (p.pos2 - (b.pos as Vector2)).angle() + 0.5 * sin(t * 5.0), 5.0 * delta)
	var pace := p.vel2.length() if p.vehicle == null else 20.0
	var fear := 0.0
	if d < 24.0:
		# Il ne pardonne ni la course, ni un geste quand il relève la tête.
		if pace > 7.4:
			fear = 1.4
		elif pace > 1.2 and b.look:
			fear = 1.1
		elif d < 2.4:
			fear = 1.0
	b.nerves = clampf(float(b.nerves) + (fear if fear > 0.0 else -0.45) * delta, 0.0, 1.0)
	if b.nerves >= 1.0:
		_startle()


func _startle() -> void:
	var b := _bird
	b.leg = (int(b.leg) + 1) % ROOSTS.size()
	b.from = b.pos
	b.to = ROOSTS[b.leg]
	b.fly = 0.0
	b.nerves = 0.0
	b.look = false
	b.beat = 2.0
	g.sound.play("draw_cloth", -8.0)
	g.hud.toast("Il s'est envolé. Il s'est reposé un peu plus loin.", 2.6)


func _fly(delta: float) -> void:
	var b := _bird
	if b.fly < 0.0:
		return
	b.fly = minf(1.0, float(b.fly) + delta / 3.2)
	var u := smoothstep(0.0, 1.0, float(b.fly))
	var side_way := ((b.to as Vector2) - (b.from as Vector2)).orthogonal().normalized() * sin(u * PI) * 9.0
	var next: Vector2 = (b.from as Vector2).lerp(b.to, u) + side_way
	if next.distance_to(b.pos) > 0.001:
		b.yaw = lerp_angle(b.yaw, (next - (b.pos as Vector2)).angle(), 1.0 - exp(-9.0 * delta))
	b.pos = next
	b.h = sin(u * PI) * 6.0
	if b.fly >= 1.0:
		b.fly = -1.0
		b.h = 0.0


# ————————————————————————— 3. La preuve —————————————————————————

func _night() -> bool:
	return g.clock.hour >= 20.5 or g.clock.hour < 5.0


func _watch(delta: float) -> void:
	match phase:
		"wait_night":
			goal = FORT + Vector2(-6, -8)
			if _night() and p.pos2.distance_to(FORT) < 90.0 and not ViewFrame.shows(FORT):
				_meeting()
				go("spy")
		"spy":
			goal = FORT if p.pos2.distance_to(FORT) > 26.0 else Vector2.INF
			_talks(delta)
			for i in _guards.size():
				var n := _guards[i]
				if not is_instance_valid(n) or not n.alive:
					continue
				if n.state in [Npc.State.FIGHT, Npc.State.FLEE, Npc.State.KNOCKED]:
					_alarm()
					return
				patrol(n, [[FORT + Vector2(-15, -15), FORT + Vector2(-3, -20), FORT + Vector2(-13, -5)], [FORT + Vector2(9, -8), FORT + Vector2(9, -22), FORT + Vector2(3, -14)]][i], delta, 1.25)
				var k := noticed(n, delta)
				if k > 0.25 and k < 0.25 + delta:
					say(n, "Hein ? Y a quelqu'un ?", 1.8, false)
				if k >= 1.0:
					_alarm()
					return
		"escape":
			goal = Vector2.INF
			var hot := false
			for n in _guards + _men:
				if is_instance_valid(n) and n.alive and n.state == Npc.State.FIGHT and n.pos2.distance_to(p.pos2) < 34.0:
					hot = true
			if p.pos2.distance_to(FORT) > 75.0 or not hot and pt > 3.0:
				go("back")
				g.hud.toast("Personne derrière toi. Porte la photo à Inès.", 3.0)


## L'adjoint, l'homme aux billets et deux guetteurs prennent place, hors de vue.
func _meeting() -> void:
	var melon: Dictionary = Npc.LOOKS.member(rng, Npc.LOOKS.GANGS["melon"]) if Npc.LOOKS.GANGS.has("melon") else look("m", "", ["suit"])
	var a := actor(solid(FORT + Vector2(-1.1, 0)), {"skin": "#e6bb98", "iris": "#4a7fa8", "hair": "#cfcac0", "hair_style": "side", "head": "d", "eyes": "sethalf", "brows": "set",
		"mouth": "set", "body": "b", "outfit": "suit", "shirt": "#e9e4d8", "coat": "#7a6a56", "tie": "#3e5f8a", "pants": "#6a5b49", "footwear": "dress", "shoes": "#3a2a22", "scale": 1.0, "role": ""}, "L'adjoint", 0.0)
	var b := actor(solid(FORT + Vector2(1.1, 0)), melon, "Chapeau-Melon", PI)
	_men = [a, b]
	hold_in(b.model, "m_briefcase_0", Color("#7a5236"))
	for i in 2:
		var n := actor(solid(FORT + [Vector2(-15, -15), Vector2(9, -8)][i]), Npc.LOOKS.member(rng, Npc.LOOKS.GANGS["melon"]) if Npc.LOOKS.GANGS.has("melon") else look("m", "", ["suit"]), "Guetteur")
		n.set_meta("outlaw", true)
		n.brave = true
		watchful(n)
		_guards.append(n)
	_deal = "talk"
	_dt = 0.0


## Ils parlent, la mallette passe de l'un à l'autre, il l'ouvre, il la rend ; et cela recommence tant qu'on n'a rien vu.
func _talks(delta: float) -> void:
	_dt += delta
	var a := _men[0]
	var b := _men[1]
	for n in _men:
		if not is_instance_valid(n) or n.state in [Npc.State.FIGHT, Npc.State.FLEE, Npc.State.KNOCKED]:
			_alarm()
			return
		still(n, delta)
	face(a, b.pos2, delta)
	face(b, a.pos2, delta)
	var seen := p.pos2.distance_to(FORT) < 26.0
	match _deal:
		"talk":
			if fmod(_dt, 4.2) < delta and seen:
				say([a, b][int(_dt / 4.2) % 2], ["Le vieux quartier sera vide avant l'automne.", "Et si quelqu'un parle ?", "Personne ne parle. C'est pour ça qu'on vous paie.", "Alors voici de quoi continuer."][int(_dt / 4.2) % 4], 3.4)
			if _dt > 15.0 and seen:
				_deal = "case"
				_dt = 0.0
				b.model.hands().begin("give", Vector3.INF, func() -> void:
					hold_in(b.model, "")
					hold_in(a.model, "m_briefcase_0", Color("#7a5236")))
				a.model.hands().begin("receive")
				g.hud.toast("La mallette ! Maintenant !", 2.2)
		"case":
			a.model.hands().work = "cradle" if _dt > 1.0 and _dt < 6.0 else ""
			if _dt > 9.0:
				_deal = "talk"
				_dt = 0.0
				a.model.hands().begin("give", Vector3.INF, func() -> void:
					hold_in(a.model, "")
					hold_in(b.model, "m_briefcase_0", Color("#7a5236")))


func _alarm() -> void:
	for n in _guards + [_men[1]]:
		if is_instance_valid(n) and n.alive and n.state != Npc.State.KNOCKED:
			n.set_meta("outlaw", true)
			n.provoked = true
			n.threat = p.pos2
			n.state = Npc.State.FIGHT
			n.timer = 24.0
	if is_instance_valid(_men[0]) and _men[0].alive:
		g.npcs._flee(_men[0], p.pos2, ["Pas de photo ! Pas de photo !"], 12.0)
	for n in _cones:
		_cones[n].visible = false
	g.sound.play("whistle", -8.0)
	if _proof:
		go("escape")
	else:
		lose("Ils t'ont repéré avant la photo.")


# ————————————————————————— Commun —————————————————————————

func context() -> Array:
	if not free_hands():
		return []
	if phase == "back":
		return ["Montrer", "Montrer les photos à Inès" if chapter == 0 else "Montrer la photo à Inès"] if host and near(host, 2.6) else []
	if chapter == 0 and _card_near() >= 0:
		return ["Cadrer", "Photographier %s" % CARDS[_card_near()].name]
	if chapter == 1 and phase == "stalk" and _bird.fly < 0.0 and p.pos2.distance_to(_bird.pos) < 9.5:
		return ["Cadrer", "Photographier le goéland"]
	if chapter == 2 and phase == "spy" and p.pos2.distance_to(FORT) < 24.0:
		return ["Cadrer", "Photographier la rencontre"]
	return []


func action() -> void:
	if phase == "back":
		hold_in(p.model, "")
		p.model.hands().begin("give")
		host.model.hands().begin("receive")
		win()
		return
	match chapter:
		0:
			var i := _card_near()
			var c: Dictionary = CARDS[i]
			g.viewfinder.open({"subjects": [{"at": _card_at(i), "tall": c.tall}], "at": _card_at(i) - Vector2(0, float(c.tall) * 0.5), "title": String(c.name).capitalize(), "want": c.want, "dist": 30.0 if i != 0 else 40.0}, func(score: float) -> void:
				if score > 0.45:
					_done[i] = true
					g.hud.toast("%s : c'est dans la boîte (%d sur %d)" % [String(c.name).capitalize(), _done.size(), CARDS.size()], 2.6)
				elif score >= 0.0:
					g.hud.toast("Coupée, ou trop loin. Refais-la.", 2.4))
		1:
			g.viewfinder.open({"subjects": [{"at": _bird.pos, "tall": 0.7}], "at": _bird.pos, "title": "Le goéland blanc", "want": 0.055, "dist": 18.0}, func(score: float) -> void:
				if score > 0.45 and _bird.fly < 0.0:
					go("back")
					_startle()
					g.hud.toast("Il t'a regardé droit dans l'objectif. Montre ça à Inès.", 3.2)
				elif score >= 0.0:
					g.hud.toast("Floue. Il faut l'avoir bien au milieu.", 2.4))
		2:
			g.viewfinder.open({"subjects": _men, "at": FORT, "title": "La preuve", "want": 0.11, "dist": 26.0}, func(score: float) -> void:
				if score < 0.0 or phase != "spy":
					return
				if _deal != "case":
					g.hud.toast("On les voit, mais sans la mallette. Attends l'échange.", 3.0)
				elif score < 0.4:
					g.hud.toast("On ne les reconnaît pas. Recadre.", 2.6)
				else:
					# L'éclair les a prévenus.
					_proof = true
					g.hud.toast("Tu l'as ! L'éclair les a prévenus : file !", 3.0)
					_alarm())


func draw(delta: float) -> void:
	super.draw(delta)
	if _gull == null:
		return
	var b := _bird
	var flying: bool = b.fly >= 0.0
	var peck := 0.0 if flying or b.look else maxf(0.0, sin(t * 6.0)) * 0.7
	var body := Basis(Vector3.UP, PI / 2.0 - float(b.yaw)) * Basis(Vector3.RIGHT, peck - (0.22 if b.look else 0.0))
	_gull.transform = Transform3D(body.scaled(Vector3.ONE * 1.55), here(b.pos, float(b.h) + (0.03 * sin(t * 9.0) if b.look else 0.0)))
	for i in 2:
		_wings[i].visible = flying
		var flap := sin(t * 9.0) * 0.5
		_wings[i].transform = _gull.transform * Transform3D(Basis(Vector3.UP, PI * i) * Basis(Vector3.BACK, flap), Vector3(0, 0.32, 0))


func status() -> String:
	if phase == "back":
		return "Porte %s à Inès, au moulin" % ("les photos" if chapter == 0 else "la photo")
	match chapter:
		0: return "Cartes postales : %d sur %d" % [_done.size(), CARDS.size()]
		1:
			if p.pos2.distance_to(_bird.pos) > 30.0:
				return "Trouve le goéland blanc sur la jetée de la plage"
			return "Il te regarde : ne bouge plus !" if _bird.look else "Il picore : approche"
	if phase == "wait_night":
		return "Derrière le vieux fort, à la nuit tombée (21 h)" if not _night() else "Va derrière le vieux fort"
	return {"spy": "Cadre-les quand la mallette change de main, sans te faire voir", "escape": "Sème-les !"}.get(phase, "")
