# La réception de la bastide (étape 41, lot D) : la Mirabelle d'or sous son globe, le fourneau, les mange-debout, la cloche
# d'argent, la toque du chef. Tout est sculpté par script, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python gala.py <sortie.glb> avec le module bpy)
#
# Repères : ceux de rooms.py (façade vers Blender -y, origine au sol, au milieu).
import math
import random
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
from mathutils import Matrix, Vector
from plants import lin, scale_col, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao, cyl  # noqa: E402
from rooms import ball, moved, bottle, W, WALNUT, WALNUT_D, BRASS, BRASS_D, CREAM, MARBLE, DARK, IRON, STEEL, STEEL_D, WARM  # noqa: E402
from halls import box, tube, ring, lathe  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "gala_kit.glb"
SILVER = lin("#d6d8dc")
GOLD = lin("#f0b63c")
GOLD_D = lin("#a86a1e")
WHITE = lin("#f4efe4")
COPPER = lin("#c9713f")


def mirabelle():
	"""La Mirabelle d'or : une prune ronde et lourde, fendue d'un sillon, sa tige et deux feuilles, sur un socle noir."""
	b = Builder("gm_mirabelle_0", 460, smooth_angle=1.2)
	b.add(rbox(-0.17, 0.17, -0.17, 0.17, 0, 0.09, 0.02, 2), "metal", solid(lin("#2a2430")))
	b.add(lathe([(0.0, 0.09), (0.11, 0.09), (0.12, 0.11), (0.07, 0.14), (0.05, 0.17), (0.0, 0.17)], 20), "metal", solid(GOLD_D))
	bm = ball(0.21, 0, 0, 0.36, 4)
	for v in bm.verts:
		d = Vector((v.co.x, v.co.y, v.co.z - 0.36))
		a = math.atan2(d.y, d.x)
		# Le sillon, face à nous, et un creux en haut pour la tige.
		groove = math.exp(-((a + math.pi / 2) / 0.16) ** 2) * (1.0 - min(1.0, abs(d.z) / 0.24))
		top = math.exp(-(d.x ** 2 + d.y ** 2) / 0.004) if d.z > 0 else 0.0
		k = 1.0 - 0.09 * groove
		v.co = Vector((d.x * k, d.y * k, d.z * 1.06 - 0.05 * top + 0.36))
	b.add(bm, "metal", lambda co, n: mix(GOLD_D, scale_col(GOLD, 1.12), max(0.0, min(1.0, 0.55 + 0.5 * n.z - 0.25 * n.y))))
	b.add(tube([(0, 0, 0.53), (0.015, 0.0, 0.6), (0.05, -0.01, 0.66)], [0.014, 0.011, 0.013], 8), "metal", solid(GOLD_D))
	for s, tilt in ((1, 0.5), (-1, 0.75)):
		leaf = rbox(-0.004, 0.17, -0.05, 0.05, -0.004, 0.004, 0.0, 1)
		for v in leaf.verts:
			t = max(0.0, min(1.0, v.co.x / 0.17))
			v.co.y *= math.sin(math.pi * (0.12 + 0.86 * t)) * 1.2
			v.co.z += 0.05 * math.sin(t * math.pi) - 0.02 * abs(v.co.y) / 0.05
		b.add(moved(leaf, Matrix.Translation((0.012, 0, 0.585)) @ Matrix.Rotation(0.3 if s > 0 else math.pi - 0.5, 4, "Z") @ Matrix.Rotation(-tilt * 0.5, 4, "Y")), "metal", solid(scale_col(GOLD, 0.92)))
	b.finish()


