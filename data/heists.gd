## LES COUPS (étape 38) — décisions du porteur : une échelle ouverte de cinq niveaux, tout accessible dès le départ ;
## chaque niveau ajoute une protection et rapporte bien plus ; les gestes se font à la main, pendant que le jeu
## continue ; le repérage de jour et les coups de pouce de La Fouine sont facultatifs.
##
## Ici se règle toute la difficulté : la logique est dans scripts/entities/heists.gd (et heist_touch.gd pour les
## gestes), l'affichage dans scripts/render/heist_view.gd. Positions en mètres depuis le coin nord-ouest de la
## boutique (toutes ont leur porte au sud).

## Réglages de chaque niveau (1 à 5).
##   spot / cam : secondes en plein dans la lumière d'un vigile, ou d'une caméra, avant l'alarme ;
##   sweep : [demi-angle balayé par les caméras (rad), secondes pour un aller-retour] ;
##   pins, green : serrure à crocheter (goupilles, largeur de la zone verte) ;
##   dial, near : molette du coffre (chiffres, tolérance en crans sur 100) ;
##   drill : secondes de perceuse posée seule ; à la main, bien dosée, deux fois et demie plus vite ;
##   band : largeur de la bonne zone de la perceuse et du coupe-verre ;
##   shutter : le rideau de fer tombe tant de secondes après l'alarme (0 : pas de rideau) ;
##   power : le courant coupé au boîtier le reste tant de secondes ; days : journées avant de pouvoir y revenir.
const LEVELS := {
	1: {"spot": 1.6, "cam": 1.7, "sweep": [0.55, 7.0], "pins": 2, "green": 0.26, "dial": 0, "near": 3.0, "drill": 16.0, "band": 0.34,
		"shutter": 0.0, "power": 150.0, "days": 2.0},
	2: {"spot": 1.4, "cam": 1.4, "sweep": [0.65, 6.4], "pins": 3, "green": 0.23, "dial": 3, "near": 3.0, "drill": 22.0, "band": 0.32,
		"shutter": 0.0, "power": 150.0, "days": 2.0},
	3: {"spot": 1.15, "cam": 1.2, "sweep": [0.75, 5.6], "pins": 3, "green": 0.2, "dial": 4, "near": 2.6, "drill": 28.0, "band": 0.28,
		"shutter": 16.0, "power": 120.0, "days": 3.0},
	4: {"spot": 1.0, "cam": 1.0, "sweep": [0.8, 5.0], "pins": 4, "green": 0.18, "dial": 0, "near": 2.4, "drill": 28.0, "band": 0.24,
		"shutter": 12.0, "power": 90.0, "days": 3.0},
	5: {"spot": 0.85, "cam": 0.9, "sweep": [0.8, 4.6], "pins": 5, "green": 0.16, "dial": 4, "near": 2.2, "drill": 34.0, "band": 0.24,
		"shutter": 14.0, "power": 45.0, "days": 4.0},
}

## Rondes de nuit d'une agence : le tour complet par le hall et le vestiaire ; et celle des bureaux (niveau 3).
const AGENCY_ROUND := [[2.0, 7.6], [28.0, 7.6], [23.2, 7.6], [23.2, 10.6], [26.3, 12.2], [26.3, 14.9], [25.6, 17.0], [15.0, 17.6], [4.8, 17.6], [15.0, 17.6],
	[25.6, 17.0], [26.3, 14.9], [26.3, 12.2], [23.2, 10.6], [23.2, 7.6]]
const AGENCY_ROUND_2 := [[10.4, 11.7], [19.6, 11.7], [15.0, 11.7], [15.0, 7.6], [6.4, 7.6], [6.4, 10.4], [6.4, 7.6], [15.0, 7.6], [15.0, 11.7]]

