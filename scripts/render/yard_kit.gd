class_name YardKit
extends RefCounted
## Dessine ce qui remplit le cœur des pâtés de maisons (world/block_fill.gd) : clôtures qui suivent
## le relief, mobilier des cours et des jardins, linge et guirlandes au-dessus des ruelles, et ce qui
## se pose sur les toits. Modèles : tools/blender/city.py. Tout va dans le maillage du carreau (MeshKit).

const C := preload("res://scripts/render/palette.gd")
const P := MeshKit.PATTERN
const CURB := ZoneWorld.CURB
## Enduits des murs de clôture, selon le style du quartier.
const WALL_COLORS := {
	"panier": ["#ecd3a4", "#e6c79a", "#f0dfc0"], "port": ["#cfc6b4", "#c4bcae"], "dock": ["#cfc6b4", "#c4bcae", "#b8684a"], "biscuit": ["#b8684a", "#c9bfae"],
	"plage": ["#f4ead6"], "pralines": ["#f1e6cf"],
}


## Une clôture de a à b : elle suit la pente par petits pans.
## under : f(point) → numéro de la maison posée dessus (0 : aucune), avec qui ce bout de mur s'efface.
static func fence(kit: MeshKit, world: ZoneWorld, w: Dictionary, style: String, under := Callable()) -> void:
	var a := Vector2(w.ax, w.ay)
	var b := Vector2(w.bx, w.by)
	var length := a.distance_to(b)
	var kind := String(w.kind)
	var slope := absf(world.base_at(a) - world.base_at(b)) / maxf(0.1, length)
	var n := maxi(1, ceili(length / (1.3 if kind in ["hedge", "drystone", "stone"] else (2.2 if slope > 0.06 else 6.0))))
	var step := length / n
	var ry := -(b - a).angle()
	var h: float = w.h
	var roll := absi(hash(Vector2(roundf(a.x / 12.0), roundf(a.y / 12.0))))
	# Quartier refait (étape 33) : murs de la couleur des maisons, chaperon de tuiles.
	var fit := Refit.area(a)
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var p0 := world.base_at(a.lerp(b, float(k) / n))
		var p1 := world.base_at(a.lerp(b, float(k + 1) / n))
		var lo := minf(p0, p1)
		var hi := maxf(p0, p1)
		kit.ground = lo
		if under.is_valid():
			kit.house = under.call(p)
		match kind:
			"drystone", "stone":
				# Muret de pierres claires et rondes (étape 35).
				var tall := h + 0.1 + hi - lo
				var rows := maxi(1, roundi(tall / 1.0))
				for row in rows:
					PlantKit.place(kit, "pebblewall_%d" % (absi(hash(p + Vector2(0, row))) % 3), Vector3(p.x, lo + CURB - 0.06 + row * tall / rows, p.y), ry,
						Vector3(step * 1.02, tall / rows, 1.0), 0.93 + float(absi(hash(p)) % 15) / 100.0)
			"hedge":
				PlantKit.place(kit, "hedgerow_%d" % (absi(hash(p)) % 2), Vector3(p.x, lo + CURB - 0.05, p.y), ry,
					Vector3(step * 1.02, h + hi - lo, 1.0), 0.92 + float(absi(hash(p)) % 17) / 100.0)
			"fence":
				kit.box(p.x, lo - 0.1, p.y, step + 0.02, 0.45 + CURB + hi - lo, 0.2, Color("#b5afa3"), 0.0, ry)
				kit.pattern = P.metal
				kit.box(p.x, hi + CURB + 0.35, p.y, step - 0.06, h - 0.35, 0.05, Color(["#7f9a94", "#9aa3a0", "#a8795c"][roll % 3]), 0.0, ry)
				kit.pattern = P.plain
				kit.box(p.x - (b - a).normalized().x * step / 2.0, lo, p.y - (b - a).normalized().y * step / 2.0, 0.09, h + CURB + hi - lo + 0.05, 0.09, C.METAL, 0.0, ry)
			_:
				var list: Array = WALL_COLORS.get(style, WALL_COLORS.panier)
				var col := Color(list[roll % list.size()])
				if not fit.is_empty():
					col = Color(String(fit.walls[roll % fit.walls.size()])).lerp(Color("#d8b98c"), 0.35)
				kit.pattern = P.brick if col == Color("#b8684a") else P.plaster
				kit.box(p.x, lo - 0.3, p.y, step + 0.02, h + 0.3 + CURB + hi - lo, 0.26, col, 0.0, ry)
				# Chaperon : tuiles sur les murs d'enduit, pierre plate sur les murets.
				kit.pattern = P.plain
				kit.box(p.x, hi + CURB + h, p.y, step + 0.03, 0.09, 0.42, Color("#e6dac2") if fit.is_empty() and style in ["port", "biscuit"] else Color("#bd6340" if fit.is_empty() else "#a85a40"), 0.0, ry)
				kit.pattern = P.plain
	kit.ground = 0.0


