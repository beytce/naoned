# Les grandes salles (étape 41, lot D) : ce qui remplit les banques agrandies, puis l'hôtel, le casino, la boîte de nuit
# et la gare. Tout est sculpté par script, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python halls.py <sortie.glb> avec le module bpy)
#
# Repères : ceux de rooms.py (façade vers Blender -y, origine au sol, au milieu). Chaque meuble a la taille écrite dans
# SIZES de scripts/render/rooms.gd ; le jeu l'étire à la place que lui donne le plan.
import math
import random
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
from mathutils import Matrix, Vector
from plants import lin, scale_col, Builder, solid, blob, mix  # noqa: E402
import bmesh
import shapes
import street
import refit
from shapes import rbox  # noqa: E402
from street import ao, cyl  # noqa: E402
from rooms import at, ball, moved, goods, W, WALNUT, WALNUT_D, OAK, BRASS, BRASS_D, CREAM, MARBLE, DARK, IRON, STEEL, STEEL_D, GLASS, WARM  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "halls_kit.glb"
SCREEN, SCREEN_L = lin("#24424c"), lin("#7fc4c9")
VELVET = lin("#7a2f3d")
RUBBER = lin("#2a2a30")


def tube(pts, radii, seg=8):
	"""Un tuyau par plusieurs points."""
	out = bmesh.new()
	for i in range(len(pts) - 1):
		one = shapes.tube(pts[i], pts[i + 1], (radii[i] + radii[i + 1]) / 2, seg)
		me = bpy.data.meshes.new("bout")
		one.to_mesh(me)
		one.free()
		out.from_mesh(me)
		bpy.data.meshes.remove(me)
	return out


def ring(major, minor, seg=24, sides=7):
	return street.ring(major, minor, 0.0, seg, sides)


def lathe(profile, seg, x=0.0, y=0.0, z=0.0):
	return refit.lathe(profile, seg, Matrix.Translation((x, y, z)))


def box(b, x, y, z, w, d, h, col, mat="plain", r=0.015, seg=1, shade=True):
	b.add(rbox(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z, z + h, r, seg), mat, ao(col, z, z + h, 0.8) if shade else solid(col))


def screen(b, x, y, z, w, h, tilt=0.0, seed=1):
	"""Un écran bombé d'autrefois : coque crème, image en noir et bleu avec un bout de couloir."""
	rng = random.Random(seed)
	xf = Matrix.Translation((x, y, z)) @ Matrix.Rotation(tilt, 4, "X")
	b.add(moved(rbox(-w / 2, w / 2, -0.02, 0.24, 0, h, 0.03, 2), xf), "plain", solid(lin("#cfc6b2")))
	b.add(moved(rbox(-w / 2 + 0.035, w / 2 - 0.035, -0.035, 0.0, 0.05, h - 0.035, 0.02, 2), xf), "plain", solid(SCREEN))
	# L'image : un sol en perspective, une porte, une tache claire.
	iw, ih = w - 0.09, h - 0.1
	b.add(moved(rbox(-iw / 2, iw / 2, -0.041, -0.036, 0.06, 0.06 + ih * 0.38, 0.0, 1), xf), "lamp", solid(scale_col(SCREEN_L, 0.55)))
	dx = rng.uniform(-0.3, 0.3) * iw
	b.add(moved(rbox(dx - iw * 0.11, dx + iw * 0.11, -0.043, -0.037, 0.06 + ih * 0.3, 0.06 + ih * 0.8, 0.0, 1), xf), "lamp", solid(SCREEN_L))
	b.add(moved(rbox(iw / 2 - 0.035, iw / 2 - 0.015, -0.043, -0.037, h - 0.075, h - 0.055, 0.0, 1), xf), "lamp", solid(lin("#ff6a5a")))


