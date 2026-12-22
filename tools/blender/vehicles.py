# Véhicules de Port-Mirabelle, sculptés dans Blender par script (aucun modèle importé).
# Lancer : tools/blender/build.sh  (ou : python vehicles.py <sortie.glb> ; ONLY=citadine,taxi pour essayer)
#
# Chaque voiture reprend les proportions d'une vraie voiture qu'on croise dans le sud de la France
# (longueur, largeur, hauteur, empattement, silhouette), en jouet moulé : arêtes fondues, tôle
# épaisse, détails francs. Ni marque, ni logo, ni nom réel. Outils : carkit.py.
import json
import multiprocessing as mp
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from clay import (V, both, box, cone, cut, ellipsoid, grow, length, mirror, save, sculpt, shell, sphere, torus, tube, union, bezier)  # noqa: E402
from carkit import (PARTS, RIG, Car, export, front, lathe, march, outline, side, slab, slim, top, turned)  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "vehicles.glb"
SIDE = lambda p: 0.2 - np.abs(p[..., 1])


def fore(x):
	return lambda p: x - p[..., 0]


def aft(x):
	return lambda p: p[..., 0] - x


def citadine():
	"""Petite puce ronde des années 60 : toit en bulle, moteur à l'arrière, yeux ronds."""
	c = Car("car_citadine", 2.97, 1.32, (0.98, -0.86), 0.26, 0.57, "steel", 0.035, 0.17)
	low = side([(1.34, 0.17, .06), (1.44, 0.3, .1), (1.485, 0.47, .15), (1.4, 0.74, .16), (0.95, 0.83, .3), (0.5, 0.9, .2), (-0.95, 0.9, .3), (-1.36, 0.72, .2),
		(-1.485, 0.42, .15), (-1.42, 0.2, .06), (-0.7, 0.16, .05), (0.7, 0.16, .05)])
	cab = side([(0.72, 0.8, .02), (0.36, 1.27, .2), (-0.05, 1.335, .5), (-0.62, 1.29, .3), (-1.13, 0.8, .02), (-0.9, 0.6, .02), (0.5, 0.6, .02)])
	c.body = union(slab(low, 1.32, [(-1.48, .78), (-1.1, .93), (-0.4, 1.0), (0.4, 1.0), (1.05, .93), (1.48, .74)], [(0.15, .93), (0.35, .985), (0.55, 1.0), (0.75, .97), (0.92, .88)], 0.26),
		slab(cab, 1.32, [(-1.1, .84), (-0.4, .95), (0.3, .95), (0.75, .88)], [(0.6, .97), (0.85, .93), (1.1, .84), (1.36, .7)], 0.2),
		*[mirror(ellipsoid((ax, 0.55, 0.36), (0.42, 0.115, 0.25))) for ax in c.axles], k=0.05)
	c.set_door([(0.62, 0.25, .06), (0.66, 0.6, .1), (0.63, 0.86, .04), (0.32, 1.22, .08), (-0.22, 1.255, .05), (-0.27, 0.3, .08)])
	c.set_hood([(1.33, 0, .01), (1.31, 0.27, .16), (0.8, 0.36, .1), (0.77, 0, .01)], 0.6)
	c.window(side([(0.53, 0.89, .03), (0.3, 1.17, .06), (-0.17, 1.205, .04), (-0.18, 0.89, .03)]), SIDE, "chrome", 0.007, door=True)
	c.window(side([(-0.33, 0.89, .03), (-0.33, 1.205, .05), (-0.6, 1.17, .09), (-0.82, 0.89, .05)]), SIDE, "trim", 0.008)
	c.window(front([(0.41, 1.2, .08), (0.53, 0.92, .07)]), fore(0.25), "trim", 0.011)
	c.window(front([(0.33, 1.19, .08), (0.42, 0.96, .07)]), aft(-0.6), "trim", 0.01)
	# Face : phares ronds, clignotants dessous, moustache chromée.
	for z, m, r in ((0.6, "light_front", 0.082),):
		x = float(c.at_end(0.42, z)[0])
		c.lamp(x + 0.005, 0.42, z, r, tilt=6)
	c.patch("light_turn", 0.42, 0.455, 0.04, 0.026, rim="chrome", rim_r=0.006)
	c.seam([(0.0, 0.55), (0.14, 0.555), (0.25, 0.575)], 0.011, "chrome", view="front", both_sides="mirror")
	c.patch("chrome", 0.0, 0.552, 0.05, 0.026, pair=False, thick=0.014)
	c.patch("light_rear", 0.46, 0.52, 0.036, 0.07, -1, 3, rim="chrome", rim_r=0.006)
	# Capot moteur à l'arrière : joint, ouïes, éclairage de plaque.
	c.groove(front([(0.3, 0.84), (0.37, 0.76), (0.34, 0.4)]), aft(-0.9))
	for z in (0.74, 0.705, 0.67):
		c.seam([(0.07, z), (0.25, z)], 0.009, "trim", view="rear", both_sides="mirror")
	c.patch("chrome", 0.0, 0.62, 0.05, 0.022, -1, 3, pair=False)
	# Toit ouvrant en toile.
	c.seam([(0.17, 0.0), (0.16, 0.36), (-0.52, 0.36), (-0.54, 0.0), (-0.52, -0.36), (0.16, -0.36)], 0.012, "trim", view="top", closed=True)
	c.bumper(0, 0.33, 0.032, 0.022, 0.025, guards=(0.3,), guard_h=0.055, plate_z=None)
	c.bumper(1, 0.35, 0.032, 0.022, 0.025, guards=(0.3,), guard_h=0.055)
	c.band("chrome", -0.5, 0.63, 0.225, 0.24, 0.006)
	c.handle(-0.16, 0.8, "door")
	c.mirror_(0.52, 0.84, size=(0.022, 0.045, 0.035), mat="chrome")
	c.wipers(0.5, 0.92, (0.4, 0.02), 0.34)
	c.dash(0.5, 0.86, 0.29)
	c.seats(-0.05, 0.42, 0.29, -0.66, 0.42, w=0.2, head=False)
	return c.build()


def cigale():
	"""Escargot de campagne : capot à nervures, ailes détachées, phares sur leur barre, toit en toile."""
	c = Car("car_cigale", 3.83, 1.48, (1.28, -1.12), 0.3, (0.63, 0.6), "cigale", 0.05, 0.3)
	low = side([(1.5, 0.34, .05), (1.68, 0.46, .1), (1.64, 0.86, .12), (1.45, 0.955, .12), (0.72, 1.06, .2), (-1.0, 1.06, .3), (-1.62, 0.92, .3), (-1.84, 0.62, .2), (-1.8, 0.36, .08), (-1.0, 0.3, .05)])
	cab = side([(0.8, 0.9, .02), (0.7, 1.08, .05), (0.5, 1.46, .14), (-0.1, 1.605, .5), (-0.8, 1.55, .4), (-1.4, 1.2, .3), (-1.78, 0.7, .1), (0.7, 0.7, .02)])
	c.body = union(slab(low, 1.3, [(-1.84, .72), (-1.3, .9), (-0.6, 1.0), (0.6, 1.0), (0.85, .86), (1.45, .5), (1.7, .42)], [(0.3, .95), (0.5, 1.0), (0.85, 1.0), (1.06, .95)], 0.12),
		slab(cab, 1.3, [(-1.8, .72), (-1.0, .93), (0.0, 1.0), (0.7, .98)], [(0.7, .97), (1.05, .95), (1.3, .87), (1.6, .74)], 0.16),
		mirror(ellipsoid((1.3, 0.57, 0.5), (0.56, 0.17, 0.27))), mirror(cone((1.0, 0.58, 0.46), (0.6, 0.6, 0.36), 0.12, 0.05)),
		mirror(ellipsoid((-1.14, 0.56, 0.52), (0.52, 0.18, 0.3))), k=0.035)
	c.skirts = [None, 0.47]
	c.hood_mat = "ribbed"
	c.tones = [("canvas", both(top([(0.38, 0.45, .1), (-1.12, 0.44, .12)]), lambda p: 1.2 - p[..., 2]))]
	c.cabin = (-1.6, 0.8)
	c.seam([(0.38, 0), (0.38, 0.42), (0.32, 0.46), (-1.06, 0.45), (-1.13, 0.4), (-1.13, 0), (-1.13, -0.4), (-1.06, -0.45), (0.32, -0.46), (0.38, -0.42)], 0.012, "trim", view="top", closed=True)
	c.set_door([(0.62, 0.42, .06), (0.66, 1.0, .06), (0.45, 1.44, .08), (-0.24, 1.49, .05), (-0.25, 0.4, .06)])
	c.set_hood([(1.62, 0, .01), (1.6, 0.21, .06), (0.76, 0.5, .05), (0.72, 0, .01)], 0.72)
	c.window(side([(0.55, 1.07, .03), (0.41, 1.39, .05), (-0.19, 1.43, .04), (-0.19, 1.07, .03)]), SIDE, "trim", 0.008, door=True)
	c.window(side([(-0.33, 1.07, .03), (-0.33, 1.435, .04), (-0.84, 1.37, .1), (-0.98, 1.07, .06)]), SIDE, "trim", 0.008)
	c.window(front([(0.47, 1.4, .07), (0.54, 1.13, .05)]), fore(0.4), "trim", 0.012)
	c.window(front([(0.36, 1.37, .08), (0.42, 1.13, .07)]), aft(-0.9), "trim", 0.01)
	c.groove(side([(-0.27, 0.44, .05), (-0.27, 1.48, .05), (-0.9, 1.42, .12), (-1.06, 1.05, .1), (-0.86, 0.72, .15), (-0.7, 0.44, .05)]), SIDE)
	c.groove(front([(0.46, 1.03, .06), (0.4, 0.56, .08)]), aft(-1.2))
	# Calandre à barrettes, phares sur leur barre, clignotants ronds.
	c.patch("trim", 0.0, 0.72, 0.2, 0.17, 1, 3.4, 0.002, 0.008, rim="chrome", rim_r=0.012, pair=False, seg=20)
	for z in np.linspace(0.6, 0.84, 6):
		c.seam([(-0.18, z), (0.18, z)], 0.008, "chrome", view="front")
	c.add("trim", tube([(1.42, -0.46, 0.83), (1.46, 0, 0.83), (1.42, 0.46, 0.83)], 0.017, 6))
	c.pair("paint", sculpt(ellipsoid((1.4, 0.46, 0.92), (0.12, 0.092, 0.092)), (1.24, 0.34, 0.8), (1.56, 0.58, 1.04), 0.02, 160))
	c.lamp(1.52, 0.46, 0.92, 0.084)
	c.patch("light_turn", 0.6, 0.66, 0.035, 0.035, rim="chrome", rim_r=0.006)
	c.patch("light_rear", 0.5, 0.7, 0.035, 0.06, -1, 3, rim="chrome", rim_r=0.006)
	c.bumper(0, 0.4, 0.045, 0.018, 0.0, wrap=0.82, guards=(0.22,), guard_h=0.12, x=1.86)
	c.bumper(1, 0.42, 0.04, 0.018, 0.02, wrap=0.8, guards=(0.24,), guard_h=0.1)
	c.handle(-0.16, 0.93, "door")
	c.handle(-0.86, 0.93)
	c.mirror_(0.56, 1.06, size=(0.02, 0.045, 0.045), mat="chrome")
	c.wipers(0.62, 1.12, (0.4, -0.02), 0.32)
	c.dash(0.62, 1.02, 0.29)
	c.seats(-0.02, 0.56, 0.29, -0.72, 0.42, w=0.24, head=False)
	c.bar_x = -0.1
	return c.build()


