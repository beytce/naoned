extends StrangerTale
## Séraphin, trente ans maître d'hôtel à la bastide des Truffières, renvoyé pour avoir eu des scrupules.
## 1. Les préparatifs : une tenue de serveur, un coup d'œil depuis deux endroits. 2. Un soir de service, pour de vrai :
## servir, et bien regarder. 3. La Mirabelle d'or : le trousseau du patron, le carnet du bureau, la grille de la cave, et
## onze kilos de prune sous une cloche d'argent, au nez de tout le monde. Réglages : data/gala.gd.

const D := preload("res://data/gala.gd")
const SAY := D.SAY

var gala: Gala
var hand: HeistTouch
## Chapitre 1 : la housse est prise, points de vue déjà regardés.
var outfit := false
var looked := [false, false]
var _look := -1
var _held := 0.0
## Chapitre 2 : ce qu'on a repéré (trousseau, bureau, grille).
var seen := {"keys": false, "study": false, "gate": false}
## Chapitre 3.
var study_open := false
var code := false
var gate_open := false
var plum := false
var stowed: Vehicle = null
var cash := [false, false]
var got := 0
var _doors := {}
var _gem: Node3D
var _bell: Node3D
var _cloche: Node3D
var _swing := {"staff_door": 0.0, "tech_door": 0.0}
var _work := ""
var _work_t := 0.0
var _work_i := 0
var _work_at := Vector2.ZERO
var _alarm := false
var _warned := false
var _suit: Node3D


func begin() -> bool:
	steady = true
	if g.world.halls.behind("bastide").is_empty():
		return false
	g.halls.crossed.connect(_crossed)
	if chapter > 0:
		_shut("bastide_service", false)
		goal = _service_door()
	else:
		goal = _nearest_task()
		_hang()
	go("start")
	return true


func gone() -> void:
	if g.halls.crossed.is_connected(_crossed):
		g.halls.crossed.disconnect(_crossed)
	if gala:
		gala.close()
		gala = null
	_shut("bastide_service", true)
	g.world.set_door("bastide:staff_door", false)
	g.world.set_door("bastide:tech_door", false)
	p.arms = false
	super.gone()


## Ferme ou ouvre une porte de la bastide sur la rue.
func _shut(id: String, shut: bool) -> void:
	g.world.set_door(id + ":gate", not shut)
	if g._shop_doors:
		g._shop_doors.locked[id] = shut


func _back() -> Dictionary:
	return g.world.halls.behind("bastide").back


func _service_door() -> Vector2:
	return _back().street


# ————————————————————————— La porte passe dans le noir —————————————————————————

func _crossed(h: Dictionary, inward: bool, side_door: String) -> void:
	if h.get("id", "") != "bastide" or chapter == 0:
		return
	if inward:
		if gala == null:
			gala = Gala.new(self)
			gala.alarm.connect(_on_alarm)
		if not _alarm:
			g.halls.dress_up("waiter", {"id": "bastide", "street": _back().street})
			p.weapon = "fists"
			gala.open()
			_furnish()
			go("inside")
	else:
		_put_away()
		var busy := plum
		if gala:
			gala.close()
		if chapter == 1 and side_door != "":
			if gala.served >= D.SERVE[0] and not seen.values().has(false):
				win_at_home()
		if chapter == 2 and busy:
			go("car")


## Service fini : il va raconter ce qu'il a vu.
func win_at_home() -> void:
	goal = at
	go("tell")


func _put_away() -> void:
	for n: Node3D in [_gem, _bell]:
		if n:
			drop(n)
	_gem = null
	_bell = null
	for k: String in _doors:
		drop(_doors[k])
	_doors.clear()


