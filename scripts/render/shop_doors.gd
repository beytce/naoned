class_name ShopDoors
extends Node3D
## Portes vitrées des boutiques (étape 18 A) : deux battants qui s'ouvrent vers l'intérieur quand
## quelqu'un approche, puis se referment. Les boutiques des casses ont leur propre porte (HeistView).

const NEAR := 60.0
## Quelqu'un à moins de OPEN_AT m du seuil : la porte s'ouvre.
const OPEN_AT := 2.0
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
		if skip.has(def.id) or not def.has("door") or def.has("hangar"):
			continue
		var out := ShopLife.outward(def)
		var home: bool = def.get("home", false)
		var bell := String(def.get("shop", "")) not in ["impound"] and not home
		doors.append({"home": home, "it": it, "gap": ShopLife.door_gap(it), "out": out, "width": float(def.door.width),
			"group": null, "leaves": [], "open": 0.0, "bell": bell, "was_open": false})


func _build(d: Dictionary) -> void:
	var g := Node3D.new()
	g.position.y = world.relief_at(d.it.door_outside)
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


## Ouverture voulue de la porte d (0 fermée, 1 ouverte) selon qui est tout près.
static func wanted(gap: Vector2, people: Array[Vector2]) -> float:
	for p in people:
		if p.distance_to(gap) < OPEN_AT:
			return 1.0
	return 0.0


func update(delta: float, player_pos: Vector2, on_foot: bool, others: Array[Vector2]) -> void:
	sound = ""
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
		var people: Array[Vector2] = []
		if on_foot:
			people.append(player_pos)
		for p in others:
			if p.distance_to(d.gap) < OPEN_AT + 1.0:
				people.append(p)
		var want := 0.0 if locked.get(d.it.def.id, false) else wanted(d.gap, people)
		var player_at: bool = on_foot and player_pos.distance_to(d.gap) < OPEN_AT
		if want > 0.5 and not d.was_open and player_at:
			sound = "door_bell" if d.bell else "door_swing"
		d.was_open = want > 0.5
		# Ouverture rapide, fermeture plus lente (ressort).
		d.open = move_toward(d.open, want, delta * (3.5 if want > d.open else 1.6))
		var a: float = ease(d.open, -1.8) * deg_to_rad(82.0)
		for l in d.leaves:
			var pivot: Node3D = l.pivot
			var sgn: float = l.sign
			var base: float = -(d.out.orthogonal() * -sgn).angle()
			# Vers l'intérieur : le battant tourne pour s'éloigner de la rue.
			var inward: Vector2 = -d.out
			var closed_dir: Vector2 = d.out.orthogonal() * -sgn
			var turn := a if closed_dir.rotated(0.3).dot(inward) > closed_dir.rotated(-0.3).dot(inward) else -a
			pivot.rotation.y = base - turn
