class_name RideSide
extends RefCounted
## Les deux-roues à moteur et le jet-ski vus du jeu (étape 41) : le casque qu'on enfile en montant et qu'on repose en
## descendant, les cavaliers de la circulation jetés à terre, le petit saut et la roue arrière (bruit, annonce),
## la machine couchée qui glisse dans une gerbe d'étincelles. La conduite est dans BikePhysics et Boat.

const DATA := preload("res://data/gestures.gd")

## Panneaux des jet-skis à louer.
const STANDS := [[-123.6, 240.4], [-364.2, 157.6]]

var g
## Le casque : "" (sur la machine, ou nulle part), "up" (il l'enfile), "worn", "down" (il le repose), "off" (il l'enlève
## et le laisse tomber : sa machine est loin).
var lid := ""
var _k := 0.0
var _bike: Vehicle
var _color := Color.WHITE
var _shell: Node3D
var _alone := 0.0
var _wearer: CharacterModel
var _drop_from := Transform3D.IDENTITY
## Meilleure roue arrière de la partie en cours (m), et étincelles.
var best := 0.0
var _spark_t := 0.0
var _leap_told := -1
var _started: Vehicle


func _init(game) -> void:
	g = game
	for s: Array in STANDS:
		var at := Vector2(s[0], s[1])
		var mi := MeshInstance3D.new()
		mi.mesh = g.streets.mesh("cv_jets_0", {})
		mi.material_override = g._decor.held_material()
		mi.position = Vector3(at.x, g._ground_at(at), at.y)
		mi.visibility_range_end = 130.0
		g.add_child(mi)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(2.4, 3.0, 0.5)
		body.add_child(shape)
		body.position = Vector3(at.x, 0.0, at.y)
		g.add_child(body)


# ————————————————————————— Commandes —————————————————————————

## Le bouton du saut, au guidon : il lève la roue avant (moto) ou quitte la vague (jet-ski). Un appui qui vient d'un
## menu, ou celui qui l'a fait monter en selle, ne compte pas : il faut d'abord relâcher.
var _lift_lock := true


func lift(v: Vehicle) -> bool:
	var down := Input.is_action_pressed("jump") or forced_lift
	if g.gestures.busy():
		_lift_lock = down
		return false
	if _lift_lock:
		_lift_lock = down
		return false
	return down and (v.motorbike or v.spec.get("jet", false))


## Commande d'essai : bouton tenu.
var forced_lift := false


func brakes_rear(v: Vehicle) -> bool:
	# Au clavier, Espace fait sauter : le frein arrière passe sur F.
	if (v.motorbike or v.spec.get("jet", false)) and Controls.last_device == "keyboard":
		return Input.is_action_pressed("driveby")
	return Controls.handbrake()


# ————————————————————————— Un tour de jeu —————————————————————————

func physics(delta: float) -> void:
	for v: Vehicle in g.vehicles:
		if v.thrown > 0.0 and v != g.player.vehicle:
			var force := v.thrown
			v.thrown = 0.0
			if v.two_wheels and not v.driver.is_empty():
				_spill(v, force)
	_spark_t -= delta
	if _spark_t <= 0.0:
		_spark_t = 0.07
		for v: Vehicle in g.vehicles:
			if v.fallen and v.motorbike and v.motion.length() > 2.5 and v.seen:
				g.effects.sparks(v.pos2 - v.forward * 0.3, g._ground_at(v.pos2) - 0.45, 0.25)
	var car: Vehicle = g.player.driven
	if car != _started:
		_started = car
		if car and car.motorbike:
			g.city_audio.play("moto_kick", -9.0, 1.15 if car.style == "libellule" else 1.0)
	if car == null:
		return
	var bike := car.sim as BikePhysics
	if bike:
		if bike.hopped:
			bike.hopped = false
			g.sound.play("roll", -10.0, 0.12)
			Controls.rumble(0.25, 0.1, 0.08)
		if bike.wheelie_done > 0.0:
			var m := bike.wheelie_done
			bike.wheelie_done = 0.0
			if m >= DATA.WHEELIE_TOLD:
				var record := m > best + 1.0 and best > 0.0
				g.hud.toast("Roue arrière : %d m%s" % [int(m), ", ton record !" if record else ""], 1.8)
				if record:
					g.sound.play("buy", -10.0)
			best = maxf(best, m)
	elif car is Boat and car.spec.get("jet", false):
		if car.land_count != _leap_told:
			if _leap_told >= 0 and car.land_force > 1.5:
				var k := clampf(car.land_force / 6.0, 0.2, 1.0)
				g.effects.droplets(car.pos2 + car.forward * 0.6, Terrain.WATER, k)
				g.effects.droplets(car.pos2 - car.forward * 0.8, Terrain.WATER, k * 0.8)
				g.city_audio.play("splash", lerpf(-22.0, -9.0, k), randf_range(1.05, 1.25))
				Controls.rumble(0.2 * k, 0.6 * k, 0.12)
			_leap_told = car.land_count