## Les deux portes à clé et le trésor.
func _furnish() -> void:
	for k: String in ["staff_door", "tech_door"]:
		var r: Rect2 = g.world.door_box("bastide:" + k)
		var leaf := piece("hl_door_0", {"paint": Color("#7a4a2f") if k == "staff_door" else Color("#3b3f4a")})
		leaf.set_meta("hinge", Vector2(r.position.x, r.get_center().y))
		leaf.scale = Vector3(r.size.x, 1, 1)
		_doors[k] = leaf
		_swing[k] = 1.0 if k == "staff_door" and study_open or k == "tech_door" and gate_open else 0.0
		g.world.set_door("bastide:" + k, _swing[k] > 0.5)
	if not plum:
		var c := gala.at(gala.s.bell)
		_gem = piece("gm_mirabelle_0")
		_gem.global_transform = Transform3D(Basis().scaled(Vector3.ONE * 1.1), here(c, 1.06))
		_bell = piece("gm_bell_0")
		(_bell as MeshInstance3D).material_override = _glass()
		_bell.global_transform = Transform3D(Basis().scaled(Vector3.ONE * 1.12), here(c, 1.06))


static func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.82, 0.95, 1.0, 0.24)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	return m


func _on_alarm() -> void:
	_alarm = true
	_stop_work()
	# Les portes de la maison restent ouvertes : tout le monde se sauve.
	if chapter == 1:
		g.hud.toast("Tu es repéré. Sors de là !", 2.6)
	else:
		g.hud.toast("L'alarme ! Sauve-toi avec ce que tu as.", 2.6)


# ————————————————————————— À chaque tour —————————————————————————

func update(delta: float) -> void:
	match chapter:
		0: _prepare(delta)
		1: _service(delta)
		2: _coup(delta)


func _nearest_task() -> Vector2:
	var all: Array[Vector2] = []
	if not outfit:
		all.append(_shop_door())
	for i in 2:
		if not looked[i]:
			all.append(Vector2(D.LOOKOUTS[i][0], D.LOOKOUTS[i][1]))
	var best := at
	var bd := INF
	for q in all:
		if q.distance_to(p.street) < bd:
			bd = q.distance_to(p.street)
			best = q
	return best


func _shop() -> Dictionary:
	for it: Dictionary in g.world.interiors:
		if it.def.id == "laverie":
			return it
	return {}


func _shop_door() -> Vector2:
	return _shop().door_outside


func _prepare(delta: float) -> void:
	goal = _nearest_task()
	if _look >= 0:
		var q: Array = D.LOOKOUTS[_look]
		var house := _service_door() + Vector2(-12, -4)
		p.facing = rotate_toward(p.facing, (house - p.pos2).angle(), 6.0 * delta)
		_held += delta
		if p.vel2.length() > 0.8 or p.vehicle:
			_look = -1
			pose = ""
		elif _held > 2.6:
			looked[_look] = true
			_look = -1
			pose = ""
			g.sound.play("buy", -10.0)
			g.hud.toast(String(q[2]), 5.0)
	elif _work == "housse":
		_steal_the_suit(delta)
	if outfit and not looked.has(false):
		goal = at
		if host and near(host, 3.0):
			win()


## La tenue pend derrière le comptoir de la laverie : on la paie, ou on la décroche quand Madame Savon a le dos tourné.
func _rail() -> Vector2:
	var it := _shop()
	return Vector2(float(it.def.x) + 5.6, float(it.def.y) + 1.9)


## La housse sur son portant, à droite des machines.
func _hang() -> void:
	var q := _rail() + Vector2(0, -0.42)
	_suit = piece("gm_suit_0")
	put(_suit, q, 0.0, HandWork.FLOOR)


func _steal_the_suit(delta: float) -> void:
	_work_t += delta
	var keeper: Npc = g.npcs.keeper_of(_shop())
	if p.vel2.length() > 0.9:
		_stop_work()
		return
	if keeper and keeper.pos2.distance_to(p.pos2) < 7.0 and absf(angle_difference(keeper.facing, (p.pos2 - keeper.pos2).angle())) < 1.0:
		keeper.say("Dites donc ! Ça se paie, ça !", 2.6, true)
		g.police.crime("theft", p.pos2)
		_stop_work()
		_got_suit(true)
	elif _work_t > 1.6:
		_stop_work()
		_got_suit(true)


func _got_suit(stolen: bool) -> void:
	outfit = true
	if _suit:
		drop(_suit)
		_suit = null
	p.model.hands().begin("grab")
	g.sound.play("draw_cloth", -6.0)
	g.effects.twinkle(p.pos2, g._ground_at(p.pos2) + 1.0)
	g.hud.toast("Tenue de serveur : à ta taille%s." % (", et gratuite" if stolen else ""), 2.6)


