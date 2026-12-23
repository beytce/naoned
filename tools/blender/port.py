# Le port de commerce de Port-Mirabelle, modelé dans Blender par script (étape 21) : grues, cargos,
# chariot élévateur, conteneurs, palettes, hangars et tout ce qui traîne sur un quai.
# Lancer : tools/blender/build.sh  (ou : python port.py <sortie.glb> avec le module bpy)
#
# Mêmes règles que city.py : origine au sol, z vers le haut, le devant d'un modèle (Blender -y)
# regarde vers +z dans Godot (la mer, pour une grue). Les bateaux et le chariot ont l'avant en +x.
# Matériaux « paint » / « paint2 » : blancs, teintés par le jeu ; « lamp » brille la nuit.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder, solid  # noqa: E402
from city import ao, bx, soft, tube, cyl, prism  # noqa: E402
from plants import blob, cone  # noqa: E402
from emblems import lathe, plate, ring  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "port_kit.glb"
W = lin("#ffffff")
WHITE = lin("#f1eee6")
DARK = lin("#33373c")
IRON = lin("#4a5157")
ZINC = lin("#a3abad")
RUBBER = lin("#26272b")
WOOD = lin("#b98a55")
WOOD_DARK = lin("#7d5735")
YELLOW = lin("#f0b52e")
RUST = lin("#8f4a30")
GLASS = lin("#5f7f96")
ORANGE = lin("#e8662f")
ROPE = lin("#d8c08c")


def T3(x, y, z):
	return Matrix.Translation((x, y, z))


def lattice(b, a, c, size, r, mat, col, bays, up=Vector((0, 0, 1)), taper=1.0):
	"""Poutre en treillis de a à c : quatre membrures et des diagonales sur les quatre faces."""
	a, c = Vector(a), Vector(c)
	d = (c - a).normalized()
	side = d.cross(up).normalized()
	top = side.cross(d).normalized()

	def corner(t, i):
		s = size * (1.0 + (taper - 1.0) * t) / 2.0
		u, v = [(-1, -1), (1, -1), (1, 1), (-1, 1)][i]
		return a.lerp(c, t) + side * u * s + top * v * s
	for i in range(4):
		b.add(tube(corner(0, i), corner(1, i), r, 4), mat, col)
	for k in range(bays):
		t0, t1 = k / bays, (k + 1) / bays
		for i in range(4):
			j = (i + 1) % 4
			if k % 2:
				b.add(tube(corner(t0, i), corner(t1, j), r * 0.6, 3), mat, col)
			else:
				b.add(tube(corner(t0, j), corner(t1, i), r * 0.6, 3), mat, col)


def stripes(b, x0, x1, y0, y1, z0, z1, n=4):
	"""Bas de poteau rayé jaune et noir."""
	for k in range(n):
		a, c = z0 + (z1 - z0) * k / n, z0 + (z1 - z0) * (k + 1) / n
		b.add(bx(x0, x1, y0, y1, a, c), "plain", solid(YELLOW if k % 2 == 0 else DARK))


# ———————————————————————— Grues ————————————————————————

GANTRY_Z = 14.0


def rungs(b, x, y, z0, z1):
	"""Échelle du grutier (étape 40), devant une jambe, côté sud (Blender -y) : c'est par là qu'il monte à sa cabine."""
	for s in (-0.24, 0.24):
		b.add(bx(x + s - 0.03, x + s + 0.03, y - 0.03, y + 0.03, z0, z1), "metal", solid(WHITE))
		for z in (z0 + 0.3, z1 - 0.3):
			b.add(bx(x + s - 0.02, x + s + 0.02, y, y + 0.2, z - 0.03, z + 0.03), "metal", solid(WHITE))
	n = int((z1 - z0) / 0.3)
	for k in range(n):
		z = z0 + 0.2 + k * 0.3
		b.add(bx(x - 0.24, x + 0.24, y - 0.022, y + 0.022, z - 0.022, z + 0.022), "metal", solid(WHITE))


