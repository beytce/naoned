extends RefCounted
## Le Relais du Soleil (étape 41, lot E) : la station-service de la nationale. Places, prix, horaires, phrases.
## Tout est en mètres réels, sur la carte ; la piste, la boutique et les objets fixes sont dans data/zones/campagne.gd.

const HEART := [401.0, -300.0]
## Pompes : où, vers où elles regardent (1 : sud, -1 : nord).
const PUMPS := [[385.7, -296.4, 1], [388.3, -296.4, -1], [398.7, -296.4, 1], [401.3, -296.4, -1]]
## Places devant les pompes : [x, y, pompe]. Les deux du nord sont derrière les îlots.
const SLOTS := [[387.0, -293.2, 0], [387.0, -299.6, 1], [400.0, -293.2, 2], [400.0, -299.6, 3]]
## Dessus de l'îlot, au-dessus de la piste.
const ISLAND := 0.19
## Où attend le pompiste, et d'où il regarde venir les gens.
const POST := [393.4, -303.4]
const TOTEM := [408.4, -285.0]

## Le lavage : l'axe du portique, d'où il part (au nord), jusqu'où il va, le milieu de la place.
const WASH := {"x": 419.0, "rest": -312.6, "end": -301.4, "spot": -306.4}
## La borne d'air et sa place.
const AIR := {"at": [374.2, -304.4], "spot": [377.2, -304.2]}

const PRICES := {"fuel": 25, "wash": 20, "tyre": 10, "dent": 1.2}
## Le « Super Soleil » : un moteur plus vif pendant trois minutes.
const SUPER := {"time": 180.0, "speed": 1.05, "accel": 1.22}
## Le pompiste redresse la tôle à coups de maillet : jusqu'à ce pourcentage, pas plus (la carrosserie fait mieux).
const MEND_TO := 70.0

## Remplir : litres, durée ; laver : durée d'un passage.
const FILL := {"litres": 31.4, "time": 5.2}
const PASS := 3.6

## Une pompe touchée fuit, prend feu, puis saute ; elle peut entraîner la voisine.
const BOOM := {"fuse": 2.4, "chain": 5.5, "burn": 34.0, "ram": 5.5}

## Clients : un de temps en temps, trois au plus.
const CLIENTS := {"near": 130.0, "every": [9.0, 20.0], "max": 3, "styles": {"thalie": 3, "b802": 3, "koa": 2, "baroud": 2, "valsette": 1, "k3": 1, "granit": 1, "mesange": 2, "citadine": 3, "garrigue": 2, "cigale": 2, "berline": 2, "tramontane": 2, "comtesse": 1, "camionnette": 1, "pickup": 1, "puce": 1},
	"colors": ["#e9e2d2", "#7d8a94", "#2f4a6b", "#b8433a", "#3f6a4a", "#d9c08a", "#8fa7b5", "#c98b4a"]}
## La route : par où l'on arrive, le tour de la piste, par où l'on repart (chaque ligne, d'ouest en est).
const STREET := "nat10"
const WAY_IN := [[371.0, -282.0], [376.0, -285.0], [378.6, -289.0]]
## Vers les places du nord : un grand tour par l'ouest de l'îlot.
const WAY_NORTH := [[371.0, -282.0], [374.6, -285.4], [375.6, -290.0], [376.4, -294.6], [379.0, -298.4], [382.6, -299.8]]
const WAY_OUT := [[411.0, -293.6], [421.0, -291.4], [425.6, -286.6], [430.0, -281.6]]
const FROM_WEST := 300.0
const TO_EAST := 505.0

const NAME := "Justin"
const LOOK := {"head": "b", "skin": "#c98f66", "shirt": "#f0dcb4", "coat": "#e8574a", "pants": "#2f7f86", "hair": "#2a211c", "hair_style": "cap", "cap": "#ffc93f", "eyes": "set", "brows": "setsoft",
	"mouth": "setsmile", "outfit": "overalls", "footwear": "boot", "shoes": "#3a2c22", "scale": 1.03, "role": "mechanic"}

const SAY := {
	"hello": ["Bonjour ! Le plein ?", "Soyez le bienvenu au Relais !", "Super Soleil, comme d'habitude ?"],
	"go": ["J'arrive !", "Coupez le contact, je m'en occupe.", "Un plein de soleil, un !"],
	"ding": ["Et voilà, plein comme un œuf !", "Le plein est fait. Bonne route !", "Elle va ronronner."],
	"air": ["Je regarde ça.", "Un petit coup d'air et ça repart."],
	"mended": ["Ce n'est pas joli, mais ça roule.", "Elle tiendra. Doucement dans les virages !"],
	"wash": ["Fermez les vitres !", "Et c'est parti pour la mousse !"],
	"ripped": ["Hé ! Mon tuyau !", "Le pistolet ! Vous avez arraché le pistolet !"],
	"busy": ["Une seconde, je finis avec monsieur-dame."],
	"fire": ["Le feu ! Sauvez-vous !", "Ça va sauter ! Courez !"],
	"broke": ["Il manque de quoi payer, là…"],
	"idle": ["Fait chaud, hein ?", "Le dernier plein avant Calisson !", "On ne fume pas près des pompes, merci."],
}
