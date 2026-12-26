# Végétation de Port-Mirabelle, modelée dans Blender par script (aucun modèle importé).
# Lancer : tools/blender/build.sh  (ou : python plants.py <sortie.glb> avec le module bpy)
# Chaque plante est un objet nommé (tree_plane_0, tuft_1…), posé au sol en (0, 0, 0),
# avec des couleurs par sommet et un matériau par partie : « leaves », « bark », « plain », « flower ».
# Le jeu lit le nom du matériau pour choisir le motif du shader du décor.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix, noise

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "plants.glb"


def lin(hexstr):
	"""Couleur « #rrggbb » (sRGB) → linéaire, comme Blender et glTF l'attendent."""
	h = hexstr.lstrip("#")
	out = []
	for i in (0, 2, 4):
		c = int(h[i:i + 2], 16) / 255.0
		out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
	return out


def mix(a, b, t):
	return [a[i] + (b[i] - a[i]) * t for i in range(3)]


def scale_col(c, k):
	return [min(1.0, x * k) for x in c]


MATS = {}


def material(name):
	if name not in MATS:
		m = bpy.data.materials.new(name)
		MATS[name] = m
	return MATS[name]


class Builder:
	"""Accumule des morceaux (bmesh) avec une couleur par coin de face et un matériau par face."""

	def __init__(self, name, seed, flat=False, smooth_angle=None):
		self.name = name
		# smooth_angle : lisse, sauf les arêtes plus vives que cet angle (formes biseautées).
		self.smooth_angle = smooth_angle
		# flat : arêtes vives (façades) — normale de la face pour la couleur et l'éclairage.
		self.flat = flat
		self.bm = bmesh.new()
		self.rng = random.Random(seed)
		self.slots = []
		self.colors = []
		self.mats = []
		CROWN["r"] = 0.0

	def slot(self, mat):
		if mat not in self.slots:
			self.slots.append(mat)
		return self.slots.index(mat)

	def add(self, piece, mat, color_fn):
		"""piece : bmesh à fusionner ; color_fn(position, normale) → couleur linéaire."""
		idx = self.slot(mat)
		piece.normal_update()
		for f in piece.faces:
			self.mats.append(idx)
			for loop in f.loops:
				# Normale du sommet (et non de la face) : dégradés lisses, pas de facettes.
				self.colors.append((*color_fn(loop.vert.co, f.normal if self.flat else loop.vert.normal), 1.0))
		me = bpy.data.meshes.new("tmp")
		piece.to_mesh(me)
		piece.free()
		self.bm.from_mesh(me)
		bpy.data.meshes.remove(me)

	def finish(self):
		me = bpy.data.meshes.new(self.name)
		if self.smooth_angle is not None:
			for e in self.bm.edges:
				e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > self.smooth_angle)
		self.bm.to_mesh(me)
		self.bm.free()
		for m in self.slots:
			me.materials.append(material(m))
		attr = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
		assert len(attr.data) == len(self.colors), (self.name, len(attr.data), len(self.colors))
		for i, c in enumerate(self.colors):
			attr.data[i].color = c
		me.color_attributes.active_color = attr
		for i, p in enumerate(me.polygons):
			p.use_smooth = not self.flat
			p.material_index = self.mats[i]
		ob = bpy.data.objects.new(self.name, me)
		bpy.context.scene.collection.objects.link(ob)
		return ob


def cone(r1, r2, h, seg, xf):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h,
		matrix=xf @ Matrix.Translation((0, 0, h / 2)))
	return bm


def blob(radius, sub, xf, rng, bumps=0.28, squash=1.0, freq=1.6):
	"""Touffe de feuillage : sphère cabossée, bords en festons (façon feuillage sculpté)."""
	bm = bmesh.new()
	# sub : 0 = petite boule (fleur), 1 = touffe (80 triangles), 2 = grosse masse.
	bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=radius)
	off = Vector((rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)))
	for v in bm.verts:
		d = v.co.normalized()
		# Grosses bosses + petites touffes en relief : le contour se découpe en festons.
		n = 0.65 * noise.noise(d * freq + off) + 0.35 * abs(noise.noise(d * freq * 2.7 - off))
		k = 1.0 + bumps * n + rng.uniform(-0.04, 0.04)
		v.co = Vector((d.x * k, d.y * k, d.z * k * squash)) * radius
	bm.transform(xf)
	return bm


