# Voitures d'aujourd'hui de Port-Mirabelle (étape 43), sculptées dans Blender par script : le petit SUV hybride, la
# compacte allemande, les citadines et le baroudeur qu'on croise partout en France, une rétro, un 4×4 de luxe, une
# supercar et un cube électrique. Chacune reprend les cotes et les traits d'une vraie voiture ; marques, noms et
# emblèmes sont inventés. Outils : carkit.py et modernkit.py.
# Lancer : tools/blender/build.sh  (ou : python moderns.py <sortie.glb> ; ONLY=koa,k3 pour un essai)
import json
import multiprocessing as mp
import os
import pickle
import sys

import bpy
import numpy as np

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from clay import V, both, box, save, sculpt, tube, union  # noqa: E402
from carkit import PARTS, RIG, export, front, lathe, side, slim, top  # noqa: E402
from modernkit import Modern, flare, hull, ridge, rim, scoop, smooth  # noqa: E402
import vehicles as W  # noqa: E402
from vehicles import SIDE, aft, fore  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "moderns.glb"


def around(c, extra, sill, low=None):
	"""Protections de bas de caisse : un arceau large autour de chaque roue et le bas des flancs (x, z)."""
	def f(x, z):
		d = z - sill
		for ax, e in zip(c.axles, extra if isinstance(extra, tuple) else (extra, extra)):
			d = np.minimum(d, np.hypot(x - ax, np.maximum(z - c.r, 0)) - c.r - c.arch - e)
		return d
	return f


def koa():
	"""Le petit SUV hybride : regard en fente tout en haut, projecteurs plus bas dans leurs protections, sabots argentés."""
	c = Modern("car_koa", 4.205, 1.8, (1.235, -1.365), 0.335, 0.775, "koa", 0.045, 0.24)
	c.sill = 0.22
	low = side([(1.93, 0.215, .05), (2.05, 0.3, .05), (2.085, 0.5, .1), (2.075, 0.74, .1), (2.0, 0.885, .07), (1.75, 0.965, .2), (0.95, 1.075, .2), (-1.6, 1.11, .3), (-2.0, 1.04, .08),
		(-2.085, 0.8, .1), (-2.1, 0.5, .08), (-2.0, 0.27, .06), (0, 0.21, .05)])
	cab = side([(1.08, 1.0, .02), (0.34, 1.475, .22), (-0.35, 1.553, .8), (-1.15, 1.515, .5), (-1.74, 1.44, .03), (-1.8, 1.4, .02), (-2.03, 1.0, .05), (-1.7, .8, .02), (0.95, .8, .02)])
	guard = around(c, 0.078, 0.402)
	shoulder = ridge([(-2.1, 0.985), (-1.4, 0.985), (-0.4, 0.93), (0.6, 0.9), (1.4, 0.875), (2.1, 0.86)], 0.024, 0.13, 0.2, -2.2, 1.7)
	waist = ridge([(-2.1, 0.62), (-1.0, 0.56), (0.2, 0.5), (1.4, 0.46)], 0.016, 0.16, 0.1, -1.1, 1.0)
	c.body = union(
		hull(low, 1.72, [(-2.1, .92), (-1.7, .985), (-0.6, .985), (1.0, .985), (1.7, .975), (2.1, .9)], [(0.2, .93), (0.38, .985), (0.62, 1.0), (0.9, .985), (1.03, .94), (1.12, .87)], 0.09,
			[shoulder, waist, flare(1.235, .335, .38, .028), flare(-1.365, .335, .38, .036), scoop(-0.05, 0.72, .62, .13, -0.02), lambda x, z: 0.02 * np.clip(-guard(x, z) / 0.014, 0, 1)],
			(0.2, 0.12), 1.0, 0.03, [lambda x, y: 0.02 * np.clip((0.5 - y) / 0.05, 0, 1) * (x > 0.8)]),
		hull(cab, 1.72, [(-2.0, .84), (-1.0, .925), (0.3, .93), (1.1, .9)], [(0.8, .98), (1.03, .945), (1.25, .865), (1.45, .765), (1.56, .7)], 0.12, (), (0.16, 0.1), 0.9, 0.035), k=0.03)
	for r in (shoulder, waist):
		c.crease(r)
	c.cabin = (-1.85, 1.0)
	clad = lambda p: both(lambda q: guard(q[..., 0], q[..., 2]), lambda q: 0.45 - np.abs(q[..., 1]))(p)
	# Protections : arceaux, bas de caisse, tout le bas du pare-chocs arrière ; devant, elles montent autour des projecteurs.
	horn = c.shape("wrap", [("f", 0.56, 0.6), ("f", 0.6, 0.765), ("s", 1.8, 0.79), ("s", 1.55, 0.76), ("s", 1.56, 0.3), ("s", 1.8, 0.3), ("f", 0.77, 0.3), ("f", 0.75, 0.52)], 0.03)
	tail = c.shape("wraprear", [("f", 0.02, 0.62), ("f", 0.46, 0.62), ("f", 0.6, 0.76), ("s", -1.9, 0.83), ("s", -1.62, 0.78), ("s", -1.62, 0.2), ("f", 0.02, 0.1)], 0.03)
	glass_ = side([(0.98, 1.0, .02), (0.28, 1.45, .1), (-0.35, 1.5, .4), (-1.05, 1.475, .15), (-1.42, 1.2, .06), (-1.36, 1.075, .05), (-0.6, 1.035, .1)])
	c.tones = [("gloss", both(glass_, SIDE)), ("clad", union(clad, horn, tail, lambda p: np.maximum(p[..., 0] + 1.62, p[..., 2] - 0.62)))]
	c.set_door([(0.86, 0.4, .05), (0.93, 0.96, .08), (0.33, 1.435, .1), (-0.16, 1.49, .04), (-0.19, 0.4, .05)])
	c.set_hood([(2.02, 0, .01), (1.96, 0.5, .16), (1.7, 0.74, .1), (1.14, 0.76, .06), (1.05, 0, .01)], 0.875)
	c.window(side([(0.83, 1.055, .03), (0.29, 1.405, .1), (-0.1, 1.445, .03), (-0.11, 1.075, .03)]), SIDE, "gloss", 0.006, door=True)
	c.window(side([(-0.22, 1.08, .03), (-0.21, 1.448, .03), (-0.9, 1.425, .06), (-0.98, 1.115, .04)]), SIDE, "gloss", 0.006)
	c.window(side([(-1.06, 1.125, .03), (-1.0, 1.4, .04), (-1.12, 1.375, .05), (-1.3, 1.17, .04)]), SIDE, "gloss", 0.006)
	c.window(front([(0.55, 1.46, .1), (0.74, 1.075, .07)]), fore(0.3), "gloss", 0.01)
	c.window(front([(0.49, 1.395, .05), (0.69, 1.12, .07)]), aft(-1.6), "gloss", 0.012, part="boot")
	c.groove(side([(0.0, 0.42, .04), (0.0, 1.485, .04), (-0.98, 1.465, .1), (-1.06, 1.05, .1), (-0.94, 0.8, .15), (-0.92, 0.42, .06)]), SIDE)
	c.set_boot(front([(0.55, 1.43, .05), (0.745, 1.1, .06), (0.7, 0.9, .06), (0.56, 0.665, .06)]), aft(-1.68))
	# Face : fentes de jour, calandre à alvéoles, projecteurs triples, sabot argenté.
	c.inlay("gloss", c.shape("wrap", [("f", 0.4, 0.812), ("f", 0.62, 0.838), ("s", 1.72, 0.925), ("s", 1.76, 0.875), ("f", 0.66, 0.793), ("f", 0.44, 0.78)], 0.012), 0.004, 0.006)
	c.inlay("light_front", c.shape("wrap", [("f", 0.415, 0.806), ("f", 0.62, 0.828), ("s", 1.76, 0.91), ("s", 1.78, 0.888), ("f", 0.66, 0.803), ("f", 0.44, 0.787)], 0.008), 0.014, 0.007)
	c.inlay("honeycomb", c.shape("front", [(0.5, 0.765, .03), (0.565, 0.7, .03), (0.47, 0.5, .05)], half=True), -0.028, 0.02, "gloss", 160, rim="gloss", rim_r=0.009)
	skid = c.shape("front", [(0.5, 0.455, .03), (0.7, 0.47, .03), (0.74, 0.42, .03), (0.62, 0.235, .05), (0.0, 0.228, .01)], half=True)
	hole = c.shape("front", [(0.52, 0.415, .03), (0.46, 0.285, .04)], half=True)
	c.inlay("silver", skid, 0.018, 0.012, None, 260, minus=hole, part="bumper_0")
	c.inlay("mesh", hole, -0.02, 0.014, "gloss", 120)
	lamp = c.shape("wrap", [("f", 0.62, 0.62), ("f", 0.66, 0.735), ("s", 1.84, 0.75), ("s", 1.8, 0.7), ("s", 1.86, 0.63)], 0.03)
	c.inlay("gloss", lamp, 0.02, 0.012, "alloy", 160)
	for a, w in ((0.665, 0.034), (0.742, 0.032), (0.805, 0.024)):
		c.patch("light_front", a, 0.68, w, 0.034, 1, 4, 0.022, 0.012, seg=14)
	c.inlay("trim", c.shape("wrap", [("f", 0.79, 0.36), ("f", 0.8, 0.52), ("s", 1.9, 0.54), ("s", 1.86, 0.38)], 0.02), -0.03, 0.012, "gloss", 60)
	c.ends(0, 0.36, 0.485)
	c.badge("haneul", 0.845, 1, 0.052)
	# Dos : feux effilés en haut, bloc bas dans la protection, encadrement argenté.
	c.inlay("light_rear", c.shape("wraprear", [("f", 0.33, 0.955), ("f", 0.5, 1.0), ("s", -1.76, 1.045), ("s", -1.8, 0.965), ("f", 0.74, 0.9), ("f", 0.5, 0.915)], 0.015), 0.018, 0.012, None, 170, rim="gloss", rim_r=0.006)
	c.line("light_turn", "wraprear", [("f", 0.5, 0.955), ("f", 0.7, 0.963), ("s", -1.86, 0.985)], 0.005, 0.02)
	low_ = c.shape("wraprear", [("f", 0.5, 0.575), ("f", 0.6, 0.735), ("s", -1.9, 0.78), ("s", -1.84, 0.6), ("f", 0.8, 0.555)], 0.025)
	c.inlay("light_rear", low_, 0.016, 0.01, None, 150, rim="gloss", rim_r=0.006)
	c.inlay("light_front", c.shape("wraprear", [("f", 0.585, 0.605), ("f", 0.63, 0.7), ("f", 0.78, 0.715), ("f", 0.78, 0.6)], 0.02), 0.026, 0.01, None, 90)
	frame = c.shape("rear", [(0.52, 0.515, .05), (0.67, 0.45, .05), (0.62, 0.285, .04), (0.0, 0.275, .01)], half=True)
	inner = c.shape("rear", [(0.5, 0.45, .05), (0.55, 0.405, .03), (0.46, 0.345, .04)], half=True)
	c.inlay("silver", frame, 0.026, 0.014, None, 280, minus=inner, part="bumper_1")
	c.inlay("slats", inner, 0.004, 0.01, "trim", 120, part="bumper_1")
	c.ends(1, 0.38, 0.775)
	c.badge("haneul", 0.965, -1, 0.05, part="boot")
	c.line("clad", "rear", [(-0.3, 0.855), (0.3, 0.855)], 0.014, 0.004, "boot", one=False)
	# Montant arrière noir à nervures, béquet, barres de toit, aileron d'antenne, baguettes de bas de porte.
	c.inlay("clad", c.shape("side", [(-1.5, 1.44, .03), (-1.66, 1.4, .03), (-1.84, 1.1, .03), (-1.78, 1.07, .03), (-1.62, 1.12, .06)], 0.02), 0.012, 0.01, None, 90)
	c.add("light_rear", slim((-1.775, 0, 1.415), (0.012, 0.16, 0.009), 0.008, 40), part="boot")
	x = np.linspace(0.24, -1.42, 11)
	rail = c.at_top(x, np.full_like(x, 0.545)) + V(0, 0.0, 0.05)
	rail[0, 2] -= 0.055
	rail[-1, 2] -= 0.055
	c.pair("gunmetal", tube(rail, 0.021, 6))
	c.antenna(-1.3)
	c.band("silver", -0.9, 0.86, lambda x: 0.385 + 0.0 * x, lambda x: 0.415 + 0.012 * x, 0.024)
	c.handle(0.0 - 0.06, 0.915, "door", w=0.075, mat="paint")
	c.handle(-0.86, 0.955, w=0.075, mat="paint")
	c.mirror_(0.74, 1.06, size=(0.065, 0.095, 0.06))
	c.wipers(1.0, 1.1, (0.5, -0.04), 0.5)
	c.dash(0.86, 1.05, 0.38, d=0.2)
	c.seats(-0.04, 0.5, 0.345, -0.82, 0.5, w=0.25)
	c.bar_x = -0.25
	return c.skin(floor_z=0.34)


