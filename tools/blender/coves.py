# Les Calanques de Candi (étape 41, lot E) : les rochers des falaises, l'arche et l'aiguille en mer, l'entrée de la grotte, la
# tour de guet, les plongeoirs de pierre, l'épave et ses amphores, le kayak, la bouée des plongeurs. Tout est sculpté par script.
# Lancer : tools/blender/build.sh  (ou : python coves.py <sortie.glb> avec le module bpy)
#
# Repères : la face visible vers Blender -y, origine au pied, au milieu.
import math
import random
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
import bmesh
from mathutils import Matrix, Vector
from plants import lin, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao  # noqa: E402
from rooms import ball, moved, BRASS  # noqa: E402
from halls import box, ring, lathe, tube  # noqa: E402
from palace import letters  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "coves_kit.glb"
LIME = lin("#f4ead6")
LIME_W = lin("#fbf5e6")
LIME_D = lin("#cfbd9b")
OCHRE = lin("#dfae72")
WET = lin("#8f8267")
GREEN = lin("#4c8a3e")
GREEN_L = lin("#7fae4c")
WOOD = lin("#b98a5a")
WOOD_D = lin("#6e4d34")
HULL = lin("#5f6b56")
HULL_D = lin("#3c4a44")
ALGA = lin("#4f7d58")
CLAY = lin("#d9834f")
CLAY_D = lin("#a9572f")
RED = lin("#d8452f")
WHITE = lin("#f6efe0")
TEAL = lin("#2a8f96")
IRON = lin("#565861")
DARK = lin("#17161c")
ROPE = lin("#d8b984")
TAU = math.tau


def T(x, y, z):
	return Matrix.Translation((x, y, z))


def block(rng, w, d, h, lean=0.0, cut=0.16, bevel=0.13):
	"""Un bloc de calcaire taillé à la main : une boîte aux coins bousculés, arêtes cassées. Posé en z = 0, centré."""
	bm = bmesh.new()
	for sx in (-1, 1):
		for sy in (-1, 1):
			for sz in (0, 1):
				k = 1.0 - (0.14 * sz)
				x = sx * w / 2 * k * rng.uniform(1 - cut, 1.0)
				y = sy * d / 2 * k * rng.uniform(1 - cut, 1.0) + lean * sz
				z = (h * rng.uniform(1 - cut * 0.8, 1.0)) if sz else 0.0
				bm.verts.new((x, y, z))
	# Une ou deux bosses sur les flancs : il n'est jamais tout à fait carré.
	for _ in range(2):
		a = rng.uniform(0, TAU)
		bm.verts.new((math.cos(a) * w * 0.53, math.sin(a) * d * 0.53 + lean * 0.4, h * rng.uniform(0.3, 0.7)))
	bmesh.ops.convex_hull(bm, input=list(bm.verts))
	for v in [v for v in bm.verts if not v.link_faces]:
		bm.verts.remove(v)
	bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=list(bm.verts), edges=list(bm.edges))
	r = min(bevel, w * 0.2, d * 0.2, h * 0.2)
	bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, segments=2, profile=0.55, affect="EDGES", clamp_overlap=True)
	return bm


def stone(rng, z0, z1, warm=0.35):
	"""La couleur du calcaire : blanc dessus, ocre en coulées, plus sombre et mouillé au pied."""
	tint = rng.random()
	base = mix(LIME, LIME_W, tint * 0.7)
	base = mix(base, OCHRE, warm * max(0.0, rng.random() - 0.45) * 1.5)

	def fn(co, n):
		t = max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		c = mix(LIME_D, base, 0.35 + 0.65 * t)
		if n.z > 0.6:
			c = mix(c, LIME_W, 0.6)
		elif n.z < -0.4:
			c = mix(c, WET, 0.6)
		return c
	return fn


def put(b, rng, x, y, z, w, d, h, turn=0.0, lean=0.0, z0=None, z1=None, warm=0.35, bevel=0.13):
	m = T(x, y, z) @ Matrix.Rotation(turn, 4, "Z")
	b.add(moved(block(rng, w, d, h, lean, bevel=bevel), m), "plain", stone(rng, z if z0 is None else z0, z + h if z1 is None else z1, warm))


def tuft(b, rng, x, y, z, r):
	"""Un coussin de garrigue accroché à la roche."""
	for k in range(3):
		a = rng.uniform(0, TAU)
		q = r * rng.uniform(0.55, 0.9)
		b.add(ball(q, x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.5, z + q * 0.3, 2), "leaves", ao(mix(GREEN, GREEN_L, rng.random()), z - q * 0.4, z + q * 1.2, 0.6))


def crag(i, seed):
	"""Un morceau de falaise, 4,6 m de large, 3 m de haut : trois à cinq blocs qui s'épaulent."""
	rng = random.Random(seed)
	b = Builder("cv_crag_%d" % i, seed, smooth_angle=math.radians(38))
	n = 3 + i % 3
	x = -2.4
	widths = [rng.uniform(0.8, 1.35) for _ in range(n)]
	total = sum(widths)
	for k in range(n):
		w = widths[k] / total * 4.8
		h = rng.uniform(2.5, 3.35)
		put(b, rng, x + w / 2, rng.uniform(-0.3, 0.25), -0.5, w * 1.12, rng.uniform(2.3, 3.0), h + 0.5, rng.uniform(-0.16, 0.16), 0.22, -0.2, 3.1)
		x += w
	# Les éboulis au pied, une marche à mi-hauteur.
	put(b, rng, rng.uniform(-1.4, 1.4), -1.35, -0.4, rng.uniform(1.4, 2.1), 1.3, rng.uniform(1.1, 1.7), rng.uniform(-0.4, 0.4), 0.1, -0.3, 2.6)
	put(b, rng, rng.uniform(-2.0, 2.0), -1.75, -0.35, 0.95, 0.85, 0.85, rng.uniform(-0.6, 0.6), 0.0, -0.3, 2.2)
	if i in (1, 3):
		tuft(b, rng, rng.uniform(-1.3, 1.3), -1.15, 1.2, 0.36)
	return b.finish()


def stack():
	"""L'aiguille : un doigt de calcaire debout dans l'eau."""
	rng = random.Random(41)
	b = Builder("cv_stack_0", 41, smooth_angle=math.radians(38))
	z = -2.8
	r = 3.0
	for k in range(5):
		h = [2.9, 2.6, 2.3, 2.0, 1.7][k]
		for a in range(3 if k < 3 else 2):
			t = a * TAU / 3 + k * 0.7
			put(b, rng, math.cos(t) * r * 0.32, math.sin(t) * r * 0.3, z, r * 1.25, r * 1.15, h, rng.uniform(0, 3), 0.0, -1.0, 8.0)
		z += h * 0.86
		r *= 0.8
	for k in range(6):
		t = k * TAU / 6 + 0.3
		put(b, rng, math.cos(t) * 3.4, math.sin(t) * 3.1, -2.8, 1.9, 1.7, rng.uniform(2.2, 3.1), rng.uniform(0, 3), 0.0, -2.0, 2.0)
	tuft(b, rng, 0.2, -0.4, z - 0.1, 0.5)
	return b.finish()


