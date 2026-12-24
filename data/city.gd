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
	preload("res://data/zones/port.gd"),
	preload("res://data/zones/village.gd"),
	preload("res://data/zones/campagne.gd"),
	preload("res://data/zones/plaine.gd"),
	preload("res://data/zones/calanques.gd"),
]

## Échelle : les quartiers sont dessinés au tiers (une unité des fichiers = 3 m). À l'assemblage,
## la ville est agrandie : les positions ×SCALE, le relief ×HILL_SCALE en hauteur, les rues à leur
## vraie largeur. Ce qui a déjà sa vraie taille la garde : boutiques et leurs meubles (déplacés en bloc),
## monuments (un peu agrandis, ×LANDMARK, avec ce qui est posé dedans ou contre eux).
const SCALE := 3.0
const HILL_SCALE := 2.0
const LANDMARK := 1.6
const LANDMARK_HEIGHT := 1.3
## Largeur du trottoir avant (après : StreetNet.SIDEWALK).
const OLD_SIDEWALK := 1.8

## Listes mises bout à bout d'un quartier à l'autre.
const LISTS := ["terroirs", "woods_at", "ground", "roads", "buildings", "interiors", "props", "vehicles", "walk_links", "gangs", "rentals", "streets", "landuse", "reserve", "fences", "fields", "limits", "open"]
## Banques et bijouteries à casser (étape 17), ajoutées aux boutiques de leur quartier.
const BANKS := preload("res://data/banks.gd")
const HOME := preload("res://data/home.gd")
const GRAND := preload("res://data/grand.gd")
const TRADES := preload("res://data/trades.gd")
## La ligne de bus (étape 22) : sa boucle traverse tous les quartiers.
const BUS := preload("res://data/bus.gd")
## Parties du relief mises bout à bout.
const RELIEF := ["hills", "mesas", "shoals", "water", "flats", "rolling", "clear", "bare"]

## La ville complète, préparée la première fois qu'on la demande.
static var MAP: Dictionary:
	get:
		if _map.is_empty():
			_map = build()
		return _map
static var _map := {}


