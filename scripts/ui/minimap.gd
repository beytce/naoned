class_name Minimap
extends Control
## Plan rond en bas à droite de l'écran, centré sur le joueur, le nord toujours en haut.
## Elle dessine la zone (sols, rues, maisons) d'après les données, puis ce que le jeu lui
## donne à chaque image (set_state) : le joueur, la police, les contacts, le but du boulot.

const C := preload("res://scripts/render/palette.gd")
## Mètres visibles d'un bord à l'autre.
const SPAN := 120.0
const SIZE := 132.0

var zone: Dictionary
## {player: Vector2, heading: float, officers: [Vector2], units: [Vector2], contacts: [Vector2],
##  target: Vector2 (ou INF), places: [{pos, letter, color}], yaw: float (rotation de la caméra),
##  route: PackedVector2Array (chemin du GPS), center: Vector2 (centre de la vue, le joueur par défaut),
##  cursor: Vector2 (curseur de la grande carte)}
var state := {}
## Mètres visibles d'un bord à l'autre (la grande carte change ce réglage pour zoomer).
var span := SPAN
## Grande carte : fond plus clair, pas de cadre ni de « N » (le nord est toujours en haut).
var big := false
var _t := 0.0
var _font: Font


func _init(z: Dictionary) -> void:
	zone = z
	name = "MiniCarte"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	clip_contents = true
	_font = ThemeDB.fallback_font


## Points fixes à signaler (commerces, garage, hôpital, commissariat), d'après la zone.
static func places_of(z: Dictionary) -> Array:
	var out := []
	for it in z.get("interiors", []):
		if it.has("facade"):
			# Une maison habitée (villa) : rien à y acheter, son repère vient quand on la connaît.
			continue
		var letter := "A" if it.get("shop", "") == "weapons" else "€"
		var color := Color("#b9a4f0") if letter == "A" else Color("#8fd6c9")
		# Étape 17 : banques (B) et bijouteries (◆), en or.
		# Étape 19 : le studio du joueur (M comme maison).
		if it.get("home", false):
			letter = "M"
			color = Color("#9fd38a")
		# Étape 22 : les hangars du port.
		if it.has("hangar"):
			letter = "D"
			color = Color("#b9c2c6")
		if String(it.get("id", "")) == "mairie":
			letter = "H"
			color = Color("#e8dfcc")
		match "bank" if it.get("bank", false) else String(it.get("heist", {}).get("kind", "")):
			"bank":
				letter = "B"
				color = Color("#f2c95a")
			"jewelry":
				letter = "◆"
				color = Color("#f2c95a")
		# Étape 37 : la concession (V comme voitures) et la carrosserie (R comme réparer). Les commerces
		# achetés deviennent une étoile verte (MoneyGame._mark, d'après l'id).
		match String(it.get("shop", "")):
			"cars":
				letter = "V"
				color = Color("#f0a08a")
			"paint":
				letter = "R"
				color = Color("#c9a4e0")
		out.append({"pos": Vector2(it.x + it.w / 2.0, it.y + it.h / 2.0), "letter": letter, "color": color, "id": String(it.get("id", "")),
			"name": String(it.get("name", ""))})
	# Arrêts de bus (étape 22) : un repère par arrêt, entre les deux côtés de la rue.
	var halts := {}
	var names := {}
	for s: Dictionary in z.get("bus_stops", []):
		names[s.id] = s.name
		halts[s.id] = halts.get(s.id, []) + [Vector2(s.x, s.y)]
	for id in halts:
		var mid := Vector2.ZERO
		for p: Vector2 in halts[id]:
			mid += p / halts[id].size()
		out.append({"pos": mid, "letter": "7", "color": Color("#6fd0cf"), "name": "Bus 7 · " + String(names[id])})
	var g: Dictionary = z.get("chop_shop", {})
	if not g.is_empty():
		out.append({"pos": Vector2(g.x + g.w / 2.0, g.y + g.h / 2.0), "letter": "G", "color": Color("#ffb38a"),
			"name": String(g.get("name", "Garage"))})
	if z.has("hospital"):
		out.append({"pos": Vector2(z.hospital.x, z.hospital.y), "letter": "+", "color": Color("#ff9fb2"),
			"name": String(z.hospital.get("name", ""))})
	if z.has("police_station"):
		out.append({"pos": Vector2(z.police_station.x, z.police_station.y), "letter": "P", "color": Color("#9fc8ff"),
			"name": String(z.police_station.get("name", ""))})
	return out


