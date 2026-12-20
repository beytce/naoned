class_name SkyLight
extends RefCounted
## La lumière suit l'heure : plein jour pastel, crépuscule rose-orangé, nuit bleu lavande
## (assez claire pour jouer). Réverbères et fenêtres s'allument (matériaux du décor).

## Teintes : jour, crépuscule (aube identique), nuit.
const SKY := [Color("#cfe7f5"), Color("#f6b8b0"), Color("#3a3a6e")]
const AMBIENT := [Color("#f4eefb"), Color("#f2d2d6"), Color("#a7a3d6")]
const AMBIENT_ENERGY := [0.74, 0.66, 0.52]
const SUN := [Color("#fff0dc"), Color("#ffb88a"), Color("#c4c8ff")]
const SUN_ENERGY := [0.5, 0.34, 0.14]
const FOG := [Color("#d9ecf6"), Color("#f3c3bb"), Color("#363c74")]

var env: Environment
var sun: DirectionalLight3D
## Matériaux du décor qui brillent la nuit (paramètre de shader « night »).
var glow_materials: Array[ShaderMaterial] = []


func _init(e: Environment, s: DirectionalLight3D) -> void:
	env = e
	sun = s


static func _blend(list: Array, dark: float) -> Variant:
	# 0 → jour, 0.5 → crépuscule, 1 → nuit.
	if dark <= 0.5:
		return lerp(list[0], list[1], dark * 2.0)
	return lerp(list[1], list[2], (dark - 0.5) * 2.0)


func apply(dark: float) -> void:
	env.background_color = _blend(SKY, dark)
	env.ambient_light_color = _blend(AMBIENT, dark)
	env.ambient_light_energy = _blend(AMBIENT_ENERGY, dark)
	env.fog_light_color = _blend(FOG, dark)
	sun.light_color = _blend(SUN, dark)
	sun.light_energy = _blend(SUN_ENERGY, dark)
	# Les lumières s'allument pendant le crépuscule.
	var lit := smoothstep(0.3, 0.8, dark)
	for m in glow_materials:
		m.set_shader_parameter("night", lit)
