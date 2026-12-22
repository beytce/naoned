# Habillage « maquette » de la rue témoin (étape 32) : plantes grimpantes, jarres, agrumes en pot, stores
# de fenêtre, enseignes en drapeau. Tout est sculpté par script dans Blender, rien d'importé.
# Repère : le mur est le plan y = 0, l'avant de l'objet regarde vers -y (comme le kit de façade).
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Vector, Matrix, noise
import plants
import emblems
from plants import Builder, blob, branch, cone, crown, bark_color, foliage_color, lin, mix, scale_col, solid

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "refit_kit.glb"
BARK = (lin("#5a4232"), lin("#8d6d50"))
GREEN = (lin("#2f4a22"), lin("#8a9c46"))
IVY = (lin("#27401f"), lin("#6f8a3c"))
CLAY = "#b5643c"


def box(w, d, h, xf, bevel=0.03):
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((w, d, h, 1)))
	if bevel > 0:
		bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.6)
	bm.transform(xf)
	return bm


def lathe(profile, seg, xf):
	"""Objet tourné (jarre) : profile = [(rayon, hauteur), …] de bas en haut."""
	bm = bmesh.new()
	rings = []
	for rad, z in profile:
		rings.append([bm.verts.new((math.cos(k * math.tau / seg) * rad, math.sin(k * math.tau / seg) * rad, z)) for k in range(seg)])
	for a, b in zip(rings, rings[1:]):
		for k in range(seg):
			bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
	bm.faces.new(list(reversed(rings[0])))
	bm.transform(xf)
	return bm


def path_point(path, t):
	"""Point à la fraction t d'une ligne brisée."""
	lens = [(b - a).length for a, b in zip(path, path[1:])]
	d = t * sum(lens)
	for a, b, l in zip(path, path[1:], lens):
		if d <= l:
			return a.lerp(b, d / l)
		d -= l
	return path[-1]


def petal(s, xf, out=None):
	"""Fleur vue de loin : petit octaèdre (8 triangles), assez pour un bouquet. out : on ne garde que les
	faces tournées de ce côté (l'autre moitié est dans le feuillage)."""
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=4, v_segments=2, radius=s * 1.12)
	bm.transform(xf)
	if out is not None:
		bm.normal_update()
		bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.dot(out) < -0.25], context="FACES")
	return bm


def leafy(b, clumps, greens, r, wall=False, bumps=0.34, freq=2.6):
	"""Touffes de feuillage sans leurs faces cachées : celles qui sont enfouies dans une autre touffe et,
	contre un mur (wall), celles qui le regardent. Même image, deux fois moins de triangles.
	clumps : [(matrice, rayon)]."""
	inv = [(m.inverted(), rad) for m, rad in clumps]
	for k, (m, rad) in enumerate(clumps):
		bm = blob(rad, 1, m, r, bumps, 1.0, freq)
		bm.normal_update()
		gone = []
		for f in bm.faces:
			c = f.calc_center_median()
			if (wall and f.normal.y > 0.3) or any(j != k and (q @ c).length < rj * 0.84 for j, (q, rj) in enumerate(inv)):
				gone.append(f)
		if len(gone) < len(bm.faces):
			bmesh.ops.delete(bm, geom=gone, context="FACES")
			b.add(bm, "leaves", foliage_color(greens[0], greens[1], r))


