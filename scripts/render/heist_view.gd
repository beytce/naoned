class_name HeistView
extends Node3D
## Affichage des casses (Heists) : vitrines (intactes ou brisées), portes (entrée vitrée, porte du
## personnel, porte ronde du coffre) ouvertes ou fermées, caméras et leur champ de vision rouge sur
## le sol (éteint quand le courant est coupé), boîtier électrique, butin du coffre, perceuse, lampe
## du vigile de nuit, gyrophare quand l'alarme sonne. Redessiné quand Heists.version change.

const CURB := WorldBuilder.CURB
const NEAR := 90.0
## Dessus du socle des boutiques (WorldBuilder._interior : dalle de 0,3 m).
const FLOOR := 0.3

var heists: Heists
var material: Material
var _meshes := {}
var _groups := {}
var _built_version := -1
var _cone_mat: StandardMaterial3D
var _cone_hot: StandardMaterial3D
var _glass: StandardMaterial3D
var _alarm_t := 0.0


func _init(h: Heists, mat: Material) -> void:
	heists = h
	material = mat
	name = "Casses"
	_cone_mat = _flat_mat(Color(1.0, 0.25, 0.16, 0.13))
	_cone_hot = _flat_mat(Color(1.0, 0.1, 0.05, 0.3))
	for m: StandardMaterial3D in [_cone_mat, _cone_hot]:
		m.vertex_color_use_as_albedo = true
	_glass = MeshKit.mat(Color.WHITE).duplicate()
	_glass.albedo_color = Color(0.86, 0.95, 0.94, 0.16)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.1


static func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


