class_name ClothesMenu
extends CanvasLayer
## Magasin de vêtements, garde-robe, coiffeur et choix du visage : un rayon par ligne.
## Sur chaque ligne, < > changent le modèle, la pastille change la couleur ; le personnage essaie en direct
## (signal preview), et le portrait à droite le montre de près. « Acheter » garde l'article ; en sortant,
## on remet ce qu'on a payé. Garde-robe et visage : rien à payer, < > change tout de suite.
## Navigable à la manette (croix + A), au clavier et au toucher.

signal preview(look: Dictionary)
signal bought(look: Dictionary, price: int)
signal closed

const C := preload("res://scripts/render/palette.gd")
const CLOTHES := preload("res://data/clothes.gd")
const SALON := preload("res://data/salon.gd")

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
var _scroll: ScrollContainer
var _portrait: Portrait
var _card: PanelContainer
var _luck: Button
## Les rayons montrés.
var sections: Array = CLOTHES.SECTIONS
## Rien à payer : < > change tout de suite (garde-robe, visage).
var direct := false
## Choix du visage (menu pause) ou création du personnage (nouvelle partie).
var face_mode := false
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
	# Le menu et le portrait côte à côte, un peu plus bas que le centre : sous la jauge de santé.
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	side.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	side.grow_horizontal = Control.GROW_DIRECTION_END
	side.grow_vertical = Control.GROW_DIRECTION_BOTH
	side.position.x = 24
	side.offset_top += 36
	side.offset_bottom += 36
	add_child(side)
	side.add_child(card)
	_card = card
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
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	box.add_child(_scroll)
	_luck = _button("Au hasard", Color("#efe7f5"), C.INK)
	_luck.custom_minimum_size.x = 110
	_luck.pressed.connect(_shuffle)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	foot.add_child(_luck)
	_close = _button("Sortir de la cabine", Color.WHITE, C.INK)
	_close.pressed.connect(func(): closed.emit())
	_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_close)
	# Le portrait, à droite du menu.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Hud.round_box(Color(C.PAPER, 0.96), 24, 10))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_child(frame)
	_portrait = Portrait.new()
	frame.add_child(_portrait)


func open(shop_name: String, player: Player, owned_items = null) -> void:
	wardrobe_mode = owned_items != null
	items = owned_items if owned_items != null else []
	_hint.text = "< > : tes vêtements" if wardrobe_mode else "< > : modèle · pastille : couleur · prix : acheter"
	_close.text = "C'est bon" if wardrobe_mode else "Sortir de la cabine"
	_show(shop_name, player, CLOTHES.at_home() if wardrobe_mode else CLOTHES.SECTIONS, wardrobe_mode)


## Chez le coiffeur : coupe, couleur, barbe (payants).
func open_salon(shop_name: String, player: Player) -> void:
	wardrobe_mode = false
	_hint.text = "< > : essayer · prix : payer"
	_close.text = "Quitter le fauteuil"
	_show(shop_name, player, SALON.HAIR_SECTIONS, false)


## Choix du visage, gratuit. create : nouvelle partie, les cheveux et la barbe sont offerts aussi.
func open_face(player: Player, create := false) -> void:
	wardrobe_mode = false
	_hint.text = "< > : changer · le coiffeur est sur le Cours des Dragées" if not create else "< > : changer · tu pourras y revenir par le menu pause"
	_close.text = "C'est parti !" if create else "C'est bon"
	_show("Ton personnage" if create else "Ton visage", player, SALON.FACE_SECTIONS + (SALON.HAIR_SECTIONS if create else []), true)


func _show(title: String, player: Player, list: Array, free: bool) -> void:
	sections = list
	direct = free
	face_mode = free and not wardrobe_mode
	bought_items = []
	is_open = true
	visible = true
	_title.text = title
	_luck.visible = direct
	_money_label.visible = not direct
	owned = player.look.duplicate(true)
	_money = player.purse()
	_pick.clear()
	for s: Dictionary in sections:
		_pick[s.id] = _current(owned, s.id)
	_portrait.close = not _is_clothes(sections[0].id)
	_emit_preview()
	_build()


