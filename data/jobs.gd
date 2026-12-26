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
	"marius": {
		"name": "Marius",
		"kinds": ["pallets", "containers"],
		## Le contremaître du port : du travail honnête, aux heures du port (data/zones/port.gd).
		"hours": [6, 21],
		"breaks": [[9.5, 10.25], [12.0, 13.5], [16.25, 17.0]],
		"closed": "Le port est fermé. On embauche à six heures.",
		"pause": "C'est la pause. Reviens quand la sirène aura sonné.",
		"busy": "Alors, ça avance ? Les bateaux n'attendent pas !",
		"rest": "Tu as bien travaillé. Souffle un peu et repasse me voir.",
	},
	"achille": {
		"name": "Achille",
		"kinds": ["smuggle_van", "smuggle_boat"],
		## La contrebande des Chapeaux-Melon, seulement la nuit.
		"hours": [21, 4],
		"closed": "",
		"busy": "Tu fais quoi encore ici ? La marchandise n'attend pas.",
		"rest": "Trop de monde ce soir. Repasse dans un moment.",
	},
	"honore": {
		"name": "Honoré",
		"kinds": ["plough", "bales", "market"],
		## Le fermier du Mas des Tournesols : du travail honnête, en plein air (données : data/farm.gd).
		"hours": [6, 19],
		"closed": "La journée est finie. Reviens avec le coq, à six heures.",
		"busy": "Alors, ce travail ? Les tournesols n'attendent pas.",
		"rest": "Tu as bien mérité un verre d'eau fraîche. Repasse tout à l'heure.",
	},
	"toinette": {
		"name": "Toinette",
		"kinds": ["tow"],
		## Le téléphone du dépannage, devant la Carrosserie Arc-en-Ciel : du travail honnête (étape 41).
		"hours": [7, 22],
		"closed": "La nuit, les pannes attendront. Repasse à sept heures.",
		"busy": "La dépanneuse est là, les clés dessus. Tu attends quoi, la révérence ?",
		"rest": "Le téléphone ne sonne pas. Repasse dans un moment.",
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

## Dépannage (étape 41) : la dépanneuse de Toinette, une voiture en panne ou mal garée à ramener devant la Carrosserie.
const TOW := {
	"offer": {
		"stuck": "Une panne : %s. Prends ma dépanneuse et ramène-la ici, sans une bosse. %d €.",
		"blocked": "Mal garée : %s. Enlève-la avant que le quartier s'énerve. %d €. Et méfie-toi du propriétaire.",
	},
	"pay": {"stuck": 90, "blocked": 75}, "bonus": 40, "bribe": 120, "time": 480.0,
	## À quelle distance on va la chercher (m), et jusqu'où il faut la ramener (de l'atelier).
	"near": 130.0, "far": 420.0, "reach": 15.0,
	"styles": {"stuck": ["berline", "citadine", "garrigue", "puce", "cigale", "valsette", "thalie"], "blocked": ["k3", "granit", "koa", "tramontane", "eclair", "berline", "mesange", "maquis"]},
	"colors": ["#c9c4b4", "#7c8a96", "#8a4a3c", "#4e6a58", "#2f4060", "#e8e6e1"],
	"say": {
		"call": ["Par ici ! Ça fume, et ce n'est pas la cuisine !", "Enfin ! J'allais la pousser moi-même.", "Doucement avec elle, c'est la voiture de ma mère."],
		"board": ["Je monte avec vous !", "Attendez-moi, je viens !"],
		"walks": ["Partez devant, je rentre à pied !", "Allez-y sans moi, je prendrai le bus !"],
		"road": ["J'avais fait la vidange. Enfin, l'année dernière.", "Vous conduisez toujours comme ça ?", "Le voyant était rouge, mais j'aime bien le rouge.", "Et si elle ne redémarre jamais ? Non, ne répondez pas."],
		"shock": ["Aïe ! Ma voiture !", "Eh ! Elle n'avait rien, cette aile !", "Je paie le dépannage, pas la casse !"],
		"thanks": ["Pas une égratignure ! Merci, vraiment.", "Bon. Elle avait plus de tôle au départ."],
		"owner": ["Hé ! C'est ma voiture !", "Arrêtez ! J'en avais pour deux minutes !", "%d € et vous la reposez. On ne s'est jamais vus.", "Je me plaindrai ! À quelqu'un !"],
		"deal": "Marché conclu. Reposez-la doucement.",
	},
	"thanks": {
		"clean": ["Pas une bosse. Tu as des mains en or, toi.", "Propre et vite. Je te garde les bonnes adresses."],
		"bumped": ["Tu as pris tous les trottoirs ou quoi ? Pas de prime.", "Elle est arrivée, c'est déjà ça. La prime, on oublie."],
	},
	"lost": {
		"wreck": "La voiture est fichue. Toinette ne dira rien, mais elle le pensera fort.",
		"taken": "Tu étais censé la remorquer, pas la voler.",
		"gege": "Tu l'as vendue à Gégé ? Toinette la cherche encore.",
		"client": "Le client a pris peur : plus de dépannage.",
		"dropped": "La voiture est restée en route : pas de paie.",
		"sold": "La voiture reste au quartier. Toinette n'en saura rien.",
		"cheat": "Tu as pris son billet et gardé la voiture. Il a appelé Toinette.",
	},
}

## Palettes (étape 21) : prendre un chariot élévateur et porter les palettes du hangar jusqu'aux carrés verts,
## sous la grue. Payé à la palette, tout de suite ; prime si tout est fait à temps.
const PALLETS := {
	"offer": "Prends un chariot. Huit palettes à poser sur les carrés verts, sous la grue. %d € la palette, et %d € de prime si tu finis.",
	"count": 8, "pay": 15, "bonus": 40, "time": 360.0,
	## Une palette cassée est retenue sur la paie ; à la troisième, c'est fini.
	"broken_cost": 10, "broken_max": 3,
	## Au-delà de cette distance du contremaître, on a quitté le travail.
	"leave": 150.0,
	"thanks": ["Beau travail, petit. Tu reviens quand tu veux.", "Tout est à bord. Voilà ta prime.", "Tu conduis mieux que mon beau-frère."],
	"no_ship": "Pas de bateau à quai pour l'instant. Reviens quand il y en aura un.",
	"fired": "Trois palettes en miettes ! Rends-moi ce chariot et va-t'en.",
}

## Conteneurs (étape 22) : monter dans la cabine du portique et descendre les conteneurs du cargo sur le camion.
const CONTAINERS := {
	"offer": "Tu sais tenir une grue ? Grimpe dans le portique de gauche. Cinq conteneurs du cargo à poser sur le camion. %d € pièce, %d € de prime.",
	"count": 5, "pay": 35, "bonus": 70, "time": 420.0,
	## Un conteneur lâché de trop haut, ou à l'eau.
	"broken_cost": 40, "broken_max": 2, "leave": 170.0,
	"thanks": ["Du velours. Tu as raté ta vocation, petit.", "Cinq sur cinq. Voilà ta prime.", "Même mon meilleur grutier ne fait pas mieux."],
	"fired": "Deux conteneurs perdus ! Descends de ma grue, et vite.",
}
