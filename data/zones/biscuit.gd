## ZONE BISCUIT — quartier ouvrier au nord du Vieux-Carillon, territoire du gang des Lapins.
## La vieille biscuiterie et ses cheminées, les barres d'immeubles, le terrain de basket,
## les rampes de skate, les fresques sur les murs et l'épicerie de nuit.
##
## Coordonnées de la ville : x vers l'est, y vers le sud, en mètres. Le quartier occupe y -80 → 0.
## On y entre par les deux rues nord-sud du Vieux-Carillon (x 20 → 28 et x 52 → 60).
##
## Plan :
##   - rues nord-sud : x 20→28 et x 52→60 ; rues est-ouest : y -28→-20 et y -60→-52
##   - au centre, la biscuiterie ; à l'ouest, les barres ; à l'est, le terrain de sport
##   - au nord, le Terrier (repaire des Lapins) et sa grande fresque

const ZONE := {
	"id": "biscuit",
	"name": "Zone Biscuit",
	"area": {"x": 0, "y": -80, "w": 80, "h": 80},

	"ground": [
		{"kind": "sidewalk", "x": 0, "y": -20, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 28, "y": -20, "w": 24, "h": 20},
		{"kind": "sidewalk", "x": 60, "y": -20, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 0, "y": -52, "w": 20, "h": 24},
		{"kind": "sidewalk", "x": 28, "y": -52, "w": 24, "h": 24},
		{"kind": "sidewalk", "x": 60, "y": -52, "w": 20, "h": 24},
		{"kind": "court", "x": 62, "y": -49.5, "w": 16, "h": 9, "color": "#7d8fd6"},
		{"kind": "sidewalk", "x": 0, "y": -80, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 28, "y": -80, "w": 24, "h": 20},
		{"kind": "sidewalk", "x": 60, "y": -80, "w": 20, "h": 20},
	],

	"roads": [
		{"dir": "v", "x": 20, "y": -80, "w": 8, "h": 80},
		{"dir": "v", "x": 52, "y": -80, "w": 8, "h": 80},
		{"dir": "h", "x": 0, "y": -28, "w": 80, "h": 8},
		{"dir": "h", "x": 0, "y": -60, "w": 80, "h": 8},
	],

	"buildings": [
		# Rangée du sud (côté Vieux-Carillon)
		{"id": "b_sw1", "x": 0.5, "y": -17.5, "w": 8, "h": 9, "height": 8, "color": "#e8d6c4", "roof": "flat", "roof_color": "#b5654f", "door": "n"},
		{"id": "b_sw2", "x": 9, "y": -17.5, "w": 8.5, "h": 9, "height": 6, "color": "#f2c6a0", "roof": "gable", "roof_color": "#c97a63", "door": "n"},
		{"id": "b_sw3", "x": 0.5, "y": -8, "w": 17, "h": 7.5, "height": 7, "color": "#d8c9e8", "roof": "flat", "roof_color": "#8d6a9f"},
		{"id": "b_sm1", "x": 30.5, "y": -17.5, "w": 3.6, "h": 17, "height": 8, "color": "#c9d3e6", "roof": "gable", "roof_color": "#8f9bb8", "door": "n"},
		{"id": "b_sm2", "x": 46, "y": -17.5, "w": 3.5, "h": 17, "height": 7, "color": "#f9d2c0", "roof": "hip", "roof_color": "#c97a63", "door": "n"},
		{"id": "b_sm3", "x": 34.5, "y": -6.5, "w": 11, "h": 6, "height": 9, "color": "#e8d6c4", "roof": "flat", "roof_color": "#a07a5a"},
		{"id": "b_se1", "x": 62.5, "y": -17.5, "w": 8, "h": 9, "height": 7, "color": "#d6e8c9", "roof": "flat", "roof_color": "#7a9a6e", "door": "n"},
		{"id": "b_se2", "x": 71, "y": -17.5, "w": 8.5, "h": 9, "height": 9, "color": "#c9d3e6", "roof": "flat", "roof_color": "#6e7f99", "door": "n"},
		# Les barres d'immeubles
		{"id": "b_t1", "x": 0.5, "y": -49.5, "w": 17, "h": 7.5, "height": 20, "color": "#c9d3e6", "roof": "flat", "roof_color": "#8f9bb8"},
		{"id": "b_t2", "x": 0.5, "y": -39, "w": 7, "h": 8.5, "height": 16, "color": "#f9d2c0", "roof": "flat", "roof_color": "#c97a63", "door": "n"},
		{"id": "b_t3", "x": 10, "y": -39, "w": 7.5, "h": 8.5, "height": 13, "color": "#d6e8c9", "roof": "flat", "roof_color": "#7a9a6e", "door": "n"},
		# La biscuiterie Bonne-Fournée
		{"id": "b_factory", "x": 30.5, "y": -49.5, "w": 19, "h": 13.5, "height": 11, "color": "#f3dca2", "roof": "gable", "roof_color": "#c97a63", "door": "n"},
		# Rangée du nord : entrepôts et le Terrier des Lapins
		{"id": "b_n1", "x": 0.5, "y": -79.5, "w": 17, "h": 17, "height": 9, "color": "#c9d3e6", "roof": "flat", "roof_color": "#8f9bb8", "door": "s"},
		{"id": "b_terrier", "x": 30.5, "y": -79.5, "w": 19, "h": 12, "height": 8, "color": "#d8c9b8", "roof": "gable", "roof_color": "#5a4d6e", "door": "s"},
		{"id": "b_n3", "x": 62.5, "y": -79.5, "w": 17, "h": 17, "height": 10, "color": "#bfe0f7", "roof": "flat", "roof_color": "#6e7f99", "door": "s"},
	],

	"interiors": [
		{
			"id": "sablee",
			"name": "L'Épicerie Sablée",
			"sign": "ÉPICERIE",
			"x": 34.5, "y": -17, "w": 11, "h": 9.5,
			"height": 4.2,
			"color": "#fff6e0",
			"roof_color": "#a07a5a",
			"door": {"side": "n", "at": 0.5, "width": 1.6},
			# Épicerie de nuit : toujours ouverte.
			"furniture": [
				{"kind": "shelf", "x": 35.2, "y": -15.2, "w": 1, "h": 5.5},
				{"kind": "counter", "x": 37, "y": -12.4, "w": 6, "h": 0.8},
				{"kind": "fridge", "x": 43.4, "y": -15.2, "w": 1.5, "h": 5.5},
			],
			"keeper": {"x": 40, "y": -10.6, "facing": -90, "name": "Monsieur Biscotte", "greeting": "On ne ferme jamais, nous.",
				"look": {"skin": "#b97c55", "shirt": "#fff6e0", "pants": "#5b6b9a", "hair": "#d7d0e0", "hair_style": "short", "scale": 1.05, "glasses": true}},
			"robbery": {"cash_min": 120, "cash_max": 250},
		},
	],

	# Le gang du quartier : capuches à oreilles, ils ne quittent pas la Zone Biscuit.
	"gangs": [
		{"id": "lapins", "name": "Lapin", "count": 5, "area": {"x": 0, "y": -80, "w": 80, "h": 80},
			"look": {"shirt": "#fffaf3", "hood": "#fffaf3", "pants": "#6e7f99", "hair_style": "bunny", "outfit": "hoodie", "scale": 1.0},
			"talk": ["T'es dans la Zone, ici. Chez les Lapins.", "Les Chapeaux-Melon ? Des vieux chapeaux.", "Fais pas le malin, on est partout.", "Le maire veut nous raser aussi. Qu'il essaie."],
			"defend": ["Touche pas à un Lapin !", "Les gars, on saute dessus !", "Tu vas courir, toi !"]},
	],

	"jobs": {
		"drops": [
			{"name": "devant la biscuiterie", "x": 40, "y": -29.5},
			{"name": "au terrain de basket", "x": 70, "y": -45},
			{"name": "devant le Terrier des Lapins", "x": 40, "y": -61.3},
			{"name": "au pied des barres", "x": 9, "y": -29.5},
		],
	},

	"props": [
		# Cheminées de la biscuiterie (posées dans le bâtiment, elles dépassent du toit)
		{"type": "chimney", "x": 34, "y": -45, "size": 18},
		{"type": "chimney", "x": 46, "y": -45, "size": 15},
		# La cour de chargement
		{"type": "crates", "x": 33, "y": -33, "color": "#d9a77c"},
		{"type": "crates", "x": 36.5, "y": -33.5, "color": "#c79a6b"},
		{"type": "dumpster", "x": 46.5, "y": -33, "color": "#5fb3a8"},
		{"type": "fence", "x": 40, "y": -31.2, "size": 6, "rot": 0},
		{"type": "billboard", "x": 40, "y": -35.2, "size": 8, "color": "#ffd27a"},
		# Les barres : fresque sur le pignon, poubelles
		{"type": "mural", "x": 9, "y": -41.95, "size": 15, "height": 5, "rot": 0},
		{"type": "dumpster", "x": 8.75, "y": -33, "rot": 90, "color": "#6e7f99"},
		# Terrain de basket et skate
		{"type": "hoop", "x": 63, "y": -45, "rot": 0, "color": "#f26d6d"},
		{"type": "hoop", "x": 77, "y": -45, "rot": 180, "color": "#f26d6d"},
		{"type": "ramp", "x": 66, "y": -34, "rot": 0, "color": "#a8b6c9"},
		{"type": "ramp", "x": 74, "y": -34, "rot": 180, "color": "#a8b6c9"},
		{"type": "bench", "x": 70, "y": -38.6, "rot": 180},
		# Le Terrier : grande fresque sur la façade, terrain vague devant
		{"type": "mural", "x": 40, "y": -67.45, "size": 16, "height": 5, "rot": 0},
		{"type": "dumpster", "x": 33.5, "y": -64.5, "color": "#f26d6d"},
		{"type": "dumpster", "x": 46.5, "y": -64.5, "color": "#8fd6c9"},
		{"type": "mural", "x": 9, "y": -62.45, "size": 14, "height": 4, "rot": 0},
		# Rangée du sud : panneau publicitaire
		{"type": "billboard", "x": 70, "y": -4.5, "size": 8, "color": "#ff9fb2"},
		{"type": "picnic", "x": 66, "y": -5},
		{"type": "tree", "x": 75.5, "y": -2.5},
		# Réverbères
		{"type": "lamp", "x": 19.6, "y": -10}, {"type": "lamp", "x": 28.4, "y": -10},
		{"type": "lamp", "x": 51.6, "y": -10}, {"type": "lamp", "x": 60.4, "y": -10},
		{"type": "lamp", "x": 10, "y": -19.6}, {"type": "lamp", "x": 70, "y": -19.6},
		{"type": "lamp", "x": 10, "y": -28.4}, {"type": "lamp", "x": 70, "y": -28.4},
		{"type": "lamp", "x": 19.6, "y": -40}, {"type": "lamp", "x": 60.4, "y": -40},
		{"type": "lamp", "x": 10, "y": -51.6}, {"type": "lamp", "x": 70, "y": -51.6},
		{"type": "lamp", "x": 40, "y": -60.4}, {"type": "lamp", "x": 19.6, "y": -70},
		# Bouts de rue fermés (bord de la ville)
		{"type": "barrier", "x": 24, "y": -79.4, "size": 8, "rot": 0},
		{"type": "barrier", "x": 56, "y": -79.4, "size": 8, "rot": 0},
		{"type": "barrier", "x": 0.6, "y": -24, "size": 8, "rot": 90},
		{"type": "barrier", "x": 0.6, "y": -56, "size": 8, "rot": 90},
		{"type": "barrier", "x": 79.4, "y": -24, "size": 8, "rot": 90},
		{"type": "barrier", "x": 79.4, "y": -56, "size": 8, "rot": 90},
	],

	# La camionnette de livraison de la biscuiterie, garée dans la cour.
	"vehicles": [
		{"id": "biscuit_van", "name": "la camionnette de la biscuiterie", "x": 41, "y": -33.6, "heading": 0, "color": "#f3dca2", "style": "camionnette"},
	],

	# Des utilitaires et des pick-up : c'est un quartier qui travaille.
	"traffic": {"ring": [[24, -56], [56, -56], [56, -24], [24, -24]], "cars": 4,
		"mix": {"citadine": 3, "berline": 1, "taxi": 1, "camionnette": 3, "pickup": 2}},

	"walk_nodes": {
		# Rangée du sud
		"bs_a": [18.75, -2], "bs_b": [18.75, -18.75], "bs_c": [2, -18.75],
		"bm_a": [29.25, -2], "bm_b": [29.25, -18.75], "bm_door": [40, -18.75], "bm_c": [50.75, -18.75], "bm_d": [50.75, -2],
		"be_a": [61.25, -2], "be_b": [61.25, -18.75], "be_c": [78, -18.75],
		# Rangée du milieu
		"bw_a": [2, -29.25], "bw_b": [18.75, -29.25], "bw_c": [18.75, -50.75], "bw_d": [2, -50.75],
		"bc_nw": [29.25, -29.25], "bc_ne": [50.75, -29.25], "bc_se": [50.75, -50.75], "bc_sw": [29.25, -50.75],
		"bx_a": [61.25, -29.25], "bx_b": [78, -29.25], "bx_c": [61.25, -50.75], "bx_d": [78, -50.75], "bx_k": [70, -45],
		# Rangée du nord
		"bn_a": [18.75, -78], "bn_b": [18.75, -61.25], "bn_c": [2, -61.25],
		"bnm_a": [29.25, -78], "bnm_b": [29.25, -61.25], "bnm_mid": [40, -61.25], "bnm_c": [50.75, -61.25], "bnm_d": [50.75, -78],
		"bne_a": [61.25, -78], "bne_b": [61.25, -61.25], "bne_c": [78, -61.25],
	},
	"walk_links": [
		# Raccords avec le Vieux-Carillon (même trottoir)
		"bs_a nw_a", "bm_a nm_a", "bm_d nm_d", "be_a ne_a",
		# Trottoirs
		"bs_a bs_b", "bs_b bs_c",
		"bm_a bm_b", "bm_b bm_door", "bm_door bm_c", "bm_c bm_d",
		"be_a be_b", "be_b be_c",
		"bw_a bw_b", "bw_b bw_c", "bw_c bw_d",
		"bc_nw bc_ne", "bc_ne bc_se", "bc_se bc_sw", "bc_sw bc_nw",
		"bx_a bx_b", "bx_a bx_c", "bx_c bx_d", "bx_c bx_k",
		"bn_a bn_b", "bn_b bn_c",
		"bnm_a bnm_b", "bnm_b bnm_mid", "bnm_mid bnm_c", "bnm_c bnm_d",
		"bne_a bne_b", "bne_b bne_c",
		# Passages piétons (=)
		"bs_b bw_b =", "bs_c bw_a =", "bm_b bc_nw =", "bm_c bc_ne =", "be_b bx_a =", "be_c bx_b =",
		"bs_b bm_b =", "bw_b bc_nw =", "bw_c bc_sw =", "bn_b bnm_b =",
		"bm_c be_b =", "bc_ne bx_a =", "bc_se bx_c =", "bnm_c bne_b =",
		"bw_c bn_b =", "bw_d bn_c =", "bc_sw bnm_b =", "bc_se bnm_c =", "bx_c bne_b =", "bx_d bne_c =",
	],

	"npc_count": 12,
}
