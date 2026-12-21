# Personnages de Port-Mirabelle (pièces de figurine), modelés dans Blender par script.
# Lancer : tools/blender/build.sh  (ou : python characters.py <sortie.glb> avec le module bpy)
#
# Style figurine en pâte à modeler : grosse tête ronde, grands yeux noirs brillants, joues roses,
# petit nez, coiffures en grosses mèches, corps en haricot, mains en moufle, bottines rondes.
# Le personnage regarde vers +x, z vers le haut. Les pièces s'emboîtent dans CharacterModel :
#   head_0, hair_* : origine au centre de la tête ;
#   torso_* : origine au sol, sous le personnage ;
#   arm_0 : origine à l'épaule, le bras pend vers -z ; leg_0 : origine à la hanche, pied au sol (-0.36).
# Matériaux (le jeu choisit la couleur selon l'apparence du personnage) :
#   skin, eye, white, cheek, mouth, hair, cloth, cloth2 (manteau, capuche…), pants, shoe,
#   hat, band, inner, tie ; accessoires : frame, lens, strap, case, screen ;
#   armes : wood, grip, metal, blade, accent.
import math
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix, noise

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from plants import lin, scale_col, Builder  # noqa: E402
from vehicles import rbox  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "characters.glb"
W = lin("#ffffff")


def shade(co, n):
	"""Blanc légèrement assombri dessous : la teinte vient du matériau du jeu."""
	return scale_col(W, 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.5 + 0.5)))


def ball(c, r, sub=3, sx=1.0, sy=1.0, sz=1.0, lumpy=0.0, seed=0):
	"""Boule lisse (ou un peu modelée à la main si lumpy)."""
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
	rng = random.Random(seed)
	off = Vector((rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)))
	for v in bm.verts:
		k = 1.0 + lumpy * noise.noise(v.co * 2.2 + off)
		v.co = Vector((v.co.x * r * sx * k, v.co.y * r * sy * k, v.co.z * r * sz * k))
	bm.transform(Matrix.Translation(c))
	return bm


def bean(z0, z1, r0, r1, seg=16, rings=10, sy=1.0, sx=1.0):
	"""Forme de haricot / gélule à rayon variable (bas r0, haut r1), bouts arrondis."""
	bm = bmesh.new()
	rows = []
	h = z1 - z0
	for i in range(rings + 1):
		t = i / rings
		# Profil : arrondi aux deux bouts (demi-cercles), rayon qui passe de r0 à r1.
		a = math.pi * t
		z = z0 + h * (1 - math.cos(a)) / 2
		r = (r0 + (r1 - r0) * t) * max(0.0, math.sin(a)) ** 0.55
		row = []
		for j in range(seg):
			b = 2 * math.pi * j / seg
			row.append(bm.verts.new((math.cos(b) * r * sx, math.sin(b) * r * sy, z)))
		rows.append(row)
	for i in range(rings):
		for j in range(seg):
			bm.faces.new((rows[i][j], rows[i][(j + 1) % seg], rows[i + 1][(j + 1) % seg], rows[i + 1][j]))
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def tube(a, b, r0, r1, seg=10):
	"""Membre : gélule de a à b, plus fine en b."""
	a, b = Vector(a), Vector(b)
	d = b - a
	bm = bean(0, d.length, r0, r1, seg, 8)
	rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
	bm.transform(Matrix.Translation(a) @ rot)
	return bm


