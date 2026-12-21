extends Control
## Écran de chargement (étape 20) : le nom de la ville, une astuce, une petite figurine qui sautille.
## La ville se construit d'un bloc (une ou deux secondes) : on affiche d'abord cet écran, puis on
## charge le jeu pendant qu'il reste à l'image.

const C := preload("res://scripts/render/palette.gd")
const TITLE := preload("res://scripts/ui/title_screen.gd")
const MAIN := "res://scenes/main.tscn"

var _frames := 0
var _dot: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var s := Vector2(get_tree().root.size)
	get_tree().root.content_scale_factor = clampf(minf(s.x, s.y) / 560.0, 1.0, 4.0)
	var bg := ColorRect.new()
	bg.color = Color("#fee6de")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)
	var logo := Label.new()
	logo.text = "Port-Mirabelle"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 50)
	logo.add_theme_color_override("font_color", Color.WHITE)
	logo.add_theme_color_override("font_outline_color", C.ACCENT)
	logo.add_theme_constant_override("outline_size", 14)
	col.add_child(logo)
	_dot = Control.new()
	_dot.custom_minimum_size = Vector2(60, 40)
	_dot.draw.connect(func():
		for i in 3:
			var y := -absf(sin(Time.get_ticks_msec() / 220.0 - i * 0.7)) * 10.0
			_dot.draw_circle(Vector2(12 + i * 18, 26 + y), 6.0, [C.ACCENT, C.TEAL, Color("#f2c14e")][i]))
	col.add_child(_dot)
	var tip := Label.new()
	tip.text = "Astuce : " + TITLE.TIPS[randi() % TITLE.TIPS.size()]
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 460
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 16)
	tip.add_theme_color_override("font_color", C.INK)
	col.add_child(tip)
	var load := Label.new()
	load.text = "La ville se construit…"
	load.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load.add_theme_font_size_override("font_size", 13)
	load.add_theme_color_override("font_color", Color(C.INK, 0.6))
	col.add_child(load)
	ResourceLoader.load_threaded_request(MAIN)


func _process(_delta: float) -> void:
	_frames += 1
	_dot.queue_redraw()
	# Quelques images pour que l'écran s'affiche, puis le jeu (les scripts se chargent en fond).
	if _frames < 4:
		return
	if ResourceLoader.load_threaded_get_status(MAIN) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var scene := ResourceLoader.load_threaded_get(MAIN) as PackedScene
	set_process(false)
	get_tree().change_scene_to_packed(scene)
