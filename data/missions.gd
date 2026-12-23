extends RefCounted
## Missions (étape 20.7), en données. Le moteur (scripts/entities/missions.gd) les lit ; le jeu
## affiche dialogues, objectifs et repères. Pas d'histoire ici : des services rendus aux bandes,
## qui font monter (ou baisser) la réputation.
##
## Une mission :
##   title, giver : qui la donne — un contact du jeu (« gaston ») ou « phone:<id> » (par téléphone) ;
##   requires : {rep: {bande: minimum}, done: [missions déjà faites]} ;
##   intro : dialogue d'accueil (la dernière réplique propose J'en suis / Plus tard) ;
##   steps : étapes, dans l'ordre (voir plus bas) ; outro : dialogue de fin ;
##   reward : {money, rep: {bande: +/-}}.
##
## Étapes (kind) :
##   goto       : aller à « at » (rayon « radius », « in_car » : en voiture) ;
##   steal_car  : prendre une voiture (pas une location, pas la sienne) ;
##   deliver    : amener la voiture à « at » (elle est reprise) ;
##   lose_police: semer la police ;
##   wanted     : la police te recherche (« stars ») — l'étape suivante est souvent lose_police ;
##   knock      : quelqu'un apparaît à « at » (name, look) ; l'assommer (« spare » : le tuer = raté) ;
##   talk       : dialogue (« lines ») ;
## Chaque étape a son texte d'objectif (« text ») et peut avoir un temps limite (« time », secondes).
##
## « at » : [x, y] (mètres), « contact:<id> » (là où se tient le contact), « interior:<id> »
## (devant la porte), « road:<quartier>:<n> » (un point de rue du quartier, n = tirage fixe),
## « road_away:<mètres> » (un point de rue à peu près à cette distance du joueur).

const PHONE := {
	"pivoine": {"name": "Pivoine", "gang": "lapins",
		"look": {"skin": "#dcaa80", "shirt": "#e39aa8", "pants": "#2e3038", "hair": "#e39aa8", "hair_style": "bun", "outfit": "hoodie"},
		"text": "Salut. On m'a parlé de toi. Les Lapins cherchent quelqu'un de discret. Appelle si t'es partant·e."},
	"montclar": {"name": "Chef Montclar", "gang": "vigiles",
		"look": {"skin": "#f1c6a5", "shirt": "#2f3a52", "pants": "#2f3a52", "hair": "#b8b4b0", "hair_style": "cap", "outfit": "suit", "tie": "#2f4060"},
		"text": "Ici Montclar, sécurité des Hauts-Pralines. Il me manque un homme pour la ronde. Ça paie. Rappelez-moi."},
}

