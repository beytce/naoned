class_name RacePanel
extends Control
## L'écran d'une course (étape 41, lot B) : place, tour et temps à droite avec le classement ; au milieu en haut, le
## prochain virage comme le lirait un copilote ; au centre, le décompte. Ne fait que montrer ce que dit RaceRun.info().

const PLATE := Color("#2a2029")
const CREAM := Color("#f6e8cf")
const GOLD := Color("#ffcf5a")
const GRADES := [CREAM, Color("#f0623f"), Color("#f08a3c"), Color("#f2c95a"), Color("#d9e08a"), Color("#a9dcc3")]
const W := 172.0

var state := {}
var _font: Font
var _pop := 0.0
var _last := ""
var _place := 0
var _bump := 0.0
var _in := 0.0


func _init() -> void:
	name = "Course"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	_font = get_theme_default_font()


func show_run(info: Dictionary) -> void:
	state = info
	if info.is_empty():
		visible = false
		_in = 0.0
		return
	visible = true
	if String(info.shout[0]) != _last or float(info.shout[2]) <= 0.0:
		if String(info.shout[0]) != _last and float(info.shout[2]) > 0.0:
			_pop = 1.0
		_last = String(info.shout[0]) if float(info.shout[2]) > 0.0 else ""
	if int(info.place) != _place:
		_place = int(info.place)
		_bump = 1.0
	queue_redraw()


## Le bas des plaques de droite (0 : pas de course), pour que le reste de l'affichage se range autour.
func bottom() -> float:
	if not visible or state.is_empty():
		return 0.0
	var n: int = (state.list as Array).size()
	return 104.0 + (82.0 + n * 21.0 if n > 1 else 66.0)


func _process(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 4.5)
	_bump = move_toward(_bump, 0.0, delta * 3.0)
	_in = move_toward(_in, 1.0 if visible else 0.0, delta * 3.0)


func _box(r: Rect2, a := 0.8) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(PLATE, a)
	s.set_corner_radius_all(12)
	draw_style_box(s, r)


