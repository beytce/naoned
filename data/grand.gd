extends RefCounted
## LES GRANDS LIEUX qui ne sont pas des banques (étape 41) : villas à cambrioler, bastide, grand hôtel et casino, boîte de
## nuit, gare… Comme les banques (data/halls.gd) : une façade à sa place dans la rue, une salle bien plus grande derrière.
##
## SHELLS : la façade. door : milieu de la porte sur le trottoir (carte du quartier : au tiers en ville, en mètres à la
##   campagne) ; w, h, height en mètres ; facade : « villa » (fenêtres à volets, perron), sinon devanture de boutique ;
##   free : elle ne glisse pas au bord d'une rue ; plan, flip : la salle de HALLS, retournée ou non.
## HALLS : la salle, porte en bas, en mètres : u vers l'est, v vers le sud. Meubles : [sorte, u0, v0, u1, v1, {réglages}].
##   spots : points nommés [u, v…] que lit la logique du lieu (retournés avec le plan).

const SHELLS := {
	"villa_cedres": {"district": "pralines", "name": "Villa des Cèdres", "door": [-58.0, -65.4], "w": 15.0, "h": 10.0, "door_at": 0.5,
		"height": 3.7, "facade": "villa", "plan": "villa_a", "color": "#ead2a4", "roof_color": "#7a4634"},
	"villa_bellevue": {"district": "pralines", "name": "Villa Bellevue", "door": [-23.0, -65.6], "w": 16.0, "h": 10.0, "door_at": 0.36,
		"height": 3.7, "facade": "villa", "plan": "villa_b", "color": "#f1e4cc", "roof_color": "#2f5a78"},
	"villa_lauriers": {"district": "pralines", "name": "Villa Les Lauriers", "door": [-5.4, -28.36], "w": 14.0, "h": 10.0, "door_at": 0.5,
		"height": 3.7, "facade": "villa", "plan": "villa_a", "flip": true, "free": true, "color": "#e8bfa0", "roof_color": "#5d7a3c"},
}

