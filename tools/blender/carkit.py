# Carrosserie en pâte à modeler, par script : la boîte à outils des voitures (s'appuie sur clay.py).
#
# Une voiture = une silhouette vue de côté (bas de caisse + habitacle), une largeur qui varie le long
# de la voiture et avec la hauteur, puis des découpes : vitres, portières, capot, passages de roue.
# La tôle est une vraie coque creuse : on voit l'habitacle et le conducteur à travers les vitres.
# Repère : x devant, y à gauche, z en haut, en mètres réels ; x = 0 au milieu de la longueur.
#
# Matériaux (le jeu leur donne couleur et brillance, scripts/render/car.gdshader) :
#   paint (teinte de la voiture), paint2 (toit ou bas de caisse d'une autre teinte), ribbed (tôle
#   ondulée peinte), glass, trim (plastique noir), chrome, rubber, rim, interior, seat, plate,
#   light_front, light_rear, light_turn, canvas (capote), livery_a, livery_b, checker,
#   siren_red, siren_blue, sign, wood, straw.
import math

import numpy as np
import pyfqmr
from scipy.ndimage import map_coordinates, spline_filter
from scipy.spatial import cKDTree

from clay import (V, Mesh, both, box, cone, cut, ellipsoid, gradient, grid_mesh, grow, length, mirror, normals,
	occlude, sculpt, shell, tube, union)

# Charnières et mesures de chaque voiture, écrites à côté du .glb (…_rig.gd), en repère Godot.
RIG = {}
# Pièces fabriquées : nom → [(matériau, Mesh)].
PARTS = {}


def export(name, pieces):
	PARTS[name] = pieces


def g(x, y, z):
	"""Point Blender → Godot."""
	return [round(float(x), 4), round(float(z), 4), round(float(-y), 4)]


# ————————————————————— Dessins à plat —————————————————————

def outline(pts, r=0.05, n=6):
	"""Polygone fermé aux coins arrondis : pts = [(a, b)] ou [(a, b, rayon)]."""
	P = [V(p[0], p[1]) for p in pts]
	R = [p[2] if len(p) > 2 else r for p in pts]
	out = []
	for i, p in enumerate(P):
		a, b = P[i - 1] - p, P[(i + 1) % len(P)] - p
		la, lb = np.linalg.norm(a), np.linalg.norm(b)
		q = min(R[i], la * 0.49, lb * 0.49)
		if q < 0.002:
			out.append(p)
			continue
		s, e = p + a / la * q, p + b / lb * q
		for t in np.linspace(0, 1, n):
			out.append(s * (1 - t) ** 2 + 2 * p * t * (1 - t) + e * t * t)
	return np.array(out)


def resample(poly, step):
	"""Points régulièrement espacés le long d'un contour fermé."""
	c = np.concatenate([poly, poly[:1]])
	d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
	n = max(8, int(d[-1] / step))
	t = np.linspace(0, d[-1], n, endpoint=False)
	return np.stack([np.interp(t, d, c[:, 0]), np.interp(t, d, c[:, 1])], -1)


class Flat:
	"""Distance à un contour fermé, dans un plan (axes : indices des coordonnées), calculée une fois sur une grille."""

	def __init__(self, poly, axes, pad=0.7, res=0.01):
		self.poly, self.axes, self.res = poly, axes, res
		self.lo = poly.min(0) - pad
		n = np.ceil((poly.max(0) + pad - self.lo) / res).astype(int) + 1
		A, B = np.meshgrid(*[self.lo[i] + np.arange(n[i]) * res for i in (0, 1)], indexing="ij")
		q = np.stack([A, B], -1).reshape(-1, 2).astype(np.float32)
		best = np.full(len(q), 1e9, np.float32)
		inside = np.zeros(len(q), bool)
		for i in range(len(poly)):
			a, b = poly[i], poly[(i + 1) % len(poly)]
			ab = b - a
			if ab @ ab < 1e-12:
				continue
			t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
			d = q - a - t[:, None] * ab
			best = np.minimum(best, (d * d).sum(-1))
			up = (a[1] > q[:, 1]) != (b[1] > q[:, 1])
			with np.errstate(divide="ignore", invalid="ignore"):
				inside ^= up & (q[:, 0] < (b[0] - a[0]) * (q[:, 1] - a[1]) / (b[1] - a[1]) + a[0])
		self.d = spline_filter((np.sqrt(best) * np.where(inside, -1, 1)).reshape(n), 3, output=np.float32)

	def __call__(self, p):
		u = (p[..., self.axes[0]] - self.lo[0]) / self.res
		v = (p[..., self.axes[1]] - self.lo[1]) / self.res
		return map_coordinates(self.d, [u, v], order=3, prefilter=False, mode="nearest").astype(float)


def side(pts, r=0.05):
	return Flat(outline(pts, r), (0, 2))


def front(pts, r=0.05):
	"""Contour vu de face, donné pour une moitié (y ≥ 0), du haut vers le bas."""
	full = list(pts) + [(-p[0],) + tuple(p[1:]) for p in reversed(pts)]
	return Flat(outline(full, r), (1, 2))


def top(pts, r=0.05):
	"""Contour vu de dessus, donné pour une moitié (y ≥ 0), de l'avant vers l'arrière."""
	full = list(pts) + [(p[0], -p[1]) + tuple(p[2:]) for p in reversed(pts)]
	return Flat(outline(full, r), (0, 1))


def ease(keys):
	"""Interpolation douce (monotone) entre des couples (position, valeur)."""
	from scipy.interpolate import PchipInterpolator
	k = sorted(keys)
	xs, ys = [a for a, _ in k], [b for _, b in k]
	fn = PchipInterpolator(xs, ys)
	return lambda x: fn(np.clip(x, xs[0], xs[-1]))


def slab(sil, width, plan, section, k):
	"""Volume : silhouette de côté sil, demi-largeur = width/2 × plan(x) × section(z), arêtes fondues sur k."""
	pl, se = ease(plan), ease(section)
	zz = np.linspace(section[0][0], section[-1][0], 60)
	slope = np.abs(np.gradient(se(zz), zz)).max() * width / 2
	kk = 1.0 / math.sqrt(1.0 + min(slope, 1.0) ** 2)
	def f(p):
		d = (np.abs(p[..., 1]) - width / 2 * pl(p[..., 0]) * se(p[..., 2])) * kk
		return both(lambda _: sil(p), lambda _: d, k)(p)
	return f


def march(sdf, p, d, n=70):
	"""Avance depuis p dans la direction d jusqu'à toucher la surface."""
	p = np.array(p, dtype=float)
	d = np.asarray(d, dtype=float)
	for _ in range(n):
		p = p + d * np.clip(sdf(p.reshape(-1, 3)).reshape(p.shape[:-1]) * 0.85, -0.03, 0.08)[..., None]
	return p


