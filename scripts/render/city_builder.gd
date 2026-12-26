class_name CityBuilder
extends RefCounted
## Affichage des quartiers dessinés en courbes (format 2) : le sol en relief (jardins, rochers,
## places, sable), les rues qui suivent leurs courbes (chaussée, trottoirs, bordures, pointillés,
## ruelles pavées, escaliers), les murs de quai et les rochers du rivage.
## Tout s'ajoute au maillage du quartier (un seul maillage : fluide sur téléphone).

const C := preload("res://scripts/render/palette.gd")
const P := MeshKit.PATTERN
const CURB := ZoneWorld.CURB
## Fond de la maquette sous la mer et sur les bords.
const BOTTOM := -3.6
const LIMESTONE := Color("#e3d0ab")
const ALLEY := Color("#dfcbab")
const YARD := Color("#d6c7ac")
const QUAY_FLOOR := Color("#ddcaa8")
const SEABED := Color("#c4b98c")
## Teintes des sols détaillés : pierre moins jaune et un peu plus sombre que sur l'interface, pour
## que les joints, les dalles et le relief se lisent au soleil.
const ROAD := Color("#73798a")
const SLAB := Color("#d0b592")
const CALADE := Color("#c4956c")
const PLAZA_STONE := Color("#c9987a")
const STAIR := Color("#cda683")
const CONCRETE := Color("#b9b1a2")
const QUAY_STONE := Color("#c8b696")
const DECK := Color("#a8774a")
const BEACH := Color("#e8d6ae")
const LAWN := Color("#6f9e4f")
const DRY_LAWN := Color("#8ea655")
const ROCKS := [Color("#a9a094"), Color("#9a9286"), Color("#b4ab9e"), Color("#8f8a82")]

var kit: MeshKit
var world: ZoneWorld
var net: StreetNet
var terrain: Terrain
## Appelé pour chaque lanterne de quai : (sa lumière, son reflet dans l'eau).
var lantern := func(_at: Vector3, _water: Vector3) -> void: pass
var _landuse: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(w: ZoneWorld) -> void:
	world = w
	net = w.net
	terrain = w.terrain
	_rng.seed = 7
	for d: Dictionary in w.zone.get("districts", []):
		if d.get("style", "") == "calanques":
			_chalk = Rect2(d.x, d.y, d.w, d.h)
	for l: Dictionary in w.zone.get("landuse", []):
		var poly := PackedVector2Array()
		for p in l.poly:
			poly.append(Vector2(p[0], p[1]))
		_landuse.append({"poly": poly, "kind": String(l.kind), "color": l.get("color", "")})
	_build_corners()
	_build_shapes()


# ———————————————————————— Le sol ————————————————————————

## Où faire pousser l'herbe dans r : [position 3D, sorte, taille], sorte = "green", "dry" (herbes hautes),
## "flower" ou "weed" ; taille des herbes hautes : 0 (cœur du bouquet), 1, 2 (brins du bord).
## Jamais sur une rue, un mur ou dans une boutique.
## Étape 42 : l'herbe haute pousse en îlots aux contours libres (deux bruits, un large et un fin), chaque
## touffe un peu à côté de sa voisine ; elle s'éclaircit vers le bord de l'îlot. Le reste du sol est ras,
## avec une fleur ou un brin isolé de temps en temps.
func grass_spots(r: Rect2, step := 1.2) -> Array:
	var out := []
	var y := ceilf(r.position.y / step) * step
	while y < r.end.y:
		var x := ceilf(r.position.x / step) * step
		while x < r.end.x:
			var p := Vector2(x, y)
			x += step
			var luck := absi(hash(p))
			var roll := luck % 100
			# Un pas de côté tiré au hasard : on ne voit plus la grille.
			p += Vector2(float((luck / 100) % 100) - 49.5, float((luck / 10000) % 100) - 49.5) * 0.0085 * step
			var clump := _meadow(p)
			# Le bord de l'îlot est clairsemé, son cœur est plein.
			var tall := clump > 0.6 or clump > 0.53 and float(roll) < (clump - 0.53) * 1000.0
			var size := 0 if clump > 0.66 and roll % 5 > 0 else (1 if clump > 0.59 else 2)
			# (Au bord d'une piste, on tond : cinq mètres d'herbe rase, sans une fleur sur les vibreurs.)
			if world.net.on_kind(p, "circuit", 5.0):
				tall = false
				if world.net.on_kind(p, "circuit", 1.4):
					continue
			if not tall and roll >= 9:
				continue
			var hv := terrain.height(p)
			if hv < Terrain.WET + 0.3:
				# Au fond de l'eau : des algues, par bouquets, là où l'on voit encore le fond.
				if hv < Terrain.WATER - 0.8 and hv > Terrain.WATER - 3.4 and clump > 0.5 and roll < 38:
					out.append([Vector3(p.x, hv, p.y), "weed", 0])
				continue
			var sh := layer_at(p)
			var top := hv + world.curb_at(p)
			var kind := ""
			# Dans les calanques : de la rocaille, des herbes sèches par touffes, presque pas de vert.
			if _chalk.has_point(p):
				if not sh.is_empty() or terrain.slope(p).length() > 0.5 or clump < 0.6 and roll >= 4 or net_near(p, 0.7):
					continue
				if not world.blocked(p, 0.5):
					out.append([Vector3(p.x, top, p.y), "flower" if clump < 0.6 else "dry" if _dryness(p) > 0.45 else "green", size])
				continue
			if sh.is_empty():
				# Sol nu : rien en ville (pierre, gravier…) ni sur les talus de roche.
				if ground_kind(p) == 0 and terrain.slope(p).length() < 0.55:
					kind = "dry" if world.is_rural(p) and _dryness(p) > 0.74 else "green"
			elif sh.layer in ["grass", "lawn", "crop_meadow", "crop_olive", "crop_fruit"]:
				kind = "green"
			elif sh.layer == "crop_stubble" or sh.layer == "verge":
				kind = "dry" if tall and roll < 40 else ""
			if kind != "" and not tall:
				# Un tiers de brins isolés parmi les fleurs : la pelouse n'est jamais nette.
				size = 2
				if roll >= 3:
					kind = "flower"
			if kind == "" or world.blocked(p, 0.55 if tall else 0.35) or world.interior_at(p) != null:
				continue
			out.append([Vector3(p.x, top, p.y), kind, size])
		y += step
	return out


# ———————————————————————— Le sol découpé ————————————————————————
# Toutes les surfaces au sol sont des polygones (chaussées, bordures de granit, trottoirs, ruelles,
# escaliers, places, jardins…). Chaque case de 1 m de la grille du terrain est découpée par ces
# polygones, dans l'ordre des priorités : une surface prend sa part, la suivante prend ce qui reste.
# Résultat : aucun chevauchement, des bords nets qui suivent les courbes, une seule hauteur par point.

## Ordre de priorité des surfaces (la première servie gagne).
const LAYERS := ["road", "raceway", "verge", "track", "ballast", "shoulder", "curbstone", "stairs", "alley", "plaza", "sand", "yard", "grass", "boardwalk", "court", "quay", "sidewalk",
	"tiles", "gravel", "veg", "concrete", "tarmac", "lawn",
	"forecourt", "farmyard", "burnt", "crop_vine", "crop_lavender", "crop_wheat", "crop_sunflower", "crop_plough", "crop_stubble", "crop_meadow", "crop_olive",
	"crop_fruit", "crop_salad", "crop_veg"]
## Largeur de la bordure de granit le long des chaussées.
const CURBSTONE := 0.28
const CURB_STONE_COLOR := Color("#d2c5ad")
## La piste du circuit : un enrobé plus sombre que les routes.
const RACEWAY := Color("#6d6470")
const SHAPE_CELL := 4.0

## Formes au sol : {poly: PackedVector2Array, layer: String, box: Rect2, color: Color}
var _shapes: Array[Dictionary] = []
## Case (4 m) → indices de _shapes.
var _shape_grid := {}


