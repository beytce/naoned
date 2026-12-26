extends RefCounted
## VOITURES À SOI (étape 37) — ce que vend la concession Autos Mirador, ce que fait la Carrosserie Arc-en-Ciel.
## Une voiture achetée est à soi pour toujours : elle attend au garage, un voiturier l'apporte sur un coup de
## téléphone ; détruite, l'assurance la rend ; saisie par la police, elle attend à la fourrière.

## [modèle, nom, prix, une phrase]. Du moins cher au plus cher.
const CATALOG := [
	["libellule", "La Libellule", 1200, "Un scooter pour se faufiler, le casque est offert."],
	["copine", "La Minot Copine", 1900, "Sans permis : 45 km/h, deux places, et elle se gare partout."],
	["puce", "La Puce", 2200, "Un kart de ville. Elle tourne au quart de tour."],
	["valsette", "La Rivoire Valsette", 2500, "Les années 90, trois ouïes sur le capot et le sourire."],
	["cigale", "La Cigale", 2800, "Molle, increvable, elle passe partout."],
	["citadine", "La Bulle", 3200, "Légère et joueuse."],
	["garrigue", "La Garrigue", 4800, "Haute sur pattes, à l'aise sur les chemins."],
	["camionnette", "La camionnette", 5200, "Huit caisses dans le dos. Pour le travail."],
	["chevrette", "La Chevrette", 5400, "Moto des chemins : elle saute, elle grimpe, elle rit."],
	["mesange", "La Mésange", 5500, "Petite électrique, vive et silencieuse."],
	["berline", "La berline", 6000, "Propulsion à l'ancienne, l'arrière danse."],
	["pickup", "Le pick-up", 7500, "Une benne, du couple, et de la place."],
	["thalie", "La Rivoire Thalie", 8500, "La citadine que tout le monde a, et pour cause."],
	["b802", "La Belfort 802", 9200, "Trois griffes de lumière, un châssis joueur."],
	["rascasse", "La Rascasse", 9800, "Une moto nerveuse. La roue avant ne touche pas toujours terre."],
	["baroud", "Le Dunav Baroud", 11000, "Rustique, quatre roues motrices, le prix d'une citadine."],
	["koa", "La Haneul Koa", 13500, "Petit SUV hybride, sage et confortable."],
	["maquis", "Le Maquis", 14000, "4×4 : la boue, le sable, les trottoirs."],
	["comtesse", "La Comtesse", 16000, "Un salon qui roule."],
	["tramontane", "La Tramontane", 18000, "Grand SUV, haut et stable."],
	["eclair", "L'Éclair", 22000, "Grande électrique, tout de suite là."],
	["cabriolet", "Le cabriolet", 24000, "La reine du dérapage, cheveux au vent."],
	["k3", "La Kessler K3", 27000, "Compacte allemande : elle vire à plat."],
	["foudre", "La Foudre", 32000, "Départ foudroyant, sans un bruit."],
	["granit", "Le Sterner Granit", 46000, "Deux tonnes et demie, au carré. On te laisse passer."],
	["fleche", "La Flèche", 58000, "Une lame. Peu de choses la doublent."],
	["burrasca", "La Cinghiale Burrasca", 98000, "La plus rapide de la ville. Et la plus bruyante."],
]

## Teintes de la concession et de la carrosserie : [nom, couleur].
const COLORS := [
	["blanc craie", "#f0ede2"], ["gris perle", "#aeb4b8"], ["gris acier", "#7f8fa3"], ["noir", "#26282d"], ["bleu marine", "#2b3f66"], ["bleu lagon", "#2f9aa6"],
	["bleu ciel", "#7fb4d6"], ["vert sapin", "#2f5a44"], ["vert amande", "#9dbb82"], ["jaune citron", "#e8c33c"], ["orange", "#df7a34"],
	["rouge tomate", "#c5352c"], ["bordeaux", "#6d2233"], ["rose dragée", "#dd8fa4"], ["violet", "#6b4f94"], ["sable", "#d3bf98"], ["cuivre", "#a9633a"],
]

## Revente d'une voiture à soi (part du prix, selon son état).
const RESALE := 0.5
## Le voiturier, l'assurance (voiture détruite), la fourrière : prix fixe ou part du prix de la voiture.
const DELIVERY := 40
const INSURANCE := 0.12
const POUND := 0.08
const FEE_MIN := 80
## La police emmène la voiture si elle est à moins de tant de mètres quand on est arrêté.
const POUND_NEAR := 140.0

## Carrosserie : une remise à neuf complète coûte cette part du prix (au moins REPAIR_MIN), la peinture un prix
## fixe, plus tant par étoile quand on est recherché (elle fait alors perdre toute trace).
const REPAIR := 0.07
const REPAIR_MIN := 30
const PAINT := 150
const PAINT_STAR := 120
## Valeur d'une voiture que la concession ne vend pas (volée : taxi, police…).
const OTHER := 5000

## Préparation (voitures à soi seulement). costs : part du prix de la voiture à chaque niveau.
const TUNING := {
	"engine": {"name": "Moteur", "costs": [0.1, 0.16, 0.24], "about": "Vitesse de pointe et reprises.", "speed": 0.05, "accel": 0.09},
	"brakes": {"name": "Freins", "costs": [0.06, 0.1], "about": "Des arrêts plus courts.", "brake": 0.14},
	"tyres": {"name": "Pneus increvables", "costs": [0.12], "about": "Ni les balles ni les herses n'en viennent à bout."},
	"armor": {"name": "Blindage", "costs": [0.12, 0.2, 0.3], "about": "Encaisse mieux les chocs et les balles.", "guard": 0.2},
}


static func entry(style: String) -> Array:
	for e: Array in CATALOG:
		if e[0] == style:
			return e
	return []


static func price(style: String) -> int:
	var e := entry(style)
	return int(e[2]) if not e.is_empty() else OTHER


## Arrondi à la dizaine.
static func tens(v: float) -> int:
	return int(round(v / 10.0)) * 10


static func fee(style: String, share: float) -> int:
	return maxi(FEE_MIN, tens(price(style) * share))


static func repair_cost(style: String, health: float) -> int:
	if health >= 99.5:
		return 0
	return maxi(REPAIR_MIN, tens(price(style) * REPAIR * (1.0 - health / 100.0)))


## Prix du niveau suivant (0 : déjà au plus haut).
static func tune_cost(style: String, part: String, level: int) -> int:
	var costs: Array = TUNING[part].costs
	return 0 if level >= costs.size() else maxi(100, tens(price(style) * float(costs[level])))


static func resale(style: String, health: float) -> int:
	return tens(price(style) * RESALE * lerpf(0.5, 1.0, clampf(health / 100.0, 0.0, 1.0)))
