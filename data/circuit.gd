extends RefCounted
## LE CIRCUIT DES RESTANQUES (étape 41, lot E) : la piste, les chronos, l'école, la vie des stands. La logique est dans
## scripts/game/places/circuit.gd (chronomètre : scripts/entities/lap_clock.gd ; affichage : scripts/render/circuit_view.gd) ;
## la coupe est une course comme les autres (data/races.gd, « restanques »).

const NAME := "Circuit des Restanques"
const HEART := [545.0, -760.0]
const VIA := ["ck_a", "ck_b", "ck_c", "ck_a"]
## Le portique : on chronomètre d'un passage à l'autre.
const LINE := [548.0, -778.5]
## La vie du circuit apparaît à cette distance (m), et disparaît au-delà de la seconde.
const NEAR := 175.0
const FAR := 215.0
const HOURS := [9, 19]

## Temps à battre (s), et ce que cela rapporte la première fois (argent propre).
const MEDALS := [{"name": "Bronze", "time": 31.0, "gain": 100, "color": "#c98a5a"}, {"name": "Argent", "time": 26.0, "gain": 250, "color": "#cfd6dc"}, {"name": "Or", "time": 22.0, "gain": 600, "color": "#f2c95a"}]
## À plus de tant de mètres du bord, le tour ne compte plus (après une seconde).
const OUT := 2.6
const OUT_TIME := 0.9

## La voiture de l'école, dans le quatrième box.
const SCHOOL := {"style": "fleche", "color": "#d8452f", "label": "la Flèche de l'école", "fee": 40, "at": [517.3, -797.6], "face": 90.0, "leave": 150.0}

## Le directeur de course et l'école : même table.
const CHIEF := {"record": ["Record battu ! Je note, je note !", "Nom d'une bielle ! Refais-moi ça !"],
	"medal": ["Ça, c'est un tour de %s !"], "crash": ["La carrosserie, je la mets sur ta note !"],
	"back": "Ma Flèche ne sort pas du circuit ! Je coupe le contact.", "school": "Elle tire un peu à gauche. Ou c'est toi."}

## Les stands : où une voiture s'arrête (cap à l'est), et le chemin pour y entrer et en sortir.
const PIT_IN := [[456.5, -757.0], [459.5, -770.0], [466.0, -780.5], [474.0, -786.4], [484.0, -790.2], [493.0, -791.4]]
const PIT_OUT := [[524.0, -791.0], [532.0, -787.4], [541.0, -782.6], [553.0, -780.4], [568.0, -779.0], [580.0, -778.6]]
const STOPS := [[498.0, -791.4], [512.0, -791.4]]
## Où la piste laisse entrer aux stands.
const PIT_AT := [457.0, -757.5]

## Les voitures d'essai : elles tournent, rentrent aux stands, repartent.
const CARS := [
	{"style": "garrigue", "color": "#e9b45a", "driver": "Tonin", "pace": 0.92, "nerve": 0.5, "laps": 3},
	{"style": "cabriolet", "color": "#2a8f96", "driver": "Aglaé", "pace": 0.9, "nerve": 0.47, "laps": 4},
]
## Arrêt : temps de travail (s), puis attente au stand.
const STOP := {"work": 4.2, "rest": [9.0, 20.0]}

## Les mécaniciens (combinaison rouge et casquette) et leur place d'attente.
const CREW := {"skin": "#d9a27c", "shirt": "#d8452f", "coat": "#d8452f", "pants": "#d8452f", "hair": "#3a261c", "hair_style": "cap", "cap": "#2f3b52", "outfit": "jacket", "shoes": "#2b2a2e", "scale": 1.0}
const CREW_AT := [[504.6, -794.4], [507.2, -794.2]]
## La voiture en panne du troisième box, et celui qui la soigne.
const WRECK := {"style": "cigale", "color": "#7fa79c", "at": [510.1, -798.0], "face": 90.0, "fixer": [508.0, -796.4]}
const FIXER_SAY := ["Elle a dit « clac ». Une voiture ne devrait jamais dire « clac ».", "Il me manque une vis. Il manque toujours une vis.", "Passe-moi la clé de douze. Non, l'autre clé de douze."]
const CREW_SAY := ["Quatre pneus, quatre secondes. Chronomètre !", "Range tes pieds, ça arrive.", "Aglaé freine trop tard. Tonin, trop tôt."]

## Les commissaires de piste, sur leur estrade (hauteur 0,5 m).
const MARSHALS := [[660.4, -748.0], [445.0, -744.0]]
const MARSHAL := {"skin": "#c68c62", "shirt": "#f3ead6", "coat": "#e88a2e", "pants": "#3a3f4a", "hair": "#2f211c", "hair_style": "cap", "cap": "#e88a2e", "outfit": "hivis", "shoes": "#2b2a2e", "scale": 1.0}
const MARSHAL_SAY := {"walk": ["Hors de la piste ! C'est une piste, pas une promenade !", "Tu veux finir sur un capot ?"], "spin": ["Drapeau jaune !", "Doucement, ça a glissé !"], "idle": ["D'ici, je vois tout. Même les excuses."]}

## Les tribunes : centre de chacune ; six rangs, des bancs de 4,6 m (les mêmes cotes que tools/blender/circuit.py).
const STANDS := [[561.0, -797.0], [588.0, -797.0]]
const ROWS := 6
## Le premier rang (devant), le pas d'un rang, la marche ; hauteur d'une assise.
const ROW := {"y": 2.79, "deep": 0.95, "up": 1.2, "rise": 0.5, "seat": 0.36}
## Part des places prises aux heures ouvertes, et pendant une coupe.
const CROWD := 0.42
const CROWD_CUP := 0.8
## Une vague de temps en temps (s) ; sa vitesse (m/s) et sa largeur (m).
const WAVE := {"every": [22.0, 48.0], "speed": 16.0, "wide": 3.4}
## La place du joueur : le pied de l'escalier de gauche de la première tribune, l'escalier, le rang, l'assise (repère de la tribune).
const SEAT := {"foot": [-6.0, 6.7], "steps": [-6.0, 4.6], "aisle": [-6.0, 2.2], "at": [-7.6, 1.84], "row": 1}
