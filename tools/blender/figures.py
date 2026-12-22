# Personnages de Port-Mirabelle, sculptés par script dans Blender (voir clay.py).
# Lancer : tools/blender/build.sh  (ou : python figures.py <sortie.glb>)
#
# Figurines d'argile méditerranéennes : têtes aux traits marqués (nez, mâchoires, sourcils épais,
# moustaches), coiffures en vraies mèches sculptées, vêtements avec cols, revers, plis et poches,
# mains à cinq doigts, chaussures lacées. Toutes les pièces s'emboîtent dans CharacterModel :
#   head_<forme>, eyes_*, brows_*, mouth_*, beard_* <forme> ; hair_*, glasses_*, mask_* : centre de la tête ;
#   torso_<tenue>_<carrure> : au sol, sous le personnage ;
#   upper_*_l|r : épaule ; fore_*_l|r : coude (avant-bras et main) ; thigh_* : hanche ; shin_*, shoe_* : genou.
# Matériaux = couleurs choisies par le jeu : skin, eye, iris, glint, mouth, teeth, hair, brow, cloth, cloth2,
# under, rib, pants, shoe, sole, lace, leather, metal, button, tie, white, hat, band, inner, badge…
import math
import os
import sys
import multiprocessing as mp

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *  # noqa: E402,F403
import clay as C  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "characters.glb"
ONLY = os.environ.get("ONLY", "")

PARTS = {}


def put(name, pieces, around=(), dist=0.2, strength=0.85, ao=True):
	"""Range une pièce finie (ombre douce comprise) : exportée à la fin."""
	pieces = [p for p in pieces if p is not None]
	if ao:
		occlude([m for _, m in pieces], around, dist, strength)
	PARTS[name] = pieces


def above(z):
	return lambda p: z - p[..., 2]


def below(z):
	return lambda p: p[..., 2] - z


def front(x):
	return lambda p: x - p[..., 0]


# ————————————————————— Têtes —————————————————————

CRANIUM = ellipsoid((-0.012, 0, 0.03), (0.268, 0.276, 0.262))
EYE_Y, EYE_Z = 0.098, -0.012

# jaw : (centre x, z, rayons x y z) ; chin : pointe du menton ; cheek : joues ; nose : forme du nez.
HEADS = {
	"a": {"jaw": (0.03, -0.105, 0.21, 0.225, 0.15), "chin": (0.15, -0.205, 0.05), "cheek": (0.15, 0.115, -0.1, 0.08), "nose": "straight", "ear": 1.0},
	"b": {"jaw": (0.03, -0.12, 0.218, 0.248, 0.155), "chin": (0.175, -0.2, 0.075), "cheek": (0.14, 0.14, -0.13, 0.085), "nose": "big", "ear": 1.12},
	"c": {"jaw": (0.035, -0.13, 0.2, 0.198, 0.17), "chin": (0.165, -0.255, 0.05), "cheek": (0.165, 0.105, -0.075, 0.06), "nose": "long", "ear": 1.05},
	"d": {"jaw": (0.03, -0.095, 0.222, 0.265, 0.15), "chin": (0.17, -0.19, 0.045), "cheek": (0.15, 0.14, -0.105, 0.105), "nose": "button", "ear": 0.9},
	# Le héros : mâchoire carrée, pommettes hautes, joues creuses.
	"h": {"jaw": (0.035, -0.135, 0.205, 0.208, 0.165), "chin": (0.178, -0.248, 0.066), "cheek": (0.165, 0.142, -0.05, 0.062), "nose": "strong", "ear": 1.0},
	"e": {"jaw": (0.03, -0.11, 0.212, 0.24, 0.15), "chin": (0.18, -0.225, 0.05), "cheek": (0.125, 0.15, -0.155, 0.082), "nose": "droop", "ear": 1.2},
}


def nose(kind):
	if kind == "straight":
		return union(cone((0.236, 0, -0.012), (0.286, 0, -0.06), 0.03, 0.036), mirror(sphere((0.27, 0.03, -0.069), 0.021)), k=0.03)
	if kind == "strong":
		return union(cone((0.238, 0, 0.03), (0.312, 0, -0.07), 0.024, 0.031), mirror(sphere((0.276, 0.031, -0.078), 0.022)), k=0.028)
	if kind == "big":
		return union(cone((0.232, 0, 0.0), (0.32, 0, -0.058), 0.036, 0.053), mirror(sphere((0.275, 0.043, -0.07), 0.028)), k=0.03)
	if kind == "long":
		return union(cone((0.232, 0, 0.02), (0.336, 0, -0.056), 0.028, 0.031), mirror(sphere((0.285, 0.022, -0.07), 0.019)), k=0.025)
	if kind == "button":
		return ellipsoid((0.284, 0, -0.057), (0.028, 0.033, 0.026))
	return union(cone((0.232, 0, 0.012), (0.31, 0, -0.045), 0.032, 0.039), ellipsoid((0.318, 0, -0.082), (0.036, 0.04, 0.038)), mirror(sphere((0.282, 0.038, -0.078), 0.024)), k=0.03)


def ear(size):
	c = V(-0.012, 0.272, -0.035)
	R = rot("x", -12) @ rot("z", 24)
	outer = lambda p: ellipsoid((0, 0, 0), (0.042 * size, 0.02, 0.058 * size))((p - c - V(0, 0.012, 0)) @ R)
	dent = lambda p: ellipsoid((0.006, 0.02, 0.004), (0.026 * size, 0.016, 0.038 * size))((p - c - V(0, 0.012, 0)) @ R)
	return mirror(cut(outer, dent, 0.014))


def face_volume(kind, ears=True, nose_on=True):
	h = HEADS[kind]
	jx, jz, a, b, c = h["jaw"]
	cx, cy, cz, cr = h["cheek"]
	f = union(CRANIUM, ellipsoid((jx, 0, jz), (a, b, c)), k=0.13)
	f = union(f, mirror(ellipsoid((cx, cy, cz), (cr, cr, cr * 0.9))), k=0.09)
	x, z, r = h["chin"]
	f = union(f, ellipsoid((x, 0, z), (r, r * 1.25, r * 0.8)), k=0.08)
	# Orbites à peine creusées, arcade sourcilière.
	f = cut(f, mirror(ellipsoid((0.31, EYE_Y, EYE_Z), (0.052, 0.07, 0.075))), 0.05)
	f = union(f, mirror(ellipsoid((0.215, 0.095, 0.085), (0.035, 0.085, 0.022))), k=0.06)
	if kind == "h":
		# Arcade marquée, joues creusées, angle de la mâchoire.
		f = union(f, mirror(ellipsoid((0.235, 0.085, 0.066), (0.034, 0.085, 0.02))), k=0.04)
		f = cut(f, mirror(ellipsoid((0.2, 0.235, -0.15), (0.075, 0.045, 0.07))), 0.06)
		f = union(f, mirror(sphere((0.03, 0.175, -0.215), 0.045)), k=0.06)
	if kind == "e":
		# Poches sous les yeux, bajoues.
		f = union(f, mirror(ellipsoid((0.232, 0.1, -0.075), (0.02, 0.04, 0.014))), k=0.03)
	if nose_on:
		f = union(f, nose(h["nose"]), k=0.045)
	if ears:
		f = union(f, ear(h["ear"]), k=0.02)
	return f


def blush(p):
	"""Rougeur : joues, bout du nez, oreilles."""
	def spot(x, y, z, r):
		q = p.copy()
		q[..., 1] = np.abs(q[..., 1])
		return np.exp(-((q - V(x, y, z)) ** 2).sum(-1) / (r * r))
	return 0.75 * spot(0.21, 0.17, -0.095, 0.075) + 0.6 * spot(0.32, 0, -0.065, 0.045) + 0.55 * spot(-0.01, 0.3, -0.035, 0.05)


NECK = cone((-0.01, 0, -0.18), (-0.02, 0, -0.33), 0.085, 0.075)


