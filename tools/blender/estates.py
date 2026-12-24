# Les nouveaux coups (étape 41, lot D) : le distributeur arraché, les sacs du fourgon, les villas à cambrioler et la bastide.
# Tout est sculpté par script, rien d'importé.
# Lancer : tools/blender/build.sh  (ou : python estates.py <sortie.glb> avec le module bpy)
#
# Repères : ceux de rooms.py (façade vers Blender -y, origine au sol, au milieu). « lo_* » : ce qui s'emporte.
import math
import random
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
from mathutils import Matrix
from plants import lin, scale_col, Builder, solid, mix  # noqa: E402
from shapes import rbox  # noqa: E402
from street import ao, cyl  # noqa: E402
from rooms import at, ball, moved, bottle, W, WALNUT, WALNUT_D, OAK, BRASS, BRASS_D, CREAM, MARBLE, DARK, IRON, STEEL, STEEL_D, WARM  # noqa: E402
from halls import box, tube, ring, lathe  # noqa: E402

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "estates_kit.glb"
SILVER = lin("#d6d8dc")
GOLD = lin("#e0b04a")
CANVAS = lin("#c9b489")
WINE = lin("#5a1f2c")
WHITE = lin("#f4efe4")


# ————————————————————— Dans la rue —————————————————————

def atm_hole():
	"""Là où était le distributeur : dalles soulevées, trou noir, goujons tordus, deux câbles qui pendent."""
	b = Builder("cp_atm_hole_0", 401, smooth_angle=0.6)
	rng = random.Random(4)
	b.add(rbox(-0.4, 0.4, -0.16, 0.4, 0.0, 0.012, 0.0, 1), "plain", solid(lin("#17161a")))
	for i in range(13):
		a = i / 13 * math.tau
		r = 0.5 + rng.uniform(-0.03, 0.12)
		s = rng.uniform(0.07, 0.16)
		x, y = math.cos(a) * r, 0.12 + math.sin(a) * r * 0.72
		m = Matrix.Translation((x, y, 0.02)) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X")
		b.add(moved(rbox(-s, s, -s * 0.7, s * 0.7, -0.02, 0.05, 0.012, 1), m), "plain", solid(scale_col(lin("#b9ab93"), rng.uniform(0.75, 1.05))))
	for x, y in ((-0.3, -0.05), (0.3, -0.05), (-0.3, 0.32), (0.3, 0.32)):
		b.add(tube([(x, y, 0.0), (x + 0.01, y - 0.02, 0.08), (x + 0.05, y - 0.07, 0.12)], [0.016, 0.015, 0.013], 6), "metal", solid(STEEL_D))
	for x, c in ((-0.08, "#c9412f"), (0.06, "#2f5d8c")):
		b.add(tube([(x, 0.3, 0.0), (x * 1.4, 0.24, 0.16), (x * 3.0, 0.1, 0.17), (x * 4.4, -0.08, 0.05), (x * 5.0, -0.2, 0.03)], [0.014] * 5, 6), "plain", solid(lin(c)))
		b.add(tube([(x * 5.0, -0.2, 0.03), (x * 5.2, -0.25, 0.035)], [0.006] * 2, 5), "metal", solid(lin("#d98a4a")))
	b.finish()


