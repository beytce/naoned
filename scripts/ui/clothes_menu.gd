class_name ClothesMenu
extends CanvasLayer
## Magasin de vêtements : un rayon par ligne (haut, pantalon, chaussures, chapeau, lunettes, sac).
## Sur chaque ligne, < > changent le modèle, la pastille change la couleur ; le personnage essaie en direct
## (signal preview). « Acheter » garde l'article ; en sortant, on remet ce qu'on a payé.
## Navigable à la manette (croix + A), au clavier et au toucher.

signal preview(look: Dictionary)
signal bought(look: Dictionary, price: int)
signal closed

const C := preload("res://scripts/render/palette.gd")
const CLOTHES := preload("res://data/clothes.gd")

var is_open := false
## Ce que le joueur a payé (on y revient en sortant).
var owned := {}
## Ce qu'il essaie : rayon → [modèle, couleur].
var _pick := {}
var _money := 0
var _title: Label
var _money_label: Label
var _rows: VBoxContainer
var _close: Button
var _hint: Label
## Garde-robe du studio (étape 19) : seulement ce qu'on a déjà acheté, sans payer.
var wardrobe_mode := false
## Articles possédés : [rayon, modèle, couleur].
var items: Array = []
## Articles achetés pendant cette visite (le jeu les ajoute à la garde-robe).
var bought_items: Array = []


