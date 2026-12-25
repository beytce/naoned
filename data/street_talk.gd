## CE QUE DISENT LES PASSANTS (étape 42, lot 2). Chaque liste porte ses conditions dans son nom ; StreetTalk choisit d'abord ce qui
## se passe maintenant (police, arme, pluie, nuit, réputation, quartier), sinon une phrase de tous les jours, sans répéter les
## dernières entendues. Dialogues : deux passants parlent à tour de rôle. Script : scripts/entities/street_talk.gd.

## Part des phrases qui parlent de ce qui se passe maintenant.
const NOW := 0.6

## Du plus pressant au plus tranquille : les premières listes passent avant les autres.
const URGENT := {
	"wanted": ["J'ai rien vu, moi.", "Reste pas là, ils arrivent.", "Me parle pas, ils nous regardent.", "Tu devrais filer par les ruelles."],
	"armed": ["Euh… tu peux ranger ça ?", "Joli… jouet. Bon, je dois y aller.", "Je veux pas d'ennuis, moi.", "On discute mieux les mains vides."],
	"masked": ["C'est déjà le carnaval ?", "Je t'entends mal, sous ton truc.", "Avec ça, tu passes pas inaperçu."],
	"soaked": ["Tu es tombé dans le port ?", "Va te sécher, tu fais une flaque.", "L'eau est bonne, au moins ?"],
}
const NOW_LINES := {
	"rain": ["Et mon linge qui est dehors…", "Fais attention, ça glisse, les pavés.", "Il pleut trois jours par an et j'ai pas de parapluie.", "Si ça continue, la rue du bas sera sous l'eau.", "Un temps à rester au café."],
	"storm": ["Rentre chez toi, ça va tomber.", "La foudre est tombée sur la grue, l'an dernier.", "Tu entends ça ? Le ciel se fâche."],
	"night": ["Tout le monde n'a pas de bonnes idées à cette heure-ci.", "Je rentre. Tu devrais faire pareil.", "La nuit, les vitrines sont fermées et les autres sont ouverts.", "Tu dors jamais, toi ?", "Par ici, passé minuit, on salue personne."],
	"morning": ["Le pain sort du four, si tu te dépêches.", "Déjà debout ? Moi, je me suis pas couché.", "Le matin, au moins, la ville est à nous.", "Pas avant mon café, s'il te plaît."],
	"noon": ["Tu as mangé ?", "Avec cette chaleur, je vais à l'ombre.", "À midi, même les mouettes font la sieste."],
	"evening": ["L'heure de l'apéro, c'est sacré.", "Regarde-moi ce ciel.", "La journée est finie. Enfin, la mienne."],
	"Vieux-Carillon": ["Ma grand-mère est née dans cette rue. Ils veulent en faire un parking.", "La fontaine fuit depuis dix ans. C'est comme ça qu'on l'aime.", "Le carillon sonne faux. Tout le monde le sait, personne le répare.", "Chez Nougat, les prix ont encore grimpé.", "J'ai vu un Lapin taguer la fontaine ce matin."],
	"Les Quais": ["Les Chapeaux-Melon ont l'œil sur tout, ici.", "Ne traîne pas sur les quais la nuit.", "La sardine, c'est le matin. Après dix heures, c'est du chat.", "Tu vois l'entrepôt ? Moi non plus.", "Il y a plus de bateaux que de pêcheurs, maintenant."],
	"Zone Biscuit": ["Ça sent le beurre toute l'année. On s'y fait.", "Les Lapins, ils sont pas méchants. Enfin, pas avec moi.", "L'ascenseur est en panne depuis mars.", "La biscuiterie embauche plus. Elle ferme, même.", "Si tu cherches le terrain de basket, suis le bruit."],
	"Plage des Guimauves": ["Pose pas ta serviette là, c'est la place de Madame Olive.", "L'hôtel a mis des transats jusqu'à l'eau.", "Tu veux un bon coin ? Marche jusqu'au bout.", "Lulu a sorti un parfum fenouil. N'y va pas.", "En août, on voit plus le sable."],
	"Hauts-Pralines": ["On ne vous a jamais vu par ici.", "Les vigiles notent tout, vous savez.", "Mon jardinier gagne plus que le vôtre.", "Le maire dîne chez les voisins. Encore.", "On se gare de l'autre côté, je vous prie."],
	"Le Port de commerce": ["Reste pas sous la grue.", "La nuit, il sort de ces conteneurs des choses qui sont sur aucune liste.", "Marius embauche, si t'as pas peur de te salir."],
	"Val-Réglisse": ["Le tracteur passe avant toi, ici.", "Il fait bon, à l'ombre des platanes.", "Tu viens de la ville, ça se voit à tes chaussures.", "Les truffes ? Quelles truffes ?"],
	"Calisson-le-Haut": ["Ici, la cloche sonne et tout le monde sait l'heure du voisin.", "Tu montes en voiture ? Bon courage pour te garer.", "Un jour, ils nous mettront un rond-point."],
	"hated": ["T'as des ennemis dans le coin, à ce qu'on raconte.", "Y en a qui te cherchent. Des gens pas drôles.", "On t'a décrit. En pas bien."],
	"loved": ["On parle de toi en bien, chez certains. Méfie-toi quand même.", "T'as des amis, toi. Ça se sent.", "On m'a dit de te laisser tranquille."],
	"rich": ["C'est toi qui rachètes les commerces ?", "Tu me prêterais pas vingt euros ?", "Il paraît que tu fais des affaires."],
}
const ANY := [
	"Nouveau en ville ? Méfie-toi des Chapeaux-Melon.",
	"Le maire veut raser tout le quartier. Tu le crois, ça ?",
	"Tu cherches du boulot ? Ici, personne n'embauche.",
	"« Mirabelle Nouvelle »… mon œil.",
	"Ici, même le maire a un prix. Surtout le maire.",
	"Toi, t'as pas l'air d'être venu en vacances.",
	"Je te connais ? Non. Tant mieux.",
	"Mon frère est parti à la capitale. Il appelle jamais.",
	"Ils ont repeint la mairie. Avec quel argent, hein ?",
	"J'attends quelqu'un. Depuis deux heures.",
	"Tu aurais pas vu un chat gris ?",
	"Le bus sept passe quand il a envie.",
	"J'ai arrêté de fumer. C'est la quatrième fois.",
	"Ma voisine chante. Tous les jours. Faux.",
	"On m'a volé mon vélo. Mon troisième.",
	"Prends pas la rue du bas, ils ont encore ouvert un trou.",
	"Avant, on se disait bonjour. Bonjour, au fait.",
	"J'ai une tête à renseigner les gens ?",
	"Moi, je dis rien. Mais je vois tout.",
	"Excuse-moi, je suis pressé. Enfin, j'aimerais bien.",
]

