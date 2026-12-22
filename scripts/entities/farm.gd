class_name Farm
extends RefCounted
## La ferme d'Honoré (étape 23) : le tracteur, la parcelle à labourer, les bottes de paille et la camionnette
## du marché. Logique seule : la paie passe par Jobs, l'affichage par CountryView, la manette par FarmGame.

const DATA := preload("res://data/farm.gd")

var world: ZoneWorld
var tractor: Vehicle
var add_vehicle: Callable
var remove_vehicle: Callable
## La camionnette du marché et ses cageots.
var van: Vehicle
var crates := 0
## Bottes : {pos, ry, state: "field"|"held"|"barn", body: StaticBody3D}.
var bales: Array[Dictionary] = []
## Parcelle : cases labourées (Vector2i → vrai).
var ploughed := {}
var cols := 0
var rows := 0
var corner := Vector2.ZERO
## Augmente à chaque changement (l'affichage ne se refait qu'alors).
var version := 0
## Corps des bottes : dans la scène (réglé par le jeu).
var host: Node3D


func _init(w: ZoneWorld, spawner: Callable, remover: Callable) -> void:
	world = w
	add_vehicle = spawner
	remove_vehicle = remover
	var p: Dictionary = DATA.FARM.plough
	cols = roundi(p.w / DATA.PLOUGH.cell[0])
	rows = roundi(p.h / DATA.PLOUGH.cell[1])
	corner = Vector2(p.x - p.w / 2.0, p.y - p.h / 2.0)


## La carte a-t-elle une ferme ? (les cartes d'essai n'en ont pas)
func exists() -> bool:
	return world.is_rural(center())


