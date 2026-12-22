# La campagne de Port-Mirabelle (étape 23), modelée dans Blender par script : cultures en rangs,
# arbres légers (plantés par milliers), bâtiments de ferme, tracteur, animaux.
# Lancer : tools/blender/build.sh  (ou : python rural.py <sortie.glb> avec le module bpy)
#
# Mêmes règles que city.py : origine au sol, z vers le haut, le devant (Blender -y) regarde vers +z dans
# Godot. Les rangs de culture s'étirent le long de x. Véhicules et animaux : avant en +x.
# Très peu de triangles pour ce qui est répété (cultures, arbres).
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix, noise

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, mix, scale_col, Builder, solid, cone, blob, crown, foliage_color, bark_color, trunk, branch  # noqa: E402
from city import bx, soft, tube, cyl, prism, ao  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "rural_kit.glb"
W = lin("#ffffff")
WHITE = lin("#f4f1e8")
IRON = lin("#3b4248")
DARK = lin("#2b2d30")
RUBBER = lin("#26272a")
ZINC = lin("#9aa4a8")
STONE = lin("#dcc9a2")
STONE_D = lin("#b8a37c")
WOOD = lin("#a8743f")
WOOD_DARK = lin("#74492a")
WOOD_GREY = lin("#9a8a74")
TERRA = lin("#c8703f")
STRAW = lin("#e8c65a")
STRAW_D = lin("#b98f32")
RED = lin("#b8402e")
GLASS = lin("#bfe0dc")


def dome(radius, height, lobes, xf, rng, lobe=0.16, sink=0.4, seg=12, rings=5):
	"""Comme plants.tier, avec trois fois moins de triangles (arbres plantés par milliers)."""
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
	phase = rng.uniform(0, math.tau)
	for v in bm.verts:
		d = v.co.normalized()
		th = math.atan2(d.y, d.x)
		belt = max(0.0, 1.0 - abs(d.z + 0.15) * 1.4)
		m = 1.0 + lobe * belt * (0.5 + 0.5 * math.cos(lobes * th + phase)) ** 1.4 + rng.uniform(-0.05, 0.05)
		z = d.z * (height / radius)
		v.co = Vector((d.x * m, d.y * m, z * (sink if z < 0 else 1.0))) * radius
	bm.transform(xf)
	return bm


def canopy(b, top, tiers, base, light, lobes=6, seg=12):
	r = b.rng
	zmax = max(z + h for z, rad, h in tiers)
	crown(top + Vector((0, 0, zmax * 0.45)), max(rad for z, rad, h in tiers) * 1.25)
	for i, (z, rad, h) in enumerate(tiers):
		c = top + Vector((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12), z))
		b.add(dome(rad, h, max(4, lobes - i), Matrix.Translation(c) @ Matrix.Rotation(r.uniform(0, 6.3), 4, "Z"), r, seg=seg),
			"leaves", foliage_color(base, light, r))


# ————————————————————— Arbres légers —————————————————————

def r_plane(name, seed):
	b = Builder(name, seed)
	r = b.rng
	col = bark_color(lin("#8f8a78"), lin("#cfc8ae"))
	top = trunk(b, 3.0, 0.27, 0.18, Vector((r.uniform(-0.03, 0.03), r.uniform(-0.03, 0.03))), 6, col)
	canopy(b, top, [(0.8, 2.3, 1.35), (2.0, 1.65, 1.15), (2.9, 0.9, 0.75)], lin("#2c6a28"), lin("#a2d45a"), 7, 12)
	return b.finish()


def r_oak(name, seed):
	"""Chêne vert ou blanc : trapu, houppier large, vert profond."""
	b = Builder(name, seed)
	r = b.rng
	col = bark_color(lin("#4f4336"), lin("#7d6c56"))
	top = trunk(b, r.uniform(1.5, 1.9), 0.26, 0.17, Vector((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12))), 6, col)
	base, light = lin("#2b5526"), lin("#83ad46")
	crown(top + Vector((0, 0, 0.8)), 2.4)
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.4, 0.4)
		end = top + Vector((math.cos(a) * 1.0, math.sin(a) * 1.0, r.uniform(0.35, 0.7)))
		b.add(dome(r.uniform(1.15, 1.35), 1.0, 5, Matrix.Translation(end), r, seg=10), "leaves", foliage_color(base, light, r))
	b.add(dome(1.25, 1.05, 5, Matrix.Translation(top + Vector((0, 0, 1.35))), r, seg=10), "leaves", foliage_color(base, light, r))
	return b.finish()


def r_pine(name, seed):
	b = Builder(name, seed)
	r = b.rng
	top = trunk(b, r.uniform(3.6, 4.8), 0.21, 0.12, Vector((r.uniform(-0.14, 0.14), r.uniform(-0.14, 0.14))), 6, bark_color(lin("#7a3f28"), lin("#b0663e")))
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.3, 0.3)
		branch(b, top - Vector((0, 0, 0.4)), top + Vector((math.cos(a) * 1.1, math.sin(a) * 1.1, 0.45)), 0.08, 0.05, solid(lin("#8a4a2c")))
	canopy(b, top, [(0.4, 2.45, 0.9), (1.1, 1.5, 0.8)], lin("#245a28"), lin("#86c24c"), 8, 14)
	return b.finish()


def r_olive(name, seed):
	b = Builder(name, seed)
	r = b.rng
	col = bark_color(lin("#5e5446"), lin("#958a78"))
	top = trunk(b, r.uniform(1.0, 1.3), 0.25, 0.15, Vector((r.uniform(-0.2, 0.2), r.uniform(-0.2, 0.2))), 6, col)
	base, light = lin("#4d7040"), lin("#bfd39a")
	crown(top + Vector((0, 0, 0.6)), 1.9)
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.4, 0.4)
		end = top + Vector((math.cos(a) * 0.72, math.sin(a) * 0.72, r.uniform(0.4, 0.7)))
		branch(b, top - Vector((0, 0, 0.2)), end, 0.09, 0.05, col)
		b.add(dome(r.uniform(0.78, 0.95), 0.66, 5, Matrix.Translation(end + Vector((0, 0, 0.2))), r, seg=9), "leaves", foliage_color(base, light, r))
	b.add(dome(0.78, 0.6, 5, Matrix.Translation(top + Vector((0, 0, 1.1))), r, seg=9), "leaves", foliage_color(base, light, r))
	return b.finish()


def r_cypress(name, seed):
	"""Cyprès de haie : une flamme en un seul morceau."""
	b = Builder(name, seed)
	r = b.rng
	h = r.uniform(5.6, 6.6)
	b.add(cone(0.13, 0.1, 0.5, 5, Matrix()), "bark", solid(lin("#5a4636")))
	bm = bmesh.new()
	seg, prof = 9, [(0.25, 0.3), (0.62, 0.9), (0.74, 1.9), (0.62, 3.3), (0.4, 4.7), (0.17, 5.7)]
	rows = []
	for j, (rad, z) in enumerate(prof):
		rows.append([bm.verts.new((math.cos(i * math.tau / seg + j * 0.35) * rad * r.uniform(0.86, 1.14), math.sin(i * math.tau / seg + j * 0.35) * rad * r.uniform(0.86, 1.14), z * h / 6.2)) for i in range(seg)])
	tip = bm.verts.new((r.uniform(-0.05, 0.05), 0, h))
	foot = bm.verts.new((0, 0, 0.25))
	for j in range(len(rows) - 1):
		for i in range(seg):
			k = (i + 1) % seg
			bm.faces.new((rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]))
	for i in range(seg):
		k = (i + 1) % seg
		bm.faces.new((rows[-1][i], rows[-1][k], tip))
		bm.faces.new((rows[0][k], rows[0][i], foot))
	crown(Vector((0, 0, h * 0.4)), 0.0)
	b.add(bm, "leaves", foliage_color(lin("#1f4d24"), lin("#64a544"), r))
	return b.finish()


