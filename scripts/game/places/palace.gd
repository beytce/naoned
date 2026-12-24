class_name Palace
extends GrandPlace
## LE GRAND HÔTEL DES GUIMAUVES ET SON CASINO (étape 41, lot E) : le concierge et ses clés, le bagagiste et son chariot, le
## barman, le pianiste ; dans la salle de jeu, les habitués des machines, les croupiers, les badauds, deux vigiles. Le joueur
## s'assoit à une machine, mise à la roulette ou au vingt-et-un (TablePlay), prend une chambre pour la nuit, ou braque la
## caisse (Robbery, comme une boutique). Tarifs et phrases : data/casino.gd ; plan : data/grand.gd.

const CASINO := preload("res://data/casino.gd")

var slots: Array[CasinoRigs.Slot] = []
var wheels: Array[CasinoRigs.Wheel] = []
var felts: Array[CasinoRigs.Felt] = []
var play: TablePlay
## Mise et pari gardés d'une fois sur l'autre ; gain net du jour.
var last_bet := {}
var last_pick := {}
var net := 0
## La chambre est payée jusqu'au prochain midi.
var room := false
var concierge: Npc
var porter: Npc
var barman: Npc
var pianist: Npc
var guards: Array[Npc] = []
var _hour := -1.0
var _porter_leg := 0
var _porter_stay := 2.0
var _trolley: Node3D
var _door: Node3D
var _door_open := 0.0
var _chat := 3.0
var _chips: Array[Node3D] = []
var _warned := 0.0
var _spin_wait := [4.0, 9.0]
var _deal_wait := [3.0, 7.0]


func _init(places: Object) -> void:
	super(places, "grand_hotel")


# ————————————————————————— Tout le monde en place —————————————————————————

func populate() -> void:
	for q: Array in s.slots:
		slots.append(CasinoRigs.Slot.new(self, spot(q)))
	for q: Array in s.roulettes:
		wheels.append(CasinoRigs.Wheel.new(self, spot(q)))
	for q: Array in s.cards:
		felts.append(CasinoRigs.Felt.new(self, spot(q)))
	var late: bool = g.clock.hour >= 18.0 or g.clock.hour < 4.0
	concierge = one(spot(s.concierge), CASINO.CONCIERGE, CASINO.CONCIERGE_NAME, PI / 2.0, CASINO.SAY.hello)
	concierge.set_meta("stays", true)
	porter = one(spot(s.porter), CASINO.PORTER, "Le bagagiste", 0.0, CASINO.SAY.hello)
	_trolley = piece("gh_trolley_0")
	barman = one(spot(s.bar_man), _dressed("m", CASINO.CROUPIER), "Le barman", PI / 2.0, CASINO.SAY.barman)
	barman.set_meta("stays", true)
	pianist = one(spot(s.pianist), _dressed("m", {"outfit": "suit", "coat": "#2a2c38", "pants": "#2a2c38", "shirt": "#2a2c38"}, "old"), "Le pianiste", -PI / 2.0)
	for k in 2:
		var w := _dressed("f" if k == 0 else "m", CASINO.CROUPIER)
		wheels[k].man = one(spot(s.roulette_men[k]), w, "La croupière" if k == 0 else "Le croupier", PI / 2.0, CASINO.SAY.croupier)
		var d := _dressed("m" if k == 0 else "f", CASINO.CROUPIER)
		felts[k].man = one(spot(s.card_men[k]), d, "Le croupier" if k == 0 else "La croupière", PI / 2.0, CASINO.SAY.croupier)
	var i := 0
	for k: int in s.players:
		i += 1
		if not late and i > 3:
			break
		var fem := i % 2 == 0
		var n := one(slots[k].c + Vector2(0, 0.86), _evening(look("f" if fem else "m", "old" if i % 3 == 0 else ""), fem), "Une habituée" if fem else "Un habitué", -PI / 2.0, CASINO.SAY.chat)
		slots[k].who = n
		n.set_meta("next", rng.randf_range(0.5, 4.0))
	for q: Array in (s.roulette_fans + s.card_fans if late else [s.roulette_fans[0], s.card_fans[1]]):
		i += 1
		var fem := i % 2 == 0
		var c := spot(q)
		var n := one(c, _evening(look("f" if fem else "m"), fem), "Une joueuse" if fem else "Un joueur", -PI / 2.0, CASINO.SAY.chat)
		var best: Vector2 = wheels[0].c
		for x: Object in wheels + felts:
			if c.distance_to(x.c) < c.distance_to(best):
				best = x.c
		n.set_meta("way", (best - c).angle())
		n.set_meta("fan", true)
	i = 0
	for q: Array in s.drinkers:
		i += 1
		var n := one(spot(q), _evening(look("f" if i % 2 else "m"), i % 2 == 1), "Une cliente" if i % 2 else "Un client", -PI / 2.0 + (0.5 if i == 2 else -0.35), CASINO.SAY.chat)
		n.set_meta("sips", true)
	for q: Array in s.lounge + s.hall:
		i += 1
		if not late and i % 2 == 0:
			continue
		var n := one(spot([q[0], q[1]]), _evening(look("f" if i % 2 else "m"), i % 2 == 1), "Une cliente" if i % 2 else "Un client", deg_to_rad(q[2]), CASINO.SAY.chat)
		n.set_meta("chair", true)
	for k in 2:
		var r := RandomNumberGenerator.new()
		r.seed = 171 + k
		var n := one(spot(s.guard_a if k == 0 else s.guard_b), LOOKS.member(r, LOOKS.VIGILES), "Un vigile", PI / 2.0)
		n.set_meta("guard", true)
		n.set_meta("arm", "taser")
		guards.append(n)
	_door = piece("hl_door_0", {"paint": Color("#4f97a0")})
	g.world.set_door("grand_hotel:tech_door", room)
	_door_open = 1.0 if room else 0.0
	loop("party_murmur", -19.0)
	loop("radio_mirabelle", -19.0, "Musique")


