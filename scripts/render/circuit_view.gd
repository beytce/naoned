class_name CircuitView
extends Node3D
## Le circuit à l'écran (étape 41, lot E) : vibreurs, lignes blanches, damier, feux du portique, tableau des temps, public
## des tribunes (assis ou debout, la vague passe), voiture fantôme. Affichage seulement : tout vient de Circuit.

const C := preload("res://data/circuit.gd")
const CREAM := Color("#f6ecd2")
const VARIANTS := 5

var side: Object
var g: Node
var path: RacePath
var paint: RacePaint
var mat: ShaderMaterial
## Les cinq feux : [rouge, vert].
var _lights: Array = []
var _board: Array[Label3D] = []
## Le public : {stand, x (monde), z, y, v (sorte), i (rang dans son lot), up (0 à 1), hop}
var fans: Array[Dictionary] = []
var _sit: Array[MultiMesh] = []
var _stand: Array[MultiMesh] = []
## Par tribune : son public, et son numéro chez HouseVeil.
var _rows: Array[Node3D] = []
var _stands: Array[int] = []
var _ghost: VehicleModel
var _ghost_style := ""
var _ghost_mat: StandardMaterial3D


func build(places: Object, p: RacePath) -> void:
	side = places
	g = places.g
	path = p
	mat = g._decor.decor_material()
	paint = RacePaint.new(path, func(q: Vector2) -> float: return g._ground_at(q))
	add_child(paint)
	var grid := []
	for i in 6:
		var k := path.line - 3 - i * 3
		grid.append([path.at(k) + path.right(k) * (-1.75 if i % 2 == 0 else 1.75), path.way(k).angle()])
	paint.lay(grid, [path.line])
	_edges()
	_rubber()
	_kerbs()
	_gantry()
	_tower()
	_public()


