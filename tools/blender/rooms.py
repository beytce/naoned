# Intérieurs « maison de poupée » (étape 33 C) : comptoirs, guichets de banque, rayonnages, bureaux, lampes,
# tableaux, tapis. Tout est sculpté par script dans Blender, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python rooms.py <sortie.glb> avec le module bpy)
#
# Repères : mobilier en modules de 1 m (x de -0,5 à 0,5 ; profondeur nominale 1 m, le jeu étire), façade vers
# Blender -y ; objets de mur (w_*) : le mur est le plan y = 0, l'objet avance vers -y, hauteur comptée depuis
# le sol ; petits objets (t_*) : posés à z = 0 sur un meuble.
# Matériaux : « lamp » brille (toujours allumé dedans), « paint » et « paint2 » sont teintés par le jeu.
import math
import random
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
import bmesh
from mathutils import Vector, Matrix
from plants import lin, scale_col, Builder, solid, blob, mix  # noqa: E402
from shapes import rbox, disc, tube  # noqa: E402
from street import ao, cyl, ring, plate, bead  # noqa: E402
from refit import lathe  # noqa: E402
import emblems  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "rooms_kit.glb"
W = lin("#ffffff")
WALNUT, WALNUT_D, OAK = lin("#7a4b2c"), lin("#4f2f1d"), lin("#a87443")
BRASS, BRASS_D = lin("#c79a45"), lin("#8d682b")
CREAM, MARBLE = lin("#efe2c6"), lin("#e8ddc9")
DARK, IRON = lin("#2c2827"), lin("#3b3d40")
STEEL, STEEL_D = lin("#97a0a4"), lin("#626b70")
GLASS = lin("#cfdcd8")
WARM = lin("#ffdf9e")
# Emballages d'une épicerie d'autrefois : terre, moutarde, olive, bleu passé, crème, brique.
PACK = ["#a8432f", "#d0963a", "#6d7d42", "#3f6a78", "#eadcbc", "#c46a35", "#7a3b45", "#2f5560", "#d8b878", "#8f9a68"]
BOTTLES = ["#3f5a34", "#5a3a20", "#7c2f2a", "#c99a45", "#4a6a5e", "#d9c79a", "#6b2f3c", "#2f4a42"]


def at(x=0.0, y=0.0, z=0.0, rz=0.0, k=1.0):
	return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Scale(k, 4)


def ball(r, x, y, z, sub=2):
	return blob(r, sub - 1, Matrix.Translation((x, y, z)), random.Random(3), 0.0)


def moved(bm, xf):
	bm.transform(xf)
	return bm


# ————————————————————— Articles —————————————————————

def bottle(b, x, y, z, h, col, r=0.042):
	b.add(cyl(r, r, h * 0.62, z, 8, x, y), "plain", ao(col, z, z + h, 0.75))
	b.add(cyl(r, r * 0.36, h * 0.16, z + h * 0.62, 8, x, y), "plain", solid(col))
	b.add(cyl(r * 0.36, r * 0.36, h * 0.22, z + h * 0.78, 6, x, y), "plain", solid(scale_col(col, 0.8)))
	b.add(cyl(r * 1.04, r * 1.04, h * 0.22, z + h * 0.2, 8, x, y), "plain", solid(CREAM))


def jar(b, x, y, z, h, col, r=0.055):
	b.add(cyl(r, r, h * 0.8, z, 9, x, y), "plain", ao(col, z, z + h, 0.8))
	b.add(cyl(r * 0.86, r * 0.86, h * 0.16, z + h * 0.8, 9, x, y), "plain", solid(BRASS_D))


def pack(b, x, y, z, w, d, h, col):
	b.add(rbox(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z, z + h, 0.012, 1), "plain", ao(col, z, z + h, 0.8))
	b.add(rbox(x - w * 0.36, x + w * 0.36, y - d / 2 - 0.004, y - d / 2 + 0.004, z + h * 0.35, z + h * 0.75, 0.0, 1), "plain", solid(CREAM))


def goods(b, rng, x0, x1, y, depth, z, hmax, kind="mixed"):
	"""Une rangée d'articles posés face vers -y."""
	x = x0 + 0.03
	while x < x1 - 0.06:
		t = rng.random()
		col = lin(rng.choice(BOTTLES if kind == "bottles" else PACK))
		n = rng.randint(1, 3)
		if kind == "books":
			w = rng.uniform(0.03, 0.06)
			h = min(hmax, rng.uniform(0.2, 0.3))
			b.add(rbox(x, x + w, y - depth * 0.42, y + depth * 0.3, z, z + h, 0.006, 1), "plain", ao(col, z, z + h, 0.8))
			b.add(rbox(x - 0.001, x + w + 0.001, y - depth * 0.42 - 0.003, y - depth * 0.42 + 0.01, z + h * 0.72, z + h * 0.8, 0.0, 1), "plain", solid(BRASS))
			x += w + 0.004
			if rng.random() < 0.08:
				x += 0.1
			continue
		if kind == "boxes" or (kind == "mixed" and t < 0.4):
			w = rng.uniform(0.11, 0.17)
			h = min(hmax, rng.uniform(0.14, 0.27))
			pack(b, x + w / 2, y, z, w, depth * 0.7, h, col)
			x += w + 0.015
		elif kind == "bottles" or (kind == "mixed" and t < 0.7):
			h = min(hmax, rng.uniform(0.25, 0.34))
			for _ in range(n):
				if x > x1 - 0.08:
					break
				bottle(b, x + 0.045, y - depth * 0.12, z, h, col)
				x += 0.1
		else:
			h = min(hmax, 0.17)
			for _ in range(n):
				if x > x1 - 0.1:
					break
				jar(b, x + 0.058, y - depth * 0.12, z, h, col)
				x += 0.125


# ————————————————————— Meubles de boutique —————————————————————

def counter():
	"""Comptoir de bois : panneaux moulurés à la couleur de la boutique, plateau de noyer, barre de laiton."""
	b = Builder("rm_counter_0", 1, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.42, 0.42, 0.0, 0.96, 0.01, 1), "wood", ao(WALNUT, 0, 0.96, 0.7))
	b.add(rbox(-0.5, 0.5, -0.45, 0.45, 0.0, 0.12, 0.02, 1), "wood", solid(WALNUT_D))
	b.add(rbox(-0.43, 0.43, -0.45, -0.41, 0.2, 0.84, 0.02, 2), "paint", ao(W, 0.1, 0.9, 0.75))
	b.add(rbox(-0.33, 0.33, -0.465, -0.44, 0.3, 0.74, 0.02, 2), "paint", solid(scale_col(W, 0.82)))
	for x in (-0.5, 0.5):
		b.add(rbox(x - 0.035, x + 0.035, -0.47, -0.4, 0.12, 0.95, 0.015, 1), "wood", solid(OAK))
	b.add(rbox(-0.51, 0.51, -0.52, 0.5, 0.96, 1.03, 0.025, 2), "wood", solid(OAK))
	b.add(tube((-0.5, -0.52, 0.2), (0.5, -0.52, 0.2), 0.022, 7), "metal", solid(BRASS))
	b.add(tube((0, -0.52, 0.2), (0, -0.42, 0.2), 0.014, 6), "metal", solid(BRASS_D))
	return b.finish()


def bank_counter(k):
	"""Guichet de banque : soubassement de noyer à panneau de cuir (paint), tablette de marbre, claire-voie de
	laiton. k = 0 : grille ; k = 1 : guichet ouvert, avec son passe-monnaie et sa petite plaque."""
	b = Builder("rm_bank_counter_%d" % k, 2 + k, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.42, 0.42, 0.0, 1.02, 0.01, 1), "wood", ao(WALNUT, 0, 1.02, 0.7))
	b.add(rbox(-0.5, 0.5, -0.46, 0.45, 0.0, 0.14, 0.02, 1), "stone", solid(scale_col(MARBLE, 0.7)))
	b.add(rbox(-0.41, 0.41, -0.46, -0.41, 0.22, 0.9, 0.025, 2), "paint", ao(W, 0.1, 0.95, 0.7))
	b.add(rbox(-0.3, 0.3, -0.475, -0.45, 0.32, 0.8, 0.02, 2), "wood", solid(WALNUT))
	b.add(rbox(-0.24, 0.24, -0.485, -0.465, 0.38, 0.74, 0.015, 1), "paint", solid(scale_col(W, 0.85)))
	for x in (-0.5, 0.5):
		b.add(rbox(x - 0.05, x + 0.05, -0.48, -0.4, 0.14, 1.0, 0.02, 1), "wood", solid(WALNUT_D))
	b.add(rbox(-0.51, 0.51, -0.54, 0.5, 1.02, 1.09, 0.025, 2), "stone", ao(MARBLE, 1.0, 1.1, 0.9))
	# Claire-voie : montants, traverses, barreaux fins ; arcade au-dessus du guichet ouvert.
	for x in (-0.49, 0.49):
		b.add(tube((x, -0.02, 1.09), (x, -0.02, 1.82), 0.026, 8), "metal", solid(BRASS))
		b.add(ball(0.045, x, -0.02, 1.86), "metal", solid(BRASS))
	b.add(rbox(-0.5, 0.5, -0.04, 0.0, 1.72, 1.77, 0.01, 1), "metal", solid(BRASS))
	if k == 0:
		b.add(rbox(-0.5, 0.5, -0.035, -0.005, 1.16, 1.19, 0.005, 1), "metal", solid(BRASS))
		for i in range(9):
			x = -0.4 + i * 0.1
			b.add(tube((x, -0.02, 1.17), (x, -0.02, 1.74), 0.009, 5), "metal", solid(BRASS))
	else:
		n = 9
		prev = None
		for i in range(n + 1):
			a = math.pi * i / n
			p = (-math.cos(a) * 0.36, -0.02, 1.36 + math.sin(a) * 0.3)
			if prev:
				b.add(tube(prev, p, 0.016, 6), "metal", solid(BRASS))
			prev = p
		for x in (-0.36, 0.36):
			b.add(tube((x, -0.02, 1.09), (x, -0.02, 1.36), 0.016, 6), "metal", solid(BRASS))
		for x in (-0.43, 0.43):
			b.add(tube((x, -0.02, 1.09), (x, -0.02, 1.74), 0.009, 5), "metal", solid(BRASS))
		b.add(rbox(-0.2, 0.2, -0.3, 0.02, 1.09, 1.11, 0.008, 1), "metal", solid(BRASS_D))
		b.add(rbox(-0.16, 0.16, -0.27, -0.02, 1.108, 1.115, 0.004, 1), "metal", solid(BRASS))
		b.add(rbox(-0.17, 0.17, -0.05, 0.0, 1.77, 1.9, 0.02, 1), "wood", solid(WALNUT_D))
		b.add(rbox(-0.13, 0.13, -0.058, -0.045, 1.8, 1.87, 0.004, 1), "metal", solid(BRASS))
	return b.finish()