func _dressed(sex: String, over: Dictionary, age := "") -> Dictionary:
	var l := bare(look(sex, age))
	l.merge(over, true)
	return l


## Tenue du soir : tissus sombres ou précieux, tête nue.
func _evening(l: Dictionary, fem: bool) -> Dictionary:
	bare(l)
	if fem:
		var c: String = pick(["#7a2f4a", "#2f4a7a", "#c79a45", "#2f6b5b", "#8a4f9a", "#c4574a", "#e8dcc4"])
		l.merge({"outfit": "dress", "shirt": c, "pants": c, "footwear": "flat", "shoes": "#2c2430"}, true)
	else:
		var c: String = pick(["#2a2c38", "#3a2f3a", "#26364a", "#5a4a3a", "#e6dcc8"])
		l.merge({"outfit": "suit", "coat": c, "pants": c, "shirt": c, "tie": pick(["#7a2f4a", "#c79a45", "#2f4a7a"]), "footwear": "dress", "shoes": "#1c1a20"}, true)
	return l


func cleared() -> void:
	if play:
		play.leave()
		play = null
	slots.clear()
	wheels.clear()
	felts.clear()
	guards.clear()
	_chips.clear()
	concierge = null
	porter = null
	barman = null
	pianist = null


func reset() -> void:
	super()
	room = false


# ————————————————————————— À chaque tour —————————————————————————

func physics(delta: float) -> void:
	# Midi : la chambre est rendue ; six heures : la maison remet ses comptes à zéro.
	var hour: float = g.clock.hour
	if _hour >= 0.0:
		if _hour < 12.0 and hour >= 12.0 and room and not (live and inside()):
			room = false
		if _hour < 6.0 and hour >= 6.0 or hour < _hour and hour >= 6.0:
			net = 0
	_hour = hour
	if not live:
		return
	if not inside():
		if not g.halls.busy() and p.pos2.distance_to(h.landing) > 60.0:
			leave()
		return
	if play:
		play.update(delta)
		if play and play.over:
			play = null
	_rigs(delta)
	if mood == "panic":
		if not (play == null):
			play.leave(true)
			play = null
		flee(delta)
		return
	_watch(delta)
	_staff(delta)
	_players(delta)


func _rigs(delta: float) -> void:
	for m in slots:
		var n := m.update(delta)
		if n > 0:
			sound_at("card", m.c, -10.0 if m.who == null else -20.0)
			if play and play.rig == m:
				Controls.rumble(0.2, 0.0, 0.06)
	for w in wheels:
		if w.update(delta):
			_ball_down(w)
	for f in felts:
		f.update(delta)


