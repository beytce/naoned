class_name SwimSide
extends RefCounted
## Le joueur dans l'eau (étape 35) : profondeur sous lui, remontée sur un quai, éclaboussures, ronds dans
## l'eau et bulles. La nage elle-même (vitesses, souffle, plongée) est dans Player.

const CLIMB_TIME := 0.32
## Il pousse contre un quai pendant ce temps : il se hisse tout seul.
const PUSH_TIME := 0.22
## Hauteur des pieds sous la surface : la tête et les épaules dépassent.
const FLOAT := 1.02
const UNDER := 1.5

var g
var _climb := {}
var _push := 0.0
var _rings := Node3D.new()
var _ring_mat: ShaderMaterial
var _bubble_t := 0.0
var _stroke_t := 0.0


func _init(game) -> void:
	g = game
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.2, 5.2)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = preload("res://scripts/render/ripples.gdshader")
	mi.material_override = _ring_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rings.add_child(mi)
	_rings.visible = false
	g.add_child(_rings)


func wet() -> bool:
	return g.player.swimming or g.player.climbing


## Avant la marche : combien d'eau sous lui ?
func before(delta: float) -> void:
	var p: Player = g.player
	if not _climb.is_empty():
		_climb.t += delta / CLIMB_TIME
		var k := smoothstep(0.0, 1.0, minf(1.0, _climb.t))
		p.pos2 = (_climb.from as Vector2).lerp(_climb.to, k)
		if _climb.t >= 1.0:
			_climb = {}
			p.leave_water()
			g.city_audio.play("step_puddle_0", -8.0)
		return
	p.sea = 0.0 if p.vehicle or p.carried or p.air > 0.0 else maxf(0.0, g.world.sea_depth(p.pos2))
	if p.carrying != "" and p.sea > 0.5:
		# Une caisse dans les bras, on ne va pas plus loin que les genoux.
		p.pos2 = g.harbor_side.last_land if p.pos2.distance_to(g.harbor_side.last_land) < 3.0 else p.pos2
		p.sea = 0.0


## Après la marche : bords de la baie, coques, remontée automatique, bruits d'eau.
func after(delta: float, move: Vector2) -> void:
	var p: Player = g.player
	match p.splash:
		"in":
			_splash(1.0)
			Controls.rumble(0.3, 0.1, 0.12)
		"dive":
			_splash(0.7)
		"rise":
			_splash(0.5)
			if p.breath <= 0.0:
				g.hud.toast("À bout de souffle !", 1.5)
		"out":
			g.city_audio.play("step_puddle_1", -8.0)
	p.splash = ""
	if not p.swimming:
		_push = 0.0
		return
	var at := p.pos2.clamp(Boat.BAY.position, Boat.BAY.end)
	if at != p.pos2:
		g.hud.toast("Au-delà, c'est le grand large. Fais demi-tour.", 2.0)
	if at.x > 480.0 and not g.port.data.is_empty():
		at += g.port.harbor.push_out(at, 0.6)
	if at != p.pos2:
		p.pos2 = at
	# Contre un quai : il se hisse.
	if move.length() > 0.5 and not p.diving and p.alive and p.stun_time <= 0.0 and p.get_slide_collision_count() > 0:
		_push += delta
		if _push > PUSH_TIME:
			_push = 0.0
			climb(g.world.landing(p.pos2, move))
	else:
		_push = 0.0
	if p.speed() > 1.0:
		_stroke_t -= delta
		if _stroke_t <= 0.0:
			_stroke_t = 0.75 if p.speed() < 3.8 else 0.5
			if not p.diving:
				g.city_audio.play("step_puddle_%d" % (randi() % 3), -17.0, randf_range(0.7, 0.85))


func climb(to: Vector2) -> bool:
	if to == Vector2.INF or not _climb.is_empty():
		return false
	var p: Player = g.player
	p.climbing = true
	p.swimming = false
	p.diving = false
	p.facing = (to - p.pos2).angle()
	_climb = {"from": p.pos2, "to": to, "t": 0.0}
	return true


func _splash(force: float) -> void:
	var p: Player = g.player
	g.effects.droplets(p.pos2, Terrain.WATER, force)
	g.city_audio.play("splash", lerpf(-16.0, -7.0, force), randf_range(1.15, 1.3))


## Ce que fait le bouton d'action à la nage ([] : rien).
func context() -> Array:
	if g.player.diving:
		return []
	if g.harbor_side.near_boat():
		return g.harbor_side.context()
	return ["Remonter", "Remonter à terre"] if g.world.landing(g.player.pos2) != Vector2.INF and g.player.sea > 1.2 else []


func action() -> void:
	if g.player.diving or not _climb.is_empty():
		return
	if g.harbor_side.near_boat():
		g.harbor_side.action()
	elif g.player.sea > 1.2:
		climb(g.world.landing(g.player.pos2))


func help(pad: bool) -> String:
	var dive := "remonter" if g.player.diving else "plonger"
	return "%s %s   ·   %s nager vite" % [Controls.pad("jump") if pad else "Espace", dive, Controls.pad("run") if pad else "Maj"]


## Hauteur des pieds affichée : il flotte, ou il descend vers le fond.
func feet(ground: float) -> float:
	var p: Player = g.player
	if p.climbing:
		return lerpf(Terrain.WATER - FLOAT, ground, smoothstep(0.0, 0.8, float(_climb.get("t", 1.0)))) + sin(clampf(float(_climb.get("t", 1.0)), 0.0, 1.0) * PI) * 0.3
	if p.swimming or (p.jumping and p.sea > Player.SWIM_FROM):
		return maxf(ground, Terrain.WATER - (UNDER if p.diving else FLOAT))
	return ground


## L'image : ronds autour de lui, bulles quand il est dessous.
func draw(delta: float) -> void:
	var p: Player = g.player
	var m := p.model
	m.swim = lerpf(m.swim, (2.0 if p.diving else 1.0) if p.swimming else 0.0, 1.0 - exp(-9.0 * delta))
	var on: bool = p.sea > 0.08 and p.vehicle == null and not p.jumping and p.alive
	_rings.visible = on
	if not on:
		return
	var at := p.glide.pos
	_rings.position = Vector3(at.x, Terrain.WATER + 0.07, at.y)
	_ring_mat.set_shader_parameter("speed", p.speed() * (0.35 if p.diving else 1.0))
	_ring_mat.set_shader_parameter("heading", p.vel2.angle() if p.speed() > 0.4 else p.facing)
	_ring_mat.set_shader_parameter("under", 1.0 if p.diving else 0.0)
	_ring_mat.set_shader_parameter("night", g.clock.darkness())
	if p.diving:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble_t = 0.16
			g.effects.bubble_up(at + Vector2.from_angle(randf() * TAU) * 0.35, Terrain.WATER)
