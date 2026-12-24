extends RefCounted
## COURSES ET RALLYE (étape 41, lot B) : parcours, adversaires, primes et réglages. La logique est dans
## scripts/game/race_side.gd (inscriptions, palmarès, duels) et scripts/game/race/race_run.gd (une course).
##
## Une course : name, area, kind « loop » (tours) ou « sprint », laps, via (carrefours dans l'ordre : les rues entre eux
## se trouvent toutes seules ; un tour finit par son premier carrefour), hours, level (1 facile … 4), rivals (au plus 5),
## fee (mise), prize [1er, 2e, 3e] en argent sale, tag (une phrase), cops (étoiles à mi-course, 0 : tranquille), needs (podiums à avoir).
## line : où l'on trace la ligne de départ (une ligne droite, avec une place dégagée au nord pour le bureau).
## track : les chemins de terre sont permis.

const RACES := {
	"port": {"name": "La Boucle du Vieux-Port", "area": "Les Quais", "kind": "loop", "line": [336, 76], "laps": 3, "via": ["b_2", "d_ne", "d_e", "q_ne", "q_n", "b_2"],
		"hours": [19, 5], "level": 1, "rivals": ["nino", "gomme", "lola"], "fee": 40, "prize": [260, 140, 70], "cops": 0,
		"tag": "Large, court, cinq virages à angle droit : parfait pour commencer."},
	"plage": {"name": "La Promenade", "area": "Plage des Guimauves", "kind": "loop", "line": [-111, 175], "laps": 3, "via": ["n_w1", "a1", "a2", "a3", "pw", "pc", "pe", "n_w2", "n_w1"],
		"hours": [19, 5], "level": 1, "rivals": ["lola", "gomme", "crampon", "nino"], "fee": 60, "prize": [340, 180, 90], "cops": 0,
		"tag": "Le long de la mer, puis derrière les villas. On freine tard, la plage est molle."},
	"biscuit": {"name": "Four à Fond", "area": "Zone Biscuit", "kind": "loop", "line": [140, -35], "laps": 3, "via": ["s2", "e1", "n_e", "n_c", "n_w", "w1", "s1", "s2"],
		"hours": [20, 5], "level": 2, "rivals": ["mado", "nino", "crampon", "lola"], "fee": 100, "prize": [520, 280, 140], "cops": 0,
		"tag": "Autour de la biscuiterie : une descente, une chicane, et les Lapins qui sifflent."},
	"docks": {"name": "Nuit sur les Docks", "area": "Port de commerce", "kind": "loop", "line": [664, 138], "laps": 2, "via": ["d_ne", "p_nw", "p_n", "p_ne", "p_e", "p_c", "p_w", "d_e", "d_ne"],
		"hours": [21, 5], "level": 2, "rivals": ["crampon", "mado", "gomme", "lola"], "fee": 120, "prize": [640, 340, 170], "cops": 1,
		"tag": "Des lignes droites à perte de vue. Quelqu'un finit toujours par appeler la police."},
	"corniche": {"name": "Le Grand Tour", "area": "Vieux-Carillon", "kind": "loop", "line": [80, 211], "laps": 2,
		"via": ["n_w2", "k2", "q_sw", "q_nw", "j_e", "c_e", "c_ne", "c_nw", "j_nw", "n_w1", "n_w2"],
		"hours": [21, 5], "level": 3, "rivals": ["mado", "lola", "nino", "gomme", "crampon"], "fee": 180, "prize": [900, 480, 240], "cops": 0,
		"tag": "La corniche, les quais, la montée, la place : toute la vieille ville d'un seul souffle."},
	"pralines": {"name": "Les Lacets du Maire", "area": "Hauts-Pralines", "kind": "loop", "line": [-193, -69], "laps": 2, "via": ["h_s", "h_sw", "h_nw", "r_n", "h_ne", "n_w", "w1", "r_e", "h_s"],
		"hours": [22, 5], "level": 3, "rivals": ["lola", "mado", "gomme", "nino"], "fee": 220, "prize": [1100, 600, 300], "cops": 1,
		"tag": "On grimpe, on tourne, on redescend. Les vigiles détestent ça."},
	"nationale": {"name": "La Nationale", "area": "Val-Réglisse", "kind": "loop", "line": [240, -308], "laps": 1,
		"via": ["vr_s", "vr_w", "vr_wv", "vr_nw", "vr_n1", "vr_n2", "vr_ne", "vr_e", "vr_se", "vr_mid", "vr_s"],
		"hours": [20, 5], "level": 4, "rivals": ["comete", "lola", "mado", "crampon", "nino"], "fee": 400, "prize": [2400, 1200, 600], "cops": 2, "needs": 4,
		"tag": "Trois kilomètres et demi à fond, et la Comète, que personne n'a jamais battue."},
	# La seule course honnête : au circuit, en plein jour, primes en argent propre (scripts/game/places/circuit.gd).
	"restanques": {"name": "Coupe des Restanques", "area": "Circuit des Restanques", "kind": "loop", "line": [548, -778.5], "laps": 4, "via": ["ck_a", "ck_b", "ck_c", "ck_a"],
		"hours": [9, 19], "level": 2, "rivals": ["gomme", "lola", "mado", "crampon"], "fee": 120, "prize": [900, 480, 240], "cops": 0, "clean": true, "bare": true,
		"desk": [533.0, -793.6, 90.0], "clerk": "Raoul Chrono", "loan": ["Courir dans la berline du circuit", "Elle a fait quarante coupes. Elle n'en a gagné aucune.", "la berline du circuit", "#2a8f96"],
		"tag": "Quatre tours, une vraie piste, de vraies tribunes. Et des primes qu'on peut montrer à la banque."},
}
const ORDER := ["port", "plage", "biscuit", "docks", "corniche", "pralines", "nationale", "restanques"]

