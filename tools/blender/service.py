# Véhicules de service de Port-Mirabelle (étape 41), sculptés dans Blender par script : fourgon de pompiers, ambulance,
# dépanneuse, fourgon blindé. Mêmes outils que vehicles.py (carkit.py), fichier à part : ils se refont en une minute.
# Lancer : tools/blender/build.sh  (ou : python service.py <sortie.glb> ; ONLY=ambulance pour un essai)
import json
import multiprocessing as mp
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import vehicles as W  # noqa: E402
from clay import V, both, box, cone, cut, ellipsoid, length, mirror, save, sculpt, tube, union  # noqa: E402
from carkit import PARTS, RIG, Car, export, front, g, lathe, side, slab, slim, top, turned  # noqa: E402
from vehicles import SIDE, aft, fore  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "service.glb"
W.WHEELS.update({"truck": ("bus", 0.45, 0.25), "van2": ("van", 0.35, 0.21), "tow": ("van", 0.41, 0.24)})


def shutter(c, x0, x1, z0, z1, mat="alloy"):
	"""Rideau à lames d'un coffre latéral : cadre et lames, des deux côtés."""
	n = int((z1 - z0) / 0.095)
	for i in range(n):
		z = z0 + (i + 0.5) * (z1 - z0) / n
		y = float(c.at_side((x0 + x1) / 2, z)[1])
		c.pair(mat, slim(((x0 + x1) / 2, y + 0.004, z), ((x0 - x1) / 2, 0.016, 0.04), 0.014, 44, 0.03))
	y = float(c.at_side((x0 + x1) / 2, z0 + 0.1)[1])
	c.pair("trim", slim(((x0 + x1) / 2, y + 0.02, z0 + 0.06), (0.09, 0.012, 0.016), 0.01, 40))
	pts = [(x0 + 0.03, z0 - 0.02), (x0 + 0.03, z1 + 0.02), (x1 - 0.03, z1 + 0.02), (x1 - 0.03, z0 - 0.02)]
	c.seam(pts, 0.016, "trim", closed=True)


def tail_lamp(c, y, z, hy, hz):
	"""Feu arrière en bloc, posé sur l'arrière plat (une pastille s'enroulerait autour du coin)."""
	x = float(c.at_end(y - hy, z, -1)[0])
	c.pair("trim", slim((x, y, z), (0.022, hy + 0.014, hz + 0.014), 0.014, 50))
	c.pair("light_rear", slim((x - 0.012, y, z), (0.022, hy, hz), 0.016, 70))


def ladder(c, x0, x1, y, z, w=0.2, mat="alloy", step=0.32):
	for s in (-1, 1):
		c.add(mat, slim(((x0 + x1) / 2, y + s * w, z), ((x1 - x0) / 2, 0.022, 0.035), 0.012, 50, 0.03))
	for x in np.arange(x0 + 0.15, x1, step):
		c.add(mat, tube([(x, y - w, z), (x, y + w, z)], 0.017, 5))