def gondola(k, kind):
	"""Rayonnage double face en chêne : joues, dos, trois tablettes garnies de chaque côté."""
	b = Builder("rm_shelf_%d" % k, 10 + k, smooth_angle=0.75)
	rng = random.Random(100 + k)
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.14, 0.02, 1), "wood", solid(WALNUT_D))
	b.add(rbox(-0.5, 0.5, -0.03, 0.03, 0.1, 1.62, 0.01, 1), "wood", ao(WALNUT, 0, 1.6, 0.75))
	b.add(rbox(-0.51, 0.51, -0.2, 0.2, 1.6, 1.67, 0.025, 2), "wood", solid(OAK))
	for z in (0.14, 0.62, 1.1):
		if z > 0.2:
			b.add(rbox(-0.5, 0.5, -0.44, 0.44, z - 0.035, z, 0.01, 1), "wood", solid(OAK))
			for s in (-1, 1):
				b.add(rbox(-0.5, 0.5, min(s * 0.44, s * 0.455), max(s * 0.44, s * 0.455), z - 0.05, z + 0.02, 0.005, 1), "wood", solid(WALNUT))
		for s in (-1, 1):
			part = Builder("tmp", 1)
			sub = []
			real = b.add

			def put(bm, mat, fn, s=s):
				if s > 0:
					bm.transform(Matrix.Rotation(math.pi, 4, "Z"))
				real(bm, mat, fn)
			b.add = put
			goods(b, rng, -0.49, 0.49, -0.25, 0.34, z, 0.36, kind)
			b.add = real
			part.bm.free()
	return b.finish()


def wall_rack(k, kind):
	"""Haut rayonnage adossé (bar, armurerie, tissus) : caisson de noyer, quatre tablettes garnies, corniche."""
	b = Builder("rm_backshelf_%d" % k, 20 + k, smooth_angle=0.75)
	rng = random.Random(200 + k)
	b.add(rbox(-0.5, 0.5, 0.34, 0.5, 0.0, 2.3, 0.01, 1), "wood", ao(WALNUT_D, 0, 2.3, 0.8))
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.82, 0.02, 1), "wood", ao(WALNUT, 0, 0.82, 0.7))
	b.add(rbox(-0.51, 0.51, -0.5, 0.5, 0.82, 0.88, 0.02, 2), "wood", solid(OAK))
	for x in (-0.25, 0.25):
		b.add(rbox(x - 0.21, x + 0.21, -0.49, -0.45, 0.14, 0.74, 0.02, 1), "paint", ao(W, 0.1, 0.8, 0.75))
		b.add(ball(0.025, x + (0.15 if x < 0 else -0.15), -0.5, 0.46), "metal", solid(BRASS))
	for z in (1.32, 1.76):
		b.add(rbox(-0.5, 0.5, -0.02, 0.4, z - 0.035, z, 0.01, 1), "wood", solid(OAK))
	for x in (-0.485, 0.485):
		b.add(rbox(x - 0.02, x + 0.02, -0.02, 0.4, 0.88, 2.2, 0.01, 1), "wood", solid(WALNUT))
	b.add(rbox(-0.53, 0.53, -0.08, 0.5, 2.2, 2.32, 0.03, 2), "wood", solid(WALNUT))
	b.add(rbox(-0.42, 0.42, -0.04, 0.0, 2.17, 2.2, 0.0, 1), "lamp", solid(WARM))
	for z in (0.88, 1.32, 1.76):
		if kind == "fabric":
			x = -0.4
			while x < 0.42:
				c = lin(rng.choice(["#7d3148", "#d0963a", "#3f6a78", "#eadcbc", "#6d7d42", "#a8432f", "#2f3f5a", "#c98f8a"]))
				b.add(tube((x, -0.02, z + 0.07), (x, 0.36, z + 0.07), 0.065, 10), "plain", solid(c))
				b.add(disc(x, -0.025, z + 0.07, 0.022, 0.01, 8, "y"), "wood", solid(OAK))
				if x < 0.33 and rng.random() < 0.8:
					c2 = lin(rng.choice(["#7d3148", "#d0963a", "#3f6a78", "#eadcbc", "#6d7d42"]))
					b.add(tube((x + 0.07, -0.02, z + 0.19), (x + 0.07, 0.36, z + 0.19), 0.065, 10), "plain", solid(c2))
				x += 0.14
		else:
			goods(b, rng, -0.46, 0.46, 0.17, 0.3, z, 0.36, kind)
	return b.finish()


def gun_rack():
	"""Mur de l'armurier : feutre vert, fusils, revolver et couteaux sur chevilles de laiton, tiroirs dessous."""
	b = Builder("rm_gunrack_0", 30, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, 0.34, 0.5, 0.0, 2.3, 0.01, 1), "wood", ao(WALNUT_D, 0, 2.3, 0.8))
	b.add(rbox(-0.46, 0.46, 0.3, 0.35, 0.98, 2.16, 0.01, 1), "plain", ao(lin("#34503f"), 0.9, 2.2, 0.8))
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.86, 0.02, 1), "wood", ao(WALNUT, 0, 0.86, 0.7))
	b.add(rbox(-0.51, 0.51, -0.5, 0.5, 0.86, 0.92, 0.02, 2), "wood", solid(OAK))
	for z in (0.12, 0.36, 0.6):
		b.add(rbox(-0.45, 0.45, -0.485, -0.45, z, z + 0.2, 0.015, 1), "wood", solid(OAK))
		for x in (-0.2, 0.2):
			b.add(ball(0.022, x, -0.495, z + 0.1), "metal", solid(BRASS))
	b.add(rbox(-0.53, 0.53, 0.2, 0.5, 2.2, 2.32, 0.03, 2), "wood", solid(WALNUT))
	b.add(rbox(-0.42, 0.42, 0.21, 0.25, 2.17, 2.2, 0.0, 1), "lamp", solid(WARM))
	metal, stock = lin("#43464a"), lin("#94592f")
	for z in (1.95, 1.7):
		b.add(tube((-0.44, 0.24, z), (0.14, 0.24, z - 0.02), 0.018, 7), "metal", solid(metal))
		b.add(rbox(-0.2, 0.12, 0.215, 0.265, z - 0.055, z - 0.02, 0.01, 1), "wood", solid(stock))
		b.add(rbox(0.08, 0.24, 0.215, 0.265, z - 0.07, z + 0.01, 0.012, 1), "metal", solid(metal))
		b.add(plate([(0.22, z - 0.06), (0.44, z - 0.15), (0.45, z - 0.03), (0.24, z)], 0.215, 0.265), "wood", solid(stock))
		for x in (-0.3, 0.16):
			b.add(tube((x, 0.32, z - 0.05), (x, 0.2, z - 0.05), 0.01, 5), "metal", solid(BRASS))
	for x in (-0.28, 0.2):
		b.add(rbox(x - 0.13, x + 0.09, 0.22, 0.26, 1.4, 1.46, 0.012, 1), "metal", solid(metal))
		b.add(plate([(x + 0.02, 1.42), (x + 0.1, 1.42), (x + 0.15, 1.26), (x + 0.07, 1.25)], 0.22, 0.26), "wood", solid(stock))
		b.add(rbox(x - 0.16, x + 0.02, 0.23, 0.25, 1.1, 1.14, 0.004, 1), "metal", solid(STEEL))
		b.add(rbox(x + 0.02, x + 0.14, 0.22, 0.26, 1.09, 1.15, 0.01, 1), "wood", solid(WALNUT))
	for i, c in enumerate(("#a8432f", "#3f6a78", "#d0963a")):
		b.add(rbox(-0.38 + i * 0.28, -0.18 + i * 0.28, -0.25, 0.0, 0.92, 1.03, 0.012, 1), "plain", ao(lin(c), 0.9, 1.05))
	return b.finish()


