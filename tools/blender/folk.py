# Tous les autres habitants « trois formes » (étape 40, morceau 3) : visages, coiffures, chapeaux de rôle, tenues,
# sacs, lunettes, masques et outils de métier. Mêmes règles que le héros et les rôles du parcours (people.py, qui
# appelle ce module, et roles.py) : grandes masses lisses, presque aucun détail, cinq couleurs au plus.
from clay import *  # noqa: F403
import figures as F
import roles as R
from figures import sph, scalp, hairline, put, PARTS, CRANIUM, NECK, above, below, front, pair, BODIES
from roles import mass, style, tailor

# ————————————————————— Têtes —————————————————————

def head(kind, warm):
	put("head_%s_c" % kind, [("skin", sculpt(union(F.face_volume(kind), NECK, k=0.03), (-0.32, -0.36, -0.36), (0.4, 0.36, 0.33), 0.0115, 1500, warm))], dist=0.16, strength=0.8)


MZ = {"a": -0.142, "b": -0.154, "c": -0.15, "d": -0.134, "h": -0.154, "e": -0.174, "j": -0.142}


def traits(kind):
	"""Les autres yeux, sourcils et bouches (choix du visage, passants), dans la même famille que le regard « set »."""
	flat = F.face_volume(kind, ears=False, nose_on=False)
	y, z, mz = 0.1, -0.028, MZ[kind]
	K = lambda name, pieces: put("%s_%s_c" % (name, kind), pieces, ao=False)

	def eyes(ry, rz, tilt=5, up=0.0, iris=True, top=None):
		out = []
		for s in (1, -1):
			shape = None if top is None else (lambda a: np.minimum(1.0, top / np.maximum(np.sin(a), 1e-3)) * np.where(np.sin(a) > 0, 1, 1))
			out.append(("eye", dab(flat, s * y, z + up, ry, rz, 0.008, 0.0015, seg=20, tilt=-s * tilt, shape=shape)))
			if iris:
				# Un croissant de couleur au bas de l'œil : on ne le voit que de près.
				moon = lambda a: np.where(np.sin(a) > 0, np.maximum(0.3, 1 - 0.8 * np.sin(a)), 1.0)
				out.append(("iris", dab(flat, s * y, z + up - rz * 0.42, ry * 0.7, rz * 0.42, 0.0022, 0.0088, seg=14, rings=2, shape=moon)))
			gz = z + up + rz * (0.48 if top is None else top - 0.34)
			out.append(("glint", dab(flat, s * y + 0.007, gz, 0.0085, 0.0115 if top is None else 0.009, 0.002, 0.0106, seg=10, rings=2)))
		return out
	line = lambda pts, w, mat="eye", tp=(0.4, 0.25): [(mat, m) for m in pair(lambda s: stroke(flat, pts, w, 0.007, 0.002, 11, 5, tp))]
	K("eyes_open", eyes(0.029, 0.058, 3))
	K("eyes_grown", eyes(0.024, 0.045))
	# Cils : une seule virgule au coin, bien épaisse.
	lash = line([(y - 0.026, z + 0.036), (y + 0.008, z + 0.056), (y + 0.034, z + 0.044), (y + 0.056, z + 0.052)], 0.0125, tp=(0.35, 0.12))
	K("eyes_lash", eyes(0.0255, 0.054) + lash)
	put("eyes_setlash_%s_c" % kind, eyes(0.0245, 0.054, iris=False) + lash, ao=False)
	# Mi-clos : l'ovale coupé net par la paupière.
	lid = line([(y - 0.036, z + 0.008), (y, z + 0.018), (y + 0.044, z + 0.012)], 0.0085)
	K("eyes_half", eyes(0.0265, 0.052, top=0.3) + lid)
	put("eyes_sethalf_%s_c" % kind, eyes(0.0255, 0.052, iris=False, top=0.3) + lid, ao=False)
	K("eyes_happy", line([(y - 0.044, z - 0.012), (y - 0.016, z + 0.03), (y + 0.02, z + 0.03), (y + 0.048, z - 0.012)], 0.0115))
	# — Sourcils : un trait, une humeur —
	def brow(name, a, b, c, w, tp=(0.8, 0.25)):
		K("brows_" + name, [("brow", m) for m in pair(lambda s: stroke(flat, [(y - 0.054, z + a), (y - 0.002, z + b), (y + 0.06, z + c)], w, 0.014, 0.001, 12, 7, tp))])
	brow("soft", 0.088, 0.112, 0.092, 0.0145)
	brow("thin", 0.096, 0.122, 0.094, 0.0095, (0.6, 0.2))
	brow("thick", 0.082, 0.104, 0.098, 0.0215)
	brow("bushy", 0.084, 0.108, 0.078, 0.027)
	brow("stern", 0.056, 0.088, 0.106, 0.019)
	brow("worried", 0.122, 0.114, 0.084, 0.0145)
	brow("grown", 0.076, 0.094, 0.09, 0.0175)
	# — Bouches —
	lip = lambda pts, w=0.0066: ("mouth", stroke(flat, pts, w, 0.0025, 0.0015, 12, 5, (0.4, 0.3)))
	K("mouth_smile", [lip([(-0.05, mz + 0.012), (-0.02, mz - 0.018), (0.02, mz - 0.018), (0.05, mz + 0.012)])])
	K("mouth_flat", [lip([(-0.034, mz - 0.003), (0, mz), (0.034, mz - 0.003)])])
	K("mouth_frown", [lip([(-0.042, mz - 0.016), (0.0, mz + 0.006), (0.042, mz - 0.016)])])
	K("mouth_smirk", [lip([(-0.034, mz - 0.008), (0.006, mz - 0.01), (0.05, mz + 0.016)])])
	moon = lambda a: np.where(np.sin(a) > 0, 0.16 / np.maximum(np.sqrt(0.16 ** 2 * np.cos(a) ** 2 + np.sin(a) ** 2), 0.16), 1.0)
	K("mouth_grin", [("mouth", dab(flat, 0, mz + 0.006, 0.05, 0.042, 0.003, 0.001, seg=22, rings=3, shape=moon)), ("teeth", dab(flat, 0, mz + 0.0, 0.037, 0.008, 0.002, 0.0045, seg=16, rings=2))])
	K("mouth_lips", [("lips", dab(flat, 0, mz, 0.027, 0.0145, 0.007, 0.001, seg=18, rings=3, shape=lambda a: 1 - 0.2 * np.exp(-((a - math.pi / 2) / 0.35) ** 2)))])


def beards(kind):
	full = F.face_volume(kind)
	flat = F.face_volume(kind, ears=False, nose_on=False)
	mz = MZ[kind]
	x0 = hit(full, np.zeros(1), np.array([mz + 0.034]))[0][0]
	K = lambda name, f, lo, hi, tris, step=0.0095: put("beard_%s_%s_c" % (name, kind), [("hair", sculpt(f, lo, hi, step, tris))], [])
	# En brosse : un gros bourrelet droit.
	brush = mirror(lock([(x0 + 0.008, 0.0, mz + 0.03), (x0 + 0.01, 0.045, mz + 0.022), (x0 - 0.018, 0.085, mz - 0.006)], 0.036, n=8, tip=0.5, root=0.95))
	K("brush", brush, (0.1, -0.16, mz - 0.08), (0.42, 0.16, mz + 0.1), 420, 0.0085)

	def edge(p):
		ay = np.abs(p[..., 1])
		return p[..., 2] - np.where(p[..., 0] > 0.02, mz - 0.012 + np.clip(ay - 0.09, 0, 1) ** 1.2 * 1.1, 0.0)

	def jaw(drop):
		def coat(p):
			"""L'épaisseur du poil : de grosses mèches côte à côte, plus fournies vers le menton."""
			a = np.arctan2(p[..., 1], np.maximum(p[..., 0], 1e-3))
			low = np.clip((mz + 0.06 - p[..., 2]) / 0.2, 0, 1)
			thin = np.clip((p[..., 0] + 0.07) / 0.12, 0, 1)
			return flat(p) + 0.012 * (1 - thin) - (0.026 + 0.03 * low + 0.017 * np.sqrt(np.abs(np.cos(a * 4.5))) * (0.35 + 0.65 * low)) * thin
		f = both(both(coat, edge, 0.035), front(-0.06), 0.02)
		L = [lock([(x0 - 0.05 - 0.1 * abs(y0), y0, mz - 0.1), (x0 - 0.01 - 0.35 * abs(y0), y0 * 1.02, mz - 0.17 - drop * 0.4), (x0 - 0.07 - 0.3 * abs(y0), y0 * 0.72, mz - 0.225 + abs(y0) * 0.35 - drop * (1 - abs(y0) * 3))], 0.062, n=8, tip=0.3, root=0.8) for y0 in (0.0, 0.075, -0.075, 0.148, -0.148)]
		return union(union(f, *L, k=0.016), brush, k=0.01)
	K("full", jaw(0.0), (-0.1, -0.36, -0.46), (0.44, 0.36, 0.08), 1300, 0.0105)
	K("long", jaw(0.13), (-0.1, -0.37, -0.58), (0.44, 0.37, 0.08), 1350, 0.0115)
	x1 = hit(flat, np.zeros(1), np.array([mz - 0.07]))[0][0]
	goat = union(ellipsoid((x1 - 0.012, 0, mz - 0.074), (0.036, 0.05, 0.036)), lock([(x1 - 0.01, 0, mz - 0.07), (x1 + 0.012, 0, mz - 0.12), (x1 - 0.016, 0, mz - 0.165)], 0.04, n=7, tip=0.25), k=0.02)
	K("goatee", goat, (0.06, -0.1, -0.44), (0.4, 0.1, -0.1), 260, 0.009)


