# Surveillance de la rue (étape 41, lot C) : la caméra des carrefours, pointée vers +x ; son bras part du mât (x = 0).
# → assets/models/watch_kit.glb. Lancer : tools/blender/build.sh (ou : python watch.py <sortie.glb>)
import math
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import Builder  # noqa: E402
from shapes import rbox, tube  # noqa: E402
from race import lathe  # noqa: E402
from moments import tone  # noqa: E402


def lying(bm, at=(0, 0, 0)):
	"""Une pièce tournée debout (z) couchée le long de x."""
	bm.transform(Matrix.Translation(at) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
	return bm


def pipe(b, pts, r, mat, col, seg=8):
	for a, c in zip(pts, pts[1:]):
		b.add(tube(a, c, r, seg), mat, col)


def arm():
	b = Builder("street_cam_arm_0", 61, smooth_angle=0.8)
	dark = tone("#33363c", 0, 0.4)
	steel = tone("#8c9198", 0, 0.4)
	# Deux colliers autour du mât, la platine, le bras coudé et sa jambe de force.
	for z in (-0.14, 0.12):
		b.add(lathe([(0.1, z), (0.115, z + 0.01), (0.115, z + 0.05), (0.1, z + 0.06)], 18), "metal", steel)
	b.add(rbox(0.08, 0.12, -0.07, 0.07, -0.2, 0.22, 0.012, 2), "plain", dark)
	pipe(b, [(0.1, 0, 0.12), (0.36, 0, 0.17), (0.62, 0, 0.13)], 0.03, "plain", dark, 12)
	pipe(b, [(0.1, 0, -0.12), (0.24, 0, 0.0), (0.4, 0, 0.15)], 0.018, "metal", steel)
	b.add(lathe([(0.05, 0.03), (0.062, 0.05), (0.062, 0.1), (0.04, 0.13)], 16, (0.62, 0, 0.0)), "metal", steel)
	# Le câble qui boucle jusqu'au boîtier.
	pipe(b, [(0.1, 0.05, -0.1), (0.2, 0.09, -0.2), (0.42, 0.08, -0.08), (0.6, 0.04, 0.04)], 0.011, "plain", tone("#1d1e22", 0, 0.2), 6)
	b.finish()


def head():
	b = Builder("street_cam_head_0", 62, smooth_angle=0.7)
	cream = tone("#e9e3d6", 0, 0.5)
	dark = tone("#26282e", 0, 0.4)
	# Le corps, sa casquette de pluie qui dépasse, l'objectif enfoncé et son œil bleu.
	b.add(rbox(-0.2, 0.34, -0.125, 0.125, -0.12, 0.12, 0.05, 4), "plain", cream)
	b.add(rbox(-0.23, 0.47, -0.155, 0.155, 0.105, 0.145, 0.018, 2), "plain", cream)
	for s in (-1, 1):
		b.add(rbox(-0.18, 0.4, s * 0.148 - 0.008, s * 0.148 + 0.008, 0.02, 0.125, 0.006, 1), "plain", cream)
	b.add(lying(lathe([(0.105, 0.0), (0.112, 0.02), (0.112, 0.075), (0.086, 0.082), (0.08, 0.04)], 22), (0.32, 0, 0)), "plain", dark)
	b.add(lying(lathe([(0.079, 0.0), (0.07, 0.022), (0.04, 0.036), (0.012, 0.04)], 18), (0.355, 0, 0)), "glass", tone("#274c6e", 0, 0.9))
	b.add(rbox(-0.12, 0.06, -0.03, 0.03, 0.13, 0.19, 0.015, 2), "metal", tone("#8c9198", 0, 0.4))
	# Une bande bleue de la ville sur le flanc.
	for s in (-1, 1):
		b.add(rbox(-0.12, 0.2, s * 0.126 - 0.004, s * 0.126 + 0.004, -0.03, 0.02, 0.003, 1), "plain", tone("#2f5d8c", 0, 0.5))
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	arm()
	head()
	bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
