# La Crémaillère de Calisson (étape 41, lot E) : la gare et son horloge, la petite locomotive à vapeur, les voitures ouvertes,
# la voie à crémaillère, les passages à niveau, les haltes, le belvédère. Tout est sculpté par script.
# Lancer : tools/blender/build.sh  (ou : python railway.py <sortie.glb> avec le module bpy)
#
# Repères : bâtiments : façade vers Blender -y, origine au sol, au milieu. Train : l'avant vers +x, origine sur le dessus du
# ballast, au milieu de la caisse ; les portes du côté droit (Blender -y). Ce qui bouge est un modèle à part, centré sur son axe.
import math
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
import bmesh
from mathutils import Matrix, Vector
from plants import lin, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao  # noqa: E402
from rooms import ball, moved, BRASS, CREAM, DARK, STEEL  # noqa: E402
from halls import box, ring, lathe, tube  # noqa: E402
from palace import letters, flat  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "railway_kit.glb"
OCHRE = lin("#e8bd7c")
OCHRE_L = lin("#f2d29a")
STONE = lin("#efe3c8")
STONE_D = lin("#cdbb98")
SLATE = lin("#5f7480")
SLATE_D = lin("#46565f")
TEAL = lin("#2f8f92")
TEAL_D = lin("#226a6e")
GLASS = lin("#8fc4cf")
GLASS_W = lin("#ffe2a6")
RED = lin("#c8463a")
RED_D = lin("#8f2f2a")
CHAR = lin("#2b2a2e")
IRON = lin("#4a4a50")
WOOD = lin("#b98552")
WOOD_D = lin("#8a5c37")
WOOD_L = lin("#d5a873")
WHITE = lin("#f6efe0")
TAU = math.tau
RX = Matrix.Rotation(math.radians(90), 4, "X")
RY = Matrix.Rotation(math.radians(90), 4, "Y")


def T(x, y, z):
	return Matrix.Translation((x, y, z))


