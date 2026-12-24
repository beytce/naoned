# Deux-roues à moteur et jet-ski de Port-Mirabelle (étape 41), sculptés dans Blender par script : la Libellule (scooter
# rétro), la Rascasse (roadster), la Chevrette (trail), la Dorade (jet-ski). Noms inventés, aucun logo.
# La fourche (guidon, phare, garde-boue avant) est une pièce à part : elle tourne avec la roue avant autour de sa colonne.
# Lancer : tools/blender/build.sh  (ou : python riders.py <sortie.glb> ; ONLY=rascasse pour un essai)
import json
import multiprocessing as mp
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import vehicles as W  # noqa: E402
from clay import Mesh, V, bezier, both, box, cone, cut, ellipsoid, grid_mesh, mirror, rot, save, sculpt, tube, union  # noqa: E402
from carkit import PARTS, RIG, export, lathe, march, slim, turned  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "riders.glb"


class Bike:
	"""Un deux-roues : le corps (body) et ce qui tourne avec le guidon (fork, centré sur la colonne)."""

	def __init__(self, name, wheels, pivot, rake):
		self.name, self.wheels, self.pivot, self.rake = name, wheels, V(*pivot), rake
		self.body, self.fork, self.prop = [], [], []

	def add(self, mat, *ms):
		self.body.extend((mat, m) for m in ms)

	def pair(self, mat, make):
		self.add(mat, make(1), make(-1))

	def turn(self, mat, *ms):
		self.fork.extend((mat, m) for m in ms)

	def turn2(self, mat, make):
		self.turn(mat, make(1), make(-1))

	def kick(self, a, b):
		"""Béquille latérale, de sa charnière a au sol b : elle se replie quand on part."""
		self.hinge = V(*a)
		self.prop = [("trim", tube([(0, 0, 0), tuple(V(*b) - self.hinge)], 0.012, 6)), ("trim", slim(tuple(V(*b) - self.hinge), (0.03, 0.022, 0.007), 0.006, 30))]

	def done(self, rig):
		# Ombres douces calculées ensemble (la fourche fait de l'ombre au corps), puis la fourche est mise à part.
		from clay import occlude
		e = 2.0
		ground = Mesh([(-e, -e, 0), (e, -e, 0), (e, e, 0), (-e, e, 0)], [(0, 1, 2), (0, 2, 3)], np.tile(V(0, 0, 1), (4, 1)))
		occlude([m for _, m in self.body + self.fork], [ground], 0.2, 0.7)
		export("car_" + self.name, self.body)
		if self.fork:
			px, _, pz = self.pivot
			export("fork_" + self.name, [(mat, m.moved(-px, 0, -pz)) for mat, m in self.fork])
			rig["fork"] = [float(px), float(pz), float(np.radians(self.rake))]
		if self.prop:
			export("prop_" + self.name, self.prop)
			rig["prop"] = [float(self.hinge[0]), float(self.hinge[2]), float(-self.hinge[1])]
		rig["wheels"] = [self.wheels[0], self.wheels[1], 0, self.wheels[2]]
		rig.update({"doors": [], "bumpers": [], "hood": None})
		RIG["car_" + self.name] = rig


def wide(y0, y1):
	"""Prend tout ce qui est entre y0 et y1 de part et d'autre (moyeu, roue)."""
	return lambda p: np.maximum(np.abs(p[..., 1]) - y1, y0 - np.abs(p[..., 1]))


def well(cx, cz, r, w):
	"""Passage de roue : un cylindre couché."""
	return lambda p: np.maximum(np.hypot(p[..., 0] - cx, p[..., 2] - cz) - r, np.abs(p[..., 1]) - w)


def tilted(f, about, deg):
	R = rot("y", -deg)
	return lambda p: f((p - V(*about)) @ R.T + V(*about))


def mudguard(cx, cz, r, w, a0, a1, drop=0.018, n=14, flat=2.0):
	"""Garde-boue : une bande bombée autour de la roue, deux faces."""
	a = np.radians(np.linspace(a0, a1, n))
	rows = []
	for k in np.linspace(-1, 1, 7):
		q = r - drop * abs(k) ** flat
		rows.append(np.stack([cx + np.cos(a) * q, np.full(n, w * k), cz + np.sin(a) * q], -1))
	m = grid_mesh(np.array(rows))
	if (m.n * (m.v - V(cx, 0, cz))).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return [m, Mesh(m.v - m.n * 0.006, m.f[:, ::-1], -m.n)]


def headlamp(add, x, z, r, y=0.0, depth=0.07, bowl="chrome"):
	"""Phare rond : bol, cerclage chromé, verre bombé."""
	add(bowl, lathe([(r * 0.25, -depth), (r * 0.8, -depth * 0.7), (r, -0.01), (r, 0.004)], 18, (x, y, z), "x"))
	add("chrome", lathe([(r, 0.0), (r * 1.05, 0.008), (r * 0.98, 0.018), (r * 0.9, 0.014)], 20, (x, y, z), "x"))
	add("light_front", lathe([(r * 0.92, 0.01), (r * 0.66, r * 0.26), (r * 0.3, r * 0.36), (0.002, r * 0.39)], 18, (x, y, z), "x"))


def mirror_(add, x, y, z, foot, r=0.055):
	"""Rétroviseur rond sur sa tige."""
	add("chrome", tube(bezier([foot, ((foot[0] + x) / 2, (foot[1] + y) / 2, z - 0.05), (x, y, z - r * 0.6)], 6), 0.007, 5))
	add("chrome", lathe([(0.004, 0.02), (r * 0.8, 0.014), (r, 0.0), (r * 0.94, -0.006)], 14, (x, y, z), "x"))
	add("gloss", lathe([(r * 0.94, -0.006), (0.002, -0.004)], 14, (x, y, z), "x", 1))


def plate(b, x, z, w=0.1, h=0.066):
	b.add("trim", slim((x + 0.006, 0, z), (0.006, w + 0.012, h + 0.012), 0.006, 40))
	b.add("plate", slim((x, 0, z), (0.006, w, h), 0.006, 40))


# ————————————————————— La Libellule : scooter rétro —————————————————————

