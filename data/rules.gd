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
	# Étape 42 : menacer un passant d'une arme, lui prendre son argent.
	"threat": {"points": 20, "range": 14.0, "name": "Menace"},
	"mugging": {"points": 35, "range": 16.0, "name": "Vol à main armée"},
	# Étape 41 : garder le sac d'une dame, cacher un homme recherché.
	"theft": {"points": 20, "range": 14.0, "name": "Vol"},
	"street_race": {"points": 25, "range": 30.0, "name": "Course de rue"},
	"street_race_big": {"points": 60, "range": 30.0, "name": "Course de rue"},
	"fugitive": {"points": 25, "range": 20.0, "name": "Complicité"},
	"robbery": {"points": 60, "range": 16.0, "name": "Braquage"},
	# La bijouterie des Hauts-Pralines : 3 étoiles d'un coup.
	"casino": {"points": 150, "range": 20.0, "name": "Braquage du casino"},
	"robbery_big": {"points": 110, "range": 18.0, "name": "Braquage d'une bijouterie"},
	# Étape 22 : contrebande (la douane l'a vu), selon la marchandise : une, deux ou trois étoiles.
	"contraband_1": {"points": 30, "range": 14.0, "name": "Contrebande"},
	"contraband_2": {"points": 60, "range": 14.0, "name": "Contrefaçon"},
	"contraband_3": {"points": 115, "range": 16.0, "name": "Trafic d'armes"},
	# Étape 23 : pris dans le bois aux truffes par le garde.
	"poaching": {"points": 25, "range": 14.0, "name": "Vol de truffes"},
	# Étape 17 : les casses.
	"burglary": {"points": 30, "range": 12.0, "name": "Effraction"},
	# Étape 41 : le distributeur arraché (2 étoiles), le fourgon blindé (3).
	"atm": {"points": 55, "range": 20.0, "name": "Vol d'un distributeur"},
	"villa": {"points": 60, "range": 16.0, "name": "Cambriolage"},
	"estate": {"points": 150, "range": 20.0, "name": "Vol de la Mirabelle d'or"},
	"convoy": {"points": 115, "range": 24.0, "name": "Attaque du fourgon blindé"},
	"jewelry_heist": {"points": 110, "range": 18.0, "name": "Casse d'une bijouterie"},
	"bank_heist": {"points": 110, "range": 18.0, "name": "Braquage d'une banque"},
	# Étape 38 : du plus petit coup (2 étoiles) au plus gros (5).
	"heist_small": {"points": 60, "range": 16.0, "name": "Casse d'une bijouterie"},
	"heist_crown": {"points": 210, "range": 20.0, "name": "Casse de la Perle-de-Sucre"},
	"bank_heist_big": {"points": 320, "range": 20.0, "name": "Braquage de la Banque de la Mirabelle"},
	# Un agent croise quelqu'un de masqué : il le trouve louche (une étoile).
	"masked": {"points": 20, "range": 14.0, "name": "Individu masqué"},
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
const OFFICER_SPEED := 7.2
## Arrestation : rester à portée d'un policier pendant ce temps.
const ARREST_TIME := 1.1
## Au volant, il faut d'abord ouvrir la portière : un peu plus long, le temps de repartir si on a encore la place.
const ARREST_TIME_CAR := 2.6
const ARREST_RANGE := 1.8
## Jusqu'à 2 étoiles, les policiers utilisent le taser ; à partir de 3, ils tirent.
const POLICE_GUN_FROM := 3
const POLICE_TASER := {"range": 6.0, "cooldown": 2.6, "chance": 0.6, "stun": 2.2}
const POLICE_PISTOL := {"range": 15.0, "cooldown": 1.3, "chance": 0.45, "damage": 8.0, "car_damage": 5.0}

