class_name DayClock
extends RefCounted
## L'heure qu'il est dans la ville. Une journée dure RULES.DAY_LENGTH secondes réelles.
## Aucun affichage ici : la lumière (render/sky_light.gd) et l'interface lisent l'heure.

const RULES := preload("res://data/rules.gd")

## Heure de 0 à 24 (21.5 = 21 h 30).
var hour := RULES.START_HOUR


func advance(delta: float) -> void:
	hour = fposmod(hour + delta * 24.0 / RULES.DAY_LENGTH, 24.0)


## 0 en plein jour, 1 en pleine nuit, entre les deux à l'aube et au crépuscule.
func darkness() -> float:
	return darkness_at(hour)


static func darkness_at(h: float) -> float:
	var d := RULES.DUSK
	if h >= RULES.NIGHT_FROM or h < RULES.NIGHT_TO:
		return 1.0
	if h >= RULES.NIGHT_FROM - d:
		return (h - (RULES.NIGHT_FROM - d)) / d
	if h < RULES.NIGHT_TO + d:
		return 1.0 - (h - RULES.NIGHT_TO) / d
	return 0.0


func is_night() -> bool:
	return darkness() >= 0.5


## Ouvert entre from et to (heures ; to < from : ouvert la nuit, à cheval sur minuit).
static func open_at(h: float, hours: Array) -> bool:
	if hours.size() != 2:
		return true
	var from := float(hours[0])
	var to := float(hours[1])
	if from <= to:
		return h >= from and h < to
	return h >= from or h < to


func is_open(hours: Array) -> bool:
	return open_at(hour, hours)


## « 21 h 05 »
func text() -> String:
	var minutes := int(hour * 60.0) % 1440
	return "%d h %02d" % [minutes / 60, minutes % 60]