const HALLS := {
	# Une maison de famille : l'entrée au milieu, le salon d'un côté, la salle à manger de l'autre, les chambres au fond.
	"villa_a": {
		"w": 26.0, "h": 19.0, "door_at": 0.5, "door_width": 1.6, "height": 4.0,
		"furniture": [
			["wall", 0.3, 7.0, 6.4, 7.3], ["wall", 7.8, 7.0, 12.2, 7.3], ["wall", 13.8, 7.0, 18.8, 7.3], ["wall", 20.2, 7.0, 25.7, 7.3],
			["wall", 9.0, 0.3, 9.3, 7.0], ["wall", 16.7, 0.3, 17.0, 7.0],
			["wall", 0.3, 9.7, 3.6, 10.0], ["wall", 6.0, 9.7, 9.3, 10.0], ["wall", 9.3, 9.7, 9.6, 12.9], ["wall", 9.3, 15.5, 9.6, 18.7],
			["wall", 16.4, 9.7, 16.7, 12.9], ["wall", 16.4, 15.5, 16.7, 18.7], ["wall", 16.7, 9.7, 19.8, 10.0], ["wall", 22.2, 9.7, 25.7, 10.0],
			# La chambre.
			["bed", 1.7, 0.45, 3.3, 2.6], ["bed", 4.9, 0.45, 6.5, 2.6], ["prop", 3.85, 0.4, 4.35, 0.84, {"model": "vl_nightstand_0"}],
			["wardrobe", 7.4, 0.35, 8.6, 0.95], ["prop", 0.35, 4.2, 0.9, 5.5, {"model": "vl_dresser_0", "rot": 0.0}], ["rug", 2.2, 3.4, 6.4, 5.9],
			# Le bureau.
			["prop", 11.9, 0.35, 14.1, 0.85, {"model": "vl_dresser_0"}], ["desk", 11.6, 3.6, 13.6, 4.3], ["hl_chair", 12.35, 2.85, 12.85, 3.35],
			["safe", 15.6, 0.4, 16.3, 1.0], ["prop", 9.75, 0.35, 11.15, 0.83, {"model": "vl_cabinet_0"}], ["plant", 16.0, 6.2, 16.6, 6.8],
			# Le dressing et la baignoire.
			["prop", 17.7, 0.5, 19.4, 1.44, {"model": "vl_bath_0"}], ["prop", 20.6, 0.35, 21.9, 0.89, {"model": "vl_dresser_0"}],
			["wardrobe", 23.0, 0.35, 24.2, 0.95], ["plant", 24.9, 0.45, 25.5, 1.05], ["rug", 20.2, 2.4, 23.6, 5.2],
			# Le salon.
			["prop", 0.35, 12.6, 1.05, 14.5, {"model": "vl_fireplace_0", "rot": 0.0}], ["sofa", 4.6, 12.6, 5.5, 14.6, {"face": [-1, 0]}],
			["rug", 1.7, 12.2, 4.3, 15.0], ["prop", 6.4, 15.7, 7.95, 18.1, {"model": "vl_piano_0"}],
			["prop", 0.9, 10.05, 2.3, 10.53, {"model": "vl_cabinet_0"}], ["plant", 0.5, 17.9, 1.1, 18.5], ["prop", 7.0, 10.05, 8.3, 10.59, {"model": "vl_dresser_0"}],
			# La salle à manger et la cuisine.
			["prop", 19.9, 11.6, 22.2, 13.9, {"model": "vl_dining_0"}], ["prop", 17.1, 10.05, 18.4, 10.59, {"model": "vl_dresser_0"}],
			["prop", 23.6, 10.05, 25.0, 10.53, {"model": "vl_cabinet_0"}], ["prop", 19.6, 16.4, 21.8, 17.4, {"model": "vl_island_0"}],
			["kitchen", 25.05, 15.4, 25.7, 17.8, {"face": [-1, 0]}], ["fridge", 25.0, 13.9, 25.7, 14.9],
			# L'entrée.
			["prop", 9.65, 16.4, 10.2, 17.7, {"model": "vl_dresser_0", "rot": 0.0}], ["plant", 9.8, 10.2, 10.4, 10.8], ["plant", 15.6, 10.2, 16.2, 10.8],
			["rug", 11.6, 13.4, 14.4, 16.6],
		],
		"spots": {
			"keypad": [15.3, 17.6], "beds": [[1.7, 0.45, 3.3, 2.6], [4.9, 0.45, 6.5, 2.6]], "phone": [7.0, 5.6], "water": [24.4, 14.6], "safe": [15.95, 1.7], "painting": [13.0, 0.32], "bare": [[13.0, 0.95]],
			"creaks": [[7.1, 6.3], [4.8, 8.5], [13.0, 6.2], [19.5, 7.9], [7.6, 13.9]],
			"round": [[13.0, 8.5, 1.0], [5.0, 8.5, 0.5], [4.8, 11.2, 4.0], [4.8, 8.6, 0.0], [21.0, 8.6, 0.5], [21.0, 10.9, 4.0], [21.0, 8.6, 0.0]],
			# [objet, u, v, hauteur au-dessus du sol, valeur mini, maxi].
			"loot": [["lo_necklace_0", 4.1, 0.6, 0.56, 420, 640], ["lo_jewels_0", 0.6, 4.6, 0.89, 380, 560], ["lo_jewels_0", 21.0, 0.6, 0.89, 260, 420],
				["lo_vase_0", 7.4, 10.3, 0.89, 200, 340], ["lo_candles_0", 0.72, 13.1, 1.24, 220, 360], ["lo_silver_0", 17.5, 10.3, 0.89, 300, 460],
				["lo_bust_0", 12.4, 0.6, 0.89, 280, 460], ["lo_silver_0", 21.05, 13.1, 0.8, 260, 400], ["lo_candles_0", 9.92, 16.8, 0.89, 160, 260]],
		},
	},
	# Une villa moderne : un immense salon ouvert, trois pièces au fond, la salle à manger à l'est.
	"villa_b": {
		"w": 28.0, "h": 18.0, "door_at": 0.3, "door_width": 1.6, "height": 4.0,
		"furniture": [
			["wall", 0.3, 6.4, 4.0, 6.7], ["wall", 5.4, 6.4, 13.3, 6.7], ["wall", 14.7, 6.4, 22.0, 6.7], ["wall", 23.4, 6.4, 27.7, 6.7],
			["wall", 9.0, 0.3, 9.3, 6.4], ["wall", 18.7, 0.3, 19.0, 6.4], ["wall", 18.7, 6.7, 19.0, 9.4], ["wall", 18.7, 12.4, 19.0, 17.7],
			# La salle de bains.
			["prop", 1.0, 0.5, 2.7, 1.44, {"model": "vl_bath_0"}], ["prop", 4.2, 0.35, 5.5, 0.89, {"model": "vl_dresser_0"}], ["wardrobe", 6.9, 0.35, 8.1, 0.95], ["plant", 0.5, 5.4, 1.1, 6.0],
			# La chambre.
			["bed", 13.2, 0.45, 14.8, 2.6], ["prop", 12.3, 0.4, 12.8, 0.84, {"model": "vl_nightstand_0"}], ["prop", 15.2, 0.4, 15.7, 0.84, {"model": "vl_nightstand_0"}],
			["wardrobe", 17.0, 0.35, 18.2, 0.95], ["prop", 9.65, 0.35, 10.95, 0.89, {"model": "vl_dresser_0"}], ["rug", 11.6, 3.2, 16.4, 5.4],
			# Le bureau.
			["prop", 21.4, 0.35, 23.6, 0.85, {"model": "vl_dresser_0"}], ["desk", 21.6, 3.2, 23.6, 3.9], ["hl_chair", 22.35, 2.45, 22.85, 2.95],
			["safe", 26.6, 0.4, 27.3, 1.0], ["prop", 19.4, 0.35, 20.8, 0.83, {"model": "vl_cabinet_0"}], ["plant", 27.0, 5.6, 27.6, 6.2],
			# Le grand salon.
			["prop", 0.35, 9.6, 1.05, 11.5, {"model": "vl_fireplace_0", "rot": 0.0}], ["sofa", 4.4, 9.6, 5.3, 11.6, {"face": [-1, 0]}], ["rug", 1.6, 9.0, 4.2, 12.2],
			["prop", 13.2, 12.6, 14.75, 15.0, {"model": "vl_piano_0"}], ["prop", 9.6, 6.75, 11.0, 7.23, {"model": "vl_cabinet_0"}],
			["prop", 6.4, 6.75, 7.7, 7.29, {"model": "vl_dresser_0"}], ["prop", 16.2, 6.75, 17.5, 7.29, {"model": "vl_dresser_0"}],
			["plant", 17.8, 16.9, 18.4, 17.5], ["plant", 0.5, 16.9, 1.1, 17.5], ["prop", 16.6, 14.4, 17.4, 15.2, {"model": "hl_column_0"}], ["prop", 11.2, 9.8, 12.0, 10.6, {"model": "hl_column_0"}],
			# La salle à manger.
			["prop", 21.8, 9.4, 24.1, 11.7, {"model": "vl_dining_0"}], ["prop", 26.9, 9.0, 27.44, 10.3, {"model": "vl_dresser_0", "rot": 180.0}],
			["prop", 21.6, 14.8, 23.8, 15.8, {"model": "vl_island_0"}], ["kitchen", 27.05, 13.6, 27.7, 16.0, {"face": [-1, 0]}], ["fridge", 27.0, 12.0, 27.7, 13.0],
		],
		"spots": {
			"keypad": [10.7, 16.6], "beds": [[13.2, 0.45, 14.8, 2.6]], "phone": [16.6, 4.4], "water": [26.4, 12.6], "safe": [26.95, 1.7], "painting": [22.5, 0.32], "bare": [[22.5, 0.95]],
			"creaks": [[14.0, 5.7], [14.0, 8.4], [22.7, 7.6], [4.7, 5.6], [18.9, 10.9]],
			"round": [[8.4, 14.6, 1.0], [3.0, 13.4, 3.0], [8.6, 8.6, 2.0], [15.0, 10.6, 1.5], [20.2, 10.9, 0.0], [23.0, 13.2, 4.0], [22.7, 8.0, 0.5], [22.7, 5.4, 3.0], [20.2, 10.6, 0.0], [15.0, 11.4, 0.0]],
			"loot": [["lo_necklace_0", 15.45, 0.6, 0.56, 480, 720], ["lo_jewels_0", 10.3, 0.6, 0.89, 380, 560], ["lo_jewels_0", 4.85, 0.6, 0.89, 260, 420],
				["lo_vase_0", 7.05, 7.0, 0.89, 240, 380], ["lo_bust_0", 16.85, 7.0, 0.89, 320, 520], ["lo_candles_0", 0.72, 10.1, 1.24, 220, 360],
				["lo_silver_0", 27.17, 9.6, 0.89, 320, 480], ["lo_silver_0", 22.95, 10.9, 0.8, 260, 400], ["lo_vase_0", 21.9, 0.6, 0.86, 260, 420]],
		},
	},
}


