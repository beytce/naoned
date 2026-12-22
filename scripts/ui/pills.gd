class_name Pills
extends Control
## Aides en pastilles noires (étape 35) : le bouton dans un rond crème, puis ce qu'il fait, en italique.
## Une rangée centrée ; items : [[bouton, texte], …] (bouton "" : texte seul).

const DARK := Color("#0f0d12")
const CREAM := Color("#f4efdc")
const PX := 17
const H := 32.0

var items: Array = []
var _font: Font
var _italic := FontVariation.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_font = get_theme_default_font()
	_italic.base_font = _font
	_italic.variation_transform = Transform2D(Vector2(1, 0.16), Vector2(0, 1), Vector2.ZERO)


func set_items(list: Array) -> void:
	if list == items:
		return
	items = list
	visible = not list.is_empty()
	if _font == null:
		return
	var w := 0.0
	for it in items:
		w += _width(it) + 10.0
	custom_minimum_size = Vector2(maxf(0.0, w - 10.0), H)
	size = custom_minimum_size
	queue_redraw()


func _badge_width(b: String) -> float:
	if b == "":
		return 0.0
	return maxf(23.0, _font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, PX - 4).x + 13.0)


func _width(it: Array) -> float:
	return 22.0 + _badge_width(it[0]) + (7.0 if it[0] != "" else 0.0) + _italic.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + 3.0


func _draw() -> void:
	if _font == null:
		return
	var x := 0.0
	for it in items:
		var w := _width(it)
		bar(self, Rect2(x, 0, w, H), H / 2.0, Color(DARK, 0.92))
		var bw := _badge_width(it[0])
		if it[0] != "":
			badge(self, _font, Rect2(x + 8.0, H / 2.0 - 11.5, bw, 23.0), it[0])
		draw_string(_italic, Vector2(x + 8.0 + bw + (7.0 if it[0] != "" else 3.0), H / 2.0 + PX * 0.35), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Color.WHITE)
		x += w + 10.0


## Rectangle aux bouts ronds.
static func bar(on: CanvasItem, r: Rect2, radius: float, color: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(radius))
	s.anti_aliasing_size = 1.0
	on.draw_style_box(s, r)


## Bouton de manette ou touche : rond crème (ovale si le nom est long), lettre sombre.
static func badge(on: CanvasItem, font: Font, r: Rect2, label: String, px := 13) -> void:
	bar(on, r, r.size.y / 2.0, CREAM)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	on.draw_string(font, r.get_center() + Vector2(-w.x / 2.0, px * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DARK)


## « X courir   ·   Espace sauter » → [["X", "courir"], ["Espace", "sauter"]]. known : noms de boutons possibles.
static func parse(text: String, known: Array) -> Array:
	var out := []
	for line in text.split("\n", false):
		for seg in line.split("·", false):
			var s := String(seg).strip_edges()
			var best := ""
			for k: String in known:
				if s.begins_with(k + " ") and k.length() > best.length():
					best = k
			var rest := s.substr(best.length()).strip_edges().trim_prefix(":").strip_edges()
			out.append([best, rest.left(1).to_upper() + rest.substr(1)])
	return out
