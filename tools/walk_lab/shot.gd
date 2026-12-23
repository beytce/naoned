extends SceneTree
## Photo de la page d'essai : … -s tools/walk_lab/shot.gd -- <sortie.png>
func _initialize() -> void:
	root.add_child((load("res://tools/walk_lab/walk_lab.tscn") as PackedScene).instantiate())
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