def fridge():
	"""Armoire froide émaillée crème, joues arrondies, intérieur éclairé, bouteilles et fromages, bandeau peint."""
	b = Builder("rm_fridge_0", 31, smooth_angle=0.75)
	rng = random.Random(31)
	enamel = lin("#eee5d0")
	for x in (-0.5, 0.455):
		b.add(rbox(x, x + 0.045, -0.46, 0.5, 0.0, 1.98, 0.02, 2), "plain", ao(enamel, 0, 2, 0.7))
	b.add(rbox(-0.5, 0.5, 0.4, 0.5, 0.0, 1.98, 0.01, 1), "plain", solid(lin("#c9d3cf")))
	b.add(rbox(-0.5, 0.5, 0.49, 0.52, 0.0, 1.98, 0.01, 1), "paint", ao(W, 0, 2, 0.7))
	b.add(rbox(-0.4, 0.4, 0.515, 0.535, 0.45, 1.68, 0.02, 1), "paint", solid(scale_col(W, 0.8)))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.0, 0.36, 0.04, 2), "paint", ao(W, 0, 0.36, 0.7))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 1.78, 2.05, 0.05, 3), "paint", ao(W, 1.6, 2.05, 0.8))
	b.add(rbox(-0.45, 0.45, -0.42, -0.36, 1.75, 1.785, 0.0, 1), "lamp", solid(lin("#fff1cf")))
	b.add(tube((-0.5, -0.51, 0.4), (0.5, -0.51, 0.4), 0.018, 7), "metal", solid(BRASS))
	b.add(tube((-0.5, -0.51, 1.76), (0.5, -0.51, 1.76), 0.018, 7), "metal", solid(BRASS))
	for z in (0.36, 0.84, 1.3):
		if z > 0.4:
			b.add(rbox(-0.46, 0.46, -0.4, 0.42, z - 0.025, z, 0.0, 1), "plain", solid(lin("#d8dcd4")))
		if z > 1.0:
			for i in range(3):
				x = -0.3 + i * 0.3
				b.add(cyl(0.12, 0.12, 0.1, z, 14, x, -0.15), "plain", ao(lin(["#e6c878", "#efe4c6", "#d59a4a"][i]), z, z + 0.1, 0.85))
				b.add(cyl(0.09, 0.09, 0.08, z + 0.1, 12, x, -0.15), "plain", solid(lin(["#efe4c6", "#e6c878", "#b8542f"][i])))
		else:
			for y in (-0.28, 0.0):
				col = lin(rng.choice(BOTTLES))
				for i in range(8):
					if i % 4 == 0:
						col = lin(rng.choice(BOTTLES + ["#c46a35", "#d0963a"]))
					bottle(b, -0.4 + i * 0.114, y, z, 0.33, col, 0.044)
	return b.finish()


def fish_stall():
	"""Étal du poissonnier : bac émaillé incliné, glace pilée, poissons couchés, citrons et fougères."""
	b = Builder("rm_fish_0", 32, smooth_angle=0.8)
	rng = random.Random(32)
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.72, 0.03, 1), "paint", ao(W, 0, 0.72, 0.7))
	b.add(rbox(-0.5, 0.5, -0.49, 0.47, 0.0, 0.1, 0.02, 1), "stone", solid(scale_col(MARBLE, 0.7)))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.7, 0.86, 0.03, 2), "plain", ao(lin("#e9e6da"), 0.6, 0.9, 0.85))
	for i in range(30):
		x, y = rng.uniform(-0.44, 0.44), rng.uniform(-0.42, 0.42)
		b.add(blob(rng.uniform(0.07, 0.11), 0, Matrix.Translation((x, y, 0.85 + 0.06 * (y + 0.4))) @ Matrix.Diagonal((1.2, 1.2, 0.6, 1)), rng, 0.3), "plain", solid(lin("#dfeef0")))
	kinds = [("#7d95a0", "#d9e0dc"), ("#c9694a", "#eec7a8"), ("#5a7078", "#cfd8d2"), ("#b8a05a", "#e8ddb4")]
	for r in range(3):
		top, belly = [lin(c) for c in kinds[(r + 1) % 4]]
		y = -0.28 + r * 0.28
		for i in range(3 if r != 1 else 4):
			n = 3 if r != 1 else 4
			x = -0.5 + (i + 0.5) / n
			ang = 1.35 + rng.uniform(-0.12, 0.12)
			m = Matrix.Translation((x, y, 0.93 + 0.07 * r)) @ Matrix.Rotation(ang, 4, "Z")
			bm = blob(1.0, 1, m @ Matrix.Diagonal((0.15, 0.05, 0.04, 1)), rng, 0.0)
			b.add(bm, "plain", lambda co, n, a=top, c=belly: mix(c, a, max(0.0, min(1.0, 0.5 + n.z * 0.7))))
			tail = plate([(-0.0, 0.0), (0.09, 0.07), (0.06, 0.0), (0.09, -0.07)], -0.008, 0.008)
			tail.transform(m @ Matrix.Translation((0.13, 0, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
			b.add(tail, "plain", solid(top))
			b.add(moved(bead((0, 0, 0), 0.011), m @ Matrix.Translation((-0.1, -0.025, 0.026))), "plain", solid(DARK))
	for x, y in ((-0.45, 0.02), (0.45, -0.1), (0.02, 0.42)):
		b.add(blob(0.05, 1, Matrix.Translation((x, y, 0.97)), rng, 0.0), "plain", solid(lin("#e0b83a")))
	return b.finish()


def ice_tubs():
	"""Vitrine du glacier : bacs de glace bombés de toutes les couleurs, vitre basse, meuble peint."""
	b = Builder("rm_ice_0", 33, smooth_angle=0.8)
	rng = random.Random(33)
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.8, 0.04, 2), "paint", ao(W, 0, 0.8, 0.75))
	b.add(rbox(-0.5, 0.5, -0.49, 0.47, 0.0, 0.1, 0.02, 1), "wood", solid(WALNUT_D))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.78, 0.88, 0.03, 2), "metal", solid(lin("#d9d9d0")))
	cols = ["#d98a94", "#efe2bf", "#7a4a2c", "#a9bf7a", "#e2a24a", "#c25a5a", "#9a7aa8", "#f0d06a"]
	for i in range(3):
		for j in range(2):
			x, y = -0.33 + i * 0.33, -0.2 + j * 0.42
			c = lin(cols[(i * 2 + j * 3) % 8])
			b.add(rbox(x - 0.15, x + 0.15, y - 0.19, y + 0.19, 0.86, 0.9, 0.02, 1), "metal", solid(STEEL))
			b.add(blob(1.0, 1, Matrix.Translation((x, y, 0.89)) @ Matrix.Diagonal((0.15, 0.19, 0.12, 1)), rng, 0.22, freq=2.4), "plain", lambda co, n, c=c: scale_col(c, 0.85 + 0.2 * max(0.0, n.z)))
			b.add(tube((x + 0.05, y, 0.95), (x + 0.12, y + 0.12, 1.12), 0.012, 5), "metal", solid(STEEL))
	b.add(tube((-0.5, -0.49, 1.16), (0.5, -0.49, 1.16), 0.016, 6), "metal", solid(BRASS))
	for x in (-0.49, 0.49):
		b.add(tube((x, -0.49, 0.88), (x, -0.49, 1.16), 0.014, 6), "metal", solid(BRASS))
	return b.finish()


def showcase_table():
	"""Rayon mural du bijoutier : meuble laqué, niches éclairées, bustes et écrins."""
	b = Builder("rm_jewel_0", 34, smooth_angle=0.8)
	b.add(rbox(-0.5, 0.5, 0.3, 0.5, 0.0, 2.2, 0.01, 1), "paint", ao(W, 0, 2.2, 0.7))
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.86, 0.03, 2), "paint", ao(W, 0, 0.86, 0.75))
	b.add(rbox(-0.51, 0.51, -0.5, 0.5, 0.86, 0.92, 0.02, 2), "stone", solid(MARBLE))
	for z in (1.4, 1.84):
		b.add(rbox(-0.47, 0.47, 0.02, 0.4, z - 0.02, z, 0.005, 1), "metal", solid(BRASS))
		b.add(rbox(-0.42, 0.42, 0.24, 0.28, z - 0.04, z - 0.02, 0.0, 1), "lamp", solid(WARM))
	b.add(rbox(-0.52, 0.52, 0.0, 0.5, 2.16, 2.26, 0.03, 2), "wood", solid(WALNUT))
	velvet = lin("#3f2a3c")
	for z in (0.92, 1.4, 1.84):
		for i in range(3):
			x = -0.31 + i * 0.31
			if (i + int(z * 10)) % 2 == 0:
				b.add(cyl(0.07, 0.03, 0.14, z, 10, x, 0.18), "plain", solid(velvet))
				b.add(moved(ring(0.055, 0.009, 0, 14, 5), Matrix.Translation((x, 0.16, z + 0.1)) @ Matrix.Rotation(0.5, 4, "X")), "metal", solid(BRASS))
				b.add(bead((x, 0.1, z + 0.075), 0.017), "plain", solid(lin(["#c2425a", "#3f8a9a", "#5a9a6a"][i])))
			else:
				b.add(rbox(x - 0.07, x + 0.07, 0.1, 0.22, z, z + 0.05, 0.012, 1), "plain", solid(velvet))
				b.add(moved(ring(0.03, 0.008, 0, 12, 5), Matrix.Translation((x, 0.14, z + 0.07)) @ Matrix.Rotation(1.3, 4, "X")), "metal", solid(BRASS))
	return b.finish()


