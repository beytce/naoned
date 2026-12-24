# Le Relais du Soleil, station-service de la nationale (étape 41, lot E) : le totem et ses rayons qui tournent, les pompes
# rondes, l'îlot, la façade de la boutique, le portique de lavage et ses rouleaux. Tout est sculpté par script.
# Lancer : tools/blender/build.sh  (ou : python fuel.py <sortie.glb> avec le module bpy)
#
# Repères : façade vers Blender -y, origine au sol, au milieu. Ce qui bouge est un modèle à part, centré sur son axe.
import math
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
from mathutils import Matrix, Vector
from plants import lin, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao  # noqa: E402
from rooms import ball, moved, BRASS, CREAM, DARK, STEEL  # noqa: E402
from halls import box, ring, lathe, tube  # noqa: E402
from palace import letters, flat  # noqa: E402
from nightclub import sweep, spline  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "fuel_kit.glb"
SUN = lin("#ffc93f")
SUN_D = lin("#e39a2a")
CORAL = lin("#e8574a")
CORAL_D = lin("#b83f38")
TEAL = lin("#2f9aa0")
STONE = lin("#e6dcc4")
CONC = lin("#c9c0ae")
RUBBER = lin("#2c2a30")
GLASS = lin("#8fd0dc")
CHAR = lin("#2a2624")
TAU = math.tau


def totem():
	"""Le mât du bord de route : huit mètres, un soleil au bout, le prix dessous. Les rayons (fs_rays_0) tournent derrière lui."""
	b = Builder("fs_totem_0", 1, 40)
	b.add(rbox(-1.3, 1.3, -0.55, 0.55, 0.0, 0.42, 0.12, 2), "stone", ao(STONE, 0.0, 0.42, 0.8))
	for s in (-1, 1):
		b.add(tube([(s * 0.62, 0, 0.3), (s * 0.5, 0, 3.2), (s * 0.34, 0, 5.9)], [0.13, 0.12, 0.1], 10), "metal", ao(CREAM, 0.3, 5.9, 0.85))
	# Le panneau du relais, bombé, ses lettres allumées.
	b.add(rbox(-1.75, 1.75, -0.2, 0.2, 3.0, 4.35, 0.18, 3), "metal", ao(CORAL, 3.0, 4.35, 0.85))
	b.add(rbox(-1.62, 1.62, -0.24, 0.0, 3.12, 4.23, 0.12, 2), "metal", solid(CORAL_D))
	letters(b, "RELAIS", 0, -0.27, 3.94, 0.4, CREAM)
	letters(b, "DU SOLEIL", 0, -0.27, 3.5, 0.33, SUN)
	b.add(rbox(-1.0, 1.0, -0.16, 0.16, 2.1, 2.8, 0.12, 2), "metal", ao(CREAM, 2.1, 2.8, 0.88))
	letters(b, "24 H", 0, -0.18, 2.45, 0.42, TEAL, "plain")
	# Le soleil : une joue ronde, dorée, éclairée la nuit.
	b.add(moved(lathe([(0.0, -0.26), (0.92, -0.2), (1.08, 0.0), (0.92, 0.2), (0.5, 0.31), (0, 0.34)], 36), Matrix.Translation((0, 0, 6.9)) @ Matrix.Rotation(math.radians(90), 4, "X")), "lamp", solid(SUN))
	b.add(moved(ring(1.09, 0.09, 40, 8), Matrix.Translation((0, 0, 6.9)) @ Matrix.Rotation(math.radians(90), 4, "X")), "metal", solid(SUN_D))
	# Une vague au milieu : la mer devant le soleil.
	for k, z in enumerate((6.62, 6.42, 6.24)):
		w = (0.86, 0.72, 0.52)[k]
		pts = [(x / 14.0 * w, -0.33 + 0.1 * (x / 14.0) ** 2, z + 0.05 * math.sin(x * 1.1 + k)) for x in range(-14, 15)]
		b.add(sweep(pts, [0.05] * len(pts), 8), "metal", solid(CORAL))
	return b.finish()


