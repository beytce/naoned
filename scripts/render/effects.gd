class_name Effects
extends Node3D
## Petits effets de combat, sobres : traits de balle, éclair au bout du canon, « pouf » à l'impact,
## étoile quand un coup porte, arc bleu du taser. Aucun sang.
## Style jouet (étape 20) : bouffées de coton qui gonflent puis rétrécissent, étoiles qui tournent,
## étincelles en petites étoiles, confettis de verre, poussière sous les pas et les pneus.

var _live: Array[Dictionary] = []   # {node, life, max, grow}
static var _mats := {}
static var _sphere: SphereMesh
static var _box: BoxMesh
static var _star_mesh: ArrayMesh
static var _flash_mesh: ArrayMesh
static var _shaded := {}


## La nuit (0 à 1) : la lueur d'un coup de poing ne doit pas éclairer la rue comme une explosion.
var dark := 0.0


func _init() -> void:
	name = "Effets"


static func _mat(color: Color) -> StandardMaterial3D:
	# (Une couleur peut dépasser 1 : elle éblouit un peu. to_html la ramènerait à 1.)
	var key := str(color)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		_mats[key] = m
	return _mats[key]


## Matière de coton / pâte (éclairée, mate) pour la fumée et la poussière.
static func _soft(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _shaded.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		m.roughness = 0.9
		m.rim_enabled = true
		m.rim = 0.5
		_shaded[key] = m
	return _shaded[key]


## Étoile à cinq branches, épaisse et bombée (jouet).
static func _star() -> ArrayMesh:
	if _star_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts: Array[Vector2] = []
		for k in 10:
			var r := 0.5 if k % 2 == 0 else 0.22
			var a := k * PI / 5.0 - PI / 2.0
			pts.append(Vector2(cos(a), sin(a)) * r)
		for side in [-1.0, 1.0]:
			var tip := Vector3(0, 0, 0.12 * side)
			for k in 10:
				var a := pts[k]
				var b := pts[(k + 1) % 10]
				var va := Vector3(a.x, a.y, 0)
				var vb := Vector3(b.x, b.y, 0)
				var nrm: Vector3 = (vb - va).cross(tip - va).normalized() * float(side)
				st.set_normal(nrm)
				if side > 0:
					st.add_vertex(va); st.add_vertex(vb); st.add_vertex(tip)
				else:
					st.add_vertex(vb); st.add_vertex(va); st.add_vertex(tip)
		_star_mesh = st.commit()
	return _star_mesh


## Éclat à huit pointes inégales, plat : la forme d'un choc plutôt que celle d'une étoile.
static func _flash() -> ArrayMesh:
	if _flash_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts: Array[Vector3] = []
		for k in 16:
			var r: float = 0.2 if k % 2 else (0.56 if k % 4 == 0 else 0.36)
			pts.append(Vector3(cos(k * TAU / 16.0), sin(k * TAU / 16.0), 0.0) * r)
		st.set_normal(Vector3.BACK)
		for k in 16:
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(pts[(k + 1) % 16])
			st.add_vertex(pts[k])
		_flash_mesh = st.commit()
	return _flash_mesh


## Effet avec vitesse et gravité (étincelles, confettis) ; spin : rotation (rad/s).
func _fly(mesh: Mesh, mat: Material, pos: Vector3, vel: Vector3, life: float, size: float, gravity := 9.0, spin := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	m.scale = Vector3.ONE * size
	add_child(m)
	_live.append({"node": m, "life": life, "max": life, "grow": 0.0, "vel": vel, "gravity": gravity, "spin": spin, "size": size})
	return m


## Bouffée de coton : gonfle vite, puis se dégonfle doucement en montant.
func _cotton(pos: Vector3, color: Color, size: float, life: float, rise := 0.6) -> void:
	var m := _fly(_ball(), _soft(color), pos, Vector3(randf_range(-0.3, 0.3), rise, randf_range(-0.3, 0.3)), life, size, 0.0)
	_live[-1]["pop"] = true
	m.scale = Vector3.ONE * size * 0.3


func _add(mesh: Mesh, color: Color, pos: Vector3, life: float, grow: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	add_child(m)
	_live.append({"node": m, "life": life, "max": life, "grow": grow})
	return m


static func _ball() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 10
		_sphere.rings = 5
	return _sphere


static func _bar() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3(1, 1, 1)
	return _box


## Trait de balle entre deux points au sol (à hauteur de main).
func tracer(a: Vector2, b: Vector2, color := Color(1.0, 0.95, 0.7, 0.9), height := 1.0) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var m := _add(_bar(), color, Vector3((a.x + b.x) / 2, height, (a.y + b.y) / 2), 0.09, 0.0)
	m.scale = Vector3(len, 0.05, 0.05)
	m.rotation.y = -(b - a).angle()


## Trait de balle entre deux points de l'espace (tir qui vient d'en haut).
func tracer3(a: Vector3, b: Vector3, color := Color(1.0, 0.95, 0.7, 0.9)) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var m := _add(_bar(), color, (a + b) / 2.0, 0.12, 0.0)
	m.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	m.scale = Vector3(0.04, 0.04, len)


func muzzle(p: Vector2, height := 1.0) -> void:
	var m := _add(_ball(), Color(1.0, 0.92, 0.55, 0.95), Vector3(p.x, height, p.y), 0.07, 2.0)
	m.scale = Vector3.ONE * 0.3


## Douille éjectée : une goutte de laiton qui saute sur le côté.
func shell(p: Vector2, facing: float, height := 1.0) -> void:
	if _brass == null:
		_brass = StandardMaterial3D.new()
		_brass.albedo_color = Color("#e2b34a")
		_brass.metallic = 0.4
		_brass.roughness = 0.35
	var right := Vector2.from_angle(facing + PI / 2.0)
	_fly(_bar(), _brass, Vector3(p.x, height, p.y), Vector3(right.x * 1.8, 2.4, right.y * 1.8), 0.55, 0.07, 11.0, 14.0)


var _brass: StandardMaterial3D


## Quelque chose de petit qui échappe d'une main (téléphone).
func dropped(at: Vector3, color := Color("#2f2a3a"), ground := -INF) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	_fly(_bar(), mat, at, Vector3(randf_range(-0.8, 0.8), 1.4, randf_range(-0.8, 0.8)), 2.2 if ground > -INF else 0.6, 0.16, 9.0, 9.0)
	if ground > -INF:
		_live[-1]["floor"] = ground + 0.03


## Petit nuage clair à l'impact (balle dans un mur, une voiture, une figurine).
func puff(p: Vector2, height := 0.9) -> void:
	for k in 3:
		_cotton(Vector3(p.x + randf_range(-0.15, 0.15), height + randf_range(-0.1, 0.15), p.y + randf_range(-0.15, 0.15)),
			Color(0.97, 0.96, 0.93, 0.95), randf_range(0.22, 0.34), randf_range(0.35, 0.55), 0.8)


## Éclat quand un coup porte (étape 39) : grand et très bref — une étoile crème ourlée d'ocre, quatre éclats
## en croix, une lueur au sol. Tout a disparu en un huitième de seconde : on le sent plus qu'on ne le voit.
func star(p: Vector2, ground := 0.0) -> void:
	var at := Vector3(p.x, ground + 1.35, p.y)
	var turn := randf() * TAU
	for k in 2:
		var m := _add(_flash(), Color(2.6, 1.25, 0.22, 1.0) if k == 0 else Color(3.2, 3.0, 2.3, 1.0), at + Vector3(0, 0.02 * k, 0.05 * k), 0.12, 0.0)
		# Face à la caméra, inclinée de 45°.
		m.basis = Basis(Vector3.RIGHT, -PI / 4.0) * Basis(Vector3.BACK, turn)
		_live[-1]["burst"] = 1.25 - 0.45 * k
		m.scale = Vector3.ONE * 0.6
	for k in 4:
		var a := turn + PI / 4.0 + k * PI / 2.0
		var way := Basis(Vector3.RIGHT, -PI / 4.0) * Vector3(cos(a), sin(a), 0.0)
		var s := _fly(_ball(), _mat(Color(3.0, 2.4, 1.2, 1.0)), at + way * 0.6, way * 8.0, 0.13, 0.5, 0.0)
		s.basis = Basis(Vector3.RIGHT, -PI / 4.0) * Basis(Vector3.BACK, a)
		_live[-1]["shard"] = Vector3(0.5, 0.085, 0.085)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.5)
	glow.omni_range = 4.5
	glow.shadow_enabled = false
	glow.position = Vector3(p.x, ground + 1.0, p.y)
	add_child(glow)
	_live.append({"node": glow, "life": 0.1, "max": 0.1, "grow": 0.0, "light": lerpf(2.6, 0.5, dark)})


## Réussite (argent gagné, mission finie) : quelques paillettes crème qui montent et s'éteignent.
func twinkle(p: Vector2, ground := 0.0) -> void:
	for k in 8:
		var a := k * TAU / 8.0 + randf_range(-0.3, 0.3)
		var r := randf_range(0.5, 0.95)
		_fly(_star(), _mat(Color(2.8, 2.6, 2.0, 1.0) if k % 3 else Color(2.6, 1.6, 0.5, 1.0)),
			Vector3(p.x + cos(a) * r, ground + randf_range(0.7, 1.9), p.y + sin(a) * r * 0.7), Vector3(cos(a) * 0.5, randf_range(1.3, 2.4), sin(a) * 0.4),
			randf_range(0.38, 0.55), randf_range(0.16, 0.28), 1.5, 7.0)


## Des confettis en travers de la ligne d'arrivée.
func confetti(p: Vector2, ground: float, wide: float) -> void:
	for k in 46:
		var a := randf() * TAU
		var r := sqrt(randf()) * wide
		_fly(_bar(), _mat(Color(["#e4483a", "#f2c95a", "#5ec4b6", "#f6ecd2", "#8f7bd0"][k % 5])), Vector3(p.x + cos(a) * r, ground + randf_range(2.6, 5.2), p.y + sin(a) * r),
			Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 2.2), randf_range(-0.8, 0.8)), randf_range(1.4, 2.6), 0.2, 2.1, randf_range(-9.0, 9.0))
		_live[-1]["shard"] = Vector3(0.17, 0.02, 0.1)


