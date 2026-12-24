class_name TablePlay
extends RefCounted
## Le joueur est à une table (étape 41, lot E) : miser, jouer, encaisser. Le jeu continue autour. Stick de côté : le pari ou
## le choix ; haut / bas : la mise ; bouton d'action (ou saut, ou frappe) : jouer ; Rond : se lever. Règles : TableGames ;
## ce qui bouge sur la table : CasinoRigs ; ce qu'on lit : scripts/ui/table_panel.gd.

const DATA := preload("res://data/casino.gd")

var place: Palace
var g: Node
var p: Player
## "slot", "roulette", "cards" ; son mobilier (Slot, Wheel, Felt).
var kind := ""
var rig: Object
## "sit" (il s'installe), "bet", "run" (ça tourne), "turn" (vingt-et-un : à toi), "bank", "show" (le résultat), "rise".
var stage := "sit"
var t := 0.0
var bet := 0
var sel := 0
var number := -1
var game21: TableGames.TwentyOne
var message := ""
var good := 0
var gain := 0
var spent := 0
var outcome := {}
var _seat := Vector2.ZERO
var _from := Vector2.ZERO
var _turned := 0.0
var _dirt := 0
var _repeat := 0.0
var _held := Vector2i.ZERO
var _step := 0.0
var over := false


func _init(pl: Palace, what: String, table: Object, seat: Vector2, turned: float) -> void:
	place = pl
	g = pl.g
	p = pl.p
	kind = what
	rig = table
	_seat = seat
	_turned = turned
	_from = p.pos2
	p.acting = true
	p.vel2 = Vector2.ZERO
	if kind == "cards":
		game21 = TableGames.TwentyOne.new(pl.rng)
	bet = clampi(int(pl.last_bet.get(kind, 0)), 0, 2)
	sel = int(pl.last_pick.get(kind, 0))


func stakes() -> Array:
	return DATA.BETS[kind]


func amount() -> int:
	return stakes()[bet]


## Les choix du moment (roulette : les paris ; vingt-et-un : les coups).
func choices() -> Array:
	if kind == "roulette":
		return DATA.ROULETTE.map(func(b: Array) -> String: return b[0])
	if kind == "cards" and stage == "turn":
		return ["Carte", "Je reste", "Doubler"] if game21.you.size() == 2 and p.money + p.dirty >= amount() else ["Carte", "Je reste"]
	return []


func update(delta: float) -> void:
	t += delta
	if not p.alive or p.stun_time > 0.0 or g._busted >= 0.0 or place.mood == "panic":
		leave(true)
		return
	match stage:
		"sit":
			var u := smoothstep(0.0, 1.0, minf(1.0, t / 0.35))
			p.pos2 = _from.lerp(_seat, u)
			p.facing = rotate_toward(p.facing, _turned, 11.0 * delta)
			if kind == "slot":
				p.model.sit = clampf(t / 0.35, 0.0, 1.0)
			if t >= 0.35:
				to_stage("bet")
			_keys(delta)
			return
		"rise":
			var u := smoothstep(0.0, 1.0, minf(1.0, t / 0.25))
			p.pos2 = _seat.lerp(_from, u)
			p.model.sit = 1.0 - minf(1.0, t / 0.2) if kind == "slot" else 0.0
			if t >= 0.25:
				leave()
			return
	p.vel2 = Vector2.ZERO
	p.pos2 = _seat
	p.facing = rotate_toward(p.facing, _turned, 11.0 * delta)
	if kind == "slot":
		p.model.sit = 1.0
	place.pose = "lever" if kind == "slot" else "bet"
	p.model.hands().turn = (rig as CasinoRigs.Slot).pull if kind == "slot" else move_toward(p.model.hands().turn, 0.0, delta * 2.5)
	_keys(delta)
	match kind:
		"slot": _slot()
		"roulette": _roulette()
		"cards": _cards(delta)
	if stage == "show" and t > (1.5 if gain > 0 else 0.9):
		to_stage("bet")


