# Figurines « trois formes » (étape 40, voir docs/personnages_animations.md) : le héros ici, les habitants du
# parcours témoin dans roles.py. Lancer : python people.py <sortie.glb>  (voir build.sh)
#
# Principes : une coiffe, un buste, des jambes ; de grandes masses lisses, presque aucun détail ; tout doit se lire
# à la distance du jeu. Les pièces portent le nom de celles de figures.py avec « _c » à la fin : CharacterModel les
# prend à la place des anciennes pour les apparences marquées « clay ».
#   head_j, eyes_set*_<tête>, brows_set*_<tête>, mouth_set*_<tête> ; hair_masses ;
#   torso_jacket_<carrure>_c, neck_knot_<carrure> (le foulard, sur n'importe quelle tenue) ;
#   upper_*_c, fore_*_c, thigh_*_c, shin_*_c, shoe_*_c.
import math
import multiprocessing as mp
import pickle
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *  # noqa: E402,F403
import figures as F  # noqa: E402
import roles as R  # noqa: E402
import folk as K  # noqa: E402
from figures import sph, scalp, put, PARTS, CRANIUM, above, below, front, pair, BODIES, BLO, BHI, SH_Y, SH_Z  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "people_kit.glb"
ONLY = os.environ.get("ONLY", "")

# ————————————————————— Tête du héros —————————————————————

EY, EZ = 0.1, -0.028


def face_j(ears=True, nose=True):
	"""Ovale doux, menton dessiné, une petite bosse pour le nez."""
	f = union(CRANIUM, ellipsoid((0.036, 0, -0.118), (0.208, 0.214, 0.155)), k=0.14)
	f = union(f, mirror(ellipsoid((0.15, 0.115, -0.095), (0.07, 0.07, 0.065))), k=0.1)
	f = union(f, ellipsoid((0.165, 0, -0.226), (0.052, 0.062, 0.04)), k=0.09)
	if nose:
		f = union(f, ellipsoid((0.272, 0, -0.068), (0.03, 0.024, 0.026)), k=0.035)
	if ears:
		f = union(f, mirror(ellipsoid((-0.012, 0.268, -0.04), (0.04, 0.03, 0.054))), k=0.02)
	return f


F.HEADS["j"] = {"jaw": (0.036, -0.118, 0.208, 0.214, 0.155), "chin": (0.165, -0.226, 0.05), "cheek": (0.15, 0.115, -0.095, 0.07), "nose": "button", "ear": 1.0}
_folk_face = F.face_volume
F.face_volume = lambda kind, ears=True, nose_on=True: face_j(ears, nose_on) if kind == "j" else _folk_face(kind, ears, nose_on)


def warm(p):
	q = p.copy()
	q[..., 1] = np.abs(q[..., 1])
	g = lambda x, y, z, r: np.exp(-((q - V(x, y, z)) ** 2).sum(-1) / (r * r))
	return 0.5 * g(0.2, 0.16, -0.1, 0.07) + 0.45 * g(0.3, 0, -0.07, 0.035)