# ————————————————————— Coiffures —————————————————————

def back_of(azs=(132, 180, 228), end=-24, r=0.108, top=80, out=1.2):
	return [lock([sph(az, top, 1.02), sph(az, 48, out + 0.04), sph(az, 10, out), sph(az, end, 1.06)], r, n=11, tip=0.26) for az in azs]


def pulled(k_end=(180, 62), r=0.094):
	"""Cheveux tirés vers un point, sans fil : six masses."""
	L = []
	for az in (92, 128, 164, 200, 236, 270):
		L.append(lock([sph(az, 70, 1.02), sph(az, 40, 1.15), sph(az, 6, 1.12), sph(az, -28, 1.03)], r, n=10, tip=0.3))
	for az in (-42, -14, 14, 42):
		L.append(lock([sph(az, 32, 1.0), sph(az, 52, 1.16), sph(az * 1.4, 76, 1.16), sph(*k_end, 1.06)], 0.07, n=10, tip=0.6))
	return L


def curtain(end, wave=0.0, r=0.1, back=0.0):
	"""Longs cheveux en rideau, raie de côté : cinq pans de chaque côté."""
	L = []
	for s in (1, -1):
		for i, az in enumerate((74, 102, 132, 164)):
			x0, y0, _ = sph(s * az, 0, 1.14)
			w = wave * (1 if i % 2 else -1)
			zb = end + (0.06 if i == 0 else 0.0) - back * max(0, i - 1)
			L.append(lock([sph(20, 80, 1.05), sph(s * az * 0.92, 54, 1.24), (x0 * 1.02, y0 * 1.04, 0.0), (x0 * 1.0 + w, y0 * 1.02 + w * 0.7, zb * 0.5), (x0 * 0.94 - w * 1.4, y0 * 0.92 - w, zb * 0.8), (x0 * 0.8 + w, y0 * 0.78, zb)], r, n=14, tip=0.36, peak=0.5))
	L.append(lock([sph(26, 72, 1.03), sph(4, 60, 1.24), sph(-24, 42, 1.22), sph(-56, 14, 1.16)], 0.094, n=11, tip=0.2))
	L.append(lock([sph(26, 70, 1.03), sph(42, 52, 1.2), sph(56, 28, 1.18), sph(68, 2, 1.13)], 0.08, n=10, tip=0.2))
	return L


def beads(s, n=4):
	"""Une natte : de grosses perles, un élastique, une pointe. Rend (perles, élastique)."""
	x, y, z = sph(s * 100, -26, 1.14)
	c = [V(x + 0.02 + 0.035 * i, y * (1.02 + 0.015 * i) + 0.012 * (1 if i % 2 else -1), z - 0.02 - 0.078 * i) for i in range(n)]
	L = [ellipsoid(q, (0.066 - 0.006 * i, 0.062 - 0.006 * i, 0.054)) for i, q in enumerate(c)]
	e = c[-1] + V(0.026, 0, -0.07)
	L.append(lock([tuple(e), tuple(e + V(0.012, 0, -0.05)), tuple(e + V(0.0, 0, -0.09))], 0.042, n=6, tip=0.2))
	return L, e


def hair(name):
	cap_ = lambda t=0.026, **kw: scalp(t, **kw)
	H = lambda L, tris, k=0.026, t=0.026, extra=(), **kw: style(name, [("hair", mass(union(cap_(t, **kw), *L, k=k), tris))] + list(extra))
	if name == "crop":
		L = [lock([sph(az * 0.7, 74, 1.02), sph(az, 57, 1.22), sph(az + 5, 38, 1.23), sph(az + 8, 20, 1.12)], 0.086, n=10, tip=0.16) for az in (-45, -15, 15, 45)]
		L += [lock([sph(s * az, 72, 1.02), sph(s * az, 42, 1.15), sph(s * az, 10, 1.09), sph(s * az, -10, 1.03)], 0.082, n=9, tip=0.26) for s in (1, -1) for az in (82, 110)]
		H(L + back_of(end=-26, r=0.1, out=1.13), 1700, front_z=0.165)
	elif name == "tousled":
		L = [lock([sph(az, 62, 1.02), sph(az, 58, 1.28), sph(az + 16, 44, 1.5)], 0.088, n=9, tip=0.08) for az in (20, 78, 136, 196, 254, 312)]
		L += [lock([sph(10, 74, 1.02), sph(4, 86, 1.36), sph(40, 74, 1.6)], 0.074, n=9, tip=0.08)]
		L += [lock([sph(az + 30, 62, 1.02), sph(az + 12, 46, 1.24), sph(az - 14, 22, 1.18)], 0.08, n=9, tip=0.1) for az in (-34, -4, 28)]
		L += [lock([sph(az, 22, 1.02), sph(az, -2, 1.18), sph(az + 14, -22, 1.32)], 0.082, n=9, tip=0.1) for az in (96, 140, 184, 228, 268)]
		H(L, 2000)
	elif name == "side":
		L = [lock([sph(52, 60, 1.02), sph(22, 68, 1.28), sph(-22, 52, 1.3), sph(-64, 18, 1.15)], 0.1, n=12, tip=0.16),
			lock([sph(52, 54, 1.02), sph(36, 46, 1.22), sph(8, 35, 1.24), sph(-22, 19, 1.14)], 0.08, n=11, tip=0.14),
			lock([sph(58, 58, 1.02), sph(74, 42, 1.15), sph(82, 14, 1.11), sph(84, -8, 1.04)], 0.078, n=10, tip=0.2),
			lock([sph(-60, 74, 1.02), sph(-84, 50, 1.2), sph(-94, 16, 1.12), sph(-90, -10, 1.04)], 0.086, n=10, tip=0.2)]
		H(L + back_of(end=-28, r=0.102, out=1.15), 1800, front_z=0.165)
	elif name == "quiff":
		L = [lock([sph(az, 34, 1.0), sph(az * 0.9, 42, 1.42), sph(az * 0.8, 66, 1.62), sph(180 - az, 80, 1.3), sph(180 - az, 48, 1.08)], 0.1, n=14, tip=0.3) for az in (-34, 0, 34)]
		L += [lock([sph(s * az, 60, 1.02), sph(s * az, 34, 1.1), sph(s * (az + 6), 0, 1.06), sph(s * (az + 10), -24, 1.02)], 0.075, n=9, tip=0.3) for s in (1, -1) for az in (92, 126)]
		H(L + back_of((180,), -28, 0.1, out=1.1), 1800, t=0.018, front_z=0.17)
	elif name == "buzz":
		style(name, [("hair", mass(both(grow(CRANIUM, 0.017), hairline(0.16, 0.0, -0.15), 0.014), 620))])
	elif name == "slick":
		L = [lock([sph(az, 38 - abs(az) * 0.1, 1.0), sph(az, 56, 1.26), sph(az * 1.3, 84, 1.24), sph(180 - az * 0.9, 48, 1.2), sph(180 - az * 0.9, 0, 1.14), sph(180 - az * 0.9, -40, 1.22)], 0.09, n=16, tip=0.2) for az in (-46, -16, 16, 46)]
		H(L, 1800, 0.018, t=0.018, front_z=0.185)
	elif name == "afro":
		c, q = V(-0.045, 0, 0.12), V(0.33, 0.345, 0.31)
		ball = both(ellipsoid(c, q), hairline(0.17, 0.0, -0.17), 0.05)
		L = []
		for i in range(44):
			z = 1 - 2 * (i + 0.5) / 44
			a = i * 2.399963
			p = c + q * V(math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)
			az = abs(math.degrees(math.atan2(p[1], p[0] + 0.012)))
			if p[2] > np.interp(az, [0, 35, 64, 78, 96, 112, 180], [0.24, 0.23, 0.15, 0.06, 0.04, -0.1, -0.1]):
				L.append(sphere(p, 0.078))
		H([ball] + L, 2100, 0.03)
	elif name == "mohawk":
		buzz = both(grow(CRANIUM, 0.014), hairline(0.155, 0.0, -0.15), 0.012)
		L = [lock([sph(0, el, 0.98), sph(0, el, 1.24), sph(0, el + 7, 1.44 + 0.3 * math.sin(math.pi * (i + 1.0) / 8))], 0.092, n=9, tip=0.12, root=0.95) for i, el in enumerate((48, 68, 88, 109, 131, 153))]
		style(name, [("hair", mass(union(buzz, *L, k=0.02), 1700))])
	elif name == "locks":
		L = []
		for el, n, end in ((60, 7, -0.22), (22, 11, -0.34)):
			for i in range(n):
				az = -180 + 360 * (i + 0.5 * (el < 40)) / n
				if abs(az) < 56 and el < 40:
					continue
				a2 = az if abs(az) >= 58 else math.copysign(76, az if az else 1)
				x0, y0, _ = sph(a2, 0, 1.17 + (0.05 if el > 40 else 0))
				zb = end + (0.06 if abs(a2) < 90 else 0) + 0.02 * math.sin(i * 2.4)
				L.append(lock([sph(az, el, 1.02), sph((az + a2) / 2, el * 0.7 + 8, 1.27), (x0, y0, 0.0), (x0 * 1.0, y0 * 1.0, zb * 0.55), (x0 * 0.94, y0 * 0.96, zb)], 0.052, n=12, tip=0.62, root=0.9, peak=0.5))
		H(L, 2200, 0.008)
	elif name == "bob":
		L = []
		for az in (72, 104, 140, 180, 220, 256, 288):
			x0, y0, _ = sph(az, 0, 1.2)
			L.append(lock([sph(az, 84, 1.04), sph(az, 50, 1.26), (x0 * 1.09, y0 * 1.09, -0.03), (x0 * 0.99, y0 * 0.99, -0.22)], 0.112, n=10, tip=0.6, peak=0.6))
		L += [lock([sph(az * 0.6, 80, 1.04), sph(az, 56, 1.25), sph(az, 36, 1.2), sph(az, 21, 1.1)], 0.08, n=9, tip=0.55, peak=0.6) for az in (-48, -16, 16, 48)]
		H(L, 1900, 0.03)
	elif name == "long":
		H(curtain(-0.36, back=0.085), 2100, 0.024)
	elif name == "wavy":
		H(curtain(-0.37, 0.085, 0.092, 0.03), 2400, 0.012)
	elif name == "ponytail":
		b = V(*sph(180, 42, 1.12))
		tail = lock([tuple(b), tuple(b + V(-0.16, 0.0, 0.08)), tuple(b + V(-0.2, 0.03, -0.14)), tuple(b + V(-0.1, 0.05, -0.38))], 0.118, n=13, tip=0.12, root=0.4)
		fringe = [lock([sph(34, 66, 1.02), sph(12, 54, 1.22), sph(-18, 36, 1.22), sph(-50, 12, 1.12)], 0.084, n=11, tip=0.14), lock([sph(34, 64, 1.02), sph(46, 48, 1.19), sph(60, 22, 1.15)], 0.066, n=9, tip=0.14)]
		c = b + V(-0.03, 0, 0.016)
		H(pulled((180, 44)) + [tail] + fringe, 2000, 0.022, extra=[("band", sculpt(torus(c, 0.05, 0.026, (-0.9, 0, 0.42)), c - 0.12, c + 0.12, 0.01, 200))])
	elif name == "braids":
		L, ties = [], []
		for s in (1, -1):
			for az in (24, 62, 104, 150):
				L.append(lock([sph(s * 4, 80 if az < 120 else 62, 1.04), sph(s * az, 48, 1.21), sph(s * (az * 0.5 + 48), 8, 1.15), sph(s * 98, -24, 1.1)], 0.084, n=10, tip=0.4))
			b, e = beads(s)
			L += b
			ties.append(("band", sculpt(torus(tuple(e), 0.03, 0.02), e - 0.08, e + 0.08, 0.009, 140)))
		H(L, 2300, 0.014, extra=ties)