func to_stage(next: String) -> void:
	stage = next
	t = 0.0


# ————————————————————————— Les commandes —————————————————————————

func _keys(delta: float) -> void:
	if Controls.just("roll"):
		if stage in ["bet", "show", "sit"]:
			to_stage("rise")
			place.pose = ""
			p.model.hands().turn = 0.0
			return
		if stage in ["run", "bank"]:
			message = "Attends la fin du coup…"
	var m := Controls.move()
	var dir := Vector2i(int(m.x > 0.55) - int(m.x < -0.55), int(m.y > 0.6) - int(m.y < -0.6))
	_repeat -= delta
	if dir != _held or dir != Vector2i.ZERO and _repeat <= 0.0:
		_repeat = 0.32 if dir != _held else 0.16
		_held = dir
		if dir != Vector2i.ZERO:
			_steer(dir)
	if Controls.just("action") or Controls.just("jump") or Controls.just("attack"):
		press()


func _steer(dir: Vector2i) -> void:
	if dir.y != 0 and stage in ["bet", "show"]:
		var b := clampi(bet - dir.y, 0, 2)
		if b != bet:
			bet = b
			place.last_bet[kind] = bet
			g.sound.play("chips", -14.0, 0.1)
			if kind == "cards":
				(rig as CasinoRigs.Felt).bet(bet)
	var n := choices().size()
	if dir.x != 0 and n > 0 and stage in ["bet", "show", "turn"]:
		sel = posmod(sel + dir.x, n)
		if kind == "roulette":
			place.last_pick[kind] = sel
		g.sound.play("phone_click", -18.0, 0.08)


func press() -> void:
	match stage:
		"sit", "bet", "show":
			if stage == "sit" or _refused():
				return
			_dirt = p.dirty
			p.pay(amount())
			_dirt -= p.dirty
			spent = amount()
			place.net -= spent
			gain = 0
			good = 0
			message = ""
			_start()
		"run":
			# Pressé ? Les rouleaux et la bille abrègent.
			if kind == "slot":
				var s: CasinoRigs.Slot = rig
				if s.t < float(s.stops[0]) - 0.2:
					s.t = float(s.stops[0]) - 0.2
			elif kind == "roulette":
				var w: CasinoRigs.Wheel = rig
				if w.t < w.long * 0.62:
					w.t = w.long * 0.62
		"turn":
			_choose()


func _refused() -> bool:
	if place.net >= DATA.HOUSE_LIMIT:
		message = DATA.SAY.limit
		good = -1
		g.sound.play("denied", -10.0)
		return true
	if p.money + p.dirty < amount():
		message = "Il te manque %d €." % (amount() - p.money - p.dirty)
		good = -1
		g.sound.play("denied", -10.0)
		return true
	return false


func _start() -> void:
	to_stage("run")
	match kind:
		"slot":
			outcome = TableGames.spin(place.rng)
			var s: CasinoRigs.Slot = rig
			s.pull = 1.0
			s.spin(outcome.reels)
			g.sound.play("slot_spin", -7.0, 0.04)
			Controls.rumble(0.15, 0.0, 0.1)
		"roulette":
			number = -1
			outcome = {"n": TableGames.wheel(place.rng), "on": sel}
			p.model.hands().turn = 1.0
			g.sound.play("chips", -7.0, 0.08)
			place.place_bet(rig, bet, sel)
			place.launch(rig, outcome.n)
		"cards":
			var f: CasinoRigs.Felt = rig
			f.sweep()
			f.bet(bet)
			p.model.hands().turn = 1.0
			g.sound.play("chips", -7.0, 0.08)
			game21.start()
			sel = 0
			_step = 0.0
			outcome = {"dealt": 0}


# ————————————————————————— Les trois jeux —————————————————————————

