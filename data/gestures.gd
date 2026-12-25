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

# ————————————————————————— Étape 40 : le héros vivant —————————————————————————

## Coups : [préparation, détente, pose tenue, retour]. Le coup porte à la fin de la détente (dégâts et cadence inchangés).
const BLOW := {
	"fists": [0.05, 0.06, 0.2, 0.15], "heavy": [0.07, 0.07, 0.26, 0.2],
	"wrench": [0.06, 0.07, 0.26, 0.16], "bat": [0.06, 0.08, 0.30, 0.18], "knife": [0.05, 0.05, 0.22, 0.13],
}

## Un coup reçu : durée du sursaut et de la grimace ; santé sous laquelle il se tient les côtes et boite.
const FLINCH := 0.35
## Frappé à mains nues : il titube un peu plus longtemps (affichage seulement ; le jeu lui rend la main comme avant).
const REEL := 0.5
const WOUNDED := 0.35
## Tomber ; se relever (compris dans le temps où il est au sol : on reprend la main au même moment qu'avant).
const FALL := 0.17
const GET_UP := 0.70
const GET_UP_FAST := 0.25

## À l'arrêt : le poids passe d'une jambe à l'autre (toutes les… s), puis un petit geste, toujours interrompu
## par le moindre bouton. [montée, tenue, retour].
const SHIFT := [3.2, 6.0]
const IDLE_AFTER := 2.0
const IDLE_EVERY := [5.0, 9.0]
const IDLE := {"scarf": [0.2, 0.8, 0.3], "look": [0.25, 1.3, 0.3], "hips": [0.25, 2.2, 0.3], "cuff": [0.2, 0.9, 0.25],
	"shrug": [0.15, 0.45, 0.25], "dust": [0.12, 0.55, 0.2],
	"radio": [0.15, 1.1, 0.25], "belt": [0.2, 0.7, 0.25], "lapel": [0.2, 0.8, 0.25], "knuckles": [0.2, 0.7, 0.25], "wipe": [0.25, 1.9, 0.3],
	"lock": [0.2, 0.7, 0.25], "ache": [0.3, 1.1, 0.35], "nod": [0.2, 2.0, 0.3], "watch": [0.2, 1.0, 0.25],
	"bounce": [0.15, 1.4, 0.25], "neck": [0.25, 1.3, 0.3], "sweep": [0.35, 2.2, 0.35], "brow": [0.25, 0.9, 0.3], "wring": [0.2, 1.4, 0.25], "measure": [0.25, 1.4, 0.3],
	"snip": [0.2, 1.2, 0.25], "inspect": [0.3, 1.7, 0.3], "tap": [0.2, 1.1, 0.2], "rub": [0.2, 1.1, 0.25], "call": [0.2, 1.3, 0.3]}
const IDLE_CUT := 0.08

## Pieds à l'arrêt (FigureFeet) : sous cette vitesse (m/s) les semelles ne bougent plus ; écart (unités de figurine) et
## tour (rad) qu'on laisse prendre au corps avant de refaire un pas ; hauteur où un pied est levé exprès.
## Au repos (rest secondes sans bouger ni tourner), il ne refait un pas que si la pose l'écarte « firm » fois plus.
const PLANT := {"speed": 0.35, "slack": 0.075, "twist": 0.5, "lifted": 0.13, "reel": 4.5, "rest": 0.5, "firm": 3.0, "tuck": 0.07, "far": 2.4}
## Un pas sur place : durée (s) d'un petit ajustement, d'un pas pressé ; hauteur du pied.
const STEP := {"slow": 0.22, "fast": 0.11, "lift": 0.055}

## La marche (étape 42, lot 4) : le pied se pose devant, reste planté pendant que le corps passe au-dessus, puis se lève.
## reach : jusqu'où il se pose devant et se lève derrière (échelle de la figurine) ; ground : part d'une foulée passée au
## sol (au moins en courant, au plus au pas) ; loose, twist : au-delà, un virage lui fait lever le pied plus tôt ;
## leave, touch : durées pour quitter le sol et pour s'y écraser (s) ; tuck : combien la hanche peut remonter pour
## qu'une jambe ne traverse pas le sol ; clear : hauteur où passe la pointe, au pas puis en courant ; onset : le haut du corps entre dans la marche en tant de secondes.
const STRIDE := {"reach": 0.17, "ground": [0.16, 0.56], "loose": 0.05, "twist": 0.9, "leave": 0.1, "touch": 0.035, "tuck": 0.11, "clear": [0.032, 0.075], "onset": 0.12}