def head():
	b = Builder("head_0", 1)
	# Tête ronde, un peu plus large que haute, menton doux.
	b.add(ball((0, 0, 0), 0.3, 3, 1.0, 1.04, 0.95), "skin", shade)
	for s in (-1, 1):
		b.add(ball((-0.02, s * 0.3, -0.02), 0.07, 2, 0.6, 0.5, 1.0), "skin", shade)  # oreilles
		# Grands yeux noirs en amande verticale, reflet blanc.
		b.add(ball((0.255, s * 0.105, 0.0), 0.062, 3, 0.45, 0.8, 1.15), "eye", shade)
		b.add(ball((0.285, s * 0.105 - 0.012, 0.035), 0.018, 2, 0.5, 1.0, 1.0), "white", lambda co, n: W)
		b.add(ball((0.24, s * 0.19, -0.09), 0.05, 2, 0.35, 1.0, 0.7), "cheek", lambda co, n: W)
	b.add(ball((0.3, 0, -0.06), 0.03, 2, 0.8, 1.0, 0.9), "skin", shade)  # petit nez
	b.add(ball((0.275, 0, -0.135), 0.035, 2, 0.35, 1.0, 0.35), "mouth", lambda co, n: W)
	return b.finish()


def locks(b, mat, center, radius, n, rng, spread=(1.0, 1.0, 1.0), size=(0.11, 0.16), only_back=False, zmin=-0.05):
	"""Mèches : des boules modelées posées sur la calotte (coiffure en pâte à modeler)."""
	for k in range(n):
		u = rng.uniform(0, 1)
		v = rng.uniform(0, 2 * math.pi)
		z = zmin + (1 - zmin) * u ** 0.7
		rr = math.sqrt(max(0.0, 1 - z * z))
		d = Vector((math.cos(v) * rr, math.sin(v) * rr, z))
		if only_back and d.x > -0.2:
			continue
		if d.x > 0.45 and z < 0.55:
			continue  # le visage reste dégagé
		p = Vector(center) + Vector((d.x * spread[0], d.y * spread[1], d.z * spread[2])) * radius
		b.add(ball(p, rng.uniform(*size), 2, 1.0, 1.0, 0.85, 0.12, k), mat, shade)


def cap_shell(b, mat, r=0.315, fringe=True):
	"""Calotte de cheveux : demi-sphère bombée qui couvre le haut et l'arrière de la tête."""
	bm = ball((0, 0, 0), r, 3, 1.0, 1.04, 0.98, 0.04, 3)
	# On ne garde que le haut et l'arrière (le visage reste libre).
	kill = [v for v in bm.verts if v.co.z < -0.12 + max(0.0, v.co.x) * 0.25 - (0.12 if v.co.x < -0.05 else 0.0) or (v.co.x > 0.12 and v.co.z < 0.1)]
	bmesh.ops.delete(bm, geom=kill, context="VERTS")
	b.add(bm, mat, shade)
	if fringe:
		# Frange en trois grosses mèches.
		for k, y in enumerate((-0.13, 0.0, 0.13)):
			b.add(ball((0.2, y, 0.16 - abs(y) * 0.3), 0.09, 2, 0.8, 1.0, 0.75, 0.1, 10 + k), mat, shade)


