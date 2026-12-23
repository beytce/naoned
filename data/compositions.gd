extends RefCounted
## Petites scènes composées (étape 39) : trois à cinq objets qui racontent quelque chose, posés à la main au
## bord du trottoir, avec du vide autour. En mètres réels. CityGen les ajoute une fois la ville faite et
## retire tout objet qui barrerait un passant : rien d'autre ne bouge.
## piece : un modèle d'un kit, r = rayon où l'on s'y cogne (0 : on passe au travers).

const SCENES := [
	# Terrasse du Café du Port : deux tables, un parasol, un oranger qui ferme le groupe.
	{"id": "terrasse", "props": [
		{"type": "cafe_table", "x": 90.6, "y": 80.95, "rot": -6.0, "color": "#c8553a", "parasol": true},
		{"type": "cafe_table", "x": 92.75, "y": 80.72, "rot": -6.0, "color": "#c8553a"},
		{"type": "piece", "model": "citrus_0", "x": 94.35, "y": 80.65, "r": 0.3},
	]},
	# Livraison de Chez Nougat : palette, tonneau, jarre, et le chat qui surveille.
	{"id": "livraison", "props": [
		{"type": "pallets", "x": 106.6, "y": 80.62, "rot": 4.0},
		{"type": "piece", "model": "barrel_0", "x": 107.9, "y": 80.5, "r": 0.34},
		{"type": "piece", "model": "citrus_1", "x": 105.35, "y": 80.55, "r": 0.3},
		{"type": "piece", "model": "cat_0", "x": 108.7, "y": 80.55, "rot": 150.0, "r": 0.0},
	]},
	# Coin fleuri : un bac et ses jarres, de la plus haute à la plus basse.
	{"id": "fleurs", "props": [
		{"type": "tub", "x": 114.1, "y": 81.45, "rot": 6.0},
		{"type": "piece", "model": "jar_bush_0", "x": 115.35, "y": 81.6, "r": 0.3, "flower": "#d8486a"},
		{"type": "piece", "model": "jar_bush_2", "x": 113.0, "y": 81.3, "r": 0.28, "flower": "#e9c04a", "size": 0.85},
	]},
]