def head_j():
	full = union(face_j(), F.NECK, k=0.03)
	put("head_j", [("skin", sculpt(full, (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.0115, 1600, warm))], dist=0.16, strength=0.8)


def traits(kind):
	"""Le regard décidé : deux ovales étroits, un trait de sourcil, un trait de bouche, et leurs expressions."""
	flat = F.face_volume(kind, ears=False, nose_on=False)
	y, z = EY, EZ
	mz = {"a": -0.142, "b": -0.154, "c": -0.15, "d": -0.134, "h": -0.154, "e": -0.174, "j": -0.142}[kind]

	def eyes(rz, up=0.0):
		out = []
		for s in (1, -1):
			out.append(("eye", dab(flat, s * y, z + up, 0.0235, rz, 0.008, 0.0015, seg=20, tilt=-s * 5)))
			out.append(("glint", dab(flat, s * y + 0.007, z + up + rz * 0.48, 0.0085, 0.0115, 0.002, 0.0102, seg=10, rings=2)))
		return out
	put("eyes_set_" + kind, eyes(0.054), ao=False)
	put("eyes_setwide_" + kind, eyes(0.066, 0.006), ao=False)
	# Yeux serrés (effort, douleur) : deux traits qui plongent vers le nez.
	shut = pair(lambda s: stroke(flat, [(y - 0.045, z - 0.016), (y - 0.004, z + 0.004), (y + 0.05, z + 0.016)], 0.0115, 0.007, 0.002, 12, 5, (0.4, 0.3)))
	put("eyes_setshut_" + kind, [("eye", m) for m in shut], ao=False)
	brow = lambda a, b, c, w=0.0165: [("brow", m) for m in pair(lambda s: stroke(flat, [(y - 0.056, z + a), (y - 0.004, z + b), (y + 0.062, z + c)], w, 0.014, 0.001, 12, 7, (0.9, 0.25)))]
	put("brows_set_" + kind, brow(0.076, 0.096, 0.1), ao=False)
	put("brows_setangry_" + kind, brow(0.052, 0.083, 0.108, 0.019), ao=False)
	put("brows_setfear_" + kind, brow(0.126, 0.118, 0.09), ao=False)
	line = lambda pts, w=0.0062: [("mouth", stroke(flat, pts, w, 0.0025, 0.0015, 12, 5, (0.4, 0.3)))]
	put("mouth_set_" + kind, line([(-0.03, mz - 0.004), (0.004, mz - 0.003), (0.034, mz + 0.006)]), ao=False)
	put("mouth_setgrit_" + kind, [("teeth", dab(flat, 0, mz - 0.004, 0.036, 0.0135, 0.002, 0.001, seg=18, rings=2))]
		+ line([(-0.042, mz - 0.017), (0, mz + 0.015), (0.042, mz - 0.017)], 0.0065) + line([(-0.042, mz - 0.017), (0, mz - 0.021), (0.042, mz - 0.017)], 0.005), ao=False)
	put("mouth_setopen_" + kind, [("mouth", dab(flat, 0, mz - 0.006, 0.02, 0.026, 0.003, 0.001, seg=18))], ao=False)


# ————————————————————— Cheveux —————————————————————

def hair_masses():
	"""Une dizaine de grosses mèches et un épi : la silhouette du héros, sans un seul fin sillon."""
	L = [
		lock([sph(44, 72, 1.02), sph(14, 66, 1.3), sph(-20, 44, 1.34), sph(-46, 12, 1.17)], 0.1, n=12, tip=0.1),
		lock([sph(44, 66, 1.02), sph(28, 54, 1.27), sph(6, 36, 1.29), sph(-16, 15, 1.2)], 0.082, n=11, tip=0.1),
		lock([sph(50, 62, 1.02), sph(58, 48, 1.22), sph(64, 24, 1.22), sph(56, 0, 1.15)], 0.074, n=10, tip=0.1),
		lock([sph(-30, 76, 1.02), sph(-62, 58, 1.26), sph(-80, 28, 1.2), sph(-80, -8, 1.1)], 0.088, n=11, tip=0.12),
		lock([sph(84, 74, 1.02), sph(94, 46, 1.23), sph(97, 14, 1.16), sph(92, -12, 1.09)], 0.084, n=11, tip=0.12),
		# L'épi, au sommet : la signature vue d'en haut.
		lock([sph(12, 74, 1.02), sph(0, 88, 1.36), sph(-155, 78, 1.52), sph(-172, 62, 1.58)], 0.062, n=10, tip=0.08),
	]
	for az in (132, 180, 228):
		L.append(lock([sph(az, 80, 1.02), sph(az, 50, 1.25), sph(az, 12, 1.2), sph(az + 8, -22, 1.14)], 0.112, n=14, tip=0.18))
	# Nuque courte : elle laisse voir le nœud du foulard.
	for az in (150, 186, 220):
		L.append(lock([sph(az, 2, 1.03), sph(az, -20, 1.1), sph(az + 8, -38, 1.18)], 0.062, n=9, tip=0.08))
	put("hair_masses", [("hair", sculpt(union(scalp(0.026, front_z=0.17), *L, k=0.026), F.HBOX[0], F.HBOX[1], 0.0115, 2100, soft=0.018))], [F.HEAD_A], dist=0.16, strength=0.9)


# ————————————————————— Bustes —————————————————————

def shell_of(bk):
	body = profile(BODIES[bk], 2.2)
	arms = mirror(cone((0, 0.12, 0.76), (0.0, SH_Y + 0.004, SH_Z - 0.012), 0.066, 0.05))
	return body, union(body, arms, k=0.05)


def torsos(kinds):
	S = lambda f, tris=900, step=0.0105: sculpt(f, BLO, BHI, step, tris)
	for bk in kinds:
		body, chest = shell_of(bk)

		def wear(t0, hem, flare=0.0, top=0.862, z0=0.6, k=0.026):
			f = lambda p: chest(np.concatenate([p[..., :2], np.maximum(p[..., 2:], 0.375)], -1)) - t0 - flare * np.clip((z0 - p[..., 2]) / max(0.05, z0 - hem), 0, 1.4) ** 1.4
			return both(both(f, above(hem), k), below(top), 0.012)
		pelvis = union(both(grow(body, 0.012), below(0.47), 0.01), mirror(sphere((0, 0.078, 0.35), 0.082)), k=0.03)
		neck = union(cone((-0.012, 0, 0.77), (-0.02, 0, 0.93), 0.066, 0.068), both(body, above(0.72)), k=0.03)
		# Blouson : une seule coque gonflée, ouverte devant, un gros bord-côte en bas, un col montant.
		jo = wear(0.04, 0.375, 0.034)
		op = lambda p: np.maximum(np.abs(p[..., 1]) - np.interp(p[..., 2], [0.36, 0.6, 0.9], [0.024, 0.052, 0.1]), 0.02 - p[..., 0])
		hem = cut(both(grow(jo, 0.007), lambda p: np.abs(p[..., 2] - 0.4) - 0.025, 0.012), op, 0.01)
		collar = both(cut(torus((-0.012, 0, 0.842), 0.13, 0.034, (0.22, 0, 1), 0.98, 1.1), lambda p: np.maximum(np.abs(p[..., 1]) - 0.075, 0.03 - p[..., 0]), 0.012), below(0.9), 0.01)
		put("torso_jacket_%s_c" % bk, [("cloth2", S(union(cut(jo, op, 0.02), collar, k=0.012), 1250)), ("rib", S(hem, 340)), ("cloth", S(wear(0.012, 0.37, 0.01), 520)),
			("skin", S(neck, 260)), ("pants", S(pelvis, 360))], [F.HEAD_A.mirrored().moved(0, 0, 1.1)], 0.2, 0.8)
		scarf(bk, chest)


def ribbon(pts, w0, w1, t, n=15, seg=12):
	"""Pan de tissu : une bande souple qui s'élargit, coupée en biais au bout. Masque : 0 au nœud → 1 au bout."""
	c = bezier(pts, n)
	d = np.gradient(c, axis=0)
	d /= length(d)[:, None]
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	flat = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.55
	thick = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.8
	rows = []
	for i in range(n):
		k = i / (n - 1)
		side = V(0, 1, 0) - d[i] * d[i][1]
		side /= np.linalg.norm(side)
		out = np.cross(d[i], side)
		w = w0 + (w1 - w0) * k ** 0.8
		# Le bout descend plus d'un côté que de l'autre ; un pli léger court le long de la bande.
		skew = d[i][None] * (flat[:, None] * 0.02 * max(0.0, k - 0.75) * 4)
		rows.append(c[i] + side * (flat * w)[:, None] + out * (thick * t + 0.012 * k * np.cos(flat * 2.6))[:, None] + skew)
	rows = [np.repeat(rows[0].mean(0)[None], seg, 0)] + rows + [np.repeat(rows[-1].mean(0)[None], seg, 0)]
	m = grid_mesh(np.array(rows), True)
	mid = m.v - np.repeat(np.array([r_.mean(0) for r_ in rows]), seg, 0)
	if (m.n * mid).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	m.mask = np.repeat(np.concatenate([[0], np.linspace(0, 1, n), [1]]), seg)
	return m


def scarf(bk, chest):
	"""Foulard noué sur la nuque : gros rouleau posé sur les épaules, pointe courte devant, deux pans dans le dos."""
	back = {"m": 0.0, "b": -0.03, "f": 0.02}[bk]
	wide = {"m": 1.0, "b": 1.06, "f": 0.94}[bk]
	roll = union(torus((0.0, 0, 0.848), 0.126 * wide, 0.05, (0.3, 0, 1), 1.0, 1.1), torus((0.012, 0, 0.812), 0.146 * wide, 0.034, (0.36, 0, 1), 1.0, 1.08), k=0.014)
	over = grow(chest, 0.052)
	tip = both(both(shell(over, -0.012, 0.012), front(0.035), 0.012), lambda p: np.maximum((np.abs(p[..., 1]) - 0.95 * (p[..., 2] - 0.655)) * 0.72, p[..., 2] - 0.83), 0.014)
	knot = ellipsoid((-0.165 + back, 0.012, 0.836), (0.042, 0.052, 0.045))
	S = lambda f, tris, lo=(-0.42, -0.3, 0.3), hi=(0.32, 0.3, 0.96), step=0.0095: sculpt(f, lo, hi, step, tris)
	k = V(-0.175 + back, 0.012, 0.836)
	tails = []
	for (y1, y2, z2, w0, w1) in ((0.055, 0.085, 0.43, 0.036, 0.062), (-0.03, -0.052, 0.515, 0.034, 0.056)):
		tails.append(("tail", ribbon([tuple(k), (-0.235 + back, y1 * 0.7, 0.8), (-0.232 + back, y1, 0.64), (-0.262 + back, y2, z2)], w0, w1, 0.012)))
	put("neck_knot_" + bk, [("band", S(union(roll, tip, knot, k=0.016), 900))], [F.HEAD_A.mirrored().moved(0, 0, 1.1)], 0.16, 0.7)
	# Origine au nœud (voir KNOT dans character_model.gd) : le shader plie les pans autour de ce point.
	put("neck_tails_" + bk, [(n, m.moved(*-k)) for n, m in tails], dist=0.1, strength=0.5)


# ————————————————————— Bras et jambes —————————————————————

def limbs():
	A = lambda f, tris, lo=(-0.13, -0.13, -0.3), hi=(0.13, 0.13, 0.12), step=0.0085, mask=None: sculpt(f, lo, hi, step, tris, mask)
	# Manche gonflée : un seul pli, au coude.
	fold = lambda p: 0.0035 * np.sin(np.clip((p[..., 2] + 0.15) * 62, -math.pi, math.pi))
	upper = A(bump(cone((0, 0.004, 0.0), (0, -0.02, -0.15), 0.075, 0.07), fold), 260)
	# Main : une moufle à demi fermée, le pouce devant, deux sillons pour les doigts. Tient aussi bien une arme qu'un volant.
	c = V(0.03, 0.006, -0.172)
	palm = union(ellipsoid(c, (0.05, 0.036, 0.05)), ellipsoid(c + V(0.004, 0.012, -0.042), (0.046, 0.036, 0.034)), k=0.02)
	grooves = union(*[cone(c + V(dx, -0.034, -0.02), c + V(dx, 0.0, -0.086), 0.0045, 0.0045) for dx in (-0.014, 0.012)], k=0.001)
	hand = union(cut(palm, grooves, 0.008), cone(c + V(0.036, 0.004, 0.014), c + V(0.056, 0.026, -0.022), 0.019, 0.0165), k=0.012)
	hand = union(hand, cone((0.026, 0.004, -0.115), (0.028, 0.005, -0.14), 0.027, 0.028), k=0.014)
	red = lambda p: 0.4 * np.exp(-((p[..., 2] + 0.225) / 0.03) ** 2)
	sleeve = both(cone((0, 0, 0), (0.026, 0.004, -0.118), 0.071, 0.06), above(-0.09), 0.012)
	cuff = both(cone((0.02, 0.003, -0.08), (0.027, 0.004, -0.13), 0.05, 0.046), lambda p: np.abs(p[..., 2] + 0.106) - 0.02, 0.012)

	def sides(name, pieces):
		put(name + "_r_c", pieces, (), 0.12, 0.7)
		PARTS[name + "_l_c"] = [(m, x.mirrored()) for m, x in PARTS[name + "_r_c"]]
	sides("upper_thick", [("cloth", upper)])
	sides("fore_rib", [("cloth", A(sleeve, 240)), ("rib", A(cuff, 200)), ("skin", A(hand, 460, (-0.06, -0.07, -0.31), (0.13, 0.09, -0.07), 0.0068, red))])
	Lg = lambda f, tris, step=0.009, mask=None: sculpt(f, (-0.14, -0.14, -0.26), (0.2, 0.14, 0.12), step, tris, mask)
	# La cuisse recouvre le mollet, d'un pli net au genou : deux surfaces de même rayon s'entremêlaient.
	put("thigh_pants_c", [("pants", Lg(both(cone((0, 0, 0.0), (0.003, 0, -0.17), 0.085, 0.0765), above(-0.192), 0.012), 230))], dist=0.1, strength=0.6)
	straight = both(cone((0, 0, 0.0), (0, 0, -0.135), 0.0685, 0.069), above(-0.12), 0.012)
	turn = both(cone((0, 0, -0.07), (0, 0, -0.13), 0.082, 0.083), lambda p: np.abs(p[..., 2] + 0.104) - 0.024, 0.014)
	put("shin_cuff_c", [("pants", Lg(straight, 200)), ("pants", Lg(turn, 240, mask=lambda p: np.ones(len(p)) * 0.8))], dist=0.1, strength=0.6)
	put("shin_pants_c", [("pants", Lg(both(cone((0, 0, 0.0), (0.002, 0, -0.16), 0.0685, 0.078), above(-0.148), 0.014), 260))], dist=0.1, strength=0.6)
	sneaker()


def sneaker():
	"""Basket : une grosse forme ronde, une semelle claire, deux lacets épais."""
	G = -0.19
	S = lambda f, tris, step=0.0078: sculpt(f, (-0.13, -0.12, -0.2), (0.22, 0.12, -0.02), step, tris)

	def slab(z0, z1, g, k):
		def foot(p):
			x, y = p[..., 0], p[..., 1]
			t = np.clip((x + 0.02) / 0.115, 0, 1)
			return np.sqrt((x + 0.02 - t * 0.115) ** 2 + y ** 2) - (0.053 + 0.012 * t) - g
		return both(foot, lambda p: np.maximum(z0 - p[..., 2], p[..., 2] - z1), k)
	up = union(ellipsoid((0.084, 0, -0.152), (0.08, 0.064, 0.056)), ellipsoid((-0.018, 0, -0.145), (0.058, 0.056, 0.062)), cone((-0.01, 0, -0.13), (-0.008, 0, -0.09), 0.056, 0.058), k=0.04)
	up = both(up, above(-0.172), 0.006)
	toe = both(both(grow(up, 0.011), front(0.106), 0.008), below(-0.136), 0.008)
	laces = [("lace", tube(bezier([(x - 0.004, 0.032, z - 0.02), (x + 0.006, 0.013, z + 0.007), (x + 0.006, -0.013, z + 0.007), (x - 0.004, -0.032, z - 0.02)], 6), 0.0088, 6)) for x, z in ((0.045, -0.088), (0.074, -0.095))]
	put("shoe_sneaker_c", [("shoe", S(up, 380)), ("sole", S(slab(G, -0.16, 0.006, 0.01), 240)), ("sole", S(toe, 170))] + laces, dist=0.08, strength=0.7)


# ————————————————————— Fabrication —————————————————————

def job(arg):
	name, key = arg
	PARTS.clear()
	F.shade_head()
	{"head": head_j, "traits": lambda: traits(key), "hair": hair_masses, "torso": lambda: torsos([key]), "limbs": limbs,
		"roles": lambda: R.torsos(key), "rlimbs": R.limbs, "hats": R.hats, "things": R.things, "hairs": R.hairs, "moods": lambda: R.traits(key),
		"faces": lambda: (K.head(key, warm) if key != "j" else None, K.traits(key), K.beards(key), K.cover(key), F.stubble(key)), "folkhair": lambda: K.hair(key), "folkhats": K.hats, "folkwear": lambda: K.torsos(key),
		"folkbits": lambda: (K.limbs(), K.glasses(), K.masks(), K.headgear(), K.things())}[name]()
	return dict(PARTS)


def main():
	todo = [("head", "")] + [("traits", k) for k in "abcdehj"] + [("hair", "")] + [("torso", k) for k in BODIES] + [("limbs", "")]
	todo += [("roles", k) for k in BODIES] + [("rlimbs", ""), ("hats", ""), ("hairs", ""), ("things", "")] + [("moods", k) for k in "abcdehj"]
	todo += [("folkwear", k) for k in BODIES] + [("folkhats", ""), ("folkbits", "")] + [("folkhair", k) for k in K.HAIRS] + [("faces", k) for k in "abcdehj"]
	parts = {}
	# ONLY=folkhats,hats : ne refait que ces ateliers ; les autres viennent de KEEP (dossier de brouillon), s'il est donné.
	keep = os.environ.get("KEEP", "")
	if ONLY:
		for t in [t for t in todo if t[0] not in ONLY.split(",")]:
			if keep:
				with open("%s/%s_%s.pickle" % ((keep,) + t), "rb") as f:
					parts.update(pickle.load(f))
		todo = [t for t in todo if t[0] in ONLY.split(",")]
	with mp.get_context("fork").Pool(min(4, os.cpu_count() or 1), maxtasksperchild=1) as pool:
		for t, r in zip(todo, pool.imap(job, todo, chunksize=1)):
			parts.update(r)
			if keep:
				with open("%s/%s_%s.pickle" % ((keep,) + t), "wb") as f:
					pickle.dump(r, f)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for n in sorted(parts):
		export(n, parts[n])
	save(OUT)
	print(len(parts), "pièces,", sum(len(m.f) for p in parts.values() for _, m in p), "triangles")


if __name__ == "__main__":
	main()
