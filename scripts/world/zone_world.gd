class_name ZoneWorld
extends RefCounted
## Transforme les données d'une zone en monde jouable : obstacles, chemins des passants, intérieurs.
## Garde aussi une copie géométrique simple des obstacles (rectangles, cercles) pour les vérifications
## rapides et les tests, sans passer par le moteur physique.

const WALL := 0.3
const COLLIDER_HEIGHT := 3.0
## Hauteur (m) de ce qui est assez bas pour être sauté, ou pour s'y tenir debout (étape 34) ; le reste
## (murs, arbres, réverbères…) arrête comme avant. Jamais moins de LOW_MIN : en dessous, on marcherait dessus.
const LOW := {"bench": 0.5, "bollard": 0.6, "flowerbed": 0.45, "planter": 0.65, "barrier": 1.0, "bush": 0.8, "hedge": 1.05,
	"garden": 0.8, "picnic": 0.75, "crate_pile": 0.9}
const LOW_MIN := 0.45
## Hauteur du trottoir au-dessus de la chaussée.
const CURB := 0.15
const CELL := 8.0

var zone: Dictionary
## Rues en courbes et relief des quartiers de format 2 (vides ailleurs).
var net: StreetNet
var terrain: Terrain
## Feux tricolores des grands carrefours.
var signals: TrafficSignals
## La voie du petit train (null : pas de train dans cette ville).
var rail: RailLine
## Obstacles : {kind: "rect", x, y, w, h, tag} ou {kind: "circle", x, y, r, tag}.
var colliders: Array[Dictionary] = []
## Points de chemin : id → {id, pos: Vector2, links: Array[String]}.
var nodes := {}
## Passages piétons : paires de Vector2.
var crossings: Array = []
## Passage piéton d'une liaison : "a|b" (et "b|a") → indice dans crossings.
var crossing_links := {}
## Intérieurs : {def, inner: Rect2, walls: Array[{rect: Rect2, side}], door_outside: Vector2}.
var interiors: Array[Dictionary] = []
var _walkable: Array[Rect2] = []
## Quartiers de format 2 (le trottoir y est partout hors des chaussées).
var _curved: Array[Rect2] = []
## Campagne (pas de trottoir : le sol est au ras de la route) et ville.
var _rural: Array[Rect2] = []
var _town: Array[Rect2] = []
## Quartiers à trottoirs (la ville sans le village perché).
var _kerbed: Array[Rect2] = []
## Index des obstacles et des points de chemin par case de CELL mètres.
var _cells := {}
var _node_cells := {}


