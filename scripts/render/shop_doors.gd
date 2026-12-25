class_name ShopDoors
extends Node3D
## Portes vitrées des boutiques (étape 18 A) : deux battants, dans les deux sens. Étape 39 : aucune porte ne
## s'ouvre seule. C'est la main de celui qui passe qui pousse le battant, et il se referme doucement derrière
## lui. Les boutiques des casses ont leur propre porte (HeistView).

const NEAR := 60.0
const DATA := preload("res://data/gestures.gd")
## Battant grand ouvert (radians).
const WIDE := 1.43
const FLOOR := 0.3
const HEIGHT := 2.1

var world: ZoneWorld
## Une entrée par boutique : {it, gap, out, width, group, leaves: [{pivot, sign}], open, was_open, bell}.
var doors: Array[Dictionary] = []
var _frame_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
## Portes fermées à clé (id de la boutique → vrai) : elles ne s'ouvrent pas (le studio pas encore acheté).
var locked := {}
var _wood_mat: StandardMaterial3D
## f(intérieur) : ce qui se voit de la boutique (0 … 1) ; ses battants s'effacent avec elle (WorldBuilder.shop_seen).
var shop_seen := Callable()
## Le joueur vient de pousser une porte : son à jouer ("door_bell" ou "door_swing").
var sound := ""


func _init(w: ZoneWorld, skip: Array) -> void:
	world = w
	name = "ShopDoors"
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color("#2f4a3c")
	_frame_mat.roughness = 0.45
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.78, 0.88, 0.92, 0.32)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.08
	_glass_mat.metallic_specular = 0.9
	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color("#3f6b55")
	_wood_mat.roughness = 0.6
	for it in world.interiors:
		var def: Dictionary = it.def
		if skip.has(def.id) or not def.has("door") or def.has("hangar") or def.get("facade", "") == "cave" or def.get("plan", "") == "grotte":
			continue
		var out := ShopLife.outward(def)
		var home: bool = def.get("home", false) or def.get("wood_door", false)
		var bell := String(def.get("shop", "")) not in ["impound"] and not home
		doors.append({"home": home, "it": it, "gap": ShopLife.door_gap(it), "out": out, "width": float(def.door.width),
			"group": null, "leaves": [], "open": 0.0, "bell": bell, "was_open": false})


func _build(d: Dictionary) -> void:
	var g := Node3D.new()
	g.position.y = world.base_at(d.it.door_outside)
	add_child(g)
	d.group = g
	var along: Vector2 = d.out.orthogonal()
	var half: float = d.width / 2.0
	if d.home:
		# Porte d'entrée en bois peint, un seul battant.
		var hinge: Vector2 = d.gap + along * half
		var pivot := Node3D.new()
		pivot.position = Vector3(hinge.x, FLOOR, hinge.y)
		pivot.rotation.y = -(-along).angle()
		g.add_child(pivot)
		var leaf: float = d.width - 0.04
		_box(pivot, _wood_mat, Vector3(leaf / 2.0, HEIGHT / 2.0, 0), Vector3(leaf, HEIGHT, 0.06), false)
		_box(pivot, _frame_mat, Vector3(leaf / 2.0, HEIGHT * 0.72, 0), Vector3(leaf - 0.3, HEIGHT * 0.3, 0.08), false)
		_box(pivot, _frame_mat, Vector3(leaf / 2.0, HEIGHT * 0.3, 0), Vector3(leaf - 0.3, HEIGHT * 0.36, 0.08), false)
		_box(pivot, _glass_mat, Vector3(leaf - 0.1, 1.05, 0), Vector3(0.05, 0.08, 0.16), false)
		d.leaves.append({"pivot": pivot, "sign": 1.0})
		return
	for sgn in [-1.0, 1.0]:
		# Charnière au bord de l'ouverture ; le battant va vers le milieu.
		var hinge: Vector2 = d.gap + along * sgn * half
		var pivot := Node3D.new()
		pivot.position = Vector3(hinge.x, FLOOR, hinge.y)
		pivot.rotation.y = -(along * -sgn).angle()
		g.add_child(pivot)
		var leaf := half - 0.03
		_box(pivot, _frame_mat, Vector3(leaf / 2.0, HEIGHT / 2.0, 0), Vector3(leaf, HEIGHT, 0.05), true)
		_box(pivot, _glass_mat, Vector3(leaf / 2.0, HEIGHT * 0.55, 0), Vector3(leaf - 0.16, HEIGHT * 0.72, 0.06), false)
		# Poignée.
		_box(pivot, _frame_mat, Vector3(leaf - 0.1, 1.05, 0), Vector3(0.04, 0.3, 0.14), false)
		d.leaves.append({"pivot": pivot, "sign": sgn})