## Une poursuite en voiture (étape 42). speed : allure des voitures de police selon les étoiles (m/s) ; catch_up : ce qu'elles
## ajoutent quand elles sont loin (far m). Elles suivent à gap mètres, chacune derrière la précédente (rank m de plus) ; dès
## ram_from étoiles, une seule à la fois vient pousser (ram_for s, ram_push m/s de plus que le fuyard), puis relâche
## ram_every s. Celle qui arrive de face se range à droite et le laisse passer, sans jamais lui foncer dessus.
## dropped : semée de plus que ça, une voiture est remplacée par une autre qui arrive par une rue voisine.
## halted : il faut que le fuyard soit arrêté depuis ce temps (s) pour que l'équipage descende.
const CHASE := {"speed": [0.0, 13.0, 14.5, 17.0, 18.5, 20.0], "catch_up": 3.0, "far": 45.0, "gap": 6.5, "rank": 7.0,
	"ram_from": 3, "ram_for": 1.5, "ram_push": 3.2, "ram_every": [6.0, 11.0], "meet": 46.0, "meet_speed": 4.0, "halted": 0.9, "dropped": 112.0}

# ————————————————————————— Police qui monte en puissance (lot D) —————————————————————————
## Barrage (en travers de la route, devant le joueur qui fuit en voiture : une voiture sur une file à 3 étoiles,
## deux sur toute la largeur dès ROADBLOCK_FULL) à partir de 3 étoiles, au plus un toutes les ROADBLOCK_GAP secondes, entre 70 et 110 m devant lui.
const ROADBLOCK_FROM := 3
const ROADBLOCK_FULL := 4
const ROADBLOCK_GAP := 28.0
const ROADBLOCK_AHEAD := [70.0, 110.0]
## Herse posée devant le barrage à partir de 4 étoiles : elle crève les pneus qui passent dessus.
const SPIKES_FROM := 4
const SPIKES_BEFORE := 14.0
## Hélicoptère à partir de 4 étoiles : il tourne au-dessus du joueur et le voit de loin, sauf
## à l'intérieur, sous un tunnel ou dans la fumée. Projecteur la nuit. À 5 étoiles, un tireur à bord.
const HELI_FROM := 4
const HELI_SPEED := 20.0
const HELI_SIGHT := 32.0
const HELI_ALT := 8.0
const HELI_SNIPER := {"cooldown": 3.2, "chance": 0.3, "damage": 12.0, "car_damage": 6.0}
## Les agents à pied se répartissent autour du joueur pour l'encercler (à plus de 6 m).
const FLANK_FROM := 2
## Dans un grand intérieur (étape 41) : combien d'agents entrent à la suite du suspect, selon les étoiles ; les autres tiennent la porte.
const HALL_TEAM := [1, 1, 2, 3, 4, 5]
## Gangs armés (lot D) : l'arme de chaque membre, tirée de cette liste selon son numéro.
## « fists » = aux poings. Les membres armés d'un pistolet tirent aussi sur une voiture.
const GANG_ARMS := {
	"melon": ["pistol", "knife", "pistol", "fists"],
	"lapins": ["bat", "knife", "pistol", "bat", "fists"],
	"vigiles": ["taser", "fists", "taser", "fists"],
}
const GANG_PISTOL := {"range": 14.0, "cooldown": 1.5, "chance": 0.35, "damage": 7.0, "car_damage": 4.0}
const GANG_TASER := {"range": 6.0, "cooldown": 2.8, "chance": 0.55, "stun": 2.0}
## Dans une grande salle, ceux qui nous poursuivent : vitesse (m/s), distance où ils renoncent (m).
const HALL_RUN := 5.6
const HALL_CHASE := 34.0
## Coup avec une arme de corps à corps (batte, couteau) : dégâts du coup de poing × ce facteur.
const GANG_MELEE := {"bat": 2.2, "knife": 2.6}
## Un gang armé poursuit un joueur en voiture tant qu'il est à moins de cette distance.
const GANG_CAR_CHASE := 22.0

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
## Ticket de bus (étape 22).
const BUS_FARE := 2
const EXPLOSION_RADIUS := 9.0
const EXPLOSION_DAMAGE := 140.0

