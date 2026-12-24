class_name Hud
extends CanvasLayer
## Interface à l'écran : messages, aide contextuelle, bulles de dialogue, aide des commandes.
## Disposition de l'étape 35 : cœurs, jauge et croix des raccourcis en haut à gauche ; arme, argent, heure et
## étoiles en haut à droite ; plan rond en bas à droite ; aides en pastilles noires en bas au centre.

const C := preload("res://scripts/render/palette.gd")
## Plaque de l'interface de jeu : bois presque noir, texte crème, touches d'ocre et de terre cuite.
const PLATE := Color("#2a2029")
const CREAM := Color("#f6e8cf")
const OCHRE := Color("#e9b45a")
const CLAY := Color("#d2664a")

var _toast: PanelContainer
var _toast_label: Label
var _toast_time := 0.0
var _prompt := Pills.new()
var _help := Pills.new()
## Un bandeau occupe le bas de l'écran : l'aide se tait.
var quiet := false
var _help_text := ""
var gauges := Gauges.new()
var held := HeldItem.new()
## Nom du quartier où l'on arrive : petit, en bas à gauche, quelques secondes (étape 39).
var _place: Label
var _place_time := 0.0
## En course : le bas du panneau de course, qui prend la place de l'argent et de l'heure (0 : pas de course).
var racing := 0.0
var _dial: Control
var _status: PanelContainer
var _status_label: Label
var _purse: Control
var _money: Label
var _hurt: ColorRect
var _hurt_flash := 0.0
var _blackout: ColorRect
var _blackout_target := 0.0
var _blackout_rate := 1.2
var _bubbles := Control.new()
var _pool: Array[PanelContainer] = []
var _used := 0
var _bubble_styles := {}
var menu_button: Button
var _wanted: WantedStars
var _root: Control
var _clock: PanelContainer
var _clock_label: Label
## Plan rond (ajouté par le jeu), en bas à droite.
var minimap: Control
## Fil des messages (à droite, sous l'heure) : les messages qui ont été remplacés au centre restent
## lisibles quelques secondes. [{box, time}]
var _feed: Array = []
var _feed_box: VBoxContainer
## Argent affiché (il défile jusqu'à la vraie somme) et gains qui montent en s'effaçant.
var _money_shown := -1.0
var _money_real := 0
var _dirty: Label
var _dirty_real := -1
var _gains: Array = []
## Récapitulatif plein écran (K.-O., arrêté).
var _recap: PanelContainer
var _recap_time := 0.0
## Objectif de la mission en cours, sous la santé et l'argent.
var _objective: PanelContainer
## Flèche au bord de l'écran vers le but (direction écran, INF = cachée) et sa distance.
var _pointer := Control.new()
var _pointer_dir := Vector2.INF
var _pointer_dist := 0.0


## Niveau de recherche : cinq étoiles dessinées (pleines = recherché). Clignotent quand
## la police a perdu ta trace et te cherche.
class WantedStars extends Control:
	var stars := 0
	var blink := false
	var _t := 0.0
	var _shown := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(5 * 30 + 16, 40)
		size = custom_minimum_size

	func _process(delta: float) -> void:
		_t += delta
		_shown = move_toward(_shown, 1.0 if stars > 0 else 0.0, delta * 2.0)
		modulate.a = _shown * ((0.45 + 0.55 * absf(sin(_t * 4.0))) if blink else 1.0)
		visible = _shown > 0.01
		queue_redraw()

	func _draw() -> void:
		for i in 5:
			var c := Vector2(20 + i * 30, size.y / 2)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 11.0 if k % 2 == 0 else 4.8
				var a := -PI / 2 + k * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			var on := i < stars
			draw_colored_polygon(pts, Hud.OCHRE if on else Color(Hud.PLATE, 0.45))
			pts.append(pts[0])
			draw_polyline(pts, Color(Hud.PLATE, 0.95 if on else 0.5), 2.0, true)


func _init() -> void:
	name = "Interface"
	layer = 2


