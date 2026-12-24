class_name MyCars
extends RefCounted
## Les voitures du joueur (étape 37) : achetées à la concession, rangées au garage, apportées par un voiturier.
## Une seule est dehors à la fois. Réglages dans data/garage.gd. Logique seule ; le jeu crée les véhicules.

const DATA := preload("res://data/garage.gd")

## [{id, style, color, tune: {partie: niveau}, health, state, x, y, heading}]
## state : "garage" (rangée), "out" (dehors), "pound" (fourrière), "lost" (détruite, à l'assurance).
var list: Array[Dictionary] = []
var _count := 0


func add(style: String, color: String) -> Dictionary:
	_count += 1
	while not find("own_%d" % _count).is_empty():
		_count += 1
	var c := {"id": "own_%d" % _count, "style": style, "color": color, "tune": {}, "health": 100.0, "state": "garage",
		"x": 0.0, "y": 0.0, "heading": 0.0}
	list.append(c)
	return c


## Une voiture déjà dans la rue devient celle-ci (offerte, gagnée) ; celle qui était dehors rentre au garage.
func take_over(c: Dictionary, v: Vehicle) -> void:
	for o in list:
		if o != c and o.state == "out":
			o.state = "garage"
	c.state = "out"
	c.health = v.health
	v.id = c.id
	v.kind = "own"
	v.remove_meta("loan")
	v.tune = c.tune


func find(id: String) -> Dictionary:
	for c in list:
		if c.id == id:
			return c
	return {}


## Celle qui est dehors ({} si aucune).
func out() -> Dictionary:
	for c in list:
		if c.state == "out":
			return c
	return {}


func remove(id: String) -> void:
	list.erase(find(id))


static func name_of(c: Dictionary) -> String:
	var e := DATA.entry(c.style)
	return String(e[1]) if not e.is_empty() else "Ta voiture"


## Ce qu'il faut payer pour l'avoir devant soi.
static func fee(c: Dictionary) -> int:
	match String(c.state):
		"pound": return DATA.fee(c.style, DATA.POUND)
		"lost": return DATA.fee(c.style, DATA.INSURANCE)
	return DATA.DELIVERY


## Définition du véhicule à créer (Vehicle).
static func def_of(c: Dictionary, at: Vector3) -> Dictionary:
	var name := name_of(c)
	return {"id": c.id, "kind": "own", "style": c.style, "color": c.color, "x": at.x, "y": at.y, "heading": rad_to_deg(at.z),
		"name": name.substr(0, 1).to_lower() + name.substr(1), "tune": c.tune}


## Note l'état de la voiture dehors d'après le véhicule (null : disparue, donc perdue).
## Renvoie vrai si elle vient d'être perdue.
func follow(v: Vehicle) -> bool:
	var c := out()
	if c.is_empty():
		return false
	if v == null or v.wrecked:
		c.state = "lost"
		c.health = 100.0
		return true
	c.health = v.health
	c.x = v.pos2.x
	c.y = v.pos2.y
	c.heading = v.heading
	return false


func worth() -> int:
	var sum := 0
	for c in list:
		if c.state != "lost":
			sum += DATA.resale(c.style, c.health)
	return sum


func to_save() -> Array:
	return list.duplicate(true)


func from_save(raw: Array) -> void:
	list.assign(raw.duplicate(true))
	_count = list.size()


static func clean(raw) -> Array:
	var out: Array = []
	var seen := {}
	if not raw is Array:
		return out
	for c in raw:
		if not c is Dictionary or not c.get("id") is String or not c.get("style") is String or DATA.entry(c.style).is_empty() or seen.has(c.id):
			continue
		seen[c.id] = true
		var num := func(k: String, by: float) -> float:
			var v = c.get(k)
			return float(v) if (v is float or v is int) and is_finite(float(v)) else by
		var tune := {}
		if c.get("tune") is Dictionary:
			for part: String in DATA.TUNING:
				var n = c.tune.get(part)
				if (n is float or n is int) and int(n) > 0:
					tune[part] = mini(int(n), DATA.TUNING[part].costs.size())
		var state: String = c.state if c.get("state") in ["garage", "out", "pound", "lost"] else "garage"
		if state == "out" and out.any(func(o): return o.state == "out"):
			state = "garage"
		out.append({"id": c.id, "style": c.style, "color": c.color if c.get("color") is String and Color.html_is_valid(c.color) else "#aeb4b8",
			"tune": tune, "health": clampf(num.call("health", 100.0), 1.0, 100.0), "state": state,
			"x": num.call("x", 0.0), "y": num.call("y", 0.0), "heading": num.call("heading", 0.0)})
	return out