def plinth():
	"""La colonne de marbre où elle trône : fût cannelé, coussin de velours prune."""
	b = Builder("gm_plinth_0", 461, smooth_angle=0.8)
	b.add(rbox(-0.36, 0.36, -0.36, 0.36, 0, 0.12, 0.03, 2), "plain", solid(scale_col(MARBLE, 0.9)))
	prof = [(0.0, 0.12), (0.28, 0.12), (0.25, 0.18), (0.235, 0.22), (0.22, 0.86), (0.26, 0.92), (0.0, 0.92)]
	bm = lathe(prof, 32)
	for v in bm.verts:
		if 0.2 < v.co.z < 0.88:
			k = 1.0 - 0.05 * (0.5 + 0.5 * math.cos(math.atan2(v.co.y, v.co.x) * 16))
			v.co.x *= k
			v.co.y *= k
	b.add(bm, "plain", solid(MARBLE))
	b.add(rbox(-0.31, 0.31, -0.31, 0.31, 0.92, 1.0, 0.03, 2), "plain", solid(MARBLE))
	b.add(rbox(-0.25, 0.25, -0.25, 0.25, 1.0, 1.06, 0.03, 3), "plain", solid(lin("#6a2b52")))
	b.add(rbox(-0.13, 0.13, -0.325, -0.3, 0.68, 0.8, 0.008, 1), "metal", solid(BRASS))
	b.finish()


def bell():
	"""Le globe de verre (posé sur la colonne)."""
	b = Builder("gm_bell_0", 462, smooth_angle=1.5)
	prof = [(0.29, 0.0), (0.29, 0.55), (0.27, 0.68), (0.2, 0.8), (0.1, 0.86), (0.0, 0.875)]
	b.add(lathe(prof, 28), "glass", solid(lin("#d5ecf0")))
	b.add(moved(ring(0.292, 0.016, 28, 6), Matrix.Translation((0, 0, 0.012))), "metal", solid(BRASS))
	b.add(ball(0.03, 0, 0, 0.9, 2), "metal", solid(BRASS))
	b.finish()


def cloche():
	"""Plateau d'argent et sa grande cloche : ce qu'il y a dessous ne regarde que la cuisine. Origine : dessous, au milieu."""
	b = Builder("gm_cloche_0", 463, smooth_angle=1.3)
	b.add(lathe([(0.0, 0.0), (0.33, 0.0), (0.37, 0.02), (0.355, 0.03), (0.32, 0.014), (0.0, 0.014)], 30), "metal", solid(SILVER))
	b.add(lathe([(0.31, 0.02), (0.32, 0.035), (0.305, 0.05), (0.3, 0.2), (0.25, 0.33), (0.15, 0.42), (0.0, 0.45)], 30), "metal", lambda co, n: scale_col(SILVER, 0.82 + 0.3 * max(0.0, n.z)))
	b.add(lathe([(0.0, 0.44), (0.02, 0.45), (0.018, 0.47), (0.04, 0.5), (0.03, 0.53), (0.0, 0.54)], 14), "metal", solid(BRASS))
	b.finish()


def toque():
	"""La toque du chef : bandeau droit et coiffe en brioche. Origine : bas du bandeau, au milieu."""
	b = Builder("gm_toque_0", 464, smooth_angle=1.4)
	b.add(lathe([(0.0, 0.0), (0.2, 0.0), (0.205, 0.17), (0.0, 0.17)], 26), "plain", solid(scale_col(WHITE, 0.94)))
	bm = lathe([(0.2, 0.15), (0.29, 0.22), (0.31, 0.31), (0.26, 0.39), (0.14, 0.43), (0.0, 0.42)], 32)
	for v in bm.verts:
		a = math.atan2(v.co.y, v.co.x)
		k = 1.0 + 0.07 * math.cos(a * 9)
		v.co.x *= k
		v.co.y *= k
	b.add(bm, "plain", lambda co, n: scale_col(WHITE, 0.92 + 0.1 * max(0.0, n.z)))
	b.finish()


def flute():
	"""Une coupe, à tenir à la main (origine : au milieu du pied)."""
	b = Builder("gm_flute_0", 465, smooth_angle=1.0)
	b.add(lathe([(0.0, -0.07), (0.035, -0.07), (0.007, -0.06), (0.007, 0.03), (0.036, 0.06), (0.042, 0.14), (0.0, 0.115)], 12), "glass", solid(lin("#f3d58c")))
	b.finish()