## info : de quoi repérer un point sur la surface (rue et tronçon, ou centre du coin de trottoir).
func _add_shape(poly: PackedVector2Array, layer: String, color := Color.TRANSPARENT, info := {}) -> void:
	if poly.size() < 3:
		return
	# Toujours le même sens de parcours : la découpe s'en sert pour reconnaître les trous
	# (une place dessinée dans l'autre sens disparaissait sous l'herbe).
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var box := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		box = box.expand(q)
	var index := _shapes.size()
	var sh := {"poly": poly, "layer": layer, "box": box, "color": color, "rank": float(LAYERS.find(layer)), "id": index}
	sh.merge(info)
	_shapes.append(sh)
	for gx in range(floori(box.position.x / SHAPE_CELL), floori(box.end.x / SHAPE_CELL) + 1):
		for gy in range(floori(box.position.y / SHAPE_CELL), floori(box.end.y / SHAPE_CELL) + 1):
			var key := Vector2i(gx, gy)
			if not _shape_grid.has(key):
				_shape_grid[key] = []
			_shape_grid[key].append(index)


## Rubans des rues (un quadrilatère par mètre de rue), coins des carrefours, zones des données.
func _build_shapes() -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var pts: PackedVector2Array = st.points
		if pts.size() < 2:
			continue
		var half := float(st.half)
		var road := StreetNet.is_road(st)
		var lefts: Array[Vector2] = []
		for k in pts.size():
			var dir := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
			lefts.append(StreetNet.left_of(dir))
		# Deux rues qui se suivent se coupent selon la même ligne : pas de fente dans le trottoir.
		lefts[0] = _seam(index, "a", lefts[0])
		lefts[pts.size() - 1] = _seam(index, "b", lefts[pts.size() - 1])
		# Ruban découpé en tronçons de quelques mètres (contour : bord gauche puis bord droit à rebours).
		# w : ce qui dépasse la chaussée ; walk : jusqu'au bord extérieur du trottoir (il ne bouge pas
		# quand la chaussée se resserre).
		var ribbon := func(k0: int, k1: int, w: float, walk := false) -> PackedVector2Array:
			var poly := PackedVector2Array()
			for k in range(k0, k1 + 1):
				poly.append(pts[k] + lefts[k] * (w + (half if walk else StreetNet.half_at(st, st.cum[k]))))
			for k in range(k1, k0 - 1, -1):
				poly.append(pts[k] - lefts[k] * (w + (half if walk else StreetNet.half_at(st, st.cum[k]))))
			return poly
		var chunk := 4
		var k0 := 0
		while k0 < pts.size() - 1:
			var k1 := mini(k0 + chunk, pts.size() - 1)
			var on := {"street": index, "k0": k0, "k1": k1}
			if road:
				_add_shape(ribbon.call(k0, k1, 0.0), "road", Color.TRANSPARENT, on)
				if st.rural:
					# Route de campagne : un bas-côté de gravier ; dans le village, des pavés.
					_add_shape(ribbon.call(k0, k1, 1.3 if st.build else 0.6), "alley" if st.build else "shoulder", Color.TRANSPARENT, on)
					k0 = k1
					continue
				_add_shape(ribbon.call(k0, k1, CURBSTONE), "curbstone", Color.TRANSPARENT, on)
				_add_shape(ribbon.call(k0, k1, StreetNet.SIDEWALK, true), "sidewalk", Color.TRANSPARENT, on)
			elif st.kind == "track":
				# Chemin de terre : deux ornières et l'herbe au milieu.
				if half > 1.4:
					_add_shape(ribbon.call(k0, k1, half * -0.8), "verge")
				_add_shape(ribbon.call(k0, k1, 0.0), "track")
			elif st.kind == "circuit":
				_add_shape(ribbon.call(k0, k1, 0.0), "raceway", Color.TRANSPARENT, on)
			elif st.kind == "rail":
				# Le lit de pierres de la voie ferrée ; rails et traverses sont posés dessus (Railway).
				_add_shape(ribbon.call(k0, k1, 0.0), "ballast")
			else:
				_add_shape(ribbon.call(k0, k1, 0.0), "stairs" if st.kind == "stairs" else "alley", Color.TRANSPARENT, on)
			k0 = k1
	for k in _corners:
		_add_shape(k.fan, "road", Color.TRANSPARENT, {"streets": k.streets})
		var arc: PackedVector2Array = k.arc
		if arc.is_empty() or k.rural:
			continue
		# Bordure de granit qui suit l'arc du coin.
		var band := PackedVector2Array(arc)
		for m in range(arc.size() - 1, -1, -1):
			band.append(k.o + (arc[m] - k.o).normalized() * maxf(0.05, float(k.r) - CURBSTONE))
		var turn := {"o": k.o, "r": float(k.r)}
		_add_shape(band, "curbstone", Color.TRANSPARENT, turn)
		# Trottoir du coin, entre l'arc et son centre.
		var walk := PackedVector2Array(arc)
		for m in range(arc.size() - 1, -1, -1):
			walk.append(k.o + (arc[m] - k.o).normalized() * maxf(0.2, float(k.r) - StreetNet.SIDEWALK))
		_add_shape(walk, "sidewalk", Color.TRANSPARENT, turn)
	for l in _landuse:
		var layer: String = l.kind if l.kind in LAYERS else "quay"
		var box := Rect2(l.poly[0], Vector2.ZERO)
		for q: Vector2 in l.poly:
			box = box.expand(q)
		_add_shape(l.poly, layer, Color(l.color) if l.color != "" else Color.TRANSPARENT, {"c": box.get_center(), "size": box.size / 2.0})
	# Parcelles du cœur des pâtés (BlockFill) : terrasses, pelouses, potagers, cours.
	for l: Dictionary in world.zone.get("lots", []):
		var poly := PackedVector2Array()
		for p in l.poly:
			poly.append(Vector2(p[0], p[1]))
		_add_shape(poly, l.kind)


## Une rue refaite (étape 33) garde l'asphalte au carrefour avec une rue ordinaire : la calade s'arrête net,
## en travers, là où les coins arrondis commencent.
func _setts_reach(sh: Dictionary) -> bool:
	if not sh.has("street"):
		return true
	var st: Dictionary = net.streets[sh.street]
	return float(st.cum[sh.k0]) >= setts_from(sh.street, "a") - 0.01 \
		and float(st.cum[sh.k1]) <= float(st.length) - setts_from(sh.street, "b") + 0.01


## Seuil en pierre claire là où la calade rejoint l'asphalte.
func _setts_ends(index: int) -> void:
	var st: Dictionary = net.streets[index]
	var n: int = st.points.size() - 1
	var first := INF
	var last := 0.0
	for k in range(0, n, 4):
		var k1 := mini(k + 4, n)
		if _setts_reach({"street": index, "k0": k, "k1": k1}):
			first = minf(first, st.cum[k])
			last = maxf(last, st.cum[k1])
	for t: Array in [[first, setts_from(index, "a"), 0.25], [last, setts_from(index, "b"), -0.25]]:
		if first == INF or t[1] == 0.0:
			continue
		var s: float = t[0] + t[2]
		paint(net.point_at(index, s), StreetNet.left_of(net.dir_at(index, s)), StreetNet.half_at(st, s) * 2.0 - 0.1, 0.5, Refit.D.INLAY, P.inlay)


## Distance entre le carrefour et le début de la calade (0 : les rues voisines sont refaites aussi).
func setts_from(index: int, end: String) -> float:
	var mixed := false
	for other: int in net.at_node.get(net.streets[index][end], []):
		if StreetNet.is_road(net.streets[other]) and Refit.road(other, net).get("kind", "") != "setts":
			mixed = true
	if not mixed:
		return 0.0
	return maxf(_trims.get("%d|%s|1" % [index, end], 0.0), _trims.get("%d|%s|-1" % [index, end], 0.0))


## Travers d'une rue à l'un de ses bouts : celui de la rue, ou la moyenne avec la rue de même sorte qui
## la prolonge de l'autre côté du carrefour.
func _seam(index: int, end: String, left: Vector2) -> Vector2:
	var node: String = net.streets[index][end]
	var next := _next_street(node, index)
	# Chacune doit être la suite de l'autre (à un grand carrefour, trois rues peuvent se ressembler).
	if next < 0 or _next_street(node, next) != index:
		return left
	var out := (_leaving(node, next) - _leaving(node, index)).normalized()
	var seam := StreetNet.left_of(out if end == "b" else -out)
	return seam / maxf(0.8, seam.dot(left))


