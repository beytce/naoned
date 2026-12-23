class_name WeaponClear
extends RefCounted
## Une arme ne traverse jamais celui qui la porte (étape 40, retour du porteur). La figurine a une grosse tête, un
## buste large et des bras courts : on la résume en quelques volumes ronds mesurés sur ses vraies pièces (tenue,
## coiffure, sac), et l'arme en barres. Si une barre entre dans un volume, l'arme pivote autour de la main, et la
## main s'écarte s'il le faut. Affichage seulement. Repère du corps : x devant, y en haut, z à droite.

## Barres de chaque arme dans le repère de la main (tools/blender/accessories.py) : [début, fin, rayon].
const SHAPE := {
	"bat": [[Vector3(0, 0.08, 0), Vector3(0, -0.72, 0), 0.062]],
	"wrench": [[Vector3(0, 0.03, 0), Vector3(0, -0.45, 0), 0.04]],
	"knife": [[Vector3(0, 0.03, 0), Vector3(0, -0.32, 0), 0.03]],
	"pepper": [[Vector3(0, 0.08, 0), Vector3(0, -0.1, 0), 0.03]],
	"smoke": [[Vector3(0, 0.07, 0), Vector3(0, -0.12, 0), 0.036]],
	"taser": [[Vector3(-0.02, -0.02, 0), Vector3(0.25, -0.02, 0), 0.04], [Vector3(0, 0, 0), Vector3(0.01, -0.14, 0), 0.032]],
	"pistol": [[Vector3(-0.02, 0.01, 0), Vector3(0.22, 0.01, 0), 0.03], [Vector3(0, 0, 0), Vector3(-0.02, -0.14, 0), 0.03]],
	"revolver": [[Vector3(-0.03, 0.02, 0), Vector3(0.27, 0.02, 0), 0.03], [Vector3(0, 0, 0), Vector3(-0.04, -0.13, 0), 0.026]],
	"smg": [[Vector3(-0.13, 0.01, 0), Vector3(0.33, 0.015, 0), 0.035], [Vector3(0.05, -0.02, 0), Vector3(0.06, -0.18, 0), 0.04]],
	"shotgun": [[Vector3(-0.17, -0.03, 0), Vector3(0.6, -0.01, 0), 0.045]],
	"sniper": [[Vector3(-0.18, -0.03, 0), Vector3(0.74, 0.0, 0), 0.035], [Vector3(0.05, 0.07, 0), Vector3(0.32, 0.07, 0), 0.028]],
}
## Air laissé entre l'arme et lui.
const GAP := 0.012

## Hauteur d'une tranche.
const SLICE := 0.05

var m: CharacterModel
## Buste et tête découpés en tranches ovales [centre, demi-tailles] mesurées sur ses pièces ; la première est à _low.
var _trunk: Array = []
var _trunk_low := 0.0
var _head: Array = []
var _head_low := 0.0


func _init(model: CharacterModel) -> void:
	m = model
	var body := []
	for c in m.body.get_children():
		if c is MeshInstance3D and c != m.tails:
			body.append(c)
	var top := [m._face]
	if m._locks:
		top.append(m._locks)
	_trunk_low = _cut(body, _trunk)
	_head_low = _cut(top, _head)


static func _cut(list: Array, out: Array) -> float:
	var ends := {}
	for mi: MeshInstance3D in list:
		for v: Vector3 in CharacterModel.points_of(mi.mesh):
			var p := mi.transform * v
			var k := floori(p.y / SLICE)
			var e: Vector4 = ends.get(k, Vector4(9, -9, 9, -9))
			ends[k] = Vector4(minf(e.x, p.x), maxf(e.y, p.x), minf(e.z, p.z), maxf(e.w, p.z))
	var keys := ends.keys()
	keys.sort()
	if keys.is_empty():
		return 0.0
	for k in range(keys[0], int(keys[-1]) + 1):
		var e: Vector4 = ends.get(k, Vector4.ZERO)
		out.append([Vector2(e.x + e.y, e.z + e.w) * 0.5, Vector2(e.y - e.x, e.w - e.z) * 0.5])
	return int(keys[0]) * SLICE