def heads(kinds):
	for kind in kinds:
		f = face_volume(kind)
		smooth = face_volume(kind, ears=False, nose_on=False)
		full = union(f, NECK, k=0.03)
		skin = sculpt(full, (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.0115, 2300, blush)
		put("head_" + kind, [("skin", skin)], dist=0.16, strength=0.8)
		features(kind, f, smooth)


def pair(fn):
	"""Trait des deux côtés du visage."""
	a = fn(1)
	return [a, a.mirrored()]


def features(kind, f, smooth):
	y, z = EYE_Y, EYE_Z
	old = kind == "e"
	# — Yeux —
	def eye(ry=0.034, rz=0.056, iris=True, lash=False, squint=1.0):
		out = []
		for s in (1, -1):
			egg = lambda a: 1.0 + 0.05 * np.sin(a)
			out.append(("eye", dab(smooth, s * y, z, ry, rz * squint, 0.009, 0.0015, seg=22, shape=egg)))
			if iris:
				out.append(("iris", dab(smooth, s * y, z - 0.017 * squint, ry * 0.7, rz * 0.5 * squint, 0.0035, 0.0082, seg=16, rings=2)))
				out.append(("eye", dab(smooth, s * y, z - 0.004, ry * 0.42, rz * 0.46 * squint, 0.002, 0.0112, seg=12, rings=2)))
			# Reflets : tous les deux du même côté, comme une vraie lumière.
			out.append(("glint", dab(smooth, s * y + 0.011, z + 0.024 * squint, 0.0105, 0.014 * squint, 0.002, 0.0122, seg=12, rings=2)))
			out.append(("glint", dab(smooth, s * y - 0.012, z - 0.022 * squint, 0.005, 0.006, 0.001, 0.0118, seg=8, rings=1)))
			if lash:
				out.append(("eye", stroke(smooth, [(s * (y - 0.036), z + 0.022), (s * (y - 0.012), z + 0.075 * squint), (s * (y + 0.03), z + 0.062 * squint), (s * (y + 0.06), z + 0.038)], 0.0085, 0.006, 0.004, 12, 4, (0.3, 0.12))))
				out.append(("eye", stroke(smooth, [(s * (y + 0.032), z + 0.02), (s * (y + 0.048), z + 0.02), (s * (y + 0.06), z + 0.016)], 0.006, 0.004, 0.003, 6, 4, (0.6, 0.1))))
		return out
	# Regard d'adulte : blanc de l'œil, iris, paupière qui coupe le haut.
	def adult(open_=1.0, lash=0.0):
		out = []
		almond = lambda a: 1.0 - 0.16 * np.abs(np.sin(2 * a))
		for s in (1, -1):
			out.append(("eye", dab(smooth, s * y, z + 0.003, 0.055, 0.036 * open_, 0.004, 0.0008, seg=22, shape=almond, tilt=-s * 4)))
			out.append(("eyewhite", dab(smooth, s * y, z - 0.002, 0.049, 0.029 * open_, 0.0035, 0.0036, seg=22, shape=almond, tilt=-s * 4)))
			out.append(("iris", dab(smooth, s * y, z + 0.001, 0.027, 0.0265 * min(1, open_ + 0.1), 0.0025, 0.0066, seg=16, rings=2)))
			out.append(("eye", dab(smooth, s * y, z + 0.002, 0.0145, 0.0155, 0.0015, 0.0088, seg=12, rings=2)))
			out.append(("glint", dab(smooth, s * y + 0.009, z + 0.011, 0.007, 0.0075, 0.001, 0.0102, seg=8, rings=1)))
			lid = [(s * (y - 0.053), z - 0.002), (s * (y - 0.018), z + 0.033 * open_), (s * (y + 0.022), z + 0.032 * open_), (s * (y + 0.06), z + 0.001 + lash)]
			out.append(("eye", stroke(smooth, lid, 0.0085 + lash * 0.3, 0.006, 0.0065, 14, 4, (0.35, 0.3))))
		return out
	put("eyes_adult_" + kind, adult(), ao=False)
	put("eyes_adultlash_" + kind, adult(1.06, 0.012), ao=False)
	put("eyes_adulthalf_" + kind, adult(0.76), ao=False)
	put("eyes_open_" + kind, eye(), ao=False)
	put("eyes_lash_" + kind, eye(0.035, 0.057, True, True), ao=False)
	# Œil mi-clos : une paupière de peau couvre le haut.
	lid = [("skin", dab(smooth, s * y, z + 0.034, 0.042, 0.032, 0.014, 0.004, seg=18, tilt=-s * 6)) for s in (1, -1)]
	fold = [("eye", stroke(smooth, [(s * (y - 0.038), z + 0.004), (s * y, z + 0.013), (s * (y + 0.042), z + 0.002)], 0.0055, 0.004, 0.012, 10, 4)) for s in (1, -1)]
	put("eyes_half_" + kind, eye() + lid + fold, ao=False)
	# Yeux plissés de sourire.
	happy = pair(lambda s: stroke(smooth, [(y - 0.045, z - 0.018), (y - 0.018, z + 0.03), (y + 0.02, z + 0.03), (y + 0.05, z - 0.016)], 0.0105, 0.007, 0.002, 14, 5, (0.3, 0.2)))
	put("eyes_happy_" + kind, [("eye", m) for m in happy], ao=False)
	# — Sourcils —
	bz = z + 0.098
	shapes = {
		"soft": ([(y - 0.045, bz - 0.006), (y - 0.01, bz + 0.016), (y + 0.055, bz - 0.006)], 0.0135, 0.012, (0.75, 0.2)),
		"thick": ([(y - 0.056, bz - 0.01), (y - 0.01, bz + 0.012), (y + 0.068, bz + 0.002)], 0.0215, 0.02, (0.85, 0.35)),
		"stern": ([(y - 0.062, bz - 0.03), (y - 0.005, bz + 0.002), (y + 0.068, bz + 0.022)], 0.021, 0.02, (0.9, 0.3)),
		"hard": ([(y - 0.056, bz - 0.022), (y - 0.005, bz - 0.006), (y + 0.066, bz - 0.004)], 0.017, 0.016, (0.85, 0.3)),
		"thin": ([(y - 0.045, bz + 0.004), (y, bz + 0.03), (y + 0.056, bz)], 0.008, 0.007, (0.6, 0.15)),
		"worried": ([(y - 0.05, bz + 0.018), (y, bz + 0.012), (y + 0.06, bz - 0.022)], 0.0135, 0.012, (0.7, 0.2)),
		"bushy": ([(y - 0.06, bz - 0.016), (y - 0.005, bz + 0.014), (y + 0.08, bz - 0.03)], 0.027, 0.028, (0.7, 0.3)),
	}
	for name, (pts, w, t, tp) in shapes.items():
		put("brows_%s_%s" % (name, kind), [("brow", m) for m in pair(lambda s: stroke(smooth, pts, w, t, 0.001, 12, 7, tp))], ao=False)
	# — Bouches — (un trait net, commissures marquées ; rides du sourire chez les anciens)
	nz = {"straight": -0.1, "big": -0.112, "long": -0.108, "button": -0.092, "droop": -0.132, "strong": -0.118}[HEADS[kind]["nose"]]
	mz = nz - 0.042
	lines = []
	if old:
		lines = [("line", m) for m in pair(lambda s: stroke(smooth, [(0.052, nz + 0.02), (0.085, nz - 0.02), (0.1, mz - 0.03)], 0.0042, 0.001, 0.0012, 10, 4))]
		lines += [("line", m) for m in pair(lambda s: stroke(smooth, [(y + 0.055, z + 0.004), (y + 0.075, z + 0.012), (y + 0.092, z + 0.012)], 0.0035, 0.001, 0.0012, 6, 4))]
		lines += [("line", m) for m in pair(lambda s: stroke(smooth, [(y + 0.056, z - 0.018), (y + 0.075, z - 0.026), (y + 0.09, z - 0.036)], 0.0035, 0.001, 0.0012, 6, 4))]
		lines += [("line", stroke(smooth, [(-0.07, bz + 0.052), (0, bz + 0.06), (0.07, bz + 0.052)], 0.0038, 0.001, 0.0012, 12, 4))]
	def lip(pts, w=0.0072):
		return ("mouth", stroke(smooth, pts, w, 0.0025, 0.0015, 16, 5, (0.35, 0.35)))
	corner = lambda s, yy, zz, up: ("mouth", stroke(smooth, [(s * (yy - 0.006), zz - 0.008 * up), (s * (yy + 0.004), zz), (s * (yy + 0.006), zz + 0.012 * up)], 0.005, 0.002, 0.0015, 6, 4))
	put("mouth_smile_" + kind, [lip([(-0.058, mz + 0.008), (-0.025, mz - 0.022), (0.025, mz - 0.022), (0.058, mz + 0.008)]), corner(1, 0.058, mz + 0.008, 1), corner(-1, 0.058, mz + 0.008, 1)] + lines, ao=False)
	put("mouth_flat_" + kind, [lip([(-0.045, mz - 0.004), (0, mz + 0.003), (0.045, mz - 0.004)])] + lines, ao=False)
	put("mouth_frown_" + kind, [lip([(-0.056, mz - 0.022), (-0.022, mz + 0.012), (0.022, mz + 0.012), (0.056, mz - 0.022)], 0.008)] + lines, ao=False)
	put("mouth_smirk_" + kind, [lip([(-0.04, mz - 0.01), (0.0, mz - 0.014), (0.03, mz - 0.008), (0.062, mz + 0.016)]), corner(1, 0.062, mz + 0.016, 1)] + lines, ao=False)
	# Grand sourire : bouche ouverte en demi-lune, dents, langue.
	def moon(a):
		# Demi-lune : bord du haut presque droit.
		s_ = np.sin(a)
		return np.where(s_ > 0, 0.16 / np.maximum(np.sqrt(0.16 ** 2 * np.cos(a) ** 2 + s_ ** 2), 0.16), 1.0)
	put("mouth_grin_" + kind, [("mouth", dab(smooth, 0, mz, 0.06, 0.05, 0.003, 0.001, seg=28, shape=moon)),
		("teeth", dab(smooth, 0, mz - 0.004, 0.044, 0.0085, 0.002, 0.0045, seg=20, rings=2)),
		("tongue", dab(smooth, 0, mz - 0.034, 0.026, 0.0105, 0.002, 0.004, seg=14, rings=2))] + lines, ao=False)
	# Lèvres maquillées.
	put("mouth_lips_" + kind, [("lips", dab(smooth, 0, mz - 0.001, 0.036, 0.0165, 0.007, 0.001, seg=22, shape=lambda a: 1 - 0.22 * np.exp(-((a - math.pi / 2) / 0.3) ** 2))),
		lip([(-0.036, mz + 0.004), (-0.012, mz - 0.005), (0.012, mz - 0.005), (0.036, mz + 0.004)], 0.0032)] + lines, ao=False)
	# — Barbes et moustaches —
	base = face_volume(kind, ears=False, nose_on=False)
	mus = mirror(union(lock([(0.262, 0.004, nz - 0.004), (0.292, 0.05, nz - 0.012), (0.262, 0.105, nz - 0.036), (0.23, 0.142, nz - 0.012)], 0.03, tip=0.2, root=0.8), k=0.01))
	mus_m = sculpt(bump(mus, lambda p: 0.0025 * np.sin(p[..., 2] * 260 + p[..., 1] * 90)), (0.1, -0.2, nz - 0.12), (0.38, 0.2, nz + 0.07), 0.0075, 620)
	put("beard_moustache_" + kind, [("hair", mus_m)], [])
	thick = mirror(union(lock([(0.27, 0.0, nz - 0.008), (0.29, 0.045, nz - 0.018), (0.255, 0.09, nz - 0.06)], 0.031, tip=0.35, root=0.9), k=0.01))
	thick_m = sculpt(bump(thick, lambda p: 0.0025 * np.sin(p[..., 1] * 240)), (0.1, -0.2, nz - 0.14), (0.38, 0.2, nz + 0.07), 0.0075, 480)
	put("beard_brush_" + kind, [("hair", thick_m)], [])
	# Barbe pleine : suit la mâchoire, contour net sur la joue, mèches au menton.
	def edge(p):
		ay = np.abs(p[..., 1])
		return p[..., 2] - np.where(p[..., 0] > 0.02, mz + 0.018 + np.clip(ay - 0.06, 0, 1) * 0.62, 0.02)
	def beard(t, drop, back=-0.03):
		g = both(grow(base, t), edge, 0.03)
		g = both(g, front(back), 0.03)
		hole = ellipsoid((0.27, 0, mz + 0.004), (0.12, 0.05, 0.022))
		tips = [lock([(0.17, yy, -0.2), (0.225, yy * 1.05, -0.255), (0.205, yy * 0.6, -0.27 - drop * (1 - abs(yy) * 5))], 0.05, tip=0.25) for yy in (-0.1, -0.05, 0.0, 0.05, 0.1)]
		g = union(g, *tips, k=0.02)
		g = cut(g, hole, 0.02)
		return union(bump(g, lambda p: 0.004 * np.sin(np.arctan2(p[..., 1], p[..., 0] + 0.02) * 34 + 6 * p[..., 2])), thick, k=0.012)
	m = sculpt(beard(0.022, 0.03), (-0.1, -0.33, -0.42), (0.38, 0.33, 0.06), 0.0105, 1500)
	put("beard_full_" + kind, [("hair", m)], [])
	# Barbe de trois jours : à fleur de peau, plus sombre que la peau.
	low_ = lambda p: edge(p) + 0.012 + 0.2 * np.clip(np.abs(p[..., 1]) - 0.1, 0, 1)
	st = both(both(grow(base, 0.0032), low_, 0.002), front(-0.02), 0.004)
	lip_up = both(grow(base, 0.0032), lambda p: np.maximum(np.abs(p[..., 2] - (nz + mz) / 2 - 0.004) - 0.026, np.abs(p[..., 1]) - 0.105), 0.006)
	st = cut(union(st, lip_up), ellipsoid((0.27, 0, mz - 0.002), (0.12, 0.054, 0.016)), 0.006)
	put("beard_stubble_" + kind, [("stubble", sculpt(st, (-0.1, -0.33, -0.36), (0.38, 0.33, 0.06), 0.0095, 1500, lambda p: np.clip(-np.minimum(np.maximum(low_(p), -0.025 - p[..., 0]), np.maximum(np.abs(p[..., 2] - (nz + mz) / 2 - 0.004) - 0.03, np.abs(p[..., 1]) - 0.11)) / 0.05, 0, 1)))], [])
	m = sculpt(beard(0.045, 0.13), (-0.1, -0.36, -0.52), (0.4, 0.36, 0.06), 0.0115, 1500)
	put("beard_long_" + kind, [("hair", m)], [])
	goat = union(ellipsoid((0.215, 0, mz - 0.075), (0.05, 0.058, 0.045)), lock([(0.22, 0, mz - 0.07), (0.245, 0, mz - 0.12), (0.225, 0, mz - 0.16)], 0.036, tip=0.25), k=0.02)
	put("beard_goatee_" + kind, [("hair", sculpt(goat, (0.1, -0.1, -0.4), (0.33, 0.1, -0.12), 0.008, 260))], [])


# ————————————————————— Coiffures —————————————————————

def sph(az, el, r=1.0):
	"""Point du crâne : az (0 = devant, 90 = gauche), el (90 = sommet) ; r = 1 à la surface."""
	a, e = math.radians(az), math.radians(el)
	d = V(math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))
	return tuple(V(-0.012, 0, 0.03) + d * V(0.268, 0.276, 0.262) * r)


def hairline(front_z=0.15, side_z=0.02, back_z=-0.17, ear_az=78):
	"""Bord bas des cheveux selon l'angle autour de la tête."""
	def f(p):
		a = np.degrees(np.abs(np.arctan2(p[..., 1], p[..., 0] + 0.012)))
		return np.interp(a, [0, 35, ear_az - 14, ear_az, ear_az + 18, ear_az + 34, 180], [front_z, front_z - 0.012, side_z + 0.05, side_z - 0.05, side_z, back_z, back_z]) - p[..., 2]
	return f


def scalp(t=0.018, **kw):
	return both(shell(CRANIUM, -0.02, t), hairline(**kw), 0.02)


def strands(f, amp=0.0035, freq=30, twist=3.0):
	"""Fins sillons qui suivent la chute des cheveux depuis le sommet."""
	def rel(p):
		a = np.arctan2(p[..., 1], p[..., 0] + 0.05)
		return amp * np.sin(a * freq + twist * p[..., 2] * 9) * np.clip((0.3 - p[..., 2]) * 8, 0, 1)
	return bump(f, rel)


HBOX = ((-0.46, -0.44, -0.5), (0.46, 0.44, 0.52))


def hair_mesh(f, tris=2300, lo=None, hi=None, step=0.0115):
	return sculpt(f, lo or HBOX[0], hi or HBOX[1], step, tris, soft=0.009)


def rnd(seed):
	return np.random.RandomState(seed)


def hair_tousled():
	"""Le héros : épi au vent, grosses mèches jetées sur le côté, nuque qui rebique."""
	L = []
	# Mèches du front : partent de l'épi (à droite) et balaient vers la gauche.
	fr = [(-52, 40, 26, 0.062), (-30, 34, 20, 0.07), (-6, 33, 26, 0.074), (18, 36, 30, 0.07), (42, 34, 24, 0.062)]
	for az, dz, drop, r in fr:
		L.append(lock([sph(-150, 82, 1.06), sph(az - 34, 72, 1.32), sph(az - 6, 48, 1.3), sph(az + 14, drop, 1.13)], r, n=11, tip=0.1))
	# Épi dressé, signature de la silhouette.
	L.append(lock([sph(-20, 70, 1.05), sph(-24, 78, 1.42), sph(20, 80, 1.62), sph(48, 62, 1.52)], 0.058, n=11, tip=0.06))
	L.append(lock([sph(-60, 72, 1.05), sph(-66, 74, 1.36), sph(-80, 60, 1.52)], 0.05, n=9, tip=0.06))
	# Côtés et arrière, en deux rangs qui se recouvrent.
	for az in (72, 100, 128, 156, 184, 212, 240, 268, 292):
		L.append(lock([sph(az, 78, 1.04), sph(az, 48, 1.22), sph(az + 8, 14, 1.17), sph(az + 16, -8, 1.2)], 0.066, n=10, tip=0.12))
	for az in (112, 138, 164, 190, 216, 244):
		L.append(lock([sph(az, 18, 1.0), sph(az, -8, 1.12), sph(az + 6, -34, 1.02), sph(az + 14, -50, 1.24)], 0.056, n=9, tip=0.08))
	for s in (1, -1):
		L.append(lock([sph(s * 70, 30, 1.0), sph(s * 74, 4, 1.09), sph(s * 70, -14, 1.03)], 0.034, n=7, tip=0.15))
	return strands(union(scalp(0.022), *L, k=0.006), 0.0018, 46)


def hair_crop():
	"""Le héros : court et dru sur les côtés, dessus plus long ramené en avant et de travers."""
	L = []
	r_ = rnd(8)
	for row, (el0, el1, n) in enumerate(((34, 17, 8), (52, 36, 7), (70, 54, 6))):
		for i in range(n):
			az = -62 + 124 * i / (n - 1) + r_.uniform(-5, 5)
			az *= 1.0 + row * 0.25
			tilt = 14 + r_.uniform(-5, 7)
			L.append(lock([sph(az - 6, el0 + 20, 1.03), sph(az, el0 + 6, 1.17 + r_.uniform(0, 0.04)), sph(az + tilt, el1, 1.13 + r_.uniform(0, 0.05))], 0.05, n=8, tip=0.14))
	for az in range(76, 290, 20):
		L.append(lock([sph(az, 84, 1.03), sph(az, 60, 1.12), sph(az + 8, 26, 1.03)], 0.054, n=8, tip=0.2))
	return strands(union(*L, k=0.007), 0.0018, 44)


def fade():
	"""Côtés et nuque presque ras sous la coupe du héros."""
	return bump(both(grow(CRANIUM, 0.011), hairline(0.185, 0.0, -0.14), 0.006), lambda p: 0.0012 * noise3(p, 170))


def hair_side():
	"""Coupe nette, raie sur le côté, volume plaqué."""
	L = []
	for i, (az, r) in enumerate([(58, 0.05), (36, 0.06), (12, 0.066), (-14, 0.066), (-40, 0.056)]):
		L.append(lock([sph(70, 60 + i * 3, 1.05), sph(40 - i * 14, 66, 1.22), sph(az - 34, 50, 1.2), sph(az - 60, 28, 1.08)], r, n=10, tip=0.2))
	for az in range(96, 270, 22):
		L.append(lock([sph(az, 76, 1.03), sph(az, 40, 1.13), sph(az, 2, 1.09), sph(az, -26, 1.04)], 0.055, n=9, tip=0.3))
	f = union(scalp(0.024, front_z=0.165), *L, k=0.009)
	return strands(cut(f, lock([sph(66, 26, 1.12), sph(76, 58, 1.17), sph(120, 80, 1.18)], 0.012), 0.012), 0.002, 50)