## Un objet de cour ou de jardin ; faux si ce n'en est pas un. (Le repère du kit est posé au sol en p.)
static func prop(kit: MeshKit, world: ZoneWorld, p: Dictionary, ry: float, style: String) -> bool:
	var at := Vector3(p.x, CURB, p.y)
	var h := absi(hash(Vector2(p.x, p.y)))
	var tint := 0.94 + float(h % 13) / 100.0
	var paint := {"paint": Color(p.get("color", "#efe6d4"))}
	match String(p.type):
		"pot":
			var list: Array = [2, 2, 1, 3, 0] if style != "biscuit" else [2, 1]
			PlantKit.place(kit, "pot_%d" % list[h % list.size()], at, float(h % 628) / 100.0, Vector3.ONE * float(p.get("size", 1.0)) * (0.85 + float(h % 30) / 100.0), tint)
		"laundry":
			PlantKit.place(kit, "laundry_%d" % (h % 2), at, ry, Vector3(float(p.get("size", 3.0)) / 3.0, 1, 1))
		"overhead":
			var fam := "garland_0" if p.what == "garland" else "overhead_%d" % (h % 3)
			PlantKit.place(kit, fam, Vector3(p.x, CURB + (3.9 if p.what == "garland" else 5.0 + float(h % 14) / 10.0), p.y), ry, Vector3(float(p.size) / 4.0, 1, 1))
		"garden_table":
			PlantKit.place(kit, "garden_table_0", at, ry, Vector3.ONE, 1.0, paint)
			if p.get("parasol", false):
				PlantKit.place(kit, "parasol_0", at, ry, Vector3(0.95, 0.92, 0.95), 1.0, paint)
		"lounger":
			PlantKit.place(kit, "lounger_0", at, ry, Vector3.ONE, 1.0, paint)
		"shed":
			PlantKit.place(kit, "shed_0", at, ry, Vector3.ONE, tint)
		"swing":
			PlantKit.place(kit, "swing_0", at, ry)
		"vespa":
			PlantKit.place(kit, "vespa_0", at, ry, Vector3.ONE, 1.0, paint)
		"pallets":
			PlantKit.place(kit, "pallets_0", at, ry, Vector3.ONE, tint)
		"drums":
			PlantKit.place(kit, "drums_0", at, ry, Vector3.ONE, tint)
		"rock":
			PlantKit.place(kit, "rock_%d" % (h % 2), at, ry, Vector3.ONE * float(p.get("size", 1.0)), tint)
		"veg_row":
			var size: float = p.get("size", 3.0)
			var n := maxi(1, roundi(size))
			for k in n:
				var o := Vector2(-size / 2.0 + (k + 0.5) * size / n, 0).rotated(-ry)
				var rel := world.base_at(Vector2(p.x, p.y) + o) - world.base_at(Vector2(p.x, p.y))
				PlantKit.place(kit, "veg_%d" % (int(p.get("crop", 0)) % 4), at + Vector3(o.x, rel, o.y), ry + (PI if k % 2 else 0.0), Vector3(size / n, 1, 1), tint)
		"pool":
			_pool(kit, world, p, ry)
		"newsstand", "morris", "tub":
			PlantKit.place(kit, String(p.type) + "_0", at, ry)
		"recycling":
			for k in 3:
				var o := Vector2((k - 1) * 1.45, 0).rotated(-ry)
				PlantKit.place(kit, "recycling_0", at + Vector3(o.x, 0, o.y), ry, Vector3.ONE, 1.0, {"paint": Color(["#3f8f57", "#e2b93a", "#3f6fa0"][k])})
		"belvedere":
			for k in int(float(p.size) / 2.0):
				PlantKit.place(kit, "rw_fence_0", at + Vector3((k + 0.5) * 2.0 - float(p.size) / 2.0, 0, 0).rotated(Vector3.UP, ry), ry)
		"gare":
			PlantKit.place(kit, "rw_station_0", at, ry, Vector3.ONE, 1.0, {}, true)
		"ck_stand", "ck_tower", "ck_pits", "ck_arch", "ck_gantry", "ck_lorry":
			PlantKit.place(kit, String(p.type) + "_0", at, ry, Vector3.ONE, 1.0, {}, true)
		"piece":
			# Objet d'une scène composée (data/compositions.gd) ; sans modèle : on s'y cogne, c'est tout (ce qui bouge est
			# dessiné ailleurs).
			if String(p.model) == "":
				return true
			var tones := paint
			if p.has("level"):
				# À cette altitude, quel que soit le fond (rochers et épave en mer).
				at.y = float(p.level) - kit.frame.origin.y
			if p.has("flower"):
				tones["flower"] = Color(String(p.flower))
			var fit := Vector3.ONE * float(p.get("size", 1.0))
			if p.has("stretch"):
				fit = Vector3(p.stretch[0], p.stretch[1], p.stretch[2])
			if p.get("drape", false):
				# Un tapis : il épouse la pente.
				var q := Vector2(p.x, p.y)
				var ax := Vector3(1.0, (world.ground_at(q + Vector2(0.5, 0)) - world.ground_at(q - Vector2(0.5, 0))), 0)
				var az := Vector3(0, (world.ground_at(q + Vector2(0, 0.5)) - world.ground_at(q - Vector2(0, 0.5))), 1.0)
				var mid := (world.ground_at(q + Vector2(0, 0.5)) + world.ground_at(q - Vector2(0, 0.5))) / 2.0 - kit.frame.origin.y
				PlantKit.place_xf(kit, String(p.model), Transform3D(Basis(ax * fit.x, Vector3.UP * fit.y, az * fit.z), Vector3(at.x, mid + 0.025, at.z)), 1.0, tones)
				return true
			PlantKit.place(kit, String(p.model), at, ry, fit, 1.0, tones)
		"bike_rack":
			PlantKit.place(kit, "bike_rack_0", at, ry)
		_:
			return false
	return true


