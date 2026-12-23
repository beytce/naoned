extends RefCounted
## Une arme traverse-t-elle le corps de celui qui la tient ? Chaque pièce de la figurine est remplie de petits cubes
## une fois pour toutes ; il suffit ensuite de demander, à n'importe quelle pose, à quelle profondeur se trouve
## chaque point de l'arme. Sert à tools/preview/weapon_lab.gd et aux tests (groupe « armes en main »).

const CELL := 0.014
## Main : là, l'arme est tenue, elle touche forcément.
const HAND_ROOM := 0.085

static var _solids := {}
static var _points := {}


## Volume plein d'une pièce : {o: origine, n: tailles, d: profondeur de chaque cube (0 dehors ou en surface)}.
static func solid(mesh: Mesh) -> Dictionary:
	var key := mesh.get_instance_id()
	if _solids.has(key):
		return _solids[key]
	var box := mesh.get_aabb()
	var o := box.position - Vector3.ONE * CELL * 2.0
	var n := Vector3i((box.size / CELL).ceil()) + Vector3i(5, 5, 5)
	var size := n.x * n.y * n.z
	var mark := PackedByteArray()
	mark.resize(size)
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var p := v[idx[t]]
			var e := v[idx[t + 1]] - p
			var f := v[idx[t + 2]] - p
			var steps := maxi(1, ceili(maxf(maxf(e.length(), f.length()), (e - f).length()) / (CELL * 0.6)))
			for i in steps + 1:
				for j in steps + 1 - i:
					var q := (p + e * (float(i) / steps) + f * (float(j) / steps) - o) / CELL
					mark[int(q.x) + n.x * (int(q.y) + n.y * int(q.z))] = 1
	# L'air entre par les bords ; ce qu'il n'atteint pas est plein.
	var step := [1, -1, n.x, -n.x, n.x * n.y, -n.x * n.y]
	var front := PackedInt32Array([0])
	mark[0] = 2
	while not front.is_empty():
		var next := PackedInt32Array()
		for c in front:
			for d: int in step:
				var k := c + d
				if k >= 0 and k < size and mark[k] == 0:
					mark[k] = 2
					next.append(k)
		front = next
	var inside := 0
	for c in size:
		inside += 1 if mark[c] == 0 else 0
	if inside * pow(CELL, 3) < box.get_volume() * 0.05:
		_fill_open(mark, n)
	var deep := PackedByteArray()
	deep.resize(size)
	front = PackedInt32Array()
	inside = 0
	for c in size:
		if mark[c] == 0:
			inside += 1
		elif mark[c] == 1:
			front.append(c)
	var level := 1
	while not front.is_empty():
		var next := PackedInt32Array()
		for c in front:
			for d: int in step:
				var k := c + d
				if k >= 0 and k < size and mark[k] == 0:
					mark[k] = 3
					deep[k] = level
					next.append(k)
		level += 1
		front = next
	var out := {"o": o, "n": n, "d": deep, "inside": inside * pow(CELL, 3), "box": box}
	_solids[key] = out
	return out


## Une pièce ouverte d'un côté (la tête, au cou) : est dedans ce qui a de la matière dans cinq directions sur six.
static func _fill_open(mark: PackedByteArray, n: Vector3i) -> void:
	var votes := PackedByteArray()
	votes.resize(mark.size())
	var axes := [[1, n.x], [n.x, n.y], [n.x * n.y, n.z]]
	for a in 3:
		var stride: int = axes[a][0]
		var count: int = axes[a][1]
		for start in mark.size():
			var at := (start / stride) % count
			if at != 0:
				continue
			for way in 2:
				var seen := false
				for i in count:
					var c := start + stride * (i if way == 0 else count - 1 - i)
					if mark[c] == 1:
						seen = true
					elif seen:
						votes[c] += 1
	for c in mark.size():
		if mark[c] != 1:
			mark[c] = 0 if votes[c] >= 5 else 2


static func depth(s: Dictionary, p: Vector3) -> float:
	var q: Vector3 = (p - s.o) / CELL
	var n: Vector3i = s.n
	if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= n.x or q.y >= n.y or q.z >= n.z:
		return 0.0
	return (s.d as PackedByteArray)[int(q.x) + n.x * (int(q.y) + n.y * int(q.z))] * CELL


## Points serrés sur toute la surface d'une arme.
static func points(id: String) -> PackedVector3Array:
	if _points.has(id):
		return _points[id]
	var seen := {}
	var parts: Array = []
	for name: String in CharacterModel.weapon_parts(id):
		parts.append_array(PlantKit.parts(name))
	for part: Dictionary in parts:
		var v: PackedVector3Array = part.arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = part.arrays[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var p := v[idx[t]]
			var e := v[idx[t + 1]] - p
			var f := v[idx[t + 2]] - p
			var steps := maxi(1, ceili(maxf(e.length(), f.length()) / 0.03))
			for i in steps + 1:
				for j in steps + 1 - i:
					var q := p + e * (float(i) / steps) + f * (float(j) / steps)
					seen[Vector3i((q / 0.02).round())] = q
	var out := PackedVector3Array()
	for k: Vector3i in seen:
		out.append(seen[k])
	_points[id] = out
	return out


## Toutes les pièces du corps : [nom, nœud, volume].
static func parts(m: CharacterModel) -> Array:
	var out := []
	for t: Array in [["buste", m.body], ["tête", m.head], ["cuisse g", m.leg_l], ["cuisse d", m.leg_r], ["jambe g", m.shin_l], ["jambe d", m.shin_r],
			["bras g", m.arm_l], ["bras d", m.arm_r], ["avant-bras g", m.fore_l], ["avant-bras d", m.fore_r]]:
		for c: Node in (t[1] as Node).get_children():
			if c is MeshInstance3D and c != m.tails:
				out.append([t[0], c, solid((c as MeshInstance3D).mesh)])
		if t[1] == m.head and m._hair and m._hair.visible:
			out.append(["cheveux", m._locks, solid(m._locks.mesh)])
	return out


## Plus profonde entrée de l'arme dans chaque partie du corps (en cm du monde). node : ce qui la porte.
static func crossing(m: CharacterModel, body: Array, node: Node3D, id: String, held := true) -> Dictionary:
	var out := {}
	if node == null or node.get_child_count() == 0:
		return out
	var from: Transform3D = (node.get_child(0) as Node3D).global_transform
	var unit := m.global_transform.basis.get_scale().y
	var hand_r := m.fore_r.global_transform * CharacterModel.HAND
	var hand_l := m.fore_l.global_transform * (CharacterModel.HAND * Vector3(1, 1, -1))
	var room := HAND_ROOM * unit
	var pts := points(id)
	var world := PackedVector3Array()
	for p in pts:
		world.append(from * p)
	for b: Array in body:
		var inv: Transform3D = (b[1] as Node3D).global_transform.affine_inverse()
		var box: AABB = b[2].box
		var right: bool = held and b[0] == "avant-bras d"
		var left: bool = held and b[0] == "avant-bras g"
		var most := 0.0
		for p in world:
			var q := inv * p
			if not box.has_point(q):
				continue
			if right and p.distance_to(hand_r) < room or left and p.distance_to(hand_l) < room:
				continue
			most = maxf(most, depth(b[2], q))
		if most > 0.0:
			out[b[0]] = maxf(out.get(b[0], 0.0), most * unit * 100.0)
	return out