const MISSIONS := {
	"melon_1": {
		"title": "Le colis du port", "giver": "gaston", "gang": "melon",
		"requires": {"rep": {"melon": -39}},
		"intro": [
			{"who": "gaston", "text": "Toi. Un colis attend au bout des quais. Personne ne l'ouvre, personne ne pose de questions."},
			{"who": "gaston", "text": "Tu le ramènes ici en moins de trois minutes. Ça te va ?"},
		],
		"steps": [
			{"kind": "goto", "at": "road:quais:3", "radius": 5.0, "text": "Récupère le colis au bout des quais", "time": 180.0},
			{"kind": "talk", "lines": [{"who": "player", "text": "(Le colis est lourd. Ça cliquette dedans.)"}]},
			{"kind": "goto", "at": "contact:gaston", "radius": 4.0, "text": "Rapporte le colis à Gaston", "time": 180.0},
		],
		"outro": [{"who": "gaston", "text": "Pas ouvert. Bien. Les Melons se souviendront de toi."}],
		"reward": {"money": 250, "rep": {"melon": 15, "lapins": -5}},
	},
	"melon_2": {
		"title": "Une voiture pour le patron", "giver": "gaston", "gang": "melon",
		"requires": {"rep": {"melon": 15}, "done": ["melon_1"]},
		"intro": [
			{"who": "gaston", "text": "Le patron veut une voiture propre. Pas de location, pas de vélo. Une vraie."},
			{"who": "gaston", "text": "Amène-la à l'entrepôt, sans flics au derrière."},
		],
		"steps": [
			{"kind": "steal_car", "text": "Trouve une voiture"},
			{"kind": "deliver", "at": "road:quais:7", "radius": 6.0, "text": "Amène la voiture à l'entrepôt des Melons", "clean": true},
		],
		"outro": [{"who": "gaston", "text": "Jolie caisse. Le patron sera content. Tiens, ta part."}],
		"reward": {"money": 450, "rep": {"melon": 15}},
	},
	"melon_3": {
		"title": "Les oreilles du Lapin", "giver": "gaston", "gang": "melon",
		"requires": {"rep": {"melon": 30}, "done": ["melon_2"]},
		"intro": [
			{"who": "gaston", "text": "Un coursier des Lapins traîne dans la Zone Biscuit avec nos affaires."},
			{"who": "gaston", "text": "Tu lui fais passer l'envie. Pas besoin de le tuer, hein. Juste qu'il comprenne."},
		],
		"steps": [
			{"kind": "knock", "at": "road:biscuit:4", "name": "Coursier lapin", "spare": true, "text": "Donne une leçon au coursier des Lapins",
				"look": {"shirt": "#e9e6e0", "pants": "#3a4a6a", "hair": "#241e1c", "hair_style": "bunny", "outfit": "hoodie"}},
			{"kind": "lose_police", "text": "Fais-toi oublier de la police"},
		],
		"outro": [{"who": "gaston", "text": "Les Lapins vont grincer des dents. Toi, t'es des nôtres maintenant."}],
		"reward": {"money": 550, "rep": {"melon": 25, "lapins": -25}},
	},
	"lapins_1": {
		"title": "Les murs de la Zone", "giver": "phone:pivoine", "gang": "lapins",
		"requires": {"rep": {"lapins": -39}},
		"intro": [
			{"who": "pivoine", "text": "Trois murs à repeindre avant que les vigiles passent. Je t'ai laissé les bombes sur place."},
			{"who": "pivoine", "text": "Tu fais vite, tu fais beau. Partant·e ?"},
		],
		"steps": [
			{"kind": "goto", "at": "road:biscuit:1", "radius": 5.0, "text": "Premier mur (1 sur 3)", "time": 240.0},
			{"kind": "goto", "at": "road:biscuit:5", "radius": 5.0, "text": "Deuxième mur (2 sur 3)", "time": 160.0},
			{"kind": "goto", "at": "road:biscuit:9", "radius": 5.0, "text": "Troisième mur (3 sur 3)", "time": 160.0},
		],
		"outro": [{"who": "pivoine", "text": "J'ai vu les photos. Pas mal du tout. Les Lapins t'ont à la bonne."}],
		"reward": {"money": 200, "rep": {"lapins": 15, "melon": -5}},
	},
	"lapins_2": {
		"title": "Appât", "giver": "phone:pivoine", "gang": "lapins",
		"requires": {"rep": {"lapins": 15}, "done": ["lapins_1"]},
		"intro": [
			{"who": "pivoine", "text": "On a besoin que la police regarde ailleurs pendant une heure."},
			{"who": "pivoine", "text": "Fais-toi voir aux Quais, puis sème-les. Le reste, c'est notre affaire."},
		],
		"steps": [
			{"kind": "goto", "at": "road:quais:2", "radius": 8.0, "text": "Va aux Quais"},
			{"kind": "wanted", "stars": 2, "text": "Fais du bruit"},
			{"kind": "lose_police", "text": "Sème la police"},
		],
		"outro": [{"who": "pivoine", "text": "Parfait. Pendant ce temps on a vidé un camion. Merci, collègue."}],
		"reward": {"money": 400, "rep": {"lapins": 20}},
	},
	"vigiles_1": {
		"title": "La ronde de nuit", "giver": "phone:montclar", "gang": "vigiles",
		"requires": {"rep": {"vigiles": -39}},
		"intro": [
			{"who": "montclar", "text": "Trois points de contrôle sur les hauteurs. Vous passez, vous regardez, vous repartez."},
			{"who": "montclar", "text": "Et pas d'histoires dans mon quartier. Compris ?"},
		],
		"steps": [
			{"kind": "goto", "at": "road:pralines:2", "radius": 6.0, "text": "Point de contrôle 1 sur 3", "time": 200.0},
			{"kind": "goto", "at": "road:pralines:6", "radius": 6.0, "text": "Point de contrôle 2 sur 3", "time": 150.0},
			{"kind": "goto", "at": "road:pralines:10", "radius": 6.0, "text": "Point de contrôle 3 sur 3", "time": 150.0},
		],
		"outro": [{"who": "montclar", "text": "Rien à signaler. C'est ce que j'aime. Votre enveloppe."}],
		"reward": {"money": 220, "clean": true, "rep": {"vigiles": 20, "lapins": -5}},
	},
}
