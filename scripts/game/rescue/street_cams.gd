class_name StreetCams
extends RefCounted
## Les caméras de rue (étape 41, lot C) : accrochées aux réverbères des grands carrefours, elles balaient lentement la rue.
## Un crime dans leur champ part au central en deux secondes et demie, sans témoin ; pendant une poursuite, être filmé
## tient la police au courant. On passe hors du champ, on se masque, ou on casse la caméra (balle, batte, voiture dans
## le poteau). Le champ se dessine au sol seulement quand il compte : arme sortie, masque, ou recherché.

const R := preload("res://data/rescue.gd")

var g: Node
var p: Player
## {pos (pied du mât), at (la caméra), yaw (direction du milieu), dir, broken (s avant réparation), see (s), item, node, head, cone}
var list: Array[Dictionary] = []
var reports: Array[Dictionary] = []
var told := false
var _t := 0.0
var _heat := 0.0


func _init(game: Node) -> void:
	g = game
	p = game.player
	_place()


## Un réverbère près de chaque grand carrefour à feux, jamais deux caméras trop proches.
func _place() -> void:
	var lamps: Array = g.street.items.filter(func(it: Dictionary) -> bool: return it.kind == "lamp")
	for s: Dictionary in g.world.signals.signals:
		var c := Vector2(s.x, s.y)
		if list.any(func(o: Dictionary) -> bool: return (o.pos as Vector2).distance_to(c) < float(R.CAMS.apart)):
			continue
		var best := {}
		var bd := 26.0
		for it: Dictionary in lamps:
			var d: float = (it.pos as Vector2).distance_to(c)
			# (Au nord ou sur les côtés du carrefour : on doit la voir depuis le sud.)
			if d < bd and d > 5.0 and g.world.clear_sight((it.pos as Vector2).move_toward(c, 0.9), c):
				bd = d
				best = it
		if best.is_empty():
			continue
		var yaw: float = (c - (best.pos as Vector2)).angle()
		list.append({"pos": best.pos, "at": (best.pos as Vector2) + Vector2.from_angle(yaw) * 0.62, "yaw": yaw, "dir": yaw, "broken": 0.0, "see": 0.0, "item": best, "phase": float(list.size()) * 1.7})


func working(c: Dictionary) -> bool:
	return float(c.broken) <= 0.0


## La caméra voit-elle cet endroit ?
func sees(c: Dictionary, q: Vector2) -> bool:
	if not working(c):
		return false
	var d: Vector2 = q - (c.at as Vector2)
	return d.length() < float(R.CAMS.range) and absf(angle_difference(float(c.dir), d.angle())) < float(R.CAMS.half) and g.world.clear_sight(c.at, q) and not g.police.smoke.blocks(c.at, q)


func crime(kind: String, pos: Vector2) -> void:
	if g._interior != null:
		return
	for c in list:
		if (sees(c, p.pos2) or sees(c, pos)) and not reports.any(func(r: Dictionary) -> bool: return r.kind == kind):
			reports.append({"kind": kind, "t": float(R.CAMS.react), "cam": c, "pos": pos, "masked": p.mask_on, "car": p.vehicle})
			return


func physics(delta: float) -> void:
	_t += delta
	var police: Police = g.police
	for r in reports.duplicate():
		r.t -= delta
		if not working(r.cam):
			# Cassée avant que l'opérateur réagisse : rien n'est parti.
			reports.erase(r)
			continue
		if r.t > 0.0:
			continue
		reports.erase(r)
		# Un témoin appelait déjà pour la même chose : la caméra a été plus rapide.
		for w: Dictionary in police.pending.duplicate():
			if w.kind == r.kind:
				if is_instance_valid(w.npc):
					w.npc.remove_meta("calling")
				police.pending.erase(w)
		police.alarm(r.kind, r.pos, not r.masked)
		if r.car != null and is_instance_valid(r.car):
			police.known_car = r.car
		g.hud.toast("Une caméra de rue a tout filmé.", 3.0)
	_heat = move_toward(_heat, 1.0 if _matters() else 0.0, delta * 2.5)
	for c in list:
		if float(c.broken) > 0.0:
			c.broken = maxf(0.0, float(c.broken) - delta)
			if c.broken <= 0.0 and (ViewFrame.shows(c.pos) or c.item.state != "up"):
				c.broken = 4.0
			continue
		if c.item.state != "up":
			_break(c, false)
			continue
		if (c.pos as Vector2).distance_squared_to(p.pos2) > 3600.0:
			c.see = 0.0
			continue
		var watching: bool = police.stars > 0 and p.alive and g._interior == null and sees(c, p.pos2)
		if watching:
			# Elle s'arrête de balayer et le suit.
			c.see += delta
			c.dir = rotate_toward(float(c.dir), clampf(angle_difference(float(c.yaw), (p.pos2 - (c.at as Vector2)).angle()), -float(R.CAMS.sweep), float(R.CAMS.sweep)) + float(c.yaw), 1.4 * delta)
			if c.see > 0.8:
				police.last_known = p.pos2
				police.unseen_time = maxf(0.0, police.unseen_time - 1.6 * delta)
				if not told:
					told = true
					g.hud.toast("Une caméra te suit : la police sait où tu es. Sors de son champ, ou casse-la.", 4.5)
		else:
			c.see = maxf(0.0, float(c.see) - delta * 2.0)
			var want: float = float(c.yaw) + sin(_t * TAU / float(R.CAMS.period) + float(c.phase)) * float(R.CAMS.sweep)
			c.dir = rotate_toward(float(c.dir), want, 1.1 * delta)