def hair_quiff():
	"""Banane gominée, tempes rases."""
	L = [lock([sph(az * 1.5, 34, 1.0), sph(az * 1.5, 44, 1.42), sph(az * 1.6, 74, 1.5), sph(180 - az, 70, 1.2), sph(180 - az * 0.6, 40, 1.06)], 0.062, n=13, tip=0.35) for az in (-36, -18, 0, 18, 36)]
	L += [lock([sph(az, 72, 1.05), sph(az, 40, 1.12), sph(az + 4, 4, 1.05), sph(170, -24, 1.06)], 0.05, n=9, tip=0.3) for az in (100, 125, 150, 180, 210, 235, 260)]
	return strands(union(scalp(0.014), *L, k=0.009), 0.002, 38)


def hair_curly():
	"""Grosse masse frisée : boucles en ressort serrées sur un volume rond."""
	puff = both(grow(CRANIUM, 0.07), hairline(0.135, -0.03, -0.17), 0.05)
	n = 120
	L = []
	r_ = rnd(4)
	for i in range(n):
		z = 1 - 2 * (i + 0.5) / n
		az = (i * 137.508) % 360
		el = math.degrees(math.asin(z))
		a180 = abs((az + 180) % 360 - 180)
		if (a180 < 62 and el < 22) or (a180 < 95 and el < -2) or el < -42:
			continue
		R = 1.27 + r_.uniform(-0.03, 0.05)
		w = 6.5
		# Petite boucle en virgule.
		L.append(lock([sph(az - w, el - w * 0.6, R - 0.06), sph(az + w, el - w, R + 0.05), sph(az + w * 1.2, el + w * 1.3, R + 0.07), sph(az - w * 0.8, el + w, R + 0.02)], 0.036, n=7, tip=0.45, root=0.6))
	return union(puff, *L, k=0.01)


def hair_buzz():
	return bump(both(grow(CRANIUM, 0.013), hairline(0.155, 0.0, -0.15), 0.006), lambda p: 0.0012 * noise3(p, 190))


def hair_bald():
	"""Couronne de cheveux autour d'un crâne lisse."""
	L = []
	for s in (1, -1):
		for az, el in ((80, 14), (100, 12), (122, 8), (146, 6), (170, 4)):
			L.append(lock([sph(s * az, el + 12, 1.0), sph(s * (az + 4), el, 1.14), sph(s * (az + 14), el - 18, 1.12), sph(s * (az + 20), el - 34, 1.04)], 0.052, n=8, tip=0.25))
	return strands(union(*L, k=0.02), 0.002, 44)


def bun_base(pull=(180, 40), t=0.026, front_z=0.15):
	"""Cheveux tirés en arrière vers un point (chignon, queue de cheval)."""
	L = []
	for az in list(range(-60, 61, 15)):
		L.append(lock([sph(az, 33 - abs(az) * 0.22, 1.0), sph(az, 60, 1.13), sph(180, 80, 1.12), sph(*pull, 1.05)], 0.05, n=10, tip=0.6))
	for s in (1, -1):
		for az, el in ((76, 10), (96, -8), (118, -26), (142, -36), (166, -40)):
			L.append(lock([sph(s * az, el, 1.0), sph(s * (az + 16), el + 14, 1.1), sph(s * 160, (el + pull[1]) / 2 + 6, 1.1), sph(*pull, 1.03)], 0.046, n=9, tip=0.6))
	return union(scalp(t, front_z=front_z), *L, k=0.016)


def coil(c, R, r, turns=2.2, rise=0.03):
	"""Chignon enroulé."""
	pts = []
	n = 26
	for i in range(n):
		k = i / (n - 1)
		a = k * turns * 2 * math.pi
		rr = R * (1 - 0.75 * k)
		pts.append((c[0] + math.cos(a) * rr * 0.8 - 0.5 * rise * k * 2, c[1] + math.sin(a) * rr, c[2] + rise * k * 2 + 0.25 * R * math.cos(a) * 0.2))
	return union(*[cone(pts[i], pts[i + 1], r * (1 - 0.35 * i / n), r * (1 - 0.35 * (i + 1) / n)) for i in range(n - 1)], sphere(c, R * 0.7), k=0.008)


def hair_bun():
	c = sph(180, 66, 1.3)
	wisps = [lock([sph(s * 62, 26, 1.02), sph(s * 72, 4, 1.12), sph(s * 66, -20, 1.08)], 0.022, n=7, tip=0.1) for s in (1, -1)]
	return strands(union(bun_base((180, 62)), coil(c, 0.105, 0.052, 2.2, 0.05), *wisps, k=0.012), 0.002, 40)


def hair_ponytail():
	b = sph(180, 38, 1.12)
	L = [lock([b, (b[0] - 0.14, dy * 0.5, b[2] + 0.07), (b[0] - 0.2, dy, b[2] - 0.12), (b[0] - 0.12, dy * 1.5, b[2] - 0.36)], 0.072, n=11, tip=0.1, root=0.45) for dy in (-0.055, 0.0, 0.055)]
	bangs = [lock([sph(20, 70, 1.05), sph(az + 18, 54, 1.22), sph(az, 32, 1.16), sph(az - 8, 18, 1.09)], 0.05, n=9, tip=0.12) for az in (-42, -20, 4, 28)]
	return strands(union(bun_base((180, 40)), *L, *bangs, k=0.012), 0.002, 40)


def hair_long(wave=0.0, end=-0.44, side_part=True):
	"""Longs cheveux en rideau, raie de côté, pointes qui rentrent."""
	L = []
	r_ = rnd(9)
	for s in (1, -1):
		for i, az in enumerate((66, 84, 102, 122, 142, 162, 180)):
			x0, y0, _ = sph(s * az, 0, 1.17)
			top = sph(24 if side_part else 0, 80, 1.06)
			w = wave * (1 if i % 2 else -1)
			zb = end + r_.uniform(-0.02, 0.02) + (0.07 if az < 80 else 0)
			L.append(lock([top, sph(s * az * 0.9, 58, 1.2), (x0 * 0.98, y0 * 1.02, 0.0), (x0 * 0.94 + w, y0 * 0.98 + w * 0.6, -0.18), (x0 * 0.92 - w, y0 * 0.84 - w * 0.6, (end - 0.18) / 2 - 0.05), (x0 * 0.72, y0 * 0.66, zb)], 0.066, n=14, tip=0.25, peak=0.5))
	# Mèches du front ouvertes de part et d'autre de la raie.
	for az, r in ((58, 0.05), (40, 0.05)):
		L.append(lock([sph(24, 72, 1.05), sph(az - 6, 50, 1.2), sph(az + 10, 26, 1.13), sph(az + 22, 0, 1.1)], r, n=9, tip=0.2))
	for az, r in ((0, 0.055), (-24, 0.058), (-48, 0.055)):
		L.append(lock([sph(24, 74, 1.05), sph(az + 14, 58, 1.24), sph(az - 6, 38, 1.17), sph(az - 26, 14, 1.1)], r, n=9, tip=0.2))
	return strands(union(scalp(0.026), *L, k=0.009), 0.002, 44, 1.0)


def hair_bob():
	"""Carré court à frange droite."""
	L = []
	for az in range(68, 294, 16):
		x0, y0, _ = sph(az, 0, 1.2)
		L.append(lock([sph(az, 84, 1.05), sph(az, 50, 1.27), (x0 * 1.1, y0 * 1.1, -0.04), (x0 * 0.98, y0 * 0.98, -0.235)], 0.076, n=10, tip=0.55, peak=0.6))
	for az in (-46, -30, -15, 0, 15, 30, 46):
		L.append(lock([sph(az * 0.6, 80, 1.05), sph(az, 56, 1.24), sph(az, 34, 1.17), sph(az, 19, 1.09)], 0.05, n=9, tip=0.6, peak=0.6))
	return strands(union(scalp(0.026), *L, k=0.02), 0.002, 48, 0.0)


def hair_braids():
	"""Deux nattes sur les épaules."""
	L = []
	for s in (1, -1):
		for az in (20, 44, 70, 100, 130, 160):
			L.append(lock([sph(s * 4, 80 if az < 120 else 60, 1.05), sph(s * az, 48, 1.2), sph(s * (az * 0.5 + 48), 8, 1.13), sph(s * 98, -24, 1.08)], 0.056, n=9, tip=0.4))
		x, y, z = sph(s * 100, -26, 1.14)
		for i in range(7):
			k = i / 6
			o = 0.02 if i % 2 else -0.02
			L.append(ellipsoid((x + 0.04 + 0.09 * k + o * 0.5, y * (1 + 0.04 * k) + o, z - 0.05 * i - 0.01), (0.046 - 0.014 * k, 0.046 - 0.014 * k, 0.04)))
		L.append(lock([(x + 0.13, y * 1.04, z - 0.32), (x + 0.14, y * 1.06, z - 0.38), (x + 0.12, y * 1.02, z - 0.44)], 0.03, n=6, tip=0.15))
	return strands(union(scalp(0.026), *L, k=0.01), 0.002, 44)


def under_hat(style="short"):
	"""Ce qui dépasse d'un chapeau : tempes, nuque, petite frange."""
	L = []
	if style == "short":
		for az in range(96, 268, 19):
			L.append(lock([sph(az, 18, 1.0), sph(az, 0, 1.1), sph(az + 5, -24, 1.06), sph(az + 9, -42, 1.13)], 0.054, n=8, tip=0.12))
		for s in (1, -1):
			L.append(lock([sph(s * 72, 26, 1.0), sph(s * 76, 4, 1.08), sph(s * 72, -14, 1.03)], 0.034, n=7, tip=0.2))
	else:
		for s in (1, -1):
			for az in (70, 90, 112, 134, 156, 178):
				x0, y0, _ = sph(s * az, 0, 1.15)
				L.append(lock([sph(s * az, 24, 1.0), (x0 * 1.04, y0 * 1.04, 0.02), (x0 * 1.1, y0 * 1.1, -0.16), (x0 * 0.94, y0 * 0.94, -0.36 + (0.08 if az < 80 else 0))], 0.066, n=9, tip=0.3, peak=0.5))
	return strands(union(*L, k=0.014), 0.002, 44)


STYLES = {"tousled": hair_tousled, "crop": hair_crop, "side": hair_side, "quiff": hair_quiff, "curly": hair_curly, "buzz": hair_buzz, "bald": hair_bald,
	"bun": hair_bun, "ponytail": hair_ponytail, "long": hair_long, "wavy": lambda: hair_long(0.035, -0.4), "bob": hair_bob, "braids": hair_braids}


def hairs(names):
	for name in names:
		fn = STYLES[name]
		pieces = [("hair", hair_mesh(fn(), {"tousled": 3400, "curly": 3400, "crop": 3000, "buzz": 700, "bald": 1500, "long": 2700, "wavy": 2900, "braids": 2700, "ponytail": 2700}.get(name, 2500)))]
		if name == "crop":
			pieces.append(("fade", hair_mesh(fade(), 900)))
		if name == "ponytail":
			b = V(*sph(180, 38, 1.17))
			pieces.append(("band", sculpt(torus(b, 0.036, 0.017, (-0.9, 0, 0.45)), b - 0.09, b + 0.09, 0.008, 240)))
		if name == "braids":
			for s in (1, -1):
				x, y, z = sph(s * 100, -26, 1.14)
				c = (x + 0.13, y * 1.04, z - 0.325)
				pieces.append(("band", sculpt(torus(c, 0.022, 0.014), V(*c) - 0.06, V(*c) + 0.06, 0.007, 160)))
		put("hair_" + name, pieces, [HEAD_A], dist=0.14, strength=0.95)


