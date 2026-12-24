# Le Grand Hôtel des Guimauves et son casino (étape 41, lot E) : le palace face à la mer (deux tourelles à dôme, stores rayés,
# toit de zinc), le porche à marquise, puis les tables de jeu, les machines à sous et le mobilier du hall. Tout est sculpté
# par script, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python palace.py <sortie.glb> avec le module bpy)
#
# Repères : façade vers Blender -y, origine au sol, au milieu.
import math
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
import bmesh
from mathutils import Matrix, Vector
from plants import lin, scale_col, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao  # noqa: E402
from rooms import ball, moved, bottle, WALNUT, WALNUT_D, BRASS, BRASS_D, CREAM, MARBLE, DARK, STEEL  # noqa: E402
from halls import box, tube, ring, lathe  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "palace_kit.glb"
WALL = lin("#f6e3c4")
STONE = lin("#fbf3e2")
ZINC = lin("#4f97a0")
ZINC_D = lin("#33707c")
GOLD = lin("#efb540")
GLASS = lin("#8fb8c4")
CORAL = lin("#e0614e")
IVORY = lin("#fbf4e4")
BAIZE = lin("#2f7d5b")
BAIZE_D = lin("#225f47")
WINE = lin("#8d2b45")
PLUM = lin("#5a2a55")

HW, HD = 15.2, 8.8
GF, UP = 4.4, 3.25
TOP = GF + 3 * UP


def flat(b, x, y, z, w, d, h, col, mat="plain", r=0.0):
	b.add(rbox(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z, z + h, r, 1), mat, solid(col))


def spin(piece, a, at):
	"""Pièce dessinée face au sud, tournée de a autour de la verticale et posée en at."""
	return moved(piece, Matrix.Translation(at) @ Matrix.Rotation(a, 4, "Z"))


FONT = None


def letters(b, text, x, y, z, size, col, mat="lamp", depth=0.12, spread=1.0, lying=False):
	"""Des lettres en volume, dans la police du jeu, debout face au sud (ou couchées au sol), centrées en x."""
	global FONT
	if FONT is None:
		FONT = bpy.data.fonts.load(__file__.rsplit("/", 3)[0] + "/assets/fonts/Fredoka-SemiBold.ttf")
	cu = bpy.data.curves.new("texte", "FONT")
	cu.body = text
	cu.font = FONT
	cu.size = size
	cu.extrude = depth / 2.0
	cu.align_x = "CENTER"
	cu.space_character = spread
	cu.resolution_u = 2
	ob = bpy.data.objects.new("texte", cu)
	bpy.context.scene.collection.objects.link(ob)
	me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
	bm = bmesh.new()
	bm.from_mesh(me)
	bpy.data.objects.remove(ob)
	bpy.data.meshes.remove(me)
	b.add(moved(bm, Matrix.Translation((x, y, z)) @ Matrix.Rotation(0.0 if lying else math.pi / 2, 4, "X")), mat, solid(col))


def bay(b, at, a, wide=1.5, tall=2.2, awning=None, balcony=False):
	"""Une fenêtre cintrée dans son cadre de pierre ; store rayé, garde-corps."""
	def put(piece, mat, col):
		b.add(spin(piece, a, at), mat, col)
	put(rbox(-wide / 2 - 0.16, wide / 2 + 0.16, -0.1, 0.05, -0.12, tall + 0.34, 0.0), "plain", solid(STONE))
	put(rbox(-wide / 2, wide / 2, -0.13, 0.0, 0.02, tall, 0.0), "glass", solid(GLASS))
	put(rbox(-0.045, 0.045, -0.165, 0.0, 0.02, tall, 0.0), "plain", solid(STONE))
	put(rbox(-wide / 2, wide / 2, -0.16, 0.0, tall * 0.68, tall * 0.68 + 0.07, 0.0), "plain", solid(STONE))
	if awning is not None:
		n = 5
		for k in range(n):
			x0 = -wide / 2 - 0.14 + (wide + 0.28) * k / n
			x1 = x0 + (wide + 0.28) / n
			p = rbox(x0, x1, -0.78, -0.06, tall * 0.62, tall * 0.62 + 0.05, 0.0)
			for v in p.verts:
				if v.co.y > -0.4:
					v.co.z += 0.52
			put(p, "plain", solid(awning if k % 2 == 0 else IVORY))
			put(rbox(x0, x1, -0.79, -0.76, tall * 0.62 - 0.15, tall * 0.62 + 0.05, 0.0), "plain", solid(awning if k % 2 == 0 else IVORY))
	if balcony:
		put(rbox(-wide / 2 - 0.35, wide / 2 + 0.35, -0.85, 0.0, -0.28, -0.1, 0.0), "plain", solid(STONE))
		put(rbox(-wide / 2 - 0.33, wide / 2 + 0.33, -0.84, -0.78, 0.62, 0.7, 0.0), "metal", solid(ZINC_D))
		for k in range(6):
			x = -wide / 2 - 0.3 + (wide + 0.6) * k / 5
			put(rbox(x - 0.025, x + 0.025, -0.83, -0.79, -0.1, 0.64, 0.0), "metal", solid(ZINC_D))


def dome(b, x, y, z, r, seg=18):
	"""Un dôme de zinc à côtes, sa lanterne et son épi doré."""
	prof = [(r * 1.1, 0.0), (r * 1.12, 0.16), (r * 1.0, 0.24), (r * 1.02, 0.7), (r * 0.94, 1.35), (r * 0.72, 2.0), (r * 0.42, 2.48), (r * 0.2, 2.66), (0.0, 2.7)]
	bm = lathe(prof, seg, x, y, z)
	b.add(bm, "plain", lambda co, n: mix(ZINC_D, scale_col(ZINC, 1.12), max(0.0, min(1.0, 0.5 + 0.55 * n.z - 0.3 * n.y))))
	for k in range(8):
		a = math.tau * k / 8 + 0.2
		pts = [(x + math.cos(a) * q * 1.01, y + math.sin(a) * q * 1.01, z + h) for q, h in prof[3:-1]]
		b.add(tube(pts, [0.05] * len(pts), 5), "plain", solid(scale_col(ZINC, 1.18)))
	b.add(lathe([(0.36, 0.0), (0.36, 0.1), (0.26, 0.14), (0.26, 0.6), (0.34, 0.66), (0.2, 0.86), (0.0, 0.95)], 10, x, y, z + 2.62), "plain", solid(STONE))
	b.add(lathe([(0.27, 0.0), (0.27, 0.42)], 10, x, y, z + 2.78), "lamp", solid(lin("#ffd98a")))
	b.add(tube([(x, y, z + 3.5), (x, y, z + 4.5)], [0.05, 0.03], 6), "metal", solid(GOLD))
	b.add(ball(0.16, x, y, z + 4.05, 2), "metal", solid(GOLD))


