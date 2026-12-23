class_name DealMenu
extends CanvasLayer
## Menu des affaires (étape 37) : commerces, concession, carrosserie. Une page est une description (rendue par
## une fonction qu'on rappelle après chaque action) ; le menu ne connaît ni les prix ni les règles.
## page : {title, sub, rows, car: [modèle, couleur] ou absent, back: Callable (page d'avant) ou absent}
## ligne : {k: "btn"|"note"|"bar"|"pick", key, text, sub, right, off, run, car, value, values, index, changed}
## Navigable à la manette (croix + bouton du bas), au clavier et à la souris, comme les autres menus.

signal closed

const C := preload("res://scripts/render/palette.gd")

var is_open := false
var _build: Callable
var _page := {}
var _title: Label
var _money: Label
var _sub: Label
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _said: Label
var _close: Button
var _car: CarPreview
var _list: Array = []


func _init() -> void:
	name = "Affaires"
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
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Hud.round_box(C.PAPER, 24, 20))
	center.add_child(card)
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 18)
	card.add_child(side)
	_car = CarPreview.new()
	side.add_child(_car)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size.x = 440
	side.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = MenuKit.title("", 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(_title)
	_money = MenuKit.title("", 17)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money.add_theme_color_override("font_color", C.TEAL.darkened(0.25))
	head.add_child(_money)
	_sub = MenuKit.note("", 14)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sub.custom_minimum_size.x = 440
	box.add_child(_sub)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 7)
	_scroll = MenuKit.scroll(_rows, 300)
	box.add_child(_scroll)
	_said = MenuKit.note("", 15)
	_said.add_theme_color_override("font_color", C.ACCENT.darkened(0.15))
	box.add_child(_said)
	_close = MenuKit.button("Fermer")
	_close.pressed.connect(_back)
	box.add_child(_close)


## build() → la page (voir en tête). purse : [argent propre, argent sale], relu à chaque fois.
func open(build: Callable) -> void:
	_build = build
	is_open = true
	visible = true
	_said.text = ""
	refresh("")


func close() -> void:
	is_open = false
	visible = false


## Change de page (la même fenêtre).
func go(build: Callable) -> void:
	_build = build
	_said.text = ""
	refresh("")


## Une phrase en bas du menu (achat fait, refus…).
func say(text: String) -> void:
	_said.text = text


func refresh(keep = null) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = keep if keep is String else (focused.get_meta("key", "") if focused else "")
	_page = _build.call()
	_title.text = _page.title
	_money.text = _page.get("money", "")
	_sub.text = _page.get("sub", "")
	_sub.visible = _sub.text != ""
	_close.text = "Retour" if _page.has("back") else "Fermer"
	_car.visible = _page.has("car")
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_list = []
	for r: Dictionary in _page.rows:
		_add_row(r)
	var view := get_viewport().get_visible_rect().size / get_tree().root.content_scale_factor
	_scroll.custom_minimum_size.y = clampf(_rows.get_combined_minimum_size().y + 6.0, 60.0, clampf(view.y - 250.0, 150.0, 380.0))
	if _page.has("car"):
		_car.show_car(_page.car[0], Color(String(_page.car[1])))
	_list.append(_close)
	MenuKit.chain(_list)
	var target: Control = _list[0]
	for b: Control in _list:
		if key != "" and b.get_meta("key", "") == key:
			target = b
	# (Tout de suite : le bouton qui avait la main vient d'être retiré.)
	target.grab_focus()


func _add_row(r: Dictionary) -> void:
	match String(r.get("k", "btn")):
		"note":
			var n := MenuKit.note(r.text, 14)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_rows.add_child(n)
		"bar":
			var n := MenuKit.note(r.text, 14)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_rows.add_child(n)
			_rows.add_child(bar(float(r.value), Color(String(r.get("color", "#5ec4b6")))))
		"pick":
			var p := MenuKit.picker(r.text, r.values, r.index, r.changed)
			p.set_meta("key", r.get("key", r.text))
			_rows.add_child(p)
			_list.append(p)
		_:
			var b := _button(r)
			_rows.add_child(b)
			_list.append(b)


static func bar(value: float, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size.y = 12
	for pair in [["fill", color], ["background", Color(C.INK, 0.14)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = pair[1]
		s.set_corner_radius_all(6)
		b.add_theme_stylebox_override(pair[0], s)
	return b


## Un bouton large : ce que c'est à gauche (et une ligne en petit), le prix à droite.
func _button(r: Dictionary) -> Button:
	var off: bool = r.get("off", false)
	var b := MenuKit.button("", Color("#efe7f5") if off else Color.WHITE)
	b.set_meta("key", r.get("key", r.text))
	b.custom_minimum_size.y = 56 if r.get("sub", "") != "" else 44
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 16
	line.offset_right = -16
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(col)
	var ink := Color(C.INK, 0.5 if off else 1.0)
	col.add_child(_text(r.text, 17, ink))
	if r.get("sub", "") != "":
		var s := _text(r.sub, 13, Color(ink, ink.a * 0.7))
		s.clip_text = true
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(s)
	if r.get("right", "") != "":
		var p := _text(r.right, 17, Color(C.INK, 0.45) if off else C.ACCENT.darkened(0.1))
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(p)
	b.pressed.connect(func():
		if off:
			# Un refus s'explique (le bouton gris reste choisissable à la manette).
			say(r.get("why", ""))
		elif r.has("run"):
			(r.run as Callable).call())
	if r.has("car"):
		b.focus_entered.connect(func(): _car.show_car(r.car[0], Color(String(r.car[1]))))
	return b


static func _text(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _back() -> void:
	if _page.has("back"):
		go(_page.back)
	else:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu")):
		get_viewport().set_input_as_handled()
		_back()
