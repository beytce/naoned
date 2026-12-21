class_name CharacterCreator
extends CanvasLayer
## Création du personnage au début d'une nouvelle partie : peau, coiffure, cheveux, haut, pantalon,
## chaussures, lunettes, sac, carrure. Le personnage change en direct (preview) ; la caméra le
## regarde de face. « Au hasard » tire une apparence, « C'est parti » lance la partie.

signal preview(look: Dictionary)
signal done(look: Dictionary)

const C := preload("res://scripts/render/palette.gd")
const CLOTHES := preload("res://data/clothes.gd")
const SKINS := [["très claire", "#f6d9c4"], ["claire", "#f1c6a5"], ["dorée", "#dcaa80"], ["mate", "#bf8a62"],
	["brune", "#9a6444"], ["foncée", "#6e4430"]]
const HAIR_STYLES := [["courts", "short"], ["longs", "long"], ["chignon", "bun"]]
const HAIR_COLORS := [["châtains", "#5a3a2a"], ["noirs", "#241e1c"], ["blonds", "#cfb27a"], ["roux", "#a5532e"],
	["bruns", "#4a3326"], ["gris", "#b8b4b0"], ["blancs", "#e8e4de"], ["roses", "#e39aa8"], ["bleus", "#4f7cb8"]]
const BUILDS := [["fine", 0.9], ["moyenne", 1.0], ["costaude", 1.12]]

var is_open := false
var look: Dictionary = {}
var _box: VBoxContainer
var _list: VBoxContainer
var _rows: Array = []
## Aperçu : une petite scène à part (socle, lumière), la figurine y tourne doucement.
var _stage: Node3D
var _figure: CharacterModel
var _spin := 0.0


func _init() -> void:
	name = "Creator"
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 24)
	margin.add_child(split)
	var card := MenuKit.card()
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	split.add_child(card)
	split.add_child(_make_preview())
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_box.custom_minimum_size.x = 400
	card.add_child(_box)


func _make_preview() -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	holder.add_child(vp)
	_stage = Node3D.new()
	vp.add_child(_stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff2e6")
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	sun.light_energy = 0.75
	sun.light_color = Color("#fff0dc")
	sun.shadow_enabled = true
	_stage.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0, 1.6, 8.0)
	_stage.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.95, 0), Vector3.UP)
	cam.current = true
	# Socle rond, comme une figurine de collection.
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.8
	cyl.height = 0.16
	base.mesh = cyl
	base.position.y = -0.08
	base.material_override = MeshKit.mat(Color("#f3e3d3"))
	_stage.add_child(base)
	return holder


func _process(delta: float) -> void:
	if not is_open or _figure == null:
		return
	_spin += delta * 0.6
	_figure.rotation.y = sin(_spin) * 0.6 - PI / 2.0
	_figure.animate(0.0, delta)


func _show(l: Dictionary) -> void:
	if _figure:
		_figure.queue_free()
	_figure = CharacterModel.new(l)
	_stage.add_child(_figure)
	preview.emit(l)


## Ouvre l'écran avec une apparence de départ (celle du joueur).
func open(start: Dictionary) -> void:
	look = start.duplicate(true)
	is_open = true
	visible = true
	_build()
	_show(look)


func close() -> void:
	is_open = false
	visible = false


