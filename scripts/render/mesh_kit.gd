class_name MeshKit
extends RefCounted
## Boîte à outils de modelage : formes douces et arrondies, couleur par sommet,
## fusionnées en un seul maillage (tout le décor fixe se dessine en un appel : fluide sur mobile).

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
## Motif dessiné par le shader du décor sur les formes ajoutées ensuite (voir PATTERN),
## et 1 pour ce qui s'allume la nuit (fenêtres, globes des réverbères).
var pattern := 0
var glow := 0.0

## Motifs du shader du décor (render/decor.gdshader).
## De 11 à 24 : les sols détaillés, qui reçoivent aussi leurs repères (voir add_triangles, coords).
const PATTERN := {"plain": 0, "paving": 1, "cobble": 2, "asphalt": 3, "grass": 4, "roof": 5, "plaster": 6, "wood": 7, "leaves": 8, "stone": 9, "steps": 10,
	"sidewalk": 11, "curb": 12, "alley": 13, "stairs": 14, "plaza": 15, "court": 16, "sand": 17, "planks": 18, "yard": 19, "quay": 20,
	"rock": 21, "tiles": 22, "parquet": 23, "marking": 24,
	"gravel": 25, "soil": 26, "terracotta": 27, "slab": 28, "metal": 29, "brick": 30,
	"setts": 31, "clay": 32, "inlay": 33, "macadam": 34,
	"marble": 35, "chevron": 36, "cement": 37, "tomette": 38,
	"blade": 39, "pebble": 40, "dock": 41, "slabs": 42, "flags": 43}
## Maquette vue de loin : motif simple pour les sols qui suivent une rue (elle n'en a pas les repères).
const FAR_PATTERN := {11: 1, 12: 0, 13: 2, 14: 10, 31: 2, 34: 3, 41: 1, 42: 2, 43: 1}
var _indices := PackedInt32Array()
## Repère appliqué à tout ce qui est ajouté ensuite (objet posé sur une pente, maison tournée le long d'une rue).
var frame := Transform3D.IDENTITY
## Hauteur du sol sous ce qui est ajouté ensuite (l'ombre au pied des murs part de là).
var ground := 0.0
var _uv2s := PackedVector2Array()
## Maison à laquelle appartient ce qui est ajouté ensuite (HouseSink.number ; 0 : aucune) : elle s'abaisse
## d'un bloc quand elle cache la rue. Négatif : tendu vers cette maison, caché dès qu'elle bouge.
var house := 0
var _houses := PackedFloat32Array()

## Formes déjà calculées. Deux casiers : un pour le jeu, un pour le constructeur du décor, qui travaille
## sur un autre cœur en même temps (WorldBuilder) et ne doit jamais lire ce que l'autre écrit.
static var _shapes := {}
static var _shapes_aside := {}


static func _bank() -> Dictionary:
	return _shapes if OS.get_thread_caller_id() == OS.get_main_thread_id() else _shapes_aside


## Ajoute une forme (tableaux de maillage) déplacée par xf, d'une couleur.
func add_arrays(arrays: Array, xf: Transform3D, color: Color) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var base := _verts.size()
	xf = frame * xf
	var nb := xf.basis.inverse().transposed()
	# Couleurs stockées déjà converties en linéaire : le drapeau « sRGB » du matériau
	# n'est pas appliqué de la même façon partout (WebGL), on ne s'y fie pas.
	var lin := color.srgb_to_linear()
	for i in v.size():
		_verts.append(xf * v[i])
		_normals.append((nb * n[i]).normalized())
		_colors.append(lin)
		_uvs.append(Vector2(pattern, glow))
		_uv2s.append(Vector2(ground, 0))
		_houses.append(house)
	if idx == null or (idx as PackedInt32Array).is_empty():
		for i in v.size():
			_indices.append(base + i)
	else:
		for i: int in idx:
			_indices.append(base + i)


