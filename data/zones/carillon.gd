## LE VIEUX-CARILLON — premier quartier de Port-Mirabelle, sur sa butte au-dessus de la mer.
##
## Inspiré de la forme des vieux quartiers sur colline des villes portuaires du sud (rien n'est
## recopié) : une place ronde au sommet, des rues qui tournent autour, des montées et des escaliers
## qui dégringolent vers la corniche et le port, des maisons hautes et serrées.
##
## Format 2 (voir data/city.gd) : on écrit les carrefours et les rues ; les maisons ordinaires,
## réverbères et chemins des passants sont générés le long des rues (scripts/world/city_gen.gd).
## Repère : x vers l'est, y vers le sud, en mètres. Le quartier occupe x 0 → 80, y 0 → 112.
## On en sort au nord (Zone Biscuit, deux rues), à l'ouest (Plage des Guimauves, deux rues),
## à l'est vers le port (Grand-Rue, Corniche, rue de la Loge).
##
## Placement par rapport à une rue : {"on": rue, "at": 0 → 1 le long de la rue, "offset": mètres à
## gauche du sens de la rue (négatif : à droite)}.

const ZONE := {
	"id": "carillon",
	"name": "Vieux-Carillon",
	"area": {"x": 0, "y": 0, "w": 80, "h": 112},
	"city": "Port-Mirabelle",
	"width": 80,
	"height": 112,
	"style": "panier",
	# Arrêt de bus devant la supérette, au bord de la place.
	"spawn": {"x": 32.5, "y": 24.2, "facing": -90},

	# Relief : la butte (sommet plat où est la place), un épaulement vers le port, la mer au sud.
	"relief": {
		"hills": [
			{"x": 34, "y": 42, "top": 6.0, "flat": 8, "radius": 44},
			{"x": 60, "y": 40, "top": 3.2, "flat": 4, "radius": 24},
		],
		# La mer : plage à l'ouest (dans le prolongement de la Plage des Guimauves), rochers ensuite.
		# edges : genre de certains bords (numéro du bord → genre), les autres prennent « edge ».
		"water": [
			{"edge": "rock", "edges": {"0": "beach", "1": "beach"},
				"poly": [[-8, 74], [16, 74], [24, 77.5], [34, 81.5], [44, 86], [54, 88.5], [64, 91], [72, 95], [78, 100],
					[81, 106], [84, 111], [98, 113], [112, 113], [116, 110], [178, 110], [178, 130], [-8, 130]]},
		],
		# Raccords à plat avec les quartiers voisins (sol plat).
		"flats": [
			{"rect": [18, -2, 12, 5], "h": 0.0, "blend": 14},
			{"rect": [-2, 18, 5, 12], "h": 0.0, "blend": 14},
			{"rect": [-2, 50, 5, 12], "h": 0.0, "blend": 14},
		],
	},

	"street_nodes": {
		# Entrées du quartier
		"n_n1": [24, 0], "n_w1": [0, 24], "n_w2": [0, 56],
		# La place ronde du sommet (rue qui en fait le tour, rayon 13,5 autour de (34, 42))
		"c_nw": [24.45, 32.45], "c_ne": [43.55, 32.45], "c_e": [47.5, 42], "c_se": [43.55, 51.55],
		"c_s": [34, 55.5], "c_sw": [24.45, 51.55], "c_w": [20.5, 42],
		# Carrefours
		"j_nw": [14, 16], "x1": [46, 14], "j_e": [64, 42], "g_end": [64, 57],
		"k1": [26, 70], "k2": [58, 82],
	},

	# width : largeur de la chaussée (sans les trottoirs). kind : road (par défaut), alley (ruelle),
	# stairs (escalier). crossings : passages piétons au milieu (0 → 1 le long de la rue).
	"streets": [
		# Tour de la Place
		{"id": "ring_n", "a": "c_nw", "b": "c_ne", "via": [[30.51, 28.96], [37.49, 28.96]], "width": 6.0, "name": "Tour de la Place", "crossings": [0.5]},
		{"id": "ring_e1", "a": "c_ne", "b": "c_e", "via": [[47.04, 38.51]], "width": 6.0, "name": "Tour de la Place", "crossings": [0.5]},
		{"id": "ring_e2", "a": "c_e", "b": "c_se", "via": [[47.04, 45.49]], "width": 6.0, "name": "Tour de la Place"},
		{"id": "ring_s1", "a": "c_se", "b": "c_s", "via": [[37.49, 55.04]], "width": 6.0, "name": "Tour de la Place", "crossings": [0.5]},
		{"id": "ring_s2", "a": "c_s", "b": "c_sw", "via": [[28.83, 54.47]], "width": 6.0, "name": "Tour de la Place"},
		{"id": "ring_w1", "a": "c_sw", "b": "c_w", "via": [[21.53, 47.17]], "width": 6.0, "name": "Tour de la Place"},
		{"id": "ring_w2", "a": "c_w", "b": "c_nw", "via": [[21.53, 36.83]], "width": 6.0, "name": "Tour de la Place", "crossings": [0.5]},
		# Montées et rues du nord
		{"id": "accoules", "a": "j_nw", "b": "c_nw", "via": [[17, 24]], "width": 6.0, "name": "Montée des Accoules"},
		{"id": "petitpuits", "a": "n_w1", "b": "j_nw", "via": [[4.5, 23.6], [9, 19]], "width": 6.0, "name": "Rue du Petit-Puits"},
		{"id": "biscuitiers", "a": "n_n1", "b": "j_nw", "via": [[23.6, 4.5], [19.5, 9.5]], "width": 6.0, "name": "Rue des Biscuitiers"},
		{"id": "petitfour", "a": "n_n1", "b": "x1", "via": [[26.5, 3.6], [34, 4.8]], "width": 3.2, "kind": "alley", "name": "Rue du Petit-Four"},
		{"id": "oliviers", "a": "c_ne", "b": "x1", "via": [[46.5, 22]], "width": 3.0, "kind": "stairs", "name": "Montée des Oliviers"},
		{"id": "fontaine", "a": "x1", "b": "n_n2", "via": [[52, 6.5], [55.6, 3]], "width": 3.2, "kind": "alley", "name": "Rue Fontaine-Rose"},
		# Vers le port
		{"id": "caisserie", "a": "c_e", "b": "j_e", "via": [[56.5, 43]], "width": 6.0, "name": "Rue Caisserie"},
		{"id": "loge", "a": "j_e", "b": "b_1", "via": [[70, 28]], "width": 6.0, "name": "Rue de la Loge"},
		{"id": "grandrue", "a": "j_e", "b": "q_nw", "via": [[74, 41]], "width": 6.0, "name": "Grand-Rue"},
		# Le bout de rue fermé du garage clandestin (hors circulation)
		{"id": "impasse", "a": "j_e", "b": "g_end", "width": 6.0, "name": "Impasse de la Clé"},
		# Vers la plage et la corniche
		{"id": "corail", "a": "n_w2", "b": "c_sw", "via": [[5, 56.2], [12, 56.5]], "width": 6.0, "name": "Montée du Corail"},
		{"id": "pecheurs", "a": "c_s", "b": "k1", "via": [[30.5, 63.5]], "width": 3.0, "kind": "stairs", "name": "Escalier des Pêcheurs"},
		{"id": "mouettes", "a": "c_se", "b": "k2", "via": [[51, 63], [55, 73]], "width": 6.0, "name": "Rue des Mouettes"},
		{"id": "corniche1", "a": "n_w2", "b": "k1", "via": [[4.5, 57.2], [13, 64]], "width": 6.5, "name": "Corniche", "build": true},
		{"id": "corniche2", "a": "k1", "b": "k2", "via": [[42, 77.5]], "width": 6.5, "name": "Corniche", "crossings": [0.5]},
		{"id": "corniche3", "a": "k2", "b": "q_sw", "via": [[72, 88.2]], "width": 6.5, "name": "Corniche"},
		# Rues et ruelles qui coupent les grands pâtés de maisons (« rue@0.4 » : à 40 % de cette rue).
		{"id": "rempart", "a": "n_w1", "b": "n_w2", "via": [[1.4, 34], [-0.6, 45]], "width": 6.0, "name": "Rue du Rempart", "crossings": [0.5]},
		{"id": "treille", "a": "rempart@0.6", "b": "ring_w1@0.5", "via": [[8, 49.5], [15, 48.6]], "width": 3.2, "kind": "alley", "name": "Traverse de la Treille"},
		{"id": "treille2", "a": "rempart@0.3", "b": "accoules@0.45", "via": [[8, 32], [13, 27]], "width": 3.0, "kind": "alley", "name": "Traverse du Puits"},
		{"id": "sacristie", "a": "oliviers@0.45", "b": "loge@0.42", "via": [[52, 21.5], [58, 18.6], [64, 24.5]], "width": 3.2, "kind": "alley", "name": "Rue de la Sacristie"},
		{"id": "carmes", "a": "accoules@0.35", "b": "petitfour@0.55", "via": [[22, 14], [28, 9.5]], "width": 3.2, "kind": "alley", "name": "Rue des Carmes"},
		{"id": "moulins", "a": "x1", "b": "loge@0.88", "via": [[54, 14.5], [62, 13.6]], "width": 3.2, "kind": "alley", "name": "Rue des Moulins"},
		{"id": "sardiniers", "a": "pecheurs@0.6", "b": "mouettes@0.52", "via": [[42, 67.5]], "width": 3.2, "kind": "alley", "name": "Rue des Sardiniers"},
		{"id": "genets", "a": "corail@0.5", "b": "corniche1@0.62", "via": [[13.5, 60]], "width": 3.2, "kind": "alley", "name": "Traverse des Genêts"},
		{"id": "voiliers", "a": "mouettes@0.72", "b": "quai_o@0.34", "via": [[64, 74.5], [75, 75.6]], "width": 6.0, "name": "Rue des Voiliers", "crossings": [0.5]},
		{"id": "cordiers", "a": "caisserie@0.55", "b": "voiliers@0.18", "via": [[56, 50], [55.8, 60]], "width": 3.2, "kind": "alley", "name": "Rue des Cordiers"},
		{"id": "radoub", "a": "voiliers@0.5", "b": "corniche3@0.45", "via": [[70.4, 81]], "width": 3.2, "kind": "alley", "name": "Traverse du Radoub"},
	],

	# Sols particuliers (dessinés, et où l'on ne construit pas) : place, plage…
	"landuse": [
		{"kind": "plaza", "poly": [[44.2, 42], [43.42, 45.9], [41.21, 49.21], [37.9, 51.42], [34, 52.2], [30.1, 51.42], [26.79, 49.21], [24.58, 45.9],
			[23.8, 42], [24.58, 38.1], [26.79, 34.79], [30.1, 32.58], [34, 31.8], [37.9, 32.58], [41.21, 34.79], [43.42, 38.1]]},
		{"kind": "sand", "poly": [[0, 63], [9, 67.5], [17, 71.5], [24, 75.5], [22, 80], [0, 78]]},
	],

	# Maisons dessinées à la main (les autres sont générées). rot : maison tournée (centre cx, cy).
	"buildings": [
		# L'église du Carillon et son clocher, à l'est de la place.
		{"id": "eglise", "x": 55, "y": 22.5, "w": 8, "h": 12.5, "height": 9, "color": "#e3d6bf", "roof": "gable", "roof_color": "#9c6656", "door": "w"},
		{"id": "clocher", "x": 52.2, "y": 30.6, "w": 3.6, "h": 3.6, "height": 16, "color": "#e3d6bf", "roof": "spire", "roof_color": "#9c6656"},
		# L'atelier du garage clandestin, au bout de l'impasse (rideau de fer côté impasse).
		# Le Dispensaire du Port, sur le quai (on s'y réveille après un K.-O.).
		{"id": "dispensaire", "x": 71, "y": 50, "w": 6.5, "h": 14, "height": 8, "color": "#ece8df", "roof": "flat", "roof_color": "#a7a39b", "door": "e"},
		{"id": "atelier", "x": 58.5, "y": 62.5, "w": 11.5, "h": 8.5, "height": 6.5, "color": "#d8b48a", "roof": "gable", "roof_color": "#a8705e", "door": "n"},
	],

	# Bâtiments où l'on entre. door.at : position de la porte le long du mur (0 → 1).
	"interiors": [
		{
			"id": "nougat",
			"name": "Chez Nougat",
			"sign": "CHEZ NOUGAT",
			"x": 28.5, "y": 12.5, "w": 11, "h": 10.5,
			"height": 4.2,
			"color": "#ead9b8",
			"roof_color": "#4f6b57",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			"furniture": [
				{"kind": "shelf", "x": 31.5, "y": 14, "w": 1, "h": 4},
				{"kind": "shelf", "x": 34.5, "y": 14, "w": 1, "h": 4},
				{"kind": "fridge", "x": 37.6, "y": 13.1, "w": 1.5, "h": 5.5},
				{"kind": "counter", "x": 29.2, "y": 20, "w": 3, "h": 0.8},
			],
			"keeper": {"x": 30.4, "y": 19.2, "name": "Monsieur Nougat", "greeting": "Bienvenue chez Nougat !"},
			# Caisse que l'on peut braquer : ce qu'elle contient (au hasard entre les deux).
			"robbery": {"cash_min": 150, "cash_max": 300},
		},
		{
			"id": "poivre",
			"name": "Armurerie Poivre",
			"sign": "ARMURERIE",
			"x": 2.67, "y": 43.8, "w": 10, "h": 10,
			"height": 4.2,
			"color": "#cfc6b6",
			"roof_color": "#3f4652",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			# shop : ce que vend le marchand quand on lui parle (voir data/weapons.gd).
			"shop": "weapons",
			# Horaires d'ouverture (de, à) ; sans horaires, ouvert jour et nuit (Chez Nougat).
			"hours": [8, 20],
			# Pas de braquage ici : la marchande est mieux armée que toi.
			"no_robbery": "Pose ça avant que je me fâche.",
			"furniture": [
				{"kind": "rack", "x": 3.57, "y": 44.4, "w": 8.2, "h": 0.7},
				{"kind": "counter", "x": 4.97, "y": 49.0, "w": 5.4, "h": 0.8},
			],
			# facing : direction du regard en degrés (0 = vers l'est, vers la porte).
			"keeper": {"x": 7.67, "y": 48.0, "facing": 90, "name": "Madame Poivre", "greeting": "Entre, mais essuie tes pieds.",
				"look": {"skin": "#cf9a73", "shirt": "#6f6a8f", "pants": "#4f4866", "hair": "#d7d0e0", "hair_style": "bun", "scale": 1.05}},
		},
	],

	# Où l'on se réveille après avoir été mis K.-O. (le dispensaire est sur le Quai du Port).
	"hospital": {"x": 78.8, "y": 59, "facing": 0, "name": "Dispensaire du Port"},
	# Arrêté par la police : on se retrouve dans le hall du commissariat (Quais), armes confisquées.
	"police_station": {"x": 127, "y": 29, "facing": 90, "name": "Commissariat du Port"},
	# Garage clandestin : on y revend les voitures volées. x, y, w, h : l'aire où se garer
	# (le bout de l'impasse, hors circulation). Prix pour une voiture intacte, réduit selon les dégâts.
	# wait : secondes avant que l'atelier reprenne une voiture.
	"chop_shop": {
		"id": "garage", "name": "Garage Clé-de-Douze", "sign": "CLÉ-DE-DOUZE",
		"x": 59.5, "y": 54, "w": 9, "h": 7,
		"price": 320, "price_police": 700, "price_min": 40, "wait": 120,
		# Prix de certains modèles (voiture intacte).
		"price_styles": {"libellule": 90, "chevrette": 240, "rascasse": 380, "cabriolet": 600, "comtesse": 480, "cigale": 360, "k3": 520, "koa": 420, "baroud": 400, "granit": 820, "burrasca": 1400, "copine": 200, "valsette": 260, "fleche": 900, "foudre": 520, "eclair": 480, "maquis": 460, "tramontane": 400, "bus": 250},
		"door": {"x": 61.5, "w": 6},
		# contact : Gégé propose aussi des commandes (voir data/jobs.gd).
		"keeper": {"x": 69.4, "y": 61.4, "facing": 180, "name": "Gégé", "contact": "gege",
			"look": {"skin": "#a8704d", "shirt": "#8fb0c9", "pants": "#4f5d7a", "hair": "#2d2430", "hair_style": "beret", "scale": 1.08}},
	},
	# Petits boulots louches. contacts : ceux qui en proposent (un « ! » au-dessus de la tête).
	# drops : où livrer un paquet (name complète « Porte ce paquet … »).
	"jobs": {
		"contacts": [
			{"id": "basile", "on": "corniche3", "at": 0.35, "offset": -3.75, "facing": 0, "name": "Basile",
				"look": {"skin": "#e6bb98", "shirt": "#5a4d6e", "pants": "#2d2430", "hair": "#c98b4a", "hair_style": "short", "scale": 1.02}},
		],
		"drops": [
			{"name": "devant l'armurerie", "x": 15.6, "y": 45.4},
			{"name": "au pied de la fontaine", "x": 34, "y": 37.6},
			{"name": "en haut de la Montée des Oliviers", "on": "oliviers", "at": 0.85, "offset": 0},
			{"name": "devant Chez Nougat", "x": 34, "y": 24.3},
			{"name": "sur la corniche", "on": "corniche2", "at": 0.6, "offset": -5.6},
			{"name": "au bout de la Rue Fontaine-Rose", "on": "fontaine", "at": 0.75, "offset": 0},
		],
	},
	# Agents qui patrouillent à pied.
	"police": {"patrols": 3},

	# Décor. rot : orientation en degrés (0 = face au sud). size : rayon ou largeur selon le type.
	# Les réverbères des rues sont générés.
	"props": [
		# La place : fontaine, arbres, bancs tournés vers la fontaine, étals, massifs.
		{"type": "fountain", "x": 34, "y": 42, "size": 3},
		{"type": "tree", "x": 38.31, "y": 46.31}, {"type": "tree", "x": 29.69, "y": 46.31},
		{"type": "tree", "x": 29.69, "y": 37.69}, {"type": "tree", "x": 38.31, "y": 37.69},
		{"type": "bench", "x": 39.64, "y": 44.33, "rot": 112.5},
		{"type": "bench", "x": 28.36, "y": 39.67, "rot": 292.5},
		{"type": "bench", "x": 36.33, "y": 36.36, "rot": 22.5},
		{"type": "stall", "x": 31.67, "y": 47.64, "rot": 0, "color": "#b8574f"},
		{"type": "stall", "x": 36.33, "y": 47.64, "rot": 0, "color": "#4f8a7a"},
		{"type": "flowerbed", "x": 28.36, "y": 44.33, "color": "#c4566a"},
		{"type": "flowerbed", "x": 31.67, "y": 36.36, "color": "#e2c35a"},
		{"type": "flowerbed", "x": 39.64, "y": 39.67, "color": "#8e7aae"},
		# Le marché de la place (étals tournés vers les passants), le kiosque, la colonne d'affiches, les bacs.
		{"type": "stall", "x": 41.24, "y": 43.94, "rot": -75, "color": "#b8574f"},
		{"type": "stall", "x": 40.68, "y": 45.4, "rot": -63, "color": "#4f8a7a"},
		{"type": "stall", "x": 39.83, "y": 46.72, "rot": -51, "color": "#d6a84a"},
		{"type": "stall", "x": 38.72, "y": 47.83, "rot": -39, "color": "#4f6f96"},
		{"type": "stall", "x": 37.4, "y": 48.68, "rot": -27, "color": "#b8574f"},
		{"type": "stall", "x": 35.94, "y": 49.24, "rot": -15, "color": "#4f8a7a"},
		{"type": "stall", "x": 32.06, "y": 49.24, "rot": 15, "color": "#d6a84a"},
		{"type": "stall", "x": 30.6, "y": 48.68, "rot": 27, "color": "#4f6f96"},
		{"type": "stall", "x": 29.28, "y": 47.83, "rot": 39, "color": "#b8574f"},
		{"type": "stall", "x": 28.17, "y": 46.72, "rot": 51, "color": "#4f8a7a"},
		{"type": "stall", "x": 27.32, "y": 45.4, "rot": 63, "color": "#d6a84a"},
		{"type": "stall", "x": 26.76, "y": 43.94, "rot": 75, "color": "#4f6f96"},
		{"type": "newsstand", "x": 28.8, "y": 36.8, "rot": 135},
		{"type": "morris", "x": 39.23, "y": 36.77, "rot": 225},
		{"type": "tub", "x": 26.73, "y": 39.78, "rot": 107},
		{"type": "tub", "x": 27.29, "y": 38.43, "rot": 118},
		{"type": "tub", "x": 30.43, "y": 35.29, "rot": 152},
		{"type": "tub", "x": 31.78, "y": 34.73, "rot": 163},
		{"type": "tub", "x": 36.22, "y": 34.73, "rot": 197},
		{"type": "tub", "x": 37.57, "y": 35.29, "rot": 208},
		{"type": "tub", "x": 40.71, "y": 38.43, "rot": 242},
		{"type": "tub", "x": 41.27, "y": 39.78, "rot": 253},
		{"type": "lamp", "x": 39.62, "y": 43.2},
		{"type": "lamp", "x": 35.2, "y": 47.62},
		{"type": "lamp", "x": 32.8, "y": 47.62},
		{"type": "lamp", "x": 28.38, "y": 43.2},
		{"type": "lamp", "x": 28.38, "y": 40.8},
		{"type": "lamp", "x": 32.8, "y": 36.38},
		{"type": "lamp", "x": 35.2, "y": 36.38},
		{"type": "lamp", "x": 39.62, "y": 40.8},
		# La couronne de platanes et la terrasse sous les arbres, au nord de la place.
		{"type": "tree", "x": 43.13, "y": 44.62, "species": "tree_plane"},
		{"type": "tree", "x": 42.23, "y": 46.75, "species": "tree_plane"},
		{"type": "tree", "x": 38.75, "y": 50.23, "species": "tree_plane"},
		{"type": "tree", "x": 36.62, "y": 51.13, "species": "tree_plane"},
		{"type": "tree", "x": 31.38, "y": 51.13, "species": "tree_plane"},
		{"type": "tree", "x": 29.25, "y": 50.23, "species": "tree_plane"},
		{"type": "tree", "x": 25.77, "y": 46.75, "species": "tree_plane"},
		{"type": "tree", "x": 24.87, "y": 44.62, "species": "tree_plane"},
		{"type": "tree", "x": 24.87, "y": 39.38, "species": "tree_plane"},
		{"type": "tree", "x": 25.77, "y": 37.25, "species": "tree_plane"},
		{"type": "tree", "x": 29.25, "y": 33.77, "species": "tree_plane"},
		{"type": "tree", "x": 31.38, "y": 32.87, "species": "tree_plane"},
		{"type": "tree", "x": 36.62, "y": 32.87, "species": "tree_plane"},
		{"type": "tree", "x": 38.75, "y": 33.77, "species": "tree_plane"},
		{"type": "tree", "x": 42.23, "y": 37.25, "species": "tree_plane"},
		{"type": "tree", "x": 43.13, "y": 39.38, "species": "tree_plane"},
		{"type": "cafe_table", "x": 28.82, "y": 38.24, "rot": 126, "color": "#2f6a3a", "parasol": false},
		{"type": "cafe_table", "x": 29.24, "y": 37.72, "rot": 132, "color": "#2f6a3a", "parasol": true},
		{"type": "cafe_table", "x": 30.33, "y": 36.76, "rot": 145, "color": "#2f6a3a", "parasol": false},
		{"type": "cafe_table", "x": 30.9, "y": 36.4, "rot": 151, "color": "#2f6a3a", "parasol": true},
		{"type": "cafe_table", "x": 37.1, "y": 36.4, "rot": 209, "color": "#2f6a3a", "parasol": false},
		{"type": "cafe_table", "x": 37.67, "y": 36.76, "rot": 215, "color": "#2f6a3a", "parasol": true},
		{"type": "cafe_table", "x": 38.76, "y": 37.72, "rot": 228, "color": "#2f6a3a", "parasol": false},
		{"type": "cafe_table", "x": 39.18, "y": 38.24, "rot": 234, "color": "#2f6a3a", "parasol": true},
		# La plage au bout de la corniche, et la vue sur la mer.
		{"type": "palm", "on": "corniche1", "at": 0.35, "offset": -8.5},
		{"type": "palm", "on": "corniche1", "at": 0.75, "offset": -8.0},
		{"type": "parasol", "x": 7, "y": 70, "color": "#b8574f"},
		{"type": "towel", "x": 8.5, "y": 71.2, "rot": 20, "color": "#4f8a7a"},
		{"type": "parasol", "x": 14, "y": 74, "color": "#4f6f96"},
		{"type": "bench", "on": "corniche2", "at": 0.3, "offset": -6.4, "face": "away"},
		{"type": "bench", "on": "corniche2", "at": 0.75, "offset": -6.4, "face": "away"},
		{"type": "bench", "on": "corniche3", "at": 0.6, "offset": -6.4, "face": "away"},
		{"type": "planter", "on": "corniche2", "at": 0.45, "offset": -6.4, "color": "#c4566a"},
		# Un banc et des massifs en haut des escaliers.
		# Le parvis de l'église.
		{"type": "planter", "x": 53.6, "y": 25, "color": "#e2d39a"},
		{"type": "planter", "x": 53.6, "y": 29, "color": "#c4566a"},
	],

	# Véhicules garés : dans l'impasse du garage, hors de la circulation.
	"vehicles": [
		{"id": "bulle", "name": "la Bulle", "on": "impasse", "at": 0.35, "offset": -2.4, "color": "#c9a640"},
		{"id": "menthe", "name": "la voiture", "on": "impasse", "at": 0.35, "offset": 2.4, "reverse": true, "color": "#6f9a8a"},
		# Étape 41 : la dépanneuse de Gégé, clés sous le pare-soleil.
		{"id": "depanneuse", "name": "la dépanneuse", "on": "impasse", "at": 0.78, "offset": -2.4, "color": "#4f8a7a", "style": "depanneuse"},
	],

	# Circulation : des boucles de carrefours ; on roule à droite, dans les deux sens.
	# Vitesses en m/s (8 m/s ≈ 30 km/h).
	"traffic": {
		"loops": [
			{"nodes": ["c_nw", "c_ne", "c_e", "c_se", "c_s", "c_sw", "c_w"], "cars": 3},
			{"nodes": ["c_e", "j_e", "q_nw", "q_sw", "k2", "c_se"], "cars": 4},
		],
		"lane_offset": 1.7,
		"cruise": 8.0,
		"corner": 4.5,
		"colors": ["#e8e6e1", "#a9acb0", "#2b2d31", "#2f4060", "#9b2f2f", "#3f5a48", "#cbbd9f", "#6f8296"],
	},

	# Libre-service : vélos (Vélo'Mirabelle) et trottinettes (Zou !), au bord de la plage.
	"rentals": [
		{"id": "c_velo", "kind": "velo", "on": "corniche1", "at": 0.62, "offset": -7.6, "count": 4},
		{"id": "c_trott", "kind": "trottinette", "on": "corniche1", "at": 0.3, "offset": -7.4, "count": 3},
	],

	# Chemins des passants en plus de ceux des trottoirs (générés) : la place.
	# « a ~ » relie a au trottoir le plus proche ; « a b = » dessine un passage piéton.
	"walk_nodes": {
		"f_n": [34.0, 37.0], "f_e": [39.0, 42.0], "f_s": [34.0, 47.0], "f_w": [29.0, 42.0],
		"p_n": [34.0, 33.4], "p_ne": [40.08, 35.92], "p_e": [42.6, 42.0], "p_se": [40.08, 48.08],
		"p_s": [34.0, 50.6], "p_sw": [27.92, 48.08], "p_w": [25.4, 42.0], "p_nw": [27.92, 35.92],
		# La plage
		"bch_a": [6, 66.5], "bch_b": [15, 71.5],
	},
	"walk_links": [
		"p_n p_ne", "p_ne p_e", "p_e p_se", "p_se p_s", "p_s p_sw", "p_sw p_w", "p_w p_nw", "p_nw p_n",
		"p_n f_n", "p_e f_e", "p_s f_s", "p_w f_w",
		"f_n f_e", "f_e f_s", "f_s f_w", "f_w f_n",
		"p_n ~", "p_e ~", "p_s ~", "p_w ~", "p_ne ~", "p_se ~", "p_sw ~", "p_nw ~",
		"bch_a bch_b", "bch_a ~", "bch_b ~",
	],

	"npc_count": 30,
}
