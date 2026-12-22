# Formes simples partagées par les scripts Blender (mobilier de rue).
import math

import bmesh
from mathutils import Vector, Matrix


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
