class_name SkyLight
extends RefCounted
## La lumière suit l'heure, façon cinéma : soleil franc et chaud, ombres froides et bleutées,
## heure dorée longue le matin et le soir (le soleil descend, les ombres s'allongent),
## nuit bleu lavande assez claire pour jouer. Réverbères et fenêtres s'allument.

## Teintes : jour, heure dorée / crépuscule, nuit.
const SKY := [Color("#bfe3f7"), Color("#f7b49c"), Color("#2f3468")]
const AMBIENT := [Color("#c7d6f2"), Color("#e9c3cf"), Color("#a3a3dc")]
const AMBIENT_ENERGY := [0.5, 0.48, 0.5]
const SUN := [Color("#fff0d4"), Color("#ffad6e"), Color("#c4c8ff")]
const SUN_ENERGY := [1.05, 0.8, 0.16]
const FOG := [Color("#d4ebf7"), Color("#f6bba5"), Color("#363c74")]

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
	# Les ombres restent tournées vers le nord, loin de la caméra.
	var t := clampf((hour - 6.0) / 15.0, 0.0, 1.0)
	var elevation := lerpf(16.0, 62.0, sin(t * PI))
	var azimuth := lerpf(150.0, 250.0, t)
	if dark >= 0.99:
		elevation = 55.0
		azimuth = 200.0
	sun.rotation = Vector3(deg_to_rad(-elevation), deg_to_rad(azimuth), 0)
	env.glow_intensity = lerpf(0.35, 0.9, dark)
	# Les lumières s'allument pendant le crépuscule.
	var lit := smoothstep(0.3, 0.8, dark)
	for m in glow_materials:
		m.set_shader_parameter("night", lit)