## Un cavalier de la circulation passe par-dessus le guidon : il tombe, sa machine se couche et glisse.
func _spill(v: Vehicle, force: float) -> void:
	var look := v.driver
	var way := v.motion + v.push
	g.traffic.release(v)
	v.driver = {}
	v.fallen = true
	v.model.has_rack_lid = false
	var side := v.left_side() * (1.0 if randf() < 0.5 else -1.0)
	var at: Vector2 = v.pos2 + side * 0.9
	if g.world.blocked(at, 0.35):
		at = v.pos2 - side * 0.9
	var by: bool = v.blame > 0.0 or (g.player.driven != null and g.player.driven.pos2.distance_to(v.pos2) < 7.0)
	var n: Npc = g.npcs.add_driver(at, look, v.pos2 - way, NpcManager.LINES.knocked, true)
	# Le casque a pris l'essentiel. (Blessé d'abord : c'est l'élan de la chute qui l'emporte, pas celui du coup.)
	g.npcs.hurt(n, force * 1.6, g.player.pos2 if by else v.pos2, true, 0.0, by)
	n.struck = "throw"
	g.npcs.knock_flight(n, way * 0.55 + side * 1.5, clampf(1.5 + force * 0.28, 2.0, 6.0))
	n.timer = maxf(n.timer, 1.6)
	if v.pos2.distance_to(g.player.pos2) < 40.0:
		g.city_audio.play_at("metal_tear", v.pos2, -8.0, g.player.pos2, 40.0)


## Part des dégâts d'une chute qui passe quand même le casque.
func soften() -> float:
	return DATA.LID_SAVES if lid in ["worn", "up"] else 1.0


# ————————————————————————— Le casque —————————————————————————

func draw(delta: float) -> void:
	var p: Player = g.player
	var on := p.vehicle
	var what: String = g.gestures.what
	var car: Vehicle = g.gestures.car if is_instance_valid(g.gestures.car) else null
	if lid != "" and (not p.alive or g._busted >= 0.0):
		if lid != "worn":
			_clear()
		_alone = 0.0
		if not p.alive:
			return
	match lid:
		"":
			var to := car if what == "board" else (on if on and on.motorbike and _bike != on else null)
			if to and is_instance_valid(to) and to.motorbike and to.model.has_rack_lid and (on == to or g.gestures.phase == "sit"):
				_bike = to
				_color = to.model.lid_color
				to.model.has_rack_lid = false
				_hold()
				_k = 0.0
				lid = "up"
				g.sound.play("cupboard", -20.0, 0.15)
		"up":
			if on != _bike and not (what == "board" and car == _bike):
				lid = "down"
				return
			_k = minf(1.0, _k + delta / DATA.LID_ON)
			_carry(_figure(), delta)
			if _k >= 1.0:
				_let_go()
				lid = "worn"
				g.sound.play("reload_in", -18.0, 0.1)
				_wear()
		"worn":
			_wear()
			if on == _bike and on != null:
				_alone = 0.0
				return
			if on != null:
				# Au volant d'autre chose : il l'a jeté sur le siège.
				_clear()
				return
			if what == "leave" and car == _bike and p.acting:
				_start_down("down")
			elif p.stun_time <= 0.0 and p.air <= 0.0 and not p.jumping and p.sea <= 0.0:
				_alone += delta
				if _alone > (0.9 if p.speed() < 0.5 else 2.2):
					_start_down("off")
			elif p.sea > 0.4:
				_start_down("off")
		"down":
			if not is_instance_valid(_bike) or _bike.pos2.distance_to(p.pos2) > 5.0:
				_clear()
				return
			_k = maxf(0.0, _k - delta / DATA.LID_OFF)
			_carry(_figure(), delta)
			if _k <= 0.0:
				_let_go()
				_bike.model.has_rack_lid = true
				lid = ""
				_bike = null
		"off":
			_k = maxf(0.0, _k - delta / DATA.LID_OFF)
			_carry(_figure(), delta)
			if _k <= 0.0:
				_toss()


