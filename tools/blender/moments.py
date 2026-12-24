# Les objets des rencontres (étape 41) : ce que les gens de la rue ont dans les mains (« m_* », repère de la main : le bras
# pend vers -z, avant = +x) et ce qu'on trouve par terre ou sur la route (« o_* », origine au sol, avant vers +x).
# → assets/models/moments_kit.glb. Lancer : tools/blender/build.sh (ou : python moments.py <sortie.glb>)
# Les mains prennent les matières des figurines (data dans character_model.gd, FIXED) ; les objets posés, celles du décor.
import math
import random
import sys

import bpy  # noqa: F401 (avant bmesh)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402
from shapes import rbox, disc, tube  # noqa: E402

W = lin("#ffffff")


def shade(co, n):
	return scale_col(W, 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.5 + 0.5)))


def tone(hexa, z0=0.0, z1=0.8):
	"""Une couleur franche, un peu plus sombre en bas et dessous."""
	c = lin(hexa)

	def fn(co, n):
		k = 0.76 + 0.24 * max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		return scale_col(c, k * (0.8 if n.z < -0.5 else 1.0))
	return fn


def ball(c, r, sub=2, sx=1.0, sy=1.0, sz=1.0):
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
	for v in bm.verts:
		v.co = Vector((v.co.x * r * sx, v.co.y * r * sy, v.co.z * r * sz))
	bm.transform(Matrix.Translation(c))
	return bm


