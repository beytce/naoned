## La Plaine des Berlingots : les maraîchers, entre la ville et la nationale (étape 23). Carrés de
## légumes, serres, vergers derrière leurs haies de cyprès. En MÈTRES RÉELS.

const ZONE := {
	"id": "plaine",
	"name": "Plaine des Berlingots",
	"metres": true,
	"rural": true,
	"style": "campagne",
	"area": {"x": 240, "y": -240, "w": 630, "h": 240},
	"people": 0.14,
	"cars_near": 0.7,

	"relief": {
		"rolling": [{"rect": [240, -240, 630, 240], "amp": 1.6, "size": 120.0, "fade": 30.0, "seed": 12}],
		"water": [{"edge": "rock", "poly": [[874, -236], [862, -232], [846, -200], [858, -150], [842, -90], [850, -40], [846, 1], [874, 1]]}],
		"flats": [{"rect": [596, -186, 116, 64], "h": 1.0, "blend": 10}],
	},

	"street_nodes": {"pl_c": [560, -118], "pl_e": [790, -128], "pl_w": [380, -120]},

	"streets": [
		{"id": "pl_nat", "a": "vr_se", "b": "pl_e", "via": [[806, -250]], "width": 8.0, "rural": true, "build": false, "trees": true, "name": "Route du Port"},
		{"id": "pl_nat2", "a": "pl_e", "b": "p_ne", "via": [[774, -40]], "width": 8.0, "rural": true, "build": false, "trees": true, "name": "Route du Port"},
		{"id": "pl_mar1", "a": "vr_mid", "b": "pl_c", "via": [[520, -210]], "width": 6.0, "rural": true, "build": false, "name": "Route des Maraîchers"},
		{"id": "pl_mar2", "a": "pl_c", "b": "d_ne", "via": [[520, -60], [482, -10]], "width": 6.0, "rural": true, "build": false, "name": "Route des Maraîchers"},
		{"id": "pl_serre", "a": "pl_c", "b": "pl_e", "via": [[640, -100], [720, -112]], "width": 6.0, "rural": true, "build": false, "name": "Route des Serres"},
		{"id": "pl_ch1", "a": "pl_c", "b": "pl_w", "via": [[470, -138]], "width": 3.6, "kind": "track", "name": "Chemin des Cyprès"},
		{"id": "pl_ch2", "a": "pl_w", "b": "nat10@0.6", "via": [[366, -200]], "width": 3.6, "kind": "track", "name": "Chemin des Cyprès"},
		{"id": "pl_ch3", "a": "pl_w", "b": "bd2@0.62", "via": [[350, -60], [318, -10]], "width": 3.6, "kind": "track", "name": "Chemin des Cyprès"},
	],

	"terroirs": [
		{"id": "maraichers", "poly": [[262, -232], [500, -236], [552, -110], [500, -20], [470, -8], [262, -8]],
			"crops": {"salad": 5, "veg": 4, "fruit": 3, "sunflower": 1, "meadow": 1}, "rot": 0, "cell": [44, 30], "edge": "cypress"},
		{"id": "serres", "poly": [[530, -236], [786, -240], [780, -30], [735, -8], [560, -8], [500, -20], [560, -110]],
			"crops": {"salad": 5, "veg": 3, "fruit": 3, "meadow": 1}, "rot": 0, "cell": [48, 32], "edge": "cypress"},
		{"id": "bord", "poly": [[800, -236], [838, -236], [846, -170], [838, -100], [844, -10], [776, -10], [796, -110]],
			"crops": {"meadow": 2, "olive": 3}, "rot": 0, "cell": [44, 36], "edge": ""},
	],

	"landuse": [
		{"kind": "farmyard", "poly": [[596, -186], [712, -186], [712, -122], [596, -122]]},
	],

	"props": [
		{"type": "greenhouse", "x": 612, "y": -166, "rot": 0}, {"type": "greenhouse", "x": 626, "y": -166, "rot": 0}, {"type": "greenhouse", "x": 640, "y": -166, "rot": 0},
		{"type": "greenhouse", "x": 654, "y": -166, "rot": 0}, {"type": "greenhouse", "x": 668, "y": -166, "rot": 0},
		{"type": "farm_shed", "x": 694, "y": -176, "rot": 0},
		{"type": "farm_silo", "x": 706, "y": -178, "rot": 0},
		{"type": "hay_cart", "x": 686, "y": -140, "rot": 30},
		{"type": "signpost", "x": 798, "y": -119, "rot": 0, "text": "Port de commerce"},
		{"type": "signpost", "x": 567, "y": -109, "rot": 0, "text": "Port-Mirabelle"},
	],

	"buildings": [
		{"id": "ferme_pl", "x": 684, "y": -160, "w": 13, "h": 9, "height": 6.2, "color": "#ecdab2", "roof": "gable", "roof_color": "#c67c50", "door": "s"},
		{"id": "cab_pl1", "x": 367, "y": -114.5, "w": 5, "h": 4.4, "height": 3.6, "color": "#e0c89c", "roof": "gable", "roof_color": "#b96a42", "door": "s"},
	],

	"walk_nodes": {}, "walk_links": [],
	"npc_count": 0,

	"traffic": {"loops": [
		{"nodes": ["vr_mid", "vr_se", "pl_e", "pl_c"], "cars": 3, "cruise": 14.0, "mix": {"citadine": 3, "camionnette": 4, "pickup": 3, "tracteur": 1}},
		{"nodes": ["pl_e", "p_ne", "p_n", "p_nw", "d_ne", "pl_c"], "cars": 3, "cruise": 11.0, "mix": {"camionnette": 5, "pickup": 3, "citadine": 2}},
	]},
}