def arch():
	"""L'arche : la mer a percé la pointe. Quatorze mètres, une ouverture de six."""
	rng = random.Random(7)
	b = Builder("cv_arch_0", 7, smooth_angle=math.radians(38))
	# Les deux piliers.
	for s, w0 in ((-1, 4.4), (1, 3.4)):
		z = -2.8
		for k in range(4):
			h = 2.5
			w = w0 * (1.0 - 0.08 * k)
			put(b, rng, s * (5.1 - 0.42 * k), rng.uniform(-0.3, 0.3), z, w, 4.4 - 0.3 * k, h + 0.3, rng.uniform(-0.2, 0.2), 0.0, -1.0, 9.0)
			put(b, rng, s * (5.9 - 0.4 * k), rng.uniform(-1.4, -0.8), z, w * 0.7, 2.4, h, rng.uniform(-0.3, 0.3), 0.0, -1.0, 9.0)
			z += h * 0.9
	# Le linteau : cinq voussoirs qui se tiennent.
	for k in range(6):
		t = (k + 0.5) / 6.0
		a = math.pi * (0.16 + 0.68 * t)
		x = -math.cos(a) * 4.6
		zc = 3.6 + math.sin(a) * 2.5
		put(b, rng, x, rng.uniform(-0.25, 0.25), zc, 2.5, 3.7, 2.4, 0.0, 0.0, 2.0, 9.0)
	for k in range(5):
		put(b, rng, -4.0 + k * 2.0, rng.uniform(-0.3, 0.3), 7.1 - abs(k - 2) * 0.35, 2.5, 3.2, 1.3, rng.uniform(-0.2, 0.2), 0.0, 5.0, 9.0)
	for x in (-3.4, 0.6, 3.2):
		tuft(b, rng, x, -0.7, 8.1 - abs(x) * 0.1, 0.55)
	return b.finish()


def cave():
	"""L'entrée de la grotte : une bouche de roche, le noir derrière, une lanterne et deux étais."""
	rng = random.Random(19)
	b = Builder("cv_cave_0", 19, smooth_angle=math.radians(38))
	# Le noir : on ne voit rien de dehors.
	b.add(rbox(-1.5, 1.5, 0.5, 0.7, 0.0, 3.6, 0.0, 1), "plain", solid(DARK))
	for s in (-1, 1):
		b.add(rbox(min(s * 1.12, s * 1.3), max(s * 1.12, s * 1.3), -1.7, 0.6, 0.0, 3.2, 0.0, 1), "plain", ao(lin("#5c5043"), 0.0, 3.0, 0.4))
		z = -0.4
		for k in range(3):
			w = rng.uniform(1.8, 2.3)
			put(b, rng, s * (1.18 + w / 2 + 0.06 * k), rng.uniform(-1.2, -0.7), z, w, 3.0, 1.75, rng.uniform(-0.1, 0.1), 0.0, -0.3, 4.6)
			put(b, rng, s * (2.9 + rng.uniform(0, 0.4)), rng.uniform(-0.6, 0.0), z, 2.0, 3.0, 2.2, rng.uniform(-0.2, 0.2), 0.0, -0.3, 5.0)
			z += 1.45
		put(b, rng, s * 2.15, -2.35, -0.3, 1.5, 1.2, 1.25, s * 0.4, 0.0, -0.3, 2.4)
	# Le linteau, énorme, d'un seul bloc ; deux autres dessus.
	put(b, rng, 0.0, -0.9, 3.05, 5.0, 3.1, 1.5, 0.03, 0.0, 2.4, 5.2, bevel=0.2)
	put(b, rng, -1.5, -0.5, 4.1, 2.9, 2.6, 1.3, 0.1, 0.0, 2.6, 5.6)
	put(b, rng, 1.6, -0.6, 4.0, 2.8, 2.7, 1.2, -0.12, 0.0, 2.6, 5.6)
	# Les étais de bois et la lanterne.
	for s in (-1, 1):
		b.add(tube([(s * 0.98, -1.75, 0.0), (s * 0.98, -1.75, 2.72)], [0.1, 0.09], 8), "wood", ao(WOOD, 0, 2.8, 0.6))
	b.add(tube([(-1.2, -1.75, 2.78), (1.2, -1.75, 2.74)], [0.11, 0.11], 8), "wood", ao(WOOD, 2.4, 2.9, 0.7))
	b.add(tube([(0.62, -1.8, 2.7), (0.62, -1.8, 2.42)], [0.014, 0.014], 5), "metal", solid(IRON))
	b.add(lathe([(0.0, 2.42), (0.11, 2.4), (0.12, 2.36), (0.0, 2.36)], 10, 0.62, -1.8), "metal", solid(IRON))
	b.add(lathe([(0.0, 2.36), (0.085, 2.35), (0.1, 2.24), (0.085, 2.13), (0.0, 2.12)], 10, 0.62, -1.8), "lamp", solid(lin("#ffcf7a")))
	b.add(lathe([(0.0, 2.13), (0.11, 2.12), (0.11, 2.07), (0.0, 2.06)], 10, 0.62, -1.8), "metal", solid(IRON))
	tuft(b, rng, -1.9, -1.7, 4.6, 0.5)
	tuft(b, rng, 2.2, -1.5, 4.5, 0.42)
	return b.finish()


