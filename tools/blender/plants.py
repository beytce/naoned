# Végétation de Port-Mirabelle, modelée dans Blender par script (aucun modèle importé).
# Lancer : tools/blender/build.sh  (ou : python plants.py <sortie.glb> avec le module bpy)
# Chaque plante est un objet nommé (tree_plane_0, tuft_1…), posé au sol en (0, 0, 0),
# avec des couleurs par sommet et un matériau par partie : « leaves », « bark », « plain », « flower ».
# Le jeu lit le nom du matériau pour choisir le motif du shader du décor.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix, noise

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "plants.glb"


def lin(hexstr):
	"""Couleur « #rrggbb » (sRGB) → linéaire, comme Blender et glTF l'attendent."""
	h = hexstr.lstrip("#")
	out = []
	for i in (0, 2, 4):
		c = int(h[i:i + 2], 16) / 255.0
		out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
	return out


def mix(a, b, t):
	return [a[i] + (b[i] - a[i]) * t for i in range(3)]


def scale_col(c, k):
	return [min(1.0, x * k) for x in c]


MATS = {}


def material(name):
	if name not in MATS:
		m = bpy.data.materials.new(name)
		MATS[name] = m
	return MATS[name]


class Builder:
	"""Accumule des morceaux (bmesh) avec une couleur par coin de face et un matériau par face."""

	def __init__(self, name, seed, flat=False, smooth_angle=None):
		self.name = name
		# smooth_angle : lisse, sauf les arêtes plus vives que cet angle (formes biseautées).
		self.smooth_angle = smooth_angle
		# flat : arêtes vives (façades) — normale de la face pour la couleur et l'éclairage.
		self.flat = flat
		self.bm = bmesh.new()
		self.rng = random.Random(seed)
		self.slots = []
		self.colors = []
		self.mats = []
		CROWN["r"] = 0.0

	def slot(self, mat):
		if mat not in self.slots:
			self.slots.append(mat)
		return self.slots.index(mat)

	def add(self, piece, mat, color_fn):
		"""piece : bmesh à fusionner ; color_fn(position, normale) → couleur linéaire."""
		idx = self.slot(mat)
		piece.normal_update()
		for f in piece.faces:
			self.mats.append(idx)
			for loop in f.loops:
				# Normale du sommet (et non de la face) : dégradés lisses, pas de facettes.
				self.colors.append((*color_fn(loop.vert.co, f.normal if self.flat else loop.vert.normal), 1.0))
		me = bpy.data.meshes.new("tmp")
		piece.to_mesh(me)
		piece.free()
		self.bm.from_mesh(me)
		bpy.data.meshes.remove(me)

	def finish(self):
		me = bpy.data.meshes.new(self.name)
		if self.smooth_angle is not None:
			for e in self.bm.edges:
				e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > self.smooth_angle)
		self.bm.to_mesh(me)
		self.bm.free()
		for m in self.slots:
			me.materials.append(material(m))
		attr = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
		assert len(attr.data) == len(self.colors), (self.name, len(attr.data), len(self.colors))
		for i, c in enumerate(self.colors):
			attr.data[i].color = c
		me.color_attributes.active_color = attr
		for i, p in enumerate(me.polygons):
			p.use_smooth = not self.flat
			p.material_index = self.mats[i]
		ob = bpy.data.objects.new(self.name, me)
		bpy.context.scene.collection.objects.link(ob)
		return ob


def cone(r1, r2, h, seg, xf):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h,
		matrix=xf @ Matrix.Translation((0, 0, h / 2)))
	return bm


def blob(radius, sub, xf, rng, bumps=0.28, squash=1.0, freq=1.6):
	"""Touffe de feuillage : sphère cabossée, bords en festons (façon feuillage sculpté)."""
	bm = bmesh.new()
	# sub : 0 = petite boule (fleur), 1 = touffe (80 triangles), 2 = grosse masse.
	bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=radius)
	off = Vector((rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)))
	for v in bm.verts:
		d = v.co.normalized()
		# Grosses bosses + petites touffes en relief : le contour se découpe en festons.
		n = 0.65 * noise.noise(d * freq + off) + 0.35 * abs(noise.noise(d * freq * 2.7 - off))
		k = 1.0 + bumps * n + rng.uniform(-0.04, 0.04)
		v.co = Vector((d.x * k, d.y * k, d.z * k * squash)) * radius
	bm.transform(xf)
	return bm