def libellule():
	"""Coque ronde en tôle, plancher plat, tablier enveloppant, selle biplace, deux ailes chromées sur le nez."""
	F, B, R = 0.665, -0.6, 0.225
	b = Bike("libellule", (F, B, R), (0.4, 0, 0.9), 22)
	S = lambda f, lo, hi, tris, step=0.014: sculpt(f, lo, hi, step, tris)
	# La coque arrière : un dos rond qui descend vers le feu, deux flancs bombés comme des galets.
	hull = union(ellipsoid((-0.44, 0, 0.5), (0.4, 0.165, 0.2)), box((-0.34, 0, 0.5), (0.2, 0.12, 0.14), 0.08), ellipsoid((-0.72, 0, 0.56), (0.2, 0.1, 0.11)), k=0.09)
	hull = cut(hull, well(B, R, 0.285, 0.085), 0.02)
	b.add("paint", S(hull, (-1.0, -0.3, 0.2), (0.1, 0.3, 0.82), 1500))
	cheek = mirror(ellipsoid((-0.52, 0.145, 0.43), (0.29, 0.085, 0.165)))
	cheek = cut(cheek, lambda p: p[..., 2] - 0.27 - 0.25 * np.maximum(p[..., 0] + 0.4, 0), 0.03)
	b.add("paint", S(cheek, (-0.86, -0.28, 0.2), (-0.18, 0.28, 0.64), 1100))
	# Jonc chromé et ouïes sur chaque flanc.
	for s in (1, -1):
		pts = [(-0.52 + 0.24 * np.cos(a), s * 0.226, 0.44 + 0.02 * np.sin(a) - 0.0 * a) for a in np.linspace(np.pi, 0, 9)]
		b.add("chrome", tube([(p[0], s * (0.145 + 0.088 * np.sqrt(max(0.05, 1 - ((p[0] + 0.52) / 0.29) ** 2))), p[2]) for p in pts], 0.007, 5))
		for i in range(4):
			b.add("trim", slim((-0.4 - 0.055 * i, s * 0.218, 0.375), (0.018, 0.012, 0.006), 0.005, 30))
	# Plancher : cuvette claire, tapis strié, un jonc sur le bord.
	floor = box((0.1, 0, 0.275), (0.33, 0.19, 0.032), 0.03)
	b.add("paint", S(floor, (-0.3, -0.24, 0.2), (0.5, 0.24, 0.34), 420))
	for i in range(5):
		b.add("trim", slim((0.09, -0.12 + 0.06 * i, 0.31), (0.23, 0.017, 0.007), 0.006, 40))
	b.pair("chrome", lambda s: tube([(-0.18, s * 0.192, 0.285), (0.3, s * 0.192, 0.285), (0.4, s * 0.185, 0.32)], 0.008, 5))
	# Tablier : une feuille de tôle cintrée qui enveloppe les genoux, élargie en bas.
	lean = 15.0

	def apron(p):
		q = (p - V(0.43, 0, 0.6)) @ rot("y", lean).T
		u = np.clip((q[..., 2] + 0.33) / 0.66, 0, 1)
		half = 0.235 - 0.05 * u ** 1.6
		a = np.hypot(np.maximum(np.abs(q[..., 1]) - half + 0.1, 0), np.maximum(np.abs(q[..., 2]) - 0.35 + 0.1, 0)) - 0.1
		t = np.abs(q[..., 0] + 1.5 * q[..., 1] ** 2 + 0.28 * np.maximum(-q[..., 2] - 0.18, 0) ** 1.0 * -0.6) - 0.012
		return np.hypot(np.maximum(a + 0.011, 0), np.maximum(t + 0.011, 0)) + np.minimum(np.maximum(a, t), 0) - 0.011
	b.add("paint", S(apron, (0.2, -0.28, 0.2), (0.62, 0.28, 1.0), 1300, 0.012))
	column = union(cone((0.505, 0, 0.36), (0.375, 0, 0.93), 0.06, 0.05), ellipsoid((0.5, 0, 0.52), (0.055, 0.07, 0.16)), k=0.05)
	b.add("paint", S(column, (0.28, -0.12, 0.26), (0.62, 0.12, 1.0), 420))
	# Le nez : une goutte crème, et les deux paires d'ailes qui lui donnent son nom.
	b.add("paint2", S(tilted(ellipsoid((0.505, 0, 0.7), (0.05, 0.036, 0.2)), (0.505, 0, 0.7), -lean), (0.38, -0.08, 0.46), (0.64, 0.08, 0.94), 260, 0.011))
	for s in (1, -1):
		for (up, span) in ((16, 0.15), (-14, 0.115)):
			w = S(ellipsoid((0, s * (0.035 + span / 2), 0), (0.01, span / 2, 0.02)), (-0.03, min(0, s * 0.2), -0.04), (0.03, max(0, s * 0.2), 0.04), 130, 0.006)
			w = turned(turned(turned(w, "z", s * 14), "x", s * up), "y", -lean)
			b.add("chrome", w.moved(0.535, 0, 0.76 + (0.02 if up > 0 else -0.02)))
	b.pair("light_turn", lambda s: lathe([(0.026, 0.0), (0.018, 0.016), (0.002, 0.02)], 10, (0.43, s * 0.165, 0.62), "x"))
	# Selle biplace à passepoil, porte-bagages, feu rond, bavette et plaque.
	seat = union(ellipsoid((-0.3, 0, 0.695), (0.2, 0.135, 0.055)), ellipsoid((-0.6, 0, 0.73), (0.19, 0.115, 0.05)), k=0.07)
	b.add("seat", S(seat, (-0.82, -0.18, 0.6), (-0.06, 0.18, 0.82), 620, 0.012))
	b.add("trim", S(union(ellipsoid((-0.3, 0, 0.665), (0.205, 0.139, 0.035)), ellipsoid((-0.6, 0, 0.695), (0.195, 0.119, 0.035)), k=0.07), (-0.82, -0.18, 0.6), (-0.06, 0.18, 0.76), 300, 0.013))
	b.add("chrome", tube([(-0.72, 0.09, 0.68), (-0.8, 0.09, 0.76), (-0.98, 0.09, 0.78), (-0.98, -0.09, 0.78), (-0.8, -0.09, 0.76), (-0.72, -0.09, 0.68)], 0.009, 6))
	for y in (-0.03, 0.03):
		b.add("chrome", tube([(-0.8, y, 0.765), (-0.98, y, 0.78)], 0.006, 4))
	b.add("chrome", lathe([(0.05, 0.0), (0.052, 0.016), (0.044, 0.02)], 14, (-0.885, 0, 0.6), "x", -1))
	b.add("light_rear", lathe([(0.044, 0.012), (0.034, 0.03), (0.002, 0.038)], 14, (-0.885, 0, 0.6), "x", -1))
	plate(b, -0.89, 0.46, 0.085, 0.058)
	# Mécanique : bras, moteur caché, pot sur le côté droit, béquille.
	b.add("metal", slim((-0.5, 0.115, 0.235), (0.17, 0.035, 0.07), 0.03, 80), lathe([(0.075, 0.0), (0.07, 0.03), (0.03, 0.045), (0.002, 0.046)], 16, (B, 0.12, R), "y"))
	b.add("chrome", tube(bezier([(-0.3, -0.12, 0.2), (-0.45, -0.15, 0.17), (-0.56, -0.155, 0.19)], 6), 0.018, 7))
	b.add("chrome", tube([(-0.54, -0.155, 0.19), (-0.6, -0.158, 0.195), (-0.82, -0.165, 0.235), (-0.86, -0.166, 0.243)], 0.042, 10))
	b.add("trim", lathe([(0.026, 0.0), (0.02, -0.004), (0.002, -0.004)], 10, (-0.868, -0.166, 0.245), "x", 1))
	b.kick((-0.12, 0.1, 0.25), (-0.22, 0.2, 0.02))
	# — Ce qui tourne : garde-boue avant, fourche, tête ronde du guidon avec son phare.
	fender = union(ellipsoid((F - 0.01, 0, 0.265), (0.28, 0.085, 0.225)), ellipsoid((F - 0.08, 0, 0.42), (0.1, 0.055, 0.1)), k=0.06)
	fender = cut(cut(fender, well(F, R, 0.245, 0.062), 0.012), lambda p: p[..., 2] - 0.2, 0.03)
	b.turn("paint", S(fender, (0.34, -0.13, 0.14), (1.0, 0.13, 0.58), 900, 0.012))
	b.turn("chrome", tube(bezier([(0.86, 0, 0.42), (0.9, 0, 0.385), (0.925, 0, 0.32)], 4), 0.01, 5))
	b.turn("metal", tube([(F - 0.13, 0.075, 0.42), (F - 0.03, 0.08, 0.24), (F, 0.08, R)], 0.02, 7), lathe([(0.04, 0.0), (0.03, 0.016), (0.002, 0.02)], 12, (F, 0.09, R), "y"))
	head = union(ellipsoid((0.355, 0, 1.0), (0.105, 0.115, 0.078)), mirror(cone((0.33, 0.06, 1.005), (0.27, 0.2, 1.015), 0.042, 0.028)), k=0.05)
	b.turn("paint", S(head, (0.16, -0.27, 0.88), (0.5, 0.27, 1.12), 700, 0.012))
	headlamp(b.turn, 0.425, 0.995, 0.074, depth=0.05, bowl="paint")
	b.turn2("seat", lambda s: tube([(0.265, s * 0.2, 1.015), (0.2, s * 0.32, 1.01)], 0.021, 8))
	b.turn2("chrome", lambda s: tube([(0.295, s * 0.2, 1.0), (0.29, s * 0.3, 0.985)], 0.007, 4))
	b.turn("gloss", lathe([(0.044, 0.0), (0.046, 0.01), (0.03, 0.014), (0.002, 0.014)], 14, (0.33, 0, 1.07), "z"))
	b.turn("chrome", lathe([(0.05, -0.006), (0.052, 0.008), (0.046, 0.013)], 14, (0.33, 0, 1.07), "z"))
	for s in (1, -1):
		mirror_(b.turn, 0.33, s * 0.3, 1.2, (0.3, s * 0.17, 1.03))
	b.done({"length": 1.88, "width": 0.68, "wheel": "libellule", "seat": [-0.27, 0.73, 0], "grip": [0.23, 1.015, 0.26], "pegs": [0.08, 0.32, 0.12], "lean": 0.1,
		"engine": [-0.4, 0.45, 0], "exhaust": [-0.88, 0.245, 0.166], "stand": 0.13, "lid": [-0.64, 0.87]})