func _ready() -> void:
	var root := Control.new()
	_root = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bubbles)

	_toast = plate(0.86)
	_toast_label = _label(_toast, 17, CREAM)
	root.add_child(_toast)
	_toast.modulate.a = 0

	root.add_child(hands)
	root.add_child(table)
	root.add_child(dance)
	root.add_child(_prompt)
	root.add_child(_help)
	_prompt.visible = false

	# Rougeur sur les bords quand on prend un coup, et fondu au blanc quand on est K.-O.
	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette := ShaderMaterial.new()
	vignette.shader = Shader.new()
	vignette.shader.code = """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 1.6;
	COLOR = vec4(0.62, 0.1, 0.1, smoothstep(0.55, 1.15, d) * amount * 0.8);
}"""
	_hurt.material = vignette
	root.add_child(_hurt)
	_blackout = ColorRect.new()
	_blackout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackout.color = Color(C.PAPER, 0.0)
	root.add_child(_blackout)

	gauges.position = Vector2(20, 16)
	root.add_child(gauges)
	root.add_child(held)
	# Argent : une pièce et la somme, sous l'arme.
	_purse = Control.new()
	_purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purse.draw.connect(_draw_coin)
	_money = _label(_purse, 21, CREAM)
	_money.position = Vector2(24, -4)
	_money.add_theme_color_override("font_outline_color", Color(PLATE, 0.8))
	_money.add_theme_constant_override("outline_size", 6)
	_dirty = _label(_purse, 16, Color("#e6b27c"))
	_dirty.position = Vector2(24, 21)
	_dirty.add_theme_color_override("font_outline_color", Color(PLATE, 0.8))
	_dirty.add_theme_constant_override("outline_size", 6)
	_dirty.visible = false
	root.add_child(_purse)

	_place = _label(root, 22, CREAM)
	_place.add_theme_color_override("font_outline_color", Color(PLATE, 0.8))
	_place.add_theme_constant_override("outline_size", 7)
	_place.modulate.a = 0.0

	# Ce qui se passe (boulot, braquage, sac…), sous la croix des raccourcis.
	_status = plate(0.62)
	_status_label = _label(_status, 14, CREAM)
	_status.visible = false
	root.add_child(_status)

	menu_button = Button.new()
	# Au doigt ou à la souris seulement : à la manette et au clavier, une touche ouvre le menu.
	menu_button.visible = false
	# Icône « trois barres » dessinée (la police n'a pas le caractère ☰).
	for i in 3:
		var bar := ColorRect.new()
		bar.color = CREAM
		bar.size = Vector2(20, 3)
		bar.position = Vector2(13, 15 + i * 7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_button.add_child(bar)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_size_override("font_size", 24)
	menu_button.add_theme_color_override("font_color", C.INK)
	for state in ["normal", "hover", "pressed"]:
		menu_button.add_theme_stylebox_override(state, flat_box(Color(PLATE, 0.7), 23))
	menu_button.custom_minimum_size = Vector2(46, 46)
	menu_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_button.position = Vector2(-58, 12)
	root.add_child(menu_button)

	# L'heure, sous le bouton du menu.
	_clock = PanelContainer.new()
	_clock.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_label = _label(_clock, 15, CREAM)
	_clock_label.add_theme_color_override("font_outline_color", Color(PLATE, 0.75))
	_clock_label.add_theme_constant_override("outline_size", 5)
	_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock.position = Vector2(-12, 66)
	root.add_child(_clock)

	_feed_box = VBoxContainer.new()
	_feed_box.add_theme_constant_override("separation", 6)
	_feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed_box)

	_objective = plate(0.72)
	var ol := _label(_objective, 14, OCHRE)
	_objective.set_meta("label", ol)
	_objective.visible = false
	root.add_child(_objective)

	_pointer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.draw.connect(_draw_pointer)
	root.add_child(_pointer)

	_recap = PanelContainer.new()
	_recap.add_theme_stylebox_override("panel", round_box(C.PAPER, 26, 26))
	_recap.modulate.a = 0.0
	_recap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_recap)

	_wanted = WantedStars.new()
	_wanted.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_wanted.position = Vector2(-58 - 12 - _wanted.size.x, 15)
	root.add_child(_wanted)


