class_name CityGen
extends RefCounted
## Remplit les quartiers dessinés en courbes (format 2) à partir de leurs rues :
##   - des maisons serrées le long de chaque rue, tournées vers elle, de la taille et des couleurs
##     du style du quartier (ou de la rue) ;
##   - des réverbères au bord des trottoirs, des arbres sur les boulevards ;
##   - les chemins des passants : un sur chaque trottoir, reliés aux coins des carrefours,
##     avec des passages piétons à chaque branche des carrefours.
## Tout est tiré au sort avec une graine fixe : la ville est la même à chaque partie.
## Les données écrites à la main (commerces, places, maisons, objets) sont respectées : on ne
## construit ni dessus ni devant.

## À changer quand la génération change (rues, relief, maisons…) : la ville préparée à l'avance
## (data/generated/city.bin) est alors refaite par tools/bake_city.gd.
const VERSION := 26
const COMPOSITIONS := preload("res://data/compositions.gd")
const ECONOMY := preload("res://data/economy.gd")
## Les passants marchent à cette distance du bord de la chaussée (milieu du trottoir).
const SIDE_WALK := 1.9
const LAMP_EVERY := 22.0
const TREE_EVERY := 9.5
const NODE_EVERY := 7.0
## Écart minimal entre un chemin de passants et un coin de mur.
const CLEARANCE := 0.6

## Murs des bâtiments de travail au cœur des pâtés (hangars, ateliers).
const USE_COLORS := {
	"hangar": ["#a9b4b8", "#8fa3a6", "#c2b8a4", "#9a6a54", "#b9bdbb"],
	"workshop": ["#b06a50", "#c4c0b8", "#a65d46", "#d3c9b8", "#9aa3a0"],
}

const STYLES := {
	"panier": {"width": [5.0, 8.5], "depth": [7.0, 11.0], "height": [6.0, 6.6],
		"colors": ["#f0d49a", "#ecb985", "#e39a63", "#f2e2c0", "#e7a77f", "#f5ead2", "#f1cf78", "#d98e5e", "#efd9b8", "#e8c08a"],
		"roofs": ["gable", "gable", "hip", "gable", "flat"],
		"roof_colors": ["#cf8458", "#c4774c", "#d69468", "#b96a42", "#c98a63"]},
	"port": {"width": [9.0, 15.0], "depth": [8.0, 13.0], "height": [6.0, 6.6],
		"colors": ["#e8e0d0", "#dccfb5", "#eee2c8", "#d3c9b8", "#ebd0a0", "#dcd6c8"],
		"roofs": ["flat", "gable", "flat"],
		"roof_colors": ["#7d838c", "#c4774c", "#6c737c", "#8f959c"]},
	# Port de commerce : entrepôts de brique et de tôle, quelques bureaux.
	"dock": {"width": [13.0, 22.0], "depth": [11.0, 16.0], "height": [6.0, 6.6],
		"colors": ["#d3c9b8", "#e2dacc", "#c8714f", "#dccfb5"],
		"roofs": ["flat", "gable"],
		"roof_colors": ["#7d838c", "#8f959c", "#6c737c"]},
	"cours": {"width": [9.0, 12.5], "depth": [9.0, 12.0], "height": [6.0, 6.6],
		"colors": ["#f3e9d4", "#ecdfc4", "#e8d4b0", "#f6efe0", "#eddcbc", "#f1dfc0"],
		"roofs": ["mansard", "mansard", "flat", "mansard"],
		"roof_colors": ["#5c6774", "#687482", "#525c68"]},
	# Zone Biscuit : maisons ouvrières en brique et petits immeubles.
	"biscuit": {"width": [6.0, 10.0], "depth": [8.0, 12.0], "height": [6.0, 6.6],
		"colors": ["#c8714f", "#bb6244", "#dcd5c8", "#cfc6b6", "#e6d2aa", "#b35e43", "#e2dacc", "#d4825a"],
		"roofs": ["flat", "gable", "flat", "flat"],
		"roof_colors": ["#7c7a75", "#8c8983", "#6f6d69", "#c4774c", "#95928b", "#64625e"]},
	# Hauts-Pralines : grandes villas claires dans leurs jardins.
	"pralines": {"width": [9.0, 13.0], "depth": [8.5, 12.0], "height": [6.0, 6.6],
		"colors": ["#f6f0e2", "#f1e6cf", "#f5ead5", "#ece0c8", "#f3e5cc", "#f8f4ea", "#efdcbb"],
		"roofs": ["hip", "hip", "flat", "gable"],
		"roof_colors": ["#c4774c", "#5c6774", "#cf8458", "#687482", "#b96a42"]},
	# Village perché : maisons de pierre serrées, tuiles anciennes.
	"village": {"width": [5.0, 8.5], "depth": [6.5, 10.0], "height": [5.4, 6.6],
		"colors": ["#e3cfa8", "#d9bf95", "#e8d9b8", "#cfae84", "#dcc6a0", "#ead7b0", "#e2b98c", "#efe2c6"],
		"roofs": ["gable", "gable", "hip", "gable"],
		"roof_colors": ["#c98a63", "#b96a42", "#d69468", "#c4774c", "#cf8458"]},
	# Plage : villas basses et larges, toits à quatre pans.
	"plage": {"width": [7.0, 11.0], "depth": [7.0, 10.0], "height": [5.0, 6.6],
		"colors": ["#fbf6ec", "#f6ecd6", "#f5dfb2", "#f1cf98", "#e8efec", "#f3d1b0", "#f9eed2", "#ffffff", "#ecdcb9"],
		"roofs": ["hip", "flat", "hip", "gable"],
		"roof_colors": ["#cf8458", "#c4774c", "#d69468", "#b96a42", "#c98a63", "#c07a58"]},
}


## Prépare une carte : réseau de rues, relief, puis tout ce qui se génère. Rend la carte complétée
## (une copie si elle ne l'était pas déjà). Sans rues (anciens quartiers), rend la carte telle quelle.
static func prepare(map: Dictionary) -> Dictionary:
	if map.has("net") or map.get("streets", []).is_empty():
		return map
	var z := map.duplicate(true)
	var net := StreetNet.new(z)
	var relief: Dictionary = z.get("relief", {})
	if not relief.has("bounds"):
		relief = relief.duplicate(true)
		var a: Dictionary = z.area
		relief.bounds = [a.x, a.y, a.w, a.h]
	z.relief = relief
	_resolve_spots(z, net)
	var terrain := Terrain.new(relief, net, _auto_flats(z))
	var gen := CityGen.new(z, net, terrain)
	gen.run()
	z.net = net
	z.terrain = terrain
	return z


## Objets placés par rapport à une rue : {"on": id de rue, "at": 0 → 1 le long, "offset": mètres
## à gauche du sens de la rue (négatif : à droite)}. On calcule x, y et l'orientation :
## rot (objets : face à la rue, ou « face »: "away"), heading (véhicules, le long de la rue,
## « reverse » pour l'autre sens), rot des stations (rangée le long de la rue).
static func _resolve_spots(z: Dictionary, net: StreetNet) -> void:
	var lists: Array = [z.get("props", []), z.get("rentals", []), z.get("vehicles", []),
		z.get("jobs", {}).get("drops", []), z.get("jobs", {}).get("contacts", [])]
	for key in ["hospital", "police_station", "spawn"]:
		if z.has(key):
			lists.append([z[key]])
	for li: Array in lists:
		for item: Dictionary in li:
			if not item.has("on"):
				continue
			var st := net.street(item.on)
			assert(not st.is_empty(), "Rue inconnue : " + str(item.on))
			var index := net.streets.find(st)
			var s: float = float(item.get("at", 0.5)) * float(st.length)
			var dir := net.dir_at(index, s)
			var off: float = item.get("offset", 0.0)
			var p := net.point_at(index, s) + StreetNet.left_of(dir) * off
			item.x = snappedf(p.x, 0.01)
			item.y = snappedf(p.y, 0.01)
			var toward := -StreetNet.left_of(dir) * signf(off) if off != 0.0 else dir
			if item.get("face", "") == "away":
				toward = -toward
			if item.has("type"):
				if not item.has("rot"):
					item.rot = snappedf(rad_to_deg(atan2(-toward.x, toward.y)) + float(item.get("rot_add", 0.0)), 0.1)
			elif li == z.get("rentals", []):
				item.rot = snappedf(rad_to_deg(dir.angle()), 0.1)
			elif li == z.get("vehicles", []):
				item.heading = snappedf(rad_to_deg(dir.angle()) + (180.0 if item.get("reverse", false) else 0.0) - float(item.get("turn", 0.0)), 0.1)
			elif item.has("facing") and item.facing is String:
				item.facing = snappedf(rad_to_deg((toward if item.facing == "street" else -toward).angle()), 0.1)


