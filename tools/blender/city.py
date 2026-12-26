# Vie de quartier de Port-Mirabelle, modelée dans Blender par script : ce qui meuble les cours, les
# jardins, les toits et les ruelles (étape 20).
# Lancer : tools/blender/build.sh  (ou : python city.py <sortie.glb> avec le module bpy)
#
# Mêmes règles que street.py : origine au sol, z vers le haut, le devant d'un modèle (Blender -y)
# regarde vers +z dans Godot. Matériaux « paint » / « paint2 » : blancs, teintés par le jeu ;
# « lamp » brille la nuit ; « wood », « tile », « leaves » prennent un motif du shader.
# Peu de triangles : ces objets sont posés par centaines.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder, solid, cone, blob, foliage_color  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "city_kit.glb"
W = lin("#ffffff")
WHITE = lin("#f4f1e8")
IRON = lin("#3b4248")
ZINC = lin("#9aa4a8")
STONE = lin("#e3d6bf")
WOOD = lin("#b07640")
WOOD_DARK = lin("#84522c")
TERRA = lin("#c8703f")
LINEN = ["#f4f1e8", "#8fb7d6", "#e0674c", "#f0c95a", "#f4f1e8", "#7fae8a", "#d98fa6", "#4f6f96"]


def ao(c, z0=0.0, z1=1.0, k0=0.72):
	def fn(co, n):
		t = max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		return scale_col(c, (k0 + (1.0 - k0) * t) * (0.75 if n.z < -0.5 else 1.0))
	return fn


def bx(x0, x1, y0, y1, z0, z1):
	"""Boîte simple (12 triangles)."""
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	bm.transform(Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)) @ Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1)))
	return bm


def soft(x0, x1, y0, y1, z0, z1, r=0.04):
	"""Boîte aux arêtes cassées (44 triangles)."""
	bm = bx(x0, x1, y0, y1, z0, z1)
	bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=1, affect="EDGES")
	return bm


def tube(a, b, r, seg=5):
	"""Tube simple entre deux points (sans bouts arrondis : peu de triangles)."""
	a, b = Vector(a), Vector(b)
	d = b - a
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=d.length)
	bm.transform(Matrix.Translation((a + b) / 2) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4())
	return bm


def cyl(r1, r2, h, z=0.0, seg=10, x=0.0, y=0.0):
	return cone(r1, r2, h, seg, Matrix.Translation((x, y, z)))