def lathe(profile, seg, at=(0, 0, 0), axis="x", sign=1.0):
	"""Pièce tournée : profile = [(rayon, avancée)] ; axe x (phare) ou y (roue)."""
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	rows = []
	for r, h in profile:
		c, s = np.cos(a) * r, np.sin(a) * r
		rows.append(np.stack([np.full(seg, h * sign), c, s], -1) if axis == "x" else (np.stack([c, np.full(seg, h * sign), s], -1) if axis == "y" else np.stack([c, s, np.full(seg, h * sign)], -1)))
	m = grid_mesh(np.array(rows), True)
	# Vers l'extérieur : le premier rang est au fond, le dernier devant.
	c = np.array([r.mean(0) for r in rows])
	ref = m.v - np.repeat(np.repeat(c.mean(0)[None], len(rows), 0), seg, 0)
	if (m.n * ref).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return m.moved(*at)


def turned(m, axis, deg, about=(0, 0, 0)):
	from clay import rot
	R, o = rot(axis, deg), V(*about)
	m.v = (m.v - o) @ R.T + o
	m.n = m.n @ R.T
	return m


def slim(c, h, r=0.01, tris=60, step=None, p=6.0):
	"""Petit bloc aux bords ronds (poignée, rétroviseur, tableau de bord) : très peu de triangles."""
	c, h = V(*c), V(*h)
	n = 12 if max(h) > 0.03 else 8
	a = np.linspace(0, 2 * math.pi, n, endpoint=False) + math.pi / n
	# Axe le long de la plus grande dimension.
	k = int(np.argmax(h))
	i, j = [(1, 2), (2, 0), (0, 1)][k]
	se = lambda q: (np.abs(np.cos(q)) ** p + np.abs(np.sin(q)) ** p) ** (-1.0 / p)
	rows = []
	for t, w in ((-1.0, 0.02), (-1.0, 0.72), (-0.86, 1.0), (0.86, 1.0), (1.0, 0.72), (1.0, 0.02)):
		q = np.zeros((n, 3))
		q[:, k] = t * h[k]
		q[:, i] = np.cos(a) * se(a) * h[i] * w
		q[:, j] = np.sin(a) * se(a) * h[j] * w
		rows.append(q + c)
	m = grid_mesh(np.array(rows), True)
	if (m.n * (m.v - c)).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return m


def split(m, field, sdf=None):
	"""Coupe une tôle le long de field = 0 : rend (dedans, dehors). Les points du bord tombent pile sur
	le tracé : joints nets, sans dents de scie."""
	m = Mesh(m.v.copy(), m.f, m.n)
	d = field(m.v)
	# Les points tout proches du tracé glissent dessus (pas de triangles en éclats).
	e = np.full(len(m.v), 1e9)
	for i, j in ((0, 1), (1, 2), (2, 0)):
		l = length(m.v[m.f[:, i]] - m.v[m.f[:, j]])
		np.minimum.at(e, m.f[:, i], l)
		np.minimum.at(e, m.f[:, j], l)
	close = np.abs(d) < np.minimum(0.4 * e, 0.045)
	if close.any():
		q = m.v[close]
		for _ in range(3):
			gr = gradient(field, q, 0.003)
			gr = gr - m.n[close] * (gr * m.n[close]).sum(-1)[:, None]
			gr /= np.maximum((gr * gr).sum(-1), 0.2)[:, None]
			q = q - gr * np.clip(field(q), -0.05, 0.05)[:, None]
		ok = np.abs(field(q)) < 0.002
		idx = np.nonzero(close)[0][ok]
		m.v[idx] = q[ok]
		if sdf is not None:
			m.n[idx] = gradient(sdf, m.v[idx], 0.007)
		d[idx] = 0.0
	d = np.where((np.abs(d) < 1e-5), 0.0, d)
	v, n, mid = list(m.v), list(m.n), {}
	def cross(a, b):
		key = (min(a, b), max(a, b))
		if key not in mid:
			a, b = key
			lo, hi, p, q = 0.0, 1.0, m.v[a], m.v[b]
			neg = d[a] < 0
			for _ in range(14):
				t = (lo + hi) / 2
				if (float(field((p + (q - p) * t)[None])[0]) < 0) == neg:
					lo = t
				else:
					hi = t
			w = p + (q - p) * lo
			k = m.n[a] * (1 - lo) + m.n[b] * lo
			mid[key] = len(v)
			v.append(w)
			n.append(k / max(np.linalg.norm(k), 1e-9))
		return mid[key]
	ins, outs = [], []
	for t in m.f:
		w = np.sign(d[t])
		if (w <= 0).all():
			if (w == 0).all():
				c = m.v[t].mean(0)
				(ins if field(c[None])[0] < 0 else outs).append(tuple(t))
			else:
				ins.append(tuple(t))
		elif (w >= 0).all():
			outs.append(tuple(t))
		elif (w == 0).any():
			i = int(np.argmax(w == 0))
			a, b, e_ = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
			q = cross(b, e_)
			(ins if d[b] < 0 else outs).append((a, b, q))
			(ins if d[e_] < 0 else outs).append((a, q, e_))
		else:
			neg = w < 0
			c = neg.sum()
			lone = neg if c == 1 else ~neg
			i = int(np.argmax(lone))
			a, b, e_ = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
			ab, ae = cross(a, b), cross(a, e_)
			(ins if c == 1 else outs).append((a, ab, ae))
			(outs if c == 1 else ins).extend([(ab, b, e_), (ab, e_, ae)])
	return _pack(v, n, ins), _pack(v, n, outs)


def _pack(v, n, f):
	v, n, f = np.array(v), np.array(n), np.array(f, int).reshape(-1, 3)
	ids, re = np.unique(f, return_inverse=True)
	return Mesh(v[ids], re.reshape(-1, 3), n[ids])


def join(*ms):
	vs, fs, ns, ks, o = [], [], [], [], 0
	for m in ms:
		vs.append(m.v)
		fs.append(m.f + o)
		ns.append(m.n)
		ks.append(m.mask)
		o += len(m.v)
	return Mesh(np.concatenate(vs), np.concatenate(fs), np.concatenate(ns), np.concatenate(ks))