func _text(at: Vector2, text: String, fs: int, color: Color, anchor := 0.0) -> float:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, at - Vector2(w * anchor, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return w


func _draw() -> void:
	if state.is_empty():
		return
	var list: Array = state.list
	var solo := list.size() < 2
	var x := size.x - W - 18.0 + (1.0 - _in) * 60.0
	var y := 104.0
	# Place, tour, temps.
	var clock: bool = state.get("clock", false)
	_box(Rect2(x, y, W, 66.0 if not solo or int(state.laps) > 0 or clock else 44.0))
	if not solo:
		var big := 34 + int(8.0 * _bump)
		var w := _text(Vector2(x + 14, y + 40), str(state.place), big, GOLD if int(state.place) == 1 else CREAM)
		_text(Vector2(x + 16 + w, y + 40), "er" if int(state.place) == 1 else "e", 15, CREAM)
		_text(Vector2(x + 34 + w, y + 40), "/ %d" % state.count, 16, Color(CREAM, 0.6))
		if int(state.laps) > 0:
			_text(Vector2(x + W - 12, y + 24), "Tour %d/%d" % [state.lap, state.laps], 14, CREAM, 1.0)
		_text(Vector2(x + W - 12, y + 54), RaceSide.clock_text(state.time), 20, CREAM, 1.0)
	elif clock:
		# Au circuit : le chrono, l'écart avec son meilleur tour au même endroit (vert : en avance), et ce meilleur tour.
		var bad: bool = state.void
		_text(Vector2(x + 14, y + 30), RaceSide.clock_text(state.time), 24, Color(CREAM, 0.45) if bad else CREAM)
		var d: float = state.delta
		if bad:
			_text(Vector2(x + W - 12, y + 29), "annulé", 14, GRADES[1], 1.0)
		elif not is_nan(d):
			_text(Vector2(x + W - 12, y + 29), "%+.1f" % d, 18, Color("#8fd6a4") if d <= 0.0 else GRADES[1], 1.0)
		_text(Vector2(x + 14, y + 54), "Meilleur tour", 13, Color(CREAM, 0.65))
		_text(Vector2(x + W - 12, y + 54), RaceSide.clock_text(state.best) if state.best < INF else "—", 15, GOLD, 1.0)
	else:
		_text(Vector2(x + 14, y + 32), RaceSide.clock_text(state.time), 26, CREAM)
		if float(state.limit) > 0.0:
			_text(Vector2(x + W - 12, y + 31), "/ " + RaceSide.clock_text(state.limit).trim_suffix(".0"), 15, GRADES[1] if float(state.time) > float(state.limit) - 10.0 else Color(CREAM, 0.6), 1.0)
		elif float(state.faults) > 0.0:
			_text(Vector2(x + W - 12, y + 31), "+%d s" % int(state.faults), 16, GRADES[1], 1.0)
	# Le classement, avec les écarts.
	if not solo:
		y += 72.0
		_box(Rect2(x, y, W, 10.0 + list.size() * 21.0), 0.62)
		for i in list.size():
			var e: Dictionary = list[i]
			var ly := y + 21.0 + i * 21.0
			var ink := GOLD if e.get("me", false) else Color(CREAM, 0.45 if e.out else 0.92)
			_text(Vector2(x + 12, ly), str(i + 1), 13, Color(CREAM, 0.6))
			draw_circle(Vector2(x + 33, ly - 5), 5.0, e.color)
			_text(Vector2(x + 45, ly), e.name, 14, ink)
			if not e.get("me", false):
				var gap := "abandon" if e.out else ("arrivé" if float(e.s) > 9e5 else "%+.1f" % e.gap)
				_text(Vector2(x + W - 10, ly), gap, 12, Color(CREAM, 0.7), 1.0)
	_draw_note()
	_draw_shout()


## La note du copilote : une flèche qui se plie comme la route, de plus en plus rouge quand c'est serré.
func _draw_note() -> void:
	if (state.note as Dictionary).is_empty():
		return
	var o: Dictionary = state.note.note
	var far: float = state.note.far
	var c := Vector2(size.x / 2.0, 58.0)
	var tint: Color = GRADES[clampi(int(o.grade), 1, 5)]
	var hot := clampf(1.0 - far / 30.0, 0.0, 1.0)
	_box(Rect2(c + Vector2(-92, -34), Vector2(184, 68)), 0.72)
	var side: float = o.side
	var a := c + Vector2(-56, 20)
	var pts := PackedVector2Array([a, a + Vector2(0, -20)])
	if o.jump:
		pts = PackedVector2Array([a + Vector2(-20, 0), a + Vector2(-8, -16), a + Vector2(8, -16), a + Vector2(20, 0)])
	else:
		# Plus le virage tourne, plus la flèche revient sur elle-même.
		var turn := clampf(float(o.angle), 0.4, 2.9)
		var r := [0.0, 9.0, 12.0, 15.0, 19.0, 24.0][clampi(int(o.grade), 1, 5)] as float
		var mid := pts[1] + Vector2(side * r, 0)
		for i in 9:
			var g := turn * i / 8.0
			pts.append(mid + Vector2(-side * cos(g), -sin(g)) * r)
		pts.append(pts[-1] + (pts[-1] - pts[-2]).normalized() * 7.0)
	draw_polyline(pts, tint.lerp(Color.WHITE, 0.25 * hot), 6.0 + hot * 1.5, true)
	if not o.jump:
		var tip := pts[-1]
		var d := (pts[-1] - pts[-2]).normalized()
		var n := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([tip + d * 10.0, tip + n * 8.0, tip - n * 8.0]), tint.lerp(Color.WHITE, 0.25 * hot))
	_text(c + Vector2(-24, -4), o.text, 16, CREAM)
	_text(c + Vector2(-24, 18), "%d m" % (int(round(far / 5.0)) * 5) if far > 4.0 else "maintenant", 14, tint)


func _draw_shout() -> void:
	var left: float = state.shout[2]
	if left <= 0.0:
		return
	var text := String(state.shout[0])
	var fs := int((78 if text.length() < 3 else 40) * (1.0 + 0.55 * _pop))
	var at := Vector2(size.x / 2.0, size.y * 0.32)
	var a := clampf(left / 0.25, 0.0, 1.0)
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(_font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(PLATE, 0.85 * a))
	draw_string(_font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(state.shout[1], a))
