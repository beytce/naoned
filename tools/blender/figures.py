# Ce que toutes les figurines partagent (étape 40) : la forme des têtes, les silhouettes, et de petits outils de
# sculpture. Les pièces elles-mêmes sont dans people.py (le héros), roles.py (police, bande, premiers rôles) et
# folk.py (tous les autres, garde-robe, coiffures, masques) ; elles s'emboîtent dans CharacterModel :
#   head_<forme>, eyes_*, brows_*, mouth_*, beard_* <forme> ; hair_*, glasses_*, mask_* : centre de la tête ;
#   torso_<tenue>_<carrure>, gear_* : au sol, sous le personnage ;
#   upper_*_l|r : épaule ; fore_*_l|r : coude (avant-bras et main) ; thigh_* : hanche ; shin_*, shoe_* : genou.
# Matériaux = couleurs choisies par le jeu : skin, eye, iris, glint, mouth, teeth, hair, brow, cloth, cloth2,
# rib, pants, shoe, leather, metal, button, tie, white, hat, band, inner…
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *  # noqa: E402,F403
import clay as C  # noqa: E402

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
	# Le héros : visage d'adulte, ovale et doux — plus long, joues moins rondes, menton dessiné.
	"h": {"jaw": (0.04, -0.14, 0.198, 0.182, 0.165), "chin": (0.17, -0.262, 0.05), "cheek": (0.165, 0.108, -0.07, 0.064), "nose": "grown", "ear": 1.0},
	"e": {"jaw": (0.03, -0.11, 0.212, 0.24, 0.15), "chin": (0.18, -0.225, 0.05), "cheek": (0.125, 0.15, -0.155, 0.082), "nose": "droop", "ear": 1.2},
}


NOSES = {
	"straight": ellipsoid((0.27, 0, -0.064), (0.034, 0.028, 0.032)),
	"big": ellipsoid((0.272, 0, -0.07), (0.046, 0.045, 0.038)),
	"long": cone((0.244, 0, -0.012), (0.296, 0, -0.07), 0.02, 0.029),
	"button": ellipsoid((0.27, 0, -0.06), (0.03, 0.03, 0.026)),
	"droop": ellipsoid((0.274, 0, -0.082), (0.042, 0.037, 0.044)),
	"grown": ellipsoid((0.27, 0, -0.068), (0.034, 0.026, 0.034)),
}


def face_volume(kind, ears=True, nose_on=True):
	"""Une tête : trois masses fondues, un nez, deux oreilles. (people.py y ajoute celle du héros.)"""
	h = HEADS[kind]
	jx, jz, a, b, c = h["jaw"]
	cx, cy, cz, cr = h["cheek"]
	x, z, r = h["chin"]
	f = union(CRANIUM, ellipsoid((jx, 0, jz), (a, b, c)), k=0.14)
	f = union(f, mirror(ellipsoid((cx, cy, cz), (cr, cr, cr * 0.9))), k=0.1)
	f = union(f, ellipsoid((x, 0, z), (r, r * 1.25, r * 0.8)), k=0.09)
	if nose_on:
		f = union(f, NOSES[h["nose"]], k=0.04)
	if ears:
		f = union(f, mirror(ellipsoid((-0.012, 0.266, -0.04), (0.04 * h["ear"], 0.03, 0.056 * h["ear"]))), k=0.02)
	return f


NECK = cone((-0.01, 0, -0.18), (-0.02, 0, -0.33), 0.085, 0.075)


def pair(fn):
	"""Trait des deux côtés du visage."""
	a = fn(1)
	return [a, a.mirrored()]


def stubble(kind):
	"""Barbe de trois jours : à fleur de peau, plus sombre que la peau."""
	base = face_volume(kind, ears=False, nose_on=False)
	nz = {"straight": -0.1, "big": -0.112, "long": -0.108, "button": -0.092, "droop": -0.132, "grown": -0.112}[HEADS[kind]["nose"]]
	mz = nz - 0.042

	def low(p):
		ay = np.abs(p[..., 1])
		edge = p[..., 2] - np.where(p[..., 0] > 0.02, mz + 0.018 + np.clip(ay - 0.06, 0, 1) * 0.62, 0.02)
		return edge + 0.012 + 0.2 * np.clip(ay - 0.1, 0, 1)

	def fade(p):
		lip = np.maximum(np.abs(p[..., 2] - (nz + mz) / 2 - 0.004) - 0.03, np.abs(p[..., 1]) - 0.11)
		return np.clip(-np.minimum(np.maximum(low(p), -0.025 - p[..., 0]), lip) / 0.05, 0, 1)
	st = both(both(grow(base, 0.0032), low, 0.002), front(-0.02), 0.004)
	lip_up = both(grow(base, 0.0032), lambda p: np.maximum(np.abs(p[..., 2] - (nz + mz) / 2 - 0.004) - 0.026, np.abs(p[..., 1]) - 0.105), 0.006)
	st = cut(union(st, lip_up), ellipsoid((0.27, 0, mz - 0.002), (0.12, 0.054, 0.016)), 0.006)
	put("beard_stubble_%s_c" % kind, [("stubble", sculpt(st, (-0.1, -0.33, -0.36), (0.38, 0.33, 0.06), 0.0095, 1500, fade))], [])


# ————————————————————— Crâne —————————————————————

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


HBOX = ((-0.46, -0.44, -0.5), (0.46, 0.44, 0.52))

# ————————————————————— Silhouettes —————————————————————

BODIES = {
	"m": [(0.29, 0.10, 0.135, 0.0), (0.37, 0.132, 0.166, 0.0), (0.49, 0.13, 0.155, 0.006), (0.61, 0.134, 0.165, 0.008), (0.71, 0.128, 0.168, 0.004), (0.79, 0.105, 0.138, -0.004), (0.85, 0.07, 0.084, -0.008), (0.9, 0.055, 0.06, -0.01)],
	"b": [(0.29, 0.11, 0.15, 0.0), (0.37, 0.168, 0.198, 0.018), (0.49, 0.2, 0.216, 0.04), (0.61, 0.172, 0.2, 0.026), (0.71, 0.14, 0.18, 0.006), (0.79, 0.11, 0.142, -0.004), (0.85, 0.075, 0.088, -0.008), (0.9, 0.06, 0.066, -0.01)],
	"f": [(0.29, 0.10, 0.138, 0.0), (0.37, 0.13, 0.168, -0.002), (0.49, 0.1, 0.122, 0.0), (0.61, 0.12, 0.142, 0.01), (0.69, 0.12, 0.146, 0.012), (0.78, 0.09, 0.12, -0.002), (0.85, 0.06, 0.07, -0.008), (0.9, 0.05, 0.053, -0.01)],
}
BLO, BHI = (-0.42, -0.44, 0.1), (0.46, 0.44, 0.98)
SH_Y, SH_Z = 0.178, 0.752


# La tête « a » en gros : elle fait de l'ombre aux cols et aux coiffures.
HEAD_A = None


def shade_head():
	global HEAD_A
	HEAD_A = sculpt(face_volume("a"), (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.02, 900)