## Commande d'essai : tale seraphin 3 [in|tray|study|cave|plum|panic] (dans la salle, un plateau en main…).
func trial(what: String) -> void:
	var h: Dictionary = g.world.halls.behind("bastide")
	p.vehicle = null
	p.pos2 = h.back.landing + Vector2(0, -2.4)
	g.halls.settle(h, true)
	g.halls.crossed.emit(h, true, "back")
	match what:
		"tray":
			gala.set_tray(D.GLASSES)
			p.pos2 = gala.at([20.6, 16.4])
		"study":
			_open_study()
			p.pos2 = gala.at([5.7, 4.6])
		"cave":
			study_open = true
			code = true
			_open_gate()
			p.pos2 = gala.at([32.3, 4.2])
		"plum":
			plum = true
			_cloche = piece("gm_cloche_0", {}, true)
			lift(_cloche)
			p.pos2 = gala.at([27.3, 12.0])
		"panic":
			p.pos2 = gala.at([12.0, 13.0])
			gala.raise(p.pos2)
	p.glide.snap(p.pos2, p.facing)
	g.camera.snap(p.pos2)


# ————————————————————————— Un soir de service —————————————————————————

func _service(delta: float) -> void:
	if phase == "tell":
		goal = at
		if host and near(host, 3.0):
			win()
		return
	if gala == null or not gala.inside():
		goal = _service_door()
		if _alarm:
			lose("Les vigiles t'ont sorti de la réception.")
		return
	gala.physics(delta)
	if _alarm:
		goal = gala.h.back.landing
		return
	if gala.served >= D.SERVE[0] and not seen.values().has(false):
		goal = gala.h.back.landing
	elif gala.glasses < 0:
		goal = gala.at(gala.s.pass)
	else:
		var q := gala.next_to_serve()
		goal = q if q != Vector2.INF else Vector2.INF


## Ce qui mérite un coup d'œil, à portée : « keys », « study », « gate » ou "".
func _curious() -> String:
	if gala == null or gala.host == null:
		return ""
	if not seen.study and p.pos2.distance_to(gala.at([7.7, 10.7])) < 1.6:
		return "study"
	if not seen.gate and p.pos2.distance_to(gala.at([27.3, 10.7])) < 1.6:
		return "gate"
	# Le maître de maison se promène : il passe après les portes, qui ne bougent pas.
	if not seen.keys and gala.host.pos2.distance_to(p.pos2) < 3.2:
		return "keys"
	return ""


# ————————————————————————— La Mirabelle d'or —————————————————————————

func _coup(delta: float) -> void:
	if gala and gala.inside():
		gala.loaded = plum
		gala.physics(delta)
		_jobs(delta)
		_where_next()
		return
	if phase in ["car", "hand", "given"] or stowed:
		if phase != "given":
			_getaway()
		return
	goal = _service_door()


func _where_next() -> void:
	if _alarm:
		goal = gala.h.back.landing if plum else goal
		if not plum:
			goal = gala.h.back.landing
		return
	if plum:
		goal = gala.h.back.landing
	elif gala.keys and not study_open:
		goal = gala.host.pos2 if gala.host else goal
	elif not study_open:
		goal = gala.at(gala.s.study_door)
	elif not code:
		goal = gala.at(gala.s.desk)
	elif not gate_open:
		goal = gala.at(gala.s.cellar_door)
	else:
		goal = gala.at(gala.s.plinth)


func _getaway() -> void:
	if phase == "hand":
		goal = at
		if host and _cloche and near(host, 2.3):
			_give()
		return
	if stowed:
		if not is_instance_valid(stowed) or stowed.wrecked:
			lose("La Mirabelle d'or a fondu avec la voiture.")
			return
		if p.vehicle != stowed:
			goal = stowed.pos2
		else:
			goal = at
		if p.vehicle == stowed and p.pos2.distance_to(at) < 26.0 and g.police.stars > 0 and not _warned:
			_warned = true
			g.hud.toast("Pas avec la police aux trousses : sème-les d'abord.", 3.0)
		return
	# La cloche dans les bras, il cherche sa voiture.
	var v := _car()
	goal = v.pos2 if v else _service_door()