## Piscine : margelle de pierre de niveau, eau turquoise, échelle.
static func _pool(kit: MeshKit, world: ZoneWorld, p: Dictionary, ry: float) -> void:
	var w: float = p.w
	var d: float = p.h
	var c := Vector2(p.x, p.y)
	# La margelle est au niveau du point le plus haut du tour.
	var top := 0.0
	for q in CityGen.obox_poly(p.x, p.y, w + 0.6, d + 0.6, rad_to_deg(-ry)):
		top = maxf(top, world.base_at(q) - world.base_at(c))
	var y := CURB + top
	for e: Array in [[0.0, -d / 2.0 - 0.18, w + 0.72, 0.36], [0.0, d / 2.0 + 0.18, w + 0.72, 0.36], [-w / 2.0 - 0.18, 0.0, 0.36, d], [w / 2.0 + 0.18, 0.0, 0.36, d]]:
		var o := Vector2(e[0], e[1]).rotated(-ry)
		kit.box(p.x + o.x, y - top - 0.5, p.y + o.y, e[2], top + 0.62, e[3], Color("#efe6d2"), 0.0, ry)
	PlantKit.place(kit, "pool_water_0", Vector3(p.x, y + 0.04, p.y), ry, Vector3(w, 1, d))
	var l := Vector2(w * 0.32, d / 2.0).rotated(-ry)
	PlantKit.place(kit, "pool_ladder_0", Vector3(p.x + l.x, y + 0.06, p.y + l.y), ry)


# ———————————————————————— Bâtiments de travail ————————————————————————

