class_name StreetProps
extends Node3D
## Mobilier de rue qui réagit : poubelles, tables et chaises de terrasse, caisses et parasols sont
## renversés (corps physiques Jolt, voir PhysicsProps) quand une voiture, le joueur, une balle ou une
## explosion les touche ; réverbères, panneaux et feux se plient sous un choc violent.
## Tout est remis en place quand le joueur est loin (PhysicsProps.FAR).
## L'affichage (render/street_props_view.gd) lit `items` ; make_node fabrique le modèle d'un objet.

## Couche des objets encore debout : seul le joueur s'y cogne (les voitures les renversent).
const STATIC_LAYER := 64
## Vitesse (m/s) à partir de laquelle une voiture plie un réverbère au lieu de s'y arrêter.
const BEND_SPEED := 7.0
## Objets mobiles : modèle, masse (kg), rayon d'encombrement (m).
const MOVABLE := {
	"bin": {"mass": 18.0, "r": 0.26},
	"table": {"mass": 12.0, "r": 0.34},
	"chair": {"mass": 4.0, "r": 0.24},
	"crate": {"mass": 9.0, "r": 0.4},
	"parasol": {"mass": 10.0, "r": 0.2},
	# Courses (étape 41).
	"cone": {"mass": 3.0, "r": 0.2},
	"tyres": {"mass": 26.0, "r": 0.42},
	"bale": {"mass": 40.0, "r": 0.55},
	"totem": {"mass": 7.0, "r": 0.14},
	"board": {"mass": 14.0, "r": 0.4},
}
const BENDABLE := ["lamp", "traffic_light", "sign", "bus_pole"]
## Les objets ne sont suivis qu'à cette distance du joueur (m).
const NEAR := 160.0

var world: ZoneWorld
var physics: PhysicsProps
## Fabrique le nœud affiché d'un objet : func(item) -> Node3D (réglée par le jeu).
var make_node: Callable
## Appelé quand un objet plié change (pour les feux tricolores) : func(item).
var on_bend: Callable
## Appelé quand un meuble de terrasse est renversé puis remis en place : func(item, debout).
var on_knock: Callable
## {kind, model, paint, pos: Vector2, ry, r, mass, prop (index dans zone.props), state: "up"|"moving"|"bent",
##  tilt: Basis (plié), shape: CollisionShape3D}
var items: Array[Dictionary] = []
## Incrémenté à chaque changement d'état (l'affichage se met à jour).
var version := 0
var _grid := {}
var _static: StaticBody3D
var _shapes_near := Vector2(INF, INF)
## Formes de collision des réverbères dans l'obstacle du décor (ZoneWorld.prop_shapes).
var _engine_shapes := {}


func _init(w: ZoneWorld, p: PhysicsProps) -> void:
	world = w
	physics = p
	name = "MobilierDeRue"
	var props: Array = w.zone.props
	for i in props.size():
		var p2: Dictionary = props[i]
		var ry := -deg_to_rad(float(p2.get("rot", 0.0)))
		var c := Vector2(p2.x, p2.y)
		var color := String(p2.get("color", "#e07a5f"))
		match String(p2.type):
			"bin":
				_add("bin", "bin_0", c, ry, i)
			"cafe_table":
				_add("table", "cafe_table_1", c, ry, i)
				# Une chaise de chaque côté, dossier vers l'extérieur.
				for sx in [-1.0, 1.0]:
					_add("chair", "cafe_chair_0", c + Vector2(sx * 0.62, 0).rotated(-ry), ry + (0.0 if sx > 0 else PI), i, color)
				if p2.get("parasol", false):
					var it := _add("parasol", "parasol_0", c, ry, i, color)
					it.scale = Vector3(0.95, 1.0, 0.95)
			"crates":
				for k in 3:
					var off: Vector2 = [Vector2(-0.4, -0.35), Vector2(0.4, 0.3), Vector2(-0.1, 0.1)][k]
					var it := _add("crate", "crate", c + off.rotated(-ry), ry, i, color)
					it.stack = k == 2
					it.shade = 1.0 - k * 0.08
			"tyres":
				_add("tyres", "rc_tyres_0", c, ry, i, color)
			"parasol":
				_add("parasol", "parasol_0", c, ry, i, color)
			"lamp":
				_add("lamp", "lamp_0", c, ry, i)
			"traffic_light":
				_add("traffic_light", "traffic_light_0", c, ry, i)
			"bus_pole":
				_add("bus_pole", "bus_pole_0", c, ry, i)
			"sign":
				_add("sign", "sign_%s_0" % p2.get("sign", "priority"), c, ry, i)