## La voiture la plus proche où mettre la cloche.
func _car() -> Vehicle:
	var best: Vehicle = null
	var bd := 60.0
	for v in g.vehicles:
		if not is_instance_valid(v) or v.wrecked or v.driver or v is Boat or v.two_wheels:
			continue
		var d: float = v.pos2.distance_to(p.pos2)
		if d < bd:
			bd = d
			best = v
	return best


# ————————————————————————— Gestes qui durent —————————————————————————

func _begin(what: String, what_hands: String, need_touch: HeistTouch = null) -> void:
	_work = what
	_work_t = 0.0
	_work_at = p.pos2
	hand = need_touch
	if hand:
		hand.rng.randomize()
	pose = what_hands
	pose_at = Vector3.INF
	p.vel2 = Vector2.ZERO


func _stop_work() -> void:
	if _work == "":
		return
	_work = ""
	hand = null
	if gala:
		gala.pilfer = 0.0
	pose = "tray" if gala and gala.glasses >= 0 else ""


func touch() -> HeistTouch:
	return hand


## Est-il en train de forcer une porte ou un coffre (à ne pas faire devant quelqu'un) ?
func forcing() -> bool:
	return hand != null and _work != "keys"


func _jobs(delta: float) -> void:
	for k: String in _swing:
		var open: bool = study_open if k == "staff_door" else gate_open
		_swing[k] = move_toward(_swing[k], 1.0 if open else 0.0, delta * 2.2)
	if _work == "":
		return
	if not p.alive or p.stun_time > 0.0 or p.pos2.distance_to(_work_at) > (1.1 if _work == "keys" else 0.5):
		_stop_work()
		return
	_work_t += delta
	match _work:
		"keys":
			match gala.reach_for_keys(delta):
				"done":
					_stop_work()
					g.sound.play("keys", -8.0)
					g.effects.twinkle(p.pos2, g._ground_at(p.pos2) + 0.8)
					g.hud.toast("Le trousseau est à toi. Il n'a rien senti.", 2.8)
				"felt":
					_stop_work()
		"read":
			if _work_t > D.READ:
				_stop_work()
				code = true
				g.hud.toast("Le carnet : « Cave : l'année de mon premier million. » Les quatre chiffres sont soulignés.", 4.5)
				g.sound.play("buy", -10.0)
		"fill":
			if _work_t > D.FILL:
				var i := _work_i
				_stop_work()
				cash[i] = true
				var sum := p.add_loot("cash", rng.randi_range(D.CASH[0], D.CASH[1]))
				got += sum
				g.sound.play("bag_drop", -10.0)
				g.hud.toast("Des billets entre les bouteilles : +%d € dans le sac" % sum, 2.6)
		"pick", "code":
			var fresh := _work_t > delta * 1.5
			for e: String in hand.step(delta, Controls.move().x if g._debug_push == Vector2.ZERO else g._debug_push.x, fresh and Controls.just("action"), Input.is_action_pressed("action")):
				match e:
					"tick":
						g.sound.play("phone_click", -18.0)
					"click":
						g.sound.play("key_beep" if _work == "code" else "gear_shift", -10.0)
						g.hud.hands.blink(true)
						Controls.rumble(0.5, 0.1, 0.1)
					"slip":
						g.sound.play("port_forks", -14.0)
						g.hud.hands.blink(false)
						Controls.rumble(0.2, 0.5, 0.12)
					"done":
						var was := _work
						_stop_work()
						if was == "pick":
							_open_study()
						else:
							_open_gate()
						return


func _open_study() -> void:
	study_open = true
	g.world.set_door("bastide:staff_door", true)
	g.sound.play("door_swing", -8.0)


func _open_gate() -> void:
	gate_open = true
	g.world.set_door("bastide:tech_door", true)
	g.sound.play("vault_open", -12.0)


