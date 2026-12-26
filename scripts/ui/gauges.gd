class_name Gauges
extends Control
## Coin haut gauche (étape 35) : dix cœurs, une jauge quand elle sert (véhicule, souffle sous l'eau) et la
## croix des raccourcis. Pas de plaque derrière : tout est cerné d'ombre pour rester lisible.
## Étape 39 : ne reste à l'écran que ce qui sert. Les cœurs, petits, disparaissent à pleine santé ; la croix se
## montre quelques secondes (au départ, quand on s'en sert, quand on change de manette) puis s'efface.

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
## Secondes pendant lesquelles les raccourcis restent affichés.
const SHOW_CROSS := 3.0
var _cross_time := SHOW_CROSS
var _hearts_time := 0.0
var _cross_a := 1.0
var _hearts_a := 0.0
var _device := ""


## Montre la croix des raccourcis un moment.
func recall() -> void:
	_cross_time = SHOW_CROSS


## Présence des raccourcis (0 cachés … 1 affichés) : l'arme en main s'efface avec eux quand on n'en a pas.
func shown() -> float:
	return _cross_a


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(330, 190)


func _ready() -> void:
	_font = get_theme_default_font()


func set_gauge(label: String, value: float, color: Color) -> void:
	gauge = {"label": label, "value": clampf(value, 0.0, 1.0), "color": color}


func _process(delta: float) -> void:
	_shown = move_toward(_shown, health, delta * 70.0)
	if Controls.last_device != _device:
		_device = Controls.last_device
		recall()
	for a: String in ["phone", "mask", "outfit", "weapon_next", "weapon_prev"]:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			recall()
	_cross_time -= delta
	_hearts_time = 1.6 if _shown < 99.5 else _hearts_time - delta
	_cross_a = move_toward(_cross_a, 1.0 if _cross_time > 0.0 else 0.0, delta * 4.0)
	_hearts_a = move_toward(_hearts_a, 1.0 if _hearts_time > 0.0 else 0.0, delta * 4.0)
	_beat += delta
	queue_redraw()


## Où commence ce qui vient dessous (statut, objectif).
func bottom() -> float:
	var y := 26.0 if _hearts_a > 0.0 else 0.0
	if not gauge.is_empty():
		y += 28.0
	return y + 104.0 if _cross_a > 0.0 else y


static func heart(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 16.0)
	return pts


func _draw() -> void:
	if _font == null:
		return
	for i in (HEARTS if _hearts_a > 0.0 else 0):
		var c := Vector2(9.0 + i * 15.5, 10.0)
		var part := clampf(_shown / (100.0 / HEARTS) - i, 0.0, 1.0)
		var r := 6.4
		# Le dernier cœur entamé bat quand il en reste peu.
		if health < 30.0 and part > 0.0 and _shown / 10.0 - i <= 1.0:
			r *= 1.0 + 0.18 * maxf(0.0, sin(_beat * 9.0))
		draw_colored_polygon(heart(c + Vector2(0, 1.0), r + 1.6), Color(0, 0, 0, 0.4 * _hearts_a))
		draw_colored_polygon(heart(c, r), Color(RED if part >= 1.0 else EMPTY, _hearts_a))
		if part > 0.0 and part < 1.0:
			var cut := Rect2(c.x - r - 2.0, c.y - r - 4.0, (2.0 * r + 4.0) * part, 2.0 * r + 8.0)
			for p in Geometry2D.intersect_polygons(heart(c, r), PackedVector2Array([cut.position, Vector2(cut.end.x, cut.position.y), cut.end, Vector2(cut.position.x, cut.end.y)])):
				draw_colored_polygon(p, Color(RED, _hearts_a))
		if part > 0.2:
			draw_circle(c + Vector2(-r * 0.42, -r * 0.35), r * 0.17, Color(1, 1, 1, 0.75 * _hearts_a))
	var y := 26.0 if _hearts_a > 0.0 else 2.0
	if not gauge.is_empty():
		_gauge(Rect2(2, y, 262, 19))
		y += 28.0
	if _cross_a > 0.0:
		_cross(Vector2(56, y + 48.0))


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
			draw_circle(p + Vector2(0, 1), 6.4, Color(0, 0, 0, 0.35 * _cross_a))
			draw_circle(p, 5.4, Color(CREAM, _cross_a))
			var s := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([p + d * 3.0, p - d * 1.4 + s * 2.6, p - d * 1.4 - s * 2.6]), Color(Color("#3a3230"), _cross_a))
	# Chaque objet dans une pastille noire, comme les aides du bas ; au clavier, sa touche dans un rond crème.
	for k: Array in [[Vector2(0, -32), _phone, "T"], [Vector2(-35, 0), _shirt, "O"], [Vector2(35, 0), _gun, "Tab"], [Vector2(0, 32), _mask, "M"]]:
		var at: Vector2 = c + k[0]
		draw_circle(at, 17.0, Color(Pills.DARK, 0.92 * _cross_a), true, -1.0, true)
		(k[1] as Callable).call(at + (Vector2(0, 0.5) if k[2] != "Tab" else Vector2(0.5, 0)))
		if not pad:
			var w := maxf(15.0, _font.get_string_size(k[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0)
			var tag := Rect2(at + Vector2(9.0, 4.0), Vector2(w, 15.0))
			Pills.bar(self, tag, 7.5, Color(CREAM, _cross_a))
			draw_string(_font, tag.position + Vector2(0, 11.2), k[2], HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(Pills.DARK, _cross_a))


func _shape(pts: Array, at: Vector2, k := 0.86) -> void:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(at + v * k)
	draw_colored_polygon(p, Color(CREAM, _cross_a))


func _phone(at: Vector2) -> void:
	_shape([Vector2(-6, -10), Vector2(6, -10), Vector2(6, 10), Vector2(-6, 10)], at)
	draw_rect(Rect2(at + Vector2(-3.4, -6.2), Vector2(6.8, 10.6)), Color(Color("#3a3230"), _cross_a))


func _shirt(at: Vector2) -> void:
	_shape([Vector2(-4, -9), Vector2(0, -6), Vector2(4, -9), Vector2(11, -4), Vector2(8, 1), Vector2(6, 0), Vector2(6, 9), Vector2(-6, 9), Vector2(-6, 0), Vector2(-8, 1), Vector2(-11, -4)], at)


func _gun(at: Vector2) -> void:
	_shape([Vector2(-11, -6), Vector2(11, -6), Vector2(11, -1), Vector2(0, -1), Vector2(-2, 2), Vector2(-5, 2), Vector2(-7, 9), Vector2(-12, 9), Vector2(-9, 0)], at)


func _mask(at: Vector2) -> void:
	_shape([Vector2(-11, -6), Vector2(-4, -5), Vector2(0, -3), Vector2(4, -5), Vector2(11, -6), Vector2(10, 2), Vector2(5, 6), Vector2(0, 2), Vector2(-5, 6), Vector2(-10, 2)], at)
	draw_circle(at + Vector2(-4.3, -0.4), 1.9, Color(Color("#3a3230"), _cross_a))
	draw_circle(at + Vector2(4.3, -0.4), 1.9, Color(Color("#3a3230"), _cross_a))