HAIRS = ["crop", "tousled", "side", "quiff", "buzz", "slick", "afro", "mohawk", "locks", "bob", "long", "wavy", "ponytail", "braids"]


# ————————————————————— Chapeaux et coiffes de rôle —————————————————————

def slab_of(side, thick, r_):
	"""Plaque à bords ronds : side(p) dans le plan, thick(p) en épaisseur (distances), r_ : arrondi."""
	def f(p):
		a, b = side(p) + r_, thick(p) + r_
		return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r_
	return f


def hats():
	S = lambda f, tris, step=0.0112, lo=(-0.56, -0.56, -0.4), hi=(0.6, 0.56, 0.86): sculpt(f, lo, hi, step, tris)
	tilt = lambda f, deg, z=0.12: (lambda p: f((p - V(0, 0, z)) @ rot("y", -deg).T + V(0, 0, z)))
	loose = {"": mass(R.under(False), 800), "_long": mass(R.under(True), 900)}

	def hat(name, pieces, hairs=None):
		for suffix, h in (hairs or loose).items():
			style(name + suffix, [("hair", Mesh(h.v, h.f, h.n))] + [(m, Mesh(x.v, x.f, x.n, x.mask)) for m, x in pieces])
	band_of = lambda z0, z1, t=0.01, rx=0.29, ry=0.297: both(shell(ellipsoid((-0.012, 0, 0.1), (rx, ry, 0.56)), -0.02, t), both(above(z0), below(z1), 0.014), 0.01)

	# Casquette : une calotte lisse, une visière épaisse un peu relevée (elle ne cache pas les yeux, vus d'en haut).
	crown = both(ellipsoid((-0.02, 0, 0.1), (0.312, 0.318, 0.262)), above(0.1), 0.03)

	def visor(p, x0=0.2, rx=0.2, ry=0.225, up=0.12):
		q = p - V(x0, 0, 0.125)
		side = lambda _: (np.sqrt((q[..., 0] / rx) ** 2 + (q[..., 1] / ry) ** 2 + 1e-9) - 1) * 0.2 - 0.012
		return slab_of(side, lambda _: np.abs(q[..., 2] + 1.3 * q[..., 1] ** 2 - up * np.maximum(q[..., 0], 0)) - 0.02, 0.018)(p)
	button = ellipsoid((-0.02, 0, 0.366), (0.03, 0.03, 0.014))
	hat("cap", [("cloth", S(tilt(union(crown, button, k=0.006), -4), 760)), ("cloth2", S(tilt(both(visor, front(0.17), 0.012), -4), 420, 0.0095))])
	# Casque de deux-roues, ouvert sur le visage : une coque ronde, un bourrelet au bord, une bande, une visière relevée.
	open_ = lambda p: both(both(lambda q: 0.075 - q[..., 0], lambda q: q[..., 2] - 0.135 - 0.0 * q[..., 0], 0.05), lambda q: np.abs(q[..., 1]) - 0.262, 0.05)(p)
	ball = ellipsoid((-0.025, 0, 0.085), (0.345, 0.348, 0.302))
	shell_ = cut(both(ball, lambda p: -0.155 - p[..., 2], 0.03), open_, 0.025)
	rim_ = lambda p: np.hypot(np.maximum(np.abs(both(ball, lambda q: -0.155 - q[..., 2], 0.03)(p)) - 0.004, 0), open_(p)) - 0.017
	stripe = both(shell(ball, -0.012, 0.0105), both(lambda p: np.abs(np.abs(p[..., 1]) - 0.052) - 0.018, lambda p: 0.15 - p[..., 2] - 0.0 * p[..., 0], 0.004), 0.004)
	peak = both(shell(ellipsoid((-0.02, 0, 0.085), (0.375, 0.372, 0.33)), -0.012, 0.008), both(both(above(0.2), below(0.315), 0.02), front(0.12), 0.02), 0.012)
	lid = [("hat", S(shell_, 1500)), ("band", S(rim_, 420)), ("cloth2", S(stripe, 420, 0.0095)), ("shiny", S(peak, 300, 0.0095)),
		("metal", S(mirror(ellipsoid((0.02, 0.352, 0.16), (0.03, 0.012, 0.03))), 120, 0.0095))]
	hat("lid", lid)
	# Le même, vide : posé sur le porte-bagages, ou qui roule par terre.
	style("lid_bare", [(m, Mesh(x.v, x.f, x.n, x.mask)) for m, x in lid])
	# Bonnet : un gros revers, une pointe qui retombe derrière. Pas de pompon.
	dome = union(both(ellipsoid((-0.02, 0, 0.1), (0.3, 0.306, 0.28)), above(0.1), 0.02), ellipsoid((-0.12, 0, 0.28), (0.2, 0.2, 0.13)), k=0.08)
	hat("beanie", [("cloth2", S(union(dome, band_of(0.075, 0.185, 0.032), k=0.008), 1150))])
	# Chapeau de paille : large, souple, porté en arrière pour laisser voir le visage.
	def brim(p):
		a = np.arctan2(p[..., 1], p[..., 0])
		r = np.sqrt((p[..., 0] + 0.012) ** 2 + p[..., 1] ** 2)
		h = 0.17 - 0.16 * np.maximum(r - 0.28, 0) + 0.024 * np.sin(a * 2 + 0.6) * np.clip((r - 0.28) * 5, 0, 1)
		return slab_of(lambda _: (r - 0.447) * 0.9, lambda _: np.abs(p[..., 2] - h) * 0.85 - 0.02, 0.018)(p)
	straw = both(ellipsoid((-0.012, 0, 0.16), (0.278, 0.286, 0.23)), above(0.16), 0.02)
	straw = cut(straw, ellipsoid((0.02, 0, 0.44), (0.17, 0.075, 0.07)), 0.05)
	hat("sunhat", [("hat", S(tilt(union(straw, brim, k=0.02), -9), 1250)), ("band", S(tilt(band_of(0.172, 0.24, 0.006, 0.283, 0.291), -9), 340))])
	# Casque de chantier : une coque, une arête, un rebord court.
	shell_ = both(ellipsoid((-0.012, 0, 0.14), (0.322, 0.328, 0.26)), above(0.13), 0.02)
	ridge = both(ellipsoid((-0.012, 0, 0.14), (0.34, 0.06, 0.29)), above(0.16), 0.02)

	def lip(p):
		r = np.sqrt((p[..., 0] - 0.018) ** 2 / 1.12 + p[..., 1] ** 2)
		return slab_of(lambda _: (r - 0.378) * 0.9, lambda _: np.abs(p[..., 2] - 0.142 - 0.02 * p[..., 0]) - 0.024, 0.022)(p)
	hat("helmet", [("hat", S(tilt(union(union(shell_, ridge, k=0.02), lip, k=0.02), -5), 1500, 0.0095)), ("band", S(tilt(band_of(0.075, 0.125, 0.012), -5), 260))])
	# Calot de glacier : un bateau blanc pincé en haut, un large revers à la couleur de la boutique.
	pinch = lambda p: (np.abs(p[..., 1]) * 0.9 + (p[..., 2] - 0.2) * 0.62) - 0.148
	boat = both(both(ellipsoid((-0.01, 0, 0.2), (0.285, 0.24, 0.215)), pinch, 0.02), above(0.17), 0.01)
	fold = both(both(grow(boat, 0.02), above(0.165), 0.01), lambda p: p[..., 2] - 0.265 - 0.75 * (p[..., 0] + 0.01) ** 2, 0.012)
	fringe = [lock([sph(34, 62, 1.02), sph(14, 50, 1.2), sph(-16, 34, 1.2), sph(-48, 10, 1.12)], 0.08, n=10, tip=0.14), lock([sph(34, 62, 1.02), sph(48, 44, 1.17), sph(60, 18, 1.12)], 0.064, n=9, tip=0.14)]
	tied = union(scalp(0.026), *pulled((180, 30)), *fringe, k=0.022)
	tails = union(tied, *[lock([sph(s * 118, -8, 1.04), sph(s * 112, 0, 1.42), (-0.12, s * 0.42, -0.16), (-0.1, s * 0.33, -0.34)], 0.092, n=11, tip=0.14, root=0.45) for s in (1, -1)], k=0.016)
	hat("calot", [("white", S(boat, 420, 0.0095)), ("cloth", S(fold, 520, 0.0095))], {"": mass(tied, 1500), "_long": mass(tails, 1900)})
	# Foulard noué sur les cheveux.
	sc = union(both(grow(CRANIUM, 0.034), hairline(0.135, -0.12, -0.2, 70), 0.03), sphere((-0.285, 0, -0.1), 0.055),
		lock([(-0.26, 0.0, -0.1), (-0.36, 0.04, -0.16), (-0.34, 0.08, -0.31)], 0.062, n=8, tip=0.5), lock([(-0.26, 0, -0.1), (-0.35, -0.04, -0.17), (-0.32, -0.09, -0.27)], 0.056, n=8, tip=0.5), k=0.02)
	bangs = union(*[lock([sph(az + 14, 46, 1.03), sph(az, 33, 1.18), sph(az - 14, 18, 1.12)], 0.058, n=8, tip=0.16) for az in (-26, 6, 36)], k=0.016)
	style("scarf", [("cloth2", mass(sc, 1250)), ("hair", mass(bangs, 420))])
	# Béret de vigile : porté bas, tiré sur la droite, un insigne argenté devant l'œil gauche.
	drop = union(ellipsoid((-0.03, 0.02, 0.2), (0.3, 0.3, 0.165)), ellipsoid((-0.04, -0.2, 0.165), (0.26, 0.21, 0.115)), ellipsoid((-0.05, -0.3, 0.1), (0.18, 0.1, 0.1)), k=0.07)
	drop = cut(drop, ellipsoid((0.0, 0.0, -0.07), (0.31, 0.312, 0.19)), 0.02)
	badge = sculpt(ellipsoid((0.268, 0.12, 0.2), (0.026, 0.034, 0.042)), (0.18, 0.04, 0.12), (0.34, 0.2, 0.28), 0.0095, 110)
	hat("commando", [("cloth2", S(drop, 900)), ("rib", S(band_of(0.085, 0.19, 0.014), 320)), ("steel", badge)])
	# Casquette plate du douanier : un disque net, un bandeau rouge, une visière courte.
	top = both(ellipsoid((0.0, 0, 0.275), (0.338, 0.338, 0.3)), lambda p: np.abs(p[..., 2] - 0.275) - 0.038, 0.03)
	wall = both(ellipsoid((-0.012, 0, 0.1), (0.3, 0.306, 0.6)), both(above(0.16), below(0.265), 0.012), 0.012)
	peak = both(lambda p: visor(p, 0.19, 0.2, 0.23, -0.12), front(0.17), 0.012)
	hat("customs", [("cloth", S(tilt(union(top, wall, k=0.02), 3), 760)), ("band", S(tilt(band_of(0.1, 0.168, 0.018), 3), 320)), ("shiny", S(tilt(peak, -4), 420, 0.0095)),
		("metal", sculpt(ellipsoid((0.31, 0, 0.2), (0.02, 0.034, 0.034)), (0.25, -0.07, 0.13), (0.37, 0.07, 0.27), 0.0095, 110))])
	bunny()