CROWN = {"c": Vector((0, 0, 0)), "r": 0.0}


def crown(center, radius):
	"""Centre et rayon du houppier en cours : le cœur de l'arbre est plus sombre (ombre portée interne)."""
	CROWN["c"] = Vector(center)
	CROWN["r"] = radius


def foliage_color(base, light, rng):
	"""Dessous à l'ombre, dessus éclairé, cœur du houppier sombre, chaque touffe un peu différente."""
	tint = rng.uniform(0.86, 1.12)
	hue = rng.uniform(-0.04, 0.04)
	def fn(co, n):
		up = max(0.0, min(1.0, n.z * 0.5 + 0.5))
		c = mix(scale_col(base, 0.5), light, up ** 1.2)
		if CROWN["r"] > 0.0:
			t = min(1.0, (co - CROWN["c"]).length / CROWN["r"])
			c = scale_col(c, 0.45 + 0.6 * t ** 1.5)
		c = [c[0] * (1 + hue), c[1], c[2] * (1 - hue)]
		return scale_col(c, tint * (0.9 + 0.2 * noise.noise(co * 2.3)))
	return fn


def bark_color(a, b):
	def fn(co, n):
		t = noise.noise(Vector((co.x * 3.0, co.y * 3.0, co.z * 1.2))) * 0.5 + 0.5
		return mix(a, b, t)
	return fn


# Verts du Midi (étape 42, lot 5) : la feuille au soleil tire sur l'olive et le tilleul, le creux reste
# un vert profond, jamais le vert acide d'un gazon en plastique.
GREEN = ("#2b5a34", "#7ba550")
PINE = ("#24513a", "#5f9654")


def solid(c):
	return lambda co, n: c


# ————————————————————— Arbres —————————————————————

def trunk(b, height, r0, r1, lean, seg=7, col=None):
	"""Tronc en trois tronçons qui s'incurvent : renvoie la position du sommet."""
	pos = Vector((0, 0, 0))
	steps = 3
	for i in range(steps):
		h = height / steps
		ra = r0 + (r1 - r0) * i / steps
		rb = r0 + (r1 - r0) * (i + 1) / steps
		dirv = Vector((lean.x * (i + 1), lean.y * (i + 1), 1.0)).normalized()
		rot = Vector((0, 0, 1)).rotation_difference(dirv).to_matrix().to_4x4()
		b.add(cone(ra, rb, h * 1.04, seg, Matrix.Translation(pos) @ rot), "bark", col)
		pos = pos + dirv * h
	return pos


def branch(b, start, end, r0, r1, col):
	d = end - start
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	b.add(cone(r0, r1, d.length, 5, Matrix.Translation(start) @ rot), "bark", col)


def tier(radius, height, lobes, xf, rng, lobe=0.12, sink=0.3):
	"""Coussin de feuillage modelé à la main (étape 42) : une masse ronde de pâte aux gros bourrelets inégaux,
	poussés au pouce, jamais deux pareils ; le dessous est rentré, dans l'ombre."""
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=22, v_segments=11, radius=1.0)
	# Les bourrelets : quelques rondeurs réparties autour, d'une taille et d'une hauteur tirées au hasard.
	n = max(5, min(9, lobes // 2))
	puffs = []
	for k in range(n):
		a = (k + rng.uniform(-0.25, 0.25)) * math.tau / n
		up = rng.uniform(-0.12, 0.3)
		puffs.append((Vector((math.cos(a), math.sin(a), up)).normalized(), rng.uniform(0.38, 0.6), rng.uniform(0.7, 1.25)))
	for k in range(3):
		a = rng.uniform(0, math.tau)
		puffs.append((Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1.0)).normalized(), rng.uniform(0.4, 0.55), rng.uniform(0.6, 1.0)))
	off = Vector((rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)))
	for v in bm.verts:
		d = v.co.normalized()
		out = 0.0
		for c, wide, force in puffs:
			t = max(0.0, 1.0 - (d - c).length / wide)
			out = max(out, force * math.sqrt(t * (2.0 - t)))
		m = 0.93 + 0.05 * noise.noise(d * 1.7 + off) + lobe * 1.25 * out
		z = d.z * (height / radius)
		if d.z < -0.3:
			z *= sink
			m *= 0.88
		v.co = Vector((d.x * m, d.y * m, z * (0.9 + 0.14 * out))) * radius
	bm.transform(xf)
	return bm