func _mesh(model: String, paint := {}) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func _put(parent: Node3D, model: String, xf: Transform3D, paint := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(model, paint)
	mi.material_override = material
	mi.transform = xf
	parent.add_child(mi)
	return mi


## Angle (autour de la verticale) qui tourne le devant d'un modèle (+z) vers la direction dir (carte).
static func _face(dir: Vector2) -> float:
	return PI / 2.0 - dir.angle()


## Angle qui tourne l'axe +x d'un modèle (battant de porte) vers dir.
static func _along(dir: Vector2) -> float:
	return -dir.angle()


func update(focus: Vector2, delta: float) -> void:
	_alarm_t += delta
	var changed := heists.version != _built_version
	_built_version = heists.version
	for id: String in heists.order:
		var site: Dictionary = heists.sites[id]
		var near: bool = focus.distance_to(site.center) < NEAR
		if not near:
			if _groups.has(id):
				(_groups[id] as Node3D).queue_free()
				_groups.erase(id)
			continue
		if changed or not _groups.has(id):
			if _groups.has(id):
				(_groups[id] as Node3D).queue_free()
			_groups[id] = _build(site)
			add_child(_groups[id])
		_lamps(site)
		var beacon: OmniLight3D = (_groups[id] as Node3D).get_node_or_null("Alarme")
		if beacon:
			beacon.visible = site.alarm
			beacon.light_energy = 2.5 * (0.5 + 0.5 * sin(_alarm_t * 9.0))


func _build(site: Dictionary) -> Node3D:
	var g := Node3D.new()
	# La boutique est posée sur le relief au niveau de sa porte (comme WorldBuilder).
	g.position.y = heists.world.base_at(site.it.door_outside)
	var def: Dictionary = site.it.def
	var inner: Rect2 = site.it.inner
	var middle := inner.get_center()
	# Vitrines
	for sc: Dictionary in site.showcases:
		var r: Rect2 = sc.rect
		var along_x := r.size.x >= r.size.y
		var long := r.size.x if along_x else r.size.y
		var depth := r.size.y if along_x else r.size.x
		var c := r.get_center()
		var ry: float
		if along_x:
			ry = 0.0 if middle.y > c.y else PI
		else:
			ry = PI / 2 if middle.x > c.x else -PI / 2
		_put(g, "rm_showcase_1" if sc.broken else "rm_showcase_0",
			Transform3D(Basis(Vector3.UP, ry).scaled_local(Vector3(long, 1, depth)), Vector3(c.x, FLOOR, c.y)), {"paint": Color(String(Rooms.D.of(def).paint))})
		if not sc.broken:
			_box(g, Vector3(c.x, FLOOR + 1.06, c.y), Vector3(r.size.x - 0.02, 0.39, r.size.y - 0.02), _glass)
			(g.get_child(-1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Portes
	var vault := heists.door_rect(site, "vault_door")
	for kind in ["gate", "staff_door", "vault_door"]:
		if not heists.has_door(site, kind):
			continue
		var r := heists.door_rect(site, kind)
		var open := heists.door_open(site, kind)
		var horiz := r.size.x >= r.size.y
		var c := r.get_center()
		var axis := Vector2(1, 0) if horiz else Vector2(0, 1)
		var long := r.size.x if horiz else r.size.y
		# Côté vers lequel la porte s'ouvre.
		var toward: Vector2 = middle
		if kind == "staff_door" and vault.size != Vector2.ZERO:
			toward = vault.get_center()
		var swing := (toward - c).normalized()
		match kind:
			"gate":
				for s in [-1.0, 1.0]:
					var hinge: Vector2 = c + axis * s * long / 2.0
					var leaf: Vector2 = -axis * s
					_leaf(g, "gate_0", hinge, leaf, swing, open, Vector3(long / 2.0, 1, 1), 80.0)
			"staff_door":
				_leaf(g, "staff_door_0", c - axis * long / 2.0, axis, swing, open, Vector3(long, 1, 1), 95.0)
			"vault_door":
				var k := long / 2.8
				_leaf(g, "vault_door_0", c - axis * long / 2.0, axis, swing, open, Vector3(k, k, k), 105.0)
	if vault.size != Vector2.ZERO:
		_vault_room(g, vault, inner, middle)
	# Caméras et leur champ de vision
	var powered: bool = site.power_off <= 0.0
	for cam: Dictionary in site.cameras:
		var p: Vector2 = cam.pos
		var dir := Vector2.from_angle(float(cam.dir))
		_put(g, "camera_0", Transform3D(Basis(Vector3.UP, _face(dir)), Vector3(p.x, 2.7, p.y)))
		if powered:
			g.add_child(_cone(p, float(cam.dir), inner, cam.sees))
	# Boîtier électrique sur la façade, côté rue.
	var out := _outward(def)
	var fp: Vector2 = site.fuse - out * 0.45
	_put(g, "fuse_box_0", Transform3D(Basis(Vector3.UP, _face(out)), Vector3(fp.x, CURB, fp.y)))
	# Butin du coffre
	for l: Dictionary in site.loot:
		if not l.taken:
			_put(g, "gold_0" if l.kind == "gold" else "cash_0", Transform3D(Basis(), Vector3(l.pos.x, FLOOR, l.pos.y)))
	# Perceuse au travail
	if not site.drill.is_empty() and vault.size != Vector2.ZERO:
		var vc := vault.get_center()
		var toward_office := (middle - vc).normalized()
		var dp := vc + toward_office * 0.75
		_put(g, "drill_0", Transform3D(Basis(Vector3.UP, _face(-toward_office)), Vector3(dp.x, FLOOR, dp.y)))
	# Gyrophare de l'alarme, au-dessus de l'entrée.
	var beacon := OmniLight3D.new()
	beacon.name = "Alarme"
	beacon.light_color = Color(1.0, 0.2, 0.15)
	beacon.omni_range = 9.0
	beacon.visible = false
	var gate := heists.door_rect(site, "gate")
	var bp := gate.get_center() if gate.size != Vector2.ZERO else middle
	beacon.position = Vector3(bp.x, 3.2, bp.y)
	g.add_child(beacon)
	return g


## Salle des coffres : sol d'acier, encadrement blindé autour de la porte ronde, panneau, lumière.
func _vault_room(g: Node3D, vault: Rect2, inner: Rect2, middle: Vector2) -> void:
	var vc := vault.get_center()
	var horiz := vault.size.x >= vault.size.y
	var room: Rect2
	if horiz:
		room = Rect2(inner.position.x, inner.position.y, inner.size.x, vault.position.y - inner.position.y) if vc.y < middle.y \
			else Rect2(inner.position.x, vault.end.y, inner.size.x, inner.end.y - vault.end.y)
	else:
		room = Rect2(inner.position.x, inner.position.y, vault.position.x - inner.position.x, inner.size.y) if vc.x < middle.x \
			else Rect2(vault.end.x, inner.position.y, inner.end.x - vault.end.x, inner.size.y)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#8d969e")
	steel.metallic = 0.6
	steel.roughness = 0.35
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#4b535b")
	dark.metallic = 0.7
	dark.roughness = 0.3
	_box(g, Vector3(room.get_center().x, FLOOR + 0.015, room.get_center().y), Vector3(room.size.x, 0.03, room.size.y), steel)
	# Encadrement : deux montants et un linteau d'acier sombre, plus épais que la cloison.
	var axis := Vector2(1, 0) if horiz else Vector2(0, 1)
	var long := vault.size.x if horiz else vault.size.y
	var thick := (vault.size.y if horiz else vault.size.x) + 0.25
	var top := 2.6 * long / 2.8
	for sgn in [-1.0, 1.0]:
		var c: Vector2 = vc + axis * sgn * (long / 2.0 + 0.12)
		var sz := Vector3(0.3, top, thick) if horiz else Vector3(thick, top, 0.3)
		_box(g, Vector3(c.x, FLOOR + top / 2.0, c.y), sz, dark)
	var lsz := Vector3(long + 0.54, 0.3, thick) if horiz else Vector3(thick, 0.3, long + 0.54)
	_box(g, Vector3(vc.x, FLOOR + top + 0.15, vc.y), lsz, dark)
	# Panneau lisible de tous les côtés.
	var label := Label3D.new()
	label.text = "SALLE DES COFFRES"
	label.font_size = 64
	label.pixel_size = 0.0045
	label.outline_size = 10
	label.modulate = Color("#ffe9a8")
	label.outline_modulate = Color("#2b2f36")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	var toward_hall := (middle - vc).normalized()
	var lp := vc + toward_hall * 0.6
	label.position = Vector3(lp.x, FLOOR + top + 0.75, lp.y)
	g.add_child(label)
	# Lumière froide dans la salle.
	var light := OmniLight3D.new()
	light.light_color = Color(0.85, 0.92, 1.0)
	light.light_energy = 1.2
	light.omni_range = maxf(room.size.x, room.size.y) * 0.7
	light.position = Vector3(room.get_center().x, FLOOR + 2.2, room.get_center().y)
	g.add_child(light)


func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


## Battant posé de hinge vers leaf (fermé) ; ouvert, il pivote de angle degrés du côté de swing.
func _leaf(parent: Node3D, model: String, hinge: Vector2, leaf: Vector2, swing: Vector2, open: bool, scale: Vector3, angle: float) -> void:
	var dir := leaf
	if open:
		var a := deg_to_rad(angle)
		var d1 := leaf.rotated(a)
		var d2 := leaf.rotated(-a)
		dir = d1 if d1.dot(swing) > d2.dot(swing) else d2
	_put(parent, model, Transform3D(Basis(Vector3.UP, _along(dir)).scaled_local(scale), Vector3(hinge.x, FLOOR, hinge.y)))


static func _outward(def: Dictionary) -> Vector2:
	return {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(def.door.side)]


## Champ de vision d'une caméra : un éventail rouge sur le sol, coupé aux murs de la boutique ; à peine teinté,
## cerné d'un trait net (on lit où passer sans que la salle vire au rouge).
func _cone(p: Vector2, dir: float, inner: Rect2, hot: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 12
	var pts: Array[Vector2] = []
	for i in steps + 1:
		var a := dir - Heists.RULES.CAMERA_HALF_ANGLE + 2.0 * Heists.RULES.CAMERA_HALF_ANGLE * i / steps
		var d := Vector2.from_angle(a)
		var t := Heists.RULES.CAMERA_RANGE
		# Sortie du rectangle de la pièce.
		for k in 2:
			if absf(d[k]) > 1e-4:
				var lim: float = (inner.end[k] if d[k] > 0 else inner.position[k])
				var tt: float = (lim - p[k]) / d[k]
				if tt > 0.0:
					t = minf(t, tt)
		pts.append(p + d * t)
	var y := FLOOR + 0.03
	st.set_normal(Vector3.UP)
	var put := func(q: Vector2, a: float, up := 0.0) -> void:
		st.set_color(Color(1, 1, 1, a))
		st.add_vertex(Vector3(q.x, y + up, q.y))
	for i in steps:
		put.call(p, 1.0)
		put.call(pts[i], 0.35)
		put.call(pts[i + 1], 0.35)
	var line: Array[Vector2] = [p]
	line.append_array(pts)
	line.append(p)
	for i in line.size() - 1:
		var side := (line[i + 1] - line[i]).normalized().orthogonal() * 0.025
		for q: Vector2 in [line[i] - side, line[i + 1] - side, line[i + 1] + side, line[i] - side, line[i + 1] + side, line[i] + side]:
			put.call(q, 3.4, 0.004)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	# Boîte englobante épaissie : une surface parfaitement plate peut être écartée à l'affichage.
	var box := mi.mesh.get_aabb()
	mi.custom_aabb = AABB(box.position - Vector3(0, 0.5, 0), box.size + Vector3(0, 1.0, 0))
	mi.material_override = _cone_hot if hot else _cone_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Lampe torche du vigile de nuit, qui suit son regard.
func _lamps(site: Dictionary) -> void:
	for n: Npc in site.guards:
		if not is_instance_valid(n) or not n.has_meta("night"):
			continue
		var lamp: SpotLight3D = n.get_node_or_null("Lampe")
		if lamp == null:
			lamp = SpotLight3D.new()
			lamp.name = "Lampe"
			lamp.light_color = Color(1.0, 0.95, 0.8)
			lamp.light_energy = 3.0
			lamp.spot_range = Heists.RULES.GUARD_SIGHT + 2.0
			lamp.spot_angle = rad_to_deg(Heists.RULES.GUARD_HALF_ANGLE)
			n.add_child(lamp)
		# (À hauteur de main, sur le relief.)
		lamp.position = Vector3(0, n.model.position.y + 1.3, 0)
		lamp.visible = n.alive and n.state != Npc.State.KNOCKED
		lamp.basis = Basis(Vector3.UP, -n.facing) * Basis.looking_at(Vector3(1, -0.3, 0))