func _init(zone_def: Dictionary) -> void:
	zone = CityGen.prepare(zone_def)
	net = zone.get("net", StreetNet.new({}))
	terrain = zone.get("terrain", Terrain.new({}, null))
	signals = TrafficSignals.new(zone.get("signals", []))
	rail = RailLine.of(net, terrain)
	if rail:
		signals.gates = rail.gates
	for d in districts_of(zone):
		if int(d.get("format", 2 if zone.has("streets") else 1)) == 2 and not d.get("inset", false):
			_curved.append(Rect2(d.x, d.y, d.w, d.h))
		if d.get("rural", false):
			_rural.append(Rect2(d.x, d.y, d.w, d.h))
		else:
			_town.append(Rect2(d.x, d.y, d.w, d.h))
			if not d.get("inset", false):
				_kerbed.append(Rect2(d.x, d.y, d.w, d.h))
	# Bords de la ville : un mur invisible partout où un côté de quartier ne touche pas un autre quartier.
	var list := districts_of(zone)
	for d in list:
		var r := Rect2(d.x, d.y, d.w, d.h)
		if d.get("inset", false):
			continue
		for side in ["n", "s", "w", "e"]:
			var horizontal: bool = side == "n" or side == "s"
			var length: float = r.size.x if horizontal else r.size.y
			var t := 0.0
			while t < length - 0.01:
				var piece := minf(4.0, length - t)
				var mid := t + piece / 2.0
				var probe: Vector2
				match side:
					"n": probe = Vector2(r.position.x + mid, r.position.y - 1)
					"s": probe = Vector2(r.position.x + mid, r.end.y + 1)
					"w": probe = Vector2(r.position.x - 1, r.position.y + mid)
					_: probe = Vector2(r.end.x + 1, r.position.y + mid)
				var open := false
				for o in list:
					if Rect2(o.x, o.y, o.w, o.h).has_point(probe):
						open = true
				# Vers le large, pas de mur : les bateaux passent (les rivages arrêtent les piétons).
				if side != "n" and _wet_edge(r, side, t, piece):
					open = true
				if not open:
					match side:
						"n": _add_rect(Rect2(r.position.x + t - 2, r.position.y - 2, piece + 4, 2), "bounds")
						"s": _add_rect(Rect2(r.position.x + t - 2, r.end.y, piece + 4, 2), "bounds")
						"w": _add_rect(Rect2(r.position.x - 2, r.position.y + t, 2, piece), "bounds")
						_: _add_rect(Rect2(r.end.x, r.position.y + t, 2, piece), "bounds")
				t += piece
	for b in zone.buildings:
		if b.has("rot"):
			colliders.append({"kind": "obox", "x": b.cx, "y": b.cy, "hw": float(b.w) / 2.0, "hh": float(b.h) / 2.0,
				"rot": deg_to_rad(float(b.rot)), "tag": "building"})
		else:
			_add_rect(Rect2(b.x, b.y, b.w, b.h), "building")
	# Limites dessinées (la crête au nord de la campagne) : on ne passe pas.
	for line: Array in zone.get("limits", []):
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			colliders.append({"kind": "obox", "x": (a.x + b.x) / 2.0, "y": (a.y + b.y) / 2.0, "hw": a.distance_to(b) / 2.0 + 0.5, "hh": 1.0,
				"rot": (b - a).angle(), "tag": "bounds"})
	_water_walls()
	# Clôtures des cours et des jardins.
	for w: Dictionary in zone.get("walls", []):
		var a := Vector2(w.ax, w.ay)
		var b := Vector2(w.bx, w.by)
		colliders.append({"kind": "obox", "x": (a.x + b.x) / 2.0, "y": (a.y + b.y) / 2.0, "hw": a.distance_to(b) / 2.0,
			"hh": 0.3 if w.kind == "hedge" else 0.15, "rot": (b - a).angle(), "tag": "yard_wall",
			"top": maxf(LOW_MIN, float(w.h) + 0.08)})
	for g in zone.ground:
		if g.kind == "water":
			_add_rect(Rect2(g.x, g.y, g.w, g.h), "water")
		elif g.kind in ["sidewalk", "plaza", "grass", "sand", "court", "boardwalk"]:
			_walkable.append(Rect2(g.x, g.y, g.w, g.h))
	# Arbres des bois et des vergers de la campagne (listes compactes, RuralFill).
	for family: String in zone.get("woods", {}):
		var flat: PackedFloat32Array = zone.woods[family]
		var trunk: float = RuralFill.TRUNK.get(family, 0.3)
		if trunk <= 0.0:
			continue
		for i in range(0, flat.size(), 4):
			colliders.append({"kind": "circle", "x": flat[i], "y": flat[i + 1], "r": trunk * flat[i + 2], "tag": "tree"})
	for i in zone.props.size():
		for c in prop_colliders(zone.props[i]):
			c.prop = i
			colliders.append(c)
	for def: Dictionary in (zone.interiors as Array) + HALLS.build(zone.interiors):
		var it := _build_interior(def)
		interiors.append(it)
		if def.get("shell", false):
			# Une façade de grand intérieur (étape 41) : plein, sauf un petit porche derrière la porte.
			it.inner = Rect2((it.door_outside as Vector2) - Vector2(0, 0.8 + WALL), Vector2.ZERO)
			var gate := door_rect(it)
			var deep := WALL + HALLS.PORCH
			_add_rect(Rect2(def.x + WALL, def.y + WALL, def.w - 2.0 * WALL, def.h - WALL - deep), "building")
			_add_rect(Rect2(def.x + WALL, def.y + def.h - deep, gate.position.x - def.x - WALL, HALLS.PORCH), "building")
			_add_rect(Rect2(gate.end.x, def.y + def.h - deep, def.x + def.w - WALL - gate.end.x, HALLS.PORCH), "building")
		elif def.has("hall"):
			# Le palier derrière la porte de la salle : on n'ira pas plus loin.
			var gates := [door_rect(it)]
			for f: Dictionary in def.furniture:
				if f.kind == "exit_b":
					gates.append(Rect2(f.x, f.y, f.w, f.h))
			for gate: Rect2 in gates:
				_add_rect(Rect2(gate.position.x - WALL, gate.end.y, WALL, HALLS.LANDING), "wall")
				_add_rect(Rect2(gate.end.x, gate.end.y, WALL, HALLS.LANDING), "wall")
				_add_rect(Rect2(gate.position.x - WALL, gate.end.y + HALLS.LANDING, gate.size.x + 2.0 * WALL, WALL), "wall")
		for w in it.walls:
			_add_rect(w.rect, "wall")
		for f in def.furniture:
			if f.kind in DOOR_KINDS:
				# Porte qui s'ouvre (casses) : l'entrée est ouverte au départ, les autres fermées.
				var key: String = def.id + ":" + String(f.kind)
				var dc := {"kind": "rect", "x": f.x, "y": f.y, "w": f.w, "h": f.h, "tag": f.kind, "door": key, "off": f.kind in ["gate", "exit", "exit_b"]}
				doors[key] = dc
				colliders.append(dc)
				continue
			# On marche sur le tapis.
			if f.kind in FLOOR_KINDS:
				continue
			_add_rect(Rect2(f.x, f.y, f.w, f.h), f.kind)
		if def.get("home", false):
			# Le studio (étape 19) : porte fermée à clé tant qu'il n'est pas acheté ; box du garage.
			var key: String = def.id + ":home_door"
			var gr := door_rect(it)
			var dc := {"kind": "rect", "x": gr.position.x, "y": gr.position.y, "w": gr.size.x, "h": gr.size.y, "tag": "home_door", "door": key, "off": false}
			doors[key] = dc
			colliders.append(dc)
		if def.has("garage"):
			# Box fermé du studio et de la carrosserie : un volume plein.
			var box: Dictionary = def.garage.box
			_add_rect(Rect2(box.x, box.y, box.w, box.h), "wall")
		if def.has("hangar"):
			# Hangar du port (étape 22) : grande porte coulissante, fermée la nuit.
			var key: String = def.id + ":hangar_door"
			var gr := door_rect(it)
			var dc := {"kind": "rect", "x": gr.position.x, "y": gr.position.y, "w": gr.size.x, "h": gr.size.y, "tag": "hangar_door", "door": key, "off": true}
			doors[key] = dc
			colliders.append(dc)
		if def.has("keeper"):
			colliders.append({"kind": "circle", "x": def.keeper.x, "y": def.keeper.y, "r": 0.35, "tag": "keeper"})

	var garage: Dictionary = zone.get("chop_shop", {})
	if garage.has("keeper"):
		colliders.append({"kind": "circle", "x": garage.keeper.x, "y": garage.keeper.y, "r": 0.35, "tag": "keeper"})
	for c in zone.get("jobs", {}).get("contacts", []) + zone.get("fences", []):
		colliders.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.35, "tag": "keeper"})

	_index_colliders()
	for id in zone.walk_nodes:
		var p: Array = zone.walk_nodes[id]
		nodes[id] = {"id": id, "pos": Vector2(p[0], p[1]), "links": []}
		_index_node(id)
	for raw: String in zone.walk_links:
		var parts := raw.strip_edges().split(" ", false)
		# « a ~ » : relier a au trottoir (chemin généré) le plus proche que l'on peut rejoindre tout droit.
		if parts.size() > 1 and parts[1] == "~":
			var target := _nearest_generated(nodes[parts[0]].pos) if nodes.has(parts[0]) else ""
			if target == "" and nodes.has(parts[0]):
				target = _route_to_generated(parts[0])
			if target == "":
				push_warning("Chemin « %s » : aucun trottoir proche." % raw)
				continue
			parts[1] = target
		assert(nodes.has(parts[0]) and nodes.has(parts[1]), "Chemin inconnu : " + raw)
		nodes[parts[0]].links.append(parts[1])
		nodes[parts[1]].links.append(parts[0])
		if parts.size() > 2 and parts[2] == "=":
			crossing_links[parts[0] + "|" + parts[1]] = crossings.size()
			crossing_links[parts[1] + "|" + parts[0]] = crossings.size()
			crossings.append([nodes[parts[0]].pos, nodes[parts[1]].pos])
	halls = Halls.new(self)


## Le long de l'eau des quartiers en relief : un mur invisible là où le sol passe sous l'eau
## (au pied du quai, un peu plus loin sur les rochers et la plage).
## Tout le morceau de bord de la ville (côté side, de t à t + piece) est-il en mer ?
func _wet_edge(r: Rect2, side: String, t: float, piece: float) -> bool:
	for k: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var o := t + piece * k
		var p := Vector2(r.position.x + clampf(o, 1.0, r.size.x - 1.0), r.end.y - 1.0)
		if side == "e":
			p = Vector2(r.end.x - 1.0, r.position.y + clampf(o, 1.0, r.size.y - 1.0))
		elif side == "w":
			p = Vector2(r.position.x + 1.0, r.position.y + clampf(o, 1.0, r.size.y - 1.0))
		if not terrain.is_wet(p):
			return false
	return true


