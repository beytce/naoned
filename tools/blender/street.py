# Mobilier urbain, bateaux et intérieurs de boutique de Port-Mirabelle, modelés dans Blender par script.
# Lancer : tools/blender/build.sh  (ou : python street.py <sortie.glb> avec le module bpy)
#
# Même esprit que le reste : formes pleines et arrondies de jouet moulé, couleurs franches.
# Origine au sol, z vers le haut ; dans le jeu, Godot (x, y, z) = Blender (x, -z, y), donc le
# « devant » d'un modèle (Blender -y) regarde vers +z dans Godot.
# Matériaux : couleurs de sommet réelles, sauf paint / paint2 (blancs, teintés par le jeu :
# coque de barque, toile de parasol, comptoir à la couleur de la boutique). « lamp » brille la nuit,
# « wood » prend le motif bois du shader.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder, solid, cone, blob  # noqa: E402
from shapes import rbox, disc, tube  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "street_kit.glb"
W = lin("#ffffff")
IRON = lin("#2f3a36")       # fonte peinte vert très sombre, comme les réverbères de ville
STONE = lin("#e3d6bf")
WOOD = lin("#b07640")
WOOD_DARK = lin("#84522c")


def ao(c, z0=0.0, z1=1.0, k0=0.72):
	"""Plus sombre en bas (occlusion douce), dessous encore plus sombre."""
	def fn(co, n):
		t = max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		k = k0 + (1.0 - k0) * t
		if n.z < -0.5:
			k *= 0.75
		return scale_col(c, k)
	return fn


def ring(major, minor, z, seg=40, sides=8):
	"""Boudin circulaire (margelle de bassin, bord de vasque)."""
	bm = bmesh.new()
	rows = []
	for i in range(seg):
		a = i * math.tau / seg
		row = []
		for j in range(sides):
			b = j * math.tau / sides
			r = major + minor * math.cos(b)
			row.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z + minor * math.sin(b))))
		rows.append(row)
	for i in range(seg):
		for j in range(sides):
			bm.faces.new((rows[i][j], rows[(i + 1) % seg][j], rows[(i + 1) % seg][(j + 1) % sides], rows[i][(j + 1) % sides]))
	return bm


def cyl(r1, r2, h, z=0.0, seg=12, x=0.0, y=0.0):
	return cone(r1, r2, h, seg, Matrix.Translation((x, y, z)))


# ————————————————————— Rue —————————————————————

def lamp():
	"""Réverbère de ville : socle cannelé, fût, bague, lanterne à six pans sous un chapeau."""
	b = Builder("lamp_0", 30, smooth_angle=0.75)
	b.add(cyl(0.26, 0.17, 0.5, 0, 8), "metal", ao(IRON, 0, 0.5, 0.8))
	b.add(cyl(0.2, 0.2, 0.06, 0.5, 12), "metal", solid(IRON))
	b.add(tube((0, 0, 0.5), (0, 0, 3.32), 0.065, 8), "metal", solid(IRON))
	b.add(blob(0.1, 1, Matrix.Translation((0, 0, 1.4)), random.Random(1), 0.0, 0.8), "metal", solid(IRON))
	b.add(cyl(0.1, 0.1, 0.08, 3.3, 10), "metal", solid(IRON))
	b.add(cyl(0.07, 0.2, 0.16, 3.36, 6), "metal", solid(IRON))
	b.add(cyl(0.2, 0.26, 0.45, 3.52, 6), "lamp", solid(lin("#ffe9b0")))
	b.add(cyl(0.32, 0.05, 0.28, 3.95, 6), "metal", solid(IRON))
	b.add(blob(0.06, 1, Matrix.Translation((0, 0, 4.27)), random.Random(2), 0.0), "metal", solid(IRON))
	return b.finish()


def bench():
	"""Banc public : lattes de bois, pieds et accoudoirs en fonte. Dossier côté +y (Godot -z)."""
	b = Builder("bench_0", 31, smooth_angle=0.75)
	for x in (-0.78, 0.78):
		b.add(rbox(x - 0.04, x + 0.04, -0.26, 0.3, 0.38, 0.44, 0.02, 1), "metal", solid(IRON))
		b.add(tube((x, -0.2, 0.0), (x, -0.18, 0.42), 0.035, 5), "metal", solid(IRON))
		b.add(tube((x, 0.18, 0.0), (x, 0.32, 0.98), 0.035, 5), "metal", solid(IRON))
		b.add(tube((x, -0.22, 0.66), (x, 0.26, 0.66), 0.03, 5), "metal", solid(IRON))
		b.add(tube((x, -0.2, 0.42), (x, -0.22, 0.66), 0.028, 5), "metal", solid(IRON))
	for y in (-0.2, -0.03, 0.14):
		b.add(rbox(-0.92, 0.92, y - 0.075, y + 0.075, 0.44, 0.5, 0.025, 2), "wood", ao(WOOD, 0.44, 0.5, 0.85))
	for z, y in ((0.64, 0.26), (0.84, 0.3)):
		bm = rbox(-0.92, 0.92, -0.025, 0.025, -0.07, 0.07, 0.02, 2)
		bm.transform(Matrix.Translation((0, y, z)) @ Matrix.Rotation(-0.2, 4, "X"))
		b.add(bm, "wood", solid(WOOD))
	return b.finish()


def fountain():
	"""Fontaine de place (rayon 3 m, le jeu la met à l'échelle) : bassin à margelle, fût, vasques."""
	b = Builder("fountain_0", 32, smooth_angle=0.75)
	water, light_water = lin("#2fa3c9"), lin("#8fd8ee")
	b.add(cyl(3.15, 3.0, 0.4, 0, 40), "stone", ao(STONE, 0, 0.6, 0.78))
	b.add(ring(2.95, 0.16, 0.56, 48, 8), "stone", solid(STONE))
	b.add(cyl(2.85, 2.85, 0.06, 0.42, 40), "water", lambda co, n: water)
	b.add(cyl(0.62, 0.42, 0.3, 0.5, 14), "stone", solid(scale_col(STONE, 0.92)))
	b.add(cyl(0.42, 0.32, 1.1, 0.8, 14), "stone", ao(STONE, 0.5, 1.9, 0.85))
	b.add(cyl(0.32, 1.15, 0.36, 1.6, 24), "stone", ao(STONE, 1.6, 1.96, 0.75))
	b.add(ring(1.12, 0.08, 1.96, 32, 6), "stone", solid(STONE))
	b.add(cyl(1.05, 1.05, 0.03, 1.9, 24), "water", lambda co, n: water)
	b.add(cyl(0.18, 0.14, 0.55, 1.95, 10), "stone", solid(STONE))
	b.add(cyl(0.14, 0.5, 0.18, 2.48, 16), "stone", solid(STONE))
	b.add(ring(0.48, 0.05, 2.66, 20, 6), "stone", solid(STONE))
	b.add(blob(0.2, 1, Matrix.Translation((0, 0, 2.78)), random.Random(3), 0.1), "water", lambda co, n: light_water)
	b.add(blob(0.1, 1, Matrix.Translation((0, 0, 3.02)), random.Random(4), 0.05), "water", lambda co, n: W)
	# Quatre filets d'eau qui retombent de la vasque dans le bassin.
	for k in range(4):
		a = k * math.tau / 4 + math.pi / 4
		p0 = Vector((math.cos(a) * 1.15, math.sin(a) * 1.15, 1.92))
		p1 = Vector((math.cos(a) * 1.55, math.sin(a) * 1.55, 0.52))
		mid = (p0 + p1) / 2 + Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, 0.25))
		b.add(tube(p0, mid, 0.05, 6), "water", lambda co, n: light_water)
		b.add(tube(mid, p1, 0.05, 6), "water", lambda co, n: light_water)
		b.add(blob(0.16, 1, Matrix.Translation(p1) @ Matrix.Diagonal((1.2, 1.2, 0.35, 1)), random.Random(5 + k), 0.2), "water",
			lambda co, n: W)
	return b.finish()


def bollard():
	"""Bitte d'amarrage en fonte : fût évasé, tête en champignon."""
	b = Builder("bollard_0", 33, smooth_angle=0.75)
	b.add(cyl(0.24, 0.17, 0.12, 0, 12), "metal", solid(IRON))
	b.add(cyl(0.16, 0.13, 0.55, 0.1, 12), "metal", ao(IRON, 0, 0.7, 0.8))
	b.add(blob(0.2, 1, Matrix.Translation((0, 0, 0.7)) @ Matrix.Diagonal((1, 1, 0.55, 1)), random.Random(6), 0.0), "metal", solid(IRON))
	return b.finish()


