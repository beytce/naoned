extends RefCounted
## Quartiers refaits à l'étape 33 (refonte du rendu « maquette »). Affichage seulement : ni la carte, ni les
## murs, ni la sauvegarde n'en savent rien. Fait : la Grand-Rue (32.A), puis tout le Vieux-Carillon et les
## Quais (32.B). Les suivants s'ajoutent dans AREAS, un par un, après validation du porteur.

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
]
## Enrobé des grandes rues : un gris-brun chaud, jamais le gris froid du bitume neuf ; peinture routière crème.
const MACADAM := Color("#9d8d7c")
const PAINT := Color("#ecdfc3")
const INLAY := Color("#efe2c4")
## Toits des ateliers et des hangars : tôle patinée, brune, rouille ou vert-de-gris.
const TIN := ["#8a6656", "#7d8580", "#9c644a", "#6f7a78"]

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
	"studio": {"wall": "#d99a5c", "color": "#7a4634", "emblem": ""},
}

## Guirlandes d'ampoules au-dessus de la rue : début du nom des rues → écart entre deux (m).
const STRINGS := {"grandrue": 12.0, "loge": 17.0, "caisserie": 15.0, "accoules": 19.0, "mouettes": 21.0, "filets": 15.0, "chais": 19.0,
	"petitfour": 16.0, "sardiniers": 16.0, "saumur": 15.0, "ecaille": 15.0, "barriques": 15.0}
