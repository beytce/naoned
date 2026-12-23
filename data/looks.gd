extends RefCounted
## Apparence des habitants. NAMED : chaque personnage nommé a son look à lui (reconnaissable de loin).
## random : un passant crédible (âge, silhouette, visage, coiffure et tenue qui vont ensemble).
## Clés d'une apparence : voir CharacterModel._init.

const SKINS := ["#f0c8a6", "#e8b890", "#d9a077", "#c98d62", "#a96f47", "#7d4e33", "#5f3a28", "#efbf9a"]
const HAIRS := ["#4a3022", "#2a2020", "#7e5230", "#c9984f", "#6b3420", "#37251c", "#a34f28", "#221b1d"]
const GREYS := ["#d9d5cd", "#b5b1ab", "#efece6", "#8f8c8a"]
const IRIS := ["#7a4a26", "#5a3a22", "#6b8f3a", "#4a7fa8", "#8a6a2a"]
const TOPS := ["#e9e3d6", "#2f4468", "#7fa3bd", "#c2473c", "#5f7a45", "#d3b98a", "#3d3c44", "#5b86b8", "#f1ece0", "#cf7a45", "#3f8076",
	"#e0ae3f", "#8e4a62", "#d98aa0", "#6f5a94"]
const PANTS := ["#4668a6", "#35507f", "#33363f", "#666a72", "#9c8155", "#5e5046", "#cdb98f", "#2b3a57", "#7a8a58"]
const COATS := ["#b98a4e", "#5a6f86", "#33343c", "#8a5140", "#5f7350", "#c9b48c", "#7a3f4a"]
const LEATHER := ["#8f5f38", "#6e3a2e", "#33333a", "#cbb894", "#4f6a80"]
const SHOES := ["#33343a", "#ece6da", "#6a4229", "#c2473c", "#3f6aa0", "#8a8780"]
const HATS := ["#c2473c", "#2f4468", "#e0ae3f", "#3f8076", "#33343c", "#8e4a62", "#d3b98a", "#5f7a45"]