def boat():
	"""Pointu (barque marseillaise), 5 m : coque effilée aux deux bouts, bord relevé, liseré blanc,
	pont en bois, petite cabine, mât. Coque « paint », toit de cabine « paint2 »."""
	b = Builder("boat_0", 34, smooth_angle=0.6)
	L = 2.5
	N, M = 22, 10

	def section(t):
		w = 0.95 * max(0.0, 1.0 - abs(t) ** 2.4) ** 0.6 + 0.015
		top = 0.55 + 0.28 * t ** 4
		bot = -0.25 + 0.42 * t ** 4
		return w, top, bot

	def loft(rows_fn, mat, col):
		bm = bmesh.new()
		rows = []
		for i in range(N + 1):
			t = -1.0 + 2.0 * i / N
			rows.append([bm.verts.new(p) for p in rows_fn(t)])
		for i in range(N):
			for j in range(len(rows[0]) - 1):
				bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		b.add(bm, mat, col)

	def hull(t):
		w, top, bot = section(t)
		out = []
		for j in range(M + 1):
			phi = -math.pi / 2 + math.pi * j / M
			out.append((t * L, w * math.sin(phi), top - (top - bot) * math.cos(phi) ** 0.8))
		return out
	loft(hull, "paint", ao(W, -0.25, 0.55, 0.65))

	def band(t):
		w, top, bot = section(t)
		w += 0.025
		return [(t * L, -w, top - 0.1), (t * L, -w - 0.01, top + 0.03), (t * L, w + 0.01, top + 0.03), (t * L, w, top - 0.1)]
	loft(band, "white", solid(W))
	# Pont en bois au ras du bord.
	bm = bmesh.new()
	left, right = [], []
	for i in range(N + 1):
		t = -0.97 + 1.94 * i / N
		w, top, bot = section(t)
		left.append(bm.verts.new((t * L, -w * 0.96, top - 0.04)))
		right.append(bm.verts.new((t * L, w * 0.96, top - 0.04)))
	for i in range(N):
		bm.faces.new((left[i], right[i], right[i + 1], left[i + 1]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	for f in bm.faces:
		if f.normal.z < 0:
			f.normal_flip()
	b.add(bm, "wood", solid(WOOD))
	b.add(rbox(-1.35, -0.15, -0.52, 0.52, 0.48, 1.32, 0.1, 2), "white", ao(W, 0.5, 1.3, 0.85))
	b.add(rbox(-1.25, -0.25, -0.53, -0.5, 0.95, 1.2, 0.04, 1), "glass", solid(lin("#5f7f96")))
	b.add(rbox(-1.25, -0.25, 0.5, 0.53, 0.95, 1.2, 0.04, 1), "glass", solid(lin("#5f7f96")))
	b.add(rbox(-1.45, -0.05, -0.62, 0.62, 1.3, 1.42, 0.05, 2), "paint2", solid(W))
	b.add(tube((1.0, 0, 0.5), (1.0, 0, 2.7), 0.045, 8), "wood", solid(WOOD_DARK))
	b.add(tube((2.45, 0, 0.75), (2.75, 0, 1.0), 0.04, 6), "wood", solid(WOOD_DARK))  # capian (étrave)
	# Bouée sur le toit de la cabine.
	bm = ring(0.16, 0.05, 1.47, 16, 6)
	bm.transform(Matrix.Translation((-0.75, 0, 0)))
	b.add(bm, "plain", solid(lin("#f26d4d")))
	return b.finish()


def parasol():
	"""Parasol de plage : toile en huit pans festonnés (un sur deux à la couleur), mât blanc."""
	b = Builder("parasol_0", 35, smooth_angle=0.9)
	b.add(tube((0, 0, 0), (0, 0, 2.62), 0.035, 6), "white", solid(lin("#f4f1e8")))
	apex = Vector((0, 0, 2.62))
	for k in range(8):
		bm = bmesh.new()
		a0, a1 = k * math.tau / 8, (k + 1) * math.tau / 8
		sub = 4
		top = bm.verts.new(apex)
		mid, rim = [], []
		for s in range(sub + 1):
			a = a0 + (a1 - a0) * s / sub
			sc = math.sin(math.pi * s / sub)   # feston : le bord se creuse au milieu du pan
			mid.append(bm.verts.new((math.cos(a) * 0.72, math.sin(a) * 0.72, 2.43)))
			rim.append(bm.verts.new((math.cos(a) * (1.35 - 0.06 * sc), math.sin(a) * (1.35 - 0.06 * sc), 2.15 + 0.07 * sc)))
		for s in range(sub):
			bm.faces.new((top, mid[s], mid[s + 1]))
			bm.faces.new((mid[s], rim[s], rim[s + 1], mid[s + 1]))
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		b.add(bm, "paint" if k % 2 == 0 else "white", lambda co, n: scale_col(W, 0.8 if n.z < 0 else 1.0))
	b.add(blob(0.08, 1, Matrix.Translation((0, 0, 2.68)), random.Random(7), 0.0), "paint", solid(W))
	return b.finish()


# ————————————————————— Intérieurs de boutique —————————————————————
# Modules de 1 m de long (x de -0,5 à 0,5) et 1 m de profondeur nominale (le jeu les étire),
# façade vers -y (vers la salle).

GOODS = ["#e04a3c", "#f2b33d", "#3f8fd6", "#5fae4a", "#f4f1e8", "#e8742f", "#8a4fbf", "#2f6fae", "#d93f6e", "#c9a46a"]


def goods_row(b, rng, x0, x1, y, depth, z, hmax, side):
	"""Une rangée d'articles serrés : boîtes, bocaux, bouteilles, conserves."""
	x = x0 + 0.02
	while x < x1 - 0.08:
		kind = rng.random()
		col = lin(rng.choice(GOODS))
		if kind < 0.4:
			w = rng.uniform(0.1, 0.17)
			h = min(hmax, rng.uniform(0.18, 0.3))
			b.add(rbox(x, x + w, y - depth / 2, y + depth / 2, z, z + h, 0.012, 1), "plain", ao(col, z, z + h, 0.8))
			b.add(rbox(x + 0.015, x + w - 0.015, y - side * (depth / 2 + 0.003) - 0.002, y - side * (depth / 2 + 0.003) + 0.002,
				z + h * 0.45, z + h * 0.8, 0.0, 1), "plain", solid(W))  # étiquette
		elif kind < 0.7:
			w = 0.09
			h = min(hmax, 0.24)
			yy = y - side * depth * 0.2
			b.add(cyl(0.035, 0.035, h * 0.7, z, 6, x + 0.045, yy), "plain", ao(col, z, z + h, 0.8))
			b.add(cyl(0.035, 0.014, h * 0.3, z + h * 0.7, 6, x + 0.045, yy), "plain", solid(col))
		else:
			w = 0.1
			h = min(hmax, 0.12)
			yy = y - side * depth * 0.2
			b.add(cyl(0.045, 0.045, h, z, 7, x + 0.05, yy), "plain", ao(col, z, z + h, 0.85))
			b.add(cyl(0.047, 0.047, 0.015, z + h, 7, x + 0.05, yy), "plain", solid(lin("#c9c9c2")))
		x += w + 0.015


def shelf():
	"""Gondole de supérette : pied, dos central, trois étagères de chaque côté, remplies."""
	b = Builder("shelf_0", 36, smooth_angle=0.75)
	rng = random.Random(36)
	b.add(rbox(-0.5, 0.5, -0.46, 0.46, 0.0, 0.12, 0.02, 1), "wood", solid(WOOD_DARK))
	b.add(rbox(-0.5, 0.5, -0.04, 0.04, 0.0, 1.7, 0.02, 1), "wood", ao(WOOD, 0, 1.7, 0.8))
	b.add(rbox(-0.52, 0.52, -0.08, 0.08, 1.66, 1.74, 0.02, 1), "wood", solid(WOOD))
	for z in (0.12, 0.6, 1.1):
		if z > 0.2:
			b.add(rbox(-0.5, 0.5, -0.46, 0.46, z - 0.03, z, 0.01, 1), "wood", solid(WOOD))
		for side in (-1, 1):
			goods_row(b, rng, -0.5, 0.5, side * 0.25, 0.32, z, 0.4, side)
	return b.finish()


def fridge():
	"""Vitrine réfrigérée ouverte : caisson blanc, fond sombre éclairé, boissons alignées, bandeau bleu."""
	b = Builder("fridge_0", 37, smooth_angle=0.75)
	rng = random.Random(37)
	white = lin("#f4f1ea")
	for x in (-0.5, 0.46):
		b.add(rbox(x, x + 0.04, -0.5, 0.5, 0.0, 2.1, 0.015, 1), "plain", ao(white, 0, 2.1, 0.85))
	b.add(rbox(-0.5, 0.5, 0.42, 0.5, 0.0, 2.1, 0.015, 1), "plain", solid(lin("#3b4652")))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.0, 0.3, 0.02, 1), "plain", ao(white, 0, 0.3, 0.8))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 1.85, 2.1, 0.03, 2), "plain", solid(white))
	b.add(rbox(-0.47, 0.47, -0.52, -0.49, 1.9, 2.05, 0.01, 1), "plain", solid(lin("#3f7fc0")))
	b.add(rbox(-0.46, 0.46, -0.3, 0.42, 1.8, 1.84, 0.0, 1), "lamp", solid(lin("#eaf6ff")))
	drinks = ["#e04a3c", "#3f8fd6", "#f2b33d", "#5fae4a", "#8fd0f0", "#e8742f"]
	for z in (0.3, 0.8, 1.3):
		if z > 0.4:
			b.add(rbox(-0.46, 0.46, -0.45, 0.42, z - 0.02, z, 0.0, 1), "plain", solid(lin("#c9ced4")))
		for row in range(1):
			y = -0.3
			x = -0.4
			col = lin(rng.choice(drinks))
			while x < 0.42:
				b.add(cyl(0.04, 0.04, 0.2, z, 6, x, y), "plain", ao(col, z, z + 0.3, 0.8))
				b.add(cyl(0.04, 0.015, 0.1, z + 0.2, 6, x, y), "plain", solid(col))
				x += 0.1
	for x in (-0.48, 0.48):
		b.add(rbox(x - 0.015, x + 0.015, -0.53, -0.49, 0.3, 1.85, 0.005, 1), "plain", solid(lin("#c9ced4")))
	return b.finish()


def counter():
	"""Comptoir : caisson à la couleur de la boutique (paint), panneaux moulurés, plateau clair."""
	b = Builder("counter_0", 38, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.45, 0.45, 0.0, 0.95, 0.03, 2), "paint", ao(W, 0, 0.95, 0.8))
	b.add(rbox(-0.5, 0.5, -0.47, 0.47, 0.0, 0.08, 0.02, 1), "wood", solid(WOOD_DARK))
	b.add(rbox(-0.38, 0.38, -0.475, -0.45, 0.2, 0.78, 0.02, 1), "paint", solid(scale_col(W, 0.88)))
	b.add(rbox(-0.52, 0.52, -0.5, 0.5, 0.95, 1.02, 0.025, 2), "stone", solid(lin("#efe6d6")))
	return b.finish()


def register():
	"""Caisse enregistreuse : socle, tiroir, clavier, petit écran."""
	b = Builder("register_0", 39, smooth_angle=0.75)
	dark, grey = lin("#3a3a42"), lin("#c9c9c2")
	b.add(rbox(-0.22, 0.22, -0.2, 0.2, 0.0, 0.1, 0.02, 1), "plain", solid(dark))
	bm = rbox(-0.18, 0.18, -0.16, 0.1, 0.1, 0.16, 0.02, 1)
	b.add(bm, "plain", solid(grey))
	for i in range(3):
		for j in range(3):
			b.add(rbox(-0.12 + i * 0.08, -0.07 + i * 0.08, -0.12 + j * 0.07, -0.08 + j * 0.07, 0.16, 0.18, 0.005, 1), "plain", solid(W))
	b.add(rbox(-0.12, 0.12, 0.1, 0.14, 0.12, 0.34, 0.015, 1), "plain", solid(dark))
	b.add(rbox(-0.1, 0.1, 0.095, 0.1, 0.16, 0.3, 0.0, 1), "lamp", solid(lin("#7fe0a0")))
	return b.finish()


