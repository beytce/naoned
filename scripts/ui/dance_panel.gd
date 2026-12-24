class_name DancePanel
extends Control
## Les pas de danse du Poulpe (DanceTurn), en bas au milieu : ils glissent vers l'anneau ; on pousse le stick (ou on saute)
## quand ils y sont. La barre du bas : l'ambiance de la salle.

const INK := Color("#20242c")
const CREAM := Color("#fff4dc")
const GOOD := Color("#6fc27c")
const HOT := Color("#e0503f")
const TONES := {"left": Color("#33c6d0"), "right": Color("#ff6aa8"), "up": Color("#ffc93f"), "down": Color("#9a6bff"), "spin": Color("#5fd08a")}
## Pixels par temps ; où est l'anneau.
const PACE := 88.0
const RING := Vector2(78, 62)

var turn: DanceTurn
var keys := ["", ""]
var _font: Font


func _init() -> void:
	name = "Danse"
	custom_minimum_size = Vector2(560, 138)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_font = get_theme_default_font()


func show_dance(d: DanceTurn, jump: String, back: String) -> void:
	turn = d
	visible = d != null
	keys = [jump, back]
	if d:
		queue_redraw()


func _text(at: Vector2, text: String, fs: int, color: Color, how := 1.0) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, at - Vector2(w * 0.5 * how, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw() -> void:
	if turn == null:
		return
	var b := StyleBoxFlat.new()
	b.bg_color = Color(INK, 0.84)
	b.set_corner_radius_all(18)
	draw_style_box(b, Rect2(Vector2.ZERO, size))
	var game := turn.game
	var beat := turn.club.beat
	# La piste des pas : une ligne, un trait par temps.
	draw_line(RING + Vector2(-46, 0), Vector2(size.x - 18, RING.y), Color(CREAM, 0.16), 3.0, true)
	for k in 7:
		var x := RING.x + (ceilf(beat) - beat + k) * PACE
		if x < size.x - 18:
			draw_line(Vector2(x, RING.y - 7), Vector2(x, RING.y + 7), Color(CREAM, 0.22), 2.0)
	# L'anneau bat la mesure.
	var hit := pow(maxf(0.0, cos(fposmod(beat, 1.0) * PI * 0.5)), 3.0)
	draw_arc(RING, 27.0 + 3.0 * hit, 0, TAU, 40, Color(CREAM, 0.65 + 0.35 * hit), 4.0, true)
	for i in range(game.notes.size() - 1, -1, -1):
		var n: Dictionary = game.notes[i]
		var x := RING.x + (float(n.beat) - beat) * PACE
		if x > size.x + 10 or x < RING.x - 74:
			continue
		if int(n.got) >= 2:
			continue
		var a := clampf((size.x - 6 - x) / 40.0, 0.0, 1.0)
		var tone: Color = TONES[n.move]
		if int(n.got) == 1:
			a *= clampf(1.0 - (RING.x - x) / 60.0, 0.0, 1.0) * 0.6
			tone = Color("#8d8a92")
		draw_circle(Vector2(x, RING.y), 22.0, Color(tone, a), true, -1.0, true)
		_sign(String(n.move), Vector2(x, RING.y), Color(INK, a))
	# Le verdict du dernier pas, au-dessus de l'anneau ; la série.
	if turn.word_t < 0.7:
		var up := smoothstep(0.0, 0.5, turn.word_t)
		_text(Vector2(maxf(RING.x, 70), 24 - 6 * up), turn.word, 17, Color(GOOD if turn.word_good else HOT, 1.0 - smoothstep(0.45, 0.7, turn.word_t)))
	if game.combo >= 3 and turn.stage == "go":
		_text(Vector2(size.x - 18, 24), "%d à la suite" % game.combo, 15, CREAM, 2.0)
	if turn.stage == "in" or beat < float(game.notes[0].beat) - 0.5:
		_text(Vector2(size.x * 0.58, 26), "Pousse le stick quand le pas arrive dans l'anneau", 14, Color(CREAM, 0.85))
	if turn.stage == "end":
		_text(Vector2(size.x / 2.0 + 40, 70), String(turn.verdict[2]), 24, CREAM)
	# L'ambiance.
	var bar := Rect2(18, 104, size.x - 36, 8)
	var r := StyleBoxFlat.new()
	r.set_corner_radius_all(4)
	r.bg_color = Color(CREAM, 0.14)
	draw_style_box(r, bar)
	r.bg_color = Color("#33c6d0").lerp(Color("#ff6aa8"), game.heat)
	draw_style_box(r, Rect2(bar.position, Vector2(bar.size.x * game.heat, bar.size.y)))
	_text(Vector2(size.x / 2.0, 130), "%s : le tour   ·   %s : quitter la piste" % keys, 12, Color(CREAM, 0.6))


func _sign(move: String, c: Vector2, tone: Color) -> void:
	if move == "spin":
		draw_arc(c, 10.0, -0.4, 4.4, 22, tone, 4.0, true)
		var tip := c + Vector2.from_angle(-0.4) * 10.0
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -1), tip + Vector2(6, -3), tip + Vector2(1, 8)]), tone)
		return
	var way: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}[move]
	var side := way.orthogonal()
	draw_colored_polygon(PackedVector2Array([c + way * 13.0, c + side * 11.0 - way * 1.0, c + side * 4.5 - way * 1.0, c + side * 4.5 - way * 11.0, c - side * 4.5 - way * 11.0, c - side * 4.5 - way * 1.0, c - side * 11.0 - way * 1.0]), tone)
