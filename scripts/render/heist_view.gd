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
## La perceuse sur son trépied : à cette distance de la porte du coffre ; la place de ses pieds (m).
const DRILL_AT := 0.62
const DRILL_ROOM := 0.68

var heists: Heists
var material: Material
var _meshes := {}
var _groups := {}
var _built_version := -1
var _glow_mat: StandardMaterial3D
var _laser_mat: StandardMaterial3D
var _glass: StandardMaterial3D
var _alarm_t := 0.0
## Battants : « lieu|porte|côté » → {node, shut, open, scale, pos, wheel} ; et leur mouvement → {open, t, times, hard}.
var _leaves := {}
var _swings := {}
## La porte vient d'être forcée (elle part d'un coup) ; f(sorte, position, forcée) : le jeu y met le bruit et la poussière.
var loud := false
var on_swing := Callable()
const GESTURES := preload("res://data/gestures.gd")


const KINDS := ["gate", "exit", "staff_door", "guard_door", "tech_door", "sas_door", "vault_door"]


func _init(h: Heists, mat: Material) -> void:
	heists = h
	material = mat
	name = "Casses"
	_glow_mat = _flat_mat(Color.WHITE)
	_laser_mat = _flat_mat(Color.WHITE)
	_laser_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for m: StandardMaterial3D in [_glow_mat, _laser_mat]:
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


const SHUTTER_TOP := 2.2
## f(intérieur) : ce qui se voit de la boutique (0 … 1) ; grille, boîtier et portes s'effacent avec elle.
var shop_seen := Callable()


func update(focus: Vector2, delta: float) -> void:
	_alarm_t += delta
	var changed := heists.version != _built_version
	if _cracked > 0.0:
		_cracked -= delta
		changed = changed or _cracked <= 0.0
	_fall(delta)
	_built_version = heists.version
	for id: String in heists.order:
		var site: Dictionary = heists.sites[id]
		var near: bool = heists.world.halls.street(focus).distance_to(site.street) < NEAR
		if not near:
			if _groups.has(id):
				(_groups[id] as Node3D).queue_free()
				_groups.erase(id)
				for k: String in _leaves.keys():
					if k.begins_with(id + "|"):
						_leaves.erase(k)
						_swings.erase(k)
			continue
		if changed or not _groups.has(id):
			if _groups.has(id):
				(_groups[id] as Node3D).queue_free()
			_groups[id] = _build(site)
			add_child(_groups[id])
		if shop_seen.is_valid():
			Veil.fade(_groups[id], shop_seen.call(heists.world.halls.behind(id).get("shell", site.it)))
		_lamps(site)
		_doors(site)
		_live(site, _groups[id], focus.distance_to(site.center) < 26.0 or Infiltration.grand(site) and heists.world.halls.together(focus, site.center))
		for i in site.cameras.size():
			var head: Node3D = (_groups[id] as Node3D).get_node_or_null("Camera%d" % i)
			if head:
				head.rotation.y = _face(Vector2.from_angle(float(site.cameras[i].dir)))
		var beacon: OmniLight3D = (_groups[id] as Node3D).get_node_or_null("Alarme")
		if beacon:
			beacon.visible = site.alarm
			beacon.light_energy = 2.5 * (0.5 + 0.5 * sin(_alarm_t * 9.0))
	_swing(delta, focus)