## Brins qui sautent sous les pas dans l'herbe.
func blades(p: Vector2, ground := 0.0) -> void:
	for k in 3:
		var a := randf() * TAU
		var m := _fly(_bar(), _mat(Color(0.52, 0.68, 0.24, 1.0) if k % 2 else Color(0.4, 0.57, 0.2, 1.0)), Vector3(p.x, ground + 0.12, p.y),
			Vector3(cos(a) * 1.1, randf_range(1.5, 2.4), sin(a) * 1.1), randf_range(0.28, 0.4), 0.3, 11.0, 9.0)
		_live[-1]["shard"] = Vector3(0.16, 0.035, 0.05)
		m.scale = Vector3(0.16, 0.035, 0.05)


## Étincelles en petites étoiles (choc de carrosserie) ; force : 0…1.
func sparks(p: Vector2, ground := 0.0, force := 1.0) -> void:
	for k in int(4 + force * 8):
		var a := randf() * TAU
		var sp := randf_range(2.0, 6.0) * (0.5 + force)
		_fly(_star(), _mat(Color(1.0, randf_range(0.75, 0.95), 0.35, 1.0)), Vector3(p.x, ground + 0.6, p.y),
			Vector3(cos(a) * sp, randf_range(2.0, 5.0), sin(a) * sp), randf_range(0.3, 0.6), randf_range(0.1, 0.18), 14.0, 15.0)


