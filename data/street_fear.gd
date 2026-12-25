## LA RUE RÉAGIT (étape 42, lot 2) — ce que font les passants, les marchands et les conducteurs quand on tire, que ça explose,
## qu'on les braque ou que quelqu'un tombe. Durées en secondes, distances en m, vitesses en m/s, parts de 0 à 1.
## Scripts : scripts/entities/street_fear.gd (StreetFear, npcs.street) et scripts/entities/traffic.gd (conducteurs).

## Ce qui fait peur. see / hear : jusqu'où ça porte quand on le voit, ou quand un mur le cache.
## danger : [rayon, durée] de la zone que les promeneurs évitent ensuite.
const KINDS := {
	"shot": {"see": 34.0, "hear": 24.0, "danger": [20.0, 45.0], "run": [6.0, 11.0]},
	"blast": {"see": 50.0, "hear": 40.0, "danger": [26.0, 60.0], "run": [7.0, 12.0]},
	"gun": {"see": 16.0, "hear": 0.0, "danger": [11.0, 14.0], "run": [4.0, 7.0]},
	"fuss": {"see": 24.0, "hear": 0.0, "danger": [], "run": [3.0, 4.5]},
}

## Avant de réagir : chacun son temps, un peu plus quand c'est loin ou qu'on ne voit rien.
const DELAY := [0.06, 0.38]
const DELAY_FAR := 0.012
const DELAY_BLIND := 0.3
const JOLT := [0.22, 0.42]

## Ce que chacun fait, selon qu'il est tout près et le voit, plus loin, ou derrière un mur. (Les parts font 1.)
const NEAR := 11.0
const CHOICE := {
	"near": {"run": 0.44, "duck": 0.32, "freeze": 0.14, "hide": 0.10},
	"mid": {"run": 0.42, "duck": 0.24, "freeze": 0.04, "hide": 0.30},
	"blind": {"run": 0.34, "duck": 0.08, "hide": 0.20, "look": 0.38},
	"fuss": {"run": 0.70, "look": 0.30},
}
const DUCK := [1.4, 3.6]
const FREEZE := [1.0, 2.2]
const LOOK := [1.2, 2.6]
## Caché : derrière une voiture ou un coin de mur à moins de COVER m ; il y reste, puis ressort.
const COVER := 11.0
const HIDDEN := [7.0, 15.0]

## La fuite : par les trottoirs, en s'éloignant, jusqu'à FAR m du danger. Puis il reprend son souffle et se retourne.
const RUN := 5.2
const FAR := 42.0
const BREATH := [1.6, 3.4]
## Ensuite il reste inquiet : il marche plus vite, ne s'assoit plus et ne bavarde plus.
const WARY := [25.0, 60.0]
const WARY_PACE := 1.35

## Un marchand dehors, un contact : il se baisse où il est. Dans sa boutique (à moins de… m de sa porte), il se cache.
const STALL := [6.0, 11.0]
const SHOP_DOOR := 14.0
const SHOP_SCARED := 14.0

## BRAQUER QUELQU'UN (viser avec une arme à feu, ou lever une batte ou un couteau tout près).
const AIM := {
	"gun": 13.0, "blade": 3.2,
	# Le temps qu'il s'en aperçoive : de face, puis de dos.
	"front": 0.3, "back": 1.0,
	# On ne le vise plus depuis ce temps-là : il en profite. On le vise trop longtemps sans venir : il tente sa chance.
	"free": 0.7, "long": 9.0,
	# Il donne ce qu'il a si on est à moins de… m.
	"give": 3.4,
	# Celui qui tient tête frappe si on s'approche à moins de… m ; il cède au bout d'un moment, ou pas.
	"defy": 2.2, "defy_for": 3.2,
	# De combien il se tourne vers la caméra (radians), pour qu'on voie ses mains.
	"turned": 0.75,
}
## Caractère des passants qui ne sont pas courageux : il donne, il reste pétrifié, il détale.
const TEMPER := {"give": 0.62, "freeze": 0.22, "dash": 0.16}
## Un courageux devant une arme à feu tient tête une fois sur deux ; devant une batte ou un couteau, toujours.
const DEFY_GUN := 0.5
## Ce qu'il a sur lui (€, argent sale), et la part selon le quartier.
const WALLET := [12, 58]
const WALLET_IN := {"Hauts-Pralines": 2.0, "Plage des Guimauves": 1.3, "Zone Biscuit": 0.7}
## Braqué sans rien donner, il appelle la police une fois sur deux ; volé, toujours (s'il en a le temps).
const TELLS := 0.5
## Une arme sortie, même baissée : ceux qui la voient à moins de… m font un écart.
const SHOWN := 5.0

