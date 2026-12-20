## PORT-MIRABELLE — la ville entière, assemblée à partir de ses quartiers (data/zones/).
##
## Chaque quartier est écrit dans les coordonnées de la ville. Le premier (le Vieux-Carillon)
## porte ce qui est unique : point de départ, dispensaire, commissariat, garage, police.
## Les autres ajoutent leurs rues, maisons, commerces, chemins, circulation et contacts.
## Pour ajouter un quartier : un fichier dans data/zones/, puis une ligne dans DISTRICTS.

const DISTRICTS := [
	preload("res://data/zones/carillon.gd"),
	preload("res://data/zones/quais.gd"),
	preload("res://data/zones/biscuit.gd"),
	preload("res://data/zones/plage.gd"),
]

## Listes mises bout à bout d'un quartier à l'autre.
const LISTS := ["ground", "roads", "buildings", "interiors", "props", "vehicles", "walk_links", "gangs", "rentals"]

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
	var width := 0.0
	var height := 0.0
	for script in DISTRICTS:
		var z: Dictionary = script.ZONE.duplicate(true)
		for key in LISTS:
			city[key].append_array(z.get(key, []))
		city.walk_nodes.merge(z.get("walk_nodes", {}))
		var area: Dictionary = z.area
		city.districts.append({"id": z.id, "name": z.name, "x": area.x, "y": area.y, "w": area.w, "h": area.h})
		width = maxf(width, area.x + area.w)
		height = maxf(height, area.y + area.h)
		var t: Dictionary = z.get("traffic", {})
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
