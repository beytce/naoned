class_name TitleScreen
extends CanvasLayer
## Écran titre : la ville tourne doucement derrière, trois emplacements de sauvegarde
## (Continuer / Nouvelle partie), Options, Quitter, et une astuce au hasard.
## Navigable à la manette (haut / bas, A pour valider, B pour revenir).

signal continue_slot(slot: int)
signal new_game(slot: int)
signal options_requested
signal quit_requested

const C := preload("res://scripts/render/palette.gd")
const TIPS := [
	"À la manette, un clic du stick gauche lance la course. Elle tient tant qu'on avance.",
	"Un saut bien placé passe par-dessus un muret ou une haie basse, et permet de grimper sur un banc.",
	"Les témoins appellent la police au bout de 4 secondes : on peut les en empêcher.",
	"Hors de vue de la police, les étoiles finissent par s'éteindre.",
	"Gégé, au garage Clé-de-Douze, rachète les voitures volées. Pas celles du quartier.",
	"Un masque cache le visage pendant un casse. Enlevé hors de vue, il fait perdre deux étoiles.",
	"La nuit, les témoins voient moins bien. Les réverbères, eux, éclairent.",
	"Sous la pluie, on freine plus long.",
	"Le studio de la rue de la Loge garde les armes et le butin à l'abri.",
	"La Fouine, le receleur, n'ouvre que la nuit, derrière les conteneurs des docks.",
	"Changer de tenue en étant recherché, hors de vue, fait perdre une étoile.",
	"Les vélos et trottinettes en libre-service se rangent à n'importe quelle station.",
]

var is_open := false
## Emplacement chargé derrière l'écran titre (Continuer y revient sans recharger).
var loaded_slot := 1
var _main: VBoxContainer
var _slots: VBoxContainer
var _confirm: VBoxContainer
var _slot_title: Label
var _confirm_msg: Label
var _tip: Label
var _mode := "continue"
var _pending := 0
var _first_main: Control
var _continue: Button
var _fresh: Button


