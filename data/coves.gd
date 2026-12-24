extends RefCounted
## LES CALANQUES (étape 41, lot E) : les plongeoirs, l'épave de la Belle-Meringue, la grotte du Mérou, la vie du Cabanon.
## La logique est dans scripts/game/places/coves.gd et scripts/game/places/smuggler_cave.gd ; le terrain et les objets
## fixes dans data/zones/calanques.gd ; la salle de la grotte dans data/grand.gd (« grotte »).

const NAME := "Les Calanques"
## Le milieu ; la vie du lieu apparaît à cette distance (m) et disparaît au-delà de la seconde.
const HEART := [-440.0, 200.0]
const NEAR := 185.0
const FAR := 225.0

## ——— Les plongeoirs : la dalle, vers où l'on saute (degrés ; 0 : est, 90 : sud), et ce que rapporte le premier plongeon parfait.
const LEAPS := [
	{"at": [-397.4, 233.6], "dir": 45.0, "name": "trois mètres", "pay": 30},
	{"at": [-409.5, 252.5], "dir": 45.0, "name": "six mètres", "pay": 60},
	{"at": [-432.0, 264.7], "dir": 90.0, "name": "neuf mètres", "pay": 120},
]
## Du milieu de la dalle à son bord (m) ; élan, impulsion et pesanteur du saut ; tour en boule et redressement (rad/s).
const LIP := 1.75
const DIVE := {"run": 6.2, "up": 4.6, "out": 4.0, "pull": 12.0, "spin": 11.0, "right": 2.3}
## Écart d'angle à l'entrée dans l'eau : en dessous du premier c'est parfait, du second c'est propre, au-delà c'est un plat.
const CLEAN := [0.34, 0.8]
const FLOP_HURT := 7.0
const JURY := {"high": ["%s ! Le jury est debout !", "%s ! Il a même pas éclaboussé !", "Ça, c'est un %s !"],
	"good": ["%s. Pas mal, pour un touriste.", "%s ! Tends les pointes !", "Allez, %s."],
	"flop": ["Aïe aïe aïe… un zéro pointé.", "Ouh ! Même les oursins ont eu mal.", "Le plat du jour !"]}

## ——— La corde à nœuds : de l'eau à la dalle de trois mètres.
const ROPE := {"sea": [-392.75, 227.6], "edge": [-394.2, 227.6], "land": [-396.7, 227.8], "top": [-393.75, 227.6], "time": 1.7}

## ——— Les plongeurs du coin : ils attendent leur tour, sautent, nagent jusqu'à la corde, recommencent.
const KIDS := [
	{"name": "Nino", "look": {"skin": "#b87a52", "shirt": "#e2b23c", "pants": "#2c6f8c", "hair": "#2a1c14", "hair_style": "tousled", "outfit": "tank", "legs": "shorts", "footwear": "flat", "shoes": "#b87a52", "head": "b", "eyes": "set", "brows": "set", "mouth": "setsmile", "body": "m", "scale": 0.94, "role": "adult"}},
	{"name": "Maïa", "look": {"skin": "#d9a27c", "shirt": "#d2553f", "pants": "#3b4a63", "hair": "#4a2c1c", "hair_style": "ponytail", "outfit": "tank", "legs": "shorts", "footwear": "flat", "shoes": "#d9a27c", "head": "a", "eyes": "setlash", "brows": "set", "mouth": "setsmile", "body": "f", "lips": "#a8464c", "scale": 0.93, "role": "adult"}},
	{"name": "Le grand Sam", "look": {"skin": "#8d5a3a", "shirt": "#efe6d2", "pants": "#c4574a", "hair": "#1f1713", "hair_style": "buzz", "outfit": "tank", "legs": "shorts", "footwear": "flat", "shoes": "#8d5a3a", "head": "c", "eyes": "set", "brows": "set", "mouth": "smirk", "body": "m", "scale": 1.04, "role": "adult"}},
]
const KID_QUEUE := [[-399.6, 230.2], [-401.6, 231.6], [-403.4, 229.8]]
const KID_SAY := ["Trois mètres, c'est pour s'échauffer.", "Regarde-moi ! Regarde ! Tu regardes ?", "Là-haut, il y en a une de neuf. Personne n'y va. Enfin, presque.", "En boule, puis tu t'étires juste avant l'eau.", "La corde est là, si tu tombes. Tout le monde tombe."]