def showcase(k):
	"""Vitrine de bijoutier : meuble laqué, velours sombre, écrins et bustes, cadre de laiton. Le verre est
	ajouté par le jeu (transparent). k = 1 : brisée et vidée."""
	b = Builder("rm_showcase_%d" % k, 45 + k, smooth_angle=0.75)
	rng = random.Random(45)
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.0, 0.82, 0.03, 2), "paint", ao(W, 0, 0.82, 0.7))
	b.add(rbox(-0.5, 0.5, -0.52, 0.52, 0.0, 0.08, 0.02, 1), "metal", solid(BRASS_D))
	for s in (-1, 1):
		b.add(rbox(-0.36, 0.36, min(s * 0.5, s * 0.52), max(s * 0.5, s * 0.52), 0.2, 0.7, 0.012, 1), "paint", solid(scale_col(W, 1.25)))
		b.add(rbox(min(s * 0.5, s * 0.515), max(s * 0.5, s * 0.515), -0.36, 0.36, 0.2, 0.7, 0.012, 1), "paint", solid(scale_col(W, 1.25)))
	velvet = lin("#4a1f36")
	b.add(rbox(-0.48, 0.48, -0.48, 0.48, 0.82, 0.86, 0.01, 1), "plain", solid(velvet))
	for x in (-0.49, 0.49):
		for y in (-0.49, 0.49):
			b.add(rbox(x - 0.014, x + 0.014, y - 0.014, y + 0.014, 0.82, 1.26, 0.0, 1), "metal", solid(BRASS))
	for z in (0.86, 1.26):
		for s in (-0.49, 0.49):
			b.add(rbox(-0.5, 0.5, s - 0.012, s + 0.012, z - 0.012, z + 0.012, 0.0, 1), "metal", solid(BRASS))
			b.add(rbox(s - 0.012, s + 0.012, -0.5, 0.5, z - 0.012, z + 0.012, 0.0, 1), "metal", solid(BRASS))
	if k == 0:
		for x, y in ((-0.27, 0.2), (0.27, 0.2), (0.0, -0.05)):
			b.add(cyl(0.085, 0.035, 0.17, 0.86, 12, x, y), "plain", solid(lin("#eadcc4")))
			b.add(moved(ring(0.066, 0.012, 0, 16, 5), Matrix.Translation((x, y - 0.02, 0.98)) @ Matrix.Rotation(0.5, 4, "X")), "metal", solid(BRASS))
			b.add(bead((x, y - 0.09, 0.945), 0.022), "plain", solid(lin(rng.choice(["#c2425a", "#3f8a9a", "#5a9a6a"]))))
		for i in range(5):
			x, y = -0.36 + i * 0.18, -0.32
			b.add(rbox(x - 0.055, x + 0.055, y - 0.05, y + 0.05, 0.86, 0.91, 0.012, 1), "plain", solid(lin("#2f4a52" if i % 2 else "#7a3040")))
			b.add(moved(ring(0.03, 0.009, 0, 12, 5), Matrix.Translation((x, y, 0.925)) @ Matrix.Rotation(1.2, 4, "X")), "metal", solid(BRASS))
			b.add(bead((x, y - 0.005, 0.958), 0.014), "plain", solid(lin(["#e8f0f0", "#c2425a", "#5a9a6a", "#3f8a9a", "#e2b03a"][i])))
	else:
		for i in range(26):
			x, y = rng.uniform(-0.44, 0.44), rng.uniform(-0.44, 0.44)
			s = rng.uniform(0.02, 0.055)
			m = Matrix.Translation((x, y, 0.862)) @ Matrix.Rotation(rng.uniform(0, 6), 4, "Z")
			b.add(moved(plate([(-s, 0), (s, 0), (rng.uniform(-s, s), s * 1.4)], -0.004, 0.004), m @ Matrix.Rotation(-math.pi / 2 + rng.uniform(-0.4, 0.4), 4, "X")), "plain", solid(lin("#c9dedd")))
	return b.finish()


def desk():
	"""Bureau ministre en noyer : dessus de cuir (paint), panneaux, caissons. Les objets se posent dessus."""
	b = Builder("rm_desk_0", 35, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.72, 0.79, 0.02, 2), "wood", solid(OAK))
	b.add(rbox(-0.44, 0.44, -0.42, 0.42, 0.785, 0.797, 0.004, 1), "paint", solid(W))
	b.add(rbox(-0.5, 0.5, -0.45, -0.38, 0.06, 0.72, 0.01, 1), "wood", ao(WALNUT, 0, 0.72, 0.7))
	b.add(rbox(-0.4, 0.4, -0.475, -0.44, 0.16, 0.64, 0.02, 1), "wood", ao(OAK, 0.1, 0.7, 0.75))
	for x in (-0.48, 0.48):
		b.add(rbox(x - 0.03, x + 0.03, -0.46, 0.44, 0.0, 0.72, 0.01, 1), "wood", ao(WALNUT, 0, 0.72, 0.7))
	return b.finish()


def boxes_wall():
	"""Mur de coffres individuels : portes d'acier patiné bordées de laiton, numéros, serrures."""
	b = Builder("rm_lockers_0", 36, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.18, 0.22, 0.0, 2.5, 0.01, 1), "metal", ao(STEEL_D, 0, 2.5, 0.75))
	b.add(rbox(-0.5, 0.5, -0.24, 0.22, 0.0, 0.14, 0.02, 1), "metal", solid(IRON))
	b.add(rbox(-0.51, 0.51, -0.25, 0.22, 2.42, 2.55, 0.025, 2), "metal", solid(BRASS_D))
	rng = random.Random(36)
	rows = [(0.16, 0.5, 2), (0.68, 0.32, 3), (1.02, 0.32, 3), (1.36, 0.32, 3), (1.7, 0.32, 3), (2.04, 0.34, 3)]
	for z0, h, n in rows:
		for i in range(n):
			w = 0.98 / n
			x0 = -0.49 + i * w
			c = mix(STEEL, lin("#b0a48a"), rng.uniform(0.1, 0.55))
			b.add(rbox(x0 + 0.012, x0 + w - 0.012, -0.215, -0.17, z0, z0 + h - 0.02, 0.012, 1), "metal", solid(scale_col(c, rng.uniform(0.9, 1.05))))
			b.add(rbox(x0 + w * 0.3, x0 + w * 0.62, -0.222, -0.21, z0 + h * 0.62, z0 + h * 0.8, 0.003, 1), "metal", solid(BRASS))
			b.add(ball(0.02, x0 + w * 0.78, -0.225, z0 + h * 0.38, 1), "metal", solid(BRASS))
	return b.finish()


def bench():
	"""Banquette capitonnée : pieds de laiton, assise et dossier de velours (paint)."""
	b = Builder("rm_bench_0", 37, smooth_angle=0.9)
	for x in (-0.42, 0.42):
		for y in (-0.34, 0.34):
			b.add(cyl(0.022, 0.03, 0.2, 0.0, 7, x, y), "metal", solid(BRASS))
	b.add(rbox(-0.5, 0.5, -0.44, 0.44, 0.18, 0.26, 0.02, 1), "wood", solid(WALNUT))
	for x in (-0.25, 0.25):
		b.add(rbox(x - 0.25, x + 0.25, -0.46, 0.3, 0.25, 0.45, 0.07, 3), "paint", ao(W, 0.2, 0.45, 0.8))
		b.add(rbox(x - 0.25, x + 0.25, 0.22, 0.46, 0.4, 0.92, 0.08, 3), "paint", ao(W, 0.3, 0.9, 0.85))
		b.add(ball(0.022, x, -0.08, 0.45, 1), "metal", solid(BRASS))
	return b.finish()


def town_model():
	"""Maquette de « Mirabelle Nouvelle » : table nappée de vert, plan de carton, tours blanches alignées au
	cordeau, front de mer ; ce que le maire veut mettre à la place du Vieux-Carillon."""
	b = Builder("rm_model_0", 38, smooth_angle=0.7)
	rng = random.Random(38)
	b.add(rbox(-1.5, 1.5, -1.0, 1.0, 0.0, 0.72, 0.03, 1), "paint", ao(W, 0, 0.75, 0.6))
	b.add(rbox(-1.55, 1.55, -1.05, 1.05, 0.72, 0.8, 0.02, 2), "wood", solid(WALNUT))
	b.add(rbox(-1.45, 1.45, -0.95, 0.95, 0.8, 0.82, 0.005, 1), "plain", solid(lin("#d8cba8")))
	b.add(rbox(-1.45, 1.45, -0.95, -0.55, 0.82, 0.826, 0.0, 1), "plain", solid(lin("#4a8a94")))
	for i in range(7):
		for j in range(3):
			if (i, j) == (3, 1):
				continue
			x, y = -1.2 + i * 0.4, -0.3 + j * 0.45
			h = rng.uniform(0.16, 0.3) + (0.3 if j == 2 else 0.0)
			b.add(rbox(x - 0.11, x + 0.11, y - 0.12, y + 0.12, 0.82, 0.82 + h, 0.012, 1), "plain", ao(lin("#f1ece0"), 0.8, 0.85 + h, 0.8))
			n = int(h / 0.07)
			for q in range(n):
				z = 0.86 + q * 0.07
				b.add(rbox(x - 0.09, x + 0.09, y - 0.125, y - 0.118, z, z + 0.028, 0.0, 1), "plain", solid(lin("#8fb0b8")))
	b.add(cyl(0.16, 0.16, 0.012, 0.82, 20, 0, 0.15), "plain", solid(lin("#7f9a5a")))
	b.add(cyl(0.03, 0.012, 0.42, 0.83, 10, 0, 0.15), "metal", solid(BRASS))
	b.add(ball(0.05, 0, 0.15, 1.28), "metal", solid(BRASS))
	for i in range(14):
		b.add(blob(0.035, 0, Matrix.Translation((-1.36 + i * 0.21, -0.48, 0.86)), rng, 0.2), "plain", solid(lin("#6d8a48")))
	return b.finish()


def ficus():
	"""Grande plante d'intérieur : cache-pot de laiton ou de terre, tiges, larges feuilles."""
	for k, (pot, greens) in enumerate((("#b5643c", ("#33552b", "#7f9a48")), ("#c79a45", ("#2c4b33", "#5f8a50")))):
		b = Builder("rm_plant_%d" % k, 40 + k, smooth_angle=0.8)
		rng = random.Random(40 + k)
		b.add(lathe([(0.17, 0.0), (0.24, 0.08), (0.27, 0.3), (0.25, 0.42), (0.29, 0.46), (0.28, 0.5), (0.22, 0.49), (0.2, 0.42)], 14, Matrix()), "metal" if k else "plain", ao(lin(pot), 0, 0.5, 0.7))
		b.add(cyl(0.22, 0.22, 0.03, 0.42, 14), "plain", solid(lin("#3d2b1e")))
		for i in range(15):
			a = i * 2.4 + rng.uniform(-0.2, 0.2)
			lean = 0.18 + 0.75 * (i / 15.0)
			h = 1.5 - 0.75 * (i / 15.0) + rng.uniform(-0.1, 0.1)
			tip = Vector((math.cos(a) * lean * 0.72, math.sin(a) * lean * 0.72, h))
			foot = Vector((math.cos(a) * 0.06, math.sin(a) * 0.06, 0.44))
			mid = foot.lerp(tip, 0.6) + Vector((0, 0, 0.14))
			b.add(tube(foot, mid, 0.012, 4), "plain", solid(lin("#5c6a34")))
			b.add(tube(mid, tip, 0.01, 4), "plain", solid(lin("#5c6a34")))
			# Feuille : losange bombé, nervure en creux.
			d = Vector((math.cos(a), math.sin(a), -0.35)).normalized()
			s = Vector((-math.sin(a), math.cos(a), 0))
			up = d.cross(s) * -1
			L, w = rng.uniform(0.3, 0.42), rng.uniform(0.1, 0.14)
			bm = bmesh.new()
			rows = []
			for t, ww, lift in ((0.0, 0.1, 0.0), (0.3, 1.0, 0.03), (0.65, 0.8, 0.02), (1.0, 0.03, -0.06)):
				c = tip + d * L * t + up * lift
				rows.append([bm.verts.new(c - s * w * ww + up * 0.03 * ww), bm.verts.new(c), bm.verts.new(c + s * w * ww + up * 0.03 * ww)])
			for r0, r1 in zip(rows, rows[1:]):
				for q in range(2):
					bm.faces.new((r0[q], r0[q + 1], r1[q + 1], r1[q]))
			dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
			bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
			g = mix(lin(greens[0]), lin(greens[1]), rng.uniform(0.2, 1.0))
			b.add(bm, "plain", lambda co, n, g=g: scale_col(g, 1.0 if n.z > 0 else 0.6))
		b.finish()


