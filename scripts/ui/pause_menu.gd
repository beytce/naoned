class_name PauseMenu
extends CanvasLayer
## Menu pause : reprendre, qualité graphique, nouvelle partie (avec confirmation).
## Entièrement navigable à la manette (croix directionnelle + A), au clavier et au toucher.

signal resumed
signal open_requested
signal restart_confirmed
signal outfit_requested
signal face_requested
signal options_requested
signal title_requested

const C := preload("res://scripts/render/palette.gd")

var _panel: PanelContainer
var _confirm: PanelContainer
var _resume: Button
var _no: Button
var is_open := false
## Bloqué pendant l'écran titre, la création du personnage et les options (ils gèrent leurs touches).
var locked := false


func _init() -> void:
	name = "Menu"
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(C.INK, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = _card()
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size.x = 300
	_panel.add_child(box)
	box.add_child(_title("Pause"))
	_resume = _button("Reprendre", C.TEAL, Color.WHITE)
	_resume.pressed.connect(func(): resumed.emit())
	box.add_child(_resume)
	var wear := _button("Changer de tenue", Color.WHITE, C.INK)
	wear.pressed.connect(func(): outfit_requested.emit())
	box.add_child(wear)
	var face := _button("Changer de visage", Color.WHITE, C.INK)
	face.pressed.connect(func(): face_requested.emit())
	box.add_child(face)
	var opts := _button("Options", Color.WHITE, C.INK)
	opts.pressed.connect(func(): options_requested.emit())
	box.add_child(opts)
	var restart := _button("Recommencer cette partie", Color.WHITE, C.INK)
	restart.pressed.connect(_ask_confirm)
	box.add_child(restart)
	var title := _button("Écran titre", Color.WHITE, C.INK)
	title.pressed.connect(func(): title_requested.emit())
	box.add_child(title)
	MenuKit.chain([_resume, opts, restart, title])
	var note := Label.new()
	note.text = "La partie se sauvegarde toute seule."
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(C.INK, 0.7))
	box.add_child(note)

	_confirm = _card()
	_confirm.visible = false
	center.add_child(_confirm)
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 14)
	cbox.custom_minimum_size.x = 300
	_confirm.add_child(cbox)
	var msg := Label.new()
	msg.text = "Effacer cette partie et recommencer à l'arrêt de bus ?"
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", C.INK)
	cbox.add_child(msg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	cbox.add_child(row)
	_no = _button("Annuler", Color.WHITE, C.INK)
	_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no.pressed.connect(_close_confirm)
	row.add_child(_no)
	var yes := _button("Recommencer", C.ACCENT, Color.WHITE)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func(): restart_confirmed.emit())
	row.add_child(yes)


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var s := Hud.round_box(C.PAPER, 24, 22)
	p.add_theme_stylebox_override("panel", s)
	return p


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", C.INK)
	return l


func _button(text: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	_style(b, bg, fg)
	return b


func _style(b: Button, bg: Color, fg: Color) -> void:
	b.add_theme_font_size_override("font_size", 17)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	var normal := Hud.round_box(bg, 14)
	var focus := Hud.round_box(bg, 14)
	focus.border_color = C.ACCENT if bg != C.ACCENT else C.INK
	focus.set_border_width_all(3)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("focus", focus)


func open() -> void:
	is_open = true
	visible = true
	_panel.visible = true
	_confirm.visible = false
	_resume.grab_focus()


func close() -> void:
	is_open = false
	visible = false


func _ask_confirm() -> void:
	_panel.visible = false
	_confirm.visible = true
	_no.grab_focus()


func _close_confirm() -> void:
	_confirm.visible = false
	_panel.visible = true
	_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if locked:
		return
	# Le menu marche même quand le jeu est en pause.
	if event.is_action_pressed("menu"):
		if is_open:
			resumed.emit()
		else:
			open_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if is_open and event.is_action_pressed("ui_cancel"):
		if _confirm.visible:
			_close_confirm()
		else:
			resumed.emit()
		get_viewport().set_input_as_handled()