## Direction d'une rue qui part du carrefour.
func _leaving(node: String, index: int) -> Vector2:
	var st: Dictionary = net.streets[index]
	return net.dir_at(index, 0.0) if st.a == node else -net.dir_at(index, float(st.length))


## La rue qui prolonge celle-ci après le carrefour (-1 : aucune).
func _next_street(node: String, index: int) -> int:
	var into := -_leaving(node, index)
	var best := deg_to_rad(40.0)
	var out := -1
	for other: int in net.at_node.get(node, []):
		if other == index or StreetNet.is_road(net.streets[other]) != StreetNet.is_road(net.streets[index]):
			continue
		var bend := absf(into.angle_to(_leaving(node, other)))
		if bend < best:
			best = bend
			out = other
	return out


## Formes de chaque case de 4 m, déjà rangées par priorité (calculé une fois par case).
var _sorted_cache := {}


func _bucket(key: Vector2i) -> Array:
	if not _sorted_cache.has(key):
		var list: Array = []
		for index: int in _shape_grid.get(key, []):
			list.append(_shapes[index])
		list.sort_custom(func(x, y): return x.rank < y.rank or (x.rank == y.rank and x.id < y.id))
		_sorted_cache[key] = list
	return _sorted_cache[key]


## Formes qui touchent r, rangées par priorité.
func _shapes_near(r: Rect2) -> Array:
	var g0 := Vector2i(floori(r.position.x / SHAPE_CELL), floori(r.position.y / SHAPE_CELL))
	var g1 := Vector2i(floori((r.end.x - 0.0001) / SHAPE_CELL), floori((r.end.y - 0.0001) / SHAPE_CELL))
	var out: Array = []
	if g0 == g1:
		for sh: Dictionary in _bucket(g0):
			if (sh.box as Rect2).intersects(r, true):
				out.append(sh)
		return out
	var seen := {}
	for gx in range(g0.x, g1.x + 1):
		for gy in range(g0.y, g1.y + 1):
			for sh: Dictionary in _bucket(Vector2i(gx, gy)):
				var id: int = sh.id
				if seen.has(id):
					continue
				seen[id] = true
				if (sh.box as Rect2).intersects(r, true):
					out.append(sh)
	out.sort_custom(func(x, y): return x.rank < y.rank or (x.rank == y.rank and x.id < y.id))
	return out


## Surface au point p : la forme la plus prioritaire qui le contient (vide = sol nu).
func layer_at(p: Vector2) -> Dictionary:
	for sh: Dictionary in _shapes_near(Rect2(p, Vector2.ZERO).grow(0.01)):
		if Geometry2D.is_point_in_polygon(p, sh.poly):
			return sh
	return {}


## Sol nu de la ville selon le style des rues autour (BlockFill.GROUND) : [couleur, motif].
const BARE := [
	[Color("#76a054"), P.grass],
	[Color("#d2ab82"), P.paving],
	[Color("#d8b888"), P.gravel],
	[Color("#c2bcb0"), P.slab],
	[Color("#c4b9a8"), P.slab],
	[Color("#dcbb86"), P.gravel],
]


## Sorte de sol nu en p : 0 = nature, sinon ville (BlockFill.GROUND).
func ground_kind(p: Vector2) -> int:
	var u: Dictionary = world.zone.get("urban", {})
	if u.is_empty():
		return 0
	var i := floori((p.x - float(u.ox)) / float(u.step))
	var j := floori((p.y - float(u.oy)) / float(u.step))
	return 0 if i < 0 or j < 0 or i >= int(u.cols) or j >= int(u.rows) else int(u.kind[j * int(u.cols) + i])


## Sol nu (hors rues et zones) en p : [hauteur, couleur, motif]. En ville, pierre, gravier ou béton ;
## au-delà, garrigue plus sèche en montant ; rochers dans les pentes fortes ; sable puis fond marin sous l'eau.
func _ground_look(p: Vector2, hv: float, slope := -1.0, curb := CURB) -> Array:
	if hv < Terrain.WET:
		return [hv, BEACH.darkened(0.08).lerp(SEABED, clampf((Terrain.WET - hv) / 1.6, 0.0, 1.0)), P.sand]
	var kind := ground_kind(p)
	if kind > 0:
		var fit := Refit.area(p)
		return [hv + curb, BARE[kind][0] if fit.is_empty() else (BARE[kind][0] as Color).lerp(fit.ground, 0.75), BARE[kind][1]]
	if (terrain.slope(p).length() if slope < 0.0 else slope) > 0.55:
		return [hv + curb, LIMESTONE, P.rock]
	if curb < CURB:
		# Garrigue : herbe rase, tantôt verte, tantôt dorée, terre claire sur les hauteurs.
		var dry := _dryness(p)
		if _chalk.has_point(p):
			# Les calanques : calcaire à fleur de sol, herbe rase et dorée dans les creux.
			var bare := clampf(_patches(p * 1.7) * 1.5 - 0.42 + slope_at(p, slope) * 0.9, 0.0, 1.0)
			var edge := smoothstep(0.0, 26.0, _chalk.end.x - p.x)
			var turf := Color("#83a653").lerp(Color("#b9b36a"), dry)
			return [hv + curb, Color("#719f50").lerp(Color("#98a853"), dry).lerp(turf.lerp(Color("#e6d9b4"), bare * 0.92), edge), P.grass if bare < 0.62 else P.gravel]
		return [hv + curb, Color("#719f50").lerp(Color("#98a853"), dry).lerp(Color("#b5ac6c"), clampf((hv - 16.0) / 30.0, 0.0, 0.5)), P.grass]
	return [hv + curb, LAWN.lerp(DRY_LAWN, clampf(hv / 18.0, 0.0, 1.0) * 0.6), P.grass]


## Les calanques : un sol à part (roche blanche, herbe sèche).
var _chalk := Rect2()
const CHALK := Color("#cfc4b0")


func slope_at(p: Vector2, known: float) -> float:
	return terrain.slope(p).length() if known < 0.0 else known


func net_near(p: Vector2, margin: float) -> bool:
	return net.clearance(p) < margin


var _dry_noise: FastNoiseLite
var _patch_noise: FastNoiseLite


## Où l'herbe haute se rassemble (0…1), par grandes taches.
func _patches(p: Vector2) -> float:
	if _patch_noise == null:
		_patch_noise = FastNoiseLite.new()
		_patch_noise.seed = 21
		_patch_noise.frequency = 1.0 / 26.0
	return clampf(_patch_noise.get_noise_2dv(p) * 1.1 + 0.5, 0.0, 1.0)


## Îlots d'herbes hautes (0…1, haut = dru) : une grande forme, un contour rongé par un bruit fin.
func _meadow(p: Vector2) -> float:
	return _patches(p * 2.6) * 0.72 + _patches(p * 9.0 + Vector2(310, 77)) * 0.28


## Sécheresse du sol de la garrigue (0 vert → 1 doré), par grandes taches.
func _dryness(p: Vector2) -> float:
	if _dry_noise == null:
		_dry_noise = FastNoiseLite.new()
		_dry_noise.seed = 9
		_dry_noise.frequency = 1.0 / 70.0
	return clampf(_dry_noise.get_noise_2dv(p) * 0.9 + 0.5, 0.0, 1.0)


