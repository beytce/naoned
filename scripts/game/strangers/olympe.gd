extends StrangerTale
## Madame Olympe, du Vieux-Carillon. 1. Arracher cinq avis d'expropriation sous le nez de l'homme de la mairie.
## 2. Prendre les plans des géomètres pendant qu'ils ont le dos tourné. 3. La pelleteuse : les voisins se donnent la main.

const FINE := 40
const SITE := Vector2(101.0, 111.0)
const LINE := Vector2(80.5, 106.0)
const DIGGER := Vector2(91.5, 106.0)

var _walls: Array[Dictionary] = []
var _agent: Npc
var _torn := 0
var _anger := 0.0
var _men: Array[Npc] = []
var _plans: Node3D
var _table := Vector2.ZERO
var _tripod := Vector2.ZERO
var _has := false
var _folk: Array[Npc] = []
var _thugs: Array[Npc] = []
var _digger := {}
var _driver: CharacterModel
var _engine := 1.0
var _swing := 0.0
var _climb := -1.0


func begin() -> bool:
	match chapter:
		0:
			_find_walls()
			if _walls.size() < 5:
				return false
			for w in _walls:
				w.node = piece("o_notice_0")
				(w.node as Node3D).position = here(w.at, 1.02) + Vector3(0, 0, 0.05)
				(w.node as Node3D).rotation = Vector3(0, float(w.yaw), 0)
			var far := _walls[3]
			_agent = actor(far.foot, {"skin": "#dead85", "iris": "#5a3a22", "hair": "#4a3022", "hair_style": "side", "head": "c", "eyes": "sethalf", "brows": "set", "mouth": "set",
				"glasses": "round", "body": "m", "outfit": "suit", "shirt": "#e9e4d8", "coat": "#5a6b54", "tie": "#8a6a2a", "pants": "#4b5a47", "footwear": "dress", "shoes": "#3a2a22", "scale": 1.0, "role": ""}, "L'homme de la mairie")
			hold_in(_agent.model, "m_notice_0")
			watchful(_agent)
			go("tear")
		1:
			_survey()
			go("sneak")
		2:
			_site()
			go("stand")
	return true


func update(delta: float) -> void:
	if phase == "back":
		goal = host.pos2 if host and is_instance_valid(host) else StrangersSide.spot(who)
		if chapter == 1 and _men.size() > 0:
			_pursuit(delta)
		elif _agent:
			_patrol_agent(delta)
		return
	match chapter:
		0: _tear(delta)
		1: _sneak(delta)
		2: _stand(delta)


# ————————————————————————— 1. Les affiches —————————————————————————

## Cinq murs du quartier qui regardent la caméra (vers le sud), bien plats, au bord d'un trottoir.
func _find_walls() -> void:
	var w: ZoneWorld = g.world
	var home := StrangersSide.spot(who)
	var all := []
	for id: String in w.nodes:
		var q: Vector2 = w.nodes[id].pos
		var d := q.distance_to(home)
		if d > 16.0 and d < 78.0:
			all.append([d + rng.randf() * 14.0, q])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in all:
		var q: Vector2 = e[1]
		var up := 0.0
		while up < 7.0 and not w.blocked(q - Vector2(0, up), 0.05):
			up += 0.1
		if up >= 7.0 or up < 0.8:
			continue
		var hit := q - Vector2(0, up)
		var flat := true
		for x: float in [-0.7, 0.7]:
			if not w.blocked(hit + Vector2(x, -0.18), 0.05) or w.blocked(hit + Vector2(x, 0.35), 0.05):
				flat = false
		var stone := false
		for c: Dictionary in w.colliders_near(hit - Vector2(0, 0.2), 0.2):
			stone = stone or c.tag == "building"
		if not flat or not stone or _walls.any(func(o: Dictionary) -> bool: return (o.at as Vector2).distance_to(hit) < 13.0):
			continue
		_walls.append({"at": hit + Vector2(0, 0.06), "foot": w.free_spot(hit + Vector2(0, 0.95)), "yaw": 0.0, "done": false, "node": null})
		if _walls.size() == 5:
			return


func _wall_near() -> int:
	for i in _walls.size():
		if not _walls[i].done and (_walls[i].foot as Vector2).distance_to(p.pos2) < 1.9:
			return i
	return -1


