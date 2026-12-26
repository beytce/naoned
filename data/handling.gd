extends RefCounted
## CONDUITE — le caractère de chaque voiture (étape 32), lu par scripts/entities/car_physics.gd.
## La vitesse de pointe, l'accélération et le freinage restent dans data/vehicles.gd.
##
## mass : poids en tonnes (chocs, élan). drive : roues motrices, "fwd" (traction : elle tire droit),
##   "rwd" (propulsion : l'arrière glisse quand on accélère), "awd" (quatre roues motrices : ça accroche).
## grip : adhérence sur le sec (m/s² : plus c'est haut, plus elle vire vite et court).
## tail : 0 l'arrière est vissé au sol … 1 il part facilement (dérapages au frein à main et à l'accélérateur).
## response : vivacité du volant (0,5 : lourd et lent … 2 : nerveux). inertia : effort pour la faire pivoter.
## assist : aide au contre-braquage (0 aucune … 1 elle se rattrape seule).
## wet : adhérence gardée sous la pluie. loose : aisance hors du bitume (0 … 1 : tout-terrain).
## gears / shift : rapports et temps de passage (s) ; un électrique n'a qu'un rapport.
## roll, pitch : de combien la caisse penche dans les virages et plonge au freinage. stiff : dureté des ressorts.
## tag : une phrase affichée la première fois qu'on la conduit.

const DEFAULT := {"mass": 1.1, "drive": "fwd", "grip": 24.0, "tail": 0.4, "response": 1.0, "inertia": 1.0, "assist": 0.75,
	"wet": 0.62, "loose": 0.15, "gears": 5, "shift": 0.18, "roll": 1.0, "pitch": 1.0, "stiff": 1.0, "tag": ""}