static func at(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


func center() -> Vector2:
	return at(DATA.FARM.center)


## Le tracteur est à sa place ou au travail. Abandonné loin, il revient quand on ne le voit plus.
func tend(player_pos: Vector2, busy: bool) -> void:
	var t: Dictionary = DATA.FARM.tractor
	var spot := Vector2(t.x, t.y)
	if tractor != null and not is_instance_valid(tractor):
		tractor = null
	if tractor and not busy and not tractor.occupied and tractor.pos2.distance_to(spot) > 3.0 or tractor and tractor.wrecked:
		if tractor.pos2.distance_to(player_pos) > 90.0 and spot.distance_to(player_pos) > 60.0:
			remove_vehicle.call(tractor)
			tractor = null
	if tractor == null:
		tractor = add_vehicle.call({"id": "tracteur", "kind": "farm", "style": "tracteur", "color": "#c23b2c", "x": t.x, "y": t.y, "heading": t.heading})


# ————————————————————————— Début et fin d'un travail —————————————————————————

func start(kind: String) -> Dictionary:
	tend(center(), true)
	match kind:
		"plough":
			ploughed.clear()
			version += 1
			var d: Dictionary = DATA.PLOUGH
			return {"kind": kind, "place": "", "time_left": d.time, "pay": d.pay, "offer": d.offer % d.pay, "from": center()}
		"bales":
			_lay_bales()
			var d: Dictionary = DATA.BALES
			return {"kind": kind, "place": "", "time_left": d.time, "pay": d.pay, "done": 0, "total": bales.size(), "offer": d.offer % [d.pay, d.bonus], "from": center()}
		"market":
			var d: Dictionary = DATA.MARKET
			_bring_van()
			crates = d.crates
			return {"kind": kind, "place": DATA.FARM.market.name, "time_left": d.time, "pay": d.pay, "offer": d.offer % [DATA.FARM.market.name, int(d.time), d.pay], "from": center()}
	return {}


func _bring_van() -> void:
	if van != null and is_instance_valid(van) and not van.occupied:
		remove_vehicle.call(van)
	var v: Dictionary = DATA.FARM.van
	van = add_vehicle.call({"id": "camionnette_honore", "kind": "mission", "style": "camionnette", "name": "la camionnette d'Honoré", "color": "#e8e2d2",
		"x": v.x, "y": v.y, "heading": v.heading})


func _lay_bales() -> void:
	clear_bales()
	for b: Array in DATA.FARM.bales:
		bales.append({"pos": at(b), "ry": deg_to_rad(b[2]), "state": "field", "body": null})
		_solid(bales.back())
	version += 1


func clear_bales() -> void:
	for b in bales:
		if b.body:
			b.body.queue_free()
	bales.clear()
	version += 1


## Une botte posée arrête les roues et les jambes.
func _solid(b: Dictionary) -> void:
	if b.body:
		b.body.queue_free()
		b.body = null
	if host == null or b.state == "held":
		return
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.62
	c.height = 1.4
	shape.shape = c
	body.add_child(shape)
	body.position = Vector3(b.pos.x, 0.7, b.pos.y)
	host.add_child(body)
	b.body = body


## Fin d'un travail (fini, raté ou abandonné).
func finish() -> void:
	if tractor and is_instance_valid(tractor):
		tractor.tool = ""
		tractor.forks = 0.0
	for b in bales:
		if b.state == "held":
			b.state = "field"
			_solid(b)
	crates = 0
	version += 1


# ————————————————————————— Le labour —————————————————————————

func done_share() -> float:
	return float(ploughed.size()) / maxf(1.0, cols * rows)


func in_plot(p: Vector2, margin := 0.0) -> bool:
	return Rect2(corner, Vector2(cols * DATA.PLOUGH.cell[0], rows * DATA.PLOUGH.cell[1])).grow(margin).has_point(p)


func cell_center(c: Vector2i) -> Vector2:
	return corner + Vector2((c.x + 0.5) * DATA.PLOUGH.cell[0], (c.y + 0.5) * DATA.PLOUGH.cell[1])


## La charrue est en terre et avance : les cases dessous sont retournées. Renvoie leur nombre.
func plough(v: Vehicle) -> int:
	if v.speed < 0.6:
		return 0
	var tip := v.pos2 - v.forward * 2.3
	var side := Vector2(-v.forward.y, v.forward.x)
	var c0 := Vector2i(((tip - corner) / Vector2(DATA.PLOUGH.cell[0], DATA.PLOUGH.cell[1])).floor())
	var n := 0
	for x in range(c0.x - 2, c0.x + 3):
		for y in range(c0.y - 2, c0.y + 3):
			var c := Vector2i(x, y)
			if x < 0 or y < 0 or x >= cols or y >= rows or ploughed.has(c):
				continue
			var rel := cell_center(c) - tip
			if absf(rel.dot(v.forward)) < 1.3 and absf(rel.dot(side)) < DATA.PLOUGH.half:
				ploughed[c] = true
				n += 1
	if n > 0:
		version += 1
	return n


## La case en friche la plus proche (pour la flèche du boulot).
func next_furrow(p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	for x in cols:
		for y in rows:
			if ploughed.has(Vector2i(x, y)):
				continue
			var q := cell_center(Vector2i(x, y))
			var d := q.distance_squared_to(p)
			if d < bd:
				bd = d
				best = q
	return best


# ————————————————————————— Les bottes —————————————————————————

func held() -> Dictionary:
	for b in bales:
		if b.state == "held":
			return b
	return {}


func fork_tip(v: Vehicle) -> Vector2:
	return v.pos2 + v.forward * DATA.BALES.ahead


func bale_ahead(v: Vehicle) -> Dictionary:
	var tip := fork_tip(v)
	for b in bales:
		if b.state == "field" and tip.distance_to(b.pos) < DATA.BALES.reach:
			return b
	return {}


func in_barn(p: Vector2) -> bool:
	var r: Dictionary = DATA.FARM.barn
	return Rect2(r.x, r.y, r.w, r.h).has_point(p)


func lift(b: Dictionary) -> void:
	b.state = "held"
	_solid(b)
	version += 1


## Pose la botte tenue. Renvoie vrai si elle est rangée dans la grange.
func put(v: Vehicle) -> bool:
	var b := held()
	if b.is_empty():
		return false
	var tip := fork_tip(v)
	b.pos = tip
	b.ry = -v.heading
	if in_barn(tip):
		var n := bales.filter(func(o): return o.state == "barn").size()
		b.pos = at(DATA.FARM.barn_slots[mini(n, DATA.FARM.barn_slots.size() - 1)])
		b.ry = 0.0
		b.state = "barn"
	else:
		b.state = "field"
	_solid(b)
	version += 1
	return b.state == "barn"


# ————————————————————————— Les cageots —————————————————————————

## Choc de la camionnette : combien de cageots tombent.
func shock(strength: float) -> int:
	if crates <= 0 or strength < DATA.MARKET.shock:
		return 0
	var lost := mini(crates, 1 + int((strength - DATA.MARKET.shock) / DATA.MARKET.per))
	crates -= lost
	return lost


func market() -> Vector2:
	return Vector2(DATA.FARM.market.x, DATA.FARM.market.y)


# ————————————————————————— Où aller —————————————————————————

func target(kind: String, rider: Vehicle, player_pos: Vector2) -> Vector2:
	match kind:
		"market":
			return market() if rider == van else (van.pos2 if is_instance_valid(van) else Vector2.INF)
		"plough", "bales":
			if rider != tractor:
				return tractor.pos2 if is_instance_valid(tractor) else Vector2.INF
			if kind == "plough":
				return next_furrow(rider.pos2 - rider.forward * 2.0) if not in_plot(rider.pos2, 3.0) or rider.forks < 0.5 else Vector2.INF
			if not held().is_empty():
				var b: Dictionary = DATA.FARM.barn
				return Vector2(b.x + b.w / 2.0, b.y + b.h - 2.0)
			var best := Vector2.INF
			for o in bales:
				if o.state == "field" and (best == Vector2.INF or player_pos.distance_to(o.pos) < player_pos.distance_to(best)):
					best = o.pos
			return best
	return Vector2.INF