def pompiers():
	"""Le fourgon des pompiers : cabine avancée, coffres à rideaux, échelle sur le toit, dévidoir à l'arrière."""
	c = Car("car_pompiers", 6.6, 2.24, (2.05, -1.75), 0.45, 0.94, "truck", 0.07, 0.34)
	c.lo[2], c.hi[2] = 0.04, 3.2
	cab = side([(3.2, 0.42, .08), (3.29, 0.8, .1), (3.27, 1.42, .1), (3.05, 2.42, .2), (2.75, 2.56, .16), (0.72, 2.56, .1), (0.66, 0.4, .05)])
	tail = side([(0.75, 0.42, .05), (0.75, 2.7, .1), (-3.16, 2.7, .1), (-3.28, 2.5, .1), (-3.28, 0.6, .08), (-3.1, 0.44, .06)])
	c.body = union(slab(cab, 2.24, [(0.6, .985), (2.4, 1.0), (2.9, .97), (3.29, .86)], [(0.4, .97), (0.8, 1.0), (1.5, 1.0), (2.2, .95), (2.6, .84)], 0.16),
		slab(tail, 2.24, [(-3.28, .985), (-2.0, 1.0), (0.8, 1.0)], [(0.4, .985), (0.8, 1.0), (2.4, 1.0), (2.72, .97)], 0.08), k=0.04)
	c.tones = [("paint3", lambda p: p[..., 2] - 0.62)]
	c.cabin = (0.7, 3.3)
	c.budget = 3400
	c.set_door([(2.98, 0.5, .06), (3.0, 1.3, .06), (2.76, 2.36, .1), (1.98, 2.38, .06), (1.96, 1.05, .1), (2.5, 0.95, .06), (2.56, 0.5, .05)])
	c.window(side([(2.92, 1.36, .05), (2.72, 2.26, .08), (2.06, 2.28, .06), (2.06, 1.36, .05)]), SIDE, "trim", 0.012, door=True)
	c.window(side([(1.76, 1.36, .05), (1.76, 2.3, .07), (1.0, 2.3, .07), (1.0, 1.36, .05)]), SIDE, "trim", 0.012)
	c.groove(side([(1.88, 0.98, .04), (1.88, 2.4, .06), (0.9, 2.4, .06), (0.9, 0.52, .04), (1.42, 0.52, .04)]), SIDE)
	c.window(front([(0.88, 2.34, .1), (0.96, 1.4, .1)]), fore(2.7), "trim", 0.016)
	c.seam([(0, 1.42), (0, 2.32)], 0.01, "trim", view="front")
	# Calandre, phares ronds dans leur entourage crème, pare-chocs massif avec sa plateforme.
	c.patch("gloss", 0.0, 1.12, 0.66, 0.13, 1, 7, 0.003, 0.01, rim="chrome", rim_r=0.014, pair=False, seg=26)
	for z in (1.07, 1.12, 1.17):
		c.seam([(-0.56, z), (0.56, z)], 0.01, "chrome", view="front")
	c.patch("paint3", 0.82, 0.92, 0.17, 0.15, 1, 4, 0.004, 0.016, rim="chrome", rim_r=0.01)
	c.lamp(float(c.at_end(0.82, 0.93)[0]) + 0.02, 0.82, 0.93, 0.095)
	c.patch("light_turn", 1.0, 0.7, 0.04, 0.05, 1, 4, 0.006, 0.014)
	c.patch("light_rear", 1.0, 1.0, 0.055, 0.15, -1, 5, 0.004, 0.016, rim="trim", rim_r=0.01)
	c.patch("light_turn", 1.0, 1.24, 0.055, 0.06, -1, 5, 0.004, 0.014, rim="trim", rim_r=0.01)
	c.bumper(0, 0.56, 0.13, 0.08, 0.02, mat="paint3", wrap=0.97, back=0.34)
	c.bumper(1, 0.5, 0.09, 0.05, 0.0, mat="paint3", wrap=0.97, back=0.2)
	# Bande crème et liseré doré, coffres à rideaux.
	c.band("paint3", -3.2, 3.0, 1.12, 1.27, 0.006)
	c.band("sun", -3.2, 3.0, 1.08, 1.112, 0.007)
	for a, b, z in ((0.42, -0.72, 1.34), (-0.84, -2.3, 1.42), (-2.42, -3.1, 1.34)):
		shutter(c, a, b, z, 2.44)
	shutter(c, 0.42, -0.72, 0.6, 1.02)
	# Arrière : rideau et dévidoir de tuyau rouge.
	for i in range(10):
		c.add("alloy", slim((-3.285, 0, 1.45 + i * 0.1), (0.014, 0.72, 0.043), 0.012, 44, 0.03))
	c.add("livery_b", lathe([(0.12, -0.34), (0.24, -0.32), (0.245, 0.32), (0.12, 0.34)], 18, (-3.36, 0, 1.0), "y"))
	for s in (-1, 1):
		c.add("alloy", lathe([(0.02, 0.33 * s), (0.3, 0.33 * s), (0.3, 0.36 * s), (0.02, 0.37 * s)] if s > 0 else [(0.02, -0.37), (0.3, -0.36), (0.3, -0.33), (0.02, -0.33)], 18, (-3.36, 0, 1.0), "y"))
	# Toit : galerie, échelle à deux plans, malle.
	for s in (-1, 1):
		c.add("alloy", tube([(-3.0, s * 0.98, 2.7), (-3.0, s * 0.98, 2.86), (0.55, s * 0.98, 2.86), (0.55, s * 0.98, 2.7)], 0.022, 6))
		for x in (-2.1, -1.2, -0.3):
			c.add("alloy", tube([(x, s * 0.98, 2.68), (x, s * 0.98, 2.86)], 0.016, 5))
	ladder(c, -3.25, 2.5, 0.36, 2.92)
	ladder(c, -2.9, 2.2, 0.36, 3.02, 0.16)
	for x in (-2.6, 0.3):
		c.add("trim", slim((x, 0.36, 2.8), (0.05, 0.3, 0.09), 0.02, 50))
	c.add("paint", sculpt(box((-1.5, -0.45, 2.82), (0.85, 0.3, 0.14), 0.04), (-2.5, -0.85, 2.6), (-0.5, -0.05, 3.05), 0.04, 160))
	c.handle(2.12, 1.24, "door")
	c.handle(1.08, 1.24)
	c.mirror_(2.92, 1.7, size=(0.04, 0.09, 0.19), mat="trim")
	c.wipers(3.2, 1.42, (0.84, -0.04), 0.66)
	c.dash(2.96, 1.36, 0.55, w=0.92, d=0.14)
	c.seats(2.3, 0.98, 0.55, 1.25, 0.6, w=0.28)
	c.bar_x = 2.3
	return c.build(floor_z=0.66, tris=3000, step=0.036)


