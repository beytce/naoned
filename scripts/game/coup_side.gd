class_name CoupSide
extends RefCounted
## Les nouveaux coups (étape 41, lot D) : le crochet de la dépanneuse et les distributeurs, le fourgon blindé, puis les villas
## et la bastide. Chacun est dans scripts/game/coups/ ; ici, on les appelle à tour de rôle. Réglages : data/coups.gd.

const DATA := preload("res://data/coups.gd")

var g: Node
var p: Player
var tow: TowHook
var convoy: ConvoySide
## Ce que chaque sorte de coup a rapporté en tout.
var gains := {}


func _init(game: Node) -> void:
	g = game
	p = game.player
	tow = TowHook.new(game)
	convoy = ConvoySide.new(game)


func _parts() -> Array:
	return [tow, convoy]


func physics(delta: float) -> void:
	for x: Object in _parts():
		x.physics(delta)


## Un travail en cours (forcer, treuiller, percer…) occupe le bouton d'action : un nouvel appui l'arrête.
func working() -> bool:
	return not tow.work.is_empty() or not convoy.work.is_empty()


func context() -> Array:
	if working():
		return ["Arrêter", "Arrêter"]
	for x: Object in _parts():
		var c: Array = x.context()
		if not c.is_empty():
			return c
	return []


func action() -> bool:
	if working():
		quit()
		return true
	for x: Object in _parts():
		if x.action():
			return true
	return false


func quit() -> void:
	tow._quit()
	convoy.quit()


func progress() -> Array:
	for x: Object in _parts():
		var q: Array = x.progress()
		if not q.is_empty():
			return q
	return []


func status() -> String:
	var q := progress()
	if not q.is_empty():
		return "%s %d %%" % [q[1], roundi(clampf(float(q[0]), 0.0, 1.0) * 100.0)]
	for x: Object in _parts():
		var s: String = x.status()
		if s != "":
			return s
	return ""


func strike(from: Vector2, traces: Array) -> void:
	convoy.strike(from, traces)


func draw(delta: float) -> void:
	for x: Object in _parts():
		x.draw(delta)


func won(kind: String, amount: int) -> void:
	gains[kind] = int(gains.get(kind, 0)) + amount


func reset() -> void:
	for x: Object in _parts():
		x.reset()


func to_save() -> Dictionary:
	return {"atm": tow.to_save(), "convoy": convoy.to_save(), "gains": gains.duplicate()}


func from_save(s: Dictionary) -> void:
	tow.from_save(s.get("atm", {}))
	convoy.from_save(s.get("convoy", {}))
	gains = (s.get("gains", {}) as Dictionary).duplicate()


## Commandes d'essai : « coup tow » (une dépanneuse à côté), « coup atm » (près du distributeur le plus proche, avec elle),
## « coup convoy banque_quais » (le fourgon arrive devant cette banque), « coup off ».
func trial(what: String, arg: String) -> void:
	match what:
		"tow", "atm":
			var at := p.pos2
			if what == "atm":
				var best := tow.atms[0]
				for a in tow.atms:
					if arg == a.id or arg == "" and at.distance_to(a.pos) < at.distance_to(best.pos):
						best = a
				p.pos2 = best.pos + Vector2(1.6, 1.6)
				at = best.pos
			var n: Dictionary = g.world.net.nearest(at + Vector2(0, 3))
			var dir: Vector2 = n.dir
			var v: Vehicle = g.streets.car("depanneuse", "#4f8a7a", (n.point as Vector2) + dir * 5.0 + dir.orthogonal() * -1.6, dir.angle())
			v.kind = "extra"
			if not p.tools.has("crowbar"):
				p.tools.append("crowbar")
		"convoy":
			var id := arg if arg != "" else String(DATA.CONVOY.round[0][0])
			convoy.wait = 0.0
			var b := convoy.stop_of(id)
			p.pos2 = g.world.free_spot(b.door + Vector2(6.0, 3.0))
			g.camera.snap(p.pos2)
			convoy.start(id, "")
		"off":
			reset()
