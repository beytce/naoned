class_name PoliceView
extends Node3D
## Affichage du matériel de police du lot D : l'hélicoptère (rotors qui tournent, il penche en
## avançant, projecteur la nuit avec sa tache de lumière au sol, ombre) et les herses sur la route.
## Lit l'état de Police ; ne décide de rien.

const MAX_SPIKES := 6

var material: Material
var _heli: Node3D
var _rotor: Node3D
var _tail: Node3D
var _spot: SpotLight3D
var _pool: Array[MeshInstance3D] = []
var _disc: MeshInstance3D
var _shadow: MeshInstance3D
var _spin := 0.0
var _yaw := 0.0


func _init(mat: Material) -> void:
	material = mat
	name = "MaterielPolice"
	_heli = Node3D.new()
	_heli.visible = false
	add_child(_heli)
	_heli.add_child(_part("heli_body_0"))
	_rotor = _part("heli_rotor_0")
	_rotor.position = Vector3(0, 2.85, 0)
	_heli.add_child(_rotor)
	_tail = _part("heli_tail_rotor_0")
	_tail.position = Vector3(-5.6, 2.3, 0.22)
	_heli.add_child(_tail)
	# Projecteur sous le nez (allumé la nuit) et sa tache de lumière au sol.
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.95, 0.8)
	_spot.light_energy = 6.0
	_spot.spot_range = 40.0
	_spot.spot_angle = 14.0
	_spot.shadow_enabled = false
	_spot.visible = false
	add_child(_spot)
	_disc = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.6
	cyl.bottom_radius = 3.6
	cyl.height = 0.05
	cyl.radial_segments = 32
	_disc.mesh = cyl
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.97, 0.82, 0.32)
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_disc.material_override = dm
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.visible = false
	add_child(_disc)
	# Ombre douce de l'hélicoptère au sol (le jour).
	_shadow = MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 2.6
	sc.bottom_radius = 2.6
	sc.height = 0.04
	_shadow.mesh = sc
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.1, 0.1, 0.18, 0.22)
	_shadow.material_override = sm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	add_child(_shadow)
	for i in MAX_SPIKES:
		var m := _part("spikes_0") as MeshInstance3D
		m.visible = false
		m.scale = Vector3(1.0, 1.0, 1.5)
		add_child(m)
		_pool.append(m)


func _part(model: String) -> MeshInstance3D:
	var kit := MeshKit.new()
	PlantKit.place_xf(kit, model, Transform3D())
	var mi := MeshInstance3D.new()
	mi.mesh = kit.build()
	mi.material_override = material
	return mi


## ground : Callable(Vector2) → hauteur du sol ; night : 0 le jour … 1 la nuit.
func update(police: Police, ground: Callable, night: float, delta: float) -> void:
	var h: Dictionary = police.heli
	_heli.visible = not h.is_empty()
	_spot.visible = false
	_disc.visible = false
	_shadow.visible = false
	if not h.is_empty():
		var p: Vector2 = h.pos
		var vel: Vector2 = h.vel
		var g: float = ground.call(p)
		_heli.position = Vector3(p.x, g + float(h.alt), p.y)
		if vel.length() > 1.0:
			_yaw = lerp_angle(_yaw, vel.angle(), minf(1.0, delta * 1.5))
		# Il pique du nez en avançant (avant = +x local) et penche un peu dans les virages.
		_heli.rotation = Vector3(0, -_yaw, -clampf(vel.length() / 40.0, 0.0, 0.35))
		_spin += delta * 22.0
		_rotor.rotation.y = _spin
		_tail.rotation.z = _spin * 1.6
		var target: Vector2 = police.last_known if not h.sees else p
		if h.state == "chase":
			# Le projecteur fouille autour de l'hélicoptère, sur le joueur quand il le voit.
			var look := p if h.sees else p.lerp(target, 0.4)
			var gl: float = ground.call(look)
			_disc.position = Vector3(look.x, gl + 0.08, look.y)
			_disc.visible = night > 0.3
			_spot.visible = night > 0.3
			_spot.position = _heli.position + Vector3(0, -0.5, 0)
			if _spot.position.distance_to(_disc.position) > 0.5:
				_spot.look_at(_disc.position, Vector3.RIGHT)
		_shadow.position = Vector3(p.x, g + 0.06, p.y)
		_shadow.visible = night < 0.5
	for i in MAX_SPIKES:
		var m := _pool[i]
		m.visible = i < police.spikes.size()
		if not m.visible:
			continue
		var sp: Dictionary = police.spikes[i]
		var mid: Vector2 = ((sp.a as Vector2) + (sp.b as Vector2)) / 2.0
		var n: Vector2 = ((sp.b as Vector2) - (sp.a as Vector2)).normalized()
		m.position = Vector3(mid.x, float(ground.call(mid)) + 0.03, mid.y)
		m.rotation = Vector3(0, atan2(n.x, n.y), 0)