func _slot() -> void:
	if stage != "run":
		return
	var s: CasinoRigs.Slot = rig
	if not s.spinning():
		_settle(int(outcome.times) * spent, {0: "Perdu.", 1: "Deux mirabelles : mise rendue."}.get(int(outcome.times), "Trois %s ! ×%d" % [DATA.SYMBOL_NAMES[DATA.SYMBOLS[outcome.reels[0]]], outcome.times]))


func _roulette() -> void:
	if stage != "run":
		return
	var w: CasinoRigs.Wheel = rig
	if w.spinning() or t < 0.3:
		return
	number = outcome.n
	var times := TableGames.roulette_pays(int(outcome.on), number)
	_settle(times * spent, "Le %d, %s. %s" % [number, "zéro" if number == 0 else ("rouge" if number % 2 else "noir"), "Gagné ! ×%d" % times if times else "Perdu."])


func _cards(delta: float) -> void:
	var f: CasinoRigs.Felt = rig
	match stage:
		"run":
			# Une carte à la fois : toi, la banque, toi, la banque (cachée).
			_step -= delta
			if _step <= 0.0:
				var k: int = outcome.dealt
				if k >= 4:
					to_stage("turn" if game21.phase == "play" else "bank")
					if stage == "bank":
						f.reveal()
						_step = 0.5
					return
				var row := "you" if k % 2 == 0 else "bank"
				f.deal(row, k / 2, (game21.you if row == "you" else game21.bank)[k / 2], k == 3)
				place.dealing(f)
				outcome.dealt = k + 1
				_step = DATA.DEAL + 0.06
		"bank":
			_step -= delta
			if _step > 0.0:
				return
			_step = 0.55
			if game21.bank_step():
				f.deal("bank", game21.bank.size() - 1, game21.bank[-1])
				place.dealing(f)
				return
			var win := int(game21.pays() * amount())
			var you := TableGames.TwentyOne.total(game21.you)
			var bank := TableGames.TwentyOne.total(game21.bank)
			var text := "Vingt-et-un ! Payé trois pour deux." if TableGames.TwentyOne.natural(game21.you) and win > spent else ("%d : sauté." % you if you > 21 else
				("La banque saute à %d : gagné !" % bank if bank > 21 else ("%d contre %d : gagné !" % [you, bank] if win > spent else ("%d partout : mise rendue." % you if win == spent else "%d contre %d : perdu." % [you, bank]))))
			_settle(win, text)


func _choose() -> void:
	var f: CasinoRigs.Felt = rig
	match choices()[mini(sel, choices().size() - 1)]:
		"Carte":
			game21.hit()
			f.deal("you", game21.you.size() - 1, game21.you[-1])
			place.dealing(f)
		"Je reste":
			game21.stand()
		"Doubler":
			var before := p.dirty
			if not p.pay(amount()):
				return
			_dirt += before - p.dirty
			spent += amount()
			place.net -= amount()
			f.bet(mini(bet + 1, 3))
			g.sound.play("chips", -7.0, 0.08)
			p.model.hands().turn = 1.0
			game21.double_up()
			f.deal("you", game21.you.size() - 1, game21.you[-1])
			place.dealing(f)
	if game21.phase == "bank":
		to_stage("bank")
		_step = 0.45
		f.reveal()


## Le compte : la mise revient comme elle est venue (sale ou propre), le gain est propre.
func _settle(total: int, text: String) -> void:
	message = text
	gain = total
	good = 1 if total > spent else (0 if total == spent else -1)
	to_stage("show")
	if total > 0:
		var back := mini(_dirt, total)
		p.dirty += back
		p.money += total - back
		place.net += total
		g.effects.twinkle(p.pos2, g._ground_at(p.pos2) + 0.6)
	place.after_round(self)


func leave(rushed := false) -> void:
	if over:
		return
	over = true
	place.pose = ""
	p.acting = false
	p.model.sit = 0.0
	p.model.hands().turn = 0.0
	if kind == "cards":
		(rig as CasinoRigs.Felt).sweep()
		(rig as CasinoRigs.Felt).clear_chips()
	if rushed and _seat != Vector2.ZERO and kind == "slot":
		p.pos2 = _from
