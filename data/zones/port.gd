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
		{"kind": "tarmac", "poly": [[186.6, 52.2], [212.8, 52.2], [212.8, 46], [219.4, 46], [219.4, 52.2], [257.2, 52.2], [257.2, 49], [264, 49], [264, 69.8], [180.5, 69.8], [181, 62]]},
		# Bande d'herbe entre la rue et la clôture, ouverte à l'entrée (étape 36).
		{"kind": "lawn", "poly": [[187.6, 49], [212.8, 46], [212.8, 52.2], [186.6, 52.2]]},
		{"kind": "lawn", "poly": [[219.4, 46], [257.2, 49], [257.2, 52.2], [219.4, 52.2]]},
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
		"buildings": [],

		# Les deux hangars du terre-plein (portes au sud, vers le quai) : on y entre, à pied ou en chariot.
		# Fermés la nuit (pied-de-biche). prop : un objet du port posé tel quel, rot en degrés.
		"interiors": [
			{"id": "hangar_a", "name": "Hangar A", "hangar": "gable", "x": 568, "y": 160, "w": 26, "h": 20, "height": 7.5,
				"color": "#a9b4b8", "roof_color": "#7d838c", "door_color": "#4f7a8a", "door": {"side": "s", "at": 0.5, "width": 6.4}, "hours": [6, 21],
				"furniture": [
					{"kind": "pallet_rack", "x": 568.7, "y": 161, "w": 1.1, "h": 15}, {"kind": "pallet_rack", "x": 573.6, "y": 162.5, "w": 1.1, "h": 12},
					{"kind": "pallet_rack", "x": 592.2, "y": 161, "w": 1.1, "h": 9},
					{"kind": "workbench", "x": 586, "y": 160.7, "w": 2.4, "h": 0.8}, {"kind": "workbench", "x": 588.8, "y": 160.7, "w": 2.4, "h": 0.8},
					{"kind": "prop", "model": "cable_drum_0", "x": 577.6, "y": 161, "w": 1.8, "h": 1.0}, {"kind": "prop", "model": "steel_coils_0", "x": 580.6, "y": 160.8, "w": 4.2, "h": 1.5},
					{"kind": "prop", "model": "big_bags_0", "x": 587.6, "y": 166.2, "w": 2.1, "h": 1.0},
					# Le bureau vitré du magasinier.
					{"kind": "wall", "x": 587.2, "y": 173.2, "w": 6.5, "h": 0.14}, {"kind": "wall", "x": 587.2, "y": 173.2, "w": 0.14, "h": 2.2}, {"kind": "wall", "x": 587.2, "y": 177.0, "w": 0.14, "h": 2.7},
					{"kind": "desk", "x": 590.4, "y": 174.0, "w": 2.6, "h": 0.8}, {"kind": "lockers", "x": 592.9, "y": 176.2, "w": 0.6, "h": 2.4},
				]},
			{"id": "hangar_b", "name": "Hangar B", "hangar": "shed", "x": 606, "y": 160, "w": 30, "h": 20, "height": 7.5,
				"color": "#a87a64", "roof_color": "#8a8f92", "door_color": "#a8523c", "door": {"side": "s", "at": 0.5, "width": 7.0}, "hours": [6, 21],
				"furniture": [
					{"kind": "pallet_rack", "x": 606.7, "y": 161, "w": 1.1, "h": 15}, {"kind": "pallet_rack", "x": 611.4, "y": 163, "w": 1.1, "h": 12},
					{"kind": "pallet_rack", "x": 634.2, "y": 161, "w": 1.1, "h": 15}, {"kind": "pallet_rack", "x": 629.4, "y": 163, "w": 1.1, "h": 12},
					{"kind": "prop", "model": "pallet_barrels", "x": 615.4, "y": 161.0, "w": 1.2, "h": 1.0}, {"kind": "prop", "model": "pallet_sacks", "x": 617.4, "y": 161.0, "w": 1.2, "h": 1.0},
					{"kind": "prop", "model": "pallet_boxes", "x": 619.4, "y": 161.0, "w": 1.2, "h": 1.0}, {"kind": "prop", "model": "pallet_fruit", "x": 621.4, "y": 161.0, "w": 1.2, "h": 1.0},
					{"kind": "prop", "model": "pallet_boxes", "x": 623.4, "y": 161.0, "w": 1.2, "h": 1.0}, {"kind": "prop", "model": "big_bags_0", "x": 625.6, "y": 161.0, "w": 2.1, "h": 1.0},
					{"kind": "prop", "model": "pallet_empty", "x": 613.6, "y": 177.8, "w": 1.2, "h": 1.0}, {"kind": "prop", "model": "pallet_empty", "x": 627.4, "y": 177.8, "w": 1.2, "h": 1.0},
				]},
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
			{"type": "logs", "x": 744, "y": 214}, {"type": "logs", "x": 753, "y": 214}, {"type": "logs", "x": 734, "y": 214},
			{"type": "steel_coils", "x": 764, "y": 214, "rot": 90}, {"type": "steel_coils", "x": 768, "y": 214, "rot": 90},
			{"type": "steel_coils", "x": 772, "y": 214, "rot": 90},
			{"type": "cable_drum", "x": 780, "y": 212, "rot": 20}, {"type": "cable_drum", "x": 782.4, "y": 214.6, "rot": 65},
			{"type": "big_bags", "x": 742, "y": 184}, {"type": "big_bags", "x": 744.6, "y": 184}, {"type": "big_bags", "x": 742, "y": 187},
			{"type": "pallets", "x": 604.2, "y": 162.4}, {"type": "pallets", "x": 602, "y": 162.4, "rot": 12},
			{"type": "pallet_pile", "x": 638.2, "y": 176}, {"type": "pallet_pile", "x": 638.2, "y": 173.8, "rot": 4},
			{"type": "drums", "x": 638.4, "y": 170.6},
			{"type": "dock_crates", "x": 637.2, "y": 166.4, "rot": 8}, {"type": "dock_crates", "x": 737.6, "y": 166, "rot": -10},
			{"type": "dock_crates", "x": 781.4, "y": 112, "rot": 80}, {"type": "dock_crates", "x": 546.6, "y": 270, "rot": 12},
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
			# Palmiers le long de la clôture, bacs plantés et marchandises sur les quais (étape 36).
			{"type": "tree", "x": 577, "y": 153.6, "species": "palm", "size": 1}, {"type": "tree", "x": 589, "y": 153.2, "species": "palm", "size": 1.08}, {"type": "tree", "x": 601, "y": 152.8, "species": "palm", "size": 1.16}, {"type": "tree", "x": 613, "y": 152.6, "species": "palm", "size": 1}, {"type": "tree", "x": 625, "y": 152.4, "species": "palm", "size": 1.08}, {"type": "tree", "x": 668, "y": 152.4, "species": "palm", "size": 1.16}, {"type": "tree", "x": 682, "y": 152.6, "species": "palm", "size": 1}, {"type": "tree", "x": 696, "y": 152.8, "species": "palm", "size": 1.08}, {"type": "tree", "x": 710, "y": 153.2, "species": "palm", "size": 1.16}, {"type": "tree", "x": 724, "y": 153.6, "species": "palm", "size": 1}, {"type": "tree", "x": 738, "y": 154, "species": "palm", "size": 1.08}, {"type": "tree", "x": 752, "y": 154.4, "species": "palm", "size": 1.16},
			{"type": "tub", "x": 767.8, "y": 24}, {"type": "tub", "x": 764, "y": 40}, {"type": "tub", "x": 764.4, "y": 58}, {"type": "tub", "x": 767.8, "y": 76}, {"type": "tub", "x": 769.6, "y": 94}, {"type": "tub", "x": 768.6, "y": 112}, {"type": "tub", "x": 765.2, "y": 130}, {"type": "tub", "x": 549.2, "y": 240}, {"type": "tub", "x": 547.4, "y": 256}, {"type": "tub", "x": 543.4, "y": 276}, {"type": "tub", "x": 532, "y": 300},
			{"type": "fish_crates", "x": 773, "y": 48, "rot": 4}, {"type": "dock_crates", "x": 770.6, "y": 52.4, "rot": 20}, {"type": "fishing_nets", "x": 773.4, "y": 66, "rot": 20},
			{"type": "cable_drum", "x": 772, "y": 86.8, "rot": 50}, {"type": "fish_crates", "x": 773, "y": 92, "rot": -6}, {"type": "pallet_pile", "x": 772.4, "y": 95.8, "rot": 10},
			{"type": "fish_crates", "x": 773, "y": 132, "rot": 3}, {"type": "dock_crates", "x": 769.4, "y": 126, "rot": -14}, {"type": "fishing_nets", "x": 771, "y": 34, "rot": -20},
			{"type": "bench", "x": 767.4, "y": 72, "rot": 270, "court": true}, {"type": "bench", "x": 769.6, "y": 106, "rot": 270, "court": true},
			# Pointe des remorqueurs.
			{"type": "big_bollard", "x": 556.6, "y": 240}, {"type": "big_bollard", "x": 556.6, "y": 257}, {"type": "big_bollard", "x": 556.6, "y": 283},
			{"type": "rope_coil", "x": 555, "y": 258.6}, {"type": "cable_drum", "x": 551, "y": 292, "rot": 30}, {"type": "fishing_nets", "x": 540, "y": 303},
			{"type": "bench", "x": 548, "y": 306.6, "rot": 180},
			{"type": "lighthouse", "x": 554, "y": 308, "size": 6.5},
			{"type": "buoy", "x": 600, "y": 331, "color": "#b8463a"}, {"type": "buoy", "x": 780, "y": 331, "color": "#4a7f64"},
		],

		"vehicles": [
			{"id": "pick_port", "name": "le pick-up du port", "x": 640.5, "y": 186, "heading": 90, "color": "#cf7238", "style": "pickup"},
		],

		# Bateaux que l'on peut piloter (étape 22), amarrés dans toute la baie.
		"boats": [
			{"id": "bt_peche1", "style": "chalutier", "x": 795.6, "y": 51, "heading": 90, "color": "#3a6a94", "color2": "#e0d9c8"},
			{"id": "bt_peche2", "style": "chalutier", "x": 795.6, "y": 91, "heading": 270, "color": "#b8463a", "color2": "#e0d9c8"},
			{"id": "bt_peche3", "style": "chalutier", "x": 795.6, "y": 130, "heading": 90, "color": "#4a7f64", "color2": "#d3a13c"},
			{"id": "bt_rem1", "style": "remorqueur", "x": 562.2, "y": 248, "heading": 90, "color": "#b8463a", "color2": "#d3a13c"},
			{"id": "bt_rem2", "style": "remorqueur", "x": 562.2, "y": 274, "heading": 270, "color": "#33455f", "color2": "#cf7238"},
			{"id": "bt_port", "style": "vedette", "x": 560.4, "y": 292, "heading": 90, "color": "#2f6f86", "color2": "#e9dfc8"},
			{"id": "bt_douane", "style": "douane", "x": 794.6, "y": 165, "heading": 90, "color": "#33455f", "color2": "#e8e4d8", "customs": true},
			{"id": "bt_quais", "style": "vedette", "x": 336, "y": 140.9, "heading": 0, "color": "#a8523c", "color2": "#e9dfc8"},
			{"id": "bt_plage", "style": "vedette", "x": -111.1, "y": 256, "heading": 90, "color": "#e8e4d8", "color2": "#c4566a"},
			# Jet-skis de location (étape 41) : à la jetée de la plage et au ponton du Cabanon.
			{"id": "bt_jet1", "style": "dorade", "x": -128.4, "y": 243.4, "heading": 90, "color": "#e5673f", "rent": 15},
			{"id": "bt_jet2", "style": "dorade", "x": -128.4, "y": 247.6, "heading": 90, "color": "#f0b93c", "rent": 15},
			{"id": "bt_jet3", "style": "dorade", "x": -128.4, "y": 251.8, "heading": 90, "color": "#2f9aa6", "rent": 15},
			{"id": "bt_jet4", "style": "dorade", "x": -371.0, "y": 171.5, "heading": 90, "color": "#2f9aa6", "rent": 15},
			{"id": "bt_jet5", "style": "dorade", "x": -371.0, "y": 175.6, "heading": 90, "color": "#e5673f", "rent": 15},
		],

		"rentals": [
			{"id": "p_velo", "kind": "velo", "on": "port1", "at": 0.6, "offset": -7.6, "count": 4},
		],

		"contacts": [
			# Le contremaître : du travail honnête, payé à la palette.
			{"id": "marius", "x": 600.6, "y": 180.6, "facing": 90, "name": "Marius",
				"look": {"skin": "#d39b74", "shirt": "#3a5a78", "pants": "#3a3f4a", "hair": "#8d8b88", "hair_style": "helmet", "scale": 1.08,
					"helmet": "#f3efe4", "vest": "#e8662f", "clipboard": true, "build": 1.12}},
			# L'homme des Chapeaux-Melon sur le port, la nuit : contrebande.
			{"id": "achille", "x": 545.6, "y": 296.4, "facing": 0, "name": "Achille",
				"look": {"skin": "#e6bb98", "shirt": "#2e2f35", "pants": "#2e2f35", "hair": "#241e1c", "hair_style": "beret", "outfit": "suit",
					"tie": "#8a2f3a", "coat": "#2e2f35", "scale": 1.06, "shoes": "#1f2024", "build": 1.15}},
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
					"sign": [16.5, 6.78, 2.2], "deck": 3.75,
					# À quai de 16 h 30 à 12 h 15 le lendemain ; le reste du temps, en mer. lane : y du chenal.
					"stay": [16.5, 12.25], "lane": 286, "length": 84, "half": 6.7, "plank": 2.66,
					# Là où l'on marche (repère du navire : x vers l'étrave) ; passerelle : x en haut, x au quai.
					"walk": [[-26.6, -6.1, 6.3, 12.2], [-26.6, -6.1, 57.8, 0.8], [-26.6, 5.3, 57.8, 0.8], [30.8, -4.4, 3.8, 8.8], [30.8, -5.4, 1.2, 10.8]],
					"gangway": [-25.6, -20.4],
					"crew": [[-23.5, 3.0, 90, "check"], [32.4, -2.4, -90, ""]]},
				{"model": "coaster_0", "name": "PETITE-PRALINE", "x": 596, "y": 234.2, "rot": 0, "color": "#4a7f64", "color2": "#b8463a",
					"sign": [6.5, 4.88, 1.7], "deck": 2.7,
					# À quai de 6 h 30 à 16 h 20.
					"stay": [6.5, 16.33], "lane": 286, "length": 48, "half": 4.8, "plank": 2.12,
					"walk": [[-12.2, -4.3, 2.0, 8.6], [-12.2, -4.4, 28.6, 0.5], [-12.2, 3.9, 28.6, 0.5], [14.2, -3.6, 1.9, 7.2], [14.2, -3.0, 3.6, 2.0], [14.2, 1.0, 3.6, 2.0]],
					"gangway": [-11.4, -6.4],
					"crew": [[15.4, 2.2, 180, ""]]},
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
			# Camion du boulot « conteneurs » : il entre par le portail, s'arrête sous le portique g1, repart par l'est.
			"truck": {"crane": "g1", "in": [[645.6, 140], [645.6, 206], [651, 217], [660, 221], [673.5, 221]], "out": [[673.5, 221], [778, 221]],
				"colors": [["#3a6a94", "#8fa9b8"], ["#b8463a", "#e6e0d0"], ["#4a7f64", "#d8d2c0"]]},
			# Palettes : devant le hangar A pour le petit boulot, devant le hangar B pour les dockers.
			"job_stock": [[571, 186], [573.4, 186], [575.8, 186], [578.2, 186], [580.6, 186], [583, 186], [585.4, 186], [587.8, 186]],
			"npc_stock": [[616, 186], [622, 186], [628, 186]],
			# Écrit au sol : [texte, x, y, taille, orientation].
			"floor_text": [["A", 660.4, 173.6, 3.0, 0], ["B", 660.4, 193, 3.0, 0], ["C", 703, 173.6, 3.0, 0], ["D", 703, 193, 3.0, 0],
				["QUAI 1", 630, 222, 2.2, 0], ["QUAI 2", 740, 221, 2.2, 0], ["STOP", 648, 161.4, 1.6, 0], ["GRUE", 598, 213.4, 1.1, 0]],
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
				{"task": "guide", "at": [689.4, 215.2], "facing": 0, "crane": "g2"},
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
				{"task": "check", "spots": [[581, 166, 180], [581, 172, 180], [585.4, 170, 0]]},
				{"task": "check", "spots": [[619, 164, -90], [623, 172, 0], [617, 174, 180]]},
			],
			# Contrebande (scripts/entities/smuggling.gd) : boxes : devant les portes d'un conteneur (x, y, côté en
			# degrés) ; rondes des douaniers ; missions en camionnette ou en vedette.
			"smuggle": {
				"boxes": [[659.4, 171.5, 180], [659.4, 176.74, 180], [659.4, 193.12, 180], [693.6, 174.12, 0], [693.6, 190.5, 0], [702, 171.5, 180],
					[702, 190.5, 180], [729.6, 174.12, 0], [729.6, 193.12, 0]],
				"patrols": [
					[[661, 184], [696, 184], [697.6, 200], [661, 200.6]],
					[[699.4, 166], [699.4, 199], [731, 199], [731, 183], [731, 166]],
					[[614, 203], [646, 203], [646, 188], [614, 191]],
					[[584, 206], [555, 212], [552, 246], [552, 285], [553, 244]],
				],
				"sea_patrol": [[690, 262], [820, 250], [832, 120], [832, 300], [600, 350], [420, 370], [318, 350], [318, 240], [318, 350], [60, 360], [-90, 340], [60, 380], [420, 390]],
				"van": {"vehicle": {"x": 763, "y": 181.6, "heading": 180}, "pile": [[767.6, 178], [768.5, 178.2], [767.8, 179], [768.7, 179.1]],
					"drops": ["devant la biscuiterie", "devant le Grand Hôtel", "devant l'entrepôt des Chapeaux-Melon"]},
				"boat": {"pile": [[553.6, 288], [554.5, 288.3], [553.7, 289], [554.6, 289.2]],
					"drops": [["au bout de la jetée de la plage", -106, 268], ["au fond du Vieux-Port", 372, 152], ["au pied du fort", 232, 344]]},
			},
			# Où ils se posent pendant la pause : bancs et caisses.
			"rest": [[561.6, 183.4, 0], [561.6, 184.8, 0], [561.6, 187.4, 0], [561.6, 188.8, 0], [564.4, 185.2, 180], [564.4, 186.8, 180]],
			"looks": {"helmets": ["#e9b83a", "#e9b83a", "#f3efe4", "#3a6a94", "#d9573a"], "vests": ["#e8662f", "#d8d93f", "#e8662f"]},
		},
	},
}
