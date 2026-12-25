class_name ConvoyUnit
extends RescueUnit
## Le fourgon blindé (étape 41, lot D) : il arrive devant une banque, un convoyeur va chercher la recette pendant que l'autre
## garde les portes, puis ils repartent vers la suivante. On peut arracher un sac au convoyeur, ou arrêter le fourgon en
## route (pneus, chocs, rue barrée) et ouvrir ses portes. Attaqués, les deux tirent. Réglages : data/coups.gd ;
## l'ouverture des portes et les sacs sont dans ConvoySide.

const COUPS := preload("res://data/coups.gd")
const CONVOY := COUPS.CONVOY

## La banque où il va : {id, door (la porte, dans la rue), entry (le fond du porche)}, et la suivante.
var bank := {}
var next := {}
var alert := false
## Ce qui les a mis en alerte (pour les essais).
var cause := ""
## Radio : secondes avant que la police soit prévenue (-1 : personne n'a appelé).
var radio := -1.0
var told := false
## Sacs déjà rapportés à cette banque ; celui que tient le convoyeur ; celui tombé par terre {at, node, value}.
var trips := 0
var in_hand := false
var _step := ""
var _st := 0.0
var _stuck_t := 0.0
var _armed_t := 0.0
var _shot_t := 0.0
var _health := 0.0
var _out_there := false


## À la porte de la banque, il s'arrête le long du trottoir, les portes arrière un peu avant l'entrée.
func send_to(b: Dictionary, after: Dictionary) -> bool:
	bank = b
	next = after
	if not send("convoy", b.door):
		return false
	_health = v.health
	v.set_meta("bags", int(CONVOY.bags))
	return true


func guard() -> Npc:
	return crew[0].npc if crew.size() > 0 and is_instance_valid(crew[0].npc) else null


func courier() -> Npc:
	return crew[1].npc if crew.size() > 1 and is_instance_valid(crew[1].npc) else null


func run(delta: float) -> void:
	if not is_instance_valid(v):
		over = true
		return
	if v == p.vehicle:
		# Il file avec le fourgon : ceux qui sont à pied tirent.
		provoke("")
		_radio(delta)
		for c in crew:
			_fight(c, delta)
		if v.pos2.distance_to(target) > 60.0 or crew.all(func(c: Dictionary) -> bool: return not _able(c.npc)):
			gave_up = "volé"
			over = true
		return
	_watch(delta)
	_radio(delta)
	if phase == "siege":
		t += delta
		pt += delta
		_siege(delta)
		return
	super(delta)


# ————————————————————————— Attaqués —————————————————————————

## Ce qui les met en alerte sans un coup de feu : un choc du joueur, un convoyeur frappé, une arme sous leur nez.
func _watch(delta: float) -> void:
	if v.health < _health:
		if _shot_t > 0.0 or p.vehicle != null and p.vehicle.pos2.distance_to(v.pos2) < 9.0:
			if v.health < _health - 5.0:
				provoke("stuck")
		else:
			# Un conducteur distrait l'a accroché : ce n'est pas une attaque.
			v.health = _health
	_health = v.health
	_shot_t = maxf(0.0, _shot_t - delta)
	for c in crew:
		if is_instance_valid(c.npc) and (c.npc as Npc).provoked:
			provoke("halt")
	if alert:
		return
	var close := false
	if p.vehicle == null and p.alive and p.weapon != "fists" and phase in ["out", "work", "back"]:
		for c in crew:
			if calm(c.npc) and (c.npc as Npc).pos2.distance_to(p.pos2) < 7.0 and g.world.clear_sight((c.npc as Npc).pos2, p.pos2):
				close = true
				face(c.npc, p.pos2, delta, 6.0)
	_armed_t = _armed_t + delta if close else maxf(0.0, _armed_t - delta)
	if _armed_t > 1.3:
		provoke("halt")


## Le joueur vient de lui tirer dessus.
func shot_at() -> void:
	_shot_t = 0.4
	provoke("halt")


func provoke(key: String) -> void:
	if alert:
		return
	alert = true
	cause = key
	radio = 4.0
	var who := guard()
	if key != "" and who:
		say(who, _say(key), 2.4, false)
	g.npcs.alarm(v.pos2, 22.0, NpcManager.LINES.gunfire, "shot")
	if phase in ["drive", "leave"]:
		# Au volant : il fonce, il ne s'arrête plus.
		pilot.cruise = 15.5
		pilot.nerve = 8.0
		pilot.bold = true
		g.hud.toast("Le fourgon accélère ! Crève ses pneus ou bloque-lui la route.", 3.0)
	elif phase in ["out", "work", "back", "stop"]:
		go("siege")