## ——— La crique cachée : les baigneurs (sur leur serviette), Violette Oursin et son établi.
const SUN := [
	{"at": [-505.4, 142.6], "way": 284.0, "sex": "f"}, {"at": [-502.4, 143.6], "way": 262.0, "sex": "m"}, {"at": [-487.4, 143.4], "way": 290.0, "sex": "f"},
]
const SUN_SAY := ["Tu me fais de l'ombre.", "Chut. J'écoute la mer.", "La grotte ? Quelle grotte ? Il n'y a pas de grotte."]
const VIOLETTE := {"skin": "#c68c62", "shirt": "#3b8f96", "coat": "#3b8f96", "pants": "#2b3a4c", "hair": "#6e2f3f", "hair_style": "bun", "outfit": "tank", "legs": "pants", "footwear": "sandal", "shoes": "#6a4a34",
	"head": "d", "eyes": "setlash", "brows": "set", "mouth": "setsmile", "body": "f", "lips": "#a04a4e", "gear": ["goggles"], "gear_color": "#e8a02c", "scale": 1.0, "role": "adult"}
const DIVER := {"name": "Violette Oursin", "at": [-476.0, 143.2], "face": 80.0, "hours": [8, 20], "pay": 60, "all": 150, "gear": 120}
const DIVER_SAY := {
	"hint": ["La Belle-Meringue, coulée en 1911 avec son chargement. Elle est là-bas, sous la bouée jaune.", "Cinq amphores, si le poulpe n'a pas déménagé. Une à la fois, et sans la casser !", "Tu descends, tu en remontes une, tu la poses dans le filet. Moi, je paie."],
	"paid": ["Magnifique. Regarde-moi ce col !", "Encore une pour le musée. Et pour ma facture d'eau.", "Oh, elle sent encore la vanille !"],
	"all": "Les cinq ! Tiens, une prime. La prochaine marée en découvrira d'autres.",
	"none": ["Plus rien dessous pour l'instant. La mer rend les choses quand elle veut.", "Repasse dans quelques jours, le sable bouge."],
	"gear": "Un masque et des palmes : tu respires deux fois plus longtemps. Enfin, tu tiens.",
	"broken": "Deux mille ans intacte. Deux minutes avec toi."}

## ——— L'épave : les amphores [x, y, tourné], la bouée et son filet (hauteur de l'eau : le filet pend dessous).
const AMPHORAE := [[-493.4, 215.6, 20.0], [-490.0, 223.2, 200.0], [-485.6, 213.4, 80.0], [-482.6, 221.4, 140.0], [-496.6, 220.8, 300.0]]
const BUOY := [-478.4, 226.0]
## Journées de jeu avant qu'il y en ait de nouvelles.
const TIDE := 1.0
## Avec le masque et les palmes : souffle (s) et vitesse (×).
const GEAR := {"breath": 20.0, "speed": 1.35}
## Un banc de poissons autour de l'épave.
const FISH := 14

## ——— Le Cabanon : Papé Girelle répare ses filets.
const PAPE := {"name": "Papé Girelle", "at": [-386.6, 152.0], "face": 78.0, "hours": [6, 20],
	"look": {"skin": "#b8794f", "shirt": "#e8e0cc", "pants": "#3a5674", "hair": "#d8d3c6", "hair_style": "cap", "cap": "#2f4a66", "outfit": "overalls", "footwear": "boot", "shoes": "#3a2e26", "head": "e", "eyes": "happy", "brows": "setbushy", "mouth": "set", "beard": "full", "beard_color": "#d8d3c6", "body": "b", "scale": 0.97, "role": "adult"}}
const PAPE_SAY := ["Un filet, ça se répare tous les jours. Une réputation aussi.", "La petite Violette cherche une épave. Moi je sais où elle est, mais elle ne m'a rien demandé.",
	"La nuit, il y a des lanternes dans la falaise, au fond de l'autre crique. Moi je dors. Je dors très fort.", "Mon père plongeait des neuf mètres. En costume, le dimanche.", "Le mistral se lève. Ou alors c'est mon genou."]

## ——— Les kayaks : leur tour, en boucle.
const KAYAKS := [
	{"color": "#e8574a", "speed": 1.7, "way": [[-380, 186], [-383, 212], [-372, 236], [-354, 224], [-351, 202], [-360, 196], [-372, 198]]},
	{"color": "#2f9aa0", "speed": 1.9, "way": [[-482, 166], [-500, 172], [-507, 200], [-508, 236], [-508, 262], [-506, 284], [-480, 292], [-468, 284], [-477, 256], [-476, 226], [-477, 192]]},
]
## ——— Le grimpeur et celui qui l'assure : au pied de la falaise, à droite de la grotte. up : jusqu'où il monte (m).
const CLIMBER := {"at": [-487.6, 133.72], "up": 8.0, "belay": [-485.9, 136.2], "wall": [-487.6, 133.3], "top": 9.7}
const BELAY_SAY := ["Je te tiens ! Enfin, je crois.", "Prends à gauche ! L'autre gauche !", "Il monte, il descend. C'est tout un sport."]
## ——— Les bancs d'où l'on regarde la mer : place, et jusqu'où va le regard.
const BENCHES := [{"at": [-401.2, 43.4], "look": [4.0, 46.0]}, {"at": [-391.4, 43.4], "look": [-4.0, 46.0]}, {"at": [-537.4, 57.4], "look": [20.0, 44.0]}]
## Le randonneur et ses jumelles.
const WATCHER := [-396.4, 46.4]
const WATCHER_SAY := ["D'ici on voit toute la côte. Et la tache blanche, là-bas, c'est l'arche.", "J'ai compté trois voiles, deux dauphins et un parasol. Le parasol dérive."]


