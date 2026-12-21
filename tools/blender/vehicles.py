# Véhicules de Port-Mirabelle, modelés dans Blender par script (aucun modèle importé).
# Lancer : tools/blender/build.sh  (ou : python vehicles.py <sortie.glb> avec le module bpy)
#
# Style jouet moulé : formes pleines aux arêtes bien arrondies (biseaux), grosses roues, phares
# ronds, pare-chocs épais. L'avant regarde vers +x, le sol est à z = 0, la largeur suit y.
# Les roues ne font pas partie des carrosseries : modèle « wheel » (axe vertical, rayon 1,
# largeur 1), posé et tourné par le jeu.
# Matériaux (le jeu leur donne la couleur et le comportement) :
#   paint (teinte de la voiture), glass (vitres), trim (plastique sombre), chrome, light_front,
#   light_rear (phares et feux, s'allument la nuit), interior, seat, siren_red, siren_blue,
#   sign (enseigne de taxi), tyre, hub, plate, basket (panier du vélo).
import json
import math
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "vehicles.glb"
WHITE = lin("#ffffff")
# Pièces mobiles de chaque voiture (portières, capot, pare-chocs) : où elles s'accrochent, en
# coordonnées Godot (x devant, y en haut, z = -y de Blender). Écrit à côté du .glb (…_rig.gd).
RIG = {}


def g(x, y, z):
	"""Point Blender → Godot (glTF : z en haut devient y, y devient -z)."""
	return [round(x, 4), round(z, 4), round(-y, 4)]


def refine(bm, max_len=0.16):
	"""Maillage plus fin (triangles de max_len au plus) : la carrosserie peut se cabosser dans le jeu."""
	bmesh.ops.triangulate(bm, faces=bm.faces[:])
	for _ in range(10):
		long = [e for e in bm.edges if e.calc_length() > max_len]
		if not long:
			break
		bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=False)
		bmesh.ops.triangulate(bm, faces=bm.faces[:])
	return bm


def lifted(fn, dz):
	"""Couleur calculée comme si la pièce était à sa place (pièce recentrée sur sa charnière)."""
	return lambda co, n: fn(Vector((co.x, co.y, co.z + dz)), n)


def moved(bm, dx, dy, dz):
	bm.transform(Matrix.Translation((dx, dy, dz)))
	return bm


def rbox(x0, x1, y0, y1, z0, z1, r=0.1, seg=3, taper=None):
	"""Pavé aux arêtes arrondies. taper : (dx_avant, dx_arrière, dy) rentrés en haut (cabine, capot)."""
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	for v in bm.verts:
		x = x0 if v.co.x < 0 else x1
		y = y0 if v.co.y < 0 else y1
		z = z0 if v.co.z < 0 else z1
		if taper and v.co.z > 0:
			x += -taper[0] if v.co.x > 0 else taper[1]
			y += taper[2] if v.co.y < 0 else -taper[2]
		v.co = Vector((x, y, z))
	r = min(r, (x1 - x0) / 2 - 0.01, (y1 - y0) / 2 - 0.01, (z1 - z0) / 2 - 0.01)
	if r > 0.005:
		bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=r, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
	return bm


def disc(cx, cy, cz, r, depth, seg=16, axis="y"):
	"""Cylindre plein (phare, roue, cercle) : axe y (sur le côté), x (devant) ou z (vertical)."""
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=depth)
	rot = {"y": Matrix.Rotation(math.pi / 2, 4, "X"), "x": Matrix.Rotation(math.pi / 2, 4, "Y"), "z": Matrix()}[axis]
	bm.transform(Matrix.Translation((cx, cy, cz)) @ rot)
	return bm


def ao(c, z0=0.25, z1=1.6):
	"""Couleur blanche un peu plus sombre en bas (occlusion) : la teinte vient du matériau du jeu."""
	def fn(co, n):
		t = max(0.0, min(1.0, (co.z - z0) / max(0.01, z1 - z0)))
		k = 0.78 + 0.22 * t
		if n.z < -0.5:
			k *= 0.7
		return scale_col(c, k)
	return fn