## QUELQU'UN À TERRE : on le voit de… m ; à plusieurs, pas toute la rue.
const BODY := {"see": 17.0, "most": 5, "delay": [0.15, 0.9], "shock": [1.8, 3.4], "crowd": 14.0}

## LES CONDUCTEURS.
const CARS := {
	"see": 32.0, "delay": [0.25, 0.9],
	# Devant lui : il recule, sort en courant, ou se baisse. (Les parts font 1.)
	"front": {"back": 0.55, "out": 0.25, "duck": 0.20},
	# Derrière ou sur le côté : il accélère, ou se baisse.
	"side": {"rush": 0.80, "duck": 0.20},
	# Sa voiture vient d'être touchée, à l'arrêt ou presque.
	"hit": {"out": 0.45, "rush": 0.35, "back": 0.20},
	"back": [1.8, 3.0], "duck": [3.0, 6.0], "rush": 7.0,
	# Au-delà de sa vitesse habituelle, quand il s'enfuit.
	"rush_pace": 1.6,
	# Voitures abandonnées par la même frayeur, au plus.
	"left": 2,
	# On vise le conducteur de moins de… m, pendant… s : il s'arrête, puis sort (cette part) ou force le passage.
	"aim": 10.0, "aim_for": 0.45, "give_up": 0.7,
}

const LINES := {
	"shot": ["Il tire !", "À couvert !", "Des coups de feu !", "Couchez-vous !", "Aaah !", "Il est armé !", "Cours, cours !", "Appelez la police !"],
	"blast": ["Ça a explosé !", "Une bombe !", "À terre !", "Mon Dieu !", "Sauvez-vous !", "Aaah !"],
	"gun": ["Il a une arme !", "Il le braque !", "Mon Dieu, il est armé !", "On s'en va, vite !"],
	"fuss": ["Appelez la police !", "Mais qu'est-ce qu'il fait ?!", "Oh là là !", "On s'écarte !"],
	"look": ["C'était quoi, ça ?", "T'as entendu ?", "Un pétard ?", "Ça venait de là-bas…", "Encore eux…"],
	"breath": ["J'ai cru que j'y passais…", "Faut que je déménage.", "Il est parti ?", "Mes jambes tremblent…", "Cette ville est folle."],
	"hidden": ["Pourvu qu'il me voie pas…", "Chut…", "Je bouge plus."],
	"found": ["Non ! Pas moi !", "Laissez-moi !", "Aaah !"],
	"give": ["D'accord ! Ne tire pas !", "Doucement… doucement…", "Me fais pas de mal !", "Tout ce que tu veux !"],
	"giving": ["Tiens ! C'est tout ce que j'ai !", "Prends, prends !", "Mon argent… tiens !", "Voilà ! Laisse-moi partir !"],
	"freeze": ["Pitié…", "J'ai des enfants…", "J'ai rien, je te jure…", "Non non non…"],
	"dash": ["Aaaah !", "À l'aide !", "Au secours !"],
	"defy": ["Tu me fais pas peur.", "Range ça, petit.", "Vas-y, tire. Devant tout le monde.", "J'en ai vu d'autres."],
	"yield": ["Bon, ça va, ça va…", "OK. OK. Tu gagnes."],
	"spared": ["Il est fou !", "Je file !", "Merci… merci…"],
	"shown": ["Il a une arme…", "Regarde pas, avance.", "Range ça !", "On change de trottoir."],
	"body": ["Il est mort ?!", "Mon Dieu, quelqu'un à terre !", "Il respire encore ?", "Appelez une ambulance !", "Oh non…"],
	"car": ["Je me tire !", "Marche arrière, marche arrière !", "Pousse-toi de là !", "Ma voiture ! Tant pis !"],
	"car_out": ["Garde-la, la voiture !", "Je sors, je sors !", "Prends-la ! Tire pas !"],
}
