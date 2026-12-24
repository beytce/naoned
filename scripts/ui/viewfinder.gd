class_name Viewfinder
extends CanvasLayer
## Le viseur (étape 41) : on déplace le cadre et on zoome, sous l'angle de toujours, la rue continue de vivre. Clic : un
## éclair, la photo glisse dans le coin et se range dans le dossier « photos » de la sauvegarde. Sert à la photo du couple
## et aux commandes d'Inès ; la note dit si le sujet est bien dedans, bien placé et assez grand.

const C := preload("res://scripts/render/palette.gd")
const DIR := "user://photos"
## Le cadre va jusqu'à tant de mètres du photographe.
const REACH := 24.0
const NEAREST := 13.0
const FARTHEST := 46.0
const KEEP := 40

var g: Node
var is_open := false
var target := {}
var _done := Callable()
var _at := Vector2.ZERO
var _dist := 26.0
var _t := 0.0
var _shot_t := -1.0
var _score := 0.0
var _root: Control
var _frame: Control
var _flash: ColorRect
var _title: Label
var _hint: Label
var _print: Panel
var _photo: TextureRect


func _init(game: Node) -> void:
	g = game
	name = "Viseur"
	layer = 3
	visible = false


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	_root.add_child(_frame)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", C.PAPER)
	_title.add_theme_color_override("font_outline_color", Color(C.INK, 0.7))
	_title.add_theme_constant_override("outline_size", 6)
	_root.add_child(_title)
	_hint = _title.duplicate()
	_hint.add_theme_font_size_override("font_size", 15)
	_root.add_child(_hint)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_print = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fbf6ea")
	sb.set_corner_radius_all(4)
	sb.shadow_size = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	_print.add_theme_stylebox_override("panel", sb)
	_print.size = Vector2(246, 196)
	_print.visible = false
	_photo = TextureRect.new()
	_photo.position = Vector2(12, 12)
	_photo.size = Vector2(222, 148)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_print.add_child(_photo)
	_root.add_child(_print)


## t : {subjects: [Npc ou Vector2 ou {at: Vector2, up: m, tall: m}], at: où commencer, title}. done(note 0…1, ou -1 s'il renonce).
func open(t: Dictionary, done: Callable) -> void:
	target = t
	_done = done
	_at = t.get("at", g.player.pos2)
	_dist = float(t.get("dist", 26.0))
	is_open = true
	visible = true
	_t = 0.0
	_shot_t = -1.0
	_print.visible = false
	_title.text = String(t.get("title", ""))
	g.player.acting = true
	g.player.vel2 = Vector2.ZERO
	g.player.model.hands().work = "shoot"
	g.camera.photo_at = _at
	g.camera.photo_dist = _dist
	g.hud.visible = false
	g.sound.play("phone_click", -8.0)


func close(note := -1.0) -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	g.player.acting = false
	g.player.model.hands().work = ""
	g.camera.photo_at = Vector2.INF
	g.hud.visible = true
	var f := _done
	_done = Callable()
	if f.is_valid():
		f.call(note)


## Appelé par le jeu à chaque tour ; vrai tant qu'il tient les commandes.
func step(delta: float) -> bool:
	if not is_open:
		return false
	var p: Player = g.player
	if not p.alive or p.stun_time > 0.0 or p.vehicle or g._busted >= 0:
		close()
		return false
	_t += delta
	p.vel2 = Vector2.ZERO
	var mid := _center()
	p.facing = rotate_toward(p.facing, (_at - p.pos2).angle(), 8.0 * delta)
	if _shot_t >= 0.0:
		_shot_t += delta
		_flash.color.a = clampf(1.0 - _shot_t / 0.22, 0.0, 1.0) * 0.9
		_print.visible = _shot_t > 0.1
		var k := smoothstep(0.1, 0.45, _shot_t)
		var view := get_viewport().get_visible_rect().size
		_print.pivot_offset = _print.size / 2.0
		_print.position = (view / 2.0 - _print.size / 2.0).lerp(view - _print.size - Vector2(40, 60), k)
		_print.scale = Vector2.ONE * lerpf(1.9, 1.0, k)
		_print.rotation = lerpf(0.0, -0.07, k)
		if _shot_t > 1.7:
			close(_score)
		return true
	# Le cadre : stick ou flèches ; il reste autour du photographe.
	var v := Controls.move()
	_at += Vector2(v.x, v.y) * _dist * 0.55 * delta
	_at = p.pos2 + (_at - p.pos2).limit_length(REACH)
	_dist = clampf(_dist * (1.0 + Controls.zoom_axis() * 1.1 * delta), NEAREST, FARTHEST)
	g.camera.photo_at = _at
	g.camera.photo_dist = _dist
	_score = note()
	if _t > 0.25:
		if Controls.just("action") or Controls.just("attack") or Controls.just("jump"):
			_shoot()
		elif Controls.just("roll") or Input.is_action_just_pressed("ui_cancel"):
			close()
			return true
	_frame.queue_redraw()
	return true


func zoom_step(by: float) -> void:
	_dist = clampf(_dist * pow(1.12, by), NEAREST, FARTHEST)