def rack():
	"""Présentoir de l'armurier : panneau de bois sombre, crochets, armes en exposition."""
	b = Builder("rack_0", 40, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, 0.1, 0.5, 0.0, 2.0, 0.02, 1), "wood", ao(WOOD_DARK, 0, 2.0, 0.8))
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.0, 0.7, 0.03, 2), "wood", ao(WOOD, 0, 0.7, 0.8))
	b.add(rbox(-0.52, 0.52, -0.52, 0.52, 0.7, 0.75, 0.02, 1), "wood", solid(WOOD_DARK))
	metal, metal2, stock = lin("#4a4a55"), lin("#6a6a78"), lin("#b88462")
	# Fusil (haut) : canon, crosse en bois.
	b.add(tube((-0.42, 0.05, 1.62), (0.3, 0.05, 1.62), 0.028, 8), "plain", solid(metal))
	b.add(rbox(0.25, 0.46, 0.02, 0.09, 1.52, 1.66, 0.02, 1), "plain", solid(stock))
	# Pistolet (milieu).
	b.add(rbox(-0.3, -0.06, 0.03, 0.08, 1.2, 1.26, 0.012, 1), "plain", solid(metal2))
	b.add(rbox(-0.12, -0.05, 0.03, 0.08, 1.08, 1.22, 0.012, 1), "plain", solid(metal))
	# Batte (bas, en biais).
	b.add(tube((0.05, 0.05, 0.85), (0.42, 0.05, 1.25), 0.035, 8), "plain", solid(stock))
	for x in (-0.3, 0.1, 0.35):
		b.add(tube((x, 0.1, 1.55), (x, 0.0, 1.55), 0.01, 5), "plain", solid(lin("#c9c9c2")))
	# Boîtes de cartouches sur le meuble bas.
	for i in range(3):
		b.add(rbox(-0.4 + i * 0.28, -0.2 + i * 0.28, -0.3, -0.1, 0.75, 0.86, 0.01, 1), "plain",
			solid(lin(["#c94a3a", "#3f6fae", "#e2b04a"][i])))
	return b.finish()


# ————————————————————— Carrefours et trottoirs —————————————————————

POLE = lin("#8f9599")       # acier galvanisé
DARK = lin("#24272b")