def hats():
	short = hair_mesh(under_hat(), 1100)
	longer = hair_mesh(under_hat("long"), 1500)
	def hat(name, pieces):
		for suffix, h in (("", short), ("_long", longer)):
			h2 = Mesh(h.v, h.f, h.n)
			put("hair_" + name + suffix, [("hair", h2)] + [(m, Mesh(x.v, x.f, x.n, x.mask)) for m, x in pieces], [HEAD_A], dist=0.16, strength=0.95)
	S = lambda f, tris, step=0.0105, lo=(-0.5, -0.5, -0.35), hi=(0.56, 0.5, 0.75), mask=None: sculpt(f, lo, hi, step, tris, mask)
	tilt = lambda f, deg, z=0.12: (lambda p: f((p - V(0, 0, z)) @ rot("y", -deg).T + V(0, 0, z)))
	# Casquette : calotte à six panneaux, visière galbée, surpiqûres, bouton.
	crown = both(ellipsoid((-0.02, 0, 0.09), (0.3, 0.304, 0.262)), above(0.1), 0.03)
	crown = bump(crown, lambda p: -0.005 * np.exp(-(np.abs(np.sin(np.arctan2(p[..., 1], p[..., 0] + 0.02) * 3)) / 0.09) ** 2))
	def visor(p):
		q = p - V(0.215, 0, 0.115)
		flat_ = np.sqrt((q[..., 0] / 0.245) ** 2 + (q[..., 1] / 0.222) ** 2 + 1e-9) - 1
		curve = q[..., 2] + 1.7 * q[..., 1] ** 2 + 0.22 * np.maximum(q[..., 0], 0) - 0.012
		return np.maximum(flat_ * 0.2, np.abs(curve) - 0.003) - 0.009
	hat("cap", [("cloth", S(tilt(crown, 4), 1100)), ("cloth2", S(tilt(both(lambda p: visor(p + V(0.02, 0, -0.018)), front(0.19), 0.01), 3), 560, 0.009)),
		("cloth2", S(tilt(sphere((-0.02, 0, 0.352), 0.021), 4), 90, 0.007, (-0.12, -0.06, 0.28), (0.08, 0.06, 0.42)))])
	# Casquette d'uniforme : plateau large, bandeau, visière vernie, écusson.
	top = both(ellipsoid((-0.015, 0, 0.27), (0.335, 0.335, 0.085)), above(0.18), 0.03)
	band = both(shell(ellipsoid((-0.012, 0, 0.1), (0.292, 0.298, 0.6)), -0.02, 0.006), both(above(0.1), below(0.21), 0.01), 0.008)
	badge = sculpt(union(ellipsoid((0.298, 0, 0.215), (0.016, 0.036, 0.044)), ellipsoid((0.302, 0, 0.215), (0.02, 0.016, 0.02)), k=0.004), (0.24, -0.07, 0.14), (0.35, 0.07, 0.29), 0.0065, 260)
	hat("police", [("cloth", S(tilt(top, 7), 800)), ("cloth2", S(tilt(band, 7), 700, 0.009)), ("shiny", S(tilt(both(lambda p: visor(p * V(1, 1, 1) + V(0.045, 0, -0.028)), front(0.19), 0.01), 4), 520, 0.009)), ("metal", badge)])
	# Béret : galette souple qui retombe d'un côté.
	b_ = union(ellipsoid((-0.05, 0.05, 0.235), (0.315, 0.33, 0.082)), ellipsoid((-0.01, 0, 0.17), (0.268, 0.275, 0.07)), k=0.05)
	b_ = bump(b_, lambda p: 0.006 * noise3(p, 11, 2))
	b_ = lambda p, g=b_: g((p - V(0, 0, 0.2)) @ rot("x", 9) @ rot("y", 8) + V(0, 0, 0.2))
	hat("beret", [("cloth2", S(b_, 900)), ("cloth2", sculpt(cone((-0.09, 0.06, 0.29), (-0.105, 0.075, 0.36), 0.012, 0.009), (-0.17, 0, 0.25), (-0.03, 0.14, 0.41), 0.007, 60)),
		("rib", S(both(shell(ellipsoid((-0.012, 0, 0.1), (0.285, 0.292, 0.5)), -0.02, 0.004), both(above(0.125), below(0.165), 0.01), 0.008), 420, 0.009))])
	# Bonnet : côtes tricotées, revers, pompon.
	rib = lambda p: 0.0065 * np.sin(np.arctan2(p[..., 1], p[..., 0] + 0.02) * 30)
	dome = bump(both(ellipsoid((-0.02, 0, 0.09), (0.3, 0.306, 0.305)), above(0.12), 0.02), rib)
	cuff = bump(both(shell(ellipsoid((-0.012, 0, 0.09), (0.298, 0.304, 0.6)), -0.02, 0.02), both(above(0.085), below(0.185), 0.02), 0.02), rib)
	pom = bump(sphere((-0.04, 0, 0.43), 0.07), lambda p: 0.011 * noise3(p, 75))
	hat("beanie", [("cloth2", S(union(dome, cuff, k=0.004), 3000, 0.0095)), ("white", sculpt(pom, (-0.15, -0.11, 0.32), (0.07, 0.11, 0.54), 0.0085, 700))])
	# Chapeau de paille : bord ondulé, ruban.
	def brim(p):
		a = np.arctan2(p[..., 1], p[..., 0])
		r = np.sqrt((p[..., 0] + 0.012) ** 2 + p[..., 1] ** 2)
		h = 0.175 - 0.12 * np.maximum(r - 0.28, 0) - 0.5 * np.maximum(r - 0.28, 0) ** 2 + 0.018 * np.sin(a * 2 + 0.6) * np.clip((r - 0.28) * 5, 0, 1)
		return np.maximum((r - 0.475) * 0.9, np.abs(p[..., 2] - h) * 0.85 - 0.004) - 0.008
	dome = both(ellipsoid((-0.012, 0, 0.15), (0.272, 0.28, 0.235)), above(0.17), 0.02)
	dome = cut(dome, ellipsoid((0.0, 0, 0.43), (0.17, 0.07, 0.07)), 0.05)
	weave = lambda p: 0.0022 * np.sin(p[..., 2] * 330)
	weave2 = lambda p: 0.0022 * np.sin(np.sqrt(p[..., 0] ** 2 + p[..., 1] ** 2) * 330)
	ribbon = both(shell(ellipsoid((-0.012, 0, 0.15), (0.272, 0.28, 0.26)), -0.02, 0.009), both(above(0.175), below(0.235), 0.01), 0.006)
	hat("sunhat", [("hat", S(tilt(bump(dome, weave), 5), 800)), ("hat", S(tilt(bump(brim, weave2), 5), 1500, 0.0095, (-0.6, -0.56, -0.05), (0.6, 0.56, 0.42))), ("band", S(tilt(ribbon, 5), 520, 0.009))])
	# Melon : calotte haute, bord roulé.
	def roll(p):
		r = np.sqrt((p[..., 0] + 0.012) ** 2 + p[..., 1] ** 2)
		a = np.arctan2(p[..., 1], p[..., 0])
		h = 0.165 + 0.055 * np.sin(a) ** 2 * np.clip((r - 0.27) * 9, 0, 1)
		return np.sqrt(np.maximum(np.abs(r - 0.3) - 0.075, 0) ** 2 + (p[..., 2] - h) ** 2) - 0.0125
	lip_ = lambda p: np.sqrt((np.sqrt((p[..., 0] + 0.012) ** 2 + p[..., 1] ** 2) - 0.375) ** 2 + (p[..., 2] - 0.172 - 0.055 * np.sin(np.arctan2(p[..., 1], p[..., 0])) ** 2) ** 2) - 0.0175
	dome = both(ellipsoid((-0.012, 0, 0.17), (0.272, 0.28, 0.255)), above(0.16), 0.02)
	hat("bowler", [("hat", S(union(dome, roll, lip_, k=0.012), 2100)), ("band", S(both(shell(ellipsoid((-0.012, 0, 0.17), (0.272, 0.28, 0.27)), -0.02, 0.008), both(above(0.18), below(0.24), 0.01), 0.006), 520, 0.009))])
	# Calot de glacier (bateau de papier), foulard noué.
	boat = both(both(ellipsoid((-0.01, 0, 0.2), (0.25, 0.17, 0.2)), above(0.22), 0.01), lambda p: np.abs(p[..., 1]) - 0.15 + 0.35 * np.maximum(p[..., 2] - 0.2, 0), 0.01)
	fold = both(shell(ellipsoid((-0.01, 0, 0.2), (0.262, 0.185, 0.4)), -0.02, 0.008), both(above(0.21), lambda p: p[..., 2] - 0.3 - 0.35 * np.abs(p[..., 0]) ** 1.2, 0.01), 0.008)
	hatted = union(bun_base((180, 20), 0.022), *[lock([sph(az + 24, 58, 1.05), sph(az + 10, 42, 1.17), sph(az - 8, 24, 1.09)], 0.045, n=8, tip=0.15) for az in (-44, -22, 0, 22)], k=0.012)
	ponies = union(hatted, *[lock([sph(s_ * 118, -10, 1.05), sph(s_ * 112, -4, 1.4), (-0.12, s_ * 0.4, -0.18), (-0.1, s_ * 0.3, -0.36)], 0.068, n=10, tip=0.12, root=0.45) for s_ in (1, -1)], k=0.01)
	short, longer = hair_mesh(strands(hatted, 0.002, 44), 1700), hair_mesh(strands(ponies, 0.002, 44), 2300)
	hat("calot", [("white", S(boat, 520)), ("cloth", S(fold, 620, 0.009))])
	scarf = both(grow(CRANIUM, 0.03), hairline(0.135, -0.12, -0.2, 70), 0.03)
	scarf = union(scarf, lock([(-0.24, 0, -0.1), (-0.33, 0.02, -0.16), (-0.33, 0.05, -0.33)], 0.05, tip=0.5), lock([(-0.24, 0, -0.1), (-0.32, -0.03, -0.18), (-0.3, -0.07, -0.3)], 0.046, tip=0.5), sphere((-0.275, 0, -0.11), 0.045), k=0.015)
	scarf = bump(scarf, lambda p: 0.0045 * np.sin(p[..., 2] * 52 + p[..., 0] * 40 + 2 * np.abs(p[..., 1]) * 9))
	bangs = union(*[lock([sph(az, 46, 1.02), sph(az, 32, 1.16), sph(az - 12, 20, 1.08)], 0.036, n=7, tip=0.2) for az in (-34, -14, 8, 30)], k=0.012)
	put("hair_scarf", [("cloth2", S(scarf, 1700)), ("hair", S(bangs, 360, 0.0095))], [HEAD_A], dist=0.16, strength=0.95)
	# Capuche à oreilles de lapin : oreilles creuses, l'une pliée.
	hood = cut(grow(union(CRANIUM, ellipsoid((-0.03, 0, -0.1), (0.235, 0.25, 0.17)), k=0.12), 0.045), ellipsoid((0.26, 0, -0.035), (0.23, 0.205, 0.215)), 0.03)
	rim = lambda p: np.abs(ellipsoid((0.26, 0, -0.035), (0.23, 0.205, 0.215))(p))
	hood = union(hood, both(lambda p: np.sqrt(np.maximum(rim(p), 0) ** 2 + (grow(CRANIUM, 0.035)(p)) ** 2) - 0.02, above(-0.16), 0.02), k=0.02)
	hood = cut(hood, grow(CRANIUM, 0.004), 0.004)
	e1 = lock([(-0.05, 0.12, 0.25), (-0.06, 0.16, 0.45), (-0.08, 0.2, 0.62), (-0.09, 0.2, 0.76)], 0.078, n=9, tip=0.35, peak=0.5)
	e2 = lock([(-0.05, -0.12, 0.25), (-0.06, -0.17, 0.55), (-0.02, -0.24, 0.68), (0.07, -0.3, 0.42)], 0.076, n=11, tip=0.35, peak=0.5)
	i1 = lock([(0.0, 0.135, 0.32), (-0.012, 0.165, 0.47), (-0.032, 0.2, 0.6), (-0.045, 0.2, 0.7)], 0.05, n=9, tip=0.35, peak=0.5)
	i2 = lock([(0.0, -0.135, 0.32), (-0.012, -0.175, 0.52), (0.05, -0.24, 0.62), (0.112, -0.29, 0.45)], 0.047, n=9, tip=0.35, peak=0.5)
	seam = lambda p: -0.006 * np.exp(-(p[..., 1] / 0.012) ** 2)
	put("hair_bunny", [("cloth2", S(union(bump(hood, seam), e1, e2, k=0.03), 3000, 0.0115, (-0.42, -0.42, -0.36), (0.34, 0.42, 0.82))),
		("inner", S(union(i1, i2), 560, 0.0105, (-0.2, -0.4, 0.2), (0.24, 0.32, 0.8)))], [HEAD_A], dist=0.16, strength=0.95)


HEAD_A = None


def glasses():
	f = face_volume("a", ears=False, nose_on=False)
	def frame(shape_y, shape_z, r, power=2.0):
		out, lens = [], []
		for s in (1, -1):
			a = np.linspace(0, 2 * math.pi, 26, endpoint=False)
			c_, s_ = np.cos(a), np.sin(a)
			k = (np.abs(c_) ** power + np.abs(s_) ** power) ** (-1 / power)
			pts = np.stack([np.full(26, 0.312) - 0.5 * (np.abs(s * EYE_Y + c_ * k * shape_y) - 0.03) ** 2 * 4, s * (EYE_Y + 0.004) + c_ * k * shape_y, EYE_Z + s_ * k * shape_z], -1)
			out.append(("frame", tube(pts, r, 7, True)))
			mid = pts.mean(0)
			rows = np.array([mid + (pts - mid) * q for q in (0.02, 0.5, 0.97)])
			lens.append(("lens", C._face_front(grid_mesh(rows, True))))
			o = pts[0 if s > 0 else 13]
			out.append(("frame", tube([o, (0.2, s * 0.262, EYE_Z + 0.012), (0.02, s * 0.302, EYE_Z + 0.005), (-0.05, s * 0.302, EYE_Z - 0.02)], r * 0.8, 6)))
		out.append(("frame", tube(bezier([(0.31, -0.03, EYE_Z + 0.012), (0.33, 0, EYE_Z + 0.03), (0.31, 0.03, EYE_Z + 0.012)], 6), r * 0.9, 6)))
		return out, lens
	# Verres nus (les yeux restent visibles), juste un éclat en biais.
	def gleam(h):
		return [("glint", tube([(0.318, s * EYE_Y + 0.044, EYE_Z + h), (0.32, s * EYE_Y + 0.03, EYE_Z + h - 0.022)], 0.0042, 5)) for s in (1, -1)]
	o, l = frame(0.066, 0.068, 0.0095)
	put("glasses_round", o + gleam(0.034), ao=False)
	o, l = frame(0.069, 0.056, 0.0105, 3.6)
	put("glasses_square", o + gleam(0.034), ao=False)
	# Lunettes noires : verres pleins.
	o, l = frame(0.073, 0.056, 0.008, 2.6)
	put("glasses_shades", o + [("shade", m) for _, m in l], ao=False)