const CARS := {
	"citadine": {"mass": 0.9, "grip": 24.0, "tail": 0.42, "response": 1.25, "inertia": 0.85, "roll": 1.1, "stiff": 1.1,
		"tag": "Légère et joueuse, elle se faufile partout."},
	"puce": {"mass": 1.0, "grip": 27.0, "tail": 0.5, "response": 1.5, "inertia": 0.8, "roll": 0.65, "stiff": 1.6,
		"tag": "Un kart : collée au sol, elle tourne au quart de tour."},
	"cigale": {"mass": 0.6, "grip": 17.5, "tail": 0.25, "response": 0.8, "inertia": 0.9, "assist": 0.9, "gears": 4, "shift": 0.34, "wet": 0.66,
		"roll": 2.6, "pitch": 2.2, "stiff": 0.5, "loose": 0.55, "tag": "Molle comme un matelas : elle se couche dans les virages, et passe partout."},
	"garrigue": {"mass": 0.75, "grip": 19.0, "tail": 0.3, "response": 0.95, "gears": 4, "shift": 0.3, "roll": 2.0, "pitch": 1.7, "stiff": 0.65, "loose": 0.5,
		"tag": "Haute sur pattes et souple, à l'aise sur les chemins."},
	"berline": {"mass": 1.3, "drive": "rwd", "grip": 22.0, "tail": 0.62, "response": 0.9, "inertia": 1.1, "assist": 0.7, "gears": 4, "shift": 0.26,
		"roll": 1.6, "pitch": 1.5, "stiff": 0.75, "tag": "Propulsion à l'ancienne : l'arrière danse quand tu accélères en virage."},
	"taxi": {"mass": 1.35, "drive": "rwd", "grip": 22.5, "tail": 0.55, "response": 0.95, "inertia": 1.1, "gears": 5, "shift": 0.24,
		"roll": 1.5, "pitch": 1.4, "stiff": 0.8, "tag": "Usé mais vaillant : l'arrière glisse volontiers."},
	"comtesse": {"mass": 1.75, "drive": "rwd", "grip": 22.5, "tail": 0.45, "response": 0.72, "inertia": 1.35, "assist": 0.8, "gears": 5, "shift": 0.3,
		"roll": 1.7, "pitch": 1.8, "stiff": 0.6, "tag": "Un salon qui roule : lourde, douce, longue à arrêter."},
	"cabriolet": {"mass": 1.05, "drive": "rwd", "grip": 26.5, "tail": 0.72, "response": 1.35, "inertia": 0.9, "assist": 0.65, "gears": 5, "shift": 0.16,
		"roll": 0.9, "stiff": 1.25, "tag": "Propulsion légère et nerveuse : la reine du dérapage."},
	"fleche": {"mass": 1.3, "drive": "rwd", "grip": 31.0, "tail": 0.6, "response": 1.55, "inertia": 0.95, "assist": 0.7, "gears": 6, "shift": 0.08, "wet": 0.56,
		"roll": 0.45, "pitch": 0.7, "stiff": 2.0, "loose": 0.0, "tag": "Une lame : énorme adhérence sur le sec, piégeuse sous la pluie."},
	"police": {"mass": 1.4, "drive": "awd", "grip": 27.0, "tail": 0.45, "response": 1.2, "assist": 0.85, "gears": 6, "shift": 0.12, "wet": 0.7,
		"roll": 0.8, "stiff": 1.4, "tag": "Préparée pour la poursuite : elle accroche et pardonne."},
	"foudre": {"mass": 1.85, "drive": "awd", "grip": 26.5, "tail": 0.4, "response": 1.2, "inertia": 1.15, "assist": 0.9, "gears": 1, "wet": 0.68,
		"roll": 0.7, "pitch": 1.1, "stiff": 1.4, "tag": "Départ foudroyant et silencieux, mais lourde au freinage."},
	"eclair": {"mass": 2.0, "drive": "awd", "grip": 24.0, "tail": 0.35, "response": 1.0, "inertia": 1.25, "assist": 0.9, "gears": 1, "wet": 0.68, "loose": 0.3,
		"roll": 1.1, "pitch": 1.2, "stiff": 1.1, "tag": "Grande électrique : tout de suite là, un peu lourde en virage."},
	"mesange": {"mass": 1.35, "grip": 24.5, "tail": 0.35, "response": 1.3, "assist": 0.85, "gears": 1, "wet": 0.66,
		"roll": 0.9, "stiff": 1.2, "tag": "Petite électrique : vive, douce et facile."},
	"tramontane": {"mass": 1.7, "drive": "awd", "grip": 21.5, "tail": 0.35, "response": 0.88, "inertia": 1.2, "assist": 0.85, "gears": 6, "shift": 0.2, "wet": 0.7, "loose": 0.55,
		"roll": 1.6, "pitch": 1.4, "stiff": 0.85, "tag": "SUV : haut, stable, il penche mais il ne lâche pas."},
	"maquis": {"mass": 1.9, "drive": "awd", "grip": 20.5, "tail": 0.45, "response": 0.85, "inertia": 1.15, "gears": 5, "shift": 0.26, "wet": 0.74, "loose": 0.95,
		"roll": 1.9, "pitch": 1.7, "stiff": 0.75, "tag": "4×4 : il se moque de la boue, du sable et des trottoirs."},
	# Voitures d'aujourd'hui (étape 43).
	"koa": {"mass": 1.45, "grip": 23.0, "tail": 0.34, "response": 1.02, "inertia": 1.05, "assist": 0.88, "gears": 6, "shift": 0.12, "wet": 0.68, "loose": 0.35,
		"roll": 1.25, "pitch": 1.1, "stiff": 1.05, "tag": "Petit SUV hybride : haut, sage, il pardonne tout."},
	"k3": {"mass": 1.35, "grip": 27.5, "tail": 0.42, "response": 1.35, "inertia": 0.95, "assist": 0.82, "gears": 7, "shift": 0.08, "wet": 0.66, "loose": 0.05,
		"roll": 0.65, "pitch": 0.8, "stiff": 1.6, "tag": "Compacte affûtée : elle vire à plat et ne lâche rien."},
	"thalie": {"mass": 1.1, "grip": 24.5, "tail": 0.4, "response": 1.2, "inertia": 0.9, "roll": 1.05, "stiff": 1.1, "wet": 0.65,
		"tag": "Tout le monde en a une, et personne ne s'en plaint."},
	"b802": {"mass": 1.12, "grip": 25.5, "tail": 0.5, "response": 1.4, "inertia": 0.85, "gears": 6, "shift": 0.13, "roll": 0.85, "stiff": 1.3,
		"tag": "Petit volant, grandes griffes : l'arrière pivote dès que tu lèves le pied."},
	"baroud": {"mass": 1.4, "drive": "awd", "grip": 20.5, "tail": 0.42, "response": 0.92, "inertia": 1.05, "gears": 6, "shift": 0.22, "wet": 0.72, "loose": 0.8,
		"roll": 1.7, "pitch": 1.5, "stiff": 0.75, "tag": "Rustique et increvable : les chemins, c'est son bitume."},
	"valsette": {"mass": 0.82, "grip": 21.5, "tail": 0.46, "response": 1.3, "inertia": 0.8, "gears": 5, "shift": 0.2, "roll": 1.5, "pitch": 1.4, "stiff": 0.8,
		"tag": "Une bille : trois fois rien sur la balance, et le sourire."},
	"granit": {"mass": 2.5, "drive": "awd", "grip": 21.5, "tail": 0.5, "response": 0.8, "inertia": 1.3, "assist": 0.8, "gears": 7, "shift": 0.12, "wet": 0.74, "loose": 0.85,
		"roll": 1.6, "pitch": 1.7, "stiff": 0.85, "tag": "Deux tonnes et demie au carré : il pousse, il grimpe, il penche."},
	"burrasca": {"mass": 1.42, "drive": "awd", "grip": 33.0, "tail": 0.55, "response": 1.65, "inertia": 0.9, "assist": 0.72, "gears": 7, "shift": 0.05, "wet": 0.55,
		"roll": 0.35, "pitch": 0.6, "stiff": 2.2, "loose": 0.0, "tag": "Dix cylindres dans le dos : elle hurle, elle colle, elle déteste la pluie."},
	"copine": {"mass": 0.5, "grip": 18.5, "tail": 0.2, "response": 1.35, "inertia": 0.8, "assist": 0.95, "gears": 1, "wet": 0.66, "roll": 1.8, "pitch": 1.5, "stiff": 0.8,
		"tag": "Sans permis, sans bruit et sans se presser : 45 km/h, pas un de plus."},
	"pickup": {"mass": 1.8, "drive": "rwd", "grip": 20.0, "tail": 0.7, "response": 0.85, "inertia": 1.25, "assist": 0.65, "gears": 5, "shift": 0.26, "loose": 0.6,
		"roll": 1.7, "pitch": 1.6, "stiff": 0.75, "tag": "Benne vide, arrière léger : il chasse dès que tu accélères."},
	"camionnette": {"mass": 1.9, "grip": 18.0, "tail": 0.35, "response": 0.65, "inertia": 1.4, "assist": 0.85, "gears": 4, "shift": 0.36,
		"roll": 2.1, "pitch": 1.7, "stiff": 0.6, "tag": "Haute et lourde : freine tôt, tourne large."},
	"pompiers": {"mass": 7.5, "drive": "rwd", "grip": 16.5, "tail": 0.25, "response": 0.55, "inertia": 1.5, "assist": 0.95, "gears": 6, "shift": 0.35, "wet": 0.68, "loose": 0.35,
		"roll": 1.5, "pitch": 1.4, "stiff": 0.55, "tag": "Sept tonnes d'eau et d'échelles : tout le monde s'écarte, mais freine tôt."},
	"ambulance": {"mass": 2.6, "grip": 20.5, "tail": 0.35, "response": 0.8, "inertia": 1.3, "assist": 0.9, "gears": 6, "shift": 0.22, "wet": 0.68,
		"roll": 1.8, "pitch": 1.6, "stiff": 0.7, "tag": "Rapide et haute : douce avec le blessé, nerveuse avec toi."},
	"depanneuse": {"mass": 3.4, "drive": "rwd", "grip": 18.5, "tail": 0.45, "response": 0.72, "inertia": 1.4, "assist": 0.85, "gears": 5, "shift": 0.32, "loose": 0.45,
		"roll": 1.5, "pitch": 1.5, "stiff": 0.7, "tag": "Un treuil sur roues : elle tire n'importe quoi, sans se presser."},
	"blinde": {"mass": 6.0, "drive": "rwd", "grip": 16.0, "tail": 0.2, "response": 0.55, "inertia": 1.5, "assist": 0.95, "gears": 5, "shift": 0.4,
		"roll": 1.2, "pitch": 1.2, "stiff": 0.6, "tag": "Un coffre-fort qui roule : il pousse tout, et tourne quand il peut."},
	"bus": {"mass": 9.0, "drive": "rwd", "grip": 14.5, "tail": 0.2, "response": 0.42, "inertia": 1.5, "assist": 0.95, "gears": 5, "shift": 0.5,
		"roll": 1.5, "pitch": 1.3, "stiff": 0.45, "tag": "Neuf tonnes : rien ne l'arrête, surtout pas ses freins."},
	# Deux-roues à moteur (bike_physics.gd). hop : élan du petit saut (m/s) ; rear : angle de la roue arrière (rad).
	"libellule": {"mass": 0.24, "drive": "rwd", "grip": 21.0, "tail": 0.3, "response": 1.7, "inertia": 2.2, "assist": 0.95, "gears": 4, "shift": 0.2, "wet": 0.6, "loose": 0.15,
		"stiff": 0.9, "hop": 3.0, "rear": 0.34, "tag": "Un moulin à café sur deux roues : elle se glisse partout, sans se presser."},
	"rascasse": {"mass": 0.32, "drive": "rwd", "grip": 26.5, "tail": 0.5, "response": 1.6, "inertia": 2.4, "assist": 0.85, "gears": 6, "shift": 0.08, "wet": 0.52, "loose": 0.05,
		"stiff": 1.3, "hop": 3.3, "rear": 0.62, "tag": "Que du moteur : elle se cabre, elle hurle, et elle pique au freinage."},
	"chevrette": {"mass": 0.26, "drive": "rwd", "grip": 21.5, "tail": 0.7, "response": 1.7, "inertia": 2.2, "assist": 0.85, "gears": 5, "shift": 0.12, "wet": 0.66, "loose": 0.92,
		"stiff": 0.6, "hop": 4.6, "rear": 0.56, "tag": "Haute et légère : chemins, talus et trottoirs, elle saute par-dessus tout."},
}