def k3():
	"""La compacte allemande : grande calandre à six côtés, regard en biseau, arêtes tendues et ailes musclées."""
	c = Modern("car_k3", 4.352, 1.816, (1.3, -1.335), 0.328, 0.785, "k3", 0.035, 0.17)
	low = side([(2.0, 0.165, .04), (2.12, 0.24, .05), (2.165, 0.42, .08), (2.155, 0.66, .1), (2.07, 0.795, .08), (1.75, 0.875, .25), (1.0, 0.985, .25), (-1.6, 1.035, .3), (-2.03, 0.985, .05),
		(-2.13, 0.79, .07), (-2.165, 0.45, .1), (-2.06, 0.22, .06), (0, 0.155, .05)])
	cab = side([(1.16, 0.92, .02), (0.36, 1.365, .3), (-0.35, 1.437, .8), (-1.15, 1.405, .5), (-1.74, 1.33, .02), (-1.79, 1.295, .02), (-2.05, 0.95, .05), (-1.7, .7, .02), (1.0, .7, .02)])
	belt = ridge([(-2.1, 0.9), (-1.3, 0.875), (0.0, 0.835), (1.3, 0.795), (2.1, 0.76)], 0.03, 0.1, 0.24, -2.2, 1.95, 0.3)
	rocker = ridge([(-1.3, 0.5), (-0.6, 0.41), (0.4, 0.35), (1.3, 0.33)], 0.024, 0.2, 0.12, -1.15, 1.1, 0.25)
	c.body = union(
		hull(low, 1.74, [(-2.17, .9), (-1.75, .97), (-0.6, .965), (1.0, .965), (1.7, .965), (2.17, .88)], [(0.16, .93), (0.34, .985), (0.6, 1.0), (0.84, .975), (0.97, .92), (1.05, .85)], 0.1,
			[belt, rocker, flare(1.3, .328, .363, .034, .3), flare(-1.335, .328, .363, .042, .3), scoop(-0.05, 0.62, .75, .14, -0.03)],
			(0.24, 0.12), 1.0, 0.03, [lambda x, y: 0.016 * np.clip((0.44 + 0.08 * (2.0 - x) - y) / 0.04, 0, 1) * (x > 0.8)]),
		hull(cab, 1.74, [(-2.05, .84), (-1.0, .915), (0.3, .92), (1.15, .89)], [(0.7, .98), (0.97, .94), (1.15, .865), (1.33, .765), (1.44, .7)], 0.12, (), (0.18, 0.1), 0.9, 0.035), k=0.03)
	for r in (belt, rocker):
		c.crease(r)
	c.cabin = (-1.85, 1.0)
	glass_ = side([(1.02, 0.935, .02), (0.32, 1.33, .12), (-0.35, 1.385, .5), (-1.05, 1.36, .2), (-1.53, 1.11, .05), (-1.4, 1.0, .05), (-0.4, 0.965, .1)])
	c.tones = [("gloss", both(glass_, SIDE)), ("gloss", both(side([(1.0, 0.1), (1.0, 0.205), (-1.0, 0.205), (-1.0, 0.1)], 0.01), SIDE))]
	c.set_door([(0.88, 0.27, .06), (0.95, 0.86, .08), (0.35, 1.325, .1), (-0.2, 1.375, .04), (-0.23, 0.27, .06)])
	c.set_hood([(2.02, 0, .01), (1.96, 0.42, .1), (1.82, 0.68, .08), (1.24, 0.74, .06), (1.14, 0, .01)], 0.79)
	c.window(side([(0.86, 0.985, .03), (0.31, 1.29, .1), (-0.14, 1.33, .03), (-0.15, 0.995, .03)]), SIDE, "gloss", 0.006, door=True)
	c.window(side([(-0.27, 1.0, .03), (-0.26, 1.333, .03), (-0.88, 1.315, .06), (-1.0, 1.03, .04)]), SIDE, "gloss", 0.006)
	c.window(side([(-1.08, 1.04, .03), (-0.99, 1.3, .04), (-1.14, 1.275, .04), (-1.42, 1.09, .04)]), SIDE, "gloss", 0.006)
	c.window(front([(0.53, 1.345, .1), (0.74, 0.985, .07)]), fore(0.3), "gloss", 0.01)
	c.window(front([(0.47, 1.295, .05), (0.66, 1.03, .07)]), aft(-1.6), "gloss", 0.012, part="boot")
	c.groove(side([(0.0, 0.29, .04), (0.0, 1.37, .04), (-0.96, 1.35, .1), (-1.08, 0.95, .1), (-0.94, 0.72, .15), (-0.9, 0.29, .06)]), SIDE)
	c.set_boot(front([(0.53, 1.325, .05), (0.72, 1.0, .06), (0.64, 0.82, .06), (0.56, 0.58, .06)]), aft(-1.68))
	# Calandre à six côtés, trois fines ouïes au-dessus, bouches d'air d'angle à lame.
	grille_ = c.shape("front", [(0.37, 0.715, .03), (0.5, 0.6, .04), (0.41, 0.315, .05)], half=True)
	c.inlay("honeycomb", grille_, -0.03, 0.022, "gloss", 160, rim="gloss", rim_r=0.014)
	for y in (0.0, 0.27):
		c.inlay("line", c.shape("front", [(y + 0.1, 0.752, .008), (y + 0.115, 0.735, .008), (y - 0.115, 0.735, .008), (y - 0.1, 0.752, .008)], half=False), 0.002, 0.004, None, 20)
	c.inlay("mesh", c.shape("wrap", [("f", 0.56, 0.27), ("f", 0.6, 0.4), ("f", 0.7, 0.475), ("s", 1.9, 0.52), ("s", 1.86, 0.29), ("f", 0.68, 0.235)], 0.03), -0.035, 0.018, "gloss", 90, rim="gloss", rim_r=0.007)
	c.line("paint", "wrap", [("f", 0.6, 0.285), ("f", 0.7, 0.35), ("s", 1.93, 0.4)], 0.013, 0.0)
	c.inlay("gloss", c.shape("front", [(0.46, 0.262, .02), (0.5, 0.205, .02)], half=True), 0.006, 0.01, None, 60, part="bumper_0")
	# Optiques en biseau : boîtier noir, filet de jour en haut, pavés lumineux en bas, un projecteur.
	c.inlay("gloss", c.shape("wrap", [("f", 0.515, 0.625), ("f", 0.545, 0.695), ("f", 0.68, 0.745), ("s", 1.72, 0.8), ("s", 1.76, 0.72), ("f", 0.72, 0.6), ("f", 0.6, 0.605)], 0.014), 0.007, 0.008, None, 120, rim="line", rim_r=0.004)
	c.line("light_front", "wrap", [("f", 0.56, 0.69), ("f", 0.68, 0.73), ("s", 1.76, 0.782)], 0.011, 0.012)
	for y in (0.56, 0.6, 0.64, 0.68):
		c.patch("light_front", y, 0.628 + (y - 0.56) * 0.05, 0.011, 0.018, 1, 5, 0.012, 0.006, seg=8)
	c.patch("light_front", 0.715, 0.683, 0.026, 0.022, 1, 5, 0.012, 0.01, seg=12)
	c.ends(0, 0.36, 0.45)
	c.badge("kessler", 0.625, 1, 0.068, lift=0.004)
	# Dos : feux en biseau sombres et leurs lames rouges, diffuseur, deux sorties.
	c.inlay("tail_dark", c.shape("wraprear", [("f", 0.4, 0.835), ("f", 0.43, 0.9), ("s", -1.8, 0.955), ("s", -1.84, 0.84), ("f", 0.74, 0.79), ("f", 0.5, 0.795)], 0.015), 0.014, 0.01, None, 130, rim="gloss", rim_r=0.005)
	c.line("light_rear", "wraprear", [("f", 0.44, 0.885), ("f", 0.68, 0.905), ("s", -1.84, 0.935)], 0.013, 0.012)
	for y in (0.48, 0.56, 0.64, 0.72):
		c.patch("light_rear", y, 0.835, 0.016, 0.028, -1, 5, 0.018, 0.008, tilt=-14, seg=8)
	diff = c.shape("rear", [(0.56, 0.385, .03), (0.66, 0.33, .03), (0.56, 0.215, .03)], half=True)
	c.inlay("slats", diff, 0.01, 0.014, "gloss", 130, part="bumper_1")
	c.inlay("silver", c.shape("rear", [(0.42, 0.345, .015), (0.6, 0.35, .015), (0.55, 0.265, .015), (0.45, 0.265, .015)]), 0.02, 0.01, None, 40, part="bumper_1")
	c.inlay("line", c.shape("rear", [(0.445, 0.33, .012), (0.575, 0.334, .012), (0.54, 0.28, .012), (0.46, 0.28, .012)]), 0.022, 0.004, None, 30, part="bumper_1")
	c.ends(1, 0.45, 0.68)
	c.badge("kessler", 0.905, -1, 0.05, part="boot")
	c.add("light_rear", slim((-1.785, 0, 1.306), (0.01, 0.16, 0.007), 0.006, 40), part="boot")
	c.antenna(-1.35, "paint")
	c.handle(-0.1, 0.855, "door", w=0.08, mat="paint")
	c.handle(-0.86, 0.88, w=0.08, mat="paint")
	c.mirror_(0.72, 0.98, size=(0.06, 0.095, 0.05), mat="gloss")
	c.wipers(1.0, 1.01, (0.5, -0.04), 0.5)
	c.dash(0.86, 0.97, 0.38, d=0.2)
	c.seats(0.0, 0.44, 0.38, -0.8, 0.5, w=0.25)
	c.bar_x = -0.25
	return c.skin(floor_z=0.26)