## ——— LA GROTTE DU MÉROU ———
const CAVE := {
	# Heures où tout le monde est là ; le jour, deux gardes seulement et un qui dort.
	"night": [21, 6],
	# Vue (m), demi-angle, secondes pour être repéré de loin (de près : tout de suite).
	"sight": 9.0, "half": 0.85, "spot": 1.1, "alone": 1.8,
	# On entend courir à cette distance (m) ; un garde cherche tant de secondes.
	"hear": 7.0, "search": 7.0,
	# Le cadenas de la malle, l'argent (sale), journées avant qu'elle soit de nouveau pleine.
	"pins": 4, "green": 0.15, "crowbar": 3.0, "cash": [2200, 3000], "days": 3.0,
	"goods": ["cigarettes", "alcohol", "fakes", "alcohol", "guns", "cigarettes"],
}
const SMUGGLERS := [
	{"skin": "#a86c46", "shirt": "#efe9dd", "stripes": "#2f4a66", "pattern": "stripe", "pants": "#2c3644", "hair": "#22170f", "hair_style": "beanie", "cap": "#7d2f2f", "outfit": "tee", "footwear": "boot", "shoes": "#2a2320", "head": "b", "eyes": "set", "brows": "setangry", "mouth": "setgrim", "beard": "full", "body": "m", "scale": 1.02, "role": "guard"},
	{"skin": "#d9a27c", "shirt": "#5a6b4a", "pants": "#3a3028", "hair": "#5a3a22", "hair_style": "buzz", "outfit": "tank", "footwear": "boot", "shoes": "#2a2320", "head": "c", "eyes": "sethalf", "brows": "set", "mouth": "set", "body": "b", "scale": 1.05, "role": "guard"},
	{"skin": "#8d5a3a", "shirt": "#c9a24c", "coat": "#c9a24c", "pants": "#2c3644", "hair": "#1c1410", "hair_style": "scarf", "cap": "#c4463c", "outfit": "vest", "footwear": "boot", "shoes": "#2a2320", "head": "d", "eyes": "set", "brows": "set", "mouth": "smirk", "body": "m", "scale": 1.0, "role": "guard"},
	{"skin": "#c68c62", "shirt": "#7d3a42", "pants": "#4a3b2c", "hair": "#3a261c", "hair_style": "beanie", "cap": "#33455f", "outfit": "hoodie", "footwear": "boot", "shoes": "#2a2320", "head": "a", "eyes": "set", "brows": "setangry", "mouth": "set", "beard": "goatee", "body": "m", "scale": 0.98, "role": "guard"},
]
const MEROU := {"name": "Le Mérou", "look": {"skin": "#c98e68", "shirt": "#efe4cc", "coat": "#24485a", "pants": "#24303c", "hair": "#8a8478", "hair_style": "slick", "outfit": "coat", "footwear": "dress", "shoes": "#1c1a1c", "head": "e", "eyes": "sethalf", "brows": "setbushy", "mouth": "setgrim", "beard": "moustache", "beard_color": "#8a8478", "body": "b", "scale": 1.1, "role": "guard"}}
const CAVE_SAY := {"idle": ["Encore une nuit à compter des cartouches.", "Tu as entendu ? Non ? Moi non plus.", "Le patron veut tout dehors avant l'aube.", "J'ai les pieds mouillés. J'ai toujours les pieds mouillés."],
	"huh": ["Hé ? Qui est là ?", "C'est toi, Mimile ?", "J'ai vu bouger."], "nothing": ["Une chauve-souris.", "Rien. C'est l'humidité.", "Je me fais vieux."],
	"seen": ["Un curieux !", "Intrus ! À moi !", "Attrapez-le !"], "boss": ["Dans MA grotte ?", "Qu'on me le donne aux poissons."], "chest": ["Mon coffre ! Il a touché à MON COFFRE !"]}
