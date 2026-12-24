class_name RadioPlate
extends Control
## L'autoradio à l'écran (étape 41) : une petite façade sombre, la fréquence, la station, l'émission ; quand l'animateur
## parle, sa phrase passe dessous. Se montre quelques secondes, puis se range.

const PLATE := Color("#2a2029")
const CREAM := Color("#f6e8cf")
const W := 330.0

var radio: CarRadio
var _k := 0.0
var _talk := 0.0
var _line := ""
var _t := 0.0


func _init(r: CarRadio) -> void:
	radio = r
	name = "Autoradio"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		set_anchors_preset(Control.PRESET_CENTER_TOP)
		offset_left = -W / 2.0
		offset_right = W / 2.0
		offset_top = 16
		offset_bottom = 130


func refresh(delta: float, allowed: bool) -> void:
	_t += delta
	var want := 1.0 if allowed and radio.shown > 0.0 and radio._car != null else 0.0
	_k = move_toward(_k, want, delta * 5.0)
	_talk = move_toward(_talk, 1.0 if radio.line != "" else 0.0, delta * 5.0)
	if radio.line != "":
		_line = radio.line
	visible = _k > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var e := 1.0 - pow(1.0 - _k, 3.0)
	draw_set_transform(Vector2(0, lerpf(-70.0, 0.0, e)))
	var font := get_theme_default_font()
	var st := radio.station()
	var tint := Color(String(st.get("color", "#8a7f78")))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PLATE, 0.88)
	box.set_corner_radius_all(14)
	box.border_width_bottom = 3
	box.border_color = tint.darkened(0.2)
	var lines := _wrap(font, _line, 13, W - 32.0) if _talk > 0.0 else []
	var h := 46.0 + (lines.size() * 18.0 + 8.0) * _talk
	draw_style_box(box, Rect2(0, 0, W, h))
	if st.is_empty():
		_put(font, "Radio coupée", Vector2(18, 29), 16, Color(CREAM, 0.8))
		return
	# La fréquence dans sa petite fenêtre, allumée à la couleur de la station.
	var win := StyleBoxFlat.new()
	win.bg_color = tint
	win.set_corner_radius_all(7)
	draw_style_box(win, Rect2(10, 9, 62, 28))
	_put(font, st.freq, Vector2(17, 29), 16, PLATE)
	_put(font, st.name, Vector2(84, 21), 15, CREAM)
	_put(font, st.show, Vector2(84, 37), 11, Color(CREAM, 0.6))
	# Un petit égaliseur qui danse.
	for i in 6:
		var v := 5.0 + 15.0 * absf(sin(_t * (3.1 + i * 0.9) + i * 1.7)) * (0.35 if _talk > 0.5 else 1.0)
		draw_rect(Rect2(W - 58 + i * 7.5, 34 - v, 5, v), Color(tint.lightened(0.15), 0.9))
	for i in lines.size():
		_put(font, lines[i], Vector2(16, 62 + i * 18), 13, Color(CREAM, _talk))


func _put(font: Font, text: String, at: Vector2, fs: int, c: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


static func _wrap(font: Font, text: String, fs: int, width: float) -> Array:
	var out := []
	var cur := ""
	for word in text.split(" ", false):
		var next := word if cur == "" else cur + " " + word
		if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out