# ————————————————————— La Rascasse : roadster —————————————————————

def rascasse():
	"""Roadster nu et musclé : gros réservoir, deux cylindres à ailettes, cadre en treillis, ouïes pointues comme des nageoires."""
	F, B, R = 0.735, -0.68, 0.31
	b = Bike("rascasse", (F, B, R), (0.42, 0, 0.88), 25)
	S = lambda f, lo, hi, tris, step=0.013: sculpt(f, lo, hi, step, tris)
	# Réservoir : une bosse large aux épaules, creusée aux genoux.
	tank = union(ellipsoid((0.17, 0, 0.87), (0.24, 0.175, 0.125)), ellipsoid((-0.05, 0, 0.84), (0.18, 0.105, 0.085)), k=0.08)
	tank = cut(tank, mirror(ellipsoid((-0.08, 0.235, 0.82), (0.2, 0.115, 0.13))), 0.045)
	tank = cut(tank, lambda p: p[..., 2] - 0.775 + 0.08 * p[..., 0], 0.025)
	b.add("paint", S(tank, (-0.28, -0.22, 0.7), (0.46, 0.22, 1.03), 1300))
	b.add("chrome", lathe([(0.044, 0.0), (0.045, 0.012), (0.032, 0.018), (0.002, 0.019)], 14, (0.2, 0, 0.99), "z"))
	b.add("paint2", *[m for m in [S(both(union(ellipsoid((0.17, 0, 0.87), (0.243, 0.178, 0.128)), ellipsoid((-0.05, 0, 0.84), (0.183, 0.108, 0.088)), k=0.08), lambda p: np.abs(p[..., 1]) - 0.03, 0.004), (-0.24, -0.06, 0.86), (0.45, 0.06, 1.03), 260, 0.012)]])
	b.add("chrome", lathe([(0.048, 0.002), (0.05, 0.016), (0.036, 0.024), (0.002, 0.025)], 14, (0.2, 0, 0.988), "z"))
	# Nageoires : deux ouïes pointues de chaque côté du radiateur.
	for s in (1, -1):
		for (z0, l, dip) in ((0.8, 0.27, 0.2), (0.72, 0.2, 0.16)):
			fin = lambda p, z0=z0, l=l, dip=dip, s=s: cone((0.14, s * 0.155, z0), (0.14 + l, s * 0.185, z0 - dip), 0.05, 0.012)(V(1, 1, 1) * p * V(1, 1, 1))
			flat = both(fin, lambda p, s=s: np.abs(np.abs(p[..., 1]) - 0.165 - 0.08 * (p[..., 0] - 0.14)) - 0.017, 0.012)
			b.add("paint", S(flat, (0.05, min(s * 0.12, s * 0.24), 0.45), (0.48, max(s * 0.12, s * 0.24), 0.9), 230, 0.01))
	b.add("trim", slim((0.33, 0, 0.6), (0.022, 0.12, 0.13), 0.012, 60))
	for i in range(5):
		b.add("metal", slim((0.354, 0, 0.51 + 0.045 * i), (0.004, 0.112, 0.008), 0.003, 24))
	# Selle, dosseret, queue relevée, feu en fente, clignotants, plaque sur sa bavette.
	seat = union(ellipsoid((-0.27, 0, 0.8), (0.19, 0.13, 0.045)), ellipsoid((-0.5, 0, 0.865), (0.13, 0.1, 0.035)), k=0.05)
	b.add("seat", S(seat, (-0.68, -0.17, 0.72), (-0.05, 0.17, 0.94), 560, 0.011))
	tail = union(cone((-0.3, 0, 0.755), (-0.62, 0, 0.83), 0.085, 0.07), cone((-0.62, 0, 0.83), (-0.83, 0, 0.91), 0.07, 0.03), k=0.03)
	b.add("paint", S(both(tail, lambda p: np.abs(p[..., 1]) - 0.105, 0.02), (-0.92, -0.14, 0.62), (-0.18, 0.14, 0.99), 520))
	b.add("light_rear", slim((-0.862, 0, 0.905), (0.012, 0.055, 0.016), 0.01, 60))
	b.pair("light_turn", lambda s: lathe([(0.02, 0.0), (0.016, 0.014), (0.002, 0.018)], 8, (-0.79, s * 0.12, 0.83), "x", -1))
	b.pair("trim", lambda s: tube([(-0.76, s * 0.04, 0.85), (-0.785, s * 0.12, 0.83)], 0.007, 4))
	b.add("trim", tube([(-0.72, 0, 0.82), (-0.88, 0, 0.66)], 0.016, 6))
	plate(b, -0.885, 0.63, 0.08, 0.056)
	# Cadre en treillis, bras oscillant, amortisseur, chaîne.
	for s in (1, -1):
		y = s * 0.13
		b.add("paint2", tube([(0.36, s * 0.05, 0.84), (0.1, y, 0.72), (-0.22, y, 0.62), (-0.26, y, 0.42)], 0.018, 7), tube([(0.39, s * 0.05, 0.72), (0.12, y, 0.56), (-0.24, y, 0.5)], 0.016, 7))
		b.add("paint2", tube([(0.28, s * 0.08, 0.8), (0.24, s * 0.1, 0.63)], 0.012, 5), tube([(0.24, s * 0.1, 0.63), (0.1, y, 0.72)], 0.012, 5), tube([(0.1, y, 0.72), (0.06, y, 0.545)], 0.012, 5), tube([(0.06, y, 0.545), (-0.12, y, 0.655)], 0.012, 5))
		b.add("trim", tube([(-0.22, y * 0.8, 0.62), (-0.5, s * 0.07, 0.78)], 0.014, 6))
		b.add("alloy", tube([(-0.24, s * 0.12, 0.42), (-0.46, s * 0.125, 0.39), (B, s * 0.115, R)], 0.03, 8))
		b.add("alloy", lathe([(0.045, 0.0), (0.04, 0.014), (0.002, 0.02)] if s > 0 else [(0.002, -0.02), (0.04, -0.014), (0.045, 0.0)], 12, (B, s * 0.13, R), "y"))
	b.add("sun", tube([(-0.2, 0.0, 0.46), (-0.36, 0.0, 0.72)], 0.04, 10))
	b.add("trim", tube([(-0.2, 0.0, 0.46), (-0.36, 0.0, 0.72)], 0.026, 8), tube([(B, 0.1, R + 0.075), (-0.16, 0.1, 0.45)], 0.01, 4), tube([(B, 0.1, R - 0.075), (-0.16, 0.1, 0.36)], 0.01, 4))
	b.add("metal", lathe([(0.085, -0.006), (0.09, 0.0), (0.085, 0.006), (0.03, 0.006)], 18, (B, 0.1, R), "y"), lathe([(0.105, -0.004), (0.11, 0.0), (0.105, 0.004), (0.06, 0.004)], 18, (B, -0.09, R), "y", -1))
	# Moteur : carter rond, deux cylindres en V à ailettes, couvercles vissés.
	crank = union(ellipsoid((0.02, 0, 0.42), (0.2, 0.15, 0.125)), box((-0.06, 0, 0.4), (0.15, 0.13, 0.08), 0.05), k=0.05)
	b.add("metal", S(crank, (-0.26, -0.2, 0.26), (0.26, 0.2, 0.58), 520))
	for s in (1, -1):
		prof = [(0.095, 0.0), (0.092, 0.022), (0.075, 0.034), (0.03, 0.036), (0.002, 0.036)]
		b.add("alloy", lathe(prof if s > 0 else [(r, -h) for r, h in reversed(prof)], 18, (0.0, s * 0.142, 0.41), "y"))
		b.add("chrome", lathe([(0.05, 0.036), (0.045, 0.044), (0.002, 0.046)] if s > 0 else [(0.002, -0.046), (0.045, -0.044), (0.05, -0.036)], 14, (0.0, s * 0.142, 0.41), "y"))
	for deg, foot in ((34, (0.1, 0.5)), (-18, (-0.06, 0.52))):
		d = V(np.sin(np.radians(deg)), 0, np.cos(np.radians(deg)))
		o = V(foot[0], 0, foot[1])
		b.add("trim", tube([tuple(o), tuple(o + d * 0.2)], 0.066, 10))
		for i in range(6):
			c = o + d * (0.03 + 0.03 * i)
			b.add("metal", turned(slim((0, 0, 0), (0.09, 0.1, 0.007), 0.006, 40), "y", deg).moved(*c))
		b.add("alloy", turned(slim((0, 0, 0), (0.075, 0.085, 0.032), 0.02, 60), "y", deg).moved(*(o + d * 0.215)))
	# Échappement : deux tubes chromés qui se rejoignent dans un pot court et relevé, à droite.
	b.add("chrome", tube(bezier([(0.24, -0.03, 0.62), (0.36, -0.06, 0.5), (0.26, -0.11, 0.3), (0.0, -0.13, 0.25), (-0.26, -0.15, 0.28), (-0.4, -0.165, 0.36)], 16), 0.024, 8))
	b.add("chrome", tube(bezier([(-0.1, -0.06, 0.66), (-0.17, -0.12, 0.6), (-0.2, -0.16, 0.4), (-0.4, -0.165, 0.36)], 9), 0.022, 8))
	b.add("metal", tube([(-0.38, -0.166, 0.35), (-0.42, -0.17, 0.372), (-0.7, -0.19, 0.52), (-0.74, -0.192, 0.54)], 0.056, 12))
	b.add("trim", lathe([(0.03, 0.0), (0.024, 0.006), (0.002, 0.002)], 12, (-0.748, -0.193, 0.543), "x", -1))
	b.pair("trim", lambda s: tube([(-0.13, s * 0.14, 0.38), (-0.13, s * 0.235, 0.375)], 0.016, 6))
	b.kick((-0.12, 0.13, 0.32), (-0.24, 0.25, 0.03))
	b.add("trim", *mudguard(B, R, R + 0.03, 0.055, 60, 150))
	# — Fourche inversée dorée, tés, guidon large, phare rond, compteur, garde-boue.
	d = V(np.sin(np.radians(25)), 0, -np.cos(np.radians(25)))
	top = V(0.36, 0, 1.0)
	for s in (1, -1):
		y = V(0, s * 0.105, 0)
		b.turn("sun", tube([tuple(top + y - d * 0.03), tuple(top + y + d * 0.42)], 0.027, 9))
		b.turn("metal", tube([tuple(top + y + d * 0.4), tuple(V(F, 0, R) + y)], 0.018, 8), lathe([(0.04, 0.0), (0.035, 0.014), (0.002, 0.018)] if s > 0 else [(0.002, -0.018), (0.035, -0.014), (0.04, 0.0)], 12, (F, s * 0.115, R), "y"))
	for t in (0.02, 0.17):
		b.turn("trim", turned(slim((0, 0, 0), (0.05, 0.14, 0.017), 0.012, 60), "y", -25).moved(*(top + d * t)))
	for s in (1, -1):
		b.turn("metal", lathe([(0.12, -0.004), (0.125, 0.0), (0.12, 0.004), (0.06, 0.004)] if s > 0 else [(0.06, -0.004), (0.12, -0.004), (0.125, 0.0), (0.12, 0.004)], 20, (F, s * 0.075, R), "y"))
	b.turn("trim", tube(bezier([(0.24, -0.37, 1.06), (0.31, -0.2, 1.085), (0.34, -0.06, 1.05), (0.34, 0.06, 1.05), (0.31, 0.2, 1.085), (0.24, 0.37, 1.06)], 16), 0.015, 7))
	b.turn2("seat", lambda s: tube([(0.278, s * 0.27, 1.075), (0.24, s * 0.385, 1.058)], 0.022, 8))
	b.turn2("alloy", lambda s: tube([(0.32, s * 0.24, 1.075), (0.31, s * 0.35, 1.05)], 0.007, 4))
	headlamp(b.turn, 0.545, 0.93, 0.098, depth=0.1, bowl="paint")
	b.turn("trim", slim((0.44, 0, 0.93), (0.05, 0.1, 0.022), 0.012, 40), slim((0.42, 0, 1.075), (0.028, 0.062, 0.034), 0.02, 60))
	b.turn2("light_turn", lambda s: lathe([(0.02, 0.0), (0.016, 0.014), (0.002, 0.018)], 8, (0.5, s * 0.165, 0.9), "x"))
	b.turn2("trim", lambda s: tube([(0.45, s * 0.1, 0.91), (0.49, s * 0.165, 0.9)], 0.007, 4))
	for s in (1, -1):
		mirror_(b.turn, 0.3, s * 0.37, 1.2, (0.29, s * 0.25, 1.08), 0.05)
	b.turn("paint", *mudguard(F, R, R + 0.03, 0.068, 38, 150))
	b.done({"length": 1.96, "width": 0.78, "wheel": "rascasse", "wheel2": "rascasse2", "seat": [-0.25, 0.825, 0], "grip": [0.25, 1.065, 0.33], "pegs": [-0.13, 0.39, 0.2], "lean": 0.34,
		"engine": [0.02, 0.55, 0], "exhaust": [-0.75, 0.545, 0.193], "stand": 0.17, "lid": [-0.52, 0.93]})