def thalie():
	"""La citadine que tout le monde a : regard en crochet qui descend dans le bouclier, grand emblème, hanches rondes."""
	c = Modern("car_thalie", 4.05, 1.79, (1.19, -1.39), 0.315, 0.77, "thalie", 0.035, 0.18)
	low = side([(1.88, 0.18, .04), (1.98, 0.26, .05), (2.012, 0.45, .1), (1.995, 0.68, .1), (1.92, 0.805, .09), (1.6, 0.9, .25), (0.95, 1.005, .2), (-1.45, 1.06, .3), (-1.91, 1.01, .05),
		(-2.005, 0.8, .1), (-2.025, 0.47, .1), (-1.94, 0.23, .06), (0, 0.17, .05)])
	cab = side([(1.1, 0.94, .02), (0.36, 1.37, .28), (-0.3, 1.44, .8), (-1.05, 1.4, .5), (-1.58, 1.325, .03), (-1.64, 1.29, .02), (-1.93, 0.97, .05), (-1.6, .7, .02), (1.0, .7, .02)])
	belt = ridge([(-2.0, 0.97), (-1.2, 0.96), (-0.6, 0.915), (0.4, 0.88), (1.6, 0.84)], 0.022, 0.12, 0.22, -2.1, 1.5)
	blade = ridge([(-1.0, 0.47), (0.0, 0.41), (1.0, 0.36)], 0.022, 0.13, 0.1, -1.05, 0.95, 0.2)
	c.body = union(
		hull(low, 1.7, [(-2.02, .9), (-1.6, .98), (-0.6, .97), (1.0, .97), (1.6, .965), (2.0, .87)], [(0.17, .93), (0.35, .985), (0.62, 1.0), (0.88, .98), (1.0, .93), (1.08, .86)], 0.12,
			[belt, blade, flare(1.19, .315, .35, .03, .3), flare(-1.39, .315, .35, .048, .42), scoop(-0.05, 0.6, .6, .12, -0.022)],
			(0.24, 0.16), 1.0, 0.03, [lambda x, y: 0.018 * np.clip((0.36 + 0.1 * (1.9 - x) - y) / 0.05, 0, 1) * (x > 0.75)]),
		hull(cab, 1.7, [(-1.93, .82), (-1.0, .91), (0.3, .92), (1.1, .89)], [(0.7, .98), (1.0, .945), (1.15, .875), (1.33, .77), (1.45, .69)], 0.13, (), (0.17, 0.12), 0.9, 0.035), k=0.035)
	for r in (belt, blade):
		c.crease(r)
	c.cabin = (-1.75, 1.0)
	glass_ = side([(0.98, 0.945, .02), (0.31, 1.335, .12), (-0.3, 1.39, .5), (-0.98, 1.355, .2), (-1.32, 1.15, .06), (-1.28, 1.03, .05), (-0.4, 0.985, .1)])
	c.tones = [("gloss", both(glass_, SIDE))]
	c.set_door([(0.84, 0.28, .06), (0.9, 0.88, .08), (0.34, 1.33, .1), (-0.22, 1.38, .04), (-0.25, 0.28, .06)])
	c.set_hood([(1.85, 0, .01), (1.8, 0.4, .12), (1.64, 0.64, .1), (1.18, 0.73, .06), (1.09, 0, .01)], 0.79)
	c.window(side([(0.82, 1.0, .03), (0.3, 1.295, .1), (-0.16, 1.335, .03), (-0.17, 1.015, .03)]), SIDE, "gloss", 0.006, door=True)
	c.window(side([(-0.29, 1.02, .03), (-0.28, 1.338, .03), (-0.86, 1.31, .07), (-1.1, 1.17, .05), (-1.06, 1.055, .04)]), SIDE, "gloss", 0.006)
	c.window(front([(0.53, 1.35, .1), (0.73, 1.0, .07)]), fore(0.3), "gloss", 0.01)
	c.window(front([(0.46, 1.285, .06), (0.6, 1.06, .09)]), aft(-1.5), "gloss", 0.012, part="boot")
	c.groove(side([(0.0, 0.3, .04), (0.0, 1.375, .04), (-0.95, 1.345, .1), (-1.14, 1.0, .1), (-0.98, 0.74, .15), (-0.94, 0.3, .06)]), SIDE)
	c.set_boot(front([(0.52, 1.32, .05), (0.68, 1.03, .06), (0.62, 0.86, .06), (0.55, 0.56, .06)]), aft(-1.55))
	# Calandre étroite qui relie les phares, grand emblème posé dessus ; prise d'air basse.
	c.inlay("studs", c.shape("front", [(0.5, 0.69, .02), (0.51, 0.64, .03), (0.4, 0.51, .05)], half=True), -0.014, 0.014, "gloss", 130)
	c.line("chrome", "front", [(-0.4, 0.507), (-0.2, 0.5), (0.2, 0.5), (0.4, 0.507)], 0.01, 0.004, one=False)
	c.inlay("slats", c.shape("front", [(0.53, 0.375, .04), (0.45, 0.235, .04)], half=True), -0.024, 0.018, "trim", 110)
	c.badge("rivoire", 0.615, 1, 0.088, lift=0.012)
	# Optiques et leur crochet de lumière.
	c.inlay("gloss", c.shape("wrap", [("f", 0.5, 0.635), ("f", 0.52, 0.7), ("f", 0.66, 0.765), ("s", 1.55, 0.835), ("s", 1.6, 0.745), ("f", 0.74, 0.625), ("f", 0.6, 0.605)], 0.02), 0.007, 0.008, None, 120, rim="line", rim_r=0.004)
	c.line("light_front", "wrap", [("s", 1.66, 0.76), ("f", 0.74, 0.65), ("f", 0.6, 0.625), ("f", 0.555, 0.595), ("f", 0.55, 0.51), ("f", 0.6, 0.46), ("f", 0.72, 0.455)], 0.015, 0.008)
	c.patch("light_front", 0.61, 0.69, 0.036, 0.022, 1, 4, 0.012, 0.01, seg=12)
	c.patch("light_front", 0.71, 0.715, 0.036, 0.022, 1, 4, 0.012, 0.01, seg=12)
	c.inlay("trim", c.shape("wrap", [("f", 0.62, 0.3), ("f", 0.6, 0.41), ("f", 0.74, 0.42), ("s", 1.72, 0.44), ("s", 1.76, 0.33)], 0.025), -0.02, 0.014, None, 60)
	c.ends(0, 0.34, 0.415)
	# Dos : feux en crochet, trait chromé jusqu'à l'emblème.
	c.inlay("light_rear", c.shape("wraprear", [("f", 0.44, 0.84), ("f", 0.46, 0.93), ("s", -1.6, 0.99), ("s", -1.64, 0.84), ("f", 0.7, 0.76), ("f", 0.55, 0.78)], 0.03), 0.016, 0.012, None, 130, rim="gloss", rim_r=0.005)
	c.inlay("tail_dark", c.shape("wraprear", [("f", 0.56, 0.83), ("f", 0.56, 0.885), ("s", -1.7, 0.94), ("s", -1.72, 0.86), ("f", 0.7, 0.805)], 0.02), 0.02, 0.006, None, 70)
	c.line("chrome", "rear", [(0.12, 0.875), (0.43, 0.88)], 0.007, 0.004, "boot")
	c.badge("rivoire", 0.875, -1, 0.075, part="boot", lift=0.01)
	c.inlay("clad", c.shape("rear", [(0.6, 0.36, .04), (0.66, 0.3, .03), (0.54, 0.215, .03)], half=True), 0.008, 0.012, None, 90, part="bumper_1")
	c.pair("light_rear", slim((float(c.at_end(0.62, 0.42, -1)[0]) - 0.004, 0.62, 0.42), (0.008, 0.055, 0.014), 0.007, 30), part="bumper_1")
	c.ends(1, 0.42, 0.655)
	c.add("light_rear", slim((-1.632, 0, 1.302), (0.01, 0.13, 0.007), 0.006, 40), part="boot")
	c.line("chrome", "side", [(-0.86, 0.485), (0.0, 0.43), (0.76, 0.385)], 0.008, 0.002)
	c.antenna(-1.3)
	c.handle(-0.12, 0.9, "door", w=0.075, mat="paint")
	c.handle(-1.0, 1.105, w=0.045, mat="trim")
	c.mirror_(0.7, 1.0, size=(0.06, 0.09, 0.055), mat="gloss")
	c.wipers(0.95, 1.02, (0.5, -0.04), 0.48)
	c.dash(0.84, 0.98, 0.37, d=0.19)
	c.seats(-0.05, 0.425, 0.345, -0.83, 0.5, w=0.25)
	c.bar_x = -0.25
	return c.skin(floor_z=0.27)


