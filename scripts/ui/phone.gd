class_name Phone
extends CanvasLayer
## Le téléphone (étape 20.7) : messages reçus, contacts à appeler (missions par téléphone),
## réputation auprès des bandes, mission en cours (avec « abandonner »). Le jeu est en pause.
## Ouverture : T, ou clic du stick gauche. B / T : fermer.

signal call_contact(contact: String)
signal abandon
## Étape 37 : faire venir une voiture à soi, poser le repère devant un commerce.
signal call_car(id: String)
signal guide(id: String)
signal guide_heist(id: String)
signal guide_coup(at: Vector2, name: String)
signal closed

const C := preload("res://scripts/render/palette.gd")

var is_open := false
var _body: VBoxContainer
var _title: Label
var _tabs: Array = ["Messages", "Contacts", "Affaires", "Garage", "Réputation", "Mission", "Coups"]
var _tab := 0
var _data := {}


func _init() -> void:
	name = "Telephone"
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(C.INK, 0.3)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	# Le boîtier : un rectangle arrondi sombre, l'écran clair dedans.
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", Hud.round_box(Color("#2f2a3a"), 34, 12))
	shell.size_flags_horizontal = Control.SIZE_SHRINK_END
	shell.size_flags_vertical = Control.SIZE_FILL
	shell.custom_minimum_size = Vector2(300, 0)
	margin.add_child(shell)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", Hud.round_box(C.PAPER, 24, 14))
	shell.add_child(screen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	screen.add_child(col)
	_title = MenuKit.title("", 20)
	col.add_child(_title)
	col.add_child(MenuKit.note("◀ ▶ : changer d'onglet"))
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	var scroll := MenuKit.scroll(_body, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)


## data : {messages: [{name, text}], contacts: [{id, name, offer: bool}], rep: [{name, level, value}],
##         mission: {title, text} ou {}}.
func open(data: Dictionary, tab := 0) -> void:
	_data = data
	_tab = tab
	is_open = true
	visible = true
	_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


func _build() -> void:
	_title.text = "◀  %s  ▶" % _tabs[_tab]
	for c in _body.get_children():
		c.queue_free()
	var focus: Array = []
	match _tab:
		0:
			var msgs: Array = _data.get("messages", [])
			if msgs.is_empty():
				_body.add_child(MenuKit.note("Aucun message."))
			for m: Dictionary in msgs:
				var box := PanelContainer.new()
				box.add_theme_stylebox_override("panel", Hud.round_box(Color("#e6f3f0"), 14, 10))
				var l := Label.new()
				l.text = "%s\n%s" % [m.name, m.text]
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = 240
				l.add_theme_font_size_override("font_size", 14)
				l.add_theme_color_override("font_color", C.INK)
				box.add_child(l)
				_body.add_child(box)
		1:
			var list: Array = _data.get("contacts", [])
			if list.is_empty():
				_body.add_child(MenuKit.note("Personne à appeler pour l'instant."))
			for c: Dictionary in list:
				var b := MenuKit.button("Appeler %s%s" % [c.name, "  ★" if c.get("offer", false) else ""])
				b.add_theme_font_size_override("font_size", 15)
				var id := String(c.id)
				b.pressed.connect(func():
					close()
					call_contact.emit(id))
				_body.add_child(b)
				focus.append(b)
		2:
			_deals(_data.get("money", {}), focus)
		3:
			_garage(_data.get("money", {}), focus)
		4:
			for r: Dictionary in _data.get("rep", []):
				var l := Label.new()
				l.text = "%s : %s" % [r.name, r.level]
				l.add_theme_font_size_override("font_size", 15)
				l.add_theme_color_override("font_color", C.INK)
				_body.add_child(l)
				var bar := ProgressBar.new()
				bar.min_value = -100
				bar.max_value = 100
				bar.value = float(r.value)
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(240, 10)
				var fill := StyleBoxFlat.new()
				fill.bg_color = Color("#5ec4b6") if r.value >= 0 else Color("#d4475a")
				fill.set_corner_radius_all(5)
				var bg := StyleBoxFlat.new()
				bg.bg_color = Color("#eadff0")
				bg.set_corner_radius_all(5)
				bar.add_theme_stylebox_override("fill", fill)
				bar.add_theme_stylebox_override("background", bg)
				_body.add_child(bar)
			_body.add_child(MenuKit.note("Rends service à une bande pour qu'elle t'apprécie. Frappe ses membres et elle t'attaquera à vue."))
		5:
			var m: Dictionary = _data.get("mission", {})
			if m.is_empty():
				_body.add_child(MenuKit.note("Pas de mission en cours. Les contacts marqués ★ en proposent."))
			else:
				_body.add_child(MenuKit.title(String(m.title), 17))
				_body.add_child(MenuKit.note(String(m.text), 15))
				var b := MenuKit.button("Abandonner la mission")
				b.pressed.connect(func():
					close()
					abandon.emit())
				_body.add_child(b)
				focus.append(b)
		6:
			_body.add_child(MenuKit.note("Du plus facile au plus dur. Visite de jour, sans arme ni masque, pour repérer les protections. Choisis un coup : le chemin s'affiche."))
			for c: Dictionary in _data.get("heists", []):
				_line(Hud.heist_text(c), guide_heist.emit.bind(c.id), focus)
				(focus[-1] as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT
			_body.add_child(MenuKit.title("Coups de rue", 15))
			for c: Dictionary in _data.get("coups", []):
				_line("%s\n%s" % [c.name, c.text], guide_coup.emit.bind(c.at, c.name), focus)
				(focus[-1] as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT
	MenuKit.chain(focus)
	if not focus.is_empty():
		# (Une image plus tard : la liste a pris sa taille, elle reste en haut.)
		await get_tree().process_frame
		if is_instance_valid(focus[0]) and (focus[0] as Control).is_inside_tree():
			(focus[0] as Control).grab_focus()


## Titre et fortune, commerces à soi, commerces à vendre (choisir : poser le repère devant).
func _deals(m: Dictionary, focus: Array) -> void:
	_body.add_child(MenuKit.title(String(m.rank), 18))
	_body.add_child(MenuKit.note("Ta fortune : %s%s" % [m.fortune, "\n%s à %s" % [m.next, m.next_at] if m.next != "" else ""], 14))
	_body.add_child(DealMenu.bar(float(m.progress), Color("#d99a2c")))
	if not (m.mine as Array).is_empty():
		_body.add_child(MenuKit.title("À toi : %s par jour" % m.day, 15))
	for pair in [["mine", ""], ["sale", "À vendre"]]:
		if pair[1] != "" and not (m[pair[0]] as Array).is_empty():
			_body.add_child(MenuKit.title(pair[1], 15))
		for b: Dictionary in m[pair[0]]:
			_line("%s\n%s" % [b.name, b.text], guide.emit.bind(b.id), focus)
	_body.add_child(MenuKit.note("Choisis un commerce : le chemin s'affiche sur la carte."))


## Les voitures à soi : en choisir une la fait venir.
func _garage(m: Dictionary, focus: Array) -> void:
	_body.add_child(MenuKit.note("%d voiture%s sur %d places" % [m.cars.size(), "s" if m.cars.size() > 1 else "", m.slots], 14))
	if (m.cars as Array).is_empty():
		_body.add_child(MenuKit.note("Pas encore de voiture à toi. La concession Autos Mirador est à la plage (V sur la carte)."))
	for c: Dictionary in m.cars:
		_line("%s · %s\n%s" % [c.name, c.fee, c.text], call_car.emit.bind(c.id), focus)
	if not (m.cars as Array).is_empty():
		_body.add_child(MenuKit.note("Choisis une voiture : un voiturier l'apporte dans la rue la plus proche."))


func _line(text: String, run: Callable, focus: Array) -> void:
	var b := MenuKit.button(text)
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size.y = 50
	b.pressed.connect(func():
		close()
		run.call())
	_body.add_child(b)
	focus.append(b)


# _input (et pas _unhandled_input) : gauche / droite changent d'onglet même quand un bouton a le focus.
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var handled := true
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("phone") or event.is_action_pressed("menu"):
		close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("page_left"):
		_tab = posmod(_tab - 1, _tabs.size())
		_build()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("page_right"):
		_tab = posmod(_tab + 1, _tabs.size())
		_build()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
