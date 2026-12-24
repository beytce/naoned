class_name CountryView
extends Node3D
## Affichage de la campagne vivante (étape 23) : sillons retournés, bottes, cageots, moutons, poules, chien et
## lampe du garde, trous au pied des chênes, ailes du moulin.

const CURB := ZoneWorld.CURB
const P := MeshKit.PATTERN

var farm: Farm
var truffles: Truffles
var country: Countryside
var world: ZoneWorld
var props: PhysicsProps
var material: Material
var _meshes := {}
var _herds := {}
var _soil: MultiMeshInstance3D
var _ridge: MultiMeshInstance3D
var _stakes: Node3D
var _drawn := -1
var _bales: Array[MeshInstance3D] = []
var _crates: Array[MeshInstance3D] = []
var _dog: Node3D
var _dog_legs: Array[Node3D] = []
var _holes := {}
var _dug := -1
var _spade: Node3D
var _sails: Array[Node3D] = []


func _init(side: FarmGame, w: ZoneWorld, mat: Material, sink: PhysicsProps) -> void:
	farm = side.farm
	truffles = side.truffles
	country = side.country
	world = w
	material = mat
	props = sink
	name = "Campagne"
	for p: Dictionary in w.zone.get("props", []):
		if p.type == "windmill":
			var mill := Node3D.new()
			mill.position = Vector3(p.x, w.base_at(Vector2(p.x, p.y)) + CURB, p.y)
			mill.rotation.y = -deg_to_rad(float(p.get("rot", 0.0)))
			var sails := _piece(mill, "windmill_sails")
			sails.position = Vector3(0, 8.33, 3.55)
			sails.rotation.x = -0.07
			add_child(mill)
			_sails.append(sails)
	for kind: String in ["sheep_0", "sheep_1", "hen_0", "hen_1", "hen_2"]:
		_herds[kind] = _multi(mesh(kind), 40)


func mesh(model: String, paint := {}) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _piece(parent: Node3D, model: String, paint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(model, paint)
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _multi(m: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	mi.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 400, 10000))
	add_child(mi)
	return mi


func _ground(p: Vector2) -> float:
	return world.base_at(p) + CURB


func update(delta: float, player: Player) -> void:
	for s in _sails:
		if s.global_position.distance_squared_to(Vector3(player.pos2.x, 0, player.pos2.y)) < 40000.0:
			s.rotate_object_local(Vector3.BACK, delta * 0.55)
	_animals()
	_farm()
	_watch(player)
	_digging(player)


# ————————————————————————— Bêtes —————————————————————————

func _animals() -> void:
	var count := {}
	for a in country.animals:
		var i: int = count.get(a.model, 0)
		var mm: MultiMesh = (_herds[a.model] as MultiMeshInstance3D).multimesh
		if i >= mm.instance_count:
			continue
		count[a.model] = i + 1
		var moving: bool = a.speed > 0.1
		var b := Basis(Vector3.UP, -float(a.facing))
		var y := 0.0
		if moving:
			var k := absf(sin(float(a.phase) * (9.0 if a.kind == "hen" else 6.0)))
			y = k * (0.05 if a.state != "flee" else 0.14)
			b = b * Basis(Vector3.BACK, (k - 0.5) * 0.12)
		else:
			# Broute ou picore : la tête plonge par moments.
			var low := maxf(0.0, sin(float(a.phase) * 0.9))
			b = b * Basis(Vector3.BACK, -(0.13 * low if a.kind == "sheep" else 0.55 * maxf(0.0, sin(float(a.phase) * 6.0)) * low))
		mm.set_instance_transform(i, Transform3D(b, Vector3(a.pos.x, _ground(a.pos) + y + float(a.get("up", 0.0)), a.pos.y)))
	for m: String in _herds:
		(_herds[m] as MultiMeshInstance3D).multimesh.visible_instance_count = count.get(m, 0)


# ————————————————————————— Ferme —————————————————————————