def puff_tree(b, top, tiers, base, light, lobes=7):
	"""Empile des étages de feuillage du plus large (bas) au plus petit (haut)."""
	r = b.rng
	zmax = max(z + h for z, rad, h in tiers)
	crown(top + Vector((0, 0, zmax * 0.45)), max(rad for z, rad, h in tiers) * 1.25)
	for i, (z, rad, h) in enumerate(tiers):
		c = top + Vector((r.uniform(-0.08, 0.08), r.uniform(-0.08, 0.08), z))
		b.add(tier(rad, h, max(8, lobes - 2 * i), Matrix.Translation(c) @ Matrix.Rotation(r.uniform(0, 6.3), 4, "Z"), r),
			"leaves", foliage_color(base, light, r))


def roots(b, r0, reach, n, col):
	"""Grosses racines rondes qui s'étalent au pied du tronc."""
	r = b.rng
	for k in range(n):
		a = k * math.tau / n + r.uniform(-0.25, 0.25)
		d = Vector((math.cos(a), math.sin(a), 0))
		out = reach * r.uniform(0.85, 1.15)
		start = d * r0 * 0.3 + Vector((0, 0, r0 * 1.9))
		mid = d * (r0 + out * 0.45) + Vector((0, 0, r0 * 0.55))
		branch(b, start, mid, r0 * 0.62, r0 * 0.42, col)
		branch(b, mid, d * (r0 + out) + Vector((0, 0, -0.06)), r0 * 0.42, r0 * 0.16, col)


ROOT = ("#5e2616", "#a34e2c")


def plane_tree(name, seed):
	"""Platane : tronc clair tacheté, gros houppier rond en trois étages bombés."""
	b = Builder(name, seed)
	r = b.rng
	# Étape 35 : tronc court et trapu, racines rouges, trois coussins de feuilles jusqu'à deux fois la taille du héros.
	h = r.uniform(1.25, 1.4)
	col = bark_color(lin(ROOT[0]), lin(ROOT[1]))
	top = trunk(b, h, 0.3, 0.24, Vector((0, 0)), 9, col)
	roots(b, 0.3, 0.62, 6, col)
	s = r.uniform(0.94, 1.06)
	puff_tree(b, top, [(0.05, 1.72 * s, 1.15), (0.9, 1.42 * s, 1.0), (1.7, 1.0 * s, 0.9)], lin(GREEN[0]), lin(GREEN[1]), 17)
	return b.finish()


def stone_pine(name, seed):
	"""Pin parasol : tronc haut et penché, couronne plate en ombrelle à deux étages."""
	b = Builder(name, seed)
	r = b.rng
	lean = Vector((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12)))
	top = trunk(b, r.uniform(2.9, 3.3), 0.24, 0.16, lean, 7, bark_color(lin("#7a3f28"), lin("#b0663e")))
	roots(b, 0.24, 0.45, 5, bark_color(lin("#7a3f28"), lin("#b0663e")))
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.3, 0.3)
		branch(b, top - Vector((0, 0, 0.4)), top + Vector((math.cos(a) * 1.2, math.sin(a) * 1.2, 0.45)), 0.09, 0.05,
			bark_color(lin("#7a3f28"), lin("#98552f")))
	puff_tree(b, top, [(0.3, 2.3, 0.95), (1.05, 1.6, 0.85)], lin(PINE[0]), lin(PINE[1]), 20)
	return b.finish()


