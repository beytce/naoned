class_name TowCrew
extends RescueUnit
## La dépanneuse : elle se range devant l'épave, le dépanneur tire le câble, l'accroche, actionne le treuil ; l'épave glisse,
## se lève du nez, et part derrière lui.

var wreck: Vehicle
var link: TowLink
var _cable: HoseLine
var _hook: MeshInstance3D
var _slack := 0.0
var _carry := false


func _man() -> Npc:
	return crew[0].npc


## Il double l'épave du côté libre et s'arrête une longueur après, pour l'avoir derrière lui.
func _path_to(where: Vector2) -> Array:
	var path := super(where)
	if path.size() < 2:
		return path
	var way: Vector2 = ((path[-1] as Vector2) - (path[-2] as Vector2)).normalized()
	while path.size() > 1 and (path[-1] as Vector2).distance_to(where) < 13.0:
		path.pop_back()
	var spec: Dictionary = preload("res://data/vehicles.gd").spec(unit.style)
	var by: float = (float(spec.width) + float(wreck.spec.width)) / 2.0 + 0.65
	var past: float = (float(spec.length) + float(wreck.spec.length)) / 2.0 + 1.7
	var room := func(out: Vector2) -> int:
		var k := 0
		for d: float in [-6.0, -3.0, 0.0, 3.0]:
			k += int(g.world.blocked(where + way * d + out, 1.0)) + int(not g.world.net.on_street(where + way * d + out, 0.0, true))
		return k
	var left := way.orthogonal() * by
	var out: Vector2 = left if room.call(left) <= room.call(-left) else -left
	# (Le trajet est arrondi ensuite, ce qui rogne le détour : on le dessine un peu plus large.)
	for d: Array in [[-13.0, 0.4], [-9.0, 1.05], [-5.0, 1.2], [0.0, 1.2], [2.6, 1.1], [past - 1.4, 0.12], [past + 0.8, 0.0]]:
		path.append(where + way * float(d[0]) + out * float(d[1]))
	return path


## À l'approche, il ralentit : il doit se glisser entre l'épave et le trottoir d'en face, puis se rabattre.
func _others() -> Array:
	var close := phase == "drive" and v.pos2.distance_to(target) < 26.0
	pilot.aside = 0.0 if close else 1.3
	pilot.cruise = 4.5 if close else (float(unit.cruise) if phase == "drive" else pilot.cruise)
	return super()


func arrived() -> void:
	_cable = HoseLine.new(HoseLine.cloth(Color("#3a3b40"), 0.7))
	g.add_child(_cable)
	things.append(_cable)
	_hook = piece("tow_hook_0", {"chrome": Color("#d9d5c8"), "sun": Color("#e2b23a")})
	set_meta("step", "take")


func _lever() -> Vector2:
	return v.pos2 - v.forward * 1.5 + v.left_side() * (float(v.spec.width) / 2.0 + 0.5)


func work(delta: float) -> void:
	var n := _man()
	if not is_instance_valid(wreck) or wreck == p.vehicle or wreck.pos2.distance_to(v.pos2) > 16.0:
		n.model.hands().work = ""
		done()
		return
	match String(get_meta("step")):
		"take":
			if step(n, _tail(0.6), 2.6, delta, 0.4) or pt > 9.0:
				act(n, "grab", here(_tail(0.2), 1.1), func() -> void: _carry = true)
				set_meta("step", "carry")
				pt = 0.0
		"carry":
			if not _carry:
				_carry = pt > 1.2
				return
			var eye := _eye()
			var stand := eye + (_tail() - eye).normalized() * 0.55
			if step(n, stand, 2.4, delta, 0.35) or pt > 10.0:
				n.facing = (eye - n.pos2).angle()
				n.model.hands().work = "pick"
				set_meta("step", "hook")
				pt = 0.0
				g.city_audio.play_at("chain", wreck.pos2, -8.0, p.pos2, 34.0)
		"hook":
			still(n, delta)
			face(n, _eye(), delta)
			if pt > 1.5:
				_carry = false
				n.model.hands().work = ""
				link = TowLink.new(v, wreck)
				_slack = maxf(0.0, (link.hitch() - link.eye()).dot(v.forward))
				set_meta("step", "lever")
				pt = 0.0
		"lever":
			if step(n, _lever(), 2.6, delta, 0.35) or pt > 8.0:
				n.facing = rotate_toward(n.facing, (v.pos2 - v.forward * 1.5 - n.pos2).angle(), 9.0 * delta)
				n.model.hands().work = "crank"
				n.model.hands().turn = fmod(n.model.hands().turn + delta * 0.9, 1.0)
				if fmod(pt, 0.45) < delta:
					g.city_audio.play_at("winch", v.pos2, -10.0, p.pos2, 34.0)
				_slack = move_toward(_slack, 0.0, delta * 1.3)
				if _slack <= 0.0 and link.up > 0.97:
					n.model.hands().work = ""
					say(n, line_of("tow_done"), 2.2, false)
					done()
	if link:
		link.pull(delta, _slack)


func _tail(off := 0.0) -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + off)


func _eye() -> Vector2:
	if link:
		return link.eye()
	var half := float(wreck.spec.length) / 2.0 - 0.1
	var a := wreck.pos2 + wreck.forward * half
	var b := wreck.pos2 - wreck.forward * half
	return a if a.distance_to(_tail()) < b.distance_to(_tail()) else b


func run(delta: float) -> void:
	super(delta)
	if link and link.fine() and phase in ["back", "leave"] and not over:
		link.pull(delta)


func _set_off() -> void:
	super()
	pilot.cruise = 7.5
	pilot.nerve = 3.0


func gone() -> void:
	if link == null:
		return
	link.let_go()
	if is_instance_valid(wreck) and wreck != p.vehicle and not ViewFrame.shows(wreck.pos2):
		g._remove_vehicle(wreck)


func show(_delta: float) -> void:
	if _cable == null:
		return
	var top: Vector3 = v.model.tow_point()
	if not is_instance_valid(wreck):
		_cable.visible = false
		_hook.visible = false
		return
	var end := top + Vector3(0, -0.45, 0)
	if _carry and is_instance_valid(_man()):
		end = _man().model.fore_r.global_transform * CharacterModel.HAND
	elif link:
		end = here(link.eye(), 0.62 + 0.3 * link.up)
	var mid := top.lerp(end, 0.5) - Vector3(0, 0.12 * minf(1.0, top.distance_to(end) * 0.3), 0)
	_cable.line(PackedVector3Array([top, top.lerp(mid, 0.5), mid, mid.lerp(end, 0.5), end]), Vector2(0.018, 0.018))
	_hook.global_transform = Transform3D(Basis(Vector3.UP, -v.heading), end)