def b802():
	"""La citadine griffue : trois traits de lumière sous des phares fins, calandre à facettes, bandeau noir au dos."""
	c = Modern("car_b802", 4.055, 1.765, (1.2, -1.34), 0.315, 0.765, "b802", 0.035, 0.18)
	low = side([(1.88, 0.18, .04), (1.99, 0.26, .05), (2.025, 0.46, .1), (2.01, 0.7, .08), (1.95, 0.825, .07), (1.6, 0.915, .3), (0.85, 1.0, .2), (-1.4, 1.03, .3), (-1.9, 0.985, .04),
		(-1.98, 0.8, .06), (-2.025, 0.46, .1), (-1.95, 0.23, .06), (0, 0.17, .05)])
	cab = side([(1.0, 0.94, .02), (0.28, 1.36, .28), (-0.35, 1.43, .8), (-1.1, 1.385, .5), (-1.6, 1.305, .03), (-1.66, 1.27, .02), (-1.9, 0.96, .04), (-1.6, .7, .02), (0.9, .7, .02)])
	belt = ridge([(-2.0, 0.93), (-1.2, 0.915), (-0.4, 0.87), (0.8, 0.85), (1.9, 0.79)], 0.026, 0.1, 0.2, -2.1, 1.75)
	hip = ridge([(-1.9, 0.56), (-0.9, 0.5), (0.0, 0.42), (1.0, 0.37)], 0.02, 0.2, 0.12, -1.0, 0.95, 0.25)
	c.body = union(
		hull(low, 1.67, [(-2.02, .92), (-1.6, .985), (-0.6, .97), (1.0, .97), (1.6, .97), (2.02, .89)], [(0.17, .93), (0.35, .985), (0.62, 1.0), (0.86, .98), (0.98, .93), (1.06, .86)], 0.1,
			[belt, hip, flare(1.2, .315, .35, .032, .28), flare(-1.34, .315, .35, .046, .36), scoop(-0.05, 0.64, .6, .12, -0.024)],
			(0.2, 0.12), 1.0, 0.03, [lambda x, y: 0.02 * np.clip((0.4 + 0.12 * (1.9 - x) - y) / 0.04, 0, 1) * (x > 0.7)]),
		hull(cab, 1.67, [(-1.9, .84), (-1.0, .915), (0.3, .925), (1.0, .9)], [(0.7, .98), (0.98, .945), (1.15, .87), (1.32, .77), (1.44, .7)], 0.12, (), (0.16, 0.1), 0.9, 0.035), k=0.03)
	for r in (belt, hip):
		c.crease(r)
	c.cabin = (-1.75, 0.95)
	glass_ = side([(0.88, 0.94, .02), (0.24, 1.325, .12), (-0.35, 1.385, .5), (-1.0, 1.345, .2), (-1.42, 1.08, .05), (-1.3, 0.99, .05), (-0.4, 0.96, .1)])
	arches = around(c, 0.036, 0.205)
	roof_ = lambda p: np.maximum(1.335 - p[..., 2], p[..., 0] - 0.36)
	c.tones = [("gloss", roof_), ("gloss", union(both(glass_, SIDE), both(lambda p: arches(p[..., 0], p[..., 2]), lambda p: 0.5 - np.abs(p[..., 1]))))]
	c.set_door([(0.8, 0.28, .06), (0.86, 0.87, .08), (0.27, 1.32, .1), (-0.26, 1.375, .04), (-0.29, 0.28, .06)])
	c.set_hood([(1.88, 0, .01), (1.84, 0.46, .1), (1.74, 0.66, .08), (1.1, 0.72, .06), (1.0, 0, .01)], 0.815)
	c.window(side([(0.74, 0.985, .03), (0.23, 1.285, .1), (-0.2, 1.325, .03), (-0.21, 0.995, .03)]), SIDE, "gloss", 0.006, door=True)
	c.window(side([(-0.33, 1.0, .03), (-0.32, 1.328, .03), (-0.88, 1.3, .06), (-1.04, 1.025, .04)]), SIDE, "gloss", 0.006)
	c.window(front([(0.52, 1.34, .1), (0.71, 0.99, .07)]), fore(0.25), "gloss", 0.01)
	c.window(front([(0.45, 1.27, .05), (0.62, 1.02, .07)]), aft(-1.5), "gloss", 0.012, part="boot")
	c.groove(side([(0.0, 0.3, .04), (0.0, 1.37, .04), (-0.96, 1.335, .1), (-1.1, 0.95, .1), (-0.95, 0.72, .15), (-0.92, 0.3, .06)]), SIDE)
	c.inlay("silver", c.shape("side", [(-1.12, 1.055, .02), (-1.0, 1.25, .03), (-1.33, 1.055, .03)], 0.02), 0.006, 0.008, None, 40)
	c.set_boot(front([(0.51, 1.305, .05), (0.67, 1.0, .06), (0.63, 0.84, .06), (0.56, 0.56, .06)]), aft(-1.55))
	# Calandre à facettes dont les pointes prennent la teinte de la carrosserie sur les bords.
	c.inlay("studs", c.shape("front", [(0.5, 0.685, .03), (0.55, 0.52, .05), (0.5, 0.3, .05)], half=True), -0.012, 0.016, "gloss", 170)
	for i, z in enumerate((0.36, 0.42, 0.48, 0.54, 0.6)):
		for k in range(3):
			y = 0.5 - 0.055 * k + 0.012 * (1 if z > 0.45 else 0)
			c.patch("paint", y, z + 0.012 * k, 0.026 - 0.006 * k, 0.012 - 0.002 * k, 1, 1.4, 0.002, 0.012, seg=8)
	c.inlay("slats", c.shape("front", [(0.55, 0.27, .02), (0.5, 0.205, .02)], half=True), 0.004, 0.01, "trim", 60, part="bumper_0")
	c.badge("belfort", 0.585, 1, 0.062, lift=0.012)
	# Phares fins, trois griffes dessous.
	c.inlay("gloss", c.shape("wrap", [("f", 0.51, 0.675), ("f", 0.54, 0.735), ("f", 0.7, 0.775), ("s", 1.6, 0.825), ("s", 1.68, 0.74), ("f", 0.74, 0.655)], 0.016), 0.007, 0.008, None, 110, rim="line", rim_r=0.004)
	for y in (0.6, 0.67, 0.74):
		c.patch("light_front", y, 0.71 + (y - 0.6) * 0.16, 0.022, 0.02, 1, 4, 0.012, 0.008, seg=10)
	for i, (y0, y1, z1) in enumerate(((0.605, 0.625, 0.375), (0.672, 0.7, 0.4), (0.735, 0.772, 0.43))):
		c.line("light_front", "wrap", [("f", y0, 0.645), ("f", y1, z1)], 0.0125, 0.006)
	c.ends(0, 0.32, 0.4)
	# Dos : bandeau noir sur toute la largeur, trois griffes rouges de chaque côté.
	band = c.shape("wraprear", [("f", 0.0, 0.79), ("f", 0.0, 0.915), ("f", 0.5, 0.925), ("s", -1.62, 0.955), ("s", -1.66, 0.82), ("f", 0.66, 0.785)], 0.02)
	c.inlay("gloss", band, 0.006, 0.008, None, 150)
	for y in (0.5, 0.59, 0.68):
		c.line("light_rear", "wraprear", [("f", y + 0.025, 0.905), ("f", y - 0.012, 0.815)], 0.016, 0.012)
	c.line("light_rear", "wraprear", [("s", -1.72, 0.94), ("s", -1.75, 0.835)], 0.016, 0.012)
	c.badge("belfort", 0.853, -1, 0.045, lift=0.012)
	c.inlay("gloss", c.shape("rear", [(0.58, 0.4, .05), (0.68, 0.32, .03), (0.56, 0.215, .03)], half=True), 0.008, 0.012, None, 90, part="bumper_1")
	c.tail_pipe(0.46, 0.27, 0.055, 0.026)
	c.ends(1, 0.42, 0.655)
	c.add("light_rear", slim((-1.655, 0, 1.283), (0.01, 0.13, 0.007), 0.006, 40), part="boot")
	c.antenna(-1.3)
	c.handle(-0.15, 0.885, "door", w=0.075, mat="paint")
	c.handle(-0.88, 0.905, w=0.075, mat="paint")
	c.mirror_(0.64, 0.985, size=(0.06, 0.09, 0.052), mat="gloss")
	c.wipers(0.88, 1.01, (0.5, -0.04), 0.48)
	c.dash(0.78, 0.97, 0.37, d=0.18)
	c.seats(-0.11, 0.4, 0.325, -0.87, 0.5, w=0.25)
	c.bar_x = -0.3
	return c.skin(floor_z=0.27)