def flat(c):
	return lambda co, n: c


class Car:
	"""Assemble une voiture à partir de quelques mesures."""

	def __init__(self, name, length, width, wheel_x, wheel_r):
		self.name = name
		self.b = Builder(name, 11, smooth_angle=0.75)
		self.L, self.W = length, width
		self.wheel_x, self.wheel_r = wheel_x, wheel_r
		self.parts = {}
		self.rig = {"doors": [], "bumpers": [], "hood": None}

	def part(self, suffix):
		"""Pièce mobile à part (objet « <voiture>_<suffix> »), dessinée autour de sa charnière."""
		key = self.name + "_" + suffix
		if key not in self.parts:
			self.parts[key] = Builder(key, 20 + len(self.parts), smooth_angle=0.75)
		return self.parts[key]

	def add(self, bm, mat, col=None):
		self.b.add(bm, mat, col or ao(WHITE))

	def body(self, z0, z1, hood_drop=0.12, r=0.2, rear_drop=0.06, hood_x=None):
		L, W = self.L, self.W
		bm = rbox(-L / 2, L / 2, -W / 2, W / 2, z0, z1, r, 3)
		# Capot qui plonge vers l'avant, coffre légèrement arrondi.
		for v in bm.verts:
			if v.co.z > (z0 + z1) / 2:
				t = max(0.0, (v.co.x - L * 0.15) / (L * 0.35))
				v.co.z -= hood_drop * min(1.0, t)
				t = max(0.0, (-v.co.x - L * 0.3) / (L * 0.2))
				v.co.z -= rear_drop * min(1.0, t)
		if hood_x is not None:
			bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(hood_x, 0, 0), plane_no=(1, 0, 0))
		refine(bm, 0.26)
		if hood_x is not None:
			self._hood(bm, hood_x, (z0 + z1) / 2)
		self.add(bm, "paint")
		# Passages de roue sombres (derrière les pneus) et bas de caisse.
		for x in (self.wheel_x[0], self.wheel_x[1]):
			for s in (-1, 1):
				self.add(disc(x, s * (W / 2 - 0.02), self.wheel_r + 0.02, self.wheel_r + 0.09, 0.08, 20), "trim", flat(scale_col(WHITE, 0.6)))
		self.add(rbox(-L / 2 + 0.25, L / 2 - 0.25, -W / 2 - 0.015, W / 2 + 0.015, z0 - 0.02, z0 + 0.1, 0.04, 2), "trim")

	def _hood(self, bm, hood_x, zmid):
		"""Détache le capot (dessus de la carrosserie devant hood_x) : pièce à part, charnière au pare-brise."""
		bm.faces.index_update()
		sel = set(f.index for f in bm.faces if f.calc_center_median().x > hood_x and f.normal.z > 0.55 and f.calc_center_median().z > zmid)
		hb = bm.copy()
		hb.faces.ensure_lookup_table()
		bmesh.ops.delete(hb, geom=[hb.faces[i] for i in range(len(hb.faces)) if i not in sel], context="FACES")
		bm.faces.ensure_lookup_table()
		bmesh.ops.delete(bm, geom=[bm.faces[i] for i in sel], context="FACES")
		hz = max(v.co.z for v in hb.verts if v.co.x < hood_x + 0.08)
		top = max(v.co.z for v in hb.verts)
		# Dessous du capot (tôle sombre) pour qu'il ait une épaisseur quand il se soulève.
		under = hb.copy()
		bmesh.ops.reverse_faces(under, faces=under.faces[:])
		under.transform(Matrix.Translation((0, 0, -0.025)))
		part = self.part("hood")
		part.add(moved(hb, -hood_x, 0, -hz), "paint", lifted(ao(WHITE), hz))
		part.add(moved(under, -hood_x, 0, -hz), "trim", flat(scale_col(WHITE, 0.5)))
		# Le moteur, visible quand le capot s'ouvre.
		W = self.W
		self.add(rbox(hood_x + 0.02, self.L / 2 - 0.18, -W / 2 + 0.18, W / 2 - 0.18, top - 0.3, top - 0.14, 0.04, 2), "trim", flat(scale_col(WHITE, 0.55)))
		self.rig["hood"] = {"hinge": g(hood_x, 0, hz)}

	def cabin(self, x0, x1, z0, z1, inset=0.1, front_slope=0.45, rear_slope=0.25, roof=True):
		"""Habitacle vitré (bords arrondis), toit peint, montants peints."""
		W = self.W
		y = W / 2 - inset
		self.add(refine(rbox(x0, x1, -y, y, z0, z1, 0.14, 3, taper=(front_slope, rear_slope, 0.1)), 0.4), "glass", flat(WHITE))
		if roof:
			self.add(refine(rbox(x0 + rear_slope - 0.04, x1 - front_slope + 0.04, -y + 0.06, y - 0.06, z1 - 0.03, z1 + 0.09, 0.05, 2), 0.32), "paint")
			# Montants : avant (incliné), milieu, arrière.
			for xa, xb in ((x1 - 0.02, x1 - front_slope + 0.02), ((x0 + x1) / 2 + 0.06, (x0 + x1) / 2 + 0.06), (x0 + 0.02, x0 + rear_slope)):
				for s in (-1, 1):
					bm = bmesh.new()
					yy = s * (y - 0.03)
					yt = s * (y - 0.11)
					pts = [(xa - 0.06, yy, z0), (xa + 0.06, yy, z0), (xb + 0.06, yt, z1), (xb - 0.06, yt, z1)]
					outer = [Vector(p) for p in pts]
					inner = [Vector((p[0], p[1] - s * 0.05, p[2])) for p in pts]
					vo = [bm.verts.new(p) for p in outer]
					vi = [bm.verts.new(p) for p in inner]
					bm.faces.new(vo)
					bm.faces.new(list(reversed(vi)))
					for k in range(4):
						bm.faces.new((vo[k], vo[(k + 1) % 4], vi[(k + 1) % 4], vi[k]))
					bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
					self.add(bm, "paint")
			# Rétroviseurs.
			for s in (-1, 1):
				self.add(rbox(x1 - 0.12, x1 + 0.04, s * (y + 0.02) - 0.08, s * (y + 0.02) + 0.08, z0 - 0.02, z0 + 0.12, 0.04, 2), "paint")

	def face(self, z_lamp, lamp_y, grille=True, round_lamps=True):
		L, W = self.L, self.W
		x = L / 2
		for s in (-1, 1):
			if round_lamps:
				self.add(disc(x - 0.02, s * lamp_y, z_lamp, 0.14, 0.1, 16, "x"), "chrome", flat(WHITE))
				self.add(disc(x + 0.02, s * lamp_y, z_lamp, 0.11, 0.06, 16, "x"), "light_front", flat(WHITE))
			else:
				self.add(rbox(x - 0.06, x + 0.03, s * lamp_y - 0.17, s * lamp_y + 0.17, z_lamp - 0.08, z_lamp + 0.08, 0.04, 2), "light_front", flat(WHITE))
			# Feux arrière.
			self.add(rbox(-x - 0.03, -x + 0.06, s * lamp_y - 0.14, s * lamp_y + 0.14, z_lamp - 0.06, z_lamp + 0.1, 0.04, 2), "light_rear", flat(WHITE))
		if grille:
			self.add(rbox(x - 0.05, x + 0.03, -0.32, 0.32, z_lamp - 0.13, z_lamp + 0.05, 0.05, 2), "trim")
		# Pare-chocs épais et plaques : pièces à part (ils pendent puis tombent après un choc).
		for k, sx in enumerate((1, -1)):
			cx, cz = sx * x - 0.01, 0.4
			part = self.part("bumper_%d" % k)
			part.add(moved(refine(rbox(sx * x - 0.14, sx * x + 0.12, -W / 2 + 0.02, W / 2 - 0.02, 0.3, 0.5, 0.09, 2), 0.4), -cx, 0, -cz), "chrome", lifted(ao(WHITE), cz))
			part.add(moved(rbox(sx * x + (0.1 if sx > 0 else -0.14), sx * x + (0.14 if sx > 0 else -0.1), -0.22, 0.22, 0.32, 0.46, 0.02, 1), -cx, 0, -cz), "plate", flat(WHITE))
			self.rig["bumpers"].append({"at": g(cx, 0, cz), "width": round(W - 0.04, 3)})

	def doors(self, xs, z0, z1):
		"""Portières avant (pièces à part, charnière à l'avant) ; les autres restent des joints dessinés."""
		W = self.W
		xa, xb = xs[0], xs[1]
		for k, s in enumerate((1, -1)):
			# k = 0 : côté conducteur (+y Blender = -z Godot = gauche de la voiture).
			y0 = s * W / 2
			o = lambda a, b: (min(s * a, s * b), max(s * a, s * b))
			part = self.part("door_%d" % k)
			ya, yb = o(0.012, 0.05)
			part.add(moved(refine(rbox(xb + 0.015, xa - 0.015, y0 + ya, y0 + yb, z0, z1, 0.03, 1), 0.3), -xa, -y0, 0), "paint", ao(WHITE))
			ya, yb = o(0.002, 0.014)
			part.add(moved(rbox(xb + 0.03, xa - 0.03, y0 + ya, y0 + yb, z0 + 0.02, z1 - 0.02, 0.005, 1), -xa, -y0, 0), "interior", flat(scale_col(WHITE, 0.8)))
			ya, yb = o(0.045, 0.075)
			part.add(moved(rbox(xb + 0.08, xb + 0.22, y0 + ya, y0 + yb, z1 - 0.14, z1 - 0.09, 0.02, 1), -xa, -y0, 0), "chrome", flat(WHITE))
			# L'ouverture dans la caisse, sombre, visible quand la portière est ouverte.
			ya, yb = o(-0.025, 0.006)
			self.add(rbox(xb, xa, y0 + ya, y0 + yb, z0 + 0.01, z1 - 0.01, 0.01, 1), "interior", flat(scale_col(WHITE, 0.55)))
			self.rig["doors"].append({"hinge": g(xa, y0, 0), "length": round(xa - xb, 3), "z0": z0, "z1": z1, "side": -s})
		for x in xs[2:]:
			for s in (-1, 1):
				self.add(rbox(x - 0.012, x + 0.012, s * (W / 2) - 0.015, s * (W / 2) + 0.015, z0, z1, 0.005, 1), "trim")
		for x in xs[1:-1]:
			for s in (-1, 1):
				self.add(rbox(x - 0.22, x - 0.08, s * (W / 2) - 0.02, s * (W / 2) + 0.03, z1 - 0.12, z1 - 0.07, 0.02, 1), "chrome")

	def finish(self):
		for b in self.parts.values():
			b.finish()
		RIG[self.name] = self.rig
		return self.b.finish()


