## BAGARRE À MAINS NUES — la garde et les coups (FigureBrawl). Affichage seulement : qui est touché, combien ça fait mal,
## la cadence et le coup fort du troisième restent dans le jeu (Combat). Les durées sont dans data/gestures.gd (BLOW).
##
## Une pose, en unités de figurine, vue de ses pieds (x devant lui, y en haut, z à sa droite), en radians :
##   yaw   : buste tourné (+ : épaule droite en avant)      lean : penché (+ en arrière)     tilt : couché sur la droite
##   at    : décalage du corps                              chin : menton (− baissé)         look : tête tournée en plus
##   l, r  : poing gauche, poing droit ; pl, pr : où va le coude
##   fl, fr : semelle gauche, droite (x, cap, z)
##   leg   : semelle droite levée (coup de pied) ; up : combien elle quitte le sol (0 … 1)
## Un poing dans « aim_l », « aim_r », ou une semelle dans « aim_leg » : x y est une part de la distance jusqu'à la cible.

const GUARD := {
	"yaw": -0.42, "lean": -0.1, "tilt": 0.0, "at": Vector3(0.0, -0.03, 0.0), "chin": -0.12, "look": 0.0,
	"l": Vector3(0.43, 0.75, -0.1), "pl": Vector3(-0.1, -1.0, -0.5), "r": Vector3(0.33, 0.7, 0.13), "pr": Vector3(-0.2, -1.0, 0.6),
	"fl": Vector3(0.14, 0.1, -0.12), "fr": Vector3(-0.15, -0.6, 0.15), "leg": Vector3(-0.1, 0.0, 0.14), "up": 0.0,
}