## Il soulève le globe, prend la prune, et la voilà sous une cloche d'argent.
func _take_the_plum() -> void:
	p.acting = true
	_work_at = p.pos2
	var bell := _bell
	var gem := _gem
	p.model.hands().begin("unbell", Vector3.INF, func() -> void: pass)
	g.sound.play("cloche_ting", -14.0)
	var tw := g.create_tween()
	var up: Vector3 = bell.position
	tw.tween_property(bell, "position", up + Vector3(0, 0.55, 0.1), 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bell, "position", up + Vector3(0.62, -1.02, 0.35), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		g.effects.twinkle(p.pos2 + Vector2(0, -0.6), g._ground_at(p.pos2) + 1.4)
		if is_instance_valid(gem):
			var t2 := g.create_tween()
			t2.tween_property(gem, "global_position", here(p.pos2, 1.0), 0.28))
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void:
		p.acting = false
		if over or gala == null:
			return
		drop(gem)
		_gem = null
		plum = true
		gala.loaded = true
		_cloche = piece("gm_cloche_0", {}, true)
		lift(_cloche)
		g.sound.play("cloche_ting", -6.0)
		g.hud.toast("Onze kilos de prune en or, sous cloche. Marche. Souris.", 3.4))


func _stow(v: Vehicle) -> void:
	p.model.hands().begin("load", Vector3(v.pos2.x, g._ground_at(v.pos2) + 0.6, v.pos2.y), func() -> void:
		if over or _cloche == null:
			return
		var c := _cloche
		_free_arms()
		_cloche = null
		drop(c)
		stowed = v
		v.kind = "extra" if v.kind == "" else v.kind
		g.sound.play("bag_drop", -6.0)
		g.hud.toast("Calée sur la banquette. Rentre voir Séraphin, et sans la casser.", 3.2)
		if v.model:
			v.model.pop_boot())


## Arrivé chez Séraphin : la cloche ressort de la voiture, dans ses bras.
func _unstow() -> void:
	var v := stowed
	p.model.hands().begin("unload", Vector3(v.pos2.x, g._ground_at(v.pos2) + 0.6, v.pos2.y), func() -> void:
		if over or _cloche:
			return
		_cloche = piece("gm_cloche_0", {}, true)
		lift(_cloche)
		stowed = null
		g.sound.play("cloche_ting", -10.0)
		go("hand"))
	if v.model:
		v.model.pop_boot()


## De ses bras à ceux de Séraphin, qui soulève la cloche d'un doigt pour voir.
func _give() -> void:
	var c := _cloche
	_cloche = null
	go("given")
	p.facing = (host.pos2 - p.pos2).angle()
	host.turn_to = p.pos2
	_free_arms()
	p.model.hands().begin("give", hands_of(host))
	host.model.hands().begin("receive")
	host.model.vital().feel("happy")
	var tw := g.create_tween()
	tw.tween_property(c, "global_position", here(host.pos2.lerp(p.pos2, 0.3), 0.95), 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		g.sound.play("cloche_ting", -5.0)
		g.effects.twinkle(host.pos2 if host else p.pos2, g._ground_at(p.pos2) + 1.3))
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void:
		drop(c)
		win())


# ————————————————————————— Le bouton —————————————————————————

func _choice() -> Dictionary:
	if not p.alive or p.stun_time > 0.0 or p.acting or _work != "" or p.carrying != "":
		return {}
	if p.vehicle:
		return {}
	match chapter:
		0:
			if not outfit and g._interior and g._interior.def.id == "laverie" and p.pos2.distance_to(_rail()) < 1.8:
				var keeper: Npc = g.npcs.keeper_of(_shop())
				var away: bool = keeper == null or absf(angle_difference(keeper.facing, (p.pos2 - keeper.pos2).angle())) > 1.2
				if away:
					return {"what": "housse", "short": "Décrocher", "text": "Décrocher la tenue en douce"}
				return {"what": "pay", "short": "Payer", "text": "Payer le pressing : %d €" % D.LAUNDRY_PRICE}
			for i in 2:
				if not looked[i] and p.pos2.distance_to(Vector2(D.LOOKOUTS[i][0], D.LOOKOUTS[i][1])) < 4.0:
					return {"what": "look", "i": i, "short": "Observer", "text": "Observer la bastide aux jumelles"}
		1, 2:
			if gala and gala.inside() and gala.mood == "party":
				return _inside_choice()
			if chapter == 2 and stowed:
				if p.pos2.distance_to(stowed.pos2) < stowed.spec.length / 2.0 + 1.5 and stowed.pos2.distance_to(at) < 34.0 and g.police.stars == 0:
					return {"what": "unstow", "short": "Sortir", "text": "Sortir la cloche de la voiture"}
				return {}
			if chapter == 2 and plum:
				if gala and gala.inside():
					return {}
				var v := _car()
				if _cloche and v and v.pos2.distance_to(p.pos2) < v.spec.length / 2.0 + 1.5:
					return {"what": "stow", "v": v, "short": "Charger", "text": "Poser la cloche dans la voiture"}
	return {}