func set_state(s: Dictionary) -> void:
	state = s
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta


func _scale() -> float:
	return size.x / span


func _to_map(p: Vector2) -> Vector2:
	return (p - _center()) * _scale() + size / 2.0


func _to_world(m: Vector2) -> Vector2:
	return (m - size / 2.0) / _scale() + _center()


## Point que la carte garde au milieu, au lieu du curseur (toute la carte est montrée) ; INF : aucun.
var framed := Vector2.INF


func _center() -> Vector2:
	if framed != Vector2.INF:
		return framed
	return state.get("center", state.get("player", Vector2(zone.width / 2.0, zone.height / 2.0)))


## Point de la carte tourné comme la vue (pour les repères dessinés sans rotation du canevas).
func _pt(p: Vector2) -> Vector2:
	return size / 2.0 + (_to_map(p) - size / 2.0).rotated(_yaw())


func _yaw() -> float:
	return float(state.get("yaw", 0.0))


func _poly(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_to_map(p))
	return out


## Quartiers en courbes : la mer, les places et la plage, puis les rues (chaussées, ruelles, escaliers).
## Rectangle englobant (mis en cache) : on ne dessine que ce qui est dans la vue.
var _boxes := {}
var _areas: Array[Dictionary] = []
## Bâtiments par case de 64 m.
var _blocks := {}
const COUNTRY := Color("#b7bb7c")
## Teintes de la carte (étape 33) : parchemin, rues claires, mer profonde.
const LAND := Color("#c9ad80")
const STREET := Color("#ecd9b4")
const LANE := Color("#dcc395")
const SEA := Color("#3d7f8e")
const CROP_COLORS := {"crop_vine": Color("#9da358"), "crop_lavender": Color("#9a86c4"), "crop_wheat": Color("#dcbb62"), "crop_sunflower": Color("#e3c04a"),
	"crop_plough": Color("#a67f5a"), "crop_stubble": Color("#dfca8c"), "crop_meadow": Color("#98b765"), "crop_olive": Color("#a9b07c"),
	"crop_fruit": Color("#96b468"), "crop_salad": Color("#8fae62"), "crop_veg": Color("#8aa65e"), "farmyard": Color("#d9c9a6"), "forecourt": Color("#cfc6b8"), "gravel": Color("#e2d6ba")}


func _box(key: Variant, pts: PackedVector2Array) -> Rect2:
	if not _boxes.has(key):
		var r := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			r = r.expand(q)
		_boxes[key] = r.grow(8.0)
	return _boxes[key]


func _draw_curved(view: Rect2) -> void:
	var terrain: Terrain = zone.get("terrain", null)
	var net: StreetNet = zone.get("net", null)
	if terrain == null or net == null or not terrain.active():
		return
	if _areas.is_empty():
		for l: Dictionary in zone.get("landuse", []):
			var pts := PackedVector2Array()
			for p in l.poly:
				pts.append(Vector2(p[0], p[1]))
			_areas.append({"def": l, "pts": pts, "box": _box("l%d" % _areas.size(), pts)})
	for area: Dictionary in _areas:
		if not (area.box as Rect2).intersects(view):
			continue
		var l: Dictionary = area.def
		var pts: PackedVector2Array = area.pts
		if String(l.kind) == "burnt":
			continue
		var col: Color = {"plaza": C.PLAZA, "sand": C.SAND, "yard": Color("#d9d3e3"), "grass": C.GRASS, "boardwalk": C.WOOD,
			"court": Color(l.get("color", C.COURT.to_html()))}.get(String(l.kind), CROP_COLORS.get(String(l.kind), C.STONE))
		draw_colored_polygon(_poly(pts), col)
	for w in terrain.waters:
		draw_colored_polygon(_poly(w.poly), SEA)
	var k := _scale()
	for road in [false, true]:
		for st in net.streets:
			if StreetNet.is_road(st) != road or not _box(st.id, st.points).intersects(view):
				continue
			if st.kind == "rail":
				# La voie ferrée : un trait sombre, des traverses claires.
				var line := _poly(st.points)
				draw_polyline(line, Color("#5d5148"), maxf(2.6 * k, 2.2), true)
				for i in range(3, line.size() - 1, 6):
					var across := (line[i + 1] - line[i]).normalized().orthogonal() * maxf(2.4 * k, 2.0)
					draw_line(line[i] - across, line[i] + across, Color("#f1e6cd"), maxf(0.9 * k, 0.9), true)
				continue
			if st.kind == "circuit":
				draw_polyline(_poly(st.points), Color("#6d6470"), maxf(float(st.width) * k, 2.2), true)
				continue
			var col := STREET if road else (Color("#bfa27a") if st.kind == "stairs" else LANE)
			draw_polyline(_poly(st.points), col, maxf(float(st.width) * k, 1.6 if road else 0.8), true)


