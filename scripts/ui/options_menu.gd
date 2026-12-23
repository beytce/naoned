class_name OptionsMenu
extends CanvasLayer
## Options (depuis l'écran titre ou le menu pause) : volumes de la musique, des effets et de
## l'ambiance, façon de conduire, recul de la caméra, vibrations, course, taille du texte,
## qualité. Tout est gardé dans user://settings.cfg (Settings).

signal closed
signal quality_chosen(level: int)

const C := preload("res://scripts/render/palette.gd")

var is_open := false
var _first: Control
var _items: Array = []


func _init() -> void:
	name = "Options"
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(C.INK, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := MenuKit.card()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size.x = 420
	panel.add_child(box)
	box.add_child(MenuKit.title("Options", 26))
	var on_off := [["oui", true], ["non", false]]
	for b in Settings.BUSES:
		_items.append(MenuKit.volume_picker(b, Settings.volume[b], func(v: float) -> void:
			Settings.volume[b] = v
			Settings.apply_audio()))
	_items.append(MenuKit.picker("Conduite", [["le stick montre où aller", "point"], ["gauche / droite, comme un volant", "wheel"]],
		0 if Settings.steering == "point" else 1, func(v: String) -> void: Settings.steering = v))
	# (Le même réglage que le stick droit et la molette en jeu : on montre le cran le plus proche.)
	var steps := [0.85, 1.0, 1.3, 1.7, 2.4]
	var nearest := 0
	for i in steps.size():
		if absf(steps[i] - Settings.cam_zoom) < absf(steps[nearest] - Settings.cam_zoom):
			nearest = i
	_items.append(MenuKit.picker("Zoom de la vue", [["tout près", 0.85], ["normal", 1.0], ["large", 1.3], ["loin", 1.7], ["très loin", 2.4]],
		nearest, func(v: float) -> void: Settings.cam_zoom = v))
	_items.append(MenuKit.picker("La vue, à pied", [["glisse vers où tu vas", true], ["reste centrée", false]], 0 if Settings.cam_ahead else 1,
		func(v: bool) -> void: Settings.cam_ahead = v))
	_items.append(MenuKit.picker("Flou maquette", [["aucun", 0.0], ["léger", 0.5], ["normal", 1.0], ["fort", 1.5]],
		[0.0, 0.5, 1.0, 1.5].find(Settings.blur) if [0.0, 0.5, 1.0, 1.5].has(Settings.blur) else 2,
		func(v: float) -> void: Settings.blur = v))
	_items.append(MenuKit.picker("Vibrations de la manette", on_off, 0 if Settings.rumble else 1,
		func(v: bool) -> void:
			Settings.rumble = v
			Controls.rumble(0.4, 0.4, 0.2)))
	_items.append(MenuKit.picker("Courir (clavier)", [["en maintenant la touche", "hold"], ["un appui pour courir", "toggle"]],
		0 if Settings.run_mode == "hold" else 1, func(v: String) -> void: Settings.run_mode = v))
	_items.append(MenuKit.picker("Taille du texte", [["normale", 1.0], ["grande", 1.2], ["très grande", 1.4]],
		[1.0, 1.2, 1.4].find(Settings.text_scale) if [1.0, 1.2, 1.4].has(Settings.text_scale) else 0,
		func(v: float) -> void:
			Settings.text_scale = v
			get_tree().root.size_changed.emit()))
	_items.append(MenuKit.picker("Qualité", [["automatique", -1], ["haute", 2], ["moyenne", 1], ["basse", 0]],
		[-1, 2, 1, 0].find(Settings.quality), func(v: int) -> void:
			Settings.quality = v
			quality_chosen.emit(v)))
	_items.append(MenuKit.picker("Images par seconde", [["cachées", false], ["affichées", true]], 1 if Settings.show_fps else 0,
		func(v: bool) -> void: Settings.show_fps = v))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	for it in _items:
		it.custom_minimum_size.y = 38
		it.add_theme_font_size_override("font_size", 15)
		list.add_child(it)
	var view := get_viewport().get_visible_rect().size / get_tree().root.content_scale_factor
	box.add_child(MenuKit.scroll(list, clampf(view.y - 200.0, 200.0, 480.0)))
	var back := MenuKit.button("Retour", C.TEAL, Color.WHITE)
	back.pressed.connect(close)
	box.add_child(back)
	_items.append(back)
	box.add_child(MenuKit.note("Haut / bas : choisir une ligne · Gauche / droite : changer"))
	MenuKit.chain(_items)
	_first = _items[0]


func open() -> void:
	is_open = true
	visible = true
	_first.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Settings.save_settings()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu")):
		close()
		get_viewport().set_input_as_handled()