def prism(pts, x0, x1):
	"""Profil (y, z) étiré le long de x."""
	bm = bmesh.new()
	a = [bm.verts.new((x0, y, z)) for y, z in pts]
	b = [bm.verts.new((x1, y, z)) for y, z in pts]
	bm.faces.new(a)
	bm.faces.new(b)
	for i in range(len(pts)):
		j = (i + 1) % len(pts)
		bm.faces.new((a[i], a[j], b[j], b[i]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def cloth(x0, x1, z, drop, y=0.0, wave=0.05, seed=0):
	"""Linge pendu : une toile qui ondule, vue des deux côtés."""
	bm = bmesh.new()
	n = 4
	rows = []
	for i in range(n + 1):
		x = x0 + (x1 - x0) * i / n
		w = math.sin(i * 1.9 + seed) * wave
		rows.append([bm.verts.new((x, y, z)), bm.verts.new((x, y + w, z - drop * (1.0 + 0.04 * math.sin(i * 2.6 + seed))))])
	for i in range(n):
		bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
	dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
	bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
	return bm


def garment(b, rng, x, z, y=0.0):
	"""Un vêtement pendu : drap, serviette, chemise ou pantalon. Renvoie sa largeur."""
	col = lin(rng.choice(LINEN))
	kind = rng.randrange(4)
	seed = rng.random() * 6
	if kind == 0:
		b.add(cloth(x, x + 1.1, z, 1.15, y, 0.06, seed), "plain", solid(col))
		return 1.1
	if kind == 1:
		b.add(cloth(x, x + 0.5, z, 0.75, y, 0.04, seed), "plain", solid(col))
		return 0.5
	if kind == 2:
		b.add(cloth(x + 0.12, x + 0.55, z, 0.62, y, 0.03, seed), "plain", solid(col))
		b.add(cloth(x, x + 0.67, z, 0.24, y, 0.02, seed), "plain", solid(scale_col(col, 0.94)))
		return 0.67
	b.add(cloth(x, x + 0.2, z, 0.9, y, 0.02, seed), "plain", solid(col))
	b.add(cloth(x + 0.23, x + 0.43, z, 0.88, y, 0.02, seed + 1), "plain", solid(col))
	b.add(cloth(x, x + 0.43, z, 0.22, y, 0.02, seed), "plain", solid(col))
	return 0.43


def laundry(name, seed):
	"""Étendoir de jardin, 3 m entre les deux poteaux (étiré par le jeu)."""
	b = Builder(name, seed, smooth_angle=0.8)
	rng = random.Random(seed)
	for x in (-1.5, 1.5):
		b.add(tube((x, 0, 0), (x, 0, 1.95), 0.04, 6), "metal", solid(ZINC))
		b.add(tube((x, -0.35, 1.9), (x, 0.35, 1.9), 0.03, 5), "metal", solid(ZINC))
	for y in (-0.3, 0.3):
		b.add(tube((-1.5, y, 1.9), (1.5, y, 1.86), 0.012, 3), "plain", solid(WHITE))
		x = -1.35
		while x < 0.95:
			x += garment(b, rng, x, 1.87, y) + rng.uniform(0.05, 0.4)
	return b.finish()


def overhead(name, seed):
	"""Linge tendu en travers d'une ruelle, 4 m entre deux façades (étiré par le jeu)."""
	b = Builder(name, seed, smooth_angle=0.8)
	rng = random.Random(seed)
	pts = [Vector((-2 + 4 * k / 6, 0, -0.32 * (1 - ((k - 3) / 3) ** 2))) for k in range(7)]
	for k in range(6):
		b.add(tube(pts[k], pts[k + 1], 0.014, 3), "plain", solid(WHITE))
	x = -1.6
	while x < 1.2:
		sag = -0.32 * (1 - (x / 2.0) ** 2)
		x += garment(b, rng, x, sag - 0.01) + rng.uniform(0.08, 0.35)
	return b.finish()


def garland():
	"""Guirlande de fanions et d'ampoules en travers d'une ruelle, 4 m."""
	b = Builder("garland_0", 60, smooth_angle=0.8)
	pts = [Vector((-2 + 4 * k / 8, 0, -0.38 * (1 - ((k - 4) / 4) ** 2))) for k in range(9)]
	cols = ["#e0674c", "#f0c95a", "#4f8a7a", "#4f6f96"]
	for k in range(8):
		b.add(tube(pts[k], pts[k + 1], 0.012, 3), "plain", solid(IRON))
		m = (pts[k] + pts[k + 1]) / 2
		b.add(blob(0.065, 0, Matrix.Translation(m + Vector((0, 0, -0.08))), random.Random(k), 0.0), "lamp", solid(lin("#ffe2a8")))
		bm = bmesh.new()
		p = pts[k + 1]
		if k < 7:
			v = [bm.verts.new(p + Vector(q)) for q in ((-0.12, 0, 0), (0.12, 0, 0), (0, 0.03, -0.26))]
			bm.faces.new(v)
			bm.faces.new([bm.verts.new(q.co) for q in reversed(v)])
			b.add(bm, "plain", solid(lin(cols[k % 4])))
		else:
			bm.free()
	return b.finish()


def pool():
	"""Piscine de 1 × 1 (étirée par le jeu) : eau seulement ; la margelle est faite par le jeu."""
	b = Builder("pool_water_0", 61, flat=True)
	b.add(bx(-0.5, 0.5, -0.5, 0.5, -0.02, 0.0), "water", solid(lin("#3fc0dd")))
	return b.finish()


def pool_ladder():
	b = Builder("pool_ladder_0", 62, smooth_angle=0.9)
	for x in (-0.22, 0.22):
		b.add(tube((x, -0.25, 0.0), (x, -0.2, 0.55), 0.022, 5), "metal", solid(ZINC))
		b.add(tube((x, -0.2, 0.55), (x, 0.15, 0.55), 0.022, 5), "metal", solid(ZINC))
		b.add(tube((x, 0.15, 0.55), (x, 0.2, -0.1), 0.022, 5), "metal", solid(ZINC))
	return b.finish()


def lounger():
	"""Bain de soleil : cadre blanc, matelas teinté, dossier relevé (tête vers -y Blender)."""
	b = Builder("lounger_0", 63, smooth_angle=0.8)
	for x in (-0.27, 0.27):
		for y in (-0.6, 0.65):
			b.add(bx(x - 0.03, x + 0.03, y - 0.03, y + 0.03, 0, 0.28), "wood", solid(WOOD))
	b.add(soft(-0.33, 0.33, -0.35, 0.9, 0.28, 0.4, 0.03), "paint", ao(W, 0.2, 0.4, 0.85))
	bm = soft(-0.33, 0.33, -0.62, 0.0, -0.06, 0.06, 0.03)
	bm.transform(Matrix.Translation((0, -0.35, 0.34)) @ Matrix.Rotation(-0.7, 4, "X"))
	b.add(bm, "paint", solid(W))
	return b.finish()


def garden_table():
	"""Salon de jardin : table ronde et quatre chaises de métal teintées."""
	b = Builder("garden_table_0", 64, smooth_angle=0.8)
	b.add(cyl(0.5, 0.5, 0.05, 0.7, 14), "paint", solid(W))
	b.add(tube((0, 0, 0), (0, 0, 0.7), 0.04, 6), "metal", solid(IRON))
	b.add(cyl(0.28, 0.2, 0.05, 0, 10), "metal", solid(IRON))
	b.add(cyl(0.09, 0.06, 0.2, 0.75, 8, 0.1, 0.05), "plain", solid(lin("#8fb7d6")))
	for k in range(4):
		a = k * math.tau / 4 + 0.5
		m = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0.86, 0, 0))
		for part in (bx(-0.2, 0.2, -0.2, 0.2, 0.42, 0.47), bx(0.17, 0.21, -0.19, 0.19, 0.55, 0.9)):
			part.transform(m)
			b.add(part, "paint", solid(W))
		for x, y, h in ((-0.17, -0.17, 0.42), (-0.17, 0.17, 0.42), (0.19, -0.17, 0.9), (0.19, 0.17, 0.9)):
			leg = bx(x - 0.015, x + 0.015, y - 0.015, y + 0.015, 0, h)
			leg.transform(m)
			b.add(leg, "metal", solid(IRON))
	return b.finish()


