# Les habitants « trois formes » (étape 40, parcours témoin) : l'agent, le Chapeau-Melon, le marchand et trois
# passants. Mêmes règles que le héros (people.py, qui appelle ce module) : grandes masses lisses, cinq couleurs au
# plus, un seul accessoire de rôle, porté sur la tête ou les épaules. Repère : x devant, y à sa gauche, z en haut.
from types import SimpleNamespace

from clay import *  # noqa: F403
import figures as F
from figures import sph, scalp, put, PARTS, CRANIUM, above, below, front, pair, BODIES, BLO, BHI


def chest_of(bk):
	body = profile(BODIES[bk], 2.2)
	arms = mirror(cone((0, 0.12, 0.76), (0.0, F.SH_Y + 0.004, F.SH_Z - 0.012), 0.066, 0.05))
	return body, union(body, arms, k=0.05)


def slab(p0, half, r, k=None):
	return box(p0, half, r) if k is None else box(p0, half, r, k)


# ————————————————————— Bustes —————————————————————

def tailor(bk):
	"""Les outils du tailleur pour une carrure : le corps, et de quoi l'habiller."""
	t = SimpleNamespace()
	body, chest = chest_of(bk)
	S = lambda f, tris=900, step=0.0105, lo=BLO, hi=BHI: sculpt(f, lo, hi, step, tris)

	def wear(t0, hem, flare=0.0, top=0.862, z0=0.6, k=0.026, base=None):
		g = base or chest
		f = lambda p: g(np.concatenate([p[..., :2], np.maximum(p[..., 2:], 0.375)], -1)) - t0 - flare * np.clip((z0 - p[..., 2]) / max(0.05, z0 - hem), 0, 1.4) ** 1.4
		return both(both(f, above(hem), k), below(top), 0.012)

	def ring(z, h, t, k=0.014):
		return both(shell(body, -0.01, t), lambda p: np.abs(p[..., 2] - z) - h, k)
	pelvis = union(both(grow(body, 0.012), below(0.47), 0.01), mirror(sphere((0, 0.078, 0.35), 0.082)), k=0.03)
	near = [F.HEAD_A.mirrored().moved(0, 0, 1.1)]
	t.body, t.chest, t.S, t.wear, t.ring, t.pelvis = body, chest, S, wear, ring, pelvis
	t.P = lambda: ("pants", S(pelvis, 340))
	t.neck = lambda: ("skin", S(union(cone((-0.012, 0, 0.77), (-0.02, 0, 0.93), 0.066, 0.068), both(body, above(0.72)), k=0.03), 220))
	t.done = lambda name, pieces: put("torso_%s_%s_c" % (name, bk), pieces, near, 0.2, 0.8)
	t.at = lambda f, y, z: hit(f, np.array([float(y)]), np.array([float(z)]))[0]
	t.collar = lambda R=0.108, r=0.026, z=0.845: both(cut(torus((-0.012, 0, z), R, r, (0.26, 0, 1), 0.98, 1.1), lambda p: np.maximum(np.abs(p[..., 1]) - 0.03, 0.03 - p[..., 0]), 0.012), below(0.9), 0.01)
	return t


