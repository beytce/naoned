class_name ChopShop
extends RefCounted
## Garage clandestin : on y revend les voitures volées. Le prix baisse avec les dégâts ;
## une voiture de police vaut plus. Le garagiste refuse les voitures connues du quartier,
## les clients poursuivis par la police, et il lui faut du temps entre deux voitures.

const LINES := {
	"offer": ["Joli modèle. %d €, ça te va ?", "Je t'en donne %d €. Cash, pas de questions.", "%d €. C'est mon dernier prix."],
	"thanks": ["Affaire conclue.", "Demain, sa propre mère ne la reconnaîtra pas.", "Reviens quand tu veux, par la porte de derrière."],
	"talk": ["Amène-moi des voitures, je paie cash. Pas de questions.", "Plus elle est propre, plus je paie.", "Une voiture de police ? Ça, ça se paie bien."],
}

var def := {}
var area := Rect2()
## Secondes avant que l'atelier reprenne une voiture.
var wait := 0.0


func _init(zone: Dictionary) -> void:
	def = zone.get("chop_shop", {})
	if not def.is_empty():
		area = Rect2(def.x, def.y, def.w, def.h)


func enabled() -> bool:
	return not def.is_empty()


func in_area(v: Vehicle) -> bool:
	return enabled() and area.has_point(v.pos2)


func update(delta: float) -> void:
	wait = maxf(0.0, wait - delta)


## Prix proposé : arrondi à 10 €, réduit selon l'état de la voiture.
func price(v: Vehicle) -> int:
	var base: float = def.price_police if v.police else float(def.get("price_styles", {}).get(v.style, def.price))
	var p := int(round(base * clampf(v.health / Vehicle.MAX_HEALTH, 0.0, 1.0) / 10.0) * 10)
	return maxi(int(def.price_min), p)


## Pourquoi le garagiste refuse ("" s'il accepte). ordered : c'est la voiture qu'il a commandée
## (il la prend même si l'atelier est plein).
func refusal(v: Vehicle, stars: int, ordered := false) -> String:
	if v.two_wheels and not v.motorbike:
		return "Un deux-roues de location ? Ça ne vaut rien, rapporte-le à sa borne."
	if v.kind == "own":
		return "C'est la tienne, ta voiture ! Va la revendre à la concession."
	if v.kind == "zone":
		return "Celle-là, tout le quartier la connaît. Je n'y touche pas."
	if stars > 0:
		return "Pas avec les flics aux trousses ! Sème-les d'abord."
	if wait > 0 and not ordered:
		return "L'atelier est plein. Reviens dans %d min." % ceili(wait / 60.0)
	return ""


## Vend la voiture : renvoie le prix (le jeu retire la voiture et paie).
func sell(v: Vehicle) -> int:
	wait = float(def.wait)
	return price(v)