def slab(pts, y0, y1):
	"""Un contour (x, z) debout, épais de y0 à y1."""
	bm = bmesh.new()
	front = [bm.verts.new((x, y0, z)) for x, z in pts]
	back = [bm.verts.new((x, y1, z)) for x, z in pts]
	bm.faces.new(front)
	bm.faces.new(list(reversed(back)))
	n = len(pts)
	for i in range(n):
		j = (i + 1) % n
		bm.faces.new((front[j], front[i], back[i], back[j]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def arched(w, h, seg=10):
	"""Contour d'une baie en plein cintre : largeur w, hauteur totale h, posée en z = 0, centrée."""
	r = w / 2.0
	pts = [(-r, 0.0), (r, 0.0)]
	for k in range(seg + 1):
		a = math.pi * k / seg
		pts.append((r * math.cos(a), h - r + r * math.sin(a)))
	return pts


def bay(b, x, y, z, w, h, door=False):
	"""Une grande baie vitrée cintrée : encadrement de pierre, clé, petits bois, vitre."""
	at = T(x, y, z)
	b.add(moved(slab(arched(w + 0.5, h + 0.25), -0.13, 0.05), at), "plain", solid(STONE))
	b.add(moved(slab(arched(w, h), -0.17, 0.0), at), "glass", solid(GLASS))
	b.add(moved(rbox(-0.2, 0.2, -0.24, 0.0, h - 0.08, h + 0.42, 0.04, 1), at), "plain", solid(STONE_D))
	spring = h - w / 2
	for k in (-1, 0, 1):
		b.add(moved(rbox(k * w / 3.4 - 0.035, k * w / 3.4 + 0.035, -0.22, 0.0, 0.0, spring if k else h - 0.02, 0.0), at), "metal", solid(TEAL_D))
	for zz in (spring, spring * 0.52):
		b.add(moved(rbox(-w / 2, w / 2, -0.21, 0.0, zz - 0.04, zz + 0.04, 0.0), at), "metal", solid(TEAL_D))
	for s in (-1, 1):
		a = math.radians(52) * s
		c = Vector((0, 0, spring))
		p = c + Vector((math.sin(a) * w / 2 * 0.98, 0, math.cos(a) * w / 2 * 0.98))
		b.add(moved(tube([(c.x, -0.19, c.z), (p.x, -0.19, p.z)], [0.03, 0.03], 6), at), "metal", solid(TEAL_D))
	if door:
		b.add(moved(rbox(-w / 2, w / 2, -0.23, 0.0, 0.0, 0.62, 0.02, 1), at), "metal", ao(TEAL, 0.0, 0.62, 0.85))
		for s in (-1, 1):
			b.add(moved(tube([(s * 0.12, -0.3, 0.95), (s * 0.12, -0.3, 1.5)], [0.03, 0.03], 6), at), "metal", solid(BRASS))
	else:
		b.add(moved(rbox(-w / 2 - 0.3, w / 2 + 0.3, -0.3, 0.05, -0.16, 0.0, 0.03, 1), at), "plain", solid(STONE))


def mansard(b, x0, x1, y0, y1, z, h, inset, col):
	"""Un comble à la française : quatre pans raides, une terrasse de zinc, une lisière de pierre."""
	b.add(rbox(x0 - 0.35, x1 + 0.35, y0 - 0.35, y1 + 0.35, z, z + 0.32, 0.08, 2), "plain", ao(STONE, z, z + 0.32, 0.9))
	bm = bmesh.new()
	low = [bm.verts.new(v) for v in ((x0 - 0.12, y0 - 0.12, z + 0.3), (x1 + 0.12, y0 - 0.12, z + 0.3), (x1 + 0.12, y1 + 0.12, z + 0.3), (x0 - 0.12, y1 + 0.12, z + 0.3))]
	top = [bm.verts.new(v) for v in ((x0 + inset, y0 + inset, z + h), (x1 - inset, y0 + inset, z + h), (x1 - inset, y1 - inset, z + h), (x0 + inset, y1 - inset, z + h))]
	for i in range(4):
		j = (i + 1) % 4
		bm.faces.new((low[i], low[j], top[j], top[i]))
	bm.faces.new(top)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	b.add(bm, "roof", ao(col, z, z + h, 0.82))
	b.add(rbox(x0 + inset - 0.12, x1 - inset + 0.12, y0 + inset - 0.12, y1 - inset + 0.12, z + h - 0.04, z + h + 0.14, 0.05, 1), "metal", solid(SLATE_D))


def station():
	"""La gare de Port-Mirabelle : deux ailes à arcades, un pavillon à horloge, un clocheton, une marquise de verre sur le quai."""
	b = Builder("rw_station_0", 1, 40)
	for s in (-1, 1):
		x0, x1 = (5.6, 17.6) if s > 0 else (-17.6, -5.6)
		b.add(rbox(x0, x1, -4.2, 4.6, 0.0, 6.0, 0.12, 2), "plaster", ao(OCHRE, 0.0, 6.0, 0.8))
		b.add(rbox(x0 - 0.12, x1 + 0.12, -4.34, 4.7, 0.0, 0.7, 0.06, 1), "stone", ao(STONE_D, 0.0, 0.7, 0.85))
		for k in range(3):
			bay(b, s * (7.75 + k * 3.85), -4.24, 0.32, 2.2, 4.0)
		for k in range(4):
			xx = s * (5.85 + k * 3.85)
			b.add(rbox(xx - 0.26, xx + 0.26, -4.42, -4.1, 0.6, 5.7, 0.05, 1), "plain", ao(STONE, 0.6, 5.7, 0.9))
		mansard(b, x0, x1, -4.2, 4.6, 6.0, 2.5, 1.2, SLATE)
		# Lucarnes rondes dans la pente du toit.
		for k in range(3):
			xx = s * (7.75 + k * 3.85)
			b.add(moved(lathe([(0.0, -0.75), (0.62, -0.7), (0.74, 0.0), (0.0, 0.05)], 20), T(xx, -4.0, 7.25) @ RX), "plain", solid(STONE))
			b.add(moved(lathe([(0.0, 0.0), (0.46, 0.0), (0.46, 0.1), (0.0, 0.1)], 18), T(xx, -4.06, 7.25) @ RX), "glass", solid(GLASS))
	# Le pavillon central, plus haut, en avant.
	b.add(rbox(-5.6, 5.6, -5.0, 5.0, 0.0, 8.6, 0.14, 2), "plaster", ao(OCHRE_L, 0.0, 8.6, 0.82))
	b.add(rbox(-5.75, 5.75, -5.16, 5.1, 0.0, 0.7, 0.06, 1), "stone", ao(STONE_D, 0.0, 0.7, 0.85))
	for s in (-1, 1):
		for xx in (5.2, 1.95):
			# (Ceux du milieu s'arrêtent sous l'enseigne.)
			top = 8.3 if xx > 3 else 5.75
			b.add(rbox(s * xx - 0.36, s * xx + 0.36, -5.3, -4.9, 0.6, top, 0.07, 1), "plain", ao(STONE, 0.6, top, 0.9))
	bay(b, 0.0, -5.04, 0.05, 2.9, 5.2, True)
	for s in (-1, 1):
		bay(b, s * 3.55, -5.04, 0.05, 2.2, 4.6, True)
	b.add(rbox(-5.9, 5.9, -5.45, 5.2, 5.75, 6.05, 0.06, 1), "plain", solid(STONE))
	b.add(rbox(-4.7, 4.7, -5.24, -4.9, 6.35, 7.55, 0.1, 2), "metal", ao(TEAL, 6.35, 7.55, 0.88))
	letters(b, "PORT-MIRABELLE", 0, -5.3, 6.66, 0.86, CREAM, "lamp", 0.12, 1.04)
	b.add(rbox(-6.05, 6.05, -5.5, 5.3, 8.4, 8.85, 0.1, 2), "plain", ao(STONE, 8.4, 8.85, 0.92))
	# Le fronton rond et la grande horloge, allumée la nuit.
	pts = [(-4.3, 8.8), (4.3, 8.8), (4.3, 9.5)]
	for k in range(17):
		a = math.pi * k / 16
		pts.append((2.75 * math.cos(a), 10.05 + 2.45 * math.sin(a)))
	pts += [(-4.3, 9.5)]
	b.add(slab(pts, -5.2, -4.4), "plaster", ao(OCHRE_L, 8.8, 12.4, 0.9))
	rim = [(2.95 * math.cos(math.pi * k / 20), -4.85, 10.05 + 2.66 * math.sin(math.pi * k / 20)) for k in range(21)]
	b.add(tube([(4.5, -4.85, 9.55)] + [(2.95, -4.85, 9.75)] + rim + [(-2.95, -4.85, 9.75), (-4.5, -4.85, 9.55)], [0.2] * 25, 8), "plain", solid(STONE))
	b.add(moved(lathe([(0.0, -0.1), (1.62, -0.1), (1.62, 0.22), (1.44, 0.3), (0.0, 0.3)], 36), T(0, -5.2, 10.2) @ RX), "metal", solid(TEAL_D))
	b.add(moved(lathe([(0.0, 0.0), (1.4, 0.0), (1.4, 0.06), (0.0, 0.06)], 36), T(0, -5.48, 10.2) @ RX), "lamp", solid(lin("#fff0cf")))
	for k in range(12):
		a = TAU * k / 12
		big = k % 3 == 0
		b.add(moved(rbox(-0.05 if big else -0.03, 0.05 if big else 0.03, -5.58, -5.5, 0.98 if big else 1.1, 1.28, 0.0), T(0, 0, 10.2) @ Matrix.Rotation(a, 4, "Y")), "plain", solid(CHAR))
	# Le comble du pavillon et son clocheton.
	mansard(b, -5.6, 5.6, -4.3, 5.0, 8.85, 3.1, 1.6, SLATE)
	b.add(rbox(-1.5, 1.5, -1.1, 1.9, 12.0, 13.9, 0.08, 1), "plain", ao(STONE, 12.0, 13.9, 0.85))
	for s in (-1, 1):
		b.add(moved(slab(arched(0.85, 1.3), -0.06, 0.06), T(s * 0.72, -1.12, 12.4)), "plain", solid(CHAR))
	b.add(moved(lathe([(1.95, 0.0), (1.9, 0.22), (1.5, 0.5), (1.32, 1.0), (0.92, 1.7), (0.34, 2.15), (0.1, 2.6), (0.05, 3.5), (0.0, 3.5)], 8), T(0, 0.4, 13.85) @ Matrix.Rotation(math.radians(22.5), 4, "Z")), "metal", ao(TEAL, 13.85, 17.0, 0.8))
	b.add(ball(0.17, 0, 0.4, 17.3, 2), "metal", solid(BRASS))
	# La marquise du quai : poteaux de fonte, arcs, verrière en pente.
	for k in range(9):
		xx = -16.4 + k * 4.1
		b.add(lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.18), (0.13, 0.34), (0.085, 0.7), (0.075, 3.0), (0.13, 3.15), (0.13, 3.25), (0.0, 3.25)], 12, xx, -7.7, 0), "metal", ao(TEAL_D, 0.0, 3.2, 0.8))
		curve = [(xx, -7.7, 2.7), (xx, -7.3, 3.2), (xx, -6.5, 3.55), (xx, -5.2, 3.82)]
		b.add(tube(curve, [0.05, 0.05, 0.05, 0.05], 6), "metal", solid(TEAL_D))
		b.add(tube([(xx, -8.5, 3.28), (xx, -4.6, 4.06)], [0.07, 0.07], 6), "metal", solid(TEAL_D))
	bm = rbox(-17.0, 17.0, -2.02, 2.02, -0.03, 0.03, 0.0, 1)
	b.add(moved(bm, T(0, -6.55, 3.74) @ Matrix.Rotation(math.radians(11.4), 4, "X")), "metal", solid(lin("#bfe0e2")))
	for k in range(34):
		xx = -16.75 + k * 1.015
		b.add(moved(rbox(-0.025, 0.025, -2.02, 2.02, 0.02, 0.09, 0.0), T(xx, -6.55, 3.74) @ Matrix.Rotation(math.radians(11.4), 4, "X")), "metal", solid(TEAL_D))
		b.add(moved(slab([(-0.4, 0.0), (0.4, 0.0), (0.4, -0.18), (0.0, -0.42), (-0.4, -0.18)], -0.025, 0.025), T(xx, -8.55, 3.33)), "metal", solid(TEAL if k % 2 else CREAM))
	b.add(rbox(-17.0, 17.0, -8.62, -8.46, 3.24, 3.4, 0.03, 1), "metal", solid(TEAL_D))
	return b.finish()


