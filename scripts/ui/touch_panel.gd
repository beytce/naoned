class_name TouchPanel
extends Control
## L'écran des gestes de casse (HeistTouch), au-dessus du joueur : aiguille et zone verte pour une serrure, molette et
## ce que l'on entend pour un coffre, jauge pour la perceuse et le coupe-verre. Le jeu continue derrière.

const INK := Color("#20242c")
const CREAM := Color("#fff4dc")
const GOOD := Color("#6fc27c")
const HOT := Color("#e0503f")
const GOLD := Color("#f2c95a")
const TITLES := {"pick": "Serrure", "dial": "Molette du coffre", "drill": "Perceuse", "cut": "Coupe-verre", "code": "Clavier de l'alarme"}

var hand: HeistTouch
var _t := 0.0
var _font: Font
var _flash := 0.0
var _good := true
## Ce qu'il faut faire, avec les boutons de la manette branchée.
var help := ""


func _init() -> void:
	name = "Gestes"
	custom_minimum_size = Vector2(330, 118)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_font = get_theme_default_font()


func show_hand(h: HeistTouch, action: String, back: String) -> void:
	hand = h
	visible = h != null
	if h == null:
		return
	help = String({"pick": "%s quand l'aiguille est dans le vert", "dial": "Stick : tourner · %s quand ça vibre fort",
		"drill": "Tiens %s : garde l'aiguille dans le vert", "cut": "Tiens %s : garde l'aiguille dans le vert", "code": "Stick : choisir · %s : appuyer (quatre touches usées, un seul ordre)"}[h.kind]) % action + " · %s : lâcher" % back
	queue_redraw()


## Un geste vient de réussir (vert) ou de rater (rouge).
func blink(good: bool) -> void:
	_flash = 1.0
	_good = good


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 3.0)


func _text(at: Vector2, text: String, fs: int, color: Color, centered := true) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, at - Vector2(w / 2.0 if centered else 0.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw() -> void:
	if hand == null:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.set_corner_radius_all(14)
	if _flash > 0.0:
		box.border_color = Color(GOOD if _good else HOT, _flash)
		box.set_border_width_all(4)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	_text(Vector2(16, 24), TITLES[hand.kind], 15, CREAM, false)
	# Goupilles ou chiffres trouvés ; avancement pour la perceuse et le verre.
	if hand.kind in ["pick", "dial", "code"]:
		for i in hand.steps:
			draw_circle(Vector2(size.x - 20 - (hand.steps - 1 - i) * 17, 19), 5.5, GOLD if i < hand.step_at else Color(CREAM, 0.25))
	else:
		_text(Vector2(size.x - 34, 24), "%d %%" % int(hand.progress * 100.0), 15, GOLD)
	var bar := Rect2(18, 46, size.x - 36, 22)
	match hand.kind:
		"code":
			for i in 4:
				var found := hand.order.slice(0, hand.step_at).has(i)
				var key := Rect2(size.x / 2.0 - 118 + i * 60, 38, 50, 44)
				var cap := StyleBoxFlat.new()
				cap.set_corner_radius_all(9)
				cap.bg_color = GOOD if found else (HOT.darkened(0.25) if hand.tried.has(i) else CREAM)
				if i == hand.sel and not found:
					cap.border_color = GOLD
					cap.set_border_width_all(4)
				draw_style_box(cap, key)
				_text(key.get_center() + Vector2(0, 8), str(hand.digits[i]), 22, INK if not hand.tried.has(i) or found else CREAM)
				if found:
					_text(Vector2(key.get_center().x, key.end.y - 3), "%d" % (hand.order.find(i) + 1), 10, INK)
		"dial":
			# La molette : des crans qui défilent, et l'écho sous le stéthoscope (il ne dit pas de quel côté chercher).
			draw_rect(bar, Color(CREAM, 0.12))
			for k in range(-9, 10):
				var cran := roundf(hand.value * 100.0) + k
				if cran >= 0 and cran <= 100:
					var x := bar.get_center().x + (cran - hand.value * 100.0) * 16.0
					if bar.grow(-4).has_point(Vector2(x, bar.get_center().y)):
						var tall := 14.0 if int(cran) % 10 == 0 else 8.0
						draw_line(Vector2(x, bar.position.y), Vector2(x, bar.position.y + tall), Color(CREAM, 0.8), 2.0)
						if int(cran) % 10 == 0:
							_text(Vector2(x, bar.end.y + 1), str(int(cran)), 11, Color(CREAM, 0.7))
			draw_colored_polygon(PackedVector2Array([bar.get_center() + Vector2(0, -9), bar.get_center() + Vector2(-6, -20), bar.get_center() + Vector2(6, -20)]), GOLD)
			var last := Vector2.INF
			var loud: float = hand.echo * hand.echo
			for i in 60:
				var x := lerpf(20.0, size.x - 20.0, i / 59.0)
				var beat := sin(i * 1.9 + _t * 34.0) * sin(i * 0.55 - _t * 9.0)
				var q := Vector2(x, 82.0 + beat * (1.0 + 9.0 * loud))
				if last != Vector2.INF:
					draw_line(last, q, GOOD if hand.in_zone() else Color(CREAM, 0.35 + 0.5 * loud), 2.0)
				last = q
		_:
			draw_rect(bar, Color(CREAM, 0.14))
			var z := Rect2(bar.position.x + (hand.goal - hand.width / 2.0) * bar.size.x, bar.position.y, hand.width * bar.size.x, bar.size.y)
			draw_rect(z, Color(GOOD, 0.95 if hand.in_zone() else 0.6))
			if hand.kind != "pick":
				draw_rect(Rect2(bar.end.x - 14, bar.position.y, 14, bar.size.y), Color(HOT, 0.8))
				draw_rect(Rect2(bar.position.x, bar.end.y + 5, bar.size.x * hand.progress, 5), GOLD)
			var x := bar.position.x + hand.value * bar.size.x
			draw_line(Vector2(x, bar.position.y - 6), Vector2(x, bar.end.y + 6), CREAM if hand.stuck <= 0.0 else HOT, 4.0)
	_text(Vector2(size.x / 2.0, size.y - 10), help if hand.stuck <= 0.0 else "Raté…", 12, Color(CREAM, 0.85))