func _farm() -> void:
	if farm.version != _drawn:
		_drawn = farm.version
		_draw_plot()
		_draw_bales()
	# La botte sur la fourche suit le tracteur.
	for i in farm.bales.size():
		var b := farm.bales[i]
		if b.state == "held" and is_instance_valid(farm.tractor):
			var v := farm.tractor
			var tip := farm.fork_tip(v)
			_bales[i].position = Vector3(tip.x, v.model.position.y + 0.38, tip.y)
			_bales[i].rotation.y = -v.heading + PI / 2.0
	_draw_crates()


func _draw_plot() -> void:
	if farm.ploughed.is_empty():
		for n in [_soil, _ridge]:
			if n:
				n.visible = false
		if farm.version == 0:
			return
	if _soil == null:
		var kit := MeshKit.new()
		kit.pattern = P.soil
		kit.box(0, -0.025, 0, 2.04, 0.05, 1.67, Color("#6e472c"))
		_soil = _multi(kit.build(), farm.cols * farm.rows)
		_ridge = _multi(mesh("furrow_0"), farm.cols * farm.rows * 2)
		_stakes = _make_stakes()
	_soil.visible = true
	_ridge.visible = true
	_stakes.visible = not farm.ploughed.is_empty() or farm.version > 0
	var i := 0
	for c: Vector2i in farm.ploughed:
		var p := farm.cell_center(c)
		var s := world.terrain.slope(p)
		var b := Basis(Vector3(1, s.x, 0), Vector3.UP, Vector3(0, s.y, 1))
		var at := Vector3(p.x, _ground(p), p.y)
		_soil.multimesh.set_instance_transform(i, Transform3D(b, at + Vector3(0, 0.005, 0)))
		for k in 2:
			var h := 0.85 + float(absi(hash(c * 7 + Vector2i(k, 0))) % 30) / 100.0
			_ridge.multimesh.set_instance_transform(i * 2 + k, Transform3D(Basis(b.x * 0.67, b.y * h, b.z * 0.9), at + Vector3(0, 0.02, (k - 0.5) * 0.81)))
		i += 1
	_soil.multimesh.visible_instance_count = i
	_ridge.multimesh.visible_instance_count = i * 2


## Quatre piquets rouge et blanc aux coins de la parcelle à labourer.
func _make_stakes() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var size := Vector2(farm.cols * Farm.DATA.PLOUGH.cell[0], farm.rows * Farm.DATA.PLOUGH.cell[1])
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := farm.corner + size * k + (k - Vector2(0.5, 0.5)) * 0.8
		for j in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = MeshKit.mesh_from(MeshKit.rounded_box(0.1, 0.34, 0.1, 0.03, 1))
			mi.material_override = MeshKit.mat(Color("#d8492e") if j % 2 else Color("#f3efe4"))
			mi.position = Vector3(p.x, _ground(p) + 0.17 + j * 0.34, p.y)
			root.add_child(mi)
	return root


func _draw_bales() -> void:
	while _bales.size() < farm.bales.size():
		_bales.append(_piece(self, "bale_0"))
	for i in _bales.size():
		_bales[i].visible = i < farm.bales.size()
		if _bales[i].visible:
			var b := farm.bales[i]
			_bales[i].position = Vector3(b.pos.x, _ground(b.pos), b.pos.y)
			_bales[i].rotation.y = b.ry


## Les cageots à l'arrière de la camionnette (sur le toit : on les voit d'en haut).
func _draw_crates() -> void:
	var on := farm.crates if is_instance_valid(farm.van) else 0
	if on == 0 and _crates.is_empty():
		return
	while _crates.size() < on:
		var k := _crates.size()
		var mi := _piece(self, "cageot_%d" % (k % 3))
		mi.top_level = true
		_crates.append(mi)
	for k in _crates.size():
		_crates[k].visible = k < on
		if k < on:
			var layer := k / 6
			var spot := Vector3(-0.35 - 0.72 * (k % 6 / 2) + (0.36 if layer else 0.0), _roof() + 0.27 * layer, -0.42 + 0.84 * (k % 2))
			var body := farm.van.model.body.global_transform
			_crates[k].global_transform = Transform3D(body.basis.orthonormalized(), body * spot)


