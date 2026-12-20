# Éléments de façade de Port-Mirabelle, modelés dans Blender par script (aucun modèle importé).
# Lancer : tools/blender/build.sh  (ou : python buildings.py <sortie.glb> avec le module bpy)
#
# Chaque élément est un objet nommé (window_0, shutters_0, door_0…), posé contre un mur :
# le mur est le plan y = 0 de Blender, l'élément dépasse vers -y (devant le mur, soit +z dans
# Godot), son origine est en bas au milieu de l'ouverture. Pas de face arrière (contre le mur).
# Matériaux (le jeu choisit le motif du shader et la teinte selon leur nom) :
#   stone (encadrements, appuis), joinery (menuiseries peintes), glass (vitres, s'allument la nuit),
#   shutter (volets : blancs, teintés par maison), door (porte : teintée par maison),
#   metal (fer forgé, gouttières), tile (tuiles), plain (le reste), leaves / flower (jardinières).
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, mix, scale_col, solid, blob, foliage_color, Builder  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "building_kit.glb"


def box(x0, x1, y0, y1, z0, z1, back=False, bottom=True):
	"""Pavé à arêtes vives entre deux coins. Sans face arrière (y1 = côté du mur) sauf back."""
	bm = bmesh.new()
	v = [bm.verts.new((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
	# Indices : bit 0 = x, bit 1 = y, bit 2 = z.
	faces = [
		(0, 1, 5, 4),  # devant (y0)
		(2, 6, 7, 3),  # derrière (y1)
		(0, 4, 6, 2),  # gauche
		(1, 3, 7, 5),  # droite
		(4, 5, 7, 6),  # dessus
		(0, 2, 3, 1),  # dessous
	]
	for i, f in enumerate(faces):
		if i == 1 and not back:
			continue
		if i == 5 and not bottom:
			continue
		bm.faces.new([v[k] for k in f])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def plate(x0, x1, y, z0, z1):
	"""Simple plaque verticale tournée vers -y (vers la rue) : deux triangles."""
	bm = bmesh.new()
	v = [bm.verts.new(p) for p in ((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1))]
	f = bm.faces.new(v)
	f.normal_update()
	if f.normal.y > 0:
		f.normal_flip()
	return bm


def shaded(c, top=1.06, bottom=0.82, z0=0.0, z1=1.0):
	"""Couleur un peu plus sombre en bas qu'en haut (occlusion douce), faces de côté légèrement ombrées."""
	def fn(co, n):
		t = 0.0 if z1 == z0 else max(0.0, min(1.0, (co.z - z0) / (z1 - z0)))
		k = bottom + (top - bottom) * t
		if abs(n.x) > 0.6:
			k *= 0.9
		if n.z < -0.6:
			k *= 0.75
		return scale_col(c, k)
	return fn


STONE = lin("#ddd5c6")
JOINERY = lin("#ece9e2")
GLASS = lin("#586773")
WHITE = lin("#f4f4f4")
IRON = lin("#2c2e31")


def surround(b, w, h, depth=0.07, band=0.13, sill=True):
	"""Encadrement de pierre (jambages, linteau) et appui saillant."""
	b.add(box(-w / 2 - band, -w / 2, -depth, 0, 0, h + band, bottom=False), "stone", shaded(STONE, z1=h))
	b.add(box(w / 2, w / 2 + band, -depth, 0, 0, h + band, bottom=False), "stone", shaded(STONE, z1=h))
	b.add(box(-w / 2, w / 2, -depth, 0, h, h + band, bottom=True), "stone", shaded(STONE, 1.08, 0.9, h, h + band))
	if sill:
		b.add(box(-w / 2 - band - 0.04, w / 2 + band + 0.04, -depth - 0.08, 0, -0.07, 0.0), "stone", shaded(STONE, 1.1, 0.8, -0.07, 0.0))


def glass(b, w, h, y=-0.01):
	b.add(plate(-w / 2, w / 2, y, 0, h), "glass",
		lambda co, n: mix(GLASS, lin("#8a9aa6"), max(0.0, min(1.0, co.z / h)) ** 2 * 0.6))


def casement(b, w, h, rail=0.06, y=-0.025, bars=True):
	"""Menuiserie : cadre, montant central et petits bois (fenêtre à deux battants, à la française).
	Des plaques posées devant la vitre : assez pour la vue de dessus, peu de triangles."""
	c = shaded(JOINERY, 1.04, 0.9, 0, h)
	b.add(plate(-w / 2, w / 2, y, 0, rail), "joinery", c)
	b.add(plate(-w / 2, w / 2, y, h - rail, h), "joinery", c)
	b.add(plate(-w / 2, -w / 2 + rail, y, rail, h - rail), "joinery", c)
	b.add(plate(w / 2 - rail, w / 2, y, rail, h - rail), "joinery", c)
	b.add(plate(-rail / 2, rail / 2, y - 0.005, rail, h - rail), "joinery", c)
	if bars:
		# Petits bois : trois carreaux par battant.
		for k in (1, 2):
			z = rail + (h - 2 * rail) * k / 3
			b.add(plate(-w / 2 + rail, w / 2 - rail, y + 0.004, z - 0.016, z + 0.016), "joinery", c)


def window(name, w, h, guard=False):
	"""Fenêtre à la française dans son encadrement de pierre (guard : garde-corps en fer forgé)."""
	b = Builder(name, 1, flat=True)
	surround(b, w, h, sill=not guard)
	glass(b, w, h)
	casement(b, w, h, bars=h > 1.0)
	if guard:
		# Appui de pierre plus large et garde-corps à barreaux.
		b.add(box(-w / 2 - 0.2, w / 2 + 0.2, -0.22, 0, -0.1, 0.0), "stone", shaded(STONE, 1.1, 0.8, -0.1, 0.0))
		gz = 0.95
		b.add(box(-w / 2 - 0.05, w / 2 + 0.05, -0.2, -0.17, gz - 0.04, gz), "metal", solid(IRON))
		b.add(box(-w / 2 - 0.05, w / 2 + 0.05, -0.2, -0.17, 0.08, 0.11), "metal", solid(IRON))
		n = 7
		for k in range(n):
			x = -w / 2 + w * (k + 0.5) / n
			b.add(box(x - 0.012, x + 0.012, -0.195, -0.175, 0.0, gz), "metal", solid(IRON))
	return b.finish()


def shutters(name, w, h, louvres=True):
	"""Paire de volets ouverts à plat contre le mur, de part et d'autre de la fenêtre (origine au
	milieu de la fenêtre). Persiennes : lames en dents de scie. Blanc : la maison choisit la teinte."""
	b = Builder(name, 2, flat=True)
	leaf = w / 2 + 0.02
	for side in (-1, 1):
		x0 = side * (w / 2 + 0.14)
		x1 = x0 + side * leaf
		xa, xb = min(x0, x1), max(x0, x1)
		c = shaded(WHITE, 1.04, 0.86, 0, h)
		# Corps du volet, puis les lames par-dessus (persiennes) ou deux barres (volet plein).
		b.add(box(xa, xb, -0.035, 0, 0, h), "shutter", c)
		if louvres:
			# Lames inclinées : un seul ruban en dents de scie (deux faces par lame).
			bm = bmesh.new()
			n = 8
			z0, z1 = 0.08, h - 0.08
			step = (z1 - z0) / n
			rows = []
			for k in range(n + 1):
				z = z0 + step * k
				rows.append((z, -0.036))
				if k < n:
					rows.append((z + step * 0.85, -0.065))
			prev = None
			for z, y in rows:
				cur = (bm.verts.new((xa + 0.06, y, z)), bm.verts.new((xb - 0.06, y, z)))
				if prev:
					bm.faces.new((prev[0], prev[1], cur[1], cur[0]))
				prev = cur
			for f in bm.faces:
				f.normal_update()
				if f.normal.y > 0:
					f.normal_flip()
			b.add(bm, "shutter", lambda co, n: scale_col(WHITE, 0.98 if n.z > 0.2 else 0.72))
		else:
			for z in (0.3, h - 0.3):
				b.add(box(xa + 0.08, xb - 0.08, -0.06, -0.035, z - 0.04, z + 0.04), "shutter", c)
	return b.finish()


def door(name, w=1.1, h=2.3, double=False):
	"""Porte d'entrée en bois peint (teintée par maison), encadrement de pierre, imposte vitrée, seuil."""
	b = Builder(name, 3, flat=True)
	top = h + 0.45
	surround(b, w, top, depth=0.09, band=0.16, sill=False)
	# Seuil de pierre.
	b.add(box(-w / 2 - 0.2, w / 2 + 0.2, -0.32, 0, -0.16, 0.0), "stone", shaded(STONE, 1.08, 0.82, -0.16, 0.0))
	# Imposte vitrée au-dessus de la porte.
	b.add(box(-w / 2, w / 2, -0.03, 0, h, h + 0.06), "joinery", solid(JOINERY))
	b.add(box(-w / 2, w / 2, -0.015, 0, h + 0.06, top), "glass", solid(GLASS))
	b.add(box(-0.015, 0.015, -0.035, 0, h + 0.06, top), "joinery", solid(JOINERY))
	c = shaded(WHITE, 1.0, 0.85, 0, h)
	leaves = 2 if double else 1
	lw = w / leaves
	for k in range(leaves):
		x0 = -w / 2 + lw * k
		b.add(box(x0, x0 + lw, -0.04, 0, 0, h), "door", c)
		# Panneaux moulurés.
		for z0, z1 in ((0.18, h * 0.42), (h * 0.5, h - 0.15)):
			b.add(box(x0 + 0.12, x0 + lw - 0.12, -0.065, -0.04, z0, z1), "door", lambda co, n: scale_col(WHITE, 0.82 if n.z < -0.5 else 0.94))
	# Poignée en laiton.
	hx = 0.05 if double else w / 2 - 0.14
	b.add(box(hx - 0.02, hx + 0.02, -0.11, -0.04, 1.02, 1.12), "metal", solid(lin("#b08d4f")))
	return b.finish()


def balcony(name, w=1.7):
	"""Balcon : dalle de pierre sur deux consoles, garde-corps en fer forgé. Origine au pied de la porte-fenêtre."""
	b = Builder(name, 4, flat=True)
	d = 0.65
	b.add(box(-w / 2, w / 2, -d, 0, -0.12, 0.0), "stone", shaded(STONE, 1.08, 0.78, -0.12, 0.0))
	for x in (-w / 2 + 0.2, w / 2 - 0.2):
		b.add(box(x - 0.07, x + 0.07, -d + 0.12, 0, -0.42, -0.12), "stone", shaded(STONE, 1.0, 0.7, -0.42, -0.12))
	gz = 0.95
	for y0, y1, x0, x1 in ((-d + 0.02, -d + 0.05, -w / 2 + 0.03, w / 2 - 0.03),):
		b.add(box(x0, x1, y0, y1, gz - 0.04, gz), "metal", solid(IRON))
		b.add(box(x0, x1, y0, y1, 0.06, 0.09), "metal", solid(IRON))
	for x in (-w / 2 + 0.03, w / 2 - 0.06):
		b.add(box(x, x + 0.03, -d + 0.02, -0.02, gz - 0.04, gz), "metal", solid(IRON))
	n = 12
	for k in range(n + 1):
		x = -w / 2 + 0.04 + (w - 0.08) * k / n
		b.add(box(x - 0.011, x + 0.011, -d + 0.025, -d + 0.045, 0.0, gz), "metal", solid(IRON))
	for k in range(1, 5):
		y = -d + d * k / 5
		for x in (-w / 2 + 0.03, w / 2 - 0.03):
			b.add(box(x - 0.011, x + 0.011, y - 0.01, y + 0.01, 0.0, gz), "metal", solid(IRON))
	return b.finish()


def flowerbox(name, seed, color):
	"""Jardinière sous une fenêtre : bac de bois, géraniums retombants. Origine : bas de la fenêtre."""
	b = Builder(name, seed, flat=True)
	r = b.rng
	b.add(box(-0.5, 0.5, -0.3, -0.02, -0.25, -0.07), "plain", shaded(lin("#7a5a40"), 1.05, 0.75, -0.25, -0.07))
	base, light = lin("#3d5a2e"), lin("#86a052")
	for k in range(4):
		x = -0.36 + k * 0.24
		b.add(blob(0.16, 0, Matrix.Translation((x, -0.18, -0.02)) @ Matrix.Diagonal((1.2, 0.9, 0.8, 1)), r, 0.3, 1.0, 2.4),
			"leaves", foliage_color(base, light, r))
	fc = lin(color)
	for k in range(8):
		b.add(blob(0.05, 0, Matrix.Translation((r.uniform(-0.45, 0.45), r.uniform(-0.3, -0.12), r.uniform(0.02, 0.12))), r, 0.2),
			"flower", solid(scale_col(fc, r.uniform(0.85, 1.1))))
	return b.finish()


def chimney(name):
	"""Souche de cheminée en enduit, chapeau de tuiles. Origine : pied, posé sur le toit."""
	b = Builder(name, 5, flat=True)
	c = lin("#d8cdb9")
	b.add(box(-0.35, 0.35, -0.3, 0.3, 0, 1.3, back=True, bottom=False), "plain", shaded(c, 1.02, 0.82, 0, 1.3))
	b.add(box(-0.42, 0.42, -0.37, 0.37, 1.3, 1.42, back=True), "stone", solid(STONE))
	# Deux tuiles en bâtière sur le conduit.
	bm = bmesh.new()
	pts = [(-0.4, -0.3, 1.42), (0.4, -0.3, 1.42), (0.4, 0.0, 1.66), (-0.4, 0.0, 1.66), (-0.4, 0.3, 1.42), (0.4, 0.3, 1.42)]
	v = [bm.verts.new(p) for p in pts]
	bm.faces.new((v[0], v[1], v[2], v[3]))
	bm.faces.new((v[3], v[2], v[5], v[4]))
	bm.faces.new((v[0], v[3], v[4]))
	bm.faces.new((v[1], v[5], v[2]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "tile", solid(lin("#a8705e")))
	return b.finish()


def ac_unit(name):
	"""Climatiseur accroché au mur (ville du sud oblige). Origine : bas, contre le mur."""
	b = Builder(name, 6, flat=True)
	c = lin("#e4e3df")
	b.add(box(-0.42, 0.42, -0.32, -0.02, 0, 0.55), "plain", shaded(c, 1.04, 0.84, 0, 0.55))
	b.add(box(-0.3, 0.18, -0.335, -0.32, 0.08, 0.47), "plain", solid(lin("#9b9b98")))
	for x in (-0.36, 0.36):
		b.add(box(x - 0.02, x + 0.02, -0.34, 0, -0.06, 0.0), "metal", solid(IRON))
	return b.finish()


def lantern(name):
	"""Applique murale en fer (à côté des portes). Origine : point d'accroche."""
	b = Builder(name, 7, flat=True)
	b.add(box(-0.04, 0.04, -0.25, 0, -0.03, 0.03), "metal", solid(IRON))
	b.add(box(-0.1, 0.1, -0.36, -0.16, -0.3, -0.03), "glass", solid(lin("#e8d9a8")))
	b.add(box(-0.13, 0.13, -0.39, -0.13, -0.03, 0.03), "metal", solid(IRON))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	window("window_0", 0.95, 1.45)
	window("window_1", 0.95, 2.15, guard=True)
	window("window_small_0", 0.7, 0.9)
	shutters("shutters_0", 0.95, 1.45)
	shutters("shutters_1", 0.95, 2.15)
	shutters("shutters_flat_0", 0.95, 1.45, louvres=False)
	door("door_0")
	door("door_1", 1.5, 2.45, double=True)
	balcony("balcony_0")
	flowerbox("flowerbox_0", 20, "#c4334a")
	flowerbox("flowerbox_1", 21, "#d9748a")
	chimney("chimney_0")
	ac_unit("ac_0")
	lantern("lantern_0")
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects)
	print("exported", OUT, len(bpy.data.objects), "objects", tris, "triangles")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
