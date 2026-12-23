# Objets géants posés sur le store des commerces (étape 33.B) et matériel de pêche des quais. Sculptés par
# script, rien d'importé. Même repère que refit.py : l'avant regarde vers -y. Une enseigne tient dans 1 m,
# posée à z = 0, épaisse de 25 à 40 cm : elle se lit d'en haut comme de face. « paint » : couleur du commerce.
import math
import random
import bmesh
from mathutils import Vector, Matrix
from plants import Builder, blob, cone, lin, mix, scale_col, solid

T = Matrix.Translation
R = Matrix.Rotation


def D(x, y, z):
	return Matrix.Diagonal((x, y, z, 1))


def box(w, d, h, xf, bevel=0.03):
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0, matrix=D(w, d, h))
	if bevel > 0:
		bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.6)
	bm.transform(xf)
	return bm


def lathe(profile, seg, xf):
	bm = bmesh.new()
	rings = [[bm.verts.new((math.cos(k * math.tau / seg) * r, math.sin(k * math.tau / seg) * r, z)) for k in range(seg)] for r, z in profile]
	for a, b in zip(rings, rings[1:]):
		for k in range(seg):
			bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
	bm.faces.new(list(reversed(rings[0])))
	bm.faces.new(rings[-1])
	bm.transform(xf)
	return bm


def tube(a, b, r, seg=8, r2=None):
	a, b = Vector(a), Vector(b)
	d = b - a
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	return cone(r, r if r2 is None else r2, d.length, seg, T(a) @ rot)