def plate(pts, y0, y1):
	"""Plaque plate (polygone convexe dans le plan x-z de Blender) entre y0 et y1 : face avant en y0."""
	bm = bmesh.new()
	front = [bm.verts.new((x, y0, z)) for x, z in pts]
	back = [bm.verts.new((x, y1, z)) for x, z in pts]
	n = len(pts)
	bm.faces.new(front)
	bm.faces.new(list(reversed(back)))
	for i in range(n):
		j = (i + 1) % n
		bm.faces.new((front[j], front[i], back[i], back[j]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def tri(cx, cz, r, up=True):
	k = 1 if up else -1
	return [(cx + r * math.cos(a), cz + k * r * math.sin(a)) for a in (math.pi / 2, math.pi / 2 + math.tau / 3, math.pi / 2 + 2 * math.tau / 3)][::k]


def traffic_light():
	"""Feu tricolore sur son mât : boîtier sombre à trois feux (rouge en haut), visières, boîtier
	d'appel piéton. Les feux sont éteints ici : le jeu allume par-dessus celui qui brille."""
	b = Builder("traffic_light_0", 40, smooth_angle=0.75)
	b.add(cyl(0.12, 0.09, 0.1, 0, 10), "metal", solid(POLE))
	b.add(tube((0, 0, 0.05), (0, 0, 3.1), 0.055, 8), "metal", ao(POLE, 0, 3.1, 0.85))
	b.add(rbox(-0.17, 0.17, -0.11, 0.11, 2.1, 3.06, 0.05, 2), "plain", solid(DARK))
	# Plaque de contraste blanche bordée, derrière le boîtier.
	b.add(rbox(-0.27, 0.27, 0.11, 0.13, 2.02, 3.14, 0.04, 1), "plain", solid(lin("#e9e9e4")))
	for z, c in ((2.9, "#5a1d1a"), (2.6, "#5a4512"), (2.3, "#163f28")):
		b.add(disc(0, -0.115, z, 0.1, 0.03, 16, "y"), "plain", solid(lin(c)))
		bm = rbox(-0.13, 0.13, -0.24, -0.11, z + 0.1, z + 0.13, 0.01, 1)
		b.add(bm, "plain", solid(DARK))
	b.add(rbox(-0.08, 0.08, -0.12, -0.02, 1.0, 1.24, 0.02, 1), "plain", solid(lin("#e8c43a")))
	b.add(cyl(0.05, 0.03, 0.08, 3.1, 8), "metal", solid(POLE))
	return b.finish()


def sign(name, seed, face):
	"""Panneau de rue sur poteau galvanisé ; face(b) ajoute le dessin (devant : Blender -y)."""
	b = Builder(name, seed, smooth_angle=0.75)
	b.add(tube((0, 0, 0), (0, 0, 2.45), 0.03, 8), "metal", ao(POLE, 0, 2.4, 0.85))
	face(b)
	return b.finish()


def priority_face(b):
	# Intersection avec priorité à droite : triangle bordé de rouge, croix noire.
	b.add(plate(tri(0, 2.12, 0.42), -0.04, -0.01), "plain", solid(lin("#c8342c")))
	b.add(plate(tri(0, 2.08, 0.27), -0.05, -0.04), "plain", solid(lin("#f4f2ec")))
	for a in (0.6, -0.6):
		bm = rbox(-0.025, 0.025, -0.055, -0.05, -0.13, 0.13, 0.005, 1)
		bm.transform(Matrix.Translation((0, 0, 2.06)) @ Matrix.Rotation(a, 4, "Y"))
		b.add(bm, "plain", solid(DARK))
	b.add(plate(tri(0, 2.12, 0.42), -0.01, 0.0), "metal", solid(POLE))


def crossing_face(b):
	# Passage pour piétons : carré bleu, triangle blanc, piéton noir sur des bandes.
	b.add(rbox(-0.3, 0.3, -0.04, -0.01, 1.9, 2.5, 0.03, 1), "plain", solid(lin("#2f5fa8")))
	b.add(plate(tri(0, 2.19, 0.26), -0.05, -0.04), "plain", solid(lin("#f4f2ec")))
	b.add(blob(0.028, 0, Matrix.Translation((0.0, -0.058, 2.3)), random.Random(9), 0.0), "plain", solid(DARK))
	b.add(tube((0, -0.058, 2.26), (0.01, -0.058, 2.16), 0.018, 5), "plain", solid(DARK))
	b.add(tube((0.01, -0.058, 2.16), (-0.04, -0.058, 2.08), 0.012, 4), "plain", solid(DARK))
	b.add(tube((0.01, -0.058, 2.16), (0.05, -0.058, 2.08), 0.012, 4), "plain", solid(DARK))
	for x in (-0.12, -0.04, 0.04, 0.12):
		b.add(rbox(x - 0.025, x + 0.025, -0.06, -0.05, 2.06, 2.075, 0.002, 1), "plain", solid(DARK))
	b.add(rbox(-0.3, 0.3, -0.01, 0.0, 1.9, 2.5, 0.02, 1), "metal", solid(POLE))


LAGOON = lin("#1f7f7a")      # couleurs de la ligne de bus : lagon et crème
CREAM = lin("#f3ead6")
SUN = lin("#ffb53a")


def bus_shelter():
	"""Abri de bus : quatre poteaux ronds, toit bombé crème bordé de lagon, banc à lattes, panneau avec
	le plan de la ligne au bout. Ouvert vers la rue (Blender -y) ; les vitres sont posées par le jeu."""
	b = Builder("bus_shelter_0", 71, smooth_angle=0.7)
	for x in (-1.45, 1.45):
		b.add(cyl(0.07, 0.055, 0.06, 0, 10, x, 0.36), "metal", solid(LAGOON))
		b.add(tube((x, 0.36, 0), (x, 0.36, 2.22), 0.045, 8), "metal", ao(LAGOON, 0, 2.2, 0.8))
	for x in (-1.45, 1.45):
		b.add(tube((x, 0.36, 2.2), (x, -0.5, 2.3), 0.035, 6), "metal", solid(LAGOON))
	# Toit bombé : lames crème en arc, chéneau lagon tout autour.
	n = 7
	for k in range(n):
		t0, t1 = -0.62 + 1.12 * k / n, -0.62 + 1.12 * (k + 1) / n
		arch = lambda y: 2.36 + 0.16 * math.cos((y + 0.06) / 0.56 * math.pi / 2)
		z0, z1 = arch(t0), arch(t1)
		bm = rbox(-1.62, 1.62, -(t1 - t0) / 2 - 0.012, (t1 - t0) / 2 + 0.012, -0.022, 0.022, 0.012, 1)
		bm.transform(Matrix.Translation((0, (t0 + t1) / 2, (z0 + z1) / 2)) @ Matrix.Rotation(math.atan2(z1 - z0, t1 - t0), 4, "X"))
		b.add(bm, "plain", solid(lin("#c9ab78") if k % 2 == 0 else lin("#b8955f")))
	b.add(rbox(-1.66, 1.66, -0.68, -0.6, 2.28, 2.42, 0.03, 2), "metal", solid(LAGOON))
	b.add(rbox(-1.66, 1.66, 0.48, 0.55, 2.28, 2.4, 0.03, 2), "metal", solid(LAGOON))
	for x in (-1.64, 1.64):
		b.add(rbox(x - 0.03, x + 0.03, -0.64, 0.52, 2.28, 2.4, 0.025, 1), "metal", solid(LAGOON))
	# Réglette lumineuse sous le toit.
	b.add(rbox(-1.1, 1.1, -0.06, 0.04, 2.31, 2.35, 0.015, 1), "lamp", solid(lin("#fff3cf")))
	# Traverses qui tiennent les vitres du fond.
	for z in (0.42, 2.02):
		b.add(tube((-1.45, 0.36, z), (1.45, 0.36, z), 0.022, 6), "metal", solid(LAGOON))
	b.add(tube((0, 0.36, 0.42), (0, 0.36, 2.02), 0.018, 6), "metal", solid(LAGOON))
	# Banc.
	for x in (-0.95, 0.35):
		b.add(tube((x, 0.3, 0.42), (x, 0.02, 0.42), 0.022, 6), "metal", solid(LAGOON))
	for y in (0.02, 0.13, 0.24):
		b.add(rbox(-1.2, 0.6, y - 0.045, y + 0.045, 0.43, 0.475, 0.02, 2), "wood", solid(WOOD))
	# Panneau du bout : cadre lagon, plan de la ligne (trait et arrêts) des deux côtés.
	b.add(rbox(1.4, 1.5, -0.5, 0.3, 0.3, 1.95, 0.04, 2), "metal", solid(LAGOON))
	for s in (-1, 1):
		x = 1.45 + s * 0.052
		b.add(rbox(min(x, x + s * 0.008), max(x, x + s * 0.008), -0.42, 0.22, 0.4, 1.85, 0.004, 1), "plain", solid(CREAM))
		xx = x + s * 0.014
		pts = [(-0.3, 1.62), (0.06, 1.55), (0.12, 1.3), (-0.1, 1.16), (-0.28, 0.98), (-0.12, 0.76), (0.12, 0.7), (0.14, 0.95)]
		for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
			b.add(tube((xx, y0, z0), (xx, y1, z1), 0.014, 5), "plain", solid(LAGOON))
		for y, z in pts:
			b.add(blob(0.028, 1, Matrix.Translation((xx, y, z)), random.Random(2), 0.0), "plain", solid(SUN))
	return b.finish()


def bus_pole():
	"""Poteau d'arrêt, à hauteur de la porte avant : disque de la ligne, fiche horaire."""
	b = Builder("bus_pole_0", 72, smooth_angle=0.7)
	b.add(cyl(0.11, 0.07, 0.07, 0, 12), "metal", solid(LAGOON))
	b.add(tube((0, 0, 0), (0, 0, 2.75), 0.035, 8), "metal", ao(LAGOON, 0, 2.6, 0.8))
	b.add(disc(0, 0, 2.55, 0.3, 0.05, 28, "y"), "metal", solid(LAGOON))
	b.add(disc(0, -0.012, 2.55, 0.25, 0.05, 28, "y"), "plain", solid(SUN))
	b.add(disc(0, 0.012, 2.55, 0.25, 0.05, 28, "y"), "plain", solid(SUN))
	b.add(rbox(-0.36, 0.36, -0.025, 0.025, 1.98, 2.18, 0.02, 2), "plain", solid(CREAM))
	b.add(rbox(-0.16, 0.16, -0.05, -0.02, 1.1, 1.58, 0.02, 2), "metal", solid(LAGOON))
	b.add(rbox(-0.13, 0.13, -0.058, -0.045, 1.14, 1.54, 0.01, 1), "plain", solid(CREAM))
	for k in range(5):
		z = 1.47 - k * 0.07
		b.add(rbox(-0.1, 0.1 - 0.03 * (k % 2), -0.062, -0.056, z - 0.01, z + 0.01, 0.002, 1), "plain", solid(DARK))
	return b.finish()


def street_bin():
	"""Poubelle de rue : poteau vert, cerceau, sac transparent qui pend, couvercle."""
	b = Builder("bin_0", 41, smooth_angle=0.75)
	green = lin("#2f5a3f")
	b.add(tube((0, 0.2, 0), (0, 0.2, 1.05), 0.035, 8), "metal", ao(green, 0, 1.0, 0.8))
	b.add(ring(0.21, 0.018, 0.9, 24, 6), "metal", solid(green))
	b.add(tube((0, 0.2, 0.9), (0, 0.19, 0.9), 0.03, 6), "metal", solid(green))
	bag = blob(0.22, 1, Matrix.Translation((0, 0, 0.6)) @ Matrix.Diagonal((1, 1, 1.45, 1)), random.Random(11), 0.08)
	b.add(bag, "plain", lambda co, n: scale_col(lin("#c9d3c6"), 0.85 + 0.15 * max(0.0, min(1.0, (co.z - 0.3) / 0.6))))
	b.add(cyl(0.24, 0.2, 0.08, 0.92, 20), "metal", solid(scale_col(green, 1.1)))
	return b.finish()


def cafe_table():
	"""Table de bistrot ronde (dessus clair, pied en fonte) et deux chaises en rotin à assise
	tressée (« paint » : couleur du café), face à face le long de la rue."""
	b = Builder("cafe_table_0", 42, smooth_angle=0.8)
	b.add(cyl(0.22, 0.2, 0.04, 0, 14), "metal", solid(IRON))
	b.add(tube((0, 0, 0.02), (0, 0, 0.72), 0.03, 8), "metal", solid(IRON))
	b.add(cyl(0.33, 0.33, 0.04, 0.72, 24), "stone", solid(lin("#efece4")))
	b.add(ring(0.33, 0.015, 0.74, 24, 5), "metal", solid(lin("#b8a070")))
	rattan = lin("#b98250")
	for sx in (-1, 1):
		x = sx * 0.62
		for dx, dy in ((-0.18, -0.18), (0.18, -0.18), (-0.18, 0.18), (0.18, 0.18)):
			b.add(tube((x + dx, dy, 0), (x + dx * 0.9, dy * 0.9, 0.44), 0.018, 5), "wood", solid(rattan))
		b.add(rbox(x - 0.21, x + 0.21, -0.21, 0.21, 0.43, 0.47, 0.03, 1), "paint", solid(W))
		bx = x + sx * 0.2
		for dy in (-0.18, 0.18):
			b.add(tube((bx, dy, 0.44), (bx + sx * 0.05, dy, 0.88), 0.018, 5), "wood", solid(rattan))
		bm = rbox(bx - 0.02, bx + 0.02, -0.19, 0.19, 0.62, 0.86, 0.02, 1)
		b.add(bm, "paint", solid(W))
	return b.finish()


def cafe_table_alone():
	"""La même table seule (les chaises sont à part : chacune peut être renversée)."""
	b = Builder("cafe_table_1", 43, smooth_angle=0.8)
	b.add(cyl(0.22, 0.2, 0.04, 0, 14), "metal", solid(IRON))
	b.add(tube((0, 0, 0.02), (0, 0, 0.72), 0.03, 8), "metal", solid(IRON))
	b.add(cyl(0.33, 0.33, 0.04, 0.72, 24), "stone", solid(lin("#efece4")))
	b.add(ring(0.33, 0.015, 0.74, 24, 5), "metal", solid(lin("#b8a070")))
	return b.finish()


def cafe_chair():
	"""Une chaise en rotin, centrée, dossier vers Blender +x (« paint » : couleur du café)."""
	b = Builder("cafe_chair_0", 44, smooth_angle=0.8)
	rattan = lin("#b98250")
	for dx, dy in ((-0.18, -0.18), (0.18, -0.18), (-0.18, 0.18), (0.18, 0.18)):
		b.add(tube((dx, dy, 0), (dx * 0.9, dy * 0.9, 0.44), 0.018, 5), "wood", solid(rattan))
	b.add(rbox(-0.21, 0.21, -0.21, 0.21, 0.43, 0.47, 0.03, 1), "paint", solid(W))
	bx = 0.2
	for dy in (-0.18, 0.18):
		b.add(tube((bx, dy, 0.44), (bx + 0.05, dy, 0.88), 0.018, 5), "wood", solid(rattan))
	b.add(rbox(bx - 0.02, bx + 0.02, -0.19, 0.19, 0.62, 0.86, 0.02, 1), "paint", solid(W))
	return b.finish()


# ————————————————————— Commissariat et magasin de vêtements (modules de 1 m) —————————————————————

def desk():
	"""Bureau : plateau en bois, caisson, écran et clavier, dossiers. Devant (visiteur) : Blender -y."""
	b = Builder("desk_0", 45, smooth_angle=0.75)
	top = lin("#a8784a")
	grey = lin("#5d636b")
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.72, 0.78, 0.02, 1), "wood", solid(top))
	b.add(rbox(-0.5, 0.5, -0.46, -0.4, 0.05, 0.72, 0.01, 1), "plain", ao(grey, 0, 0.72, 0.8))
	for x in (-0.47, 0.47):
		b.add(rbox(x - 0.03, x + 0.03, -0.45, 0.45, 0.0, 0.72, 0.01, 1), "plain", solid(grey))
	b.add(rbox(-0.12, 0.12, 0.05, 0.12, 0.78, 0.8, 0.01, 1), "plain", solid(DARK))
	b.add(rbox(-0.22, 0.22, 0.08, 0.12, 0.86, 1.14, 0.015, 1), "plain", solid(DARK))
	b.add(rbox(-0.2, 0.2, 0.075, 0.08, 0.88, 1.12, 0.0, 1), "lamp", solid(lin("#9fc4e8")))
	b.add(tube((0, 0.1, 0.78), (0, 0.1, 0.88), 0.02, 5), "plain", solid(DARK))
	b.add(rbox(-0.18, 0.18, -0.12, 0.0, 0.78, 0.8, 0.005, 1), "plain", solid(lin("#3a3d44")))
	rng = random.Random(45)
	for k in range(3):
		x = 0.3 + rng.uniform(-0.04, 0.04)
		z = 0.78 + k * 0.03
		b.add(rbox(x - 0.11, x + 0.11, -0.2, 0.08, z, z + 0.025, 0.003, 1), "plain",
			solid(lin(["#f3efe6", "#e8c45a", "#8fb6d8"][k])))
	return b.finish()


def cot():
	"""Banc de cellule (ou d'attente) : cadre en métal, matelas épais (« paint »)."""
	b = Builder("cot_0", 46, smooth_angle=0.8)
	grey = lin("#7c838a")
	b.add(rbox(-0.5, 0.5, -0.48, 0.48, 0.3, 0.38, 0.02, 1), "metal", solid(grey))
	for x in (-0.44, 0.44):
		for y in (-0.42, 0.42):
			b.add(rbox(x - 0.03, x + 0.03, y - 0.03, y + 0.03, 0.0, 0.32, 0.01, 1), "metal", solid(grey))
	b.add(rbox(-0.49, 0.49, -0.46, 0.46, 0.38, 0.5, 0.05, 2), "paint", solid(W))
	return b.finish()


def bars():
	"""Barreaux de cellule : montants serrés, traverses en bas, au milieu et en haut."""
	b = Builder("cell_bars_0", 47, smooth_angle=0.8)
	iron = lin("#4a5058")
	for k in range(8):
		x = -0.5 + (k + 0.5) / 8
		b.add(tube((x, 0, 0.0), (x, 0, 2.6), 0.022, 6), "metal", solid(iron))
	for z in (0.06, 1.15, 2.55):
		b.add(rbox(-0.5, 0.5, -0.04, 0.04, z - 0.04, z + 0.04, 0.01, 1), "metal", solid(iron))
	return b.finish()


