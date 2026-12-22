class_name Gauges
extends Control
## Coin haut gauche (étape 35) : dix cœurs, une jauge quand elle sert (véhicule, souffle sous l'eau) et la
## croix des raccourcis. Pas de plaque derrière : tout est cerné d'ombre pour rester lisible.

const RED := Color("#f0232b")
const EMPTY := Color("#3a1016")
const CREAM := Color("#f4efdc")
const HEARTS := 10

var health := 100.0
## Jauge : {label, value 0…1, color} ; vide : cachée.
var gauge := {}
var _font: Font
var _beat := 0.0
var _shown := 100.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(330, 190)


func _ready() -> void:
	_font = get_theme_default_font()


func set_gauge(label: String, value: float, color: Color) -> void:
	gauge = {"label": label, "value": clampf(value, 0.0, 1.0), "color": color}


func _process(delta: float) -> void:
	_shown = move_toward(_shown, health, delta * 70.0)
	_beat += delta
	queue_redraw()


## Où commence ce qui vient dessous (statut, objectif).
func bottom() -> float:
	return 146.0 if not gauge.is_empty() else 112.0


static func heart(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 16.0)
	return pts


func _draw() -> void:
	if _font == null:
		return
	for i in HEARTS:
		var c := Vector2(13.0 + i * 24.5, 14.0)
		var part := clampf(_shown / (100.0 / HEARTS) - i, 0.0, 1.0)
		var r := 10.0
		# Le dernier cœur entamé bat quand il en reste peu.
		if health < 30.0 and part > 0.0 and _shown / 10.0 - i <= 1.0:
			r *= 1.0 + 0.18 * maxf(0.0, sin(_beat * 9.0))
		draw_colored_polygon(heart(c + Vector2(0, 1.5), r + 2.0), Color(0, 0, 0, 0.35))
		draw_colored_polygon(heart(c, r), RED if part >= 1.0 else EMPTY)
		if part > 0.0 and part < 1.0:
			var cut := Rect2(c.x - r - 2.0, c.y - r - 4.0, (2.0 * r + 4.0) * part, 2.0 * r + 8.0)
			for p in Geometry2D.intersect_polygons(heart(c, r), PackedVector2Array([cut.position, Vector2(cut.end.x, cut.position.y), cut.end, Vector2(cut.position.x, cut.end.y)])):
				draw_colored_polygon(p, RED)
		if part > 0.2:
			draw_circle(c + Vector2(-r * 0.42, -r * 0.35), r * 0.17, Color(1, 1, 1, 0.75))
	var y := 34.0
	if not gauge.is_empty():
		_gauge(Rect2(2, y, 262, 19))
		y += 32.0
	_cross(Vector2(46, y + 40.0))


## Jauge en flèche : son nom à gauche, la mesure à droite.
func _gauge(r: Rect2) -> void:
	var tag := maxf(56.0, _font.get_string_size(gauge.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0)
	var h := r.size.y
	var body := PackedVector2Array([r.position + Vector2(0, h / 2.0), r.position + Vector2(7, 0), Vector2(r.end.x - 7, r.position.y), Vector2(r.end.x, r.position.y + h / 2.0), Vector2(r.end.x - 7, r.end.y), Vector2(r.position.x + 7, r.end.y)])
	draw_colored_polygon(body, Color("#174a86"))
	draw_rect(Rect2(r.position.x + tag, r.position.y + 2.5, r.size.x - tag - 7.0, h - 5.0), Color("#0b0a10"))
	draw_rect(Rect2(r.position.x + tag, r.position.y + 2.5, (r.size.x - tag - 7.0) * float(gauge.value), h - 5.0), gauge.color)
	draw_string(_font, Vector2(r.position.x + 12.0, r.end.y - 5.0), gauge.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


## Croix des raccourcis : téléphone en haut, tenue à gauche, armes à droite, masque en bas.
func _cross(c: Vector2) -> void:
	var pad := Controls.last_device == "gamepad"
	if pad:
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var p := c + d * 9.5
			draw_circle(p + Vector2(0, 1), 6.4, Color(0, 0, 0, 0.35))
			draw_circle(p, 5.4, CREAM)
			var s := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([p + d * 3.0, p - d * 1.4 + s * 2.6, p - d * 1.4 - s * 2.6]), Color("#3a3230"))
	_phone(c + Vector2(0, -28))
	_shirt(c + Vector2(-32, 0))
	_gun(c + Vector2(33, 0))
	_mask(c + Vector2(0, 29))
	if not pad:
		for k in [["T", Vector2(15, -28)], ["O", Vector2(-17, 9)], ["Tab", Vector2(12, 9)], ["M", Vector2(15, 32)]]:
			draw_string_outline(_font, c + k[1], k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.6))
			draw_string(_font, c + k[1], k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CREAM)


func _shape(pts: Array, at: Vector2, k := 1.0) -> void:
	var p := PackedVector2Array()
	var q := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(at + v * k)
		q.append(at + v * k * 1.14 + Vector2(0, 1))
	draw_colored_polygon(q, Color(0, 0, 0, 0.4))
	draw_colored_polygon(p, CREAM)


func _phone(at: Vector2) -> void:
	_shape([Vector2(-6, -10), Vector2(6, -10), Vector2(6, 10), Vector2(-6, 10)], at)
	draw_rect(Rect2(at + Vector2(-4, -7), Vector2(8, 12)), Color("#3a3230"))


func _shirt(at: Vector2) -> void:
	_shape([Vector2(-4, -9), Vector2(0, -6), Vector2(4, -9), Vector2(11, -4), Vector2(8, 1), Vector2(6, 0), Vector2(6, 9), Vector2(-6, 9), Vector2(-6, 0), Vector2(-8, 1), Vector2(-11, -4)], at)


func _gun(at: Vector2) -> void:
	_shape([Vector2(-11, -6), Vector2(11, -6), Vector2(11, -1), Vector2(0, -1), Vector2(-2, 2), Vector2(-5, 2), Vector2(-7, 9), Vector2(-12, 9), Vector2(-9, 0)], at)


func _mask(at: Vector2) -> void:
	_shape([Vector2(-11, -6), Vector2(-4, -5), Vector2(0, -3), Vector2(4, -5), Vector2(11, -6), Vector2(10, 2), Vector2(5, 6), Vector2(0, 2), Vector2(-5, 6), Vector2(-10, 2)], at)
	draw_circle(at + Vector2(-5, -0.5), 2.2, Color("#3a3230"))
	draw_circle(at + Vector2(5, -0.5), 2.2, Color("#3a3230"))