## Replats ajoutés d'office : chaque commerce et le garage sont de plain-pied avec la rue devant.
static func _auto_flats(z: Dictionary) -> Array:
	var out := []
	for it: Dictionary in z.get("interiors", []):
		var door: Dictionary = it.door
		var at := Vector2(it.x + it.w / 2.0, it.y + it.h / 2.0)
		match String(door.side):
			"s": at = Vector2(it.x + it.w * float(door.at), it.y + it.h + 1.5)
			"n": at = Vector2(it.x + it.w * float(door.at), it.y - 1.5)
			"e": at = Vector2(it.x + it.w + 1.5, it.y + it.h * float(door.at))
			"w": at = Vector2(it.x - 1.5, it.y + it.h * float(door.at))
		out.append({"rect": [it.x - 0.6, it.y - 0.6, it.w + 1.2, it.h + 1.2], "at": [at.x, at.y], "blend": 3.0})
		if it.has("garage"):
			# Box et place de garage au niveau de la porte du studio.
			var r := Rect2(it.garage.box.x, it.garage.box.y, it.garage.box.w, it.garage.box.h).merge(
				Rect2(it.garage.bay.x, it.garage.bay.y, it.garage.bay.w, it.garage.bay.h))
			out.append({"rect": [r.position.x - 0.6, r.position.y - 0.6, r.size.x + 1.2, r.size.y + 1.2], "at": [at.x, at.y], "blend": 3.0})
	var g: Dictionary = z.get("chop_shop", {})
	if not g.is_empty():
		out.append({"rect": [g.x, g.y, g.w, g.h], "at": [g.x + g.w / 2.0, g.y + 0.5], "blend": 3.0})
	return out


var zone: Dictionary
var net: StreetNet
var terrain: Terrain
var rng := RandomNumberGenerator.new()
## Formes déjà occupées (maisons, réserves) : {poly: PackedVector2Array, box: Rect2}.
var _taken: Array[Dictionary] = []
var _cells := {}
## Rectangles des quartiers à remplir.
var _areas: Array[Rect2] = []
var _count := 0


func _init(z: Dictionary, n: StreetNet, t: Terrain) -> void:
	zone = z
	net = n
	terrain = t
	rng.seed = int(z.get("seed", 1234))


func run() -> void:
	for d: Dictionary in zone.get("districts", [{"x": zone.area.x, "y": zone.area.y, "w": zone.area.w, "h": zone.area.h, "format": 2}]):
		# La campagne a son propre remplissage (RuralFill) ; le village se remplit comme la ville.
		if int(d.get("format", 1)) == 2 and not d.get("rural", false):
			_areas.append(Rect2(d.x, d.y, d.w, d.h))
	_reserve_hand_made()
	_houses()
	BlockFill.new(self).run()
	RuralFill.new(self).run()
	Crags.new(self).run()
	_walkways()
	_drop_lonely_nodes()
	_walk_segments()
	_bus_stops()
	_terraces()
	_street_props()
	_street_furniture()
	_sidewalk_extras()
	_parking()
	_compositions()
	_clear_the_way()


# ———————————————————————— Ce qui est déjà là ————————————————————————

static func rect_poly(x: float, y: float, w: float, h: float, grow := 0.0) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x - grow, y - grow), Vector2(x + w + grow, y - grow), Vector2(x + w + grow, y + h + grow), Vector2(x - grow, y + h + grow)])