## Apparence d'une surface : [couleur, motif, 0 (chaussée) ou 1 (à hauteur de trottoir, voir ZoneWorld.curb_at)].
func _layer_look(sh: Dictionary) -> Array:
	# Quartiers refaits (étape 33) : calade ou enrobé chaud, trottoir de pierre blonde, cours et quais dorés.
	var fit := Refit.ground(sh, net)
	if not fit.is_empty():
		if _is_witness(sh):
			match String(sh.layer):
				"road": return [Refit.D.WITNESS.road, P.slabs, 0.0]
				"curbstone": return [Refit.D.WITNESS.curb, P.curb, 1.0]
				"sidewalk": return [Refit.D.WITNESS.sidewalk, P.flags, 1.0]
		match String(sh.layer):
			"road":
				if fit.kind == "setts" and _setts_reach(sh):
					return [fit.area.road, P.setts, 0.0]
				return [Refit.D.MACADAM, P.macadam, 0.0]
			"curbstone": return [fit.area.curb, P.curb, 1.0]
			"sidewalk": return [fit.area.sidewalk, P.sidewalk, 1.0]
			"yard", "concrete": return [fit.area.ground, P.yard, 1.0]
	match String(sh.layer):
		"road": return [ROAD, P.asphalt, 0.0]
		"raceway": return [RACEWAY, P.macadam, 1.0]
		"curbstone": return [CURB_STONE_COLOR, P.curb, 1.0]
		"sidewalk": return [SLAB, P.sidewalk, 1.0]
		"alley": return [CALADE, P.alley, 1.0]
		"stairs": return [STAIR, P.stairs, 1.0]
		"plaza": return [PLAZA_STONE, P.plaza, 1.0]
		"sand": return [BEACH, P.sand, 1.0]
		"yard": return [CONCRETE, P.yard, 1.0]
		"grass": return [LAWN, P.grass, 1.0]
		"boardwalk": return [DECK, P.planks, 1.0]
		"tiles": return [Color("#d99b74"), P.terracotta, 1.0]
		"gravel": return [Color("#e6d8b8"), P.gravel, 1.0]
		"veg": return [Color("#8a6444"), P.soil, 1.0]
		"concrete": return [Color("#bdb7ab"), P.yard, 1.0]
		"tarmac": return [PortRefit.D.DOCK, P.dock, 1.0]
		"lawn": return [LAWN, P.grass, 1.0]
		"shoulder": return [Color("#cdbb93"), P.gravel, 1.0]
		"track": return [Color("#cfae7c"), P.gravel, 1.0]
		"ballast": return [Color("#b7a894"), P.gravel, 1.0]
		"verge": return [Color("#7da052"), P.grass, 1.0]
		"farmyard": return [Color("#d9c198"), P.gravel, 1.0]
		"forecourt": return [Color("#b9a99a"), P.yard, 1.0]
		"burnt": return [Color("#a5895c"), P.soil, 1.0]
		"crop_vine": return [Color("#bd9564"), P.soil, 1.0]
		"crop_lavender": return [Color("#c2a47a"), P.soil, 1.0]
		"crop_wheat": return [Color("#c79a3c"), P.soil, 1.0]
		"crop_sunflower": return [Color("#a37b4c"), P.soil, 1.0]
		"crop_plough": return [Color("#84593a"), P.soil, 1.0]
		"crop_stubble": return [Color("#cdb684"), P.grass, 1.0]
		"crop_meadow": return [Color("#739f4e"), P.grass, 1.0]
		"crop_olive": return [Color("#8da45a"), P.grass, 1.0]
		"crop_fruit": return [Color("#7a9f52"), P.grass, 1.0]
		"crop_salad", "crop_veg": return [Color("#94693f"), P.soil, 1.0]
		"court": return [sh.color if sh.color.a > 0.0 else C.COURT, P.court, 1.0]
	return [QUAY_STONE, P.quay, 1.0]


## Surface de la rue témoin (étape 39) ? Un coin de carrefour en est si toutes ses rues en sont.
func _is_witness(sh: Dictionary) -> bool:
	if sh.has("street"):
		return Refit.witness_street(net.streets[sh.street])
	if sh.has("streets"):
		return (sh.streets as Array).all(func(i: int) -> bool: return Refit.witness_street(net.streets[i]))
	return false


# ———————————————————————— Repères des sols ————————————————————————
# Le shader dessine les dalles dans le sens de la rue, les traces de roues dans les voies, la
# crasse au pied des murs : il lui faut, en chaque sommet, où l'on est sur la surface.

## Repères du point q sur la surface sh, selon le motif :
##   chaussée : (le long, en travers depuis le milieu, mètres jusqu'au bout de rue le plus proche) ;
##   trottoir, bordure : (le long, mètres depuis la chaussée, 0) ; ruelle, escalier : (le long,
##   en travers, demi-largeur) ; place, terrain de sport : (x, y depuis le centre, rayon) ;
##   ailleurs : (0, hauteur, 0).
func _coords(sh: Dictionary, q: Vector2, y: float) -> Vector3:
	if sh.has("street"):
		var st: Dictionary = net.streets[sh.street]
		var pts: PackedVector2Array = st.points
		var best := INF
		var s := 0.0
		var lat := 0.0
		for k in range(int(sh.k0), int(sh.k1)):
			var a := pts[k]
			var ab := pts[k + 1] - a
			var l := maxf(ab.length(), 1e-6)
			var t := clampf((q - a).dot(ab) / (l * l), 0.0, 1.0)
			var d := (a + ab * t).distance_squared_to(q)
			if d < best:
				best = d
				s = st.cum[k] + t * l
				lat = sqrt(d) * signf(ab.cross(q - a))
		match String(sh.layer):
			"road": return Vector3(s, lat, minf(s, float(st.length) - s))
			"curbstone", "sidewalk": return Vector3(s, absf(lat) - StreetNet.half_at(st, s), 0.0)
		return Vector3(s, lat, st.half)
	if sh.has("o"):
		var v := q - (sh.o as Vector2)
		return Vector3(v.angle() * float(sh.r), float(sh.r) - v.length(), 0.0)
	if sh.layer == "road":
		# Pan coupé d'un carrefour : du bitume sans voies.
		return Vector3(q.x, q.y, 0.0)
	if sh.has("c") and sh.layer in ["plaza", "court"]:
		var v := q - (sh.c as Vector2)
		return Vector3(v.x, v.y, sh.size.x)
	return Vector3(0.0, y, 0.0)


## Distance au mur le plus proche (0 : contre le mur, 1 : à plus de 2,5 m), pour la crasse et la mousse.
func _wall_near(q: Vector2) -> float:
	var key := Vector2i(roundi(q.x * 64.0), roundi(q.y * 64.0))
	var hit = _wall_cache.get(key)
	if hit != null:
		return hit
	var best := 2.5
	for w: Array in _walls_of(Vector2i(floori(q.x / SHAPE_CELL), floori(q.y / SHAPE_CELL))):
		var p: Vector2 = q if w[1] == 0.0 else (q - w[2]).rotated(-w[1])
		var r: Rect2 = w[0]
		best = minf(best, p.distance_to(p.clamp(r.position, r.end)))
	best /= 2.5
	_wall_cache[key] = best
	return best


var _wall_cache := {}
var _wall_lists := {}


## Murs à moins de 2,5 m d'une case de 4 m : [rectangle, angle, centre] (cherchés une fois par case).
func _walls_of(key: Vector2i) -> Array:
	var hit = _wall_lists.get(key)
	if hit != null:
		return hit
	var out := []
	var mid := (Vector2(key) + Vector2(0.5, 0.5)) * SHAPE_CELL
	var reach := SHAPE_CELL * 0.71 + 2.5
	for c: Dictionary in world.colliders_near(mid, reach):
		if (c.tag != "building" and c.tag != "wall") or ZoneWorld.push_out(mid, reach, c) == Vector2.ZERO:
			continue
		if c.kind == "obox":
			out.append([Rect2(-c.hw, -c.hh, c.hw * 2.0, c.hh * 2.0), float(c.rot), Vector2(c.x, c.y)])
		elif c.kind == "rect":
			out.append([Rect2(c.x, c.y, c.w, c.h), 0.0, Vector2.ZERO])
	_wall_lists[key] = out
	return out


## Distance au bord de la chaussée (0 : contre la bordure, 1 : à 4 m ou plus). Aux carrefours, la rue
## la plus « profonde » compte : pas de crasse au milieu du croisement.
func _curb_near(sh: Dictionary, q: Vector2, at: Vector3) -> float:
	var depth := 0.0
	if sh.has("street"):
		var half := StreetNet.half_at(net.streets[sh.street], net.streets[sh.street].cum[sh.k0])
		depth = half - absf(at.y)
		if at.z > half + 8.0:
			return clampf(depth / 4.0, 0.0, 1.0)
	if depth >= 4.0:
		return 1.0
	for seg: Array in _roads_of(Vector2i(floori(q.x / SHAPE_CELL), floori(q.y / SHAPE_CELL))):
		depth = maxf(depth, seg[2] - Geometry2D.get_closest_point_to_segment(q, seg[0], seg[1]).distance_to(q))
	return clampf(depth / 4.0, 0.0, 1.0)