## Ajoute un modèle qui porte ses propres couleurs par sommet, déjà linéaires (modèles Blender).
func add_vertex_colored(arrays: Array, xf: Transform3D, tint := 1.0, paint := Color.WHITE) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var cols = arrays[Mesh.ARRAY_COLOR]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var base := _verts.size()
	var count := v.size()
	xf = frame * xf
	var g := ground if ground != 0.0 else xf.origin.y
	# Opérations sur tableaux entiers (rapide) : la ville pose des milliers de fenêtres.
	_verts.append_array(xf * v)
	var nrm := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * n
	_normals.append_array(nrm)
	var k := Color(tint * paint.r, tint * paint.g, tint * paint.b, 1.0)
	if cols != null and not (cols as PackedColorArray).is_empty():
		if k == Color.WHITE:
			_colors.append_array(cols)
		else:
			for c: Color in cols:
				_colors.append(Color(c.r * k.r, c.g * k.g, c.b * k.b, 1.0))
	else:
		var white := PackedColorArray()
		white.resize(count)
		white.fill(k)
		_colors.append_array(white)
	var uv := PackedVector2Array()
	uv.resize(count)
	uv.fill(Vector2(pattern, glow))
	_uvs.append_array(uv)
	uv.fill(Vector2(g, 0))
	_uv2s.append_array(uv)
	var hs := PackedFloat32Array()
	hs.resize(count)
	hs.fill(house)
	_houses.append_array(hs)
	if idx == null or (idx as PackedInt32Array).is_empty():
		for i in count:
			_indices.append(base + i)
	else:
		for i: int in idx:
			_indices.append(base + i)


## Boîte arrondie posée : (x, z) centre, y0 = bas de la boîte.
func box(x: float, y0: float, z: float, w: float, h: float, d: float, color: Variant, radius := 0.0, ry := 0.0) -> void:
	var xf := Transform3D(Basis(Vector3.UP, ry), Vector3(x, y0 + h / 2.0, z))
	add_arrays(rounded_box(w, h, d, radius), xf, _c(color))


func shape(arrays: Array, pos: Vector3, color: Variant, rot := Vector3.ZERO, scale := Vector3.ONE) -> void:
	var b := Basis.from_euler(rot).scaled_local(scale) if scale != Vector3.ONE else Basis.from_euler(rot)
	add_arrays(arrays, Transform3D(b, pos), _c(color))


func cylinder(x: float, y0: float, z: float, r_top: float, r_bottom: float, h: float, color: Variant, seg := 14) -> void:
	shape(cylinder_arrays(r_top, r_bottom, h, seg), Vector3(x, y0 + h / 2.0, z), color)


func sphere(x: float, y: float, z: float, r: float, color: Variant, sy := 1.0, seg := 12) -> void:
	shape(sphere_arrays(r, seg), Vector3(x, y, z), color, Vector3.ZERO, Vector3(1, sy, 1))


## Triangles libres (terrain, chaussées) : sommets en coordonnées du monde, une couleur par sommet.
## pats : motif de chaque sommet (vide = le motif courant).
## coords : repères des sols détaillés, trois nombres par sommet dont le sens dépend du motif
## (le long de la rue, en travers, demi-largeur… voir CityBuilder._coords). La transparence de la
## couleur sert alors de distance au mur (ou au bord de la chaussée), de 0 (contre) à 1 (loin).
func add_triangles(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, pats := PackedFloat32Array(), grounds := PackedFloat32Array(), coords := PackedVector3Array()) -> void:
	var base := _verts.size()
	for i in verts.size():
		_verts.append(verts[i])
		_normals.append(normals[i])
		_colors.append(colors[i].srgb_to_linear())
		var pat: float = pats[i] if not pats.is_empty() else float(pattern)
		if coords.is_empty():
			_uvs.append(Vector2(pat, glow))
			_uv2s.append(Vector2(grounds[i] if not grounds.is_empty() else verts[i].y, 0))
		else:
			_uvs.append(Vector2(pat, coords[i].x))
			_uv2s.append(Vector2(coords[i].y, coords[i].z))
		_houses.append(house)
		_indices.append(base + i)


## Maillage destiné à une MultiMesh (voir decor.gdshader, UV2.y).
func mark_instanced(how: float) -> void:
	for i in _uv2s.size():
		_uv2s[i].y = how


func is_empty() -> bool:
	return _verts.is_empty()


func build() -> ArrayMesh:
	if _verts.is_empty():
		return ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = _houses
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


static func _c(color: Variant) -> Color:
	return color if color is Color else Color(color)


# ———————————————————————— Formes (mises en cache) ————————————————————————

static func cylinder_arrays(r_top: float, r_bottom: float, h: float, seg := 14) -> Array:
	var key := "cyl:%s:%s:%s:%s" % [r_top, r_bottom, h, seg]
	var bank := _bank()
	if not bank.has(key):
		bank[key] = _cylinder(r_top, r_bottom, h, seg)
	return bank[key]


static func sphere_arrays(r: float, seg := 12) -> Array:
	var key := "sph:%s:%s" % [r, seg]
	var bank := _bank()
	if not bank.has(key):
		bank[key] = ball_arrays(r, seg, maxi(4, seg / 2))
	return bank[key]