func _say(key: String) -> String:
	var l: Array = COUPS.CONVOY_SAY[key]
	return l[rng.randi() % l.size()]


## La radio du bord : la police est prévenue si quelqu'un peut encore appeler.
func _radio(delta: float) -> void:
	if radio < 0.0 or told:
		return
	radio -= delta
	if radio < 0.0:
		if phase in ["drive", "leave"] or crew.any(func(c: Dictionary) -> bool: return _able(c.npc)):
			told = true
			g.police.alarm(String(CONVOY.crime), v.pos2, not g.police.masked)
			g.hud.toast("Les convoyeurs ont prévenu la police par radio.", 2.6)
			g.city_audio.play_at("alarm_bell", v.pos2, -8.0, p.pos2, 60.0)
		else:
			radio = -1.0


## Encore debout et décidé.
func _able(n: Variant) -> bool:
	return n != null and is_instance_valid(n) and (n as Npc).alive and not (n as Npc).has_meta("beaten") and not (n as Npc).state in [Npc.State.KNOCKED, Npc.State.FLEE, Npc.State.DEAD]


## Le fourgon est arrêté pour de bon : ils sortent et défendent leurs portes.
func _siege(delta: float) -> void:
	if crew.is_empty() and not _out_there:
		v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
		if absf(v.speed) < 0.4 or pt > 2.5:
			_out_there = true
			super._climb_down()
			phase = "siege"
			pt = 0.0
			say(crew[0].npc, _say("stuck"), 2.2, false)
		return
	v.ai_controls = {}
	var left := 0
	for c in crew:
		var m: Passenger = c.move
		if not m.done():
			m.step(delta)
			left += 1
			continue
		if _fight(c, delta):
			left += 1
	if left == 0 and pt > 1.0:
		gave_up = "pris"
		over = true
	elif p.pos2.distance_to(v.pos2) > 75.0 and pt > 8.0:
		gave_up = "semé"
		over = true


## Vrai tant qu'il se bat. Assommé une fois, il ne se relève que bien plus tard, et s'en va.
func _fight(c: Dictionary, _delta: float) -> bool:
	if c.npc == null or not is_instance_valid(c.npc):
		return false
	var n: Npc = c.npc
	if not n.alive:
		return false
	if n.state == Npc.State.KNOCKED:
		if not n.has_meta("beaten"):
			n.set_meta("beaten", true)
			n.timer = 34.0
			_drop_bag()
		return false
	if n.has_meta("beaten"):
		return false
	if n.state == Npc.State.FLEE and n.health < RULES_HEALTH:
		n.set_meta("beaten", true)
		return false
	n.model.hands().work = ""
	if n == courier():
		_drop_bag()
	n.brave = true
	n.provoked = true
	n.set_meta("arm", "pistol")
	if n.state != Npc.State.FIGHT and p.pos2.distance_to(n.pos2) < 30.0:
		n.state = Npc.State.FIGHT
		n.say(_say("halt"), 1.6, true)
	n.timer = 20.0
	return true


const RULES_HEALTH := 35.0


# ————————————————————————— Sur la route —————————————————————————

func _drive(delta: float) -> void:
	if _stopped(delta):
		return
	super(delta)
	if over and v.pos2.distance_to(p.pos2) < 60.0 and alert:
		over = false
		go("siege")


func _leave(delta: float) -> void:
	if _stopped(delta):
		return
	v.ai_controls = pilot.think(delta, v, _others())
	_slow = _slow + delta if absf(v.speed) < 0.6 else 0.0
	var far := v.pos2.distance_to(p.pos2)
	if not ViewFrame.shows(v.pos2) and (far > 95.0 or _slow > 10.0 and far > 40.0):
		over = true
	elif pilot.arrived:
		if alert or next.is_empty() or far > 95.0:
			super._set_off()
		else:
			# Suivi jusqu'à la banque d'après : il y fait son travail.
			bank = next
			next = {}
			target = bank.door
			trips = 0
			_step = ""
			go("stop")


## Trop abîmé, deux pneus à plat, ou coincé alors qu'on l'attaque : il ne roulera plus.
func _stopped(delta: float) -> bool:
	var flats := v.flat.count(true)
	_stuck_t = _stuck_t + delta if absf(v.speed) < 0.7 and pt > 3.0 else maxf(0.0, _stuck_t - delta * 2.0)
	if v.health > Vehicle.MAX_HEALTH - float(CONVOY.broken) and flats < int(CONVOY.flats) and not (alert and _stuck_t > float(CONVOY.stuck)) and not v.overturned:
		return false
	alert = true
	if radio < 0.0:
		radio = 4.0
	go("siege")
	return true