def citadine(name="car_citadine"):
	c = Car(name, 3.0, 1.7, (1.0, -1.0), 0.36)
	c.body(0.25, 0.98, 0.1, 0.24, hood_x=0.8)
	c.cabin(-1.1, 0.75, 0.96, 1.62, front_slope=0.42, rear_slope=0.22)
	c.face(0.72, 0.55)
	c.doors([0.62, -0.45], 0.4, 0.95)
	return c.finish()


def berline(name="car_berline"):
	c = Car(name, 3.6, 1.75, (1.15, -1.15), 0.34)
	c.body(0.24, 0.9, 0.12, 0.2, rear_drop=0.04, hood_x=0.85)
	c.cabin(-1.05, 0.8, 0.88, 1.45, front_slope=0.5, rear_slope=0.42)
	c.face(0.66, 0.58, round_lamps=False)
	c.doors([0.75, -0.15, -1.0], 0.38, 0.86)
	return c.finish()


def camionnette(name="car_camionnette"):
	c = Car(name, 3.9, 1.9, (1.25, -1.2), 0.38)
	c.body(0.26, 1.0, 0.05, 0.22, rear_drop=0.0, hood_x=1.45)
	# Grande caisse et cabine vitrée devant.
	c.add(rbox(-1.95, 0.75, -0.93, 0.93, 0.9, 2.28, 0.2, 3), "paint")
	c.add(rbox(0.6, 1.4, -0.88, 0.88, 0.95, 1.95, 0.16, 3, taper=(0.38, 0.0, 0.05)), "glass", flat(WHITE))
	c.add(rbox(0.55, 1.05, -0.9, 0.9, 1.9, 2.26, 0.12, 3, taper=(0.15, 0.0, 0.0)), "paint")
	for s in (-1, 1):
		c.add(rbox(-1.75, 0.4, s * 0.94 - 0.02, s * 0.94 + 0.02, 1.35, 1.7, 0.02, 1), "trim")
	c.add(rbox(-1.99, -1.95, -0.02, 0.02, 1.0, 2.15, 0.01, 1), "trim")
	c.face(0.78, 0.62, round_lamps=False)
	c.doors([1.05, 0.55], 0.4, 1.0)
	return c.finish()