func _staff(delta: float) -> void:
	for n in [concierge, barman]:
		if calm(n):
			hold(n)
			still(n, delta)
			var close: bool = n.pos2.distance_to(p.pos2) < 4.5
			face(n, p.pos2 if close and n == concierge else n.pos2 + Vector2(0, 1), delta, 4.0)
	if calm(barman):
		barman.model.hands().work = "shaker"
	if calm(pianist):
		hold(pianist)
		still(pianist, delta)
		pianist.facing = -PI / 2.0
		pianist.set_meta("seated", true)
		pianist.model.hands().work = "piano"
	for k in 2:
		_wheel_man(k, delta)
		_card_man(k, delta)
	_porter(delta)
	for n in guards:
		if calm(n):
			hold(n)
			still(n, delta)
			if _warned <= 0.0:
				n.facing = rotate_toward(n.facing, PI / 2.0 + 0.7 * sin(t * 0.5 + n.get_instance_id() % 7), 1.5 * delta)


## Le croupier de la roulette lance quand le joueur mise, ou de lui-même.
func _wheel_man(k: int, delta: float) -> void:
	var w := wheels[k]
	var n: Npc = w.man
	if not calm(n):
		return
	hold(n)
	still(n, delta)
	n.facing = rotate_toward(n.facing, PI / 2.0, 5.0 * delta)
	var hands := n.model.hands()
	if w.t < 0.7:
		hands.work = "wheel"
		hands.turn = clampf(w.t / 0.45, 0.0, 1.0)
		return
	hands.work = "croupier"
	if play and play.rig == w or w.spinning():
		return
	_spin_wait[k] = float(_spin_wait[k]) - delta
	if float(_spin_wait[k]) <= 0.0:
		_spin_wait[k] = rng.randf_range(9.0, 15.0)
		launch(w, rng.randi() % 19)


func launch(w: CasinoRigs.Wheel, n: int) -> void:
	w.spin(n)
	sound_at("roulette", w.c, -7.0)
	if calm(w.man) and rng.randf() < 0.6:
		w.man.say(pick(CASINO.SAY.croupier), 2.0, true)


## Les jetons du joueur, posés sur sa case.
func place_bet(w: CasinoRigs.Wheel, level: int, k: int) -> void:
	_clear_bet()
	var spots := [Vector2(0.32, 0.38), Vector2(0.98, 0.38), Vector2(0.24, -0.1), Vector2(0.68, -0.1), Vector2(1.12, -0.1), Vector2(-0.1, -0.1)]
	for j in level + 1:
		var c := piece("cs_chips_0")
		c.position = here(w.c + Vector2(0.88, 0) + (spots[k] as Vector2) + Vector2(0.11 * j - 0.05 * level, 0.03 * j), 0.92)
		c.rotation.y = j * 1.4
		_chips.append(c)


func _clear_bet() -> void:
	for c in _chips:
		drop(c)
	_chips.clear()


## La bille est tombée : les badauds réagissent.
func _ball_down(w: CasinoRigs.Wheel) -> void:
	sound_at("clink", w.c, -14.0)
	for n in people:
		if calm(n) and n.has_meta("fan") and n.pos2.distance_to(w.c) < 3.6 and n.model.hands().quiet():
			n.set_meta("joy", 1.6 if rng.randf() < 0.4 else -1.4)
			n.say(pick(CASINO.SAY.cheer if float(n.get_meta("joy")) > 0.0 else CASINO.SAY.grump), 1.8, true)


func _card_man(k: int, delta: float) -> void:
	var f := felts[k]
	var n: Npc = f.man
	if not calm(n):
		return
	hold(n)
	still(n, delta)
	n.facing = rotate_toward(n.facing, PI / 2.0, 5.0 * delta)
	var hands := n.model.hands()
	if f.busy > 0.0:
		hands.work = "deal"
		hands.turn = 1.0 - f.busy / CASINO.DEAL
	else:
		hands.work = "croupier"
	if play and play.rig == f:
		return
	# Pour les autres joueurs : une carte de temps en temps, puis il ramasse.
	_deal_wait[k] = float(_deal_wait[k]) - delta
	if float(_deal_wait[k]) <= 0.0:
		_deal_wait[k] = rng.randf_range(1.2, 3.4)
		var mine := f.cards.filter(func(c: Dictionary) -> bool: return float(c.gone) < 0.0)
		if mine.size() >= 6:
			f.sweep()
			_deal_wait[k] = 2.5
		else:
			var row := "you" if mine.size() % 2 == 0 else "bank"
			f.deal(row, mine.size() / 2, [1 + rng.randi() % 13, rng.randi() % 4])