def clothes_rack():
	"""Portant de vêtements : barre sur deux pieds, chemises et vestes sur cintres, couleurs variées."""
	b = Builder("clothes_rack_0", 48, smooth_angle=0.8)
	chrome = lin("#b9bdc2")
	for x in (-0.46, 0.46):
		b.add(tube((x, 0, 0.0), (x, 0, 1.55), 0.018, 6), "metal", solid(chrome))
		b.add(tube((x, -0.25, 0.01), (x, 0.25, 0.01), 0.02, 6), "metal", solid(chrome))
	b.add(tube((-0.5, 0, 1.55), (0.5, 0, 1.55), 0.018, 6), "metal", solid(chrome))
	cols = ["#2f3a52", "#a83f3f", "#ebe8e1", "#5f6e4a", "#d0a94f", "#8fb6d8", "#2e2f35", "#e39aa8", "#c9b89a"]
	rng = random.Random(48)
	for k in range(5):
		x = -0.38 + k * 0.19
		c = lin(cols[rng.randrange(len(cols))])
		length = rng.uniform(0.7, 1.0)
		b.add(tube((x, 0, 1.55), (x, 0, 1.48), 0.008, 4), "metal", solid(chrome))
		b.add(rbox(x - 0.06, x + 0.06, -0.24, 0.24, 1.48 - length, 1.48, 0.04, 2), "plain",
			lambda co, n, c=c: scale_col(c, 0.85 if n.z < -0.5 else 1.0))
	return b.finish()


def fitting():
	"""Cabine d'essayage à mi-hauteur, ouverte sur le dessus : on voit la tête de celui qui se change. Deux panneaux à
	cadre, un miroir au fond, la tringle du rideau sur le devant."""
	b = Builder("fitting_0", 49, smooth_angle=0.8)
	dark = scale_col(WOOD, 0.78)
	for x in (-0.5, 0.45):
		b.add(rbox(x, x + 0.05, -0.5, 0.5, 0.1, 1.42, 0.012, 1), "wood", solid(WOOD))
		b.add(rbox(x - 0.012, x + 0.062, -0.5, 0.5, 1.4, 1.48, 0.015, 1), "wood", solid(dark))
		for y in (-0.5, 0.44):
			b.add(rbox(x - 0.008, x + 0.058, y, y + 0.06, 0.0, 1.46, 0.012, 1), "wood", solid(dark))
	b.add(rbox(-0.5, 0.5, 0.45, 0.5, 0.1, 1.46, 0.012, 1), "wood", solid(WOOD))
	b.add(rbox(-0.3, 0.3, 0.435, 0.455, 0.3, 1.34, 0.01, 1), "glass", solid(lin("#cfe3ee")))
	b.add(tube((-0.47, -0.47, 1.43), (0.47, -0.47, 1.43), 0.016, 6), "metal", solid(IRON))
	return b.finish()


def curtain():
	"""Rideau de la cabine (étape 40), accroché à gauche (x = 0) : le jeu le tasse pour l'ouvrir."""
	b = Builder("curtain_0", 96, smooth_angle=0.8)
	bm = bmesh.new()
	rows = []
	for i in range(25):
		x = i * 0.92 / 24
		y = 0.035 * math.sin(i * math.pi / 2.0)
		rows.append((bm.verts.new((x, y * 1.25, 0.1)), bm.verts.new((x, y, 0.8)), bm.verts.new((x, y * 0.8, 1.42))))
	for i in range(24):
		for k in range(2):
			bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1]))
	dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
	bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
	b.add(bm, "paint", lambda co, n: scale_col(W, (0.8 + 0.2 * (co.z / 1.42)) * (0.88 + 3.4 * max(-0.035, min(0.035, -co.y)))))
	return b.finish()


# ————————————————————— Casses (étape 17) —————————————————————
# Modules d'un mètre (vitrine, comptoir, casiers) mis à la taille du meuble par le jeu ; portes avec
# l'origine sur la charnière (elles tournent autour) ; le devant regarde vers Blender -y (Godot +z).

GOLD = lin("#d9b04a")


def bead(c, r):
	"""Petite boule (perle, pierre, bouton)."""
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
	bm.transform(Matrix.Translation(c))
	return bm
STEEL = lin("#9aa3ab")
STEEL_DARK = lin("#5d666e")
VELVET = lin("#5a2f4a")


def jewels(b, rng, z):
	"""Bagues, colliers de perles et broches posés sur le velours."""
	for k in range(7):
		x = rng.uniform(-0.38, 0.38)
		y = rng.uniform(-0.3, 0.3)
		kind = rng.randrange(3)
		if kind == 0:
			rb = ring(0.035, 0.008, z + 0.01, 12, 5)
			rb.transform(Matrix.Translation((x, y, 0)))
			b.add(rb, "metal", solid(GOLD))
			b.add(bead((x, y, z + 0.03), 0.018), "glass", solid(lin(rng.choice(["#e04a6a", "#4ab0e0", "#7fe0b0", "#ffffff"]))))
		elif kind == 1:
			for i in range(8):
				a = i * math.tau / 8
				b.add(bead((x + math.cos(a) * 0.06, y + math.sin(a) * 0.04, z + 0.012), 0.013), "plain", solid(lin("#f4efe6")))
		else:
			b.add(cyl(0.04, 0.04, 0.012, z, 10, x, y), "metal", solid(GOLD))
			b.add(bead((x, y, z + 0.02), 0.022), "glass", solid(lin(rng.choice(["#b04ae0", "#e0c04a", "#4ae07f"]))))


def showcase(name, seed, broken):
	"""Vitrine de bijoutier : meuble laqué (paint), plateau de velours, cloche de verre (ou cassée)."""
	b = Builder(name, seed, smooth_angle=0.75)
	rng = random.Random(seed)
	b.add(rbox(-0.5, 0.5, -0.5, 0.5, 0.0, 0.82, 0.03, 2), "paint", ao(W, 0, 0.82, 0.78))
	b.add(rbox(-0.5, 0.5, -0.52, 0.52, 0.0, 0.07, 0.02, 1), "wood", solid(WOOD_DARK))
	b.add(rbox(-0.47, 0.47, -0.47, 0.47, 0.82, 0.86, 0.01, 1), "plain", solid(VELVET))
	gl = lin("#cfe6f0")
	if not broken:
		jewels(b, rng, 0.86)
		for x0, x1, y0, y1 in ((-0.5, 0.5, -0.5, -0.47), (-0.5, 0.5, 0.47, 0.5), (-0.5, -0.47, -0.5, 0.5), (0.47, 0.5, -0.5, 0.5)):
			b.add(rbox(x0, x1, y0, y1, 0.86, 1.24, 0.0, 1), "glass", solid(gl))
		b.add(rbox(-0.5, 0.5, -0.5, 0.5, 1.24, 1.27, 0.0, 1), "glass", solid(gl))
		for x in (-0.49, 0.49):
			for y in (-0.49, 0.49):
				b.add(rbox(x - 0.015, x + 0.015, y - 0.015, y + 0.015, 0.86, 1.27, 0.0, 1), "metal", solid(GOLD))
	else:
		# Il ne reste que des morceaux de verre accrochés au cadre, et des éclats sur le velours.
		for x in (-0.49, 0.49):
			for y in (-0.49, 0.49):
				b.add(rbox(x - 0.015, x + 0.015, y - 0.015, y + 0.015, 0.86, 1.27, 0.0, 1), "metal", solid(GOLD))
		for k in range(9):
			x = rng.uniform(-0.45, 0.45)
			y = rng.choice((-0.48, 0.48)) if k % 2 else rng.uniform(-0.45, 0.45)
			h = rng.uniform(0.04, 0.16)
			bm = bmesh.new()
			v0 = bm.verts.new((x - 0.05, y, 0.86))
			v1 = bm.verts.new((x + 0.05, y, 0.86))
			v2 = bm.verts.new((x + rng.uniform(-0.03, 0.03), y, 0.86 + h))
			bm.faces.new((v0, v1, v2))
			dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
			bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
			b.add(bm, "glass", solid(gl))
		for k in range(10):
			x, y = rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4)
			b.add(rbox(x - 0.03, x + 0.03, y - 0.02, y + 0.02, 0.86, 0.875, 0.0, 1), "glass", solid(gl))
	return b.finish()


def bank_counter():
	"""Guichet de banque : comptoir laqué, plateau de pierre, vitre de sécurité sur montants."""
	b = Builder("bank_counter_0", 50, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.45, 0.45, 0.0, 1.0, 0.03, 2), "paint", ao(W, 0, 1.0, 0.8))
	b.add(rbox(-0.5, 0.5, -0.47, 0.47, 0.0, 0.08, 0.02, 1), "wood", solid(WOOD_DARK))
	b.add(rbox(-0.4, 0.4, -0.475, -0.45, 0.2, 0.82, 0.02, 1), "paint", solid(scale_col(W, 0.88)))
	b.add(rbox(-0.52, 0.52, -0.5, 0.5, 1.0, 1.07, 0.025, 2), "stone", solid(lin("#efe6d6")))
	b.add(rbox(-0.5, 0.5, -0.02, 0.02, 1.25, 1.95, 0.0, 1), "glass", solid(lin("#d5e8f0")))
	b.add(rbox(-0.18, 0.18, -0.03, 0.03, 1.07, 1.25, 0.0, 1), "glass", solid(lin("#d5e8f0")))
	for x in (-0.49, 0.49):
		b.add(rbox(x - 0.02, x + 0.02, -0.03, 0.03, 1.07, 1.97, 0.005, 1), "metal", solid(STEEL_DARK))
	b.add(rbox(-0.5, 0.5, -0.03, 0.03, 1.95, 1.99, 0.005, 1), "metal", solid(STEEL_DARK))
	return b.finish()


def lockers():
	"""Coffres-forts individuels : un mur de petites portes d'acier numérotées, avec leur serrure."""
	b = Builder("lockers_0", 51, smooth_angle=0.75)
	b.add(rbox(-0.5, 0.5, -0.22, 0.22, 0.0, 2.3, 0.01, 1), "metal", ao(STEEL, 0, 2.3, 0.75))
	rng = random.Random(51)
	for i in range(3):
		for j in range(6):
			x0 = -0.47 + i * 0.315
			z0 = 0.12 + j * 0.35
			k = rng.uniform(0.9, 1.05)
			b.add(rbox(x0, x0 + 0.29, -0.245, -0.22, z0, z0 + 0.32, 0.008, 1), "metal", solid(scale_col(STEEL, k)))
			b.add(bead((x0 + 0.24, -0.255, z0 + 0.16), 0.018), "metal", solid(GOLD))
	return b.finish()