def hair(name, style):
	b = Builder(name, 2)
	rng = random.Random(hash(style) % 1000)
	if style == "short":
		cap_shell(b, "hair")
		locks(b, "hair", (-0.02, 0, 0.02), 0.3, 26, rng, size=(0.08, 0.12), zmin=0.0)
	elif style == "bun":
		cap_shell(b, "hair")
		b.add(ball((-0.16, 0, 0.29), 0.13, 3, 1.0, 1.0, 0.95, 0.08, 4), "hair", shade)
	elif style == "long":
		cap_shell(b, "hair")
		bm = bean(-0.42, 0.12, 0.26, 0.28, 16, 8, 1.15, 0.6)
		bm.transform(Matrix.Translation((-0.13, 0, 0)))
		b.add(bm, "hair", shade)
	elif style == "cap":
		b.add(ball((0, 0, 0.02), 0.318, 4, 1.0, 1.04, 0.82, 0.0), "cloth", shade)
		bm = ball((0.26, 0, 0.06), 0.2, 3, 1.15, 1.0, 0.12)
		b.add(bm, "cloth", shade)
		b.add(ball((-0.02, 0, 0.27), 0.03, 2), "white", lambda co, n: W)
	elif style == "bowler":
		b.add(bmesh_disc(0.36, 0.035, (-0.02, 0, 0.2)), "hat", shade)
		b.add(ball((-0.02, 0, 0.22), 0.25, 3, 1.0, 1.0, 0.95), "hat", shade)
		b.add(bmesh_disc(0.255, 0.05, (-0.02, 0, 0.25)), "band", shade)
	elif style == "beret":
		bm = ball((-0.03, 0, 0.24), 0.29, 3, 1.0, 1.0, 0.32)
		bm.transform(Matrix.Translation((-0.03, 0, 0.24)) @ Matrix.Rotation(-0.2, 4, "Y") @ Matrix.Translation((0.03, 0, -0.24)))
		b.add(bm, "cloth2", shade)
		b.add(ball((-0.05, 0, 0.33), 0.03, 2), "cloth2", shade)
		cap_shell(b, "hair", 0.31, fringe=True)
	elif style == "sunhat":
		b.add(bmesh_disc(0.5, 0.03, (-0.02, 0, 0.2)), "hat", shade)
		b.add(ball((-0.02, 0, 0.2), 0.25, 3, 1.0, 1.0, 1.1), "hat", shade)
		b.add(bmesh_disc(0.255, 0.05, (-0.02, 0, 0.23)), "band", shade)
	elif style == "bunny":
		bm = ball((-0.03, 0, 0.03), 0.335, 3, 1.0, 1.04, 1.05)
		# Ouverture du visage.
		bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x > 0.05 and v.co.z < 0.2 and abs(v.co.y) < 0.27], context="VERTS")
		b.add(bm, "cloth2", shade)
		for s in (-1, 1):
			ear = tube((-0.06, s * 0.12, 0.28), (-0.1, s * 0.2, 0.68), 0.075, 0.06, 10)
			b.add(ear, "cloth2", shade)
			b.add(tube((-0.02, s * 0.125, 0.32), (-0.055, s * 0.2, 0.64), 0.035, 0.03, 8), "inner", shade)
	elif style == "beanie":
		bm = ball((-0.02, 0, 0.06), 0.325, 3, 1.0, 1.04, 1.0)
		bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.12], context="VERTS")
		b.add(bm, "cloth2", shade)
		b.add(bmesh_disc(0.31, 0.08, (-0.02, 0, 0.13), sub=24), "cloth2", shade)
		b.add(ball((-0.04, 0, 0.42), 0.085, 2, 1, 1, 1, 0.15), "white", shade)
		cap_shell(b, "hair", 0.305, fringe=False)
	return b.finish()


def bmesh_disc(r, h, c, sub=24):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=sub, radius1=r, radius2=r, depth=h)
	bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(h / 2 - 0.002, 0.02), segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
	bm.transform(Matrix.Translation(c))
	return bm


def torso(name, kind):
	b = Builder(name, 3)
	if kind in ("tee", "suit", "hoodie", "coat", "dress"):
		# Buste en haricot : plus large aux épaules, ventre rond.
		b.add(bean(0.34, 0.9, 0.2, 0.21, 18, 10, 1.0, 0.86), "cloth", shade)
		b.add(bean(0.32, 0.5, 0.2, 0.2, 18, 6, 1.0, 0.86), "pants", shade)  # ceinture / bassin
	if kind == "dress":
		b.add(bean(0.14, 0.62, 0.32, 0.2, 18, 8, 1.0, 1.0), "cloth", shade)
	elif kind == "coat":
		b.add(bean(0.18, 0.9, 0.24, 0.22, 18, 10, 1.0, 0.9), "cloth2", shade)
		b.add(ball((0.13, 0, 0.82), 0.1, 2, 0.6, 1.2, 0.6), "cloth", shade)  # col du haut
	elif kind == "hoodie":
		b.add(ball((-0.17, 0, 0.88), 0.17, 3, 0.7, 1.1, 0.8, 0.05), "cloth", shade)
		for s in (-1, 1):
			b.add(tube((0.17, s * 0.05, 0.8), (0.19, s * 0.06, 0.58), 0.013, 0.013, 6), "white", lambda co, n: W)
		b.add(ball((0.17, 0, 0.5), 0.1, 2, 0.4, 1.4, 0.6), "cloth", shade)  # poche ventrale
	elif kind == "suit":
		b.add(tube((0.18, 0, 0.82), (0.2, 0, 0.55), 0.035, 0.045, 8), "tie", shade)
		for s in (-1, 1):
			b.add(ball((0.15, s * 0.07, 0.84), 0.06, 2, 0.5, 1.0, 1.0), "white", lambda co, n: W)
	return b.finish()