def torsos(bk):
	t = tailor(bk)
	body, chest, S, wear, ring, P, done, at, collar = t.body, t.chest, t.S, t.wear, t.ring, t.P, t.done, t.at, t.collar
	neck = t.neck()

	# — Agent : chemise épaisse, gros ceinturon et son étui, insigne, cravate, radio à l'épaule gauche.
	sh = wear(0.03, 0.37, 0.018)
	waist = ring(0.43, 0.026, 0.047)
	bx = at(waist, 0, 0.43)[0]
	side = lambda y: at(lambda p: waist(np.stack([p[..., 1], p[..., 0], p[..., 2]], -1)), 0.0, 0.43)[0]
	w = abs(side(1))
	hol = union(box((-0.02, -w - 0.018, 0.375), (0.034, 0.02, 0.055), 0.018), box((-0.02, -w - 0.018, 0.425), (0.024, 0.024, 0.02), 0.01), k=0.01)
	pouch = box((0.02, w + 0.012, 0.42), (0.036, 0.02, 0.034), 0.014)
	r0 = at(sh, 0.115, 0.765)
	rad = box(r0 + V(0.002, 0, 0), (0.022, 0.026, 0.038), 0.01)
	tip = r0 + V(-0.004, 0.014, 0.03)
	done("uniform", [("cloth", S(union(sh, collar(), k=0.008), 1050)), ("leather", S(waist, 420, 0.0095)), ("leather", S(union(hol, pouch), 380, 0.0095)),
		("metal", sculpt(box((bx + 0.004, 0, 0.43), (0.012, 0.034, 0.026), 0.008), (bx - 0.05, -0.06, 0.38), (bx + 0.05, 0.06, 0.48), 0.0075, 120)),
		("tie", stroke(sh, [(0, 0.82), (0, 0.7), (0, 0.53)], 0.027, 0.014, 0.002, 10, 7, (0.6, 0.9))),
		("metal", dab(sh, 0.085, 0.675, 0.028, 0.032, 0.013, 0.002, seg=14, rings=3, shape=lambda a: 1 + 0.1 * np.cos(5 * a))),
		("shiny", sculpt(union(rad, cone(tip, tip + V(-0.01, 0.004, 0.06), 0.008, 0.006), k=0.004), tuple(r0 - 0.08), tuple(r0 + 0.12), 0.0085, 260)), neck, P()])

	# — Chapeau-Melon : veste croisée aux épaules larges, grands revers, plastron clair, cravate bordeaux.
	su = wear(0.038, 0.33, 0.03)
	vee = lambda p: np.maximum((np.abs(p[..., 1]) - 0.36 * (p[..., 2] - 0.6)) * 0.9, 0.03 - p[..., 0])
	split = lambda p: np.maximum(np.maximum((np.abs(p[..., 1] + 0.02) - 0.004 - 0.4 * np.maximum(0.43 - p[..., 2], 0)) * 0.85, 0.02 - p[..., 0]), p[..., 2] - 0.44)
	inn = wear(0.014, 0.42, 0.0)
	lap = [("rib", stroke(su, [(s * 0.1, 0.835), (s * 0.108, 0.74), (s * 0.03, 0.6)], 0.036, 0.013, 0.002, 12, 5, (0.8, 0.3))) for s in (1, -1)]
	kx = at(inn, 0, 0.815)
	done("suit", [("cloth", S(cut(cut(su, vee, 0.012), split, 0.016), 1300)), ("white", S(inn, 300)), ("rib", S(collar(0.112, 0.024, 0.848), 200))] + lap
		+ [("tie", stroke(inn, [(0, 0.82), (0, 0.7), (0, 0.6)], 0.032, 0.016, 0.004, 9, 7, (0.5, 0.9))), ("tie", sculpt(ellipsoid(kx + V(0.008, 0, 0), (0.022, 0.03, 0.022)), tuple(kx - 0.05), tuple(kx + 0.05), 0.009, 90))]
		+ [("metal", dab(su, y, z, 0.0155, 0.0155, 0.01, 0.001, seg=12, rings=2)) for z in (0.535, 0.465) for y in (0.048, -0.048)] + [neck, P()])

	# — Marchand : chemise aux manches roulées, grand tablier noué, torchon sur l'épaule gauche.
	ap_s = wear(0.022, 0.37, 0.012)
	apron = both(wear(0.042, 0.2, 0.055, top=0.735), lambda p: np.maximum(0.035 - p[..., 0], np.abs(p[..., 1]) - np.interp(p[..., 2], [0.2, 0.5, 0.56, 0.74], [0.4, 0.4, 0.13, 0.105])), 0.022)
	straps = [("apron", stroke(ap_s, [(s * 0.085, 0.73), (s * 0.09, 0.79), (s * 0.078, 0.84)], 0.018, 0.012, 0.001, 7, 5, (1, 1))) for s in (1, -1)]
	pocket = dab(apron, 0, 0.46, 0.085, 0.06, 0.016, 0.001, seg=22, rings=3, shape=lambda a: (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** -0.25)
	back = 0.055 + max(k[1] for k in BODIES[bk])
	knot = union(ellipsoid((-back + 0.02, 0.05, 0.5), (0.02, 0.05, 0.03)), ellipsoid((-back + 0.02, -0.05, 0.5), (0.02, 0.05, 0.03)), sphere((-back + 0.015, 0, 0.5), 0.022), k=0.01)
	fr, bk_ = at(chest, 0.112, 0.64), 0.1
	drape = F_ribbon([(fr[0] + 0.075, 0.115, 0.6), (fr[0] + 0.07, 0.118, 0.8), (0.03, 0.12, 0.915), (-0.05, 0.12, 0.89), (-0.18 - 0.02, 0.118, 0.8), (-0.185, 0.115, 0.66)], 0.056, 0.0125)
	done("apron", [("cloth", S(union(ap_s, collar(), k=0.008), 900)), ("apron", S(apron, 900)), ("apron", pocket), ("apron", S(knot, 220))] + straps + [("towel", drape), neck, P()])

	# — Robe : corsage simple, jupe en cloche à cinq gros plis, ceinture.
	bod = wear(0.018, 0.46, 0.0)
	w0 = {"m": 0.15, "b": 0.205, "f": 0.122}[bk]

	def skirt(p):
		k = np.clip((0.51 - p[..., 2]) / 0.31, 0, 1.1)
		a = np.arctan2(p[..., 1], p[..., 0])
		R = w0 + (0.27 - w0 * 0.2) * (1 - (1 - np.clip(k, 0, 1)) ** 1.6) * 0.86 + 0.012 * k * np.cos(a * 5)
		return both(lambda q: (np.sqrt((q[..., 0] * 1.05) ** 2 + q[..., 1] ** 2) - R) * 0.75, lambda q: np.maximum(0.205 - q[..., 2], q[..., 2] - 0.51), 0.02)(p)
	hollow = lambda p: np.maximum(skirt(p + V(0, 0, 0.03)) + 0.022, p[..., 2] - 0.3)
	done("dress", [("cloth", S(union(bod, collar(0.1, 0.022), k=0.008), 700)), ("cloth", S(cut(skirt, hollow, 0.006), 1300, 0.0115)), ("rib", S(ring(0.492, 0.022, 0.036), 320)), neck,
		("skin", S(both(grow(body, 0.004), below(0.44)), 160))])

	# — Manteau d'hiver : une cloche, un col relevé, deux boutons.
	co = wear(0.044, 0.2, 0.062, z0=0.62)
	gap = lambda p: np.maximum(np.maximum(np.abs(p[..., 1]) - 0.005 - 0.2 * np.maximum(0.36 - p[..., 2], 0), 0.02 - p[..., 0]), p[..., 2] - 0.4)
	line = stroke(co, [(0.0, 0.8), (0.0, 0.6), (0.0, 0.4)], 0.008, 0.008, 0.0, 8, 4, (1, 1))
	big = both(torus((-0.01, 0, 0.85), 0.122, 0.044, (0.24, 0, 1), 0.98, 1.1), below(0.915), 0.012)
	big = cut(big, lambda p: np.maximum(np.abs(p[..., 1]) - 0.028, 0.03 - p[..., 0]), 0.018)
	done("coat", [("cloth2", S(cut(co, gap, 0.012), 1500, 0.0115)), ("belt2", S(big, 420)), ("belt2", line)] + [("button", dab(co, 0.04, z, 0.0175, 0.0175, 0.012, 0.001, seg=12, rings=2)) for z in (0.7, 0.58, 0.46)]
		+ [("belt2", stroke(co, [(s * 0.1, 0.44), (s * 0.17, 0.45)], 0.018, 0.012, 0.001, 6, 5, (0.9, 0.9))) for s in (1, -1)] + [neck, P()])

	# — Sweat : gros volume, capuche posée dans le dos, poche ventrale, bord-côte.
	hd = wear(0.042, 0.375, 0.022)
	hood = cut(union(ellipsoid((-0.12, 0, 0.83), (0.115, 0.165, 0.085)), torus((-0.015, 0, 0.862), 0.112, 0.042, (0.35, 0, 1), 0.95, 1.1), k=0.05), ellipsoid((-0.04, 0, 0.955), (0.115, 0.1, 0.09)), 0.03)
	hood = cut(hood, lambda p: np.maximum(np.abs(p[..., 1]) - 0.02, 0.05 - p[..., 0]), 0.02)
	hem = both(grow(hd, 0.007), lambda p: np.abs(p[..., 2] - 0.4) - 0.024, 0.012)
	belly = dab(hd, 0, 0.52, 0.11, 0.062, 0.02, 0.001, seg=22, rings=3, shape=lambda a: (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** -0.25 * np.where(np.sin(a) > 0.2, 1 - 0.28 * np.abs(np.cos(a)), 1))
	cords = [("white", tube(bezier([at(hd, s * 0.045, 0.83) + V(0.02, 0, 0), at(hd, s * 0.052, 0.76) + V(0.014, 0, 0), at(hd, s * 0.046, 0.68) + V(0.012, 0, 0)], 6), 0.01, 6)) for s in (1, -1)]
	done("hoodie", [("cloth", S(hd, 950)), ("cloth", S(hood, 520)), ("rib", S(hem, 320)), ("cloth", belly), neck, P()] + cords)


def F_ribbon(pts, w, t, n=17, seg=12):
	"""Torchon posé sur une épaule : une bande de largeur constante qui suit pts (dans un plan x-z)."""
	c = bezier(pts, n)
	d = np.gradient(c, axis=0)
	d /= length(d)[:, None]
	a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	flat = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.5
	thick = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.8
	rows = []
	for i in range(n):
		side = V(0, 1, 0)
		out = np.cross(d[i], side)
		out /= np.linalg.norm(out)
		rows.append(c[i] + side * (flat * w)[:, None] + out * (thick * t)[:, None])
	rows = [np.repeat(rows[0].mean(0)[None], seg, 0)] + rows + [np.repeat(rows[-1].mean(0)[None], seg, 0)]
	m = grid_mesh(np.array(rows), True)
	mid = m.v - np.repeat(np.array([r_.mean(0) for r_ in rows]), seg, 0)
	if (m.n * mid).sum() < 0:
		m.f, m.n = m.f[:, ::-1], -m.n
	return m


# ————————————————————— Bras, jambes, chaussures —————————————————————

def hand_of():
	c = V(0.03, 0.006, -0.172)
	palm = union(ellipsoid(c, (0.05, 0.036, 0.05)), ellipsoid(c + V(0.004, 0.012, -0.042), (0.046, 0.036, 0.034)), k=0.02)
	grooves = union(*[cone(c + V(dx, -0.034, -0.02), c + V(dx, 0.0, -0.086), 0.0045, 0.0045) for dx in (-0.014, 0.012)], k=0.001)
	return union(cut(palm, grooves, 0.008), cone(c + V(0.036, 0.004, 0.014), c + V(0.056, 0.026, -0.022), 0.019, 0.0165), k=0.012)


def limbs():
	A = lambda f, tris, lo=(-0.13, -0.13, -0.3), hi=(0.13, 0.13, 0.12), step=0.0085, mask=None: sculpt(f, lo, hi, step, tris, mask)
	red = lambda p: 0.4 * np.exp(-((p[..., 2] + 0.225) / 0.03) ** 2)

	def sides(name, pieces):
		put(name + "_r_c", pieces, (), 0.12, 0.7)
		PARTS[name + "_l_c"] = [(m, x.mirrored()) for m, x in PARTS[name + "_r_c"]]
	arm = cone((0, 0, 0), (0.026, 0.004, -0.14), 0.052, 0.034)
	bare = A(union(arm, hand_of(), k=0.016), 640, (-0.09, -0.09, -0.31), (0.13, 0.09, 0.07), 0.0072, red)
	sides("fore_bare", [("skin", bare)])
	roll = both(union(cone((0.0, 0, 0.02), (0.012, 0.002, -0.05), 0.079, 0.071), sphere((0, 0, 0.0), 0.078), k=0.01), lambda p: np.maximum(-0.056 - p[..., 2], p[..., 2] - 0.07), 0.018)
	sides("fore_roll", [("skin", bare), ("rib", A(roll, 260))])
	puff = both(cone((0, 0.004, 0.0), (0, -0.012, -0.095), 0.078, 0.08), above(-0.085), 0.016)
	sides("upper_short", [("cloth", A(puff, 260)), ("skin", A(cone((0, -0.006, -0.05), (0, -0.018, -0.146), 0.054, 0.04), 180))])
	Lg = lambda f, tris, step=0.009: sculpt(f, (-0.14, -0.14, -0.26), (0.2, 0.14, 0.12), step, tris)
	put("thigh_bare_c", [("skin", Lg(cone((0, 0, 0.0), (0.003, 0, -0.17), 0.068, 0.056), 200))], dist=0.1, strength=0.6)
	put("shin_bare_c", [("skin", Lg(union(cone((0, 0, 0.0), (-0.002, 0, -0.15), 0.055, 0.042), ellipsoid((-0.01, 0, -0.06), (0.05, 0.05, 0.06)), k=0.02), 240))], dist=0.1, strength=0.6)
	shoes()


def shoes():
	G = -0.19
	S = lambda f, tris, step=0.0082: sculpt(f, (-0.13, -0.12, -0.2), (0.22, 0.12, 0.0), step, tris)

	def slab(z0, z1, g, k, x1=0.112):
		def foot(p):
			x, y = p[..., 0], p[..., 1]
			t = np.clip((x + 0.02) / x1, 0, 1)
			return np.sqrt((x + 0.02 - t * x1) ** 2 + y ** 2) - (0.051 + 0.011 * t) - g
		return both(foot, lambda p: np.maximum(z0 - p[..., 2], p[..., 2] - z1), k)
	low = union(ellipsoid((0.082, 0, -0.156), (0.085, 0.06, 0.044)), ellipsoid((-0.018, 0, -0.148), (0.056, 0.054, 0.058)), k=0.04)
	put("shoe_dress_c", [("shoe", S(both(low, above(-0.176), 0.006), 420)), ("welt", S(slab(G, -0.17, 0.003, 0.008), 220))], dist=0.08, strength=0.7)
	flat = cut(union(ellipsoid((0.08, 0, -0.164), (0.08, 0.056, 0.036)), ellipsoid((-0.018, 0, -0.156), (0.054, 0.052, 0.044)), k=0.04), ellipsoid((0.02, 0, -0.1), (0.062, 0.042, 0.06)), 0.012)
	put("shoe_flat_c", [("shoe", S(both(flat, above(-0.18), 0.006), 460)), ("skin", S(union(ellipsoid((0.04, 0, -0.158), (0.07, 0.044, 0.028)), cone((-0.008, 0, -0.15), (-0.004, 0, -0.1), 0.042, 0.04), k=0.03), 220)),
		("welt", S(slab(G, -0.176, 0.0, 0.006), 180))], dist=0.08, strength=0.7)
	boot = union(ellipsoid((0.084, 0, -0.146), (0.084, 0.066, 0.056)), cone((-0.012, 0, -0.14), (-0.006, 0, -0.07), 0.062, 0.066), k=0.04)
	put("shoe_boot_c", [("shoe", S(both(both(boot, above(-0.168), 0.006), below(-0.058), 0.012), 520)), ("welt", S(slab(G, -0.158, 0.008, 0.01), 240))], dist=0.08, strength=0.7)


# ————————————————————— Cheveux et chapeaux —————————————————————

LO, HI = (-0.5, -0.5, -0.4), (0.56, 0.5, 0.78)


def style(name, pieces):
	put("hair_%s_c" % name, pieces, [F.HEAD_A], dist=0.16, strength=0.9)


def mass(f, tris, step=0.0115):
	return sculpt(f, F.HBOX[0], F.HBOX[1], step, tris, soft=0.018)


def under(long):
	"""Ce qui dépasse d'un chapeau : la nuque en quelques masses, deux tempes ; ou deux gros pans aux épaules."""
	L = []
	if long:
		for s in (1, -1):
			# Au ras de la joue devant, plus fourni derrière, le bout qui rentre sous la mâchoire.
			for az, r, z1 in ((86, 0.062, -0.27), (108, 0.082, -0.32), (134, 0.09, -0.34), (163, 0.092, -0.35)):
				x0, y0, _ = sph(s * az, 0, 1.03)
				L.append(lock([sph(s * az, 8, 0.96), (x0 * 1.04, y0 * 1.04, -0.03), (x0 * 1.05, y0 * 1.05, -0.17), (x0 * 0.82, y0 * 0.82, z1)], r, n=9, tip=0.24, peak=0.45))
	else:
		for az in (112, 146, 180, 214, 248):
			L.append(lock([sph(az, 20, 1.0), sph(az, 0, 1.1), sph(az + 4, -26, 1.07), sph(az + 6, -42, 1.12)], 0.084, n=9, tip=0.16))
		for s in (1, -1):
			L.append(lock([sph(s * 84, 24, 1.0), sph(s * 86, 4, 1.07), sph(s * 84, -12, 1.02)], 0.04, n=7, tip=0.2))
	return union(*L, k=0.035 if long else 0.02)


def hats():
	S = lambda f, tris, step=0.0112: sculpt(f, LO, HI, step, tris)
	tilt = lambda f, deg, z=0.12: (lambda p: f((p - V(0, 0, z)) @ rot("y", -deg).T + V(0, 0, z)))
	loose = {"": mass(under(False), 800), "_long": mass(under(True), 900)}

	def hat(name, pieces):
		for suffix, h in loose.items():
			style(name + suffix, [("hair", Mesh(h.v, h.f, h.n))] + [(m, Mesh(x.v, x.f, x.n, x.mask)) for m, x in pieces])

	# Casquette d'agent : un gros plateau crème qui se lit de loin, bandeau et visière sombres, un écusson.
	top = union(both(ellipsoid((-0.02, 0, 0.27), (0.35, 0.345, 0.105)), above(0.2), 0.04), ellipsoid((0.05, 0, 0.3), (0.25, 0.26, 0.085)), k=0.05)
	band = both(ellipsoid((-0.012, 0, 0.1), (0.304, 0.31, 0.6)), both(above(0.105), below(0.225), 0.012), 0.012)
	badge = sculpt(ellipsoid((0.318, 0, 0.232), (0.02, 0.045, 0.055)), (0.26, -0.08, 0.15), (0.38, 0.08, 0.32), 0.0085, 160)
	hat("police", [("cloth", S(tilt(top, 7), 620)), ("cloth2", S(tilt(band, 7), 420)), ("shiny", S(tilt(both(ellipsoid((0.175, 0, 0.155), (0.215, 0.25, 0.034)), front(0.17), 0.014), -9), 300)), ("metal", badge)])
	# Melon : une grosse calotte ronde, un bord roulé épais, un ruban large.
	dome = both(ellipsoid((-0.012, 0, 0.18), (0.29, 0.298, 0.285)), above(0.16), 0.02)

	def rolled(p):
		r = np.sqrt((p[..., 0] + 0.012) ** 2 + p[..., 1] ** 2)
		a = np.arctan2(p[..., 1], p[..., 0])
		h = 0.16 + 0.06 * np.sin(a) ** 2 * np.clip((r - 0.28) * 8, 0, 1) - 0.02 * np.cos(a) ** 2 * np.clip((r - 0.28) * 8, 0, 1)
		return union(lambda q: np.sqrt(np.maximum(np.abs(r - 0.31) - 0.062, 0) ** 2 + (q[..., 2] - h) ** 2) - 0.016, lambda q: np.sqrt((r - 0.376) ** 2 + (q[..., 2] - h - 0.006) ** 2) - 0.024, k=0.014)(p)
	rib = both(shell(ellipsoid((-0.012, 0, 0.18), (0.29, 0.298, 0.3)), -0.02, 0.012), both(above(0.18), below(0.262), 0.012), 0.008)
	hat("bowler", [("hat", S(tilt(union(dome, rolled, k=0.014), 5), 1250)), ("band", S(tilt(rib, 5), 420))])
	# Béret : une galette bien ronde, posée de travers, sa petite queue.
	b_ = union(ellipsoid((-0.055, 0.05, 0.245), (0.335, 0.345, 0.1)), ellipsoid((-0.01, 0, 0.165), (0.276, 0.284, 0.075)), k=0.05)
	b_ = union(b_, cone((-0.09, 0.06, 0.32), (-0.105, 0.075, 0.385), 0.02, 0.014), k=0.01)
	turn = lambda p: b_((p - V(0, 0, 0.2)) @ rot("x", 9) @ rot("y", 8) + V(0, 0, 0.2))
	hat("beret", [("cloth2", S(turn, 760)), ("rib", S(both(shell(ellipsoid((-0.012, 0, 0.1), (0.29, 0.297, 0.5)), -0.02, 0.006), both(above(0.115), below(0.165), 0.01), 0.008), 320))])


def hairs():
	# Couronne du marchand : six grosses masses, le crâne luit au-dessus.
	L = []
	for s in (1, -1):
		for az, r in ((88, 0.078), (122, 0.092), (160, 0.096)):
			L.append(lock([sph(s * az, 26, 1.0), sph(s * (az + 4), 6, 1.16), sph(s * (az + 10), -18, 1.13), sph(s * (az + 14), -34, 1.04)], r, n=9, tip=0.3))
	style("bald", [("hair", mass(union(*L, k=0.024), 1100))])
	# Chignon : cheveux tirés, une boule au sommet, une grande mèche sur le front.
	ball = sph(180, 68, 1.36)
	L = [lock([sph(34, 62, 1.02), sph(12, 54, 1.24), sph(-16, 36, 1.24), sph(-48, 12, 1.12)], 0.09, n=11, tip=0.14),
		lock([sph(34, 62, 1.02), sph(46, 48, 1.2), sph(58, 24, 1.18), sph(62, 2, 1.1)], 0.074, n=10, tip=0.14)]
	for az in (92, 128, 164, 200, 236, 270):
		L.append(lock([sph(az, 72, 1.02), sph(az, 40, 1.17), sph(az, 6, 1.14), sph(az, -28, 1.04)], 0.1, n=11, tip=0.3))
	style("bun", [("hair", mass(union(scalp(0.026), *L, ellipsoid(ball, (0.115, 0.12, 0.105)), k=0.024), 1900))])
	# Boucles : une quinzaine de grosses boules.
	L = [sphere(sph(az, el, 1.16), r) for az, el, r in ((0, 78, 0.12), (24, 50, 0.105), (-26, 52, 0.11), (0, 40, 0.09), (62, 42, 0.11), (-64, 40, 0.11), (96, 20, 0.11), (-96, 20, 0.11), (100, 54, 0.12), (-102, 54, 0.12),
		(140, 40, 0.12), (-140, 40, 0.12), (180, 58, 0.125), (180, 22, 0.12), (128, 0, 0.1), (-128, 0, 0.1), (164, -14, 0.1), (-164, -14, 0.1))]
	style("curly", [("hair", mass(union(scalp(0.026), *L, k=0.02), 1900))])


# ————————————————————— Petits objets tenus en main —————————————————————

def things():
	"""Origine : le creux de la main."""
	S = lambda f, tris, r=0.16, step=0.009: sculpt(f, (-r, -r, -r), (r, r, r), step, tris)
	rag = bump(ellipsoid((0.02, 0, -0.03), (0.095, 0.085, 0.02)), lambda p: 0.006 * np.sin(p[..., 0] * 60 + p[..., 1] * 34))
	put("rag_0", [("cloth", S(rag, 260))], dist=0.1, strength=0.6)
	# Liasse de billets, un peu en éventail.
	notes = [box((0.03 + 0.004 * i, 0.0, -0.02 + 0.011 * i), (0.062, 0.034, 0.004), 0.003, rot("z", -9 + 9 * i)) for i in range(3)]
	put("notes_0", [("note", S(union(*notes), 300, 0.12, 0.007)), ("band", S(box((0.03, 0, -0.009), (0.012, 0.038, 0.0195), 0.004), 90, 0.12, 0.008))], dist=0.1, strength=0.6)
	# Pied-de-biche : la main tient le milieu, le bec part vers l'avant.
	bar = union(*[cone(a, b, 0.017, 0.017) for a, b in (((-0.2, 0, 0.0), (0.2, 0, 0.0)), ((0.2, 0, 0.0), (0.262, 0, 0.03)), ((-0.2, 0, 0.0), (-0.235, 0, 0.05)))],
		box((0.285, 0, 0.044), (0.034, 0.026, 0.008), 0.006, rot("y", -26)), k=0.012)
	put("crowbar_0", [("shiny", sculpt(bar, (-0.3, -0.06, -0.06), (0.36, 0.06, 0.12), 0.0075, 420)),
		("band", sculpt(cone((-0.09, 0, 0), (0.05, 0, 0), 0.024, 0.024), (-0.14, -0.05, -0.05), (0.1, 0.05, 0.05), 0.008, 120))], dist=0.1, strength=0.5)
	# Sac de butin, en travers du bas du dos (origine : au milieu, contre le dos ; il s'épaissit vers -x) et sa sangle.
	sack = bump(union(ellipsoid((-0.115, 0, 0), (0.125, 0.25, 0.115)), ellipsoid((-0.1, 0.17, -0.01), (0.1, 0.1, 0.1)), ellipsoid((-0.1, -0.17, -0.01), (0.1, 0.1, 0.1)), k=0.07),
		lambda p: 0.007 * np.sin(p[..., 1] * 34 + p[..., 2] * 22) * np.cos(p[..., 2] * 30))
	L = (-0.34, -0.36, -0.2)
	put("lootbag_0", [("canvas", sculpt(sack, L, (0.08, 0.36, 0.2), 0.013, 1300)),
		("leather", sculpt(union(both(shell(sack, -0.006, 0.008), lambda p: np.abs(np.abs(p[..., 1]) - 0.105) - 0.02, 0.006),
			ellipsoid((-0.13, 0, 0.128), (0.02, 0.06, 0.016)), k=0.004), L, (0.08, 0.36, 0.2), 0.0105, 520))], dist=0.2, strength=0.8)
	# Sachet de papier, le haut roulé.
	bag = union(box((0.03, 0, -0.085), (0.052, 0.04, 0.075), 0.02), box((0.03, 0, 0.0), (0.056, 0.026, 0.016), 0.012), k=0.012)
	put("paperbag_0", [("paper", S(bag, 420, 0.2)), ("band", S(both(shell(box((0.03, 0, -0.085), (0.052, 0.04, 0.075), 0.02), -0.004, 0.004), lambda p: np.abs(p[..., 2] + 0.09) - 0.02, 0.004), 260, 0.2))], dist=0.12, strength=0.7)


# ————————————————————— Visages —————————————————————

def traits(kind):
	"""D'autres humeurs pour le regard en ovales : sourire franc, sourcils détendus, moue."""
	flat = F.face_volume(kind, ears=False, nose_on=False)
	y, z = 0.1, -0.028
	mz = {"a": -0.142, "b": -0.154, "c": -0.15, "d": -0.134, "h": -0.154, "e": -0.174, "j": -0.142}[kind]
	line = lambda pts, w=0.0066: [("mouth", stroke(flat, pts, w, 0.0025, 0.0015, 12, 5, (0.4, 0.3)))]
	put("mouth_setsmile_" + kind, line([(-0.046, mz + 0.01), (-0.018, mz - 0.014), (0.018, mz - 0.014), (0.046, mz + 0.01)]), ao=False)
	put("mouth_setgrim_" + kind, line([(-0.038, mz - 0.012), (0.0, mz + 0.004), (0.038, mz - 0.012)]), ao=False)
	soft = [("brow", m) for m in pair(lambda s: stroke(flat, [(y - 0.05, z + 0.09), (y + 0.002, z + 0.112), (y + 0.056, z + 0.092)], 0.0145, 0.013, 0.001, 12, 7, (0.6, 0.25)))]
	put("brows_setsoft_" + kind, soft, ao=False)
	big = [("brow", m) for m in pair(lambda s: stroke(flat, [(y - 0.058, z + 0.084), (y, z + 0.108), (y + 0.066, z + 0.088)], 0.025, 0.02, 0.001, 12, 7, (0.7, 0.35)))]
	put("brows_setbushy_" + kind, big, ao=False)
	# Moustache du marchand : deux grosses gouttes.
	full = F.face_volume(kind)
	x0 = hit(full, np.zeros(1), np.array([mz + 0.034]))[0][0]
	drop = mirror(lock([(x0 + 0.004, 0.006, mz + 0.034), (x0 + 0.012, 0.05, mz + 0.018), (x0 - 0.02, 0.1, mz + 0.012)], 0.032, n=8, tip=0.2, root=0.8))
	put("beard_moustache_%s_c" % kind, [("hair", sculpt(drop, (0.1, -0.16, mz - 0.06), (0.4, 0.16, mz + 0.1), 0.0085, 420))], [])