static func build(generate := true) -> Dictionary:
	# Largeurs d'origine de toutes les rues (un objet peut être posé le long d'une rue d'un autre quartier).
	var zones := []
	for script in DISTRICTS:
		zones.append(script.ZONE.duplicate(true))
	# Rues qui partent du milieu d'une autre (« bd2@0.4 ») : on coupe la rue visée à cet endroit.
	# La ligne de bus (étape 22) suit ces rues : sa boucle et ses arrêts passent sur les bons morceaux.
	var bus := {"traffic": {"loops": [{"nodes": BUS.NODES}]}, "stops": BUS.STOPS.duplicate(true)}
	StreetCuts.apply(zones, [bus])
	var bus_nodes: Array = bus.traffic.loops[0].nodes
	var old_streets := {}
	var old_map := {"street_nodes": {}, "streets": []}
	for zone: Dictionary in zones:
		if zone.get("metres", false):
			continue
		for st: Dictionary in zone.get("streets", []):
			old_streets[st.id] = st.duplicate(true)
			old_map.streets.append(old_streets[st.id])
		old_map.street_nodes.merge(zone.get("street_nodes", {}).duplicate(true))
	# Les rues d'avant (au tiers) : pour garder chaque boutique au bord de sa rue.
	_old_net = StreetNet.new(old_map)
	# Le premier quartier donne le reste (départ, hôpital, commissariat, garage…), déjà en mètres réels.
	var city: Dictionary = to_real(zones[0].duplicate(true), old_streets)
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
	for src: Dictionary in zones:
		src.interiors = src.get("interiors", []) + BANKS.interiors_for(String(src.id)) + GRAND.interiors_for(String(src.id)) + HOME.interiors_for(String(src.id)) + TRADES.interiors_for(String(src.id))
		# La campagne est écrite en mètres réels (« metres ») ; la ville, au tiers.
		var z: Dictionary = src if src.get("metres", false) else to_real(src, old_streets)
		for key in LISTS:
			city[key].append_array(z.get(key, []))
		city.walk_nodes.merge(z.get("walk_nodes", {}))
		city.street_nodes.merge(z.get("street_nodes", {}))
		for key in RELIEF:
			city.relief[key].append_array(z.get("relief", {}).get(key, []))
		var area: Dictionary = z.area
		var format := 2 if z.has("streets") else 1
		city.districts.append({"id": z.id, "name": z.name, "x": area.x, "y": area.y, "w": area.w, "h": area.h,
			"format": format, "style": z.get("style", ""), "rural": z.get("rural", false), "inset": z.get("inset", false),
			"people": float(z.get("people", 1.0)), "cars_near": float(z.get("cars_near", 1.0))})
		if format == 2:
			var r := Rect2(area.x, area.y, area.w, area.h)
			curved = r if curved.size == Vector2.ZERO else curved.merge(r)
		width = maxf(width, area.x + area.w)
		height = maxf(height, area.y + area.h)
		var t: Dictionary = z.get("traffic", {})
		for lp: Dictionary in t.get("loops", []):
			loops.append(lp)
			if not lp.has("cruise") and z.get("rural", false):
				lp.cruise = 12.0
		if t.has("ring"):
			rings.append(t.ring)
			mixes.append(t.get("mix", {}))
			cars += int(t.get("cars", 0))
		npc_count += int(z.get("npc_count", 0))
		var j: Dictionary = z.get("jobs", {})
		city.jobs.contacts.append_array(j.get("contacts", []))
		city.jobs.drops.append_array(j.get("drops", []))
		_add_metric(city, src.get("metric", {}))
	city.width = width
	city.height = height
	ShopSites.settle(city)
	# Le réveil après une arrestation : dans le hall du commissariat, s'il a un intérieur.
	for it: Dictionary in city.interiors:
		if it.has("wake") and city.has("police_station"):
			city.police_station.x = it.wake.x
			city.police_station.y = it.wake.y
			city.police_station.facing = it.wake.get("facing", 90)
	# Rues des boucles de circulation (la génération n'y gare des voitures que si la rue est large).
	city.traffic_loops = loops.map(func(lp): return lp.nodes)
	city.traffic_loops.append(bus_nodes)
	city.bus_line = {"nodes": bus_nodes, "stops": bus.stops}
	if curved.size != Vector2.ZERO:
		city.relief.bounds = [curved.position.x, curved.position.y, curved.size.x, curved.size.y]
	if not generate:
		return city
	city = _prepared(city)
	# Boucles de circulation des quartiers en courbes : une suite de carrefours.
	for lp: Dictionary in loops:
		rings.append((city.net as StreetNet).loop_path(lp.nodes))
		mixes.append(lp.get("mix", {}))
		cars += int(lp.get("cars", 0))
	if not city.has("traffic"):
		city.traffic = {}
	# La boucle du bus, réservée au bus (TrafficLanes.bus_ring).
	city.traffic.bus_ring = rings.size()
	rings.append((city.net as StreetNet).loop_path(bus_nodes))
	mixes.append({})
	city.traffic.erase("loops")
	city.traffic.rings = rings
	# Mélange de modèles de chaque boucle (vide = mélange par défaut, data/vehicles.gd).
	city.traffic.mixes = mixes
	# Allure de chaque boucle (0 : celle de la ville) : on roule plus vite sur la nationale.
	city.traffic.cruises = rings.map(func(_r): return 0.0)
	for k in loops.size():
		city.traffic.cruises[int(city.traffic.bus_ring) - loops.size() + k] = float(loops[k].get("cruise", 0.0))
	city.traffic.erase("ring")
	city.traffic.cars = cars
	city.npc_count = npc_count
	return city


# ———————————————————————— Ville préparée à l'avance ————————————————————————
# Générer les maisons, le relief et les chemins de toute la ville prend une vingtaine de secondes :
# c'est fait une fois par tools/bake_city.gd, enregistré dans BAKED, et relu au lancement. Si les
# données des quartiers ou la génération ont changé depuis (clé différente), on régénère.

const BAKED := "res://data/generated/city.bin"


static func source_key(raw: Dictionary) -> String:
	return "%d-%d" % [var_to_str(raw).hash(), CityGen.VERSION]


static func _prepared(raw: Dictionary) -> Dictionary:
	var baked := load_baked()
	if not baked.is_empty() and baked.get("key", "") == source_key(raw):
		var z: Dictionary = baked.map
		z.net = StreetNet.new(z)
		z.terrain = Terrain.from_data(baked.terrain)
		return z
	push_warning("Ville préparée absente ou périmée : génération complète (lancer tools/bake_city.gd).")
	return CityGen.prepare(raw)