func _inside_choice() -> Dictionary:
	var s := gala.s
	if gala.glasses < 0 and not plum and p.pos2.distance_to(gala.at(s.pass)) < 1.7:
		return {"what": "tray", "short": "Plateau", "text": "Prendre un plateau"}
	if chapter == 1:
		var c := _curious()
		if c != "" and (c != "keys" or gala.glasses <= 0 or gala.asking().is_empty()):
			return {"what": "curious", "of": c, "short": "Observer", "text": {"keys": "Observer le trousseau à sa ceinture", "study": "Observer la porte du bureau", "gate": "Observer la grille de la cave"}[c]}
	if chapter == 2 and gala.behind_host() and not plum:
		return {"what": "keys", "short": "Trousseau", "text": "Décrocher le trousseau, tout doucement"}
	if gala.glasses > 0:
		var d := gala.asking()
		if not d.is_empty():
			return {"what": "serve", "d": d, "short": "Servir", "text": "Servir une coupe"}
	if chapter == 1 or plum:
		return {}
	if not study_open and p.pos2.distance_to(gala.at(s.study_door)) < 1.3:
		if not gala.keys:
			return {"what": "unlock", "short": "Ouvrir", "text": "Ouvrir avec le trousseau"}
		if "picks" in p.tools:
			return {"what": "pick", "short": "Crocheter", "text": "Crocheter la serrure du bureau"}
		return {"what": "shut", "short": "Fermé", "text": "Fermé à clé (le patron a le trousseau)"}
	if study_open and not code and p.pos2.distance_to(gala.at(s.desk)) < 1.5:
		return {"what": "read", "short": "Lire", "text": "Lire le carnet du bureau"}
	if not gate_open and p.pos2.distance_to(gala.at(s.cellar_door)) < 1.5:
		return {"what": "code", "short": "Code", "text": "Taper le code de la cave" if code else "Essayer le code de la cave (au hasard)"}
	if gate_open:
		if p.pos2.distance_to(gala.at(s.plinth)) < 1.5:
			return {"what": "plum", "short": "Prendre", "text": "Prendre la Mirabelle d'or"}
		for i in 2:
			if not cash[i] and p.pos2.distance_to(gala.at(s.cash[i])) < 1.4:
				return {"what": "fill", "i": i, "short": "Fouiller", "text": "Fouiller les caisses de vin"}
	return {}


func context() -> Array:
	var c := _choice()
	return [] if c.is_empty() else [c.short, c.text]


func action() -> void:
	var c := _choice()
	if c.is_empty():
		return
	match String(c.what):
		"housse":
			_begin("housse", "pilfer")
		"pay":
			if p.pay(D.LAUNDRY_PRICE, false):
				p.model.hands().begin("pay")
				g.sound.play("buy")
				_got_suit(false)
			else:
				g.hud.toast("Il te faut %d €." % D.LAUNDRY_PRICE, 2.0)
		"look":
			_look = int(c.i)
			_held = 0.0
			pose = "binoculars"
		"tray":
			p.model.hands().begin("grab", here(gala.at(gala.s.pass) + Vector2(0, 0.7), 0.95), func() -> void:
				if gala:
					gala.set_tray(D.GLASSES)
					g.sound.play("clink", -10.0))
		"serve":
			gala.serve(c.d)
		"curious":
			var q := gala.host.pos2 if c.of == "keys" else p.pos2 + Vector2(0, -2)
			p.facing = (q - p.pos2).angle()
			p.model.hands().begin("peek")
			seen[c.of] = true
			g.hud.toast({"keys": "Un gros trousseau, à la ceinture, dans le dos. Il se retourne souvent.", "study": "Le bureau est au fond, à gauche. Fermé à clé. Un vigile passe et repasse.",
				"gate": "La cave est derrière une grille à code, tout près des cuisines."}[c.of], 4.2)
			g.sound.play("buy", -14.0)
		"keys":
			_begin("keys", "pilfer")
		"unlock":
			p.model.hands().begin("grab", here(gala.at(gala.s.study_door) + Vector2(0, -0.6), 1.0), _open_study)
			g.sound.play("gear_shift", -10.0)
		"pick":
			_begin("pick", "pick", HeistTouch.pick(3, 0.2))
		"shut":
			g.sound.play("port_forks", -16.0)
		"read":
			p.facing = -PI / 2.0
			_begin("read", "type")
		"code":
			var t := HeistTouch.code(code)
			if code:
				t.step_at = 2
				t.progress = 0.5
				t._free_key(1)
			_begin("code", "tap", t)
			pose_at = here(gala.at(gala.s.pad), 1.15)
		"plum":
			p.facing = -PI / 2.0
			gala.set_tray(-1)
			_take_the_plum()
		"fill":
			_work_i = int(c.i)
			_begin("fill", "fill")
		"stow":
			_stow(c.v)
		"unstow":
			_unstow()


