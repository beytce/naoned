# Voitures d'aujourd'hui, par script : ce qu'il faut de plus que carkit.py pour qu'on reconnaisse un modèle précis.
#
# Une voiture récente se reconnaît à trois choses : la forme de ses optiques, celle de sa calandre et les plis de ses
# flancs. Ici, optiques et calandres sont découpées dans la vraie tôle (« inlay » : un contour, creusé ou bombé, avec
# son chanfrein), elles peuvent tourner le coin de la caisse (« wrap »), et les plis restent des arêtes nettes.
# Repère : x devant, y à gauche, z en haut, en mètres réels.
import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
from skimage import measure

from clay import Mesh, V, both, gradient, normals, sculpt, tube
from carkit import Car, Flat, sparse, _dense, _pack, ease, g, join, lathe, lighten, outline, slim, split, turned


def smooth(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3 - 2 * t)


def ridge(curve, h, up, down, x0, x1, fade=0.35):
	"""Pli de flanc : la tôle ressort de h le long de z = curve(x), redescend sur up au-dessus et down au-dessous."""
	c = ease(curve)
	def f(x, z):
		t = z - c(x)
		return h * np.where(t > 0, np.clip(1 - t / up, 0, 1) ** 1.6, np.clip(1 + t / down, 0, 1) ** 1.6) * smooth(x0, x0 + fade, x) * (1 - smooth(x1 - fade, x1, x))
	f.curve, f.span = c, (x0, x1)
	return f


def scoop(x, z, rx, rz, h):
	"""Creux doux dans le flanc (h < 0) ou renflement (h > 0)."""
	return lambda X, Z: h * np.exp(-(((X - x) / rx) ** 2 + ((Z - z) / rz) ** 2))


def flare(ax, r, ra, h, w=0.22):
	"""Hanche : l'aile gonfle autour de la roue (rayon ra), en mourant sur w."""
	def f(X, Z):
		d = np.hypot(X - ax, np.maximum(Z - r, -0.2)) - ra
		return h * np.clip(1 - np.maximum(d, 0) / w, 0, 1) ** 1.7
	return f


def hull(sil, W, plan, section, k, feats=(), bow=(0.0, 0.0), bow_x=1.0, crown=0.0, tops=(), square=2.4):
	"""Volume : silhouette de côté sil, demi-largeur selon x et z, plus les reliefs feats(x, z).
	bow : de combien les coins reculent devant et derrière (le nez vu de dessus est courbe) ; crown : bombé du toit ;
	tops(x, y) : reliefs du dessus (capot)."""
	pl, se = ease(plan), ease(section)
	zz = np.linspace(section[0][0], section[-1][0], 60)
	slope = np.abs(np.gradient(se(zz), zz)).max() * W / 2
	kk = 1.0 / math.sqrt(1.0 + min(slope, 1.0) ** 2)
	def f(p):
		x, y, z = p[..., 0], np.abs(p[..., 1]), p[..., 2]
		u = np.clip(y / (W / 2), 0, 1.15) ** square
		q = p.copy()
		q[..., 0] = x + bow[0] * u * smooth(0.0, bow_x, x) - bow[1] * u * smooth(0.0, bow_x, -x)
		if crown:
			q[..., 2] = z + crown * u
		for t in tops:
			q[..., 2] = q[..., 2] - t(x, y)
		w = W / 2 * pl(x) * se(z)
		for t in feats:
			w = w + t(x, z)
		return both(lambda _: sil(q), lambda _: (y - w) * kk, k)(p) * 0.94
	return f