static func load_baked() -> Dictionary:
	if not FileAccess.file_exists(BAKED):
		return {}
	var f := FileAccess.open_compressed(BAKED, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	return d if d is Dictionary else {}


## La ville préparée, prête à enregistrer (sans les objets réseau et relief, refaits au chargement).
static func bake_data() -> Dictionary:
	var raw := build(false)
	var z := CityGen.prepare(raw)
	var map := z.duplicate()
	map.erase("net")
	map.erase("terrain")
	return {"key": source_key(raw), "map": map, "terrain": (z.terrain as Terrain).to_data()}


# ———————————————————————— Passage à la vraie taille ————————————————————————

## Largeur réelle d'une rue dessinée à la largeur w : chaussée ×1,45 (6 m → 8,7 m), ruelles ×1,6, escaliers ×1,4.
static func real_width(w: float, kind: String) -> float:
	return snappedf(w * (1.6 if kind == "alley" else 1.4 if kind == "stairs" else 1.45), 0.1)


## Décalage depuis l'axe d'une rue : sur la chaussée, proportionnel ; sur le trottoir, à la même place
## sur le nouveau trottoir ; au-delà, un peu écarté.
static func real_offset(off: float, st: Dictionary) -> float:
	var w0: float = float(st.get("width", 6.0))
	var w1 := real_width(w0, String(st.get("kind", "road")))
	var a := absf(off)
	var b: float
	if a <= w0 / 2.0:
		b = a * w1 / w0
	elif a <= w0 / 2.0 + OLD_SIDEWALK:
		b = w1 / 2.0 + (a - w0 / 2.0) * StreetNet.SIDEWALK / OLD_SIDEWALK
	else:
		b = w1 / 2.0 + StreetNet.SIDEWALK + (a - w0 / 2.0 - OLD_SIDEWALK) * 1.5
	return snappedf(signf(off) * b, 0.01)


## Un quartier dessiné au tiers → en mètres réels (voir SCALE).
static var _old_net: StreetNet


## Où mettre une boutique : sa porte reste au bord de sa rue (même place sur le trottoir élargi).
## Rend le décalage à appliquer à toute la boutique (elle garde sa taille).
static func _shop_shift(it: Dictionary, old_streets: Dictionary) -> Vector2:
	var k := SCALE
	var door: Dictionary = it.get("door", {"side": "s", "at": 0.5})
	var at := float(door.get("at", 0.5))
	var d: Vector2 = {"s": Vector2(it.x + it.w * at, it.y + it.h + 0.2), "n": Vector2(it.x + it.w * at, it.y - 0.2),
		"e": Vector2(it.x + it.w + 0.2, it.y + it.h * at), "w": Vector2(it.x - 0.2, it.y + it.h * at)}[String(door.side)]
	var center_shift := Vector2(it.x + it.w / 2.0, it.y + it.h / 2.0) * (k - 1.0)
	if _old_net == null:
		return center_shift
	var n := _old_net.nearest(d, Callable(StreetNet, "is_road"))
	if n.is_empty():
		return center_shift
	var st: Dictionary = _old_net.streets[n.street]
	var out: Vector2 = (d - n.point).normalized() if n.d > 0.01 else Vector2.ZERO
	var off := real_offset(n.d, old_streets.get(st.id, {"width": st.width}))
	return n.point * k + out * off - d


static func to_real(z: Dictionary, old_streets: Dictionary) -> Dictionary:
	var k := SCALE
	# Monuments : groupes de bâtiments qui se touchent (église + clocher), agrandis autour de leur centre.
	var groups := []
	for b: Dictionary in z.get("buildings", []):
		var r := Rect2(b.x, b.y, b.w, b.h) if not b.has("rot") else Rect2(b.cx - b.w / 2.0, b.cy - b.h / 2.0, b.w, b.h)
		var joined := []
		for g: Dictionary in groups:
			if g.rect.grow(1.0).intersects(r):
				joined.append(g)
		var g2 := {"rect": r, "s": LANDMARK, "items": [b]}
		for g: Dictionary in joined:
			g2.rect = g2.rect.merge(g.rect)
			g2.items.append_array(g.items)
			groups.erase(g)
		groups.append(g2)
	# Boutiques : déplacées sans changer de taille (meubles, marchand et porte suivent).
	for it: Dictionary in z.get("interiors", []):
		groups.append({"rect": Rect2(it.x, it.y, it.w, it.h), "s": 1.0, "items": [], "interior": it,
			"shift": Rect2(it.x, it.y, it.w, it.h).get_center() * (k - 1.0) if it.get("on_square", false) else _shop_shift(it, old_streets)})
	var g_shop: Dictionary = z.get("chop_shop", {})
	if not g_shop.is_empty():
		groups.append({"rect": Rect2(g_shop.x, g_shop.y, g_shop.w, g_shop.h), "s": LANDMARK, "items": []})
	# Un point posé dans un groupe (ou tout contre) suit le groupe ; ailleurs, ×k.
	var move := func(x: float, y: float) -> Vector2:
		var p := Vector2(x, y)
		for g: Dictionary in groups:
			# (Un lieu ajouté à une ville déjà dessinée n'emmène rien avec lui.)
			if g.get("interior", {}).get("alone", false):
				continue
			# Devant une boutique (jusqu'à 2,5 m) : on la suit, comme le marchand.
			if (g.rect as Rect2).grow(2.5 if g.has("shift") else 1.0).has_point(p):
				if g.has("shift"):
					return p + g.shift
				var c: Vector2 = (g.rect as Rect2).get_center()
				return c * k + (p - c) * float(g.s)
		return p * k
	var move_item := func(d: Dictionary) -> void:
		if d.has("x") and d.has("y") and not d.has("on"):
			var p: Vector2 = move.call(float(d.x), float(d.y))
			d.x = snappedf(p.x, 0.01)
			d.y = snappedf(p.y, 0.01)
		if d.has("on") and d.has("offset") and old_streets.has(d.on):
			d.offset = real_offset(float(d.offset), old_streets[d.on])
	var scale_pts := func(pts: Array) -> Array:
		var out := []
		for q in pts:
			out.append([snappedf(float(q[0]) * k, 0.01), snappedf(float(q[1]) * k, 0.01)])
		return out
	var a: Dictionary = z.area
	z.area = {"x": a.x * k, "y": a.y * k, "w": a.w * k, "h": a.h * k}
	for key in ["width", "height"]:
		if z.has(key):
			z[key] = float(z[key]) * k
	# Bâtiments et boutiques
	for g: Dictionary in groups:
		var c: Vector2 = (g.rect as Rect2).get_center()
		var s: float = g.s
		for b: Dictionary in g.items:
			if b.has("rot"):
				var bc: Vector2 = c * k + (Vector2(b.cx, b.cy) - c) * s
				b.cx = bc.x
				b.cy = bc.y
			else:
				var p: Vector2 = c * k + (Vector2(b.x, b.y) - c) * s
				b.x = snappedf(p.x, 0.01)
				b.y = snappedf(p.y, 0.01)
			b.w = snappedf(float(b.w) * s, 0.01)
			b.h = snappedf(float(b.h) * s, 0.01)
			b.height = snappedf(float(b.height) * LANDMARK_HEIGHT, 0.1)
	for g: Dictionary in groups:
		if not g.has("interior"):
			continue
		ShopSites.move(g.interior, g.shift)
	if not g_shop.is_empty():
		var c := Rect2(g_shop.x, g_shop.y, g_shop.w, g_shop.h).get_center()
		var door_x: float = c.x * k + (float(g_shop.door.x) - c.x) * LANDMARK
		var p := c * k - Vector2(g_shop.w, g_shop.h) * LANDMARK / 2.0
		move_item.call(g_shop.keeper)
		g_shop.x = snappedf(p.x, 0.01)
		g_shop.y = snappedf(p.y, 0.01)
		g_shop.w = snappedf(g_shop.w * LANDMARK, 0.01)
		g_shop.h = snappedf(g_shop.h * LANDMARK, 0.01)
		g_shop.door.x = snappedf(door_x, 0.01)
		g_shop.door.w = snappedf(float(g_shop.door.w) * LANDMARK, 0.01)
	# Rues
	for id in z.get("street_nodes", {}):
		var q: Array = z.street_nodes[id]
		z.street_nodes[id] = [snappedf(float(q[0]) * k, 0.01), snappedf(float(q[1]) * k, 0.01)]
	for st: Dictionary in z.get("streets", []):
		if st.has("via"):
			st.via = scale_pts.call(st.via)
		st.width = real_width(float(st.get("width", 6.0)), String(st.get("kind", "road")))
	# Relief
	var relief: Dictionary = z.get("relief", {})
	for hl: Dictionary in relief.get("hills", []):
		for key in ["x", "y", "radius", "flat"]:
			if hl.has(key):
				hl[key] = float(hl[key]) * k
		hl.top = float(hl.top) * HILL_SCALE
	for w: Dictionary in relief.get("water", []):
		w.poly = scale_pts.call(w.poly)
	for f: Dictionary in relief.get("flats", []):
		if f.has("rect"):
			var r: Array = f.rect
			f.rect = [r[0] * k, r[1] * k, r[2] * k, r[3] * k]
		if f.has("poly"):
			f.poly = scale_pts.call(f.poly)
		if f.has("h"):
			f.h = float(f.h) * HILL_SCALE
		f.blend = float(f.get("blend", 3.0)) * 2.0
		if f.has("at"):
			f.at = [f.at[0] * k, f.at[1] * k]
	# Sols : les places débordent un peu (les rues passent par-dessus), pour rejoindre les trottoirs élargis.
	for lu: Dictionary in z.get("landuse", []):
		var poly := PackedVector2Array()
		for q in lu.poly:
			poly.append(Vector2(q[0], q[1]) * k)
		if lu.get("kind", "") == "plaza" and not lu.get("exact", false):
			var grown := Geometry2D.offset_polygon(poly, 3.5)
			if not grown.is_empty():
				poly = grown[0]
		var pts := []
		for q in poly:
			pts.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		lu.poly = pts
	# Tout ce qui est posé quelque part
	for key in ["spawn", "hospital", "police_station"]:
		if z.has(key):
			move_item.call(z[key])
	for key in ["props", "vehicles", "rentals", "fences"]:
		for d: Dictionary in z.get(key, []):
			move_item.call(d)
			if key == "props" and d.get("type", "") == "fountain" and d.has("size"):
				d.size = float(d.size) * LANDMARK
	var jobs: Dictionary = z.get("jobs", {})
	for key in ["contacts", "drops"]:
		for d: Dictionary in jobs.get(key, []):
			move_item.call(d)
	for gang: Dictionary in z.get("gangs", []):
		var ga: Dictionary = gang.area
		gang.area = {"x": ga.x * k, "y": ga.y * k, "w": ga.w * k, "h": ga.h * k}
	var tr: Dictionary = z.get("traffic", {})
	if tr.has("lane_offset"):
		tr.lane_offset = float(tr.lane_offset) * 1.35
	for key in ["cruise", "corner"]:
		if tr.has(key):
			tr[key] = float(tr[key]) * 1.35
	for id in z.get("walk_nodes", {}):
		var q: Array = z.walk_nodes[id]
		var p: Vector2 = move.call(float(q[0]), float(q[1]))
		z.walk_nodes[id] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]
	return z