def rays():
	"""La couronne de rayons, centrée sur son axe : pointes longues et courtes en alternance."""
	b = Builder("fs_rays_0", 2, 40)
	for k in range(16):
		a = TAU * k / 16
		long = 0.85 if k % 2 == 0 else 0.5
		piece = lathe([(0, 0), (0.17, 0.02), (0.13, long * 0.5), (0.05, long * 0.95), (0, long)], 12)
		b.add(moved(piece, Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0, 0.06, 1.2)) @ Matrix.Diagonal((1, 0.6, 1, 1))), "lamp" if k % 2 == 0 else "metal", solid(SUN if k % 2 == 0 else CORAL))
	return b.finish()


def island():
	"""L'îlot : une dalle ronde aux deux bouts, bordée de jaune, ses butoirs, le seau et la raclette, la poubelle."""
	b = Builder("fs_island_0", 3, 40)
	b.add(rbox(-2.7, 2.7, -0.62, 0.62, 0.0, 0.17, 0.12, 3), "stone", ao(CONC, 0.0, 0.17, 0.85))
	b.add(rbox(-2.6, 2.6, -0.52, 0.52, 0.12, 0.19, 0.1, 2), "stone", solid(STONE))
	for s in (-1, 1):
		pts = spline([(s * 2.42, -0.36, 0.15), (s * 2.42, -0.36, 0.7), (s * 2.42, -0.2, 0.86), (s * 2.42, 0.2, 0.86), (s * 2.42, 0.36, 0.7), (s * 2.42, 0.36, 0.15)], 20)
		b.add(sweep(pts, [0.06] * len(pts), 10), "metal", solid(SUN))
	# Entre les deux pompes : seau, raclette, poubelle, bac à fleurs.
	b.add(moved(lathe([(0, 0), (0.13, 0), (0.17, 0.3), (0.18, 0.32), (0.15, 0.3), (0.12, 0.05)], 16), Matrix.Translation((0.32, -0.2, 0.18))), "metal", solid(TEAL))
	b.add(tube([(0.36, -0.2, 0.25), (0.5, -0.14, 1.0)], [0.018, 0.018], 6), "wood", solid(lin("#b98a55")))
	b.add(rbox(0.36, 0.66, -0.19, -0.09, 0.98, 1.05, 0.02, 1), "plain", solid(RUBBER))
	b.add(moved(lathe([(0, 0), (0.2, 0), (0.24, 0.1), (0.24, 0.62), (0.2, 0.7), (0.1, 0.76), (0, 0.77)], 18), Matrix.Translation((-0.35, 0.05, 0.18))), "metal", ao(CORAL, 0.18, 0.95, 0.8))
	b.add(rbox(-0.47, -0.23, -0.21, -0.17, 0.68, 0.78, 0.03, 1), "plain", solid(DARK))
	return b.finish()