def tower():
	"""La Vigie de Mer : une vieille tour de guet ronde, créneaux, porte haute au bout de son escalier, fanion."""
	rng = random.Random(3)
	b = Builder("cv_tower_0", 3, smooth_angle=math.radians(40))
	st = lin("#e3c795")
	std = lin("#b99763")
	b.add(lathe([(0.0, -1.0), (4.1, -1.0), (4.0, 0.3), (3.55, 2.4), (3.3, 5.0), (3.2, 8.4), (0.0, 8.4)], 28), "stone", ao(st, -0.5, 8.0, 0.7))
	b.add(lathe([(3.2, 5.2), (3.44, 5.25), (3.44, 5.55), (3.2, 5.6)], 28), "stone", solid(std))
	# Les corbeaux et le parapet en surplomb.
	for k in range(18):
		a = k * TAU / 18
		b.add(moved(rbox(-0.16, 0.16, -0.62, 0.1, 7.6, 8.35, 0.05, 1), Matrix.Rotation(a, 4, "Z") @ T(0, -3.15, 0)), "stone", ao(std, 7.5, 8.4, 0.7))
	b.add(lathe([(3.0, 8.3), (3.8, 8.35), (3.85, 9.1), (3.4, 9.12), (3.4, 8.7), (0.0, 8.68)], 28), "stone", ao(st, 8.0, 9.1, 0.8))
	for k in range(12):
		a = (k + 0.5) * TAU / 12
		b.add(moved(rbox(-0.52, 0.52, -0.24, 0.24, 9.0, 9.95, 0.07, 2), Matrix.Rotation(a, 4, "Z") @ T(0, -3.6, 0)), "stone", ao(mix(st, LIME_W, rng.random() * 0.3), 8.8, 9.9, 0.85))
	# Des pierres plus claires, prises dans l'enduit.
	for k in range(26):
		a = rng.uniform(-1.9, 1.9)
		z = rng.uniform(0.4, 7.2)
		r = 4.02 - 0.62 * min(1.0, z / 4.6) - 0.13 * max(0.0, (z - 4.6) / 4.0)
		w = rng.uniform(0.3, 0.55)
		b.add(moved(rbox(-w / 2, w / 2, -0.09, 0.12, z, z + rng.uniform(0.18, 0.3), 0.04, 1), Matrix.Rotation(a, 4, "Z") @ T(0, -r, 0)), "stone", solid(mix(st, LIME_W if k % 3 else std, 0.5)))
	# La porte haute, son escalier de bois ; deux meurtrières.
	b.add(rbox(-0.62, 0.62, -3.72, -3.2, 2.5, 4.5, 0.08, 2), "stone", solid(std))
	b.add(rbox(-0.46, 0.46, -3.78, -3.3, 2.52, 4.32, 0.05, 1), "wood", ao(TEAL, 2.4, 4.3, 0.8))
	b.add(moved(ring(0.09, 0.02, 10, 5), T(0.24, -3.82, 3.3) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
	b.add(rbox(-0.75, 0.75, -4.9, -3.4, 2.36, 2.5, 0.03, 1), "wood", ao(WOOD, 2.2, 2.5, 0.8))
	for k in range(9):
		t = k / 9.0
		b.add(rbox(0.75 + t * 2.4, 1.1 + t * 2.4, -4.85, -3.95, 2.24 - t * 2.3, 2.34 - t * 2.3, 0.02, 1), "wood", solid(WOOD))
	for y in (-4.86, -3.94):
		b.add(tube([(0.7, y, 2.3), (3.35, y, -0.1)], [0.07, 0.07], 6), "wood", solid(WOOD_D))
	b.add(tube([(0.7, -4.86, 3.3), (3.35, -4.86, 0.9)], [0.04, 0.04], 6), "wood", solid(WOOD_D))
	for x, y, z0, z1 in ((0.7, -4.86, 2.3, 3.3), (-0.7, -4.86, 0.0, 3.3), (0.7, -4.86, 0.0, 2.4), (2.0, -4.86, 1.1, 2.1), (3.3, -4.86, -0.1, 0.95)):
		b.add(tube([(x, y, z0), (x, y, z1)], [0.05, 0.05], 6), "wood", solid(WOOD_D))
	b.add(tube([(-0.7, -4.86, 3.3), (0.7, -4.86, 3.3)], [0.04, 0.04], 6), "wood", solid(WOOD_D))
	for a, z in ((-0.75, 4.4), (0.8, 5.9), (-0.1, 6.5)):
		b.add(moved(rbox(-0.1, 0.1, -3.36, -3.0, z, z + 0.85, 0.03, 1), Matrix.Rotation(a, 4, "Z")), "plain", solid(DARK))
	# La hampe et son fanion.
	b.add(tube([(0, 0, 8.6), (0, 0, 13.0)], [0.07, 0.05], 8), "wood", solid(WHITE))
	b.add(ball(0.12, 0, 0, 13.05, 2), "metal", solid(BRASS))
	fl = bmesh.new()
	rows = []
	for i in range(8):
		t = i / 7.0
		row = []
		for s, z in ((0, 12.8), (1, 11.7 + t * 0.25)):
			for o in (0.02, -0.02):
				row.append(fl.verts.new((0.05 + t * 2.2, o + 0.14 * math.sin(t * 5.0) * t, z - (t * 0.3 if s == 0 else 0.0))))
		rows.append(row)
	for i in range(7):
		a, c = rows[i], rows[i + 1]
		fl.faces.new((a[0], a[2], c[2], c[0]))
		fl.faces.new((a[1], c[1], c[3], a[3]))
	bmesh.ops.recalc_face_normals(fl, faces=fl.faces)
	b.add(fl, "cloth", solid(RED))
	return b.finish()


def leap(i):
	"""Un plongeoir de pierre : une dalle plate qui avance au-dessus de l'eau, sa hauteur peinte dessus."""
	rng = random.Random(60 + i)
	b = Builder("cv_leap_%d" % i, i, smooth_angle=math.radians(38))
	bm = rbox(-1.35, 1.35, -1.9, 1.6, -0.5, 0.1, 0.12, 2)
	for v in bm.verts:
		# Une dalle, pas une planche : le bord n'est pas droit.
		v.co.x += 0.1 * math.sin(v.co.y * 2.1 + i)
		if v.co.y < -1.0:
			v.co.x *= 0.86
	b.add(bm, "plain", stone(rng, -0.6, 0.1, 0.1))
	put(b, rng, -0.3, 0.2, -2.0, 2.1, 1.9, 1.6, 0.2, -0.3, -2.2, 0.0)
	put(b, rng, 0.7, 0.7, -1.8, 1.5, 1.6, 1.4, -0.3, -0.2, -2.2, 0.0)
	letters(b, ["3", "6", "9"][i], 0.0, -0.45, 0.1, 0.95, [TEAL, lin("#f0a93c"), RED][i], "plain", 0.02, 1.0, True)
	for k in range(5):
		b.add(rbox(-1.0 + k * 0.42, -1.0 + k * 0.42 + 0.24, -1.72, -1.5, 0.098, 0.112, 0.0, 1), "plain", solid(WHITE if k % 2 else [TEAL, lin("#f0a93c"), RED][i]))
	return b.finish()


def wreck():
	"""La Belle-Meringue : une coque couchée sur le fond, la moitié dans le sable, des côtes à nu."""
	rng = random.Random(88)
	b = Builder("cv_wreck_0", 88, smooth_angle=math.radians(40))
	L = 11.0
	tilt = Matrix.Rotation(math.radians(24), 4, "X") @ T(0, 0, -0.1)

	def section(t):
		"""Demi-largeur et hauteur de la coque à la place t (0 : poupe, 1 : proue)."""
		w = 1.75 * (1.0 - max(0.0, (t - 0.45) / 0.55) ** 2.2) * (0.82 + 0.18 * min(1.0, t / 0.2))
		return max(0.06, w), 1.5 + 0.45 * abs(t - 0.45) ** 1.6

	def rib(t, a0, a1, n=9, off=0.0):
		w, h = section(t)
		pts = []
		for k in range(n):
			a = a0 + (a1 - a0) * k / (n - 1)
			pts.append(Vector(((t - 0.5) * L, math.sin(a) * (w + off), h - math.cos(a) * (h + off))))
		return pts
	# Les bordés : bande par bande, des planches manquent.
	bands = 11
	steps = 16
	for j in range(bands):
		a0 = -1.35 + 2.7 * j / bands
		a1 = a0 + 2.7 / bands * 0.92
		for i in range(steps):
			if rng.random() < (0.42 if j >= bands - 3 else 0.16 if j < 3 else 0.05):
				continue
			t0, t1 = i / steps, (i + 1.04) / steps
			t1 = min(1.0, t1)
			q = []
			for t in (t0, t1):
				w, h = section(t)
				for a in (a0, a1):
					for off in (0.0, 0.09):
						q.append(Vector(((t - 0.5) * L, math.sin(a) * (w + off), h - math.cos(a) * (h + off))))
			bm = bmesh.new()
			for v in q:
				bm.verts.new(v)
			bmesh.ops.convex_hull(bm, input=list(bm.verts))
			c = mix(HULL, HULL_D, rng.random() * 0.8)
			if rng.random() < 0.3:
				c = mix(c, ALGA, 0.6)
			b.add(moved(bm, tilt), "wood", ao(c, -0.4, 1.8, 0.65))
	for t in (0.08, 0.2, 0.32, 0.44, 0.56, 0.68, 0.8, 0.9):
		pts = rib(t, -1.5, 1.62 if rng.random() < 0.6 else 1.2, 9, -0.06)
		b.add(moved(tube([tuple(p) for p in pts], [0.075] * len(pts), 6), tilt), "wood", solid(mix(WOOD_D, HULL_D, 0.4)))
	# La quille, l'étrave, le mât cassé et sa vergue.
	b.add(moved(rbox(-L / 2 - 0.1, L / 2 - 0.2, -0.1, 0.1, -0.16, 0.12, 0.04, 1), tilt), "wood", solid(HULL_D))
	b.add(moved(tube([(L / 2 - 0.5, 0, 0.0), (L / 2 + 0.25, 0, 1.0), (L / 2 + 0.75, 0, 2.0)], [0.13, 0.12, 0.09], 7), tilt), "wood", solid(HULL_D))
	b.add(tube([(0.6, -0.5, 0.35), (2.2, -2.6, 0.22), (3.7, -4.6, 0.05)], [0.15, 0.13, 0.1], 8), "wood", ao(WOOD_D, 0, 0.6, 0.7))
	b.add(tube([(1.0, -3.5, 0.3), (3.4, -2.2, 0.36)], [0.07, 0.05], 7), "wood", solid(WOOD_D))
	# Du sable remonté contre la coque, des moules, des algues.
	for k in range(7):
		b.add(ball(rng.uniform(0.5, 0.95), -4.4 + k * 1.45, -1.55 + rng.uniform(-0.3, 0.3), -0.42, 2), "plain", solid(lin("#e8d6a8")))
	for k in range(12):
		b.add(ball(rng.uniform(0.05, 0.1), rng.uniform(-4.5, 4.0), rng.uniform(-1.9, -1.4), rng.uniform(0.3, 0.9), 1), "plain", solid(mix(lin("#e9dcc6"), OCHRE, rng.random())))
	return b.finish()


def amphora():
	b = Builder("cv_amphora_0", 5, smooth_angle=math.radians(50))
	prof = [(0.0, 0.0), (0.045, 0.02), (0.06, 0.1), (0.15, 0.24), (0.2, 0.4), (0.205, 0.5), (0.16, 0.62), (0.08, 0.7), (0.07, 0.8), (0.1, 0.85), (0.1, 0.9), (0.06, 0.9), (0.05, 0.8), (0.0, 0.79)]

	def clay(co, n):
		c = mix(CLAY_D, CLAY, max(0.0, min(1.0, co.z / 0.6)))
		if 0.42 < co.z < 0.47 or 0.53 < co.z < 0.555:
			c = lin("#7c3b22")
		return c
	b.add(lathe(prof, 18), "plain", clay)
	for s in (-1, 1):
		b.add(tube([(s * 0.075, 0, 0.83), (s * 0.19, 0, 0.8), (s * 0.2, 0, 0.68), (s * 0.15, 0, 0.6)], [0.022, 0.024, 0.024, 0.022], 7), "plain", solid(CLAY))
	rng = random.Random(2)
	for k in range(7):
		a = rng.uniform(0, TAU)
		z = rng.uniform(0.2, 0.6)
		b.add(ball(rng.uniform(0.02, 0.038), math.cos(a) * 0.19, math.sin(a) * 0.19, z, 1), "plain", solid(lin("#efe4cc")))
	return b.finish()


def kayak():
	b = Builder("cv_kayak_0", 6, smooth_angle=math.radians(50))
	bm = bmesh.new()
	n = 15
	rows = []
	for i in range(n):
		t = i / (n - 1) * 2 - 1
		w = 0.36 * (1 - abs(t) ** 2.6) + 0.012
		lift = 0.16 * abs(t) ** 3
		row = []
		for k in range(12):
			a = k * TAU / 12
			z = math.cos(a)
			row.append(bm.verts.new((t * 1.85, math.sin(a) * w, 0.14 + lift + (0.15 if z > 0 else 0.17) * z * (1 - 0.35 * abs(t)))))
		rows.append(row)
	for i in range(n - 1):
		for k in range(12):
			bm.faces.new((rows[i][k], rows[i][(k + 1) % 12], rows[i + 1][(k + 1) % 12], rows[i + 1][k]))
	bm.faces.new(rows[0])
	bm.faces.new(list(reversed(rows[-1])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "paint", ao(WHITE, 0.0, 0.3, 0.75))
	b.add(moved(ring(0.3, 0.035, 20, 6), T(-0.1, 0, 0.29) @ Matrix.Diagonal((1.35, 0.85, 1, 1))), "plain", solid(DARK))
	b.add(moved(lathe([(0.0, 0.0), (0.28, 0.0), (0.0, 0.004)], 18), T(-0.1, 0, 0.285) @ Matrix.Diagonal((1.3, 0.8, 1, 1))), "plain", solid(lin("#3b3a42")))
	return b.finish()


def paddle():
	"""La pagaie : tenue par le milieu, une pale à chaque bout."""
	b = Builder("cv_paddle_0", 6, smooth_angle=math.radians(50))
	b.add(tube([(-0.95, 0, 0), (0.95, 0, 0)], [0.018, 0.018], 7), "plain", solid(WHITE))
	for s in (-1, 1):
		b.add(moved(rbox(-0.2, 0.2, -0.018, 0.018, -0.09, 0.09, 0.017, 2), T(s * 1.12, 0, 0)), "paint", solid(WHITE))
	return b.finish()


def route():
	"""La voie d'escalade : une dalle debout, la face lisse, des prises blanches de magnésie, des sangles, le relais en haut.
	La face est à y = 0, le pied à z = 0 ; dix mètres."""
	rng = random.Random(77)
	b = Builder("cv_route_0", 77, smooth_angle=math.radians(38))
	for x, w, h, y in ((-1.35, 1.5, 9.0, 0.18), (0.05, 1.7, 10.4, 0.0), (1.4, 1.4, 9.5, 0.14)):
		z = -0.7
		while z < h - 0.4:
			t = min(h - z, rng.uniform(2.6, 3.7))
			bm = rbox(-w / 2 - 0.08, w / 2 + 0.08, 0.0, 1.7, 0.0, t + 0.05, 0.13, 2)
			tw = rng.uniform(-0.03, 0.03)
			for v in bm.verts:
				v.co.y += v.co.x * tw + 0.05 * math.sin(v.co.z * 1.7 + x * 3)
			b.add(moved(bm, T(x, y + rng.uniform(0.0, 0.05), z)), "plain", stone(rng, z - 0.5, z + t, 0.5))
			z += t
	# Les prises, l'une après l'autre, qui zigzaguent.
	for k in range(17):
		z = 0.7 + k * 0.54
		x = 0.05 + (0.36 if k % 2 else -0.36) + rng.uniform(-0.12, 0.12)
		b.add(ball(0.085, x, 0.03, z, 2), "plain", solid(LIME_D))
		b.add(ball(0.055, x, -0.035, z + 0.035, 1), "plain", solid(lin("#ffffff")))
	for k in range(3):
		z = 2.4 + k * 2.5
		b.add(tube([(0.62, -0.02, z), (0.62, -0.07, z - 0.05)], [0.03, 0.03], 7), "metal", solid(IRON))
		b.add(rbox(0.59, 0.65, -0.085, -0.055, z - 0.34, z - 0.05, 0.01, 1), "cloth", solid([RED, TEAL, lin("#f0a93c")][k]))
	b.add(moved(ring(0.09, 0.022, 14, 6), T(0.0, -0.1, 9.7) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(IRON))
	b.add(rbox(-0.06, 0.06, -0.09, 0.02, 9.72, 9.9, 0.02, 1), "metal", solid(IRON))
	for x, y, z, r in ((-1.7, 0.0, 6.4, 0.3), (1.6, 0.05, 4.1, 0.26), (-0.9, 0.35, 9.4, 0.34)):
		tuft(b, rng, x, y, z, r)
	return b.finish()


def knotted():
	"""La corde à nœuds des plongeurs : un pieu dans la roche, la corde passe le bord (l'origine) et pend dans l'eau, vers +x."""
	b = Builder("cv_rope_1", 78, smooth_angle=math.radians(50))
	# La paroi nue derrière elle, face au large (+x), lisse d'avoir servi ; quelques encoches pour les pieds.
	rng = random.Random(78)
	for y, w, x in ((-1.35, 1.35, -0.12), (0.0, 1.5, 0.08), (1.35, 1.35, -0.06)):
		z = -3.4
		for h in (1.5, 1.95):
			bm = rbox(-1.7 + x, x, y - w / 2 - 0.06, y + w / 2 + 0.06, z, z + h, 0.13, 2)
			tw = rng.uniform(-0.05, 0.05)
			for v in bm.verts:
				v.co.x += (v.co.y - y) * tw + 0.04 * math.sin(v.co.z * 2.1 + y * 3) - 0.05 * (v.co.z + 3.4) / 3.4
			b.add(bm, "plain", stone(rng, -2.7, 0.0, 0.4))
			z += h - 0.04
	for k in range(5):
		b.add(rbox(0.04, 0.16, (0.18 if k % 2 else -0.3), (0.42 if k % 2 else -0.06), -0.62 - 0.5 * k, -0.5 - 0.5 * k, 0.03, 1), "plain", solid(LIME_W))
	b.add(lathe([(0.0, -0.3), (0.09, -0.3), (0.085, 0.42), (0.06, 0.5), (0.0, 0.5)], 9, -1.0, 0.0), "wood", ao(WOOD, 0.0, 0.5, 0.7))
	pts = [(-0.98, 0.0, 0.2), (-0.5, 0.02, 0.1), (0.0, 0.0, 0.1), (0.16, 0.0, 0.0), (0.2, 0.01, -0.5), (0.2, -0.01, -1.6), (0.21, 0.02, -2.6), (0.24, 0.0, -3.3)]
	b.add(tube(pts, [0.036] * len(pts), 8), "plain", solid(ROPE))
	for k in range(3):
		b.add(moved(ring(0.095, 0.03, 12, 6), T(-1.0, 0.0, 0.16 + 0.055 * k)), "plain", solid(ROPE))
	for k in range(7):
		b.add(ball(0.075, 0.2, 0.0, -0.35 - 0.42 * k, 2), "plain", solid(mix(ROPE, WHITE, 0.25)))
	return b.finish()


def mending():
	"""Le filet que l'on répare, étalé des genoux jusque par terre (vers +x), et la caisse où l'on est assis (l'origine)."""
	b = Builder("cv_mending_0", 79, smooth_angle=math.radians(50))
	for k in range(4):
		b.add(rbox(-0.3, 0.3, -0.27, 0.27, 0.02 + k * 0.105, 0.02 + k * 0.105 + 0.085, 0.012, 1), "wood", ao(mix(WOOD, WOOD_D, 0.2 * (k % 2)), 0.0, 0.42, 0.7))
	for x in (-0.24, 0.24):
		for y in (-0.21, 0.21):
			b.add(rbox(x - 0.03, x + 0.03, y - 0.03, y + 0.03, 0.0, 0.42, 0.006, 1), "wood", solid(WOOD_D))

	def drape(u, v):
		"""u : de la ceinture vers l'avant (0 … 1) ; v : d'un bord à l'autre (-1 … 1)."""
		x = 0.16 + 1.5 * u
		z = 0.6 - 0.03 * v * v
		if x > 0.52:
			z = max(0.035, 0.6 - (x - 0.52) * 2.6) + 0.02 * math.sin(v * 9 + u * 14)
		wide = 0.3 + 0.55 * u
		if z < 0.1:
			z += 0.05 * max(0.0, math.sin(u * 17 + v * 5))
		return Vector((x, v * wide + 0.05 * math.sin(u * 7), z))
	# Les mailles : de fins rubans, posés à plat.
	def ribbon(pts, across):
		bm = bmesh.new()
		row = [(bm.verts.new(p - across * 0.012), bm.verts.new(p + across * 0.012)) for p in pts]
		for i in range(len(row) - 1):
			bm.faces.new((row[i][0], row[i][1], row[i + 1][1], row[i + 1][0]))
		bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
		bm.normal_update()
		if sum(f.normal.z for f in bm.faces) < 0:
			bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
		return bm
	n = 15
	for k in range(n):
		v = -1 + 2 * k / (n - 1)
		b.add(ribbon([drape(i / 13, v) for i in range(14)], Vector((0, 1, 0))), "plain", solid(TEAL))
	for k in range(19):
		u = k / 18
		b.add(ribbon([drape(u, -1 + 2 * i / 9) for i in range(10)], Vector((1, 0, -0.4)).normalized()), "plain", solid(TEAL))
	edge = [drape(i / 11, 1.0) for i in range(12)]
	b.add(tube(edge, [0.018] * 12, 6), "plain", solid(ROPE))
	for i in (2, 5, 7, 9, 11):
		p = edge[i]
		b.add(ball(0.055, p.x, p.y, p.z + 0.02, 2), "plain", solid(lin("#f0823c")))
	return b.finish()


def fish():
	"""Un petit sar : corps en amande aplati, bande sombre près de la queue ; il regarde vers x."""
	b = Builder("cv_fish_0", 31, smooth_angle=math.radians(60))
	bm = bmesh.new()
	n, m = 9, 8
	rows = []
	for i in range(n):
		t = i / (n - 1)
		r = 0.105 * math.sin(math.pi * min(1.0, t * 0.93 + 0.05)) ** 0.8
		x = 0.2 - 0.4 * t
		rows.append([bm.verts.new((x, math.cos(2 * math.pi * k / m) * r * 0.42, math.sin(2 * math.pi * k / m) * r)) for k in range(m)])
	for i in range(n - 1):
		for k in range(m):
			bm.faces.new((rows[i][k], rows[i][(k + 1) % m], rows[i + 1][(k + 1) % m], rows[i + 1][k]))
	bm.faces.new(list(reversed(rows[0])))
	bm.faces.new(rows[-1])
	bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))

	def scales(co, _n):
		if -0.17 < co.x < -0.1:
			return lin("#2f3a44")
		return mix(lin("#e8ecec"), lin("#7f98a6"), max(0.0, min(1.0, 0.5 + co.z * 6)))
	b.add(bm, "plain", scales)
	for s in (1, -1):
		bm = bmesh.new()
		vs = [bm.verts.new(q) for q in ((-0.18, 0.0, 0.0), (-0.31, 0.012 * s, 0.1 * s), (-0.27, 0.0, 0.01 * s), (-0.31, -0.012 * s, 0.1 * s))]
		bmesh.ops.convex_hull(bm, input=vs)
		b.add(bm, "plain", solid(lin("#e2b23c")))
	bm = bmesh.new()
	vs = [bm.verts.new(q) for q in ((0.08, 0.0, 0.08), (-0.12, 0.0, 0.06), (-0.06, 0.012, 0.135), (-0.06, -0.012, 0.135))]
	bmesh.ops.convex_hull(bm, input=vs)
	b.add(bm, "plain", solid(lin("#e2b23c")))
	b.finish()


def buoy():
	"""La bouée des plongeurs et son pavillon ; le zéro est au niveau de l'eau."""
	b = Builder("cv_buoy_0", 6, smooth_angle=math.radians(50))
	b.add(lathe([(0.0, -0.25), (0.26, -0.2), (0.36, 0.0), (0.3, 0.2), (0.12, 0.34), (0.0, 0.36)], 18), "plain", ao(RED, -0.2, 0.4, 0.75))
	b.add(tube([(0, 0, 0.3), (0, 0, 1.5)], [0.025, 0.02], 7), "metal", solid(WHITE))
	b.add(rbox(0.02, 0.72, -0.012, 0.012, 1.0, 1.48, 0.01, 1), "cloth", solid(RED))
	bm = bmesh.new()
	for x, z in ((0.03, 1.47), (0.16, 1.47), (0.71, 1.01), (0.58, 1.01)):
		for y in (-0.018, 0.018):
			bm.verts.new((x, y, z))
	bmesh.ops.convex_hull(bm, input=list(bm.verts))
	b.add(bm, "cloth", solid(WHITE))
	return b.finish()


def jetstand():
	"""Le comptoir des jet-skis : un panneau de bois peint, une vague et un sillage découpés, trois gilets pendus dessous,
	une bouée au pied."""
	b = Builder("cv_jets_0", 6, smooth_angle=math.radians(50))
	navy = lin("#21485c")
	coral = lin("#e5673f")
	sun = lin("#f3b53c")
	for s in (-1, 1):
		b.add(tube([(s * 1.02, 0, 0), (s * 1.02, 0, 2.28)], [0.055, 0.045], 9), "plain", ao(WOOD, 0, 1.4, 0.7))
		b.add(ball(0.075, s * 1.02, 0, 2.31, 2), "plain", solid(WHITE))
		b.add(rbox(s * 1.02 - 0.17, s * 1.02 + 0.17, -0.2, 0.2, 0, 0.09, 0.03, 2), "plain", ao(WOOD_D, 0, 0.1, 0.8))
	for k in range(4):
		z = 1.42 + k * 0.2
		b.add(rbox(-1.2, 1.2, -0.075, -0.02, z, z + 0.192, 0.016, 2), "plain", solid(navy if k > 0 else coral))
	letters(b, "JET-SKI", 0.12, -0.085, 1.7, 0.42, WHITE, "plain", 0.035, 1.04)
	# La vague : trois crêtes rondes devant la planche du bas.
	for k in range(5):
		b.add(moved(ring(0.12, 0.03, 16, 6), T(-0.96 + k * 0.48, -0.085, 1.5) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Diagonal((1.7, 0.62, 1, 1))), "plain", solid(WHITE))
	b.add(moved(ball(0.17, 0, 0, 0, 3), T(-0.96, -0.075, 1.92) @ Matrix.Diagonal((1, 0.22, 1, 1))), "plain", solid(sun))
	# Trois gilets de sauvetage pendus à la barre.
	b.add(tube([(-1.02, 0, 1.26), (1.02, 0, 1.26)], [0.025, 0.025], 7), "metal", solid(IRON))
	for k, col in enumerate((coral, sun, lin("#2f9aa6"))):
		x = -0.62 + k * 0.62
		for s in (-1, 1):
			b.add(moved(rbox(-0.1, 0.1, -0.075, 0.075, 0.0, 0.5, 0.05, 3), T(x + s * 0.115, -0.02, 0.68) @ Matrix.Rotation(s * 0.06, 4, "Y")), "cloth", ao(col, 0.6, 1.2, 0.75))
			b.add(tube([(x + s * 0.1, -0.02, 1.15), (x + s * 0.03, 0, 1.28)], [0.02, 0.018], 6), "cloth", solid(col))
		b.add(rbox(x - 0.22, x + 0.22, -0.105, 0.065, 0.86, 0.905, 0.012, 1), "plain", solid(DARK))
		b.add(rbox(x - 0.035, x + 0.035, -0.125, -0.09, 0.85, 0.915, 0.01, 1), "plain", solid(WHITE))
	b.add(moved(ring(0.27, 0.085, 22, 9), T(0.78, -0.2, 0.33) @ Matrix.Rotation(math.radians(74), 4, "X")), "plain", solid(WHITE))
	for a in range(4):
		t = a * TAU / 4 + 0.5
		c = Vector((0.27 * math.cos(t), 0.27 * math.sin(t), 0))
		b.add(moved(ball(0.095, 0, 0, 0, 2), T(0.78, -0.2, 0.33) @ Matrix.Rotation(math.radians(74), 4, "X") @ T(*c)), "plain", solid(coral))
	return b.finish()


def anchor():
	"""Le piton et sa corde : la voie d'escalade de la falaise."""
	b = Builder("cv_rope_0", 6, smooth_angle=math.radians(50))
	b.add(tube([(0, 0, 0.0), (0.02, -0.03, 0.5), (0, 0, 1.0)], [0.018, 0.018, 0.018], 6), "plain", solid(lin("#e85f8a")))
	return b.finish()


def cave_wall(i):
	"""Un pan de la grotte vu de dedans, 2,6 × 4,5 m : des blocs, une corniche, des coulées d'ocre ; le dos est à y = 0."""
	rng = random.Random(210 + i)
	b = Builder("cv_wall_%d" % i, 210 + i, smooth_angle=math.radians(38))
	z = -0.2
	for row in range(4):
		h = [1.35, 1.2, 1.15, 1.3][row]
		x = -1.34
		n = 1 + (row + i) % 3
		sizes = [rng.uniform(0.6, 1.4) for _ in range(n)]
		for k in range(n):
			w = 2.68 * sizes[k] / sum(sizes)
			d = 0.66 - 0.07 * row + rng.uniform(-0.2, 0.2)
			up = rng.uniform(-0.3, 0.3) if row else 0.0
			one = moved(block(rng, w * 1.14, d, h * 1.35, 0.05, bevel=0.12), T(x + w / 2, -d / 2 + 0.1, z + up) @ Matrix.Rotation(rng.uniform(-0.13, 0.13), 4, "Y") @ Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "Z"))
			b.add(one, "plain", stone(rng, -0.4, 5.2, 0.75))
			x += w
		z += h
	if i == 1:
		put(b, rng, 0.4, -0.62, -0.2, 1.0, 0.7, 0.75, 0.3, 0.0, -0.4, 2.4, 0.6, 0.1)
	return b.finish()


def pillar():
	"""Un pilier de roche, là où la voûte n'a pas cédé : on se cache derrière."""
	rng = random.Random(233)
	b = Builder("cv_pillar_0", 233, smooth_angle=math.radians(38))
	# Coupé à hauteur d'homme : vu d'en haut, plus grand, il cacherait celui qui passe derrière.
	z = -0.2
	for k in range(2):
		r = [1.05, 0.8][k]
		h = [1.05, 0.78][k]
		for a in range(3):
			t = a * TAU / 3 + k * 0.8
			put(b, rng, math.cos(t) * r * 0.42, math.sin(t) * r * 0.42, z, r * 1.15, r * 1.1, h * rng.uniform(0.95, 1.2), rng.uniform(0, 3), 0.0, -0.6, 2.6, 0.7, 0.1)
		z += h * 0.95
	for x, y, r, h in ((0.1, 0.05, 0.2, 0.42), (-0.3, -0.12, 0.13, 0.26), (0.36, -0.2, 0.11, 0.2)):
		b.add(lathe([(r * 1.2, 1.5), (r, 1.7), (r * 0.7, 1.62 + h * 0.6), (r * 0.3, 1.64 + h * 0.9), (0.0, 1.66 + h)], 10, x, y), "plain", solid(mix(LIME, OCHRE, 0.2)))
	return b.finish()


def spikes():
	"""Un bouquet de stalagmites, luisantes d'eau."""
	rng = random.Random(247)
	b = Builder("cv_spikes_0", 247, smooth_angle=math.radians(50))
	for x, y, r, h in ((0, 0.1, 0.27, 1.45), (-0.42, -0.1, 0.2, 0.86), (0.4, -0.16, 0.22, 1.02), (0.08, -0.42, 0.14, 0.5), (-0.2, 0.42, 0.18, 0.7)):
		prof = [(r * 1.25, -0.05)] + [(r * (1.0 - t) ** 0.75 * (1.0 + 0.09 * math.sin(t * 19.0)), h * t) for t in (0.08, 0.22, 0.36, 0.5, 0.64, 0.78, 0.9)] + [(0.0, h)]
		b.add(lathe(prof, 12, x, y), "plain", ao(mix(LIME, OCHRE, 0.12 + 0.2 * rng.random()), 0.0, h * 0.8, 0.55))
	return b.finish()


def basin():
	"""La calanque souterraine, 9 × 8,4 m : la mer entre par un siphon ; une barque y attend, un appontement de planches."""
	rng = random.Random(251)
	b = Builder("cv_basin_0", 251, smooth_angle=math.radians(38))
	W, D = 4.5, 4.2

	def shore(a, f):
		"""Le contour, un galet plutôt qu'un rectangle ; f : part de la taille."""
		c, s = math.cos(a), math.sin(a)
		q = (abs(c) ** 3.2 + abs(s) ** 3.2) ** (-1 / 3.2)
		q *= 1.0 + 0.035 * math.sin(a * 3 + 1) + 0.025 * math.sin(a * 5)
		return c * q * W * 0.955 * f, s * q * D * 0.955 * f
	for f, z, col in ((1.0, 0.05, "#14707c"), (0.82, 0.062, "#1f979c"), (0.6, 0.072, "#38b9b6"), (0.36, 0.08, "#5fd2c8")):
		bm = bmesh.new()
		for zz in (-0.02, z):
			for k in range(56):
				bm.verts.new((*shore(k * TAU / 56, f), zz))
		bmesh.ops.convex_hull(bm, input=list(bm.verts))
		b.add(bm, "plain", solid(lin(col)))
	for k in range(13):
		a = rng.uniform(0, TAU)
		x, y = shore(a, rng.uniform(0.2, 0.75))
		w = rng.uniform(0.25, 0.6)
		b.add(rbox(x - w, x + w, y - 0.022, y + 0.022, 0.08, 0.088, 0.0, 1), "plain", solid(lin("#c9f5ea")))
	# Le bord : des pierres rondes, plates, mouillées ; ouvert côté appontement (l'est, vers +x).
	for k in range(34):
		a = (k + 0.5) * TAU / 34
		x, y = shore(a, 0.985)
		if x > 3.0 and abs(y + 0.4) < 1.25:
			continue
		x1, y1 = shore(a + 0.05, 0.985)
		put(b, rng, x, y, -0.1, rng.uniform(0.75, 1.05), rng.uniform(0.5, 0.75), rng.uniform(0.28, 0.5), math.atan2(y1 - y, x1 - x) + rng.uniform(-0.15, 0.15), 0.0, -0.3, 0.6, 0.3, 0.09)
	# L'appontement.
	for k in range(9):
		b.add(rbox(W - 2.55 + k * 0.29, W - 2.3 + k * 0.29, -1.45, 0.65, 0.3, 0.37, 0.02, 1), "wood", solid(mix(WOOD, WOOD_D, rng.random() * 0.4)))
	for x in (W - 2.45, W - 0.2):
		for y in (-1.35, 0.55):
			b.add(tube([(x, y, 0.0), (x, y, 0.72)], [0.07, 0.07], 8), "wood", ao(WOOD_D, 0, 0.7, 0.6))
	b.add(tube([(W - 2.45, 0.55, 0.62), (W - 3.0, 0.9, 0.42), (W - 3.4, 1.2, 0.5)], [0.02, 0.02, 0.02], 6), "plain", solid(WHITE))
	return b.finish()


def lantern():
	"""Une lanterne tempête sur son piquet."""
	b = Builder("cv_lantern_0", 262, smooth_angle=math.radians(50))
	b.add(tube([(0, 0, 0), (0, 0, 1.75)], [0.05, 0.04], 8), "wood", ao(WOOD_D, 0, 1.7, 0.6))
	b.add(tube([(0, 0, 1.68), (0.0, -0.3, 1.78)], [0.025, 0.02], 6), "metal", solid(IRON))
	b.add(lathe([(0.0, 0.0), (0.17, 0.0), (0.15, 0.05), (0.06, 0.1), (0.0, 0.1)], 12), "plain", solid(LIME_D))
	b.add(lathe([(0.0, 1.76), (0.1, 1.72), (0.13, 1.66), (0.0, 1.66)], 12, 0, -0.3), "metal", solid(IRON))
	b.add(lathe([(0.0, 1.66), (0.1, 1.65), (0.125, 1.52), (0.1, 1.4), (0.0, 1.39)], 12, 0, -0.3), "lamp", solid(lin("#ffcf7a")))
	b.add(lathe([(0.0, 1.4), (0.13, 1.4), (0.13, 1.34), (0.0, 1.33)], 12, 0, -0.3), "metal", solid(IRON))
	return b.finish()


def chest():
	"""Le coffre du Mérou : une malle de marine ferrée ; le couvercle est à part, sa charnière au fond."""
	b = Builder("cv_chest_0", 270, smooth_angle=math.radians(40))
	W, D, H = 0.62, 0.4, 0.55
	b.add(rbox(-W, W, -D, D, 0.06, H, 0.03, 1), "wood", ao(lin("#7a4a2a"), 0.0, H, 0.65))
	b.add(rbox(-W + 0.07, W - 0.07, -D + 0.07, D - 0.07, H - 0.06, H + 0.004, 0.0, 1), "plain", solid(DARK))
	for k in range(10):
		x, y = -0.42 + 0.21 * (k % 5), -0.13 + 0.26 * (k // 5)
		b.add(rbox(x - 0.09, x + 0.09, y - 0.1, y + 0.1, H - 0.02, H + 0.035 + 0.02 * (k % 3), 0.012, 1), "plain", solid(lin("#8fbf7a") if k % 3 else lin("#e7c85a")))
	for x in (-W + 0.1, 0.0, W - 0.1):
		b.add(rbox(x - 0.045, x + 0.045, -D - 0.018, D + 0.018, 0.04, H + 0.005, 0.01, 1), "metal", solid(IRON))
	b.add(rbox(-W - 0.02, W + 0.02, -D - 0.02, D + 0.02, 0.0, 0.09, 0.02, 1), "metal", solid(IRON))
	b.finish()
	b = Builder("cv_chest_lid_0", 271, smooth_angle=math.radians(40))
	# (Origine sur la charnière : le couvercle avance vers -y.)
	prof = []
	for k in range(9):
		a = math.pi * k / 8
		prof.append((-D + math.cos(a) * D, math.sin(a) * 0.24))
	bm = bmesh.new()
	for x in (-W, W):
		for y, z in prof:
			bm.verts.new((x, y, z))
		bm.verts.new((x, 0.0, -0.02))
		bm.verts.new((x, -2 * D, -0.02))
	bmesh.ops.convex_hull(bm, input=list(bm.verts))
	b.add(bm, "wood", ao(lin("#8a5631"), -0.05, 0.25, 0.75))
	for x in (-W + 0.1, 0.0, W - 0.1):
		bm = bmesh.new()
		for xx in (x - 0.05, x + 0.05):
			for y, z in prof:
				bm.verts.new((xx, -D + (y + D) * 1.05, z * 1.09))
			bm.verts.new((xx, 0.015, -0.025))
			bm.verts.new((xx, -2 * D - 0.015, -0.025))
		bmesh.ops.convex_hull(bm, input=list(bm.verts))
		b.add(bm, "metal", solid(IRON))
	b.add(rbox(-0.09, 0.09, -2 * D - 0.06, -2 * D, -0.14, 0.05, 0.02, 1), "metal", solid(BRASS))
	return b.finish()


def mask():
	"""Le masque de plongée : la vitre devant (-y), la sangle ; il se pose sur les yeux."""
	b = Builder("cv_mask_0", 280, smooth_angle=math.radians(50))
	b.add(moved(rbox(-0.2, 0.2, -0.05, 0.05, -0.1, 0.1, 0.045, 3), T(0, 0, 0)), "paint", solid(WHITE))
	b.add(rbox(-0.165, 0.165, -0.066, -0.04, -0.07, 0.072, 0.02, 2), "glass", solid(lin("#9adfe6")))
	b.add(tube([(0.2, 0.0, 0.0), (0.2, 0.05, -0.02)], [0.02, 0.02], 6), "plain", solid(DARK))
	b.add(tube([(0.19, 0.02, -0.06), (0.25, 0.06, 0.0), (0.27, 0.1, 0.2), (0.27, 0.1, 0.36)], [0.022, 0.022, 0.022, 0.022], 8), "paint", solid(WHITE))
	b.add(lathe([(0.0, 0.3), (0.03, 0.3), (0.03, 0.38), (0.0, 0.38)], 8, 0.27, 0.1), "plain", solid(lin("#f0a93c")))
	return b.finish()


def fin():
	"""Une palme : le chausson au talon, la voilure vers l'avant (-y)."""
	b = Builder("cv_fin_0", 284, smooth_angle=math.radians(50))
	b.add(rbox(-0.075, 0.075, -0.13, 0.08, -0.03, 0.05, 0.03, 2), "plain", solid(DARK))
	bm = bmesh.new()
	for x, y in ((-0.06, -0.08), (0.06, -0.08), (0.15, -0.5), (0.1, -0.56), (0.0, -0.52), (-0.1, -0.56), (-0.15, -0.5)):
		for z in (-0.014, 0.014):
			bm.verts.new((x, y, z))
	bmesh.ops.convex_hull(bm, input=list(bm.verts))
	b.add(bm, "paint", solid(WHITE))
	for x in (-0.09, 0.0, 0.09):
		b.add(tube([(x * 0.6, -0.1, 0.018), (x * 1.35, -0.48, 0.018)], [0.012, 0.008], 6), "paint", solid(lin("#dfe7e4")))
	return b.finish()


def basket():
	"""Le filet pendu sous la bouée : un cerceau, des mailles ; les amphores s'y posent. Le zéro est au cerceau."""
	b = Builder("cv_net_0", 288, smooth_angle=math.radians(50))
	b.add(ring(0.62, 0.035, 24, 7), "plain", solid(lin("#f0a93c")))
	for k in range(14):
		a = k * TAU / 14
		c, s = math.cos(a), math.sin(a)
		b.add(tube([(c * 0.62, s * 0.62, 0), (c * 0.6, s * 0.6, -0.35), (c * 0.42, s * 0.42, -0.62), (0, 0, -0.74)], [0.012] * 4, 5), "plain", solid(lin("#e9dcc0")))
	for r, z in ((0.61, -0.2), (0.55, -0.42), (0.38, -0.65)):
		b.add(moved(ring(r, 0.012, 24, 5), T(0, 0, z)), "plain", solid(lin("#e9dcc0")))
	return b.finish()


def bench_work():
	"""L'établi de la plongeuse : un tréteau, une amphore qu'on brosse, des tessons étiquetés, une lampe."""
	b = Builder("cv_table_0", 292, smooth_angle=math.radians(40))
	b.add(rbox(-1.0, 1.0, -0.4, 0.4, 0.74, 0.8, 0.02, 1), "wood", ao(WOOD, 0.6, 0.8, 0.85))
	for x in (-0.75, 0.75):
		for s in (-1, 1):
			b.add(tube([(x, s * 0.34, 0.0), (x, s * 0.12, 0.75)], [0.035, 0.035], 6), "wood", solid(WOOD_D))
	b.add(rbox(-0.95, 0.15, -0.36, 0.32, 0.8, 0.812, 0.0, 1), "cloth", solid(lin("#e8eef0")))
	for k, (x, y, r) in enumerate(((-0.75, -0.12, 0.09), (-0.52, 0.12, 0.07), (-0.3, -0.1, 0.1), (-0.05, 0.1, 0.06))):
		b.add(moved(lathe([(0.0, 0.0), (r, 0.0), (r * 0.8, 0.05), (r * 0.5, 0.05), (0.0, 0.02)], 7), T(x, y, 0.812)), "plain", solid(mix(CLAY, CLAY_D, k * 0.25)))
		b.add(rbox(x - 0.04, x + 0.04, y - 0.17, y - 0.12, 0.812, 0.82, 0.0, 1), "plain", solid(WHITE))
	b.add(rbox(0.35, 0.85, -0.3, 0.05, 0.8, 0.84, 0.01, 1), "plain", solid(lin("#3f7f8a")))
	b.add(rbox(0.38, 0.82, -0.27, 0.02, 0.84, 0.845, 0.0, 1), "plain", solid(WHITE))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for i in range(2):
		cave_wall(i)
	pillar()
	spikes()
	basin()
	lantern()
	chest()
	mask()
	fin()
	basket()
	bench_work()
	for i in range(4):
		crag(i, 100 + i * 7)
	stack()
	arch()
	cave()
	tower()
	for i in range(3):
		leap(i)
	wreck()
	amphora()
	kayak()
	paddle()
	buoy()
	jetstand()
	fish()
	route()
	knotted()
	mending()
	anchor()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


main()