def palace(lite=False):
	"""lite : vu de loin (les volumes, les vitres en bandes, sans balcons ni stores)."""
	b = Builder("gh_palace_far_0" if lite else "gh_palace_0", 501, smooth_angle=0.7)
	wall = lambda co, n: mix(scale_col(WALL, 0.74), WALL, max(0.0, min(1.0, (co.z + 0.4) / 2.4)))
	b.add(rbox(-HW, HW, -HD, HD, -0.4, TOP, 0.12, 2), "plaster", wall)
	# L'avant-corps du milieu, un peu plus haut, avec son fronton arrondi.
	b.add(rbox(-4.4, 4.4, -HD - 0.55, -HD + 0.4, -0.4, TOP + 1.0, 0.1, 2), "plaster", wall)
	pts = []
	for k in range(13):
		a = math.pi * k / 12
		pts.append((-math.cos(a) * 4.4, -HD - 0.3, TOP + 1.0 + math.sin(a) * 1.7))
	b.add(tube(pts, [0.2] * 13, 7), "plain", solid(STONE))
	bm = lathe([(0.0, -0.35), (4.3, -0.35), (4.3, 0.35), (0.0, 0.35)], 28)
	for v in bm.verts:
		v.co = Vector((v.co.x, v.co.z, max(0.0, v.co.y) * 0.4))
	b.add(moved(bm, Matrix.Translation((0, -HD - 0.18, TOP + 1.0))), "plaster", solid(WALL))
	# Une grande coquille d'or au fronton.
	for k in range(9):
		a = math.pi * (0.1 + 0.8 * k / 8)
		b.add(tube([(0, -HD - 0.58, TOP + 1.12), (-math.cos(a) * 1.25, -HD - 0.62, TOP + 1.12 + math.sin(a) * 1.05)], [0.05, 0.15], 6), "metal", solid(GOLD))
	b.add(ball(0.2, 0, -HD - 0.62, TOP + 1.12, 2), "metal", solid(GOLD))
	# Soubassement, bandeaux, corniche à modillons.
	flat(b, 0, 0, -0.4, HW * 2 + 0.2, HD * 2 + 0.2, 1.0, scale_col(STONE, 0.78), "plain", 0.05)
	for z, out, h in ((GF - 0.12, 0.16, 0.22), (GF + UP - 0.08, 0.08, 0.12), (GF + 2 * UP - 0.08, 0.08, 0.12)):
		flat(b, 0, 0, z, (HW + out) * 2, (HD + out) * 2, h, STONE)
		flat(b, 0, -HD - 0.2, z, 8.8 + out * 2, 0.9 + out, h, STONE)
	flat(b, 0, 0, TOP - 0.2, HW * 2 + 0.9, HD * 2 + 0.9, 0.3, STONE, "plain", 0.06)
	for k in range(0 if lite else 41):
		x = -HW + 0.4 + (HW * 2 - 0.8) * k / 40
		if abs(x) > 4.6:
			flat(b, x, -HD - 0.24, TOP - 0.46, 0.18, 0.4, 0.26, STONE)
	# Chaînes d'angle.
	for sx in (-1, 1):
		for k in range(0 if lite else 12):
			z = 0.7 + k * 1.02
			if z < TOP - 1.0:
				flat(b, sx * (4.4 - (0.3 if k % 2 else 0.22)), -HD - 0.55, z, 0.62 if k % 2 else 0.46, 0.12, 0.78, STONE, "plain", 0.02)
	# Les fenêtres : rez-de-chaussée en grandes arcades, trois étages.
	front = [-13.6 + 2.2 * k for k in range(13)]
	for k, x in enumerate(front):
		mid = abs(x) < 4.3
		y = -HD - (0.55 if mid else 0.0)
		if abs(x) > 12.6:
			continue
		if lite:
			for f in range(4):
				z = 0.8 if f == 0 else GF + (f - 1) * UP + 0.5
				if f or not mid:
					flat(b, x, y - 0.04, z, 1.3, 0.1, 2.1, GLASS, "glass")
				if f in (1, 2):
					flat(b, x, y - 0.3, z + 1.4, 1.5, 0.5, 0.3, CORAL)
			continue
		if not mid:
			bay(b, (x, y, 0.75), 0.0, 1.45, 2.7)
		for f in range(3):
			bay(b, (x, y, GF + f * UP + 0.5), 0.0, 1.25, 2.05, CORAL if f < 2 else None, f == 0 or (mid and f == 1))
	for sx in (-1, 1):
		for k in range(0 if lite else 3):
			y = -3.6 + k * 3.6
			for f in range(4):
				z = 0.75 if f == 0 else GF + (f - 1) * UP + 0.5
				bay(b, (sx * HW, y, z), sx * math.pi / 2, 1.25, 2.1)
	# Le toit de zinc à la Mansart, ses lucarnes.
	roof = rbox(-HW - 0.1, HW + 0.1, -HD - 0.1, HD + 0.1, TOP + 0.1, TOP + 3.1, 0.0)
	for v in roof.verts:
		if v.co.z > TOP + 2.0:
			v.co.x *= 0.86
			v.co.y *= 0.72
	b.add(roof, "roof", solid(ZINC))
	flat(b, 0, 0, TOP + 3.05, HW * 1.76, HD * 1.5, 0.16, STONE, "plain", 0.04)
	# La terrasse du toit : une piscine turquoise, des parasols, des chaises longues.
	top = TOP + 3.21
	flat(b, 0, 1.6, top, 12.0, 4.6, 0.22, lin("#fffaf0"), "plain", 0.05)
	flat(b, 0, 1.6, top + 0.2, 11.2, 3.8, 0.05, lin("#3fc4cf"), "plain")
	for k in range(6):
		x = -11.4 + 2.0 * k if k < 3 else 7.4 + 2.0 * (k - 3)
		b.add(tube([(x, 1.8, top), (x, 1.8, top + 2.0)], [0.05, 0.05], 5), "metal", solid(IVORY))
		b.add(lathe([(1.0, 0.0), (0.55, 0.32), (0.0, 0.5)], 10, x, 1.8, top + 1.7), "plain", solid(CORAL if k % 2 else IVORY))
		if not lite:
			box(b, x + 0.5, 0.9, top, 0.6, 1.7, 0.3, lin("#f4d9a8"), "plain", 0.05)
	for sx in (-1, 1):
		flat(b, sx * HW * 0.87, 0, top, 0.12, HD * 1.48, 0.8, STONE)
	flat(b, 0, HD * 0.74, top, HW * 1.74, 0.12, 0.8, STONE)
	for x in (-10.6, -7.6, 7.6, 10.6):
		b.add(rbox(x - 0.75, x + 0.75, -HD - 0.12, -HD + 2.4, TOP + 0.5, TOP + 2.1, 0.06, 1), "plain", solid(STONE))
		b.add(rbox(x - 0.48, x + 0.48, -HD - 0.18, -HD, TOP + 0.72, TOP + 1.82, 0.0), "glass", solid(GLASS))
		cap = lathe([(0.0, -1.3), (0.86, -1.3), (0.86, 1.3), (0.0, 1.3)], 16)
		for v in cap.verts:
			v.co = Vector((v.co.x, v.co.z, max(0.0, v.co.y) * 0.62))
		b.add(moved(cap, Matrix.Translation((x, -HD + 1.1, TOP + 2.08))), "plain", solid(ZINC_D))
	# Les tourelles d'angle.
	for sx in (-1, 1):
		x, y = sx * (HW - 0.2), -HD + 0.2
		b.add(lathe([(0.0, -0.4), (2.05, -0.4), (2.05, TOP + 0.9), (0.0, TOP + 0.9)], 22, x, y, 0.0), "plaster", wall)
		for z, r in ((0.0, 2.16), (GF - 0.12, 2.2), (GF + UP - 0.08, 2.12), (GF + 2 * UP - 0.08, 2.12), (TOP - 0.2, 2.35), (TOP + 0.75, 2.3)):
			b.add(lathe([(0.0, 0.0), (r, 0.0), (r, 0.24 if z > 0 else 0.6), (0.0, 0.24 if z > 0 else 0.6)], 22, x, y, z), "plain", solid(STONE if z > 0 else scale_col(STONE, 0.8)))
		for f in range(4):
			z = 0.95 if f == 0 else GF + (f - 1) * UP + 0.5
			for a in (() if lite else (-0.62, 0.62)):
				w = a - sx * 0.0
				at = (x + math.sin(w) * 2.02, y - math.cos(w) * 2.02, z)
				bay(b, at, w, 1.05, 2.05, CORAL if f in (1, 2) else None)
		dome(b, x, y, TOP + 0.95, 2.1)
		b.add(tube([(x, y, TOP + 5.3), (x, y, TOP + 7.0)], [0.035, 0.03], 6), "metal", solid(STEEL))
		flag = rbox(0, 1.35, -0.012, 0.012, 0, 0.8, 0.0)
		b.add(moved(flag, Matrix.Translation((x, y, TOP + 6.15))), "plain", solid(CORAL))
	# Le garde-corps de la terrasse du toit et les pieds des grandes lettres.
	for x in (-7.2, -3.6, 0.0, 3.6, 7.2):
		b.add(tube([(x, -HD + 2.5, TOP + 3.1), (x, -HD + 2.5, TOP + 5.3)], [0.06, 0.06], 6), "metal", solid(ZINC_D))
		b.add(tube([(x, -HD + 4.3, TOP + 3.1), (x, -HD + 2.5, TOP + 4.9)], [0.05, 0.05], 5), "metal", solid(ZINC_D))
	for z in (TOP + 3.55, TOP + 5.2):
		flat(b, 0, -HD + 2.5, z, 15.4, 0.1, 0.1, ZINC_D, "metal")
	letters(b, "GRAND HÔTEL", 0, -HD + 2.3, TOP + 3.65, 2.3, lin("#ffd77a"), depth=0.22, spread=1.06)
	b.finish()


