class_name Reputation
extends RefCounted
## Réputation auprès des bandes de la ville (étape 20.8), de -100 (ennemi juré) à 100 (des leurs).
## Monte avec les services rendus (boulots, missions), baisse quand on s'en prend à leurs membres.
## Effets : détesté (≤ -40), la bande attaque à vue sur son territoire ; apprécié (≥ 30), ses
## membres saluent et de nouvelles missions s'ouvrent. Aucun affichage ici.

const NAMES := {"melon": "Chapeaux-Melon", "lapins": "Lapins", "vigiles": "Vigiles des Hauts-Pralines"}
const HOSTILE := -40
const LIKED := 30
const ALLY := 70

var rep := {}


func get_rep(id: String) -> int:
	return int(rep.get(id, 0))


## Change la réputation ; renvoie le nouveau palier s'il a changé, "" sinon.
func change(id: String, amount: int) -> String:
	var before := level(id)
	rep[id] = clampi(get_rep(id) + amount, -100, 100)
	var after := level(id)
	return after if after != before else ""


func level(id: String) -> String:
	var r := get_rep(id)
	if r <= HOSTILE:
		return "ennemi"
	if r < 0:
		return "méfiant"
	if r >= ALLY:
		return "allié"
	if r >= LIKED:
		return "apprécié"
	return "neutre"


func hostile_gangs() -> Array:
	return NAMES.keys().filter(func(id): return get_rep(id) <= HOSTILE)


func liked(id: String) -> bool:
	return get_rep(id) >= LIKED


func to_save() -> Dictionary:
	return rep.duplicate()


func from_save(d: Dictionary) -> void:
	rep = {}
	for id in d:
		rep[String(id)] = clampi(int(d[id]), -100, 100)
