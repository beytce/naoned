# Courses et rallye (étape 41, lot B) : ce qui balise un parcours (« rc_* », origine au sol, avant vers +x) et ce que
# tiennent les gens de la course (« m_* », repère de la main : le bras pend vers -z, avant = +x).
# → assets/models/race_kit.glb. Lancer : tools/blender/build.sh (ou : python race.py <sortie.glb>)
import math
import sys

import bpy  # noqa: F401 (avant bmesh)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402
from shapes import rbox, disc, tube  # noqa: E402
from moments import W, shade, tone, ball, ring, many  # noqa: E402


def lathe(profile, seg=20, c=(0, 0, 0)):
	"""Pièce tournée autour de z : [(rayon, hauteur)…]."""
	bm = bmesh.new()
	rows = []
	for r, z in profile:
		rows.append([bm.verts.new((c[0] + math.cos(2 * math.pi * i / seg) * r, c[1] + math.sin(2 * math.pi * i / seg) * r, c[2] + z)) for i in range(seg)])
	for a, b in zip(rows, rows[1:]):
		for i in range(seg):
			bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
	bm.faces.new(rows[-1])
	bm.faces.new(list(reversed(rows[0])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def sheet(points, thick=0.012):
	"""Tissu : une grille de points [lignes][colonnes], avec une épaisseur."""
	bm = bmesh.new()
	rows = [[bm.verts.new(p) for p in r] for r in points]
	for a, b in zip(rows, rows[1:]):
		for i in range(len(a) - 1):
			bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	geom = bmesh.ops.solidify(bm, geom=list(bm.faces) + list(bm.edges) + list(bm.verts), thickness=thick)
	del geom
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def cone():
	b = Builder("rc_cone_0", 31, smooth_angle=0.7)
	b.add(rbox(-0.24, 0.24, -0.24, 0.24, 0.0, 0.07, 0.05, 2), "plain", tone("#c9471d", 0, 0.1))
	orange = tone("#e8622a", 0, 0.7)
	white = tone("#f4efe4", 0, 0.7)
	prof = [(0.185, 0.06), (0.165, 0.2), (0.15, 0.27), (0.115, 0.46), (0.105, 0.52), (0.055, 0.72), (0.03, 0.76)]
	for i, col in enumerate([orange, orange, white, orange, orange, orange]):
		a, c = prof[i], prof[i + 1]
		k = 0.008 if col is white else 0.0
		b.add(lathe([(a[0] + k, a[1]), (c[0] + k, c[1])], 16), "plain", col)
	b.finish()


def tyres():
	"""Trois pneus empilés, un peu de travers, celui du haut peint."""
	b = Builder("rc_tyres_0", 32, smooth_angle=0.8)
	for i, (dx, dy) in enumerate([(0, 0), (0.03, -0.02), (-0.02, 0.03)]):
		z = i * 0.23
		prof = [(0.2, z + 0.03), (0.3, z), (0.37, z + 0.035), (0.385, z + 0.115), (0.37, z + 0.195), (0.3, z + 0.23), (0.2, z + 0.2)]
		b.add(lathe(prof, 18, (dx, dy, 0)), "paint" if i == 2 else "plain", shade if i == 2 else tone("#33302f", 0, 0.7))
	b.finish()


def bale():
	"""Botte de paille : un pavé moelleux, deux liens rouges, des brins qui dépassent."""
	b = Builder("rc_bale_0", 33, smooth_angle=0.6)
	b.add(rbox(-0.29, 0.29, -0.6, 0.6, 0.0, 0.56, 0.07, 3), "plain", tone("#e2b851", 0, 0.6))
	for y in (-0.3, 0.3):
		b.add(rbox(-0.3, 0.3, y - 0.02, y + 0.02, -0.0, 0.57, 0.02, 2), "plain", tone("#b8442f", 0, 0.6))
	for i in range(26):
		a = i * 2.399
		x, y = math.cos(a) * 0.24, math.sin(a * 1.7) * 0.55
		b.add(tube((x, y, 0.53), (x + math.cos(a) * 0.1, y + math.sin(a) * 0.12, 0.62 + 0.03 * math.sin(a * 3)), 0.012, 4), "plain", tone("#f0cf72", 0.4, 0.7))
	b.finish()


def arch():
	"""Arche gonflable à boudins : 10 m de large, 5 m de haut, bandeau plat pour l'inscription. En travers de la route (y)."""
	b = Builder("rc_arch_0", 34, smooth_angle=1.0)
	line = []
	for i in range(41):
		u = i / 40.0
		a = math.pi * (1 - u)
		# Un arc à épaules : montants droits, dessus presque plat.
		x = math.cos(a)
		z = math.sin(a)
		px = math.copysign(abs(x) ** 0.55, x) * 5.0
		pz = (abs(z) ** 0.5) * 4.7
		line.append(Vector((0, px, pz)))
	# Des boudins de même longueur, du pied au sommet.
	fine = []
	for p, q in zip(line, line[1:]):
		fine += [p.lerp(q, k / 12.0) for k in range(12)]
	fine.append(line[-1])
	total = sum((q - p).length for p, q in zip(fine, fine[1:]))
	n_tubes = 26
	line, run, want = [fine[0]], 0.0, total / n_tubes
	for p, q in zip(fine, fine[1:]):
		run += (q - p).length
		if run >= want * len(line) and len(line) < n_tubes:
			line.append(q)
	line.append(fine[-1])
	seg = 14
	bm_red, bm_cream = [], []
	for i in range(len(line) - 1):
		p, q = line[i], line[i + 1]
		d = (q - p).normalized()
		n = Vector((1, 0, 0))
		m = d.cross(n)
		rows = []
		for k in range(5):
			t = k / 4.0
			r = 0.46 + 0.1 * math.sin(math.pi * t)
			c = p.lerp(q, t)
			rows.append([c + n * math.cos(2 * math.pi * j / seg) * r + m * math.sin(2 * math.pi * j / seg) * r for j in range(seg)])
		bm = bmesh.new()
		vs = [[bm.verts.new(v) for v in r] for r in rows]
		for a2, b2 in zip(vs, vs[1:]):
			for j in range(seg):
				bm.faces.new((a2[j], a2[(j + 1) % seg], b2[(j + 1) % seg], b2[j]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		(bm_red if (i // 2) % 2 == 0 else bm_cream).append(bm)
	many(b, bm_red, "paint", shade)
	many(b, bm_cream, "plain", tone("#f3ead6", 0, 5))
	# Le bandeau, face au sud comme au nord.
	b.add(rbox(-0.66, 0.66, -3.1, 3.1, 4.05, 5.36, 0.14, 2), "plain", tone("#2c2631", 4, 5.2))
	for y in (-5.0, 5.0):
		b.add(rbox(-0.75, 0.75, y - 0.75, y + 0.75, 0.0, 0.34, 0.12, 2), "plain", tone("#3a3440", 0, 0.4))
	b.finish()


def boards():
	"""Panneau à chevrons, pour les virages : il montre la gauche (l) ou la droite (r) à qui arrive vers +x."""
	for side, sgn in (("l", 1), ("r", -1)):
		b = Builder("rc_board_" + side, 35, smooth_angle=0.5)
		b.add(rbox(-0.05, 0.05, -1.05, 1.05, 0.45, 1.25, 0.05, 2), "plain", tone("#f0b429", 0.4, 1.3))
		for y in (-0.75, 0.75):
			b.add(tube((0.05, y, 0.0), (0.05, y, 0.9), 0.035, 6), "plain", tone("#4b4650", 0, 1))
			b.add(rbox(-0.3, 0.35, y - 0.05, y + 0.05, 0.0, 0.07, 0.03, 1), "plain", tone("#4b4650", 0, 1))
		for i in range(3):
			y = (-0.62 + i * 0.6) * sgn
			for up in (1, -1):
				bm = bmesh.new()
				pts = [(0, 0), (0.22, 0), (0.22 - 0.26, 0.34 * up), (-0.26, 0.34 * up)]
				for x in (-0.066, 0.066):
					vs = [bm.verts.new((x, y + p[0] * sgn, 0.85 + p[1])) for p in pts]
					bm.faces.new(vs)
				bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
				# La face arrière regarde l'arrière : normales réglées par le sens du plan.
				for f in bm.faces:
					if f.normal.x * f.calc_center_median().x < 0:
						f.normal_flip()
				b.add(bm, "plain", tone("#2c2631", 0.4, 1.3))
		b.finish()


def totem():
	"""Oriflamme : un mât souple planté dans un socle, une voile en aile. « paint » : la voile."""
	b = Builder("rc_totem_0", 36, smooth_angle=0.9)
	b.add(lathe([(0.3, 0.0), (0.3, 0.06), (0.12, 0.12), (0.06, 0.2)], 16), "plain", tone("#3a3440", 0, 0.3))
	mast = []
	for i in range(15):
		t = i / 14.0
		mast.append(Vector((0.62 * max(0.0, t - 0.55) ** 1.6 * 4.0, 0, 0.12 + 3.1 * t - 0.25 * max(0, t - 0.7) ** 2)))
	for p, q in zip(mast, mast[1:]):
		b.add(tube(p, q, 0.03, 6), "plain", tone("#ece6da", 0, 3))
	rows = []
	for i in range(4, 15):
		t = (i - 4) / 10.0
		wide = 0.62 * math.sin(math.pi * min(1.0, 0.16 + t * 0.84)) ** 0.6 if t < 1.0 else 0.03
		wide = max(0.03, wide if t > 0 else 0.42)
		rows.append([mast[i] + Vector((wide * k / 5.0, 0.05 * math.sin(k * 1.3 + i * 0.6), -0.02 * k)) for k in range(6)])
	b.add(sheet(rows, 0.02), "paint", shade)
	b.finish()


def flags():
	"""Drapeau à damier et drapeau uni, tenus à la main."""
	for name, checks in (("m_checker_0", True), ("m_flag_0", False)):
		b = Builder(name, 37, smooth_angle=1.2)
		b.add(tube((0, 0, 0.16), (0, 0, -0.86), 0.013, 6), "leather", shade)
		nx, nz = 6, 5
		grid = [[Vector((0.012 + 0.5 * i / (nx * 2), 0.045 * math.sin(i * 0.62) * min(1.0, i / 4.0), -0.85 + 0.4 * k / nz)) for i in range(nx * 2 + 1)] for k in range(nz + 1)]
		if not checks:
			b.add(sheet(grid, 0.008), "cloth", shade)
		else:
			for want in (0, 1):
				for k in range(nz):
					for i in range(nx):
						if (i + k) % 2 != want:
							continue
						part = [[grid[k + dk][i * 2 + di] for di in range(3)] for dk in range(2)]
						b.add(sheet(part, 0.008), "dark" if want else "white", shade)
		b.finish()


def cup():
	"""La coupe, tenue par le pied à bout de bras."""
	b = Builder("m_cup_0", 38, smooth_angle=0.9)
	prof = [(0.06, 0.05), (0.06, 0.02), (0.02, -0.01), (0.02, -0.08), (0.05, -0.11), (0.095, -0.17), (0.115, -0.28), (0.122, -0.3), (0.1, -0.29), (0.06, -0.16)]
	bm = lathe([(r, z) for r, z in prof], 18)
	b.add(bm, "gold", shade)
	for s in (1, -1):
		many(b, ring((0, s * 0.115, -0.215), 0.055, 0.011, 12, "x", (0, 2 * math.pi)), "gold", shade)
	b.finish()


def stand():
	"""La table du commissaire : nappe à damier, registre, chronomètre, porte-voix, coupe."""
	b = Builder("rc_stand_0", 39, smooth_angle=0.6)
	b.add(rbox(-0.38, 0.38, -0.85, 0.85, 0.7, 0.77, 0.03, 2), "plain", tone("#8a5a38", 0.6, 0.8))
	for x in (-0.3, 0.3):
		for y in (-0.72, 0.72):
			b.add(tube((x, y, 0), (x * 0.9, y * 0.92, 0.72), 0.028, 6), "plain", tone("#5c5560", 0, 0.7))
	n = 10
	for i in range(n):
		for k in range(4):
			y0, y1 = -0.85 + 1.7 * i / n, -0.85 + 1.7 * (i + 1) / n
			z1, z0 = 0.775 - 0.1 * k, 0.775 - 0.1 * (k + 1)
			col = tone("#f3ead6", 0.3, 0.8) if (i + k) % 2 else tone("#2c2631", 0.3, 0.8)
			b.add(rbox(0.385, 0.405, y0, y1, z0, z1, 0.004, 1), "plain", col)
			b.add(rbox(-0.405, -0.385, y0, y1, z0, z1, 0.004, 1), "plain", col)
	b.add(rbox(-0.18, 0.2, -0.6, -0.12, 0.77, 0.81, 0.012, 1), "plain", tone("#f7f1e2", 0.7, 0.85))
	b.add(rbox(-0.2, 0.22, -0.37, -0.35, 0.775, 0.82, 0.004, 1), "plain", tone("#b8442f", 0.7, 0.85))
	b.add(lathe([(0.09, 0.77), (0.1, 0.8), (0.1, 0.84), (0.08, 0.86)], 16, (0.02, 0.1, 0)), "plain", tone("#d8b45a", 0.7, 0.9))
	b.add(lathe([(0.035, 0.77), (0.04, 0.88), (0.14, 1.06), (0.15, 1.07)], 14, (0.0, 0.5, 0)), "paint", shade)
	b.finish()


def build():
	cone()
	tyres()
	bale()
	arch()
	boards()
	totem()
	flags()
	cup()
	stand()


if __name__ == "__main__":
	bpy.ops.wm.read_factory_settings(use_empty=True)
	build()
	bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