def pump(burnt=False):
	"""Une pompe ronde comme un galet, son globe-soleil, le cadran, la gâchette à droite (fs_nozzle_0 est à part)."""
	b = Builder("fs_pump_1" if burnt else "fs_pump_0", 4, 45)
	red = CHAR if burnt else CORAL
	cream = mix(CHAR, STONE, 0.12) if burnt else CREAM
	top = 0.95 if burnt else 1.62
	b.add(rbox(-0.36, 0.36, -0.27, 0.27, 0.0, 0.12, 0.05, 2), "metal", solid(DARK))
	b.add(rbox(-0.34, 0.34, -0.25, 0.25, 0.08, top, 0.17, 4), "metal", ao(red, 0.08, top, 0.8))
	if burnt:
		# Éventrée : la tôle recourbée, un moignon de tuyau.
		for k, (x, z, t) in enumerate(((-0.2, 0.95, 0.5), (0.18, 0.9, -0.6), (0.02, 0.98, 0.2))):
			b.add(moved(rbox(-0.13, 0.13, -0.012, 0.012, 0.0, 0.34, 0.01, 1), Matrix.Translation((x, -0.1 + 0.1 * k, z)) @ Matrix.Rotation(t, 4, "Y") @ Matrix.Rotation(0.3 * k - 0.3, 4, "X")), "metal", solid(CHAR))
		b.add(sweep(spline([(0.3, 0, 0.7), (0.48, 0.04, 0.55), (0.52, 0.1, 0.1), (0.7, 0.14, 0.03)], 14), [0.03] * 14, 8), "plain", solid(RUBBER))
		return b.finish()
	b.add(rbox(-0.27, 0.27, -0.285, -0.1, 0.98, 1.48, 0.09, 3), "metal", solid(cream))
	b.add(rbox(-0.21, 0.21, -0.3, -0.2, 1.2, 1.42, 0.04, 2), "lamp", solid(lin("#fff1c4")))
	for k in range(4):
		b.add(rbox(-0.17 + 0.09 * k, -0.105 + 0.09 * k, -0.31, -0.25, 1.24, 1.38, 0.012, 1), "plain", solid(DARK))
	b.add(rbox(-0.21, 0.21, -0.3, -0.2, 1.05, 1.14, 0.03, 1), "metal", solid(TEAL))
	b.add(rbox(-0.36, 0.36, -0.27, 0.27, 0.78, 0.86, 0.03, 1), "metal", solid(SUN))
	# Le globe, un petit soleil.
	b.add(moved(lathe([(0, 0), (0.11, 0), (0.09, 0.09), (0.0, 0.1)], 14), Matrix.Translation((0, 0, 1.6))), "metal", solid(BRASS))
	b.add(ball(0.2, 0, 0, 1.86, 2), "lamp", solid(SUN))
	for k in range(8):
		a = TAU * k / 8
		b.add(moved(lathe([(0, 0), (0.05, 0.01), (0.0, 0.13)], 8), Matrix.Translation((0, 0, 1.86)) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0, 0, 0.19))), "metal", solid(SUN_D))
	# Le support de la gâchette, à droite, et la sortie du tuyau.
	b.add(rbox(0.31, 0.43, -0.11, 0.09, 1.0, 1.3, 0.04, 2), "metal", solid(DARK))
	b.add(ball(0.06, 0.36, 0.05, 0.62, 2), "metal", solid(STEEL))
	return b.finish()


def nozzle():
	"""La gâchette : poignée à l'origine, le bec vers +x."""
	b = Builder("fs_nozzle_0", 5, 45)
	b.add(sweep(spline([(-0.2, 0, -0.06), (-0.08, 0, 0.0), (0.06, 0, 0.02), (0.2, 0, 0.0)], 12), [0.032, 0.04, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.042, 0.04, 0.036], 10), "metal", solid(CORAL))
	b.add(sweep(spline([(0.18, 0, 0.0), (0.32, 0, -0.02), (0.44, 0, -0.1)], 10), [0.024] * 10, 8), "metal", solid(STEEL))
	b.add(sweep(spline([(-0.12, 0, -0.06), (0.0, 0, -0.13), (0.12, 0, -0.05)], 10), [0.014] * 10, 6), "metal", solid(DARK))
	return b.finish()