## Vers la banque suivante (et pas n'importe où, comme les secours).
func _set_off() -> void:
	if next.is_empty() or alert:
		super()
		return
	var path: Array = [v.pos2]
	path.append_array(g.police.roads.route(v.pos2 + v.forward * 8.0, next.door))
	pilot = RoutePilot.new()
	pilot.set_path(path)
	pilot.cruise = 9.5
	pilot.aside = 1.3
	_slow = 0.0
	go("leave")


# ————————————————————————— Devant la banque —————————————————————————

func _back(off := 0.9) -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + off)


func arrived() -> void:
	_go_step("walk")


func _go_step(s: String) -> void:
	_step = s
	_st = 0.0


func _fine(delta: float) -> bool:
	if alert:
		return false
	return super(delta)


func work(delta: float) -> void:
	_st += delta
	var a := guard()
	var b := courier()
	if a == null or b == null:
		return
	# Le conducteur garde les portes arrière : jambes écartées, il surveille la rue.
	if step(a, _back(1.1) + v.forward.orthogonal() * 0.7, 2.2, delta, 0.4):
		var look_at := a.pos2 - v.forward * 4.0 + v.forward.orthogonal() * sin(t * 0.55) * 7.0
		if p.pos2.distance_to(a.pos2) < 6.0:
			look_at = p.pos2
			if p.pos2.distance_to(a.pos2) < 2.2 and p.vehicle == null and fmod(t, 6.0) < delta:
				say(a, "Circulez, s'il vous plaît.", 2.2)
		face(a, look_at, delta, 3.0)
	match _step:
		"walk":
			if travel(b, bank.door, 2.3, delta, 0.7) or _st > 25.0:
				_go_step("in")
		"in":
			# Il s'enfonce dans le porche : dans l'ombre, on ne le voit plus.
			var gone := step(b, bank.entry, 1.8, delta, 0.35)
			b.model.set_alpha(clampf(((bank.entry as Vector2).distance_to(b.pos2) - 0.3) / 0.8, 0.0, 1.0))
			if gone or _st > 4.0:
				b.model.set_alpha(0.0)
				_go_step("inside")
		"inside":
			still(b, delta)
			if _st > 5.5:
				in_hand = true
				StreetScene.hold_in(b.model, "cp_money_bag_0")
				_go_step("out")
		"out":
			var there := step(b, (bank.door as Vector2) + Vector2(0, 0.6), 1.8, delta, 0.5)
			b.model.set_alpha(clampf(((bank.entry as Vector2).distance_to(b.pos2) - 0.3) / 0.8, 0.0, 1.0))
			if there or _st > 4.0:
				b.model.set_alpha(1.0)
				_go_step("carry")
		"carry":
			if travel(b, _back(), 2.0, delta, 0.6) or _st > 25.0:
				_go_step("stow")
				v.model.pop_boot()
				g.city_audio.play_at("car_door_open", v.pos2, -9.0, p.pos2, 30.0)
		"stow":
			still(b, delta)
			face(b, v.pos2, delta, 9.0)
			v.model.pop_boot()
			if _st > 0.6 and in_hand and b.model.hands().what == "":
				act(b, "unload", here(_back(-0.3), 0.9), func() -> void:
					in_hand = false
					StreetScene.hold_in(b.model, "")
					v.set_meta("bags", mini(7, int(v.get_meta("bags", 0)) + 1))
					g.city_audio.play_at("bag_drop", v.pos2, -8.0, p.pos2, 26.0))
			if _st > 2.2:
				trips += 1
				if trips >= 2:
					say(a, _say("clear"), 2.2)
					done()
				else:
					_go_step("walk")


## Le sac tombe de ses mains : il est à qui le ramasse.
func _drop_bag() -> void:
	if not in_hand:
		return
	in_hand = false
	var b := courier()
	if b == null:
		return
	b.model.set_alpha(1.0)
	StreetScene.hold_in(b.model, "")
	g.coups.convoy.drop_bag(b.pos2 + Vector2.from_angle(b.facing) * 0.5)


## Attaqué, il ne disparaît pas : ses sacs restent dedans.
func clean() -> void:
	_drop_bag()
	if is_instance_valid(v) and alert:
		for n in people.duplicate():
			if is_instance_valid(n) and n.alive:
				n.collision_layer = Npc.LAYER
				n.collision_mask = 1 | Vehicle.LAYER
				release(n)
		v.kind = "extra"
		v.ai_controls = {}
		if phase != "drive" and phase != "leave":
			v.driver = {}
			v.passenger = {}
		return
	super()
