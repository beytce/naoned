class_name Halls
extends RefCounted
## Les grands intérieurs (étape 41) : où est-on, par où en sort-on, comment y marche-t-on ? Logique seule.
## Une salle : {id, it (l'intérieur), shell (la façade, dans la rue), rect, entry, street, out_dir, grid}.

const DATA := preload("res://data/halls.gd")
const CELL := 0.5

var world: ZoneWorld
var list: Array[Dictionary] = []


func _init(w: ZoneWorld) -> void:
	world = w
	list.resize(DATA.ORDER.size())
	for it: Dictionary in w.interiors:
		if not it.def.has("hall"):
			continue
		var i: int = DATA.ORDER.find(it.def.hall)
		if i < 0:
			continue
		if it.def.get("service", false):
			# La porte de service : une autre coquille, dans la rue, pour la même salle.
			list[i].back = {"shell": it, "street": it.door_outside, "porch": (it.door_outside as Vector2) - Vector2(0, 0.8 + ZoneWorld.WALL + DATA.PORCH * 0.5)}
		elif it.def.get("shell", false):
			list[i].shell = it
			list[i].id = String(it.def.id)
			# Devant la porte, sur le trottoir ; et le porche, juste derrière elle.
			list[i].street = (it.door_outside as Vector2)
			list[i].porch = (it.door_outside as Vector2) - Vector2(0, 0.8 + ZoneWorld.WALL + DATA.PORCH * 0.5)
		else:
			list[i].it = it
			list[i].rect = Rect2(it.def.x, it.def.y, it.def.w, it.def.h)
			list[i].entry = (it.door_outside as Vector2) - Vector2(0, 0.8 + ZoneWorld.WALL + 1.1)
			list[i].landing = (it.door_outside as Vector2)
	for h in list:
		if h.has("back") and h.has("it"):
			var r := w.door_box(String(h.id) + ":exit_b")
			h.back.gate = r
			h.back.landing = Vector2(r.get_center().x, r.end.y + 0.8)


## La salle où est ce point (-1 : la ville).
func at(p: Vector2) -> int:
	if p.x < DATA.X0 - 20.0:
		return -1
	return clampi(floori((p.x - DATA.X0 + 20.0) / DATA.STEP), 0, list.size() - 1)


func hall(p: Vector2) -> Dictionary:
	var i := at(p)
	return {} if i < 0 else list[i]


## La place de ce point dans la ville : lui-même, ou le trottoir devant la porte de l'immeuble où il est.
func street(p: Vector2) -> Vector2:
	var i := at(p)
	return p if i < 0 or not list[i].has("street") else list[i].street


## Les deux points sont-ils au même endroit (tous deux dehors, ou dans la même salle) ?
func together(a: Vector2, b: Vector2) -> bool:
	return at(a) == at(b)


## La salle derrière la porte de cette boutique ({} : c'est une boutique ordinaire).
func behind(id: String) -> Dictionary:
	for h in list:
		if h.get("id", "") == id:
			return h
	return {}


## Une grille de pas dans la salle : murs et meubles bouchés, portes comptées ouvertes.
func _grid(h: Dictionary) -> AStarGrid2D:
	if h.has("grid"):
		return h.grid
	var r: Rect2 = h.rect
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, ceili(r.size.x / CELL), ceili(r.size.y / CELL) + 3)
	g.cell_size = Vector2(CELL, CELL)
	g.offset = r.position + Vector2(CELL, CELL) / 2.0
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for x in g.region.size.x:
		for y in g.region.size.y:
			var p := g.offset + Vector2(x, y) * CELL
			for c: Dictionary in world.colliders_near(p, 0.34):
				if not c.has("door") and ZoneWorld.push_out(p, 0.34, c) != Vector2.ZERO:
					g.set_point_solid(Vector2i(x, y))
					break
	h.grid = g
	return g


