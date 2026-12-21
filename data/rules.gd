## RÈGLES DE JEU — santé, argent, conséquences. Des nombres à régler, en un seul endroit.

## Argent de départ : presque rien (étape 5, décision du porteur). L'argent se gagne en braquant.
## Les parties déjà commencées gardent leur argent.
const START_MONEY := 50

const PLAYER_HEALTH := 100.0
## La santé remonte doucement après quelques secondes sans être touché.
const REGEN_DELAY := 8.0
const REGEN_PER_SECOND := 4.0

const NPC_HEALTH := 60.0
## Part des passants qui rendent les coups au lieu de fuir.
const BRAVE_SHARE := 0.3
const NPC_PUNCH := 7.0
const NPC_PUNCH_COOLDOWN := 0.9

## Mort du joueur : réveil au dispensaire, une part de l'argent part en frais.
const HOSPITAL_FEE := 0.2

## Renversé par une voiture : dégâts par m/s au-dessus de 3 m/s.
const RUN_OVER_DAMAGE := 8.0

# ————————————————————————— Police (étape 4) —————————————————————————
## Décision du porteur (A) : la police n'apprend un crime que si un témoin le voit et appelle,
## ou si un policier le voit lui-même.

## Crimes : points de recherche, distance à laquelle on les voit, nom affiché.
const CRIMES := {
	"assault": {"points": 20, "range": 16.0, "name": "Agression"},
	"carjack": {"points": 25, "range": 16.0, "name": "Vol de voiture"},
	# Voiture garée forcée : vu de plus près (pas de conducteur qui crie).
	"break_in": {"points": 20, "range": 12.0, "name": "Vol de voiture"},
	"gunfire": {"points": 30, "range": 24.0, "name": "Coups de feu"},
	"murder": {"points": 60, "range": 18.0, "name": "Meurtre"},
	"explosion": {"points": 50, "range": 30.0, "name": "Explosion"},
	"steal_police": {"points": 40, "range": 18.0, "name": "Vol d'une voiture de police"},
	"assault_police": {"points": 50, "range": 20.0, "name": "Agression d'un policier"},
	"murder_police": {"points": 100, "range": 22.0, "name": "Meurtre d'un policier"},
	"robbery": {"points": 60, "range": 16.0, "name": "Braquage"},
	# La bijouterie des Hauts-Pralines : 3 étoiles d'un coup.
	"robbery_big": {"points": 110, "range": 18.0, "name": "Braquage d'une bijouterie"},
}
## Une voiture garée qu'on force a une chance sur trois d'avoir une alarme (les passants l'entendent).
const CAR_ALARM_CHANCE := 0.35
## Consigne du commissariat : les armes confisquées s'y rachètent à 30 % de leur prix (munitions
## rendues avec), pendant une journée de jeu (18 min) ; ensuite elles sont détruites.
const IMPOUND_SHARE := 0.3
const IMPOUND_TIME := 1080.0
## Points pour atteindre 1, 2, 3, 4, 5 étoiles.
const WANTED_STEPS := [20, 50, 110, 200, 320]
const WANTED_MAX_POINTS := 400
## Le témoin met ce temps à appeler (on peut encore l'en empêcher).
const CALL_DELAY := 4.0
## Sans être vu par un policier pendant BASE + PER_STAR × étoiles secondes, on est semé.
const LOSE_BASE := 10.0
const LOSE_PER_STAR := 5.0
## Voitures de police envoyées selon les étoiles (index = nombre d'étoiles).
const POLICE_CARS := [0, 1, 1, 2, 3, 3]
## Un policier voit à cette distance (s'il n'y a pas de mur entre vous).
const POLICE_SIGHT := 34.0
const OFFICER_SPEED := 5.8
## Arrestation : rester à portée d'un policier pendant ce temps.
const ARREST_TIME := 1.1
const ARREST_RANGE := 1.8
## Jusqu'à 2 étoiles, les policiers utilisent le taser ; à partir de 3, ils tirent.
const POLICE_GUN_FROM := 3
const POLICE_TASER := {"range": 6.0, "cooldown": 2.6, "chance": 0.6, "stun": 2.2}
const POLICE_PISTOL := {"range": 15.0, "cooldown": 1.3, "chance": 0.45, "damage": 8.0, "car_damage": 5.0}

# ————————————————————————— Braquages (étape 5) —————————————————————————
## On menace le marchand avec une arme (autre que les poings) : il vide la caisse petit à petit.
const ROBBERY_TIME := 8.0
## L'alarme sonne au bout de ce temps (la police est prévenue : 2 étoiles).
const ROBBERY_ALARM := 3.5
## Ensuite, la caisse est vide pendant ce temps (secondes de jeu).
const ROBBERY_COOLDOWN := 240.0

# ————————————————————————— Jour et nuit (étape 6) —————————————————————————
## Durée d'une journée complète (24 h de jeu), en secondes réelles : 18 min.
const DAY_LENGTH := 1080.0
## Heure au début d'une nouvelle partie.
const START_HOUR := 9.0
## La nuit : de NIGHT_FROM à NIGHT_TO (heures). Aube et crépuscule durent DUSK heures autour.
const NIGHT_FROM := 21.0
const NIGHT_TO := 6.0
const DUSK := 1.5
## La nuit, on voit moins loin : témoins et policiers remarquent un crime de moins loin.
const NIGHT_SIGHT := 0.6
## La nuit, moins de monde dehors (part des passants et des voitures de jour).
const NIGHT_CROWD := 0.5

## Explosion d'une voiture : portée du souffle (m) et blessure au centre.
const EXPLOSION_RADIUS := 9.0
const EXPLOSION_DAMAGE := 140.0
