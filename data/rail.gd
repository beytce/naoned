extends RefCounted
## LA CRÉMAILLÈRE DE CALISSON (étape 41, lot E) : une petite locomotive à vapeur, « La Cigale », pousse deux voitures d'été de
## la gare de Port-Mirabelle au plateau des Lavandes. Tout se règle ici ; la voie est dans data/zones/campagne.gd (rues de
## genre « rail »), la vie dans scripts/game/places/railway.gd.

const FARE := 3
## Vitesse de croisière, démarrage, freinage, arrêt d'urgence (m/s, m/s²).
const CRUISE := 9.0
const PULL := 1.0
const BRAKE := 1.5
const HARD := 3.6

## Les véhicules, de l'aval vers l'amont : distance devant la locomotive, demi-longueur, écart des essieux porteurs.
const CARS := [
	{"model": "rw_loco_0", "at": 0.0, "half": 2.95, "bogie": 0.9},
	{"model": "rw_car_0", "at": 7.25, "half": 4.1, "bogie": 2.5},
	{"model": "rw_car_0", "at": 15.65, "half": 4.1, "bogie": 2.5},
]
const WIDTH := 1.25
## Hauteurs au-dessus du sol : la voie est un peu enfoncée dans son ballast ; plancher des voitures, de la cabine, marchepied.
const SINK := 0.06
const FLOOR := 0.62
const CAB := 0.88
const STEP := 0.3
## Les bancs d'une voiture : le long de la caisse, puis de part et d'autre de l'allée.
const ROWS := [2.55, 1.35, -1.75, -2.95]
const ACROSS := 0.68
## Le mécanicien dans sa cabine (le long, vers la droite).
const DRIVER_AT := Vector2(-1.75, 0.28)

const PAINT_LOCO := {"paint": "#2f8f92", "paint2": "#f2e6c9"}
const PAINT_CARS := [{"paint": "#d8553f", "paint2": "#f4e7c8"}, {"paint": "#e3a63a", "paint2": "#f4e7c8"}]

## Les arrêts : s, place de la locomotive (m depuis le bas ; négatif : depuis le haut) ; wait, secondes à quai ; exit, par où
## l'on arrive et repart à pied ; spots, où l'on attend ; chief : le chef de gare, sur le quai.
const STOPS := [
	{"name": "Port-Mirabelle", "s": 3.7, "wait": 24.0, "exit": [158, -249.6], "chief": [130.2, -274.6],
		"spots": [[113.4, -273.9], [116.4, -273.2], [121.6, -273.9], [125.2, -273.4], [128.0, -274.0]]},
	{"name": "Halte de Calisson", "s": 552.0, "wait": 13.0, "exit": [348, -668],
		"spots": [[402.4, -664.0], [404.2, -669.0], [406.0, -674.2]]},
	{"name": "Les Lavandes", "s": -21.4, "wait": 24.0, "exit": [394, -948],
		"spots": [[378.0, -931.4], [377.8, -936.4], [379.4, -949.4], [381.4, -941.0]]},
]
## Combien voyagent, le jour et la nuit.
const RIDERS := {"day": [5, 8], "night": [1, 3]}

## Passages à niveau : la barrière tombe quand le train est à moins de near mètres ; posée à back mètres du rail.
const GATE := {"near": 62.0, "back": 3.7, "ring": 1.3, "fall": 1.7}

const CHIEF := "Anatole"
const DRIVER := "Huguette"
const CHIEF_LOOK := {"head": "b", "skin": "#d9a27c", "shirt": "#2a5560", "pants": "#22343d", "hair": "#d9d4c8", "hair_style": "customs", "cap": "#d8553f", "band": "#f2e6c9", "outfit": "uniform", "tie": "#7a2f2a",
	"eyes": "set", "brows": "setbushy", "mouth": "setsmile", "beard": "moustache", "body": "b", "shoes": "#1d1e26", "scale": 1.02}
const DRIVER_LOOK := {"head": "f", "skin": "#b87a52", "shirt": "#e9dcc2", "pants": "#35566f", "hair": "#4a2c1c", "hair_style": "beret", "cap": "#2b2f3a", "eyes": "set", "brows": "setsoft", "mouth": "setsmile", "lips": "#a8554b",
	"body": "f", "outfit": "overalls", "shoes": "#3a2d25", "scale": 1.0}

const SAY := {
	"aboard": ["En voiture ! Attention au marchepied !", "En voiture, s'il vous plaît !", "Calisson, Les Lavandes, en voiture !"],
	"arrive": ["Port-Mirabelle ! Tout le monde descend !", "Terminus en bas ! La mer, c'est tout droit."],
	"chief": ["Une crémaillère, c'est un train têtu : il monte.", "La mairie veut fermer la ligne. Qu'ils essaient de l'arrêter.", "La Cigale a cent deux ans. Elle siffle encore juste.", "Le prochain train ? Celui qui arrive."],
	"driver": ["Trois euros, et la vue est comprise.", "Dans la côte, elle tousse. C'est normal, moi aussi.", "On s'accroche au bastingage dans les virages."],
	"off": ["Oh, l'air sent la lavande.", "On a laissé un siège chaud.", "Dépêche, le marché ferme.", "J'ai de la suie plein la chemise."],
	"scared": ["Il est fou !", "Baissez-vous !", "Au secours !"],
	"rails": ["Dégage de la voie !", "Hé ! Le train, c'est moi !"],
}

## Les longues-vues du belvédère : jusqu'où l'on voit (m), vitesse, recul de la vue.
## L'horloge de la gare : x, y du bâtiment, hauteur du cadran, avancée vers le quai.
const CLOCK := [122.0, -291.5, 10.2, 5.62]
const SCOPE := {"at": [[382.0, -927.6], [390.0, -927.6]], "fare": 1, "reach": Vector2(420, 1130), "speed": 46.0, "far": 1.7}
