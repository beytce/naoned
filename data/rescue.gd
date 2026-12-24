extends RefCounted
## LA RUE RÉAGIT (étape 41, lot C) — secours, badauds qui filment, caméras de rue. Tout ce qui se règle est ici.

## Ce qui arrive : véhicule, apparence des deux équipiers (conducteur, passager), noms, à combien de mètres du but il
## s'arrête, délai avant le départ (s) et vitesse (m/s).
const UNITS := {
	"fire": {"style": "pompiers", "label": "le fourgon des pompiers", "names": ["Pompier", "Pompière"], "short": 9.5, "call": 2.5, "cruise": 15.0, "siren": "fire"},
	"medic": {"style": "ambulance", "label": "l'ambulance", "names": ["Ambulancier", "Ambulancière"], "short": 5.5, "call": 3.0, "cruise": 15.5, "siren": "medic"},
	"tow": {"style": "depanneuse", "label": "la dépanneuse", "names": ["Dépanneur"], "short": 0.6, "call": 9.0, "cruise": 10.0, "siren": ""},
	# Le fourgon blindé et ses convoyeurs (lot D) : même conduite, autre métier (scripts/game/coups/convoy.gd).
	"convoy": {"style": "blinde", "label": "le fourgon blindé", "names": ["Convoyeur", "Convoyeuse"], "short": 1.0, "call": 0.0, "cruise": 9.0, "siren": ""},
}
const LOOKS := {
	"fire": [
		{"skin": "#d29a72", "coat": "#1d2a45", "shirt": "#1d2a45", "pants": "#1a2438", "hair_style": "helmet", "helmet": "#c9a63a", "outfit": "hivis", "footwear": "boot", "shoes": "#15161b", "legs": "pants",
			"head": "b", "eyes": "set", "brows": "setbushy", "mouth": "set", "beard": "moustache", "hair": "#3a2a20", "scale": 1.04, "role": "docker"},
		{"skin": "#b9835c", "coat": "#1d2a45", "shirt": "#1d2a45", "pants": "#1a2438", "hair_style": "helmet", "helmet": "#c9a63a", "outfit": "hivis", "footwear": "boot", "shoes": "#15161b", "legs": "pants",
			"head": "c", "eyes": "set", "brows": "set", "mouth": "set", "hair": "#241a18", "body": "f", "lips": "#a4584c", "scale": 1.0, "role": "docker"}],
	"medic": [
		{"skin": "#8e5c3c", "shirt": "#e9e3d4", "coat": "#2b4f7e", "pants": "#26364f", "hair": "#1d1716", "hair_style": "short", "outfit": "vest", "footwear": "sneaker", "shoes": "#e6e0d2",
			"head": "c", "eyes": "set", "brows": "set", "mouth": "set", "beard": "short", "scale": 1.0, "role": ""},
		{"skin": "#e0ab86", "shirt": "#e9e3d4", "coat": "#2b4f7e", "pants": "#26364f", "hair": "#8a4a2c", "hair_style": "bun", "outfit": "vest", "footwear": "sneaker", "shoes": "#e6e0d2",
			"head": "a", "eyes": "set", "brows": "setsoft", "mouth": "set", "body": "f", "lips": "#a4584c", "scale": 0.98, "role": ""}],
	"tow": [
		{"skin": "#cf9a73", "shirt": "#c9bca2", "coat": "#3f6e62", "pants": "#3f6e62", "hair": "#5a4030", "hair_style": "cap", "cap": "#c98a2e", "outfit": "overalls", "footwear": "boot", "shoes": "#2b2420",
			"head": "d", "eyes": "sethalf", "brows": "setbushy", "mouth": "set", "beard": "moustache", "body": "b", "scale": 1.03, "role": ""}],
	"convoy": [
		{"skin": "#c98f68", "shirt": "#8d8a76", "coat": "#34423a", "pants": "#262f2b", "hair": "#2a211d", "hair_style": "police", "cap": "#34423a", "outfit": "vest", "footwear": "boot", "shoes": "#17181a",
			"head": "d", "eyes": "set", "brows": "setbushy", "mouth": "setgrim", "beard": "short", "body": "b", "scale": 1.05, "role": "vigile"},
		{"skin": "#e2b08a", "shirt": "#8d8a76", "coat": "#34423a", "pants": "#262f2b", "hair": "#6a3f28", "hair_style": "police", "cap": "#34423a", "outfit": "vest", "footwear": "boot", "shoes": "#17181a",
			"head": "a", "eyes": "set", "brows": "set", "mouth": "set", "body": "f", "lips": "#a4584c", "scale": 1.0, "role": "vigile"}],
}
const SAY := {
	"fire_out": ["Tuyau !", "On déroule !", "Reculez, reculez !"], "fire_done": ["Feu éteint.", "C'est bon, on remballe.", "Un de moins."],
	"medic_out": ["Laissez-nous passer !", "Poussez-vous, s'il vous plaît !"], "medic_care": ["Il respire. On l'emmène.", "Restez avec moi.", "Pouls faible. Civière !"], "medic_done": ["On y va !", "Direction le Dispensaire !"],
	"tow_out": ["Ah, quand même.", "Encore une carcasse…", "Celle-là, elle a vécu."], "tow_done": ["Allez, à la casse.", "C'est accroché."],
	"convoy_out": ["La recette. Deux minutes.", "Je garde les portes.", "On fait vite."],
	"stolen": ["Hé ! Mon camion !", "Au voleur ! C'est un véhicule de secours !"], "gawk": ["Vous avez vu ça ?", "Oh là là…", "Ça va faire des vues.", "Reculez, ça brûle !", "Quelqu'un a appelé les secours ?"],
}
## Les secours ne viennent que si c'est près du joueur (m), et si une rue passe à moins de tant de mètres.
const NEAR := 85.0
const ROAD_REACH := 34.0
## Départ : au moins, au plus à cette distance du joueur (m), hors de sa vue.
const FROM := [58.0, 150.0]
## Attente la plus longue d'un corps ou d'un feu (s) : après, il s'efface tout seul, comme avant.
const PATIENCE := 75.0
## Feu d'une épave : il s'éteint seul en tant de secondes, sous la lance en tant de secondes.
const BLAZE := 80.0
const DOUSE := 4.6
const SPRAY_FROM := 5.4
const CARE := 4.2
## Une épave froide attend la dépanneuse au moins (s).
const WRECK_WAIT := 14.0

## Badauds : combien au plus, à quelle distance ils se mettent (m), combien de temps ils restent (s), part qui filme.
const GAWK := {"max": 5, "ring": [6.5, 9.5], "from": 26.0, "stay": [9.0, 20.0], "film": 0.6}
## Un passant filme un crime : chance, distance (m), secondes de film qu'il lui faut pour qu'on reconnaisse le joueur.
const FILM := {"chance": 0.5, "from": [8.0, 21.0], "need": 5.5, "every": 45.0}
const FILM_CRIMES := ["gunfire", "murder", "explosion", "assault_police", "murder_police", "robbery", "robbery_big", "bank_heist", "jewelry_heist"]

## Caméras de rue : portée (m), demi-ouverture (rad), balayage (rad, s), temps de réaction de l'opérateur (s), écart
## minimum entre deux (m), hauteur sur le mât (m).
const CAMS := {"range": 21.0, "half": 0.5, "sweep": 0.75, "period": 9.0, "react": 2.6, "apart": 85.0, "height": 4.6, "repair": 170.0}
