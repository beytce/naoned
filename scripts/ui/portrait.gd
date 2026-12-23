class_name Portrait
extends SubViewportContainer
## Le personnage vu de près, à côté du menu d'essayage : un petit studio à part, toujours bien éclairé.
## close : cadré sur le visage ; sinon en pied. Le stick droit (ou J / L) le fait tourner.

const C := preload("res://scripts/render/palette.gd")

var close := false
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _model: CharacterModel
var _turn := 0.35
var _zoom := 0.0


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(330, 440)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#cfe3e4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff3e2")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 28, 0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 1.1
	_view.add_child(sun)
	_cam.fov = 22.0
	_view.add_child(_cam)


func show_look(look: Dictionary, masked := false) -> void:
	if _model:
		_model.queue_free()
	_model = CharacterModel.new(look)
	_model.set_mask(masked)
	if _model.clay:
		# Le héros garde sa posture et respire, sans gestes qui cacheraient ce qu'on essaie.
		_model.supple = true
		_model.vital().calm = false
	_view.add_child(_model)
	for i in (20 if _model.clay else 0):
		_model.animate(0.0, 0.05)
	_place(0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _model == null:
		return
	_turn += Controls.look_side() * delta * 2.6
	_zoom = lerpf(_zoom, 1.0 if close else 0.0, 1.0 - exp(-9.0 * delta))
	_place(delta)


func _place(delta: float) -> void:
	_model.rotation.y = -PI / 2.0 + _turn
	_model.animate(0.0, delta)
	var top := CharacterModel.HEAD_TOP * CharacterModel.SCALE
	var face := (CharacterModel.HEAD_Y + 0.03) * CharacterModel.SCALE
	var at := lerpf(top * 0.5, face, _zoom)
	var away := lerpf(top * 3.3, top * 1.95, _zoom)
	_cam.look_at_from_position(Vector3(0, at + away * 0.1, away), Vector3(0, at, 0))