const NAMED := {
	# — Vieux-Carillon —
	"Monsieur Nougat": {"skin": "#e9b48e", "shirt": "#c9606f", "pants": "#453b52", "hair": "#e4ded2", "hair_style": "bald", "head": "d", "eyes": "set",
		"brows": "setsoft", "mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "apron", "apron": "#efe4cc", "towel": "#f7f1e4", "shoes": "#3a2a26",
		"scale": 1.0, "clay": true, "role": "keeper"},
	"Monsieur Bigoudi": {"skin": "#c98d62", "shirt": "#f1ece0", "pants": "#33363f", "hair": "#d9688f", "hair_style": "quiff", "head": "c", "eyes": "open",
		"brows": "thin", "mouth": "smile", "beard": "moustache", "beard_color": "#2a2020", "body": "m", "outfit": "vest", "coat": "#7a56a8", "legs": "pants",
		"footwear": "dress", "shoes": "#26222c", "glasses": "round", "scale": 1.0},
	"Madame Poivre": {"skin": "#cf9a73", "shirt": "#5a5580", "pants": "#4a4458", "hair": "#cfcad6", "hair_style": "bun", "head": "c", "eyes": "half",
		"brows": "stern", "mouth": "flat", "body": "f", "outfit": "vest", "coat": "#6a6f45", "legs": "pants", "footwear": "boot", "shoes": "#4a3426", "glasses": "square", "scale": 1.05},
	"Madame Nougatine": {"skin": "#f1c6a5", "shirt": "#f1ece0", "pants": "#2e3038", "hair": "#b8b4b0", "hair_style": "bun", "head": "c", "eyes": "half",
		"brows": "thin", "mouth": "flat", "body": "f", "outfit": "suit", "coat": "#55624a", "tie": "#8a5140", "footwear": "flat", "shoes": "#33303d", "glasses": "square", "scale": 0.97},
	"Pivoine": {"skin": "#dcaa80", "shirt": "#e39aa8", "pants": "#2e3038", "hair": "#d9688f", "hair_style": "bun", "head": "a", "eyes": "lash",
		"brows": "stern", "mouth": "smirk", "body": "f", "outfit": "hoodie", "legs": "wide", "footwear": "sneaker", "shoes": "#f1ece0", "scale": 0.97},
	"Chef Montclar": {"skin": "#efbf9a", "shirt": "#e9e3d6", "pants": "#2f3a52", "hair": "#b5b1ab", "hair_style": "buzz", "head": "d", "eyes": "half",
		"brows": "bushy", "mouth": "flat", "beard": "moustache", "body": "b", "outfit": "suit", "coat": "#2f3a52", "tie": "#7a2f38", "shoes": "#26222c", "scale": 1.05},
	"Gégé": {"skin": "#b87a50", "shirt": "#e8e0cf", "pants": "#3f66a8", "hair": "#2b2228", "hair_style": "beret", "cap": "#33415f", "head": "b", "eyes": "open",
		"brows": "thick", "mouth": "smirk", "beard": "brush", "body": "b", "outfit": "overalls", "shoes": "#5a3a28", "scale": 1.08, "pattern": "stripe"},
	"Basile": {"skin": "#e6b48c", "shirt": "#3a3550", "pants": "#33303d", "hair": "#c07a35", "hair_style": "side", "head": "c", "eyes": "half", "brows": "thin",
		"mouth": "smirk", "beard": "goatee", "outfit": "coat", "coat": "#6a4a74", "shoes": "#2b2830", "scale": 1.02},
	# — Quais —
	"Brigadière Mistral": {"skin": "#cf9a73", "shirt": "#7fa3cf", "pants": "#26314a", "hair": "#2a2020", "hair_style": "police", "hat_hair": "long", "cap": "#2f4170", "head": "a",
		"eyes": "lash", "brows": "stern", "mouth": "lips", "lips": "#b8545a", "body": "f", "outfit": "uniform", "scale": 1.0},
	"Madame Bobine": {"skin": "#e6bb98", "shirt": "#a13f5c", "pants": "#3a3040", "hair": "#a5532e", "hair_style": "bob", "head": "c", "eyes": "lash", "brows": "thin",
		"mouth": "lips", "body": "f", "outfit": "dress", "pattern": "dots", "glasses": "round", "frame": "#d9a441", "shoes": "#2e2a33", "scale": 1.0},
	"Madame Merlu": {"skin": "#f0c3a0", "shirt": "#3f8f86", "pants": "#3a5a6a", "hair": "#d7d0c8", "hair_style": "scarf", "cap": "#e0ae3f", "head": "e", "eyes": "open",
		"brows": "bushy", "mouth": "smile", "body": "b", "outfit": "apron", "apron": "#5b86a8", "footwear": "boot", "shoes": "#e0b13f", "scale": 1.0},
	"Gaston": {"skin": "#cf9a73", "shirt": "#453a58", "pants": "#332b3a", "hair": "#2b2228", "hair_style": "bowler", "head": "b", "eyes": "half", "brows": "stern",
		"mouth": "frown", "beard": "moustache", "body": "b", "outfit": "suit", "tie": "#c9a13f", "shoes": "#26222c", "scale": 1.12},
	"La Fouine": {"skin": "#d8b08c", "shirt": "#4f5a3e", "pants": "#3a3a40", "hair": "#3a2c26", "hair_style": "beanie", "cap": "#7a5a34", "head": "c", "eyes": "half",
		"brows": "worried", "mouth": "smirk", "beard": "goatee", "outfit": "coat", "coat": "#6b5a45", "bag": "#6e4a2e", "shoes": "#3a2a20", "scale": 0.94},
	# — Zone Biscuit, Plage, Hauts-Pralines —
	"Monsieur Biscotte": {"skin": "#a8704d", "shirt": "#e6ddc9", "pants": "#5b6b9a", "hair": "#e4e0d8", "hair_style": "curly", "head": "e", "eyes": "happy", "brows": "bushy",
		"mouth": "smile", "beard": "brush", "body": "m", "outfit": "apron", "apron": "#c98a4a", "glasses": "square", "scale": 1.03},
	"Lulu": {"skin": "#efc4a2", "shirt": "#e88aa0", "pants": "#e9e3d6", "hair": "#e0703a", "hair_style": "calot", "hat_hair": "long", "head": "d", "eyes": "lash", "brows": "soft",
		"mouth": "grin", "body": "f", "outfit": "apron", "apron": "#f4efe4", "pattern": "stripe", "shoes": "#e88aa0", "iris": "#4a7fa8", "scale": 0.98},
	"Monsieur Fondant": {"skin": "#e6bb98", "shirt": "#443a5c", "pants": "#443a5c", "hair": "#e2dee4", "hair_style": "quiff", "head": "c", "eyes": "half", "brows": "thin",
		"mouth": "smirk", "beard": "moustache", "outfit": "suit", "tie": "#d9c08a", "shoes": "#241f2a", "scale": 1.0},
	"Madame Nacre": {"skin": "#f0c4a0", "shirt": "#6d86b8", "pants": "#2d2430", "hair": "#3a2a30", "hair_style": "bun", "head": "a", "eyes": "lash", "brows": "thin",
		"mouth": "lips", "lips": "#b8323f", "body": "f", "outfit": "dress", "glasses": "round", "shoes": "#2d2430", "scale": 1.0},
	"Le directeur": {"skin": "#e6b48f", "shirt": "#33456b", "pants": "#33456b", "hair": "#cfc8bf", "hair_style": "bald", "head": "e", "eyes": "open", "brows": "worried",
		"mouth": "frown", "body": "b", "outfit": "suit", "tie": "#b8433f", "glasses": "round", "shoes": "#26222c", "scale": 1.02},
	"Garde": {"skin": "#c98d62", "shirt": "#6f87a8", "pants": "#2c323c", "hair": "#2c2624", "hair_style": "police", "cap": "#3a4658", "head": "b", "eyes": "open", "brows": "thick",
		"mouth": "flat", "body": "b", "outfit": "uniform", "scale": 1.08},
	"Vigile de nuit": {"skin": "#a96f47", "shirt": "#4a566a", "pants": "#262b34", "hair": "#221b1d", "hair_style": "police", "cap": "#262b38", "head": "b", "eyes": "half",
		"brows": "stern", "mouth": "frown", "beard": "goatee", "outfit": "uniform", "scale": 1.08},
	# — Port de commerce —
	"Marius": {"skin": "#d39b74", "shirt": "#3a5a78", "pants": "#3a3f4a", "hair": "#b5b1ab", "hair_style": "helmet", "helmet": "#f3efe4", "head": "b", "eyes": "open",
		"brows": "bushy", "mouth": "smile", "beard": "moustache", "body": "b", "outfit": "vest", "vest": "#e8662f", "coat": "#e8662f", "clipboard": true, "footwear": "boot",
		"shoes": "#3a3228", "scale": 1.08},
	"Achille": {"skin": "#e6bb98", "shirt": "#2e2f35", "pants": "#2e2f35", "hair": "#241e1c", "hair_style": "bowler", "head": "c", "eyes": "half", "brows": "stern",
		"mouth": "smirk", "beard": "goatee", "body": "b", "outfit": "suit", "tie": "#8a2f3a", "shoes": "#1f2024", "scale": 1.06},
	# — Village et campagne —
	"Mireille": {"skin": "#e0ae86", "shirt": "#a83f3a", "pants": "#3b3f48", "hair": "#5a2f22", "hair_style": "bun", "head": "d", "eyes": "lash", "brows": "thin",
		"mouth": "lips", "body": "f", "outfit": "apron", "apron": "#33363f", "shoes": "#2e2a33", "scale": 1.0},
	"Monsieur Berlingot": {"skin": "#f1d3bb", "shirt": "#e8e2d2", "pants": "#4f6b57", "hair": "#d9d5cd", "hair_style": "bald", "head": "e", "eyes": "happy", "brows": "bushy",
		"mouth": "smile", "beard": "brush", "body": "m", "outfit": "apron", "apron": "#4f6b57", "glasses": "round", "scale": 1.02},
	"Norbert": {"skin": "#e2b48e", "shirt": "#6a5a46", "pants": "#4a4038", "hair": "#8a7a68", "hair_style": "beret", "cap": "#4a4038", "head": "e", "eyes": "half", "brows": "bushy",
		"mouth": "smirk", "beard": "moustache", "body": "b", "outfit": "suit", "tie": "#7a2f35", "shoes": "#3a2a20", "scale": 0.98},
	"Honoré": {"skin": "#c68c62", "shirt": "#c9d6dd", "pants": "#3f5f8a", "hair": "#d9d4c8", "hair_style": "sunhat", "cap": "#d8bd7a", "head": "b", "eyes": "happy", "brows": "bushy",
		"mouth": "grin", "beard": "full", "body": "b", "outfit": "overalls", "pattern": "checks", "footwear": "boot", "shoes": "#4a3a2a", "scale": 1.05},
	"Ferréol": {"skin": "#c98f66", "shirt": "#5a6a3a", "pants": "#4a4230", "hair": "#6a5a4a", "hair_style": "cap", "cap": "#4f5f38", "head": "c", "eyes": "half", "brows": "stern",
		"mouth": "frown", "beard": "moustache", "body": "m", "outfit": "jacket", "coat": "#4f5f38", "footwear": "boot", "shoes": "#2b241c", "scale": 1.06},
}