## Deux passants bavardent. "when" : seulement à ce moment ou dans ce quartier.
const CHATS := [
	{"lines": ["… et là, il me dit : « Mirabelle Nouvelle » !", "Non.", "Si. Avec une maquette et tout.", "Une maquette de quoi ?", "De chez moi. Sans chez moi."]},
	{"lines": ["Tu as vu le prix des sardines ?", "J'ai arrêté les sardines.", "Et tu manges quoi ?", "Du pain. Et je pense à des sardines."]},
	{"lines": ["Mon neveu a vu un Chapeau-Melon armé.", "Ton neveu voit des choses.", "Il a vu le Chapeau-Melon le voir.", "Ah."]},
	{"lines": ["On se fait un café ?", "Le dernier, tu l'as pas payé.", "C'est pour ça que je propose.", "Bon. Mais assis."]},
	{"lines": ["Encore des travaux, rue du Nord.", "Ils cherchent quoi ?", "Le trou de la semaine dernière."]},
	{"lines": ["Ma voisine dit que tu l'as pas saluée.", "Je l'ai pas vue.", "Elle dit que tu l'as vue.", "Alors je l'ai pas saluée."]},
	{"lines": ["Il paraît que le maire vend sa maison.", "Il part ?", "Non, il en achète trois."]},
	{"lines": ["Tu connais la date ?", "Mardi.", "Non, celle de l'expropriation.", "Ah. Mardi."]},
	{"lines": ["Le petit a eu son permis.", "Félicitations !", "Non. Rentre chez toi, plutôt."]},
	{"lines": ["J'ai rêvé qu'il pleuvait des guimauves.", "Et alors ?", "Rien. J'ai glissé."]},
	{"when": "rain", "lines": ["Ils avaient dit soleil.", "Ils avaient dit soleil hier.", "C'était hier qu'il fallait sortir."]},
	{"when": "night", "lines": ["Tu as fermé la boutique ?", "Deux fois.", "Pourquoi deux ?", "Quelqu'un avait rouvert."]},
	{"when": "night", "lines": ["Baisse la voix.", "Pourquoi ?", "Je sais pas. L'ambiance."]},
	{"when": "morning", "lines": ["Bien dormi ?", "Les mouettes ont fait une réunion.", "Sur quoi ?", "Sur mon toit."]},
	{"when": "Zone Biscuit", "lines": ["Les Lapins ont repeint le mur du terrain.", "C'est beau ?", "C'est grand."]},
	{"when": "Hauts-Pralines", "lines": ["Vous avez changé de portail ?", "L'ancien faisait pauvre.", "Il était en bronze.", "Justement."]},
	{"when": "Plage des Guimauves", "lines": ["Elle est bonne ?", "Elle est froide.", "Ma question, c'était la glace.", "Aussi."]},
	{"when": "Les Quais", "lines": ["Un bateau est rentré vide.", "Ça arrive.", "Il était parti plein."]},
	{"when": "wary", "lines": ["Tu as entendu ces coups de feu ?", "J'ai rien entendu.", "Moi non plus. On y va ?", "On y va."]},
]
