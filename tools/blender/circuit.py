# Le Circuit des Restanques (étape 41, lot E) : la tribune et son public, la tour de chronométrage, les stands, le portique de
# départ, les vibreurs, l'arche de pneus, le poste des commissaires. Tout est sculpté par script.
# Lancer : tools/blender/build.sh  (ou : python circuit.py <sortie.glb> avec le module bpy)
#
# Repères : bâtiments : façade vers Blender -y, origine au sol, au milieu. Portique et vibreurs : la piste file vers +x.
import math
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
import bmesh
from mathutils import Matrix, Vector
from plants import lin, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao  # noqa: E402
from rooms import ball, moved, BRASS, CREAM, DARK, STEEL  # noqa: E402
from halls import box, ring, lathe, tube  # noqa: E402
from palace import letters, flat  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "circuit_kit.glb"
RED = lin("#d8452f")
RED_D = lin("#9c2f22")
WHITE = lin("#f6efe0")
TEAL = lin("#2a8f96")
TEAL_D = lin("#1f6a70")
GOLD = lin("#f0b83c")
STONE = lin("#e6d3ae")
STONE_D = lin("#c2a97f")
PLASTER = lin("#f0dcb4")
CHAR = lin("#2b2a2e")
TYRE = lin("#34353b")
TYRE_L = lin("#4a4b53")
IRON = lin("#565861")
GLASS = lin("#8fc4cf")
WOOD = lin("#c08a55")
CONC = lin("#cfc6b4")
CONC_D = lin("#a9a08f")
TAU = math.tau
RX = Matrix.Rotation(math.radians(90), 4, "X")
RY = Matrix.Rotation(math.radians(90), 4, "Y")


def T(x, y, z):
	return Matrix.Translation((x, y, z))


def tyre(b, x, y, z, r, w, m=None, col=TYRE):
	"""Un pneu couché : flanc bombé, creux au milieu, sculptures."""
	m = m or Matrix.Identity(4)
	seg = 20 if r > 1 else 14
	prof = [(r * 0.56, -w * 0.36), (r * 0.72, -w * 0.5), (r * 0.94, -w * 0.42), (r, -w * 0.2), (r, w * 0.2), (r * 0.94, w * 0.42), (r * 0.72, w * 0.5), (r * 0.56, w * 0.36), (r * 0.56, -w * 0.36)]
	b.add(moved(lathe(prof, seg), T(x, y, z) @ m), "metal", solid(col))
	b.add(moved(ring(r * 0.8, w * 0.045, seg, 5), T(x, y, z) @ m @ T(0, 0, w * 0.5)), "metal", solid(TYRE_L))


# ————————————————————————— La tribune —————————————————————————

ROWS = 6
RISE = 0.5
DEEP = 0.95