## Les adversaires. pace : part de la vitesse de pointe de sa voiture ; nerve : part de l'adhérence qu'il ose prendre dans
## les virages ; lane : sa ligne (−1 gauche … 1 droite) ; slip : fautes par minute.
const RIVALS := {
	"nino": {"name": "Nino Court-Jus", "car": "puce", "color": "#e0b32e", "pace": 0.9, "nerve": 0.5, "lane": -0.4, "slip": 1.1,
		"grid": ["Je l'ai bricolée toute la nuit. Elle fume un peu.", "Si ça sent le grillé, c'est normal."], "win": "Qui c'est, le plus rapide ?", "lose": "Un fusible. C'était un fusible."},
	"gomme": {"name": "Professeur Gomme", "car": "mesange", "color": "#dfe6e2", "pace": 0.94, "nerve": 0.46, "lane": 0.2, "slip": 0.2,
		"grid": ["La trajectoire, jeune ami. Tout est dans la trajectoire.", "J'ai calculé. Vous finissez deuxième."], "win": "Conforme à mes calculs.", "lose": "Je dois revoir mes calculs."},
	"lola": {"name": "Lola Cent-à-l'Heure", "car": "cabriolet", "color": "#c63d2f", "pace": 0.93, "nerve": 0.5, "lane": 0.5, "slip": 0.7,
		"grid": ["Regarde bien l'arrière de ma voiture, tu vas le voir longtemps.", "Je suis garée en double file. On fait vite ?"], "win": "Trop facile, mon chou.", "lose": "J'avais une poussière dans l'œil."},
	"mado": {"name": "Mado Frein-à-Main", "car": "berline", "color": "#d9772b", "pace": 0.96, "nerve": 0.56, "lane": -0.6, "slip": 0.9,
		"grid": ["Je ne tourne pas, moi. Je glisse.", "Reste pas derrière dans les virages, je prends toute la place."], "win": "La gomme, c'est fait pour être brûlée !", "lose": "J'ai glissé un peu loin."},
	"crampon": {"name": "Les frères Crampon", "car": "maquis", "color": "#4d6a45", "pace": 0.97, "nerve": 0.52, "lane": 0.0, "slip": 0.5,
		"grid": ["Mon frère dit qu'on te pousse dehors. Moi je dis bonjour d'abord.", "On n'a pas de clignotants. On a un pare-buffle."], "win": "Mon frère dit : dommage !", "lose": "Mon frère boude."},
	"comete": {"name": "La Comète", "car": "fleche", "color": "#1f2433", "pace": 0.9, "nerve": 0.52, "lane": 0.3, "slip": 0.15,
		"grid": ["…", "Tu es celui dont on parle."], "win": "…", "lose": "Enfin."},
	"vasco": {"name": "Vasco", "car": "garrigue", "color": "#c4a24a", "pace": 0.97, "nerve": 0.58, "lane": -0.2, "slip": 0.4, "tune": {"engine": 3, "brakes": 2, "tyres": 1},
		"grid": ["Pas de cadeau.", "Regarde loin. Plus loin."], "win": "Un café, serré.", "lose": "Battu chez moi."},
}