func _water_walls() -> void:
	const REACH := {"quay": 0.4, "rock": 0.9, "beach": 2.2}
	for w in terrain.waters:
		var poly: PackedVector2Array = w.poly
		for e in poly.size():
			var a := poly[e]
			var b := poly[(e + 1) % poly.size()]
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var dir := (b - a) / len
			var into := Vector2(dir.y, -dir.x)
			if not Geometry2D.is_point_in_polygon((a + b) / 2.0 + into * 0.5, poly):
				into = -into
			var off: float = REACH.get(String(w.kinds[e]), 0.4)
			# Par morceaux de 4 m : seulement là où il y a de la terre derrière.
			var pieces := maxi(1, ceili(len / 4.0))
			for k in pieces:
				var m := a + dir * (k + 0.5) * len / pieces
				if not is_curved(m) or terrain.is_wet(m - into * 1.5):
					continue
				var c := m + into * (off + 0.3)
				colliders.append({"kind": "obox", "x": c.x, "y": c.y, "hw": len / pieces / 2.0 + 0.3, "hh": 0.3,
					"rot": dir.angle(), "tag": "water", "shore": String(w.kinds[e])})


## Portes des casses (étape 17) : entrée de la boutique (fermée la nuit), porte du personnel, coffre.
const DOOR_KINDS := ["gate", "exit", "exit_b", "staff_door", "guard_door", "tech_door", "sas_door", "vault_door"]
const FLOOR_KINDS := ["rug", "hl_dance", "hl_hatch", "hl_mark", "hl_chair"]
const HALLS := preload("res://data/halls.gd")
## Les grands intérieurs, posés à part (étape 41).
var halls: Halls
## « id de la boutique:sorte » → l'obstacle (off : porte ouverte).
var doors := {}
var door_shapes := {}


## L'emprise d'une porte (« lieu:sorte »).
func door_box(key: String) -> Rect2:
	return Rect2(doors[key].x, doors[key].y, doors[key].w, doors[key].h) if doors.has(key) else Rect2()


func set_door(key: String, open: bool) -> void:
	if not doors.has(key):
		return
	doors[key].off = open
	for shape: CollisionShape3D in door_shapes.get(key, []):
		shape.disabled = open


## L'ouverture de la porte d'une boutique (dans l'épaisseur du mur de façade).
static func door_rect(it: Dictionary) -> Rect2:
	var def: Dictionary = it.def
	var out: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(def.door.side)]
	var gap: Vector2 = (it.door_outside as Vector2) - out * (0.8 + WALL / 2.0)
	var half := float(def.door.width) / 2.0
	var along := Vector2(absf(out.y), absf(out.x))
	var a := gap - along * half - out * WALL / 2.0
	var b := gap + along * half + out * WALL / 2.0
	return Rect2(a, Vector2.ZERO).expand(b)


func door_open(key: String) -> bool:
	return doors.has(key) and bool(doors[key].off)