## Regard : les yeux partent d'abord, la tête suit (degrés au plus, à l'arrêt et en marchant).
const GAZE_TURN := 60.0
const GAZE_WALK := 32.0

# ————————————————————————— Étape 40 : les rôles —————————————————————————

## Chaque habitant a un rôle (data/looks.gd), chaque rôle sa posture (rest : où vont ses mains quand il ne fait rien ; lean : buste, + en arrière, degrés ;
## chin : menton, + levé ; feet : écart des pieds) et ses petits gestes d'attente.
const ROLES := {
	"police": {"rest": "belt", "lean": 2.0, "chin": 2.0, "feet": 1.25, "idle": ["look", "radio", "belt", "look"]},
	"melon": {"rest": "crossed", "lean": 5.0, "chin": 7.0, "feet": 1.35, "idle": ["look", "lapel", "knuckles"]},
	"keeper": {"rest": "counter", "lean": -5.0, "chin": 3.0, "feet": 1.0, "idle": ["wipe", "look", "wipe"]},
	"lady": {"rest": "bag", "lean": 1.0, "chin": 0.0, "feet": 0.6, "idle": ["look", "lock", "watch"]},
	"elder": {"rest": "sides", "lean": -9.0, "chin": 6.0, "feet": 0.9, "idle": ["look", "ache", "watch"]},
	"young": {"rest": "pockets", "lean": -3.0, "chin": -2.0, "feet": 1.0, "idle": ["nod", "look", "shrug"]},
	# Bandes et uniformes.
	"rabbit": {"rest": "belly", "lean": -9.0, "chin": -6.0, "feet": 1.15, "idle": ["bounce", "look", "neck"]},
	"guard": {"rest": "arms", "lean": 3.0, "chin": 1.0, "feet": 1.4, "idle": ["look", "neck"]},
	"customs": {"rest": "torch", "lean": -2.0, "chin": 1.0, "feet": 1.25, "idle": ["sweep", "look", "sweep"]},
	"docker": {"rest": "straps", "lean": 5.0, "chin": 3.0, "feet": 1.3, "idle": ["brow", "ache", "look"]},
	# Métiers.
	"farmer": {"rest": "straps", "lean": 4.0, "chin": 3.0, "feet": 1.2, "idle": ["brow", "look", "ache"]},
	"mechanic": {"rest": "hips", "lean": 2.0, "chin": 1.0, "feet": 1.25, "idle": ["wring", "look", "knuckles"]},
	"tailor": {"rest": "counter", "lean": -3.0, "chin": 3.0, "feet": 0.8, "idle": ["measure", "look", "lock"]},
	"barber": {"rest": "counter", "lean": -1.0, "chin": 5.0, "feet": 0.9, "idle": ["snip", "look"]},
	"gunsmith": {"rest": "counter", "lean": 1.0, "chin": 0.0, "feet": 1.25, "idle": ["look", "wipe", "neck"]},
	"jeweler": {"rest": "counter", "lean": -6.0, "chin": 2.0, "feet": 0.8, "idle": ["inspect", "wipe", "look"]},
	"clerk": {"rest": "counter", "lean": -2.0, "chin": 2.0, "feet": 0.8, "idle": ["tap", "look", "watch"]},
	"director": {"rest": "crossed", "lean": 3.0, "chin": 3.0, "feet": 1.0, "idle": ["watch", "lapel", "look"]},
	"seller": {"rest": "joined", "lean": -4.0, "chin": 5.0, "feet": 0.9, "idle": ["rub", "lapel", "look"]},
	"shady": {"rest": "sides", "lean": -5.0, "chin": -3.0, "feet": 0.9, "idle": ["look", "rub", "look"]},
	"trader": {"rest": "hips", "lean": 1.0, "chin": 3.0, "feet": 1.1, "idle": ["call", "wring", "look"]},
	# Un passant ordinaire : les bras le long du corps.
	"adult": {"rest": "", "lean": 1.0, "chin": 0.0, "feet": 0.95, "idle": ["look", "watch", "dust", "shrug"]},
}
## Un passant regarde le héros qui le croise (m), une seconde et demie, pas plus d'une fois toutes les… s.
const NOTICE := 5.5
const NOTICE_FOR := 1.5
const NOTICE_EVERY := 9.0

# ————————————————————————— Étape 40 : les gestes du parcours témoin —————————————————————————