def stand():
	"""Mange-debout : nappe serrée d'un ruban, petit bouquet, trois coupes."""
	b = Builder("gm_stand_0", 466, smooth_angle=1.0)
	bm = lathe([(0.42, 0.02), (0.36, 0.14), (0.14, 0.55), (0.16, 0.6), (0.4, 0.98), (0.44, 1.05), (0.44, 1.08), (0.0, 1.085)], 36)
	for v in bm.verts:
		if v.co.z < 1.0:
			k = 1.0 + 0.06 * math.cos(math.atan2(v.co.y, v.co.x) * 12)
			v.co.x *= k
			v.co.y *= k
	b.add(bm, "plain", ao(WHITE, 0, 1.0, 0.72))
	b.add(moved(ring(0.155, 0.03, 20, 6), Matrix.Translation((0, 0, 0.57))), "paint", solid(W))
	b.add(lathe([(0.0, 1.08), (0.05, 1.08), (0.07, 1.16), (0.04, 1.21), (0.0, 1.21)], 14), "plain", solid(lin("#e9e2d2")))
	rng = random.Random(4)
	for i in range(11):
		a = i * 2.4
		r = 0.035 + 0.05 * (i % 3) / 2
		b.add(ball(0.035, math.cos(a) * r, math.sin(a) * r, 1.25 + 0.04 * rng.random() - r * 0.3, 2), "plain", solid(lin(rng.choice(["#e88a6a", "#f2c14e", "#f7ead2", "#d9688a"]))))
	for i in range(3):
		a = 0.6 + i * 2.1
		x, y = math.cos(a) * 0.29, math.sin(a) * 0.29
		b.add(lathe([(0.0, 1.085), (0.03, 1.085), (0.006, 1.095), (0.006, 1.16), (0.03, 1.19), (0.036, 1.26), (0.0, 1.235)], 10, x, y), "glass", solid(lin("#f0d79a")))
	b.finish()