class Shape:
	"""Contour dessiné sur la caisse. view : front, rear, side, top, ou wrap / wraprear (il tourne le coin : points
	("f", y, z) vus de face ou ("s", x, z) vus de côté). half : contour donné pour une moitié et refermé en miroir."""

	def __init__(self, car, view, pts, r=0.02, half=False):
		self.car, self.view = car, view
		self.s = -1 if "rear" in view else 1
		self.one = not half
		if "wrap" in view:
			self.xc, self.R = self.s * (car.L / 2 - 0.85), 0.85
			flat = []
			for p in pts:
				q = car.at_end(p[1], p[2], self.s) if p[0] == "f" else car.at_side(p[1], p[2])
				flat.append((float(self._turn(q[None])[0]), p[2]) + tuple(p[3:]))
			self.poly = outline(flat, r)
			self.flat = Flat(self.poly, (0, 1), 0.4)
		else:
			full = list(pts)
			if half:
				mir = [(-p[0],) + tuple(p[1:]) for p in reversed(pts)] if view in ("front", "rear") else [(p[0], -p[1]) + tuple(p[2:]) for p in reversed(pts)]
				full += mir
			self.poly = outline(full, r)
			self.flat = Flat(self.poly, {"front": (1, 2), "rear": (1, 2), "side": (0, 2), "top": (0, 1)}[view], 0.4)

	def _turn(self, p):
		return np.arctan2(np.abs(p[..., 1]), (p[..., 0] - self.xc) * self.s) * self.R

	def __call__(self, p):
		p = np.asarray(p, float)
		if "wrap" in self.view:
			q = np.stack([self._turn(p), p[..., 2]], -1)
			return both(lambda _: self.flat(q), lambda _: 0.02 - (p[..., 0] - self.xc) * self.s)(p)
		if self.view in ("front", "rear"):
			return both(self.flat, lambda q: 0.35 - q[..., 0] * self.s)(p)
		if self.view == "side":
			return both(self.flat, lambda q: 0.25 - np.abs(q[..., 1]))(p)
		return both(self.flat, lambda q: self.car.sill + 0.3 - q[..., 2])(p)

	def on(self, poly):
		"""Points du contour, sur la tôle."""
		a, b = poly[:, 0], poly[:, 1]
		c = self.car
		if "wrap" in self.view:
			t = a / self.R
			d = np.stack([np.cos(t) * self.s, np.sin(t), np.zeros_like(t)], -1)
			p = np.stack([np.full_like(a, self.xc), np.zeros_like(a), b], -1) + d * 1.7
			for _ in range(110):
				p = p - d * np.clip(c.body(p) * 0.8, -0.03, 0.06)[:, None]
			return p
		return {"front": lambda: c.at_end(a, b, 1), "rear": lambda: c.at_end(a, b, -1), "side": lambda: c.at_side(a, b), "top": lambda: c.at_top(a, b)}[self.view]()

	def ring(self, step=0.09):
		return self.on(sparse(_dense(np.concatenate([self.poly, self.poly[:1]]), step)[:-1], 0.02))


