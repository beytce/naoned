extends RefCounted
## La radio de bord (étape 41, lot C) : cinq stations de Port-Mirabelle (musiques : tools/audio/make_radio.py), les phrases des
## animateurs et les flashs qui racontent ce que le joueur vient de faire.

const STATIONS := [
	{"id": "mirabelle", "name": "Radio Mirabelle", "freq": "92.4", "show": "Le Swing du Carillon", "color": "#e08a4a"},
	{"id": "biscuit", "name": "Fréquence Biscuit", "freq": "97.1", "show": "Le Four à Rythmes", "color": "#8f6fd0"},
	{"id": "marine", "name": "Onde Marine", "freq": "101.3", "show": "Les Pieds dans l'Eau", "color": "#3fa6a0"},
	{"id": "reglisse", "name": "Val-Réglisse FM", "freq": "104.8", "show": "Le Bal de Calisson", "color": "#7f9a4a"},
	{"id": "nocturne", "name": "Nocturne 88", "freq": "88.0", "show": "La Dernière Avenue", "color": "#c85a86"},
]
## Station déjà réglée dans la voiture qu'on prend, selon son genre (sinon tirée au sort par voiture).
const TUNED := {"tracteur": "reglisse", "pickup": "reglisse", "garrigue": "reglisse", "cigale": "mirabelle", "comtesse": "mirabelle", "fleche": "nocturne", "foudre": "nocturne", "eclair": "nocturne", "taxi": "mirabelle", "cabriolet": "marine", "puce": "biscuit", "copine": "biscuit", "valsette": "marine", "k3": "nocturne", "burrasca": "nocturne", "baroud": "reglisse"}
## Pas de musique à bord de ceux-là.
const NONE := ["police", "velo", "trottinette", "tracteur_ferme", "chariot", "bus"]

## Entre deux interventions de l'animateur (s), et combien de temps son texte reste affiché.
const EVERY := [55.0, 95.0]
const FLASH := 5.2
## Un flash sur le joueur passe plus vite.
const HOT := [9.0, 16.0]

const NEWS := {
	"gunfire": ["Des coups de feu entendus en pleine rue. Restez chez vous, et montez le son.", "Pétards ou pistolet ? La police penche pour le pistolet."],
	"explosion": ["Une voiture a explosé en ville. Les pompiers disent que c'est « spectaculaire ».", "Grosse explosion tout à l'heure. Non, ce n'était pas la basse."],
	"murder": ["Un drame en ville. La police cherche quelqu'un de pressé.", "Triste nouvelle : une personne a perdu la vie en pleine rue."],
	"murder_police": ["Un agent est tombé. Toute la police de Port-Mirabelle est dehors.", "Journée noire pour la police municipale. Les barrages sortent."],
	"robbery": ["Un commerce braqué. La caisse est vide, le marchand est debout.", "On a encore vidé une caisse. Pensez à payer par carte."],
	"casino": ["Le casino du Grand Hôtel braqué ! Pour une fois, la maison perd.", "On a vidé la caisse du casino. Les machines à sous, elles, n'ont rien rendu."],
	"robbery_big": ["Une bijouterie braquée ! Les perles courent toujours."],
	"bank_heist": ["Braquage au Crédit Mirabellois. Le directeur « cherche ses mots ».", "La banque a été dévalisée. Pour vos crédits, repassez demain."],
	"jewelry_heist": ["Casse dans une bijouterie. Du travail soigné, dit la police, un peu admirative."],
	"steal_police": ["Une voiture de police volée. Oui, volée. Non, on n'invente rien."],
	"street_race": ["Des fous du volant sur nos avenues. Traversez vite."],
	"street_race_big": ["Course de rue géante : la police compte les pare-chocs."],
	"video": ["La vidéo du jour fait le tour de la ville. Le visage est très net.", "Trente mille vues en une heure. La vedette, elle, préférerait l'anonymat."],
	"carjack": ["Encore une voiture volée. Conducteurs, fermez vos portières."],
}
const CHAT := {
	"mirabelle": ["Il est l'heure de ne rien faire, et c'est notre spécialité.", "On salue Monsieur Nougat, qui rouvre malgré tout.", "Mirabelle Nouvelle, qu'on nous dit. Et l'ancienne, elle vous a fait quoi ?", "Le marché du Carillon ferme à dix-neuf heures. Les melons, eux, n'attendent pas."],
	"biscuit": ["Fréquence Biscuit, ça sort du four toute la nuit.", "Si tu habites la barre du fond, baisse. Non, je rigole, monte.", "Big up aux gars du skate. Et à ta mère, qui écoute aussi.", "La Zone n'est pas à vendre. Le micro non plus."],
	"marine": ["Mer calme, moral bon. Restez comme ça.", "Quelqu'un a encore perdu ses clés dans le bassin du Vieux-Port.", "La Sardine Dorée n'a plus de sardines. Ils vendent la dorure.", "Doucement sur la corniche : la vue ne va pas partir."],
	"reglisse": ["Au village, Berlingot a reçu les premières tomates.", "Un mouton est sur la route du moulin. Il a priorité.", "La foire de Calisson cherche des bras. Et une brouette.", "Honoré fait dire que ses bottes de foin ne se conduisent pas toutes seules."],
	"nocturne": ["Vous roulez. Nous aussi, d'une certaine façon.", "Quelque part, une fenêtre est encore allumée. C'est la nôtre.", "La nuit est longue et l'essence est chère.", "Prochaine sortie : nulle part. Restez avec nous."],
}
