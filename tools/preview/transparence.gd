extends "res://tools/preview/lieux.gd"
## Les bâtiments qui deviennent transparents devant le joueur, filmés (rien ne se replie) : une rue derrière les
## maisons, à pied et de nuit ; une boutique que l'on contourne et où l'on entre ; un hangar du port ; la même chose au volant.
## Marche aussi sur une version plus ancienne du jeu.
## xvfb-run … -s tools/preview/transparence.gd -- dossier scène[,scène…] [une image sur N] [zoom] [qualité]


## Suit une rue de a mètres à b mètres de son début, à side de son axe (−1 à 1 : d'un trottoir à l'autre).
func _along(id: String, a: float, b: float, side: float, ahead: float, limit: int) -> void:
	var k := _lane_of(id)
	var s := a
	for i in limit:
		while p.street.distance_to(_on(k, s, side)) < ahead and absf(b - s) > 0.6:
			s = move_toward(s, b, 0.5)
		if absf(b - s) <= 0.6 and p.street.distance_to(_on(k, s, side)) < maxf(1.0, ahead * 0.5):
			break
		var way: Vector2 = (_on(k, s, side) - p.street).normalized()
		push(way.x, way.y)
		await shoot(1)
	push(0, 0)


func _lane_of(id: String) -> int:
	for i in g.world.net.streets.size():
		if g.world.net.streets[i].id == id:
			return i
	return -1


func _on(k: int, s: float, side: float) -> Vector2:
	var d: Vector2 = g.world.net.dir_at(k, s)
	return g.world.net.point_at(k, s) + Vector2(-d.y, d.x) * side * (StreetNet.half_at(g.world.net.streets[k], s) + 1.2)


func _s_rue() -> void:
	g._debug_command(["time 10.5"])
	await _there(_on(_lane_of("moulins"), 8.0, 0.4), 0.0)
	await _along("moulins", 8.0, 70.0, 0.4, 2.0, 330)
	await shoot(20)


func _s_nuit() -> void:
	g._debug_command(["time 22"])
	await _there(_on(_lane_of("sardiniers"), 10.0, 0.5), 0.0)
	await _along("sardiniers", 10.0, 50.0, 0.5, 2.0, 210)
	await shoot(15)


## Derrière Chez Nougat, puis le tour jusqu'à la porte, et dedans.
func _s_boutique() -> void:
	g._debug_command(["time 11"])
	var it: Dictionary = g.world.interiors.filter(func(o): return o.def.id == "nougat")[0]
	var door: Vector2 = it.door_outside
	await _there(door + Vector2(0, 2.6), -PI / 2.0)
	await shoot(20)
	await _to(door + Vector2(0, -3.4), 0.5, 90)
	await shoot(25)
	await _to(door + Vector2(0, 2.4), 0.5, 90)
	await shoot(30)


func _s_hangar() -> void:
	g._debug_command(["time 11"])
	var it: Dictionary = g.world.interiors.filter(func(o): return o.def.id == "hangar_b")[0]
	var d: Dictionary = it.def
	var x: float = d.x + d.w * float(d.door.at)
	await _there(Vector2(x - 6.0, d.y - 2.0), 0.0)
	await _to(Vector2(x + 2.0, d.y - 2.0), 0.5, 60)
	await shoot(10)
	await _there(Vector2(x, d.y + d.h + 4.0), -PI / 2.0, 40)
	n = 200
	await _to(Vector2(x, d.y + d.h - 7.0), 0.5, 90)
	await shoot(20)


func _s_voiture() -> void:
	g._debug_command(["time 17"])
	var k := _lane_of("corniche2")
	await _there(_on(k, 6.0, 0.3), 0.0, 30)
	var d: Vector2 = g.world.net.dir_at(k, 6.0)
	g._debug_command(["board cigale %.0f 8" % rad_to_deg(d.angle())])
	for i in 6:
		await process_frame
	n = 0
	await _along("corniche2", 6.0, 96.0, 0.3, 9.0, 260)