func _figure() -> CharacterModel:
	var p: Player = g.player
	if p.vehicle:
		var d: CharacterModel = p.vehicle.model.driver_figure()
		return d if d else p.model
	return p.model


func _wear() -> void:
	var fig := _figure()
	if _wearer != fig and is_instance_valid(_wearer) and _wearer.has_lid():
		_wearer.set_lid(null)
	_wearer = fig
	if not fig.has_lid():
		fig.set_lid(_color)


func _start_down(how: String) -> void:
	_alone = 0.0
	if is_instance_valid(_wearer):
		_wearer.set_lid(null)
	_hold()
	_k = 1.0
	lid = how


## Le casque quitte la machine ou la tête : il est entre ses mains.
func _hold() -> void:
	if _shell:
		_shell.queue_free()
	_shell = Node3D.new()
	_shell.add_child(CharacterModel.loose_lid(_color))
	g.add_child(_shell)


func _let_go() -> void:
	if _shell:
		_shell.queue_free()
		_shell = null
	for m: CharacterModel in [g.player.model, _figure()]:
		var a := m.gestures()
		a.goal_l = Vector3.INF
		a.goal_r = Vector3.INF


## Entre le porte-bagages (0) et la tête (1), en arc par-dessus le front ; les deux mains le tiennent par les côtés.
func _carry(fig: CharacterModel, _delta: float) -> void:
	var top := fig.head.global_transform
	var low: Transform3D
	if lid == "off":
		var side := fig.global_basis.z.normalized()
		low = Transform3D(top.basis.rotated(side, 0.5), top.origin + fig.global_basis.x.normalized() * 0.75 - Vector3(0, 0.75, 0))
	else:
		low = _bike.model.rack_transform()
	var e := smoothstep(0.0, 1.0, _k)
	var over := top.origin + Vector3(0, 0.95, 0) + fig.global_basis.x.normalized() * 0.25
	var q := low.basis.orthonormalized().get_rotation_quaternion().slerp(top.basis.orthonormalized().get_rotation_quaternion(), smoothstep(0.1, 0.8, _k))
	var size := low.basis.get_scale().lerp(top.basis.get_scale(), e)
	_shell.global_transform = Transform3D(Basis(q).scaled_local(size), low.origin * (1.0 - e) * (1.0 - e) + over * 2.0 * e * (1.0 - e) + top.origin * e * e)
	var a := fig.gestures()
	var held := _k > 0.12 and _k < 0.97
	a.goal_l = _shell.global_transform * Vector3(0.03, -0.02, -0.33) if held else Vector3.INF
	a.goal_r = _shell.global_transform * Vector3(0.03, -0.02, 0.33) if held else Vector3.INF


## Loin de sa machine : le casque tombe et roule sur le trottoir.
func _toss() -> void:
	var at := _shell.global_transform
	_let_go()
	lid = ""
	_bike = null
	var loose := Node3D.new()
	var mi := CharacterModel.loose_lid(_color)
	mi.scale = Vector3.ONE * CharacterModel.SCALE
	loose.add_child(mi)
	g.add_child(loose)
	loose.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	var way: Vector2 = Vector2.from_angle(g.player.facing)
	g.props.add_debris(loose, Vector3(way.x * 1.6, 1.2, way.y * 1.6), Vector3.ONE * 0.6)
	g.sound.play("roll", -14.0, 0.2)


func _clear() -> void:
	if lid in ["up", "down", "off"]:
		_let_go()
	if is_instance_valid(_wearer) and _wearer.has_lid():
		_wearer.set_lid(null)
	g.player.model.set_lid(null)
	if lid == "down" and is_instance_valid(_bike):
		_bike.model.has_rack_lid = true
	lid = ""
	_bike = null
	_wearer = null