def monitors():
	"""Le poste de sécurité : un long bureau et son mur d'écrans, sept images de la banque."""
	b = Builder("hl_monitors_0", 301, smooth_angle=0.7)
	box(b, 0, -0.02, 0.7, 3.6, 0.72, 0.07, OAK, "wood", 0.02, 2)
	for x in (-1.68, 0.0, 1.68):
		box(b, x, 0.02, 0, 0.1, 0.62, 0.7, WALNUT, "wood")
	box(b, 0, 0.3, 0.05, 3.4, 0.05, 0.65, WALNUT_D, "wood")
	# Le meuble qui porte les écrans, légèrement couché vers l'arrière.
	box(b, 0, 0.27, 0.77, 3.5, 0.22, 1.5, lin("#4a5a5f"), "metal", 0.04, 2)
	k = 0
	for row, n in ((0, 4), (1, 4)):
		for i in range(n):
			screen(b, (i - 1.5) * 0.84, 0.08, 0.86 + row * 0.7, 0.74, 0.6, -0.05 - 0.05 * row, 11 + k)
			k += 1
	# Pupitre : boutons, manette, téléphone, tasse.
	b.add(moved(rbox(-0.75, 0.75, -0.24, 0.02, 0.0, 0.06, 0.02, 1), Matrix.Translation((0, -0.05, 0.77)) @ Matrix.Rotation(0.12, 4, "X")), "metal", solid(IRON))
	for i in range(12):
		b.add(cyl(0.018, 0.016, 0.02, 0.83, 7, -0.66 + i * 0.12, -0.2), "lamp" if i % 5 == 0 else "plain", solid(lin(["#ff6a5a", "#e8c25a", "#e9e2d0", "#7fb08a"][i % 4])))
	b.add(cyl(0.012, 0.012, 0.13, 0.83, 6, 0.0, -0.08), "metal", solid(STEEL))
	b.add(ball(0.03, 0.0, -0.08, 0.97), "plain", solid(DARK))
	b.add(cyl(0.05, 0.045, 0.1, 0.77, 10, 1.2, -0.2), "plain", solid(lin("#c9574a")))
	box(b, -1.25, -0.16, 0.77, 0.24, 0.2, 0.07, DARK)
	b.add(tube([(-1.38, -0.16, 0.88), (-1.25, -0.16, 0.9), (-1.12, -0.16, 0.88)], [0.025] * 3, 7), "plain", solid(DARK))
	return b.finish()


def keys():
	"""Le tableau des clés du poste : crochets, étiquettes, extincteur."""
	b = Builder("hl_keys_0", 302, smooth_angle=0.7)
	box(b, 0, 0.1, 0, 2.3, 0.3, 0.85, lin("#5d6b62"), "metal", 0.02, 2)
	for x in (-0.76, 0.0, 0.76):
		box(b, x, -0.06, 0.08, 0.68, 0.03, 0.68, lin("#6c7b71"), "metal")
		box(b, x + 0.22, -0.085, 0.42, 0.03, 0.03, 0.12, BRASS, "metal", 0.006)
	box(b, 0, 0.2, 1.15, 1.9, 0.08, 0.95, WALNUT, "wood", 0.02)
	box(b, 0, 0.155, 1.21, 1.78, 0.02, 0.83, lin("#e4d8bc"))
	rng = random.Random(4)
	for i in range(9):
		for j in range(3):
			x, z = -0.78 + i * 0.195, 1.36 + j * 0.24
			box(b, x, 0.13, z + 0.08, 0.02, 0.04, 0.012, BRASS, "metal", 0.0)
			if rng.random() < 0.8:
				box(b, x, 0.128, z - 0.03, 0.035, 0.012, 0.1, mix(BRASS, STEEL, rng.random()), "metal", 0.004)
				box(b, x + 0.012, 0.12, z - 0.08, 0.05, 0.01, 0.05, lin(rng.choice(["#c9574a", "#3f7a8a", "#d8a53a", "#eee6d2"])), "plain", 0.004)
	b.add(cyl(0.09, 0.09, 0.42, 0.88, 12, -0.95, 0.05), "plain", solid(lin("#c5352c")))
	b.add(cyl(0.09, 0.03, 0.07, 1.3, 12, -0.95, 0.05), "plain", solid(lin("#c5352c")))
	b.add(tube([(-0.95, 0.05, 1.38), (-0.84, -0.04, 1.36), (-0.84, -0.05, 1.05)], [0.014] * 3, 6), "plain", solid(DARK))
	return b.finish()