## where : ce que le coup touche, donc comment l'autre l'encaisse ; push : comment il tombe si le coup l'étend (data/falls.gd).
## wind (armé) → hit (impact) → end (au bout de l'élan) → garde.
const MOVES := {
	# Direct du bras avant : il pique, l'épaule monte au menton.
	"jab": {
		"where": "face", "side": 0.0,
		"wind": {"yaw": -0.2, "lean": -0.04, "at": Vector3(-0.03, -0.035, 0), "l": Vector3(0.3, 0.72, -0.16)},
		"hit": {"yaw": -0.85, "lean": -0.2, "at": Vector3(0.1, -0.03, 0), "aim_l": Vector3(1.0, 0.93, 0.0), "pl": Vector3(0, -0.8, -0.6), "r": Vector3(0.27, 0.68, 0.18), "fl": Vector3(0.25, 0.05, -0.1)},
		"end": {"yaw": -0.8, "lean": -0.16, "at": Vector3(0.08, -0.03, 0), "aim_l": Vector3(0.92, 0.9, -0.02), "pl": Vector3(0, -0.8, -0.6), "r": Vector3(0.27, 0.68, 0.18), "fl": Vector3(0.25, 0.05, -0.1)},
	},
	# Direct du bras arrière : la hanche tourne, le talon arrière pivote, tout le poids passe devant.
	"cross": {
		"where": "face", "side": 0.0,
		"wind": {"yaw": -0.75, "lean": 0.05, "at": Vector3(-0.05, -0.05, 0.02), "r": Vector3(0.08, 0.66, 0.36), "pr": Vector3(-1.0, -0.2, 0.7)},
		"hit": {"yaw": 0.75, "lean": -0.26, "at": Vector3(0.14, -0.045, -0.02), "aim_r": Vector3(1.0, 0.92, 0.0), "pr": Vector3(0, -0.6, 0.8), "l": Vector3(0.26, 0.7, -0.2), "fl": Vector3(0.27, 0.1, -0.12), "fr": Vector3(-0.12, 0.0, 0.13)},
		"end": {"yaw": 0.85, "lean": -0.24, "at": Vector3(0.14, -0.05, -0.02), "aim_r": Vector3(0.95, 0.86, -0.05), "pr": Vector3(0, -0.6, 0.8), "l": Vector3(0.26, 0.7, -0.2), "fl": Vector3(0.27, 0.1, -0.12), "fr": Vector3(-0.12, 0.0, 0.13)},
	},
	# Crochet du bras avant : coude haut, le poing fait le tour et traverse.
	"hook": {
		"where": "side", "side": 1.0,
		"wind": {"yaw": 0.35, "lean": -0.08, "tilt": -0.12, "at": Vector3(0.0, -0.05, -0.03), "l": Vector3(0.16, 0.76, -0.45), "pl": Vector3(-0.8, 0.5, -1.0)},
		"hit": {"yaw": -0.75, "lean": -0.16, "tilt": 0.06, "at": Vector3(0.1, -0.03, 0.02), "aim_l": Vector3(0.95, 0.92, -0.06), "pl": Vector3(-0.2, 0.5, -1.0), "r": Vector3(0.28, 0.7, 0.18), "fl": Vector3(0.2, -0.45, -0.12)},
		"end": {"yaw": -1.15, "lean": -0.12, "tilt": 0.12, "at": Vector3(0.08, -0.04, 0.05), "aim_l": Vector3(0.72, 0.86, 0.32), "pl": Vector3(0.2, 0.5, -1.0), "r": Vector3(0.26, 0.7, 0.18), "fl": Vector3(0.2, -0.45, -0.12)},
	},
	# Au ventre : il plonge sous la garde.
	"body": {
		"where": "belly", "side": 0.0,
		"wind": {"yaw": -0.75, "lean": -0.12, "tilt": 0.18, "at": Vector3(0.0, -0.09, 0.08), "r": Vector3(0.0, 0.42, 0.36), "pr": Vector3(-1.0, 0.3, 0.5)},
		"hit": {"yaw": 0.6, "lean": -0.36, "tilt": 0.22, "at": Vector3(0.07, -0.085, 0.1), "aim_r": Vector3(1.0, 0.5, 0.0), "pr": Vector3(-0.2, -0.5, 1.0), "l": Vector3(0.3, 0.72, -0.2), "fl": Vector3(0.26, 0.1, -0.13)},
		"end": {"yaw": 0.7, "lean": -0.36, "tilt": 0.24, "at": Vector3(0.08, -0.08, 0.12), "aim_r": Vector3(1.04, 0.54, -0.02), "pr": Vector3(-0.2, -0.5, 1.0), "l": Vector3(0.3, 0.72, -0.2), "fl": Vector3(0.26, 0.1, -0.13)},
	},
	# — Coups forts : le troisième de suite. —
	# Uppercut : il se ramasse, puis tout le corps se déplie sous le menton.
	"upper": {
		"where": "chin", "side": 0.0, "push": "upper",
		"wind": {"yaw": -0.7, "lean": -0.34, "tilt": 0.16, "at": Vector3(0.04, -0.11, 0.05), "r": Vector3(0.12, 0.32, 0.3), "pr": Vector3(-1.0, 0.2, 0.5)},
		"hit": {"yaw": 0.65, "lean": 0.06, "tilt": -0.05, "at": Vector3(0.12, 0.05, 0.0), "aim_r": Vector3(0.9, 0.88, 0.0), "pr": Vector3(0.1, -1.0, 0.6), "l": Vector3(0.2, 0.62, -0.28), "fl": Vector3(0.24, 0.1, -0.12), "fr": Vector3(-0.02, 0.0, 0.13)},
		"end": {"yaw": 0.9, "lean": 0.16, "tilt": -0.1, "at": Vector3(0.1, 0.07, -0.02), "aim_r": Vector3(0.86, 1.22, 0.02), "pr": Vector3(0.3, -1.0, 0.6), "l": Vector3(0.12, 0.56, -0.32), "fl": Vector3(0.24, 0.1, -0.12), "fr": Vector3(-0.02, 0.0, 0.13)},
	},
	# Le grand coup de bistrot : il va le chercher loin derrière et l'emmène avec tout son poids.
	"swing": {
		"where": "side", "side": -1.0, "push": "swing",
		"wind": {"yaw": -1.15, "lean": 0.12, "tilt": 0.08, "at": Vector3(-0.06, -0.04, 0.03), "r": Vector3(-0.22, 0.8, 0.44), "pr": Vector3(-0.7, 0.4, 1.0), "l": Vector3(0.42, 0.7, -0.12)},
		"hit": {"yaw": 0.8, "lean": -0.24, "tilt": -0.08, "at": Vector3(0.16, -0.03, 0.0), "aim_r": Vector3(0.98, 0.95, 0.08), "pr": Vector3(-0.1, 0.5, 1.0), "l": Vector3(0.05, 0.6, -0.36), "fl": Vector3(0.2, 0.3, -0.13), "fr": Vector3(0.1, 0.2, 0.13)},
		"end": {"yaw": 1.3, "lean": -0.34, "tilt": -0.16, "at": Vector3(0.18, -0.07, -0.05), "aim_r": Vector3(0.7, 0.66, -0.4), "pr": Vector3(0.3, 0.4, 1.0), "l": Vector3(-0.12, 0.55, -0.36), "fl": Vector3(0.2, 0.3, -0.13), "fr": Vector3(0.1, 0.2, 0.13)},
	},
	# Coup de pied droit devant : genou haut, la semelle pousse.
	"kick": {
		"where": "belly", "side": 0.0, "push": "kick",
		"wind": {"yaw": 0.1, "lean": 0.04, "at": Vector3(0.0, -0.02, -0.04), "leg": Vector3(0.2, 0.3, 0.1), "up": 1.0, "l": Vector3(0.36, 0.7, -0.2), "r": Vector3(0.3, 0.66, 0.2), "fl": Vector3(0.1, 0.2, -0.05)},
		"hit": {"yaw": 0.35, "lean": 0.26, "at": Vector3(0.14, 0.0, -0.04), "aim_leg": Vector3(1.0, 0.5, 0.02), "up": 1.0, "l": Vector3(0.2, 0.66, -0.36), "r": Vector3(-0.06, 0.56, 0.4), "fl": Vector3(0.1, 0.5, -0.05)},
		"end": {"yaw": 0.4, "lean": 0.3, "at": Vector3(0.12, 0.0, -0.04), "aim_leg": Vector3(0.98, 0.46, 0.02), "up": 1.0, "l": Vector3(0.22, 0.64, -0.38), "r": Vector3(-0.12, 0.52, 0.4), "fl": Vector3(0.1, 0.5, -0.05)},
	},
}
## Coups ordinaires : un du bras gauche, un du bras droit ; et les coups forts. Jamais deux fois le même de suite.
const LEFT := ["jab", "hook", "jab"]
const RIGHT := ["cross", "body", "cross"]
const HEAVY := ["upper", "swing", "kick"]