## Étape 40, parcours témoin : figurines « trois formes » (modèles : tools/blender/roles.py). Cinq couleurs au plus,
## un accessoire par rôle, le même visage simple pour tous ; « role » donne la posture et les petits gestes
## (data/gestures.gd, ROLES). Les autres habitants suivront une fois le parcours validé.
const POLICE := {
	"shirt": "#19244a", "pants": "#131a33", "hair_style": "police", "cap": "#f2e8d0", "outfit": "uniform", "shoes": "#1d1e26", "tie": "#161c33",
	"clay": true, "role": "police", "eyes": "set", "brows": "set", "mouth": "set", "glasses": false,
}
const MELON := {
	"shirt": "#341d3e", "pants": "#21142a", "hair": "#241a22", "hair_style": "bowler", "hat": "#231a29", "band": "#8d2436", "outfit": "suit", "tie": "#8d2436",
	"shoes": "#1c161f", "scale": 1.05, "clay": true, "role": "melon", "eyes": "set", "brows": "setbushy", "mouth": "setgrim", "glasses": false,
}
## Tenue refaite d'une bande (les autres gardent celle de leur quartier).
const GANGS := {"melon": MELON}
## Trois passants, un ton en dessous des rôles : la dame au chignon, le vieux monsieur au béret, le jeune à capuche.
const WALKERS := [
	{"skin": "#d9a077", "shirt": "#8c6672", "pants": "#6b4a56", "hair": "#3a251d", "hair_style": "bun", "head": "a", "eyes": "set", "brows": "setsoft", "mouth": "setsmile",
		"body": "f", "outfit": "dress", "footwear": "flat", "shoes": "#4a332c", "bag": "#8f6745", "scale": 0.97, "clay": true, "role": "lady"},
	{"skin": "#e2b48e", "shirt": "#e6ddc9", "coat": "#7b7058", "pants": "#4b463f", "hair": "#cfcac0", "hair_style": "beret", "cap": "#4d5a52", "head": "e", "eyes": "set",
		"brows": "setbushy", "mouth": "set", "beard": "moustache", "body": "m", "outfit": "coat", "footwear": "dress", "shoes": "#3a2c24", "scale": 0.96, "clay": true, "role": "elder"},
	{"skin": "#7d4e33", "shirt": "#6d7f6c", "pants": "#3f4a5c", "hair": "#1f1719", "hair_style": "curly", "head": "c", "eyes": "set", "brows": "setsoft", "mouth": "set",
		"body": "m", "outfit": "hoodie", "legs": "pants", "footwear": "sneaker", "shoes": "#b9b2a2", "scale": 1.0, "clay": true, "role": "young"},
]