func _build(site: Dictionary) -> Node3D:
	var g := Node3D.new()
	# La boutique est posée sur le relief au niveau de sa porte (comme WorldBuilder).
	var base := heists.world.base_at(site.it.door_outside)
	g.position.y = base
	# La façade d'une grande salle est ailleurs, à la hauteur de sa rue.
	var up := heists.world.base_at(site.street) - base if def_hall(site) else 0.0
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
		# La vitre se fend d'abord, puis tombe : deux images de plus avec la vitre entière et ses fentes.
		var whole_key := "%s|%d" % [site.id, site.showcases.find(sc)]
		if not sc.broken:
			_whole[whole_key] = true
		elif _whole.has(whole_key):
			_whole.erase(whole_key)
			_cracks(g, Transform3D(Basis(Vector3.UP, ry), Vector3(c.x, FLOOR, c.y)), long, depth)
			_cracked = GESTURES.CRACK
		var broken: bool = sc.broken and not g.has_node("Fentes_%d_%d" % [roundi(c.x * 10.0), roundi(c.y * 10.0)])
		_put(g, "rm_showcase_1" if broken else "rm_showcase_0",
			Transform3D(Basis(Vector3.UP, ry).scaled_local(Vector3(long, 1, depth)), Vector3(c.x, FLOOR, c.y)), {"paint": Color(String(Rooms.D.of(def).paint))})
		if not sc.broken:
			_box(g, Vector3(c.x, FLOOR + 1.06, c.y), Vector3(r.size.x - 0.02, 0.39, r.size.y - 0.02), _glass)
			(g.get_child(-1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Portes
	var vault := heists.door_rect(site, "vault_door")
	for kind in KINDS:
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
		if kind == "gate" and def_hall(site):
			toward = c + Vector2(0, -4)
		elif kind == "staff_door" and vault.size != Vector2.ZERO:
			toward = vault.get_center()
		var swing := (toward - c).normalized()
		match kind:
			"gate":
				for s in [-1.0, 1.0]:
					var hinge: Vector2 = c + axis * s * long / 2.0
					var leaf: Vector2 = -axis * s
					_leaf(g, "%s|gate|%d" % [site.id, int(s)], "gate_0", hinge, leaf, swing, open, Vector3(long / 2.0, 1, 1), 80.0, up)
			"exit":
				for s in [-1.0, 1.0]:
					_leaf(g, "%s|exit|%d" % [site.id, int(s)], "gate_0", c + axis * s * long / 2.0, -axis * s, swing, open, Vector3(long / 2.0, 1, 1), 80.0)
			"staff_door", "guard_door", "tech_door":
				var grand := def_hall(site)
				_leaf(g, "%s|%s|0" % [site.id, kind], "hl_door_0" if grand else "staff_door_0", c - axis * long / 2.0, axis, swing, open, Vector3(long, 1, 1), 95.0, 0.0,
					{"paint": Color({"staff_door": "#3f6b55", "guard_door": "#33424c", "tech_door": "#a8842f"}[kind])} if grand else {})
				if grand:
					_reader(g, c, axis, long, swing)
			"sas_door":
				_leaf(g, "%s|sas_door|0" % site.id, "hl_grille_0", c - axis * long / 2.0, axis, swing, open, Vector3(long, 1, 1), 95.0)
				_reader(g, c, axis, long, swing)
			"vault_door":
				var k := long / 2.8
				_leaf(g, "%s|vault_door|0" % site.id, "vault_door_0", c - axis * long / 2.0, axis, swing, open, Vector3(k, k, k), 105.0)
	if vault.size != Vector2.ZERO:
		_vault_room(g, vault, inner, middle, site)
	# Caméras et leur champ de vision
	for i in site.cameras.size():
		var p: Vector2 = site.cameras[i].pos
		_put(g, "camera_0", Transform3D(Basis(Vector3.UP, _face(Vector2.from_angle(float(site.cameras[i].dir)))), Vector3(p.x, 2.7, p.y))).name = "Camera%d" % i
	# Émetteurs des faisceaux : une petite borne à chaque bout.
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#2b2f36")
	for l: Dictionary in site.lasers:
		for q: Vector2 in [l.a, l.b]:
			var h := 0.4 if l.get("low", false) else 1.2
			_box(g, Vector3(q.x, FLOOR + h / 2.0, q.y), Vector3(0.12, h, 0.12), dark)
	# Le groupe de secours, dans le bureau.
	if site.cfg.has("backup"):
		var bp2: Vector2 = Heists.spot(site.origin, site.mirror, site.cfg.backup)
		if not def_hall(site): _put(g, "fuse_box_0", Transform3D(Basis(Vector3.UP, _face(Vector2(-1, 0))), Vector3(bp2.x + 0.55, FLOOR, bp2.y)))
	if site.shutter:
		_iron_curtain(g, heists.door_rect(site, "exit" if def_hall(site) else "gate"), String(site.id))
	else:
		_falls.erase(String(site.id))
	# Boîtier électrique sur la façade, côté rue.
	var out := _outward(def)
	var fp: Vector2 = site.fuse - out * 0.45
	_put(g, "fuse_box_0", Transform3D(Basis(Vector3.UP, _face(out)), Vector3(fp.x, CURB + up, fp.y)))
	if def_hall(site):
		_sewer(g, site, up)
	# Butin du coffre
	for l: Dictionary in site.loot:
		if l.kind == "crown":
			_crown(g, l.pos, not l.taken)
		elif not l.taken:
			_put(g, "gold_0" if l.kind == "gold" else "cash_0", Transform3D(Basis(), Vector3(l.pos.x, FLOOR, l.pos.y)))
	# Perceuse au travail
	if site.get("charge", -1.0) >= 0.0:
		var vf := Vector2(0, 1)
		_put(g, "hl_charge_0", Transform3D(Basis(Vector3.UP, _face(vf)), Vector3(vault.get_center().x + 0.55, FLOOR + 1.15, vault.end.y + 0.08)))
	if not site.drill.is_empty() and vault.size != Vector2.ZERO:
		var d := drill_spot(site)
		_put(g, "drill_0", Transform3D(Basis(Vector3.UP, _face(-(d[1] as Vector2))), Vector3(d[0].x, FLOOR, d[0].y)))
	# Gyrophare de l'alarme, au-dessus de l'entrée.
	var beacon := OmniLight3D.new()
	beacon.name = "Alarme"
	beacon.light_color = Color(1.0, 0.2, 0.15)
	beacon.omni_range = 9.0
	beacon.visible = false
	var gate := heists.door_rect(site, "gate")
	if def_hall(site):
		gate = heists.door_rect(site, "exit")
	var bp := gate.get_center() if gate.size != Vector2.ZERO else middle
	beacon.position = Vector3(bp.x, 3.2, bp.y)
	g.add_child(beacon)
	return g


## Salle des coffres : sol d'acier, encadrement blindé autour de la porte ronde, panneau, lumière.
func _vault_room(g: Node3D, vault: Rect2, inner: Rect2, middle: Vector2, site: Dictionary) -> void:
	var vc := vault.get_center()
	var horiz := vault.size.x >= vault.size.y
	var room: Rect2
	if horiz:
		room = Rect2(inner.position.x, inner.position.y, inner.size.x, vault.position.y - inner.position.y) if vc.y < middle.y \
			else Rect2(inner.position.x, vault.end.y, inner.size.x, inner.end.y - vault.end.y)
	else:
		room = Rect2(inner.position.x, inner.position.y, vault.position.x - inner.position.x, inner.size.y) if vc.x < middle.x \
			else Rect2(vault.end.x, inner.position.y, inner.end.x - vault.end.x, inner.size.y)
	if site.h.has("vault_room"):
		var v: Array = site.h.vault_room
		room = Rect2(site.origin + Vector2(v[0], v[1]), Vector2(float(v[2]) - float(v[0]), float(v[3]) - float(v[1])))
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


## Le diadème de la Perle-de-Sucre sur son socle de velours, sous une petite lampe.
func _crown(g: Node3D, p: Vector2, there: bool) -> void:
	var velvet := StandardMaterial3D.new()
	velvet.albedo_color = Color("#7a2f3d")
	_box(g, Vector3(p.x, FLOOR + 0.5, p.y), Vector3(0.5, 1.0, 0.5), velvet)
	if not there:
		return
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#f0c14b")
	gold.metallic = 0.7
	gold.roughness = 0.25
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.15
	torus.outer_radius = 0.2
	ring.mesh = torus
	ring.material_override = gold
	ring.position = Vector3(p.x, FLOOR + 1.06, p.y)
	g.add_child(ring)
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color("#e0508a")
	gem.roughness = 0.1
	for k in 7:
		var a := PI * (0.1 + 0.8 * k / 6.0)
		var h := 0.12 + 0.13 * sin(PI * k / 6.0)
		_box(g, Vector3(p.x + cos(a) * 0.175, FLOOR + 1.06 + h / 2.0, p.y + sin(a) * 0.175), Vector3(0.045, h, 0.045), gold)
		_box(g, Vector3(p.x + cos(a) * 0.175, FLOOR + 1.08 + h, p.y + sin(a) * 0.175), Vector3(0.065, 0.065, 0.065), gem)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.6)
	light.light_energy = 1.4
	light.omni_range = 2.6
	light.position = Vector3(p.x, FLOOR + 2.0, p.y + 0.3)
	g.add_child(light)


## Vitrines encore entières à la dernière construction ; et le temps qu'il reste avant que les morceaux tombent.
var _whole := {}
var _cracked := 0.0


## Des fentes claires en étoile sur le dessus et le devant de la vitrine.
func _cracks(g: Node3D, at: Transform3D, long: float, depth: float) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 1.0, 1.0, 0.95)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var star := Node3D.new()
	star.name = "Fentes_%d_%d" % [roundi(at.origin.x * 10.0), roundi(at.origin.z * 10.0)]
	star.transform = at
	g.add_child(star)
	for k in 9:
		var a := k * TAU / 9.0 + 0.3 * sin(k * 2.7)
		var l := (0.22 + 0.2 * absf(sin(k * 1.9))) * minf(1.0, long)
		for face in 2:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(l, 0.006, 0.012) if face == 0 else Vector3(l, 0.012, 0.006)
			mi.mesh = bm
			mi.material_override = white
			mi.position = Vector3(cos(a) * l * 0.5, 1.12, sin(a) * l * 0.5 * depth) if face == 0 else Vector3(cos(a) * l * 0.5, 0.95 + sin(a) * l * 0.3, depth * 0.5 + 0.01)
			mi.rotation = Vector3(0, -a, 0) if face == 0 else Vector3(0, 0, a)
			star.add_child(mi)