def baroud():
	"""Le baroudeur pas cher : tout en pans carrés, protections épaisses, bandeau de calandre et phares en Y."""
	c = Modern("car_baroud", 4.343, 1.813, (1.33, -1.327), 0.35, 0.785, "baroud", 0.05, 0.27)
	low = side([(2.0, 0.265, .05), (2.12, 0.36, .05), (2.155, 0.58, .06), (2.145, 0.93, .05), (2.08, 1.015, .05), (1.6, 1.065, .15), (0.95, 1.11, .15), (-1.6, 1.15, .3), (-2.05, 1.13, .04),
		(-2.12, 0.95, .05), (-2.16, 0.55, .06), (-2.05, 0.32, .06), (0, 0.255, .05)])
	cab = side([(1.08, 1.05, .02), (0.5, 1.535, .16), (-0.2, 1.612, .8), (-1.3, 1.59, .4), (-1.85, 1.54, .03), (-1.9, 1.49, .02), (-2.09, 1.08, .04), (-1.7, .8, .02), (1.0, .8, .02)])
	belt = ridge([(-2.1, 1.03), (0.0, 1.0), (2.1, 0.965)], 0.016, 0.1, 0.2, -2.2, 2.2, 0.2)
	c.body = union(
		hull(low, 1.7, [(-2.16, .95), (-1.7, .99), (-0.6, .985), (1.0, .985), (1.7, .985), (2.16, .94)], [(0.26, .94), (0.45, .99), (0.7, 1.0), (0.98, .985), (1.1, .945), (1.16, .9)], 0.06,
			[belt, flare(-1.327, .35, .4, .024, .3), scoop(0.0, 0.76, .6, .12, -0.018)],
			(0.13, 0.08), 1.0, 0.025, [lambda x, y: 0.024 * np.clip((0.52 - y) / 0.035, 0, 1) * smooth(0.8, 1.0, x)], 3.0),
		hull(cab, 1.7, [(-2.09, .88), (-1.0, .94), (0.4, .945), (1.1, .92)], [(0.8, .985), (1.1, .955), (1.3, .895), (1.5, .81), (1.62, .75)], 0.1, (), (0.13, 0.08), 0.9, 0.03), k=0.025)
	c.crease(belt)
	c.cabin = (-1.9, 1.0)
	clad = lambda p: p[..., 2] - 0.504
	for ax in c.axles:
		c.flares("clad", ax, lambda u, w: np.maximum(np.maximum(u, w) - 0.485, (u + w) * 0.7071 - 0.505), 0.03)
	ends_ = lambda p: np.maximum(1.75 - np.abs(p[..., 0]), p[..., 2] - np.where(p[..., 0] > 0, 0.62, 0.55))
	glass_ = side([(1.0, 1.05, .02), (0.47, 1.5, .1), (-0.3, 1.555, .5), (-1.3, 1.535, .1), (-1.72, 1.3, .06), (-1.62, 1.16, .05), (-0.6, 1.105, .1)])
	c.tones = [("gloss", both(glass_, SIDE)), ("clad", union(clad, ends_))]
	c.set_door([(0.86, 0.5, .05), (0.92, 1.0, .06), (0.46, 1.49, .09), (-0.18, 1.545, .04), (-0.2, 0.5, .05)])
	c.set_hood([(2.0, 0, .01), (1.97, 0.6, .08), (1.88, 0.74, .06), (1.16, 0.77, .06), (1.08, 0, .01)], 0.985)
	c.window(side([(0.84, 1.13, .03), (0.44, 1.455, .08), (-0.12, 1.5, .03), (-0.12, 1.145, .03)]), SIDE, "gloss", 0.006, door=True)
	c.window(side([(-0.24, 1.15, .03), (-0.24, 1.503, .03), (-0.96, 1.49, .05), (-1.05, 1.18, .04)]), SIDE, "gloss", 0.006)
	c.window(front([(0.57, 1.515, .08), (0.75, 1.12, .06)]), fore(0.4), "gloss", 0.01)
	c.window(front([(0.52, 1.49, .05), (0.67, 1.19, .06)]), aft(-1.75), "gloss", 0.012, part="boot")
	c.groove(side([(0.0, 0.52, .04), (0.0, 1.54, .04), (-1.06, 1.52, .08), (-1.14, 1.1, .1), (-0.93, 0.85, .1), (-0.93, 0.52, .06)]), SIDE)
	c.set_boot(front([(0.57, 1.53, .05), (0.73, 1.16, .05), (0.7, 0.9, .05), (0.62, 0.68, .05)]), aft(-1.8))
	# Un bandeau noir d'un bord à l'autre : maille en chevrons gris, emblème au milieu, Y couchés dans les phares.
	band = c.shape("wrap", [("f", 0.0, 0.745), ("f", 0.0, 0.905), ("f", 0.6, 0.915), ("s", 1.92, 0.93), ("s", 1.92, 0.8), ("f", 0.78, 0.735)], 0.025)
	c.inlay("gloss", band, -0.01, 0.012, "gloss", 170, rim="line", rim_r=0.005)
	for y in (0.17, 0.3, 0.43):
		c.line("gunmetal", "front", [(y - 0.05, 0.825), (y + 0.02, 0.825), (y + 0.06, 0.875)], 0.01, -0.004)
		c.line("gunmetal", "front", [(y + 0.02, 0.825), (y + 0.06, 0.775)], 0.01, -0.004)
	for o in (0.0, 0.135):
		c.line("light_front", "wrap", [("f", 0.53 + o, 0.828), ("f", 0.615 + o, 0.828), ("f", 0.665 + o, 0.885)], 0.0125, 0.002)
		c.line("light_front", "wrap", [("f", 0.615 + o, 0.828), ("f", 0.665 + o, 0.77)], 0.0125, 0.002)
	c.badge("dunav", 0.825, 1, 0.066, mat="silver", lift=0.004)
	c.inlay("slats", c.shape("front", [(0.5, 0.53, .03), (0.56, 0.47, .03), (0.48, 0.375, .03)], half=True), -0.02, 0.016, "trim", 90)
	c.inlay("silver", c.shape("front", [(0.42, 0.35, .02), (0.5, 0.325, .02), (0.44, 0.275, .02)], half=True), 0.014, 0.01, None, 60, part="bumper_0")
	for y in (0.67,):
		c.patch("light_front", y, 0.5, 0.045, 0.03, 1, 5, 0.004, 0.01, rim="gloss", rim_r=0.008, seg=12)
	c.ends(0, 0.42, 0.595)
	# Dos : feux en Y tournés vers l'intérieur, protection haute.
	c.inlay("gloss", c.shape("wraprear", [("f", 0.62, 0.84), ("f", 0.6, 0.94), ("f", 0.66, 1.07), ("s", -1.95, 1.1), ("s", -1.99, 0.8), ("f", 0.74, 0.78)], 0.025), 0.006, 0.01, None, 100)
	c.line("light_rear", "wraprear", [("f", 0.635, 0.93), ("f", 0.735, 0.93), ("s", -2.03, 1.06)], 0.022, 0.012)
	c.line("light_rear", "wraprear", [("f", 0.735, 0.93), ("s", -2.05, 0.82)], 0.022, 0.012)
	c.badge("dunav", 0.965, -1, 0.066, mat="silver", part="boot", lift=0.008)
	c.inlay("silver", c.shape("rear", [(0.4, 0.42, .02), (0.48, 0.385, .02), (0.42, 0.32, .02)], half=True), 0.014, 0.01, None, 60, part="bumper_1")
	c.ends(1, 0.44, 0.785)
	c.pair("light_rear", slim((float(c.at_end(0.66, 0.5, -1)[0]) - 0.004, 0.66, 0.5), (0.008, 0.06, 0.016), 0.007, 30), part="bumper_1")
	# Dérive noire derrière l'aile avant, poignée arrière cachée dans le montant, barres de toit.
	c.inlay("clad", c.shape("side", [(0.98, 0.9, .02), (0.98, 0.66, .02), (0.9, 0.6, .02), (0.93, 0.98, .02)], 0.012), 0.014, 0.01, None, 40)
	x = np.linspace(0.3, -1.6, 9)
	rail = c.at_top(x, np.full_like(x, 0.6)) + V(0, 0.0, 0.055)
	rail[0, 2] -= 0.06
	rail[-1, 2] -= 0.06
	c.pair("clad", tube(rail, 0.026, 6))
	c.add("light_rear", slim((-1.885, 0, 1.51), (0.01, 0.13, 0.008), 0.006, 40), part="boot")
	c.antenna(-1.55)
	c.handle(-0.08, 1.02, "door", w=0.075, mat="trim")
	c.handle(-1.12, 1.27, w=0.05, mat="trim")
	c.mirror_(0.74, 1.11, size=(0.055, 0.095, 0.07), mat="trim")
	c.wipers(1.0, 1.14, (0.52, -0.04), 0.46)
	c.dash(0.88, 1.09, 0.39, d=0.18)
	c.seats(0.02, 0.6, 0.39, -0.82, 0.52, w=0.25)
	c.bar_x = -0.25
	return c.skin(floor_z=0.38)


def valsette():
	"""La puce rieuse des années 90 : un seul volume, yeux en demi-lune, trois ouïes sur le capot."""
	c = Modern("car_valsette", 3.433, 1.63, (1.1, -1.247), 0.275, 0.7, "valsette", 0.035, 0.18)
	low = side([(1.58, 0.19, .05), (1.68, 0.28, .06), (1.712, 0.44, .1), (1.67, 0.62, .14), (1.5, 0.755, .25), (0.9, 0.93, .4), (-1.25, 0.99, .3), (-1.6, 0.96, .06), (-1.69, 0.72, .12),
		(-1.71, 0.42, .1), (-1.63, 0.22, .06), (0, 0.17, .05)])
	cab = side([(1.22, 0.8, .1), (0.14, 1.34, .4), (-0.4, 1.418, .7), (-1.05, 1.405, .4), (-1.45, 1.355, .08), (-1.65, 0.96, .08), (-1.4, .6, .02), (1.1, .6, .02)])
	c.body = union(
		hull(low, 1.6, [(-1.71, .88), (-1.3, .985), (-0.4, 1.0), (0.8, .995), (1.3, .95), (1.71, .82)], [(0.17, .93), (0.35, .99), (0.55, 1.0), (0.8, .975), (0.95, .93), (1.02, .88)], 0.17,
			[flare(1.1, .275, .31, .014, .2), flare(-1.247, .275, .31, .014, .2)], (0.2, 0.12), 0.9, 0.03),
		hull(cab, 1.6, [(-1.65, .85), (-0.8, .94), (0.2, .945), (1.2, .86)], [(0.6, .98), (0.92, .95), (1.1, .89), (1.28, .8), (1.42, .72)], 0.15, (), (0.18, 0.08), 0.9, 0.035), k=0.06)
	c.cabin = (-1.55, 1.0)
	# Boucliers gris, comme d'origine.
	shield = lambda p: np.maximum(np.maximum(p[..., 2] - np.where(p[..., 0] > 0, 0.45, 0.503), 0.18 - p[..., 2]), np.where(p[..., 0] > 0, 1.4 - p[..., 0], p[..., 0] + 1.545))
	c.tones = [("clad", shield)]
	c.set_door([(0.78, 0.25, .07), (0.86, 0.72, .1), (0.78, 0.92, .1), (0.17, 1.315, .1), (-0.36, 1.355, .05), (-0.39, 0.25, .07)])
	c.set_hood([(1.62, 0, .01), (1.58, 0.36, .15), (1.4, 0.6, .12), (0.98, 0.68, .08), (0.88, 0, .01)], 0.66)
	c.window(side([(0.76, 0.945, .04), (0.15, 1.275, .08), (-0.29, 1.31, .04), (-0.31, 0.955, .04)]), SIDE, "trim", 0.009, door=True)
	c.window(side([(-0.47, 0.96, .05), (-0.45, 1.312, .05), (-1.16, 1.295, .1), (-1.32, 0.99, .08)]), SIDE, "trim", 0.009)
	c.window(front([(0.54, 1.325, .11), (0.7, 0.885, .1)]), fore(0.1), "trim", 0.012)
	c.window(front([(0.5, 1.315, .08), (0.6, 0.99, .08)]), aft(-1.4), "trim", 0.012, part="boot")
	c.set_boot(front([(0.57, 1.355, .08), (0.68, 0.97, .06), (0.56, 0.86, .05), (0.54, 0.5, .05)]), aft(-1.4))
	# Yeux en demi-lune : paupière ronde au-dessus, bord droit dessous, clignotant à l'extérieur.
	moon = lambda y0, z0, r, k: [("f", y0 + np.cos(a) * r * 1.12, z0 + np.sin(a) * r * k) for a in np.linspace(0, np.pi, 9)]
	c.inlay("line", c.shape("wrap", moon(0.5, 0.535, 0.148, 0.98), 0.02), 0.004, 0.008, None, 60)
	c.inlay("light_front", c.shape("wrap", moon(0.5, 0.547, 0.128, 0.94), 0.02), 0.03, 0.03, None, 110)
	c.inlay("light_turn", c.shape("wrap", [("f", 0.675, 0.545), ("f", 0.655, 0.635), ("s", 1.4, 0.66), ("s", 1.44, 0.555)], 0.02), 0.012, 0.01, None, 50)
	# Trois ouïes d'un seul côté du capot, sourire dans le bouclier.
	for i in range(3):
		x = 1.2 - 0.075 * i
		c.add("line", tube(c.out(c.at_top(np.full(4, x), np.linspace(0.16, 0.36, 4)), 0.002), 0.013, 5), part="hood")
	c.inlay("line", c.shape("front", [(0.46, 0.365, .02), (0.36, 0.3, .03)], half=True), -0.014, 0.012, "clad", 60)
	c.badge("rivoire", 0.6, 1, 0.045, lift=0.006, mat="chrome")
	c.ends(0, 0.31, 0.405, 0.24)
	c.inlay("light_rear", c.shape("wraprear", [("f", 0.6, 0.575), ("f", 0.6, 0.85), ("f", 0.665, 0.885), ("s", -1.5, 0.87), ("s", -1.52, 0.565)], 0.035), 0.012, 0.012, None, 80, rim="line", rim_r=0.005)
	c.inlay("light_turn", c.shape("wraprear", [("f", 0.612, 0.745), ("f", 0.614, 0.82), ("s", -1.54, 0.825), ("s", -1.54, 0.745)], 0.015), 0.02, 0.008, None, 40)
	c.ends(1, 0.34, 0.6, 0.24)
	c.badge("rivoire", 0.86, -1, 0.034, y=0.0, part="boot")
	x = float(c.at_end(0.0, 1.02, -1)[0])
	c.add("trim", tube([(x - 0.02, 0.0, 1.0), (x + 0.0, 0.12, 1.06), (x + 0.045, 0.36, 1.13)], 0.009, 4), part="boot")
	# Toit ouvrant en toile, baguettes de portière, poignées rondes.
	c.tones.append(("canvas", both(top([(0.06, 0.47, .1), (-0.78, 0.47, .1), (-0.78, -0.47, .1), (0.06, -0.47, .1)]), lambda p: 1.25 - p[..., 2])))
	for i in range(3):
		x = -0.12 - 0.22 * i
		c.add("canvas", tube(c.out(c.at_top(np.full(7, x), np.linspace(-0.42, 0.42, 7)), 0.002), 0.012, 5))
	c.band("clad", -0.88, 0.76, 0.43, 0.49, 0.012)
	p = c.at_side(-0.27, 0.8)
	c.pair("trim", lathe([(0.05, -0.005), (0.048, 0.01), (0.03, 0.012), (0.026, 0.004), (0.004, 0.004)], 14, p, "y"), part="door")
	c.mirror_(0.62, 0.94, size=(0.05, 0.075, 0.055), mat="trim")
	c.wipers(1.0, 0.92, (0.4, -0.1), 0.5)
	c.dash(0.66, 0.9, 0.3, d=0.26)
	c.seats(-0.2, 0.37, 0.3, -0.92, 0.48, w=0.22)
	c.bar_x = -0.35
	return c.skin(floor_z=0.26)