def pot(name, seed, kind):
	"""Pot de terre cuite : citronnier, lavande, géranium ou agave."""
	b = Builder(name, seed, smooth_angle=0.9)
	rng = random.Random(seed)
	b.add(cyl(0.17, 0.25, 0.36, 0, 10), "plain", ao(TERRA, 0, 0.4, 0.75))
	b.add(cyl(0.28, 0.28, 0.07, 0.34, 10), "plain", solid(TERRA))
	b.add(cyl(0.22, 0.22, 0.02, 0.4, 8), "plain", solid(lin("#5d4430")))
	if kind == "lemon":
		b.add(tube((0, 0, 0.4), (0, 0, 0.95), 0.03, 5), "bark", solid(WOOD_DARK))
		b.add(blob(0.36, 1, Matrix.Translation((0, 0, 1.15)), rng, 0.2), "leaves", foliage_color(lin("#2f7a30"), lin("#7cc24a"), rng))
		for k in range(6):
			a = k * 1.05
			b.add(blob(0.05, 0, Matrix.Translation((math.cos(a) * 0.33, math.sin(a) * 0.33, 1.05 + 0.2 * math.sin(k * 2.0))), rng, 0.0), "flower", solid(lin("#f7cf33")))
	elif kind == "lavender":
		b.add(blob(0.25, 1, Matrix.Translation((0, 0, 0.5)) @ Matrix.Diagonal((1, 1, 0.8, 1)), rng, 0.25), "leaves", foliage_color(lin("#5d8a5a"), lin("#a8c08a"), rng))
		for k in range(10):
			a, r = rng.uniform(0, 6.28), rng.uniform(0.02, 0.2)
			p = Vector((math.cos(a) * r, math.sin(a) * r, 0.6))
			b.add(cone(0.035, 0.01, 0.26, 4, Matrix.Translation(p) @ Matrix.Rotation(r * 1.6, 4, Vector((-math.sin(a), math.cos(a), 0)))), "flower", solid(lin("#8a6fd0")))
	elif kind == "geranium":
		b.add(blob(0.27, 1, Matrix.Translation((0, 0, 0.55)), rng, 0.25), "leaves", foliage_color(lin("#2f7a30"), lin("#74b84a"), rng))
		for k in range(8):
			a = k * math.tau / 8
			z = 0.62 + 0.14 * (k % 2)
			r = 0.24 - 0.1 * (k % 2)
			b.add(blob(0.07, 0, Matrix.Translation((math.cos(a) * r, math.sin(a) * r, z)), rng, 0.0), "flower", solid(lin("#e23b4e")))
	else:
		for k in range(11):
			a = k * 2.4
			tilt = 0.25 + 0.75 * (k / 11)
			m = Matrix.Translation((0, 0, 0.4)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(tilt, 4, "Y")
			b.add(cone(0.055, 0.004, 0.55, 4, m), "leaves", solid(scale_col(lin("#6fa58a"), 0.8 + 0.04 * k)))
	return b.finish()


def shed():
	"""Cabanon de jardin en planches, 1,9 × 1,5 m, porte devant (-y)."""
	b = Builder("shed_0", 70, smooth_angle=0.6)
	b.add(bx(-0.95, 0.95, -0.7, 0.7, 0, 1.75), "wood", ao(lin("#a8794c"), 0, 1.8, 0.75))
	b.add(prism([(-0.7, 1.75), (0.7, 1.75), (0, 2.25)], -0.94, 0.94), "wood", solid(lin("#a8794c")))
	for s in (-1, 1):
		b.add(prism([(s * 0.9, 1.66), (0, 2.33), (0, 2.25), (s * 0.9, 1.58)][:: s], -1.08, 1.08), "plain", ao(lin("#7f8a6a"), 1.5, 2.3, 0.8))
	b.add(bx(-0.4, 0.4, -0.74, -0.69, 0.05, 1.6), "wood", solid(lin("#8a5a34")))
	for x in (-0.36, 0.36):
		b.add(bx(x - 0.03, x + 0.03, -0.77, -0.73, 0.05, 1.6), "wood", solid(WOOD_DARK))
	b.add(bx(0.55, 0.85, -0.74, -0.69, 0.95, 1.35), "glass", solid(lin("#5f7f96")))
	return b.finish()


def swing():
	"""Portique de jardin : deux balançoires."""
	b = Builder("swing_0", 71, smooth_angle=0.9)
	c = lin("#4f8a7a")
	for x in (-1.3, 1.3):
		for y in (-0.7, 0.7):
			b.add(tube((x, y, 0), (x, 0, 2.05), 0.045, 6), "metal", solid(c))
	b.add(tube((-1.4, 0, 2.05), (1.4, 0, 2.05), 0.05, 6), "metal", solid(c))
	for x0 in (-0.6, 0.6):
		for d in (-0.2, 0.2):
			b.add(tube((x0 + d, 0, 2.05), (x0 + d, 0, 0.5), 0.012, 3), "plain", solid(WHITE))
		b.add(soft(x0 - 0.24, x0 + 0.24, -0.1, 0.1, 0.46, 0.5, 0.015), "plain", solid(lin("#e0674c" if x0 < 0 else "#f0c95a")))
	return b.finish()


def veg_row(name, seed, kind):
	"""Un mètre de rang de potager : salades, tomates sur tuteurs, choux ou tournesols."""
	b = Builder(name, seed, smooth_angle=0.9)
	rng = random.Random(seed)
	b.add(prism([(-0.3, 0.0), (0.3, 0.0), (0.14, 0.14), (-0.14, 0.14)], -0.5, 0.5), "plain", ao(lin("#7a5636"), 0, 0.14, 0.75))
	for x in (-0.25, 0.25):
		if kind == "salad":
			for sx in (-0.12, 0.13):
				b.add(blob(0.14, 0, Matrix.Translation((x + sx, 0, 0.2)) @ Matrix.Diagonal((1, 1, 0.7, 1)), rng, 0.3), "leaves", foliage_color(lin("#5fae3a"), lin("#b8e06a"), rng))
		elif kind == "tomato":
			b.add(tube((x, 0, 0.1), (x, 0, 1.25), 0.015, 4), "wood", solid(WOOD))
			b.add(blob(0.24, 1, Matrix.Translation((x, 0, 0.68)) @ Matrix.Diagonal((0.85, 0.85, 1.7, 1)), rng, 0.3), "leaves", foliage_color(lin("#2f7a30"), lin("#74b84a"), rng))
			for k in range(4):
				a = k * 1.7 + x
				b.add(blob(0.055, 0, Matrix.Translation((x + math.cos(a) * 0.21, math.sin(a) * 0.21, 0.45 + k * 0.15)), rng, 0.0), "flower", solid(lin("#e2432e")))
		elif kind == "cabbage":
			b.add(blob(0.22, 1, Matrix.Translation((x, 0, 0.24)) @ Matrix.Diagonal((1, 1, 0.75, 1)), rng, 0.25), "leaves", foliage_color(lin("#5f8f6a"), lin("#a8cfa0"), rng))
		else:
			b.add(tube((x, 0, 0.1), (x, 0, 1.45), 0.022, 4), "leaves", solid(lin("#5a8f3a")))
			for z, s in ((0.5, 1), (0.8, -1), (1.05, 1)):
				b.add(blob(0.12, 0, Matrix.Translation((x + 0.1 * s, 0, z)) @ Matrix.Diagonal((1.2, 0.8, 0.25, 1)), rng, 0.1), "leaves", solid(lin("#5fae3a")))
			m = Matrix.Translation((x, -0.03, 1.5)) @ Matrix.Rotation(1.2, 4, "X")
			b.add(cone(0.2, 0.2, 0.03, 10, m), "flower", solid(lin("#f7cf33")))
			b.add(cone(0.1, 0.1, 0.06, 8, m), "flower", solid(lin("#6a4426")))
	return b.finish()


def vespa():
	"""Scooter italien garé sur sa béquille, avant vers +x : tablier, selle, phare."""
	b = Builder("vespa_0", 80, smooth_angle=0.7)
	for x in (-0.52, 0.55):
		m = Matrix.Translation((x, 0.06, 0.21)) @ Matrix.Rotation(math.pi / 2, 4, "X")
		b.add(cone(0.21, 0.21, 0.12, 12, m), "plain", solid(lin("#26282b")))
		b.add(cone(0.1, 0.1, 0.13, 8, m), "metal", solid(ZINC))
	body = blob(0.32, 1, Matrix.Translation((-0.4, 0, 0.5)) @ Matrix.Diagonal((1.35, 0.72, 0.8, 1)), random.Random(1), 0.0)
	b.add(body, "paint", ao(W, 0.2, 0.7, 0.7))
	b.add(soft(-0.2, 0.36, -0.16, 0.16, 0.24, 0.3, 0.02), "paint", solid(scale_col(W, 0.85)))
	bm = soft(-0.03, 0.03, -0.24, 0.24, 0.0, 0.66, 0.02)
	bm.transform(Matrix.Translation((0.38, 0, 0.26)) @ Matrix.Rotation(-0.22, 4, "Y"))
	b.add(bm, "paint", solid(W))
	b.add(blob(0.2, 1, Matrix.Translation((0.57, 0, 0.36)) @ Matrix.Diagonal((1.2, 0.55, 0.6, 1)), random.Random(2), 0.0), "paint", solid(W))
	b.add(soft(-0.68, -0.02, -0.13, 0.13, 0.74, 0.84, 0.04), "plain", solid(lin("#5a3a28")))
	b.add(tube((0.5, 0, 0.4), (0.3, 0, 1.02), 0.035, 6), "metal", solid(ZINC))
	b.add(tube((0.28, -0.3, 1.02), (0.28, 0.3, 1.02), 0.024, 6), "plain", solid(lin("#26282b")))
	b.add(blob(0.1, 1, Matrix.Translation((0.34, 0, 0.98)), random.Random(3), 0.0), "paint", solid(W))
	b.add(blob(0.065, 0, Matrix.Translation((0.41, 0, 0.98)), random.Random(4), 0.0), "plain", solid(lin("#fff2c8")))
	for y in (-0.25, 0.25):
		b.add(tube((0.28, y, 1.02), (0.24, y * 1.15, 1.2), 0.01, 3), "metal", solid(ZINC))
		b.add(cone(0.055, 0.055, 0.02, 8, Matrix.Translation((0.24, y * 1.15, 1.2)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "metal", solid(ZINC))
	return b.finish()


def pallets():
	"""Pile de palettes, sacs et cartons."""
	b = Builder("pallets_0", 81, smooth_angle=0.7)
	for k in range(4):
		z = k * 0.15
		c = scale_col(lin("#c49a62"), 0.85 + 0.05 * (k % 3))
		dx = 0.03 * math.sin(k * 2.3)
		for y in (-0.42, -0.14, 0.14, 0.42):
			b.add(bx(-0.6 + dx, 0.6 + dx, y - 0.09, y + 0.09, z + 0.1, z + 0.13), "wood", solid(c))
		for x in (-0.52, 0.0, 0.52):
			b.add(bx(x - 0.06 + dx, x + 0.06 + dx, -0.48, 0.48, z, z + 0.1), "wood", solid(scale_col(c, 0.75)))
	b.add(soft(-0.5, 0.05, -0.42, 0.1, 0.6, 1.05, 0.02), "plain", ao(lin("#c79a66"), 0.6, 1.05, 0.85))
	b.add(soft(0.1, 0.52, -0.35, 0.2, 0.6, 0.92, 0.02), "plain", ao(lin("#b98a58"), 0.6, 0.95, 0.85))
	b.add(soft(-0.42, -0.02, -0.36, 0.0, 1.05, 1.32, 0.02), "plain", solid(lin("#d0a672")))
	return b.finish()


def drums():
	"""Quatre fûts, dont un couché."""
	b = Builder("drums_0", 82, smooth_angle=0.7)
	for x, y, c in ((-0.42, -0.2, "#4f6f96"), (0.22, -0.32, "#c9603f"), (-0.1, 0.36, "#4f6f96")):
		col = lin(c)
		b.add(cyl(0.29, 0.29, 0.88, 0, 12, x, y), "plain", ao(col, 0, 0.9, 0.7))
		for z in (0.28, 0.58):
			b.add(cyl(0.305, 0.305, 0.035, z, 12, x, y), "plain", solid(scale_col(col, 0.85)))
		b.add(cyl(0.25, 0.25, 0.012, 0.875, 10, x, y), "plain", solid(scale_col(col, 0.7)))
	b.add(cone(0.29, 0.29, 0.86, 12, Matrix.Translation((0.62, 0.1, 0.29)) @ Matrix.Rotation(-math.pi / 2, 4, "X")), "plain", ao(lin("#8a8f5a"), 0, 0.6, 0.7))
	return b.finish()


def rock(name, seed):
	b = Builder(name, seed, smooth_angle=0.5)
	rng = random.Random(seed)
	c = lin("#cfc4b0")
	b.add(blob(0.8, 1, Matrix.Translation((0, 0, 0.22)) @ Matrix.Diagonal((1.2, 0.9, 0.75, 1)), rng, 0.55), "stone", ao(c, -0.2, 0.9, 0.65))
	b.add(blob(0.4, 1, Matrix.Translation((0.85, 0.35, 0.1)), rng, 0.5), "stone", ao(c, -0.1, 0.5, 0.65))
	return b.finish()


# ————————————————————— Toits —————————————————————

def dormer():
	"""Lucarne à fronton pour toit mansardé : fenêtre devant (-y), le corps part vers l'arrière."""
	b = Builder("dormer_0", 90, flat=True)
	b.add(bx(-0.62, 0.62, 0.0, 1.5, 0, 1.55), "stone", ao(W, 0, 1.5, 0.88))
	b.add(prism([(-0.12, 1.55), (1.6, 1.55), (1.6, 1.62), (-0.12, 1.62)], -0.74, 0.74), "stone", solid(W))
	bm = bmesh.new()
	f = [bm.verts.new(p) for p in ((-0.76, -0.14, 1.62), (0.76, -0.14, 1.62), (0, -0.14, 2.05))]
	k = [bm.verts.new((v.co.x, 1.7, v.co.z)) for v in f]
	bm.faces.new(f)
	for i in range(3):
		j = (i + 1) % 3
		bm.faces.new((f[i], f[j], k[j], k[i]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "metal", solid(lin("#6f7b84")))
	b.add(bx(-0.42, 0.42, -0.04, 0.02, 0.18, 1.42), "joinery", solid(lin("#efeae0")))
	for x in (-0.19, 0.19):
		for z in (0.52, 1.08):
			b.add(bx(x - 0.15, x + 0.15, -0.055, 0.0, z - 0.25, z + 0.25), "glass", solid(lin("#5f7f96")))
	return b.finish()


def skylight():
	"""Fenêtre de toit (posée à plat, le jeu l'incline) : un vrai caisson, plus haut que les tuiles rondes
	(vingt-cinq centimètres), solin de zinc, cadre de bois et ciel dans la vitre à deux carreaux."""
	b = Builder("skylight_0", 91, flat=True)
	b.add(bx(-0.62, 0.62, -0.8, 0.8, 0, 0.27), "metal", solid(lin("#8f979c")))
	b.add(bx(-0.5, 0.5, -0.68, 0.68, 0.27, 0.36), "joinery", solid(lin("#efe6d4")))
	for z0, z1, tone in ((-0.58, -0.03, "#a9cfe0"), (0.03, 0.58, "#7fb0c9")):
		b.add(bx(-0.4, 0.4, z0, z1, 0.35, 0.375), "glass", solid(lin(tone)))
	return b.finish()


def antenna():
	"""Antenne râteau de télévision."""
	b = Builder("antenna_0", 92, smooth_angle=0.8)
	b.add(tube((0, 0, 0), (0, 0, 2.1), 0.022, 4), "metal", solid(ZINC))
	b.add(tube((-0.5, 0, 1.95), (0.55, 0, 1.95), 0.014, 3), "metal", solid(ZINC))
	for k in range(6):
		x = -0.45 + k * 0.19
		h = 0.34 - k * 0.03
		b.add(tube((x, -h, 1.95), (x, h, 1.95), 0.01, 3), "metal", solid(ZINC))
	return b.finish()


def dish():
	"""Parabole fixée au mur ou au toit, tournée vers -y."""
	b = Builder("dish_0", 93, smooth_angle=0.9)
	b.add(tube((0, 0.0, 0.0), (0, 0.0, 0.5), 0.025, 5), "metal", solid(ZINC))
	m = Matrix.Translation((0, -0.05, 0.55)) @ Matrix.Rotation(math.pi / 2 - 0.4, 4, "X")
	b.add(cone(0.1, 0.42, 0.12, 14, m), "plain", solid(lin("#dcdad4")))
	b.add(tube((0, -0.1, 0.35), (0, -0.55, 0.72), 0.012, 3), "metal", solid(IRON))
	b.add(bx(-0.05, 0.05, -0.6, -0.5, 0.68, 0.78), "plain", solid(IRON))
	return b.finish()


def pergola():
	"""Pergola de toit-terrasse, 3 × 2,4 m : canisses, table basse, deux banquettes, plante."""
	b = Builder("pergola_0", 94, smooth_angle=0.7)
	for x in (-1.45, 1.45):
		for y in (-1.1, 1.1):
			b.add(bx(x - 0.05, x + 0.05, y - 0.05, y + 0.05, 0, 2.25), "wood", solid(WOOD))
		b.add(bx(x - 0.05, x + 0.05, -1.25, 1.25, 2.2, 2.32), "wood", solid(WOOD))
	for k in range(9):
		x = -1.5 + k * 0.375
		b.add(bx(x - 0.12, x + 0.12, -1.25, 1.25, 2.32, 2.36), "wood", solid(lin("#d8b478" if k % 2 else "#c9a266")))
	b.add(soft(-1.2, 1.2, 0.55, 1.05, 0, 0.42, 0.05), "paint", ao(W, 0, 0.4, 0.8))
	b.add(soft(-1.2, 1.2, 0.95, 1.12, 0.4, 0.8, 0.05), "paint", solid(W))
	b.add(soft(-0.45, 0.45, -0.35, 0.15, 0.28, 0.34, 0.02), "wood", solid(WOOD_DARK))
	return b.finish()


def tank():
	"""Citerne de toit sur ses pieds."""
	b = Builder("tank_0", 95, smooth_angle=0.7)
	for x in (-0.4, 0.4):
		for y in (-0.4, 0.4):
			b.add(bx(x - 0.04, x + 0.04, y - 0.04, y + 0.04, 0, 0.5), "metal", solid(IRON))
	b.add(cyl(0.6, 0.6, 1.1, 0.5, 14), "plain", ao(lin("#b9bdbb"), 0.5, 1.6, 0.8))
	b.add(cyl(0.62, 0.1, 0.25, 1.6, 14), "plain", solid(lin("#a3a8a6")))
	return b.finish()


def vent():
	"""Extracteur d'air de toiture d'atelier."""
	b = Builder("vent_0", 96, smooth_angle=0.7)
	b.add(cyl(0.28, 0.24, 0.6, 0, 10), "metal", solid(ZINC))
	b.add(cyl(0.42, 0.42, 0.3, 0.6, 12), "metal", ao(ZINC, 0.5, 0.95, 0.75))
	b.add(cyl(0.44, 0.08, 0.2, 0.9, 12), "metal", solid(ZINC))
	return b.finish()


# ————————————————————— Rue —————————————————————

def newsstand():
	"""Kiosque à journaux à pans coupés, vert sombre, comptoir devant (-y), auvent, revues."""
	b = Builder("newsstand_0", 100, smooth_angle=0.7)
	green = lin("#2f5a48")
	b.add(cone(1.45, 1.45, 2.3, 8, Matrix.Rotation(math.pi / 8, 4, "Z")), "plain", ao(green, 0, 2.3, 0.75))
	b.add(cone(1.62, 1.62, 0.16, 8, Matrix.Translation((0, 0, 2.3)) @ Matrix.Rotation(math.pi / 8, 4, "Z")), "plain", solid(lin("#d8b45a")))
	b.add(cone(1.6, 0.35, 0.55, 8, Matrix.Translation((0, 0, 2.46)) @ Matrix.Rotation(math.pi / 8, 4, "Z")), "plain", solid(green))
	b.add(blob(0.2, 1, Matrix.Translation((0, 0, 3.1)), random.Random(1), 0.0), "plain", solid(lin("#d8b45a")))
	b.add(bx(-0.62, 0.62, -1.38, -1.3, 1.05, 2.05), "lamp", solid(lin("#ffe9b8")))
	b.add(soft(-0.75, 0.75, -1.75, -1.25, 0.9, 1.02, 0.03), "wood", solid(WOOD))
	rng = random.Random(4)
	for r in range(2):
		for k in range(5):
			c = lin(rng.choice(["#e0674c", "#f0c95a", "#4f6f96", "#f4f1e8", "#4f8a7a", "#d98fa6"]))
			b.add(bx(-0.68 + k * 0.28, -0.44 + k * 0.28, -1.72 + r * 0.22, -1.54 + r * 0.22, 1.02, 1.05), "plain", solid(c))
	for s in (-1, 1):
		for r in range(3):
			for k in range(2):
				c = lin(rng.choice(["#e0674c", "#f0c95a", "#4f6f96", "#f4f1e8", "#4f8a7a"]))
				p = bx(-0.24, -0.02, -0.03, 0.03, 0, 0.3)
				p.transform(Matrix.Rotation(s * math.pi / 4, 4, "Z") @ Matrix.Translation((0.13 if k else -0.1 + 0.0, -1.37, 0.8 + r * 0.42)) @ Matrix.Translation((0.05, 0, 0)))
				b.add(p, "plain", solid(c))
	b.add(prism([(-1.35, 2.2), (-2.05, 1.98), (-2.05, 2.02), (-1.35, 2.26)], -0.95, 0.95), "plain", solid(lin("#e8dfc8")))
	return b.finish()


def morris():
	"""Colonne d'affichage : fût couvert d'affiches, chapeau à bulbe."""
	b = Builder("morris_0", 101, smooth_angle=0.7)
	green = lin("#2f5a48")
	b.add(cyl(0.72, 0.68, 0.45, 0, 16), "plain", ao(green, 0, 0.5, 0.75))
	b.add(cyl(0.6, 0.6, 2.1, 0.45, 16), "plain", solid(lin("#e8dfc8")))
	rng = random.Random(9)
	cols = ["#e0674c", "#4f6f96", "#f0c95a", "#4f8a7a", "#d98fa6", "#6a5f8e"]
	for k in range(6):
		a0 = k * math.tau / 6 + 0.06
		z0 = 0.6 + 0.12 * (k % 2)
		bm = bmesh.new()
		row = []
		for j in range(4):
			a = a0 + (math.tau / 6 - 0.12) * j / 3
			row.append((bm.verts.new((math.cos(a) * 0.625, math.sin(a) * 0.625, z0)), bm.verts.new((math.cos(a) * 0.625, math.sin(a) * 0.625, z0 + 1.55))))
		for j in range(3):
			bm.faces.new((row[j][0], row[j + 1][0], row[j + 1][1], row[j][1]))
		c = lin(cols[k])
		b.add(bm, "plain", lambda co, n, c=c, z0=z0: scale_col(c, 1.0 if co.z > z0 + 0.8 else 0.8))
		m = a0 + math.tau / 12 - 0.06
		b.add(blob(0.2, 1, Matrix.Translation((math.cos(m) * 0.62, math.sin(m) * 0.62, z0 + 0.95)) @ Matrix.Rotation(m, 4, "Z") @ Matrix.Diagonal((0.15, 1, 1, 1)), rng, 0.2), "plain", solid(lin("#f4f1e8")))
	b.add(cyl(0.78, 0.78, 0.14, 2.55, 16), "plain", solid(green))
	b.add(cyl(0.74, 0.3, 0.42, 2.69, 16), "plain", solid(green))
	b.add(blob(0.3, 1, Matrix.Translation((0, 0, 3.15)) @ Matrix.Diagonal((1, 1, 1.1, 1)), random.Random(2), 0.0), "plain", solid(green))
	b.add(cone(0.07, 0.01, 0.35, 6, Matrix.Translation((0, 0, 3.42))), "plain", solid(lin("#d8b45a")))
	return b.finish()


def glass_bin():
	"""Colonne de tri : cloche teintée à deux trous."""
	b = Builder("recycling_0", 102, smooth_angle=0.7)
	b.add(cyl(0.62, 0.66, 1.05, 0.06, 12), "paint", ao(W, 0, 1.1, 0.7))
	b.add(cyl(0.66, 0.3, 0.45, 1.11, 12), "paint", solid(W))
	b.add(cyl(0.68, 0.68, 0.06, 1.08, 12), "plain", solid(lin("#e8e6df")))
	for s in (-1, 1):
		b.add(cone(0.13, 0.13, 0.06, 8, Matrix.Translation((0, s * 0.5, 1.3)) @ Matrix.Rotation(s * (math.pi / 2 - 0.6), 4, "X")), "plain", solid(lin("#1f2224")))
	return b.finish()


def bike_rack():
	"""Trois arceaux et un vélo stylisé n'en font pas un véhicule : seulement les arceaux."""
	b = Builder("bike_rack_0", 103, smooth_angle=0.9)
	for x in (-0.8, 0.0, 0.8):
		pts = [Vector((x, -0.4, 0)), Vector((x, -0.4, 0.65)), Vector((x, -0.22, 0.82)), Vector((x, 0.22, 0.82)), Vector((x, 0.4, 0.65)), Vector((x, 0.4, 0))]
		for k in range(5):
			b.add(tube(pts[k], pts[k + 1], 0.03, 5), "metal", solid(ZINC))
	return b.finish()


def tub():
	"""Grand bac de rue en bois avec olivier taillé en boule et lavandes."""
	b = Builder("tub_0", 104, smooth_angle=0.7)
	rng = random.Random(12)
	b.add(soft(-0.55, 0.55, -0.55, 0.55, 0.05, 0.68, 0.04), "wood", ao(lin("#9c6a3c"), 0, 0.7, 0.72))
	for z in (0.2, 0.5):
		b.add(bx(-0.57, 0.57, -0.57, 0.57, z, z + 0.05), "metal", solid(IRON))
	b.add(bx(-0.48, 0.48, -0.48, 0.48, 0.64, 0.69), "plain", solid(lin("#5d4430")))
	b.add(tube((0, 0, 0.65), (0.03, 0, 1.45), 0.05, 6), "bark", solid(lin("#8a7a64")))
	b.add(blob(0.55, 2, Matrix.Translation((0.03, 0, 1.85)), rng, 0.2), "leaves", foliage_color(lin("#4f7a4a"), lin("#a5bf7f"), rng))
	for k in range(6):
		a = k * math.tau / 6
		b.add(blob(0.15, 0, Matrix.Translation((math.cos(a) * 0.36, math.sin(a) * 0.36, 0.76)), rng, 0.2), "leaves", foliage_color(lin("#6a8f6a"), lin("#b0a0e0"), rng))
	return b.finish()


def shelter():
	"""Abribus vitré, 3 m : dos vers +y, banc, plan lumineux, panneau d'arrêt."""
	b = Builder("shelter_0", 105, flat=True)
	for x in (-1.5, 1.5):
		for y in (-0.55, 0.45):
			b.add(bx(x - 0.04, x + 0.04, y - 0.04, y + 0.04, 0, 2.35), "metal", solid(IRON))
	b.add(bx(-1.72, 1.72, -0.85, 0.62, 2.35, 2.47), "metal", ao(lin("#4a5560"), 2.3, 2.5, 0.85))
	for x0, x1 in ((-1.44, -0.03), (0.03, 0.75)):
		b.add(bx(x0, x1, 0.43, 0.46, 0.3, 2.2), "plain", solid(lin("#a9c3cf")))
	b.add(bx(0.8, 1.44, 0.38, 0.5, 0.35, 2.15), "metal", solid(IRON))
	b.add(bx(0.86, 1.38, 0.36, 0.385, 0.45, 2.05), "lamp", solid(lin("#f5e6c2")))
	b.add(bx(0.92, 1.32, 0.35, 0.37, 1.1, 1.95), "plain", solid(lin("#e0674c")))
	b.add(bx(-1.3, 0.6, 0.02, 0.38, 0.44, 0.5), "wood", solid(WOOD))
	for x in (-1.0, 0.3):
		b.add(bx(x - 0.03, x + 0.03, 0.1, 0.34, 0, 0.44), "metal", solid(IRON))
	b.add(bx(1.97, 2.03, -0.33, -0.27, 0, 2.7), "metal", solid(IRON))
	b.add(bx(1.72, 2.28, -0.34, -0.26, 2.2, 2.75), "plain", solid(lin("#f0c95a")))
	b.add(bx(1.8, 2.2, -0.36, -0.24, 2.32, 2.52), "plain", solid(lin("#2f4a66")))
	return b.finish()


def market_stall(name, seed, goods):
	"""Étal de marché : tréteaux, bâche à deux pentes teintée, cageots de fruits, de fleurs ou de fromages."""
	b = Builder(name, seed, smooth_angle=0.7)
	rng = random.Random(seed)
	for x in (-1.25, 1.25):
		for y in (-0.85, 0.85):
			b.add(tube((x, y, 0), (x, y, 2.15), 0.03, 5), "metal", solid(WHITE))
	n = 6
	for k in range(n):
		x0, x1 = -1.45 + 2.9 * k / n, -1.45 + 2.9 * (k + 1) / n
		mat = "paint" if k % 2 == 0 else "white"
		for s in (-1, 1):
			b.add(prism([(0, 2.62), (s * 1.12, 2.16), (s * 1.12, 2.12), (0, 2.57)][:: s], x0, x1), mat, solid(W))
			b.add(bx(x0, x1, s * 1.12 - 0.015, s * 1.12 + 0.015, 1.9, 2.16), mat, solid(W))
	bm = bx(-1.2, 1.2, -0.6, 0.6, 0.72, 0.8)
	b.add(bm, "wood", solid(WOOD))
	b.add(bx(-1.18, 1.18, -0.58, 0.58, 0.12, 0.72), "white", ao(lin("#e9e2d0"), 0.1, 0.8, 0.7))
	cols = {"fruit": ["#e2432e", "#f7a531", "#7cc24a", "#f7cf33", "#8a3f6a", "#c9d44a"], "flower": ["#e23b4e", "#f7cf33", "#f6f2ea", "#9a6fe0", "#f2763f", "#e88fb0"],
		"cheese": ["#f3dc8f", "#efe6cc", "#d8a24a", "#f1e2b0", "#c98a4a", "#efe6cc"]}[goods]
	for i in range(6):
		cx = -1.0 + (i % 3) * 0.8
		cy = -0.3 if i < 3 else 0.3
		c = lin(cols[i])
		if goods == "flower":
			b.add(cyl(0.14, 0.17, 0.3, 0.8, 8, cx, cy), "metal", solid(ZINC))
			for k in range(6):
				a = k * 1.05
				b.add(blob(0.1, 0, Matrix.Translation((cx + math.cos(a) * 0.15, cy + math.sin(a) * 0.15, 1.22 + 0.06 * (k % 3))), rng, 0.1), "flower", solid(c))
			b.add(blob(0.16, 0, Matrix.Translation((cx, cy, 1.12)), rng, 0.1), "leaves", solid(lin("#3f8f37")))
			continue
		b.add(bx(cx - 0.33, cx + 0.33, cy - 0.25, cy + 0.25, 0.8, 0.92), "wood", solid(lin("#d3a970")))
		if goods == "cheese":
			for k in range(3):
				b.add(cyl(0.13, 0.13, 0.12, 0.92, 9, cx - 0.2 + k * 0.2, cy + 0.06 * (-1) ** k), "plain", solid(scale_col(c, 0.92 + 0.05 * k)))
			continue
		for k in range(8):
			b.add(blob(0.085, 0, Matrix.Translation((cx - 0.23 + (k % 4) * 0.155, cy - 0.1 + (k // 4) * 0.2, 0.97 + rng.uniform(0, 0.03))), rng, 0.0), "plain", solid(scale_col(c, rng.uniform(0.88, 1.08))))
	return b.finish()


def hedgerow(name, seed):
	"""Un mètre de haie de jardin (1 m de haut, étirée par le jeu), dessus bosselé."""
	b = Builder(name, seed, smooth_angle=1.2)
	rng = random.Random(seed)
	bm = bmesh.new()
	prof = [(-0.3, 0.0), (-0.36, 0.45), (-0.3, 0.88), (0.0, 1.0), (0.3, 0.88), (0.36, 0.45), (0.3, 0.0)]
	n = 3
	rows = []
	for i in range(n + 1):
		x = -0.52 + 1.04 * i / n
		j = 0.0 if i in (0, n) else 0.07
		rows.append([bm.verts.new((x, y * (1 + rng.uniform(-j, j) * 2), z * (1 + rng.uniform(-j, j)))) for y, z in prof])
	for i in range(n):
		for k in range(len(prof) - 1):
			bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1]))
	bm.faces.new(rows[0])
	bm.faces.new(rows[n])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	base, light = lin("#3f7f34"), lin("#7fb84c")
	b.add(bm, "leaves", lambda co, n: [base[i] * (0.6 + 0.4 * min(1, co.z)) + (light[i] - base[i]) * max(0.0, n.z) * 0.8 for i in range(3)])
	return b.finish()


def gate():
	"""Portillon en fer, 1,5 m."""
	b = Builder("garden_gate_0", 110, flat=True)
	for x in (-0.8, 0.8):
		b.add(bx(x - 0.16, x + 0.16, -0.16, 0.16, 0, 1.5), "stone", ao(STONE, 0, 1.5, 0.8))
		b.add(bx(x - 0.2, x + 0.2, -0.2, 0.2, 1.5, 1.6), "stone", solid(STONE))
	b.add(bx(-0.64, 0.64, -0.02, 0.02, 0.14, 0.2), "metal", solid(IRON))
	b.add(bx(-0.64, 0.64, -0.02, 0.02, 1.1, 1.16), "metal", solid(IRON))
	for k in range(9):
		x = -0.6 + k * 0.15
		b.add(bx(x - 0.012, x + 0.012, -0.012, 0.012, 0.14, 1.28), "metal", solid(IRON))
	return b.finish()


# ————————————————————— Oiseaux —————————————————————

def bird(name, seed, body, wing, beak, size):
	"""Oiseau posé (bec vers -y Blender) : corps, tête, queue, pattes, ailes repliées."""
	b = Builder(name, seed, smooth_angle=0.9)
	r = random.Random(seed)
	b.add(blob(0.12 * size, 1, Matrix.Translation((0, 0.01, 0.15 * size)) @ Matrix.Diagonal((0.8, 1.35, 0.85, 1)), r, 0.0), "plain", ao(body, 0.05 * size, 0.24 * size, 0.75))
	b.add(blob(0.07 * size, 1, Matrix.Translation((0, -0.15 * size, 0.27 * size)), r, 0.0), "plain", solid(body))
	b.add(cone(0.025 * size, 0.002, 0.08 * size, 4, Matrix.Translation((0, -0.2 * size, 0.265 * size)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(beak))
	for s in (-1, 1):
		b.add(blob(0.1 * size, 0, Matrix.Translation((s * 0.075 * size, 0.05 * size, 0.17 * size)) @ Matrix.Diagonal((0.35, 1.5, 0.65, 1)), r, 0.0), "plain", solid(wing))
		b.add(tube((s * 0.035 * size, 0, 0), (s * 0.035 * size, 0, 0.08 * size), 0.008 * size, 3), "plain", solid(beak))
	b.add(bx(-0.04 * size, 0.04 * size, 0.12 * size, 0.27 * size, 0.13 * size, 0.155 * size), "plain", solid(wing))
	return b.finish()


def bird_wing(name, seed, wing, size):
	"""Aile ouverte (côté +x, charnière en 0) ; l'autre est son reflet."""
	b = Builder(name, seed, flat=True)
	bm = bmesh.new()
	v = [bm.verts.new(Vector(p) * size) for p in ((0, -0.09, 0), (0.2, -0.12, 0.02), (0.46, 0.02, 0), (0.2, 0.08, 0.0), (0, 0.11, 0))]
	bm.faces.new(v)
	bm.faces.new([bm.verts.new(q.co) for q in reversed(v)])
	b.add(bm, "plain", lambda co, n: scale_col(wing, 0.6 if co.x > 0.38 * size else 1.0))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	laundry("laundry_0", 50)
	laundry("laundry_1", 51)
	overhead("overhead_0", 52)
	overhead("overhead_1", 53)
	overhead("overhead_2", 54)
	garland()
	pool()
	pool_ladder()
	lounger()
	garden_table()
	pot("pot_0", 65, "lemon")
	pot("pot_1", 66, "lavender")
	pot("pot_2", 67, "geranium")
	pot("pot_3", 68, "agave")
	shed()
	swing()
	veg_row("veg_0", 72, "salad")
	veg_row("veg_1", 73, "tomato")
	veg_row("veg_2", 74, "cabbage")
	veg_row("veg_3", 75, "sunflower")
	vespa()
	pallets()
	drums()
	rock("rock_0", 83)
	rock("rock_1", 84)
	dormer()
	skylight()
	antenna()
	dish()
	pergola()
	tank()
	vent()
	newsstand()
	morris()
	glass_bin()
	bike_rack()
	tub()
	shelter()
	market_stall("stall_0", 106, "fruit")
	market_stall("stall_1", 107, "flower")
	market_stall("stall_2", 108, "cheese")
	gate()
	hedgerow("hedgerow_0", 111)
	hedgerow("hedgerow_1", 112)
	bird("pigeon_0", 120, lin("#8f979f"), lin("#6f7780"), lin("#d98a5a"), 1.0)
	bird("gull_0", 121, lin("#f4f3ee"), lin("#b9c2c8"), lin("#f0b23a"), 1.7)
	bird_wing("pigeon_wing_0", 122, lin("#7f8890"), 0.75)
	bird_wing("gull_wing_0", 123, lin("#c9d0d4"), 1.5)
	for ob in bpy.context.scene.objects:
		print(ob.name, sum(len(p.vertices) - 2 for p in ob.data.polygons), "triangles")
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")


if __name__ == "__main__":
	main()
