## CHUTES — comment un corps tombe (Ragdoll). Aucune durée de jeu ici : combien de temps on reste au sol et combien ça
## fait mal se décide ailleurs, comme avant.

## Pesanteur (celle des corps projetés, Flight), tours de calcul par image.
const GRAVITY := 22.0
const ROUNDS := 5
## Frottement au sol (m/s perdus par seconde) ; un pied encore planté accroche bien plus.
const GRIP := 15.0
const GRIP_FEET := 60.0
const BOUNCE := 0.22
const DRAG := 0.35
## Étalé, il s'immobilise : vitesse d'extinction, et temps au bout duquel il est posé quoi qu'il arrive (s).
const CALM := 7.0
const LONGEST := 1.0
## Jeu de la nuque, épaisseur du buste pour les bras (unités de figurine).
const NECK := 0.075
const CHEST := 0.2
## Force du réflexe des bras.
const REFLEX := 95.0
## Hauteur d'un capot, d'un toit (m).
const BONNET := 0.95
const ROOF := 1.45
## Se relever : de combien le corps avance, du bassin couché aux pieds une fois debout (unités de figurine).
const RISE_BACK := 0.33
const RISE_FRONT := 0.12
## Assommé moins longtemps que ça, il plie sans s'étaler (s).
const LEAST := 0.87
## Corps qui tombent en même temps, au plus.
const MOST := 9

## Selon ce qui frappe : part de l'élan reçue par les pieds, le ventre, la tête ; vrille ; temps que tiennent les jambes
## (s, au hasard entre les deux, chaque jambe le sien) ; désordre ; stiff : raide pendant ce temps.
const HOW := {
	"fist": {"low": 0.05, "mid": 0.9, "high": 1.55, "spin": 2.4, "hold": [0.06, 0.34], "loose": 0.7},
	"upper": {"low": 0.55, "mid": 0.9, "high": 1.5, "spin": 1.6, "hold": [0.0, 0.1], "loose": 0.8},
	"swing": {"low": 0.05, "mid": 0.8, "high": 1.6, "spin": 6.0, "hold": [0.04, 0.24], "loose": 0.8},
	"kick": {"low": 0.35, "mid": 1.5, "high": 0.75, "spin": 1.8, "hold": [0.0, 0.12], "loose": 0.7},
	"wrench": {"low": 0.1, "mid": 0.9, "high": 1.6, "spin": 3.4, "hold": [0.0, 0.26], "loose": 0.9},
	"bat": {"low": 0.25, "mid": 1.1, "high": 1.5, "spin": 5.0, "hold": [0.0, 0.16], "loose": 1.0},
	"bullet": {"low": 0.0, "mid": 0.8, "high": 1.15, "spin": 4.2, "hold": [0.05, 0.5], "loose": 0.7},
	"taser": {"low": 0.0, "mid": 0.4, "high": 0.8, "spin": 1.0, "hold": [0.4, 0.6], "loose": 0.4, "stiff": 0.55},
	"bump": {"low": 0.25, "mid": 1.0, "high": 1.25, "spin": 3.2, "hold": [0.0, 0.2], "loose": 0.9},
	"car": {"low": 1.45, "mid": 1.0, "high": 0.45, "spin": 4.0, "hold": [0.0, 0.0], "loose": 1.4},
	"blast": {"low": 0.95, "mid": 1.05, "high": 1.0, "spin": 6.0, "hold": [0.0, 0.0], "loose": 2.2},
	"throw": {"low": 0.7, "mid": 1.0, "high": 1.25, "spin": 3.5, "hold": [0.0, 0.0], "loose": 1.2},
	"drop": {"low": 0.0, "mid": 0.4, "high": 0.7, "spin": 1.6, "hold": [0.0, 0.14], "loose": 0.5},
}