func _add_rect(r: Rect2, tag: String) -> void:
	colliders.append({"kind": "rect", "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "tag": tag})


static func collider_box(c: Dictionary) -> Rect2:
	match c.kind:
		"circle":
			return Rect2(c.x - c.r, c.y - c.r, c.r * 2, c.r * 2)
		"obox":
			var e: float = absf(cos(c.rot)) * c.hw + absf(sin(c.rot)) * c.hh
			var f: float = absf(sin(c.rot)) * c.hw + absf(cos(c.rot)) * c.hh
			return Rect2(c.x - e, c.y - f, e * 2, f * 2)
	return Rect2(c.x, c.y, c.w, c.h)


func _index_colliders() -> void:
	_cells.clear()
	for i in colliders.size():
		var box := collider_box(colliders[i])
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
				var key := Vector2i(x, y)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(i)


func _index_node(id: String) -> void:
	var p: Vector2 = nodes[id].pos
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _node_cells.has(key):
		_node_cells[key] = []
	_node_cells[key].append(id)


## Le point de chemin généré (trottoir) le plus proche de p, joignable tout droit ("" sinon).
func _nearest_generated(p: Vector2) -> String:
	# Les points de trottoir les plus proches d'abord ; on garde le premier qu'on rejoint tout droit.
	var cands := []
	var cx := floori(p.x / CELL)
	var cy := floori(p.y / CELL)
	for x in range(cx - 8, cx + 9):
		for y in range(cy - 8, cy + 9):
			for id: String in _node_cells.get(Vector2i(x, y), []):
				if id.contains(":"):
					var d: float = nodes[id].pos.distance_to(p)
					if d < 64.0:
						cands.append([d, id])
	cands.sort_custom(func(u, v): return u[0] < v[0])
	for c in cands.slice(0, 40):
		if clear_path(p, nodes[c[1]].pos, 0.34):
			return c[1]
	return ""


## Quand aucun trottoir n'est en vue : cherche un détour (grille de 1 m autour du point),
## ajoute les points du détour au graphe et rend le premier (relié de proche en proche au trottoir).
func _route_to_generated(id: String) -> String:
	const R := 60
	var p: Vector2 = nodes[id].pos
	var start := Vector2i(roundi(p.x), roundi(p.y))
	var goals := {}
	var cx := floori(p.x / CELL)
	var cy := floori(p.y / CELL)
	for x in range(cx - 9, cx + 10):
		for y in range(cy - 9, cy + 10):
			for nid: String in _node_cells.get(Vector2i(x, y), []):
				if nid.contains(":"):
					var q: Vector2 = nodes[nid].pos
					goals[Vector2i(roundi(q.x), roundi(q.y))] = nid
	var came := {start: start}
	var queue := [start]
	var head := 0
	var found := Vector2i(-99999, -99999)
	var found_from := Vector2i.ZERO
	const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		# Un point de trottoir tout près, joignable tout droit (sa case peut être occupée par un réverbère).
		for gx in range(-1, 2):
			for gy in range(-1, 2):
				var g := c + Vector2i(gx, gy)
				if found.x == -99999 and goals.has(g) and clear_path(Vector2(c), nodes[goals[g]].pos, 0.34):
					found = g
					found_from = c
		if found.x != -99999:
			break
		for d: Vector2i in DIRS:
			var n: Vector2i = c + d
			if came.has(n) or absi(n.x - start.x) > R or absi(n.y - start.y) > R:
				continue
			if blocked(Vector2(n), 0.38):
				came[n] = n  # marqué, sans parent utile
				continue
			came[n] = c
			queue.append(n)
	if found.x == -99999:
		return ""
	# Chemin de la case trouvée jusqu'au départ, puis raccourci (on saute les points visibles).
	var path: Array[Vector2] = [nodes[goals[found]].pos, Vector2(found_from)]
	var c := found_from
	while c != start:
		c = came[c]
		path.append(Vector2(c))
	path[path.size() - 1] = p
	path.reverse()
	var keep: Array[Vector2] = [p]
	var i := 0
	while i < path.size() - 1:
		var j := path.size() - 1
		while j > i + 1 and not clear_path(path[i], path[j], 0.34):
			j -= 1
		keep.append(path[j])
		i = j
	# keep : p, détours..., trottoir. On chaîne les détours entre eux et au trottoir.
	var prev: String = goals[found]
	for k in range(keep.size() - 2, 0, -1):
		var nid := "%s~%d" % [id, k]
		nodes[nid] = {"id": nid, "pos": keep[k], "links": [prev]}
		nodes[prev].links.append(nid)
		_index_node(nid)
		prev = nid
	return prev


## Tourne un décalage local de rot degrés (0 = rien).
static func rotate_local(l: Vector2, rot_deg: float) -> Vector2:
	return l.rotated(deg_to_rad(rot_deg))


static func _rect_around(c: Vector2, w: float, h: float, rot: float, tag: String) -> Dictionary:
	var quarter := int(round(rot / 90.0)) % 2 != 0
	var W := h if quarter else w
	var H := w if quarter else h
	return {"kind": "rect", "x": c.x - W / 2, "y": c.y - H / 2, "w": W, "h": H, "tag": tag}


## Rectangle tourné d'un angle quelconque (objets des cours).
static func _obox(c: Vector2, w: float, h: float, rot: float, tag: String) -> Dictionary:
	return {"kind": "obox", "x": c.x, "y": c.y, "hw": w / 2.0, "hh": h / 2.0, "rot": deg_to_rad(rot), "tag": tag}


## Objets du port (étape 21) : largeur et profondeur, ou rayon.
const PORT_BOXES := {
	"guard_booth": [2.7, 2.1], "port_office": [6.2, 2.7], "logs": [6.2, 3.5], "steel_coils": [4.2, 1.5], "cable_drum": [1.8, 1.0],
	"big_bags": [2.1, 1.0], "pallet_pile": [1.25, 1.05], "truck": [13.0, 2.6], "fishing_nets": [2.6, 1.4], "fish_crates": [2.2, 0.6], "jersey": [2.9, 0.62],
	"container": [6.06, 2.44], "dock_crates": [2.0, 1.0],
}
const RURAL_BOXES := {"farm_shed": [9.0, 0.5, 0.0, -3.4], "sheepfold": [18.0, 7.0], "hen_house": [2.3, 1.7], "hay_cart": [3.4, 2.0],
	"farm_trough": [2.4, 0.8], "firewood": [1.9, 0.6], "wine_barrels": [3.2, 1.2], "beehives": [3.2, 0.8], "greenhouse": [8.2, 26.2], "chapel": [6.2, 11.6, 0.0, -0.8]}
const RURAL_ROUND := {"farm_silo": 1.75, "windmill": 3.35, "borie": 2.15, "well": 1.15, "dung": 1.9, "scarecrow": 0.2, "signpost": 0.15, "bale": 0.72, "milk_cans": 0.5}
const PORT_ROUND := {"silo": 3.6, "big_tank": 5.8, "light_mast": 0.7, "ck_mast": 0.42, "big_bollard": 0.42}


## Obstacles d'un objet du décor.
static func prop_colliders(p: Dictionary) -> Array[Dictionary]:
	var rot: float = p.get("rot", 0)
	var c := Vector2(p.x, p.y)
	var out: Array[Dictionary] = []
	if PORT_BOXES.has(p.type):
		var size: Array = PORT_BOXES[p.type]
		out.append(_obox(c, size[0], size[1], rot, "port"))
		return out
	if RURAL_BOXES.has(p.type):
		var rb: Array = RURAL_BOXES[p.type]
		out.append(_obox(c + (rotate_local(Vector2(rb[2], rb[3]), rot) if rb.size() > 2 else Vector2.ZERO), rb[0], rb[1], rot, "farm"))
		return out
	if RURAL_ROUND.has(p.type):
		out.append({"kind": "circle", "x": c.x, "y": c.y, "r": float(RURAL_ROUND[p.type]) * float(p.get("size", 1.0)), "tag": "farm"})
		return out
	if p.type == "barn":
		# Grange ouverte au sud : le mur du fond, les deux pignons et les piliers.
		for part: Array in [[0.0, -5.25, 18.0, 0.5], [-8.75, 0.0, 0.5, 10.8], [8.75, 0.0, 0.5, 10.8], [-3.0, 5.05, 0.7, 0.7], [3.0, 5.05, 0.7, 0.7]]:
			out.append(_obox(c + rotate_local(Vector2(part[0], part[1]), rot), part[2], part[3], rot, "farm"))
		return out
	if PORT_ROUND.has(p.type):
		out.append({"kind": "circle", "x": c.x, "y": c.y, "r": PORT_ROUND[p.type], "tag": "port"})
		return out
	match p.type:
		"port_fence":
			out.append(_obox(c, float(p.get("size", 3.0)), 0.2, rot, "fence"))
		"crane_leg":
			out.append(_obox(c, p.w, p.h, rot, "port"))
		"port_arch":
			for sx in [-7.0, 7.0]:
				var q := c + rotate_local(Vector2(sx, 0), rot)
				out.append({"kind": "circle", "x": q.x, "y": q.y, "r": 0.6, "tag": "pole"})
		"boom_gate":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.3, "tag": "pole"})
		"tree":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.45 if float(p.get("size", 1.0)) > 0.85 else 0.3, "tag": "tree"})
		"pool":
			out.append(_obox(c, float(p.w) + 0.4, float(p.h) + 0.4, rot, "pool"))
		"shed":
			out.append(_obox(c, 2.0, 1.5, rot, "hut"))
		"pallets", "drums":
			out.append(_obox(c, 1.4, 1.1, rot, "crate_pile"))
		"garden_table":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.6, "tag": "garden"})
		"vespa":
			out.append(_obox(c, 1.4, 0.5, rot, "garden"))
		"pot":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.22, "tag": "garden"})
		"belvedere":
			# Un garde-corps de fer, le long de x.
			out.append(_obox(c, float(p.size), 0.16, rot, "garden"))
		"gare":
			out.append(_obox(c + Vector2(0, 0), 35.4, 9.6, rot, "house"))
			for k in 9:
				out.append({"kind": "circle", "x": c.x - 16.4 + k * 4.1, "y": c.y + 7.7, "r": 0.2, "tag": "lamp_post"})
		"ck_stand":
			out.append(_obox(c + Vector2(0, 0.7), 22.4, 8.2, rot, "house"))
		"ck_tower":
			out.append(_obox(c, 5.2, 4.4, rot, "house"))
		"ck_pits":
			# Quatre boxes ouverts : le mur du fond et les cloisons.
			out.append(_obox(c + Vector2(0, -3.85), 28.8, 0.5, rot, "house"))
			for k in 5:
				out.append(_obox(c + Vector2(-14.4 + k * 7.2, 0), 0.7, 8.2, rot, "house"))
			for k in 4:
				out.append(_obox(c + Vector2(-11.1 + k * 7.2, -3.3), 3.0, 0.8, rot, "house"))
		"ck_arch":
			for s: float in [-1.0, 1.0]:
				out.append({"kind": "circle", "x": c.x + s * 4.9, "y": c.y, "r": 0.85, "tag": "garden"})
		"ck_gantry":
			for s: float in [-1.0, 1.0]:
				out.append(_obox(c + Vector2(0, s * 7.0), 1.4, 1.2, rot, "garden"))
		"ck_lorry":
			out.append(_obox(c, 8.1, 2.5, rot, "garden"))
		"piece":
			if float(p.get("r", 0.0)) > 0.0:
				out.append({"kind": "circle", "x": c.x, "y": c.y, "r": float(p.r), "tag": "garden"})
		"laundry", "veg_row":
			if p.type == "laundry":
				out.append(_obox(c, float(p.get("size", 3.0)), 0.4, rot, "garden"))
				out[-1].top = COLLIDER_HEIGHT
		"swing":
			out.append(_obox(c, 2.6, 1.0, rot, "garden"))
			out[-1].top = COLLIDER_HEIGHT
		"rock":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.85 * float(p.get("size", 1.0)), "tag": "rock"})
		"newsstand":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 1.5, "tag": "kiosk"})
		"morris":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.75, "tag": "kiosk"})
		"tub":
			out.append(_obox(c, 1.15, 1.15, rot, "planter"))
		"recycling":
			out.append(_obox(c, 4.2, 1.3, rot, "dumpster"))
		"bike_rack":
			out.append(_obox(c, 1.9, 0.8, rot, "pole"))
		"lamp":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.16, "tag": "lamp"})
		"traffic_light":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.14, "tag": "lamp"})
		"sign":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.08, "tag": "lamp"})
		"bin":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.24, "tag": "bin"})
		"cafe_table":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.55, "tag": "terrace"})
		"bollard":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.2, "tag": "bollard"})
		"fountain":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": p.get("size", 3.0), "tag": "fountain"})
		"flowerbed":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": p.get("size", 1.0), "tag": "flowerbed"})
		"kiosk":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": p.get("size", 1.2), "tag": "kiosk"})
		"bench":
			out.append(_rect_around(c, 1.8, 0.6, rot, "bench"))
		"stall":
			out.append(_obox(c, 2.6, 1.5, rot, "stall"))
		"barrier":
			out.append(_rect_around(c, p.get("size", 4.0), 0.4, rot, "barrier"))
		"bush":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": float(p.get("size", 0.7)) * 0.9, "tag": "bush"})
		"planter":
			out.append(_rect_around(c, 1.2, 1.2, rot, "planter"))
		"hedge":
			out.append(_rect_around(c, p.get("size", 4.0), 0.8, rot, "hedge"))
		"crates":
			out.append(_rect_around(c, 1.6, 1.6, rot, "crates"))
		"palm":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.3, "tag": "tree"})
		"parasol":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.1, "tag": "parasol"})
		"lifeguard":
			out.append(_rect_around(c, 2.0, 2.0, rot, "lifeguard"))
		"volley":
			var half: float = float(p.get("size", 7.0)) / 2.0
			for sx in [-half, half]:
				var q := c + rotate_local(Vector2(sx, 0), rot)
				out.append({"kind": "circle", "x": q.x, "y": q.y, "r": 0.12, "tag": "pole"})
		"icecream":
			out.append(_rect_around(c, 1.6, 1.0, rot, "cart"))
		"hut":
			out.append(_rect_around(c, 2.1, 2.1, rot, "hut"))
		"fence":
			out.append(_rect_around(c, p.get("size", 6.0), 0.2, rot, "fence"))
		"dumpster":
			out.append(_rect_around(c, 1.9, 1.2, rot, "dumpster"))
		"hoop":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.15, "tag": "pole"})
		"ramp":
			out.append(_rect_around(c, 3.0, 3.0, rot, "ramp"))
		"billboard":
			var third: float = float(p.get("size", 6.0)) / 3.0
			for sx in [-third, third]:
				var q := c + rotate_local(Vector2(sx, 0), rot)
				out.append({"kind": "circle", "x": q.x, "y": q.y, "r": 0.15, "tag": "pole"})
		"picnic":
			out.append(_rect_around(c, 1.9, 1.8, rot, "picnic"))
		"bus_shelter":
			# Le dos de l'abri et son banc, à l'opposé de la rue ; le panneau du bout.
			out.append(_obox(c + rotate_local(Vector2(0, -0.2), rot), 3.0, 0.44, rot, "bus_stop"))
			out.append(_obox(c + rotate_local(Vector2(1.45, 0.1), rot), 0.12, 0.8, rot, "bus_stop"))
		"bus_pole":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.08, "tag": "lamp"})
	return out


