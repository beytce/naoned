# Matériel de la police (lot D) : hélicoptère (carlingue, rotor, rotor de queue) et herse,
# modelés dans Blender par script. Lancer : tools/blender/build.sh
# (ou : python police_kit.py <sortie.glb> avec le module bpy)
#
# Même esprit jouet que les voitures : formes pleines et arrondies, couleurs franches.
# Origine au sol (pour l'hélicoptère : sous les patins), z vers le haut, avant vers +x.
# Le rotor est à part (le jeu le fait tourner) : son axe passe par l'origine.
import math
import sys

import bpy
import bmesh
from mathutils import Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402
from vehicles import rbox, disc, tube  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "police_kit.glb"
WHITE = lin("#f4f1fb")
BLUE = lin("#2f55a8")
DARK = lin("#2b2f3a")
GLASS = lin("#8fb8d8")
RED = lin("#e0463c")
YELLOW = lin("#f2c230")
STEEL = lin("#9aa0ab")


def shade(c, z0=0.4, z1=2.6):
	"""Un peu plus sombre en bas et dessous (occlusion douce)."""
	def fn(co, n):
		t = max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		k = 0.74 + 0.26 * t
		if n.z < -0.5:
			k *= 0.75
		return scale_col(c, k)
	return fn


def plain(c):
	return lambda co, n: c


def heli_body():
	b = Builder("heli_body_0", 50, smooth_angle=0.8)
	# Carlingue bombée : cabine ronde devant, queue qui s'affine.
	b.add(rbox(-1.7, 1.6, -0.9, 0.9, 0.55, 2.35, 0.7, 4), "paint", shade(WHITE))
	# Bandeau bleu sur les flancs.
	for s in (-1, 1):
		b.add(rbox(-1.6, 1.3, s * 0.9 - 0.03, s * 0.9 + 0.03, 1.0, 1.3, 0.02, 1), "paint", plain(BLUE))
	# Bulle vitrée à l'avant, vitres de côté.
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=10, radius=1.0)
	bm.transform(Matrix.Translation((1.15, 0, 1.55)) @ Matrix.Diagonal((0.85, 0.82, 0.72, 1.0)))
	b.add(bm, "glass", plain(GLASS))
	for s in (-1, 1):
		b.add(rbox(-0.6, 0.6, s * 0.92 - 0.02, s * 0.92 + 0.02, 1.45, 2.05, 0.05, 1), "glass", plain(GLASS))
	# Poutre de queue, dérive et stabilisateur.
	b.add(tube((-1.5, 0, 1.65), (-5.6, 0, 1.95), 0.32), "paint", shade(WHITE))
	b.add(tube((-3.2, 0, 1.75), (-5.6, 0, 1.95), 0.18), "paint", plain(BLUE))
	b.add(rbox(-5.9, -5.2, -0.05, 0.05, 1.8, 3.0, 0.08, 2, taper=(0.25, 0.0, 0.0)), "paint", plain(BLUE))
	b.add(rbox(-5.3, -4.8, -0.8, 0.8, 1.85, 1.95, 0.04, 1), "paint", plain(WHITE))
	# Moyeu du rotor et capot moteur sur le toit.
	b.add(rbox(-1.1, 0.5, -0.5, 0.5, 2.2, 2.6, 0.2, 2), "paint", shade(WHITE))
	b.add(tube((0, 0, 2.55), (0, 0, 2.85), 0.14), "metal", plain(DARK))
	# Patins et leurs jambes.
	for s in (-1, 1):
		b.add(tube((-1.6, s * 0.95, 0.08), (1.6, s * 0.95, 0.08), 0.07), "metal", plain(DARK))
		b.add(tube((1.6, s * 0.95, 0.08), (1.85, s * 0.95, 0.25), 0.07), "metal", plain(DARK))
		for x in (-0.9, 0.9):
			b.add(tube((x, s * 0.95, 0.08), (x, s * 0.65, 0.65), 0.06), "metal", plain(DARK))
	# Feux : rouge et bleu sur le toit, projecteur sous le nez.
	b.add(rbox(-1.5, -1.3, -0.18, -0.02, 2.3, 2.42, 0.04, 1), "lamp", plain(RED))
	b.add(rbox(-1.5, -1.3, 0.02, 0.18, 2.3, 2.42, 0.04, 1), "lamp", plain(BLUE))
	b.add(disc(1.45, 0, 0.5, 0.2, 0.25, 12, "z"), "metal", plain(DARK))
	b.add(disc(1.45, 0, 0.36, 0.15, 0.05, 12, "z"), "lamp", plain(YELLOW))
	return b.finish()


def heli_rotor():
	"""Rotor principal : quatre pales (rayon 5 m), axe à l'origine."""
	b = Builder("heli_rotor_0", 51, smooth_angle=0.8)
	b.add(disc(0, 0, 0, 0.3, 0.18, 14, "z"), "metal", plain(DARK))
	for k in range(4):
		bm = rbox(0.2, 5.0, -0.17, 0.17, -0.03, 0.03, 0.03, 1)
		bm.transform(Matrix.Rotation(k * math.pi / 2, 4, "Z"))
		b.add(bm, "metal", plain(DARK))
		tip = rbox(4.6, 5.0, -0.18, 0.18, -0.035, 0.035, 0.03, 1)
		tip.transform(Matrix.Rotation(k * math.pi / 2, 4, "Z"))
		b.add(tip, "paint", plain(YELLOW))
	return b.finish()


def heli_tail_rotor():
	"""Rotor de queue : deux pales dans le plan vertical (axe y), à l'origine."""
	b = Builder("heli_tail_rotor_0", 52, smooth_angle=0.8)
	b.add(disc(0, 0, 0, 0.12, 0.1, 10, "y"), "metal", plain(DARK))
	for k in range(2):
		bm = rbox(-0.07, 0.07, -0.02, 0.02, 0.05, 0.75, 0.02, 1)
		bm.transform(Matrix.Rotation(k * math.pi, 4, "Y"))
		b.add(bm, "paint", plain(WHITE))
	return b.finish()


def spikes():
	"""Herse posée en travers de la route : bande dépliée de 4 m (en y), pointes d'acier."""
	b = Builder("spikes_0", 53, smooth_angle=0.6)
	for i in range(8):
		y = -2.0 + i * 0.5 + 0.25
		b.add(rbox(-0.18, 0.18, y - 0.22, y + 0.22, 0.0, 0.06, 0.02, 1), "paint", plain(YELLOW if i % 2 == 0 else DARK))
		for x in (-0.1, 0.1):
			for dy in (-0.12, 0.12):
				bm = bmesh.new()
				bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.035, radius2=0.0, depth=0.12,
					matrix=Matrix.Translation((x, y + dy, 0.12)))
				b.add(bm, "metal", plain(STEEL))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	heli_body()
	heli_rotor()
	heli_tail_rotor()
	spikes()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
