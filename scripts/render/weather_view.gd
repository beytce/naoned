class_name WeatherView
extends Node3D
## Pluie à l'écran (étape 18) : gouttes qui tombent autour de la caméra (penchées par le vent),
## ronds d'éclaboussures au sol, éclairs pendant l'orage. Lit Weather ; ne décide de rien.

const AREA := 34.0
const HEIGHT := 20.0

var _drops: CPUParticles3D
var _splash: CPUParticles3D
var _level := -1
var _flash := 0.0
var _next_flash := 8.0
var _rng := RandomNumberGenerator.new()
## Éclair qui vient d'avoir lieu (le jeu fait gronder le tonnerre un peu après).
var struck := false


func _init() -> void:
	name = "Pluie"
	_rng.seed = 91
	_drops = CPUParticles3D.new()
	_drops.local_coords = false
	_drops.emitting = false
	_drops.lifetime = 1.0
	_drops.preprocess = 1.0
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drops.emission_box_extents = Vector3(AREA, 0.5, AREA)
	_drops.direction = Vector3(0, -1, 0)
	_drops.spread = 3.0
	_drops.gravity = Vector3.ZERO
	_drops.initial_velocity_min = 21.0
	_drops.initial_velocity_max = 25.0
	_drops.particle_flag_align_y = true
	var drop := BoxMesh.new()
	drop.size = Vector3(0.022, 0.75, 0.022)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.82, 0.87, 0.95, 0.32)
	drop.material = dm
	_drops.mesh = drop
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drops)

	_splash = CPUParticles3D.new()
	_splash.local_coords = false
	_splash.emitting = false
	_splash.lifetime = 0.35
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_splash.emission_box_extents = Vector3(18.0, 0.0, 18.0)
	_splash.direction = Vector3(0, 1, 0)
	_splash.initial_velocity_min = 0.0
	_splash.initial_velocity_max = 0.0
	_splash.gravity = Vector3.ZERO
	_splash.scale_amount_min = 0.4
	_splash.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.2))
	grow.add_point(Vector2(1, 1.0))
	_splash.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.55))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	_splash.color_ramp = fade
	var ring := PlaneMesh.new()
	ring.size = Vector2(0.32, 0.32)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.vertex_color_use_as_albedo = true
	rm.albedo_texture = _ring_texture()
	ring.material = rm
	_splash.mesh = ring
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)


## Petit anneau clair (rond d'éclaboussure), dessiné une fois.
static func _ring_texture() -> ImageTexture:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			var a := clampf(1.0 - absf(d - 0.75) / 0.18, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.9, 0.94, 1.0, a))
	return ImageTexture.create_from_image(img)


## focus : point au sol au centre de la vue ; ground : hauteur du sol là ; w : Weather.
## Renvoie l'intensité de l'éclair en cours (0…1) pour la lumière.
func update(delta: float, focus: Vector2, ground: float, w: Weather, inside: bool) -> float:
	var level := 0 if w.rain < 0.05 else (1 if w.rain < 0.4 else (2 if w.rain < 0.75 else 3))
	if level != _level:
		_level = level
		_drops.emitting = level > 0
		_splash.emitting = level > 0
		if level > 0:
			_drops.amount = [0, 700, 1500, 2600][level]
			_splash.amount = [0, 60, 140, 260][level]
	# Le vent penche la pluie.
	var lean := 0.12 + 0.45 * w.wind
	_drops.direction = Vector3(lean, -1.0, lean * 0.4).normalized()
	_drops.global_position = Vector3(focus.x - lean * HEIGHT, ground + HEIGHT, focus.y - lean * HEIGHT * 0.4)
	_splash.global_position = Vector3(focus.x, ground + 0.2, focus.y)
	# Dedans, on ne voit pas tomber la pluie à travers le toit (la caméra plonge sur la pièce).
	_drops.visible = not inside
	_splash.visible = not inside
	# Éclairs pendant l'orage.
	struck = false
	_flash = maxf(0.0, _flash - delta * 5.0)
	if w.rain > 0.75:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = _rng.randf_range(14.0, 38.0)
			_flash = 1.0
			struck = true
	# Un éclair, c'est deux lueurs rapprochées.
	var f := _flash
	if f > 0.0 and f < 0.55:
		f *= 0.4
	return f
