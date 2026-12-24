extends "res://tools/preview/coups.gd"
## Les grands lieux (étape 41, lot E), filmés : l'hôtel, la boîte de nuit, la station-service, le train, le circuit, les calanques.
## xvfb-run … -s tools/preview/lieux.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


func _there(at: Vector2, facing: float, settle := 60) -> void:
	put(at, facing)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in settle:
		await process_frame
	n = 0


func _s_gare() -> void:
	g._debug_command(["time 10.4"])
	var r: Railway = g.places.rail
	r.pos = r.stop_s(0)
	r.state = "stop"
	r.stop = 0
	r.left = 13.0
	await _there(Vector2(126.0, -270.4), -PI / 2.0)
	await shoot(20)
	await _to(r.door(2, 2.2), 0.6)
	await press("action")
	await until(func() -> bool: return r.me.get("phase", "") == "ride", 120)
	await until(func() -> bool: return r.state == "run", 600)
	await shoot(330)


func _s_voyage() -> void:
	g._debug_command(["time 18.4"])
	g.places.rail.trial("voyage")
	await _there(p.pos2, 0.0, 30)
	await shoot(420)


func _s_halte() -> void:
	g._debug_command(["time 17.2"])
	var r: Railway = g.places.rail
	r.trial("voyage")
	r.pos = r.stop_s(1) - 26.0
	r.v = 6.0
	await _there(p.pos2, 0.0, 10)
	await until(func() -> bool: return r.state == "stop", 300)
	await shoot(30)
	await press("action")
	await until(func() -> bool: return r.me.is_empty(), 90)
	await _to(p.pos2 + Vector2(2.5, 2.0))
	await shoot(260)


func _s_passage() -> void:
	g._debug_command(["time 11"])
	var r: Railway = g.places.rail
	var gate: Dictionary = r.rails.gates[1]
	r.pos = 88.0
	r.state = "run"
	r.stop = 1
	r.up = 1
	r.v = 8.0
	await _there(Vector2(gate.x, gate.y) + Vector2(4.0, 9.0), -PI / 2.0, 20)
	await shoot(330)


func _s_belvedere() -> void:
	g._debug_command(["time 19.2"])
	await _there(Vector2(382.0, -930.5), PI / 2.0, 30)
	await _to(Vector2(382.0, -928.6), 0.5)
	await press("action")
	await shoot(20)
	push(-0.6, 1.0)
	await shoot(200)
	push(0, 0)
	await press("roll")
	await shoot(30)