def money_bag():
	"""Le sac du convoyeur : toile épaisse, col froncé tenu par une sangle, plomb rouge. Tenu par son col (origine en haut)."""
	b = Builder("cp_money_bag_0", 402, smooth_angle=1.1)
	b.add(lathe([(0.0, -0.5), (0.13, -0.5), (0.185, -0.44), (0.2, -0.33), (0.18, -0.2), (0.11, -0.1), (0.055, -0.06), (0.05, -0.03), (0.085, 0.03), (0.075, 0.045), (0.0, 0.0)], 18), "plain", ao(CANVAS, -0.5, 0.0, 0.62))
	b.add(moved(ring(0.056, 0.014, 16, 6), Matrix.Translation((0, 0, -0.045))), "plain", solid(lin("#5a4630")))
	b.add(ball(0.02, 0.0, -0.075, -0.05, 2), "plain", solid(lin("#b23a30")))
	# La marque de la banque : une mirabelle dans un rond.
	b.add(moved(cyl(0.062, 0.062, 0.008, 0, 18), Matrix.Translation((0, -0.197, -0.3)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin("#4a3a6a")))
	b.add(ball(0.03, 0.0, -0.2, -0.3, 2), "plain", solid(lin("#e8b84a")))
	b.finish()


def bag_rack():
	"""L'intérieur du fourgon : une étagère de fer et ses bacs (les sacs sont à part)."""
	b = Builder("cp_bag_rack_0", 403, smooth_angle=0.7)
	for x in (-0.62, 0.62):
		for y in (-0.24, 0.24):
			box(b, x, y, 0, 0.05, 0.05, 1.1, IRON, "metal", 0.006)
	for z in (0.08, 0.6):
		box(b, 0, 0, z, 1.3, 0.54, 0.04, STEEL_D, "metal", 0.008)
	b.finish()


# ————————————————————— Ce qui s'emporte —————————————————————

def painting():
	"""Un paysage dans son cadre doré, face vers -y, centré ; 1,1 × 0,8 m : il se porte à deux mains."""
	b = Builder("lo_painting_0", 410, smooth_angle=0.7)
	w, h = 0.55, 0.4
	b.add(rbox(-w + 0.05, w - 0.05, -0.012, 0.02, -h + 0.05, h - 0.05, 0.0, 1), "plain", lambda co, n: mix(lin("#e9c98a"), lin("#6fa3b8"), max(0.0, min(1.0, (co.z + 0.1) * 3.0))))
	b.add(rbox(-w + 0.06, w - 0.06, -0.018, -0.008, -h + 0.06, -0.1, 0.0, 1), "plain", solid(lin("#3f7a86")))
	for x, r, c in ((-0.32, 0.13, "#7d9a4c"), (-0.12, 0.09, "#8fae5a"), (0.3, 0.15, "#5f8246")):
		b.add(moved(cyl(r, r * 0.2, 0.012, 0, 12), Matrix.Translation((x, -0.014, -0.1)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin(c)))
	b.add(rbox(0.02, 0.13, -0.03, -0.014, -0.1, 0.03, 0.0, 1), "plain", solid(lin("#e8dcc4")))
	b.add(rbox(0.01, 0.14, -0.032, -0.014, 0.03, 0.055, 0.0, 1), "plain", solid(lin("#c4583a")))
	b.add(moved(cyl(0.045, 0.045, 0.012, 0, 14), Matrix.Translation((0.36, -0.014, 0.18)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin("#f6d77a")))
	for x0, x1, z0, z1 in ((-w, w, h - 0.07, h), (-w, w, -h, -h + 0.07), (-w, -w + 0.07, -h, h), (w - 0.07, w, -h, h)):
		b.add(rbox(x0, x1, -0.05, 0.025, z0, z1, 0.02, 2), "metal", solid(GOLD))
	for x in (-w + 0.035, w - 0.035):
		for z in (-h + 0.035, h - 0.035):
			b.add(ball(0.045, x, -0.035, z), "metal", solid(scale_col(GOLD, 0.92)))
	b.finish()


def jewel_box():
	b = Builder("lo_jewels_0", 411, smooth_angle=0.8)
	box(b, 0, 0, 0, 0.3, 0.2, 0.11, lin("#7a2f3d"), "plain", 0.02, 2)
	b.add(moved(rbox(-0.15, 0.15, -0.02, 0.18, 0.0, 0.05, 0.018, 2), Matrix.Translation((0, 0.09, 0.115)) @ Matrix.Rotation(1.15, 4, "X")), "plain", solid(lin("#7a2f3d")))
	box(b, 0, 0, 0.095, 0.26, 0.16, 0.02, lin("#e9d7c0"), "plain", 0.004)
	b.add(moved(ring(0.05, 0.009, 16, 6), Matrix.Translation((-0.05, 0.0, 0.122))), "metal", solid(GOLD))
	for i in range(7):
		a = i / 7 * math.pi
		b.add(ball(0.014, 0.06 + math.cos(a) * 0.05, -0.02 + math.sin(a) * 0.045, 0.128, 1), "plain", solid(lin("#f7f1e6")))
	b.add(ball(0.018, 0.06, -0.045, 0.13, 2), "glass", solid(lin("#c9364a")))
	b.finish()


def candlesticks():
	b = Builder("lo_candles_0", 412, smooth_angle=1.0)
	for x, h in ((-0.12, 0.34), (0.12, 0.28)):
		b.add(lathe([(0.0, 0.0), (0.075, 0.0), (0.07, 0.02), (0.025, 0.04), (0.018, 0.09), (0.032, 0.13), (0.018, 0.17), (0.02, h - 0.06), (0.042, h - 0.02), (0.042, h), (0.0, h)], 14, x, 0), "metal", solid(SILVER))
		b.add(cyl(0.017, 0.015, 0.13, h, 8, x, 0), "plain", solid(CREAM))
	b.finish()


def silver():
	b = Builder("lo_silver_0", 413, smooth_angle=1.0)
	b.add(lathe([(0.0, 0.0), (0.2, 0.0), (0.24, 0.02), (0.23, 0.028), (0.19, 0.012), (0.0, 0.012)], 22), "metal", solid(SILVER))
	b.add(lathe([(0.0, 0.015), (0.06, 0.015), (0.09, 0.07), (0.085, 0.13), (0.05, 0.16), (0.055, 0.17), (0.0, 0.2)], 16, 0.04, 0.03), "metal", solid(SILVER))
	b.add(ball(0.016, 0.04, 0.03, 0.21, 2), "metal", solid(SILVER))
	b.add(tube([(-0.03, 0.03, 0.07), (-0.09, 0.03, 0.09), (-0.12, 0.03, 0.15)], [0.02, 0.014, 0.01], 7), "metal", solid(SILVER))
	for x, y in ((-0.1, -0.1), (0.12, -0.11)):
		b.add(lathe([(0.0, 0.015), (0.03, 0.015), (0.045, 0.07), (0.04, 0.07), (0.0, 0.03)], 12, x, y), "metal", solid(scale_col(SILVER, 0.95)))
	b.finish()


def vase():
	b = Builder("lo_vase_0", 414, smooth_angle=1.1)
	blue = lin("#2f5b8f")
	b.add(lathe([(0.0, 0.0), (0.07, 0.0), (0.075, 0.03), (0.13, 0.14), (0.135, 0.22), (0.09, 0.32), (0.05, 0.37), (0.05, 0.42), (0.075, 0.45), (0.06, 0.455), (0.0, 0.4)], 20), "plain", lambda co, n: blue if (0.13 < co.z < 0.24 and math.sin(math.atan2(co.y, co.x) * 6) > -0.1) or co.z > 0.42 or co.z < 0.035 else lin("#f3efe6"))
	b.finish()


def bust():
	"""Petit buste de bronze sur son socle de marbre."""
	b = Builder("lo_bust_0", 415, smooth_angle=1.1)
	bronze = lin("#8a6a3c")
	box(b, 0, 0, 0, 0.2, 0.2, 0.07, lin("#3a3438"), "plain", 0.012, 2)
	b.add(lathe([(0.0, 0.07), (0.05, 0.07), (0.035, 0.1), (0.11, 0.17), (0.12, 0.21), (0.045, 0.25), (0.04, 0.28), (0.0, 0.28)], 14), "metal", solid(bronze))
	b.add(ball(0.085, 0, 0, 0.345, 3), "metal", solid(bronze))
	b.add(ball(0.09, 0, 0.02, 0.37, 2), "metal", solid(scale_col(bronze, 0.8)))
	b.add(ball(0.02, 0, -0.085, 0.34, 2), "metal", solid(bronze))
	b.finish()


def necklace():
	"""La pièce unique de la bastide : une rivière d'émeraudes sur son buste de velours."""
	b = Builder("lo_necklace_0", 416, smooth_angle=1.0)
	b.add(lathe([(0.0, 0.0), (0.13, 0.0), (0.12, 0.03), (0.05, 0.05), (0.06, 0.09), (0.14, 0.18), (0.15, 0.25), (0.07, 0.33), (0.055, 0.42), (0.0, 0.43)], 18), "plain", solid(lin("#26242c")))
	for i in range(15):
		a = -math.pi * 0.5 + (i - 7) * 0.24
		r = 0.115 + 0.03 * math.cos((i - 7) * 0.24)
		z = 0.3 - 0.075 * math.cos((i - 7) * 0.2)
		big = 0.024 if i == 7 else 0.014
		b.add(ball(big, math.cos(a) * r, math.sin(a) * r, z, 2), "glass", solid(lin("#1f9d63")))
		b.add(ball(big * 0.6, math.cos(a + 0.12) * r, math.sin(a + 0.12) * r, z + 0.004, 1), "metal", solid(GOLD))
	b.finish()


# ————————————————————— La maison —————————————————————

def keypad():
	"""Le boîtier d'alarme : coque ivoire, voyant (« lamp »), touches ; plaqué au mur, face vers -y."""
	b = Builder("vl_keypad_0", 420, smooth_angle=0.7)
	box(b, 0, 0, 0, 0.2, 0.05, 0.28, lin("#eae4d5"), "plain", 0.018, 2)
	box(b, 0, -0.025, 0.19, 0.14, 0.012, 0.055, lin("#27404a"), "plain", 0.004)
	for i in range(3):
		for j in range(4):
			box(b, -0.045 + i * 0.045, -0.028, 0.03 + j * 0.036, 0.03, 0.012, 0.024, lin("#b8b0a0"), "plain", 0.004)
	b.add(ball(0.014, 0.075, -0.03, 0.255, 2), "lamp", solid(lin("#e2503c")))
	b.finish()


def fireplace():
	"""Cheminée de pierre : jambages, tablette, foyer noir, bûches et braises (« lamp »)."""
	b = Builder("vl_fireplace_0", 421, smooth_angle=0.7)
	stone = lin("#d9cdb6")
	for s in (-1, 1):
		box(b, s * 0.72, 0.05, 0, 0.32, 0.5, 1.05, stone, "plain", 0.03, 2)
	box(b, 0, 0.02, 1.05, 1.9, 0.62, 0.12, scale_col(stone, 1.05), "plain", 0.03, 2)
	box(b, 0, 0.08, 0.86, 1.2, 0.42, 0.2, stone, "plain", 0.02, 2)
	box(b, 0, 0.24, 0.0, 1.14, 0.1, 0.9, lin("#1d1a1c"), "plain", 0.0)
	box(b, 0, -0.12, 0, 1.9, 0.5, 0.06, scale_col(stone, 0.9), "plain", 0.015)
	for x, y, r in ((-0.2, 0.06, 0.2), (0.18, 0.08, -0.25), (0.0, 0.02, 0.05)):
		b.add(moved(cyl(0.06, 0.06, 0.6, -0.3, 8), Matrix.Translation((x * 0.4, y, 0.14 if abs(x) > 0.1 else 0.25)) @ Matrix.Rotation(r, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y")), "wood", solid(lin("#5b4030")))
	for i in range(6):
		b.add(ball(0.045, -0.25 + i * 0.1, 0.05 + 0.03 * (i % 2), 0.09, 2), "lamp", solid(lin("#ff7a2c")))
	b.add(lathe([(0.0, 1.17), (0.05, 1.17), (0.06, 1.24), (0.04, 1.3), (0.0, 1.3)], 12, 0.72, 0.0), "plain", solid(lin("#3f7a86")))
	b.finish()


def dining():
	"""Table ovale dressée pour six, ses chaises tirées juste assez."""
	b = Builder("vl_dining_0", 422, smooth_angle=0.9)
	b.add(moved(cyl(0.62, 0.62, 0.06, 0.7, 34), Matrix.Scale(1.9, 4, (1, 0, 0))), "wood", solid(lin("#8a5c3a")))
	for x in (-0.6, 0.6):
		b.add(lathe([(0.0, 0.0), (0.22, 0.0), (0.2, 0.04), (0.06, 0.08), (0.05, 0.4), (0.09, 0.55), (0.12, 0.7), (0.0, 0.7)], 14, x, 0), "wood", solid(WALNUT))
	b.add(moved(cyl(0.2, 0.2, 0.012, 0.76, 24), Matrix.Scale(3.2, 4, (1, 0, 0))), "plain", solid(CREAM))
	b.add(lathe([(0.0, 0.77), (0.08, 0.77), (0.1, 0.84), (0.07, 0.9), (0.0, 0.88)], 14), "plain", solid(lin("#3f7a86")))
	rng = random.Random(7)
	for i in range(9):
		a = i / 9 * math.tau
		b.add(ball(0.045, math.cos(a) * 0.07, math.sin(a) * 0.07, 0.95 + rng.uniform(-0.02, 0.05), 2), "leaves" if i % 3 == 0 else "plain", solid(lin(["#6f8f45", "#e0a43a", "#d9654a"][i % 3])))
	for x, y in ((-0.7, -1), (0, -1), (0.7, -1), (-0.7, 1), (0, 1), (0.7, 1)):
		b.add(lathe([(0.0, 0.77), (0.12, 0.77), (0.13, 0.782), (0.0, 0.778)], 16, x, y * 0.36), "plain", solid(WHITE))
		cy = y * 0.92
		box(b, x, cy, 0.42, 0.42, 0.42, 0.06, lin("#8a5c3a"), "wood", 0.02, 2)
		box(b, x, cy, 0.47, 0.38, 0.38, 0.05, W, "paint", 0.025, 2)
		box(b, x, cy + y * 0.19, 0.45, 0.4, 0.05, 0.5, lin("#8a5c3a"), "wood", 0.02, 2)
		for dx in (-0.17, 0.17):
			for dy in (-0.17, 0.17):
				b.add(cyl(0.018, 0.024, 0.42, 0, 6, x + dx, cy + dy), "wood", solid(WALNUT_D))
	b.finish()


def dresser():
	"""Commode à trois rangs de tiroirs, dessus de marbre ; celui du haut est à part (vl_drawer_0)."""
	b = Builder("vl_dresser_0", 423, smooth_angle=0.8)
	wood = lin("#a06a3e")
	box(b, 0, 0.02, 0.08, 1.2, 0.46, 0.76, wood, "wood", 0.03, 2)
	box(b, 0, 0.0, 0.84, 1.28, 0.54, 0.05, lin("#efe7da"), "plain", 0.015, 2)
	for x in (-0.54, 0.54):
		for y in (-0.16, 0.18):
			b.add(cyl(0.02, 0.035, 0.09, 0, 8, x, y), "wood", solid(WALNUT_D))
	for j in range(2):
		box(b, 0, -0.215, 0.13 + j * 0.23, 1.1, 0.03, 0.2, scale_col(wood, 1.12), "wood", 0.012, 2)
		for x in (-0.3, 0.3):
			b.add(ball(0.022, x, -0.24, 0.23 + j * 0.23, 2), "metal", solid(BRASS))
	box(b, 0, -0.2, 0.6, 1.08, 0.02, 0.19, lin("#3a2a20"), "plain", 0.0)
	b.finish()


def drawer():
	b = Builder("vl_drawer_0", 424, smooth_angle=0.8)
	wood = lin("#a06a3e")
	box(b, 0, 0, 0, 1.1, 0.03, 0.2, scale_col(wood, 1.12), "wood", 0.012, 2)
	for x in (-0.3, 0.3):
		b.add(ball(0.022, x, -0.025, 0.1, 2), "metal", solid(BRASS))
	for x in (-0.53, 0.53):
		box(b, x, 0.2, 0.01, 0.02, 0.38, 0.15, wood, "wood", 0.0)
	box(b, 0, 0.2, 0.01, 1.04, 0.38, 0.015, lin("#6b4a30"), "wood", 0.0)
	for x, c in ((-0.32, "#e6ded0"), (0.05, "#7a94a8"), (0.33, "#c9907c")):
		box(b, x, 0.2, 0.03, 0.26, 0.28, 0.09, lin(c), "plain", 0.03, 2)
	b.finish()


def nightstand():
	"""Chevet et sa lampe (« lamp »)."""
	b = Builder("vl_nightstand_0", 425, smooth_angle=0.9)
	box(b, 0, 0, 0.0, 0.46, 0.4, 0.52, lin("#a06a3e"), "wood", 0.03, 2)
	box(b, 0, -0.2, 0.26, 0.38, 0.02, 0.2, lin("#b67c4a"), "wood", 0.01)
	b.add(ball(0.018, 0, -0.22, 0.36, 2), "metal", solid(BRASS))
	b.add(lathe([(0.0, 0.52), (0.07, 0.52), (0.06, 0.55), (0.02, 0.57), (0.05, 0.64), (0.02, 0.72), (0.0, 0.72)], 12), "plain", solid(lin("#3f7a86")))
	b.add(lathe([(0.0, 0.94), (0.08, 0.94), (0.14, 0.73), (0.0, 0.74)], 16), "lamp", solid(WARM))
	b.add(moved(rbox(-0.06, 0.06, -0.045, 0.045, 0, 0.025, 0.004, 1), at(0.13, -0.08, 0.52, 0.3)), "plain", solid(lin("#c9574a")))
	b.finish()


def island():
	"""Îlot de cuisine : plan de bois, évier, billot, fruits et casseroles."""
	b = Builder("vl_island_0", 426, smooth_angle=0.8)
	box(b, 0, 0, 0.0, 2.1, 0.86, 0.84, W, "paint", 0.03, 2)
	box(b, 0, 0, 0.84, 2.24, 0.98, 0.07, lin("#c99a62"), "wood", 0.02, 2)
	for x in (-0.7, 0.0, 0.7):
		box(b, x, -0.435, 0.12, 0.6, 0.02, 0.62, scale_col(W, 0.94), "paint", 0.012, 2)
		box(b, x, -0.455, 0.66, 0.2, 0.02, 0.025, BRASS, "metal", 0.005)
	box(b, -0.66, 0.02, 0.9, 0.56, 0.44, 0.015, STEEL, "metal", 0.03, 2)
	box(b, -0.66, 0.02, 0.905, 0.46, 0.34, 0.012, STEEL_D, "metal", 0.02)
	b.add(tube([(-0.66, 0.3, 0.9), (-0.66, 0.3, 1.18), (-0.66, 0.2, 1.24), (-0.66, 0.1, 1.17)], [0.018] * 4, 8), "metal", solid(STEEL))
	b.add(moved(rbox(-0.24, 0.24, -0.15, 0.15, 0, 0.035, 0.012, 1), at(0.1, -0.12, 0.91, 0.1)), "wood", solid(OAK))
	for x, y, c in ((0.02, -0.12, "#d8622f"), (0.13, -0.09, "#c9422f"), (0.2, -0.17, "#8fae3f")):
		b.add(ball(0.05, x, y, 0.985, 2), "plain", solid(lin(c)))
	b.add(lathe([(0.0, 0.91), (0.13, 0.91), (0.14, 1.03), (0.13, 1.03), (0.12, 0.93), (0.0, 0.93)], 18, 0.66, 0.05), "metal", solid(lin("#b86a45")))
	b.add(tube([(0.8, 0.05, 1.0), (1.0, 0.0, 1.02)], [0.014, 0.012], 6), "metal", solid(IRON))
	b.finish()


def piano():
	"""Piano à queue laqué, couvercle ouvert, tabouret : clavier vers -y."""
	b = Builder("vl_piano_0", 427, smooth_angle=0.9)
	black = lin("#1f1d23")
	pts = [(-0.75, -0.7), (0.75, -0.7), (0.75, -0.1), (0.6, 0.35), (0.25, 0.65), (-0.1, 0.95), (-0.5, 1.02), (-0.75, 0.85)]
	import bmesh

	def slab(z0, z1, k=1.0, x0=0.0, y0=0.0):
		bm = bmesh.new()
		lo = [bm.verts.new((x0 + x * k, y0 + y * k, z0)) for x, y in pts]
		hi = [bm.verts.new((x0 + x * k, y0 + y * k, z1)) for x, y in pts]
		bm.faces.new(hi)
		bm.faces.new(lo[::-1])
		for i in range(len(pts)):
			j = (i + 1) % len(pts)
			bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
		return bm
	b.add(slab(0.62, 0.92), "metal", solid(black))
	b.add(slab(0.925, 0.93, 0.9, 0.0, 0.03), "metal", solid(lin("#c99a3e")))
	b.add(moved(slab(0.0, 0.03), Matrix.Translation((-0.75, 0, 0.94)) @ Matrix.Rotation(-0.75, 4, "Y") @ Matrix.Translation((0.75, 0, 0))), "metal", solid(black))
	box(b, 0, -0.78, 0.6, 1.5, 0.26, 0.14, black, "metal", 0.02, 2)
	box(b, 0, -0.8, 0.735, 1.28, 0.17, 0.025, lin("#f4efe4"), "plain", 0.004)
	for i in range(17):
		if i % 7 not in (2, 6):
			box(b, -0.57 + i * 0.0715, -0.77, 0.755, 0.03, 0.1, 0.02, black, "plain", 0.003)
	for x, y in ((-0.62, -0.55), (0.62, -0.55), (-0.45, 0.8)):
		b.add(cyl(0.05, 0.035, 0.62, 0, 10, x, y), "metal", solid(black))
	box(b, 0, -1.25, 0.4, 0.6, 0.32, 0.1, W, "paint", 0.04, 3)
	for x in (-0.24, 0.24):
		for y in (-1.36, -1.14):
			b.add(cyl(0.02, 0.02, 0.4, 0, 6, x, y), "wood", solid(WALNUT_D))
	b.finish()


def showcase():
	"""Vitrine de collectionneur : bois clair, verre, trois rayons de porcelaines."""
	b = Builder("vl_cabinet_0", 428, smooth_angle=0.8)
	wood = lin("#8a5c3a")
	box(b, 0, 0.18, 0.0, 1.3, 0.05, 1.9, scale_col(wood, 0.7), "wood", 0.01)
	box(b, 0, 0, 0, 1.36, 0.44, 0.34, wood, "wood", 0.02, 2)
	box(b, 0, 0, 1.86, 1.4, 0.48, 0.08, wood, "wood", 0.02, 2)
	for x in (-0.65, 0.65):
		box(b, x, 0, 0.3, 0.05, 0.4, 1.58, wood, "wood", 0.01)
	for z in (0.34, 0.86, 1.36):
		box(b, 0, 0.02, z, 1.26, 0.34, 0.025, OAK, "wood", 0.0)
	rng = random.Random(9)
	for z in (0.365, 0.885, 1.385):
		for i in range(4):
			x = -0.45 + i * 0.3
			c = lin(rng.choice(["#f3efe6", "#2f5b8f", "#c9574a", "#7fa58a", "#e0b04a"]))
			h = rng.uniform(0.14, 0.3)
			b.add(lathe([(0.0, z), (0.05, z), (0.075, z + h * 0.45), (0.035, z + h * 0.8), (0.05, z + h), (0.0, z + h * 0.95)], 12, x, 0.02), "plain", solid(c))
	b.finish()


def bath():
	b = Builder("vl_bath_0", 429, smooth_angle=1.0)
	prof = [(0.0, 0.12), (0.3, 0.12), (0.4, 0.3), (0.43, 0.58), (0.47, 0.6), (0.47, 0.63), (0.4, 0.63), (0.36, 0.34), (0.26, 0.2), (0.0, 0.2)]
	b.add(moved(lathe(prof, 28), Matrix.Scale(1.8, 4, (1, 0, 0))), "plain", solid(lin("#f4f2ec")))
	b.add(moved(cyl(0.38, 0.38, 0.01, 0.5, 28), Matrix.Scale(1.8, 4, (1, 0, 0))), "glass", solid(lin("#a9d3dc")))
	for x in (-0.45, 0.45):
		for y in (-0.22, 0.22):
			b.add(ball(0.06, x, y, 0.06, 2), "metal", solid(BRASS))
	b.add(tube([(0.7, 0.0, 0.62), (0.7, 0.0, 0.85), (0.6, 0.0, 0.88), (0.54, 0.0, 0.8)], [0.02] * 4, 8), "metal", solid(BRASS))
	b.finish()


# ————————————————————— La bastide —————————————————————

def barrel():
	"""Foudre couché sur son chantier, face vers -y : douelles, cercles, robinet."""
	b = Builder("bs_barrel_0", 440, smooth_angle=0.9)
	prof = [(0.0, -0.75), (0.56, -0.75), (0.6, -0.72), (0.7, -0.3), (0.73, 0.0), (0.7, 0.3), (0.6, 0.72), (0.56, 0.75), (0.0, 0.75)]
	xf = Matrix.Translation((0, 0, 0.86)) @ Matrix.Rotation(math.pi / 2, 4, "X")
	b.add(moved(lathe(prof, 26), xf), "wood", lambda co, n: scale_col(lin("#9a6a40"), 0.82 + 0.2 * (0.5 + 0.5 * math.sin(math.atan2(co.z - 0.86, co.x) * 13))))
	for z in (-0.62, -0.3, 0.3, 0.62):
		b.add(moved(ring(0.63 if abs(z) > 0.5 else 0.705, 0.022, 26, 6), Matrix.Translation((0, z, 0.86)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "metal", solid(IRON))
	b.add(tube([(0, -0.74, 0.45), (0, -0.88, 0.45), (0, -0.88, 0.38)], [0.03, 0.026, 0.022], 8), "metal", solid(BRASS))
	for y in (-0.45, 0.45):
		box(b, 0, y, 0, 1.2, 0.16, 0.2, WALNUT_D, "wood", 0.02)
		for s in (-1, 1):
			b.add(moved(rbox(-0.14, 0.14, -0.08, 0.08, -0.05, 0.1, 0.01, 1), Matrix.Translation((s * 0.46, y, 0.24)) @ Matrix.Rotation(-s * 0.5, 4, "Y")), "wood", solid(WALNUT_D))
	b.finish()


def rack():
	"""Casier à vin contre un mur : croisillons et culs de bouteilles, face vers -y."""
	b = Builder("bs_rack_0", 441, smooth_angle=0.7)
	wood = lin("#7a5236")
	box(b, 0, 0.18, 0, 2.0, 0.04, 1.8, scale_col(wood, 0.55), "wood", 0.0)
	for x in (-1.0, -0.33, 0.33, 1.0):
		box(b, x, 0, 0, 0.05, 0.4, 1.82, wood, "wood", 0.008)
	for z in (0.0, 0.6, 1.2, 1.8):
		box(b, 0, 0, z, 2.05, 0.4, 0.04, wood, "wood", 0.008)
	rng = random.Random(3)
	for i in range(3):
		for j in range(3):
			cx, cz = -0.665 + i * 0.665, 0.32 + j * 0.6
			for s in (-1, 1):
				b.add(moved(rbox(-0.4, 0.4, -0.16, 0.16, -0.012, 0.012, 0.0, 1), Matrix.Translation((cx, 0, cz)) @ Matrix.Rotation(s * 0.74, 4, "Y")), "wood", solid(scale_col(wood, 0.9)))
			for dx, dz in ((0, 0.19), (0, -0.19), (0.2, 0.0), (-0.2, 0.0), (0.09, 0.13), (-0.09, 0.13), (0.09, -0.13), (-0.09, -0.13)):
				if rng.random() < 0.82:
					b.add(moved(cyl(0.04, 0.04, 0.28, 0, 8), Matrix.Translation((cx + dx, 0.12, cz + dz)) @ Matrix.Rotation(math.pi / 2, 4, "X")), "plain", solid(lin(rng.choice(["#2f4a34", "#3a2430", "#4a5a30", "#26343a"]))))
	b.finish()


def buffet():
	"""Le buffet de la réception : nappe blanche qui tombe, pièce montée, coupes, plateaux d'argent, seau à champagne."""
	b = Builder("bs_buffet_0", 442, smooth_angle=0.9)
	b.add(rbox(-1.5, 1.5, -0.45, 0.45, 0.04, 0.86, 0.05, 3), "plain", lambda co, n: scale_col(WHITE, 0.9 + 0.1 * math.sin(co.x * 16 + co.y * 16) * (1.0 if co.z < 0.8 else 0.0)))
	box(b, 0, 0, 0.86, 3.04, 0.94, 0.02, WHITE, "plain", 0.008)
	box(b, 0, -0.465, 0.66, 3.0, 0.01, 0.1, W, "paint", 0.0)
	for i, (r, z) in enumerate(((0.24, 0.88), (0.18, 1.02), (0.12, 1.16))):
		b.add(cyl(r, r, 0.13, z, 22), "plain", solid(lin(["#f6e7cf", "#f3d9c2", "#f6e7cf"][i])))
		for j in range(12 - i * 3):
			a = j / (12 - i * 3) * math.tau
			b.add(ball(0.02, math.cos(a) * r, math.sin(a) * r, z + 0.13, 1), "plain", solid(lin("#d9654a")))
	b.add(ball(0.05, 0, 0, 1.33, 2), "plain", solid(lin("#e0a43a")))
	for x in (-1.1, 1.05):
		b.add(lathe([(0.0, 0.88), (0.26, 0.88), (0.3, 0.9), (0.0, 0.895)], 22, x, 0), "metal", solid(SILVER))
		for j in range(8):
			a = j / 8 * math.tau
			b.add(ball(0.045, x + math.cos(a) * 0.18, math.sin(a) * 0.18, 0.92, 2), "plain", solid(lin(["#d8a35a", "#c9574a", "#8fae5a"][j % 3])))
	b.add(lathe([(0.0, 0.88), (0.1, 0.88), (0.14, 1.1), (0.15, 1.1), (0.0, 1.0)], 16, -0.58, 0.12), "metal", solid(SILVER))
	bottle(b, -0.58, 0.12, 0.98, 0.34, lin("#2f4a34"))
	for i in range(7):
		x = 0.42 + (i % 4) * 0.11
		y = -0.14 + (i // 4) * 0.13
		b.add(lathe([(0.0, 0.88), (0.03, 0.88), (0.006, 0.89), (0.006, 0.97), (0.03, 1.0), (0.034, 1.06), (0.0, 1.03)], 10, x, y), "glass", solid(lin("#f0d79a")))
	b.finish()


def tray():
	"""Le plateau du serveur : argent, six coupes et une bouteille. Origine : dessous, au milieu (posé sur la main)."""
	b = Builder("bs_tray_0", 443, smooth_angle=1.0)
	b.add(lathe([(0.0, 0.0), (0.2, 0.0), (0.235, 0.018), (0.225, 0.026), (0.19, 0.01), (0.0, 0.01)], 26), "metal", solid(SILVER))
	for i in range(6):
		a = i / 6 * math.tau
		x, y = math.cos(a) * 0.135, math.sin(a) * 0.135
		b.add(lathe([(0.0, 0.012), (0.026, 0.012), (0.005, 0.02), (0.005, 0.08), (0.026, 0.1), (0.03, 0.16), (0.0, 0.135)], 10, x, y), "glass", solid(lin("#f0d79a")))
	b.finish()


def crate_wall():
	"""Caisses de bois empilées dans la cave, paille qui dépasse."""
	b = Builder("bs_crates_0", 444, smooth_angle=0.6)
	wood = lin("#b98a58")
	for x, y, z, k, a in ((-0.45, 0, 0, 1.0, 0.04), (0.42, 0.02, 0, 0.92, -0.06), (-0.1, 0.03, 0.56, 0.9, 0.12)):
		m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Scale(k, 4)
		b.add(moved(rbox(-0.38, 0.38, -0.28, 0.28, 0, 0.54, 0.012, 1), m), "wood", ao(scale_col(wood, 0.85), 0, 1.2, 0.75))
		for zz in (0.02, 0.2, 0.38):
			b.add(moved(rbox(-0.4, 0.4, -0.3, 0.3, zz, zz + 0.13, 0.01, 1), m), "wood", solid(scale_col(wood, 1.0 + 0.05 * (zz > 0.1))))
	b.finish()


def steps():
	"""L'escalier de la cave vu d'en haut : une trémie, des marches de pierre qui s'enfoncent, deux rampes."""
	b = Builder("bs_steps_0", 445, smooth_angle=0.6)
	stone = lin("#cfc2a8")
	n = 7
	for i in range(n):
		k = 1.0 - i / n
		b.add(rbox(-0.8, 0.8, -1.2 + i * 2.4 / n, -1.2 + (i + 1) * 2.4 / n, 0.0, 0.02 + 0.6 * i / n, 0.012, 1), "plain", solid(scale_col(stone, 0.45 + 0.6 * (1 - k))))
	for x in (-0.86, 0.86):
		box(b, x, 0, 0, 0.12, 2.5, 0.72, stone, "plain", 0.02)
		b.add(tube([(x, -1.2, 0.95), (x, 1.2, 0.95)], [0.03, 0.03], 8), "metal", solid(BRASS))
		for y in (-1.15, 0.0, 1.15):
			b.add(cyl(0.02, 0.02, 0.25, 0.7, 7, x, y), "metal", solid(IRON))
	b.finish()


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for make in (atm_hole, money_bag, bag_rack, painting, jewel_box, candlesticks, silver, vase, bust, necklace, keypad, fireplace, dining,
			dresser, drawer, nightstand, island, piano, showcase, bath, barrel, rack, buffet, tray, crate_wall, steps):
		make()
	bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True,
		export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
	for o in bpy.data.objects:
		print("  ", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))


if __name__ == "__main__":
	main()