def arm():
	b = Builder("arm_0", 4)
	b.add(tube((0, 0, 0.04), (0, 0, -0.22), 0.07, 0.06, 12), "cloth", shade)
	# Main en moufle, pouce rond.
	b.add(ball((0.0, 0, -0.27), 0.075, 3, 0.85, 0.75, 1.0), "skin", shade)
	b.add(ball((0.04, 0.02, -0.24), 0.03, 2), "skin", shade)
	return b.finish()


def leg():
	b = Builder("leg_0", 5)
	b.add(tube((0, 0, 0.02), (0, 0, -0.24), 0.09, 0.075, 12), "pants", shade)
	# Bottine ronde, bout relevé, semelle claire.
	b.add(ball((0.04, 0, -0.29), 0.1, 3, 1.35, 0.95, 0.72), "shoe", shade)
	b.add(ball((0.04, 0, -0.335), 0.1, 3, 1.38, 0.98, 0.22), "white", shade)
	return b.finish()


# ————————————————————— Accessoires et armes —————————————————————
# Mêmes repères que le jeu (Godot (x, y, z) = Blender (x, -z, y)) :
#   glasses_0 : repère de la tête ; backpack_0, bag_0 : repère du corps (sol) ;
#   phone_0 : repère du bras ; weapon_* : repère de la main (le bras pend vers -z, avant = +x).

def plain(co, n):
	return W


def glasses():
	b = Builder("glasses_0", 20, smooth_angle=0.75)
	for s in (-1, 1):
		b.add(bmesh_disc_x(0.08, 0.025, (0.285, s * 0.1, 0.03)), "frame", plain)
		b.add(bmesh_disc_x(0.062, 0.03, (0.29, s * 0.1, 0.03)), "lens", plain)
		b.add(tube((0.27, s * 0.17, 0.05), (0.12, s * 0.27, 0.06), 0.013, 0.013, 6), "frame", plain)
	b.add(tube((0.29, -0.03, 0.05), (0.29, 0.03, 0.05), 0.014, 0.014, 6), "frame", plain)
	return b.finish()


# Masques (étape 17) : repère de la tête, comme les lunettes. Matériaux cloth (teinte choisie),
# trim (liseré), gold (dorure du loup).