## Confettis de verre (vitre brisée) : petits carrés bleu clair qui tombent en tournant.
func glass(p: Vector2, ground := 0.0) -> void:
	for k in 10:
		var a := randf() * TAU
		var sp := randf_range(1.0, 3.5)
		var m := _fly(_bar(), _mat(Color(0.75, 0.9, 1.0, 0.9)), Vector3(p.x, ground + 1.1, p.y),
			Vector3(cos(a) * sp, randf_range(1.0, 3.0), sin(a) * sp), randf_range(0.5, 0.9), 0.09, 11.0, 10.0)
		m.scale.y = 0.02


## Petite bouffée de poussière au sol (pas de course, freinage, dérapage).
func dust(p: Vector2, ground := 0.0, color := Color(0.9, 0.86, 0.78, 0.8)) -> void:
	_cotton(Vector3(p.x, ground + 0.15, p.y), color, randf_range(0.25, 0.4), randf_range(0.4, 0.7), 0.35)


## Volute de pneu (fumée, terre, sable) : part près du sol, gonfle et traîne derrière la roue.
func tyre_cloud(p: Vector2, ground: float, color: Color, size: float, drag: Vector2) -> void:
	var vel := Vector3(drag.x + randf_range(-0.4, 0.4), randf_range(0.5, 1.1), drag.y + randf_range(-0.4, 0.4))
	var m := _fly(_ball(), _soft(color), Vector3(p.x, ground + 0.15, p.y), vel, randf_range(0.55, 1.0), size * randf_range(0.8, 1.25), 0.0)
	_live[-1]["pop"] = true
	_live[-1]["swell"] = 1.0
	m.scale = Vector3.ONE * 0.05


