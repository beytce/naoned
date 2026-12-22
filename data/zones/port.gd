## LE PORT DE COMMERCE — à l'est des Quais (étape 21).
##
## Un vrai port : terre-plein à conteneurs derrière un long quai où sont amarrés un porte-conteneurs et
## un caboteur, deux portiques et une grue à flèche qui travaillent, hangars, silos, cuves, quai de pêche
## à l'est, remorqueurs à l'ouest. Au nord, les rues d'entrepôts.
##
## Format 2 (voir data/city.gd) : rues, eau et sols sont dessinés au tiers, comme les autres quartiers.
## Le quartier occupe x 170 → 290, y 0 → 112 (510 → 870 m en vrai).
## Le terre-plein demande des mesures exactes : tout ce qui est dans « metric » est en MÈTRES RÉELS.

const RED := "#b8463a"
const BLUE := "#3a6a94"
const GREEN := "#4a7f64"
const YELLOW := "#d3a13c"
const GREY := "#8d979c"
const ORANGE := "#cf7238"
const NAVY := "#33455f"
const WHITE := "#dedbd2"

const ZONE := {
	"id": "port",
	"name": "Le Port de commerce",
	"area": {"x": 170, "y": 0, "w": 120, "h": 112},
	"style": "dock",

	"relief": {
		"water": [
			# La mer au sud et à l'est du terre-plein, et la darse des remorqueurs.
			{"edge": "quay", "poly": [[186, 76], [264, 76], [264, -6], [300, -6], [300, 130], [170, 130], [170, 104], [186, 104]]},
		],
	},

	"street_nodes": {
		"p_nw": [187, 14], "p_n": [220, 12], "p_ne": [251, 16],
		"p_w": [188, 48], "p_c": [220, 46], "p_e": [251, 48],
		"p_sw": [178, 92],
	},

	"streets": [
		{"id": "port1", "a": "d_e", "b": "p_w", "via": [[174, 50.4]], "width": 7.5, "name": "Route du Port"},
		{"id": "port2", "a": "p_w", "b": "p_c", "width": 7.0, "name": "Route des Grues"},
		{"id": "port3", "a": "p_c", "b": "p_e", "width": 7.0, "name": "Route des Grues"},
		{"id": "sel1", "a": "d_ne", "b": "p_nw", "width": 6.5, "name": "Rue du Sel"},
		{"id": "sel2", "a": "p_nw", "b": "p_n", "width": 6.5, "name": "Rue du Sel"},
		{"id": "sel3", "a": "p_n", "b": "p_ne", "width": 6.5, "name": "Rue du Sel"},
		{"id": "douane", "a": "p_nw", "b": "p_w", "via": [[186, 31]], "width": 6.0, "name": "Rue de la Douane", "crossings": [0.5]},
		{"id": "silos", "a": "p_n", "b": "p_c", "width": 6.0, "name": "Rue des Silos", "crossings": [0.5]},
		{"id": "large", "a": "p_ne", "b": "p_e", "via": [[253.5, 32]], "width": 6.5, "name": "Rue du Grand-Large", "crossings": [0.5]},
		{"id": "remorqueurs", "a": "d_se", "b": "p_sw", "via": [[169, 95]], "width": 6.0, "name": "Quai des Remorqueurs"},
		{"id": "cabotage", "a": "p_sw", "b": "p_w", "via": [[178, 74]], "width": 6.5, "name": "Quai du Cabotage", "crossings": [0.5]},
	],

	"landuse": [
		# Le terre-plein, jusqu'au quai.
		{"kind": "tarmac", "poly": [[190, 49], [220, 47], [251, 49], [264, 49], [264, 69.8], [180.5, 69.8], [181, 62]]},
		{"kind": "concrete", "poly": [[180.5, 69.8], [264, 69.8], [264, 76], [180, 76]]},
		# Le quai de pêche, à l'est.
		{"kind": "concrete", "poly": [[252.5, 14], [252.5, 3], [264, 3], [264, 49], [252, 49], [254.5, 32]]},
		# La pointe des remorqueurs.
		{"kind": "concrete", "poly": [[181, 76], [186, 76], [186, 104], [167, 104], [167, 97], [173, 95], [179, 92]]},
	],

	"buildings": [],

	# Utilitaires sur les routes du port.
	"traffic": {"loops": [
		{"nodes": ["p_nw", "p_n", "p_c", "p_w"], "cars": 3, "mix": {"camionnette": 4, "pickup": 3, "citadine": 2}},
		{"nodes": ["p_n", "p_ne", "p_e", "p_c"], "cars": 3, "mix": {"camionnette": 4, "pickup": 3, "citadine": 2}},
		{"nodes": ["d_e", "p_w", "p_sw", "d_se"], "cars": 3, "mix": {"camionnette": 4, "pickup": 3, "berline": 1}},
	]},

	"npc_count": 12,

	# ———————————————————————— En mètres réels ————————————————————————
	"metric": {
		"buildings": [
			# Les deux hangars du terre-plein (portes au sud, vers le quai) et la criée du quai de pêche.
			{"id": "hangar_a", "x": 568, "y": 160, "w": 26, "h": 20, "height": 8.5, "color": "#a9b4b8", "roof": "gable", "roof_color": "#7d838c", "use": "hangar", "door": "s"},
			{"id": "hangar_b", "x": 606, "y": 160, "w": 30, "h": 20, "height": 8.5, "color": "#9a6a54", "roof": "shed", "roof_color": "#8a8f92", "use": "hangar", "door": "s"},
		],

		# Piles de conteneurs : colonnes de 6,06 m le long de x, rangées de 2,44 m ; heights : une ligne par
		# rangée, un chiffre par colonne (0 = trou).
		"stacks": [
			{"x": 663.5, "y": 171.5, "heights": ["32123", "33232", "22133"], "seed": 0},
			{"x": 663.5, "y": 190.5, "heights": ["12311", "23322", "11210"], "seed": 3},
			{"x": 706, "y": 171.5, "heights": ["2333", "3323", "2312"], "seed": 5},
			{"x": 706, "y": 190.5, "heights": ["2112", "2321", "0121"], "seed": 1},
		],
		"stack_colors": [RED, BLUE, GREEN, YELLOW, GREY, ORANGE, NAVY, WHITE, BLUE, RED, GREEN],

		"props": [
			# L'entrée du port : portique au nom du port, guérite, barrières levées.
			{"type": "port_arch", "x": 647, "y": 158, "color": "#3a6a7a"},
			{"type": "guard_booth", "x": 656.6, "y": 160.6, "color": "#3a6a7a"},
			{"type": "boom_gate", "x": 641.4, "y": 160.4, "rot": 0},
			{"type": "boom_gate", "x": 652.6, "y": 160.4, "rot": 180},
			# Clôtures le long de la route.
			{"type": "port_fence", "x": 590.2, "y": 157.6, "size": 42}, {"type": "port_fence", "x": 625.5, "y": 157.6, "size": 27},
			{"type": "port_fence", "x": 713.5, "y": 157.6, "size": 114},
			# Rails des portiques et de la grue à flèche.
			{"type": "crane_rails", "x": 685, "y": 212, "size": 78}, {"type": "crane_rails", "x": 685, "y": 224, "size": 78},
			{"type": "crane_rails", "x": 598, "y": 215.8, "size": 40}, {"type": "crane_rails", "x": 598, "y": 222.2, "size": 40},
			# Marquages au sol : zones de dépose sous les grues, réserve de palettes, stationnement des chariots.
			{"type": "zone_marks", "x": 606.6, "y": 206.7, "w": 1.9, "h": 1.7, "color": "#5fb04e"},
			{"type": "zone_marks", "x": 608.6, "y": 208.4, "w": 1.9, "h": 1.7, "color": "#5fb04e"},
			{"type": "zone_marks", "x": 610.3, "y": 210.4, "w": 1.9, "h": 1.7, "color": "#5fb04e"},
			{"type": "zone_marks", "x": 589.4, "y": 206.7, "w": 1.9, "h": 1.7}, {"type": "zone_marks", "x": 587.4, "y": 208.4, "w": 1.9, "h": 1.7},
			{"type": "zone_marks", "x": 585.7, "y": 210.4, "w": 1.9, "h": 1.7},
			{"type": "zone_marks", "x": 709, "y": 203.5, "w": 1.9, "h": 4.6}, {"type": "zone_marks", "x": 740.2, "y": 203.5, "w": 1.9, "h": 4.6},
			{"type": "zone_marks", "x": 579.4, "y": 186, "w": 19.6, "h": 2.4},
			{"type": "zone_marks", "x": 622, "y": 186, "w": 15.4, "h": 2.4},
			{"type": "zone_marks", "x": 593.7, "y": 184.3, "w": 4.6, "h": 3.4}, {"type": "zone_marks", "x": 606.6, "y": 184.3, "w": 2.6, "h": 3.4},
			{"type": "zone_marks", "x": 671.5, "y": 216.6, "w": 7.2, "h": 6.4, "hatched": true},
			{"type": "zone_marks", "x": 698.5, "y": 216.6, "w": 7.2, "h": 6.4, "hatched": true},
			# Couloirs des chariots (lignes blanches), voie des camions depuis l'entrée, flèches, caniveaux.
			{"type": "road_line", "x": 610, "y": 192.6, "size": 56}, {"type": "road_line", "x": 610, "y": 200.4, "size": 56},
			{"type": "road_line", "x": 610, "y": 196.5, "size": 56, "dash": true},
			{"type": "road_line", "x": 724.5, "y": 200.6, "size": 26}, {"type": "road_line", "x": 724.5, "y": 206.6, "size": 26},
			{"type": "road_line", "x": 642.6, "y": 184, "size": 40, "rot": 90, "color": "#e0b23a"},
			{"type": "road_line", "x": 658.4, "y": 184, "size": 40, "rot": 90, "color": "#e0b23a"},
			{"type": "road_line", "x": 648, "y": 173, "size": 20, "rot": 90, "dash": true, "color": "#e0b23a"},
			{"type": "road_line", "x": 709, "y": 185, "size": 96, "color": "#e0b23a"}, {"type": "road_line", "x": 709, "y": 181.4, "size": 96, "color": "#e0b23a"},
			{"type": "road_line", "x": 685, "y": 209.6, "size": 122, "color": "#e0b23a"},
			{"type": "floor_arrow", "x": 645.2, "y": 170, "rot": 90}, {"type": "floor_arrow", "x": 652.4, "y": 170, "rot": 270},
			{"type": "floor_arrow", "x": 622, "y": 194.5, "rot": 180}, {"type": "floor_arrow", "x": 603, "y": 198.5, "rot": 0},
			{"type": "floor_arrow", "x": 690, "y": 183.2, "rot": 0}, {"type": "floor_arrow", "x": 728, "y": 183.2, "rot": 0},
			{"type": "zone_marks", "x": 653, "y": 196, "w": 4.2, "h": 15}, {"type": "zone_marks", "x": 749.6, "y": 203.5, "w": 15, "h": 4},
			{"type": "zone_marks", "x": 600, "y": 179.2, "w": 7.4, "h": 1.6, "hatched": true},
			{"type": "zone_marks", "x": 647, "y": 206.4, "w": 13, "h": 3.4, "hatched": true, "color": "#e8e4d8"},
			{"type": "drain", "x": 610, "y": 204, "size": 60}, {"type": "drain", "x": 700, "y": 210.6, "size": 90}, {"type": "drain", "x": 648, "y": 163.4, "size": 14},
			{"type": "cone", "x": 594.6, "y": 212.6}, {"type": "cone", "x": 601.4, "y": 212.6}, {"type": "cone", "x": 604.2, "y": 214.4}, {"type": "cone", "x": 591.8, "y": 214.4},
			{"type": "cone", "x": 681.4, "y": 213.4}, {"type": "cone", "x": 688.6, "y": 213.4}, {"type": "cone", "x": 655.6, "y": 187.6}, {"type": "cone", "x": 650.4, "y": 187.6},
			{"type": "cone", "x": 634, "y": 208}, {"type": "cone", "x": 637, "y": 209.4},
			{"type": "jersey", "x": 641.8, "y": 200, "rot": 90}, {"type": "jersey", "x": 641.8, "y": 203, "rot": 90}, {"type": "jersey", "x": 641.8, "y": 206, "rot": 90},
			{"type": "jersey", "x": 632, "y": 225.8}, {"type": "jersey", "x": 635.4, "y": 225.8}, {"type": "jersey", "x": 638.8, "y": 225.8},
			{"type": "steel_coils", "x": 628, "y": 214, "rot": 90}, {"type": "steel_coils", "x": 632, "y": 214, "rot": 90}, {"type": "big_bags", "x": 624, "y": 217},
			{"type": "cable_drum", "x": 637.6, "y": 216, "rot": 30}, {"type": "cable_drum", "x": 635.4, "y": 218.4, "rot": 80},
			{"type": "pallet_pile", "x": 575.4, "y": 214.6, "rot": 8}, {"type": "pallet_pile", "x": 573, "y": 214.2}, {"type": "drums", "x": 570.4, "y": 214.8},
			{"type": "logs", "x": 571, "y": 220},
			# Bureau du contremaître, coin de pause des dockers.
			{"type": "port_office", "x": 600, "y": 177.5, "color": "#e2d6bd"},
			{"type": "bench", "x": 560.4, "y": 184, "rot": 90, "court": true}, {"type": "bench", "x": 560.4, "y": 188, "rot": 90, "court": true},
			{"type": "bench", "x": 565.6, "y": 186, "rot": 270, "court": true},
			{"type": "tub", "x": 563, "y": 181.4}, {"type": "bin", "x": 565.4, "y": 183.4},
			# Marchandises en attente autour des hangars.
			{"type": "logs", "x": 744, "y": 214}, {"type": "logs", "x": 753, "y": 214}, {"type": "logs", "x": 744, "y": 219},
			{"type": "steel_coils", "x": 764, "y": 214, "rot": 90}, {"type": "steel_coils", "x": 768, "y": 214, "rot": 90},
			{"type": "steel_coils", "x": 772, "y": 214, "rot": 90},
			{"type": "cable_drum", "x": 780, "y": 212, "rot": 20}, {"type": "cable_drum", "x": 782.4, "y": 214.6, "rot": 65},
			{"type": "big_bags", "x": 742, "y": 184}, {"type": "big_bags", "x": 744.6, "y": 184}, {"type": "big_bags", "x": 742, "y": 187},
			{"type": "pallets", "x": 604.2, "y": 162.4}, {"type": "pallets", "x": 602, "y": 162.4, "rot": 12},
			{"type": "pallet_pile", "x": 638.2, "y": 176}, {"type": "pallet_pile", "x": 638.2, "y": 173.8, "rot": 4},
			{"type": "drums", "x": 638.4, "y": 170.6},
			# Silos et cuves, à l'est du parc.
			{"type": "silo", "x": 746, "y": 167}, {"type": "silo", "x": 754, "y": 167}, {"type": "silo", "x": 762, "y": 167},
			{"type": "big_tank", "x": 779, "y": 170, "color": "#3f8a86"}, {"type": "big_tank", "x": 779, "y": 188, "color": "#c9603a"},
			# Mâts d'éclairage.
			{"type": "light_mast", "x": 655, "y": 184}, {"type": "light_mast", "x": 700, "y": 184}, {"type": "light_mast", "x": 735, "y": 187},
			{"type": "light_mast", "x": 598, "y": 192}, {"type": "light_mast", "x": 566, "y": 206}, {"type": "light_mast", "x": 772, "y": 201},
			{"type": "light_mast", "x": 549, "y": 262},
			# Camions qui attendent leur chargement.
			{"type": "truck", "x": 653, "y": 196, "rot": 270, "color": "#b8463a", "color2": "#e6e0d0"},
			{"type": "truck", "x": 749, "y": 203.5, "rot": 0, "color": "#3a6a94", "color2": "#8fa9b8"},
			# Sur le quai : bittes, cordages, défenses en pneus.
			{"type": "big_bollard", "x": 574, "y": 226.8}, {"type": "big_bollard", "x": 590, "y": 226.8}, {"type": "big_bollard", "x": 606, "y": 226.8},
			{"type": "big_bollard", "x": 622, "y": 226.8}, {"type": "big_bollard", "x": 644, "y": 226.8}, {"type": "big_bollard", "x": 663, "y": 226.8},
			{"type": "big_bollard", "x": 685, "y": 226.8}, {"type": "big_bollard", "x": 708, "y": 226.8}, {"type": "big_bollard", "x": 727, "y": 226.8},
			{"type": "big_bollard", "x": 750, "y": 226.8}, {"type": "big_bollard", "x": 772, "y": 226.8},
			{"type": "rope_coil", "x": 576, "y": 225.4}, {"type": "rope_coil", "x": 646, "y": 226.4}, {"type": "rope_coil", "x": 729.4, "y": 226.2},
			{"type": "quay_tyres", "x": 580, "y": 228}, {"type": "quay_tyres", "x": 596, "y": 228}, {"type": "quay_tyres", "x": 612, "y": 228},
			{"type": "quay_tyres", "x": 654, "y": 228}, {"type": "quay_tyres", "x": 674, "y": 228}, {"type": "quay_tyres", "x": 694, "y": 228},
			{"type": "quay_tyres", "x": 714, "y": 228}, {"type": "quay_tyres", "x": 744, "y": 228}, {"type": "quay_tyres", "x": 764, "y": 228},
			# Quai de pêche : filets, caisses, bittes, chalutiers.
			{"type": "fishing_nets", "x": 783, "y": 44}, {"type": "fishing_nets", "x": 784, "y": 76, "rot": 40}, {"type": "fishing_nets", "x": 783, "y": 118, "rot": 90},
			{"type": "fish_crates", "x": 787.4, "y": 56, "rot": 90}, {"type": "fish_crates", "x": 787, "y": 88, "rot": 80}, {"type": "fish_crates", "x": 783, "y": 104},
			{"type": "fish_crates", "x": 787.4, "y": 126, "rot": 90},
			{"type": "big_bollard", "x": 790.6, "y": 42}, {"type": "big_bollard", "x": 790.6, "y": 60}, {"type": "big_bollard", "x": 790.6, "y": 82},
			{"type": "big_bollard", "x": 790.6, "y": 100}, {"type": "big_bollard", "x": 790.6, "y": 122}, {"type": "big_bollard", "x": 790.6, "y": 138},
			{"type": "rope_coil", "x": 789.2, "y": 62}, {"type": "rope_coil", "x": 789.2, "y": 102},
			{"type": "trawler", "x": 795.4, "y": 51, "rot": 90, "color": "#3a6a94", "color2": "#e0d9c8"},
			{"type": "trawler", "x": 795.4, "y": 91, "rot": 270, "color": "#b8463a", "color2": "#e0d9c8"},
			{"type": "trawler", "x": 795.4, "y": 130, "rot": 90, "color": "#4a7f64", "color2": "#d3a13c"},
			# Pointe des remorqueurs.
			{"type": "tug", "x": 562, "y": 248, "rot": 90, "color": "#b8463a", "color2": "#d3a13c"},
			{"type": "tug", "x": 562, "y": 274, "rot": 270, "color": "#33455f", "color2": "#cf7238"},
			{"type": "big_bollard", "x": 556.6, "y": 240}, {"type": "big_bollard", "x": 556.6, "y": 257}, {"type": "big_bollard", "x": 556.6, "y": 283},
			{"type": "rope_coil", "x": 555, "y": 258.6}, {"type": "cable_drum", "x": 551, "y": 292, "rot": 30}, {"type": "fishing_nets", "x": 540, "y": 303},
			{"type": "bench", "x": 548, "y": 306.6, "rot": 180},
			{"type": "lighthouse", "x": 554, "y": 308, "size": 6.5},
			{"type": "buoy", "x": 640, "y": 262, "color": "#b8463a"}, {"type": "buoy", "x": 760, "y": 256, "color": "#4a7f64"},
		],

		"vehicles": [
			{"id": "pick_port", "name": "le pick-up du port", "x": 640.5, "y": 186, "heading": 90, "color": "#cf7238", "style": "pickup"},
		],

		"rentals": [
			{"id": "p_velo", "kind": "velo", "on": "port1", "at": 0.6, "offset": -7.6, "count": 4},
		],

		"contacts": [
			# Le contremaître : du travail honnête, payé à la palette.
			{"id": "marius", "x": 600.6, "y": 183, "facing": 90, "name": "Marius",
				"look": {"skin": "#d39b74", "shirt": "#3a5a78", "pants": "#3a3f4a", "hair": "#8d8b88", "hair_style": "helmet", "scale": 1.08,
					"helmet": "#f3efe4", "vest": "#e8662f", "clipboard": true, "build": 1.12}},
		],
		"drops": [
			{"name": "au pied des silos du port", "x": 754, "y": 173},
			{"name": "sur le quai des remorqueurs", "x": 553, "y": 268},
		],

		# ————— La vie du port (scripts/entities/port_life.gd) —————
		"port": {
			# Le port travaille de 6 h à 21 h ; tout s'arrête aux pauses.
			"hours": [6, 21],
			"breaks": [[9.5, 10.25], [12.0, 13.5], [16.25, 17.0]],
			"ships": [
				{"model": "cargo_ship_0", "name": "BELLE-MIRABELLE", "x": 684, "y": 236.2, "rot": 0, "color": "#33455f", "color2": "#cf7238",
					"sign": [16.5, 6.78, 2.2], "deck": 3.75},
				{"model": "coaster_0", "name": "PETITE-PRALINE", "x": 596, "y": 234.2, "rot": 0, "color": "#4a7f64", "color2": "#b8463a",
					"sign": [6.5, 4.88, 1.7], "deck": 2.7},
			],
			# Conteneurs posés sur le pont, à la place que les portiques ne touchent pas : [x, z, étages].
			"deck_cargo": [
				[-6.0, -3.9, 1], [-6.0, 1.3, 2], [-6.0, 3.9, 2],
				[1.0, -3.9, 2], [1.0, -1.3, 1], [1.0, 1.3, 2], [1.0, 3.9, 2],
				[7.5, -3.9, 1], [7.5, 1.3, 1], [7.5, 3.9, 2],
				[21.0, -3.9, 1], [21.0, -1.3, 1], [21.0, 1.3, 2], [21.0, 3.9, 2],
			],
			"gantries": [
				# x, y : milieu entre les deux rails. ship : où il prend les conteneurs à bord (écart en y).
				{"id": "g1", "x": 671.5, "y": 218, "color": "#b8463a", "color2": "#e8e2d2", "seed": 0},
				{"id": "g2", "x": 698.5, "y": 218, "color": "#b8463a", "color2": "#e8e2d2", "seed": 4},
			],
			"jib": {"id": "jib", "x": 598, "y": 219, "color": "#3a6a7a", "color2": "#e8e2d2", "reach": 15.0,
				# Angles (degrés, 90 = vers la mer) : les places du quai puis la cale.
				"ship_angle": 90, "npc_slots": [-125, -135, -145], "job_slots": [-55, -45, -35]},
			# Palettes : devant le hangar A pour le petit boulot, devant le hangar B pour les dockers.
			"job_stock": [[571, 186], [573.4, 186], [575.8, 186], [578.2, 186], [580.6, 186], [583, 186], [585.4, 186], [587.8, 186]],
			"npc_stock": [[616, 186], [622, 186], [628, 186]],
			# Écrit au sol : [texte, x, y, taille, orientation].
			"floor_text": [["A", 660.4, 173.6, 3.0, 0], ["B", 660.4, 193, 3.0, 0], ["C", 703, 173.6, 3.0, 0], ["D", 703, 193, 3.0, 0],
				["QUAI 1", 630, 222, 2.2, 0], ["QUAI 2", 740, 221, 2.2, 0], ["STOP", 648, 161.4, 1.6, 180], ["GRUE", 598, 213.4, 1.1, 0]],
			"goods": ["boxes", "sacks", "barrels", "fruit"],
			# Chariots libres (le joueur peut en prendre un).
			"depot": [{"x": 592.6, "y": 184.5, "heading": 90}, {"x": 594.8, "y": 184.5, "heading": 90}, {"x": 606.6, "y": 184.5, "heading": 90}],
			# Chariots conduits par des dockers : ils font la navette entre la réserve et la grue ("jib"), ou
			# entre deux rangs de palettes ("rows" : a pris vers l'ouest, b posé vers l'est). lanes : couloirs aller et retour.
			"shuttles": [
				{"id": "f1", "kind": "jib", "lanes": [194.5, 198.5]},
				{"id": "f2", "kind": "rows", "a": [[709, 202.2], [709, 204.8]], "b": [[740.2, 202.2], [740.2, 204.8]], "turn": [719.5, 729.5]},
			],
			# Dockers : task = guide (dirige la grue), carry (porte des caisses de a à b), check (pointe la
			# marchandise à plusieurs endroits), mend (assis sur une caisse, il ravaude les filets).
			"dockers": [
				{"task": "guide", "at": [682.6, 216.5], "facing": 180, "crane": "g1"},
				{"task": "guide", "at": [688.6, 220.5], "facing": 0, "crane": "g2"},
				{"task": "guide", "at": [598, 211.5], "facing": 90, "crane": "jib"},
				{"task": "carry", "a": [610, 182.6], "b": [612, 203], "load": "crate"},
				{"task": "carry", "a": [579, 182.4], "b": [592.4, 201], "load": "sack"},
				{"task": "carry", "a": [631, 182.4], "b": [638.4, 180], "load": "crate"},
				{"task": "check", "spots": [[660, 184.5, -90], [676, 184.5, 90], [690, 184.5, -90]]},
				{"task": "check", "spots": [[706, 198.6, -90], [722, 208.8, 90], [736, 207.6, 0]]},
				{"task": "check", "spots": [[584, 190, -90], [574, 190, -90]]},
				{"task": "check", "spots": [[620, 190, -90], [626, 190, -90]]},
				{"task": "carry", "a": [786, 58], "b": [784, 70], "load": "crate"},
				{"task": "carry", "a": [786, 90], "b": [784, 101.6], "load": "crate"},
				{"task": "carry", "a": [745, 188], "b": [750, 199.6], "load": "sack"},
				{"task": "check", "spots": [[554, 250, 0], [554, 270, 0]]},
			],
			# Où ils se posent pendant la pause : bancs et caisses.
			"rest": [[561.6, 183.4, 0], [561.6, 184.8, 0], [561.6, 187.4, 0], [561.6, 188.8, 0], [564.4, 185.2, 180], [564.4, 186.8, 180]],
			"looks": {"helmets": ["#e9b83a", "#e9b83a", "#f3efe4", "#3a6a94", "#d9573a"], "vests": ["#e8662f", "#d8d93f", "#e8662f"]},
		},
	},
}