func dealing(_f: CasinoRigs.Felt) -> void:
	pass


## Le bagagiste pousse son chariot de la porte à l'ascenseur, attend, revient.
func _porter(delta: float) -> void:
	if not calm(porter):
		return
	hold(porter)
	if _porter_stay > 0.0:
		_porter_stay -= delta
		still(porter, delta)
		porter.model.hands().work = ""
		if porter.pos2.distance_to(p.pos2) < 3.0:
			face(porter, p.pos2, delta, 4.0)
		return
	var way := [s.porter, [19.4, 19.2], [22.6, 14.4]] if _porter_leg % 2 == 0 else [[22.6, 14.4], [19.4, 19.2], s.porter]
	var k: int = porter.get_meta("k", 1)
	porter.model.hands().work = "push"
	if walk(porter, spot(way[k]), 1.7, delta, 0.5):
		if k >= 2:
			porter.set_meta("k", 1)
			_porter_leg += 1
			_porter_stay = rng.randf_range(4.0, 8.0)
			if _porter_leg % 2 == 1:
				sound_at("cloche_ting", porter.pos2, -10.0)
		else:
			porter.set_meta("k", k + 1)


func _players(delta: float) -> void:
	_chat -= delta
	for m in slots:
		var n := m.who
		if not calm(n):
			continue
		hold(n)
		seated(n, delta)
		n.model.hands().work = "lever"
		n.model.hands().turn = m.pull
		if m.spinning():
			continue
		if n.get_meta("won", -1) >= 0:
			var win: int = n.get_meta("won")
			n.set_meta("won", -1)
			if win > 1:
				n.model.hands().begin("fist")
				n.model.vital().feel("happy")
				n.say(pick(CASINO.SAY.cheer), 1.8, true)
				sound_at("slot_win", m.c, -16.0)
			elif rng.randf() < 0.25 and n.seen:
				n.say(pick(CASINO.SAY.grump), 2.0, true)
		n.set_meta("next", float(n.get_meta("next")) - delta)
		if float(n.get_meta("next")) <= 0.0 and n.model.sit >= 1.0:
			n.set_meta("next", rng.randf_range(1.0, 3.5))
			var r := TableGames.spin(rng)
			n.set_meta("won", int(r.times))
			m.pull = 1.0
			m.spin(r.reels, rng.randf_range(0.9, 1.25))
			sound_at("slot_spin", m.c, -20.0)
	for n in people:
		if not calm(n):
			continue
		if n.has_meta("fan"):
			hold(n)
			still(n, delta)
			var joy: float = n.get_meta("joy", 0.0)
			if joy != 0.0:
				n.set_meta("joy", move_toward(joy, 0.0, delta))
			n.model.hands().work = "clap" if joy > 0.0 else ("" if joy < 0.0 else "bet")
			face(n, n.pos2 + Vector2.from_angle(float(n.get_meta("way"))), delta, 4.0)
		elif n.has_meta("sips"):
			hold(n)
			still(n, delta)
			n.model.hands().work = "sip"
			cup(n, true)
			face(n, n.pos2 + Vector2.from_angle(float(n.get_meta("way"))), delta, 4.0)
		elif n.has_meta("chair"):
			hold(n)
			seated(n, delta)
			cup(n, true)
			n.model.hands().work = "sip"
		else:
			continue
		if _chat <= 0.0 and n.seen and rng.randf() < 0.1:
			_chat = rng.randf_range(4.0, 7.0)
			n.say(pick(CASINO.SAY.chat), 3.4, true)


# ————————————————————————— Les vigiles, le braquage —————————————————————————