## Solidité de la caisse (étape 42) : un choc abîme d'autant moins que le nombre est grand (1 : comme avant). Une petite
## légère se froisse vite, un gros véhicule encaisse. Les balles comptent pour moitié de cet écart (bullet_guard).
const TOUGH := {
	"cigale": 1.5, "puce": 1.7, "citadine": 1.7, "mesange": 1.8, "garrigue": 1.8, "cabriolet": 1.8, "fleche": 1.8,
	"berline": 2.0, "taxi": 2.1, "foudre": 2.1, "eclair": 2.2, "comtesse": 2.3, "police": 2.2, "tramontane": 2.4, "pickup": 2.5,
	"camionnette": 2.3, "maquis": 2.8, "ambulance": 2.6, "depanneuse": 3.0, "tracteur": 3.0, "chariot": 2.5, "bus": 3.6, "pompiers": 3.6,
	"copine": 1.3, "valsette": 1.6, "thalie": 1.9, "b802": 1.9, "burrasca": 1.8, "k3": 2.0, "koa": 2.2, "baroud": 2.5, "granit": 3.0,
	# Le fourgon blindé garde sa valeur : l'attaque est réglée dans data/coups.gd.
	"blinde": 1.0,
}
const TOUGH_DEFAULT := 1.5

## Poids (t) de ce qui n'a pas cette conduite, pour les chocs.
const MASSES := {"velo": 0.1, "trottinette": 0.1, "dorade": 0.7, "chariot": 3.0, "tracteur": 3.5, "vedette": 8.0, "douane": 12.0, "chalutier": 60.0, "remorqueur": 90.0}

## Adhérence de chaque sol (1 = bitume sec) et ce qu'il freine (m/s²). Une voiture tout-terrain
## (loose) perd bien moins.
const SURFACES := {
	"asphalt": {"grip": 1.0, "drag": 0.0}, "stone": {"grip": 0.96, "drag": 0.0}, "tile": {"grip": 0.8, "drag": 0.0}, "wood": {"grip": 0.86, "drag": 0.3},
	"dirt": {"grip": 0.68, "drag": 0.9}, "grass": {"grip": 0.6, "drag": 1.8}, "sand": {"grip": 0.52, "drag": 4.5}, "field": {"grip": 0.5, "drag": 3.0},
}


static func mass_of(style: String) -> float:
	return float(CARS[style].mass) if CARS.has(style) else float(MASSES.get(style, DEFAULT.mass))


static func tough(style: String) -> float:
	return float(TOUGH.get(style, TOUGH_DEFAULT))


static func bullet_guard(style: String) -> float:
	return 1.0 + (tough(style) - 1.0) * 0.5


static func of(style: String) -> Dictionary:
	var out := DEFAULT.duplicate()
	out.merge(CARS.get(style, {}), true)
	return out