## Cadre plein (on n'en garde que le pourtour) ou panneau.
func _box(parent: Node3D, mat: Material, at: Vector3, size: Vector3, frame: bool) -> void:
	if frame:
		var t := 0.08
		for part in [
			[Vector3(at.x, t / 2.0, 0), Vector3(size.x, t, size.z)],
			[Vector3(at.x, size.y - t / 2.0, 0), Vector3(size.x, t, size.z)],
			[Vector3(t / 2.0, at.y, 0), Vector3(t, size.y, size.z)],
			[Vector3(size.x - t / 2.0, at.y, 0), Vector3(t, size.y, size.z)],
			[Vector3(at.x, size.y * 0.16, 0), Vector3(size.x, size.y * 0.3, size.z)],
		]:
			_box(parent, mat, part[0], part[1], false)
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Angle où cette personne pousse le battant (0 : elle n'y touche pas ; + vers la boutique, - vers la rue).
## hinge : la charnière ; closed : du bord vers le milieu ; leaf : largeur du battant ; dir : où elle va.
static func pushed(hinge: Vector2, closed: Vector2, leaf: float, inward: Vector2, at: Vector2, dir: Vector2, now := 0.0) -> float:
	var rel := at - hinge
	var u := rel.dot(closed)
	if u < -0.35 or u > leaf * 2.0 + 0.35:
		return 0.0
	var w := rel.dot(inward)
	var way := signf(dir.dot(inward)) if absf(dir.dot(inward)) > 0.25 else signf(now)
	if way == 0.0:
		return 0.0
	# Jusqu'où va sa main, au-delà du seuil ; une fois son corps passé, plus rien ne tient le battant.
	var hand := w * way + float(DATA.DOOR_ARM)
	if hand <= 0.0 or w * way > leaf + 0.15:
		return 0.0
	return way * minf(WIDE, atan2(hand, clampf(u, leaf * 0.4, leaf) if u <= leaf else leaf * 0.85))


func _hinge(d: Dictionary, sgn: float) -> Vector2:
	return (d.gap as Vector2) + (d.out as Vector2).orthogonal() * sgn * float(d.width) / 2.0


## Porte vers laquelle marche quelqu'un : {gap, out} ou {}.
func facing_door(at: Vector2, dir: Vector2) -> Dictionary:
	for d in doors:
		if d.group == null or locked.get(d.it.def.id, false):
			continue
		var rel: Vector2 = d.gap - at
		var depth := rel.dot(d.out)
		if absf(depth) < DATA.DOOR_REACH and absf(rel.dot((d.out as Vector2).orthogonal())) < float(d.width) / 2.0 + 0.25 \
				and dir.dot(d.out) * depth > 0.0 and absf(dir.dot(d.out)) > 0.6:
			return d
	return {}


## people : ceux qui sont à pied près d'ici, [{at, dir, who (CharacterModel), me}].
func update(delta: float, player_pos: Vector2, people: Array[Dictionary]) -> void:
	sound = ""
	for q in people:
		if q.has("touched"):
			q.erase("touched")
	for d in doors:
		var near: bool = player_pos.distance_to(d.gap) < NEAR
		if not near:
			if d.group:
				d.group.queue_free()
				d.group = null
				d.leaves = []
			continue
		if d.group == null:
			_build(d)
		if shop_seen.is_valid():
			Veil.fade(d.group, shop_seen.call(d.it))
		var shut: bool = locked.get(d.it.def.id, false)
		var inward: Vector2 = -d.out
		var leaf: float = float(d.width) if d.home else float(d.width) / 2.0
		var by_me := false
		for l in d.leaves:
			var sgn: float = l.sign
			var hinge := _hinge(d, sgn)
			var closed: Vector2 = (d.out as Vector2).orthogonal() * -sgn
			var want := 0.0
			var angle: float = l.get("angle", 0.0)
			if not shut:
				for q in people:
					if (q.at as Vector2).distance_to(d.gap) > 2.2 + leaf:
						continue
					var a := pushed(hinge, closed, leaf, inward, q.at, q.dir, angle)
					if absf(a) > absf(want):
						want = a
					if a != 0.0 and q.get("me", false):
						by_me = true
			# Poussée : le battant suit la main. Lâchée : il revient sur son ressort, amorti.
			if absf(want) >= absf(angle) or signf(want) != signf(angle) and want != 0.0:
				angle = move_toward(angle, want, delta * 13.0)
			else:
				angle = move_toward(angle, want, delta * (0.35 + absf(angle) * 1.35) / float(DATA.DOOR_BACK))
			l.angle = angle
			var turn: float = angle * (1.0 if closed.rotated(0.3).dot(inward) > closed.rotated(-0.3).dot(inward) else -1.0)
			(l.pivot as Node3D).rotation.y = -closed.angle() - turn
			# Les mains sur le battant, tant qu'on n'a pas passé le seuil.
			if not shut:
				for q in people:
					_touch(q, d, hinge, closed.rotated(turn), leaf, inward)
		if by_me and not d.was_open:
			sound = "door_bell" if d.bell else "door_swing"
		d.was_open = by_me or (d.was_open and d.leaves.any(func(l: Dictionary) -> bool: return absf(l.get("angle", 0.0)) > 0.15))
	for q in people:
		var who: CharacterModel = q.get("who")
		if who == null or q.get("held", false):
			continue
		var t: Dictionary = q.get("touched", {})
		if t.is_empty() and who.acts == null:
			continue
		var acts := who.gestures()
		acts.goal_l = t.get("l", Vector3.INF)
		acts.goal_r = t.get("r", Vector3.INF)


## Note où se pose la main de q sur ce battant, s'il est en train de le pousser.
func _touch(q: Dictionary, d: Dictionary, hinge: Vector2, along: Vector2, leaf: float, inward: Vector2) -> void:
	var dir: Vector2 = q.dir
	var way := signf(dir.dot(inward)) if absf(dir.dot(inward)) > 0.25 else 0.0
	if way == 0.0:
		return
	var depth := ((q.at as Vector2) - (d.gap as Vector2)).dot(inward) * way
	if depth < -float(DATA.DOOR_ARM) - 0.35 or depth > 0.3:
		return
	var u := ((q.at as Vector2) - hinge).dot((d.gap - hinge).normalized())
	if u < -0.2 or u > leaf * 2.0 + 0.2:
		return
	var p := hinge + along * clampf(u + (-0.2 if u > leaf * 0.6 else 0.1), leaf * 0.35, leaf - 0.12)
	var off := p - (q.at as Vector2)
	if off.length() > 1.15 or off.dot(dir) < -0.1:
		return
	var hand := "r" if off.dot(dir.orthogonal() * -1.0) > 0.0 else "l"
	var t: Dictionary = q.get("touched", {})
	if t.has(hand):
		return
	var y: float = (d.group as Node3D).position.y + FLOOR + 1.02
	t[hand] = Vector3(p.x, y, p.y)
	q.touched = t