## Une arme sortie : on le prie de la ranger, puis c'est l'alarme.
func _watch(delta: float) -> void:
	var r: Dictionary = g.robbery.active
	if not r.is_empty() and r.interior.def.id == hall_id and r.alarm:
		scare(p.pos2, CASINO.SAY.panic)
		return
	if p.weapon == "fists" or not p.alive or p.model.swing > 0.0 and p.weapon == "fists":
		_warned = maxf(0.0, _warned - delta)
		return
	var near_guard: Npc = null
	for n in guards:
		if calm(n) and n.pos2.distance_to(p.pos2) < 13.0 and g.world.clear_sight(n.pos2, p.pos2):
			near_guard = n
	if near_guard == null or not r.is_empty():
		return
	if _warned <= 0.0:
		near_guard.say(CASINO.SAY.weapon, 3.0, true)
		near_guard.model.hands().begin("halt")
	_warned += delta
	face(near_guard, p.pos2, delta)
	if _warned > 4.0:
		scare(p.pos2, CASINO.SAY.panic)


func alarmed(from: Vector2) -> void:
	_warned = 0.0
	g.sound.play("wake_up", -3.0)
	for n in guards:
		if calm(n):
			n.say(pick(CASINO.SAY.halt), 2.4, true)
		sic(n, from)
	for n in people:
		n.model.hands().turn = 0.0


# ————————————————————————— Le joueur —————————————————————————

func playing() -> bool:
	return play != null


## La table à portée : [kind, rig, place assise, cap], ou [].
func table_near() -> Array:
	if not live or mood == "panic":
		return []
	for m in slots:
		var seat := m.c + Vector2(0, 0.86)
		if not calm(m.who) and p.pos2.distance_to(seat) < 0.95:
			# De trois quarts : son dos ne cache ni ses mains ni les rouleaux.
			return ["slot", m, seat, -PI / 2.0 + 0.42]
	for k in 2:
		if p.pos2.distance_to(spot(s.roulette_you[k])) < 1.25:
			return ["roulette", wheels[k], spot(s.roulette_you[k]), PI]
		if p.pos2.distance_to(spot(s.card_you[k])) < 1.25:
			return ["cards", felts[k], spot(s.card_you[k]), -PI / 2.0 - 0.75]
	return []


const PLAY := {"slot": ["Jouer", "Jouer aux « Trois Mirabelles »"], "roulette": ["Miser", "Miser à la roulette"], "cards": ["Jouer", "Jouer au vingt-et-un"]}

func context() -> Array:
	if not live or playing() or mood == "panic" or not free_hands():
		return []
	var tb := table_near()
	if not tb.is_empty() and p.weapon == "fists":
		return PLAY[tb[0]]
	if calm(concierge) and p.pos2.distance_to(spot(s.desk)) < 1.6:
		return ["Parler", "Parler à %s" % CASINO.CONCIERGE_NAME]
	if room and p.pos2.distance_to(_bedside()) < 1.7:
		return ["Dormir", "Dormir jusqu'à %d h" % int(fposmod(g.clock.hour + Home.sleep_hours(g.clock.hour), 24.0))]
	return []


func _bedside() -> Vector2:
	return spot([s.bed[2] + 0.4, s.bed[3] - 0.7])


func action() -> void:
	var tb := table_near()
	if not tb.is_empty() and p.weapon == "fists":
		if g.police.stars > 0:
			var man: Npc = tb[1].man if "man" in tb[1] else guards[0]
			if calm(man):
				man.say(CASINO.SAY.wanted, 3.0, true)
			return
		_clear_bet()
		play = TablePlay.new(self, tb[0], tb[1], tb[2], tb[3])
		return
	if calm(concierge) and p.pos2.distance_to(spot(s.desk)) < 1.6:
		_talk()
		return
	if room and p.pos2.distance_to(_bedside()) < 1.7:
		if g.police.stars > 0 and g.police.seen:
			g.hud.toast("Impossible de dormir : la police est sur tes talons.", 2.5)
			return
		g.days.to_bed(g._sleep, Rect2(origin + Vector2(s.bed[0], s.bed[1]), Vector2(s.bed[2] - s.bed[0], s.bed[3] - s.bed[1])))