def ambulance():
	"""L'ambulance : fourgon court à nez plongeant, bande bleue, hayon à deux vitres qui s'ouvre sur la civière."""
	c = Car("car_ambulance", 5.3, 1.98, (1.62, -1.55), 0.35, 0.84, "van2", 0.055, 0.28)
	c.lo[2], c.hi[2] = 0.04, 2.9
	low = side([(2.4, 0.3, .08), (2.58, 0.44, .1), (2.65, 0.7, .16), (2.52, 1.0, .2), (1.75, 1.24, .3), (0.9, 1.3, .1), (-2.5, 1.3, .1), (-2.65, 0.8, .1), (-2.6, 0.34, .08)])
	cab = side([(1.86, 1.1, .02), (1.2, 1.98, .3), (0.8, 2.2, .3), (0.3, 2.42, .4), (-2.4, 2.45, .16), (-2.62, 2.25, .12), (-2.66, 0.9, .05), (1.5, 0.9, .02)])
	c.body = union(slab(low, 1.98, [(-2.65, .96), (-2.0, 1.0), (1.0, 1.0), (1.9, .97), (2.65, .74)], [(0.3, .96), (0.6, 1.0), (1.0, 1.0), (1.3, .97)], 0.18),
		slab(cab, 1.98, [(-2.65, .95), (-1.9, .99), (0.6, .985), (1.3, .95), (1.9, .86)], [(0.9, 1.0), (1.4, .985), (2.0, .93), (2.46, .82)], 0.16), k=0.06)
	c.cabin = (-2.7, 1.8)
	c.budget = 3000
	c.set_door([(1.44, 0.42, .07), (1.62, 1.18, .08), (1.04, 1.96, .12), (0.46, 2.0, .06), (0.44, 0.42, .06)])
	c.set_hood([(2.55, 0, .01), (2.46, 0.52, .16), (1.86, 0.76, .1), (1.8, 0, .01)], 0.92)
	c.window(side([(1.44, 1.24, .04), (1.0, 1.88, .1), (0.54, 1.92, .05), (0.54, 1.26, .05)]), SIDE, "trim", 0.01, door=True)
	c.window(side([(0.12, 1.5, .05), (0.12, 1.98, .06), (-1.0, 1.98, .06), (-1.0, 1.5, .05)]), SIDE, "trim", 0.01)
	c.window(front([(0.7, 1.95, .14), (0.84, 1.26, .1)]), fore(1.05), "trim", 0.014)
	c.set_boot(front([(0.86, 2.3, .08), (0.92, 1.3, .06), (0.9, 0.5, .05)]), aft(-2.35))
	c.window(front([(0.8, 2.12, .08), (0.82, 1.5, .07)]), aft(-2.35), "trim", 0.012, part="boot")
	c.seam([(0, 0.52), (0, 2.26)], 0.014, "trim", view="rear", part="boot")
	c.groove(side([(0.32, 0.44, .05), (0.32, 2.12, .06), (-1.2, 2.12, .06), (-1.2, 0.44, .05)]), SIDE)
	c.patch("light_front", 0.72, 0.86, 0.17, 0.09, 1, 2.8, 0.005, 0.02, rim="trim", rim_r=0.009, tilt=18)
	c.patch("trim", 0.0, 0.8, 0.36, 0.07, 1, 4, 0.002, 0.008, rim="chrome", rim_r=0.01, pair=False)
	c.patch("trim", 0.0, 0.5, 0.56, 0.06, 1, 5, 0.002, 0.005, pair=False)
	tail_lamp(c, 0.87, 1.06, 0.03, 0.17)
	c.bumper(0, 0.48, 0.05, 0.02, -0.004, mat="trim", wrap=0.86, back=0.3)
	c.bumper(1, 0.42, 0.07, 0.04, 0.0, mat="trim", wrap=0.95, back=0.2)
	# Bandes bleues et jaunes, croix bleue pleine.
	c.band("livery_a", -2.5, 1.9, lambda x: 0.92 + 0 * x, lambda x: 1.1 + 0 * x, 0.006)
	c.band("sun", -2.5, 1.9, lambda x: 0.86 + 0 * x, lambda x: 0.895 + 0 * x, 0.007)
	y = float(c.at_side(-1.72, 1.72)[1])
	for hx, hz in ((0.2, 0.068), (0.068, 0.2)):
		c.pair("livery_a", slim((-1.72, y + 0.004, 1.72), (hx, 0.012, hz), 0.016, 60, 0.02))
	c.add("livery_a", slim((float(c.at_end(0, 1.14, 1)[0]) - 0.02, 0, 1.13), (0.02, 0.17, 0.045), 0.012, 50))
	c.handle(0.56, 1.12, "door", mat="trim")
	c.mirror_(1.42, 1.28, size=(0.05, 0.08, 0.13), mat="trim")
	c.wipers(1.7, 1.28, (0.66, -0.06), 0.6)
	c.dash(1.5, 1.2, 0.45, w=0.8, d=0.16)
	c.seats(0.76, 0.74, 0.45, w=0.26)
	# Dedans : banquette, placards, lampe ; la civière est posée par le jeu.
	c.add("seat", slim((-1.3, -0.68, 0.86), (0.9, 0.2, 0.16), 0.05, 70, 0.03))
	c.add("paint3", slim((-1.3, 0.82, 1.6), (0.95, 0.08, 0.36), 0.03, 70, 0.03))
	c.rig["bed"] = g(-1.45, 0.02, 0.62)
	c.bar_x = 0.35
	return c.build(floor_z=0.54, tris=2600, step=0.028)