func _mesh(model: String, tint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = side.mesh(model, tint)
	mi.material_override = mat
	return mi


func _y(q: Vector2) -> float:
	return g._ground_at(q)


# ————————————————————————— La piste —————————————————————————

## Deux lignes claires, d'un bout à l'autre.
func _edges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		for i in path.size():
			var a := path.at(i)
			var b := path.at(i + 1)
			var ra := path.right(i) * s
			var rb := path.right(i + 1) * s
			var near := [path.half_at(i) - 0.4, path.half_at(i + 1) - 0.4]
			var far := [path.half_at(i) - 0.22, path.half_at(i + 1) - 0.22]
			# (Toujours dans le même sens : une face vue de dos s'éclaire à l'envers et devient noire.)
			if s > 0.0:
				paint._quad(st, a + ra * near[0], b + rb * near[1], b + rb * far[1], a + ra * far[0], Color(CREAM, 0.85), 0.04)
			else:
				paint._quad(st, a + ra * far[0], b + rb * far[1], b + rb * near[1], a + ra * near[0], Color(CREAM, 0.85), 0.04)
	paint._flat(st)


## La gomme : deux traînées sombres sur la bonne trajectoire (dehors, à la corde, dehors), plus noires au freinage.
func _rubber() -> void:
	var n := path.size()
	var line := PackedFloat32Array()
	line.resize(n)
	for i in n:
		var b := path.bend_at(i)
		line[i] = signf(b) * smoothstep(0.012, 0.055, absf(b)) * (path.half_at(i) - 1.7) if absf(b) > 0.012 else 0.0
	# (Le reste du temps, on élargit pour préparer le virage suivant : une moyenne du voisinage suffit.)
	for turn in 26:
		var soft := line.duplicate()
		for i in n:
			soft[i] = (line[posmod(i - 1, n)] + line[i] * 2.0 + line[posmod(i + 1, n)]) / 4.0
		line = soft
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var j := (i + 1) % n
		var hot := 0.0
		for a in range(2, 12):
			hot = maxf(hot, absf(path.bend_at(i + a)))
		for w: float in [-0.82, 0.82]:
			var a := path.at(i) + path.right(i) * (line[i] + w)
			var b := path.at(j) + path.right(j) * (line[j] + w)
			var ra := path.right(i) * 0.3
			var rb := path.right(j) * 0.3
			paint._quad(st, a - ra, b - rb, b + rb, a + ra, Color(0.09, 0.07, 0.1, 0.13 + 0.2 * smoothstep(0.02, 0.07, hot)), 0.035)
	paint._flat(st)


## Rouge et blanc : à la corde des virages, et dehors, à leur sortie.
func _kerbs() -> void:
	var spots := [[], []]
	var n := path.size()
	var on := {}
	for i in n:
		var b := path.bend_at(i)
		if absf(b) > 0.02:
			on[Vector2i(i, 1 if b > 0.0 else -1)] = true
	for o in path.notes:
		for i in range(int(o.end) - 3, int(o.end) + 7):
			on[Vector2i(posmod(i, n), -int(o.side))] = true
	for key: Vector2i in on:
		var i := key.x
		var s := float(key.y)
		var a := path.at(i) + path.right(i) * s * (path.half_at(i) + 0.42)
		var b := path.at(i + 1) + path.right(i + 1) * s * (path.half_at(i + 1) + 0.42)
		for j in 2:
			var q0 := a.lerp(b, j * 0.5)
			var q1 := a.lerp(b, j * 0.5 + 0.5)
			var p0 := Vector3(q0.x, _y(q0), q0.y)
			var p1 := Vector3(q1.x, _y(q1), q1.y)
			# (La pente du vibreur regarde la piste.)
			var x := (p1 - p0) * (1.0 if s < 0.0 else -1.0)
			var y := Vector3.UP
			var z := x.cross(y).normalized()
			spots[(i + j) % 2].append(Transform3D(Basis(x * 1.04, y, z), (p0 + p1) / 2.0 + Vector3(0, 0.0, 0)))
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = side.mesh("ck_kerb_0", {"paint": Color("#e4483a") if k == 0 else Color("#f6efe0")})
		mm.instance_count = spots[k].size()
		for i in spots[k].size():
			mm.set_instance_transform(i, spots[k][i])
		_multi(mm)


func _multi(mm: MultiMesh, parent: Node3D = null) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


# ————————————————————————— Le portique et la tour —————————————————————————

func _gantry() -> void:
	var c := Vector2(C.LINE[0], C.LINE[1])
	var y := _y(c)
	for k in 5:
		var pair := []
		for i in 2:
			var l := _mesh("ck_light_%d" % i)
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.position = Vector3(c.x - 1.68 + k * 0.84, y + 5.55, c.y - 7.28)
			l.visible = false
			add_child(l)
			pair.append(l)
		_lights.append(pair)


## red : combien de feux rouges allumés ; green : tous au vert.
func lights(red: int, green: bool) -> void:
	for k in 5:
		(_lights[k][0] as Node3D).visible = k < red and not green
		(_lights[k][1] as Node3D).visible = green


func _tower() -> void:
	for i in 6:
		var l := Label3D.new()
		l.font_size = 72
		l.pixel_size = 0.0088
		l.outline_size = 0
		l.modulate = [Color("#f2c95a"), CREAM, Color("#a9dcc3")][i / 2]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i % 2 == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.position = Vector3(533.0 + (-2.1 if i % 2 == 0 else 2.1), _y(Vector2(533, -795.5)) + [5.6, 4.56, 3.78][i / 2], -799.4 + 2.24)
		add_child(l)
		_board.append(l)
	board(["RECORD", "—", "TOI", "—", "ÉCART", "—"])


func board(texts: Array) -> void:
	for i in 6:
		if _board[i].text != texts[i]:
			_board[i].text = texts[i]


# ————————————————————————— Le public —————————————————————————

func _public() -> void:
	for s: Array in C.STANDS:
		_stands.append(g._decor.veil.number("objet:ck_stand:%.2f:%.2f" % [s[0], s[1]]) - 1)
		var row := Node3D.new()
		add_child(row)
		_rows.append(row)
		for v in VARIANTS:
			for up in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = side.mesh(("ck_fanup_%d" if up else "ck_fan_%d") % v)
				(_stand if up else _sit).append(mm)
				_multi(mm, row)


## Qui est venu aujourd'hui : part des places prises. À appeler hors de la vue ou dans le noir.
func fill(share: float, rng: RandomNumberGenerator, keep_free: Array) -> void:
	fans.clear()
	var count := []
	count.resize(VARIANTS * C.STANDS.size())
	count.fill(0)
	for s in C.STANDS.size():
		var c := Vector2(C.STANDS[s][0], C.STANDS[s][1])
		var base := _y(c + Vector2(0, 7.4))
		for r in C.ROWS:
			for bench in 4:
				for seat in 7:
					var x := -10.5 + bench * 5.4 + 0.36 + seat * 0.65
					if rng.randf() > share or s == 0 and r == int(keep_free[0]) and absf(x - float(keep_free[1])) < 0.9:
						continue
					var v := rng.randi() % VARIANTS + s * VARIANTS
					fans.append({"stand": s, "x": c.x + x + rng.randf_range(-0.05, 0.05), "z": c.y + float(C.ROW.y) - r * float(C.ROW.deep), "y": base + float(C.ROW.up) + r * float(C.ROW.rise) + float(C.ROW.seat),
						"v": v, "i": count[v], "up": 0.0, "k": rng.randf_range(0.9, 1.06), "phase": rng.randf() * TAU, "turn": rng.randf_range(-0.22, 0.22), "shown": -1.0})
					count[v] += 1
	for v in _sit.size():
		_sit[v].instance_count = 0
		_stand[v].instance_count = 0
		_sit[v].instance_count = count[v]
		_stand[v].instance_count = count[v]
	for f in fans:
		_pose(f, 0.0, 0.0)


const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))


