class_name Hud
extends CanvasLayer
## Interface à l'écran : messages, aide contextuelle, bulles de dialogue, aide des commandes.

const C := preload("res://scripts/render/palette.gd")

var _toast: PanelContainer
var _toast_label: Label
var _toast_time := 0.0
var _prompt: PanelContainer
var _prompt_label: Label
var _help: Label
var _status: PanelContainer
var _status_label: Label
var _stats: PanelContainer
var _health: ProgressBar
var _money: Label
var _weapon: Label
var _hurt: ColorRect
var _hurt_flash := 0.0
var _blackout: ColorRect
var _blackout_target := 0.0
var _bubbles := Control.new()
var _pool: Array[PanelContainer] = []
var _used := 0
var _bubble_styles := {}
var menu_button: Button
var _wanted: WantedStars
var _root: Control
var _clock: PanelContainer
var _clock_label: Label
## Mini-carte (ajoutée par le jeu), en bas au milieu.
var minimap: Control
## Fil des messages (à droite, sous l'heure) : les messages qui ont été remplacés au centre restent
## lisibles quelques secondes. [{box, time}]
var _feed: Array = []
var _feed_box: VBoxContainer
## Argent affiché (il défile jusqu'à la vraie somme) et gains qui montent en s'effaçant.
var _money_shown := -1.0
var _money_real := 0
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
		draw_style_box(Hud.round_box(Color(Hud.C.PAPER, 0.94), 20), Rect2(Vector2.ZERO, size))
		for i in 5:
			var c := Vector2(20 + i * 30, size.y / 2)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 11.0 if k % 2 == 0 else 4.8
				var a := -PI / 2 + k * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			var on := i < stars
			draw_colored_polygon(pts, Color("#ffcf5a") if on else Color("#e6dcef"))
			pts.append(pts[0])
			draw_polyline(pts, Color(Hud.C.INK, 0.85 if on else 0.25), 1.6, true)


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

	_toast = pill(C.PAPER)
	_toast_label = _label(_toast, 19, C.INK)
	root.add_child(_toast)
	_toast.modulate.a = 0

	_prompt = pill(C.INK)
	_prompt_label = _label(_prompt, 17, C.PAPER)
	root.add_child(_prompt)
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
	COLOR = vec4(0.85, 0.2, 0.3, smoothstep(0.45, 1.0, d) * amount);
}"""
	_hurt.material = vignette
	root.add_child(_hurt)
	_blackout = ColorRect.new()
	_blackout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackout.color = Color(C.PAPER, 0.0)
	root.add_child(_blackout)

	# Santé, argent, arme : en haut à gauche.
	_stats = pill(Color(C.PAPER, 0.94))
	_stats.position = Vector2(14, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_stats.add_child(row)
	_health = ProgressBar.new()
	_health.show_percentage = false
	_health.custom_minimum_size = Vector2(84, 14)
	_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#eadff0")
	bg.set_corner_radius_all(7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ff7a8a")
	fill.set_corner_radius_all(7)
	_health.add_theme_stylebox_override("background", bg)
	_health.add_theme_stylebox_override("fill", fill)
	row.add_child(_health)
	_money = _label(row, 16, C.INK)
	_weapon = _label(row, 15, Color(C.INK, 0.75))
	root.add_child(_stats)

	# État de la voiture conduite, sous la ligne précédente.
	_status = pill(C.PAPER)
	_status_label = _label(_status, 15, C.INK)
	_status.position = Vector2(14, 62)
	_status.visible = false
	root.add_child(_status)

	_help = Label.new()
	_help.add_theme_font_size_override("font_size", 13)
	_help.add_theme_color_override("font_color", C.INK)
	var help_box := pill(Color(C.PAPER, 0.85), 12)
	help_box.add_child(_help)
	help_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_box.position = Vector2(14, -14)
	help_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(help_box)
	_help.set_meta("box", help_box)

	menu_button = Button.new()
	# Icône « trois barres » dessinée (la police n'a pas le caractère ☰).
	for i in 3:
		var bar := ColorRect.new()
		bar.color = C.INK
		bar.size = Vector2(20, 3)
		bar.position = Vector2(13, 15 + i * 7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_button.add_child(bar)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_size_override("font_size", 24)
	menu_button.add_theme_color_override("font_color", C.INK)
	for state in ["normal", "hover", "pressed"]:
		menu_button.add_theme_stylebox_override(state, round_box(C.PAPER, 23))
	menu_button.custom_minimum_size = Vector2(46, 46)
	menu_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_button.position = Vector2(-58, 12)
	root.add_child(menu_button)

	# L'heure, sous le bouton du menu.
	_clock = pill(Color(C.PAPER, 0.94))
	_clock_label = _label(_clock, 15, C.INK)
	_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock.position = Vector2(-12, 66)
	root.add_child(_clock)

	_feed_box = VBoxContainer.new()
	_feed_box.add_theme_constant_override("separation", 6)
	_feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed_box)

	_objective = pill(Color("#8a5cf0", 0.92), 14)
	var ol := _label(_objective, 15, Color.WHITE)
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


## Place la mini-carte en bas de l'écran, au milieu (entre le joystick et les boutons).
func add_minimap(m: Control) -> void:
	minimap = m
	_root.add_child(m)
	_root.move_child(m, 1)


## Compteur de vitesse, en bas à droite (étape 32).
func add_speedometer(m: Control) -> void:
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


## Ajoute une ligne au fil des messages (4 au plus, chacune 5 s).
func notify(text: String, color := Color(0, 0, 0, 0)) -> void:
	var box := pill(Color(C.PAPER, 0.9), 12)
	var l := _label(box, 13, C.INK if color.a == 0.0 else color)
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


func set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if text != "" and _prompt_label.text != text:
		_prompt_label.text = text
		_prompt.reset_size()


func set_status(text: String, alert := false) -> void:
	_status.visible = text != ""
	if text == "":
		return
	if _status_label.text != text:
		_status_label.text = text
		_status.reset_size()
	_status_label.add_theme_color_override("font_color", Color("#d4475a") if alert else C.INK)


## Santé (0 → 100), argent, arme tenue (et munitions).
func set_stats(health: float, money: int, weapon: String) -> void:
	_health.value = health
	if _money_shown < 0.0:
		_money_shown = money
	elif money != _money_real:
		_gain(money - _money_real)
	_money_real = money
	var m := "%d €" % roundi(_money_shown)
	if _money.text != m:
		_money.text = m
	if _weapon.text != weapon:
		_weapon.text = weapon
	_stats.reset_size()


## Étoiles de recherche (0 à 5). searching : la police a perdu ta trace (les étoiles clignotent).
func set_wanted(stars: int, searching: bool) -> void:
	_wanted.stars = stars
	_wanted.blink = searching


## L'heure (« 21 h 05 »), en couleurs de nuit quand il fait nuit.
func set_clock(text: String, night: bool) -> void:
	var t := ("Nuit · " if night else "") + text
	if _clock_label.text != t:
		_clock_label.text = t
		_clock.add_theme_stylebox_override("panel", round_box(Color("#3d4a73", 0.94) if night else Color(C.PAPER, 0.94), 30))
		_clock_label.add_theme_color_override("font_color", C.PAPER if night else C.INK)
		_clock.reset_size()
	_clock.position.x = _root.size.x - 12 - _clock.size.x


func set_objective(text: String) -> void:
	_objective.visible = text != ""
	var l: Label = _objective.get_meta("label")
	if text != "" and l.text != "★ " + text:
		l.text = "★ " + text
		_objective.reset_size()
	var y := _stats.position.y + _stats.size.y + 8.0
	if _status.visible:
		y = _status.position.y + _status.size.y + 8.0
	_objective.position = Vector2(14, y)


func set_pointer(dir: Vector2, _angle: float, dist: float) -> void:
	if dir == _pointer_dir and absf(dist - _pointer_dist) < 1.0:
		return
	_pointer_dir = dir
	_pointer_dist = dist
	_pointer.queue_redraw()


func _draw_pointer() -> void:
	if _pointer_dir == Vector2.INF:
		return
	var view := _pointer.size
	var mid := view / 2.0
	var d := _pointer_dir
	var k := minf(absf((mid.x - 46.0) / d.x) if absf(d.x) > 0.001 else INF, absf((mid.y - 46.0) / d.y) if absf(d.y) > 0.001 else INF)
	var tip := mid + d * k
	var side := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([tip + d * 16.0, tip - d * 6.0 + side * 13.0, tip - d * 6.0 - side * 13.0])
	_pointer.draw_colored_polygon(tri, Color("#8a5cf0"))
	tri.append(tri[0])
	_pointer.draw_polyline(tri, Color.WHITE, 2.5, true)
	var font := _pointer.get_theme_default_font()
	var txt := "%d m" % roundi(_pointer_dist)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	var at := tip - d * 26.0 - Vector2(w.x / 2.0, -5.0)
	_pointer.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.WHITE)
	_pointer.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C.INK)


## « +320 € » en vert (ou « −40 € » en rouge) qui monte sous l'argent et s'efface.
func _gain(amount: int) -> void:
	var l := Label.new()
	l.text = ("+%d €" if amount > 0 else "−%d €") % absi(amount)
	l.add_theme_font_size_override("font_size", 20 if absi(amount) >= 100 else 16)
	l.add_theme_color_override("font_color", Color("#3e9f62") if amount > 0 else Color("#d4475a"))
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	_gains.append({"label": l, "time": 0.0})


func flash_hurt() -> void:
	_hurt_flash = 1.0


## Fondu au blanc (1) ou retour à l'image (0).
func blackout(on: bool) -> void:
	_blackout_target = 1.0 if on else 0.0


func set_help(text: String) -> void:
	_help.text = text
	var box: Control = _help.get_meta("box")
	box.visible = text != ""
	box.reset_size()


func _process(delta: float) -> void:
	var view := _bubbles.size
	_hurt_flash = maxf(0.0, _hurt_flash - delta * 1.8)
	(_hurt.material as ShaderMaterial).set_shader_parameter("amount", _hurt_flash)
	_blackout.color.a = move_toward(_blackout.color.a, _blackout_target, delta * 1.2)
	_toast_time -= delta
	_toast.modulate.a = move_toward(_toast.modulate.a, 1.0 if _toast_time > 0 else 0.0, delta * 4)
	_toast.reset_size()
	# Sous le bandeau santé/argent s'il risque de le chevaucher.
	var top := 16.0
	for box: Control in [_stats, _status]:
		if box.visible and (view.x - _toast.size.x) / 2 < box.position.x + box.size.x + 8:
			top = maxf(top, box.position.y + box.size.y + 10)
	_toast.position = Vector2((view.x - _toast.size.x) / 2, top)
	var bottom := view.y - 14
	var help: Control = _help.get_meta("box")
	help.position.y = view.y - 14 - help.size.y
	if minimap and minimap.visible:
		# Mini-carte en bas à gauche ; l'aide des commandes passe au-dessus.
		minimap.position = Vector2(14, view.y - minimap.size.y - 14)
		help.position.y = minimap.position.y - 8 - help.size.y
	_prompt.position = Vector2((view.x - _prompt.size.x) / 2, bottom - _prompt.size.y - 12)
	# L'argent défile vers la vraie somme (vite pour les grosses sommes).
	if _money_shown >= 0.0 and absf(_money_shown - _money_real) > 0.5:
		_money_shown = move_toward(_money_shown, _money_real, maxf(40.0, absf(_money_real - _money_shown) * 3.0) * delta)
		_money.text = "%d €" % roundi(_money_shown)
	for g in _gains.duplicate():
		g.time += delta
		var lb: Label = g.label
		lb.position = _stats.position + Vector2(_money.position.x + 6, _stats.size.y + 4 + g.time * 16.0)
		lb.modulate.a = clampf(2.0 - g.time, 0.0, 1.0)
		if g.time > 2.0:
			lb.queue_free()
			_gains.erase(g)
	# Fil des messages, à droite sous l'heure.
	_feed_box.position = Vector2(view.x - 12 - 244, _clock.position.y + _clock.size.y + 10)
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
		_bubble_styles[shout] = round_box(Color("#fff1a8") if shout else C.PAPER, 16, 8)
	b.add_theme_stylebox_override("panel", _bubble_styles[shout])
	b.visible = true
	# Recalcul à chaque image : une bulle neuve n'a sa vraie hauteur qu'une fois sa largeur connue.
	b.reset_size()
	b.position = screen - Vector2(b.size.x / 2, b.size.y + 6)


func end_bubbles() -> void:
	for i in range(_used, _pool.size()):
		_pool[i].visible = false