def masks():
	# Cagoule : une calotte un peu plus grande que la tête, trouée aux yeux et à la bouche.
	b = Builder("mask_balaclava", 29, smooth_angle=0.9)
	bm = ball((0, 0, 0.0), 0.322, 3, 1.0, 1.05, 1.0)
	kill = []
	for v in bm.verts:
		c = v.co
		eyes = c.x > 0.18 and abs(c.z - 0.01) < 0.075 and abs(c.y) < 0.2
		mouth = c.x > 0.22 and abs(c.z + 0.135) < 0.045 and abs(c.y) < 0.07
		if eyes or mouth or c.z < -0.27:
			kill.append(v)
	bmesh.ops.delete(bm, geom=kill, context="VERTS")
	b.add(bm, "cloth", shade)
	# Liseré autour des yeux, pompon de laine au sommet.
	b.add(tube((0.29, -0.2, 0.09), (0.29, 0.2, 0.09), 0.018, 0.018, 6), "trim", plain)
	b.add(tube((0.29, -0.2, -0.07), (0.29, 0.2, -0.07), 0.018, 0.018, 6), "trim", plain)
	b.add(ball((0, 0, -0.27), 0.25, 2, 1.0, 1.0, 0.25), "cloth", shade)  # col roulé
	b.finish()

	# Bandana : un foulard noué sur le bas du visage, pointe vers le bas, nœud derrière.
	b = Builder("mask_bandana", 30, smooth_angle=0.9)
	bm = ball((0, 0, 0.0), 0.318, 3, 1.0, 1.05, 1.0)
	kill = [v for v in bm.verts if v.co.z > -0.035 or v.co.z < -0.245]
	bmesh.ops.delete(bm, geom=kill, context="VERTS")
	b.add(bm, "cloth", shade)
	tri = bmesh.new()
	a = tri.verts.new((0.3, -0.14, -0.2))
	c = tri.verts.new((0.3, 0.14, -0.2))
	d = tri.verts.new((0.27, 0.0, -0.36))
	tri.faces.new((a, c, d))
	dup = bmesh.ops.duplicate(tri, geom=tri.faces[:])
	bmesh.ops.reverse_faces(tri, faces=[f for f in dup["geom"] if isinstance(f, bmesh.types.BMFace)])
	b.add(tri, "cloth", plain)
	b.add(ball((-0.31, 0, -0.12), 0.05, 2, 0.8, 1.2, 0.8), "cloth", shade)
	for s_ in (-1, 1):
		b.add(tube((-0.32, s_ * 0.02, -0.13), (-0.4, s_ * 0.07, -0.26), 0.022, 0.012, 6), "trim", plain)
	b.finish()

	# Loup de carnaval : un masque des yeux galbé, liseré doré, petites cornes en volute.
	b = Builder("mask_carnival", 31, smooth_angle=0.9)
	bm = ball((0, 0, 0.0), 0.33, 3, 1.0, 1.06, 1.0)
	kill = []
	for v in bm.verts:
		c = v.co
		keep = c.x > 0.12 and -0.07 < c.z < 0.12 + 0.12 * abs(c.y) and abs(c.y) < 0.29
		hole = c.x > 0.2 and abs(c.z - 0.01) < 0.05 and 0.04 < abs(c.y) < 0.17
		if not keep or hole:
			kill.append(v)
	bmesh.ops.delete(bm, geom=kill, context="VERTS")
	b.add(bm, "cloth", shade)
	for s_ in (-1, 1):
		b.add(tube((0.27, s_ * 0.16, 0.12), (0.2, s_ * 0.27, 0.22), 0.02, 0.008, 6), "gold", plain)
		b.add(tube((0.12, s_ * 0.3, 0.02), (-0.15, s_ * 0.31, 0.03), 0.01, 0.01, 5), "trim", plain)
	b.add(tube((0.33, -0.05, 0.08), (0.33, 0.05, 0.08), 0.012, 0.012, 5), "gold", plain)
	b.finish()


