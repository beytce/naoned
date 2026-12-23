extends RefCounted
## Allure du port de commerce (étape 36). Affichage seulement : murs, travail des dockers, contrebande et
## sauvegarde n'en savent rien. Couleurs, zones peintes au sol, verdure et objets ; en mètres réels, comme le
## bloc « metric » de data/zones/port.gd.

const CREAM := Color("#fff1d6")
## Terre-plein : grandes dalles rose brique, qui laissent ressortir conteneurs et grues.
const DOCK := Color("#c49c84")
## Bandes de pavés (rails des grues, bord du terre-plein).
const SETTS := Color("#e3c79c")

## Teintes d'origine (données) → teintes de jouet.
const TONES := {
	"#b8463a": "#e2553f", "#3a6a94": "#3d8fc4", "#4a7f64": "#3fa678", "#d3a13c": "#f0b63c", "#8d979c": "#8fcfc0", "#8d949a": "#8fcfc0",
	"#cf7238": "#ee8640", "#33455f": "#5563a8", "#dedbd2": "#fbeccb", "#e6e0d0": "#fbeccb", "#3a6a7a": "#2f9a9c", "#e8e2d2": "#fbeccb",
	"#3f8a86": "#35a39a", "#c9603a": "#ee7a4c", "#8fa9b8": "#fbeccb",
}

## Les hangars : murs, toit (deux tons), portes, plancher, allée, objet géant au-dessus de la porte.
const HANGARS := {
	"hangar_a": {"wall": "#f2c25f", "wall2": "#ebb34c", "roof": "#2f9a9c", "roof2": "#48b0ad", "door": "#2f9a9c", "floor": "#d9a066", "floor_pattern": "planks",
		"aisle": "#f3dcae", "edge": "#2f9a9c", "inside": "#f7dfae", "emblem": "hook"},
	"hangar_b": {"wall": "#e57a5a", "wall2": "#dc6b4c", "roof": "#4d7fbe", "roof2": "#6796cf", "door": "#4d7fbe", "floor": "#cf9478", "floor_pattern": "terracotta",
		"aisle": "#f3dcae", "edge": "#e2553f", "inside": "#f6d3b4", "emblem": "barrel"},
}

## Chapeaux et bandes des silos, dans l'ordre (d'ouest en est).
const SILOS := ["#ee7a4c", "#2f9a9c", "#f0b63c"]

## Zones peintes : [x, y, largeur, profondeur, couleur, rayon des coins].
const PADS := [
	# Parcs à conteneurs, une couleur par lettre.
	[659.6, 169.4, 32.4, 9.0, "#ea8f73", 1.6], [659.6, 188.4, 32.4, 9.0, "#6fb3c9", 1.6],
	[702.2, 169.4, 26.2, 9.0, "#86c49a", 1.6], [702.2, 188.4, 26.2, 9.0, "#f2c96b", 1.6],
	# Devant les hangars : réserves de palettes.
	[568.6, 183.8, 21.8, 4.6, "#79c0ba", 1.4], [612.8, 183.8, 18.4, 4.6, "#eea079", 1.4],
	# Dépose sous la grue à flèche.
	[583.6, 204.4, 29.0, 8.4, "#f2d08a", 3.0],
	# Coin de pause des dockers.
	[558.2, 180.4, 9.6, 10.6, "#8fcb9b", 2.2],
	# Quai de pêche : une aire de couleur par bateau. Pointe des remorqueurs : l'aire de travail.
	[770.0, 44.6, 17.0, 13.0, "#6fb3c9", 2.4], [770.0, 84.6, 17.0, 13.0, "#ea8f73", 2.4], [770.0, 123.6, 17.0, 13.0, "#86c49a", 2.4],
	[546.6, 243.4, 8.6, 13.0, "#f2c96b", 2.4],
	# Au pied des silos.
	[741.2, 162.0, 25.6, 10.4, "#f2c96b", 2.4],
]
## Grands médaillons peints : [x, y, rayon, couleur, marque].
const DISCS := [
	[650.5, 184.0, 4.6, "#e2553f", 0], [755.0, 189.5, 4.2, "#2f9a9c", 2], [784.6, 28.0, 3.4, "#3d8fc4", 1], [547.0, 286.0, 3.0, "#ee8640", 3],
	[784.6, 142.0, 3.4, "#f0b63c", 4],
]
## Bandes pavées : [x, y, longueur (est-ouest), largeur].
const BANDS := [
	[666.0, 209.4, 248.0, 0.9], [685.0, 212.0, 79.0, 1.7], [685.0, 224.0, 79.0, 1.7], [598.0, 215.8, 41.0, 1.4], [598.0, 222.2, 41.0, 1.4],
]
## Passage des piétons, de l'entrée au coin de pause : [x, y, longueur, largeur, nord-sud ?].
const WALKS := [[599.8, 182.55, 78.0, 1.5, false], [638.6, 171.2, 21.4, 1.5, true]]

