class_name ShopMenu
extends CanvasLayer
## Boutique de l'armurerie : acheter une arme ou des munitions. Sert aussi au guichet de la
## consigne du commissariat (mode "impound") : racheter ses armes confisquées.
## Navigable à la manette (croix + A), au clavier et au toucher, comme le menu pause.

signal closed
signal buy(id: String, ammo: bool)
signal reclaim(id: String)
## Receleur (étape 17) : écouler le butin, acheter un outil.
signal sell_loot
signal buy_tip(site: String, tip: String)
signal buy_tool(id: String)
## Contrebande (étape 22) : écouler les caisses ; offre du receleur {count, pay, parts}.
signal sell_crates
var crates := {}
## Truffes en poche (étape 23) : {grams, pay}.
signal sell_truffles
var truffles := {}
## Coffre-fort du studio (étape 19) : id = une arme ou "loot" ; store = ranger (sinon reprendre).
signal stash(id: String, store: bool)
## Dans le bus (étape 22) : aller tout droit à un arrêt (rang dans la liste du sens).
signal ride(index: int)

const C := preload("res://scripts/render/palette.gd")
const W := preload("res://data/weapons.gd")

## Les casses (tuyaux de La Fouine), et le coup choisi dans sa liste.
var heists: Heists
var tip_site := 0
var is_open := false
## "weapons" (armurerie) ou "impound" (consigne).
var mode := "weapons"
## La consigne : {weapons: [id], ammo: {id: balles}, time: secondes}.
var impound := {}
const RULES := preload("res://data/rules.gd")
var _title: Label
var _money: Label
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _close: Button