## Atelier de brique à toit en dents de scie, ou hangar en tôle : grand rideau, baies hautes, extracteurs.
## b est dans son repère local ; top : haut des murs ; blind(point) : mur mitoyen ?
static func work_building(kit: MeshKit, b: Dictionary, top: float, blind: Callable) -> void:
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	var color := Color(b.color)
	var roof := Color(b.roof_color)
	var hangar: bool = b.use == "hangar"
	var h := absi(hash(b.id))
	var tin := hangar and h % 4 != 3
	kit.pattern = P.metal if tin else P.brick
	kit.box(cx, 0.1, cz, b.w, top - 0.1, b.h, color, 0.0)
	kit.pattern = P.plain
	kit.box(cx, -0.3, cz, b.w + 0.12, 1.2, b.h + 0.12, Color("#c98a6a"))
	kit.box(cx, 0.88, cz, b.w + 0.2, 0.12, b.h + 0.2, Color("#f3e2c2"))
	var trim := Color("#f3e2c2")
	# Façade : pilastres, grand portail, baies d'atelier à petits carreaux.
	for side: String in ["n", "s", "e", "w"]:
		var horizontal := side == "n" or side == "s"
		var length: float = b.w if horizontal else b.h
		var ry: float = {"s": 0.0, "n": PI, "e": PI / 2, "w": -PI / 2}[side]
		var out: Vector2 = {"s": Vector2(0, b.h / 2.0), "n": Vector2(0, -b.h / 2.0), "e": Vector2(b.w / 2.0, 0), "w": Vector2(-b.w / 2.0, 0)}[side]
		var along := Vector2(cos(ry), -sin(ry))
		var bays := maxi(1, floori(length / 3.4))
		for k in bays + 1:
			var q: Vector2 = Vector2(cx, cz) + out + along * (-length / 2.0 + length * k / bays) * 0.985
			kit.box(q.x, 0, q.y, 0.35 if horizontal else 0.16, top, 0.16 if horizontal else 0.35, trim)
		for k in bays:
			var t := -length / 2.0 + length * (k + 0.5) / bays
			var q: Vector2 = Vector2(cx, cz) + out * 1.0 + along * t
			var probe := q + out.normalized() * 1.0
			if side != "s" and blind.call(probe):
				continue
			var bw := length / bays - 0.9
			if side == "s" and k == bays / 2:
				# Rideau de fer.
				kit.pattern = P.metal
				kit.box(q.x + out.normalized().x * 0.03, CURB, q.y + out.normalized().y * 0.03, bw if horizontal else 0.12, 3.2, 0.12 if horizontal else bw,
					Color(["#2f9a9c", "#e2694a", "#f0b63c", "#4d7fbe"][h % 4]))
				kit.pattern = P.plain
				kit.box(q.x, CURB + 3.2, q.y, bw + 0.3 if horizontal else 0.3, 0.22, 0.3 if horizontal else bw + 0.3, trim)
				continue
			var y0 := 1.4 if top < 6.0 else 1.8
			var wh := minf(2.2, top - y0 - 0.8)
			if wh < 0.8:
				continue
			kit.glow = 1.0 if (h + k) % 3 == 0 else 0.0
			kit.box(q.x, y0, q.y, bw if horizontal else 0.1, wh, 0.1 if horizontal else bw, C.WINDOW_GLASS)
			kit.glow = 0.0
			for m in 4:
				var u: Vector2 = q + along * (-bw / 2.0 + bw * m / 3.0)
				kit.box(u.x, y0, u.y, 0.07 if horizontal else 0.15, wh, 0.15 if horizontal else 0.07, trim)
			kit.box(q.x, y0 + wh * 0.5, q.y, bw if horizontal else 0.15, 0.07, 0.15 if horizontal else bw, trim)
			kit.box(q.x, y0 - 0.12, q.y, bw + 0.2 if horizontal else 0.24, 0.12, 0.24 if horizontal else bw + 0.2, trim)
	kit.box(cx, top - 0.22, cz, b.w + 0.14, 0.24, b.h + 0.14, trim)
	kit.box(cx, top - 0.02, cz, b.w + 0.3, 0.14, b.h + 0.3, trim)
	kit.pattern = P.metal
	if String(b.roof) == "shed":
		var n := maxi(2, roundi(b.w / 4.5))
		kit.shape(MeshKit.saw_arrays(b.w, b.h, 1.7, n), Vector3(cx, top, cz), roof)
		kit.pattern = P.plain
		for k in n:
			var x: float = cx - b.w / 2.0 + b.w * (k + 1) / n
			kit.glow = 1.0
			kit.box(x + 0.02, top + 0.2, cz, 0.06, 1.35, b.h - 0.6, C.WINDOW_GLASS.lightened(0.15))
			kit.glow = 0.0
			for m in maxi(2, roundi(b.h / 1.6)) + 1:
				kit.box(x + 0.04, top + 0.2, cz - b.h / 2.0 + 0.3 + (b.h - 0.6) * m / maxi(2, roundi(b.h / 1.6)), 0.08, 1.35, 0.07, trim)
	else:
		var along_x: bool = b.w >= b.h
		var length: float = (b.w if along_x else b.h) + 0.5
		var half: float = (b.h if along_x else b.w) / 2.0
		kit.shape(MeshKit.gable_arrays(length, half * 2.0 + 0.6, half * 0.38), Vector3(cx, top - 0.05, cz), roof, Vector3(0, 0.0 if along_x else PI / 2, 0))
		kit.pattern = P.plain
		for k in maxi(1, floori(length / 6.0)):
			var t := -length / 2.0 + (k + 0.5) * length / maxi(1, floori(length / 6.0))
			PlantKit.place(kit, "vent_0", Vector3(cx + (t if along_x else 0.0), top + half * 0.36, cz + (0.0 if along_x else t)))
	kit.pattern = P.plain