## Plan rond en bas à droite.
func add_minimap(m: Control) -> void:
	var dial := Control.new()
	dial.name = "Cadran"
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.size = m.size
	dial.modulate.a = 0.94
	var disc := Control.new()
	disc.size = m.size
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	disc.draw.connect(func() -> void: disc.draw_circle(m.size / 2.0, m.size.x / 2.0 - 3.0, Color.WHITE))
	disc.add_child(m)
	var ring := Control.new()
	ring.size = m.size
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func() -> void:
		var c := m.size / 2.0
		ring.draw_arc(c, c.x - 3.0, 0, TAU, 72, Color(PLATE, 0.55), 3.0, true))
	dial.add_child(disc)
	dial.add_child(ring)
	minimap = dial
	_root.add_child(dial)
	_root.move_child(dial, 1)


## Plaque discrète de l'interface de jeu (étape 33).
static func plate(alpha := 0.7, radius := 11) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat_box(Color(PLATE, alpha), radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func flat_box(color: Color, radius := 11, pad := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad - 1
	s.content_margin_bottom = pad - 1
	s.anti_aliasing_size = 1.0
	return s


## Compteur de vitesse, en bas à gauche.
func add_speedometer(m: Control) -> void:
	if m is Speedometer:
		_dial = m
	_root.add_child(m)
	_root.move_child(m, 1)


static func round_box(color: Color, radius := 18, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad - 2
	s.content_margin_bottom = pad - 2
	# Style jouet (étape 20) : pastille de plastique moulé, tranche plus sombre en bas,
	# liseré clair en haut, ombre portée nette.
	s.shadow_color = Color(C.INK, 0.22)
	s.shadow_offset = Vector2(0, 4)
	s.shadow_size = 0
	s.border_width_bottom = 3
	s.border_width_top = 1
	s.border_color = color.darkened(0.18)
	s.border_blend = false
	s.anti_aliasing_size = 1.2
	return s


static func pill(color: Color, radius := 999) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", round_box(color, mini(radius, 30)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func toast(text: String, seconds := 2.5) -> void:
	# Le message précédent, s'il était encore affiché, passe dans le fil à droite.
	if _toast_time > 0.4 and _toast_label.text != "" and _toast_label.text != text:
		notify(_toast_label.text)
	_toast_label.text = text
	_toast_time = seconds


## Le message affiché n'a plus lieu d'être.
func hush() -> void:
	_toast_time = 0.0


## On arrive dans un quartier : son nom, sans plaque, en bas à gauche.
func place(text: String, seconds := 3.0) -> void:
	_place.text = text
	_place.reset_size()
	_place_time = seconds


## Ajoute une ligne au fil des messages (4 au plus, chacune 5 s).
func notify(text: String, color := Color(0, 0, 0, 0)) -> void:
	var box := plate(0.62)
	var l := _label(box, 13, CREAM if color.a == 0.0 else color.lightened(0.35))
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 220
	_feed_box.add_child(box)
	_feed.append({"box": box, "time": 5.0})
	while _feed.size() > 4:
		_feed.pop_front().box.queue_free()


## Grand encadré au milieu de l'écran (K.-O., arrêté) : un titre et quelques lignes de bilan.
func recap(title: String, lines: Array, color: Color, seconds := 4.5) -> void:
	for c in _recap.get_children():
		c.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_recap.add_child(col)
	var t := _label(col, 40, color)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", Color.WHITE)
	t.add_theme_constant_override("outline_size", 8)
	for line: String in lines:
		var l := _label(col, 17, C.INK)
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_recap.reset_size()
	_recap_time = seconds


## Le panneau des résultats s'en va : quelque chose se passe derrière.
func hide_recap() -> void:
	_recap_time = minf(_recap_time, 0.0)


## Ce que fait le bouton d'action ici : [bouton, texte] (texte vide : rien).
func set_prompt(button: String, text: String) -> void:
	_prompt.set_items([[button, text]] if text != "" else [])


func set_status(text: String, alert := false) -> void:
	_status.visible = text != ""
	if text == "":
		return
	if _status_label.text != text:
		_status_label.text = text
		_status.reset_size()
	_status_label.add_theme_color_override("font_color", Color("#ff9a7a") if alert else CREAM)


## Santé (0 → 100) et argent.
func set_stats(health: float, money: int, dirty := 0) -> void:
	gauges.health = health
	if _money_shown < 0.0:
		_money_shown = money
	elif money != _money_real:
		_gain(money - _money_real)
	_money_real = money
	# Argent sale (étape 37), en brun sous l'argent propre.
	if _dirty_real >= 0 and dirty != _dirty_real:
		_gain(dirty - _dirty_real, true)
	_dirty_real = dirty
	_dirty.visible = dirty > 0
	if dirty > 0:
		_dirty.text = _euros(dirty) + " sales"
	var m := _euros(roundi(_money_shown))
	if _money.text != m:
		_money.text = m


static func _euros(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(-3)
	return ("−" if n < 0 else "") + s + out + " €"


func _draw_coin() -> void:
	_purse.draw_circle(Vector2(10, 12), 11.0, Color(0, 0, 0, 0.4))
	_purse.draw_circle(Vector2(10, 11), 9.6, Color("#e9a92c"))
	_purse.draw_circle(Vector2(10, 11), 7.0, Color("#ffd75e"))
	_purse.draw_arc(Vector2(11, 11), 3.6, deg_to_rad(55), deg_to_rad(305), 14, Color("#a96d12"), 2.0, true)
	for y in [9.6, 12.4]:
		_purse.draw_line(Vector2(5.2, y), Vector2(10.5, y), Color("#a96d12"), 1.5)


## Étoiles de recherche (0 à 5). searching : la police a perdu ta trace (les étoiles clignotent).
func set_wanted(stars: int, searching: bool) -> void:
	_wanted.stars = stars
	_wanted.blink = searching


## L'heure (« 21 h 05 »), en couleurs de nuit quand il fait nuit.
func set_clock(text: String, night: bool) -> void:
	var t := ("Nuit · " if night else "") + text
	if _clock_label.text != t:
		_clock_label.text = t
		_clock_label.add_theme_color_override("font_color", Color("#c9d3f5") if night else CREAM)
		_clock.reset_size()
	# (Au doigt, le bouton du menu prend le coin.)
	var right := _root.size.x - (70.0 if menu_button.visible else 14.0)
	held.position = Vector2(right - held.size.x, 8.0)
	_purse.position = Vector2(right - 152.0, 104.0)
	_clock.position = Vector2(right - _clock.size.x - 2.0, 154.0 if _dirty.visible else 134.0)
	_wanted.position = Vector2(held.position.x - _wanted.size.x - 8.0, 12.0)


func set_objective(text: String) -> void:
	_objective.visible = text != ""
	var l: Label = _objective.get_meta("label")
	if text != "" and l.text != "★ " + text:
		l.text = "★ " + text
		_objective.reset_size()
	_status.position = Vector2(20, gauges.position.y + gauges.bottom() + 8.0)
	_objective.position = Vector2(20, _status.position.y + (_status.size.y + 8.0 if _status.visible else 0.0))


func set_pointer(dir: Vector2, _angle: float, dist: float) -> void:
	if dir == _pointer_dir and absf(dist - _pointer_dist) < 1.0:
		return
	_pointer_dir = dir
	_pointer_dist = dist
	_pointer.queue_redraw()


## Le niveau d'un coup en pastilles : ●●○○○.
static func pips(level: int) -> String:
	return "●".repeat(level) + "○".repeat(5 - level)


## Fiche d'un coup quand on s'approche de sa porte (Heists.card) ; {} : rien.
var _card: PanelContainer
var _card_text: Label
var _card_key := ""
## Les gestes de casse (TouchPanel), placés par le jeu au-dessus du joueur.
var hands := TouchPanel.new()
## Les tables du casino (TablePanel), en bas au milieu.
var table := TablePanel.new()
## Les pas de danse du Poulpe (DancePanel).
var dance := DancePanel.new()


func set_heist_card(c: Dictionary) -> void:
	var key := str(c)
	if key == _card_key:
		return
	_card_key = key
	if _card == null:
		_card = plate(0.8)
		_card_text = _label(_card, 14, Color("#fff4dc"))
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_card)
		_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
		_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.visible = not c.is_empty()
	if not c.is_empty():
		_card_text.text = heist_text(c)


## Tout ce qu'on sait d'un coup, en quelques lignes (fiche à l'approche, onglet « Coups » du téléphone).
static func heist_text(c: Dictionary) -> String:
	var lines := [String(c.name), "%s   environ %s" % [pips(int(c.level)), _euros(int(c.gain))]]
	if float(c.wait) > 0.0:
		var days: float = float(c.wait) / Heists.DAY
		lines.append("Déjà vidé : revenir dans %s" % ("%d jours" % ceili(days) if days > 1.0 else "la journée"))
	var secret := 0
	for f: Array in c.facts:
		if f[1]:
			lines.append("· " + String(f[0]))
		else:
			secret += 1
	if secret > 0:
		lines.append("· %d protection%s inconnue%s" % [secret, "s" if secret > 1 else "", "s" if secret > 1 else ""])
	var ideas := 0
	for w: Array in c.get("ways", []):
		if w[1]:
			lines.append("→ " + String(w[0]))
		else:
			ideas += 1
	if ideas > 0:
		lines.append("→ %d idée%s à trouver sur place, le jour" % [ideas, "s" if ideas > 1 else ""])
	for n: Array in c.need:
		lines.append(("✓ " if n[1] else "✗ ") + String(n[0]))
	return "\n".join(lines)


## Menaces hors de l'écran : [direction, « police » ou « foe »]. Une pointe bleue ou rouge au bord de l'image.
func set_threats(marks: Array) -> void:
	if marks.is_empty() and _threats.is_empty():
		return
	_threats = marks
	_pointer.queue_redraw()


var _threats := []


func _draw_threats() -> void:
	var mid := _pointer.size / 2.0
	var beat := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 90.0)
	for m: Array in _threats:
		var d: Vector2 = m[0]
		var k := minf(absf((mid.x - 22.0) / d.x) if absf(d.x) > 0.001 else INF, absf((mid.y - 22.0) / d.y) if absf(d.y) > 0.001 else INF)
		var tip := mid + d * k
		var side := Vector2(-d.y, d.x)
		var tri := PackedVector2Array([tip + d * 12.0, tip - d * 10.0 + side * 15.0, tip - d * 4.0, tip - d * 10.0 - side * 15.0])
		_pointer.draw_colored_polygon(tri, Color(Color("#4f86e0") if m[1] == "police" else Color("#e0503f"), beat))
		tri.append(tri[0])
		_pointer.draw_polyline(tri, PLATE, 2.5, true)


func _draw_pointer() -> void:
	_draw_threats()
	if _pointer_dir == Vector2.INF:
		return
	var view := _pointer.size
	var mid := view / 2.0
	var d := _pointer_dir
	var k := minf(absf((mid.x - 46.0) / d.x) if absf(d.x) > 0.001 else INF, absf((mid.y - 46.0) / d.y) if absf(d.y) > 0.001 else INF)
	var tip := mid + d * k
	var side := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([tip + d * 16.0, tip - d * 6.0 + side * 13.0, tip - d * 6.0 - side * 13.0])
	_pointer.draw_colored_polygon(tri, OCHRE)
	tri.append(tri[0])
	_pointer.draw_polyline(tri, PLATE, 2.5, true)
	var font := _pointer.get_theme_default_font()
	var txt := "%d m" % roundi(_pointer_dist)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	var at := tip - d * 26.0 - Vector2(w.x / 2.0, -5.0)
	_pointer.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(PLATE, 0.85))
	_pointer.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)