## Verdure et objets posés, sans obstacle : [modèle, x, y, angle, taille, couleur].
const THINGS := [
	# Devant les hangars.
	["tyre_planter_0", 569.6, 181.0, 0, 1.0, "#e2553f"], ["tyre_planter_1", 571.6, 181.0, 40, 0.9, "#f0b63c"], ["tyre_planter_0", 590.4, 181.0, 80, 1.0, "#2f9a9c"],
	["tyre_planter_1", 607.8, 181.0, 10, 1.0, "#3d8fc4"], ["tyre_planter_0", 611.8, 181.0, 60, 0.9, "#f0b63c"], ["tyre_planter_1", 633.6, 181.0, 90, 1.0, "#e2553f"],
	["jar_bush_0", 593.4, 181.0, 0, 1.1, ""], ["citrus_0", 605.9, 181.1, 0, 1.0, ""], ["jar_bush_1", 635.8, 181.0, 0, 1.1, ""],
	["cat_0", 573.3, 181.4, 200, 1.0, ""],
	# L'entrée.
	["tyre_planter_0", 637.6, 158.9, 0, 1.15, "#e2553f"], ["tyre_planter_1", 659.4, 161.3, 30, 1.15, "#f0b63c"], ["citrus_1", 638.0, 160.8, 0, 1.1, ""],
	# Coin de pause.
	["citrus_0", 559.0, 181.4, 0, 1.15, ""], ["jar_bush_2", 559.2, 190.0, 0, 1.1, ""], ["tyre_planter_0", 566.8, 190.2, 0, 1.0, "#3fa678"], ["cat_1", 561.6, 190.4, 150, 1.0, ""],
	# Silos et cuves.
	["tyre_planter_1", 742.6, 171.4, 0, 1.0, "#2f9a9c"], ["tyre_planter_0", 750.0, 171.6, 70, 1.0, "#e2553f"], ["tyre_planter_1", 758.0, 171.6, 20, 1.0, "#ee8640"], ["jar_bush_0", 765.8, 171.4, 0, 1.1, ""],
	["citrus_1", 771.8, 178.8, 0, 1.1, ""], ["jar_bush_1", 787.6, 179.0, 0, 1.2, ""],
	# Quai de pêche et pointe des remorqueurs.
	["tyre_planter_0", 764.4, 47.6, 0, 1.0, "#3d8fc4"], ["tyre_planter_1", 769.8, 84.0, 50, 1.0, "#e2553f"], ["cat_0", 771.6, 93.8, 20, 1.0, ""], ["cat_1", 768.4, 73.4, 160, 1.0, ""],
	["wind_sock_0", 766.6, 33.0, -20, 1.0, ""], ["wind_sock_0", 548.4, 300.4, 25, 1.0, ""],
	["tyre_planter_1", 547.8, 261.0, 0, 1.0, "#f0b63c"], ["jar_bush_2", 546.4, 304.4, 0, 1.1, ""], ["anchor_0", 543.4, 294.6, -30, 1.6, ""],
]
## Haies sauvages le long des clôtures : [x de départ, x de fin, y].
const HEDGES := [[569.5, 611.0, 158.35], [612.5, 638.5, 158.35], [661.5, 770.0, 158.35]]
## Guirlandes d'ampoules : [x, y, hauteur, x, y, hauteur].
const STRINGS := [
	[594.0, 180.5, 5.6, 598.0, 192.0, 7.2], [606.4, 180.5, 5.6, 598.0, 192.0, 7.2], [568.2, 180.5, 5.6, 558.6, 191.0, 5.2],
	[566.0, 206.0, 6.4, 558.6, 191.0, 5.2],
]
## Mâts de bois qui tiennent les guirlandes là où il n'y a ni mur ni mât d'éclairage : [x, y, hauteur].
const POLES := [[558.6, 191.0, 5.4]]