var _road_lists := {}


## Milieux de chaussée qui couvrent une case de 4 m : [début, fin, demi-largeur], par
## tronçons de 3 m (les courbes sont douces : la corde suffit), cherchés une fois par case.
func _roads_of(key: Vector2i) -> Array:
	var hit = _road_lists.get(key)
	if hit != null:
		return hit
	var out := []
	var mid := (Vector2(key) + Vector2(0.5, 0.5)) * SHAPE_CELL
	var reach := SHAPE_CELL * 0.71
	var spans := {}
	for item: Array in net._grid.get(Vector2i(floori(mid.x / StreetNet.CELL), floori(mid.y / StreetNet.CELL)), []):
		var st: Dictionary = net.streets[item[0]]
		var i: int = item[1]
		if not StreetNet.is_road(st):
			continue
		if Geometry2D.get_closest_point_to_segment(mid, st.points[i], st.points[i + 1]).distance_to(mid) > float(st.half) + reach:
			continue
		if not spans.has(item[0]):
			spans[item[0]] = {}
		# Tronçons de 3 m : trois fois moins de segments à mesurer.
		spans[item[0]][i / 3] = true
	for index: int in spans:
		var pts: PackedVector2Array = net.streets[index].points
		for k: int in spans[index]:
			out.append([pts[k * 3], pts[mini(k * 3 + 3, pts.size() - 1)], StreetNet.half_at(net.streets[index], net.streets[index].cum[k * 3])])
	_road_lists[key] = out
	return out


## Taille (en cases) des blocs de sol posés d'un coup quand une seule surface les couvre.
const BLOCK := 8


## La surface qui couvre tout le bloc ({} : sol nu, rien ne le touche), null si le bloc est partagé.
func _block_owner(shapes: Array, box: Rect2) -> Variant:
	var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	for sh: Dictionary in shapes:
		var poly: PackedVector2Array = sh.poly
		if Geometry2D.intersect_polygons(corners, poly).is_empty():
			continue
		if not _covers(poly, box):
			return null
		if sh.layer == "sidewalk":
			# Trottoir au bord de l'eau : chaque case décide (sol nu dans l'eau).
			var o := terrain.origin
			var y := box.position.y + 0.5
			while y < box.end.y:
				var x := box.position.x + 0.5
				while x < box.end.x:
					if terrain.is_wet(Vector2(x, y)):
						return null
					x += Terrain.STEP
				y += Terrain.STEP
		return sh
	return {}


## Les formes réduites à leur partie dans r (moins de sommets : découpe des cases bien plus rapide).
func _clipped(shapes: Array, r: Rect2) -> Array:
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var out := []
	for sh: Dictionary in shapes:
		var poly: PackedVector2Array = sh.poly
		if (sh.box as Rect2).encloses(r) or poly.size() <= 8:
			if poly.size() <= 8:
				out.append(sh)
				continue
		for part: PackedVector2Array in Geometry2D.intersect_polygons(poly, box):
			if Geometry2D.is_polygon_clockwise(part) != Geometry2D.is_polygon_clockwise(poly):
				continue
			var c := sh.duplicate()
			c.poly = part
			var b := Rect2(part[0], Vector2.ZERO)
			for q in part:
				b = b.expand(q)
			c.box = b
			out.append(c)
	return out


## Un bloc de cases : d'un coup s'il n'a qu'une surface, sinon coupé en quatre, jusqu'à la case.
func _ground_block(bi: int, bj: int, ni: int, nj: int, shapes: Array) -> void:
	var o := terrain.origin
	var st := Terrain.STEP
	var box := Rect2(o.x + bi * st, o.y + bj * st, ni * st, nj * st)
	var owner = _block_owner(shapes, box)
	if owner != null:
		_grid(bi, bj, ni, nj, owner)
		return
	if ni <= 1 and nj <= 1:
		_cell(box, shapes)
		return
	var hi := maxi(1, ni / 2)
	var hj := maxi(1, nj / 2)
	for part: Array in [[bi, bj, hi, hj], [bi + hi, bj, ni - hi, hj], [bi, bj + hj, hi, nj - hj], [bi + hi, bj + hj, ni - hi, nj - hj]]:
		if part[2] <= 0 or part[3] <= 0:
			continue
		var sub := Rect2(o.x + part[0] * st, o.y + part[1] * st, part[2] * st, part[3] * st)
		var inside := shapes.filter(func(x): return (x.box as Rect2).intersects(sub, true))
		_ground_block(part[0], part[1], part[2], part[3], inside)


## Pose ni × nj cases du terrain à partir de la case (i0, j0), toutes de la surface sh ({} : sol nu).
func _grid(i0: int, j0: int, ni: int, nj: int, sh: Dictionary) -> void:
	var o := terrain.origin
	var st := Terrain.STEP
	var look := [] if sh.is_empty() else _layer_look(sh)
	# Sommets de la grille : hauteur, normale, couleur, motif.
	var w := ni + 1
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var pat := PackedFloat32Array()
	var at := PackedVector3Array()
	for j in nj + 1:
		for i in w:
			var q := o + Vector2(i0 + i, j0 + j) * st
			var vx: Array = _vertex(q)
			var hv: float = vx[0]
			nrm.append(vx[1])
			if look.is_empty():
				var g := _ground_look(q, hv, vx[2], vx[3])
				pos.append(Vector3(q.x, g[0], q.y))
				col.append(Color(g[1], _wall_near(q)))
				pat.append(g[2])
				at.append(Vector3(0.0, g[0], 0.0))
			else:
				var y := hv + float(look[2]) * float(vx[3])
				pos.append(Vector3(q.x, y, q.y))
				at.append(_coords(sh, q, y))
				col.append(Color(look[0], _curb_near(sh, q, at[at.size() - 1]) if sh.layer == "road" else _wall_near(q)))
				pat.append(look[1])
	var verts := PackedVector3Array()
	var vn := PackedVector3Array()
	var vc := PackedColorArray()
	var vp := PackedFloat32Array()
	var va := PackedVector3Array()
	for j in nj:
		for i in ni:
			var a := j * w + i
			var quad := [a, a + 1, a + w + 1, a, a + w + 1, a + w]
			for k: int in quad:
				verts.append(pos[k])
				vn.append(nrm[k])
				vc.append(col[k])
				vp.append(pat[a])
				va.append(at[k])
	kit.add_triangles(verts, vn, vc, vp, PackedFloat32Array(), va)


## Découpe une case du terrain entre les surfaces et dessine chaque morceau.
## near : les formes autour (déjà rangées par priorité), pour ne pas les rechercher à chaque case.
func _cell(cell: Rect2, near: Variant = null) -> void:
	var rest: Array = [PackedVector2Array([cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y)])]
	var shapes: Array = _shapes_near(cell) if near == null else near
	for sh: Dictionary in shapes:
		if rest.is_empty():
			break
		var layer: String = sh.layer
		var poly: PackedVector2Array = sh.poly
		# Case entièrement dans la forme (cas le plus courant) : pas de découpe.
		if rest.size() == 1 and (rest[0] as PackedVector2Array).size() == 4 and _covers(poly, cell):
			if not (layer == "sidewalk" and terrain.is_wet(cell.get_center())):
				_piece(rest[0], sh)
				return
		var next: Array = []
		for piece: PackedVector2Array in rest:
			for part: PackedVector2Array in Geometry2D.intersect_polygons(piece, poly):
				# Trottoir dans l'eau (quais) : on laisse le sol nu.
				if layer == "sidewalk" and terrain.is_wet(_centroid(part)):
					next.append(part)
					continue
				_piece(part, sh)
			next.append_array(_clip(piece, poly, 0))
		rest = next
	for piece: PackedVector2Array in rest:
		_piece(piece, {})


## Vrai si la case est entièrement dans poly (ses 4 coins dedans, aucun sommet de poly dans la case).
func _covers(poly: PackedVector2Array, cell: Rect2) -> bool:
	for c in [cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y)]:
		if not Geometry2D.is_point_in_polygon(c, poly):
			return false
	for q in poly:
		if cell.has_point(q):
			return false
	return true