def pickup(name="car_pickup"):
	c = Car(name, 3.8, 1.85, (1.2, -1.2), 0.4)
	c.body(0.3, 1.02, 0.1, 0.22, rear_drop=0.0, hood_x=0.9)
	c.cabin(-0.4, 0.85, 1.0, 1.66, front_slope=0.4, rear_slope=0.05)
	# Benne : fond, ridelles.
	c.add(rbox(-1.85, -0.5, -0.85, 0.85, 0.98, 1.04, 0.02, 1), "trim")
	for s in (-1, 1):
		c.add(rbox(-1.9, -0.45, s * 0.92 - 0.06, s * 0.92 + 0.06, 0.98, 1.34, 0.05, 2), "paint")
	c.add(rbox(-1.92, -1.8, -0.92, 0.92, 0.98, 1.34, 0.05, 2), "paint")
	c.face(0.8, 0.6, round_lamps=False)
	c.doors([0.7, -0.4], 0.42, 1.0)
	return c.finish()


def cabriolet(name="car_cabriolet"):
	c = Car(name, 3.7, 1.75, (1.2, -1.15), 0.34)
	c.body(0.24, 0.86, 0.12, 0.24, hood_x=0.42)
	# Habitacle ouvert : fond, sièges, pare-brise incliné.
	c.add(rbox(-1.0, 0.3, -0.72, 0.72, 0.8, 0.88, 0.03, 1), "interior")
	for s in (-1, 1):
		c.add(rbox(-0.85, -0.42, s * 0.38 - 0.24, s * 0.38 + 0.24, 0.84, 1.08, 0.08, 2), "seat")
		c.add(rbox(-0.92, -0.78, s * 0.38 - 0.24, s * 0.38 + 0.24, 0.9, 1.4, 0.07, 2), "seat")
	bm = rbox(0.33, 0.39, -0.75, 0.75, 0.86, 1.3, 0.03, 2)
	bm.transform(Matrix.Translation((0.36, 0, 0.86)) @ Matrix.Rotation(-0.5, 4, "Y") @ Matrix.Translation((-0.36, 0, -0.86)))
	c.add(bm, "glass", flat(WHITE))
	c.face(0.62, 0.58)
	c.doors([0.32, -0.9], 0.36, 0.82)
	return c.finish()