## Clés qui dépendent de la tenue : à effacer quand on impose une autre tenue (gang, uniforme).
const OUTFIT_KEYS := ["legs", "footwear", "pattern", "coat", "under", "under_pattern", "hat_hair", "tie", "backpack", "bag", "cap", "shoes"]


static func _pick(r: RandomNumberGenerator, list: Array) -> Variant:
	return list[r.randi() % list.size()]


## Visage et silhouette seulement (les gangs et les agents portent ensuite leur tenue).
static func random_face(r: RandomNumberGenerator) -> Dictionary:
	var fem := r.randf() < 0.5
	var old := r.randf() < 0.24
	var look := {"skin": _pick(r, SKINS), "iris": _pick(r, IRIS), "hair": _pick(r, GREYS if old else HAIRS), "scale": 0.92 + r.randf() * 0.16, "build": 0.95 + r.randf() * 0.12}
	look.fem = fem
	look.old = old
	if fem:
		look.body = _pick(r, ["f", "f", "f", "m", "b"])
		look.head = "e" if old and r.randf() < 0.6 else _pick(r, ["a", "a", "c", "d", "d"])
		look.eyes = _pick(r, ["happy", "open", "lash"]) if old else _pick(r, ["lash", "lash", "lash", "open", "half"])
		look.brows = "bushy" if old and r.randf() < 0.3 else _pick(r, ["thin", "soft", "soft", "worried", "stern"])
		look.mouth = _pick(r, ["smile", "lips", "lips", "smile", "flat", "grin"])
		look.lips = _pick(r, ["#c2474f", "#b8545a", "#a83a48", "#cf6a62"])
	else:
		look.body = _pick(r, ["m", "m", "m", "b", "b"])
		look.head = "e" if old and r.randf() < 0.6 else _pick(r, ["a", "b", "b", "c", "c", "d"])
		look.eyes = _pick(r, ["happy", "open", "half"]) if old else _pick(r, ["open", "open", "half"])
		look.brows = "bushy" if old else _pick(r, ["soft", "thick", "thick", "stern", "worried"])
		look.mouth = _pick(r, ["smile", "flat", "frown", "smirk", "grin"])
		if r.randf() < (0.6 if old else 0.42):
			look.beard = _pick(r, ["moustache", "brush", "full", "full", "goatee"] + (["long"] if old else []))
	if r.randf() < (0.4 if old else 0.2):
		look.glasses = _pick(r, ["round", "square", "square"])
	elif r.randf() < 0.1:
		look.glasses = "shades"
	return look