def depanneuse():
	"""La dépanneuse : museau court, plateau, potence à treuil et bras de levage, gyrophare orange."""
	c = Car("car_depanneuse", 5.9, 2.08, (1.95, -1.45), 0.41, 0.86, "tow", 0.07, 0.34)
	c.lo[2], c.hi[2] = 0.04, 2.7
	low = side([(2.72, 0.44, .06), (2.9, 0.62, .1), (2.94, 0.96, .12), (2.78, 1.24, .16), (1.7, 1.36, .2), (0.0, 1.36, .05), (-0.1, 1.02, .05), (-2.86, 1.0, .06), (-2.94, 0.62, .06), (0, 0.42, .05)])
	cab = side([(1.78, 1.28, .02), (1.36, 2.0, .16), (0.9, 2.14, .3), (0.14, 2.1, .12), (0.0, 1.2, .02), (0.1, 1.0, .02), (1.7, 1.0, .02)])
	c.body = union(slab(low, 2.08, [(-2.94, .98), (-0.2, 1.0), (1.4, 1.0), (2.2, .95), (2.94, .82)], [(0.42, .95), (0.7, 1.0), (1.0, 1.0), (1.36, .94)], 0.12),
		slab(cab, 2.08, [(0.0, .93), (1.0, .94), (1.8, .88)], [(1.0, .97), (1.35, .94), (1.8, .86), (2.14, .74)], 0.14), k=0.05)
	c.tones = [("paint3", lambda p: np.maximum(p[..., 2] - 0.78, p[..., 0] + 0.1))]
	c.cabin = (0.0, 1.75)
	c.budget = 2800
	c.set_door([(1.5, 0.56, .06), (1.6, 1.28, .06), (1.28, 1.94, .1), (0.3, 1.97, .06), (0.28, 0.56, .06)])
	c.set_hood([(2.86, 0, .01), (2.8, 0.6, .1), (1.86, 0.78, .08), (1.82, 0, .01)], 1.1)
	c.window(side([(1.45, 1.38, .04), (1.23, 1.86, .07), (0.38, 1.89, .06), (0.38, 1.38, .04)]), SIDE, "trim", 0.01, door=True)
	c.window(front([(0.62, 1.92, .09), (0.76, 1.42, .07)]), fore(1.15), "trim", 0.014)
	c.window(front([(0.56, 1.88, .08), (0.62, 1.46, .06)]), lambda p: np.maximum(p[..., 0] - 0.35, -0.3 - p[..., 0]), "", 0.012)
	c.patch("trim", 0.0, 0.98, 0.5, 0.15, 1, 6, 0.002, 0.008, rim="chrome", rim_r=0.014, pair=False, seg=24)
	for z in (0.9, 0.98, 1.06):
		c.seam([(-0.44, z), (0.44, z)], 0.011, "chrome", view="front")
	c.lamp(float(c.at_end(0.74, 1.0)[0]) + 0.01, 0.74, 1.0, 0.105)
	c.patch("light_turn", 0.86, 0.78, 0.05, 0.035, 1, 4, 0.006, 0.014)
	c.patch("light_rear", 0.9, 0.84, 0.06, 0.09, -1, 5, 0.004, 0.016, rim="trim", rim_r=0.008)
	c.bumper(0, 0.64, 0.09, 0.05, 0.02, mat="chrome", wrap=0.97, back=0.3, guards=(0.4,), guard_h=0.14)
	c.bumper(1, 0.6, 0.07, 0.04, 0.0, mat="trim", wrap=0.97)
	c.band("sun", 0.2, 2.5, 1.02, 1.12, 0.006)
	c.band("trim", 0.2, 2.5, 0.985, 1.008, 0.007)
	c.handle(0.42, 1.2, "door")
	c.mirror_(1.5, 1.42, size=(0.035, 0.07, 0.13), mat="trim")
	c.wipers(1.75, 1.42, (0.6, -0.06), 0.5)
	c.dash(1.5, 1.38, 0.45, w=0.8, d=0.14)
	c.seats(0.86, 0.92, 0.45, w=0.27)
	# Plateau en tôle striée, coffres latéraux, garde-boue.
	c.add("alloy", slim((-1.5, 0, 1.035), (1.36, 0.94, 0.03), 0.015, 90, 0.05))
	for s in (-1, 1):
		c.add("paint", sculpt(box((-1.5, s * 0.92, 1.16), (1.3, 0.1, 0.13), 0.035), (-2.9, s * 0.92 - 0.2, 0.98), (-0.1, s * 0.92 + 0.2, 1.36), 0.034, 130))
	# Potence : deux montants, treuil, bras incliné vers l'arrière ; le câble et le crochet sont dessinés par le jeu.
	for s in (-1, 1):
		c.add("sun", tube([(-0.42, s * 0.5, 1.05), (-0.62, s * 0.42, 1.9), (-1.5, s * 0.16, 2.2)], 0.055, 7))
		c.add("sun", tube([(-1.6, s * 0.62, 1.05), (-0.75, s * 0.44, 1.75)], 0.04, 6))
	c.add("sun", tube([(-0.6, 0.42, 1.9), (-0.6, -0.42, 1.9)], 0.045, 6))
	boom = [(-0.72, 0, 1.5), (-1.5, 0, 2.2), (-2.72, 0, 2.42)]
	c.add("sun", tube(boom, 0.085, 8))
	c.add("trim", lathe([(0.02, -0.06), (0.13, -0.06), (0.09, 0), (0.13, 0.06), (0.02, 0.06)], 14, (-2.74, 0, 2.42), "y"))
	c.add("alloy", lathe([(0.04, -0.2), (0.17, -0.2), (0.17, -0.17), (0.11, -0.16), (0.11, 0.16), (0.17, 0.17), (0.17, 0.2), (0.04, 0.2)], 14, (-0.72, 0, 1.28), "y"))
	# Bras de levage bas, avec sa traverse à pneus.
	c.add("trim", tube([(-2.6, 0, 0.62), (-3.0, 0, 0.5)], 0.06, 6))
	c.rig["boom"] = g(-2.74, 0, 2.36)
	c.rig["fork"] = g(-3.0, 0, 0.5)
	c.bar_x = 0.75
	return c.build(floor_z=0.62, tris=2600, step=0.03)


