class_name MedicCrew
extends RescueUnit
## L'ambulance : l'un court s'agenouiller près du blessé, l'autre sort la civière ; ils le soulèvent à deux, le couvrent, le
## roulent jusqu'au hayon et repartent sirène allumée.

var patient: Npc
var _bed: MeshInstance3D
var _cover: MeshInstance3D
## La civière : sa place, son cap, sa hauteur de lit (0 repliée … 1).
var _where := Vector2.ZERO
var _yaw := 0.0
var _legs := 0.0
## Le blessé : 0 par terre … 1 sur la civière.
var _lifted := 0.0
var _from := Transform3D()
var _axis := 0.0


func _helper() -> Npc:
	return crew[0].npc


func _carer() -> Npc:
	return crew[1].npc


func _tail(off := 0.0) -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + off)


func arrived() -> void:
	_bed = piece("stretcher_0", {"seat": Color("#d9772e"), "livery_b": Color("#f0ebdf"), "alloy": Color("#c3c6c9"), "rubber": Color("#26272b"), "trim": Color("#2a2b30")})
	_cover = piece("stretcher_blanket_0", {"paint3": Color("#e8e2d2")})
	_cover.visible = false
	_where = _tail(-1.2)
	_yaw = v.heading
	set_meta("step", "fetch")
	if gone_patient():
		return
	target = patient.pos2


func gone_patient() -> bool:
	return patient == null or not is_instance_valid(patient)


## Le long du corps, côté rue : là où se met la civière.
func _beside() -> Vector2:
	var out := Vector2.from_angle(_axis).orthogonal()
	var q := target + out * 0.95
	return q if (q - v.pos2).length() < (target - out * 0.95 - v.pos2).length() else target - out * 0.95


func work(delta: float) -> void:
	var a := _carer()
	var b := _helper()
	var step_ := String(get_meta("step"))
	if gone_patient() and not step_ in ["shut", "end"]:
		_bed.visible = false
		_cover.visible = false
		done()
		return
	match step_:
		"fetch":
			_kneel(a, delta)
			if step(b, _tail(0.7), 4.2, delta, 0.4) or pt > 8.0:
				b.facing = v.heading
				v.model.pop_boot()
				g.city_audio.play_at("boot_open", v.pos2, -8.0, p.pos2, 34.0)
				b.model.hands().begin("grab", here(_tail(0.1), 0.9))
				set_meta("step", "slide")
				pt = 0.0
		"slide":
			_kneel(a, delta)
			# La civière glisse dehors et ses pieds se déplient.
			var k := smoothstep(0.25, 1.3, pt)
			_where = _tail(lerpf(-1.2, 1.5, k))
			_legs = smoothstep(0.7, 1.3, pt)
			step(b, _tail(lerpf(0.7, 3.0, k)), 3.0, delta, 0.2)
			b.facing = rotate_toward(b.facing, v.heading, 9.0 * delta)
			b.model.hands().work = "push"
			v.model.pop_boot()
			if pt > 1.4:
				set_meta("step", "bring")
				pt = 0.0
		"bring":
			_kneel(a, delta)
			_push(b, _beside(), delta)
			if _where.distance_to(_beside()) < 0.5 or pt > 12.0:
				b.model.hands().work = ""
				set_meta("step", "care")
				pt = 0.0
				say(a, line_of("medic_care"), 2.4, false)
		"care":
			_kneel(a, delta)
			_yaw = rotate_toward(_yaw, _axis_near(_yaw), 3.0 * delta)
			_where = _where.move_toward(_beside(), 1.2 * delta)
			# Le second s'agenouille de l'autre côté.
			var q := target + (target - _beside()) * 0.85
			if step(b, q, 3.0, delta, 0.35):
				face(b, target, delta)
				b.model.hands().work = "care"
			if pt > R.CARE:
				_from = patient.model.global_transform
				a.model.hands().work = "raise_up"
				b.model.hands().work = "raise_up"
				set_meta("step", "lift")
				pt = 0.0
		"lift":
			_lifted = smoothstep(0.35, 1.35, pt)
			still(a, delta)
			still(b, delta)
			if pt > 1.6:
				a.model.hands().work = ""
				b.model.hands().work = ""
				_cover.visible = true
				say(b, line_of("medic_done"), 2.0, false)
				set_meta("step", "roll")
				pt = 0.0
		"roll":
			# L'un pousse, l'autre court devant ouvrir et guide.
			var goal_ := _tail(1.5)
			_push(b, goal_, delta)
			step(a, _where + Vector2.from_angle(_yaw).orthogonal() * 0.85, 4.0, delta, 0.3)
			face(a, _where, delta, 5.0)
			if _where.distance_to(_tail()) < 4.5:
				v.model.pop_boot()
			if _where.distance_to(goal_) < 0.45 or pt > 14.0:
				set_meta("step", "load")
				pt = 0.0
		"load":
			v.model.pop_boot()
			_yaw = rotate_toward(_yaw, v.heading, 5.0 * delta)
			var k := smoothstep(0.3, 1.5, pt)
			_where = _where.lerp(_tail(lerpf(1.5, -1.35, k)), 1.0 - exp(-12.0 * delta))
			_legs = 1.0 - smoothstep(0.3, 0.9, pt)
			step(b, _tail(lerpf(3.0, 0.75, k)), 3.0, delta, 0.2)
			b.facing = rotate_toward(b.facing, v.heading, 9.0 * delta)
			b.model.hands().work = "push"
			step(a, _tail(0.6) + v.left_side() * -1.3, 3.0, delta, 0.3)
			face(a, _where, delta)
			if pt > 1.7:
				b.model.hands().work = ""
				set_meta("step", "shut")
				pt = 0.0
		"shut":
			still(a, delta)
			still(b, delta)
			if pt > 0.8:
				if not gone_patient():
					rescue.taken_away(patient)
				_bed.visible = false
				_cover.visible = false
				set_meta("step", "end")
				pt = 0.0
		"end":
			done()


