class_name ZoneWorld
extends RefCounted
## Transforme les données d'une zone en monde jouable : obstacles, chemins des passants, intérieurs.
## Garde aussi une copie géométrique simple des obstacles (rectangles, cercles) pour les vérifications
## rapides et les tests, sans passer par le moteur physique.

const WALL := 0.3
const COLLIDER_HEIGHT := 3.0

var zone: Dictionary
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


func _init(zone_def: Dictionary) -> void:
	zone = zone_def
	# Bords de la ville : un mur invisible sur chaque côté de quartier qui ne touche pas un autre quartier.
	for d in districts_of(zone):
		var r := Rect2(d.x, d.y, d.w, d.h)
		var near := neighbours(zone, d)
		if not near.n:
			_add_rect(Rect2(r.position.x - 2, r.position.y - 2, r.size.x + 4, 2), "bounds")
		if not near.s:
			_add_rect(Rect2(r.position.x - 2, r.end.y, r.size.x + 4, 2), "bounds")
		if not near.w:
			_add_rect(Rect2(r.position.x - 2, r.position.y, 2, r.size.y), "bounds")
		if not near.e:
			_add_rect(Rect2(r.end.x, r.position.y, 2, r.size.y), "bounds")
	for b in zone.buildings:
		_add_rect(Rect2(b.x, b.y, b.w, b.h), "building")
	for g in zone.ground:
		if g.kind == "water":
			_add_rect(Rect2(g.x, g.y, g.w, g.h), "water")
		elif g.kind in ["sidewalk", "plaza", "grass", "sand", "court", "boardwalk"]:
			_walkable.append(Rect2(g.x, g.y, g.w, g.h))
	for p in zone.props:
		for c in prop_colliders(p):
			colliders.append(c)
	for def in zone.interiors:
		var it := _build_interior(def)
		interiors.append(it)
		for w in it.walls:
			_add_rect(w.rect, "wall")
		for f in def.furniture:
			_add_rect(Rect2(f.x, f.y, f.w, f.h), f.kind)
		if def.has("keeper"):
			colliders.append({"kind": "circle", "x": def.keeper.x, "y": def.keeper.y, "r": 0.35, "tag": "keeper"})

	var garage: Dictionary = zone.get("chop_shop", {})
	if garage.has("keeper"):
		colliders.append({"kind": "circle", "x": garage.keeper.x, "y": garage.keeper.y, "r": 0.35, "tag": "keeper"})
	for c in zone.get("jobs", {}).get("contacts", []):
		colliders.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.35, "tag": "keeper"})

	for id in zone.walk_nodes:
		var p: Array = zone.walk_nodes[id]
		nodes[id] = {"id": id, "pos": Vector2(p[0], p[1]), "links": []}
	for raw: String in zone.walk_links:
		var parts := raw.strip_edges().split(" ", false)
		assert(nodes.has(parts[0]) and nodes.has(parts[1]), "Chemin inconnu : " + raw)
		nodes[parts[0]].links.append(parts[1])
		nodes[parts[1]].links.append(parts[0])
		if parts.size() > 2 and parts[2] == "=":
			crossing_links[parts[0] + "|" + parts[1]] = crossings.size()
			crossing_links[parts[1] + "|" + parts[0]] = crossings.size()
			crossings.append([nodes[parts[0]].pos, nodes[parts[1]].pos])


