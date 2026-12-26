extends RefCounted
## Quartiers refaits à l'étape 33 (refonte du rendu « maquette »). Affichage seulement : ni la carte, ni les
## murs, ni la sauvegarde n'en savent rien. Fait : la Grand-Rue (32.A), puis tout le Vieux-Carillon et les
## Quais (32.B). Toute la ville depuis l'étape 35.

## rect : zone couverte (m), la première qui contient le point gagne. setts : rues pavées (début des noms ;
## « * » toutes) ; les autres, et celles plus larges que wide, ont un enrobé chaud à marquages peints.
## Couleurs : walls (enduits, deux voisines n'ont jamais le même : jamais un multiple de 3), roofs (tuiles),
## shutters, works (ateliers et hangars : murs), road, sidewalk, curb, ground (cours et sols de ville).
const AREAS := [
	{
		"id": "carillon", "rect": Rect2(0, 0, 256, 336), "setts": ["*"], "wide": 12.0,
		"walls": ["#c9814e", "#dfb271", "#b9603f", "#e6cd9f", "#d2976b", "#a94f38", "#dba052", "#d9a48c", "#c57247", "#e2bf88"],
		"roofs": ["#a86a50", "#985a45", "#b27c60", "#8c5342", "#a47058"],
		"shutters": ["#3f6b6e", "#4a6b4c", "#5f7f8c", "#6f7f4f", "#7a4634", "#35566e", "#8a8f6a"],
		"works": ["#b0694a", "#c08a5c", "#a65c42"],
		"road": Color("#a28d76"), "sidewalk": Color("#cfb78f"), "curb": Color("#b9a386"), "ground": Color("#cdb48c"),
	},
	{
		# Le port : enduits délavés par le sel, un peu de bleu et de vert d'eau, volets bleus, pierre plus claire.
		"id": "quais", "rect": Rect2(256, 0, 254, 336), "setts": ["grandrue", "quai_", "filets", "levant", "chais"], "wide": 12.0,
		"walls": ["#d8b487", "#c4805c", "#e2d0ab", "#a9b5a4", "#b5674a", "#dcc08c", "#cf9b78", "#8fa7a6", "#e0b98f", "#a8573f"],
		"roofs": ["#ad6d52", "#985c48", "#b88462", "#8a5a48", "#a8745a"],
		"shutters": ["#2f5f78", "#3f7f88", "#ddd0b4", "#35506a", "#5f8a8a", "#7a4634", "#4a6b6c"],
		"works": ["#a8583f", "#8d6a58", "#b3805a", "#6f7f80"],
		"road": Color("#a69483"), "sidewalk": Color("#cdbd9f"), "curb": Color("#b5a68e"), "ground": Color("#c9b592"),
	},
	{
		# Étape 35 : toute la ville. Zone Biscuit : brique, crème et vert, faubourg ouvrier.
		"id": "biscuit", "rect": Rect2(0, -240, 256, 240), "setts": [], "wide": 0.0,
		"walls": ["#c46a4a", "#e3c08a", "#d98a5a", "#e9d8b4", "#b3543c", "#d9a878", "#c97f58", "#dcc49a", "#a84c38", "#e0b070"],
		"roofs": ["#a65a42", "#8f4f40", "#b56a4c", "#9a5846"],
		"shutters": ["#3f7a5a", "#2f6a78", "#c9a23c", "#8a3f34", "#4f7f8c"],
		"works": ["#b0553c", "#c46a48", "#9c4a38"],
		"road": Color("#7f8494"), "sidewalk": Color("#d2b48e"), "curb": Color("#b8a48c"), "ground": Color("#d0a880"),
	},
	{
		# Hauts-Pralines : villas claires, crème, rose poudré et tuiles roses.
		"id": "pralines", "rect": Rect2(-256, -240, 256, 240), "setts": ["esp_"], "wide": 12.0,
		"walls": ["#f0dcb8", "#e8bfa0", "#f3e6cc", "#d9a48c", "#ecd09c", "#f0e0c8", "#e0b08c", "#dfd4bc", "#e9c4a8", "#f1d8a8"],
		"roofs": ["#b8674e", "#a85c4a", "#c4785a", "#9c5648"],
		"shutters": ["#4f7f8c", "#3f6b52", "#7f9f8a", "#8a5a6a", "#5f7fa0"],
		"works": ["#d0a07c", "#c08a6c"],
		"road": Color("#a9907e"), "sidewalk": Color("#dcc4a0"), "curb": Color("#c0ab90"), "ground": Color("#d8b48c"),
	},
	{
		# Plage des Guimauves : façades de bord de mer, blanc, corail, jaune et bleu ciel.
		"id": "plage", "rect": Rect2(-256, 0, 256, 336), "setts": [], "wide": 0.0,
		"walls": ["#f3e8d2", "#f0b48c", "#a8cfd0", "#f4d890", "#e88f74", "#f3e4c8", "#bcd8c0", "#f0c8a8", "#8fbfcc", "#f2dca8"],
		"roofs": ["#c0694a", "#b05c44", "#cc7c56", "#a85a48"],
		"shutters": ["#2f7f98", "#3f9a9a", "#e0694c", "#f0ead8", "#3f6f9a"],
		"works": ["#d89a70", "#8fb0b0"],
		"road": Color("#8489a0"), "sidewalk": Color("#e0c69c"), "curb": Color("#c4ae90"), "ground": Color("#dcba88"),
	},
	{
		# Port de commerce : brique et tôle, quelques façades peintes.
		"id": "port", "rect": Rect2(510, 0, 362, 336), "setts": [], "wide": 0.0,
		"walls": ["#b85f44", "#d8a878", "#7fa0a4", "#c98a5c", "#a34f3c", "#dcc094", "#c4744f", "#8fa89c", "#d09468", "#b0583f"],
		"roofs": ["#9c5644", "#8a5044", "#ac6650"],
		"shutters": ["#2f6078", "#3f7a7a", "#c99a3c", "#7a3f34"],
		"works": ["#b0563c", "#5f8590", "#c08a4c", "#9c4a38"],
		"road": Color("#7f8494"), "sidewalk": Color("#ccb594"), "curb": Color("#b4a48e"), "ground": Color("#c8ab88"),
	},
	{
		# La campagne et Calisson-le-Haut : pierre dorée, ocres doux, tuiles rondes.
		"id": "campagne", "rect": Rect2(-440, -1300, 1460, 1064), "setts": ["v_"], "wide": 12.0,
		"walls": ["#e2bd84", "#d99c68", "#ecd6a8", "#c98458", "#e6c890", "#d8a87c", "#f0dcb4", "#c07850", "#dfb47c", "#e8cc9c"],
		"roofs": ["#b0664a", "#9c5844", "#bc7656", "#a4604c"],
		"shutters": ["#5f8f9c", "#4f7f58", "#7f8f5a", "#8a5038", "#6a7fa0"],
		"works": ["#c08a5c", "#b0694a"],
		"road": Color("#a28d76"), "sidewalk": Color("#d8bd92"), "curb": Color("#c0a888"), "ground": Color("#d6b080"),
	},
	{
		# Les Calanques : cabanons blancs, crème et bleu passé, tuiles pâlies par le sel, chemins de calcaire.
		"id": "calanques", "rect": Rect2(-600, -236, 344, 572), "setts": [], "wide": 0.0,
		"walls": ["#f3ead8", "#ecdcbc", "#c8dcd8", "#f0c9a4", "#f6efe0", "#e6b48c", "#d8e2d0"],
		"roofs": ["#c0785a", "#b06a50", "#cc8866"],
		"shutters": ["#2f7f98", "#4f94a0", "#5f8f7c", "#d0684c", "#3f6f9a"],
		"works": ["#c8b08c", "#8fb0b0"],
		"road": Color("#a89a88"), "sidewalk": Color("#e6d4b0"), "curb": Color("#cfc0a2"), "ground": Color("#e0ceaa"),
	},
	{
		"id": "plaine", "rect": Rect2(256, -240, 764, 240), "setts": [], "wide": 0.0,
		"walls": ["#e2bd84", "#d99c68", "#ecd6a8", "#c98458", "#e6c890", "#d8a87c", "#f0dcb4", "#c07850", "#dfb47c", "#e8cc9c"],
		"roofs": ["#b0664a", "#9c5844", "#bc7656", "#a4604c"],
		"shutters": ["#5f8f9c", "#4f7f58", "#7f8f5a", "#8a5038", "#6a7fa0"],
		"works": ["#c08a5c", "#b0694a"],
		"road": Color("#7f8494"), "sidewalk": Color("#d8bd92"), "curb": Color("#c0a888"), "ground": Color("#d6b080"),
	},
]
## Rue témoin de l'étape 39 : le tour de la place, devant Chez Nougat. Sol calmé (grandes dalles), façades un
## ton en dessous, un seul point fort par écran (la boutique), arêtes de trottoir arrondies. À étendre quartier
## par quartier, une fois validée. rect : zone (m) ; streets : début du nom des rues.
const WITNESS := {"rect": Rect2(50, 54, 106, 122), "streets": ["ring_"],
	"road": Color("#9a8b7b"), "sidewalk": Color("#c0a985"), "curb": Color("#cdb995"),
	# Façades voisines : part de couleur gardée, et enduits très clairs un peu foncés.
	"calm": 0.82, "light": 0.92}
