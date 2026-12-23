class_name GroundTouch
extends MultiMeshInstance3D
## Ce que les pas font au sol (étape 40, morceau 4), autour du joueur seulement : empreintes dans le sable, la terre et
## sur le sol mouillé, pas humides et flaque quand on sort de l'eau, herbe qui s'écarte sous les pieds et les roues puis
## se redresse. Affichage seulement ; coupé en qualité basse. Durées : data/gestures.gd.

const DATA := preload("res://data/gestures.gd")
const MAX := 420
## Longueur d'un pas (m), demi-écart des pieds, au-delà de quoi on ne regarde plus les autres.
const STEP := 0.68
const APART := 0.13
const NEAR := 26.0
## Teintes : ce par quoi le sol est multiplié, puis la force de la trace.
const SOFT := {"sand": Color(0.62, 0.52, 0.42, 0.85), "field": Color(0.5, 0.44, 0.4, 0.8), "dirt": Color(0.6, 0.53, 0.47, 0.7)}
const WET := Color(0.5, 0.52, 0.56, 0.85)
## Creux dans l'herbe envoyés au décor (x, z, rayon, force).
const TREADS := 6

var world: ZoneWorld
var materials: Array[ShaderMaterial] = []
var on := true
var _now := 0.0
var _next := 0
var _count := 0
var _wet := 0.0
var _last := {}
var _sides := {}
var _trail: Array[Dictionary] = []
var _sent := -1
var _turn := 0
## Les voisins qui écartent l'herbe : choisis quelques fois par seconde, suivis à chaque image.
var _close: Array = []
var _look_t := 0.0
var _mat := ShaderMaterial.new()


func _init(w: ZoneWorld) -> void:
	world = w
	name = "Empreintes"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	_mat.shader = preload("res://scripts/render/footprint.gdshader")
	_mat.render_priority = -1
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm


## Il sort de l'eau : une flaque sous lui, et des semelles mouillées un moment.
func soak(seconds: float) -> void:
	_wet = seconds


func puddle(at: Vector2) -> void:
	_put(at, randf() * TAU, Vector2(1.5, 1.2), WET, DATA.PRINT_LIFE[1], 1.0)


func update(delta: float, player: Player, npcs: Array, vehicles: Array, rain_wet: float, quality: int) -> void:
	_now += delta
	_wet = maxf(0.0, _wet - delta)
	on = quality > 0
	visible = on
	_mat.set_shader_parameter("now", _now)
	if on:
		if player.vehicle == null and player.air <= 0.0 and not player.jumping and not player.swimming and not player.climbing and player.alive:
			_walked(player, player.pos2, player.vel2, rain_wet, _wet / DATA.WET_FEET)
		# Un passant sur quatre à chaque image : un pas dure bien plus longtemps que ça.
		_turn = (_turn + 1) % 4
		for i in range(_turn, npcs.size(), 4):
			var n: Npc = npcs[i]
			if n.seen and n.alive and n.vel2.length_squared() > 0.3 and n.pos2.distance_squared_to(player.pos2) < NEAR * NEAR:
				_walked(n, n.pos2, n.vel2, rain_wet, 0.0)
	_part(delta, player, npcs, vehicles)


func _walked(who: Node, at: Vector2, vel: Vector2, rain_wet: float, soaked: float) -> void:
	var key := who.get_instance_id()
	var was: Vector2 = _last.get(key, Vector2.INF)
	var gone := at.distance_to(was)
	if gone < STEP:
		return
	_last[key] = at
	if gone > STEP * 3.0 or vel.length() < 0.4:
		return
	var way := vel.normalized()
	var s: float = -float(_sides.get(key, 1.0))
	_sides[key] = s
	var foot := at + way.orthogonal() * APART * s
	var on_what := world.surface_at(foot)
	var tint := Color(0, 0, 0, 0)
	var life: float = lerpf(DATA.PRINT_LIFE[0], DATA.PRINT_LIFE[1], randf())
	if soaked > 0.05:
		tint = WET
		tint.a *= 0.35 + 0.65 * soaked
	elif SOFT.has(on_what):
		tint = SOFT[on_what]
	elif rain_wet > 0.3 and on_what in ["asphalt", "stone", "wood"]:
		# Sol mouillé : la semelle chasse l'eau, la trace est plus claire et s'en va vite.
		tint = Color(1.22, 1.23, 1.25, 0.6 * rain_wet)
		life *= 0.4
	if tint.a > 0.02:
		_put(foot, vel.angle(), Vector2(0.46, 0.27), tint, life, 0.0)
	if _last.size() > 160:
		_last.clear()
		_sides.clear()