func _add(kind: String, model: String, pos: Vector2, ry: float, prop: int, paint := "") -> Dictionary:
	var it := {"kind": kind, "model": model, "paint": paint, "pos": pos, "ry": ry, "prop": prop, "state": "up",
		"tilt": Basis(), "shape": null, "scale": Vector3.ONE, "stack": false, "shade": 1.0,
		"r": float(MOVABLE.get(kind, {}).get("r", 0.15)), "mass": float(MOVABLE.get(kind, {}).get("mass", 0.0))}
	items.append(it)
	var key := Vector2i(floori(pos.x / 16.0), floori(pos.y / 16.0))
	if not _grid.has(key):
		_grid[key] = []
	_grid[key].append(it)
	return it


## Retire un objet posé pour l'occasion (course, rencontre) : à appeler hors de la vue.
func drop(it: Dictionary) -> void:
	_drop_shape(it)
	if it.get("body") != null and is_instance_valid(it.body):
		it.body.queue_free()
	items.erase(it)
	(_grid.get(Vector2i(floori(it.pos.x / 16.0), floori(it.pos.y / 16.0)), []) as Array).erase(it)
	version += 1


func _ready() -> void:
	_static = StaticBody3D.new()
	_static.name = "MobilierDebout"
	_static.collision_layer = STATIC_LAYER
	_static.collision_mask = 0
	add_child(_static)


## Formes des réverbères dans l'obstacle du décor : on les retire quand ils sont pliés.
func use_engine_shapes(shapes: Dictionary) -> void:
	_engine_shapes = shapes


func movable(it: Dictionary) -> bool:
	return MOVABLE.has(it.kind)


## Objets proches d'un point (cases de 16 m).
func near(p: Vector2, radius: float) -> Array:
	var out := []
	var r := int(ceil(radius / 16.0))
	var k := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for it: Dictionary in _grid.get(k + Vector2i(dx, dy), []):
				if (it.pos as Vector2).distance_to(p) <= radius + 1.0:
					out.append(it)
	return out


## À appeler avant que les véhicules roulent : ils renversent ou plient ce qu'ils vont toucher.
func before_vehicles(vehicles: Array, delta: float) -> void:
	for v: Vehicle in vehicles:
		if absf(v.speed) < 0.8 or v.burnt:
			continue
		var half_l: float = v.spec.length / 2.0
		var half_w: float = v.spec.width / 2.0
		var ahead := absf(v.speed) * delta + 0.25
		for it: Dictionary in near(v.pos2, half_l + 3.0):
			if it.state != "up":
				continue
			var local := v.to_local2(it.pos)
			var front := local.x * signf(v.speed)
			if absf(local.y) > half_w + it.r or front < -half_l - it.r or front > half_l + ahead + it.r:
				continue
			if movable(it):
				var push := Vector3(v.forward.x, 0, v.forward.y) * v.speed
				var side := signf(local.y) if absf(local.y) > 0.05 else (1.0 if randf() < 0.5 else -1.0)
				var away := v.left_side() * -side * absf(v.speed) * 0.3
				knock(it, push * randf_range(1.05, 1.35) + Vector3(away.x, 1.2 + absf(v.speed) * 0.18, away.y))
				v.speed -= signf(v.speed) * minf(absf(v.speed), it.mass * 0.02)
				if absf(v.speed) > 6.0:
					v.impact = maxf(v.impact, 0.25)
			elif absf(v.speed) >= BEND_SPEED and not v.two_wheels and front > half_l - 0.4:
				bend(it, Vector2(v.forward.x, v.forward.y) * signf(v.speed), clampf(absf(v.speed) / 16.0, 0.5, 1.0))
				var hit := absf(v.speed)
				v.speed *= 0.55
				v.damage(hit * 0.55, it.pos)
				v.impact = 1.0


## Le joueur à pied bouscule ce qu'il touche (vel : sa vitesse).
func player_bump(p: Vector2, vel: Vector2) -> void:
	if vel.length() < 1.0:
		return
	for it: Dictionary in near(p, 2.0):
		if it.state != "up" or not movable(it) or (it.pos as Vector2).distance_to(p) > it.r + 0.5:
			continue
		if vel.dot(it.pos - p) <= 0.0:
			continue
		var v := vel * (1.4 if it.mass < 10.0 else 0.9)
		knock(it, Vector3(v.x, 0.6, v.y))


