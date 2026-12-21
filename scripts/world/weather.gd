class_name Weather
extends RefCounted
## Météo (étape 18) : beau temps, nuageux, pluie, orage. Le temps change toutes les quelques
## minutes (le plus souvent beau : c'est le Midi). La pluie monte et retombe doucement ; le sol
## se mouille sous la pluie puis sèche ; le vent forcit avec les nuages.
## Logique pure : l'affichage (ciel, gouttes, flaques, feuillages) et le son lisent l'état.

const RULES := preload("res://data/rules.gd")
const KINDS := ["clear", "cloudy", "rain", "storm"]
const NAMES := {"clear": "Beau temps", "cloudy": "Nuageux", "rain": "Pluie", "storm": "Orage"}
## Cible de chaque temps : nuages, pluie, vent (0…1).
const TARGETS := {
	"clear": [0.0, 0.0, 0.15],
	"cloudy": [0.65, 0.0, 0.35],
	"rain": [0.9, 0.6, 0.45],
	"storm": [1.0, 1.0, 0.85],
}

var kind := "clear"
## Valeurs actuelles, lissées.
var clouds := 0.0
var rain := 0.0
var wind := 0.15
## Sol mouillé : monte sous la pluie (une minute environ), sèche en quelques minutes.
var wet := 0.0
## Secondes avant le prochain changement de temps.
var left := 300.0
var rng := RandomNumberGenerator.new()


func _init(seed_value := 4242) -> void:
	rng.seed = seed_value
	left = rng.randf_range(RULES.WEATHER_SPELL[0], RULES.WEATHER_SPELL[1])


## Tire le prochain temps selon RULES.WEATHER_ODDS (le même temps peut revenir).
func _next() -> String:
	var total := 0.0
	for k: String in KINDS:
		total += float(RULES.WEATHER_ODDS[k])
	var r := rng.randf() * total
	for k: String in KINDS:
		r -= float(RULES.WEATHER_ODDS[k])
		if r <= 0.0:
			return k
	return "clear"


## Impose un temps (commande d'essai) ; instant=true saute la transition.
func force(k: String, instant := false) -> void:
	if not TARGETS.has(k):
		return
	kind = k
	left = rng.randf_range(RULES.WEATHER_SPELL[0], RULES.WEATHER_SPELL[1])
	if instant:
		var t: Array = TARGETS[k]
		clouds = t[0]
		rain = t[1]
		wind = t[2]
		wet = 1.0 if rain > 0.0 else 0.0


## Avance de delta secondes ; renvoie un évènement ("start_rain", "stop_rain") ou "".
func advance(delta: float) -> String:
	left -= delta
	if left <= 0.0:
		kind = _next()
		left = rng.randf_range(RULES.WEATHER_SPELL[0], RULES.WEATHER_SPELL[1])
	var t: Array = TARGETS[kind]
	var was_raining := rain > 0.15
	# Les nuages arrivent avant la pluie et repartent après elle.
	clouds = move_toward(clouds, t[0], delta / 40.0)
	var rain_goal: float = t[1] if clouds > 0.6 else 0.0
	rain = move_toward(rain, rain_goal, delta / 25.0)
	wind = move_toward(wind, t[2], delta / 30.0)
	if rain > 0.05:
		wet = minf(1.0, wet + delta * rain / RULES.WET_TIME)
	else:
		# Ça sèche plus vite au soleil.
		wet = maxf(0.0, wet - delta / (RULES.DRY_TIME * (1.0 + clouds)))
	var raining := rain > 0.15
	if raining and not was_raining:
		return "start_rain"
	if was_raining and not raining:
		return "stop_rain"
	return ""


## Adhérence de la route pour les voitures (1 au sec).
func road_wet() -> float:
	return wet


## Part des passants qui restent dehors (la pluie en fait rentrer).
func crowd() -> float:
	return 1.0 - 0.35 * rain


func snapshot() -> Dictionary:
	return {"kind": kind, "clouds": clouds, "rain": rain, "wind": wind, "wet": wet, "left": left}


func apply_save(d: Dictionary) -> void:
	if d.is_empty():
		return
	var k := String(d.get("kind", "clear"))
	kind = k if TARGETS.has(k) else "clear"
	clouds = clampf(float(d.get("clouds", 0.0)), 0.0, 1.0)
	rain = clampf(float(d.get("rain", 0.0)), 0.0, 1.0)
	wind = clampf(float(d.get("wind", 0.15)), 0.0, 1.0)
	wet = clampf(float(d.get("wet", 0.0)), 0.0, 1.0)
	left = clampf(float(d.get("left", 300.0)), 1.0, RULES.WEATHER_SPELL[1])