## Enrobé des grandes rues : un gris-brun chaud, jamais le gris froid du bitume neuf ; peinture routière crème.
const MACADAM := Color("#8b8a92")
const PAINT := Color("#ecdfc3")
const INLAY := Color("#efe2c4")
## Toits des ateliers et des hangars : tôle peinte, comme les hangars du port (étape 36).
const TIN := ["#3f9a9a", "#d8694a", "#e0a946", "#5b86b8", "#6fa877"]

const DOORS := ["#5b3524", "#2f4b58", "#3f5a43", "#7c3226", "#6b4a2c"]
## Bractées de bougainvillier et fleurs des jarres.
const BLOOMS := ["#c42a66", "#a8307e", "#d6496a", "#cf5a34"]
const CLOTHS := ["#a63a2c", "#c98a35", "#3f6f73", "#7a3b34", "#5d7446"]

## Commerces de rez-de-chaussée, par sorte : toile et bandeau, objet géant posé sur le store (emblem_*),
## enseigne en drapeau (sign_*, facultative). On doit savoir ce qu'on y vend sans lire.
const SHOPS := {
	"boulangerie": {"color": "#b8772f", "emblem": "bread", "sign": "bread"},
	"cafe": {"color": "#94312a", "emblem": "cup", "sign": "cup"},
	"bar": {"color": "#5e2b38", "emblem": "glass", "sign": "cup"},
	"pizzeria": {"color": "#3f6b43", "emblem": "slice", "sign": "slice"},
	"tabac": {"color": "#8f2f28", "emblem": "carotte", "sign": "leaf"},
	"pharmacie": {"color": "#2f7a52", "emblem": "cross"},
	"fleurs": {"color": "#a33f63", "emblem": "flower"},
	"coiffure": {"color": "#54426e", "emblem": "scissors"},
	"boucherie": {"color": "#8c2626", "emblem": "ham"},
	"epicerie": {"color": "#5d7a3c", "emblem": "basket"},
	"laverie": {"color": "#2f6480", "emblem": "bubbles"},
	"librairie": {"color": "#5a3b26", "emblem": "book"},
	"agence": {"color": "#33507a", "emblem": "key"},
	"glacier": {"color": "#c06a7c", "emblem": "cone"},
}
## Boutiques où l'on entre (nom de l'intérieur) : mur, couleur du bandeau et du store, objet géant.
const PLACES := {
	"nougat": {"wall": "#e0b878", "color": "#5d7a3c", "emblem": "basket"},
	"poivre": {"wall": "#b98a68", "color": "#4b2f2c", "emblem": "target"},
	"banque_carillon": {"wall": "#e4d2aa", "color": "#2c5242", "emblem": "coin"},
	"banque_quais": {"wall": "#e4d2aa", "color": "#2c5242", "emblem": "coin"},
	"commissariat": {"wall": "#d9c7a4", "color": "#28395e", "emblem": "shield"},
	"bobine": {"wall": "#dfb091", "color": "#7d3148", "emblem": "spool"},
	"salon": {"wall": "#d8bfa0", "color": "#54426e", "emblem": "scissors"},
	"sardine": {"wall": "#b9c0aa", "color": "#285a70", "emblem": "fish"},
	"banque_biscuit": {"wall": "#e4d2aa", "color": "#2c5242", "emblem": "coin"},
	"banque_plage": {"wall": "#f0e2c0", "color": "#2c5242", "emblem": "coin"},
	"banque_mirabelle": {"wall": "#f0e0c0", "color": "#6a2f4a", "emblem": "coin"},
	"sablee": {"wall": "#e3a878", "color": "#a8483a", "emblem": "basket"},
	"chamallow": {"wall": "#f4dcc8", "color": "#c06a7c", "emblem": "cone"},
	"perle": {"wall": "#eed8c4", "color": "#4a3f78", "emblem": "coin"},
	"coquillage": {"wall": "#f0d8b8", "color": "#2f7f8c", "emblem": "coin"},
	"cigale": {"wall": "#e6c48c", "color": "#5e2b38", "emblem": "glass"},
	"berlingot": {"wall": "#ecd6a8", "color": "#4f7a3c", "emblem": "basket"},
	"relais": {"wall": "#f0dcb4", "color": "#e8574a", "emblem": ""},
	"mairie": {"wall": "#e2cfa6", "color": "#28395e", "emblem": "shield", "civic": true},
	"laverie": {"wall": "#a9c4bf", "color": "#2f6480", "emblem": "bubbles"},
	"concession": {"wall": "#f3e0ba", "color": "#c5443a", "emblem": "key"},
	"atelier": {"wall": "#e6c088", "color": "#7a4f9a", "emblem": "paintpot"},
	"bastide": {"wall": "#efdfba", "color": "#5f8f7a", "emblem": ""},
	"grand_hotel": {"wall": "#f6e3c4", "color": "#4f97a0", "emblem": ""},
	"poulpe": {"wall": "#54376b", "color": "#2f8f92", "emblem": ""},
	"bastide_service": {"wall": "#e2cda2", "color": "#5f8f7a", "emblem": ""},
	"villa_cedres": {"wall": "#ead2a4", "color": "#7a4634", "emblem": ""},
	"villa_bellevue": {"wall": "#f1e4cc", "color": "#2f5a78", "emblem": ""},
	"villa_lauriers": {"wall": "#e8bfa0", "color": "#5d7a3c", "emblem": ""},
	"studio": {"wall": "#d99a5c", "color": "#7a4634", "emblem": ""},
}

## Guirlandes d'ampoules au-dessus de la rue : début du nom des rues → écart entre deux (m).
const STRINGS := {"grandrue": 12.0, "loge": 17.0, "caisserie": 15.0, "accoules": 19.0, "mouettes": 21.0, "filets": 15.0, "chais": 19.0,
	"petitfour": 16.0, "sardiniers": 16.0, "saumur": 15.0, "ecaille": 15.0, "barriques": 15.0}
