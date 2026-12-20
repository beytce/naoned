## PETITS BOULOTS — qui en propose, lesquels, combien ils rapportent.
## Décision du porteur (A) : on les trouve en parlant aux personnages marqués d'un « ! ».
## Les positions (contacts, lieux de livraison, débiteurs) sont dans les données de la zone.

const CONTACTS := {
	"basile": {
		"name": "Basile",
		"kinds": ["delivery", "debt"],
		## Horaires (de, à) : Basile ne sort que le soir et la nuit.
		"hours": [17, 5],
		"closed": "",
		"busy": "Alors, c'est fait ? Je n'ai pas toute la journée.",
		"rest": "Rien pour toi maintenant. Repasse plus tard.",
	},
	"gaston": {
		"name": "Gaston",
		"kinds": ["delivery", "debt"],
		## Le bras droit des Chapeaux-Melon : il travaille de la fin de matinée au milieu de la nuit.
		"hours": [10, 2],
		"closed": "",
		"busy": "Les Chapeaux-Melon n'aiment pas attendre.",
		"rest": "Rien pour toi. Repasse plus tard, et sois discret.",
		## Mieux payé que Basile : c'est le gang.
		"pay_bonus": 1.4,
	},
	"gege": {
		"name": "Gégé",
		"kinds": ["order"],
		## Les commandes, c'est en journée (il achète les voitures à toute heure).
		"hours": [8, 20],
		"closed": "Les commandes, c'est en journée. Repasse demain.",
		"busy": "Ma commande, elle arrive ?",
		"rest": "L'atelier tourne déjà. Repasse plus tard.",
	},
}

## Attente (secondes de jeu) avant qu'un contact propose un nouveau boulot.
const CONTACT_WAIT := 45.0

## Livraison : porter un paquet quelque part avant la fin du temps.
const DELIVERY := {
	"offer": "Porte ce paquet %s. Tu as %d secondes, et tu ne l'ouvres pas.",
	"base": 50, "per_meter": 0.55,
	## Temps : de quoi y aller en courant, plus une marge.
	"time_base": 20.0, "time_per_meter": 0.25,
	"reach": 3.2,
}

## Dette : secouer quelqu'un qui doit de l'argent (un coup suffit ; le tuer fait tout rater).
const DEBT := {
	"offer": "%s me doit de l'argent. Va le secouer un peu, mais pas trop fort.",
	"names": ["Lulu", "Fredo", "Mimi", "Toto la Bricole", "Nanard"],
	"pay_min": 110, "pay_max": 190,
	## Ce qu'il dit si on lui parle avant de le secouer.
	"talk": ["Je n'ai rien sur moi, reviens demain !", "Qui t'envoie ? Connais pas.", "C'est pas le moment, là."],
	"paid": ["Arrête ! Tiens, prends tout !", "D'accord, d'accord ! Voilà l'argent !", "Dis-lui que c'est réglé !"],
}

## Commande du garage : une voiture d'une couleur précise, payée en plus du prix normal.
const ORDER := {
	"offer": "Un client veut une voiture %s. Amène-m'en une, je te donne %d € de plus.",
	"bonus": 150,
	## Couleurs de la circulation, avec leur nom.
	"colors": {
		"#e8e6e1": "blanche", "#a9acb0": "grise", "#2b2d31": "noire", "#2f4060": "bleu marine",
		"#9b2f2f": "rouge", "#3f5a48": "vert sapin", "#cbbd9f": "beige", "#6f8296": "bleu-gris",
	},
}