# ————————————————————— La Chevrette : trail —————————————————————

def chevrette():
	"""Haute sur pattes : garde-boue relevés, longue selle plate, pneus à crampons, protège-mains."""
	F, B, R = 0.775, -0.69, 0.345
	b = Bike("chevrette", (F, B, R), (0.42, 0, 1.0), 26)
	S = lambda f, lo, hi, tris, step=0.013: sculpt(f, lo, hi, step, tris)
	tank = union(ellipsoid((0.16, 0, 0.95), (0.21, 0.125, 0.12)), box((0.2, 0, 0.86), (0.13, 0.1, 0.1), 0.05), k=0.06)
	tank = cut(tank, lambda p: p[..., 2] - 0.8 + 0.2 * p[..., 0], 0.02)
	b.add("paint", S(tank, (-0.1, -0.17, 0.72), (0.42, 0.17, 1.1), 760))
	b.add("trim", lathe([(0.038, 0.0), (0.04, 0.014), (0.03, 0.022), (0.002, 0.022)], 12, (0.2, 0, 1.06), "z"))
	# Ouïes de réservoir : une feuille de plastique qui descend en pointe vers l'avant.
	for s in (1, -1):
		leaf = both(cone((0.08, s * 0.13, 0.93), (0.4, s * 0.175, 0.72), 0.1, 0.035), lambda p, s=s: np.abs(s * p[..., 1] - 0.13 - 0.13 * (p[..., 0] - 0.08)) - 0.012, 0.01)
		b.add("paint", S(leaf, (-0.06, min(s * 0.1, s * 0.22), 0.64), (0.48, max(s * 0.1, s * 0.22), 1.05), 260, 0.01))
	# Selle longue et plate, plaques latérales claires, garde-boue arrière en langue.
	seat = union(box((-0.3, 0, 0.945), (0.36, 0.095, 0.035), 0.034), ellipsoid((0.02, 0, 0.98), (0.12, 0.08, 0.045)), k=0.05)
	b.add("seat", S(seat, (-0.72, -0.13, 0.86), (0.18, 0.13, 1.06), 520, 0.012))
	for s in (1, -1):
		side = both(lambda p, s=s: np.hypot(np.maximum(np.abs(p[..., 0] + 0.36 + 0.35 * (p[..., 2] - 0.8)) - 0.13, 0), np.maximum(np.abs(p[..., 2] - 0.8) - 0.05, 0)) - 0.04, lambda p, s=s: np.abs(s * p[..., 1] - 0.115) - 0.012, 0.012)
		b.add("paint2", S(side, (-0.6, min(s * 0.09, s * 0.14), 0.68), (-0.12, max(s * 0.09, s * 0.14), 0.92), 200, 0.01))
	rear = both(lambda p: np.abs(p[..., 2] - 0.9 - 0.16 * np.maximum(-p[..., 0] - 0.6, 0) + 1.9 * p[..., 1] ** 2) - 0.011, lambda p: np.hypot(np.maximum(np.abs(p[..., 0] + 0.68) - 0.26, 0), np.maximum(np.abs(p[..., 1]) - 0.045 - 0.02 * np.clip((p[..., 0] + 1.0) * 2, 0, 1), 0)) - 0.03, 0.01)
	b.add("paint", S(rear, (-1.02, -0.12, 0.84), (-0.34, 0.12, 1.02), 340, 0.012))
	b.add("light_rear", slim((-0.955, 0, 0.905), (0.012, 0.04, 0.022), 0.01, 50))
	b.add("trim", tube([(-0.86, 0, 0.91), (-0.94, 0, 0.78)], 0.012, 5))
	plate(b, -0.945, 0.74, 0.08, 0.055)
	b.pair("light_turn", lambda s: lathe([(0.02, 0.0), (0.016, 0.014), (0.002, 0.018)], 8, (-0.86, s * 0.12, 0.85), "x", -1))
	b.pair("trim", lambda s: tube([(-0.84, s * 0.03, 0.88), (-0.855, s * 0.12, 0.85)], 0.007, 4))
	b.add("trim", tube([(-0.68, 0.09, 0.93), (-0.72, 0.13, 0.99), (-0.92, 0.12, 1.0), (-0.92, -0.12, 1.0), (-0.72, -0.13, 0.99), (-0.68, -0.09, 0.93)], 0.011, 6))
	# Cadre simple berceau, bras oscillant, amortisseur unique, chaîne.
	for s in (1, -1):
		y = s * 0.095
		b.add("trim", tube([(0.4, s * 0.03, 0.96), (0.32, y, 0.66), (0.2, y, 0.36), (-0.14, y, 0.36), (-0.2, y, 0.66), (-0.62, s * 0.06, 0.9)], 0.018, 7), tube([(0.38, s * 0.03, 1.0), (-0.12, y, 0.86), (-0.6, s * 0.06, 0.89)], 0.016, 7))
		b.add("alloy", tube([(-0.17, s * 0.1, 0.45), (-0.44, s * 0.105, 0.42), (B, s * 0.09, R)], 0.026, 8), lathe([(0.04, 0.0), (0.034, 0.014), (0.002, 0.018)] if s > 0 else [(0.002, -0.018), (0.034, -0.014), (0.04, 0.0)], 12, (B, s * 0.105, R), "y"))
	b.add("livery_b", tube([(-0.17, 0, 0.5), (-0.28, 0, 0.82)], 0.04, 10))
	b.add("trim", tube([(-0.17, 0, 0.5), (-0.28, 0, 0.82)], 0.024, 8), tube([(B, 0.08, R + 0.08), (-0.12, 0.08, 0.48)], 0.009, 4), tube([(B, 0.08, R - 0.08), (-0.12, 0.08, 0.4)], 0.009, 4))
	b.add("metal", lathe([(0.09, -0.005), (0.095, 0.0), (0.09, 0.005), (0.03, 0.005)], 18, (B, 0.08, R), "y"), lathe([(0.085, -0.004), (0.09, 0.0), (0.085, 0.004), (0.05, 0.004)], 18, (B, -0.075, R), "y", -1))
	# Moteur monocylindre droit, ailettes, sabot de protection.
	b.add("metal", S(union(ellipsoid((0.05, 0, 0.46), (0.17, 0.125, 0.11)), box((-0.03, 0, 0.45), (0.12, 0.11, 0.07), 0.05), k=0.05), (-0.2, -0.17, 0.32), (0.28, 0.17, 0.62), 420))
	for s in (1, -1):
		prof = [(0.08, 0.0), (0.078, 0.018), (0.05, 0.028), (0.002, 0.029)]
		b.add("alloy", lathe(prof if s > 0 else [(r, -h) for r, h in reversed(prof)], 16, (0.03, s * 0.12, 0.45), "y"))
	b.add("trim", tube([(0.08, 0, 0.54), (0.12, 0, 0.76)], 0.06, 10))
	for i in range(6):
		b.add("metal", turned(slim((0, 0, 0), (0.085, 0.092, 0.0065), 0.005, 40), "y", 10).moved(0.085 + 0.0065 * i, 0, 0.565 + 0.032 * i))
	b.add("alloy", turned(slim((0, 0, 0), (0.07, 0.08, 0.028), 0.018, 50), "y", 10).moved(0.128, 0, 0.77))
	guard = both(lambda p: np.abs(p[..., 2] - 0.335 - 1.6 * p[..., 1] ** 2 - 0.9 * np.maximum(p[..., 0] - 0.16, 0)) - 0.01, lambda p: np.hypot(np.maximum(np.abs(p[..., 0] - 0.06) - 0.2, 0), np.maximum(np.abs(p[..., 1]) - 0.09, 0)) - 0.03, 0.008)
	b.add("alloy", S(guard, (-0.22, -0.14, 0.3), (0.34, 0.14, 0.56), 240, 0.012))
	# Échappement haut, le long de la selle, avec sa grille.
	b.add("chrome", tube(bezier([(0.18, -0.03, 0.7), (0.32, -0.08, 0.68), (0.24, -0.15, 0.56), (0.0, -0.145, 0.62), (-0.24, -0.135, 0.7)], 13), 0.021, 8))
	b.add("metal", tube([(-0.22, -0.135, 0.69), (-0.27, -0.14, 0.705), (-0.62, -0.155, 0.82), (-0.66, -0.156, 0.833)], 0.05, 11))
	b.add("trim", lathe([(0.026, 0.0), (0.02, 0.005), (0.002, 0.001)], 10, (-0.668, -0.157, 0.836), "x", -1), slim((-0.42, -0.2, 0.755), (0.1, 0.006, 0.026), 0.005, 30))
	b.pair("trim", lambda s: tube([(-0.06, s * 0.1, 0.42), (-0.06, s * 0.21, 0.42)], 0.017, 6))
	b.kick((-0.08, 0.1, 0.4), (-0.22, 0.26, 0.04))
	# — Longue fourche à soufflets, garde-boue haut en bec, plaque-phare, guidon large à protège-mains.
	d = V(np.sin(np.radians(26)), 0, -np.cos(np.radians(26)))
	top = V(0.345, 0, 1.15)
	for s in (1, -1):
		y = V(0, s * 0.098, 0)
		b.turn("metal", tube([tuple(top + y), tuple(top + y + d * 0.46)], 0.021, 8), tube([tuple(top + y + d * 0.62), tuple(V(F, 0, R) + y)], 0.024, 8))
		for i in range(5):
			b.turn("trim", tube([tuple(top + y + d * (0.42 + 0.045 * i)), tuple(top + y + d * (0.44 + 0.045 * i)), tuple(top + y + d * (0.46 + 0.045 * i))], [0.024, 0.034, 0.024][1] if False else 0.032, 8))
		b.turn("metal", lathe([(0.036, 0.0), (0.03, 0.014), (0.002, 0.018)] if s > 0 else [(0.002, -0.018), (0.03, -0.014), (0.036, 0.0)], 12, (F, s * 0.108, R), "y"))
	b.turn("metal", lathe([(0.1, -0.003), (0.105, 0.0), (0.1, 0.003), (0.05, 0.003)], 18, (F, 0.06, R), "y"))
	for t in (0.02, 0.2):
		b.turn("trim", turned(slim((0, 0, 0), (0.045, 0.13, 0.016), 0.012, 60), "y", -26).moved(*(top + d * t)))
	beak = both(lambda p: np.abs(p[..., 2] - 0.835 + 0.5 * (p[..., 0] - 0.72) ** 2 * np.where(p[..., 0] > 0.72, 1.2, 0.5) + 2.2 * p[..., 1] ** 2) - 0.012, lambda p: np.hypot(np.maximum(np.abs(p[..., 0] - 0.74) - 0.27, 0), np.maximum(np.abs(p[..., 1]) - 0.055 + 0.03 * np.clip((p[..., 0] - 0.72) * 3, 0, 1), 0)) - 0.03, 0.01)
	b.turn("paint", S(beak, (0.4, -0.12, 0.7), (1.08, 0.12, 0.88), 420, 0.012))
	mask = both(ellipsoid((0.46, 0, 1.03), (0.1, 0.13, 0.165)), lambda p: 0.44 - p[..., 0] + 0.35 * (p[..., 2] - 1.03), 0.03)
	b.turn("paint", S(mask, (0.36, -0.17, 0.84), (0.6, 0.17, 1.22), 460, 0.011))
	headlamp(b.turn, 0.545, 1.0, 0.07, depth=0.03, bowl="trim")
	b.turn("trim", tube(bezier([(0.21, -0.39, 1.17), (0.29, -0.22, 1.2), (0.33, -0.07, 1.17), (0.33, 0.07, 1.17), (0.29, 0.22, 1.2), (0.21, 0.39, 1.17)], 16), 0.014, 7), tube([(0.3, -0.17, 1.195), (0.3, 0.17, 1.195)], 0.009, 5), slim((0.36, 0, 1.215), (0.02, 0.055, 0.03), 0.014, 50))
	b.turn2("seat", lambda s: tube([(0.25, s * 0.28, 1.19), (0.21, s * 0.395, 1.17)], 0.022, 8))
	for s in (1, -1):
		shell_ = both(ellipsoid((0.27, s * 0.335, 1.16), (0.085, 0.115, 0.075)), lambda p: 0.292 - p[..., 0], 0.012)
		shell_ = cut(shell_, ellipsoid((0.25, s * 0.335, 1.16), (0.088, 0.12, 0.08)), 0.006)
		b.turn("paint2", S(shell_, (0.22, min(s * 0.2, s * 0.47), 1.05), (0.38, max(s * 0.2, s * 0.47), 1.27), 240, 0.009))
	b.done({"length": 2.02, "width": 0.84, "wheel": "chevrette", "seat": [-0.2, 0.965, 0], "grip": [0.225, 1.175, 0.34], "pegs": [-0.06, 0.44, 0.18], "lean": 0.18,
		"engine": [0.08, 0.6, 0], "exhaust": [-0.67, 0.836, 0.157], "stand": 0.2, "lid": [-0.62, 1.0]})


