class_name DialogueBox
extends CanvasLayer
## Dialogues (étape 20.7) : un bandeau en bas de l'écran, le portrait de celui qui parle (sa
## figurine, dans une petite scène à part), son nom, le texte qui s'écrit. A (ou Entrée) : finir
## la phrase, puis passer à la suivante. Une réplique peut proposer des choix (haut / bas + A).
##
## open(lines, looks) : lines = [{who, text, choices?: [[texte, valeur]]}] ; looks = {who: {name, look}}.
## finished(valeur du choix, "" sans choix).

signal finished(choice: String)

const C := preload("res://scripts/render/palette.gd")
const SPEED := 55.0

var is_open := false
var _lines: Array = []
var _looks := {}
var _i := 0
var _shown := 0.0
var _name: Label
var _text: Label
var _more: Label
var _choices: VBoxContainer
var _stage: Node3D
var _figure: CharacterModel
var _who := ""
var _t := 0.0


func _init() -> void:
	name = "Dialogue"
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", Hud.round_box(Color(C.PAPER, 0.97), 22, 16))
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_left = 40
	band.offset_right = -40
	band.offset_top = -170
	band.offset_bottom = -18
	band.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_advance())
	root.add_child(band)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	band.add_child(row)
	row.add_child(_portrait())
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 18)
	_name.add_theme_color_override("font_color", C.ACCENT.darkened(0.25))
	col.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", C.INK)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 4)
	col.add_child(_choices)
	_more = Label.new()
	_more.text = "▼"
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.add_theme_font_size_override("font_size", 14)
	_more.add_theme_color_override("font_color", C.ACCENT)
	col.add_child(_more)


## Portrait : la figurine de celui qui parle, cadrée sur le buste.
func _portrait() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Hud.round_box(Color("#f6e2d6"), 16, 0))
	frame.custom_minimum_size = Vector2(120, 120)
	frame.clip_contents = true
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(120, 120)
	frame.add_child(holder)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	holder.add_child(vp)
	_stage = Node3D.new()
	vp.add_child(_stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff2e6")
	env.environment.ambient_light_energy = 0.45
	_stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(25), 0)
	sun.light_energy = 0.75
	_stage.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24.0
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.1, 3.8), Vector3(0, 1.88, 0), Vector3.UP)
	cam.current = true
	return frame


func open(lines: Array, looks: Dictionary) -> void:
	_lines = lines.filter(func(l): return l is Dictionary)
	_looks = looks
	_i = 0
	is_open = true
	visible = true
	_show_line()


func _show_line() -> void:
	if _i >= _lines.size():
		_finish("")
		return
	var l: Dictionary = _lines[_i]
	var who := String(l.get("who", ""))
	var info: Dictionary = _looks.get(who, {})
	_name.text = String(info.get("name", who.capitalize()))
	_text.text = String(l.get("text", ""))
	_text.visible_characters = 0
	_shown = 0.0
	for c in _choices.get_children():
		c.queue_free()
	if who != _who:
		_who = who
		if _figure:
			_figure.queue_free()
			_figure = null
		if info.has("look"):
			_figure = CharacterModel.new(info.look)
			_figure.rotation.y = -PI / 2.0
			_stage.add_child(_figure)


func _process(delta: float) -> void:
	if not is_open:
		return
	_t += delta
	if _figure:
		_figure.animate(0.0, delta)
	var total := _text.get_total_character_count()
	if _text.visible_characters < total:
		_shown += delta * SPEED
		_text.visible_characters = mini(total, int(_shown))
		_more.visible = false
	else:
		var choices: Array = (_lines[_i] as Dictionary).get("choices", []) if _i < _lines.size() else []
		if not choices.is_empty() and _choices.get_child_count() == 0:
			_make_choices(choices)
		_more.visible = choices.is_empty()
		_more.modulate.a = 0.5 + 0.5 * sin(_t * 6.0)


func _make_choices(choices: Array) -> void:
	var list := []
	for c in choices:
		var b := MenuKit.button(String(c[0]))
		b.custom_minimum_size.y = 34
		b.add_theme_font_size_override("font_size", 15)
		var v := String(c[1])
		b.pressed.connect(func(): _finish(v))
		_choices.add_child(b)
		list.append(b)
	MenuKit.chain(list)
	(list[0] as Control).grab_focus()


func _advance() -> void:
	if _choices.get_child_count() > 0:
		return
	if _text.visible_characters < _text.get_total_character_count():
		_text.visible_characters = -1
		_shown = 9999.0
		return
	_i += 1
	_show_line()


func _finish(choice: String) -> void:
	is_open = false
	visible = false
	_who = ""
	finished.emit(choice)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("action") or event.is_action_pressed("attack"):
		_advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _choices.get_child_count() == 0:
		# Passer tout le dialogue.
		_i = _lines.size()
		_show_line()
		get_viewport().set_input_as_handled()