## Le rallye du Val-Réglisse : trois spéciales contre la montre, dans la foulée. Les temps des autres sont là, à battre.
## gold / silver / bronze : temps cumulés (s) en voiture ordinaire ; les pénalités s'ajoutent.
const RALLY := {
	"name": "Rallye du Val-Réglisse", "hours": [8, 20], "fee": 150, "prize": [1500, 800, 400],
	"stages": [
		{"name": "Les Vignes", "via": ["vr_s", "rte_s@0.42", "t_vigne", "t_figue", "vr_fig", "vr_wv"], "par": 50.0},
		{"name": "La Bastide", "via": ["vr_foot", "rte_o2@0.6", "t_oliv", "t_wood", "t_bast", "nat4@0.3"], "par": 44.0},
		{"name": "La Ruche et le Moulin", "via": ["nat5@0.42", "t_ruche", "vr_lav", "v_e", "vr_mas", "rte_e2@0.72", "t_berg", "t_moulin", "nat7@0.42"], "par": 92.0},
	],
	# Les autres équipages : part du temps de référence.
	"crews": [["Vasco / Pépé", 1.0], ["Mado / sa sœur", 1.05], ["Crampon / Crampon", 1.11], ["Gomme / le stagiaire", 1.17], ["Nino / personne", 1.27]],
}
## Secondes ajoutées par balise renversée, et par remise en piste.
const FAULT := 2.0
const RESET := 5.0

## Duel au feu rouge : chance par arrêt au feu, mise, longueur du trajet (m).
const DUEL := {"chance": 0.16, "every": 240.0, "bet": 80, "run": [420.0, 800.0], "wait": 7.0}

## Départ : s entre deux chiffres ; fenêtre du départ canon autour du top (s) ; en dessous de EARLY avant le top, ça patine.
const BEAT := 0.95
const PERFECT := [-0.22, 0.2]
const EARLY := -0.7
const BOOST := 5.0

## Élastique : à LEASH mètres d'écart, un rival va plus vite ou moins vite de cette part (virages, ligne droite).
const LEASH := 70.0
const BAND := [0.15, 0.1]

## Hors du parcours : à partir de cet écart au bord de la route (m), et délai avant de proposer la remise en piste (s).
const OFF := 7.0
const OFF_WAIT := 1.6

## Où l'on s'inscrit : à côté de la ligne de départ ; pour le rallye, chez Vasco.
const DESK := {"vasco_desk": [359.0, -299.0]}
const STARTER := {"name": "Zaza", "say": ["Belle nuit pour rouler, non ?", "Les freins, c'est au bout de la rue. Façon de parler."]}
const CHIEF := {"name": "Raoul Chrono", "say": ["Le chrono ne ment pas. Les pilotes, si.", "Un tour propre vaut mieux que trois tours dans l'herbe.", "La grande roue, là-haut ? Elle vient du tracteur de mon grand-père."]}
const CLERK := {"name": "Commissaire Bidon", "say": ["Le casque est conseillé. Les freins aussi.", "Trois spéciales. Une seule carte. Ne la perdez pas."]}