def ring(radius, r, seg, xf, arc=math.tau, start=0.0, sides=6):
	"""Tore ou arc de tore dans le plan xz."""
	bm = bmesh.new()
	full = arc >= math.tau - 0.01
	n = seg if full else seg + 1
	rows = []
	for k in range(n):
		a = start + arc * k / seg
		c = Vector((math.cos(a) * radius, 0, math.sin(a) * radius))
		o = Vector((math.cos(a), 0, math.sin(a)))
		rows.append([bm.verts.new(c + (o * math.cos(j * math.tau / sides) + Vector((0, 1, 0)) * math.sin(j * math.tau / sides)) * r) for j in range(sides)])
	for k in range(seg):
		p, q = rows[k], rows[(k + 1) % n]
		for j in range(sides):
			bm.faces.new((p[j], p[(j + 1) % sides], q[(j + 1) % sides], q[j]))
	if not full:
		bm.faces.new(rows[0])
		bm.faces.new(list(reversed(rows[-1])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	bm.transform(xf)
	return bm


def plate(points, depth, xf, bevel=0.03):
	"""Silhouette (x, z) épaissie, centrée sur y = 0, arêtes adoucies."""
	bm = bmesh.new()
	f = bm.faces.new([bm.verts.new((x, -depth / 2, z)) for x, z in points])
	top = bmesh.ops.extrude_face_region(bm, geom=[f])
	bmesh.ops.translate(bm, vec=(0, depth, 0), verts=[v for v in top["geom"] if isinstance(v, bmesh.types.BMVert)])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	if bevel > 0:
		bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.6)
	bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
	bm.transform(xf)
	return bm


def clay(hexstr, lo=0.72):
	"""Pâte peinte : plus sombre dessous, plus claire dessus."""
	c = lin(hexstr)
	return lambda co, n: scale_col(c, lo + (1.08 - lo) * max(0.0, min(1.0, n.z * 0.5 + 0.55)))


def white(lo=0.75):
	return lambda co, n: scale_col([1, 1, 1], lo + (1.0 - lo) * max(0.0, min(1.0, n.z * 0.5 + 0.55)))


IRON = "#3a3134"
GOLD = "#d9a43c"
CREAM = "#efe0c0"


def feet(b, xs=(-0.25, 0.25), h=0.12):
	for x in xs:
		b.add(box(0.05, 0.05, h + 0.06, T((x, 0, h / 2)), 0.0), "metal", solid(lin(IRON)))


def bread(b, r):
	feet(b)
	crust = lambda co, n: mix(lin("#8f5122"), lin("#dc9d4c"), max(0.0, min(1.0, n.z * 0.6 + 0.45)))
	b.add(blob(0.36, 2, T((-0.12, 0.04, 0.42)) @ D(1.05, 0.62, 0.85), r, 0.06), "plain", crust)
	for k in (-1, 0, 1):
		b.add(blob(0.07, 1, T((-0.12 + k * 0.2, -0.14, 0.62 - abs(k) * 0.06)) @ R(0.5, 4, "Y") @ D(0.45, 0.8, 1.7), r, 0.0), "plain", solid(lin("#f1d49a")))
	bag = T((0.24, -0.08, 0.5)) @ R(0.45, 4, "Y")
	b.add(blob(0.14, 2, bag @ D(0.85, 0.85, 3.7), r, 0.03), "plain", crust)
	for k in range(4):
		b.add(blob(0.05, 0, bag @ T((0, -0.1, -0.3 + k * 0.2)) @ R(0.7, 4, "Y") @ D(1.9, 0.7, 0.6), r, 0.0), "plain", solid(lin("#f1d49a")))


def cup(b, r):
	b.add(lathe([(0.2, 0.0), (0.42, 0.03), (0.47, 0.08), (0.2, 0.1)], 20, T((0, 0, 0.02))), "plain", clay(CREAM))
	b.add(lathe([(0.16, 0.0), (0.27, 0.12), (0.33, 0.34), (0.34, 0.46), (0.3, 0.46), (0.28, 0.4)], 20, T((-0.03, 0, 0.1))), "paint", white())
	b.add(cone(0.29, 0.29, 0.02, 18, T((-0.03, 0, 0.5))), "plain", solid(lin("#4a2817")))
	b.add(ring(0.14, 0.045, 10, T((0.34, 0, 0.35))), "paint", white())
	for k, x in enumerate((-0.14, 0.06)):
		for j in range(3):
			b.add(blob(0.05 - j * 0.008, 1, T((x + math.sin(j * 1.8 + k) * 0.05, 0, 0.64 + j * 0.11)) @ D(0.9, 0.8, 1.4), r, 0.0), "plain", solid(lin("#f7f0e2")))


def glass(b, r):
	b.add(lathe([(0.24, 0.0), (0.24, 0.04), (0.04, 0.08), (0.04, 0.4), (0.12, 0.46)], 16, T((-0.1, 0, 0))), "plain", clay(CREAM))
	b.add(lathe([(0.1, 0.44), (0.27, 0.62), (0.28, 0.76)], 16, T((-0.1, 0, 0))), "plain", clay("#8a2338"))
	b.add(lathe([(0.28, 0.76), (0.26, 0.95), (0.24, 0.95), (0.25, 0.77)], 16, T((-0.1, 0, 0))), "plain", clay(CREAM))
	b.add(lathe([(0.14, 0.0), (0.15, 0.04), (0.15, 0.5), (0.05, 0.68), (0.05, 0.86), (0.065, 0.92)], 14, T((0.28, 0.06, 0))), "plain", clay("#3e5a34"))
	b.add(lathe([(0.153, 0.14), (0.153, 0.38)], 14, T((0.28, 0.06, 0))), "paint", white())


def pizza(b, r):
	tip = T((0, 0, 0.06)) @ R(-0.12, 4, "Y")
	b.add(plate([(-0.42, 0.82), (0.42, 0.82), (0.05, 0.0), (-0.05, 0.0)], 0.16, tip, 0.035), "plain", clay("#e6ae48"))
	b.add(tube(tip @ Vector((-0.46, 0, 0.84)), tip @ Vector((0.46, 0, 0.84)), 0.115, 10), "plain", clay("#b06a2e"))
	for x, z in ((-0.18, 0.62), (0.17, 0.6), (0.0, 0.34)):
		b.add(cone(0.11, 0.1, 0.24, 12, tip @ T((x, 0.12, z)) @ R(math.pi / 2, 4, "X")), "plain", clay("#a82f22"))
	for x, z in ((0.02, 0.7), (-0.05, 0.5), (0.1, 0.44)):
		b.add(blob(0.06, 1, tip @ T((x, -0.09, z)) @ D(1.4, 0.5, 0.7), r, 0.1), "plain", clay("#5b7a34"))


def carotte(b, r):
	"""La « carotte » des bureaux de tabac : losange rouge allongé."""
	feet(b, (0,), 0.05)
	b.add(plate([(0, 0.02), (0.27, 0.32), (0.27, 0.7), (0, 1.0), (-0.27, 0.7), (-0.27, 0.32)], 0.26, T((0, 0, 0.04)), 0.05), "plain", clay("#c23325"))
	b.add(plate([(0, 0.2), (0.15, 0.38), (0.15, 0.66), (0, 0.84), (-0.15, 0.66), (-0.15, 0.38)], 0.3, T((0, 0, 0.04)), 0.03), "plain", clay(CREAM))
	b.add(blob(0.12, 1, T((0, -0.13, 0.55)) @ R(0.6, 4, "Y") @ D(0.65, 0.5, 1.6), r, 0.04), "plain", clay("#8a5a26"))


def cross(b, r):
	feet(b, (0,), 0.1)
	p = 0.15
	q = 0.44
	pts = [(-p, -q), (p, -q), (p, -p), (q, -p), (q, p), (p, p), (p, q), (-p, q), (-p, p), (-q, p), (-q, -p), (-p, -p)]
	b.add(plate(pts, 0.24, T((0, 0, 0.56)), 0.04), "plain", clay("#2f9a62"))
	pts = [(x * 0.62, z * 0.72) for x, z in pts]
	b.add(plate(pts, 0.3, T((0, 0, 0.56)), 0.02), "lamp", solid(lin("#d8f5dc")))


def flower(b, r):
	b.add(tube((0, 0.02, 0), (0.03, 0, 0.6), 0.045, 7), "leaves", clay("#4f6e2f"))
	for s in (-1, 1):
		b.add(blob(0.17, 1, T((s * 0.19, 0, 0.2)) @ R(s * 0.75, 4, "Y") @ D(0.55, 0.4, 1.35), r, 0.04), "leaves", clay("#5f8238"))
	for k in range(7):
		a = k * math.tau / 7
		b.add(blob(0.15, 1, T((0.03 + math.cos(a) * 0.25, -0.03, 0.68 + math.sin(a) * 0.25)) @ R(-a, 4, "Y") @ D(1.15, 0.5, 0.8), r, 0.03), "plain", clay("#d64f74"))
	b.add(blob(0.15, 2, T((0.03, -0.09, 0.68)) @ D(1, 0.7, 1), r, 0.05), "plain", clay("#e8b53c"))


def scissors(b, r):
	at = T((0, 0, 0.42))
	for s in (-1, 1):
		m = at @ T((0, s * 0.045, 0)) @ R(s * 0.32, 4, "Y")
		b.add(plate([(-0.07, -0.02), (0.07, -0.02), (0.045, 0.5), (0.0, 0.64), (-0.05, 0.48)], 0.07, m, 0.015), "metal", clay("#cfd2cf", 0.6))
		b.add(tube(m @ Vector((0, 0, 0.02)), m @ Vector((0, 0, -0.16)), 0.05, 8), "paint", white())
		b.add(ring(0.13, 0.05, 14, m @ T((0, 0, -0.28))), "paint", white())
	b.add(cone(0.065, 0.065, 0.24, 12, at @ T((0, 0.12, 0.02)) @ R(math.pi / 2, 4, "X")), "metal", clay(GOLD))


def ham(b, r):
	feet(b, (0,), 0.05)
	m = T((-0.04, 0, 0.42)) @ R(0.75, 4, "Y")
	b.add(blob(0.33, 2, m @ D(0.95, 0.75, 1.25), r, 0.06), "plain", clay("#a8483a"))
	b.add(blob(0.27, 2, m @ T((0, -0.1, -0.06)) @ D(0.9, 0.7, 1.15), r, 0.03), "plain", clay("#d98a78"))
	b.add(tube(m @ Vector((0, 0, 0.32)), m @ Vector((0, 0, 0.66)), 0.06, 8), "plain", clay(CREAM))
	for x in (-0.05, 0.05):
		b.add(blob(0.075, 1, m @ T((x, 0, 0.67)), r, 0.0), "plain", clay(CREAM))


def basket(b, r):
	wood = clay("#a8743f")
	for z in (0.04, 0.17, 0.3):
		for y in (-0.24, 0.24):
			b.add(box(0.92, 0.04, 0.1, T((0, y, z + 0.03)), 0.01), "wood", wood)
		for x in (-0.44, 0.44):
			b.add(box(0.04, 0.46, 0.1, T((x, 0, z + 0.03)), 0.01), "wood", wood)
	b.add(box(0.86, 0.44, 0.24, T((0, 0, 0.16)), 0.0), "wood", solid(lin("#5a3b22")))
	fruit = ["#c43a2a", "#e39a2c", "#c43a2a", "#7f9a3a", "#e6c13c", "#c43a2a", "#e39a2c", "#7f9a3a"]
	for k, c in enumerate(fruit):
		x = -0.31 + (k % 4) * 0.205
		b.add(blob(0.135, 1, T((x, -0.11 + (k // 4) * 0.2, 0.4 + (k % 3) * 0.03 + (k // 4) * 0.05)), r, 0.04), "plain", clay(c))
	for k, c in enumerate(("#e39a2c", "#c43a2a")):
		b.add(blob(0.14, 1, T((-0.1 + k * 0.23, 0.02, 0.58)), r, 0.04), "plain", clay(c))
	b.add(blob(0.09, 1, T((0.17, 0.0, 0.74)) @ R(0.6, 4, "Y") @ D(1.6, 0.5, 0.5), r, 0.0), "leaves", clay("#5b7a34"))


def bubbles(b, r):
	b.add(box(0.72, 0.4, 0.8, T((-0.06, 0.02, 0.42)), 0.07), "plain", clay(CREAM))
	b.add(ring(0.24, 0.05, 18, T((-0.06, -0.19, 0.4))), "paint", white())
	b.add(cone(0.22, 0.2, 0.05, 18, T((-0.06, -0.17, 0.4)) @ R(math.pi / 2, 4, "X")), "plain", clay("#8fc0c9"))
	b.add(box(0.62, 0.05, 0.1, T((-0.06, -0.19, 0.74)), 0.015), "paint", white())
	for x, y, z, s in ((0.34, -0.2, 0.72, 0.13), (0.2, -0.24, 0.92, 0.09), (0.44, -0.12, 0.93, 0.07), (0.3, -0.2, 0.5, 0.07)):
		b.add(blob(s, 1, T((x, y, z)), r, 0.0), "plain", clay("#cfe6e4", 0.8))


def book(b, r):
	m = T((0, 0, 0.06)) @ R(-0.12, 4, "X")
	for s in (-1, 1):
		side = m @ R(s * -0.3, 4, "Z")
		b.add(box(0.48, 0.06, 0.74, side @ T((s * 0.24, 0.05, 0.4)), 0.02), "paint", white())
		b.add(box(0.43, 0.09, 0.66, side @ T((s * 0.22, -0.01, 0.4)), 0.025), "plain", clay(CREAM))
		for k in range(4):
			b.add(box(0.29, 0.012, 0.03, side @ T((s * 0.22, -0.057, 0.6 - k * 0.12)), 0.0), "plain", solid(lin("#8f7a62")))
	b.add(box(0.06, 0.02, 0.34, m @ T((0.03, -0.08, 0.66)), 0.005), "plain", clay("#b93a2c"))


def key(b, r):
	feet(b, (-0.05,), 0.2)
	m = T((0, 0, 0.48)) @ R(-0.5, 4, "Y")
	b.add(ring(0.17, 0.065, 16, m @ T((-0.32, 0, 0))), "metal", clay(GOLD))
	b.add(tube(m @ Vector((-0.13, 0, 0)), m @ Vector((0.5, 0, 0)), 0.065, 10), "metal", clay(GOLD))
	for x, h in ((0.28, 0.17), (0.43, 0.22)):
		b.add(box(0.09, 0.09, h, m @ T((x, 0, -h / 2 - 0.03)), 0.02), "metal", clay(GOLD))


def cone_ice(b, r):
	b.add(lathe([(0.02, 0.0), (0.05, 0.0), (0.23, 0.52), (0.25, 0.56), (0.2, 0.56)], 14, T((0, 0, 0))), "plain", clay("#cf9447"))
	for x, y, z, c in ((-0.12, 0.0, 0.66, "#e39aa6"), (0.13, 0.02, 0.66, "#f1e2b4"), (0.0, -0.03, 0.86, "#a9c7a0")):
		b.add(blob(0.19, 2, T((x, y, z)), r, 0.05), "plain", clay(c))
	b.add(blob(0.05, 1, T((0.0, -0.05, 1.05)), r, 0.0), "plain", clay("#b52a2a"))


def fish(b, r):
	feet(b, (-0.2, 0.2), 0.12)
	back, belly = lin("#3f7f95"), lin("#e4e2cf")
	skin = lambda co, n: mix(belly, back, max(0.0, min(1.0, (co.z - 0.36) / 0.2)))
	b.add(blob(0.34, 2, T((-0.08, 0, 0.44)) @ D(1.35, 0.5, 0.78), r, 0.02), "plain", skin)
	b.add(plate([(0.3, 0.44), (0.56, 0.74), (0.5, 0.44), (0.56, 0.14)], 0.1, T((0, 0, 0)), 0.025), "plain", clay("#2f6a80"))
	b.add(plate([(-0.24, 0.66), (0.02, 0.86), (0.16, 0.64)], 0.08, T((0, 0, 0)), 0.02), "plain", clay("#2f6a80"))
	for s in (-1, 1):
		b.add(blob(0.075, 1, T((-0.35, s * 0.115, 0.5)) @ D(1, 0.6, 1), r, 0.0), "plain", solid(lin("#f7efdc")))
		b.add(blob(0.04, 1, T((-0.365, s * 0.155, 0.5)) @ D(1, 0.6, 1), r, 0.0), "plain", solid(lin("#1f1a1c")))
		b.add(plate([(-0.06, 0.0), (0.12, 0.05), (0.12, -0.1)], 0.05, T((-0.08, s * 0.18, 0.38)) @ R(s * 0.35, 4, "Z"), 0.015), "plain", clay("#d98a4a"))


def spool(b, r):
	"""Bobine de fil et son aiguille."""
	wood = clay("#b98048")
	for z in (0.03, 0.66):
		b.add(lathe([(0.27, 0.0), (0.3, 0.03), (0.3, 0.08), (0.27, 0.11)], 18, T((-0.08, 0, z))), "wood", wood)
	for k in range(6):
		b.add(lathe([(0.2, 0.0), (0.235, 0.03), (0.235, 0.06), (0.2, 0.088)], 18, T((-0.08, 0, 0.14 + k * 0.088))), "paint", white(0.7))
	n0, n1 = Vector((0.1, -0.24, 0.02)), Vector((0.42, -0.1, 0.98))
	b.add(tube(n0, n1, 0.012, 7, 0.04), "metal", clay("#d5d8d4", 0.65))
	b.add(ring(0.05, 0.02, 10, T(n1 + Vector((0.02, 0.0, 0.05)))), "metal", clay("#d5d8d4", 0.65))
	b.add(tube((0.13, -0.05, 0.3), (0.42, -0.1, 1.0), 0.014, 5), "paint", white())


def paintpot(b, r):
	"""Pot de peinture qui déborde, un pinceau dedans : la carrosserie."""
	tin = clay("#d9dcd8", 0.68)
	b.add(lathe([(0.0, 0.0), (0.3, 0.0), (0.32, 0.03), (0.32, 0.6), (0.35, 0.62), (0.35, 0.68), (0.3, 0.68), (0.3, 0.6), (0.0, 0.6)], 22, T((0, 0, 0))), "metal", tin)
	b.add(lathe([(0.0, 0.61), (0.29, 0.61), (0.3, 0.66), (0.0, 0.67)], 22, T((0, 0, 0))), "paint", white())
	b.add(lathe([(0.325, 0.16), (0.335, 0.18), (0.335, 0.44), (0.325, 0.46)], 22, T((0, 0, 0))), "paint", white(0.8))
	for a, long in ((-1.9, 0.34), (-1.45, 0.2), (-1.05, 0.28)):
		x, y = 0.345 * math.cos(a), 0.345 * math.sin(a)
		b.add(tube((x, y, 0.68), (x, y, 0.66 - long), 0.05, 8), "paint", white())
		b.add(blob(0.06, 1, T((x, y, 0.66 - long)) @ D(1, 0.8, 1.2), r, 0.0), "paint", white())
	b.add(tube((0.05, 0.02, 0.6), (0.36, 0.05, 1.22), 0.035, 8, 0.05), "wood", clay("#c98a4a"))
	b.add(tube((0.05, 0.02, 0.62), (0.13, 0.03, 0.78), 0.075, 8, 0.06), "metal", clay("#c9a24a"))


def coin(b, r):
	"""La grosse pièce d'or de la banque, frappée d'une petite prune (la mirabelle)."""
	feet(b, (-0.12, 0.12), 0.05)
	m = T((0, 0.09, 0.52)) @ R(math.pi / 2, 4, "X")
	b.add(lathe([(0.42, 0.0), (0.46, 0.03), (0.46, 0.15), (0.42, 0.18), (0.37, 0.18), (0.36, 0.15)], 28, m), "metal", clay(GOLD, 0.66))
	b.add(blob(0.17, 2, T((0, -0.07, 0.49)) @ D(1, 0.4, 1.05), r, 0.0), "metal", clay("#efc25a"))
	b.add(tube((0, -0.09, 0.64), (0.05, -0.09, 0.77), 0.022, 6), "metal", clay("#efc25a"))
	b.add(blob(0.07, 1, T((0.13, -0.08, 0.72)) @ R(-0.5, 4, "Y") @ D(1.5, 0.4, 0.6), r, 0.0), "metal", clay("#efc25a"))


def shield(b, r):
	"""Écusson bleu nuit, étoile dorée : le commissariat."""
	feet(b, (0,), 0.06)
	out = [(-0.4, 0.92), (0, 1.0), (0.4, 0.92), (0.4, 0.5), (0.28, 0.24), (0, 0.05), (-0.28, 0.24), (-0.4, 0.5)]
	b.add(plate(out, 0.2, T((0, 0, 0)), 0.04), "metal", clay("#c9b27a"))
	b.add(plate([(x * 0.84, 0.53 + (z - 0.53) * 0.84) for x, z in out], 0.26, T((0, 0, 0)), 0.03), "paint", white())
	star = []
	for k in range(10):
		a = math.pi / 2 + k * math.pi / 5
		q = 0.25 if k % 2 == 0 else 0.11
		star.append((math.cos(a) * q, 0.56 + math.sin(a) * q))
	b.add(plate(star, 0.34, T((0, 0, 0)), 0.015), "metal", clay("#efc25a"))


def target(b, r):
	"""Cible de tir et balle : l'armurerie."""
	feet(b, (-0.2, 0.2), 0.05)
	m = lambda y: T((-0.05, y, 0.52)) @ R(math.pi / 2, 4, "X")
	for rad, y, c in ((0.44, 0.08, "#a5301f"), (0.33, 0.1, CREAM), (0.22, 0.12, "#a5301f"), (0.11, 0.14, CREAM)):
		b.add(cone(rad, rad * 0.98, 0.17, 24, m(y - 0.02 * 0)), "plain", clay(c))
		b.add(cone(rad, rad * 0.97, 0.03, 24, m(-0.08 - (0.44 - rad) * 0.12)), "plain", clay(c))
	b.add(lathe([(0.1, 0.0), (0.1, 0.42), (0.085, 0.44)], 14, T((0.36, -0.14, 0.02))), "metal", clay(GOLD))
	b.add(lathe([(0.085, 0.44), (0.08, 0.54), (0.05, 0.64), (0.01, 0.68)], 14, T((0.36, -0.14, 0.02))), "metal", clay("#a5633c"))


def wrench(b, r):
	m = T((0, 0, 0.5)) @ R(0.75, 4, "Y")
	b.add(box(0.14, 0.12, 0.66, m, 0.03), "metal", clay("#b9bcb8", 0.6))
	b.add(ring(0.14, 0.07, 14, m @ T((0, 0, 0.42)), 4.6, math.pi / 2 + 0.84), "metal", clay("#b9bcb8", 0.6))
	b.add(ring(0.1, 0.06, 14, m @ T((0, 0, -0.4))), "metal", clay("#b9bcb8", 0.6))
	b.add(box(0.15, 0.13, 0.26, m, 0.03), "paint", white())


EMBLEMS = {"bread": bread, "cup": cup, "glass": glass, "slice": pizza, "carotte": carotte, "cross": cross, "flower": flower,
	"scissors": scissors, "ham": ham, "basket": basket, "bubbles": bubbles, "book": book, "key": key, "cone": cone_ice, "fish": fish,
	"spool": spool, "coin": coin, "shield": shield, "target": target, "wrench": wrench, "paintpot": paintpot}


# ——————————————————————— Matériel de pêche ———————————————————————

def net_heap(name, seed, color):
	"""Filet en tas, ses flotteurs de liège."""
	b = Builder(name, seed, smooth_angle=1.0)
	r = b.rng
	for k in range(7):
		a = k * 2.4
		q = 0.34 * math.sqrt(k / 6.0)
		b.add(blob(0.36 - q * 0.3, 1, T((math.cos(a) * q * 1.5, math.sin(a) * q, 0.1)) @ D(1.25, 1.0, 0.62), r, 0.35, 1.0, 3.0), "plain", clay(color, 0.55))
	for k in range(9):
		a = k * 0.72
		b.add(blob(0.065, 1, T((math.cos(a) * 0.55, math.sin(a) * 0.4, 0.2 + 0.09 * math.sin(k * 2.1))) @ D(1.2, 0.9, 0.9), r, 0.0), "plain", clay("#c98a4a"))
	return b.finish()


def trap(b, xf):
	"""Casier à homards : lattes de bois sur deux arceaux."""
	b.add(box(0.8, 0.5, 0.05, xf @ T((0, 0, 0.03)), 0.0), "wood", clay("#7d5733"))
	for x in (-0.38, 0, 0.38):
		b.add(ring(0.24, 0.022, 7, xf @ T((x, 0, 0.05)) @ R(math.pi / 2, 4, "Z"), math.pi, 0.0, 5), "wood", clay("#7d5733"))
	for k in range(6):
		a = math.pi * (k + 0.5) / 6
		b.add(box(0.82, 0.05, 0.025, xf @ T((0, math.cos(a) * 0.25, 0.05 + math.sin(a) * 0.25)) @ R(a - math.pi / 2, 4, "X"), 0.0), "wood", clay("#a87b4c"))


def traps(name, seed, count):
	b = Builder(name, seed, smooth_angle=0.6)
	spots = [((-0.03, -0.28, 0), 0.06), ((0.06, 0.3, 0), -0.1), ((0.02, 0.0, 0.33), 0.2)]
	for p, a in spots[:count]:
		trap(b, T(p) @ R(a, 4, "Z"))
	return b.finish()


def buoys(name, seed, colors):
	b = Builder(name, seed, smooth_angle=1.0)
	for k, c in enumerate(colors):
		a = k * 2.2
		m = T((math.cos(a) * 0.26, math.sin(a) * 0.24, 0.17)) @ R(0.5 * math.sin(k * 3.0), 4, "Y")
		b.add(blob(0.19, 2, m @ D(1, 1, 1.12), b.rng, 0.0), "plain", clay(c))
		b.add(cone(0.05, 0.035, 0.1, 8, m @ T((0, 0, 0.19))), "plain", clay("#3a3134"))
		b.add(lathe([(0.193, -0.04), (0.193, 0.04)], 14, m), "plain", clay(CREAM))
	return b.finish()


def rope(name, seed):
	b = Builder(name, seed, smooth_angle=1.0)
	for k in range(4):
		b.add(ring(0.33 - k * 0.018, 0.05, 16, T((0.01 * k, 0, 0.05 + k * 0.075)) @ R(math.pi / 2, 4, "X")), "plain", clay(["#c9a568", "#b8935a"][k % 2]))
	b.add(tube((0.3, 0, 0.05), (0.72, 0.16, 0.04), 0.045, 6), "plain", clay("#c9a568"))
	return b.finish()


def barrel(name, seed):
	b = Builder(name, seed, smooth_angle=0.8)
	b.add(lathe([(0.27, 0.0), (0.33, 0.2), (0.345, 0.42), (0.33, 0.64), (0.27, 0.84), (0.24, 0.84), (0.23, 0.8)], 16, T((0, 0, 0))), "wood", clay("#94663a"))
	for z, q in ((0.12, 0.315), (0.3, 0.345), (0.54, 0.345), (0.72, 0.312)):
		b.add(lathe([(q, 0.0), (q + 0.008, 0.02), (q, 0.05)], 16, T((0, 0, z))), "metal", clay(IRON))
	return b.finish()


def catch(name, seed):
	"""Caisses de poisson empilées, celle du dessus pleine sur sa glace."""
	b = Builder(name, seed, smooth_angle=0.7)
	r = b.rng
	for k, c in enumerate(("#4f7f8c", "#c9b27a")):
		z = k * 0.27
		m = T((0.03 * k, -0.02 * k, z)) @ R(0.08 * k, 4, "Z")
		for y in (-0.25, 0.25):
			b.add(box(0.82, 0.04, 0.25, m @ T((0, y, 0.13)), 0.01), "plain", clay(c))
		for x in (-0.4, 0.4):
			b.add(box(0.04, 0.48, 0.25, m @ T((x, 0, 0.13)), 0.01), "plain", clay(c))
		b.add(box(0.78, 0.46, 0.18, m @ T((0, 0, 0.1)), 0.0), "plain", clay("#dfe8e6"))
	for k in range(6):
		m = T((-0.27 + (k % 3) * 0.27, -0.1 + (k // 3) * 0.2, 0.5)) @ R(0.3 * (k % 2) + 1.3, 4, "Z")
		b.add(blob(0.12, 1, m @ D(1.5, 0.55, 0.5), r, 0.0), "plain", clay("#7f9fa8" if k % 2 else "#c98a72"))
		b.add(cone(0.07, 0.0, 0.1, 4, m @ T((0.24, 0, 0)) @ R(-math.pi / 2, 4, "Y") @ D(0.4, 1, 1)), "plain", clay("#5f7f8a"))
	return b.finish()


def anchor(name, seed):
	b = Builder(name, seed, smooth_angle=0.8)
	m = T((0, 0, 0.16)) @ R(1.15, 4, "X")
	iron = clay("#4d4a4c")
	b.add(tube(m @ Vector((0, 0, 0)), m @ Vector((0, 0, 1.05)), 0.055, 8), "metal", iron)
	b.add(tube(m @ Vector((-0.3, 0, 0.84)), m @ Vector((0.3, 0, 0.84)), 0.045, 8), "metal", iron)
	b.add(ring(0.1, 0.03, 10, m @ T((0, 0, 1.14))), "metal", iron)
	b.add(ring(0.42, 0.055, 10, m @ T((0, 0, 0.42)), 2.4, -math.pi / 2 - 1.2), "metal", iron)
	for s in (-1, 1):
		b.add(cone(0.12, 0.0, 0.2, 4, m @ T((s * 0.4, 0, 0.26)) @ R(s * 0.35, 4, "Y") @ D(1, 0.5, 1)), "metal", iron)
	return b.finish()


def build():
	for k, name in enumerate(EMBLEMS):
		b = Builder("emblem_%s_0" % name, 200 + k, smooth_angle=0.75)
		EMBLEMS[name](b, b.rng)
		b.finish()
	net_heap("fishnet_0", 301, "#3f6f73")
	net_heap("fishnet_1", 302, "#a5583c")
	traps("traps_0", 303, 3)
	traps("traps_1", 304, 1)
	buoys("buoys_0", 305, ["#c8502e", "#e2b23c", "#c8502e"])
	buoys("buoys_1", 306, ["#e08a2e", "#efe0c0"])
	rope("rope_0", 307)
	barrel("barrel_0", 308)
	catch("catch_0", 309)
	anchor("anchor_0", 310)
