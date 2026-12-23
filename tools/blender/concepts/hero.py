# Essai de direction du héros (étape 40, plan : docs/personnages_animations.md). PAS dans le jeu : build.sh ne le lance pas.
# Lancer : .blender/bin/python tools/blender/concepts/hero.py sortie.glb
# Pièces : head_j, eyes_set_j, brows_set_j, mouth_set_j, hair_masses, torso_concept_m (blouson à grand col et foulard, matière « band »).
# Couleurs de l'essai : peau #dca27a, cheveux #22150f, blouson #153f49, maillot #efe6d2 rayé, pantalon #2c3448, chaussures #7a2f26, foulard #b3322a.
# Matière mate essayée dans figure.gdshader : reflet large (gloss = exp2(2.6)) et faible (0,085 ; brillant 0,16 ; œil 0), couleurs
# approfondies à 0,42 (peau 0,35), lumière propre ramenée à (0,05 0,04 0,05). Taille de tête B : HEAD_SIZE 0,78 ; C : 0,55.
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT_ = sys.argv[-1]
import bpy
import numpy as np
from clay import *
import clay as C
import figures as F
from figures import sph, hairline, scalp, put, PARTS, CRANIUM, above, below, front, pair, BODIES, BLO, BHI, SH_Y, SH_Z

F._head_a()
Y, Z = 0.1, -0.028

def face(ears=True, nose=True):
	f = union(CRANIUM, ellipsoid((0.036, 0, -0.118), (0.208, 0.214, 0.155)), k=0.14)
	f = union(f, mirror(ellipsoid((0.15, 0.115, -0.095), (0.07, 0.07, 0.065))), k=0.1)
	f = union(f, ellipsoid((0.165, 0, -0.226), (0.052, 0.062, 0.04)), k=0.09)
	if nose:
		f = union(f, ellipsoid((0.272, 0, -0.068), (0.03, 0.024, 0.026)), k=0.035)
	if ears:
		f = union(f, mirror(ellipsoid((-0.012, 0.268, -0.04), (0.04, 0.03, 0.054))), k=0.02)
	return f

full = union(face(), F.NECK, k=0.03)
def warm(p):
	q = p.copy(); q[..., 1] = np.abs(q[..., 1])
	g = lambda x, y, z, r: np.exp(-((q - V(x, y, z)) ** 2).sum(-1) / (r * r))
	return 0.5 * g(0.2, 0.16, -0.1, 0.07) + 0.45 * g(0.3, 0, -0.07, 0.035)