## Gerbe d'eau sous une roue : gouttes plates qui retombent vite.
func wheel_spray(p: Vector2, ground: float, color: Color, force: float, drag: Vector2) -> void:
	for k in 2:
		var vel := Vector3(drag.x + randf_range(-0.8, 0.8), randf_range(1.2, 2.6) * (0.5 + force), drag.y + randf_range(-0.8, 0.8))
		_fly(_ball(), _mat(color), Vector3(p.x, ground + 0.1, p.y), vel, randf_range(0.3, 0.5), randf_range(0.1, 0.24) * (0.6 + force), 9.0)


## Petite flamme à l'échappement (sportive qui pétarade).
func pop_flame(p: Vector2, height: float) -> void:
	for k in 2:
		var m := _add(_ball(), Color(1.0, 0.65 - 0.2 * k, 0.2, 0.95), Vector3(p.x, height, p.y), 0.09 + 0.04 * k, 3.0)
		m.scale = Vector3.ONE * (0.16 + 0.08 * k)


func zap(a: Vector2, b: Vector2) -> void:
	tracer(a, b, Color(0.55, 0.8, 1.0, 0.95), 1.0)
	var m := _add(_ball(), Color(0.6, 0.85, 1.0, 0.85), Vector3(b.x, 1.0, b.y), 0.3, 2.0)
	m.scale = Vector3.ONE * 0.35


## Gerbe d'eau (un conteneur tombe à la mer).
func splash(p: Vector2) -> void:
	for i in 14:
		var ball := SphereMesh.new()
		ball.radius = randf_range(0.25, 0.7)
		ball.height = ball.radius * 2.0
		_add(ball, Color(0.88, 0.95, 0.98, 0.75), Vector3(p.x + randf_range(-3, 3), randf_range(-0.4, 1.6), p.y + randf_range(-1.6, 1.6)), randf_range(0.5, 1.0), 1.4)


## Gouttes qui giclent (on tombe à l'eau, on plonge, on ressort). force : 0…1.
func droplets(p: Vector2, level: float, force := 1.0) -> void:
	for i in int(lerpf(8.0, 20.0, force)):
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		_fly(_ball(), _soft(Color(0.93, 0.99, 1.0, 0.95)), Vector3(p.x, level + 0.1, p.y) + out * randf_range(0.2, 0.5),
			out * randf_range(0.8, 2.6) * force + Vector3.UP * randf_range(2.2, 5.2) * (0.6 + 0.4 * force), randf_range(0.35, 0.65), randf_range(0.09, 0.2), 14.0)


## Une goutte qui tombe de ses habits et s'écrase au sol. force : à quelle vitesse elle est lancée (il s'ébroue).
func drip(at: Vector3, ground: float, force := 0.4) -> void:
	var a := randf() * TAU
	_fly(_ball(), _soft(Color(0.8, 0.93, 0.97, 0.95)), at, Vector3(cos(a) * force, 0.3 + 0.5 * force, sin(a) * force), 0.6, 0.065, 11.0)
	_live[-1]["floor"] = ground + 0.02


