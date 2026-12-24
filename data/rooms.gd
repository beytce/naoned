extends RefCounted
## Intérieurs « maison de poupée » (étape 33 C). Affichage seulement : les meubles qui gênent le passage, les
## portes et les butins restent dans data/zones/, data/banks.gd et data/home.gd ; ici, l'allure de chaque lieu.

## Réglages d'une ambiance :
##   floor : motif (marble, chevron, cement, tomette, parquet, tiles) et ses couleurs (la 2e : damier) ;
##   wall : haut du mur ; stripe : rayures du papier peint ; wains, rail : lambris et moulures ("" : aucun) ;
##   paint : panneaux des comptoirs et tissus ; runner, rug : tapis ;
##   back : rayonnage adossé (rm_backshelf_…), island : rayonnages du milieu, cold : armoires froides ;
##   counter : modules du comptoir, le premier portant la caisse ; tops : ce qui est posé dessus ;
##   walls : ce qui pend aux murs, dans l'ordre, du mur du fond aux côtés ; light : couleur des lampes.
##   rock : la salle est une grotte, ses murs sont de la roche brute (modèles cv_wall_*), de cette clarté.
const THEMES := {
	"cave": {
		"floor": "sand", "tiles": ["#a99c84"], "wall": "#7d6f58", "wains": "", "rail": "#6e5a3e", "rock": 0.72,
		"paint": "#8a5631", "rug": "#8f3b32", "tops": [], "walls": [], "light": "#9db4dc", "key": 1.5,
		# Une pénombre bleue, une flaque de lumière chaude par lanterne, et l'eau qui éclaire la voûte.
		"lamps": [[22.4, 1.6, 1.7, "#ffb35c", 8.0, 1.9], [11.4, 9.4, 1.7, "#ffb35c", 6.5, 1.7], [12.8, 18.8, 1.7, "#ffb35c", 7.0, 1.7], [24.2, 11.3, 1.7, "#ffb35c", 7.0, 1.7],
			[6.6, 16.2, 1.7, "#ffb35c", 7.0, 1.7], [4.0, 4.6, 1.3, "#3fe6d2", 8.0, 1.8], [8.4, 5.8, 1.3, "#3fe6d2", 6.0, 1.1]],
		"zones": [[21.4, 0.3, 30.7, 6.8, "planks", ["#8a6a44"]]],
	},
	"club": {
		"floor": "parquet", "tiles": ["#3a3048"], "wall": "#3c2c52", "stripe": "#443260", "wains": "#241c30", "rail": "#2f8f92",
		"paint": "#8f3f74", "tops": [], "walls": ["w_mirror_0", "w_picture_3", "w_mirror_0", "w_picture_2"], "light": "#b98cff",
	},
	"bank": {
		"floor": "marble", "tiles": ["#e6dcc6", "#3f5a4a"], "wall": "#d9c79c", "stripe": "#d2bd8d", "wains": "#5a3420", "rail": "#a87443",
		"paint": "#24493a", "runner": "#5c2422", "tops": ["t_banker_0", "t_cash_0", "t_papers_0"],
		"walls": ["w_picture_2", "w_pilaster_0", "w_clock_0", "w_pilaster_0", "w_picture_0", "w_radiator_0", "w_picture_1"], "light": "#ffd59a",
	},
	"bank_grand": {
		"floor": "marble", "tiles": ["#eadfca", "#4a4238"], "wall": "#dcc9a4", "stripe": "#d3bd92", "wains": "#4a2a1c", "rail": "#c79a45",
		"paint": "#263655", "runner": "#2f3a5e", "tops": ["t_banker_0", "t_cash_0", "t_vase_0"],
		"walls": ["w_pilaster_0", "w_picture_0", "w_pilaster_0", "w_picture_2", "w_pilaster_0", "w_clock_0", "w_pilaster_0", "w_mirror_0"], "light": "#ffd59a",
	},
	"jewel": {
		"floor": "chevron", "tiles": ["#a9774a"], "wall": "#6e8a86", "wains": "#efe2c6", "rail": "#c79a45", "stripe": "#66827e",
		"paint": "#2f4f52", "runner": "", "rug": "#7a3b45", "back": "rm_jewel_0", "tops": ["t_vase_0", "t_lamp_0"],
		"walls": ["w_mirror_0", "w_picture_2", "w_clock_0", "w_picture_0"], "light": "#ffe0b0",
	},
	"grocery": {
		"floor": "cement", "tiles": ["#dccba6", "#8a4a34"], "wall": "#dfc28a", "wains": "#5d7a3c", "rail": "#efe2c6",
		"paint": "#5d7a3c", "island": ["rm_shelf_0", "rm_shelf_1"], "back": "rm_backshelf_1", "cold": "rm_fridge_0",
		"tops": ["t_basket_0", "t_scale_0", "t_jars_0"], "walls": ["w_shelf_0", "w_slate_0", "w_shelf_1", "w_picture_3", "w_clock_0"], "light": "#ffd08a",
	},
	"fish": {
		"floor": "tiles", "tiles": ["#e3ddc8", "#7fa3a6"], "wall": "#a9bfb6", "wains": "#e8e0c8", "rail": "#285a70",
		"paint": "#285a70", "island": ["rm_shelf_0"], "back": "rm_backshelf_1", "cold": "rm_fish_0",
		"tops": ["t_scale_0", "t_basket_0"], "walls": ["w_net_0", "w_ring_0", "w_slate_0", "w_picture_0", "w_clock_0"], "light": "#ffe2b8",
	},
	"ice": {
		"floor": "tiles", "tiles": ["#f0e4cc", "#d59a94"], "wall": "#e6c9b0", "stripe": "#efdcc4", "wains": "#7fa79c", "rail": "#f3e8d0",
		"paint": "#b8606a", "back": "rm_backshelf_1", "cold": "rm_fridge_0", "counter": ["rm_counter_0", "rm_ice_0"],
		"tops": ["t_jars_0"], "walls": ["w_slate_0", "w_picture_0", "w_clock_0", "w_picture_3"], "light": "#ffdcaa",
	},
	"guns": {
		"floor": "parquet", "tiles": ["#7f5535"], "wall": "#6b6a4e", "wains": "#4a2f20", "rail": "#8d6038",
		"paint": "#5a2f2a", "rug": "#6a2f2a", "tops": ["t_papers_0", "t_lamp_0"],
		"walls": ["w_target_0", "w_antlers_0", "w_shelf_3", "w_picture_1", "w_clock_0"], "light": "#ffc27a",
	},
	"police": {
		"floor": "tiles", "tiles": ["#d8ccb0", "#6f7f88"], "wall": "#cdbf9c", "wains": "#3f566a", "rail": "#8d6038",
		"paint": "#2f4358", "tops": ["t_typewriter_0", "t_papers_0", "t_banker_0"],
		"walls": ["w_board_0", "w_badge_0", "w_clock_0", "w_bookcase_0", "w_hooks_0", "w_radiator_0", "w_picture_2"], "light": "#ffdca6",
	},
	"clothes": {
		"floor": "chevron", "tiles": ["#b88552"], "wall": "#d9a98c", "stripe": "#e0b69a", "wains": "#7d3148", "rail": "#efe2c6",
		"paint": "#7d3148", "rug": "#8a3a4c", "back": "rm_backshelf_2", "tops": ["t_vase_0", "t_lamp_0"],
		"walls": ["w_mirror_0", "w_picture_2", "w_clock_0", "w_picture_1"], "light": "#ffdcb0",
	},
	"salon": {
		"floor": "tiles", "tiles": ["#eee3cc", "#5c4f74"], "wall": "#c9b2b8", "wains": "#54426e", "rail": "#c79a45",
		"paint": "#54426e", "tops": ["t_jars_0", "t_vase_0"],
		"walls": ["w_picture_3", "w_clock_0", "w_hooks_0", "w_picture_2"], "light": "#ffe0b4",
	},
	"bar": {
		"floor": "tomette", "tiles": ["#b5603c"], "wall": "#d8b06a", "wains": "#6a3f26", "rail": "#a87443",
		"paint": "#7c2f2a", "back": "rm_backshelf_0", "cold": "rm_fridge_0", "tops": ["t_coffee_0", "t_basket_0", "t_jars_0"],
		"walls": ["w_slate_0", "w_picture_3", "w_picture_1", "w_clock_0", "w_shelf_1"], "light": "#ffbf74",
	},
	"hall": {
		"floor": "marble", "tiles": ["#e4d8bd", "#6e4438"], "wall": "#d6bf90", "stripe": "#cdb381", "wains": "#5a3420", "rail": "#c79a45",
		"paint": "#7a2f2f", "rug": "#7a2a2c", "runner": "", "tops": ["t_vase_0", "t_papers_0"],
		"walls": ["w_picture_2", "w_pilaster_0", "w_picture_0", "w_pilaster_0", "w_clock_0", "w_bookcase_0", "w_board_0"], "light": "#ffd69c",
	},
	"villa": {
		"floor": "chevron", "tiles": ["#a9774a"], "wall": "#d9b98e", "stripe": "#d2af80", "wains": "#6a3f26", "rail": "#c79a45",
		"paint": "#8a3f34", "rug": "#8a3f34", "sofa": "#3f6b55", "tops": [],
		"walls": ["w_picture_2", "w_picture_0", "w_shelf_2", "w_mirror_0", "w_picture_1", "w_clock_0", "w_picture_3", "w_bookcase_0"], "light": "#ffcf94",
	},
	"home": {
		"floor": "parquet", "tiles": ["#a47546"], "wall": "#d8b588", "wains": "", "rail": "#efe2c6",
		"paint": "#a8553a", "rug": "#8a3f34", "tops": [],
		"walls": ["w_picture_0", "w_shelf_2", "w_hooks_0", "w_picture_3", "w_clock_0"], "light": "#ffc888",
	},
}

