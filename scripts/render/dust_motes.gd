class_name DustMotes
extends CPUParticles3D
## Poussière dorée qui flotte dans la lumière rasante (étape 32) : quelques grains, seulement à l'heure
## dorée et par temps sec. Affichage seulement.

var _mat := StandardMaterial3D.new()


func _init() -> void:
	name = "Poussiere"
	amount = 46
	lifetime = 9.0
	preprocess = 9.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(17, 2.6, 13)
	direction = Vector3(1, 0.25, 0.2)
	spread = 50.0
	gravity = Vector3(0, 0.01, 0)
	initial_velocity_min = 0.08
	initial_velocity_max = 0.32
	scale_amount_min = 0.5
	scale_amount_max = 1.3
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.25, 1))
	fade.add_point(Vector2(0.75, 1))
	fade.add_point(Vector2(1, 0))
	scale_amount_curve = fade
	var grain := SphereMesh.new()
	grain.radius = 0.035
	grain.height = 0.07
	grain.radial_segments = 5
	grain.rings = 3
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(1.0, 0.86, 0.58, 0.0)
	grain.material = _mat
	mesh = grain
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = false


## moment : heure de la lumière (SkyLight.moment, 1 = heure dorée) ; dry : 1 par temps sec.
func update(focus: Vector3, moment: float, dry: float, on: bool) -> void:
	var a := clampf(1.0 - absf(moment - 1.0) * 1.3, 0.0, 1.0) * dry if on else 0.0
	emitting = a > 0.02
	visible = emitting
	position = focus + Vector3(0, 2.8, 0)
	_mat.albedo_color.a = 0.6 * a