func _house(b: Dictionary) -> Color:
	return Color("#a5694a").lerp(Color(b.color), 0.28)


func _rect(x: float, y: float, w: float, h: float) -> Rect2:
	var a := _to_map(Vector2(x, y))
	return Rect2(a, Vector2(w, h) * _scale())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	# Sols : la chaussée partout, puis les trottoirs, la place, l'eau.
	for d in ZoneWorld.districts_of(zone):
		if d.get("inset", false):
			continue
		draw_rect(_rect(d.x, d.y, d.w, d.h), COUNTRY if d.get("rural", false) else LAND if int(d.get("format", 1)) == 2 else STREET)
	# Le fond tourne avec la vue : le canevas pivote autour du centre (le joueur).
	var yaw := _yaw()
	draw_set_transform(size / 2.0 - (size / 2.0).rotated(yaw), yaw, Vector2.ONE)
	var view := Rect2(_to_world(Vector2.ZERO), size / _scale()).grow(12.0 + span * 0.22)
	_draw_curved(view)
	for g in zone.ground:
		var col: Color = C.SIDEWALK
		match g.kind:
			"water": col = SEA
			"plaza": col = C.PLAZA
			"sand": col = C.SAND
			"grass": col = C.GRASS
			"court": col = Color(g.get("color", C.COURT))
			"boardwalk": col = C.WOOD
		draw_rect(_rect(g.x, g.y, g.w, g.h), col)
	if _blocks.is_empty():
		for b: Dictionary in zone.buildings:
			var key := Vector2i(floori(float(b.x) / 64.0), floori(float(b.y) / 64.0))
			if not _blocks.has(key):
				_blocks[key] = []
			_blocks[key].append(b)
	var near := []
	for bx in range(floori(view.position.x / 64.0), floori(view.end.x / 64.0) + 1):
		for by in range(floori(view.position.y / 64.0), floori(view.end.y / 64.0) + 1):
			near.append_array(_blocks.get(Vector2i(bx, by), []))
	for b: Dictionary in near:
		if not view.has_point(Vector2(b.x, b.y)):
			continue
		if b.has("rot"):
			draw_colored_polygon(_poly(CityGen.building_poly(b)), _house(b))
		else:
			draw_rect(_rect(b.x, b.y, b.w, b.h), _house(b))
	for it in zone.interiors:
		draw_rect(_rect(it.x, it.y, it.w, it.h), Color(it.roof_color))
	var g2: Dictionary = zone.get("chop_shop", {})
	if not g2.is_empty():
		draw_rect(_rect(g2.x, g2.y, g2.w, g2.h), Color("#d9cbe0"))
	# Chemin du GPS : un trait violet par les rues jusqu'au but.
	var route: PackedVector2Array = state.get("route", PackedVector2Array())
	if route.size() >= 2:
		var line := _poly(route)
		draw_polyline(line, Color.WHITE, 6.0 if big else 4.5, true)
		draw_polyline(line, Color("#b8452f"), 3.5 if big else 2.6, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# De loin, on garde l'essentiel : ni arrêts de bus ni bateaux, et le nom des quartiers.
	var afar := big and span > 1100.0
	for p in state.get("places", []):
		if not (afar and p.letter == "7"):
			_badge(_pt(p.pos), p.letter, p.color, 7.5)
	if big and span > 600.0:
		var taken: Array[Rect2] = []
		var fs := 17 if span < 1600.0 else 14
		for d: Dictionary in ZoneWorld.districts_of(zone):
			var text := String(d.get("name", ""))
			var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tp := _pt(Vector2(d.x + d.w / 2.0, d.y + d.h * 0.5)) - Vector2(tw / 2.0, -5.0)
			# Deux noms qui se touchent : le second descend d'une ligne.
			var room := Rect2(tp - Vector2(4, fs), Vector2(tw + 8, fs + 4))
			while taken.any(func(r: Rect2): return r.intersects(room)):
				room.position.y += 4.0
				tp.y += 4.0
			taken.append(room)
			draw_string_outline(_font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(C.INK, 0.8))
			draw_string(_font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fff4dc"))
	for p: Vector2 in state.get("boats", []) if not afar else []:
		_badge(_pt(p), "⚓", Color("#cfe6ef"), 6.5)
	for p: Vector2 in state.get("contacts", []):
		_badge(_pt(p), "!", Color("#ffcf5a"), 7.5 + sin(_t * 5.0) * 1.0)
	# Caméras de rue, tout près (étape 41) : un œil, et où il regarde ; rouge s'il voit le joueur.
	for c: Array in state.get("cams", []) if not afar else []:
		var eye := _pt(c[0])
		var way := (_pt((c[0] as Vector2) + Vector2.from_angle(c[1])) - eye).normalized()
		var tint := Color("#e8493a") if c[2] else Color("#f0c34e")
		draw_colored_polygon(PackedVector2Array([eye, eye + way.rotated(-0.5) * 17.0, eye + way.rotated(0.5) * 17.0]), Color(tint, 0.35))
		draw_circle(eye, 3.6, Color(C.INK, 0.9))
		draw_circle(eye, 2.2, tint)
	for r: Vector2 in state.get("rescue", []):
		draw_circle(_pt(r), 5.4, Color(C.INK, 0.8))
		draw_circle(_pt(r), 4.0, Color("#5aa7e8") if int(_t * 4.0) % 2 == 0 else Color("#e8574a"))
	# Le fourgon blindé, quand on connaît sa tournée ; les distributeurs du coin.
	for r: Vector2 in state.get("convoy", []):
		_badge(_pt(r), "€", Color("#c9d5a0"), 7.5 + sin(_t * 4.0) * 0.8)
	for r: Vector2 in state.get("atms", []) if not afar else []:
		var c := _pt(r)
		draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color(C.INK, 0.9))
		draw_rect(Rect2(c - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), Color("#5fb58a"))
		draw_rect(Rect2(c - Vector2(2.2, 2.0), Vector2(4.4, 1.8)), Color("#dff3e6"))
	for r: Vector2 in state.get("villas", []):
		# Une petite maison sous la lune.
		var c := _pt(r)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-7.5, 0.5), c + Vector2(0, -7.5), c + Vector2(7.5, 0.5), c + Vector2(5.5, 0.5), c + Vector2(5.5, 6.5), c + Vector2(-5.5, 6.5), c + Vector2(-5.5, 0.5)]), Color(C.INK, 0.9))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4.8, -0.6), c + Vector2(0, -5.6), c + Vector2(4.8, -0.6), c + Vector2(4.0, 5.0), c + Vector2(-4.0, 5.0)]), Color("#d9b4e6"))
		draw_rect(Rect2(c + Vector2(-1.2, 1.4), Vector2(2.4, 3.6)), Color(C.INK, 0.85))
	for m: Array in state.get("sights", []):
		_sight(_pt(m[0]), m[1])
	# Une rencontre qui attend (étape 41).
	if state.get("ask", Vector2.INF) != Vector2.INF:
		_badge(_pt(state.ask), "?", Color("#a9dcc3"), 7.5 + sin(_t * 5.0) * 1.0)
	for m: Dictionary in state.get("races", []):
		_flag(_pt(m.pos), Color(String(m.color)))
	for r: Array in state.get("rivals", []):
		draw_circle(_pt(r[0]), 5.0, Color(C.INK, 0.8))
		draw_circle(_pt(r[0]), 3.6, r[1])
	for m: Dictionary in state.get("strangers", []):
		_badge(_pt(m.pos), "✦", Color(String(m.get("color", "#f0b9a0"))), 7.5)
	var blink := int(_t * 4.0) % 2 == 0
	for p: Vector2 in state.get("units", []):
		var c := _pt(p)
		draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color("#d4475a") if blink else Color("#6f86c9"))
	for p: Vector2 in state.get("officers", []):
		draw_circle(_pt(p), 3.2, Color("#3d4a73"))
	# Lot D : hélicoptère (rond bleu avec son cercle de vue) et herses (trait jaune).
	var heli: Vector2 = state.get("heli", Vector2.INF)
	if heli != Vector2.INF:
		var hc := _pt(heli)
		draw_arc(hc, 32.0 * _scale(), 0, TAU, 32, Color(0.45, 0.6, 1.0, 0.55), 1.5)
		draw_circle(hc, 5.0, Color("#2f55a8"))
		draw_circle(hc, 2.0, Color("#d4475a") if blink else Color.WHITE)
	for sp: Array in state.get("spikes", []):
		draw_line(_pt(sp[0]), _pt(sp[1]), Color("#f2c230"), 3.0)

	# But du boulot : un rond qui pulse, ou une flèche au bord s'il est hors de la carte.
	var target: Vector2 = state.get("target", Vector2.INF)
	if target != Vector2.INF:
		var c := _pt(target)
		var inner := Rect2(Vector2(10, 10), size - Vector2(20, 20))
		if inner.has_point(c) and (big or c.distance_to(size / 2.0) < size.x / 2.0 - 12.0):
			draw_arc(c, 6.0 + 3.0 * absf(sin(_t * 3.0)), 0, TAU, 24, Color("#ffcf5a"), 3.0, true)
			draw_circle(c, 3.5, Color("#ffcf5a"))
		else:
			var mid := size / 2.0
			var dir := (c - mid).normalized()
			var edge := mid + dir * minf(absf((mid.x - 9) / dir.x) if dir.x != 0 else INF, absf((mid.y - 9) / dir.y) if dir.y != 0 else INF)
			if not big:
				edge = mid + dir * (size.x / 2.0 - 14.0)
			var side := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([edge + dir * 7, edge - dir * 5 + side * 6, edge - dir * 5 - side * 6]), Color("#ffcf5a"))

	# Repère posé sur la carte (GPS).
	var wp: Vector2 = state.get("waypoint", Vector2.INF)
	if wp != Vector2.INF:
		var c := _pt(wp)
		draw_line(c, c + Vector2(0, -14), C.INK, 2.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(11, -10), c + Vector2(0, -6)]), Color("#b8452f"))
		draw_circle(c, 2.5, C.INK)
	# Le joueur : une flèche dans le sens où il regarde (ou roule).
	var me := _pt(state.get("player", _center()))
	var h: float = float(state.get("heading", 0.0)) + yaw
	var f := Vector2(cos(h), sin(h))
	var s := Vector2(-f.y, f.x)
	var pts := PackedVector2Array([me + f * 8, me - f * 5 + s * 5.5, me - f * 2, me - f * 5 - s * 5.5])
	draw_colored_polygon(pts, C.ACCENT)
	pts.append(pts[0])
	draw_polyline(pts, C.WHITE, 1.6, true)
	if state.has("cursor"):
		var cu := _pt(state.cursor)
		draw_arc(cu, 11.0, 0, TAU, 32, C.INK, 2.5, true)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(cu + d * 7.0, cu + d * 16.0, C.INK, 2.0)
	if big:
		return


