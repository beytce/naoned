# Sculpture en pâte à modeler, par script : la boîte à outils des personnages.
#
# Les volumes sont décrits par des distances (« SDF ») : on peut les fondre les uns dans les autres
# (nez dans le visage, pouce dans la main), les creuser, les gonfler, comme de l'argile. La surface
# est ensuite extraite, allégée, et ses normales viennent du volume exact : lisse même avec peu
# de triangles. Repère : x devant, y à gauche, z en haut.
#
# Chaque sommet porte dans ses UV : u = masque (rougeur de la peau, usure du tissu…), v = ombre douce
# calculée par lancer de rayons (creux sombres). Les couleurs sont posées par le jeu, par matériau.
import os
import traceback
import math

import bpy
import numpy as np
import fast_simplification
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from skimage import measure

FAR = 1.0


# ————————————————————— Volumes —————————————————————

def V(*a):
	return np.array(a, dtype=float)


def length(p):
	return np.sqrt((p * p).sum(-1))


def ellipsoid(c, r):
	c, r = V(*c), V(*r)
	def f(p):
		q = (p - c) / r
		k0 = length(q)
		k1 = length(q / r)
		return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
	return f


def sphere(c, r):
	c = V(*c)
	return lambda p: length(p - c) - r


def cone(a, b, ra, rb):
	"""Gélule de a à b dont le rayon passe de ra à rb."""
	a, b = V(*a), V(*b)
	ab = b - a
	l2 = max(float(ab @ ab), 1e-9)
	def f(p):
		t = np.clip(((p - a) @ ab) / l2, 0.0, 1.0)
		return length(p - a - t[..., None] * ab) - (ra + (rb - ra) * t)
	return f


def box(c, h, r=0.01, rot=None):
	"""Pavé arrondi de demi-tailles h. rot : matrice 3×3."""
	c, h = V(*c), V(*h) - r
	def f(p):
		q = p - c
		if rot is not None:
			q = q @ rot
		q = np.abs(q) - h
		return length(np.maximum(q, 0.0)) + np.minimum(q.max(-1), 0.0) - r
	return f


def rot(axis, deg):
	a = math.radians(deg)
	c, s = math.cos(a), math.sin(a)
	return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
		"z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis].astype(float)


def torus(c, R, r, axis=(0, 0, 1), sx=1.0, sy=1.0):
	"""Anneau (col, bord côtelé) d'axe donné ; sx, sy : étirement de l'anneau."""
	c, n = V(*c), V(*axis)
	n = n / np.linalg.norm(n)
	u = np.cross((0, 1, 0), n)
	u = u / np.linalg.norm(u)
	w = np.cross(n, u)
	def f(p):
		q = p - c
		x, y, z = (q @ u) / sx, (q @ w) / sy, q @ n
		return np.sqrt((np.sqrt(x * x + y * y) - R) ** 2 + z * z) - r
	return f


def smin(a, b, k):
	if k <= 0:
		return np.minimum(a, b)
	h = np.maximum(k - np.abs(a - b), 0.0) / k
	return np.minimum(a, b) - h * h * k * 0.25


def union(*fs, k=0.0):
	def f(p):
		d = fs[0](p)
		for g in fs[1:]:
			d = smin(d, g(p), k)
		return d
	return f


def cut(a, b, k=0.0):
	"""a moins b (bord adouci sur k)."""
	return lambda p: -smin(-a(p), b(p), k)


def both(a, b, k=0.0):
	return lambda p: -smin(-a(p), -b(p), k)


def grow(a, t):
	return lambda p: a(p) - t


def shell(a, inner, outer):
	"""Peau d'un volume, entre inner et outer (vêtement posé sur le corps), bords ronds."""
	m, t = (inner + outer) / 2, (outer - inner) / 2
	return lambda p: np.abs(a(p) - m) - t


def bump(a, fn):
	"""Relief : fn(p) est ajouté vers l'extérieur."""
	return lambda p: a(p) - fn(p)