def masks():
	f = face_volume("a")
	near = face_volume("a", ears=False)
	LO, HI = (-0.38, -0.4, -0.4), (0.44, 0.4, 0.4)
	knit = lambda p: 0.0016 * np.sin(p[..., 2] * 300)
	slot = mirror(ellipsoid((0.3, EYE_Y, EYE_Z), (0.14, 0.066, 0.052)))
	body = union(grow(union(near, NECK, k=0.04), 0.02), ellipsoid((-0.01, 0.0, -0.03), (0.3, 0.315, 0.2)), k=0.02)
	bal = cut(cut(body, grow(near, 0.008)), union(slot, ellipsoid((0.3, 0, -0.145), (0.12, 0.05, 0.02))), 0.012)
	ring = lambda p: np.sqrt(slot(p) ** 2 + (grow(near, 0.018)(p)) ** 2) - 0.0095
	put("mask_balaclava", [("cloth", sculpt(bump(bal, knit), LO, HI, 0.0105, 2600)), ("trim", sculpt(both(ring, front(0.14)), (0.1, -0.24, -0.12), (0.36, 0.24, 0.12), 0.008, 700))], ao=True)
	edge_ = lambda p: p[..., 2] + 0.045 - 0.1 * np.exp(-(p[..., 1] / 0.05) ** 2) * np.clip(p[..., 0] * 4, 0, 1) * 0.35
	cloth = both(cut(grow(near, 0.022), grow(near, 0.006)), both(edge_, above(-0.215), 0.01), 0.01)
	tri = both(cut(grow(union(near, ellipsoid((0.12, 0, -0.3), (0.12, 0.13, 0.14)), k=0.09), 0.02), grow(near, 0.004)), both(both(below(-0.15), front(0.03)), lambda p: (np.abs(p[..., 1]) * 1.25 - (p[..., 2] + 0.42)) * 0.62, 0.01), 0.01)
	fold = lambda p: 0.004 * np.sin(p[..., 2] * 75 + 16 * p[..., 1] ** 2 * 6)
	knot = union(ellipsoid((-0.3, 0, -0.1), (0.035, 0.05, 0.035)), lock([(-0.3, 0.02, -0.1), (-0.37, 0.06, -0.14), (-0.36, 0.09, -0.26)], 0.03, tip=0.5), lock([(-0.3, -0.02, -0.1), (-0.37, -0.05, -0.16), (-0.34, -0.09, -0.25)], 0.03, tip=0.5), k=0.01)
	put("mask_bandana", [("cloth", sculpt(bump(union(cloth, tri, knot, k=0.01), fold), (-0.44, -0.36, -0.48), (0.44, 0.36, 0.06), 0.0098, 2300))])
	lo_ = lambda p: EYE_Z - 0.066 - 0.2 * np.maximum(np.abs(p[..., 1]) - 0.17, 0) * -1.6 - 0.022 * np.cos(p[..., 1] * 32) - p[..., 2]
	up_ = lambda p: p[..., 2] - (EYE_Z + 0.09 + 1.6 * np.maximum(np.abs(p[..., 1]) - 0.11, 0) ** 1.35 + 0.03 * np.exp(-(p[..., 1] / 0.045) ** 2))
	holes = mirror(ellipsoid((0.28, EYE_Y, EYE_Z), (0.12, 0.052, 0.04)))
	solid = union(near, mirror(ellipsoid((0.17, 0.24, 0.1), (0.05, 0.09, 0.06))), k=0.05)
	wolf = cut(both(cut(grow(solid, 0.024), grow(near, 0.006)), both(both(lo_, up_, 0.01), front(0.09), 0.01), 0.01), holes, 0.01)
	gold = both(union(lambda p: np.sqrt(holes(p) ** 2 + grow(solid, 0.024)(p) ** 2) - 0.007, lambda p: np.sqrt(up_(p) ** 2 + grow(solid, 0.024)(p) ** 2) - 0.008), front(0.1))
	put("mask_carnival", [("cloth", sculpt(wolf, (0, -0.4, -0.2), (0.42, 0.4, 0.35), 0.008, 1500)), ("gold", sculpt(gold, (0.05, -0.4, -0.16), (0.42, 0.4, 0.35), 0.007, 1300)),
		("trim", tube([(0.13, 0.27, 0.03), (-0.02, 0.325, 0.05), (-0.2, 0.25, 0.05), (-0.31, 0, 0.05), (-0.2, -0.25, 0.05), (-0.02, -0.325, 0.05), (0.13, -0.27, 0.03)], 0.008, 6))])


# ————————————————————— Corps et vêtements —————————————————————

BODIES = {
	# Athlétique : épaules larges, torse épais, taille étroite.
	"h": [(0.29, 0.10, 0.138, 0.0), (0.37, 0.124, 0.152, 0.0), (0.49, 0.118, 0.136, 0.004), (0.61, 0.136, 0.166, 0.008), (0.71, 0.15, 0.202, 0.004), (0.79, 0.118, 0.165, -0.006), (0.85, 0.082, 0.094, -0.01), (0.9, 0.066, 0.07, -0.01)],
	"m": [(0.29, 0.10, 0.135, 0.0), (0.37, 0.132, 0.166, 0.0), (0.49, 0.13, 0.155, 0.006), (0.61, 0.134, 0.165, 0.008), (0.71, 0.128, 0.168, 0.004), (0.79, 0.105, 0.138, -0.004), (0.85, 0.07, 0.084, -0.008), (0.9, 0.055, 0.06, -0.01)],
	"b": [(0.29, 0.11, 0.15, 0.0), (0.37, 0.168, 0.198, 0.018), (0.49, 0.2, 0.216, 0.04), (0.61, 0.172, 0.2, 0.026), (0.71, 0.14, 0.18, 0.006), (0.79, 0.11, 0.142, -0.004), (0.85, 0.075, 0.088, -0.008), (0.9, 0.06, 0.066, -0.01)],
	"f": [(0.29, 0.10, 0.138, 0.0), (0.37, 0.13, 0.168, -0.002), (0.49, 0.1, 0.122, 0.0), (0.61, 0.12, 0.142, 0.01), (0.69, 0.12, 0.146, 0.012), (0.78, 0.09, 0.12, -0.002), (0.85, 0.06, 0.07, -0.008), (0.9, 0.05, 0.053, -0.01)],
}
BLO, BHI = (-0.42, -0.44, 0.1), (0.46, 0.44, 0.98)
SH_Y, SH_Z = 0.178, 0.752