def vault_door():
	"""Porte de coffre ronde, épaisse, à verrous et volant ; origine sur la charnière (à gauche)."""
	b = Builder("vault_door_0", 52, smooth_angle=0.6)
	r = 1.15
	bm = disc(1.4, 0, 1.25, r, 0.32, 40, "y")
	b.add(bm, "metal", ao(STEEL, 0.1, 2.4, 0.8))
	b.add(disc(1.4, -0.17, 1.25, r * 0.82, 0.04, 40, "y"), "metal", solid(scale_col(STEEL, 1.1)))
	for k in range(10):
		a = k * math.tau / 10
		b.add(disc(1.4 + math.cos(a) * r * 0.9, -0.18, 1.25 + math.sin(a) * r * 0.9, 0.05, 0.04, 10, "y"), "metal", solid(STEEL_DARK))
	# Gonds.
	for z in (0.6, 1.9):
		b.add(cyl(0.07, 0.07, 0.3, z - 0.15, 10, 0.1, 0.0), "metal", solid(STEEL_DARK))
	return b.finish()


def vault_wheel():
	"""Volant du coffre, à part : il tourne avant que la porte ne parte. Origine : son axe, face à -y."""
	b = Builder("vault_handwheel_0", 152, smooth_angle=0.6)
	b.add(disc(0, -0.02, 0, 0.1, 0.1, 16, "y"), "metal", solid(GOLD))
	for k in range(5):
		a = k * math.tau / 5 + 0.3
		b.add(tube((0, -0.04, 0), (math.cos(a) * 0.38, -0.04, math.sin(a) * 0.38), 0.026, 6), "metal", solid(GOLD))
		b.add(bead((math.cos(a) * 0.4, -0.04, math.sin(a) * 0.4), 0.045), "metal", solid(GOLD))
	return b.finish()


def staff_door():
	"""Porte de service en bois, poignée et plaque « Personnel » ; origine sur la charnière."""
	b = Builder("staff_door_0", 53, smooth_angle=0.75)
	b.add(rbox(0.0, 1.0, -0.04, 0.04, 0.0, 2.1, 0.01, 1), "wood", ao(lin("#8a6a4a"), 0, 2.1, 0.85))
	b.add(rbox(0.12, 0.88, -0.05, -0.04, 1.2, 1.9, 0.01, 1), "wood", solid(lin("#7a5a3c")))
	b.add(rbox(0.12, 0.88, -0.05, -0.04, 0.2, 1.05, 0.01, 1), "wood", solid(lin("#7a5a3c")))
	b.add(rbox(0.78, 0.92, -0.08, -0.04, 1.0, 1.04, 0.01, 1), "metal", solid(GOLD))
	b.add(rbox(0.3, 0.7, -0.055, -0.05, 1.55, 1.68, 0.005, 1), "metal", solid(lin("#f0ece2")))
	return b.finish()


def gate():
	"""Battant de porte vitrée (entrée), cadre de métal sombre ; origine sur la charnière, largeur 1."""
	b = Builder("gate_0", 54, smooth_angle=0.75)
	dark = lin("#3a3f46")
	b.add(rbox(0.0, 1.0, -0.03, 0.03, 0.0, 0.12, 0.005, 1), "metal", solid(dark))
	b.add(rbox(0.0, 1.0, -0.03, 0.03, 2.15, 2.25, 0.005, 1), "metal", solid(dark))
	b.add(rbox(0.0, 0.07, -0.03, 0.03, 0.0, 2.25, 0.005, 1), "metal", solid(dark))
	b.add(rbox(0.93, 1.0, -0.03, 0.03, 0.0, 2.25, 0.005, 1), "metal", solid(dark))
	b.add(rbox(0.07, 0.93, -0.012, 0.012, 0.12, 2.15, 0.0, 1), "glass", solid(lin("#bcd8e6")))
	b.add(rbox(0.82, 0.86, -0.09, -0.03, 0.8, 1.4, 0.01, 1), "metal", solid(STEEL))
	return b.finish()


def cash():
	"""Palette de liasses de billets sous film, bandes de papier."""
	b = Builder("cash_0", 55, smooth_angle=0.75)
	b.add(rbox(-0.4, 0.4, -0.3, 0.3, 0.0, 0.1, 0.01, 1), "wood", solid(WOOD))
	note = lin("#9cbf8f")
	band = lin("#f2ead8")
	for i in range(4):
		for j in range(3):
			for k in range(3):
				x = -0.3 + i * 0.2
				y = -0.2 + j * 0.2
				z = 0.1 + k * 0.1
				b.add(rbox(x - 0.09, x + 0.09, y - 0.085, y + 0.085, z, z + 0.095, 0.01, 1), "plain", ao(note, 0.1, 0.4, 0.85))
				b.add(rbox(x - 0.02, x + 0.02, y - 0.088, y + 0.088, z + 0.002, z + 0.097, 0.0, 1), "plain", solid(band))
	return b.finish()