static func random(r: RandomNumberGenerator) -> Dictionary:
	var look := random_face(r)
	var fem: bool = look.fem
	var old: bool = look.old
	look.erase("fem")
	look.erase("old")
	look.shirt = _pick(r, TOPS)
	look.pants = _pick(r, PANTS)
	look.shoes = _pick(r, SHOES)
	# — Coiffure ou chapeau —
	if r.randf() < 0.3:
		look.hair_style = _pick(r, ["sunhat", "beret", "cap", "beanie", "scarf"] if fem else ["cap", "cap", "beret", "beanie", "sunhat"])
		look.cap = _pick(r, HATS)
		look.band = _pick(r, HATS)
		if fem:
			look.hat_hair = "long"
	elif fem:
		look.hair_style = _pick(r, ["bun", "bun", "bob", "curly"] if old else ["bun", "long", "wavy", "bob", "ponytail", "ponytail", "braids", "curly", "afro", "locks"])
	else:
		look.hair_style = _pick(r, ["bald", "bald", "side", "buzz"] if old else ["tousled", "side", "quiff", "curly", "buzz", "side", "slick", "bald", "afro", "locks"])
	# — Tenue —
	look.outfit = _pick(r, ["dress", "dress", "tee", "coat", "hoodie", "shirt", "jacket"] if fem else ["tee", "tee", "shirt", "shirt", "coat", "hoodie", "suit", "jacket", "vest", "overalls"] + ([] if old else ["tank"]))
	look.coat = _pick(r, COATS)
	match look.outfit:
		"suit":
			look.shirt = _pick(r, ["#33343c", "#33456b", "#5d6270", "#7a6650"])
			look.pants = look.shirt
			look.tie = _pick(r, ["#a8323f", "#3a5a94", "#7a7560", "#c9973f"])
			look.shoes = _pick(r, ["#26222c", "#5a3a28"])
		"tee":
			look.pattern = _pick(r, ["", "", "stripe"])
			look.legs = _pick(r, ["pants", "cuff", "shorts", "wide"] if fem else ["pants", "cuff", "shorts"])
			if look.legs == "shorts" and r.randf() < 0.4:
				look.footwear = "sandal"
		"shirt":
			look.pattern = _pick(r, ["", "checks", "checks"])
			look.legs = _pick(r, ["pants", "cuff"])
		"dress":
			look.pattern = _pick(r, ["", "dots", "dots"])
			look.footwear = _pick(r, ["flat", "flat", "sandal", "sneaker"])
		"jacket":
			look.under_pattern = _pick(r, ["", "stripe"])
			look.legs = _pick(r, ["pants", "cuff"])
		"overalls":
			look.pants = _pick(r, ["#4668a6", "#35507f", "#7a8a58"])
			look.pattern = _pick(r, ["", "stripe", "checks"])
		"coat":
			look.footwear = _pick(r, ["dress", "boot"])
	var extra := r.randf()
	if extra < 0.25:
		look.bag = _pick(r, LEATHER)
	elif extra < 0.36 and look.outfit != "coat":
		look.backpack = _pick(r, HATS)
	return look


