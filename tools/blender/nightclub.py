# Le Poulpe, boîte de nuit des docks (étape 41, lot E) : la façade prune et son enseigne, la pieuvre géante au chapeau melon
# posée sur le toit (bras séparés, ils bougent), puis la salle : cabine du DJ, enceintes, boule à facettes, faisceaux, bar,
# banquettes, vestiaire. Tout est sculpté par script, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python nightclub.py <sortie.glb> avec le module bpy)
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
from rooms import ball, moved, BRASS, BRASS_D, CREAM, DARK, STEEL  # noqa: E402
from halls import box, ring, lathe  # noqa: E402
from palace import letters, flat  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "nightclub_kit.glb"
PLUM = lin("#54376b")
PLUM_D = lin("#3a2550")
TEAL = lin("#2f8f92")
SKIN = lin("#e2618a")
SKIN_L = lin("#f7a9bb")
PINK = lin("#ff5fa8")
CYAN = lin("#4fe0e6")
SUN = lin("#ffd766")
VIOLET = lin("#a274ff")
INK = lin("#241c30")


def sweep(pts, radii, seg=10, col=None):
	"""Un tuyau continu et lisse le long de points, aux bouts arrondis."""
	bm = bmesh.new()
	pts = [Vector(p) for p in pts]
	# Autant de rayons que de points (étirés s'il en manque).
	radii = [radii[round(i * (len(radii) - 1) / max(1, len(pts) - 1))] for i in range(len(pts))]
	side = Vector((1, 0, 0))
	rings = []
	for i, p in enumerate(pts):
		d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
		side = (side - d * side.dot(d))
		side = side.normalized() if side.length > 1e-4 else d.orthogonal().normalized()
		up = d.cross(side)
		rings.append([bm.verts.new(p + (side * math.cos(TAU * k / seg) + up * math.sin(TAU * k / seg)) * radii[i]) for k in range(seg)])
	for a, b in zip(rings, rings[1:]):
		for k in range(seg):
			bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
	for r, p, out in ((rings[0], pts[0], -1), (rings[-1], pts[-1], 1)):
		d = (pts[1] - pts[0] if out < 0 else pts[-1] - pts[-2]).normalized() * out
		tip = bm.verts.new(p + d * radii[0 if out < 0 else -1] * 0.7)
		for k in range(seg):
			bm.faces.new((r[k], r[(k + 1) % seg], tip) if out > 0 else (r[(k + 1) % seg], r[k], tip))
	bm.normal_update()
	return bm


TAU = math.tau


def spline(ctrl, n):
	"""Courbe douce (Catmull-Rom) par les points donnés."""
	c = [Vector(p) for p in ctrl]
	c = [c[0] * 2 - c[1]] + c + [c[-1] * 2 - c[-2]]
	out = []
	for i in range(1, len(c) - 2):
		for k in range(n):
			t = k / n
			out.append(0.5 * ((2 * c[i]) + (c[i + 1] - c[i - 1]) * t + (2 * c[i - 1] - 5 * c[i] + 4 * c[i + 1] - c[i + 2]) * t * t + (3 * c[i] - c[i - 1] - 3 * c[i + 1] + c[i + 2]) * t ** 3))
	out.append(c[-2])
	return out


# ————————————————————————— La pieuvre du toit —————————————————————————

