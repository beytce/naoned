extends SceneTree
## Banc d'essai de la conduite (sans affichage) : accélération, freinage, virage à fond, frein à main,
## pluie, pour chaque voiture. Sert à régler data/handling.gd.
## godot --headless --path . -s tools/preview/drive_lab.gd -- [modèles séparés par des virgules] [trace]

const HANDLING := preload("res://data/handling.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var list: Array = args[0].split(",") if args.size() > 0 and args[0] != "all" else HANDLING.CARS.keys()
	print("%-12s | 0-50 | pointe | frein 15 (sec/pluie) | virage à 8, 14, 20 m/s : rayon, dérive | pluie 14 | frein à main : dérive max, cap tourné, dérive après | gaz en virage | sous la pluie" % "modèle")
	for style: String in list:
		_one(style, args.size() > 1)
	quit()


func _car(style: String, speed: float) -> Vehicle:
	var v := Vehicle.new({"id": "lab", "style": style, "x": 0, "y": 0, "heading": 0, "color": "#ffffff"})
	root.add_child(v)
	v.occupied = true
	v.speed = speed
	return v


func _go(v: Vehicle, n: int, throttle: float, steer: float, hb := false, hold := 0.0) -> void:
	for i in n:
		var t := throttle
		if hold > 0.0:
			t = clampf((hold - v.sim.vel.length()) * 1.5, -0.2, 1.0)
		v.sim.step(DT, {"throttle": t, "steer": steer, "handbrake": hb}, float(v.spec.max_speed))
		v.position += Vector3(v.sim.vel.x, 0, v.sim.vel.y) * DT


func _brake(style: String) -> float:
	var v := _car(style, minf(15.0, v_top(style)))
	var n := 0
	while v.speed > 0.1 and n < 600:
		_go(v, 1, -1.0, 0.0)
		n += 1
	var d := v.pos2.x
	v.free()
	return d


func v_top(style: String) -> float:
	return float(Vehicle.VEHICLES.spec(style).max_speed)


func _turn(style: String, s: float) -> Array:
	var v := _car(style, minf(s, v_top(style)))
	var peak := 0.0
	for i in 60:
		_go(v, 1, 0.0, 1.0, false, s)
		peak = maxf(peak, absf(v.sim.drift))
	var h0 := v.heading
	var sp := v.sim.vel.length()
	_go(v, 1, 0.0, 1.0, false, s)
	var course := absf(angle_difference(h0, v.heading)) / DT
	var out := [sp / maxf(course, 0.01), rad_to_deg(peak), sp]
	v.free()
	return out


func _one(style: String, trace: bool) -> void:
	Vehicle.road_wet = 0.0
	var v := _car(style, 0.0)
	var t50 := 0.0
	var n := 0
	while v.speed < 13.9 and n < 1200:
		_go(v, 1, 1.0, 0.0)
		n += 1
	t50 = n * DT
	_go(v, 1200, 1.0, 0.0)
	var top := v.speed
	v.free()
	var dry := _brake(style)
	Vehicle.road_wet = 1.0
	var wet := _brake(style)
	var tw := _turn(style, 14.0)
	Vehicle.road_wet = 0.0
	var turns := []
	for s in [8.0, 14.0, 20.0]:
		var r := _turn(style, s)
		turns.append("%4.1f m %2.0f° (%.0f)" % r)
	# Frein à main : 0,5 s stick à fond à 15 m/s, puis on lâche en remettant les gaz tout droit.
	v = _car(style, minf(15.0, top))
	var peak := 0.0
	for i in 32:
		_go(v, 1, 0.3, 1.0, true)
		peak = maxf(peak, absf(v.sim.drift))
		if trace and i % 4 == 0:
			print("   hb %2d v=%.1f lat dérive=%.0f° lacet=%.2f cap=%.0f°" % [i, v.speed, rad_to_deg(v.sim.drift), v.sim.yaw_rate, rad_to_deg(v.heading)])
	var turned := rad_to_deg(v.heading)
	var hbs := v.sim.vel.length()
	for i in 40:
		_go(v, 1, 1.0, 0.0)
		if trace and i % 4 == 0:
			print("   après %2d v=%.1f dérive=%.0f° lacet=%.2f cap=%.0f°" % [i, v.speed, rad_to_deg(v.sim.drift), v.sim.yaw_rate, rad_to_deg(v.heading)])
	var after := rad_to_deg(absf(v.sim.drift))
	v.free()
	# Gaz à fond, volant à fond depuis 9 m/s : l'arrière part-il ?
	v = _car(style, 9.0)
	var power := 0.0
	for i in 120:
		_go(v, 1, 1.0, 1.0)
		power = maxf(power, -v.sim.drift)
		if trace and i % 8 == 0:
			print("   gaz %2d v=%.1f dérive=%.0f° lacet=%.2f roue=%.0f° patine=%.2f rapport=%d régime=%.2f transfert=%.2f" % [i, v.sim.vel.length(), rad_to_deg(v.sim.drift), v.sim.yaw_rate, rad_to_deg(v.sim.wheel_angle), v.sim.wheelspin, v.sim.gear, v.sim.rpm, v.sim._transfer])
	var ps := v.sim.vel.length()
	v.free()
	# La même chose sous la pluie.
	Vehicle.road_wet = 1.0
	v = _car(style, 12.0)
	var rain := 0.0
	for i in 120:
		_go(v, 1, 0.8, 1.0)
		rain = maxf(rain, -v.sim.drift)
	v.free()
	Vehicle.road_wet = 0.0
	print("%-12s | %.1f s | %.1f | %4.1f / %4.1f m | %s | %4.1f m %3.0f° (%.0f) | %3.0f° %4.0f° v%.0f → %2.0f° | %3.0f° v%.0f | %3.0f°" % [style, t50, top, dry, wet, " ; ".join(turns), tw[0], tw[1], tw[2], rad_to_deg(peak), turned, hbs, after, rad_to_deg(power), ps, rad_to_deg(rain)])