# ————————————————————————— Casses (étape 17) —————————————————————————
## Le butin (bijoux, billets marqués, lingots) ne se dépense pas : il faut le revendre au receleur,
## qui en donne cette part (décision du porteur : 60 %), la nuit seulement, et rien si la police suit.
const FENCE_SHARE := 0.6
const FENCE_HOURS := [21, 5]
## Ce que tient le sac (valeur du butin, en euros) ; le grand sac du receleur en tient plus.
const BAG_CAP := 15000
const BIG_BAG_CAP := 40000
## Les lingots pèsent : chaque pile de lingots ralentit la course (au plus -35 %).
const GOLD_SLOW := 0.1
const GOLD_SLOW_MAX := 0.35
## Outils du receleur : [nom, prix].
const TOOLS := {
	"crowbar": ["Pied-de-biche", 90],
	"drill": ["Perceuse à coffre", 650],
	"big_bag": ["Grand sac", 300],
	# Étape 38 : les outils silencieux.
	"picks": ["Crochets", 160],
	"cutter": ["Coupe-verre", 220],
	"scope": ["Stéthoscope", 350],
	# Étape 41 : elle ouvre n'importe quel coffre d'un coup, une seule fois, et réveille tout le quartier.
	"charge": ["Charge explosive", 900],
}
## Temps des gestes (secondes) : forcer une porte, couper le courant, prendre une pile du coffre.
const CROWBAR_TIME := 2.5
const FUSE_WORK := 2.0
const GRAB_TIME := 1.2
## Groupe de secours éteint : caméras, faisceaux et alarme éteints pendant ce temps (au boîtier de la rue : data/heists.gd).
const POWER_CUT := 150.0
## Perceuse posée sur le coffre (durée : data/heists.gd) : laissée seule, elle se coince tant de fois.
const DRILL_JAMS := 2
## Le directeur menacé ouvre le coffre en ce temps (l'alarme silencieuse part tout de suite).
const DIRECTOR_TIME := 10.0
## Après un casse, le coffre (ou les vitrines) reste vide : 2 à 4 journées de jeu selon le niveau (data/heists.gd).
## Au plus (sert à relire les sauvegardes) :
const HEIST_COOLDOWN := 4320.0
## Caméras : portée (m) et demi-angle de vue (radians). Elles voient le visage de qui n'est pas masqué.
## (Portée : data/heists.gd, CAMERA_REACH.)
const CAMERA_HALF_ANGLE := 0.5
## Un visage filmé reste « reconnu » ce temps après le passage devant la caméra.
const FACE_MEMORY := 90.0
## Vigile de nuit : portée et demi-angle de sa lampe ; il entend le bruit (vitre, perceuse) d'ici.
const GUARD_SIGHT := 7.0
const GUARD_HALF_ANGLE := 0.6
const GUARD_HEARING := 14.0
## Gardes armés des banques (le jour).
const GUARD_PISTOL := {"range": 13.0, "cooldown": 1.25, "chance": 0.4, "damage": 9.0}
## Un garde remarque quelqu'un de masqué dans la banque (à cette distance, après ce temps).
const MASK_NOTICE := 10.0
const MASK_NOTICE_TIME := 1.5
## Retirer son masque hors de vue de la police, sans avoir été reconnu : deux étoiles de moins.
const UNMASK_STARS := 2
## Reconnu (visage vu pendant un crime) : la police met plus longtemps à lâcher.
const IDENTIFIED_LOSE := 1.5
## Dans la voiture que la police a repérée : plus longtemps aussi.
const KNOWN_CAR_LOSE := 1.5
## Un agent ne signale pas un masque plus d'une fois par ce temps.
const MASK_SUSPICION_GAP := 30.0

# ————————————————————————— Météo (étape 18) —————————————————————————
## Durée d'un temps (secondes réelles, entre deux tirages).
const WEATHER_SPELL := [180.0, 420.0]
## Chances relatives de chaque temps (le Midi : surtout du soleil).
const WEATHER_ODDS := {"clear": 55, "cloudy": 22, "rain": 17, "storm": 6}
## Secondes de pluie franche pour tremper le sol ; secondes pour sécher (au soleil).
const WET_TIME := 50.0
const DRY_TIME := 160.0