def torsos(kinds):
	for bk in kinds:
		body = profile(BODIES[bk], 2.2)
		arms = mirror(cone((0, 0.12, 0.76), (0.0, SH_Y + 0.004, SH_Z - 0.012), 0.066, 0.05))
		chest = union(body, arms, k=0.05)
		if bk == "h":
			# Pectoraux, trapèzes.
			chest = union(chest, mirror(ellipsoid((0.105, 0.078, 0.685), (0.05, 0.078, 0.055))), k=0.035)
			chest = union(chest, mirror(cone((-0.02, 0.05, 0.85), (-0.015, 0.14, 0.79), 0.04, 0.04)), k=0.04)
		S = lambda f, tris=900, step=0.0105, mask=None, lo=BLO, hi=BHI: sculpt(f, lo, hi, step, tris, mask)
		folds = lambda a=0.004, s=0: (lambda p: a * noise3(p * V(0.6, 0.6, 1.5), 26, s) * np.clip(1.3 - np.abs(p[..., 2] - 0.45) * 4, 0.15, 1))
		def wear(t0, hem, flare=0.0, top=0.862, z0=0.6, base=chest, k=0.022):
			"""Vêtement posé sur le corps : épaisseur t0, évasé vers le bas jusqu'à l'ourlet."""
			f = lambda p: base(np.concatenate([p[..., :2], np.maximum(p[..., 2:], 0.375)], -1)) - t0 - flare * np.clip((z0 - p[..., 2]) / max(0.05, z0 - hem), 0, 1.4) ** 1.4
			return both(both(f, above(hem), k), below(top), 0.012)
		pelvis = both(grow(body, 0.012), below(0.47), 0.01)
		pelvis = union(pelvis, mirror(sphere((0, 0.078, 0.35), 0.082)), k=0.03)
		P = lambda: ("pants", S(pelvis, 520))
		def belt(z=0.425, t=0.02, h=0.017):
			b = both(shell(body, -0.01, t), lambda p: np.abs(p[..., 2] - z) - h, 0.008)
			x = hit(body, np.zeros(1), np.full(1, z))[0][0]
			buckle = cut(box((x + t, 0, z), (0.009, 0.028, 0.022), 0.006), box((x + t, 0, z), (0.03, 0.015, 0.011), 0.003))
			return [("leather", S(b, 420, 0.009)), ("metal", sculpt(buckle, (x - 0.02, -0.05, z - 0.04), (x + 0.06, 0.05, z + 0.04), 0.0055, 220))]
		neck = ("skin", S(union(cone((-0.012, 0, 0.77), (-0.02, 0, 0.93), 0.066, 0.068), both(body, above(0.72)), k=0.03), 420))
		ring = lambda R=0.088, r=0.016, z=0.86, x=0.0, tl=0.22: torus((x, 0, z), R, r, (tl, 0, 1), 0.92, 1.04)
		def dots(f, zs, y=0.0, r=0.0105, mat="button"):
			return [(mat, dab(f, y, z, r, r, 0.006, 0.001, seg=10, rings=2)) for z in zs]
		def pocket(f, y, z, w, h, mat, t=0.008):
			return [(mat, dab(f, y, z, w, h, t, 0.001, seg=24, rings=3, shape=lambda a: (np.abs(np.cos(a)) ** 5 + np.abs(np.sin(a)) ** 5) ** (-0.2)))]
		def lapels(f, ytop, zbot, w, mat, t=0.012):
			"""Revers de col : deux pans qui se rejoignent en V en zbot."""
			out = []
			for s in (1, -1):
				n = 10
				rows = []
				for u in np.linspace(0, 1, 5):
					zz = np.linspace(0.858, zbot, n)
					k = (0.858 - zz) / (0.858 - zbot)
					yy = ytop * (1 - k) + 0.006
					ww = w * np.sin(np.clip(k * 1.25 + 0.18, 0, 1) * math.pi) ** 0.7 * (1 - k * 0.55)
					q = hit(f, s * (yy + ww * u), zz - 0.02 * u)
					h = 0.001 + t * math.sin(math.pi * min(1, 0.25 + u * 0.72))
					rows.append(q + gradient(f, q) * h)
				out.append((mat, C._face_front(grid_mesh(np.array(rows)))))
			return out
		def collar(mat="cloth", h=0.03, R=0.078, open_=0.5):
			"""Col de chemise rabattu, ouvert devant."""
			c = lambda p: np.abs(np.sqrt((p[..., 0] / 0.94 + 0.004) ** 2 + (p[..., 1] / 1.06) ** 2) - (R + 0.55 * (0.882 - p[..., 2] - 0.25 * p[..., 0]))) * 0.85 - 0.0085
			g = both(c, lambda p: np.abs(p[..., 2] + 0.25 * p[..., 0] - 0.868) - h * 0.85, 0.01)
			g = both(g, lambda p: (p[..., 0] - np.abs(p[..., 1]) * 1.4 * open_ - 0.03) * 0.7, 0.008) if open_ else g
			return [(mat, S(g, 520, 0.0085))]
		def opening(f, w0, w1, z0=0.36, z1=0.9):
			"""Ouverture devant (blouson, manteau) : largeur w0 en bas, w1 en haut."""
			return lambda p: np.maximum(np.abs(p[..., 1]) - np.interp(p[..., 2], [z0, z1], [w0, w1]), 0.02 - p[..., 0])
		near = [HEAD_A.mirrored().moved(0, 0, 1.1)] if HEAD_A is not None else []
		def done(name, pieces):
			put("torso_%s_%s" % (name, bk), pieces, near, 0.2, 0.8)
		# T-shirt : encolure côtelée, ourlet, manches droites.
		tee = bump(wear(0.014, 0.375, 0.016), folds())
		done("tee", [("cloth", S(tee, 1100)), ("rib", S(ring(), 260, 0.009)), neck, P()])
		# Débardeur : larges emmanchures, encolure basse, la peau du torse visible.
		tk = bump(wear(0.011, 0.395, 0.012, top=0.95), folds(0.0045, 6))
		def holes(p):
			ay, z = np.abs(p[..., 1]), p[..., 2]
			deep = np.where(p[..., 0] > -0.01, 0.135, 0.075)
			scoop = (np.hypot(ay / 0.088, (z - 0.885) / deep) - 1) * 0.08
			arm_ = (np.hypot((ay - 0.245) / 0.1, (z - 0.8) / 0.145) - 1) * 0.09
			return np.minimum(np.minimum(scoop, arm_), np.where(z > 0.885, ay - 0.088, 1.0))
		tk = cut(tk, holes, 0.006)
		done("tank", [("cloth", S(tk, 1500, 0.0095)), ("skin", S(both(chest, above(0.43)), 1200)), P()] + belt(0.378, 0.024, 0.014))
		# Chemise : col, boutonnière, poche.
		sh = bump(wear(0.015, 0.36, 0.018), folds(0.0045, 3))
		vneck = cut(sh, lambda p: np.maximum((np.abs(p[..., 1]) - 0.5 * (p[..., 2] - 0.775)) * 0.8, 0.03 - p[..., 0]), 0.006)
		done("shirt", [("cloth", S(vneck, 1100)), neck, P()] + collar() + [("cloth", stroke(sh, [(0, 0.79), (0, 0.6), (0, 0.375)], 0.016, 0.004, 0.0, 12, 5, (1, 1)))]
			+ dots(sh, (0.74, 0.65, 0.56, 0.47)) + pocket(sh, 0.078, 0.665, 0.032, 0.036, "cloth"))
		# Sweat : capuche dans le dos, poche kangourou, cordons, bord-côte.
		hd = bump(wear(0.028, 0.375, 0.02), folds(0.006, 5))
		hood = cut(union(ellipsoid((-0.105, 0, 0.835), (0.105, 0.15, 0.07)), torus((-0.02, 0, 0.862), 0.1, 0.034, (0.35, 0, 1), 0.95, 1.1), k=0.04), ellipsoid((-0.05, 0, 0.94), (0.11, 0.1, 0.085)), 0.03)
		rib = bump(both(shell(chest, 0.0, 0.034), lambda p: np.abs(p[..., 2] - 0.39) - 0.021, 0.012), lambda p: 0.002 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 60))
		pouch = lambda a: np.where(np.sin(a) > 0, 0.92, 1.0) * (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** (-0.25) * np.where((np.sin(a) > 0.2), 1 - 0.28 * np.abs(np.cos(a)), 1)
		cords = [("white", tube(bezier([hit(hd, np.array([s * 0.042]), np.array([0.84]))[0] + V(0.02, 0, 0), hit(hd, np.array([s * 0.05]), np.array([0.76]))[0] + V(0.012, 0, 0), hit(hd, np.array([s * 0.046]), np.array([0.665]))[0] + V(0.01, 0, 0)], 7), 0.0068, 6)) for s in (1, -1)]
		done("hoodie", [("cloth", S(hd, 1100)), ("cloth", S(hood, 800)), ("rib", S(rib, 700, 0.009)), ("cloth", dab(wear(0.031, 0.375, 0.02), 0, 0.485, 0.105, 0.062, 0.017, 0.001, seg=28, shape=pouch)), neck, P()] + cords)
		# Blouson ouvert sur maillot : bord-côtes, fermeture, poches passepoilées.
		inner = bump(wear(0.012, 0.37, 0.01), folds())
		jo = wear(0.034, 0.392, 0.02)
		op = opening(jo, 0.055, 0.078)
		jk = bump(cut(jo, op, 0.018), folds(0.006, 7))
		ribj = bump(cut(both(shell(chest, 0.0, 0.05), lambda p: np.abs(p[..., 2] - 0.4) - 0.024, 0.014), op, 0.01), lambda p: 0.0022 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 60))
		colj = both(ring(0.096, 0.026, 0.868, -0.006, 0.3), lambda p: (p[..., 0] - np.abs(p[..., 1]) * 1.1 - 0.012) * 0.7, 0.012)
		colj = bump(colj, lambda p: 0.002 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 50))
		zips = [("metal", stroke(jo, [(s * 0.0835, 0.835), (s * 0.075, 0.62), (s * 0.063, 0.385)], 0.0065, 0.004, 0.0, 14, 4, (1, 1))) for s in (1, -1)]
		slits = [("rib", stroke(jo, [(s * 0.105, 0.565), (s * 0.122, 0.49)], 0.0085, 0.005, 0.002, 6, 4, (0.8, 0.8))) for s in (1, -1)]
		done("jacket", [("cloth2", S(jk, 1700, 0.0095)), ("rib", S(ribj, 900, 0.009)), ("rib", S(colj, 520, 0.009)), ("cloth", S(inner, 700)), ("under", S(ring(0.084, 0.013, 0.856), 220, 0.009)), neck, P()] + zips + slits)
		# Manteau long : revers, ceinture nouée, boutons, fente.
		co = bump(wear(0.032, 0.175, 0.062, z0=0.5), lambda p: 0.007 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 9) * np.clip((0.44 - p[..., 2]) * 5, 0, 1))
		slit = lambda p: np.maximum(np.maximum(np.abs(p[..., 1] + 0.02) - 0.004 - 0.16 * np.maximum(0.4 - p[..., 2], 0), 0.02 - p[..., 0]), p[..., 2] - 0.41)
		cov = cut(cut(co, slit, 0.012), lambda p: np.maximum((np.abs(p[..., 1]) - 0.42 * (p[..., 2] - 0.7)) * 0.85, 0.03 - p[..., 0]), 0.008)
		sash = both(shell(body, 0.0, 0.052), lambda p: np.abs(p[..., 2] - 0.475) - 0.02, 0.012)
		bx = hit(body, np.zeros(1), np.full(1, 0.475))[0][0] + 0.05
		bow = union(ellipsoid((bx, -0.03, 0.475), (0.022, 0.03, 0.026)), lock([(bx, -0.03, 0.47), (bx + 0.03, -0.045, 0.41), (bx + 0.02, -0.06, 0.34)], 0.021, tip=0.7), lock([(bx, -0.03, 0.47), (bx + 0.022, -0.012, 0.42), (bx + 0.02, 0.004, 0.365)], 0.02, tip=0.7), k=0.008)
		done("coat", [("cloth2", S(cov, 1900, 0.0105)), ("belt2", S(sash, 520, 0.009)), ("belt2", sculpt(bow, (bx - 0.05, -0.12, 0.29), (bx + 0.08, 0.05, 0.53), 0.0075, 320)), ("cloth", S(inner, 420)), neck, P()]
			+ lapels(co, 0.06, 0.6, 0.075, "cloth2", 0.014) + collar("cloth2", 0.036, 0.088, 0.5) + dots(co, (0.58, 0.54), 0.045, 0.012) + dots(co, (0.58, 0.54), -0.045, 0.012)
			+ [("belt2", stroke(co, [(s * 0.1, 0.39), (s * 0.165, 0.385)], 0.014, 0.007, 0.001, 6, 4, (0.8, 0.8))) for s in (1, -1)])
		# Costume : veste cintrée, chemise, cravate, pochette.
		su = bump(wear(0.026, 0.335, 0.026), folds(0.0035, 9))
		vv = lambda p: np.maximum((np.abs(p[..., 1]) - 0.29 * (p[..., 2] - 0.58)) * 0.9, 0.03 - p[..., 0])
		split = lambda p: np.maximum(np.maximum((np.abs(p[..., 1]) - 0.5 * np.maximum(0.44 - p[..., 2], 0)) * 0.85, 0.02 - p[..., 0]), p[..., 2] - 0.44)
		shirt_in = wear(0.014, 0.4, 0.0)
		knot_ = union(ellipsoid((hit(shirt_in, np.zeros(1), np.full(1, 0.835))[0][0] + 0.004, 0, 0.832), (0.02, 0.024, 0.02)))
		tx = hit(shirt_in, np.zeros(1), np.full(1, 0.832))[0][0]
		tie = [("tie", stroke(shirt_in, [(0, 0.83), (0, 0.72), (0, 0.6), (0, 0.55)], 0.027, 0.012, 0.004, 14, 7, (0.42, 0.9))), ("tie", sculpt(knot_, (tx - 0.05, -0.05, 0.79), (tx + 0.06, 0.05, 0.87), 0.007, 160))]
		done("suit", [("cloth", S(cut(cut(su, vv, 0.006), split, 0.012), 1500, 0.0098)), ("white", S(shirt_in, 420)), neck, P()] + tie + lapels(su, 0.074, 0.585, 0.058, "cloth", 0.011) + collar("white", 0.026, 0.074, 0.42)
			+ dots(su, (0.545, 0.475), 0.0) + [("white", stroke(su, [(0.082, 0.692), (0.115, 0.697)], 0.0085, 0.006, 0.002, 6, 4, (0.8, 0.8)))]
			+ [("rib", stroke(su, [(s * 0.07, 0.468), (s * 0.13, 0.468)], 0.007, 0.003, 0.001, 6, 4, (0.8, 0.8))) for s in (1, -1)])
		# Robe : corsage, ceinture, jupe à godets, petit col.
		bod = bump(wear(0.014, 0.46, 0.0), folds(0.002, 1))
		def skirt(p):
			z = p[..., 2]
			k = np.clip((0.5 - z) / 0.3, 0, 1.2)
			a = np.arctan2(p[..., 1], p[..., 0])
			r0 = {"m": 0.14, "b": 0.2, "f": 0.112, "h": 0.14}[bk]
			R = r0 + (0.275 - r0 * 0.25) * (1 - (1 - np.clip(k, 0, 1)) ** 1.7) * 0.86 + 0.017 * k * np.sin(a * 10)
			return np.maximum((np.sqrt((p[..., 0] * 1.06) ** 2 + p[..., 1] ** 2) - R) * 0.72, np.maximum(0.205 - z, z - 0.5)) - 0.006
		skirt_c = cut(skirt, lambda p: skirt(p + V(0, 0, 0.022)) + 0.016 if True else 0, 0.004)
		done("dress", [("cloth", S(bod, 800)), ("cloth", S(skirt_c, 2200, 0.0105)), ("skin", S(both(grow(body, 0.004), below(0.44)), 260)), neck] + belt(0.487, 0.022, 0.015) + collar("white", 0.022, 0.075, 0.35) + dots(bod, (0.77, 0.7, 0.63), 0, 0.009))
		# Salopette : bavette, bretelles, boucles, poche à outils, sur un maillot.
		ov = bump(wear(0.024, 0.33, 0.02, top=0.6), folds(0.005, 4))
		bib = both(both(wear(0.024, 0.5, 0.0, top=0.735), front(0.02), 0.01), lambda p: np.abs(p[..., 1]) - 0.092, 0.02)
		straps = []
		for s in (1, -1):
			pts = [hit(chest, np.array([s * 0.074]), np.array([z]))[0] + V(0.027, 0, 0) for z in (0.72, 0.77, 0.815)]
			pts += [(-0.005, s * 0.082, 0.868 if bk != "f" else 0.852), (-0.075, s * 0.07, 0.83), (-0.142 if bk != "b" else -0.155, s * 0.045, 0.7), (-0.15 if bk != "b" else -0.17, s * 0.03, 0.58)]
			straps.append(("pants", tube(bezier(pts, 14), 0.017, 8, squash=0.55)))
		done("overalls", [("cloth", S(tee, 800)), ("rib", S(ring(), 260, 0.009)), neck, ("pants", S(union(ov, bib, pelvis, k=0.012), 1500))] + straps + dots(lambda p: chest(p) - 0.03, (0.715,), 0.074, 0.016, "metal") + dots(lambda p: chest(p) - 0.03, (0.715,), -0.074, 0.016, "metal")
			+ pocket(lambda p: chest(p) - 0.022, 0, 0.635, 0.05, 0.038, "pants", 0.01) + [("metal", tube([hit(chest, np.array([0.022]), np.array([z]))[0] + V(0.034, 0, 0) for z in (0.655, 0.69, 0.715)], 0.0075, 6))])
		# Tablier de commerçant sur chemise.
		ap = both(both(wear(0.03, 0.27, 0.035), front(-0.01), 0.012), lambda p: np.maximum(np.abs(p[..., 1]) - np.interp(p[..., 2], [0.27, 0.5, 0.58, 0.74], [0.3, 0.3, 0.12, 0.085]), p[..., 2] - 0.745), 0.012)
		ap = bump(ap, lambda p: 0.005 * np.sin(p[..., 1] * 50) * np.clip((0.45 - p[..., 2]) * 6, 0, 1))
		string = both(shell(body, 0.0, 0.04), lambda p: np.abs(p[..., 2] - 0.5) - 0.009, 0.006)
		loop = [("apron", tube(bezier([hit(chest, np.array([s * 0.07]), np.array([0.735]))[0] + V(0.032, 0, 0), (0.09, s * 0.09, 0.83), (0.0, s * 0.092, 0.885), (-0.07, 0, 0.885)], 9), 0.0095, 6)) for s in (1, -1)]
		done("apron", [("cloth", S(vneck, 900)), neck, P(), ("apron", S(ap, 1300, 0.0098)), ("apron", S(string, 420, 0.009))] + collar() + loop + dots(sh, (0.765,)) + pocket(ap, 0.0, 0.44, 0.085, 0.045, "apron", 0.009))
		# Uniforme : chemise à épaulettes, insigne, cravate, ceinturon et radio.
		gear = [("leather", sculpt(box((0.02, -BODIES[bk][1][2] - 0.045, 0.4), (0.03, 0.022, 0.05), 0.012), (-0.06, -0.33, 0.32), (0.1, -0.1, 0.48), 0.0085, 240)),
			("leather", sculpt(box((0.05, BODIES[bk][1][2] + 0.02, 0.41), (0.026, 0.02, 0.034), 0.009), (-0.02, 0.08, 0.34), (0.12, 0.3, 0.48), 0.0085, 180)),
			("shiny", sculpt(union(box((hit(sh, np.array([-0.09]), np.array([0.74]))[0][0] + 0.012, -0.09, 0.735), (0.016, 0.02, 0.034), 0.007), cone((hit(sh, np.array([-0.09]), np.array([0.74]))[0][0] + 0.012, -0.1, 0.765), (hit(sh, np.array([-0.09]), np.array([0.74]))[0][0] + 0.012, -0.1, 0.82), 0.0065, 0.006)), (0.0, -0.16, 0.67), (0.22, -0.03, 0.85), 0.0065, 260))]
		ep = [("rib", sculpt(box((0.0, s * 0.142, 0.822 if bk != "f" else 0.806), (0.026, 0.044, 0.007), 0.005, rot("x", -s * 25)), (-0.06, s * 0.142 - 0.08, 0.75), (0.06, s * 0.142 + 0.08, 0.88), 0.0065, 180)) for s in (1, -1)]
		star = lambda a: 0.62 + 0.38 * np.abs(np.cos(a * 2.5 + math.pi / 4)) ** 1.5
		done("uniform", [("cloth", S(both(sh, above(0.405), 0.01), 1100)), neck, P(), ("tie", stroke(sh, [(0, 0.84), (0, 0.72), (0, 0.6), (0, 0.55)], 0.022, 0.01, 0.002, 14, 7, (0.42, 0.9))), ("metal", dab(sh, 0.082, 0.7, 0.028, 0.03, 0.009, 0.001, seg=30, shape=star))]
			+ collar("cloth", 0.028, 0.075, 0.4) + belt(0.415, 0.036, 0.021) + gear + ep + pocket(sh, -0.078, 0.655, 0.032, 0.032, "cloth"))
		# Gilet matelassé sans manches, sur maillot.
		ve = bump(cut(wear(0.044, 0.4, 0.016), opening(None, 0.012, 0.06, 0.4, 0.88), 0.016), lambda p: 0.0075 * np.abs(np.sin((p[..., 2] - 0.4) * 46)))
		ve = cut(ve, mirror(ellipsoid((0, 0.235, 0.735), (0.09, 0.07, 0.1))), 0.02)
		done("vest", [("cloth2", S(ve, 2000, 0.0095)), ("cloth", S(chest_in(wear, folds), 900)), ("rib", S(ring(0.093, 0.022, 0.868), 300, 0.009)), neck, P()])


def chest_in(wear, folds):
	return bump(wear(0.014, 0.37, 0.012), folds())


# ————————————————————— Bras, jambes, chaussures —————————————————————