def olive(name, seed):
	"""Olivier : tronc court et tordu, trois petits dômes gris-vert."""
	b = Builder(name, seed)
	r = b.rng
	col = bark_color(lin("#5e5446"), lin("#8f8574"))
	top = trunk(b, r.uniform(1.2, 1.5), 0.24, 0.15, Vector((r.uniform(-0.2, 0.2), r.uniform(-0.2, 0.2))), 7, col)
	base, light = lin("#4a6a50"), lin("#a9bd90")
	roots(b, 0.24, 0.4, 5, col)
	crown(top + Vector((0, 0, 0.6)), 1.9)
	for k in range(3):
		a = k * math.tau / 3 + r.uniform(-0.4, 0.4)
		end = top + Vector((math.cos(a) * 0.75, math.sin(a) * 0.75, r.uniform(0.4, 0.7)))
		branch(b, top - Vector((0, 0, 0.2)), end, 0.1, 0.05, col)
		b.add(tier(r.uniform(0.8, 0.95), 0.6, 5, Matrix.Translation(end + Vector((0, 0, 0.25))), r), "leaves", foliage_color(base, light, r))
	b.add(tier(0.75, 0.55, 5, Matrix.Translation(top + Vector((0, 0, 1.15))), r), "leaves", foliage_color(base, light, r))
	return b.finish()


def cypress(name, seed):
	"""Cyprès : colonne de petits étages festonnés qui s'affinent vers la pointe."""
	b = Builder(name, seed)
	r = b.rng
	h = r.uniform(4.4, 5.2)
	b.add(cone(0.14, 0.1, 0.6, 6, Matrix()), "bark", solid(lin("#5a4636")))
	base, light = lin("#1f4a33"), lin("#4f8350")
	n = 5
	crown(Vector((0, 0, h * 0.45)), h * 0.6)
	for k in range(n):
		t = k / (n - 1)
		rad = 0.86 * (1.0 - t * 0.68) + 0.08
		z = 0.75 + t * (h - 1.5)
		b.add(tier(rad, rad * 1.3, 12 - k, Matrix.Translation((0, 0, z)) @ Matrix.Rotation(k * 0.6, 4, "Z"), r, 0.12, 0.5),
			"leaves", foliage_color(base, light, r))
	return b.finish()


def palm(name, seed):
	"""Palmier : stipe en anneaux bombés, couronne de palmes larges aux folioles découpées,
	grappe de noix de coco. Palmes en double face (vues dessus comme dessous)."""
	b = Builder(name, seed)
	r = b.rng
	lean = Vector((r.uniform(-0.1, 0.1), r.uniform(-0.1, 0.1)))
	pos = Vector((0, 0, 0))
	rings = 11
	for i in range(rings):
		dirv = Vector((lean.x * (1 + i * 0.3), lean.y * (1 + i * 0.3), 1.0)).normalized()
		rot = Vector((0, 0, 1)).rotation_difference(dirv).to_matrix().to_4x4()
		ra = 0.22 - i * 0.007
		c = lin("#8a6c4c") if i % 2 else lin("#a8885f")
		# Anneau bombé : plus large au milieu, comme les cicatrices des anciennes palmes.
		b.add(blob(1.0, 1, Matrix.Translation(pos + dirv * 0.22) @ rot @ Matrix.Diagonal((ra * 1.15, ra * 1.15, 0.27, 1)), r, 0.0),
			"bark", solid(c))
		pos = pos + dirv * 0.42
	base, light = lin(GREEN[0]), lin(GREEN[1])
	n = 10
	for k in range(n):
		a = k * math.tau / n + r.uniform(-0.15, 0.15)
		length = r.uniform(2.3, 2.9)
		droop = r.uniform(0.7, 1.2)
		rise = 0.45 if k % 2 else 0.25
		bm = bmesh.new()
		segs = 10
		prev = None
		for s in range(segs + 1):
			t = s / segs
			x = t * length
			z = rise * math.sin(t * math.pi * 0.6) - droop * t * t
			env = math.sin(math.pi * min(1.0, t * 1.05 + 0.04))
			# Folioles : le bord avance et recule une fois sur deux (palme découpée).
			w = 0.55 * env * (1.0 if s % 2 == 0 else 0.62)
			left = bm.verts.new((x, -w, z - 0.1 * env))
			mid = bm.verts.new((x, 0, z + 0.05))
			right = bm.verts.new((x, w, z - 0.1 * env))
			if prev:
				bm.faces.new((prev[0], left, mid, prev[1]))
				bm.faces.new((prev[1], mid, right, prev[2]))
			prev = (left, mid, right)
		bm.transform(Matrix.Translation(pos) @ Matrix.Rotation(a, 4, "Z"))
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		b.add(bm, "leaves", foliage_color(base, light, r))
	b.add(blob(0.24, 1, Matrix.Translation(pos + Vector((0, 0, 0.05))), r, 0.1), "leaves", solid(lin("#4f7a2c")))
	for k in range(4):
		a = k * math.tau / 4 + 0.4
		b.add(blob(0.13, 1, Matrix.Translation(pos + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, -0.17))), r, 0.05), "plain",
			solid(lin("#7a5232")))
	return b.finish()


