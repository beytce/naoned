class_name WeaponWheel
extends Control
## Roue des armes : bouton d'arme suivante (L1 / Tab) maintenu, le temps ralentit, on pointe une
## arme avec le stick gauche (ou la souris) et on lâche pour la prendre. Les armes non achetées
## sont grisées. Dessinée en code (cercles et textes), style jouet.

const C := preload("res://scripts/render/palette.gd")
const WEAPONS := preload("res://data/weapons.gd").WEAPONS
const ORDER := preload("res://data/weapons.gd").ORDER
const RADIUS := 215.0

var is_open := false
var owned: Array = []
var ammo := {}
var current := ""
## Arme pointée (id), "" si le stick est au repos.
var hovered := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(weapons: Array, ammo_left: Dictionary, now: String) -> void:
	owned = weapons
	ammo = ammo_left
	current = now
	hovered = now
	is_open = true
	visible = true
	queue_redraw()


## Ferme la roue ; renvoie l'arme choisie ("" = pas de changement).
func close() -> String:
	is_open = false
	visible = false
	return hovered if hovered in owned else ""


## Direction pointée (stick gauche ou souris, x droite, y bas de l'écran).
func point(dir: Vector2) -> void:
	if dir.length() < 0.45:
		return
	var a := dir.angle()
	var best := ""
	var best_d := INF
	for i in ORDER.size():
		var d := absf(angle_difference(a, _slot_angle(i)))
		if d < best_d:
			best_d = d
			best = ORDER[i]
	if best != hovered:
		hovered = best
		queue_redraw()


func _slot_angle(i: int) -> float:
	return -PI / 2.0 + TAU * i / ORDER.size()


func _draw() -> void:
	var c := size / 2.0
	# Anneau léger : la scène (ralentie) reste visible au travers.
	draw_arc(c, RADIUS, 0, TAU, 96, Color(C.PAPER, 0.55), 104.0)
	draw_circle(c, 92.0, Color(C.PAPER, 0.85))
	var font := get_theme_default_font()
	for i in ORDER.size():
		var id: String = ORDER[i]
		var p := c + Vector2.from_angle(_slot_angle(i)) * RADIUS
		var has := id in owned
		var col := C.ACCENT if id == hovered else (Color.WHITE if has else Color(0.82, 0.8, 0.84))
		draw_circle(p + Vector2(0, 4), 50.0, Color(0, 0, 0, 0.18))
		draw_circle(p, 50.0, col)
		draw_arc(p, 50.0, 0, TAU, 40, Color(C.INK, 0.25 if id != current else 0.9), 3.0 if id == current else 1.5)
		var name: String = WEAPONS[id].get("short", WEAPONS[id].name)
		var fg := Color.WHITE if id == hovered else (C.INK if has else Color(C.INK, 0.35))
		var fs := 15
		while fs > 10 and font.get_string_size(name, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x > 84.0:
			fs -= 1
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, p + Vector2(-w / 2.0, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
		var sub := ""
		if not has:
			sub = "%d €" % int(WEAPONS[id].price)
		elif Combat.uses_ammo(WEAPONS[id]):
			sub = "%d %s" % [int(ammo.get(id, 0)), Combat.ammo_unit(WEAPONS[id])]
		if sub != "":
			var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
			draw_string(font, p + Vector2(-sw / 2.0, 18), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(fg, 0.8))
	var label := String(WEAPONS[hovered].name) if hovered != "" else ""
	if hovered != "" and not hovered in owned:
		var note := "à l'armurerie"
		var nw := font.get_string_size(note, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
		draw_string(font, c + Vector2(-nw / 2.0, 30), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(C.INK, 0.6))
	var ls := 20
	while ls > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, ls).x > 170.0:
		ls -= 1
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, ls).x
	draw_string(font, c + Vector2(-lw / 2.0, 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, C.INK)