def octopus():
	"""Le corps : une grosse tête penchée en arrière, deux yeux mi-clos, un sourire en coin, un chapeau melon."""
	b = Builder("pl_octopus_0", 611, smooth_angle=1.2)
	head = ball(1.0, 0, 0, 0, 3)
	for v in head.verts:
		z = v.co.z
		w = 1.72 + 0.35 * max(0.0, z) - 0.28 * max(0.0, -z)
		v.co = Vector((v.co.x * w, v.co.y * w * 0.94 + 0.3 * max(0.0, z), 1.95 + z * (2.0 if z > 0 else 1.7)))
	b.add(head, "paint", ao(SKIN, 0.2, 4.0, 0.72))
	# Des taches plus claires sur le crâne.
	for a, z, r in ((-0.9, 3.1, 0.3), (-0.35, 3.62, 0.2), (0.75, 3.35, 0.26), (1.25, 2.7, 0.2), (-1.35, 2.5, 0.18)):
		w = 1.72 + 0.35 * (z - 1.95) / 2.0
		cz = math.sqrt(max(0.0, 1 - ((z - 1.95) / 2.0) ** 2))
		b.add(moved(lathe([(0.0, 0.05), (r * 0.7, 0.04), (r, 0.0), (0.0, 0.0)], 14), Matrix.Translation((math.sin(a) * w * cz, -math.cos(a) * w * 0.94 * cz + 0.3 * (z - 1.95) / 2.0, z)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi / 2 - (z - 1.95) * 0.5, 4, "X")), "plain", solid(SKIN_L))
	for s in (-1, 1):
		eye = ball(0.56, 0, 0, 0, 3)
		b.add(moved(eye, Matrix.Translation((s * 0.68, -1.42, 1.98))), "plain", solid(CREAM))
		b.add(moved(ball(0.3, 0, 0, 0, 2), Matrix.Translation((s * 0.62, -1.82, 1.9)) @ Matrix.Scale(0.55, 4, (0, 1, 0))), "plain", solid(INK))
		b.add(ball(0.075, s * 0.62 - 0.1, -1.98, 2.03, 1), "lamp", solid(lin("#ffffff")))
		# La paupière, à moitié baissée : il en a vu d'autres.
		lid = ball(0.605, 0, 0, 0, 3)
		geom = [v for v in lid.verts if v.co.z < 0.08]
		bmesh.ops.delete(lid, geom=geom, context="VERTS")
		b.add(moved(lid, Matrix.Translation((s * 0.68, -1.42, 1.98)) @ Matrix.Rotation(-0.12 * s, 4, "Y") @ Matrix.Rotation(-0.1, 4, "X")), "paint", solid(scale_col(SKIN, 0.86)))
	smile = spline([(-0.42, -1.7, 1.1), (-0.05, -1.8, 0.98), (0.35, -1.74, 1.06), (0.6, -1.58, 1.24)], 5)
	b.add(sweep(smile, [0.05] * len(smile), 6), "plain", solid(scale_col(SKIN, 0.4)))
	# Le chapeau melon, de travers.
	hat = Matrix.Translation((0.42, 0.42, 3.72)) @ Matrix.Rotation(0.24, 4, "Y") @ Matrix.Rotation(0.08, 4, "X") @ Matrix.Scale(1.3, 4)
	b.add(moved(lathe([(0.0, 0.0), (1.12, 0.0), (1.24, 0.07), (1.2, 0.14), (0.86, 0.12), (0.84, 0.4), (0.74, 0.72), (0.5, 0.92), (0.0, 1.0)], 28), hat), "plain", ao(INK, 3.6, 5.0, 0.8))
	b.add(moved(lathe([(0.85, 0.13), (0.885, 0.14), (0.88, 0.34), (0.845, 0.34)], 28), hat), "lamp", solid(SUN))
	b.finish()


def arm(name, ctrl, r0, tone, n=6):
	"""Un bras : épais à la base, qui s'enroule ; ventouses claires dessous, un tube de néon dessus."""
	b = Builder(name, 620, smooth_angle=1.2)
	pts = spline(ctrl, n)
	m = len(pts)
	rad = [r0 * (1.0 - 0.78 * (k / (m - 1)) ** 0.9) for k in range(m)]
	b.add(sweep(pts, rad, 12), "paint", solid(SKIN))
	for k in range(2, m - 1):
		d = (pts[k + 1] - pts[k - 1]).normalized()
		side = Vector((0, 0, 1)) - d * d.z
		side = side.normalized() if side.length > 0.05 else Vector((0, 1, 0))
		cross = d.cross(side)
		for s in (-1, 1):
			q = pts[k] - side * rad[k] * 0.8 + cross * s * rad[k] * 0.5
			b.add(ball(rad[k] * 0.3, q.x, q.y, q.z, 1), "plain", solid(SKIN_L))
	up = []
	for k in range(m):
		d = (pts[min(k + 1, m - 1)] - pts[max(k - 1, 0)]).normalized()
		side = Vector((0, 0, 1)) - d * d.z
		side = side.normalized() if side.length > 0.05 else Vector((0, -1, 0))
		up.append(pts[k] + side * (rad[k] + 0.02))
	b.add(sweep(up, [0.05] * m, 6), "lamp", solid(tone))
	b.finish()