# ————————————————————— Buissons, haies, herbe —————————————————————

def bush(name, seed, flowers=None):
	b = Builder(name, seed)
	r = b.rng
	base, light = lin(GREEN[0]), lin(GREEN[1])
	crown((0, 0, 0.35), 1.0)
	b.add(tier(0.78, 0.72, 12, Matrix.Translation((0, 0, 0.42)), r, 0.12, 0.6), "leaves", foliage_color(base, light, r))
	b.add(tier(0.45, 0.42, 9, Matrix.Translation((r.uniform(-0.1, 0.1), r.uniform(-0.1, 0.1), 0.92)), r), "leaves", foliage_color(base, light, r))
	if flowers:
		fc = lin(flowers)
		for k in range(14):
			a = r.uniform(0, math.tau)
			el = r.uniform(0.1, 1.2)
			p = Vector((math.cos(a) * math.cos(el) * 0.75, math.sin(a) * math.cos(el) * 0.75, 0.35 + math.sin(el) * 0.6))
			b.add(blob(0.09, 0, Matrix.Translation(p), r, 0.2), "flower", solid(scale_col(fc, r.uniform(0.85, 1.1))))
	return b.finish()


def hedge(name, seed):
	"""Haie taillée, 1 m de long (le jeu l'étire) : bloc arrondi aux bords cabossés."""
	b = Builder(name, seed)
	r = b.rng
	base, light = lin(GREEN[0]), lin(GREEN[1])
	for k in range(3):
		x = -0.33 + k * 0.33
		b.add(blob(0.5, 1, Matrix.Translation((x, 0, 0.48)) @ Matrix.Diagonal((0.75, 0.85, 0.95, 1)), r, 0.18, 1.0, 2.6),
			"leaves", foliage_color(base, light, r))
	return b.finish()


