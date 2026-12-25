extends RefCounted
## LA RÉCEPTION DE LA BASTIDE (étape 41, lot D) : tout ce qui se règle dans le grand coup de Séraphin. La salle est dans
## data/grand.gd (« bastide ») ; ce qui s'y passe, dans scripts/game/strangers/gala.gd et seraphin.gd.

## Le service : coupes sur un plateau, invités qui lèvent la main en même temps, invités à servir (répétition, puis le soir du coup).
const GLASSES := 6
const THIRSTY := 3
const SERVE := [7, 3]
## Pourboire (€, argent propre) une fois sur trois.
const TIP := [6, 18]

## Regard des vigiles (m), et ce qu'il faut (s) pour qu'ils réagissent de loin, puis de tout près.
const SIGHT := 9.0
const NOTICE := [1.5, 0.45]
## Une serrure qu'on force s'entend à… m : au bout de… s, le vigile se retourne pour voir.
const HEAR := 5.0
const HEAR_TIME := 0.35
## Pris une première fois dans le couloir : il a tant de secondes pour retourner servir.
const SHOO := 6.0
## Le maître de maison : temps de dos (s), signe avant de se retourner, et ce qu'il faut pour décrocher le trousseau.
const BACK := [4.5, 7.5]
const TELL := 0.8
const PILFER := 1.7
## Lire le carnet, prendre un paquet de billets, soulever le globe (s).
const READ := 2.4
const FILL := 2.2
const LIFT := 1.4
const CASH := [5200, 7400]

const CRIME := "estate"
## Les vigiles, l'alarme donnée ; et la police, tant de secondes plus tard.
const POLICE_IN := 9.0

const UNIFORM := {"shirt": "#f2ede2", "coat": "#5f2438", "pants": "#22212b", "outfit": "vest", "footwear": "dress", "shoes": "#1c1a20", "tie": "#22212b"}
const CHEF := {"skin": "#d9a27a", "shirt": "#f2ede2", "pants": "#4a4c56", "hair": "#3a2a22", "hair_style": "bald", "head": "e", "eyes": "sethalf", "brows": "setbushy", "mouth": "set",
	"beard": "moustache", "body": "b", "outfit": "tee", "apron": "#f2ede2", "footwear": "sneaker", "shoes": "#2c2a30", "scale": 1.05, "role": "clerk"}
const HOST := {"skin": "#e2b48e", "shirt": "#f6f1e6", "coat": "#ece4d2", "pants": "#ece4d2", "hair": "#cfcac0", "hair_style": "slick", "head": "e", "eyes": "sethalf", "brows": "setbushy",
	"mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "suit", "tie": "#7a2f4a", "footwear": "dress", "shoes": "#6a4a34", "scale": 1.06, "role": "elder"}
const HOST_NAME := "Monsieur de Saint-Praliné"

const SAY := {
	"thirst": ["Garçon !", "Par ici, s'il vous plaît !", "J'ai soif !", "Une coupe, vite."],
	"thanks": ["Merci, jeune homme.", "Ah, enfin.", "Quel service !", "Fraîche. Parfait.", "Vous me sauvez."],
	"chat": ["Le Vieux-Carillon ? Charmant. À raser, mais charmant.", "Des tours en verre, avec vue sur la mer !", "Mon architecte pleure, mais il signe.", "On m'a promis le dernier étage.", "Les habitants ? On leur trouvera bien quelque chose.",
		"J'ai mis trois millions. Le maire a mis son sourire.", "Vous avez goûté les truffes ?", "Cette prune en or, quelle horreur. Je la veux.", "Mirabelle Nouvelle, c'est l'avenir. Le mien, surtout.", "Il paraît qu'elle pèse onze kilos."],
	"host": ["Mes amis, buvez ! C'est le Vieux-Carillon qui régale !", "La Mirabelle d'or ? À la cave, avec le bon vin.", "Je garde toujours mes clés sur moi. Toujours.", "Dans deux ans, on ne reconnaîtra plus la ville.", "Séraphin ? Renvoyé. Il avait des scrupules."],
	"tell": ["Hm ?", "Oui ?", "Qui est là ?"],
	"felt": "Dites donc ! Vos mains, jeune homme !",
	"chef": ["Le nouveau ! Un plateau, et que ça saute !", "Souris, tiens-toi droit, ne cours pas.", "Ma sauce ! Qui a touché à ma sauce ?", "Table deux, ils meurent de soif !", "Le dessert de Madame part à minuit. Sous cloche. Personne n'y touche."],
	"run": ["Ne cours pas avec ça !", "Doucement, le nouveau !"],
	"spill": ["Oh !", "Mes chaussures !", "Bravo…"],
	"shoo": ["Hé, le serveur ! Le salon, c'est par là.", "Ici, c'est privé. Retourne à ton plateau."],
	"last": "Encore un pas dans ce couloir et je te sors.",
	"hear": ["Hein ? C'est quoi, ce bruit ?", "Qui est là ?"],
	"red": ["Hé ! Écarte-toi de cette porte !", "Il force la serrure ! Alerte !"],
	"staff": ["Mais… qu'est-ce que vous faites ?! Gardes !", "Il crochète la cave ! À l'aide !"],
	"halt": ["Halte ! Qu'est-ce que tu fais là ?", "Au voleur ! Fermez les portes !"],
	"cloche": "Une minute. Qu'est-ce qu'il y a, sous cette cloche ?",
	"panic": ["Au voleur !", "Appelez la police !", "Mon manteau !", "Pas la prune !", "Au secours !"],
	"porter": ["Bonsoir. Le personnel passe par les cuisines."],
}
## Le vigile demande ce qu'il y a sous la cloche : [réponse, il laisse passer].
const EXCUSES := [["Le dessert de Madame.", true], ["Rien du tout.", false], ["Une surprise pour le patron.", false]]

## Les deux endroits d'où l'on voit bien la bastide (m), et ce qu'on y apprend.
const LOOKOUTS := [
	[-212.0, -846.0, "Deux vigiles dans la maison, un portier devant. La porte du personnel est sur l'aile, à droite."],
	[-137.0, -852.0, "Derrière l'aile, un coin d'ombre : une voiture y attendrait sans qu'on la remarque."],
]
const LAUNDRY_PRICE := 60
## Une voiture à moins de tant de mètres de la porte de service.
const GETAWAY := 26.0
