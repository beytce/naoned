class_name MoneySigns
extends Node3D
## Les pancartes devant les commerces qu'on peut acheter (étape 37) : un petit panneau de bois sur pied, face à la
## caméra. Rouge « À VENDRE » et le prix ; vert « À TOI » et ce qui dort en caisse.

const FOR_SALE := Color("#c0392b")
const MINE := Color("#2f8f5b")
const FULL := Color("#d98a1f")
## On ne montre que celles du voisinage (m).
const NEAR := 90.0

var side: MoneyGame
var _list := {}
## Voitures exposées à la concession : {rect, model} (créées quand on approche).
var _show: Array = []


func _init(money: MoneyGame) -> void:
	side = money
	name = "Pancartes"


## Où se tient la pancarte d'une boutique (la ville garde cet endroit dégagé : CityGen._clear_the_way).
static func spot(it: Dictionary) -> Vector2:
	var d: Dictionary = it.def
	return Vector2(d.x + d.w * float(d.door.at), d.y + d.h) + preload("res://data/economy.gd").sign_offset(d.door)


func _ready() -> void:
	for id: String in side.shops:
		_list[id] = _make(side.spots[id], side.shops[id])
	for it: Dictionary in side.g.world.interiors:
		if String(it.def.id) == "concession":
			for f: Dictionary in it.def.furniture:
				if f.kind == "show_car":
					_show.append({"at": Vector2(f.x + f.w / 2.0, f.y + f.h / 2.0), "y": side.g.world.base_at(it.door_outside) + Rooms.FLOOR + 0.1})
	refresh()


## Les modèles exposés (les plus chers font envie).
const SHOWN := [["cabriolet", "#c5352c", 0.35], ["comtesse", "#2b3f66", 0.2], ["foudre", "#f0ede2", PI - 0.35], ["puce", "#e8c33c", PI - 0.2]]


func _show_cars(p: Vector2) -> void:
	for i in _show.size():
		var s: Dictionary = _show[i]
		var near: bool = (s.at as Vector2).distance_squared_to(p) < 45.0 * 45.0
		if near and not s.has("model"):
			var m := VehicleModel.new(Color(SHOWN[i % 4][1]), SHOWN[i % 4][0])
			m.position = Vector3(s.at.x, s.y, s.at.y)
			m.rotation.y = SHOWN[i % 4][2]
			add_child(m)
			s.model = m
		elif not near and s.has("model"):
			s.model.queue_free()
			s.erase("model")


func _make(at: Vector2, it: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(at.x, side.g.world.relief_at(it.door_outside) + 0.12, at.y)
	# (Un rien penchée en arrière : elle se lit d'en haut.)
	root.rotation.x = -0.28
	add_child(root)
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.55
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#a8764a")
	for x: float in [-0.52, 0.52]:
		_box(root, Vector3(x, 0.55, -0.05), Vector3(0.09, 1.1, 0.09), wood)
	_box(root, Vector3(0, 1.1, -0.03), Vector3(1.5, 0.98, 0.07), wood)
	_box(root, Vector3(0, 1.1, 0.0), Vector3(1.36, 0.84, 0.08), paint)
	var l := Label3D.new()
	l.font_size = 64
	l.pixel_size = 0.0042
	l.modulate = Color("#fff6e4")
	l.outline_size = 0
	l.line_spacing = -8
	l.position = Vector3(0, 1.1, 0.05)
	root.add_child(l)
	return {"root": root, "paint": paint, "label": l, "at": at}


static func _box(root: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = at
	root.add_child(m)


func refresh() -> void:
	if not is_inside_tree():
		return
	var p: Vector2 = side.g.player.pos2
	_show_cars(p)
	for id: String in _list:
		var s: Dictionary = _list[id]
		var near: bool = (s.at as Vector2).distance_squared_to(p) < NEAR * NEAR
		s.root.visible = near
		if not near:
			continue
		var text := "À VENDRE\n" + MoneyGame.euros(side.DATA.BUSINESSES[id].price)
		var color := FOR_SALE
		if side.eco.has(id):
			var o: Dictionary = side.eco.owned[id]
			text = "À TOI\n" + (MoneyGame.euros(int(o.till)) if not o.manager else "gérant")
			color = FULL if side.eco.full(id, side.share(id)) else MINE
		if s.label.text != text:
			s.label.text = text
			s.paint.albedo_color = color