def ring(c, r, thick, seg=16, axis="z", arc=(0.0, 2 * math.pi), side=6):
	"""Anneau (ou anse) d'une seule pièce."""
	whole = arc[1] - arc[0] > 2 * math.pi - 0.01
	n = max(4, int(seg * (arc[1] - arc[0]) / (2 * math.pi)))
	bm = bmesh.new()
	rows = []
	for i in range(n if whole else n + 1):
		a = arc[0] + (arc[1] - arc[0]) * i / n
		row = []
		for k in range(side):
			t = 2 * math.pi * k / side
			u, v = math.cos(a) * (r + math.cos(t) * thick), math.sin(a) * (r + math.cos(t) * thick)
			w = math.sin(t) * thick
			row.append(bm.verts.new(Vector(c) + {"z": Vector((u, v, w)), "y": Vector((u, w, v)), "x": Vector((w, u, v))}[axis]))
		rows.append(row)
	for i in range(len(rows) if whole else len(rows) - 1):
		p, q = rows[i], rows[(i + 1) % len(rows)]
		for k in range(side):
			bm.faces.new((p[k], p[(k + 1) % side], q[(k + 1) % side], q[k]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return [bm]


def many(b, pieces, mat, col):
	for p in pieces:
		b.add(p, mat, col)


# ————————————————————————— Dans la main —————————————————————————

def handbag():
	"""Sac à main : corps galbé, rabat, fermoir doré, une anse dans la main."""
	b = Builder("m_handbag_0", 1, smooth_angle=0.8)
	b.add(rbox(-0.045, 0.045, -0.12, 0.12, -0.27, -0.09, 0.035, 3, taper=(0.015, 0.015, 0.02)), "cloth", shade)
	b.add(rbox(0.02, 0.055, -0.105, 0.105, -0.185, -0.085, 0.015, 2), "cloth", shade)
	b.add(ball((0.06, 0, -0.18), 0.014, 1), "gold", shade)
	many(b, ring((0, 0, -0.1), 0.085, 0.009, 16, "x", (0.05, math.pi - 0.05)), "leather", shade)
	b.finish()
	# Le même, tombé par terre (repère du sol).
	b = Builder("o_handbag_0", 1, smooth_angle=0.8)
	b.add(rbox(-0.13, 0.13, -0.2, 0.2, 0.0, 0.26, 0.07, 3, taper=(0.04, 0.04, 0.03)), "cloth", shade)
	b.add(rbox(0.05, 0.15, -0.17, 0.17, 0.12, 0.28, 0.03, 2), "cloth", shade)
	b.add(ball((0.155, 0, 0.14), 0.028, 1), "plain", tone("#d8b45a"))
	many(b, ring((-0.02, 0, 0.24), 0.14, 0.017, 16, "x", (0.05, math.pi - 0.05)), "plain", tone("#5a3a26"))
	b.finish()


def paper_map():
	"""Plan déplié en accordéon, tenu à deux mains : trois plis, des rues, une croix rouge."""
	b = Builder("m_map_0", 2, flat=True)
	x = 0.0
	for i in range(4):
		y0, y1 = -0.2 + i * 0.1, -0.1 + i * 0.1
		z = 0.018 if i % 2 else 0.0
		bm = bmesh.new()
		vs = [bm.verts.new(p) for p in ((x + z, y0, -0.1), (x + 0.018 - z, y1, -0.1), (x + 0.018 - z, y1, 0.15), (x + z, y0, 0.15))]
		bm.faces.new(vs)
		geo = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.006)
		del geo
		b.add(bm, "white", shade)
	for (y0, z0, y1, z1) in ((-0.18, -0.05, 0.17, 0.06), (-0.08, 0.13, 0.02, -0.08), (0.06, 0.12, 0.16, -0.06)):
		b.add(tube((-0.012, y0, z0), (-0.012, y1, z1), 0.005, 4), "note", shade)
		b.add(tube((0.032, y0, z0), (0.032, y1, z1), 0.005, 4), "note", shade)
	b.add(rbox(-0.02, -0.008, 0.03, 0.07, 0.03, 0.045, 0.002, 1), "accent", shade)
	b.add(rbox(-0.02, -0.008, 0.042, 0.057, 0.018, 0.057, 0.002, 1), "accent", shade)
	b.finish()


def camera():
	"""Appareil photo : boîtier rond, objectif, flash, molette, courroie."""
	b = Builder("m_camera_0", 3, smooth_angle=0.8)
	b.add(rbox(-0.03, 0.03, -0.085, 0.085, -0.03, 0.08, 0.02, 3), "case", shade)
	b.add(rbox(-0.032, 0.032, -0.086, 0.086, 0.045, 0.085, 0.015, 2), "steel", shade)
	b.add(disc(0.055, 0.01, 0.02, 0.044, 0.05, 18, "x"), "case", shade)
	b.add(disc(0.082, 0.01, 0.02, 0.034, 0.006, 18, "x"), "screen", shade)
	b.add(rbox(0.005, 0.036, -0.03, 0.03, 0.085, 0.115, 0.008, 2), "case", shade)
	b.add(rbox(0.034, 0.04, -0.022, 0.022, 0.09, 0.11, 0.004, 1), "white", shade)
	b.add(disc(0.0, 0.06, 0.092, 0.016, 0.016, 12, "z"), "accent", shade)
	b.finish()


def cardboard():
	"""Pancarte d'auto-stoppeur : un carton découpé, un gros trait de feutre, une flèche."""
	b = Builder("m_sign_0", 4, smooth_angle=0.6)
	b.add(rbox(-0.01, 0.01, -0.19, 0.19, -0.05, 0.21, 0.006, 1), "paper", shade)
	for (y0, y1, z) in ((-0.14, 0.1, 0.14), (-0.14, 0.02, 0.08)):
		b.add(rbox(0.009, 0.015, y0, y1, z - 0.012, z + 0.012, 0.003, 1), "shiny", shade)
	b.add(tube((0.012, -0.13, 0.0), (0.012, 0.11, 0.0), 0.009, 5), "accent", shade)
	b.add(tube((0.012, 0.11, 0.0), (0.012, 0.06, 0.035), 0.009, 5), "accent", shade)
	b.add(tube((0.012, 0.11, 0.0), (0.012, 0.06, -0.035), 0.009, 5), "accent", shade)
	b.finish()


def bouquet():
	"""Bouquet du marié : fleurs blanches et roses en boule, feuilles, tiges serrées d'un ruban."""
	b = Builder("m_bouquet_0", 5, smooth_angle=1.2)
	rng = random.Random(5)
	for i in range(9):
		a = i * 2.4
		r = 0.022 * math.sqrt(i)
		b.add(ball((math.cos(a) * r * 1.3, math.sin(a) * r * 1.3, 0.13 - r * 0.4), 0.036, 2, 1, 1, 0.8), "white" if i % 3 else "inner", shade)
	for i in range(6):
		a = i * math.pi / 3 + 0.3
		b.add(ball((math.cos(a) * 0.085, math.sin(a) * 0.085, 0.085 + rng.random() * 0.02), 0.035, 1, 1.3, 0.5, 0.35), "green", shade)
	b.add(tube((0, 0, -0.1), (0, 0, 0.09), 0.018, 8), "green", shade)
	b.add(tube((0, 0, -0.03), (0, 0, 0.02), 0.024, 8), "white", shade)
	b.finish()


def briefcase():
	"""Mallette : cuir brun, coins et fermoirs de laiton, poignée dans la main."""
	b = Builder("m_briefcase_0", 6, smooth_angle=0.8)
	b.add(rbox(-0.17, 0.17, -0.045, 0.045, -0.3, -0.06, 0.02, 2), "leather", shade)
	for x in (-0.1, 0.1):
		b.add(rbox(x - 0.022, x + 0.022, -0.052, 0.052, -0.13, -0.09, 0.008, 1), "gold", shade)
	many(b, ring((0, 0, -0.06), 0.045, 0.011, 12, "y", (0.0, math.pi)), "shiny", shade)
	b.finish()
	b = Builder("o_briefcase_0", 6, smooth_angle=0.8)
	b.add(rbox(-0.28, 0.28, -0.2, 0.2, 0.0, 0.15, 0.03, 2), "plain", tone("#6e4527", 0, 0.15))
	b.add(rbox(-0.285, 0.285, -0.205, 0.205, 0.066, 0.084, 0.006, 1), "plain", tone("#3a2417", 0, 0.1))
	for x in (-0.17, 0.17):
		b.add(rbox(x - 0.03, x + 0.03, 0.18, 0.215, 0.045, 0.105, 0.01, 1), "plain", tone("#d8b45a", 0, 0.1))
	for x in (-1, 1):
		for y in (-1, 1):
			b.add(ball((x * 0.262, y * 0.182, 0.075), 0.045, 1, 0.8, 0.8, 1.5), "plain", tone("#d8b45a", 0, 0.1))
	b.finish()


def shopping():
	"""Cabas de courses : toile tressée, un poireau et une baguette qui dépassent."""
	b = Builder("m_shopping_0", 7, smooth_angle=0.8)
	b.add(rbox(-0.07, 0.07, -0.1, 0.1, -0.33, -0.12, 0.035, 3, taper=(-0.015, -0.015, -0.015)), "cloth", shade)
	many(b, ring((0, 0, -0.13), 0.08, 0.008, 16, "x", (0.05, math.pi - 0.05)), "leather", shade)
	b.add(tube((0.02, 0.05, -0.16), (0.05, 0.12, 0.05), 0.019, 7), "paper", shade)
	b.add(tube((-0.02, -0.04, -0.16), (-0.03, -0.07, -0.02), 0.014, 7), "white", shade)
	for s in (-1, 1):
		b.add(tube((-0.03, -0.07, -0.02), (-0.03 + s * 0.02, -0.1 - s * 0.012, 0.05), 0.012, 6), "green", shade)
	b.add(ball((0.025, -0.05, -0.115), 0.034, 1), "accent", shade)
	b.finish()


def crook():
	"""Bâton de berger, sa crosse en haut : il touche le sol quand le bras pend."""
	b = Builder("m_crook_0", 8, smooth_angle=0.9)
	b.add(tube((0, 0, -0.42), (0, 0, 0.5), 0.014, 8), "leather", shade)
	many(b, ring((0.07, 0, 0.5), 0.07, 0.014, 18, "y", (-0.6, math.pi)), "leather", shade)
	b.finish()


def lantern():
	"""Lanterne de gardien de phare : cage de laiton, verre allumé, anse."""
	b = Builder("m_lantern_0", 9, smooth_angle=0.8)
	b.add(disc(0, 0, -0.24, 0.055, 0.03, 14, "z"), "shiny", shade)
	b.add(disc(0, 0, -0.155, 0.04, 0.14, 14, "z"), "lamp", shade)
	b.add(disc(0, 0, -0.075, 0.052, 0.025, 14, "z"), "shiny", shade)
	b.add(ball((0, 0, -0.06), 0.03, 1, 1, 1, 0.7), "shiny", shade)
	for i in range(4):
		a = i * math.pi / 2 + 0.4
		b.add(tube((math.cos(a) * 0.05, math.sin(a) * 0.05, -0.23), (math.cos(a) * 0.05, math.sin(a) * 0.05, -0.08), 0.005, 5), "gold", shade)
	many(b, ring((0, 0, -0.07), 0.06, 0.005, 16, "y", (0.0, math.pi)), "gold", shade)
	b.finish()


def notice():
	"""Avis d'expropriation arraché d'une porte."""
	b = Builder("m_notice_0", 10, flat=True)
	b.add(rbox(-0.003, 0.003, -0.07, 0.07, -0.06, 0.13, 0.001, 1), "white", shade)
	b.add(rbox(-0.005, 0.005, -0.055, 0.055, 0.085, 0.11, 0.001, 1), "accent", shade)
	for z in (0.055, 0.03, 0.005, -0.02):
		b.add(rbox(-0.005, 0.005, -0.055, 0.045, z - 0.004, z + 0.004, 0.001, 1), "steel", shade)
	b.finish()
	# Collé sur une porte : dos au mur (vers -x), centré sur l'origine, 50 cm de haut.
	b = Builder("o_notice_0", 10, flat=True)
	b.add(rbox(0.0, 0.02, -0.21, 0.21, -0.28, 0.28, 0.004, 1), "plain", tone("#f4ecd9", -0.3, 0.3))
	b.add(rbox(0.018, 0.028, -0.17, 0.17, 0.14, 0.23, 0.003, 1), "plain", tone("#b8322e", -0.3, 0.3))
	for i in range(5):
		z = 0.07 - i * 0.062
		b.add(rbox(0.018, 0.026, -0.17, 0.17 - 0.05 * (i % 2), z - 0.011, z + 0.011, 0.002, 1), "plain", tone("#5a5660", -0.3, 0.3))
	b.add(disc(0.022, 0.1, -0.2, 0.05, 0.012, 14, "x"), "plain", tone("#3f6ea8", -0.3, 0.3))
	for y in (-0.19, 0.19):
		b.add(rbox(0.015, 0.03, y - 0.035, y + 0.035, 0.255, 0.29, 0.003, 1), "plain", tone("#e8c65a", -0.3, 0.3))
	b.finish()


def rope_end():
	"""Bout de corde enroulé dans la main."""
	b = Builder("m_rope_0", 11, smooth_angle=1.2)
	for i in range(3):
		many(b, ring((0.0, 0.012 * (i - 1), -0.06), 0.06 + 0.006 * (i % 2), 0.011, 16, "y"), "canvas", shade)
	b.finish()


def spyglass():
	"""Jumelles : deux tubes, un pont."""
	b = Builder("m_binoculars_0", 12, smooth_angle=0.8)
	for s in (-1, 1):
		b.add(disc(0.04, s * 0.036, 0.03, 0.03, 0.12, 14, "x"), "case", shade)
		b.add(disc(0.104, s * 0.036, 0.03, 0.026, 0.008, 14, "x"), "screen", shade)
		b.add(disc(-0.03, s * 0.036, 0.03, 0.02, 0.03, 12, "x"), "shiny", shade)
	b.add(rbox(0.0, 0.06, -0.02, 0.02, 0.02, 0.045, 0.008, 1), "shiny", shade)
	b.finish()


# ————————————————————————— Par terre, sur la route —————————————————————————

def orange_heap(b, x0, x1, y0, y1, z, n, seed, mat="plain"):
	rng = random.Random(seed)
	cols = ("#e88a26", "#f0a132", "#d8752a", "#efb640")
	for i in range(n):
		x = rng.uniform(x0, x1)
		y = rng.uniform(y0, y1)
		h = 0.1 * (1 - abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2)) ** 2) * (1 - abs((y - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2)
		b.add(ball((x, y, z + h + rng.uniform(-0.02, 0.03)), rng.uniform(0.07, 0.085), 1), mat, tone(cols[i % 4], z - 0.1, z + 0.25))


def cart():
	"""La charrette de quatre-saisons : plateau de bois plein d'oranges, deux grandes roues à part, brancards, auvent rayé."""
	b = Builder("o_cart_0", 20, smooth_angle=0.8)
	wood, dark = tone("#b07a45", 0.2, 1.1), tone("#7e5230", 0.2, 1.1)
	b.add(rbox(-0.95, 0.95, -0.5, 0.5, 0.62, 0.72, 0.03, 2), "plain", dark)
	for s in (-1, 1):
		b.add(rbox(-0.95, 0.95, s * 0.5 - 0.035, s * 0.5 + 0.035, 0.66, 0.92, 0.025, 2), "plain", wood)
		b.add(rbox(s * 0.93 - 0.035, s * 0.93 + 0.035, -0.5, 0.5, 0.66, 0.92, 0.025, 2), "plain", wood)
		b.add(tube((-0.9, s * 0.38, 0.66), (-1.75, s * 0.33, 0.78), 0.04, 8), "plain", dark)
	b.add(tube((-1.7, -0.33, 0.78), (-1.7, 0.33, 0.78), 0.035, 8), "plain", dark)
	b.add(tube((0.75, 0, 0.62), (0.75, 0, 0.03), 0.045, 8), "plain", dark)
	b.add(tube((0, -0.62, 0.42), (0, 0.62, 0.42), 0.04, 8), "plain", tone("#4a4a52", 0.2, 0.7))
	# Cloison, puis deux tas : oranges et citrons.
	b.add(rbox(-0.03, 0.03, -0.48, 0.48, 0.7, 0.9, 0.015, 1), "plain", wood)
	orange_heap(b, 0.1, 0.86, -0.42, 0.42, 0.78, 46, 21)
	rng = random.Random(22)
	for i in range(40):
		b.add(ball((rng.uniform(-0.86, -0.1), rng.uniform(-0.42, 0.42), 0.79 + rng.uniform(0, 0.08)), 0.066, 1, 1.25), "plain", tone(("#efd048", "#e6c23a")[i % 2], 0.6, 1.0))
	# L'auvent.
	for x in (-0.85, 0.85):
		b.add(tube((x, 0, 0.7), (x, 0, 2.0), 0.03, 8), "plain", dark)
	n = 10
	for i in range(n):
		x0, x1 = -1.1 + 2.2 * i / n, -1.1 + 2.2 * (i + 1) / n
		c = tone("#c8463c" if i % 2 else "#f2e8d4", 1.6, 2.1)
		for s in (-1, 1):
			bm = bmesh.new()
			pts = [(x0, 0, 2.08), (x1, 0, 2.08), (x1, s * 0.66, 1.84), (x0, s * 0.66, 1.84)]
			bm.faces.new([bm.verts.new(p) for p in (pts if s < 0 else pts[::-1])])
			bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
			b.add(bm, "plain", c)
			b.add(disc((x0 + x1) / 2, s * 0.665, 1.83, 0.11, 0.025, 12, "y"), "plain", c)
	b.finish()
	b = Builder("o_cart_wheel_0", 23, smooth_angle=0.8)
	many(b, ring((0, 0, 0), 0.4, 0.035, 22, "y"), "plain", tone("#7e5230", -0.4, 0.4))
	many(b, ring((0, 0, 0), 0.43, 0.018, 22, "y"), "plain", tone("#4a4a52", -0.4, 0.4))
	for i in range(8):
		a = i * math.pi / 4
		b.add(tube((0, 0, 0), (math.cos(a) * 0.39, 0, math.sin(a) * 0.39), 0.02, 6), "plain", tone("#b07a45", -0.4, 0.4))
	b.add(disc(0, 0, 0, 0.08, 0.14, 12, "y"), "plain", tone("#4a4a52", -0.4, 0.4))
	b.finish()
	b = Builder("o_orange_0", 24, smooth_angle=1.4)
	b.add(ball((0, 0, 0.085), 0.085, 2), "plain", tone("#e88a26", 0, 0.17))
	b.add(ball((0, 0, 0.166), 0.016, 1, 1, 1, 0.5), "plain", tone("#3f7a4c", 0, 0.17))
	b.finish()


def crate_of_fruit():
	"""Cageot d'oranges tombé du camion, et le même vide."""
	for k in range(2):
		b = Builder("o_crate_%d" % k, 30 + k, smooth_angle=0.6)
		w = tone("#caa06a", 0, 0.32)
		for s in (-1, 1):
			for z in (0.09, 0.22):
				b.add(rbox(-0.36, 0.36, s * 0.24 - 0.012, s * 0.24 + 0.012, z - 0.045, z + 0.045, 0.008, 1), "plain", w)
				b.add(rbox(s * 0.35 - 0.012, s * 0.35 + 0.012, -0.24, 0.24, z - 0.045, z + 0.045, 0.008, 1), "plain", w)
			for x in (-0.33, 0.33):
				b.add(rbox(x - 0.03, x + 0.03, s * 0.215 - 0.02, s * 0.215 + 0.02, 0.0, 0.3, 0.008, 1), "plain", tone("#a87f4c", 0, 0.3))
		b.add(rbox(-0.35, 0.35, -0.23, 0.23, 0.02, 0.045, 0.008, 1), "plain", w)
		if k == 0:
			orange_heap(b, -0.29, 0.29, -0.18, 0.18, 0.19, 22, 31)
		b.finish()


def hat():
	"""Chapeau posé à l'envers pour la monnaie."""
	b = Builder("o_hat_0", 40, smooth_angle=0.9)
	b.add(disc(0, 0, 0.09, 0.14, 0.18, 18, "z"), "plain", tone("#4a3b32", 0, 0.2))
	b.add(disc(0, 0, 0.185, 0.25, 0.025, 20, "z"), "plain", tone("#5a4a3e", 0, 0.2))
	b.add(disc(0, 0, 0.199, 0.13, 0.004, 18, "z"), "plain", tone("#2b211c", 0, 0.2))
	rng = random.Random(41)
	for i in range(7):
		b.add(disc(rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0.206, 0.024, 0.008, 10, "z"), "plain", tone("#e0b84a", 0, 0.2))
	b.finish()


def tripod():
	"""Le théodolite des géomètres de Mirabelle Nouvelle, et leur valise à plans."""
	b = Builder("o_theodolite_0", 45, smooth_angle=0.8)
	for i in range(3):
		a = i * 2 * math.pi / 3 + 0.5
		b.add(tube((0, 0, 1.15), (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.03), 0.032, 8), "plain", tone("#e0b040", 0, 1.2))
	b.add(disc(0, 0, 1.18, 0.11, 0.06, 16, "z"), "plain", tone("#3c3f4a", 0.9, 1.4))
	b.add(rbox(-0.1, 0.1, -0.09, 0.09, 1.2, 1.44, 0.04, 2), "plain", tone("#e8ddc6", 1.1, 1.5))
	b.add(disc(0.06, 0, 1.34, 0.055, 0.26, 14, "x"), "plain", tone("#3c3f4a", 1.2, 1.5))
	b.add(disc(0.196, 0, 1.34, 0.045, 0.01, 14, "x"), "plain", tone("#7fb0cc", 1.2, 1.5))
	b.finish()
	b = Builder("o_plans_0", 46, smooth_angle=0.8)
	b.add(tube((-0.5, 0, 0.1), (0.5, 0, 0.1), 0.095, 12), "plain", tone("#33506b", 0, 0.2))
	for x in (-0.42, 0.42):
		b.add(tube((x - 0.04, 0, 0.1), (x + 0.04, 0, 0.1), 0.105, 12), "plain", tone("#e0b040", 0, 0.2))
	b.finish()


def digger():
	"""La pelle mécanique de Mirabelle Nouvelle : châssis à chenilles, tourelle, flèche, balancier et godet à part."""
	yellow, dark, steel = tone("#e2a92e", 0.6, 3.0), tone("#33343c", 0.0, 1.4), tone("#8f949c", 0.0, 2.0)
	b = Builder("o_digger_base_0", 50, smooth_angle=0.8)
	for s in (-1, 1):
		b.add(rbox(-1.7, 1.7, s * 1.0 - 0.28, s * 1.0 + 0.28, 0.0, 0.8, 0.36, 5), "plain", dark)
		for x in (-1.15, -0.4, 0.4, 1.15):
			b.add(disc(x, s * 1.29, 0.4, 0.26, 0.05, 14, "y"), "plain", steel)
		for i in range(12):
			x = -1.45 + i * 0.264
			b.add(rbox(x - 0.05, x + 0.05, s * 1.0 - 0.3, s * 1.0 + 0.3, 0.76, 0.84, 0.02, 1), "plain", dark)
	b.add(rbox(-0.8, 0.8, -0.8, 0.8, 0.45, 0.85, 0.1, 2), "plain", dark)
	b.finish()
	b = Builder("o_digger_house_0", 51, smooth_angle=0.8)
	b.add(disc(0, 0, 0.9, 0.7, 0.14, 24, "z"), "plain", dark)
	b.add(rbox(-1.7, 1.0, -1.05, 1.05, 0.96, 1.75, 0.16, 3), "plain", yellow)
	b.add(rbox(-1.85, -1.1, -1.0, 1.0, 1.0, 2.0, 0.25, 4), "plain", yellow)
	b.add(rbox(-1.88, -1.8, -0.7, 0.7, 1.25, 1.65, 0.03, 1), "plain", dark)
	b.add(rbox(-0.75, 0.85, 0.1, 1.0, 1.7, 2.95, 0.12, 3, taper=(0.15, 0.02, 0.04)), "plain", yellow)
	b.add(rbox(-0.55, 0.62, 0.98, 1.03, 2.0, 2.75, 0.05, 2), "glass", tone("#8fb8c8", 1.8, 3.0))
	b.add(rbox(0.74, 0.86, 0.2, 0.9, 2.0, 2.78, 0.05, 2), "glass", tone("#8fb8c8", 1.8, 3.0))
	b.add(rbox(-0.55, 0.62, 0.07, 0.12, 2.0, 2.75, 0.05, 2), "glass", tone("#8fb8c8", 1.8, 3.0))
	b.add(disc(-0.4, 0.55, 3.03, 0.1, 0.14, 12, "z"), "lamp", tone("#ef8a30", 2.9, 3.2))
	b.add(tube((-1.2, -0.7, 1.95), (-1.2, -0.7, 2.45), 0.07, 10), "plain", dark)
	b.finish()
	# Flèche : elle part de son axe (origine) vers +x ; balancier : pareil ; godet : pareil.
	b = Builder("o_digger_boom_0", 52, smooth_angle=0.8)
	pts = [Vector((0, 0, 0)), Vector((1.3, 0, 0.75)), Vector((2.9, 0, 0.55))]
	for p, q, r in ((pts[0], pts[1], 0.24), (pts[1], pts[2], 0.2)):
		b.add(tube(p, q, r, 10), "plain", tone("#e2a92e", -0.4, 1.2))
	b.add(tube((0.5, 0.26, -0.15), (1.6, 0.26, 0.5), 0.06, 8), "plain", steel)
	b.add(tube((0.5, -0.26, -0.15), (1.6, -0.26, 0.5), 0.06, 8), "plain", steel)
	b.add(disc(0, 0, 0, 0.27, 0.6, 14, "y"), "plain", dark)
	b.add(disc(2.9, 0, 0.55, 0.21, 0.5, 14, "y"), "plain", dark)
	b.finish()
	b = Builder("o_digger_arm_0", 53, smooth_angle=0.8)
	b.add(tube((-0.45, 0, 0.1), (1.9, 0, 0), 0.17, 10), "plain", tone("#e2a92e", -0.4, 0.5))
	b.add(tube((0.1, 0, 0.27), (1.3, 0, 0.2), 0.06, 8), "plain", steel)
	b.add(disc(1.9, 0, 0, 0.17, 0.44, 14, "y"), "plain", dark)
	b.finish()
	b = Builder("o_digger_bucket_0", 54, smooth_angle=0.7)
	for s in (-1, 1):
		b.add(disc(0.35, s * 0.42, -0.25, 0.5, 0.07, 14, "y"), "plain", steel)
	b.add(rbox(0.05, 0.75, -0.42, 0.42, -0.78, -0.62, 0.05, 1), "plain", steel)
	b.add(rbox(-0.16, -0.04, -0.42, 0.42, -0.6, 0.05, 0.04, 1), "plain", steel)
	b.add(rbox(0.1, 0.6, -0.42, 0.42, 0.1, 0.24, 0.05, 1), "plain", steel)
	for i in range(4):
		y = -0.33 + i * 0.22
		b.add(rbox(0.72, 1.0, y - 0.05, y + 0.05, -0.76, -0.66, 0.02, 1, taper=(0.12, 0, 0.01)), "plain", tone("#d6dade", -1, 0))
	b.finish()


def lens():
	"""L'optique du phare : le verre à étages dans sa cage de laiton (0 : entière ; 1 : la lentille de rechange, en caisse)."""
	b = Builder("o_lens_0", 60, smooth_angle=0.7)
	b.add(disc(0, 0, 0.08, 0.5, 0.16, 20, "z"), "plain", tone("#b8923e", 0, 1.4))
	for i, (r, z) in enumerate(((0.36, 0.3), (0.44, 0.5), (0.47, 0.72), (0.44, 0.94), (0.36, 1.14))):
		b.add(disc(0, 0, z, r, 0.17, 20, "z"), "lamp", tone("#ffeab8" if i % 2 else "#fff4d6", 0, 1.4))
	b.add(disc(0, 0, 1.3, 0.46, 0.12, 20, "z"), "plain", tone("#b8923e", 0, 1.4))
	for i in range(6):
		a = i * math.pi / 3
		b.add(tube((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.12), (math.cos(a) * 0.5, math.sin(a) * 0.5, 1.28), 0.03, 6), "plain", tone("#b8923e", 0, 1.4))
	b.finish()
	b = Builder("o_lens_box_0", 61, smooth_angle=0.6)
	w = tone("#b88a54", 0, 0.5)
	b.add(rbox(-0.4, 0.4, -0.3, 0.3, 0.0, 0.42, 0.02, 1), "plain", w)
	for x in (-0.36, 0.36):
		b.add(rbox(x - 0.05, x + 0.05, -0.32, 0.32, -0.0, 0.45, 0.015, 1), "plain", tone("#8f6638", 0, 0.5))
	b.add(disc(0, 0, 0.47, 0.22, 0.1, 18, "z"), "lamp", tone("#e8f4f0", 0.3, 0.6))
	many(b, ring((0, 0, 0.47), 0.23, 0.025, 18, "z"), "plain", tone("#b8923e", 0.3, 0.6))
	b.finish()


def milestone():
	"""Borne d'arrivée et fanion des défis (et du rallye, lot B)."""
	b = Builder("o_flag_0", 65, smooth_angle=0.8)
	b.add(tube((0, 0, 0), (0, 0, 2.2), 0.035, 8), "plain", tone("#efe6d2", 0, 2.2))
	b.add(disc(0, 0, 0.04, 0.2, 0.08, 16, "z"), "plain", tone("#3c3f4a", 0, 0.2))
	for i in range(4):
		for j in range(3):
			b.add(rbox(0.04 + i * 0.2, 0.24 + i * 0.2, -0.012, 0.012, 1.55 + j * 0.2, 1.75 + j * 0.2, 0.002, 1), "plain", tone("#22242c" if (i + j) % 2 else "#f4efe4", 1.4, 2.2))
	b.finish()


def build():
	handbag()
	paper_map()
	camera()
	cardboard()
	bouquet()
	briefcase()
	shopping()
	crook()
	lantern()
	notice()
	rope_end()
	spyglass()
	cart()
	crate_of_fruit()
	hat()
	tripod()
	digger()
	lens()
	milestone()


if __name__ == "__main__":
	bpy.ops.wm.read_factory_settings(use_empty=True)
	build()
	bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