def garrigue():
	"""La bonne à tout faire à hayon : capot plat, calandre large avec les phares dedans, six vitres."""
	c = Car("car_garrigue", 3.66, 1.485, (1.2, -1.2), 0.29, 0.635, "garrigue", 0.045, 0.24)
	low = side([(1.6, 0.26, .06), (1.76, 0.4, .1), (1.81, 0.62, .3), (1.74, 0.88, .1), (0.9, 1.0, .2), (-1.7, 1.0, .1), (-1.82, 0.72, .3), (-1.78, 0.3, .08), (0, 0.24, .05)])
	cab = side([(1.0, 0.95, .02), (0.52, 1.47, .12), (-0.2, 1.555, .5), (-1.32, 1.5, .24), (-1.76, 0.96, .1), (-1.6, 0.7, .02), (0.9, 0.7, .02)])
	c.body = union(slab(low, 1.485, [(-1.82, .92), (-1.2, .985), (0, 1.0), (1.2, .99), (1.82, .93)], [(0.24, .93), (0.45, .985), (0.68, 1.0), (0.9, .975), (1.0, .93)], 0.1),
		slab(cab, 1.485, [(-1.76, .9), (-0.8, .95), (0.6, .95), (1.0, .93)], [(0.7, .97), (1.0, .955), (1.25, .89), (1.56, .78)], 0.14), k=0.035)
	c.cabin = (-1.7, 1.0)
	c.set_door([(0.74, 0.34, .06), (0.78, 0.95, .06), (0.44, 1.45, .08), (-0.18, 1.47, .05), (-0.19, 0.34, .06)])
	c.set_hood([(1.85, 0, .01), (1.84, 0.6, .06), (0.98, 0.64, .06), (0.96, 0, .01)], 0.78)
	c.window(side([(0.66, 1.02, .03), (0.4, 1.4, .05), (-0.13, 1.42, .04), (-0.13, 1.02, .03)]), SIDE, "trim", 0.008, door=True)
	c.window(side([(-0.27, 1.02, .03), (-0.27, 1.42, .04), (-0.82, 1.41, .04), (-0.82, 1.02, .04)]), SIDE, "trim", 0.008)
	c.window(side([(-0.94, 1.02, .04), (-0.94, 1.4, .04), (-1.3, 1.37, .09), (-1.52, 1.02, .06)]), SIDE, "trim", 0.008)
	c.window(front([(0.51, 1.41, .07), (0.6, 1.05, .06)]), fore(0.5), "trim", 0.012)
	c.window(front([(0.5, 1.39, .08), (0.57, 1.06, .06)]), aft(-1.3), "trim", 0.012)
	c.groove(side([(-0.21, 0.36, .05), (-0.21, 1.47, .05), (-0.87, 1.46, .05), (-0.88, 0.8, .2), (-0.78, 0.36, .06)]), SIDE)
	c.groove(front([(0.54, 1.45, .08), (0.55, 0.98, .06), (0.55, 0.52, .06)]), aft(-1.2))
	# Calandre alu sur toute la largeur, phares ronds dedans.
	c.patch("trim", 0.0, 0.68, 0.585, 0.1, 1, 6, 0.003, 0.008, rim="chrome", rim_r=0.013, pair=False, seg=24)
	for z in np.linspace(0.62, 0.74, 4):
		c.seam([(-0.38, z), (0.38, z)], 0.007, "chrome", view="front")
	c.lamp(float(c.at_end(0.46, 0.68)[0]) + 0.012, 0.46, 0.68, 0.083, tilt=0)
	c.patch("light_turn", 0.5, 0.5, 0.06, 0.028, 1, 4, rim="chrome", rim_r=0.006)
	c.patch("light_rear", 0.62, 0.72, 0.045, 0.1, -1, 4, rim="chrome", rim_r=0.007)
	c.bumper(0, 0.4, 0.042, 0.022, 0.02, guards=(0.32,), guard_h=0.07)
	c.bumper(1, 0.42, 0.042, 0.022, 0.02, guards=(0.4,), guard_h=0.07)
	c.band("trim", -0.85, 0.72, 0.6, 0.64, 0.008)
	c.handle(-0.08, 0.9, "door")
	c.handle(-0.74, 0.9)
	c.mirror_(0.62, 1.0, size=(0.024, 0.06, 0.045), mat="trim")
	c.wipers(0.8, 1.06, (0.42, -0.04), 0.4)
	c.dash(0.78, 1.0, 0.32)
	c.seats(0.1, 0.52, 0.32, -0.68, 0.5, w=0.23, head=False)
	c.bar_x = -0.3
	return c.build()