def police_bar(name="police_bar"):
	"""Rampe lumineuse du toit : socle blanc, feu rouge à gauche, bleu à droite."""
	b = Builder(name, 12, smooth_angle=0.75)
	b.add(rbox(-0.18, 0.18, -0.55, 0.55, 0.0, 0.1, 0.04, 2), "chrome", flat(WHITE))
	b.add(rbox(-0.15, 0.15, -0.5, -0.04, 0.08, 0.24, 0.06, 2), "siren_red", flat(WHITE))
	b.add(rbox(-0.15, 0.15, 0.04, 0.5, 0.08, 0.24, 0.06, 2), "siren_blue", flat(WHITE))
	return b.finish()


def taxi_sign(name="taxi_sign"):
	b = Builder(name, 13, smooth_angle=0.75)
	b.add(rbox(-0.16, 0.16, -0.42, 0.42, 0.0, 0.22, 0.07, 3, taper=(0.04, 0.04, 0.03)), "sign", flat(WHITE))
	return b.finish()


def wheel(name="wheel"):
	"""Roue de jouet : pneu bombé, jante blanche, enjoliveur. Axe vertical (z), rayon 1, largeur 1."""
	b = Builder(name, 14, smooth_angle=0.75)
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=1.0, radius2=1.0, depth=1.0)
	bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.z) > 0.4 and abs(e.verts[1].co.z) > 0.4 and e.verts[0].co.z * e.verts[1].co.z > 0],
		offset=0.28, segments=3, profile=0.5, affect="EDGES", clamp_overlap=True)
	b.add(bm, "tyre", flat(WHITE))
	for s in (-1, 1):
		b.add(disc(0, 0, s * 0.47, 0.62, 0.1, 16, "z"), "hub", flat(WHITE))
		b.add(disc(0, 0, s * 0.53, 0.25, 0.06, 12, "z"), "chrome", flat(WHITE))
	return b.finish()


