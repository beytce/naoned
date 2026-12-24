extends RefCounted
## LE GRAND HÔTEL ET SON CASINO (étape 41, lot E) : tarifs, mises, chances et phrases. La salle est dans data/grand.gd
## (« grand_hotel »), la vie qui s'y passe dans scripts/game/places/palace.gd, les règles des jeux (sans affichage) dans
## scripts/entities/table_games.gd. Tout est inventé pour Port-Mirabelle.

## La chambre pour une nuit (€).
const ROOM := 120
## Mises possibles, par jeu (€).
const BETS := {"slot": [10, 50, 200], "roulette": [20, 100, 500], "cards": [20, 100, 500]}
## Au-delà de ce gain net dans la journée, la maison ne prend plus tes mises (€).
const HOUSE_LIMIT := 8000

## Les signes des rouleaux, dans l'ordre où ils sont peints (tools/blender/palace.py), et ce que paient trois pareils
## (fois la mise), avec leur chance (sur 1000 tours). La maison garde environ 7 %.
const SYMBOLS := ["plum", "bell", "fish", "sweet", "anchor", "seven"]
const SYMBOL_NAMES := {"plum": "Mirabelles", "bell": "Cloches", "fish": "Sardines", "sweet": "Bonbons", "anchor": "Ancres", "seven": "Sept"}
const SLOTS := {"plum": [50, 3], "seven": [25, 6], "anchor": [12, 12], "fish": [8, 18], "sweet": [5, 30], "bell": [3, 45]}
## Deux mirabelles : la mise est rendue (sur 1000).
const PAIR := 60

## Dix-neuf cases : 0 vert, impairs rouges, pairs noirs. [nom, multiplicateur, cases].
const ROULETTE := [
	["Rouge", 2, "odd"], ["Noir", 2, "even"], ["1 à 6", 3, [1, 6]], ["7 à 12", 3, [7, 12]], ["13 à 18", 3, [13, 18]], ["Zéro", 18, [0, 0]],
]

## Durées (s) : arrêt de chaque rouleau ; la bille ; une carte qui glisse.
const REELS := [0.85, 1.3, 1.75]
const BALL := 4.1
const DEAL := 0.24

const CROUPIER := {"outfit": "vest", "coat": "#5a2434", "shirt": "#f2ece0", "pants": "#26232c", "tie": "#26232c", "footwear": "dress", "shoes": "#1c1a20"}
const PORTER := {"skin": "#d9a47c", "shirt": "#b52f3c", "coat": "#b52f3c", "pants": "#2a2c38", "hair": "#4a2f22", "hair_style": "crop", "outfit": "vest", "tie": "#e0b04a", "shoes": "#1c1a20", "scale": 0.96}
const CONCIERGE := {"skin": "#efc9a6", "shirt": "#f2ece0", "coat": "#2f5a64", "pants": "#26343a", "hair": "#cfc8bd", "hair_style": "side", "outfit": "suit", "tie": "#c9a13f",
	"beard": "moustache", "brows": "set", "footwear": "dress", "shoes": "#1c1a20", "scale": 1.02}
const CONCIERGE_NAME := "Monsieur Armand"

const SAY := {
	"hello": ["Bienvenue au Grand Hôtel des Guimauves.", "Bonsoir. Le casino est à votre droite, le bar à gauche.", "La mer est comprise dans le prix."],
	"key": "La douze, au bout du couloir. Vue sur la mer, si l'on se penche.",
	"poor": "Nous acceptons aussi les au revoir.",
	"paid": "La douze est à vous jusqu'à demain midi.",
	"wanted": "La direction préfère que vous régliez… vos affaires dehors.",
	"mask": "Le carnaval est en février.",
	"weapon": "Pas d'armes à la table, s'il vous plaît.",
	"croupier": ["Faites vos jeux.", "Les jeux sont faits.", "Rien ne va plus !", "Un peu de courage, monsieur."],
	"win": ["Belle main !", "La table vous aime bien.", "La chance est de sortie."],
	"lose": ["La maison vous remercie.", "Ça tournera.", "Dommage."],
	"limit": "La maison a assez perdu aujourd'hui. Revenez demain.",
	"chat": ["J'ai rêvé du sept toute la nuit.", "Encore un tour et j'arrête.", "Ma femme croit que je suis à la pêche.", "Le noir est sorti six fois !", "On dit que le maire a une ardoise ici.",
		"Cette machine me doit une fortune.", "Le bar est par là, et mon argent aussi."],
	"cheer": ["Ouiii !", "Trois sardines !", "Je le savais !"],
	"grump": ["Encore perdu…", "Elle est truquée.", "Bon. La dernière."],
	"panic": ["Au secours !", "Il est armé !", "Mes jetons !", "À l'abri !"],
	"halt": ["Pas un geste !", "Repose ça tout de suite !"],
	"barman": ["Un sirop de mirabelle ? Non ? Tant pis.", "On ferme quand la mer s'arrête."],
}