def needle():
	"""L'horloge vit : la grande et la petite aiguille, à la verticale, centrées sur l'axe."""
	for name, l, w in (("rw_hand_0", 1.12, 0.05), ("rw_hand_1", 0.78, 0.075)):
		b = Builder(name, 2, 40)
		b.add(slab([(-w, -0.2), (w, -0.2), (w * 0.8, l * 0.8), (0, l), (-w * 0.8, l * 0.8)], -0.03, 0.0), "plain", solid(CHAR))
		b.add(moved(lathe([(0, 0), (0.1, 0), (0.1, 0.05), (0, 0.05)], 14), RX), "metal", solid(BRASS))
		b.finish()


# ————————————————————————— La voie —————————————————————————

def track():
	"""1,4 m de voie étroite : deux traverses, deux rails, la crémaillère au milieu."""
	b = Builder("rw_track_0", 3, 40)
	for x in (-0.35, 0.35):
		b.add(rbox(x - 0.13, x + 0.13, -0.95, 0.95, -0.03, 0.07, 0.02, 1), "wood", ao(WOOD_D, -0.03, 0.07, 0.85))
		for s in (-1, 1):
			b.add(rbox(x - 0.09, x + 0.09, s * 0.55 - 0.12, s * 0.55 + 0.12, 0.06, 0.09, 0.0), "metal", solid(IRON))
	for s in (-1, 1):
		b.add(rbox(-0.71, 0.71, s * 0.55 - 0.035, s * 0.55 + 0.035, 0.07, 0.17, 0.0), "metal", solid(lin("#9a9692")))
	for s in (-1, 1):
		b.add(rbox(-0.71, 0.71, s * 0.05 - 0.018, s * 0.05 + 0.018, 0.07, 0.16, 0.0), "metal", solid(IRON))
	for k in range(9):
		xx = -0.62 + k * 0.155
		b.add(rbox(xx - 0.035, xx + 0.035, -0.05, 0.05, 0.11, 0.145, 0.0), "metal", solid(STEEL))
	return b.finish()


def planks():
	"""Le plancher d'un passage à niveau : 1 m de large entre et autour des rails (la route passe dessus)."""
	b = Builder("rw_planks_0", 4, 40)
	for y0, y1 in ((-1.25, -0.66), (-0.44, -0.12), (0.12, 0.44), (0.66, 1.25)):
		b.add(rbox(-0.49, 0.49, y0, y1, 0.02, 0.15, 0.02, 1), "wood", ao(WOOD, 0.02, 0.15, 0.85))
	return b.finish()


def buffer_stop():
	b = Builder("rw_buffer_0", 5, 40)
	b.add(rbox(-0.55, 0.1, -1.1, 1.1, 0.0, 0.5, 0.06, 2), "stone", ao(STONE_D, 0.0, 0.5, 0.8))
	for s in (-1, 1):
		b.add(tube([(-0.9, s * 0.62, 0.1), (0.0, s * 0.62, 1.12)], [0.075, 0.075], 8), "metal", solid(IRON))
		b.add(tube([(0.0, s * 0.62, 0.1), (0.0, s * 0.62, 1.2)], [0.085, 0.085], 8), "metal", solid(IRON))
		b.add(moved(lathe([(0, 0), (0.09, 0), (0.09, 0.2), (0.24, 0.22), (0.24, 0.3), (0, 0.34)], 16), T(0.12, s * 0.62, 0.98) @ RY), "metal", solid(CHAR))
	b.add(rbox(-0.12, 0.12, -1.15, 1.15, 0.78, 1.18, 0.05, 1), "wood", solid(RED))
	for k in (-1, 0, 1):
		b.add(moved(rbox(-0.13, 0.14, -0.12, 0.12, 0.77, 1.19, 0.0), T(0, k * 0.72, 0)), "plain", solid(WHITE))
	b.add(ball(0.11, -0.02, 0, 1.36, 2), "lamp", solid(lin("#ff5a48")))
	return b.finish()


