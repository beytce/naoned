extends RefCounted
## Petites scènes composées (étape 39) : trois à cinq objets qui racontent quelque chose, posés à la main au
## bord du trottoir, avec du vide autour. En mètres réels. CityGen les ajoute une fois la ville faite et
## retire tout objet qui barrerait un passant : rien d'autre ne bouge.
## piece : un modèle d'un kit, r = rayon où l'on s'y cogne (0 : on passe au travers).

const SCENES := [
	# L'esplanade du Grand Hôtel des Guimauves (étape 41) : tapis rouge, fontaines, haies basses, palmiers.
	{"id": "palace", "props": [
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 73.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 74.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 75.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 76.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 77.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_carpet_0", "x": -120.0, "y": 78.6, "r": 0.0, "stretch": [3.2, 1.0, 1.01], "drape": true},
		{"type": "piece", "model": "gh_rope_0", "x": -122.2, "y": 74.4, "rot": 90.0, "r": 0.25}, {"type": "piece", "model": "gh_rope_0", "x": -117.8, "y": 74.4, "rot": 90.0, "r": 0.25},
		{"type": "piece", "model": "gh_rope_0", "x": -122.2, "y": 76.6, "rot": 90.0, "r": 0.25}, {"type": "piece", "model": "gh_rope_0", "x": -117.8, "y": 76.6, "rot": 90.0, "r": 0.25},
		{"type": "fountain", "x": -134.4, "y": 75.9, "size": 1.9},
		{"type": "flowerbed", "x": -129.6, "y": 75.9, "size": 1.0, "color": "#c4566a"},
		{"type": "flowerbed", "x": -139.2, "y": 75.9, "size": 1.0, "color": "#e0a040"},
		{"type": "hedge", "x": -129.4, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -129.4, "y": 72.9, "size": 4.6},
		{"type": "hedge", "x": -134.4, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -134.4, "y": 72.9, "size": 4.6},
		{"type": "hedge", "x": -139.4, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -139.4, "y": 72.9, "size": 4.6},
		{"type": "palm", "x": -127.6, "y": 78.0, "size": 1.05}, {"type": "palm", "x": -141.2, "y": 78.0, "size": 1.15},
		{"type": "lamp", "x": -124.6, "y": 73.6}, {"type": "lamp", "x": -124.6, "y": 79.8}, {"type": "lamp", "x": -142.8, "y": 80.2},
		{"type": "bench", "x": -130.5, "y": 71.9, "rot": 0}, {"type": "piece", "model": "citrus_0", "x": -127.2, "y": 72.0, "r": 0.3},
		{"type": "fountain", "x": -105.6, "y": 75.9, "size": 1.9},
		{"type": "flowerbed", "x": -110.4, "y": 75.9, "size": 1.0, "color": "#c4566a"},
		{"type": "flowerbed", "x": -100.8, "y": 75.9, "size": 1.0, "color": "#e0a040"},
		{"type": "hedge", "x": -110.6, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -110.6, "y": 72.9, "size": 4.6},
		{"type": "hedge", "x": -105.6, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -105.6, "y": 72.9, "size": 4.6},
		{"type": "hedge", "x": -100.6, "y": 79.05, "size": 4.6}, {"type": "hedge", "x": -100.6, "y": 72.9, "size": 4.6},
		{"type": "palm", "x": -112.4, "y": 78.0, "size": 1.05}, {"type": "palm", "x": -98.8, "y": 78.0, "size": 1.15},
		{"type": "lamp", "x": -115.4, "y": 73.6}, {"type": "lamp", "x": -115.4, "y": 79.8}, {"type": "lamp", "x": -97.2, "y": 80.2},
		{"type": "bench", "x": -109.5, "y": 71.9, "rot": 0}, {"type": "piece", "model": "citrus_0", "x": -112.8, "y": 72.0, "r": 0.3},
	]},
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