## Quelqu'un au travail (étal du marché, cueillette) : une tenue simple imposée, rien à porter ; hat vide = sa coiffure.
static func worker(r: RandomNumberGenerator, outfit: String, hat: String) -> Dictionary:
	var look := random(r)
	for k in ["legs", "footwear", "pattern", "coat", "under_pattern", "tie", "backpack", "bag", "phone"]:
		look.erase(k)
	look.outfit = outfit
	if outfit == "apron":
		look.apron = _pick(r, ["#f3ead6", "#5f7a45", "#3a5a78", "#a8523c", "#6a5a46"])
	if look.shirt == look.pants:
		look.shirt = _pick(r, TOPS)
	if hat != "":
		look.hair_style = hat
		look.cap = _pick(r, HATS)
		look.band = _pick(r, HATS)
	return look


## Membre d'un gang ou d'une équipe : un visage au hasard, la tenue imposée.
static func member(r: RandomNumberGenerator, uniform: Dictionary) -> Dictionary:
	var look := random_face(r)
	look.erase("fem")
	look.erase("old")
	look.shoes = "#2b2830"
	look.brows = _pick(r, ["stern", "thick", "stern"])
	look.mouth = _pick(r, ["frown", "flat", "smirk"])
	look.merge(uniform, true)
	return look


## Agent de police : même uniforme pour tous, chacun son visage.
static func officer(seed_value: int, uniform: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 977 + 5
	var look := random_face(r)
	if look.fem:
		look.hat_hair = "long"
	look.erase("fem")
	look.erase("old")
	look.merge(uniform, true)
	return look