def front():
	"""La façade du relais : 13 m, vitrines arrondies, bandeau corail, un soleil levant au-dessus de la porte."""
	b = Builder("fs_front_0", 6, 40)
	w = 6.5
	b.add(rbox(-w, w, -0.16, 0.1, 0.0, 0.62, 0.05, 2), "plaster", ao(TEAL, 0.0, 0.62, 0.82))
	b.add(rbox(-w - 0.05, w + 0.05, -0.2, 0.1, 0.6, 0.72, 0.04, 1), "stone", solid(CREAM))
	for s in (-1, 1):
		x0, x1 = (1.35, 5.95) if s > 0 else (-5.95, -1.35)
		b.add(rbox(x0 - 0.12, x1 + 0.12, -0.2, 0.06, 0.74, 2.72, 0.16, 3), "metal", solid(CREAM))
		b.add(rbox(x0, x1, -0.22, -0.02, 0.86, 2.6, 0.14, 3), "glass", solid(GLASS))
		for k in (1, 2):
			x = x0 + (x1 - x0) * k / 3
			b.add(rbox(x - 0.04, x + 0.04, -0.24, 0.0, 0.8, 2.66, 0.02, 1), "metal", solid(CREAM))
	b.add(rbox(-1.12, -0.92, -0.2, 0.08, 0.0, 2.72, 0.05, 2), "metal", solid(CREAM))
	b.add(rbox(0.92, 1.12, -0.2, 0.08, 0.0, 2.72, 0.05, 2), "metal", solid(CREAM))
	# L'auvent : mince, arrondi, rayé dessous ; il ne cache rien.
	b.add(rbox(-w - 0.1, w + 0.1, -0.62, 0.1, 2.82, 3.0, 0.08, 3), "metal", solid(CREAM))
	b.add(rbox(-w - 0.12, w + 0.12, -0.68, -0.56, 2.84, 2.98, 0.05, 2), "metal", solid(SUN))
	for k in range(14):
		b.add(ball(0.055, -6.1 + 12.2 * k / 13, -0.6, 2.78, 1), "lamp", solid(lin("#ffe9b0")))
	# Le bandeau et ses lettres.
	b.add(rbox(-w, w, -0.12, 0.1, 3.0, 3.95, 0.05, 2), "metal", ao(CORAL, 3.0, 3.95, 0.88))
	b.add(rbox(-w - 0.05, w + 0.05, -0.18, 0.1, 3.93, 4.06, 0.04, 1), "metal", solid(CREAM))
	letters(b, "RELAIS", -3.9, -0.16, 3.47, 0.56, CREAM)
	letters(b, "SOLEIL", 3.9, -0.16, 3.47, 0.56, CREAM)
	# Le soleil levant.
	half = [(1.25 * math.cos(math.pi * k / 24), 1.25 * math.sin(math.pi * k / 24)) for k in range(25)]
	for k in range(24):
		(x0, z0), (x1, z1) = half[k], half[k + 1]
		b.add(moved(rbox(-0.09, 0.09, -0.2, 0.05, 0.0, 1.24, 0.02, 1), Matrix.Translation((0, 0, 3.02)) @ Matrix.Rotation(math.pi / 2 - math.pi * (k + 0.5) / 24, 4, "Y")), "lamp", solid(SUN))
	for k in range(9):
		a = math.pi / 2 - math.pi * (k + 0.5) / 9
		b.add(moved(lathe([(0, 0), (0.13, 0.02), (0.05, 0.5), (0, 0.56)], 10), Matrix.Translation((0, -0.1, 3.02)) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0, 0, 1.34))), "metal", solid(SUN if k % 2 else CREAM))
	return b.finish()


def gantry():
	"""Le portique de lavage : 4,6 m de large, deux jambes et une traverse ; les rouleaux sont à part. Il glisse nord-sud."""
	b = Builder("fs_gantry_0", 7, 40)
	for s in (-1, 1):
		b.add(rbox(s * 2.15 - 0.24, s * 2.15 + 0.24, -0.52, 0.52, 0.12, 2.75, 0.14, 3), "metal", ao(TEAL, 0.12, 2.75, 0.8))
		b.add(rbox(s * 2.15 - 0.26, s * 2.15 + 0.26, -0.54, 0.54, 0.9, 1.1, 0.04, 1), "metal", solid(CREAM))
		for y in (-0.36, 0.36):
			b.add(moved(lathe([(0, -0.09), (0.13, -0.09), (0.15, -0.05), (0.15, 0.05), (0.13, 0.09), (0, 0.09)], 16), Matrix.Translation((s * 2.15, y, 0.15)) @ Matrix.Rotation(math.radians(90), 4, "Y")), "plain", solid(RUBBER))
		for z in (0.6, 1.2, 1.8, 2.3):
			b.add(moved(lathe([(0, 0), (0.05, 0), (0.03, 0.1), (0, 0.1)], 8), Matrix.Translation((s * 1.92, -0.3, z)) @ Matrix.Rotation(math.radians(-90 * s), 4, "Y")), "metal", solid(BRASS))
	b.add(rbox(-2.4, 2.4, -0.52, 0.52, 2.62, 3.08, 0.16, 3), "metal", ao(TEAL, 2.62, 3.08, 0.9))
	b.add(rbox(-2.0, 2.0, -0.58, -0.4, 2.68, 3.02, 0.08, 2), "metal", solid(CREAM))
	letters(b, "LAVAGE", 0, -0.61, 2.85, 0.27, CORAL)
	for x in (-1.55, 1.55):
		b.add(ball(0.09, x, -0.6, 2.85, 1), "lamp", solid(SUN))
	return b.finish()


