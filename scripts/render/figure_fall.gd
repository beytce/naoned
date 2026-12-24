class_name FigureFall
extends RefCounted
## La figurine d'un corps qui tombe : ses membres vont là où sont les points du Ragdoll, puis il se relève depuis la
## pose où il a fini (à plat dos ou à plat ventre). CharacterModel.animate appelle show tout à la fin. Affichage seulement.

## Cheville : où le Ragdoll tient le pied (repère du tibia), et la semelle en dessous.
const ANKLE := -0.125
const SOLE := -0.171
## Centre du crâne (repère du corps).
const SKULL := Vector3(0, 1.035, 0)

var m: CharacterModel
var doll: Ragdoll
## Dernière pose, dans le repère de la figurine : posé, le corps la garde et suit la figurine où qu'on la porte.
var _pose: Array[Transform3D] = []


func _init(model: CharacterModel) -> void:
	m = model


## Les treize points, debout au repos (repère du corps, unités).
static func rest() -> PackedVector3Array:
	var h := CharacterModel.HIP
	var s := CharacterModel.SHOULDER
	return PackedVector3Array([Vector3(0, h.y, -h.z), h, Vector3(0, s.y, -s.z), s, SKULL,
		Vector3(0, s.y - CharacterModel.UPPER, -s.z), Vector3(0, s.y - CharacterModel.UPPER, s.z), Vector3(0, s.y - CharacterModel.UPPER - CharacterModel.FORE, -s.z), Vector3(0, s.y - CharacterModel.UPPER - CharacterModel.FORE, s.z),
		Vector3(0, h.y - CharacterModel.THIGH, -h.z), Vector3(0, h.y - CharacterModel.THIGH, h.z), Vector3(0, h.y - CharacterModel.THIGH + ANKLE, -h.z), Vector3(0, h.y - CharacterModel.THIGH + ANKLE, h.z)])


## … et là où ils sont en ce moment (monde).
func points() -> PackedVector3Array:
	var t := m.global_transform * m.pivot.transform * m.body.transform
	var out := PackedVector3Array()
	for n: Node3D in [m.leg_l, m.leg_r, m.arm_l, m.arm_r]:
		out.append(t * n.position)
	out.append(t * m.head.position)
	for n: Node3D in [m.arm_l, m.arm_r]:
		out.append(t * (n.transform.orthonormalized() * Vector3(0, -CharacterModel.UPPER, 0)))
	for a: Array in [[m.arm_l, m.fore_l], [m.arm_r, m.fore_r]]:
		out.append(t * (a[0].transform.orthonormalized() * (a[1].transform * Vector3(0, -CharacterModel.FORE, 0))))
	for n: Node3D in [m.leg_l, m.leg_r]:
		out.append(t * (n.transform.orthonormalized() * Vector3(0, -CharacterModel.THIGH, 0)))
	for a: Array in [[m.leg_l, m.shin_l], [m.leg_r, m.shin_r]]:
		out.append(t * (a[0].transform.orthonormalized() * (a[1].transform * Vector3(0, ANKLE, 0))))
	return out


## Il tombe : le corps se met à obéir à la physique, depuis la pose où il est.
func begin(push: Vector3, how: String, carry: Vector3, ground: float, dead: bool) -> Ragdoll:
	# Presque pas de choc (un malaise, un coup de taser) : il part en arrière ou de travers, pas toujours pareil.
	if Vector2(push.x, push.z).length() < 0.9:
		var to := Vector2.from_angle(-m.global_rotation.y + PI + randf_range(-1.3, 1.3)) * randf_range(0.9, 1.5)
		push = Vector3(to.x, push.y, to.y)
	doll = Ragdoll.new(points(), rest(), m.global_transform.basis.get_scale().x, ground)
	doll.limp = dead
	doll.strike(push, how, carry)
	_pose.clear()
	return doll


## Pose la figurine sur ses points. part : où l'on en est entre deux tours de jeu.
func show(part: float) -> void:
	if doll == null:
		return
	var k := 1.0
	if doll.rising:
		k = 1.0 - smoothstep(0.0, 0.34, doll.rise)
		if doll.rise > 0.55:
			m.press(Vector3(NAN, 0, 0))
		if k <= 0.0:
			return
	if doll.awake or _pose.is_empty():
		_take(part)
	elif doll.rising:
		_take(1.0)
	if doll.awake or not m._pressed:
		m.press(doll.ground_plane())
	var nodes := _nodes()
	if k >= 1.0:
		m.pivot.transform = Transform3D()
		for i in nodes.size():
			nodes[i].transform = _pose[i]
		return
	for i in nodes.size():
		nodes[i].transform = nodes[i].transform.interpolate_with(_pose[i], k)


func _nodes() -> Array[Node3D]:
	return [m.body, m.head, m.arm_l, m.fore_l, m.arm_r, m.fore_r, m.leg_l, m.shin_l, m.leg_r, m.shin_r]


func _take(part: float) -> void:
	var inv := m.global_transform.affine_inverse()
	var q: Array[Vector3] = []
	for i in Ragdoll.COUNT:
		q.append(inv * doll.was[i].lerp(doll.p[i], part))
	var hips := (q[0] + q[1]) * 0.5
	var chest := (q[2] + q[3]) * 0.5
	var up := (chest - hips).normalized()
	var right := q[1] - q[0] + q[3] - q[2]
	right = (right - up * right.dot(up)).normalized()
	var front := up.cross(right)
	var b := Basis(front, up, right)
	var keep_head := m.head.scale
	m.pivot.transform = Transform3D()
	var stout := m.body.scale
	m.body.transform = Transform3D(b.scaled_local(Vector3(stout.x, 1.0, stout.z)), hips - b * Vector3(0, CharacterModel.HIP.y, 0))
	var back := m.body.transform.affine_inverse()
	# La tête roule du côté où son poids l'emporte.
	var lean := back * q[4] - SKULL
	var tip := Vector3(lean.z * 5.2, 0, -lean.x * 5.2)
	var turn := Basis.from_euler(tip).scaled(keep_head)
	m.head.transform = Transform3D(turn, back * q[4])
	var sky := (back.basis * (inv.basis * Vector3.UP)).normalized()
	for s in 2:
		var arm: Node3D = m.arm_l if s == 0 else m.arm_r
		var fore: Node3D = m.fore_l if s == 0 else m.fore_r
		m._limb(arm, fore, CharacterModel.UPPER, CharacterModel.FORE, back * q[7 + s], back * q[5 + s] - arm.position, 1.0)
		var leg: Node3D = m.leg_l if s == 0 else m.leg_r
		var shin: Node3D = m.shin_l if s == 0 else m.shin_r
		var knee := back * q[9 + s]
		var foot := back * q[11 + s]
		# Jambe presque tendue : la pointe du pied va vers l'avant du corps ou, à plat ventre, se couche sur le côté.
		var line := (foot - leg.position).normalized()
		var bent := knee - leg.position - line * (knee - leg.position).dot(line)
		var toes := Vector3(1, 0, 0)
		if sky.x < 0.1:
			toes = Vector3(0.1, 0, -1.0 if s == 0 else 1.0) + sky * 0.5
		toes = (toes - line * toes.dot(line)).normalized()
		var pole := bent + toes * maxf(0.0, 0.09 - bent.length()) * 1.4
		m._limb(leg, shin, CharacterModel.THIGH, -SOLE, knee + (foot - knee).normalized() * -SOLE, pole, -1.0)
	_pose.clear()
	for n in _nodes():
		_pose.append(n.transform)