# ———————————————————————— Toits ————————————————————————

## Toit mansardé des beaux immeubles : corniche, brisis d'ardoise à lucarnes, terrasson de zinc, souches.
static func mansard(kit: MeshKit, b: Dictionary, top: float, blind: Callable) -> void:
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	var color := Color(b.color)
	var roof := Color(b.roof_color)
	var stone := color.lerp(C.STONE, 0.5)
	kit.box(cx, top - 0.35, cz, b.w + 0.3, 0.18, b.h + 0.3, stone)
	kit.box(cx, top - 0.17, cz, b.w + 0.6, 0.2, b.h + 0.6, stone.lightened(0.05))
	kit.pattern = P.roof
	kit.shape(MeshKit.frustum_arrays(b.w + 0.2, b.h + 0.2, 2.5, 0.95), Vector3(cx, top + 0.03, cz), roof)
	kit.pattern = P.plain
	kit.box(cx, top + 2.45, cz, b.w - 1.55, 0.14, b.h - 1.55, Color("#8b959b"))
	kit.shape(MeshKit.hip_arrays(b.w - 1.7, b.h - 1.7, 0.7), Vector3(cx, top + 2.58, cz), Color("#98a2a8"))
	for side: String in ["s", "n"]:
		var n := maxi(1, floori((b.w - 1.6) / 2.6))
		var s := 1.0 if side == "s" else -1.0
		for k in n:
			var x: float = cx - (b.w - 1.6) / 2.0 + (b.w - 1.6) * (k + 0.5) / n
			var z: float = cz + s * (b.h / 2.0 - 0.1)
			if side == "n" and blind.call(Vector2(x, z - 1.0)):
				continue
			PlantKit.place(kit, "dormer_0", Vector3(x, top + 0.1, z), 0.0 if side == "s" else PI, Vector3.ONE, 1.0, {"stone": stone}, absi(hash(Vector2(x, z))) % 3 == 0)
	for sx in [-1.0, 1.0]:
		var x: float = cx + sx * (b.w / 2.0 - 0.75)
		kit.pattern = P.brick
		kit.box(x, top + 1.4, cz, 0.6, 2.7, 1.7, Color("#c27a58"))
		kit.pattern = P.plain
		kit.box(x, top + 4.1, cz, 0.72, 0.12, 1.82, C.STONE)
		for m in 3:
			kit.cylinder(x, top + 4.2, cz - 0.5 + m * 0.5, 0.1, 0.13, 0.4, Color("#c8703f"), 6)