def mirror(f):
	"""Même volume des deux côtés (y et -y)."""
	def g(p):
		q = p.copy()
		q[..., 1] = np.abs(q[..., 1])
		return f(q)
	return g


def flip(f):
	return lambda p: f(p * V(1, -1, 1))


def shift(f, dx=0.0, dy=0.0, dz=0.0):
	o = V(dx, dy, dz)
	return lambda p: f(p - o)


def profile(keys, k=2.0):
	"""Corps tourné : keys = [(z, rx, ry, cx)] ; section elliptique interpolée, bouts fermés.
	k : exposant de la section (2 = ellipse, plus = plus carrée)."""
	z, rx, ry, cx = [np.array(c, dtype=float) for c in zip(*keys)]
	fine = np.linspace(z[0], z[-1], 80)
	def smooth(v):
		# Interpolation cubique monotone (pas de bourrelets entre les points).
		d = np.diff(v) / np.diff(z)
		m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / np.where(np.abs(d[:-1] + d[1:]) < 1e-9, 1, d[:-1] + d[1:]), 0), [d[-1]]])
		i = np.clip(np.searchsorted(z, fine, "right") - 1, 0, len(z) - 2)
		h = np.diff(z)[i]
		t = (fine - z[i]) / h
		return ((2 * t**3 - 3 * t**2 + 1) * v[i] + (t**3 - 2 * t**2 + t) * h * m[i] + (-2 * t**3 + 3 * t**2) * v[i + 1] + (t**3 - t**2) * h * m[i + 1])
	frx, fry, fcx = smooth(rx), smooth(ry), smooth(cx)
	def f(p):
		zc = np.clip(p[..., 2], z[0], z[-1])
		a, b, c = np.interp(zc, fine, frx), np.interp(zc, fine, fry), np.interp(zc, fine, fcx)
		x, y = (p[..., 0] - c) / a, p[..., 1] / b
		q = (np.abs(x) ** k + np.abs(y) ** k) ** (1.0 / k)
		d = (q - 1.0) * np.minimum(a, b)
		dz = np.abs(p[..., 2] - zc)
		return np.where(dz > 0, np.sqrt(np.maximum(d, 0) ** 2 + dz * dz), d) * 0.9
	return f


def bezier(pts, n=10):
	"""Courbe douce passant près des points de contrôle."""
	pts = [V(*p) for p in pts]
	out = []
	for t in np.linspace(0, 1, n):
		q = pts
		while len(q) > 1:
			q = [q[i] * (1 - t) + q[i + 1] * t for i in range(len(q) - 1)]
		out.append(q[0])
	return np.array(out)


def lock(pts, r, flat=1.0, n=9, tip=0.12, root=0.7, peak=0.35):
	"""Mèche de cheveux modelée : épaisse au milieu, effilée au bout."""
	c = bezier(pts, n)
	t = np.linspace(0, 1, n)
	with np.errstate(invalid="ignore"):
		rr = np.where(t < peak, root + (1 - root) * np.sin(t / peak * math.pi / 2), 1.0 - (1 - tip) * ((t - peak) / (1 - peak)) ** 1.7) * r
	lo, hi = c.min(0) - r - 0.05, c.max(0) + r + 0.05
	segs = [cone(c[i], c[i + 1], rr[i], rr[i + 1]) for i in range(n - 1)]
	def f(p):
		out = np.full(p.shape[:-1], FAR)
		m = ((p > lo) & (p < hi)).all(-1)
		if m.any():
			q = p[m]
			d = segs[0](q)
			for s in segs[1:]:
				d = np.minimum(d, s(q))
			out[m] = d
		return out
	return f


def noise3(p, freq, seed=0):
	"""Bosses douces, environ entre -1 et 1."""
	q = p * freq
	s = seed * 1.7
	return (np.sin(q[..., 0] * 1.0 + 1.3 * np.sin(q[..., 1] * 1.1 + s) + s) * np.sin(q[..., 1] * 1.07 + 1.2 * np.sin(q[..., 2] * 0.93 + 2 * s))
		+ np.sin(q[..., 2] * 1.13 + 1.1 * np.sin(q[..., 0] * 0.9 - s) + 3 * s)) * 0.5