func _build_interior(def: Dictionary) -> Dictionary:
	var x: float = def.x
	var y: float = def.y
	var w: float = def.w
	var h: float = def.h
	var t := WALL
	var walls: Array[Dictionary] = []
	var door_outside := Vector2(x + w / 2, y + h + 1)
	var sides := {
		"n": Rect2(x, y, w, t), "s": Rect2(x, y + h - t, w, t),
		"w": Rect2(x, y, t, h), "e": Rect2(x + w - t, y, t, h),
	}
	for side in sides:
		var r: Rect2 = sides[side]
		if side != def.door.side:
			walls.append({"rect": r, "side": side})
			continue
		var horizontal: bool = side == "n" or side == "s"
		var length := r.size.x if horizontal else r.size.y
		var start: float = (r.position.x if horizontal else r.position.y) + length * def.door.at - def.door.width / 2.0
		var end: float = start + def.door.width
		if horizontal:
			walls.append({"rect": Rect2(r.position.x, r.position.y, start - r.position.x, t), "side": side})
			walls.append({"rect": Rect2(end, r.position.y, r.end.x - end, t), "side": side})
			door_outside = Vector2((start + end) / 2, y + h + 0.8 if side == "s" else y - 0.8)
		else:
			walls.append({"rect": Rect2(r.position.x, r.position.y, t, start - r.position.y), "side": side})
			walls.append({"rect": Rect2(r.position.x, end, t, r.end.y - end), "side": side})
			door_outside = Vector2(x + w + 0.8 if side == "e" else x - 0.8, (start + end) / 2)
	# Une deuxième ouverture au sud (la porte du personnel) : le mur s'y coupe en deux.
	for f: Dictionary in def.get("furniture", []):
		if f.kind != "exit_b":
			continue
		for k in walls.size():
			var r: Rect2 = walls[k].rect
			if walls[k].side == "s" and r.position.x < f.x and r.end.x > f.x + f.w:
				walls[k].rect = Rect2(r.position.x, r.position.y, f.x - r.position.x, t)
				walls.append({"rect": Rect2(f.x + f.w, r.position.y, r.end.x - f.x - f.w, t), "side": "s"})
				break
	return {"def": def, "inner": Rect2(x + t, y + t, w - 2 * t, h - 2 * t), "walls": walls, "door_outside": door_outside}


