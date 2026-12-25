extends RefCounted
## NOUVEAUX COUPS (étape 41, lot D) — le distributeur arraché à la dépanneuse, le fourgon blindé, les villas à cambrioler, la
## bastide. Tout ce qui se règle est ici ; la logique est dans scripts/game/coups/.

# ————————————————————————— Le crochet de la dépanneuse —————————————————————————

## Longueur de câble que l'on peut tirer à la main (m), portée des gestes (m), vitesse du treuil (m/s).
const CABLE := 9.0
const REACH := 1.5
const WINCH := 1.5
## Ce qu'on ne remorque pas.
const NO_TOW := ["bus", "depanneuse", "pompiers", "blinde"]

# ————————————————————————— Distributeurs —————————————————————————

## Où : [nom, boutique contre laquelle il est posé]. Il se met du côté de la vitrine le plus loin de la porte.
const ATMS := {
	"laverie": "laverie", "poivre": "poivre", "sardine": "sardine", "sablee": "sablee", "glacier": "chamallow", "mirador": "concession",
}
## Il tient au sol : somme des coups de collier à donner (m/s). Prendre de l'élan aide beaucoup.
const ATM := {
	"hold": 28.0, "ease": 0.5, "grind": 2.6, "alarm": 0.12, "cash": [1900, 3300], "days": 2.0, "crime": "atm",
	"pry": 5.0, "drill": 7.0, "drag": 0.42,
}

# ————————————————————————— Le fourgon blindé —————————————————————————

## Sa tournée : [banque, heure]. Il reste devant le temps d'un aller-retour.
const CONVOY := {
	"round": [["banque_quais", 9.6], ["banque_carillon", 11.1], ["banque_plage", 12.6], ["banque_biscuit", 14.1], ["banque_mirabelle", 15.6]],
	"window": 0.75, "near": 95.0,
	# Dans la caisse : autant de sacs, de tant ; le sac que porte le convoyeur ; jours avant le prochain.
	"bags": 5, "bag": [1500, 2200], "days": 1.0, "crime": "convoy",
	# Portes arrière : la charge, la perceuse (s), ou les clés prises sur un convoyeur à terre (s).
	"drill": 11.0, "keys": 1.4, "fuse": 4.0,
	# Il s'arrête pour de bon à ce niveau de dégâts, ou avec tant de pneus crevés ; à l'arrêt forcé tant de secondes, ils sortent.
	"broken": 42.0, "flats": 2, "stuck": 2.6,
}
const CONVOY_SAY := {
	"halt": ["Lâche ton arme !", "C'est une attaque !", "Recule ! Recule tout de suite !"],
	"bag": ["Au voleur ! La recette !", "Il a pris le sac !"],
	"clear": ["Rien à signaler.", "La voie est libre.", "On ne traîne pas."],
	"stuck": ["On est bloqués ! On sort !", "Ça tire ! Dehors !"],
}


# ————————————————————————— Les villas —————————————————————————

## La nuit, les habitants dorment. L'alarme laisse un délai pour son clavier ; le bruit réveille ; un réveil fait appeler la
## police. days : journées avant que la villa se remplisse ; light : sommeil (1 : normal ; 1.4 : léger).
const VILLAS := {
	"villa_cedres": {"people": [["Le colonel Barrique", "m"], ["Madame Barrique", "f"]], "light": 1.0, "brave": 0},
	"villa_bellevue": {"people": [["Madame de Bellevue", "f"]], "light": 0.9, "butler": "Honorin, le majordome"},
	"villa_lauriers": {"people": [["Monsieur Laurier", "m"], ["Madame Laurier", "f"]], "light": 1.35},
}
const VILLA := {
	"night": [21.0, 5.5], "alarm": 20.0, "days": 3.0, "crime": "villa", "pins": 3, "green": 0.2, "crowbar": 3.0,
	# Bruit par seconde : marcher, courir ; d'un coup : latte qui grince, objet pris, coup, porte forcée. Il retombe tout seul.
	"walk": 0.035, "run": 0.3, "creak": 0.2, "take": 0.05, "blow": 0.6, "crowbar_noise": 0.75, "calm": 0.05, "stir": 0.5,
	# Il se lève (s), cherche (s), téléphone (s) ; portée de sa vue (m).
	"up": 2.4, "search": 9.0, "call": 4.5, "sight": 10.0,
	"thirst": [35.0, 70.0], "safe": [1300, 2300], "dial": 2, "near_dial": 5.0,
	# La peur, quand on tombe nez à nez avec un intrus : sursaut (s), cri (s, au plus court et au plus long), fuite (m/s) ;
	# à moins de « near » m il recule, les mains devant lui, à « back » m/s. « leap » : réveillé par un cri, il est debout en… s.
	# « pinned » : dos au mur depuis… s, il se ratatine.
	"jolt": 0.42, "scream": [0.8, 1.5], "flee": 5.2, "near": 3.2, "back": 1.35, "leap": 1.1, "pinned": 0.3,
	# Caché, il file au téléphone quand l'intrus est à plus de « dare_far » m (ou hors de vue) depuis « dare » s.
	"dare": 2.2, "dare_far": 6.0,
}
const VILLA_SAY := {
	"stir": ["Mmh… c'est toi, chéri ?", "Hein… le chat…", "Mmmh…"],
	"wake": ["Qui est là ?!", "Il y a quelqu'un en bas !", "C'était quoi, ce bruit ?"],
	"thirst": ["J'ai soif…", "Un verre d'eau…", "Je vais boire un peu."],
	"see": ["Au voleur !", "Un cambrioleur ! La police, vite !", "Sortez de chez moi !"],
	"call": ["Allô, la police ?!", "Venez vite, on nous cambriole !"],
	"nothing": ["C'était le chat. Retour au lit.", "Personne… J'ai rêvé.", "Le vent, sûrement."],
	"brave": ["Tu vas voir, petit voyou !", "J'ai fait la guerre, moi !"],
	"day": ["« On n'a besoin de rien, merci ! »", "« Monsieur se repose. »", "« C'est pour quoi ? … Non merci. »"],
	"cower": ["Prenez tout, mais partez !", "Ne nous faites pas de mal !"],
	"scream": ["AAAH !", "AU SECOURS !", "Qui êtes-vous ?!", "Il y a quelqu'un dans la maison !"],
	"ward": ["N'approchez pas !", "Prenez ce que vous voulez !", "Je vous en prie…", "Pitié !"],
	"flee": ["À l'aide !", "Le téléphone, vite !", "Ne me touchez pas !"],
}