def brush(side):
	"""Un rouleau : longs poils en touffes. side : debout (rayon 0,42, 2,3 m), sinon couché le long de x (3,6 m)."""
	b = Builder("fs_brush_%d" % (0 if side else 1), 8, 60)
	long = 2.2 if side else 3.4
	r = 0.46 if side else 0.4
	b.add(tube([(0, 0, 0), (0, 0, long)], [0.06, 0.06], 8), "metal", solid(STEEL))
	n = 11 if side else 16
	for k in range(n):
		z = long * (k + 0.5) / n
		prof = [(0.05, -long / n * 0.5), (r * 0.8, -long / n * 0.36), (r, 0.0), (r * 0.8, long / n * 0.36), (0.05, long / n * 0.5)]
		piece = lathe(prof, 14)
		for v in piece.verts:
			a = math.atan2(v.co.y, v.co.x)
			d = math.hypot(v.co.x, v.co.y)
			f = 1.0 + 0.16 * math.sin(a * 7 + k * 1.3) * (d / r)
			v.co.x *= f
			v.co.y *= f
		b.add(moved(piece, Matrix.Translation((0, 0, z))), "leaves" if False else "plain", solid(CORAL if k % 2 else CREAM))
	ob = b.finish()
	if not side:
		ob.data.transform(Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Translation((0, 0, -long / 2)))
	return ob


def rails():
	"""Les rails du portique, une tranche d'un mètre (nord-sud), et la grille d'écoulement au milieu."""
	b = Builder("fs_rail_0", 9, 40)
	for s in (-1, 1):
		b.add(rbox(s * 2.15 - 0.16, s * 2.15 + 0.16, -0.5, 0.5, 0.0, 0.05, 0.01, 1), "stone", solid(CONC))
		b.add(rbox(s * 2.15 - 0.04, s * 2.15 + 0.04, -0.5, 0.5, 0.04, 0.12, 0.01, 1), "metal", solid(STEEL))
	for k in range(5):
		b.add(rbox(-0.2, 0.2, -0.46 + 0.2 * k, -0.36 + 0.2 * k, 0.0, 0.03, 0.005, 1), "metal", solid(DARK))
	return b.finish()


