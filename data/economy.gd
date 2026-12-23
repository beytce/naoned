extends RefCounted
## L'ÉCONOMIE (étape 37) — décisions du porteur : « comme dans GTA » (on bâtit son empire à son rythme),
## argent sale à blanchir, pertes « moyennes ». Tous les réglages sont ici ; la logique est dans
## scripts/entities/economy.gd (commerces) et my_cars.gd (voitures), le lien avec le jeu dans scripts/game/money_game.gd.
##
## Argent PROPRE : boulots honnêtes, commerces. Il paie tout. Argent SALE : vols, casses, trafics. Il paie les
## petites dépenses, les armes, l'atelier ; ni la concession ni le notaire n'en veulent. On le dépose dans un de
## ses commerces : il en ressort propre, un peu chaque jour, moins la part des impôts.
##
## Équilibre (simulé, vérifié par le test « Économie ») : premier commerce en moins d'une heure, tous en 15 à
## 25 h, que l'on soit honnête ou braqueur : un gros casse remplit le sac, c'est le blanchiment qui prend du temps.

## Un commerce : price (€), income (€ par journée de jeu de 18 min), wash (€ sales blanchis par journée),
## gang : la bande du quartier (si elle te déteste, la recette tombe de moitié), any : se paie aussi en argent sale,
## perk : l'avantage du patron (texte affiché ; l'effet est dans money_game.gd).
const BUSINESSES := {
	"laverie": {"name": "Laverie Bulle-de-Savon", "price": 1500, "income": 120, "wash": 600, "any": true,
		"perk": "Une petite boutique qui lave beaucoup. Du linge, bien sûr."},
	"sablee": {"name": "Épicerie Sablée", "price": 4500, "income": 300, "wash": 300, "gang": "lapins", "perk": ""},
	"salon": {"name": "Salon Bigoudi", "price": 5000, "income": 330, "wash": 300, "perk": "Coiffure à moitié prix."},
	"berlingot": {"name": "Épicerie Berlingot", "price": 5500, "income": 360, "wash": 300, "perk": ""},
	"nougat": {"name": "Chez Nougat", "price": 7000, "income": 450, "wash": 400, "perk": ""},
	"chamallow": {"name": "Glacier Chamallow", "price": 9000, "income": 570, "wash": 450, "perk": ""},
	"sardine": {"name": "La Sardine Dorée", "price": 12000, "income": 740, "wash": 550, "gang": "melon", "perk": ""},
	"cigale": {"name": "Bar-Tabac La Cigale", "price": 14000, "income": 850, "wash": 600, "perk": ""},
	"bobine": {"name": "Maison Bobine", "price": 18000, "income": 1050, "wash": 700, "perk": "Vêtements à moitié prix."},
	"atelier": {"name": "Carrosserie Arc-en-Ciel", "price": 26000, "income": 1450, "wash": 900, "gang": "lapins",
		"perk": "Réparations et peinture à moitié prix."},
	"poivre": {"name": "Armurerie Poivre", "price": 34000, "income": 1850, "wash": 900, "perk": "Munitions à moitié prix."},
	"coquillage": {"name": "Bijouterie Coquillage", "price": 48000, "income": 2500, "wash": 1200,
		"perk": "Tes bijoux volés passent en vitrine : 85 % de leur valeur, en argent propre."},
	"perle": {"name": "Bijouterie Perle-de-Sucre", "price": 75000, "income": 3700, "wash": 1600, "gang": "vigiles",
		"perk": "Tes bijoux volés passent en vitrine : 85 % de leur valeur, en argent propre."},
}

## Travaux : prix (part du prix d'achat) et ce qu'ils multiplient (recette et blanchiment).
const LEVELS := [
	{"name": "Dans son jus", "cost": 0.0, "gain": 1.0},
	{"name": "Rénové", "cost": 0.6, "gain": 1.5},
	{"name": "Adresse à la mode", "cost": 1.0, "gain": 2.0},
]
## Un gérant (part du prix) : plus besoin de passer, il verse la recette chaque jour et garde sa part.
const MANAGER := {"cost": 0.3, "cut": 0.1}
## La caisse garde au plus tant de journées de recette ; la lessiveuse, tant de journées de blanchiment.
const TILL_DAYS := 3.0
const STOCK_DAYS := 3.0
## La part des impôts sur l'argent blanchi.
const WASH_TAX := 0.15
## Bande hostile : ce qui reste de la recette.
const HOSTILE_SHARE := 0.5
## Bijoux volés vendus dans sa propre bijouterie.
const JEWEL_SHARE := 0.85
## L'arrière-boutique : une cachette par commerce et par journée (la police perd la trace, si elle ne voit pas entrer).
const HIDE_WAIT := 1080.0

## Ennuis (décision du porteur : pertes moyennes). Arrêté : tout l'argent sale sur soi est saisi, amende selon les
## étoiles prise sur l'argent propre, jamais plus que cette part. K.-O. : frais de soins, plafonnés.
const FINES := [0, 60, 150, 350, 800, 1500]
const FINE_SHARE := 0.25
const HOSPITAL_CAP := 1000

## Fortune (argent propre et sale, coffre, commerces, voitures, studio) : titre et places de garage.
const RANKS := [
	{"at": 0, "name": "Sans-le-sou", "slots": 2},
	{"at": 3000, "name": "Débrouillard", "slots": 2},
	{"at": 10000, "name": "Petit patron", "slots": 3},
	{"at": 30000, "name": "Commerçant", "slots": 4},
	{"at": 75000, "name": "Notable", "slots": 6},
	{"at": 160000, "name": "Grosse fortune", "slots": 8},
	{"at": 320000, "name": "Magnat", "slots": 11},
	{"at": 550000, "name": "Légende de Port-Mirabelle", "slots": 16},
]

const LINES := {
	"laverie": ["Une laverie, c'est un métier honnête. On lave ce qu'on m'apporte.", "Je prends ma retraite. La boutique est à vendre, et je ne regarde pas les billets."],
	"thanks": ["Affaire conclue, patron. Je reste derrière le comptoir.", "Félicitations ! Vous êtes chez vous.", "Eh bien, me voilà avec un nouveau patron."],
	"boss": ["Bonjour patron ! Les comptes sont prêts.", "Ah, patron ! Belle journée, la caisse le dira.", "Tout roule, patron."],
}


## La pancarte devant la boutique (porte au sud), depuis le milieu du seuil : à gauche de la porte, ou à droite
## quand l'objet géant de l'enseigne est à gauche ; un pas en avant de la façade, sinon le store la cache.
static func sign_offset(door: Dictionary) -> Vector2:
	var s := -1.0 if float(door.at) <= 0.55 else 1.0
	# (Deux mètres à côté de la porte : elle ne cache pas l'entrée.)
	return Vector2(s * (float(door.get("width", 1.4)) / 2.0 + 2.0), 1.75)


static func level_cost(id: String, level: int) -> int:
	return int(round(float(BUSINESSES[id].price) * float(LEVELS[level].cost) / 50.0)) * 50


static func manager_cost(id: String) -> int:
	return int(round(float(BUSINESSES[id].price) * float(MANAGER.cost) / 50.0)) * 50


static func rank_of(worth: int) -> int:
	var r := 0
	for i in RANKS.size():
		if worth >= int(RANKS[i].at):
			r = i
	return r