def thin_border(m, tol=0.0022, longest=0.16):
	"""Retire les points inutiles des bords découpés (presque alignés avec leurs voisins)."""
	f = [list(t) for t in m.f]
	v = m.v
	use = {}
	for i, t in enumerate(f):
		for a in t:
			use.setdefault(int(a), set()).add(i)
	edges = {}
	for t in f:
		for k in range(3):
			key = (min(t[k], t[(k + 1) % 3]), max(t[k], t[(k + 1) % 3]))
			edges[key] = edges.get(key, 0) + 1
	nb = {}
	for (a, b), c in edges.items():
		if c == 1:
			nb.setdefault(int(a), set()).add(int(b))
			nb.setdefault(int(b), set()).add(int(a))
	dead = set()
	err = {}
	fn = lambda t: np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]])
	for _ in range(4):
		for a in list(nb):
			if len(nb.get(a, ())) != 2:
				continue
			p, q = nb[a]
			l = np.linalg.norm(v[q] - v[p])
			if p == q or l > longest or l < 1e-6 or q in nb[p]:
				continue
			off = np.linalg.norm(np.cross(v[a] - v[p], v[q] - v[p])) / l + err.get(a, 0.0)
			if off > tol:
				continue
			to = p if np.linalg.norm(v[p] - v[a]) < np.linalg.norm(v[q] - v[a]) else q
			keep = [i for i in use[a] if to not in f[i]]
			ok = True
			for i in keep:
				old = fn(f[i])
				new = fn([to if x == a else x for x in f[i]])
				if old @ new <= 0.3 * np.linalg.norm(old) * np.linalg.norm(new) or np.linalg.norm(new) < 1e-7:
					ok = False
					break
			# Le lien ne doit pas pincer la surface.
			ring = lambda x: {y for i in use[x] for y in f[i]} - {x}
			if not ok or len(ring(a) & ring(to)) > 1:
				continue
			for i in list(use[a]):
				if i in keep:
					f[i] = [to if x == a else x for x in f[i]]
					use[to].add(i)
				else:
					dead.add(i)
					for x in f[i]:
						if x != a:
							use[x].discard(i)
			del use[a]
			nb[p].discard(a)
			nb[q].discard(a)
			nb[p].add(q)
			nb[q].add(p)
			err[p] = max(err.get(p, 0), off * 0.5)
			err[q] = max(err.get(q, 0), off * 0.5)
			del nb[a]
	return _pack(v, m.n, [t for i, t in enumerate(f) if i not in dead])


def crisp(m, sdf):
	"""Normales franches de part et d'autre d'un pli : chacune est lue un peu à l'intérieur de son morceau de tôle."""
	c = m.v[m.f].mean(1)
	s, k = np.zeros_like(m.v), np.zeros(len(m.v))
	for i in range(3):
		np.add.at(s, m.f[:, i], c)
		np.add.at(k, m.f[:, i], 1)
	d = s / np.maximum(k, 1)[:, None] - m.v
	l = length(d)
	m.n = gradient(sdf, m.v + d * (np.minimum(l * 0.4, 0.016) / np.maximum(l, 1e-9))[:, None], 0.005)
	return m


def lighten(m, tris, sdf, sharp=False):
	"""Allège une tôle découpée sans toucher à ses bords."""
	m = thin_border(m)
	if len(m.f) <= tris:
		return crisp(m, sdf) if sharp else m
	s = pyfqmr.Simplify()
	s.setMesh(m.v, m.f)
	s.simplify_mesh(target_count=int(tris), aggressiveness=5, preserve_border=True, verbose=False)
	v, f, _ = s.getMesh()
	q = _pack(v, np.zeros_like(v), f)
	q.n = gradient(sdf, q.v, 0.007)
	return crisp(q, sdf) if sharp else q


def thick(m, t, lining=None, inner=220):
	"""Donne son épaisseur à une tôle : tranche le long des bords, et doublure là où lining(p) < 0."""
	e = np.concatenate([m.f[:, [0, 1]], m.f[:, [1, 2]], m.f[:, [2, 0]]])
	# Deux morceaux qui se touchent le long d'un pli ne font pas un bord.
	same = np.unique(np.round(m.v, 5), axis=0, return_inverse=True)[1].reshape(-1)
	key = np.sort(same[e], 1)
	_, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
	edge = e[cnt[inv.reshape(-1)] == 1]
	out = [m]
	if len(edge):
		a, b = m.v[edge[:, 0]], m.v[edge[:, 1]]
		na, nb = m.n[edge[:, 0]], m.n[edge[:, 1]]
		k = len(edge)
		v = np.concatenate([a, b, b - nb * t, a - na * t])
		nr = np.cross(-(na + nb), b - a)
		nr /= np.maximum(length(nr), 1e-9)[:, None]
		# Arête adoucie : la normale du bord penche vers celle de la tôle.
		soft = lambda q: (nr + q * 0.8) / np.maximum(length(nr + q * 0.8), 1e-9)[:, None]
		n = np.concatenate([soft(na), soft(nb), nr, nr])
		i = np.arange(k)
		f = np.concatenate([np.stack([i + k, i, i + 3 * k], 1), np.stack([i + k, i + 3 * k, i + 2 * k], 1)])
		out.append(Mesh(v, f, n))
	if lining is not None:
		c = m.v[m.f].mean(1)
		f = m.f[lining(c) < 0]
		if len(f):
			q = _pack(m.v - m.n * t, -m.n, f[:, ::-1])
			if len(q.f) > inner:
				# La doublure se voit peu : très allégée.
				z = pyfqmr.Simplify()
				z.setMesh(q.v, q.f)
				z.simplify_mesh(target_count=inner, aggressiveness=5, preserve_border=False, verbose=False)
				a, b, _ = z.getMesh()
				# L'allègement peut jeter un point hors de la caisse : chacun revient sur la doublure d'origine.
				a = q.v[cKDTree(q.v).query(a)[1]]
				q = _pack(a, normals(a, b), b)
			q.mask = np.ones(len(q.v))
			out.append(q)
	return join(*out)


def sweep(path, hh, d, seg=8, p=3.5):
	"""Barre posée à plat le long de path (pare-chocs) : section arrondie de demi-hauteur hh, demi-épaisseur d."""
	c = np.asarray(path, float)
	t = np.gradient(c, axis=0)
	t[:, 2] = 0
	t /= np.maximum(length(t), 1e-9)[:, None]
	side_ = np.stack([-t[:, 1], t[:, 0], np.zeros(len(c))], -1)
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False) + math.pi / seg
	k = (np.abs(np.cos(a)) ** p + np.abs(np.sin(a)) ** p) ** (-1.0 / p)
	rows = []
	for i in range(-1, len(c) + 1):
		j = min(max(i, 0), len(c) - 1)
		q = 0.02 if i in (-1, len(c)) else 1.0
		rows.append(c[j] + (np.cos(a) * k * d * q)[:, None] * side_[j] + (np.sin(a) * k * hh * q)[:, None] * V(0, 0, 1))
	m = grid_mesh(np.array(rows), True)
	mid = m.v - np.repeat(np.array([r.mean(0) for r in rows]), seg, 0)
	if (m.n * mid).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return m


# ————————————————————— Une voiture —————————————————————