# ————————————————————————— Le train —————————————————————————

def engine():
	"""« La Cigale » : une petite locomotive de montagne, la chaudière penchée pour rester droite dans la côte."""
	b = Builder("rw_loco_0", 6, 40)
	# Le châssis, les tampons, les marchepieds.
	b.add(rbox(-2.7, 2.7, -0.98, 0.98, 0.62, 0.86, 0.05, 2), "metal", ao(RED_D, 0.62, 0.86, 0.85))
	for s in (-1, 1):
		b.add(rbox(s * 2.72 - 0.1, s * 2.72 + 0.1, -1.12, 1.12, 0.5, 0.95, 0.05, 2), "metal", solid(RED))
		for t in (-1, 1):
			b.add(moved(lathe([(0, 0), (0.07, 0), (0.07, 0.16), (0.2, 0.18), (0.2, 0.25), (0, 0.28)], 16), T(s * 2.8, t * 0.66, 0.74) @ (RY if s > 0 else Matrix.Rotation(math.radians(-90), 4, "Y"))), "metal", solid(CHAR))
		b.add(moved(rbox(-0.22, 0.22, -0.2, 0.2, 0.28, 0.34, 0.02, 1), T(-1.9, s * 1.12, 0)), "metal", solid(IRON))
		b.add(tube([(-1.9, s * 1.05, 0.34), (-1.9, s * 0.95, 0.7)], [0.03, 0.03], 6), "metal", solid(IRON))
	# Les caisses à eau, de chaque côté, bordées de laiton.
	for s in (-1, 1):
		b.add(rbox(-0.75, 1.55, s * 0.78 - 0.24, s * 0.78 + 0.24, 0.86, 1.72, 0.09, 3), "paint", ao(WHITE, 0.86, 1.72, 0.82))
		b.add(rbox(-0.6, 1.4, s * 1.03 - 0.012, s * 1.03 + 0.012, 0.98, 1.6, 0.0), "metal", solid(BRASS))
		b.add(rbox(-0.55, 1.35, s * 1.036 - 0.012, s * 1.036 + 0.012, 1.03, 1.55, 0.0), "paint", solid(lin("#e8dcc6")))
	letters(b, "LA CIGALE", 0.4, -1.075, 1.19, 0.3, BRASS, "metal", 0.03)
	bpy.context.view_layer.update()
	# La chaudière, penchée vers l'avant (elle redevient droite dans la montée).
	tilt = T(-0.7, 0, 1.58) @ Matrix.Rotation(math.radians(90 + 7), 4, "Y")
	b.add(moved(lathe([(0, 0), (0.6, 0), (0.6, 2.55), (0.6, 2.56), (0.64, 2.6), (0.64, 3.1), (0.56, 3.16), (0.0, 3.2)], 24), tilt), "metal", solid(CHAR))
	for z in (0.35, 1.2, 2.05):
		b.add(moved(ring(0.605, 0.028, 28, 6), tilt @ T(0, 0, z)), "metal", solid(BRASS))
	b.add(moved(lathe([(0, 0), (0.42, 0), (0.42, 0.05), (0.1, 0.09), (0, 0.09)], 20), tilt @ T(0, 0, 3.18)), "metal", solid(IRON))
	b.add(moved(ring(0.42, 0.03, 24, 6), tilt @ T(0, 0, 3.21)), "metal", solid(BRASS))
	b.add(moved(rbox(-0.04, 0.04, -0.3, 0.3, 0, 0.05, 0.0), tilt @ T(0, 0, 3.26)), "metal", solid(STEEL))
	# Cheminée évasée, dôme de laiton, sifflet, lanterne.
	b.add(lathe([(0.0, 0.0), (0.2, 0.0), (0.17, 0.12), (0.16, 0.6), (0.2, 0.72), (0.33, 0.98), (0.35, 1.1), (0.26, 1.13), (0.2, 1.06), (0.0, 1.06)], 20, 1.92, 0, 1.82), "metal", solid(CHAR))
	b.add(moved(ring(0.34, 0.035, 24, 6), T(1.92, 0, 2.9)), "metal", solid(BRASS))
	b.add(lathe([(0.0, 0.0), (0.33, 0.0), (0.27, 0.1), (0.26, 0.34), (0.2, 0.52), (0.08, 0.61), (0.0, 0.62)], 20, 0.72, 0, 2.02), "metal", solid(BRASS))
	b.add(lathe([(0, 0), (0.05, 0), (0.05, 0.12), (0.08, 0.14), (0.08, 0.32), (0.03, 0.38), (0, 0.38)], 12, -0.05, 0.18, 2.14), "metal", solid(BRASS))
	b.add(rbox(2.5, 2.72, -0.14, 0.14, 0.95, 1.3, 0.04, 1), "metal", solid(TEAL_D))
	b.add(moved(lathe([(0, 0), (0.12, 0), (0.13, 0.05), (0.0, 0.08)], 16), T(2.72, 0, 1.13) @ RY), "lamp", solid(lin("#fff0c0")))
	# L'abri du mécanicien : ouvert, un toit bombé posé sur quatre montants (on le voit travailler).
	b.add(rbox(-2.62, -0.78, -1.0, 1.0, 0.84, 0.94, 0.02, 1), "wood", solid(WOOD_D))
	b.add(rbox(-0.95, -0.72, -1.0, 1.0, 0.9, 2.05, 0.06, 2), "paint", ao(WHITE, 0.9, 2.05, 0.85))
	for s in (-1, 1):
		b.add(rbox(-2.6, -1.95, s * 0.98 - 0.05, s * 0.98 + 0.05, 0.9, 1.75, 0.04, 2), "paint", ao(WHITE, 0.9, 1.75, 0.85))
		b.add(rbox(-1.3, -0.8, s * 0.98 - 0.05, s * 0.98 + 0.05, 0.9, 1.75, 0.04, 2), "paint", ao(WHITE, 0.9, 1.75, 0.85))
		for x in (-2.52, -0.84):
			b.add(tube([(x, s * 0.95, 1.7), (x, s * 0.95, 2.72)], [0.04, 0.04], 8), "metal", solid(BRASS))
	b.add(rbox(-2.66, -2.56, -1.0, 1.0, 0.9, 1.75, 0.03, 1), "paint", ao(WHITE, 0.9, 1.75, 0.85))
	for r, z, ang in ((0.13, 1.72, 0), (0.09, 1.5, 0.4), (0.09, 1.5, -0.4)):
		b.add(moved(lathe([(0, 0), (r, 0), (r, 0.05), (0, 0.05)], 14), T(-0.97, ang * 1.1, z + 0.2) @ Matrix.Rotation(math.radians(-90), 4, "Y")), "metal", solid(BRASS))
		b.add(moved(lathe([(0, 0), (r * 0.8, 0), (r * 0.8, 0.01), (0, 0.01)], 14), T(-1.021, ang * 1.1, z + 0.2) @ Matrix.Rotation(math.radians(-90), 4, "Y")), "plain", solid(WHITE))
	b.add(tube([(-1.02, 0.3, 1.2), (-1.35, 0.3, 1.62)], [0.025, 0.02], 6), "metal", solid(STEEL))
	b.add(ball(0.05, -1.35, 0.3, 1.64, 2), "metal", solid(RED))
	return b.finish()


