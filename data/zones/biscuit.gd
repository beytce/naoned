## ZONE BISCUIT — quartier ouvrier au nord du Vieux-Carillon, territoire du gang des Lapins.
##
## Inspiré des quartiers ouvriers à flanc de colline des villes portuaires du sud (rien de
## recopié) : des barres d'immeubles plantées sur la butte à l'ouest, la vieille biscuiterie et ses
## cheminées au creux du vallon, le terrain de sport et les rampes de skate, le Terrier (repaire
## des Lapins) et sa grande fresque au nord, l'épicerie de nuit sur la rue du Sucre.
##
## Format 2 (voir data/city.gd). Le quartier occupe x 0 → 80, y -80 → 0.
## On y entre par les deux rues du nord du Vieux-Carillon (carrefours n_n1 et n_n2, en y = 0).

const ZONE := {
	"id": "biscuit",
	"name": "Zone Biscuit",
	"area": {"x": 0, "y": -80, "w": 80, "h": 80},
	"style": "biscuit",

	"relief": {
		"hills": [
			# La butte des barres, à l'ouest.
			{"x": 4, "y": -58, "top": 6.0, "flat": 6, "radius": 34},
			# Le talus du nord-est.
			{"x": 78, "y": -78, "top": 3.5, "flat": 4, "radius": 24},
		],
		"flats": [
			# La cour de la biscuiterie et le terrain de sport sont à plat.
			{"poly": [[22, -61.5], [42.5, -61.5], [42.5, -43.5], [22, -43.5]], "blend": 4},
			{"poly": [[47.5, -59], [62.5, -59], [62.5, -43.5], [47.5, -43.5]], "blend": 4},
		],
	},

	"street_nodes": {
		"s1": [22, -12], "s2": [58, -13],
		"w1": [6, -34], "m": [44, -38], "e1": [65, -36],
		"n_w": [6, -66], "n_c": [43, -66.5], "n_e": [65, -66],
	},

	"streets": [
		# Les deux entrées depuis le Vieux-Carillon
		{"id": "b_biscuitiers", "a": "n_n1", "b": "s1", "via": [[23.6, -6]], "width": 6.0, "name": "Rue des Biscuitiers"},
		{"id": "b_fournee1", "a": "n_n2", "b": "s2", "via": [[56.8, -6.5]], "width": 7.0, "name": "Avenue de la Fournée"},
		# La rue du Sucre (l'épicerie de nuit)
		{"id": "sucre", "a": "s1", "b": "s2", "via": [[40, -11]], "width": 6.0, "name": "Rue du Sucre", "crossings": [0.5]},
		# La montée des barres, sur la butte
		{"id": "barres1", "a": "s1", "b": "w1", "via": [[12.5, -22]], "width": 6.0, "name": "Montée des Barres"},
		{"id": "barres2", "a": "w1", "b": "n_w", "via": [[5, -50]], "width": 6.0, "name": "Montée des Barres"},
		# L'avenue de la Fournée, à l'est
		{"id": "b_fournee2", "a": "s2", "b": "e1", "via": [[63.5, -24]], "width": 7.0, "name": "Avenue de la Fournée", "crossings": [0.5]},
		{"id": "b_fournee3", "a": "e1", "b": "n_e", "via": [[68.5, -51]], "width": 7.0, "name": "Avenue de la Fournée"},
		# La rue des Gaufrettes, devant la biscuiterie
		{"id": "gaufrettes1", "a": "w1", "b": "m", "via": [[24, -39.5]], "width": 6.0, "name": "Rue des Gaufrettes", "crossings": [0.5]},
		{"id": "gaufrettes2", "a": "m", "b": "e1", "via": [[55, -38.6]], "width": 6.0, "name": "Rue des Gaufrettes"},
		# La rue du Terrier, au nord
		{"id": "terrier1", "a": "n_w", "b": "n_c", "via": [[26, -67.5]], "width": 6.0, "name": "Rue du Terrier"},
		{"id": "terrier2", "a": "n_c", "b": "n_e", "via": [[55, -67.5]], "width": 6.0, "name": "Rue du Terrier", "crossings": [0.3]},
		# Le passage des Lapins, entre la biscuiterie et le terrain de sport
		{"id": "passage", "a": "m", "b": "n_c", "via": [[45, -53]], "width": 3.2, "kind": "alley", "name": "Passage des Lapins"},
		# Rues et ruelles qui coupent les grands pâtés de maisons.
		{"id": "levain", "a": "sucre@0.67", "b": "m", "via": [[46.4, -25]], "width": 6.0, "name": "Rue du Levain", "crossings": [0.5]},
		{"id": "farine", "a": "barres1@0.5", "b": "levain@0.5", "via": [[24, -24.6], [36, -26.4]], "width": 6.0, "name": "Rue de la Farine", "crossings": [0.5]},
		{"id": "tamis", "a": "levain@0.5", "b": "b_fournee2@0.45", "via": [[55, -26]], "width": 3.2, "kind": "alley", "name": "Passage du Tamis"},
		{"id": "fours", "a": "gaufrettes1@0.4", "b": "terrier1@0.43", "via": [[21.6, -53]], "width": 6.0, "name": "Rue des Fours"},
	],

	"landuse": [
		# La cour de chargement de la biscuiterie.
		{"kind": "yard", "poly": [[26, -47.6], [41.5, -47.6], [41.5, -44], [26, -44]]},
		# Le terrain de basket.
		{"kind": "court", "color": "#7d8fd6", "poly": [[48.5, -58], [62, -58], [62, -49], [48.5, -49]]},
		# Le coin des rampes de skate.
		{"kind": "yard", "poly": [[48.5, -48.5], [62, -48.5], [62, -44], [48.5, -44]]},
	],

	"buildings": [
		# Les barres d'immeubles, sur la butte.
		{"id": "b_t1", "x": 12, "y": -61.5, "w": 9, "h": 7.5, "height": 20, "color": "#c4c0b8", "roof": "flat", "roof_color": "#77736d"},
		{"id": "b_t2", "x": 12, "y": -52, "w": 6.5, "h": 7.7, "height": 16, "color": "#b06a50", "roof": "flat", "roof_color": "#77736d", "door": "s"},
		# La biscuiterie Bonne-Fournée
		{"id": "b_factory", "x": 23, "y": -61, "w": 18.5, "h": 13, "height": 11, "color": "#a65d46", "roof": "gable", "roof_color": "#8a8680", "door": "s"},
		# Le Terrier des Lapins
		{"id": "b_terrier", "x": 33, "y": -79.5, "w": 18, "h": 6.9, "height": 8, "color": "#c9bfae", "roof": "gable", "roof_color": "#6b6863", "door": "s"},
	],

	"interiors": [
		{
			"id": "sablee",
			"name": "L'Épicerie Sablée",
			"sign": "ÉPICERIE",
			"x": 34.5, "y": -26.5, "w": 11, "h": 9.5,
			"height": 4.2,
			"color": "#e6d6b6",
			"roof_color": "#7a4a35",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			# Épicerie de nuit : toujours ouverte.
			"furniture": [
				{"kind": "shelf", "x": 35.2, "y": -24.3, "w": 1, "h": 5.5},
				{"kind": "counter", "x": 37, "y": -22.4, "w": 6, "h": 0.8},
				{"kind": "fridge", "x": 43.4, "y": -24.3, "w": 1.5, "h": 5.5},
			],
			"keeper": {"x": 40, "y": -23.4, "facing": 90, "name": "Monsieur Biscotte", "greeting": "On ne ferme jamais, nous.",
				"look": {"skin": "#a8704d", "shirt": "#e6e0d2", "pants": "#5b6b9a", "hair": "#d7d0e0", "hair_style": "short", "scale": 1.05, "glasses": true}},
			"robbery": {"cash_min": 120, "cash_max": 250},
		},
	],

	# Le gang du quartier : capuches à oreilles, ils ne quittent pas la Zone Biscuit.
	"gangs": [
		{"id": "lapins", "name": "Lapin", "count": 5, "area": {"x": 0, "y": -80, "w": 80, "h": 80},
			"look": {"shirt": "#e9e6e0", "hood": "#e9e6e0", "pants": "#6e7f99", "hair_style": "bunny", "outfit": "hoodie", "scale": 1.0},
			"talk": ["T'es dans la Zone, ici. Chez les Lapins.", "Les Chapeaux-Melon ? Des vieux chapeaux.", "Fais pas le malin, on est partout.", "Le maire veut nous raser aussi. Qu'il essaie."],
			"defend": ["Touche pas à un Lapin !", "Les gars, on saute dessus !", "Tu vas courir, toi !"]},
	],

	"jobs": {
		# Toinette, au téléphone du dépannage, devant la Carrosserie (étape 41).
		"contacts": [
			{"id": "toinette", "on": "gaufrettes2", "at": 0.478, "offset": 5.2, "facing": 90, "name": "Toinette",
				"look": {"skin": "#c68c62", "shirt": "#d9a441", "pants": "#4a5a78", "hair": "#2d2430", "hair_style": "bun", "outfit": "overalls", "scale": 1.0}},
		],
		"drops": [
			{"name": "devant la biscuiterie", "on": "gaufrettes1", "at": 0.75, "offset": 4.4},
			{"name": "au terrain de basket", "x": 55, "y": -46},
			{"name": "devant le Terrier des Lapins", "on": "terrier1", "at": 0.92, "offset": 4.4},
			{"name": "au pied des barres", "on": "barres2", "at": 0.6, "offset": -4.6},
		],
	},

	"props": [
		# Cheminées de la biscuiterie (posées dans le bâtiment, elles dépassent du toit)
		{"type": "chimney", "x": 27, "y": -58, "size": 18},
		{"type": "chimney", "x": 37, "y": -58, "size": 15},
		# La cour de chargement
		{"type": "crates", "x": 29.4, "y": -46.8, "color": "#9c7a5a"},
		{"type": "crates", "x": 27.0, "y": -46.6, "color": "#c79a6b"},
		{"type": "dumpster", "x": 40.2, "y": -46.2, "color": "#4f8a7a"},
		{"type": "billboard", "on": "b_fournee2", "at": 0.6, "offset": -7.5, "size": 6, "color": "#d6a84a"},
		# Les barres : fresque sur le pignon, poubelles
		{"type": "mural", "x": 15, "y": -44.25, "size": 6, "height": 4, "rot": 0},
		{"type": "dumpster", "x": 19.6, "y": -45, "rot": 90, "color": "#6e7f99"},
		# Terrain de basket et skate
		{"type": "hoop", "x": 49.5, "y": -53.5, "rot": 0, "color": "#a83f3f"},
		{"type": "hoop", "x": 61, "y": -53.5, "rot": 180, "color": "#a83f3f"},
		{"type": "ramp", "x": 51.5, "y": -46.2, "rot": 0, "color": "#8f9296"},
		{"type": "ramp", "x": 59, "y": -46.2, "rot": 180, "color": "#8f9296"},
		# Le Terrier : grande fresque sur la façade
		{"type": "mural", "x": 42, "y": -72.55, "size": 15, "height": 5, "rot": 0},
		{"type": "dumpster", "x": 31.2, "y": -75, "color": "#a83f3f"},
		{"type": "dumpster", "x": 52.6, "y": -75, "color": "#4f8a7a"},
	],

	# La camionnette de livraison de la biscuiterie, garée dans la cour.
	"vehicles": [
		{"id": "biscuit_van", "name": "la camionnette de la biscuiterie", "x": 33.5, "y": -45.8, "heading": 0, "color": "#f3dca2", "style": "camionnette"},
		# Étape 41 : la dépanneuse de la carrosserie.
		{"id": "depanneuse_biscuit", "name": "la dépanneuse", "on": "gaufrettes2", "at": 0.5225, "offset": 5.7, "turn": -90, "color": "#b9543f", "style": "depanneuse"},
	],

	# Des utilitaires et des pick-up : c'est un quartier qui travaille.
	"traffic": {"loops": [
		{"nodes": ["s1", "s2", "e1", "m", "w1"], "cars": 3,
			"mix": {"thalie": 4, "b802": 4, "valsette": 3, "koa": 2, "baroud": 2, "k3": 2, "copine": 1, "libellule": 3, "chevrette": 1, "mesange": 2, "tramontane": 2, "foudre": 1, "citadine": 1, "puce": 2, "garrigue": 2, "berline": 1, "taxi": 1, "camionnette": 3, "pickup": 2}},
		{"nodes": ["w1", "m", "e1", "n_e", "n_c", "n_w"], "cars": 3,
			"mix": {"thalie": 4, "b802": 4, "valsette": 3, "koa": 2, "baroud": 2, "k3": 2, "copine": 1, "libellule": 3, "chevrette": 1, "mesange": 2, "tramontane": 2, "foudre": 1, "citadine": 1, "puce": 2, "garrigue": 2, "berline": 1, "taxi": 1, "camionnette": 3, "pickup": 2}},
	]},

	"rentals": [
		{"id": "b_velo", "kind": "velo", "on": "sucre", "at": 0.3, "offset": -6.4, "count": 4},
		{"id": "b_trott", "kind": "trottinette", "on": "b_fournee2", "at": 0.3, "offset": -6.9, "count": 3},
	],

	# Le terrain de sport et le Terrier (les trottoirs sont générés).
	"walk_nodes": {
		"bx_k": [55, -47], "bnm_mid": [42, -71.8],
	},
	"walk_links": ["bx_k ~", "bnm_mid ~"],

	"npc_count": 20,
}
