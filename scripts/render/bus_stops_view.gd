class_name BusStopsView
extends Node3D
## Ce que les modèles des arrêts n'ont pas : vitres des abris, nom de l'arrêt, numéro de la ligne.

const FLOOR := 0.16
const SEEN := 60.0
const NUMBER := preload("res://data/bus.gd").NUMBER

var _glass: StandardMaterial3D


func _init(world: ZoneWorld) -> void:
	name = "ArretsDeBus"
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.74, 0.88, 0.9, 0.3)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# (Après les abris et les maisons transparents : la vitre reste devant son abri.)
	_glass.render_priority = Veil.LAST
	_glass.roughness = 0.08
	_glass.metallic_specular = 0.9
	for p: Dictionary in world.zone.props:
		if p.type != "bus_shelter" and p.type != "bus_pole":
			continue
		var at := Vector2(p.x, p.y)
		var g := Node3D.new()
		g.position = Vector3(at.x, world.relief_at(at) + FLOOR, at.y)
		g.rotation.y = -deg_to_rad(float(p.rot))
		add_child(g)
		if p.type == "bus_shelter":
			for x: float in [-0.725, 0.725]:
				_pane(g, Vector3(x, 1.22, -0.36), Vector2(1.38, 1.54))
			_text(g, p.name, Vector3(0, 2.35, 0.69), 0.0, 0.0026, Color("#fbf6ea"))
		else:
			for k in 2:
				var side := 1.0 if k == 0 else -1.0
				_text(g, NUMBER, Vector3(0, 2.55, 0.045 * side), PI * k, 0.0065, Color("#1f5f5d"))
				_text(g, p.name, Vector3(0, 2.08, 0.03 * side), PI * k, minf(0.0022, 0.68 / (String(p.name).length() * 26.0)), Color("#1f5f5d"))


func _pane(g: Node3D, at: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(size.x, size.y, 0.02)
	mi.mesh = m
	mi.material_override = _glass
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN
	g.add_child(mi)


func _text(g: Node3D, text: String, at: Vector3, turn: float, pixel: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 52
	l.outline_size = 0
	l.pixel_size = pixel
	l.modulate = color
	l.double_sided = false
	l.position = at
	l.rotation.y = turn
	l.visibility_range_end = SEEN
	g.add_child(l)
