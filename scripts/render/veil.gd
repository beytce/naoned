class_name Veil
extends RefCounted
## Rend transparent, en douceur et proprement : d'abord une passe qui ne marque que la profondeur, puis la couleur.
## On ne voit donc que la peau d'un bâtiment, pas ses murs du fond ni ses étages au travers les uns des autres.
## Les deux passes viennent après tout le reste : ce qui est derrière (gens, voitures, eau, ombres) est déjà dessiné.
## Les maisons du décor fusionné ont leur part dans la texture de HouseVeil ; une pièce à part passe par fade().

const DECOR := preload("res://scripts/render/decor.gdshader")
const PLAIN := preload("res://scripts/render/veil.gdshader")
const FIRST := 100
const THEN := 101
const LAST := 102

static var _shaders := {}
static var _skin: ShaderMaterial
## Les matières qui suivent l'heure et la météo (SkyLight) : la copie d'une d'elles les suit aussi.
static var lit: Array[ShaderMaterial] = []


## Une variante du dessin d'un décor : "VEIL" (la couleur) ou "VEIL_DEPTH" (la profondeur seule).
static func _shader(of: Shader, kind: String) -> Shader:
	var key := "%s %s" % [of.resource_path, kind]
	if not _shaders.has(key):
		var sh := Shader.new()
		var code := of.code
		if kind == "VEIL_DEPTH":
			for mode in ["diffuse_lambert_wrap, specular_schlick_ggx;", "blend_mix, cull_back;"]:
				code = code.replace("render_mode " + mode, "render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_always;")
		sh.code = "#define VEIL\n" + ("#define VEIL_DEPTH\n" if kind == "VEIL_DEPTH" else "") + code
		_shaders[key] = sh
	return _shaders[key]


## Les deux passes d'une matière du décor : la première, la couleur à la suite (next_pass).
static func twin(of: ShaderMaterial) -> ShaderMaterial:
	var color := of.duplicate() as ShaderMaterial
	color.shader = _shader(DECOR, "VEIL")
	color.render_priority = THEN
	var depth := ShaderMaterial.new()
	depth.shader = _shader(DECOR, "VEIL_DEPTH")
	# (Le vent et les pas plient les feuilles : les deux passes doivent les plier pareil.)
	for what: String in ["houses", "wind", "treads", "tread_count"]:
		depth.set_shader_parameter(what, of.get_shader_parameter(what))
	depth.render_priority = FIRST
	depth.next_pass = color
	return depth


## La même matière que from (StandardMaterial3D), prête à s'effacer.
static func _plain(from: StandardMaterial3D) -> ShaderMaterial:
	var color := ShaderMaterial.new()
	color.shader = _shader(PLAIN, "VEIL")
	var flat := from.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	color.set_shader_parameter("tone", from.albedo_color if not flat else Color(0, 0, 0, from.albedo_color.a))
	color.set_shader_parameter("painted", 1.0 if from.vertex_color_use_as_albedo else 0.0)
	color.set_shader_parameter("rough", from.roughness)
	color.set_shader_parameter("shine", 0.0 if flat else from.metallic_specular)
	color.set_shader_parameter("edge", from.rim if from.rim_enabled else 0.0)
	if flat or from.emission_enabled:
		color.set_shader_parameter("glow", from.albedo_color if flat else from.emission)
		color.set_shader_parameter("glow_power", 1.0 if flat else from.emission_energy_multiplier)
	if from.albedo_color.a < 0.99:
		# Une vitre : elle ne cache rien de ce qui est derrière elle.
		color.render_priority = LAST
		return color
	color.render_priority = THEN
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = _shader(PLAIN, "VEIL_DEPTH")
		_skin.render_priority = FIRST
	var depth := _skin.duplicate() as ShaderMaterial
	depth.next_pass = color
	return depth


## Toutes les pièces sous node prennent cette opacité (1 : leur matière d'origine). shade : garder leur ombre.
static func fade(node: Node3D, opacity: float, shade := false) -> void:
	var a := 1.0 if opacity > 0.997 else maxf(0.0, opacity)
	if node.get_meta("veil", 1.0) == a and node.get_meta("veil_shade", false) == shade:
		return
	node.set_meta("veil", a)
	node.set_meta("veil_shade", shade)
	if not node.has_meta("veil_kit"):
		node.set_meta("veil_kit", {})
	var kit: Dictionary = node.get_meta("veil_kit")
	_each(node, a, shade, kit)
	for m: Variant in kit.values():
		if m == null:
			continue
		for pass_: ShaderMaterial in [m, m.next_pass]:
			if pass_:
				pass_.set_shader_parameter("veil", a)


static func _copy(from: Material, node: Node) -> ShaderMaterial:
	if from is StandardMaterial3D:
		return _plain(from)
	if not from is ShaderMaterial or not (from as ShaderMaterial).shader.code.contains("uniform sampler2D houses"):
		return null
	var m := twin(from)
	if lit.has(from):
		for k in range(lit.size() - 1, -1, -1):
			if lit[k].has_meta("veil_of") and not is_instance_id_valid(lit[k].get_meta("veil_of")):
				lit.remove_at(k)
		for pass_: ShaderMaterial in [m, m.next_pass]:
			pass_.set_meta("veil_of", node.get_instance_id())
			lit.append(pass_)
	return m


static func _each(node: Node, a: float, shade: bool, kit: Dictionary) -> void:
	if node is Label3D:
		fade_label(node, a)
	elif node is GeometryInstance3D and not node.has_meta("veil_shadow"):
		var g := node as GeometryInstance3D
		if a == 1.0:
			if g.has_meta("veil_from"):
				g.material_override = g.get_meta("veil_from")[0]
				g.remove_meta("veil_from")
		elif not g.has_meta("veil_from"):
			var from := g.material_override
			if from == null and g is MeshInstance3D and g.mesh and g.mesh.get_surface_count() > 0:
				from = g.mesh.surface_get_material(0)
			if from and not kit.has(from):
				kit[from] = _copy(from, node)
			if from and kit[from]:
				g.set_meta("veil_from", [g.material_override])
				g.material_override = kit[from]
		_shadow(g, shade and a < 1.0)
	for c in node.get_children():
		_each(c, a, shade, kit)


## Une pièce transparente ne porte plus d'ombre : son double, invisible, la garde.
static func _shadow(g: GeometryInstance3D, on: bool) -> void:
	var own: MeshInstance3D = g.get_meta("veil_cast") if g.has_meta("veil_cast") else null
	if own == null:
		if not on or not g is MeshInstance3D or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			return
		own = MeshInstance3D.new()
		own.mesh = (g as MeshInstance3D).mesh
		own.material_override = StandardMaterial3D.new()
		own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		own.layers = g.layers
		own.set_meta("veil_shadow", true)
		g.add_child(own)
		g.set_meta("veil_cast", own)
	own.visible = on


## Un nom peint, une enseigne : il passe après le mur qui le porte.
static func fade_label(l: Label3D, a: float) -> void:
	if not l.has_meta("veil_tone"):
		l.set_meta("veil_tone", l.modulate.a)
	l.modulate.a = float(l.get_meta("veil_tone")) * a
	l.render_priority = 0 if a > 0.997 else LAST
	l.outline_render_priority = -1 if a > 0.997 else LAST - 1
	l.visible = a > 0.01
