class_name CarPreview
extends SubViewportContainer
## La voiture vue de près, sur un plateau qui tourne, à côté du menu de la concession ou de la carrosserie.
## Un petit studio à part, toujours bien éclairé. Le stick droit (ou J / L) la fait tourner à la main.

var _view := SubViewport.new()
var _cam := Camera3D.new()
var _table := Node3D.new()
var _model: VehicleModel
var _what := ""
var _turn := 0.7


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(400, 290)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 0.95
	_view.add_child(sun)
	_cam.fov = 26.0
	_view.add_child(_cam)
	_view.add_child(_table)
	var disc := MeshInstance3D.new()
	var round_top := CylinderMesh.new()
	round_top.top_radius = 3.1
	round_top.bottom_radius = 3.2
	round_top.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b98f5e")
	round_top.material = mat
	disc.mesh = round_top
	disc.position.y = -0.09
	_table.add_child(disc)


func show_car(style: String, color: Color) -> void:
	var what := style + color.to_html(false)
	if what == _what:
		return
	_what = what
	if _model:
		_model.queue_free()
	_model = VehicleModel.new(color, style)
	_table.add_child(_model)
	var spec: Dictionary = VehicleModel.VEHICLES.spec(style)
	var away: float = 4.6 + float(spec.length) * 1.3
	_cam.look_at_from_position(Vector3(0, 2.5 + float(spec.length) * 0.22, away), Vector3(0, 0.55, 0))


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_turn += (0.45 + Controls.look_side() * 2.6) * delta
		_table.rotation.y = _turn
