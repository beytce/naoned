class_name SkyLight
extends RefCounted
## La lumière suit l'heure, façon maquette photographiée (étape 33) : soleil chaud et rasant, ombres
## bleu-violet jamais grises, heure dorée longue le soir, crépuscule prune, nuit bleu nuit où les
## lanternes éclairent vraiment (NightLights).
## Quatre moments : 0 plein jour, 1 heure dorée, 2 crépuscule, 3 nuit ; entre deux, on mélange.

const SKY := [Color("#9cc4de"), Color("#e79a63"), Color("#7a5a8e"), Color("#141c3a")]
## Ce qui éclaire les ombres : le ciel (bleu-violet), et par-dessous le rebond du sol chaud (fill).
const AMBIENT := [Color("#b4c4e4"), Color("#9a90d8"), Color("#6c68bd"), Color("#5566b4")]
const AMBIENT_ENERGY := [0.44, 0.42, 0.52, 0.78]
const SUN := [Color("#fff2d6"), Color("#ffc07c"), Color("#ff7a4a"), Color("#8fa6e8")]
const SUN_ENERGY := [1.5, 1.7, 0.66, 0.34]
const FILL := [Color("#fff0d4"), Color("#ffae7a"), Color("#d98aa0"), Color("#5a6cc0")]
const FILL_ENERGY := [0.13, 0.13, 0.12, 0.07]
const FOG := [Color("#cfe0ea"), Color("#e9a578"), Color("#7d6196"), Color("#1d2748")]
const FOG_DENSITY := [0.0003, 0.0010, 0.0020, 0.0018]
const EXPOSURE := [0.80, 0.82, 0.98, 1.18]
## Le soleil n'est jamais dans le dos de la caméra : il vient toujours d'un côté (degrés au moins, au plus),
## pour que les ombres traversent la rue au lieu de se cacher derrière les objets. Il change de côté en début
## d'après-midi, en moins de deux heures de jeu.
const ASIDE := 38.0
const ASIDE_FAR := 66.0
const SIDE_FROM := 12.4
const SIDE_TO := 14.2
const HIGHEST := 42.0

var env: Environment
var sun: DirectionalLight3D
## Rebond chaud, sans ombre, face au soleil (créé ici, à ajouter à la scène).
var fill := DirectionalLight3D.new()
## Matériaux du décor qui brillent la nuit (paramètre de shader « night »).
var glow_materials: Array[ShaderMaterial] = []
## Lanternes et vitrines allumées : 0…1.
var lit := 0.0
## Moment de la journée (0…3) après le dernier apply().
var moment := 0.0


var mist := 0.0


func _init(e: Environment, s: DirectionalLight3D) -> void:
	env = e
	sun = s
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	fill.name = "Rebond"


static func _blend(list: Array, m: float) -> Variant:
	var i := clampi(floori(m), 0, list.size() - 2)
	return lerp(list[i], list[i + 1], clampf(m - i, 0.0, 1.0))


## Moment de la journée : la lumière dore dès le milieu de l'après-midi, le crépuscule suit l'obscurité.
static func moment_at(dark: float, hour: float) -> float:
	var golden := smoothstep(14.5, 18.6, hour) if hour > 12.0 else 0.85 * (1.0 - smoothstep(7.5, 10.0, hour))
	if dark <= 0.0:
		return golden
	return maxf(golden, 1.0) + (dark * 2.0 if dark <= 1.0 else 2.0)


## Côté d'où vient le soleil (degrés ; positif : de l'est, il éclaire vers la gauche de l'écran).
static func azimuth_at(hour: float) -> float:
	var t := clampf((hour - 6.0) / 15.0, 0.0, 1.0)
	var away := lerpf(ASIDE, ASIDE_FAR, pow(absf(t - 0.5) * 2.0, 1.5))
	return away * lerpf(1.0, -1.0, smoothstep(SIDE_FROM, SIDE_TO, hour))