func _talk() -> void:
	concierge.turn_to = p.pos2
	if g.police.stars > 0:
		concierge.say(CASINO.SAY.wanted, 3.2, true)
		return
	if p.mask_on:
		concierge.say(CASINO.SAY.mask, 2.6, true)
		return
	if room:
		concierge.say(CASINO.SAY.paid, 3.0, true)
		return
	g._say([{"who": "concierge", "text": "%s Une chambre pour la nuit, monsieur ? Cent vingt euros, la mer comprise." % CASINO.SAY.hello[0],
		"choices": [["Prendre la douze (%d €)" % CASINO.ROOM, "room"], ["Je regarde seulement", "no"]]}], func(c: String) -> void:
		if c != "room" or not live:
			return
		if not p.pay(CASINO.ROOM):
			concierge.say(CASINO.SAY.poor, 3.0, true)
			g.sound.play("denied", -10.0)
			return
		p.model.hands().begin("pay")
		concierge.model.hands().begin("give", Vector3.INF, func() -> void: g.sound.play("keys", -8.0))
		concierge.say(CASINO.SAY.key, 4.0, true)
		room = true
		g.world.set_door("grand_hotel:tech_door", true)
		g.hud.toast("Chambre 12 : à toi jusqu'à demain midi. Le lit est au fond, derrière le comptoir.", 4.0))


## Une partie finie : la table s'anime, le croupier commente.
func after_round(q: TablePlay) -> void:
	if q.good > 0:
		p.model.vital().feel("happy")
		var big := q.gain >= q.spent * 5
		if q.kind == "slot":
			g.sound.play("slot_win", -5.0 if big else -11.0)
		else:
			g.sound.play("chips", -5.0, 0.05)
		if big:
			Controls.rumble(0.4, 0.3, 0.5)
			for n in people:
				if calm(n) and n.has_meta("fan") or calm(n) and n.pos2.distance_to(p.pos2) < 4.5 and n.model.sit < 0.5 and not n.has_meta("stays"):
					n.set_meta("joy", 2.4)
	var man: Npc = q.rig.man if "man" in q.rig else null
	if q.kind == "roulette":
		_clear_bet()
	if calm(man) and q.good != 0 and rng.randf() < 0.5:
		man.say(pick(CASINO.SAY.win if q.good > 0 else CASINO.SAY.lose), 1.8, true)


func sights() -> Array:
	return [[h.street, "casino"]] if not h.is_empty() else []


func status() -> String:
	return "Vigile : range ton arme." if live and _warned > 0.0 and mood == "" else ""


# ————————————————————————— À l'écran —————————————————————————

func draw(delta: float) -> void:
	if not live:
		return
	super(delta)
	if _trolley and is_instance_valid(porter):
		var q: Vector2 = porter.glide.pos if "glide" in porter else porter.pos2
		var fwd := Vector2.from_angle(porter.facing)
		_trolley.transform = Transform3D(Basis(Vector3.UP, -porter.facing), here(q + fwd * 1.02))
		_trolley.visible = porter.visible
	if _door:
		_door_open = move_toward(_door_open, 1.0 if room else 0.0, delta * 1.8)
		var r: Rect2 = g.world.door_box("grand_hotel:tech_door")
		_door.transform = Transform3D(Basis(Vector3.UP, 1.75 * smoothstep(0.0, 1.0, _door_open)).scaled_local(Vector3(r.size.x, 1, 1)), here(Vector2(r.position.x, r.get_center().y)))


func trial(what: String) -> void:
	if what == "go":
		if play:
			play.press()
		else:
			action()
		return
	p.pos2 = {"slot": slots_seat(1) + Vector2(0, 0.5), "roulette": spot(s.roulette_you[0]), "cards": spot(s.card_you[0]), "desk": spot(s.desk), "bed": _bedside(),
		"bar": spot([4.6, 17.0]), "cage": spot([32.6, 6.4]), "pool": spot([9.6, 9.4]), "hall": spot([18.0, 20.0])}.get(what, h.landing - Vector2(0, 1.6))
	if what == "bed":
		room = true
	g.halls.settle(h, true)
	enter()


func slots_seat(k: int) -> Vector2:
	return spot(s.slots[k]) + Vector2(0, 0.86)


func to_save() -> Dictionary:
	return {"room": room, "net": net}


func from_save(d: Dictionary) -> void:
	room = d.get("room", false)
	net = int(d.get("net", 0))
	if not h.is_empty():
		g.world.set_door("grand_hotel:tech_door", room)