def climber(name, seed, path, width, clumps, blooms, greens=GREEN, start=0.25):
	"""Plante grimpante plaquée au mur : tige ligneuse, coussins de feuilles serrés, bouquets de fleurs
	posés dessus (matériau « flower » en blanc cassé : la couleur se choisit dans le jeu)."""
	b = Builder(name, seed)
	r = b.rng
	path = [Vector(p) for p in path]
	col = bark_color(*BARK)
	for k, (p, q) in enumerate(zip(path, path[1:])):
		ra = max(0.03, 0.085 - k * 0.018)
		branch(b, p, q + (q - p) * 0.03, ra, max(0.025, ra - 0.016), col)
	plants.CROWN["r"] = 0.0
	spots = []
	for k in range(clumps):
		t = start + (1.0 - start) * (k + r.uniform(0.1, 0.9)) / clumps
		p = path_point(path, t)
		w = width * (0.35 + 0.75 * math.sin(math.pi * min(1.0, 0.18 + t * 0.72)))
		c = p + Vector((r.uniform(-w, w), -r.uniform(0.02, 0.14), r.uniform(-w, w) * 0.8))
		c.z = max(0.35, c.z)
		rad = r.uniform(0.24, 0.4) * (0.8 + 0.3 * w)
		spots.append((c, rad))
	leafy(b, [(Matrix.Translation(c) @ Matrix.Diagonal((1.15, 0.62, 0.95, 1)), rad) for c, rad in spots], greens, r, True)
	for k in range(blooms):
		c, rad = spots[int(r.random() ** 0.8 * len(spots)) % len(spots)]
		a = r.uniform(0, math.tau)
		e = r.uniform(-0.25, 1.1)
		# Du côté de la lumière : devant et dessus.
		d = Vector((math.cos(a) * math.cos(e), -abs(math.sin(a) * math.cos(e)) - 0.15, math.sin(e))).normalized()
		p = c + Vector((d.x * 1.12, d.y * 0.72, d.z * 0.95)) * rad
		tone = r.uniform(0.62, 1.0)
		s = r.uniform(0.07, 0.125)
		def shade(co, n, tone=tone):
			up = max(0.0, min(1.0, n.z * 0.5 + 0.55))
			return scale_col([1.0, 1.0, 1.0], tone * (0.55 + 0.45 * up))
		b.add(petal(s, Matrix.Translation(p) @ Matrix.Rotation(r.uniform(0, 3), 4, "Z") @ Matrix.Rotation(r.uniform(-0.6, 0.6), 4, "X") @ Matrix.Diagonal((1.1, 0.9, 0.9, 1)), d), "flower", shade)
	return b.finish()


def jar(b, scale, color=CLAY, xf=Matrix()):
	c = lin(color)
	prof = [(0.17, 0.0), (0.25, 0.1), (0.33, 0.3), (0.32, 0.47), (0.24, 0.58), (0.22, 0.62), (0.28, 0.66), (0.28, 0.7), (0.23, 0.7), (0.21, 0.62)]
	b.add(lathe([(x * scale, z * scale) for x, z in prof], 16, xf), "stone",
		lambda co, n: scale_col(c, (0.72 + 0.36 * min(1.0, co.z / (0.7 * scale))) * (0.94 + 0.12 * noise.noise(co * 6.0))))


def jar_bush(name, seed, color, blooms, greens=GREEN):
	b = Builder(name, seed)
	r = b.rng
	jar(b, 1.0, color)
	spots = [Vector((math.cos(k * math.tau / 5) * 0.2, math.sin(k * math.tau / 5) * 0.2, 0.86)) for k in range(5)] + [Vector((0, 0, 1.06))]
	leafy(b, [(Matrix.Translation(p) @ Matrix.Diagonal((1, 1, 0.9, 1)), 0.24) for p in spots], greens, r)
	for k in range(blooms):
		a = r.uniform(0, math.tau)
		e = r.uniform(0.0, 1.35)
		p = Vector((math.cos(a) * math.cos(e) * 0.42, math.sin(a) * math.cos(e) * 0.42, 0.9 + math.sin(e) * 0.4))
		b.add(petal(r.uniform(0.05, 0.08), Matrix.Translation(p) @ Matrix.Rotation(r.uniform(0, 3), 4, "Z"), p - Vector((0, 0, 0.9))), "flower", solid(scale_col([1, 1, 1], r.uniform(0.7, 1.0))))
	return b.finish()