def puce():
	"""La monovolume rigolote des années 90 : un seul trait du nez au toit, phares en demi-lune."""
	c = Car("car_puce", 3.43, 1.63, (1.14, -1.2), 0.275, 0.7, "puce", 0.035, 0.2)
	low = side([(1.56, 0.2, .06), (1.7, 0.36, .1), (1.7, 0.56, .12), (1.56, 0.76, .16), (1.0, 0.96, .2), (-1.5, 1.0, .1), (-1.7, 0.7, .2), (-1.66, 0.24, .1), (0, 0.19, .05)])
	cab = side([(1.14, 0.88, .02), (0.42, 1.31, .3), (-0.2, 1.42, .5), (-0.9, 1.4, .3), (-1.42, 1.28, .16), (-1.68, 0.8, .1), (1.0, 0.7, .02)])
	c.body = union(slab(low, 1.63, [(-1.7, .84), (-1.2, .97), (0, 1.0), (0.9, .99), (1.4, .9), (1.72, .72)], [(0.19, .94), (0.4, .99), (0.6, 1.0), (0.85, .97), (1.0, .92)], 0.2),
		slab(cab, 1.63, [(-1.68, .86), (-1.0, .94), (0.4, .95), (1.14, .9)], [(0.7, .97), (0.98, .94), (1.2, .86), (1.42, .74)], 0.2), k=0.05)
	c.cabin = (-1.6, 1.0)
	c.set_door([(0.72, 0.3, .08), (0.76, 0.86, .1), (0.36, 1.28, .1), (-0.42, 1.345, .06), (-0.46, 0.34, .1)])
	c.set_hood([(1.7, 0, .01), (1.62, 0.36, .2), (1.1, 0.6, .12), (1.04, 0, .01)], 0.68)
	c.window(side([(0.66, 0.96, .03), (0.33, 1.23, .07), (-0.37, 1.29, .05), (-0.38, 0.97, .03)]), SIDE, "trim", 0.008, door=True)
	c.window(side([(-0.52, 0.97, .04), (-0.51, 1.29, .05), (-1.18, 1.26, .1), (-1.32, 0.99, .09)]), SIDE, "trim", 0.008)
	c.window(front([(0.5, 1.29, .1), (0.62, 0.99, .1)]), fore(0.4), "trim", 0.012)
	c.window(front([(0.48, 1.27, .1), (0.58, 0.98, .1)]), aft(-1.2), "trim", 0.012)
	c.groove(front([(0.58, 1.33, .1), (0.68, 0.9, .1), (0.6, 0.52, .1)]), aft(-1.2))
	# Phares en demi-lune, sourire, trois ouïes sur le capot.
	for mat, z, ry, rz, li, th in (("light_front", 0.615, 0.105, 0.075, 0.004, 0.02),):
		c.patch(mat, 0.46, z, ry, rz, 1, 2.3, li, th, rim="trim", rim_r=0.009, tilt=-14)
	c.patch("light_turn", 0.565, 0.555, 0.035, 0.03, 1, 2.4, 0.012, 0.014)
	c.seam([(-0.3, 0.6), (-0.16, 0.565), (0, 0.555), (0.16, 0.565), (0.3, 0.6)], 0.011, "trim", view="front")
	c.patch("trim", 0.0, 0.36, 0.38, 0.05, 1, 4, 0.002, 0.004, pair=False)
	for x in (1.3, 1.26, 1.22):
		c.seam([(x, -0.07), (x, 0.07)], 0.008, "trim", view="top")
	c.patch("light_rear", 0.6, 0.68, 0.05, 0.11, -1, 3, rim="trim", rim_r=0.007)
	c.bumper(0, 0.33, 0.075, 0.03, -0.012, mat="trim", wrap=0.9, back=0.24)
	c.bumper(1, 0.36, 0.085, 0.03, -0.012, mat="trim", wrap=0.92, back=0.24)
	c.band("trim", -0.8, 0.8, 0.5, 0.56, 0.007)
	c.handle(-0.32, 0.86, "door", mat="trim")
	c.mirror_(0.62, 0.95, size=(0.045, 0.07, 0.05), mat="trim")
	c.wipers(0.95, 1.0, (0.36,), 0.62)
	c.dash(0.86, 0.94, 0.36, d=0.2)
	c.seats(0.02, 0.42, 0.36, -0.8, 0.5, w=0.24)
	c.bar_x = -0.3
	return c.build()


def berline():
	"""La grande familiale des années 70 : long capot, regard en amande, coffre plongeant."""
	c = Car("car_berline", 4.49, 1.69, (1.44, -1.3), 0.31, 0.71, "berline", 0.045, 0.24)
	low = side([(2.02, 0.26, .06), (2.2, 0.42, .1), (2.245, 0.6, .2), (2.17, 0.79, .08), (0.95, 0.95, .3), (-1.3, 0.96, .2), (-1.8, 0.9, .1), (-2.2, 0.76, .08), (-2.245, 0.5, .2), (-2.1, 0.28, .08), (0, 0.23, .05)])
	cab = side([(1.02, 0.9, .02), (0.42, 1.37, .12), (-0.2, 1.46, .5), (-0.85, 1.41, .2), (-1.5, 0.9, .02), (-1.3, 0.7, .02), (0.9, 0.7, .02)])
	c.body = union(slab(low, 1.69, [(-2.245, .88), (-1.6, .97), (0, 1.0), (1.4, .98), (2.0, .93), (2.245, .87)], [(0.23, .93), (0.42, .985), (0.62, 1.0), (0.84, .97), (0.96, .9)], 0.11),
		slab(cab, 1.69, [(-1.5, .86), (-0.6, .93), (0.4, .93), (1.0, .88)], [(0.7, .97), (0.95, .93), (1.2, .84), (1.46, .71)], 0.14), k=0.035)
	c.cabin = (-1.35, 1.05)
	c.set_door([(0.86, 0.32, .06), (0.9, 0.86, .06), (0.42, 1.36, .08), (-0.18, 1.395, .05), (-0.2, 0.32, .06)])
	c.set_hood([(2.24, 0, .01), (2.2, 0.62, .06), (1.04, 0.68, .06), (1.0, 0, .01)], 0.7)
	c.window(side([(0.78, 0.96, .03), (0.41, 1.305, .05), (-0.13, 1.335, .04), (-0.13, 0.96, .03)]), SIDE, "chrome", 0.007, door=True)
	c.window(side([(-0.27, 0.96, .03), (-0.27, 1.335, .04), (-0.76, 1.31, .08), (-1.02, 0.97, .05)]), SIDE, "chrome", 0.007)
	c.window(front([(0.48, 1.34, .08), (0.62, 1.0, .06)]), fore(0.4), "chrome", 0.01)
	c.window(front([(0.46, 1.33, .08), (0.58, 1.01, .06)]), aft(-0.8), "chrome", 0.01)
	c.groove(side([(-0.22, 0.34, .05), (-0.22, 1.395, .05), (-0.84, 1.36, .1), (-1.12, 0.94, .08), (-0.98, 0.66, .2), (-0.86, 0.34, .06)]), SIDE)
	c.groove(top([(-1.45, 0.62, .08), (-2.22, 0.6, .06)]), lambda p: 0.7 - p[..., 2])
	# Phares en trapèze qui remontent vers l'extérieur, calandre fine.
	c.patch("trim", 0.0, 0.62, 0.42, 0.085, 1, 6, 0.002, 0.006, rim="chrome", rim_r=0.01, pair=False, seg=24)
	for z in np.linspace(0.565, 0.675, 4):
		c.seam([(-0.41, z), (0.41, z)], 0.006, "chrome", view="front")
	c.patch("light_front", 0.585, 0.63, 0.14, 0.092, 1, 3.6, 0.006, 0.02, rim="chrome", rim_r=0.012, tilt=9)
	c.patch("light_turn", 0.6, 0.485, 0.075, 0.022, 1, 5, 0.004, 0.01)
	c.patch("light_rear", 0.6, 0.645, 0.13, 0.055, -1, 5, 0.004, 0.012, rim="chrome", rim_r=0.008)
	c.patch("light_turn", 0.7, 0.645, 0.028, 0.05, -1, 5, 0.012, 0.012)
	c.bumper(0, 0.4, 0.05, 0.026, 0.02, guards=(0.36,), guard_h=0.075)
	c.bumper(1, 0.42, 0.05, 0.026, 0.02, guards=(0.4,), guard_h=0.075)
	c.band("chrome", -2.0, 2.05, 0.665, 0.682, 0.006)
	c.handle(-0.08, 0.85, "door")
	c.handle(-0.84, 0.85)
	c.mirror_(0.72, 0.93, size=(0.03, 0.06, 0.04), mat="chrome")
	c.wipers(0.8, 1.0, (0.44, -0.04), 0.42)
	c.dash(0.78, 0.94, 0.36)
	c.seats(0.02, 0.45, 0.36, -0.78, 0.48, w=0.25)
	c.bar_x = -0.15
	return c.build()