def engine_roof():
	"""Le toit de l'abri, à part : il s'efface quand on regarde dedans."""
	b = Builder("rw_locoroof_0", 7, 40)
	pts = []
	for k in range(13):
		a = math.pi * (0.18 + 0.64 * k / 12)
		pts.append((1.42 * math.cos(a), 1.9 + 1.0 * math.sin(a)))
	inner = [(x * 0.96, z - 0.07) for x, z in reversed(pts)]
	b.add(moved(slab(pts + inner, -2.8, -0.55), Matrix.Rotation(math.radians(-90), 4, "Z") @ T(0, 0, 0)), "paint2", ao(WHITE, 2.4, 2.9, 0.85))
	return b.finish()


def axle():
	"""Un essieu : deux roues à rayons rouges, cerclées d'acier (tournent autour de y)."""
	b = Builder("rw_axle_0", 8, 40)
	for s in (-1, 1):
		at = T(0, s * 0.62, 0) @ RX
		b.add(moved(ring(0.36, 0.055, 26, 8), at), "metal", solid(STEEL))
		b.add(moved(ring(0.3, 0.035, 24, 6), at), "metal", solid(RED))
		b.add(moved(lathe([(0, -0.07), (0.1, -0.07), (0.1, 0.07), (0, 0.07)], 14), at), "metal", solid(RED_D))
		for k in range(8):
			a = TAU * k / 8
			b.add(tube([(0.08 * math.cos(a), s * 0.62, 0.08 * math.sin(a)), (0.31 * math.cos(a), s * 0.62, 0.31 * math.sin(a))], [0.03, 0.024], 6), "metal", solid(RED))
		b.add(moved(rbox(0.06, 0.24, -0.02, 0.02, -0.06, 0.06, 0.02, 1), T(0, s * 0.7, 0)), "metal", solid(IRON))
	b.add(moved(lathe([(0, -0.62), (0.05, -0.62), (0.05, 0.62), (0, 0.62)], 8), RX), "metal", solid(IRON))
	# Le pignon denté, au milieu, qui mord la crémaillère.
	b.add(moved(lathe([(0, -0.045), (0.27, -0.045), (0.27, 0.045), (0, 0.045)], 18), RX), "metal", solid(BRASS))
	for k in range(14):
		a = TAU * k / 14
		b.add(moved(rbox(0.25, 0.33, -0.04, 0.04, -0.03, 0.03, 0.0), Matrix.Rotation(a, 4, "Y")), "metal", solid(BRASS))
	return b.finish()


def rod():
	"""La bielle qui relie les deux roues : elle garde son horizontale en tournant avec elles."""
	b = Builder("rw_rod_0", 9, 40)
	for s in (-1, 1):
		b.add(rbox(-0.95, 0.95, s * 0.76 - 0.025, s * 0.76 + 0.025, -0.045, 0.045, 0.02, 1), "metal", solid(STEEL))
		for x in (-0.9, 0.9):
			b.add(moved(lathe([(0, -0.045), (0.085, -0.045), (0.085, 0.045), (0, 0.045)], 12), T(x, s * 0.76, 0) @ RX), "metal", solid(BRASS))
	return b.finish()


BENCHES = [-2.95, -1.75, 1.35, 2.55]


