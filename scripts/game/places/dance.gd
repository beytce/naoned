class_name DanceTurn
extends RefCounted
## Le joueur danse au Poulpe (étape 41, lot E) : il va au milieu de la piste, la salle fait cercle, les pas arrivent en
## musique. Stick : les quatre pas ; saut : le tour ; Rond : quitter la piste. Règles : BeatGame ; écran : DancePanel.

const DATA := preload("res://data/nightclub.gd")

var club: Nightclub
var g: Node
var p: Player
var game: BeatGame
## "in" (il se place), "go", "end" (on applaudit), puis over.
var stage := "in"
var t := 0.0
var over := false
var word := ""
var word_t := 9.0
var word_good := true
var verdict: Array = []
var _from := Vector2.ZERO
var _center := Vector2.ZERO
var _held := ""


func _init(pl: Nightclub) -> void:
	club = pl
	g = pl.g
	p = pl.p
	_from = p.pos2
	_center = pl.floor_rect().get_center()
	# Le premier pas tombe sur le début d'une mesure, un peu plus de six temps après.
	game = BeatGame.new(pl.rng, ceilf((pl.beat + 6.0) / 4.0) * 4.0)
	p.acting = true
	p.vel2 = Vector2.ZERO


func update(delta: float) -> void:
	t += delta
	word_t += delta
	p.model.vital().feel("happy")
	if not p.alive or p.stun_time > 0.0 or g._busted >= 0.0 or club.mood == "panic":
		leave()
		return
	p.vel2 = Vector2.ZERO
	match stage:
		"in":
			var long := maxf(0.25, _from.distance_to(_center) / 4.5)
			var u := minf(1.0, t / long)
			p.pos2 = _from.lerp(_center, u)
			p.vel2 = (_center - _from) / long if u < 1.0 else Vector2.ZERO
			p.facing = rotate_toward(p.facing, PI / 2.0 if u >= 1.0 else (_center - _from).angle(), 10.0 * delta)
			if u >= 1.0:
				club.pose = "groove"
				stage = "go"
				t = 0.0
			_leave_key()
		"go":
			p.pos2 = p.pos2.move_toward(_center, delta)
			p.facing = rotate_toward(p.facing, PI / 2.0, 10.0 * delta)
			club.pose = "groove"
			_keys()
			if game.pass_by(club.beat) > 0:
				_say_word("Raté", false)
				p.model.hands().begin("dance_slip")
			if game.over(club.beat):
				_finish()
			_leave_key()
		"end":
			club.pose = "cheer" if float(verdict[0]) > 0.5 else "groove"
			if t > 2.6:
				leave()


func _leave_key() -> void:
	if Controls.just("roll"):
		leave()


func _keys() -> void:
	var m := Controls.move()
	var dir := ""
	if absf(m.x) > 0.55 and absf(m.x) >= absf(m.y):
		dir = "right" if m.x > 0.0 else "left"
	elif absf(m.y) > 0.55:
		dir = "down" if m.y > 0.0 else "up"
	if dir != _held:
		_held = dir
		if dir != "":
			_step(dir)
	if Controls.just("jump"):
		_step("spin")


func _step(move: String) -> void:
	var r := game.step(move, club.beat)
	# Il danse toujours ce qu'on lui demande, juste ou pas.
	p.model.hands().begin("dance_" + move)
	match r:
		"perfect":
			_say_word("Parfait !", true)
			g.sound.play("key_beep", -12.0, 0.02)
			Controls.rumble(0.25, 0.1, 0.07)
			club.flash(1.0)
		"good":
			_say_word("Bien", true)
			g.sound.play("key_beep", -17.0, 0.02)
			club.flash(0.5)
		"bad":
			_say_word("L'autre pied !", false)
			Controls.rumble(0.0, 0.3, 0.08)
	if r != "" and game.combo > 0 and game.combo % 10 == 0:
		_say_word("%d à la suite !" % game.combo, true)
		club.shout()


func _say_word(w: String, good: bool) -> void:
	word = w
	word_t = 0.0
	word_good = good


func _finish() -> void:
	stage = "end"
	t = 0.0
	verdict = game.prize()
	club.applaud(game, verdict)


func leave() -> void:
	if over:
		return
	over = true
	p.acting = false
	club.pose = ""
	p.model.hands().turn = 0.0