## Comment sortir d'une pile de tranches : par le côté, par-dessous ou par-dessus, au plus court (ZERO : dehors).
static func _leave(stack: Array, low: float, p: Vector3, r: float) -> Vector3:
	var side := _beside(stack, low, p, r)
	if side == Vector3.ZERO:
		return side
	var best := side
	for way: float in [-1.0, 1.0]:
		for n in range(1, 7):
			var d := n * SLICE * 0.5
			if d >= best.length():
				break
			if _beside(stack, low, p + Vector3(0, way * d, 0), r) == Vector3.ZERO:
				best = Vector3(0, way * d, 0)
				break
	return best


static func _beside(stack: Array, low: float, p: Vector3, r: float) -> Vector3:
	var out := Vector3.ZERO
	var from := floori((p.y - low - r * 0.7) / SLICE)
	var to := floori((p.y - low + r * 0.7) / SLICE)
	for k in range(maxi(0, from), mini(stack.size() - 1, to) + 1):
		var c: Vector2 = stack[k][0]
		var half: Vector2 = stack[k][1]
		if half.x <= 0.0:
			continue
		half += Vector2.ONE * (r + GAP)
		var q := Vector2(p.x, p.z) - c
		var l := (q / half).length()
		if l < 1.0:
			var d := q * (1.0 / maxf(l, 0.05) - 1.0)
			if d.length_squared() > out.length_squared():
				out = Vector3(d.x, 0, d.y)
	return out


## Combien ce point (repère du corps) est entré, et par où il sort.
func _push(p: Vector3, r: float, near_hand: bool) -> Vector3:
	var out := _leave(_trunk, _trunk_low, p, r)
	var k := m.head.scale.y
	var top := m.head.transform.basis * _leave(_head, _head_low, m.head.transform.affine_inverse() * p, r / k)
	if top.length_squared() > out.length_squared():
		out = top
	# Jambes, bras.
	for t: Array in [[m.leg_l, m.shin_l, 0.095], [m.leg_r, m.shin_r, 0.095]]:
		var hip: Vector3 = t[0].position
		var knee: Vector3 = t[0].transform * (t[1].position as Vector3)
		var foot: Vector3 = t[0].transform * (t[1].transform * Vector3(0.02, -0.14, 0))
		for b: Array in [[hip, knee], [knee, foot]]:
			out = _bar(p, b[0], b[1], t[2] + r, out)
	for a: Array in [[m.arm_r, m.fore_r, true], [m.arm_l, m.fore_l, false]]:
		var shoulder: Vector3 = a[0].position
		var elbow: Vector3 = a[0].transform * (a[1].position as Vector3)
		out = _bar(p, shoulder, elbow, 0.085 + r, out)
		if not near_hand and a[2]:
			out = _bar(p, elbow, a[0].transform * (a[1].transform * Vector3(0, -0.09, 0)), 0.06 + r, out)
	return out


static func _bar(p: Vector3, a: Vector3, b: Vector3, r: float, was: Vector3) -> Vector3:
	var n := Geometry3D.get_closest_point_to_segment(p, a, b)
	var d := p.distance_to(n)
	if d >= r + GAP or d < 0.0001 or r + GAP - d <= was.length():
		return was
	return (p - n) / d * (r + GAP - d)


## Écarte l'arme id tenue en grip (repère du corps) avec l'orientation b. Renvoie sa nouvelle place.
## Ce qui reste dedans après le dernier clear (0 : rien ne traverse).
var left_in := 0.0


## most_shift : la main s'écarte au plus de…
func clear(id: String, grip: Vector3, b: Basis, most_shift := 0.15) -> Transform3D:
	var bars: Array = SHAPE.get(id, [])
	var at := grip
	for turn in 9:
		var most := Vector3.ZERO
		var where := Vector3.ZERO
		for bar: Array in bars:
			var n := maxi(2, ceili((bar[1] - bar[0]).length() / 0.08))
			for i in n + 1:
				var r: Vector3 = b * (bar[0] as Vector3).lerp(bar[1], float(i) / n)
				var push := _push(at + r, bar[2], r.length() < 0.13)
				if push.length_squared() > most.length_squared():
					most = push
					where = r
		left_in = most.length()
		if left_in < 0.003:
			break
		var arm := where.length()
		var spin := where.cross(most)
		if arm < 0.12 or spin.length() < arm * most.length() * 0.35:
			at += most
			var off := at - grip
			at = grip + off.limit_length(most_shift)
		else:
			b = Basis(spin.normalized(), minf(0.6, most.length() / arm * 1.05)) * b
			if turn > 3:
				at = grip + (at - grip + most * 0.5).limit_length(most_shift)
	return Transform3D(b, at)