## « +320 € » en vert (ou « −40 € » en rouge) qui monte sous l'argent et s'efface.
func _gain(amount: int, dirty := false) -> void:
	var l := Label.new()
	l.text = ("+%d €" if amount > 0 else "−%d €") % absi(amount)
	l.add_theme_font_size_override("font_size", 20 if absi(amount) >= 100 else 16)
	l.add_theme_color_override("font_color", Color("#ff9a7a") if amount < 0 else (Color("#e6b27c") if dirty else Color("#9fd38a")))
	l.add_theme_color_override("font_outline_color", Color(PLATE, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	_gains.append({"label": l, "time": 0.0})


func flash_hurt() -> void:
	_hurt_flash = 1.0


## Fondu au blanc (1) ou retour à l'image (0).
## rate : vitesse du fondu (par seconde) ; un battement de paupières entre deux plans va plus vite.
func blackout(on: bool, rate := 1.2) -> void:
	_blackout_target = 1.0 if on else 0.0
	_blackout_rate = rate


## Compteur d'images par seconde (menu Options), en haut au milieu ; vide : caché.
func set_fps(text: String) -> void:
	if _fps == null:
		if text == "":
			return
		_fps = plate(0.6)
		_fps.set_meta("label", _label(_fps, 13, CREAM))
		_root.add_child(_fps)
	_fps.visible = text != ""
	(_fps.get_meta("label") as Label).text = text
	_fps.reset_size()
	_fps.position = Vector2(14, _root.size.y - 14 - _fps.size.y)


var _fps: PanelContainer


## Aide des commandes : « A sauter · B rouler » (les noms de boutons connus deviennent des ronds).
func set_help(text: String) -> void:
	if text == _help_text:
		return
	_help_text = text
	_help.set_items(Pills.parse(text, Controls.button_names()) if text != "" else [])


func _process(delta: float) -> void:
	var view := _bubbles.size
	_hurt_flash = maxf(0.0, _hurt_flash - delta * 1.8)
	(_hurt.material as ShaderMaterial).set_shader_parameter("amount", _hurt_flash)
	_blackout.color.a = move_toward(_blackout.color.a, _blackout_target, delta * _blackout_rate)
	_place_time -= delta
	_place.modulate.a = move_toward(_place.modulate.a, 1.0 if _place_time > 0.0 else 0.0, delta * 3.0)
	_place.position = Vector2(24, view.y - _place.size.y - 20)
	_purse.visible = racing <= 0.0
	_clock.visible = racing <= 0.0
	# Les poings n'ont rien à dire : ils s'effacent avec les raccourcis.
	held.modulate.a = gauges.shown() if held.weapon == "fists" else 1.0
	_toast_time -= delta
	_toast.modulate.a = move_toward(_toast.modulate.a, 1.0 if _toast_time > 0 else 0.0, delta * 4)
	_toast.reset_size()
	_toast.position = Vector2((view.x - _toast.size.x) / 2, 62.0 if _wanted.visible or view.x < 1000.0 else 18.0)
	if minimap:
		minimap.position = Vector2(view.x - minimap.size.x - 18, view.y - minimap.size.y - 16)
	# Les pastilles : l'action d'abord, les autres commandes au-dessus.
	var line := view.y - 20.0 - Pills.H
	for p: Pills in [_prompt, _help]:
		p.modulate.a = 0.0 if quiet else 1.0
		if p.visible:
			# (Jamais sous le plan rond.)
			var room := view.x - (minimap.size.x + 30.0 if minimap and minimap.visible else 0.0)
			p.position = Vector2(clampf((view.x - p.size.x) / 2.0, 10.0, maxf(10.0, room - p.size.x)), line)
			line -= Pills.H + 8.0
	# Le nom du quartier passe au-dessus des pastilles au lieu de se cacher dessous.
	if _place.modulate.a > 0.0:
		var under := view.y - _place.size.y - 14.0
		if _dial and _dial.visible:
			under = view.y - Speedometer.SIZE - 20.0 - _place.size.y
		for p: Pills in [_prompt, _help]:
			if p.visible and p.modulate.a > 0.0 and p.position.x < _place.position.x + _place.size.x + 8.0:
				under = minf(under, p.position.y - _place.size.y - 4.0)
		_place.position.y = under
	# L'argent défile vers la vraie somme (vite pour les grosses sommes).
	if _money_shown >= 0.0 and absf(_money_shown - _money_real) > 0.5:
		_money_shown = move_toward(_money_shown, _money_real, maxf(40.0, absf(_money_real - _money_shown) * 3.0) * delta)
		_money.text = _euros(roundi(_money_shown))
	for g in _gains.duplicate():
		g.time += delta
		var lb: Label = g.label
		lb.position = _purse.position + Vector2(-8.0 - lb.size.x, -4.0 - g.time * 12.0)
		lb.modulate.a = clampf(2.0 - g.time, 0.0, 1.0) if racing <= 0.0 else 0.0
		if g.time > 2.0:
			lb.queue_free()
			_gains.erase(g)
	# Fil des messages, à droite sous l'heure.
	_feed_box.position = Vector2(view.x - 12 - 244, (_clock.position.y + _clock.size.y if racing <= 0.0 else racing) + 10)
	_feed_box.size.x = 244
	for f in _feed.duplicate():
		f.time -= delta
		(f.box as Control).modulate.a = clampf(f.time, 0.0, 1.0)
		if f.time <= 0.0:
			f.box.queue_free()
			_feed.erase(f)
	_recap_time -= delta
	_recap.modulate.a = move_toward(_recap.modulate.a, 1.0 if _recap_time > 0.0 else 0.0, delta * 3.0)
	_recap.position = (view - _recap.size) / 2.0


func begin_bubbles() -> void:
	_used = 0


## Bulle au-dessus d'un point du monde. shout : cri (fond jaune).
func bubble(camera: Camera3D, world_pos: Vector3, text: String, shout: bool) -> void:
	if camera.is_position_behind(world_pos):
		return
	# Déjà dans les coordonnées de l'interface (le zoom de l'interface est pris en compte).
	var screen := camera.unproject_position(world_pos)
	var view := _bubbles.size
	if screen.x < -50 or screen.y < -50 or screen.x > view.x + 50 or screen.y > view.y + 50:
		return
	var b: PanelContainer
	if _used < _pool.size():
		b = _pool[_used]
	else:
		b = PanelContainer.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", C.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		_bubbles.add_child(b)
		_pool.append(b)
	_used += 1
	var label: Label = b.get_child(0)
	if label.text != text:
		label.text = text
		var width := minf(220.0, label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4)
		label.custom_minimum_size.x = width
		# Largeur donnée tout de suite : sinon la bulle neuve se croit très étroite, donc très haute.
		label.size = Vector2(width, 0)
		label.update_minimum_size()
		b.reset_size()
	if not _bubble_styles.has(shout):
		_bubble_styles[shout] = flat_box(Color("#f3cf82", 0.95) if shout else Color(CREAM, 0.94), 13, 6)
	b.add_theme_stylebox_override("panel", _bubble_styles[shout])
	b.visible = true
	# Recalcul à chaque image : une bulle neuve n'a sa vraie hauteur qu'une fois sa largeur connue.
	b.reset_size()
	b.position = screen - Vector2(b.size.x / 2, b.size.y + 6)


func end_bubbles() -> void:
	for i in range(_used, _pool.size()):
		_pool[i].visible = false