def taxi():
	"""La routière des années 90 que tous les taxis du sud ont eue : ligne fluide, phares effilés."""
	c = Car("car_taxi", 4.555, 1.765, (1.37, -1.33), 0.31, 0.75, "taxi", 0.04, 0.21)
	low = side([(2.08, 0.21, .06), (2.25, 0.36, .1), (2.277, 0.5, .15), (2.16, 0.69, .14), (1.1, 0.93, .4), (-1.6, 1.0, .3), (-2.12, 0.97, .1), (-2.27, 0.66, .2), (-2.18, 0.26, .1), (0, 0.2, .05)])
	cab = side([(1.24, 0.85, .02), (0.4, 1.3, .3), (-0.25, 1.396, .6), (-0.95, 1.34, .4), (-1.76, 0.9, .02), (-1.5, 0.7, .02), (1.0, 0.7, .02)])
	c.body = union(slab(low, 1.765, [(-2.277, .82), (-1.8, .95), (-0.8, 1.0), (1.0, 1.0), (1.8, .93), (2.277, .72)], [(0.2, .94), (0.4, .99), (0.6, 1.0), (0.84, .965), (1.0, .88)], 0.2),
		slab(cab, 1.765, [(-1.76, .82), (-0.7, .92), (0.5, .92), (1.2, .86)], [(0.7, .97), (0.98, .92), (1.2, .82), (1.4, .68)], 0.2), k=0.06)
	c.cabin = (-1.5, 1.1)
	c.set_door([(0.86, 0.3, .08), (0.92, 0.82, .08), (0.38, 1.27, .1), (-0.2, 1.325, .05), (-0.22, 0.3, .07)])
	c.set_hood([(2.2, 0, .01), (2.12, 0.5, .16), (1.18, 0.7, .08), (1.12, 0, .01)], 0.62)
	c.window(side([(0.78, 0.94, .03), (0.35, 1.225, .08), (-0.14, 1.265, .04), (-0.14, 0.965, .03)]), SIDE, "trim", 0.007, door=True)
	c.window(side([(-0.28, 0.97, .03), (-0.28, 1.265, .04), (-0.86, 1.23, .1), (-1.16, 1.0, .05)]), SIDE, "trim", 0.007)
	c.window(front([(0.46, 1.28, .1), (0.63, 0.98, .08)]), fore(0.4), "trim", 0.01)
	c.window(front([(0.44, 1.28, .1), (0.6, 1.02, .08)]), aft(-0.85), "trim", 0.01)
	c.groove(side([(-0.24, 0.32, .05), (-0.24, 1.32, .05), (-0.92, 1.28, .12), (-1.26, 0.97, .08), (-1.08, 0.68, .2), (-0.92, 0.32, .06)]), SIDE)
	c.groove(top([(-1.7, 0.62, .1), (-2.2, 0.58, .06)]), lambda p: 0.72 - p[..., 2])
	c.patch("light_front", 0.56, 0.6, 0.19, 0.055, 1, 3, 0.004, 0.016, rim="trim", rim_r=0.007, tilt=6)
	c.patch("light_turn", 0.73, 0.625, 0.035, 0.04, 1, 3, 0.012, 0.012, tilt=10)
	c.patch("trim", 0.0, 0.575, 0.27, 0.036, 1, 4, 0.002, 0.006, rim="chrome", rim_r=0.008, pair=False)
	c.patch("trim", 0.0, 0.3, 0.42, 0.045, 1, 5, 0.002, 0.004, pair=False)
	c.patch("light_rear", 0.62, 0.78, 0.15, 0.06, -1, 4, 0.004, 0.014, rim="trim", rim_r=0.006)
	c.bumper(0, 0.42, 0.035, 0.016, -0.002, mat="trim", wrap=0.86, back=0.3)
	c.bumper(1, 0.46, 0.035, 0.016, -0.002, mat="trim", wrap=0.84, back=0.3)
	c.band("checker", -1.0, 0.96, 0.62, 0.744, 0.007)
	c.band("trim", -0.95, 0.92, 0.47, 0.51, 0.007)
	c.handle(-0.1, 0.855, "door", mat="paint")
	c.handle(-0.92, 0.88, mat="paint")
	c.mirror_(0.72, 0.92, size=(0.05, 0.075, 0.05))
	c.wipers(0.95, 1.0, (0.46, -0.04), 0.46)
	c.dash(0.84, 0.92, 0.38, w=0.6, d=0.16)
	c.seats(0.0, 0.4, 0.38, -0.82, 0.48, w=0.25)
	c.bar_x = -0.2
	return c.build()


def comtesse():
	"""La grande dame des beaux quartiers : nez de requin sans calandre, toit flottant, roues arrière sous jupes."""
	c = Car("car_comtesse", 4.84, 1.79, (1.6, -1.525), 0.335, (0.75, 0.6), "comtesse", 0.05, 0.22)
	low = side([(2.1, 0.24, .1), (2.38, 0.36, .1), (2.42, 0.48, .1), (2.28, 0.68, .22), (1.7, 0.85, .4), (0.95, 0.94, .3), (-1.2, 0.93, .4), (-2.0, 0.78, .4), (-2.4, 0.56, .16), (-2.36, 0.32, .1), (0, 0.21, .05)])
	cab = side([(1.14, 0.88, .02), (0.56, 1.36, .12), (0.0, 1.47, .6), (-0.8, 1.41, .4), (-1.72, 0.84, .02), (-1.4, 0.7, .02), (1.0, 0.7, .02)])
	c.body = union(slab(low, 1.79, [(-2.42, .56), (-1.8, .76), (-0.8, .92), (0.6, 1.0), (1.6, 1.0), (2.1, .9), (2.42, .66)], [(0.21, .92), (0.4, .985), (0.6, 1.0), (0.8, .95), (0.94, .84)], 0.24),
		slab(cab, 1.79, [(-1.72, .62), (-0.8, .79), (0.4, .86), (1.1, .84)], [(0.7, .97), (0.95, .93), (1.2, .84), (1.47, .7)], 0.18), k=0.05)
	c.skirts = [None, 0.4]
	c.tones = [("paint2", both(lambda p: 1.325 - p[..., 2] - 0.02 * p[..., 0], lambda p: p[..., 0] - 0.62))]
	c.cabin = (-1.5, 1.1)
	c.set_door([(0.96, 0.32, .06), (1.0, 0.86, .08), (0.56, 1.32, .08), (-0.1, 1.36, .05), (-0.12, 0.3, .06)])
	c.set_hood([(2.22, 0, .01), (2.1, 0.46, .2), (1.12, 0.62, .1), (1.06, 0, .01)], 0.6)
	c.window(side([(0.86, 0.94, .03), (0.53, 1.275, .05), (-0.05, 1.305, .04), (-0.05, 0.94, .03)]), SIDE, "chrome", 0.007, door=True)
	c.window(side([(-0.18, 0.94, .03), (-0.18, 1.305, .04), (-0.78, 1.27, .08), (-0.98, 0.93, .05)]), SIDE, "chrome", 0.007)
	c.window(front([(0.5, 1.33, .09), (0.63, 0.98, .07)]), fore(0.5), "chrome", 0.01)
	c.window(front([(0.4, 1.31, .1), (0.47, 1.0, .08)]), aft(-0.85), "chrome", 0.01)
	c.groove(side([(-0.14, 0.32, .05), (-0.14, 1.36, .05), (-0.84, 1.31, .1), (-1.08, 0.9, .08), (-1.0, 0.32, .06)]), SIDE)
	c.groove(side([(-1.1, 0.42, .04), (-1.12, 0.82, .1), (-2.0, 0.7, .2), (-2.06, 0.42, .04)]), SIDE)
	# Quatre phares sous verre, deux par œil ; petits cornets de clignotants en haut du pavillon.
	c.patch("trim", 0.56, 0.62, 0.2, 0.082, 1, 2.6, 0.002, 0.006, rim="chrome", rim_r=0.011, tilt=6, seg=20)
	for y, r in ((0.65, 0.07), (0.47, 0.055)):
		c.lamp(float(c.at_end(y, 0.62)[0]) + 0.006, y, 0.625, r, tilt=8, seg=16)
	c.patch("light_turn", 0.62, 0.46, 0.06, 0.026, 1, 3, rim="chrome", rim_r=0.006)
	c.pair("light_turn", sculpt(cone((-1.0, 0.56, 1.29), (-0.82, 0.57, 1.31), 0.04, 0.02), (-1.08, 0.48, 1.22), (-0.76, 0.64, 1.38), 0.014, 90))
	c.patch("light_rear", 0.4, 0.55, 0.05, 0.04, -1, 2.4, rim="chrome", rim_r=0.007)
	c.bumper(0, 0.37, 0.04, 0.026, 0.0, wrap=0.84, back=0.3)
	c.bumper(1, 0.4, 0.045, 0.024, 0.0, wrap=0.6, back=0.3)
	c.band("chrome", -1.05, 1.2, 0.28, 0.305, 0.006)
	c.handle(-0.02, 0.83, "door")
	c.handle(-0.86, 0.82)
	c.mirror_(0.82, 0.9, size=(0.03, 0.055, 0.04), mat="chrome")
	c.wipers(0.95, 1.0, (0.44, -0.04), 0.4)
	c.dash(0.88, 0.92, 0.36)
	c.seats(0.1, 0.42, 0.35, -0.7, 0.5, w=0.26)
	c.bar_x = -0.1
	return c.build()