## Lieu → ambiance, et ce qui change pour lui.
const PLACES := {
	"laverie": {"theme": "ice", "tiles": ["#eef0e6", "#6fa3b8"], "wall": "#b9d3d0", "stripe": "#c6dcd8", "wains": "#f0e8d2", "rail": "#2f6480", "paint": "#2f6480",
		"counter": ["rm_counter_0"], "tops": ["t_basket_0"], "walls": ["w_slate_0", "w_clock_0", "w_picture_0", "w_hooks_0"]},
	"concession": {"theme": "hall", "tiles": ["#efe6d2", "#d9c4a0"], "wall": "#e8d3a4", "stripe": "#e2c994", "wains": "#b04a40", "rail": "#f3e8d0", "paint": "#b04a40",
		"rug": "#b04a40", "tops": ["t_papers_0", "t_vase_0"], "walls": ["w_picture_0", "w_clock_0", "w_picture_2", "w_slate_0", "w_picture_3", "w_board_0"]},
	"atelier": {"theme": "guns", "floor": "cement", "tiles": ["#cfc2a6", "#7a4f9a"], "wall": "#d9b77c", "wains": "#7a4f9a", "rail": "#efe2c6", "paint": "#7a4f9a",
		"rug": "#7a4f9a", "tops": ["t_papers_0", "t_jars_0"], "walls": ["w_board_0", "w_slate_0", "w_shelf_3", "w_clock_0"]},
	"nougat": {"theme": "grocery"},
	"sablee": {"theme": "grocery", "wains": "#a8603a", "paint": "#a8603a", "tiles": ["#dccba6", "#4a6a6e"]},
	"berlingot": {"theme": "grocery", "wains": "#7a3b45", "paint": "#7a3b45", "floor": "tomette", "tiles": ["#b8684a"]},
	"relais": {"theme": "grocery", "wall": "#f0dcb4", "wains": "#2f9aa0", "paint": "#e8574a", "rail": "#fff1d6", "tiles": ["#f0e4cc", "#e8574a"]},
	"poivre": {"theme": "guns"},
	"commissariat": {"theme": "police"},
	"bobine": {"theme": "clothes"},
	"salon": {"theme": "salon"},
	"sardine": {"theme": "fish"},
	"chamallow": {"theme": "ice"},
	"cigale": {"theme": "bar"},
	"mairie": {"theme": "hall"},
	"perle": {"theme": "jewel"},
	"coquillage": {"theme": "jewel", "wall": "#b8887a", "stripe": "#b07f71", "paint": "#3f7f8a"},
	"banque_mirabelle": {"theme": "bank_grand", "crest": true},
	"studio": {"theme": "home"},
	"bastide": {"theme": "villa", "wall": "#cfe0d2", "stripe": "#dbe8dc", "wains": "#efe6d2", "rail": "#c79a45", "tiles": ["#b5834f"], "paint": "#7a2f4a", "rug": "#7a2f4a", "sofa": "#5f8f7a", "light": "#ffdca0",
		"zones": [[23.6, 10.2, 35.7, 25.7, "tiles", ["#ece7da", "#a9b8b4"]], [22.6, 0.3, 35.7, 7.0, "tomette", ["#a4583c"]], [0.3, 7.3, 35.7, 9.9, "marble", ["#ece2cd", "#5f8f7a"]], [10.3, 0.3, 22.3, 7.0, "marble", ["#ece2cd", "#7a2f4a"]]]},
	"grand_hotel": {"theme": "villa", "floor": "marble", "tiles": ["#f0e4cc", "#4f97a0"], "wall": "#f0d9b4", "stripe": "#f5e2c2", "wains": "#fbf1dd", "rail": "#d6a13f", "paint": "#4f97a0", "rug": "#a8323f", "sofa": "#d9705a", "light": "#ffdca0",
		"zones": [[25.3, 4.7, 39.7, 25.7, "chevron", ["#7d3a45"]], [25.3, 0.3, 39.7, 4.4, "tiles", ["#d9d2c2", "#a9b0ac"]], [0.3, 12.3, 11.0, 25.7, "chevron", ["#9a6237"]],
			[0.3, 0.3, 11.0, 12.0, "tiles", ["#dff0ee", "#8fc7c9"]], [11.3, 0.3, 25.0, 9.3, "chevron", ["#c2935c"]]]},
	"poulpe": {"theme": "club"},
	"grotte": {"theme": "cave"},
	"villa_cedres": {"theme": "villa"},
	"villa_bellevue": {"theme": "villa", "floor": "marble", "tiles": ["#ece2cd", "#5b7f8c"], "wall": "#b9cdc8", "stripe": "#c6d8d3", "wains": "#efe6d2", "rail": "#2f5a78",
		"paint": "#2f5a78", "rug": "#c9a45c", "sofa": "#2f5a78", "light": "#ffe2b8"},
	"villa_lauriers": {"theme": "villa", "tiles": ["#94623a"], "wall": "#9db08a", "stripe": "#a8ba96", "wains": "#efe2c6", "rail": "#c79a45", "paint": "#a33f63", "rug": "#a33f63", "sofa": "#a33f63"},
}

