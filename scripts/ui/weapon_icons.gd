class_name WeaponIcons
extends Node
## Vignettes des armes : chaque modèle photographié une seule fois sur fond transparent (étape 35).
## Servent au bandeau de choix et à la pastille de l'arme en main.

const SIZE := 192
const ORDER: Array = preload("res://data/weapons.gd").ORDER

static var textures := {}
var _left: Array[SubViewport] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in ORDER:
		if not textures.has(id):
			_shoot(id)


func _shoot(id: String) -> void:
	var v := SubViewport.new()
	v.size = Vector2i(SIZE, SIZE)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff4e4")
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.25
	v.add_child(sun)
	var m := CharacterModel.icon(id)
	v.add_child(m)
	# Cadrage : le modèle tourné en biais, entier dans l'image.
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		box = mi.get_aabb() if first else box.merge(mi.get_aabb())
		first = false
	m.position = -box.get_center()
	var hold := Node3D.new()
	m.reparent(hold, false)
	v.add_child(hold)
	hold.rotation_degrees = Vector3(18, -28, 32) if id != "fists" else Vector3(10, -50, 60)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(0.05, box.size.length() * 0.92)
	cam.position = Vector3(0, 0, 5)
	v.add_child(cam)
	textures[id] = v.get_texture()


## Taille du texte sous une vignette : munitions, ou rien.
## mags : ce qu'il y a dans l'arme en main ; on lit alors « 7 / 24 » (dedans / le reste).
static func count(id: String, ammo: Dictionary, mags := {}) -> String:
	if mags.has(id):
		return "%d / %d" % [int(mags[id]), maxi(0, int(ammo.get(id, 0)) - int(mags[id]))]
	var w: Dictionary = preload("res://data/weapons.gd").WEAPONS[id]
	return str(int(ammo.get(id, 0))) if Combat.uses_ammo(w) else ""