class Car:
	def __init__(self, name, L, W, axles, wheel_r, track, wheel, arch=0.05, sill=0.2):
		self.name, self.L, self.W = name, L, W
		self.axles, self.r, self.track, self.wheel, self.arch, self.sill = axles, wheel_r, track, wheel, arch, sill
		self.body = None
		self.holes, self.windows, self.grooves = [], [], []
		self.lip = 0.011
		# Aile qui couvre le haut de la roue (hauteur du bas de l'aile), avant et arrière.
		self.skirts = [None, None]
		self.door_mat = "paint"
		self.main_mat = "paint"
		self.shut = True
		self.budget = 2000
		self.door = self.hood = self.boot = None
		# Battants coulissants du côté droit (bus) : contours vus de côté.
		self.leaves = []
		self.bar_x = -0.15
		self.hood_mat = "paint"
		# Autres teintes ou matières de la caisse : [(matériau, champ)] ; cabin : longueur de l'habitacle (doublée).
		self.tones = []
		# Plis de carrosserie (voitures récentes, moderns.py) : la tôle est coupée le long de chaque champ, l'arête reste nette.
		self.creases = []
		self.sharp = False
		self.door_tones = False
		self.door_budget, self.lid_budget = 260, 420
		self.cabin = (-L / 2 + 0.2, 0.8)
		self.bits = {"": [], "door_0": [], "door_1": [], "hood": [], "boot": [], "bumper_0": [], "bumper_1": [], "leaf_0": [], "leaf_1": []}
		self.rig = {"doors": [], "bumpers": [], "hood": None, "boot": None, "length": L, "width": W}
		self.tracks = track if isinstance(track, tuple) else (track, track)
		self.track = self.tracks[0]
		self.lo, self.hi = V(-L / 2 - 0.12, -W / 2 - 0.12, 0.04), V(L / 2 + 0.12, W / 2 + 0.12, 2.6)

	def add(self, mat, *meshes, part=""):
		for m in meshes:
			self.bits[part].append((mat, m))

	def pair(self, mat, m, part=""):
		"""Pièce des deux côtés (sur les portières : chacune la sienne)."""
		if part == "door":
			self.bits["door_0"].append((mat, m))
			self.bits["door_1"].append((mat, m.mirrored()))
		else:
			self.add(mat, m, m.mirrored(), part=part)

	# — Points de la carrosserie —
	def at_side(self, x, z, y0=None):
		x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
		p = march(self.body, np.stack([x, np.full_like(x, y0 or self.W / 2 + 0.15), z], -1), (0, -1, 0))
		# Rayon passé dessous (bas de caisse arrondi) : on reste au bord.
		miss = (np.abs(self.body(p.reshape(-1, 3)).reshape(x.shape)) > 0.02) | (p[..., 1] < self.W * 0.15)
		p[..., 1] = np.where(miss, self.W / 2 * 0.88, p[..., 1])
		return p

	def at_end(self, y, z, s=1):
		y, z = np.broadcast_arrays(np.asarray(y, float), np.asarray(z, float))
		return march(self.body, np.stack([np.full_like(y, s * (self.L / 2 + 0.2)), y, z], -1), (-s, 0, 0))

	def at_top(self, x, y):
		x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
		return march(self.body, np.stack([x, y, np.full_like(x, self.hi[2])], -1), (0, 0, -1), 90)

	def out(self, p, h):
		"""Décolle des points de la tôle de h."""
		return p + gradient(self.body, p.reshape(-1, 3)).reshape(p.shape) * h

	# — Vitres —
	def window(self, flat, where, trim="trim", r=0.009, door=False, part="", glass=True, open_=False, one=0):
		"""Vitre : contour à plat, dans la zone where(p) < 0. trim : joint (noir ou chromé).
		one : d'un seul côté (1 = gauche, -1 = droite)."""
		way = 0 if flat.axes == (0, 2) else (1 if where(V(5, 0, 1)[None])[0] < 0 else -1)
		self.windows.append(((flat, way, one), door, glass, part))
		self.holes.append(both(flat, where))
		if trim:
			pts = _dense(np.concatenate([flat.poly, flat.poly[:1]]), 0.13)[:-1]
			if self.sharp:
				pts = sparse(pts)
			if flat.axes == (0, 2):
				p = self.out(self.at_side(pts[:, 0], pts[:, 1]), 0.001)
				m = tube(p, r, 4, True)
				m.thin = True
				if one:
					self.add(trim, m if one > 0 else m.mirrored(), part=part)
				else:
					self.pair(trim, m, "door" if door else part)
			else:
				s = 1 if where(V(5, 0, 1)[None])[0] < 0 else -1
				p = self.out(self.at_end(pts[:, 0], pts[:, 1], s), 0.001)
				m = tube(p, r, 4, True)
				m.thin = True
				self.add(trim, m, part=part)

	def pane(self, w, door, part=""):
		"""Verre : une feuille unique, un peu en retrait de la tôle, qui déborde sous le joint."""
		flat, s, one = w
		mid = (flat.poly.min(0) + flat.poly.max(0)) / 2
		pts = resample(flat.poly, 0.11)
		q = pts - mid
		q = q * (1 + 0.012 / np.maximum(length(q), 0.05))[:, None]
		rows = []
		for t in (0.02, 0.4, 0.75, 1.0):
			u = mid + q * t
			e = self.at_side(u[:, 0], u[:, 1]) if s == 0 else self.at_end(u[:, 0], u[:, 1], s)
			rows.append(self.out(e, -0.016))
		m = grid_mesh(np.array(rows), True)
		m.n = gradient(self.body, m.v, 0.01)
		fn = np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]])
		if (fn * m.n[m.f[:, 0]]).sum() < 0:
			m.f = m.f[:, ::-1]
		if one:
			self.add("glass", m if one > 0 else m.mirrored(), part=part)
		elif s == 0:
			self.pair("glass", m, "door" if door else "")
		else:
			self.add("glass", m, part=part)

	# — Traits et bandes —
	def seam(self, pts, r=0.005, mat="line", closed=False, view="side", part="", both_sides=True):
		"""Joint de carrosserie ou baguette le long de pts, vu de côté, de face, de l'arrière ou de dessus."""
		c = np.array(pts, dtype=float)
		c = resample(c, 0.09) if closed else _dense(c, 0.12)
		p = {"side": lambda: self.at_side(c[:, 0], c[:, 1]), "front": lambda: self.at_end(c[:, 0], c[:, 1], 1),
			"rear": lambda: self.at_end(c[:, 0], c[:, 1], -1), "top": lambda: self.at_top(c[:, 0], c[:, 1])}[view]()
		m = tube(self.out(p, 0.1 * r if mat == "line" else 0.3 * r), r, 4 if mat == "line" else 5, closed)
		m.thin = True
		if view == "side" or (view != "side" and both_sides == "mirror"):
			self.pair(mat, m, part)
		else:
			self.add(mat, m, part=part)

	def band(self, mat, x0, x1, z0, z1, lift=0.007, n=None):
		"""Bande peinte ou baguette plate sur le flanc ; la partie sur la portière suit la portière."""
		cuts = [x0, x1]
		if self.door:
			a, b = self.door["x"]
			cuts = sorted([x0, x1] + [c for c in (a - 0.006, a + 0.006, b - 0.006, b + 0.006) if x0 < c < x1])
		for a, b in zip(cuts[:-1], cuts[1:]):
			if b - a < 0.02:
				continue
			on = self.door and self.door["x"][1] < (a + b) / 2 < self.door["x"][0]
			xs = np.linspace(a, b, max(2, int((b - a) / 0.14) + 1))
			za = z0(xs) if callable(z0) else np.full_like(xs, z0)
			zb = z1(xs) if callable(z1) else np.full_like(xs, z1)
			rows = [self.out(self.at_side(xs, za + (zb - za) * t), lift) for t in np.linspace(0, 1, 4)]
			m = grid_mesh(np.array(rows))
			m.n = gradient(self.body, m.v)
			fn = np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]])
			if (fn * m.n[m.f[:, 0]]).sum() < 0:
				m.f = m.f[:, ::-1]
			self.pair(mat, m, "door" if on else "")

	def patch(self, mat, y, z, ry, rz, s=1, p=2.0, lift=0.004, thick=0.012, rim=None, rim_r=0.009, tilt=0.0, seg=16, pair=True, part=""):
		"""Pastille bombée posée à l'avant (s = 1) ou à l'arrière (s = -1) : phare, feu, calandre.
		p : forme (2 = rond, 4 = rectangle aux coins ronds)."""
		a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
		k = (np.abs(np.cos(a)) ** p + np.abs(np.sin(a)) ** p) ** (-1.0 / p)
		c, sn = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
		rows = []
		for r in (0.02, 0.6, 0.94, 1.0):
			u, w = np.cos(a) * k * ry * r, np.sin(a) * k * rz * r
			q = self.at_end(y + u * c - w * sn, z + u * sn + w * c, s)
			rows.append(self.out(q, lift + thick * math.sqrt(max(0.0, 1 - r * r)) - (0.006 if r == 1.0 else 0)))
		m = grid_mesh(np.array(rows), True)
		if m.n[:, 0].sum() * s < 0:
			m.f, m.n = m.f[:, ::-1], -m.n
		put = self.pair if pair else (lambda mt, me, pt: self.add(mt, me, part=pt))
		put(mat, m, part)
		if rim:
			put(rim, tube(rows[-1] + V(s * 0.006, 0, 0), rim_r, 5, True), part)

	def lamp(self, x, y, z, r, s=1, mat="light_front", rim="chrome", depth=0.03, seg=20, tilt=0.0, rim_w=0.18):
		"""Phare rond : verre bombé dans son cercle."""
		w = r * rim_w
		ring = lathe([(r + w * 0.6, -depth), (r + w, 0.0), (r + w * 0.75, w * 0.8), (r, w * 0.9), (r - w * 0.3, w * 0.2)], seg, (0, 0, 0), "x", s)
		glass = lathe([(r, 0.0), (r * 0.86, r * 0.16), (r * 0.55, r * 0.27), (0.004, r * 0.31)], seg, (0, 0, 0), "x", s)
		for m in (ring, glass):
			turned(m, "y", -tilt * s)
			m.moved(x, y, z)
		self.pair(rim, ring)
		self.pair(mat, glass)

	def bumper(self, k, z, h=0.05, d=0.035, gap=0.03, mat="chrome", wrap=0.96, back=0.18, guards=None, guard_h=0.09, plate_z=None, plate=True, x=None):
		"""Pare-chocs qui suit le devant (k = 0) ou l'arrière (k = 1) ; h, d : demi-hauteur, demi-épaisseur."""
		s = 1 if k == 0 else -1
		part = "bumper_%d" % k
		w = self.W / 2 * wrap
		ys = np.linspace(-w, w, 15)
		zs = np.clip(z, self.sill + 0.06, None)
		p = self.at_end(ys, np.full_like(ys, zs), s)
		px = p[:, 0] * s
		ok = px > self.L / 2 - 0.5
		px = np.where(ok, px, self.L / 2 - 0.5)
		if x is not None:
			px = np.full_like(px, x) - 0.12 * (np.abs(ys) / w) ** 3
		px = np.minimum(px + gap + d, self.L / 2 + 0.02)
		px = np.convolve(np.pad(px, 2, "edge"), np.ones(5) / 5, "valid")
		path = [(s * (px[0] - back), -w - 0.012, z)] + [(s * a, b, z) for a, b in zip(px, ys)] + [(s * (px[-1] - back), w + 0.012, z)]
		path = np.array(path)
		self.add(mat, sweep(path, h, d), part=part)
		cx = s * float(px.max())
		if guards:
			for gy in guards:
				i = np.interp(gy, ys, px)
				self.pair("chrome" if mat == "chrome" else "trim", slim((s * (i + 0.018), gy, z + 0.01), (d + 0.012, 0.028, guard_h), 0.024, 90), part)
		if plate:
			pz = z if plate_z is None else plate_z
			at = cx + s * (d + 0.006) if plate_z is None else float(self.at_end(0.0, pz, s)[0]) + s * 0.012
			yy, zz = np.array([-1, 1, 1, -1]) * 0.235, np.array([-1, -1, 1, 1]) * 0.052
			m = Mesh(np.stack([np.full(4, at + s * 0.006), yy, pz + zz], -1), [(0, 1, 2), (0, 2, 3)] if s > 0 else [(0, 2, 1), (0, 3, 2)], np.tile(V(s, 0, 0), (4, 1)))
			# Le masque dit la hauteur dans la plaque (le jeu y écrit le numéro).
			m.mask = np.array([0.0, 0, 1, 1])
			self.add("trim", slim((at - s * 0.002, 0, pz), (0.007, 0.245, 0.062), 0.006, 40, 0.012), part=part if plate_z is None else "")
			self.add("plate", m, part=part if plate_z is None else "")
		self.rig["bumpers"].append({"at": g(cx, 0, z), "width": round(self.W * wrap, 3)})

	def set_door(self, pts, r=0.04):
		f = side(pts, r)
		self.door = {"f": f, "x": (float(f.poly[:, 0].max()), float(f.poly[:, 0].min())), "z": (float(f.poly[:, 1].min()), float(f.poly[:, 1].max()))}

	def set_hood(self, pts, z, r=0.06):
		f = top(pts, r)
		self.hood = {"f": f, "z": z, "x": float(f.poly[:, 0].min())}

	def set_boot(self, flat, where):
		"""Coffre ou hayon qui s'ouvre pour de bon : couvercle vu de dessus (charnière devant) ou hayon vu de l'arrière
		(charnière en haut)."""
		on_top = flat.axes == (0, 1)
		if on_top:
			x = float(flat.poly[:, 0].max())
			hinge = (x, float(self.at_top(x - 0.03, 0.0)[2]))
		else:
			z = float(flat.poly[:, 1].max())
			hinge = (float(self.at_end(0.0, z - 0.02, -1)[0]), z)
		self.boot = {"f": flat, "where": where, "hinge": hinge, "top": on_top}

	def backing(self, flat, where):
		"""Feuillure sombre derrière un joint : on ne voit jamais le jour à travers."""
		c = _dense(np.concatenate([flat.poly, flat.poly[:1]]), 0.16)[:-1]
		if flat.axes == (0, 2):
			p, pair = self.at_side(c[:, 0], np.maximum(c[:, 1], self.sill + 0.05)), True
		elif flat.axes == (0, 1):
			p, pair = self.at_top(c[:, 0], c[:, 1]), False
		else:
			s = 1 if where(V(5, 0, 1)[None])[0] < 0 else -1
			p, pair = self.at_end(c[:, 0], c[:, 1], s), False
			# Un point qui rate la caisse (coin trop haut) traverse tout : on le retire.
			p = p[(p[:, 0] * s > 0.15) & (np.abs(self.body(p)) < 0.03)]
		m = tube(self.out(p, -0.03), 0.018, 3, True)
		m.thin = True
		(self.pair if pair else self.add)("line", m)

	def groove(self, flat, where):
		"""Joint creux dessiné par un contour (coffre, portière arrière, trappe) : la tôle est coupée des deux côtés."""
		self.grooves.append((flat, where))

	def handle(self, x, z, part="", w=0.055, mat="chrome"):
		p = self.at_side(x, z)
		self.pair(mat, slim(p + V(0, 0.016, 0), (w, 0.011, 0.012), 0.01, 60), part)

	def mirror_(self, x, z, y=None, size=(0.035, 0.06, 0.045), mat="paint", part="door"):
		p = self.at_side(x, z)
		c = p + V(0, size[1] * 0.9 + 0.03, 0.03)
		self.pair(mat, slim(c, size, 0.032, 110), part)
		self.pair("trim", tube([p, (p + c) / 2 + V(0, 0, -0.01), c], 0.013, 5), part)

	def wipers(self, x, z, ys=(0.32, -0.22), l=0.4, s=1):
		for y in ys:
			pts = [self.at_end(y - l * t, z + 0.02 + 0.1 * t, s) for t in np.linspace(0, 1, 5)]
			self.add("trim", tube(self.out(np.array(pts), 0.012), 0.006, 4))

	def seats(self, front_x, z, y=0.33, rear_x=None, h=0.52, mat="seat", w=0.23, bench=False, head=True):
		"""Sièges : assise, dossier incliné, appuie-tête ; volant et planche de bord."""
		def one(x, y_, w_):
			s = union(box((x + 0.02, y_, z), (0.24, w_, 0.07), 0.06), _lean(box((x - 0.2, y_, z + h * 0.5), (0.065, w_, h * 0.5), 0.06), (x - 0.2, y_, z), 12), k=0.05)
			if head:
				s = union(s, box((x - 0.33, y_, z + h + 0.05), (0.04, w_ * 0.5, 0.06), 0.035), k=0.02)
			return s
		lo, hi = V(front_x - 0.6, -self.W / 2, z - 0.12), V(front_x + 0.4, self.W / 2, z + h + 0.2)
		f = one(front_x, 0, y + w) if bench else mirror(one(front_x, y, w))
		self.add(mat, sculpt(f, lo, hi, 0.022, 420))
		if rear_x is not None:
			self.add(mat, sculpt(one(rear_x, 0, y + w * 0.9), lo + V(rear_x - front_x, 0, 0), hi + V(rear_x - front_x, 0, 0), 0.026, 200))
		self.rig["seat"] = g(front_x, y, z + 0.06)

	def dash(self, x, z, y=0.33, w=None, d=0.13):
		w = w or self.W / 2 - 0.16
		self.add("interior", slim((x, 0, z - 0.07), (d, w, 0.09), 0.05, 120, 0.03))
		c = V(x - d - 0.16, y, z - 0.02)
		ring = np.array([c + V(math.sin(a) * 0.045, math.cos(a) * 0.17, math.sin(a) * 0.165) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)])
		self.add("trim", tube(ring, 0.014, 5, True), tube([c + V(0, -0.16, 0), c, c + V(0, 0.16, 0)], 0.012, 4), tube([c, (x - 0.02, y, z - 0.08)], 0.018, 5))

	# — Fabrication —
	def build(self, tris=1000, step=0.022, floor_z=None, lining=0.034):
		B = self.body
		T = 0.028
		self.hi[2] = self.zmax()
		skin = sculpt(B, self.lo, self.hi, step, tris, None, 0.007)
		lines = [h for h in self.holes] + [both(f, w) for f, w in self.grooves]
		if self.door:
			lines.append(both(self.door["f"], lambda p: 0.22 - np.abs(p[..., 1])))
		for f in self.leaves:
			lines.append(both(f, lambda p: 0.22 + p[..., 1]))
		if self.hood:
			lines.append(both(self.hood["f"], lambda p: self.hood["z"] - p[..., 2]))
		if self.boot:
			lines.append(both(self.boot["f"], self.boot["where"]))
		lines += self.creases
		for ax, rr in zip(self.axles, self.arch if isinstance(self.arch, (tuple, list)) else (self.arch,) * 2):
			lines.append(lambda p, ax=ax, rr=rr: both(lambda q: np.hypot(q[..., 0] - ax, np.maximum(q[..., 2] - self.r, 0)) - self.r - rr, lambda q: min(self.tracks) - 0.19 - np.abs(q[..., 1]))(p))
		near = lambda p: np.min(np.abs(np.stack([l(p) for l in lines])), 0)
		for lim, nr in ((0.34, None), (0.17, near)):
			skin = refine(skin, B, lim, nr)
			skin.v = skin.v - gradient(B, skin.v) * np.clip(B(skin.v), -0.02, 0.02)[:, None]
		skin.n = gradient(B, skin.v, 0.007)
		for f in self.creases:
			skin = join(*split(skin, f, B))
		# Doublure : l'habitacle, et le coffre quand il s'ouvre (on voit dedans).
		tail = self.boot["hinge"][0] + 0.35 if self.boot else -99.0
		cab = lambda p: np.where(((p[..., 0] > self.cabin[0]) & (p[..., 0] < self.cabin[1]) | (p[..., 0] < tail)) & (p[..., 2] > self.sill + 0.05), -1.0, 1.0)
		all_ = lambda p: np.full(p.shape[:-1], -1.0)
		wells = []
		for i, ax in enumerate(self.axles):
			ra = self.r + (self.arch[i] if isinstance(self.arch, (tuple, list)) else self.arch)
			cyl = lambda p, ax=ax, ra=ra: np.hypot(p[..., 0] - ax, np.minimum(p[..., 2] - self.r, 0.0) * 0.55 + np.maximum(p[..., 2] - self.r, 0.0)) - ra
			skirt = self.skirts[i]
			cyl_ = cyl if skirt is None else both(cyl, lambda p, z=skirt: p[..., 2] - z, 0.03)
			skin = split(skin, both(cyl_, lambda p, i=i: self.tracks[i] - 0.19 - np.abs(p[..., 1])), B)[1]
			wells.append((self.tracks[i], ra, ax))
			if self.lip and skirt is None:
				# Bord d'aile roulé.
				a = np.linspace(-0.12, math.pi + 0.12, 15)
				z = self.r + np.sin(a) * ra * np.where(np.sin(a) < 0, 1.8, 1.0)
				q = self.at_side(ax + np.cos(a) * ra, np.maximum(z, self.sill + 0.02))
				m = tube(self.out(q, -0.004), self.lip, 5)
				m.thin = True
				self.pair("paint", m)
		for f, w in self.grooves:
			self.backing(f, w)
		if self.door and self.shut:
			self.backing(self.door["f"], None)
		for h in self.holes:
			skin = split(skin, h, B)[1]
		for flat, where in self.grooves:
			a, b = split(skin, both(lambda p: flat(p) + 0.004, where), B)
			skin = join(a, split(b, both(lambda p: flat(p) - 0.004, where), B)[1])
		if self.door:
			dz = both(self.door["f"], lambda p: 0.22 - np.abs(p[..., 1]))
			a, skin2 = split(skin, grow(dz, 0.005), B)
			d = split(a, grow(dz, -0.003), B)[0]
			d = split(d, lambda p: p[..., 1])[1]
			skin = skin2
			for mat, field in self.tones if self.door_tones else []:
				q, d = split(d, field, B)
				if len(q.f):
					self.pair(mat, thick(lighten(q, 120, B, self.sharp), T, all_, 60), "door")
			self.pair(self.door_mat, thick(lighten(d, self.door_budget, B, self.sharp), T, all_), "door")
		for i, f in enumerate(self.leaves):
			dz = both(f, lambda p: 0.22 + p[..., 1])
			a, skin2 = split(skin, grow(dz, 0.005), B)
			skin = skin2
			self.add(self.door_mat, thick(lighten(split(a, grow(dz, -0.003), B)[0], 200, B), T, all_), part="leaf_%d" % i)
		if self.hood:
			hz = both(self.hood["f"], lambda p: self.hood["z"] - p[..., 2])
			a, skin2 = split(skin, grow(hz, 0.005), B)
			skin = skin2
			self.bits["hood"].insert(0, (self.hood_mat, thick(lighten(split(a, grow(hz, -0.003), B)[0], self.lid_budget, B, self.sharp), T, all_)))
			xs = self.hood["f"].poly
			# Moteur, visible capot ouvert.
			x0, x1 = xs[:, 0].min(), min(xs[:, 0].max(), self.L / 2 - 0.1)
			top_z = float(self.at_top(x1 - 0.1, 0.0)[2])
			self.add("trim", slim(((x0 + x1) / 2, 0, top_z - 0.24), ((x1 - x0) / 2 - 0.06, max(0.2, xs[:, 1].max() - 0.16), 0.08), 0.03, 80, 0.04))
			self.add("chrome", slim(((x0 + x1) / 2 - 0.05, 0, top_z - 0.15), (0.13, 0.13, 0.03), 0.025, 60))
		if self.boot:
			bz = both(self.boot["f"], self.boot["where"])
			a, skin2 = split(skin, grow(bz, 0.005), B)
			skin = skin2
			lid = split(a, grow(bz, -0.003), B)[0]
			for mat, field in self.tones:
				q, lid = split(lid, field, B)
				if len(q.f):
					self.bits["boot"].insert(0, (mat, thick(lighten(q, 260, B, self.sharp), T, all_)))
			self.bits["boot"].insert(0, (self.hood_mat, thick(lighten(lid, self.lid_budget, B, self.sharp), T, all_)))
			# Plancher du coffre, sombre.
			x0, x1 = -self.L / 2 + (0.26 if self.sharp else 0.1), max(self.boot["hinge"][0], -self.L / 2 + 0.7) + 0.05
			w, z = max(0.3, float(self.at_side(x0 + 0.25, self.sill + 0.3)[1]) - 0.07), self.sill + (0.2 if self.boot["top"] else 0.28)
			self.add("interior", slim(((x0 + x1) / 2, 0, z), ((x1 - x0) / 2, w, 0.02), 0.012, 60, 0.03))
			self.rig["boot"] = {"hinge": g(self.boot["hinge"][0], 0, self.boot["hinge"][1]), "top": self.boot["top"], "floor": round(z + 0.02, 3), "x": round((x0 + x1) / 2, 3)}
		for mat, field in self.tones:
			a, skin = split(skin, field, B)
			self.bits[""].insert(0, (mat, thick(lighten(a, max(200, self.budget * len(a.f) / max(1, len(a.f) + len(skin.f))), B, self.sharp), T, cab)))
		self.bits[""].insert(0, (self.main_mat, thick(lighten(skin, self.budget, B, self.sharp), T, cab, 500)))
		# Vitres : pellicule un peu en retrait de la tôle.
		for w, door, glass, part in self.windows:
			if glass:
				self.pane(w, door, part)
		# Plancher, bas de caisse et passages de roue sombres.
		fz = floor_z or self.sill + 0.06
		x = np.linspace(self.axles[1] - 0.36, self.axles[0] + 0.36, 20)
		y = np.maximum(self.at_side(x, np.full_like(x, fz))[:, 1] - 0.04, 0.05)
		for ax, k in zip(self.axles, (0, 1)):
			y = np.where(np.abs(x - ax) < self.r + 0.1, np.minimum(y, self.track - 0.2), y)
		m = grid_mesh(np.stack([np.stack([x, -y, np.full_like(x, fz)], -1), np.stack([x, y, np.full_like(x, fz)], -1)]))
		if m.n[:, 2].sum() < 0:
			m.f, m.n = m.f[:, ::-1], -m.n
		self.add("interior", m, Mesh(m.v - V(0, 0, 0.05), m.f[:, ::-1], -m.n))
		for tr, ra, ax in wells:
			# Passage de roue : une demi-gouttière et son fond.
			a = np.linspace(-0.25, math.pi + 0.25, 13)
			x, z = ax + np.cos(a) * ra, np.maximum(self.r + np.sin(a) * ra, self.sill + (0.14 if any(s is not None for s in self.skirts) else 0.02))
			y0, y1 = tr - 0.22, self.at_side(x, np.maximum(z, self.sill + 0.03))[:, 1] - 0.03
			m = grid_mesh(np.stack([np.stack([x, np.full(13, y0), z], -1), np.stack([x, y1, z], -1)]))
			if (m.n * (V(ax, 0, self.r) - m.v) * V(1, 0, 1)).sum() < 0:
				m.f, m.n = m.f[:, ::-1], -m.n
			self.pair("trim", m)
			back = Mesh(m.v + V(0, 0, 0.012), m.f[:, ::-1], -m.n)
			self.pair("interior", back)
			e = Mesh(np.concatenate([V(ax, y0, self.r)[None], np.stack([x, np.full(13, y0), z], -1)]), [(0, i + 1, i + 2) for i in range(12)])
			if e.n[0, 1] < 0:
				e.f, e.n = e.f[:, ::-1], -e.n
			self.pair("trim", e)
			self.pair("interior", Mesh(e.v - V(0, 0.012, 0), e.f[:, ::-1], -e.n))
		return self.finish()

	def zmax(self, xs=None):
		if xs is None:
			X = np.linspace(-self.L / 2, self.L / 2, 60)
		else:
			X = np.linspace(xs[:, 0].min(), min(xs[:, 0].max(), self.L / 2 - 0.02), 20)
		return float(self.at_top(X, np.zeros_like(X))[:, 2].max()) + 0.07

	def finish(self):
		allm = [m for l in self.bits.values() for _, m in l]
		solid = [m for l in self.bits.values() for mat, m in l if mat != "glass"]
		big = [m for m in solid if not getattr(m, "thin", False)]
		small = [m for m in solid if getattr(m, "thin", False)]
		# Le sol fait de l'ombre sous la caisse.
		e = 3.0
		ground = Mesh([(-e, -e, 0), (e, -e, 0), (e, e, 0), (-e, e, 0)], [(0, 1, 2), (0, 2, 3)], np.tile(V(0, 0, 1), (4, 1)))
		occlude(big, [ground], 0.34, 0.8)
		if small:
			occlude(small, [ground] + big, 0.2, 0.5)
		n = self.name
		if self.door:
			xa = self.door["x"][0]
			for k, s in enumerate((1, -1)):
				y0 = float(abs(self.at_side(xa, (self.door["z"][0] + self.door["z"][1]) / 2 - 0.15)[1])) * s
				for _, m in self.bits["door_%d" % k]:
					m.moved(-xa, -y0, 0)
				self.rig["doors"].append({"hinge": g(xa, y0, 0), "length": round(xa - self.door["x"][1], 3), "z0": round(self.door["z"][0], 3), "z1": round(self.door["z"][1], 3), "side": -s})
				export("%s_door_%d" % (n, k), self.bits["door_%d" % k])
		for k in range(len(self.leaves)):
			export("%s_leaf_%d" % (n, k), self.bits["leaf_%d" % k])
		if self.hood:
			hx = self.hood["x"]
			hz = float(self.at_top(hx + 0.03, 0.0)[2])
			for _, m in self.bits["hood"]:
				m.moved(-hx, 0, -hz)
			self.rig["hood"] = {"hinge": g(hx, 0, hz)}
			export(n + "_hood", self.bits["hood"])
		if self.boot:
			hx, hz = self.boot["hinge"]
			for _, m in self.bits["boot"]:
				m.moved(-hx, 0, -hz)
			export(n + "_boot", self.bits["boot"])
		for k in (0, 1):
			b = self.bits["bumper_%d" % k]
			if b:
				at = self.rig["bumpers"][k]["at"]
				for _, m in b:
					m.moved(-at[0], 0, -at[1])
				export("%s_bumper_%d" % (n, k), b)
		export(n, self.bits[""])
		self.rig["wheels"] = [self.axles[0], self.axles[1], round(self.track, 3), self.r, round(self.tracks[1], 3)]
		self.rig["wheel"] = self.wheel
		self.rig["roof"] = round(self.zmax() - 0.07, 3)
		self.rig["bar"] = g(self.bar_x, 0, float(self.at_top(self.bar_x, 0.0)[2]) - 0.01)
		RIG[n] = self.rig
		tally = {}
		for q, l in self.bits.items():
			for mat, m in l:
				k = mat + (" fin" if getattr(m, "thin", False) else "")
				tally[k] = tally.get(k, 0) + len(m.f)
		print("   ", n, tally)