def granit():
	"""Le 4×4 des beaux quartiers : une caisse au carré, clignotants posés sur les ailes, barreaux chromés, roue au dos."""
	c = Modern("car_granit", 4.62, 1.94, (1.55, -1.34), 0.41, 0.815, "granit", 0.05, 0.44)
	low = side([(2.17, 0.46, .04), (2.26, 0.52, .03), (2.265, 0.76, .03), (2.17, 0.8, .015), (2.165, 1.2, .04), (2.12, 1.235, .03), (1.0, 1.275, .06), (-2.05, 1.28, .03), (-2.09, 1.2, .03),
		(-2.1, 0.55, .05), (-2.0, 0.44, .05), (0, 0.42, .05)])
	cab = side([(1.02, 1.2, .02), (0.76, 1.87, .05), (0.6, 1.945, .06), (-0.6, 1.965, .8), (-2.0, 1.945, .05), (-2.06, 1.88, .04), (-2.09, 1.2, .03), (-1.8, .9, .02), (0.9, .9, .02)])
	c.body = union(
		hull(low, 1.76, [(-2.1, .985), (0.0, 1.0), (2.0, 1.0), (2.27, .985)], [(0.42, .97), (0.6, 1.0), (1.05, 1.0), (1.2, .985), (1.28, .965)], 0.035,
			[], (0.02, 0.01), 1.2, 0.0,
			[lambda x, y: 0.042 * np.clip((0.55 - y) / 0.03, 0, 1) * smooth(0.95, 1.1, x) + 0.02 * np.clip((y - 0.7) / 0.03, 0, 1) * smooth(0.95, 1.1, x)], 3.0),
		hull(cab, 1.76, [(-2.09, .965), (0.0, .975), (1.02, .96)], [(0.9, .99), (1.28, .97), (1.6, .925), (1.95, .865)], 0.05, (), (0.03, 0.01), 0.9, 0.02), k=0.012)
	for ax in c.axles:
		c.flares("paint", ax, lambda u, w: np.maximum(np.maximum(u, w) - 0.53, (u + w) * 0.7071 - 0.575), 0.085, 300, soft=0.02)
	c.cabin = (-2.0, 0.95)
	c.tones = [("clad", lambda p: p[..., 2] - 0.5)]
	c.set_door([(0.86, 0.56, .04), (0.88, 1.24, .03), (0.7, 1.84, .06), (-0.17, 1.86, .04), (-0.19, 0.56, .04)])
	c.set_hood([(2.06, 0, .01), (2.05, 0.63, .04), (1.12, 0.66, .04), (1.06, 0, .01)], 1.21)
	c.window(side([(0.79, 1.32, .03), (0.65, 1.79, .05), (-0.1, 1.805, .04), (-0.1, 1.32, .03)]), SIDE, "gloss", 0.01, door=True)
	c.window(side([(-0.26, 1.32, .03), (-0.26, 1.805, .04), (-1.02, 1.805, .04), (-1.02, 1.32, .03)]), SIDE, "gloss", 0.01)
	c.window(side([(-1.2, 1.33, .04), (-1.2, 1.8, .05), (-1.88, 1.795, .05), (-1.9, 1.33, .04)]), SIDE, "gloss", 0.01)
	c.window(front([(0.69, 1.845, .05), (0.76, 1.33, .04)]), fore(0.6), "gloss", 0.012)
	c.window(front([(0.62, 1.81, .05), (0.64, 1.42, .05)]), aft(-1.95), "gloss", 0.012)
	c.groove(side([(0.0, 0.58, .04), (0.0, 1.85, .04), (-1.08, 1.85, .05), (-1.08, 1.12, .05), (-0.86, 0.85, .05), (-0.8, 0.58, .04)]), SIDE)
	c.groove(front([(0.72, 1.87, .04), (0.76, 1.3, .04), (0.76, 0.72, .04)]), aft(-1.95))
	# Calandre à barreaux verticaux, grand emblème rond, phares ronds et leur anneau de jour.
	c.inlay("gloss", c.shape("front", [(0.43, 1.14, .04), (0.45, 0.86, .04)], half=True), 0.01, 0.014, "silver", 110)
	x = float(c.at_end(0.0, 1.0)[0]) + 0.02
	for y in np.linspace(-0.37, 0.37, 13):
		if abs(y) > 0.13:
			c.add("chrome", slim((x, y, 1.0), (0.012, 0.011, 0.125), 0.01, 30))
	c.badge("sterner", 1.0, 1, 0.115, lift=0.03)
	for _ in (0,):
		hx = float(c.at_end(0.65, 1.0)[0])
		c.lamp(hx + 0.012, 0.65, 1.0, 0.118, rim="gloss", rim_w=0.16, seg=24)
		c.pair("light_front", tube([(hx + 0.034, 0.65 + np.cos(a) * 0.112, 1.0 + np.sin(a) * 0.112) for a in np.linspace(0, 2 * np.pi, 20, endpoint=False)], 0.011, 5, True))
	for y in (0.67,):
		z = float(c.at_top(1.99, y)[2])
		c.pair("clad", slim((1.99, y, z + 0.012), (0.085, 0.05, 0.016), 0.012, 40, 0.012))
		c.pair("light_turn", slim((2.0, y, z + 0.034), (0.072, 0.04, 0.026), 0.02, 60, 0.02))
	# Bouclier : trois bouches, sabot argenté.
	c.inlay("mesh", c.shape("front", [(0.36, 0.725, .03), (0.36, 0.56, .03)], half=True), -0.02, 0.014, "gloss", 80, step=0.012)
	c.inlay("mesh", c.shape("front", [(0.46, 0.725, .03), (0.76, 0.725, .03), (0.76, 0.56, .03), (0.5, 0.56, .03)]), -0.02, 0.014, "gloss", 60, step=0.01)
	c.inlay("silver", c.shape("front", [(0.6, 0.545, .015), (0.56, 0.5, .015)], half=True), 0.012, 0.008, None, 50, part="bumper_0")
	c.ends(0, 0.64, 0.64)
	# Baguette de flanc à insert chromé, charnières apparentes, poignées à bouton, sorties d'échappement sous la portière.
	c.band("gloss", -1.98, 2.02, 0.955, 1.025, 0.014)
	c.band("silver", -1.96, 2.0, 0.98, 1.0, 0.021)
	for z in (0.75, 1.15):
		c.pair("trim", tube([c.at_side(0.875, z - 0.035) + V(0, 0.012, 0), c.at_side(0.875, z + 0.035) + V(0, 0.012, 0)], 0.015, 6))
		c.pair("trim", tube([c.at_side(-0.2, z - 0.035) + V(0, 0.012, 0), c.at_side(-0.2, z + 0.035) + V(0, 0.012, 0)], 0.013, 6))
	c.pair("clad", slim((0.1, 0.94, 0.47), (0.86, 0.075, 0.022), 0.018, 60, 0.02))
	for dx in (0.0, 0.13):
		c.pair("chrome", tube([(-0.62 - dx, 0.72, 0.43), (-0.64 - dx, 0.985, 0.43)], 0.042, 10))
	# Dos : grosse roue dans son étui, feux dans le bouclier.
	x = float(c.at_end(-0.06, 1.05, -1)[0])
	c.add("paint", lathe([(0.2, 0.0), (0.39, 0.0), (0.405, 0.03), (0.405, 0.17), (0.375, 0.215), (0.33, 0.225)], 28, (x, -0.06, 1.1), "x", -1))
	c.add("silver", lathe([(0.335, 0.215), (0.33, 0.235), (0.29, 0.238), (0.285, 0.228)], 28, (x, -0.06, 1.1), "x", -1))
	c.add("paint", lathe([(0.29, 0.226), (0.15, 0.24), (0.004, 0.243)], 28, (x, -0.06, 1.1), "x", -1))
	c.inlay("light_rear", c.shape("wraprear", [("f", 0.7, 0.66), ("f", 0.7, 0.78), ("s", -2.02, 0.78), ("s", -2.02, 0.66)], 0.012), 0.016, 0.01, None, 60, rim="gloss", rim_r=0.006, part="bumper_1")
	c.add("trim", slim((-2.13, 0, 0.6), (0.07, 0.9, 0.06), 0.03, 80, 0.012), part="bumper_1")
	c.ends(1, 0.6, 0.6)
	z = 0.6
	for mat, m in c.bits["bumper_1"]:
		if mat == "plate" or (mat == "trim" and abs(np.ptp(m.v[:, 1]) - 0.49) < 0.03):
			# (Posée sur la traverse du pare-chocs, pas dedans.)
			m.moved((-2.216 if mat == "plate" else -2.211) - float(m.v[:, 0].min()), 0, 0)
	c.add("light_rear", slim((-2.075, 0, 1.905), (0.01, 0.16, 0.012), 0.008, 40))
	c.handle(-0.05, 1.12, "door", mat="gloss", w=0.07)
	c.handle(-0.94, 1.12, mat="gloss", w=0.07)
	c.mirror_(0.76, 1.33, size=(0.055, 0.1, 0.09), mat="paint")
	c.wipers(1.0, 1.32, (0.52, -0.06), 0.5)
	c.dash(0.84, 1.3, 0.42, d=0.12)
	c.seats(0.0, 0.82, 0.42, -0.85, 0.54, w=0.26)
	c.bar_x = -0.25
	return c.skin(floor_z=0.55)