def bmesh_disc_x(r, h, c, sub=12):
	"""Disque dont l'axe regarde devant (+x)."""
	bm = bmesh_disc(r, h, (0, 0, 0), sub)
	bm.transform(Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
	return bm


def backpack():
	b = Builder("backpack_0", 21, smooth_angle=0.75)
	b.add(rbox(-0.34, -0.14, -0.17, 0.17, 0.46, 0.84, 0.08, 3), "cloth", shade)
	b.add(rbox(-0.39, -0.3, -0.12, 0.12, 0.5, 0.68, 0.05, 2), "cloth", shade)  # poche
	b.add(rbox(-0.36, -0.2, -0.17, 0.17, 0.74, 0.86, 0.06, 2), "strap", shade)  # rabat
	for s in (-1, 1):
		b.add(tube((-0.2, s * 0.1, 0.86), (0.05, s * 0.1, 0.93), 0.022, 0.022, 6), "strap", plain)
		b.add(tube((0.05, s * 0.1, 0.93), (0.17, s * 0.1, 0.6), 0.022, 0.022, 6), "strap", plain)
	return b.finish()


def satchel():
	b = Builder("bag_0", 22, smooth_angle=0.75)
	b.add(rbox(-0.1, 0.13, 0.21, 0.3, 0.3, 0.5, 0.04, 2), "cloth", shade)
	b.add(rbox(-0.11, 0.14, 0.27, 0.32, 0.4, 0.52, 0.03, 2), "strap", shade)  # rabat
	b.add(tube((0.15, 0.24, 0.5), (0.13, -0.12, 0.9), 0.02, 0.02, 6), "strap", plain)
	b.add(tube((-0.13, 0.24, 0.5), (-0.12, -0.12, 0.9), 0.02, 0.02, 6), "strap", plain)
	return b.finish()


def phone():
	b = Builder("phone_0", 23, smooth_angle=0.75)
	b.add(rbox(-0.02, 0.13, -0.045, 0.045, -0.335, -0.31, 0.012, 2), "case", plain)
	b.add(rbox(0.0, 0.11, -0.035, 0.035, -0.312, -0.305, 0.005, 1), "screen", plain)
	return b.finish()


def umbrella():
	"""Parapluie tenu à droite (étape 18 : pluie) : dôme à huit pans festonnés, baleines, mât, poignée en crosse.
	Origine au sol sous le personnage, comme le torse ; la toile (« cloth ») prend la couleur du passant."""
	b = Builder("umbrella_0", 32, smooth_angle=0.6)
	cx, cy, top = 0.08, -0.07, 1.86
	ribs = 8
	seg = ribs * 6
	rings = 7
	bm = bmesh.new()
	tip = bm.verts.new((cx, cy, top))
	rows = []
	for i in range(1, rings + 1):
		t = i / rings
		row = []
		for j in range(seg):
			a = 2 * math.pi * j / seg
			# Entre deux baleines, la toile se creuse un peu et le bord remonte : festons.
			between = abs(math.sin(a * ribs / 2))
			r = 0.64 * math.sin(t * math.pi / 2) * (1.0 - 0.05 * between * t)
			z = top - 0.3 * t ** 1.6 + 0.05 * between * t ** 3
			row.append(bm.verts.new((cx + math.cos(a) * r, cy + math.sin(a) * r, z)))
		rows.append(row)
	for j in range(seg):
		bm.faces.new((tip, rows[0][j], rows[0][(j + 1) % seg]))
	for i in range(rings - 1):
		for j in range(seg):
			bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % seg], rows[i][(j + 1) % seg]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	# Toile visible des deux côtés : on double la surface, retournée, un rien en dessous.
	under = bm.copy()
	for v in under.verts:
		v.co.z -= 0.012
	bmesh.ops.reverse_faces(under, faces=under.faces)
	b.add(bm, "cloth", shade)
	b.add(under, "cloth", lambda co, n: scale_col(W, 0.62))
	# Baleines (bout de chaque pan) et embout.
	for k in range(ribs):
		a = 2 * math.pi * k / ribs
		b.add(ball((cx + math.cos(a) * 0.645, cy + math.sin(a) * 0.645, top - 0.3), 0.018, 1), "strap", plain)
	b.add(ball((cx, cy, top + 0.03), 0.025, 1), "strap", plain)
	# Mât depuis la main (bras tendu devant, à droite) jusqu'au centre du dôme, poignée en crosse.
	hand = (0.27, -0.25, 0.5)
	b.add(tube(hand, (cx, cy, top), 0.012, 0.012, 6), "strap", plain)
	b.add(tube((0.27, -0.25, 0.56), (0.27, -0.25, 0.44), 0.022, 0.022, 8), "strap", plain)
	b.add(tube((0.27, -0.25, 0.44), (0.33, -0.25, 0.4), 0.022, 0.022, 8), "strap", plain)
	return b.finish()


