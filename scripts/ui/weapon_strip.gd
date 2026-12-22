class_name WeaponStrip
extends Control
## Choix de l'arme (étape 35) : L1 (ou Tab) maintenu, ou la croix vers la droite. Le monde se fige et se
## floute, un bandeau de cases traverse l'écran. L'arme choisie reste au milieu, entre quatre coins ;
## gauche / droite fait défiler, haut / bas change l'ordre, on lâche pour la prendre. Dessiné en code.

signal chosen(id: String)
signal moved
signal closed

const WEAPONS := preload("res://data/weapons.gd").WEAPONS
const ORDER: Array = preload("res://data/weapons.gd").ORDER
const CELL := Vector2(100, 128)
const PLATE := Color("#1c1a20")
const CREAM := Color("#f4efdc")
const GOLD := Color("#ffe27a")
const BAND := Color("#5a1f2a")
const TAG := Color("#c07a35")
const SORTS := ["Dernières utilisées", "Du plus simple au plus gros", "De la plus forte à la plus faible"]

var is_open := false
var items: Array = []
var ammo := {}
var index := 0
var sort := 0
## Boutons d'aide en bas, donnés par le jeu.
var pills := Pills.new()
## Matière du flou maquette : son réglage « veil » floute tout l'écran derrière le bandeau.
var lens: ShaderMaterial
var _recent: Array = []
var _slide := 0.0
var _shown := 0.0
var _repeat := 0.0
var _axis := 0
var _vert := false
var _release: Array = []
var _font: Font


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_child(pills)


func _ready() -> void:
	_font = get_theme_default_font()


## Arme en main : la voilà la plus récente.
func note_used(id: String) -> void:
	if _recent.is_empty() or _recent[0] != id:
		_recent.erase(id)
		_recent.push_front(id)


## held : commandes à lâcher pour valider (celle qui a ouvert le bandeau).
func open(owned: Array, ammo_left: Dictionary, now: String, held: Array) -> void:
	note_used(now)
	ammo = ammo_left
	_release = held
	_sorted(owned)
	index = maxi(0, items.find(now))
	_slide = 0.0
	_axis = 0
	_repeat = 0.0
	is_open = true
	visible = true
	var pad := Controls.last_device == "gamepad"
	pills.set_items([["Stick" if pad else "← →", "Choisir"], ["↑ ↓", "Changer l'ordre"], [Controls.pad("back") if pad else "Échap", "Annuler"]])


func _sorted(owned: Array) -> void:
	items = owned.duplicate()
	match sort:
		0:
			items.sort_custom(func(a, b) -> bool: return _rank(a) < _rank(b))
		1:
			items.sort_custom(func(a, b) -> bool: return ORDER.find(a) < ORDER.find(b))
		2:
			items.sort_custom(func(a, b) -> bool: return _power(a) > _power(b))


func _rank(id: String) -> int:
	var r := _recent.find(id)
	return r if r >= 0 else 100 + ORDER.find(id)


func _power(id: String) -> float:
	var w: Dictionary = WEAPONS[id]
	return float(w.damage) * float(w.get("pellets", 1)) + float(w.range) * 0.01


## Ferme sans rien changer.
func cancel() -> void:
	is_open = false
	closed.emit()


## Ferme et rend l'arme du milieu.
func pick() -> String:
	var id: String = items[index]
	is_open = false
	note_used(id)
	chosen.emit(id)
	closed.emit()
	return id


func shift(step: int) -> void:
	var to := clampi(index + step, 0, items.size() - 1)
	if to != index:
		_slide += float(to - index)
		index = to
		moved.emit()


func next_sort(step: int) -> void:
	var now: String = items[index]
	sort = posmod(sort + step, SORTS.size())
	_sorted(items)
	index = items.find(now)
	_slide = 0.0
	moved.emit()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, 1.0 if is_open else 0.0, delta * 9.0)
	if lens and (visible or _shown > 0.0):
		lens.set_shader_parameter("veil", _shown)
	visible = _shown > 0.0
	if not visible:
		return
	_slide = lerpf(_slide, 0.0, 1.0 - exp(-18.0 * delta))
	pills.position = Vector2((size.x - pills.size.x) / 2.0, size.y - pills.size.y - 20.0)
	modulate.a = _shown
	queue_redraw()
	if not is_open:
		return
	var m := Controls.move()
	var x := 0
	if Input.is_action_pressed("ui_right") or m.x > 0.5:
		x = 1
	elif Input.is_action_pressed("ui_left") or m.x < -0.5:
		x = -1
	if x != _axis:
		_axis = x
		_repeat = 0.32
		shift(x)
	elif x != 0:
		_repeat -= delta
		if _repeat <= 0.0:
			_repeat = 0.11
			shift(x)
	var y := 0
	if absf(m.y) > 0.6 and absf(m.x) < 0.4:
		y = 1 if m.y > 0.0 else -1
	if y != 0 and not _vert:
		next_sort(y)
	_vert = y != 0
	if Input.is_action_just_pressed("ui_cancel"):
		cancel()
	elif not _release.is_empty() and not _release.any(func(a) -> bool: return Input.is_action_pressed(a)):
		pick()


