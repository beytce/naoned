extends RefCounted
## LES GRANDS LIEUX qui ne sont pas des banques (étape 41) : villas à cambrioler, bastide, grand hôtel et casino, boîte de
## nuit, gare… Comme les banques (data/halls.gd) : une façade à sa place dans la rue, une salle bien plus grande derrière.
##
## SHELLS : la façade. door : milieu de la porte sur le trottoir (carte du quartier : au tiers en ville, en mètres à la
##   campagne) ; w, h, height en mètres ; facade : « villa » (fenêtres à volets, perron), sinon devanture de boutique ;
##   free : elle ne glisse pas au bord d'une rue ; plan, flip : la salle de HALLS, retournée ou non.
## HALLS : la salle, porte en bas, en mètres : u vers l'est, v vers le sud. Meubles : [sorte, u0, v0, u1, v1, {réglages}].
##   spots : points nommés [u, v…] que lit la logique du lieu (retournés avec le plan).

const SHELLS := {
	"villa_cedres": {"district": "pralines", "name": "Villa des Cèdres", "door": [-58.0, -65.4], "w": 15.0, "h": 10.0, "door_at": 0.5,
		"height": 3.7, "facade": "villa", "plan": "villa_a", "color": "#ead2a4", "roof_color": "#7a4634"},
	"villa_bellevue": {"district": "pralines", "name": "Villa Bellevue", "door": [-23.0, -65.6], "w": 16.0, "h": 10.0, "door_at": 0.36,
		"height": 3.7, "facade": "villa", "plan": "villa_b", "color": "#f1e4cc", "roof_color": "#2f5a78"},
	"villa_lauriers": {"district": "pralines", "name": "Villa Les Lauriers", "door": [-5.4, -28.36], "w": 14.0, "h": 10.0, "door_at": 0.5,
		"height": 3.7, "facade": "villa", "plan": "villa_a", "flip": true, "free": true, "color": "#e8bfa0", "roof_color": "#5d7a3c"},
	# La bastide des Truffières : la grande maison, et l'aile des cuisines avec sa porte de service.
	"bastide": {"district": "campagne", "name": "Bastide des Truffières", "door": [-178.0, -859.0], "w": 20.0, "h": 11.0, "door_at": 0.5,
		"door_width": 1.6, "height": 3.9, "facade": "villa", "free": true, "plan": "bastide", "color": "#efdfba", "roof_color": "#5f8f7a"},
	"bastide_service": {"district": "campagne", "name": "Les cuisines de la bastide", "door": [-162.0, -860.0], "w": 9.0, "h": 8.0, "door_at": 0.61,
		"door_width": 1.2, "height": 3.3, "facade": "service", "free": true, "back_of": "bastide", "color": "#e2cda2", "roof_color": "#5f8f7a"},
	# Le porche du Grand Hôtel, devant le palace (bâtiment « g_hotel » de la Plage) ; derrière : hall, casino, bar, piscine, chambre.
	"grand_hotel": {"district": "plage", "name": "Grand Hôtel des Guimauves", "door": [-40.0, 24.97], "w": 9.4, "h": 4.7, "door_at": 0.5,
		"door_width": 2.0, "height": 3.9, "facade": "porch", "free": true, "plan": "grand_hotel", "color": "#f6e3c4", "roof_color": "#4f97a0"},
	# Le Poulpe : la boîte de nuit des docks, derrière l'entrepôt des Chapeaux-Melon.
	"poulpe": {"district": "quais", "name": "Le Poulpe", "door": [149.0, 49.4], "w": 13.0, "h": 9.0, "door_at": 0.5,
		"door_width": 1.8, "height": 4.8, "facade": "club", "plan": "poulpe", "color": "#54376b", "roof_color": "#2f8f92"},
	# La grotte des contrebandiers, au pied de la falaise de la crique cachée (positions en mètres réels : « metres »).
	"grotte": {"district": "calanques", "name": "Grotte du Mérou", "door": [-497.0, 134.4], "w": 5.0, "h": 3.4, "door_at": 0.5,
		"door_width": 2.2, "height": 2.6, "facade": "cave", "free": true, "plan": "grotte", "color": "#d8c7a4", "roof_color": "#cfbd9b"},
}