## Rideaux en train de tomber : agence → {node, t}. Il se déroule du linteau, frappe le sol, rebondit à peine.
var _falls := {}


func _fall(delta: float) -> void:
	for id: String in _falls:
		var f: Dictionary = _falls[id]
		if f.t > 3.0 or not is_instance_valid(f.node):
			continue
		f.t += delta
		var d: Array = GESTURES.SHUTTER
		var u := clampf((float(f.t) - float(d[0])) / float(d[1]), 0.0, 1.0)
		var after := clampf((float(f.t) - float(d[0]) - float(d[1])) / float(d[2]), 0.0, 1.0)
		var hop := absf(sin(after * PI * 2.0)) * (1.0 - after) * GESTURES.SHUTTER_BOUNCE
		(f.node as Node3D).scale.y = maxf(0.03, u * u * (1.0 - hop))
		if not f.told and u >= 1.0:
			f.told = true
			if on_swing.is_valid():
				on_swing.call("shutter", f.at, true)


## Le rideau de fer baissé dans l'entrée : des lames de tôle, pendues au linteau.
func _iron_curtain(group: Node3D, r: Rect2, id: String) -> void:
	var g := Node3D.new()
	g.position.y = FLOOR + SHUTTER_TOP
	group.add_child(g)
	# Déjà baissé quand on arrive : on ne le voit pas tomber.
	if not _falls.has(id):
		var seen: bool = _groups.has(id)
		_falls[id] = {"t": 0.0 if seen else 9.0, "told": not seen, "at": r.get_center()}
	_falls[id]["node"] = g
	g.scale.y = 1.0 if float(_falls[id].t) > 1.0 else 0.03
	var tin := StandardMaterial3D.new()
	tin.albedo_color = Color("#9aa3aa")
	tin.metallic = 0.5
	tin.roughness = 0.4
	var edge := tin.duplicate() as StandardMaterial3D
	edge.albedo_color = Color("#727b83")
	for k in 9:
		_box(g, Vector3(r.get_center().x, 0.12 + k * 0.24 - SHUTTER_TOP, r.get_center().y), Vector3(r.size.x + 0.1, 0.2, 0.12), tin)
		_box(g, Vector3(r.get_center().x, 0.24 + k * 0.24 - SHUTTER_TOP, r.get_center().y), Vector3(r.size.x + 0.1, 0.04, 0.16), edge)