def r_fruit(name, seed, dots):
	"""Fruitier (abricots, cerises) : petite boule sur un tronc court, quelques fruits."""
	b = Builder(name, seed)
	r = b.rng
	top = trunk(b, 1.1, 0.13, 0.09, Vector((r.uniform(-0.05, 0.05), 0)), 5, bark_color(lin("#5a4030"), lin("#80604a")))
	canopy(b, top, [(0.5, 1.4, 1.0), (1.3, 0.85, 0.7)], lin("#357a2e"), lin("#a8d860"), 6, 11)
	for k in range(14):
		a, e = r.uniform(0, math.tau), r.uniform(-0.1, 0.9)
		p = top + Vector((math.cos(a) * math.cos(e) * 1.42, math.sin(a) * math.cos(e) * 1.42, 0.55 + math.sin(e) * 1.05))
		b.add(blob(0.1, -1 + 1, Matrix.Translation(p), r, 0.0), "flower", solid(lin(dots)))
	return b.finish()


def r_bush(name, seed, base="#4f7a34", light="#a9c763", flower=None):
	b = Builder(name, seed)
	r = b.rng
	crown(Vector((0, 0, 0.35)), 0.95)
	b.add(dome(0.7, 0.72, 5, Matrix.Translation((0, 0, 0.18)), r, 0.2, seg=9, rings=5), "leaves", foliage_color(lin(base), lin(light), r))
	b.add(dome(0.45, 0.45, 4, Matrix.Translation((0.52, 0.22, 0.12)), r, 0.2, seg=8, rings=4), "leaves", foliage_color(lin(base), lin(light), r))
	if flower:
		for k in range(9):
			a = r.uniform(0, math.tau)
			e = r.uniform(0.2, 1.2)
			b.add(cone(0.07, 0.0, 0.09, 4, Matrix.Translation((math.cos(a) * math.cos(e) * 0.7, math.sin(a) * math.cos(e) * 0.7, 0.2 + math.sin(e) * 0.7))), "flower", solid(lin(flower)))
	return b.finish()


def r_rock(name, seed):
	b = Builder(name, seed, smooth_angle=0.5)
	r = b.rng
	for k in range(2):
		s = 0.85 if k == 0 else 0.45
		bm = blob(s, 0, Matrix.Translation((0 if k == 0 else 0.75, 0 if k == 0 else 0.3, 0.18 if k == 0 else 0.08)), r, 0.45, 0.72, 1.1)
		b.add(bm, "rock", ao(lin("#d3c6a8") if k == 0 else lin("#bfb193"), 0.0, 0.8, 0.6))
	return b.finish()


# ————————————————————— Cultures en rangs (le long de x) —————————————————————

def vine(name, seed):
	"""Trois mètres de rang de vigne : piquets, fil, pieds tordus, feuillage palissé, grappes."""
	b = Builder(name, seed)
	r = b.rng
	b.add(bx(-0.05, 0.05, -0.04, 0.04, 0, 1.35), "wood", solid(WOOD_GREY))
	for k in range(3):
		x = -1.0 + k * 1.0
		b.add(cone(0.06, 0.04, 0.6, 4, Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(r.uniform(-0.25, 0.25), 4, "Y")), "bark", solid(lin("#54402f")))
		crown(Vector((x, 0, 0.8)), 0.75)
		b.add(dome(0.62, 0.42, 4, Matrix.Translation((x + r.uniform(-0.08, 0.08), 0, 0.88)) @ Matrix.Diagonal((1.0, 0.62, 1.15, 1)), r, 0.22, 0.75, 8, 4),
			"leaves", foliage_color(lin("#3c7a2a"), lin("#b2d957"), r))
		for s in (-1, 1):
			b.add(cone(0.09, 0.02, -0.0 + 0.2, 4, Matrix.Translation((x + r.uniform(-0.3, 0.3), s * 0.3, 0.78)) @ Matrix.Rotation(math.pi, 4, "X")), "flower", solid(lin("#5a2f6e")))
	return b.finish()


def lavender(name, seed):
	"""Deux mètres de rang de lavande : coussins gris-vert coiffés d'épis violets."""
	b = Builder(name, seed)
	r = b.rng
	green, vio, light = lin("#7d8f6a"), lin("#7f5cca"), lin("#c0a6f0")
	for k in range(2):
		x = -0.5 + k * 1.0
		h = r.uniform(0.46, 0.56)
		bm = dome(0.56, h, 4, Matrix.Translation((x, r.uniform(-0.04, 0.04), 0.06)) @ Matrix.Diagonal((1.0, 0.86, 1.0, 1)), r, 0.12, 0.2, 7, 4)
		b.add(bm, "leaves", lambda co, n, h=h: mix(scale_col(green, 0.7), mix(vio, light, max(0, n.z) * 0.6), max(0.0, min(1.0, (co.z - 0.12) / 0.2))))
		for j in range(6):
			a = j * math.tau / 5 + r.uniform(-0.4, 0.4)
			d = 0.34 if j else 0.0
			base = Vector((x + math.cos(a) * d, math.sin(a) * d, 0.34 + (0.1 if j == 0 else 0)))
			b.add(cone(0.06, 0.0, 0.32, 3, Matrix.Translation(base) @ Matrix.Rotation(0.5 * (1 if j else 0), 4, Vector((-math.sin(a), math.cos(a), 0)))), "flower", solid(mix(vio, light, r.random())))
	return b.finish()


def wheat(name, seed):
	"""Un carré de blé de 2 m : houle dorée et épis qui dépassent."""
	b = Builder(name, seed)
	r = b.rng
	gold, tip, dark = lin("#dcb04a"), lin("#f7e08e"), lin("#a87a26")
	bm = bmesh.new()
	n = 3
	g = [[bm.verts.new((-1.02 + 2.04 * i / n, -1.02 + 2.04 * j / n, 0.62 + (0.0 if i in (0, n) or j in (0, n) else r.uniform(-0.06, 0.1)))) for i in range(n + 1)] for j in range(n + 1)]
	for j in range(n):
		for i in range(n):
			bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
	# Côtés jusqu'au sol (vus au bord du champ).
	ring = [g[0][i] for i in range(n + 1)] + [g[j][n] for j in range(1, n + 1)] + [g[n][i] for i in range(n - 1, -1, -1)] + [g[j][0] for j in range(n - 1, 0, -1)]
	b_top = [v.co.copy() for v in ring]
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	for f in bm.faces:
		if f.normal.z < 0:
			f.normal_flip()
	b.add(bm, "leaves", lambda co, nn: mix(gold, tip, 0.25 + 0.2 * math.sin(co.y * 3.1)))
	# Pièce à part : le dessus garde un éclairage uni d'un carré à l'autre.
	bm = bmesh.new()
	ring = [bm.verts.new(c) for c in b_top]
	low = [bm.verts.new((v.co.x, v.co.y, 0.0)) for v in ring]
	for i in range(len(ring)):
		k = (i + 1) % len(ring)
		bm.faces.new((ring[k], ring[i], low[i], low[k]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "straw", lambda co, nn: mix(scale_col(dark, 0.8), gold, min(1.0, co.z / 0.6)))
	for k in range(22):
		x, y = r.uniform(-0.95, 0.95), r.uniform(-0.95, 0.95)
		h = r.uniform(0.22, 0.38)
		xf = Matrix.Translation((x, y, 0.56)) @ Matrix.Rotation(r.uniform(-0.35, 0.35), 4, "X") @ Matrix.Rotation(r.uniform(-0.35, 0.35), 4, "Y")
		b.add(cone(0.11, 0.0, h, 3, xf), "straw", solid(mix(gold, tip, 0.4 + 0.6 * r.random())))
	return b.finish()


def sunflower(name, seed):
	"""Deux mètres de rang de tournesols : trois grosses fleurs tournées vers le sud."""
	b = Builder(name, seed)
	r = b.rng
	for k in range(3):
		x = -0.68 + k * 0.68 + r.uniform(-0.08, 0.08)
		y = r.uniform(-0.12, 0.12)
		h = r.uniform(1.15, 1.5)
		b.add(cone(0.03, 0.022, h, 3, Matrix.Translation((x, y, 0))), "leaves", solid(lin("#5d8a35")))
		for j in range(3):
			a = j * math.tau / 3 + r.uniform(-0.4, 0.4)
			z = h * (0.38 + 0.16 * j)
			bm = bmesh.new()
			v = [bm.verts.new(p) for p in [(0.02, 0, 0), (0.22, -0.16, 0.07), (0.48, 0, 0.0), (0.22, 0.16, 0.07)]]
			bm.faces.new(v)
			dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
			bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
			bm.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, "Z"))
			b.add(bm, "leaves", solid(mix(lin("#3f7a2e"), lin("#8fc04c"), r.random())))
		# Fleur : couronne de pétales et cœur brun, penchée vers le sud et le ciel.
		xf = Matrix.Translation((x, y - 0.05, h)) @ Matrix.Rotation(0.7 + r.uniform(-0.15, 0.15), 4, "X")
		bm = bmesh.new()
		mid = bm.verts.new((0, 0, 0.05))
		m = 12
		ring = [bm.verts.new((math.cos(i * math.tau / m) * (0.31 if i % 2 else 0.2), math.sin(i * math.tau / m) * (0.31 if i % 2 else 0.2), 0.02)) for i in range(m)]
		for i in range(m):
			bm.faces.new((mid, ring[i], ring[(i + 1) % m]))
		bm.transform(xf)
		b.add(bm, "flower", solid(lin("#f5bd1f")))
		b.add(cone(0.14, 0.1, 0.06, 6, xf @ Matrix.Translation((0, 0, 0.03))), "flower", solid(lin("#5a3416")))
	return b.finish()


