class_name CivicFront
extends RefCounted
## La façade d'un bâtiment public (étape 42, lot 5) : la mairie avait la devanture d'une boutique.
## Des arcades entre des pilastres, une porte sous son arc, un balcon à balustres et ses drapeaux, une frise
## gravée, un fronton. Affichage seulement ; le modèle s'efface avec la façade quand on est dedans.

const STONE := Color("#d8c092")
const PALE := Color("#efe2c4")
const GLASS := Color("#7f9fae")
const IRON := Color("#2f3f57")
const CURB := WorldBuilder.CURB
## Largeur d'une travée (m) et naissance des arcs.
const BAY := 2.55
const SPRING := 2.75


## Rez-de-chaussée. slab et at : ceux de WorldBuilder._shopfront (t le long du mur, o vers la rue).
static func ground(fk: MeshKit, d: Dictionary, slab: Callable, at: Callable, length: float, t_door: float) -> void:
	# Soubassement de pierre et bandeau.
	slab.call(length / 2.0, 0.06, CURB, length + 0.1, 0.55, 0.16, STONE.darkened(0.14), 0.04)
	var n := maxi(1, floori((length / 2.0 - 1.6) / BAY))
	var first := 1.72
	var posts: Array[float] = []
	for s: float in [-1.0, 1.0]:
		for k in n:
			var t := t_door + s * (first + BAY * (k + 0.5))
			_arch(fk, at, slab, t, 1.44, CURB + 0.62, SPRING, true)
			slab.call(t, 0.1, CURB + 0.5, 1.9, 0.12, 0.26, PALE, 0.03)
		for k in n + 1:
			posts.append(t_door + s * (first + BAY * k))
	_arch(fk, at, slab, t_door, float(d.door.width) + 0.24, CURB, 2.42, false)
	for t in posts:
		_pilaster(slab, t, CURB, d.height - 1.25)
	# Entablement : corniche, frise où le nom est gravé, larmier.
	slab.call(length / 2.0, 0.12, d.height - 1.22, length + 0.2, 0.16, 0.3, PALE, 0.04)
	slab.call(length / 2.0, 0.08, d.height - 1.06, length, 0.92, 0.16, STONE.lightened(0.1), 0.03)
	slab.call(length / 2.0, 0.18, d.height - 0.16, length + 0.34, 0.2, 0.42, PALE, 0.05)
	_balcony(fk, slab, at, t_door)


## Un pilastre : base, fût cannelé d'une rainure, chapiteau.
static func _pilaster(slab: Callable, t: float, y: float, top: float) -> void:
	slab.call(t, 0.13, y, 0.56, 0.62, 0.3, STONE.darkened(0.06), 0.04)
	slab.call(t, 0.1, y + 0.6, 0.42, top - y - 0.86, 0.2, PALE, 0.04)
	slab.call(t, 0.205, y + 0.85, 0.08, top - y - 1.4, 0.02, STONE.darkened(0.1), 0.0)
	slab.call(t, 0.13, top - 0.28, 0.54, 0.12, 0.28, STONE, 0.03)
	slab.call(t, 0.15, top - 0.16, 0.62, 0.16, 0.34, PALE, 0.04)


## Une baie sous un arc plein cintre : encadrement, vitre à petits bois, clef d'arc. glazed : fausse au-dessus de la porte
## (seul l'éventail est vitré).
static func _arch(fk: MeshKit, at: Callable, slab: Callable, t: float, w: float, y0: float, spring: float, glazed: bool) -> void:
	var y := CURB + spring
	var r := w / 2.0
	var round_at := func(radius: float, o: float, depth: float, color: Color) -> void:
		var q: Vector2 = at.call(t, o)
		fk.shape(_half_disc(radius, depth), Vector3(q.x, y - 0.01, q.y), color)
	round_at.call(r + 0.2, 0.05, 0.14, PALE)
	round_at.call(r, 0.09, 0.1, GLASS)
	for s: float in [-1.0, 1.0]:
		slab.call(t + s * (r + 0.1), 0.06, y0, 0.2, y - y0, 0.16, PALE, 0.02)
		slab.call(t + s * (r + 0.1), 0.09, y - 0.12, 0.3, 0.14, 0.22, STONE, 0.03)
	# L'imposte : traverse et rayons de l'éventail.
	slab.call(t, 0.13, y - 0.04, w, 0.09, 0.08, IRON, 0.0)
	for k in 3:
		var a := PI * (k + 1) / 4.0
		var m: Vector2 = at.call(t + cos(a) * r * 0.5, 0.145)
		fk.shape(MeshKit.rounded_box(0.05, r, 0.05, 0.0, 1), Vector3(m.x, y + sin(a) * r * 0.5, m.y), IRON, Vector3(0, 0, a - PI / 2.0))
	if glazed:
		slab.call(t, 0.07, y0, w, y - y0, 0.06, GLASS, 0.0)
		slab.call(t, 0.12, y0, 0.08, y - y0, 0.06, IRON, 0.0)
		for k in 2:
			slab.call(t, 0.12, y0 + (y - y0) * (k + 1) / 3.0, w, 0.05, 0.05, IRON, 0.0)
	slab.call(t, 0.14, y + r - 0.02, 0.3, 0.4, 0.26, STONE, 0.04)