def bookcase():
	"""Bibliothèque étroite adossée (0,28 m de profondeur) : quatre rayons de livres et de dossiers."""
	b = Builder("w_bookcase_0", 42, smooth_angle=0.75)
	rng = random.Random(42)
	b.add(rbox(-0.6, 0.6, -0.04, 0.0, 0.0, 2.1, 0.01, 1), "wood", ao(WALNUT_D, 0, 2.1, 0.8))
	for x in (-0.58, 0.58):
		b.add(rbox(x - 0.025, x + 0.025, -0.28, 0.0, 0.0, 2.1, 0.01, 1), "wood", ao(WALNUT, 0, 2.1, 0.75))
	b.add(rbox(-0.65, 0.65, -0.32, 0.0, 2.08, 2.18, 0.025, 2), "wood", solid(WALNUT))
	b.add(rbox(-0.62, 0.62, -0.3, 0.0, 0.0, 0.12, 0.02, 1), "wood", solid(WALNUT_D))
	for z in (0.12, 0.56, 1.0, 1.42, 1.78):
		b.add(rbox(-0.57, 0.57, -0.27, 0.0, z - 0.03, z, 0.005, 1), "wood", solid(OAK))
		goods(b, rng, -0.55, 0.55, -0.13, 0.24, z, 0.28 if z > 1.7 else 0.34, "books")
	return b.finish()


# ————————————————————— Au mur —————————————————————

def frame(b, w, h, z, wood):
	b.add(rbox(-w / 2, w / 2, -0.05, 0.0, z - h / 2, z + h / 2, 0.02, 2), "metal" if wood is BRASS else "wood", solid(wood))
	b.add(rbox(-w / 2 + 0.06, w / 2 - 0.06, -0.058, -0.045, z - h / 2 + 0.06, z + h / 2 - 0.06, 0.005, 1), "plain", solid(CREAM))


def flat(b, pts, y, z, col):
	b.add(plate([(x, z + dz) for x, dz in pts], y - 0.004, y), "plain", solid(lin(col)))


def pictures():
	"""Tableaux peints à la main : la baie, un pointu, la lavande, un notable, une affiche de courses."""
	z = 2.25
	b = Builder("w_picture_0", 50, smooth_angle=0.75)
	frame(b, 1.5, 0.95, z, BRASS)
	flat(b, [(-0.66, -0.38), (0.66, -0.38), (0.66, 0.38), (-0.66, 0.38)], -0.06, z, "#e8b27a")
	flat(b, [(-0.66, -0.38), (0.66, -0.38), (0.66, 0.02), (-0.66, 0.02)], -0.064, z, "#3f7f88")
	flat(b, [(-0.66, 0.02), (-0.66, 0.2), (-0.4, 0.26), (-0.1, 0.1), (0.1, 0.02)], -0.066, z, "#8a5a6a")
	b.add(disc(0.34, -0.067, z + 0.12, 0.09, 0.006, 18, "y"), "plain", solid(lin("#f6dc9a")))
	for i in range(4):
		flat(b, [(0.2 + i * 0.03, -0.06 - i * 0.07), (0.5 - i * 0.03, -0.06 - i * 0.07), (0.5 - i * 0.03, -0.045 - i * 0.07), (0.2 + i * 0.03, -0.045 - i * 0.07)], -0.068, z, "#f2c98a")
	flat(b, [(-0.3, -0.2), (0.0, -0.2), (0.06, -0.12), (-0.34, -0.12)], -0.07, z, "#5b2f2a")
	flat(b, [(-0.14, -0.1), (0.04, -0.1), (-0.13, 0.2)], -0.07, z, "#f2e6cc")
	b.finish()
	b = Builder("w_picture_1", 51, smooth_angle=0.75)
	frame(b, 1.0, 0.8, z, WALNUT)
	flat(b, [(-0.42, -0.32), (0.42, -0.32), (0.42, 0.32), (-0.42, 0.32)], -0.06, z, "#d9cfa8")
	flat(b, [(-0.42, -0.02), (-0.2, 0.14), (0.05, 0.02), (0.25, 0.12), (0.42, 0.0), (0.42, -0.32), (-0.42, -0.32)][::1], -0.063, z, "#8f9a68")
	for i in range(5):
		x0, x1 = -0.4 + i * 0.17, -0.18 + i * 0.09
		flat(b, [(x0, -0.32), (x0 + 0.1, -0.32), (x1 + 0.04, -0.04), (x1, -0.04)], -0.066, z, "#7a5f96")
	b.finish()
	b = Builder("w_picture_2", 52, smooth_angle=0.75)
	frame(b, 0.85, 1.1, z, BRASS)
	flat(b, [(-0.35, -0.47), (0.35, -0.47), (0.35, 0.47), (-0.35, 0.47)], -0.06, z, "#4a3a30")
	flat(b, [(-0.3, -0.47), (0.3, -0.47), (0.24, -0.14), (0.0, -0.06), (-0.24, -0.14)], -0.064, z, "#2b3448")
	flat(b, [(-0.07, -0.3), (0.07, -0.3), (0.09, -0.06), (-0.09, -0.06)], -0.066, z, "#eadcbc")
	b.add(disc(0, -0.066, z + 0.12, 0.17, 0.01, 20, "y"), "plain", solid(lin("#d9a380")))
	b.add(disc(0, -0.072, z + 0.02, 0.1, 0.008, 14, "y"), "plain", solid(lin("#cfc8bb")))
	for x in (-0.06, 0.06):
		b.add(disc(x, -0.075, z + 0.14, 0.02, 0.006, 8, "y"), "plain", solid(DARK))
	flat(b, [(-0.18, 0.2), (0.18, 0.2), (0.14, 0.31), (-0.14, 0.31)], -0.07, z, "#cfc8bb")
	b.finish()
	b = Builder("w_picture_3", 53, smooth_angle=0.75)
	b.add(rbox(-0.42, 0.42, -0.02, 0.0, z - 0.6, z + 0.6, 0.008, 1), "plain", solid(CREAM))
	flat(b, [(-0.38, -0.56), (0.38, -0.56), (0.38, 0.56), (-0.38, 0.56)], -0.024, z, "#b8472f")
	b.add(disc(0, -0.027, z + 0.12, 0.26, 0.004, 22, "y"), "plain", solid(lin("#e5b04f")))
	flat(b, [(-0.3, -0.16), (0.3, -0.16), (0.2, 0.0), (0.02, 0.06), (-0.12, 0.05), (-0.3, -0.04)], -0.031, z, "#efe2c6")
	for x in (-0.17, 0.17):
		b.add(disc(x, -0.034, z - 0.16, 0.07, 0.005, 14, "y"), "plain", solid(DARK))
	for i, w in enumerate((0.3, 0.2)):
		flat(b, [(-w, -0.36 - i * 0.1), (w, -0.36 - i * 0.1), (w, -0.3 - i * 0.1), (-w, -0.3 - i * 0.1)], -0.028, z, "#efe2c6")
	b.finish()


