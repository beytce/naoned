extends RefCounted
## La campagne qui travaille (étape 23) : la ferme d'Honoré, le bois aux truffes, les troupeaux et les gens
## des champs. Positions en mètres réels. Les logiques : scripts/entities/farm.gd, truffles.gd, countryside.gd.

## Le Mas des Tournesols.
const FARM := {
	"center": [478, -575],
	"tractor": {"x": 474, "y": -585, "heading": 90},
	"van": {"x": 487, "y": -570, "heading": 90},
	## Parcelle à labourer : centre, taille (le long des sillons, en travers).
	"plough": {"x": 577, "y": -575, "w": 48.0, "h": 26.0},
	## Bottes de paille dans le chaume (x, y, orientation), et le fond de la grange où les ranger.
	"bales": [[453, -519, 20], [471, -506, 70], [492, -520, 110], [510, -502, 35], [463, -488, 150], [488, -489, 80]],
	"barn": {"x": 447.6, "y": -600.6, "w": 16.8, "h": 10.0},
	"barn_slots": [[450, -598.6], [453, -598.6], [456, -598.6], [459, -598.6], [462, -598.6], [456, -596.2]],
	## Le marché de la place du Carillon.
	"market": {"x": 140.6, "y": 134.0, "name": "au marché du Carillon"},
}

## Le travail : la terre labourée (part à retourner pour être payé), les bottes, les cageots.
const PLOUGH := {
	"offer": "Attelle la charrue et retourne-moi cette parcelle, à l'est de la cour. %d € quand c'est noir partout.",
	"pay": 130, "time": 330.0, "enough": 0.85, "leave": 190.0,
	## Vitesse charrue en terre (m/s) et demi-largeur labourée (m).
	"speed": 5.2, "half": 1.75, "cell": [2.0, 1.625],
	"thanks": ["Droit comme un I ! Tu as ça dans le sang.", "Belle terre. Avec ça, le blé va pousser tout seul."],
}
const BALES := {
	"offer": "L'orage arrive ! Prends le tracteur et rentre-moi les six bottes dans la grange. %d € la botte, %d € de prime.",
	"pay": 18, "bonus": 45, "time": 330.0, "leave": 190.0,
	## Distance entre le centre du tracteur et la botte sur la fourche, et portée pour la piquer.
	"ahead": 2.75, "reach": 1.25,
	"thanks": ["Au sec, et avant la pluie ! Tiens, ta prime.", "Six sur six. Mon neveu en casse une sur deux, lui."],
}
const MARKET := {
	"offer": "Mes cageots doivent être %s dans %d secondes. Roule doux : %d € par cageot qui arrive entier.",
	"crates": 10, "pay": 15, "bonus": 50, "time": 215.0, "reach": 8.0,
	## Choc (m/s) qui fait tomber un cageot, et ce qu'un gros choc en fait tomber de plus.
	"shock": 3.0, "per": 5.0,
}

## Le bois du Domaine des Truffières : la nuit, au pied des chênes cerclés d'herbe brûlée.
const TRUFFLES := {
	"hours": [21, 6],
	"center": [-180, -860], "near": 230.0,
	"dig_time": 3.5, "reach": 3.2,
	## Une fois sur quatre, rien. Sinon tant de grammes.
	"empty": 0.25, "grams": [20, 90],
	## Prix du gramme (€) : le courtier du village, le receleur.
	"price": 0.9, "fence": 0.55,
	"buyer_hours": [5, 11],
	"home": [-188, -855],
	"guard": {"name": "Ferréol", "walk": 2.1, "run": 5.0, "sight": 14.0, "half": 0.5, "close": 3.0, "notice": 0.55, "reach": 1.35, "calm": 14.0,
		"look": {"skin": "#c98f66", "shirt": "#5a6a3a", "pants": "#4a4230", "hair": "#6a5a4a", "hair_style": "cap", "outfit": "coat", "coat": "#4f5f38", "shoes": "#2b241c", "build": 1.1}},
	## Le chien : il sent quelqu'un de près, de plus loin s'il court ou s'il creuse.
	"dog": {"walk": 2.4, "run": 6.3, "smell": 6.5, "hear": 17.0, "notice": 0.7, "bite": 7.0, "every": 1.5, "tired": 14.0, "away": 45.0, "flee": 35.0},
	"lines": {
		"hear": ["Qu'est-ce que c'est ?", "Cherche, Mistral, cherche !", "Il y a quelqu'un ?"],
		"halt": ["Voleur de truffes ! Attrape-le, Mistral !", "Je te vois, chenapan !", "Lâche ça tout de suite !"],
		"calm": ["Un sanglier, sûrement…", "Rien. Viens, mon chien.", "Je l'aurai la prochaine fois."],
		"caught": ["Je te tiens ! Rends-moi ça, et file avant que les gendarmes arrivent.", "Mes truffes ! J'ai appelé la police."],
	},
}

## Troupeaux : sorte, nombre, enclos (x, y, rayon), endroit où dormir.
const HERDS := [
	{"kind": "sheep", "count": 11, "x": 776, "y": -770, "r": 17.0, "night": [771, -787, 6.0]},
	{"kind": "sheep", "count": 7, "x": 712, "y": -812, "r": 14.0, "night": [712, -812, 5.0]},
	{"kind": "hen", "count": 8, "x": 515, "y": -567, "r": 7.0, "night": [519, -566, 1.6]},
	{"kind": "hen", "count": 5, "x": -108, "y": -482, "r": 6.0, "night": [-108, -482, 1.6]},
	{"kind": "hen", "count": 5, "x": 699, "y": -150, "r": 6.0, "night": [699, -150, 1.6]},
]
## Gens des champs : deux bouts d'un rang (ils vont et viennent), horaires.
const FIELD_HOURS := [[7, 12], [14, 19]]
const PICKERS := [
	{"a": [-40, -432], "b": [-52, -426]}, {"a": [-30, -424], "b": [-44, -418]}, {"a": [-66, -440], "b": [-54, -446]},
	{"a": [196, -968], "b": [212, -968]}, {"a": [190, -958], "b": [176, -958]},
	{"a": [474, -128], "b": [488, -128]}, {"a": [462, -134], "b": [476, -134]},
	{"a": [620, -150], "b": [620, -140]},
]
const PICKER_LINES := ["Le mistral se lève, ça sent la pluie.", "Attention aux rangs !", "Mon dos, ma pauvre dame…", "Goûte-moi ça. Rien à voir avec la ville.", "On finit avant midi, il fait trop chaud."]