static func interiors_for(district: String) -> Array:
	var out := []
	for id: String in SHELLS:
		if SHELLS[id].district == district:
			out.append(shell(id))
	return out


## La façade, dans sa rue.
static func shell(id: String) -> Dictionary:
	var k: Dictionary = SHELLS[id]
	var x: float = snappedf(float(k.door[0]) - float(k.w) * float(k.door_at), 0.01)
	var y: float = snappedf(float(k.door[1]) - float(k.h), 0.01)
	var dw: float = k.get("door_width", 1.3)
	var dx: float = x + float(k.w) * float(k.door_at)
	var out := {
		"id": id, "name": k.name, "shell": true, "hall": id,
		"x": x, "y": y, "w": k.w, "h": k.h, "height": k.height, "color": k.color, "roof_color": k.roof_color,
		"door": {"side": "s", "at": k.door_at, "width": dw}, "hours": k.get("hours", []),
		"furniture": [{"kind": "gate", "x": snappedf(dx - dw / 2.0, 0.01), "y": snappedf(y + float(k.h) - 0.3, 0.01), "w": dw, "h": 0.3}],
	}
	if out.hours.is_empty():
		out.erase("hours")
	for key: String in ["sign", "facade"]:
		if k.has(key):
			out[key] = k[key]
	if k.get("facade", "") == "villa":
		out.wood_door = true
	if k.get("free", false):
		out.on_square = true
	return out


