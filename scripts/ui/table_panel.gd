class_name TablePanel
extends Control
## L'écran d'une table du casino (TablePlay), en bas au milieu : la mise, ce qu'on peut choisir, les rouleaux, les cartes ou
## les paris, et ce qui vient de se passer. La table, elle, joue pour de vrai derrière.

const INK := Color("#20242c")
const CREAM := Color("#fff4dc")
const GOOD := Color("#6fc27c")
const HOT := Color("#e0503f")
const GOLD := Color("#f2c95a")
const FELT := Color("#2b6b57")
const TITLES := {"slot": "Les Trois Mirabelles", "roulette": "Roulette", "cards": "Vingt-et-un"}
const VALUES := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R"]

var play: TablePlay
var buttons := {}
var _t := 0.0
var _font: Font
var _flash := 0.0
var _was := ""


func _init() -> void:
	name = "Table"
	custom_minimum_size = Vector2(500, 196)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_font = get_theme_default_font()


func show_table(q: TablePlay, action: String, back: String) -> void:
	play = q
	visible = q != null and q.stage != "rise"
	buttons = {"action": action, "back": back}
	if q == null:
		return
	if q.stage == "show" and _was != "show":
		_flash = 1.0
	_was = q.stage
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.6)


func _text(at: Vector2, text: String, fs: int, color: Color, how := 1) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, at - Vector2(w * 0.5 * how, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _box(r: Rect2, color: Color, round_by := 10, edge := Color.TRANSPARENT, thick := 0) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(round_by)
	b.anti_aliasing_size = 0.6
	if thick > 0:
		b.border_color = edge
		b.set_border_width_all(thick)
	draw_style_box(b, r)


func _draw() -> void:
	if play == null:
		return
	var tone := CREAM
	if play.stage == "show" and play.good != 0:
		tone = GOOD if play.good > 0 else HOT
	_box(Rect2(Vector2.ZERO, size), Color(INK, 0.88), 16, Color(tone, _flash), 4 if _flash > 0.02 and play.good != 0 else 0)
	_text(Vector2(18, 27), TITLES[play.kind], 17, CREAM, 0)
	# La mise, trois crans.
	_text(Vector2(size.x - 18, 27), "Mise  %d €" % play.amount(), 17, GOLD, 2)
	for k in 3:
		draw_circle(Vector2(size.x - 24 - (2 - k) * 14, 39), 4.0, GOLD if k <= play.bet else Color(CREAM, 0.22))
	match play.kind:
		"slot": _slot()
		"roulette": _roulette()
		"cards": _cards()
	var line := play.message
	var tint := tone
	if line == "" or play.stage in ["run", "bank", "turn"]:
		line = {"run": "…", "turn": "À toi : %d." % TableGames.TwentyOne.total(play.game21.you) if play.game21 else "", "bank": "La banque joue."}.get(play.stage, "Fais ton jeu.")
		tint = Color(CREAM, 0.8)
	_text(Vector2(size.x / 2.0, 164), line, 16, tint)
	var how := "%s : %s" % [buttons.action, {"slot": "lancer", "roulette": "miser", "cards": "choisir" if play.stage == "turn" else "distribuer"}[play.kind]]
	var helps := [how, "▲▼ : la mise", "%s : se lever" % buttons.back]
	if play.kind == "roulette" or play.stage == "turn":
		helps.insert(1, "◀▶ : choisir")
	_text(Vector2(size.x / 2.0, 185), "   ·   ".join(helps), 12, Color(CREAM, 0.6))


# ————————————————————————— La machine —————————————————————————

func _slot() -> void:
	var m: CasinoRigs.Slot = play.rig
	for k in 3:
		var win := Rect2(size.x / 2.0 - 141 + k * 96, 52, 90, 90)
		_box(win, CREAM, 10)
		var turned := m.reels[k].rotation.x / (TAU / 12.0)
		var first := int(floorf(turned))
		var part := turned - first
		# Le signe devant et ses deux voisins défilent vers le bas.
		for j in [-1, 0, 1, 2]:
			var id: String = play.DATA.SYMBOLS[posmod(first + j, 6)]
			var y: float = win.get_center().y + (part - j) * 62.0
			var away := absf(y - win.get_center().y)
			if away < 47.0:
				_symbol(id, Vector2(win.get_center().x, y), 1.0 - 0.45 * away / 47.0, clampf((47.0 - away) / 18.0, 0.0, 1.0))
		_box(win, Color.TRANSPARENT, 10, GOLD if play.stage == "show" and play.good > 0 else INK.lightened(0.25), 3)
	draw_line(Vector2(size.x / 2.0 - 152, 97), Vector2(size.x / 2.0 - 143, 97), HOT, 4.0)
	draw_line(Vector2(size.x / 2.0 + 143, 97), Vector2(size.x / 2.0 + 152, 97), HOT, 4.0)
	# Ce que paient les signes, de part et d'autre.
	var k := 0
	for id: String in ["plum", "seven", "anchor", "fish", "sweet", "bell"]:
		var at := Vector2(30 if k < 3 else size.x - 82, 66 + (k % 3) * 30)
		_symbol(id, at, 0.42, 1.0)
		_text(at + Vector2(18, 6), "×%d" % play.DATA.SLOTS[id][0], 14, Color(CREAM, 0.85), 0)
		k += 1


func _symbol(id: String, at: Vector2, s: float, a: float) -> void:
	var r := 24.0 * s
	match id:
		"plum":
			draw_circle(at + Vector2(0, r * 0.1), r * 0.86, Color(Color("#e8a92c"), a), true, -1.0, true)
			draw_circle(at + Vector2(-r * 0.28, -r * 0.18), r * 0.24, Color(Color("#ffe08a"), a), true, -1.0, true)
			draw_line(at + Vector2(0, -r * 0.7), at + Vector2(r * 0.12, -r * 1.05), Color(Color("#7a5230"), a), 3.0 * s, true)
			draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.1, -r * 0.92), at + Vector2(r * 0.52, -r * 1.12), at + Vector2(r * 0.66, -r * 0.72), at + Vector2(r * 0.3, -r * 0.66)]), Color(Color("#5f9a48"), a))
		"bell":
			var pts := PackedVector2Array()
			for k in 13:
				var ang := PI + PI * k / 12.0
				pts.append(at + Vector2(cos(ang) * r * 0.55, sin(ang) * r * 0.8 - r * 0.1))
			pts.append(at + Vector2(r * 0.85, r * 0.55))
			pts.append(at + Vector2(-r * 0.85, r * 0.55))
			draw_colored_polygon(pts, Color(Color("#f2c03c"), a))
			draw_circle(at + Vector2(0, r * 0.68), r * 0.2, Color(Color("#b5772a"), a), true, -1.0, true)
			draw_line(at + Vector2(-r * 0.85, r * 0.52), at + Vector2(r * 0.85, r * 0.52), Color(Color("#c98f28"), a), 3.0 * s, true)
		"fish":
			var pts := PackedVector2Array()
			for k in 20:
				var ang := TAU * k / 20.0
				pts.append(at + Vector2(cos(ang) * r * 0.78 - r * 0.1, sin(ang) * r * 0.42))
			draw_colored_polygon(pts, Color(Color("#4c9fc4"), a))
			draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.5, 0), at + Vector2(r * 1.0, -r * 0.5), at + Vector2(r * 1.0, r * 0.5)]), Color(Color("#3a86a8"), a))
			draw_circle(at + Vector2(-r * 0.5, -r * 0.08), r * 0.11, Color(INK, a), true, -1.0, true)
		"sweet":
			for sx: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([at + Vector2(sx * r * 0.4, 0), at + Vector2(sx * r, -r * 0.45), at + Vector2(sx * r, r * 0.45)]), Color(Color("#f0a0b8"), a))
			draw_circle(at, r * 0.55, Color(Color("#e05a86"), a), true, -1.0, true)
			draw_arc(at, r * 0.32, 0.6, 4.4, 14, Color(CREAM, a), 3.5 * s, true)
		"anchor":
			var c := Color(Color("#2f5a78"), a)
			draw_arc(at + Vector2(0, -r * 0.72), r * 0.17, 0, TAU, 16, c, 4.0 * s, true)
			draw_line(at + Vector2(0, -r * 0.55), at + Vector2(0, r * 0.8), c, 6.0 * s, true)
			draw_line(at + Vector2(-r * 0.4, -r * 0.28), at + Vector2(r * 0.4, -r * 0.28), c, 5.0 * s, true)
			draw_arc(at + Vector2(0, r * 0.05), r * 0.74, 0.35, PI - 0.35, 18, c, 6.0 * s, true)
		"seven":
			_text(at + Vector2(0, r * 0.72), "7", int(50 * s), Color(HOT, a))