def burrasca():
	"""La supercar : un coin au ras du sol, yeux en Y, flancs percés, lames noires sur le moteur."""
	c = Modern("car_burrasca", 4.459, 1.95, (1.27, -1.35), 0.345, 0.81, "burrasca", 0.028, 0.11)
	low = side([(2.12, 0.105, .03), (2.215, 0.17, .03), (2.225, 0.3, .05), (2.1, 0.44, .12), (1.5, 0.66, .5), (0.95, 0.775, .3), (-0.6, 0.83, .4), (-1.4, 0.89, .4), (-2.08, 0.875, .03),
		(-2.17, 0.8, .03), (-2.16, 0.55, .06), (-2.06, 0.24, .06), (-1.9, 0.14, .05), (0, 0.1, .05)])
	cab = side([(1.42, 0.62, .1), (0.32, 1.115, .45), (-0.12, 1.16, .5), (-0.62, 1.1, .5), (-1.75, 0.885, .1), (-1.4, .5, .02), (1.1, .5, .02)])
	edge = ridge([(-2.2, 0.74), (-1.3, 0.72), (-0.5, 0.63), (0.4, 0.56), (1.3, 0.52), (2.2, 0.36)], 0.036, 0.16, 0.2, -2.3, 2.1, 0.3)
	c.body = union(
		hull(low, 1.84, [(-2.2, .95), (-1.5, 1.0), (-0.5, .965), (0.4, .945), (1.2, .97), (1.8, .95), (2.23, .84)], [(0.1, .92), (0.24, .98), (0.45, 1.0), (0.65, .965), (0.8, .885), (0.9, .79)], 0.1,
			[edge, flare(1.27, .345, .373, .03, .26), flare(-1.35, .345, .373, .04, .34), scoop(0.1, 0.4, .55, .1, -0.05)],
			(0.34, 0.08), 1.1, 0.05, [lambda x, y: -0.018 * np.clip((0.5 - y) / 0.05, 0, 1) * np.clip((x - 0.9) / 0.3, 0, 1), lambda x, y: 0.17 * smooth(0.46, 0.74, y) * np.exp(-((x - 1.3) / 0.36) ** 2)]),
		hull(cab, 1.84, [(-1.75, .55), (-0.9, .74), (0.1, .84), (1.3, .8)], [(0.5, .98), (0.8, .92), (0.95, .83), (1.08, .7), (1.17, .58)], 0.12, (), (0.2, 0.0), 0.9, 0.04), k=0.035)
	c.crease(edge)
	c.cabin = (-0.85, 1.1)
	glass_ = side([(1.02, 0.78, .03), (0.3, 1.07, .12), (-0.15, 1.115, .3), (-0.5, 1.07, .1), (-0.78, 0.92, .04), (-0.62, 0.83, .05)])
	sill_ = side([(0.92, 0.1), (0.92, 0.2, .02), (-0.95, 0.25, .02), (-0.95, 0.1)], 0.01)
	deck = top([(-0.62, 0.36, .04), (-0.78, 0.5, .05), (-1.72, 0.44, .06), (-1.8, 0.0, .01)])
	c.tones = [("gloss", union(both(glass_, SIDE), both(sill_, SIDE), both(deck, lambda p: 0.8 - p[..., 2])))]
	c.set_door([(0.95, 0.24, .06), (0.98, 0.62, .1), (0.32, 1.06, .1), (-0.3, 1.1, .06), (-0.52, 0.72, .06), (-0.4, 0.26, .06)])
	c.set_hood([(2.0, 0, .01), (1.88, 0.42, .12), (1.3, 0.56, .08), (1.24, 0, .01)], 0.4)
	c.window(side([(0.86, 0.815, .03), (0.29, 1.03, .1), (-0.24, 1.065, .04), (-0.4, 0.85, .04)]), SIDE, "gloss", 0.006, door=True)
	c.window(front([(0.45, 1.09, .09), (0.6, 0.83, .08)]), fore(0.3), "gloss", 0.01)
	# Nez : deux grandes bouches à pans, séparées par une lame ; phares en biseau et leur Y.
	c.inlay("mesh", c.shape("wrap", [("f", 0.22, 0.15), ("f", 0.3, 0.295), ("f", 0.66, 0.33), ("s", 1.93, 0.34), ("s", 1.9, 0.18), ("f", 0.66, 0.14)], 0.02), -0.04, 0.02, "gloss", 110, rim="gloss", rim_r=0.007)
	c.line("paint", "wrap", [("f", 0.5, 0.16), ("f", 0.6, 0.24), ("s", 1.93, 0.255)], 0.014, -0.004)
	c.inlay("gloss", c.shape("front", [(0.18, 0.225, .015), (0.24, 0.16, .015), (0.18, 0.13, .015)], half=True), 0.004, 0.008, None, 40)
	c.add("gloss", sculpt(both(box((2.02, 0, 0.115), (0.2, 0.86, 0.012), 0.008), lambda p: p[..., 0] - 2.24 + 0.33 * (p[..., 1] / 0.92) ** 2), (1.78, -0.9, 0.08), (2.28, 0.9, 0.15), 0.016, 110), part="bumper_0")
	c.inlay("gloss", c.shape("wrap", [("f", 0.54, 0.405), ("f", 0.56, 0.445), ("s", 1.64, 0.6), ("s", 1.58, 0.545), ("s", 1.76, 0.455), ("f", 0.76, 0.375)], 0.012), 0.004, 0.008, None, 120, rim="line", rim_r=0.004)
	c.line("light_front", "wrap", [("f", 0.585, 0.415), ("f", 0.7, 0.44), ("s", 1.67, 0.565)], 0.0125, 0.008)
	c.line("light_front", "wrap", [("f", 0.7, 0.44), ("s", 1.78, 0.45)], 0.0125, 0.008)
	c.badge("cinghiale", 0.36, 1, 0.045, mat="sun", lift=0.006)
	c.ends(0, 0.24, 0.2, 0.24)
	# Flancs : prise d'air derrière la portière, écope d'épaule.
	c.inlay("mesh", c.shape("side", [(-0.5, 0.62, .02), (-0.44, 0.33, .03), (-0.82, 0.38, .04), (-0.92, 0.55, .05), (-0.72, 0.68, .03)], 0.02), -0.05, 0.03, "gloss", 80, rim="gloss", rim_r=0.007)
	c.inlay("gloss", c.shape("side", [(-0.62, 0.8, .02), (-0.86, 0.87, .03), (-1.12, 0.83, .02), (-0.84, 0.75, .02)], 0.02), -0.02, 0.016, None, 40)
	# Capot moteur : cinq lames noires au-dessus du verre.
	for i in range(5):
		x = -0.82 - 0.2 * i
		p = c.at_top(np.full(5, x), np.linspace(-0.4 + 0.02 * i, 0.4 - 0.02 * i, 5)) + V(0, 0, 0.022)
		m = [slim((x, 0, float(p[2, 2])), (0.062, 0.4 - 0.02 * i, 0.009), 0.008, 40, 0.012)]
		c.add("trim", *m)
	# Dos : grille d'un bord à l'autre, feux en Y, deux canons, diffuseur.
	c.inlay("honeycomb", c.shape("wraprear", [("f", 0.0, 0.46), ("f", 0.0, 0.76), ("f", 0.6, 0.77), ("s", -2.02, 0.76), ("s", -2.0, 0.56), ("f", 0.6, 0.46)], 0.03), -0.02, 0.018, "gloss", 160, rim="gloss", rim_r=0.007)
	c.line("light_rear", "wraprear", [("f", 0.46, 0.715), ("f", 0.66, 0.7), ("s", -2.06, 0.74)], 0.015, 0.006)
	c.line("light_rear", "wraprear", [("f", 0.66, 0.7), ("s", -2.04, 0.61)], 0.015, 0.006)
	x = float(c.at_end(0.26, 0.6, -1)[0])
	for y in (0.24,):
		c.pair("gunmetal", lathe([(0.055, -0.06), (0.07, 0.0), (0.07, 0.05), (0.055, 0.055), (0.05, -0.03), (0.003, -0.03)], 6, (x, y, 0.6), "x", -1))
	c.inlay("slats", c.shape("rear", [(0.62, 0.35, .03), (0.72, 0.29, .02), (0.6, 0.165, .02)], half=True), 0.004, 0.012, "gloss", 110, part="bumper_1")
	for y in (0.14, 0.34, 0.54):
		x = float(c.at_end(y, 0.23, -1)[0])
		c.pair("gloss", slim((x - 0.02, y, 0.21), (0.07, 0.01, 0.075), 0.008, 30, 0.01), part="bumper_1")
	c.ends(1, 0.4, 0.4, 0.24)
	c.badge("cinghiale", 0.825, -1, 0.034, mat="sun", lift=0.006)
	c.add("gloss", slim((-2.05, 0, 0.93), (0.09, 0.78, 0.01), 0.008, 90, 0.02))
	c.pair("gloss", slim((-2.03, 0.42, 0.89), (0.05, 0.008, 0.05), 0.006, 30))
	c.handle(-0.36, 0.72, "door", w=0.06, mat="gloss")
	c.mirror_(0.7, 0.82, size=(0.05, 0.09, 0.042), mat="gloss")
	c.wipers(1.0, 0.92, (0.26,), 0.5)
	c.dash(0.72, 0.74, 0.37, w=0.6, d=0.16)
	c.seats(-0.05, 0.27, 0.37, None, 0.48, w=0.25)
	c.bar_x = -0.1
	return c.skin(floor_z=0.17)


