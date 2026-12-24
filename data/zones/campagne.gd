## Val-Réglisse : la campagne au nord de la ville (étape 23). Une nationale bordée de platanes fait le
## tour ; à l'intérieur, vignes, oliviers, blé, tournesols, lavande et un village perché
## (data/zones/village.gd) ; au nord-ouest, le bois privé du Domaine des Truffières.
##
## Tout est écrit en MÈTRES RÉELS (« metres »), contrairement aux quartiers de la ville.
## « terroirs » : zones de culture découpées en parcelles par scripts/world/rural_fill.gd ;
## « woods_at » : bois ; ce qui reste est de la garrigue. « fields » : parcelles dessinées à la main.

const ZONE := {
	"id": "campagne",
	"name": "Val-Réglisse",
	"metres": true,
	"rural": true,
	"style": "campagne",
	"area": {"x": -432, "y": -1296, "w": 1440, "h": 1056},
	# Beaucoup moins de monde qu'en ville (part des passants et des voitures autour du joueur).
	"people": 0.1,
	"cars_near": 0.6,

	"relief": {
		"hills": [
			# La crête calcaire qui ferme la vallée au nord.
			{"x": -330, "y": -1330, "top": 52.0, "flat": 30, "radius": 150, "scale": [1.5, 1.0]},
			{"x": -80, "y": -1345, "top": 60.0, "flat": 30, "radius": 165, "scale": [1.5, 1.0]},
			{"x": 170, "y": -1350, "top": 56.0, "flat": 30, "radius": 160, "scale": [1.5, 1.0]},
			{"x": 430, "y": -1345, "top": 64.0, "flat": 30, "radius": 165, "scale": [1.5, 1.0]},
			{"x": 690, "y": -1330, "top": 58.0, "flat": 30, "radius": 175, "scale": [1.5, 1.0]},
			{"x": 930, "y": -1310, "top": 50.0, "flat": 30, "radius": 170, "scale": [1.3, 1.0]},
			# Le piton du village.
			{"x": 235, "y": -706, "top": 30.0, "flat": 46, "radius": 178},
			# Les coteaux de vigne, le bois des truffes, le plateau des lavandes, la colline du moulin.
			{"x": -120, "y": -455, "top": 11.0, "flat": 20, "radius": 150, "scale": [1.3, 0.9]},
			{"x": -190, "y": -860, "top": 17.0, "flat": 30, "radius": 170},
			{"x": 270, "y": -950, "top": 13.0, "flat": 70, "radius": 150, "scale": [1.7, 0.9]},
			{"x": 735, "y": -835, "top": 24.0, "flat": 14, "radius": 150},
			{"x": 640, "y": -440, "top": 7.0, "flat": 30, "radius": 150, "scale": [1.3, 1.0]},
			{"x": 60, "y": -290, "top": 6.0, "flat": 10, "radius": 90, "scale": [1.6, 0.7]},
		],
		"rolling": [
			{"rect": [-432, -1296, 1440, 1056], "amp": 5.0, "size": 170.0, "fade": 45.0, "seed": 31},
		],
		# Les côtes, à l'ouest et à l'est : la mer entre par des calanques.
		"water": [
			{"edge": "rock", "poly": [[-440, -232], [-244, -232], [-248, -262], [-275, -292], [-322, -318], [-352, -366], [-388, -410], [-372, -480],
				[-398, -540], [-376, -620], [-391, -700], [-370, -790], [-396, -880], [-377, -980], [-402, -1080], [-388, -1180], [-404, -1304], [-440, -1304]]},
			{"edge": "rock", "poly": [[1016, -232], [864, -232], [872, -262], [905, -290], [928, -350], [952, -420], [940, -500], [968, -580], [950, -670],
				[974, -760], [952, -850], [972, -960], [955, -1060], [978, -1160], [966, -1304], [1016, -1304]]},
		],
		"flats": [
			# Le remblai du passage à niveau et de la halte de Calisson : la route descend du village sans marche.
			{"rect": [379, -651, 18, 18], "h": 8.7, "blend": 18},
			{"rect": [391, -686, 22, 38], "h": 8.2, "blend": 20},
			{"rect": [436, -612, 92, 74], "h": 6.0, "blend": 14},
			{"rect": [-206, -884, 62, 46], "blend": 12},
			{"rect": [-122, -500, 62, 36], "blend": 12},
			{"rect": [752, -802, 40, 26], "blend": 8},
			# Le Relais du Soleil, au bord de la nationale (étape 41).
			{"rect": [370, -324, 62, 37], "h": 1.9, "blend": 7},
			# La gare de Port-Mirabelle et sa place ; le belvédère des Lavandes, au bout de la crémaillère.
			{"rect": [92, -303, 84, 60], "h": 3.4, "blend": 12},
			{"rect": [362, -962, 36, 40], "blend": 10},
			# Le circuit : la ligne droite, les stands, les tribunes et le paddock, de plain-pied.
			{"rect": [452, -836, 156, 64], "h": 2.0, "blend": 16},
		],
	},

	# On ne grimpe pas sur la crête : falaise et gros rochers.
	"limits": [[[-432, -1206], [-330, -1212], [-200, -1204], [-80, -1212], [60, -1202], [170, -1214], [300, -1206], [430, -1212], [560, -1200], [690, -1206], [820, -1196], [1008, -1204]]],

	"street_nodes": {
		"vr_s": [205, -312], "vr_w": [-248, -386], "vr_wv": [-288, -545], "vr_nw": [-300, -720], "vr_n1": [-70, -1028],
		"vr_n2": [300, -1096], "vr_ne": [705, -1002], "vr_e": [890, -650], "vr_se": [838, -322], "vr_mid": [510, -292],
		"vr_fig": [-80, -522], "vr_foot": [222, -552], "vr_mas": [432, -628], "vr_lav": [262, -905],
		"t_bast": [-176, -834], "t_wood": [-60, -760], "t_moulin": [735, -842], "t_berg": [772, -770],
		# La Crémaillère de Calisson (étape 41) : ses deux bouts, et le rond-point devant la gare.
		# Le Circuit des Restanques (étape 41) : trois repères sur la piste, et le bout de l'allée.
		"ck_a": [478, -778], "ck_b": [647, -750], "ck_c": [541, -691], "pad_ck": [464, -818],
		"cr_bas": [104, -278], "cr_haut": [372, -950], "gare": [152, -256],
		"t_vigne": [40, -420], "t_figue": [-92, -480], "t_ble": [640, -470], "t_ruche": [90, -940], "t_oliv": [40, -660],
	},

	"streets": [
		# La nationale : le grand tour, bordé de platanes.
		{"id": "nat1", "a": "vr_s", "b": "vr_w", "via": [[90, -338], [-40, -330], [-160, -352]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat2", "a": "vr_w", "b": "vr_wv", "via": [[-300, -440]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat3", "a": "vr_wv", "b": "vr_nw", "via": [[-318, -630]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat4", "a": "vr_nw", "b": "vr_n1", "via": [[-310, -860], [-245, -980], [-150, -1015]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat5", "a": "vr_n1", "b": "vr_n2", "via": [[60, -1075], [180, -1108]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat6", "a": "vr_n2", "b": "vr_ne", "via": [[430, -1068], [560, -1060]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat7", "a": "vr_ne", "b": "vr_e", "via": [[810, -940], [880, -800]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat8", "a": "vr_e", "b": "vr_se", "via": [[896, -520], [870, -400]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat9", "a": "vr_se", "b": "vr_mid", "via": [[760, -285], [630, -305]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		{"id": "nat10", "a": "vr_mid", "b": "vr_s", "via": [[400, -278], [300, -300]], "width": 8.4, "rural": true, "build": false, "trees": true, "name": "Nationale 7 bis"},
		# Les portes de la ville.
		{"id": "porte_n", "a": "n_e", "b": "vr_s", "via": [[198, -250]], "width": 8.0, "rural": true, "build": false, "trees": true, "name": "Route du Nord"},
		{"id": "porte_o", "a": "h_nw", "b": "vr_w", "via": [[-206, -250], [-214, -320]], "width": 7.0, "rural": true, "build": false, "name": "Route de la Corniche"},
		# Les petites routes qui serpentent vers le village.
		{"id": "rte_s", "a": "vr_s", "b": "vr_foot", "via": [[178, -380], [236, -440], [200, -500]], "width": 6.0, "rural": true, "build": false, "name": "Route de Calisson"},
		{"id": "rte_o1", "a": "vr_wv", "b": "vr_fig", "via": [[-210, -520], [-140, -545]], "width": 6.0, "rural": true, "build": false, "name": "Route des Vignes"},
		{"id": "rte_o2", "a": "vr_fig", "b": "vr_foot", "via": [[10, -500], [80, -545], [150, -535]], "width": 6.0, "rural": true, "build": false, "name": "Route des Vignes"},
		{"id": "rte_e1", "a": "v_e", "b": "vr_mas", "via": [[362, -640], [398, -642]], "width": 6.0, "rural": true, "build": false, "name": "Route du Mas"},
		{"id": "rte_e2", "a": "vr_mas", "b": "vr_e", "via": [[520, -650], [610, -618], [700, -650], [800, -632]], "width": 6.0, "rural": true, "build": false, "name": "Route du Mas"},
		{"id": "rte_b", "a": "vr_mas", "b": "vr_mid", "via": [[418, -560], [420, -480], [470, -410], [480, -340]], "width": 6.0, "rural": true, "build": false, "name": "Route des Blés"},
		{"id": "rte_l1", "a": "v_e", "b": "vr_lav", "via": [[372, -712], [366, -790], [300, -840]], "width": 6.0, "rural": true, "build": false, "name": "Route des Lavandes"},
		{"id": "rte_l2", "a": "vr_lav", "b": "vr_n2", "via": [[240, -970], [300, -1030]], "width": 6.0, "rural": true, "build": false, "name": "Route des Lavandes"},
		# La voie ferrée : de la gare de Port-Mirabelle au plateau des lavandes, trois passages à niveau.
		{"id": "rail1", "a": "cr_bas", "b": "porte_n@0.7018", "via": [[128, -278], [152, -278], [176, -278]], "width": 3.0, "kind": "rail", "rural": true, "build": false, "name": "Crémaillère"},
		{"id": "rail2", "a": "porte_n@0.7018", "b": "nat10@0.8161", "via": [[222, -279], [244, -286]], "width": 3.0, "kind": "rail", "rural": true, "build": false, "name": "Crémaillère"},
		{"id": "rail3", "a": "nat10@0.8161", "b": "rte_e1@0.605", "via": [[270, -330], [284, -380], [298, -440], [310, -500], [318, -545], [322, -575], [338, -602], [364, -618]], "width": 3.0, "kind": "rail", "rural": true, "build": false, "name": "Crémaillère"},
		{"id": "rail4", "a": "rte_e1@0.605", "b": "cr_haut", "via": [[400, -672], [406, -720], [406, -780], [398, -840], [384, -895], [374, -925]], "width": 3.0, "kind": "rail", "rural": true, "build": false, "name": "Crémaillère"},
		{"id": "av_gare", "a": "porte_n@0.4912", "b": "gare", "via": [[176, -256]], "width": 7.0, "rural": true, "build": false, "name": "Avenue de la Gare"},
		# Le Circuit des Restanques : la piste (dans le sens de la course) et l'allée qui y mène.
		{"id": "ck1", "a": "ck_a", "b": "ck_b", "via": [[510, -778.5], [548, -778.5], [586, -778.5], [614, -777], [637, -768]], "width": 10.0, "kind": "circuit", "rural": true, "build": false, "name": "Circuit des Restanques"},
		{"id": "ck2", "a": "ck_b", "b": "ck_c", "via": [[643, -732], [627, -721], [608, -726], [595, -740], [577, -747], [560, -740], [553, -724], [551, -706]], "width": 10.0, "kind": "circuit", "rural": true, "build": false, "name": "Circuit des Restanques"},
		{"id": "ck3", "a": "ck_c", "b": "ck_a", "via": [[520, -684], [494, -683], [470, -686], [454, -698], [452, -715], [462, -730], [464, -744], [456, -757], [459, -771]], "width": 10.0, "kind": "circuit", "rural": true, "build": false, "name": "Circuit des Restanques"},
		{"id": "av_ck", "a": "vr_mas", "b": "pad_ck", "via": [[430, -668], [427, -720], [429, -775], [442, -808]], "width": 6.5, "rural": true, "build": false, "name": "Allée du Circuit"},
		# Les chemins de terre.
		{"id": "ch_bast1", "a": "nat4@0.3", "b": "t_bast", "via": [[-250, -850], [-212, -826]], "width": 3.6, "kind": "track", "name": "Allée des Truffières"},
		{"id": "ch_bast2", "a": "t_bast", "b": "t_wood", "via": [[-130, -812], [-96, -770]], "width": 3.4, "kind": "track", "name": "Chemin du Bois"},
		{"id": "ch_bast3", "a": "t_wood", "b": "rte_o1@0.72", "via": [[-70, -690], [-120, -610]], "width": 3.4, "kind": "track", "name": "Chemin du Bois"},
		{"id": "ch_oliv", "a": "t_wood", "b": "t_oliv", "via": [[-10, -720]], "width": 3.4, "kind": "track", "name": "Chemin des Oliviers"},
		{"id": "ch_oliv2", "a": "t_oliv", "b": "rte_o2@0.6", "via": [[70, -600]], "width": 3.4, "kind": "track", "name": "Chemin des Oliviers"},
		{"id": "ch_vig1", "a": "vr_fig", "b": "t_figue", "via": [[-94, -512], [-102, -502], [-102, -490]], "width": 3.6, "kind": "track", "name": "Allée de la Figue"},
		{"id": "ch_vig2", "a": "t_figue", "b": "t_vigne", "via": [[-40, -440]], "width": 3.4, "kind": "track", "name": "Chemin des Vignes"},
		{"id": "ch_vig3", "a": "t_vigne", "b": "rte_s@0.42", "via": [[120, -410]], "width": 3.4, "kind": "track", "name": "Chemin des Vignes"},
		{"id": "ch_vig4", "a": "t_vigne", "b": "nat1@0.38", "via": [[24, -380]], "width": 3.4, "kind": "track", "name": "Chemin des Vignes"},
		{"id": "ch_ble1", "a": "rte_e2@0.36", "b": "t_ble", "via": [[620, -560]], "width": 3.6, "kind": "track", "name": "Chemin des Blés"},
		{"id": "ch_ble2", "a": "t_ble", "b": "nat9@0.52", "via": [[660, -380]], "width": 3.6, "kind": "track", "name": "Chemin des Blés"},
		{"id": "ch_ble3", "a": "t_ble", "b": "nat8@0.55", "via": [[760, -480]], "width": 3.4, "kind": "track", "name": "Chemin des Blés"},
		{"id": "ch_moul1", "a": "nat7@0.42", "b": "t_moulin", "via": [[800, -850]], "width": 3.4, "kind": "track", "name": "Chemin du Moulin"},
		{"id": "ch_moul2", "a": "t_moulin", "b": "t_berg", "via": [[720, -800]], "width": 3.4, "kind": "track", "name": "Chemin du Moulin"},
		{"id": "ch_moul3", "a": "t_berg", "b": "rte_e2@0.72", "via": [[770, -700]], "width": 3.4, "kind": "track", "name": "Chemin de la Bergerie"},
		{"id": "ch_ruche", "a": "nat5@0.42", "b": "t_ruche", "via": [[100, -1020]], "width": 3.4, "kind": "track", "name": "Chemin des Ruches"},
		{"id": "ch_ruche2", "a": "t_ruche", "b": "vr_lav", "via": [[170, -920]], "width": 3.4, "kind": "track", "name": "Chemin des Ruches"},
	],

	# Zones de culture. crops : ce qu'on y sème (poids) ; rot : sens des rangs (degrés) ; cell : taille
	# d'une parcelle ; edge : ce qui sépare les parcelles (wall : pierre sèche, cypress, hedge, "").
	"terroirs": [
		{"id": "figue", "poly": [[-238, -402], [-100, -352], [60, -340], [168, -334], [176, -420], [190, -512], [60, -520], [-60, -500], [-180, -512], [-262, -516]],
			"crops": {"vine": 8, "olive": 1}, "rot": 12, "cell": [62, 40], "edge": "wall"},
		{"id": "olivettes", "poly": [[-268, -560], [-90, -556], [120, -556], [112, -720], [0, -745], [-90, -640], [-200, -690], [-286, -700]],
			"crops": {"olive": 5, "vine": 3, "fruit": 2, "meadow": 1}, "rot": -8, "cell": [54, 46], "edge": "wall"},
		{"id": "sud", "poly": [[222, -330], [300, -314], [410, -300], [490, -306], [462, -350], [400, -480], [404, -560], [410, -622], [330, -600], [240, -552], [216, -500], [252, -440], [196, -380]],
			"crops": {"wheat": 4, "sunflower": 3, "stubble": 2, "meadow": 1}, "rot": 20, "cell": [70, 50], "edge": "hedge"},
		{"id": "bles", "poly": [[530, -312], [640, -326], [760, -306], [826, -340], [860, -420], [876, -560], [800, -615], [700, -632], [610, -600], [540, -625], [534, -530], [436, -530], [440, -480], [500, -400]],
			"crops": {"wheat": 6, "sunflower": 5, "stubble": 3, "plough": 1, "lavender": 1}, "rot": -14, "cell": [78, 56], "edge": "cypress"},
		{"id": "lavandes", "poly": [[-40, -1010], [60, -1050], [180, -1086], [300, -1072], [430, -1046], [560, -1036], [640, -990], [560, -880], [440, -840], [380, -800], [250, -850], [120, -850], [40, -800], [-30, -860]],
			"crops": {"lavender": 9, "wheat": 2, "meadow": 1}, "rot": 6, "cell": [72, 48], "edge": "wall"},
		# Autour du circuit : des vignes basses au sud (on voit la piste par-dessus), des oliviers en restanques à l'est.
		{"id": "est", "poly": [[446, -664], [540, -668], [660, -668], [690, -672], [690, -662], [620, -636], [540, -660], [446, -644]],
			"crops": {"vine": 5, "lavender": 2}, "rot": -6, "cell": [46, 30], "edge": ""},
		{"id": "restanques", "poly": [[672, -694], [690, -690], [700, -750], [690, -800], [640, -838], [622, -838], [622, -800], [668, -782]],
			"crops": {"olive": 5, "vine": 1}, "rot": -28, "cell": [40, 24], "edge": "wall"},
		{"id": "franges", "poly": [[-196, -262], [-60, -262], [60, -262], [180, -258], [186, -296], [80, -320], [-40, -314], [-150, -334], [-200, -318]],
			"crops": {"fruit": 3, "meadow": 3, "olive": 3}, "rot": 3, "cell": [52, 40], "edge": "hedge"},
		{"id": "franges_e", "poly": [[216, -246], [500, -246], [780, -246], [846, -262], [838, -296], [760, -270], [630, -286], [510, -276], [400, -262], [300, -284], [222, -296]],
			"crops": {"meadow": 3, "fruit": 4, "sunflower": 2}, "rot": 0, "cell": [50, 34], "edge": "hedge"},
	],

	# Bois : density = mètres carrés par arbre ; mix : essences ; bush : part de sous-bois.
	"woods_at": [
		{"id": "truffieres", "poly": [[-292, -738], [-190, -712], [-92, -664], [-28, -772], [-50, -900], [-80, -1004], [-160, -996], [-238, -962], [-296, -858]],
			"density": 62, "mix": {"oak": 7, "pine": 2}, "bush": 0.35, "truffles": 16},
		{"id": "crete", "poly": [[-430, -1216], [-430, -1120], [-250, -1060], [-60, -1066], [180, -1140], [420, -1106], [700, -1040], [960, -1060], [1004, -1100], [1004, -1216]],
			"density": 80, "mix": {"pine": 6, "oak": 2, "cypress": 1}, "bush": 0.4},
		{"id": "falaise", "poly": [[-432, -1212], [1008, -1212], [1008, -1262], [-432, -1262]], "density": 70, "mix": {"pine": 5}, "bush": 0.5},
		{"id": "moulin", "poly": [[700, -986], [800, -920], [856, -820], [800, -790], [760, -880], [680, -900], [610, -960]], "density": 150, "mix": {"pine": 5, "oak": 2, "olive": 1}, "bush": 0.5},
		{"id": "piton", "poly": [[120, -580], [360, -600], [352, -830], [120, -830]], "density": 95, "mix": {"olive": 3, "pine": 3, "cypress": 3, "oak": 2}, "bush": 0.4},
		{"id": "cote_o", "poly": [[-400, -400], [-262, -400], [-314, -540], [-338, -640], [-326, -860], [-262, -1000], [-400, -1100]], "density": 110, "mix": {"pine": 7, "olive": 1}, "bush": 0.5},
		{"id": "cote_e", "poly": [[850, -330], [960, -330], [980, -900], [730, -1030], [900, -800], [912, -560]], "density": 130, "mix": {"pine": 7, "cypress": 1}, "bush": 0.5},
	],

	# Parcelles dessinées à la main : celles du travail à la ferme.
	"fields": [
		{"id": "labour", "kind": "stubble", "rot": 0, "poly": [[540, -604], [612, -590], [612, -548], [540, -548]]},
		{"id": "paille", "kind": "stubble", "rot": 0, "poly": [[440, -532], [528, -532], [528, -478], [446, -478]]},
	],

	"landuse": [
		# La cour du Mas des Tournesols.
		{"kind": "farmyard", "poly": [[424, -606], [532, -610], [532, -540], [436, -538], [421, -566]]},
		{"kind": "veg", "poly": [[514, -606], [530, -606], [530, -590], [514, -590]]},
		# La bastide des Truffières et sa terrasse, le domaine de la Figue, la bergerie, le moulin.
		{"kind": "gravel", "poly": [[-206, -872], [-146, -872], [-146, -838], [-206, -838]]},
		{"kind": "farmyard", "poly": [[-124, -500], [-62, -500], [-62, -466], [-124, -466]]},
		{"kind": "farmyard", "poly": [[752, -802], [790, -802], [790, -776], [752, -776]]},
		{"kind": "farmyard", "poly": [[726, -858], [744, -858], [746, -838], [726, -838]]},
		# La gare : la place, le quai du sud, le parvis du bâtiment ; le belvédère et son quai.
		{"kind": "plaza", "poly": [[98, -271.2], [168, -271.2], [168, -247], [98, -247]]},
		{"kind": "quay", "poly": [[101, -276.5], [150, -276.5], [150, -271.2], [101, -271.2]]},
		{"kind": "quay", "poly": [[101, -297.4], [146, -297.4], [146, -279.5], [101, -279.5]]},
		{"kind": "quay", "poly": [[374.0, -954], [396, -954], [396, -926], [375.6, -926], [374.4, -938]]},
		{"kind": "quay", "poly": [[392.4, -648.4], [396.2, -646.6], [400.8, -655.4], [405.6, -669.4], [409.6, -677.0], [402.6, -677.0], [401.2, -671.4], [397.4, -659.6]]},
		# Le Circuit des Restanques : la voie des stands et le paddock, ses deux raccords à la piste, le parvis des tribunes,
		# et l'herbe de la piste.
		{"kind": "forecourt", "poly": [[456, -832], [606, -832], [606, -806], [546, -806], [546, -787.6], [470, -787.6], [470, -806], [456, -806]]},
		{"kind": "forecourt", "poly": [[470, -788], [484, -788], [491, -781], [464, -778], [464, -784]]},
		{"kind": "forecourt", "poly": [[525, -788], [538, -788], [552, -781], [521, -781]]},
		{"kind": "quay", "poly": [[546, -806], [604, -806], [604, -786.8], [546, -786.8]]},
		{"kind": "lawn", "poly": [[446, -806], [470, -806], [470, -787], [604, -786.6], [640, -782], [662, -768], [664, -732], [650, -708], [612, -712], [576, -728], [566, -690], [548, -676], [500, -673], [462, -676], [444, -690], [441, -716], [452, -742], [444, -758], [446, -776]]},
		# Le Relais du Soleil : la piste, ses deux entrées sur la nationale, une bande d'herbe entre elles.
		{"kind": "forecourt", "poly": [[371, -322], [431, -322], [431, -282.4], [420.5, -281.6], [420.5, -286.6], [383.5, -286.6], [383.5, -283.4], [371, -285.2]]},
	],

	# Rien ne pousse ici : on doit voir la piste derrière la route.
	"open": [[438, -838, 180, 166], [600, -790, 68, 118], [368, -325, 65, 45], [88, -302, 90, 62], [394, -692, 26, 48], [356, -966, 46, 48]],

	"interiors": [
		{
			"id": "relais",
			"name": "Relais du Soleil",
			"x": 386, "y": -320.5, "w": 13.2, "h": 11,
			"height": 4.0,
			"color": "#f0dcb4",
			"roof_color": "#e8574a",
			"facade": "relais", "on_square": true,
			"door": {"side": "s", "at": 0.5, "width": 1.7},
			"furniture": [
				{"kind": "shelf", "x": 387, "y": -320.2, "w": 7.4, "h": 0.9},
				{"kind": "fridge", "x": 386.4, "y": -318.6, "w": 1.1, "h": 5.4},
				{"kind": "shelf", "x": 388.8, "y": -316.4, "w": 2.6, "h": 0.9},
				{"kind": "counter", "x": 395.0, "y": -316.8, "w": 3.6, "h": 0.8},
			],
			"keeper": {"x": 396.8, "y": -318.0, "facing": 90, "name": "Solange", "greeting": "Un café, une carte, un cure-dents ?",
				"look": {"skin": "#d9a27c", "shirt": "#e8574a", "pants": "#3b4a5a", "hair": "#6a3b2a", "hair_style": "bun", "scale": 1.0}},
			"robbery": {"cash_min": 140, "cash_max": 260},
		},
	],

	"buildings": [
		# Le Mas des Tournesols.
		{"id": "mas", "x": 494, "y": -603, "w": 17, "h": 9.5, "height": 6.6, "color": "#e6cfa4", "roof": "gable", "roof_color": "#c67c50", "door": "s"},
		{"id": "mas_aile", "x": 511, "y": -601, "w": 8, "h": 8, "height": 3.6, "color": "#dcc294", "roof": "gable", "roof_color": "#cf8858", "door": ""},
		# La bastide des Truffières.
		# (Une grande salle derrière sa façade : data/grand.gd, « bastide » et « bastide_service ».)
		# Le Domaine de la Figue (la maison et le chai).
		{"id": "figue", "x": -120, "y": -497, "w": 14, "h": 9, "height": 6.6, "color": "#e9c79a", "roof": "gable", "roof_color": "#c4774c", "door": "s"},
		{"id": "chai", "x": -98, "y": -498, "w": 22, "h": 10, "height": 5.0, "color": "#d8c29a", "roof": "gable", "roof_color": "#b96a42", "door": "s"},
		# Un cabanon par-ci, un cabanon par-là.
		{"id": "cab1", "x": 22.5, "y": -404.5, "w": 5, "h": 4.4, "height": 3.6, "color": "#dfc69a", "roof": "gable", "roof_color": "#cf8458", "door": "s"},
		{"id": "cab2", "x": 56, "y": -652, "w": 5, "h": 4.4, "height": 3.6, "color": "#e4cfa6", "roof": "gable", "roof_color": "#b96a42", "door": "s"},
		{"id": "cab3", "x": 276, "y": -900, "w": 5.4, "h": 4.6, "height": 3.6, "color": "#e6d3ac", "roof": "gable", "roof_color": "#c98a63", "door": "s"},
		{"id": "cab4", "x": 648, "y": -478, "w": 5.4, "h": 4.6, "height": 3.6, "color": "#dcc294", "roof": "gable", "roof_color": "#c4774c", "door": "s"},
	],

	"props": [
		# ——— La cour de la ferme : la grange (ouverte au sud), le hangar du tracteur, le puits, les poules.
		{"type": "barn", "x": 456, "y": -596, "rot": 0},
		{"type": "farm_shed", "x": 478, "y": -599, "rot": 0},
		{"type": "farm_silo", "x": 440, "y": -600, "rot": 0},
		{"type": "well", "x": 498, "y": -576, "rot": 0},
		{"type": "hen_house", "x": 520, "y": -566, "rot": -90},
		{"type": "dung", "x": 526, "y": -552, "rot": 0},
		{"type": "hay_cart", "x": 474, "y": -548, "rot": 70},
		{"type": "farm_trough", "x": 508, "y": -558, "rot": 0},
		{"type": "milk_cans", "x": 491, "y": -594.4, "rot": 0},
		{"type": "scarecrow", "x": 522, "y": -598, "rot": 20},
		{"type": "firewood", "x": 508, "y": -592.6, "rot": 0},
		{"type": "tree", "x": 488, "y": -580, "species": "tree_plane", "size": 1.35},
		{"type": "tree", "x": 505, "y": -584, "species": "tree_plane", "size": 1.2},
		{"type": "bench", "x": 497, "y": -590.8, "rot": 0},
		# Bottes empilées, cageots, tas de bois et outils : une cour qui sert.
		{"type": "bale", "x": 437, "y": -588, "rot": 10}, {"type": "bale", "x": 437.3, "y": -586, "rot": 5}, {"type": "bale", "x": 439.4, "y": -587, "rot": 90},
		{"type": "wine_barrels", "x": 468.4, "y": -588.2, "rot": 80},
		{"type": "firewood", "x": 511.4, "y": -592.6, "rot": 0},
		{"type": "tree", "x": 444, "y": -560, "species": "tree_plane", "size": 1.5},
		{"type": "tree", "x": 454, "y": -546, "species": "tree_olive", "size": 1.2},
		{"type": "tree", "x": 494, "y": -546, "species": "tree_olive", "size": 1.1},
		{"type": "tree", "x": 430, "y": -574, "species": "tree_olive", "size": 1.2},
		{"type": "beehives", "x": 516, "y": -544, "rot": 5},
		# ——— La bastide : allée de cyprès, terrasse.
		{"type": "fountain", "x": -178, "y": -848, "size": 1.6},
		{"type": "tree", "x": -194, "y": -852, "species": "tree_plane", "size": 1.3},
		{"type": "tree", "x": -147, "y": -848, "species": "tree_plane", "size": 1.3},
		{"type": "borie", "x": -120, "y": -876, "rot": 40},
		# ——— Le Domaine de la Figue : tonneaux et charrette.
		{"type": "wine_barrels", "x": -87, "y": -485, "rot": 0},
		{"type": "wine_barrels", "x": -80, "y": -484.6, "rot": 12},
		{"type": "hay_cart", "x": -70, "y": -474, "rot": 100},
		{"type": "tree", "x": -110, "y": -476, "species": "tree_plane", "size": 1.3},
		{"type": "farm_trough", "x": -116, "y": -470, "rot": 90},
		# ——— La colline du moulin et la bergerie.
		{"type": "windmill", "x": 735, "y": -850, "rot": 20},
		{"type": "sheepfold", "x": 771, "y": -795, "rot": 0},
		{"type": "farm_trough", "x": 758, "y": -782, "rot": 0},
		{"type": "borie", "x": 690, "y": -780, "rot": 0},
		# ——— Une chapelle sur la route des Lavandes, des ruches, des bories.
		{"type": "chapel", "x": 330, "y": -870, "rot": -20},
		{"type": "beehives", "x": 98, "y": -930, "rot": 10}, {"type": "beehives", "x": 106, "y": -926, "rot": -5}, {"type": "beehives", "x": 90, "y": -926, "rot": 20},
		{"type": "borie", "x": 150, "y": -905, "rot": 90},
		{"type": "borie", "x": 10, "y": -640, "rot": 200},
		{"type": "borie", "x": 468, "y": -860, "rot": 20},
		# ——— La gare de Port-Mirabelle (étape 41) : le bâtiment et son horloge, derrière la voie ; la place, devant.
		{"type": "gare", "x": 122, "y": -291.5},
		{"type": "piece", "model": "rw_buffer_0", "x": 103.4, "y": -278, "r": 0.9},
		{"type": "piece", "model": "rw_name_0", "x": 143.4, "y": -281.6, "r": 0.4},
		{"type": "piece", "model": "rw_luggage_0", "x": 109.6, "y": -282.4, "rot": -12, "r": 0.8},
		{"type": "piece", "model": "rw_luggage_0", "x": 135.4, "y": -282.2, "rot": 8, "r": 0.8},
		{"type": "lamp", "x": 104.4, "y": -271.9}, {"type": "lamp", "x": 117.0, "y": -271.9}, {"type": "lamp", "x": 131.6, "y": -271.9}, {"type": "lamp", "x": 146.6, "y": -271.9},
		{"type": "bench", "x": 110.8, "y": -271.9, "rot": 180}, {"type": "bench", "x": 124.4, "y": -271.9, "rot": 180}, {"type": "bench", "x": 139.4, "y": -271.9, "rot": 180},
		{"type": "palm", "x": 106, "y": -263.4, "size": 1.2}, {"type": "palm", "x": 118, "y": -263.4, "size": 1.3}, {"type": "palm", "x": 130, "y": -263.4, "size": 1.25}, {"type": "palm", "x": 142, "y": -263.4, "size": 1.2},
		{"type": "flowerbed", "x": 106, "y": -263.4, "size": 1.3, "color": "#e0a040"}, {"type": "flowerbed", "x": 118, "y": -263.4, "size": 1.3, "color": "#c4566a"},
		{"type": "flowerbed", "x": 130, "y": -263.4, "size": 1.3, "color": "#e0a040"}, {"type": "flowerbed", "x": 142, "y": -263.4, "size": 1.3, "color": "#c4566a"},
		{"type": "bench", "x": 112, "y": -262.6, "rot": 0}, {"type": "bench", "x": 124, "y": -262.6, "rot": 0}, {"type": "bench", "x": 136, "y": -262.6, "rot": 0},
		{"type": "newsstand", "x": 103.6, "y": -252.6, "rot": 0}, {"type": "morris", "x": 112.6, "y": -251.4, "rot": 0},
		{"type": "lamp", "x": 100.6, "y": -258.6}, {"type": "lamp", "x": 124, "y": -255.0}, {"type": "lamp", "x": 146.6, "y": -262.6}, {"type": "lamp", "x": 166.6, "y": -262.4}, {"type": "lamp", "x": 166.6, "y": -249.2},
		{"type": "hedge", "x": 106, "y": -247.8, "size": 7.0}, {"type": "hedge", "x": 118, "y": -247.8, "size": 7.0}, {"type": "hedge", "x": 142, "y": -247.8, "size": 7.0}, {"type": "hedge", "x": 158, "y": -247.8, "size": 7.0},
		{"type": "tree", "x": 95, "y": -268, "species": "tree_plane", "size": 1.3}, {"type": "tree", "x": 94.6, "y": -254, "species": "tree_plane", "size": 1.4},
		{"type": "tree", "x": 98, "y": -300.5, "species": "tree_plane", "size": 1.5}, {"type": "tree", "x": 150, "y": -298, "species": "tree_plane", "size": 1.5},
		{"type": "zone_marks", "x": 156.4, "y": -267.4, "w": 2.6, "h": 5.4, "color": "#fff1d6"}, {"type": "zone_marks", "x": 160.2, "y": -267.4, "w": 2.6, "h": 5.4, "color": "#fff1d6"}, {"type": "zone_marks", "x": 164.0, "y": -267.4, "w": 2.6, "h": 5.4, "color": "#fff1d6"},
		# ——— La halte de Calisson, juste après le passage à niveau.
		{"type": "piece", "model": "rw_halt_0", "x": 406.2, "y": -675.0, "r": 0.0, "color": "#f3e2bd"},
		{"type": "piece", "model": "rw_name_1", "x": 407.4, "y": -664.8, "rot": 0, "r": 0.35},
		{"type": "lamp", "x": 397.6, "y": -648.2}, {"type": "lamp", "x": 404.6, "y": -662.4},
		{"type": "flowerbed", "x": 410.6, "y": -671.0, "size": 1.0, "color": "#c4566a"},
		{"type": "tree", "x": 412.6, "y": -680.6, "species": "tree_plane", "size": 1.3}, {"type": "tree", "x": 412.0, "y": -656.0, "species": "tree_olive", "size": 1.2},
		# ——— Le terminus des Lavandes : le quai, l'abri, et le belvédère au-dessus de la ville.
		{"type": "piece", "model": "rw_buffer_0", "x": 372.0, "y": -950.4, "rot": 88, "r": 0.9},
		{"type": "piece", "model": "rw_halt_0", "x": 379.4, "y": -951.6, "r": 0.0, "color": "#f3e2bd"},
		{"type": "piece", "model": "rw_name_2", "x": 387.6, "y": -952.8, "rot": 0, "r": 0.35},
		{"type": "piece", "model": "rw_luggage_0", "x": 377.2, "y": -944.4, "rot": 80, "r": 0.8},
		{"type": "belvedere", "x": 387.0, "y": -926.4, "size": 18.0},
		{"type": "piece", "model": "rw_viewer_0", "x": 382.0, "y": -927.6, "r": 0.3}, {"type": "piece", "model": "rw_viewer_0", "x": 390.0, "y": -927.6, "r": 0.3},
		{"type": "bench", "x": 386.0, "y": -931.2, "rot": 0}, {"type": "bench", "x": 392.6, "y": -931.2, "rot": 0},
		{"type": "flowerbed", "x": 394.4, "y": -936.6, "size": 1.2, "color": "#8f6fc0"}, {"type": "flowerbed", "x": 394.4, "y": -944.6, "size": 1.2, "color": "#8f6fc0"}, {"type": "flowerbed", "x": 392.0, "y": -951.6, "size": 1.2, "color": "#8f6fc0"},
		{"type": "lamp", "x": 377.4, "y": -928.4}, {"type": "lamp", "x": 386.0, "y": -939.8}, {"type": "lamp", "x": 395.2, "y": -929.0},
		{"type": "tree", "x": 389.6, "y": -943.0, "species": "tree_pine", "size": 1.4}, {"type": "tree", "x": 399.4, "y": -950.0, "species": "tree_pine", "size": 1.5}, {"type": "tree", "x": 366.0, "y": -957.0, "species": "tree_olive", "size": 1.3},
		# ——— Le Circuit des Restanques (étape 41) : les stands, la tour, les deux tribunes, le portique, l'arche de l'entrée.
		{"type": "ck_pits", "x": 506.5, "y": -799}, {"type": "ck_tower", "x": 533, "y": -799.4}, {"type": "ck_stand", "x": 561, "y": -797}, {"type": "ck_stand", "x": 588, "y": -797},
		{"type": "ck_gantry", "x": 548, "y": -778.5}, {"type": "ck_arch", "x": 430, "y": -668},
		{"type": "ck_lorry", "x": 494, "y": -818}, {"type": "ck_lorry", "x": 512, "y": -818},
		{"type": "piece", "model": "ck_post_0", "x": 660.4, "y": -748, "rot": 0, "r": 1.2}, {"type": "piece", "model": "ck_post_0", "x": 445.0, "y": -744, "rot": 180, "r": 1.2},
		{"type": "piece", "model": "ck_board_0", "x": 554, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_1", "x": 558.1, "y": -785.8, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_2", "x": 562.2, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_3", "x": 566.3, "y": -785.8, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_0", "x": 570.4, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_1", "x": 574.5, "y": -785.8, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_2", "x": 578.6, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_3", "x": 582.7, "y": -785.8, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_0", "x": 586.8, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_1", "x": 590.9, "y": -785.8, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_2", "x": 595.0, "y": -785.8, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_3", "x": 495.5, "y": -785.4, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_2", "x": 499.6, "y": -785.4, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_1", "x": 503.7, "y": -785.4, "rot": 0, "r": 0.0},
		{"type": "piece", "model": "ck_board_0", "x": 507.8, "y": -785.4, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_3", "x": 511.9, "y": -785.4, "rot": 0, "r": 0.0}, {"type": "piece", "model": "ck_board_2", "x": 516.0, "y": -785.4, "rot": 0, "r": 0.0},
		{"type": "ck_mast", "x": 492.4, "y": -786.6}, {"type": "ck_mast", "x": 602.6, "y": -786.0}, {"type": "ck_mast", "x": 636, "y": -737}, {"type": "ck_mast", "x": 584, "y": -757.5}, {"type": "ck_mast", "x": 536, "y": -701}, {"type": "ck_mast", "x": 488, "y": -692.5}, {"type": "ck_mast", "x": 470.5, "y": -760},
		{"type": "piece", "model": "ck_pennant_0", "x": 437.0, "y": -664.0, "r": 0.15, "color": "#e4483a"}, {"type": "piece", "model": "ck_pennant_0", "x": 422.0, "y": -664.0, "r": 0.15, "color": "#2a8f96"},
		{"type": "piece", "model": "ck_pennant_0", "x": 435.4, "y": -690.0, "r": 0.15, "color": "#f0b83c"}, {"type": "piece", "model": "ck_pennant_0", "x": 434.0, "y": -712.0, "r": 0.15, "color": "#e4483a"},
		{"type": "piece", "model": "ck_pennant_0", "x": 433.8, "y": -734.0, "r": 0.15, "color": "#2a8f96"}, {"type": "piece", "model": "ck_pennant_0", "x": 435.0, "y": -758.0, "r": 0.15, "color": "#f0b83c"},
		{"type": "piece", "model": "ck_pennant_0", "x": 526.4, "y": -795.2, "r": 0.15, "color": "#e4483a"}, {"type": "piece", "model": "ck_pennant_0", "x": 539.4, "y": -795.2, "r": 0.15, "color": "#f0b83c"},
		{"type": "piece", "model": "ck_pennant_0", "x": 574.2, "y": -791.0, "r": 0.15, "color": "#2a8f96"}, {"type": "piece", "model": "ck_pennant_0", "x": 601.4, "y": -790.4, "r": 0.15, "color": "#e4483a"},
		{"type": "piece", "model": "ck_jack_0", "x": 511.6, "y": -796.2, "rot": -20, "r": 0.3},
		{"type": "piece", "model": "rc_bale_0", "x": 455.0, "y": -778.0, "rot": 70, "r": 0.7}, {"type": "piece", "model": "rc_bale_0", "x": 547.6, "y": -768.0, "rot": 0, "r": 0.7}, {"type": "piece", "model": "rc_bale_0", "x": 550.4, "y": -768.0, "rot": 0, "r": 0.7},
		{"type": "tyres", "x": 654.5, "y": -753.8, "color": "#e4483a"}, {"type": "tyres", "x": 655.0, "y": -751.2, "color": "#f3ead6"}, {"type": "tyres", "x": 655.2, "y": -748.6, "color": "#f3ead6"}, {"type": "tyres", "x": 655.3, "y": -745.9, "color": "#e4483a"},
		{"type": "tyres", "x": 655.2, "y": -743.3, "color": "#e4483a"}, {"type": "tyres", "x": 654.8, "y": -740.8, "color": "#f3ead6"}, {"type": "tyres", "x": 654.3, "y": -738.2, "color": "#f3ead6"}, {"type": "tyres", "x": 653.6, "y": -735.7, "color": "#e4483a"},
		{"type": "tyres", "x": 652.7, "y": -733.2, "color": "#e4483a"}, {"type": "tyres", "x": 651.6, "y": -730.8, "color": "#f3ead6"}, {"type": "tyres", "x": 650.3, "y": -728.5, "color": "#f3ead6"}, {"type": "tyres", "x": 648.8, "y": -726.3, "color": "#e4483a"},
		{"type": "tyres", "x": 647.1, "y": -724.2, "color": "#e4483a"}, {"type": "tyres", "x": 645.4, "y": -722.3, "color": "#f3ead6"}, {"type": "tyres", "x": 643.4, "y": -720.6, "color": "#f3ead6"}, {"type": "tyres", "x": 641.4, "y": -719.0, "color": "#e4483a"},
		{"type": "tyres", "x": 639.3, "y": -717.5, "color": "#e4483a"}, {"type": "tyres", "x": 637.0, "y": -716.2, "color": "#f3ead6"}, {"type": "tyres", "x": 634.6, "y": -715.0, "color": "#f3ead6"}, {"type": "tyres", "x": 632.0, "y": -714.1, "color": "#e4483a"},
		{"type": "tyres", "x": 629.3, "y": -713.4, "color": "#e4483a"}, {"type": "tyres", "x": 626.5, "y": -712.9, "color": "#f3ead6"}, {"type": "tyres", "x": 623.7, "y": -712.8, "color": "#f3ead6"}, {"type": "tyres", "x": 620.9, "y": -713.0, "color": "#e4483a"},
		{"type": "tyres", "x": 618.3, "y": -713.3, "color": "#e4483a"}, {"type": "tyres", "x": 615.8, "y": -713.9, "color": "#f3ead6"}, {"type": "tyres", "x": 613.4, "y": -714.6, "color": "#f3ead6"}, {"type": "tyres", "x": 611.0, "y": -715.4, "color": "#e4483a"},
		{"type": "tyres", "x": 608.7, "y": -716.4, "color": "#e4483a"}, {"type": "tyres", "x": 606.5, "y": -717.5, "color": "#f3ead6"}, {"type": "tyres", "x": 604.2, "y": -718.9, "color": "#f3ead6"}, {"type": "tyres", "x": 602.1, "y": -720.4, "color": "#e4483a"},
		{"type": "tyres", "x": 600.0, "y": -722.1, "color": "#e4483a"}, {"type": "tyres", "x": 598.2, "y": -723.9, "color": "#f3ead6"}, {"type": "tyres", "x": 596.6, "y": -725.6, "color": "#f3ead6"}, {"type": "tyres", "x": 595.2, "y": -727.3, "color": "#e4483a"},
		{"type": "tyres", "x": 593.9, "y": -728.8, "color": "#e4483a"}, {"type": "tyres", "x": 591.7, "y": -731.3, "color": "#f3ead6"}, {"type": "tyres", "x": 584.3, "y": -754.1, "color": "#f3ead6"}, {"type": "tyres", "x": 581.7, "y": -754.6, "color": "#e4483a"},
		{"type": "tyres", "x": 579.0, "y": -754.9, "color": "#e4483a"}, {"type": "tyres", "x": 576.3, "y": -755.0, "color": "#f3ead6"}, {"type": "tyres", "x": 573.6, "y": -754.8, "color": "#f3ead6"}, {"type": "tyres", "x": 570.9, "y": -754.3, "color": "#e4483a"},
		{"type": "tyres", "x": 568.3, "y": -753.7, "color": "#e4483a"}, {"type": "tyres", "x": 565.8, "y": -752.9, "color": "#f3ead6"}, {"type": "tyres", "x": 563.4, "y": -751.9, "color": "#f3ead6"}, {"type": "tyres", "x": 561.1, "y": -750.7, "color": "#e4483a"},
		{"type": "tyres", "x": 558.8, "y": -749.3, "color": "#e4483a"}, {"type": "tyres", "x": 556.6, "y": -747.6, "color": "#f3ead6"}, {"type": "tyres", "x": 554.5, "y": -745.8, "color": "#f3ead6"}, {"type": "tyres", "x": 552.7, "y": -743.7, "color": "#e4483a"},
		{"type": "tyres", "x": 551.0, "y": -741.4, "color": "#e4483a"}, {"type": "tyres", "x": 549.6, "y": -739.1, "color": "#f3ead6"}, {"type": "tyres", "x": 548.5, "y": -736.8, "color": "#f3ead6"}, {"type": "tyres", "x": 547.5, "y": -734.5, "color": "#e4483a"},
		{"type": "tyres", "x": 546.7, "y": -732.3, "color": "#e4483a"}, {"type": "tyres", "x": 546.1, "y": -730.0, "color": "#f3ead6"}, {"type": "tyres", "x": 545.5, "y": -727.8, "color": "#f3ead6"}, {"type": "tyres", "x": 544.9, "y": -725.5, "color": "#e4483a"},
		{"type": "tyres", "x": 544.5, "y": -723.2, "color": "#e4483a"}, {"type": "tyres", "x": 544.2, "y": -720.9, "color": "#f3ead6"}, {"type": "tyres", "x": 544.0, "y": -718.7, "color": "#f3ead6"}, {"type": "tyres", "x": 543.8, "y": -716.6, "color": "#e4483a"},
		{"type": "tyres", "x": 543.7, "y": -714.7, "color": "#e4483a"}, {"type": "tyres", "x": 543.3, "y": -711.4, "color": "#f3ead6"}, {"type": "tyres", "x": 555.9, "y": -696.7, "color": "#f3ead6"}, {"type": "tyres", "x": 554.6, "y": -694.6, "color": "#e4483a"},
		{"type": "tyres", "x": 553.3, "y": -692.5, "color": "#e4483a"}, {"type": "tyres", "x": 551.8, "y": -690.4, "color": "#f3ead6"}, {"type": "tyres", "x": 550.1, "y": -688.5, "color": "#f3ead6"}, {"type": "tyres", "x": 548.2, "y": -686.6, "color": "#e4483a"},
		{"type": "tyres", "x": 546.2, "y": -684.9, "color": "#e4483a"}, {"type": "tyres", "x": 544.0, "y": -683.3, "color": "#f3ead6"}, {"type": "tyres", "x": 541.8, "y": -682.0, "color": "#f3ead6"}, {"type": "tyres", "x": 539.5, "y": -680.8, "color": "#e4483a"},
		{"type": "tyres", "x": 537.2, "y": -679.8, "color": "#e4483a"}, {"type": "tyres", "x": 535.0, "y": -679.0, "color": "#f3ead6"}, {"type": "tyres", "x": 532.7, "y": -678.3, "color": "#f3ead6"}, {"type": "tyres", "x": 530.6, "y": -677.7, "color": "#e4483a"},
		{"type": "tyres", "x": 528.4, "y": -677.2, "color": "#e4483a"}, {"type": "tyres", "x": 526.3, "y": -676.7, "color": "#f3ead6"}, {"type": "tyres", "x": 524.2, "y": -676.3, "color": "#f3ead6"}, {"type": "tyres", "x": 522.0, "y": -675.9, "color": "#e4483a"},
		{"type": "tyres", "x": 519.9, "y": -675.6, "color": "#e4483a"}, {"type": "tyres", "x": 457.5, "y": -683.4, "color": "#f3ead6"}, {"type": "tyres", "x": 455.4, "y": -684.8, "color": "#f3ead6"}, {"type": "tyres", "x": 453.5, "y": -686.4, "color": "#e4483a"},
		{"type": "tyres", "x": 451.6, "y": -688.2, "color": "#e4483a"}, {"type": "tyres", "x": 449.8, "y": -690.2, "color": "#f3ead6"}, {"type": "tyres", "x": 448.1, "y": -692.5, "color": "#f3ead6"}, {"type": "tyres", "x": 446.7, "y": -694.9, "color": "#e4483a"},
		{"type": "tyres", "x": 445.5, "y": -697.4, "color": "#e4483a"}, {"type": "tyres", "x": 444.6, "y": -700.0, "color": "#f3ead6"}, {"type": "tyres", "x": 443.9, "y": -702.7, "color": "#f3ead6"}, {"type": "tyres", "x": 443.5, "y": -705.3, "color": "#e4483a"},
		{"type": "tyres", "x": 443.3, "y": -708.0, "color": "#e4483a"}, {"type": "tyres", "x": 443.3, "y": -710.7, "color": "#f3ead6"}, {"type": "tyres", "x": 443.6, "y": -713.4, "color": "#f3ead6"}, {"type": "tyres", "x": 444.1, "y": -716.2, "color": "#e4483a"},
		{"type": "tyres", "x": 445.0, "y": -718.9, "color": "#e4483a"}, {"type": "tyres", "x": 446.1, "y": -721.5, "color": "#f3ead6"}, {"type": "tyres", "x": 447.5, "y": -723.8, "color": "#f3ead6"}, {"type": "tyres", "x": 448.8, "y": -725.9, "color": "#e4483a"},
		{"type": "tyres", "x": 450.1, "y": -727.7, "color": "#e4483a"}, {"type": "tyres", "x": 451.3, "y": -729.3, "color": "#f3ead6"}, {"type": "tyres", "x": 453.1, "y": -731.9, "color": "#f3ead6"}, {"type": "tyres", "x": 470.7, "y": -730.4, "color": "#e4483a"},
		{"type": "tyres", "x": 471.4, "y": -733.0, "color": "#e4483a"}, {"type": "tyres", "x": 471.9, "y": -735.6, "color": "#f3ead6"}, {"type": "tyres", "x": 472.2, "y": -738.3, "color": "#f3ead6"}, {"type": "tyres", "x": 472.2, "y": -741.2, "color": "#e4483a"},
		{"type": "tyres", "x": 471.9, "y": -744.1, "color": "#e4483a"}, {"type": "tyres", "x": 471.2, "y": -747.1, "color": "#f3ead6"}, {"type": "tyres", "x": 470.1, "y": -749.8, "color": "#f3ead6"}, {"type": "tyres", "x": 468.8, "y": -752.2, "color": "#e4483a"},
		{"type": "tyres", "x": 467.6, "y": -754.2, "color": "#e4483a"}, {"type": "tyres", "x": 466.5, "y": -755.9, "color": "#f3ead6"}, {"type": "tyres", "x": 465.2, "y": -758.2, "color": "#f3ead6"}, {"type": "tyres", "x": 447.9, "y": -763.0, "color": "#e4483a"},
		{"type": "tyres", "x": 448.3, "y": -765.9, "color": "#e4483a"}, {"type": "tyres", "x": 449.1, "y": -768.8, "color": "#f3ead6"}, {"type": "tyres", "x": 450.3, "y": -771.6, "color": "#f3ead6"}, {"type": "tyres", "x": 451.9, "y": -774.3, "color": "#e4483a"},
		{"type": "tyres", "x": 453.9, "y": -776.8, "color": "#e4483a"}, {"type": "tyres", "x": 456.2, "y": -778.8, "color": "#f3ead6"}, {"type": "tyres", "x": 458.6, "y": -780.5, "color": "#f3ead6"}, {"type": "tyres", "x": 461.1, "y": -781.8, "color": "#e4483a"},
		{"type": "tyres", "x": 463.5, "y": -782.9, "color": "#e4483a"}, {"type": "tyres", "x": 465.8, "y": -783.7, "color": "#f3ead6"}, {"type": "tyres", "x": 468.1, "y": -784.3, "color": "#f3ead6"}, {"type": "tyres", "x": 470.3, "y": -784.9, "color": "#e4483a"},
		{"type": "tyres", "x": 472.4, "y": -785.4, "color": "#e4483a"}, {"type": "tyres", "x": 474.6, "y": -785.8, "color": "#f3ead6"}, {"type": "tyres", "x": 476.7, "y": -786.2, "color": "#f3ead6"}, {"type": "tyres", "x": 478.9, "y": -786.5, "color": "#e4483a"},
		{"type": "tyres", "x": 481.1, "y": -786.8, "color": "#e4483a"},
		{"type": "tree", "x": 504, "y": -742, "species": "tree_olive", "size": 1.5}, {"type": "tree", "x": 516, "y": -750, "species": "tree_olive", "size": 1.3}, {"type": "tree", "x": 494, "y": -752, "species": "tree_olive", "size": 1.2},
		{"type": "tree", "x": 528, "y": -738, "species": "tree_olive", "size": 1.4}, {"type": "tree", "x": 608, "y": -752, "species": "tree_pine", "size": 1.3}, {"type": "tree", "x": 619, "y": -746, "species": "tree_olive", "size": 1.4},
		{"type": "tree", "x": 482, "y": -716, "species": "tree_olive", "size": 1.4}, {"type": "tree", "x": 496, "y": -708, "species": "tree_olive", "size": 1.2}, {"type": "tree", "x": 520, "y": -714, "species": "tree_pine", "size": 1.4},
		{"type": "borie", "x": 512, "y": -728, "rot": 0}, {"type": "rock", "x": 489, "y": -733, "size": 1.6}, {"type": "rock", "x": 521, "y": -729.4, "size": 1.2}, {"type": "rock", "x": 597, "y": -760, "size": 1.4},
		{"type": "flowerbed", "x": 526.0, "y": -792.6, "size": 1.0, "color": "#c4566a"}, {"type": "flowerbed", "x": 540.4, "y": -792.6, "size": 1.0, "color": "#e0a040"},
		{"type": "tree", "x": 448.5, "y": -819, "species": "tree_plane", "size": 1.4}, {"type": "tree", "x": 470, "y": -836, "species": "tree_plane", "size": 1.4}, {"type": "tree", "x": 500, "y": -837, "species": "tree_plane", "size": 1.5},
		{"type": "tree", "x": 534, "y": -837, "species": "tree_plane", "size": 1.4}, {"type": "tree", "x": 566, "y": -837, "species": "tree_plane", "size": 1.5}, {"type": "tree", "x": 598, "y": -836, "species": "tree_pine", "size": 1.5},
		{"type": "zone_marks", "x": 540, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"}, {"type": "zone_marks", "x": 543.4, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"}, {"type": "zone_marks", "x": 546.8, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"},
		{"type": "zone_marks", "x": 550.2, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"}, {"type": "zone_marks", "x": 553.6, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"}, {"type": "zone_marks", "x": 557.0, "y": -827, "w": 3.0, "h": 5.8, "color": "#fff1d6"},
		{"type": "floor_arrow", "x": 480, "y": -789.6, "rot": 90}, {"type": "floor_arrow", "x": 521, "y": -789.6, "rot": 90}, {"type": "floor_arrow", "x": 466.0, "y": -800, "rot": 180},
		{"type": "signpost", "x": 437.6, "y": -634.6, "rot": 0, "text": "Circuit des Restanques"},
		# ——— Bornes, calvaires et panneaux de la nationale.
		{"type": "signpost", "x": 214.6, "y": -322, "rot": 0, "text": "Calisson-le-Haut"},
		{"type": "signpost", "x": -278, "y": -536, "rot": 0, "text": "Domaine de la Figue"},
		{"type": "signpost", "x": 519, "y": -301, "rot": 0, "text": "Mas des Tournesols"},
		# ——— Le Relais du Soleil : îlots, rails du lavage, borne d'air, glaçons, bouteilles de gaz (les pompes : FuelStop).
		{"type": "piece", "model": "fs_island_0", "x": 387, "y": -296.4, "r": 0.0},
		{"type": "piece", "model": "fs_island_0", "x": 400, "y": -296.4, "r": 0.0},
		{"type": "piece", "model": "fs_rail_0", "x": 419, "y": -307.0, "r": 0.0, "stretch": [1, 1, 13]},
		{"type": "piece", "model": "", "x": 385.7, "y": -296.4, "r": 0.42}, {"type": "piece", "model": "", "x": 388.3, "y": -296.4, "r": 0.42},
		{"type": "piece", "model": "", "x": 398.7, "y": -296.4, "r": 0.42}, {"type": "piece", "model": "", "x": 401.3, "y": -296.4, "r": 0.42},
		{"type": "piece", "model": "", "x": 384.4, "y": -296.4, "r": 0.3}, {"type": "piece", "model": "", "x": 389.6, "y": -296.4, "r": 0.3},
		{"type": "piece", "model": "", "x": 397.4, "y": -296.4, "r": 0.3}, {"type": "piece", "model": "", "x": 402.6, "y": -296.4, "r": 0.3},
		{"type": "piece", "model": "", "x": 416.85, "y": -312.6, "r": 0.4}, {"type": "piece", "model": "", "x": 421.15, "y": -312.6, "r": 0.4},
		{"type": "piece", "model": "fs_totem_0", "x": 408.4, "y": -285.0, "r": 0.9},
		{"type": "piece", "model": "fs_air_0", "x": 374.2, "y": -304.4, "r": 0.35},
		{"type": "piece", "model": "fs_ice_0", "x": 389.0, "y": -308.8, "r": 0.5},
		{"type": "piece", "model": "fs_gas_0", "x": 397.6, "y": -308.8, "r": 0.5},
		{"type": "zone_marks", "x": 377.2, "y": -304.2, "w": 3.0, "h": 5.6, "color": "#fff1d6"},
		{"type": "zone_marks", "x": 404.4, "y": -311.0, "w": 3.0, "h": 5.8, "color": "#fff1d6"},
		{"type": "zone_marks", "x": 407.7, "y": -311.0, "w": 3.0, "h": 5.8, "color": "#fff1d6"},
		{"type": "floor_arrow", "x": 377.4, "y": -289.6, "rot": -90},
		{"type": "floor_arrow", "x": 393.5, "y": -291.6, "rot": 0},
		{"type": "floor_arrow", "x": 393.5, "y": -300.6, "rot": 0},
		{"type": "floor_arrow", "x": 425.8, "y": -288.6, "rot": 90},
		{"type": "drain", "x": 419, "y": -299.6, "size": 5.0},
		{"type": "flowerbed", "x": 395.5, "y": -284.4, "size": 1.1, "color": "#e0a040"},
		{"type": "flowerbed", "x": 403.2, "y": -284.4, "size": 1.1, "color": "#c4566a"},
		{"type": "hedge", "x": 387.4, "y": -284.5, "size": 4.6},
		{"type": "hedge", "x": 415.6, "y": -284.3, "size": 4.6},
		{"type": "palm", "x": 372.6, "y": -318.4, "size": 1.1}, {"type": "palm", "x": 383.2, "y": -318.8, "size": 1.25}, {"type": "palm", "x": 412.6, "y": -319.6, "size": 1.15},
		{"type": "palm", "x": 428.6, "y": -319.0, "size": 1.05},
		{"type": "bench", "x": 379.6, "y": -314.6, "rot": 0},
		{"type": "lamp", "x": 382.0, "y": -309.6}, {"type": "lamp", "x": 402.0, "y": -309.4}, {"type": "lamp", "x": 413.6, "y": -297.6}, {"type": "lamp", "x": 372.4, "y": -297.0},
		{"type": "lamp", "x": 390.9, "y": -296.4}, {"type": "lamp", "x": 396.0, "y": -296.4}, {"type": "lamp", "x": 414.6, "y": -285.8},
		{"type": "signpost", "x": 881, "y": -641, "rot": 0, "text": "Mas des Tournesols"},
		{"type": "signpost", "x": 309, "y": -1086, "rot": 0, "text": "Route des Lavandes"},
		{"type": "signpost", "x": -259, "y": -402, "rot": 0, "text": "Port-Mirabelle"},
	],

	# La place de la gare : on y tourne, on s'y assoit, on attend le train.
	"walk_nodes": {"gr_1": [108, -273.6], "gr_2": [120, -273.6], "gr_3": [134, -273.6], "gr_4": [148, -273.2], "gr_5": [149.6, -266.6], "gr_6": [130, -258.4], "gr_7": [112, -257.4], "gr_8": [101.6, -267.2], "gr_9": [124, -267.4], "gr_10": [149.6, -258.6], "gr_11": [103, -257.2]},
	"walk_links": ["gr_1 gr_2", "gr_2 gr_3", "gr_3 gr_4", "gr_4 gr_5", "gr_5 gr_10", "gr_10 gr_6", "gr_6 gr_7", "gr_7 gr_11", "gr_11 gr_8", "gr_8 gr_1", "gr_9 gr_2", "gr_9 gr_5", "gr_9 gr_8"],
	"npc_count": 0,

	# Le fermier du Mas des Tournesols : du travail honnête (data/farm.gd).
	"jobs": {"contacts": [
		{"id": "honore", "x": 486.4, "y": -588.6, "facing": 90, "name": "Honoré",
			"look": {"skin": "#c68c62", "shirt": "#c9d6dd", "pants": "#3f5f8a", "hair": "#d9d4c8", "hair_style": "sunhat", "outfit": "tee", "shoes": "#4a3626", "build": 1.18, "scale": 1.02}},
	], "drops": []},

	"traffic": {"loops": [
		{"nodes": ["vr_s", "vr_w", "vr_wv", "vr_nw", "vr_n1", "vr_n2", "vr_ne", "vr_e", "vr_se", "vr_mid"], "cars": 8, "cruise": 19.0,
			"mix": {"citadine": 3, "berline": 3, "camionnette": 2, "pickup": 3, "cabriolet": 1}},
		{"nodes": ["vr_s", "vr_foot", "v_gate", "v_p", "v_e", "vr_mas", "vr_mid"], "cars": 3, "cruise": 11.0,
			"mix": {"citadine": 3, "camionnette": 2, "pickup": 4, "tracteur": 2}},
		{"nodes": ["vr_wv", "vr_fig", "vr_foot", "v_gate", "v_p", "v_e", "vr_lav", "vr_n2", "vr_n1", "vr_nw"], "cars": 3, "cruise": 12.0,
			"mix": {"citadine": 3, "camionnette": 2, "pickup": 4, "tracteur": 2}},
		{"nodes": ["n_e", "vr_s", "vr_w", "h_nw", "r_n", "h_ne", "n_w", "n_c"], "cars": 3, "cruise": 12.0,
			"mix": {"citadine": 3, "berline": 3, "taxi": 1, "cabriolet": 2}},
	]},
}