## Le chemin à pied d'un point à un autre de la même salle (vide : aucun).
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var h := hall(a)
	if h.is_empty() or not h.has("rect"):
		return PackedVector2Array()
	var g := _grid(h)
	var ia := _open_cell(g, a)
	var ib := _open_cell(g, b)
	if ia.x < 0 or ib.x < 0:
		return PackedVector2Array()
	var out := g.get_point_path(ia, ib, true)
	if not out.is_empty():
		out.append(b)
	return out


## La case libre la plus proche où l'on peut aller tout droit (pas celle de l'autre côté du lit).
func _open_cell(g: AStarGrid2D, p: Vector2) -> Vector2i:
	var c := Vector2i(((p - g.offset) / CELL).round())
	var best := Vector2i(-1, -1)
	var bd := INF
	if g.is_in_boundsv(c) and not g.is_point_solid(c):
		return c
	for x in range(-3, 4):
		for y in range(-3, 4):
			var q := c + Vector2i(x, y)
			if not g.is_in_boundsv(q) or g.is_point_solid(q):
				continue
			var at := g.offset + Vector2(q) * CELL
			var d := at.distance_squared_to(p)
			if d < bd and not world.clear_path(p, at, 0.12):
				d += 100.0
			if d < bd:
				bd = d
				best = q
	return best


## Où se cacher dans la salle : loin du danger, hors de sa vue si possible, sans passer devant lui (from : rien de mieux).
func shelter(from: Vector2, danger: Vector2, reach := 15.0) -> Vector2:
	var h := hall(from)
	if h.is_empty() or not h.has("rect"):
		return from
	var g := _grid(h)
	var now := from.distance_to(danger)
	var picks := []
	for x in range(1, g.region.size.x - 1, 2):
		for y in range(1, g.region.size.y - 4, 2):
			if g.is_point_solid(Vector2i(x, y)):
				continue
			var q := g.offset + Vector2(x, y) * CELL
			var far := q.distance_to(from)
			if far > reach or q.distance_to(danger) < minf(now, 5.0):
				continue
			# Contre un mur ou un meuble plutôt qu'au milieu de la pièce.
			var by := int(g.is_point_solid(Vector2i(x - 1, y))) + int(g.is_point_solid(Vector2i(x + 1, y))) + int(g.is_point_solid(Vector2i(x, y - 1))) + int(g.is_point_solid(Vector2i(x, y + 1)))
			picks.append([minf(q.distance_to(danger), 14.0) - far * 0.45 + minf(by, 2) * 1.2, q])
	picks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var best := from
	var bs := -INF
	for k in mini(12, picks.size()):
		var q: Vector2 = picks[k][1]
		var s: float = picks[k][0] + (0.0 if world.clear_sight(danger, q) else 5.0)
		if s <= bs:
			continue
		var line := path(from, q)
		# (Un recoin fermé par les meubles : le chemin s'arrête avant, il courrait contre le mur.)
		if line.size() < 2 or line[line.size() - 2].distance_to(q) > CELL * 1.5:
			continue
		if Array(line).any(func(w: Vector2) -> bool: return w.distance_to(danger) < minf(now * 0.8, 2.4)):
			continue
		bs = s
		best = q
	return best


## Vers où marcher tout de suite pour aller de a à b : le point du chemin le plus loin que l'on voie tout droit.
func toward(a: Vector2, b: Vector2) -> Vector2:
	if world.clear_path(a, b, 0.3):
		return b
	var line := path(a, b)
	if line.is_empty():
		return b
	var best := line[mini(1, line.size() - 1)]
	for i in range(1, mini(line.size(), 14)):
		if world.clear_path(a, line[i], 0.31):
			best = line[i]
	return best


## Un point libre de la salle près de p.
func clear_of(p: Vector2) -> Vector2:
	var h := hall(p)
	if h.is_empty() or not world.blocked(p, 0.34):
		return p
	var g := _grid(h)
	var c := _open_cell(g, p)
	return p if c.x < 0 else g.offset + Vector2(c) * CELL