# Les formes simples sont calculées ici plutôt que demandées à Godot (CylinderMesh…) : relire un maillage
# passe par la carte graphique, donc attend l'image suivante quand on n'est pas dans le fil principal.

## Boule : anneaux de sommets du pôle haut au pôle bas.
static func ball_arrays(r: float, seg: int, rings: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in rings + 2:
		var a := PI * j / (rings + 1)
		for i in seg + 1:
			var u := TAU * i / seg
			var d := Vector3(sin(u) * sin(a), cos(a), cos(u) * sin(a))
			v.append(d * r)
			n.append(d)
	return _grid(v, n, _weave(rings + 2, seg + 1, 0))


## Tronc de cône debout, centré, avec ses deux couvercles.
static func _cylinder(top: float, bottom: float, h: float, seg: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in 3:
		var k := j / 2.0
		for i in seg + 1:
			var u := TAU * i / seg
			v.append(Vector3(sin(u) * lerpf(top, bottom, k), h * (0.5 - k), cos(u) * lerpf(top, bottom, k)))
			n.append(Vector3(sin(u), (bottom - top) / h, cos(u)).normalized())
	var idx := _weave(3, seg + 1, 0)
	for side: Array in [[top, 1.0], [bottom, -1.0]]:
		if side[0] <= 0.0:
			continue
		var c := v.size()
		v.append(Vector3(0, h * 0.5 * side[1], 0))
		n.append(Vector3(0, side[1], 0))
		for i in seg + 1:
			var u := TAU * i / seg
			v.append(Vector3(sin(u) * side[0], h * 0.5 * side[1], cos(u) * side[0]))
			n.append(Vector3(0, side[1], 0))
			if i > 0:
				idx.append_array([c, c + i + 1, c + i] if side[1] > 0.0 else [c, c + i, c + i + 1])
	return _grid(v, n, idx)


## Boîte à arêtes vives.
static func _sharp_box(half: Vector3) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for ax in 3:
		for s: float in [1.0, -1.0]:
			var d := Vector3.ZERO
			d[ax] = s
			var a := Vector3.ZERO
			a[(ax + 1) % 3] = half[(ax + 1) % 3]
			var b := Vector3.ZERO
			b[(ax + 2) % 3] = half[(ax + 2) % 3] * s
			var c := v.size()
			for q: Vector3 in [-a - b, a - b, a + b, b - a]:
				v.append(d * half + q)
				n.append(d)
			# Godot : faces avant dans le sens horaire vues de l'extérieur.
			idx.append_array([c, c + 2, c + 1, c, c + 3, c + 2])
	return _grid(v, n, idx)


## Triangles d'une nappe de rangs × colonnes sommets.
static func _weave(rows: int, cols: int, base: int) -> PackedInt32Array:
	var idx := PackedInt32Array()
	for j in range(1, rows):
		for i in range(1, cols):
			var a := base + (j - 1) * cols + i
			var b := base + j * cols + i
			idx.append_array([a - 1, a, b - 1, a, b, b - 1])
	return idx


static func _grid(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


## Toit à quatre pans : un faîte le long du grand côté (une pointe si la base est carrée), posé à y = 0.
static func hip_arrays(w: float, d: float, h: float) -> Array:
	var key := "hip:%s:%s:%s" % [w, d, h]
	var bank := _bank()
	if not bank.has(key):
		var half := absf(w - d) / 2.0
		var r0 := Vector3(-half, h, 0) if w >= d else Vector3(0, h, -half)
		var r1 := -r0 + Vector3(0, 2.0 * h, 0)
		var a := Vector3(-w / 2, 0, -d / 2)
		var b := Vector3(w / 2, 0, -d / 2)
		var c := Vector3(w / 2, 0, d / 2)
		var e := Vector3(-w / 2, 0, d / 2)
		var tris := [[a, b, r1], [a, r1, r0], [c, e, r0], [c, r0, r1], [e, a, r0], [b, c, r1]] if w >= d \
			else [[b, c, r1], [b, r1, r0], [e, a, r0], [e, r0, r1], [a, b, r0], [c, e, r1]]
		if half < 0.05:
			var top := Vector3(0, h, 0)
			tris = [[a, b, top], [b, c, top], [c, e, top], [e, a, top]]
		bank[key] = _flat_triangles(tris, Vector3(0, h * 0.3, 0))
	return bank[key]


## Tronc de pyramide (brisis d'un toit mansardé) : base w × d, rétréci de inset en haut, sans dessus.
static func frustum_arrays(w: float, d: float, h: float, inset: float) -> Array:
	var key := "fru:%s:%s:%s:%s" % [w, d, h, inset]
	var bank := _bank()
	if not bank.has(key):
		var lo := [Vector3(-w / 2, 0, -d / 2), Vector3(w / 2, 0, -d / 2), Vector3(w / 2, 0, d / 2), Vector3(-w / 2, 0, d / 2)]
		var tris := []
		for i in 4:
			var j := (i + 1) % 4
			var hi := func(v: Vector3) -> Vector3: return Vector3(v.x - signf(v.x) * inset, h, v.z - signf(v.z) * inset)
			tris.append([lo[i], lo[j], hi.call(lo[j])])
			tris.append([lo[i], hi.call(lo[j]), hi.call(lo[i])])
		bank[key] = _flat_triangles(tris, Vector3(0, h * 0.5, 0))
	return bank[key]


## Toit en dents de scie (atelier) : n dents le long de X ; le côté droit de chaque dent est vertical
## (rendu à part, vitré). Posé à y = 0, joues fermées.
static func saw_arrays(w: float, d: float, h: float, n: int) -> Array:
	var key := "saw:%s:%s:%s:%d" % [w, d, h, n]
	var bank := _bank()
	if not bank.has(key):
		var parts := [PackedVector3Array(), PackedVector3Array()]
		for k in n:
			var x0 := -w / 2 + w * k / n
			var x1 := -w / 2 + w * (k + 1) / n
			var a := Vector3(x0, 0, -d / 2)
			var b := Vector3(x0, 0, d / 2)
			var c := Vector3(x1, h, d / 2)
			var e := Vector3(x1, h, -d / 2)
			var f := Vector3(x1, 0, d / 2)
			var g := Vector3(x1, 0, -d / 2)
			var arr := _flat_triangles([[a, b, c], [a, c, e], [b, f, c], [a, e, g], [f, g, e], [f, e, c]], Vector3((x0 + x1 * 2.0) / 3.0, h * 0.3, 0))
			parts[0].append_array(arr[Mesh.ARRAY_VERTEX])
			parts[1].append_array(arr[Mesh.ARRAY_NORMAL])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = parts[0]
		arrays[Mesh.ARRAY_NORMAL] = parts[1]
		bank[key] = arrays
	return bank[key]


## Toit à deux pentes : faîte le long de X, posé à y = 0.
static func gable_arrays(length: float, width: float, h: float, ends := true) -> Array:
	var key := "gable:%s:%s:%s:%s" % [length, width, h, ends]
	var bank := _bank()
	if not bank.has(key):
		var l := length / 2
		var wd := width / 2
		var a := Vector3(-l, 0, -wd)
		var b := Vector3(l, 0, -wd)
		var c := Vector3(l, 0, wd)
		var d := Vector3(-l, 0, wd)
		var e := Vector3(-l, h, 0)
		var f := Vector3(l, h, 0)
		var tris := [[a, b, f], [a, f, e], [d, e, f], [d, f, c]]
		if ends:
			tris.append_array([[a, e, d], [b, c, f]])
		bank[key] = _flat_triangles(tris, Vector3(0, h * 0.3, 0))
	return bank[key]


## Pignons d'un toit à deux pentes (faîte le long de X) : deux triangles de mur aux bouts, posés à y = 0.
static func gable_ends(length: float, width: float, h: float) -> Array:
	var key := "gable_ends:%s:%s:%s" % [length, width, h]
	var bank := _bank()
	if not bank.has(key):
		var l := length / 2
		var wd := width / 2
		var tris := [[Vector3(-l, 0, -wd), Vector3(-l, 0, wd), Vector3(-l, h, 0)], [Vector3(l, 0, -wd), Vector3(l, 0, wd), Vector3(l, h, 0)]]
		bank[key] = _flat_triangles(tris, Vector3(0, h * 0.3, 0))
	return bank[key]


## Triangles à facettes ; l'ordre des sommets est corrigé pour que la face regarde vers l'extérieur.
static func _flat_triangles(tris: Array, center: Vector3) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for t in tris:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		var normal := (p1 - p0).cross(p2 - p0).normalized()
		var outward := ((p0 + p1 + p2) / 3.0 - center)
		if normal.dot(outward) < 0:
			normal = -normal
		else:
			var tmp := p1
			p1 = p2
			p2 = tmp
		# Godot : faces avant dans le sens horaire vues de l'extérieur.
		v.append_array([p0, p1, p2])
		n.append_array([normal, normal, normal])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	return arrays


## Boîte aux coins arrondis (rayon r), centrée sur l'origine.
static func rounded_box(w: float, h: float, d: float, radius := 0.12, seg := 2) -> Array:
	var r := minf(radius, minf(w, minf(h, d)) / 2.0 - 0.001)
	var key := "rb:%.3f:%.3f:%.3f:%.3f:%d" % [w, h, d, r, seg]
	var bank := _bank()
	if bank.has(key):
		return bank[key]
	var half := Vector3(w, h, d) / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if r <= 0.005:
		arrays = _sharp_box(half)
		bank[key] = arrays
		return arrays
	var inner := half - Vector3(r, r, r)
	# Coordonnées le long d'un axe : serrées près des bords pour bien arrondir.
	var axis_coords := func(hf: float, inn: float) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for k in range(seg, -1, -1):
			out.append(-(inn + (hf - inn) * sin(PI / 2.0 * k / seg)))
		for k in range(0, seg + 1):
			out.append(inn + (hf - inn) * sin(PI / 2.0 * k / seg))
		return out
	var cx: PackedFloat32Array = axis_coords.call(half.x, inner.x)
	var cy: PackedFloat32Array = axis_coords.call(half.y, inner.y)
	var cz: PackedFloat32Array = axis_coords.call(half.z, inner.z)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# Six faces : (axe normal, signe, coordonnées u, coordonnées v)
	var faces := [
		[0, 1.0, cy, cz], [0, -1.0, cy, cz],
		[1, 1.0, cx, cz], [1, -1.0, cx, cz],
		[2, 1.0, cx, cy], [2, -1.0, cx, cy],
	]
	for f in faces:
		var ax: int = f[0]
		var sgn: float = f[1]
		var us: PackedFloat32Array = f[2]
		var vs: PackedFloat32Array = f[3]
		var base := verts.size()
		for i in us.size():
			for j in vs.size():
				var p := Vector3.ZERO
				p[ax] = sgn * half[ax]
				var ua: int = [1, 0, 0][ax]
				var va: int = [2, 2, 1][ax]
				p[ua] = us[i]
				p[va] = vs[j]
				var q := p.clamp(-inner, inner)
				var dir := (p - q).normalized()
				verts.append(q + dir * r)
				normals.append(dir)
		var nv := vs.size()
		var outward := Vector3.ZERO
		outward[ax] = sgn
		for i in us.size() - 1:
			for j in nv - 1:
				var a := base + i * nv + j
				var b := a + nv
				var c := b + 1
				var e := a + 1
				for tri in [[a, b, c], [a, c, e]]:
					var t0: int = tri[0]
					var t1: int = tri[1]
					var t2: int = tri[2]
					var cr := (verts[t1] - verts[t0]).cross(verts[t2] - verts[t0])
					if cr.dot(outward) > 0:
						indices.append_array([t0, t2, t1])
					else:
						indices.append_array([t0, t1, t2])
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	bank[key] = arrays
	return arrays


## Maillage autonome (pour les objets animés : personnages, voiture).
static func mesh_from(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static var _materials := {}
static var _grain: NoiseTexture2D


## Texture de relief partagée : bosses douces et empreintes de pâte.
static func clay_grain() -> NoiseTexture2D:
	if _grain == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.05
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_ADD
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 2
		_grain = NoiseTexture2D.new()
		_grain.width = 256
		_grain.height = 256
		_grain.seamless = true
		_grain.as_normal_map = true
		_grain.bump_strength = 3.0
		_grain.noise = n
	return _grain


## Matériau mat partagé par couleur.
static func mat(color: Variant) -> StandardMaterial3D:
	var key := str(color)
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = _c(color)
		# Plastique satiné de jouet : reflet doux et large, liseré clair sur les bords.
		m.roughness = 0.42
		m.metallic_specular = 0.55
		m.rim_enabled = true
		m.rim = 0.3
		m.rim_tint = 0.5
		# Pâte à modeler (étape 20) : grain fin et irrégulier, comme modelé à la main, plaqué en
		# projection sur l'objet (il suit la figurine ou la voiture), reflet un peu plus net.
		m.normal_enabled = true
		m.normal_texture = clay_grain()
		m.normal_scale = 0.45
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(2.2, 2.2, 2.2)
		m.roughness = 0.36
		_materials[key] = m
	return _materials[key]