# ————————————————————— Les roues —————————————————————

def knobbly(r, w):
	"""Pneu à crampons : un boudin, et trois rangées de pavés."""
	p = [("rubber", lathe([(r - w * 1.15, -w * 0.32), (r - w * 0.7, -w * 0.55), (r - w * 0.15, -w * 0.42), (r - 0.012, 0), (r - w * 0.15, w * 0.42), (r - w * 0.7, w * 0.55), (r - w * 1.15, w * 0.32)], 26, axis="y"))]
	n = 22
	for i in range(n):
		a = 360.0 * i / n
		p.append(("rubber", turned(slim((r - 0.012, 0, 0), (0.013, w * 0.17, r * 0.075), 0.006, 24), "y", a)))
		for s in (1, -1):
			p.append(("rubber", turned(slim((r - 0.026, s * w * 0.4, 0), (0.014, w * 0.14, r * 0.07), 0.006, 24), "y", a + 180.0 / n)))
	return p


def cast(r, w, arms, hub):
	"""Roue de route : pneu rond, jante à bâtons."""
	q = r * 0.7
	p = [("rubber", lathe([(q, -w * 0.42), (r * 0.86, -w * 0.52), (r * 0.955, -w * 0.4), (r, 0), (r * 0.955, w * 0.4), (r * 0.86, w * 0.52), (q, w * 0.42)], 30, axis="y"))]
	p.append(("alloy", lathe([(q * 0.88, -w * 0.3), (q, -w * 0.42), (q * 1.02, -w * 0.44), (q * 1.02, w * 0.44), (q, w * 0.42), (q * 0.88, w * 0.3)], 26, axis="y")))
	p.append(("alloy", lathe([(q * 0.88, -w * 0.3), (q * 0.86, 0), (q * 0.88, w * 0.3)], 26, axis="y", sign=1)))
	for i in range(arms):
		a = 2 * np.pi * i / arms
		p.append(("alloy", tube([(np.cos(a + 0.25) * hub * 0.6, 0, np.sin(a + 0.25) * hub * 0.6), (np.cos(a) * q * 0.9, 0, np.sin(a) * q * 0.9)], r * 0.055, 6)))
	p.append(("metal", lathe([(0.002, -w * 0.5), (hub * 0.7, -w * 0.48), (hub, -w * 0.2), (hub, w * 0.2), (hub * 0.7, w * 0.48), (0.002, w * 0.5)], 14, axis="y")))
	return p