def bunny():
	"""Capuche du Lapin : profonde, une oreille droite, l'autre cassée et recousue."""
	S = lambda f, tris, lo=(-0.46, -0.5, -0.42), hi=(0.42, 0.46, 0.9), step=0.0118: sculpt(f, lo, hi, step, tris)
	face = ellipsoid((0.27, 0, -0.03), (0.24, 0.212, 0.222))
	out = grow(union(CRANIUM, ellipsoid((-0.03, 0, -0.12), (0.24, 0.255, 0.19)), k=0.12), 0.056)
	hood = cut(cut(out, face, 0.035), grow(CRANIUM, 0.004), 0.004)
	rim = both(lambda p: np.sqrt(face(p) ** 2 + grow(CRANIUM, 0.046)(p) ** 2) - 0.03, above(-0.2), 0.02)
	# Oreilles couchées en arrière : elles se lisent d'en haut, sans faire peluche.
	e1 = lock([(-0.08, 0.12, 0.24), (-0.13, 0.17, 0.44), (-0.2, 0.2, 0.6), (-0.29, 0.2, 0.74)], 0.092, n=11, tip=0.3, peak=0.5)
	e2 = lock([(-0.08, -0.12, 0.24), (-0.12, -0.18, 0.5), (-0.1, -0.28, 0.6), (0.0, -0.37, 0.36)], 0.09, n=13, tip=0.32, peak=0.5)
	i1 = lock([(-0.03, 0.135, 0.33), (-0.075, 0.175, 0.47), (-0.13, 0.205, 0.59), (-0.2, 0.205, 0.67)], 0.056, n=9, tip=0.3, peak=0.5)
	i2 = lock([(-0.03, -0.135, 0.33), (-0.06, -0.195, 0.52), (-0.03, -0.29, 0.56), (0.05, -0.365, 0.4)], 0.054, n=10, tip=0.3, peak=0.5)
	ears = union(e1, e2)
	# La couture de l'oreille cassée : trois gros points sombres.
	pts = bezier([(-0.08, -0.12, 0.24), (-0.12, -0.18, 0.5), (-0.1, -0.28, 0.6), (0.0, -0.37, 0.36)], 21)
	seams = []
	for i in (8, 12):
		d = pts[i + 1] - pts[i - 1]
		d /= np.linalg.norm(d)
		seams.append(both(shell(e2, -0.012, 0.011), lambda p, c=pts[i], n=d: np.abs((p - c) @ n) - 0.013, 0.006))
	style("bunny", [("cloth2", S(union(union(hood, rim, k=0.024), ears, k=0.03), 2100)), ("inner", S(union(i1, i2), 420, (-0.32, -0.46, 0.2), (0.16, 0.32, 0.8))),
		("line2", S(union(*seams), 420, (-0.26, -0.46, 0.3), (0.12, -0.05, 0.75), 0.0085))])


# ————————————————————— Tenues —————————————————————