func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


## Battant posé de hinge vers leaf (fermé) ; ouvert, il pivote de angle degrés du côté de swing. key le suit d'une
## construction à l'autre : la salle est refaite d'un bloc, mais la porte continue son mouvement.
func _leaf(parent: Node3D, key: String, model: String, hinge: Vector2, leaf: Vector2, swing: Vector2, open: bool, scale: Vector3, angle: float, up := 0.0, paint := {}) -> void:
	var a := deg_to_rad(angle)
	var d1 := leaf.rotated(a)
	var d2 := leaf.rotated(-a)
	var wide := d1 if d1.dot(swing) > d2.dot(swing) else d2
	var node := _put(parent, model, Transform3D(), paint)
	var l := {"node": node, "shut": _along(leaf), "open": _along(wide), "scale": scale, "pos": Vector3(hinge.x, FLOOR + up, hinge.y), "wheel": null, "at": hinge + leaf * scale.x * 0.5}
	if model == "vault_door_0":
		l.wheel = _put(node, "vault_handwheel_0", Transform3D(Basis(), Vector3(1.4, 1.25, 0.2)))
	_leaves[key] = l
	if not _swings.has(key):
		_swings[key] = {"open": open, "t": 99.0, "times": GESTURES.DOOR, "hard": false, "told": true, "from": 1.0 if open else 0.0, "k": 1.0 if open else 0.0}
	else:
		_turn_to(key, open)
	_pose_leaf(key)