# ————————————————————— Surfaces —————————————————————

class Mesh:
	"""Sommets, triangles, normales, masque (0…1) et ombre (0…1) d'un morceau d'une seule matière."""

	def __init__(self, v, f, n=None, mask=None):
		self.v = np.asarray(v, dtype=float)
		self.f = np.asarray(f, dtype=int)
		self.n = normals(self.v, self.f) if n is None else n
		self.mask = np.zeros(len(self.v)) if mask is None else mask
		self.ao = np.ones(len(self.v))

	def mirrored(self):
		k = V(1, -1, 1)
		m = Mesh(self.v * k, self.f[:, ::-1], self.n * k, self.mask.copy())
		m.ao = self.ao.copy()
		m.thin = getattr(self, "thin", False)
		return m

	def moved(self, x=0.0, y=0.0, z=0.0):
		self.v = self.v + V(x, y, z)
		return self


def normals(v, f):
	n = np.zeros_like(v)
	t = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
	for k in range(3):
		np.add.at(n, f[:, k], t)
	return n / np.maximum(length(n), 1e-12)[:, None]


def gradient(sdf, p, h=0.004):
	g = np.stack([sdf(p + V(*(h * (np.arange(3) == i)))) - sdf(p - V(*(h * (np.arange(3) == i)))) for i in range(3)], -1)
	return g / np.maximum(length(g), 1e-9)[:, None]


def _whole(vol, lo, hi):
	"""Prévient quand la forme dépasse de sa boîte : elle sortirait tranchée net, avec un trou."""
	for i, side in enumerate(("derrière", "à droite", "en bas")):
		for k, name in ((0, side), (-1, ("devant", "à gauche", "en haut")[i])):
			if np.take(vol, k, axis=i).min() < 0:
				who = [t for t in traceback.extract_stack() if not t.filename.endswith("clay.py")]
				print("TRANCHÉ %s (%.2f) : %s" % (name, (hi if k else lo)[i], " < ".join("%s:%d" % (os.path.basename(t.filename), t.lineno) for t in who[:-5:-1])), flush=True)


def sculpt(sdf, lo, hi, step=0.011, tris=900, mask=None, soft=0.004):
	"""Extrait la surface du volume entre les coins lo et hi, allégée à tris triangles."""
	lo, hi = V(*lo), V(*hi)
	n = np.ceil((hi - lo) / step).astype(int) + 1
	ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
	grid = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
	vol = sdf(grid.reshape(-1, 3)).reshape(n)
	_whole(vol, lo, hi)
	v, f, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step,) * 3)
	v = v + lo
	# Recale les sommets sur la vraie surface.
	for _ in range(2):
		d = sdf(v)
		v = v - gradient(sdf, v) * np.clip(d, -step, step)[:, None] * 0.8
	if len(f) > tris:
		v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=int(tris), agg=3)
		v, f = v2.astype(float), f2
	nr = gradient(sdf, v, soft)
	# Sens des faces d'après les normales.
	fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
	if (fn * nr[f].mean(1)).sum() < 0:
		f = f[:, ::-1]
	return Mesh(v, f, nr, None if mask is None else np.clip(mask(v), 0, 1))


def grid_mesh(P, closed=False):
	"""Nappe de points P[i][j] → maillage."""
	a, b = P.shape[:2]
	f = []
	for i in range(a - 1):
		for j in range(b if closed else b - 1):
			q = (j + 1) % b
			A, B, C, D = i * b + j, i * b + q, (i + 1) * b + q, (i + 1) * b + j
			f += [(A, B, C), (A, C, D)]
	return Mesh(P.reshape(-1, 3), np.array(f))