func _badge(c: Vector2, letter: String, color: Color, r: float, ink := C.INK) -> void:
	draw_circle(c, r + 1.5, Color(C.INK, 0.6))
	draw_circle(c, r, color)
	var fs := int(r * 1.6)
	var w := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(_font, c + Vector2(-w.x / 2.0, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## Un départ de course : un petit drapeau à damier.
func _flag(c: Vector2, tint: Color) -> void:
	draw_line(c + Vector2(-5, 8), c + Vector2(-5, -9), Color(C.INK, 0.9), 2.5)
	draw_rect(Rect2(c + Vector2(-5, -10), Vector2(14, 11)), Color(C.INK, 0.9))
	for i in 3:
		for j in 2:
			if (i + j) % 2 == 0:
				draw_rect(Rect2(c + Vector2(-3.5 + i * 4.0, -8.5 + j * 4.0), Vector2(4, 4)), tint)


## Les grands lieux (étape 41, lot E), chacun son petit signe : jeton du casino, note de la boîte, pompe, train, circuit, eau.
func _sight(c: Vector2, kind: String) -> void:
	draw_circle(c, 8.2, Color(C.INK, 0.9))
	match kind:
		"casino":
			draw_circle(c, 6.6, Color("#c8402f"))
			for k in 6:
				draw_line(c + Vector2.from_angle(k * TAU / 6.0) * 4.2, c + Vector2.from_angle(k * TAU / 6.0) * 6.4, Color("#fff4dc"), 2.0)
			draw_circle(c, 3.0, Color("#fff4dc"))
		"club":
			draw_circle(c, 6.6, Color("#8a4fc4"))
			draw_circle(c + Vector2(-1.6, 2.6), 2.0, Color("#ffe3f4"))
			draw_line(c + Vector2(0.2, 2.6), c + Vector2(0.2, -4.0), Color("#ffe3f4"), 1.5)
			draw_line(c + Vector2(0.2, -4.0), c + Vector2(3.0, -2.2), Color("#ffe3f4"), 1.8)
		"fuel":
			draw_circle(c, 6.6, Color("#e8a02c"))
			draw_rect(Rect2(c + Vector2(-3.2, -4.0), Vector2(4.6, 8.0)), Color("#fff4dc"))
			draw_rect(Rect2(c + Vector2(-2.2, -2.8), Vector2(2.6, 2.2)), Color(C.INK, 0.9))
			draw_polyline(PackedVector2Array([c + Vector2(1.4, 1.0), c + Vector2(3.2, 1.0), c + Vector2(3.2, -2.6), c + Vector2(2.0, -4.0)]), Color("#fff4dc"), 1.3)
		"train":
			draw_circle(c, 6.6, Color("#3f8f86"))
			draw_rect(Rect2(c + Vector2(-3.4, -4.2), Vector2(6.8, 7.0)), Color("#fff4dc"))
			draw_rect(Rect2(c + Vector2(-2.4, -3.2), Vector2(4.8, 2.6)), Color(C.INK, 0.9))
			draw_line(c + Vector2(-2.2, 3.0), c + Vector2(-3.6, 5.0), Color("#fff4dc"), 1.3)
			draw_line(c + Vector2(2.2, 3.0), c + Vector2(3.6, 5.0), Color("#fff4dc"), 1.3)
		"track":
			draw_circle(c, 6.6, Color("#fff4dc"))
			for i in 4:
				for j in 4:
					if (i + j) % 2 == 0:
						draw_rect(Rect2(c + Vector2(-4.4 + i * 2.2, -4.4 + j * 2.2), Vector2(2.2, 2.2)), Color(C.INK, 0.95))
		"cave":
			draw_circle(c, 6.6, Color("#5c5248"))
			draw_circle(c + Vector2(0, 1.4), 3.6, Color(C.INK, 0.95))
			draw_rect(Rect2(c + Vector2(-3.6, 1.4), Vector2(7.2, 3.4)), Color(C.INK, 0.95))
			draw_circle(c + Vector2(0, 1.0), 1.4, Color("#ffd9a0"))
		"cove":
			draw_circle(c, 6.6, Color("#38a7b8"))
			for j in 2:
				draw_arc(c + Vector2(-2.4, -0.8 + j * 3.4), 2.4, PI, TAU, 8, Color("#fff4dc"), 1.5)
				draw_arc(c + Vector2(2.4, -0.8 + j * 3.4), 2.4, PI, TAU, 8, Color("#fff4dc"), 1.5)