## piece moins poly, sans trou : si poly tombe entièrement dedans, on coupe piece en deux d'abord.
func _clip(piece: PackedVector2Array, poly: PackedVector2Array, depth: int) -> Array:
	var parts := Geometry2D.clip_polygons(piece, poly)
	var holed := false
	var cw := Geometry2D.is_polygon_clockwise(piece)
	for part: PackedVector2Array in parts:
		if Geometry2D.is_polygon_clockwise(part) != cw:
			holed = true
	if not holed:
		return parts
	if depth > 3:
		return parts.filter(func(q): return Geometry2D.is_polygon_clockwise(q) == cw)
	var box := Rect2(piece[0], Vector2.ZERO)
	for q in piece:
		box = box.expand(q)
	var c := _centroid(poly)
	var halves: Array[Rect2] = [Rect2(box.position, Vector2(c.x - box.position.x, box.size.y)), Rect2(Vector2(c.x, box.position.y), Vector2(box.end.x - c.x, box.size.y))]
	var out := []
	for h in halves:
		var rect := PackedVector2Array([h.position, Vector2(h.end.x, h.position.y), h.end, Vector2(h.position.x, h.end.y)])
		for sub: PackedVector2Array in Geometry2D.intersect_polygons(piece, rect):
			out.append_array(_clip(sub, poly, depth + 1))
	return out


static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in poly:
		c += q
	return c / maxf(1.0, poly.size())


## Hauteur du terrain et normale en un point (les coins de cases reviennent quatre fois : en mémoire).
var _vcache := {}


func _vertex(q: Vector2) -> Array:
	var key := Vector2i(roundi(q.x * 512.0), roundi(q.y * 512.0))
	var hit = _vcache.get(key)
	if hit != null:
		return hit
	var hv: float
	var sl: Vector2
	# Sommet de la grille du terrain (cas le plus courant) : lecture directe, pente par différences centrées
	# (même résultat que terrain.slope, bien plus rapide).
	var gx := (q.x - terrain.origin.x) / Terrain.STEP
	var gy := (q.y - terrain.origin.y) / Terrain.STEP
	var i := roundi(gx)
	var j := roundi(gy)
	if absf(gx - i) < 1e-4 and absf(gy - j) < 1e-4 and i > 0 and j > 0 and i < terrain.cols - 1 and j < terrain.rows - 1:
		hv = terrain.at(i, j)
		sl = Vector2(terrain.at(i + 1, j) - terrain.at(i - 1, j), terrain.at(i, j + 1) - terrain.at(i, j - 1)) / (2.0 * Terrain.STEP)
	else:
		hv = terrain.height(q)
		sl = terrain.slope(q)
	var out := [hv, Vector3(-sl.x, 1.0, -sl.y).normalized(), sl.length(), world.curb_at(q)]
	_vcache[key] = out
	return out


## Dessine un morceau de surface (sh vide : sol nu) posé sur le relief ; bordure le long des chaussées.
func _piece(raw: PackedVector2Array, sh: Dictionary) -> void:
	for poly: PackedVector2Array in _simple(raw):
		_simple_piece(poly, sh)


## Le découpage rend parfois un contour « pincé » (deux régions qui se touchent en un point, le même
## point deux fois) : on le sépare en contours simples, sans points en double.
static func _simple(raw: PackedVector2Array) -> Array:
	var poly := PackedVector2Array()
	for q in raw:
		if poly.is_empty() or poly[poly.size() - 1].distance_squared_to(q) > 1e-8:
			poly.append(q)
	while poly.size() > 1 and poly[0].distance_squared_to(poly[poly.size() - 1]) <= 1e-8:
		poly.remove_at(poly.size() - 1)
	if poly.size() < 3:
		return []
	for i in poly.size():
		for j in range(i + 2, poly.size()):
			if poly[i].distance_squared_to(poly[j]) <= 1e-8:
				var a := poly.slice(i, j)
				var b := poly.slice(j)
				b.append_array(poly.slice(0, i))
				var out := _simple(a)
				out.append_array(_simple(b))
				return out
	return [poly]


