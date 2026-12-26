extends RefCounted
## Modèles de véhicules : taille, conduite, nom dans les phrases.
## Les deux-roues (vélo, trottinette) se louent aux stations en libre-service.

const STYLES := {
	"citadine": {"label": "la voiture", "max_speed": 20.0, "max_reverse": 5.0, "accel": 9.0, "brake": 20.0,
		"reverse_accel": 6.0, "turn_rate": 2.3, "length": 3.9, "width": 1.8},
	"police": {"label": "la voiture de police", "max_speed": 23.0, "max_reverse": 5.0, "accel": 10.5, "brake": 20.0,
		"reverse_accel": 6.0, "turn_rate": 2.3, "length": 4.4, "width": 1.85},
	"berline": {"label": "la berline", "max_speed": 23.0, "max_reverse": 5.0, "accel": 9.5, "brake": 20.0,
		"reverse_accel": 6.0, "turn_rate": 2.1, "length": 4.6, "width": 1.85},
	"taxi": {"label": "le taxi", "max_speed": 22.0, "max_reverse": 5.0, "accel": 9.5, "brake": 20.0,
		"reverse_accel": 6.0, "turn_rate": 2.1, "length": 4.6, "width": 1.85, "color": "#e0c25a"},
	"camionnette": {"label": "la camionnette", "max_speed": 17.0, "max_reverse": 4.0, "accel": 7.0, "brake": 17.0,
		"reverse_accel": 5.0, "turn_rate": 1.9, "length": 5.2, "width": 2.0},
	"pickup": {"label": "le pick-up", "max_speed": 21.0, "max_reverse": 5.0, "accel": 8.5, "brake": 19.0,
		"reverse_accel": 6.0, "turn_rate": 2.0, "length": 5.0, "width": 1.95},
	# Le cabriolet des beaux quartiers : rapide, nerveux, le garagiste le paie plus cher.
	"cabriolet": {"label": "le cabriolet", "max_speed": 28.0, "max_reverse": 5.5, "accel": 12.5, "brake": 22.0,
		"reverse_accel": 6.5, "turn_rate": 2.4, "length": 4.4, "width": 1.85},
	# Le chariot élévateur du port (étape 21) : lent, braque très court ; bouton d'action = fourches.
	"chariot": {"label": "le chariot élévateur", "max_speed": 5.6, "max_reverse": 4.2, "accel": 5.0, "brake": 13.0,
		"reverse_accel": 5.0, "turn_rate": 2.5, "length": 2.6, "width": 1.1},
	# Le tracteur (étape 23) : lent, passe partout ; bouton d'action = fourche ou charrue pendant un travail.
	"tracteur": {"label": "le tracteur", "max_speed": 9.5, "max_reverse": 4.0, "accel": 4.0, "brake": 13.0,
		"reverse_accel": 4.0, "turn_rate": 2.0, "length": 3.6, "width": 1.9, "color": "#c23b2c", "offroad": true},
	# Petits bateaux (étape 22, scripts/entities/boat.gd). keel : à quelle vitesse la coque suit l'étrave.
	"vedette": {"label": "la vedette", "max_speed": 19.0, "max_reverse": 4.0, "accel": 6.5, "brake": 7.0,
		"reverse_accel": 3.0, "turn_rate": 1.25, "length": 7.5, "width": 2.5, "boat": true, "keel": 1.5},
	"douane": {"label": "la vedette des douanes", "max_speed": 18.0, "max_reverse": 4.0, "accel": 6.0, "brake": 7.0,
		"reverse_accel": 3.0, "turn_rate": 1.15, "length": 10.0, "width": 3.2, "boat": true, "keel": 1.6},
	"chalutier": {"label": "le chalutier", "max_speed": 9.0, "max_reverse": 2.5, "accel": 2.4, "brake": 3.0,
		"reverse_accel": 1.6, "turn_rate": 0.62, "length": 15.0, "width": 4.8, "boat": true, "keel": 1.1},
	"remorqueur": {"label": "le remorqueur", "max_speed": 9.5, "max_reverse": 4.0, "accel": 3.2, "brake": 4.5,
		"reverse_accel": 2.6, "turn_rate": 0.85, "length": 17.0, "width": 6.2, "boat": true, "keel": 1.4},
	# Voitures de caractère (étape 20) : chacune a l'allure et la conduite de son époque.
	"cigale": {"label": "la Cigale", "max_speed": 15.0, "max_reverse": 4.0, "accel": 5.5, "brake": 16.0,
		"reverse_accel": 4.5, "turn_rate": 2.2, "length": 4.2, "width": 1.75},
	"garrigue": {"label": "la Garrigue", "max_speed": 17.0, "max_reverse": 4.5, "accel": 6.8, "brake": 17.0,
		"reverse_accel": 5.0, "turn_rate": 2.3, "length": 4.1, "width": 1.75},
	"puce": {"label": "la Puce", "max_speed": 19.5, "max_reverse": 5.0, "accel": 9.0, "brake": 20.0,
		"reverse_accel": 6.0, "turn_rate": 2.6, "length": 3.8, "width": 1.82},
	"comtesse": {"label": "la Comtesse", "max_speed": 25.0, "max_reverse": 5.0, "accel": 9.5, "brake": 23.0,
		"reverse_accel": 6.0, "turn_rate": 2.0, "length": 5.0, "width": 1.92},
	# Voitures récentes (étape 21) : électriques (départ vif, sans bruit), SUV, 4×4, coupé sportif.
	"foudre": {"label": "la Foudre", "max_speed": 27.0, "max_reverse": 5.5, "accel": 13.5, "brake": 23.0,
		"reverse_accel": 7.0, "turn_rate": 2.2, "length": 4.75, "width": 1.9, "electric": true},
	"eclair": {"label": "l'Éclair", "max_speed": 25.0, "max_reverse": 5.5, "accel": 12.5, "brake": 22.0,
		"reverse_accel": 7.0, "turn_rate": 2.1, "length": 4.75, "width": 1.96, "electric": true},
	"mesange": {"label": "la Mésange", "max_speed": 21.0, "max_reverse": 5.0, "accel": 11.0, "brake": 21.0,
		"reverse_accel": 6.5, "turn_rate": 2.5, "length": 4.05, "width": 1.84, "electric": true},
	"tramontane": {"label": "la Tramontane", "max_speed": 23.0, "max_reverse": 5.0, "accel": 9.5, "brake": 21.0,
		"reverse_accel": 6.0, "turn_rate": 2.1, "length": 4.65, "width": 1.95},
	"maquis": {"label": "le Maquis", "max_speed": 21.0, "max_reverse": 5.0, "accel": 9.0, "brake": 19.0,
		"reverse_accel": 6.0, "turn_rate": 2.0, "length": 4.65, "width": 2.0},
	"fleche": {"label": "la Flèche", "max_speed": 32.0, "max_reverse": 6.0, "accel": 15.0, "brake": 25.0,
		"reverse_accel": 7.0, "turn_rate": 2.5, "length": 4.5, "width": 1.94},
	# Voitures d'aujourd'hui (étape 43, tools/blender/moderns.py) : cotes et traits de vraies voitures, marques inventées.
	"koa": {"label": "la Koa", "max_speed": 22.5, "max_reverse": 5.0, "accel": 9.8, "brake": 21.0,
		"reverse_accel": 6.0, "turn_rate": 2.2, "length": 4.32, "width": 1.86},
	"k3": {"label": "la K3", "max_speed": 26.0, "max_reverse": 5.5, "accel": 12.0, "brake": 23.0,
		"reverse_accel": 6.5, "turn_rate": 2.3, "length": 4.48, "width": 1.88},
	"thalie": {"label": "la Thalie", "max_speed": 21.5, "max_reverse": 5.0, "accel": 9.6, "brake": 21.0,
		"reverse_accel": 6.0, "turn_rate": 2.4, "length": 4.2, "width": 1.86},
	"b802": {"label": "la 802", "max_speed": 22.5, "max_reverse": 5.0, "accel": 10.2, "brake": 21.5,
		"reverse_accel": 6.0, "turn_rate": 2.5, "length": 4.2, "width": 1.84},
	"baroud": {"label": "le Baroud", "max_speed": 20.5, "max_reverse": 5.0, "accel": 8.8, "brake": 19.5,
		"reverse_accel": 6.0, "turn_rate": 2.1, "length": 4.45, "width": 1.87},
	"valsette": {"label": "la Valsette", "max_speed": 18.0, "max_reverse": 5.0, "accel": 8.0, "brake": 19.0,
		"reverse_accel": 5.5, "turn_rate": 2.5, "length": 3.8, "width": 1.78},
	"granit": {"label": "le Granit", "max_speed": 25.0, "max_reverse": 5.0, "accel": 11.5, "brake": 21.0,
		"reverse_accel": 6.5, "turn_rate": 1.9, "length": 4.9, "width": 2.06},
	"burrasca": {"label": "la Burrasca", "max_speed": 34.0, "max_reverse": 6.0, "accel": 17.0, "brake": 26.0,
		"reverse_accel": 7.0, "turn_rate": 2.5, "length": 4.62, "width": 2.02},
	# Sans permis : 45 km/h, pas un de plus.
	"copine": {"label": "la Copine", "max_speed": 12.5, "max_reverse": 4.0, "accel": 6.5, "brake": 17.0,
		"reverse_accel": 4.5, "turn_rate": 2.9, "length": 2.85, "width": 1.64, "electric": true},
	"bus": {"label": "le bus", "max_speed": 16.0, "max_reverse": 3.5, "accel": 5.0, "brake": 14.0,
		"reverse_accel": 3.5, "turn_rate": 1.35, "length": 9.2, "width": 2.4, "color": "#2f8f8c"},
	# Véhicules de service (étape 41). « rescue » : les voitures s'écartent devant leur sirène.
	"pompiers": {"label": "le fourgon des pompiers", "max_speed": 19.0, "max_reverse": 4.0, "accel": 6.5, "brake": 15.0,
		"reverse_accel": 4.5, "turn_rate": 1.6, "length": 7.0, "width": 2.4, "color": "#c0392e", "rescue": true},
	"ambulance": {"label": "l'ambulance", "max_speed": 22.0, "max_reverse": 5.0, "accel": 9.0, "brake": 18.0,
		"reverse_accel": 5.5, "turn_rate": 1.95, "length": 5.5, "width": 2.05, "color": "#f3efe4", "rescue": true},
	"depanneuse": {"label": "la dépanneuse", "max_speed": 18.0, "max_reverse": 5.0, "accel": 7.5, "brake": 17.0,
		"reverse_accel": 5.5, "turn_rate": 1.8, "length": 6.1, "width": 2.12, "color": "#4f8a7a"},
	"blinde": {"label": "le fourgon blindé", "max_speed": 17.0, "max_reverse": 4.0, "accel": 6.0, "brake": 15.0,
		"reverse_accel": 4.5, "turn_rate": 1.65, "length": 5.8, "width": 2.2, "color": "#d9d2bf"},
	"velo": {"label": "le vélo", "max_speed": 8.5, "max_reverse": 1.5, "accel": 5.0, "brake": 14.0,
		"reverse_accel": 2.0, "turn_rate": 3.2, "length": 1.8, "width": 0.6, "two_wheels": true},
	"trottinette": {"label": "la trottinette", "max_speed": 8.5, "max_reverse": 1.5, "accel": 6.0, "brake": 14.0,
		"reverse_accel": 2.0, "turn_rate": 3.4, "length": 1.25, "width": 0.5, "two_wheels": true},
	# Deux-roues à moteur (étape 41) : un scooter rétro, un roadster, un trail. « motor » : casque et vraie conduite.
	"libellule": {"label": "la Libellule", "max_speed": 18.5, "max_reverse": 1.6, "accel": 9.0, "brake": 17.0,
		"reverse_accel": 2.4, "turn_rate": 2.9, "length": 2.35, "width": 0.85, "two_wheels": true, "motor": true},
	"rascasse": {"label": "la Rascasse", "max_speed": 33.0, "max_reverse": 1.6, "accel": 17.0, "brake": 22.0,
		"reverse_accel": 2.4, "turn_rate": 2.6, "length": 2.51, "width": 1.0, "two_wheels": true, "motor": true},
	"chevrette": {"label": "la Chevrette", "max_speed": 26.0, "max_reverse": 1.6, "accel": 14.0, "brake": 19.0,
		"reverse_accel": 2.4, "turn_rate": 2.8, "length": 2.59, "width": 1.075, "two_wheels": true, "motor": true, "offroad": true},
	# Le jet-ski : un petit bateau vif, qui saute les vagues.
	"dorade": {"label": "le jet-ski", "max_speed": 26.0, "max_reverse": 3.0, "accel": 14.0, "brake": 9.0,
		"reverse_accel": 3.5, "turn_rate": 2.3, "length": 3.44, "width": 1.35, "boat": true, "keel": 2.6, "jet": true, "slick": 0.5},
}
## Les deux-roues à moteur.
const BIKES := ["libellule", "rascasse", "chevrette"]

