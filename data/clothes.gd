extends RefCounted
## Magasin de vêtements (Maison Bobine, Cours des Dragées) : ce qu'on peut acheter pour changer
## l'apparence de son personnage. Chaque rayon a des modèles (et des couleurs) ; acheter un article
## remplace celui qu'on porte. Prix en euros.

## Couleurs proposées (nom affiché → teinte).
const COLORS := [
	["blanc", "#ebe8e1"], ["noir", "#2e2f35"], ["gris", "#8a8f94"], ["marine", "#2f3a52"],
	["rouge", "#a83f3f"], ["kaki", "#5f6e4a"], ["turquoise", "#5ec4b6"], ["moutarde", "#d0a94f"],
	["beige", "#c9b89a"], ["bordeaux", "#6e2f3a"], ["bleu ciel", "#8fb6d8"], ["rose", "#e39aa8"],
	["lagon", "#2fae9f"], ["fauve", "#b98a4e"], ["écru", "#e4ded0"], ["pétrole", "#153f49"],
]
const PANTS_COLORS := [
	["jean", "#3a4a6a"], ["noir", "#2e3038"], ["gris", "#6b6f74"], ["beige", "#c4b597"],
	["marron", "#5a4e44"], ["marine", "#263248"], ["kaki", "#5f6e4a"], ["blanc", "#e6e3dc"],
	["bleu", "#4668a6"], ["brut", "#33466a"], ["nuit", "#2c3448"],
]
const SHOES_COLORS := [
	["noires", "#2e2f35"], ["blanches", "#ebe8e1"], ["marron", "#5a3a28"], ["grises", "#8a8780"],
	["rouges", "#a83f3f"], ["bleues", "#3f5f8f"],
	["rouge vif", "#d2473a"], ["cuir", "#6a4a32"], ["brique", "#7a2f26"],
]

## Rayons, dans l'ordre du menu. models : [id, nom, prix] ; colors : liste de couleurs ou [] (sans couleur).
const SECTIONS := [
	{"id": "top", "name": "Haut", "colors": COLORS, "models": [
		["tee", "T-shirt", 25], ["hoodie", "Sweat à capuche", 45], ["coat", "Manteau", 110],
		["dress", "Robe", 80], ["suit", "Costume", 220],
		["shirt", "Chemise", 40], ["jacket", "Blouson", 90], ["vest", "Gilet", 70], ["overalls", "Salopette", 60], ["tank", "Débardeur", 15]]},
	{"id": "pants", "name": "Pantalon", "colors": PANTS_COLORS, "models": [
		["pants", "Pantalon", 35], ["cuff", "Pantalon retroussé", 40], ["wide", "Pantalon large", 40], ["shorts", "Bermuda", 25]]},
	{"id": "shoes", "name": "Chaussures", "colors": SHOES_COLORS, "models": [
		["sneaker", "Baskets", 30], ["dress", "Souliers", 60], ["boot", "Bottines", 70], ["sandal", "Sandales", 20], ["flat", "Ballerines", 35]]},
	{"id": "hat", "name": "Chapeau", "colors": COLORS, "models": [
		["", "Tête nue", 0], ["cap", "Casquette", 20], ["beret", "Béret", 25], ["beanie", "Bonnet", 15], ["sunhat", "Chapeau de paille", 30], ["scarf", "Foulard", 20]]},
	{"id": "glasses", "name": "Lunettes", "colors": [], "models": [["", "Sans lunettes", 0], ["round", "Lunettes rondes", 40],
		["square", "Lunettes carrées", 40], ["shades", "Lunettes de soleil", 35]]},
	# Étape 17 : masques pour les casses (on le met et l'enlève avec une touche : voir Controls « mask »).
	{"id": "mask", "name": "Masque", "colors": COLORS, "models": [
		["", "Sans masque", 0], ["balaclava", "Cagoule", 35], ["bandana", "Bandana", 15], ["carnival", "Loup de carnaval", 25]]},
	{"id": "bag", "name": "Sac", "colors": COLORS, "models": [["", "Sans sac", 0], ["backpack", "Sac à dos", 35], ["bag", "Sac en bandoulière", 30]]},
]

## Étape 40 : le foulard du héros. Il est à lui : il se noue et s'enlève dans la garde-robe, la boutique n'en vend pas.
const SCARF := "#b3322a"
const NECK := {"id": "neck", "name": "Au cou", "colors": [], "models": [["", "Sans foulard", 0], ["knot", "Foulard garance", 0]]}


## Les rayons de la garde-robe : ceux de la boutique, et le foulard.
static func at_home() -> Array:
	return [SECTIONS[0], NECK] + SECTIONS.slice(1)


static func section(id: String) -> Dictionary:
	if id == "neck":
		return NECK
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
			out.erase("pattern")
			if model == "dress":
				# Robe : jambes nues.
				out.erase("legs")
			if model in ["coat", "jacket", "vest"]:
				out.coat = color
			else:
				out.shirt = color
			if model == "suit":
				out.pants = color
				out.tie = "#8a2f3a" if color != "#a83f3f" else "#2f4060"
		"pants":
			out.pants = color
			out.legs = model
		"shoes":
			out.shoes = color
			out.footwear = model
		"hat":
			out.hair_style = model if model != "" else String(out.get("hair_base", "short"))
			out.erase("cap")
			out.erase("band")
			if model != "":
				# La teinte du chapeau (du ruban pour la paille).
				out["band" if model == "sunhat" else "cap"] = color
		"neck":
			out.neck = SCARF if model != "" else ""
		"glasses":
			if model == "":
				out.erase("glasses")
			else:
				out.glasses = model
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
			color = String(look.get("coat", "")) if model in ["coat", "jacket", "vest"] else String(look.get("shirt", ""))
		"pants":
			model = String(look.get("legs", "pants"))
			color = String(look.get("pants", ""))
		"shoes":
			model = String(look.get("footwear", "sneaker"))
			color = String(look.get("shoes", ""))
		"hat":
			model = String(look.get("hair_style", ""))
			color = String(look.get("band" if model == "sunhat" else "cap", ""))
		"neck":
			model = "knot" if String(look.get("neck", "")) != "" else ""
		"glasses":
			var g: Variant = look.get("glasses", "")
			model = String(g) if g is String else ("round" if g else "")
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


## L'article porté dans un rayon, [rayon, modèle, couleur] ; [] si rien, ou si ce n'est pas un article
## du magasin (le pantalon d'un costume, par exemple).
static func worn(look: Dictionary, section_id: String) -> Array:
	var now := current(look, section_id)
	if price(section_id, now[0]) == 0:
		return []
	var again := apply(look, section_id, now[0], now[1])
	for k in again:
		if k != "tie" and not (section_id == "top" and k == "pants") and not k in ["legs", "footwear"] and str(again[k]) != str(look.get(k, "")):
			return []
	return [section_id, now[0], now[1]]


## Prix d'un article (0 : rien à payer, comme « tête nue »).
static func price(section_id: String, m: int) -> int:
	return int(section(section_id).models[m][2])
