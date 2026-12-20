## PLACE DU CARILLON — première zone de Port-Mirabelle (Vieux-Carillon).
##
## Tout ce qui est dans la zone est ici. Pour ajouter une maison, un arbre, un banc :
## ajouter une ligne dans la bonne liste. Repère : x vers l'est, y vers le sud, en mètres.
## Un rectangle = coin haut-gauche (x, y) + largeur w + profondeur h.
##
## Plan (80 × 80 m) :
##   - rues nord-sud : x 20→28 et x 52→60 ; rues est-ouest : y 20→28 et y 52→60
##   - la place au centre (28→52), cinq pâtés de maisons autour
##   - le quai au sud (y 60→66), puis le canal

const ZONE := {
	"id": "carillon",
	"name": "Vieux-Carillon",
	"area": {"x": 0, "y": 0, "w": 80, "h": 80},
	"city": "Port-Mirabelle",
	"width": 80,
	"height": 80,
	# Arrêt de bus, au bord de la place, face à la supérette. facing en degrés (0 = est, -90 = nord).
	"spawn": {"x": 36.6, "y": 29.1, "facing": -90},

	# Sols : la chaussée partout, sauf ces zones.
	"ground": [
		{"kind": "sidewalk", "x": 0, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 28, "y": 0, "w": 24, "h": 20},
		{"kind": "sidewalk", "x": 60, "y": 0, "w": 20, "h": 20},
		{"kind": "sidewalk", "x": 0, "y": 28, "w": 20, "h": 24},
		{"kind": "sidewalk", "x": 60, "y": 28, "w": 20, "h": 24},
		{"kind": "plaza", "x": 28, "y": 28, "w": 24, "h": 24},
		# Pelouses aux quatre coins de la place (on peut marcher dessus).
		{"kind": "grass", "x": 31, "y": 31, "w": 6.5, "h": 6.5},
		{"kind": "grass", "x": 42.5, "y": 31, "w": 6.5, "h": 6.5},
		{"kind": "grass", "x": 31, "y": 42.5, "w": 6.5, "h": 6.5},
		{"kind": "grass", "x": 42.5, "y": 42.5, "w": 6.5, "h": 6.5},
		{"kind": "sidewalk", "x": 0, "y": 60, "w": 80, "h": 6},
		{"kind": "water", "x": 0, "y": 66, "w": 80, "h": 14},
	],

	# Chaussées (pour le marquage au sol). "h" = est-ouest, "v" = nord-sud.
	"roads": [
		{"dir": "v", "x": 20, "y": 0, "w": 8, "h": 60},
		{"dir": "v", "x": 52, "y": 0, "w": 8, "h": 60},
		{"dir": "h", "x": 0, "y": 20, "w": 80, "h": 8},
		{"dir": "h", "x": 0, "y": 52, "w": 80, "h": 8},
	],

	# Maisons pleines. roof : "gable" (deux pentes), "hip" (quatre pans), "flat" (plat).
	# door : côté de la porte décorative ("n", "s", "e", "w").
	"buildings": [
		# Pâté nord-ouest
		{"id": "nw1", "x": 0.5, "y": 8, "w": 8, "h": 9.5, "height": 7, "color": "#f9b9c6", "roof": "gable", "roof_color": "#e9897d", "door": "s"},
		{"id": "nw2", "x": 9, "y": 7, "w": 8.5, "h": 10.5, "height": 9, "color": "#b8ead3", "roof": "hip", "roof_color": "#5fb3a8", "door": "s"},
		{"id": "nw3", "x": 0.5, "y": 0.5, "w": 17, "h": 6, "height": 6, "color": "#d3c2f2", "roof": "flat", "roof_color": "#a98bd6"},
		# Pâté nord (autour de la supérette)
		{"id": "nm1", "x": 30.5, "y": 0.5, "w": 3.6, "h": 17, "height": 8.5, "color": "#d3c2f2", "roof": "gable", "roof_color": "#a98bd6", "door": "s"},
		{"id": "nm2", "x": 46, "y": 0.5, "w": 3.5, "h": 17, "height": 7, "color": "#fde9a6", "roof": "hip", "roof_color": "#e9897d", "door": "s"},
		{"id": "nm3", "x": 34.5, "y": 0.5, "w": 11, "h": 6, "height": 9.5, "color": "#bfe0f7", "roof": "flat", "roof_color": "#7fb2dc"},
		# Pâté nord-est
		{"id": "ne1", "x": 62.5, "y": 8, "w": 8, "h": 9.5, "height": 6.5, "color": "#ffd0b0", "roof": "gable", "roof_color": "#e9897d", "door": "s"},
		{"id": "ne2", "x": 71, "y": 7.5, "w": 8.5, "h": 10, "height": 8, "color": "#b8ead3", "roof": "gable", "roof_color": "#5fb3a8", "door": "s"},
		{"id": "ne3", "x": 62.5, "y": 0.5, "w": 17, "h": 6.5, "height": 10, "color": "#f9b9c6", "roof": "flat", "roof_color": "#e9897d"},
		# Pâté ouest
		{"id": "wm1", "x": 0.5, "y": 30.5, "w": 5.5, "h": 8, "height": 7, "color": "#fde9a6", "roof": "gable", "roof_color": "#e9897d", "door": "n"},
		{"id": "wm2", "x": 0.5, "y": 39.5, "w": 8, "h": 10, "height": 9, "color": "#d3c2f2", "roof": "hip", "roof_color": "#a98bd6", "door": "s"},
		{"id": "wm3", "x": 9, "y": 39.5, "w": 8.5, "h": 10, "height": 6, "color": "#bfe0f7", "roof": "gable", "roof_color": "#7fb2dc", "door": "e"},
		# Pâté est
		{"id": "em1", "x": 62.5, "y": 30.5, "w": 8, "h": 9, "height": 8, "color": "#b8ead3", "roof": "gable", "roof_color": "#5fb3a8", "door": "n"},
		{"id": "em2", "x": 71, "y": 30.5, "w": 8.5, "h": 9, "height": 6, "color": "#ffd0b0", "roof": "hip", "roof_color": "#e9897d", "door": "n"},
		# em3 : l'atelier du garage clandestin (rideau de fer côté rue, voir chop_shop).
		{"id": "em3", "x": 62.5, "y": 40, "w": 17, "h": 9.5, "height": 7, "color": "#f9b9c6", "roof": "gable", "roof_color": "#e9897d", "door": "n"},
	],

	# Bâtiments où l'on entre. door.at : position de la porte le long du mur (0 → 1).
	"interiors": [
		{
			"id": "nougat",
			"name": "Chez Nougat",
			"sign": "CHEZ NOUGAT",
			"x": 34.5, "y": 7, "w": 11, "h": 10.5,
			"height": 4.2,
			"color": "#fff3e2",
			"roof_color": "#6fc2b8",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			"furniture": [
				{"kind": "shelf", "x": 37.5, "y": 8.5, "w": 1, "h": 4},
				{"kind": "shelf", "x": 40.5, "y": 8.5, "w": 1, "h": 4},
				{"kind": "fridge", "x": 43.6, "y": 7.6, "w": 1.5, "h": 5.5},
				{"kind": "counter", "x": 35.2, "y": 14.5, "w": 3, "h": 0.8},
			],
			"keeper": {"x": 36.4, "y": 13.7, "name": "Monsieur Nougat", "greeting": "Bienvenue chez Nougat !"},
			# Caisse que l'on peut braquer : ce qu'elle contient (au hasard entre les deux).
			"robbery": {"cash_min": 150, "cash_max": 300},
		},
		{
			"id": "poivre",
			"name": "Armurerie Poivre",
			"sign": "ARMURERIE",
			"x": 6.5, "y": 30.5, "w": 11, "h": 8,
			"height": 4.2,
			"color": "#f1e4f7",
			"roof_color": "#8a7fb0",
			"door": {"side": "n", "at": 0.5, "width": 1.6},
			# shop : ce que vend le marchand quand on lui parle (voir data/weapons.gd).
			"shop": "weapons",
			# Horaires d'ouverture (de, à) ; sans horaires, ouvert jour et nuit (Chez Nougat).
			"hours": [8, 20],
			# Pas de braquage ici : la marchande est mieux armée que toi.
			"no_robbery": "Pose ça avant que je me fâche.",
			"furniture": [
				{"kind": "rack", "x": 7, "y": 31.2, "w": 0.7, "h": 6.2},
				{"kind": "rack", "x": 16.3, "y": 31.2, "w": 0.7, "h": 6.2},
				{"kind": "counter", "x": 9.5, "y": 34.6, "w": 5, "h": 0.8},
			],
			# facing : direction du regard en degrés (-90 = vers le nord, vers la porte).
			"keeper": {"x": 12, "y": 36.3, "facing": -90, "name": "Madame Poivre", "greeting": "Entre, mais essuie tes pieds.",
				"look": {"skin": "#e0a77e", "shirt": "#6f6a8f", "pants": "#4f4866", "hair": "#d7d0e0", "hair_style": "bun", "scale": 1.05}},
		},
	],

	# Où l'on se réveille après avoir été mis K.-O.
	"hospital": {"x": 40, "y": 63, "facing": -90, "name": "Dispensaire du Port"},
	# Arrêté par la police : on ressort ici (armes confisquées).
	"police_station": {"x": 70, "y": 63, "facing": -90, "name": "Commissariat du Port"},
	# Garage clandestin : on y revend les voitures volées. x, y, w, h : l'aire où se garer
	# (le bout de rue fermé, hors circulation). Prix pour une voiture intacte, réduit selon les dégâts.
	# wait : secondes avant que l'atelier reprenne une voiture.
	"chop_shop": {
		"id": "garage", "name": "Garage Clé-de-Douze", "sign": "CLÉ-DE-DOUZE",
		"x": 66, "y": 53, "w": 10, "h": 6,
		"price": 320, "price_police": 700, "price_min": 40, "wait": 120,
		"door": {"x": 67.5, "w": 7},
		# contact : Gégé propose aussi des commandes (voir data/jobs.gd).
		"keeper": {"x": 71, "y": 49.95, "facing": 90, "name": "Gégé", "contact": "gege",
			"look": {"skin": "#b97c55", "shirt": "#8fb0c9", "pants": "#4f5d7a", "hair": "#2d2430", "hair_style": "beret", "scale": 1.08}},
	},
	# Petits boulots louches. contacts : ceux qui en proposent (un « ! » au-dessus de la tête).
	# drops : où livrer un paquet (name complète « Porte ce paquet … »).
	"jobs": {
		"contacts": [
			{"id": "basile", "x": 11, "y": 63.6, "facing": -90, "name": "Basile",
				"look": {"skin": "#f6c8a4", "shirt": "#5a4d6e", "pants": "#2d2430", "hair": "#c98b4a", "hair_style": "short", "scale": 1.02}},
		],
		"drops": [
			{"name": "devant l'armurerie", "x": 12, "y": 29.3},
			{"name": "au pied de la fontaine", "x": 40, "y": 35.2},
			{"name": "au coin nord-ouest, près du chantier", "x": 18.75, "y": 2.5},
			{"name": "devant Chez Nougat", "x": 40, "y": 18.8},
			{"name": "au kiosque du quai", "x": 73, "y": 62.2},
			{"name": "au coin nord-est", "x": 78, "y": 18.75},
		],
	},
	# Agents qui patrouillent à pied dans le quartier.
	"police": {"patrols": 3},

	# Décor. rot : orientation en degrés (0 = face au sud). size : rayon ou largeur selon le type.
	"props": [
		# La place
		{"type": "fountain", "x": 40, "y": 40, "size": 3},
		{"type": "tree", "x": 34, "y": 34},
		{"type": "tree", "x": 46, "y": 34},
		{"type": "tree", "x": 34, "y": 46},
		{"type": "tree", "x": 46, "y": 46},
		{"type": "bench", "x": 36.5, "y": 32.5, "rot": 0},
		{"type": "bench", "x": 43.5, "y": 47.5, "rot": 180},
		{"type": "flowerbed", "x": 43.5, "y": 32.5, "color": "#ffb3c7"},
		{"type": "flowerbed", "x": 36.5, "y": 47.5, "color": "#ffe08a"},
		{"type": "stall", "x": 47, "y": 37, "rot": 270, "color": "#ff9fb2"},
		{"type": "stall", "x": 47, "y": 43, "rot": 270, "color": "#8fd6c9"},
		{"type": "bus_stop", "x": 33.5, "y": 29.2, "rot": 180},
		# Réverbères le long des trottoirs
		{"type": "lamp", "x": 19.6, "y": 10}, {"type": "lamp", "x": 28.4, "y": 10},
		{"type": "lamp", "x": 51.6, "y": 10}, {"type": "lamp", "x": 60.4, "y": 10},
		{"type": "lamp", "x": 10, "y": 19.6}, {"type": "lamp", "x": 70, "y": 19.6},
		{"type": "lamp", "x": 10, "y": 28.4}, {"type": "lamp", "x": 70, "y": 28.4},
		{"type": "lamp", "x": 19.6, "y": 40}, {"type": "lamp", "x": 60.4, "y": 40},
		{"type": "lamp", "x": 10, "y": 51.6}, {"type": "lamp", "x": 63.5, "y": 51.6},
		{"type": "lamp", "x": 24, "y": 60.4}, {"type": "lamp", "x": 56, "y": 60.4},
		# Le quai
		{"type": "tree", "x": 8, "y": 64.5},
		{"type": "tree", "x": 30, "y": 64.5},
		{"type": "tree", "x": 50, "y": 64.5},
		{"type": "bench", "x": 16, "y": 64.6, "rot": 0},
		{"type": "bench", "x": 44, "y": 64.6, "rot": 0},
		{"type": "bench", "x": 66, "y": 64.6, "rot": 0},
		{"type": "kiosk", "x": 73, "y": 64.2, "color": "#ffc2a6"},
		{"type": "planter", "x": 4, "y": 64.4, "color": "#ffb3c7"},
		{"type": "planter", "x": 24, "y": 64.4, "color": "#fff0a0"},
		{"type": "planter", "x": 37, "y": 64.4, "color": "#c9b3ff"},
		{"type": "planter", "x": 58, "y": 64.4, "color": "#ffb3c7"},
		{"type": "bush", "x": 54, "y": 64.5, "size": 0.6, "color": "#ffffff"},
		{"type": "bush", "x": 20, "y": 64.5, "size": 0.6},
		# Chantiers au bout des rues (limites de la zone pour l'instant)
		{"type": "barrier", "x": 24, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": 56, "y": 0.6, "size": 8, "rot": 0},
		{"type": "barrier", "x": 0.6, "y": 24, "size": 8, "rot": 90},
		# (à l'est, la rue du nord continue vers les Quais : data/zones/quais.gd)
		{"type": "barrier", "x": 0.6, "y": 56, "size": 8, "rot": 90},
		# La rue du sud reste fermée côté Carillon : le garage est au bout.
		{"type": "barrier", "x": 79.4, "y": 56, "size": 8, "rot": 90},
	],

	# Véhicules garés. heading en degrés : 0 = vers l'est, 90 = vers le sud.
	# Garés dans les bouts de rue fermés par les chantiers, là où la circulation ne passe pas.
	"vehicles": [
		{"id": "bulle", "name": "la Bulle", "x": 57.6, "y": 12, "heading": -90, "color": "#ffd66e"},
		{"id": "menthe", "name": "la voiture", "x": 11, "y": 21.6, "heading": 180, "color": "#9fe0cf"},
	],

	# Circulation : les voitures tournent autour de la place, dans les deux sens, en roulant à droite.
	# ring : le milieu des rues, dans l'ordre (sens des aiguilles d'une montre vu de dessus).
	# Vitesses en m/s (8 m/s ≈ 30 km/h).
	"traffic": {
		"ring": [[24, 24], [56, 24], [56, 56], [24, 56]],
		"lane_offset": 2.0,
		"cars": 5,
		"cruise": 8.0,
		"corner": 4.5,
		"colors": ["#ff9fb2", "#9fc8ff", "#c6e88f", "#ffb38a", "#b9a4f0", "#8fd6c9", "#f7a6e0", "#fff0a0"],
	},

	# Chemins des passants : des points, et les liaisons entre eux.
	# Une liaison finie par " =" dessine un passage piéton.
	# Libre-service : vélos (Vélo'Mirabelle) et trottinettes (Zou !). rot : sens de la rangée (0 = est).
	"rentals": [
		{"id": "c_velo", "kind": "velo", "x": 33, "y": 64.6, "rot": 0, "count": 4},
		{"id": "c_trott", "kind": "trottinette", "x": 47, "y": 64.6, "rot": 0, "count": 3},
	],
	"walk_nodes": {
		"nw_a": [18.75, 2], "nw_c": [18.75, 18.75], "nw_b": [2, 18.75],
		"nm_a": [29.25, 2], "nm_b": [29.25, 18.75], "nm_door": [40, 18.75], "nm_c": [50.75, 18.75], "nm_d": [50.75, 2],
		"ne_a": [61.25, 2], "ne_b": [61.25, 18.75], "ne_c": [78, 18.75],
		"wm_a": [2, 29.25], "wm_b": [18.75, 29.25], "wm_c": [18.75, 50.75], "wm_d": [2, 50.75],
		"em_a": [61.25, 29.25], "em_b": [78, 29.25], "em_c": [61.25, 50.75], "em_d": [78, 50.75],
		# La place : bords des passages piétons, tour de la place, tour de la fontaine
		"pc_nw": [29.25, 29.25], "pc_n": [40, 29.25], "pc_ne": [50.75, 29.25],
		"pc_se": [50.75, 50.75], "pc_s": [40, 50.75], "pc_sw": [29.25, 50.75],
		"p_nw": [30.2, 30.2], "p_n": [40, 30.2], "p_ne": [49.8, 30.2], "p_e": [49.8, 40],
		"p_se": [49.8, 49.8], "p_s": [40, 49.8], "p_sw": [30.2, 49.8], "p_w": [30.2, 40],
		"f_n": [40, 35], "f_e": [45, 40], "f_s": [40, 45], "f_w": [35, 40],
		# Le quai
		"q_a": [2, 61.5], "q_1": [18.75, 61.5], "q_2": [29.25, 61.5], "q_3": [40, 61.5],
		"q_4": [50.75, 61.5], "q_5": [61.25, 61.5], "q_e": [78, 61.5],
	},
	"walk_links": [
		# Trottoirs
		"nw_a nw_c", "nw_c nw_b",
		"nm_a nm_b", "nm_b nm_door", "nm_door nm_c", "nm_c nm_d",
		"ne_a ne_b", "ne_b ne_c",
		"wm_a wm_b", "wm_b wm_c", "wm_c wm_d",
		"em_a em_b", "em_a em_c", "em_c em_d",
		# Place
		"p_nw p_n", "p_n p_ne", "p_ne p_e", "p_e p_se", "p_se p_s", "p_s p_sw", "p_sw p_w", "p_w p_nw",
		"p_n f_n", "p_e f_e", "p_s f_s", "p_w f_w",
		"f_n f_e", "f_e f_s", "f_s f_w", "f_w f_n",
		"pc_nw p_nw", "pc_n p_n", "pc_ne p_ne", "pc_se p_se", "pc_s p_s", "pc_sw p_sw",
		# Quai
		"q_a q_1", "q_1 q_2", "q_2 q_3", "q_3 q_4", "q_4 q_5", "q_5 q_e",
		# Passages piétons (=)
		"nw_c nm_b =", "nm_c ne_b =", "nw_c wm_b =", "nw_b wm_a =", "ne_c em_b =", "ne_b em_a =",
		"nm_b pc_nw =", "nm_door pc_n =", "nm_c pc_ne =",
		"wm_b pc_nw =", "em_a pc_ne =", "wm_c pc_sw =", "em_c pc_se =",
		"wm_c q_1 =", "pc_sw q_2 =", "pc_s q_3 =", "pc_se q_4 =", "em_c q_5 =", "wm_d q_a =", "em_d q_e =",
	],

	"npc_count": 10,
}
