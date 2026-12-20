## PLAGE DES GUIMAUVES — quartier balnéaire, à l'ouest du Vieux-Carillon.
## Hôtels pastel, glacier, promenade bordée de palmiers, plage de sable et jetée.
##
## Coordonnées de la ville : x vers l'est, y vers le sud, en mètres. Le quartier occupe x -80 → 0.
## On y entre par les deux rues est-ouest du Vieux-Carillon (y 20 → 28 et y 52 → 60).
##
## Plan :
##   - rues nord-sud : x -60→-52 et x -28→-20 ; rues est-ouest : y 20→28 et y 52→60
##   - au centre, le jardin des Guimauves et le Glacier Chamallow
##   - la promenade (y 60→64), la plage (y 64→74), la mer et la jetée au sud

const ZONE := {
	"id": "plage",
	"name": "Plage des Guimauves",
	"area": {"x": -80, "y": 0, "w": 80, "h": 80},

	"ground": [
		{"kind": "sidewalk", "x": -80, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": -52, "y": 0, "w": 24, "h": 20},
		{"kind": "sidewalk", "x": -20, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": -80, "y": 28, "w": 20, "h": 24},
		{"kind": "plaza", "x": -52, "y": 28, "w": 24, "h": 24},
		{"kind": "grass", "x": -49, "y": 42, "w": 6, "h": 6},
		{"kind": "grass", "x": -37, "y": 42, "w": 6, "h": 6},
		{"kind": "sidewalk", "x": -20, "y": 28, "w": 20, "h": 24},
		# La promenade, la plage, la mer (le sable descend dans l'eau) et la jetée.
		{"kind": "sidewalk", "x": -80, "y": 60, "w": 80, "h": 4},
		{"kind": "sand", "x": -80, "y": 64, "w": 80, "h": 10},
		{"kind": "water", "x": -80, "y": 74, "w": 38, "h": 6, "shore": "beach"},
		{"kind": "water", "x": -38, "y": 74, "w": 38, "h": 6, "shore": "beach"},
		{"kind": "boardwalk", "x": -42, "y": 74, "w": 4, "h": 6},
	],

	"roads": [
		{"dir": "v", "x": -60, "y": 0, "w": 8, "h": 60},
		{"dir": "v", "x": -28, "y": 0, "w": 8, "h": 60},
		{"dir": "h", "x": -80, "y": 20, "w": 80, "h": 8},
		{"dir": "h", "x": -80, "y": 52, "w": 80, "h": 8},
	],

	"buildings": [
		# Villas du nord-ouest
		{"id": "g_v1", "x": -79.5, "y": 7, "w": 8, "h": 10.5, "height": 7, "color": "#ffd6e0", "roof": "hip", "roof_color": "#ff9fb2", "door": "s"},
		{"id": "g_v2", "x": -71, "y": 7, "w": 8.5, "h": 10.5, "height": 8, "color": "#d6f5ff", "roof": "gable", "roof_color": "#7fc6e6", "door": "s"},
		{"id": "g_v3", "x": -79.5, "y": 0.5, "w": 17, "h": 6, "height": 6, "color": "#fff3c4", "roof": "flat", "roof_color": "#f2c66d"},
		# Le Grand Hôtel des Guimauves
		{"id": "g_hotel", "x": -49.5, "y": 0.5, "w": 19, "h": 17, "height": 15, "color": "#ffe1ec", "roof": "flat", "roof_color": "#f7a6c4", "door": "s"},
		# Nord-est
		{"id": "g_ne1", "x": -17.5, "y": 7.5, "w": 8, "h": 10, "height": 7, "color": "#c9f0d8", "roof": "gable", "roof_color": "#5fb3a8", "door": "s"},
		{"id": "g_ne2", "x": -9, "y": 7.5, "w": 8.5, "h": 10, "height": 9, "color": "#ffe0b8", "roof": "hip", "roof_color": "#ffb38a", "door": "s"},
		{"id": "g_ne3", "x": -17.5, "y": 0.5, "w": 17, "h": 6.5, "height": 6, "color": "#e6dcff", "roof": "flat", "roof_color": "#b9a4f0"},
		# Résidences de l'ouest
		{"id": "g_w1", "x": -79.5, "y": 30.5, "w": 17, "h": 8.5, "height": 12, "color": "#bfe0f7", "roof": "flat", "roof_color": "#7fb2dc", "door": "n"},
		{"id": "g_w2", "x": -79.5, "y": 40, "w": 8, "h": 9.5, "height": 7, "color": "#fde9a6", "roof": "gable", "roof_color": "#e9897d", "door": "s"},
		{"id": "g_w3", "x": -71, "y": 40, "w": 8.5, "h": 9.5, "height": 9, "color": "#f9b9c6", "roof": "hip", "roof_color": "#e9897d", "door": "s"},
		# Est : boutique de surf, bar de plage, appartements
		{"id": "g_e1", "x": -17.5, "y": 30.5, "w": 8, "h": 9, "height": 6, "color": "#8fd6c9", "roof": "gable", "roof_color": "#3fa39a", "door": "n"},
		{"id": "g_e2", "x": -9, "y": 30.5, "w": 8.5, "h": 9, "height": 5, "color": "#ffd27a", "roof": "flat", "roof_color": "#ff9fb2", "door": "n"},
		{"id": "g_e3", "x": -17.5, "y": 40, "w": 17, "h": 9.5, "height": 10, "color": "#ffe0ec", "roof": "hip", "roof_color": "#f7a6c4", "door": "s"},
	],

	"interiors": [
		{
			"id": "chamallow",
			"name": "Glacier Chamallow",
			"sign": "CHAMALLOW",
			"x": -45.5, "y": 31, "w": 11, "h": 9,
			"height": 4.2,
			"color": "#fff0f6",
			"roof_color": "#f7a6c4",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			# Ouvert de la fin de matinée jusque tard le soir.
			"hours": [10, 23],
			"furniture": [
				{"kind": "fridge", "x": -44.8, "y": 31.7, "w": 1.5, "h": 4.5},
				{"kind": "counter", "x": -43, "y": 34.6, "w": 6, "h": 0.8},
				{"kind": "shelf", "x": -36, "y": 31.7, "w": 1, "h": 3.5},
			],
			"keeper": {"x": -40, "y": 33.4, "facing": 90, "name": "Lulu", "greeting": "Une boule ou deux ?",
				"look": {"skin": "#ffd9b8", "shirt": "#ffc2d4", "pants": "#fffaf3", "hair": "#e0703a", "hair_style": "bun", "scale": 0.98}},
			"robbery": {"cash_min": 120, "cash_max": 220},
		},
	],

	"jobs": {
		"drops": [
			{"name": "au bout de la jetée de la plage", "x": -40, "y": 78.5},
			{"name": "devant le Grand Hôtel", "x": -40, "y": 18.8},
			{"name": "près du poste des sauveteurs", "x": -56, "y": 70.5},
		],
	},

	"props": [
		# Le jardin des Guimauves
		{"type": "palm", "x": -46, "y": 45}, {"type": "palm", "x": -34, "y": 45},
		{"type": "palm", "x": -48.5, "y": 35}, {"type": "palm", "x": -31.5, "y": 35},
		{"type": "bench", "x": -46, "y": 48.5, "rot": 0},
		{"type": "bench", "x": -34, "y": 48.5, "rot": 0},
		{"type": "flowerbed", "x": -46, "y": 41.2, "size": 0.8, "color": "#ffb3c7"},
		{"type": "picnic", "x": -34, "y": 41.6},
		# Réverbères
		{"type": "lamp", "x": -59.6, "y": 10}, {"type": "lamp", "x": -52.4, "y": 10},
		{"type": "lamp", "x": -27.6, "y": 10}, {"type": "lamp", "x": -20.4, "y": 10},
		{"type": "lamp", "x": -70, "y": 19.6}, {"type": "lamp", "x": -10, "y": 19.6},
		{"type": "lamp", "x": -70, "y": 28.4}, {"type": "lamp", "x": -10, "y": 28.4},
		{"type": "lamp", "x": -59.6, "y": 40}, {"type": "lamp", "x": -20.4, "y": 40},
		{"type": "lamp", "x": -72, "y": 60.4}, {"type": "lamp", "x": -45, "y": 60.4},
		{"type": "lamp", "x": -34, "y": 60.4}, {"type": "lamp", "x": -14, "y": 60.4},
		# La promenade : palmiers et bancs face à la mer
		{"type": "palm", "x": -76, "y": 63.3}, {"type": "palm", "x": -63, "y": 63.3},
		{"type": "palm", "x": -47, "y": 63.3}, {"type": "palm", "x": -33, "y": 63.3},
		{"type": "palm", "x": -17, "y": 63.3}, {"type": "palm", "x": -5, "y": 63.3},
		{"type": "bench", "x": -66, "y": 63.4, "rot": 0},
		{"type": "bench", "x": -51, "y": 63.4, "rot": 0},
		{"type": "bench", "x": -29, "y": 63.4, "rot": 0},
		{"type": "bench", "x": -13.5, "y": 63.4, "rot": 0},
		# La plage
		{"type": "hut", "x": -77.5, "y": 66.5, "color": "#9fc8ff"},
		{"type": "hut", "x": -75, "y": 66.5, "color": "#ff9fb2"},
		{"type": "hut", "x": -72.5, "y": 66.5, "color": "#c6e88f"},
		{"type": "parasol", "x": -66, "y": 66.5, "color": "#ff9fb2"}, {"type": "towel", "x": -64.6, "y": 66.8, "rot": 90, "color": "#9fc8ff"},
		{"type": "parasol", "x": -62, "y": 71.5, "color": "#ffd27a"}, {"type": "towel", "x": -60.6, "y": 71.7, "rot": 90, "color": "#f26d6d"},
		{"type": "parasol", "x": -49, "y": 66.5, "color": "#8fd6c9"}, {"type": "towel", "x": -47.6, "y": 66.8, "rot": 90, "color": "#ffd27a"},
		{"type": "parasol", "x": -45, "y": 71.5, "color": "#b9a4f0"}, {"type": "towel", "x": -43.6, "y": 71.6, "rot": 90, "color": "#ff9fb2"},
		{"type": "parasol", "x": -33, "y": 66.5, "color": "#f26d6d"}, {"type": "towel", "x": -31.6, "y": 66.8, "rot": 90, "color": "#8fd6c9"},
		{"type": "parasol", "x": -30, "y": 71.5, "color": "#9fc8ff"}, {"type": "towel", "x": -28.6, "y": 71.6, "rot": 90, "color": "#fff0a0"},
		{"type": "parasol", "x": -15, "y": 66.5, "color": "#ffd27a"}, {"type": "towel", "x": -13.6, "y": 66.8, "rot": 90, "color": "#b9a4f0"},
		{"type": "parasol", "x": -6, "y": 71.5, "color": "#ff9fb2"}, {"type": "towel", "x": -4.6, "y": 71.6, "rot": 90, "color": "#c6e88f"},
		{"type": "lifeguard", "x": -52, "y": 72},
		{"type": "volley", "x": -20, "y": 72.5, "size": 7},
		{"type": "icecream", "x": -36, "y": 66.3, "color": "#ff9fb2"},
		# Bouts de rue fermés (bord de la ville)
		{"type": "barrier", "x": -56, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": -24, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": -79.4, "y": 24, "size": 8, "rot": 90},
		{"type": "barrier", "x": -79.4, "y": 56, "size": 8, "rot": 90},
	],

	"rentals": [
		{"id": "g_velo", "kind": "velo", "x": -58.5, "y": 62.9, "rot": 0, "count": 4},
		{"id": "g_trott", "kind": "trottinette", "x": -22, "y": 63.0, "rot": 0, "count": 3},
	],

	# Beaucoup de taxis : on est chez les touristes.
	"traffic": {"ring": [[-56, 24], [-24, 24], [-24, 56], [-56, 56]], "cars": 4,
		"mix": {"citadine": 3, "berline": 2, "taxi": 3, "camionnette": 1, "pickup": 1}},

	"walk_nodes": {
		"g_nw_a": [-61.25, 2], "g_nw_c": [-61.25, 18.75], "g_nw_b": [-78, 18.75],
		"g_nm_a": [-50.75, 2], "g_nm_b": [-50.75, 18.75], "g_nm_door": [-40, 18.75], "g_nm_c": [-29.25, 18.75], "g_nm_d": [-29.25, 2],
		"g_ne_a": [-18.75, 2], "g_ne_b": [-18.75, 18.75], "g_ne_c": [-2, 18.75],
		"g_wm_a": [-78, 29.25], "g_wm_b": [-61.25, 29.25], "g_wm_c": [-61.25, 50.75], "g_wm_d": [-78, 50.75],
		"g_c_nw": [-50.75, 29.25], "g_c_ne": [-29.25, 29.25], "g_c_se": [-29.25, 50.75], "g_c_s": [-40, 50.75], "g_c_sw": [-50.75, 50.75],
		"g_glace": [-40, 41.5],
		"g_em_a": [-18.75, 29.25], "g_em_b": [-2, 29.25], "g_em_c": [-18.75, 50.75], "g_em_d": [-2, 50.75],
		# La promenade
		"g_p_1": [-78, 61.5], "g_p_2": [-70, 61.5], "g_p_3": [-61.25, 61.5], "g_p_4": [-55, 61.5], "g_p_5": [-50.75, 61.5],
		"g_p_6": [-40, 61.5], "g_p_7": [-29.25, 61.5], "g_p_8": [-25, 61.5], "g_p_9": [-18.75, 61.5], "g_p_10": [-10, 61.5],
		"g_p_11": [-2, 61.5],
		# La plage et la jetée
		"g_b_1": [-70, 69], "g_b_2": [-55, 69], "g_b_3": [-40, 69], "g_b_4": [-25, 69], "g_b_5": [-10, 69],
		"g_pier": [-40, 78.5],
	},
	"walk_links": [
		# Raccords avec le Vieux-Carillon (même trottoir)
		"g_ne_c nw_b", "g_em_b wm_a", "g_em_d wm_d", "g_p_11 q_a",
		# Trottoirs
		"g_nw_a g_nw_c", "g_nw_c g_nw_b",
		"g_nm_a g_nm_b", "g_nm_b g_nm_door", "g_nm_door g_nm_c", "g_nm_c g_nm_d",
		"g_ne_a g_ne_b", "g_ne_b g_ne_c",
		"g_wm_a g_wm_b", "g_wm_b g_wm_c", "g_wm_c g_wm_d",
		"g_c_nw g_c_ne", "g_c_ne g_c_se", "g_c_se g_c_s", "g_c_s g_c_sw", "g_c_sw g_c_nw", "g_c_s g_glace",
		"g_em_a g_em_b", "g_em_a g_em_c", "g_em_c g_em_d",
		# Promenade, plage, jetée
		"g_p_1 g_p_2", "g_p_2 g_p_3", "g_p_3 g_p_4", "g_p_4 g_p_5", "g_p_5 g_p_6", "g_p_6 g_p_7",
		"g_p_7 g_p_8", "g_p_8 g_p_9", "g_p_9 g_p_10", "g_p_10 g_p_11",
		"g_p_2 g_b_1", "g_p_4 g_b_2", "g_p_6 g_b_3", "g_p_8 g_b_4", "g_p_10 g_b_5",
		"g_b_1 g_b_2", "g_b_2 g_b_3", "g_b_3 g_b_4", "g_b_4 g_b_5", "g_b_3 g_pier",
		# Passages piétons (=)
		"g_nw_c g_nm_b =", "g_wm_b g_c_nw =", "g_wm_c g_c_sw =", "g_nw_c g_wm_b =", "g_nm_b g_c_nw =",
		"g_nm_c g_ne_b =", "g_c_ne g_em_a =", "g_c_se g_em_c =", "g_nm_c g_c_ne =", "g_ne_b g_em_a =",
		"g_ne_c g_em_b =", "g_nw_b g_wm_a =",
		"g_wm_d g_p_1 =", "g_wm_c g_p_3 =", "g_c_sw g_p_5 =", "g_c_s g_p_6 =", "g_c_se g_p_7 =",
		"g_em_c g_p_9 =", "g_em_d g_p_11 =",
	],

	"npc_count": 12,
}