## Demi-disque debout, face au sud (le dessus d'une baie en plein cintre).
static func _half_disc(r: float, depth: float) -> Array:
	var tris := []
	var n := 16
	for k in n:
		var a := Vector3(cos(PI * k / n), sin(PI * k / n), 0.0) * r
		var b := Vector3(cos(PI * (k + 1) / n), sin(PI * (k + 1) / n), 0.0) * r
		var z := Vector3(0, 0, depth / 2.0)
		tris.append([z, a + z, b + z])
		tris.append([a + z, a - z, b + z])
		tris.append([b + z, a - z, b - z])
	return MeshKit._flat_triangles(tris, Vector3(0, r * 0.4, 0))


## Le balcon d'honneur : consoles, dalle, balustres, deux drapeaux.
static func _balcony(fk: MeshKit, slab: Callable, at: Callable, t: float) -> void:
	var y := CURB + 3.95
	for s: float in [-1.0, 1.0]:
		slab.call(t + s * 1.72, 0.42, y - 0.5, 0.3, 0.5, 0.7, STONE, 0.08)
	slab.call(t, 0.55, y, 4.5, 0.18, 1.1, PALE, 0.05)
	for k in 12:
		var b: Vector2 = at.call(t - 2.05 + 4.1 * k / 11.0, 0.98)
		fk.cylinder(b.x, y + 0.18, b.y, 0.055, 0.085, 0.42, PALE.lightened(0.2), 8)
	slab.call(t, 0.98, y + 0.58, 4.5, 0.12, 0.22, PALE, 0.04)
	# (Aux deux bouts, penchés vers le dehors : le nom gravé reste lisible entre eux.)
	_flag(fk, at, t - 2.0, y + 0.6, 0.55, [Color("#2f4f8f"), Color("#f4efe2"), Color("#c2413a")])
	_flag(fk, at, t + 2.0, y + 0.6, -0.55, [Color("#c2413a"), Color("#f4efe2"), Color("#2f4f8f")])


## Drapeau penché de lean sur sa hampe, la toile tournée vers la place.
static func _flag(fk: MeshKit, at: Callable, t: float, y: float, lean: float, colors: Array, out := 1.06) -> void:
	var q: Vector2 = at.call(t, out)
	var foot := Vector3(q.x, y, q.y)
	var turn := Basis(Vector3.BACK, lean)
	var put := func(arrays: Array, local: Vector3, color: Color, rot := Vector3.ZERO) -> void:
		fk.shape(arrays, foot + turn * local, color, Vector3(rot.x, rot.y, lean))
	put.call(MeshKit.cylinder_arrays(0.03, 0.035, 2.1, 8), Vector3(0, 1.05, 0), Color("#8a6a3c"))
	put.call(MeshKit.sphere_arrays(0.075, 10), Vector3(0, 2.14, 0), Color("#d9a93f"))
	var way := -1.0 if lean > 0.0 else 1.0
	for k in 3:
		# Trois lés qui ondulent un peu.
		put.call(MeshKit.rounded_box(0.42, 0.86 - 0.03 * k, 0.03, 0.0, 1), Vector3(way * (0.23 + 0.4 * k), 1.6 - 0.05 * k, 0.05 * (k % 2)), colors[k], Vector3(0, 0.16 if k % 2 else -0.16, 0))
	if colors[0] == colors[1]:
		put.call(MeshKit.sphere_arrays(0.2, 14), Vector3(way * 0.63, 1.55, 0.02), Color("#e6b23c"))


## Fronton au-dessus de la corniche de l'étage, l'écu de la ville au milieu.
static func pediment(fk: MeshKit, at: Callable, t: float, top: float, paint: Dictionary) -> void:
	var q: Vector2 = at.call(t, 0.02)
	fk.box(q.x, top - 0.2, q.y, 7.9, 0.24, 0.72, PALE, 0.05)
	fk.shape(MeshKit.gable_arrays(0.62, 7.7, 1.75), Vector3(q.x, top + 0.04, q.y), PALE, Vector3(0, PI / 2.0, 0))
	var f: Vector2 = at.call(t, 0.08)
	fk.shape(MeshKit.gable_arrays(0.58, 6.3, 1.32), Vector3(f.x, top + 0.14, f.y), STONE.darkened(0.08), Vector3(0, PI / 2.0, 0))
	var e: Vector2 = at.call(t, 0.44)
	# Au faîte, le drapeau de la ville : une mirabelle d'or sur fond de nuit.
	_flag(fk, at, t, top + 1.7, 0.0, [Color("#28395e"), Color("#28395e"), Color("#28395e")], 0.05)
	PlantKit.place(fk, "emblem_shield_0", Vector3(e.x, top + 0.2, e.y), 0.0, Vector3.ONE * 1.15, 1.0, paint, true)