func _simple_piece(poly: PackedVector2Array, sh: Dictionary) -> void:
	var count := poly.size()
	if count < 3:
		return
	var idx: PackedInt32Array
	if count == 4 and _is_box(poly):
		idx = PackedInt32Array([0, 1, 2, 0, 2, 3])
	else:
		idx = Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			# Contour un peu dégénéré (points alignés, doublons) : Delaunay, triangles dans le contour.
			var uniq := PackedVector2Array()
			var map := PackedInt32Array()
			for q in poly:
				var found := -1
				for u in uniq.size():
					if uniq[u].distance_squared_to(q) <= 1e-8:
						found = u
						break
				if found < 0:
					found = uniq.size()
					uniq.append(q)
				map.append(found)
			var first := PackedInt32Array()
			first.resize(uniq.size())
			for k in range(map.size() - 1, -1, -1):
				first[map[k]] = k
			var all := Geometry2D.triangulate_delaunay(uniq)
			for t in range(0, all.size(), 3):
				var ta := uniq[all[t]]
				var tb := uniq[all[t + 1]]
				var tc := uniq[all[t + 2]]
				if Geometry2D.is_point_in_polygon((ta + tb + tc) / 3.0, poly) and Geometry2D.is_point_in_polygon((ta * 4.0 + tb + tc) / 6.0, poly) \
						and Geometry2D.is_point_in_polygon((ta + tb * 4.0 + tc) / 6.0, poly) and Geometry2D.is_point_in_polygon((ta + tb + tc * 4.0) / 6.0, poly):
					idx.append_array([first[all[t]], first[all[t + 1]], first[all[t + 2]]])
	if idx.is_empty():
		return
	var look := [] if sh.is_empty() else _layer_look(sh)
	var ys := PackedFloat32Array()
	var cols := PackedColorArray()
	var nrm := PackedVector3Array()
	ys.resize(count)
	cols.resize(count)
	nrm.resize(count)
	var at := PackedVector3Array()
	at.resize(count)
	var pat := 0
	for k in count:
		var vx: Array = _vertex(poly[k])
		var hv: float = vx[0]
		nrm[k] = vx[1]
		if look.is_empty():
			var g := _ground_look(poly[k], hv, vx[2], vx[3])
			ys[k] = g[0]
			cols[k] = Color(g[1], _wall_near(poly[k]))
			at[k] = Vector3(0.0, g[0], 0.0)
			if k == 0:
				pat = g[2]
		else:
			ys[k] = hv + float(look[2]) * float(vx[3])
			at[k] = _coords(sh, poly[k], ys[k])
			cols[k] = Color(look[0], _curb_near(sh, poly[k], at[k]) if sh.layer == "road" else _wall_near(poly[k]))
	if not look.is_empty():
		pat = look[1]
	var verts := PackedVector3Array()
	var vn := PackedVector3Array()
	var vc := PackedColorArray()
	var vp := PackedFloat32Array()
	var va := PackedVector3Array()
	for t in range(0, idx.size(), 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		var a := Vector3(poly[i0].x, ys[i0], poly[i0].y)
		var b := Vector3(poly[i1].x, ys[i1], poly[i1].y)
		var c3 := Vector3(poly[i2].x, ys[i2], poly[i2].y)
		# Godot montre la face dont les sommets tournent dans le sens des aiguilles d'une montre.
		if (b - a).cross(c3 - a).y > 0.0:
			var tmp := i1
			i1 = i2
			i2 = tmp
		for k: int in [i0, i1, i2]:
			verts.append(Vector3(poly[k].x, ys[k], poly[k].y))
			vn.append(nrm[k])
			vc.append(cols[k])
			vp.append(pat)
			va.append(at[k])
	kit.add_triangles(verts, vn, vc, vp, PackedFloat32Array(), va)
	if not sh.is_empty() and sh.layer == "road":
		_curbs(poly)


static func _is_box(poly: PackedVector2Array) -> bool:
	return is_equal_approx(poly[0].y, poly[1].y) and is_equal_approx(poly[1].x, poly[2].x) \
		and is_equal_approx(poly[2].y, poly[3].y) and is_equal_approx(poly[3].x, poly[0].x)


## Bordures : face verticale le long des côtés d'un morceau de chaussée qui ne touchent pas une autre
## chaussée (de la chaussée jusqu'au niveau du trottoir).
func _curbs(poly: PackedVector2Array) -> void:
	var cw := Geometry2D.is_polygon_clockwise(poly)
	for e in poly.size():
		var a := poly[e]
		var b := poly[(e + 1) % poly.size()]
		if a.distance_squared_to(b) < 1e-6:
			continue
		var d := (b - a).normalized()
		# Normale vers l'extérieur du morceau.
		var out := Vector2(d.y, -d.x) if not cw else Vector2(-d.y, d.x)
		var m := (a + b) / 2.0 + out * 0.04
		var there := layer_at(m)
		if not there.is_empty() and there.layer == "road":
			continue
		if terrain.is_wet(m):
			continue
		var ha := terrain.height(a)
		var hb := terrain.height(b)
		var ka := world.curb_at(a)
		var kb := world.curb_at(b)
		# À la campagne, le bas-côté est au ras de la route : pas de bordure.
		if ka < 0.02 and kb < 0.02:
			continue
		if Refit.witness(m):
			# Rue témoin : arête arrondie, comme une pierre usée (elle avance un peu sur la chaussée).
			var lip := -out * 0.07
			var soft := Vector3(-out.x, 1.0, -out.y).normalized()
			var stone: Color = Refit.D.WITNESS.curb
			_quad(Vector3(a.x, ha + ka, a.y), Vector3(b.x, hb + kb, b.y), Vector3(b.x + lip.x, hb + kb - 0.06, b.y + lip.y), Vector3(a.x + lip.x, ha + ka - 0.06, a.y + lip.y), soft, stone.lightened(0.06), P.plain)
			_quad(Vector3(a.x + lip.x, ha + ka - 0.06, a.y + lip.y), Vector3(b.x + lip.x, hb + kb - 0.06, b.y + lip.y), Vector3(b.x + lip.x, hb - 0.02, b.y + lip.y), Vector3(a.x + lip.x, ha - 0.02, a.y + lip.y),
				Vector3(-out.x, 0, -out.y), stone.darkened(0.12), P.plain)
			continue
		_quad(Vector3(a.x, ha + ka, a.y), Vector3(b.x, hb + kb, b.y), Vector3(b.x, hb - 0.02, b.y), Vector3(a.x, ha - 0.02, a.y),
			Vector3(-out.x, 0, -out.y), CURB_STONE_COLOR.darkened(0.08), P.plain)


## Le sol d'un quartier : une grille de triangles qui suit le relief, et les flancs de la maquette
## là où le quartier ne touche pas un autre quartier.
func ground(r: Rect2, near: Dictionary) -> void:
	var o := terrain.origin
	var st := Terrain.STEP
	var i0 := maxi(0, roundi((r.position.x - o.x) / st))
	var i1 := mini(terrain.cols - 1, roundi((r.end.x - o.x) / st))
	var j0 := maxi(0, roundi((r.position.y - o.y) / st))
	var j1 := mini(terrain.rows - 1, roundi((r.end.y - o.y) / st))
	var nx := i1 - i0 + 1
	var ny := j1 - j0 + 1
	# Le sol découpé, case par case : chaque morceau appartient à une seule surface.
	# Par blocs de BLOCK cases : un bloc couvert par une seule surface (ou sans aucune) est posé d'un coup.
	for bj in range(j0, j1, BLOCK):
		for bi in range(i0, i1, BLOCK):
			var ni := mini(BLOCK, i1 - bi)
			var nj := mini(BLOCK, j1 - bj)
			var box := Rect2(o.x + bi * st, o.y + bj * st, ni * st, nj * st)
			_ground_block(bi, bj, ni, nj, _clipped(_shapes_near(box), box.grow(0.5)))
	# Hauteurs du bord (pour les flancs).
	var ys := PackedFloat32Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := o + Vector2(i, j) * st
			ys.append(_ground_look(p, terrain.at(i, j), -1.0, world.curb_at(p))[0])
	# Flancs de la maquette (bleu sous la mer, bord du plateau ailleurs).
	for side in ["n", "s", "e", "w"]:
		if near.get(side, false):
			continue
		var line: Array[Vector2i] = []
		match side:
			"n": for i in nx: line.append(Vector2i(i, 0))
			"s": for i in nx: line.append(Vector2i(i, ny - 1))
			"w": for j in ny: line.append(Vector2i(0, j))
			"e": for j in ny: line.append(Vector2i(nx - 1, j))
		var out: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0), "e": Vector3(1, 0, 0)}[side]
		for k in line.size() - 1:
			var ka := line[k].y * nx + line[k].x
			var kb := line[k + 1].y * nx + line[k + 1].x
			var pa := Vector2(o.x + (i0 + line[k].x) * st, o.y + (j0 + line[k].y) * st)
			var pb := Vector2(o.x + (i0 + line[k + 1].x) * st, o.y + (j0 + line[k + 1].y) * st)
			var wet := ys[ka] < Terrain.WATER or ys[kb] < Terrain.WATER
			var ta := maxf(ys[ka], Terrain.WATER) if wet else ys[ka]
			var tb := maxf(ys[kb], Terrain.WATER) if wet else ys[kb]
			_quad(Vector3(pa.x, ta, pa.y), Vector3(pb.x, tb, pb.y), Vector3(pb.x, BOTTOM, pb.y), Vector3(pa.x, BOTTOM, pa.y),
				out, C.WATER_DEEP if wet else C.BOARD_EDGE, P.plain)


## Quadrilatère (a, b, c, d dans l'ordre du tour), tourné vers n.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color, pat: int) -> void:
	var verts := PackedVector3Array([a, b, c, a, c, d])
	# Godot montre la face dont les sommets tournent dans le sens des aiguilles d'une montre.
	if (b - a).cross(c - a).dot(n) > 0.0:
		verts = PackedVector3Array([a, c, b, a, d, c])
	var nrm := PackedVector3Array()
	var colors := PackedColorArray()
	var pats := PackedFloat32Array()
	for k in 6:
		nrm.append(n)
		colors.append(color)
		pats.append(pat)
	kit.add_triangles(verts, nrm, colors, pats)


# ———————————————————————— Les rues ————————————————————————

## Rayon de la bordure arrondie au coin de deux rues.
const CORNER_R := 3.4

## Coins des carrefours : {node, fan: PackedVector2Array (centre, bout de bordure, arc…, bout de
## bordure), arc: PackedVector2Array, o: Vector2 (centre de l'arc), r, box: Rect2}.
var _corners: Array[Dictionary] = []
## Où s'arrête le trottoir droit d'une rue avant l'arc : "indice|bout|côté" → mètres depuis le bout.
var _trims := {}