def camionnette():
	"""Le fourgon en tôle ondulée des marchands : nez de cochon, grande caisse, porte latérale."""
	c = Car("car_camionnette", 4.26, 1.99, (1.38, -1.15), 0.34, 0.83, "camionnette", 0.06, 0.3)
	box_ = side([(1.2, 0.36, .05), (1.16, 1.2, .05), (1.02, 2.12, .14), (0.75, 2.3, .16), (-1.9, 2.34, .16), (-2.1, 2.2, .12), (-2.13, 0.4, .06)])
	nose = side([(1.0, 0.36, .05), (1.95, 0.4, .08), (2.08, 0.6, .1), (2.04, 1.0, .16), (1.8, 1.17, .16), (1.05, 1.3, .1)])
	c.body = union(slab(box_, 1.99, [(-2.13, .97), (-1.4, 1.0), (0.6, 1.0), (1.2, .93)], [(0.3, .97), (0.6, 1.0), (1.4, 1.0), (1.9, .96), (2.34, .86)], 0.12),
		slab(nose, 1.12, [(0.9, 1.35), (1.4, 1.02), (2.08, .84)], [(0.36, 1.0), (0.9, .98), (1.3, .84)], 0.12),
		mirror(ellipsoid((1.42, 0.74, 0.5), (0.56, 0.24, 0.34))), k=0.05)
	c.main_mat = c.door_mat = c.hood_mat = "ribbed"
	c.tones = [("paint", lambda p: np.minimum(2.08 - p[..., 2], np.maximum(1.3 - p[..., 0], p[..., 2] - 0.82)))]
	c.cabin = (0.1, 1.25)
	c.budget = 3000
	c.set_door([(1.06, 0.46, .05), (1.08, 1.3, .05), (0.97, 1.955, .06), (0.32, 1.97, .05), (0.32, 0.46, .05)])
	c.set_hood([(2.06, 0, .01), (2.02, 0.36, .1), (1.24, 0.5, .08), (1.22, 0, .01)], 0.92)
	c.window(side([(1.0, 1.36, .03), (0.93, 1.85, .05), (0.4, 1.87, .05), (0.4, 1.36, .04)]), SIDE, "trim", 0.009, door=True)
	c.window(front([(0.78, 1.96, .07), (0.86, 1.36, .06)]), fore(0.8), "trim", 0.014)
	c.window(front([(0.62, 1.95, .06), (0.64, 1.5, .06)]), aft(-1.8), "trim", 0.012)
	c.seam([(0, 1.36), (0, 1.96)], 0.016, "trim", view="front")
	c.groove(side([(0.12, 0.44, .04), (0.12, 1.97, .06), (-0.72, 1.97, .06), (-0.72, 0.44, .04)]), SIDE)
	c.groove(front([(0.84, 2.1, .06), (0.88, 1.2, .04), (0.86, 0.5, .04)]), aft(-1.8))
	c.seam([(0, 0.5), (0, 1.48)], 0.007, "line", view="rear")
	for z in (0.8, 1.3, 1.9):
		c.pair("chrome", slim((-2.1, 0.9, z), (0.02, 0.05, 0.03), 0.012, 50))
	# Museau : calandre à barrettes, gros yeux sur les ailes.
	c.patch("trim", 0.0, 0.8, 0.29, 0.19, 1, 3.4, 0.002, 0.008, rim="chrome", rim_r=0.015, pair=False, seg=20)
	for z in np.linspace(0.67, 0.93, 6):
		c.seam([(-0.27, z), (0.27, z)], 0.009, "chrome", view="front")
	c.pair("paint", sculpt(ellipsoid((1.7, 0.72, 0.83), (0.17, 0.115, 0.115)), (1.48, 0.56, 0.68), (1.92, 0.88, 0.98), 0.024, 170))
	c.lamp(1.86, 0.72, 0.83, 0.1)
	c.patch("light_turn", 0.78, 0.6, 0.04, 0.03, rim="chrome", rim_r=0.006)
	c.patch("light_rear", 0.86, 0.72, 0.05, 0.08, -1, 3, rim="chrome", rim_r=0.007)
	c.bumper(0, 0.44, 0.06, 0.03, 0.0, mat="chrome", wrap=0.9, x=2.09)
	c.bumper(1, 0.42, 0.05, 0.03, 0.0, mat="trim", wrap=0.96)
	c.handle(0.42, 1.24, "door")
	c.mirror_(1.0, 1.4, size=(0.02, 0.06, 0.1), mat="trim")
	c.wipers(1.1, 1.36, (0.6, -0.06), 0.42)
	c.dash(0.94, 1.26, 0.45, w=0.72)
	c.seats(0.55, 0.78, 0.45, w=0.26)
	c.bar_x = 0.5
	return c.build(floor_z=0.5, tris=2600)


def pickup():
	"""Le petit utilitaire japonais increvable des années 80 : tout en angles, ridelles, deux cageots."""
	c = Car("car_pickup", 4.5, 1.69, (1.42, -1.25), 0.35, 0.71, "pickup", 0.06, 0.34)
	low = side([(2.06, 0.38, .05), (2.22, 0.5, .08), (2.25, 0.72, .1), (2.2, 1.0, .07), (1.0, 1.08, .2), (-2.2, 1.06, .05), (-2.24, 0.5, .05), (0, 0.36, .05)])
	cab = side([(1.08, 1.03, .02), (0.6, 1.56, .1), (0.1, 1.63, .4), (-0.44, 1.6, .1), (-0.56, 1.0, .02), (-0.5, 0.8, .02), (1.0, 0.8, .02)])
	bed = box((-1.4, 0, 1.0), (0.76, 0.68, 0.36), 0.05)
	c.body = cut(union(slab(low, 1.69, [(-2.25, .96), (-1.2, .99), (0.4, 1.0), (1.6, .985), (2.25, .92)], [(0.34, .94), (0.55, .99), (0.8, 1.0), (1.0, .97), (1.1, .93)], 0.08),
		slab(cab, 1.69, [(-0.56, .92), (0.5, .93), (1.08, .9)], [(0.8, .97), (1.08, .93), (1.35, .85), (1.64, .74)], 0.12), k=0.03), bed, 0.025)
	c.cabin = (-0.55, 1.1)
	c.set_door([(0.9, 0.44, .05), (0.94, 1.02, .05), (0.56, 1.55, .07), (-0.28, 1.565, .05), (-0.3, 0.44, .05)])
	c.set_hood([(2.24, 0, .01), (2.22, 0.64, .05), (1.12, 0.68, .05), (1.1, 0, .01)], 0.9)
	c.window(side([(0.83, 1.09, .03), (0.52, 1.49, .05), (-0.22, 1.5, .05), (-0.22, 1.09, .03)]), SIDE, "trim", 0.009, door=True)
	c.window(front([(0.52, 1.5, .07), (0.62, 1.13, .05)]), fore(0.5), "trim", 0.013)
	c.window(front([(0.5, 1.48, .07), (0.56, 1.17, .05)]), lambda p: np.maximum(p[..., 0] + 0.3, -0.9 - p[..., 0]), "", 0.012)
	c.groove(front([(0.64, 0.99, .03), (0.64, 0.6, .04)]), aft(-2.1))
	c.patch("trim", 0.0, 0.8, 0.7, 0.105, 1, 7, 0.002, 0.006, rim="chrome", rim_r=0.011, pair=False, seg=24)
	for z in (0.75, 0.8, 0.85):
		c.seam([(-0.4, z), (0.4, z)], 0.008, "chrome", view="front")
	c.patch("light_front", 0.545, 0.8, 0.12, 0.08, 1, 6, 0.01, 0.016, rim="chrome", rim_r=0.009)
	c.patch("light_turn", 0.7, 0.8, 0.028, 0.08, 1, 6, 0.012, 0.012)
	c.patch("light_rear", 0.75, 0.86, 0.05, 0.12, -1, 6, rim="trim", rim_r=0.007)
	c.bumper(0, 0.52, 0.07, 0.035, 0.015, guards=(0.4,), guard_h=0.1)
	c.bumper(1, 0.5, 0.06, 0.035, 0.01)
	c.band("livery_b", -2.1, 2.1, 0.74, 0.775, 0.004)
	c.band("livery_b", -2.1, 2.1, 0.69, 0.71, 0.004)
	c.handle(-0.2, 0.96, "door", mat="trim")
	c.mirror_(0.76, 1.06, size=(0.03, 0.065, 0.075), mat="trim")
	c.wipers(0.95, 1.12, (0.44, -0.04), 0.42)
	c.dash(0.86, 1.06, 0.36)
	c.seats(0.12, 0.62, 0.36, w=0.24)
	# Arceau, ridelles chromées et cageots de tomates.
	c.add("trim", tube([(-0.68, -0.66, 0.7), (-0.68, -0.64, 1.5), (-0.68, -0.5, 1.62), (-0.68, 0.5, 1.62), (-0.68, 0.64, 1.5), (-0.68, 0.66, 0.7)], 0.03, 7))
	for x, y in ((-1.12, 0.3), (-1.12, -0.32), (-1.72, 0.1)):
		for z in (0.7, 0.8, 0.9):
			for a, b, hx, hy in ((0, 0.24, 0.24, 0.012), (0, -0.24, 0.24, 0.012), (0.24, 0, 0.012, 0.24), (-0.24, 0, 0.012, 0.24)):
				c.add("wood", slim((x + a, y + b, z), (hx, hy, 0.035), 0.008, 40, p=12))
		tom = lambda p, x=x, y=y: length(np.stack([(p[..., 0] - x + 0.05) % 0.1 - 0.05, (p[..., 1] - y + 0.05) % 0.1 - 0.05, p[..., 2] - 0.89], -1)) - 0.054
		c.add("livery_b" if y != 0.1 else "straw", sculpt(both(tom, box((x, y, 0.9), (0.2, 0.2, 0.1), 0.01)), (x - 0.24, y - 0.24, 0.8), (x + 0.24, y + 0.24, 1.0), 0.016, 380))
	c.bar_x = 0.1
	return c.build(floor_z=0.44)