def weapons():
	b = Builder("weapon_bat", 24, smooth_angle=0.75)
	b.add(ball((0, 0, 0.06), 0.05, 2, 1, 1, 0.5), "wood", shade)
	b.add(tube((0, 0, 0.05), (0, 0, -0.32), 0.032, 0.04, 10), "grip", shade)
	b.add(tube((0, 0, -0.3), (0, 0, -0.9), 0.042, 0.075, 12), "wood", shade)
	b.finish()

	b = Builder("weapon_knife", 25, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.03, -0.022, 0.022, -0.1, 0.03, 0.018, 2), "grip", shade)
	b.add(rbox(-0.045, 0.045, -0.03, 0.03, -0.12, -0.1, 0.008, 1), "metal", plain)
	bm = rbox(-0.03, 0.035, -0.006, 0.006, -0.33, -0.12, 0.004, 1, taper=None)
	for v in bm.verts:
		if v.co.z < -0.3:
			v.co.x = min(v.co.x, -0.03 + (v.co.z + 0.33) * 2.0)
	b.add(bm, "blade", plain)
	b.finish()

	b = Builder("weapon_taser", 26, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.2, -0.04, 0.04, -0.06, 0.03, 0.03, 2), "accent", shade)
	b.add(rbox(-0.03, 0.05, -0.032, 0.032, -0.16, -0.03, 0.025, 2), "grip", shade)
	b.add(rbox(0.19, 0.23, -0.035, 0.035, -0.05, 0.02, 0.012, 1), "grip", plain)
	for s in (-1, 1):
		b.add(tube((0.22, s * 0.018, -0.015), (0.25, s * 0.018, -0.015), 0.006, 0.006, 5), "metal", plain)
	b.finish()

	b = Builder("weapon_pistol", 27, smooth_angle=0.75)
	b.add(rbox(-0.03, 0.22, -0.026, 0.026, -0.02, 0.045, 0.015, 2), "metal", shade)
	bm = rbox(-0.03, 0.04, -0.024, 0.024, -0.16, -0.01, 0.015, 2)
	bm.transform(Matrix.Translation((0.0, 0, -0.02)) @ Matrix.Rotation(-0.25, 4, "Y") @ Matrix.Translation((0.0, 0, 0.02)))
	b.add(bm, "grip", shade)
	b.add(tube((0.05, 0, -0.03), (0.08, 0, -0.06), 0.008, 0.008, 5), "metal", plain)
	b.finish()

	b = Builder("weapon_shotgun", 28, smooth_angle=0.75)
	b.add(tube((-0.02, 0, 0.0), (0.64, 0, 0.0), 0.028, 0.028, 10), "metal", shade)
	b.add(tube((0.0, 0, -0.045), (0.5, 0, -0.045), 0.022, 0.022, 8), "metal", shade)
	b.add(rbox(0.28, 0.44, -0.038, 0.038, -0.08, -0.015, 0.025, 2), "wood", shade)  # pompe
	b.add(rbox(-0.08, 0.06, -0.034, 0.034, -0.07, 0.035, 0.02, 2), "metal", shade)  # boîte de culasse
	bm = rbox(-0.34, -0.06, -0.034, 0.034, -0.12, 0.02, 0.03, 2, taper=None)
	for v in bm.verts:
		if v.co.x < -0.2 and v.co.z < -0.05:
			v.co.z -= 0.05
	b.add(bm, "wood", shade)
	b.finish()

	# Lot D : clé à molette, bombe au poivre, fumigène, revolver, pistolet-mitrailleur, fusil de précision.
	b = Builder("weapon_wrench", 40, smooth_angle=0.75)
	b.add(rbox(-0.022, 0.022, -0.012, 0.012, -0.34, 0.02, 0.008, 1), "metal", shade)
	b.add(rbox(-0.05, 0.05, -0.016, 0.016, -0.42, -0.33, 0.012, 2), "metal", shade)
	b.add(rbox(-0.012, 0.05, -0.017, 0.017, -0.47, -0.41, 0.008, 1), "metal", shade)
	b.add(rbox(-0.026, 0.026, -0.016, 0.016, -0.14, 0.03, 0.012, 2), "accent", shade)
	b.finish()

	b = Builder("weapon_pepper", 41, smooth_angle=0.75)
	b.add(tube((0, 0, -0.1), (0, 0, 0.06), 0.028, 0.028, 12), "accent", shade)
	b.add(ball((0, 0, 0.07), 0.026, 2, 1, 1, 0.6), "grip", shade)
	b.add(rbox(0.0, 0.04, -0.008, 0.008, 0.075, 0.095, 0.004, 1), "grip", plain)
	b.finish()

	b = Builder("weapon_smoke", 42, smooth_angle=0.75)
	b.add(tube((0, 0, -0.12), (0, 0, 0.04), 0.035, 0.035, 12), "metal", shade)
	b.add(tube((0, 0, 0.04), (0, 0, 0.07), 0.028, 0.02, 10), "grip", shade)
	b.add(tube((0, 0, -0.06), (0, 0, -0.02), 0.037, 0.037, 12), "accent", plain)
	b.add(tube((0.02, 0, 0.07), (0.06, 0, -0.05), 0.006, 0.006, 5), "blade", plain)
	b.finish()

	b = Builder("weapon_revolver", 43, smooth_angle=0.75)
	b.add(tube((0.03, 0, 0.02), (0.27, 0, 0.02), 0.014, 0.014, 8), "metal", shade)
	b.add(tube((0.0, 0, 0.012), (0.07, 0, 0.012), 0.032, 0.032, 10), "metal", shade)
	b.add(rbox(-0.04, 0.03, -0.02, 0.02, -0.01, 0.045, 0.012, 2), "metal", shade)
	bm = rbox(-0.04, 0.02, -0.022, 0.022, -0.15, 0.0, 0.016, 2)
	bm.transform(Matrix.Rotation(-0.35, 4, "Y"))
	b.add(bm, "wood", shade)
	b.finish()

	b = Builder("weapon_smg", 44, smooth_angle=0.75)
	b.add(rbox(-0.06, 0.24, -0.03, 0.03, -0.03, 0.05, 0.015, 2), "metal", shade)
	b.add(tube((0.24, 0, 0.015), (0.33, 0, 0.015), 0.012, 0.012, 8), "metal", plain)
	b.add(rbox(-0.02, 0.03, -0.022, 0.022, -0.16, -0.02, 0.012, 2), "grip", shade)
	b.add(rbox(0.07, 0.11, -0.018, 0.018, -0.2, -0.02, 0.01, 1), "metal", shade)
	b.add(rbox(-0.2, -0.06, -0.012, 0.012, -0.02, 0.03, 0.008, 1), "grip", plain)
	b.finish()

	b = Builder("weapon_sniper", 45, smooth_angle=0.75)
	b.add(tube((-0.02, 0, 0.0), (0.82, 0, 0.0), 0.018, 0.018, 10), "metal", shade)
	b.add(tube((0.05, 0, 0.07), (0.32, 0, 0.07), 0.026, 0.026, 12), "grip", shade)
	for x in (0.1, 0.27):
		b.add(rbox(x - 0.012, x + 0.012, -0.01, 0.01, 0.0, 0.05, 0.004, 1), "grip", plain)
	b.add(rbox(-0.08, 0.36, -0.032, 0.032, -0.07, 0.025, 0.02, 2), "wood", shade)
	bm = rbox(-0.4, -0.08, -0.03, 0.03, -0.12, 0.025, 0.025, 2, taper=None)
	for v in bm.verts:
		if v.co.x < -0.25 and v.co.z < -0.05:
			v.co.z -= 0.04
	b.add(bm, "wood", shade)
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	head()
	for st in ("short", "bun", "long", "cap", "bowler", "beret", "sunhat", "bunny", "beanie"):
		hair("hair_" + st, st)
	for k in ("tee", "dress", "coat", "hoodie", "suit"):
		torso("torso_" + k, k)
	arm()
	leg()
	glasses()
	masks()
	backpack()
	satchel()
	phone()
	umbrella()
	weapons()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