def hit(sdf, y, z, x0=0.62):
	"""Point de la surface vu de face en (y, z) : on avance depuis l'avant jusqu'au contact."""
	p = np.stack([np.full_like(y, x0), y, z], -1)
	for _ in range(60):
		p[..., 0] -= np.clip(sdf(p.reshape(-1, 3)).reshape(y.shape), -0.02, 0.05) * 0.8
	return p


def _face_front(m):
	fn = np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]])
	if fn[:, 0].sum() < 0:
		m.f = m.f[:, ::-1]
		m.n = -m.n
	return m


def dab(sdf, y, z, ry, rz, thick=0.006, lift=0.0015, tilt=0.0, seg=20, rings=4, shape=None):
	"""Pastille bombée posée sur le visage (œil, reflet). shape(angle) : rayon relatif."""
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	k = np.ones(seg) if shape is None else shape(a)
	c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
	rows = []
	for r in np.linspace(0.02, 1.0, rings + 1):
		u, w = np.cos(a) * ry * r * k, np.sin(a) * rz * r * k
		q = hit(sdf, y + u * c - w * s, z + u * s + w * c)
		h = lift + thick * math.sqrt(max(0.0, 1 - r * r)) - (0.004 if r > 0.99 else 0)
		rows.append(q + gradient(sdf, q.reshape(-1, 3)).reshape(q.shape) * h)
	return _face_front(grid_mesh(np.array(rows), True))


def stroke(sdf, pts, width, thick=0.004, lift=0.001, n=14, across=5, taper=(0.35, 0.35), smooth=True):
	"""Trait en relief posé sur la peau (sourcil, bouche, ride, couture) le long de pts [(y, z)]."""
	c = bezier([(0, y, z) for y, z in pts], n) if smooth else np.array([(0, y, z) for y, z in pts])
	n = len(c)
	t = np.linspace(0, 1, n)
	d = np.gradient(c, axis=0)
	d /= length(d)[:, None]
	side = np.stack([np.zeros(n), -d[:, 2], d[:, 1]], -1)
	w = width * np.minimum(1.0, np.minimum(taper[0] + (1 - taper[0]) * np.sqrt(np.clip(t / 0.3, 0, 1)), taper[1] + (1 - taper[1]) * np.sqrt(np.clip((1 - t) / 0.3, 0, 1))))
	rows = []
	for u in np.linspace(-1, 1, across):
		q = c + side * (w * u)[:, None]
		g = hit(sdf, q[:, 1], q[:, 2])
		end = np.where((t == 0) | (t == 1), 0.15, 1.0)
		h = lift + thick * math.sqrt(max(0.0, 1 - u * u)) * end * (w / width) - (0.003 if abs(u) > 0.99 else 0)
		rows.append(g + gradient(sdf, g) * h[:, None])
	return _face_front(grid_mesh(np.array(rows)))


def tube(pts, r, seg=8, closed=False, r1=None, squash=1.0):
	"""Boudin le long de pts (cordon, bride, monture) ; r1 : rayon au bout."""
	c = np.asarray(pts, dtype=float)
	n = len(c)
	t = np.gradient(c, axis=0)
	if closed:
		t = np.roll(c, -1, 0) - np.roll(c, 1, 0)
	t /= np.maximum(length(t), 1e-9)[:, None]
	up = V(0, 0, 1) if abs(t[0][2]) < 0.9 else V(1, 0, 0)
	rows = []
	u = np.cross(up, t[0])
	for i in range(n):
		u = u - t[i] * (u @ t[i])
		u /= np.linalg.norm(u)
		w = np.cross(t[i], u)
		k = i / max(1, n - 1)
		ri = r if r1 is None else r + (r1 - r) * k
		a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
		rows.append(c[i] + np.cos(a)[:, None] * u * ri + np.sin(a)[:, None] * w * ri * squash)
	if closed:
		rows.append(rows[0])
	else:
		# Bouts arrondis.
		rows = [np.repeat(c[:1] - t[:1] * r * 0.6, seg, 0), c[0] - t[0] * r * 0.35 + (rows[0] - c[0]) * 0.75] + rows
		re = r if r1 is None else r1
		rows += [c[-1] + t[-1] * re * 0.35 + (rows[-1] - c[-1]) * 0.75, np.repeat(c[-1:] + t[-1:] * re * 0.6, seg, 0)]
	m = grid_mesh(np.array(rows), True)
	mid = m.v - np.repeat(np.array([r_.mean(0) for r_ in rows]), seg, 0)
	if (m.n * mid).sum() < 0:
		m.f = m.f[:, ::-1]
		m.n = -m.n
	return m