def stand():
	"""Vingt-deux mètres de gradins, six rangs, un toit rayé porté par quatre arbalétriers cintrés."""
	b = Builder("ck_stand_0", 1, 40)
	w = 22.0
	x0, x1 = -w / 2, w / 2
	front = -3.4
	b.add(rbox(x0, x1, front - 1.1, front, 0.0, 1.3, 0.05, 1), "stone", ao(STONE, 0, 1.3, 0.72))
	for r in range(ROWS):
		y = front + r * DEEP
		z = 1.2 + r * RISE
		b.add(rbox(x0, x1, y, front + ROWS * DEEP + 0.4, 0.4 if r == 0 else z - RISE, z, 0.03, 1), "plain", ao(CONC, z - RISE, z, 0.8))
		# Le banc : des lattes de couleur, un bloc sur deux.
		for k in range(4):
			c = [TEAL, WHITE, RED, WHITE][(k + r) % 4]
			b.add(rbox(x0 + 0.5 + k * 5.4, x0 + 0.5 + k * 5.4 + 4.6, y + 0.42, y + 0.8, z + 0.26, z + 0.36, 0.03, 1), "plain", solid(c))
			for q in (0.4, 4.2):
				b.add(rbox(x0 + 0.5 + k * 5.4 + q - 0.06, x0 + 0.5 + k * 5.4 + q + 0.06, y + 0.48, y + 0.74, z, z + 0.26, 0.0, 1), "metal", solid(IRON))
	back = front + ROWS * DEEP + 0.4
	b.add(rbox(x0 - 0.2, x1 + 0.2, back, back + 0.4, 0.0, 6.3, 0.05, 1), "plaster", ao(PLASTER, 0, 6.3, 0.8))
	for s in (-1, 1):
		# Les flancs, en marches, et l'escalier d'accès.
		for r in range(ROWS):
			y = front + r * DEEP
			b.add(rbox(s * (w / 2 + 0.17) - 0.17, s * (w / 2 + 0.17) + 0.17, y, back, 0.0 if r == 0 else 1.2 + (r - 1) * RISE + 0.4, 1.2 + r * RISE + 0.45, 0.04, 1), "plaster", ao(PLASTER, 0, 4, 0.8))
		for k in range(5):
			b.add(rbox(s * 6.0 - 0.7, s * 6.0 + 0.7, front - 1.1 - (5 - k) * 0.3, front - 1.05, 0.0, 0.24 * (k + 1), 0.02, 1), "stone", ao(STONE_D, 0, 1.2, 0.8))
	# Le parapet et ses bannières.
	b.add(tube([(x0, front - 1.05, 2.05), (-6.7, front - 1.05, 2.05)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
	b.add(tube([(-5.3, front - 1.05, 2.05), (5.3, front - 1.05, 2.05)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
	b.add(tube([(6.7, front - 1.05, 2.05), (x1, front - 1.05, 2.05)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
	for x in [x0 + 0.05, -8.8, -6.7, -5.3, -2.65, 0.0, 2.65, 5.3, 6.7, 8.8, x1 - 0.05]:
		b.add(tube([(x, front - 1.05, 1.28), (x, front - 1.05, 2.05)], [0.045, 0.045], 8), "metal", solid(TEAL_D))
	for x, wd, col, t in ((-2.65, 5.0, RED, "CIRCUIT DES"), (2.65, 5.0, TEAL, "RESTANQUES"), (-8.8, 4.0, GOLD, ""), (8.8, 4.0, GOLD, "")):
		b.add(rbox(x - wd / 2, x + wd / 2, front - 1.2, front - 1.1, 0.35, 1.15, 0.03, 1), "plain", ao(col, 0.35, 1.15, 0.9))
		if t:
			letters(b, t, x, front - 1.21, 0.52, 0.56, WHITE, "plain", 0.05)
		else:
			for k in range(5):
				b.add(rbox(x - 1.75 + k * 0.7, x - 1.4 + k * 0.7, front - 1.23, front - 1.19, 0.4 + (k % 2) * 0.35, 0.75 + (k % 2) * 0.35, 0.0, 1), "plain", solid(CHAR))
	# Le toit : une voile rayée qui se relève vers la piste, sur des arbalétriers cintrés.
	def roof(t):
		y = back + 0.5 - t * 6.3
		return y, 6.25 + 0.35 * math.sin(t * math.pi) + t * 1.15
	steps = 7
	stripes = 11
	for k in range(stripes):
		bm = bmesh.new()
		xa = -11.6 + k * 23.2 / stripes
		xb = xa + 23.2 / stripes
		rows = []
		for i in range(steps + 1):
			y, z = roof(i / steps)
			rows.append([bm.verts.new((x, y, z + dz)) for x, dz in ((xa, 0.12), (xb, 0.12), (xb, 0.0), (xa, 0.0))])
		for i in range(steps):
			for j in range(4):
				bm.faces.new((rows[i][j], rows[i][(j + 1) % 4], rows[i + 1][(j + 1) % 4], rows[i + 1][j]))
		bm.faces.new(rows[0])
		bm.faces.new(list(reversed(rows[-1])))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		b.add(bm, "plain", solid(RED if k % 2 == 0 else WHITE))
		y, z = roof(1.0)
		# Le feston du bord.
		b.add(moved(lathe([(0.0, 0.0), (1.02, 0.0), (1.02, 0.08), (0.0, 0.08)], 14), T((xa + xb) / 2, y - 0.02, z + 0.06) @ RX @ Matrix.Diagonal((1, 0.42, 1, 1))), "plain", solid(WHITE if k % 2 == 0 else RED))
	for x in (-10.9, -3.7, 3.7, 10.9):
		pts = [(x, back + 0.2, 0.0), (x, back + 0.2, 5.2)] + [(x, roof(i / 6)[0], roof(i / 6)[1] - 0.12) for i in range(1, 7)]
		b.add(tube(pts, [0.16, 0.15, 0.13, 0.12, 0.11, 0.1, 0.09, 0.08], 8), "metal", solid(TEAL))
		b.add(tube([(x, back + 0.1, 3.9), (x, roof(0.55)[0], roof(0.55)[1] - 0.1)], [0.07, 0.07], 8), "metal", solid(TEAL))
	return b.finish()


def fans():
	"""Le public : de petites figurines assises, puis les mêmes debout, bras en l'air (la vague passe de l'une à l'autre)."""
	skins = ["#e0ac85", "#b87a52", "#f0c6a2", "#8a5636", "#d9a27c"]
	tops = ["#d8452f", "#2a8f96", "#f0b83c", "#f3ead6", "#4f6f9f"]
	hairs = ["#3a261c", "#1f1a1c", "#a5683a", "#d9b27a", "#cfc8bb"]
	hats = [None, "#d8452f", None, "#e9d3a0", "#2a8f96"]
	for i in range(5):
		skin, top, hair = lin(skins[i]), lin(tops[i]), lin(hairs[i])
		for up in (False, True):
			b = Builder("ck_fan%s_%d" % ("up" if up else "", i), 20 + i, 60)
			z = 0.34 if up else 0.0
			# Le corps : un haricot ; les jambes devant (assis) ou dessous (debout).
			b.add(moved(lathe([(0.0, 0.0), (0.2, 0.02), (0.24, 0.18), (0.21, 0.4), (0.13, 0.56), (0.0, 0.6)], 12), T(0, 0.02, z)), "plain", ao(top, z, z + 0.6, 0.82))
			for s in (-1, 1):
				if up:
					b.add(tube([(s * 0.1, 0.0, z + 0.06), (s * 0.11, -0.02, -0.3)], [0.085, 0.07], 8), "plain", solid(lin("#4a5568")))
					b.add(tube([(s * 0.2, 0.0, z + 0.44), (s * 0.4, -0.05, z + 0.66), (s * 0.5, -0.06, z + 0.98)], [0.07, 0.065, 0.055], 8), "plain", solid(top))
					b.add(ball(0.075, s * 0.52, -0.06, z + 1.04, 1), "plain", solid(skin))
				else:
					b.add(tube([(s * 0.1, -0.05, 0.1), (s * 0.12, -0.36, 0.1), (s * 0.12, -0.4, -0.3)], [0.09, 0.085, 0.07], 8), "plain", solid(lin("#4a5568")))
					b.add(tube([(s * 0.2, 0.0, 0.44), (s * 0.25, -0.14, 0.26), (s * 0.12, -0.3, 0.24)], [0.07, 0.06, 0.055], 8), "plain", solid(top))
			hz = z + 0.86
			b.add(moved(ball(0.31, 0, 0, 0, 2), T(0, -0.01, hz) @ Matrix.Diagonal((1.0, 0.95, 0.96, 1))), "plain", solid(skin))
			if hats[i] is None:
				b.add(moved(ball(0.335, 0, 0, 0, 2), T(0, 0.045, hz + 0.055) @ Matrix.Diagonal((1.0, 0.95, 0.94, 1))), "plain", solid(hair))
				b.add(moved(ball(0.1, 0, 0, 0, 2), T(0.0, 0.3, hz + 0.16)), "plain", solid(hair))
			else:
				b.add(moved(ball(0.33, 0, 0, 0, 2), T(0, 0.06, hz + 0.03) @ Matrix.Diagonal((1.0, 0.9, 0.92, 1))), "plain", solid(hair))
				b.add(moved(lathe([(0.0, 0.0), (0.345, 0.0), (0.34, 0.12), (0.22, 0.24), (0.0, 0.27)], 14), T(0, 0.02, hz + 0.1)), "plain", solid(lin(hats[i])))
				b.add(moved(lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.035), (0.0, 0.035)], 12), T(0, -0.27, hz + 0.1)), "plain", solid(lin(hats[i])))
			for s in (-1, 1):
				b.add(moved(ball(0.038, 0, 0, 0, 1), T(s * 0.115, -0.285, hz - 0.02) @ Matrix.Diagonal((0.8, 0.5, 1.35, 1))), "plain", solid(CHAR))
			if up:
				b.add(moved(ball(0.05, 0, 0, 0, 2), T(0, -0.295, hz - 0.14) @ Matrix.Diagonal((1.2, 0.4, 1.0, 1))), "plain", solid(lin("#7a2f2a")))
			b.finish()


# ————————————————————————— La tour —————————————————————————

def tower():
	"""La tour de chronométrage : fût d'enduit à bandes, grand tableau noir, cabine vitrée, et un pneu géant couronné."""
	b = Builder("ck_tower_0", 2, 40)
	b.add(rbox(-2.6, 2.6, -2.2, 2.2, 0.0, 0.8, 0.08, 2), "stone", ao(STONE_D, 0, 0.8, 0.75))
	b.add(rbox(-2.2, 2.2, -1.8, 1.8, 0.7, 7.6, 0.14, 2), "plaster", ao(PLASTER, 0.7, 7.6, 0.8))
	for k in range(2):
		b.add(rbox(-2.24, 2.24, -1.84, 1.84, 6.7 + k * 0.42, 6.9 + k * 0.42, 0.04, 1), "plain", solid(RED if k == 0 else TEAL))
	# La porte et le tableau des temps.
	b.add(rbox(-0.6, 0.6, -1.92, -1.7, 0.8, 2.7, 0.05, 1), "wood", ao(TEAL_D, 0.8, 2.7, 0.85))
	b.add(rbox(-0.75, 0.75, -1.95, -1.76, 2.7, 2.9, 0.03, 1), "plain", solid(WHITE))
	b.add(rbox(-2.5, 2.5, -2.12, -1.78, 3.15, 6.45, 0.1, 2), "metal", ao(RED, 3.1, 6.5, 0.9))
	b.add(rbox(-2.3, 2.3, -2.18, -2.1, 3.35, 6.25, 0.04, 1), "plain", solid(lin("#1d2a2e")))
	for z in (4.2, 4.95):
		b.add(rbox(-2.2, 2.2, -2.2, -2.17, z, z + 0.03, 0.0, 1), "plain", solid(lin("#3a5057")))
	# La cabine : balcon, vitres penchées, toit.
	b.add(rbox(-3.1, 3.1, -2.8, 2.4, 7.55, 7.85, 0.08, 2), "plain", ao(CONC, 7.5, 7.9, 0.85))
	for pts in ([(-3.0, -2.7), (3.0, -2.7)], [(-3.0, -2.7), (-3.0, 2.3)], [(3.0, -2.7), (3.0, 2.3)]):
		(xa, ya), (xb, yb) = pts
		b.add(tube([(xa, ya, 8.75), (xb, yb, 8.75)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
		n = 6
		for k in range(n + 1):
			x, y = xa + (xb - xa) * k / n, ya + (yb - ya) * k / n
			b.add(tube([(x, y, 7.8), (x, y, 8.75)], [0.035, 0.035], 6), "metal", solid(TEAL_D))
	b.add(rbox(-2.0, 2.0, -1.4, 1.8, 7.8, 8.6, 0.06, 1), "plaster", ao(WHITE, 7.8, 8.6, 0.85))
	b.add(rbox(-1.95, 1.95, -1.35, 1.75, 8.6, 10.1, 0.04, 1), "glass", solid(GLASS))
	for x in (-1.95, -0.65, 0.65, 1.95):
		b.add(rbox(x - 0.06, x + 0.06, -1.42, -1.3, 8.55, 10.15, 0.02, 1), "plain", solid(WHITE))
	b.add(rbox(-2.5, 2.5, -2.0, 2.2, 10.1, 10.4, 0.1, 2), "metal", ao(TEAL, 10.1, 10.4, 0.9))
	# Le pneu géant, debout sur son socle, et sa couronne d'or.
	b.add(rbox(-0.9, 0.9, -0.6, 0.6, 10.4, 10.9, 0.08, 2), "plain", solid(WHITE))
	up = T(0, 0, 13.1) @ RX
	tyre(b, 0, 0, 0, 2.35, 1.25, up)
	for k in range(24):
		a = TAU * k / 24
		b.add(moved(rbox(-0.13, 0.13, -0.6, 0.6, 2.28, 2.44, 0.03, 1), T(0, 0, 13.1) @ Matrix.Rotation(a, 4, "Y")), "metal", solid(TYRE_L))
	b.add(moved(lathe([(0.0, -0.28), (1.3, -0.28), (1.34, 0.28), (1.18, 0.34), (0.0, 0.2)], 22), up), "metal", solid(GOLD))
	b.add(moved(lathe([(0.0, 0.0), (0.42, 0.0), (0.38, 0.16), (0.0, 0.2)], 16), T(0, -0.22, 13.1) @ RX), "metal", solid(RED))
	for k in range(5):
		a = TAU * k / 5
		b.add(moved(rbox(-0.11, 0.11, -0.37, -0.22, 0.4, 1.2, 0.03, 1), T(0, 0, 13.1) @ Matrix.Rotation(a, 4, "Y")), "metal", solid(mix(GOLD, WHITE, 0.35)))
	b.add(moved(lathe([(0.8, 0.0), (0.86, 0.0), (0.9, 0.42), (0.84, 0.42)], 18), T(0, 0, 15.42)), "metal", solid(GOLD))
	for k in range(7):
		a = TAU * k / 7
		b.add(moved(lathe([(0.2, 0.0), (0.0, 0.5), (0.0, 0.5)], 8), T(0.86 * math.cos(a), 0.86 * math.sin(a), 15.8)), "metal", solid(GOLD))
		b.add(ball(0.09, 0.86 * math.cos(a), 0.86 * math.sin(a), 16.34, 2), "lamp", solid(lin("#fff0c0")))
	return b.finish()


# ————————————————————————— Les stands —————————————————————————

def pits():
	"""Quatre boxes ouverts, leur établi, leurs piles de pneus ; dessus, une terrasse."""
	b = Builder("ck_pits_0", 3, 40)
	n, w = 4, 7.2
	x0 = -n * w / 2
	d0, d1 = -4.0, 4.0
	b.add(rbox(x0, -x0, d0, d1, 0.0, 0.06, 0.0, 1), "plain", solid(lin("#b9b2a4")))
	b.add(rbox(x0, -x0, d1 - 0.3, d1, 0.0, 4.2, 0.04, 1), "plaster", ao(PLASTER, 0, 4.2, 0.72))
	for k in range(n + 1):
		x = x0 + k * w
		b.add(rbox(x - 0.28, x + 0.28, d0, d1, 0.0, 4.2, 0.05, 1), "plaster", ao(PLASTER, 0, 4.2, 0.75))
		b.add(rbox(x - 0.4, x + 0.4, d0 - 0.12, d0 + 0.3, 0.0, 4.3, 0.06, 1), "stone", ao(STONE, 0, 4.3, 0.8))
	b.add(rbox(x0 - 0.3, -x0 + 0.3, d0 - 0.1, d1 + 0.1, 3.5, 4.2, 0.06, 1), "plaster", ao(PLASTER, 3.4, 4.2, 0.9))
	b.add(rbox(x0 - 0.5, -x0 + 0.5, d0 - 0.5, d1 + 0.2, 4.2, 4.45, 0.08, 1), "plain", solid(WHITE))
	cols = [RED, TEAL, GOLD, lin("#4f6f9f")]
	for k in range(n):
		x = x0 + (k + 0.5) * w
		c = cols[k]
		# Le rideau relevé et le numéro du box.
		b.add(moved(lathe([(0.0, 0.0), (0.26, 0.0), (0.26, 6.4), (0.0, 6.4)], 12), T(x - 3.2, d0 + 0.35, 3.3) @ RY), "metal", solid(IRON))
		b.add(rbox(x - 3.1, x + 3.1, d0 - 0.18, d0 - 0.02, 3.5, 4.15, 0.05, 1), "plain", solid(c))
		letters(b, str(k + 1), x, d0 - 0.2, 3.6, 0.5, WHITE, "lamp", 0.05)
		# Au fond : l'établi, le panneau d'outils, les pneus.
		b.add(rbox(x - 1.8, x + 1.2, d1 - 1.0, d1 - 0.35, 0.8, 0.92, 0.02, 1), "wood", solid(WOOD))
		b.add(rbox(x - 1.7, x - 0.2, d1 - 0.95, d1 - 0.35, 0.06, 0.8, 0.03, 1), "metal", ao(c, 0, 0.8, 0.8))
		b.add(rbox(x - 1.8, x + 1.2, d1 - 0.4, d1 - 0.33, 1.3, 2.5, 0.02, 1), "plain", solid(mix(c, WHITE, 0.55)))
		for i in range(5):
			b.add(rbox(x - 1.55 + i * 0.52, x - 1.43 + i * 0.52, d1 - 0.46, d1 - 0.4, 1.55 + (i % 2) * 0.2, 2.25, 0.02, 1), "metal", solid(IRON if i % 2 else RED_D))
		for i in range(3):
			tyre(b, x + 2.2, d1 - 0.95, 0.2 + i * 0.27, 0.4, 0.26)
		for i in range(2):
			tyre(b, x + 2.35, d1 - 1.85, 0.2 + i * 0.27, 0.4, 0.26)
		b.add(rbox(x - 2.95, x - 2.5, d1 - 1.4, d1 - 0.7, 0.06, 0.95, 0.04, 1), "metal", ao(RED, 0, 1, 0.8))
	# La terrasse : garde-corps, deux parasols, des transats.
	for ya, xa, xb in ((d0 - 0.35, x0 - 0.35, -x0 + 0.35),):
		b.add(tube([(xa, ya, 5.35), (xb, ya, 5.35)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
		b.add(tube([(xa, ya, 4.95), (xb, ya, 4.95)], [0.03, 0.03], 6), "metal", solid(TEAL_D))
		for k in range(17):
			x = xa + (xb - xa) * k / 16
			b.add(tube([(x, ya, 4.4), (x, ya, 5.35)], [0.04, 0.04], 6), "metal", solid(TEAL_D))
	for x, c in ((-9.5, RED), (4.6, TEAL)):
		b.add(tube([(x, 1.0, 4.4), (x, 1.0, 7.0)], [0.05, 0.05], 8), "wood", solid(WOOD))
		for k in range(8):
			bm = bmesh.new()
			a0, a1 = TAU * k / 8, TAU * (k + 1) / 8
			p = [bm.verts.new((x, 1.0, 7.25))]
			for a in (a0, a1):
				p.append(bm.verts.new((x + 1.7 * math.cos(a), 1.0 + 1.7 * math.sin(a), 6.62)))
			q = [bm.verts.new((v.co.x, v.co.y, v.co.z - 0.07)) for v in p]
			bm.faces.new(p)
			bm.faces.new(list(reversed(q)))
			for i in range(3):
				bm.faces.new((p[(i + 1) % 3], p[i], q[i], q[(i + 1) % 3]))
			bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			b.add(bm, "plain", solid(c if k % 2 else WHITE))
		b.add(moved(lathe([(0.0, 0.0), (0.5, 0.0), (0.5, 0.06), (0.0, 0.06)], 16), T(x + 0.1, 1.0, 5.15)), "wood", solid(WOOD))
	return b.finish()


# ————————————————————————— Au bord de la piste —————————————————————————

def gantry():
	"""Le portique : deux pieds treillis, une poutre à damier au-dessus de la piste, le tableau des feux côté nord."""
	b = Builder("ck_gantry_0", 4, 40)
	h = 6.4
	for y in (-7.0, 7.0):
		b.add(rbox(-0.7, 0.7, y - 0.6, y + 0.6, 0.0, 0.5, 0.06, 1), "stone", ao(CONC_D, 0, 0.5, 0.8))
		for dx, dy in ((-0.3, -0.3), (0.3, -0.3), (0.3, 0.3), (-0.3, 0.3)):
			b.add(tube([(dx, y + dy, 0.4), (dx, y + dy, h)], [0.055, 0.055], 8), "metal", solid(TEAL))
		for k in range(6):
			z = 0.6 + k * 0.95
			for (ax, ay), (bx, by) in (((-0.3, -0.3), (0.3, -0.3)), ((0.3, 0.3), (-0.3, 0.3)), ((-0.3, 0.3), (-0.3, -0.3)), ((0.3, -0.3), (0.3, 0.3))):
				b.add(tube([(ax, y + ay, z), (bx, y + by, z + 0.95)], [0.03, 0.03], 5), "metal", solid(TEAL_D))
	b.add(rbox(-0.42, 0.42, -7.5, 7.5, h, h + 0.95, 0.08, 1), "plain", ao(RED, h, h + 0.95, 0.9))
	# Le damier, sur les deux faces et dessus.
	n = 20
	for k in range(n):
		y = -7.2 + k * 14.4 / n
		for r in range(2):
			c = CHAR if (k + r) % 2 else WHITE
			for s in (-1, 1):
				b.add(rbox(s * 0.44 - 0.02, s * 0.44 + 0.02, y, y + 14.4 / n, h + 0.12 + r * 0.36, h + 0.48 + r * 0.36, 0.0, 1), "plain", solid(c))
	# Le tableau des feux, tourné vers le sud, au bout nord.
	b.add(rbox(-2.2, 2.2, 7.35, 7.65, h - 1.6, h - 0.1, 0.1, 2), "metal", solid(CHAR))
	for k in range(5):
		b.add(moved(ring(0.3, 0.05, 16, 6), T(-1.68 + k * 0.84, 7.32, h - 0.85) @ RX), "metal", solid(IRON))
	return b.finish()


def lamps():
	b = Builder("ck_light_0", 5, 60)
	b.add(moved(lathe([(0.0, 0.0), (0.27, 0.0), (0.22, 0.08), (0.0, 0.12)], 16), RX), "lamp", solid(lin("#ff4a36")))
	b.finish()
	b = Builder("ck_light_1", 5, 60)
	b.add(moved(lathe([(0.0, 0.0), (0.27, 0.0), (0.22, 0.08), (0.0, 0.12)], 16), RX), "lamp", solid(lin("#6fe07a")))
	return b.finish()


def kerb():
	"""Un mètre de vibreur : un bourrelet bas, en pente vers la piste (la piste est du côté -y)."""
	b = Builder("ck_kerb_0", 6, 30)
	bm = bmesh.new()
	prof = [(-0.5, 0.0), (-0.42, 0.045), (0.3, 0.1), (0.45, 0.085), (0.5, 0.0)]
	rows = [[bm.verts.new((x, y, z)) for y, z in prof] for x in (-0.5, 0.5)]
	for i in range(len(prof) - 1):
		bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
	bm.faces.new(rows[0])
	bm.faces.new(list(reversed(rows[1])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "paint", solid(WHITE))
	return b.finish()


def arch():
	"""L'entrée : deux colonnes de pneus, un fronton à damier, le nom du circuit."""
	b = Builder("ck_arch_0", 7, 40)
	for s in (-1, 1):
		x = s * 4.9
		for k in range(9):
			c = TYRE if k % 3 else (RED if k % 2 == 0 else WHITE)
			tyre(b, x, 0, 0.24 + k * 0.46, 0.78 - (0.04 if k % 2 else 0), 0.46, None, c)
		b.add(moved(lathe([(0.0, 0.0), (0.7, 0.0), (0.62, 0.3), (0.0, 0.42)], 16), T(x, 0, 4.2)), "metal", solid(GOLD))
	b.add(rbox(-5.6, 5.6, -0.3, 0.3, 4.5, 6.0, 0.14, 2), "metal", ao(TEAL, 4.5, 6.0, 0.88))
	b.add(rbox(-5.3, 5.3, -0.36, 0.36, 4.66, 5.84, 0.06, 1), "plain", solid(WHITE))
	letters(b, "CIRCUIT DES RESTANQUES", 0, -0.37, 4.98, 0.74, RED, "plain", 0.06)
	for k in range(22):
		b.add(rbox(-5.5 + k * 0.5, -5.0 + k * 0.5, -0.32, 0.32, 6.0, 6.25, 0.0, 1), "plain", solid(CHAR if k % 2 else WHITE))
	# Un volant géant au-dessus, incliné.
	m = T(0, -0.05, 7.15) @ Matrix.Rotation(math.radians(76), 4, "X")
	b.add(moved(ring(0.95, 0.13, 26, 8), m), "metal", solid(CHAR))
	b.add(moved(lathe([(0.0, -0.1), (0.34, -0.1), (0.3, 0.12), (0.0, 0.16)], 16), m), "metal", solid(RED))
	for a in (0.0, 2.35, 3.93):
		b.add(moved(rbox(0.25, 0.92, -0.08, 0.08, -0.04, 0.04, 0.02, 1), m @ Matrix.Rotation(a, 4, "Z")), "metal", solid(STEEL))
	return b.finish()


def post():
	"""Le poste des commissaires : une estrade, un garde-corps, un parasol de toile, l'extincteur."""
	b = Builder("ck_post_0", 8, 40)
	b.add(rbox(-1.2, 1.2, -1.0, 1.0, 0.0, 0.5, 0.05, 1), "wood", ao(WOOD, 0, 0.5, 0.8))
	b.add(rbox(1.2, 1.7, -0.45, 0.45, 0.0, 0.25, 0.03, 1), "wood", ao(WOOD, 0, 0.3, 0.8))
	for xa, ya, xb, yb in ((-1.15, -0.95, 1.15, -0.95), (-1.15, -0.95, -1.15, 0.95), (-1.15, 0.95, 1.15, 0.95)):
		b.add(tube([(xa, ya, 1.35), (xb, yb, 1.35)], [0.05, 0.05], 8), "metal", solid(RED))
		for k in range(4):
			x, y = xa + (xb - xa) * k / 3, ya + (yb - ya) * k / 3
			b.add(tube([(x, y, 0.5), (x, y, 1.35)], [0.04, 0.04], 6), "metal", solid(WHITE))
	b.add(moved(lathe([(0.0, 0.0), (0.13, 0.0), (0.14, 0.1), (0.14, 0.5), (0.05, 0.62), (0.0, 0.64)], 12), T(-0.85, 0.65, 0.5)), "metal", solid(RED))
	b.add(tube([(-0.85, 0.65, 1.12), (-0.7, 0.62, 1.2), (-0.62, 0.6, 0.85)], [0.02, 0.02, 0.02], 6), "metal", solid(CHAR))
	return b.finish()


def hoardings():
	"""Panneaux publicitaires des maisons de la région (quatre mètres)."""
	for i, (text, col, ink) in enumerate((("CLÉ-DE-DOUZE", GOLD, CHAR), ("AUTOS MIRADOR", TEAL, WHITE), ("CHAMALLOW", lin("#e58fa0"), WHITE), ("RELAIS DU SOLEIL", RED, WHITE))):
		b = Builder("ck_board_%d" % i, 9 + i, 40)
		b.add(rbox(-1.95, 1.95, -0.06, 0.06, 0.18, 1.08, 0.04, 1), "plain", ao(col, 0.18, 1.08, 0.9))
		b.add(rbox(-1.95, 1.95, 0.0, 0.08, 0.1, 0.18, 0.02, 1), "metal", solid(IRON))
		letters(b, text, 0, -0.07, 0.42, 0.5 if len(text) < 13 else 0.4, ink, "plain", 0.04)
		for s in (-1, 1):
			b.add(tube([(s * 1.6, 0.05, 0.0), (s * 1.6, 0.05, 1.0)], [0.04, 0.04], 6), "metal", solid(IRON))
			b.add(tube([(s * 1.6, 0.05, 0.9), (s * 1.6, 0.6, 0.0)], [0.03, 0.03], 6), "metal", solid(IRON))
		b.finish()


def mast():
	"""Le mât d'éclairage : quatre projecteurs penchés vers la piste (côté -y)."""
	b = Builder("ck_mast_0", 14, 40)
	b.add(lathe([(0.0, 0.0), (0.42, 0.0), (0.38, 0.35), (0.17, 0.5), (0.1, 11.4), (0.0, 11.5)], 12), "metal", ao(TEAL_D, 0, 11, 0.85))
	b.add(rbox(-1.5, 1.5, -0.1, 0.1, 11.2, 11.4, 0.04, 1), "metal", solid(TEAL_D))
	for k in range(4):
		m = T(-1.15 + k * 0.77, -0.15, 11.1) @ Matrix.Rotation(math.radians(38), 4, "X")
		b.add(moved(rbox(-0.3, 0.3, -0.16, 0.16, -0.26, 0.26, 0.05, 1), m), "metal", solid(CHAR))
		b.add(moved(rbox(-0.24, 0.24, -0.2, -0.15, -0.2, 0.2, 0.02, 1), m), "lamp", solid(lin("#fff2cc")))
	return b.finish()


def pennant():
	"""L'oriflamme : une plume de toile sur son mât souple."""
	b = Builder("ck_pennant_0", 15, 60)
	b.add(lathe([(0.0, 0.0), (0.3, 0.0), (0.26, 0.12), (0.0, 0.14)], 12), "metal", solid(CHAR))
	pts = [(0, 0, 0.1), (0, 0, 2.4), (0.1, 0, 3.6), (0.42, 0, 4.4), (0.86, 0, 4.6)]
	b.add(tube(pts, [0.035, 0.03, 0.026, 0.022, 0.018], 6), "metal", solid(WHITE))
	bm = bmesh.new()
	left = [(0.02, 1.0), (0.02, 1.8), (0.02, 2.4), (0.06, 3.0), (0.12, 3.6), (0.26, 4.1), (0.44, 4.38)]
	right = [(0.62, 1.25), (0.78, 1.8), (0.86, 2.4), (0.92, 3.0), (0.96, 3.6), (0.98, 4.1), (0.88, 4.58)]
	for y in (-0.012, 0.012):
		a = [bm.verts.new((x, y + math.sin(z * 2.1) * 0.03, z)) for x, z in left]
		c = [bm.verts.new((x, y + math.sin(z * 2.1 + 0.8) * 0.06, z)) for x, z in right]
		for i in range(len(a) - 1):
			f = (a[i], c[i], c[i + 1], a[i + 1])
			bm.faces.new(f if y < 0 else tuple(reversed(f)))
	b.add(bm, "paint", solid(WHITE))
	return b.finish()


def lorry():
	"""Le camion-atelier du paddock : cabine ronde, caisse ouverte sur le côté, auvent rayé."""
	b = Builder("ck_lorry_0", 16, 45)
	b.add(rbox(-4.2, 1.7, -1.2, 1.2, 0.75, 3.35, 0.14, 3), "metal", ao(WHITE, 0.7, 3.3, 0.82))
	b.add(rbox(-4.22, 1.72, -1.23, 1.23, 1.5, 1.95, 0.08, 2), "metal", solid(RED))
	b.add(rbox(1.85, 3.9, -1.15, 1.15, 0.6, 1.75, 0.3, 4), "metal", ao(RED, 0.6, 1.8, 0.82))
	b.add(rbox(1.9, 3.35, -1.05, 1.05, 1.6, 2.75, 0.32, 4), "metal", ao(RED, 1.6, 2.7, 0.95))
	b.add(rbox(2.95, 3.4, -0.86, 0.86, 1.8, 2.5, 0.1, 2), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(rbox(2.15, 2.95, s * 1.0 - 0.08, s * 1.0 + 0.08, 1.82, 2.48, 0.05, 1), "glass", solid(GLASS))
		b.add(moved(lathe([(0.0, 0.0), (0.16, 0.0), (0.13, 0.06), (0.0, 0.08)], 12), T(3.86, s * 0.72, 1.05) @ RY), "lamp", solid(lin("#fff2cc")))
		for x in (-3.0, -2.0, 2.9):
			tyre(b, x, s * 1.02, 0.5, 0.5, 0.34, RX)
			b.add(moved(lathe([(0.0, 0.0), (0.24, 0.0), (0.2, 0.08), (0.0, 0.1)], 12), T(x, s * 1.12, 0.5) @ (RX if s < 0 else Matrix.Rotation(math.radians(-90), 4, "X"))), "metal", solid(CREAM))
	# Le côté ouvert : l'atelier, et l'auvent.
	b.add(rbox(-3.7, 0.9, -1.26, -1.18, 1.0, 3.0, 0.04, 1), "plain", solid(lin("#3c4a50")))
	for k in range(5):
		b.add(rbox(-3.5 + k * 0.85, -2.95 + k * 0.85, -1.32, -1.22, 1.2 + (k % 2) * 0.1, 2.1, 0.03, 1), "metal", solid([GOLD, TEAL, RED, STEEL, TEAL][k]))
	for k in range(8):
		xa = -3.9 + k * 0.65
		bm = bmesh.new()
		vs = [bm.verts.new(p) for p in ((xa, -1.2, 3.25), (xa + 0.65, -1.2, 3.25), (xa + 0.65, -3.3, 2.75), (xa, -3.3, 2.75), (xa, -1.2, 3.18), (xa + 0.65, -1.2, 3.18), (xa + 0.65, -3.3, 2.68), (xa, -3.3, 2.68))]
		for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 3, 7, 4), (1, 5, 6, 2), (3, 2, 6, 7), (0, 4, 5, 1)):
			bm.faces.new([vs[i] for i in f])
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		b.add(bm, "plain", solid(TEAL if k % 2 else WHITE))
	for x in (-3.8, 1.2):
		b.add(tube([(x, -3.2, 0.0), (x, -3.2, 2.72)], [0.04, 0.04], 6), "metal", solid(STEEL))
	return b.finish()


def jack():
	"""Le cric roulant, et la pile de quatre pneus chauds sur son chariot."""
	b = Builder("ck_jack_0", 17, 45)
	b.add(rbox(-0.55, 0.45, -0.2, 0.2, 0.08, 0.2, 0.04, 1), "metal", solid(RED))
	b.add(tube([(-0.5, 0, 0.18), (-1.15, 0, 0.95)], [0.03, 0.03], 6), "metal", solid(STEEL))
	b.add(tube([(-1.15, -0.16, 0.95), (-1.15, 0.16, 0.95)], [0.035, 0.035], 6), "metal", solid(CHAR))
	b.add(rbox(0.1, 0.42, -0.12, 0.12, 0.2, 0.3, 0.02, 1), "metal", solid(IRON))
	for x in (-0.45, 0.35):
		for s in (-1, 1):
			b.add(moved(lathe([(0.0, -0.03), (0.08, -0.03), (0.08, 0.03), (0.0, 0.03)], 10), T(x, s * 0.22, 0.08) @ RX), "metal", solid(CHAR))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	stand()
	fans()
	tower()
	pits()
	gantry()
	lamps()
	kerb()
	arch()
	post()
	hoardings()
	mast()
	pennant()
	lorry()
	jack()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


main()