## Garde : gardée après un coup (s) ; pour y monter, pour la quitter (s) ; sautillement (battements par seconde, hauteur).
const KEEP := 1.7
const RAISE := 0.16
const DROP := 0.4
const BOB := 1.9
const BOB_UP := 0.014
## Un bagarreur lève les poings quand l'autre est à cette distance (m) ; à l'écran ils se tiennent au moins à SPACE l'un de
## l'autre (grosses têtes : sinon les poings n'auraient pas la place de partir).
const NEAR := 4.5
## LE CERCLE (MeleeRing, logique) — distances vraies autour du joueur (m) : d'où il frappe, où il recule après, où les
## autres attendent ; front : combien au contact ; step_in : il s'avance quand son prochain coup est si proche (s) ;
## reach : portée de son poing. Angles (rad) entre deux adversaires, écart toléré avec le côté, vitesses (rad/s).
const RING := {"hit": 1.68, "wait": 2.1, "back": 3.5, "front": 2, "step_in": 0.42, "reach": 1.85,
	"apart": 1.9, "apart_back": 0.8, "off_side": 0.45, "drift": 0.85, "spread": 1.6, "shuffle": 1.9, "run_from": 1.3}
const SPACE := 1.85
## Autour d'une bagarre : à moins de « near » m un passant sursaute et s'écarte en courant ; à moins de « room » m il fait
## demi-tour au lieu de traverser.
const CROWD := {"near": 3.8, "room": 7.0, "run": 1.5}
## Un bras s'étire au plus d'autant : bras courts, grosse tête.
const STRETCH := 1.55