def porch():
	"""Le porche du palace (posé contre la façade, porte au milieu) : colonnes, marquise de verre en éventail, tapis rouge."""
	b = Builder("gh_porch_0", 502, smooth_angle=0.8)
	for sx in (-1, 1):
		for x in (1.55, 3.9):
			flat(b, sx * x, -0.34, 0.0, 0.62, 0.62, 0.3, STONE, "plain", 0.05)
			b.add(lathe([(0.0, 0.3), (0.25, 0.3), (0.2, 0.42), (0.18, 3.05), (0.26, 3.2), (0.0, 3.2)], 16, sx * x, -0.34), "plain", solid(IVORY))
			b.add(lathe([(0.27, 0.0), (0.29, 0.06), (0.27, 0.12)], 16, sx * x, -0.34, 3.08), "metal", solid(GOLD))
		b.add(rbox(sx * 2.72 - 0.75, sx * 2.72 + 0.75, -0.1, 0.02, 0.85, 2.95, 0.05, 1), "plain", solid(STONE))
		b.add(rbox(sx * 2.72 - 0.62, sx * 2.72 + 0.62, -0.13, 0.0, 0.97, 2.83, 0.0), "glass", solid(GLASS))
		flat(b, sx * 2.72, -0.12, 0.97, 0.06, 0.06, 1.86, STONE)
		# Un oranger en boule dans son bac.
		b.add(rbox(sx * 2.72 - 0.34, sx * 2.72 + 0.34, -0.98, -0.3, 0.0, 0.5, 0.05, 2), "plain", solid(ZINC))
		b.add(tube([(sx * 2.72, -0.64, 0.45), (sx * 2.72, -0.64, 1.0)], [0.05, 0.05], 6), "wood", solid(WALNUT))
		b.add(ball(0.44, sx * 2.72, -0.64, 1.3, 3), "leaves", lambda co, n: mix(lin("#2f6b3a"), lin("#6fae4a"), max(0.0, min(1.0, 0.5 + 0.5 * n.z))))
		for k in range(5):
			a = 1.3 * k + 0.4
			b.add(ball(0.06, sx * 2.72 + math.cos(a) * 0.4, -0.64 - abs(math.sin(a)) * 0.36, 1.18 + 0.1 * k * 0.6, 1), "plain", solid(lin("#f08a2c")))
	flat(b, 0, -0.3, 3.2, 8.6, 0.8, 0.34, STONE, "plain", 0.05)
	flat(b, 0, -0.71, 3.29, 8.3, 0.05, 0.14, GOLD, "metal")
	# L'enseigne au-dessus de la marquise.
	flat(b, 0, -0.42, 3.54, 4.6, 0.3, 0.16, ZINC, "plain", 0.03)
	letters(b, "CASINO", 0, -0.46, 3.74, 1.05, lin("#ffc75e"), depth=0.16, spread=1.12)
	# La marquise : des lames de verre en éventail tenues par des bras dorés.
	n = 9
	for k in range(n):
		a0 = math.pi * k / n
		a1 = math.pi * (k + 1) / n
		bm = rbox(-1, 1, -1, 1, 0, 0.04, 0.0)
		for v in bm.verts:
			a = a0 + (a1 - a0) * (0.04 if v.co.x < 0 else 0.96)
			r = 0.5 if v.co.y > 0 else 2.7
			v.co = Vector((-math.cos(a) * r * 1.25, -0.5 - math.sin(a) * r * 0.86, v.co.z + (0.55 if r < 1 else 0.12)))
		b.add(moved(bm, Matrix.Translation((0, 0, 2.7))), "lamp" if k % 2 == 0 else "glass", solid(lin("#ffe9b8") if k % 2 == 0 else lin("#a8d6dc")))
	for k in range(n + 1):
		a = math.pi * k / n
		b.add(tube([(-math.cos(a) * 0.6, -0.5 - math.sin(a) * 0.42, 3.24), (-math.cos(a) * 3.42, -0.5 - math.sin(a) * 2.36, 2.82)], [0.05, 0.035], 6), "metal", solid(GOLD))
	rim = [(-math.cos(math.pi * k / 24) * 3.42, -0.5 - math.sin(math.pi * k / 24) * 2.36, 2.8) for k in range(25)]
	b.add(tube(rim, [0.06] * 25, 6), "metal", solid(GOLD))
	for k in range(1, 24, 2):
		b.add(ball(0.075, rim[k][0], rim[k][1], rim[k][2] - 0.1, 1), "lamp", solid(lin("#ffdf9a")))
	b.finish()