def tuft(name, seed, tall=0.45, blades=7, color=("#3b6a34", "#9cba5a")):
	"""Touffe d'herbe : lames effilées qui s'écartent et retombent un peu."""
	b = Builder(name, seed)
	r = b.rng
	base, tip = lin(color[0]), lin(color[1])
	for k in range(blades):
		a = k * math.tau / blades + r.uniform(-0.3, 0.3)
		h = tall * r.uniform(0.7, 1.15)
		out = r.uniform(0.12, 0.3)
		w = 0.075
		bm = bmesh.new()
		v0 = bm.verts.new((-w, 0, 0))
		v1 = bm.verts.new((w, 0, 0))
		v2 = bm.verts.new((-w * 0.6, out * 0.5, h * 0.6))
		v3 = bm.verts.new((w * 0.6, out * 0.5, h * 0.6))
		v4 = bm.verts.new((0, out * 1.4, h))
		bm.faces.new((v0, v1, v3, v2))
		bm.faces.new((v2, v3, v4))
		bm.transform(Matrix.Translation((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12), 0)) @ Matrix.Rotation(a, 4, "Z"))
		dup = bmesh.ops.duplicate(bm, geom=bm.faces[:])
		bmesh.ops.reverse_faces(bm, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
		b.add(bm, "leaves", lambda co, n, h=h: mix(scale_col(base, 0.7), tip, max(0.0, min(1.0, co.z / h))))
	return b.finish()


def tall_grass(name, seed, reach, count, color=("#3c5f36", "#73954f", "#b6c07c")):
	"""Touffe d'herbes hautes (étape 42) : un bouquet rond, dru et haut au milieu, qui s'éclaircit et se
	couche vers le bord, lames courbées vers l'extérieur. Tournées vers la caméra, qui ne tourne pas : une
	seule face suffit. Des épis dorés dépassent par endroits. reach : rayon de la touffe en mètres."""
	b = Builder(name, seed)
	r = b.rng
	base, mid, tip = lin(color[0]), lin(color[1]), lin(color[2])
	for k in range(count):
		# Répartition en tournesol : régulière mais sans rangs.
		t = (k + 0.5) / count
		a = k * 2.39996 + r.uniform(-0.35, 0.35)
		d = reach * math.sqrt(t) * r.uniform(0.86, 1.1)
		x, y = math.cos(a) * d, math.sin(a) * d * 0.86
		h = (0.74 - 0.4 * t ** 1.4) * r.uniform(0.82, 1.14)
		w = r.uniform(0.045, 0.075)
		# Elle s'ouvre : la pointe part du côté où elle pousse.
		lean = math.cos(a) * (0.08 + 0.26 * t) + r.uniform(-0.1, 0.1)
		back = math.sin(a) * (0.04 + 0.16 * t)
		bm = bmesh.new()
		v = [bm.verts.new(q) for q in ((-w, 0, 0), (w, 0, 0), (w * 0.9 + lean * 0.38, back * 0.3 - 0.02, h * 0.55), (-w * 0.9 + lean * 0.38, back * 0.3 - 0.02, h * 0.55), (lean, back, h))]
		bm.faces.new((v[0], v[1], v[2], v[3]))
		bm.faces.new((v[3], v[2], v[4]))
		bm.transform(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(r.uniform(-0.45, 0.45), 4, "Z"))
		tone = r.uniform(0.86, 1.12)
		b.add(bm, "blade", lambda co, no, h=h, tone=tone: scale_col(mix(base, mid, co.z / h * 1.6) if co.z < h * 0.6 else mix(mid, tip, (co.z / h - 0.6) * 2.5), tone))
		if k % 9 == 4 and t < 0.75:
			# Un épi : deux losanges dorés au bout d'une tige.
			ear = lin("#dcc27a")
			bm = bmesh.new()
			e = h * 1.12
			v = [bm.verts.new(q) for q in ((lean * 0.9, 0, e), (lean * 0.9 + 0.035, -0.01, e + 0.09), (lean, 0, e + 0.2), (lean * 0.9 - 0.035, -0.01, e + 0.09), (lean * 0.6 - 0.008, 0, h * 0.5), (lean * 0.6 + 0.008, 0, h * 0.5))]
			bm.faces.new((v[0], v[1], v[2], v[3]))
			bm.faces.new((v[4], v[5], v[0]))
			bm.transform(Matrix.Translation((x, y, 0)))
			b.add(bm, "blade", lambda co, no, ear=ear: scale_col(ear, 0.8 + 0.25 * min(1.0, co.z)))
	return b.finish()


def pebble_wall(name, seed):
	"""Mètre de muret (étape 35) : deux rangs de grosses pierres claires et rondes. Hauteur 1, le jeu l'étire."""
	b = Builder(name, seed)
	r = b.rng
	def stone(x0, x1, z0, z1, depth):
		bm = bmesh.new()
		bmesh.ops.create_cube(bm, size=2.0)
		bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
		sx, sz = (x1 - x0) / 2, (z1 - z0) / 2
		for v in bm.verts:
			c = v.co
			# Entre le cube et la boule : une pierre roulée.
			k = 1.0 / (abs(c.x) ** 5 + abs(c.y) ** 5 + abs(c.z) ** 5) ** 0.2
			v.co = Vector((c.x * k * sx * 1.03 + (x0 + x1) / 2, c.y * k * depth, c.z * k * sz * 1.05 + (z0 + z1) / 2))
			v.co += Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))) * 0.018
		tone = mix(lin("#e6cfc0"), lin("#c9a99a"), r.random())
		b.add(bm, "pebble", lambda co, n: scale_col(tone, 0.62 + 0.42 * min(1.0, max(0.0, co.z)) + 0.12 * max(0.0, n.z)))
	cut = r.uniform(0.42, 0.58)
	stone(0.0 - 0.5, cut - 0.5, -0.15, 0.55, 0.25)
	stone(cut - 0.5, 0.5, -0.15, 0.5, 0.24)
	cut = r.uniform(0.25, 0.4)
	stone(-0.5, cut - 0.5, 0.5, 1.0, 0.27)
	stone(cut - 0.5, 0.5, 0.48, 1.04, 0.29)
	return b.finish()