func _tear(delta: float) -> void:
	goal = Vector2.INF
	for w in _walls:
		if not w.done and (goal == Vector2.INF or (w.foot as Vector2).distance_to(p.pos2) < goal.distance_to(p.pos2)):
			goal = w.foot
	_patrol_agent(delta)


func _patrol_agent(delta: float) -> void:
	if not is_instance_valid(_agent) or not _agent.alive:
		return
	if _agent.busy():
		return
	_anger = maxf(0.0, _anger - delta)
	if _anger > 0.0:
		# « Hé ! » Il court après lui, pas très bien.
		if travel(_agent, p.pos2, 6.0, delta, 1.3) and p.vehicle == null and p.alive:
			_anger = 0.0
			var paid: bool = p.pay(FINE)
			say(_agent, "Dégradation d'affichage municipal ! %d euros !" % FINE if paid else "Pas un sou ? Alors filez, avant que je me fâche !", 3.4)
			_agent.model.hands().begin("point", hands_of_player())
			if paid:
				g.hud.toast("Amende : −%d €" % FINE, 2.4)
				g.sound.play("denied" if ResourceLoader.exists("res://assets/sounds/denied.wav") else "buy", -10.0)
			_agent.set_meta("rest", 5.0)
			_eyes[_agent] = 0.0
		return
	patrol(_agent, _walls.map(func(w: Dictionary) -> Vector2: return w.foot), delta, 1.7)
	# Il ne s'intéresse à lui que près d'une affiche, ou quand il l'arrache.
	var busy: bool = p.model.hands().what == "tear"
	var k := noticed(_agent, delta * (3.0 if busy else 0.8), phase == "back" or _wall_near() < 0 and not busy)
	if k >= 1.0:
		_anger = 11.0
		_eyes[_agent] = 0.0
		say(_agent, ["Hé ! Vous, là ! Reposez ça !", "C'est un document officiel !"][rng.randi() % 2], 2.4)
		g.sound.play("whistle", -12.0)


func hands_of_player() -> Vector3:
	return here(p.pos2, 1.0)


# ————————————————————————— 2. Les plans —————————————————————————

func _survey() -> void:
	var w: ZoneWorld = g.world
	_tripod = w.free_spot(SITE)
	put(piece("o_theodolite_0"), _tripod, 0.0)
	_table = w.free_spot(SITE + Vector2(4.6, 1.6))
	put(piece("o_crate_0"), _table, 0.2)
	_plans = piece("o_plans_0")
	put(_plans, _table, 0.2, 0.52)
	var vest := {"outfit": "vest", "coat": "#e8862f", "shirt": "#dfd8c8", "pants": "#4a4f58", "hair_style": "helmet", "helmet": "#f3efe4", "footwear": "boot", "shoes": "#5a4632"}
	for i in 2:
		var l := look("m")
		l.merge(vest, true)
		var n := actor(w.free_spot(SITE + [Vector2(1.0, 0.1), Vector2(3.0, -1.0)][i]), l, "Géomètre", PI if i == 0 else 0.4)
		watchful(n)
		_men.append(n)


## Chacun son tour : l'œil dans la lunette (dos tourné), puis un regard autour.
func _looks_away(i: int) -> bool:
	return fmod(t + i * 4.4, 9.6) < 6.2


func _sneak(delta: float) -> void:
	goal = _table if p.pos2.distance_to(_table) > 7.0 else Vector2.INF
	for i in 2:
		var n := _men[i]
		if not is_instance_valid(n) or not n.alive or n.busy():
			if is_instance_valid(n) and n.state in [Npc.State.FIGHT, Npc.State.FLEE, Npc.State.KNOCKED]:
				lose("Pas comme ça ! Madame Olympe voulait de la discrétion.")
				return
			continue
		still(n, delta)
		var away := _looks_away(i)
		n.model.hands().work = "" if not away else ("shoot" if i == 0 else "map")
		var want := (_tripod - n.pos2).angle() if away and i == 0 else (PI * 0.95 if away else (_table - n.pos2).angle() + 0.7 * sin(t * 1.7 + i))
		n.facing = rotate_toward(n.facing, want, 3.6 * delta)
		(_cones[n] as Node3D).visible = not away
		var k := noticed(n, delta, away or p.pos2.distance_to(_table) > 5.0)
		if k >= 1.0:
			_eyes[n] = 0.0
			say(n, ["Reculez, monsieur, c'est un chantier.", "On ne touche pas, merci."][i], 2.6)
			n.model.hands().begin("point", hands_of_player())
			set_meta("wary", t + 5.0)