## Une mèche coupée qui tombe.
func lock(at: Vector3, color: Color, ground: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	_fly(_ball(), mat, at, Vector3(randf_range(-0.5, 0.5), 0.5, randf_range(0.0, 0.5)), 1.6, 0.085, 5.0, 7.0)
	_live[-1]["tuft"] = Vector3(1.5, 0.32, 0.6)
	_live[-1]["floor"] = ground


## Fumigène lancé : il part de la main en cloche, rebondit deux fois, roule, puis fume là où il s'est arrêté.
## m : la boîte. Elle touche le sol après LOB s. land : appelé à chaque rebond.
const LOB := 0.38


func can(m: Node3D, from: Vector3, to: Vector3, stay: float, land: Callable) -> void:
	add_child(m)
	m.position = from
	_live.append({"node": m, "life": stay, "max": stay, "grow": 0.0, "can": [from, to], "hits": 0, "land": land})


func _roll_can(e: Dictionary) -> void:
	var age: float = e.max - e.life
	var from: Vector3 = e.can[0]
	var to: Vector3 = e.can[1]
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	way = way.normalized() if way.length() > 0.01 else Vector3(1, 0, 0)
	# [fin, hauteur du rebond, jusqu'où] : la cloche, deux rebonds, un petit roulé.
	var at: Vector3
	if age < LOB:
		var u := age / LOB
		at = from.lerp(to, u) + Vector3(0, 1.1 * 4.0 * u * (1.0 - u), 0)
	elif age < LOB + 0.22:
		var u := (age - LOB) / 0.22
		at = to + way * 0.3 * u + Vector3(0, 0.3 * 4.0 * u * (1.0 - u), 0)
	elif age < LOB + 0.36:
		var u := (age - LOB - 0.22) / 0.14
		at = to + way * (0.3 + 0.14 * u) + Vector3(0, 0.1 * 4.0 * u * (1.0 - u), 0)
	else:
		var u := clampf((age - LOB - 0.36) / 0.4, 0.0, 1.0)
		at = to + way * (0.44 + 0.22 * (1.0 - (1.0 - u) * (1.0 - u)))
	var hits := 0 if age < LOB else (1 if age < LOB + 0.22 else (2 if age < LOB + 0.36 else 3))
	if hits > e.hits:
		e.hits = hits
		if hits < 3 and (e.land as Callable).is_valid():
			e.land.call(hits)
	var spin := minf(age, LOB + 0.36) * 15.0 + clampf(age - LOB - 0.36, 0.0, 0.4) * 5.0
	# Couché au sol, il finit de rouler sur lui-même.
	var lay := smoothstep(LOB, LOB + 0.36, age)
	var b := Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, lerpf(spin, PI / 2.0, lay)) * Basis(Vector3.UP, spin * lay)
	(e.node as Node3D).transform = Transform3D(b.scaled_local(Vector3.ONE * minf(1.15, e.life * 4.0)), at + Vector3(0, 0.05, 0))


## Pot d'échappement : une petite bouffée claire qui monte derrière la voiture.
func exhaust(at: Vector3, back: Vector3, strong := false) -> void:
	_fly(_ball(), _soft(Color(0.9, 0.89, 0.88, 0.4 if strong else 0.26)), at, back * (0.9 if strong else 0.45) + Vector3(0, 0.28, 0), 0.7 if strong else 0.55, 0.26 if strong else 0.17, 0.0)
	_live[-1]["pop"] = true


## Une bulle qui monte crever à la surface.
func bubble_up(p: Vector2, level: float) -> void:
	_fly(_ball(), _soft(Color(0.88, 0.98, 1.0, 0.9)), Vector3(p.x, level - 0.15, p.y), Vector3(0, 0.45, 0), 0.5, randf_range(0.08, 0.17), 0.0)


## Explosion d'une voiture : éclair, boules de feu qui gonflent, fumée sombre qui monte.
## ground : hauteur du sol à cet endroit.
func explosion(p: Vector2, ground := 0.0) -> void:
	var c := Vector3(p.x, ground + 1.0, p.y)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.7, 0.35)
	flash.light_energy = 6.0
	flash.omni_range = 18.0
	flash.position = c + Vector3(0, 1.5, 0)
	add_child(flash)
	_live.append({"node": flash, "life": 0.45, "max": 0.45, "grow": 0.0, "light": 6.0})
	for k in 7:
		var off := Vector3(randf_range(-1.2, 1.2), randf_range(0.0, 1.2), randf_range(-1.2, 1.2))
		var col: Color = [Color(1.0, 0.95, 0.6, 0.95), Color(1.0, 0.6, 0.15, 0.9), Color(0.95, 0.35, 0.08, 0.85)][k % 3]
		var m := _add(_ball(), col, c + off, randf_range(0.45, 0.8), 2.2)
		m.scale = Vector3.ONE * randf_range(1.2, 2.2)
	for k in 9:
		var off := Vector3(randf_range(-2.0, 2.0), randf_range(0.5, 2.5), randf_range(-2.0, 2.0))
		_cotton(c + off, Color(0.3, 0.29, 0.32, 0.9), randf_range(1.2, 2.0), randf_range(1.8, 2.8), randf_range(1.0, 2.2))
	sparks(p, ground, 1.0)


