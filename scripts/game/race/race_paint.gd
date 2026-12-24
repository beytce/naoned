class_name RacePaint
extends Node3D
## Ce qui se peint au sol et brille pendant une course : damier de la ligne, cases de la grille, chevrons avant les virages,
## et la porte suivante (une bande de lumière en travers de la route, qui s'éteint quand on la passe). Tout suit le relief.

const CREAM := Color("#f6ecd2")
const DARK := Color("#2a2430")
const GOLD := Color("#ffcf5a")

var height: Callable
var path: RacePath
var _gate := MeshInstance3D.new()
var _gate_mat := StandardMaterial3D.new()
var _glow := 0.0
var _passed := 0.0
var _at := -1


func _init(p: RacePath, ground: Callable) -> void:
	path = p
	height = ground
	name = "Parcours"
	_gate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gate_mat.vertex_color_use_as_albedo = true
	_gate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gate_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gate.material_override = _gate_mat
	_gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gate)


## Tout ce qui ne bouge pas, en une seule maille. grid : places de départ [[point, cap]…] ; ends : lignes à damier (indices).
func lay(grid: Array, ends: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in ends:
		_checker(st, k)
	for g: Array in grid:
		_slot(st, g[0], g[1])
	for o in path.notes:
		if not o.jump:
			_chevrons(st, o)
	_flat(st)


## Un quadrilatère posé au sol, coupé tous les mètres pour épouser la route.
func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color, up := 0.05) -> void:
	var n := maxi(1, ceili(maxf(a.distance_to(b), d.distance_to(c)) / 1.2))
	var m := maxi(1, ceili(maxf(a.distance_to(d), b.distance_to(c)) / 1.2))
	for i in n:
		for j in m:
			var q := []
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var u := e.x / n
				var v := e.y / m
				var p := a.lerp(b, u).lerp(d.lerp(c, u), v)
				q.append(Vector3(p.x, float(height.call(p)) + up, p.y))
			for t: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(color)
				st.set_normal(Vector3.UP)
				st.add_vertex(q[t])


func _checker(st: SurfaceTool, k: int) -> void:
	var c := path.at(k)
	var w := path.way(k)
	var r := path.right(k)
	var half := path.half_at(k)
	var n := maxi(4, int(round(half * 2.0 / 0.62)))
	var cell := half * 2.0 / n
	for row in 3:
		for i in n:
			var a := c + r * (-half + i * cell) + w * (row - 1.5) * 0.62
			_quad(st, a, a + r * cell, a + r * cell + w * 0.62, a + w * 0.62, CREAM if (row + i) % 2 == 0 else DARK)


func _slot(st: SurfaceTool, c: Vector2, heading: float) -> void:
	var f := Vector2.from_angle(heading)
	var r := Vector2(-f.y, f.x)
	var front := c + f * 2.7
	_quad(st, front - r * 1.25, front + r * 1.25, front + r * 1.25 - f * 0.16, front - r * 1.25 - f * 0.16, Color(CREAM, 0.9))
	for s: float in [-1.0, 1.0]:
		var e := front + r * 1.25 * s
		_quad(st, e - r * 0.08, e + r * 0.08, e + r * 0.08 - f * 1.5, e - r * 0.08 - f * 1.5, Color(CREAM, 0.9))


## Un rectangle peint où s'arrêter pile (Vasco), avec deux flèches pour y entrer.
func frame(c: Vector2, way: Vector2, length: float, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := Vector2(-way.y, way.x)
	var a := way * length * 0.5
	var b := r * width * 0.5
	for s: float in [-1.0, 1.0]:
		_quad(st, c + a * s - b, c + a * s + b, c + a * s * 0.94 + b, c + a * s * 0.94 - b, Color(GOLD, 0.95))
		_quad(st, c - a + b * s, c + a + b * s, c + a + b * s * 0.86, c - a + b * s * 0.86, Color(GOLD, 0.95))
	_quad(st, c - a - b, c + a - b, c + a + b, c - a + b, Color(GOLD, 0.16), 0.045)
	_flat(st)


func _flat(st: SurfaceTool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Trois chevrons sur la route, dans le sens du virage, avant d'y entrer (plus il est serré, plus ils sont rouges).
func _chevrons(st: SurfaceTool, o: Dictionary) -> void:
	if int(o.grade) > 4:
		return
	var tint: Color = [CREAM, Color("#e2512f"), Color("#ea7a2d"), Color("#f0b23c"), Color("#f3e2a8")][int(o.grade)]
	for i in 3:
		var k: int = int(o.k) - 9 + i * 2
		if not path.loop and k < 2:
			continue
		var c := path.at(k)
		var w := path.way(k)
		var r := path.right(k)
		var s: float = o.side
		var half := minf(path.half_at(k) * 0.5, 1.9)
		# Un V couché, pointe du côté où l'on tourne.
		var tip := c + r * s * half * 0.75
		for up: float in [1.0, -1.0]:
			var tail := c - r * s * half * 0.35 + w * up * 1.0
			var thick := r * s * 0.62
			_quad(st, tail - thick, tail, tip, tip - thick, Color(tint, 0.88), 0.045)


## La porte à passer maintenant (indice sur le parcours).
func gate(k: int) -> void:
	if k == _at:
		return
	_at = k
	_passed = 0.0
	if k < 0:
		_gate.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := path.at(k)
	var w := path.way(k)
	var r := path.right(k)
	var half := path.half_at(k)
	# Une bande vive, et un voile de lumière qui monte de chaque côté.
	_quad(st, c - r * half - w * 0.35, c + r * half - w * 0.35, c + r * half + w * 0.35, c - r * half + w * 0.35, Color(GOLD, 0.95), 0.06)
	for e: float in [1.0, -1.0]:
		_quad(st, c - r * half + w * 0.35 * e, c + r * half + w * 0.35 * e, c + r * half + w * 1.5 * e, c - r * half + w * 1.5 * e, Color(GOLD, 0.24), 0.055)
	_gate.mesh = st.commit()


func passed() -> void:
	_passed = 1.0


func _process(delta: float) -> void:
	_glow += delta
	_gate_mat.albedo_color = Color(1.15, 1.1, 1.0, 0.72 + 0.28 * sin(_glow * 5.0))
