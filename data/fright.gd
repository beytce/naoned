## LA PEUR À L'INTÉRIEUR (retours du porteur : « l'explosion ne fait peur à personne dans la banque », « les PNJ n'ont pas
## l'air effrayés ») — ce que font ceux qui sont dans la salle quand une alarme sonne, qu'une arme sort ou que ça explose.
## Durées en secondes, vitesses en m/s, distances en m. Scripts : scripts/entities/fright.gd (Fright).

## Avant de réagir : une explosion saisit tout le monde ensemble, une alarme chacun à son tour.
const DELAY := {"blast": [0.0, 0.08], "alarm": [0.05, 0.55]}
## Le sursaut.
const JOLT := {"blast": 0.22, "alarm": 0.5}
## À terre, la tête dans les bras, après une explosion ; et combien crient d'abord, figés, à une alarme (0 … 1).
const DOWN := [1.3, 2.8]
const SCREAM := 0.4
const SCREAM_TIME := [0.7, 1.3]
## Souffle : plus près que cela, il est jeté à terre pour de bon (Ragdoll), pour ce temps-là.
const THROWN := 7.0
const THROWN_TIME := 2.6
## La fuite.
const RUN := 5.0
## Un garde soufflé reste à couvert un moment, puis accourt ; averti, il sursaute, crie, et y va.
const GUARD := {"blast": 1.25, "alarm": 0.4}

## Après l'alarme, les gardes fouillent la salle : toutes les… s, quelqu'un leur crie où est le voleur (à… m près), tant qu'il
## est dedans. Sans rien voir pendant CALM s, ils retournent à leur poste, l'œil ouvert.
const HUNT := 6.0
const HUNT_NEAR := 1.5
const CALM := 24.0

## Le « ! » au-dessus de celui qui nous repère.
const MARK := 1.3

const LINES := {
	"blast": ["AAAH !", "Une bombe !", "À terre !", "Mon Dieu !", "Au secours !"],
	"alarm": ["AAAH !", "On nous braque !", "Au secours !", "Qu'est-ce qui se passe ?!", "Sortez-moi d'ici !"],
	"run": ["Dehors, vite !", "Laissez-moi passer !", "Courez !"],
	"guard_blast": ["Le coffre ! Ils ont fait sauter le coffre !", "Une explosion ! Avec moi !"],
	"guard_alarm": ["Hé ! Toi, là ! Mains en l'air !", "Pas un geste !", "Je te tiens !"],
}
