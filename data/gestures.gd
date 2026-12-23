## GESTES — toutes les durées des mouvements du héros et des passants (étape 39, témoin 2).
## Rien n'est réglé ailleurs. Règle : le bouton répond dès la première image, et le résultat (crime, argent,
## dégâts, étoiles) est compté comme avant ; seuls les mouvements prennent du temps.
## Une durée à plusieurs temps s'écrit [anticipation, action, retour], en secondes.

## Sortir ou ranger une arme : à la ceinture, ou dans le dos.
const DRAW := {"hip": [0.06, 0.14, 0.08], "back": [0.10, 0.20, 0.10]}
const STOW := [0.05, 0.18, 0.07]
## Où chaque arme se range ("" : dans la poche, on ne la voit pas).
const PLACE := {"wrench": "hip", "knife": "hip", "pepper": "hip", "taser": "hip", "smoke": "hip", "pistol": "hip",
	"revolver": "hip", "smg": "back", "bat": "back", "shotgun": "back", "sniper": "back"}
## Comment on la porte : une main à la hanche, deux mains en travers du buste, ou sur l'épaule.
const CARRY := {"bat": "shoulder", "shotgun": "two", "sniper": "two", "smg": "two"}
## Un appui sur « frapper » pendant qu'on sort l'arme n'est pas perdu : il part dès qu'elle est en main.
const PRESS_KEPT := 0.4

## Viser : lever le bras, le baisser.
const AIM_UP := 0.12
const AIM_DOWN := 0.18
## Recul de l'épaule (degrés) et temps pour revenir.
const RECOIL := {"pistol": 9.0, "revolver": 14.0, "smg": 6.0, "shotgun": 14.0, "sniper": 13.0, "taser": 6.0}
const RECOIL_BACK := 0.16

## Recharger (décision du porteur : un vrai temps mort). size : balles dans l'arme ; time : [baisser, changer, relever].
const RELOAD := {
	"pistol": {"size": 12, "time": [0.10, 0.55, 0.15]},
	"revolver": {"size": 6, "time": [0.10, 0.80, 0.15]},
	"smg": {"size": 30, "time": [0.10, 0.65, 0.15]},
	"shotgun": {"size": 6, "time": [0.10, 0.85, 0.15]},
	"sniper": {"size": 5, "time": [0.10, 0.85, 0.15]},
}
## Sans tirer pendant ce temps, il recharge de lui-même (là, tirer, rouler ou courir l'interrompt sans perte).
const RELOAD_AFTER := 1.5

## Monter en voiture (décision du porteur : 0,7 s, et 0,5 s quand on est poursuivi), une fois à la portière.
const BOARD := {"open": 0.20, "sit": 0.30, "close": 0.20}
const BOARD_CHASED := {"open": 0.15, "sit": 0.22, "close": 0.13}
## Sortir le conducteur de son siège ; coup de coude dans la vitre d'une voiture fermée à clé.
const PULL := 0.35
const ELBOW := [0.12, 0.18]
## Descendre : ouvrir, sortir, refermer. En fuite, la portière reste ouverte.
const LEAVE := {"open": 0.18, "out": 0.27, "close": 0.20}
## Allure des deux pas jusqu'à la portière (m/s), et temps au-delà duquel on renonce à y aller à pied.
const TO_DOOR := 6.4
const TO_DOOR_MAX := 0.9
## Vélo, trottinette, engin sans portière : enjamber.
const STRADDLE := 0.32

## Au volant : les mains tournent le volant, la tête regarde le virage (degrés).
const WHEEL_TURN := 35.0
const HEAD_TURN := 15.0

## Porte d'une boutique : la main part en avant à cette distance ; refermeture amortie.
const DOOR_REACH := 1.5
const DOOR_ARM := 0.55
const DOOR_BACK := 0.9
## À la porte, en marchant, on ralentit un peu et on est guidé vers le milieu (m au plus).
const DOOR_PACE := 0.62
const DOOR_GUIDE := 0.3

## Parler : se tourner l'un vers l'autre, un geste par réplique, petit salut en partant.
const TURN := 0.2
const TALK := 0.6
const BYE := 0.6

## Arrestation : mains en l'air, l'agent passe derrière, menottes, puis l'écran s'éteint.
const HANDS_UP := 0.25
const BEHIND := 0.55
const CUFFS := 0.5
const CUFF_CLICK := 1.05
const DARK := 1.7
const WAKE := 3.5

## Un témoin sort son téléphone et le porte à l'oreille.
const PHONE := 0.3