def seaweed(name, seed, color):
	"""Algues du fond : rubans souples en bouquet."""
	b = Builder(name, seed)
	r = b.rng
	lo, hi = lin(color[0]), lin(color[1])
	for k in range(9):
		a = r.uniform(0, math.tau)
		d = r.uniform(0.05, 0.4)
		h = r.uniform(0.5, 1.0)
		bend = r.uniform(-0.25, 0.25)
		bm = bmesh.new()
		prev = None
		for s in range(5):
			t = s / 4
			w = 0.1 * (1.0 - t * 0.85)
			x = bend * math.sin(t * 3.0)
			row = (bm.verts.new((x - w, 0, t * h)), bm.verts.new((x + w, 0, t * h)))
			if prev:
				bm.faces.new((prev[0], prev[1], row[1], row[0]))
			prev = row
		bm.transform(Matrix.Translation((math.cos(a) * d, math.sin(a) * d, 0)))
		b.add(bm, "blade", lambda co, n, h=h: mix(lo, hi, min(1.0, max(0.0, co.z / h))))
	return b.finish()


def flowers(name, seed, color):
	b = Builder(name, seed)
	r = b.rng
	fc = lin(color)
	base, tip = lin(GREEN[0]), lin(GREEN[1])
	for k in range(6):
		a = r.uniform(0, math.tau)
		d = r.uniform(0.0, 0.14)
		h = r.uniform(0.2, 0.32)
		x, y = math.cos(a) * d, math.sin(a) * d
		b.add(cone(0.012, 0.012, h, 3, Matrix.Translation((x, y, 0))), "leaves", lambda co, n: mix(base, tip, 0.5))
		b.add(blob(0.05, 0, Matrix.Translation((x, y, h)) @ Matrix.Diagonal((1, 1, 0.6, 1)), r, 0.15), "flower",
			solid(scale_col(fc, r.uniform(0.85, 1.1))))
	for k in range(3):
		b.add(blob(0.09, 0, Matrix.Translation((r.uniform(-0.1, 0.1), r.uniform(-0.1, 0.1), 0.05)) @ Matrix.Diagonal((1.3, 1.3, 0.5, 1)), r, 0.2),
			"leaves", foliage_color(base, tip, r))
	return b.finish()


