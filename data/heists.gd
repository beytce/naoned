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

## Chaque coup.
##   crime : ce que l'alarme déclenche (data/rules.gd) — 2, 3, 3, 4 puis 5 étoiles ;
##   cameras : [x, y, x visé, y visé] ; guards : gardes de jour [x, y, cap] ; rounds : ronde de chaque vigile de nuit ;
##   lasers : faisceaux de nuit {a, b, low (se saute), on / off / at (clignote), slide [dx, dy], time (va et vient)} ;
##   glass : coups pour briser une vitrine (blindée au-dessus de 1) ; safe : serrures du coffre, dans l'ordre ;
##   backup : groupe de secours (le courant revient vite) et où l'éteindre ; loot, cash, gold, jewels, crown : butin.
const SITES := {
	"coquillage": {"level": 1, "crime": "heist_small", "gain": 2000, "glass": 1, "jewels": [260, 420],
		"cameras": [[0.6, 0.6, 6.0, 6.5]], "guards": [], "rounds": [], "lasers": [], "safe": []},
	"banque_plage": {"level": 2, "crime": "bank_heist", "gain": 7000, "safe": ["dial"], "cash": [1200, 1800], "gold": [2200, 2800],
		"cameras": [[0.6, 7.8, 9.0, 11.5], [13.4, 3.7, 5.0, 6.0]], "guards": [[2.6, 9.6, 0]],
		"rounds": [[[2.0, 9.4], [12.4, 9.4], [12.2, 11.2], [4.4, 11.0]]], "lasers": []},
	"banque_carillon": {"level": 2, "crime": "bank_heist", "gain": 7000, "safe": ["dial"], "cash": [1200, 1800], "gold": [2200, 2800],
		"cameras": [[13.4, 8.0, 5.0, 11.5], [0.6, 3.7, 9.0, 6.0]], "guards": [[2.6, 9.6, 0]],
		"rounds": [[[12.4, 8.6], [2.0, 8.8], [4.4, 11.0], [12.2, 11.2]]], "lasers": []},
	"banque_biscuit": {"level": 3, "crime": "bank_heist", "gain": 12500, "safe": ["dial"], "cash": [2100, 2700], "gold": [4800, 5600],
		"cameras": [[0.6, 7.8, 9.0, 11.5], [13.4, 12.3, 5.0, 9.0], [13.4, 3.7, 5.0, 6.0]], "guards": [[2.6, 9.6, 0], [12.6, 10.4, 180]],
		"rounds": [[[2.0, 9.4], [12.4, 9.4], [12.2, 11.2], [4.4, 11.0]], [[3.9, 6.2], [8.4, 6.2], [9.0, 4.8], [12.6, 4.8], [12.6, 4.1], [6.5, 4.1]]],
		"lasers": [{"a": [0.3, 5.5], "b": [13.7, 5.5], "on": 2.0, "off": 1.5}, {"a": [5.4, 4.1], "b": [8.6, 4.1], "low": true}]},
	"banque_quais": {"level": 3, "crime": "bank_heist", "gain": 12500, "safe": ["dial"], "cash": [2100, 2700], "gold": [4800, 5600],
		"cameras": [[13.4, 8.0, 5.0, 11.5], [0.6, 11.0, 9.0, 9.0], [0.6, 3.7, 9.0, 6.0]], "guards": [[2.6, 9.6, 0], [12.6, 10.4, 180]],
		"rounds": [[[12.4, 8.6], [2.0, 8.8], [4.4, 11.0], [12.2, 11.2]], [[12.6, 4.1], [12.6, 5.0], [9.0, 4.8], [8.4, 6.2], [3.9, 6.2], [6.5, 4.1]]],
		"lasers": [{"a": [4.2, 5.6], "b": [13.7, 5.6], "low": true, "slide": [0.0, -1.2], "time": 5.0},
			{"a": [5.7, 3.3], "b": [8.3, 3.3], "on": 1.8, "off": 1.4}]},
	"perle": {"level": 4, "crime": "heist_crown", "gain": 18000, "glass": 3, "jewels": [1500, 2100], "crown": [6800, 7600],
		"cameras": [[0.6, 0.6, 6.0, 6.0], [7.9, 6.9, 2.0, 3.0]], "guards": [[6.9, 6.3, 180]],
		"rounds": [[[1.7, 6.2], [6.8, 6.2], [6.6, 3.5], [1.8, 3.5]]],
		"loot": [["crown", 7.5, 1.1]], "safe": [],
		"lasers": [{"a": [6.1, 2.55], "b": [8.2, 2.55], "low": true}, {"a": [0.3, 2.5], "b": [2.4, 2.5], "on": 1.8, "off": 1.4},
			{"a": [6.3, 1.2], "b": [6.3, 2.2], "on": 1.6, "off": 1.4, "at": 0.8}]},
	"banque_mirabelle": {"level": 5, "crime": "bank_heist_big", "gain": 42000, "safe": ["drill", "dial"], "cash": [2700, 3500], "gold": [7200, 8600],
		"cameras": [[0.6, 9.8, 12.0, 13.0], [19.4, 14.4, 8.0, 11.0], [0.6, 4.5, 10.0, 7.5], [19.4, 4.5, 10.0, 7.5]],
		"guards": [[3.0, 11.8, 0], [18.2, 12.6, 180], [8.4, 10.6, 90]],
		"rounds": [[[1.8, 10.6], [9.0, 10.6], [9.0, 12.8], [1.8, 12.8]], [[18.4, 13.2], [11.0, 13.2], [11.0, 10.6], [18.4, 10.6]],
			[[2.0, 7.9], [8.4, 7.9], [9.2, 6.8], [13.4, 6.8], [13.4, 5.0], [2.0, 5.0]]],
		"backup": [18.9, 7.9],
		"lasers": [{"a": [0.3, 8.0], "b": [14.0, 8.0], "low": true, "slide": [0.0, -2.4], "time": 6.5},
			{"a": [8.7, 4.2], "b": [11.3, 4.2], "on": 1.8, "off": 1.3},
			{"a": [7.4, 0.8], "b": [7.4, 3.7], "on": 1.6, "off": 1.2}, {"a": [12.6, 0.8], "b": [12.6, 3.7], "low": true}]},
}
## Du plus facile au plus dur (le téléphone les range ainsi).
const ORDER := ["coquillage", "banque_plage", "banque_carillon", "banque_biscuit", "banque_quais", "perle", "banque_mirabelle"]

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
	"backup": "Groupe de secours : le courant revient vite", "rounds": "Vigiles de nuit",
}
## Coups de pouce vendus par La Fouine, pour un coup donné : [nom, prix par niveau, ce que ça fait].
const TIPS := {
	"plan": ["Le plan", 60, "Toutes les protections, notées dans ton téléphone."],
	"rounds": ["Les rondes", 80, "Le chemin des vigiles de nuit se dessine au sol."],
	"code": ["Le code", 130, "La porte de service s'ouvre sans serrure à crocheter, et le premier chiffre du coffre est donné."],
}
