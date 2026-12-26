## LES HAUTS-PRALINES — le quartier riche, sur la plus haute colline de Port-Mirabelle, au nord-ouest.
##
## Inspiré des collines bourgeoises qui dominent les villes du sud (rien de recopié) : la mairie
## tout en haut, sur une esplanade ronde d'où l'on voit la mer ; le boulevard du Corso et ses
## boutiques chics (la Bijouterie Perle-de-Sucre) ; des villas blanches dans leurs jardins ; le parc
## des Pralines ; des vigiles privés qui surveillent tout le monde.
##
## Format 2 (voir data/city.gd). Le quartier occupe x -80 → 0, y -80 → 0.
## On y monte depuis la Plage (le Chemin du Belvédère, carrefour bv) et depuis la Zone Biscuit
## (le haut de la Montée des Barres, carrefour n_w).

const ZONE := {
	"id": "pralines",
	"name": "Hauts-Pralines",
	"area": {"x": -80, "y": -80, "w": 80, "h": 80},
	"style": "pralines",

	"relief": {
		"hills": [
			# La colline de la mairie : le point le plus haut de la ville.
			{"x": -42, "y": -42, "top": 8.5, "flat": 12, "radius": 54},
		],
		"flats": [
			# L'esplanade de la mairie.
			{"poly": [[-49.5, -49.5], [-34.5, -49.5], [-34.5, -34.5], [-49.5, -34.5]], "blend": 5},
			# Le parc des Pralines.
			{"poly": [[-77, -15], [-66, -15], [-66, -4], [-77, -4]], "blend": 4},
		],
	},

	"street_nodes": {
		"h_s": [-38, -13], "h_sw": [-63, -21],
		# L'esplanade : une rue en rond autour de la mairie (rayon 12 autour de (-42, -42)).
		"r_s": [-42, -30], "r_e": [-30, -42], "r_n": [-42, -54], "r_w": [-54, -42],
		"h_nw": [-64, -64], "h_ne": [-16, -64],
	},

	"streets": [
		# Depuis la Plage
		{"id": "pr_montee", "a": "bv", "b": "h_s", "via": [[-40.6, -3]], "width": 6.0, "name": "Montée des Pralines"},
		# Le boulevard du Corso, ses boutiques
		{"id": "corso_w", "a": "h_s", "b": "h_sw", "via": [[-51, -14.5]], "width": 7.0, "name": "Boulevard du Corso", "crossings": [0.5], "trees": true},
		{"id": "corso_e", "a": "h_s", "b": "r_e", "via": [[-26, -14.2], [-14, -18.5], [-10, -28], [-18, -39]], "width": 7.0, "name": "Boulevard du Corso", "crossings": [0.25], "trees": true},
		# L'allée qui monte à la mairie
		{"id": "allee", "a": "h_s", "b": "r_s", "via": [[-40.5, -21.5]], "width": 6.0, "name": "Allée de la Mairie"},
		# Le tour de l'esplanade
		{"id": "esp_se", "a": "r_s", "b": "r_e", "via": [[-33.51, -33.51]], "width": 6.0, "name": "Cours de l'Esplanade"},
		{"id": "esp_ne", "a": "r_e", "b": "r_n", "via": [[-33.51, -50.49]], "width": 6.0, "name": "Cours de l'Esplanade", "crossings": [0.5]},
		{"id": "esp_nw", "a": "r_n", "b": "r_w", "via": [[-50.49, -50.49]], "width": 6.0, "name": "Cours de l'Esplanade"},
		{"id": "esp_sw", "a": "r_w", "b": "r_s", "via": [[-50.49, -33.51]], "width": 6.0, "name": "Cours de l'Esplanade", "crossings": [0.5]},
		# Les rues des villas
		{"id": "magnolias", "a": "h_sw", "b": "r_w", "via": [[-61, -33]], "width": 6.0, "name": "Rue des Magnolias"},
		{"id": "vigie", "a": "h_sw", "b": "h_nw", "via": [[-73, -42]], "width": 6.0, "name": "Chemin de la Vigie"},
		{"id": "cedres_w", "a": "r_n", "b": "h_nw", "via": [[-53, -62]], "width": 6.0, "name": "Allée des Cèdres"},
		{"id": "cedres_e", "a": "r_n", "b": "h_ne", "via": [[-29, -62]], "width": 6.0, "name": "Allée des Cèdres"},
		# Vers la Zone Biscuit : l'avenue redescend sur le haut de la Montée des Barres.
		{"id": "pr_avenue", "a": "h_ne", "b": "n_w", "via": [[-4, -66]], "width": 6.0, "name": "Avenue des Pralines"},
		# Les hauteurs entre les Pralines, le Vieux-Carillon et la Zone Biscuit : rues de villas.
		{"id": "lauriers", "a": "corso_e@0.6", "b": "w1", "via": [[-3, -29]], "width": 6.0, "style": "villa", "name": "Rue des Lauriers"},
		{"id": "lavandieres", "a": "lauriers@0.5", "b": "petitpuits@0.35", "via": [[-1.6, -16], [-3.4, -2], [2.6, 12]], "width": 6.0, "style": "villa", "name": "Montée des Lavandières"},
		{"id": "restanques", "a": "belvedere@0.72", "b": "lavandieres@0.5", "via": [[-24, 1.5], [-13, -4.5]], "width": 6.0, "style": "villa", "name": "Chemin des Restanques"},
		{"id": "glycines", "a": "corso_e@0.88", "b": "h_ne", "via": [[-15.4, -52]], "width": 6.0, "style": "villa", "name": "Rue des Glycines"},
		{"id": "mimosas", "a": "glycines@0.45", "b": "w1", "via": [[-8, -45], [1.5, -39.5]], "width": 6.0, "style": "villa", "name": "Rue des Mimosas"},
		{"id": "jasmin", "a": "allee@0.5", "b": "corso_e@0.55", "via": [[-31, -26.4], [-21, -26.6]], "width": 6.0, "name": "Rue du Jasmin"},
		{"id": "parc", "a": "h_sw", "b": "belvedere2@0.6", "via": [[-61.6, -9], [-60, 3]], "width": 6.0, "style": "villa", "name": "Chemin du Parc"},
	],

	"landuse": [
		# L'esplanade de la mairie.
		{"kind": "plaza", "poly": [[-34.8, -42], [-35.35, -44.76], [-36.91, -47.09], [-39.24, -48.65], [-42, -49.2], [-44.76, -48.65],
			[-47.09, -47.09], [-48.65, -44.76], [-49.2, -42], [-48.65, -39.24], [-47.09, -36.91], [-44.76, -35.35], [-42, -34.8],
			[-39.24, -35.35], [-36.91, -36.91], [-35.35, -39.24]]},
		# Le parc des Pralines.
		{"kind": "grass", "poly": [[-77.5, -15.5], [-66, -15.5], [-66, -3.5], [-77.5, -3.5]]},
	],

	"buildings": [
		# La mairie et sa tour de l'horloge.
		# Le bâtiment de la mairie est un intérieur visitable (étape 20.8, plus bas dans « interiors »).
		{"id": "mairie_tour", "x": -43.7, "y": -49.1, "w": 3.4, "h": 3.4, "height": 17, "color": "#e8dfcc", "roof": "spire", "roof_color": "#55595f"},
	],

	"interiors": [
		# Étape 20.8 : la mairie, ouverte au public (8 h–18 h). Hall avec l'accueil, la maquette du projet
		# « Mirabelle Nouvelle » sur sa table, des bancs ; le bureau du maire au fond (le maire n'est jamais là).
		{
			"id": "mairie",
			"on_square": true,
			"name": "Mairie de Port-Mirabelle",
			"sign": "MAIRIE",
			"x": -51, "y": -50.5, "w": 18, "h": 12,
			"height": 6.5,
			"color": "#e8dfcc",
			"roof_color": "#5e636b",
			"awning": false,
			"door": {"side": "s", "at": 0.5, "width": 1.8},
			"hours": [8, 18],
			"no_robbery": "Une arme, dans la maison du peuple ? Sortez d'ici !",
			"furniture": [
				{"kind": "rug", "x": -45, "y": -44.5, "w": 6, "h": 4},
				{"kind": "counter", "x": -43.5, "y": -44.0, "w": 3, "h": 0.8},
				{"kind": "table", "x": -48.5, "y": -47.5, "w": 3, "h": 2},
				{"kind": "bench", "x": -49, "y": -42, "w": 3, "h": 0.6},
				{"kind": "bench", "x": -38, "y": -42, "w": 3, "h": 0.6},
				{"kind": "wall", "x": -38.5, "y": -50.4, "w": 0.2, "h": 5},
				{"kind": "desk", "x": -37, "y": -49, "w": 3, "h": 0.9},
				{"kind": "sofa", "x": -35.6, "y": -46.6, "w": 2.4, "h": 0.9},
				{"kind": "plant", "x": -50.4, "y": -49.9, "w": 0.8, "h": 0.8},
				{"kind": "plant", "x": -50.4, "y": -39.9, "w": 0.8, "h": 0.8},
				{"kind": "plant", "x": -33.8, "y": -39.9, "w": 0.8, "h": 0.8},
			],
			"keeper": {"x": -42, "y": -44.8, "facing": 90, "name": "Madame Nougatine", "greeting": "Mairie, bonjour. Monsieur le maire est en réunion. Pour Mirabelle Nouvelle, la maquette est là.",
				"look": {"skin": "#f1c6a5", "shirt": "#8a9aa8", "pants": "#2e3038", "hair": "#b8b4b0", "hair_style": "bun", "scale": 0.95, "outfit": "coat", "coat": "#55624a", "glasses": true}},
		},
		{
			"id": "perle",
			"name": "Bijouterie Perle-de-Sucre",
			"sign": "PERLE-DE-SUCRE",
			"x": -30, "y": -28.5, "w": 8.5, "h": 7.5,
			"height": 4.2,
			"color": "#ebe5da",
			"roof_color": "#2f3b55",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			"hours": [9, 19],
			"furniture": [
				{"kind": "counter", "x": -27.6, "y": -26.3, "w": 3.7, "h": 0.7},
				{"kind": "shelf", "x": -28.8, "y": -28.0, "w": 6, "h": 0.7},
				# Étape 17 : les vitrines se cassent (bijoux dans le sac).
				{"kind": "showcase", "x": -29.6, "y": -25.2, "w": 0.7, "h": 1.2},
				{"kind": "showcase", "x": -29.6, "y": -23.7, "w": 0.7, "h": 1.2},
				{"kind": "showcase", "x": -22.6, "y": -25.2, "w": 0.7, "h": 1.2},
				{"kind": "showcase", "x": -22.6, "y": -23.7, "w": 0.7, "h": 1.2},
				{"kind": "showcase", "x": -27.3, "y": -24.4, "w": 1.3, "h": 0.7},
				{"kind": "showcase", "x": -25.5, "y": -24.4, "w": 1.3, "h": 0.7},
				{"kind": "gate", "x": -26.55, "y": -21.3, "w": 1.6, "h": 0.3},
			],
			"keeper": {"x": -25.75, "y": -26.8, "facing": 90, "name": "Monsieur Fondant", "greeting": "Bienvenue. Vous cherchez un cadeau ?",
				"look": {"skin": "#e6bb98", "shirt": "#3d3550", "pants": "#2d2430", "hair": "#d7d0e0", "hair_style": "short", "scale": 1.0, "outfit": "suit", "glasses": true}},
			# Le gros coup : la caisse est pleine, mais l'alarme sonne vite et la police vient en force.
			# alarm : secondes avant l'alarme ; time : secondes pour tout vider ; crime : voir data/rules.gd ;
			# guards : le gang qui accourt quand l'alarme sonne.
			"robbery": {"cash_min": 400, "cash_max": 700, "alarm": 2.0, "time": 10.0, "crime": "robbery_big", "guards": "vigiles"},
			# Étape 17 : casse des vitrines (voir data/banks.gd et scripts/entities/heists.gd). Positions en
			# mètres depuis le coin de la boutique.
			"heist": {"kind": "jewelry", "crime": "jewelry_heist", "jewels": [250, 450], "gang": "vigiles",
				"guards": [], "patrol": [], "cameras": [[0.6, 0.6, 6.0, 6.0]], "fuse": [6.6, 7.95]},
		},
	],

	# Les vigiles privés : ils gardent le quartier comme un gang et accourent quand la bijouterie sonne.
	"gangs": [
		{"id": "vigiles", "name": "Vigile", "count": 4, "area": {"x": -80, "y": -80, "w": 80, "h": 80},
			"look": {"shirt": "#3d4a66", "pants": "#2d3348", "hair": "#2d2430", "hair_style": "cap", "outfit": "suit", "tie": "#6f86c9", "glasses": true, "scale": 1.1},
			"talk": ["Vous habitez le quartier ? Non ? Alors circulez.", "Ici, tout est privé. Même le trottoir.", "Monsieur le maire aime le calme.", "On vous a à l'œil."],
			"defend": ["Intrusion ! Tout le monde sur lui !", "On ne touche pas à un collègue !", "Vous allez le regretter."]},
	],

	"jobs": {
		"drops": [
			{"name": "sur les marches de la mairie", "x": -42, "y": -37.6},
			{"name": "à l'entrée du parc des Pralines", "x": -66.5, "y": -9.5},
			{"name": "devant la bijouterie", "on": "jasmin", "at": 0.6, "offset": 4.4},
		],
	},

	"props": [
		# L'esplanade : massifs, bancs face à la mer, mâts.
		{"type": "flowerbed", "x": -45.6, "y": -37.4, "color": "#c4566a"},
		{"type": "flowerbed", "x": -38.4, "y": -37.4, "color": "#e2d39a"},
		# Le parc des Pralines
		{"type": "tree", "x": -76, "y": -14}, {"type": "tree", "x": -76, "y": -5},
		{"type": "palm", "x": -70.5, "y": -4.6},
		{"type": "fountain", "x": -72.5, "y": -9.5, "size": 1.6},
		{"type": "bench", "x": -73, "y": -13.6, "rot": 0},
		{"type": "flowerbed", "x": -76.2, "y": -9.5, "color": "#b8574f"},
		# Devant la bijouterie
	],

	# Un cabriolet garé devant une villa (et d'autres qui circulent là-haut).
	"vehicles": [
		{"id": "cabriolet", "name": "le cabriolet", "on": "vigie", "at": 0.45, "offset": -2.4, "color": "#9b2f2f", "style": "cabriolet"},
	],

	# Les beaux quartiers : berlines et cabriolets.
	"traffic": {"loops": [
		{"nodes": ["h_s", "r_e", "r_s"], "cars": 2,
			"mix": {"k3": 4, "granit": 4, "burrasca": 2, "koa": 3, "copine": 2, "b802": 1, "rascasse": 2, "libellule": 1, "foudre": 3, "eclair": 2, "tramontane": 2, "fleche": 2, "maquis": 1, "berline": 1, "comtesse": 3, "taxi": 1, "cabriolet": 3}},
		{"nodes": ["h_s", "r_s", "r_w", "h_sw"], "cars": 2,
			"mix": {"k3": 4, "granit": 4, "burrasca": 2, "koa": 3, "copine": 2, "b802": 1, "rascasse": 2, "libellule": 1, "foudre": 3, "eclair": 2, "tramontane": 2, "fleche": 2, "maquis": 1, "berline": 1, "comtesse": 3, "taxi": 1, "cabriolet": 3}},
	]},

	"rentals": [
		{"id": "h_velo", "kind": "velo", "on": "corso_w", "at": 0.6, "offset": 6.6, "count": 4},
		{"id": "h_trott", "kind": "trottinette", "on": "allee", "at": 0.28, "offset": -6.0, "count": 3},
	],

	# L'esplanade et le parc (les trottoirs sont générés).
	"walk_nodes": {
		"es_s": [-42, -37.2],
		"pk_a": [-66.8, -9.5], "pk_b": [-69, -12], "pk_c": [-69, -7],
	},
	"walk_links": [
		"es_s ~",
		"pk_a pk_b", "pk_a pk_c", "pk_a ~",
	],

	"npc_count": 20,
}