func strike(from: Vector2, _facing: float) -> void:
	if gala and gala.inside() and gala.mood == "party":
		gala.raise(from)


func status() -> String:
	match chapter:
		0:
			var left := []
			if not outfit:
				left.append("la tenue de serveur, à la laverie Bulle-de-Savon")
			var spots := looked.count(false)
			if spots > 0:
				left.append("observer la bastide (%d)" % spots)
			return "Préparer : " + " · ".join(left) if not left.is_empty() else "Tout est prêt : va voir Séraphin."
		1:
			if phase == "tell":
				return "Raconte à Séraphin ce que tu as vu."
			if gala == null or not gala.inside():
				return "Présente-toi à la porte de service, sur l'aile de la bastide."
			if _alarm:
				return "Repéré ! Sors par les cuisines."
			var eyes := seen.values().count(false)
			if gala.served >= D.SERVE[0] and eyes == 0:
				return "Service fini : ressors par les cuisines."
			var out := "Coupes servies : %d/%d" % [mini(gala.served, D.SERVE[0]), D.SERVE[0]]
			if gala.glasses < 0 and gala.served < D.SERVE[0]:
				out += " · prends un plateau en cuisine"
			if eyes > 0:
				out += " · à repérer : %s" % ", ".join(seen.keys().filter(func(k: String) -> bool: return not seen[k]).map(func(k: String) -> String: return {"keys": "le trousseau", "study": "le bureau", "gate": "la cave"}[k]))
			return out
	if phase in ["hand", "given"]:
		return "Donne la cloche à Séraphin."
	if stowed and stowed.pos2.distance_to(at) < 34.0 and p.vehicle == null and g.police.stars == 0:
		return "Sors la cloche de la voiture."
	if stowed:
		return "Rapporte la Mirabelle d'or à Séraphin." if g.police.stars == 0 else "Sème la police, puis rejoins Séraphin."
	if gala == null or not gala.inside():
		return "La cloche dans une voiture, vite." if plum else "Laisse une voiture près de l'aile et entre par la porte de service."
	if _alarm:
		return "L'alarme sonne : dehors, avec la prune !" if plum else "L'alarme sonne : sauve-toi !"
	if plum:
		return "Ressors par les cuisines, la cloche à la main. En marchant."
	if gala.keys and not study_open:
		return "Décroche le trousseau du patron, dans son dos."
	if not study_open:
		return "Le bureau, au bout du couloir. Attends que le vigile passe."
	if not code:
		return "Le code de la cave est dans son carnet, sur le bureau."
	if not gate_open:
		return "La cave, à l'autre bout du couloir : tape le code."
	return "La Mirabelle d'or est là, sous son globe."


# ————————————————————————— La remise —————————————————————————

func draw(delta: float) -> void:
	if gala:
		gala.draw(delta)
	for k: String in _doors:
		var hinge: Vector2 = _doors[k].get_meta("hinge")
		var width: float = g.world.door_box("bastide:" + k).size.x
		_doors[k].global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(100.0) * smoothstep(0.0, 1.0, _swing[k])).scaled(Vector3(width, 1, 1)), here(hinge, 0.0))
	super.draw(delta)