def cabriolet():
	"""Le petit roadster italien : flancs creusés, queue effilée, phares sous bulle, intérieur cuir."""
	c = Car("car_cabriolet", 4.25, 1.63, (1.27, -0.98), 0.3, 0.66, "cabriolet", 0.045, 0.2)
	low = side([(1.86, 0.24, .08), (2.06, 0.38, .1), (2.125, 0.49, .1), (1.98, 0.64, .2), (1.3, 0.8, .4), (0.55, 0.87, .3), (-0.6, 0.87, .4), (-1.5, 0.78, .4), (-2.08, 0.56, .1), (-2.125, 0.46, .08), (-1.95, 0.28, .1), (0, 0.19, .05)])
	groove_ = mirror(cone((1.0, 0.845, 0.57), (-1.35, 0.835, 0.55), 0.036, 0.03))
	pit = both(box((-0.2, 0, 0.8), (0.66, 0.62, 0.46), 0.12), lambda p: -p[..., 2] + 0.3)
	outer = cut(slab(low, 1.63, [(-2.125, .5), (-1.6, .8), (-0.9, .97), (0.2, .97), (1.3, 1.0), (1.8, .88), (2.125, .56)], [(0.19, .9), (0.38, .98), (0.56, 1.0), (0.74, .95), (0.88, .84)], 0.24), groove_, 0.03)
	c.body = cut(outer, pit, 0.03)
	c.cabin = (-0.9, 0.5)
	c.lip = 0.01
	c.shut = False
	c.set_door([(0.52, 0.32, .06), (0.56, 0.95, .02), (-0.42, 0.95, .02), (-0.4, 0.32, .08)])
	c.set_hood([(1.96, 0, .01), (1.86, 0.36, .2), (0.72, 0.56, .1), (0.68, 0, .01)], 0.5)
	c.groove(top([(-1.0, 0.46, .1), (-1.95, 0.3, .12)]), lambda p: 0.5 - p[..., 2])
	# Pare-brise cintré dans son cadre chromé.
	ys = np.linspace(-0.62, 0.62, 13)
	foot = np.stack([0.62 - 0.32 * np.abs(ys / 0.62) ** 2.2, ys, np.full(13, 0.86)], -1)
	head = np.stack([0.32 - 0.26 * np.abs(ys / 0.62) ** 2.2, ys * 0.9, np.full(13, 1.2) - 0.02 * np.abs(ys / 0.62) ** 2], -1)
	from clay import grid_mesh
	pane = grid_mesh(np.array([foot * (1 - t) + head * t for t in np.linspace(0, 1, 4)]))
	if pane.n[:, 0].sum() < 0:
		pane.f, pane.n = pane.f[:, ::-1], -pane.n
	c.add("glass", pane)
	c.add("chrome", tube(np.concatenate([foot[:1], head, foot[-1:]]), 0.014, 6), tube(foot, 0.012, 5))
	c.add("trim", slim((0.27, 0, 1.12), (0.012, 0.09, 0.03), 0.01, 60))
	# Capote pliée, sièges baquets.
	c.add("canvas", sculpt(union(*[mirror(cone((-0.92 - 0.05 * i, 0.0, 0.9 - 0.02 * i), (-0.86 - 0.05 * i, 0.5, 0.87 - 0.02 * i), 0.055, 0.045)) for i in range(3)], k=0.03), (-1.12, -0.62, 0.74), (-0.76, 0.62, 1.0), 0.02, 300))
	c.lamp(float(c.at_end(0.52, 0.55)[0]) - 0.02, 0.52, 0.565, 0.085, tilt=10)
	c.patch("chrome", 0.0, 0.42, 0.11, 0.06, 1, 2.6, 0.004, 0.012, rim="chrome", rim_r=0.01, pair=False)
	c.seam([(0.13, 0.42), (0.4, 0.43)], 0.011, "chrome", view="front", both_sides="mirror")
	c.patch("light_turn", 0.5, 0.4, 0.035, 0.024, 1, 2.4, rim="chrome", rim_r=0.006)
	c.patch("light_rear", 0.36, 0.5, 0.06, 0.036, -1, 2.6, rim="chrome", rim_r=0.007)
	c.bumper(0, 0.36, 0.03, 0.02, 0.01, wrap=0.84, back=0.26, guards=(0.34,), guard_h=0.05)
	c.bumper(1, 0.38, 0.03, 0.02, 0.01, wrap=0.76, back=0.26, guards=(0.3,), guard_h=0.05)
	c.handle(-0.3, 0.72, "door")
	c.mirror_(0.42, 0.84, size=(0.03, 0.05, 0.035), mat="chrome")
	c.dash(0.44, 0.84, 0.32, d=0.09)
	c.seats(-0.12, 0.34, 0.32, w=0.23, h=0.46)
	c.hi[2] = 1.3
	r = c.build(floor_z=0.3)
	c.rig["roof"] = 0
	return r


def police():
	"""La compacte de patrouille : hayon moderne, regard effilé, bandes de police de travers."""
	c = Car("car_police", 4.25, 1.8, (1.27, -1.35), 0.325, 0.77, "police", 0.04, 0.2)
	low = side([(1.94, 0.2, .06), (2.09, 0.34, .1), (2.125, 0.5, .16), (2.0, 0.76, .16), (1.1, 0.98, .3), (-1.6, 1.06, .2), (-2.02, 0.98, .12), (-2.12, 0.66, .2), (-2.02, 0.26, .1), (0, 0.19, .05)])
	cab = side([(1.3, 0.88, .02), (0.42, 1.36, .3), (-0.3, 1.462, .6), (-1.3, 1.41, .2), (-1.72, 1.32, .08), (-2.02, 0.9, .06), (1.0, 0.7, .02)])
	c.body = union(slab(low, 1.8, [(-2.125, .84), (-1.6, .97), (-0.6, 1.0), (1.0, 1.0), (1.7, .94), (2.125, .72)], [(0.19, .94), (0.4, .99), (0.6, 1.0), (0.88, .965), (1.06, .89)], 0.2),
		slab(cab, 1.8, [(-2.0, .8), (-1.0, .92), (0.5, .92), (1.3, .86)], [(0.7, .97), (1.02, .93), (1.25, .83), (1.46, .69)], 0.18), k=0.06)
	c.cabin = (-1.85, 1.1)
	c.set_door([(0.88, 0.3, .08), (0.94, 0.86, .08), (0.4, 1.33, .1), (-0.22, 1.39, .05), (-0.24, 0.3, .07)])
	c.set_hood([(2.02, 0, .01), (1.94, 0.46, .18), (1.22, 0.7, .08), (1.16, 0, .01)], 0.68)
	c.window(side([(0.8, 0.98, .03), (0.36, 1.285, .08), (-0.16, 1.33, .04), (-0.16, 1.01, .03)]), SIDE, "trim", 0.007, door=True)
	c.window(side([(-0.3, 1.015, .03), (-0.3, 1.33, .04), (-0.96, 1.31, .06), (-1.0, 1.05, .04)]), SIDE, "trim", 0.007)
	c.window(side([(-1.1, 1.06, .03), (-1.07, 1.3, .05), (-1.34, 1.28, .05), (-1.52, 1.1, .05)]), SIDE, "trim", 0.007)
	c.window(front([(0.48, 1.35, .1), (0.66, 1.02, .08)]), fore(0.4), "trim", 0.01)
	c.window(front([(0.48, 1.31, .08), (0.58, 1.08, .08)]), aft(-1.6), "trim", 0.01)
	c.groove(side([(-0.26, 0.32, .05), (-0.26, 1.385, .05), (-1.0, 1.36, .06), (-1.06, 0.9, .2), (-0.94, 0.32, .06)]), SIDE)
	c.groove(front([(0.58, 1.38, .08), (0.68, 1.0, .08), (0.6, 0.6, .08)]), aft(-1.6))
	c.patch("light_front", 0.6, 0.66, 0.17, 0.062, 1, 2.8, 0.004, 0.018, rim="trim", rim_r=0.008, tilt=16)
	c.patch("trim", 0.0, 0.58, 0.3, 0.05, 1, 4, 0.002, 0.006, rim="chrome", rim_r=0.009, pair=False)
	c.patch("trim", 0.0, 0.32, 0.46, 0.07, 1, 5, 0.002, 0.004, pair=False)
	c.patch("trim", 0.68, 0.36, 0.06, 0.05, 1, 2.6, 0.002, 0.004)
	c.patch("light_rear", 0.62, 0.84, 0.12, 0.07, -1, 3, 0.006, 0.014, rim="trim", rim_r=0.006, tilt=8)
	c.bumper(0, 0.45, 0.03, 0.014, -0.004, mat="trim", wrap=0.84, back=0.3)
	c.bumper(1, 0.48, 0.04, 0.016, -0.004, mat="trim", wrap=0.84, back=0.3)
	# Bandes : bleu sur le flanc, rouge en travers.
	c.band("livery_a", -1.9, 1.35, lambda x: 0.755 + 0.02 * x, lambda x: 0.865 + 0.02 * x, 0.007)
	c.band("livery_b", -1.9, 1.35, lambda x: 0.715 + 0.02 * x, lambda x: 0.742 + 0.02 * x, 0.007)
	c.handle(-0.12, 0.93, "door", mat="trim")
	c.handle(-0.9, 0.95, mat="trim")
	c.mirror_(0.74, 0.96, size=(0.05, 0.08, 0.055))
	c.wipers(0.95, 1.04, (0.46, -0.04), 0.46)
	c.dash(0.92, 0.98, 0.38, d=0.2)
	c.seats(0.0, 0.42, 0.38, -0.84, 0.5, w=0.25)
	c.bar_x = -0.1
	return c.build()


