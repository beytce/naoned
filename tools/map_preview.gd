extends SceneTree
## Outil de mise au point : dessine la ville vue de dessus dans une image PNG
## (relief en dégradé, eau, chaussées, maisons, chemins des passants).
## godot --headless -s tools/map_preview.gd -- sortie.png [pixels par mètre] [x y w h]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "map.png"
	var ppm: float = float(args[1]) if args.size() > 1 else 4.0
	var t0 := Time.get_ticks_msec()
	var map: Dictionary = load("res://data/city.gd").MAP
	var world := ZoneWorld.new(map)
	print("Ville prête en %d ms : %d maisons, %d objets, %d points de chemin, %d passages" % [
		Time.get_ticks_msec() - t0, map.buildings.size(), map.props.size(), world.nodes.size(), world.crossings.size()])
	var view := Rect2(-10, -10, 190, 132)
	if args.size() > 5:
		view = Rect2(float(args[2]), float(args[3]), float(args[4]), float(args[5]))
	var w := int(view.size.x * ppm)
	var h := int(view.size.y * ppm)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var terrain := world.terrain
	var net := world.net
	for j in h:
		for i in w:
			var p := view.position + Vector2(i + 0.5, j + 0.5) / ppm
			var hh := terrain.height(p)
			var col := Color("#efe3d0").darkened(0.0)
			if terrain.is_wet(p):
				col = Color("#7cc4e8").darkened(clampf(-hh * 0.12, 0.0, 0.4))
			else:
				# Sol nu : ville (selon le style) ou garrigue ; courbes de niveau tous les mètres.
				var u: Dictionary = map.get("urban", {})
				col = Color("#b8d49a")
				if not u.is_empty():
					var ui := floori((p.x - u.ox) / u.step)
					var uj := floori((p.y - u.oy) / u.step)
					if ui >= 0 and uj >= 0 and ui < u.cols and uj < u.rows and u.kind[uj * u.cols + ui] > 0:
						col = [Color("#b8d49a"), Color("#e9dcc4"), Color("#e6dcc8"), Color("#cfcfcb"), Color("#d2ccc4"), Color("#e8dcb8")][u.kind[uj * u.cols + ui]]
				if fposmod(hh, 1.0) < 0.06:
					col = col.darkened(0.15)
				var n := net.nearest(p, Callable())
				if not n.is_empty() and n.d < float(net.streets[n.street].half):
					var st: Dictionary = net.streets[n.street]
					col = Color("#8d8a9e") if st.kind == "road" else (Color("#d9b48a") if st.kind == "stairs" else Color("#c9b9a6"))
			img.set_pixel(i, j, col)
	for l in map.get("lots", []):
		var pts := PackedVector2Array()
		for q in l.poly:
			pts.append(Vector2(q[0], q[1]))
		_fill_poly(img, pts, view, ppm, {"lawn": Color("#8cc46a"), "tiles": Color("#d99a78"), "veg": Color("#8a6a48"), "gravel": Color("#d8cdb4")}.get(l.kind, Color("#b4b2ac")))
	# Maisons
	for b in map.buildings:
		var poly := CityGen.building_poly(b)
		var col := Color(b.color).darkened(0.25 if b.get("generated", false) else 0.45)
		_fill_poly(img, poly, view, ppm, col)
	for it in map.interiors:
		_fill_poly(img, CityGen.rect_poly(it.x, it.y, it.w, it.h), view, ppm, Color(it.roof_color))
	for wl in map.get("walls", []):
		_line(img, (Vector2(wl.ax, wl.ay) - view.position) * ppm, (Vector2(wl.bx, wl.by) - view.position) * ppm, Color("#2f7d32") if wl.kind == "hedge" else Color("#5a4a3a"))
	# Objets
	for p in map.props:
		var c := (Vector2(p.x, p.y) - view.position) * ppm
		var col := Color("#2e7d32") if p.type in ["tree", "palm"] else (Color("#ffd54f") if p.type == "lamp" else Color("#1e88e5") if p.type == "pool" else Color("#6a1b9a"))
		_dot(img, c, 0.8 if p.has("court") and p.type != "pool" else 1.5, col)
	# Chemins des passants
	for id in world.nodes:
		var a: Vector2 = world.nodes[id].pos
		for l: String in world.nodes[id].links:
			if l < id:
				continue
			var b: Vector2 = world.nodes[l].pos
			var cross := world.crossing_between(id, l) >= 0
			_line(img, (a - view.position) * ppm, (b - view.position) * ppm, Color("#ffffff") if cross else Color("#e91e63"))
	for id in world.nodes:
		_dot(img, (world.nodes[id].pos - view.position) * ppm, 1.2, Color("#c2185b"))
	img.save_png(out)
	print("Image : ", out, " (", w, "×", h, ")")
	quit()


func _fill_poly(img: Image, poly: PackedVector2Array, view: Rect2, ppm: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for p in poly:
		pts.append((p - view.position) * ppm)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	for j in range(maxi(0, int(box.position.y)), mini(img.get_height(), int(box.end.y) + 1)):
		for i in range(maxi(0, int(box.position.x)), mini(img.get_width(), int(box.end.x) + 1)):
			if Geometry2D.is_point_in_polygon(Vector2(i + 0.5, j + 0.5), pts):
				img.set_pixel(i, j, col)


func _dot(img: Image, c: Vector2, r: float, col: Color) -> void:
	for j in range(int(c.y - r), int(c.y + r) + 1):
		for i in range(int(c.x - r), int(c.x + r) + 1):
			if i >= 0 and j >= 0 and i < img.get_width() and j < img.get_height() and Vector2(i, j).distance_to(c) <= r:
				img.set_pixel(i, j, col)


func _line(img: Image, a: Vector2, b: Vector2, col: Color) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
			img.set_pixelv(Vector2i(p), col)