## Le champ ne se montre que s'il compte.
func _matters() -> bool:
	return p.alive and g._interior == null and (g.police.stars > 0 or p.mask_on or not reports.is_empty() or (p.vehicle == null and p.weapon != "fists"))


## Un coup ou une balle : la caméra touchée pend au bout de son fil.
func strike(from: Vector2, facing: float, traces: Array, weapon: String) -> void:
	for c in list:
		if not working(c) or (c.pos as Vector2).distance_to(from) > 34.0:
			continue
		if traces.is_empty():
			if weapon in ["bat", "wrench"] and (c.pos as Vector2).distance_to(from) < 1.9 and absf(angle_difference(facing, ((c.pos as Vector2) - from).angle())) < 1.0:
				_break(c, true)
			continue
		for t: Array in traces:
			var a: Vector2 = t[0]
			var way: Vector2 = ((t[1] as Vector2) - a).normalized()
			var to: Vector2 = (c.at as Vector2) - a
			if to.dot(way) > 0.0 and to.dot(way) < 30.0 and absf(to.cross(way)) < 0.75 and g.world.clear_sight(a, c.at):
				_break(c, true)
				break


func _break(c: Dictionary, by_hand: bool) -> void:
	c.broken = float(R.CAMS.repair)
	c.see = 0.0
	g.effects.sparks(c.at, g._ground_at(c.pos) + float(R.CAMS.height) - 0.4, 0.5)
	g.city_audio.play_at("glass_break", c.pos, -6.0, p.pos2, 45.0)
	if by_hand:
		g.hud.toast("Caméra hors service.", 2.0)


func marks() -> Array:
	return list.filter(func(c: Dictionary) -> bool: return working(c)).map(func(c: Dictionary) -> Array: return [c.at, float(c.dir), float(c.see) > 0.0])


func reset() -> void:
	reports.clear()


# ————————————————————————— Affichage —————————————————————————

func draw(delta: float) -> void:
	for c in list:
		var close: bool = (c.pos as Vector2).distance_squared_to(p.pos2) < 4200.0
		if not close:
			if c.has("node"):
				(c.node as Node3D).queue_free()
				c.erase("node")
			continue
		if not c.has("node"):
			_build(c)
		var node: Node3D = c.node
		var head: Node3D = c.head
		node.visible = c.item.state == "up"
		if working(c):
			head.rotation = Vector3(0, -angle_difference(float(c.yaw), float(c.dir)), -0.42)
		else:
			# Elle pend et se balance au bout de son câble, de moins en moins.
			var age: float = float(R.CAMS.repair) - float(c.broken)
			head.rotation = Vector3(0.5 * sin(age * 5.0) * exp(-age * 0.6), 0.4, -1.35 + 0.3 * sin(age * 6.0) * exp(-age * 0.8))
			if age < 6.0 and randf() < delta * 1.4:
				g.effects.sparks(c.at, g._ground_at(c.pos) + float(R.CAMS.height) - 0.7, 0.1)
		(c.lamp as MeshInstance3D).visible = working(c) and (float(c.see) > 0.0 or fmod(_t, 1.4) < 0.7)
		_field(c)