def citrus(name, seed, fruit):
	"""Oranger ou citronnier en jarre, taillé en boule."""
	b = Builder(name, seed)
	r = b.rng
	jar(b, 1.1)
	branch(b, Vector((0, 0, 0.65)), Vector((0.03, 0.02, 1.35)), 0.055, 0.04, bark_color(*BARK))
	greens = (lin("#254021"), lin("#7d9440"))
	crown((0, 0, 1.7), 0.62)
	spots = []
	for k in range(13):
		a = k * 2.4
		z = 1.0 - 2.0 * (k + 0.5) / 13
		m = math.sqrt(1 - z * z)
		p = Vector((math.cos(a) * m * 0.32, math.sin(a) * m * 0.32, 1.72 + z * 0.3))
		spots.append((Matrix.Translation(p) @ Matrix.Diagonal((1, 1, 0.95, 1)), 0.26))
	leafy(b, spots, greens, r)
	plants.CROWN["r"] = 0.0
	for k in range(11):
		a = r.uniform(0, math.tau)
		e = r.uniform(-0.5, 1.0)
		p = Vector((math.cos(a) * math.cos(e) * 0.56, math.sin(a) * math.cos(e) * 0.56, 1.72 + math.sin(e) * 0.5))
		b.add(blob(0.075, 0, Matrix.Translation(p), r, 0.0), "plain", solid(scale_col(lin(fruit), r.uniform(0.85, 1.05))))
	return b.finish()


def spill(name, seed, blooms):
	"""Touffe qui déborde d'un balcon ou d'un acrotère et retombe devant : 1,6 m de large."""
	b = Builder(name, seed)
	r = b.rng
	spots = []
	for k in range(11):
		x = -0.7 + 1.4 * k / 10
		z = -r.uniform(0.0, 0.62) * (0.6 + 0.4 * math.sin(k * 1.9)) + 0.05
		for q in (Vector((x, -0.02, 0.08)), Vector((x, -0.13, z))):
			rad = r.uniform(0.15, 0.22)
			spots.append((q, rad))
	leafy(b, [(Matrix.Translation(q) @ Matrix.Diagonal((1.1, 0.8, 1.0, 1)), rad) for q, rad in spots], GREEN, r, True, 0.36, 2.8)
	for k in range(blooms):
		c, rad = r.choice(spots)
		a = r.uniform(math.pi, math.tau)
		e = r.uniform(-0.3, 1.0)
		p = c + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e) * 0.85, math.sin(e))) * rad * 1.05
		b.add(petal(r.uniform(0.05, 0.085), Matrix.Translation(p) @ Matrix.Rotation(r.uniform(0, 3), 4, "Z"), p - c), "flower", solid(scale_col([1, 1, 1], r.uniform(0.65, 1.0))))
	return b.finish()


def window_awning(name):
	"""Petit store de fenêtre en toile, bord festonné : 1,5 m de large, accroché en haut (z = 0)."""
	b = Builder(name, 5)
	n = 8
	w = 1.5
	for k in range(n):
		x0 = -w / 2 + w * k / n
		x1 = x0 + w / n
		bm = bmesh.new()
		pts = [(0.0, 0.0), (-0.3, -0.13), (-0.62, -0.42), (-0.66, -0.52)]
		rows = []
		for i, (y, z) in enumerate(pts):
			drop = -0.09 if i == 3 else 0.0
			rows.append([bm.verts.new((x0, y, z)), bm.verts.new(((x0 + x1) / 2, y - (0.01 if i else 0), z + drop)), bm.verts.new((x1, y, z))])
		for a, c in zip(rows, rows[1:]):
			for i in range(2):
				bm.faces.new((a[i], a[i + 1], c[i + 1], c[i]))
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		bmesh.ops.recalc_face_normals(bm, faces=[])
		b.add(bm, "paint" if k % 2 == 0 else "stone", solid([1, 1, 1] if k % 2 == 0 else lin("#e8dcc0")))
	b.add(box(w + 0.04, 0.06, 0.08, Matrix.Translation((0, -0.03, 0.02))), "metal", solid(lin("#4a3d38")))
	return b.finish()