static func _is_clothes(id: String) -> bool:
	return not CLOTHES.section(id).is_empty()


static func _section(id: String) -> Dictionary:
	return CLOTHES.section(id) if _is_clothes(id) else SALON.section(id)


static func _current(look: Dictionary, id: String) -> Array:
	return CLOTHES.current(look, id) if _is_clothes(id) else SALON.current(look, id)


static func _apply(look: Dictionary, id: String, pick: Array) -> Dictionary:
	return CLOTHES.apply(look, id, pick[0], pick[1]) if _is_clothes(id) else SALON.apply(look, id, pick[0])


## Part du prix à payer : la moitié quand la boutique est à soi (étape 37).
var discount := 1.0


func _price(id: String, m: int) -> int:
	return int(ceil((CLOTHES.price(id, m) if _is_clothes(id) else SALON.price(id, m)) * discount))


## L'apparence gardée en sortant.
func result() -> Dictionary:
	return trial() if direct else owned


func _emit_preview() -> void:
	var look := trial()
	if not _is_clothes(sections[0].id):
		look = SALON.bareheaded(look)
	preview.emit(look)
	_portrait.show_look(look, look.has("mask") and _is_clothes(sections[0].id))


## Rayons cadrés de près : le visage, la tête.
func _look_at_row(id: String) -> void:
	_portrait.close = id in ["hat", "glasses", "mask", "neck"] if _is_clothes(id) else id != "body"


func _shuffle() -> void:
	for s: Dictionary in sections:
		if s.id == "mask":
			continue
		if wardrobe_mode:
			_pick[s.id] = choices(s.id).pick_random()
		else:
			_pick[s.id] = [randi() % s.models.size(), 0]
	_emit_preview()
	_build("luck")


func close() -> void:
	is_open = false
	visible = false


## L'apparence essayée : ce qu'on a payé, plus l'article de chaque rayon qu'on regarde.
func trial() -> Dictionary:
	var look := owned.duplicate(true)
	for s: Dictionary in sections:
		if _pick[s.id] != _current(owned, s.id):
			look = _apply(look, s.id, _pick[s.id])
	return look


func _build(focus_key := "") -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_money_label.text = "%d €" % _money
	var refocus: Button = null
	for s: Dictionary in sections:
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
		if not _is_clothes(id):
			text = "%s : %s" % [s.name, text]
		var item := _label(text, 14, C.INK)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.clip_text = true
		item.custom_minimum_size.x = 130 if not direct else 210
		item.tooltip_text = s.name
		# Un nom long s'écrit plus petit : il n'est jamais rogné.
		var letters := 14
		while letters > 10 and item.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.get_theme_font_size("font_size")).x > item.custom_minimum_size.x:
			letters -= 1
			item.add_theme_font_size_override("font_size", letters)
		row.add_child(item)
		var next := _button(">", Color("#efe7f5"), C.INK)
		next.custom_minimum_size.x = 34
		next.set_meta("key", id + ":next")
		next.pressed.connect(func(): _step(id, 1))
		row.add_child(next)
		var tint := Color("#efe7f5")
		if s.get("tint", false):
			tint = Color(model[0]) if model[0] != "" else Color(trial().get("hair", "#63402a"))
		elif not s.colors.is_empty():
			tint = Color(s.colors[pick[1]][1])
		# La pastille de couleur : un appui passe à la teinte suivante.
		var swatch := _button("", tint, C.INK, true)
		swatch.custom_minimum_size.x = 38
		swatch.set_meta("key", id + ":color")
		swatch.tooltip_text = "Couleur"
		swatch.disabled = s.colors.is_empty() or model[0] == "" or wardrobe_mode
		if swatch.disabled and not s.get("tint", false) and (s.colors.is_empty() or model[0] == ""):
			swatch.modulate.a = 0.0
		if swatch.disabled:
			swatch.focus_mode = Control.FOCUS_NONE
		swatch.pressed.connect(func(): _tint(id))
		row.add_child(swatch)
		for b: Button in [prev, next, swatch]:
			b.focus_entered.connect(_look_at_row.bind(id))
			if b.get_meta("key") == focus_key and not b.disabled:
				refocus = b
		if direct:
			continue
		var wearing: bool = pick == _current(owned, id)
		var price := _price(id, pick[0])
		var buy: Button
		if wearing:
			buy = _button("Porté", Color("#efe7f5"), Color(C.INK, 0.6))
			buy.disabled = true
		else:
			buy = _button("Prendre" if price == 0 else "%d €" % price, C.ACCENT, Color.WHITE)
			buy.disabled = _money < price
			buy.pressed.connect(func(): _buy(id))
		buy.set_meta("key", id + ":buy")
		buy.custom_minimum_size.x = 84
		row.add_child(buy)
		buy.focus_entered.connect(_look_at_row.bind(id))
		if buy.get_meta("key") == focus_key and not buy.disabled:
			refocus = buy
	# Tous les rayons si la fenêtre est assez haute, sinon la liste défile.
	_scroll.custom_minimum_size.y = minf(sections.size() * 44.0, get_viewport().get_visible_rect().size.y - 252.0)
	# Le portrait prend la place qui reste à droite du menu.
	var view := get_viewport().get_visible_rect().size
	_portrait.custom_minimum_size = Vector2(clampf(view.x - _card.get_combined_minimum_size().x - 24.0 - 12.0 - 44.0, 150.0, 330.0), minf(440.0, view.y - 130.0))
	if focus_key == "luck":
		refocus = _luck
	if refocus == null:
		refocus = _rows.get_child(0).get_child(2) if focus_key == "" else _close
	var target := refocus
	(func(): if is_instance_valid(target) and target.is_inside_tree(): target.grab_focus()).call_deferred()