def stove():
	"""Le grand fourneau (2,4 m) : fonte noire, barre de laiton, marmites qui fument, casseroles de cuivre pendues."""
	b = Builder("gm_stove_0", 467, smooth_angle=0.7)
	box(b, 0, 0, 0, 2.4, 0.8, 0.88, lin("#23262e"), "paint", 0.03)
	box(b, 0, 0, 0.88, 2.44, 0.84, 0.05, STEEL_D, "metal", 0.012)
	for x in (-0.8, 0.0, 0.8):
		box(b, x, -0.41, 0.2, 0.62, 0.02, 0.46, lin("#30343e"), "metal", 0.02)
		b.add(tube([(x - 0.24, -0.45, 0.72), (x + 0.24, -0.45, 0.72)], [0.014, 0.014], 8), "metal", solid(BRASS))
		for k in (-0.16, 0.16):
			b.add(ball(0.025, x + k, -0.43, 0.8, 2), "metal", solid(BRASS))
	b.add(tube([(-1.24, -0.5, 0.9), (1.24, -0.5, 0.9)], [0.018, 0.018], 8), "metal", solid(BRASS))
	for x, y, r, h, c in ((-0.85, 0.05, 0.22, 0.3, COPPER), (-0.25, -0.08, 0.17, 0.2, STEEL), (0.3, 0.1, 0.2, 0.16, COPPER), (0.88, 0.0, 0.24, 0.34, STEEL)):
		b.add(lathe([(0.0, 0.93), (r, 0.93), (r * 1.02, 0.93 + h), (r * 0.93, 0.93 + h), (r * 0.9, 0.93 + h * 0.8), (0.0, 0.93 + h * 0.78)], 22, x, y), "metal", solid(c))
		b.add(lathe([(0.0, 0.93 + h * 0.8), (r * 0.9, 0.93 + h * 0.8), (0.0, 0.94 + h * 0.8)], 18, x, y), "plain", solid(lin("#b5562f" if r > 0.19 else "#d9b25a")))
	# La crémaillère et ses casseroles.
	b.add(tube([(-1.1, 0.3, 1.95), (1.1, 0.3, 1.95)], [0.02, 0.02], 8), "metal", solid(IRON))
	for i in range(6):
		x = -0.95 + i * 0.38
		r = 0.15 - 0.012 * i
		b.add(moved(lathe([(0.0, 0.0), (r, 0.0), (r * 1.05, 0.1), (r * 0.96, 0.1), (r * 0.92, 0.02), (0.0, 0.02)], 18), Matrix.Translation((x, 0.24, 1.5)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(COPPER))
		b.add(tube([(x, 0.25, 1.5 + r), (x, 0.28, 1.93)], [0.012, 0.01], 6), "metal", solid(IRON))
	for x in (-1.1, 1.1):
		b.add(tube([(x, 0.38, 0.9), (x, 0.38, 1.9), (x, 0.3, 1.95)], [0.02, 0.02, 0.02], 8), "metal", solid(IRON))
	b.finish()


def pass_counter():
	"""Le passe-plat des serveurs (2,2 m) : inox, assiettes dressées sous leurs lampes."""
	b = Builder("gm_pass_0", 468, smooth_angle=0.7)
	box(b, 0, 0, 0, 2.2, 0.7, 0.86, STEEL, "metal", 0.02)
	box(b, 0, -0.355, 0.1, 2.0, 0.02, 0.66, scale_col(STEEL, 0.86), "metal", 0.02)
	box(b, 0, 0, 0.86, 2.26, 0.76, 0.05, lin("#e6e8ea"), "metal", 0.014)
	for i in range(4):
		x = -0.8 + i * 0.36
		b.add(lathe([(0.0, 0.915), (0.1, 0.915), (0.15, 0.93), (0.0, 0.922)], 20, x, -0.05), "plain", solid(WHITE))
		b.add(ball(0.05, x - 0.02, -0.05, 0.95, 2), "plain", solid(lin(["#c9574a", "#d8a35a", "#8fae5a", "#c97a4a"][i])))
		b.add(ball(0.03, x + 0.05, -0.02, 0.945, 2), "plain", solid(lin("#6f9a4a")))
	b.finish()


def suit_rail():
	"""La tenue de serveur, repassée, sur son portant à roulettes : gilet aubergine, chemise, pantalon noir."""
	b = Builder("gm_suit_0", 469, smooth_angle=0.9)
	for x in (-0.42, 0.42):
		b.add(tube([(x, 0, 0.08), (x, 0, 1.62)], [0.018, 0.018], 8), "metal", solid(BRASS))
		b.add(tube([(x, -0.2, 0.08), (x, 0.2, 0.08)], [0.018, 0.018], 8), "metal", solid(BRASS_D))
		for y in (-0.2, 0.2):
			b.add(ball(0.035, x, y, 0.035, 2), "plain", solid(DARK))
	b.add(tube([(-0.42, 0, 1.62), (0.42, 0, 1.62)], [0.02, 0.02], 8), "metal", solid(BRASS))
	for x, c in ((-0.26, None), (0.24, 1)):
		b.add(tube([(x, 0, 1.63), (x, 0, 1.55)], [0.008, 0.008], 6), "metal", solid(STEEL))
		if c is None:
			# Des chemises qui attendent leur client.
			for k in range(3):
				box(b, x - 0.05 + k * 0.075, 0, 0.98, 0.05, 0.36, 0.56, scale_col(lin(["#dfe6ee", "#f1d9c4", "#d6e4d2"][k]), 0.98), "plain", 0.024)
			continue
		b.add(tube([(x, -0.17, 1.47), (x, 0, 1.54), (x, 0.17, 1.47)], [0.014, 0.014, 0.014], 8), "wood", solid(WALNUT))
	# La tenue, de face, accrochée devant.
	f = -0.2
	box(b, 0.14, f, 0.92, 0.4, 0.1, 0.56, WHITE, "plain", 0.05)
	box(b, 0.14, f - 0.02, 0.9, 0.36, 0.1, 0.44, lin("#6d2a44"), "plain", 0.045)
	box(b, 0.14, f - 0.068, 1.12, 0.1, 0.012, 0.22, WHITE, "plain", 0.006)
	for z in (0.98, 1.05):
		b.add(ball(0.014, 0.14, f - 0.076, z, 2), "metal", solid(BRASS))
	for sx in (-1, 1):
		b.add(moved(rbox(-0.022, 0.022, -0.01, 0.01, -0.013, 0.013, 0.008, 2), Matrix.Translation((0.14 + sx * 0.028, f - 0.08, 1.41))), "plain", solid(DARK))
		box(b, 0.14 + sx * 0.2, f + 0.01, 0.95, 0.07, 0.08, 0.5, scale_col(WHITE, 0.94), "plain", 0.034)
		box(b, 0.14 + sx * 0.085, f + 0.02, 0.36, 0.14, 0.07, 0.6, lin("#2a2832"), "plain", 0.03)
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for make in (mirabelle, plinth, bell, cloche, toque, flute, stand, stove, pass_counter, suit_rail):
		make()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