func _box() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var h := view.y * 0.74
	var w := minf(h * 1.5, view.x * 0.9)
	h = w / 1.5
	return Rect2((view - Vector2(w, h)) / 2.0, Vector2(w, h))


func _center() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for s: Variant in target.get("subjects", []):
		var q := _place(s)
		if q[0] != Vector2.INF:
			sum += q[0]
			n += 1
	return sum / n if n > 0 else _at


## [où, hauteur des pieds, taille] d'un sujet.
func _place(s: Variant) -> Array:
	if s is Dictionary:
		return [s.at, float(s.get("up", 0.0)), float(s.get("tall", 1.7))]
	if s is Vector2:
		return [s, 0.0, 1.7]
	if is_instance_valid(s):
		return [s.pos2, 0.0, 1.75]
	return [Vector2.INF, 0.0, 0.0]


## La note : tous dedans (sinon presque rien), assez grands, bien placés, et rien de coupé.
func note() -> float:
	var box := _box()
	var inside := 0
	var all := 0
	var size := 0.0
	var mid := Vector2.ZERO
	for s: Variant in target.get("subjects", []):
		var q := _place(s)
		if q[0] == Vector2.INF:
			continue
		all += 1
		var foot3 := Vector3(q[0].x, g._ground_at(q[0]) + q[1], q[0].y)
		var foot: Vector2 = g.camera.unproject_position(foot3)
		var head: Vector2 = g.camera.unproject_position(foot3 + Vector3(0, q[2], 0))
		if box.has_point(foot) and box.has_point(head):
			inside += 1
		size += foot.distance_to(head) / box.size.y
		mid += (foot + head) / 2.0
	if all == 0:
		return 0.5
	size /= all
	mid = (mid / all - box.get_center()) / box.size
	var frame := 1.0 - clampf(mid.length() / 0.45, 0.0, 1.0)
	var big := clampf(size / float(target.get("want", 0.2)), 0.0, 1.0)
	return clampf(float(inside) / all, 0.0, 1.0) * (0.3 + 0.35 * frame + 0.35 * big) if inside == all else 0.2 * inside / all


func _shoot() -> void:
	_shot_t = 0.0
	g.sound.play("shutter_photo", -4.0)
	Controls.rumble(0.2, 0.3, 0.06)
	_flash.color.a = 0.9
	if DisplayServer.get_name() == "headless":
		return
	# L'image d'avant l'éclair, sans l'interface : on cache le viseur le temps d'une image.
	_root.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_root.visible = true
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	var scale := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var box := _box()
	var cut := img.get_region(Rect2i(Vector2i(box.position * scale), Vector2i(box.size * scale)))
	cut.resize(960, 640, Image.INTERPOLATE_LANCZOS)
	_photo.texture = ImageTexture.create_from_image(cut)
	_keep(cut)


## Dans l'album (les plus vieilles s'en vont).
func _keep(img: Image) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var names := album()
	while names.size() >= KEEP:
		DirAccess.remove_absolute(DIR + "/" + String(names.pop_front()))
	img.save_jpg("%s/photo_%d.jpg" % [DIR, int(Time.get_unix_time_from_system())], 0.9)


static func album() -> Array:
	var out := Array(DirAccess.get_files_at(DIR)) if DirAccess.dir_exists_absolute(DIR) else []
	out = out.filter(func(f: String) -> bool: return f.ends_with(".jpg"))
	out.sort()
	return out


func _draw_frame() -> void:
	var box := _box()
	var view := get_viewport().get_visible_rect().size
	var dark := Color(0.05, 0.04, 0.08, 0.5)
	_frame.draw_rect(Rect2(0, 0, view.x, box.position.y), dark)
	_frame.draw_rect(Rect2(0, box.end.y, view.x, view.y - box.end.y), dark)
	_frame.draw_rect(Rect2(0, box.position.y, box.position.x, box.size.y), dark)
	_frame.draw_rect(Rect2(box.end.x, box.position.y, view.x - box.end.x, box.size.y), dark)
	var good := _score > 0.62
	var ink := Color("#9be08a") if good else C.PAPER
	var l := 42.0
	for c: Array in [[box.position, 1, 1], [Vector2(box.end.x, box.position.y), -1, 1], [box.end, -1, -1], [Vector2(box.position.x, box.end.y), 1, -1]]:
		_frame.draw_line(c[0], c[0] + Vector2(l * c[1], 0), ink, 4.0)
		_frame.draw_line(c[0], c[0] + Vector2(0, l * c[2]), ink, 4.0)
	# Les tiers, à peine visibles.
	for i in [1, 2]:
		var x: float = box.position.x + box.size.x * i / 3.0
		var y: float = box.position.y + box.size.y * i / 3.0
		_frame.draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color(1, 1, 1, 0.12), 1.0)
		_frame.draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color(1, 1, 1, 0.12), 1.0)
	_title.position = box.position + Vector2(6, -34)
	_hint.position = Vector2(box.position.x + 6, box.end.y + 10)
	var pad := Controls.last_device == "gamepad"
	_hint.text = "%s : photo     %s : zoom     %s : ranger" % [Controls.pad("action") if pad else "E", "stick droit" if pad else "molette", Controls.pad("back") if pad else "Échap"]