def wheels():
	# Libellule : petite roue pleine, flanc blanc, enjoliveur bombé.
	r, w = 0.225, 0.1
	p = [("rubber", lathe([(r * 0.6, -w * 0.42), (r * 0.8, -w * 0.52), (r * 0.94, -w * 0.42), (r, 0), (r * 0.94, w * 0.42), (r * 0.8, w * 0.52), (r * 0.6, w * 0.42)], 26, axis="y"))]
	for s in (1, -1):
		band = [(r * 0.62, 0.45 * w), (r * 0.72, 0.525 * w), (r * 0.82, 0.53 * w)]
		cap = [(r * 0.62, w * 0.44), (r * 0.5, w * 0.36), (r * 0.36, w * 0.5), (r * 0.18, w * 0.6), (0.002, w * 0.62)]
		p.append(("rim", lathe([(a, s * h) for a, h in (band if s > 0 else reversed(band))], 26, axis="y")))
		p.append(("chrome", lathe([(a, s * h) for a, h in (cap if s > 0 else reversed(cap))], 22, axis="y")))
	export("wheel_libellule", p)
	export("wheel_rascasse", cast(0.31, 0.12, 5, 0.05))
	export("wheel_rascasse2", cast(0.31, 0.165, 5, 0.06))
	r, w = 0.345, 0.095
	p = knobbly(r, w)
	p.append(("sun", lathe([(r - w * 1.1, -w * 0.34), (r - w * 1.35, -w * 0.3), (r - w * 1.4, 0), (r - w * 1.35, w * 0.3), (r - w * 1.1, w * 0.34)], 26, axis="y")))
	for i in range(18):
		a = 2 * np.pi * i / 18
		y = 0.034 * (1 if i % 2 else -1)
		p.append(("chrome", tube([(np.cos(a + 0.35) * 0.035, y, np.sin(a + 0.35) * 0.035), (np.cos(a) * (r - w * 1.36), 0, np.sin(a) * (r - w * 1.36))], 0.0042, 3)))
	p.append(("metal", lathe([(0.002, -0.055), (0.03, -0.053), (0.045, -0.035), (0.03, 0), (0.045, 0.035), (0.03, 0.053), (0.002, 0.055)], 12, axis="y")))
	export("wheel_chevrette", p)