def gantry():
	"""Portique à conteneurs : rails écartés de 12 m (y = ±6), pieds à x = ±7,5 ; flèche au-dessus de l'eau
	(y de +11 à -27, à 14 m de haut) ; le chariot (crane_trolley_0) roule dessous."""
	b = Builder("crane_gantry_0", 200, smooth_angle=0.5)
	P = ao(W, 0, 6, 0.8)
	for x in (-7.5, 7.5):
		for y in (-6.0, 6.0):
			b.add(bx(x - 0.45, x + 0.45, y - 0.4, y + 0.4, 1.5, GANTRY_Z + 0.4), "paint", P)
			stripes(b, x - 0.48, x + 0.48, y - 0.43, y + 0.43, 1.5, 3.3)
			rungs(b, x, y - 0.58, 0.2, 5.6)
			# Bogies et roues sur le rail.
			b.add(soft(x - 1.7, x + 1.7, y - 0.35, y + 0.35, 0.55, 1.5, 0.1), "paint", solid(scale_col(W, 0.8)))
			for wx in (-1.2, -0.4, 0.4, 1.2):
				bm = cyl(0.32, 0.32, 0.3, -0.15, 10)
				bm.transform(Matrix.Translation((x + wx, y, 0.34)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
				b.add(bm, "metal", solid(IRON))
		# Traverses du portique, et contreventement en K.
		b.add(bx(x - 0.35, x + 0.35, -6, 6, 5.6, 6.5), "paint", P)
		b.add(tube((x, -6, 6.4), (x, 0, GANTRY_Z), 0.16, 5), "paint", P)
		b.add(tube((x, 6, 6.4), (x, 0, GANTRY_Z), 0.16, 5), "paint", P)
		b.add(bx(x - 0.4, x + 0.4, -6.4, 6.4, GANTRY_Z, GANTRY_Z + 0.9), "paint", P)
	for y in (-6.0, 6.0):
		b.add(bx(-7.5, 7.5, y - 0.35, y + 0.35, GANTRY_Z, GANTRY_Z + 0.9), "paint", P)
		b.add(bx(-7.5, 7.5, y - 0.25, y + 0.25, 5.7, 6.4), "paint", P)
	# Flèche : deux poutres, entretoises, passerelle.
	for x in (-1.5, 1.5):
		b.add(bx(x - 0.25, x + 0.25, -27, 11, GANTRY_Z + 0.2, GANTRY_Z + 1.3), "paint", solid(W))
		b.add(bx(x - 0.32, x + 0.32, -27, 11, GANTRY_Z + 0.12, GANTRY_Z + 0.24), "metal", solid(IRON))
		for y in range(-27, 12, 2):
			b.add(bx(x * 1.45 - 0.03, x * 1.45 + 0.03, y - 0.03, y + 0.03, GANTRY_Z + 1.3, GANTRY_Z + 2.2), "metal", solid(WHITE))
		b.add(bx(x * 1.45 - 0.03, x * 1.45 + 0.03, -27, 11, GANTRY_Z + 2.15, GANTRY_Z + 2.22), "metal", solid(WHITE))
		b.add(bx(min(x, x * 1.5), max(x, x * 1.5), -27, 11, GANTRY_Z + 1.26, GANTRY_Z + 1.32), "metal", solid(ZINC))
	for y in range(-26, 12, 4):
		b.add(bx(-1.5, 1.5, y - 0.12, y + 0.12, GANTRY_Z + 0.9, GANTRY_Z + 1.2), "paint", solid(scale_col(W, 0.85)))
	# Pylône et haubans.
	for x in (-1, 1):
		b.add(tube((x * 7.2, -6, GANTRY_Z + 0.8), (x * 1.4, -4.6, 21.5), 0.3, 6), "paint", solid(W))
		b.add(tube((x * 7.2, 6, GANTRY_Z + 0.8), (x * 1.4, -3.4, 21.3), 0.2, 5), "paint", solid(W))
		b.add(tube((x * 1.4, -4.6, 21.4), (x * 1.5, -25, GANTRY_Z + 1.3), 0.09, 4), "paint", solid(W))
		b.add(tube((x * 1.4, -4.6, 21.4), (x * 1.5, -15, GANTRY_Z + 1.3), 0.09, 4), "paint", solid(W))
		b.add(tube((x * 1.4, -4.2, 21.4), (x * 1.5, 10, GANTRY_Z + 1.3), 0.09, 4), "paint", solid(W))
	b.add(bx(-1.8, 1.8, -4.9, -4.0, 21.2, 21.9), "paint", solid(W))
	b.add(tube((0, -4.4, 21.9), (0, -4.4, 23.2), 0.05, 4), "metal", solid(WHITE))
	b.add(soft(-0.14, 0.14, -4.54, -4.26, 23.1, 23.4, 0.05), "lamp", solid(lin("#ff5a48")))
	# Salle des machines, à l'arrière.
	b.add(soft(-2.4, 2.4, 5.6, 10.8, GANTRY_Z + 1.35, GANTRY_Z + 3.7, 0.12), "paint2", ao(W, GANTRY_Z + 1.3, GANTRY_Z + 3.7, 0.85))
	b.add(bx(-2.5, 2.5, 5.5, 10.9, GANTRY_Z + 3.68, GANTRY_Z + 3.82), "metal", solid(ZINC))
	for y in (6.6, 8.2, 9.8):
		for x in (-2.42, 2.42):
			b.add(bx(x - 0.03, x + 0.03, y - 0.45, y + 0.45, GANTRY_Z + 2.3, GANTRY_Z + 3.0), "metal", solid(IRON))
	# Escalier en zigzag le long d'un pied.
	z, side = 1.2, 1
	while z < GANTRY_Z:
		z1 = min(GANTRY_Z + 0.6, z + 2.6)
		y0, y1 = 6.0 - 1.5 * side, 6.0 + 1.5 * side
		b.add(prism([(y0, z), (y0 + 0.25, z), (y1 + 0.25, z1), (y1, z1)], 8.0, 8.7), "metal", solid(ZINC))
		b.add(tube((8.7, y0, z + 1.0), (8.7, y1, z1 + 1.0), 0.03, 4), "metal", solid(YELLOW))
		b.add(bx(7.9, 8.8, min(y1, y1 + 0.7 * side), max(y1, y1 + 0.7 * side), z1 - 0.05, z1), "metal", solid(ZINC))
		z, side = z1, -side
	# Projecteurs sous la flèche.
	for y in (-20, -12, -3, 4):
		for x in (-2.1, 2.1):
			b.add(bx(x - 0.22, x + 0.22, y - 0.15, y + 0.15, GANTRY_Z - 0.12, GANTRY_Z + 0.12), "lamp", solid(lin("#fff3cf")))
	return b.finish()


def trolley():
	"""Chariot du portique, sous la flèche, avec la cabine vitrée du grutier. Origine : bas des rails."""
	b = Builder("crane_trolley_0", 201, smooth_angle=0.5)
	b.add(bx(-1.7, 1.7, -1.5, 1.5, -0.35, 0.05), "metal", solid(IRON))
	for x in (-0.7, 0.7):
		bm = cyl(0.34, 0.34, 1.6, -0.8, 10)
		bm.transform(Matrix.Translation((x, 0, -0.45)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "metal", solid(ZINC))
	b.add(soft(1.75, 3.3, -0.9, 0.9, -2.3, -0.2, 0.12), "paint2", ao(W, -2.3, -0.2, 0.8))
	b.add(bx(1.85, 3.2, -0.97, -0.8, -1.9, -0.7), "glass", solid(GLASS))
	b.add(bx(3.25, 3.36, -0.7, 0.7, -1.7, -0.7), "glass", solid(GLASS))
	return b.finish()


def spreader():
	"""Palonnier qui saisit un conteneur par ses quatre coins. Origine : dessus du conteneur."""
	b = Builder("crane_spreader_0", 202, smooth_angle=0.5)
	b.add(bx(-2.9, 2.9, -0.28, 0.28, 0.12, 0.42), "plain", solid(YELLOW))
	for x in (-2.9, 2.9):
		b.add(bx(x - 0.14, x + 0.14, -1.2, 1.2, 0.08, 0.36), "plain", solid(YELLOW))
		for y in (-1.15, 1.15):
			b.add(bx(x - 0.16, x + 0.16, y - 0.12, y + 0.12, -0.14, 0.14), "plain", solid(DARK))
	b.add(soft(-0.9, 0.9, -0.75, 0.75, 0.4, 0.85, 0.08), "plain", solid(ORANGE))
	return b.finish()


def jib_base():
	"""Pied de la grue à flèche : portique bas à quatre jambes sous lequel passent les chariots."""
	b = Builder("jib_base_0", 203, smooth_angle=0.5)
	P = ao(W, 0, 5, 0.75)
	for x in (-3.2, 3.2):
		for y in (-3.2, 3.2):
			b.add(tube((x, y, 0.6), (x * 0.55, y * 0.55, 6.0), 0.3, 6), "paint", P)
			b.add(soft(x - 0.9, x + 0.9, y - 0.32, y + 0.32, 0.12, 0.8, 0.08), "plain", solid(DARK))
			stripes(b, x - 0.36, x + 0.36, y - 0.36, y + 0.36, 0.8, 1.7, 3)
			if y < 0:
				rungs(b, x, y - 0.5, 0.2, 5.6)
	for s in (-1, 1):
		b.add(tube((-2.6, s * 2.6, 2.9), (2.6, s * 2.6, 2.9), 0.15, 5), "paint", P)
		b.add(tube((s * 2.6, -2.6, 2.9), (s * 2.6, 2.6, 2.9), 0.15, 5), "paint", P)
	b.add(cyl(2.3, 2.3, 0.5, 5.8, 20), "paint", solid(W))
	b.add(cyl(1.7, 1.7, 0.5, 6.3, 20), "metal", solid(IRON))
	return b.finish()


def jib_top():
	"""Partie tournante (axe z, flèche vers +x) : cabine, contrepoids, flèche en treillis. Bout de flèche
	à x = 15, z = 19 (repères lus par le jeu)."""
	b = Builder("jib_top_0", 204, smooth_angle=0.5)
	P = solid(W)
	b.add(soft(-4.2, 2.2, -1.7, 1.7, 6.8, 9.6, 0.15), "paint", ao(W, 6.8, 9.6, 0.85))
	b.add(bx(-4.3, 2.3, -1.8, 1.8, 9.58, 9.75), "metal", solid(ZINC))
	b.add(soft(-5.6, -4.1, -1.6, 1.6, 6.9, 9.0, 0.12), "plain", solid(DARK))
	b.add(soft(2.0, 3.7, 0.3, 1.8, 7.0, 9.3, 0.12), "paint2", solid(W))
	b.add(bx(3.6, 3.76, 0.42, 1.68, 7.6, 9.0), "glass", solid(GLASS))
	b.add(bx(2.3, 3.5, 0.24, 0.36, 7.7, 9.0), "glass", solid(GLASS))
	b.add(bx(2.3, 3.5, 1.74, 1.86, 7.7, 9.0), "glass", solid(GLASS))
	for x in (-3.4, -2.2, -1.0):
		for y in (-1.73, 1.73):
			b.add(bx(x - 0.4, x + 0.4, y - 0.03, y + 0.03, 7.8, 8.6), "glass", solid(GLASS))
	lattice(b, (1.8, -0.6, 8.6), (15.0, 0, 19.0), 1.5, 0.11, "paint", P, 11, taper=0.35)
	# Chevalet et câbles de relevage.
	for y in (-0.9, 0.9):
		b.add(tube((-0.5, y, 9.6), (-1.8, y * 0.4, 14.5), 0.16, 5), "paint", P)
		b.add(tube((-3.8, y, 9.6), (-1.8, y * 0.4, 14.5), 0.12, 5), "paint", P)
		b.add(tube((-1.8, y * 0.4, 14.5), (14.6, y * 0.2, 19.2), 0.035, 3), "metal", solid(DARK))
	bm = cyl(0.42, 0.42, 0.3, -0.15, 12)
	bm.transform(Matrix.Translation((15.0, 0, 19.0)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "metal", solid(IRON))
	b.add(soft(14.85, 15.15, -0.14, 0.14, 19.5, 19.8, 0.04), "lamp", solid(lin("#ff5a48")))
	return b.finish()


def hook():
	"""Moufle et fourche à palettes de la grue à flèche. Origine : le dessous de la palette tenue."""
	b = Builder("jib_hook_0", 205, smooth_angle=0.5)
	b.add(soft(-0.22, 0.22, -0.14, 0.14, 2.9, 3.4, 0.06), "plain", solid(YELLOW))
	b.add(tube((0, 0, 2.9), (0, 0, 2.55), 0.05, 5), "metal", solid(DARK))
	for x in (-0.75, 0.75):
		for y in (-0.55, 0.55):
			b.add(tube((0, 0, 2.6), (x, y, 0.05), 0.02, 3), "metal", solid(DARK))
	for x in (-0.75, 0.75):
		b.add(bx(x - 0.05, x + 0.05, -0.6, 0.6, -0.02, 0.06), "metal", solid(IRON))
	return b.finish()


# ———————————————————————— Conteneurs, palettes ————————————————————————

def container(name="container_20", L=6.06):
	"""Conteneur de jouet : grosses nervures arrondies, cadre épais plus clair, toit nervuré, portes à un bout (+x)."""
	b = Builder(name, 210, smooth_angle=0.7)
	hw, h = 1.22, 2.59
	col = ao(W, 0, h, 0.74)
	n = 11
	for s in (-1, 1):
		bm = bmesh.new()
		row = []
		for k in range(n * 4 + 1):
			x = -L / 2 + 0.16 + (L - 0.32) * k / (n * 4)
			inn = 0.05 - 0.05 * math.cos(k * math.tau / 4)
			row.append((bm.verts.new((x, s * (hw - 0.05 - inn), 0.2)), bm.verts.new((x, s * (hw - 0.05 - inn), h - 0.16))))
		for k in range(n * 4):
			f = [row[k][0], row[k + 1][0], row[k + 1][1], row[k][1]]
			bm.faces.new(f if s < 0 else f[::-1])
		b.add(bm, "paint", col)
	# Toit : ondulé en travers, dans son cadre.
	bm = bmesh.new()
	row = []
	for k in range(n * 4 + 1):
		x = -L / 2 + 0.16 + (L - 0.32) * k / (n * 4)
		z = h - 0.09 + 0.03 * math.cos(k * math.tau / 4)
		row.append((bm.verts.new((x, -hw + 0.12, z)), bm.verts.new((x, hw - 0.12, z))))
	for k in range(n * 4):
		bm.faces.new([row[k][0], row[k + 1][0], row[k + 1][1], row[k][1]])
	b.add(bm, "paint", solid(scale_col(W, 0.97)))
	for x in (-L / 2 + 0.1, L / 2 - 0.1):
		b.add(bx(x - 0.03, x + 0.03, -hw + 0.1, hw - 0.1, 0.1, h - 0.06), "paint", col)
	# Cadre épais aux arêtes rondes, un ton plus clair ; coins de fonte crème.
	frame = ao(scale_col(W, 1.12), 0, h, 0.8)
	for x in (-L / 2 + 0.1, L / 2 - 0.1):
		for y in (-hw + 0.1, hw - 0.1):
			b.add(soft(x - 0.1, x + 0.1, y - 0.1, y + 0.1, 0.02, h - 0.02, 0.035), "paint", frame)
			for z in (0.0, h - 0.17):
				b.add(soft(x - 0.125, x + 0.125, y - 0.125, y + 0.125, z, z + 0.18, 0.035), "plain", solid(lin("#efe0c0")))
		for z in (0.02, h - 0.17):
			b.add(bx(x - 0.08, x + 0.08, -hw + 0.1, hw - 0.1, z, z + 0.15), "paint", frame)
	for y in (-hw + 0.09, hw - 0.09):
		b.add(soft(-L / 2 + 0.1, L / 2 - 0.1, y - 0.09, y + 0.09, 0.02, 0.22, 0.03), "paint", ao(scale_col(W, 0.95), 0, h, 0.8))
		b.add(soft(-L / 2 + 0.1, L / 2 - 0.1, y - 0.09, y + 0.09, h - 0.19, h, 0.03), "paint", solid(scale_col(W, 1.12)))
	b.add(bx(L / 2 - 0.07, L / 2 - 0.03, -0.025, 0.025, 0.15, h - 0.12), "plain", solid(DARK))
	for y in (-0.8, -0.3, 0.3, 0.8):
		b.add(tube((L / 2 + 0.0, y, 0.16), (L / 2 + 0.0, y, h - 0.14), 0.035, 5), "metal", solid(lin("#efe0c0")))
	return b.finish()


def marks():
	"""Grandes marques peintes en crème sur les conteneurs (plaques minces, face vers -y, 1,5 m, centrées)."""
	def disc(b, r, x=0.0, z=0.0, col=None, y=0.0, seg=18, sx=1.0):
		pts = [(x + math.cos(k * math.tau / seg) * r * sx, z + math.sin(k * math.tau / seg) * r) for k in range(seg)]
		b.add(plate(pts, 0.03, Matrix.Translation((0, y, 0)), 0.0), "paint" if col is None else "plain", solid(W if col is None else lin(col)))

	def shape(b, pts, col=None, y=0.0):
		b.add(plate(pts, 0.03, Matrix.Translation((0, y, 0)), 0.0), "paint" if col is None else "plain", solid(W if col is None else lin(col)))
	# 0 : le bonbon de Port-Mirabelle. 1 : une sardine. 2 : une ancre. 3 : un soleil. 4 : une vague. 5 : une mirabelle.
	b = Builder("cargo_mark_0", 300, smooth_angle=0.3)
	disc(b, 0.42)
	for s in (-1, 1):
		shape(b, [(s * 0.38, 0.0), (s * 0.86, 0.34), (s * 0.76, 0.0), (s * 0.86, -0.34)][::s])
	b.finish()
	b = Builder("cargo_mark_1", 301, smooth_angle=0.3)
	disc(b, 0.34, -0.12, 0.0, sx=1.9)
	shape(b, [(0.42, 0.0), (0.9, 0.36), (0.78, 0.0), (0.9, -0.36)])
	b.finish()
	b = Builder("cargo_mark_2", 302, smooth_angle=0.3)
	shape(b, [(-0.09, -0.62), (0.09, -0.62), (0.09, 0.42), (-0.09, 0.42)])
	shape(b, [(-0.36, 0.2), (0.36, 0.2), (0.36, 0.36), (-0.36, 0.36)])
	b.add(ring(0.17, 0.07, 12, Matrix.Translation((0, 0, 0.6)) @ Matrix.Diagonal((1, 0.25, 1, 1)), sides=4), "paint", solid(W))
	b.add(ring(0.55, 0.09, 12, Matrix.Translation((0, 0, -0.1)) @ Matrix.Diagonal((1, 0.2, 1, 1)), arc=math.pi, start=math.pi, sides=4), "paint", solid(W))
	for s in (-1, 1):
		shape(b, [(s * 0.34, -0.12), (s * 0.76, -0.12), (s * 0.58, 0.2)][::s])
	b.finish()
	b = Builder("cargo_mark_3", 303, smooth_angle=0.3)
	disc(b, 0.36)
	for k in range(8):
		a = k * math.tau / 8
		u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
		shape(b, [(u[0] * 0.46 + v[0] * 0.13, u[1] * 0.46 + v[1] * 0.13), (u[0] * 0.46 - v[0] * 0.13, u[1] * 0.46 - v[1] * 0.13), (u[0] * 0.78, u[1] * 0.78)][::-1])
	b.finish()
	b = Builder("cargo_mark_4", 304, smooth_angle=0.3)
	for lv in range(3):
		z0 = 0.42 - lv * 0.42
		top = [(-0.9 + k * 0.1, z0 + 0.11 * math.sin(k * 1.05 + lv)) for k in range(19)]
		for k in range(18):
			(xa, za), (xc, zc) = top[k], top[k + 1]
			shape(b, [(xa, za - 0.2), (xc, zc - 0.2), (xc, zc), (xa, za)])
	b.finish()
	b = Builder("cargo_mark_5", 305, smooth_angle=0.3)
	disc(b, 0.44, 0.0, -0.12)
	shape(b, [(-0.02, 0.3), (0.08, 0.3), (0.16, 0.62), (0.06, 0.64)])
	shape(b, [(0.12, 0.46), (0.34, 0.36), (0.62, 0.5), (0.42, 0.68), (0.2, 0.62)])
	b.finish()


def deck(b, k=1.0):
	"""La palette elle-même (1,2 × 1 m)."""
	c = scale_col(WOOD, k)
	for y in (-0.42, -0.14, 0.14, 0.42):
		b.add(bx(-0.6, 0.6, y - 0.1, y + 0.1, 0.11, 0.145), "wood", solid(c))
	for y in (-0.42, 0.0, 0.42):
		b.add(bx(-0.6, 0.6, y - 0.06, y + 0.06, 0.0, 0.11), "wood", solid(scale_col(c, 0.7)))


def pallet_empty():
	b = Builder("pallet_empty", 220, smooth_angle=0.6)
	for k in range(5):
		c = scale_col(WOOD, 0.85 + 0.06 * (k % 3))
		z = k * 0.15
		dx = 0.02 * math.sin(k * 2.3)
		for y in (-0.42, -0.14, 0.14, 0.42):
			b.add(bx(-0.6 + dx, 0.6 + dx, y - 0.1, y + 0.1, z + 0.11, z + 0.145), "wood", solid(c))
		for y in (-0.42, 0.0, 0.42):
			b.add(bx(-0.6 + dx, 0.6 + dx, y - 0.06, y + 0.06, z, z + 0.11), "wood", solid(scale_col(c, 0.7)))
	return b.finish()


def pallet_boxes():
	b = Builder("pallet_boxes", 221, smooth_angle=0.6)
	deck(b)
	rng = random.Random(4)
	for lv in range(3):
		for i in range(3):
			for j in range(2):
				x, y = -0.38 + i * 0.38, -0.24 + j * 0.48
				z = 0.15 + lv * 0.36
				c = scale_col(lin(rng.choice(["#c99a63", "#bf8d55", "#d3a874"])), rng.uniform(0.92, 1.05))
				b.add(bx(x - 0.18, x + 0.18, y - 0.23, y + 0.23, z, z + 0.345), "plain", ao(c, z, z + 0.34, 0.85))
				b.add(bx(x - 0.182, x + 0.182, y - 0.03, y + 0.03, z + 0.33, z + 0.35), "plain", solid(lin("#e9d9b4")))
	return b.finish()


def pallet_sacks():
	b = Builder("pallet_sacks", 222, smooth_angle=0.9)
	deck(b)
	for lv in range(4):
		for i in range(2):
			for j in range(3):
				x, y = -0.29 + i * 0.58, -0.32 + j * 0.32
				if lv % 2:
					x, y = -0.4 + j * 0.4, -0.25 + i * 0.5
				z = 0.15 + lv * 0.23
				hx, hy = (0.29, 0.17) if lv % 2 == 0 else (0.2, 0.26)
				bm = soft(x - hx, x + hx, y - hy, y + hy, z, z + 0.25, 0.08)
				b.add(bm, "plain", ao(lin(["#e8dcc0", "#dccba8"][(i + j + lv) % 2]), z, z + 0.24, 0.72))
	return b.finish()


def pallet_barrels():
	b = Builder("pallet_barrels", 223, smooth_angle=0.7)
	deck(b)
	for i in range(2):
		for j in range(2):
			x, y = -0.29 + i * 0.58, -0.25 + j * 0.5
			col = lin(["#2f6f9e", "#2f6f9e", "#c9502f", "#2f6f9e"][i * 2 + j])
			b.add(cyl(0.26, 0.26, 0.88, 0.15, 12, x, y), "plain", ao(col, 0.15, 1.0, 0.75))
			for z in (0.42, 0.72):
				b.add(cyl(0.275, 0.275, 0.035, z, 12, x, y), "plain", solid(scale_col(col, 0.85)))
			b.add(cyl(0.22, 0.22, 0.012, 1.025, 10, x, y), "plain", solid(scale_col(col, 0.7)))
	return b.finish()


def pallet_fruit():
	"""Cageots d'oranges et de citrons."""
	b = Builder("pallet_fruit", 224, smooth_angle=0.9)
	deck(b)
	rng = random.Random(9)
	for lv in range(3):
		for i in range(2):
			for j in range(2):
				x, y = -0.3 + i * 0.6, -0.25 + j * 0.5
				z = 0.15 + lv * 0.3
				b.add(bx(x - 0.28, x + 0.28, y - 0.23, y + 0.23, z, z + 0.05), "wood", solid(WOOD))
				for s in (-1, 1):
					for q in (0.06, 0.16):
						b.add(bx(x - 0.28, x + 0.28, y + s * 0.225 - 0.012, y + s * 0.225 + 0.012, z + q, z + q + 0.07), "wood", solid(WOOD))
						b.add(bx(x + s * 0.275 - 0.012, x + s * 0.275 + 0.012, y - 0.23, y + 0.23, z + q, z + q + 0.07), "wood", solid(scale_col(WOOD, 0.9)))
				fruit = lin(["#f08a24", "#f2c832", "#e2452f"][(i + j * 2 + lv) % 3])
				if lv == 2:
					for k in range(12):
						bm = bmesh.new()
						bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.075)
						bm.transform(Matrix.Translation((x - 0.2 + (k % 4) * 0.135, y - 0.14 + (k // 4) * 0.14, z + 0.24 + rng.uniform(0, 0.03))))
						b.add(bm, "plain", solid(scale_col(fruit, rng.uniform(0.9, 1.1))))
				else:
					b.add(bx(x - 0.26, x + 0.26, y - 0.21, y + 0.21, z + 0.1, z + 0.2), "plain", solid(scale_col(fruit, 0.85)))
	return b.finish()


# ———————————————————————— Navires ————————————————————————

def hull(b, L, BW, deck_z, sheer, bottom, stern_w=0.78):
	"""Coque : étrave effilée (+x), arrière large, bas rouge, bande blanche, pavois."""
	N = 34

	def half(t):
		# t de -1 (arrière) à 1 (étrave)
		if t < -0.75:
			return BW / 2 * (stern_w + (1 - stern_w) * math.sin((t + 1) / 0.25 * math.pi / 2))
		if t > 0.5:
			return BW / 2 * max(0.012, 1 - ((t - 0.5) / 0.5) ** 2.3)
		return BW / 2

	def top(t):
		return deck_z + sheer * max(0.0, (t - 0.45) / 0.55) ** 1.6

	def ring(t):
		w, z1 = half(t), top(t)
		rake = 1.0 + (0.05 if t > 0.98 else 0.0)
		flare = 1.0 - 0.45 * max(0.0, (t - 0.55) / 0.45)
		return w, z1, rake, flare
	rows = []
	levels = [bottom, 0.35, 0.36, 0.62, 0.63, 0.88, 1.0]
	mats = ["low", "low", "line", "paint", "paint", "paint"]
	for i in range(N + 1):
		t = -1 + 2 * i / N
		w, z1, rake, flare = ring(t)
		row = []
		zs = [bottom, 0.45, 0.62, deck_z * 0.55, z1 - 0.95, z1]
		for z in zs:
			k = (z - bottom) / (z1 - bottom)
			ww = w * (flare + (1 - flare) * k)
			x = t * L / 2 + (max(0.0, t - 0.9) / 0.1) * (k - 0.4) * L * 0.045
			row.append((x, ww, z))
		rows.append(row)
	bands = [("plain", lin("#a33b2e")), ("plain", WHITE), ("paint", scale_col(W, 0.86)), ("paint", W), ("paint", W)]
	for q in range(5):
		for s in (-1, 1):
			bm = bmesh.new()
			vs = [[bm.verts.new((r[q][0], s * r[q][1], r[q][2])), bm.verts.new((r[q + 1][0], s * r[q + 1][1], r[q + 1][2]))] for r in rows]
			for i in range(N):
				f = [vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]]
				bm.faces.new(f if s < 0 else f[::-1])
			b.add(bm, bands[q][0], solid(bands[q][1]))
	# Tableau arrière.
	bm = bmesh.new()
	r = rows[0]
	pts = [(r[k][0], -r[k][1], r[k][2]) for k in range(6)] + [(r[k][0], r[k][1], r[k][2]) for k in range(5, -1, -1)]
	bm.faces.new([bm.verts.new(p) for p in pts][::-1])
	b.add(bm, "paint", solid(scale_col(W, 0.9)))
	# Intérieur du pavois et pont.
	bm = bmesh.new()
	left, right = [], []
	for i in range(N + 1):
		x, ww, z = rows[i][5]
		zd = z - 0.95
		left.append((bm.verts.new((x, -ww * 0.985, zd)), bm.verts.new((x, -ww * 0.985, z))))
		right.append((bm.verts.new((x, ww * 0.985, zd)), bm.verts.new((x, ww * 0.985, z))))
	for i in range(N):
		bm.faces.new((left[i][0], left[i][1], left[i + 1][1], left[i + 1][0]))
		bm.faces.new((right[i][0], right[i + 1][0], right[i + 1][1], right[i][1]))
	b.add(bm, "paint", solid(scale_col(W, 0.62)))
	bm = bmesh.new()
	lo, ro = [], []
	for i in range(N + 1):
		x, ww, z = rows[i][5]
		lo.append(bm.verts.new((x, -ww * 0.985, z - 0.95)))
		ro.append(bm.verts.new((x, ww * 0.985, z - 0.95)))
	for i in range(N):
		bm.faces.new((lo[i], lo[i + 1], ro[i + 1], ro[i]))
	b.add(bm, "plain", solid(lin("#8a5a48")))
	# Lisse blanche au ras du pavois.
	for i in range(N):
		for s in (-1, 1):
			p, q = rows[i][5], rows[i + 1][5]
			b.add(tube((p[0], s * p[1], p[2]), (q[0], s * q[1], q[2]), 0.09, 4), "plain", solid(WHITE))
	return half, top


def windows(b, x0, x1, y0, y1, z, h, step, faces="nsew"):
	"""Rangée de hublots carrés sur les quatre faces d'un bloc."""
	n = max(1, int((x1 - x0) / step))
	for k in range(n):
		x = x0 + (x1 - x0) * (k + 0.5) / n
		for y in (y0, y1):
			b.add(bx(x - step * 0.28, x + step * 0.28, y - 0.03, y + 0.03, z, z + h), "glass", solid(GLASS))
	m = max(1, int((y1 - y0) / step))
	for k in range(m):
		y = y0 + (y1 - y0) * (k + 0.5) / m
		for x in (x0, x1):
			b.add(bx(x - 0.03, x + 0.03, y - step * 0.28, y + step * 0.28, z, z + h), "glass", solid(GLASS))


def rails(b, x0, x1, y0, y1, z):
	for (ax, ay, cx, cy) in ((x0, y0, x1, y0), (x0, y1, x1, y1), (x0, y0, x0, y1), (x1, y0, x1, y1)):
		for h in (0.5, 1.0):
			b.add(tube((ax, ay, z + h), (cx, cy, z + h), 0.03, 3), "plain", solid(WHITE))
		L = math.hypot(cx - ax, cy - ay)
		n = max(1, int(L / 1.6))
		for k in range(n + 1):
			b.add(tube((ax + (cx - ax) * k / n, ay + (cy - ay) * k / n, z), (ax + (cx - ax) * k / n, ay + (cy - ay) * k / n, z + 1.0), 0.03, 3), "plain", solid(WHITE))


def castle(b, x0, x1, bw, z, floors, funnel_x):
	"""Château : étages blancs qui rétrécissent, passerelle vitrée, cheminée, mât, canots."""
	for f in range(floors):
		w = bw - f * 0.5
		xa, xb = x0 + f * 0.35, x1 - f * 0.25
		b.add(soft(xa, xb, -w / 2, w / 2, z, z + 2.45, 0.08), "plain", ao(WHITE, z, z + 2.4, 0.86))
		b.add(bx(xa - 0.5, xb + 0.5, -w / 2 - 0.5, w / 2 + 0.5, z + 2.42, z + 2.54), "plain", solid(lin("#d5d8d6")))
		windows(b, xa, xb, -w / 2, w / 2, z + 1.05, 0.75, 1.5)
		rails(b, xa - 0.45, xb + 0.45, -w / 2 - 0.45, w / 2 + 0.45, z + 2.54)
		z += 2.54
	# Passerelle, plus large que tout le reste.
	xa, xb = x0 + floors * 0.35 + 0.6, x1 - floors * 0.25
	b.add(soft(xa, xb, -bw / 2 - 0.3, bw / 2 + 0.3, z, z + 2.5, 0.1), "plain", ao(WHITE, z, z + 2.4, 0.86))
	b.add(bx(xb - 0.1, xb + 0.08, -bw / 2 - 0.1, bw / 2 + 0.1, z + 1.0, z + 1.95), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(bx(xa + 0.6, xb + 0.02, s * (bw / 2 + 0.3) - 0.05, s * (bw / 2 + 0.3) + 0.05, z + 1.0, z + 1.95), "glass", solid(GLASS))
	b.add(bx(xa - 0.2, xb + 0.35, -bw / 2 - 0.55, bw / 2 + 0.55, z + 2.46, z + 2.62), "plain", solid(lin("#d5d8d6")))
	zt = z + 2.6
	xm = (xa + xb) / 2
	b.add(tube((xm, 0, zt), (xm, 0, zt + 3.4), 0.12, 6), "plain", solid(WHITE))
	b.add(tube((xm, -1.4, zt + 2.3), (xm, 1.4, zt + 2.3), 0.05, 4), "plain", solid(WHITE))
	b.add(bx(xm - 0.1, xm + 0.1, -0.9, 0.9, zt + 1.4, zt + 1.6), "plain", solid(WHITE))
	b.add(soft(xm - 0.12, xm + 0.12, -0.12, 0.12, zt + 3.4, zt + 3.65, 0.04), "lamp", solid(lin("#fff3cf")))
	# Cheminée à la couleur de la compagnie.
	b.add(soft(funnel_x - 1.0, funnel_x + 1.0, -0.9, 0.9, z - 2.0, z + 2.4, 0.3), "paint2", solid(W))
	b.add(bx(funnel_x - 1.02, funnel_x + 1.02, -0.92, 0.92, z + 1.0, z + 1.6), "plain", solid(WHITE))
	b.add(soft(funnel_x - 0.8, funnel_x + 0.8, -0.7, 0.7, z + 2.35, z + 2.7, 0.1), "plain", solid(DARK))
	return z


def lifeboat(b, x, y, z):
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=7, radius=1.0)
	bm.transform(Matrix.Translation((x, y, z)) @ Matrix.Diagonal((2.1, 0.75, 0.75, 1)))
	b.add(bm, "plain", ao(ORANGE, z - 0.7, z + 0.7, 0.7))
	for dx in (-1.2, 1.2):
		b.add(tube((x + dx, y * 0.86, z - 1.0), (x + dx, y * 1.04, z + 1.1), 0.07, 4), "plain", solid(WHITE))


def cargo_ship():
	"""Porte-conteneurs de 84 m, étrave en +x, ligne de flottaison à z = 0, pont à 3,2 m.
	Les conteneurs du pont sont posés par le jeu (x de -18 à 28)."""
	b = Builder("cargo_ship_0", 230, smooth_angle=0.5)
	half, top = hull(b, 84, 13.4, 4.2, 2.4, -1.2)
	# Panneaux de cale.
	for k in range(4):
		x = -14 + k * 13.0
		b.add(soft(x - 5.9, x + 5.9, -5.1, 5.1, 3.2, 3.75, 0.08), "plain", ao(lin("#7d8a8c"), 3.2, 3.8, 0.7))
		for y in (-5.3, 5.3):
			for dx in (-6.2, 6.2):
				b.add(bx(x + dx - 0.12, x + dx + 0.12, y - 0.2, y + 0.2, 3.2, 5.2), "plain", solid(lin("#c9502f")))
	castle(b, -37.5, -27.0, 11.0, 3.25, 2, -38.4 + 1.6)
	lifeboat(b, -31, -5.9, 7.4)
	lifeboat(b, -31, 5.9, 7.4)
	# Gaillard d'avant : guindeau, mât, bittes.
	b.add(soft(35.0, 36.8, -1.1, 1.1, 4.9, 5.9, 0.15), "plain", solid(lin("#5b7f6a")))
	b.add(tube((33.4, 0, 4.2), (33.4, 0, 11.2), 0.16, 6), "plain", solid(WHITE))
	b.add(tube((33.4, 0, 9.0), (30.8, 0, 4.3), 0.06, 4), "plain", solid(WHITE))
	b.add(soft(33.25, 33.55, -0.15, 0.15, 11.2, 11.5, 0.04), "lamp", solid(lin("#fff3cf")))
	for s in (-1, 1):
		b.add(tube((40.6, s * 1.6, 3.6), (40.9, s * 1.9, 2.6), 0.18, 5), "plain", solid(DARK))
	return b.finish()


def coaster():
	"""Caboteur de 48 m : cale ouverte au milieu, château à l'arrière."""
	b = Builder("coaster_0", 231, smooth_angle=0.5)
	hull(b, 48, 9.6, 3.6, 1.8, -1.0)
	z0 = 2.65
	b.add(bx(-9.5, 13.5, -3.6, 3.6, z0, z0 + 0.04), "plain", solid(lin("#3a3230")))
	for y in (-3.7, 3.7):
		b.add(bx(-9.8, 13.8, y - 0.16, y + 0.16, z0, z0 + 1.0), "plain", ao(lin("#c9502f"), z0, z0 + 1.0, 0.7))
	for x in (-9.7, 13.7):
		b.add(bx(x - 0.16, x + 0.16, -3.7, 3.7, z0, z0 + 1.0), "plain", ao(lin("#c9502f"), z0, z0 + 1.0, 0.7))
	# Panneaux de cale repoussés vers l'avant, en accordéon.
	for k in range(4):
		b.add(bx(11.0 + k * 0.6, 11.2 + k * 0.6, -3.5, 3.5, z0 + 0.9, z0 + 2.6), "plain", solid(lin("#7d8a8c")))
	castle(b, -21.5, -12.5, 7.8, z0, 1, -20.2)
	lifeboat(b, -16.5, -4.3, 6.4)
	b.add(soft(18.2, 19.6, -0.9, 0.9, 3.4, 4.3, 0.12), "plain", solid(lin("#5b7f6a")))
	b.add(tube((16.6, 0, 2.7), (16.6, 0, 8.6), 0.13, 6), "plain", solid(WHITE))
	b.add(soft(16.45, 16.75, -0.15, 0.15, 8.6, 8.9, 0.04), "lamp", solid(lin("#fff3cf")))
	return b.finish()


def helm(b, x, y, z):
	"""Barre extérieure (étape 40) : pupitre contre la cabine et roue à rayons, vers l'arrière. (x, y, z) : moyeu, le pont
	est 1,08 m plus bas. On barre debout sur le pont : rien au-dessus de la tête."""
	b.add(soft(x + 0.08, x + 0.36, y - 0.3, y + 0.3, z - 1.08, z + 0.12, 0.05), "plain", ao(lin("#33455f"), z - 1.08, z + 0.12, 0.8))
	b.add(soft(x + 0.05, x + 0.39, y - 0.34, y + 0.34, z + 0.1, z + 0.17, 0.03), "plain", solid(lin("#c9a24a")))
	b.add(tube((x + 0.12, y, z), (x - 0.03, y, z), 0.05, 8), "metal", solid(ZINC))
	n, r, wood = 14, 0.27, lin("#8a4f2a")
	for i in range(n):
		p, q = (math.tau * i / n, math.tau * (i + 1) / n)
		b.add(tube((x, y + r * math.cos(p), z + r * math.sin(p)), (x, y + r * math.cos(q), z + r * math.sin(q)), 0.03, 6), "plain", solid(wood))
	for i in range(6):
		p = math.tau * i / 6
		b.add(tube((x, y, z), (x, y + (r + 0.07) * math.cos(p), z + (r + 0.07) * math.sin(p)), 0.018, 5), "plain", solid(wood))


def trawler():
	"""Chalutier de 15 m : timonerie à l'avant, portique et treuil à l'arrière, filets."""
	b = Builder("trawler_0", 232, smooth_angle=0.5)
	hull(b, 15, 4.8, 1.9, 1.3, -0.6, 0.9)
	z0 = 0.96
	b.add(soft(0.4, 3.9, -1.5, 1.5, z0, z0 + 2.3, 0.1), "plain", ao(WHITE, z0, z0 + 2.3, 0.82))
	b.add(soft(0.9, 3.7, -1.35, 1.35, z0 + 2.3, z0 + 4.2, 0.1), "plain", ao(WHITE, z0 + 2.3, z0 + 4.2, 0.85))
	b.add(bx(3.62, 3.76, -1.2, 1.2, z0 + 3.0, z0 + 3.8), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(bx(1.2, 3.5, s * 1.36 - 0.04, s * 1.36 + 0.04, z0 + 3.0, z0 + 3.8), "glass", solid(GLASS))
	b.add(bx(0.6, 4.0, -1.6, 1.6, z0 + 4.15, z0 + 4.32), "paint2", solid(W))
	b.add(tube((1.4, 0, z0 + 4.3), (1.4, 0, z0 + 7.0), 0.08, 5), "plain", solid(WHITE))
	b.add(tube((1.4, 0, z0 + 6.6), (6.9, 0, 3.1), 0.025, 3), "plain", solid(DARK))
	helm(b, 0.02, 0.45, z0 + 1.08)
	# Portique arrière.
	for s in (-1, 1):
		b.add(tube((-6.6, s * 1.9, z0), (-6.3, s * 1.5, z0 + 3.9), 0.12, 5), "paint2", solid(W))
		b.add(tube((-6.3, s * 1.5, z0 + 3.9), (1.4, 0, z0 + 6.0), 0.025, 3), "plain", solid(DARK))
	b.add(tube((-6.3, -1.6, z0 + 3.9), (-6.3, 1.6, z0 + 3.9), 0.13, 5), "paint2", solid(W))
	bm = cyl(0.55, 0.55, 2.4, -1.2, 14)
	bm.transform(Matrix.Translation((-4.4, 0, z0 + 0.8)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "plain", solid(lin("#2f8a7a")))
	for y in (-1.25, 1.25):
		bm = cyl(0.8, 0.8, 0.08, -0.04, 14)
		bm.transform(Matrix.Translation((-4.4, y, z0 + 0.8)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "metal", solid(ZINC))
	for k, c in enumerate(("#3f7fb0", "#f0b52e", "#3f7fb0")):
		b.add(soft(-2.4 + k * 0.75, -1.75 + k * 0.75, -0.9, -0.3, z0, z0 + 0.4, 0.04), "plain", solid(lin(c)))
	for s in (-1, 1):
		for x in (-4, -1, 2):
			bm = bmesh.new()
			bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.32)
			bm.transform(Matrix.Translation((x, s * 2.55, 0.75)))
			b.add(bm, "plain", solid(ORANGE))
	return b.finish()


def tug():
	"""Remorqueur trapu de 17 m, pneus tout autour."""
	b = Builder("tug_0", 233, smooth_angle=0.5)
	hull(b, 17, 6.2, 2.2, 1.0, -0.8, 0.92)
	z0 = 1.26
	b.add(soft(-2.2, 4.6, -2.0, 2.0, z0, z0 + 2.4, 0.12), "plain", ao(WHITE, z0, z0 + 2.4, 0.84))
	windows(b, -2.2, 4.6, -2.0, 2.0, z0 + 1.1, 0.6, 1.4)
	b.add(soft(0.2, 3.9, -1.6, 1.6, z0 + 2.4, z0 + 4.7, 0.12), "plain", ao(WHITE, z0 + 2.4, z0 + 4.7, 0.86))
	b.add(bx(3.82, 3.98, -1.45, 1.45, z0 + 3.2, z0 + 4.2), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(bx(0.5, 3.7, s * 1.61 - 0.04, s * 1.61 + 0.04, z0 + 3.2, z0 + 4.2), "glass", solid(GLASS))
	b.add(bx(-0.1, 4.2, -1.9, 1.9, z0 + 4.65, z0 + 4.82), "paint2", solid(W))
	helm(b, -2.58, 0.0, z0 + 1.08)
	b.add(cyl(0.6, 0.55, 2.9, z0 + 2.4, 12, -1.1, 0), "paint2", solid(W))
	b.add(cyl(0.62, 0.62, 0.5, z0 + 4.4, 12, -1.1, 0), "plain", solid(DARK))
	b.add(tube((1.6, 0, z0 + 4.8), (1.6, 0, z0 + 7.2), 0.08, 5), "plain", solid(WHITE))
	b.add(soft(-6.0, -4.6, -0.8, 0.8, z0, z0 + 1.0, 0.12), "plain", solid(lin("#5b7f6a")))
	for s in (-1, 1):
		for x in (-6.2, -3.6, -1.0, 1.6, 4.0):
			tyre(b, x, s * (3.12 if x < 4 else 2.95), 1.2, 0.5)
	return b.finish()


def tyre(b, x, y, z, r):
	"""Pneu de défense, à plat contre une coque ou un quai (axe y)."""
	bm = bmesh.new()
	n, m = 12, 5
	grid = []
	for i in range(n):
		a = i * math.tau / n
		row = []
		for j in range(m):
			t = j * math.tau / m
			rr = r * 0.72 + r * 0.28 * math.cos(t)
			row.append(bm.verts.new((x + rr * math.cos(a), y + r * 0.28 * math.sin(t), z + rr * math.sin(a))))
		grid.append(row)
	for i in range(n):
		for j in range(m):
			bm.faces.new((grid[i][j], grid[(i + 1) % n][j], grid[(i + 1) % n][(j + 1) % m], grid[i][(j + 1) % m]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "plain", solid(RUBBER))


# ———————————————————————— Engins ————————————————————————

def forklift():
	"""Chariot élévateur, avant en +x : châssis de 2,6 m (roues du jeu), toit de protection, contrepoids."""
	b = Builder("forklift_body", 240, smooth_angle=0.6)
	b.add(soft(-1.25, 0.95, -0.52, 0.52, 0.32, 0.85, 0.08), "paint", ao(W, 0.3, 0.9, 0.7))
	b.add(soft(-1.32, -0.45, -0.55, 0.55, 0.42, 1.25, 0.16), "paint", ao(W, 0.4, 1.25, 0.8))
	b.add(bx(-1.34, -1.3, -0.4, 0.4, 0.62, 0.72), "plain", solid(DARK))
	for k in range(5):
		b.add(bx(-1.335, -1.3, -0.45 + k * 0.2, -0.35 + k * 0.2, 0.5, 0.58), "plain", solid(YELLOW if k % 2 else DARK))
	b.add(soft(-0.42, 0.15, -0.28, 0.28, 0.85, 1.02, 0.05), "seat", solid(DARK))
	b.add(soft(-0.5, -0.36, -0.28, 0.28, 0.98, 1.5, 0.05), "seat", solid(DARK))
	b.add(soft(0.55, 0.92, -0.5, 0.5, 0.85, 1.12, 0.06), "paint", solid(W))
	b.add(tube((0.72, 0, 1.1), (0.45, 0, 1.38), 0.03, 5), "plain", solid(DARK))
	bm = cyl(0.17, 0.17, 0.035, -0.02, 12)
	bm.transform(Matrix.Translation((0.44, 0, 1.4)) @ Matrix.Rotation(-0.8, 4, "Y"))
	b.add(bm, "plain", solid(DARK))
	for s in (-1, 1):
		b.add(tube((0.85, s * 0.48, 0.9), (0.55, s * 0.46, 2.15), 0.035, 5), "plain", solid(DARK))
		b.add(tube((-0.85, s * 0.48, 1.2), (-0.7, s * 0.46, 2.15), 0.035, 5), "plain", solid(DARK))
	for s in (-1, 1):
		b.add(tube((0.55, s * 0.46, 2.15), (-0.7, s * 0.46, 2.15), 0.035, 5), "plain", solid(DARK))
	for k in range(6):
		x = -0.7 + 1.25 * k / 5
		b.add(tube((x, -0.46, 2.16), (x, 0.46, 2.16), 0.022, 4), "plain", solid(DARK))
	for s in (-1, 1):
		b.add(soft(0.72, 0.86, s * 0.42 - 0.07, s * 0.42 + 0.07, 1.62, 1.76, 0.03), "light_front", solid(W))
		b.add(bx(-1.31, -1.27, s * 0.46 - 0.05, s * 0.46 + 0.05, 1.0, 1.12), "light_rear", solid(W))
	b.add(cyl(0.07, 0.07, 0.12, 2.18, 8, -0.55, 0), "sign", solid(W))
	b.finish()

	b = Builder("forklift_mast", 241, smooth_angle=0.6)
	for s in (-1, 1):
		b.add(bx(1.02, 1.14, s * 0.3 - 0.05, s * 0.3 + 0.05, 0.12, 2.25), "plain", solid(DARK))
		b.add(tube((1.0, s * 0.18, 0.4), (1.0, s * 0.18, 1.9), 0.035, 5), "metal", solid(ZINC))
	for z in (0.4, 1.25, 2.2):
		b.add(bx(1.03, 1.12, -0.32, 0.32, z - 0.04, z + 0.05), "plain", solid(DARK))
	b.finish()

	b = Builder("forklift_forks", 242, smooth_angle=0.6)
	b.add(bx(1.14, 1.2, -0.45, 0.45, 0.12, 0.2), "plain", solid(DARK))
	b.add(bx(1.14, 1.2, -0.45, 0.45, 0.5, 0.58), "plain", solid(DARK))
	for y in (-0.42, -0.14, 0.14, 0.42):
		b.add(bx(1.14, 1.18, y - 0.02, y + 0.02, 0.5, 1.1), "plain", solid(DARK))
	b.add(bx(1.14, 1.18, -0.45, 0.45, 1.06, 1.12), "plain", solid(DARK))
	for s in (-1, 1):
		b.add(bx(1.18, 1.24, s * 0.25 - 0.06, s * 0.25 + 0.06, 0.03, 0.58), "metal", solid(ZINC))
		b.add(bx(1.2, 2.3, s * 0.25 - 0.06, s * 0.25 + 0.06, 0.03, 0.08), "metal", solid(ZINC))
	return b.finish()


def truck():
	"""Camion à quai : tracteur « paint » et semi-remorque bâchée « paint2 », arrière vers -x. 13 m."""
	b = Builder("truck_0", 243, smooth_angle=0.6)

	def wheel(x, y, r=0.5, w=0.34):
		bm = cyl(r, r, w, -w / 2, 14)
		bm.transform(Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "plain", solid(RUBBER))
		bm = cyl(r * 0.5, r * 0.5, w + 0.03, -w / 2 - 0.015, 10)
		bm.transform(Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "metal", solid(ZINC))
	b.add(bx(-1.2, 6.0, -0.45, 0.45, 0.6, 0.85), "plain", solid(DARK))
	b.add(soft(4.0, 6.3, -1.2, 1.2, 0.75, 3.05, 0.2), "paint", ao(W, 0.7, 3.0, 0.8))
	b.add(soft(4.1, 5.7, -1.1, 1.1, 3.0, 3.5, 0.18), "paint", solid(W))
	b.add(bx(6.24, 6.34, -1.02, 1.02, 1.9, 2.8), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(bx(5.1, 6.0, s * 1.2 - 0.03, s * 1.2 + 0.03, 1.9, 2.7), "glass", solid(GLASS))
		b.add(soft(6.2, 6.36, s * 0.85 - 0.16, s * 0.85 + 0.16, 0.95, 1.2, 0.04), "lamp", solid(lin("#fffbe0")))
		b.add(soft(3.7, 3.95, s * 0.95 - 0.1, s * 0.95 + 0.1, 0.9, 3.6, 0.05), "metal", solid(ZINC))
	b.add(soft(6.2, 6.42, -1.2, 1.2, 0.45, 0.85, 0.06), "plain", solid(DARK))
	for k in range(3):
		b.add(bx(6.28, 6.36, -0.6, 0.6, 1.25 + k * 0.17, 1.33 + k * 0.17), "plain", solid(DARK))
	b.add(bx(-6.6, 3.5, -1.25, 1.25, 1.05, 1.3), "plain", solid(IRON))
	b.add(soft(-6.6, 3.5, -1.25, 1.25, 1.3, 3.85, 0.06), "paint2", ao(W, 1.2, 3.9, 0.82))
	for k in range(9):
		x = -6.0 + k * 1.12
		for s in (-1, 1):
			b.add(bx(x - 0.03, x + 0.03, s * 1.265 - 0.012, s * 1.265 + 0.012, 1.3, 3.8), "plain", solid(scale_col(WHITE, 0.8)))
	b.add(bx(-6.64, -6.6, -0.02, 0.02, 1.35, 3.8), "plain", solid(DARK))
	for x in (5.2, 2.4, -3.6, -4.8, -6.0 + 0.1):
		for s in (-1, 1):
			wheel(x, s * 1.02)
	return b.finish()


# ———————————————————————— Terre-plein ————————————————————————

def silo():
	"""Silo à grain de jouet : corps crème bombé par anneaux, deux bandes peintes, chapeau pointu peint, grosse échelle. Rayon 3,4 m, 15 m."""
	b = Builder("silo_0", 250, smooth_angle=0.7)
	n = 26
	body = lin("#f3e6cb")
	for k in range(7):
		z = 1.0 + k * 1.72
		painted = k in (0, 5)
		prof = [(3.28, 0.0), (3.42, 0.2), (3.42, 1.46), (3.28, 1.68)]
		b.add(lathe(prof, n, Matrix.Translation((0, 0, z))), "paint" if painted else "plain", ao(W if painted else body, 0, 12, 0.82))
	b.add(lathe([(3.75, 0.0), (3.75, 0.8), (3.6, 1.0)], n, Matrix()), "plain", ao(lin("#c98a6a"), 0, 1, 0.72))
	# Chapeau : cône peint, bord épais, boule.
	b.add(lathe([(3.2, 12.95), (3.85, 13.0), (3.85, 13.22), (3.55, 13.4), (0.45, 15.3)], n, Matrix()), "paint", ao(W, 12.5, 15, 0.86))
	b.add(lathe([(0.3, 15.2), (0.55, 15.45), (0.55, 15.7), (0.25, 15.95)], 12, Matrix()), "plain", solid(lin("#f3e6cb")))
	# Porte ronde et hublot, face à la mer.
	for r, y, c in ((0.95, -3.5, "#f3e6cb"), (0.76, -3.6, "#7a4a34")):
		b.add(lathe([(r, 0.0), (r, 0.2), (r - 0.06, 0.26)], 18, Matrix.Translation((-1.2, y + 0.22, 1.25)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin(c)))
	cream = lin("#fff4dc")
	for x in (0.95, 1.55):
		b.add(tube((x, -3.46, 0.3), (x, -3.46, 13.2), 0.07, 6), "plain", solid(cream))
	for k in range(24):
		b.add(tube((0.95, -3.46, 0.7 + k * 0.52), (1.55, -3.46, 0.7 + k * 0.52), 0.045, 5), "plain", solid(cream))
	return b.finish()


def big_tank():
	"""Cuve de stockage ronde comme une boîte à gâteaux : rayures peintes, dôme peint, escalier en spirale. Rayon 5,5 m, 7 m."""
	b = Builder("big_tank_0", 251, smooth_angle=0.7)
	n = 36
	b.add(lathe([(5.9, 0.0), (5.9, 0.4), (5.75, 0.55)], n, Matrix()), "plain", ao(lin("#c98a6a"), 0, 0.5, 0.75))
	b.add(cyl(5.5, 5.5, 6.0, 0.5, n), "plain", ao(lin("#fbf0da"), 0, 7, 0.78))
	# Une rayure sur deux, posée sur la cuve.
	for k in range(0, n, 4):
		bm = bmesh.new()
		cols = []
		for i in range(3):
			a = (k + i) * math.tau / n
			cols.append((bm.verts.new((math.cos(a) * 5.54, math.sin(a) * 5.54, 0.55)), bm.verts.new((math.cos(a) * 5.54, math.sin(a) * 5.54, 5.7))))
		for i in range(2):
			bm.faces.new([cols[i][0], cols[i + 1][0], cols[i + 1][1], cols[i][1]])
		b.add(bm, "paint", ao(W, 0, 7, 0.8))
	b.add(lathe([(5.5, 5.6), (5.75, 5.75), (5.75, 6.45), (5.5, 6.6)], n, Matrix()), "plain", solid(lin("#fff4dc")))
	b.add(lathe([(5.5, 6.5), (4.9, 7.0), (3.4, 7.45), (1.0, 7.7)], n, Matrix()), "paint", solid(scale_col(W, 0.98)))
	b.add(lathe([(0.9, 7.6), (0.9, 7.95), (0.6, 8.1)], 14, Matrix()), "plain", solid(lin("#fff4dc")))
	steps = 22
	for k in range(steps):
		a = -1.9 + k * 0.085
		z = 0.6 + k * 5.9 / steps
		p = Vector((math.cos(a) * 5.98, math.sin(a) * 5.98, z))
		bm = bx(-0.42, 0.42, -0.22, 0.22, -0.05, 0.05)
		bm.transform(Matrix.Translation(p) @ Matrix.Rotation(a, 4, "Z"))
		b.add(bm, "plain", solid(lin("#e9c27a")))
		if k % 2 == 0:
			b.add(tube((math.cos(a) * 6.35, math.sin(a) * 6.35, z), (math.cos(a) * 6.35, math.sin(a) * 6.35, z + 1.0), 0.045, 5), "plain", solid(lin("#fff4dc")))
		if k < steps - 1:
			a2, z2 = -1.9 + (k + 1) * 0.085, 0.6 + (k + 1) * 5.9 / steps
			b.add(tube((math.cos(a) * 6.35, math.sin(a) * 6.35, z + 1.0), (math.cos(a2) * 6.35, math.sin(a2) * 6.35, z2 + 1.0), 0.05, 5), "plain", solid(lin("#fff4dc")))
	b.add(tube((0, -6.6, 0.8), (0, -5.5, 0.8), 0.22, 10), "paint", solid(W))
	b.add(tube((0, -6.6, 0.95), (0, -6.6, 0), 0.22, 10), "paint", solid(W))
	return b.finish()


def light_mast():
	"""Mât d'éclairage de terre-plein, 15 m, couronne de projecteurs."""
	b = Builder("light_mast_0", 252, smooth_angle=0.6)
	b.add(cyl(0.7, 0.7, 0.5, 0, 10), "plain", solid(lin("#b9b2a5")))
	b.add(cyl(0.24, 0.12, 14.6, 0.4, 8), "metal", solid(ZINC))
	b.add(cyl(0.95, 0.95, 0.12, 14.7, 12), "metal", solid(IRON))
	for k in range(6):
		a = k * math.tau / 6
		bm = bx(-0.12, 0.2, -0.28, 0.28, -0.22, 0.2)
		bm.transform(Matrix.Translation((math.cos(a) * 1.0, math.sin(a) * 1.0, 14.6)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(0.5, 4, "Y"))
		b.add(bm, "plain", solid(DARK))
		bm = bx(0.2, 0.24, -0.24, 0.24, -0.18, 0.16)
		bm.transform(Matrix.Translation((math.cos(a) * 1.0, math.sin(a) * 1.0, 14.6)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(0.5, 4, "Y"))
		b.add(bm, "lamp", solid(lin("#fff3cf")))
	return b.finish()


def booth():
	"""Guérite de l'entrée du port : soubassement peint, grandes vitres, chapeau rond à liseré, jardinière."""
	b = Builder("guard_booth_0", 253, smooth_angle=0.7)
	b.add(soft(-1.3, 1.3, -1.0, 1.0, 0, 1.1, 0.1), "paint", ao(W, 0, 1.1, 0.75))
	b.add(soft(-1.36, 1.36, -1.06, 1.06, 1.04, 1.18, 0.05), "plain", solid(lin("#fff4dc")))
	for x in (-1.2, 1.2):
		for y in (-0.9, 0.9):
			b.add(soft(x - 0.1, x + 0.1, y - 0.1, y + 0.1, 1.1, 2.5, 0.03), "plain", solid(lin("#fff4dc")))
	b.add(bx(-1.15, 1.15, -0.92, -0.86, 1.1, 2.5), "glass", solid(lin("#8fc3cf")))
	b.add(bx(-1.15, 1.15, 0.86, 0.92, 1.1, 2.5), "plain", solid(lin("#fff4dc")))
	for x in (-1.18, 1.18):
		b.add(bx(x - 0.03, x + 0.03, -0.86, 0.86, 1.1, 2.5), "glass", solid(lin("#8fc3cf")))
	b.add(soft(-1.75, 1.75, -1.5, 1.35, 2.46, 2.68, 0.08), "plain", solid(lin("#fff4dc")))
	b.add(soft(-1.55, 1.55, -1.3, 1.15, 2.62, 2.92, 0.13), "paint2", solid(W))
	b.add(soft(-0.2, 0.2, -1.45, -1.3, 2.34, 2.47, 0.03), "lamp", solid(lin("#fff3cf")))
	# Jardinière sous la vitre.
	b.add(soft(-0.9, 0.9, -1.3, -1.0, 0.62, 0.9, 0.04), "wood", solid(lin("#a5653a")))
	rng = random.Random(6)
	for k in range(8):
		x = -0.76 + k * 0.215
		b.add(blob(0.15, 0, T3(x, -1.15, 0.95), rng, 0.1), "leaves", solid(lin("#3f9a52")))
		b.add(blob(0.075, 0, T3(x + 0.05, -1.24, 1.05), rng, 0.05), "flower", solid(lin(["#e8513f", "#ffd15a", "#fff4dc"][k % 3])))
	return b.finish()


def barrier():
	"""Barrière levante, en deux pièces (étape 40) : la borne, avec son feu, et la lisse, couchée vers +x (le jeu la lève).
	Pivot de la lisse à son origine."""
	b = Builder("boom_gate_0", 254, smooth_angle=0.6)
	b.add(soft(-0.25, 0.25, -0.22, 0.22, 0, 1.1, 0.05), "plain", ao(YELLOW, 0, 1.1, 0.7))
	b.add(soft(-0.27, 0.27, -0.24, 0.24, 0, 0.12, 0.03), "plain", solid(lin("#5d5a60")))
	b.add(cyl(0.085, 0.07, 0.1, 1.1, 10), "plain", solid(lin("#5d5a60")))
	b.finish()
	b = Builder("boom_arm_0", 354, smooth_angle=0.6)
	b.add(blob(0.15, 1, T3(0, 0, 0), random.Random(1), 0.0), "plain", solid(lin("#5d5a60")))
	b.add(soft(-0.62, -0.1, -0.075, 0.075, -0.13, 0.13, 0.04), "plain", solid(lin("#5d5a60")))
	for k in range(8):
		b.add(tube((k * 0.55, 0, 0), ((k + 1) * 0.55, 0, 0), 0.07, 8), "plain", solid(lin("#d23a2e") if k % 2 else WHITE))
	b.add(blob(0.075, 1, T3(4.4, 0, 0), random.Random(1), 0.0), "plain", solid(lin("#d23a2e")))
	return b.finish()


def fence():
	"""Clôture du port, panneau de 3 m : muret bas, gros poteaux ronds peints, mailles larges, main courante crème."""
	b = Builder("port_fence_0", 255, smooth_angle=0.7)
	b.add(soft(-1.5, 1.5, -0.17, 0.17, 0, 0.42, 0.06), "plain", ao(lin("#d9a982"), 0, 0.42, 0.75))
	for x in (-1.5, 1.5):
		b.add(tube((x, 0, 0.3), (x, 0, 1.95), 0.085, 8), "paint", solid(W))
		b.add(cyl(0.12, 0.05, 0.14, 1.93, 8, x, 0), "plain", solid(lin("#fff4dc")))
	for z in (0.55, 1.78):
		b.add(tube((-1.5, 0, z), (1.5, 0, z), 0.045, 6), "plain", solid(lin("#fff4dc")))
	for k in range(-2, 7):
		for s in (0, 1):
			x0, x1 = -1.5 + k * 0.5, -1.5 + k * 0.5 + 1.0
			z0, z1 = 0.55, 1.78
			if x0 < -1.5:
				z0 += (z1 - z0) * (-1.5 - x0)
				x0 = -1.5
			if x1 > 1.5:
				z1 -= (z1 - 0.55) * (x1 - 1.5)
				x1 = 1.5
			if x1 - x0 < 0.05:
				continue
			if s:
				b.add(tube((-x0, 0, z0), (-x1, 0, z1), 0.018, 4), "plain", solid(lin("#efe0c0")))
			else:
				b.add(tube((x0, 0, z0), (x1, 0, z1), 0.018, 4), "plain", solid(lin("#efe0c0")))
	return b.finish()


def office():
	"""Bureau du contremaître : cabine ronde sur cales, toit peint, store rayé, fenêtres à croisillons, jardinières."""
	b = Builder("port_office_0", 256, smooth_angle=0.7)
	cream = lin("#fff4dc")
	b.add(soft(-3.0, 3.0, -1.25, 1.25, 0.3, 2.95, 0.12), "paint", ao(W, 0.2, 2.9, 0.8))
	for x in (-2.6, 0, 2.6):
		b.add(soft(x - 0.24, x + 0.24, -1.1, 1.1, 0, 0.34, 0.04), "plain", solid(lin("#c98a6a")))
	b.add(soft(-3.05, 3.05, -1.3, 1.3, 0.3, 0.62, 0.06), "paint2", solid(W))
	b.add(soft(-3.2, 3.2, -1.45, 1.45, 2.86, 3.08, 0.08), "plain", solid(cream))
	b.add(soft(-3.0, 3.0, -1.25, 1.25, 3.0, 3.3, 0.14), "paint2", solid(W))
	b.add(soft(-0.45, 0.6, -1.33, -1.2, 0.35, 2.4, 0.04), "plain", solid(cream))
	b.add(soft(-0.32, 0.47, -1.37, -1.24, 0.42, 2.28, 0.03), "door", solid(lin("#a5533a")))
	b.add(blob(0.05, 0, T3(0.34, -1.4, 1.3), random.Random(1), 0.0), "metal", solid(lin("#e9c27a")))
	rng = random.Random(9)
	for x0, x1 in ((-2.5, -0.9), (1.05, 2.5)):
		b.add(soft(x0 - 0.1, x1 + 0.1, -1.33, -1.22, 1.12, 2.3, 0.03), "plain", solid(cream))
		b.add(bx(x0, x1, -1.35, -1.28, 1.22, 2.2), "glass", solid(lin("#8fc3cf")))
		b.add(bx((x0 + x1) / 2 - 0.035, (x0 + x1) / 2 + 0.035, -1.37, -1.3, 1.2, 2.2), "plain", solid(cream))
		b.add(soft(x0, x1, -1.62, -1.3, 0.86, 1.1, 0.04), "wood", solid(lin("#a5653a")))
		for k in range(6):
			x = x0 + 0.13 + k * (x1 - x0 - 0.26) / 5
			b.add(blob(0.15, 0, T3(x, -1.47, 1.14), rng, 0.1), "leaves", solid(lin("#3f9a52")))
			b.add(blob(0.075, 0, T3(x + 0.04, -1.56, 1.24), rng, 0.05), "flower", solid(lin(["#e8513f", "#ffd15a", "#fff4dc"][k % 3])))
	# Store rayé tout le long.
	for k in range(12):
		x = -3.0 + k * 0.5
		bm = bmesh.new()
		v = [bm.verts.new(q) for q in ((x, -1.25, 2.86), (x + 0.5, -1.25, 2.86), (x + 0.5, -2.05, 2.5), (x, -2.05, 2.5), (x, -2.05, 2.3), (x + 0.25, -2.05, 2.22), (x + 0.5, -2.05, 2.3))]
		bm.faces.new([v[3], v[2], v[1], v[0]])
		bm.faces.new([v[4], v[5], v[6], v[2], v[3]])
		b.add(bm, "paint2" if k % 2 else "plain", solid(W if k % 2 else cream))
	for k in range(2):
		b.add(soft(-0.6, 0.75, -1.65 - k * 0.34, -1.25 - k * 0.34, 0, 0.3 - k * 0.15, 0.03), "wood", solid(lin("#b98a55")))
	return b.finish()


def dock_dress():
	"""Ce qui égaie le port : pneus fleuris, manche à air, lampe d'atelier, caisses de couleur, croc de grue géant."""
	cream = lin("#fff4dc")
	for i, blooms in enumerate((["#e8513f", "#ffd15a"], ["#fff4dc", "#d6496a"])):
		b = Builder("tyre_planter_%d" % i, 310 + i, smooth_angle=0.9)
		rng = random.Random(20 + i)
		b.add(ring(0.52, 0.24, 18, Matrix.Translation((0, 0, 0.24)) @ Matrix.Rotation(math.pi / 2, 4, "X"), sides=8), "paint", ao(W, 0, 0.48, 0.72))
		b.add(cyl(0.45, 0.45, 0.1, 0.24, 12), "bark", solid(lin("#6b4632")))
		for k in range(9):
			a, r = k * 2.4, 0.12 + 0.2 * (k % 3) / 2
			b.add(blob(rng.uniform(0.2, 0.28), 1, T3(math.cos(a) * r, math.sin(a) * r, 0.46 + 0.1 * (k % 2)), rng, 0.18), "leaves", solid(lin(["#3f9a52", "#4fae58", "#2f8548"][k % 3])))
		for k in range(13):
			a, r = k * 2.4 + 0.5, 0.14 + 0.32 * (k % 4) / 3
			b.add(blob(0.085, 0, T3(math.cos(a) * r, math.sin(a) * r, 0.76 - 0.1 * (k % 4) / 3), rng, 0.05), "flower", solid(lin(blooms[k % 2])))
		b.finish()
	b = Builder("wind_sock_0", 312, smooth_angle=0.7)
	b.add(cyl(0.3, 0.22, 0.3, 0, 10), "plain", solid(lin("#c98a6a")))
	b.add(cyl(0.07, 0.05, 6.2, 0.2, 8), "plain", solid(cream))
	b.add(blob(0.12, 1, T3(0, 0, 6.45), random.Random(2), 0.0), "plain", solid(lin("#e9c27a")))
	for k in range(5):
		r0, r1 = 0.42 - k * 0.055, 0.42 - (k + 1) * 0.055
		x0 = 0.2 + k * 0.55
		b.add(cone(r0, r1, 0.55, 12, Matrix.Translation((x0, 0, 6.1 - k * k * 0.045)) @ Matrix.Rotation(math.pi / 2 + 0.05 * k, 4, "Y")), "plain", solid(lin("#e8513f") if k % 2 == 0 else cream))
	b.finish()
	# Lampe émaillée, accrochée à un mur (contre y = 0, face à -y).
	b = Builder("dock_lamp_0", 313, smooth_angle=0.8)
	b.add(tube((0, 0, 0.25), (0, -0.55, 0.42), 0.035, 6), "metal", solid(IRON))
	b.add(tube((0, -0.55, 0.42), (0, -0.55, 0.25), 0.035, 6), "metal", solid(IRON))
	b.add(lathe([(0.09, 0.28), (0.13, 0.2), (0.36, 0.02), (0.4, -0.04)][::-1], 16, Matrix.Translation((0, -0.55, 0))), "paint", solid(W))
	b.add(blob(0.13, 1, T3(0, -0.55, -0.03), random.Random(3), 0.0), "lamp", solid(lin("#ffe6a8")))
	b.finish()
	# Caisses de bois de couleur, empilées.
	b = Builder("dock_crates_0", 314, smooth_angle=0.7)
	for x, y, z, s, c, r in ((-0.55, 0, 0, 0.95, "#d98a4a", 0.05), (0.5, 0.08, 0, 0.85, "#5f9aa8", -0.12), (-0.1, 0.05, 0.95, 0.8, "#e0b04a", 0.2)):
		xf = Matrix.Translation((x, y, z)) @ Matrix.Rotation(r, 4, "Z")
		def put(bm, col):
			bm.transform(xf)
			b.add(bm, "wood", ao(col, z, z + s, 0.8))
		h = s / 2
		put(soft(-h + 0.03, h - 0.03, -h + 0.03, h - 0.03, 0.02, s - 0.02, 0.02), scale_col(lin(c), 0.85))
		for e in (-1, 1):
			for z0 in (0.0, s - 0.14):
				put(soft(-h, h, e * (h - 0.03) - 0.05, e * (h - 0.03) + 0.05, z0, z0 + 0.14, 0.02), lin(c))
				put(soft(e * (h - 0.03) - 0.05, e * (h - 0.03) + 0.05, -h, h, z0, z0 + 0.14, 0.02), lin(c))
			for q in (-1, 1):
				put(soft(e * (h - 0.07) - 0.07, e * (h - 0.07) + 0.07, q * (h - 0.02) - 0.04, q * (h - 0.02) + 0.04, 0, s, 0.02), lin(c))
	b.finish()
	# Croc de grue géant (enseigne des hangars, 1 m, face à -y).
	b = Builder("emblem_hook_0", 315, smooth_angle=0.8)
	b.add(lathe([(0.12, 0.72), (0.2, 0.76), (0.2, 0.96), (0.12, 1.0)], 14, Matrix()), "paint", solid(W))
	b.add(tube((0, 0, 0.5), (0, 0, 0.75), 0.07, 8), "plain", solid(cream))
	b.add(ring(0.24, 0.085, 18, Matrix.Translation((0, 0, 0.27)), arc=math.pi * 1.45, start=-math.pi * 0.95, sides=8), "plain", solid(cream))
	b.finish()


def big_bollard():
	"""Grosse bitte d'amarrage de quai et son cordage."""
	b = Builder("big_bollard_0", 257, smooth_angle=0.8)
	b.add(cyl(0.42, 0.42, 0.1, 0, 14), "plain", solid(DARK))
	b.add(cyl(0.26, 0.22, 0.5, 0.08, 14), "plain", solid(lin("#c9502f")))
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=7, radius=0.36)
	bm.transform(Matrix.Translation((0, 0, 0.64)) @ Matrix.Diagonal((1, 1, 0.45, 1)))
	b.add(bm, "plain", solid(lin("#c9502f")))
	for k in range(2):
		bm = bmesh.new()
		bmesh.ops.create_cone(bm, segments=12, radius1=0.3, radius2=0.3, depth=0.07)
		bm.transform(Matrix.Translation((0, 0, 0.25 + k * 0.09)))
		b.add(bm, "plain", solid(scale_col(ROPE, 0.9 + 0.1 * k)))
	return b.finish()


def rope_coil():
	b = Builder("rope_coil_0", 258, smooth_angle=0.9)
	for k in range(4):
		bm = bmesh.new()
		n, m = 14, 5
		R, r = 0.52 - 0.03 * k, 0.07
		g = [[bm.verts.new(((R + r * math.cos(j * math.tau / m)) * math.cos(i * math.tau / n),
			(R + r * math.cos(j * math.tau / m)) * math.sin(i * math.tau / n), 0.07 + k * 0.12 + r * math.sin(j * math.tau / m))) for j in range(m)] for i in range(n)]
		for i in range(n):
			for j in range(m):
				bm.faces.new((g[i][j], g[(i + 1) % n][j], g[(i + 1) % n][(j + 1) % m], g[i][(j + 1) % m]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		b.add(bm, "plain", solid(scale_col(ROPE, 0.82 + 0.06 * k)))
	return b.finish()


def nets():
	"""Tas de filets de pêche, flotteurs orange, casiers."""
	b = Builder("fishing_nets_0", 259, smooth_angle=0.9)
	rng = random.Random(3)
	for k in range(6):
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
		r = rng.uniform(0.45, 0.75)
		for v in bm.verts:
			v.co *= 1 + rng.uniform(-0.12, 0.12)
		bm.transform(Matrix.Translation((rng.uniform(-0.9, 0.6), rng.uniform(-0.5, 0.5), 0.12)) @ Matrix.Diagonal((r, r * 0.85, r * 0.55, 1)))
		b.add(bm, "plain", ao(lin(["#2f8a7a", "#2f6f9e", "#3f9a86"][k % 3]), 0, 0.5, 0.6))
	for k in range(10):
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.1)
		bm.transform(Matrix.Translation((rng.uniform(-1.2, 0.9), rng.uniform(-0.8, 0.8), 0.3 + rng.uniform(0, 0.15))))
		b.add(bm, "plain", solid(ORANGE))
	for k in range(2):
		x = 1.5 + 0.05 * k
		z = k * 0.42
		b.add(bx(x - 0.42, x + 0.42, -0.3, 0.3, z, z + 0.05), "wood", solid(WOOD))
		for dx in (-0.4, 0, 0.4):
			for dy in (-0.28, 0.28):
				b.add(tube((x + dx, dy, z), (x + dx, dy, z + 0.38), 0.02, 3), "wood", solid(WOOD_DARK))
		for dy in (-0.28, 0.28):
			for q in (0.15, 0.27, 0.38):
				b.add(tube((x - 0.42, dy, z + q), (x + 0.42, dy, z + q), 0.014, 3), "plain", solid(lin("#3f7fb0")))
	return b.finish()


def fish_crates():
	"""Caisses à poisson en plastique, glace et poissons argentés."""
	b = Builder("fish_crates_0", 260, smooth_angle=0.7)
	rng = random.Random(8)
	for k, (x, y, n, c) in enumerate(((-0.55, 0, 4, "#3f7fb0"), (0.2, 0.05, 2, "#f0b52e"), (0.92, -0.05, 3, "#3f7fb0"))):
		for i in range(n):
			z = i * 0.24
			b.add(bx(x - 0.33, x + 0.33, y - 0.24, y + 0.24, z, z + 0.22), "plain", ao(lin(c), z, z + 0.22, 0.8))
		z = n * 0.24
		b.add(bx(x - 0.29, x + 0.29, y - 0.2, y + 0.2, z - 0.05, z + 0.0), "plain", solid(lin("#eaf4f8")))
		for j in range(4):
			bm = bmesh.new()
			bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
			bm.transform(Matrix.Translation((x + rng.uniform(-0.12, 0.12), y - 0.14 + j * 0.09, z + 0.02)) @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Z") @ Matrix.Diagonal((0.18, 0.045, 0.03, 1)))
			b.add(bm, "plain", solid(lin(["#9fb4c0", "#c4d0d4", "#e08a72"][j % 3])))
	return b.finish()


def cable_drum():
	"""Gros touret de câble couché sur la tranche."""
	b = Builder("cable_drum_0", 261, smooth_angle=0.6)
	for y in (-0.42, 0.42):
		bm = cyl(0.9, 0.9, 0.09, -0.045, 20)
		bm.transform(Matrix.Translation((0, y, 0.9)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "wood", solid(WOOD))
	bm = cyl(0.62, 0.62, 0.8, -0.4, 18)
	bm.transform(Matrix.Translation((0, 0, 0.9)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "plain", solid(DARK))
	return b.finish()


def logs():
	"""Grumes empilées entre des ranchers, 6 m."""
	b = Builder("logs_0", 262, smooth_angle=0.7)
	rng = random.Random(2)
	row = 0
	for n in (5, 4, 3):
		for k in range(n):
			y = (k - (n - 1) / 2) * 0.62
			z = 0.32 + row * 0.54
			r = rng.uniform(0.27, 0.31)
			L = 3.0 + rng.uniform(-0.2, 0.1)
			bm = cyl(r, r, L * 2, -L, 10)
			bm.transform(Matrix.Translation((rng.uniform(-0.1, 0.1), y, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
			b.add(bm, "bark", lambda co, n_: lin("#d9ae74") if abs(n_.x) > 0.8 else lin("#8a6242"))
		row += 1
	for x in (-2.0, 2.0):
		for y in (-1.7, 1.7):
			b.add(bx(x - 0.07, x + 0.07, y - 0.07, y + 0.07, 0, 2.0), "metal", solid(IRON))
	return b.finish()


def coils():
	"""Bobines d'acier sur leurs cales."""
	b = Builder("steel_coils_0", 263, smooth_angle=0.6)
	for x, z in ((-1.35, 0.7), (0.0, 0.7), (1.35, 0.7), (-0.68, 1.85), (0.68, 1.85)):
		bm = cyl(0.66, 0.66, 1.3, -0.65, 20)
		bm.transform(Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "metal", solid(lin("#9fb0ba")))
		bm = cyl(0.27, 0.27, 1.32, -0.66, 12)
		bm.transform(Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "plain", solid(DARK))
		bm = cyl(0.675, 0.675, 0.08, -0.04, 20)
		bm.transform(Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
		b.add(bm, "plain", solid(ORANGE))
	for y in (-0.5, 0.5):
		b.add(bx(-2.1, 2.1, y - 0.1, y + 0.1, 0, 0.12), "wood", solid(WOOD_DARK))
	return b.finish()


def bigbags():
	b = Builder("big_bags_0", 264, smooth_angle=0.9)
	for x, y, z in ((-0.55, 0, 0), (0.55, 0.05, 0), (0.0, 0.0, 0.92)):
		b.add(soft(x - 0.48, x + 0.48, y - 0.46, y + 0.46, z, z + 0.95, 0.16), "plain", ao(lin("#efeae0"), z, z + 0.95, 0.7))
		b.add(bx(x - 0.25, x + 0.25, y - 0.475, y - 0.455, z + 0.35, z + 0.65), "plain", solid(lin("#3f7fb0")))
		for s in (-1, 1):
			b.add(tube((x + s * 0.36, y - 0.36, z + 0.88), (x + s * 0.3, y, z + 1.12), 0.025, 3), "plain", solid(lin("#3f7fb0")))
			b.add(tube((x + s * 0.3, y, z + 1.12), (x + s * 0.36, y + 0.36, z + 0.88), 0.025, 3), "plain", solid(lin("#3f7fb0")))
	return b.finish()


def gate_arch():
	"""Portique d'entrée du port : deux pylônes et un grand panneau (le nom est écrit par le jeu). 14 m."""
	b = Builder("port_arch_0", 265, smooth_angle=0.5)
	for x in (-7, 7):
		b.add(soft(x - 0.55, x + 0.55, -0.55, 0.55, 0, 1.0, 0.06), "plain", ao(lin("#cfc4ae"), 0, 1, 0.75))
		lattice(b, (x, 0, 1.0), (x, 0, 6.6), 0.7, 0.06, "paint", solid(W), 6, up=Vector((0, 1, 0)))
	b.add(soft(-7.6, 7.6, -0.22, 0.22, 5.6, 7.2, 0.06), "paint", ao(W, 5.4, 7.2, 0.85))
	b.add(bx(-7.4, 7.4, -0.25, -0.2, 5.75, 7.05), "plain", solid(WHITE))
	for x in (-5, 0, 5):
		b.add(tube((x, 0, 7.2), (x, -0.8, 7.5), 0.03, 4), "plain", solid(DARK))
		b.add(soft(x - 0.25, x + 0.25, -0.95, -0.7, 7.38, 7.55, 0.04), "lamp", solid(lin("#fff3cf")))
	return b.finish()


def quay_tyre():
	"""Pneus de défense accrochés au quai (devant vers la mer), origine en haut du quai."""
	b = Builder("quay_tyres_0", 266, smooth_angle=0.8)
	for x in (-0.6, 0.6):
		tyre(b, x, -0.18, -0.75, 0.52)
		for dx in (-0.2, 0.2):
			b.add(tube((x + dx, -0.05, 0.0), (x + dx * 1.4, -0.18, -0.4), 0.02, 3), "metal", solid(IRON))
	return b.finish()


def buoy():
	b = Builder("buoy_0", 267, smooth_angle=0.7)
	b.add(cyl(0.9, 0.9, 0.7, -0.3, 14), "paint", solid(W))
	b.add(cyl(0.7, 0.2, 2.0, 0.4, 10), "paint", solid(scale_col(W, 0.95)))
	b.add(soft(-0.14, 0.14, -0.14, 0.14, 2.4, 2.75, 0.05), "lamp", solid(lin("#ff5a48")))
	return b.finish()


# ———————————————————————— Tenue des dockers ————————————————————————
# Mêmes repères que figures.py : avant en +x ; hair_* dans le repère de la tête, le reste dans
# celui du corps (sol) ; clipboard et carry_crate se tiennent devant la poitrine.

def docker_gear():
	b = Builder("hair_helmet", 280, smooth_angle=0.9)
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.335)
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.03], context="VERTS")
	bm.transform(Matrix.Translation((-0.01, 0, 0.05)) @ Matrix.Diagonal((1.04, 1.02, 0.92, 1)))
	b.add(bm, "hat", ao(W, 0.05, 0.36, 0.85))
	bm = cyl(0.37, 0.345, 0.035, 0.075, 22)
	bm.transform(Matrix.Translation((0.035, 0, 0)))
	b.add(bm, "hat", solid(scale_col(W, 0.9)))
	b.add(soft(-0.26, 0.24, -0.035, 0.035, 0.33, 0.385, 0.02), "hat", solid(W))
	b.add(soft(-0.31, -0.1, -0.25, 0.25, -0.12, 0.1, 0.08), "hair", solid(W))
	b.finish()

	# Gilet fluo par-dessus le vêtement, deux bandes réfléchissantes.
	b = Builder("vest_0", 281, smooth_angle=0.9)

	def shell(z0, z1, grow, mat, col):
		bm = bmesh.new()
		n, m = 20, 6
		rows = []
		for j in range(m + 1):
			z = z0 + (z1 - z0) * j / m
			t = (z - 0.34) / (0.9 - 0.34)
			r = 0.215 + 0.01 * math.sin(t * math.pi)
			if z > 0.8:
				r *= 1.0 - 0.55 * ((z - 0.8) / 0.12) ** 2
			rows.append([bm.verts.new(((r + grow) * 0.98 * math.cos(i * math.tau / n), (r + grow) * 1.04 * math.sin(i * math.tau / n), z)) for i in range(n)])
		for j in range(m):
			for i in range(n):
				bm.faces.new((rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i]))
		b.add(bm, mat, col)
	shell(0.42, 0.9, 0.022, "vest", ao(W, 0.4, 0.9, 0.85))
	shell(0.5, 0.55, 0.03, "band", solid(W))
	shell(0.63, 0.68, 0.03, "band", solid(W))
	b.finish()

	b = Builder("clipboard_0", 282, smooth_angle=0.6)
	b.add(bx(0.27, 0.29, -0.13, 0.13, 0.56, 0.86), "wood", solid(WOOD_DARK))
	b.add(bx(0.262, 0.272, -0.11, 0.11, 0.58, 0.82), "plain", solid(WHITE))
	b.add(bx(0.255, 0.275, -0.05, 0.05, 0.83, 0.87), "metal", solid(ZINC))
	b.finish()

	b = Builder("carry_crate_0", 283, smooth_angle=0.6)
	b.add(bx(0.24, 0.6, -0.27, 0.27, 0.52, 0.56), "wood", solid(WOOD))
	for y in (-0.26, 0.26):
		for q in (0.57, 0.68):
			b.add(bx(0.24, 0.6, y - 0.012, y + 0.012, q, q + 0.08), "wood", solid(WOOD))
	for x in (0.25, 0.59):
		for q in (0.57, 0.68):
			b.add(bx(x - 0.012, x + 0.012, -0.27, 0.27, q, q + 0.08), "wood", solid(scale_col(WOOD, 0.9)))
	b.add(bx(0.26, 0.58, -0.25, 0.25, 0.56, 0.7), "plain", solid(lin("#c9b98f")))
	b.finish()

	b = Builder("carry_sack_0", 284, smooth_angle=0.9)
	b.add(soft(0.2, 0.5, -0.3, 0.3, 0.55, 0.78, 0.09), "plain", ao(lin("#e8dcc0"), 0.55, 0.78, 0.7))
	return b.finish()


# ———————————————————————— Étape 22 : hangars, camion plateau, vedettes, passerelle, contrebande ————————————————————————

def _wheel(b, x, y, r=0.5, w=0.34):
	bm = cyl(r, r, w, -w / 2, 14)
	bm.transform(Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "plain", solid(RUBBER))
	bm = cyl(r * 0.5, r * 0.5, w + 0.03, -w / 2 - 0.015, 10)
	bm.transform(Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
	b.add(bm, "metal", solid(ZINC))


def truck_flat():
	"""Tracteur et remorque plate à conteneur (plateau à 1,2 m, milieu du conteneur en x = -2). 13 m."""
	b = Builder("truck_flat_0", 290, smooth_angle=0.6)
	b.add(bx(-1.2, 6.0, -0.45, 0.45, 0.6, 0.85), "plain", solid(DARK))
	b.add(soft(4.0, 6.3, -1.2, 1.2, 0.75, 3.05, 0.2), "paint", ao(W, 0.7, 3.0, 0.8))
	b.add(soft(4.1, 5.7, -1.1, 1.1, 3.0, 3.5, 0.18), "paint", solid(W))
	b.add(bx(6.24, 6.34, -1.02, 1.02, 1.9, 2.8), "glass", solid(GLASS))
	for s in (-1, 1):
		b.add(bx(5.1, 6.0, s * 1.2 - 0.03, s * 1.2 + 0.03, 1.9, 2.7), "glass", solid(GLASS))
		b.add(soft(6.2, 6.36, s * 0.85 - 0.16, s * 0.85 + 0.16, 0.95, 1.2, 0.04), "lamp", solid(lin("#fffbe0")))
		b.add(soft(3.7, 3.95, s * 0.95 - 0.1, s * 0.95 + 0.1, 0.9, 3.6, 0.05), "metal", solid(ZINC))
	b.add(soft(6.2, 6.42, -1.2, 1.2, 0.45, 0.85, 0.06), "plain", solid(DARK))
	for k in range(3):
		b.add(bx(6.28, 6.36, -0.6, 0.6, 1.25 + k * 0.17, 1.33 + k * 0.17), "plain", solid(DARK))
	# Châssis : deux longerons, traverses, quatre verrous à conteneur.
	for s in (-1, 1):
		b.add(bx(-6.4, 3.5, s * 0.55 - 0.1, s * 0.55 + 0.1, 0.85, 1.12), "plain", solid(lin("#c9502f")))
	for k in range(6):
		x = -6.2 + k * 1.75
		b.add(bx(x - 0.1, x + 0.1, -1.2, 1.2, 1.02, 1.16), "plain", solid(lin("#a8432a")))
	for x in (-4.95, 0.95):
		for s in (-1, 1):
			b.add(bx(x - 0.12, x + 0.12, s * 1.08 - 0.12, s * 1.08 + 0.12, 1.1, 1.22), "plain", solid(YELLOW))
	b.add(bx(-6.5, -6.4, -1.2, 1.2, 0.6, 0.8), "plain", solid(WHITE))
	for s in (-1, 1):
		b.add(bx(-6.52, -6.46, s * 0.95 - 0.14, s * 0.95 + 0.14, 0.62, 0.78), "lamp", solid(lin("#ff5a48")))
	for x in (5.2, 2.4, -3.6, -4.8, -5.9):
		for s in (-1, 1):
			_wheel(b, x, s * 1.02)
	return b.finish()


def rack(name, seed):
	"""Rayonnage à palettes : 3 m de long (x), 1,1 m de profondeur, trois niveaux garnis."""
	b = Builder(name, seed, smooth_angle=0.6)
	rng = random.Random(seed)
	blue, orange = lin("#2f8f9c"), lin("#f0923c")
	for x in (-1.46, 1.46):
		for y in (-0.5, 0.5):
			b.add(bx(x - 0.05, x + 0.05, y - 0.05, y + 0.05, 0, 4.7), "metal", solid(blue))
		for k in range(5):
			z0, z1 = 0.25 + k * 0.85, 1.1 + k * 0.85
			b.add(tube((x, -0.5 if k % 2 else 0.5, z0), (x, 0.5 if k % 2 else -0.5, z1), 0.025, 4), "metal", solid(blue))
	for z in (1.65, 3.2):
		for y in (-0.5, 0.5):
			b.add(bx(-1.46, 1.46, y - 0.035, y + 0.035, z, z + 0.13), "metal", solid(orange))
		b.add(bx(-1.42, 1.42, -0.46, 0.46, z + 0.1, z + 0.14), "wood", solid(scale_col(WOOD, 0.8)))
	cards = ["#c99a63", "#bf8d55", "#d3a874"]
	for z in (0.0, 1.79, 3.34):
		for x in (-0.74, 0.74):
			kind = rng.choice(["boxes", "boxes", "drums", "sacks", "crate", "none"] if z > 0 else ["boxes", "crate", "sacks", "drums"])
			if kind == "none":
				continue
			for y in (-0.4, 0.0, 0.4):
				b.add(bx(x - 0.6, x + 0.6, y - 0.07, y + 0.07, z, z + 0.12), "wood", solid(WOOD))
			b.add(bx(x - 0.6, x + 0.6, -0.48, 0.48, z + 0.12, z + 0.15), "wood", solid(scale_col(WOOD, 0.95)))
			h = z + 0.15
			if kind == "boxes":
				for lv in range(rng.choice([2, 2, 3])):
					for i in range(2):
						for j in range(2):
							c = scale_col(lin(rng.choice(cards)), rng.uniform(0.9, 1.06))
							bz = h + lv * 0.36
							b.add(bx(x - 0.57 + i * 0.58, x - 0.02 + i * 0.58, -0.46 + j * 0.47, -0.01 + j * 0.47, bz, bz + 0.34), "plain", ao(c, bz, bz + 0.34, 0.84))
			elif kind == "drums":
				c = lin(rng.choice(["#3a6a94", "#b8463a", "#4a7f64"]))
				for i in (-0.3, 0.3):
					for y in (-0.23, 0.23):
						b.add(cyl(0.22, 0.22, 0.8, h, 12, x + i, y), "plain", ao(c, h, h + 0.8, 0.8))
			elif kind == "sacks":
				for lv in range(3):
					for i in (-0.3, 0.3):
						b.add(soft(x + i - 0.28, x + i + 0.28, -0.44, 0.44, h + lv * 0.22, h + lv * 0.22 + 0.21, 0.07), "plain", ao(lin("#e4d8bd"), h, h + 0.7, 0.75))
			else:
				b.add(soft(x - 0.55, x + 0.55, -0.44, 0.44, h, h + 0.9, 0.02), "wood", ao(WOOD, h, h + 0.9, 0.75))
				for k in range(4):
					b.add(bx(x - 0.57, x + 0.57, -0.46, 0.46, h + 0.03 + k * 0.24, h + 0.1 + k * 0.24), "wood", solid(scale_col(WOOD, 0.82)))
	return b.finish()


def workbench():
	"""Établi d'atelier : tiroirs, étau, panneau d'outils. 2,4 m, dos en +y."""
	b = Builder("workbench_0", 293, smooth_angle=0.6)
	b.add(soft(-1.2, 1.2, -0.38, 0.38, 0.84, 0.94, 0.02), "wood", solid(WOOD))
	for x in (-1.1, 1.1):
		b.add(bx(x - 0.05, x + 0.05, -0.32, 0.32, 0, 0.84), "metal", solid(IRON))
	b.add(soft(-1.0, -0.2, -0.34, 0.34, 0.12, 0.84, 0.02), "plain", ao(lin("#b8463a"), 0.1, 0.8, 0.8))
	for k in range(4):
		b.add(bx(-0.92, -0.28, -0.36, -0.33, 0.2 + k * 0.16, 0.32 + k * 0.16), "metal", solid(ZINC))
	b.add(bx(0.4, 0.62, -0.36, -0.06, 0.94, 1.1), "metal", solid(lin("#3a6a94")))
	b.add(tube((0.51, -0.55, 1.05), (0.51, -0.1, 1.05), 0.03, 6), "metal", solid(ZINC))
	b.add(bx(-1.2, 1.2, 0.36, 0.42, 0.94, 1.95), "wood", solid(scale_col(WOOD, 0.9)))
	for k, (c, h) in enumerate((("#d9573a", 0.5), ("#3a3f45", 0.34), ("#d9573a", 0.42), ("#8d949a", 0.5), ("#e0b23a", 0.3), ("#3a3f45", 0.46), ("#8d949a", 0.36))):
		x = -0.95 + k * 0.31
		b.add(bx(x - 0.025, x + 0.025, 0.32, 0.36, 1.75 - h, 1.75), "plain", solid(lin(c)))
		b.add(bx(x - 0.07, x + 0.07, 0.31, 0.36, 1.68, 1.8), "metal", solid(ZINC))
	return b.finish()


def _boat_hull(b, L, BW, top, bottom, mat="paint"):
	"""Petite coque en V, franc-bord bas, liston clair ; renvoie la demi-largeur en fonction de t (-1…1)."""
	N = 22

	def half(t):
		if t > 0.0:
			return BW / 2 * max(0.03, 1 - t ** 2.6)
		return BW / 2 * (0.9 + 0.1 * (1 + t))
	rows = []
	for i in range(N + 1):
		t = -1 + 2 * i / N
		w = half(t)
		z = top + 0.34 * max(0.0, t) ** 2
		rake = 0.09 * L * max(0.0, t - 0.55) / 0.45
		rows.append([(t * L / 2 - rake * 0.9, w * 0.35, bottom), (t * L / 2 - rake * 0.35, w * 0.82, 0.12), (t * L / 2, w, z)])
	for q, (m, c) in enumerate((("plain", lin("#ece7da")), (mat, W))):
		for s in (-1, 1):
			bm = bmesh.new()
			vs = [[bm.verts.new((r[q][0], s * r[q][1], r[q][2])), bm.verts.new((r[q + 1][0], s * r[q + 1][1], r[q + 1][2]))] for r in rows]
			for i in range(N):
				f = [vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]]
				bm.faces.new(f if s < 0 else f[::-1])
			b.add(bm, m, solid(c))
	bm = bmesh.new()
	r = rows[0]
	bm.faces.new([bm.verts.new(p) for p in [(r[k][0], -r[k][1], r[k][2]) for k in range(3)] + [(r[k][0], r[k][1], r[k][2]) for k in (2, 1, 0)]][::-1])
	b.add(bm, mat, solid(scale_col(W, 0.9)))
	for i in range(N):
		for s in (-1, 1):
			p, q = rows[i][2], rows[i + 1][2]
			b.add(tube((p[0], s * p[1], p[2]), (q[0], s * q[1], q[2]), 0.06, 5), "plain", solid(WHITE))
	return rows


def _deck_plate(b, rows, i0, i1, z, col, k=0.94, mat="plain"):
	bm = bmesh.new()
	l, r = [], []
	for i in range(i0, i1 + 1):
		x, w, zt = rows[i][2]
		zz = zt - 0.03 if z is None else z
		l.append(bm.verts.new((x, -w * k, zz)))
		r.append(bm.verts.new((x, w * k, zz)))
	for i in range(i1 - i0):
		bm.faces.new((l[i], l[i + 1], r[i + 1], r[i]))
	b.add(bm, mat, solid(col))


def speedboat():
	"""Vedette de 7,5 m : cockpit ouvert, pare-brise, banquette, deux hors-bord. Flottaison à z = 0."""
	b = Builder("speedboat_0", 294, smooth_angle=0.6)
	rows = _boat_hull(b, 7.4, 2.5, 0.95, -0.35)
	teak = lin("#c08a52")
	_deck_plate(b, rows, 0, 14, 0.34, teak, 0.86, "wood")
	_deck_plate(b, rows, 14, 22, None, WHITE, 0.98)
	# Flancs intérieurs du cockpit et cloison avant.
	for s in (-1, 1):
		bm = bmesh.new()
		vs = [(bm.verts.new((rows[i][2][0], s * rows[i][2][1] * 0.86, 0.34)), bm.verts.new((rows[i][2][0], s * rows[i][2][1] * 0.97, rows[i][2][2]))) for i in range(15)]
		for i in range(14):
			f = (vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1])
			bm.faces.new(f if s > 0 else f[::-1])
		b.add(bm, "plain", solid(scale_col(WHITE, 0.86)))
	x = rows[14][2][0]
	b.add(bx(x - 0.05, x + 0.05, -1.12, 1.12, 0.34, 1.02), "plain", solid(WHITE))
	# Poste de pilotage, pare-brise incliné.
	b.add(soft(0.15, 0.7, -0.95, 0.95, 0.34, 1.12, 0.06), "plain", ao(WHITE, 0.3, 1.1, 0.8))
	for s in (-1, 1):
		b.add(prism([(s * 0.02, 1.08), (s * 1.0, 1.08), (s * 0.9, 1.6), (s * 0.02, 1.62)], 0.42, 0.46), "glass", solid(GLASS))
		b.add(bx(-0.35, 0.44, s * 1.0 - 0.02, s * 1.0 + 0.02, 1.05, 1.42), "glass", solid(GLASS))
	b.add(tube((0.44, -0.95, 1.62), (0.44, 0.95, 1.62), 0.03, 5), "metal", solid(ZINC))
	bm = cyl(0.2, 0.2, 0.04, 0, 14)
	bm.transform(Matrix.Translation((0.05, 0.45, 1.0)) @ Matrix.Rotation(math.radians(-60), 4, "Y"))
	b.add(bm, "plain", solid(DARK))
	for y in (-0.45, 0.45):
		b.add(soft(-0.85, -0.35, y - 0.3, y + 0.3, 0.34, 0.8, 0.08), "paint2", solid(W))
		b.add(soft(-0.95, -0.8, y - 0.3, y + 0.3, 0.7, 1.25, 0.06), "paint2", solid(W))
	b.add(soft(-3.0, -2.4, -0.95, 0.95, 0.34, 0.8, 0.08), "paint2", solid(W))
	b.add(soft(-3.2, -2.98, -0.95, 0.95, 0.7, 1.12, 0.06), "paint2", solid(W))
	# Hors-bord, taquets, balcon avant, feux.
	for y in (-0.42, 0.42):
		b.add(soft(-4.2, -3.72, y - 0.2, y + 0.2, 0.75, 1.35, 0.1), "plain", solid(DARK))
		b.add(bx(-4.05, -3.85, y - 0.07, y + 0.07, -0.4, 0.8), "plain", solid(lin("#4a4e54")))
	for s in (-1, 1):
		b.add(tube((1.2, s * 1.02, 1.0), (3.2, s * 0.42, 1.62), 0.025, 4), "metal", solid(ZINC))
	b.add(tube((3.2, -0.42, 1.62), (3.2, 0.42, 1.62), 0.025, 4), "metal", solid(ZINC))
	b.add(soft(2.9, 3.1, -0.08, 0.08, 1.28, 1.42, 0.03), "lamp", solid(lin("#fff3cf")))
	return b.finish()


def customs_boat():
	"""Vedette des douanes de 10 m : cabine vitrée, bande tricolore oblique, gyrophare, projecteur."""
	b = Builder("customs_boat_0", 295, smooth_angle=0.6)
	rows = _boat_hull(b, 10.0, 3.2, 1.25, -0.45)
	_deck_plate(b, rows, 0, 22, 1.0, lin("#8f979b"), 0.93)
	for k, c in enumerate(("#d9a13a", "#e8e4d8", "#b8463a")):
		for s in (-1, 1):
			b.add(prism([(s * 1.5, 0.35), (s * 1.6, 0.35), (s * 1.62, 1.2), (s * 1.52, 1.2)], 1.0 + k * 0.32, 1.28 + k * 0.32), "plain", solid(lin(c)))
	b.add(soft(-1.6, 1.8, -1.15, 1.15, 1.0, 2.2, 0.1), "plain", ao(WHITE, 1.0, 2.2, 0.82))
	b.add(soft(-1.4, 1.5, -1.08, 1.08, 2.15, 2.95, 0.08), "glass", solid(GLASS))
	b.add(soft(-1.7, 1.75, -1.25, 1.25, 2.92, 3.08, 0.05), "plain", solid(WHITE))
	for x in (-1.38, 0.1, 1.46):
		for s in (-1, 1):
			b.add(bx(x - 0.05, x + 0.05, s * 1.08 - 0.04, s * 1.08 + 0.04, 2.15, 2.95), "plain", solid(WHITE))
	b.add(soft(-0.25, 0.05, -0.6, 0.6, 3.08, 3.28, 0.05), "lamp", solid(lin("#5f8fff")))
	b.add(tube((-1.2, 0, 3.05), (-1.2, 0, 4.6), 0.05, 5), "plain", solid(WHITE))
	b.add(soft(1.0, 1.3, -0.16, 0.16, 3.08, 3.38, 0.05), "lamp", solid(lin("#fff3cf")))
	b.add(soft(-4.4, -3.1, -0.8, 0.8, 1.0, 1.5, 0.08), "plain", solid(lin("#33455f")))
	helm(b, -1.98, 0.0, 2.08)
	for s in (-1, 1):
		b.add(tube((1.8, s * 1.42, 1.3), (4.2, s * 0.6, 2.1), 0.03, 4), "metal", solid(ZINC))
		# Le bastingage s'ouvre devant la barre : c'est par là qu'on monte.
		b.add(tube((-4.9, s * 1.4, 2.0), (-3.3, s * 1.42, 2.0), 0.03, 4), "metal", solid(ZINC))
		for x in (-4.9, -3.3):
			b.add(tube((x, s * 1.42, 1.2), (x, s * 1.42, 2.0), 0.03, 4), "metal", solid(ZINC))
	b.add(tube((4.2, -0.6, 2.1), (4.2, 0.6, 2.1), 0.03, 4), "metal", solid(ZINC))
	return b.finish()


def gangway():
	"""Passerelle de coupée : 8 m le long de x, marches antidérapantes, garde-corps en corde. Le jeu l'incline."""
	b = Builder("gangway_0", 296, smooth_angle=0.6)
	for s in (-1, 1):
		b.add(bx(-4, 4, s * 0.48 - 0.04, s * 0.48 + 0.04, -0.16, 0.06), "metal", solid(ZINC))
		for k in range(6):
			x = -3.9 + k * 1.56
			b.add(tube((x, s * 0.48, 0), (x, s * 0.48, 1.0), 0.03, 4), "metal", solid(WHITE))
		for h in (0.55, 1.0):
			b.add(tube((-3.9, s * 0.48, h), (3.9, s * 0.48, h), 0.025, 4), "plain", solid(ROPE))
	b.add(bx(-4, 4, -0.46, 0.46, -0.04, 0.0), "wood", solid(WOOD))
	for k in range(20):
		x = -3.8 + k * 0.4
		b.add(bx(x - 0.03, x + 0.03, -0.44, 0.44, 0.0, 0.035), "wood", solid(WOOD_DARK))
	return b.finish()


def open_doors():
	"""Portes ouvertes d'un conteneur forcé, au bout +x : fond noir et deux battants."""
	b = Builder("container_doors_0", 297, smooth_angle=0.6)
	b.add(bx(3.035, 3.05, -1.1, 1.1, 0.14, 2.42), "plain", solid(lin("#14161a")))
	for s in (-1, 1):
		b.add(bx(3.05, 4.15, s * 1.2 - 0.04, s * 1.2 + 0.04, 0.12, 2.45), "paint", ao(W, 0.1, 2.4, 0.8))
		for x in (3.45, 3.8):
			b.add(tube((x, s * 1.14, 0.15), (x, s * 1.14, 2.4), 0.03, 4), "metal", solid(ZINC))
	return b.finish()


def container_leaves():
	"""Les mêmes portes, en pièces (étape 40) : le fond noir, un battant à ondes avec sa barre (charnière à l'origine,
	fermé le long de +y, le dehors vers +x), et la barre seule, qui tourne."""
	b = Builder("container_dark_0", 397, smooth_angle=0.6)
	b.add(bx(3.035, 3.05, -1.1, 1.1, 0.14, 2.42), "plain", solid(lin("#14161a")))
	b.finish()
	b = Builder("container_leaf_0", 398, smooth_angle=0.6)
	b.add(soft(0.0, 0.07, 0.0, 1.12, 0.12, 2.45, 0.02), "paint", ao(W, 0.1, 2.4, 0.8))
	for y in (0.16, 0.42, 0.68, 0.94):
		b.add(soft(0.05, 0.095, y - 0.07, y + 0.07, 0.3, 2.28, 0.02), "paint", ao(scale_col(W, 0.94), 0.1, 2.4, 0.8))
	for z in (0.45, 1.28, 2.12):
		b.add(soft(-0.02, 0.09, -0.05, 0.09, z - 0.07, z + 0.07, 0.02), "metal", solid(ZINC))
	b.finish()
	b = Builder("container_rod_0", 399, smooth_angle=0.6)
	b.add(tube((0, 0, 0.16), (0, 0, 2.4), 0.032, 6), "metal", solid(ZINC))
	b.add(soft(-0.01, 0.05, -0.02, 0.34, 1.02, 1.08, 0.015), "metal", solid(ZINC))
	return b.finish()


def contraband():
	"""Les quatre marchandises : une caisse de 60 × 45 cm posée au sol, reconnaissable d'en haut."""
	for name, seed in (("crate_cigarettes", 300), ("crate_alcohol", 301), ("crate_fakes", 302), ("crate_guns", 303)):
		b = Builder(name, seed, smooth_angle=0.6)
		if name == "crate_cigarettes":
			c = lin("#c99a63")
			b.add(bx(-0.3, 0.3, -0.22, 0.22, 0, 0.36), "plain", ao(c, 0, 0.36, 0.8))
			for i in range(3):
				for j in range(2):
					x, y = -0.19 + i * 0.19, -0.1 + j * 0.2
					b.add(bx(x - 0.08, x + 0.08, y - 0.08, y + 0.08, 0.36, 0.44), "plain", solid(WHITE))
					b.add(bx(x - 0.081, x + 0.081, y - 0.081, y + 0.081, 0.41, 0.445), "plain", solid(lin("#c4342c")))
		elif name == "crate_alcohol":
			for y in (-0.21, 0.21):
				for q in (0.02, 0.13, 0.24):
					b.add(bx(-0.3, 0.3, y - 0.012, y + 0.012, q, q + 0.09), "wood", solid(WOOD))
			for x in (-0.29, 0.29):
				for q in (0.02, 0.13, 0.24):
					b.add(bx(x - 0.012, x + 0.012, -0.21, 0.21, q, q + 0.09), "wood", solid(scale_col(WOOD, 0.88)))
			b.add(bx(-0.28, 0.28, -0.2, 0.2, 0.0, 0.05), "wood", solid(WOOD_DARK))
			for i in range(4):
				for j in range(3):
					x, y = -0.2 + i * 0.133, -0.13 + j * 0.13
					b.add(cyl(0.045, 0.045, 0.26, 0.05, 8, x, y), "plain", solid(lin("#3f6b3a" if (i + j) % 2 else "#7a4a22")))
					b.add(cyl(0.02, 0.016, 0.13, 0.31, 6, x, y), "plain", solid(lin("#e0b23a" if (i + j) % 2 else "#e8e4d8")))
		elif name == "crate_fakes":
			b.add(bx(-0.3, 0.3, -0.22, 0.22, 0, 0.3), "plain", ao(lin("#5a6f9a"), 0, 0.3, 0.8))
			for i, c in enumerate(("#c46a8a", "#e0b23a", "#3f8a86")):
				x = -0.18 + i * 0.18
				b.add(soft(x - 0.08, x + 0.08, -0.17, 0.17, 0.28, 0.44, 0.03), "plain", solid(lin(c)))
				b.add(tube((x, -0.07, 0.44), (x, 0.07, 0.5), 0.012, 4), "metal", solid(lin("#e8c86a")))
				b.add(tube((x, 0.07, 0.44), (x, 0.07, 0.5), 0.012, 4), "metal", solid(lin("#e8c86a")))
		else:
			b.add(soft(-0.42, 0.42, -0.22, 0.22, 0, 0.32, 0.02), "wood", ao(lin("#5f6b42"), 0, 0.32, 0.75))
			for x in (-0.3, 0.3):
				b.add(bx(x - 0.04, x + 0.04, -0.235, 0.235, 0.0, 0.335), "wood", solid(lin("#4a5434")))
			b.add(bx(-0.18, 0.18, -0.1, 0.1, 0.32, 0.326), "plain", solid(lin("#e0b23a")))
			for s in (-1, 1):
				b.add(tube((0.44, -0.08, 0.2), (0.44, 0.08, 0.2), 0.02, 4), "plain", solid(ROPE))
				b.add(tube((-0.44, -0.08, 0.2), (-0.44, 0.08, 0.2), 0.02, 4), "plain", solid(ROPE))
		b.finish()


def racks():
	rack("rack_0", 291)
	rack("rack_1", 292)
	rack("rack_2", 299)


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for fn in (gantry, trolley, spreader, jib_base, jib_top, hook, container, pallet_empty, pallet_boxes, pallet_sacks,
			pallet_barrels, pallet_fruit, cargo_ship, coaster, trawler, tug, forklift, truck, silo, big_tank, light_mast,
			booth, barrier, fence, office, big_bollard, rope_coil, nets, fish_crates, cable_drum, logs, coils, bigbags,
			gate_arch, quay_tyre, buoy, docker_gear, truck_flat, racks, workbench, speedboat, customs_boat, gangway, open_doors, container_leaves, contraband,
			marks, dock_dress):
		fn()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True,
		export_normals=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_cameras=False, export_lights=False)
	tris = {}
	for o in bpy.data.objects:
		if o.type == "MESH":
			o.data.calc_loop_triangles()
			tris[o.name] = len(o.data.loop_triangles)
	print(OUT, sum(tris.values()), "triangles :", tris)


if __name__ == "__main__":
	main()