func _pursuit(delta: float) -> void:
	# Ils s'en aperçoivent quelques secondes plus tard.
	if pt < 3.4:
		for n in _men:
			if calm(n):
				still(n, delta)
		return
	if not has_meta("shout"):
		set_meta("shout", true)
		for n in _cones:
			(_cones[n] as Node3D).visible = false
		_cones.clear()
		say(_men[0], "Les plans ! Où sont les plans ?!", 2.6)
		g.sound.play("whistle", -10.0)
	for i in 2:
		var n := _men[i]
		if not calm(n):
			continue
		n.model.hands().work = ""
		if pt < 17.0 and p.vehicle == null:
			travel(n, p.pos2, 6.2 - i * 0.7, delta, 0.9)
			if n.pos2.distance_to(p.pos2) < 1.1 and p.stun_time <= 0.0:
				n.model.hands().begin("snatch")
				hold_in(p.model, "")
				lose("Ils ont repris leurs plans.")
				return
		else:
			still(n, delta)
			if pt > 17.0 and not n.has_meta("sorry"):
				n.set_meta("sorry", true)
				n.model.hands().begin("despair")


# ————————————————————————— 3. La pelleteuse —————————————————————————

func _site() -> void:
	var w: ZoneWorld = g.world
	for part: String in ["base", "house", "boom", "arm", "bucket"]:
		_digger[part] = piece("o_digger_%s_0" % part)
	for i in 6:
		var q: Vector2 = w.free_spot(LINE + Vector2(0.15 * absf(i - 2.5), (i - 2.5) * 1.15))
		var n := actor(q, look(["f", "m"][i % 2], "old" if i in [1, 4] else ""), "Voisin" if i % 2 else "Voisine", 0.0)
		n.set_meta("mood", "worry")
		_folk.append(n)
	for i in 3:
		var n := actor(w.free_spot(LINE + Vector2(3.3, (i - 1) * 1.9)), look("m", "young", ["tank", "tee", "jacket", "hoodie"]), "Gros bras", PI)
		n.set_meta("outlaw", true)
		n.brave = true
		_thugs.append(n)
	_driver = CharacterModel.new({"skin": "#c98d62", "iris": "#5a3a22", "hair": "#4a3022", "hair_style": "helmet", "helmet": "#e2a92e", "head": "b", "eyes": "sethalf", "brows": "setbushy", "mouth": "set",
		"body": "b", "outfit": "vest", "coat": "#e8662f", "shirt": "#8a8f98", "pants": "#3a3f4a", "shoes": "#3a2a22", "scale": 1.0})
	_driver.shadow.visible = false
	g.add_child(_driver)
	things.append(_driver)
	g.city_audio.play_at("engine_diesel", DIGGER, -4.0, p.pos2, 60.0)