def salad(name, seed):
	"""Deux mètres de planche maraîchère : salades vertes et rouges sur leur billon."""
	b = Builder(name, seed)
	r = b.rng
	b.add(prism([(-0.36, 0.0), (0.36, 0.0), (0.24, 0.12), (-0.24, 0.12)], -1.0, 1.0), "soil", solid(lin("#7a5637")))
	for k in range(4):
		c = lin("#7fc043") if r.random() < 0.7 else lin("#93405a")
		b.add(dome(0.22, 0.2, 5, Matrix.Translation((-0.75 + k * 0.5, r.uniform(-0.05, 0.05), 0.14)), r, 0.3, 0.3, 7, 3), "leaves", foliage_color(scale_col(c, 0.7), c, r))
	return b.finish()


def tomato(name, seed):
	"""Deux mètres de tomates sur tuteurs."""
	b = Builder(name, seed)
	r = b.rng
	b.add(prism([(-0.36, 0.0), (0.36, 0.0), (0.24, 0.1), (-0.24, 0.1)], -1.0, 1.0), "soil", solid(lin("#7a5637")))
	for k in range(3):
		x = -0.68 + k * 0.68
		b.add(tube((x, -0.02, 0), (x, 0.0, 1.35), 0.02, 3), "wood", solid(WOOD))
		b.add(dome(0.26, 0.55, 4, Matrix.Translation((x, 0, 0.6)), r, 0.25, 0.9, 6, 4), "leaves", foliage_color(lin("#2f6e2c"), lin("#8cc84e"), r))
		for j in range(4):
			a = r.uniform(0, math.tau)
			b.add(cone(0.07, 0.03, 0.1, 5, Matrix.Translation((x + math.cos(a) * 0.25, math.sin(a) * 0.25, r.uniform(0.35, 0.85)))), "flower", solid(lin("#d9402c")))
	return b.finish()


def furrow(name, seed):
	"""Trois mètres de sillon fraîchement retourné (une raie de 0,9 m)."""
	b = Builder(name, seed, smooth_angle=0.9)
	r = b.rng
	bm = bmesh.new()
	n = 5
	rows = []
	for i in range(n + 1):
		x = -1.52 + 3.04 * i / n
		rows.append([bm.verts.new((x, y + r.uniform(-0.03, 0.03), z * r.uniform(0.75, 1.2))) for y, z in [(-0.45, 0.02), (-0.2, 0.17), (0.02, 0.21), (0.25, 0.1), (0.45, 0.02)]])
	for i in range(n):
		for k in range(4):
			bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "soil", lambda co, nn: mix(lin("#6b4527"), lin("#9a6a40"), min(1.0, co.z / 0.2)))
	return b.finish()


def poppies(name, seed):
	b = Builder(name, seed)
	r = b.rng
	for k in range(6):
		a, d = r.uniform(0, math.tau), r.uniform(0.05, 0.45)
		x, y, h = math.cos(a) * d, math.sin(a) * d, r.uniform(0.28, 0.46)
		b.add(cone(0.012, 0.012, h, 3, Matrix.Translation((x, y, 0))), "leaves", solid(lin("#6f9a48")))
		b.add(cone(0.03, 0.1, 0.07, 6, Matrix.Translation((x, y, h))), "flower", solid(lin("#d8321f")))
	return b.finish()


# ————————————————————— Murets, bottes —————————————————————

def drystone(name, seed):
	"""Un mètre de muret de pierre sèche (1 m de haut, étiré par le jeu)."""
	b = Builder(name, seed, smooth_angle=0.4)
	r = b.rng
	z = 0.0
	for row in range(3):
		h = 0.27
		x = -0.5 - r.uniform(0.0, 0.12)
		while x < 0.48:
			w = r.uniform(0.26, 0.42)
			dd = r.uniform(0.2, 0.25)
			c = mix(STONE, STONE_D, r.random())
			b.add(bx(x + 0.012, min(0.53, x + w) - 0.012, -dd, dd, z + 0.01, z + h), "rock", ao(c, 0, 0.9, 0.7))
			x += w
		z += h
	x = -0.5
	while x < 0.46:
		w = r.uniform(0.3, 0.5)
		bm = bx(x + 0.01, min(0.52, x + w) - 0.01, -0.28, 0.28, z + 0.01, z + 0.17)
		b.add(bm, "rock", solid(mix(STONE, W, 0.15 * r.random())))
		x += w
	return b.finish()