## La partie « metric » d'un quartier (le terre-plein du port) est déjà en mètres réels : ajoutée telle quelle.
## « stacks » : piles de conteneurs, dépliées en objets (levels : nombre de conteneurs empilés).
static func _add_metric(city: Dictionary, m: Dictionary) -> void:
	if m.is_empty():
		return
	for key in ["buildings", "interiors", "props", "vehicles", "rentals"]:
		city[key].append_array(m.get(key, []))
	city.boats = city.get("boats", []) + m.get("boats", [])
	city.jobs.contacts.append_array(m.get("contacts", []))
	city.jobs.drops.append_array(m.get("drops", []))
	if m.has("port"):
		city.port = m.port
		# Pieds des grues : des obstacles, sans rien à dessiner (PortView s'en charge).
		for g: Dictionary in m.port.gantries:
			for sx in [-7.5, 7.5]:
				for sy in [-6.0, 6.0]:
					city.props.append({"type": "crane_leg", "x": g.x + sx, "y": g.y + sy, "w": 3.6, "h": 0.9})
		for sx in [-3.2, 3.2]:
			for sy in [-3.2, 3.2]:
				city.props.append({"type": "crane_leg", "x": m.port.jib.x + sx, "y": m.port.jib.y + sy, "w": 1.9, "h": 0.8})
	var colors: Array = m.get("stack_colors", ["#b8463a"])
	for st: Dictionary in m.get("stacks", []):
		var n: int = st.seed
		for row in st.heights.size():
			var line := String(st.heights[row])
			for col in line.length():
				var h := line.substr(col, 1).to_int()
				n += 3
				if h == 0:
					continue
				var list := []
				for k in h:
					list.append(colors[(n + k * 5) % colors.size()])
				city.props.append({"type": "container", "x": snappedf(st.x + col * 6.5, 0.01), "y": snappedf(st.y + row * 2.62, 0.01),
					"rot": 180 if n % 3 == 0 else 0, "color": list[0], "levels": list})


## Le quartier où se trouve un point ("" hors de la ville).
static func district_at(map: Dictionary, p: Vector2) -> String:
	var i := ZoneWorld.district_index(map, p)
	var d: Dictionary = map.districts[i] if map.has("districts") else {}
	return d.name if not d.is_empty() and Rect2(d.x, d.y, d.w, d.h).has_point(p) else ""