# ———————————————————————— Questions sur le monde ————————————————————————

## Trottoir ou place (là où les passants se sentent en sécurité).
## Les quartiers (rectangles) de la carte ; une zone seule = un rectangle de 0 à sa taille.
static func districts_of(z: Dictionary) -> Array:
	var list: Array = z.get("districts", [])
	if list.is_empty():
		return [{"id": z.get("id", "zone"), "x": 0.0, "y": 0.0, "w": float(z.width), "h": float(z.height)}]
	return list


## Côtés d'un quartier collés à un autre quartier : {n, s, e, w}.
static func neighbours(z: Dictionary, d: Dictionary) -> Dictionary:
	var r := Rect2(d.x, d.y, d.w, d.h)
	var c := r.get_center()
	var probe := {"n": Vector2(c.x, r.position.y - 1), "s": Vector2(c.x, r.end.y + 1),
		"w": Vector2(r.position.x - 1, c.y), "e": Vector2(r.end.x + 1, c.y)}
	var out := {}
	for side in probe:
		out[side] = false
		for o in districts_of(z):
			if Rect2(o.x, o.y, o.w, o.h).has_point(probe[side]):
				out[side] = true
	return out


## Index du quartier qui contient p (0 s'il n'y en a pas).
static func district_index(z: Dictionary, p: Vector2) -> int:
	var list := districts_of(z)
	var found := -1
	for i in list.size():
		var d: Dictionary = list[i]
		if Rect2(d.x, d.y, d.w, d.h).has_point(p):
			# Un village posé dans la campagne passe avant elle.
			if d.get("inset", false):
				return i
			if found < 0:
				found = i
	return maxi(0, found)


func is_sidewalk(p: Vector2) -> bool:
	for r in _curved:
		if r.has_point(p):
			return not net.on_street(p) and not terrain.is_wet(p)
	for r in _walkable:
		if r.has_point(p):
			return true
	return false


## Indice du passage piéton entre deux points de chemin, ou -1.
func crossing_between(a: String, b: String) -> int:
	return crossing_links.get(a + "|" + b, -1)


func interior_at(p: Vector2) -> Variant:
	if halls and halls.at(p) >= 0:
		# Une grande salle (étape 41) : elle-même et le palier derrière sa porte.
		return halls.hall(p).get("it")
	for it in interiors:
		# (Le porche d'une façade n'est pas une pièce : la salle est ailleurs.)
		if (it.inner as Rect2).has_point(p) and not it.def.get("shell", false):
			return it
	return null


## Où se posent les pieds à l'écran : le plancher d'une boutique est une petite marche au-dessus du trottoir (sans
## elle, les semelles s'enfonçaient de dix centimètres). Les hangars sont de plain-pied.
const SILL := 0.13
## Le plancher des grandes salles, posées sur un sol tout plat.
const SILL_HALL := 0.26

func sill_at(p: Vector2) -> float:
	var room = interior_at(p)
	if room == null or room.def.has("hangar"):
		return 0.0
	return SILL_HALL if halls and halls.at(p) >= 0 else SILL


func feet_at(p: Vector2) -> float:
	return ground_at(p) + sill_at(p)


## Sol sous les pieds (sons de pas, étape 18) : "tile" (intérieur), "wood", "sand", "grass",
## "asphalt" (chaussée) ou "stone" (trottoirs, places, escaliers : la pierre par défaut).
func surface_at(p: Vector2) -> String:
	var room = interior_at(p)
	if room != null:
		return "stone" if room.def.has("hangar") else "tile"
	if _landuse.is_empty():
		for l: Dictionary in zone.get("landuse", []):
			var pts := PackedVector2Array()
			for q in l.poly:
				pts.append(Vector2(q[0], q[1]))
			var box := Rect2(pts[0], Vector2.ZERO)
			for q in pts:
				box = box.expand(q)
			_landuse.append({"kind": String(l.kind), "poly": pts, "box": box})
		if _landuse.is_empty():
			_landuse.append({"kind": "", "poly": PackedVector2Array(), "box": Rect2()})
	if _landuse_cells.is_empty():
		for i in _landuse.size():
			var b: Rect2 = _landuse[i].box
			for x in range(floori(b.position.x / 32.0), floori(b.end.x / 32.0) + 1):
				for y in range(floori(b.position.y / 32.0), floori(b.end.y / 32.0) + 1):
					if not _landuse_cells.has(Vector2i(x, y)):
						_landuse_cells[Vector2i(x, y)] = []
					_landuse_cells[Vector2i(x, y)].append(i)
	for li: int in _landuse_cells.get(Vector2i(floori(p.x / 32.0), floori(p.y / 32.0)), []):
		var l: Dictionary = _landuse[li]
		if String(l.kind).begins_with("crop_") and (l.box as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, l.poly):
			return "field"
		if (l.box as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, l.poly):
			match l.kind:
				"boardwalk": return "wood"
				"sand": return "sand"
				"grass", "yard", "burnt": return "grass"
				"farmyard", "gravel": return "dirt"
				"forecourt": return "asphalt"
	for g in zone.ground:
		if Rect2(g.x, g.y, g.w, g.h).has_point(p):
			match String(g.kind):
				"boardwalk": return "wood"
				"sand": return "sand"
				"grass": return "grass"
	if is_curved(p):
		if net.on_street(p):
			return "asphalt"
		if net.on_kind(p, "circuit", 0.9):
			return "asphalt"
		if is_rural(p):
			return "dirt" if net.on_street(p, 0.0, true) else "grass"
		return "stone" if in_town(p) else "grass"
	return "stone" if is_sidewalk(p) else "asphalt"


var _landuse: Array = []
## Case de 32 m → zones (indices de _landuse).
var _landuse_cells := {}


## Sol de ville (rues, trottoirs, cours) ou nature au-delà (BlockFill, zone.urban).
func in_town(p: Vector2) -> bool:
	var u: Dictionary = zone.get("urban", {})
	if u.is_empty():
		return true
	var i := floori((p.x - float(u.ox)) / float(u.step))
	var j := floori((p.y - float(u.oy)) / float(u.step))
	return i >= 0 and j >= 0 and i < int(u.cols) and j < int(u.rows) and int(u.kind[j * int(u.cols) + i]) > 0