func _init() -> void:
	name = "Title"
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	# Bandeau dégradé à gauche : on lit les boutons, la ville reste visible à droite.
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
void fragment() { COLOR = vec4(0.12, 0.1, 0.16, mix(0.62, 0.0, smoothstep(0.25, 0.75, UV.x))); }"""
	shade.material = sm
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	var logo := Label.new()
	logo.text = "Port-Mirabelle"
	logo.add_theme_font_size_override("font_size", 54)
	logo.add_theme_color_override("font_color", Color("#fff4e4"))
	logo.add_theme_color_override("font_outline_color", C.ACCENT)
	logo.add_theme_constant_override("outline_size", 14)
	logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	logo.add_theme_constant_override("shadow_offset_y", 5)
	col.add_child(logo)
	var sub := Label.new()
	sub.text = "Une ville couleur dragée. Pourrie derrière la vitrine."
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color("#fff4e4"))
	col.add_child(sub)
	var card := MenuKit.card()
	card.custom_minimum_size.x = 380
	col.add_child(card)
	var stack := VBoxContainer.new()
	card.add_child(stack)

	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 10)
	stack.add_child(_main)
	var items := []
	var cont := MenuKit.button("Continuer", C.TEAL, Color.WHITE)
	cont.pressed.connect(func(): _show_slots("continue"))
	items.append(cont)
	_continue = cont
	var fresh := MenuKit.button("Nouvelle partie")
	_fresh = fresh
	fresh.pressed.connect(func(): _show_slots("new"))
	items.append(fresh)
	var opts := MenuKit.button("Options")
	opts.pressed.connect(func(): options_requested.emit())
	items.append(opts)
	if not OS.has_feature("web"):
		var quit := MenuKit.button("Quitter")
		quit.pressed.connect(func(): quit_requested.emit())
		items.append(quit)
	for b in items:
		_main.add_child(b)
	MenuKit.chain(items)
	_first_main = cont

	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 10)
	_slots.visible = false
	stack.add_child(_slots)
	_slot_title = MenuKit.title("", 22)
	_slots.add_child(_slot_title)

	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 12)
	_confirm.visible = false
	stack.add_child(_confirm)
	_confirm_msg = MenuKit.note("", 17)
	_confirm_msg.add_theme_color_override("font_color", C.INK)
	_confirm.add_child(_confirm_msg)
	var no := MenuKit.button("Annuler")
	no.pressed.connect(func(): _show_slots("new"))
	var yes := MenuKit.button("Effacer et recommencer", C.ACCENT, Color.WHITE)
	yes.pressed.connect(func(): new_game.emit(_pending))
	_confirm.add_child(no)
	_confirm.add_child(yes)
	MenuKit.chain([no, yes])

	_tip = MenuKit.note("", 14)
	_tip.add_theme_color_override("font_color", Color("#fff4e4"))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tip.custom_minimum_size.x = 380
	col.add_child(_tip)


func open() -> void:
	is_open = true
	visible = true
	_tip.text = "Astuce : " + TIPS[randi() % TIPS.size()]
	_show_main()


func close() -> void:
	is_open = false
	visible = false


func _show_main() -> void:
	_main.visible = true
	_slots.visible = false
	_confirm.visible = false
	# Première fois (aucune partie) : « Continuer » est grisé, on commence par « Nouvelle partie ».
	var any := false
	for n in [1, 2, 3]:
		any = any or not SaveManager.summary(SaveManager.slot_path(n)).is_empty()
	_continue.disabled = not any
	_continue.focus_mode = Control.FOCUS_ALL if any else Control.FOCUS_NONE
	_continue.modulate.a = 1.0 if any else 0.45
	(_first_main if any else _fresh).grab_focus.call_deferred()


## Les trois emplacements, avec ce qu'ils contiennent (argent, heure, date de la sauvegarde).
func _show_slots(mode: String) -> void:
	_mode = mode
	_main.visible = false
	_confirm.visible = false
	_slots.visible = true
	_slot_title.text = "Reprendre quelle partie ?" if mode == "continue" else "Commencer dans quel emplacement ?"
	for c in _slots.get_children():
		if c != _slot_title:
			c.queue_free()
	var list := []
	for n in [1, 2, 3]:
		var info := SaveManager.summary(SaveManager.slot_path(n))
		var text := "Emplacement %d · vide" % n
		if not info.is_empty():
			text = "Emplacement %d · %d € · %s" % [n, int(info.money), _when(info)]
		var b := MenuKit.button(text, C.TEAL if n == loaded_slot and mode == "continue" else Color.WHITE,
			Color.WHITE if n == loaded_slot and mode == "continue" else C.INK)
		b.disabled = mode == "continue" and info.is_empty()
		b.pressed.connect(_pick.bind(n, not info.is_empty()))
		_slots.add_child(b)
		if not b.disabled:
			list.append(b)
	var back := MenuKit.button("Retour")
	back.pressed.connect(_show_main)
	_slots.add_child(back)
	list.append(back)
	MenuKit.chain(list)
	var first: Control = list[0]
	for b in list:
		if b.text.begins_with("Emplacement %d" % loaded_slot):
			first = b
	first.grab_focus.call_deferred()


func _when(info: Dictionary) -> String:
	var h := float(info.get("hour", 9.0))
	var t := "%d h %02d" % [int(h), int(fmod(h, 1.0) * 60.0)]
	var at := int(info.get("saved_at", 0))
	if at > 0:
		var d := Time.get_datetime_dict_from_unix_time(at + int(Time.get_time_zone_from_system().bias) * 60)
		t += " · sauvé le %02d/%02d à %02d h %02d" % [d.day, d.month, d.hour, d.minute]
	return t


func _pick(n: int, used: bool) -> void:
	if _mode == "continue":
		continue_slot.emit(n)
	elif used:
		_pending = n
		_slots.visible = false
		_confirm.visible = true
		_confirm_msg.text = "L'emplacement %d contient déjà une partie. L'effacer pour en commencer une nouvelle ?" % n
		_confirm.get_child(1).grab_focus.call_deferred()
	else:
		new_game.emit(n)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		if _confirm.visible:
			_show_slots("new")
		elif _slots.visible:
			_show_main()
		get_viewport().set_input_as_handled()