def limbs():
	A = lambda f, tris, lo=(-0.13, -0.13, -0.3), hi=(0.13, 0.13, 0.12), step=0.0085, mask=None: sculpt(f, lo, hi, step, tris, mask)
	# Bras droit : l'épaule en (0,0,0), le coude en (0, -0.018, -0.15). Main : paume vers le corps (+y).
	arm = cone((0, 0, 0), (0.0, -0.018, -0.15), 0.05, 0.043)
	wr = lambda a=0.004, s=1: (lambda p: a * np.sin(p[..., 2] * 95 + 14 * p[..., 0] + 20 * p[..., 1]) * np.clip(1 - np.abs(p[..., 2] + 0.12) * 9, 0.1, 1))
	uppers = {
		"short": [("cloth", A(bump(union(cone((0, 0.006, 0.0), (0, -0.018, -0.095), 0.064, 0.068), k=0.02), wr(0.002)), 420)), ("skin", A(arm, 260))],
		"long": [("cloth", A(bump(cone((0, 0.004, 0.0), (0, -0.018, -0.15), 0.064, 0.058), wr()), 460))],
		"thick": [("cloth", A(bump(cone((0, 0.004, 0.0), (0, -0.02, -0.15), 0.072, 0.067), wr(0.006)), 520))],
		"bare": [("skin", A(cone((0, 0.004, 0.0), (0.0, -0.018, -0.15), 0.056, 0.044), 320))],
	}
	# Bras musclé : deltoïde, biceps, triceps.
	buff = union(ellipsoid((0, 0.0, -0.012), (0.066, 0.062, 0.062)), cone((0, -0.004, -0.03), (0.0, -0.018, -0.15), 0.052, 0.043), ellipsoid((0.02, -0.012, -0.085), (0.04, 0.042, 0.055)), ellipsoid((-0.022, -0.01, -0.075), (0.036, 0.04, 0.055)), k=0.022)
	uppers["buff"] = [("skin", A(buff, 520))]
	uppers["shortbuff"] = [("cloth", A(bump(union(ellipsoid((0, 0.0, -0.012), (0.074, 0.07, 0.066)), cone((0, 0.006, 0.0), (0, -0.018, -0.088), 0.07, 0.071), k=0.02), wr(0.002)), 460)), ("skin", A(buff, 420))]
	# Avant-bras : le coude en (0,0,0).
	W = (0.026, 0.004, -0.115)
	def hand(p0=(0.03, 0.006, -0.158)):
		c = V(*p0)
		f = ellipsoid(c, (0.036, 0.025, 0.042))
		fingers = []
		for i, (dx, ln) in enumerate(((0.027, 0.05), (0.0095, 0.058), (-0.009, 0.054), (-0.026, 0.042))):
			a = c + V(dx * 0.92, 0.0, -0.022)
			b = c + V(dx * 1.05, 0.004, -0.022 - ln * 0.55)
			d = c + V(dx * 1.0, 0.021, -0.022 - ln)
			fingers.append(union(cone(a, b, 0.0135, 0.0125), cone(b, d, 0.0125, 0.0105), k=0.004))
		f = union(f, union(*fingers, k=0.0025), k=0.012)
		return union(f, union(cone(c + V(0.026, 0.004, 0.012), c + V(0.05, 0.012, -0.018), 0.0145, 0.0135), cone(c + V(0.05, 0.012, -0.018), c + V(0.052, 0.02, -0.043), 0.0135, 0.011), k=0.004), k=0.012)
	red = lambda p: 0.5 * np.exp(-((p[..., 2] + 0.235) / 0.026) ** 2)
	big = lambda f, k=1.22, c=V(0.028, 0.005, -0.13): (lambda p: f((p - c) / k + c) * k)
	fist = ("skin", A(union(big(hand()), cone(W, (0.028, 0.005, -0.14), 0.026, 0.024), k=0.014), 900, (-0.06, -0.07, -0.3), (0.13, 0.09, -0.07), 0.0064, red))
	bare = union(cone((0, 0, 0), W, 0.044, 0.031), k=0)
	end = lambda t, r0, r1, z=-0.108: both(cone((0, 0, 0), (0.026, 0.004, -0.118), r0, r1), above(z), 0.012)
	cuffring = lambda R, r, z=-0.104: torus((0.0245, 0.004, z), R, r, (-0.22, 0, 1))
	ribbed = lambda f: bump(f, lambda p: 0.0018 * np.sin(np.arctan2(p[..., 1] - 0.004, p[..., 0] - 0.024) * 26))
	fores = {
		"bare": [("skin", A(bare, 300)), fist],
		"long": [("cloth", A(bump(end(0, 0.057, 0.045), wr(0.003)), 380)), ("cloth", A(both(cone((0.02, 0.003, -0.088), (0.026, 0.004, -0.115), 0.046, 0.046), lambda p: np.abs(p[..., 2] + 0.1) - 0.017, 0.006), 220)), fist],
		"rib": [("cloth", A(bump(end(0, 0.066, 0.056, -0.09), wr(0.006)), 420)), ("rib", A(ribbed(both(cone((0.02, 0.003, -0.085), (0.027, 0.004, -0.13), 0.042, 0.038), lambda p: np.abs(p[..., 2] + 0.106) - 0.019, 0.01)), 520, step=0.007)), fist],
		"suit": [("cloth", A(bump(end(0, 0.057, 0.046, -0.1), wr(0.003)), 380)), ("white", A(both(cone((0.02, 0.003, -0.09), (0.027, 0.004, -0.13), 0.038, 0.038), above(-0.118), 0.006), 160)),
			("button", sculpt(sphere((-0.02, -0.012, -0.088), 0.009), (-0.05, -0.04, -0.12), (0.01, 0.02, -0.06), 0.006, 50)), fist],
		"coat": [("cloth", A(bump(end(0, 0.066, 0.054, -0.1), wr(0.005)), 420)), ("cloth", A(both(cone((0.018, 0.003, -0.075), (0.026, 0.004, -0.12), 0.061, 0.06), lambda p: np.abs(p[..., 2] + 0.09) - 0.02, 0.012), 260)), fist],
	}
	power = union(cone((0, 0, 0), W, 0.044, 0.032), ellipsoid((0.004, -0.004, -0.035), (0.05, 0.048, 0.05)), k=0.02)
	fores["buff"] = [("skin", A(power, 380)), fist]
	# Manches retroussées : bourrelet sous le coude.
	fores["rolled"] = [("skin", A(bare, 300)), ("cloth", A(union(torus((0.006, 0.001, -0.03), 0.042, 0.017, (-0.2, 0, 1)), torus((0.003, 0.0, -0.012), 0.044, 0.018, (-0.2, 0, 1)), k=0.004), 360)), fist]
	def both_sides(prefix, name, pieces, around=()):
		put("%s_%s_r" % (prefix, name), pieces, around, 0.12, 0.7)
		PARTS["%s_%s_l" % (prefix, name)] = [(m, x.mirrored()) for m, x in PARTS["%s_%s_r" % (prefix, name)]]
	for k, v in uppers.items():
		both_sides("upper", k, v)
	# Accessoires du bras gauche : montre, tatouages (bandes et lame sur le biceps, ancre sur l'avant-bras).
	strap_ = cone((0.0205, 0.003, -0.093), (0.0235, 0.004, -0.107), 0.0395, 0.038)
	both_sides("wrist", "watch", [("leather", A(strap_, 220)), ("metal", sculpt(ellipsoid((0.022, -0.036, -0.1), (0.022, 0.012, 0.022)), (-0.02, -0.07, -0.14), (0.07, 0.0, -0.06), 0.006, 110)), ("glint", sculpt(ellipsoid((0.022, -0.045, -0.1), (0.015, 0.005, 0.015)), (-0.01, -0.06, -0.13), (0.05, -0.03, -0.07), 0.005, 50))])
	skinband = lambda f, z, h: both(shell(f, -0.004, 0.0018), lambda p: np.abs(p[..., 2] - z + 0.15 * p[..., 0]) - h, 0.001)
	zig = lambda p: np.maximum(buff(p) - 0.0018, np.abs(p[..., 2] + 0.082 + 0.01 * np.abs(((np.arctan2(p[..., 1], p[..., 0]) * 9 / math.pi) % 2) - 1) * 2) - 0.0065)
	both_sides("ink", "upper", [("ink", A(cut(zig, grow(buff, -0.006)), 700, step=0.006)), ("ink", A(skinband(buff, -0.112, 0.0035), 420, step=0.006)), ("ink", A(skinband(buff, -0.056, 0.0035), 420, step=0.006))])
	anchor = lambda p: np.minimum.reduce([np.maximum(np.abs(p[..., 0] - 0.012) - 0.0035, np.abs(p[..., 2] + 0.05) - 0.024), np.maximum(np.abs(p[..., 2] + 0.034) - 0.003, np.abs(p[..., 0] - 0.012) - 0.013),
		np.maximum(np.abs(np.hypot(p[..., 0] - 0.012, p[..., 2] + 0.056) - 0.019) - 0.0035, p[..., 2] + 0.058), np.abs(np.hypot(p[..., 0] - 0.012, p[..., 2] + 0.02) - 0.006) - 0.0025])
	both_sides("ink", "fore", [("ink", A(both(both(shell(power, -0.004, 0.0018), anchor, 0.0005), lambda p: p[..., 1] + 0.01), 600, step=0.0045))])
	for k, v in fores.items():
		both_sides("fore", k, [(m, Mesh(x.v, x.f, x.n, x.mask)) for m, x in v])
	# Jambes : hanche en (0,0,0), genou à -0,17 ; sol à -0,19 sous le genou.
	Lg = lambda f, tris, step=0.009, mask=None: sculpt(f, (-0.14, -0.14, -0.26), (0.2, 0.14, 0.12), step, tris, mask)
	knee = lambda p: 0.0045 * np.sin(p[..., 2] * 80 + 8 * p[..., 0]) * np.clip(1 - np.abs(p[..., 2]) * 12, 0, 1)
	put("thigh_pants", [("pants", Lg(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.083, 0.069), 420))], dist=0.1, strength=0.6)
	put("thigh_bare", [("skin", Lg(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.066, 0.05), 320))], dist=0.1, strength=0.6)
	put("thigh_shorts", [("pants", Lg(both(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.085, 0.088), above(-0.15), 0.012), 420)), ("skin", Lg(cone((0, 0, -0.02), (0.004, 0, -0.17), 0.06, 0.05), 220))], dist=0.1, strength=0.7)
	straight = both(cone((0, 0, 0.0), (0, 0, -0.135), 0.0695, 0.068), above(-0.128), 0.012)
	put("shin_pants", [("pants", Lg(bump(straight, lambda p: knee(p) + 0.004 * np.sin(p[..., 2] * 110 + 9 * p[..., 0]) * np.clip((-0.07 - p[..., 2]) * 20, 0, 1)), 520))], dist=0.1, strength=0.6)
	hem = lambda p: np.where(p[..., 2] < -0.085, 1.0, 0.0)
	cuffed = union(straight, both(cone((0, 0, -0.08), (0, 0, -0.13), 0.078, 0.079), lambda p: np.abs(p[..., 2] + 0.106) - 0.02, 0.01), k=0.003)
	put("shin_cuff", [("pants", Lg(bump(straight, knee), 420)), ("pants", Lg(both(cone((0, 0, -0.08), (0, 0, -0.13), 0.078, 0.079), lambda p: np.abs(p[..., 2] + 0.106) - 0.02, 0.01), 300, mask=lambda p: np.ones(len(p)) * 0.8))], dist=0.1, strength=0.6)
	put("shin_wide", [("pants", Lg(bump(both(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.07, 0.092), above(-0.16), 0.012), knee), 520))], dist=0.1, strength=0.6)
	calf = union(cone((0, 0, 0), (-0.004, 0, -0.06), 0.05, 0.05), cone((-0.004, 0, -0.06), (0, 0, -0.15), 0.05, 0.036), k=0.02)
	put("shin_bare", [("skin", Lg(calf, 340))], dist=0.1, strength=0.6)
	put("shin_sock", [("skin", Lg(both(calf, above(-0.09)), 240)), ("sock", Lg(bump(both(grow(calf, 0.008), below(-0.075), 0.01), lambda p: 0.0015 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 26)), 300))], dist=0.1, strength=0.6)
	shoes()


def shoes():
	G = -0.19
	S = lambda f, tris, step=0.0075, mask=None: sculpt(f, (-0.12, -0.11, -0.2), (0.2, 0.11, -0.02), step, tris, mask)
	def foot(p, grow_=0.0, x0=-0.02, x1=0.088, r0=0.05, r1=0.06):
		"""Empreinte de la chaussure vue de dessus."""
		x, y = p[..., 0], p[..., 1] + 0.012 * np.clip((p[..., 0] - 0.02) * 9, 0, 1) * 0
		t = np.clip((x - x0) / (x1 - x0), 0, 1)
		return np.sqrt((x - x0 - t * (x1 - x0)) ** 2 + y ** 2) - (r0 + (r1 - r0) * t) - grow_
	def slab(z0, z1, g, k=0.008, **kw):
		return both(lambda p: foot(p, g, **kw), lambda p: np.maximum(z0 - p[..., 2], p[..., 2] - z1), k)
	upper = union(ellipsoid((0.078, 0, -0.158), (0.072, 0.057, 0.05)), ellipsoid((-0.018, 0, -0.145), (0.052, 0.05, 0.06)), cone((-0.012, 0, -0.13), (-0.012, 0, -0.095), 0.05, 0.05), cone((0.0, 0, -0.125), (0.075, 0, -0.15), 0.042, 0.038), k=0.035)
	upper = both(upper, above(-0.176), 0.004)
	open_ = cut(upper, ellipsoid((-0.012, 0, -0.075), (0.043, 0.042, 0.03)), 0.008)
	# Basket : semelle épaisse claire, bout en caoutchouc, languette, lacets, bande.
	sole = slab(G, -0.166, 0.006)
	toe = both(both(grow(upper, 0.0065), front(0.108), 0.006), below(-0.142), 0.006)
	laces = []
	for i, x in enumerate((0.032, 0.05, 0.068)):
		z = -0.088 - 0.42 * (x - 0.02)
		laces.append(("lace", tube(bezier([(x - 0.006, 0.03, z - 0.018), (x + 0.004, 0.012, z + 0.008), (x + 0.004, -0.012, z + 0.008), (x - 0.006, -0.03, z - 0.018)], 7), 0.0062, 6)))
	line = both(both(grow(sole, 0.0022), lambda p: np.abs(p[..., 2] + 0.177) - 0.0028, 0.001), below(0))
	put("shoe_sneaker", [("shoe", S(open_, 760)), ("sole", S(sole, 460)), ("sole", S(toe, 200)), ("shoe", S(line, 300)), ("lace", sculpt(ellipsoid((0.018, 0, -0.082), (0.014, 0.026, 0.026)), (-0.02, -0.05, -0.12), (0.05, 0.05, -0.04), 0.0075, 120))] + laces, dist=0.08, strength=0.7)
	# Soulier : bout lisse, talon, semelle fine.
	sl = union(ellipsoid((0.088, 0, -0.16), (0.076, 0.05, 0.04)), ellipsoid((-0.018, 0, -0.145), (0.05, 0.046, 0.055)), cone((0.0, 0, -0.13), (0.07, 0, -0.15), 0.042, 0.036), cone((-0.012, 0, -0.13), (-0.012, 0, -0.105), 0.046, 0.046), k=0.03)
	sl = both(sl, above(-0.177), 0.004)
	put("shoe_dress", [("shoe", S(sl, 700)), ("welt", S(union(slab(-0.181, -0.17, 0.002, 0.004, x1=0.098, r0=0.047, r1=0.052), both(slab(G, -0.172, 0.0, 0.004, x1=0.098, r0=0.047, r1=0.052), lambda p: p[..., 0] - 0.0, 0.004)), 380)),
		("lace", tube([(0.03, 0.024, -0.112), (0.04, 0, -0.098), (0.03, -0.024, -0.112)], 0.005, 6)), ("lace", tube([(0.048, 0.022, -0.12), (0.057, 0, -0.106), (0.048, -0.022, -0.12)], 0.005, 6))], dist=0.08, strength=0.7)
	# Bottine : tige haute, élastique, semelle crantée.
	bt = union(upper, both(cone((-0.008, 0, -0.14), (-0.006, 0, -0.05), 0.055, 0.06), below(-0.05), 0.012), k=0.02)
	lug = bump(slab(G, -0.164, 0.007), lambda p: -0.004 * (np.sin(np.arctan2(p[..., 1], p[..., 0] - 0.03) * 22) > 0.3) * (p[..., 2] < -0.176))
	put("shoe_boot", [("shoe", S(bt, 820)), ("welt", S(lug, 700)), ("shoe", S(torus((-0.006, 0, -0.055), 0.055, 0.011), 240))] + [(m, x.moved(0.004, 0, 0.004)) for m, x in [("lace", tube(t.v[:0].tolist() or [(a, 0.03, b - 0.016), (a + 0.012, 0, b), (a, -0.03, b - 0.016)], 0.006, 6)) for a, b, t in ((0.032, -0.098, laces[0][1]), (0.045, -0.072, laces[0][1]), (0.052, -0.116, laces[0][1]))]], dist=0.08, strength=0.7)
	# Ballerine : décolletée, petit nœud.
	fl = cut(both(union(ellipsoid((0.078, 0, -0.165), (0.066, 0.05, 0.034)), ellipsoid((-0.018, 0, -0.158), (0.046, 0.043, 0.04)), cone((0, 0, -0.16), (0.07, 0, -0.165), 0.04, 0.036), k=0.03), above(-0.18), 0.004), ellipsoid((0.012, 0, -0.118), (0.058, 0.036, 0.034)), 0.008)
	fs = union(ellipsoid((0.05, 0, -0.158), (0.07, 0.04, 0.03)), cone((-0.012, 0, -0.15), (-0.004, 0, -0.1), 0.038, 0.036), k=0.03)
	put("shoe_flat", [("shoe", S(fl, 620)), ("skin", S(fs, 300)), ("welt", S(slab(G, -0.178, -0.002, 0.004, r0=0.042, r1=0.05), 220)),
		("shoe", S(union(ellipsoid((0.1, 0.014, -0.128), (0.009, 0.014, 0.009)), ellipsoid((0.1, -0.014, -0.128), (0.009, 0.014, 0.009)), sphere((0.102, 0, -0.128), 0.007)), 160))], dist=0.08, strength=0.7)
	# Sandale (plage) : semelle, deux brides.
	put("shoe_sandal", [("skin", S(union(ellipsoid((0.06, 0, -0.158), (0.075, 0.046, 0.026)), cone((-0.012, 0, -0.15), (-0.004, 0, -0.1), 0.04, 0.036), k=0.03), 460)), ("welt", S(slab(G, -0.172, -0.002, 0.006), 260)),
		("shoe", tube(bezier([(0.085, 0.054, -0.172), (0.08, 0.04, -0.118), (0.08, -0.04, -0.118), (0.085, -0.054, -0.172)], 9), 0.013, 7, squash=0.6)), ("shoe", tube(bezier([(0.01, 0.046, -0.172), (0.018, 0.045, -0.105), (0.018, -0.045, -0.105), (0.01, -0.046, -0.172)], 9), 0.011, 7, squash=0.6))], dist=0.08, strength=0.7)