func _stand(delta: float) -> void:
	_swing += delta * _engine
	if _engine > 0.5 and fmod(t, 1.9) < delta and phase != "won":
		g.city_audio.play_at("engine_diesel", DIGGER, -8.0, p.pos2, 60.0)
	if _engine > 0.3 and fmod(t, 0.35) < delta:
		g.effects.smoke_puff(DIGGER + Vector2(1.2, 0.7), g._ground_at(DIGGER) + 1.7, 0.5)
	for i in _folk.size():
		var n := _folk[i]
		if not is_instance_valid(n) or not n.alive:
			continue
		if n.state == Npc.State.FLEE:
			n.state = Npc.State.WORK
			n.vel2 = Vector2.ZERO
		if not calm(n):
			continue
		still(n, delta)
		if phase == "won":
			n.model.hands().work = ["cheer", "clap", "dance"][i % 3]
			n.set_meta("mood", "happy")
			face(n, p.pos2, delta)
			continue
		n.facing = rotate_toward(n.facing, 0.0, 4.0 * delta)
		n.model.hands().work = "argue" if fmod(t + i * 1.3, 6.0) < 1.8 else ""
		if fmod(t + i * 2.1, 13.0) < delta:
			say(n, ["On ne bougera pas !", "Mon père est né dans cette rue !", "Le Carillon n'est pas à vendre !", "Rentrez chez vous !", "On a des chaises et du café !", "Honte à la mairie !"][i], 2.8, false)
	match phase:
		"stand":
			goal = LINE + Vector2(3.0, 0)
			for i in _thugs.size():
				var n := _thugs[i]
				if not calm(n):
					_brawl()
					return
				var mate := _folk[i * 2]
				if step(n, mate.pos2 + Vector2(1.05, 0.2), 1.6, delta, 0.5):
					face(n, mate.pos2, delta)
					if fmod(t + i * 1.7, 5.2) < delta and pt > 2.0:
						n.model.hands().begin("shove")
						if calm(mate):
							mate.model.hands().begin("tugged")
						g.sound.play("draw_cloth", -14.0)
			if p.pos2.distance_to(LINE) < 6.0 and pt > 3.0 and p.vehicle == null:
				say(_thugs[1], "Et toi, tu veux quoi ? Dégage !", 2.6)
				_brawl()
		"fight":
			if _rout(42.0) == 0:
				go("stop")
				g.hud.toast("Maintenant, la machine. Coupe le moteur !", 3.0)
		"stop":
			# Celui qu'on avait mis à terre se relève : il a compris, il file.
			_rout(INF)
			goal = DIGGER + Vector2(-0.2, 1.9)
			if _climb >= 0.0:
				_climb += delta
				p.vel2 = Vector2.ZERO
				if _climb > 1.15 and _driver.visible:
					_driver.visible = false
					var n := actor(solid(DIGGER + Vector2(0.6, -2.2)), _driver.look.duplicate(true) if "look" in _driver else look("m"), "Conducteur", -PI / 2.0)
					say(n, "D'accord, d'accord ! Gardez-la, votre rue !", 2.8, false)
					g.npcs._flee(n, p.pos2, [], 14.0)
				if _climb > 1.7:
					_engine = move_toward(_engine, 0.0, delta * 1.4)
				if _climb > 2.9:
					p.acting = false
					p.model.hands().stop()
					g.sound.play("boat_step", -8.0)
					go("won")
		"won":
			_rout(INF)
			_engine = 0.0
			goal = Vector2.INF
			if pt > 0.3 and not has_meta("joy"):
				set_meta("joy", true)
				for n in _folk:
					if calm(n) and n.pos2.distance_to(p.pos2) < 14.0:
						say(n, ["Il l'a arrêtée !", "Bravo !", "Vive le Carillon !"][rng.randi() % 3], 2.6, false)
						break
			if pt > 3.4:
				win()


## Les gros bras qui ont leur compte s'enfuient. Renvoie combien tiennent encore (à terre, celui qui a de la réserve va
## se relever pour se battre : il compte).
func _rout(enough: float) -> int:
	var left := 0
	for n in _thugs:
		if not is_instance_valid(n) or not n.alive or n.state == Npc.State.FLEE:
			continue
		if n.health > enough and n.state in [Npc.State.FIGHT, Npc.State.KNOCKED]:
			left += 1
			goal = n.pos2
		elif n.state in [Npc.State.FIGHT, Npc.State.WORK, Npc.State.WALK]:
			n.provoked = false
			g.npcs._flee(n, p.pos2, ["On n'est pas assez payés !", "Je me casse !", "C'est qui, ce type ?!"], 14.0)
	return left


func _brawl() -> void:
	for n in _thugs:
		if is_instance_valid(n) and n.alive:
			n.model.hands().work = ""
			n.provoked = true
			n.threat = p.pos2
			if n.state != Npc.State.KNOCKED:
				n.state = Npc.State.FIGHT
				n.timer = 40.0
	go("fight")


func strike(from: Vector2, _facing: float) -> void:
	if chapter == 2 and phase == "stand" and from.distance_to(LINE) < 9.0:
		_brawl()


# ————————————————————————— Commun —————————————————————————

