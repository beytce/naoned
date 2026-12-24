class_name StrangerTale
extends StreetScene
## Un chapitre de l'histoire d'un inconnu (étape 41). Comme une rencontre de rue (il en a tous les outils), mais acceptée,
## suivie jusqu'au bout, et remerciée chez lui.

const STRANGERS := preload("res://data/strangers.gd")
const SIGHT := 11.0
const HALF := 0.72

var who := ""
var chapter := 0
## L'inconnu lui-même, à sa place habituelle.
var host: Npc
## L'essai est abouti mais imparfait (la lentille fêlée) : autre remerciement.
var poor := false
## Ce que font les mains du joueur tant que l'histoire le veut (« tray », « binoculars »…), et où (HandWork).
var pose := ""
var pose_at := Vector3.INF
var _cones := {}
var _arms: Node3D
var _eyes := {}


## Installe le chapitre ; faux : impossible.
func begin() -> bool:
	return true


func win() -> void:
	goal = Vector2.INF
	over = true
	won = true
	go("over")


func lose(why: String) -> void:
	over = true
	won = false
	goal = Vector2.INF
	set_meta("why", why)
	go("over")


func after(_delta: float) -> void:
	pass


## Un cadeau en plus de l'argent (une voiture, une lumière…), au moment du merci.
func gift() -> void:
	pass


## Le trottoir ou le chemin le plus proche d'un point.
## Ce point s'il est libre, sinon le plus proche où tenir debout (free_spot ramène trop loin des lieux sans chemin).
func solid(where: Vector2) -> Vector2:
	for r in [0.0, 1.0, 2.0, 3.5, 5.0]:
		for a in (1 if r == 0.0 else 10):
			var q: Vector2 = where + Vector2.from_angle(a * TAU / 10.0) * r
			if not g.world.blocked(q, 0.4) and not g.world.is_sea(q):
				return q
	return g.world.free_spot(where)


func foot(where: Vector2) -> Vector2:
	var n: Dictionary = g.world.nearest_node(where)
	return n.pos if not n.is_empty() else solid(where)


# ————————————————————————— Dans les bras —————————————————————————

## Il porte node devant lui, à deux mains (à l'écran). Pour le reste du jeu : ni course, ni saut, ni arme.
func lift(node: Node3D) -> void:
	_arms = node
	p.arms = true
	g.sound.play("draw_cloth", -12.0)


func set_down(where: Vector2, yaw := 0.0) -> void:
	if _arms == null:
		return
	put(_arms, where, yaw)
	_free_arms()
	g.sound.play("body_fall", -16.0)


func _free_arms() -> void:
	_arms = null
	p.arms = false
	p.model.hands().crate = Vector3.INF
	if p.model.pose == "carry":
		p.model.pose = ""


## À appeler à chaque image, les figurines en place.
func draw(_delta: float) -> void:
	if _arms and is_instance_valid(_arms):
		var on := p.vehicle == null
		_arms.visible = on and p.model.visible
		p.model.pose = "carry" if on else ""
		var body := p.model.body.global_transform
		_arms.global_transform = body * Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * 0.8 / CharacterModel.SCALE), Vector3(0.34, 0.42, 0))
		p.model.hands().crate = body.affine_inverse() * _arms.global_position
	for n: Npc in _cones:
		if not is_instance_valid(n):
			continue
		var c: MeshInstance3D = _cones[n]
		c.visible = calm(n)
		c.global_transform = Transform3D(Basis(Vector3.UP, -n.facing), here(n.pos2, 0.09))
		var k: float = _eyes.get(n, 0.0)
		(c.material_override as StandardMaterial3D).albedo_color = Color("#ffe08a").lerp(Color("#ff6a4a"), k) * Color(1, 1, 1, 0.3 + 0.2 * k)


func gone() -> void:
	if _arms:
		_free_arms()
	for n: Npc in _cones:
		if is_instance_valid(_cones[n]):
			_cones[n].queue_free()
	_cones.clear()
	pose = ""
	p.model.hands().work = ""
	hold_in(p.model, "")


# ————————————————————————— Ceux qui surveillent —————————————————————————

## Montre au sol ce que quelqu'un voit.
func watchful(n: Npc) -> void:
	_cones[n] = fan(HALF, SIGHT)


## Un éventail de lumière posé au sol, vers +x.
func fan(half: float, reach: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 14
	for i in steps:
		var a := lerpf(-half, half, float(i) / steps)
		var b := lerpf(-half, half, float(i + 1) / steps)
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(b), 0, sin(b)) * reach, Vector3(cos(a), 0, sin(a)) * reach]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color("#ffe08a40")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	return mi


## Une petite lampe (flotteur, fanal, lanterne), à ranger avec le reste.
func lamp(color: Color, reach: float, energy := 2.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.shadow_enabled = false
	g.add_child(l)
	things.append(l)
	return l


## Un globe qui luit (sans lumière portée).
func globe(color: Color, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 14
	ball.rings = 8
	mi.mesh = ball
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	things.append(mi)
	return mi


## Combien n a remarqué le joueur (0…1) : monte s'il est dans son champ, plus vite de près ; redescend sinon.
func noticed(n: Npc, delta: float, hidden := false) -> float:
	var rel := p.pos2 - n.pos2
	var see: bool = not hidden and p.alive and rel.length() < SIGHT and (absf(angle_difference(n.facing, rel.angle())) < HALF or rel.length() < 1.6) and g.world.clear_sight(n.pos2, p.pos2)
	var k: float = _eyes.get(n, 0.0)
	k = clampf(k + (delta * lerpf(2.6, 0.9, rel.length() / SIGHT) if see else -delta * 0.6), 0.0, 1.0)
	_eyes[n] = k
	return k


## Fait sa ronde de point en point, en s'arrêtant un peu pour regarder.
func patrol(n: Npc, route: Array, delta: float, speed := 1.4) -> void:
	var leg: int = n.get_meta("leg", 0)
	var rest: float = n.get_meta("rest", 0.0)
	if rest > 0.0:
		n.set_meta("rest", rest - delta)
		still(n, delta)
		n.facing += sin(rest * 1.8) * 0.9 * delta
		return
	if travel(n, route[leg % route.size()], speed, delta, 0.7):
		n.set_meta("leg", leg + 1)
		n.set_meta("rest", 2.4)