func _init() -> void:
	name = "Vetements"
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	# Pas de voile sur tout l'écran : on veut voir le personnage essayer. Le menu est à gauche, le personnage reste au centre de l'écran.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Hud.round_box(Color(C.PAPER, 0.96), 24, 18))
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.grow_horizontal = Control.GROW_DIRECTION_END
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.position.x = 24
	# Un peu plus bas que le centre : sous la jauge de santé.
	card.offset_top += 36
	card.offset_bottom += 36
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size.x = 340
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = _label("", 24, C.INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_money_label = _label("", 20, C.TEAL.darkened(0.25))
	head.add_child(_money_label)
	_hint = _label("", 12, Color(C.INK, 0.6))
	box.add_child(_hint)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	box.add_child(_rows)
	_close = _button("Sortir de la cabine", Color.WHITE, C.INK)
	_close.pressed.connect(func(): closed.emit())
	box.add_child(_close)


func open(shop_name: String, player: Player, owned_items = null) -> void:
	wardrobe_mode = owned_items != null
	items = owned_items if owned_items != null else []
	bought_items = []
	_hint.text = "< > : tes vêtements · Mettre : les enfiler" if wardrobe_mode else "< > : modèle · pastille : couleur · prix : acheter"
	_close.text = "Fermer l'armoire" if wardrobe_mode else "Sortir de la cabine"
	is_open = true
	visible = true
	_title.text = shop_name
	owned = player.look.duplicate(true)
	_money = player.money
	_pick.clear()
	for s: Dictionary in CLOTHES.SECTIONS:
		_pick[s.id] = CLOTHES.current(owned, s.id)
	_build()


func close() -> void:
	is_open = false
	visible = false


## L'apparence essayée : ce qu'on a payé, plus l'article de chaque rayon qu'on regarde.
func trial() -> Dictionary:
	var look := owned.duplicate(true)
	for s: Dictionary in CLOTHES.SECTIONS:
		if _pick[s.id] != CLOTHES.current(owned, s.id):
			look = CLOTHES.apply(look, s.id, _pick[s.id][0], _pick[s.id][1])
	return look


func _build(focus_key := "") -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_money_label.text = "%d €" % _money
	var refocus: Button = null
	for s: Dictionary in CLOTHES.SECTIONS:
		var id: String = s.id
		var pick: Array = _pick[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_rows.add_child(row)
		var prev := _button("<", Color("#efe7f5"), C.INK)
		prev.custom_minimum_size.x = 34
		prev.set_meta("key", id + ":prev")
		prev.pressed.connect(func(): _step(id, -1))
		row.add_child(prev)
		var model: Array = s.models[pick[0]]
		var text: String = model[1]
		if not s.colors.is_empty() and model[0] != "":
			text += " " + String(s.colors[pick[1]][0])
		var item := _label(text, 14, C.INK)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.clip_text = true
		item.custom_minimum_size.x = 130
		item.tooltip_text = s.name
		row.add_child(item)
		var next := _button(">", Color("#efe7f5"), C.INK)
		next.custom_minimum_size.x = 34
		next.set_meta("key", id + ":next")
		next.pressed.connect(func(): _step(id, 1))
		row.add_child(next)
		# La pastille de couleur : un appui passe à la teinte suivante.
		var swatch := _button("", Color(s.colors[pick[1]][1]) if not s.colors.is_empty() else Color("#efe7f5"), C.INK)
		swatch.custom_minimum_size.x = 38
		swatch.set_meta("key", id + ":color")
		swatch.tooltip_text = "Couleur"
		swatch.disabled = s.colors.is_empty() or model[0] == "" or wardrobe_mode
		if swatch.disabled and (s.colors.is_empty() or model[0] == ""):
			swatch.modulate.a = 0.0
		if swatch.disabled:
			swatch.focus_mode = Control.FOCUS_NONE
		swatch.pressed.connect(func(): _tint(id))
		row.add_child(swatch)
		var wearing: bool = pick == CLOTHES.current(owned, id)
		var price := 0 if wardrobe_mode else CLOTHES.price(id, pick[0])
		var buy: Button
		if wearing:
			buy = _button("Porté", Color("#efe7f5"), Color(C.INK, 0.6))
			buy.disabled = true
		else:
			buy = _button(("Mettre" if wardrobe_mode else ("Prendre" if price == 0 else "%d €" % price)), C.ACCENT, Color.WHITE)
			buy.disabled = _money < price
			buy.pressed.connect(func(): _buy(id))
		buy.set_meta("key", id + ":buy")
		buy.custom_minimum_size.x = 84
		row.add_child(buy)
		for b: Button in [prev, next, swatch, buy]:
			if b.get_meta("key") == focus_key and not b.disabled:
				refocus = b
	if refocus == null:
		refocus = _rows.get_child(0).get_child(2) if focus_key == "" else _close
	var target := refocus
	(func(): if is_instance_valid(target) and target.is_inside_tree(): target.grab_focus()).call_deferred()


## Garde-robe : ce qu'on peut mettre dans un rayon ([modèle, couleur]) : les articles gratuits
## (tête nue, sans lunettes…), ce qu'on a acheté et ce qu'on porte.
func choices(id: String) -> Array:
	var s := CLOTHES.section(id)
	var out: Array = []
	for m in s.models.size():
		if int(s.models[m][2]) == 0:
			out.append([m, 0])
	for it: Array in items:
		if it[0] == id and not out.has([it[1], it[2]]):
			out.append([int(it[1]), int(it[2])])
	var now := CLOTHES.current(owned, id)
	if not out.has(now):
		out.append(now)
	return out


## Rayon id : article suivant (modèle, puis toutes ses couleurs, puis le modèle suivant).
func _step(id: String, dir: int) -> void:
	var s := CLOTHES.section(id)
	var pick: Array = _pick[id]
	if wardrobe_mode:
		var list := choices(id)
		var i := list.find(pick)
		_pick[id] = list[posmod(i + dir, list.size())]
		preview.emit(trial())
		_build(id + (":next" if dir > 0 else ":prev"))
		return
	_pick[id] = [posmod(pick[0] + dir, s.models.size()), pick[1]]
	preview.emit(trial())
	_build(id + (":next" if dir > 0 else ":prev"))


## Teinte suivante pour l'article regardé.
func _tint(id: String) -> void:
	var s := CLOTHES.section(id)
	var pick: Array = _pick[id]
	_pick[id] = [pick[0], posmod(pick[1] + 1, s.colors.size())]
	preview.emit(trial())
	_build(id + ":color")


func _buy(id: String) -> void:
	var pick: Array = _pick[id]
	var price := 0 if wardrobe_mode else CLOTHES.price(id, pick[0])
	if _money < price:
		return
	_money -= price
	if not wardrobe_mode:
		bought_items.append([id, int(pick[0]), int(pick[1])])
	owned = CLOTHES.apply(owned, id, pick[0], pick[1])
	_pick[id] = CLOTHES.current(owned, id)
	bought.emit(owned, price)
	preview.emit(trial())
	_build(id + ":next")


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size", 14)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.55))
	var normal := Hud.round_box(bg, 12)
	var off := Hud.round_box(bg.lerp(Color("#e6e0ec"), 0.6), 12)
	var focus := Hud.round_box(bg, 12)
	focus.border_color = C.INK if bg == C.ACCENT else C.ACCENT
	focus.set_border_width_all(3)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", focus)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu")):
		closed.emit()
		get_viewport().set_input_as_handled()