## Coins d'un rectangle tourné : centre, largeur (le long de la rue), profondeur, angle (degrés).
static func obox_poly(cx: float, cy: float, w: float, h: float, rot: float, grow := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a := deg_to_rad(rot)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(Vector2(cx, cy) + (Vector2(c.x * (w / 2.0 + grow), c.y * (h / 2.0 + grow))).rotated(a))
	return out


## Contour d'une maison des données (tournée ou non).
static func building_poly(b: Dictionary, grow := 0.0) -> PackedVector2Array:
	if b.has("rot"):
		return obox_poly(b.cx, b.cy, b.w, b.h, b.rot, grow)
	return rect_poly(b.x, b.y, b.w, b.h, grow)


static func circle_poly(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 10:
		out.append(c + Vector2.from_angle(k * TAU / 10.0) * r)
	return out


## solid : un mur (maison, commerce) que les passants ne traversent pas ; sinon une simple réserve.
func _take(poly: PackedVector2Array, solid := false) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var index := _taken.size()
	_taken.append({"poly": poly, "box": box, "solid": solid})
	for x in range(floori(box.position.x / 10.0), floori(box.end.x / 10.0) + 1):
		for y in range(floori(box.position.y / 10.0), floori(box.end.y / 10.0) + 1):
			var key := Vector2i(x, y)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(index)


## but : la forme (indice) qu'on a le droit de toucher.
func _overlaps(poly: PackedVector2Array, but := -1) -> bool:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var seen := {but: true}
	for x in range(floori(box.position.x / 10.0), floori(box.end.x / 10.0) + 1):
		for y in range(floori(box.position.y / 10.0), floori(box.end.y / 10.0) + 1):
			for index: int in _cells.get(Vector2i(x, y), []):
				if seen.has(index):
					continue
				seen[index] = true
				var t: Dictionary = _taken[index]
				if not (t.box as Rect2).intersects(box):
					continue
				if not Geometry2D.intersect_polygons(poly, t.poly).is_empty():
					return true
	return false


func _segment_hits(a: Vector2, b: Vector2) -> bool:
	var box := Rect2(a, Vector2.ZERO).expand(b)
	for x in range(floori(box.position.x / 10.0), floori(box.end.x / 10.0) + 1):
		for y in range(floori(box.position.y / 10.0), floori(box.end.y / 10.0) + 1):
			for index: int in _cells.get(Vector2i(x, y), []):
				if not _taken[index].solid:
					continue
				var poly: PackedVector2Array = _taken[index].poly
				if Geometry2D.is_point_in_polygon(a, poly) or Geometry2D.is_point_in_polygon(b, poly):
					return true
				for e in poly.size():
					var c: Vector2 = poly[e]
					var d: Vector2 = poly[(e + 1) % poly.size()]
					if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
						return true
					# Un passant a de l'épaisseur : on ne frôle pas un coin de mur.
					if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < CLEARANCE:
						return true
	return false


func _reserve_hand_made() -> void:
	for b: Dictionary in zone.get("buildings", []):
		_take(building_poly(b, 0.6))
		_take(building_poly(b), true)
	for it: Dictionary in zone.get("interiors", []):
		# Les maisons voisines viennent se coller à la boutique.
		_take(rect_poly(it.x, it.y, it.w, it.h, 0.8 if it.has("hangar") else 0.1))
		_take(rect_poly(it.x, it.y, it.w, it.h), true)
		# Le studio du joueur : son box et sa place de garage (étape 19).
		for key in ["box", "bay"]:
			if it.has("garage"):
				var r: Dictionary = it.garage[key]
				_take(rect_poly(r.x, r.y, r.w, r.h, 0.8))
	var g: Dictionary = zone.get("chop_shop", {})
	if not g.is_empty():
		_take(rect_poly(g.x, g.y, g.w, g.h, 0.8))
	for l: Dictionary in zone.get("landuse", []):
		var poly := PackedVector2Array()
		for p in l.poly:
			poly.append(Vector2(p[0], p[1]))
		_take(poly)
	for r: Array in zone.get("reserve", []):
		_take(rect_poly(r[0], r[1], r[2], r[3]))
	for p: Dictionary in zone.get("props", []):
		var r := 1.2
		if p.type in ["fountain", "kiosk"]:
			r = float(p.get("size", 1.5)) + 1.0
		elif p.type in ["container", "billboard", "mural", "fence", "barrier", "hedge"]:
			r = float(p.get("size", 6.0)) / 2.0 + 0.5
		_take(circle_poly(Vector2(p.x, p.y), r))
	# Personnes et points d'intérêt : jamais emmurés.
	var spots: Array[Vector2] = []
	for key in ["spawn", "hospital", "police_station"]:
		if zone.has(key):
			spots.append(Vector2(zone[key].x, zone[key].y))
	for c: Dictionary in zone.get("jobs", {}).get("contacts", []):
		spots.append(Vector2(c.x, c.y))
	for d: Dictionary in zone.get("jobs", {}).get("drops", []):
		spots.append(Vector2(d.x, d.y))
	for v: Dictionary in zone.get("vehicles", []):
		spots.append(Vector2(v.x, v.y))
	for st: Dictionary in zone.get("rentals", []):
		spots.append(Vector2(st.x, st.y))
	for p in spots:
		_take(circle_poly(p, 2.6))
	# Chemins des passants dessinés à la main : un couloir de 2,4 m, pas de maison dessus.
	var hand: Dictionary = zone.get("walk_nodes", {})
	for id: String in hand:
		_take(circle_poly(Vector2(hand[id][0], hand[id][1]), 1.4))
	for raw: String in zone.get("walk_links", []):
		var parts := raw.strip_edges().split(" ", false)
		if parts.size() < 2 or not hand.has(parts[0]) or not hand.has(parts[1]):
			continue
		var a := Vector2(hand[parts[0]][0], hand[parts[0]][1])
		var b := Vector2(hand[parts[1]][0], hand[parts[1]][1])
		if a.distance_to(b) < 0.1:
			continue
		_corridor(a, b)
	# « a ~ » : le point rejoint le trottoir le plus proche ; on garde le passage libre jusqu'à la rue.
	for raw: String in zone.get("walk_links", []):
		var parts := raw.strip_edges().split(" ", false)
		if parts.size() < 2 or parts[1] != "~" or not hand.has(parts[0]):
			continue
		var a := Vector2(hand[parts[0]][0], hand[parts[0]][1])
		var best := Vector2.ZERO
		var bd := INF
		for st: Dictionary in net.streets:
			if not StreetNet.is_road(st):
				continue
			var pts: PackedVector2Array = st.points
			for i in pts.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(a, pts[i], pts[i + 1])
				if q.distance_to(a) < bd:
					bd = q.distance_to(a)
					best = q
		if bd < 80.0:
			_corridor(a, best)


## Couloir de 2,4 m de large entre a et b, où l'on ne construit pas.
func _corridor(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.1:
		return
	var side := StreetNet.left_of((b - a).normalized()) * 1.2
	_take(PackedVector2Array([a + side, b + side, b - side, a - side]))


func _in_areas(poly: PackedVector2Array) -> bool:
	for p in poly:
		var inside := false
		for r in _areas:
			if r.grow(-0.5).has_point(p):
				inside = true
				break
		if not inside:
			return false
	return true


# ———————————————————————— Maisons ————————————————————————

## Recul nécessaire depuis le milieu d'une rue pour ne pas déborder sur elle ni sur son trottoir.
static func setback(st: Dictionary) -> float:
	if st.get("rural", false) or st.kind == "track":
		return float(st.half) + 1.3
	return float(st.half) + (StreetNet.SIDEWALK if StreetNet.is_road(st) else 0.5)


func _margin(p: Vector2) -> float:
	var key := Vector2i(floori(p.x / StreetNet.CELL), floori(p.y / StreetNet.CELL))
	var best := INF
	for item: Array in net._grid.get(key, []):
		var st: Dictionary = net.streets[item[0]]
		var pts: PackedVector2Array = st.points
		var i: int = item[1]
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		best = minf(best, q.distance_to(p) - setback(st))
	return best


func _style_name(st: Dictionary, p: Vector2) -> String:
	var name: String = st.style
	if name == "":
		for d: Dictionary in zone.get("districts", []):
			if Rect2(d.x, d.y, d.w, d.h).has_point(p):
				name = d.get("style", "")
		if name == "":
			name = zone.get("style", "panier")
	return name if STYLES.has(name) else "panier"


func _style_for(st: Dictionary, p: Vector2) -> Dictionary:
	return STYLES[_style_name(st, p)]


## Bout de rue à laisser libre au carrefour (les autres rues et leurs trottoirs).
func _trim(index: int, node: String) -> float:
	var st: Dictionary = net.streets[index]
	var out := 0.5
	for other: int in net.at_node.get(node, []):
		if other == index:
			continue
		out = maxf(out, setback(net.streets[other]) + 0.6)
	return out if net.at_node.get(node, []).size() > 1 else 0.5


## Les rangées de maisons : le long de chaque trottoir, on repère les bouts de rue libres (rien de prévu,
## pas d'autre rue), puis on remplit chaque bout d'un coin à l'autre, mur contre mur, comme une vraie rue.
func _houses() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		# Les rues de villas ont leurs parcelles (BlockFill).
		if not st.build or st.kind in ["stairs", "track"] or st.style == "villa":
			continue
		for side: float in [1.0, -1.0]:
			for run: Vector2 in _free_runs(index, side):
				_row(index, side, run.x, run.y)


## Point au bord extérieur du trottoir, à la distance s le long de la rue.
func _front_at(index: int, side: float, s: float) -> Vector2:
	return net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * (setback(net.streets[index]) + 0.05)


## Bouts de rue où l'on peut bâtir au bord du trottoir : [début, fin] le long de la rue.
func _free_runs(index: int, side: float) -> Array[Vector2]:
	const STEP := 0.4
	var out: Array[Vector2] = []
	var length: float = net.streets[index].length
	var from := -1.0
	var s := 0.2
	while s <= length + STEP:
		var ok := false
		if s <= length - 0.2:
			var p := _front_at(index, side, s) + StreetNet.left_of(net.dir_at(index, s)) * side * 0.6
			ok = _margin(p) >= -0.05 and not _point_taken(p) and not terrain.is_wet(p)
		if ok and from < 0.0:
			from = s
		elif not ok and from >= 0.0:
			if s - STEP - from > 3.0:
				out.append(Vector2(from, s - STEP))
			from = -1.0
		s += STEP
	return out


## Remplit un bout de rue libre, de s0 à s1 : les largeurs tombent juste, les hauteurs se suivent.
func _row(index: int, side: float, s0: float, s1: float) -> void:
	# La façade se mesure au bord du trottoir (plus long que la rue en dehors d'une courbe, plus court en dedans).
	var at := PackedFloat32Array([s0])
	var cum := PackedFloat32Array([0.0])
	var line := PackedVector2Array([_front_at(index, side, s0)])
	var n := maxi(2, ceili((s1 - s0) / 0.5))
	for k in range(1, n + 1):
		var s := lerpf(s0, s1, float(k) / n)
		var q := _front_at(index, side, s)
		at.append(s)
		cum.append(cum[k - 1] + q.distance_to(line[k - 1]))
		line.append(q)
	var row := {"index": index, "side": side, "line": line, "cum": cum, "prev": -1, "prev_end": -10.0, "color": "", "level": 0.0, "houses": []}
	var total := cum[n]
	var u := 0.0
	while total - u > 3.2:
		var style := _style_for(net.streets[index], _along(row, u))
		var w := rng.randf_range(style.width[0], style.width[1])
		var left := total - u
		if left - w < float(style.width[0]) * 0.8:
			# Ce qui resterait est trop court pour une maison : celle-ci va jusqu'au coin, ou on partage en deux.
			w = left if left < float(style.width[1]) * 1.3 else left / 2.0
		_lot_house(row, u, u + w, style)
		u += w
	# Au milieu d'une rangée, un toit à quatre pans n'aurait pas de sens : deux pans, faîtage sur la rue.
	var list: Array = row.houses
	for k in range(1, list.size() - 1):
		if list[k].b.roof == "hip" and list[k].u0 - list[k - 1].u1 < 0.3 and list[k + 1].u0 - list[k].u1 < 0.3:
			list[k].b.roof = "gable"


## Point de la façade à la distance u du début de la rangée.
func _along(row: Dictionary, u: float) -> Vector2:
	var cum: PackedFloat32Array = row.cum
	var i := clampi(cum.bsearch(u) - 1, 0, cum.size() - 2)
	return (row.line[i] as Vector2).lerp(row.line[i + 1], clampf((u - cum[i]) / maxf(cum[i + 1] - cum[i], 1e-5), 0.0, 1.0))


## Une maison entre u0 et u1. Si elle ne tient pas : deux plus petites, puis la plus large qui tienne.
func _lot_house(row: Dictionary, u0: float, u1: float, style: Dictionary) -> void:
	if _try_house(row, u0, u1, style):
		return
	if u1 - u0 > 7.4:
		var m := (u0 + u1) / 2.0
		_lot_house(row, u0, m, style)
		_lot_house(row, m, u1, style)
		return
	var cut := 0.5
	while u1 - u0 - cut >= 3.4:
		if _try_house(row, u0, u1 - cut, style) or _try_house(row, u0 + cut, u1, style):
			return
		cut += 0.5


## Étape 35. La façade regarde le nord (n va de la rue vers la maison) à partir de cette part : on ne la
## verra jamais, et la maison masquerait sa rue. Hauteurs de murs d'une maison de plain-pied (m).
const HIDES := 0.35
const LOW_HOUSE := [3.0, 3.5]


func _try_house(row: Dictionary, u0: float, u1: float, style: Dictionary) -> bool:
	var a := _along(row, u0)
	var b := _along(row, u1)
	var w := a.distance_to(b)
	if w < 3.2:
		return false
	var dir := (b - a) / w
	var n: Vector2 = StreetNet.left_of(dir) * float(row.side)
	# La façade est droite, le trottoir tourne : on recule de ce qu'il faut pour ne pas mordre dessus,
	# et dans une courbe serrée on préfère deux maisons étroites.
	var bulge := 0.0
	var hollow := 0.0
	var u := u0
	while u < u1:
		var v := (_along(row, u) - a).dot(n)
		bulge = maxf(bulge, v)
		hollow = maxf(hollow, -v)
		u += 0.5
	if maxf(bulge, hollow) > 0.5 and w > 6.5:
		return false
	var front: Vector2 = (a + b) / 2.0 + n * bulge
	var depth := rng.randf_range(style.depth[0], style.depth[1])
	var st: Dictionary = net.streets[row.index]
	# La voisine de la même rangée : mur contre mur, elle peut s'emboîter un peu dans une courbe.
	var beside: int = row.prev if absf(u0 - float(row.prev_end)) < 0.3 else -1
	for d: float in [depth, depth * 0.75, depth * 0.55, 4.5, 3.8]:
		if d > depth or d < 3.8:
			continue
		var c: Vector2 = front + n * (d / 2.0)
		var rot := rad_to_deg(atan2(n.x, -n.y))
		if not _fits(obox_poly(c.x, c.y, w, d, rot), beside):
			continue
		if row.level == 0.0:
			row.level = rng.randf_range(style.height[0], style.height[1])
		var h := clampf(float(row.level) + rng.randf_range(-1.7, 1.7), style.height[0], style.height[1])
		row.level = lerpf(row.level, h, 0.5)
		var hides := n.y > HIDES
		if hides:
			# Au sud de sa rue, elle la cacherait à la caméra (fixe, tournée vers le nord) : plain-pied.
			h = snappedf(rng.randf_range(LOW_HOUSE[0], LOW_HOUSE[1]), 0.1)
		var house := _add_house(c, w, d, rot, style, st, h, String(row.color))
		row.color = house.color
		row.houses.append({"b": house, "u0": u0, "u1": u1})
		row.prev = _taken.size()
		row.prev_end = u1
		_take(obox_poly(c.x, c.y, w, d, rot, -0.08), true)
		house.low = hides
		if StreetNet.is_road(st) and w >= 5.5 and not hides:
			_maybe_shop(house, _style_name(st, c), front, n, dir, w)
		return true
	return false


func _fits(poly: PackedVector2Array, beside := -1) -> bool:
	if not _in_areas(poly):
		return false
	# Tout le tour (un point tous les 3 m au plus) et le centre : hors des rues, au sec, pas trop en pente.
	var samples: Array[Vector2] = []
	var center := Vector2.ZERO
	for i in poly.size():
		var next := poly[(i + 1) % poly.size()]
		var parts := maxi(2, ceili(poly[i].distance_to(next) / 3.0))
		for k in parts:
			samples.append(poly[i].lerp(next, float(k) / parts))
		center += poly[i]
	samples.append(center / poly.size())
	var lo := INF
	var hi := -INF
	for p in samples:
		if _margin(p) < -0.05:
			return false
		if terrain.is_wet(p):
			return false
		var hh := terrain.height(p)
		lo = minf(lo, hh)
		hi = maxf(hi, hh)
	if hi - lo > 6.0:
		return false
	return not _overlaps(poly, beside)


func _add_house(c: Vector2, w: float, d: float, rot: float, style: Dictionary, st: Dictionary, height := 0.0, not_color := "") -> Dictionary:
	_count += 1
	# Jamais deux voisines de la même couleur.
	var colors: Array = (style.colors as Array).filter(func(x): return x != not_color)
	var roofs: Array = style.roofs
	var roof_colors: Array = style.roof_colors
	if height == 0.0:
		height = rng.randf_range(style.height[0], style.height[1])
	zone.buildings.append({
		"id": "g%d" % _count, "cx": c.x, "cy": c.y, "w": w, "h": d, "rot": rot,
		"x": c.x - w / 2.0, "y": c.y - d / 2.0,
		"height": snappedf(height, 0.1), "color": colors[rng.randi() % colors.size()],
		"roof": roofs[rng.randi() % roofs.size()], "roof_color": roof_colors[rng.randi() % roof_colors.size()],
		"door": "s", "generated": true, "street": st.id,
	})
	# Rues du port : trois bâtiments sur quatre sont des entrepôts ou des ateliers.
	if st.has("style") and _style_name(st, c) == "dock" and w >= 9.0 and rng.randf() < 0.78:
		var b: Dictionary = zone.buildings.back()
		b.use = "workshop" if rng.randf() < 0.45 else "hangar"
		b.color = USE_COLORS[b.use][rng.randi() % USE_COLORS[b.use].size()]
		b.roof = "shed" if b.use == "workshop" and w >= 9.0 else "gable"
	return zone.buildings.back()


# ———————————————————————— Commerces de rez-de-chaussée ————————————————————————

const SHOPS := preload("res://data/storefronts.gd")


## Une maison sur rue sur trois ou quatre a un commerce en bas ; un café y ajoute sa terrasse,
## côté bordure (les passants marchent côté façade). front : milieu de la façade, n : de la rue
## vers la maison, dir : le long de la rue.
func _maybe_shop(b: Dictionary, style: String, front: Vector2, n: Vector2, dir: Vector2, w: float) -> void:
	# Un hangar ou un atelier n'a pas de vitrine.
	if rng.randf() >= float(SHOPS.SHARE.get(style, 0.25)) or b.has("use"):
		return
	var kinds: Array = SHOPS.BY_STYLE.get(style, SHOPS.BY_STYLE.panier)
	var kind: String = kinds[rng.randi() % kinds.size()]
	var def: Dictionary = SHOPS.KINDS[kind]
	var names: Array = def.names
	b.shop = {"kind": kind, "name": names[rng.randi() % names.size()]}
	if not def.get("terrace", false) or rng.randf() > 0.6:
		return
	var toward := -n
	var rot := snappedf(rad_to_deg(atan2(-toward.x, toward.y)), 0.1)
	# De la place entre les tables (étape 42) : on y passe, et l'on voit qui est assis.
	var count := clampi(floori((w - 0.6) / TABLE_GAP), 1, 3)
	for k in count:
		var t := (k - (count - 1) / 2.0) * TABLE_GAP
		var p := front - n * (StreetNet.SIDEWALK - 0.8) + dir * t
		_terrace_spots.append({"type": "cafe_table", "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "rot": rot,
			"color": def.color, "parasol": k % 2 == 0, "generated": true})


const TABLE_GAP := 2.7
## Tables de terrasse prévues avec les maisons, posées une fois les chemins des passants tracés.
var _terrace_spots := []


func _terraces() -> void:
	for t: Dictionary in _terrace_spots:
		var p := Vector2(t.x, t.y)
		if _prop_ok(p, 0.6):
			zone.props.append(t)
			_take(circle_poly(p, 0.55))


# ———————————————————————— Réverbères, arbres ————————————————————————

func _street_props() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if not StreetNet.has_sidewalk(st):
			continue
		var s0 := _trim(index, st.a) + 4.0
		var s1: float = st.length - _trim(index, st.b) - 4.0
		# Pas d'arbre ni de réverbère sur un passage piéton.
		var keep_clear: Array[float] = []
		for f in st.crossings:
			keep_clear.append(float(f) * float(st.length))
		var clear_at := func(s: float) -> bool:
			for cs in keep_clear:
				if absf(s - cs) < 2.2:
					return false
			return true
		var trees: Array[Vector2] = []
		if st.trees:
			var s := s0 + 2.0
			while s < s1:
				for side in [1.0, -1.0]:
					var p: Vector2 = net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * (float(st.half) + 0.4)
					# Pas d'arbre dans les virages serrés (le trottoir y coupe la courbe).
					var bend := absf(net.dir_at(index, maxf(0.0, s - 3.0)).angle_to(net.dir_at(index, minf(st.length, s + 3.0))))
					if clear_at.call(s) and bend < 0.15 and _prop_ok(p, 0.6):
						zone.props.append({"type": "tree", "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "generated": true})
						trees.append(p)
						_take(circle_poly(p, 0.5))
				s += TREE_EVERY
		var s := s0
		var flip := 1.0
		while s < s1:
			var p := net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * flip * (float(st.half) + 0.25)
			var free: bool = clear_at.call(s)
			for t in trees:
				if t.distance_to(p) < 2.5:
					free = false
			if free and _prop_ok(p, 0.3):
				zone.props.append({"type": "lamp", "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "generated": true})
				_take(circle_poly(p, 0.3))
			flip = -flip
			s += LAMP_EVERY


## Un point de trottoir sans aucun chemin (ses voisins tombaient dans l'eau ou dans une maison) :
## on l'enlève, sinon un passant pourrait y rester coincé.
func _drop_lonely_nodes() -> void:
	var used := {}
	for raw: String in zone.walk_links:
		var parts := raw.strip_edges().split(" ", false)
		for k in mini(2, parts.size()):
			used[parts[k]] = true
	for id: String in zone.walk_nodes.keys():
		if ":" in id and not used.has(id):
			zone.walk_nodes.erase(id)


## Les chemins des passants (pour ne pas y planter d'arbre ni de réverbère).
var _segments: Array[PackedVector2Array] = []
## Case de 8 m → indices de _segments.
var _segment_grid := {}


func _walk_segments() -> void:
	var nodes: Dictionary = zone.walk_nodes
	for raw: String in zone.walk_links:
		var parts := raw.strip_edges().split(" ", false)
		if parts.size() < 2 or not nodes.has(parts[0]) or not nodes.has(parts[1]):
			continue
		var a: Array = nodes[parts[0]]
		var b: Array = nodes[parts[1]]
		var pa := Vector2(a[0], a[1])
		var pb := Vector2(b[0], b[1])
		var box := Rect2(pa, Vector2.ZERO).expand(pb).grow(2.0)
		for x in range(floori(box.position.x / 8.0), floori(box.end.x / 8.0) + 1):
			for y in range(floori(box.position.y / 8.0), floori(box.end.y / 8.0) + 1):
				var key := Vector2i(x, y)
				if not _segment_grid.has(key):
					_segment_grid[key] = []
				_segment_grid[key].append(_segments.size())
		_segments.append(PackedVector2Array([pa, pb]))


## Petites scènes composées à la main (data/compositions.gd) ; leur place est débarrassée de ce que le hasard
## y avait mis, et _clear_the_way enlève ensuite ce qui gênerait un passant.
func _compositions() -> void:
	for scene: Dictionary in COMPOSITIONS.SCENES:
		for p: Dictionary in scene.props:
			var at := Vector2(p.x, p.y)
			if not _areas.any(func(a: Rect2) -> bool: return a.has_point(at)):
				continue
			zone.props = zone.props.filter(func(o: Dictionary) -> bool:
				return o.has("scene") or not o.get("generated", false) or not o.has("x") or Vector2(o.x, o.y).distance_to(at) > 1.1)
			var add := p.duplicate()
			add.generated = true
			add.scene = scene.id
			zone.props.append(add)


## Dernier passage : rien de généré (plante, clôture, scooter…) ne barre un chemin de passant, la porte
## d'un commerce ni une station de location ; pas de linge ni de table de jardin sur les quais.
func _clear_the_way() -> void:
	var ways: Array[PackedVector2Array] = _segments.duplicate()
	for it: Dictionary in zone.get("interiors", []):
		var door: Dictionary = it.door
		var out: Vector2 = {"n": Vector2(0, -1), "s": Vector2(0, 1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(door.side)]
		var c := Vector2(it.x + it.w * float(door.at), it.y + it.h * float(door.at))
		if out.x == 0.0:
			c.y = it.y if out.y < 0.0 else it.y + it.h
		else:
			c.x = it.x if out.x < 0.0 else it.x + it.w
		ways.append(PackedVector2Array([c - out, c + out * 2.5]))
		if ECONOMY.BUSINESSES.has(String(it.id)):
			# Devant la pancarte des commerces à vendre (étape 37).
			var board: Vector2 = c + ECONOMY.sign_offset(door)
			ways.append(PackedVector2Array([board, board + Vector2(0.2, 1.0)]))
	for st: Dictionary in zone.get("rentals", []):
		for sl: Dictionary in Rentals.slots(st):
			var h := Vector2.from_angle(deg_to_rad(float(sl.heading))) * 0.6
			ways.append(PackedVector2Array([Vector2(sl.x, sl.y) - h, Vector2(sl.x, sl.y) + h]))
	var grid := {}
	for i in ways.size():
		var box := Rect2(ways[i][0], Vector2.ZERO).expand(ways[i][1]).grow(1.0)
		for x in range(floori(box.position.x / 8.0), floori(box.end.x / 8.0) + 1):
			for y in range(floori(box.position.y / 8.0), floori(box.end.y / 8.0) + 1):
				var key := Vector2i(x, y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(i)
	zone.props = zone.props.filter(func(p: Dictionary) -> bool:
		if not p.get("generated", false):
			return true
		if p.type in ["laundry", "garden_table", "vespa", "dumpster"] and p.get("court", false) and _by_the_quay(Vector2(p.x, p.y)):
			return false
		for c: Dictionary in ZoneWorld.prop_colliders(p):
			var box := ZoneWorld.collider_box(c)
			var poly := circle_poly(Vector2(c.x, c.y), float(c.r) + 0.36) if c.kind == "circle" else (
				obox_poly(c.x, c.y, float(c.hw) * 2.0, float(c.hh) * 2.0, rad_to_deg(c.rot), 0.36) if c.kind == "obox"
				else rect_poly(box.position.x, box.position.y, box.size.x, box.size.y, 0.36))
			if _on_the_way(poly, ways, grid):
				return false
			# Un quartier ne connaît pas les rues de son voisin : rien ne doit rester au milieu de la chaussée.
			if p.get("court", false):
				var c2 := Vector2(c.x, c.y)
				var road := net.nearest(c2, func(st: Dictionary) -> bool: return StreetNet.is_road(st) or st.kind == "track")
				if not road.is_empty() and float(road.d) < net.half_at(net.streets[road.street], road.s) + maxf(box.size.x, box.size.y) * 0.5 + 0.3:
					return false
		return true)
	var walls := []
	for w: Dictionary in zone.get("walls", []):
		var a := Vector2(w.ax, w.ay)
		var b := Vector2(w.bx, w.by)
		var length := a.distance_to(b)
		var dir := (b - a) / maxf(length, 0.01)
		# On coupe la clôture par morceaux de 0,5 m et on garde ceux qui ne gênent pas.
		var n := maxi(1, ceili(length / 0.5))
		var start := -1
		var half := (0.3 if w.kind == "hedge" else 0.15) + 0.36
		for k in n + 1:
			var ok := false
			if k < n:
				var m := a + dir * length * (k + 0.5) / n
				ok = not _on_the_way(obox_poly(m.x, m.y, length / n + 0.8, half * 2.0, rad_to_deg(dir.angle())), ways, grid)
			if ok and start < 0:
				start = k
			elif not ok and start >= 0:
				if start == 0 and k == n:
					walls.append(w)
				elif k - start >= 2:
					var piece := w.duplicate()
					var pa := a + dir * length * start / n
					var pb := a + dir * length * k / n
					piece.ax = snappedf(pa.x, 0.01)
					piece.ay = snappedf(pa.y, 0.01)
					piece.bx = snappedf(pb.x, 0.01)
					piece.by = snappedf(pb.y, 0.01)
					walls.append(piece)
				start = -1
	zone.walls = walls


static func _on_the_way(poly: PackedVector2Array, ways: Array[PackedVector2Array], grid: Dictionary) -> bool:
	var done := {}
	for q in poly:
		var key := Vector2i(floori(q.x / 8.0), floori(q.y / 8.0))
		if done.has(key):
			continue
		done[key] = true
		for i: int in grid.get(key, []):
			if not Geometry2D.intersect_polyline_with_polygon(ways[i], poly).is_empty():
				return true
	return false


func _by_the_quay(p: Vector2) -> bool:
	var n := net.nearest(p, Callable())
	if n.is_empty() or not _style_name(net.streets[n.street], p) in ["port", "dock"]:
		return false
	for k in 8:
		if terrain.is_wet(p + Vector2.from_angle(k * TAU / 8.0) * 9.0):
			return true
	return false


func _prop_ok(p: Vector2, r: float) -> bool:
	if terrain.is_wet(p):
		return false
	for si: int in _segment_grid.get(Vector2i(floori(p.x / 8.0), floori(p.y / 8.0)), []):
		var sg := _segments[si]
		if Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1]).distance_to(p) < r + 0.45:
			return false
	var inside := false
	for a in _areas:
		if a.has_point(p):
			inside = true
	if not inside:
		return false
	# Pas sur une autre chaussée (au carrefour), pas dans une maison ou une réserve.
	var n := net.nearest(p, Callable(StreetNet, "is_road"))
	if not n.is_empty() and n.d < float(net.streets[n.street].half) + 0.1:
		return false
	return not _overlaps(circle_poly(p, r))


# ———————————————————————— Feux, panneaux, poubelles ————————————————————————

const BIN_EVERY := 38.0


## Rues des boucles de circulation (indices).
func _busy_streets() -> Dictionary:
	var busy := {}
	for ids: Array in zone.get("traffic_loops", []):
		for k in ids.size():
			var found := net.street_between(ids[k], ids[(k + 1) % ids.size()])
			if found[0] >= 0:
				busy[found[0]] = true
	return busy


## Droite du sens de marche (on roule à droite).
static func _right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


## Un objet sur le trottoir, au bord droit d'une rue pour qui y roule vers le carrefour :
## cherché à partir de dist (depuis le carrefour) en reculant un peu s'il ne tient pas.
func _curb_spot(index: int, from_a: bool, dist: float, r: float) -> Dictionary:
	var st: Dictionary = net.streets[index]
	for k in 4:
		var d := dist + k * 1.5
		if d > float(st.length) * 0.45:
			break
		var s: float = d if from_a else float(st.length) - d
		var out: Vector2 = net.dir_at(index, s) * (1.0 if from_a else -1.0)
		var p: Vector2 = net.point_at(index, s) + _right(-out) * (float(st.half) + 0.45)
		if _prop_ok(p, r):
			return {"p": p, "out": out}
	return {}


func _street_furniture() -> void:
	var busy := _busy_streets()
	zone.signals = []
	var lit_nodes: Array[Vector2] = []
	for node: String in net.at_node:
		var arms := []
		var busy_count := 0
		var wide := false
		for i: int in net.at_node[node]:
			var st: Dictionary = net.streets[i]
			if not StreetNet.has_sidewalk(st) or st.a == st.b:
				continue
			var from_a: bool = st.a == node
			var s: float = _trim(i, node)
			var out: Vector2 = net.dir_at(i, s if from_a else float(st.length) - s) * (1.0 if from_a else -1.0)
			arms.append({"index": i, "from_a": from_a, "out": out, "trim": s})
			if busy.has(i):
				busy_count += 1
			wide = wide or float(st.width) >= 9.4
		if arms.size() < 3:
			continue
		# Deux groupes d'arrivées, par axe (les rues dans le prolongement l'une de l'autre vont ensemble).
		var axis: Vector2 = arms[0].out
		var groups := {}
		for a: Dictionary in arms:
			a.group = 0 if absf((a.out as Vector2).dot(axis)) > 0.82 else 1
			groups[a.group] = true
		# Feux aux grands carrefours (quatre rues, ou une grande rue) de la circulation ; ailleurs, priorité à droite.
		if busy_count >= 2 and (arms.size() >= 4 or wide) and groups.size() == 2 and not node in zone.get("no_signals", []):
			_signal(node, arms)
			lit_nodes.append(net.nodes[node])
		else:
			for a: Dictionary in arms:
				var spot := _curb_spot(a.index, a.from_a, float(a.trim) + 3.5, 0.2)
				if not spot.is_empty():
					_add_prop("sign", spot.p, spot.out, {"sign": "priority"})
	# Panneau « passage piéton » à côté de chaque passage (sauf aux feux).
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if not StreetNet.has_sidewalk(st):
			continue
		for f in st.crossings:
			var s := float(f) * float(st.length)
			var near_light := false
			for q in lit_nodes:
				if q.distance_to(net.point_at(index, s)) < 22.0:
					near_light = true
			if near_light:
				continue
			var dir := net.dir_at(index, s)
			var p := net.point_at(index, clampf(s - 1.6, 0.0, st.length)) + _right(dir) * (float(st.half) + 0.45)
			if _prop_ok(p, 0.2):
				_add_prop("sign", p, -dir, {"sign": "crossing"})
		# Poubelles le long du trottoir, en alternant les côtés.
		var s := _trim(index, st.a) + 9.0
		var side := 1.0
		while s < float(st.length) - _trim(index, st.b) - 6.0:
			var dir := net.dir_at(index, s)
			var p := net.point_at(index, s) + StreetNet.left_of(dir) * side * (float(st.half) + 0.4)
			if _prop_ok(p, 0.3):
				_add_prop("bin", p, StreetNet.left_of(dir) * -side, {})
				_take(circle_poly(p, 0.3))
			side = -side
			s += BIN_EVERY


## Le long des trottoirs : bacs d'olivier, arceaux à vélos, bornes de tri, places de scooters et de motos (zone.bikes)
## (les abribus sont ceux de la ligne 7 : _bus_stops).
func _sidewalk_extras() -> void:
	var bikes := []
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if not StreetNet.has_sidewalk(st):
			continue
		var s0 := _trim(index, st.a) + 5.0
		var s1: float = float(st.length) - _trim(index, st.b) - 5.0
		var side := 1.0 if index % 2 == 0 else -1.0
		var s := s0 + rng.randf() * 6.0
		while s < s1:
			var clear := true
			for f in st.crossings:
				clear = clear and absf(s - float(f) * float(st.length)) > 4.5
			var dir := net.dir_at(index, s)
			var out := StreetNet.left_of(dir) * side
			var bend := absf(net.dir_at(index, maxf(0.0, s - 3.0)).angle_to(net.dir_at(index, minf(st.length, s + 3.0))))
			if clear and bend < 0.15:
				var style := _style_name(st, net.point_at(index, s))
				var roll := rng.randf()
				var kind := "tub"
				var reach := Vector2(1.2, 1.15)
				if roll < 0.3:
					kind = "vespa"
					reach = Vector2(1.5, 0.8)
				elif roll < 0.42:
					kind = "bike_rack"
					reach = Vector2(1.9, 0.9)
				elif roll < 0.5:
					kind = "recycling"
					reach = Vector2(4.3, 1.3)
				elif style in ["biscuit", "port", "dock"] and roll < 0.75:
					kind = ""
				var p := net.point_at(index, s) + out * (float(st.half) + 0.12 + reach.y / 2.0)
				var room := _prop_ok(p, reach.y / 2.0)
				for t: float in [-0.5, 0.5]:
					room = room and _prop_ok(p + dir * reach.x * t, reach.y / 2.0)
				if kind != "" and room:
					if kind == "vespa":
						# Un vrai deux-roues (étape 41) : une place le long de la bordure, que ParkedCars garnit.
						var cap := rad_to_deg(dir.angle()) + (180.0 if rng.randi() % 2 == 0 else 0.0)
						bikes.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(wrapf(cap, -180.0, 180.0), 0.1), "bike"])
						_take(obox_poly(p.x, p.y, reach.x + 0.6, reach.y, rad_to_deg(atan2(-out.x, out.y))))
					else:
						var d := _add_prop(kind, p, -out, {})
						_take(obox_poly(p.x, p.y, reach.x + 0.6, reach.y, d.rot))
			side = -side
			s += rng.randf_range(7.0, 13.0)
	zone.bikes = bikes


func _add_prop(type: String, p: Vector2, toward: Vector2, extra: Dictionary) -> Dictionary:
	var d := {"type": type, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01),
		"rot": snappedf(rad_to_deg(atan2(-toward.x, toward.y)), 0.1), "generated": true}
	d.merge(extra)
	zone.props.append(d)
	_take(circle_poly(p, 0.25))
	return d


## Recule la ligne d'arrêt tant que la voiture arrêtée là gênerait ceux qui passent par une autre
## branche (deux rues qui arrivent presque côte à côte se touchent encore loin du carrefour).
func _clear_of_arms(a: Dictionary, arms: Array, stop: float) -> float:
	var st: Dictionary = net.streets[a.index]
	while stop < float(st.length) * 0.4:
		var s: float = stop if a.from_a else float(st.length) - stop
		var toward: Vector2 = -net.dir_at(a.index, s) * (1.0 if a.from_a else -1.0)
		var p: Vector2 = net.point_at(a.index, s) + _right(toward) * 2.3
		var ok := true
		for o: Dictionary in arms:
			if o.index == a.index:
				continue
			var other: Dictionary = net.streets[o.index]
			var pts: PackedVector2Array = other.points
			for i in pts.size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_to(p) < float(other.half) + 1.4:
					ok = false
					break
		if ok:
			break
		stop += 1.0
	return stop


## Carrefour à feux : une ligne d'arrêt par arrivée (avant le passage piéton s'il y en a un),
## un feu sur le trottoir de droite, face aux voitures qui arrivent.
func _signal(node: String, arms: Array) -> void:
	var index: int = zone.signals.size()
	var sig := {"id": node, "x": net.nodes[node].x, "y": net.nodes[node].y, "arms": []}
	for a: Dictionary in arms:
		var st: Dictionary = net.streets[a.index]
		var stop: float = a.trim
		for f in st.crossings:
			var cs: float = float(f) * float(st.length)
			var from_node: float = cs if a.from_a else float(st.length) - cs
			if from_node > stop - 3.0 and from_node < stop + 8.0:
				stop = maxf(stop, from_node + 1.8)
		stop = _clear_of_arms(a, arms, stop)
		var s: float = stop if a.from_a else float(st.length) - stop
		var c: Vector2 = net.point_at(a.index, s)
		sig.arms.append({"stop": [snappedf(c.x, 0.01), snappedf(c.y, 0.01)],
			"dir": [snappedf(-a.out.x, 0.001), snappedf(-a.out.y, 0.001)], "group": a.group})
		var spot := _curb_spot(a.index, a.from_a, stop + 0.2, 0.2)
		if not spot.is_empty():
			_add_prop("traffic_light", spot.p, spot.out, {"signal": index, "group": a.group})
	zone.signals.append(sig)


# ———————————————————————— Arrêts de bus ————————————————————————

## Place prise sur le trottoir par un arrêt, le long de la rue (0 : milieu du bus à l'arrêt) :
## l'abri derrière, le poteau à hauteur de la porte avant.
const STOP_BACK := 3.7
const STOP_FRONT := 4.9
const SHELTER_AT := -1.9
const POLE_AT := 4.5


## Les arrêts de la ligne (zone.bus_line), un de chaque côté de la rue : on part de l'endroit
## demandé et on glisse le long de la rue jusqu'à un bout droit, dégagé et presque plat.
## zone.bus_stops : [{stop (index dans la ligne), id, name, x, y (bord du trottoir, au milieu du bus), dx, dy (sens du bus)}].
func _bus_stops() -> void:
	zone.bus_stops = []
	var stops: Array = zone.get("bus_line", {}).get("stops", [])
	for k in stops.size():
		var def: Dictionary = stops[k]
		var index := net.streets.find(net.street(def.on))
		for way in [1.0, -1.0]:
			var s := _stop_spot(index, float(def.at), way)
			if s < 0.0:
				push_warning("Arrêt « %s » : pas de place dans ce sens (%d)." % [def.name, int(way)])
				continue
			var st: Dictionary = net.streets[index]
			var dir: Vector2 = net.dir_at(index, s) * way
			var side := _right(dir)
			var curb := net.point_at(index, s) + side * float(st.half)
			zone.bus_stops.append({"stop": k, "id": def.id, "name": def.name, "x": snappedf(curb.x, 0.01), "y": snappedf(curb.y, 0.01),
				"dx": snappedf(dir.x, 0.0001), "dy": snappedf(dir.y, 0.0001)})
			_take(_stop_strip(index, s, way))
			for p: Array in [["bus_shelter", SHELTER_AT, 0.78], ["bus_pole", POLE_AT, 0.45]]:
				# Côté sud de la rue, l'abri tournerait le dos à la caméra et cacherait ceux qui attendent : le poteau suffit.
				if p[0] == "bus_shelter" and side.y > 0.35:
					continue
				var at: float = s + float(p[1]) * way
				var d: Vector2 = net.dir_at(index, at) * way
				var q: Vector2 = net.point_at(index, at) + _right(d) * (float(st.half) + float(p[2]))
				# Le poteau se lit en arrivant ; l'abri s'ouvre vers la rue.
				_add_prop(p[0], q, -d if p[0] == "bus_pole" else -_right(d), {"name": def.name})


func _stop_strip(index: int, s: float, way: float) -> PackedVector2Array:
	var st: Dictionary = net.streets[index]
	var out := PackedVector2Array()
	for c: Array in [[-STOP_BACK, 0.05], [STOP_FRONT, 0.05], [STOP_FRONT, 1.35], [-STOP_BACK, 1.35]]:
		var at: float = s + float(c[0]) * way
		out.append(net.point_at(index, at) + _right(net.dir_at(index, at) * way) * (float(st.half) + float(c[1])))
	return out


func _stop_spot(index: int, at: float, way: float) -> float:
	var st: Dictionary = net.streets[index]
	var lo := _trim(index, st.a) + 9.0
	var hi: float = float(st.length) - _trim(index, st.b) - 9.0
	# D'abord exigeant (droit et plat), puis on accepte une rue un peu en pente ou en courbe.
	for limits: Array in [[0.12, 0.05], [0.2, 0.1], [0.3, 0.24]]:
		var k := 0
		while k < 60:
			var s: float = at * float(st.length) + (1.0 if k % 2 == 0 else -1.0) * ceilf(k / 2.0) * 1.5
			k += 1
			if s < lo or s > hi:
				continue
			var bend := absf(net.dir_at(index, s - 6.0).angle_to(net.dir_at(index, s + 6.0)))
			var rise := absf(terrain.height(net.point_at(index, s - 4.0)) - terrain.height(net.point_at(index, s + 4.0))) / 8.0
			if bend > limits[0] or rise > limits[1]:
				continue
			var clear := true
			for f in st.crossings:
				var gap := (float(f) * float(st.length) - s) * way
				# Le passage piéton : derrière le bus de préférence, jamais sous lui.
				if gap > -7.5 and gap < 9.0:
					clear = false
			for q in _stop_strip(index, s, way):
				if terrain.is_wet(q):
					clear = false
			if clear and not _overlaps(_stop_strip(index, s, way)):
				return s
	return -1.0


# ———————————————————————— Stationnement ————————————————————————

## Places le long des trottoirs : [x, y, cap en degrés]. Dans une rue sans circulation, des deux
## côtés ; dans une rue de circulation, seulement si elle est assez large pour garder sa voie.
const PARK_EVERY := 6.0
const PARK_OUT := 1.15


func _parking() -> void:
	var busy := _busy_streets()
	# Ce qu'il faut laisser libre : véhicules et stations des données, garage, objets dessinés à la main.
	var keep: Array[Vector3] = []
	for v: Dictionary in zone.get("vehicles", []):
		keep.append(Vector3(v.x, v.y, 8.0))
	for r: Dictionary in zone.get("rentals", []):
		keep.append(Vector3(r.x, r.y, 5.0))
	var g: Dictionary = zone.get("chop_shop", {})
	if not g.is_empty():
		keep.append(Vector3(g.x + g.w / 2.0, g.y + g.h / 2.0, maxf(g.w, g.h) / 2.0 + 10.0))
	for b: Dictionary in zone.get("bus_stops", []):
		# Dans une rue large, le bus se décale plus : il lui faut plus de place pour se serrer.
		var road := net.nearest(Vector2(b.x, b.y), Callable(StreetNet, "is_road"))
		keep.append(Vector3(b.x, b.y, 9.5 + maxf(0.0, float(road.d) - 4.4) * 3.5))
	for p: Dictionary in zone.props:
		if not p.get("generated", false):
			keep.append(Vector3(p.x, p.y, 3.0))
	# Personne ne se gare devant une porte où l'on entre.
	for it: Dictionary in zone.get("interiors", []):
		if it.get("door", {}).get("side", "") == "s":
			keep.append(Vector3(float(it.x) + float(it.w) * float(it.door.at), float(it.y) + float(it.h) + 0.8, 4.8))
	var out := []
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		if not StreetNet.has_sidewalk(st):
			continue
		# Rue de circulation : 2 m au moins entre la voiture garée et l'axe de la voie.
		var lane_off: float = float(zone.get("traffic", {}).get("lane_offset", 2.3))
		if busy.has(index) and float(st.half) - PARK_OUT - lane_off < 2.0:
			continue
		var out_at: float = float(st.half) - PARK_OUT
		var s0 := _trim(index, st.a) + 5.0
		var s1: float = st.length - _trim(index, st.b) - 5.0
		var s := s0 + rng.randf() * 2.0
		while s < s1:
			var clear := true
			for f in st.crossings:
				if absf(s - float(f) * float(st.length)) < 5.0:
					clear = false
			var bend := absf(net.dir_at(index, maxf(0.0, s - 3.0)).angle_to(net.dir_at(index, minf(st.length, s + 3.0))))
			if clear and bend < 0.12:
				var dir := net.dir_at(index, s)
				for side in [-1.0, 1.0]:
					# Garée dans le sens de la circulation de son côté (on roule à droite).
					var p: Vector2 = net.point_at(index, s) + StreetNet.left_of(dir) * side * out_at
					if not _park_ok(p, keep, index):
						continue
					var h := rad_to_deg(dir.angle()) + (180.0 if side > 0 else 0.0)
					out.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(wrapf(h, -180.0, 180.0), 0.1)])
			s += PARK_EVERY
	zone.parking = out


func _park_ok(p: Vector2, keep: Array[Vector3], index: int) -> bool:
	if terrain.is_wet(p):
		return false
	var inside := false
	for a in _areas:
		if a.has_point(p):
			inside = true
	if not inside:
		return false
	for k in keep:
		if Vector2(k.x, k.y).distance_to(p) < k.z:
			return false
	# Pas sur une autre rue (près d'un carrefour, une rue voisine peut passer là).
	for item: Array in net._grid.get(Vector2i(floori(p.x / StreetNet.CELL), floori(p.y / StreetNet.CELL)), []):
		if item[0] == index:
			continue
		var other: Dictionary = net.streets[item[0]]
		var pts: PackedVector2Array = other.points
		var q := Geometry2D.get_closest_point_to_segment(p, pts[item[1]], pts[item[1] + 1])
		if q.distance_to(p) < float(other.half) + 3.0:
			return false
	return not _overlaps(obox_poly(p.x, p.y, 2.0, 2.0, 0.0))


# ———————————————————————— Chemins des passants ————————————————————————

func _walkways() -> void:
	var nodes: Dictionary = zone.walk_nodes
	var links: Array = zone.walk_links
	## Bouts de trottoir à chaque carrefour : id du carrefour → [{id, pos, street, side}]
	var ends := {}
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var road := StreetNet.is_road(st)
		# Route de campagne : on ne marche au bord que là où les données le disent (« walk »).
		if st.rural and not st.walk:
			continue
		var sides: Array = [1.0, -1.0] if road else [0.0]
		var offset := float(st.half) + (0.65 if st.rural else SIDE_WALK) if road else 0.0
		var s0 := _walk_trim(index, st.a)
		var s1: float = st.length - _walk_trim(index, st.b)
		if s1 - s0 < 0.5:
			s0 = st.length / 2.0
			s1 = s0
		# Positions des points : régulières, plus les passages piétons demandés.
		var marks: Array[float] = [s0]
		var steps := maxi(1, ceili((s1 - s0) / NODE_EVERY))
		for k in range(1, steps):
			marks.append(lerpf(s0, s1, float(k) / steps))
		if s1 > s0:
			marks.append(s1)
		var cross_at: Array[float] = []
		for f in st.crossings:
			var cs: float = clampf(float(f) * st.length, s0 + 1.0, s1 - 1.0)
			cross_at.append(cs)
			marks.append(cs)
		marks.sort()
		for side in sides:
			var letter := "L" if side > 0 else ("R" if side < 0 else "C")
			var prev := ""
			for k in marks.size():
				var s: float = marks[k]
				var p: Vector2 = net.point_at(index, s) + StreetNet.left_of(net.dir_at(index, s)) * side * offset
				var id := "%s:%s%d" % [st.id, letter, k]
				if terrain.is_wet(p) or _inside_taken(p):
					prev = ""
					continue
				nodes[id] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]
				if prev != "":
					var pp := Vector2(nodes[prev][0], nodes[prev][1])
					if not _segment_hits(pp, p):
						links.append("%s %s" % [prev, id])
					else:
						# Virage serré : la ligne droite frôle une maison, on ajoute un point au milieu de la courbe.
						var sm: float = (marks[k - 1] + s) / 2.0
						var pm: Vector2 = net.point_at(index, sm) + StreetNet.left_of(net.dir_at(index, sm)) * side * offset
						if not _inside_taken(pm) and not _segment_hits(pp, pm) and not _segment_hits(pm, p):
							nodes[id + "m"] = [snappedf(pm.x, 0.01), snappedf(pm.y, 0.01)]
							links.append("%s %s" % [prev, id + "m"])
							links.append("%s %s" % [id + "m", id])
				prev = id
				if k == 0 or k == marks.size() - 1:
					var node: String = st.a if k == 0 else st.b
					if not ends.has(node):
						ends[node] = []
					ends[node].append({"id": id, "pos": p, "street": index, "side": side})
		# Passages piétons demandés au milieu de la rue.
		if road:
			for cs in cross_at:
				var k := marks.find(cs)
				var a := "%s:L%d" % [st.id, k]
				var b := "%s:R%d" % [st.id, k]
				if nodes.has(a) and nodes.has(b):
					links.append("%s %s =" % [a, b])
	# Aux carrefours : on fait le tour, on relie les coins, on traverse chaque branche.
	for node: String in ends:
		var list: Array = ends[node]
		var c: Vector2 = net.nodes[node]
		list.sort_custom(func(x, y): return (x.pos - c).angle() < (y.pos - c).angle())
		var degree: int = net.at_node[node].size()
		if list.size() < 2:
			continue
		for k in list.size():
			if list.size() == 2 and k == 1:
				break
			var e1: Dictionary = list[k]
			var e2: Dictionary = list[(k + 1) % list.size()]
			if e1.id == e2.id:
				continue
			var same: bool = e1.street == e2.street
			if same:
				if degree == 2:
					continue
				links.append("%s %s =" % [e1.id, e2.id])
			elif not _segment_hits(e1.pos, e2.pos):
				links.append("%s %s" % [e1.id, e2.id])


func _walk_trim(index: int, node: String) -> float:
	var st: Dictionary = net.streets[index]
	var out := 0.0
	for other: int in net.at_node.get(node, []):
		if other == index:
			continue
		var o: Dictionary = net.streets[other]
		if o.rural:
			out = maxf(out, float(o.half) + 0.65)
		elif StreetNet.is_road(o):
			out = maxf(out, float(o.half) + SIDE_WALK)
		else:
			out = maxf(out, float(o.half) + 0.3)
	return out


## Point déjà pris (maison, réserve) : inutile d'y essayer une maison de cour.
func _point_taken(p: Vector2) -> bool:
	for index: int in _cells.get(Vector2i(floori(p.x / 10.0), floori(p.y / 10.0)), []):
		var t: Dictionary = _taken[index]
		if (t.box as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, t.poly):
			return true
	return false


func _inside_taken(p: Vector2) -> bool:
	for index: int in _cells.get(Vector2i(floori(p.x / 10.0), floori(p.y / 10.0)), []):
		if _taken[index].solid and Geometry2D.is_point_in_polygon(p, _taken[index].poly):
			return true
	return false


static func point_of(q: Variant) -> Vector2:
	return Vector2(q[0], q[1])