CROWN = {"c": Vector((0, 0, 0)), "r": 0.0}


def crown(center, radius):
	"""Centre et rayon du houppier en cours : le cœur de l'arbre est plus sombre (ombre portée interne)."""
	CROWN["c"] = Vector(center)
	CROWN["r"] = radius


def foliage_color(base, light, rng):
	"""Dessous à l'ombre, dessus éclairé, cœur du houppier sombre, chaque touffe un peu différente."""
	tint = rng.uniform(0.86, 1.12)
	hue = rng.uniform(-0.04, 0.04)
	def fn(co, n):
		up = max(0.0, min(1.0, n.z * 0.5 + 0.5))
		c = mix(scale_col(base, 0.5), light, up ** 1.2)
		if CROWN["r"] > 0.0:
			t = min(1.0, (co - CROWN["c"]).length / CROWN["r"])
			c = scale_col(c, 0.45 + 0.6 * t ** 1.5)
		c = [c[0] * (1 + hue), c[1], c[2] * (1 - hue)]
		return scale_col(c, tint * (0.9 + 0.2 * noise.noise(co * 2.3)))
	return fn


def bark_color(a, b):
	def fn(co, n):
		t = noise.noise(Vector((co.x * 3.0, co.y * 3.0, co.z * 1.2))) * 0.5 + 0.5
		return mix(a, b, t)
	return fn


def solid(c):
	return lambda co, n: c


# ————————————————————— Arbres —————————————————————

def trunk(b, height, r0, r1, lean, seg=7, col=None):
	"""Tronc en trois tronçons qui s'incurvent : renvoie la position du sommet."""
	pos = Vector((0, 0, 0))
	steps = 3
	for i in range(steps):
		h = height / steps
		ra = r0 + (r1 - r0) * i / steps
		rb = r0 + (r1 - r0) * (i + 1) / steps
		dirv = Vector((lean.x * (i + 1), lean.y * (i + 1), 1.0)).normalized()
		rot = Vector((0, 0, 1)).rotation_difference(dirv).to_matrix().to_4x4()
		b.add(cone(ra, rb, h * 1.04, seg, Matrix.Translation(pos) @ rot), "bark", col)
		pos = pos + dirv * h
	return pos


def branch(b, start, end, r0, r1, col):
	d = end - start
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	b.add(cone(r0, r1, d.length, 5, Matrix.Translation(start) @ rot), "bark", col)


def plane_tree(name, seed):
	"""Platane : grand tronc à l'écorce tachetée, large houppier en touffes."""
	b = Builder(name, seed)
	r = b.rng
	h = r.uniform(3.0, 3.6)
	top = trunk(b, h, 0.24, 0.16, Vector((r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05))), 8,
		bark_color(lin("#8f8a78"), lin("#c9c2a8")))
	base, light = lin("#2f6f2a"), lin("#a8d85c")
	for k in range(4):
		a = k * math.tau / 4 + r.uniform(-0.4, 0.4)
		end = top + Vector((math.cos(a) * 1.1, math.sin(a) * 1.1, r.uniform(0.6, 1.1)))
		branch(b, top - Vector((0, 0, 0.3)), end, 0.11, 0.06, bark_color(lin("#8f8a78"), lin("#b8b098")))
	crown(top + Vector((0, 0, 1.3)), 2.6)
	clusters = [(Vector((0, 0, 1.4)), 1.35)]
	for k in range(10):
		a = k * math.tau / 10 + r.uniform(-0.3, 0.3)
		d = r.uniform(1.0, 1.45)
		clusters.append((Vector((math.cos(a) * d, math.sin(a) * d, r.uniform(0.6, 1.6))), r.uniform(0.85, 1.1)))
	for k in range(4):
		a = r.uniform(0, math.tau)
		clusters.append((Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, r.uniform(2.0, 2.4))), r.uniform(0.7, 0.9)))
	for c, rad in clusters:
		b.add(blob(rad, 1, Matrix.Translation(top + c), r, 0.3, 0.85), "leaves", foliage_color(base, light, r))
	return b.finish()