def blinde():
	"""Le fourgon blindé : caisse épaisse à boulons, meurtrières, portes arrière lourdes, pare-chocs bélier."""
	c = Car("car_blinde", 5.6, 2.14, (1.75, -1.6), 0.43, 0.88, "tow", 0.065, 0.36)
	c.lo[2], c.hi[2] = 0.04, 2.9
	cab = side([(2.62, 0.46, .06), (2.74, 0.7, .08), (2.76, 1.16, .1), (2.4, 1.36, .1), (1.86, 2.16, .1), (1.6, 2.3, .1), (0.7, 2.3, .06), (0.6, 0.46, .05)])
	vault = side([(0.8, 0.46, .04), (0.8, 2.5, .08), (-2.66, 2.5, .08), (-2.78, 2.38, .06), (-2.78, 0.5, .05)])
	c.body = union(slab(cab, 2.14, [(0.6, .96), (1.8, .97), (2.76, .86)], [(0.46, .97), (0.9, 1.0), (1.4, .98), (2.3, .82)], 0.1),
		slab(vault, 2.14, [(-2.78, .99), (0.8, 1.0)], [(0.46, .98), (0.7, 1.0), (2.3, .985), (2.52, .94)], 0.06), k=0.03)
	c.cabin = (0.6, 2.4)
	c.budget = 3000
	c.set_door([(1.94, 0.6, .05), (2.0, 1.3, .05), (1.62, 2.06, .08), (0.92, 2.1, .05), (0.9, 0.6, .05)])
	c.window(side([(1.8, 1.4, .04), (1.5, 1.96, .06), (1.02, 1.98, .05), (1.02, 1.4, .04)]), SIDE, "alloy", 0.018, door=True)
	c.window(front([(0.74, 2.06, .07), (0.82, 1.5, .06)]), fore(1.55), "alloy", 0.02)
	c.seam([(0, 1.5), (0, 2.06)], 0.022, "alloy", view="front")
	# Meurtrières et rangées de boulons.
	for x in (0.1, -1.2, -2.2):
		y = float(c.at_side(x, 1.86)[1])
		c.pair("alloy", slim((x, y + 0.004, 1.86), (0.2, 0.02, 0.075), 0.02, 60, 0.02))
		c.pair("gloss", slim((x, y + 0.02, 1.86), (0.14, 0.012, 0.032), 0.012, 40, 0.02))
	for z in (0.62, 2.28):
		for x in np.arange(-2.6, 0.7, 0.33):
			y = float(c.at_side(x, z)[1])
			c.pair("alloy", sculpt(ellipsoid((x, y, z), (0.026, 0.014, 0.026)), (x - 0.05, y - 0.03, z - 0.05), (x + 0.05, y + 0.03, z + 0.05), 0.012, 24))
	c.band("livery_a", -2.7, 1.9, 1.02, 1.3, 0.006)
	c.band("sun", -2.7, 1.9, 0.965, 1.0, 0.007)
	c.set_boot(front([(0.84, 2.28, .05), (0.84, 0.72, .05)]), aft(-2.55))
	c.seam([(0, 0.74), (0, 2.26)], 0.02, "trim", view="rear", part="boot")
	for z in (1.0, 1.96):
		c.pair("alloy", slim((-2.8, 0.7, z), (0.03, 0.13, 0.04), 0.014, 50), part="boot")
	c.add("alloy", lathe([(0.004, 0.0), (0.09, 0.0), (0.1, 0.03), (0.02, 0.045), (0.004, 0.05)], 14, (-2.79, 0.16, 1.44), "x", -1), part="boot")
	c.add("trim", slim((-2.81, -0.16, 1.44), (0.03, 0.03, 0.12), 0.014, 40), part="boot")
	c.patch("trim", 0.0, 0.98, 0.46, 0.13, 1, 6, 0.002, 0.008, rim="alloy", rim_r=0.016, pair=False, seg=24)
	for z in (0.92, 0.98, 1.04):
		c.seam([(-0.4, z), (0.4, z)], 0.012, "alloy", view="front")
	c.patch("light_front", 0.74, 0.98, 0.12, 0.1, 1, 4, 0.006, 0.018, rim="alloy", rim_r=0.012)
	c.patch("light_turn", 0.92, 0.98, 0.03, 0.09, 1, 4, 0.006, 0.012)
	tail_lamp(c, 0.95, 0.9, 0.05, 0.13)
	c.bumper(0, 0.62, 0.13, 0.08, 0.02, mat="trim", wrap=0.97, back=0.3, guards=(0.42,), guard_h=0.22)
	c.bumper(1, 0.56, 0.08, 0.05, 0.0, mat="trim", wrap=0.97)
	c.handle(1.04, 1.2, "door", mat="alloy")
	c.mirror_(1.86, 1.44, size=(0.035, 0.07, 0.13), mat="trim")
	c.wipers(2.2, 1.42, (0.66, -0.06), 0.5)
	c.dash(2.0, 1.44, 0.45, w=0.8, d=0.14)
	c.seats(1.34, 0.96, 0.45, w=0.27)
	c.rig["hold"] = g(-1.6, 0, 0.72)
	c.bar_x = 1.2
	return c.build(floor_z=0.64, tris=2600, step=0.03)


