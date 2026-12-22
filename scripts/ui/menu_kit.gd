class_name MenuKit
## Briques communes des menus (écran titre, options, création du personnage) : carte, titre,
## bouton, et « sélecteur » (une ligne « Nom : ◀ valeur ▶ » qu'on change avec gauche / droite).
## Tout se navigue à la manette (haut / bas pour changer de ligne, gauche / droite pour la valeur).

const C := preload("res://scripts/render/palette.gd")


static func card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Hud.round_box(C.PAPER, 24, 22))
	return p


static func title(text: String, size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", C.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func note(text: String, size := 13) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(C.INK, 0.7))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, bg := Color.WHITE, fg := C.INK) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	style(b, bg, fg)
	return b


static func style(b: Button, bg: Color, fg: Color) -> void:
	b.add_theme_font_size_override("font_size", 17)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	var normal := Hud.round_box(bg, 14)
	var focus := Hud.round_box(bg.lerp(C.ACCENT, 0.12), 14)
	focus.border_color = C.ACCENT if bg != C.ACCENT else C.INK
	focus.set_border_width_all(3)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_color_override("font_disabled_color", fg)
	b.add_theme_stylebox_override("focus", focus)


## Ligne à choix : values = [[texte affiché, valeur], …] ; changed(valeur) à chaque changement.
## Gauche / droite (ou clic) font défiler les choix.
static func picker(label: String, values: Array, index: int, changed: Callable) -> Button:
	var b := button("")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.set_meta("i", clampi(index, 0, values.size() - 1))
	var refresh := func() -> void:
		b.text = "%s :   ◀  %s  ▶" % [label, values[b.get_meta("i")][0]]
	refresh.call()
	var step := func(d: int) -> void:
		b.set_meta("i", posmod(int(b.get_meta("i")) + d, values.size()))
		refresh.call()
		changed.call(values[b.get_meta("i")][1])
	b.pressed.connect(func(): step.call(1))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left") or e.is_action_pressed("move_left"):
			step.call(-1)
			b.accept_event()
		elif e.is_action_pressed("ui_right") or e.is_action_pressed("move_right"):
			step.call(1)
			b.accept_event())
	return b


## Curseur 0…1 présenté comme un sélecteur à 11 crans (0 %, 10 %, … 100 %).
static func volume_picker(label: String, value: float, changed: Callable) -> Button:
	var values := []
	for k in 11:
		values.append(["%d %%" % (k * 10), k / 10.0])
	return picker(label, values, roundi(value * 10.0), changed)


## Liste verticale : chaque contrôle renvoie vers le suivant avec haut / bas, en boucle.
static func chain(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		var up: Control = list[posmod(i - 1, list.size())]
		var down: Control = list[(i + 1) % list.size()]
		c.focus_neighbor_top = c.get_path_to(up)
		c.focus_neighbor_bottom = c.get_path_to(down)
		c.focus_neighbor_left = c.get_path_to(c)
		c.focus_neighbor_right = c.get_path_to(c)


## Liste qui défile si elle est trop haute pour l'écran (la ligne choisie à la manette reste visible).
static func scroll(content: Control, max_height: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size.y = max_height
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc
