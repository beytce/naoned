# Objets tenus par les personnages : armes, téléphone, parapluie. Modelés dans Blender par script,
# → assets/models/held_kit.glb. Lancer : tools/blender/build.sh (ou : python accessories.py <sortie.glb>)
# Repères du jeu (Godot (x, y, z) = Blender (x, -z, y)) : phone_0 : repère du bras ; umbrella_0 : au sol ;
# weapon_* : repère de la main (le bras pend vers -z, avant = +x).
# Matériaux : wood, grip, metal, blade, accent, case, screen, cloth, strap.
import math
import random
import sys

import bpy  # noqa: F401 (avant bmesh)
import bmesh
from mathutils import Vector, Matrix, noise

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402


def rbox(x0, x1, y0, y1, z0, z1, r=0.1, seg=3, taper=None):
	"""Pavé aux arêtes arrondies. taper : (dx_avant, dx_arrière, dy) rentrés en haut (cabine, capot)."""
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	for v in bm.verts:
		x = x0 if v.co.x < 0 else x1
		y = y0 if v.co.y < 0 else y1
		z = z0 if v.co.z < 0 else z1
		if taper and v.co.z > 0:
			x += -taper[0] if v.co.x > 0 else taper[1]
			y += taper[2] if v.co.y < 0 else -taper[2]
		v.co = Vector((x, y, z))
	r = min(r, (x1 - x0) / 2 - 0.01, (y1 - y0) / 2 - 0.01, (z1 - z0) / 2 - 0.01)
	if r > 0.005:
		bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=r, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
	return bm

W = lin("#ffffff")


def shade(co, n):
	"""Blanc légèrement assombri dessous : la teinte vient du matériau du jeu."""
	return scale_col(W, 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.5 + 0.5)))


def ball(c, r, sub=3, sx=1.0, sy=1.0, sz=1.0, lumpy=0.0, seed=0):
	"""Boule lisse (ou un peu modelée à la main si lumpy)."""
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
	rng = random.Random(seed)
	off = Vector((rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)))
	for v in bm.verts:
		k = 1.0 + lumpy * noise.noise(v.co * 2.2 + off)
		v.co = Vector((v.co.x * r * sx * k, v.co.y * r * sy * k, v.co.z * r * sz * k))
	bm.transform(Matrix.Translation(c))
	return bm


def bean(z0, z1, r0, r1, seg=16, rings=10, sy=1.0, sx=1.0):
	"""Forme de haricot / gélule à rayon variable (bas r0, haut r1), bouts arrondis."""
	bm = bmesh.new()
	rows = []
	h = z1 - z0
	for i in range(rings + 1):
		t = i / rings
		# Profil : arrondi aux deux bouts (demi-cercles), rayon qui passe de r0 à r1.
		a = math.pi * t
		z = z0 + h * (1 - math.cos(a)) / 2
		r = (r0 + (r1 - r0) * t) * max(0.0, math.sin(a)) ** 0.55
		row = []
		for j in range(seg):
			b = 2 * math.pi * j / seg
			row.append(bm.verts.new((math.cos(b) * r * sx, math.sin(b) * r * sy, z)))
		rows.append(row)
	for i in range(rings):
		for j in range(seg):
			bm.faces.new((rows[i][j], rows[i][(j + 1) % seg], rows[i + 1][(j + 1) % seg], rows[i + 1][j]))
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def tube(a, b, r0, r1, seg=10):
	"""Membre : gélule de a à b, plus fine en b."""
	a, b = Vector(a), Vector(b)
	d = b - a
	bm = bean(0, d.length, r0, r1, seg, 8)
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	bm.transform(Matrix.Translation(a) @ rot)
	return bm


def plain(co, n):
	return W


def phone():
	b = Builder("phone_0", 23, smooth_angle=0.75)
	b.add(rbox(-0.02, 0.13, -0.045, 0.045, -0.335, -0.31, 0.012, 2), "case", plain)
	b.add(rbox(0.0, 0.11, -0.035, 0.035, -0.312, -0.305, 0.005, 1), "screen", plain)
	b.finish()
	# Le même, debout dans la main du héros, l'écran vers lui, un peu renversé (étape 40).
	b = Builder("phone_1", 24, smooth_angle=0.75)
	lean = Matrix.Rotation(0.5, 4, "Y")
	for box, mat in ((rbox(-0.012, 0.012, -0.05, 0.05, -0.03, 0.15, 0.011, 2), "case"), (rbox(-0.018, -0.01, -0.04, 0.04, -0.014, 0.134, 0.004, 1), "screen")):
		box.transform(lean)
		b.add(box, mat, plain)
	return b.finish()


def umbrella():
	"""Parapluie tenu à droite (étape 18 : pluie) : dôme à huit pans festonnés, baleines, mât, poignée en crosse.
	Mât : origine au sol sous le personnage, comme le torse. Toile à part (étape 40), origine à sa pointe : le jeu la
	replie autour du mât. La toile (« cloth ») prend la couleur du passant."""
	b = Builder("umbrella_top_0", 32, smooth_angle=0.6)
	cx, cy, top = 0.0, 0.0, 0.0
	ribs = 8
	seg = ribs * 6
	rings = 7
	bm = bmesh.new()
	tip = bm.verts.new((cx, cy, top))
	rows = []
	for i in range(1, rings + 1):
		t = i / rings
		row = []
		for j in range(seg):
			a = 2 * math.pi * j / seg
			# Entre deux baleines, la toile se creuse un peu et le bord remonte : festons.
			between = abs(math.sin(a * ribs / 2))
			r = 0.64 * math.sin(t * math.pi / 2) * (1.0 - 0.05 * between * t)
			z = top - 0.3 * t ** 1.6 + 0.05 * between * t ** 3
			row.append(bm.verts.new((cx + math.cos(a) * r, cy + math.sin(a) * r, z)))
		rows.append(row)
	for j in range(seg):
		bm.faces.new((tip, rows[0][j], rows[0][(j + 1) % seg]))
	for i in range(rings - 1):
		for j in range(seg):
			bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % seg], rows[i][(j + 1) % seg]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	# Toile visible des deux côtés : on double la surface, retournée, un rien en dessous.
	under = bm.copy()
	for v in under.verts:
		v.co.z -= 0.012
	bmesh.ops.reverse_faces(under, faces=under.faces)
	b.add(bm, "cloth", shade)
	b.add(under, "cloth", lambda co, n: scale_col(W, 0.62))
	# Baleines (bout de chaque pan) et embout.
	for k in range(ribs):
		a = 2 * math.pi * k / ribs
		b.add(ball((cx + math.cos(a) * 0.645, cy + math.sin(a) * 0.645, top - 0.3), 0.018, 1), "strap", plain)
	b.add(ball((cx, cy, top + 0.03), 0.025, 1), "strap", plain)
	b.finish()
	b = Builder("umbrella_0", 33, smooth_angle=0.6)
	cx, cy, top = 0.08, -0.07, 1.86
	# Mât depuis la main (bras tendu devant, à droite) jusqu'au centre du dôme, poignée en crosse.
	hand = (0.27, -0.25, 0.5)
	b.add(tube(hand, (cx, cy, top), 0.012, 0.012, 6), "strap", plain)
	b.add(tube((0.27, -0.25, 0.56), (0.27, -0.25, 0.44), 0.022, 0.022, 8), "strap", plain)
	b.add(tube((0.27, -0.25, 0.44), (0.33, -0.25, 0.4), 0.022, 0.022, 8), "strap", plain)
	return b.finish()


def weapons():
	# Longueurs prises sur la figurine (bras courts, grosse tête) : une arme plus longue traverserait forcément le corps.
	b = Builder("weapon_bat", 24, smooth_angle=0.75)
	b.add(ball((0, 0, 0.06), 0.05, 2, 1, 1, 0.5), "wood", shade)
	b.add(tube((0, 0, 0.05), (0, 0, -0.26), 0.031, 0.037, 10), "grip", shade)
	b.add(tube((0, 0, -0.25), (0, 0, -0.69), 0.038, 0.072, 14), "wood", shade)
	b.add(ball((0, 0, -0.69), 0.072, 2, 1, 1, 0.62), "wood", shade)
	b.finish()

	b = Builder("weapon_knife", 25, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.03, -0.022, 0.022, -0.1, 0.03, 0.018, 2), "grip", shade)
	b.add(rbox(-0.045, 0.045, -0.03, 0.03, -0.12, -0.1, 0.008, 1), "metal", plain)
	bm = rbox(-0.03, 0.035, -0.006, 0.006, -0.33, -0.12, 0.004, 1, taper=None)
	for v in bm.verts:
		if v.co.z < -0.3:
			v.co.x = min(v.co.x, -0.03 + (v.co.z + 0.33) * 2.0)
	b.add(bm, "blade", plain)
	b.finish()

	b = Builder("weapon_taser", 26, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.2, -0.04, 0.04, -0.06, 0.03, 0.03, 2), "accent", shade)
	b.add(rbox(-0.03, 0.05, -0.032, 0.032, -0.16, -0.03, 0.025, 2), "grip", shade)
	b.add(rbox(0.19, 0.23, -0.035, 0.035, -0.05, 0.02, 0.012, 1), "grip", plain)
	for s in (-1, 1):
		b.add(tube((0.22, s * 0.018, -0.015), (0.25, s * 0.018, -0.015), 0.006, 0.006, 5), "metal", plain)
	b.finish()

	b = Builder("weapon_pistol", 27, smooth_angle=0.75)
	b.add(rbox(-0.02, 0.2, -0.023, 0.023, -0.022, 0.012, 0.01, 1), "metal", shade)
	bm = rbox(-0.03, 0.04, -0.024, 0.024, -0.16, -0.01, 0.015, 2)
	bm.transform(Matrix.Translation((0.0, 0, -0.02)) @ Matrix.Rotation(-0.25, 4, "Y") @ Matrix.Translation((0.0, 0, 0.02)))
	b.add(bm, "grip", shade)
	b.add(tube((0.05, 0, -0.03), (0.08, 0, -0.06), 0.008, 0.008, 5), "metal", plain)
	b.finish()
	# Pièces qui bougent (étape 40), même origine que leur arme : culasse, pompe, barillet, verrou.
	b = Builder("weapon_pistol_move", 50, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.22, -0.026, 0.026, 0.0, 0.045, 0.012, 2), "metal", shade)
	b.finish()

	b = Builder("weapon_shotgun", 28, smooth_angle=0.75)
	b.add(tube((-0.02, 0, 0.0), (0.6, 0, 0.0), 0.028, 0.028, 10), "metal", shade)
	b.add(tube((0.0, 0, -0.045), (0.47, 0, -0.045), 0.022, 0.022, 8), "metal", shade)
	b.add(rbox(-0.08, 0.06, -0.034, 0.034, -0.07, 0.035, 0.02, 2), "metal", shade)  # boîte de culasse
	bm = rbox(-0.19, -0.06, -0.032, 0.032, -0.085, 0.02, 0.028, 2, taper=None)
	for v in bm.verts:
		if v.co.x < -0.13 and v.co.z < -0.05:
			v.co.z -= 0.02
	b.add(bm, "wood", shade)
	b.finish()

	b = Builder("weapon_shotgun_move", 51, smooth_angle=0.75)
	b.add(rbox(0.2, 0.38, -0.038, 0.038, -0.08, -0.015, 0.025, 2), "wood", shade)
	b.finish()

	# Lot D : clé à molette, bombe au poivre, fumigène, revolver, pistolet-mitrailleur, fusil de précision.
	b = Builder("weapon_wrench", 40, smooth_angle=0.75)
	b.add(rbox(-0.022, 0.022, -0.012, 0.012, -0.34, 0.02, 0.008, 1), "metal", shade)
	b.add(rbox(-0.05, 0.05, -0.016, 0.016, -0.42, -0.33, 0.012, 2), "metal", shade)
	b.add(rbox(-0.012, 0.05, -0.017, 0.017, -0.47, -0.41, 0.008, 1), "metal", shade)
	b.add(rbox(-0.026, 0.026, -0.016, 0.016, -0.14, 0.03, 0.012, 2), "accent", shade)
	b.finish()

	b = Builder("weapon_pepper", 41, smooth_angle=0.75)
	b.add(tube((0, 0, -0.1), (0, 0, 0.06), 0.028, 0.028, 12), "accent", shade)
	b.add(ball((0, 0, 0.07), 0.026, 2, 1, 1, 0.6), "grip", shade)
	b.add(rbox(0.0, 0.04, -0.008, 0.008, 0.075, 0.095, 0.004, 1), "grip", plain)
	b.finish()

	b = Builder("weapon_smoke", 42, smooth_angle=0.75)
	b.add(tube((0, 0, -0.12), (0, 0, 0.04), 0.035, 0.035, 12), "metal", shade)
	b.add(tube((0, 0, 0.04), (0, 0, 0.07), 0.028, 0.02, 10), "grip", shade)
	b.add(tube((0, 0, -0.06), (0, 0, -0.02), 0.037, 0.037, 12), "accent", plain)
	b.add(tube((0.02, 0, 0.07), (0.06, 0, -0.05), 0.006, 0.006, 5), "blade", plain)
	b.finish()

	b = Builder("weapon_revolver", 43, smooth_angle=0.75)
	b.add(tube((0.03, 0, 0.02), (0.27, 0, 0.02), 0.014, 0.014, 8), "metal", shade)
	b.add(rbox(-0.04, 0.03, -0.02, 0.02, -0.01, 0.045, 0.012, 2), "metal", shade)
	bm = rbox(-0.04, 0.02, -0.022, 0.022, -0.15, 0.0, 0.016, 2)
	bm.transform(Matrix.Rotation(-0.35, 4, "Y"))
	b.add(bm, "wood", shade)
	b.finish()

	b = Builder("weapon_revolver_move", 52, smooth_angle=0.75)
	b.add(tube((0.0, 0, 0.012), (0.07, 0, 0.012), 0.032, 0.032, 10), "metal", shade)
	for k in range(6):
		a = k * math.pi / 3.0
		y, z = math.cos(a) * 0.02, 0.012 + math.sin(a) * 0.02
		b.add(tube((0.055, y, z), (0.075, y, z), 0.008, 0.008, 5), "blade", plain)
	b.finish()

	b = Builder("weapon_smg", 44, smooth_angle=0.75)
	b.add(rbox(-0.06, 0.24, -0.03, 0.03, -0.03, 0.05, 0.015, 2), "metal", shade)
	b.add(tube((0.24, 0, 0.015), (0.33, 0, 0.015), 0.012, 0.012, 8), "metal", plain)
	b.add(rbox(-0.02, 0.03, -0.022, 0.022, -0.16, -0.02, 0.012, 2), "grip", shade)
	b.add(rbox(0.07, 0.11, -0.018, 0.018, -0.2, -0.02, 0.01, 1), "metal", shade)
	b.add(rbox(-0.14, -0.05, -0.014, 0.014, -0.03, 0.035, 0.008, 1), "grip", plain)
	b.finish()
	b = Builder("weapon_smg_move", 53, smooth_angle=0.75)
	b.add(rbox(0.06, 0.12, -0.046, -0.024, 0.012, 0.032, 0.006, 1), "blade", plain)
	b.finish()

	b = Builder("weapon_sniper", 45, smooth_angle=0.75)
	b.add(tube((-0.02, 0, 0.0), (0.74, 0, 0.0), 0.018, 0.018, 10), "metal", shade)
	b.add(tube((0.05, 0, 0.07), (0.32, 0, 0.07), 0.026, 0.026, 12), "grip", shade)
	for x in (0.1, 0.27):
		b.add(rbox(x - 0.012, x + 0.012, -0.01, 0.01, 0.0, 0.05, 0.004, 1), "grip", plain)
	b.add(rbox(-0.08, 0.36, -0.032, 0.032, -0.07, 0.025, 0.02, 2), "wood", shade)
	bm = rbox(-0.2, -0.07, -0.03, 0.03, -0.085, 0.025, 0.025, 2, taper=None)
	for v in bm.verts:
		if v.co.x < -0.14 and v.co.z < -0.05:
			v.co.z -= 0.02
	b.add(bm, "wood", shade)
	b.finish()
	b = Builder("weapon_sniper_move", 54, smooth_angle=0.75)
	b.add(tube((-0.02, 0, 0.024), (0.09, 0, 0.024), 0.013, 0.013, 6), "blade", plain)
	b.add(tube((0.0, -0.01, 0.024), (-0.01, -0.07, -0.01), 0.008, 0.008, 5), "blade", plain)
	b.add(ball((-0.01, -0.07, -0.012), 0.014, 1), "grip", plain)
	b.finish()


def scissors(open_, name, seed):
	"""Ciseaux de coiffeur : deux lames, deux anneaux rouges. Ouverts (0) ou fermés (1), dans l'axe de la main."""
	b = Builder(name, seed, smooth_angle=0.75)
	for s in (-1, 1):
		turn = Matrix.Rotation(s * open_, 4, "Y")
		blade = rbox(-0.012, 0.012, s * 0.004 - 0.004, s * 0.004 + 0.004, -0.2, 0.0, 0.004, 1)
		blade.transform(turn)
		b.add(blade, "blade", plain)
		for k in range(8):
			a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4
			c = Vector((-s * 0.03, 0, 0.085))
			p0 = turn @ (c + Vector((math.cos(a0) * 0.028, 0, math.sin(a0) * 0.034)))
			p1 = turn @ (c + Vector((math.cos(a1) * 0.028, 0, math.sin(a1) * 0.034)))
			b.add(tube(p0, p1, 0.008, 0.008, 5), "accent", plain)
		b.add(tube(turn @ Vector((0, 0, 0)), turn @ Vector((-s * 0.02, 0, 0.055)), 0.008, 0.008, 5), "accent", plain)
	b.finish()


def build():
	phone()
	scissors(0.3, "scissors_0", 60)
	scissors(0.05, "scissors_1", 61)
	umbrella()
	weapons()


if __name__ == "__main__":

	from clay import save

	bpy.ops.wm.read_factory_settings(use_empty=True)
	build()
	save(sys.argv[-1])