def tube(a, b, r, seg=8):
	"""Tube arrondi entre deux points (cadre de vélo, guidon) : bouts en boule."""
	a, b = Vector(a), Vector(b)
	d = b - a
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=False, segments=seg, radius1=r, radius2=r, depth=d.length)
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	bm.transform(Matrix.Translation((a + b) / 2) @ rot)
	for p in (a, b):
		bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=5, radius=r, matrix=Matrix.Translation(p))
	return bm


def bike(name="bike_0"):
	"""Vélo en libre-service façon jouet : cadre épais et rond, garde-boue, selle, panier.
	Roues à part (rayon 0,4 en x = ±0,68)."""
	b = Builder(name, 15, smooth_angle=0.75)
	P = lambda x, z: (x, 0.0, z)
	for a, c, r in [((0.6, 0.45), (-0.05, 0.82), 0.075), ((-0.05, 0.82), (-0.12, 0.4), 0.075),
			((-0.12, 0.4), (-0.68, 0.4), 0.06), ((-0.05, 0.82), (-0.68, 0.4), 0.06), ((0.68, 0.4), (0.52, 1.08), 0.07)]:
		b.add(tube(P(*a), P(*c), r), "paint", ao(WHITE, 0.3, 1.1))
	for x in (0.68, -0.68):
		bm = rbox(x - 0.33, x + 0.33, -0.11, 0.11, 0.8, 0.88, 0.04, 2)
		b.add(bm, "paint", ao(WHITE, 0.3, 1.1))
	# Pédalier et chaîne.
	b.add(disc(-0.12, 0.09, 0.4, 0.13, 0.04, 14), "chrome", flat(WHITE))
	b.add(rbox(-0.68, -0.12, 0.08, 0.12, 0.36, 0.44, 0.02, 1), "trim", flat(WHITE))
	for s in (-1, 1):
		b.add(rbox(-0.2, -0.04, s * 0.2 - 0.05, s * 0.2 + 0.05, 0.38 - s * 0.12, 0.42 - s * 0.12, 0.02, 1), "trim", flat(WHITE))
	# Selle bombée.
	b.add(tube((-0.05, 0, 0.82), (-0.07, 0, 0.92), 0.035), "chrome", flat(WHITE))
	b.add(rbox(-0.28, 0.12, -0.11, 0.11, 0.9, 1.0, 0.05, 3, taper=(0.04, 0.0, 0.02)), "seat", ao(WHITE, 0.85, 1.0))
	# Guidon, poignées, phare.
	b.add(tube((0.52, -0.34, 1.1), (0.52, 0.34, 1.1), 0.035), "chrome", flat(WHITE))
	for s in (-1, 1):
		b.add(tube((0.52, s * 0.26, 1.1), (0.52, s * 0.4, 1.1), 0.055), "trim", flat(WHITE))
	b.add(disc(0.66, 0, 1.0, 0.075, 0.08, 12, "x"), "light_front", flat(WHITE))
	b.add(disc(-0.98, 0, 0.84, 0.05, 0.05, 10, "x"), "light_rear", flat(WHITE))
	# Panier en osier peint (blanc) avec son rebord à la couleur de la flotte.
	b.add(rbox(0.69, 1.07, -0.23, 0.23, 0.83, 1.12, 0.06, 2), "basket", ao(WHITE, 0.83, 1.12))
	b.add(rbox(0.67, 1.09, -0.25, 0.25, 1.08, 1.15, 0.035, 2), "paint", flat(WHITE))
	return b.finish()


