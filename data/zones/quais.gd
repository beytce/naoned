## LES QUAIS — deuxième quartier de Port-Mirabelle, à l'est du Vieux-Carillon.
## Le port, ses entrepôts et le marché aux poissons ; le territoire des Chapeaux-Melon.
##
## Coordonnées de la ville (comme le Vieux-Carillon) : x vers l'est, y vers le sud, en mètres.
## Le quartier occupe x 80 → 160. On y entre par la rue du nord (y 20 → 28), dans le
## prolongement de celle du Vieux-Carillon ; la rue du sud est fermée côté Carillon (garage).
##
## Plan :
##   - rues nord-sud : x 100→108 et x 132→140 ; rues est-ouest : y 20→28 et y 52→60
##   - au centre, le marché aux poissons (place) ; à l'est, le dépôt de conteneurs
##   - le quai au sud (y 60→66), deux jetées dans le port

const ZONE := {
	"id": "quais",
	"name": "Les Quais",
	# Où commence et finit le quartier (pour annoncer son nom quand on y entre).
	"area": {"x": 80, "y": 0, "w": 80, "h": 80},

	"ground": [
		{"kind": "sidewalk", "x": 80, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 108, "y": 0, "w": 24, "h": 20},
		{"kind": "sidewalk", "x": 140, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 80, "y": 28, "w": 20, "h": 24},
		{"kind": "plaza", "x": 108, "y": 28, "w": 24, "h": 24},
		{"kind": "grass", "x": 116.5, "y": 45, "w": 7, "h": 3.8},
		{"kind": "sidewalk", "x": 140, "y": 28, "w": 20, "h": 24},
		{"kind": "sidewalk", "x": 80, "y": 60, "w": 80, "h": 6},
		# Les deux jetées, puis l'eau du port autour.
		{"kind": "sidewalk", "x": 112, "y": 66, "w": 6, "h": 10},
		{"kind": "sidewalk", "x": 144, "y": 66, "w": 6, "h": 10},
		{"kind": "water", "x": 80, "y": 66, "w": 32, "h": 14},
		{"kind": "water", "x": 118, "y": 66, "w": 26, "h": 14},
		{"kind": "water", "x": 150, "y": 66, "w": 10, "h": 14},
		{"kind": "water", "x": 112, "y": 76, "w": 6, "h": 4},
		{"kind": "water", "x": 144, "y": 76, "w": 6, "h": 4},
	],

	"roads": [
		{"dir": "v", "x": 100, "y": 0, "w": 8, "h": 60},
		{"dir": "v", "x": 132, "y": 0, "w": 8, "h": 60},
		{"dir": "h", "x": 80, "y": 20, "w": 80, "h": 8},
		{"dir": "h", "x": 80, "y": 52, "w": 80, "h": 8},
	],

	"buildings": [
		# Pâté nord-ouest : hangars
		{"id": "kw1", "x": 80.5, "y": 6, "w": 17.5, "h": 11.5, "height": 8, "color": "#c9d3e6", "roof": "flat", "roof_color": "#8f9bb8", "door": "s"},
		{"id": "kw2", "x": 80.5, "y": 0.5, "w": 17.5, "h": 5, "height": 6, "color": "#d8c9b8", "roof": "flat", "roof_color": "#a07a5a"},
		# L'entrepôt des Chapeaux-Melon
		{"id": "melon", "x": 110, "y": 1, "w": 20, "h": 15.5, "height": 9, "color": "#d8c9b8", "roof": "gable", "roof_color": "#5a4d6e", "door": "s"},
		# Pâté nord-est
		{"id": "kne1", "x": 142.5, "y": 8, "w": 16.5, "h": 9.5, "height": 7, "color": "#bfe0f7", "roof": "hip", "roof_color": "#7fb2dc", "door": "s"},
		{"id": "kne2", "x": 142.5, "y": 0.5, "w": 16.5, "h": 6.5, "height": 10, "color": "#f9b9c6", "roof": "flat", "roof_color": "#e9897d"},
		# Pâté ouest, derrière la poissonnerie
		{"id": "kw3", "x": 80.5, "y": 41, "w": 17, "h": 9, "height": 7, "color": "#b8ead3", "roof": "gable", "roof_color": "#5fb3a8", "door": "s"},
		{"id": "kw4", "x": 93.5, "y": 30.5, "w": 4, "h": 9, "height": 8, "color": "#fde9a6", "roof": "hip", "roof_color": "#e9897d", "door": "n"},
	],

	"interiors": [
		{
			"id": "sardine",
			"name": "Poissonnerie La Sardine Dorée",
			"sign": "LA SARDINE",
			"x": 81.5, "y": 30.5, "w": 11, "h": 9,
			"height": 4.2,
			"color": "#e8f6fb",
			"roof_color": "#5fa8c9",
			"door": {"side": "n", "at": 0.5, "width": 1.6},
			# Le poisson se vend le matin et l'après-midi.
			"hours": [6, 19],
			"furniture": [
				{"kind": "fridge", "x": 82.2, "y": 31.2, "w": 1.5, "h": 6.5},
				{"kind": "counter", "x": 85.5, "y": 35.6, "w": 5, "h": 0.8},
				{"kind": "shelf", "x": 91, "y": 33.5, "w": 1, "h": 4.5},
			],
			"keeper": {"x": 88, "y": 37.2, "facing": -90, "name": "Madame Merlu", "greeting": "Du frais, du très frais !",
				"look": {"skin": "#ffe0c7", "shirt": "#8fd6c9", "pants": "#4f8a8b", "hair": "#d7d0e0", "hair_style": "bun", "scale": 1.0}},
			"robbery": {"cash_min": 200, "cash_max": 350},
		},
	],

	# Le gang du quartier : ses membres ne quittent pas leur territoire et se défendent entre eux.
	"gangs": [
		{"id": "melon", "name": "Chapeau-Melon", "count": 4, "area": {"x": 80, "y": 0, "w": 80, "h": 80},
			"look": {"shirt": "#4a4060", "pants": "#2d2430", "hair": "#2d2430", "hair_style": "bowler", "scale": 1.05, "outfit": "suit", "tie": "#b98aa0"},
			"talk": ["Ici, c'est chez les Chapeaux-Melon.", "On t'a à l'œil, l'ami.", "Circule. Ce quai est à nous.", "Gaston cherche des gens sérieux. T'en es ?"],
			"defend": ["Touche pas aux Melons !", "Tu vas le regretter !", "Les gars, on s'en occupe !"]},
	],

	"jobs": {
		"contacts": [
			{"id": "gaston", "x": 124.5, "y": 17.4, "facing": 90, "name": "Gaston",
				"look": {"skin": "#e0a77e", "shirt": "#4a4060", "pants": "#2d2430", "hair": "#2d2430", "hair_style": "bowler", "scale": 1.12}},
		],
		"drops": [
			{"name": "devant l'entrepôt des Chapeaux-Melon", "x": 120, "y": 19.2},
			{"name": "au bout de la jetée ouest", "x": 115, "y": 74},
			{"name": "au bout de la jetée est", "x": 147, "y": 74},
			{"name": "derrière les conteneurs", "x": 157.5, "y": 40},
			{"name": "devant la poissonnerie", "x": 87, "y": 29.3},
		],
	},

	"props": [
		# Marché aux poissons
		{"type": "stall", "x": 114, "y": 36, "rot": 90, "color": "#9fc8ff"},
		{"type": "stall", "x": 114, "y": 44, "rot": 90, "color": "#8fd6c9"},
		{"type": "stall", "x": 126, "y": 36, "rot": 270, "color": "#ffd27a"},
		{"type": "stall", "x": 126, "y": 44, "rot": 270, "color": "#ff9fb2"},
		{"type": "crates", "x": 120, "y": 33, "color": "#d9a77c"},
		{"type": "tree", "x": 120, "y": 47},
		{"type": "planter", "x": 112, "y": 32, "color": "#ffd27a"},
		{"type": "planter", "x": 128.5, "y": 32, "color": "#ff9fb2"},
		{"type": "bush", "x": 117.5, "y": 46.2, "size": 0.55, "color": "#ffffff"},
		{"type": "planter", "x": 110, "y": 64.4, "color": "#9fc8ff"},
		{"type": "planter", "x": 143, "y": 64.4, "color": "#ffb3c7"},
		# Dépôt de conteneurs (rot 90 : posés nord-sud)
		{"type": "container", "x": 147, "y": 35, "rot": 90, "color": "#ff9a8b"},
		{"type": "container", "x": 151, "y": 35, "rot": 90, "color": "#9fc8ff"},
		{"type": "container", "x": 147, "y": 45, "rot": 90, "color": "#c6e88f"},
		{"type": "container", "x": 153, "y": 45, "rot": 90, "color": "#ffd27a"},
		{"type": "crates", "x": 156.5, "y": 33, "color": "#b88462"},
		# Caisses sur le quai
		{"type": "crates", "x": 120, "y": 63.6, "color": "#d9a77c"},
		# Réverbères
		{"type": "lamp", "x": 99.6, "y": 10}, {"type": "lamp", "x": 108.4, "y": 10},
		{"type": "lamp", "x": 131.6, "y": 10}, {"type": "lamp", "x": 140.4, "y": 10},
		{"type": "lamp", "x": 90, "y": 19.6}, {"type": "lamp", "x": 150, "y": 19.6},
		{"type": "lamp", "x": 90, "y": 28.4}, {"type": "lamp", "x": 150, "y": 28.4},
		{"type": "lamp", "x": 99.6, "y": 40}, {"type": "lamp", "x": 140.4, "y": 40},
		{"type": "lamp", "x": 90, "y": 51.6}, {"type": "lamp", "x": 150, "y": 51.6},
		{"type": "lamp", "x": 104, "y": 60.4}, {"type": "lamp", "x": 136, "y": 60.4},
		{"type": "lamp", "x": 117.4, "y": 72}, {"type": "lamp", "x": 149.4, "y": 72},
		# Le quai : bittes d'amarrage et bancs
		{"type": "bollard", "x": 90, "y": 65.3}, {"type": "bollard", "x": 104, "y": 65.3},
		{"type": "bollard", "x": 124, "y": 65.3}, {"type": "bollard", "x": 138, "y": 65.3},
		{"type": "bollard", "x": 155, "y": 65.3},
		{"type": "bench", "x": 96, "y": 64.6, "rot": 0},
		{"type": "bench", "x": 130, "y": 64.6, "rot": 0},
		# Chantiers au bout des rues
		{"type": "barrier", "x": 104, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": 136, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": 159.4, "y": 24, "size": 8, "rot": 90},
		{"type": "barrier", "x": 159.4, "y": 56, "size": 8, "rot": 90},
	],

	# Garée dans le bout de rue fermé du sud-ouest.
	"vehicles": [
		{"id": "camionnette", "name": "la camionnette", "x": 89, "y": 54.2, "heading": 0, "color": "#c9d3e6", "style": "camionnette"},
	],

	# Circulation : une boucle autour du marché aux poissons.
	"traffic": {"ring": [[104, 24], [136, 24], [136, 56], [104, 56]], "cars": 4,
		# Plus d'utilitaires sur le port.
		"mix": {"citadine": 2, "berline": 1, "taxi": 1, "camionnette": 3, "pickup": 3}},

	"rentals": [
		{"id": "k_velo", "kind": "velo", "x": 84, "y": 64.6, "rot": 0, "count": 4},
		{"id": "k_trott", "kind": "trottinette", "x": 150, "y": 64.4, "rot": 0, "count": 3},
	],
	"walk_nodes": {
		"k_nw_a": [98.75, 2], "k_nw_c": [98.75, 18.75],
		"k_nm_a": [109.25, 2], "k_nm_b": [109.25, 18.75], "k_nm_door": [120, 18.75], "k_nm_c": [130.75, 18.75], "k_nm_d": [130.75, 2],
		"k_ne_a": [141.25, 2], "k_ne_b": [141.25, 18.75], "k_ne_c": [158, 18.75],
		"k_wm_b": [98.75, 29.25], "k_wm_c": [98.75, 50.75],
		"k_pc_nw": [109.25, 29.25], "k_pc_ne": [130.75, 29.25], "k_pc_se": [130.75, 50.75], "k_pc_sw": [109.25, 50.75],
		"k_p_nw": [110.2, 30.2], "k_p_ne": [129.8, 30.2], "k_p_se": [129.8, 49.8], "k_p_sw": [110.2, 49.8],
		"k_em_a": [141.25, 29.25], "k_em_b": [158, 29.25], "k_em_c": [141.25, 50.75], "k_em_d": [158, 50.75],
		"kq_1": [98.75, 61.5], "kq_2": [109.25, 61.5], "kq_p1": [115, 61.5], "kq_3": [130.75, 61.5],
		"kq_4": [141.25, 61.5], "kq_p2": [147, 61.5], "kq_e": [158, 61.5],
		"kj_1": [115, 74], "kj_2": [147, 74],
	},
	"walk_links": [
		# Raccords avec le Vieux-Carillon (même trottoir, pas de rue à traverser)
		"ne_c k_nw_c", "em_b k_wm_b", "em_d k_wm_c", "q_e kq_1",
		# Trottoirs
		"k_nw_a k_nw_c",
		"k_nm_a k_nm_b", "k_nm_b k_nm_door", "k_nm_door k_nm_c", "k_nm_c k_nm_d",
		"k_ne_a k_ne_b", "k_ne_b k_ne_c",
		"k_wm_b k_wm_c",
		"k_em_a k_em_b", "k_em_a k_em_c", "k_em_c k_em_d",
		# Marché aux poissons
		"k_p_nw k_p_ne", "k_p_ne k_p_se", "k_p_se k_p_sw", "k_p_sw k_p_nw",
		"k_pc_nw k_p_nw", "k_pc_ne k_p_ne", "k_pc_se k_p_se", "k_pc_sw k_p_sw",
		# Quai et jetées
		"kq_1 kq_2", "kq_2 kq_p1", "kq_p1 kq_3", "kq_3 kq_4", "kq_4 kq_p2", "kq_p2 kq_e",
		"kq_p1 kj_1", "kq_p2 kj_2",
		# Passages piétons (=)
		"k_nw_c k_nm_b =", "k_nm_c k_ne_b =", "k_nw_c k_wm_b =", "k_nm_b k_pc_nw =", "k_nm_c k_pc_ne =",
		"k_ne_b k_em_a =", "k_ne_c k_em_b =", "k_wm_b k_pc_nw =", "k_pc_ne k_em_a =",
		"k_wm_c k_pc_sw =", "k_pc_se k_em_c =",
		"k_wm_c kq_1 =", "k_pc_sw kq_2 =", "k_pc_se kq_3 =", "k_em_c kq_4 =", "k_em_d kq_e =",
	],

	"npc_count": 11,
}