## Une porte s'ouvre ou se referme : son battant part de là où il est.
func _turn_to(key: String, open: bool) -> void:
	if _swings[key].open != open:
		var vault := key.contains("|vault_door|")
		var hard := loud and open and not vault
		_swings[key] = {"open": open, "t": 0.0, "times": GESTURES.VAULT if vault else (GESTURES.DOOR_FORCED if hard else GESTURES.DOOR), "hard": hard, "told": false, "from": _swings[key].k, "k": _swings[key].k}


## Les portes à badge s'ouvrent et se referment sans qu'on refasse toute la salle.
func _doors(site: Dictionary) -> void:
	if not def_hall(site):
		return
	for kind in KINDS:
		if kind == "vault_door" or not heists.has_door(site, kind):
			continue
		var open := heists.door_open(site, kind)
		for s in ["-1", "0", "1"]:
			var key := "%s|%s|%s" % [site.id, kind, s]
			if _leaves.has(key):
				_turn_to(key, open)


static func def_hall(site: Dictionary) -> bool:
	return site.it.def.has("hall")


## Le lecteur de badge à côté d'une porte, des deux côtés de la cloison.
func _reader(g: Node3D, c: Vector2, axis: Vector2, long: float, swing: Vector2) -> void:
	var out := Vector2(-axis.y, axis.x)
	for s: float in [-1.0, 1.0]:
		var p := c + axis * (long / 2.0 + 0.2) + out * s * 0.19
		_put(g, "hl_badge_0", Transform3D(Basis(Vector3.UP, _face(out * s)), Vector3(p.x, FLOOR + 0.98, p.y)))


## La plaque d'égout sur le trottoir : à sa place, ou tirée de côté sur le trou et son échelle.
func _sewer(g: Node3D, site: Dictionary, up: float) -> void:
	var p: Vector2 = site.hatch_out
	var y: float = CURB + up + heists.world.base_at(p) - heists.world.base_at(site.street)
	if site.hatch:
		_put(g, "hl_hatch_0", Transform3D(Basis(Vector3.UP, 0.0), Vector3(p.x, y, p.y)))
		_put(g, "hl_hatch_lid_0", Transform3D(Basis(Vector3.UP, 0.7), Vector3(p.x + 1.05, y + 0.02, p.y + 0.15)))
	else:
		_put(g, "hl_hatch_lid_0", Transform3D(Basis(), Vector3(p.x, y - 0.02, p.y)))


func _swing(delta: float, focus: Vector2) -> void:
	for key: String in _swings:
		var s: Dictionary = _swings[key]
		if s.t > 6.0 or not _leaves.has(key):
			continue
		var l: Dictionary = _leaves[key]
		# Le joueur est déjà sur le seuil : la porte se dépêche de lui laisser la place.
		s.t += delta * (2.2 if s.t > float(s.times[0]) and focus.distance_to(l.at) < 1.0 else 1.0)
		if not s.told and s.t >= float(s.times[0]):
			s.told = true
			if on_swing.is_valid() and not key.ends_with("|1"):
				on_swing.call(key.split("|")[1], l.at, s.hard)
		_pose_leaf(key)