## Gestes d'une traite, [anticipation, action, retour]. L'argent, la caisse, la porte ou l'étoile sont comptés comme avant.
## Gestes de scène (une main tendue, un verre levé, des bras ouverts) : jamais pendant une action, ils peuvent durer.
const SCENE := ["tugged", "unbell", "thank", "hug", "despair", "point", "plead", "flagdrop"]
const TASK := {
	"fist": [0.08, 0.7, 0.2],
	"dance_left": [0.04, 0.3, 0.1], "dance_right": [0.04, 0.3, 0.1], "dance_up": [0.04, 0.34, 0.1], "dance_down": [0.05, 0.36, 0.1], "dance_spin": [0.03, 0.42, 0.06], "dance_slip": [0.05, 0.34, 0.12],
	"skid": [0.0, 0.12, 0.15], "pay": [0.1, 0.25, 0.15], "receive": [0.1, 0.25, 0.15], "mask": [0.1, 0.2, 0.1], "grab": [0.08, 0.2, 0.1],
	"lift": [0.12, 0.28, 0.1], "drop": [0.1, 0.25, 0.1], "load": [0.1, 0.25, 0.1], "unload": [0.12, 0.28, 0.1],
	"radio": [0.1, 0.8, 0.2], "startle": [0.05, 0.15, 0.3], "peek": [0.2, 5.6, 0.3], "emerge": [0.2, 0.3, 0.2],
	"cash": [0.15, 0.3, 0.2], "hand": [0.15, 0.3, 0.2],
	# Morceau 4 : bateaux et eau, téléphone, studio, coiffeur et cabine, grues, rue.
	"leap": [0.12, 0.33, 0.15], "climb": [0.1, 0.35, 0.2], "shake": [0.05, 0.5, 0.15], "phone": [0.08, 0.12, 0.15],
	"safe": [0.1, 0.3, 0.2], "wardrobe": [0.1, 0.3, 0.2], "stretch": [0.15, 0.6, 0.25], "admire": [0.12, 0.65, 0.2], "ladder": [0.1, 0.55, 0.1],
	"halt": [0.1, 0.65, 0.2], "toss": [0.05, 0.08, 0.2], "raise": [0.1, 0.3, 0.1],
	# Étape 41 : les rencontres de la rue (poses : scripts/render/figure_moments.gd).
	"stoop": [0.06, 0.34, 0.12], "snatch": [0.12, 0.34, 0.14], "tugged": [0.08, 0.9, 0.3], "give": [0.12, 0.35, 0.2], "hand_over": [0.1, 0.42, 0.18], "unbell": [0.14, 1.0, 0.2], "thank": [0.15, 0.8, 0.25], "hug": [0.15, 0.9, 0.25], "shove": [0.12, 0.22, 0.2],
	"tear": [0.1, 0.4, 0.2], "despair": [0.15, 1.6, 0.3], "salute": [0.1, 0.4, 0.2], "point": [0.15, 1.1, 0.25], "kick": [0.14, 0.2, 0.2], "plead": [0.15, 1.2, 0.25], "flagdrop": [0.0, 0.75, 0.25]}
## Travaux qui durent (forcer, crocheter, écouter, percer, découper, remplir le sac) : entrer, sortir.
const WORK := [0.15, 0.15]

## Un adversaire annonce son coup : il arme pendant ce temps (sa cadence et ses dégâts ne changent pas), et de cette
## distance quand c'est le premier.
const WIND := 0.35
const WIND_FROM := 2.6
## Pas de côté du client au comptoir, pour qu'on voie ses mains (m, à l'écran seulement).
const COUNTER_STEP := 0.42
## … et le quart de tour du héros quand il paie, pour la même raison (rad).
const COUNTER_TURN := 0.75
## Devant une porte à forcer, une serrure, un coffre : un pas de côté et un quart de tour, pour voir l'outil (m, rad).
const WORK_STEP := 0.34
const WORK_TURN := 0.62
## Téléphone sorti dos à la caméra : il se tourne vers le sud, de cet angle sous l'horizontale (rad).
const PHONE_TURN := 0.45

## Objets : [avant de bouger, mouvement, fin amortie].
const DOOR := [0.08, 0.35, 0.5]
const DOOR_FORCED := [0.0, 0.16, 0.55]
const VAULT := [0.4, 1.2, 0.3]
const TILL := [0.03, 0.1, 0.2]
const TILL_OPEN := 0.7
const CONTAINER := [0.3, 0.9, 0.3]
## Jusqu'où tournent les battants (degrés) : presque à plat contre les voisins, ils ne cachent pas le héros.
const CONTAINER_SWING := 165.0
const BOOT := [0.08, 0.25, 0.2]
const BOOT_OPEN := 0.55
const BARRIER := [0.2, 1.0, 0.3]
const BARRIER_NEAR := 12.0
const BARRIER_WALK := 3.6
## Un objet ramassé suit la main puis va au sac.
const FLY := 0.2

