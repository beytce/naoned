class_name SkyLight
extends RefCounted
## La lumière suit l'heure, façon cinéma : soleil franc et chaud, ombres froides et bleutées,
## heure dorée longue le matin et le soir (le soleil descend, les ombres s'allongent),
## nuit bleu nuit assez claire pour jouer. Réverbères et fenêtres s'allument.

## Teintes : jour, heure dorée / crépuscule, nuit.
const SKY := [Color("#a8d3ee"), Color("#f0b080"), Color("#1d2440")]
const AMBIENT := [Color("#bfd0e6"), Color("#d8c2b8"), Color("#7c86a8")]
const AMBIENT_ENERGY := [0.58, 0.56, 0.52]
const SUN := [Color("#fff0d2"), Color("#ffc491"), Color("#b4c0e0")]
const SUN_ENERGY := [0.92, 0.78, 0.16]
const FOG := [Color("#cfe3ee"), Color("#ecc4a0"), Color("#263048")]

var env: Environment
var sun: DirectionalLight3D
## Matériaux du décor qui brillent la nuit (paramètre de shader « night »).
var glow_materials: Array[ShaderMaterial] = []


func _init(e: Environment, s: DirectionalLight3D) -> void:
	env = e
	sun = s


static func _blend(list: Array, dark: float) -> Variant:
	# 0 → jour, 0.5 → heure dorée, 1 → nuit.
	if dark <= 0.5:
		return lerp(list[0], list[1], dark * 2.0)
	return lerp(list[1], list[2], (dark - 0.5) * 2.0)


## hour : heure de la journée (le soleil se déplace d'est en ouest).
func apply(dark: float, hour := 13.0) -> void:
	# L'heure dorée dure aussi un peu en début et fin de journée, avant le crépuscule.
	var golden := smoothstep(15.5, 19.5, hour) * 0.6 + (1.0 - smoothstep(6.5, 9.5, hour)) * 0.5
	var warmth := maxf(dark, golden)
	if dark >= 0.5:
		warmth = dark
	env.background_color = _blend(SKY, warmth)
	env.ambient_light_color = _blend(AMBIENT, warmth)
	env.ambient_light_energy = _blend(AMBIENT_ENERGY, warmth)
	env.fog_light_color = _blend(FOG, warmth)
	sun.light_color = _blend(SUN, warmth)
	sun.light_energy = _blend(SUN_ENERGY, dark)
	# Course du soleil : bas à l'est le matin, haut à midi, bas à l'ouest le soir.
	# Le soleil est au sud, comme en vrai : façades au sud (face à la caméra) en pleine lumière,
	# ombres vers le nord.
	var t := clampf((hour - 6.0) / 15.0, 0.0, 1.0)
	var elevation := lerpf(16.0, 62.0, sin(t * PI))
	var azimuth := lerpf(62.0, -62.0, t)
	if dark >= 0.99:
		elevation = 55.0
		azimuth = 25.0
	sun.rotation = Vector3(deg_to_rad(-elevation), deg_to_rad(azimuth), 0)
	env.glow_intensity = lerpf(0.35, 0.9, dark)
	# Les lumières s'allument pendant le crépuscule.
	var lit := smoothstep(0.3, 0.8, dark)
	for m in glow_materials:
		m.set_shader_parameter("night", lit)


## Météo par-dessus l'heure (à appeler après apply) : ciel couvert gris, soleil voilé, brume,
## sol mouillé et vent pour le shader du décor ; flash : éclair (0…1).
func weather(clouds: float, rain: float, wet: float, wind: float, flash := 0.0) -> void:
	var grey := Color("#8d96a3")
	var k := clouds * 0.8
	env.background_color = env.background_color.lerp(grey.darkened(0.25 * rain), k)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#a9b3c2"), k * 0.8)
	env.fog_light_color = env.fog_light_color.lerp(grey, k)
	env.fog_density = _base_fog * (1.0 + 2.5 * rain)
	sun.light_energy *= 1.0 - 0.72 * clouds
	sun.shadow_opacity = 1.0 - 0.65 * clouds
	env.ambient_light_energy = env.ambient_light_energy * (1.0 + 0.25 * clouds) + flash * 2.5
	var tint: Color = env.background_color
	for m in glow_materials:
		m.set_shader_parameter("wetness", wet)
		m.set_shader_parameter("rain", rain)
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("sky_tint", tint)


var _base_fog := -1.0


## Mémorise la brume de départ, que la météo épaissit.
func remember_base() -> void:
	_base_fog = env.fog_density