def gold():
	"""Lingots d'or empilés en quinconce sur une palette."""
	b = Builder("gold_0", 56, smooth_angle=0.6)
	b.add(rbox(-0.35, 0.35, -0.25, 0.25, 0.0, 0.1, 0.01, 1), "wood", solid(WOOD))
	for k in range(4):
		z = 0.1 + k * 0.07
		turn = k % 2
		for i in range(3 - (k // 2)):
			off = -0.18 + i * 0.18 + (0.09 if k >= 2 else 0.0)
			if turn:
				b.add(rbox(-0.13, 0.13, off - 0.06, off + 0.06, z, z + 0.065, 0.015, 1, taper=(0.02, 0.02, 0.015)), "metal", solid(GOLD))
			else:
				b.add(rbox(off - 0.06, off + 0.06, -0.13, 0.13, z, z + 0.065, 0.015, 1, taper=(0.015, 0.015, 0.02)), "metal", solid(GOLD))
	return b.finish()


def camera():
	"""Caméra de surveillance sur son bras, au mur ; elle regarde devant (Blender -y)."""
	b = Builder("camera_0", 57, smooth_angle=0.75)
	white = lin("#eeeae2")
	b.add(rbox(-0.08, 0.08, 0.0, 0.04, -0.1, 0.1, 0.01, 1), "plain", solid(white))
	b.add(tube((0, 0.0, 0.0), (0, -0.14, -0.06), 0.02, 6), "plain", solid(white))
	b.add(rbox(-0.07, 0.07, -0.42, -0.1, -0.15, -0.02, 0.03, 2), "plain", ao(white, -0.15, 0.0, 0.8))
	b.add(disc(0, -0.43, -0.085, 0.045, 0.02, 12, "y"), "glass", solid(lin("#202830")))
	b.add(bead((0.05, -0.4, -0.02), 0.012), "lamp", solid(lin("#ff3030")))
	return b.finish()


def fuse_box():
	"""Boîtier électrique gris sur la façade, autocollant jaune « danger »."""
	b = Builder("fuse_box_0", 58, smooth_angle=0.75)
	grey = lin("#a9aea8")
	b.add(rbox(-0.25, 0.25, -0.16, 0.0, 1.0, 1.75, 0.02, 2), "metal", ao(grey, 1.0, 1.75, 0.85))
	b.add(rbox(-0.22, 0.22, -0.17, -0.15, 1.04, 1.71, 0.01, 1), "metal", solid(scale_col(grey, 1.08)))
	bm = bmesh.new()
	v0 = bm.verts.new((-0.07, -0.175, 1.45))
	v1 = bm.verts.new((0.07, -0.175, 1.45))
	v2 = bm.verts.new((0.0, -0.175, 1.57))
	bm.faces.new((v0, v2, v1))
	b.add(bm, "plain", solid(lin("#f2c230")))
	b.add(rbox(0.16, 0.2, -0.2, -0.16, 1.3, 1.42, 0.005, 1), "metal", solid(STEEL_DARK))
	b.add(tube((0.0, -0.08, 1.0), (0.0, -0.08, 0.0), 0.025, 6), "metal", solid(STEEL_DARK))
	return b.finish()


def drill():
	"""Perceuse à coffre sur trépied : moteur jaune, mèche contre la porte (devant, Blender -y)."""
	b = Builder("drill_0", 59, smooth_angle=0.75)
	yellow = lin("#e8b820")
	for a in (0.5, 2.6, 4.7):
		b.add(tube((0, 0.1, 1.0), (math.cos(a) * 0.4, 0.1 + math.sin(a) * 0.4, 0.0), 0.02, 6), "metal", solid(STEEL_DARK))
	b.add(rbox(-0.12, 0.12, -0.15, 0.35, 0.95, 1.2, 0.04, 2), "plain", ao(yellow, 0.95, 1.2, 0.8))
	b.add(disc(0, 0.38, 1.075, 0.08, 0.06, 12, "y"), "metal", solid(STEEL_DARK))
	b.add(tube((0, -0.15, 1.075), (0, -0.45, 1.075), 0.025, 8), "metal", solid(STEEL))
	return b.finish()


# ————————————————————— Le studio du joueur (étape 19) —————————————————————

def bed():
	"""Lit double en bois : tête de lit, matelas, couette (« paint », teinte du jeu), deux oreillers."""
	b = Builder("bed_0", 70, smooth_angle=0.8)
	wood = lin("#9a6a40")
	b.add(rbox(-0.8, 0.8, -1.05, 1.05, 0.12, 0.36, 0.04, 2), "wood", ao(wood, 0.12, 0.36))
	for x in (-0.74, 0.74):
		for y in (-0.98, 0.98):
			b.add(rbox(x - 0.05, x + 0.05, y - 0.05, y + 0.05, 0.0, 0.14, 0.02, 1), "wood", solid(scale_col(wood, 0.8)))
	b.add(rbox(-0.82, 0.82, 0.98, 1.08, 0.12, 1.05, 0.05, 2), "wood", ao(wood, 0.1, 1.05, 0.8))
	b.add(rbox(-0.76, 0.76, -1.0, 0.98, 0.36, 0.56, 0.08, 3), "plain", solid(lin("#f3efe6")))
	b.add(rbox(-0.79, 0.79, -1.03, 0.45, 0.5, 0.66, 0.1, 3), "paint", solid(W))
	for x in (-0.38, 0.38):
		b.add(rbox(x - 0.32, x + 0.32, 0.55, 0.92, 0.56, 0.74, 0.08, 3), "plain", solid(lin("#ebe8e1")))
	return b.finish()


def wardrobe():
	"""Armoire ouverte de face (étape 40) : caisse, penderie garnie, corniche ; ses deux portes sont à part. Devant : Blender -y."""
	b = Builder("wardrobe_0", 71, smooth_angle=0.8)
	wood = lin("#b98a58")
	inside = lin("#6b4a30")
	b.add(rbox(-0.6, 0.6, 0.24, 0.3, 0.06, 2.05, 0.01, 1), "wood", ao(inside, 0, 2.1, 0.8))
	for x in (-0.6, 0.55):
		b.add(rbox(x, x + 0.05, -0.29, 0.3, 0.06, 2.05, 0.01, 1), "wood", ao(wood, 0, 2.1, 0.8))
	b.add(rbox(-0.6, 0.6, -0.29, 0.3, 0.06, 0.16, 0.01, 1), "wood", solid(inside))
	b.add(rbox(-0.6, 0.6, -0.29, 0.3, 1.98, 2.06, 0.01, 1), "wood", solid(inside))
	b.add(rbox(-0.64, 0.64, -0.34, 0.34, 2.05, 2.15, 0.03, 1), "wood", solid(scale_col(wood, 0.9)))
	b.add(rbox(-0.62, 0.62, -0.32, 0.32, 0.0, 0.08, 0.02, 1), "wood", solid(scale_col(wood, 0.75)))
	b.add(tube((-0.55, 0.0, 1.78), (0.55, 0.0, 1.78), 0.016, 6), "metal", solid(STEEL))
	for k, c in enumerate(("#2fae9f", "#c5352c", "#e8d9b8", "#3f5a80", "#8a6a48", "#56704a", "#d9a53c")):
		x = -0.44 + k * 0.147
		b.add(rbox(x - 0.05, x + 0.05, -0.17, 0.17, 0.95 - 0.09 * (k % 3), 1.7, 0.035, 2), "plain", ao(lin(c), 0.8, 1.7, 0.75))
	b.add(rbox(-0.42, -0.08, -0.16, 0.14, 0.16, 0.34, 0.03, 2), "plain", solid(lin("#a5613f")))
	b.add(rbox(0.1, 0.44, -0.16, 0.14, 0.16, 0.3, 0.03, 2), "plain", solid(lin("#e9e2d2")))
	return b.finish()


def wardrobe_leaf(k):
	"""Porte de l'armoire, origine sur sa charnière : 0 la gauche (charnière à x -), 1 la droite."""
	b = Builder("wardrobe_leaf_%d" % k, 93 + k, smooth_angle=0.8)
	wood = lin("#b98a58")
	s = 1 if k == 0 else -1
	def bar(x0, x1, *rest):
		return rbox(min(x0 * s, x1 * s), max(x0 * s, x1 * s), *rest)
	b.add(bar(0.0, 0.592, -0.03, 0.0, 0.09, 2.03, 0.012, 1), "wood", ao(wood, 0, 2.1, 0.85))
	b.add(bar(0.06, 0.55, -0.042, -0.028, 0.25, 1.9, 0.01, 1), "wood", solid(scale_col(wood, 1.08)))
	b.add(bar(0.12, 0.49, -0.055, -0.04, 1.05, 1.8, 0.012, 1), "wood", solid(scale_col(wood, 0.95)))
	b.add(bar(0.12, 0.49, -0.055, -0.04, 0.35, 0.95, 0.012, 1), "wood", solid(scale_col(wood, 0.95)))
	b.add(bar(0.525, 0.555, -0.085, -0.04, 0.95, 1.15, 0.01, 1), "metal", solid(lin("#c9a54f")))
	return b.finish()


def safe():
	"""Coffre-fort sans sa porte (étape 40) : caisse d'acier, une tablette, quelques liasses. Devant : Blender -y."""
	b = Builder("safe_0", 72, smooth_angle=0.6)
	steel = lin("#4a5058")
	dark = lin("#23272d")
	b.add(rbox(-0.36, 0.36, 0.2, 0.32, 0.0, 0.92, 0.04, 2), "metal", ao(steel, 0, 0.92, 0.75))
	b.add(rbox(-0.3, 0.3, 0.17, 0.21, 0.06, 0.86, 0.0, 1), "metal", solid(dark))
	for x in (-0.36, 0.29):
		b.add(rbox(x, x + 0.07, -0.32, 0.32, 0.0, 0.92, 0.03, 2), "metal", ao(steel, 0, 0.92, 0.75))
	for z in (0.0, 0.85):
		b.add(rbox(-0.36, 0.36, -0.32, 0.32, z, z + 0.07, 0.03, 2), "metal", solid(steel))
	b.add(rbox(-0.3, 0.3, -0.24, 0.2, 0.44, 0.47, 0.005, 1), "metal", solid(lin("#3a4047")))
	for x, y, z in ((-0.15, 0.0, 0.47), (-0.13, -0.02, 0.53), (0.12, 0.02, 0.47)):
		b.add(rbox(x - 0.09, x + 0.09, y - 0.05, y + 0.05, z, z + 0.055, 0.008, 1), "plain", solid(lin("#7fa37a")))
	b.add(rbox(-0.2, 0.18, -0.14, 0.12, 0.07, 0.2, 0.03, 2), "plain", solid(lin("#7a5236")))
	return b.finish()


def safe_door():
	"""Porte du coffre, origine sur sa charnière (à gauche) : roue, cadran, gonds."""
	b = Builder("safe_door_0", 95, smooth_angle=0.6)
	gold = lin("#c9a54f")
	b.add(rbox(0.02, 0.64, -0.055, 0.0, 0.07, 0.85, 0.02, 2), "metal", solid(lin("#5d646d")))
	b.add(rbox(0.07, 0.59, -0.068, -0.05, 0.12, 0.8, 0.02, 1), "metal", solid(lin("#6a727c")))
	b.add(disc(0.4, -0.075, 0.5, 0.12, 0.03, 20), "metal", solid(gold))
	for k in range(4):
		a = k * math.pi / 2 + 0.4
		b.add(tube((0.4, -0.095, 0.5), (0.4 + math.cos(a) * 0.12, -0.095, 0.5 + math.sin(a) * 0.12), 0.012, 5), "metal", solid(gold))
	b.add(disc(0.18, -0.075, 0.62, 0.05, 0.03, 16), "metal", solid(lin("#d8d4cc")))
	for z in (0.2, 0.72):
		b.add(rbox(-0.02, 0.03, -0.075, -0.02, z - 0.05, z + 0.05, 0.01, 1), "metal", solid(DARK))
	return b.finish()


def kitchen():
	"""Coin cuisine de 2,4 m : meubles bas, plan de travail, évier, plaques, placards hauts, hotte."""
	b = Builder("kitchen_0", 73, smooth_angle=0.8)
	front = lin("#e9e3d4")
	top = lin("#8a7a68")
	b.add(rbox(-1.2, 1.2, -0.3, 0.3, 0.08, 0.88, 0.02, 1), "plain", ao(front, 0, 0.9, 0.8))
	b.add(rbox(-1.2, 1.2, -0.28, 0.28, 0.0, 0.08, 0.01, 1), "plain", solid(DARK))
	b.add(rbox(-1.22, 1.22, -0.32, 0.32, 0.88, 0.93, 0.01, 1), "plain", solid(top))
	for k in range(4):
		x = -0.9 + k * 0.6
		b.add(rbox(x - 0.28, x + 0.28, -0.31, -0.3, 0.12, 0.84, 0.01, 1), "plain", solid(scale_col(front, 0.95)))
		b.add(rbox(x - 0.1, x + 0.1, -0.33, -0.31, 0.78, 0.8, 0.005, 1), "metal", solid(lin("#9aa0a6")))
	b.add(rbox(-0.75, -0.25, -0.22, 0.18, 0.86, 0.935, 0.03, 2), "metal", solid(lin("#c4c8cc")))
	b.add(tube((-0.5, 0.2, 0.93), (-0.5, 0.2, 1.15), 0.015, 6), "metal", solid(lin("#c4c8cc")))
	b.add(tube((-0.5, 0.2, 1.15), (-0.5, 0.05, 1.15), 0.015, 6), "metal", solid(lin("#c4c8cc")))
	b.add(rbox(0.3, 0.9, -0.25, 0.25, 0.93, 0.95, 0.01, 1), "plain", solid(DARK))
	for x in (0.45, 0.75):
		for y in (-0.1, 0.12):
			b.add(disc(x, y, 0.955, 0.09, 0.01, 16, axis="z"), "plain", solid(lin("#3a3d44")))
	b.add(rbox(-1.2, 1.2, 0.0, 0.32, 1.5, 2.2, 0.02, 1), "plain", ao(front, 1.5, 2.2, 0.85))
	for k in range(4):
		x = -0.9 + k * 0.6
		b.add(rbox(x - 0.28, x + 0.28, -0.01, 0.0, 1.54, 2.16, 0.01, 1), "plain", solid(scale_col(front, 0.95)))
	b.add(rbox(0.3, 0.9, -0.1, 0.32, 1.3, 1.5, 0.03, 1), "metal", solid(lin("#9aa0a6")))
	return b.finish()


def sofa():
	"""Canapé deux places : socle, dossier, accoudoirs ronds, coussins (« paint »), pieds en bois."""
	b = Builder("sofa_0", 74, smooth_angle=0.8)
	for x in (-0.85, 0.85):
		for y in (-0.35, 0.35):
			b.add(rbox(x - 0.04, x + 0.04, y - 0.04, y + 0.04, 0.0, 0.12, 0.015, 1), "wood", solid(WOOD_DARK))
	b.add(rbox(-0.95, 0.95, -0.42, 0.42, 0.12, 0.42, 0.08, 3), "paint", ao(W, 0.12, 0.42, 0.8))
	b.add(rbox(-0.95, 0.95, 0.18, 0.44, 0.4, 0.92, 0.12, 3), "paint", solid(W))
	for x in (-0.86, 0.86):
		b.add(rbox(x - 0.11, x + 0.11, -0.42, 0.42, 0.4, 0.68, 0.1, 3), "paint", solid(W))
	for x in (-0.37, 0.37):
		b.add(rbox(x - 0.36, x + 0.36, -0.38, 0.2, 0.42, 0.56, 0.07, 3), "paint", solid(scale_col(W, 0.94)))
	b.add(rbox(0.3, 0.62, 0.05, 0.2, 0.55, 0.85, 0.08, 3), "plain", solid(lin("#d0a94f")))
	return b.finish()


def rug():
	"""Tapis plat à bordure (« paint »)."""
	b = Builder("rug_0", 75, smooth_angle=0.8)
	b.add(rbox(-1.0, 1.0, -0.7, 0.7, 0.0, 0.015, 0.01, 1), "paint", solid(W))
	b.add(rbox(-0.85, 0.85, -0.55, 0.55, 0.015, 0.02, 0.005, 1), "plain", solid(lin("#efe4cf")))
	return b.finish()


def garage_door():
	"""Porte de garage basculante de 3 m : cadre, panneaux rainurés (« paint »), poignée."""
	b = Builder("garage_door_0", 76, smooth_angle=0.6)
	b.add(rbox(-1.6, 1.6, -0.1, 0.1, 0.0, 2.6, 0.03, 1), "plain", solid(lin("#d8d0c0")))
	b.add(rbox(-1.45, 1.45, -0.14, -0.1, 0.05, 2.4, 0.01, 1), "paint", solid(W))
	for k in range(6):
		z = 0.35 + k * 0.36
		b.add(rbox(-1.42, 1.42, -0.16, -0.14, z - 0.015, z + 0.015, 0.0, 1), "paint", solid(scale_col(W, 0.82)))
	b.add(rbox(-0.15, 0.15, -0.19, -0.14, 0.95, 1.0, 0.01, 1), "metal", solid(lin("#9aa0a6")))
	return b.finish()


def barber_station():
	"""Poste de coiffage : grand miroir encadré, tablette, flacons et peigne. Devant : Blender -y."""
	b = Builder("barber_station_0", 90, smooth_angle=0.7)
	wood = lin("#8a5a3a")
	b.add(rbox(-0.72, 0.72, -0.18, 0.2, 0.78, 0.86, 0.03, 2), "wood", solid(wood))
	b.add(rbox(-0.66, 0.66, -0.12, 0.2, 0.18, 0.78, 0.03, 1), "plain", ao(lin("#efe6d8"), 0.1, 0.8, 0.8))
	for x in (-0.33, 0.33):
		b.add(rbox(x - 0.28, x + 0.28, -0.15, -0.12, 0.26, 0.7, 0.015, 1), "plain", solid(lin("#e3d6c2")))
		b.add(blob(0.028, 1, Matrix.Translation((x, -0.17, 0.62)), random.Random(3), 0.0), "metal", solid(lin("#c9a54f")))
	b.add(rbox(-0.6, 0.6, 0.12, 0.2, 0.98, 2.16, 0.06, 2), "metal", solid(lin("#c9a54f")))
	b.add(rbox(-0.53, 0.53, 0.1, 0.13, 1.05, 2.09, 0.04, 1), "plain", solid(lin("#b9d9e2")))
	# Deux reflets en biais.
	for x, w in ((-0.18, 0.12), (0.06, 0.05)):
		b.add(plate([(x, 1.2), (x + w, 1.2), (x + w + 0.3, 1.95), (x + 0.3, 1.95)], 0.094, 0.1), "plain", solid(lin("#e6f4f6")))
	for x in (-0.66, 0.66):
		for z in (1.2, 1.57, 1.94):
			b.add(blob(0.05, 1, Matrix.Translation((x, 0.1, z)), random.Random(4), 0.0), "lamp", solid(lin("#fff0c8")))
	for x, r_, h, c in ((-0.5, 0.045, 0.2, "#4f9a8a"), (-0.38, 0.04, 0.26, "#d9688f"), (-0.27, 0.05, 0.15, "#e8c45a"), (0.42, 0.045, 0.22, "#5b86b8"), (0.54, 0.04, 0.16, "#f3efe6")):
		b.add(cyl(r_, r_, h, 0.86, 10, x, 0.02), "plain", solid(lin(c)))
		b.add(cyl(r_ * 0.5, r_ * 0.4, 0.05, 0.86 + h, 8, x, 0.02), "metal", solid(DARK))
	b.add(rbox(0.0, 0.22, -0.1, -0.05, 0.86, 0.875, 0.004, 1), "plain", solid(DARK))
	return b.finish()


def barber_chair():
	"""Fauteuil de barbier : pied chromé, assise et dossier rembourrés (« paint »), appuie-tête, repose-pieds."""
	b = Builder("barber_chair_0", 91, smooth_angle=0.9)
	steel = lin("#cfd2d6")
	b.add(cyl(0.3, 0.26, 0.05, 0.0, 20), "metal", solid(steel))
	b.add(cyl(0.07, 0.07, 0.36, 0.05, 12), "metal", solid(steel))
	b.add(rbox(-0.29, 0.29, -0.3, 0.26, 0.4, 0.46, 0.02, 1), "metal", solid(steel))
	b.add(rbox(-0.28, 0.28, -0.31, 0.24, 0.45, 0.6, 0.07, 3), "paint", solid(W))
	b.add(rbox(-0.27, 0.27, 0.18, 0.34, 0.56, 1.16, 0.07, 3), "paint", solid(W))
	b.add(rbox(-0.14, 0.14, 0.2, 0.33, 1.2, 1.38, 0.05, 3), "paint", solid(W))
	b.add(tube((0, 0.27, 1.1), (0, 0.27, 1.25), 0.025, 6), "metal", solid(steel))
	for x in (-0.34, 0.34):
		b.add(rbox(x - 0.05, x + 0.05, -0.24, 0.26, 0.74, 0.81, 0.03, 2), "plain", solid(DARK))
		b.add(tube((x, -0.16, 0.44), (x, -0.16, 0.75), 0.022, 6), "metal", solid(steel))
		b.add(tube((x, 0.2, 0.44), (x, 0.2, 0.75), 0.022, 6), "metal", solid(steel))
	for x in (-0.16, 0.16):
		b.add(tube((x, -0.28, 0.42), (x, -0.46, 0.17), 0.018, 6), "metal", solid(steel))
	b.add(rbox(-0.22, 0.22, -0.54, -0.4, 0.14, 0.18, 0.015, 1), "metal", solid(steel))
	return b.finish()


def hair_basin():
	"""Bac à shampooing : fauteuil noir, cuvette blanche et douchette, contre le mur."""
	b = Builder("hair_basin_0", 92, smooth_angle=0.9)
	b.add(rbox(-0.3, 0.3, -0.7, 0.1, 0.12, 0.52, 0.08, 3), "plain", ao(lin("#3a3d44"), 0.0, 0.5, 0.8))
	b.add(rbox(-0.29, 0.29, 0.0, 0.16, 0.45, 0.95, 0.07, 3), "plain", solid(lin("#3a3d44")))
	b.add(rbox(-0.24, 0.24, 0.24, 0.6, 0.0, 0.8, 0.05, 2), "plain", ao(lin("#efece6"), 0, 0.8, 0.8))
	b.add(rbox(-0.34, 0.34, 0.12, 0.62, 0.8, 1.0, 0.09, 3), "plain", solid(lin("#f6f3ec")))
	b.add(rbox(-0.25, 0.25, 0.2, 0.52, 0.985, 1.005, 0.008, 1), "plain", solid(lin("#a9c9d2")))
	b.add(tube((0.2, 0.55, 1.0), (0.2, 0.5, 1.2), 0.02, 6), "metal", solid(lin("#cfd2d6")))
	b.add(tube((0.2, 0.5, 1.2), (0.08, 0.38, 1.16), 0.018, 6), "metal", solid(lin("#cfd2d6")))
	return b.finish()


def barber_pole():
	"""Enseigne de barbier : cylindre rayé bleu, blanc, rouge en spirale, deux coupelles dorées. Mur : Blender +y."""
	b = Builder("barber_pole_0", 93, smooth_angle=0.9)
	gold_ = lin("#c9a54f")
	stripes = [lin("#c2303a"), lin("#f6f3ec"), lin("#2f5fa8"), lin("#f6f3ec")]
	for k in range(4):
		bm = bmesh.new()
		rows = []
		for i in range(25):
			a0 = k * math.pi / 2 + i * 0.26
			rows.append([bm.verts.new((math.cos(a0 + q * math.pi / 8) * 0.095, math.sin(a0 + q * math.pi / 8) * 0.095, 0.08 + i * 0.03)) for q in range(5)])
		for i in range(24):
			for q in range(4):
				bm.faces.new((rows[i][q], rows[i][q + 1], rows[i + 1][q + 1], rows[i + 1][q]))
		b.add(bm, "plain", solid(stripes[k]))
	for z in (0.03, 0.8):
		b.add(cyl(0.12, 0.12, 0.07, z, 18), "metal", solid(gold_))
	b.add(blob(0.09, 2, Matrix.Translation((0, 0, 0.92)), random.Random(5), 0.0), "metal", solid(gold_))
	b.add(blob(0.05, 1, Matrix.Translation((0, 0, 0.0)), random.Random(6), 0.0), "metal", solid(gold_))
	for z in (0.12, 0.76):
		b.add(rbox(-0.03, 0.03, 0.05, 0.24, z - 0.02, z + 0.02, 0.008, 1), "metal", solid(gold_))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	desk()
	cot()
	bars()
	clothes_rack()
	fitting()
	curtain()
	traffic_light()
	sign("sign_priority_0", 43, priority_face)
	sign("sign_crossing_0", 44, crossing_face)
	street_bin()
	bus_shelter()
	bus_pole()
	cafe_table()
	cafe_table_alone()
	cafe_chair()
	lamp()
	bench()
	fountain()
	bollard()
	boat()
	parasol()
	shelf()
	fridge()
	counter()
	register()
	rack()
	showcase("showcase_0", 60, False)
	showcase("showcase_1", 61, True)
	bank_counter()
	lockers()
	vault_door()
	vault_wheel()
	staff_door()
	gate()
	cash()
	gold()
	camera()
	fuse_box()
	drill()
	bed()
	wardrobe()
	wardrobe_leaf(0)
	wardrobe_leaf(1)
	safe()
	safe_door()
	kitchen()
	sofa()
	rug()
	garage_door()
	barber_station()
	barber_chair()
	hair_basin()
	barber_pole()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