def carpet():
	"""Le tapis rouge devant la porte : une pièce de 1 m, qu'on étire."""
	b = Builder("gh_carpet_0", 503)
	flat(b, 0, 0, 0.0, 1.0, 1.0, 0.025, lin("#b52f3c"))
	for sx in (-1, 1):
		flat(b, sx * 0.44, 0, 0.004, 0.05, 1.0, 0.025, GOLD)
	b.finish()


SYMBOLS = ["plum", "bell", "fish", "sweet", "anchor", "seven"]


def symbol(b, kind, xf):
	"""Un signe de rouleau, à plat (x, z), face vers -y."""
	def put(piece, col, mat="plain"):
		b.add(moved(piece, xf), mat, solid(col))
	if kind == "plum":
		put(ball(0.062, 0, 0, -0.01, 1), lin("#f0a72e"))
		put(tube([(0, 0, 0.045), (0.03, 0, 0.085)], [0.008, 0.007], 5), lin("#4f7a35"))
	elif kind == "bell":
		put(lathe([(0.065, -0.05), (0.05, -0.03), (0.04, 0.03), (0.0, 0.065)], 10), lin("#e3c23e"))
		put(ball(0.016, 0, -0.01, -0.06, 1), lin("#a8761e"))
	elif kind == "fish":
		m = ball(0.05, 0, 0, 0, 1)
		for v in m.verts:
			v.co.x *= 1.35
			v.co.z *= 0.72
		put(m, lin("#5f97c4"))
		put(rbox(0.055, 0.095, -0.012, 0.012, -0.035, 0.035, 0.0), lin("#3f7099"))
	elif kind == "sweet":
		put(ball(0.045, 0, 0, 0, 1), lin("#d8506b"))
		for s in (-1, 1):
			put(rbox(min(s * 0.04, s * 0.09), max(s * 0.04, s * 0.09), -0.01, 0.01, -0.03, 0.03, 0.0), lin("#f3b3bf"))
	elif kind == "anchor":
		put(tube([(0, 0, 0.06), (0, 0, -0.055)], [0.011, 0.011], 6), lin("#33505f"))
		put(tube([(-0.06, 0, -0.01), (-0.035, 0, -0.05), (0, 0, -0.062), (0.035, 0, -0.05), (0.06, 0, -0.01)], [0.011] * 5, 6), lin("#33505f"))
		put(tube([(-0.035, 0, 0.035), (0.035, 0, 0.035)], [0.009, 0.009], 6), lin("#33505f"))
	else:
		put(rbox(-0.05, 0.05, -0.014, 0.014, 0.035, 0.06, 0.0), lin("#c02a35"))
		put(tube([(0.04, 0, 0.045), (-0.012, 0, -0.06)], [0.016, 0.016], 6), lin("#c02a35"))


def reel():
	"""Un rouleau de machine à sous : douze faces, deux fois les six signes ; tourne autour de x."""
	b = Builder("cs_reel_0", 510, smooth_angle=0.3)
	bm = lathe([(0.0, -0.095), (0.205, -0.095), (0.205, 0.095), (0.0, 0.095)], 24)
	b.add(moved(bm, Matrix.Rotation(math.pi / 2, 4, "Y")), "plain", solid(IVORY))
	for k in range(12):
		a = math.tau * k / 12
		xf = Matrix.Rotation(-a, 4, "X") @ Matrix.Translation((0, -0.2, 0)) @ Matrix.Scale(0.78, 4)
		symbol(b, SYMBOLS[k % 6], xf @ Matrix.Scale(0.35, 4, Vector((0, 1, 0))))
		b.add(moved(rbox(-0.095, 0.095, -0.2065, -0.2, -0.002, 0.002, 0.0), Matrix.Rotation(-a - math.pi / 12, 4, "X")), "plain", solid(lin("#d9cbb0")))
	b.finish()


