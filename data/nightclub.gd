extends RefCounted
## LE POULPE, BOÎTE DE NUIT DES DOCKS (étape 41, lot E) : horaires, entrée, musique, danse et phrases. La salle est dans
## data/grand.gd (« poulpe »), sa vie dans scripts/game/places/nightclub.gd, les règles de la danse (sans affichage) dans
## scripts/entities/beat_game.gd. Tenue par les Chapeaux-Melon : la pieuvre du toit porte leur chapeau.

const HOURS := [22.0, 5.0]
## L'entrée (€), une fois par nuit ; offerte à qui est bien vu des Chapeaux-Melon.
const ENTRY := 15

## La musique (tools/audio/make_place_sounds.py) : battements par minute, longueur en temps (elle tourne en boucle).
const BPM := 122.0
const BEATS := 64

## La danse : pas à faire au stick, au bon moment. Justesse en secondes : parfait, bien.
const PERFECT := 0.085
const GOOD := 0.19
## Ce que rapporte un tour de piste selon sa part de pas réussis, une fois par nuit : [part, prix, ce qu'on en dit].
const PRIZES := [[0.86, 250, "Roi de la piste !"], [0.62, 80, "La salle t'adopte."], [0.0, 0, "Tu as deux pieds gauches."]]
const MOVES := {"left": "Glisse", "right": "Glisse", "up": "Les bras !", "down": "Au sol !", "spin": "Tourne !"}

const BOUNCER := {"skin": "#8a5a3c", "shirt": "#26232c", "coat": "#26232c", "pants": "#26232c", "hair": "#241c18", "hair_style": "bald", "outfit": "suit", "beard": "full",
	"brows": "set", "footwear": "dress", "shoes": "#1c1a20", "scale": 1.12, "tie": "#ff5fa8"}
const BOUNCER_NAME := "Dédé la Porte"
const DJ := {"skin": "#d9a47c", "shirt": "#4fe0e6", "coat": "#4fe0e6", "pants": "#3a2550", "hair": "#ff5fa8", "hair_style": "bob", "outfit": "tank", "lips": "#c94f6a",
	"glasses": "round", "footwear": "sneakers", "shoes": "#fff4dc"}
const DJ_NAME := "DJ Méduse"

const SAY := {
	"closed": "Le Poulpe dort. Il ouvre à 22 h.",
	"weapon": "Range ça, et on en reparle.",
	"mask": "Pas de cagoule. Ici, on montre sa tête.",
	"wanted": "T'as du bleu aux fesses. Reviens quand t'es propre.",
	"poor": "Quinze euros. Reviens avec.",
	"in": ["Bonne soirée.", "Vas-y, elle est chaude ce soir.", "Pas d'embrouille à l'intérieur."],
	"friend": "Les amis de Gaston ne paient pas.",
	"door": ["Quinze euros, pas d'arme, pas de cagoule.", "La pieuvre ? Elle s'appelle Josiane.", "J'ai refusé le maire, une fois. Mauvaises chaussures."],
	"queue": ["On va jamais rentrer.", "T'as vu ses chaussures ?", "Il paraît que DJ Méduse passe ce soir.", "J'ai mis deux heures à me coiffer."],
	"barman": ["Un jus de mirabelle, bien frappé.", "J'entends rien, fais un signe !", "Les verres brillent, c'est normal."],
	"chat": ["QUOI ?", "J'ADORE CE MORCEAU !", "Mes oreilles sifflent déjà.", "On voit bien Josiane d'ici.", "Demain je travaille à six heures…", "La piste change de couleur, non ?"],
	"dj": ["Le Poulpe, faites du bruit !", "Plus fort !", "On lâche rien, les docks !"],
	"ring": ["Allez !", "Ouais !", "Regarde-le !", "Encore !", "Il sait danser, lui !"],
	"win": "Mesdames, messieurs : la piste est à lui !",
	"fine": "Pas mal du tout, le nouveau !",
	"bad": "On applaudit quand même, il a osé.",
	"panic": ["Au secours !", "Il est armé !", "Coupez la musique !", "Tout le monde dehors !"],
	"halt": ["Toi, dehors !", "T'as choisi le mauvais soir !"],
	"coats": ["Le numéro 88. Perdez-le pas.", "Encore un manteau noir. Ils sont tous noirs."],
}
