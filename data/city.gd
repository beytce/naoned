## PORT-MIRABELLE — la ville entière, assemblée à partir de ses quartiers (data/zones/).
##
## Chaque quartier est écrit dans les coordonnées de la ville. Le premier (le Vieux-Carillon)
## porte ce qui est unique : point de départ, dispensaire, commissariat, garage, police.
## Les autres ajoutent leurs rues, maisons, commerces, chemins, circulation et contacts.
## Pour ajouter un quartier : un fichier dans data/zones/, puis une ligne dans DISTRICTS.
##
## Deux façons d'écrire un quartier :
##   - format 1 (ancien) : rues droites en rectangles, sol plat (plus aucun quartier ne l'utilise,
##     le code le lit encore) ;
##   - format 2 (tous les quartiers) : carrefours et rues en courbes, relief, eau ; les maisons,
##     réverbères, arbres et chemins des passants sont générés le long des rues (scripts/world/city_gen.gd).

const DISTRICTS := [
	preload("res://data/zones/carillon.gd"),
	preload("res://data/zones/quais.gd"),
	preload("res://data/zones/biscuit.gd"),
	preload("res://data/zones/plage.gd"),
	preload("res://data/zones/pralines.gd"),
]

## Listes mises bout à bout d'un quartier à l'autre.
const LISTS := ["ground", "roads", "buildings", "interiors", "props", "vehicles", "walk_links", "gangs", "rentals", "streets", "landuse", "reserve"]
## Parties du relief mises bout à bout.
const RELIEF := ["hills", "water", "flats"]

static var MAP: Dictionary = build()


static func build() -> Dictionary:
	var first: Dictionary = DISTRICTS[0].ZONE
	var city: Dictionary = first.duplicate(true)
	city.id = "port-mirabelle"
	city.name = "Port-Mirabelle"
	city.districts = []
	var rings := []
	var mixes := []
	var cars := 0
	var npc_count := 0
	city.jobs = {"contacts": [], "drops": []}
	for key in LISTS:
		city[key] = []
	city.walk_nodes = {}
	city.street_nodes = {}
	city.relief = {}
	for key in RELIEF:
		city.relief[key] = []
	var loops := []
	var curved := Rect2()
	var width := 0.0
	var height := 0.0
	for script in DISTRICTS:
		var z: Dictionary = script.ZONE.duplicate(true)
		for key in LISTS:
			city[key].append_array(z.get(key, []))
		city.walk_nodes.merge(z.get("walk_nodes", {}))
		city.street_nodes.merge(z.get("street_nodes", {}))
		for key in RELIEF:
			city.relief[key].append_array(z.get("relief", {}).get(key, []))
		var area: Dictionary = z.area
		var format := 2 if z.has("streets") else 1
		city.districts.append({"id": z.id, "name": z.name, "x": area.x, "y": area.y, "w": area.w, "h": area.h,
			"format": format, "style": z.get("style", "")})
		if format == 2:
			var r := Rect2(area.x, area.y, area.w, area.h)
			curved = r if curved.size == Vector2.ZERO else curved.merge(r)
		width = maxf(width, area.x + area.w)
		height = maxf(height, area.y + area.h)
		var t: Dictionary = z.get("traffic", {})
		for lp: Dictionary in t.get("loops", []):
			loops.append(lp)
		if t.has("ring"):
			rings.append(t.ring)
			mixes.append(t.get("mix", {}))
			cars += int(t.get("cars", 0))
		npc_count += int(z.get("npc_count", 0))
		var j: Dictionary = z.get("jobs", {})
		city.jobs.contacts.append_array(j.get("contacts", []))
		city.jobs.drops.append_array(j.get("drops", []))
	city.width = width
	city.height = height
	if curved.size != Vector2.ZERO:
		city.relief.bounds = [curved.position.x, curved.position.y, curved.size.x, curved.size.y]
	city = CityGen.prepare(city)
	# Boucles de circulation des quartiers en courbes : une suite de carrefours.
	for lp: Dictionary in loops:
		rings.append((city.net as StreetNet).loop_path(lp.nodes))
		mixes.append(lp.get("mix", {}))
		cars += int(lp.get("cars", 0))
	if not city.has("traffic"):
		city.traffic = {}
	city.traffic.erase("loops")
	city.traffic.rings = rings
	# Mélange de modèles de chaque boucle (vide = mélange par défaut, data/vehicles.gd).
	city.traffic.mixes = mixes
	city.traffic.erase("ring")
	city.traffic.cars = cars
	city.npc_count = npc_count
	return city


## Le quartier où se trouve un point ("" hors de la ville).
static func district_at(map: Dictionary, p: Vector2) -> String:
	for d in map.get("districts", []):
		if Rect2(d.x, d.y, d.w, d.h).has_point(p):
			return d.name
	return ""