def air():
	"""La borne de gonflage : un bonhomme-soupape, son cadran, son tuyau enroulé."""
	b = Builder("fs_air_0", 10, 45)
	b.add(rbox(-0.3, 0.3, -0.24, 0.24, 0.0, 0.14, 0.06, 2), "stone", solid(CONC))
	b.add(moved(lathe([(0, 0.1), (0.22, 0.1), (0.25, 0.3), (0.21, 0.95), (0.25, 1.15), (0.2, 1.4), (0, 1.48)], 24), Matrix.Identity(4)), "metal", ao(SUN, 0.1, 1.48, 0.82))
	b.add(moved(lathe([(0, 0.0), (0.17, 0.0), (0.18, 0.04), (0.0, 0.07)], 22), Matrix.Translation((0, -0.19, 1.17)) @ Matrix.Rotation(math.radians(90), 4, "X")), "lamp", solid(lin("#fff4dc")))
	b.add(moved(rbox(-0.008, 0.008, -0.01, 0.01, 0.0, 0.12, 0.004, 1), Matrix.Translation((0, -0.27, 1.17)) @ Matrix.Rotation(0.7, 4, "Y")), "plain", solid(CORAL))
	for k in range(3):
		b.add(moved(ring(0.2, 0.03, 24, 8), Matrix.Translation((0.0, -0.25 - 0.04 * k, 0.62)) @ Matrix.Rotation(math.radians(90), 4, "X")), "plain", solid(RUBBER))
	b.add(rbox(-0.45, 0.45, -0.03, 0.03, 1.56, 1.96, 0.06, 2), "metal", solid(TEAL))
	b.add(tube([(0, 0, 1.4), (0, 0, 1.6)], [0.04, 0.04], 8), "metal", solid(STEEL))
	letters(b, "AIR", 0, -0.05, 1.76, 0.25, CREAM)
	return b.finish()


def ice():
	"""Le bac à glaçons devant la vitrine et la cage à bouteilles de gaz."""
	b = Builder("fs_ice_0", 11, 40)
	b.add(rbox(-0.8, 0.8, -0.36, 0.36, 0.06, 1.05, 0.08, 3), "metal", ao(CREAM, 0.06, 1.05, 0.82))
	b.add(rbox(-0.74, 0.74, -0.4, -0.3, 0.3, 0.92, 0.05, 2), "metal", solid(TEAL))
	letters(b, "GLAÇONS", 0, -0.42, 0.62, 0.22, CREAM, "plain")
	for s in (-1, 1):
		b.add(moved(rbox(-0.37, 0.37, -0.35, 0.33, 0.0, 0.05, 0.02, 1), Matrix.Translation((s * 0.39, 0, 1.05)) @ Matrix.Rotation(-0.06, 4, "X")), "glass", solid(GLASS))
	c = Builder("fs_gas_0", 12, 40)
	for x in (-0.8, 0.0, 0.8):
		for y in (-0.3, 0.3):
			c.add(tube([(x, y, 0), (x, y, 1.35)], [0.025, 0.025], 6), "metal", solid(STEEL))
	for z in (0.12, 0.72, 1.33):
		for y in (-0.3, 0.3):
			c.add(rbox(-0.82, 0.82, y - 0.015, y + 0.015, z, z + 0.04, 0.005, 1), "metal", solid(STEEL))
		c.add(rbox(-0.8, 0.8, -0.3, 0.3, z, z + 0.02, 0.005, 1), "metal", solid(STEEL))
	for k in range(4):
		for z in (0.14, 0.75):
			col = (CORAL, TEAL, SUN, CORAL)[(k + int(z > 0.5)) % 4]
			c.add(moved(lathe([(0, 0), (0.15, 0), (0.17, 0.06), (0.17, 0.32), (0.11, 0.42), (0.05, 0.44), (0.05, 0.5), (0, 0.5)], 16), Matrix.Translation((-0.6 + 0.4 * k, 0, z))), "metal", ao(col, z, z + 0.5, 0.85))
	return b.finish(), c.finish()


def foam():
	"""Un paquet de mousse : des boules blanches ; il grossit puis glisse (affichage)."""
	b = Builder("fs_foam_0", 13, 60)
	for k in range(9):
		a = k * 2.4
		r = 0.05 + 0.03 * ((k * 7) % 5)
		b.add(ball(r, 0.028 * k * math.cos(a), 0.028 * k * math.sin(a), 0.02 + 0.03 * ((k * 3) % 3), 1), "plain", solid(lin("#f4fbff")))
	return b.finish()


if __name__ == "__main__":
	bpy.ops.wm.read_factory_settings(use_empty=True)
	totem(); rays(); island(); pump(); pump(True); nozzle(); front(); gantry(); brush(True); brush(False); rails(); air(); ice(); foam()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
