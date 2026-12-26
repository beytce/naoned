class_name HeldItem
extends Control
## Coin haut droit (étape 35) : l'arme en main dans un rond, le bouton pour s'en servir, ses munitions ; à
## côté, en plus petit, l'arme suivante. Un éclair quand on change.

const CREAM := Color("#f4efdc")

var weapon := "fists"
var next := ""
var ammo := {}
## Balles dans l'arme en main ({} : elle ne se recharge pas), et rechargement en cours (0 → 1, négatif : non).
var mags := {}
var reload := -1.0
var _font: Font
var _flash := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(170, 92)


func _ready() -> void:
	_font = get_theme_default_font()


func set_weapon(id: String, following: String, left: Dictionary) -> void:
	if id != weapon:
		_flash = 1.0
	weapon = id
	next = following
	ammo = left


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.2)
	queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	var pad := Controls.last_device == "gamepad"
	var c := Vector2(52, 44)
	_disc(c, 38.0, weapon, 74.0)
	Pills.badge(self, _font, _tag(c + Vector2(-34, 28), Controls.pad("rt") if pad else "F"), Controls.pad("rt") if pad else "F")
	var n := WeaponIcons.count(weapon, ammo, mags)
	if reload >= 0.0:
		draw_arc(c, 36.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(reload, 0.0, 1.0), 40, Color("#ffd66b"), 5.0, true)
	if n != "":
		var at := c + Vector2(16, 36)
		draw_string_outline(_font, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0, 0, 0.6))
		draw_string(_font, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CREAM if n.to_int() > 0 and not n.begins_with("0 /") else Color("#ff8f78"))
	if next != "" and next != weapon:
		var d := Vector2(134, 34)
		_disc(d, 27.0, next, 46.0)
		Pills.badge(self, _font, _tag(d + Vector2(-22, 24), Controls.pad("lb") if pad else "Tab"), Controls.pad("lb") if pad else "Tab")
	if _flash > 0.0:
		var k := 1.0 - _flash
		draw_circle(c, 34.0 * (0.5 + 0.5 * k), Color(1, 1, 1, _flash * 0.8))
		draw_arc(c, 30.0 + 26.0 * k, 0, TAU, 40, Color(0.75, 0.95, 1.0, _flash), 5.0, true)


func _tag(c: Vector2, label: String) -> Rect2:
	var w := maxf(23.0, _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0)
	return Rect2(c - Vector2(11.5, 11.5), Vector2(w, 23))


func _disc(c: Vector2, r: float, id: String, px: float) -> void:
	# (Noir des pastilles du bas : un seul style pour toute l'interface.)
	draw_circle(c, r, Color(Pills.DARK, 0.86), true, -1.0, true)
	var tex: Texture2D = WeaponIcons.textures.get(id)
	if tex:
		draw_texture_rect(tex, Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false)