func _set_off() -> void:
	super()
	v.siren = true
	pilot.cruise = 14.0


## Près du blessé, à genoux, les mains sur lui.
func _kneel(a: Npc, delta: float) -> void:
	_axis = _lying()
	var q := target - (_beside() - target) * 0.85 if String(get_meta("step")) in ["fetch", "slide", "bring"] else target + Vector2.from_angle(_axis) * 1.0
	if a.pos2.distance_to(q) > 6.0:
		travel(a, q, 5.0, delta, 0.5)
		a.model.hands().work = ""
	elif step(a, q, 4.0, delta, 0.4):
		face(a, target, delta)
		a.model.hands().work = "care"
	else:
		a.model.hands().work = ""


## L'axe du corps étendu (des pieds vers la tête).
func _lying() -> float:
	var h: Vector3 = patient.model.head.global_position
	var f: Vector3 = patient.model.leg_l.global_position
	var d := Vector2(h.x - f.x, h.z - f.z)
	return d.angle() if d.length() > 0.25 else patient.facing


func _axis_near(yaw: float) -> float:
	return _axis if absf(angle_difference(yaw, _axis)) < PI / 2.0 else _axis + PI


## Il pousse la civière devant lui jusqu'à to.
func _push(n: Npc, to: Vector2, delta: float) -> void:
	var d := to - _where
	var speed := minf(3.2, d.length() * 2.2 + 0.4)
	if d.length() > 0.6:
		_yaw = rotate_toward(_yaw, d.angle(), 3.6 * delta)
	_where += d.limit_length(speed * delta)
	n.model.hands().work = "push"
	var back := _where - Vector2.from_angle(_yaw) * 1.55
	n.vel2 = (back - n.pos2) / maxf(delta, 0.001)
	n.vel2 = n.vel2.limit_length(4.6)
	n.facing = rotate_toward(n.facing, _yaw, 9.0 * delta)
	n.step_move(delta)


func show(_delta: float) -> void:
	if _bed == null or not _bed.visible:
		return
	var up := lerpf(0.05, 0.0, _legs)
	var floor_: float = g._ground_at(_where)
	if String(get_meta("step")) in ["fetch", "load", "shut", "end", "slide"]:
		# Dans l'ambulance, elle est posée sur le plancher.
		var inside := clampf(((_where - _tail()).dot(v.forward) + 1.3) / 1.6, 0.0, 1.0)
		floor_ = lerpf(floor_, v.model.global_position.y + 0.1, inside)
	_bed.global_transform = Transform3D(Basis(Vector3.UP, -_yaw), Vector3(_where.x, floor_ + up, _where.y))
	_cover.global_transform = _bed.global_transform
	if gone_patient():
		return
	if _lifted > 0.0:
		var q := Basis(Vector3.UP, _turn_to_bed())
		# Le milieu du corps vient au milieu du lit.
		var body_mid := (patient.model.head.global_position + patient.model.leg_l.global_position) * 0.5
		var offset := patient.model.global_position - body_mid
		var bed_mid := _bed.global_transform * Vector3(-0.05, 0.86, 0.0)
		var to := bed_mid + q * offset
		patient.model.global_transform = Transform3D(q * _from.basis, _from.origin.lerp(to, _lifted) + Vector3(0, sin(_lifted * PI) * 0.12, 0))


## De combien tourner le corps pour qu'il soit dans l'axe de la civière.
func _turn_to_bed() -> float:
	return -angle_difference(_axis, _yaw if absf(angle_difference(_axis, _yaw)) < PI / 2.0 else _yaw + PI) * _lifted
