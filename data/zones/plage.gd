## PLAGE DES GUIMAUVES — quartier balnéaire, à l'ouest du Vieux-Carillon.
##
## Inspiré des corniches et des plages des villes du sud (rien de recopié) : une colline de villas
## où serpente le chemin du Belvédère, le Grand Hôtel à flanc de colline au-dessus du boulevard,
## le jardin des Guimauves et son glacier, la longue promenade bordée de palmiers, la plage de
## sable, les cabines, le poste des sauveteurs et la jetée en planches.
##
## Format 2 (voir data/city.gd). Le quartier occupe x -80 → 0, y 0 → 112 (la mer au sud).
## On y entre par les deux rues de l'ouest du Vieux-Carillon (carrefours n_w1 et n_w2, en x = 0).

const ZONE := {
	"id": "plage",
	"name": "Plage des Guimauves",
	"area": {"x": -80, "y": 0, "w": 80, "h": 112},
	"style": "plage",

	"relief": {
		"hills": [
			# La colline des villas, au nord.
			{"x": -42, "y": 2, "top": 7.0, "flat": 8, "radius": 40, "scale": [1.5, 1.0]},
		],
		# La mer : la plage, puis la jetée (bords droits, comme un quai) ; elle rejoint la mer du
		# Vieux-Carillon à l'est.
		"water": [
			{"edge": "beach", "edges": {"2": "quay", "3": "quay", "4": "quay", "9": "rock"},
				"poly": [[-88, 77], [-60, 76.5], [-42, 76], [-42, 90], [-38, 90], [-38, 76], [-20, 75], [-8, 74], [16, 74],
					[24, 77.5], [24, 130], [-88, 130]]},
		],
		"flats": [
			# Le palace et son esplanade.
			{"poly": [[-50, 13], [-30, 13], [-30, 27], [-50, 27.2]], "blend": 4},
			# Le jardin des Guimauves.
			{"poly": [[-34, 45.5], [-20.5, 45.5], [-20.5, 52.6], [-34, 52.6]], "blend": 4},
		],
	},

	"street_nodes": {
		"a1": [-16, 27], "a2": [-38, 30], "a3": [-64, 28],
		# En haut du chemin du Belvédère : la montée vers les Hauts-Pralines part d'ici.
		"bv": [-40, 6],
		"pe": [-18, 57.5], "pc": [-38, 58.5], "pw": [-66, 57],
	},

	"streets": [
		# Le boulevard des Guimauves, au pied de la colline
		{"id": "bd_gm1", "a": "n_w1", "b": "a1", "via": [[-6, 24.8]], "width": 6.5, "name": "Boulevard des Guimauves"},
		{"id": "bd_gm2", "a": "a1", "b": "a2", "via": [[-27, 29.5]], "width": 6.5, "name": "Boulevard des Guimauves", "crossings": [0.5]},
		{"id": "bd_gm3", "a": "a2", "b": "a3", "via": [[-51, 30.5]], "width": 6.5, "name": "Boulevard des Guimauves"},
		# Le chemin du Belvédère, qui serpente sur la colline des villas
		{"id": "belvedere", "a": "a1", "b": "bv", "via": [[-22, 11]], "width": 6.0, "name": "Chemin du Belvédère"},
		{"id": "belvedere2", "a": "bv", "b": "a3", "via": [[-58, 10]], "width": 6.0, "name": "Chemin du Belvédère"},
		# Les rues qui descendent vers la mer
		{"id": "parasols", "a": "a1", "b": "pe", "via": [[-16, 42]], "width": 6.0, "name": "Rue des Parasols", "crossings": [0.5]},
		{"id": "glacier", "a": "a2", "b": "pc", "via": [[-39, 44]], "width": 6.0, "name": "Avenue du Glacier"},
		{"id": "cabines", "a": "a3", "b": "pw", "via": [[-71, 43]], "width": 6.0, "name": "Rue des Cabines"},
		# La promenade, face à la plage
		{"id": "prom1", "a": "n_w2", "b": "pe", "via": [[-8, 57.6]], "width": 7.0, "name": "Promenade des Guimauves", "crossings": [0.5]},
		{"id": "prom2", "a": "pe", "b": "pc", "via": [[-28, 58.4]], "width": 7.0, "name": "Promenade des Guimauves", "crossings": [0.5]},
		{"id": "prom3", "a": "pc", "b": "pw", "via": [[-52, 58.6]], "width": 7.0, "name": "Promenade des Guimauves", "crossings": [0.5]},
		# Rues qui coupent les grands pâtés de maisons.
		{"id": "embruns", "a": "bd_gm3@0.5", "b": "prom3@0.42", "via": [[-52.4, 45]], "width": 6.0, "name": "Rue des Embruns", "crossings": [0.5]},
		{"id": "coquillages", "a": "cabines@0.7", "b": "embruns@0.5", "via": [[-61, 47.5]], "width": 3.2, "kind": "alley", "name": "Traverse des Coquillages"},
	],

	"landuse": [
		# La plage (la partie mouillée est dessinée par la mer).
		{"kind": "sand", "poly": [[-80, 63], [-1, 62.6], [0, 63], [0, 80], [-80, 80]]},
		# La jetée en planches.
		{"kind": "boardwalk", "poly": [[-42, 74], [-38, 74], [-38, 90], [-42, 90]]},
		# L'esplanade du Grand Hôtel : deux pelouses, le reste pavé (ce qui s'y trouve : data/compositions.gd).
		{"kind": "grass", "poly": [[-47.2, 24.2], [-42.3, 24.2], [-42.3, 26.5], [-47.2, 26.6]]},
		{"kind": "grass", "poly": [[-37.7, 24.2], [-32.8, 24.2], [-32.8, 26.4], [-37.7, 26.4]]},
		{"kind": "plaza", "exact": true, "poly": [[-49.0, 21.3], [-31.0, 21.3], [-30.0, 22.4], [-30.0, 24.2], [-50.0, 24.2], [-50.0, 22.4]]},
		{"kind": "plaza", "exact": true, "poly": [[-42.3, 24.2], [-37.7, 24.2], [-37.7, 26.4], [-42.3, 26.4]]},
		{"kind": "plaza", "exact": true, "poly": [[-50.0, 24.2], [-47.2, 24.2], [-47.2, 26.4], [-50.0, 26.4]]},
		{"kind": "plaza", "exact": true, "poly": [[-32.8, 24.2], [-30.0, 24.2], [-30.0, 26.4], [-32.8, 26.4]]},
		{"kind": "plaza", "exact": true, "poly": [[-50.0, 26.4], [-47.2, 26.4], [-42.3, 26.4], [-37.7, 26.4], [-30.0, 26.4], [-30.0, 27.4], [-31.4, 28.0], [-48.6, 28.4], [-50.0, 27.6]]},
		# Le jardin des Guimauves.
		{"kind": "grass", "poly": [[-33.8, 45.6], [-20.6, 45.6], [-20.6, 52.6], [-33.8, 52.6]]},
	],

	"buildings": [
		# Le Grand Hôtel des Guimauves, à flanc de colline, face à la mer.
		# (Étape 41 : sculpté dans Blender, tools/blender/palace.py ; son porche et ce qu'il y a derrière : data/grand.gd.)
		{"id": "g_hotel", "x": -49.5, "y": 13.3, "w": 19, "h": 11, "height": 10.9, "model": "gh_palace_0", "model_roof": 8.4, "color": "#f6e3c4", "roof": "flat", "roof_color": "#4f97a0"},
	],

	"interiors": [
		{
			"id": "chamallow",
			"name": "Glacier Chamallow",
			"sign": "CHAMALLOW",
			"x": -32, "y": 35, "w": 11, "h": 9,
			"height": 4.2,
			"color": "#f2ece0",
			"roof_color": "#3f6a80",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			# Ouvert de la fin de matinée jusque tard le soir.
			"hours": [10, 23],
			"furniture": [
				{"kind": "fridge", "x": -31.3, "y": 35.7, "w": 1.5, "h": 4.5},
				{"kind": "counter", "x": -29.5, "y": 38.6, "w": 6, "h": 0.8},
				{"kind": "shelf", "x": -22.5, "y": 35.7, "w": 1, "h": 3.5},
			],
			"keeper": {"x": -26.5, "y": 37.4, "facing": 90, "name": "Lulu", "greeting": "Une boule ou deux ?",
				"look": {"skin": "#ecc9aa", "shirt": "#c48a92", "pants": "#e9e6e0", "hair": "#e0703a", "hair_style": "bun", "scale": 0.98}},
			"robbery": {"cash_min": 120, "cash_max": 220},
		},
	],

	"jobs": {
		"drops": [
			{"name": "au bout de la jetée de la plage", "x": -40, "y": 88},
			{"name": "devant le Grand Hôtel", "x": -40, "y": 25.6},
			{"name": "près du poste des sauveteurs", "x": -56, "y": 70.5},
		],
	},

	"props": [
		# Le jardin des Guimauves
		{"type": "palm", "x": -32.4, "y": 46.6}, {"type": "palm", "x": -22.2, "y": 46.6},
		{"type": "bench", "x": -28.6, "y": 51.8, "rot": 180},
		{"type": "flowerbed", "x": -30.6, "y": 46.8, "size": 0.8, "color": "#c4566a"},
		{"type": "picnic", "x": -24.2, "y": 51.5},
		# La promenade : palmiers et bancs face à la mer
		{"type": "palm", "on": "prom1", "at": 0.5, "offset": 6.0},
		{"type": "palm", "on": "prom2", "at": 0.2, "offset": 6.0},
		{"type": "palm", "on": "prom2", "at": 0.8, "offset": 6.0},
		{"type": "palm", "on": "prom3", "at": 0.2, "offset": 6.0},
		{"type": "palm", "on": "prom3", "at": 0.75, "offset": 6.0},
		{"type": "bench", "on": "prom1", "at": 0.25, "offset": 6.0, "face": "away"},
		{"type": "bench", "on": "prom2", "at": 0.65, "offset": 6.0, "face": "away"},
		{"type": "bench", "on": "prom3", "at": 0.45, "offset": 6.0, "face": "away"},
		{"type": "bench", "on": "prom3", "at": 0.9, "offset": 6.0, "face": "away"},
		# La plage
		{"type": "hut", "x": -77.5, "y": 66.5, "color": "#6f8fb0"},
		{"type": "hut", "x": -75, "y": 66.5, "color": "#b8574f"},
		{"type": "hut", "x": -72.5, "y": 66.5, "color": "#7f9a5a"},
		{"type": "parasol", "x": -66, "y": 67, "color": "#b8574f"}, {"type": "towel", "x": -64.6, "y": 67.3, "rot": 90, "color": "#6f8fb0"},
		{"type": "parasol", "x": -62, "y": 72, "color": "#d6a84a"}, {"type": "towel", "x": -60.6, "y": 72.2, "rot": 90, "color": "#a83f3f"},
		{"type": "parasol", "x": -49, "y": 67, "color": "#4f8a7a"}, {"type": "towel", "x": -47.6, "y": 67.3, "rot": 90, "color": "#d6a84a"},
		{"type": "parasol", "x": -45, "y": 72, "color": "#4f6f96"}, {"type": "towel", "x": -43.6, "y": 72.1, "rot": 90, "color": "#b8574f"},
		{"type": "parasol", "x": -33, "y": 67, "color": "#a83f3f"}, {"type": "towel", "x": -31.6, "y": 67.3, "rot": 90, "color": "#4f8a7a"},
		{"type": "parasol", "x": -30, "y": 71.5, "color": "#6f8fb0"}, {"type": "towel", "x": -28.6, "y": 71.6, "rot": 90, "color": "#e2d39a"},
		{"type": "parasol", "x": -15, "y": 67, "color": "#d6a84a"}, {"type": "towel", "x": -13.6, "y": 67.3, "rot": 90, "color": "#4f6f96"},
		{"type": "parasol", "x": -7, "y": 70.5, "color": "#b8574f"}, {"type": "towel", "x": -5.6, "y": 70.6, "rot": 90, "color": "#7f9a5a"},
		{"type": "lifeguard", "x": -53, "y": 72},
		{"type": "volley", "x": -21, "y": 71.5, "size": 7},
		{"type": "icecream", "x": -36, "y": 66.5, "color": "#b8574f"},
		# La jetée
		{"type": "bollard", "x": -41.4, "y": 82}, {"type": "bollard", "x": -38.6, "y": 82},
		{"type": "bollard", "x": -41.4, "y": 89.4}, {"type": "bollard", "x": -38.6, "y": 89.4},
	],

	# Beaucoup de taxis : on est chez les touristes.
	"traffic": {"loops": [
		{"nodes": ["a1", "a2", "pc", "pe"], "cars": 3,
			"mix": {"thalie": 3, "b802": 3, "koa": 3, "baroud": 2, "k3": 2, "copine": 2, "valsette": 1, "granit": 1, "libellule": 3, "rascasse": 1, "mesange": 3, "eclair": 2, "tramontane": 2, "maquis": 2, "foudre": 1, "citadine": 1, "puce": 1, "cigale": 1, "berline": 1, "comtesse": 1, "taxi": 3, "camionnette": 1, "pickup": 1}},
		{"nodes": ["a2", "a3", "pw", "pc"], "cars": 3,
			"mix": {"thalie": 3, "b802": 3, "koa": 3, "baroud": 2, "k3": 2, "copine": 2, "valsette": 1, "granit": 1, "libellule": 3, "rascasse": 1, "mesange": 3, "eclair": 2, "tramontane": 2, "maquis": 2, "foudre": 1, "citadine": 1, "puce": 1, "cigale": 1, "berline": 1, "comtesse": 1, "taxi": 3, "camionnette": 1, "pickup": 1}},
	]},

	"rentals": [
		{"id": "g_velo", "kind": "velo", "on": "prom3", "at": 0.6, "offset": 6.2, "count": 4},
		{"id": "g_trott", "kind": "trottinette", "on": "prom2", "at": 0.4, "offset": 6.2, "count": 3},
	],

	# Le jardin, la plage et la jetée (les trottoirs sont générés).
	"walk_nodes": {
		"g_glace": [-26.5, 45.4], "g_jard": [-26.5, 49.4],
		"g_jw": [-33.2, 49.4], "g_je": [-20.9, 49.4],
		"g_b_1": [-70, 69.5], "g_b_2": [-55, 69], "g_b_3": [-40, 69.5], "g_b_4": [-25, 69], "g_b_5": [-10, 68.5],
		"g_pier_a": [-40, 78], "g_pier": [-40, 87.5],
	},
	"walk_links": [
		"g_glace g_jard", "g_jard g_jw", "g_jard g_je", "g_jw ~", "g_je ~",
		"g_b_1 g_b_2", "g_b_2 g_b_3", "g_b_3 g_b_4", "g_b_4 g_b_5",
		"g_b_2 ~", "g_b_3 ~", "g_b_4 ~", "g_b_5 ~",
		"g_b_3 g_pier_a", "g_pier_a g_pier",
	],

	"npc_count": 20,
}