func _put(at: Vector2, yaw: float, size: Vector2, tint: Color, life: float, shape: float) -> void:
	if not on:
		return
	var up := Vector3.UP
	if world.is_curved(at):
		var sl := world.terrain.slope(at)
		up = Vector3(-sl.x, 1.0, -sl.y).normalized()
	var x := Vector3(cos(yaw), 0, sin(yaw))
	x = (x - up * x.dot(up)).normalized()
	var b := Basis(x, up, x.cross(up)).scaled_local(Vector3(size.x, 1.0, size.y))
	multimesh.set_instance_transform(_next, Transform3D(b, Vector3(at.x, world.feet_at(at) + 0.03, at.y)))
	multimesh.set_instance_color(_next, tint)
	multimesh.set_instance_custom_data(_next, Color(_now, life, shape, 0.0))
	_next = (_next + 1) % MAX
	_count = mini(_count + 1, MAX)
	multimesh.visible_instance_count = _count


## L'herbe s'écarte autour de ceux qui passent.
func _part(delta: float, player: Player, npcs: Array, vehicles: Array) -> void:
	var list: Array = []
	if on:
		for t in _trail.duplicate():
			t.age += delta
			if t.age >= DATA.GRASS_BACK:
				_trail.erase(t)
		if player.vehicle == null and not player.swimming and player.hop < 0.35 and player.air <= 0.0:
			list.append(Vector4(player.glide.pos.x, player.glide.pos.y, 0.8, 1.0))
			if _trail.is_empty() or (_trail[-1].at as Vector2).distance_to(player.pos2) > 0.6:
				_trail.append({"at": player.pos2, "age": 0.0})
				if _trail.size() > 3:
					_trail.pop_front()
		for t in _trail:
			list.append(Vector4(t.at.x, t.at.y, 0.7, pow(1.0 - float(t.age) / DATA.GRASS_BACK, 1.5) * 0.9))
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = 0.12
			_neighbours(player, npcs, vehicles)
		for o: Array in _close:
			if list.size() >= TREADS:
				break
			if not is_instance_valid(o[1]):
				continue
			if o[1] is Npc:
				list.append(Vector4(o[1].glide.pos.x, o[1].glide.pos.y, 0.7, 0.9))
			else:
				var v: Vehicle = o[1]
				var c: Vector2 = v.glide.pos + v.forward * float(v.spec.length) * float(o[2])
				list.append(Vector4(c.x, c.y, float(v.spec.width) * 0.5 + 0.55, 1.0))
	if list.is_empty() and _sent == 0:
		return
	_sent = list.size()
	var out := PackedVector4Array()
	for k in TREADS:
		out.append(list[k] if k < list.size() else Vector4.ZERO)
	for m in materials:
		m.set_shader_parameter("treads", out)
		m.set_shader_parameter("tread_count", mini(list.size(), TREADS))


## Les plus proches d'abord : [distance au carré, qui, où sur sa longueur].
func _neighbours(player: Player, npcs: Array, vehicles: Array) -> void:
	_close.clear()
	var here := player.pos2
	for v: Vehicle in vehicles:
		if v.seen:
			var d := v.pos2.distance_squared_to(here)
			if d < 625.0 and not v is Boat:
				for k: float in ([0.0] if v.two_wheels else [0.3, -0.3]):
					_close.append([d, v, k])
	for n: Npc in npcs:
		if n.seen and n.alive:
			var d := n.pos2.distance_squared_to(here)
			if d < 200.0:
				_close.append([d, n, 0.0])
	_close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_close.resize(mini(_close.size(), TREADS))
