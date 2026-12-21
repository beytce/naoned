extends RefCounted
## Magasin de vêtements (Maison Bobine, Cours des Dragées) : ce qu'on peut acheter pour changer
## l'apparence de son personnage. Chaque rayon a des modèles (et des couleurs) ; acheter un article
## remplace celui qu'on porte. Prix en euros.

## Couleurs proposées (nom affiché → teinte).
const COLORS := [
	["blanc", "#ebe8e1"], ["noir", "#2e2f35"], ["gris", "#8a8f94"], ["marine", "#2f3a52"],
	["rouge", "#a83f3f"], ["kaki", "#5f6e4a"], ["turquoise", "#5ec4b6"], ["moutarde", "#d0a94f"],
	["beige", "#c9b89a"], ["bordeaux", "#6e2f3a"], ["bleu ciel", "#8fb6d8"], ["rose", "#e39aa8"],
]
const PANTS_COLORS := [
	["jean", "#3a4a6a"], ["noir", "#2e3038"], ["gris", "#6b6f74"], ["beige", "#c4b597"],
	["marron", "#5a4e44"], ["marine", "#263248"], ["kaki", "#5f6e4a"], ["blanc", "#e6e3dc"],
]
const SHOES_COLORS := [
	["noires", "#2e2f35"], ["blanches", "#ebe8e1"], ["marron", "#5a3a28"], ["grises", "#8a8780"],
	["rouges", "#a83f3f"], ["bleues", "#3f5f8f"],
]

## Rayons, dans l'ordre du menu. models : [id, nom, prix] ; colors : liste de couleurs ou [] (sans couleur).
const SECTIONS := [
	{"id": "top", "name": "Haut", "colors": COLORS, "models": [
		["tee", "T-shirt", 25], ["hoodie", "Sweat à capuche", 45], ["coat", "Manteau", 110],
		["dress", "Robe", 80], ["suit", "Costume", 220]]},
	{"id": "pants", "name": "Pantalon", "colors": PANTS_COLORS, "models": [["pants", "Pantalon", 35]]},
	{"id": "shoes", "name": "Chaussures", "colors": SHOES_COLORS, "models": [["shoes", "Chaussures", 30]]},
	{"id": "hat", "name": "Chapeau", "colors": [], "models": [
		["", "Tête nue", 0], ["cap", "Casquette", 20], ["beret", "Béret", 25], ["beanie", "Bonnet", 15], ["sunhat", "Chapeau de paille", 30]]},
	{"id": "glasses", "name": "Lunettes", "colors": [], "models": [["", "Sans lunettes", 0], ["glasses", "Lunettes", 40]]},
	# Étape 17 : masques pour les casses (on le met et l'enlève avec une touche : voir Controls « mask »).
	{"id": "mask", "name": "Masque", "colors": COLORS, "models": [
		["", "Sans masque", 0], ["balaclava", "Cagoule", 35], ["bandana", "Bandana", 15], ["carnival", "Loup de carnaval", 25]]},
	{"id": "bag", "name": "Sac", "colors": COLORS, "models": [["", "Sans sac", 0], ["backpack", "Sac à dos", 35], ["bag", "Sac en bandoulière", 30]]},
]


static func section(id: String) -> Dictionary:
	for s: Dictionary in SECTIONS:
		if s.id == id:
			return s
	return {}


## L'apparence après avoir pris le modèle m (indice) et la couleur c (indice) d'un rayon.
static func apply(look: Dictionary, section_id: String, m: int, c: int) -> Dictionary:
	var out := look.duplicate(true)
	var s := section(section_id)
	var model: String = s.models[m][0]
	var color: String = s.colors[c][1] if not s.colors.is_empty() else ""
	match section_id:
		"top":
			out.outfit = model
			out.erase("coat")
			out.erase("tie")
			if model == "coat":
				out.coat = color
			else:
				out.shirt = color
			if model == "suit":
				out.pants = color
				out.tie = "#8a2f3a" if color != "#a83f3f" else "#2f4060"
		"pants":
			out.pants = color
		"shoes":
			out.shoes = color
		"hat":
			out.hair_style = model if model != "" else String(out.get("hair_base", "short"))
		"glasses":
			if model == "":
				out.erase("glasses")
			else:
				out.glasses = true
		"bag":
			out.erase("backpack")
			out.erase("bag")
			if model != "":
				out[model] = color
		"mask":
			out.erase("mask")
			out.erase("mask_color")
			if model != "":
				out.mask = model
				out.mask_color = color
	return out


## Ce que porte l'apparence dans un rayon : [indice du modèle, indice de la couleur].
static func current(look: Dictionary, section_id: String) -> Array:
	var s := section(section_id)
	var model := ""
	var color := ""
	match section_id:
		"top":
			model = String(look.get("outfit", "tee"))
			color = String(look.get("coat", "")) if model == "coat" else String(look.get("shirt", ""))
		"pants":
			model = "pants"
			color = String(look.get("pants", ""))
		"shoes":
			model = "shoes"
			color = String(look.get("shoes", ""))
		"hat":
			model = String(look.get("hair_style", ""))
		"glasses":
			model = "glasses" if look.get("glasses", false) else ""
		"bag":
			model = "backpack" if look.has("backpack") else ("bag" if look.has("bag") else "")
			color = String(look.get(model, "")) if model != "" else ""
		"mask":
			model = String(look.get("mask", ""))
			color = String(look.get("mask_color", ""))
	var m := 0
	for i in s.models.size():
		if s.models[i][0] == model:
			m = i
	var c := 0
	for i in s.colors.size():
		if Color(s.colors[i][1]).is_equal_approx(Color(color)) if color != "" else false:
			c = i
	return [m, c]


## Prix d'un article (0 : rien à payer, comme « tête nue »).
static func price(section_id: String, m: int) -> int:
	return int(section(section_id).models[m][2])