# ————————————————————— Sacs —————————————————————

def bags():
	for bk in BODIES:
		bags_for(bk)


def bags_for(bk):
	"""Sac à dos et bandoulière ajustés à la carrure (les sangles suivent le corps)."""
	S = lambda f, tris, lo, hi, step=0.0095: sculpt(f, lo, hi, step, tris)
	body = profile(BODIES[bk], 2.2)
	wear = grow(union(body, mirror(cone((0, 0.12, 0.76), (0.0, 0.16, 0.74), 0.066, 0.05)), k=0.05), 0.046)
	def around(c, d, a, f=wear):
		"""Point du vêtement atteint depuis c dans la direction cos(a)·x + sin(a)·d."""
		v = V(math.cos(a), 0, 0) + math.sin(a) * V(*d)
		r = 0.02
		for _ in range(60):
			r += max(-0.01, min(0.02, -float(f((V(*c) + v * r)[None])[0]) * 0.9))
		return V(*c) + v * r
	back = -0.02 if bk == "b" else (0.03 if bk == "f" else 0.0)
	lo, hi = (-0.46, -0.24, 0.36), (-0.02, 0.24, 0.92)
	sack = bump(union(box((-0.225, 0, 0.6), (0.085, 0.145, 0.165), 0.07), ellipsoid((-0.23, 0, 0.54), (0.105, 0.155, 0.11)), k=0.04), lambda p: 0.004 * noise3(p, 24, 1))
	flap = both(shell(sack, 0.0, 0.016), lambda p: np.maximum(0.655 + 0.25 * (p[..., 0] + 0.3) - p[..., 2], -0.0 - (p[..., 2] - 0.6)), 0.012)
	pocket = box((-0.325, 0, 0.515), (0.036, 0.095, 0.062), 0.03)
	side = mirror(ellipsoid((-0.22, 0.155, 0.53), (0.055, 0.03, 0.065)))
	pieces = [("cloth", S(union(sack, side, k=0.012), 1300, lo, hi)), ("cloth", S(pocket, 420, lo, hi)), ("strap", S(flap, 700, lo, hi))]
	for s in (1, -1):
		face = [(-0.33, s * 0.055, 0.7), (-0.336, s * 0.055, 0.65), (-0.345, s * 0.055, 0.6), (-0.366, s * 0.055, 0.56)]
		pieces.append(("leather", tube(face, 0.013, 7)))
		pieces.append(("metal", sculpt(box((-0.362, s * 0.055, 0.585), (0.009, 0.019, 0.015), 0.005), (-0.39, s * 0.055 - 0.03, 0.55), (-0.33, s * 0.055 + 0.03, 0.62), 0.006, 70)))
	pieces.append(("strap", tube(bezier([(-0.17, -0.035, 0.765), (-0.18, -0.03, 0.82), (-0.18, 0.03, 0.82), (-0.17, 0.035, 0.765)], 8), 0.01, 6)))
	pieces = [(m, x.moved(back)) for m, x in pieces]
	for s in (1, -1):
		# Bretelle : par-dessus l'épaule, le long de la poitrine, sous le bras, retour au sac.
		y0 = s * (0.092 if bk == "f" else 0.106)
		over = [around((0, y0, 0.72), (0, 0, 1), a) for a in np.radians([150, 120, 90, 60, 35, 12])]
		chest_ = [hit(wear, np.array([y0 + s * k]), np.array([z]))[0] for k, z in ((0.0, 0.69), (0.006, 0.64), (0.018, 0.59))]
		under = [around((0, 0, 0.545 - 0.012 * i), (0, s, 0), a) for i, a in enumerate(np.radians([52, 75, 100, 125, 148]))]
		path = np.array([(-0.17 + back, y0 * 0.8, 0.745)] + [tuple(q) for q in over + chest_ + under] + [(-0.18 + back, s * 0.12, 0.48)])
		pieces.append(("strap", sculpt(union(*[cone(path[i], path[i + 1], 0.019, 0.019) for i in range(len(path) - 1)], k=0.008), path.min(0) - 0.05, path.max(0) + 0.05, 0.0092, 640)))
	put("backpack_" + bk, pieces, dist=0.12)
	# Bandoulière : sac sur la hanche gauche, sangle en travers du corps.
	hip = around((0, 0, 0.42), (0, 1, 0), math.pi / 2)[1]
	yb = hip + 0.036
	b = bump(box((0.0, yb, 0.4), (0.1, 0.04, 0.074), 0.03), lambda p: 0.003 * noise3(p, 30))
	lo, hi = (-0.15, yb - 0.09, 0.28), (0.15, yb + 0.09, 0.52)
	fl = both(shell(b, 0.0, 0.012), above(0.39), 0.01)
	d = V(0, yb - 0.02, 0.45) - V(0, -0.1, 0.86)
	n_ = np.linalg.norm(d)
	c = (V(0, yb - 0.02, 0.45) + V(0, -0.1, 0.86)) / 2
	ring_ = np.array([around(c, d / n_, a) for a in np.linspace(0, 2 * math.pi, 26, endpoint=False)])
	put("bag_" + bk, [("cloth", S(b, 520, lo, hi)), ("strap", S(fl, 420, lo, hi, 0.0085)), ("metal", sculpt(box((0.0, yb + 0.052, 0.402), (0.016, 0.007, 0.013), 0.004), (-0.04, yb + 0.02, 0.37), (0.04, yb + 0.09, 0.44), 0.006, 60)),
		("strap", tube(ring_, 0.013, 7, True))], dist=0.12)


def chain():
	"""Chaînette et sa plaque, sur la peau."""
	for bk in ("h", "m"):
		body = profile(BODIES[bk], 2.2)
		if bk == "h":
			body = union(body, mirror(ellipsoid((0.105, 0.078, 0.685), (0.05, 0.078, 0.055))), k=0.035)
		pts = []
		for a in np.linspace(0, 2 * math.pi, 22, endpoint=False):
			z = 0.872 - 0.105 * ((1 + math.cos(a)) / 2) ** 2.5
			d = V(math.cos(a), math.sin(a), 0)
			r = 0.03
			for _ in range(60):
				r += max(-0.01, min(0.02, -float(body((V(0, 0, z) + d * r)[None])[0]) * 0.9))
			pts.append(V(0, 0, z) + d * (r + 0.009))
		put("chain_" + bk, [("metal", tube(np.array(pts), 0.0055, 5, True)), ("metal", sculpt(ellipsoid(tuple(pts[0] + V(0.004, 0, -0.018)), (0.006, 0.013, 0.021)), pts[0] - 0.05, pts[0] + 0.05, 0.006, 90))], ao=False)


# ————————————————————— Proportions d'adulte —————————————————————

# Les pièces sont sculptées à la taille d'une figurine, puis chacune est ramenée aux proportions d'un
# adulte (cinq têtes de haut) : tête plus petite et plus étroite, longues jambes, buste ramassé.
# (hauteurs d'origine → hauteurs finales ; largeurs selon la hauteur). Repères : CharacterModel.
FIT = {
	"head": ([(-1, -0.41), (1, 0.41)], [(0, 0.355)], [(0, 0.345)]),
	"torso": ([(0, 0), (0.36, 0.53), (0.6, 0.685), (0.752, 0.8), (0.862, 0.868), (0.9, 0.892), (1.1, 0.99)], [(0.29, 0.4), (0.34, 0.52), (0.4, 0.74), (0.5, 0.72), (0.75, 0.74), (0.9, 0.68)], [(0.3, 0.72), (0.5, 0.7), (0.75, 0.76), (0.9, 0.7)]),
	"upper": ([(-0.3, -0.31), (-0.15, -0.155), (0, 0), (0.12, 0.1)], [(0, 0.74)], [(0, 0.74)]),
	"fore": ([(-0.3, -0.262), (-0.115, -0.145), (0, 0), (0.1, 0.08)], [(-0.15, 0.66), (-0.1, 0.72)], [(-0.15, 0.66), (-0.1, 0.72)]),
	"thigh": ([(-0.3, -0.44), (-0.17, -0.25), (0, 0), (0.12, 0.1)], [(-0.17, 0.8), (-0.03, 0.96), (0, 0.98)], [(-0.17, 0.76), (0, 0.76)]),
	"shin": ([(-0.19, -0.28), (-0.135, -0.24), (0, 0), (0.1, 0.1)], [(-0.135, 0.82), (0, 0.8)], [(-0.135, 0.8), (0, 0.76)]),
	"shoe": ([(-0.19, -0.28), (0.0, -0.128)], [(-0.14, 0.88), (-0.1, 0.76)], [(-0.14, 0.76), (-0.1, 0.7)]),
}
FIT_OF = {"head": "head", "eyes": "head", "brows": "head", "mouth": "head", "beard": "head", "hair": "head", "glasses": "head", "mask": "head", "torso": "torso", "backpack": "torso",
	"bag": "torso", "chain": "torso", "upper": "upper", "fore": "fore", "wrist": "fore", "thigh": "thigh", "shin": "shin", "shoe": "shoe"}


def fit(name, pieces):
	kind = FIT_OF[name.split("_")[0]] if not name.startswith("ink") else name.split("_")[1]
	zs, xs, ys = FIT[kind]
	za, zb = zip(*zs)
	out = []
	for mat, m in pieces:
		z = m.v[:, 2]
		sx, sy = np.interp(z, *zip(*xs)), np.interp(z, *zip(*ys))
		slope = (np.interp(z + 0.004, za, zb) - np.interp(z - 0.004, za, zb)) / 0.008
		v = np.stack([m.v[:, 0] * sx, m.v[:, 1] * sy, np.interp(z, za, zb)], -1)
		n = m.n / np.stack([sx, sy, np.maximum(slope, 0.2)], -1)
		q = Mesh(v, m.f, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), m.mask)
		q.ao = m.ao
		out.append((mat, q))
	return out


# ————————————————————— Fabrication —————————————————————

def _head_a():
	global HEAD_A
	f = face_volume("a")
	HEAD_A = sculpt(f, (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.02, 900)


def job(arg):
	"""Un paquet de travail par processus (têtes, coiffures et bustes sont répartis)."""
	name, keys = arg
	PARTS.clear()
	_head_a()
	{"heads": lambda: heads(keys), "hairs": lambda: hairs(keys), "torsos": lambda: torsos(keys), "hats": hats, "limbs": limbs,
		"misc": lambda: (glasses(), masks(), bags(), chain())}[name]()
	return PARTS


def main():
	todo = [("torsos", [k]) for k in BODIES] + [("heads", [k]) for k in HEADS] + [("hairs", [k]) for k in STYLES] + [("hats", []), ("limbs", []), ("misc", [])]
	if ONLY:
		todo = [t for t in todo if t[0] in ONLY.split(",")]
	parts = {}
	with mp.get_context("fork").Pool(min(4, os.cpu_count() or 1), maxtasksperchild=1) as pool:
		for r in pool.imap_unordered(job, todo, chunksize=1):
			parts.update(r)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in sorted(parts):
		export(name, fit(name, parts[name]))
	import accessories
	accessories.build()
	save(OUT)
	print(len(parts), "pièces,", sum(len(m.f) for p in parts.values() for _, m in p), "triangles")


if __name__ == "__main__":
	main()