CARS = {"pompiers": pompiers, "ambulance": ambulance, "depanneuse": depanneuse, "blinde": blinde}


def bars():
	"""Rampes lumineuses, crochet de la dépanneuse, civière, lance et tuyau des pompiers."""
	base = lambda w: [("trim", slim((0, 0, 0.022), (0.1, w, 0.02), 0.015, 90)), ("chrome", slim((0, 0, 0.075), (0.09, 0.1, 0.042), 0.02, 90))]
	b = base(0.6)
	for s in (-1, 1):
		b.append(("siren_left" if s > 0 else "siren_blue", slim((0, s * 0.36, 0.085), (0.105, 0.24, 0.052), 0.034, 120, p=4)))
	export("rescue_bar", b)
	b = base(0.42)
	for s in (-1, 1):
		b.append(("siren_amber", slim((0, s * 0.25, 0.082), (0.1, 0.15, 0.05), 0.034, 110, p=4)))
	export("amber_bar", b)
	hook = [("chrome", tube([(0, 0, 0.0), (0, 0, -0.1), (0.05, 0, -0.17), (0.0, 0, -0.235), (-0.06, 0, -0.2), (-0.065, 0, -0.15)], 0.018, 7)), ("sun", lathe([(0.004, 0.06), (0.045, 0.05), (0.05, 0.0), (0.03, -0.05), (0.004, -0.055)], 12, (0, 0, 0.03), "z"))]
	export("tow_hook_0", hook)
	# Civière : cadre, matelas orange, sangles ; pieds pliants à roulettes.
	st = [("seat", slim((0, 0, 0.6), (0.92, 0.27, 0.055), 0.045, 150, 0.03)), ("livery_b", slim((0.72, 0, 0.68), (0.17, 0.2, 0.04), 0.035, 70, 0.03))]
	for s in (-1, 1):
		st.append(("alloy", tube([(-1.12, s * 0.27, 0.62), (-0.95, s * 0.3, 0.54), (0.95, s * 0.3, 0.54), (1.12, s * 0.27, 0.62)], 0.02, 6)))
		for x in (-0.6, 0.6):
			st.append(("alloy", tube([(x - 0.12, s * 0.28, 0.54), (x + 0.12, s * 0.26, 0.1)], 0.016, 5)))
			st.append(("rubber", lathe([(0.01, -0.02), (0.06, -0.02), (0.06, 0.02), (0.01, 0.02)], 12, (x + 0.12, s * 0.26, 0.06), "y")))
	for x in (-0.35, 0.25):
		st.append(("trim", slim((x, 0, 0.662), (0.035, 0.275, 0.006), 0.004, 40)))
	export("stretcher_0", st)
	export("stretcher_blanket_0", [("paint3", sculpt(union(box((-0.2, 0, 0.74), (0.66, 0.29, 0.06), 0.05), ellipsoid((-0.1, 0, 0.78), (0.5, 0.2, 0.12)), k=0.08), (-1.0, -0.4, 0.62), (0.6, 0.4, 0.95), 0.025, 260))])
	export("fire_nozzle_0", [("chrome", lathe([(0.012, 0.0), (0.03, 0.02), (0.026, 0.12), (0.036, 0.2), (0.03, 0.34), (0.045, 0.4), (0.04, 0.42), (0.012, 0.41)], 12, (0, 0, 0), "x")), ("trim", slim((0.12, 0, -0.07), (0.02, 0.018, 0.06), 0.014, 40))])