def wagon():
	"""La voiture d'été : ouverte, lambris vernis, bancs à lattes de part et d'autre d'une entrée au milieu, garde-corps en fer."""
	b = Builder("rw_car_0", 10, 40)
	b.add(rbox(-3.9, 3.9, -1.0, 1.0, 0.44, 0.6, 0.04, 2), "metal", ao(CHAR, 0.44, 0.6, 0.9))
	b.add(rbox(-3.8, 3.8, -1.1, 1.1, 0.6, 0.68, 0.02, 1), "wood", solid(WOOD))
	for k in range(9):
		y = -0.98 + k * 0.245
		b.add(rbox(-3.78, 3.78, y - 0.008, y + 0.008, 0.676, 0.684, 0.0), "wood", solid(WOOD_D))
	# Les flancs : panneaux peints, main courante de bois, une ouverture au milieu côté quai.
	def side(y, x0, x1):
		s = -1 if y < 0 else 1
		b.add(rbox(x0, x1, y - 0.05, y + 0.05, 0.6, 1.26, 0.03, 2), "paint", ao(WHITE, 0.6, 1.26, 0.84))
		b.add(rbox(x0 + 0.1, x1 - 0.1, y + s * 0.045, y + s * 0.065, 0.72, 1.12, 0.0), "paint2", solid(WHITE))
		b.add(rbox(x0 - 0.02, x1 + 0.02, y - 0.08, y + 0.08, 1.26, 1.33, 0.03, 2), "wood", solid(WOOD_L))
		b.add(rbox(x0, x1, y + s * 0.04, y + s * 0.075, 0.6, 0.67, 0.0), "metal", solid(BRASS))
	side(-1.08, -3.8, -0.62)
	side(-1.08, 0.62, 3.8)
	side(1.08, -3.8, 3.8)
	for s in (-1, 1):
		b.add(rbox(s * 3.8 - 0.05, s * 3.8 + 0.05, -1.08, 1.08, 0.6, 1.26, 0.03, 2), "paint", ao(WHITE, 0.6, 1.26, 0.84))
		b.add(rbox(s * 3.8 - 0.08, s * 3.8 + 0.08, -1.12, 1.12, 1.26, 1.33, 0.03, 2), "wood", solid(WOOD_L))
		b.add(moved(lathe([(0, 0), (0.07, 0), (0.07, 0.22), (0.16, 0.24), (0.16, 0.3), (0, 0.32)], 12), T(s * 3.86, 0, 0.6) @ (RY if s > 0 else Matrix.Rotation(math.radians(-90), 4, "Y"))), "metal", solid(IRON))
		# Un arceau de fer forgé à chaque bout, avec sa lanterne.
		arc = [(s * 3.74, -1.04, 1.3), (s * 3.74, -1.04, 2.1), (s * 3.74, -0.72, 2.5), (s * 3.74, 0, 2.64), (s * 3.74, 0.72, 2.5), (s * 3.74, 1.04, 2.1), (s * 3.74, 1.04, 1.3)]
		b.add(tube(arc, [0.035] * 7, 8), "metal", solid(CHAR))
		b.add(ball(0.1, s * 3.74, 0, 2.46, 2), "lamp", solid(GLASS_W))
	# Les bancs, dossiers bas, tous tournés vers la montée.
	for x in BENCHES:
		for s in (-1, 1):
			y = s * 0.63
			for k in range(3):
				b.add(rbox(x - 0.22 + k * 0.155, x - 0.09 + k * 0.155, y - 0.36, y + 0.36, 1.02, 1.06, 0.015, 1), "wood", solid(WOOD_L if k % 2 else WOOD))
			for z in (1.18, 1.32, 1.46):
				b.add(rbox(x - 0.31, x - 0.27, y - 0.36, y + 0.36, z - 0.05, z + 0.05, 0.015, 1), "wood", solid(WOOD_L))
			for t in (-1, 1):
				b.add(tube([(x + 0.16, y + t * 0.3, 0.68), (x + 0.16, y + t * 0.3, 1.02)], [0.022, 0.022], 6), "metal", solid(CHAR))
				b.add(tube([(x - 0.24, y + t * 0.3, 0.68), (x - 0.29, y + t * 0.3, 1.5)], [0.022, 0.022], 6), "metal", solid(CHAR))
	# Le marchepied, sous l'entrée.
	b.add(rbox(-0.55, 0.55, -1.42, -1.08, 0.3, 0.36, 0.02, 1), "wood", solid(WOOD))
	for s in (-1, 1):
		b.add(tube([(s * 0.5, -1.3, 0.33), (s * 0.5, -1.02, 0.6)], [0.025, 0.025], 6), "metal", solid(IRON))
		b.add(tube([(s * 0.62, -1.1, 0.7), (s * 0.62, -1.1, 1.5), (s * 0.62, -1.02, 1.56)], [0.028, 0.028, 0.028], 8), "metal", solid(BRASS))
	# Les bogies.
	for s in (-1, 1):
		for t in (-1, 1):
			b.add(rbox(s * 2.5 - 0.72, s * 2.5 + 0.72, t * 0.78 - 0.04, t * 0.78 + 0.04, 0.24, 0.42, 0.04, 2), "metal", solid(IRON))
	return b.finish()


def wagon_gate():
	"""Le portillon de fer du milieu, gonds à gauche (x = 0) : il s'ouvre vers le quai."""
	b = Builder("rw_wicket_0", 11, 40)
	for z in (0.12, 0.62):
		b.add(tube([(0.03, 0, z), (1.2, 0, z)], [0.024, 0.024], 6), "metal", solid(CHAR))
	for k in range(7):
		xx = 0.05 + k * 0.19
		b.add(tube([(xx, 0, 0.08), (xx, 0, 0.66)], [0.018, 0.018], 6), "metal", solid(CHAR))
	b.add(moved(ring(0.13, 0.018, 18, 6), T(0.62, 0, 0.37) @ RX), "metal", solid(BRASS))
	return b.finish()


def small_axle():
	b = Builder("rw_axle_1", 12, 40)
	for s in (-1, 1):
		b.add(moved(lathe([(0, -0.05), (0.24, -0.05), (0.29, -0.03), (0.29, 0.04), (0, 0.05)], 20), T(0, s * 0.6, 0) @ RX), "metal", solid(STEEL))
		for k in range(4):
			a = TAU * k / 4
			b.add(moved(lathe([(0, 0), (0.045, 0), (0.045, 0.012), (0, 0.012)], 8), T(0.15 * math.cos(a), s * 0.655, 0.15 * math.sin(a)) @ RX), "metal", solid(CHAR))
	b.add(moved(lathe([(0, -0.6), (0.045, -0.6), (0.045, 0.6), (0, 0.6)], 8), RX), "metal", solid(IRON))
	return b.finish()


# ————————————————————————— Les passages à niveau —————————————————————————