## Hauteur du sol où l'on pose les pieds (trottoir compris).
func ground_at(p: Vector2) -> float:
	return relief_at(p) + (curb_at(p) if is_sidewalk(p) else 0.0)


## Hauteur du trottoir et du sol hors des rues au-dessus de la chaussée : 15 cm en ville, rien à la
## campagne (raccord en douceur aux portes de la ville).
func curb_at(p: Vector2) -> float:
	var out := false
	for r in _rural:
		if r.has_point(p):
			out = true
			break
	if not out:
		return CURB
	var d := INF
	# (Le village n'est pas dans _kerbed : ses ruelles sont au ras du sol, comme les champs autour.)
	for r in _kerbed:
		d = minf(d, p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))))
		if d < 0.01:
			break
	return CURB * clampf(1.0 - d / 12.0, 0.0, 1.0)


## Le relief, corrigé pour ce qui est modelé « posé sur un trottoir » (tout le décor) : au ras du sol à la campagne.
func base_at(p: Vector2) -> float:
	return relief_at(p) - CURB + curb_at(p)


## Dans la ville proprement dite (ni campagne ni village) ? Sans campagne dans les données : partout.
func in_city(p: Vector2) -> bool:
	if _rural.is_empty():
		return true
	for r in _kerbed:
		if r.has_point(p):
			return true
	return false


## Hors de la ville et du village ?
func is_rural(p: Vector2) -> bool:
	for r in _town:
		if r.has_point(p):
			return false
	for r in _rural:
		if r.has_point(p):
			return true
	return false


## Le quartier où l'on est (données), {} hors de la carte.
func district(p: Vector2) -> Dictionary:
	return districts_of(zone)[district_index(zone, p)]


## Hauteur du terrain nu (0 dans les anciens quartiers, plats).
func relief_at(p: Vector2) -> float:
	for r in _curved:
		if r.has_point(p):
			return terrain.height(p)
	return 0.0


## Ce point est dans un quartier dessiné en courbes (format 2).
func is_curved(p: Vector2) -> bool:
	for r in _curved:
		if r.has_point(p):
			return true
	return false


## Vecteur qui sort le cercle (p, r) de l'obstacle c, ou Vector2.ZERO s'il n'y a pas contact.
static func push_out(p: Vector2, r: float, c: Dictionary) -> Vector2:
	if c.kind == "obox":
		var local := (p - Vector2(c.x, c.y)).rotated(-float(c.rot))
		var out := push_out(local, r, {"kind": "rect", "x": -c.hw, "y": -c.hh, "w": c.hw * 2.0, "h": c.hh * 2.0})
		return out.rotated(float(c.rot))
	if c.kind == "circle":
		var d := p - Vector2(c.x, c.y)
		var m: float = r + c.r
		if d.length_squared() >= m * m:
			return Vector2.ZERO
		if d.length() < 1e-6:
			return Vector2(m, 0)
		return d.normalized() * (m - d.length())
	var closest := Vector2(clampf(p.x, c.x, c.x + c.w), clampf(p.y, c.y, c.y + c.h))
	var d := p - closest
	if d.length_squared() > 1e-12:
		if d.length_squared() >= r * r:
			return Vector2.ZERO
		return d.normalized() * (r - d.length())
	# Centre à l'intérieur : sortir par le côté le plus proche.
	var left: float = p.x - c.x
	var right: float = c.x + c.w - p.x
	var top: float = p.y - c.y
	var bottom: float = c.y + c.h - p.y
	var m := minf(minf(left, right), minf(top, bottom))
	if m == left:
		return Vector2(-(left + r), 0)
	if m == right:
		return Vector2(right + r, 0)
	if m == top:
		return Vector2(0, -(top + r))
	return Vector2(0, bottom + r)


## La ville a pu changer depuis la sauvegarde : si p est dans une maison ou enfermé dans une cour, le
## point de trottoir le plus proche ; sinon p.
func free_spot(p: Vector2) -> Vector2:
	if interior_at(p) != null:
		return p
	if not blocked(p, 0.25):
		if not in_town(p):
			return p
		var r := ceili(30.0 / CELL)
		var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		for x in range(c.x - r, c.x + r + 1):
			for y in range(c.y - r, c.y + r + 1):
				for id: String in _node_cells.get(Vector2i(x, y), []):
					if clear_path(p, nodes[id].pos, 0.25):
						return p
	var n := nearest_node(p)
	return n.pos if not n.is_empty() else p


## Même chose pour une voiture : (x, y, cap). Coincée dans un mur, elle est posée au bord de la rue la
## plus proche.
func free_road_spot(p: Vector2, heading: float) -> Vector3:
	if net == null or not blocked(p, 0.8):
		return Vector3(p.x, p.y, heading)
	var best := Vector3(p.x, p.y, heading)
	var bd := INF
	for st: Dictionary in net.streets:
		if not StreetNet.is_road(st):
			continue
		var pts: PackedVector2Array = st.points
		for k in range(1, pts.size() - 1):
			var dir := (pts[k + 1] - pts[k - 1]).normalized()
			var q := pts[k] - StreetNet.left_of(dir) * float(st.half) * 0.5
			if q.distance_to(p) < bd and not blocked(q, 1.0):
				bd = q.distance_to(p)
				best = Vector3(q.x, q.y, dir.angle())
	return best


func blocked(p: Vector2, r: float) -> bool:
	if terrain.is_wet(p):
		return true
	for c in colliders_near(p, r):
		if push_out(p, r, c) != Vector2.ZERO:
			return true
	return false


## Les obstacles dont la case touche le cercle (p, r).
func colliders_near(p: Vector2, r: float) -> Array:
	var out := []
	var seen := {}
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for y in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
			for i: int in _cells.get(Vector2i(x, y), []):
				if not seen.has(i) and not colliders[i].get("off", false):
					seen[i] = true
					out.append(colliders[i])
	return out


## Hauteur d'un obstacle (m).
static func top_of(c: Dictionary) -> float:
	return float(c.get("top", LOW.get(c.get("tag", ""), COLLIDER_HEIGHT)))


## Sur quoi se tiennent des pieds à la hauteur h, au point p : le dessus d'un obstacle bas, ou le sol (0).
func footing(p: Vector2, h: float) -> float:
	if h <= 0.0:
		return 0.0
	var best := 0.0
	for c in colliders_near(p, 0.3):
		var top := top_of(c)
		if top <= h + 0.12 and top > best and push_out(p, 0.3, c) != Vector2.ZERO:
			best = top
	return best