JOBS = {**{"car_" + k: f for k, f in CARS.items()}, "bars": bars}


def wheels():
	for k in ("truck", "van2", "tow"):
		kind, r, w = W.WHEELS[k]
		export("wheel_" + k, W.wheel(kind, r, w))


JOBS["wheels"] = wheels


def job(name):
	PARTS.clear()
	RIG.clear()
	JOBS[name]()
	return name, dict(PARTS), dict(RIG)


def main():
	import clay
	only = [n for n in os.environ.get("ONLY", "").split(",") if n]
	names = [n for n in JOBS if not only or any(n.endswith(o) for o in only)]
	parts, rig = {}, {}
	with mp.get_context("fork").Pool(min(4, os.cpu_count() or 1), maxtasksperchild=1) as pool:
		for n, p, r in pool.imap_unordered(job, names, chunksize=1):
			parts.update(p)
			rig.update(r)
			print("  ", n, sum(len(m.f) for q in p.values() for _, m in q), "triangles", flush=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in sorted(parts):
		clay.export(name, parts[name])
	save(OUT)
	with open(OUT[:-4] + "_rig.gd", "w") as f:
		f.write("## Mesures et pièces mobiles des véhicules de service : écrit par tools/blender/service.py.\n")
		f.write("const RIG := " + json.dumps(rig, indent="\t", sort_keys=True) + "\n")


if __name__ == "__main__":
	main()
