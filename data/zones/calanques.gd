## Les Calanques de Candi : une presqu'île de calcaire blanc à l'ouest de la plage (étape 41). Deux
## criques s'ouvrent au sud : le Cabanon (un petit port de pêcheurs) et la crique cachée, au pied de ses falaises, avec
## la grotte des contrebandiers. Une route monte sur la crête et redescend vers la ville ; un sentier suit le bord.
##
## Écrit en MÈTRES RÉELS. « mesas » : les plateaux à bord franc (scripts/world/terrain.gd) ; leurs falaises sont
## habillées de rochers et fermées aux promeneurs par scripts/world/crags.gd, sauf là où passe un chemin.

const ZONE := {
	"id": "calanques",
	"name": "Calanques de Candi",
	"metres": true,
	"rural": true,
	"style": "calanques",
	"area": {"x": -600, "y": -240, "w": 360, "h": 576},
	"people": 0.1,
	"cars_near": 0.35,

	"relief": {
		"hills": [
			# La crête, et le mamelon de la tour de guet.
			{"x": -430, "y": -10, "top": 24.0, "flat": 24, "radius": 200, "scale": [1.0, 0.72]},
			{"x": -542, "y": 34, "top": 21.0, "flat": 12, "radius": 100},
		],
		"mesas": [
			# La pointe du Cabanon, à l'est.
			{"poly": [[-262, 206], [-266, 280], [-350, 280], [-350, 196], [-330, 188], [-292, 188]], "top": 8.0, "edge": 3.0, "coast": 3.4},
			# La pointe des plongeurs, entre les deux criques : trois hauteurs, à pic au-dessus de l'eau.
			{"poly": [[-424, 176], [-423, 200], [-424, 226], [-428, 290], [-480, 290], [-480, 172], [-444, 168]], "top": 9.0, "edge": 2.6, "coast": 1.2},
			{"poly": [[-404, 232], [-404, 290], [-427, 290], [-423, 236], [-414, 226]], "top": 5.6, "edge": 2.4, "coast": 0.6},
			{"poly": [[-380, 212], [-380, 236], [-402, 242], [-409, 230], [-403, 212]], "top": 2.6, "edge": 2.4, "coast": 0.6},
			# La falaise de la crique cachée, et la pointe de l'ouest.
			{"poly": [[-476, 100], [-474, 126], [-484, 131], [-500, 129], [-514, 133], [-514, 172], [-544, 172], [-562, 150], [-566, 100], [-520, 92]], "top": 13.0, "edge": 3.0, "coast": 3.4},
			{"poly": [[-512, 168], [-512, 270], [-600, 270], [-600, 164], [-548, 150]], "top": 11.0, "edge": 3.0, "coast": 3.4},
		],
		# Le fond clair des criques.
		"shoals": [
			{"poly": [[-466, 150], [-480, 146], [-514, 150], [-520, 190], [-528, 214], [-470, 214]], "h": -1.75, "blend": 14},
			{"poly": [[-342, 170], [-396, 164], [-394, 206], [-346, 206]], "h": -1.85, "blend": 14},
		],
		# L'eau limpide au-dessus de l'épave et sous les plongeoirs.
		"clear": [[-488, 219, 17, 0.75], [-392, 240, 9, 1.3], [-402, 260, 10, 1.4], [-432, 275, 12, 1.4]],
		# Sans rochers : la voie d'escalade, la corde des plongeurs.
		"bare": [[-487.6, 132.8, 2.2], [-393.6, 227.6, 1.7]],
		"rolling": [{"rect": [-600, -240, 360, 400], "amp": 2.4, "size": 60.0, "fade": 40.0, "seed": 9}],
		"water": [{"edge": "rock", "edges": {"0": "beach", "1": "beach", "10": "beach", "11": "beach", "12": "quay", "13": "quay", "14": "quay", "15": "quay", "19": "quay", "20": "quay", "21": "quay", "22": "quay", "23": "quay", "28": "beach", "29": "beach", "30": "beach", "31": "beach", "32": "beach"},
			"poly": [[-238, 232], [-256, 229], [-266, 234], [-274, 248], [-290, 260], [-311, 264], [-329, 257], [-340, 240], [-345, 215], [-341, 190], [-346, 171], [-357, 164], [-366, 162], [-366, 190], [-369.6, 190], [-369.6, 162], [-386, 162], [-393, 174], [-393, 195], [-391, 216], [-396, 234], [-406, 250], [-420, 262], [-436, 267], [-452, 262], [-464, 245], [-469, 220], [-464, 196], [-466, 174], [-471, 159], [-482, 151], [-500, 148], [-513, 152], [-521, 166], [-519, 188], [-526, 210], [-534, 232], [-545, 244], [-560, 248], [-573, 238], [-581, 216], [-580, 188], [-574, 160], [-582, 120], [-573, 72], [-580, 22], [-566, -30], [-546, -72], [-516, -102], [-470, -120], [-420, -114], [-370, -130], [-322, -152], [-286, -174], [-262, -202], [-246, -234], [-236, -246], [-612, -246], [-612, 344], [-236, 344]]}],
		"flats": [
			# La cale du Cabanon.
			{"poly": [[-394, 128], [-346, 132], [-344, 160], [-390, 160]], "h": 0.9, "blend": 5},
		],
	},

	"street_nodes": {
		"cal_ham": [-374, 143], "cal_bel": [-462, 92], "cal_tour": [-530, 52], "cal_haut": [-396, 34],
		"cal_pt": [-306, 246], "cal_c": [-432, 255], "cal_b": [-414, 248], "cal_a": [-401, 230], "cal_sable": [-484, 143],
	},

	"streets": [
		{"id": "cal1", "a": "pw", "b": "cal_ham", "via": [[-236, 178], [-268, 176], [-304, 168], [-340, 150]], "width": 6.4, "rural": true, "build": false, "name": "Route des Calanques"},
		{"id": "cal2", "a": "cal_ham", "b": "cal_bel", "via": [[-408, 134], [-438, 112]], "width": 6.4, "rural": true, "build": false, "name": "Route des Calanques"},
		{"id": "cal3", "a": "cal_bel", "b": "cal_tour", "via": [[-486, 78], [-508, 70]], "width": 5.6, "rural": true, "build": false, "name": "Chemin de la Vigie de Mer"},
		{"id": "cal4", "a": "cal_bel", "b": "cal_haut", "via": [[-450, 66], [-426, 42]], "width": 6.4, "rural": true, "build": false, "name": "Route de la Crête"},
		{"id": "cal5", "a": "cal_haut", "b": "a3", "via": [[-350, 30], [-300, 50], [-246, 74]], "width": 6.4, "rural": true, "build": false, "name": "Route de la Crête"},
		# Les sentiers : la pointe du Cabanon, le tour de la pointe des plongeurs, la descente à la crique cachée.
		{"id": "cal_s1", "a": "cal1@0.62", "b": "cal_pt", "via": [[-300, 190], [-306, 215]], "width": 2.4, "kind": "track", "name": "Sentier de la Pointe"},
		{"id": "cal_s2", "a": "cal2@0.36", "b": "cal_c", "via": [[-436, 146], [-438, 180], [-436, 220]], "width": 2.4, "kind": "track", "name": "Sentier des Plongeurs"},
		{"id": "cal_s3", "a": "cal_c", "b": "cal_b", "via": [[-424, 253]], "width": 2.4, "kind": "track", "name": "Sentier des Plongeurs"},
		{"id": "cal_s4", "a": "cal_b", "b": "cal_a", "via": [[-407, 241]], "width": 2.4, "kind": "track", "name": "Sentier des Plongeurs"},
		{"id": "cal_s5", "a": "cal_a", "b": "cal_ham", "via": [[-402, 206], [-402, 178], [-392, 156]], "width": 2.4, "kind": "track", "name": "Sentier des Plongeurs"},
		{"id": "cal_s6", "a": "cal2@0.86", "b": "cal_sable", "via": [[-458, 118], [-466, 134]], "width": 2.4, "kind": "track", "name": "Descente de la Crique"},
	],

	"woods_at": [
		{"id": "pinede", "poly": [[-330, -100], [-270, -120], [-250, 20], [-300, 30], [-420, 14], [-520, 10], [-540, -30], [-500, -84], [-420, -96]],
			"density": 105, "mix": {"pine": 9, "oak": 1}, "bush": 0.6},
		{"id": "pins_bas", "poly": [[-250, 100], [-250, 160], [-300, 154], [-360, 126], [-430, 104], [-440, 74], [-390, 52], [-300, 70]], "density": 130, "mix": {"pine": 9, "olive": 1}, "bush": 0.7},
	],

	"landuse": [
		{"kind": "sand", "poly": [[-263, 236], [-260, 212], [-252, 196], [-240, 189], [-240, 240], [-256, 240]]},
		{"kind": "sand", "poly": [[-343, 182], [-343, 170], [-352, 161], [-364, 159], [-364, 175], [-350, 182]]},
		{"kind": "sand", "poly": [[-464, 180], [-467, 156], [-472, 143], [-486, 137], [-500, 135], [-512, 138], [-519, 150], [-523, 166], [-500, 172]]},
		{"kind": "quay", "poly": [[-390, 150], [-346, 150], [-352, 161], [-364, 160.4], [-364, 163], [-388, 163]]},
		{"kind": "boardwalk", "poly": [[-366, 162], [-369.6, 162], [-369.6, 190], [-366, 190]]},
		{"kind": "gravel", "poly": [[-548, 40], [-528, 38], [-522, 48], [-526, 60], [-546, 60]]},
		{"kind": "gravel", "poly": [[-408, 38], [-384, 38], [-384, 48], [-408, 48]]},
	],

	"open": [[-394, 128, 52, 44], [-526, 128, 66, 56], [-556, 24, 40, 44], [-412, 26, 32, 28]],

	"props": [
		# ——— Le Cabanon : la cale, ses filets, ses barques.
		{"type": "fishing_nets", "x": -385.5, "y": 153.6, "rot": 8}, {"type": "piece", "model": "traps_0", "x": -381.6, "y": 152.4, "r": 0.6}, {"type": "piece", "model": "traps_1", "x": -388.4, "y": 157.2, "r": 0.6, "rot": 70},
		{"type": "fish_crates", "x": -372.4, "y": 152.6, "rot": 12}, {"type": "rope_coil", "x": -371.0, "y": 158.6}, {"type": "piece", "model": "buoys_0", "x": -376.6, "y": 152.0, "r": 0.5}, {"type": "piece", "model": "buoys_1", "x": -350.6, "y": 152.2, "r": 0.5, "rot": 40},
		{"type": "piece", "model": "anchor_0", "x": -390.6, "y": 152.4, "r": 0.7, "rot": -20}, {"type": "piece", "model": "cat_0", "x": -379.2, "y": 153.8, "rot": 30, "r": 0.0},
		{"type": "bollard", "x": -386, "y": 162.0}, {"type": "bollard", "x": -378, "y": 162.0}, {"type": "bollard", "x": -371.6, "y": 162.0},
		{"type": "piece", "model": "cv_kayak_0", "x": -358.6, "y": 156.2, "rot": 14, "color": "#e8574a", "r": 0.8}, {"type": "piece", "model": "cv_kayak_0", "x": -357.6, "y": 154.8, "rot": 9, "color": "#f0b63c", "r": 0.8}, {"type": "piece", "model": "cv_kayak_0", "x": -356.4, "y": 153.5, "rot": 6, "color": "#2f9aa0", "r": 0.8},
		{"type": "boat", "x": -376.4, "y": 165.0, "rot": 4, "size": 5.0, "color": "#3f7f9a"}, {"type": "boat", "x": -384.6, "y": 165.4, "rot": 176, "size": 4.6, "color": "#d2553f"}, {"type": "boat", "x": -362.8, "y": 177.0, "rot": 88, "size": 5.2, "color": "#e2ae3c"},
		{"type": "bench", "x": -354.4, "y": 151.2, "rot": 0}, {"type": "lamp", "x": -388.8, "y": 149.4}, {"type": "lamp", "x": -367.8, "y": 160.6}, {"type": "lamp", "x": -350.4, "y": 150.6},
		{"type": "piece", "model": "jar_bush_0", "x": -363.6, "y": 138.9, "r": 0.3, "flower": "#d8486a"}, {"type": "piece", "model": "jar_bush_2", "x": -372.0, "y": 137.6, "r": 0.3, "flower": "#e9c04a"}, {"type": "piece", "model": "citrus_0", "x": -355.6, "y": 140.2, "r": 0.3},
		{"type": "tree", "x": -347.4, "y": 140.0, "species": "tree_pine", "size": 1.15}, {"type": "tree", "x": -391.6, "y": 143.6, "species": "tree_pine", "size": 1.1}, {"type": "palm", "x": -346.6, "y": 154.6},
		{"type": "laundry", "x": -359.6, "y": 131.4, "rot": 0, "size": 3.0},
		{"type": "signpost", "x": -402.4, "y": 137.2, "rot": 0}, {"type": "signpost", "x": -451.8, "y": 103.4, "rot": 0},
		# ——— La crique cachée : serviettes, parasols, l'établi de la plongeuse, le matériel.
		{"type": "towel", "x": -505.4, "y": 142.6, "rot": 14, "color": "#d2553f"}, {"type": "towel", "x": -502.4, "y": 143.6, "rot": -8, "color": "#3f7f9a"}, {"type": "towel", "x": -487.4, "y": 143.4, "rot": 20, "color": "#e2ae3c"},
		{"type": "parasol", "x": -504.0, "y": 141.2, "color": "#e8574a"}, {"type": "parasol", "x": -489.4, "y": 141.8, "color": "#2f9aa0"},
		{"type": "piece", "model": "cv_table_0", "x": -475.4, "y": 144.8, "rot": -14, "r": 0.9}, {"type": "parasol", "x": -473.6, "y": 143.4, "color": "#f0d9a0"},
		{"type": "piece", "model": "cv_amphora_0", "x": -477.2, "y": 143.6, "r": 0.25, "size": 1.25}, {"type": "crates", "x": -472.6, "y": 145.6, "rot": 10},
		{"type": "piece", "model": "cv_kayak_0", "x": -510.4, "y": 146.4, "rot": 62, "color": "#7a5f96", "r": 0.8},
		{"type": "piece", "model": "r_rock_0", "x": -514.6, "y": 143.0, "r": 0.9, "size": 1.2}, {"type": "piece", "model": "r_rock_1", "x": -470.4, "y": 151.2, "r": 0.9, "size": 1.1},
		# ——— Les plongeoirs : trois mètres, six, neuf. (Leur place et leur cap : data/coves.gd.)
		{"type": "piece", "model": "cv_leap_0", "x": -397.4, "y": 233.6, "rot": -45, "r": 0.0}, {"type": "piece", "model": "cv_leap_1", "x": -409.5, "y": 252.5, "rot": -45, "r": 0.0}, {"type": "piece", "model": "cv_leap_2", "x": -432.0, "y": 264.7, "rot": 0, "r": 0.0},
		# ——— En mer : l'arche à l'entrée de la crique, l'aiguille, l'épave de la Belle-Meringue, la bouée des plongeurs.
		{"type": "piece", "model": "cv_arch_0", "x": -508.0, "y": 262.0, "r": 0.0, "level": -0.4}, {"type": "piece", "model": "", "x": -513.4, "y": 262.0, "r": 2.4}, {"type": "piece", "model": "", "x": -502.8, "y": 262.0, "r": 2.1},
		{"type": "piece", "model": "cv_stack_0", "x": -300.0, "y": 284.0, "r": 3.6, "level": -0.4}, {"type": "piece", "model": "cv_stack_0", "x": -574.0, "y": 292.0, "r": 4.2, "level": -0.6, "rot": 130, "size": 1.25},
		{"type": "piece", "model": "cv_wreck_0", "x": -488.0, "y": 219.0, "r": 0.0, "level": -2.0, "rot": 12},
		# ——— Là-haut : la Vigie de Mer, et le belvédère de la crête.
		{"type": "piece", "model": "cv_tower_0", "x": -542.0, "y": 38.0, "r": 4.0}, {"type": "bench", "x": -537.4, "y": 57.4, "rot": 0},
		{"type": "bench", "x": -401.2, "y": 43.4, "rot": 0}, {"type": "bench", "x": -391.4, "y": 43.4, "rot": 0},
		{"type": "flowerbed", "x": -406.4, "y": 43.0, "color": "#8e7aae"}, {"type": "flowerbed", "x": -386.0, "y": 43.0, "color": "#c4566a"},
		{"type": "tree", "x": -407.4, "y": 40.4, "species": "tree_pine", "size": 1.2}, {"type": "tree", "x": -384.6, "y": 40.4, "species": "tree_pine", "size": 1.3},
	],
	"buildings": [
		# Les cabanons des pêcheurs, le dos à la colline.
		{"id": "cabanon1", "x": -390.2, "y": 129.6, "w": 5.6, "h": 4.8, "height": 3.1, "color": "#e9b48a", "roof": "gable", "roof_color": "#c4774c", "door": "s"},
		{"id": "cabanon2", "x": -382.4, "y": 131.2, "w": 6.0, "h": 5.0, "height": 3.3, "color": "#f0dcb4", "roof": "gable", "roof_color": "#b96a42", "door": "s"},
		{"id": "cabanon3", "x": -370.6, "y": 132.4, "w": 6.2, "h": 5.0, "height": 3.1, "color": "#9fc4bd", "roof": "gable", "roof_color": "#cf8458", "door": "s"},
		{"id": "cabanon4", "x": -354.2, "y": 134.4, "w": 5.8, "h": 4.8, "height": 3.2, "color": "#e6c36e", "roof": "gable", "roof_color": "#c4774c", "door": "s"},
	],
}