def stone_pine(name, seed):
	"""Pin parasol : tronc haut et penché, couronne plate en ombrelle."""
	b = Builder(name, seed)
	r = b.rng
	lean = Vector((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12)))
	top = trunk(b, r.uniform(4.2, 5.0), 0.2, 0.13, lean, 7, bark_color(lin("#7a3f28"), lin("#b0663e")))
	base, light = lin("#2a602b"), lin("#86c24c")
	crown(top + Vector((0, 0, 0.5)), 2.9)
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.3, 0.3)
		end = top + Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 0.5))
		branch(b, top - Vector((0, 0, 0.4)), end, 0.09, 0.05, bark_color(lin("#7a3f28"), lin("#98552f")))
	b.add(blob(1.9, 1, Matrix.Translation(top + Vector((0, 0, 0.75))), r, 0.25, 0.38), "leaves", foliage_color(base, light, r))
	for k in range(7):
		a = k * math.tau / 7 + r.uniform(-0.3, 0.3)
		d = r.uniform(1.5, 2.1)
		b.add(blob(r.uniform(0.8, 1.05), 1, Matrix.Translation(top + Vector((math.cos(a) * d, math.sin(a) * d, r.uniform(0.45, 0.8)))), r, 0.3, 0.45),
			"leaves", foliage_color(base, light, r))
	return b.finish()


def olive(name, seed):
	"""Olivier : tronc court et tordu, feuillage gris-vert léger."""
	b = Builder(name, seed)
	r = b.rng
	col = bark_color(lin("#5e5446"), lin("#8f8574"))
	top = trunk(b, r.uniform(1.3, 1.6), 0.24, 0.15, Vector((r.uniform(-0.2, 0.2), r.uniform(-0.2, 0.2))), 7, col)
	base, light = lin("#4b6e3a"), lin("#b9d08a")
	crown(top + Vector((0, 0, 0.6)), 1.8)
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.4, 0.4)
		end = top + Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, r.uniform(0.5, 0.9)))
		branch(b, top - Vector((0, 0, 0.2)), end, 0.1, 0.05, col)
		for j in range(2):
			c = end + Vector((r.uniform(-0.5, 0.5), r.uniform(-0.5, 0.5), r.uniform(0.0, 0.6)))
			b.add(blob(r.uniform(0.55, 0.8), 1, Matrix.Translation(c), r, 0.38, 0.75, 2.2), "leaves", foliage_color(base, light, r))
	b.add(blob(0.8, 1, Matrix.Translation(top + Vector((0, 0, 1.0))), r, 0.38, 0.8, 2.2), "leaves", foliage_color(base, light, r))
	return b.finish()


def cypress(name, seed):
	"""Cyprès : colonne étroite en flamme."""
	b = Builder(name, seed)
	r = b.rng
	h = r.uniform(5.0, 6.2)
	b.add(cone(0.14, 0.1, 0.6, 6, Matrix()), "bark", solid(lin("#5a4636")))
	base, light = lin("#1f4d24"), lin("#5fa041")
	n = 5
	for k in range(n):
		t = k / (n - 1)
		rad = 0.72 * (1.0 - t * 0.7) + 0.06
		z = 1.0 + t * (h - 1.6)
		b.add(blob(rad, 1, Matrix.Translation((r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), z)), r, 0.2, 2.1, 2.4),
			"leaves", foliage_color(base, light, r))
	return b.finish()