func _init() -> void:
	name = "Boutique"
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
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size.x = 420
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = _label("", 26, C.INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_money = _label("", 20, C.TEAL.darkened(0.25))
	head.add_child(_money)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_close = _button("Fermer", Color.WHITE, C.INK)
	_close.pressed.connect(func(): closed.emit())
	box.add_child(_close)


func open(shop_name: String, player: Player, shop_mode := "weapons", held := {}) -> void:
	mode = shop_mode
	impound = held
	is_open = true
	visible = true
	_title.text = shop_name
	refresh(player)
	var first := _first_enabled()
	(first if first else _close).grab_focus()


func close() -> void:
	is_open = false
	visible = false


## Remet la liste à jour (après un achat).
func refresh(player: Player) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focus_key: String = focused.get_meta("key", "") if focused else ""
	_money.text = ("%d €" % player.money) + (" + %d € sales" % player.dirty if player.dirty > 0 else "")
	for c in _rows.get_children():
		c.queue_free()
	var view := get_viewport().get_visible_rect().size / get_tree().root.content_scale_factor
	_scroll.custom_minimum_size.y = clampf(view.y - 190, 160, 430)
	var refocus: Button = null
	var after_focus := false
	var next_enabled: Button = null
	if mode == "fence":
		_fence_rows(player)
		var first := _first_enabled()
		var keep := _find_key(focus_key)
		(keep if keep else (first if first else _close)).call_deferred("grab_focus")
		return
	if mode == "safe":
		_safe_rows(player)
		var keep := _find_key(focus_key)
		var first := _first_enabled()
		(keep if keep else (first if first else _close)).call_deferred("grab_focus")
		return
	if mode == "bus":
		_bus_rows()
		var first := _first_enabled()
		(first if first else _close).call_deferred("grab_focus")
		return
	if mode == "impound":
		_impound_rows(player)
		var first := _first_enabled()
		(first if first else _close).call_deferred("grab_focus")
		return
	for id: String in W.ORDER:
		var w: Dictionary = W.WEAPONS[id]
		if w.price <= 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		row.add_child(text)
		text.add_child(_label(w.name, 18, C.INK))
		var about := _label(w.get("about", ""), 13, Color(C.INK, 0.65))
		text.add_child(about)
		var b: Button
		if not player.owns(id):
			b = _button("Acheter · %d €" % w.price, C.ACCENT, Color.WHITE)
			b.disabled = not player.can_pay(w.price)
			b.pressed.connect(func(): buy.emit(id, false))
			b.set_meta("key", id)
		elif Combat.uses_ammo(w):
			b = _button("+%d %s · %d €  (%d)" % [w.ammo_pack, Combat.ammo_unit(w), ammo_cost(w), player.ammo.get(id, 0)], C.TEAL, Color.WHITE)
			b.disabled = not player.can_pay(ammo_cost(w))
			b.pressed.connect(func(): buy.emit(id, true))
			b.set_meta("key", id + ":ammo")
		else:
			b = _button("Acheté", Color("#efe7f5"), Color(C.INK, 0.6))
			b.disabled = true
		b.custom_minimum_size.x = 190
		row.add_child(b)
		var key: String = b.get_meta("key", "")
		if key != "" and (key == focus_key or key == focus_key + ":ammo"):
			refocus = b
		if after_focus and next_enabled == null and not b.disabled:
			next_enabled = b
		if id == focus_key:
			after_focus = true
	if refocus == null and focus_key != "":
		# L'article qu'on vient d'acheter n'est plus achetable : on passe au suivant.
		refocus = next_enabled if next_enabled else _first_enabled_in(_rows)
	if refocus:
		refocus.call_deferred("grab_focus")
	elif focus_key != "":
		_close.call_deferred("grab_focus")


## Coffre-fort : ce qu'on porte (à ranger) et ce qui est rangé (à reprendre). impound = le coffre.
func _safe_rows(player: Player) -> void:
	_rows.add_child(_label("Ce qui est rangé ici ne se perd jamais, même si tu es arrêté ou mis K.-O.", 14, Color(C.INK, 0.7)))
	var stored: Dictionary = impound.get("weapons", {})
	var line := func(title: String, about: String, text: String, enabled: bool, key: String, cb: Callable, bg: Color) -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		col.add_child(_label(title, 18, C.INK))
		if about != "":
			col.add_child(_label(about, 13, Color(C.INK, 0.65)))
		var b := _button(text, bg, Color.WHITE)
		b.disabled = not enabled
		b.custom_minimum_size.x = 170
		b.set_meta("key", key)
		b.pressed.connect(cb)
		row.add_child(b)
	for id: String in W.ORDER:
		if id == "fists":
			continue
		var w: Dictionary = W.WEAPONS[id]
		var bullets := (" · %d " + Combat.ammo_unit(w)) if Combat.uses_ammo(w) else ""
		if player.owns(id):
			line.call(w.name, ("Sur toi" + bullets % int(player.ammo.get(id, 0))) if bullets != "" else "Sur toi",
				"Ranger", true, id, func(): stash.emit(id, true), C.TEAL)
		if stored.has(id):
			line.call(w.name, ("Dans le coffre" + bullets % int(stored[id])) if bullets != "" else "Dans le coffre",
				"Prendre", true, id + ":take", func(): stash.emit(id, false), C.ACCENT)
	var loot := player.loot_total()
	var kept := 0
	for k in ["jewels", "cash", "gold"]:
		kept += int(impound.get("loot", {}).get(k, 0))
	line.call("Butin des casses", "Dans ton sac : %d € · dans le coffre : %d €" % [loot, kept],
		"Ranger le sac", loot > 0, "loot", func(): stash.emit("loot", true), C.TEAL)
	line.call("", "", "Reprendre le butin", kept > 0 and player.bag_room() > 0, "loot:take",
		func(): stash.emit("loot", false), C.ACCENT)
	var hoard := int(impound.get("dirty", 0))
	line.call("Argent sale", "Sur toi : %d € · dans le coffre : %d €" % [player.dirty, hoard],
		"Tout ranger", player.dirty > 0, "dirty", func(): stash.emit("dirty", true), C.TEAL)
	line.call("", "", "Tout reprendre", hoard > 0, "dirty:take", func(): stash.emit("dirty", false), C.ACCENT)


## Plan de la ligne : les arrêts à venir. impound = {stops: [{index, name, time}]}.
func _bus_rows() -> void:
	_rows.add_child(_label("Où veux-tu descendre ? Le trajet passe d'un coup.", 14, Color(C.INK, 0.7)))
	for s: Dictionary in impound.get("stops", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)
		var name := _label(s.name, 18, C.INK)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var b := _button("Y aller", C.TEAL, Color.WHITE)
		b.custom_minimum_size.x = 150
		b.set_meta("key", "stop%d" % int(s.index))
		b.pressed.connect(func(): ride.emit(int(s.index)))
		row.add_child(b)


## Prix du rachat d'une arme à la consigne.
static func reclaim_price(id: String) -> int:
	return int(round(float(W.WEAPONS[id].price) * RULES.IMPOUND_SHARE))


func _impound_rows(player: Player) -> void:
	var minutes := ceili(float(impound.get("time", 0.0)) / 60.0)
	_rows.add_child(_label("Tes armes confisquées. Elles seront détruites dans %d min." % minutes if not impound.is_empty()
		else "Rien à la consigne à ton nom.", 14, Color(C.INK, 0.7)))
	for id: String in impound.get("weapons", []):
		var w: Dictionary = W.WEAPONS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)
		var name := _label(w.name, 18, C.INK)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var price := reclaim_price(id)
		var b := _button("Reprendre · %d €" % price, C.ACCENT, Color.WHITE)
		b.disabled = not player.can_pay(price)
		b.pressed.connect(func(): reclaim.emit(id))
		b.custom_minimum_size.x = 190
		row.add_child(b)