def slot():
	"""La machine à sous « Trois Mirabelles » (caisse teintée), sans ses rouleaux ni son bras."""
	b = Builder("cs_slot_0", 511, smooth_angle=0.8)
	b.add(rbox(-0.42, 0.42, -0.3, 0.32, 0.0, 0.72, 0.05, 2), "paint", ao(lin("#ffffff"), 0.0, 0.72, 0.7))
	b.add(rbox(-0.42, 0.42, -0.12, 0.32, 0.7, 1.62, 0.05, 2), "paint", solid(lin("#ffffff")))
	# La tablette et ses boutons.
	desk = rbox(-0.42, 0.42, -0.4, -0.02, 0.72, 0.8, 0.02, 1)
	for v in desk.verts:
		if v.co.y < -0.2:
			v.co.z -= 0.05
	b.add(desk, "metal", solid(BRASS))
	for k in range(4):
		b.add(lathe([(0.0, 0.0), (0.035, 0.0), (0.03, 0.03), (0.0, 0.036)], 10, -0.24 + 0.16 * k, -0.3, 0.755), "lamp", solid(lin(["#ff6a5a", "#ffd15a", "#6fd08a", "#6ab8f0"][k])))
	# La fenêtre : fond noir, cadre de laiton (les rouleaux tournent dedans).
	b.add(rbox(-0.36, 0.36, -0.135, -0.1, 0.9, 1.36, 0.0), "plain", solid(lin("#221c28")))
	for z in (0.88, 1.36):
		flat(b, 0, -0.15, z, 0.8, 0.07, 0.05, BRASS, "metal", 0.01)
	for x in (-0.38, -0.125, 0.125, 0.38):
		flat(b, x, -0.15, 0.9, 0.035 if abs(x) < 0.3 else 0.05, 0.07, 0.48, BRASS, "metal", 0.01)
	b.add(rbox(-0.36, 0.36, -0.36, -0.335, 1.118, 1.126, 0.0), "lamp", solid(lin("#ff5a4a")))
	# Le fronton arrondi, sa mirabelle et sa couronne d'ampoules.
	top = lathe([(0.0, -0.2), (0.44, -0.2), (0.44, 0.2), (0.0, 0.2)], 24)
	for v in top.verts:
		v.co = Vector((v.co.x, v.co.z, max(0.0, v.co.y) * 0.92))
	b.add(moved(top, Matrix.Translation((0, 0.09, 1.6))), "paint2", solid(lin("#ffffff")))
	for k in range(3):
		b.add(ball(0.085, (k - 1) * 0.17, -0.14, 1.74 + (0.05 if k == 1 else 0.0), 2), "metal", solid(GOLD))
	for k in range(9):
		a = math.pi * k / 8
		b.add(ball(0.034, -math.cos(a) * 0.42, -0.13, 1.61 + math.sin(a) * 0.385, 1), "lamp", solid(lin("#fff0b8")))
	# Le bac à pièces.
	b.add(rbox(-0.26, 0.26, -0.44, -0.28, 0.26, 0.42, 0.03, 1), "metal", solid(BRASS_D))
	flat(b, 0, -0.36, 0.4, 0.42, 0.1, 0.03, DARK)
	flat(b, 0, -0.31, 0.5, 0.5, 0.03, 0.14, lin("#2a2230"))
	b.finish()


def lever():
	"""Le bras de la machine : pivot à l'origine."""
	b = Builder("cs_lever_0", 512, smooth_angle=0.8)
	b.add(moved(lathe([(0.0, -0.03), (0.06, -0.03), (0.06, 0.03), (0.0, 0.03)], 12), Matrix.Rotation(math.pi / 2, 4, "Y")), "metal", solid(BRASS))
	b.add(tube([(0.0, 0, 0), (0.03, 0, 0.42)], [0.022, 0.018], 8), "metal", solid(STEEL))
	b.add(ball(0.055, 0.03, 0, 0.46, 2), "plain", solid(lin("#d23a3a")))
	b.finish()


def slot_seat():
	b = Builder("cs_stool_0", 513, smooth_angle=0.8)
	b.add(lathe([(0.0, 0.0), (0.24, 0.0), (0.22, 0.04), (0.05, 0.07), (0.035, 0.32), (0.0, 0.32)], 18), "metal", solid(BRASS))
	b.add(lathe([(0.0, 0.3), (0.2, 0.3), (0.23, 0.35), (0.22, 0.42), (0.14, 0.46), (0.0, 0.465)], 18), "plain", solid(WINE))
	b.finish()


def roulette():
	"""La table de roulette, 3,2 × 1,5 m : cuvette à l'ouest, tapis à l'est. Le plateau tourne à part."""
	b = Builder("cs_roulette_0", 514, smooth_angle=0.8)
	for x in (-1.1, 1.1):
		b.add(lathe([(0.0, 0.0), (0.42, 0.0), (0.36, 0.08), (0.16, 0.16), (0.13, 0.55), (0.3, 0.72), (0.0, 0.72)], 18, x, 0.0), "wood", solid(WALNUT_D))
	b.add(rbox(-1.6, 1.6, -0.75, 0.75, 0.7, 0.9, 0.1, 3), "wood", solid(WALNUT))
	b.add(rbox(-1.5, 1.5, -0.65, 0.65, 0.88, 0.915, 0.02, 1), "plain", solid(BAIZE))
	# La cuvette.
	b.add(lathe([(0.62, 0.0), (0.64, 0.1), (0.58, 0.13), (0.5, 0.06), (0.44, 0.02), (0.0, 0.0)], 32, -0.88, 0.0, 0.9), "wood", solid(scale_col(WALNUT, 1.15)))
	# Le tapis : trois rangées de cases rouges et noires, le zéro, les paris du bord.
	red = lin("#c23540")
	for i in range(8):
		for j in range(3):
			x = 0.0 + i * 0.165
			y = 0.3 - j * 0.2
			flat(b, x + 0.08, y, 0.915, 0.148, 0.18, 0.004, red if (i + j) % 2 == 0 else lin("#25202c"))
	flat(b, -0.1, 0.1, 0.915, 0.13, 0.58, 0.004, lin("#3fae74"))
	flat(b, 0.32, -0.38, 0.915, 0.6, 0.2, 0.004, red)
	flat(b, 0.98, -0.38, 0.915, 0.6, 0.2, 0.004, lin("#25202c"))
	for (x0, x1, y0, y1) in ((-0.18, 1.34, 0.4, 0.41), (-0.18, 1.34, -0.5, -0.49), (-0.18, 1.34, -0.24, -0.23), (0.64, 0.655, -0.49, -0.24)):
		flat(b, (x0 + x1) / 2, (y0 + y1) / 2, 0.916, x1 - x0, y1 - y0, 0.004, IVORY)
	b.finish()


def wheel():
	"""Le plateau de la roulette : dix-neuf cases, moyeu doré."""
	b = Builder("cs_wheel_0", 515, smooth_angle=0.6)
	n = 19
	b.add(lathe([(0.0, 0.0), (0.45, 0.02), (0.45, 0.05), (0.3, 0.035), (0.12, 0.06), (0.0, 0.07)], 38), "wood", solid(WALNUT_D))
	for k in range(n):
		a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
		bm = rbox(-1, 1, -1, 1, 0.042, 0.054, 0.0)
		for v in bm.verts:
			a = a0 + (a1 - a0) * (0.05 if v.co.x < 0 else 0.95)
			r = 0.3 if v.co.y > 0 else 0.44
			v.co = Vector((math.cos(a) * r, math.sin(a) * r, v.co.z + (0.0 if r > 0.4 else -0.012)))
		b.add(bm, "plain", solid(lin("#3fae74") if k == 0 else (lin("#c23540") if k % 2 else lin("#25202c"))))
	b.add(lathe([(0.0, 0.05), (0.1, 0.06), (0.06, 0.1), (0.035, 0.16), (0.05, 0.19), (0.0, 0.22)], 14), "metal", solid(GOLD))
	for k in range(4):
		a = math.tau * k / 4
		b.add(tube([(0, 0, 0.13), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.12)], [0.012, 0.01], 6), "metal", solid(GOLD))
		b.add(ball(0.022, math.cos(a) * 0.18, math.sin(a) * 0.18, 0.12, 1), "metal", solid(GOLD))
	b.finish()