func context() -> Array:
	if phase == "back":
		return ["Montrer", "Montrer les affiches" if chapter == 0 else "Donner les plans"] if host and near(host, 2.5) and free_hands() else []
	if not free_hands():
		return []
	if chapter == 0 and phase == "tear" and _wall_near() >= 0:
		return ["Arracher", "Arracher l'avis"]
	if chapter == 1 and phase == "sneak" and p.pos2.distance_to(_table) < 1.9:
		return ["Prendre", "Prendre les plans"] if t > float(get_meta("wary", 0.0)) else []
	if chapter == 2 and phase == "stop" and _climb < 0.0 and p.pos2.distance_to(DIGGER) < 3.4:
		return ["Monter", "Monter couper le moteur"]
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
			var w := _walls[_wall_near()]
			w.done = true
			p.facing = lerp_angle((w.at as Vector2 - p.pos2).angle(), 0.0, 0.25)
			p.model.hands().begin("tear", (w.node as Node3D).position + Vector3(0, 0.3, 0), func() -> void:
				drop(w.node)
				g.sound.play("paper_tear", -4.0)
				_torn += 1
				g.hud.toast("Avis arrachés : %d sur 5" % _torn, 1.8)
				if _torn >= 5:
					go("back"))
		1:
			p.model.hands().begin("stoop", here(_table, 0.6), func() -> void:
				drop(_plans)
				hold_in(p.model, "m_notice_0")
				g.sound.play("draw_cloth", -12.0)
				go("back"))
		2:
			_climb = 0.0
			p.acting = true
			p.facing = -PI / 2.0
			p.model.hands().begin("ladder", Vector3.INF, Callable(), 0.0, [0.05, 2.7, 0.1])
			g.sound.play("ladder", -8.0)


func draw(delta: float) -> void:
	super.draw(delta)
	if _digger.is_empty():
		return
	# L'engin fait face aux voisins (vers l'ouest) ; moteur coupé, la flèche redescend.
	var shake := 0.012 * sin(g._time * 37.0) * _engine
	var root := Transform3D(Basis(Vector3.UP, PI), here(DIGGER) + Vector3(0, shake, 0))
	(_digger.base as Node3D).global_transform = root
	var turn := 0.22 * sin(_swing * 0.7) * _engine
	var house := root * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	(_digger.house as Node3D).global_transform = house
	var up := lerpf(-0.12, 0.42 + 0.1 * sin(_swing * 0.9), smoothstep(0.0, 1.0, _engine))
	var boom := house * Transform3D(Basis(Vector3.BACK, up), Vector3(0.95, 1.35, -0.45))
	(_digger.boom as Node3D).global_transform = boom
	var bend := lerpf(-1.15, -1.5 + 0.25 * sin(_swing * 0.9 + 1.0), smoothstep(0.0, 1.0, _engine))
	var arm := boom * Transform3D(Basis(Vector3.BACK, bend), Vector3(2.9, 0.55, 0))
	(_digger.arm as Node3D).global_transform = arm
	(_digger.bucket as Node3D).global_transform = arm * Transform3D(Basis(Vector3.BACK, -0.5 + 0.4 * sin(_swing * 1.3) * _engine), Vector3(1.9, 0, 0))
	if _driver.visible:
		_driver.sit = 1.0
		_driver.driving = true
		_driver.animate(delta, 0.0)
		_driver.global_transform = house * Transform3D(Basis(), Vector3(-0.1, 1.42, -0.55))
	if _climb >= 0.0 and phase == "stop":
		var k := smoothstep(0.0, 0.9, _climb) * (1.0 - smoothstep(2.4, 2.9, _climb))
		var now := p.model.global_position
		var foot := here(DIGGER) + Vector3(-0.1, 0, 1.55)
		p.model.global_position = Vector3(lerpf(now.x, foot.x, k), now.y + 0.95 * k, lerpf(now.z, foot.z, k))


func status() -> String:
	if phase == "back":
		return "Retourne voir Madame Olympe"
	match chapter:
		0: return "Avis arrachés : %d sur 5" % _torn if _anger <= 0.0 else "L'homme de la mairie te poursuit !"
		1: return "Prends les plans quand ils ont le dos tourné"
	return {"stand": "Rejoins les voisins devant la pelleteuse", "fight": "Tiens tête aux gros bras", "stop": "Monte sur la pelleteuse et coupe le moteur"}.get(phase, "")


func gone() -> void:
	super.gone()
	if _climb >= 0.0:
		p.acting = false
		p.model.hands().stop()