def wall_things():
	z = 2.3
	# Horloge de laiton.
	b = Builder("w_clock_0", 54, smooth_angle=0.75)
	b.add(disc(0, -0.05, z, 0.42, 0.1, 32, "y"), "metal", solid(BRASS))
	b.add(disc(0, -0.105, z, 0.35, 0.02, 32, "y"), "plain", solid(CREAM))
	for k in range(12):
		a = k * math.tau / 12
		m = Matrix.Translation((math.sin(a) * 0.29, -0.118, z + math.cos(a) * 0.29)) @ Matrix.Rotation(a, 4, "Y")
		b.add(moved(rbox(-0.012, 0.012, -0.004, 0.004, -0.035, 0.035, 0.0, 1), m), "plain", solid(DARK))
	for a, l, w in ((-1.05, 0.19, 0.018), (0.35, 0.27, 0.012)):
		m = Matrix.Translation((0, -0.125, z)) @ Matrix.Rotation(a, 4, "Y")
		b.add(moved(rbox(-w, w, -0.004, 0.004, -0.04, l, 0.0, 1), m), "plain", solid(DARK))
	b.add(ball(0.03, 0, -0.125, z, 1), "metal", solid(BRASS))
	b.finish()
	# Applique à abat-jour, toujours allumée.
	b = Builder("w_sconce_0", 55, smooth_angle=0.75)
	z = 2.15
	b.add(disc(0, -0.02, z - 0.1, 0.08, 0.04, 16, "y"), "metal", solid(BRASS))
	b.add(tube((0, -0.02, z - 0.1), (0, -0.17, z - 0.14), 0.014, 6), "metal", solid(BRASS))
	b.add(tube((0, -0.17, z - 0.15), (0, -0.17, z + 0.02), 0.016, 6), "metal", solid(BRASS))
	b.add(cyl(0.16, 0.1, 0.24, z, 16, 0, -0.17), "lamp", solid(WARM))
	b.add(moved(ring(0.16, 0.009, 0, 18, 5), Matrix.Translation((0, -0.17, z))), "metal", solid(BRASS))
	b.finish()
	# Tableau noir du jour.
	b = Builder("w_slate_0", 56, smooth_angle=0.75)
	z = 2.1
	b.add(rbox(-0.5, 0.5, -0.05, 0.0, z - 0.62, z + 0.62, 0.02, 1), "wood", solid(OAK))
	b.add(rbox(-0.43, 0.43, -0.056, -0.045, z - 0.55, z + 0.55, 0.004, 1), "plain", solid(lin("#2b3230")))
	rng = random.Random(56)
	flat(b, [(-0.25, 0.4), (0.25, 0.4), (0.25, 0.44), (-0.25, 0.44)], -0.058, z, "#e8dcc0")
	for i in range(6):
		dz = 0.25 - i * 0.13
		l = rng.uniform(0.25, 0.45)
		flat(b, [(-0.36, dz), (-0.36 + l, dz), (-0.36 + l, dz + 0.03), (-0.36, dz + 0.03)], -0.058, z, "#cfc9b4")
		flat(b, [(0.24, dz), (0.35, dz), (0.35, dz + 0.03), (0.24, dz + 0.03)], -0.058, z, "#d9a85a")
	b.finish()
	# Panneau de liège : avis, photos, punaises.
	b = Builder("w_board_0", 57, smooth_angle=0.75)
	z = 2.05
	b.add(rbox(-0.85, 0.85, -0.05, 0.0, z - 0.55, z + 0.55, 0.02, 1), "wood", solid(WALNUT))
	b.add(rbox(-0.78, 0.78, -0.056, -0.045, z - 0.48, z + 0.48, 0.004, 1), "plain", solid(lin("#b78a55")))
	rng = random.Random(57)
	for i in range(9):
		x, dz = -0.6 + (i % 5) * 0.3 + rng.uniform(-0.04, 0.04), (0.22 if i < 5 else -0.22) + rng.uniform(-0.05, 0.05)
		w, h = rng.uniform(0.09, 0.12), rng.uniform(0.12, 0.17)
		m = Matrix.Translation((x, -0.06, z + dz)) @ Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "Y")
		b.add(moved(rbox(-w, w, -0.003, 0.003, -h, h, 0.0, 1), m), "plain", solid(lin(rng.choice(["#efe6d0", "#e8d9a8", "#d9e0d8", "#e6c8b0"]))))
		b.add(moved(rbox(-w * 0.6, w * 0.6, -0.006, 0.0, -h * 0.5, h * 0.3, 0.0, 1), m), "plain", solid(lin(rng.choice(["#6a5a4c", "#3f5a68", "#a8432f"]))))
		b.add(bead((x, -0.07, z + dz + h * 0.85), 0.018), "plain", solid(lin(rng.choice(["#b8352a", "#d0963a", "#3f6a78"]))))
	b.finish()
	# Miroir ovale doré.
	b = Builder("w_mirror_0", 58, smooth_angle=0.9)
	z = 2.0
	oval = Matrix.Translation((0, 0, z)) @ Matrix.Diagonal((0.72, 1, 1.15, 1))
	b.add(moved(disc(0, -0.03, 0, 0.62, 0.06, 32, "y"), oval), "metal", solid(BRASS))
	b.add(moved(disc(0, -0.065, 0, 0.53, 0.02, 32, "y"), oval), "plain", lambda co, n: mix(lin("#8fb0b4"), lin("#e6eee6"), max(0.0, min(1.0, 0.5 + (co.z - z) * 0.5 + co.x * 0.5))))
	b.add(ball(0.09, 0, -0.05, z + 0.74), "metal", solid(BRASS))
	b.finish()
	# Radiateur en fonte.
	b = Builder("w_radiator_0", 59, smooth_angle=0.9)
	for i in range(9):
		x = -0.48 + i * 0.12
		b.add(rbox(x - 0.05, x + 0.05, -0.2, -0.05, 0.14, 0.82, 0.05, 3), "plain", ao(lin("#e4d8be"), 0, 0.85, 0.65))
	for z in (0.26, 0.7):
		b.add(tube((-0.56, -0.12, z), (0.56, -0.12, z), 0.03, 7), "plain", solid(lin("#d8caae")))
	b.add(ball(0.045, 0.58, -0.12, 0.26), "metal", solid(BRASS))
	b.finish()
	# Patères : casquette, écharpe, imperméable.
	b = Builder("w_hooks_0", 60, smooth_angle=0.85)
	b.add(rbox(-0.6, 0.6, -0.04, 0.0, 1.78, 1.9, 0.015, 1), "wood", solid(WALNUT))
	for x in (-0.45, -0.15, 0.15, 0.45):
		b.add(tube((x, -0.03, 1.84), (x, -0.12, 1.86), 0.014, 6), "metal", solid(BRASS))
		b.add(ball(0.025, x, -0.13, 1.87, 1), "metal", solid(BRASS))
	b.add(rbox(-0.62, -0.28, -0.16, -0.03, 0.85, 1.82, 0.06, 3, taper=(0.1, 0.02, 0.0)), "plain", ao(lin("#8a7648"), 0.7, 1.8, 0.75))
	b.add(rbox(0.09, 0.2, -0.12, -0.05, 1.05, 1.84, 0.035, 2), "plain", ao(lin("#a8432f"), 0.9, 1.8, 0.8))
	b.add(moved(blob(1, 1, Matrix.Diagonal((0.15, 0.1, 0.09, 1)), random.Random(1), 0.0), Matrix.Translation((0.45, -0.12, 1.88))), "plain", solid(lin("#3a4656")))
	b.finish()
	# Filet de pêche tendu, flotteurs, rame.
	b = Builder("w_net_0", 61, smooth_angle=0.85)
	rope = lin("#c9b184")
	for i in range(9):
		x0 = -0.95 + i * 0.24
		sag = lambda x: 2.75 - 0.35 * (1 - (x / 0.95) ** 2) * 1.0
		for s in (-1, 1):
			x1 = max(-0.95, min(0.95, x0 + s * 0.6))
			b.add(tube((x0 if x0 < 0.95 else 0.95, -0.03, 2.75), (x1, -0.05, 1.75 + 0.25 * (x1 / 0.95) ** 2), 0.007, 4), "plain", solid(rope))
	b.add(tube((-1.0, -0.03, 2.76), (1.0, -0.03, 2.76), 0.018, 6), "plain", solid(rope))
	for i, c in enumerate(("#c46a35", "#eadcbc", "#3f6a78", "#c46a35", "#eadcbc")):
		b.add(ball(0.09, -0.8 + i * 0.4, -0.1, 2.72), "plain", solid(lin(c)))
	b.add(tube((-0.8, -0.09, 1.6), (0.7, -0.09, 2.5), 0.025, 7), "wood", solid(OAK))
	m = Matrix.Translation((0.86, -0.09, 2.6)) @ Matrix.Rotation(-0.54, 4, "Y")
	b.add(moved(rbox(-0.24, 0.24, -0.015, 0.015, -0.08, 0.08, 0.012, 2), m), "plain", solid(lin("#a8432f")))
	b.finish()
	# Bouée de sauvetage.
	b = Builder("w_ring_0", 62, smooth_angle=0.9)
	z = 2.3
	bm = ring(0.32, 0.085, 0, 32, 8)
	b.add(moved(bm, Matrix.Translation((0, -0.09, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain",
		lambda co, n: lin("#b8432f") if (math.atan2(co.z - z, co.x) % (math.pi / 2)) < 0.55 else lin("#efe4cc"))
	b.finish()
	# Cible de tir et cartons percés.
	b = Builder("w_target_0", 63, smooth_angle=0.9)
	z = 2.25
	for r, c in ((0.42, "#efe2c6"), (0.33, "#2c2827"), (0.24, "#efe2c6"), (0.15, "#b8352a"), (0.06, "#efe2c6")):
		b.add(disc(0, -0.03 - (0.42 - r) * 0.04, z, r, 0.05, 28, "y"), "plain", solid(lin(c)))
	for x, dz in ((0.05, 0.03), (-0.12, 0.09), (0.2, -0.12)):
		b.add(disc(x, -0.075, z + dz, 0.018, 0.02, 8, "y"), "plain", solid(DARK))
	b.finish()
	# Bois de cerf sur écusson.
	b = Builder("w_antlers_0", 64, smooth_angle=0.9)
	z = 2.25
	b.add(plate([(-0.17, z + 0.22), (0.17, z + 0.22), (0.17, z - 0.05), (0, z - 0.27), (-0.17, z - 0.05)][::-1], -0.05, 0.0), "wood", solid(WALNUT))
	bone = lin("#d8c39a")
	b.add(ball(0.08, 0, -0.08, z + 0.04), "plain", solid(bone))
	for s in (-1, 1):
		p = [(s * 0.04, -0.1, z + 0.08), (s * 0.25, -0.16, z + 0.2), (s * 0.42, -0.2, z + 0.42), (s * 0.4, -0.2, z + 0.66)]
		for (a, c, r) in zip(p, p[1:], (0.032, 0.027, 0.02)):
			b.add(tube(a, c, r, 6), "plain", solid(bone))
		for q, e in ((p[1], (s * 0.2, -0.24, z + 0.42)), (p[2], (s * 0.58, -0.24, z + 0.56))):
			b.add(tube(q, e, 0.017, 5), "plain", solid(bone))
	b.finish()
	# Tablettes garnies, à poser haut.
	for k, kind in enumerate(("mixed", "bottles", "books", "boxes")):
		b = Builder("w_shelf_%d" % k, 65 + k, smooth_angle=0.75)
		rng = random.Random(65 + k)
		for z in (1.75, 2.25):
			b.add(rbox(-0.75, 0.75, -0.27, 0.0, z - 0.04, z, 0.01, 1), "wood", solid(OAK))
			for x in (-0.6, 0.6):
				b.add(moved(plate([(0.0, 0.0), (0.22, 0.0), (0.0, -0.17)], -0.015, 0.015), Matrix.Translation((x, 0, z - 0.04)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")), "wood", solid(WALNUT))
			goods(b, rng, -0.72, 0.72, -0.13, 0.22, z, 0.34, kind)
		b.finish()
	# Demi-colonne de pierre et de laiton (banque).
	b = Builder("w_pilaster_0", 70, smooth_angle=0.75)
	b.add(rbox(-0.24, 0.24, -0.16, 0.0, 0.0, 0.35, 0.02, 2), "stone", ao(scale_col(MARBLE, 0.8), 0, 0.4, 0.8))
	b.add(rbox(-0.18, 0.18, -0.12, 0.0, 0.35, 3.55, 0.02, 2), "stone", ao(MARBLE, 0.2, 3.5, 0.85))
	for x in (-0.09, 0.0, 0.09):
		b.add(rbox(x - 0.018, x + 0.018, -0.13, -0.11, 0.55, 3.3, 0.01, 1), "stone", solid(scale_col(MARBLE, 0.8)))
	b.add(rbox(-0.2, 0.2, -0.14, 0.0, 3.4, 3.48, 0.01, 1), "metal", solid(BRASS))
	b.add(rbox(-0.25, 0.25, -0.18, 0.0, 3.55, 3.8, 0.03, 2), "stone", solid(MARBLE))
	b.finish()
	# Emblème de la banque : la mirabelle d'or dans sa couronne.
	b = Builder("w_crest_0", 71, smooth_angle=0.9)
	z = 2.95
	b.add(disc(0, -0.04, z, 0.5, 0.08, 36, "y"), "paint", solid(W))
	b.add(moved(ring(0.5, 0.05, 0, 36, 7), Matrix.Translation((0, -0.06, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(BRASS))
	b.add(moved(blob(0.25, 2, Matrix.Diagonal((1, 0.45, 1.05, 1)), random.Random(2), 0.0), Matrix.Translation((0, -0.1, z - 0.04))), "metal", lambda co, n: mix(BRASS_D, lin("#e6bd62"), max(0, min(1, 0.5 + n.z * 0.6))))
	b.add(tube((0, -0.12, z + 0.2), (0.05, -0.12, z + 0.34), 0.018, 6), "metal", solid(BRASS))
	b.add(moved(blob(1, 1, Matrix.Diagonal((0.12, 0.03, 0.06, 1)), random.Random(3), 0.0), Matrix.Translation((0.16, -0.12, z + 0.3)) @ Matrix.Rotation(-0.5, 4, "Y")), "metal", solid(BRASS))
	b.finish()
	# Écusson de la police.
	b = Builder("w_badge_0", 72, smooth_angle=0.9)
	z = 2.5
	sh = [(-0.42, z + 0.4), (0.42, z + 0.4), (0.42, z), (0.25, z - 0.35), (0, z - 0.55), (-0.25, z - 0.35), (-0.42, z)]
	b.add(plate(sh[::-1], -0.06, 0.0), "metal", solid(BRASS))
	b.add(plate([(x * 0.86, z + (q - z) * 0.86) for x, q in sh][::-1], -0.08, -0.05), "paint", solid(W))
	star = []
	for k in range(10):
		a = math.pi / 2 + k * math.pi / 5
		r = 0.22 if k % 2 == 0 else 0.09
		star.append((math.cos(a) * r, z + 0.02 + math.sin(a) * r))
	for k in range(10):
		b.add(plate([(0, z + 0.02), star[k], star[(k + 1) % 10]], -0.1, -0.075), "metal", solid(BRASS))
	b.finish()


# ————————————————————— Posé sur un meuble ou au sol —————————————————————

def small():
	# Lampe de banquier : pied de laiton, abat-jour de verre vert.
	b = Builder("t_banker_0", 80, smooth_angle=0.9)
	b.add(cyl(0.1, 0.08, 0.03, 0, 14), "metal", solid(BRASS))
	b.add(tube((0, 0, 0.03), (0, 0, 0.34), 0.013, 6), "metal", solid(BRASS))
	bm = blob(1, 2, Matrix.Diagonal((0.21, 0.1, 0.09, 1)), random.Random(1), 0.0)
	b.add(moved(bm, Matrix.Translation((0, -0.02, 0.36))), "plain", lambda co, n: lin("#2f7a52") if n.z > -0.35 else lin("#ffe9b0"))
	b.add(rbox(-0.14, 0.14, -0.07, 0.03, 0.27, 0.3, 0.01, 1), "lamp", solid(WARM))
	b.finish()
	# Lampe à abat-jour de tissu.
	b = Builder("t_lamp_0", 81, smooth_angle=0.9)
	b.add(lathe([(0.09, 0), (0.1, 0.03), (0.04, 0.06), (0.09, 0.14), (0.08, 0.22), (0.02, 0.28), (0.015, 0.32)], 14, Matrix()), "plain", solid(lin("#3f6a78")))
	b.add(cyl(0.17, 0.1, 0.2, 0.3, 16), "lamp", solid(WARM))
	b.finish()
	# Caisse enregistreuse de laiton.
	b = Builder("t_till_0", 82, smooth_angle=0.8)
	b.add(rbox(-0.24, 0.24, -0.22, 0.2, 0.0, 0.14, 0.02, 2), "wood", solid(WALNUT))
	b.add(rbox(-0.2, 0.2, -0.235, -0.21, 0.03, 0.11, 0.01, 1), "metal", solid(BRASS_D))
	b.add(rbox(-0.21, 0.21, -0.12, 0.18, 0.14, 0.42, 0.06, 3), "metal", solid(BRASS))
	bm = rbox(-0.18, 0.18, -0.01, 0.01, -0.09, 0.09, 0.005, 1)
	b.add(moved(bm, Matrix.Translation((0, -0.15, 0.22)) @ Matrix.Rotation(-0.7, 4, "X")), "metal", solid(BRASS_D))
	for i in range(4):
		for j in range(3):
			b.add(disc(-0.12 + i * 0.08, -0.19 + j * 0.035, 0.2 + j * 0.045, 0.02, 0.02, 9, "z"), "plain", solid(CREAM if j else lin("#a8432f")))
	b.add(rbox(-0.17, 0.17, 0.02, 0.12, 0.4, 0.55, 0.03, 2), "metal", solid(BRASS))
	b.add(rbox(-0.13, 0.13, 0.01, 0.025, 0.43, 0.52, 0.0, 1), "plain", solid(CREAM))
	b.finish()
	# Son tiroir (étape 40) : même façade de laiton, cases à billets et à pièces ; il jaillit vers le marchand (-y).
	b = Builder("t_drawer_0", 90, smooth_angle=0.8)
	b.add(rbox(-0.195, 0.195, -0.245, -0.215, 0.025, 0.115, 0.012, 1), "metal", solid(BRASS))
	b.add(tube((-0.05, -0.262, 0.07), (0.05, -0.262, 0.07), 0.011, 6), "metal", solid(BRASS_D))
	b.add(rbox(-0.18, 0.18, -0.215, 0.13, 0.028, 0.045, 0.004, 1), "wood", solid(WALNUT))
	for x in (-0.18, -0.06, 0.06, 0.18):
		b.add(rbox(x - 0.007, x + 0.007, -0.215, 0.13, 0.03, 0.095, 0.004, 1), "wood", solid(WALNUT))
	for x, c in ((-0.12, "#7fa37a"), (0.0, "#c79a6a"), (0.12, "#8fa9b8")):
		b.add(rbox(x - 0.045, x + 0.045, -0.2, -0.03, 0.045, 0.075, 0.008, 1), "plain", solid(lin(c)))
	b.finish()
	# Balance d'épicier, bocaux, corbeille de citrons, vase.
	b = Builder("t_scale_0", 83, smooth_angle=0.85)
	b.add(rbox(-0.2, 0.2, -0.1, 0.1, 0, 0.12, 0.03, 2), "paint", solid(W))
	b.add(disc(0, -0.02, 0.24, 0.13, 0.1, 20, "y"), "metal", solid(BRASS))
	b.add(disc(0, -0.075, 0.24, 0.105, 0.01, 20, "y"), "plain", solid(CREAM))
	b.add(tube((0, -0.085, 0.24), (0.05, -0.085, 0.31), 0.006, 4), "plain", solid(DARK))
	b.add(cyl(0.12, 0.19, 0.05, 0.4, 18), "metal", solid(BRASS))
	b.add(tube((0, 0, 0.34), (0, 0, 0.41), 0.02, 6), "metal", solid(BRASS_D))
	b.finish()
	b = Builder("t_jars_0", 84, smooth_angle=0.85)
	for x, c, h in ((-0.17, "#c2505a", 0.24), (0.0, "#d9b04a", 0.3), (0.17, "#7d9a5a", 0.22)):
		b.add(cyl(0.075, 0.075, h, 0, 12, x, 0), "plain", ao(lin(c), 0, h, 0.8))
		b.add(cyl(0.05, 0.065, 0.04, h, 12, x, 0), "plain", solid(CREAM))
		b.add(ball(0.025, x, 0, h + 0.055, 1), "metal", solid(BRASS))
	b.finish()
	b = Builder("t_basket_0", 85, smooth_angle=0.85)
	b.add(cyl(0.16, 0.22, 0.13, 0, 16), "plain", ao(lin("#b98a52"), 0, 0.13, 0.7))
	b.add(moved(ring(0.22, 0.022, 0.13, 20, 6), Matrix()), "plain", solid(lin("#a87443")))
	rng = random.Random(85)
	for i in range(11):
		a, r = i * 2.4, 0.045 * math.sqrt(i)
		b.add(blob(0.062, 1, Matrix.Translation((math.cos(a) * r, math.sin(a) * r, 0.17 - r * 0.25)), rng, 0.0), "plain", solid(lin("#e2b93c" if i % 4 else "#cf7a35")))
	b.finish()
	b = Builder("t_vase_0", 86, smooth_angle=0.85)
	b.add(lathe([(0.06, 0), (0.1, 0.06), (0.1, 0.14), (0.05, 0.22), (0.065, 0.26)], 14, Matrix()), "plain", solid(lin("#eadcbc")))
	rng = random.Random(86)
	for i in range(13):
		a, r = i * 2.4, 0.045 * math.sqrt(i)
		tip = Vector((math.cos(a) * r * 1.2, math.sin(a) * r * 1.2, 0.5 - r * 0.7))
		b.add(tube((0, 0, 0.22), tip, 0.006, 4), "plain", solid(lin("#5c6a34")))
		b.add(blob(0.048, 0, Matrix.Translation(tip), rng, 0.2), "plain", solid(lin(["#d9688f", "#efe2c6", "#c23a55", "#d9a34a"][i % 4])))
	b.finish()
	# Papiers, tampon, téléphone ; machine à écrire.
	b = Builder("t_papers_0", 87, smooth_angle=0.8)
	rng = random.Random(87)
	for i in range(5):
		m = Matrix.Translation((-0.12, 0, i * 0.012)) @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "Z")
		b.add(moved(rbox(-0.1, 0.1, -0.14, 0.14, 0, 0.011, 0.0, 1), m), "plain", solid(CREAM if i < 4 else lin("#e8d9a8")))
	b.add(cyl(0.03, 0.02, 0.05, 0, 10, 0.08, -0.08), "wood", solid(WALNUT))
	b.add(ball(0.025, 0.08, -0.08, 0.075), "wood", solid(WALNUT))
	b.add(rbox(0.05, 0.25, 0.02, 0.18, 0, 0.07, 0.03, 2), "plain", solid(DARK))
	b.add(tube((0.05, 0.1, 0.11), (0.25, 0.1, 0.11), 0.025, 7), "plain", solid(DARK))
	for x in (0.05, 0.25):
		b.add(ball(0.036, x, 0.1, 0.1), "plain", solid(DARK))
	b.finish()
	b = Builder("t_typewriter_0", 88, smooth_angle=0.8)
	b.add(rbox(-0.19, 0.19, -0.17, 0.17, 0, 0.1, 0.03, 2), "plain", solid(lin("#3f5a58")))
	b.add(rbox(-0.17, 0.17, 0.02, 0.17, 0.08, 0.19, 0.03, 2), "plain", solid(lin("#3f5a58")))
	b.add(tube((-0.23, 0.1, 0.22), (0.23, 0.1, 0.22), 0.028, 9), "plain", solid(DARK))
	b.add(moved(rbox(-0.11, 0.11, -0.003, 0.003, 0, 0.2, 0.0, 1), Matrix.Translation((0, 0.12, 0.22)) @ Matrix.Rotation(-0.25, 4, "X")), "plain", solid(CREAM))
	for j in range(3):
		for i in range(8):
			b.add(disc(-0.14 + i * 0.04, -0.13 + j * 0.045, 0.108 + j * 0.012, 0.014, 0.014, 6, "z"), "plain", solid(CREAM))
	b.finish()
	# Machine à café de comptoir.
	b = Builder("t_coffee_0", 89, smooth_angle=0.85)
	b.add(rbox(-0.38, 0.38, -0.2, 0.2, 0.0, 0.1, 0.03, 2), "metal", solid(STEEL))
	b.add(rbox(-0.38, 0.38, -0.02, 0.2, 0.08, 0.48, 0.05, 3), "paint", solid(W))
	b.add(rbox(-0.4, 0.4, -0.2, 0.22, 0.36, 0.54, 0.06, 3), "metal", solid(BRASS))
	for x in (-0.18, 0.18):
		b.add(cyl(0.05, 0.05, 0.05, 0.31, 12, x, -0.13), "metal", solid(STEEL_D))
		b.add(tube((x, -0.13, 0.33), (x, -0.3, 0.31), 0.018, 6), "plain", solid(DARK))
		b.add(cyl(0.028, 0.036, 0.055, 0.1, 10, x, -0.13), "plain", solid(CREAM))
	for i in range(5):
		b.add(cyl(0.03, 0.038, 0.055, 0.54, 10, -0.28 + i * 0.14, 0.02), "plain", solid(CREAM))
	b.finish()
	# Liasses et sac de pièces (caisse du guichetier).
	b = Builder("t_cash_0", 90, smooth_angle=0.8)
	for i, (x, y, r) in enumerate(((-0.1, 0, 0.1), (0.08, 0.03, -0.2), (-0.02, 0.0, 0.05))):
		z = 0.0 if i < 2 else 0.05
		m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(r, 4, "Z")
		b.add(moved(rbox(-0.08, 0.08, -0.04, 0.04, 0, 0.048, 0.006, 1), m), "plain", solid(lin("#8fa57c")))
		b.add(moved(rbox(-0.018, 0.018, -0.042, 0.042, 0, 0.05, 0.0, 1), m), "plain", solid(CREAM))
	for i in range(4):
		b.add(cyl(0.022, 0.022, 0.03 + i * 0.012, 0, 10, 0.2 + (i % 2) * 0.05, -0.05 + (i // 2) * 0.05), "metal", solid(BRASS))
	b.finish()
	# Globe terrestre sur pied.
	b = Builder("t_globe_0", 91, smooth_angle=0.9)
	b.add(cyl(0.1, 0.05, 0.05, 0, 14), "wood", solid(WALNUT))
	b.add(tube((0, 0, 0.05), (0, 0, 0.14), 0.016, 6), "metal", solid(BRASS))
	b.add(blob(0.15, 2, Matrix.Translation((0, 0, 0.3)), random.Random(4), 0.0), "plain",
		lambda co, n: lin("#c9a45f") if math.sin(co.x * 23) + math.sin(co.y * 19 + 1) + math.sin(co.z * 21 + 2) > 0.35 else lin("#4a7f88"))
	b.add(moved(ring(0.17, 0.01, 0, 26, 5), Matrix.Translation((0, 0, 0.3)) @ Matrix.Rotation(1.15, 4, "Y")), "metal", solid(BRASS))
	b.finish()
	# Lampadaire.
	b = Builder("rm_floorlamp_0", 92, smooth_angle=0.9)
	b.add(cyl(0.17, 0.12, 0.05, 0, 18), "metal", solid(BRASS_D))
	b.add(tube((0, 0, 0.05), (0, 0, 1.5), 0.018, 7), "metal", solid(BRASS))
	b.add(cyl(0.26, 0.15, 0.32, 1.46, 20), "lamp", solid(WARM))
	b.finish()


def rugs():
	"""Tapis de 2 × 1,4 m : bordures, médaillons et losanges ; chemin de couloir au mètre."""
	b = Builder("rm_rug_0", 93, smooth_angle=0.8)
	b.add(rbox(-1.0, 1.0, -0.7, 0.7, 0, 0.02, 0.008, 1), "paint", solid(W))

	def lay(pts, k, col, mat="plain"):
		bm = bmesh.new()
		bm.faces.new([bm.verts.new((x, y, 0.02 + k * 0.0025)) for x, y in pts])
		b.add(bm, mat, solid(col))
	rect = lambda w, h: [(-w, -h), (w, -h), (w, h), (-w, h)]
	cream, gold_, navy = lin("#e6d3a8"), lin("#c08a3e"), lin("#2f3f52")
	lay(rect(0.93, 0.63), 1, cream)
	lay(rect(0.9, 0.6), 2, navy)
	for i in range(13):
		x = -0.84 + i * 0.14
		for y in (-0.535, 0.535):
			lay([(x - 0.045, y), (x, y - 0.045), (x + 0.045, y), (x, y + 0.045)], 3, gold_ if i % 2 else cream)
	for i in range(7):
		y = -0.42 + i * 0.14
		for x in (-0.84, 0.84):
			lay([(x - 0.045, y), (x, y - 0.045), (x + 0.045, y), (x, y + 0.045)], 3, cream if i % 2 else gold_)
	lay(rect(0.77, 0.47), 3, cream)
	lay(rect(0.74, 0.44), 4, W, "paint")
	for s, k, c, m in ((0.4, 5, navy, "plain"), (0.33, 6, cream, "plain"), (0.27, 7, W, "paint"), (0.13, 8, gold_, "plain")):
		lay([(-s * 1.55, 0), (-s * 0.6, -s * 0.62), (0, -s), (s * 0.6, -s * 0.62), (s * 1.55, 0), (s * 0.6, s * 0.62), (0, s), (-s * 0.6, s * 0.62)], k, c, m)
	for sx in (-1, 1):
		for sy in (-1, 1):
			lay([(sx * 0.74, sy * 0.44), (sx * 0.74, sy * 0.2), (sx * 0.44, sy * 0.44)][::sx * sy], 5, navy)
			lay([(sx * 0.74, sy * 0.44), (sx * 0.74, sy * 0.28), (sx * 0.54, sy * 0.44)][::sx * sy], 6, gold_)
	for x in range(26):
		for s in (-1, 1):
			y = -0.68 + x * 1.36 / 25
			b.add(rbox(min(s, s * 1.05), max(s, s * 1.05), y - 0.012, y + 0.012, 0.0, 0.012, 0.0, 1), "plain", solid(cream))
	b.finish()
	b = Builder("rm_runner_0", 94, smooth_angle=0.8)
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0, 0.018, 0.0, 1), "paint", solid(W))
	for y in (-0.42, 0.42):
		b.add(rbox(-0.5, 0.5, y - 0.02, y + 0.02, 0.0, 0.021, 0.0, 1), "plain", solid(gold_))
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	counter()
	bank_counter(0)
	bank_counter(1)
	for k, kind in enumerate(("mixed", "mixed", "boxes")):
		gondola(k, kind)
	for k, kind in enumerate(("bottles", "mixed", "fabric")):
		wall_rack(k, kind)
	gun_rack()
	fridge()
	fish_stall()
	ice_tubs()
	showcase_table()
	showcase(0)
	showcase(1)
	desk()
	boxes_wall()
	bench()
	town_model()
	ficus()
	bookcase()
	pictures()
	wall_things()
	small()
	rugs()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