## Munitions : moitié prix quand l'armurerie est à soi (étape 37).
var ammo_share := 1.0


func ammo_cost(w: Dictionary) -> int:
	return int(ceil(float(w.ammo_price) * ammo_share))


## Ce que le receleur paie pour le butin (60 %).
static func fence_price(player: Player) -> int:
	return int(round(float(player.loot_total()) * RULES.FENCE_SHARE))


func _fence_rows(player: Player) -> void:
	var total := player.loot_total()
	_rows.add_child(_label("« Je prends tout, je paie cash. Soixante pour cent, c'est le tarif. »", 14, Color(C.INK, 0.7)))
	var parts := []
	for pair in [["jewels", "bijoux"], ["cash", "billets marqués"], ["gold", "lingots"]]:
		if int(player.loot[pair[0]]) > 0:
			parts.append("%s %d €" % [pair[1], int(player.loot[pair[0]])])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_rows.add_child(row)
	var what := _label("Butin : " + (", ".join(parts) if not parts.is_empty() else "rien"), 16, C.INK)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 200
	row.add_child(what)
	var sell := _button("Écouler · %d €" % fence_price(player), C.ACCENT, Color.WHITE)
	sell.disabled = total <= 0
	sell.custom_minimum_size.x = 190
	sell.set_meta("key", "sell")
	sell.pressed.connect(func(): sell_loot.emit())
	row.add_child(sell)
	_crate_row()
	_truffles_row()
	_rows.add_child(_label("Outils", 18, C.INK))
	var about := {"crowbar": "Force les portes fermées (entrée la nuit, porte du personnel).",
		"drill": "Perce la porte d'un coffre de banque. Bruyante, elle se coince parfois.",
		"picks": "Ouvrent une serrure sans un bruit, si ta main est sûre.",
		"cutter": "Découpe une vitrine, même blindée, sans la briser.",
		"charge": "Fait sauter la porte d'un coffre en un instant. Toute la ville l'entend. Une seule fois.",
		"scope": "Pour trouver la combinaison d'un coffre à l'oreille, en silence.",
		"big_bag": "Contient bien plus de butin (%d € au lieu de %d €)." % [RULES.BIG_BAG_CAP, RULES.BAG_CAP]}
	for id: String in RULES.TOOLS:
		var t: Array = RULES.TOOLS[id]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		_rows.add_child(r)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		r.add_child(text)
		text.add_child(_label(t[0], 18, C.INK))
		text.add_child(_label(about[id], 13, Color(C.INK, 0.65)))
		var b: Button
		if player.tools.has(id):
			b = _button("Acheté", Color("#efe7f5"), Color(C.INK, 0.6))
			b.disabled = true
		else:
			b = _button("Acheter · %d €" % int(t[1]), C.TEAL, Color.WHITE)
			b.disabled = not player.can_pay(int(t[1]))
			b.pressed.connect(func(): buy_tool.emit(id))
			b.set_meta("key", id)
		b.custom_minimum_size.x = 190
		r.add_child(b)
	_tip_rows(player)