def sparse(c, least=0.028):
	"""Retire les points trop serrés d'un contour fermé (arrondis minuscules)."""
	out = [c[0]]
	for p in c[1:]:
		if np.linalg.norm(p - out[-1]) > least:
			out.append(p)
	return np.array(out)


def _dense(c, step):
	c = np.asarray(c, float)
	out = [c[0]]
	for a, b in zip(c[:-1], c[1:]):
		k = max(1, int(np.linalg.norm(b - a) / step))
		out += [a + (b - a) * (i + 1) / k for i in range(k)]
	return np.array(out)


def _lean(f, about, deg):
	"""Incline un volume vers l'arrière autour d'un axe y."""
	from clay import rot
	R, o = rot("y", -deg), V(*about)
	return lambda p: f((p - o) @ R + o)


def _shared(f, far):
	"""Arêtes dont les deux triangles sont loin des découpes (les autres se coupent des deux côtés : pas de trou)."""
	e = np.sort(np.stack([f, np.roll(f, -1, 1)], -1), -1)
	key = e[..., 0].astype(np.int64) * (f.max() + 1) + e[..., 1]
	hot = np.unique(key[~far])
	return ~np.isin(key, hot)


def refine(m, sdf, max_len, near=None):
	"""Coupe les longues arêtes : la tôle a assez de points pour se cabosser."""
	v, f, n, k = m.v, m.f, m.n, m.mask
	for _ in range(3):
		e = np.stack([np.linalg.norm(v[f[:, i]] - v[f[:, (i + 1) % 3]], axis=1) for i in range(3)], 1)
		if near is not None:
			# Seulement près des découpes (près de near = 0) : précis là où il faut, léger ailleurs.
			far = np.abs(near(v[f].mean(1))) > np.maximum(e.max(1) * 0.6, 0.05)
			e = np.where((e > 1e-9) & _shared(f, far), 0.0, e)
		if (e.max(1) <= max_len).all():
			break
		new, mid = [], {}
		vs, ns, ks = list(v), list(n), list(k)
		def half(a, b):
			key = (min(a, b), max(a, b))
			if key not in mid:
				mid[key] = len(vs)
				vs.append((v[a] + v[b]) / 2)
				q = n[a] + n[b]
				ns.append(q / max(np.linalg.norm(q), 1e-9))
				ks.append((k[a] + k[b]) / 2)
			return mid[key]
		for t, l in zip(f, e):
			c = [half(t[i], t[(i + 1) % 3]) if l[i] > max_len else -1 for i in range(3)]
			q = sum(x >= 0 for x in c)
			if q == 0:
				new.append(tuple(t))
			elif q == 3:
				new += [(t[0], c[0], c[2]), (c[0], t[1], c[1]), (c[2], c[1], t[2]), (c[0], c[1], c[2])]
			else:
				i = next(j for j in range(3) if c[j] >= 0 and (q == 1 or c[(j + 1) % 3] >= 0))
				a, b, d, ab = t[i], t[(i + 1) % 3], t[(i + 2) % 3], c[i]
				if q == 1:
					new += [(a, ab, d), (ab, b, d)]
				else:
					bd = c[(i + 1) % 3]
					new += [(ab, b, bd), (a, ab, bd), (a, bd, d)]
		v, n, k, f = np.array(vs), np.array(ns), np.array(ks), np.array(new, int)
	return Mesh(v, f, n, k)