## La foule : ceux qui sont trop loin pour avoir peur s'arrêtent et regardent (m, s, combien, part au téléphone).
const CURIOUS := [15.0, 27.0]
const CURIOUS_FOR := [4.0, 8.0]
const CURIOUS_MAX := 3
## Fin de la peur : il ralentit et regarde derrière lui.
const CALM_DOWN := 3.2

# ————————————————————————— Étape 40 : le reste des gestes (morceau 4) —————————————————————————

## Bateau : appui sur le bord puis saut (« leap »), plus long quand la coque est loin (m/s dans le saut, s au plus).
const LEAP_SPEED := 8.5
const LEAP_MAX := 0.5
## Hors de l'eau : il ruisselle et laisse des pas mouillés (s).
const DRIP := 1.6
const WET_FEET := 9.0

## Dormir : aller au bord du lit, s'asseoir, s'allonger, l'écran s'éteint ; au réveil, s'asseoir, s'étirer.
const BED := {"walk": 0.35, "sit": 0.3, "lie": 0.5, "wake": 0.55, "up": 0.35}
## Porte du coffre-fort, battants de l'armoire, rideau de la cabine : [avant de bouger, mouvement, fin amortie] ; ouverture (degrés).
const SAFE_DOOR := [0.03, 0.3, 0.2]
const SAFE_OPEN := 112.0
const WARDROBE_OPEN := 100.0
const CURTAIN := [0.0, 0.32, 0.15]
## Chez le coiffeur, dans la cabine : la scène entière (s) ; Rond ou le stick la coupe net.
const HAIRCUT := 2.3
const FITTING := 1.5
## Parapluie : [déploiement, claquement], secoué avant d'être refermé.
const UMBRELLA := [0.1, 0.25]
const UMBRELLA_SHAKE := 0.45
## S'asseoir sur un banc, s'en relever : aller au bord, se tourner, s'asseoir.
const SEAT := [0.15, 0.35, 0.2]
## Ce qui se couvre dans ce temps-là (m) ; de plus loin, le geste s'allonge d'autant.
const SEAT_STEP := 0.7
## « Halte ! » : un agent, le bras tendu, pas plus d'une fois toutes les… s.
const HALT_NEAR := 13.0
const HALT_EVERY := 14.0
## Passerelle d'un navire : relever, abaisser.
const GANGWAY := [0.3, 1.5, 0.3]
## Rideau de fer : il tombe, puis rebondit (m).
const SHUTTER := [0.05, 0.42, 0.3]
const SHUTTER_BOUNCE := 0.04
## Une vitrine se fend, puis tombe en morceaux (s).
const CRACK := 0.07
## Grues : la mécanique démarre et s'arrête en douceur (s).
const CRANE_EASE := 0.16
## Deux-roues : pied à terre sous cette vitesse (m/s), le temps de le poser (s) ; en relever un qui est couché (s).
const FOOT_DOWN := 0.5
const FOOT_TIME := 0.22
## Casque de deux-roues (étape 41) : l'enfiler, le reposer (s) ; part des dégâts d'une chute qui passe quand même.
const LID_ON := 0.46
const LID_OFF := 0.42
const LID_SAVES := 0.55
## Roue arrière annoncée à partir de tant de mètres.
const WHEELIE_TOLD := 12.0
const RAISE := 0.4
## Moteur au ralenti : tremblement de la caisse (m).
const IDLE_SHAKE := 0.004
## Contre son abri, il vient l'épaule au mur : le pas (m) et le tour (rad, depuis dos au mur).
const COVER_STEP := 0.2
const COVER_TURN := 0.6
## Culasse, pompe, barillet, verrou : [course, retour] ; quand la pompe et le verrou reviennent (s après le coup).
const SLIDE := [0.03, 0.07]
const PUMP := [0.16, 0.12, 0.12]
const BOLT := [0.04, 0.14]
const DRUM := 0.12
## Herbe : couchée sous les pas, puis elle se redresse (s).
const GRASS_BACK := 0.6
## Pas dans le sable, la terre ou sur le sol mouillé : effacés entre 8 et 12 s.
const PRINT_LIFE := [8.0, 12.0]