func _pose_leaf(key: String) -> void:
	var l: Dictionary = _leaves[key]
	var s: Dictionary = _swings[key]
	var u := clampf((float(s.t) - float(s.times[0])) / float(s.times[1]), 0.0, 1.0)
	# Forcée : elle cède d'un coup. Sinon elle part doucement et se pose.
	var e := 1.0 - pow(1.0 - u, 2.5) if s.hard else smoothstep(0.0, 1.0, u)
	var after := (float(s.t) - float(s.times[0]) - float(s.times[1])) / float(s.times[2])
	if after > 0.0 and after < 1.0:
		e -= absf(sin(after * PI * (3.0 if s.hard else 1.5))) * (0.2 if s.hard else 0.045) * (1.0 - after) * (1.0 - after)
	var k := lerpf(float(s.from), 1.0 if s.open else 0.0, e)
	s.k = k
	(l.node as Node3D).transform = Transform3D(Basis(Vector3.UP, lerp_angle(l.shut, l.open, k)).scaled_local(l.scale), l.pos)
	if l.wheel:
		# Le volant tourne d'abord : les verrous reculent, puis la porte s'ébranle.
		var w := smoothstep(0.0, float(s.times[0]) + 0.25, float(s.t))
		(l.wheel as Node3D).rotation.z = -4.4 * (w if s.open else 1.0 - w)


## La perceuse : [où elle est posée, vers le bureau], tout droit devant la porte du coffre.
func drill_spot(site: Dictionary) -> Array:
	var vault := heists.door_rect(site, "vault_door")
	var c := vault.get_center()
	var way: Vector2 = (site.it.inner as Rect2).get_center() - c
	way = Vector2(0, signf(way.y)) if vault.size.x > vault.size.y else Vector2(signf(way.x), 0)
	return [c + way * DRILL_AT, way]


static func _outward(def: Dictionary) -> Vector2:
	return {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(def.door.side)]


## Ce qui bouge, redessiné à chaque image dans la boutique où l'on est : le champ des caméras et la lumière des
## vigiles (au sol, exactement là où l'on est vu : Heists.sight), les faisceaux, les rondes achetées à La Fouine.
func _live(site: Dictionary, g: Node3D, shown: bool) -> void:
	var mi: MeshInstance3D = g.get_node_or_null("Regards")
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Regards"
		mi.mesh = ImmediateMesh.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (Les faisceaux clignotent et glissent : la boîte est celle de la boutique.)
		var r: Rect2 = site.it.inner
		mi.custom_aabb = AABB(Vector3(r.position.x, -1, r.position.y), Vector3(r.size.x, 5, r.size.y))
		g.add_child(mi)
	mi.visible = shown
	if not shown:
		return
	var im: ImmediateMesh = mi.mesh
	im.clear_surfaces()
	var cones := []
	var blinds := heists._blinds(site)
	var hot: float = clampf(float(site.heat), 0.0, 1.0)
	if site.power_off <= 0.0 and not site.get("cams_off", false):
		var blind: bool = not heists.spy.watched(site)
		for cam: Dictionary in site.cameras:
			var c := Color(1.0, 0.28, 0.18, 0.13).lerp(Color(1.0, 0.1, 0.05, 0.45), hot if cam.sees else 0.0)
			if blind:
				# Personne devant les écrans : elle tourne pour rien.
				c = Color(0.5, 0.55, 0.6, 0.07)
			cones.append([cam.pos, float(cam.dir), Heists.RULES.CAMERA_HALF_ANGLE, Heists.DATA.CAMERA_REACH, c])
	if not site.alarm:
		for n in site.guards:
			if is_instance_valid(n) and n.has_meta("night") and n.alive and n.state == Npc.State.WALK:
				cones.append([n.glide.pos, n.facing, Heists.RULES.GUARD_HALF_ANGLE, Heists.RULES.GUARD_SIGHT,
					Color(1.0, 0.86, 0.42, 0.2).lerp(Color(1.0, 0.25, 0.1, 0.5), hot)])
	var rounds: bool = heists.has_tip(site, "rounds") and not site.open
	if not cones.is_empty() or rounds:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _glow_mat)
		for c: Array in cones:
			_cone(im, site, blinds, c[0], c[1], c[2], c[3], c[4])
		if rounds:
			for pts: Array in site.cfg.rounds:
				for i in pts.size():
					_dashes(im, Heists.spot(site.origin, site.mirror, pts[i]), Heists.spot(site.origin, site.mirror, pts[(i + 1) % pts.size()]))
		im.surface_end()
	var beams := range(site.lasers.size()).map(func(i): return heists.beam(site, i)).filter(func(l): return l.on)
	if not beams.is_empty():
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _laser_mat)
		for l: Dictionary in beams:
			# Bas : un trait à hauteur de cheville, il se saute. Haut : deux traits, il faut attendre.
			for h: float in ([0.28] if l.low else [0.5, 1.05]):
				_ray(im, l.a, l.b, FLOOR + h, 0.035, Color(1.0, 0.16, 0.12, 1.0))
				_ray(im, l.a, l.b, FLOOR + h, 0.12, Color(1.0, 0.2, 0.15, 0.22))
			_strip(im, l.a, l.b, FLOOR + 0.03, 0.1, Color(1.0, 0.25, 0.2, 0.35))
		im.surface_end()