## Hauteur du toit de la camionnette (modèle étiré à sa taille).
func _roof() -> float:
	var top := 1.5
	for c in farm.van.model.body.get_children():
		if c is MeshInstance3D:
			top = maxf(top, (c.transform * (c as MeshInstance3D).get_aabb()).end.y)
	return top


## Des cageots tombent de la camionnette.
func spill(v: Vehicle, count: int) -> void:
	for k in count:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh("cageot_%d" % (k % 3))
		mi.material_override = material
		mi.position = Vector3(v.pos2.x, v.model.position.y + 2.4, v.pos2.y) + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.6, 0.6))
		props.add_debris(mi, Vector3(v.forward.x, 0, v.forward.y) * v.speed * 0.5 + Vector3(randf_range(-2, 2), randf_range(1, 3), randf_range(-2, 2)), Vector3(0.6, 0.3, 0.45))


# ————————————————————————— Garde, chien, trous —————————————————————————

func _watch(player: Player) -> void:
	if truffles.guard.is_empty():
		if _dog:
			_dog.visible = false
		return
	var n = truffles.guard.n
	if is_instance_valid(n):
		var lamp: SpotLight3D = n.get_node_or_null("Lampe")
		if lamp == null:
			lamp = SpotLight3D.new()
			lamp.name = "Lampe"
			lamp.light_color = Color(1.0, 0.93, 0.74)
			lamp.light_energy = 6.0
			lamp.spot_range = Truffles.T.guard.sight + 3.0
			lamp.spot_angle = rad_to_deg(Truffles.T.guard.half)
			n.add_child(lamp)
		lamp.position = Vector3(0, n.model.position.y + 1.5, 0)
		lamp.visible = n.alive and n.state != Npc.State.KNOCKED
		lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.22, 0))
	if _dog == null:
		_dog = Node3D.new()
		add_child(_dog)
		_piece(_dog, "dog_body")
		for x: float in [0.26, -0.26]:
			for z: float in [-0.12, 0.12]:
				var leg := Node3D.new()
				leg.position = Vector3(x, 0.42, z)
				_piece(leg, "dog_leg")
				_dog.add_child(leg)
				_dog_legs.append(leg)
	var d := truffles.dog
	_dog.visible = not d.is_empty()
	if d.is_empty():
		return
	var run := clampf(float(d.speed) / 6.0, 0.0, 1.0)
	var swing := sin(float(d.phase) * 4.5)
	_dog.position = Vector3(d.pos.x, _ground(d.pos) + absf(swing) * 0.12 * run, d.pos.y)
	_dog.rotation = Vector3(0, -float(d.facing), swing * 0.12 * run - (0.12 if d.state == "heel" and d.speed < 0.4 else 0.0))
	for i in 4:
		_dog_legs[i].rotation.z = sin(float(d.phase) * 4.5 + (PI if i in [1, 2] else 0.0)) * (0.35 + 0.5 * run) * minf(1.0, float(d.speed))


func _digging(player: Player) -> void:
	if truffles.dug.size() != _dug:
		_dug = truffles.dug.size()
		for i in _holes.keys():
			if not truffles.dug.has(i):
				(_holes[i] as Node).queue_free()
				_holes.erase(i)
		for i: int in truffles.dug:
			if not _holes.has(i):
				var mi := _piece(self, "dug_hole_0")
				var p := truffles.oaks[i] + Vector2.from_angle(float(hash(i) % 628) / 100.0) * 1.7
				mi.position = Vector3(p.x, _ground(p), p.y)
				_holes[i] = mi
	if player.carrying == "" and player.vehicle == null:
		if not truffles.digging.is_empty():
			player.model.pose = "pick"
		elif player.model.pose == "pick":
			player.model.pose = ""