## Mélange de la circulation (poids), si le quartier n'en donne pas.
const TRAFFIC_MIX := {"thalie": 4, "b802": 4, "koa": 3, "baroud": 3, "k3": 2, "valsette": 2, "copine": 1, "granit": 1, "libellule": 3, "rascasse": 1, "chevrette": 1, "mesange": 3, "foudre": 2, "eclair": 2, "tramontane": 3, "maquis": 1, "citadine": 2, "puce": 2, "cigale": 1, "garrigue": 1, "berline": 1, "comtesse": 1, "taxi": 1, "camionnette": 1, "pickup": 1}

## Libre-service : prix d'une location (€) et couleur de la flotte.
const RENTAL := {
	"velo": {"price": 1, "color": "#4f8a7a", "brand": "Vélo'Mirabelle"},
	"trottinette": {"price": 2, "color": "#c4566a", "brand": "Zou !"},
}
## Une station se remplit de nouveau quand le joueur est à plus de cette distance (m).
const REFILL_AWAY := 45.0


static func spec(style: String) -> Dictionary:
	return STYLES.get(style, STYLES.citadine)


## Tire un modèle selon des poids {style: poids}.
static func pick(mix: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in mix:
		total += float(mix[k])
	var r := rng.randf() * total
	for k in mix:
		r -= float(mix[k])
		if r <= 0.0:
			return k
	return mix.keys()[0]