## hour : heure de la journée (le soleil se déplace d'est en ouest).
func apply(dark: float, hour := 13.0) -> void:
	var m := moment_at(dark, hour)
	moment = m
	env.background_color = _blend(SKY, m)
	env.ambient_light_color = _blend(AMBIENT, m)
	env.ambient_light_energy = _blend(AMBIENT_ENERGY, m)
	env.fog_light_color = _blend(FOG, m)
	env.fog_density = _blend(FOG_DENSITY, m)
	env.tonemap_exposure = _blend(EXPOSURE, m)
	sun.light_color = _blend(SUN, m)
	sun.light_energy = _blend(SUN_ENERGY, m)
	fill.light_color = _blend(FILL, m)
	fill.light_energy = _blend(FILL_ENERGY, m)
	# Course du soleil : bas à l'est le matin, plus haut à midi, bas à l'ouest le soir, toujours un peu au sud
	# (façades face à la caméra éclairées) et toujours de côté. Jamais très haut : les ombres restent longues.
	var t := clampf((hour - 6.0) / 15.0, 0.0, 1.0)
	var elevation := lerpf(22.0, HIGHEST, sin(t * PI))
	var azimuth := azimuth_at(hour)
	if m >= 2.0:
		# La lune prend le relais, de l'autre côté.
		var k := smoothstep(2.0, 3.0, m)
		elevation = lerpf(elevation, 52.0, k)
		azimuth = lerpf(azimuth, 38.0, k)
	sun.rotation = Vector3(deg_to_rad(-elevation), deg_to_rad(azimuth), 0)
	fill.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(azimuth * -0.6), 0)
	sun.shadow_opacity = 1.0
	env.glow_intensity = lerpf(0.35, 0.8, smoothstep(0.6, 2.4, m))
	# Les lanternes s'allument dès la fin de l'heure dorée.
	lit = smoothstep(0.75, 1.7, m)
	for g in glow_materials:
		g.set_shader_parameter("night", lit)


## Météo par-dessus l'heure (à appeler après apply) : ciel couvert gris, soleil voilé, brume,
## sol mouillé et vent pour le shader du décor ; flash : éclair (0…1).
func weather(clouds: float, rain: float, wet: float, wind: float, flash := 0.0) -> void:
	var grey := Color("#8b8a9c")
	var k := clouds * 0.8 * (1.0 - 0.6 * smoothstep(2.0, 3.0, moment))
	env.background_color = env.background_color.lerp(grey.darkened(0.25 * rain), k)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#a5a6c0"), k * 0.7)
	env.fog_light_color = env.fog_light_color.lerp(grey, k)
	env.fog_density *= 1.0 + 1.5 * rain
	# Brume de mer (l'histoire de Célestin) : le large se dissout.
	if mist > 0.0:
		env.fog_density = lerpf(env.fog_density, 0.0135, mist)
		env.fog_light_color = env.fog_light_color.lerp(Color("#5b6b86"), 0.6 * mist)
	sun.light_energy *= 1.0 - 0.72 * clouds
	sun.shadow_opacity = 1.0 - 0.6 * clouds
	env.ambient_light_energy = env.ambient_light_energy * (1.0 + 0.35 * clouds) + flash * 2.5
	var tint: Color = env.background_color
	for m in glow_materials:
		m.set_shader_parameter("wetness", wet)
		m.set_shader_parameter("rain", rain)
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("sky_tint", tint)


## Dans une boutique (k : 0 dehors … 1 dedans, après apply et weather) : la rue baisse d'un ton, la pièce est
## éclairée par ses lampes (Rooms).
## Une grande salle fermée (étape 41) : ses veilleuses seulement (1 : toutes ses lampes).
var hall_dim := 1.0


func indoors(k: float) -> void:
	if k <= 0.0:
		return
	sun.light_energy *= 1.0 - 0.35 * k
	fill.light_energy *= 1.0 - 0.6 * k
	# (Navigateur : contrastes plus durs, la salle garde sa lumière d'ambiance.)
	env.ambient_light_energy *= 1.0 - (0.38 if RenderingServer.get_rendering_device() else -0.25) * k
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#b9a3c4"), 0.6 * k)
	env.fog_density *= 1.0 - 0.6 * k
	env.tonemap_exposure = lerpf(env.tonemap_exposure, 0.95, k)
	if hall_dim < 1.0:
		env.ambient_light_color = env.ambient_light_color.lerp(Color("#5f74b4"), 0.85 * (1.0 - hall_dim) * k)
		env.ambient_light_energy *= lerpf(0.62, 1.0, hall_dim)
