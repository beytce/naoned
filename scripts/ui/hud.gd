class_name Hud
extends CanvasLayer
## Interface à l'écran : messages, aide contextuelle, bulles de dialogue, aide des commandes.

const C := preload("res://scripts/render/palette.gd")

var _toast: PanelContainer
var _toast_label: Label
var _toast_time := 0.0
var _prompt: PanelContainer
var _prompt_label: Label
var _help: Label
var _status: PanelContainer
var _status_label: Label
var _bubbles := Control.new()
var _pool: Array[PanelContainer] = []
var _used := 0
var _bubble_styles := {}
var menu_button: Button


func _init() -> void:
	name = "Interface"
	layer = 2


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bubbles)

	_toast = pill(C.PAPER)
	_toast_label = _label(_toast, 19, C.INK)
	root.add_child(_toast)
	_toast.modulate.a = 0

	_prompt = pill(C.INK)
	_prompt_label = _label(_prompt, 17, C.PAPER)
	root.add_child(_prompt)
	_prompt.visible = false

	# État de la voiture conduite, en haut à gauche.
	_status = pill(C.PAPER)
	_status_label = _label(_status, 15, C.INK)
	_status.position = Vector2(14, 14)
	_status.visible = false
	root.add_child(_status)

	_help = Label.new()
	_help.add_theme_font_size_override("font_size", 13)
	_help.add_theme_color_override("font_color", C.INK)
	var help_box := pill(Color(C.PAPER, 0.85), 12)
	help_box.add_child(_help)
	help_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_box.position = Vector2(14, -14)
	help_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(help_box)
	_help.set_meta("box", help_box)

	menu_button = Button.new()
	# Icône « trois barres » dessinée (la police n'a pas le caractère ☰).
	for i in 3:
		var bar := ColorRect.new()
		bar.color = C.INK
		bar.size = Vector2(20, 3)
		bar.position = Vector2(13, 15 + i * 7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_button.add_child(bar)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_size_override("font_size", 24)
	menu_button.add_theme_color_override("font_color", C.INK)
	for state in ["normal", "hover", "pressed"]:
		menu_button.add_theme_stylebox_override(state, round_box(C.PAPER, 23))
	menu_button.custom_minimum_size = Vector2(46, 46)
	menu_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_button.position = Vector2(-58, 12)
	root.add_child(menu_button)


static func round_box(color: Color, radius := 18, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad - 2
	s.content_margin_bottom = pad - 2
	s.shadow_color = Color(C.INK, 0.15)
	s.shadow_offset = Vector2(0, 3)
	s.shadow_size = 0
	return s


static func pill(color: Color, radius := 999) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", round_box(color, mini(radius, 30)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func toast(text: String, seconds := 2.5) -> void:
	_toast_label.text = text
	_toast_time = seconds


func set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if text != "" and _prompt_label.text != text:
		_prompt_label.text = text
		_prompt.reset_size()


func set_status(text: String, alert := false) -> void:
	_status.visible = text != ""
	if text == "":
		return
	if _status_label.text != text:
		_status_label.text = text
		_status.reset_size()
	_status_label.add_theme_color_override("font_color", Color("#d4475a") if alert else C.INK)


func set_help(text: String) -> void:
	_help.text = text
	var box: Control = _help.get_meta("box")
	box.visible = text != ""
	box.reset_size()


func _process(delta: float) -> void:
	var view := _bubbles.size
	_toast_time -= delta
	_toast.modulate.a = move_toward(_toast.modulate.a, 1.0 if _toast_time > 0 else 0.0, delta * 4)
	_toast.reset_size()
	var top := 70.0 if view.x < 600 else 16.0
	_toast.position = Vector2((view.x - _toast.size.x) / 2, top)
	_prompt.position = Vector2((view.x - _prompt.size.x) / 2, view.y - _prompt.size.y - 26)


func begin_bubbles() -> void:
	_used = 0


## Bulle au-dessus d'un point du monde. shout : cri (fond jaune).
func bubble(camera: Camera3D, world_pos: Vector3, text: String, shout: bool) -> void:
	if camera.is_position_behind(world_pos):
		return
	var factor := get_tree().root.content_scale_factor
	var screen := camera.unproject_position(world_pos) / factor
	var view := _bubbles.size
	if screen.x < -50 or screen.y < -50 or screen.x > view.x + 50 or screen.y > view.y + 50:
		return
	var b: PanelContainer
	if _used < _pool.size():
		b = _pool[_used]
	else:
		b = PanelContainer.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", C.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		_bubbles.add_child(b)
		_pool.append(b)
	_used += 1
	var label: Label = b.get_child(0)
	if label.text != text:
		label.text = text
		var width := minf(220.0, label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4)
		label.custom_minimum_size.x = width
		b.reset_size()
	if not _bubble_styles.has(shout):
		_bubble_styles[shout] = round_box(Color("#fff1a8") if shout else C.PAPER, 16, 8)
	b.add_theme_stylebox_override("panel", _bubble_styles[shout])
	b.visible = true
	# Recalcul à chaque image : une bulle neuve n'a sa vraie hauteur qu'une fois sa largeur connue.
	b.reset_size()
	b.position = screen - Vector2(b.size.x / 2, b.size.y + 6)


func end_bubbles() -> void:
	for i in range(_used, _pool.size()):
		_pool[i].visible = false