def pipes():
	"""Tuyaux, vanne et compteur contre un mur : le local technique."""
	b = Builder("hl_pipes_0", 303, smooth_angle=1.0)
	cols = ["#b5563a", "#4f7f8a", "#c9a13f", "#8a9296"]
	for i, (x, r) in enumerate(((-0.8, 0.09), (-0.5, 0.07), (-0.1, 0.12), (0.62, 0.07))):
		c = lin(cols[i])
		b.add(cyl(r, r, 2.3, 0.0, 12, x, 0.18), "metal", ao(c, 0, 2.3, 0.75))
		for z in (0.35, 1.5):
			b.add(cyl(r * 1.35, r * 1.35, 0.06, z, 12, x, 0.18), "metal", solid(scale_col(c, 0.75)))
	b.add(tube([(-0.5, 0.18, 1.2), (-0.3, 0.1, 1.24), (0.4, 0.1, 1.24), (0.62, 0.18, 1.2)], [0.06] * 4, 10), "metal", solid(lin(cols[3])))
	# La vanne rouge.
	b.add(moved(ring(0.17, 0.025, 18, 7), Matrix.Translation((-0.1, -0.08, 1.05)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(lin("#c5352c")))
	for k in range(4):
		a = k * math.pi / 2
		b.add(tube([(-0.1, -0.08, 1.05), (-0.1 + 0.16 * math.cos(a), -0.08, 1.05 + 0.16 * math.sin(a))], [0.014, 0.014], 5), "metal", solid(lin("#c5352c")))
	b.add(tube([(-0.1, 0.1, 1.05), (-0.1, -0.09, 1.05)], [0.03, 0.03], 7), "metal", solid(IRON))
	b.add(moved(cyl(0.13, 0.13, 0.07, 0, 16), Matrix.Translation((0.25, 0.02, 1.55)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
	b.add(moved(cyl(0.11, 0.11, 0.075, 0, 16), Matrix.Translation((0.25, 0.018, 1.55)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(CREAM))
	b.add(tube([(0.25, -0.06, 1.55), (0.31, -0.06, 1.61)], [0.008, 0.004], 4), "plain", solid(DARK))
	return b.finish()


def cabinet():
	"""Classeurs et bibliothèque de direction : dossiers à dos de couleur, coupe de golf, petite lampe."""
	b = Builder("hl_cabinet_0", 304, smooth_angle=0.7)
	box(b, 0, 0.05, 0, 2.4, 0.4, 0.8, WALNUT, "wood", 0.02, 2)
	for x in (-0.9, -0.3, 0.3, 0.9):
		for z in (0.08, 0.44):
			box(b, x, -0.155, z, 0.54, 0.03, 0.31, scale_col(OAK, 0.92), "wood", 0.012)
			box(b, x, -0.18, z + 0.2, 0.12, 0.02, 0.03, BRASS, "metal", 0.006)
	box(b, 0, 0.05, 0.8, 2.46, 0.44, 0.05, OAK, "wood", 0.015, 2)
	for x in (-1.17, 0.0, 1.17):
		box(b, x, 0.12, 0.85, 0.05, 0.26, 1.15, WALNUT, "wood")
	for z in (1.4, 1.98):
		box(b, 0, 0.12, z, 2.4, 0.28, 0.045, WALNUT, "wood")
	box(b, 0, 0.235, 0.85, 2.36, 0.03, 1.15, WALNUT_D, "wood")
	rng = random.Random(7)
	for z in (0.85, 1.445):
		for x0, x1 in ((-1.12, -0.05), (0.05, 1.12)):
			x = x0 + 0.02
			while x < x1 - 0.1:
				w = rng.uniform(0.07, 0.1)
				if rng.random() < 0.82:
					h = rng.uniform(0.36, 0.42)
					c = lin(rng.choice(["#2f5e4e", "#7a2f3d", "#2f3f5e", "#b98a3f", "#5a4636"]))
					box(b, x + w / 2, 0.1, z, w - 0.008, 0.2, h, c, "plain", 0.008)
					box(b, x + w / 2, -0.004, z + h * 0.55, w - 0.03, 0.01, h * 0.2, CREAM, "plain", 0.0)
				x += w
	b.add(lathe([(0.0, 0.0), (0.09, 0.0), (0.08, 0.02), (0.02, 0.05), (0.02, 0.14), (0.09, 0.2), (0.11, 0.3), (0.1, 0.31), (0.0, 0.24)], 14, 0.6, -0.02, 0.85), "metal", solid(BRASS))
	return b.finish()


def coffee():
	"""Le coin café du personnel : meuble bas, machine rouge, tasses, corbeille de fruits, fontaine à eau."""
	b = Builder("hl_coffee_0", 305, smooth_angle=0.75)
	box(b, -0.2, 0.0, 0, 1.6, 0.6, 0.82, lin("#e4d6b8"), "wood", 0.02, 2)
	for x in (-0.72, -0.2, 0.32):
		box(b, x, -0.305, 0.08, 0.46, 0.02, 0.66, lin("#efe4ca"), "wood", 0.012)
		box(b, x + 0.17, -0.325, 0.42, 0.02, 0.02, 0.12, BRASS, "metal", 0.005)
	box(b, -0.2, -0.01, 0.82, 1.66, 0.66, 0.05, lin("#7f5a3c"), "wood", 0.015, 2)
	# La machine à café.
	red = lin("#b8372f")
	box(b, -0.62, 0.08, 0.87, 0.42, 0.36, 0.46, red, "plain", 0.05, 3)
	box(b, -0.62, -0.12, 0.87, 0.4, 0.2, 0.04, IRON, "metal", 0.01)
	box(b, -0.62, -0.09, 1.16, 0.36, 0.1, 0.1, STEEL, "metal", 0.02, 2)
	b.add(cyl(0.03, 0.024, 0.06, 1.1, 9, -0.7, -0.13), "metal", solid(IRON))
	b.add(cyl(0.03, 0.024, 0.06, 1.1, 9, -0.54, -0.13), "metal", solid(IRON))
	for i, x in enumerate((-0.7, -0.54, -0.2, -0.08, 0.04)):
		b.add(cyl(0.04, 0.03, 0.065, 0.91 if i < 2 else 0.87, 10, x, -0.13), "plain", solid([CREAM, lin("#3f7a8a"), lin("#d8a53a")][i % 3]))
	b.add(lathe([(0.0, 0.0), (0.1, 0.0), (0.17, 0.08), (0.18, 0.1), (0.1, 0.05), (0.0, 0.03)], 16, 0.32, 0.02, 0.87), "wood", solid(OAK))
	for x, y, z, c in ((0.27, 0.0, 0.97, "#d8622f"), (0.37, 0.05, 0.97, "#c9422f"), (0.33, -0.06, 0.98, "#8fae3f"), (0.32, 0.02, 1.04, "#e0a83a")):
		b.add(ball(0.055, x, y, z), "plain", solid(lin(c)))
	# La fontaine à eau.
	box(b, 0.84, 0.05, 0, 0.32, 0.34, 0.95, lin("#eef0ea"), "plain", 0.03, 2)
	b.add(cyl(0.14, 0.14, 0.3, 0.99, 14, 0.84, 0.05), "plain", solid(lin("#a9d3dc")))
	b.add(cyl(0.14, 0.05, 0.08, 1.29, 14, 0.84, 0.05), "plain", solid(lin("#a9d3dc")))
	for x, c in ((0.78, "#3f7a8a"), (0.9, "#c9574a")):
		box(b, x, -0.14, 0.72, 0.04, 0.05, 0.05, lin(c), "plain", 0.008)
	return b.finish()


def column():
	"""Colonne de marbre veiné : socle carré, fût renflé, chapiteau et filets de laiton. Coupée à hauteur de cloison."""
	b = Builder("hl_column_0", 306, smooth_angle=1.0)
	box(b, 0, 0, 0, 0.8, 0.8, 0.16, scale_col(MARBLE, 0.9), "plain", 0.02, 2)
	b.add(lathe([(0.0, 0.16), (0.37, 0.16), (0.39, 0.2), (0.37, 0.25), (0.33, 0.28), (0.34, 0.32), (0.31, 0.36), (0.305, 1.1), (0.28, 2.02), (0.0, 2.02)], 24), "plain", ao(lin("#d9c9ae"), 0.1, 2.0, 0.8))
	for z, r in ((0.36, 0.325), (1.9, 0.3), (1.98, 0.305)):
		b.add(moved(ring(r, 0.018, 24, 6), Matrix.Translation((0, 0, z))), "metal", solid(BRASS))
	b.add(lathe([(0.0, 2.0), (0.29, 2.0), (0.33, 2.06), (0.31, 2.1), (0.38, 2.16), (0.0, 2.16)], 24), "plain", solid(MARBLE))
	box(b, 0, 0, 2.16, 0.8, 0.8, 0.1, MARBLE, "plain", 0.02, 2)
	return b.finish()


def armchairs():
	"""Deux fauteuils clubs et leur guéridon : le coin d'attente."""
	b = Builder("hl_armchairs_0", 307, smooth_angle=0.95)
	for s in (-1, 1):
		x = s * 0.52
		box(b, x, 0.02, 0.06, 0.62, 0.62, 0.24, W, "paint", 0.06, 3)
		box(b, x, -0.04, 0.27, 0.42, 0.5, 0.14, W, "paint", 0.05, 3)
		box(b, x, 0.27, 0.2, 0.6, 0.18, 0.62, W, "paint", 0.07, 3)
		for q in (-1, 1):
			box(b, x + q * 0.26, -0.01, 0.2, 0.15, 0.58, 0.34, W, "paint", 0.06, 3)
		for q in (-0.24, 0.24):
			for y in (-0.22, 0.26):
				b.add(cyl(0.02, 0.028, 0.07, 0, 7, x + q, y), "wood", solid(WALNUT_D))
	b.add(cyl(0.17, 0.17, 0.03, 0.44, 18, 0, -0.12), "wood", solid(OAK))
	b.add(cyl(0.022, 0.022, 0.44, 0, 8, 0, -0.12), "metal", solid(BRASS))
	b.add(cyl(0.12, 0.1, 0.03, 0, 14, 0, -0.12), "metal", solid(BRASS_D))
	b.add(moved(rbox(-0.09, 0.09, -0.06, 0.06, 0, 0.012, 0.0, 1), at(0.0, -0.12, 0.47, 0.4)), "plain", solid(CREAM))
	b.add(moved(rbox(-0.085, 0.085, -0.055, 0.055, 0, 0.012, 0.0, 1), at(0.01, -0.12, 0.482, 0.1)), "plain", solid(lin("#c9574a")))
	return b.finish()


def rope():
	"""File d'attente : quatre poteaux de laiton et leurs cordons de velours."""
	b = Builder("hl_rope_0", 308, smooth_angle=1.0)
	xs = [-1.3, -0.44, 0.44, 1.3]
	for x in xs:
		b.add(lathe([(0.0, 0.0), (0.13, 0.0), (0.12, 0.03), (0.03, 0.05), (0.02, 0.08), (0.02, 0.86), (0.035, 0.88), (0.035, 0.92), (0.0, 0.92)], 14, x, 0), "metal", solid(BRASS))
		b.add(ball(0.045, x, 0, 0.95), "metal", solid(BRASS))
	for a, c in zip(xs, xs[1:]):
		pts = []
		for i in range(8):
			u = i / 7
			pts.append((a + (c - a) * u, 0.0, 0.84 - 0.24 * math.sin(math.pi * u)))
		b.add(tube(pts, [0.026] * 8, 8), "plain", solid(VELVET))
	return b.finish()


def atm():
	"""Distributeur de billets : coque arrondie à la couleur de la maison, écran allumé, clavier, fente."""
	b = Builder("hl_atm_0", 309, smooth_angle=0.75)
	box(b, 0, 0.12, 0, 0.92, 0.6, 1.72, W, "paint", 0.07, 3)
	box(b, 0, -0.1, 0.0, 0.84, 0.3, 0.84, lin("#d9d2c2"), "plain", 0.03, 2)
	b.add(moved(rbox(-0.4, 0.4, -0.02, 0.36, -0.02, 0.03, 0.01, 1), Matrix.Translation((0, -0.24, 0.86)) @ Matrix.Rotation(0.3, 4, "X")), "metal", solid(STEEL_D))
	b.add(moved(rbox(-0.3, 0.3, -0.03, 0.02, 0.0, 0.4, 0.015, 1), Matrix.Translation((0, -0.17, 1.06)) @ Matrix.Rotation(-0.12, 4, "X")), "plain", solid(DARK))
	b.add(moved(rbox(-0.26, 0.26, -0.04, -0.02, 0.04, 0.36, 0.005, 1), Matrix.Translation((0, -0.17, 1.06)) @ Matrix.Rotation(-0.12, 4, "X")), "lamp", solid(lin("#8fd0d6")))
	for i in range(3):
		b.add(moved(rbox(-0.2, 0.2 - 0.12 * i, -0.045, -0.035, 0.27 - i * 0.08, 0.3 - i * 0.08, 0.0, 1), Matrix.Translation((0, -0.17, 1.06)) @ Matrix.Rotation(-0.12, 4, "X")), "plain", solid(lin("#1f4d57")))
	for i in range(4):
		for j in range(3):
			b.add(moved(rbox(-0.02, 0.02, -0.02, 0.02, 0.03, 0.045, 0.004, 1), Matrix.Translation((-0.06 + j * 0.06, -0.21 + i * 0.05, 0.875 + i * 0.015))), "plain", solid(CREAM))
	box(b, 0.24, -0.235, 0.93, 0.18, 0.05, 0.03, DARK, "plain", 0.004)
	box(b, 0, -0.27, 0.56, 0.5, 0.06, 0.09, IRON, "metal", 0.012)
	box(b, 0, -0.19, 1.54, 0.7, 0.03, 0.12, CREAM, "plain", 0.01)
	b.add(moved(cyl(0.045, 0.045, 0.02, 0, 14), Matrix.Translation((-0.26, -0.2, 1.6)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
	return b.finish()


def generator():
	"""Le groupe de secours : moteur jaune sur châssis, réservoir, grille, pot."""
	b = Builder("hl_generator_0", 310, smooth_angle=0.75)
	yellow = lin("#d8a02f")
	box(b, 0, 0, 0, 2.3, 1.1, 0.14, IRON, "metal", 0.03, 2)
	box(b, -0.3, 0, 0.14, 1.5, 0.92, 0.8, yellow, "plain", 0.05, 3)
	for i in range(7):
		box(b, -0.85 + i * 0.13, -0.465, 0.26, 0.06, 0.03, 0.5, DARK, "plain", 0.006)
	b.add(moved(cyl(0.34, 0.34, 0.5, 0, 20), Matrix.Translation((0.48, 0, 0.55)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "metal", solid(STEEL_D))
	b.add(moved(ring(0.3, 0.03, 20, 7), Matrix.Translation((1.0, 0, 0.55)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "metal", solid(IRON))
	for k in range(6):
		a = k * math.pi / 3
		b.add(tube([(1.0, 0, 0.55), (1.0, 0.3 * math.cos(a), 0.55 + 0.3 * math.sin(a))], [0.02, 0.02], 5), "metal", solid(IRON))
	b.add(tube([(-0.7, 0.2, 0.94), (-0.7, 0.2, 1.3), (-0.55, 0.2, 1.42)], [0.06, 0.06, 0.05], 10), "metal", solid(IRON))
	box(b, 0.05, -0.05, 0.94, 0.5, 0.5, 0.16, scale_col(yellow, 0.85), "plain", 0.05, 2)
	b.add(cyl(0.06, 0.06, 0.05, 1.1, 10, 0.1, -0.05), "metal", solid(IRON))
	box(b, -0.2, -0.475, 0.62, 0.34, 0.03, 0.24, lin("#e9e2d0"), "plain", 0.01)
	for i, c in enumerate(("#6fce7a", "#ff6a5a")):
		b.add(ball(0.028, -0.28 + i * 0.14, -0.495, 0.76), "lamp", solid(lin(c)))
	return b.finish()


def statue():
	"""Au milieu du grand hall : la Mirabelle de bronze sur son socle, un fruit rond et sa feuille."""
	b = Builder("hl_statue_0", 311, smooth_angle=1.0)
	b.add(cyl(0.8, 0.8, 0.16, 0, 8), "plain", solid(scale_col(MARBLE, 0.88)))
	b.add(cyl(0.66, 0.62, 0.42, 0.16, 8), "plain", ao(MARBLE, 0.1, 0.6, 0.85))
	b.add(cyl(0.7, 0.7, 0.07, 0.58, 8), "plain", solid(MARBLE))
	bronze = lin("#b8863a")
	for k in range(3):
		a = k * math.tau / 3 + 0.5
		b.add(moved(ball(0.36, 0, 0, 0), Matrix.Translation((0.3 * math.cos(a), 0.3 * math.sin(a), 0.98)) @ Matrix.Diagonal((1, 1, 1.05, 1))), "metal", ao(bronze, 0.6, 1.3, 0.75))
	b.add(ball(0.34, 0, 0, 1.46), "metal", ao(bronze, 1.1, 1.8, 0.85))
	b.add(tube([(0, 0, 1.76), (0.03, 0, 1.92), (0.12, 0, 2.06)], [0.035, 0.028, 0.022], 7), "metal", solid(scale_col(bronze, 0.7)))
	leaf = ball(0.24, 0, 0, 0)
	b.add(moved(leaf, Matrix.Translation((0.3, -0.04, 1.98)) @ Matrix.Rotation(-0.4, 4, "Y") @ Matrix.Diagonal((1.2, 0.6, 0.14, 1))), "metal", solid(lin("#5f8a5a")))
	return b.finish()


def server():
	"""Un module d'un mètre de baies : portes percées, voyants, câbles."""
	b = Builder("hl_server_0", 312, smooth_angle=0.7)
	box(b, 0, 0.0, 0, 0.96, 0.78, 2.05, lin("#39434c"), "metal", 0.02, 2)
	rng = random.Random(9)
	for s in (-1, 1):
		x = s * 0.235
		box(b, x, -0.395, 0.1, 0.43, 0.02, 1.84, lin("#4a5661"), "metal", 0.01)
		for i in range(9):
			z = 0.18 + i * 0.195
			box(b, x, -0.41, z, 0.37, 0.012, 0.15, lin("#232a30"), "plain", 0.004)
			for q in range(5):
				if rng.random() < 0.62:
					box(b, x - 0.14 + q * 0.045, -0.419, z + 0.1, 0.018, 0.008, 0.018, lin(rng.choice(["#7fe08a", "#7fe08a", "#8fd0ff", "#ffb35a"])), "lamp", 0.0)
	b.add(tube([(-0.3, 0.1, 2.05), (-0.28, 0.1, 2.2), (0.1, 0.15, 2.24), (0.5, 0.15, 2.22)], [0.03] * 4, 6), "plain", solid(lin("#c9574a")))
	b.add(tube([(0.2, 0.0, 2.05), (0.22, 0.02, 2.16), (0.5, 0.05, 2.18)], [0.025] * 3, 6), "plain", solid(lin("#3f7a8a")))
	return b.finish()


def hatch():
	"""La bouche des égouts : trou bordé de pierre, échelle qui dépasse ; à part, sa plaque de fonte."""
	b = Builder("hl_hatch_0", 313, smooth_angle=0.9)
	b.add(moved(ring(0.52, 0.09, 26, 8), Matrix.Translation((0, 0, 0.02)) @ Matrix.Diagonal((1, 1, 0.5, 1))), "plain", solid(lin("#8f8778")))
	b.add(cyl(0.48, 0.48, 0.02, 0.0, 26), "plain", solid(lin("#0d0c10")))
	for x in (-0.18, 0.18):
		b.add(tube([(x, 0.42, 0.0), (x, 0.42, 0.62), (x, 0.52, 0.74), (x, 0.6, 0.74)], [0.022] * 4, 7), "metal", solid(STEEL))
	for z in (0.14, 0.38):
		b.add(tube([(-0.18, 0.42, z), (0.18, 0.42, z)], [0.016, 0.016], 6), "metal", solid(STEEL))
	b.finish()
	b = Builder("hl_hatch_lid_0", 314, smooth_angle=0.8)
	b.add(cyl(0.5, 0.5, 0.05, 0.0, 26), "metal", solid(IRON))
	b.add(moved(ring(0.44, 0.02, 26, 6), Matrix.Translation((0, 0, 0.055))), "metal", solid(STEEL_D))
	for i in range(-3, 4):
		w = math.sqrt(max(0.0, 0.4 ** 2 - (i * 0.11) ** 2))
		box(b, 0, i * 0.11, 0.05, w * 2, 0.035, 0.014, STEEL_D, "metal", 0.004)
	b.finish()


def doors():
	"""Portes à badge : le battant plein du personnel et son lecteur ; la grille de laiton du sas."""
	b = Builder("hl_badge_0", 315, smooth_angle=0.7)
	box(b, 0, 0, 0, 0.13, 0.05, 0.22, DARK, "plain", 0.015, 2)
	box(b, 0, -0.03, 0.13, 0.08, 0.012, 0.05, lin("#6fce7a"), "lamp", 0.003)
	box(b, 0, -0.03, 0.03, 0.09, 0.014, 0.07, STEEL, "metal", 0.003)
	b.finish()
	# Grille : charnière en x = 0, longue d'un mètre vers +x (le jeu l'étire).
	b = Builder("hl_grille_0", 316, smooth_angle=0.9)
	for z in (0.05, 1.05, 2.02):
		box(b, 0.5, 0, z, 1.0, 0.06, 0.07, BRASS_D, "metal", 0.012)
	for x in (0.03, 0.97):
		box(b, x, 0, 0.05, 0.06, 0.06, 2.0, BRASS_D, "metal", 0.012)
	for i in range(1, 9):
		b.add(cyl(0.014, 0.014, 1.95, 0.08, 7, i / 9, 0), "metal", solid(BRASS))
	box(b, 0.86, 0, 0.9, 0.2, 0.1, 0.24, IRON, "metal", 0.02, 2)
	b.add(tube([(0.86, -0.06, 1.05), (0.86, -0.12, 1.05), (0.76, -0.12, 1.05)], [0.016] * 3, 7), "metal", solid(BRASS))
	b.finish()
	# Porte du personnel vitrée : bois peint, hublot, poussoir.
	b = Builder("hl_door_0", 317, smooth_angle=0.8)
	box(b, 0.5, 0, 0.02, 1.0, 0.07, 2.08, W, "paint", 0.012)
	box(b, 0.5, 0, 1.12, 0.62, 0.085, 0.72, lin("#c9d8d4"), "plain", 0.02)
	for z in (1.1, 1.82):
		box(b, 0.5, 0, z, 0.68, 0.1, 0.05, BRASS, "metal", 0.01)
	for x in (0.17, 0.83):
		box(b, x, 0, 1.1, 0.05, 0.1, 0.77, BRASS, "metal", 0.01)
	box(b, 0.5, 0, 0.1, 0.84, 0.09, 0.24, BRASS_D, "metal", 0.008)
	for y in (-0.08, 0.08):
		box(b, 0.88, y, 0.92, 0.05, 0.05, 0.2, BRASS, "metal", 0.012)
	b.finish()


def charge():
	"""La charge : trois bâtons sanglés, un réveil, deux fils."""
	b = Builder("hl_charge_0", 318, smooth_angle=0.9)
	for i, z in enumerate((-0.09, 0.0, 0.09)):
		b.add(moved(cyl(0.045, 0.045, 0.34, -0.17, 12), Matrix.Translation((0, -0.05, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")), "plain", solid(lin("#c5442f")))
	for x in (-0.09, 0.09):
		box(b, x, -0.055, -0.15, 0.035, 0.115, 0.3, DARK, "plain", 0.01)
	b.add(moved(cyl(0.07, 0.07, 0.05, 0, 16), Matrix.Translation((0, -0.1, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
	b.add(moved(cyl(0.058, 0.058, 0.055, 0, 16), Matrix.Translation((0, -0.1, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "lamp", solid(lin("#ff8a6a")))
	for s, c in ((-1, "#3f7a8a"), (1, "#e0b83a")):
		b.add(tube([(s * 0.05, -0.12, 0.05), (s * 0.12, -0.14, 0.12), (s * 0.16, -0.06, 0.1)], [0.008] * 3, 5), "plain", solid(lin(c)))
	return b.finish()


def chair():
	"""Fauteuil de bureau : assise et dossier de cuir (paint), pied à cinq branches. Tourné vers -y."""
	b = Builder("hl_chair_0", 319, smooth_angle=0.95)
	for k in range(5):
		a = k * math.tau / 5 + 0.3
		b.add(tube([(0, 0, 0.1), (0.24 * math.cos(a), 0.24 * math.sin(a), 0.05)], [0.022, 0.016], 6), "metal", solid(IRON))
		b.add(ball(0.028, 0.24 * math.cos(a), 0.24 * math.sin(a), 0.03, 1), "plain", solid(DARK))
	b.add(cyl(0.025, 0.025, 0.24, 0.08, 9), "metal", solid(STEEL))
	box(b, 0, 0.0, 0.31, 0.46, 0.44, 0.09, W, "paint", 0.04, 3)
	b.add(moved(rbox(-0.21, 0.21, -0.035, 0.035, 0.0, 0.42, 0.035, 3), Matrix.Translation((0, 0.24, 0.44)) @ Matrix.Rotation(-0.12, 4, "X")), "paint", solid(W))
	b.add(tube([(0, 0.18, 0.33), (0, 0.29, 0.38), (0, 0.27, 0.5)], [0.02] * 3, 6), "metal", solid(IRON))
	return b.finish()


def computer():
	"""L'ordinateur de bureau de la maison : gros écran crème, clavier, une pile de dossiers."""
	b = Builder("hl_computer_0", 320, smooth_angle=0.8)
	box(b, 0, 0.1, 0, 0.4, 0.3, 0.06, lin("#cfc6b2"), "plain", 0.012)
	screen(b, 0, 0.0, 0.06, 0.4, 0.34, -0.06, 5)
	box(b, 0.0, -0.22, 0, 0.38, 0.15, 0.03, lin("#d8cfbb"), "plain", 0.008)
	for j in range(3):
		box(b, 0.0, -0.265 + j * 0.04, 0.03, 0.33, 0.026, 0.008, lin("#8f8778"), "plain", 0.0)
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for make in (monitors, keys, pipes, cabinet, coffee, column, armchairs, rope, atm, generator, statue, server, hatch, doors, charge, chair, computer):
		make()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