CARS = {"citadine": citadine, "cigale": cigale, "garrigue": garrigue, "puce": puce, "berline": berline, "taxi": taxi, "comtesse": comtesse,
	"camionnette": camionnette, "pickup": pickup, "cabriolet": cabriolet, "police": police}


# ————————————————————— Roues —————————————————————

def tyre(r, w, rim_r, seg=18):
	h = w / 2
	return lathe([(rim_r, -h * 0.95), (r * 0.93, -h), (r, -h * 0.6), (r, h * 0.6), (r * 0.975, h * 0.88), (r * 0.9, h), (rim_r, h * 0.95), (rim_r - 0.012, h * 0.7)], seg, axis="y")


def wheel(kind, r, w):
	"""Roue centrée, face extérieure vers +y (rayon et largeur réels)."""
	h = w / 2
	q = r * (0.72 if kind == "alloy" else 0.66)
	p = [("rubber", tyre(r, w, q))]
	p.append(("trim", lathe([(0.004, -h * 0.55), (q, -h * 0.6)], 10, axis="y", sign=1)))
	if kind == "alloy":
		p.append(("trim", lathe([(q, h * 0.1), (0.004, h * 0.12)], 14, axis="y")))
		p.append(("alloy", lathe([(q * 0.99, h * 0.2), (q, h * 0.92), (q * 0.93, h * 0.98), (q * 0.88, h * 0.75), (q * 0.88, h * 0.2)], 18, axis="y")))
		for i in range(5):
			a = 2 * np.pi * i / 5
			m = slim((q * 0.5, h * 0.72, 0), (q * 0.44, h * 0.14, q * 0.12), 0.01)
			p.append(("alloy", turned(m, "y", np.degrees(a))))
		p.append(("alloy", lathe([(q * 0.24, h * 0.5), (q * 0.23, h * 0.95), (q * 0.12, h * 1.02), (0.003, h * 1.03)], 14, axis="y")))
		return p
	if kind == "cap":
		# Grand enjoliveur chromé d'une pièce.
		p.append(("rim", lathe([(q, h * 0.7), (q * 0.97, h * 0.95), (q * 0.9, h * 0.8)], 18, axis="y")))
		p.append(("chrome", lathe([(q * 0.9, h * 0.75), (q * 0.86, h * 0.98), (q * 0.6, h * 1.0), (q * 0.55, h * 0.88), (q * 0.3, h * 1.06), (0.003, h * 1.12)], 18, axis="y")))
		return p
	p.append(("rim", lathe([(q, h * 0.7), (q * 0.97, h * 0.95), (q * 0.88, h * 0.9), (q * 0.8, h * 0.5), (q * 0.62, h * 0.62), (0.01, h * 0.6)], 18, axis="y")))
	k = {"steel": 0.56, "van": 0.46, "hub": 0.34}[kind]
	p.append(("chrome", lathe([(q * k, h * 0.6), (q * k * 0.98, h * 0.82), (q * k * 0.35, h * 1.1), (0.003, h * 1.12)], 14, axis="y")))
	n = {"steel": 8, "van": 6, "hub": 5}[kind]
	for i in range(n):
		a = 2 * np.pi * i / n
		p.append(("trim", lathe([(q * 0.085, h * 0.55), (0.002, h * 0.68)], 5, (np.cos(a) * q * 0.72, 0, np.sin(a) * q * 0.72), "y")))
	return p


# Roue de chaque véhicule : [genre, rayon, largeur].
WHEELS = {"steel": ("steel", 0.26, 0.15), "cigale": ("hub", 0.3, 0.125), "garrigue": ("hub", 0.29, 0.14), "puce": ("alloy", 0.275, 0.165), "berline": ("steel", 0.31, 0.175),
	"taxi": ("alloy", 0.31, 0.195), "comtesse": ("cap", 0.335, 0.17), "camionnette": ("van", 0.34, 0.18), "pickup": ("van", 0.35, 0.215), "cabriolet": ("steel", 0.3, 0.165),
	"police": ("alloy", 0.325, 0.205)}


def spoked(r, w, hub, n=14):
	"""Roue de vélo : pneu fin, jante chromée, rayons."""
	p = [("rubber", lathe([(r - w, -w * 0.3), (r - w * 0.4, -w * 0.5), (r, 0), (r - w * 0.4, w * 0.5), (r - w, w * 0.3)], 28, axis="y")),
		("chrome", lathe([(r - w * 0.9, w * 0.42), (r - w * 1.5, w * 0.3), (r - w * 1.5, -w * 0.3), (r - w * 0.9, -w * 0.42)], 28, axis="y"))]
	for i in range(n):
		a = 2 * np.pi * i / n
		y = hub * 0.6 * (1 if i % 2 else -1)
		p.append(("chrome", tube([(np.cos(a + 0.3) * 0.03, y, np.sin(a + 0.3) * 0.03), (np.cos(a) * (r - w * 1.4), 0, np.sin(a) * (r - w * 1.4))], 0.0035, 3)))
	p.append(("chrome", lathe([(0.02, -hub), (0.035, -hub * 0.8), (0.022, 0), (0.035, hub * 0.8), (0.02, hub), (0.002, hub)], 10, axis="y")))
	return p


def wheels():
	for k, (kind, r, w) in WHEELS.items():
		export("wheel_" + k, wheel(kind, r, w))
	export("wheel_velo", spoked(0.34, 0.045, 0.045))
	export("wheel_trottinette", [("rubber", tyre(0.115, 0.05, 0.075, 20)), ("alloy", lathe([(0.076, 0.02), (0.05, 0.012), (0.03, 0.03), (0.002, 0.032)], 14, axis="y")),
		("alloy", lathe([(0.002, 0.032), (0.03, 0.03), (0.05, 0.012), (0.076, 0.02)], 14, axis="y", sign=-1))])


# ————————————————————— Deux-roues et accessoires —————————————————————

