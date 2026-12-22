## Calisson-le-Haut : le village perché au milieu de la campagne (étape 23). Posé dans Val-Réglisse
## (« inset ») : ruelles pavées, place à la fontaine et aux platanes, église, bar-tabac et épicerie
## où l'on entre. En MÈTRES RÉELS. Les maisons sont générées le long des ruelles.

const ZONE := {
	"id": "village",
	"name": "Calisson-le-Haut",
	"metres": true,
	"inset": true,
	"style": "village",
	"area": {"x": 122, "y": -802, "w": 226, "h": 196},
	"people": 0.42,
	"cars_near": 0.5,

	"relief": {
		"flats": [{"poly": [[206, -682], [264, -682], [266, -732], [204, -732]], "h": 30.0, "blend": 10}],
	},

	"street_nodes": {
		"v_gate": [160, -672], "v_p": [235, -684], "v_e": [326, -668],
		"v_pw": [209, -708], "v_pn": [235, -731], "v_pe": [261, -708],
		"v_w": [166, -722], "v_nw": [190, -766], "v_n": [234, -780], "v_ne": [284, -762], "v_ee": [308, -716],
	},

	"streets": [
		# La route traverse le village, au bord de la place.
		{"id": "v_montee", "a": "vr_foot", "b": "v_gate", "via": [[262, -584], [262, -612], [196, -618], [150, -636]], "width": 6.0, "rural": true, "build": false, "walk": true, "name": "Montée du Village"},
		{"id": "v_grand1", "a": "v_gate", "b": "v_p", "via": [[192, -676]], "width": 6.0, "rural": true, "walk": true, "name": "Grand-Rue"},
		{"id": "v_grand2", "a": "v_p", "b": "v_e", "via": [[284, -682]], "width": 6.0, "rural": true, "walk": true, "name": "Grand-Rue"},
		# Autour de la place.
		{"id": "v_pl1", "a": "v_p", "b": "v_pw", "via": [[213, -692]], "width": 3.4, "kind": "alley", "build": false, "name": "Place de la Fontaine"},
		{"id": "v_pl2", "a": "v_pw", "b": "v_pn", "via": [[213, -726]], "width": 3.4, "kind": "alley", "build": false, "name": "Place de la Fontaine"},
		{"id": "v_pl3", "a": "v_pn", "b": "v_pe", "via": [[257, -726]], "width": 3.4, "kind": "alley", "build": false, "name": "Place de la Fontaine"},
		{"id": "v_pl4", "a": "v_pe", "b": "v_p", "via": [[257, -692]], "width": 3.4, "kind": "alley", "build": false, "name": "Place de la Fontaine"},
		# Les ruelles.
		{"id": "v_rem1", "a": "v_gate", "b": "v_w", "via": [[156, -696]], "width": 3.6, "kind": "alley", "name": "Rue du Rempart"},
		{"id": "v_rem2", "a": "v_w", "b": "v_nw", "via": [[172, -748]], "width": 3.6, "kind": "alley", "name": "Rue du Rempart"},
		{"id": "v_rem3", "a": "v_nw", "b": "v_n", "via": [[212, -778]], "width": 3.6, "kind": "alley", "name": "Rue du Rempart"},
		{"id": "v_rem4", "a": "v_n", "b": "v_ne", "via": [[262, -776]], "width": 3.6, "kind": "alley", "name": "Rue de l'Amandier"},
		{"id": "v_rem5", "a": "v_ne", "b": "v_ee", "via": [[300, -742]], "width": 3.6, "kind": "alley", "name": "Rue de l'Amandier"},
		{"id": "v_rem6", "a": "v_ee", "b": "v_e", "via": [[318, -692]], "width": 3.6, "kind": "alley", "name": "Rue de l'Amandier"},
		{"id": "v_four", "a": "v_w", "b": "v_pn", "via": [[192, -734], [216, -737]], "width": 3.4, "kind": "alley", "name": "Rue du Four"},
		{"id": "v_clocher", "a": "v_pn", "b": "v_n", "via": [[230, -756]], "width": 3.4, "kind": "alley", "name": "Rue du Clocher"},
		{"id": "v_puits", "a": "v_pn", "b": "v_ee", "via": [[262, -737], [288, -728]], "width": 3.4, "kind": "alley", "name": "Rue du Puits"},
	],

	"landuse": [
		{"kind": "plaza", "poly": [[214, -691], [256, -691], [260, -700], [260, -718], [252, -729], [218, -729], [210, -718], [210, -700]]},
	],

	"buildings": [
		# L'église du village et son clocher à campanile.
		{"id": "v_eglise", "x": 247, "y": -763, "w": 10, "h": 18, "height": 8.6, "color": "#e6d3aa", "roof": "gable", "roof_color": "#c67c50", "door": "s", "landmark": true},
		{"id": "v_clocher", "x": 257, "y": -751, "w": 5, "h": 5, "height": 16.5, "color": "#e6d3aa", "roof": "spire", "roof_color": "#8a8378"},
	],

	"interiors": [
		{
			"id": "cigale",
			"name": "Bar-Tabac La Cigale",
			"sign": "LA CIGALE",
			"x": 187, "y": -691.5, "w": 10, "h": 11.5,
			"height": 4.2,
			"color": "#e9cf9f",
			"roof_color": "#8a3f34",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			"hours": [7, 24],
			"furniture": [
				{"kind": "shelf", "x": 187.8, "y": -691.2, "w": 8.6, "h": 0.9},
				{"kind": "counter", "x": 189.4, "y": -688.5, "w": 6.2, "h": 0.8},
				{"kind": "fridge", "x": 187.4, "y": -687.3, "w": 1.2, "h": 4.6},
			],
			"keeper": {"x": 192.6, "y": -689.4, "facing": 90, "name": "Mireille", "greeting": "Un petit sirop ? Une grille à gratter ?",
				"look": {"skin": "#e0ae86", "shirt": "#a83f3a", "pants": "#3b3f48", "hair": "#5a2f22", "hair_style": "bun", "scale": 1.0}},
			"robbery": {"cash_min": 110, "cash_max": 230},
		},
		{
			"id": "berlingot",
			"name": "Épicerie Berlingot",
			"sign": "BERLINGOT",
			"x": 276.25, "y": -698, "w": 9.5, "h": 11,
			"height": 4.2,
			"color": "#efe0bd",
			"roof_color": "#4f7a52",
			"door": {"side": "s", "at": 0.5, "width": 1.6},
			"hours": [7, 20],
			"furniture": [
				{"kind": "shelf", "x": 276.85, "y": -694.6, "w": 0.9, "h": 3.6},
				{"kind": "shelf", "x": 284.05, "y": -694.4, "w": 0.9, "h": 4},
				{"kind": "counter", "x": 278.45, "y": -695.6, "w": 4.6, "h": 0.8},
			],
			"keeper": {"x": 280.85, "y": -696.4, "facing": 90, "name": "Monsieur Berlingot", "greeting": "Tout vient d'ici ! Enfin, presque.",
				"look": {"skin": "#f1d3bb", "shirt": "#e8e2d2", "pants": "#4f6b57", "hair": "#c9c4ba", "hair_style": "short", "scale": 1.02, "glasses": true}},
			"robbery": {"cash_min": 100, "cash_max": 210},
		},
	],

	# Le courtier en truffes, sur la place, au petit matin.
	"fences": [
		{"id": "norbert", "x": 222.4, "y": -716.4, "facing": 45, "name": "Norbert", "hours": [5, 11],
			"look": {"skin": "#e2b48e", "shirt": "#e8e2d2", "pants": "#4a4038", "hair": "#8a7a68", "hair_style": "beret", "outfit": "suit", "tie": "#7a2f3a", "coat": "#6a5a3f", "shoes": "#2b241c", "build": 1.12, "glasses": true}},
	],

	"props": [
		{"type": "fountain", "x": 235, "y": -710, "size": 2.6},
		{"type": "tree", "x": 222, "y": -698, "species": "tree_plane", "size": 1.35}, {"type": "tree", "x": 248, "y": -698, "species": "tree_plane", "size": 1.35},
		{"type": "tree", "x": 222, "y": -721, "species": "tree_plane", "size": 1.35}, {"type": "tree", "x": 248, "y": -721, "species": "tree_plane", "size": 1.35},
		{"type": "bench", "x": 229.5, "y": -714.5, "rot": 45}, {"type": "bench", "x": 240.5, "y": -714.5, "rot": 315},
		{"type": "bench", "x": 229.5, "y": -705.5, "rot": 135}, {"type": "bench", "x": 240.5, "y": -705.5, "rot": 225},
		# Le petit marché (étals tenus de 7 h à 19 h).
		{"type": "stall", "x": 228, "y": -725.4, "rot": 0, "color": "#c98a3a"}, {"type": "stall", "x": 234, "y": -725.4, "rot": 0, "color": "#7a5f96"},
		{"type": "stall", "x": 240, "y": -725.4, "rot": 0, "color": "#5f8a5a"},
		{"type": "stall", "x": 229, "y": -694.6, "rot": 180, "color": "#b8574f"}, {"type": "stall", "x": 241, "y": -694.6, "rot": 180, "color": "#c98a3a"},
		{"type": "flowerbed", "x": 214.5, "y": -703, "color": "#8e7aae"}, {"type": "flowerbed", "x": 255.5, "y": -718, "color": "#c4566a"},
	],

	"walk_nodes": {}, "walk_links": [],
	"npc_count": 14,
}