# ————————————————————— Assemblage et export —————————————————————

def rays(n=28):
	i = np.arange(n) + 0.5
	phi = np.arccos(1 - i / n)
	th = math.pi * (1 + 5 ** 0.5) * i
	return np.stack([np.cos(th) * np.sin(phi), np.sin(th) * np.sin(phi), np.cos(phi)], -1)


_RAYS = rays()


def occlude(meshes, around=(), dist=0.22, strength=0.85):
	"""Ombre douce des creux : part du ciel cachée par le morceau lui-même et par ses voisins (around)."""
	vs, fs, o = [], [], 0
	for m in list(meshes) + list(around):
		vs.append(m.v)
		fs.append(m.f + o)
		o += len(m.v)
	tree = BVHTree.FromPolygons(np.concatenate(vs).tolist(), np.concatenate(fs).tolist())
	for m in meshes:
		out = np.empty(len(m.v))
		for i in range(len(m.v)):
			n = m.n[i]
			a = V(0, 0, 1) if abs(n[2]) < 0.9 else V(1, 0, 0)
			t = np.cross(a, n)
			t /= max(np.linalg.norm(t), 1e-9)
			D = _RAYS @ np.stack([t, np.cross(n, t), n])
			org = Vector(m.v[i] + n * 0.004)
			occ = 0.0
			for d in D:
				h = tree.ray_cast(org, Vector(d), dist)
				if h[0] is not None:
					occ += 1.0 - 0.5 * h[3] / dist
			out[i] = 1.0 - strength * occ / len(D)
		m.ao = np.clip(out, 0.12, 1.0)


_mats = {}


def _mat(name):
	if name not in _mats:
		_mats[name] = bpy.data.materials.new(name)
	return _mats[name]


def export(name, pieces):
	"""Crée l'objet Blender : pieces = [(matériau, Mesh)]."""
	vs, fs, ns, uv, mi, slots, o = [], [], [], [], [], [], 0
	for mat, m in pieces:
		if mat not in slots:
			slots.append(mat)
		vs.append(m.v)
		fs.append(m.f + o)
		ns.append(m.n)
		uv.append(np.stack([m.mask, 1.0 - m.ao], -1))
		mi += [slots.index(mat)] * len(m.f)
		o += len(m.v)
	v, f, n, uv = np.concatenate(vs), np.concatenate(fs), np.concatenate(ns), np.concatenate(uv)
	# Triangles réduits à un trait (issus de l'allègement) ou en double : retirés.
	mi = np.array(mi)
	ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])
	f, mi = f[ok], mi[ok]
	_, first = np.unique(np.sort(f, 1), axis=0, return_index=True)
	first.sort()
	f, mi = f[first], mi[first]
	me = bpy.data.meshes.new(name)
	me.from_pydata(v.tolist(), [], f.tolist())
	for s in slots:
		me.materials.append(_mat(s))
	me.polygons.foreach_set("material_index", mi)
	me.polygons.foreach_set("use_smooth", [True] * len(f))
	layer = me.uv_layers.new(name="UVMap")
	loops = f.reshape(-1)
	layer.data.foreach_set("uv", uv[loops].reshape(-1))
	me.update()
	me.normals_split_custom_set(n[loops].tolist())
	ob = bpy.data.objects.new(name, me)
	bpy.context.scene.collection.objects.link(ob)
	return ob


def save(path):
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_normals=True,
		export_texcoords=True, export_materials="EXPORT", export_vertex_color="NONE")