## Une balle de from à to : renverse le premier objet léger sur son chemin.
func shot(from: Vector2, to: Vector2) -> void:
	var dir := (to - from).normalized()
	var length := from.distance_to(to)
	for it: Dictionary in near((from + to) / 2.0, length / 2.0 + 1.0):
		if it.state != "up" or not movable(it):
			continue
		var t := clampf((it.pos - from).dot(dir), 0.0, length)
		if (from + dir * t).distance_to(it.pos) < it.r:
			knock(it, Vector3(dir.x, 0.5, dir.y) * (4.0 if it.mass < 10.0 else 2.5))


## Souffle d'une explosion : tout ce qui est léger s'envole, ce qui est proche se plie.
func blast(at: Vector2, radius: float, force: float) -> void:
	for it: Dictionary in near(at, radius):
		var d: float = (it.pos as Vector2).distance_to(at)
		if d > radius or it.state != "up":
			continue
		var k := 1.0 - d / radius
		var dir: Vector2 = ((it.pos as Vector2) - at).normalized() if d > 0.01 else Vector2.RIGHT
		if movable(it):
			knock(it, Vector3(dir.x, 0.9, dir.y) * force * k)
		elif d < radius * 0.6:
			bend(it, dir, k)


## L'objet devient un corps physique, lancé à la vitesse vel.
func knock(it: Dictionary, vel: Vector3) -> void:
	if it.state != "up" or not make_node.is_valid():
		return
	it.state = "moving"
	_drop_shape(it)
	version += 1
	if on_knock.is_valid():
		on_knock.call(it, false)
	var node: Node3D = make_node.call(it)
	var g := world.ground_at(it.pos)
	node.transform = Transform3D(Basis(Vector3.UP, it.ry).scaled_local(it.scale), Vector3(it.pos.x, g + (0.7 if it.stack else 0.0), it.pos.y))
	var parent := physics
	parent.add_child(node)
	var reset := func() -> void:
		it.state = "up"
		version += 1
		if on_knock.is_valid():
			on_knock.call(it, true)
		_shapes_near = Vector2(INF, INF)
	physics.add_body(node, vel, it.mass, "street", reset)


## Plie un réverbère (ou un panneau, un feu) vers dir, de k (0…1).
func bend(it: Dictionary, dir: Vector2, k: float) -> void:
	if it.state != "up":
		return
	it.state = "bent"
	var axis := Vector3(dir.y, 0, -dir.x).normalized()
	if axis == Vector3.ZERO:
		axis = Vector3.RIGHT
	it.tilt = Basis(axis, -lerpf(0.45, 1.25, k) - randf() * 0.15)
	_drop_shape(it)
	if _engine_shapes.has(it.prop):
		for s: CollisionShape3D in _engine_shapes[it.prop]:
			s.set_deferred("disabled", true)
	version += 1
	if on_bend.is_valid():
		on_bend.call(it)


func _drop_shape(it: Dictionary) -> void:
	if it.shape:
		(it.shape as CollisionShape3D).queue_free()
		it.shape = null


## Remet debout ce qui est plié loin du joueur, et tient à jour les obstacles du joueur autour de lui.
func update(focus: Vector2) -> void:
	physics.focus = focus
	if focus.distance_to(_shapes_near) < 12.0:
		return
	_shapes_near = focus
	for it in items:
		var far: bool = (it.pos as Vector2).distance_to(focus) > PhysicsProps.FAR
		if it.state == "bent" and far:
			it.state = "up"
			it.tilt = Basis()
			if _engine_shapes.has(it.prop):
				for s: CollisionShape3D in _engine_shapes[it.prop]:
					s.set_deferred("disabled", false)
			version += 1
			if on_bend.is_valid():
				on_bend.call(it)
		# Obstacle du joueur : seulement les objets mobiles debout, près de lui.
		var want: bool = movable(it) and it.state == "up" and (it.pos as Vector2).distance_to(focus) < 40.0 and not it.stack
		if want and it.shape == null:
			var s := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = it.r
			cyl.height = 2.0
			s.shape = cyl
			s.position = Vector3(it.pos.x, 1.0, it.pos.y)
			_static.add_child(s)
			it.shape = s
		elif not want and it.shape != null:
			_drop_shape(it)