## Coups de pouce pour un casse (étape 38) : un choix du coup, puis le plan, les rondes, le code.
func _tip_rows(player: Player) -> void:
	if heists == null:
		return
	var D := preload("res://data/heists.gd")
	_rows.add_child(_label("Tuyaux", 18, C.INK))
	var id: String = D.ORDER[tip_site]
	var site: Dictionary = heists.sites[id]
	var pick := _button("◀  %s %s  ▶" % [Hud.pips(int(site.level)), String(site.it.def.name)], Color.WHITE, C.INK)
	pick.set_meta("key", "tip_site")
	pick.pressed.connect(func():
		tip_site = (tip_site + 1) % D.ORDER.size()
		refresh(player))
	_rows.add_child(pick)
	for tip: String in D.TIPS:
		var t: Array = D.TIPS[tip]
		var price := heists.tip_price(site, tip)
		var owned := heists.has_tip(site, tip)
		if price < 0 and not owned:
			continue
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		_rows.add_child(r)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		r.add_child(text)
		text.add_child(_label(t[0], 17, C.INK))
		var about := _label(t[2], 13, Color(C.INK, 0.65))
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size.x = 200
		text.add_child(about)
		var b := _button("Acheté" if owned else "Acheter · %d €" % price, Color("#efe7f5") if owned else C.TEAL, Color(C.INK, 0.6) if owned else Color.WHITE)
		b.disabled = owned or not player.can_pay(price)
		b.custom_minimum_size.x = 170
		b.set_meta("key", "tip:" + tip)
		b.pressed.connect(func(): buy_tip.emit(id, tip))
		r.add_child(b)


## Contrebande : les caisses que l'on porte, ou garées tout près.
func _crate_row() -> void:
	var goods: Dictionary = preload("res://data/contraband.gd").GOODS
	var parts := []
	for g: String in crates.get("parts", {}):
		parts.append("%d × %s" % [crates.parts[g], goods[g].name])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_rows.add_child(row)
	var what := _label("Contrebande : " + (", ".join(parts) if not parts.is_empty() else "rien (gare ton véhicule chargé ici, ou un bateau au quai le plus proche)"), 16 if not parts.is_empty() else 13, C.INK)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 200
	row.add_child(what)
	var b := _button("Écouler · %d €" % int(crates.get("pay", 0)), C.ACCENT, Color.WHITE)
	b.disabled = int(crates.get("count", 0)) == 0
	b.custom_minimum_size.x = 190
	b.set_meta("key", "crates")
	b.pressed.connect(func(): sell_crates.emit())
	row.add_child(b)


## Les truffes : La Fouine les prend, moins cher que le courtier du village.
func _truffles_row() -> void:
	if int(truffles.get("grams", 0)) <= 0:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_rows.add_child(row)
	var what := _label("Truffes : %d g (mieux payées au village, le matin)" % int(truffles.grams), 16, C.INK)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 200
	row.add_child(what)
	var b := _button("Écouler · %d €" % int(truffles.pay), C.ACCENT, Color.WHITE)
	b.custom_minimum_size.x = 190
	b.set_meta("key", "truffles")
	b.pressed.connect(func(): sell_truffles.emit())
	row.add_child(b)


func _find_key(key: String) -> Button:
	if key == "":
		return null
	for row in _rows.get_children():
		if row.is_queued_for_deletion():
			continue
		for c in row.get_children():
			if c is Button and not c.disabled and c.get_meta("key", "") == key:
				return c
	return null


func _first_enabled() -> Button:
	return _first_enabled_in(_rows)


func _first_enabled_in(rows: Node) -> Button:
	for row in rows.get_children():
		if row.is_queued_for_deletion():
			continue
		for c in row.get_children():
			if c is Button and not c.disabled:
				return c
	return null


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 15)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.55))
	var normal := Hud.round_box(bg, 14)
	var off := Hud.round_box(bg.lerp(Color("#e6e0ec"), 0.6), 14)
	var focus := Hud.round_box(bg, 14)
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
