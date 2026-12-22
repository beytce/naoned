extends SceneTree
## Prépare la ville à l'avance (maisons, relief, chemins) et l'enregistre dans data/generated/city.bin.
## Lancer : godot --headless -s tools/bake_city.gd   (à refaire quand un quartier ou la génération change)

func _init() -> void:
	var t := Time.get_ticks_msec()
	var CITY = load("res://data/city.gd")
	var data: Dictionary = CITY.bake_data()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/generated"))
	var f := FileAccess.open_compressed(CITY.BAKED, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(data)
	f.close()
	# La carte de l'eau (profondeur, distance au bord), pour l'affichage de la mer.
	var z: Dictionary = data.map.duplicate()
	z.terrain = Terrain.from_data(data.terrain)
	ResourceSaver.save(ImageTexture.create_from_image(SeaMap.bake(z)), SeaMap.FILE, ResourceSaver.FLAG_COMPRESS)
	print("Ville préparée en %d ms : %d bâtiments, %d objets → %s" % [Time.get_ticks_msec() - t,
		data.map.buildings.size(), data.map.props.size(), CITY.BAKED])
	quit()
