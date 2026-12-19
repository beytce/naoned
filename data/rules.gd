## RÈGLES DE JEU — santé, argent, conséquences. Des nombres à régler, en un seul endroit.

## Argent de départ. Provisoire (décision du porteur) : 1 500 € pour essayer les armes avant que
## l'argent se gagne ; ramené à presque rien à l'étape 5.
const START_MONEY := 1500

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