## Jet de bombe au poivre : un nuage orangé qui s'étire de la main jusqu'au bout du jet.
func spray(a: Vector2, b: Vector2, ground := 0.0) -> void:
	for k in 6:
		var t := (k + 1) / 6.0
		var p := a.lerp(b, t)
		_cotton(Vector3(p.x, ground + 1.2, p.y), Color(1.0, 0.62, 0.35, 0.75), 0.4 + t * 0.9, 0.7 + t * 0.4, 0.2)


## Bouffée d'un nuage de fumigène (grosse, gris clair, lente).
func smoke_puff(p: Vector2, ground := 0.0, size := 2.5) -> void:
	_cotton(Vector3(p.x, ground + size * 0.35, p.y), Color(0.86, 0.86, 0.9, 0.92), size, randf_range(2.2, 3.2), 0.35)


## Vapeur d'eau : blanche, elle monte vite et se défait (le feu qu'on éteint).
func steam(p: Vector2, height := 0.8) -> void:
	_cotton(Vector3(p.x, height, p.y), Color(0.96, 0.97, 1.0, 0.8), randf_range(0.7, 1.3), randf_range(0.9, 1.5), 1.9)


func _process(delta: float) -> void:
	for e in _live.duplicate():
		e.life -= delta
		var node: Node3D = e.node
		if e.life <= 0:
			_live.erase(e)
			node.queue_free()
			continue
		if e.has("can"):
			_roll_can(e)
			continue
		var m := node as MeshInstance3D
		var t: float = e.life / e.max
		if e.has("light"):
			(e.node as OmniLight3D).light_energy = e.light * t
			continue
		if e.has("vel"):
			e.vel.y -= e.gravity * delta
			m.position += e.vel * delta
			if e.has("floor") and m.position.y < e.floor:
				# Il rebondit une fois ou deux, puis reste là un instant.
				m.position.y = e.floor
				e.vel = Vector3(e.vel.x * 0.4, -e.vel.y * 0.32 if e.vel.y < -0.8 else 0.0, e.vel.z * 0.4)
				e.spin *= 0.3
			if e.spin != 0.0:
				m.rotate_y(e.spin * delta)
			if e.has("pop"):
				# Coton : gonfle en 15 % de sa vie (avec un petit rebond), puis fond.
				var age := 1.0 - t
				var k := minf(1.0, age / 0.15)
				var bump := 1.0 + 0.25 * sin(k * PI) if age < 0.15 else lerpf(1.0, 0.2, (age - 0.15) / 0.85)
				if e.has("swell"):
					# Fumée de pneu : elle continue de gonfler en s'éclaircissant.
					k = 1.0
					bump = 0.35 + 1.5 * sqrt(age)
				m.scale = Vector3.ONE * e.size * k * bump
				m.transparency = smoothstep(0.1 if e.has("swell") else 0.6, 1.0, age)
			elif e.has("tuft"):
				m.basis = m.basis.orthonormalized().scaled_local(e.tuft * e.size * minf(1.0, t * 3.0))
			elif e.has("shard"):
				var way := m.basis.orthonormalized()
				m.basis = way.scaled_local(e.shard * maxf(0.15, minf(1.0, t * 2.0)))
			else:
				m.scale = Vector3.ONE * e.size * minf(1.0, t * 3.0) * Vector3(1, 0.25 if m.mesh == _box else 1.0, 1)
			continue
		if e.has("burst"):
			# L'étoile du coup : elle s'ouvre d'un coup, puis se referme net.
			var o := sin(minf(1.0, (1.0 - t) * 1.6 + 0.3) * PI / 2.0) * minf(1.0, t * 2.5)
			m.basis = m.basis.orthonormalized().scaled_local(Vector3.ONE * maxf(0.05, e.burst * o))
			continue
		if e.has("rise"):
			m.position.y += e.rise * delta
		m.transparency = 1.0 - t
		if e.grow > 0:
			m.scale *= 1.0 + e.grow * delta
