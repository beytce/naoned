class_name TrailerReel
extends RefCounted
## Prises de vue des bandes-annonces : enregistre le jeu en 1080p, trente images par seconde, et note à quel moment du
## son chaque image correspond. À lancer avec --write-movie : Godot mixe alors le son du jeu image par image, donc calé.
## WIN="scène:de-à,scène:de-à" ne garde que ces images-là (le reste se joue sans être dessiné).

const QUALITY := 0.96
static var log_file: FileAccess
static var folder := ""
static var win := {}
static var rate := 30.0


static func _open(tree: SceneTree, out: String) -> void:
	folder = out
	log_file = FileAccess.open(out + "/son.txt", FileAccess.WRITE)
	win = {}
	for w: String in OS.get_environment("WIN").split(",", false):
		if w.get_slice(":", 0) == out.get_file():
			var r := w.get_slice(":", 1)
			win = {"a": int(r.get_slice("-", 0)), "b": int(r.get_slice("-", 1))}
	rate = 30.0 * maxi(1, int(OS.get_environment("STEP")))
	# Rien ne bride l'image : définition entière, bords lissés.
	var g: Node = tree.get("g")
	g._quality_auto = false
	g._set_quality(2)
	tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_scale = 1.0
	tree.root.msaa_3d = Viewport.MSAA_2X
	# La musique du film se pose au montage : ici, seulement les bruits du jeu.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(Settings.bus("Musique")), true)
	_bare(g.hud)


## De l'interface, on ne garde que ce qui raconte la scène : paroles, étoiles, gestes des casses, tables et danse.
static func _bare(hud: Hud) -> void:
	if hud.has_node("Film"):
		return
	var film := Control.new()
	film.name = "Film"
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(film)
	for c: Control in [hud._bubbles, hud._wanted, hud.hands, hud.table, hud.dance]:
		c.reparent(film, false)
	var attic := Control.new()
	attic.name = "Rangé"
	attic.set_anchors_preset(Control.PRESET_FULL_RECT)
	attic.visible = false
	hud.add_child(attic)
	for c in hud.get_children():
		if c is Control and c != film and c != attic:
			c.reparent(attic, false)


## La scène entière est dans la boîte : le reste peut défiler sans attendre.
static func over(tree: SceneTree) -> bool:
	return not win.is_empty() and int(tree.get("n")) > int(win.b) and folder == String(tree.get("out"))


static func shoot(tree: SceneTree, frames: int) -> void:
	var out: String = tree.get("out")
	if folder != out:
		_open(tree, out)
	var step := maxi(1, int(OS.get_environment("STEP")))
	for i in frames:
		var n: int = tree.get("n")
		if over(tree):
			tree.set("n", n + 1)
			continue
		tree.call("_hold_traffic")
		var on := n % step == 0 and (win.is_empty() or n / step >= int(win.a) / step and n <= int(win.b))
		RenderingServer.render_loop_enabled = on
		await tree.process_frame
		if on:
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, n / step], QUALITY)
			log_file.store_line("%d %f" % [n / step, Engine.get_process_frames() * 30.0 / rate])
			log_file.flush()
		tree.set("n", n + 1)
