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