def palm(name, seed):
	"""Palmier : stipe annelé courbé, palmes en lames retombantes."""
	b = Builder(name, seed)
	r = b.rng
	lean = Vector((r.uniform(-0.1, 0.1), r.uniform(-0.1, 0.1)))
	pos = Vector((0, 0, 0))
	rings = 10
	for i in range(rings):
		dirv = Vector((lean.x * (1 + i * 0.3), lean.y * (1 + i * 0.3), 1.0)).normalized()
		rot = Vector((0, 0, 1)).rotation_difference(dirv).to_matrix().to_4x4()
		ra = 0.2 - i * 0.006
		c = lin("#7a6650") if i % 2 else lin("#9c8466")
		b.add(cone(ra + 0.03, ra, 0.48, 8, Matrix.Translation(pos) @ rot), "bark", solid(c))
		pos = pos + dirv * 0.46
	base, light = lin("#2c6a2a"), lin("#a2d257")
	for k in range(9):
		a = k * math.tau / 9 + r.uniform(-0.15, 0.15)
		length = r.uniform(2.2, 2.8)
		droop = r.uniform(0.6, 1.1)
		bm = bmesh.new()
		segs = 6
		prev = None
		for s in range(segs + 1):
			t = s / segs
			x = t * length
			z = 0.35 * math.sin(t * math.pi * 0.6) - droop * t * t
			w = 0.42 * math.sin(math.pi * min(1.0, t * 1.1 + 0.05))
			left = bm.verts.new((x, -w, z - 0.06))
			mid = bm.verts.new((x, 0, z + 0.06))
			right = bm.verts.new((x, w, z - 0.06))
			if prev:
				bm.faces.new((prev[0], left, mid, prev[1]))
				bm.faces.new((prev[1], mid, right, prev[2]))
			prev = (left, mid, right)
		bm.transform(Matrix.Translation(pos) @ Matrix.Rotation(a, 4, "Z"))
		# Double face : la palme se voit d'en dessous comme d'au-dessus.
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		b.add(bm, "leaves", foliage_color(base, light, r))
	for k in range(3):
		a = k * math.tau / 3
		b.add(blob(0.13, 1, Matrix.Translation(pos + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, -0.15))), r, 0.05), "plain", solid(lin("#6e4a2e")))
	return b.finish()


# ————————————————————— Buissons, haies, herbe —————————————————————

def bush(name, seed, flowers=None):
	b = Builder(name, seed)
	r = b.rng
	base, light = lin("#2c6a2a"), lin("#98cd52")
	crown((0, 0, 0.35), 1.0)
	parts = [(Vector((0, 0, 0.45)), 0.6)]
	for k in range(4):
		a = k * math.tau / 4 + r.uniform(-0.4, 0.4)
		parts.append((Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, r.uniform(0.25, 0.45))), r.uniform(0.38, 0.5)))
	for c, rad in parts:
		b.add(blob(rad, 1, Matrix.Translation(c), r, 0.32, 0.85, 2.0), "leaves", foliage_color(base, light, r))
	if flowers:
		fc = lin(flowers)
		for k in range(14):
			a = r.uniform(0, math.tau)
			el = r.uniform(0.1, 1.2)
			p = Vector((math.cos(a) * math.cos(el) * 0.75, math.sin(a) * math.cos(el) * 0.75, 0.35 + math.sin(el) * 0.6))
			b.add(blob(0.09, 0, Matrix.Translation(p), r, 0.2), "flower", solid(scale_col(fc, r.uniform(0.85, 1.1))))
	return b.finish()


def hedge(name, seed):
	"""Haie taillée, 1 m de long (le jeu l'étire) : bloc arrondi aux bords cabossés."""
	b = Builder(name, seed)
	r = b.rng
	base, light = lin("#2a6327"), lin("#8cc44e")
	for k in range(3):
		x = -0.33 + k * 0.33
		b.add(blob(0.5, 1, Matrix.Translation((x, 0, 0.48)) @ Matrix.Diagonal((0.75, 0.85, 0.95, 1)), r, 0.18, 1.0, 2.6),
			"leaves", foliage_color(base, light, r))
	return b.finish()