func _build(c: Dictionary) -> void:
	var node := Node3D.new()
	g.add_child(node)
	node.position = Vector3((c.pos as Vector2).x, g._ground_at(c.pos) + float(R.CAMS.height), (c.pos as Vector2).y)
	node.rotation.y = -float(c.yaw)
	var mat: Material = g._decor.decor_material()
	var arm := MeshInstance3D.new()
	arm.mesh = g.streets.mesh("street_cam_arm_0")
	arm.material_override = mat
	node.add_child(arm)
	var head := Node3D.new()
	head.position = Vector3(0.62, 0.02, 0)
	node.add_child(head)
	var body := MeshInstance3D.new()
	body.mesh = g.streets.mesh("street_cam_head_0")
	body.material_override = mat
	head.add_child(body)
	var lamp := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 8
	ball.rings = 4
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(2.4, 0.25, 0.18)
	ball.material = red
	lamp.mesh = ball
	lamp.position = Vector3(0.36, 0.1, 0.1)
	head.add_child(lamp)
	var cone := MeshInstance3D.new()
	cone.mesh = ImmediateMesh.new()
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var veil := StandardMaterial3D.new()
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.vertex_color_use_as_albedo = true
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone.material_override = veil
	node.add_child(cone)
	cone.top_level = true
	c.node = node
	c.head = head
	c.lamp = lamp
	c.cone = cone


## Le champ au sol : un éventail qui épouse la rue et s'arrête aux murs ; le bord net, l'intérieur léger.
func _field(c: Dictionary) -> void:
	var cone: MeshInstance3D = c.cone
	var im: ImmediateMesh = cone.mesh
	cone.visible = _heat > 0.02 and working(c)
	if not cone.visible:
		return
	cone.global_transform = Transform3D()
	im.clear_surfaces()
	var hot := clampf(float(c.see) / 0.8, 0.0, 1.0)
	var tint := Color("#f0c34e").lerp(Color("#e8493a"), hot)
	var from: Vector2 = c.at
	const RAYS := 18
	const RINGS := 6
	var far: Array[float] = []
	for i in RAYS + 1:
		far.append(_seen_to(c, float(c.dir) + lerpf(-1.0, 1.0, float(i) / RAYS) * float(R.CAMS.half)))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: int, k: float) -> Vector3:
		var q := from + Vector2.from_angle(float(c.dir) + lerpf(-1.0, 1.0, float(i) / RAYS) * float(R.CAMS.half)) * (0.9 + (far[i] - 0.9) * k)
		return Vector3(q.x, g._ground_at(q) + 0.07, q.y)
	for i in RAYS:
		for r in RINGS:
			var k0 := float(r) / RINGS
			var k1 := float(r + 1) / RINGS
			var a0 := _heat * lerpf(0.3, 0.12, k0)
			var a1 := _heat * lerpf(0.3, 0.12, k1)
			for v: Array in [[i, k0, a0], [i, k1, a1], [i + 1, k1, a1], [i, k0, a0], [i + 1, k1, a1], [i + 1, k0, a0]]:
				im.surface_set_color(Color(tint, v[2]))
				im.surface_add_vertex(at.call(v[0], v[1]))
	# Le bord : un liseré clair.
	for i in RAYS:
		for v: Array in [[i, 0.985], [i, 1.0], [i + 1, 1.0], [i, 0.985], [i + 1, 1.0], [i + 1, 0.985]]:
			im.surface_set_color(Color(tint, 0.75 * _heat))
			im.surface_add_vertex(at.call(v[0], v[1]) + Vector3(0, 0.01, 0))
	im.surface_end()


## Jusqu'où elle voit dans cette direction : la ville ne bouge pas, c'est mesuré une fois sur tout son balayage.
func _seen_to(c: Dictionary, ang: float) -> float:
	const N := 56
	var wide: float = float(R.CAMS.sweep) + float(R.CAMS.half) + 0.05
	if not c.has("depth"):
		var depth := PackedFloat32Array()
		for i in N + 1:
			depth.append(_reach(c.at, Vector2.from_angle(float(c.yaw) + lerpf(-wide, wide, float(i) / N)), float(R.CAMS.range)))
		c.depth = depth
	var k := clampf((angle_difference(float(c.yaw), ang) + wide) / (2.0 * wide), 0.0, 1.0) * N
	var i := mini(int(k), N - 1)
	return minf(c.depth[i], c.depth[i + 1]) if absf(c.depth[i] - c.depth[i + 1]) > 1.5 else lerpf(c.depth[i], c.depth[i + 1], k - i)


func _reach(from: Vector2, way: Vector2, far: float) -> float:
	if g.world.clear_sight(from, from + way * far):
		return far
	var lo := 0.0
	var hi := far
	for k in 6:
		var mid := (lo + hi) / 2.0
		if g.world.clear_sight(from, from + way * mid):
			lo = mid
		else:
			hi = mid
	return maxf(1.0, lo)