const HALLS := {
	# La grotte : la calanque souterraine et sa barque au nord-ouest, le coin du patron au nord-est, cinq piliers où se cacher,
	# des piles de marchandises contre les parois.
	"grotte": {
		"w": 31.0, "h": 22.0, "door_at": 0.5, "door_width": 2.0, "height": 4.6,
		"furniture": [
			["prop", 1.0, 0.9, 10.4, 9.7, {"model": "cv_basin_0"}],
			["prop", 12.6, 5.6, 14.6, 7.6, {"model": "cv_pillar_0"}], ["prop", 8.6, 12.2, 10.6, 14.2, {"model": "cv_pillar_0", "rot": 200.0}],
			["prop", 19.4, 8.6, 21.4, 10.6, {"model": "cv_pillar_0", "rot": 20.0}], ["prop", 18.6, 14.8, 20.6, 16.8, {"model": "cv_pillar_0", "rot": 140.0}],
			["prop", 25.2, 12.6, 27.2, 14.6, {"model": "cv_pillar_0", "rot": 250.0}],
			# La marchandise.
			["prop", 13.2, 1.0, 16.6, 1.9, {"model": "bs_crates_0"}], ["prop", 28.4, 8.6, 29.6, 10.2, {"model": "bs_barrel_0", "rot": 180.0}],
			["prop", 1.2, 12.4, 2.1, 15.8, {"model": "bs_crates_0", "rot": 0.0}], ["prop", 28.7, 15.4, 29.6, 18.8, {"model": "bs_crates_0", "rot": 180.0}],
			["prop", 22.6, 19.2, 26.0, 20.1, {"model": "bs_crates_0", "rot": 270.0}], ["prop", 3.6, 18.6, 5.1, 20.3, {"model": "bs_barrel_0"}],
			# Le coin du Mérou : sa table, son coffre, sa lampe.
			["prop", 23.8, 4.0, 26.2, 4.8, {"model": "hl_coffee_0"}], ["rug", 22.8, 1.6, 27.4, 5.6],
			["prop", 28.0, 1.2, 29.24, 2.0, {"model": "cv_chest_0"}],
			["prop", 22.2, 1.0, 22.7, 1.5, {"model": "cv_lantern_0"}], ["prop", 11.2, 9.0, 11.7, 9.5, {"model": "cv_lantern_0"}], ["prop", 12.6, 18.4, 13.1, 18.9, {"model": "cv_lantern_0"}],
			["prop", 24.0, 10.9, 24.5, 11.4, {"model": "cv_lantern_0"}], ["prop", 6.4, 15.8, 6.9, 16.3, {"model": "cv_lantern_0"}],
			["prop", 6.0, 10.5, 7.0, 11.4, {"model": "cv_spikes_0"}], ["prop", 17.0, 5.0, 18.0, 5.9, {"model": "cv_spikes_0"}], ["prop", 29.0, 12.2, 30.0, 13.1, {"model": "cv_spikes_0"}],
			["prop", 9.6, 19.6, 10.6, 20.5, {"model": "cv_spikes_0"}], ["prop", 1.4, 10.6, 2.4, 11.5, {"model": "cv_spikes_0"}],
		],
		"spots": {
			"chest": [28.62, 1.6], "chief": [25.0, 3.3], "nap": [27.6, 16.4],
			# Le patron compte ses billets, puis va voir la barque : c'est le moment pour la malle.
			"boss": [[25.0, 3.3, 15.0], [22.8, 7.4, 1.5], [17.4, 3.6, 0.3], [12.6, 4.3, 9.0], [18.4, 4.0, 0.3], [22.8, 7.4, 1.0]],
			# Caisses que l'on peut emporter, posées au bord de l'eau, contre l'est et au sud-ouest : [u, v].
			"crates": [[11.6, 3.2], [11.6, 4.3], [27.9, 11.2], [2.9, 13.4], [27.4, 18.4], [6.0, 18.6]],
			# Rondes : [u, v, pause]. Le jour, les deux premières seulement.
			"rounds": [
				[[11.6, 5.4, 3.0], [11.8, 11.0, 0.5], [4.0, 12.0, 3.0], [6.2, 14.6, 0.5], [11.8, 11.2, 0.5]],
				[[16.6, 12.4, 1.0], [23.0, 8.0, 3.0], [27.0, 7.4, 2.0], [23.4, 12.2, 0.5], [22.4, 17.4, 3.0]],
				[[14.6, 9.6, 2.0], [17.6, 3.4, 3.0], [21.0, 6.6, 1.0], [17.0, 11.4, 0.5]],
				[[4.6, 16.8, 3.0], [11.2, 16.6, 0.5], [16.4, 17.6, 2.0], [13.4, 13.6, 0.5]],
			],
		},
	},
	# Le Poulpe : le vestiaire en entrant, la piste au milieu, le DJ au fond, le bar à l'ouest, les banquettes autour.
	"poulpe": {
		"w": 30.0, "h": 22.0, "door_at": 0.5, "door_width": 1.8, "height": 4.6,
		"furniture": [
			["wall", 0.3, 16.6, 12.4, 16.9], ["wall", 17.6, 16.6, 29.7, 16.9],
			# Le vestiaire.
			["prop", 6.4, 17.3, 8.8, 17.9, {"model": "pl_coats_0"}], ["prop", 3.4, 17.3, 5.8, 17.9, {"model": "pl_coats_0"}], ["prop", 4.6, 19.6, 8.8, 20.35, {"model": "pl_bar_0"}],
			["prop", 19.6, 17.9, 22.5, 19.35, {"model": "pl_sofa_0"}], ["prop", 24.6, 17.9, 27.5, 19.35, {"model": "pl_sofa_0"}], ["plant", 28.9, 20.9, 29.5, 21.5], ["plant", 0.5, 20.9, 1.1, 21.5],
			# La cabine du DJ, ses enceintes, le néon au mur.
			["prop", 11.4, 0.35, 18.6, 0.55, {"model": "pl_mural_0"}], ["prop", 13.4, 2.1, 16.6, 3.0, {"model": "pl_booth_0"}],
			["prop", 9.9, 1.6, 11.0, 2.44, {"model": "pl_speaker_0"}], ["prop", 19.0, 1.6, 20.1, 2.44, {"model": "pl_speaker_0"}],
			["prop", 8.4, 14.6, 9.5, 15.44, {"model": "pl_speaker_0"}], ["prop", 20.5, 14.6, 21.6, 15.44, {"model": "pl_speaker_0"}],
			# Le bar.
			["prop", 1.4, 0.4, 5.6, 0.74, {"model": "pl_shelves_0"}], ["prop", 1.4, 2.6, 5.6, 3.35, {"model": "pl_bar_0"}],
			# Les banquettes.
			["prop", 23.6, 1.2, 26.5, 2.65, {"model": "pl_sofa_0"}], ["prop", 24.63, 2.75, 25.47, 3.59, {"model": "pl_table_0"}],
			["prop", 25.6, 6.6, 28.5, 8.05, {"model": "pl_sofa_0"}], ["prop", 26.63, 8.15, 27.47, 8.99, {"model": "pl_table_0"}],
			["prop", 23.6, 11.8, 26.5, 13.25, {"model": "pl_sofa_0"}], ["prop", 24.63, 13.35, 25.47, 14.19, {"model": "pl_table_0"}],
			["prop", 1.4, 7.6, 4.3, 9.05, {"model": "pl_sofa_0"}], ["prop", 2.43, 9.15, 3.27, 9.99, {"model": "pl_table_0"}],
			["prop", 2.6, 12.4, 5.5, 13.85, {"model": "pl_sofa_0"}], ["prop", 3.63, 13.95, 4.47, 14.79, {"model": "pl_table_0"}],
		],
		"spots": {
			"floor": [10.0, 5.0, 20.0, 13.0], "dj": [15.0, 1.45], "booth": [15.0, 2.55], "speakers": [[10.45, 2.02], [19.55, 2.02], [8.95, 15.02], [21.05, 15.02]],
			"bar_man": [3.5, 1.7], "drinkers": [[2.1, 3.95], [3.4, 3.95], [5.0, 3.95]], "coats": [6.7, 18.75],
			# Assis en arc sur les banquettes : [u, v, cap].
			"sofas": [[24.35, 2.15, 60.0], [25.75, 2.15, 120.0], [27.05, 7.05, 90.0], [25.05, 12.25, 90.0], [24.2, 12.7, 45.0], [2.05, 8.6, 55.0], [3.65, 8.6, 125.0], [4.05, 12.85, 90.0], [21.05, 18.35, 90.0]],
			"guards": [[12.9, 15.7], [18.6, 18.9]],
		},
	},
	# Une maison de famille : l'entrée au milieu, le salon d'un côté, la salle à manger de l'autre, les chambres au fond.
	"villa_a": {
		"w": 26.0, "h": 19.0, "door_at": 0.5, "door_width": 1.6, "height": 4.0,
		"furniture": [
			["wall", 0.3, 7.0, 6.4, 7.3], ["wall", 7.8, 7.0, 12.2, 7.3], ["wall", 13.8, 7.0, 18.8, 7.3], ["wall", 20.2, 7.0, 25.7, 7.3],
			["wall", 9.0, 0.3, 9.3, 7.0], ["wall", 16.7, 0.3, 17.0, 7.0],
			["wall", 0.3, 9.7, 3.6, 10.0], ["wall", 6.0, 9.7, 9.3, 10.0], ["wall", 9.3, 9.7, 9.6, 12.9], ["wall", 9.3, 15.5, 9.6, 18.7],
			["wall", 16.4, 9.7, 16.7, 12.9], ["wall", 16.4, 15.5, 16.7, 18.7], ["wall", 16.7, 9.7, 19.8, 10.0], ["wall", 22.2, 9.7, 25.7, 10.0],
			# La chambre.
			["bed", 1.7, 0.45, 3.3, 2.6], ["bed", 4.9, 0.45, 6.5, 2.6], ["prop", 3.85, 0.4, 4.35, 0.84, {"model": "vl_nightstand_0"}],
			["wardrobe", 7.4, 0.35, 8.6, 0.95], ["prop", 0.35, 4.2, 0.9, 5.5, {"model": "vl_dresser_0", "rot": 0.0}], ["rug", 2.2, 3.4, 6.4, 5.9],
			# Le bureau.
			["prop", 11.9, 0.35, 14.1, 0.85, {"model": "vl_dresser_0"}], ["desk", 11.6, 3.6, 13.6, 4.3], ["hl_chair", 12.35, 2.85, 12.85, 3.35],
			["safe", 15.6, 0.4, 16.3, 1.0], ["prop", 9.75, 0.35, 11.15, 0.83, {"model": "vl_cabinet_0"}], ["plant", 16.0, 6.2, 16.6, 6.8],
			# Le dressing et la baignoire.
			["prop", 17.7, 0.5, 19.4, 1.44, {"model": "vl_bath_0"}], ["prop", 20.6, 0.35, 21.9, 0.89, {"model": "vl_dresser_0"}],
			["wardrobe", 23.0, 0.35, 24.2, 0.95], ["plant", 24.9, 0.45, 25.5, 1.05], ["rug", 20.2, 2.4, 23.6, 5.2],
			# Le salon.
			["prop", 0.35, 12.6, 1.05, 14.5, {"model": "vl_fireplace_0", "rot": 0.0}], ["sofa", 4.6, 12.6, 5.5, 14.6, {"face": [-1, 0]}],
			["rug", 1.7, 12.2, 4.3, 15.0], ["prop", 6.4, 15.7, 7.95, 18.1, {"model": "vl_piano_0"}],
			["prop", 0.9, 10.05, 2.3, 10.53, {"model": "vl_cabinet_0"}], ["plant", 0.5, 17.9, 1.1, 18.5], ["prop", 7.0, 10.05, 8.3, 10.59, {"model": "vl_dresser_0"}],
			# La salle à manger et la cuisine.
			["prop", 19.9, 11.6, 22.2, 13.9, {"model": "vl_dining_0"}], ["prop", 17.1, 10.05, 18.4, 10.59, {"model": "vl_dresser_0"}],
			["prop", 23.6, 10.05, 25.0, 10.53, {"model": "vl_cabinet_0"}], ["prop", 19.6, 16.4, 21.8, 17.4, {"model": "vl_island_0"}],
			["kitchen", 25.05, 15.4, 25.7, 17.8, {"face": [-1, 0]}], ["fridge", 25.0, 13.9, 25.7, 14.9],
			# L'entrée.
			["prop", 9.65, 16.4, 10.2, 17.7, {"model": "vl_dresser_0", "rot": 0.0}], ["plant", 9.8, 10.2, 10.4, 10.8], ["plant", 15.6, 10.2, 16.2, 10.8],
			["rug", 11.6, 13.4, 14.4, 16.6],
		],
		"spots": {
			"keypad": [15.3, 17.6], "beds": [[1.7, 0.45, 3.3, 2.6], [4.9, 0.45, 6.5, 2.6]], "phone": [7.0, 5.6], "water": [24.4, 14.6], "safe": [15.95, 1.7], "painting": [13.0, 0.32], "bare": [[13.0, 0.95]],
			"creaks": [[7.1, 6.3], [4.8, 8.5], [13.0, 6.2], [19.5, 7.9], [7.6, 13.9]],
			"round": [[13.0, 8.5, 1.0], [5.0, 8.5, 0.5], [4.8, 11.2, 4.0], [4.8, 8.6, 0.0], [21.0, 8.6, 0.5], [21.0, 10.9, 4.0], [21.0, 8.6, 0.0]],
			# [objet, u, v, hauteur au-dessus du sol, valeur mini, maxi].
			"loot": [["lo_necklace_0", 4.1, 0.6, 0.56, 420, 640], ["lo_jewels_0", 0.6, 4.6, 0.89, 380, 560], ["lo_jewels_0", 21.0, 0.6, 0.89, 260, 420],
				["lo_vase_0", 7.4, 10.3, 0.89, 200, 340], ["lo_candles_0", 0.72, 13.1, 1.24, 220, 360], ["lo_silver_0", 17.5, 10.3, 0.89, 300, 460],
				["lo_bust_0", 12.4, 0.6, 0.89, 280, 460], ["lo_silver_0", 21.05, 13.1, 0.8, 260, 400], ["lo_candles_0", 9.92, 16.8, 0.89, 160, 260]],
		},
	},
	# Une villa moderne : un immense salon ouvert, trois pièces au fond, la salle à manger à l'est.
	"villa_b": {
		"w": 28.0, "h": 18.0, "door_at": 0.3, "door_width": 1.6, "height": 4.0,
		"furniture": [
			["wall", 0.3, 6.4, 4.0, 6.7], ["wall", 5.4, 6.4, 13.3, 6.7], ["wall", 14.7, 6.4, 22.0, 6.7], ["wall", 23.4, 6.4, 27.7, 6.7],
			["wall", 9.0, 0.3, 9.3, 6.4], ["wall", 18.7, 0.3, 19.0, 6.4], ["wall", 18.7, 6.7, 19.0, 9.4], ["wall", 18.7, 12.4, 19.0, 17.7],
			# La salle de bains.
			["prop", 1.0, 0.5, 2.7, 1.44, {"model": "vl_bath_0"}], ["prop", 4.2, 0.35, 5.5, 0.89, {"model": "vl_dresser_0"}], ["wardrobe", 6.9, 0.35, 8.1, 0.95], ["plant", 0.5, 5.4, 1.1, 6.0],
			# La chambre.
			["bed", 13.2, 0.45, 14.8, 2.6], ["prop", 12.3, 0.4, 12.8, 0.84, {"model": "vl_nightstand_0"}], ["prop", 15.2, 0.4, 15.7, 0.84, {"model": "vl_nightstand_0"}],
			["wardrobe", 17.0, 0.35, 18.2, 0.95], ["prop", 9.65, 0.35, 10.95, 0.89, {"model": "vl_dresser_0"}], ["rug", 11.6, 3.2, 16.4, 5.4],
			# Le bureau.
			["prop", 21.4, 0.35, 23.6, 0.85, {"model": "vl_dresser_0"}], ["desk", 21.6, 3.2, 23.6, 3.9], ["hl_chair", 22.35, 2.45, 22.85, 2.95],
			["safe", 26.6, 0.4, 27.3, 1.0], ["prop", 19.4, 0.35, 20.8, 0.83, {"model": "vl_cabinet_0"}], ["plant", 27.0, 5.6, 27.6, 6.2],
			# Le grand salon.
			["prop", 0.35, 9.6, 1.05, 11.5, {"model": "vl_fireplace_0", "rot": 0.0}], ["sofa", 4.4, 9.6, 5.3, 11.6, {"face": [-1, 0]}], ["rug", 1.6, 9.0, 4.2, 12.2],
			["prop", 13.2, 12.6, 14.75, 15.0, {"model": "vl_piano_0"}], ["prop", 9.6, 6.75, 11.0, 7.23, {"model": "vl_cabinet_0"}],
			["prop", 6.4, 6.75, 7.7, 7.29, {"model": "vl_dresser_0"}], ["prop", 16.2, 6.75, 17.5, 7.29, {"model": "vl_dresser_0"}],
			["plant", 17.8, 16.9, 18.4, 17.5], ["plant", 0.5, 16.9, 1.1, 17.5], ["prop", 16.6, 14.4, 17.4, 15.2, {"model": "hl_column_0"}], ["prop", 11.2, 9.8, 12.0, 10.6, {"model": "hl_column_0"}],
			# La salle à manger.
			["prop", 21.8, 9.4, 24.1, 11.7, {"model": "vl_dining_0"}], ["prop", 26.9, 9.0, 27.44, 10.3, {"model": "vl_dresser_0", "rot": 180.0}],
			["prop", 21.6, 14.8, 23.8, 15.8, {"model": "vl_island_0"}], ["kitchen", 27.05, 13.6, 27.7, 16.0, {"face": [-1, 0]}], ["fridge", 27.0, 12.0, 27.7, 13.0],
		],
		"spots": {
			"keypad": [10.7, 16.6], "beds": [[13.2, 0.45, 14.8, 2.6]], "phone": [16.6, 4.4], "water": [26.4, 12.6], "safe": [26.95, 1.7], "painting": [22.5, 0.32], "bare": [[22.5, 0.95]],
			"creaks": [[14.0, 5.7], [14.0, 8.4], [22.7, 7.6], [4.7, 5.6], [18.9, 10.9]],
			"round": [[8.4, 14.6, 1.0], [3.0, 13.4, 3.0], [8.6, 8.6, 2.0], [15.0, 10.6, 1.5], [20.2, 10.9, 0.0], [23.0, 13.2, 4.0], [22.7, 8.0, 0.5], [22.7, 5.4, 3.0], [20.2, 10.6, 0.0], [15.0, 11.4, 0.0]],
			"loot": [["lo_necklace_0", 15.45, 0.6, 0.56, 480, 720], ["lo_jewels_0", 10.3, 0.6, 0.89, 380, 560], ["lo_jewels_0", 4.85, 0.6, 0.89, 260, 420],
				["lo_vase_0", 7.05, 7.0, 0.89, 240, 380], ["lo_bust_0", 16.85, 7.0, 0.89, 320, 520], ["lo_candles_0", 0.72, 10.1, 1.24, 220, 360],
				["lo_silver_0", 27.17, 9.6, 0.89, 320, 480], ["lo_silver_0", 22.95, 10.9, 0.8, 260, 400], ["lo_vase_0", 21.9, 0.6, 0.86, 260, 420]],
		},
	},
	# Le Grand Hôtel : le hall au milieu, la salle de jeu à l'est (et la salle des comptes derrière la caisse), le bar à
	# l'ouest, la piscine d'hiver et la chambre douze au fond.
	"grand_hotel": {
		"w": 40.0, "h": 26.0, "door_at": 0.45, "door_width": 2.2, "height": 4.4,
		"furniture": [
			["wall", 0.3, 12.0, 8.4, 12.3], ["wall", 10.4, 12.0, 12.4, 12.3], ["wall", 13.8, 12.0, 25.3, 12.3],
			["wall", 11.0, 12.3, 11.3, 16.4], ["wall", 11.0, 20.6, 11.3, 25.7], ["wall", 25.0, 0.3, 25.3, 16.4], ["wall", 25.0, 20.6, 25.3, 25.7],
			["wall", 25.3, 4.4, 31.0, 4.7], ["wall", 34.2, 4.4, 36.4, 4.7], ["wall", 37.8, 4.4, 39.7, 4.7], ["staff_door", 36.4, 4.4, 37.8, 4.7],
			["wall", 11.0, 0.3, 11.3, 9.6], ["wall", 11.0, 9.3, 16.0, 9.6], ["wall", 17.4, 9.3, 25.0, 9.6], ["tech_door", 16.0, 9.3, 17.4, 9.6],
			# Le hall.
			["prop", 15.9, 13.4, 20.1, 14.3, {"model": "gh_reception_0"}], ["prop", 16.4, 12.3, 19.6, 12.55, {"model": "gh_keys_0"}],
			["prop", 21.7, 12.3, 23.6, 12.5, {"model": "gh_lift_0"}],
			["prop", 12.0, 13.0, 12.8, 13.8, {"model": "hl_column_0"}], ["prop", 24.0, 13.0, 24.8, 13.8, {"model": "hl_column_0"}],
			["prop", 21.6, 21.4, 22.6, 22.4, {"model": "gh_armchair_0", "rot": 0.0}], ["prop", 23.9, 21.4, 24.9, 22.4, {"model": "gh_armchair_0", "rot": 180.0}],
			["prop", 22.85, 21.5, 23.65, 22.3, {"model": "gm_stand_0"}], ["prop", 12.0, 16.0, 13.0, 17.0, {"model": "gh_armchair_0", "rot": 0.0, "tint": "#4f97a0"}],
			["rug", 15.0, 16.2, 21.0, 24.4], ["plant", 11.5, 24.9, 12.1, 25.5], ["plant", 24.2, 24.9, 24.8, 25.5], ["plant", 14.6, 12.6, 15.2, 13.2],
			# Le bar.
			["run", 1.6, 14.4, 7.6, 15.1, {"model": "gh_bar_0"}], ["prop", 1.6, 12.3, 4.6, 12.75, {"model": "gh_barback_0"}], ["prop", 4.6, 12.3, 7.6, 12.75, {"model": "gh_barback_0"}],
			["prop", 1.0, 20.6, 2.55, 23.0, {"model": "vl_piano_0"}], ["prop", 5.4, 18.4, 6.28, 19.28, {"model": "gm_stand_0"}], ["prop", 7.4, 22.0, 8.28, 22.88, {"model": "gm_stand_0"}],
			["prop", 4.3, 18.3, 5.3, 19.3, {"model": "gh_armchair_0", "rot": 0.0, "tint": "#8d2b45"}], ["prop", 6.4, 18.3, 7.4, 19.3, {"model": "gh_armchair_0", "rot": 180.0, "tint": "#8d2b45"}],
			["prop", 6.3, 22.0, 7.3, 23.0, {"model": "gh_armchair_0", "rot": 0.0, "tint": "#c79a45"}], ["prop", 8.4, 22.0, 9.4, 23.0, {"model": "gh_armchair_0", "rot": 180.0, "tint": "#c79a45"}],
			["rug", 4.0, 17.4, 8.0, 20.4], ["plant", 0.5, 24.9, 1.1, 25.5], ["plant", 10.2, 24.9, 10.8, 25.5],
			# La piscine d'hiver.
			["prop", 1.6, 2.6, 8.6, 7.8, {"model": "gh_pool_0"}], ["plant", 0.5, 0.5, 1.3, 1.3], ["plant", 10.0, 0.5, 10.8, 1.3], ["plant", 0.5, 10.9, 1.3, 11.7],
			["prop", 9.3, 3.0, 10.2, 5.0, {"model": "gh_lounger_0"}], ["prop", 9.3, 6.0, 10.2, 8.0, {"model": "gh_lounger_0"}],
			# La chambre douze.
			["bed", 19.2, 0.45, 21.0, 2.8], ["prop", 18.5, 0.4, 19.0, 0.84, {"model": "vl_nightstand_0"}], ["prop", 21.3, 0.4, 21.8, 0.84, {"model": "vl_nightstand_0"}],
			["wardrobe", 23.2, 0.35, 24.4, 0.95], ["prop", 11.8, 0.5, 13.5, 1.44, {"model": "vl_bath_0"}], ["prop", 14.4, 0.35, 15.7, 0.89, {"model": "vl_dresser_0"}],
			["sofa", 12.0, 5.4, 12.9, 7.4, {"face": [1, 0]}], ["rug", 17.4, 3.4, 22.8, 6.6], ["plant", 24.2, 8.5, 24.8, 9.1], ["prop", 22.9, 8.65, 24.0, 9.2, {"model": "vl_cabinet_0", "rot": 270.0}],
			# La salle de jeu : deux rangées de machines, deux roulettes, deux tables de vingt-et-un, la caisse.
			["prop", 25.7, 4.75, 26.6, 5.5, {"model": "cs_slot_0", "tint": "#c4414f"}], ["prop", 26.65, 4.75, 27.55, 5.5, {"model": "cs_slot_0", "tint": "#2f6fa0"}],
			["prop", 27.6, 4.75, 28.5, 5.5, {"model": "cs_slot_0", "tint": "#3f8f6a"}], ["prop", 28.55, 4.75, 29.45, 5.5, {"model": "cs_slot_0", "tint": "#d08a35"}],
			["prop", 29.5, 4.75, 30.4, 5.5, {"model": "cs_slot_0", "tint": "#7a4a9a"}],
			["prop", 26.2, 9.6, 27.1, 10.35, {"model": "cs_slot_0", "tint": "#2f6fa0"}], ["prop", 27.15, 9.6, 28.05, 10.35, {"model": "cs_slot_0", "tint": "#d08a35"}],
			["prop", 28.1, 9.6, 29.0, 10.35, {"model": "cs_slot_0", "tint": "#c4414f"}], ["prop", 29.05, 9.6, 29.95, 10.35, {"model": "cs_slot_0", "tint": "#7a4a9a"}],
			["prop", 30.0, 9.6, 30.9, 10.35, {"model": "cs_slot_0", "tint": "#3f8f6a"}],
			["prop", 25.91, 5.74, 26.39, 6.22, {"model": "cs_stool_0"}], ["prop", 26.86, 5.74, 27.34, 6.22, {"model": "cs_stool_0"}], ["prop", 27.81, 5.74, 28.29, 6.22, {"model": "cs_stool_0"}], ["prop", 28.76, 5.74, 29.24, 6.22, {"model": "cs_stool_0"}], ["prop", 29.71, 5.74, 30.19, 6.22, {"model": "cs_stool_0"}],
			["prop", 26.41, 10.60, 26.89, 11.08, {"model": "cs_stool_0"}], ["prop", 27.36, 10.60, 27.84, 11.08, {"model": "cs_stool_0"}], ["prop", 28.31, 10.60, 28.79, 11.08, {"model": "cs_stool_0"}], ["prop", 29.26, 10.60, 29.74, 11.08, {"model": "cs_stool_0"}], ["prop", 30.21, 10.60, 30.69, 11.08, {"model": "cs_stool_0"}],
			["prop", 31.0, 4.05, 34.2, 4.85, {"model": "cs_cage_0"}],
			["prop", 34.2, 9.6, 37.4, 11.1, {"model": "cs_roulette_0"}], ["prop", 29.0, 14.3, 32.2, 15.8, {"model": "cs_roulette_0"}],
			["prop", 28.1, 20.9, 30.82, 22.6, {"model": "cs_cards_0"}], ["prop", 35.0, 17.1, 37.72, 18.8, {"model": "cs_cards_0"}],
			["prop", 38.8, 5.0, 39.6, 5.8, {"model": "hl_column_0"}], ["plant", 39.0, 24.9, 39.6, 25.5], ["plant", 25.5, 24.9, 26.1, 25.5], ["plant", 39.0, 14.0, 39.6, 14.6],
			["rug", 33.4, 8.4, 38.4, 12.8], ["rug", 34.2, 16.2, 38.6, 20.0],
			# La salle des comptes.
			["safe", 38.7, 0.5, 39.4, 1.1], ["prop", 25.7, 0.4, 28.1, 0.9, {"model": "hl_cabinet_0"}], ["desk", 30.0, 1.4, 32.0, 2.1],
		],
		"spots": {
			"concierge": [18.0, 12.95], "desk": [18.0, 15.0], "key": [16.7, 10.4], "bed": [19.2, 0.45, 21.0, 2.8], "porter": [14.9, 23.4], "door_in": [19.6, 24.2],
			# Machines : milieu de la caisse, au sol.
			"slots": [[26.15, 5.12], [27.1, 5.12], [28.05, 5.12], [29.0, 5.12], [29.95, 5.12], [26.65, 9.98], [27.6, 9.98], [28.55, 9.98], [29.5, 9.98], [30.45, 9.98]],
			"players": [0, 3, 5, 8],
			# Tables : milieu, croupier, joueur, badauds [u, v].
			"roulettes": [[35.8, 10.35], [30.6, 15.05]], "roulette_men": [[36.4, 8.8], [31.2, 13.5]], "roulette_you": [[38.1, 10.5], [32.9, 15.2]],
			"roulette_fans": [[33.4, 10.5], [36.9, 11.95], [28.3, 15.4]],
			"cards": [[29.46, 21.75], [36.36, 17.95]], "card_men": [[29.46, 20.75], [36.36, 16.95]], "card_you": [[31.0, 22.7], [37.9, 18.9]],
			"card_fans": [[28.1, 22.9], [34.8, 19.1]],
			"bar_man": [4.6, 13.6], "drinkers": [[2.6, 15.85], [5.6, 15.85], [6.6, 15.85]], "pianist": [2.95, 21.8],
			"lounge": [[5.0, 18.85, 0.0], [6.85, 18.85, 180.0], [6.95, 22.5, 0.0]], "hall": [[22.2, 21.9, 0.0], [24.3, 21.9, 180.0]],
			"guard_a": [34.9, 6.0], "guard_b": [26.2, 21.6], "swimmer": [9.6, 9.4],
		},
		"keeper": {"at": [32.6, 3.3], "facing": 90, "name": "Madame Tirelire", "greeting": "Jetons, monnaie, regrets : c'est ici.",
			"look": {"skin": "#d9a47c", "shirt": "#f2ece0", "coat": "#5a2434", "pants": "#26232c", "hair": "#2f2430", "hair_style": "bun", "outfit": "vest", "tie": "#c9a13f", "glasses": "round", "lips": "#a8404a", "scale": 0.98}},
		"robbery": {"cash_min": 1400, "cash_max": 2300, "alarm": 2.5, "time": 9.0, "crime": "casino"},
	},
	# La bastide des Truffières, un soir de réception.
	"bastide": {
		"w": 36.0, "h": 26.0, "door_at": 0.32, "door_width": 1.8, "height": 4.2,
		"furniture": [
			["wall", 0.3, 7.0, 5.0, 7.3], ["wall", 6.4, 7.0, 15.0, 7.3], ["wall", 16.8, 7.0, 29.4, 7.3], ["wall", 31.0, 7.0, 35.7, 7.3],
			["wall", 0.3, 9.9, 7.0, 10.2], ["wall", 8.4, 9.9, 26.5, 10.2], ["wall", 28.1, 9.9, 35.7, 10.2],
			["wall", 23.3, 10.2, 23.6, 15.8], ["wall", 23.3, 18.2, 23.6, 25.7], ["wall", 10.0, 0.3, 10.3, 7.0], ["wall", 22.3, 0.3, 22.6, 7.0],
			["staff_door", 5.0, 7.0, 6.4, 7.3], ["tech_door", 29.4, 7.0, 31.0, 7.3], ["exit_b", 30.4, 25.7, 31.6, 26.0],
			# Le bureau de Monsieur de Saint-Praliné.
			["desk", 4.6, 2.9, 6.8, 3.7], ["hl_chair", 5.45, 2.1, 5.95, 2.6], ["prop", 1.0, 0.35, 2.4, 0.83, {"model": "vl_cabinet_0"}], ["safe", 9.2, 0.4, 9.9, 1.0],
			["prop", 0.35, 2.6, 1.05, 4.5, {"model": "vl_fireplace_0", "rot": 0.0}], ["rug", 3.6, 4.2, 7.8, 6.4], ["plant", 9.3, 6.2, 9.9, 6.8],
			# La galerie.
			["prop", 12.0, 3.0, 12.8, 3.8, {"model": "gm_plinth_0"}], ["prop", 19.0, 3.0, 19.8, 3.8, {"model": "gm_plinth_0"}], ["prop", 10.4, 0.35, 11.8, 0.83, {"model": "vl_cabinet_0"}],
			["prop", 20.7, 0.35, 22.1, 0.83, {"model": "vl_cabinet_0"}], ["sofa", 15.0, 3.2, 17.0, 4.1], ["rug", 13.8, 2.2, 18.2, 5.4],
			# La cave.
			["prop", 23.0, 0.5, 24.5, 2.16, {"model": "bs_barrel_0"}], ["prop", 24.8, 0.5, 26.3, 2.16, {"model": "bs_barrel_0"}], ["prop", 26.6, 0.5, 28.1, 2.16, {"model": "bs_barrel_0"}],
			["prop", 22.65, 3.2, 23.05, 5.25, {"model": "bs_rack_0", "rot": 0.0}], ["prop", 24.8, 5.4, 26.5, 6.1, {"model": "bs_crates_0"}], ["prop", 33.9, 5.9, 35.6, 6.6, {"model": "bs_crates_0"}],
			["prop", 29.0, 0.35, 31.05, 0.75, {"model": "bs_rack_0"}], ["prop", 33.5, 0.35, 35.55, 0.75, {"model": "bs_rack_0"}], ["prop", 32.0, 2.4, 32.72, 3.12, {"model": "gm_plinth_0"}],
			# Le couloir du personnel.
			["prop", 11.0, 7.35, 12.3, 7.89, {"model": "vl_dresser_0"}], ["prop", 20.4, 7.35, 21.7, 7.89, {"model": "vl_dresser_0"}], ["plant", 0.5, 8.3, 1.1, 8.9], ["plant", 34.9, 8.3, 35.5, 8.9],
			# Le salon.
			["prop", 11.4, 10.35, 14.44, 11.29, {"model": "bs_buffet_0"}], ["prop", 1.0, 20.6, 2.55, 23.0, {"model": "vl_piano_0"}],
			["prop", 0.35, 14.2, 1.05, 16.1, {"model": "vl_fireplace_0", "rot": 0.0}], ["sofa", 3.6, 14.2, 4.5, 16.2, {"face": [-1, 0]}], ["rug", 8.6, 15.4, 14.8, 20.0],
			["prop", 6.0, 11.9, 6.88, 12.78, {"model": "gm_stand_0"}], ["prop", 6.2, 19.0, 7.08, 19.88, {"model": "gm_stand_0"}], ["prop", 17.2, 12.6, 18.08, 13.48, {"model": "gm_stand_0"}],
			["prop", 19.6, 18.8, 20.48, 19.68, {"model": "gm_stand_0"}], ["prop", 16.2, 22.4, 17.08, 23.28, {"model": "gm_stand_0"}],
			["prop", 0.4, 10.4, 1.2, 11.2, {"model": "hl_column_0"}], ["prop", 22.4, 10.4, 23.2, 11.2, {"model": "hl_column_0"}], ["plant", 0.5, 24.9, 1.1, 25.5], ["plant", 22.5, 24.9, 23.1, 25.5],
			# Les cuisines.
			["prop", 30.6, 10.35, 33.04, 11.35, {"model": "gm_stove_0"}], ["prop", 29.0, 14.4, 31.24, 15.38, {"model": "vl_island_0"}], ["prop", 25.2, 20.4, 27.46, 21.16, {"model": "gm_pass_0"}],
			["prop", 31.0, 18.6, 33.26, 19.36, {"model": "gm_pass_0"}], ["fridge", 35.0, 12.6, 35.7, 14.6], ["kitchen", 35.05, 15.4, 35.7, 17.8, {"face": [-1, 0]}],
			["prop", 33.9, 24.8, 35.6, 25.5, {"model": "bs_crates_0"}], ["prop", 23.65, 11.6, 24.05, 13.65, {"model": "bs_rack_0", "rot": 0.0}],
		],
		"spots": {
			"service": [31.0, 24.4], "pass": [26.3, 19.9], "chef": [31.8, 12.0], "commis": [30.1, 16.0], "desk": [5.7, 4.3], "book": [5.5, 3.3], "bell": [32.36, 2.76], "plinth": [32.36, 3.75],
			"cash": [[34.7, 5.4], [25.6, 4.9]], "study_door": [5.7, 7.9], "cellar_door": [30.2, 7.9], "study_in": [5.7, 6.4], "pad": [31.35, 7.32], "painting": [16.0, 0.32], "bare": [[16.0, 0.95]],
			"busts": [[12.4, 3.4], [19.4, 3.4]],
			"host": [[15.6, 14.6], [9.4, 13.4], [5.2, 17.6], [18.4, 16.4]],
			"dance": [[10.4, 16.8], [12.8, 18.2]],
			"guests": [[5.4, 13.2, 6.4, 12.3], [7.4, 13.0, 6.4, 12.3], [5.6, 18.4, 6.6, 19.4], [7.7, 19.9, 6.6, 19.4], [16.6, 12.2, 17.6, 13.0], [18.6, 13.6, 17.6, 13.0],
				[19.1, 20.1, 20.0, 19.2], [21.0, 18.7, 20.0, 19.2], [15.7, 23.5, 16.6, 22.8], [17.6, 22.3, 16.6, 22.8], [12.4, 12.1, 12.4, 11.0], [4.6, 22.2, 1.8, 21.8]],
			"pianist": [2.95, 21.8],
			"guard_a": [[7.7, 8.8, 3.0], [16.0, 8.6, 2.5], [16.0, 5.8, 3.5], [16.0, 8.6, 0.5], [7.7, 8.6, 2.0], [2.6, 8.6, 2.5]],
			"guard_b": [[33.2, 8.6, 2.5], [27.3, 8.6, 1.0], [12.0, 8.6, 3.0], [20.5, 8.6, 1.0]],
			"porter": [13.2, 24.6],
			"waiters": [[[26.3, 19.8, 2.5], [21.4, 16.8, 1.0], [15.2, 20.6, 3.0], [8.6, 21.6, 2.5], [21.6, 17.4, 0.5]], [[28.4, 20.0, 3.0], [21.8, 14.6, 1.5], [9.6, 14.2, 3.0], [14.8, 15.2, 2.0], [22.0, 16.6, 0.5]]],
		},
	},
}


