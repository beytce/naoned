class_name Speedometer
extends Control
## Compteur de la voiture (étape 32), en bas à droite : vitesse, rapport engagé et aiguille du régime.
## Cadran de jouet, comme le reste de l'interface. Le jeu appelle show_car à chaque image.

const C := preload("res://scripts/render/palette.gd")
const SIZE := 118.0
const FROM := deg_to_rad(135.0)
const SWEEP := deg_to_rad(270.0)

var _kmh := 0
var _gear := ""
var _rpm := 0.0
var _slide := 0.0
var _electric := false


func _init() -> void:
	name = "Compteur"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		offset_left = -SIZE - 14
		offset_top = -SIZE - 14
		offset_right = -14
		offset_bottom = -14


func show_car(v: Vehicle) -> void:
	visible = v != null and v.sim != null and Controls.last_device != "touch"
	if not visible:
		return
	var sim := v.sim
	_electric = int(sim.h.gears) == 1
	_kmh = roundi(absf(v.speed) * 3.6) if absf(sim.drift) < 0.2 else sim.kmh()
	_gear = "R" if v.speed < -0.3 else ("N" if absf(v.speed) < 0.3 and sim.rpm < 0.05 else ("D" if _electric else str(sim.gear)))
	_rpm = sim.rpm
	_slide = clampf(absf(sim.drift) * 1.6, 0.0, 1.0) if sim.drift_time > 0.1 else 0.0
	queue_redraw()


func _draw() -> void:
	var mid := size / 2.0
	var r := SIZE / 2.0 - 3.0
	draw_circle(mid + Vector2(0, 4), r, Color(C.INK, 0.22))
	draw_circle(mid, r, Color(C.PAPER, 0.95))
	draw_arc(mid, r - 9.0, FROM, FROM + SWEEP, 40, Color(C.INK, 0.14), 8.0, true)
	# Zone rouge, puis régime (violet quand on dérape).
	if not _electric:
		draw_arc(mid, r - 9.0, FROM + SWEEP * 0.86, FROM + SWEEP, 10, Color("#ff7a8a", 0.55), 8.0, true)
	var tint := Color("#4fbfae").lerp(Color("#ff7a5c"), smoothstep(0.65, 0.95, _rpm)).lerp(Color("#8a5cf0"), _slide)
	if _rpm > 0.01:
		draw_arc(mid, r - 9.0, FROM, FROM + SWEEP * clampf(_rpm, 0.0, 1.0), 40, tint, 8.0, true)
		draw_circle(mid + Vector2.from_angle(FROM + SWEEP * clampf(_rpm, 0.0, 1.0)) * (r - 9.0), 6.5, Color.WHITE)
		draw_circle(mid + Vector2.from_angle(FROM + SWEEP * clampf(_rpm, 0.0, 1.0)) * (r - 9.0), 4.5, tint)
	var font := get_theme_default_font()
	_text(font, str(_kmh), mid + Vector2(0, 8), 36, C.INK)
	_text(font, "km/h", mid + Vector2(0, 24), 12, Color(C.INK, 0.6))
	draw_circle(mid + Vector2(0, 40), 11.0, C.INK)
	_text(font, _gear, mid + Vector2(0, 45), 14, C.PAPER)


func _text(font: Font, txt: String, at: Vector2, px: int, color: Color) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, at - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