def arms():
	# 0 : pend devant la façade et remonte en crosse. 1 : levé, il tient la boule. 2 : couché sur le toit, bout enroulé.
	arm("pl_arm_0", [(0, 0, 0.5), (0, -0.9, 0.75), (0, -1.75, 0.45), (0, -2.15, -0.6), (0.05, -2.25, -1.7), (0.35, -2.4, -2.3), (0.85, -2.45, -2.2), (0.95, -2.42, -1.75), (0.65, -2.4, -1.6)], 0.44, CYAN)
	arm("pl_arm_1", [(0, 0, 0.5), (0.2, -0.8, 0.7), (0.5, -1.25, 1.4), (0.55, -1.2, 2.3), (0.3, -1.1, 3.1), (0.0, -1.15, 3.75), (0.15, -1.3, 4.1)], 0.42, SUN)
	arm("pl_arm_2", [(0, 0, 0.45), (0, -1.0, 0.5), (0.1, -1.9, 0.3), (0.4, -2.7, 0.28), (1.0, -3.15, 0.26), (1.55, -2.85, 0.28), (1.45, -2.35, 0.3), (1.12, -2.45, 0.32)], 0.42, VIOLET)


# ————————————————————————— La façade —————————————————————————

def front():
	"""Façade de 13 m sur 4,8 : panneaux prune, hublots, porte dans un grand anneau de néon, l'enseigne sur sa planche."""
	b = Builder("pl_front_0", 630, smooth_angle=0.8)
	# Un soubassement de carreaux d'émail.
	for sx in (-1, 1):
		flat(b, sx * 3.95, -0.05, 0.0, 5.1, 0.12, 0.72, TEAL, "metal", 0.02)
		for k in range(10):
			flat(b, sx * (1.65 + 0.51 * k), -0.12, 0.05, 0.03, 0.02, 0.62, scale_col(TEAL, 0.75))
		flat(b, sx * 3.95, -0.06, 0.72, 5.1, 0.16, 0.09, BRASS, "metal", 0.02)
		# Hublots de cuivre : on devine la lumière dedans.
		for k, c in ((0, PINK), (1, CYAN)):
			x = sx * (2.9 + 2.0 * k)
			b.add(moved(ring(0.52, 0.1, 26, 8), Matrix.Translation((x, -0.1, 1.95)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
			b.add(moved(lathe([(0.0, 0.0), (0.5, 0.0), (0.44, 0.06), (0.0, 0.1)], 24), Matrix.Translation((x, -0.03, 1.95)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "lamp", solid(scale_col(c, 0.75)))
			for a in range(8):
				b.add(ball(0.035, x + math.cos(a * TAU / 8 + 0.2) * 0.52, -0.2, 1.95 + math.sin(a * TAU / 8 + 0.2) * 0.52, 1), "metal", solid(BRASS_D))
			# Une petite vague de néon sous chaque hublot.
			wave = spline([(x - 0.7 + 0.2 * j, -0.12, 1.12 + (0.07 if j % 2 else -0.07)) for j in range(8)], 4)
			b.add(sweep(wave, [0.028] * len(wave), 6), "lamp", solid(c))
	# Le grand anneau de la porte, coupé au sol.
	for r, th, c, m in ((1.72, 0.17, PLUM_D, "plain"), (1.5, 0.05, PINK, "lamp"), (1.93, 0.05, CYAN, "lamp")):
		pts = [(math.cos(a) * r, -0.16, 1.18 + math.sin(a) * r) for a in [(-0.76 + (math.pi + 1.52) * k / 36) for k in range(37)]]
		pts = [p for p in pts if p[2] > -0.02]
		b.add(sweep(pts, [th] * len(pts), 8), m, solid(c))
	# L'enseigne : une planche en vague, les lettres, deux flèches d'ampoules.
	board = rbox(-3.5, 3.5, -0.3, 0.02, 3.12, 4.32, 0.14, 2)
	for v in board.verts:
		v.co.z += 0.09 * math.sin(v.co.x * 1.8)
	b.add(board, "plain", solid(PLUM_D))
	letters(b, "LE POULPE", 0, -0.33, 3.38, 0.98, PINK, "lamp", 0.16, 1.05)
	for sx in (-1, 1):
		for k in range(9):
			b.add(ball(0.065, sx * 3.62, -0.2, 3.2 + 0.13 * k, 1), "lamp", solid(SUN))
	for k in range(26):
		x = -3.3 + 6.6 * k / 25
		b.add(ball(0.05, x, -0.34, 4.27 + 0.09 * math.sin(x * 1.8), 1), "lamp", solid(SUN if k % 2 else CYAN))
	b.finish()


# ————————————————————————— La salle —————————————————————————

def booth():
	"""La cabine du DJ : une grosse coquille, deux platines, la table de mixage, un rang de diodes."""
	b = Builder("pl_booth_0", 640, smooth_angle=0.9)
	desk = rbox(-1.6, 1.6, -0.42, 0.42, 0.0, 1.0, 0.12, 2)
	for v in desk.verts:
		v.co.y -= 0.18 * (1 - (v.co.x / 1.6) ** 2)
	b.add(desk, "plain", ao(PLUM_D, 0.0, 1.0, 0.7))
	for k in range(13):
		a = -1.05 + 2.1 * k / 12
		rib = [(math.sin(a) * 0.25, -0.66, 0.1), (math.sin(a) * 1.0, -0.66 + 0.14 * abs(a), 0.1 + math.cos(a) * 0.55), (math.sin(a) * 1.35, -0.62 + 0.18 * abs(a), 0.1 + math.cos(a) * 0.8)]
		b.add(sweep(spline(rib, 4), [0.035] * 9, 6), "lamp", solid([PINK, CYAN, VIOLET][k % 3]))
	for sx in (-1, 1):
		flat(b, sx * 0.95, -0.02, 1.0, 0.82, 0.64, 0.09, lin("#2c2a36"), "metal", 0.03)
		b.add(lathe([(0.0, 0.0), (0.29, 0.0), (0.29, 0.025), (0.0, 0.03)], 26, sx * 0.95 - 0.06, -0.02, 1.09), "plain", solid(INK))
		b.add(lathe([(0.0, 0.0), (0.09, 0.0), (0.0, 0.012)], 14, sx * 0.95 - 0.06, -0.02, 1.12), "plain", solid(PINK if sx < 0 else CYAN))
		b.add(sweep([(sx * 0.95 + 0.33, 0.2, 1.16), (sx * 0.95 + 0.3, -0.05, 1.16), (sx * 0.95 + 0.12, -0.12, 1.13)], [0.016] * 3, 6), "metal", solid(STEEL))
	flat(b, 0, -0.02, 1.0, 0.8, 0.62, 0.11, lin("#3b3948"), "metal", 0.03)
	for i in range(4):
		for j in range(3):
			b.add(ball(0.028, -0.27 + 0.18 * i, 0.12 - 0.12 * j, 1.12, 1), "lamp", solid([PINK, CYAN, SUN, VIOLET][(i + j) % 4]))
		flat(b, -0.27 + 0.18 * i, -0.24, 1.11, 0.03, 0.12, 0.03, CREAM)
	b.finish()


def disc():
	"""Le disque qui tourne sur la platine."""
	b = Builder("pl_disc_0", 641, smooth_angle=0.9)
	b.add(lathe([(0.0, 0.0), (0.28, 0.0), (0.28, 0.012), (0.0, 0.016)], 26), "plain", solid(lin("#1c1824")))
	b.add(moved(rbox(0.1, 0.26, -0.015, 0.015, 0.014, 0.02, 0.0), Matrix.Identity(4)), "plain", solid(lin("#5a5468")))
	b.add(lathe([(0.0, 0.0), (0.09, 0.0), (0.0, 0.024)], 14), "plain", solid(PINK))
	flat(b, 0.05, 0, 0.02, 0.05, 0.03, 0.008, CREAM)
	b.finish()


def speaker():
	"""Une colonne d'enceintes : deux grands cônes, un tweeter."""
	b = Builder("pl_speaker_0", 642, smooth_angle=0.9)
	b.add(rbox(-0.55, 0.55, -0.42, 0.42, 0.0, 2.3, 0.06, 2), "plain", ao(lin("#2d2738"), 0.0, 2.3, 0.7))
	for z, r in ((0.6, 0.4), (1.42, 0.34)):
		b.add(moved(ring(r, 0.05, 24, 8), Matrix.Translation((0, -0.42, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "lamp", solid(PINK if r > 0.35 else CYAN))
		b.add(moved(lathe([(0.0, 0.16), (r * 0.3, 0.16), (r * 0.96, 0.0), (0.0, 0.0)][::-1], 24), Matrix.Translation((0, -0.41, z)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Scale(-0.5, 4, (0, 0, 1))), "plain", solid(lin("#3d3650")))
	b.add(moved(lathe([(0.0, 0.0), (0.16, 0.0), (0.1, 0.07), (0.0, 0.08)], 16), Matrix.Translation((0, -0.42, 2.0)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(STEEL))
	b.finish()


def cone():
	"""La membrane d'une enceinte, qui bat (posée devant)."""
	b = Builder("pl_cone_0", 643, smooth_angle=1.0)
	b.add(moved(lathe([(0.0, 0.05), (0.1, 0.045), (0.13, 0.0), (0.34, 0.06), (0.36, 0.03), (0.0, -0.02)], 24), Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin("#4a4262")))
	b.finish()


def mirror_ball():
	"""La boule à facettes, sur un moteur (pivot au centre)."""
	b = Builder("pl_ball_0", 644, smooth_angle=0.1)
	rows, seg = 9, 18
	for i in range(rows):
		a0, a1 = math.pi * i / rows, math.pi * (i + 1) / rows
		for k in range(seg):
			b0, b1 = TAU * k / seg, TAU * (k + 1) / seg
			bm = bmesh.new()
			vs = [bm.verts.new(Vector((math.sin(a) * math.cos(c), math.sin(a) * math.sin(c), math.cos(a))) * 0.5) for a, c in ((a0, b0), (a1, b0), (a1, b1), (a0, b1))]
			if i == 0:
				bm.faces.new((vs[0], vs[1], vs[2]))
			elif i == rows - 1:
				bm.faces.new((vs[0], vs[1], vs[3]))
			else:
				bm.faces.new(vs)
			bm.normal_update()
			lit = (i * 7 + k * 5) % 6
			b.add(bm, "lamp" if lit == 0 else "metal", solid([lin("#ffffff"), lin("#dfe6f2"), lin("#b9c4da"), lin("#f0dce8"), lin("#9aa6c4"), lin("#cfd8ea")][lit]))
	b.finish()


def rig_():
	"""Le portique au-dessus de la piste : une poutre carrée en treillis (4 m, vers x)."""
	b = Builder("pl_truss_0", 645, smooth_angle=0.6)
	for y in (-0.16, 0.16):
		for z in (0.0, 0.32):
			b.add(sweep([(-2.0, y, z), (2.0, y, z)], [0.03, 0.03], 6), "metal", solid(STEEL))
	for k in range(8):
		x = -2.0 + 0.5 * k
		b.add(sweep([(x, -0.16, 0.0 if k % 2 else 0.32), (x + 0.5, -0.16, 0.32 if k % 2 else 0.0)], [0.018, 0.018], 5), "metal", solid(STEEL))
	b.finish()


def head():
	"""Un projecteur mobile (pivot en haut)."""
	b = Builder("pl_head_0", 646, smooth_angle=0.9)
	b.add(lathe([(0.0, -0.4), (0.17, -0.4), (0.2, -0.3), (0.14, -0.05), (0.0, 0.0)], 16), "plain", solid(lin("#2d2738")))
	b.add(lathe([(0.0, -0.405), (0.15, -0.405), (0.15, -0.4), (0.0, -0.4)], 16), "lamp", solid(CREAM))
	b.finish()


def bar():
	"""Le comptoir : 4,2 m, dessus laiton, une vague de néon sur le devant."""
	b = Builder("pl_bar_0", 647, smooth_angle=0.8)
	b.add(rbox(-2.1, 2.1, -0.3, 0.3, 0.0, 1.0, 0.05, 2), "plain", ao(PLUM_D, 0.0, 1.0, 0.7))
	flat(b, 0, -0.03, 1.0, 4.35, 0.74, 0.07, BRASS, "metal", 0.03)
	for z, c in ((0.36, CYAN), (0.62, PINK)):
		w = spline([(-1.95 + 0.3 * k, -0.33, z + (0.07 if k % 2 else -0.07)) for k in range(14)], 4)
		b.add(sweep(w, [0.026] * len(w), 6), "lamp", solid(c))
	for k, c in enumerate(("#ff7fb0", "#7fe0e8", "#ffd766")):
		x = 1.2 + 0.22 * k
		b.add(lathe([(0.0, 0.0), (0.05, 0.0), (0.012, 0.03), (0.012, 0.1), (0.085, 0.19), (0.0, 0.19)], 12, x, 0.05, 1.07), "lamp", solid(lin(c)))
	b.finish()


def shelves():
	"""Le mur de bouteilles : trois rangées éclairées par derrière."""
	b = Builder("pl_shelves_0", 648, smooth_angle=0.8)
	b.add(rbox(-2.1, 2.1, -0.16, 0.18, 0.0, 2.4, 0.04, 1), "plain", ao(INK, 0.0, 2.4, 0.7))
	for i in range(3):
		z = 0.8 + 0.5 * i
		flat(b, 0, -0.18, z - 0.05, 4.0, 0.3, 0.045, BRASS, "metal")
		b.add(rbox(-2.0, 2.0, -0.175, -0.165, z + 0.02, z + 0.4, 0.0), "lamp", solid([VIOLET, PINK, CYAN][i]))
		for k in range(16):
			b.add(moved(lathe([(0.0, 0.0), (0.055, 0.0), (0.055, 0.2), (0.02, 0.27), (0.02, 0.36), (0.0, 0.36)], 9), Matrix.Translation((-1.86 + 0.248 * k, -0.25, z))), "metal", solid([lin("#3f7a5a"), lin("#a5553a"), lin("#d8c17a"), lin("#6a4a8a"), lin("#c94f6a")][(k * 3 + i) % 5]))
	b.finish()


def sofa():
	"""Banquette ronde capitonnée, ouverte au sud (2,9 m)."""
	b = Builder("pl_sofa_0", 649, smooth_angle=0.9)
	def arc(r0, r1, z0, z1, col, puff=0.0):
		n = 18
		prof = [(r0, z0), (r1, z0), (r1, z1), (r0, z1)]
		bm = bmesh.new()
		rows = []
		for i in range(n + 1):
			a = 0.18 + (math.pi - 0.36) * i / n
			g = puff * abs(math.sin(i * math.pi / 3)) if puff else 0.0
			rows.append([bm.verts.new(((r + (g if j in (0, 3) else 0) * -1) * math.cos(a), (r - (g if j in (0, 3) else 0)) * math.sin(a), z)) for j, (r, z) in enumerate(prof)])
		for p, q in zip(rows, rows[1:]):
			for j in range(4):
				bm.faces.new((p[j], q[j], q[(j + 1) % 4], p[(j + 1) % 4]))
		bm.faces.new(rows[0])
		bm.faces.new(rows[-1][::-1])
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > 0.9], offset=0.05, segments=2, affect="EDGES")
		b.add(moved(bm, Matrix.Translation((0, -0.72, 0))), "paint", ao(lin("#ffffff"), z0, z1, 0.75))
	arc(0.72, 1.42, 0.12, 0.46, None)
	arc(1.16, 1.45, 0.4, 1.02, None, 0.04)
	b.add(sweep([(math.cos(a) * 1.44, math.sin(a) * 1.44 - 0.72, 0.07) for a in [0.18 + (math.pi - 0.36) * k / 24 for k in range(25)]], [0.04] * 25, 6), "lamp", solid(PINK))
	b.finish()


def table():
	b = Builder("pl_table_0", 650, smooth_angle=0.9)
	b.add(lathe([(0.0, 0.0), (0.26, 0.0), (0.1, 0.08), (0.08, 0.46), (0.42, 0.5), (0.42, 0.55), (0.0, 0.55)], 24), "plain", solid(INK))
	b.add(lathe([(0.0, 0.0), (0.39, 0.0), (0.36, 0.02), (0.0, 0.02)], 24, 0, 0, 0.55), "lamp", solid(scale_col(CYAN, 0.6)))
	b.finish()


def coats():
	"""Le vestiaire : une tringle et ses manteaux derrière un petit comptoir."""
	b = Builder("pl_coats_0", 651, smooth_angle=0.9)
	for sx in (-1, 1):
		b.add(sweep([(sx * 1.15, 0.0, 0.0), (sx * 1.15, 0.0, 1.75)], [0.03, 0.03], 8), "metal", solid(BRASS))
	b.add(sweep([(-1.15, 0, 1.72), (1.15, 0, 1.72)], [0.026, 0.026], 8), "metal", solid(BRASS))
	for k, c in enumerate(("#7a4a3a", "#3f5f7a", "#c79a45", "#8a3f56", "#4f6b4a", "#2f2c3a", "#c9bfae")):
		x = -0.92 + 0.3 * k
		coat = rbox(-0.1, 0.1, -0.24, 0.24, 0.62 + 0.06 * (k % 3), 1.62, 0.08, 2)
		for v in coat.verts:
			if v.co.z > 1.4:
				v.co.y *= 0.62
		b.add(moved(coat, Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(0.12 * ((k % 3) - 1), 4, "Z")), "plain", ao(lin(c), 0.6, 1.6, 0.75))
	b.finish()


def mural():
	"""Le mur derrière le DJ : la pieuvre en néon, bras ouverts (7 m sur 3)."""
	b = Builder("pl_mural_0", 652, smooth_angle=0.9)
	b.add(rbox(-3.6, 3.6, 0.0, 0.1, 0.5, 3.5, 0.05, 1), "plain", solid(INK))
	def line(ctrl, c, r=0.035, n=6):
		p = spline([(x, -0.05, z) for x, z in ctrl], n)
		b.add(sweep(p, [r] * len(p), 6), "lamp", solid(c))
	line([(-0.62, 1.55), (-0.85, 2.2), (-0.6, 2.95), (0.0, 3.2), (0.6, 2.95), (0.85, 2.2), (0.62, 1.55)], PINK, 0.045)
	for s in (-1, 1):
		line([(s * 0.62, 1.55), (s * 1.3, 1.25), (s * 2.0, 1.6), (s * 2.55, 2.3), (s * 3.1, 2.4), (s * 3.2, 1.95), (s * 2.85, 1.85)], PINK)
		line([(s * 0.5, 1.45), (s * 1.1, 0.95), (s * 1.9, 0.95), (s * 2.5, 1.3), (s * 2.95, 1.15), (s * 2.8, 0.85)], VIOLET)
		line([(s * 0.25, 1.4), (s * 0.45, 0.9), (s * 0.85, 0.68)], CYAN)
		line([(s * 0.18, 2.12), (s * 0.34, 2.28), (s * 0.5, 2.12)], CYAN)
	line([(-0.2, 1.8), (0.0, 1.72), (0.26, 1.86)], CYAN)
	line([(-0.75, 3.05), (0.0, 3.32), (0.75, 3.05)], SUN)
	for x, z in ((-1.6, 2.7), (1.5, 2.85), (-2.4, 2.9), (2.2, 2.9), (-1.9, 0.72), (1.8, 0.7)):
		b.add(moved(ring(0.1, 0.022, 14, 6), Matrix.Translation((x, -0.05, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "lamp", solid(CYAN))
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for f in (octopus, arms, front, booth, disc, speaker, cone, mirror_ball, rig_, head, bar, shelves, sofa, table, coats, mural):
		f()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