## Vrai si un cercle de rayon r peut aller en ligne droite de a à b sans rien heurter.
func clear_path(a: Vector2, b: Vector2, r := 0.3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in steps + 1:
		if blocked(a.lerp(b, float(i) / steps), r):
			return false
	return true


## Vrai si on voit de a à b : comme clear_path, mais l'eau n'arrête pas le regard.
func clear_sight(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for c in colliders_near(p, 0.05):
			if not c.get("tag", "") in ["water", "bounds"] and push_out(p, 0.05, c) != Vector2.ZERO:
				return false
	return true


## La mer, y compris au large de la ville (où les bateaux naviguent, étape 22).
func is_sea(p: Vector2) -> bool:
	if p.x > HALLS.X0 - 20.0:
		return false
	for d: Dictionary in districts_of(zone):
		if Rect2(d.x, d.y, d.w, d.h).has_point(p):
			return terrain.is_wet(p)
	return p.y > 300.0 or p.x > 850.0 or p.x < -430.0 or (p.x < -238.0 and p.y > 236.0)


## Profondeur de l'eau en un point (m) ; 0 ou moins : à sec.
func sea_depth(p: Vector2) -> float:
	if is_sea(p):
		return maxf(0.0, Terrain.WATER - terrain.height(p)) if is_curved(p) else 2.4
	return Terrain.WATER - terrain.height(p) if is_curved(p) else 0.0


## Où sortir de l'eau près de p (INF : trop loin du bord). dir : la direction voulue d'abord.
## (Pas en haut d'une falaise : CLIMB_OUT mètres au-dessus de l'eau, au plus.)
const CLIMB_OUT := 2.3


func landing(p: Vector2, dir := Vector2.ZERO, reach := 2.7) -> Vector2:
	var first := dir.angle() if dir != Vector2.ZERO else 0.0
	for k in 16:
		var a := first + ceili(k / 2.0) * TAU / 16.0 * (1.0 if k % 2 == 0 else -1.0)
		if dir != Vector2.ZERO and k > 4:
			break
		var r := 0.8
		while r <= reach:
			var q := p + Vector2.from_angle(a) * r
			if not is_sea(q) and terrain.height(q) > Terrain.WATER - 0.3 and terrain.height(q) < Terrain.WATER + CLIMB_OUT and not blocked(q, 0.38):
				return q
			r += 0.35
	return Vector2.INF


## Point de chemin le plus proche, de préférence atteignable en ligne droite.
func nearest_node(p: Vector2, must_be_visible := false) -> Dictionary:
	# D'abord les cases autour, puis de plus en plus loin (dans les champs) ; s'il n'y a rien, tous les points.
	var near := []
	var cx := floori(p.x / CELL)
	var cy := floori(p.y / CELL)
	for r: int in [2, 5, 12, 28]:
		near.clear()
		for x in range(cx - r, cx + r + 1):
			for y in range(cy - r, cy + r + 1):
				for id: String in _node_cells.get(Vector2i(x, y), []):
					near.append(nodes[id])
		if near.size() >= 3:
			break
	var sorted: Array = near if near.size() >= 3 else nodes.values()
	sorted.sort_custom(func(a, b): return a.pos.distance_squared_to(p) < b.pos.distance_squared_to(p))
	if must_be_visible:
		for n in sorted.slice(0, 6):
			if clear_path(p, n.pos):
				return n
	return sorted[0]


# ———————————————————————— Physique du moteur ————————————————————————

## Crée les obstacles dans le moteur physique (couche 1 : le décor).
## Obstacles qui ne sont pas dans le moteur physique : le mobilier qu'on renverse (StreetProps).
const LOOSE_TAGS := ["bin", "terrace", "crates", "parasol"]
## Formes des réverbères, panneaux et feux (index de l'objet → [CollisionShape3D]) : retirées s'ils sont pliés.
var prop_shapes := {}


## Bord de l'eau (étape 35) : un mur pour tout le monde (véhicules, passants, bateaux), sauf le joueur qui
## peut nager ; pour lui, un quai n'a qu'un rebord bas à sauter (QUAY_LAYER), une plage ou des rochers rien.
const WATER_LAYER := 128
const QUAY_LAYER := 256
const QUAY_LIP := 0.4


func build_physics(parent: Node3D) -> void:
	# Un corps par carreau de 64 m, ajouté à la scène une fois rempli : avec des milliers de formes dans
	# un seul corps, chaque ajout (ou chaque porte qui s'ouvre) refaisait tout le corps.
	var root := Node3D.new()
	root.name = "Obstacles"
	var bodies := {}
	for c in colliders:
		if c.get("tag", "") in LOOSE_TAGS:
			continue
		var mid := collider_box(c).get_center()
		var wet: bool = c.get("tag", "") == "water"
		var key := Vector3i(floori(mid.x / 64.0), floori(mid.y / 64.0), 1 if wet else 0)
		if wet and c.get("shore", "") == "quay":
			var lip := Vector3i(key.x, key.y, 2)
			if not bodies.has(lip):
				var curb := StaticBody3D.new()
				curb.collision_layer = QUAY_LAYER
				curb.collision_mask = 0
				bodies[lip] = curb
				root.add_child(curb)
			var edge := CollisionShape3D.new()
			var low := BoxShape3D.new()
			low.size = Vector3(c.hw * 2.0, QUAY_LIP, c.hh * 2.0)
			edge.shape = low
			edge.position = Vector3(c.x, QUAY_LIP / 2.0, c.y)
			edge.rotation.y = -float(c.rot)
			(bodies[lip] as StaticBody3D).add_child(edge)
		if not bodies.has(key):
			var made := StaticBody3D.new()
			made.collision_layer = WATER_LAYER if wet else 1
			made.collision_mask = 0
			bodies[key] = made
			root.add_child(made)
		var body: StaticBody3D = bodies[key]
		var shape := CollisionShape3D.new()
		var tall := top_of(c)
		if c.has("door"):
			if not door_shapes.has(c.door):
				door_shapes[c.door] = []
			door_shapes[c.door].append(shape)
			shape.disabled = bool(c.off)
		if c.get("tag", "") == "lamp" and c.has("prop"):
			if not prop_shapes.has(c.prop):
				prop_shapes[c.prop] = []
			prop_shapes[c.prop].append(shape)
		if c.kind == "rect":
			var box := BoxShape3D.new()
			box.size = Vector3(c.w, tall, c.h)
			shape.shape = box
			shape.position = Vector3(c.x + c.w / 2.0, tall / 2, c.y + c.h / 2.0)
		elif c.kind == "obox":
			var box := BoxShape3D.new()
			box.size = Vector3(c.hw * 2.0, tall, c.hh * 2.0)
			shape.shape = box
			shape.position = Vector3(c.x, tall / 2, c.y)
			shape.rotation.y = -float(c.rot)
		else:
			var cyl := CylinderShape3D.new()
			cyl.radius = c.r
			cyl.height = tall
			shape.shape = cyl
			shape.position = Vector3(c.x, tall / 2, c.y)
		body.add_child(shape)
	parent.add_child(root)