class Modern(Car):
	def __init__(self, *a, **k):
		super().__init__(*a, **k)
		self.sharp = True
		self.door_tones = True
		self.budget = 2100
		self.door_budget, self.lid_budget = 300, 420
		self.lip = 0.0

	def shape(self, view, pts, r=0.02, half=False):
		return Shape(self, view, pts, r, half)

	def crease(self, rdg):
		"""Garde l'arête d'un pli de flanc (ridge)."""
		c, (x0, x1) = rdg.curve, rdg.span
		def f(p):
			x = p[..., 0]
			return np.maximum(np.maximum(p[..., 2] - c(x), 0.45 - np.abs(p[..., 1])), np.maximum(x0 + 0.05 - x, x - x1 + 0.05))
		self.creases.append(f)

	def groove(self, flat, where):
		"""Joint creux ; celui de la portière arrière s'arrête à la portière avant (un seul trait entre les deux)."""
		if flat.axes == (0, 2) and self.door:
			f = self.door["f"]
			super().groove(flat, both(where, lambda p: -f(p)))
		else:
			super().groove(flat, where)

	def set_boot(self, flat, where):
		"""Hayon : son contour reste sur la face arrière, il ne tourne jamais sur le flanc."""
		if flat.axes == (1, 2):
			c = _dense(np.concatenate([flat.poly, flat.poly[:1]]), 0.03)[:-1]
			for _ in range(40):
				q = self.at_end(np.abs(c[:, 0]), c[:, 1], -1)
				turn = (gradient(self.body, q, 0.01)[:, 0] > -0.62) & (np.abs(c[:, 0]) > 0.3)
				if not turn.any():
					break
				c[turn, 0] *= 0.988
			for _ in range(2):
				c = (np.roll(c, 1, 0) + 2 * c + np.roll(c, -1, 0)) / 4
			flat = Flat(sparse(c, 0.035), (1, 2))
		super().set_boot(flat, where)

	def flares(self, mat, ax, form, h, tris=300, step=0.013, y0=0.45, soft=0.012):
		"""Élargisseur d'aile rapporté : form(u, w) < 0 donne son contour (u : distance à l'essieu, w : hauteur au-dessus),
		h son épaisseur sur la tôle. Pièce à part : ses arêtes restent franches."""
		ra = self.r + self.arch - 0.004
		def f(p):
			u, w = p[..., 0] - ax, p[..., 2] - self.r
			b = self.body(p)
			o = both(lambda _: form(np.abs(u), w), lambda _: b - h, soft)(p)
			o = np.maximum(o, -b - 0.02)
			return np.maximum(np.maximum(o, ra - np.hypot(u, np.maximum(w, 0))), np.maximum(y0 - p[..., 1], self.sill + 0.02 - p[..., 2]))
		m = sculpt(f, (ax - 0.72, y0, self.sill - 0.02), (ax + 0.72, self.W / 2 + 0.14, self.r + 0.62), step, tris)
		# Rapportée après coup : elle ne noircit pas la tôle qu'elle recouvre.
		m.thin = True
		self.pair(mat, m)

	def crease_top(self, curve, z, x0=0.6):
		"""Pli du capot, le long de |y| = curve(x)."""
		c = ease(curve)
		self.creases.append(lambda p: both(both(lambda q: np.abs(q[..., 1]) - c(q[..., 0]), lambda q: z - q[..., 2]), lambda q: x0 - q[..., 0])(p))

	def patch_of(self, ring, step):
		"""Tôle fine tout autour d'un contour."""
		lo, hi = ring.min(0) - 0.05, ring.max(0) + 0.05
		n = np.ceil((hi - lo) / step).astype(int) + 1
		ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
		grid = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
		vol = self.body(grid.reshape(-1, 3)).reshape(n)
		v, f, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step,) * 3)
		v = v + lo
		for _ in range(3):
			v = v - gradient(self.body, v) * np.clip(self.body(v), -step, step)[:, None] * 0.9
		nr = gradient(self.body, v, 0.006)
		fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
		if (fn * nr[f].mean(1)).sum() < 0:
			f = f[:, ::-1]
		return Mesh(v, f, nr)

	def inlay(self, mat, sh, lift=0.0, bevel=0.01, edge=None, tris=90, minus=None, rim=None, rim_r=0.005, step=None, part="", sink=0.004, ring_of=None):
		"""Pièce découpée dans la tôle selon le contour sh : bombée (lift > 0) ou creusée (lift < 0, la tôle est percée).
		edge : matière du chanfrein ; minus : ce qu'on y découpe ; rim : jonc posé sur le bord."""
		field = sh if minus is None else both(sh, lambda p: -minus(p))
		pts = sh.ring()
		size = np.ptp(pts, 0).max()
		m = self.patch_of(pts, step or float(np.clip(size / 34, 0.008, 0.016)))
		if sh.one and not getattr(sh, "whole", False):
			keep = m.v[m.f].mean(1)[:, 1] > -0.02
			m = _pack(m.v, m.n, m.f[keep])
		m = split(m, field, self.body)[0]
		if len(m.f) == 0:
			print("INLAY VIDE", self.name, mat, sh.view, pts.mean(0))
			return
		out = []
		if abs(lift) > 0.0005:
			face, band = split(m, lambda p: field(p) + bevel, self.body)
			for q, sort in ((face, "face"), (band, "band")):
				if len(q.f) == 0:
					continue
				q = lighten(q, tris if sort == "face" else max(60, tris * 0.6), self.body, True)
				n = gradient(self.body, q.v, 0.006)
				t = np.clip(-field(q.v) / bevel, 0, 1)
				q.v = q.v + n * (lift * t - (sink if lift > 0 else 0.0) * (1 - t))[:, None]
				if sort == "band":
					q.n = normals(q.v, q.f)
				out.append((mat if sort == "face" else (edge or mat), q))
		else:
			q = lighten(m, tris, self.body, True)
			q.v = q.v + gradient(self.body, q.v, 0.006) * 0.003
			out.append((mat, q))
		put = self.pair if sh.one and not getattr(sh, "whole", False) else (lambda a, b, c: self.add(a, b, part=c))
		for a, b in out:
			put(a, b, part)
		if rim:
			t = tube(self.out(pts, 0.002), rim_r, 4, True)
			t.thin = True
			put(rim, t, part)
		if lift < 0:
			if sh.one and sh.view in ("front", "rear", "top"):
				self.holes.append(lambda p: field(np.stack([p[..., 0], np.abs(p[..., 1]), p[..., 2]], -1)))
			else:
				self.holes.append(field)

	def line(self, mat, view, pts, r=0.006, lift=0.004, part="", seg=5, one=True):
		"""Jonc ou filet lumineux posé le long d'un tracé (mêmes vues que shape)."""
		sh = Shape.__new__(Shape)
		sh.car, sh.view, sh.s = self, view, -1 if "rear" in view else 1
		if "wrap" in view:
			sh.xc, sh.R = sh.s * (self.L / 2 - 0.85), 0.85
			flat = []
			for p in pts:
				q = self.at_end(p[1], p[2], sh.s) if p[0] == "f" else self.at_side(p[1], p[2])
				flat.append((float(sh._turn(q[None])[0]), p[2]))
			pts = flat
		c = _dense(np.array([(p[0], p[1]) for p in pts], float), 0.08)
		m = tube(self.out(sh.on(c), lift), r, seg)
		m.thin = True
		if one:
			self.pair(mat, m, part)
		else:
			self.add(mat, m, part=part)

	def ends(self, k, z, plate_z=None, plate_w=0.245):
		"""Pare-chocs moulé dans la caisse : sa place (il se décroche avec ce qu'on y a posé) et sa plaque."""
		s = 1 if k == 0 else -1
		x = float(self.at_end(0.0, z, s)[0])
		pz = z if plate_z is None else plate_z
		at = float(np.max(self.at_end(np.array([0.0, 0.2]), np.array([pz, pz]), s)[:, 0] * s)) * s + s * 0.014
		yy, zz = np.array([-1, 1, 1, -1]) * 0.235, np.array([-1, -1, 1, 1]) * 0.052
		m = Mesh(np.stack([np.full(4, at + s * 0.008), yy, pz + zz], -1), [(0, 1, 2), (0, 2, 3)] if s > 0 else [(0, 2, 1), (0, 3, 2)], np.tile(V(s, 0, 0), (4, 1)))
		m.mask = np.array([0.0, 0, 1, 1])
		part = "bumper_%d" % k if plate_z is None or abs(plate_z - z) < 0.2 else ("boot" if self.boot else "")
		self.add("trim", slim((at - s * 0.004, 0, pz), (0.011, plate_w, 0.062), 0.006, 40, 0.012), part=part)
		self.add("plate", m, part=part)
		self.rig["bumpers"].append({"at": g(x, 0, z), "width": round(self.W * 0.95, 3)})

	def badge(self, kind, z, s=1, size=0.05, y=0.0, mat="chrome", part="", lift=0.008):
		"""Emblème d'une marque inventée, posé à plat : contours pleins ou évidés, dessinés dans BADGES."""
		c = self.at_end(y, z, s)
		n = gradient(self.body, c[None], 0.02)[0]
		u = np.cross(V(0, 0, 1), n)
		u /= np.linalg.norm(u)
		w = np.cross(n, u)
		for poly, inner in BADGES[kind]:
			m = prism(poly, inner, 0.0, 0.007)
			v = m.v * V(size, size, 1)
			self.add(mat, Mesh(c + n * lift + v[:, :1] * u + v[:, 1:2] * w + v[:, 2:] * n, m.f, m.n[:, :1] * u + m.n[:, 1:2] * w + m.n[:, 2:] * n), part=part)

	def dash(self, x, z, y=0.33, w=None, d=0.13):
		"""Planche de bord : plus étroite que la caisse, pour ne jamais percer le bas du pare-brise."""
		super().dash(x, z - 0.02, y, w or self.W / 2 - 0.27, d)

	def antenna(self, x, mat="gloss"):
		"""Aileron d'antenne sur le toit."""
		z = float(self.at_top(x, 0.0)[2]) - 0.012
		k = [(0.09, 0.0, 0.028), (-0.02, 0.055, 0.016), (-0.075, 0.085, 0.006), (-0.085, 0.0, 0.022)]
		v = [V(x + a, s * w, z + h) for a, h, w in k for s in (1, -1)]
		f = [(0, 2, 6), (2, 4, 6), (1, 7, 3), (3, 7, 5), (0, 1, 2), (1, 3, 2), (2, 3, 4), (3, 5, 4), (4, 5, 6), (5, 7, 6)]
		v = np.array(v)[np.array(f).reshape(-1)]
		self.add(mat, Mesh(v, np.arange(len(v)).reshape(-1, 3)))

	def tail_pipe(self, y, z, ry=0.05, rz=0.03, mat="chrome"):
		x = float(self.at_end(y, z, -1)[0])
		a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
		k = (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** -0.25
		rows = []
		for q, d in ((1.0, 0.03), (1.0, -0.035), (0.8, -0.035), (0.78, 0.03), (0.02, 0.03)):
			rows.append(np.stack([np.full(16, x + d), y + np.cos(a) * k * ry * q, z + np.sin(a) * k * rz * q], -1))
		from clay import grid_mesh
		o = grid_mesh(np.array(rows[:3]), True)
		mid = np.array([x, y, z])
		if ((o.v - mid) * V(0, 1, 1) * o.n)[:32].sum() < 0:
			o.f, o.n = o.f[:, ::-1], -o.n
		i = grid_mesh(np.array(rows[2:]), True)
		if i.n[-16:, 0].sum() > 0:
			i.f, i.n = i.f[:, ::-1], -i.n
		self.pair(mat, o)
		self.pair("line", i)

	def skin(self, tris=4200, step=0.02, **k):
		return self.build(tris=tris, step=step, **k)


# ————————————————————— Emblèmes —————————————————————

def _ngon(n, r, a0=0.0, sx=1.0, sy=1.0, at=(0, 0)):
	a = np.linspace(0, 2 * np.pi, n, endpoint=False) + a0
	return np.stack([at[0] + np.cos(a) * r * sx, at[1] + np.sin(a) * r * sy], -1)


def _loz(x, r, t):
	return (_ngon(4, r, 0, 0.8, 1.0, (x, 0)), _ngon(4, r - t, 0, 0.8, 1.0, (x, 0)))


def _drop(k):
	"""Goutte debout, pointe en haut."""
	a = np.linspace(np.radians(150), np.radians(390), 18)
	return np.concatenate([[(0.0, 1.25 * k + 0.05)], np.stack([np.cos(a) * 0.8 * k, np.sin(a) * 0.8 * k - 0.35], -1)])


BADGES = {
	# Haneul : une vague dans un galet.
	"haneul": [(_ngon(20, 1.0, 0, 1.35, 0.72), _ngon(20, 1.0, 0, 1.14, 0.54)), (np.array([(-0.95, -0.12), (-0.4, 0.2), (0.0, 0.02), (0.42, -0.2), (0.95, 0.12), (0.42, 0.06), (0.0, 0.28), (-0.4, 0.46)]), None)],
	# Kessler : trois losanges enchaînés.
	"kessler": [_loz(-1.15, 0.95, 0.24), _loz(0.0, 0.95, 0.24), _loz(1.15, 0.95, 0.24)],
	# Rivoire : une goutte évidée.
	"rivoire": [(_drop(1.0), _drop(0.6))],
	# Belfort : un écu barré.
	"belfort": [(np.array([(-0.8, 0.9), (-0.8, -0.2), (0.0, -1.05), (0.8, -0.2), (0.8, 0.9)]), np.array([(-0.58, 0.68), (-0.58, -0.1), (0.0, -0.74), (0.58, -0.1), (0.58, 0.68)])), (np.array([(-0.5, 0.1), (-0.5, -0.12), (0.5, 0.3), (0.5, 0.52)]), None)],
	# Dunav : deux vagues l'une sur l'autre.
	"dunav": [(np.array([(-1.4, b), (-0.7, b + 0.34), (0.0, b), (0.7, b + 0.34), (1.4, b), (1.4, b + 0.26), (0.7, b + 0.6), (0.0, b + 0.26), (-0.7, b + 0.6), (-1.4, b + 0.26)]), None) for b in (-0.62, -0.02)],
	# Sterner : une montagne dans un anneau.
	"sterner": [(_ngon(24, 1.0), _ngon(24, 0.82)), (np.array([(-0.72, -0.42), (-0.2, 0.42), (0.02, 0.1), (0.24, 0.3), (0.72, -0.42)]), None)],
	# Cinghiale : deux défenses.
	"cinghiale": [(np.array([(-0.75, 0.95), (-0.75, -0.25), (0.0, -1.1), (0.75, -0.25), (0.75, 0.95), (0.35, 0.2), (0.0, -0.35), (-0.35, 0.2)]), None)],
	# Copine : un petit sourire.
	"minot": [(np.array([(-1.1, 0.25), (-0.6, -0.35), (0.0, -0.55), (0.6, -0.35), (1.1, 0.25), (0.6, -0.05), (0.0, -0.22), (-0.6, -0.05)]), None)],
}


def _ccw(p):
	x, y = p[:, 0], p[:, 1]
	return p if (x * np.roll(y, -1) - np.roll(x, -1) * y).sum() > 0 else p[::-1]


def prism(poly, inner, z0, z1, bevel=0.0):
	"""Plaque : contour (a, b), trou éventuel, de z0 à z1 (face vers +z) ; bevel : chanfrein du dessus."""
	poly = _ccw(np.asarray(poly, float))
	loops = [poly] + ([_ccw(np.asarray(inner, float))[::-1]] if inner is not None else [])
	top = []
	for lp in loops:
		q = lp
		if bevel:
			e = np.roll(lp, -1, 0) - np.roll(lp, 1, 0)
			e /= np.maximum(np.linalg.norm(e, axis=1), 1e-9)[:, None]
			q = lp - np.stack([e[:, 1], -e[:, 0]], -1) * bevel
		top.append(q)
	pts = np.concatenate(top)
	tri = tessellate_polygon([[Vector((a, b, 0)) for a, b in lp] for lp in top])
	tv = np.concatenate([pts, np.full((len(pts), 1), z1)], 1)
	tf = np.array(tri)
	c = np.cross(tv[tf[:, 1]] - tv[tf[:, 0]], tv[tf[:, 2]] - tv[tf[:, 0]])[:, 2]
	tf[c < 0] = tf[c < 0][:, ::-1]
	ms = [Mesh(tv, tf, np.tile(V(0, 0, 1), (len(tv), 1)))]
	for lp, q in zip(loops, top):
		for i in range(len(lp)):
			j = (i + 1) % len(lp)
			a = np.array([[*lp[i], z0], [*lp[j], z0], [*q[j], z1], [*q[i], z1]])
			d = lp[j] - lp[i]
			nr = V(d[1], -d[0], 0.6 * (bevel > 0) * np.linalg.norm(d))
			nr /= max(np.linalg.norm(nr), 1e-9)
			ms.append(Mesh(a, [(0, 1, 2), (0, 2, 3)], np.tile(nr, (4, 1))))
	return join(*ms)


# ————————————————————— Jantes —————————————————————

def _spin(m, deg):
	"""Plaque (rayon, travers, épaisseur) → jante, face vers +y, tournée de deg autour de l'axe."""
	v = np.stack([m.v[:, 0], m.v[:, 2], m.v[:, 1]], -1)
	n = np.stack([m.n[:, 0], m.n[:, 2], m.n[:, 1]], -1)
	return turned(Mesh(v, m.f[:, ::-1], n), "y", deg)


def rim(r, w, q, spokes, n, face="alloy", side="gunmetal", dish=0.35, seg=26, hub=0.2, cap="gloss", lip="alloy", tyre_seg=22, bowl="gloss", nuts=5):
	"""Roue récente : pneu, jante creuse, n fois les branches spokes [(contour (rayon, travers) en part de q, matière, avancée)]."""
	from vehicles import tyre
	h = w / 2
	R = r * q
	p = [("rubber", tyre(r, w, R, tyre_seg)), ("trim", lathe([(0.004, -h * 0.55), (R, -h * 0.6)], 10, axis="y"))]
	# Fond sombre et disque de frein.
	p.append((bowl, lathe([(R * 0.985, h * 0.85), (R * 0.95, -h * 0.1), (R * 0.6, -h * 0.25), (0.004, -h * 0.25)], seg, axis="y")))
	p.append(("alloy", lathe([(R * 0.66, -h * 0.2), (R * 0.65, -h * 0.08), (R * 0.3, -h * 0.08)], 20, axis="y")))
	p.append((lip, lathe([(R * 1.0, h * 0.72), (R * 1.015, h * 0.95), (R * 0.985, h * 1.0), (R * 0.95, h * 0.9), (R * 0.93, h * 0.45)], seg, axis="y")))
	for k in range(n):
		for poly, mat, out in spokes:
			P = np.asarray(poly, float) * R
			m = prism(P, None, h * (dish - 0.3), h * out, R * 0.018)
			# Branches un peu creusées vers le moyeu.
			m.v[:, 2] -= np.where(m.v[:, 2] > h * dish, (1 - np.clip(np.hypot(m.v[:, 0], m.v[:, 1]) / R, 0, 1)) * h * 0.18, 0)
			p.append((mat or face, _spin(m, 360.0 * k / n)))
	p.append((side, lathe([(R * hub * 1.25, h * 0.3), (R * hub * 1.2, h * 0.72), (R * hub, h * 0.8), (0.004, h * 0.8)], 16, axis="y")))
	p.append((cap, lathe([(R * hub * 0.62, h * 0.7), (R * hub * 0.58, h * 0.88), (0.004, h * 0.9)], 12, axis="y")))
	for i in range(nuts):
		a = 2 * np.pi * (i + 0.5) / nuts
		p.append(("chrome", lathe([(R * 0.024, h * 0.6), (0.002, h * 0.86)], 5, (np.cos(a) * R * hub * 0.86, 0, np.sin(a) * R * hub * 0.86), "y")))
	return p