def hanging_sign(name, seed, shape):
	"""Enseigne en drapeau : potence en fer, disque de bois peint et un objet sculpté (pain, tasse, part, feuille)."""
	b = Builder(name, seed, smooth_angle=0.7)
	r = b.rng
	iron = solid(lin("#2e2a2c"))
	b.add(box(0.05, 0.95, 0.05, Matrix.Translation((0, -0.47, 0.0)), 0.01), "metal", iron)
	b.add(box(0.04, 0.62, 0.04, Matrix.Translation((0, -0.24, -0.2)) @ Matrix.Rotation(math.radians(38), 4, "X"), 0.01), "metal", iron)
	turn = Matrix.Translation((0, -0.6, -0.45)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
	b.add(cone(0.36, 0.36, 0.09, 20, turn @ Matrix.Translation((0, 0, -0.045))), "paint", solid([1, 1, 1]))
	b.add(cone(0.31, 0.31, 0.11, 20, turn @ Matrix.Translation((0, 0, -0.055))), "stone", solid(lin("#eadfc6")))
	for y in (-0.42, -0.78):
		b.add(cone(0.012, 0.012, 0.13, 4, Matrix.Translation((0, y, -0.15))), "metal", iron)
	for s in (-1, 1):
		face = Matrix.Translation((s * 0.06, -0.6, -0.45))
		def at(y, z, m):
			return face @ Matrix.Translation((0, y, z)) @ m
		if shape == "bread":
			crust = lambda co, n: mix(lin("#9a5a24"), lin("#d99a4a"), max(0.0, min(1.0, n.z * 0.5 + 0.5)))
			b.add(blob(0.2, 1, at(0, 0, Matrix.Rotation(0.5, 4, "X") @ Matrix.Diagonal((0.35, 1.1, 0.5, 1))), r, 0.05), "plain", crust)
			for k in (-1, 0, 1):
				b.add(blob(0.05, 0, at(k * 0.1, 0.03 + k * 0.05, Matrix.Diagonal((1.4, 0.35, 1.3, 1))), r, 0.0), "plain", solid(lin("#f0cf92")))
		elif shape == "cup":
			c = solid(lin("#7a2c28"))
			b.add(cone(0.1, 0.16, 0.2, 14, at(0.02, -0.12, Matrix.Diagonal((0.35, 1, 1, 1)))), "plain", c)
			b.add(cone(0.2, 0.2, 0.025, 14, at(0.02, -0.15, Matrix.Diagonal((0.35, 1, 1, 1)))), "plain", c)
			b.add(blob(0.05, 0, at(-0.17, 0.0, Matrix.Diagonal((0.5, 1, 1.3, 1))), r, 0.0), "plain", c)
			for k in (-1, 1):
				b.add(blob(0.03, 0, at(0.02 + k * 0.05, 0.16, Matrix.Diagonal((0.5, 0.7, 2.2, 1))), r, 0.0), "plain", solid(lin("#b9a68a")))
		elif shape == "slice":
			b.add(cone(0.24, 0.0, 0.05, 3, at(0, 0, Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(math.pi, 4, "Z"))), "plain", solid(lin("#dfa23f")))
			for y, z in ((0.05, 0.05), (-0.06, 0.06), (0.0, -0.06)):
				b.add(blob(0.04, 0, at(y, z, Matrix.Diagonal((0.9, 1, 1, 1))), r, 0.0), "plain", solid(lin("#a5301f")))
		else:
			b.add(blob(0.19, 1, at(0, 0, Matrix.Rotation(0.7, 4, "X") @ Matrix.Diagonal((0.25, 0.5, 1.15, 1))), r, 0.05), "plain",
				lambda co, n: mix(lin("#5c3a1c"), lin("#a8742f"), max(0.0, min(1.0, n.z * 0.5 + 0.5))))
	return b.finish()


def rope_lamp(name):
	"""Lanterne ronde suspendue (terrasses) : crochet, cage en fer, globe miel."""
	b = Builder(name, 3, smooth_angle=0.8)
	iron = solid(lin("#2e2a2c"))
	b.add(cone(0.012, 0.012, 0.3, 4, Matrix.Translation((0, 0, -0.3))), "metal", iron)
	b.add(cone(0.15, 0.05, 0.1, 8, Matrix.Translation((0, 0, -0.38))), "metal", iron)
	b.add(blob(0.13, 1, Matrix.Translation((0, 0, -0.5)), b.rng, 0.0, 1.15), "lamp", solid(lin("#ffd08a")))
	b.add(cone(0.1, 0.1, 0.03, 8, Matrix.Translation((0, 0, -0.68))), "metal", iron)
	return b.finish()


def cat(name, seed, fur):
	"""Chat roulé en boule, posé au soleil."""
	b = Builder(name, seed)
	r = b.rng
	c = lambda co, n: mix(scale_col(lin(fur), 0.6), lin(fur), max(0.0, min(1.0, n.z * 0.6 + 0.5)))
	b.add(blob(0.2, 2, Matrix.Translation((0, 0, 0.1)) @ Matrix.Diagonal((1.15, 0.9, 0.62, 1)), r, 0.04), "plain", c)
	b.add(blob(0.1, 2, Matrix.Translation((0.15, -0.12, 0.14)) @ Matrix.Diagonal((1, 1, 0.85, 1)), r, 0.0), "plain", c)
	for s in (-1, 1):
		b.add(cone(0.035, 0.0, 0.07, 4, Matrix.Translation((0.15 + s * 0.05, -0.1, 0.2))), "plain", c)
	for k in range(7):
		a = 2.2 + k * 0.32
		b.add(blob(0.045, 1, Matrix.Translation((math.cos(a) * 0.25, math.sin(a) * 0.2, 0.05)), r, 0.0), "plain", c)
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	# Arche au-dessus d'une porte (pied à x = 0, part vers +x) ; colonne ; ruban sous la corniche.
	climber("climb_arch_0", 11, [(0, -0.16, 0), (0.08, -0.14, 1.5), (0.0, -0.13, 2.8), (0.8, -0.13, 3.45), (2.1, -0.13, 3.6), (3.3, -0.13, 3.35)], 0.5, 27, 150)
	climber("climb_tall_0", 12, [(0, -0.16, 0), (0.1, -0.14, 1.6), (-0.08, -0.13, 3.3), (0.12, -0.13, 5.0), (0.35, -0.13, 6.0)], 0.62, 27, 150)
	climber("climb_tall_1", 13, [(0, -0.16, 0), (-0.1, -0.14, 1.8), (0.1, -0.13, 3.4), (0.7, -0.13, 4.4), (1.5, -0.13, 4.9)], 0.55, 25, 130)
	climber("climb_ivy_0", 14, [(0, -0.12, 0), (0.1, -0.1, 1.4), (-0.1, -0.1, 3.0), (0.2, -0.1, 4.4)], 0.8, 30, 0, IVY, 0.05)
	jar_bush("jar_bush_0", 21, CLAY, 26)
	jar_bush("jar_bush_1", 22, "#9c5236", 0, IVY)
	jar_bush("jar_bush_2", 23, "#c98a5a", 30)
	citrus("citrus_0", 31, "#e8892a")
	citrus("citrus_1", 32, "#e6c23c")
	spill("spill_0", 41, 60)
	spill("spill_1", 42, 26)
	window_awning("window_awning_0")
	for k, s in enumerate(("bread", "cup", "slice", "leaf")):
		hanging_sign("sign_%s_0" % s, 60 + k, s)
	rope_lamp("rope_lamp_0")
	cat("cat_0", 71, "#c98444")
	cat("cat_1", 72, "#5a5058")
	emblems.build()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
