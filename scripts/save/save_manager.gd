class_name SaveManager
extends RefCounted
## Sauvegarde locale versionnée (un fichier JSON ; dans le navigateur, Godot le range dans IndexedDB).
## Un changement de format doit savoir relire les anciennes parties : on garde "version".

## 1 : étape 1 (une seule voiture garée). 2 : état des voitures, voitures volées puis laissées.
## 3 : santé, argent, armes et munitions du joueur.
const VERSION := 18
const ENCOUNTERS := preload("res://data/encounters.gd")
const STRANGERS := preload("res://data/strangers.gd")
const RACES := preload("res://data/races.gd")
const HEISTS := preload("res://data/heists.gd")
const VEHICLES := preload("res://data/vehicles.gd")
const RULES := preload("res://data/rules.gd")
const WEAPONS := preload("res://data/weapons.gd").WEAPONS
const CLOTHES := preload("res://data/clothes.gd")
const SALON := preload("res://data/salon.gd")
const DEFAULT_PATH := "user://save.json"

var path: String


func _init(file_path := DEFAULT_PATH) -> void:
	path = file_path


## Vérifie qu'une sauvegarde lue est exploitable ; renvoie {} sinon.
static func parse(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data = json.data
	if not data is Dictionary:
		return {}
	var version := int(data.get("version", -1))
	if version < 1 or version > VERSION or not data.get("zone") is String:
		return {}
	var p = data.get("player")
	if not p is Dictionary or not _nums(p, ["x", "y", "facing"]):
		return {}
	if not data.get("vehicles") is Array:
		return {}
	var driving: String = data.driving if data.get("driving") is String else ""
	var vehicles: Array = []
	for v in data.vehicles:
		if not (v is Dictionary and v.get("id") is String and _nums(v, ["x", "y", "heading"])):
			continue
		# Version 1 : la Bulle a changé de place (la rue est maintenant à la circulation).
		# On ne garde sa position que si le joueur était au volant.
		if version == 1 and v.id != driving:
			continue
		# « home » (étape 19) : la voiture gardée sur la place du studio.
		var kind: String = v.kind if v.get("kind") in ["zone", "extra", "home"] else "zone"
		vehicles.append({
			"id": v.id, "kind": kind,
			"name": v.name if v.get("name") is String else "la voiture",
			"color": v.color if v.get("color") is String and Color.html_is_valid(v.color) else "#ffd66e",
			"x": float(v.x), "y": float(v.y), "heading": float(v.heading),
			"health": clampf(float(v.health), 0.0, 100.0) if _nums(v, ["health"]) else 100.0,
			# Modèle (police, berline, vélo…) : champ facultatif, les anciennes parties ne l'ont pas
			# (elles n'avaient que des citadines et des voitures de police).
			"style": v.style if v.get("style") is String and VEHICLES.STYLES.has(v.style) else "",
		})
	# Version 8 : le Vieux-Carillon et les Quais sont redessinés (rues courbes, collines) : une
	# ancienne position peut tomber dans une maison ou dans l'eau. On repart du point de départ,
	# les voitures reprennent leur place ; l'argent, les armes et le reste sont gardés.
	# Version 9 : la ville passe à taille réelle (tout est trois fois plus grand) : même chose.
	var map_moved := version < 9
	if map_moved:
		vehicles = []
		driving = ""
	return {
		"version": VERSION,
		"map_moved": map_moved,
		"saved_at": float(data.get("saved_at", 0)),
		"zone": data.zone,
		"player": _player(p, version),
		"driving": driving,
		"vehicles": vehicles,
		# Version 4 : caisses braquées encore vides (id du commerce → secondes restantes).
		"shops_empty": _shops(data.get("shops_empty")),
		# Version 5 : attente avant que le garage clandestin reprenne une voiture (secondes).
		"garage_wait": clampf(float(data.garage_wait), 0.0, 3600.0) if _nums(data, ["garage_wait"]) else 0.0,
		# Version 6 : attente avant qu'un contact repropose un petit boulot (id → secondes).
		"jobs_wait": _waits(data.get("jobs_wait"), 600.0),
		# Version 7 : l'heure qu'il est dans la ville (les anciennes parties reprennent le matin).
		"hour": fposmod(float(data.hour), 24.0) if _nums(data, ["hour"]) else RULES.START_HOUR,
		# Version 10 : armes confisquées à la consigne du commissariat (rachetables un temps).
		"impound": _impound(data.get("impound")),
		# Version 11 : casses (vitrines et coffres vides : id → secondes).
		"heists_wait": _waits(data.get("heists_wait"), RULES.HEIST_COOLDOWN),
		# Version 17 : repérages, coups de pouce achetés et coups réussis.
		"heists": _heists(data.get("heists")),
		# Version 12 : la météo (les anciennes parties repartent au beau temps).
		"weather": _weather(data.get("weather")),
		# Version 13 : le studio (acheté ou non, coffre-fort).
		"home": _home(data.get("home")),
		# Version 14 : chênes truffiers déjà fouillés cette nuit.
		"truffles_dug": (data.truffles_dug as Array).filter(func(i): return (i is float or i is int) and i >= 0 and i < 200).map(func(i): return int(i)) if data.get("truffles_dug") is Array else [],
		# Version 14 : missions faites, numéros du téléphone, messages, réputation auprès des bandes.
		"missions": _missions(data.get("missions")),
		"rep": _rep(data.get("rep")),
		# Version 16 : commerces, voitures à soi.
		"fortune": _fortune(data.get("fortune")),
		# Version 18 : rencontres de rue (aides rendues) et histoires des inconnus.
		"street": _street(data.get("street")),
		"strangers": _strangers(data.get("strangers")),
		"races": _races(data.get("races")),
		"coups": _coups(data.get("coups")),
	}


## Nouveaux coups (étape 41) : distributeurs arrachés (secondes avant le suivant), fourgon, gains.
static func _coups(raw) -> Dictionary:
	var out := {"atm": {}, "convoy": {"wait": 0.0, "known": false}, "villas": {}, "gains": {}}
	if not raw is Dictionary:
		return out
	for key in ["atm", "gains"]:
		if raw.get(key) is Dictionary:
			for id in raw[key]:
				if id is String and (raw[key][id] is float or raw[key][id] is int):
					out[key][id] = clampi(int(raw[key][id]), 0, 99999999 if key == "gains" else 6000)
	if raw.get("convoy") is Dictionary:
		var w = raw.convoy.get("wait", 0.0)
		out.convoy = {"wait": clampf(float(w), 0.0, 6000.0) if w is float or w is int else 0.0, "known": raw.convoy.get("known") == true}
	if raw.get("villas") is Dictionary:
		for id in raw.villas:
			var v = raw.villas[id]
			if id is String and v is Dictionary:
				var w = v.get("wait", 0.0)
				var gain = v.get("gain", 0)
				out.villas[id] = {"wait": clampf(float(w), 0.0, 9000.0) if w is float or w is int else 0.0, "known": v.get("known") == true,
					"gain": clampi(int(gain), 0, 99999999) if gain is float or gain is int else 0}
	return out


static func _street(raw) -> Dictionary:
	var out := {"good": {}, "recent": []}
	if raw is Dictionary:
		if raw.get("good") is Dictionary:
			for id in raw.good:
				if id is String and (raw.good[id] is float or raw.good[id] is int):
					out.good[id] = clampi(int(raw.good[id]), 0, 9999)
		if raw.get("recent") is Array:
			out.recent = (raw.recent as Array).filter(func(i): return i is String and ENCOUNTERS.LIST.has(i)).slice(0, ENCOUNTERS.MEMORY)
	return out


## Palmarès des courses : {best: {id: [place, temps, tour, victoires]}, rally: [place, temps], duels: [gagnés, perdus]}.
static func _races(raw) -> Dictionary:
	var out := {"best": {}, "rally": [0, 0.0], "duels": [0, 0]}
	if not raw is Dictionary:
		return out
	var pair := func(key: String) -> void:
		var a: Variant = raw.get(key)
		if a is Array and a.size() == 2 and a.all(func(n) -> bool: return (n is float or n is int) and float(n) >= 0.0 and float(n) < 1e6):
			out[key] = [int(a[0]), float(a[1]) if key == "rally" else int(a[1])]
	pair.call("rally")
	pair.call("duels")
	if raw.get("best") is Dictionary:
		for id in raw.best:
			var b: Variant = raw.best[id]
			if RACES.RACES.has(id) and b is Array and b.size() == 4 and b.all(func(n) -> bool: return (n is float or n is int) and float(n) >= 0.0 and float(n) < 1e6):
				out.best[id] = [int(b[0]), float(b[1]), float(b[2]), int(b[3])]
	return out


static func _strangers(raw) -> Dictionary:
	var out := {"steps": {}, "met": []}
	if raw is Dictionary:
		if raw.get("steps") is Dictionary:
			for id in raw.steps:
				if STRANGERS.WHO.has(id) and (raw.steps[id] is float or raw.steps[id] is int):
					out.steps[id] = clampi(int(raw.steps[id]), 0, (STRANGERS.WHO[id].chapters as Array).size())
		if raw.get("met") is Array:
			out.met = (raw.met as Array).filter(func(i): return i is String and STRANGERS.WHO.has(i))
	return out


## {known: {id: [faits]}, tips: {id: [tuyaux]}, done: {id: nombre}} : on ne garde que ce que le jeu connaît.
static func _heists(raw) -> Dictionary:
	var out := {"known": {}, "tips": {}, "done": {}}
	if not raw is Dictionary:
		return out
	# (« ways » : les façons de passer sans bruit des grandes banques, étape 41.)
	var facts := (HEISTS.FACTS as Dictionary).duplicate()
	facts.merge(HEISTS.WAYS)
	for pair: Array in [["known", facts], ["tips", HEISTS.TIPS]]:
		if raw.get(pair[0]) is Dictionary:
			for id in raw[pair[0]]:
				if HEISTS.SITES.has(id) and raw[pair[0]][id] is Array:
					out[pair[0]][id] = (raw[pair[0]][id] as Array).filter(func(k): return k is String and pair[1].has(k))
	if raw.get("done") is Dictionary:
		for id in raw.done:
			if HEISTS.SITES.has(id) and (raw.done[id] is float or raw.done[id] is int):
				out.done[id] = clampi(int(raw.done[id]), 0, 9999)
	return out


static func _missions(raw) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var out := {"done": [], "phone": [], "messages": []}
	for k in ["done", "phone"]:
		if raw.get(k) is Array:
			for id in raw[k]:
				if id is String:
					out[k].append(id)
	if raw.get("messages") is Array:
		for m in raw.messages:
			if m is Dictionary and m.get("from") is String and m.get("text") is String:
				out.messages.append({"from": m.from, "text": m.text})
	return out


static func _rep(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if (raw[id] is float or raw[id] is int) and is_finite(float(raw[id])):
				out[String(id)] = clampi(int(raw[id]), -100, 100)
	return out


## Le studio : {owned, stash: {weapons: {id: balles}, loot, gold_piles}} ; {} si absent.
static func _home(raw) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var weapons := {}
	var st = raw.get("stash", {})
	if not st is Dictionary:
		st = {}
	if st.get("weapons") is Dictionary:
		for k in st.weapons:
			if k is String and WEAPONS.has(k) and k != "fists" and (st.weapons[k] is float or st.weapons[k] is int):
				weapons[k] = maxi(0, int(st.weapons[k]))
	var loot := {"jewels": 0, "cash": 0, "gold": 0}
	if st.get("loot") is Dictionary:
		for k in loot:
			if st.loot.get(k) is float or st.loot.get(k) is int:
				loot[k] = clampi(int(st.loot[k]), 0, 10000000)
	return {"owned": raw.get("owned") == true,
		"stash": {"weapons": weapons, "loot": loot, "gold_piles": clampi(int(st.gold_piles), 0, 500) if _nums(st, ["gold_piles"]) else 0,
			"dirty": maxi(0, int(st.dirty)) if _nums(st, ["dirty"]) else 0}}


## Météo : {kind, clouds, rain, wind, wet, left} ; {} si absente ou illisible.
static func _weather(raw) -> Dictionary:
	if not raw is Dictionary or not _nums(raw, ["clouds", "rain", "wind", "wet", "left"]):
		return {}
	var k := String(raw.get("kind", "clear"))
	if not k in ["clear", "cloudy", "rain", "storm"]:
		return {}
	return {"kind": k, "clouds": clampf(float(raw.clouds), 0.0, 1.0), "rain": clampf(float(raw.rain), 0.0, 1.0),
		"wind": clampf(float(raw.wind), 0.0, 1.0), "wet": clampf(float(raw.wet), 0.0, 1.0),
		"left": clampf(float(raw.left), 1.0, 3600.0)}


## La consigne : {weapons: [id], ammo: {id: balles}, time: secondes restantes} ; {} si vide.
static func _impound(raw) -> Dictionary:
	if not raw is Dictionary or not _nums(raw, ["time"]) or not raw.get("weapons") is Array:
		return {}
	var weapons := []
	for w in raw.weapons:
		if w is String and WEAPONS.has(w) and w != "fists" and not weapons.has(w):
			weapons.append(w)
	if weapons.is_empty():
		return {}
	var ammo := {}
	if raw.get("ammo") is Dictionary:
		for k in raw.ammo:
			if weapons.has(k) and (raw.ammo[k] is float or raw.ammo[k] is int):
				ammo[k] = maxi(0, int(raw.ammo[k]))
	return {"weapons": weapons, "ammo": ammo, "time": clampf(float(raw.time), 0.0, RULES.IMPOUND_TIME)}


## Apparence du joueur (version 10) : seulement des clés connues, des couleurs valides.
const LOOK_COLORS := ["skin", "shirt", "pants", "hair", "coat", "tie", "shoes", "backpack", "bag", "mask_color",
	"cap", "band", "under", "iris", "beard_color"]
## Sac à dos des tenues de départ d'avant : retiré (demande du porteur) ; un sac acheté reste.
const OLD_BAGS := ["#f0805c", "#ff8f7a"]
const LOOK_MASKS := ["balaclava", "bandana", "carnival"]
const LOOK_HATS := ["cap", "beret", "beanie", "sunhat", "scarf"]
const LOOK_OUTFITS := ["tee", "hoodie", "coat", "dress", "suit", "shirt", "jacket", "vest", "overalls", "tank"]
## Choix parmi une liste (étape 20) : coupe du pantalon, chaussures, lunettes, motif du maillot.
const LOOK_CHOICES := {"legs": ["pants", "cuff", "wide", "shorts"], "footwear": ["sneaker", "dress", "boot", "sandal", "flat"],
	"glasses": ["round", "square", "shades"], "under_pattern": ["stripe"]}
## Tenue de départ d'avant l'étape 20 : qui la portait encore reçoit la nouvelle.
const OLD_LOOK := {"shirt": "#5ec4b6", "pants": "#4b5a86", "hair_style": "short", "backpack": "#ff8f7a"}
## Celle du premier essai de l'étape 21 (débardeur, proportions réalistes), abandonnée à la demande du porteur.
const OLD_LOOK_21 := {"outfit": "tank", "shirt": "#e4ded0", "pants": "#33466a", "hair_style": "short", "shoes": "#6a4a32"}
## Traits qu'on ne choisit pas en jeu : ceux des anciens héros laissent la place aux nouveaux.
const OLD_TRAITS := {"skin": ["#f0bd94", "#f6c8a4", "#dba47c"], "hair": ["#7a4527", "#5a3a2a", "#5a3c28"], "iris": ["#6b8f3a"]}


## Étape 40, le nouveau héros : dans une partie d'avant (sans « neck »), qui portait encore la tenue de départ ou
## le visage de départ reçoit les nouveaux ; ce qu'on avait acheté ou choisi reste.
const OLD_OUTFIT_40 := {"outfit": "jacket", "coat": "#2fae9f", "pants": "#4668a6", "shoes": "#d2473a", "legs": "cuff"}
const OLD_FACE_40 := {"head": "h", "eyes": "grown", "brows": "grown", "mouth": "smirk", "skin": "#e9b48b", "iris": "#5f7f94",
	"beard": "stubble", "hair": "#63402a", "hair_base": "short"}


static func _renewed(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	if out.has("neck"):
		return out
	if OLD_OUTFIT_40.keys().all(func(k): return out.get(k) == OLD_OUTFIT_40[k]):
		for k: String in OLD_OUTFIT_40:
			out[k] = Player.LOOK[k]
		out.under = Player.LOOK.under
	if OLD_FACE_40.keys().all(func(k): return out.get(k) == OLD_FACE_40[k]) and out.get("body", "m") == "m":
		for k: String in OLD_FACE_40:
			if Player.LOOK.has(k):
				out[k] = Player.LOOK[k]
			else:
				out.erase(k)
		if out.get("hair_style") == OLD_FACE_40.hair_base:
			out.hair_style = Player.LOOK.hair_style
	return out


## (La version 14 a existé en trois variantes, faites en parallèle : seule celle du coiffeur note le visage.)
static func _look(raw, version := 13) -> Dictionary:
	var out: Dictionary = Player.LOOK.duplicate(true)
	var faced: bool = raw is Dictionary and (version >= 15 or version == 14 and raw.has("head"))
	if not raw is Dictionary or not faced and (not raw.has("outfit") and OLD_LOOK.keys().all(func(k): return raw.get(k) == OLD_LOOK[k]) \
			or OLD_LOOK_21.keys().all(func(k): return raw.get(k) == OLD_LOOK_21[k])):
		# Le masque ne se perd pas en route.
		if raw is Dictionary and raw.get("mask") in LOOK_MASKS:
			out.mask = raw.mask
			if raw.get("mask_color") is String and Color.html_is_valid(raw.mask_color):
				out.mask_color = raw.mask_color
		return out
	raw = _renewed(raw)
	# Le foulard : enlevé, il le reste.
	if raw.get("neck") is String and (raw.neck == "" or Color.html_is_valid(raw.neck)):
		out.neck = raw.neck
	# Une tenue enregistrée remplace celle de départ (blouson compris) ; le visage reste.
	for k in ["outfit", "legs", "footwear"]:
		out.erase(k)
	for k in LOOK_COLORS:
		if not faced and raw.get(k) is String and (raw[k] in OLD_TRAITS.get(k, []) or (k == "backpack" and raw[k] in OLD_BAGS)):
			continue
		if raw.get(k) is String and Color.html_is_valid(raw[k]):
			out[k] = raw[k]
		elif not raw.has(k) and k in ["coat", "tie", "backpack", "bag", "mask_color", "cap", "band"]:
			out.erase(k)
	var cuts := SALON.ids("hair")
	if raw.get("hair_style") in LOOK_HATS or raw.get("hair_style") in cuts:
		out.hair_style = raw.hair_style
	if raw.get("hair_base") in cuts:
		out.hair_base = raw.hair_base
	if not faced:
		# Pas encore de coiffeur à cette époque : c'était la coupe de départ.
		for k in ["hair_style", "hair_base"]:
			if out.get(k) == "short":
				out[k] = Player.LOOK[k]
	if raw.get("outfit") in LOOK_OUTFITS:
		out.outfit = raw.outfit
	if raw.get("glasses") is bool and raw.glasses:
		out.glasses = true
	for k: String in LOOK_CHOICES:
		if raw.get(k) in LOOK_CHOICES[k]:
			out[k] = raw[k]
	# Version 15 : le visage se choisit, la barbe se rase.
	if faced:
		for k: String in ["head", "eyes", "brows", "mouth", "body", "beard"]:
			if raw.get(k) in SALON.ids(k):
				out[k] = raw[k]
		if not raw.has("beard"):
			out.erase("beard")
		if raw.get("hat_hair") == "long":
			out.hat_hair = "long"
	if raw.get("mask") in LOOK_MASKS:
		out.mask = raw.mask
		if not out.has("mask_color"):
			out.mask_color = "#2e2f35"
	return out


static func _shops(raw) -> Dictionary:
	return _waits(raw, RULES.ROBBERY_COOLDOWN)


## Un dictionnaire id → secondes, nettoyé (valeurs entre 0 et top).
static func _waits(raw, top: float) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k in raw:
			if k is String and (raw[k] is float or raw[k] is int):
				out[k] = clampf(float(raw[k]), 0.0, top)
	return out


## Le joueur, avec des valeurs par défaut pour ce que les anciennes versions ne savaient pas.
static func _player(p: Dictionary, version: int) -> Dictionary:
	var weapons: Array = ["fists"]
	if p.get("weapons") is Array:
		for w in p.weapons:
			if w is String and WEAPONS.has(w) and not weapons.has(w):
				weapons.append(w)
	var ammo := {}
	if p.get("ammo") is Dictionary:
		for k in p.ammo:
			if WEAPONS.has(k) and (p.ammo[k] is float or p.ammo[k] is int):
				ammo[k] = maxi(0, int(p.ammo[k]))
	var weapon: String = p.weapon if p.get("weapon") is String and weapons.has(p.weapon) else "fists"
	return {
		"x": float(p.x), "y": float(p.y), "facing": float(p.facing),
		"money": maxi(0, int(p.money)) if _nums(p, ["money"]) else RULES.START_MONEY,
		# Version 16 : argent sale. Tout l'argent d'une partie d'avant est propre.
		"dirty": maxi(0, int(p.dirty)) if _nums(p, ["dirty"]) else 0,
		"health": clampf(float(p.health), 1.0, RULES.PLAYER_HEALTH) if _nums(p, ["health"]) else RULES.PLAYER_HEALTH,
		"weapons": weapons, "ammo": ammo, "weapon": weapon,
		"look": _look(p.get("look"), version),
		# Version 11 : butin à revendre, outils du receleur, masque mis.
		"loot": _loot(p.get("loot")),
		"gold_piles": clampi(int(p.gold_piles), 0, 50) if _nums(p, ["gold_piles"]) else 0,
		"tools": (p.tools as Array).filter(func(t): return t is String and RULES.TOOLS.has(t)) if p.get("tools") is Array else [],
		"mask_on": p.get("mask_on") == true,
		# Version 13 : vêtements achetés (garde-robe du studio) : [rayon, modèle, couleur].
		# Version 15 : elle suit le joueur partout ; les parties d'avant reçoivent les affaires de départ.
		"wardrobe": _wardrobe((Player.STARTER if version < 15 else []) + (p.wardrobe if p.get("wardrobe") is Array else [])),
		# Version 14 : truffes en poche (grammes).
		"truffles": clampi(int(p.truffles), 0, 20000) if _nums(p, ["truffles"]) else 0,
	}


static func _wardrobe(raw) -> Array:
	var out := []
	if not raw is Array:
		return out
	for it in raw:
		if not (it is Array and it.size() == 3 and it[0] is String and (it[1] is float or it[1] is int) and (it[2] is float or it[2] is int)):
			continue
		var s: Dictionary = CLOTHES.section(it[0])
		if s.is_empty() or int(it[1]) < 0 or int(it[1]) >= s.models.size():
			continue
		if int(it[2]) < 0 or int(it[2]) >= maxi(1, s.colors.size()):
			continue
		var e := [String(it[0]), int(it[1]), int(it[2])]
		if not out.has(e):
			out.append(e)
	return out


static func _fortune(raw) -> Dictionary:
	var d: Dictionary = raw if raw is Dictionary else {}
	return {"economy": Economy.clean(d.get("economy")), "cars": MyCars.clean(d.get("cars")),
		"told": (d.told as Array).filter(func(t): return t is String) if d.get("told") is Array else []}


static func _loot(raw) -> Dictionary:
	var out := {"jewels": 0, "cash": 0, "gold": 0}
	if raw is Dictionary:
		for k in out:
			if raw.get(k) is float or raw.get(k) is int:
				out[k] = clampi(int(raw[k]), 0, RULES.BIG_BAG_CAP)
	return out


static func _nums(d: Dictionary, keys: Array) -> bool:
	for k in keys:
		var v = d.get(k)
		if not (v is float or v is int) or is_nan(float(v)) or is_inf(float(v)):
			return false
	return true


## Fichier de l'emplacement n (1…3). Le premier garde l'ancien nom : les parties d'avant s'y retrouvent.
static func slot_path(n: int) -> String:
	return DEFAULT_PATH if n <= 1 else "user://save_%d.json" % n


static func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return {}
	return parse(f.get_as_text())


## Relit la partie ; si le fichier est abîmé (coupure pendant l'écriture), la copie de secours.
func load_game() -> Dictionary:
	var data := _read(path)
	if data.is_empty():
		data = _read(path + ".bak")
	return data


## Résumé d'un emplacement pour l'écran titre : {} s'il est vide, sinon {money, hour, saved_at, zone}.
static func summary(file: String) -> Dictionary:
	var d := _read(file)
	if d.is_empty():
		d = _read(file + ".bak")
	if d.is_empty():
		return {}
	var p: Dictionary = d.player
	return {"money": int(p.get("money", 0)), "hour": float(d.get("hour", 9.0)),
		"saved_at": float(d.get("saved_at", 0.0)), "zone": String(d.get("zone", ""))}


## data : {zone, player: {x, y, facing, money, health, weapons, ammo, weapon}, driving,
## vehicles: [{id, kind, name, color, x, y, heading, health, style}], shops_empty: {id: secondes},
## garage_wait: secondes, jobs_wait: {contact: secondes}, hour: heure 0-24}
func write(data: Dictionary) -> void:
	var full := data.duplicate(true)
	full.version = VERSION
	full.saved_at = Time.get_unix_time_from_system()
	# Écriture sûre (étape 20) : d'abord dans un fichier temporaire, puis l'ancienne partie devient
	# la copie de secours et le temporaire prend sa place. Une coupure en pleine écriture ne laisse
	# jamais une partie illisible.
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return # stockage refusé : le jeu continue sans sauvegarder
	f.store_string(JSON.stringify(full))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(tmp, path) != OK:
		# Système de fichiers sans renommage : on écrit directement (la copie de secours existe).
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g:
			g.store_string(JSON.stringify(full))
			g.close()


func clear() -> void:
	for file in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file) if file.begins_with("user://") else file)