def cards_table():
	"""La table du vingt-et-un : demi-lune ouverte vers nous, le croupier derrière."""
	b = Builder("cs_cards_0", 516, smooth_angle=0.8)
	b.add(lathe([(0.0, 0.0), (0.45, 0.0), (0.38, 0.08), (0.17, 0.16), (0.14, 0.55), (0.34, 0.72), (0.0, 0.72)], 18, 0.0, 0.05), "wood", solid(WALNUT_D))

	def half(rx, ry, z0, z1):
		bm = lathe([(0.0, z0), (1.0, z0), (1.0, z1), (0.0, z1)], 40)
		for v in bm.verts:
			v.co = Vector((v.co.x * rx, 0.42 + (v.co.y if v.co.y < 0 else 0.0) * ry, v.co.z))
		return bm
	b.add(half(1.32, 1.18, 0.7, 0.88), "wood", solid(WALNUT))
	b.add(half(1.36, 1.22, 0.86, 0.93), "plain", solid(WINE))
	b.add(half(1.22, 1.08, 0.9, 0.945), "plain", solid(BAIZE))
	for k in range(3):
		a = -math.pi / 2 + (k - 1) * 0.62
		x, y = math.cos(a) * 0.78, 0.42 + math.sin(a) * 0.72
		b.add(moved(rbox(-0.14, 0.14, -0.19, 0.19, 0.0, 0.004, 0.0), Matrix.Translation((x, y, 0.944)) @ Matrix.Rotation(a + math.pi / 2, 4, "Z")), "plain", solid(scale_col(BAIZE, 1.35)))
	# Le sabot et la réserve de jetons.
	b.add(rbox(0.78, 1.02, 0.12, 0.36, 0.94, 1.08, 0.02, 1), "plain", solid(DARK))
	for k in range(6):
		b.add(lathe([(0.0, 0.0), (0.035, 0.0), (0.035, 0.07), (0.0, 0.07)], 10, -0.25 + 0.1 * k, 0.3, 0.945), "plain", solid(lin(["#c23540", "#2f6fb0", "#e8b23a", "#3f8f5a", "#efe6d6", "#6a3a7a"][k])))
	b.finish()


def chips():
	"""Trois piles de jetons."""
	b = Builder("cs_chips_0", 517, smooth_angle=0.8)
	for i, (x, y, n, c) in enumerate(((0.0, 0.0, 6, "#c23540"), (0.09, 0.03, 4, "#e8b23a"), (0.03, -0.085, 3, "#2f6fb0"))):
		for k in range(n):
			b.add(lathe([(0.0, 0.0), (0.04, 0.0), (0.04, 0.013), (0.0, 0.013)], 14, x, y, k * 0.0145), "plain", solid(scale_col(lin(c), 1.0 if k % 2 == 0 else 1.25)))
	b.finish()


def card():
	"""Une carte à jouer, grande comme dans un jouet : dos rouge dessous, face ivoire dessus et son signe teinté."""
	b = Builder("cs_card_0", 519)
	b.add(rbox(-0.075, 0.075, -0.11, 0.11, 0.003, 0.007, 0.0), "plain", solid(lin("#fffaf0")))
	b.add(rbox(-0.075, 0.075, -0.11, 0.11, 0.0, 0.003, 0.0), "plain", solid(lin("#b5323f")))
	b.add(rbox(-0.055, 0.055, -0.09, 0.09, -0.001, 0.0, 0.0), "plain", solid(lin("#e8c9a0")))
	b.add(moved(rbox(-0.026, 0.026, -0.026, 0.026, 0.007, 0.009, 0.0), Matrix.Rotation(math.pi / 4, 4, "Z")), "paint", solid(lin("#ffffff")))
	for s in (-1, 1):
		b.add(rbox(s * 0.055 - 0.009, s * 0.055 + 0.009, s * -0.085 - 0.014, s * -0.085 + 0.014, 0.007, 0.009, 0.0), "paint", solid(lin("#ffffff")))
	b.finish()


def marble_ball():
	b = Builder("cs_ball_0", 520, smooth_angle=0.9)
	b.add(ball(0.03, 0, 0, 0.03, 2), "plain", solid(lin("#fffdf5")))
	b.finish()


def cage():
	"""La caisse du casino, 3,2 m : comptoir de noyer, grille de laiton, deux guichets."""
	b = Builder("cs_cage_0", 518, smooth_angle=0.8)
	box(b, 0, 0, 0, 3.2, 0.7, 1.0, WALNUT, "wood", 0.03)
	flat(b, 0, -0.02, 1.0, 3.3, 0.82, 0.07, MARBLE, "plain", 0.02)
	for k in range(4):
		flat(b, -1.2 + 0.8 * k, -0.36, 0.16, 0.62, 0.03, 0.68, WALNUT_D, "wood", 0.01)
	flat(b, 0, -0.1, 2.25, 3.3, 0.2, 0.18, WALNUT, "wood", 0.03)
	flat(b, 0, -0.21, 2.3, 3.0, 0.03, 0.08, GOLD, "metal")
	for x in (-1.6, 0.0, 1.6):
		flat(b, x, -0.1, 1.05, 0.12, 0.14, 1.22, WALNUT, "wood", 0.02)
	for side in (-1, 1):
		for k in range(9):
			x = side * 0.8 + (k - 4) * 0.165
			gap = abs(k - 4) <= 1
			b.add(tube([(x, -0.1, 1.07 if not gap else 1.42), (x, -0.1, 2.25)], [0.013, 0.013], 6), "metal", solid(BRASS))
		b.add(tube([(side * 0.8 - 0.25, -0.1, 1.07), (side * 0.8 - 0.25, -0.1, 1.42), (side * 0.8 + 0.25, -0.1, 1.42), (side * 0.8 + 0.25, -0.1, 1.07)], [0.018] * 4, 6), "metal", solid(BRASS))
		flat(b, side * 0.8, -0.1, 1.82, 1.4, 0.03, 0.03, BRASS, "metal")
	b.finish()