def barrier():
	"""Le pied de la barrière : un caisson peint, l'axe du bras à 1 m du sol, les deux feux et la croix."""
	b = Builder("rw_barrier_0", 13, 40)
	b.add(rbox(-0.32, 0.32, -0.3, 0.3, 0.0, 0.14, 0.04, 1), "stone", solid(STONE_D))
	b.add(rbox(-0.22, 0.22, -0.2, 0.2, 0.12, 1.18, 0.06, 2), "metal", ao(WHITE, 0.12, 1.18, 0.82))
	b.add(rbox(-0.235, 0.235, -0.215, 0.215, 0.5, 0.72, 0.02, 1), "metal", solid(RED))
	b.add(tube([(0.0, 0.24, 1.1), (0.0, 0.24, 3.15)], [0.055, 0.05], 10), "metal", ao(WHITE, 1.1, 3.1, 0.9))
	for s in (-1, 1):
		b.add(moved(rbox(-0.72, 0.72, -0.03, 0.03, -0.1, 0.1, 0.02, 1), T(0, 0.17, 2.75) @ Matrix.Rotation(math.radians(s * 32), 4, "Y")), "metal", solid(WHITE))
		for t in (-1, 1):
			b.add(moved(rbox(t * 0.55 - 0.17, t * 0.55 + 0.17, -0.036, 0.036, -0.105, 0.105, 0.0), T(0, 0.168, 2.75) @ Matrix.Rotation(math.radians(s * 32), 4, "Y")), "metal", solid(RED))
	b.add(rbox(-0.46, 0.46, 0.08, 0.2, 1.86, 2.18, 0.05, 2), "metal", solid(CHAR))
	for s in (-1, 1):
		b.add(moved(lathe([(0, 0), (0.15, 0), (0.17, 0.1), (0.13, 0.1), (0.12, 0.04), (0, 0.04)], 16), T(s * 0.25, 0.08, 2.02) @ RX), "metal", solid(IRON))
	b.add(lathe([(0.0, 0.0), (0.2, 0.0), (0.18, 0.07), (0.1, 0.17), (0.0, 0.2)], 16, 0, 0.24, 3.14), "metal", solid(BRASS))
	return b.finish()


def barrier_bits():
	"""Le bras rayé (axe en x = 0), et le feu rouge qui clignote."""
	b = Builder("rw_boom_0", 14, 40)
	n = 9
	for k in range(n):
		b.add(tube([(0.2 + k * 0.5, 0, 0), (0.2 + (k + 1) * 0.5, 0, 0)], [0.075 - k * 0.0035, 0.0715 - k * 0.0035], 10), "metal", solid(RED if k % 2 else WHITE))
	b.add(rbox(-0.85, 0.25, -0.05, 0.05, -0.07, 0.07, 0.02, 1), "metal", solid(IRON))
	b.add(rbox(-1.05, -0.62, -0.13, 0.13, -0.2, 0.2, 0.05, 2), "metal", solid(CHAR))
	for k in range(5):
		x = 1.0 + k * 0.8
		b.add(tube([(x, 0, -0.05), (x, 0, -0.42)], [0.012, 0.012], 5), "metal", solid(WHITE))
	b.add(tube([(1.0, 0, -0.42), (4.2, 0, -0.42)], [0.014, 0.014], 5), "metal", solid(WHITE))
	b.add(ball(0.07, 4.72, 0, 0, 2), "lamp", solid(lin("#ff4a3a")))
	b.finish()
	b = Builder("rw_blink_0", 15, 40)
	b.add(moved(lathe([(0, 0), (0.12, 0), (0.1, 0.05), (0, 0.07)], 16), RX), "lamp", solid(lin("#ff3b2c")))
	b.finish()


# ————————————————————————— Haltes et belvédère —————————————————————————

def halt():
	"""L'abri d'une halte : trois murs de bois, un toit à deux pentes festonné, un banc, une horloge (façade vers -y)."""
	b = Builder("rw_halt_0", 16, 40)
	b.add(rbox(-2.6, 2.6, 0.85, 1.05, 0.0, 2.7, 0.04, 1), "paint", ao(WHITE, 0.0, 2.7, 0.8))
	for s in (-1, 1):
		b.add(rbox(s * 2.55 - 0.08, s * 2.55 + 0.08, -0.35, 1.05, 0.0, 2.7, 0.04, 1), "paint", ao(WHITE, 0.0, 2.7, 0.8))
		b.add(rbox(s * 2.55 - 0.1, s * 2.55 + 0.1, -0.98, -0.78, 0.0, 2.7, 0.03, 1), "wood", ao(WOOD, 0.0, 2.7, 0.85))
	for k in range(10):
		x = -2.35 + k * 0.52
		b.add(rbox(x - 0.012, x + 0.012, 0.835, 0.86, 0.1, 2.6, 0.0), "plain", solid(STONE_D))
	for s in (-1, 1):
		b.add(moved(rbox(-3.05, 3.05, -0.95 if s < 0 else -0.86, 0.86 if s < 0 else 0.95, -0.05, 0.05, 0.02, 1), T(0, 0.02 + s * 0.74, 3.0) @ Matrix.Rotation(math.radians(-s * 24), 4, "X")), "roof", solid(lin("#c9714a")))
	for k in range(12):
		b.add(moved(slab([(-0.25, 0.0), (0.25, 0.0), (0.25, -0.12), (0.0, -0.3), (-0.25, -0.12)], -0.02, 0.02), T(-2.8 + k * 0.509, -1.56, 2.68)), "wood", solid(CREAM if k % 2 else TEAL))
	b.add(rbox(-1.7, 1.7, 0.32, 0.78, 0.44, 0.52, 0.03, 1), "wood", solid(WOOD_L))
	for x in (-1.4, 1.4):
		b.add(rbox(x - 0.05, x + 0.05, 0.36, 0.74, 0.0, 0.45, 0.02, 1), "metal", solid(CHAR))
	b.add(moved(lathe([(0, 0), (0.3, 0), (0.33, 0.06), (0, 0.09)], 20), T(0, 0.85, 2.2) @ RX), "metal", solid(TEAL_D))
	b.add(moved(lathe([(0, 0), (0.25, 0), (0.25, 0.02), (0, 0.02)], 20), T(0, 0.75, 2.2) @ RX), "lamp", solid(WHITE))
	return b.finish()


