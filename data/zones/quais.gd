## LES QUAIS — le Vieux-Port de Port-Mirabelle, à l'est du Vieux-Carillon.
##
## Un bassin en U ouvert sur la mer au sud, bordé de quais sur trois côtés ; un grand cours planté
## d'arbres qui descend jusqu'au fond du port (inspiré de la forme des vieux ports du sud, rien de
## recopié) ; le marché aux poissons sur le quai, le commissariat ; à l'est, les docks des
## Chapeaux-Melon (entrepôt, conteneurs) ; à l'entrée du port, le fort et le môle du phare.
##
## Format 2 (voir data/city.gd). Le quartier occupe x 80 → 170, y 0 → 112.

const ZONE := {
	"id": "quais",
	"name": "Les Quais",
	"area": {"x": 80, "y": 0, "w": 90, "h": 112},
	"style": "port",

	"relief": {
		# Le cours monte doucement depuis le port vers le nord.
		"hills": [
			{"x": 100, "y": 0, "top": 3.0, "flat": 8, "radius": 34, "scale": [1.6, 1.0]},
		],
		"water": [
			# Le bassin du port, ouvert au sud entre le fort et le môle.
			{"edge": "quay", "poly": [[92, 52], [94, 48], [98, 46], [124, 46], [128, 48], [130, 52], [130, 98], [112, 98],
				[112, 114], [98, 114], [98, 98], [92, 98]]},
			# La mer devant les docks (elle déborde sur la passe : sans cela, une bande de terre les séparait).
			{"edge": "quay", "poly": [[104, 104], [178, 104], [178, 130], [104, 130]]},
		],
		"flats": [
			{"rect": [50, -2, 12, 5], "h": 0.0, "blend": 14},
		],
	},

	"street_nodes": {
		"n_n2": [56, 0], "b_1": [72, 12], "b_2": [112, 14],
		"q_n": [112, 38], "q_nw": [84, 38], "q_ne": [138, 38], "q_e": [138, 52], "q_se": [138, 96], "q_sw": [84, 94],
		"d_ne": [160, 14], "d_e": [160, 52], "d_se": [160, 96],
	},

	"streets": [
		# Le Cours des Dragées : de la Zone Biscuit jusqu'au fond du port, planté d'arbres.
		{"id": "bd1", "a": "n_n2", "b": "b_1", "via": [[56.6, 5], [62.5, 9.5]], "width": 10, "trees": true, "style": "cours", "name": "Cours des Dragées"},
		{"id": "bd2", "a": "b_1", "b": "b_2", "via": [[92, 13.5]], "width": 10, "trees": true, "style": "cours", "name": "Cours des Dragées", "crossings": [0.5]},
		{"id": "bd3", "a": "b_2", "b": "q_n", "width": 10, "trees": true, "style": "cours", "name": "Cours des Dragées", "crossings": [0.5]},
		# Les quais autour du bassin
		{"id": "quai_n1", "a": "q_nw", "b": "q_n", "width": 6.5, "name": "Quai de la Criée"},
		{"id": "quai_n2", "a": "q_n", "b": "q_ne", "width": 6.5, "name": "Quai de la Criée"},
		{"id": "quai_o", "a": "q_sw", "b": "q_nw", "width": 6.5, "name": "Quai du Port", "crossings": [0.3, 0.7]},
		{"id": "quai_e1", "a": "q_ne", "b": "q_e", "width": 6.5, "name": "Quai des Melons"},
		{"id": "quai_e2", "a": "q_e", "b": "q_se", "width": 6.5, "name": "Quai des Melons", "crossings": [0.5]},
		{"id": "levant", "a": "q_se", "b": "d_se", "width": 6.5, "name": "Quai du Levant"},
		# Les docks
		{"id": "entrepot", "a": "b_2", "b": "d_ne", "via": [[136, 11]], "width": 6.5, "name": "Rue de l'Entrepôt"},
		{"id": "docks1", "a": "d_ne", "b": "d_e", "width": 6.5, "name": "Rue des Docks"},
		{"id": "docks2", "a": "d_e", "b": "d_se", "width": 6.5, "name": "Rue des Docks"},
		{"id": "tonneliers", "a": "q_e", "b": "d_e", "width": 6.5, "name": "Rue des Tonneliers"},
		# Rues et ruelles qui coupent les grands pâtés de maisons.
		{"id": "filets", "a": "bd2@0.4", "b": "quai_n1@0.2", "via": [[88.6, 26]], "width": 6.0, "name": "Rue des Filets", "crossings": [0.5]},
		{"id": "saumur", "a": "loge@0.5", "b": "filets@0.46", "via": [[78, 27.4]], "width": 3.2, "kind": "alley", "name": "Rue de la Saumure"},
		{"id": "ecaille", "a": "filets@0.46", "b": "bd3@0.38", "via": [[100, 22.4]], "width": 3.2, "kind": "alley", "name": "Rue de l'Écaille"},
		{"id": "chais", "a": "entrepot@0.45", "b": "q_ne", "via": [[135.6, 24]], "width": 6.0, "name": "Rue des Chais", "crossings": [0.5]},
		{"id": "barriques", "a": "bd3@0.38", "b": "chais@0.42", "via": [[124, 24.4]], "width": 3.2, "kind": "alley", "name": "Traverse des Barriques"},
	],

	"landuse": [
		# Le parc à conteneurs.
		{"kind": "yard", "poly": [[144.5, 58.5], [153.5, 58.5], [153.5, 89.5], [144.5, 89.5]]},
		# Le môle du phare.
		{"kind": "quay", "poly": [[112, 98], [130, 98], [130, 104], [112, 104]]},
		# Le fort, à l'entrée du port.
		{"kind": "quay", "poly": [[84, 97.5], [98, 97.5], [98, 111], [84, 110]]},
	],

	"buildings": [
		# L'entrepôt des Chapeaux-Melon, sur les docks.
		{"id": "melon", "x": 144.5, "y": 20.5, "w": 9, "h": 25, "height": 9, "color": "#b8a58c", "roof": "gable", "roof_color": "#5d5a58", "door": "w"},
		# Le fort de la Pastille et sa tour.
		{"id": "fort", "x": 85.5, "y": 99.5, "w": 11, "h": 9.5, "height": 5.5, "color": "#e8d9c4", "roof": "flat", "roof_color": "#cdb89c"},
		{"id": "fort_tour", "x": 91, "y": 101, "w": 4.5, "h": 4.5, "height": 10, "color": "#e8d9c4", "roof": "flat", "roof_color": "#cdb89c"},
	],

	"interiors": [
		# Le commissariat du Port (au fond du port) : accueil, guichet de la consigne, bureaux, deux
		# cellules. On y ressort après une arrestation ; entrer en étant recherché, c'est se rendre.
		# Les meubles sont en mètres réels, à partir du coin (x, y) du bâtiment.
		{
			"id": "commissariat",
			"name": "Commissariat du Port",
			"sign": "POLICE",
			"x": 120, "y": 19, "w": 16, "h": 12,
			"height": 4.6,
			"color": "#e6e3dc",
			"roof_color": "#2f4a7a",
			"awning": false,
			"door": {"side": "s", "at": 0.3, "width": 1.8},
			"no_robbery": "Ici ? Vraiment ? Range ça.",
			"furniture": [
				{"kind": "desk", "x": 121.5, "y": 26.4, "w": 5, "h": 0.9},
				{"kind": "desk", "x": 121, "y": 19.6, "w": 2.2, "h": 0.9},
				{"kind": "desk", "x": 124.4, "y": 19.6, "w": 2.2, "h": 0.9},
				{"kind": "bars", "x": 129.8, "y": 19.3, "w": 0.2, "h": 7.9},
				{"kind": "bars", "x": 130, "y": 23, "w": 5.7, "h": 0.2},
				{"kind": "bars", "x": 130, "y": 27, "w": 5.7, "h": 0.2},
				{"kind": "cot", "x": 134.6, "y": 19.8, "w": 0.8, "h": 2.6},
				{"kind": "cot", "x": 134.6, "y": 23.8, "w": 0.8, "h": 2.6},
			],
			"keeper": {"x": 124, "y": 25.4, "facing": 90, "name": "Brigadière Mistral", "greeting": "Commissariat, j'écoute.",
				"look": {"skin": "#cf9a73", "shirt": "#2f3a52", "pants": "#263248", "hair": "#241e1c", "hair_style": "cap", "scale": 1.0}},
			# Le guichet de la consigne : on y rachète ses armes confisquées.
			"shop": "impound",
			# Après une arrestation, on se retrouve ici, dans le hall, devant les cellules.
			"wake": {"x": 127, "y": 28.6, "facing": 90},
		},
		# Maison Bobine, magasin de vêtements sur le Cours des Dragées.
		{
			"id": "bobine",
			"name": "Maison Bobine",
			"sign": "MAISON BOBINE",
			"x": 95, "y": -2, "w": 12, "h": 8,
			"height": 4.2,
			"color": "#efe4d2",
			"roof_color": "#7a3f5a",
			"door": {"side": "s", "at": 0.5, "width": 1.8},
			"hours": [9, 20],
			"furniture": [
				{"kind": "clothes", "x": 95.6, "y": -1.4, "w": 4, "h": 0.7},
				{"kind": "clothes", "x": 102.4, "y": -1.4, "w": 4, "h": 0.7},
				{"kind": "clothes", "x": 95.5, "y": 1, "w": 0.7, "h": 3},
				{"kind": "fitting", "x": 104.9, "y": 0.4, "w": 1.5, "h": 3.4},
				{"kind": "counter", "x": 99.3, "y": 1.8, "w": 3, "h": 0.8},
			],
			"keeper": {"x": 100.8, "y": 1.0, "facing": 90, "name": "Madame Bobine", "greeting": "Bonjour ! On cherche un nouveau style ?",
				"look": {"skin": "#e6bb98", "shirt": "#7a3f5a", "pants": "#2e3038", "hair": "#a5532e", "hair_style": "long", "scale": 1.0, "glasses": true}},
			"shop": "clothes",
			"robbery": {"cash_min": 120, "cash_max": 260},
		},
		# Salon Bigoudi, le coiffeur, à côté de la Maison Bobine (étape 23) : coupe, couleur et barbe (data/salon.gd).
		{
			"id": "salon",
			"name": "Salon Bigoudi",
			"sign": "SALON BIGOUDI",
			"x": 102, "y": -2, "w": 9, "h": 8,
			"height": 4.2,
			"color": "#e9dfe6",
			"roof_color": "#5f4a86",
			"door": {"side": "s", "at": 0.6, "width": 1.6},
			"hours": [9, 19],
			"furniture": [
				{"kind": "barber_station", "x": 103.0, "y": -1.65, "w": 1.5, "h": 0.4, "face": [0, 1]},
				{"kind": "barber_station", "x": 105.3, "y": -1.65, "w": 1.5, "h": 0.4, "face": [0, 1]},
				{"kind": "barber_station", "x": 107.6, "y": -1.65, "w": 1.5, "h": 0.4, "face": [0, 1]},
				{"kind": "barber_chair", "x": 103.3, "y": -0.5, "w": 0.9, "h": 1.0, "face": [0, -1]},
				{"kind": "barber_chair", "x": 105.6, "y": -0.5, "w": 0.9, "h": 1.0, "face": [0, -1]},
				{"kind": "barber_chair", "x": 107.9, "y": -0.5, "w": 0.9, "h": 1.0, "face": [0, -1]},
				{"kind": "hair_basin", "x": 109.7, "y": 0.6, "w": 0.9, "h": 1.5, "face": [-1, 0]},
				{"kind": "sofa", "x": 109.75, "y": 3.2, "w": 0.9, "h": 2.0, "face": [-1, 0]},
				{"kind": "counter", "x": 102.8, "y": 3.0, "w": 2, "h": 0.8},
			],
			"keeper": {"x": 104.0, "y": 2.2, "facing": 90, "name": "Monsieur Bigoudi", "greeting": "Assieds-toi, on va arranger ça."},
			"shop": "salon",
			"robbery": {"cash_min": 90, "cash_max": 190},
		},
		{
			"id": "sardine",
			"name": "Poissonnerie La Sardine Dorée",
			"sign": "LA SARDINE",
			"x": 91, "y": 23, "w": 11, "h": 8.5,
			"height": 4.2,
			"color": "#e4ddd0",
			"roof_color": "#2f5a70",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			# Le poisson se vend le matin et l'après-midi.
			"hours": [6, 19],
			"furniture": [
				{"kind": "fridge", "x": 91.7, "y": 23.7, "w": 1.5, "h": 6},
				{"kind": "counter", "x": 94.5, "y": 26.6, "w": 5, "h": 0.8},
				{"kind": "shelf", "x": 100.4, "y": 24, "w": 1, "h": 4.5},
			],
			"keeper": {"x": 97, "y": 25.8, "facing": 90, "name": "Madame Merlu", "greeting": "Du frais, du très frais !",
				"look": {"skin": "#f1d3bb", "shirt": "#4f8a7a", "pants": "#4f8a8b", "hair": "#d7d0e0", "hair_style": "bun", "scale": 1.0}},
			"robbery": {"cash_min": 200, "cash_max": 350},
		},
	],

	# Le gang du quartier : ses membres ne quittent pas leur territoire et se défendent entre eux.
	"gangs": [
		{"id": "melon", "name": "Chapeau-Melon", "count": 4, "area": {"x": 132, "y": 0, "w": 38, "h": 112},
			"look": {"shirt": "#4a4060", "pants": "#2d2430", "hair": "#2d2430", "hair_style": "bowler", "scale": 1.05, "outfit": "suit", "tie": "#b98aa0"},
			"talk": ["Ici, c'est chez les Chapeaux-Melon.", "On t'a à l'œil, l'ami.", "Circule. Ce quai est à nous.", "Gaston cherche des gens sérieux. T'en es ?"],
			"defend": ["Touche pas aux Melons !", "Tu vas le regretter !", "Les gars, on s'en occupe !"]},
	],

	# Étape 17 : le receleur, caché derrière les conteneurs des docks. Il rachète le butin des casses
	# (60 % de sa valeur), la nuit seulement, et vend les outils (pied-de-biche, perceuse, grand sac).
	"fences": [
		{"id": "fouine", "x": 146.5, "y": 71.0, "facing": 180, "name": "La Fouine", "hours": [21, 5],
			"look": {"skin": "#d8b08c", "shirt": "#4f5a3e", "pants": "#2e3038", "hair": "#3a3030", "hair_style": "beanie",
				"scale": 0.95, "outfit": "coat", "coat": "#5a4e44"}},
	],

	"jobs": {
		"contacts": [
			{"id": "gaston", "x": 143.2, "y": 33, "facing": 180, "name": "Gaston",
				"look": {"skin": "#cf9a73", "shirt": "#4a4060", "pants": "#2d2430", "hair": "#2d2430", "hair_style": "bowler", "scale": 1.12}},
		],
		"drops": [
			{"name": "devant l'entrepôt des Chapeaux-Melon", "x": 143.2, "y": 24},
			{"name": "au bout du môle, sous le phare", "x": 122, "y": 101},
			{"name": "au pied du fort", "x": 89.6, "y": 96.6},
			{"name": "derrière les conteneurs", "x": 149, "y": 76},
			{"name": "devant la poissonnerie", "x": 96.5, "y": 33.2},
		],
	},

	"props": [
		# Le marché aux poissons, sur le quai au fond du port.
		{"type": "stall", "x": 100, "y": 44.9, "rot": 0, "color": "#6f8fb0"},
		{"type": "stall", "x": 104, "y": 44.9, "rot": 0, "color": "#4f8a7a"},
		{"type": "stall", "x": 119, "y": 44.9, "rot": 0, "color": "#d6a84a"},
		{"type": "stall", "x": 123, "y": 44.9, "rot": 0, "color": "#b8574f"},
		{"type": "crates", "x": 108.6, "y": 45, "color": "#9c7a5a"},
		# Bateaux amarrés dans le bassin.
		{"type": "boat", "x": 95.2, "y": 58, "rot": 90, "color": "#b8574f"},
		{"type": "boat", "x": 95.2, "y": 66, "rot": 90, "color": "#6f8fb0"},
		{"type": "boat", "x": 95.2, "y": 74, "rot": 90, "color": "#d6a84a"},
		{"type": "boat", "x": 95.2, "y": 86, "rot": 90, "color": "#7f9a5a"},
		{"type": "boat", "x": 126.8, "y": 60, "rot": 270, "color": "#4f6f96"},
		{"type": "boat", "x": 126.8, "y": 70, "rot": 270, "color": "#b8574f"},
		{"type": "boat", "x": 126.8, "y": 84, "rot": 270, "color": "#4f8a7a"},
		{"type": "boat", "x": 110, "y": 49.2, "rot": 0, "color": "#e2d39a"},
		{"type": "boat", "x": 117, "y": 49.2, "rot": 0, "color": "#c4566a"},
		{"type": "boat", "x": 111, "y": 74, "rot": 30, "color": "#6f8fb0", "size": 1.4},
		# Bittes d'amarrage
		{"type": "bollard", "x": 91.4, "y": 58}, {"type": "bollard", "x": 91.4, "y": 70}, {"type": "bollard", "x": 91.4, "y": 82},
		{"type": "bollard", "x": 130.6, "y": 64}, {"type": "bollard", "x": 130.6, "y": 78},
		{"type": "bollard", "x": 146, "y": 103.4}, {"type": "bollard", "x": 156, "y": 103.4},
		# Bancs face à l'eau
		{"type": "bench", "on": "quai_o", "at": 0.45, "offset": -6.9, "face": "away"},
		{"type": "bench", "on": "quai_o", "at": 0.85, "offset": -6.9, "face": "away"},
		{"type": "bench", "on": "quai_e2", "at": 0.7, "offset": -6.9, "face": "away"},
		# Le parc à conteneurs
		{"type": "container", "x": 146.5, "y": 67, "rot": 90, "color": "#b8574f"},
		{"type": "container", "x": 151.5, "y": 67, "rot": 90, "color": "#6f8fb0"},
		{"type": "container", "x": 146.5, "y": 75, "rot": 90, "color": "#7f9a5a"},
		{"type": "container", "x": 151.5, "y": 77, "rot": 90, "color": "#d6a84a"},
		{"type": "container", "x": 146.5, "y": 84, "rot": 90, "color": "#4f6f96"},
		{"type": "crates", "x": 151.6, "y": 85.6, "color": "#b88462"},
		{"type": "crates", "x": 158.2, "y": 103, "color": "#9c7a5a"},
		# Le phare au bout du môle
		{"type": "lighthouse", "x": 127.6, "y": 101},
	],

	# Garée dans le parc à conteneurs.
	"vehicles": [
		{"id": "camionnette", "name": "la camionnette", "x": 149, "y": 61, "heading": 0, "color": "#c9d3e6", "style": "camionnette"},
	],

	# Circulation : boucles du port et des docks (plus d'utilitaires).
	"traffic": {"loops": [
		{"nodes": ["j_e", "b_1", "b_2", "q_n", "q_nw"], "cars": 4},
		# Le grand tour des docks (beaucoup d'utilitaires).
		{"nodes": ["b_2", "d_ne", "d_e", "d_se", "q_se", "q_e", "q_ne", "q_n"], "cars": 6,
			"mix": {"thalie": 3, "b802": 2, "koa": 2, "baroud": 3, "valsette": 2, "k3": 1, "libellule": 2, "chevrette": 1, "maquis": 2, "tramontane": 1, "mesange": 1, "citadine": 1, "garrigue": 2, "cigale": 1, "berline": 1, "taxi": 1, "camionnette": 3, "pickup": 3}},
	]},

	"rentals": [
		{"id": "k_velo", "kind": "velo", "on": "quai_o", "at": 0.6, "offset": -6.9, "count": 4},
		{"id": "k_trott", "kind": "trottinette", "on": "quai_e2", "at": 0.35, "offset": -6.9, "count": 3},
	],

	# Le môle (les trottoirs sont générés).
	"walk_nodes": {
		"mole_a": [133, 100.5], "mole_b": [124, 101], "mole_c": [115, 101],
	},
	"walk_links": [
		"mole_a mole_b", "mole_b mole_c", "mole_a ~",
	],

	"npc_count": 24,
}