def torsos(bk):
	t = tailor(bk)
	body, chest, S, wear, ring, P, done, at, collar = t.body, t.chest, t.S, t.wear, t.ring, t.P, t.done, t.at, t.collar
	squircle = lambda a: (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** -0.25
	rim = lambda R=0.094, r=0.021, z=0.858: ("rib", S(torus((-0.004, 0, z), R, r, (0.24, 0, 1), 0.94, 1.06), 240))
	armhole = mirror(ellipsoid((0, 0.262, 0.74), (0.12, 0.09, 0.12)))

	# T-shirt : une coque un peu ample, un col rond épais.
	tee = wear(0.024, 0.365, 0.024)
	done("tee", [("cloth", S(tee, 900)), rim(), t.neck(), P()])
	# Débardeur : la peau dessous, de larges bretelles.
	def holes(p):
		ay, z = np.abs(p[..., 1]), p[..., 2]
		deep = np.where(p[..., 0] > -0.01, 0.13, 0.08)
		scoop = (np.hypot(ay / 0.084, (z - 0.885) / deep) - 1) * 0.08
		arm_ = (np.hypot((ay - 0.25) / 0.1, (z - 0.8) / 0.14) - 1) * 0.09
		return np.minimum(np.minimum(scoop, arm_), np.where(z > 0.885, ay - 0.088, 1.0))
	done("tank", [("cloth", S(cut(wear(0.022, 0.37, 0.018, top=0.95), holes, 0.012), 1050)), ("skin", S(both(union(chest, cone((-0.012, 0, 0.77), (-0.02, 0, 0.93), 0.066, 0.068), k=0.03), above(0.43)), 780)), P()])
	# Chemise : col ouvert à deux pointes, trois gros boutons.
	sh = wear(0.028, 0.355, 0.026)
	vee = lambda p: np.maximum((np.abs(p[..., 1]) - 0.5 * (p[..., 2] - 0.745)) * 0.85, 0.03 - p[..., 0])
	points = [("rib", stroke(sh, [(s * 0.075, 0.852), (s * 0.085, 0.8), (s * 0.05, 0.752)], 0.03, 0.013, 0.003, 9, 5, (0.8, 0.35))) for s in (1, -1)]
	done("shirt", [("cloth", S(cut(sh, vee, 0.014), 1000)), ("rib", S(collar(0.1, 0.022, 0.852), 240))] + points + [("button", dab(sh, 0.0, z, 0.0155, 0.0155, 0.011, 0.001, seg=12, rings=2)) for z in (0.68, 0.57, 0.46)] + [t.neck(), P()])
	# Salopette : une seule masse de toile, deux bretelles, deux gros boutons, une poche.
	under = wear(0.02, 0.42, 0.01)
	bib = union(wear(0.027, 0.4, 0.004, top=0.56), both(both(wear(0.036, 0.46, 0.0, top=0.745), front(0.02), 0.012), lambda p: np.abs(p[..., 1]) - 0.105, 0.03), k=0.014)
	straps = []
	for s in (1, -1):
		q = [tuple(at(chest, s * 0.078, z) + V(0.036, 0, 0)) for z in (0.72, 0.78)] + [(-0.0, s * 0.086, 0.885 if bk != "f" else 0.868), (-0.1, s * 0.074, 0.83), (-0.16 - (0.015 if bk == "b" else 0), s * 0.05, 0.68), (-0.165 - (0.02 if bk == "b" else 0), s * 0.036, 0.55)]
		straps.append(("pants", tube(bezier(q, 13), 0.024, 8, squash=0.5)))
	pin = lambda p: chest(p) - 0.046
	done("overalls", [("cloth", S(under, 620)), rim(), t.neck(), ("pants", S(union(bib, t.pelvis, k=0.014), 1150))] + straps + [("metal", dab(pin, s * 0.078, 0.722, 0.021, 0.021, 0.011, 0.001, seg=12, rings=2)) for s in (1, -1)]
		+ [("pants", dab(bib, 0, 0.63, 0.062, 0.046, 0.014, 0.001, seg=20, rings=3, shape=squircle))])
	# Gilet matelassé : trois gros boudins, ouvert sur la chemise.
	inner = wear(0.02, 0.365, 0.01)
	gap = lambda p: np.maximum(np.abs(p[..., 1]) - np.interp(p[..., 2], [0.36, 0.6, 0.9], [0.03, 0.05, 0.1]), 0.02 - p[..., 0])
	puff = bump(wear(0.05, 0.38, 0.014), lambda p: 0.013 * np.sqrt(np.abs(np.sin((p[..., 2] - 0.38) * math.pi / 0.148))) - 0.006)
	done("vest", [("cloth2", S(cut(cut(puff, gap, 0.02), armhole, 0.03), 1350)), ("rib", S(cut(torus((-0.012, 0, 0.86), 0.118, 0.033, (0.24, 0, 1), 0.98, 1.1), lambda p: np.maximum(np.abs(p[..., 1]) - 0.06, 0.03 - p[..., 0]), 0.012), 300)),
		("cloth", S(inner, 620)), t.neck(), P()])
	# Gilet de sécurité : une coque lisse et courte, deux bandes claires, une fermeture.
	hv = cut(wear(0.044, 0.4, 0.012), armhole, 0.026)
	stripe = lambda z, h: both(both(shell(hv, -0.01, 0.0065), lambda p: np.abs(p[..., 2] - z) - h, 0.005), lambda p: -armhole(p), 0.004)
	shoulder = [("white", stroke(hv, [(s * 0.092, 0.835), (s * 0.1, 0.72), (s * 0.1, 0.585)], 0.021, 0.007, 0.001, 9, 5, (1, 1))) for s in (1, -1)]
	done("hivis", [("cloth2", S(hv, 1000)), ("white", S(stripe(0.545, 0.026), 520)), ("belt2", stroke(hv, [(0, 0.8), (0, 0.6), (0, 0.41)], 0.0095, 0.009, 0.001, 8, 4, (1, 1))),
		("cloth", S(union(wear(0.022, 0.37, 0.014), collar(0.104, 0.024), k=0.008), 700)), t.neck(), P()] + shoulder)
	# Sweat, capuche relevée (elle est sur la tête) : la poche ventrale, le bord-côte.
	hd = wear(0.042, 0.375, 0.026)
	belly = dab(hd, 0, 0.52, 0.115, 0.064, 0.022, 0.001, seg=22, rings=3, shape=lambda a: squircle(a) * np.where(np.sin(a) > 0.2, 1 - 0.28 * np.abs(np.cos(a)), 1))
	done("hoodup", [("cloth", S(hd, 900)), ("rib", S(both(grow(hd, 0.007), lambda p: np.abs(p[..., 2] - 0.4) - 0.024, 0.012), 320)), ("cloth", belly), t.neck(), P()])
	# Blouson de vigile : fermé jusqu'au col, larges épaules, une plaque argentée, une poche sur la manche.
	bo = union(wear(0.046, 0.38, 0.03), mirror(ellipsoid((0, 0.16, 0.775), (0.085, 0.08, 0.055))), k=0.04)
	hem = both(grow(bo, 0.006), lambda p: np.abs(p[..., 2] - 0.402) - 0.026, 0.012)
	high = both(torus((-0.012, 0, 0.85), 0.118, 0.036, (0.22, 0, 1), 0.98, 1.1), below(0.905), 0.012)
	done("bomber", [("cloth2", S(both(bo, below(0.862), 0.012), 1100)), ("rib", S(hem, 340)), ("rib", S(high, 320)), ("steel", stroke(bo, [(0, 0.81), (0, 0.6), (0, 0.42)], 0.0085, 0.009, 0.001, 8, 4, (1, 1))),
		("steel", dab(bo, 0.088, 0.69, 0.034, 0.024, 0.011, 0.001, seg=16, rings=2, shape=squircle)), t.neck(), P()])
	bags(bk, t)
	gear(bk, t)


def bags(bk, t):
	"""Sac à dos et bandoulière : une forme ronde, un rabat, deux sangles épaisses."""
	S = lambda f, tris, lo, hi, step=0.0105: sculpt(f, lo, hi, step, tris)
	wear = grow(t.chest, 0.048)

	def around(c, d, a, f=wear):
		v = V(math.cos(a), 0, 0) + math.sin(a) * V(*d)
		r = 0.02
		for _ in range(60):
			r += max(-0.01, min(0.02, -float(f((V(*c) + v * r)[None])[0]) * 0.9))
		return V(*c) + v * r
	back = {"b": -0.02, "f": 0.03, "m": 0.0}[bk]
	lo, hi = (-0.46, -0.24, 0.36), (-0.02, 0.24, 0.92)
	sack = union(box((-0.225, 0, 0.6), (0.088, 0.142, 0.16), 0.08), ellipsoid((-0.23, 0, 0.54), (0.11, 0.155, 0.115)), k=0.04)
	flap = both(shell(sack, -0.004, 0.02), lambda p: 0.655 + 0.25 * (p[..., 0] + 0.3) - p[..., 2], 0.014)
	pieces = [("cloth", S(union(sack, box((-0.326, 0, 0.51), (0.038, 0.1, 0.06), 0.034), k=0.01), 800, lo, hi)), ("strap", S(flap, 420, lo, hi)),
		("metal", sculpt(ellipsoid((-0.345, 0, 0.64), (0.02, 0.024, 0.02)), (-0.4, -0.05, 0.59), (-0.29, 0.05, 0.69), 0.01, 70)),
		("strap", tube(bezier([(-0.17, -0.04, 0.765), (-0.185, -0.035, 0.83), (-0.185, 0.035, 0.83), (-0.17, 0.04, 0.765)], 8), 0.014, 6))]
	pieces = [(m, x.moved(back)) for m, x in pieces]
	for s in (1, -1):
		y0 = s * (0.094 if bk == "f" else 0.108)
		over = [around((0, y0, 0.72), (0, 0, 1), a) for a in np.radians([150, 120, 90, 60, 35, 12])]
		chest_ = [hit(wear, np.array([y0 + s * k]), np.array([z]))[0] for k, z in ((0.0, 0.69), (0.006, 0.64), (0.018, 0.59))]
		low = [around((0, 0, 0.545 - 0.012 * i), (0, s, 0), a) for i, a in enumerate(np.radians([52, 80, 110, 145]))]
		path = np.array([(-0.17 + back, y0 * 0.8, 0.745)] + [tuple(q) for q in over + chest_ + low] + [(-0.18 + back, s * 0.12, 0.48)])
		pieces.append(("strap", sculpt(union(*[cone(path[i], path[i + 1], 0.024, 0.024) for i in range(len(path) - 1)], k=0.01), path.min(0) - 0.05, path.max(0) + 0.05, 0.0115, 360)))
	put("backpack_%s_c" % bk, pieces, dist=0.12)
	hip = around((0, 0, 0.42), (0, 1, 0), math.pi / 2)[1]
	yb = hip + 0.04
	b = box((0.0, yb, 0.4), (0.105, 0.046, 0.08), 0.04)
	lo, hi = (-0.16, yb - 0.1, 0.28), (0.16, yb + 0.1, 0.52)
	d = V(0, yb - 0.02, 0.45) - V(0, -0.1, 0.86)
	n_ = np.linalg.norm(d)
	c = (V(0, yb - 0.02, 0.45) + V(0, -0.1, 0.86)) / 2
	loop = np.array([around(c, d / n_, a) for a in np.linspace(0, 2 * math.pi, 22, endpoint=False)])
	put("bag_%s_c" % bk, [("cloth", S(b, 340, lo, hi)), ("strap", S(both(shell(b, -0.004, 0.014), above(0.395), 0.012), 300, lo, hi)),
		("metal", sculpt(ellipsoid((0.0, yb + 0.058, 0.4), (0.02, 0.012, 0.018)), (-0.05, yb + 0.02, 0.36), (0.05, yb + 0.1, 0.44), 0.009, 60)), ("strap", tube(loop, 0.017, 6, True))], dist=0.12)


# ————————————————————— Outils de métier —————————————————————

def gear(bk, t):
	"""Ce qui dit le métier, porté sur les épaules ou la poitrine (« gear » dans l'apparence)."""
	at, wear = t.at, t.wear
	over = wear(0.034, 0.37, 0.02)
	thick = wear(0.056, 0.37, 0.04)
	G = lambda name, pieces: put("gear_%s_%s" % (name, bk), pieces, dist=0.1, strength=0.6)
	on = lambda f, y, z, dx=0.0: tuple(at(f, y, z) + V(dx, 0, 0))
	round_neck = [(0.02, 0.118, 0.87), (-0.09, 0.09, 0.89), (-0.13, 0.0, 0.892), (-0.09, -0.09, 0.89), (0.02, -0.118, 0.87)]
	# Mètre ruban de la couturière : deux pans jaunes devant.
	left = [on(over, 0.1, 0.5, 0.012), on(over, 0.098, 0.62, 0.012), on(over, 0.09, 0.76, 0.014)]
	right = [on(over, -0.09, 0.76, 0.014), on(over, -0.1, 0.66, 0.012), on(over, -0.104, 0.57, 0.012)]
	G("tape", [("tape", ribbon3(left + round_neck + right, 0.021, 0.0075)), ("line2", union_dabs(over, [(0.1, z) for z in (0.54, 0.6, 0.66)] + [(-0.1, z) for z in (0.61, 0.67)], 0.014, 0.0045, 0.0105))])
	# Peigne et ciseaux dans la poche de poitrine.
	c = at(over, 0.082, 0.7)
	comb = box(c + V(0.014, 0.018, 0.03), (0.0095, 0.012, 0.055), 0.008)
	sc_ = union(torus(tuple(c + V(0.016, -0.016, 0.07)), 0.0165, 0.0075, (1, 0, 0)), torus(tuple(c + V(0.016, -0.05, 0.066)), 0.0165, 0.0075, (1, 0, 0)), cone(c + V(0.012, -0.022, 0.054), c + V(0.008, -0.034, -0.02), 0.009, 0.009), k=0.004)
	G("comb", [("cloth2", dab(over, 0.078, 0.665, 0.05, 0.042, 0.013, 0.001, seg=16, rings=2, shape=lambda a: (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** -0.25)), ("shiny", sculpt(comb, c - 0.1, c + 0.13, 0.0085, 160)), ("steel", sculpt(sc_, c - 0.1, c + 0.13, 0.0072, 380))])
	# Cartouchière de l'armurière, en travers.
	path = [on(thick, -0.13, 0.8, 0.004), on(thick, -0.06, 0.7, 0.006), on(thick, 0.03, 0.59, 0.006), on(thick, 0.12, 0.49, 0.002)]
	curve = bezier(path, 13)
	wrap = [tuple(q) for q in curve] + [(0.0, 0.2 + (0.04 if bk == "b" else 0), 0.45), (-0.17 - (0.03 if bk == "b" else 0), 0.1, 0.55), (-0.19 - (0.01 if bk == "b" else 0), -0.05, 0.72), (-0.05, -0.16, 0.86)]
	shells = [("gold", tube([tuple(q + V(0.018, -0.012, -0.016)), tuple(q + V(0.02, 0.012, 0.018))], 0.0125, 7)) for q in curve[2:12:2]]
	G("cartridges", [("leather", ribbon3(wrap + [wrap[0]], 0.026, 0.011))] + shells)
	# Collier de perles.
	pearls = [tuple(q) for q in bezier([on(over, 0.092, 0.83, 0.006), on(over, 0.075, 0.75, 0.01), on(over, 0.0, 0.7, 0.012), on(over, -0.075, 0.75, 0.01), on(over, -0.092, 0.83, 0.006)], 9)]
	G("pearls", [("pearl", sculpt(union(*[sphere(q, 0.019) for q in pearls]), np.min(pearls, 0) - 0.04, np.max(pearls, 0) + 0.04, 0.0092, 620))])
	# Chaîne de montre, du bouton à la poche.
	ch = bezier([on(thick, 0.0, 0.52, 0.006), on(thick, 0.045, 0.45, 0.012), on(thick, 0.105, 0.5, 0.006)], 8)
	G("chain", [("gold", tube([tuple(q) for q in ch], 0.0095, 6)), ("gold", dab(thick, 0.108, 0.505, 0.022, 0.022, 0.012, 0.001, seg=12, rings=2))])
	# Cuillère à glace dans la poche du tablier.
	a = at(thick, 0.066, 0.52)
	G("scoop", [("steel", sculpt(union(sphere(a + V(0.018, 0, 0.075), 0.032), cone(a + V(0.012, 0, 0.05), a + V(0.008, 0, 0.0), 0.0115, 0.0115), k=0.01), a - 0.07, a + V(0.08, 0.06, 0.14), 0.0088, 260)), ("band", sculpt(cone(a + V(0.008, 0, 0.0), a + V(0.006, 0, -0.045), 0.0165, 0.0165), a - 0.09, a + 0.05, 0.0088, 110))])
	# Clé plate dans la poche de la salopette.
	a = at(thick, 0.02, 0.66)
	w = union(cone(a + V(0.006, 0, -0.03), a + V(0.01, 0.012, 0.07), 0.0125, 0.0125), cut(ellipsoid(a + V(0.011, 0.015, 0.092), (0.012, 0.034, 0.03)), box(a + V(0.011, 0.02, 0.118), (0.04, 0.0115, 0.024), 0.003, rot("x", -8)), 0.004), k=0.008)
	G("wrench", [("steel", sculpt(w, a - 0.08, a + V(0.06, 0.08, 0.16), 0.0072, 380))])
	# Lavallière.
	k = at(over, 0, 0.8)
	bow = union(ellipsoid(k + V(0.02, 0, 0), (0.022, 0.022, 0.024)), mirror(lock([tuple(k + V(0.016, 0.01, 0)), tuple(k + V(0.03, 0.06, 0.03)), tuple(k + V(0.004, 0.1, -0.004))], 0.036, n=7, tip=0.7, root=0.45)),
		mirror(lock([tuple(k + V(0.016, 0.008, -0.01)), tuple(k + V(0.028, 0.03, -0.06)), tuple(at(over, 0.045, 0.68) + V(0.008, 0, 0))], 0.026, n=7, tip=0.6, root=0.5)), k=0.01)
	G("bow", [("tie", sculpt(bow, k - V(0.1, 0.16, 0.18), k + V(0.09, 0.16, 0.09), 0.009, 520))])
	# Sifflet au bout de son cordon.
	cord = [on(thick, 0.088, 0.82, 0.002), on(thick, 0.06, 0.7, 0.008), on(thick, 0.0, 0.625, 0.012), on(thick, -0.06, 0.7, 0.008), on(thick, -0.088, 0.82, 0.002)]
	e = at(thick, 0, 0.61)
	G("whistle", [("line2", tube([tuple(q) for q in bezier(cord, 12)], 0.0085, 5)), ("steel", sculpt(union(ellipsoid(e + V(0.02, -0.01, -0.012), (0.018, 0.026, 0.022)), box(e + V(0.02, 0.026, -0.004), (0.011, 0.026, 0.011), 0.005), k=0.006), e - 0.07, e + 0.08, 0.008, 200))])
	# Foulard de travailleur, noué court devant (docker, cueilleur).
	kn = at(over, 0, 0.8)
	neckerchief = union(torus((-0.002, 0, 0.848), 0.118, 0.03, (0.3, 0, 1), 1.0, 1.08), ellipsoid(kn + V(0.02, 0, 0.004), (0.024, 0.03, 0.024)),
		mirror(lock([tuple(kn + V(0.018, 0.008, 0)), tuple(kn + V(0.034, 0.03, -0.03)), tuple(at(over, 0.05, 0.715) + V(0.012, 0, 0))], 0.03, n=6, tip=0.55, root=0.5)), k=0.012)
	G("kerchief", [("band", sculpt(neckerchief, (-0.2, -0.2, 0.62), (0.26, 0.2, 0.95), 0.0105, 620))])


def ribbon3(pts, w, th, seg=8):
	"""Bande plate qui suit des points 3D, à plat contre le corps (axe z au milieu)."""
	c = np.array([V(*p) for p in pts])
	# Points réguliers le long de la courbe.
	s = np.concatenate([[0], np.cumsum(length(np.diff(c, axis=0)))])
	n = max(10, int(s[-1] / 0.045))
	u = np.linspace(0, s[-1], n)
	c = np.stack([np.interp(u, s, c[:, i]) for i in range(3)], -1)
	c[1:-1] = (c[:-2] + 2 * c[1:-1] + c[2:]) / 4
	d = np.gradient(c, axis=0)
	d /= np.maximum(length(d), 1e-9)[:, None]
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	mid = c.copy()
	mid[:, 0] *= 0.0
	mid[:, 1] *= 0.0
	rows = []
	for i in range(n):
		out = c[i] - mid[i]
		out -= d[i] * (out @ d[i])
		out /= max(np.linalg.norm(out), 1e-9)
		side = np.cross(d[i], out)
		rows.append(c[i] + side * (np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.5 * w)[:, None] + out * (np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.8 * th)[:, None])
	rows = [np.repeat(rows[0].mean(0)[None], seg, 0)] + rows + [np.repeat(rows[-1].mean(0)[None], seg, 0)]
	m = grid_mesh(np.array(rows), True)
	core = m.v - np.repeat(np.array([r_.mean(0) for r_ in rows]), seg, 0)
	if (m.n * core).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return m


def union_dabs(f, at_, ry, rz, lift):
	"""Petites marques posées sur un vêtement, en un seul morceau."""
	ms = [dab(f, y, z, ry, rz, 0.004, lift, seg=8, rings=1) for y, z in at_]
	v, faces, n, k = [], [], [], 0
	for m in ms:
		v.append(m.v)
		n.append(m.n)
		faces.append(m.f + k)
		k += len(m.v)
	return Mesh(np.concatenate(v), np.concatenate(faces), np.concatenate(n))


def headgear():
	"""Outils portés sur la tête (« gear » aussi) : le crâne est le même pour tous."""
	S = lambda f, tris, lo=(-0.42, -0.42, -0.2), hi=(0.48, 0.42, 0.5), step=0.0098: sculpt(f, lo, hi, step, tris)
	G = lambda name, pieces: put("headgear_" + name, pieces, dist=0.1, strength=0.6)
	# Crayon sur l'oreille gauche.
	a, b = V(-0.12, 0.318, 0.05), V(0.17, 0.268, 0.006)
	d = (b - a) / np.linalg.norm(b - a)
	G("pencil", [("tape", tube([tuple(a), tuple(b)], 0.0165, 6)), ("paper", tube([tuple(b), tuple(b + d * 0.022), tuple(b + d * 0.034)], 0.0125, 6)), ("line2", tube([tuple(b + d * 0.034), tuple(b + d * 0.05)], 0.0075, 5)), ("inner", tube([tuple(a - d * 0.022), tuple(a)], 0.0165, 6))])
	# Loupe du bijoutier, relevée sur le front.
	o = V(*sph(24, 32, 1.22))
	ax = o - V(-0.012, 0, 0.03)
	ax /= np.linalg.norm(ax)
	strap = lambda f, z0, z1, tl: both(shell(ellipsoid((-0.012, 0, 0.03), (0.314, 0.32, 0.31)), -0.02, 0.014), lambda p: np.abs((p[..., 2] - z0) - tl * (p[..., 0])) - z1, 0.008)
	G("loupe", [("shiny", S(union(cone(o, o + ax * 0.055, 0.045, 0.062), cone(o + ax * 0.055, o + ax * 0.08, 0.062, 0.05)), 260)), ("lens", S(ellipsoid(o + ax * 0.122, (0.03, 0.042, 0.042)), 80)), ("leather", S(strap(None, 0.12, 0.016, 0.22), 520))])
	# Visière verte du guichetier.
	def peak(p):
		q = p - V(0.17, 0, 0.135)
		side = lambda _: (np.sqrt((q[..., 0] / 0.27) ** 2 + (q[..., 1] / 0.29) ** 2 + 1e-9) - 1) * 0.22
		return slab_of(side, lambda _: np.abs(q[..., 2] + 1.1 * q[..., 1] ** 2 - 0.1 * q[..., 0]) - 0.017, 0.016)(p)
	G("visor", [("green", S(cut(both(peak, front(0.12), 0.01), grow(CRANIUM, 0.02), 0.006), 460, (-0.42, -0.42, -0.1), (0.5, 0.42, 0.3))), ("line2", S(both(shell(ellipsoid((-0.012, 0, 0.06), (0.315, 0.323, 0.34)), -0.03, 0.013), lambda p: np.abs(p[..., 2] - 0.13) - 0.026, 0.012), 460))])
	# Lunettes de peintre, relevées sur le front.
	lens = lambda s: V(*sph(s * 22, 30, 1.3))
	rims, glass = [], []
	for s in (1, -1):
		c = lens(s)
		n = c - V(-0.012, 0, 0.03)
		n /= np.linalg.norm(n)
		rims.append(torus(tuple(c + n * 0.012), 0.06, 0.024, tuple(n)))
		glass.append(("lens", sculpt(both(ellipsoid(c + n * 0.006, (0.056, 0.056, 0.056)), lambda p, c=c, n=n: np.abs((p - c - n * 0.016) @ n) - 0.008, 0.006), c - 0.09, c + 0.09, 0.0095, 120)))
	G("goggles", [("shiny", S(union(*rims, cone(lens(1) * V(1, 0.3, 1), lens(-1) * V(1, 0.3, 1), 0.016, 0.016), k=0.012), 620)), ("band", S(both(shell(ellipsoid((-0.012, 0, 0.03), (0.338, 0.346, 0.33)), -0.02, 0.014), both(lambda p: np.abs(p[..., 2] - 0.12 - 0.2 * p[..., 0]) - 0.03, below(0.3), 0.004), 0.01), 420))] + glass)
	# Épi de blé au coin des lèvres.
	m = V(0.255, 0.03, -0.17)
	stem = bezier([tuple(m), tuple(m + V(0.07, 0.03, -0.01)), tuple(m + V(0.13, 0.08, 0.03))], 7)
	G("straw", [("tape", tube([tuple(q) for q in stem], 0.0085, 5)), ("tape", S(ellipsoid(stem[-1] + V(0.018, 0.016, 0.014), (0.026, 0.024, 0.02)), 90))])
	# Casque audio du jeune passant.
	arch = both(torus((-0.02, 0, 0.03), 0.305, 0.028, (1, 0, 0.1), 1.0, 1.0), above(-0.02), 0.01)
	cups = mirror(ellipsoid((-0.012, 0.3, -0.03), (0.08, 0.045, 0.09)))
	G("phones", [("band", S(union(arch, k=0), 420, (-0.2, -0.42, -0.2), (0.2, 0.42, 0.5))), ("shiny", S(cups, 420))])


def things():
	"""La lampe du douanier et du vigile : un manche sombre, une tête claire, tenue dans le poing, vers l'avant."""
	T = lambda f, tris: sculpt(f, (-0.16, -0.09, -0.09), (0.24, 0.09, 0.09), 0.0085, tris)
	put("torch_0", [("shiny", T(union(cone((-0.07, 0, 0), (0.09, 0, 0), 0.026, 0.026), both(cone((0.08, 0, 0), (0.17, 0, 0), 0.028, 0.055), lambda p: p[..., 0] - 0.16, 0.006), k=0.012), 280)),
		("lamp", sculpt(ellipsoid((0.16, 0, 0), (0.024, 0.045, 0.045)), (0.1, -0.07, -0.07), (0.22, 0.07, 0.07), 0.0085, 110))], ao=False)


# ————————————————————— Bras, jambes, chaussures —————————————————————

def limbs():
	A = lambda f, tris, step=0.0095: sculpt(f, (-0.13, -0.13, -0.3), (0.13, 0.13, 0.12), step, tris)
	put("upper_bare_r_c", [("skin", A(cone((0, 0.004, 0.0), (0.0, -0.018, -0.146), 0.058, 0.04), 200))], (), 0.12, 0.7)
	PARTS["upper_bare_l_c"] = [(m, x.mirrored()) for m, x in PARTS["upper_bare_r_c"]]
	Lg = lambda f, tris, step=0.0095: sculpt(f, (-0.14, -0.14, -0.26), (0.2, 0.14, 0.12), step, tris)
	calf = union(cone((0, 0, 0.0), (-0.002, 0, -0.15), 0.055, 0.042), ellipsoid((-0.01, 0, -0.06), (0.05, 0.05, 0.06)), k=0.02)
	put("thigh_shorts_c", [("pants", Lg(both(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.09, 0.098), above(-0.15), 0.016), 260)), ("skin", Lg(cone((0, 0, -0.1), (0.003, 0, -0.17), 0.06, 0.056), 160))], dist=0.1, strength=0.6)
	put("shin_wide_c", [("pants", Lg(both(cone((0, 0, 0.0), (0.004, 0, -0.17), 0.072, 0.1), above(-0.158), 0.016), 280))], dist=0.1, strength=0.6)
	put("shin_sock_c", [("skin", Lg(both(calf, above(-0.1)), 200)), ("sock", Lg(both(grow(calf, 0.012), both(below(-0.075), above(-0.16), 0.01), 0.012), 220))], dist=0.1, strength=0.6)
	# Sandale : une semelle, deux grosses lanières.
	S = lambda f, tris, step=0.0082: sculpt(f, (-0.13, -0.12, -0.2), (0.22, 0.12, 0.0), step, tris)
	foot = union(ellipsoid((0.066, 0, -0.158), (0.084, 0.054, 0.032)), cone((-0.012, 0, -0.15), (-0.004, 0, -0.1), 0.044, 0.041), k=0.03)

	def sole(p):
		x, y = p[..., 0], p[..., 1]
		u = np.clip((x + 0.02) / 0.115, 0, 1)
		return np.sqrt((x + 0.02 - u * 0.115) ** 2 + y ** 2) - (0.05 + 0.012 * u)
	sl = both(sole, lambda p: np.maximum(-0.19 - p[..., 2], p[..., 2] + 0.168), 0.008)
	bands = both(shell(foot, -0.004, 0.012), lambda p: np.minimum(np.abs(p[..., 0] - 0.082) - 0.024, np.abs(p[..., 0] - 0.0 - 0.3 * (p[..., 2] + 0.14)) - 0.017), 0.006)
	put("shoe_sandal_c", [("skin", S(foot, 380)), ("shoe", S(sl, 260)), ("shoe", S(bands, 380))], dist=0.08, strength=0.7)


# ————————————————————— Lunettes et masques —————————————————————

def glasses():
	EY, EZ = 0.1, -0.026
	faces = [F.face_volume(k, ears=False, nose_on=False) for k in "abcdehj"]

	def beside(x):
		"""Largeur du visage à cette profondeur, à hauteur des yeux."""
		y = np.linspace(0.0, 0.4, 200)
		at = np.stack([np.full(200, x), y, np.full(200, EZ)], -1)
		return min(max(y[f(at) < 0], default=0.0) for f in faces)

	def frame(ry, rz, r, power=2.0, solid=False):
		out, lens = [], []
		n = 18
		for s in (1, -1):
			a = np.linspace(0, 2 * math.pi, n, endpoint=False)
			c_, s_ = np.cos(a), np.sin(a)
			k = (np.abs(c_) ** power + np.abs(s_) ** power) ** (-1 / power)
			pts = np.stack([np.full(n, 0.312) - 2.0 * (np.abs(s * EY + c_ * k * ry) - 0.03) ** 2, s * EY + c_ * k * ry, EZ + s_ * k * rz], -1)
			out.append(("frame", tube(pts, r, 6, True)))
			if solid:
				mid = pts.mean(0)
				lens.append(("shade", F.C._face_front(grid_mesh(np.array([mid + (pts - mid) * q for q in (0.02, 0.97)]), True))))
			o = pts[0 if s > 0 else n // 2]
			out.append(("frame", tube([tuple(o)] + [(x, s * (beside(x) + 0.014), EZ + 0.01) for x in (0.19, 0.13, 0.06, -0.01)], r * 0.85, 5)))
		out.append(("frame", tube(bezier([(0.306, -0.034, EZ + 0.012), (0.33, 0, EZ + 0.03), (0.306, 0.034, EZ + 0.012)], 5), r * 0.9, 5)))
		return out + lens
	put("glasses_round_c", frame(0.063, 0.064, 0.0125), ao=False)
	put("glasses_square_c", frame(0.066, 0.052, 0.0135, 3.4), ao=False)
	put("glasses_shades_c", frame(0.07, 0.054, 0.0115, 2.6, True), ao=False)


def masks():
	EY, EZ = 0.1, -0.028
	near = union(*[F.face_volume(k, ears=False) for k in "abdj"])
	LO, HI = (-0.4, -0.42, -0.42), (0.46, 0.42, 0.42)
	slot = mirror(ellipsoid((0.3, EY, EZ), (0.14, 0.07, 0.07)))
	slit = both(ellipsoid((0.3, 0, EZ), (0.16, 0.19, 0.07)), front(0.1))
	skin = union(grow(union(near, NECK, k=0.04), 0.02), ellipsoid((-0.01, 0.0, 0.02), (0.304, 0.318, 0.29)), k=0.03)
	hollow = cut(skin, grow(near, 0.006))
	# Cagoule : une fente pour les yeux, bordée.
	bal = cut(hollow, slit, 0.014)
	rim = lambda p: np.sqrt(slit(p) ** 2 + grow(near, 0.022)(p) ** 2) - 0.014
	put("mask_balaclava_c", [("cloth", sculpt(bal, LO, HI, 0.0112, 1500)), ("trim", sculpt(both(rim, front(0.12)), (0.08, -0.28, -0.14), (0.38, 0.28, 0.1), 0.0095, 420))])


def cover(kind):
	"""Bandana et loup, taillés pour cette tête : un masque commun à toutes flottait autour des joues."""
	EY, EZ = 0.1, -0.028
	near = F.face_volume(kind, ears=False)
	flat = F.face_volume(kind, ears=False, nose_on=False)
	# Bandana : le bas du visage, une pointe, un nœud derrière.
	edge = lambda p: p[..., 2] + 0.078 + 0.12 * np.clip(-p[..., 0], 0, 1) - 0.03 * np.exp(-(p[..., 1] / 0.05) ** 2) * (p[..., 0] > 0)
	cloth = both(cut(grow(near, 0.024), grow(near, 0.002)), both(edge, above(-0.215), 0.012), 0.014)
	tri = both(cut(grow(union(near, ellipsoid((0.12, 0, -0.3), (0.12, 0.13, 0.14)), k=0.09), 0.024), grow(near, 0.002)), both(both(below(-0.15), front(0.03)), lambda p: (np.abs(p[..., 1]) * 1.25 - (p[..., 2] + 0.42)) * 0.62, 0.014), 0.014)
	knot = union(ellipsoid((-0.3, 0, -0.1), (0.04, 0.055, 0.042)), *[lock([(-0.3, s * 0.02, -0.1), (-0.37, s * 0.06, -0.15), (-0.35, s * 0.09, -0.26)], 0.04, n=7, tip=0.5) for s in (1, -1)], k=0.014)
	put("mask_bandana_%s_c" % kind, [("cloth", sculpt(union(cloth, tri, knot, k=0.014), (-0.46, -0.38, -0.5), (0.46, 0.38, 0.08), 0.0108, 1300))])

	# Loup de carnaval : un ovale par œil, le coin extérieur qui file en pointe, un liseré d'or.
	mid = lambda p: np.stack([np.zeros(p.shape[:-1]), np.abs(p[..., 1]), p[..., 2]], -1)
	oval = lambda y0, z0, ry, rz: (lambda q: (np.hypot((q[..., 1] - y0) / ry, (q[..., 2] - z0) / rz) - 1) * min(ry, rz))
	wing = cone((0, 0.15, EZ + 0.03), (0, 0.245, EZ + 0.115), 0.05, 0.016)
	line = lambda p: union(oval(0.105, EZ + 0.004, 0.112, 0.082), wing, k=0.03)(mid(p))
	holes = lambda p: oval(EY, EZ, 0.041, 0.063)(mid(p))
	coat = cut(grow(flat, 0.022), grow(flat, 0.002))
	wolf = both(cut(both(coat, line, 0.008), holes, 0.008), front(0.02))
	hem = lambda p: np.sqrt(line(p) ** 2 + grow(flat, 0.02)(p) ** 2) - 0.0105

	def side(x):
		y = np.linspace(0.0, 0.4, 200)
		return max(y[flat(np.stack([np.full(200, x), y, np.full(200, EZ + 0.05)], -1)) < 0], default=0.0) + 0.013
	half = [(0.12, side(0.12), EZ + 0.06), (0.0, side(0.0), 0.04), (-0.16, side(-0.16), 0.045), (-0.285, 0.05, 0.05)]
	ribbon = half + [(x, -y, z) for x, y, z in reversed(half)]
	put("mask_carnival_%s_c" % kind, [("cloth", sculpt(wolf, (0, -0.36, -0.16), (0.42, 0.36, 0.2), 0.0088, 900)), ("gold", sculpt(both(hem, front(0.03)), (0, -0.36, -0.16), (0.42, 0.36, 0.2), 0.0082, 620)), ("trim", tube(ribbon, 0.0115, 6))])