## Chaque coup.
##   crime : ce que l'alarme déclenche (data/rules.gd) — 2, 3, 3, 4 puis 5 étoiles ;
##   cameras : [x, y, x visé, y visé] ; guards : gardes de jour [x, y, cap] ; rounds : ronde de chaque vigile de nuit ;
##   lasers : faisceaux de nuit {a, b, low (se saute), on / off / at (clignote), slide [dx, dy], time (va et vient)} ;
##   glass : coups pour briser une vitrine (blindée au-dessus de 1) ; safe : serrures du coffre, dans l'ordre ;
##   backup : groupe de secours (le courant revient vite) et où l'éteindre ; loot, cash, gold, jewels, crown : butin.
const SITES := {
	"coquillage": {"level": 1, "crime": "heist_small", "gain": 2000, "glass": 1, "jewels": [260, 420],
		"cameras": [[0.6, 0.6, 6.0, 6.5]], "guards": [], "rounds": [], "lasers": [], "safe": []},
	# Les banques (étape 41) : positions dans la grande salle (data/banks.gd, HALLS), plan non retourné.
	"banque_plage": {"level": 2, "crime": "bank_heist", "gain": 7000, "safe": ["dial"], "cash": [1200, 1800], "gold": [2200, 2800],
		"cameras": [[29.4, 14.1, 20.0, 18.0], [11.2, 6.7, 15.5, 8.2], [0.6, 8.6, 8.0, 7.2]], "guards": [[5.0, 15.0, 60]],
		"rounds": [AGENCY_ROUND], "lasers": []},
	"banque_carillon": {"level": 2, "crime": "bank_heist", "gain": 7000, "safe": ["dial"], "cash": [1200, 1800], "gold": [2200, 2800],
		"cameras": [[29.4, 14.1, 20.0, 18.0], [18.8, 6.7, 14.5, 8.2], [29.4, 8.6, 22.0, 7.2]], "guards": [[5.0, 15.0, 60]],
		"rounds": [AGENCY_ROUND], "lasers": []},
	"banque_biscuit": {"level": 3, "crime": "bank_heist", "gain": 12500, "safe": ["dial"], "cash": [2100, 2700], "gold": [4800, 5600],
		"cameras": [[29.4, 14.1, 20.0, 18.0], [11.2, 6.7, 15.5, 8.2], [0.6, 8.6, 8.0, 7.2], [29.4, 8.6, 22.0, 7.2], [21.1, 9.5, 14.0, 11.5]],
		"guards": [[5.0, 15.0, 60], [23.0, 21.0, 270]], "rounds": [AGENCY_ROUND, AGENCY_ROUND_2],
		"lasers": [{"a": [12.4, 6.4], "b": [12.4, 8.8], "on": 2.0, "off": 1.5}, {"a": [17.6, 6.4], "b": [17.6, 8.8], "low": true},
			{"a": [10.7, 4.4], "b": [19.3, 4.4], "low": true}]},
	"banque_quais": {"level": 3, "crime": "bank_heist", "gain": 12500, "safe": ["dial"], "cash": [2100, 2700], "gold": [4800, 5600],
		"cameras": [[29.4, 14.1, 20.0, 18.0], [18.8, 6.7, 14.5, 8.2], [0.6, 8.6, 8.0, 7.2], [29.4, 8.6, 22.0, 7.2], [8.9, 9.5, 16.0, 11.5]],
		"guards": [[5.0, 15.0, 60], [23.0, 21.0, 270]], "rounds": [AGENCY_ROUND, AGENCY_ROUND_2],
		"lasers": [{"a": [17.8, 6.4], "b": [17.8, 8.8], "low": true, "slide": [-3.0, 0.0], "time": 5.0},
			{"a": [12.2, 6.4], "b": [12.2, 8.8], "on": 1.8, "off": 1.4}, {"a": [10.7, 3.6], "b": [19.3, 3.6], "on": 1.8, "off": 1.3}]},
	"perle": {"level": 4, "crime": "heist_crown", "gain": 18000, "glass": 3, "jewels": [1500, 2100], "crown": [6800, 7600],
		"cameras": [[0.6, 0.6, 6.0, 6.0], [7.9, 6.9, 2.0, 3.0]], "guards": [[6.9, 6.3, 180]],
		"rounds": [[[1.7, 6.2], [6.8, 6.2], [6.6, 3.5], [1.8, 3.5]]],
		"loot": [["crown", 7.5, 1.1]], "safe": [],
		"lasers": [{"a": [6.1, 2.55], "b": [8.2, 2.55], "low": true}, {"a": [0.3, 2.5], "b": [2.4, 2.5], "on": 1.8, "off": 1.4},
			{"a": [6.3, 1.2], "b": [6.3, 2.2], "on": 1.6, "off": 1.4, "at": 0.8}]},
	"banque_mirabelle": {"level": 5, "crime": "bank_heist_big", "gain": 42000, "safe": ["drill", "dial"], "cash": [2700, 3500], "gold": [7200, 8600],
		"cameras": [[0.6, 20.7, 9.0, 25.0], [43.4, 20.7, 35.0, 25.0], [22.0, 15.6, 15.0, 17.4], [16.4, 14.6, 21.0, 10.8], [15.5, 0.6, 13.8, 7.0],
			[28.6, 0.6, 30.2, 7.0], [43.4, 15.6, 36.0, 17.2]],
		"guards": [[4.8, 23.4, 45], [39.4, 23.4, 135], [20.0, 30.6, 270], [29.8, 2.0, 90]],
		"rounds": [[[4.4, 24.5], [19.8, 24.5], [19.8, 27.4], [24.2, 27.4], [24.2, 24.5], [39.6, 24.5], [39.6, 30.0], [4.4, 30.0]],
			[[14.2, 1.6], [14.2, 16.2], [29.8, 16.2], [29.8, 1.6], [29.8, 16.2], [14.2, 16.2]],
			[[22.0, 16.2], [22.0, 10.4], [18.0, 10.4], [26.0, 10.4], [22.0, 10.4], [22.0, 16.2], [38.6, 16.2], [38.6, 18.8], [38.6, 16.2]]],
		"backup": [34.6, 4.7],
		"lasers": [{"a": [12.8, 9.4], "b": [15.6, 9.4], "low": true, "slide": [0.0, -3.2], "time": 6.5},
			{"a": [16.1, 13.0], "b": [27.9, 13.0], "on": 1.8, "off": 1.3},
			{"a": [16.1, 9.0], "b": [27.9, 9.0], "low": true}, {"a": [16.1, 3.1], "b": [27.9, 3.1], "on": 1.6, "off": 1.2}]},
}
## Du plus facile au plus dur (le téléphone les range ainsi).
const ORDER := ["coquillage", "banque_plage", "banque_carillon", "banque_biscuit", "banque_quais", "perle", "banque_mirabelle"]

