extends SceneTree
## Relevé de la ville pour view_audit.py : tous les triangles du décor, les sols où l'on marche et les lieux du jeu.
## godot --headless --path . -s tools/preview/view_dump.gd -- dossier part/parts

var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var part := int(String(args[1]).get_slice("/", 0))
	var parts := int(String(args[1]).get_slice("/", 1))
	var w := ZoneWorld.new(load("res://data/city.gd").build())
	var b := WorldBuilder.new(w)
	root.add_child(b.build())
	var keys: Array = b._tiles.keys()
	keys.sort()
	var f := FileAccess.open("%s/tris_%d.bin" % [out, part], FileAccess.WRITE)
	if part == 1:
		_mesh(f, b.root.get_node("Boutiques").mesh, Transform3D())
		_places(w)
	for i in keys.size():
		if i % parts != part - 1:
			continue
		b._start(b._tiles[keys[i]])
		var t: Dictionary = b._current
		while t.step < t.steps.size():
			b._one_step()
		_kit(f, t.kit)
		b._model_tile(t)
		# Bois et cultures : des copies d'un même modèle (tout ce qui est plus haut qu'une personne).
		for mm in t.node.find_children("*", "MultiMeshInstance3D", true, false):
			_copies(f, mm)
		(t.node as Node).free()
		t.node = null
		b._current = {}
		b._late.clear()
	f.close()
	_floor(w, part, parts)
	quit()


func _kit(f: FileAccess, k: MeshKit) -> void:
	if k.is_empty():
		return
	_write(f, k._verts, k._indices, k._uvs, k._houses)


func _mesh(f: FileAccess, m: Mesh, xf: Transform3D) -> void:
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		_write(f, xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_TEX_UV], PackedFloat32Array())


func _copies(f: FileAccess, mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	if mm == null or mm.mesh == null or mm.mesh.get_aabb().size.y < 1.4:
		return
	var a := mm.mesh.surface_get_arrays(0)
	var n := mm.instance_count
	for i in n:
		_write(f, mi.transform * mm.get_instance_transform(i) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_INDEX],
			a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array(), PackedFloat32Array())


func _write(f: FileAccess, v: PackedVector3Array, idx: PackedInt32Array, uv: PackedVector2Array, houses: PackedFloat32Array) -> void:
	if uv.size() != v.size():
		uv.resize(v.size())
	if houses.size() != v.size():
		houses.resize(v.size())
	f.store_32(v.size())
	f.store_32(idx.size())
	f.store_buffer(v.to_byte_array())
	f.store_buffer(uv.to_byte_array())
	f.store_buffer(houses.to_byte_array())
	f.store_buffer(idx.to_byte_array())


## Une case d'un mètre : hauteur du sol, et peut-on s'y tenir ?
func _floor(w: ZoneWorld, part: int, parts: int) -> void:
	var g := FileAccess.open("%s/floor_%d.bin" % [out, part], FileAccess.WRITE)
	var x0 := -432
	var y0 := -1230
	var cols := 1440
	var rows := 1590
	for y in range(y0 + rows * (part - 1) / parts, y0 + rows * part / parts):
		for x in range(x0, x0 + cols):
			var p := Vector2(x + 0.5, y + 0.5)
			g.store_float(w.base_at(p) if w.is_curved(p) or w.terrain.active() else 0.0)
			g.store_float(0.0 if w.blocked(p, 0.36) or w.is_sea(p) else 1.0)
	g.close()


func _places(w: ZoneWorld) -> void:
	var z := w.zone
	var list := []
	var add := func(kind: String, name: String, p: Vector2) -> void: list.append([kind, name, p.x, p.y])
	for it: Dictionary in w.interiors:
		add.call("porte", it.def.id, it.door_outside)
		if it.def.has("heist") and it.def.heist.has("fuse"):
			add.call("boitier", it.def.id, Vector2(it.def.x + it.def.heist.fuse[0], it.def.y + it.def.heist.fuse[1]))
	for c: Dictionary in z.jobs.contacts:
		add.call("contact", c.name, Vector2(c.x, c.y))
	for d: Dictionary in z.jobs.drops:
		add.call("livraison", d.name, Vector2(d.x, d.y))
	for c: Dictionary in z.fences:
		add.call("contact", c.name, Vector2(c.x, c.y))
	for r: Dictionary in z.rentals:
		for s: Dictionary in Rentals.slots(r):
			add.call("location", r.id, Vector2(s.x, s.y))
	for s: Dictionary in z.bus_stops:
		add.call("bus", s.name, Vector2(s.x, s.y))
	for t: Dictionary in z.truffle_oaks:
		add.call("truffe", "", Vector2(t.x, t.y + 1.0))
	for t: Array in z.parking:
		add.call("place", "", Vector2(t[0], t[1]))
	for id: String in z.walk_nodes:
		add.call("chemin", id, Vector2(z.walk_nodes[id][0], z.walk_nodes[id][1]))
	add.call("reveil", "hopital", Vector2(z.hospital.x, z.hospital.y))
	add.call("reveil", "commissariat", Vector2(z.police_station.x, z.police_station.y))
	add.call("garage", "clé", Vector2(z.chop_shop.x + z.chop_shop.w / 2.0, z.chop_shop.y - 3.0))
	FileAccess.open(out + "/places.json", FileAccess.WRITE).store_string(JSON.stringify(list))