## Pour chaque carrefour : les rues rangées par angle, et entre deux rues voisines, une bordure en
## arc de cercle tangente aux deux bords de chaussée (comme un vrai coin de trottoir).
func _build_corners() -> void:
	for id in net.nodes:
		var c: Vector2 = net.nodes[id]
		var arms: Array[Dictionary] = []
		for index: int in net.at_node.get(id, []):
			var st: Dictionary = net.streets[index]
			if not StreetNet.is_road(st):
				continue
			var at_a: bool = st.a == id
			var s := minf(4.0, float(st.length) / 2.0)
			var p := net.point_at(index, s if at_a else float(st.length) - s)
			var d := (p - c).normalized()
			arms.append({"index": index, "end": "a" if at_a else "b", "d": d, "half": float(st.half_a if at_a else st.half_b), "ang": d.angle()})
		if arms.size() < 2:
			continue
		arms.sort_custom(func(x, y): return x.ang < y.ang)
		for k in arms.size():
			var ai: Dictionary = arms[k]
			var aj: Dictionary = arms[(k + 1) % arms.size()]
			var gap := wrapf(float(aj.ang) - float(ai.ang), 0.0, TAU)
			var di: Vector2 = ai.d
			var dj: Vector2 = aj.d
			# Normales tournées vers l'intérieur de l'angle.
			var ni := Vector2(-di.y, di.x)
			var nj := Vector2(dj.y, -dj.x)
			var ei := c + ni * float(ai.half)
			var ej := c + nj * float(aj.half)
			var fan := PackedVector2Array([c])
			var arc := PackedVector2Array()
			var o := Vector2.ZERO
			var r := CORNER_R
			if gap > deg_to_rad(20.0) and gap < deg_to_rad(155.0):
				for attempt in 3:
					var oi := c + ni * (float(ai.half) + r)
					var oj := c + nj * (float(aj.half) + r)
					var hit = Geometry2D.line_intersects_line(oi, di, oj, dj)
					if hit == null:
						break
					o = hit
					var ti := o - ni * r
					var tj := o - nj * r
					if (ti - c).dot(di) < 9.0 and (tj - c).dot(dj) < 9.0 and (ti - c).dot(di) > 0.0 and (tj - c).dot(dj) > 0.0:
						var a0 := (ti - o).angle()
						var a1 := (tj - o).angle()
						var span := angle_difference(a0, a1)
						var steps := maxi(3, ceili(absf(span) / 0.2))
						for m in steps + 1:
							arc.append(o + Vector2.from_angle(a0 + span * m / steps) * r)
						break
					r *= 0.55
			if arc.is_empty():
				fan.append(ei)
				fan.append(ej)
			else:
				fan.append_array(arc)
				_trims["%d|%s|%d" % [ai.index, ai.end, _side_of(ai, ni)]] = (arc[0] - c).dot(di)
				_trims["%d|%s|%d" % [aj.index, aj.end, _side_of(aj, nj)]] = (arc[arc.size() - 1] - c).dot(dj)
			var box := Rect2(c, Vector2.ZERO)
			for q in fan:
				box = box.expand(q)
			_corners.append({"streets": [ai.index, aj.index], "rural": net.streets[ai.index].rural or net.streets[aj.index].rural, "node": id, "fan": fan, "arc": arc, "o": o, "r": r, "box": box})


## Côté (1 : à gauche du sens de la rue, -1 : à droite) d'une normale n au bout d'une rue.
func _side_of(arm: Dictionary, n: Vector2) -> int:
	var d: Vector2 = arm.d if arm.end == "a" else -(arm.d as Vector2)
	return 1 if n.dot(StreetNet.left_of(d)) > 0.0 else -1


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, pat: int) -> void:
	var verts := PackedVector3Array([a, b, c])
	if (b - a).cross(c - a).dot(Vector3.UP) > 0.0:
		verts = PackedVector3Array([a, c, b])
	var nrm := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	kit.add_triangles(verts, nrm, PackedColorArray([color, color, color]), PackedFloat32Array([pat, pat, pat]))


## Marquage des rues dont le milieu est dans r : pointillés au milieu, posés sur la pente.
func streets(r: Rect2) -> void:
	for index in net.streets.size():
		var st: Dictionary = net.streets[index]
		var pts: PackedVector2Array = st.points
		if pts.size() < 2 or not r.has_point(pts[pts.size() / 2]) or not StreetNet.is_road(st):
			continue
		var fit := Refit.road(index, net)
		if fit.get("kind", "") == "setts":
			_setts_ends(index)
			continue
		if float(st.half) < 2.8:
			continue
		var s := 5.0
		while s < float(st.length) - 6.0:
			var p := net.point_at(index, s + 0.75)
			var d := net.dir_at(index, s + 0.75)
			# Pas de pointillés dans les virages serrés (ils partiraient en biais).
			var bend := absf(net.dir_at(index, maxf(0.0, s - 1.5)).angle_to(net.dir_at(index, minf(float(st.length), s + 3.0))))
			if bend < deg_to_rad(14.0):
				paint(p, d, 1.5, 0.18, C.MARKING if fit.is_empty() else Refit.D.PAINT)
			s += 3.0


## Peinture au sol : rectangle (long × large) centré en p, dans le sens d, collé au relief.
func paint(p: Vector2, d: Vector2, length: float, width: float, color: Color, pattern := P.marking) -> void:
	var l := StreetNet.left_of(d) * width / 2.0
	var sl := terrain.slope(p)
	var n := Vector3(-sl.x, 1.0, -sl.y).normalized()
	# En petits morceaux : une longue bande passerait sous la chaussée là où la pente change.
	var parts := maxi(1, ceili(length / 0.6))
	for k in parts:
		var a := p + d * length * (float(k) / parts - 0.5)
		var b := p + d * length * (float(k + 1) / parts - 0.5)
		var v: Array[Vector3] = []
		for c: Vector2 in [a + l, b + l, b - l, a - l]:
			v.append(Vector3(c.x, terrain.height(c) + 0.045, c.y))
		_quad(v[0], v[1], v[2], v[3], n, color, pattern)


# ———————————————————————— Le rivage ————————————————————————

## Murs de quai (pierre, bornes d'amarrage) et rochers le long de l'eau, dans r.
func shores(r: Rect2) -> void:
	for w in terrain.waters:
		var poly: PackedVector2Array = w.poly
		# Pas de 2 m comptés tout autour du bassin (les lanternes gardent leur écart d'un bord à l'autre).
		var run := 0
		for e in poly.size():
			var kind: String = w.kinds[e]
			if kind == "beach":
				continue
			var a := poly[e]
			var b := poly[(e + 1) % poly.size()]
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var dir := (b - a) / len
			var into := StreetNet.left_of(dir)
			if not Geometry2D.is_point_in_polygon((a + b) / 2.0 + into * 0.5, poly):
				into = -into
			var steps := maxi(1, ceili(len / 2.0))
			for k in steps:
				var t0 := k * len / steps
				var t1 := (k + 1) * len / steps
				var p := a + dir * (t0 + t1) / 2.0
				run += 1
				if not r.has_point(p):
					continue
				var land := terrain.height(p - into * 1.2)
				if land < Terrain.WET:
					continue
				if _chalk.has_point(p) and land > 1.5:
					# Une falaise, pas un quai : la roche nue derrière les rochers (Crags), sans joints ni bornes.
					kit.box(p.x - into.x * 0.25, Terrain.FLOOR - 0.3, p.y - into.y * 0.25, len / steps + 0.3, land - 0.12 - (Terrain.FLOOR - 0.3), 0.9, CHALK, 0.0, -dir.angle())
					continue
				if kind == "quay":
					var top := land + world.curb_at(p)
					var c := p + into * 0.15
					_kit_stone(c, t1 - t0 + 0.05, top, -dir.angle())
					if k % 4 == 1 and (run % 6 != 0 or not Refit.covers(p)):
						var q := p - into * 0.45
						kit.cylinder(q.x, top, q.y, 0.13, 0.17, 0.5, C.METAL, 8)
						kit.sphere(q.x, top + 0.5, q.y, 0.13, C.METAL, 1, 8)
					elif k % 4 == 3 and run % 6 != 0 and Refit.covers(p) and not world.blocked(p - into * 0.8, 0.9):
						Refit.quayside(kit, p, into, top)
					elif run % 6 == 0 and Refit.covers(p) and not world.blocked(p - into * 0.5, 0.2):
						lantern.call(Refit.quay_lantern(kit, p, into, top), Vector3(p.x + into.x * 1.3, Terrain.WATER + 0.14, p.y + into.y * 1.3 + 1.6))
				else:
					for n in 2:
						var rp := a + dir * (t0 + _rng.randf() * (t1 - t0)) + into * _rng.randf_range(0.2, 2.2)
						var rr := _rng.randf_range(0.45, 1.05)
						kit.pattern = P.stone
						kit.sphere(rp.x, maxf(terrain.height(rp), Terrain.FLOOR) + rr * 0.25, rp.y, rr, ROCKS[_rng.randi() % ROCKS.size()], 0.7, 7)
						kit.pattern = P.plain


func _kit_stone(c: Vector2, length: float, top: float, ry: float) -> void:
	kit.pattern = P.stone
	kit.box(c.x, Terrain.FLOOR - 0.3, c.y, length, top - (Terrain.FLOOR - 0.3), 0.6, C.QUAY_WALL, 0.0, ry)
	kit.pattern = P.plain
	kit.box(c.x, top, c.y, length, 0.08, 0.75, C.STONE, 0.0, ry)