def velo():
	"""Vélo de ville en libre-service : cadre ouvert, garde-boue, panier d'osier, béquille."""
	p = []
	add = lambda mat, *ms: p.extend((mat, m) for m in ms)
	F, B = (0.56, 0, 0.34), (-0.52, 0, 0.34)
	sad, bb, head_ = (-0.2, 0, 0.78), (-0.04, 0, 0.3), (0.38, 0, 0.82)
	add("paint", tube(bezier([head_, (0.2, 0, 0.56), (0.12, 0, 0.32), bb], 10), 0.032, 8), tube([bb, sad], 0.026, 8), tube([(0.36, 0, 0.88), (0.42, 0, 0.7)], 0.034, 8))
	for s in (1, -1):
		add("paint", tube([(-0.05, s * 0.03, 0.3), (-0.52, s * 0.06, 0.34)], 0.013, 5), tube([(-0.17, s * 0.025, 0.68), (-0.52, s * 0.06, 0.34)], 0.012, 5))
		add("paint", tube(bezier([(0.42, s * 0.045, 0.7), (0.47, s * 0.055, 0.55), (0.56, s * 0.055, 0.34)], 6), 0.014, 5))
	for (cx, a0, a1) in ((0.56, 20, 150), (-0.52, 25, 190)):
		a = np.radians(np.linspace(a0, a1, 14))
		rows = [np.stack([cx + np.cos(a) * (0.375 - 0.012 * abs(k)), np.full(14, 0.032 * k), 0.34 + np.sin(a) * (0.375 - 0.012 * abs(k))], -1) for k in (-1, 0, 1)]
		from clay import grid_mesh, Mesh
		m = grid_mesh(np.array(rows))
		if (m.n * (m.v - V(cx, 0, 0.34))).sum() < 0:
			m.f, m.n = m.f[:, ::-1], -m.n
		add("paint", m, Mesh(m.v - m.n * 0.004, m.f[:, ::-1], -m.n))
	add("chrome", tube([sad, (-0.225, 0, 0.88)], 0.016, 6), tube([(0.36, 0, 0.88), (0.34, 0, 1.0)], 0.016, 6))
	add("chrome", tube(bezier([(0.12, -0.3, 1.0), (0.3, -0.3, 1.03), (0.36, -0.12, 1.0), (0.36, 0.12, 1.0), (0.3, 0.3, 1.03), (0.12, 0.3, 1.0)], 16), 0.013, 6))
	for s in (1, -1):
		add("seat", tube([(0.2, s * 0.293, 1.012), (0.09, s * 0.3, 0.998)], 0.021, 7))
	add("seat", sculpt(union(ellipsoid((-0.27, 0, 0.9), (0.11, 0.095, 0.04)), cone((-0.24, 0, 0.905), (-0.08, 0, 0.9), 0.05, 0.025), k=0.05), (-0.42, -0.12, 0.82), (-0.02, 0.12, 0.98), 0.012, 260))
	# Pédalier : pièce à part (il tourne), centrée sur son axe.
	crank = [("trim", lathe([(0.085, 0.045), (0.09, 0.052), (0.06, 0.056), (0.002, 0.056)], 18, (0, 0, 0), "y")), ("trim", lathe([(0.085, 0.04), (0.09, 0.03), (0.002, 0.03)], 18, (0, 0, 0), "y"))]
	for s in (1, -1):
		crank += [("chrome", tube([(0, s * 0.07, 0), (s * 0.15, s * 0.075, 0)], 0.011, 5)), ("trim", slim((s * 0.15, s * 0.125, 0), (0.045, 0.045, 0.012), 0.008, 40))]
	export("crank_velo", crank)
	add("trim", tube([(-0.52, 0.045, 0.37), (-0.04, 0.045, 0.385)], 0.008, 4), tube([(-0.52, 0.045, 0.31), (-0.04, 0.045, 0.215)], 0.008, 4))
	add("trim", tube([(-0.18, 0.05, 0.3), (-0.26, 0.17, 0.02)], 0.011, 5))
	# Panier d'osier et son rebord, porte-bagages, éclairage, sonnette.
	bk = shell_open((0.6, 0, 0.93), (0.15, 0.19, 0.115))
	add("straw", sculpt(bk, (0.4, -0.24, 0.78), (0.8, 0.24, 1.08), 0.016, 520))
	ring = np.array([(0.6 + 0.15 * sgn(np.cos(a)), 0.19 * sgn(np.sin(a)), 1.045) for a in np.linspace(0, 2 * np.pi, 20, endpoint=False)])
	add("wood", tube(ring, 0.014, 6, True))
	for y in (-0.05, 0, 0.05):
		add("chrome", tube([(-0.34, y, 0.75), (-0.76, y, 0.745)], 0.007, 4))
	for s in (1, -1):
		add("chrome", tube([(-0.68, s * 0.05, 0.745), (-0.52, s * 0.06, 0.34)], 0.006, 4))
	add("chrome", lathe([(0.03, -0.05), (0.046, 0.0), (0.046, 0.012)], 14, (0.5, 0, 0.77), "x"))
	add("light_front", lathe([(0.043, 0.01), (0.03, 0.022), (0.002, 0.026)], 14, (0.5, 0, 0.77), "x"))
	add("light_rear", lathe([(0.028, 0.0), (0.02, 0.012), (0.002, 0.016)], 10, (-0.79, 0, 0.7), "x", -1))
	add("chrome", sculpt(ellipsoid((0.27, 0.2, 1.045), (0.028, 0.028, 0.02)), (0.22, 0.15, 1.0), (0.32, 0.25, 1.09), 0.009, 60))
	_finish("car_velo", p, {"length": 1.8, "width": 0.6, "wheels": [0.56, -0.52, 0, 0.34], "wheel": "velo", "seat": [-0.25, 0.97, 0], "grip": [0.14, 1.02], "crank": [-0.04, 0.3, 0.15], "doors": [], "bumpers": [], "hood": None, "bar": [0, 1, 0]})


def sgn(x, p=0.5):
	"""Rectangle aux coins ronds en coordonnées polaires."""
	return np.sign(x) * np.abs(x) ** p


def shell_open(c, h):
	"""Panier : caisse arrondie ouverte en haut, un peu évasée."""
	def f(p):
		q = (p - V(*c)).copy()
		k = 1.0 - 0.18 * np.clip(-q[..., 2] / h[2] * 0.5 + 0.5, 0, 1)
		q[..., 0] /= k
		q[..., 1] /= k
		o = box((0, 0, 0), h, 0.05)
		return both(lambda r: np.abs(o(r) + 0.011) - 0.011, lambda r: r[..., 2] - h[2] * 0.96, 0.006)(q)
	return f


def _finish(name, p, rig):
	from clay import Mesh, occlude
	e = 2.0
	ground = Mesh([(-e, -e, 0), (e, -e, 0), (e, e, 0), (-e, e, 0)], [(0, 1, 2), (0, 2, 3)], np.tile(V(0, 0, 1), (4, 1)))
	occlude([m for _, m in p], [ground], 0.2, 0.7)
	export(name, p)
	RIG[name] = rig


def trottinette():
	"""Trottinette électrique : plateau fin, potence, guidon, garde-boue frein."""
	p = []
	add = lambda mat, *ms: p.extend((mat, m) for m in ms)
	add("paint", sculpt(union(box((-0.03, 0, 0.155), (0.34, 0.085, 0.03), 0.026), cone((0.28, 0, 0.17), (0.42, 0, 0.29), 0.034, 0.03), k=0.04), (-0.42, -0.12, 0.08), (0.52, 0.12, 0.36), 0.014, 520))
	add("trim", slim((-0.06, 0, 0.187), (0.27, 0.066, 0.005), 0.004, 60, p=8))
	add("paint", tube([(0.43, 0, 0.27), (0.335, 0, 1.0)], 0.028, 9), tube([(0.45, 0, 0.13), (0.42, 0, 0.32)], 0.024, 7))
	add("trim", slim((0.35, 0, 1.0), (0.035, 0.05, 0.03), 0.02, 90))
	add("chrome", tube(bezier([(0.27, -0.25, 1.02), (0.34, -0.18, 1.03), (0.335, 0.18, 1.03), (0.27, 0.25, 1.02)], 9), 0.014, 6))
	for s in (1, -1):
		add("trim", tube([(0.305, s * 0.17, 1.025), (0.265, s * 0.265, 1.018)], 0.021, 7))
	a = np.radians(np.linspace(20, 165, 10))
	from clay import grid_mesh, Mesh
	for cx in (-0.42, 0.47):
		m = grid_mesh(np.array([np.stack([cx + np.cos(a) * (0.14 - 0.01 * abs(k)), np.full(10, 0.036 * k), 0.115 + np.sin(a) * (0.14 - 0.01 * abs(k))], -1) for k in (-1, 0, 1)]))
		if (m.n * (m.v - V(cx, 0, 0.115))).sum() < 0:
			m.f, m.n = m.f[:, ::-1], -m.n
		add("paint" if cx < 0 else "trim", m, Mesh(m.v - m.n * 0.004, m.f[:, ::-1], -m.n))
	add("chrome", lathe([(0.025, -0.02), (0.034, 0.0), (0.034, 0.008)], 12, (0.385, 0, 0.9), "x"))
	add("light_front", lathe([(0.032, 0.006), (0.02, 0.016), (0.002, 0.018)], 12, (0.385, 0, 0.9), "x"))
	add("light_rear", slim((-0.575, 0, 0.17), (0.012, 0.03, 0.014), 0.008, 40))
	add("trim", tube([(-0.12, 0.08, 0.14), (-0.18, 0.13, 0.01)], 0.009, 5))
	_finish("car_trottinette", p, {"length": 1.25, "width": 0.5, "wheels": [0.47, -0.42, 0, 0.115], "wheel": "trottinette", "seat": [-0.08, 0.195, 0], "grip": [0.28, 1.03], "doors": [], "bumpers": [], "hood": None, "bar": [0, 1, 0]})


def extras():
	"""Rampe de police et enseigne de taxi (posées sur le toit par le jeu)."""
	b = [("trim", slim((0, 0, 0.022), (0.1, 0.52, 0.02), 0.015, 90)), ("chrome", slim((0, 0, 0.075), (0.09, 0.1, 0.042), 0.02, 90))]
	for s, m in ((-1, "siren_red"), (1, "siren_blue")):
		b.append((m, slim((0, s * 0.31, 0.082), (0.105, 0.2, 0.048), 0.03, 120, p=4)))
	export("police_bar", b)
	export("taxi_sign", [("trim", slim((0, 0, 0.018), (0.07, 0.2, 0.018), 0.01, 60)), ("sign", slim((0, 0, 0.09), (0.05, 0.19, 0.062), 0.03, 120, p=4))])


# ————————————————————— Fabrication —————————————————————

JOBS = {**{"car_" + k: f for k, f in CARS.items()}, "wheels": wheels, "velo": velo, "trottinette": trottinette, "extras": extras}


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
		f.write("## Mesures et pièces mobiles des véhicules : écrit par tools/blender/vehicles.py.\n")
		f.write("const RIG := " + json.dumps(rig, indent="\t", sort_keys=True) + "\n")


if __name__ == "__main__":
	main()