func _tri(im: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	for v: Array in [[a, ca], [b, cb], [c, cc]]:
		im.surface_set_color(v[1])
		im.surface_add_vertex(v[0])


## Un trait posé à plat, large de 2 w.
func _strip(im: ImmediateMesh, a: Vector2, b: Vector2, y: float, w: float, c: Color) -> void:
	var s := (b - a).normalized().orthogonal() * w
	var p := [a - s, b - s, b + s, a + s].map(func(q: Vector2) -> Vector3: return Vector3(q.x, y, q.y))
	_tri(im, p[0], p[1], p[2], c, c, c)
	_tri(im, p[0], p[2], p[3], c, c, c)


## Un faisceau : un ruban face à la caméra (elle regarde toujours le nord, à 45°).
func _ray(im: ImmediateMesh, a: Vector2, b: Vector2, y: float, w: float, c: Color) -> void:
	var s := Vector3(b.x - a.x, 0, b.y - a.y).normalized().cross(Vector3(0, 0.707, 0.707)).normalized() * w
	var p := Vector3(a.x, y, a.y)
	var q := Vector3(b.x, y, b.y)
	_tri(im, p - s, q - s, q + s, c, c, c)
	_tri(im, p - s, q + s, p + s, c, c, c)


func _dashes(im: ImmediateMesh, a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(a.distance_to(b) / 0.7))
	for i in n:
		_strip(im, a.lerp(b, float(i) / n), a.lerp(b, (i + 0.55) / n), FLOOR + 0.035, 0.05, Color(0.45, 0.75, 1.0, 0.75))


## Un regard : un éventail au sol coupé aux murs, à peine teinté, cerné d'un trait net (on lit où passer).
func _cone(im: ImmediateMesh, site: Dictionary, blinds: Array, p: Vector2, dir: float, half: float, far: float, c: Color) -> void:
	var y := FLOOR + 0.03
	var steps := 18
	var pts: Array[Vector2] = []
	for i in steps + 1:
		var a := dir - half + 2.0 * half * i / steps
		pts.append(p + Vector2.from_angle(a) * heists.sight(site, blinds, p, a, far))
	var weak := Color(c, c.a * 0.55)
	var mid := Vector3(p.x, y, p.y)
	for i in steps:
		_tri(im, mid, Vector3(pts[i].x, y, pts[i].y), Vector3(pts[i + 1].x, y, pts[i + 1].y), c, weak, weak)
	var line: Array[Vector2] = [p]
	line.append_array(pts)
	line.append(p)
	for i in line.size() - 1:
		if line[i].distance_to(line[i + 1]) > 0.02:
			_strip(im, line[i], line[i + 1], y + 0.004, 0.025, Color(c, minf(1.0, c.a * 3.2)))


## Lampe torche du vigile de nuit, qui suit son regard.
func _lamps(site: Dictionary) -> void:
	for n in site.guards:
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