# ————————————————————————— La roulette —————————————————————————

func _roulette() -> void:
	var names := play.choices()
	var tones := [Color("#c23540"), Color("#3a3444"), FELT, FELT, FELT, Color("#3fae74")]
	for k in names.size():
		var r := Rect2(18 + (k % 3) * 118, 54 + (k / 3) * 44, 110, 37)
		var on: bool = k == play.sel
		var won: bool = play.stage == "show" and play.good > 0 and k == play.sel
		_box(r, tones[k], 9, GOLD if on else Color(CREAM, 0.12), 3 if on else 1)
		_text(r.position + Vector2(10, 24), names[k], 15, CREAM, 0)
		_text(r.position + Vector2(r.size.x - 9, 24), "×%d" % play.DATA.ROULETTE[k][1], 13, GOLD if on or won else Color(CREAM, 0.6), 2)
	# Le numéro : la bille court, puis le chiffre.
	var c := Vector2(size.x - 74, 98)
	draw_circle(c, 40, Color("#6b4228"), true, -1.0, true)
	var w: CasinoRigs.Wheel = play.rig
	for k in 19:
		var a0 := -w.disc.rotation.y - TAU * k / 19.0
		var pts := PackedVector2Array()
		for q in [[a0, 24.0], [a0, 36.0], [a0 - TAU / 19.0, 36.0], [a0 - TAU / 19.0, 24.0]]:
			pts.append(c + Vector2(cos(q[0]), sin(q[0])) * float(q[1]))
		draw_colored_polygon(pts, Color("#3fae74") if k == 0 else (Color("#c23540") if k % 2 else Color("#2a2632")))
	var off := Vector2(w.ball.position.x - w.c.x, w.ball.position.z - w.c.y)
	draw_circle(c + off * 80.0, 4.0, CREAM, true, -1.0, true)
	draw_circle(c, 20, INK, true, -1.0, true)
	if play.number >= 0 and play.stage != "run":
		_text(c + Vector2(0, 8), str(play.number), 22, Color("#6fd08a") if play.number == 0 else (Color("#ff8a80") if play.number % 2 else CREAM))