## Là où l'on va dans la bastide, en mètres depuis le coin nord-ouest de la salle : le salon et ses invités au sud, les
## cuisines à l'est, le couloir du personnel, puis le bureau, la galerie et la cave au nord.
static func interiors_for(district: String) -> Array:
	var out := []
	for id: String in SHELLS:
		if SHELLS[id].district == district:
			out.append(shell(id))
	return out


## La façade, dans sa rue.
static func shell(id: String) -> Dictionary:
	var k: Dictionary = SHELLS[id]
	var x: float = snappedf(float(k.door[0]) - float(k.w) * float(k.door_at), 0.01)
	var y: float = snappedf(float(k.door[1]) - float(k.h), 0.01)
	var dw: float = k.get("door_width", 1.3)
	var dx: float = x + float(k.w) * float(k.door_at)
	var out := {
		"id": id, "name": k.name, "shell": true, "hall": k.get("back_of", id),
		"x": x, "y": y, "w": k.w, "h": k.h, "height": k.height, "color": k.color, "roof_color": k.roof_color,
		"door": {"side": "s", "at": k.door_at, "width": dw}, "hours": k.get("hours", []),
		"furniture": [{"kind": "gate", "x": snappedf(dx - dw / 2.0, 0.01), "y": snappedf(y + float(k.h) - 0.3, 0.01), "w": dw, "h": 0.3}],
	}
	if out.hours.is_empty():
		out.erase("hours")
	for key: String in ["sign", "facade"]:
		if k.has(key):
			out[key] = k[key]
	if k.has("back_of"):
		out.service = true
	if k.get("facade", "") in ["villa", "service"] or k.get("wood", false):
		out.wood_door = true
	if k.get("free", false):
		out.on_square = true
	return out


