extends RefCounted
## Coiffeur (Salon Bigoudi, Cours des Dragées) et choix du visage (étape 23).
## Même forme que les rayons de data/clothes.gd : [id, nom, prix]. « tint » : l'article est une couleur
## (l'id est la teinte), montrée par la pastille. Le visage se choisit librement ; la coupe se paie.

const CLOTHES := preload("res://data/clothes.gd")

## Coiffures assez longues pour dépasser d'un chapeau.
const LONG := ["long", "wavy", "bob", "braids", "locks", "slick"]

const HAIR_SECTIONS := [
	{"id": "hair", "name": "Coupe", "colors": [], "models": [
		["masses", "en grosses mèches", 25], ["short", "courte en avant", 25], ["buzz", "rasée", 15], ["bald", "dégarnie", 15], ["side", "raie sur le côté", 25], ["quiff", "banane", 35],
		["slick", "plaquée en arrière", 35], ["tousled", "en bataille", 25], ["curly", "bouclée", 40], ["afro", "afro", 45], ["mohawk", "crête", 50],
		["locks", "locks", 70], ["bob", "carré à frange", 35], ["long", "longue", 40], ["wavy", "longue ondulée", 45], ["ponytail", "queue de cheval", 30],
		["bun", "chignon", 30], ["braids", "deux nattes", 40]]},
	{"id": "dye", "name": "Cheveux", "colors": [], "tint": true, "models": [
		["#22150f", "brun profond", 30], ["#63402a", "châtains", 30], ["#2a2020", "noirs", 30], ["#7e5230", "châtain clair", 30], ["#c9984f", "blonds", 40], ["#e6d3a0", "platine", 60],
		["#a34f28", "roux", 40], ["#6b2430", "acajou", 40], ["#b5b1ab", "gris", 30], ["#efece6", "blancs", 30],
		["#3f78b8", "bleus", 60], ["#d9688f", "roses", 60], ["#4f9a63", "verts", 60], ["#7a56a8", "violets", 60]]},
	{"id": "beard", "name": "Barbe", "colors": [], "models": [
		["", "rasée de près", 10], ["stubble", "de trois jours", 10], ["moustache", "moustache", 15], ["brush", "en brosse", 15],
		["goatee", "bouc", 15], ["full", "pleine", 20], ["long", "longue", 25]]},
	{"id": "beard_dye", "name": "Sa teinte", "colors": [], "tint": true, "models": [
		["", "assortie", 0], ["#2a2020", "noire", 15], ["#63402a", "châtain", 15], ["#c9984f", "blonde", 15], ["#a34f28", "rousse", 15],
		["#b5b1ab", "grise", 15], ["#efece6", "blanche", 15]]},
]

const FACE_SECTIONS := [
	{"id": "head", "name": "Visage", "colors": [], "models": [
		["j", "mâchoire dessinée", 0], ["h", "ovale, menton dessiné", 0], ["a", "rond", 0], ["b", "large", 0], ["c", "long", 0], ["d", "joufflu", 0], ["e", "marqué par l'âge", 0]]},
	{"id": "skin", "name": "Peau", "colors": [], "tint": true, "models": [
		["#e9b48b", "dorée", 0], ["#f0c8a6", "claire", 0], ["#efbf9a", "rosée", 0], ["#d9a077", "hâlée", 0], ["#c98d62", "mate", 0],
		["#a96f47", "brune", 0], ["#7d4e33", "foncée", 0], ["#5f3a28", "très foncée", 0]]},
	{"id": "eyes", "name": "Yeux", "colors": [], "models": [
		["set", "déterminés", 0], ["grown", "posés", 0], ["open", "grands ouverts", 0], ["lash", "à longs cils", 0], ["half", "mi-clos", 0], ["happy", "plissés", 0]]},
	{"id": "iris", "name": "Couleur des yeux", "colors": [], "tint": true, "models": [
		["#5f7f94", "gris-bleu", 0], ["#4a7fa8", "bleus", 0], ["#5f8a4a", "verts", 0], ["#8a6a2a", "noisette", 0], ["#7a4a26", "marron", 0], ["#3f2a1c", "très sombres", 0]]},
	{"id": "brows", "name": "Sourcils", "colors": [], "models": [
		["set", "déterminés", 0], ["grown", "droits", 0], ["soft", "arrondis", 0], ["thin", "fins", 0], ["thick", "épais", 0], ["bushy", "broussailleux", 0], ["stern", "sévères", 0], ["worried", "inquiets", 0]]},
	{"id": "mouth", "name": "Bouche", "colors": [], "models": [
		["set", "assurée", 0], ["smirk", "en coin", 0], ["smile", "souriante", 0], ["grin", "grand sourire", 0], ["flat", "neutre", 0], ["frown", "boudeuse", 0], ["lips", "maquillée", 0]]},
	{"id": "body", "name": "Silhouette", "colors": [], "models": [["m", "droite", 0], ["f", "fine", 0], ["b", "ronde", 0]]},
]

## Rayon → clé de l'apparence.
const KEYS := {"dye": "hair", "beard": "beard", "beard_dye": "beard_color", "head": "head", "skin": "skin", "eyes": "eyes",
	"iris": "iris", "brows": "brows", "mouth": "mouth", "body": "body"}
const DEFAULTS := {"head": "a", "eyes": "open", "brows": "soft", "mouth": "smile", "body": "m"}


static func section(id: String) -> Dictionary:
	for s: Dictionary in HAIR_SECTIONS + FACE_SECTIONS:
		if s.id == id:
			return s
	return {}


## Identifiants permis dans un rayon (la sauvegarde s'en sert pour vérifier).
static func ids(section_id: String) -> Array:
	return section(section_id).models.map(func(m): return m[0])


static func wears_hat(look: Dictionary) -> bool:
	return CLOTHES.current(look, "hat")[0] > 0


static func apply(look: Dictionary, section_id: String, m: int) -> Dictionary:
	var out := look.duplicate(true)
	var id: String = section(section_id).models[m][0]
	if section_id == "hair":
		out.hair_base = id
		if not wears_hat(look):
			out.hair_style = id
		# Sous un chapeau, les cheveux longs dépassent.
		if id in LONG:
			out.hat_hair = "long"
		else:
			out.erase("hat_hair")
	elif id == "":
		out.erase(KEYS[section_id])
	else:
		out[KEYS[section_id]] = id
	return out


## [indice du modèle, 0], comme dans data/clothes.gd.
static func current(look: Dictionary, section_id: String) -> Array:
	var id := String(look.get("hair_base", "short")) if section_id == "hair" else String(look.get(KEYS[section_id], DEFAULTS.get(section_id, "")))
	return [maxi(0, ids(section_id).find(id)), 0]


static func price(section_id: String, m: int) -> int:
	return int(section(section_id).models[m][2])


## Tête nue, pour voir la coupe pendant l'essayage.
static func bareheaded(look: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	if wears_hat(look):
		out.hair_style = String(look.get("hair_base", "short"))
	return out
