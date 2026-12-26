extends SceneTree
## Mesure l'habitacle des véhicules fermés (parois autour de la tête : toit, vitres, pare-brise, lunette) et l'écrit dans
## assets/models/cabins.gd. À relancer après tout changement de tools/blender/vehicles.py, moderns.py ou service.py (un test le vérifie).
## godot --headless --path . -s tools/make_cabins.gd

const RIG := VehicleModel.RIG_DATA.RIG
const VEHICLES := preload("res://data/vehicles.gd")
## Cabine plus basse que le reste de la caisse : [son toit, où elle commence en x] (m).
const CAB := {"pompiers": [2.56, 0.9], "ambulance": [2.16, -9.0], "blinde": [2.21, 0.86]}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var out := "## Parois de l'habitacle, par véhicule fermé : [x, y, z] vers dehors et distance (m, repère de la caisse).\n## Écrit par tools/make_cabins.gd.\nconst CABINS := {\n"
	for style: String in VEHICLES.STYLES:
		var m := VehicleModel.new(Color.WHITE, style)
		root.add_child(m)
		var planes := measure(m)
		if not planes.is_empty():
			out += "\t\"%s\": %s,\n" % [style, planes]
			print("%s : %d parois" % [style, planes.size()])
		m.queue_free()
	var f := FileAccess.open("res://assets/models/cabins.gd", FileAccess.WRITE)
	f.store_string(out + "}\n")
	f.close()
	quit()


static func measure(m: VehicleModel) -> Array:
	var roof := float(m._rig.get("roof", 0.0))
	if roof <= 0.0 or not m._boat.is_empty():
		return []
	var back := -INF
	if CAB.has(m._style):
		roof = CAB[m._style][0]
		back = CAB[m._style][1]
	# Le haut de la caisse, au-dessus de la ceinture : vitres et toit, sans rétroviseurs ni rampe.
	var pts := PackedVector3Array()
	var inv := m.body.global_transform.affine_inverse()
	for mi: MeshInstance3D in m.body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := inv * mi.global_transform
		for si in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var q := t * v
				if q.y > roof - 0.36 and q.y < roof + 0.01 and q.x > back:
					pts.append(q)
	var dirs := [Vector3.UP]
	for up: float in [12.0, 34.0, 56.0, 76.0]:
		for az: float in [0.0, 90.0, 180.0, 270.0]:
			dirs.append(Vector3(cos(deg_to_rad(up)) * cos(deg_to_rad(az)), sin(deg_to_rad(up)), cos(deg_to_rad(up)) * sin(deg_to_rad(az))))
	for az: float in [45.0, 135.0, 225.0, 315.0]:
		dirs.append(Vector3(0.82 * cos(deg_to_rad(az)), 0.57, 0.82 * sin(deg_to_rad(az))).normalized())
	var out := []
	for n: Vector3 in dirs:
		var far := -INF
		for q in pts:
			far = maxf(far, n.dot(q))
		out.append([snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001), snappedf(roof if n == Vector3.UP else far, 0.001)])
	return out