## Demi-largeur au mur (m) des objets, et ce qu'ils demandent : « foot » touche le sol, « high » pend à hauteur
## d'yeux (rien de haut dessous), « wide » laisse passer un meuble bas.
const HANG := {
	"w_picture_0": [0.8, "high"], "w_picture_1": [0.55, "high"], "w_picture_2": [0.5, "high"], "w_picture_3": [0.5, "high"],
	"w_clock_0": [0.5, "high"], "w_slate_0": [0.55, "high"], "w_board_0": [0.9, "high"], "w_mirror_0": [0.5, "high"],
	"w_hooks_0": [0.65, "foot"], "w_net_0": [1.05, "high"], "w_ring_0": [0.45, "high"], "w_target_0": [0.45, "high"],
	"w_antlers_0": [0.6, "high"], "w_shelf_0": [0.8, "high"], "w_shelf_1": [0.8, "high"], "w_shelf_2": [0.8, "high"], "w_shelf_3": [0.8, "high"],
	"w_pilaster_0": [0.26, "foot"], "w_radiator_0": [0.65, "foot"], "w_bookcase_0": [0.68, "foot"], "w_badge_0": [0.5, "high"],
}
## Meubles plus hauts que le bas d'un tableau : rien ne pend au-dessus.
const TALL := ["washer", "fridge", "rack", "lockers", "wardrobe", "kitchen", "fitting", "bars", "barber_station"]


## L'ambiance complète d'un lieu (def : données de l'intérieur).
static func of(def: Dictionary) -> Dictionary:
	var place: Dictionary = PLACES.get(String(def.id), {})
	var name := String(place.get("theme", ""))
	if name == "":
		name = "bank" if def.get("heist", {}).get("kind", "") == "bank" else ("jewel" if def.has("heist") else "grocery")
	var out: Dictionary = THEMES[name].duplicate()
	out.merge(place, true)
	return out