def copine():
	"""Le cube électrique des lycéens : deux places, le même visage devant et derrière, de grands yeux ronds."""
	c = Modern("car_copine", 2.41, 1.39, (0.81, -0.84), 0.27, 0.585, "copine", 0.03, 0.19)
	low = side([(1.14, 0.2, .04), (1.185, 0.27, .05), (1.198, 0.5, .1), (1.165, 0.86, .1), (0.6, 0.95, .1), (-0.6, 0.95, .1), (-1.165, 0.86, .1), (-1.198, 0.5, .1), (-1.185, 0.27, .05), (-1.14, 0.2, .04)])
	cab = side([(1.12, 0.7, .02), (1.09, 0.93, .08), (0.7, 1.42, .14), (0.2, 1.515, .5), (-0.4, 1.515, .5), (-0.76, 1.44, .12), (-1.1, 0.93, .08), (-1.12, 0.7, .02)])
	c.body = union(
		hull(low, 1.37, [(-1.2, .94), (-0.7, 1.0), (0.7, 1.0), (1.2, .94)], [(0.19, .95), (0.35, .99), (0.6, 1.0), (0.85, .985), (0.95, .95)], 0.13, [], (0.08, 0.08), 0.8, 0.02),
		hull(cab, 1.37, [(-1.12, .93), (0.0, .97), (1.12, .93)], [(0.7, .99), (0.95, .965), (1.2, .92), (1.4, .86), (1.52, .8)], 0.12, (), (0.08, 0.08), 0.8, 0.02), k=0.03)
	c.cabin = (-1.0, 0.95)
	glass_ = side([(0.98, 0.9, .03), (0.66, 1.4, .1), (-0.72, 1.42, .1), (-1.0, 0.9, .03)])
	c.tones = [("trim", both(glass_, SIDE)), ("clad", lambda p: p[..., 2] - 0.384)]
	c.set_door([(0.66, 0.38, .06), (0.76, 0.86, .06), (0.52, 1.365, .08), (-0.52, 1.385, .06), (-0.56, 0.38, .06)])
	c.window(side([(0.7, 0.87, .05), (0.49, 1.32, .06), (-0.47, 1.34, .05), (-0.5, 0.87, .05)]), SIDE, "line", 0.009, door=True)
	c.window(side([(-0.64, 0.92, .04), (-0.62, 1.32, .05), (-0.72, 1.28, .05), (-0.92, 0.95, .04)]), SIDE, "line", 0.007)
	c.window(front([(0.5, 1.41, .08), (0.585, 0.93, .06)]), fore(0.5), "line", 0.012)
	c.window(front([(0.5, 1.41, .08), (0.585, 0.93, .06)]), aft(-0.5), "line", 0.012)
	for s in (1, -1):
		w, wr = ("front", "wrap") if s > 0 else ("rear", "wraprear")
		lens = "light_front" if s > 0 else "light_rear"
		# Un grand cadre noir en pilule, un œil rond à chaque bout.
		c.inlay("gloss", c.shape(w, [(0.53, 0.715, .09), (0.53, 0.535, .09)], half=True), 0.006, 0.012, None, 100)
		c.patch(lens, 0.42, 0.625, 0.066, 0.066, s, 2, 0.012, 0.02, rim="silver" if s > 0 else "line", rim_r=0.008, seg=18)
		c.patch("light_turn", 0.27, 0.625, 0.022, 0.022, s, 2, 0.012, 0.01, seg=10)
		c.inlay("clad", c.shape(w, [(0.6, 0.44, .05), (0.6, 0.25, .05)], half=True), 0.014, 0.014, None, 90, part="bumper_%d" % (0 if s > 0 else 1))
		c.badge("minot", 0.63, s, 0.085, lift=0.012, mat="silver")
	c.ends(0, 0.34, 0.35, 0.24)
	c.ends(1, 0.34, 0.35, 0.24)
	# Filets orange, poignée en sangle, barres de toit.
	c.band("sun", -0.52, 0.64, 0.455, 0.5, 0.008)
	c.pair("trim", tube(bezier3(c, -0.4), 0.014, 5), part="door")
	c.pair("clad", tube([(0.44, 0.42, 1.49), (0.36, 0.43, 1.545), (-0.52, 0.43, 1.55), (-0.6, 0.42, 1.5)], 0.017, 6))
	c.mirror_(0.6, 0.92, size=(0.03, 0.06, 0.06), mat="trim")
	c.wipers(0.9, 0.96, (0.1,), 0.42)
	c.dash(0.62, 0.9, 0.28, d=0.12)
	c.seats(-0.14, 0.45, 0.28, None, 0.46, w=0.2)
	c.bar_x = -0.1
	return c.skin(floor_z=0.27)


def bezier3(c, x):
	p = c.at_side(np.array([x + 0.09, x, x - 0.09]), np.array([0.79, 0.79, 0.79])) + V(0, 0.012, 0)
	p[1, 1] += 0.02
	return p


CARS = {"koa": koa, "k3": k3, "thalie": thalie, "b802": b802, "baroud": baroud, "valsette": valsette, "granit": granit, "burrasca": burrasca, "copine": copine}


def wheels():
	# Koa : cinq fourches facettées claires, pointes sombres entre elles.
	export("wheel_koa", rim(0.335, 0.225, 0.74, [
		([(0.16, -0.1), (0.5, -0.085), (0.98, -0.33), (0.9, -0.42), (0.42, -0.2), (0.14, -0.18)], "alloy", 0.96),
		([(0.14, 0.18), (0.42, 0.2), (0.9, 0.42), (0.98, 0.33), (0.5, 0.085), (0.16, 0.1)], "alloy", 0.96),
		([(0.5, -0.08), (0.95, -0.1), (0.95, 0.1), (0.5, 0.08)], "gunmetal", 0.7)], 5))
	# K3 : cinq doubles branches en hélice, une claire, une sombre.
	export("wheel_k3", rim(0.328, 0.225, 0.78, [
		([(0.18, -0.13), (0.55, -0.12), (0.98, -0.3), (0.98, -0.12), (0.56, 0.0), (0.18, -0.02)], "alloy", 0.96),
		([(0.18, 0.0), (0.55, 0.04), (0.98, 0.1), (0.96, 0.26), (0.5, 0.15), (0.18, 0.11)], "gunmetal", 0.86)], 5))
	export("wheel_thalie", rim(0.315, 0.205, 0.74, [
		([(0.16, -0.12), (0.98, -0.24), (0.98, -0.1), (0.4, 0.0), (0.98, 0.1), (0.98, 0.24), (0.16, 0.12)], "alloy", 0.94)], 5))
	export("wheel_b802", rim(0.315, 0.205, 0.76, [
		([(0.16, -0.15), (0.6, -0.16), (0.99, -0.34), (0.99, -0.2), (0.62, -0.02), (0.99, 0.12), (0.97, 0.26), (0.55, 0.13), (0.16, 0.12)], "alloy", 0.95),
		([(0.68, -0.02), (0.96, 0.02), (0.96, 0.08)], "gunmetal", 0.8)], 4, nuts=4))
	export("wheel_baroud", rim(0.35, 0.215, 0.7, [
		([(0.16, -0.17), (0.6, -0.2), (0.98, -0.27), (0.98, -0.07), (0.45, -0.045), (0.16, -0.03)], None, 0.94),
		([(0.16, 0.03), (0.45, 0.045), (0.98, 0.07), (0.98, 0.27), (0.6, 0.2), (0.16, 0.17)], None, 0.94)], 5))
	# Enjoliveur plein à sept trous.
	hub = [("rubber", W.tyre(0.275, 0.16, 0.19)), ("trim", lathe([(0.004, -0.045), (0.19, -0.048)], 10, axis="y")),
		("silver", lathe([(0.192, 0.05), (0.19, 0.075), (0.176, 0.08), (0.16, 0.07), (0.1, 0.078), (0.05, 0.088), (0.004, 0.09)], 26, axis="y"))]
	for i in range(7):
		a = 2 * np.pi * i / 7
		hub.append(("trim", lathe([(0.024, 0.066), (0.021, 0.082), (0.002, 0.082)], 9, (np.cos(a) * 0.128, 0, np.sin(a) * 0.128), "y")))
	export("wheel_valsette", hub)
	export("wheel_granit", rim(0.41, 0.27, 0.72, [
		([(0.16, -0.085), (0.99, -0.185), (0.99, -0.09), (0.2, -0.015)], "alloy", 0.92),
		([(0.2, 0.015), (0.99, 0.09), (0.99, 0.185), (0.16, 0.085)], "alloy", 0.92)], 7, bowl="gloss"))
	export("wheel_burrasca", rim(0.345, 0.27, 0.8, [
		([(0.16, -0.08), (0.52, -0.06), (0.99, -0.31), (0.99, -0.22), (0.6, 0.0), (0.99, 0.22), (0.99, 0.31), (0.52, 0.06), (0.16, 0.08)], "gunmetal", 0.94)], 5, cap="sun"))
	export("wheel_copine", [("rubber", W.tyre(0.27, 0.14, 0.18)), ("trim", lathe([(0.004, -0.04), (0.18, -0.042)], 10, axis="y")),
		("silver", lathe([(0.182, 0.045), (0.178, 0.066), (0.15, 0.07), (0.13, 0.058), (0.004, 0.06)], 22, axis="y")), ("trim", lathe([(0.075, 0.058), (0.07, 0.075), (0.004, 0.08)], 16, axis="y"))])


JOBS = {**{"car_" + k: f for k, f in CARS.items()}, "wheels": wheels}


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
	# KEEP=dossier : garde chaque pièce faite et reprend les autres telles quelles (essais avec ONLY).
	keep = os.environ.get("KEEP", "")
	for n in JOBS if keep else []:
		if n not in names and os.path.exists(os.path.join(keep, n)):
			p, r = pickle.load(open(os.path.join(keep, n), "rb"))
			parts.update(p)
			rig.update(r)
	with mp.get_context("fork").Pool(min(4, os.cpu_count() or 1), maxtasksperchild=1) as pool:
		for n, p, r in pool.imap_unordered(job, names, chunksize=1):
			parts.update(p)
			rig.update(r)
			if keep:
				pickle.dump((p, r), open(os.path.join(keep, n), "wb"))
			print("  ", n, sum(len(m.f) for q in p.values() for _, m in q), "triangles", flush=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in sorted(parts):
		clay.export(name, parts[name])
	save(OUT)
	with open(OUT[:-4] + "_rig.gd", "w") as f:
		f.write("## Mesures et pièces mobiles des voitures d'aujourd'hui : écrit par tools/blender/moderns.py.\n")
		f.write("const RIG := " + json.dumps(rig, indent="\t", sort_keys=True) + "\n")


if __name__ == "__main__":
	main()