## lift : 0 assis, 1 debout les bras en l'air ; hop : petit saut (m).
func _pose(f: Dictionary, lift: float, hop: float) -> void:
	f.shown = lift
	var b := Basis(Vector3.UP, f.turn).scaled(Vector3.ONE * float(f.k))
	if lift > 0.4:
		_sit[f.v].set_instance_transform(f.i, GONE)
		_stand[f.v].set_instance_transform(f.i, Transform3D(b, Vector3(f.x, float(f.y) - 0.06 - 0.14 * (1.0 - lift) + hop, float(f.z) + 0.22)))
	else:
		_stand[f.v].set_instance_transform(f.i, GONE)
		_sit[f.v].set_instance_transform(f.i, Transform3D(b, Vector3(f.x, float(f.y) + lift * 0.18, f.z)))


## want : func(x du monde, tribune) → 0 à 1 : à quel point on se lève à cet endroit. noise : la tribune saute de joie.
func cheer(delta: float, want: Callable, time: float) -> void:
	for f in fans:
		var to: float = want.call(float(f.x), int(f.stand))
		f.up = move_toward(float(f.up), to, delta * (6.5 if to > float(f.up) else 4.0))
		if float(f.up) > 0.01 or float(f.shown) != 0.0:
			_pose(f, f.up, maxf(0.0, sin(time * 9.0 + float(f.phase))) * 0.12 * float(f.up))


## Une tribune qui devient transparente pour laisser voir le joueur emmène son public.
func fade_stands() -> void:
	for k in _stands.size():
		Veil.fade(_rows[k], g._decor.veil.opacity_of(_stands[k]))


# ————————————————————————— La voiture fantôme —————————————————————————

func ghost(style: String, where: Array) -> void:
	if where.is_empty():
		if _ghost:
			_ghost.visible = false
		return
	if _ghost == null or _ghost_style != style:
		if _ghost:
			_ghost.queue_free()
		_ghost_style = style
		_ghost = VehicleModel.new(Color("#bfeaf2"), style)
		add_child(_ghost)
		if _ghost_mat == null:
			_ghost_mat = StandardMaterial3D.new()
			_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_ghost_mat.albedo_color = Color(0.72, 0.95, 1.0, 0.3)
			_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ghost_mat.rim_enabled = true
		_veil(_ghost)
	_ghost.visible = true
	var q: Vector2 = where[0]
	_ghost.position = Vector3(q.x, _y(q) + 0.03, q.y)
	_ghost.rotation.y = -float(where[1])


func _veil(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = _ghost_mat
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# (Une fois la tache d'ombre voilée, elle ferait un rectangle clair.)
			if c.mesh is QuadMesh or c.mesh is PlaneMesh:
				c.visible = false
		elif c is CPUParticles3D or c is GPUParticles3D:
			c.emitting = false
			c.visible = false
		_veil(c)
