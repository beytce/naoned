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
	"velo": {"label": "le vélo", "max_speed": 8.5, "max_reverse": 1.5, "accel": 5.0, "brake": 14.0,
		"reverse_accel": 2.0, "turn_rate": 3.2, "length": 1.8, "width": 0.6, "two_wheels": true},
	"trottinette": {"label": "la trottinette", "max_speed": 8.5, "max_reverse": 1.5, "accel": 6.0, "brake": 14.0,
		"reverse_accel": 2.0, "turn_rate": 3.4, "length": 1.25, "width": 0.5, "two_wheels": true},
}

## Mélange de la circulation (poids), si le quartier n'en donne pas.
const TRAFFIC_MIX := {"citadine": 4, "berline": 3, "taxi": 1, "camionnette": 1, "pickup": 1}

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