## La salle derrière la façade s, posée au point at.
static func hall(s: Dictionary, at: Vector2) -> Dictionary:
	var k: Dictionary = SHELLS[String(s.hall)]
	var plan: Dictionary = HALLS[String(k.plan)]
	var w: float = plan.w
	var flip := w if k.get("flip", false) else 0.0
	var dw: float = plan.door_width
	var door_at: float = 1.0 - float(plan.door_at) if flip > 0.0 else float(plan.door_at)
	var furniture: Array = load("res://data/halls.gd").furniture(plan.furniture, at, flip)
	furniture.append({"kind": "exit", "x": at.x + w * door_at - dw / 2.0, "y": at.y + float(plan.h) - 0.3, "w": dw, "h": 0.3})
	var out := {
		"id": s.id, "name": s.name, "hall": s.hall, "x": at.x, "y": at.y, "w": w, "h": plan.h, "height": plan.height,
		"color": s.color, "roof_color": s.roof_color, "door": {"side": "s", "at": door_at, "width": dw}, "furniture": furniture,
		"spots": spots(plan.get("spots", {}), flip), "plan": k.plan,
	}
	for key: String in ["hours", "sign", "wood_door"]:
		if s.has(key):
			out[key] = s[key]
	if plan.has("keeper"):
		out.keeper = (plan.keeper as Dictionary).duplicate(true)
		out.keeper.x = at.x + (w - float(plan.keeper.at[0]) if flip > 0.0 else float(plan.keeper.at[0]))
		out.keeper.y = at.y + float(plan.keeper.at[1])
	return out


## Les points nommés d'un plan, retournés avec lui (rectangles de quatre nombres : lits).
static func spots(list: Dictionary, flip: float) -> Dictionary:
	var out := {}
	for key: String in list:
		out[key] = _turned(list[key], flip, key)
	return out


static func _turned(v: Variant, flip: float, key: String) -> Variant:
	if flip <= 0.0 or not v is Array or (v as Array).is_empty():
		return v
	var a: Array = v
	if a[0] is Array:
		return a.map(func(q: Variant) -> Variant: return _turned(q, flip, key))
	var b := a.duplicate()
	if b[0] is String:
		b[1] = flip - float(b[1])
	elif key == "beds":
		b[0] = flip - float(a[2])
		b[2] = flip - float(a[0])
	else:
		b[0] = flip - float(b[0])
	return b