func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	_rows.clear()
	_box.add_child(MenuKit.title("Ton personnage", 24))
	_box.add_child(MenuKit.note("Il arrive à Port-Mirabelle avec 50 € et un passé qu'il préfère taire."))
	# Les lignes défilent si l'écran est trop petit ; les deux boutons restent en bas.
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	var view := get_viewport().get_visible_rect().size / get_tree().root.content_scale_factor
	_box.add_child(MenuKit.scroll(_list, clampf(view.y - 230.0, 200.0, 520.0)))
	_row("Peau", SKINS, _index(SKINS, look.get("skin", "")), func(v): look.skin = v)
	_row("Cheveux", HAIR_STYLES, _index(HAIR_STYLES, look.get("hair_base", "short")), func(v):
		look.hair_base = v
		# Sans chapeau, la coiffure se voit ; avec, elle revient quand on l'enlève.
		if not look.get("hair_style", "short") in ["cap", "beret", "beanie", "sunhat"]:
			look.hair_style = v)
	_row("Couleur des cheveux", HAIR_COLORS, _index(HAIR_COLORS, look.get("hair", "")), func(v): look.hair = v)
	var top: Dictionary = CLOTHES.section("top")
	var cur_top: Array = CLOTHES.current(look, "top")
	var tops := []
	for i in top.models.size():
		tops.append([top.models[i][1], i])
	_row("Haut", tops, cur_top[0], func(v):
		look = CLOTHES.apply(look, "top", v, CLOTHES.current(look, "top")[1]))
	var colors := []
	for i in top.colors.size():
		colors.append([top.colors[i][0], i])
	_row("Couleur du haut", colors, cur_top[1], func(v):
		look = CLOTHES.apply(look, "top", CLOTHES.current(look, "top")[0], v))
	_section_row("Pantalon", "pants", true)
	_section_row("Chaussures", "shoes", true)
	_section_row("Chapeau", "hat", false)
	_section_row("Lunettes", "glasses", false)
	var bag: Dictionary = CLOTHES.section("bag")
	var bags := []
	for i in bag.models.size():
		bags.append([bag.models[i][1], i])
	_row("Sac", bags, CLOTHES.current(look, "bag")[0], func(v):
		look = CLOTHES.apply(look, "bag", v, maxi(CLOTHES.current(look, "bag")[1], 3)))
	_row("Carrure", BUILDS, _index(BUILDS, look.get("build", 1.0)), func(v): look.build = v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	var rand := MenuKit.button("Au hasard")
	rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand.pressed.connect(_randomize)
	row.add_child(rand)
	_rows.append(rand)
	var go := MenuKit.button("C'est parti !", C.ACCENT, Color.WHITE)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		close()
		done.emit(look))
	row.add_child(go)
	_rows.append(go)
	MenuKit.chain(_rows)
	(_rows[0] as Control).grab_focus.call_deferred()


## Ligne d'un rayon du magasin : modèle (ou couleur seule pour pantalon et chaussures).
func _section_row(label: String, id: String, by_color: bool) -> void:
	var s: Dictionary = CLOTHES.section(id)
	var cur: Array = CLOTHES.current(look, id)
	var values := []
	if by_color:
		for i in s.colors.size():
			values.append([s.colors[i][0], i])
		_row(label, values, cur[1], func(v): look = CLOTHES.apply(look, id, 0, v))
	else:
		for i in s.models.size():
			values.append([s.models[i][1], i])
		_row(label, values, cur[0], func(v): look = CLOTHES.apply(look, id, v, 0))


func _row(label: String, values: Array, index: int, set_value: Callable) -> void:
	var b := MenuKit.picker(label, values, index, func(v):
		set_value.call(v)
		_show(look))
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size", 15)
	_list.add_child(b)
	_rows.append(b)


func _index(list: Array, value) -> int:
	for i in list.size():
		var v = list[i][1]
		if typeof(v) == typeof(value) and v == value:
			return i
		if v is float and (value is float or value is int) and absf(v - float(value)) < 0.02:
			return i
		if v is String and value is String and v.begins_with("#") and value.begins_with("#") \
				and Color(v).is_equal_approx(Color(value)):
			return i
	return 0


func _randomize() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var pick := func(list: Array): return list[r.randi() % list.size()][1]
	look.skin = pick.call(SKINS)
	look.hair_base = pick.call(HAIR_STYLES)
	look.hair_style = look.hair_base
	look.hair = pick.call(HAIR_COLORS)
	look.build = pick.call(BUILDS)
	look = CLOTHES.apply(look, "top", r.randi() % 4, r.randi() % 12)
	look = CLOTHES.apply(look, "pants", 0, r.randi() % 8)
	look = CLOTHES.apply(look, "shoes", 0, r.randi() % 6)
	look = CLOTHES.apply(look, "glasses", 1 if r.randf() < 0.25 else 0, 0)
	look = CLOTHES.apply(look, "bag", r.randi() % 3, r.randi() % 12)
	look = CLOTHES.apply(look, "hat", 0, 0)
	_build()
	_show(look)


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu")):
		# Pas de retour en arrière : on garde l'apparence en cours et on lance la partie.
		get_viewport().set_input_as_handled()