## Garde-robe : ce qu'on peut mettre dans un rayon ([modèle, couleur]) : les articles gratuits
## (tête nue, sans lunettes…), ce qu'on a acheté et ce qu'on porte.
func choices(id: String) -> Array:
	var s := _section(id)
	var out: Array = []
	for m in s.models.size():
		if int(s.models[m][2]) == 0:
			out.append([m, 0])
	for it: Array in items:
		if it[0] == id and not out.has([it[1], it[2]]):
			out.append([int(it[1]), int(it[2])])
	var now := _current(owned, id)
	if not out.has(now):
		out.append(now)
	return out


## Rayon id : article suivant (modèle, puis toutes ses couleurs, puis le modèle suivant).
func _step(id: String, dir: int) -> void:
	var s := _section(id)
	var pick: Array = _pick[id]
	if wardrobe_mode:
		var list := choices(id)
		var i := list.find(pick)
		_pick[id] = list[posmod(i + dir, list.size())]
		_emit_preview()
		_build(id + (":next" if dir > 0 else ":prev"))
		return
	_pick[id] = [posmod(pick[0] + dir, s.models.size()), pick[1]]
	_emit_preview()
	_build(id + (":next" if dir > 0 else ":prev"))


## Teinte suivante pour l'article regardé.
func _tint(id: String) -> void:
	var s := _section(id)
	var pick: Array = _pick[id]
	_pick[id] = [pick[0], posmod(pick[1] + 1, s.colors.size())]
	_emit_preview()
	_build(id + ":color")


func _buy(id: String) -> void:
	var pick: Array = _pick[id]
	var price := _price(id, pick[0])
	if direct or _money < price:
		return
	_money -= price
	if _is_clothes(id):
		bought_items.append([id, int(pick[0]), int(pick[1])])
	owned = _apply(owned, id, pick)
	_pick[id] = _current(owned, id)
	bought.emit(owned, price)
	_emit_preview()
	_build(id + ":next")


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, bg: Color, fg: Color, swatch := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size", 14)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.55))
	var normal := Hud.round_box(bg, 12)
	# Une pastille montre sa vraie teinte même quand on ne peut pas la changer.
	var off := Hud.round_box(bg if swatch else bg.lerp(Color("#e6e0ec"), 0.6), 12)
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