## L'infiltration des grandes salles (étape 41) :
## jusqu'où un employé remarque un inconnu derrière les guichets (m) ; à quelle distance et en combien de temps un garde
## finit par trouver louche quelqu'un en tenue ; combien de temps on a pour ressortir quand on en est prié (s).
const STAFF_SIGHT := 7.5
const CLOSE_LOOK := 2.6
const CLOSE_TIME := 4.0
const ASK_TIME := 9.0
## Une arme en main : ceux qui la voient d'aussi près se couchent ; laissés seuls tant de secondes, ils donnent l'alarme.
const AWE := 8.0
const COWED := 7.0
## Une arme sortie dans la salle : au bout de tant de secondes, un guichetier finit par appuyer sur le bouton (sauf alarme débranchée).
const SIEGE := 14.0
## Une porte à badge reste ouverte tant de secondes derrière celui qui vient de passer.
const DOOR_HOLD := 1.7
## Le garde des écrans n'entend qu'un bruit tout proche (m).
const WATCHER_HEARS := 9.0
## Gestes (s) : prendre un badge, se changer, copier le code, débrancher l'alarme, soulever la plaque, poser la charge.
const PICKPOCKET := 0.6
const CHANGE := 1.6
const COPY := 4.0
const MUTE := 3.0
const HATCH := 2.6
const PLANT := 1.6
## La charge saute au bout de tant de secondes, et blesse jusqu'à tant de mètres.
const CHARGE := 4.5
const BLAST := 4.5

## Portée des caméras (m) : la zone rouge au sol dit exactement jusqu'où.
const CAMERA_REACH := 6.5
## La jauge « repéré » redescend de tant par seconde quand plus personne ne regarde ; à WARY, le vigile vient voir.
const CALM := 0.45
const WARY := 0.4
## Un vigile assommé, découvert par un autre : secondes avant qu'il donne l'alerte.
const FOUND := 3.0
## Se glisser entre deux clignotements : un faisceau touche à cette distance (m) ; on passe au-dessus d'un bas à cette hauteur.
const BEAM := 0.3
const LOW_BEAM := 0.35
## Relever le rideau de fer : avec le pied-de-biche, ou à la force des bras.
const LIFT := {"crowbar": 3.0, "hands": 7.0}

## Ce qu'on apprend en visitant de jour, une chose toutes les tant de secondes (une fois dans la boutique, sans arme
## ni masque). La ronde des vigiles et le code ne s'apprennent qu'auprès de La Fouine.
const LOOK_TIME := 2.2
const FACTS := {
	"cameras": "Caméras qui balaient la salle", "guards": "Gardes armés le jour", "glass": "Vitrines blindées", "lasers": "Faisceaux laser la nuit",
	"shutter": "Rideau de fer après l'alarme", "safe": "Coffre à molette", "double": "Coffre blindé : à percer, puis molette",
	"backup": "Groupe de secours : le courant revient vite", "rounds": "Vigiles de nuit", "watcher": "Un garde devant les écrans des caméras",
}
## Les façons de passer sans bruit, dans une grande banque.
const WAYS := {
	"badge": "les employés ouvrent les portes avec leur badge ; elles restent ouvertes un instant derrière eux",
	"uniform": "les employés ont une tenue de la maison ; il y en a au vestiaire",
	"sewer": "la plaque d'égout du trottoir mène au local technique (pied-de-biche)",
	"code": "le code du coffre est dans l'ordinateur du directeur, qui va souvent au café",
	"panel": "l'alarme se débranche dans le local technique",
}
## Les mêmes, en quelques mots, pour la fiche du coup.
const WAYS_SHORT := {
	"badge": "Un badge à prendre sur un employé", "uniform": "Une tenue de la maison au vestiaire", "sewer": "L'égout mène au local technique",
	"code": "Le code du coffre est chez le directeur", "panel": "L'alarme se débranche au local technique",
}
## Coups de pouce vendus par La Fouine, pour un coup donné : [nom, prix par niveau, ce que ça fait].
const TIPS := {
	"plan": ["Le plan", 60, "Toutes les protections, notées dans ton téléphone."],
	"rounds": ["Les rondes", 80, "Le chemin des vigiles de nuit se dessine au sol."],
	"code": ["Le code", 130, "La porte de service s'ouvre sans serrure à crocheter, et le premier chiffre du coffre est donné."],
}