# ————————————————————— La Dorade : jet-ski —————————————————————

def dorade():
	"""Une coque de poisson : ventre clair, dos coloré, une nageoire dorée, selle haute et guidon."""
	S = lambda f, lo, hi, tris, step=0.024: sculpt(f, lo, hi, step, tris)
	p = []
	add = lambda mat, *ms: p.extend((mat, m) for m in ms)

	def half(x):
		"""Demi-largeur du plat-bord : pleine à l'arrière, en étrave devant."""
		u = np.clip((x + 1.3) / 2.65, 0, 1)
		return 0.5 * np.sqrt(np.clip(1 - np.maximum(u - 0.3, 0) ** 2.2 * 2.05, 0.0, 1)) + 0.02
	keel = lambda x: -0.2 + 0.42 * np.clip((x - 0.35) / 1.05, 0, 1) ** 2.0
	belly = lambda q: both(lambda _: (np.abs(q[..., 1]) - half(q[..., 0]) * np.clip(0.55 + (q[..., 2] + 0.2) * 1.35, 0.3, 1.0)) * 0.8,
		both(lambda _: np.maximum(keel(q[..., 0]) + 0.28 * np.abs(q[..., 1]) - q[..., 2], q[..., 2] - 0.3 - 0.14 * np.clip(q[..., 0], 0, 1.4)) * 0.85, lambda _: np.maximum(q[..., 0] - 1.36, -1.32 - q[..., 0]), 0.05), 0.06)(q)
	add("paint3", S(lambda q: both(belly, lambda r: r[..., 2] - 0.17 - 0.14 * np.clip(r[..., 0], 0, 1.4), 0.01)(q), (-1.45, -0.6, -0.3), (1.45, 0.6, 0.5), 1200))
	deck = both(belly, lambda r: 0.17 + 0.14 * np.clip(r[..., 0], 0, 1.4) - r[..., 2], 0.01)
	nose = union(ellipsoid((0.55, 0, 0.34), (0.66, 0.3, 0.2)), ellipsoid((0.3, 0, 0.5), (0.34, 0.19, 0.22)), k=0.12)
	pod = union(box((-0.55, 0, 0.42), (0.62, 0.17, 0.2), 0.1), ellipsoid((-0.1, 0, 0.5), (0.4, 0.17, 0.17)), k=0.1)
	top_ = union(nose, pod, k=0.12)
	top_ = cut(union(deck, top_, k=0.05), mirror(box((-0.5, 0.36, 0.42), (0.75, 0.13, 0.13), 0.06)), 0.03)
	add("paint", S(top_, (-1.45, -0.6, 0.1), (1.45, 0.6, 0.8), 2300))
	# Bourrelet de choc, tapis des repose-pieds, plage arrière.
	for s in (1, -1):
		add("trim", tube([(x, s * (float(half(np.array(x))) + 0.004), 0.17 + 0.14 * max(0.0, min(x, 1.4))) for x in np.linspace(-1.28, 1.3, 16)], 0.022, 6))
		add("gloss", slim((-0.5, s * 0.33, 0.3), (0.55, 0.075, 0.012), 0.01, 60))
		for i in range(6):
			add("trim", slim((-0.92 + 0.17 * i, s * 0.33, 0.316), (0.02, 0.07, 0.006), 0.005, 24))
	add("gloss", slim((-1.17, 0, 0.315), (0.11, 0.36, 0.012), 0.01, 60))
	# Selle : deux places, un galon doré.
	seat = union(ellipsoid((-0.42, 0, 0.66), (0.34, 0.17, 0.09)), ellipsoid((-0.86, 0, 0.7), (0.24, 0.155, 0.08)), k=0.1)
	add("seat", S(seat, (-1.16, -0.22, 0.54), (-0.02, 0.22, 0.82), 700, 0.016))
	add("sun", S(union(ellipsoid((-0.42, 0, 0.615), (0.348, 0.178, 0.05)), ellipsoid((-0.86, 0, 0.64), (0.248, 0.163, 0.05)), k=0.1), (-1.16, -0.22, 0.54), (-0.02, 0.22, 0.72), 320, 0.018))
	# Nageoire dorée sur le nez, œil rond de chaque côté (un poisson, sans insister), écailles en virgules.
	fin = both(lambda q: np.hypot((q[..., 0] - 0.62 + 0.55 * (q[..., 2] - 0.5)) / 1.0, (q[..., 2] - 0.48) / 0.72) * 1.0 - 0.25, lambda q: np.abs(q[..., 1]) - 0.018, 0.012)
	add("sun", S(both(fin, lambda q: 0.46 - q[..., 2], 0.01), (0.2, -0.05, 0.42), (0.98, 0.05, 0.72), 220, 0.012))
	for s in (1, -1):
		q = march(top_, V(0.86, s * 0.7, 0.4), V(0, -s, 0)) + V(0.004, s * 0.004, 0)
		add("rim", turned(lathe([(0.052, 0.0), (0.045, 0.014), (0.002, 0.02)] if s > 0 else [(0.002, -0.02), (0.045, -0.014), (0.052, 0.0)], 14, axis="y"), "z", -28 * s).moved(*q))
		add("gloss", turned(lathe([(0.028, 0.014), (0.022, 0.024), (0.002, 0.027)] if s > 0 else [(0.002, -0.027), (0.022, -0.024), (0.028, -0.014)], 12, axis="y"), "z", -28 * s).moved(*q))
		for k in range(3):
			cx = 0.5 - 0.17 * k
			y = float(half(np.array(cx)))
			add("sun", tube([(cx + 0.06 * np.cos(a), s * (y + 0.006), 0.25 + 0.05 * np.sin(a) + 0.12 * max(0, cx)) for a in np.linspace(-1.3, 1.3, 7)], 0.015, 5))
	# Guidon sur sa colonne, tableau de bord, rétroviseurs, buse et grille arrière.
	column = cone((0.2, 0, 0.6), (0.08, 0, 0.86), 0.085, 0.06)
	add("trim", S(column, (-0.04, -0.12, 0.5), (0.34, 0.12, 0.96), 260, 0.016), slim((0.13, 0, 0.93), (0.05, 0.085, 0.035), 0.025, 70))
	add("trim", tube(bezier([(-0.04, -0.33, 0.93), (0.05, -0.2, 0.95), (0.08, 0, 0.93), (0.05, 0.2, 0.95), (-0.04, 0.33, 0.93)], 12), 0.017, 7))
	for s in (1, -1):
		add("sun", tube([(0.01, s * 0.23, 0.945), (-0.045, s * 0.345, 0.93)], 0.026, 8))
		add("trim", slim((0.42, s * 0.33, 0.58), (0.05, 0.035, 0.05), 0.02, 50), tube([(0.4, s * 0.2, 0.5), (0.42, s * 0.31, 0.56)], 0.014, 5))
	add("metal", lathe([(0.09, 0.0), (0.075, 0.09), (0.06, 0.1), (0.002, 0.06)], 14, (-1.3, 0, 0.02), "x", -1))
	add("trim", tube([(-1.32, -0.18, 0.12), (-1.4, -0.16, 0.16), (-1.4, 0.16, 0.16), (-1.32, 0.18, 0.12)], 0.016, 6))
	add("light_rear", slim((-1.335, 0, 0.24), (0.012, 0.12, 0.018), 0.01, 40))
	W._finish("car_dorade", p, {"length": 2.75, "width": 1.08, "wheels": [0, 0, 0, 0.3], "wheel": "", "seat": [-0.34, 0.74, 0], "grip": [-0.015, 0.94, 0.29], "pegs": [-0.26, 0.33, 0.33], "lean": 0.22,
		"engine": [-0.6, 0.5, 0], "exhaust": [-1.35, 0.02, 0], "doors": [], "bumpers": [], "hood": None})


JOBS = {"libellule": libellule, "rascasse": rascasse, "chevrette": chevrette, "dorade": dorade, "wheels": wheels}


def job(name):
	PARTS.clear()
	RIG.clear()
	JOBS[name]()
	return name, dict(PARTS), dict(RIG)


def main():
	import clay
	only = [n for n in os.environ.get("ONLY", "").split(",") if n]
	names = [n for n in JOBS if not only or n in only]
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
		f.write("## Mesures des deux-roues à moteur et du jet-ski : écrit par tools/blender/riders.py.\n")
		f.write("## fork : [x, y, angle de la colonne] ; grip et pegs : [x, y, écart de l'axe] ; lean : buste penché en avant.\n")
		f.write("const RIG := " + json.dumps(rig, indent="\t", sort_keys=True) + "\n")


if __name__ == "__main__":
	main()
