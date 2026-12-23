class_name CityMap
extends CanvasLayer
## Carte plein écran (étape 20.6) : toute la ville, nord en haut. Stick gauche (ou flèches) pour
## promener le curseur, LB / RB (ou molette, + / -) pour zoomer, A (ou clic) pour poser un repère
## (le GPS trace la route), encore A sur le repère pour l'enlever. B ou le bouton de carte ferme.

signal waypoint_set(at: Vector2)
signal closed

const C := preload("res://scripts/render/palette.gd")
const CITY := preload("res://data/city.gd")
const ZOOMS := [120.0, 220.0, 420.0, 800.0, 1600.0]

var is_open := false
var map: Minimap
var _bounds := Rect2()
var _cursor := Vector2.ZERO
var _zoom := 2
var _base := {}
var _waypoint := Vector2.INF
var _label: Label
var _legend: Label
var _hint: Label


func _init(zone: Dictionary) -> void:
	name = "Carte"
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for d in ZoneWorld.districts_of(zone):
		var r := Rect2(d.x, d.y, d.w, d.h)
		_bounds = r if _bounds.size == Vector2.ZERO else _bounds.merge(r)
	map = Minimap.new(zone)
	map.big = true
	map.custom_minimum_size = Vector2.ZERO
	map.clip_contents = true


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = C.WATER_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	map.gui_input.connect(_mouse)
	add_child(map)
	var top := Hud.pill(Color(C.PAPER, 0.95))
	top.position = Vector2(16, 14)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", C.INK)
	top.add_child(_label)
	add_child(top)
	_label.set_meta("box", top)
	var leg := PanelContainer.new()
	leg.add_theme_stylebox_override("panel", Hud.round_box(Color(C.PAPER, 0.92), 16, 12))
	leg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leg.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leg.position = Vector2(-16, 14)
	_legend = Label.new()
	_legend.add_theme_font_size_override("font_size", 13)
	_legend.add_theme_color_override("font_color", C.INK)
	_legend.text = "A  armurerie\n€  commerce\n★  commerce à toi\nV  concession\nR  carrosserie\nB  banque\n◆  bijouterie\nM  ton studio\nH  mairie\nG  garage\n+  dispensaire\nP  commissariat\nD  docks\n⚓  bateau\n7  arrêt de bus\n!  contact\n▶  toi"
	leg.add_child(_legend)
	add_child(leg)
	var hint := Hud.pill(Color(C.INK, 0.85), 14)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position.y = -14
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", C.PAPER)
	hint.add_child(_hint)
	add_child(hint)


## base : l'état de la mini-carte (joueur, lieux, contacts, but, route) ; wp : repère actuel.
func open(base: Dictionary, wp: Vector2) -> void:
	_base = base.duplicate()
	_waypoint = wp
	_cursor = base.get("player", _bounds.get_center())
	is_open = true
	visible = true
	var pad := Controls.last_device == "gamepad"
	_hint.text = ("Stick : déplacer · %s / %s : zoom · %s : poser / enlever le repère · %s : fermer" % [
		Controls.pad("lb"), Controls.pad("rb"), Controls.pad("confirm"), Controls.pad("back")]) if pad else \
		"Flèches : déplacer · molette ou + / - : zoom · Entrée ou clic : repère · Échap : fermer"
	_refresh()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return
	var move := Controls.move()
	if move.length() > 0.1:
		_cursor += move * ZOOMS[_zoom] * 0.6 * delta
		_cursor = _cursor.clamp(_bounds.position, _bounds.end)
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	var handled := true
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map") or event.is_action_pressed("menu"):
		close()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("action"):
		_toggle_waypoint(_cursor)
	elif event.is_action_pressed("page_right") or (event is InputEventKey and event.pressed and event.keycode in [KEY_EQUAL, KEY_KP_ADD]):
		_set_zoom(_zoom - 1)
	elif event.is_action_pressed("page_left") or (event is InputEventKey and event.pressed and event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]):
		_set_zoom(_zoom + 1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_set_zoom(_zoom - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_set_zoom(_zoom + 1)
			MOUSE_BUTTON_LEFT:
				_toggle_waypoint(map._to_world(e.position))
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_cursor = (_cursor - e.relative / map._scale()).clamp(_bounds.position, _bounds.end)
		_refresh()


func _set_zoom(z: int) -> void:
	_zoom = clampi(z, 0, ZOOMS.size() - 1)
	_refresh()


## Pose un repère (sur un lieu proche s'il y en a un), ou l'enlève si on vise le repère actuel.
func _toggle_waypoint(at: Vector2) -> void:
	var snap := _place_near(at)
	if not snap.is_empty():
		at = snap.pos
	if _waypoint != Vector2.INF and _waypoint.distance_to(at) < ZOOMS[_zoom] * 0.05:
		_waypoint = Vector2.INF
	else:
		_waypoint = at
	waypoint_set.emit(_waypoint)
	_refresh()


func _place_near(at: Vector2) -> Dictionary:
	var best := {}
	var best_d: float = ZOOMS[_zoom] * 0.04
	for p: Dictionary in _base.get("places", []):
		var d: float = (p.pos as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best


func _refresh() -> void:
	map.span = ZOOMS[_zoom]
	var st := _base.duplicate()
	st.center = _cursor
	st.cursor = _cursor
	st.yaw = 0.0
	st.waypoint = _waypoint
	if _waypoint == Vector2.INF:
		st.erase("route")
	map.set_state(st)
	var place := _place_near(_cursor)
	var text := String(place.get("name", ""))
	if text == "":
		text = CITY.district_at(map.zone, _cursor)
	if _waypoint != Vector2.INF:
		var d: float = (_base.get("player", _cursor) as Vector2).distance_to(_waypoint)
		text += "  ·  repère à %d m" % roundi(d)
	_label.text = text
	(_label.get_meta("box") as Control).reset_size()