## Petits équipements posés sur un toit en pente (faîte le long de x si along_x) : fenêtres de toit, antenne, parabole.
static func pitched_extras(kit: MeshKit, b: Dictionary, base: float, rise: float, half: float, over: float, along_x: bool) -> void:
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	var h := absi(hash(String(b.id) + "toit"))
	var length: float = b.w if along_x else b.h
	var pitch := atan2(rise, half + over)
	# Point du toit : t le long du faîte, u de 0 (faîte) à 1 (bord), côté s.
	var put := func(model: String, t: float, u: float, s: float, tilt: bool, dy := 0.0) -> void:
		var o := Vector3(t, rise * (1.0 - u) + dy, s * u * (half + over))
		var basis := Basis(Vector3.RIGHT, s * pitch) if tilt else Basis()
		var turn := Basis(Vector3.UP, 0.0 if along_x else PI / 2)
		PlantKit.place_xf(kit, model, Transform3D(turn, Vector3(cx, base, cz)) * Transform3D(basis, o))
	if h % 3 != 0 and half > 2.5:
		for k in 1 + h % 2:
			put.call("skylight_0", (-0.22 + 0.4 * k) * length, 0.5, 1.0 if (h / 3) % 2 == 0 else -1.0, true)
	if (h / 7) % 3 == 0:
		put.call("antenna_0", length * 0.36, 0.05, 1.0, false, -0.1)
	elif (h / 7) % 3 == 1:
		put.call("dish_0", -length * 0.36, 0.35, 1.0, false, -0.1)


## Toit-terrasse vivant : pergola, linge, citerne, pots, cabanon d'escalier.
static func terrace_extras(kit: MeshKit, b: Dictionary, top: float, homely: bool) -> void:
	var cx: float = b.x + b.w / 2.0
	var cz: float = b.y + b.h / 2.0
	var h := absi(hash(String(b.id) + "terrasse"))
	var color := Color(b.color)
	var w: float = b.w
	var d: float = b.h
	# Cabanon de l'escalier, avec sa porte.
	kit.pattern = P.plaster
	kit.box(cx - w * 0.24, top, cz - d * 0.22, 1.9, 2.2, 1.9, color.darkened(0.04))
	kit.pattern = P.plain
	kit.box(cx - w * 0.24, top + 2.2, cz - d * 0.22, 2.1, 0.12, 2.1, C.STONE)
	kit.box(cx - w * 0.24, top + 0.05, cz - d * 0.22 + 0.96, 0.8, 1.85, 0.05, Color("#7a4a2c"))
	if homely and w > 6.5 and d > 6.5 and h % 5 < 3:
		PlantKit.place(kit, "pergola_0", Vector3(cx + w * 0.18, top + 0.02, cz + d * 0.16), 0.0, Vector3.ONE, 1.0,
			{"paint": Color(["#e8ddc6", "#7fa3b8", "#d98a6a", "#8fae8a"][h % 4])})
		for k in 3:
			PlantKit.place(kit, "pot_%d" % ((h + k) % 4), Vector3(cx - w * 0.36 + k * 0.7, top + 0.02, cz + d * 0.36), k * 1.7)
	elif homely and w > 5.5 and h % 5 < 5:
		PlantKit.place(kit, "laundry_%d" % (h % 2), Vector3(cx + w * 0.1, top + 0.02, cz + d * 0.2), 0.0, Vector3(minf(1.0, (w - 2.0) / 3.4), 1, 1))
	else:
		PlantKit.place(kit, "tank_0", Vector3(cx + w * 0.25, top + 0.02, cz + d * 0.22))
		PlantKit.place(kit, "vent_0", Vector3(cx - w * 0.05, top + 0.02, cz + d * 0.28))
	if (h / 5) % 2 == 0:
		PlantKit.place(kit, "ac_0", Vector3(cx + w * 0.3, top, cz - d * 0.28), PI / 2)
	if (h / 5) % 3 == 0:
		PlantKit.place(kit, "antenna_0", Vector3(cx - w * 0.24, top + 2.3, cz - d * 0.22))
	elif (h / 5) % 3 == 1:
		PlantKit.place(kit, "dish_0", Vector3(cx + w * 0.38, top + 0.5, cz + d * 0.4))