def reception():
	"""La réception, 4 m : comptoir de marbre à filets d'or, sonnette, registre, lampe."""
	b = Builder("gh_reception_0", 519, smooth_angle=0.8)
	box(b, 0, 0.02, 0, 4.0, 0.72, 1.02, lin("#e8d5b4"), "plain", 0.04)
	for k in range(5):
		flat(b, -1.56 + 0.78 * k, -0.35, 0.18, 0.62, 0.03, 0.66, ZINC, "plain", 0.015)
		flat(b, -1.56 + 0.78 * k, -0.365, 0.47, 0.2, 0.03, 0.08, GOLD, "metal", 0.01)
	flat(b, 0, 0, 1.02, 4.16, 0.86, 0.08, MARBLE, "plain", 0.03)
	b.add(lathe([(0.0, 0.0), (0.075, 0.0), (0.07, 0.03), (0.045, 0.06), (0.0, 0.075)], 14, 0.5, -0.2, 1.1), "metal", solid(GOLD))
	flat(b, -0.5, -0.1, 1.1, 0.5, 0.34, 0.03, WINE, "plain", 0.01)
	flat(b, -0.5, -0.1, 1.125, 0.45, 0.3, 0.015, IVORY)
	for x in (-1.75, 1.75):
		b.add(lathe([(0.0, 0.0), (0.09, 0.0), (0.03, 0.05), (0.02, 0.32), (0.0, 0.32)], 12, x, 0.0, 1.1), "metal", solid(GOLD))
		b.add(lathe([(0.19, 0.0), (0.11, 0.2)], 14, x, 0.0, 1.38), "lamp", solid(lin("#ffdc98")))
	b.finish()


def keys():
	"""Le casier des clés, au mur : quarante cases, quelques clés à gland rouge."""
	b = Builder("gh_keys_0", 520, smooth_angle=0.6)
	flat(b, 0, -0.08, 1.15, 3.0, 0.16, 1.4, WALNUT, "wood", 0.03)
	for i in range(10):
		for j in range(4):
			x, z = -1.31 + 0.291 * i, 1.24 + 0.32 * j
			flat(b, x, -0.155, z, 0.25, 0.02, 0.27, WALNUT_D, "wood")
			if (i * 7 + j * 5) % 3 != 0:
				b.add(tube([(x, -0.18, z + 0.2), (x, -0.18, z + 0.11)], [0.01, 0.01], 5), "metal", solid(GOLD))
				b.add(ball(0.028, x, -0.18, z + 0.085, 1), "plain", solid(CORAL))
	flat(b, 0, -0.08, 2.55, 3.16, 0.22, 0.1, GOLD, "metal", 0.02)
	b.finish()


def trolley():
	"""Le chariot à bagages : arceaux de laiton, trois valises."""
	b = Builder("gh_trolley_0", 521, smooth_angle=0.8)
	flat(b, 0, 0, 0.16, 1.15, 0.62, 0.07, WINE, "plain", 0.02)
	for sx in (-1, 1):
		for sy in (-1, 1):
			b.add(ball(0.075, sx * 0.48, sy * 0.24, 0.075, 1), "plain", solid(DARK))
		b.add(tube([(sx * 0.54, -0.26, 0.2), (sx * 0.54, -0.26, 1.35), (sx * 0.54, 0.0, 1.56), (sx * 0.54, 0.26, 1.35), (sx * 0.54, 0.26, 0.2)], [0.024] * 5, 7), "metal", solid(BRASS))
	b.add(tube([(-0.54, 0, 1.56), (0.54, 0, 1.56)], [0.024, 0.024], 7), "metal", solid(BRASS))
	for (x, z, w, h, c) in ((-0.1, 0.23, 0.8, 0.32, "#a8642f"), (0.05, 0.55, 0.62, 0.26, "#3f7f86"), (-0.12, 0.81, 0.42, 0.2, "#d8a24a")):
		box(b, x, 0, z, w, 0.42, h, lin(c), "plain", 0.04)
		for s in (-0.3, 0.3):
			flat(b, x + s * w, -0.005, z, 0.045, 0.44, h + 0.008, scale_col(lin(c), 0.6))
		flat(b, x, -0.22, z + h * 0.55, 0.14, 0.03, 0.03, BRASS, "metal")
	b.finish()


def lift():
	"""La porte de l'ascenseur, contre le mur : battants à éventail, cadran à aiguille."""
	b = Builder("gh_lift_0", 522, smooth_angle=0.8)
	flat(b, 0, -0.06, 0.0, 1.9, 0.14, 2.62, STONE, "plain", 0.03)
	for sx in (-1, 1):
		flat(b, sx * 0.375, -0.14, 0.04, 0.73, 0.05, 2.1, BRASS, "metal", 0.01)
		for k in range(4):
			a = math.pi / 2 - sx * (0.25 + 0.32 * k)
			b.add(tube([(sx * 0.03, -0.175, 0.16), (sx * 0.03 + math.cos(a) * 0.66 * (1 if k < 3 else 0.9), -0.175, 0.16 + math.sin(a) * 1.7)], [0.012, 0.016], 5), "metal", solid(BRASS_D))
	dial = lathe([(0.0, -0.03), (0.34, -0.03), (0.34, 0.03), (0.0, 0.03)], 24)
	for v in dial.verts:
		v.co = Vector((v.co.x, v.co.z, max(0.0, v.co.y)))
	b.add(moved(dial, Matrix.Translation((0, -0.14, 2.2))), "lamp", solid(lin("#ffe6ae")))
	b.add(tube([(0, -0.18, 2.21), (0.14, -0.18, 2.43)], [0.014, 0.01], 5), "plain", solid(DARK))
	b.finish()


def armchair():
	b = Builder("gh_armchair_0", 523, smooth_angle=0.9)
	b.add(rbox(-0.42, 0.42, -0.42, 0.4, 0.14, 0.44, 0.1, 3), "paint", solid(lin("#ffffff")))
	b.add(rbox(-0.42, 0.42, 0.2, 0.46, 0.3, 0.98, 0.12, 3), "paint", solid(lin("#f4f0f0")))
	for sx in (-1, 1):
		b.add(rbox(min(sx * 0.3, sx * 0.48), max(sx * 0.3, sx * 0.48), -0.4, 0.4, 0.2, 0.66, 0.08, 3), "paint", solid(lin("#f8f4f4")))
		for y in (-0.32, 0.34):
			b.add(ball(0.05, sx * 0.34, y, 0.06, 1), "metal", solid(GOLD))
	b.finish()


def rope():
	"""Deux poteaux dorés et leur cordon de velours, 1,6 m."""
	b = Builder("gh_rope_0", 524, smooth_angle=0.9)
	for sx in (-1, 1):
		b.add(lathe([(0.0, 0.0), (0.16, 0.0), (0.15, 0.03), (0.03, 0.06), (0.025, 0.86), (0.05, 0.9), (0.045, 0.96), (0.0, 0.99)], 14, sx * 0.8), "metal", solid(GOLD))
	pts = [(-0.78 + 1.56 * k / 10, 0, 0.84 - 0.24 * math.sin(math.pi * k / 10)) for k in range(11)]
	b.add(tube(pts, [0.032] * 11, 7), "plain", solid(lin("#a82a3c")))
	b.finish()


