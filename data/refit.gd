## Rues refaites à l'étape 32 (refonte du rendu « maquette »). Affichage seulement : ni la carte, ni les
## murs, ni la sauvegarde n'en savent rien. Pour l'instant une seule rue témoin, la Grand-Rue ; les
## suivantes s'ajoutent ici, quartier par quartier, après validation du porteur.

## street : début du nom des tronçons de rue ; line : axe de la rue (m) ; reach : jusqu'où les maisons
## sont refaites de part et d'autre (m).
const STREETS := [
	{"street": "grandrue", "line": [Vector2(192, 126), Vector2(222, 123), Vector2(252, 114)], "reach": 29.0},
]

## Enduits à la chaux patinés, du plus sourd au plus lumineux ; deux voisines n'ont jamais le même.
const WALLS := ["#c9814e", "#dfb271", "#b9603f", "#e6cd9f", "#d2976b", "#a94f38", "#dba052", "#d9a48c", "#c57247", "#e2bf88"]
## Tuiles canal, terre cuite plus ou moins cuite.
const ROOFS := ["#a86a50", "#985a45", "#b27c60", "#8c5342", "#a47058"]
const SHUTTERS := ["#3f6b6e", "#4a6b4c", "#5f7f8c", "#6f7f4f", "#7a4634", "#35566e", "#8a8f6a"]
const DOORS := ["#5b3524", "#2f4b58", "#3f5a43", "#7c3226", "#6b4a2c"]
## Bractées de bougainvillier et fleurs des jarres.
const BLOOMS := ["#c42a66", "#a8307e", "#d6496a", "#cf5a34"]
const CLOTHS := ["#a63a2c", "#c98a35", "#3f6f73", "#7a3b34", "#5d7446"]
## Toiles des stores de commerce, par sorte (sinon la couleur de l'enseigne).
const AWNINGS := {"tabac": "#8f2f28", "boulangerie": "#b8772f", "pizzeria": "#3f6b43", "cafe": "#94312a"}
const SIGNS := {"boulangerie": "bread", "cafe": "cup", "bar": "cup", "pizzeria": "slice", "tabac": "leaf"}

## Chaussée en calade chaude, trottoir en pierre blonde, bordure de grès, bandes de passage en pierre claire.
const ROAD := Color("#a28d76")
const SIDEWALK := Color("#cfb78f")
const CURB := Color("#b9a386")
const INLAY := Color("#efe2c4")