func _draw() -> void:
	if items.is_empty() or _font == null:
		return
	var mid := size.x / 2.0
	var top := size.y * 0.345
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.05, 0.28))
	# Le rail, à peine visible, traverse tout l'écran.
	draw_rect(Rect2(0, top, size.x, CELL.y), Color(PLATE, 0.18))
	for i in items.size():
		var id: String = items[i]
		var r := Rect2(mid - CELL.x / 2.0 + (i - index + _slide) * (CELL.x + 2.0), top, CELL.x, CELL.y)
		if r.end.x < 0.0 or r.position.x > size.x:
			continue
		draw_rect(r, Color(PLATE, 0.5))
		draw_rect(r, Color(CREAM, 0.1), false, 1.5)
		var c := r.get_center() + Vector2(0, 8)
		if i == index:
			draw_circle(c, 43.0, Color(CREAM, 0.16))
		var tex: Texture2D = WeaponIcons.textures.get(id)
		if tex:
			var s := 96.0 if i == index else 84.0
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false)
		var n := WeaponIcons.count(id, ammo)
		if n != "":
			_text(n, Vector2(r.get_center().x, r.position.y + 22.0), 17, CREAM if int(n) > 0 else Color("#ff8f78"))
	# Les quatre coins autour de la case du milieu.
	var f := Rect2(mid - CELL.x / 2.0, top, CELL.x, CELL.y).grow(2.0)
	for k in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p: Vector2 = f.position + f.size * k
		var d := Vector2(1.0 - 2.0 * k.x, 1.0 - 2.0 * k.y)
		for w in [[7.0, Color(0, 0, 0, 0.35)], [4.0, GOLD]]:
			draw_polyline(PackedVector2Array([p + Vector2(d.x * 25.0, 0), p, p + Vector2(0, d.y * 25.0)]), w[1], w[0])
	# Le nom, sur une bande qui s'efface vers les bords.
	var by := top + CELL.y + 14.0
	var half := 330.0
	var clear := Color(BAND, 0.0)
	var solid := Color(BAND, 0.92)
	draw_polygon(PackedVector2Array([Vector2(mid - half, by), Vector2(mid - half * 0.45, by), Vector2(mid - half * 0.45, by + 48), Vector2(mid - half, by + 48)]), PackedColorArray([clear, solid, solid, clear]))
	draw_rect(Rect2(mid - half * 0.45, by, half * 0.9, 48), solid)
	draw_polygon(PackedVector2Array([Vector2(mid + half * 0.45, by), Vector2(mid + half, by), Vector2(mid + half, by + 48), Vector2(mid + half * 0.45, by + 48)]), PackedColorArray([solid, clear, clear, solid]))
	_text(String(WEAPONS[items[index]].name), Vector2(mid, by + 32), 22, Color.WHITE)
	# L'ordre des cases, sur une étiquette qui sort du bord gauche.
	var ty := by + 48 + 24
	var tw := maxf(300.0, _font.get_string_size(SORTS[sort], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 56.0)
	Pills.bar(self, Rect2(-20, ty, tw + 20, 72), 10, Color(TAG, 0.95))
	draw_rect(Rect2(0, ty + 39, tw - 18, 3), Color("#7a4420"))
	var lw := _font.get_string_size(SORTS[sort], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string(_font, Vector2(tw - 26 - lw, ty + 28), SORTS[sort], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, CREAM)
	for i in SORTS.size():
		var c2 := Vector2(tw - 32 - (SORTS.size() - 1 - i) * 18.0, ty + 57)
		draw_arc(c2, 4.5, 0, TAU, 16, CREAM, 1.5, true)
		if i == sort:
			draw_circle(c2, 4.5, CREAM)


func _text(txt: String, at: Vector2, px: int, color: Color) -> void:
	var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(_font, at - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.45))
	draw_string(_font, at - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
