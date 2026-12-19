class_name TouchControls
extends Control
## Commandes tactiles : joystick à gauche (apparaît sous le pouce), boutons à droite.
## Gère plusieurs doigts à la fois (marcher et appuyer sur un bouton en même temps).

const C := preload("res://scripts/render/palette.gd")
const RADIUS := 56.0

var _stick_finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _buttons := {}   # nom → {rect: Rect2, label: String, held_by: int}
var action_label := ""
var driving := false
## Nom de l'arme tenue (bouton qui change d'arme), à pied.
var weapon_label := ""
var shown := false
var _font: Font


func _init() -> void:
	name = "Tactile"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_font = get_theme_default_font()
	shown = DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))


func _factor() -> float:
	return get_tree().root.content_scale_factor


func _layout() -> void:
	var s := size
	var right := s.x - 22
	var bottom := s.y - 26
	_buttons["action"] = {"rect": Rect2(right - 92, bottom - 92, 92, 92)}
	_buttons["handbrake"] = {"rect": Rect2(right - 92 - 12 - 76, bottom - 50, 76, 50)}
	_buttons["horn"] = {"rect": Rect2(right - 92 - 12 - 76, bottom - 50 - 12 - 50, 76, 50)}
	_buttons["attack"] = {"rect": Rect2(right - 92 - 14 - 80, bottom - 80, 80, 80), "finger": _buttons.get("attack", {}).get("finger", -2)}
	_buttons["weapon"] = {"rect": Rect2(right - 120, bottom - 92 - 14 - 44, 120, 44)}


func _button_at(p: Vector2) -> String:
	for name in _buttons:
		if (name == "handbrake" or name == "horn") and not driving:
			continue
		if (name == "attack" or name == "weapon") and driving:
			continue
		if (_buttons[name].rect as Rect2).grow(10).has_point(p):
			return name
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		shown = true
		Controls.last_device = "touch"
		var p: Vector2 = event.position / _factor()
		if event.pressed:
			var b := _button_at(p)
			if b == "action" or b == "horn":
				Controls.press(b)
			elif b == "handbrake":
				Controls.touch_handbrake = true
				_buttons.handbrake.finger = event.index
			elif b == "attack":
				Controls.touch_attack = true
				_buttons.attack.finger = event.index
			elif b == "weapon":
				Controls.press("weapon_next")
			elif _stick_finger == -1 and p.x < size.x * 0.58 and p.y > 70:
				_stick_finger = event.index
				_origin = p
				_knob = Vector2.ZERO
				Controls.touch_active = true
				Controls.touch_stick = Vector2.ZERO
		else:
			if event.index == _stick_finger:
				_stick_finger = -1
				Controls.touch_active = false
				Controls.touch_stick = Vector2.ZERO
			if _buttons.has("handbrake") and _buttons.handbrake.get("finger", -2) == event.index:
				Controls.touch_handbrake = false
				_buttons.handbrake.finger = -2
			if _buttons.has("attack") and _buttons.attack.get("finger", -2) == event.index:
				Controls.touch_attack = false
				_buttons.attack.finger = -2
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_finger:
		var d: Vector2 = event.position / _factor() - _origin
		_knob = d.limit_length(RADIUS)
		# Zone morte au centre, puis 0 → 1 jusqu'au bord du cercle.
		var m := minf(1.0, d.length() / RADIUS)
		var k := 0.0 if m < 0.12 else (m - 0.12) / 0.88
		Controls.touch_stick = d.normalized() * k
		queue_redraw()


func _process(_delta: float) -> void:
	if shown:
		_layout()
		queue_redraw()


func _draw() -> void:
	if not shown:
		return
	if _stick_finger != -1:
		draw_circle(_origin, RADIUS + 4, Color(C.PAPER, 0.35))
		draw_arc(_origin, RADIUS + 4, 0, TAU, 48, Color(C.PAPER, 0.85), 3, true)
		draw_circle(_origin + _knob, 25, C.PAPER)
	var a: Rect2 = _buttons.action.rect
	var active := action_label != ""
	draw_circle(a.get_center() + Vector2(0, 4), a.size.x / 2, Color(C.INK, 0.2))
	draw_circle(a.get_center(), a.size.x / 2, Color(C.ACCENT, 1.0 if active else 0.35))
	if active:
		_text(a.get_center(), action_label, 17, Color.WHITE)
	if driving:
		for name in ["horn", "handbrake"]:
			var r: Rect2 = _buttons[name].rect
			draw_style_box(Hud.round_box(C.PAPER, 16), r)
			_text(r.get_center(), "Klaxon" if name == "horn" else "Frein", 14, C.INK)
	else:
		var r: Rect2 = _buttons.attack.rect
		var held := Controls.touch_attack
		draw_circle(r.get_center() + Vector2(0, 3), r.size.x / 2, Color(C.INK, 0.2))
		draw_circle(r.get_center(), r.size.x / 2, Color("#d4475a") if held else Color(C.PAPER, 0.92))
		_text(r.get_center(), "Frapper" if weapon_label in ["Poings", "Batte", "Couteau"] else "Tirer", 15, Color.WHITE if held else C.INK)
		var wr: Rect2 = _buttons.weapon.rect
		draw_style_box(Hud.round_box(Color(C.PAPER, 0.92), 16), wr)
		_text(wr.get_center(), weapon_label + "  ›", 14, C.INK)


func _text(center: Vector2, text: String, size_px: int, color: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	draw_string(_font, center + Vector2(-w.x / 2, size_px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
