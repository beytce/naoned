class_name NightLights
extends Node3D
## Lanternes, vitrines et abribus qui éclairent vraiment (étape 33, rendu moderne) : une réserve de
## lumières placée sur les points lumineux les plus proches du joueur, qui s'allument et s'éteignent en
## fondu. Les points viennent du décor (WorldBuilder.lamps, par carreau) ; rien n'est décidé ici.

## Couleur, force, portée (m) de chaque sorte de lumière.
const KINDS := {
	"lamp": [Color("#ffab55"), 3.4, 11.0],
	"wall": [Color("#ff9d45"), 1.5, 5.5],
	"shop": [Color("#ffb868"), 1.9, 7.5],
	"bulbs": [Color("#ffb45e"), 1.5, 7.0],
	"quay": [Color("#ffb055"), 3.0, 10.0],
	"hangar": [Color("#ffc27a"), 6.0, 16.0],
	"mast": [Color("#ffd9a0"), 5.0, 22.0],
	"shelter": [Color("#ffd9a0"), 1.3, 5.5],
}
const REACH := 62.0

var _pool: Array[OmniLight3D] = []
## Point éclairé par chaque lumière de la réserve ([position, sorte], vide : libre).
var _spot: Array = []
var _level: PackedFloat32Array
var _wait := 0.0


func _init() -> void:
	name = "Lanternes"


## Nombre de lumières à la fois (selon la qualité) ; 0 : on s'en passe.
func set_count(n: int) -> void:
	while _pool.size() > n:
		(_pool.pop_back() as OmniLight3D).queue_free()
	while _pool.size() < n:
		var o := OmniLight3D.new()
		o.shadow_enabled = false
		o.omni_attenuation = 1.35
		o.light_specular = 0.25
		o.visible = false
		add_child(o)
		_pool.append(o)
	_spot.resize(n)
	_level.resize(n)
	for i in n:
		if _spot[i] == null:
			_spot[i] = []
	_wait = 0.0


## lamps : Array de tableaux [[position, sorte], …] (un par carreau construit).
func update(focus: Vector3, lit: float, lamps: Array, delta: float) -> void:
	if _pool.is_empty():
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		_choose(focus, lamps if lit > 0.01 else [])
	for i in _pool.size():
		var o := _pool[i]
		var s: Array = _spot[i]
		var want := 0.0
		if not s.is_empty() and not s[2]:
			# Celles du bord s'effacent en douceur.
			want = 1.0 - smoothstep(REACH * 0.7, REACH, (s[0] as Vector3).distance_to(focus))
		_level[i] = move_toward(_level[i], want, delta * 2.5)
		if _level[i] <= 0.0 and not s.is_empty() and s[2]:
			_spot[i] = []
		var e := _level[i] * lit
		o.visible = e > 0.004
		if o.visible:
			o.light_energy = e * float(KINDS[_spot[i][1]][1])


func _choose(focus: Vector3, lamps: Array) -> void:
	var near := []
	for list: Array in lamps:
		for l: Array in list:
			var d := (l[0] as Vector3).distance_to(focus)
			if d < REACH:
				near.append([d, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	near.resize(mini(near.size(), _pool.size()))
	var keep := {}
	for e: Array in near:
		keep[e[1][0]] = e[1]
	# Les lumières déjà bien placées restent ; les autres s'éteignent d'abord (s[2]) puis changent de place.
	for i in _pool.size():
		var s: Array = _spot[i]
		if s.is_empty():
			continue
		if keep.has(s[0]):
			s[2] = false
			keep.erase(s[0])
		else:
			s[2] = true
	for i in _pool.size():
		if keep.is_empty():
			break
		if not (_spot[i] as Array).is_empty():
			continue
		var at: Vector3 = keep.keys()[0]
		var l: Array = keep[at]
		keep.erase(at)
		_spot[i] = [at, l[1], false]
		_level[i] = 0.0
		var k: Array = KINDS[l[1]]
		_pool[i].position = at
		_pool[i].light_color = k[0]
		_pool[i].omni_range = k[2]


## Un réverbère plié ou un store tombé : son point ne s'allume plus.
static func forget(lamps: Array, at: Vector2) -> void:
	for list: Array in lamps:
		for k in range(list.size() - 1, -1, -1):
			var q: Vector3 = list[k][0]
			if String(list[k][1]) == "lamp" and Vector2(q.x, q.z).distance_to(at) < 1.0:
				list.remove_at(k)