func _add_rect(r: Rect2, tag: String) -> void:
	colliders.append({"kind": "rect", "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "tag": tag})


## Tourne un décalage local de rot degrés (0 = rien).
static func rotate_local(l: Vector2, rot_deg: float) -> Vector2:
	return l.rotated(deg_to_rad(rot_deg))


static func _rect_around(c: Vector2, w: float, h: float, rot: float, tag: String) -> Dictionary:
	var quarter := int(round(rot / 90.0)) % 2 != 0
	var W := h if quarter else w
	var H := w if quarter else h
	return {"kind": "rect", "x": c.x - W / 2, "y": c.y - H / 2, "w": W, "h": H, "tag": tag}


## Obstacles d'un objet du décor.
static func prop_colliders(p: Dictionary) -> Array[Dictionary]:
	var rot: float = p.get("rot", 0)
	var c := Vector2(p.x, p.y)
	var out: Array[Dictionary] = []
	match p.type:
		"tree":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.45, "tag": "tree"})
		"lamp":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": 0.16, "tag": "lamp"})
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
			out.append(_rect_around(c, 2.4, 1.6, rot, "stall"))
		"barrier":
			out.append(_rect_around(c, p.get("size", 4.0), 0.4, rot, "barrier"))
		"bush":
			out.append({"kind": "circle", "x": c.x, "y": c.y, "r": float(p.get("size", 0.7)) * 0.9, "tag": "bush"})
		"planter":
			out.append(_rect_around(c, 1.2, 1.2, rot, "planter"))
		"hedge":
			out.append(_rect_around(c, p.get("size", 4.0), 0.8, rot, "hedge"))
		"container":
			out.append(_rect_around(c, 6.0, 2.5, rot, "container"))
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
		"bus_stop":
			# Le dos de l'abri, à l'opposé de la direction où il regarde.
			out.append(_rect_around(c + rotate_local(Vector2(0, -0.35), rot), 3.0, 0.3, rot, "bus_stop"))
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
	for i in list.size():
		var d: Dictionary = list[i]
		if Rect2(d.x, d.y, d.w, d.h).has_point(p):
			return i
	return 0


func is_sidewalk(p: Vector2) -> bool:
	for r in _walkable:
		if r.has_point(p):
			return true
	return false


## Indice du passage piéton entre deux points de chemin, ou -1.
func crossing_between(a: String, b: String) -> int:
	return crossing_links.get(a + "|" + b, -1)


func interior_at(p: Vector2) -> Variant:
	for it in interiors:
		if (it.inner as Rect2).has_point(p):
			return it
	return null


## Vecteur qui sort le cercle (p, r) de l'obstacle c, ou Vector2.ZERO s'il n'y a pas contact.
static func push_out(p: Vector2, r: float, c: Dictionary) -> Vector2:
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


func blocked(p: Vector2, r: float) -> bool:
	for c in colliders:
		if push_out(p, r, c) != Vector2.ZERO:
			return true
	return false


## Vrai si un cercle de rayon r peut aller en ligne droite de a à b sans rien heurter.
func clear_path(a: Vector2, b: Vector2, r := 0.3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in steps + 1:
		if blocked(a.lerp(b, float(i) / steps), r):
			return false
	return true


## Point de chemin le plus proche, de préférence atteignable en ligne droite.
func nearest_node(p: Vector2, must_be_visible := false) -> Dictionary:
	var sorted: Array = nodes.values()
	sorted.sort_custom(func(a, b): return a.pos.distance_squared_to(p) < b.pos.distance_squared_to(p))
	if must_be_visible:
		for n in sorted.slice(0, 6):
			if clear_path(p, n.pos):
				return n
	return sorted[0]


# ———————————————————————— Physique du moteur ————————————————————————

## Crée les obstacles dans le moteur physique (couche 1 : le décor).
func build_physics(parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Obstacles"
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	for c in colliders:
		var shape := CollisionShape3D.new()
		if c.kind == "rect":
			var box := BoxShape3D.new()
			box.size = Vector3(c.w, COLLIDER_HEIGHT, c.h)
			shape.shape = box
			shape.position = Vector3(c.x + c.w / 2.0, COLLIDER_HEIGHT / 2, c.y + c.h / 2.0)
		else:
			var cyl := CylinderShape3D.new()
			cyl.radius = c.r
			cyl.height = COLLIDER_HEIGHT
			shape.shape = cyl
			shape.position = Vector3(c.x, COLLIDER_HEIGHT / 2, c.y)
		body.add_child(shape)