def scooter(name="scooter_0"):
	"""Trottinette électrique : plateau épais au tapis antidérapant, colonne, guidon, phare.
	Roues à part (rayon 0,2 en x = ±0,48)."""
	b = Builder(name, 16, smooth_angle=0.75)
	b.add(rbox(-0.55, 0.52, -0.17, 0.17, 0.19, 0.33, 0.06, 3), "paint", ao(WHITE, 0.2, 0.33))
	b.add(rbox(-0.44, 0.4, -0.13, 0.13, 0.32, 0.345, 0.02, 1), "trim", flat(WHITE))
	b.add(tube((0.48, 0, 0.3), (0.42, 0, 1.2), 0.055), "paint", ao(WHITE, 0.3, 1.2))
	b.add(rbox(0.36, 0.5, -0.07, 0.07, 0.95, 1.12, 0.05, 2), "trim", flat(WHITE))
	b.add(tube((0.42, -0.3, 1.22), (0.42, 0.3, 1.22), 0.035), "chrome", flat(WHITE))
	for s in (-1, 1):
		b.add(tube((0.42, s * 0.22, 1.22), (0.42, s * 0.34, 1.22), 0.05), "trim", flat(WHITE))
	b.add(disc(0.51, 0, 1.03, 0.07, 0.06, 12, "x"), "light_front", flat(WHITE))
	b.add(rbox(-0.68, -0.3, -0.1, 0.1, 0.4, 0.46, 0.03, 2), "paint", flat(WHITE))
	b.add(disc(-0.68, 0, 0.42, 0.04, 0.04, 10, "x"), "light_rear", flat(WHITE))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	citadine()
	berline()
	camionnette()
	pickup()
	cabriolet()
	police_bar()
	taxi_sign()
	wheel()
	bike()
	scooter()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	# Écrit en GDScript (une constante) : le jeu le charge comme un script, sans fichier à part à exporter.
	with open(OUT[:-4] + "_rig.gd", "w") as f:
		f.write("## Pièces mobiles des voitures (portières, capot, pare-chocs) : écrit par tools/blender/vehicles.py.\n")
		f.write("const RIG := " + json.dumps(RIG, indent="\t", sort_keys=True) + "\n")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