def daisies(name, seed, color):
	"""Petites fleurs des prés posées dans l'herbe : corolles plates à cœur jaune."""
	b = Builder(name, seed)
	r = b.rng
	fc = lin(color)
	heart = lin("#f6c63a")
	def corolla(c, rad, lobes, col, z):
		# Disque plat à bord festonné (pétales), face vers le haut.
		bm = bmesh.new()
		mid = bm.verts.new(c + Vector((0, 0, z + rad * 0.25)))
		ring = []
		n = lobes * 2
		for j in range(n):
			pa = j * math.tau / n
			rr = rad * (1.0 if j % 2 == 0 else 0.55)
			ring.append(bm.verts.new(c + Vector((math.cos(pa) * rr, math.sin(pa) * rr, z))))
		for j in range(n):
			bm.faces.new((mid, ring[j], ring[(j + 1) % n]))
		b.add(bm, "flower", solid(col))
	for k in range(r.randint(4, 6)):
		a = r.uniform(0, math.tau)
		d = r.uniform(0.05, 0.3)
		c = Vector((math.cos(a) * d, math.sin(a) * d, 0))
		z = r.uniform(0.05, 0.12)
		corolla(c, 0.075, 5, scale_col(fc, r.uniform(0.9, 1.05)), z)
		corolla(c, 0.025, 3, heart, z + 0.012)
	return b.finish()


def planter(name, seed, color):
	"""Pot en terre cuite avec un géranium."""
	b = Builder(name, seed)
	r = b.rng
	b.add(cone(0.3, 0.4, 0.5, 12, Matrix()), "plain", lambda co, n: scale_col(lin("#b0674a"), 0.85 + 0.15 * (co.z / 0.5)))
	b.add(cone(0.43, 0.43, 0.08, 12, Matrix.Translation((0, 0, 0.47))), "plain", solid(lin("#a55e43")))
	base, light = lin(GREEN[0]), lin(GREEN[1])
	for k in range(4):
		a = k * math.tau / 4
		b.add(blob(0.24, 1, Matrix.Translation((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.66)), r, 0.3, 0.8, 2.4), "leaves", foliage_color(base, light, r))
	fc = lin(color)
	for k in range(7):
		a = r.uniform(0, math.tau)
		b.add(blob(0.07, 0, Matrix.Translation((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.85 + r.uniform(0, 0.1))), r, 0.2), "flower",
			solid(scale_col(fc, r.uniform(0.85, 1.1))))
	return b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for i in range(3):
		plane_tree("tree_plane_%d" % i, 100 + i)
	for i in range(2):
		stone_pine("tree_pine_%d" % i, 200 + i)
		olive("tree_olive_%d" % i, 300 + i)
		cypress("tree_cypress_%d" % i, 400 + i)
		palm("palm_%d" % i, 500 + i)
	for i in range(3):
		bush("bush_%d" % i, 600 + i)
	bush("bush_flower_0", 650, "#e0307a")  # bougainvillier
	bush("bush_flower_1", 651, "#e9e4d8")  # laurier blanc
	hedge("hedge_0", 700)
	for i in range(4):
		tuft("tuft_%d" % i, 800 + i, 0.5 + i * 0.09, 11 + i * 2)
	tuft("tuft_dry_0", 850, 0.42, 9, ("#8c8a3e", "#e6d27a"))
	for i in range(3):
		# Trois tailles : la grande touffe, la moyenne, la petite du bord.
		reach, count = ((0.74, 42), (0.56, 28), (0.36, 14))[i]
		tall_grass("tallgrass_%d" % i, 1000 + i, reach, count)
		tall_grass("drygrass_%d" % i, 1010 + i, reach, count, ("#6f6a34", "#b8a050", "#e4d08a"))
	for i in range(3):
		pebble_wall("pebblewall_%d" % i, 1020 + i)
	seaweed("seaweed_0", 1030, ("#1b4f7a", "#3f9ec0"))
	seaweed("seaweed_1", 1031, ("#1f6a4a", "#5cc07a"))
	flowers("flowers_0", 900, "#ee4a6e")
	flowers("flowers_1", 901, "#f7cf33")
	flowers("flowers_2", 902, "#9a6fe0")
	flowers("flowers_3", 903, "#eeebe4")
	daisies("daisies_0", 920, "#f7f5ee")
	daisies("daisies_1", 921, "#7d93f0")
	daisies("daisies_2", 922, "#f2a6c8")
	planter("planter_0", 950, "#ea3350")
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects)
	print("exported", OUT, len(bpy.data.objects), "objects", tris, "triangles")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