## La salle derrière la façade s, posée au point at.
static func hall(s: Dictionary, at: Vector2) -> Dictionary:
	var k: Dictionary = SHELLS[String(s.hall)]
	var plan: Dictionary = HALLS[String(k.plan)]
	var w: float = plan.w
	var flip := w if k.get("flip", false) else 0.0
	var dw: float = plan.door_width
	var door_at: float = 1.0 - float(plan.door_at) if flip > 0.0 else float(plan.door_at)
	var furniture: Array = load("res://data/halls.gd").furniture(plan.furniture, at, flip)
	furniture.append({"kind": "exit", "x": at.x + w * door_at - dw / 2.0, "y": at.y + float(plan.h) - 0.3, "w": dw, "h": 0.3})
	var out := {
		"id": s.id, "name": s.name, "hall": s.hall, "x": at.x, "y": at.y, "w": w, "h": plan.h, "height": plan.height,
		"color": s.color, "roof_color": s.roof_color, "door": {"side": "s", "at": door_at, "width": dw}, "furniture": furniture,
		"spots": spots(plan.get("spots", {}), flip), "plan": k.plan,
	}
	for key: String in ["hours", "sign", "wood_door"]:
		if s.has(key):
			out[key] = s[key]
	if plan.has("robbery"):
		out.robbery = plan.robbery
	if plan.has("keeper"):
		out.keeper = (plan.keeper as Dictionary).duplicate(true)
		out.keeper.x = at.x + (w - float(plan.keeper.at[0]) if flip > 0.0 else float(plan.keeper.at[0]))
		out.keeper.y = at.y + float(plan.keeper.at[1])
	return out


## Les points nommés d'un plan, retournés avec lui (rectangles de quatre nombres : lits).
static func spots(list: Dictionary, flip: float) -> Dictionary:
	var out := {}
	for key: String in list:
		out[key] = _turned(list[key], flip, key)
	return out


static func _turned(v: Variant, flip: float, key: String) -> Variant:
	if flip <= 0.0 or not v is Array or (v as Array).is_empty():
		return v
	var a: Array = v
	if a[0] is Array:
		return a.map(func(q: Variant) -> Variant: return _turned(q, flip, key))
	var b := a.duplicate()
	if b[0] is String:
		b[1] = flip - float(b[1])
	elif key == "beds":
		b[0] = flip - float(a[2])
		b[2] = flip - float(a[0])
	else:
		b[0] = flip - float(b[0])
	return b