def sign(name, text, size, wide):
	"""Le nom de la halte, sur deux poteaux, lisible du sud."""
	b = Builder(name, 17, 40)
	for s in (-1, 1):
		b.add(tube([(s * (wide / 2 - 0.2), 0, 0), (s * (wide / 2 - 0.2), 0, 2.15)], [0.05, 0.05], 8), "metal", solid(TEAL_D))
		b.add(ball(0.09, s * (wide / 2 - 0.2), 0, 2.2, 2), "metal", solid(BRASS))
	b.add(rbox(-wide / 2, wide / 2, -0.06, 0.06, 1.25, 2.0, 0.05, 2), "metal", solid(WHITE))
	b.add(rbox(-wide / 2 + 0.06, wide / 2 - 0.06, -0.075, 0.0, 1.31, 1.94, 0.04, 2), "metal", solid(TEAL))
	letters(b, text, 0, -0.1, 1.47, size, CREAM, "lamp", 0.05)
	return b.finish()


def viewer():
	"""La longue-vue du belvédère : un pied, un œil de laiton tourné vers le sud."""
	b = Builder("rw_viewer_0", 18, 40)
	b.add(lathe([(0, 0), (0.34, 0), (0.3, 0.1), (0.12, 0.2), (0.09, 1.05), (0.14, 1.12), (0, 1.14)], 16), "metal", ao(TEAL_D, 0, 1.1, 0.8))
	b.finish()
	b = Builder("rw_viewer_1", 19, 40)
	at = Matrix.Rotation(math.radians(8), 4, "X")
	b.add(moved(rbox(-0.22, 0.22, -0.34, 0.3, -0.16, 0.17, 0.1, 3), at), "metal", solid(TEAL))
	for s in (-1, 1):
		b.add(moved(lathe([(0, 0), (0.1, 0), (0.12, 0.2), (0.12, 0.26), (0.0, 0.26)], 16), at @ T(s * 0.11, -0.32, 0.0) @ RX), "metal", solid(BRASS))
		b.add(moved(lathe([(0, 0), (0.05, 0), (0.065, 0.12), (0, 0.12)], 12), at @ T(s * 0.09, 0.3, 0.0) @ Matrix.Rotation(math.radians(-90), 4, "X")), "metal", solid(CHAR))
	return b.finish()


def rail_fence():
	"""Garde-corps du belvédère : 2 m de fer peint et sa main courante de bois."""
	b = Builder("rw_fence_0", 20, 40)
	for x in (-1.0, 0.0, 1.0):
		b.add(rbox(x - 0.05, x + 0.05, -0.05, 0.05, 0.0, 0.92, 0.02, 1), "metal", ao(TEAL_D, 0, 0.92, 0.85))
	for z in (0.3, 0.6):
		b.add(tube([(-1.0, 0, z), (1.0, 0, z)], [0.022, 0.022], 6), "metal", solid(TEAL_D))
	b.add(rbox(-1.02, 1.02, -0.08, 0.08, 0.9, 0.98, 0.03, 2), "wood", solid(WOOD_L))
	return b.finish()


def luggage():
	"""Un chariot de quai et ses malles."""
	b = Builder("rw_luggage_0", 21, 40)
	b.add(rbox(-0.9, 0.9, -0.45, 0.45, 0.42, 0.5, 0.02, 1), "wood", solid(WOOD))
	for x in (-0.6, 0.6):
		for s in (-1, 1):
			b.add(moved(ring(0.2, 0.035, 18, 6), T(x, s * 0.5, 0.22) @ RX), "metal", solid(CHAR))
			b.add(moved(rbox(-0.18, 0.18, -0.02, 0.02, -0.025, 0.025, 0.0), T(x, s * 0.5, 0.22)), "metal", solid(IRON))
	b.add(tube([(0.9, 0, 0.45), (1.35, 0, 0.95)], [0.03, 0.03], 6), "metal", solid(IRON))
	b.add(tube([(1.35, -0.25, 0.95), (1.35, 0.25, 0.95)], [0.03, 0.03], 6), "wood", solid(WOOD_L))
	for x, y, w, d, h, c in ((-0.42, 0.02, 0.8, 0.6, 0.42, "#8a4a35"), (0.42, -0.05, 0.62, 0.55, 0.52, "#3f6a72"), (-0.35, 0.0, 0.62, 0.44, 0.24, "#d2a45c")):
		z = 0.92 if h == 0.24 else 0.5
		col = lin(c)
		b.add(moved(rbox(-w / 2, w / 2, -d / 2, d / 2, 0, h, 0.05, 2), T(x, y, z)), "plain", ao(col, z, z + h, 0.8))
		for s in (-1, 1):
			b.add(moved(rbox(s * w * 0.28 - 0.03, s * w * 0.28 + 0.03, -d / 2 - 0.012, d / 2 + 0.012, -0.005, h + 0.012, 0.0), T(x, y, z)), "plain", solid(mix(col, lin("#2a1a12"), 0.55)))
		b.add(moved(rbox(-0.04, 0.04, -d / 2 - 0.03, -d / 2, h * 0.55, h * 0.72, 0.0), T(x, y, z)), "metal", solid(BRASS))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	station()
	needle()
	track()
	planks()
	buffer_stop()
	engine()
	engine_roof()
	axle()
	rod()
	wagon()
	wagon_gate()
	small_axle()
	barrier()
	barrier_bits()
	halt()
	sign("rw_name_0", "PORT-MIRABELLE", 0.42, 4.4)
	sign("rw_name_1", "CALISSON", 0.44, 3.2)
	sign("rw_name_2", "LES LAVANDES", 0.42, 3.9)
	viewer()
	rail_fence()
	luggage()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


main()