def bar():
	"""Le bar, module de 1 m : comptoir capitonné, repose-pied, plateau de marbre."""
	b = Builder("gh_bar_0", 525, smooth_angle=0.8)
	box(b, 0, 0.02, 0, 1.0, 0.62, 1.06, PLUM, "plain", 0.0)
	for i in range(3):
		for j in range(3):
			b.add(ball(0.02, -0.33 + 0.33 * i, -0.3, 0.32 + 0.24 * j, 1), "metal", solid(GOLD))
	flat(b, 0, -0.02, 1.06, 1.0, 0.78, 0.07, MARBLE)
	flat(b, 0, -0.41, 1.075, 1.0, 0.02, 0.04, GOLD, "metal")
	b.add(tube([(-0.5, -0.42, 0.2), (0.5, -0.42, 0.2)], [0.022, 0.022], 7), "metal", solid(BRASS))
	b.finish()


def bar_back():
	"""Le fond du bar, 3 m : étagères éclairées, bouteilles."""
	b = Builder("gh_barback_0", 526, smooth_angle=0.8)
	flat(b, 0, 0.0, 0.0, 3.0, 0.42, 0.95, WALNUT_D, "wood", 0.02)
	flat(b, 0, 0.12, 0.95, 3.0, 0.1, 1.5, WALNUT, "wood", 0.0)
	flat(b, 0, 0.06, 1.0, 2.8, 0.03, 1.36, lin("#ffcf86"), "lamp")
	tones = ["#3f7a4a", "#a8562c", "#c9a23a", "#5a7fae", "#8a2f45", "#d9c9a0"]
	for j in range(3):
		z = 1.0 + 0.46 * j
		flat(b, 0, -0.02, z - 0.05, 2.9, 0.26, 0.05, WALNUT, "wood", 0.0)
		for k in range(13):
			h = 0.2 + 0.08 * ((k * 5 + j * 3) % 3)
			x = -1.32 + 0.22 * k
			c = lin(tones[(k * 2 + j) % 6])
			b.add(lathe([(0.0, 0.0), (0.05, 0.0), (0.05, h * 0.6), (0.018, h * 0.78), (0.018, h), (0.0, h)], 8, x, -0.05, z), "plain", solid(c))
	flat(b, 0, 0.06, 2.42, 3.1, 0.3, 0.1, GOLD, "metal", 0.02)
	b.finish()


def pool():
	"""La piscine d'hiver, 7 × 5,2 m : margelle de mosaïque, eau turquoise, échelle, une bouée-canard."""
	b = Builder("gh_pool_0", 527, smooth_angle=0.8)
	W, D = 3.5, 2.6
	for (x0, x1, y0, y1) in ((-W, W, -D, -D + 0.42), (-W, W, D - 0.42, D), (-W, -W + 0.42, -D + 0.42, D - 0.42), (W - 0.42, W, -D + 0.42, D - 0.42)):
		b.add(rbox(x0, x1, y0, y1, 0.0, 0.24, 0.04, 2), "plain", solid(MARBLE))
	flat(b, 0, 0, 0.0, W * 2 - 0.8, D * 2 - 0.8, 0.06, lin("#2f9fb4"))
	flat(b, 0, 0, 0.14, W * 2 - 0.82, D * 2 - 0.82, 0.03, lin("#5fd0d8"))
	for k in range(9):
		a = 0.7 * k
		b.add(rbox(math.cos(a) * 2.0 - 0.34, math.cos(a) * 2.0 + 0.34, math.sin(a * 1.7) * 1.4 - 0.03, math.sin(a * 1.7) * 1.4 + 0.03, 0.166, 0.176, 0.0), "plain", solid(lin("#c8f4f2")))
	for k in range(28):
		x = -W + 0.12 + 0.25 * k
		flat(b, x, -D + 0.44, 0.1, 0.13, 0.03, 0.14, lin("#2f6f9a") if k % 2 else IVORY)
	for s in (-0.24, 0.24):
		b.add(tube([(W - 0.6 + 0.0, 1.0 + s, 0.05), (W - 0.6, 1.0 + s, 0.72), (W - 0.3, 1.0 + s, 0.86), (W - 0.06, 1.0 + s, 0.7), (W - 0.06, 1.0 + s, 0.22)], [0.026] * 5, 7), "metal", solid(STEEL))
	b.add(moved(ring(0.36, 0.13, 22, 9), Matrix.Translation((-1.2, 0.4, 0.26))), "plain", solid(lin("#f6cf45")))
	b.add(ball(0.17, -1.2, 0.02, 0.56, 3), "plain", solid(lin("#f6cf45")))
	b.add(tube([(-1.2, 0.05, 0.3), (-1.2, 0.03, 0.5)], [0.1, 0.09], 8), "plain", solid(lin("#f6cf45")))
	b.add(rbox(-1.27, -1.13, -0.22, -0.1, 0.51, 0.57, 0.02, 1), "plain", solid(lin("#e8823a")))
	b.finish()


def lounger():
	b = Builder("gh_lounger_0", 528, smooth_angle=0.8)
	for sx in (-1, 1):
		b.add(tube([(sx * 0.36, -0.95, 0.3), (sx * 0.36, 0.35, 0.3), (sx * 0.36, 0.95, 0.72)], [0.03] * 3, 7), "wood", solid(WALNUT))
		for y in (-0.8, 0.2):
			b.add(tube([(sx * 0.36, y, 0.3), (sx * 0.36, y, 0.0)], [0.028, 0.028], 6), "wood", solid(WALNUT))
	b.add(rbox(-0.35, 0.35, -0.95, 0.36, 0.31, 0.41, 0.04, 2), "plain", solid(IVORY))
	b.add(moved(rbox(-0.35, 0.35, 0.0, 0.74, 0.0, 0.1, 0.04, 2), Matrix.Translation((0, 0.33, 0.32)) @ Matrix.Rotation(0.6, 4, "X")), "plain", solid(IVORY))
	b.add(rbox(-0.355, 0.355, -0.7, -0.25, 0.4, 0.425, 0.01, 1), "plain", solid(CORAL))
	b.finish()


def far():
	palace(True)


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for make in (palace, far, card, marble_ball, pool, lounger, porch, carpet, reel, slot, lever, slot_seat, roulette, wheel, cards_table, chips, cage, reception, keys, trolley, lift,
			armchair, rope, bar, bar_back):
		make()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