def tuft(name, seed, tall=0.45, blades=7, color=("#3a8a2a", "#b4e260")):
	"""Touffe d'herbe : lames effilées qui s'écartent et retombent un peu."""
	b = Builder(name, seed)
	r = b.rng
	base, tip = lin(color[0]), lin(color[1])
	for k in range(blades):
		a = k * math.tau / blades + r.uniform(-0.3, 0.3)
		h = tall * r.uniform(0.7, 1.15)
		out = r.uniform(0.12, 0.3)
		w = 0.055
		bm = bmesh.new()
		v0 = bm.verts.new((-w, 0, 0))
		v1 = bm.verts.new((w, 0, 0))
		v2 = bm.verts.new((-w * 0.6, out * 0.5, h * 0.6))
		v3 = bm.verts.new((w * 0.6, out * 0.5, h * 0.6))
		v4 = bm.verts.new((0, out * 1.4, h))
		bm.faces.new((v0, v1, v3, v2))
		bm.faces.new((v2, v3, v4))
		bm.transform(Matrix.Translation((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12), 0)) @ Matrix.Rotation(a, 4, "Z"))
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		b.add(bm, "leaves", lambda co, n, h=h: mix(scale_col(base, 0.7), tip, max(0.0, min(1.0, co.z / h))))
	return b.finish()


def flowers(name, seed, color):
	b = Builder(name, seed)
	r = b.rng
	fc = lin(color)
	base, tip = lin("#2f7a2c"), lin("#a6d65a")
	for k in range(6):
		a = r.uniform(0, math.tau)
		d = r.uniform(0.0, 0.14)
		h = r.uniform(0.2, 0.32)
		x, y = math.cos(a) * d, math.sin(a) * d
		b.add(cone(0.012, 0.012, h, 3, Matrix.Translation((x, y, 0))), "leaves", lambda co, n: mix(base, tip, 0.5))
		b.add(blob(0.05, 0, Matrix.Translation((x, y, h)) @ Matrix.Diagonal((1, 1, 0.6, 1)), r, 0.15), "flower",
			solid(scale_col(fc, r.uniform(0.85, 1.1))))
	for k in range(3):
		b.add(blob(0.09, 0, Matrix.Translation((r.uniform(-0.1, 0.1), r.uniform(-0.1, 0.1), 0.05)) @ Matrix.Diagonal((1.3, 1.3, 0.5, 1)), r, 0.2),
			"leaves", foliage_color(base, tip, r))
	return b.finish()


def planter(name, seed, color):
	"""Pot en terre cuite avec un géranium."""
	b = Builder(name, seed)
	r = b.rng
	b.add(cone(0.3, 0.4, 0.5, 12, Matrix()), "plain", lambda co, n: scale_col(lin("#b0674a"), 0.85 + 0.15 * (co.z / 0.5)))
	b.add(cone(0.43, 0.43, 0.08, 12, Matrix.Translation((0, 0, 0.47))), "plain", solid(lin("#a55e43")))
	base, light = lin("#2c6a2a"), lin("#98cd52")
	for k in range(4):
		a = k * math.tau / 4
		b.add(blob(0.24, 1, Matrix.Translation((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.66)), r, 0.3, 0.8, 2.4), "leaves", foliage_color(base, light, r))
	fc = lin(color)
	for k in range(7):
		a = r.uniform(0, math.tau)
		b.add(blob(0.07, 0, Matrix.Translation((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.85 + r.uniform(0, 0.1))), r, 0.2), "flower",
			solid(scale_col(fc, r.uniform(0.85, 1.1))))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for i in range(3):
		plane_tree("tree_plane_%d" % i, 100 + i)
	for i in range(2):
		stone_pine("tree_pine_%d" % i, 200 + i)
		olive("tree_olive_%d" % i, 300 + i)
		cypress("tree_cypress_%d" % i, 400 + i)
		palm("palm_%d" % i, 500 + i)
	for i in range(3):
		bush("bush_%d" % i, 600 + i)
	bush("bush_flower_0", 650, "#e0307a")  # bougainvillier
	bush("bush_flower_1", 651, "#e9e4d8")  # laurier blanc
	hedge("hedge_0", 700)
	for i in range(4):
		tuft("tuft_%d" % i, 800 + i, 0.5 + i * 0.09, 11 + i * 2)
	tuft("tuft_dry_0", 850, 0.42, 9, ("#8c8a3e", "#e6d27a"))
	flowers("flowers_0", 900, "#ee4a6e")
	flowers("flowers_1", 901, "#f7cf33")
	flowers("flowers_2", 902, "#9a6fe0")
	flowers("flowers_3", 903, "#eeebe4")
	planter("planter_0", 950, "#ea3350")
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects)
	print("exported", OUT, len(bpy.data.objects), "objects", tris, "triangles")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