put("head_j", [("skin", sculpt(full, (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.0115, 1700, warm))], dist=0.16, strength=0.8)
flat = face(False, False)
eyes = []
for s in (1, -1):
	eyes.append(("eye", dab(flat, s * Y, Z, 0.0235, 0.054, 0.008, 0.0015, seg=20, tilt=-s * 5)))
	eyes.append(("glint", dab(flat, s * Y + 0.007, Z + 0.026, 0.008, 0.011, 0.002, 0.0102, seg=10, rings=2)))
put("eyes_set_j", eyes, ao=False)
put("brows_set_j", [("brow", m) for m in pair(lambda s: stroke(flat, [(Y - 0.056, Z + 0.076), (Y - 0.004, Z + 0.096), (Y + 0.062, Z + 0.1)], 0.016, 0.014, 0.001, 12, 7, (0.9, 0.25)))], ao=False)
mz = -0.142
put("mouth_set_j", [("mouth", stroke(flat, [(-0.03, mz - 0.004), (0.004, mz - 0.003), (0.034, mz + 0.006)], 0.0062, 0.0025, 0.0015, 12, 5, (0.4, 0.3)))], ao=False)

L = [
	lock([sph(44, 72, 1.02), sph(14, 66, 1.3), sph(-20, 44, 1.34), sph(-46, 12, 1.17)], 0.1, n=12, tip=0.1),
	lock([sph(44, 66, 1.02), sph(28, 54, 1.27), sph(6, 36, 1.29), sph(-16, 15, 1.2)], 0.082, n=11, tip=0.1),
	lock([sph(50, 62, 1.02), sph(58, 48, 1.22), sph(64, 24, 1.22), sph(56, 0, 1.15)], 0.074, n=10, tip=0.1),
	lock([sph(-30, 76, 1.02), sph(-62, 58, 1.26), sph(-80, 28, 1.2), sph(-80, -8, 1.1)], 0.088, n=11, tip=0.12),
	lock([sph(84, 74, 1.02), sph(94, 46, 1.23), sph(97, 14, 1.16), sph(92, -12, 1.09)], 0.084, n=11, tip=0.12),
	lock([sph(12, 76, 1.02), sph(-14, 88, 1.34), sph(-150, 80, 1.46), sph(-170, 66, 1.5)], 0.056, n=10, tip=0.08),
]
for az in (132, 180, 228):
	L.append(lock([sph(az, 80, 1.02), sph(az, 50, 1.25), sph(az, 12, 1.18), sph(az + 8, -24, 1.13)], 0.108, n=12, tip=0.14))
for az in (150, 186, 220):
	L.append(lock([sph(az, 2, 1.03), sph(az, -24, 1.1), sph(az + 8, -46, 1.21)], 0.064, n=9, tip=0.08))
put("hair_masses", [("hair", F.hair_mesh(union(scalp(0.026, front_z=0.17), *L, k=0.014), 1900))], [F.HEAD_A], dist=0.16, strength=0.9)

# Buste : blouson à grand col, trois formes seulement.
body = profile(BODIES["m"], 2.2)
arms = mirror(cone((0, 0.12, 0.76), (0.0, SH_Y + 0.004, SH_Z - 0.012), 0.066, 0.05))
chest = union(body, arms, k=0.05)
S = lambda f, tris=900, step=0.0105: sculpt(f, BLO, BHI, step, tris)
def wear(t0, hem, flare=0.0, top=0.862, z0=0.6, k=0.026):
	f = lambda p: chest(np.concatenate([p[..., :2], np.maximum(p[..., 2:], 0.375)], -1)) - t0 - flare * np.clip((z0 - p[..., 2]) / max(0.05, z0 - hem), 0, 1.4) ** 1.4
	return both(both(f, above(hem), k), below(top), 0.012)
pelvis = union(both(grow(body, 0.012), below(0.47), 0.01), mirror(sphere((0, 0.078, 0.35), 0.082)), k=0.03)
neck = union(cone((-0.012, 0, 0.77), (-0.02, 0, 0.93), 0.066, 0.068), both(body, above(0.72)), k=0.03)
jo = wear(0.036, 0.375, 0.03)
op = lambda p: np.maximum(np.abs(p[..., 1]) - np.interp(p[..., 2], [0.36, 0.6, 0.9], [0.022, 0.05, 0.098]), 0.02 - p[..., 0])
hemband = cut(both(grow(jo, 0.006), lambda p: np.abs(p[..., 2] - 0.4) - 0.024, 0.012), op, 0.01)
inner = wear(0.012, 0.37, 0.01)
scarf = union(torus((-0.004, 0, 0.862), 0.108, 0.046, (0.26, 0, 1), 0.96, 1.08), torus((0.004, 0, 0.832), 0.12, 0.036, (0.32, 0, 1), 0.98, 1.08), k=0.012)
knot = ellipsoid((-0.13, 0.03, 0.85), (0.035, 0.042, 0.038))
def tail(pts, w, t):
	c = bezier(pts, 12)
	segs = []
	for i in range(11):
		d = c[i + 1] - c[i]
		segs.append(box(tuple((c[i] + c[i + 1]) / 2), (t, w * (0.55 + 0.055 * i), np.linalg.norm(d) * 0.5 + 0.012), 0.009, rot("y", math.degrees(math.atan2(d[0], d[2])))))
	return union(*segs, k=0.012)
tails = union(tail([(-0.14, 0.035, 0.85), (-0.215, 0.06, 0.78), (-0.2, 0.07, 0.64), (-0.265, 0.09, 0.5)], 0.05, 0.012),
	tail([(-0.14, 0.02, 0.85), (-0.2, -0.015, 0.79), (-0.19, -0.03, 0.7), (-0.235, -0.045, 0.6)], 0.044, 0.012), k=0.004)
put("torso_concept_m", [("cloth2", S(cut(jo, op, 0.02), 1300)), ("rib", S(hemband, 420)), ("cloth", S(inner, 600)), ("skin", S(neck, 360)), ("pants", S(pelvis, 420)),
	("band", S(union(scarf, knot, k=0.014), 900)), ("band", sculpt(tails, (-0.4, -0.16, 0.4), (-0.08, 0.22, 0.92), 0.0085, 800))], [F.HEAD_A.mirrored().moved(0, 0, 1.1)], 0.2, 0.8)

bpy.ops.wm.read_factory_settings(use_empty=True)
for n in sorted(PARTS):
	export(n, PARTS[n])
save(OUT_)
print(sum(len(m.f) for p in PARTS.values() for _, m in p), "triangles")