# ————————————————————————— Les cartes —————————————————————————

func _card(at: Vector2, card: Array, back := false) -> void:
	_box(Rect2(at, Vector2(38, 52)), Color("#b5323f") if back else CREAM, 6, Color(INK, 0.5), 1)
	if back:
		_box(Rect2(at + Vector2(6, 6), Vector2(26, 40)), Color("#d86a5a"), 4)
		return
	var red: bool = int(card[1]) % 2 == 0
	var tone := Color("#c5303c") if red else INK
	_text(at + Vector2(19, 25), VALUES[int(card[0])], 20, tone)
	var c := at + Vector2(19, 38)
	if red:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(7, 0), c + Vector2(0, 8), c + Vector2(-7, 0)]), tone)
	else:
		draw_circle(c + Vector2(-3.6, 1), 4.2, tone, true, -1.0, true)
		draw_circle(c + Vector2(3.6, 1), 4.2, tone, true, -1.0, true)
		draw_circle(c + Vector2(0, -3.6), 4.2, tone, true, -1.0, true)


func _cards() -> void:
	var q := play.game21
	var dealt: int = play.outcome.get("dealt", 0) if play.stage == "run" else 99
	var hide: bool = play.stage in ["run", "turn"]
	for row in 2:
		var hand: Array = q.you if row == 0 else q.bank
		var x := 20.0 if row == 0 else size.x / 2.0 + 14.0
		_text(Vector2(x, 60), "Toi" if row == 0 else "La banque", 13, Color(CREAM, 0.7), 0)
		var seen := 0
		for k in hand.size():
			if k * 2 + row >= dealt:
				break
			seen += 1
			_card(Vector2(x + k * minf(42.0, 168.0 / maxf(4.0, hand.size())), 68), hand[k], row == 1 and k == 1 and hide)
		if seen == hand.size() and seen > 0 and not (row == 1 and hide):
			_text(Vector2(x + 190.0, 60), str(TableGames.TwentyOne.total(hand)), 17, GOLD, 2)
	if play.stage == "turn":
		var names := play.choices()
		for k in names.size():
			var r := Rect2(size.x / 2.0 - names.size() * 59.0 + k * 118.0, 126, 112, 24)
			_box(r, FELT, 8, GOLD if k == mini(play.sel, names.size() - 1) else Color(CREAM, 0.15), 3 if k == mini(play.sel, names.size() - 1) else 1)
			_text(r.get_center() + Vector2(0, 6), names[k], 14, CREAM)