def bale():
	"""Botte de paille ronde (1,3 m), couchée : l'axe suit y."""
	b = Builder("bale_0", 301, smooth_angle=0.7)
	bm = cyl(0.68, 0.68, 1.25, -0.625, 18)
	bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 0.01], offset=0.06, segments=1, affect="EDGES")
	bm.transform(Matrix.Translation((0, 0, 0.68)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "straw", lambda co, n: scale_col(mix(STRAW_D, STRAW, 0.5 + 0.5 * math.sin(math.hypot(co.x, co.z - 0.68) * 40.0) if abs(n.y) > 0.6 else 0.75), 0.8 + 0.2 * min(1, co.z)))
	for y in (-0.35, 0.0, 0.35):
		bm = cyl(0.695, 0.695, 0.03, -0.015, 18)
		bm.transform(Matrix.Translation((0, y, 0.68)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "plain", solid(lin("#c9a24a")))
	return b.finish()


def crate():
	"""Cageot de légumes du marché (0,6 m)."""
	for name, seed, cols in [("cageot_0", 302, ["#d9402c", "#e8602c"]), ("cageot_1", 303, ["#7fc043", "#5f9a38"]), ("cageot_2", 304, ["#f0a030", "#f5c04a"])]:
		b = Builder(name, seed)
		r = b.rng
		for s in (-1, 1):
			for z in (0.04, 0.16):
				b.add(bx(-0.3, 0.3, s * 0.2 - 0.012, s * 0.2 + 0.012, z, z + 0.09), "wood", solid(lin("#cfa468")))
				b.add(bx(s * 0.3 - 0.012, s * 0.3 + 0.012, -0.2, 0.2, z, z + 0.09), "wood", solid(lin("#bf9458")))
		b.add(bx(-0.3, 0.3, -0.2, 0.2, 0.0, 0.05), "wood", solid(lin("#b48a50")))
		for i in range(4):
			for j in range(3):
				b.add(blob(0.075, 0, Matrix.Translation((-0.21 + i * 0.14, -0.12 + j * 0.12, 0.23 + r.uniform(0, 0.03))), r, 0.05), "flower", solid(lin(r.choice(cols))))
		b.finish()


# ————————————————————— La ferme —————————————————————

def tiles_roof(b, x0, x1, y0, y1, z, rise, over=0.35, both=True, col=TERRA):
	"""Toit de tuiles : deux pans, faîte le long de x."""
	ym = (y0 + y1) / 2 if both else y1
	pts = [(y0 - over, z - 0.12), (ym, z + rise), (y1 + over, z - 0.12)] if both else [(y0 - over, z - 0.1), (y1 + 0.1, z + rise)]
	for k in range(len(pts) - 1):
		(ya, za), (yb, zb) = pts[k], pts[k + 1]
		b.add(prism([(ya, za), (yb, zb), (yb, zb + 0.16), (ya, za + 0.16)], x0 - over, x1 + over), "tile", solid(col))


def barn():
	"""Grange à foin de 18 × 11 m, grande ouverte au sud : piliers de pierre, charpente, tuiles, foin au fond."""
	b = Builder("barn_0", 310, smooth_angle=0.5)
	r = b.rng
	b.add(bx(-9, 9, -5.4, 5.4, 0.02, 0.17), "concrete", solid(lin("#c9bda3")))
	b.add(bx(-9, 9, 5.0, 5.5, 0, 5.2), "stonewall", ao(STONE, 0, 5, 0.75))
	for s in (-1, 1):
		b.add(bx(s * 9 - (0.5 if s > 0 else 0), s * 9 + (0 if s > 0 else 0.5), -5.4, 5.4, 0, 5.2), "stonewall", ao(STONE, 0, 5, 0.75))
		b.add(prism([(-5.4, 5.2), (5.5, 5.2), (0.05, 8.0)], s * 9 - (0.5 if s > 0 else 0), s * 9 + (0 if s > 0 else 0.5)), "stonewall", solid(STONE))
	for x in (-3, 3):
		b.add(soft(x - 0.35, x + 0.35, -5.4, -4.7, 0, 5.1, 0.05), "stonewall", ao(STONE, 0, 5, 0.75))
	b.add(bx(-9, 9, -5.3, -4.85, 4.85, 5.25), "wood", solid(WOOD_DARK))
	for x in (-6, -3, 0, 3, 6):
		b.add(tube((x, -5.0, 5.2), (x, 0, 7.8), 0.1, 4), "wood", solid(WOOD_DARK))
		b.add(tube((x, 5.0, 5.2), (x, 0, 7.8), 0.1, 4), "wood", solid(WOOD_DARK))
	tiles_roof(b, -9, 9, -5.4, 5.5, 5.2, 2.85, 0.45)
	# Le foin en vrac au fond, l'échelle, la fourche.
	for k in range(5):
		b.add(blob(1.5, 1, Matrix.Translation((-7 + k * 3.3, 3.6, 0.5)) @ Matrix.Diagonal((1.1, 0.8, 0.9, 1)), r, 0.25), "straw", ao(STRAW, 0, 2, 0.7))
	for s in (-0.25, 0.25):
		b.add(tube((8.1, 2.0 + s, 0.1), (8.35, 2.0 + s, 4.4), 0.04, 4), "wood", solid(WOOD))
	for k in range(9):
		z = 0.5 + k * 0.42
		b.add(tube((8.12 + z * 0.05, 1.75, z), (8.12 + z * 0.05, 2.25, z), 0.025, 4), "wood", solid(WOOD))
	return b.finish()


def farm_shed():
	"""Appentis du tracteur (9 × 7 m) : poteaux de bois, tôle, établi et bidons."""
	b = Builder("farm_shed_0", 311, smooth_angle=0.5)
	b.add(bx(-4.5, 4.5, -3.5, 3.5, 0.02, 0.17), "concrete", solid(lin("#bfb4a0")))
	b.add(bx(-4.5, 4.5, 3.3, 3.5, 0, 3.9), "wood", ao(WOOD_GREY, 0, 4, 0.7))
	b.add(bx(4.3, 4.5, -3.4, 3.4, 0, 3.6), "wood", ao(WOOD_GREY, 0, 4, 0.7))
	for x in (-4.3, 0, 4.3):
		b.add(bx(x - 0.12, x + 0.12, -3.4, -3.16, 0, 3.2), "wood", solid(WOOD_DARK))
	b.add(prism([(-3.9, 3.15), (3.8, 4.15), (3.8, 4.27), (-3.9, 3.27)], -4.9, 4.9), "corrugated", solid(lin("#9b6a50")))
	b.add(bx(1.6, 4.2, 2.4, 3.2, 0.85, 0.95), "wood", solid(WOOD))
	for x in (1.8, 4.0):
		b.add(bx(x - 0.06, x + 0.06, 2.5, 3.1, 0.1, 0.86), "wood", solid(WOOD_DARK))
	b.add(cyl(0.3, 0.3, 0.88, 0.15, 12, -3.8, 2.7), "metal", solid(lin("#3f6f9a")))
	b.add(cyl(0.3, 0.3, 0.88, 0.15, 12, -3.1, 2.8), "metal", solid(RED))
	return b.finish()


def farm_silo():
	b = Builder("farm_silo_0", 312, smooth_angle=0.5)
	for k in range(6):
		b.add(cyl(1.6, 1.6, 1.0, 0.6 + k * 1.03, 20), "metal", solid(scale_col(ZINC, 1.05 if k % 2 else 0.92)))
	b.add(cyl(1.72, 0.25, 1.2, 6.75, 20), "metal", solid(scale_col(ZINC, 1.12)))
	for k in range(6):
		a = k * math.tau / 6
		b.add(tube((math.cos(a) * 1.5, math.sin(a) * 1.5, 0), (math.cos(a) * 1.5, math.sin(a) * 1.5, 0.7), 0.08, 5), "metal", solid(IRON))
	b.add(tube((1.65, 0, 0.6), (1.65, 0, 6.9), 0.05, 4), "metal", solid(IRON))
	return b.finish()


def greenhouse():
	"""Serre maraîchère en tunnel, 8 × 26 m, tomates à l'intérieur vues par transparence simulée."""
	b = Builder("greenhouse_0", 313, smooth_angle=0.9)
	n = 10
	prof = [(math.cos(math.pi * k / n) * 4.0, math.sin(math.pi * k / n) * 3.3 + 0.35) for k in range(n + 1)]
	bays = 13
	for m in range(bays):
		y0, y1 = -13 + 2 * m, -11 + 2 * m
		bm = bmesh.new()
		for k in range(n):
			(xa, za), (xb, zb) = prof[k], prof[k + 1]
			bm.faces.new([bm.verts.new(p) for p in [(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)]])
		tone = lin("#dfeee6") if m % 2 else lin("#d2e6dc")
		b.add(bm, "film", lambda co, nn, tone=tone: mix(lin("#9cc49a"), tone, min(1.0, co.z / 2.6)))
	for m in range(0, bays + 1, 1):
		y = -13 + 2 * m
		for k in range(0, n, 1):
			(xa, za), (xb, zb) = prof[k], prof[k + 1]
			b.add(tube((xa, y, za), (xb, y, zb), 0.035, 3), "metal", solid(lin("#eef0ee")))
	for s in (-1, 1):
		bm = bmesh.new()
		c = bm.verts.new((0, s * 13, 0.2))
		v = [bm.verts.new((x, s * 13, z)) for x, z in [(4.0, 0.0)] + prof + [(-4.0, 0.0)]]
		for k in range(len(v) - 1):
			bm.faces.new((c, v[k], v[k + 1]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		if (bm.faces[:][0].normal.y > 0) != (s > 0):
			bmesh.ops.reverse_faces(bm, faces=bm.faces)
		b.add(bm, "film", solid(lin("#c4ddcf")))
		b.add(bx(-0.8, 0.8, s * 13.04 - 0.03, s * 13.04 + 0.03, 0.1, 2.3), "paint", solid(lin("#5f8f6a")))
	return b.finish()


def windmill():
	"""Moulin à vent : tour de pierre, calotte de bois. Les ailes tournent (windmill_sails)."""
	b = Builder("windmill_0", 314, smooth_angle=0.5)
	r = b.rng
	b.add(cyl(3.3, 2.5, 7.2, 0, 24), "stonewall", ao(lin("#ecdcb8"), 0, 7, 0.78))
	b.add(cyl(2.75, 2.75, 0.25, 7.1, 24), "wood", solid(WOOD_DARK))
	b.add(cyl(2.7, 0.1, 2.3, 7.35, 20), "wood", ao(lin("#7d5a3c"), 7, 9.6, 0.8))
	b.add(bx(-0.65, 0.65, -3.35, -2.9, 0, 2.2), "door", solid(lin("#3f6f86")))
	b.add(bx(-0.85, 0.85, -3.42, -2.9, 2.15, 2.4), "stonewall", solid(WHITE))
	for z, a in [(3.9, -math.pi / 2), (3.9, 0.3), (5.6, math.pi - 0.3), (5.7, -math.pi / 2 + 0.0)]:
		rr = 3.3 - 0.8 * z / 7.2
		c = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
		bm = bx(-0.28, 0.28, -0.12, 0.12, -0.4, 0.4)
		bm.transform(Matrix.Translation(c) @ Matrix.Rotation(a + math.pi / 2, 4, "Z"))
		b.add(bm, "glass", solid(lin("#4f6a78")))
	b.add(tube((0, -2.0, 8.2), (0, -3.7, 8.35), 0.17, 8), "wood", solid(WOOD_DARK))
	b.finish()
	b = Builder("windmill_sails", 315, smooth_angle=0.5)
	for k in range(4):
		rot = Matrix.Rotation(k * math.pi / 2, 4, "Y")
		def put(bm, m, c):
			bm.transform(rot)
			b.add(bm, m, c)
		put(bx(-0.08, 0.08, -0.06, 0.06, 0, 5.6), "wood", solid(WOOD_DARK))
		for j in range(8):
			z = 1.2 + j * 0.6
			put(bx(-0.05, 0.95, -0.03, 0.03, z - 0.03, z + 0.03), "wood", solid(WOOD))
		put(bx(0.9, 0.97, -0.03, 0.03, 1.15, 5.45), "wood", solid(WOOD))
		put(bx(0.06, 0.92, 0.02, 0.05, 1.3, 5.3), "plain", solid(lin("#f2ead6")))
	bm = cyl(0.32, 0.32, 0.3, -0.15, 12)
	bm.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "wood", solid(WOOD_DARK))
	return b.finish()


def chapel():
	"""Petite chapelle romane : nef de pierre, clocheton, porche."""
	b = Builder("chapel_0", 316, smooth_angle=0.5)
	b.add(bx(-3, 3, -5, 4.5, 0, 4.4), "stonewall", ao(lin("#ead9b4"), 0, 4, 0.78))
	b.add(cyl(2.2, 2.2, 3.6, 0, 16, 0, 4.4), "stonewall", ao(lin("#ead9b4"), 0, 4, 0.78))
	b.add(cyl(2.4, 0.1, 1.2, 3.6, 16, 0, 4.4), "tile", solid(TERRA))
	# Pignons et toit : faîte le long de y.
	bm = prism([(-3, 4.4), (3, 4.4), (0, 6.6)], -5, 4.5)
	bm.transform(Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Identity(4))
	b.add(bm, "stonewall", solid(lin("#ead9b4")))
	for s in (-1, 1):
		bm = prism([(s * 3.4, 4.2), (0, 6.68), (0, 6.86), (s * 3.4, 4.38)], -4.8, 4.7)
		bm.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
		b.add(bm, "tile", solid(TERRA))
	# Mur-clocher avec sa cloche, au-dessus de la porte.
	b.add(bx(-1.1, 1.1, -5.25, -4.75, 4.4, 7.4), "stonewall", solid(lin("#f0e2c0")))
	b.add(prism([(-5.35, 7.4), (-4.65, 7.4), (-5.0, 7.9)], -1.3, 1.3), "tile", solid(TERRA))
	b.add(bx(-0.42, 0.42, -5.3, -4.7, 5.7, 6.9), "plain", solid(lin("#4a4238")))
	b.add(cyl(0.3, 0.14, 0.5, 5.95, 10, 0, -5.25), "metal", solid(lin("#c79a3f")))
	b.add(bx(-0.7, 0.7, -5.06, -4.9, 0, 2.4), "door", solid(lin("#7a4a2c")))
	b.add(bx(-0.95, 0.95, -5.12, -4.95, 2.35, 2.65), "stonewall", solid(WHITE))
	b.add(bx(-1.2, 1.2, -6.0, -5.0, 0.0, 0.18), "stonewall", solid(STONE))
	bm = cyl(0.45, 0.45, 0.1, -0.05, 14)
	bm.transform(Matrix.Translation((0, -5.02, 3.7)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "glass", solid(lin("#5f86a8")))
	return b.finish()


def sheepfold():
	"""Bergerie basse et longue (18 × 7 m), pierre et tuiles, portail de bois."""
	b = Builder("sheepfold_0", 317, smooth_angle=0.5)
	b.add(bx(-9, 9, -3.5, 3.5, 0, 2.7), "stonewall", ao(STONE, 0, 3, 0.75))
	for s in (-1, 1):
		b.add(prism([(-3.5, 2.7), (3.5, 2.7), (0, 4.4)], s * 9 - (0.4 if s > 0 else 0), s * 9 + (0 if s > 0 else 0.4)), "stonewall", solid(STONE))
	tiles_roof(b, -9, 9, -3.5, 3.5, 2.7, 1.75)
	b.add(bx(-1.6, 1.6, -3.58, -3.4, 0, 2.3), "door", solid(WOOD_DARK))
	for x in (-6.5, -4, 4, 6.5):
		b.add(bx(x - 0.35, x + 0.35, -3.56, -3.4, 1.3, 1.9), "plain", solid(lin("#4a4238")))
	return b.finish()


def borie():
	"""Borie : cabane ronde en pierre sèche."""
	b = Builder("borie_0", 318, smooth_angle=0.45)
	r = b.rng
	z, rad = 0.0, 2.1
	for k in range(9):
		h = 0.36
		b.add(cyl(rad * r.uniform(0.98, 1.03), rad * 0.985, h * 0.97, z, 16), "rock", ao(mix(STONE, STONE_D, r.random() * 0.8), 0, 3, 0.75))
		z += h
		rad = 2.1 * math.sqrt(max(0.0, 1.0 - (z / 3.5) ** 2.2))
	b.add(bx(-0.5, 0.5, -2.2, -1.5, 0, 1.45), "plain", solid(lin("#3d352b")))
	b.add(bx(-0.75, 0.75, -2.3, -1.6, 1.42, 1.65), "rock", solid(lin("#e6d6b2")))
	return b.finish()


def well():
	b = Builder("well_0", 319, smooth_angle=0.5)
	b.add(cyl(1.0, 1.0, 0.95, 0, 16), "stonewall", ao(STONE, 0, 1, 0.75))
	b.add(cyl(1.12, 1.12, 0.14, 0.92, 16), "stonewall", solid(lin("#f0e2c0")))
	b.add(cyl(0.8, 0.8, 0.03, 1.05, 14), "plain", solid(lin("#1f3038")))
	for s in (-1, 1):
		b.add(tube((s * 0.95, 0, 1.0), (s * 0.95, 0, 2.7), 0.07, 5), "metal", solid(IRON))
	b.add(tube((-0.95, 0, 2.2), (0.95, 0, 2.2), 0.09, 6), "wood", solid(WOOD))
	b.add(tube((0, 0, 2.2), (0, 0, 1.5), 0.015, 3), "plain", solid(WOOD_GREY))
	b.add(cyl(0.16, 0.2, 0.3, 1.2, 8), "wood", solid(WOOD))
	tiles_roof(b, -1.05, 1.05, -0.8, 0.8, 2.8, 0.55, 0.15)
	return b.finish()


def hen_house():
	b = Builder("hen_house_0", 320, smooth_angle=0.5)
	b.add(bx(-1.1, 1.1, -0.8, 0.8, 0.5, 1.7), "wood", ao(lin("#c8573f"), 0.4, 1.7, 0.75))
	for x in (-0.95, 0.95):
		for y in (-0.65, 0.65):
			b.add(bx(x - 0.06, x + 0.06, y - 0.06, y + 0.06, 0, 0.55), "wood", solid(WOOD_DARK))
	tiles_roof(b, -1.1, 1.1, -0.8, 0.8, 1.7, 0.6, 0.2)
	b.add(bx(-0.25, 0.25, -0.84, -0.78, 0.62, 1.15), "plain", solid(DARK))
	b.add(prism([(-1.9, 0.0), (-0.8, 0.58), (-0.8, 0.63), (-1.9, 0.05)], -0.2, 0.2), "wood", solid(WOOD))
	return b.finish()


def dung():
	b = Builder("dung_0", 321)
	b.add(blob(1.7, 1, Matrix.Diagonal((1.3, 1.0, 0.62, 1)), b.rng, 0.3), "straw", ao(lin("#8a6432"), 0, 1.2, 0.7))
	b.add(tube((0.4, -0.3, 0.7), (0.9, -0.9, 2.1), 0.03, 4), "wood", solid(WOOD))
	return b.finish()


def spoked(b, x, y, r, w, col):
	bm = cyl(r, r, w, -w / 2, 16)
	inner = [f for f in bm.faces if abs(f.normal.z) > 0.9]
	bmesh.ops.inset_region(bm, faces=inner, thickness=r * 0.16)
	bmesh.ops.delete(bm, geom=inner, context="FACES")
	bm.transform(Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "wood", solid(col))
	for k in range(5):
		a = k * math.pi / 5
		d = Vector((math.cos(a) * r * 0.92, 0, math.sin(a) * r * 0.92))
		c = Vector((x, y, r))
		b.add(tube(c - d, c + d, 0.035, 4), "wood", solid(col))


def hay_cart():
	"""Vieille charrette bleue chargée de foin."""
	b = Builder("hay_cart_0", 322, smooth_angle=0.5)
	blue = lin("#4a7fa3")
	b.add(bx(-1.6, 1.6, -0.8, 0.8, 0.95, 1.07), "wood", solid(WOOD))
	for s in (-1, 1):
		for z in (1.2, 1.45):
			b.add(bx(-1.6, 1.6, s * 0.8 - 0.03, s * 0.8 + 0.03, z, z + 0.1), "wood", solid(blue))
		for x in (-1.5, -0.5, 0.5, 1.5):
			b.add(bx(x - 0.04, x + 0.04, s * 0.84 - 0.03, s * 0.84 + 0.03, 1.0, 1.6), "wood", solid(blue))
		spoked(b, -0.2, s * 0.98, 0.68, 0.1, lin("#a8452f"))
	b.add(tube((1.6, 0.35, 1.0), (3.2, 0.3, 0.12), 0.05, 5), "wood", solid(WOOD))
	b.add(tube((1.6, -0.35, 1.0), (3.2, -0.3, 0.12), 0.05, 5), "wood", solid(WOOD))
	b.add(blob(1.1, 1, Matrix.Translation((0, 0, 1.3)) @ Matrix.Diagonal((1.35, 0.72, 0.72, 1)), b.rng, 0.22), "straw", ao(STRAW, 1.0, 2, 0.75))
	return b.finish()


def small_things():
	b = Builder("farm_trough_0", 323, smooth_angle=0.5)
	b.add(soft(-1.2, 1.2, -0.4, 0.4, 0, 0.6, 0.05), "stonewall", ao(STONE, 0, 0.6, 0.75))
	b.add(bx(-1.05, 1.05, -0.27, 0.27, 0.58, 0.615), "plain", solid(lin("#5fa8b4")))
	b.finish()
	b = Builder("milk_cans_0", 324, smooth_angle=0.6)
	for x, y in [(-0.35, 0.05), (0.15, -0.1), (0.55, 0.15)]:
		b.add(cyl(0.19, 0.19, 0.5, 0, 10, x, y), "metal", solid(ZINC))
		b.add(cyl(0.19, 0.11, 0.12, 0.5, 10, x, y), "metal", solid(ZINC))
		b.add(cyl(0.13, 0.13, 0.08, 0.62, 10, x, y), "metal", solid(scale_col(ZINC, 1.15)))
	b.finish()
	b = Builder("scarecrow_0", 325, smooth_angle=0.6)
	b.add(tube((0, 0, 0), (0, 0, 2.0), 0.04, 5), "wood", solid(WOOD_DARK))
	b.add(tube((-0.8, 0, 1.45), (0.8, 0, 1.45), 0.035, 5), "wood", solid(WOOD_DARK))
	b.add(prism([(-0.14, 0.75), (0.14, 0.75), (0.14, 1.6), (-0.14, 1.6)], -0.3, 0.3), "plain", ao(lin("#3f6f9a"), 0.7, 1.6))
	for s in (-1, 1):
		b.add(tube((s * 0.28, 0, 1.47), (s * 0.72, 0, 1.4), 0.1, 6), "plain", solid(lin("#3f6f9a")))
		b.add(cone(0.08, 0.02, 0.16, 5, Matrix.Translation((s * 0.72, 0, 1.4)) @ Matrix.Rotation(s * math.pi / 2, 4, "Y")), "straw", solid(STRAW))
	b.add(blob(0.2, 1, Matrix.Translation((0, 0, 1.82)), b.rng, 0.05), "straw", solid(lin("#ddb878")))
	b.add(cyl(0.42, 0.4, 0.04, 1.93, 14), "straw", solid(STRAW))
	b.add(cyl(0.21, 0.15, 0.2, 1.95, 12), "straw", solid(STRAW))
	b.finish()
	b = Builder("firewood_0", 326, smooth_angle=0.6)
	r = b.rng
	for row in range(4):
		for k in range(8 - row % 2):
			bm = cyl(0.1, 0.1, 0.55, -0.27, 6)
			bm.transform(Matrix.Translation((-0.75 + k * 0.21 + (row % 2) * 0.1, 0, 0.1 + row * 0.18)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
			b.add(bm, "wood", lambda co, n: lin("#d9b27a") if abs(n.y) > 0.6 else lin("#7a563a"))
	b.finish()
	b = Builder("wine_barrels_0", 327, smooth_angle=0.6)
	def barrel(xf):
		for z, r0, r1 in [(0, 0.3, 0.38), (0.3, 0.38, 0.38), (0.6, 0.38, 0.3)]:
			bm = cyl(r0, r1, 0.3, z, 12)
			bm.transform(xf)
			b.add(bm, "wood", solid(lin("#9a6236")))
		for z in (0.12, 0.42, 0.74):
			bm = cyl(0.385 if z == 0.42 else 0.345, 0.385 if z == 0.42 else 0.345, 0.05, z, 12)
			bm.transform(xf)
			b.add(bm, "metal", solid(IRON))
	barrel(Matrix.Translation((-0.9, 0, 0)))
	barrel(Matrix.Translation((0.0, 0.1, 0)))
	for x in (0.95, 1.75):
		barrel(Matrix.Translation((x, -0.45, 0.38)) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
	barrel(Matrix.Translation((1.35, -0.45, 1.04)) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
	b.finish()
	b = Builder("beehives_0", 328, smooth_angle=0.5)
	for k, c in enumerate(["#e8c04a", "#7fb0c8", "#f0ece0"]):
		x = -1.2 + k * 1.2
		b.add(bx(x - 0.32, x + 0.32, -0.3, 0.3, 0.12, 0.42), "wood", ao(lin(c), 0, 0.7, 0.8))
		b.add(bx(x - 0.32, x + 0.32, -0.3, 0.3, 0.44, 0.7), "wood", solid(lin(c)))
		b.add(bx(x - 0.37, x + 0.37, -0.35, 0.35, 0.7, 0.77), "metal", solid(ZINC))
		b.add(bx(x - 0.2, x + 0.2, -0.33, -0.29, 0.15, 0.2), "plain", solid(DARK))
	b.finish()
	b = Builder("signpost_0", 329, smooth_angle=0.5)
	b.add(tube((0, 0, 0), (0, 0, 2.4), 0.05, 6), "metal", solid(WHITE))
	b.add(soft(-1.3, 1.3, -0.12, -0.06, 1.75, 2.25, 0.02), "plain", solid(lin("#2f6a48")))
	b.add(bx(-1.22, 1.22, -0.13, -0.115, 1.81, 2.19), "plain", solid(lin("#2b6142")))
	b.finish()


# ————————————————————— Tracteur (avant en +x) —————————————————————

def tractor():
	b = Builder("tractor_body", 330, smooth_angle=0.6)
	b.add(soft(0.2, 1.75, -0.36, 0.36, 0.78, 1.42, 0.09), "paint", ao(W, 0.6, 1.4, 0.75))
	b.add(soft(1.7, 1.82, -0.31, 0.31, 0.82, 1.36, 0.04), "plain", solid(DARK))
	for k in range(4):
		b.add(bx(1.8, 1.85, -0.26, 0.26, 0.9 + k * 0.11, 0.95 + k * 0.11), "metal", solid(ZINC))
	b.add(soft(-1.0, 1.5, -0.24, 0.24, 0.5, 0.82, 0.05), "plain", solid(DARK))
	b.add(tube((0.75, 0.2, 1.4), (0.75, 0.2, 2.2), 0.045, 7), "metal", solid(IRON))
	b.add(tube((0.75, 0.2, 2.2), (0.68, 0.2, 2.32), 0.05, 7), "metal", solid(IRON))
	b.add(soft(-1.05, 0.25, -0.45, 0.45, 0.78, 0.92, 0.04), "plain", solid(IRON))
	# Garde-boue des grandes roues.
	for s in (-1, 1):
		n = 7
		pts = [(-0.85 + math.cos(math.pi * (0.05 + 0.86 * k / n)) * 0.86, 0.78 + math.sin(math.pi * (0.05 + 0.86 * k / n)) * 0.86) for k in range(n + 1)]
		for k in range(n):
			(xa, za), (xb, zb) = pts[k], pts[k + 1]
			bm = bmesh.new()
			y0, y1 = s * 0.44, s * 0.92
			v = [bm.verts.new(p) for p in [(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb), (xa * 1.0, y0, za + 0.05), (xa, y1, za + 0.05), (xb, y1, zb + 0.05), (xb, y0, zb + 0.05)]]
			for f in [(0, 1, 2, 3), (4, 5, 6, 7), (1, 2, 6, 5), (0, 3, 7, 4)]:
				bm.faces.new([v[i] for i in f])
			bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			b.add(bm, "paint", solid(W))
		b.add(soft(1.72, 1.84, s * 0.26 - 0.07, s * 0.26 + 0.07, 1.2, 1.34, 0.03), "light_front", solid(W))
		b.add(bx(-1.62, -1.56, s * 0.7 - 0.06, s * 0.7 + 0.06, 1.05, 1.17), "light_rear", solid(W))
	b.add(soft(-0.95, -0.42, -0.24, 0.24, 1.0, 1.14, 0.05), "seat", solid(DARK))
	b.add(soft(-1.02, -0.9, -0.24, 0.24, 1.1, 1.55, 0.05), "seat", solid(DARK))
	b.add(tube((0.25, 0, 1.3), (-0.02, 0, 1.55), 0.03, 5), "plain", solid(DARK))
	bm = cyl(0.19, 0.19, 0.035, -0.02, 12)
	bm.transform(Matrix.Translation((-0.04, 0, 1.57)) @ Matrix.Rotation(-0.9, 4, "Y"))
	b.add(bm, "plain", solid(DARK))
	# Arceau et toit pare-soleil.
	for s in (-1, 1):
		b.add(tube((-1.12, s * 0.42, 0.9), (-1.05, s * 0.42, 2.38), 0.04, 5), "plain", solid(DARK))
		b.add(tube((0.12, s * 0.42, 0.9), (0.02, s * 0.42, 2.38), 0.03, 5), "plain", solid(DARK))
	b.add(soft(-1.25, 0.2, -0.56, 0.56, 2.36, 2.46, 0.04), "paint", solid(W))
	b.finish()
	for name, seed, rad, w in [("tractor_wheel_big", 331, 0.78, 0.4), ("tractor_wheel_small", 332, 0.46, 0.26)]:
		b = Builder(name, seed, smooth_angle=0.6)
		def wheel(bm, m, c):
			bm.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
			b.add(bm, m, c)
		wheel(cyl(rad * 0.94, rad * 0.94, w, -w / 2, 18), "plain", solid(RUBBER))
		for k in range(12):
			a = k * math.tau / 12
			for s in (-1, 1):
				bm = bx(rad * 0.9, rad, -0.05, 0.05, 0.0 if s > 0 else -w / 2, w / 2 if s > 0 else 0.0)
				bm.transform(Matrix.Rotation(a + s * 0.12, 4, "Z"))
				wheel(bm, "plain", solid(lin("#1f2022")))
		wheel(cyl(rad * 0.56, rad * 0.56, w + 0.03, -w / 2 - 0.015, 14), "paint2", solid(W))
		wheel(cyl(rad * 0.18, rad * 0.18, w + 0.1, -w / 2 - 0.05, 8), "metal", solid(ZINC))
		b.finish()
	# Fourche à bottes, à l'avant (levée par le jeu).
	b = Builder("tractor_fork", 333, smooth_angle=0.6)
	b.add(bx(1.95, 2.05, -0.55, 0.55, 0.0, 0.12), "plain", solid(IRON))
	b.add(bx(1.95, 2.05, -0.55, 0.55, 0.55, 0.65), "plain", solid(IRON))
	for s in (-1, 1):
		b.add(bx(1.97, 2.04, s * 0.45 - 0.05, s * 0.45 + 0.05, 0.0, 0.65), "plain", solid(IRON))
		b.add(cone(0.05, 0.01, 1.1, 6, Matrix.Translation((2.0, s * 0.3, 0.14)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "metal", solid(ZINC))
		b.add(tube((0.7, s * 0.42, 0.75), (2.0, s * 0.42, 0.35), 0.05, 5), "plain", solid(IRON))
	b.finish()
	# Charrue à l'arrière (relevée ou en terre).
	b = Builder("tractor_plough", 334, smooth_angle=0.6)
	b.add(tube((-1.4, 0, 0.55), (-2.9, 0, 0.6), 0.07, 6), "paint", solid(lin("#d8492e")))
	b.add(tube((-1.7, -0.9, 0.6), (-2.8, 0.9, 0.6), 0.06, 6), "paint", solid(lin("#d8492e")))
	for k in range(3):
		x, y = -1.85 - k * 0.4, -0.68 + k * 0.68
		b.add(tube((x, y, 0.6), (x + 0.05, y, 0.12), 0.05, 5), "plain", solid(IRON))
		b.add(prism([(y - 0.22, 0.02), (y + 0.2, -0.04), (y + 0.24, 0.3), (y - 0.1, 0.34)], x - 0.12, x + 0.05), "metal", solid(ZINC))
	b.finish()
	# Remorque à cageots (benne en bois).
	b = Builder("tractor_trailer", 335, smooth_angle=0.6)
	b.add(bx(-1.6, 1.6, -0.85, 0.85, 0.72, 0.84), "wood", solid(WOOD))
	for s in (-1, 1):
		b.add(bx(-1.6, 1.6, s * 0.85 - 0.03, s * 0.85 + 0.03, 0.84, 1.2), "wood", solid(WOOD_DARK))
		bm = cyl(0.4, 0.4, 0.22, -0.11, 14)
		bm.transform(Matrix.Translation((-0.3, s * 0.95, 0.4)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "plain", solid(RUBBER))
	b.finish()


# ————————————————————— Animaux (avant en +x) —————————————————————

def animals():
	for name, seed, wool, face in [("sheep_0", 340, "#f1eadb", "#4a4038"), ("sheep_1", 341, "#e4d9c4", "#d9c7ab")]:
		b = Builder(name, seed)
		b.add(blob(0.42, 1, Matrix.Translation((0, 0, 0.62)) @ Matrix.Diagonal((1.35, 0.92, 0.92, 1)), b.rng, 0.16, 1.0, 3.2), "wool", ao(lin(wool), 0.3, 1.0, 0.7))
		b.add(blob(0.17, 1, Matrix.Translation((0.62, 0, 0.82)) @ Matrix.Diagonal((1.25, 0.8, 0.9, 1)), b.rng, 0.04), "plain", solid(lin(face)))
		b.add(blob(0.15, 0, Matrix.Translation((0.53, 0, 0.95)), b.rng, 0.15), "wool", solid(lin(wool)))
		for s in (-1, 1):
			b.add(cone(0.05, 0.02, 0.17, 5, Matrix.Translation((0.56, s * 0.12, 0.88)) @ Matrix.Rotation(-s * 1.9, 4, "X")), "plain", solid(lin(face)))
			b.add(blob(0.03, 0, Matrix.Translation((0.74, s * 0.09, 0.87)), b.rng, 0.0), "plain", solid(lin("#141414")))
			for x in (-0.28, 0.3):
				b.add(cone(0.05, 0.045, 0.36, 6, Matrix.Translation((x, s * 0.18, 0))), "plain", solid(lin(face)))
		b.finish()
	for name, seed, body, tail in [("hen_0", 342, "#b5653a", "#5a2f22"), ("hen_1", 343, "#f2ece0", "#d9d0c0"), ("hen_2", 344, "#4a3a34", "#26302e")]:
		b = Builder(name, seed)
		b.add(blob(0.15, 1, Matrix.Translation((0, 0, 0.26)) @ Matrix.Diagonal((1.25, 0.85, 0.95, 1)), b.rng, 0.04), "plain", ao(lin(body), 0.1, 0.4, 0.75))
		b.add(blob(0.08, 1, Matrix.Translation((0.17, 0, 0.42)), b.rng, 0.0), "plain", solid(lin(body)))
		b.add(cone(0.03, 0.0, 0.08, 5, Matrix.Translation((0.23, 0, 0.42)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "plain", solid(lin("#f0b23a")))
		b.add(bx(0.13, 0.21, -0.012, 0.012, 0.48, 0.55), "plain", solid(lin("#d63426")))
		b.add(cone(0.1, 0.02, 0.2, 5, Matrix.Translation((-0.15, 0, 0.3)) @ Matrix.Rotation(-0.7, 4, "Y")), "plain", solid(lin(tail)))
		for s in (-1, 1):
			b.add(tube((0, s * 0.05, 0), (0, s * 0.05, 0.16), 0.012, 3), "plain", solid(lin("#e0a030")))
			b.add(blob(0.015, 0, Matrix.Translation((0.22, s * 0.05, 0.45)), b.rng, 0.0), "plain", solid(lin("#101010")))
		b.finish()
	# Le chien du garde : corps, et pattes à part (animées par le jeu).
	b = Builder("dog_body", 345)
	fur, light = lin("#6b4a30"), lin("#d8b98c")
	b.add(blob(0.2, 1, Matrix.Translation((0.0, 0, 0.5)) @ Matrix.Diagonal((1.9, 0.85, 0.95, 1)), b.rng, 0.03), "plain", lambda co, n: light if n.z < -0.4 else fur)
	b.add(blob(0.17, 1, Matrix.Translation((0.42, 0, 0.68)), b.rng, 0.02), "plain", solid(fur))
	b.add(blob(0.09, 1, Matrix.Translation((0.58, 0, 0.63)) @ Matrix.Diagonal((1.3, 0.8, 0.8, 1)), b.rng, 0.0), "plain", solid(light))
	b.add(blob(0.035, 0, Matrix.Translation((0.69, 0, 0.66)), b.rng, 0.0), "plain", solid(lin("#151515")))
	b.add(tube((0.27, 0, 0.56), (0.4, 0, 0.66), 0.1, 7), "plain", solid(lin("#b8402e")))
	for s in (-1, 1):
		b.add(cone(0.06, 0.01, 0.16, 5, Matrix.Translation((0.38, s * 0.12, 0.78)) @ Matrix.Rotation(-s * 0.35, 4, "X")), "plain", solid(scale_col(fur, 0.7)))
		b.add(blob(0.026, 0, Matrix.Translation((0.55, s * 0.075, 0.73)), b.rng, 0.0), "plain", solid(lin("#101010")))
	b.add(tube((-0.36, 0, 0.56), (-0.62, 0, 0.78), 0.035, 5), "plain", solid(fur))
	b.finish()
	b = Builder("dog_leg", 346)
	b.add(cone(0.04, 0.055, 0.42, 6, Matrix.Translation((0, 0, -0.42))), "plain", solid(fur))
	b.add(blob(0.05, 0, Matrix.Translation((0.03, 0, -0.4)), b.rng, 0.0), "plain", solid(light))
	b.finish()


def truffle():
	b = Builder("truffle_0", 350)
	b.add(blob(0.11, 1, Matrix.Translation((0, 0, 0.1)), b.rng, 0.35, 1.0, 5.0), "plain", ao(lin("#3a2c25"), 0, 0.2, 0.6))
	b.finish()
	b = Builder("dug_hole_0", 351)
	b.add(blob(0.42, 1, Matrix.Diagonal((1, 1, 0.4, 1)), b.rng, 0.3), "soil", solid(lin("#6b4527")))
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for i in range(2):
		r_plane("r_plane_%d" % i, 10 + i)
		r_oak("r_oak_%d" % i, 20 + i)
		r_pine("r_pine_%d" % i, 30 + i)
		r_olive("r_olive_%d" % i, 40 + i)
		r_cypress("r_cypress_%d" % i, 50 + i)
		r_rock("r_rock_%d" % i, 80 + i)
		vine("vine_%d" % i, 90 + i)
		lavender("lavender_%d" % i, 100 + i)
		wheat("wheat_%d" % i, 110 + i)
		sunflower("sunflower_%d" % i, 120 + i)
		drystone("drystone_%d" % i, 130 + i)
	r_fruit("r_fruit_0", 60, "#f29a3a")
	r_fruit("r_fruit_1", 61, "#c8283a")
	r_bush("r_bush_0", 70)
	r_bush("r_bush_1", 71, "#6c7f4a", "#b9c48a")
	r_bush("r_bush_2", 72, "#557a34", "#a9c763", "#f0cf3a")
	salad("salad_0", 140)
	salad("salad_1", 141)
	tomato("tomato_0", 142)
	furrow("furrow_0", 143)
	poppies("poppies_0", 144)
	bale()
	crate()
	barn()
	farm_shed()
	farm_silo()
	greenhouse()
	windmill()
	chapel()
	sheepfold()
	borie()
	well()
	hen_house()
	dung()
	hay_cart()
	small_things()
	tractor()
	animals()
	truffle()
	for ob in bpy.context.scene.objects:
		print(ob.name, sum(len(p.vertices) - 2 for p in ob.data.polygons), "triangles")
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")


if __name__ == "__main__":
	main()
