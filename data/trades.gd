extends RefCounted
## TROIS NOUVEAUX LIEUX (étape 37) : la Laverie Bulle-de-Savon (Vieux-Carillon), la concession Autos Mirador
## (Promenade des Guimauves) et la Carrosserie Arc-en-Ciel (Zone Biscuit).
## Comme le studio (data/home.gd) : le plan est en mètres, porte au sud, u vers l'est, v vers la rue ;
## data/city.gd ajoute ces boutiques à leur quartier. door : milieu de la porte sur la carte au tiers.

const SITES := [
	{"id": "laverie", "district": "carillon", "name": "Laverie Bulle-de-Savon", "sign": "BULLE-DE-SAVON", "door": [73.6, 72.4],
		"w": 10.0, "h": 8.5, "height": 4.2, "door_at": 0.5, "door_width": 1.8, "color": "#dfe6dc", "roof_color": "#2f6480", "hours": [7, 22],
		"furniture": [
			["washer", 0.4, 0.45, 9.6, 1.25], ["washer", 0.4, 1.6, 1.2, 4.6], ["counter", 6.4, 3.4, 9.0, 4.2],
			["bench", 2.6, 4.4, 5.0, 4.9], ["plant", 0.5, 7.3, 1.1, 7.9],
		],
		"keeper": {"at": [7.7, 2.5], "name": "Madame Savon", "greeting": "Bonjour ! Ici, tout ressort propre.",
			"look": {"skin": "#e0ab84", "shirt": "#7fb4c8", "pants": "#3d4f66", "hair": "#d9d4cc", "hair_style": "bun", "scale": 0.98, "outfit": "vest", "glasses": true}},
		"shop": "laundry", "robbery": {"cash_min": 60, "cash_max": 130}},
	{"id": "concession", "district": "plage", "name": "Autos Mirador", "sign": "AUTOS MIRADOR", "door": [-29.0, 55.9],
		"w": 23.0, "h": 13.0, "height": 5.2, "door_at": 0.5, "door_width": 1.9, "color": "#efe4cf", "roof_color": "#c5443a", "hours": [8, 21], "flat": true,
		"furniture": [
			["show_car", 1.5, 2.2, 6.7, 4.6], ["show_car", 1.5, 7.2, 6.7, 9.6], ["show_car", 16.3, 2.2, 21.5, 4.6], ["show_car", 16.3, 7.2, 21.5, 9.6],
			["counter", 9.8, 4.0, 13.2, 4.8], ["desk", 9.6, 0.5, 11.8, 1.1], ["plant", 0.5, 11.6, 1.1, 12.2], ["plant", 21.9, 11.6, 22.5, 12.2],
		],
		"keeper": {"at": [11.5, 3.1], "name": "Monsieur Mirador", "greeting": "Entrez, entrez ! Elles n'attendent que vous.",
			"look": {"skin": "#d9a27a", "shirt": "#f2ead8", "pants": "#8a3a34", "hair": "#2c2420", "hair_style": "slick", "scale": 1.04, "outfit": "suit", "coat": "#c5443a", "tie": "#f0d9a0"}},
		"shop": "cars", "no_robbery": "Mon argent est à la banque, jeune homme. Rangez ça."},
	{"id": "atelier", "district": "biscuit", "name": "Carrosserie Arc-en-Ciel", "sign": "ARC-EN-CIEL", "door": [50.0, -41.4],
		"w": 8.0, "h": 9.0, "height": 4.2, "door_at": 0.5, "door_width": 1.6, "color": "#ecd9b4", "roof_color": "#7a4f9a", "hours": [],
		"furniture": [
			["shelf", 0.4, 0.45, 5.0, 1.15], ["counter", 1.6, 3.4, 5.0, 4.2], ["paint_pots", 6.4, 0.5, 7.5, 3.2], ["bench", 6.6, 5.6, 7.2, 7.6],
		],
		"keeper": {"at": [3.3, 2.4], "name": "Madame Vernis", "greeting": "Gare-la sur la dalle, à côté. Le reste, c'est mon affaire.",
			"look": {"skin": "#b87a52", "shirt": "#7a4f9a", "pants": "#4a5a78", "hair": "#c5443a", "hair_style": "beanie", "scale": 1.0, "outfit": "overalls"}},
		"shop": "paint", "robbery": {"cash_min": 90, "cash_max": 200},
		# Le box (fermé) et la dalle devant, où l'on gare la voiture à refaire.
		"box": [8.4, 0.4, 15.4, 4.2], "bay": [8.6, 4.3, 15.2, 9.4], "bay_text": "ATELIER"},
]


static func interiors_for(district: String) -> Array:
	var out := []
	for s: Dictionary in SITES:
		if s.district == district:
			out.append(interior(s))
	return out


static func interior(s: Dictionary) -> Dictionary:
	var corner := Vector2(s.door[0], s.door[1]) - Vector2(float(s.w) * float(s.door_at), s.h)
	var rect := func(a: Array, k := 0) -> Dictionary:
		return {"x": snappedf(corner.x + a[k], 0.01), "y": snappedf(corner.y + a[k + 1], 0.01),
			"w": snappedf(float(a[k + 2]) - a[k], 0.01), "h": snappedf(float(a[k + 3]) - a[k + 1], 0.01)}
	var furniture := []
	for f: Array in s.furniture:
		var r: Dictionary = rect.call(f, 1)
		r.kind = f[0]
		furniture.append(r)
	var out := {
		"id": s.id, "name": s.name, "sign": s.sign, "x": snappedf(corner.x, 0.01), "y": snappedf(corner.y, 0.01), "w": s.w, "h": s.h,
		"height": s.height, "color": s.color, "roof_color": s.roof_color, "shop": s.shop, "alone": true,
		"door": {"side": "s", "at": s.door_at, "width": s.door_width}, "furniture": furniture,
		"keeper": {"x": snappedf(corner.x + s.keeper.at[0], 0.01), "y": snappedf(corner.y + s.keeper.at[1], 0.01), "facing": 90,
			"name": s.keeper.name, "greeting": s.keeper.greeting, "look": s.keeper.look},
	}
	for k in ["hours", "robbery", "no_robbery", "flat"]:
		if s.has(k) and not (k == "hours" and s.hours.is_empty()):
			out[k] = s[k]
	if s.has("bay"):
		out.garage = {"box": rect.call(s.box), "bay": rect.call(s.bay), "out": [0.0, 1.0], "text": s.bay_text}
	return out
