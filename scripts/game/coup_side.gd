class_name CoupSide
extends RefCounted
## Les nouveaux coups (étape 41, lot D) : le crochet de la dépanneuse et les distributeurs, le fourgon blindé, puis les villas
## et la bastide. Chacun est dans scripts/game/coups/ ; ici, on les appelle à tour de rôle. Réglages : data/coups.gd.

const DATA := preload("res://data/coups.gd")

var g: Node
var p: Player
var tow: TowHook
var convoy: ConvoySide
var villas: VillaSide
## Le dépannage en cours (petit boulot de Toinette).
var rescue: TowJob
## Ce que chaque sorte de coup a rapporté en tout.
var gains := {}


func _init(game: Node) -> void:
	g = game
	p = game.player
	tow = TowHook.new(game)
	convoy = ConvoySide.new(game)
	villas = VillaSide.new(game)
	g.jobs.tow = start_tow


func _parts() -> Array:
	return [tow, convoy, villas]


func physics(delta: float) -> void:
	for x: Object in _parts():
		x.physics(delta)
	if rescue:
		rescue.run(delta)
		if rescue.finished():
			_drop_rescue()
	_yard_t -= delta
	if _yard_t <= 0.0:
		_yard_t = 1.0
		_tend_yard()


var _yard_t := 0.5


## La dépanneuse de Toinette attend toujours dans sa cour quand on arrive (jamais posée sous les yeux) : emmenée, perdue ou
## cassée, elle est revenue entre-temps.
func _tend_yard() -> void:
	var def := {}
	for d: Dictionary in g.ZONE.vehicles:
		if d.id == "depanneuse_biscuit":
			def = d
	if def.is_empty():
		return
	var spot := Vector2(def.x, def.y)
	if spot.distance_to(p.pos2) > 130.0 or ViewFrame.shows(spot) or ViewFrame.shows(spot + Vector2(0, 4.0)) or ViewFrame.shows(spot - Vector2(0, 4.0)):
		return
	var own: Vehicle = null
	for v: Vehicle in g.vehicles:
		if v.pos2.distance_to(spot) < 7.0:
			return
		if v.id == def.id:
			own = v
	if own:
		if own == p.vehicle or own == tow.truck or ViewFrame.shows(own.pos2) or own.pos2.distance_to(p.pos2) < 45.0 or own.occupied:
			return
		g._remove_vehicle(own)
	g._add_vehicle(def.merged({"kind": "zone"}, true))


## Toinette a une adresse : la voiture est posée là-bas, le client avec.
func start_tow(from: Vector2, wish := "") -> Dictionary:
	_drop_rescue()
	var s := TowJob.new()
	s.side = g.streets
	s.g = g
	s.p = p
	s.rng.randomize()
	var job := s.begin(money_base(from), wish)
	if job.is_empty():
		return {}
	rescue = s
	return job


## Où ramener la voiture : la dalle « ATELIER » de la Carrosserie.
func money_base(from: Vector2) -> Vector2:
	var bay: Rect2 = g.money_side.bay if g.money_side else Rect2()
	return bay.get_center() if bay.has_area() else from


func _drop_rescue() -> void:
	if rescue:
		rescue.gone()
	rescue = null


## Un travail en cours (forcer, treuiller, percer…) occupe le bouton d'action : un nouvel appui l'arrête.
func working() -> bool:
	return not tow.work.is_empty() or not convoy.work.is_empty() or villas.work.get("what", "") == "force"


## Le temps passe d'un coup (sommeil) : on a changé les serrures, le distributeur est réparé.
func skip(seconds: float) -> void:
	for a in tow.atms:
		if float(a.wait) > 0.0:
			a.wait = maxf(0.02, float(a.wait) - seconds)
	convoy.wait = maxf(0.0, convoy.wait - seconds)
	for id: String in villas.list:
		villas.list[id].wait = maxf(0.0, float(villas.list[id].wait) - seconds)


## Un geste fin (crochets, clavier, molette) a pris les mains du joueur.
func touch() -> HeistTouch:
	if villas.hand:
		return villas.hand
	if g.places and g.places.touch():
		return g.places.touch()
	# (La serrure et le code de la bastide passent par les mêmes mains.)
	return g.strangers.tale.hand if g.strangers and g.strangers.tale and "hand" in g.strangers.tale else null


func context() -> Array:
	if working():
		return ["Arrêter", "Arrêter"]
	if rescue and not rescue.context().is_empty():
		return rescue.context()
	for x: Object in _parts():
		var c: Array = x.context()
		if not c.is_empty():
			return c
	return []


func action() -> bool:
	if working():
		quit()
		return true
	if rescue and not rescue.context().is_empty():
		rescue.action()
		return true
	for x: Object in _parts():
		if x.action():
			return true
	return false


func quit() -> void:
	tow._quit()
	convoy.quit()
	villas.quit()


## Ce que font ses mains pendant ce temps : [geste, où] ou [].
func hands() -> Array:
	for x: Object in _parts():
		if (x.work as Dictionary).has("pose"):
			return [x.work.pose, x.work.get("pose_at", Vector3.INF)]
	return []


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
	villas.strike(from, traces)
	if g.places:
		g.places.cave.blow(traces)


func draw(delta: float) -> void:
	for x: Object in _parts():
		x.draw(delta)
	if rescue:
		rescue.draw(delta)


func won(kind: String, amount: int) -> void:
	gains[kind] = int(gains.get(kind, 0)) + amount


## Ce que le téléphone sait des coups de rue : {name, text, at}. Choisir pose le repère.
func board() -> Array:
	var out := []
	var here := g.world.halls.street(p.pos2) as Vector2
	var near := {}
	for a: Dictionary in tow.atms:
		if a.state == "up" and (near.is_empty() or here.distance_to(a.pos) < here.distance_to(near.pos)):
			near = a
	var hook := "Une dépanneuse, son crochet, de l'élan. Il en reste %d en ville." % tow.atms.filter(func(a: Dictionary) -> bool: return a.state == "up").size()
	if not near.is_empty():
		out.append({"name": "Le distributeur", "text": hook, "at": near.pos})
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and v.driver.is_empty() and not v.wrecked and v.kind == "zone":
			out.append({"name": "Une dépanneuse", "text": "Elle attend dans sa cour, clés sous le pare-soleil.", "at": v.pos2})
	if convoy.known:
		var stops: Array = DATA.CONVOY.round.map(func(r: Array) -> String: return "%s %s" % ["%d h %02d" % [floori(float(r[1])), roundi(fposmod(float(r[1]), 1.0) * 60.0)], DISTRICT[r[0]]])
		out.append({"name": "Le fourgon blindé", "text": ("Sa tournée : " + ", ".join(stops)) if convoy.wait <= 0.0 else "Pas de tournée avant demain.", "at": convoy.next_stop()})
	else:
		out.append({"name": "Le fourgon blindé", "text": "Il relève la recette des banques en journée. À repérer.", "at": g.heists.sites["banque_carillon"].street})
	for id: String in villas.list:
		var v: Dictionary = villas.list[id]
		out.append({"name": v.name, "text": "Verrous neufs : attends quelques jours." if v.wait > 0.0 else VILLA_TEXT[id], "at": v.h.street})
	return out


const DISTRICT := {"banque_quais": "aux Quais", "banque_carillon": "au Carillon", "banque_plage": "à la Plage", "banque_biscuit": "à la Zone Biscuit", "banque_mirabelle": "aux Hauts-Pralines"}
const VILLA_TEXT := {
	"villa_cedres": "La nuit. Un vieux couple qui dort bien, une alarme à code.",
	"villa_bellevue": "La nuit. Madame dort, son majordome fait des rondes.",
	"villa_lauriers": "La nuit. Ils ont le sommeil léger : pas un bruit.",
}


func reset() -> void:
	_drop_rescue()
	for x: Object in _parts():
		x.reset()


func to_save() -> Dictionary:
	return {"atm": tow.to_save(), "convoy": convoy.to_save(), "villas": villas.to_save(), "gains": gains.duplicate()}


func from_save(s: Dictionary) -> void:
	tow.from_save(s.get("atm", {}))
	convoy.from_save(s.get("convoy", {}))
	villas.from_save(s.get("villas", {}))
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
		"villa":
			# « coup villa villa_cedres [in|keypad|bed|painting|safe] » : devant la porte, ou dedans, la nuit.
			var id := arg.get_slice(" ", 0) if arg != "" else "villa_cedres"
			var v: Dictionary = villas.list[id if villas.list.has(id) else "villa_cedres"]
			if not VillaSide.night(g.clock.hour):
				g._debug_command(["time 23"])
			for q: String in ["picks", "scope"]:
				if not p.tools.has(q):
					p.tools.append(q)
			var spot := arg.get_slice(" ", 1) if arg.contains(" ") else ""
			if spot == "":
				p.pos2 = v.h.street + Vector2(0, 0.6)
				g.camera.snap(p.pos2)
				return
			p.pos2 = {"in": v.h.landing - Vector2(0, 1.2), "keypad": villas.at(v, v.s.keypad) + Vector2(0, 0.7), "bed": villas.at(v, [(v.s.beds[0] as Array)[2] + 1.4, 3.4]),
				"painting": villas.at(v, v.s.painting) + Vector2(0, 1.2), "safe": villas.at(v, v.s.safe) + Vector2(0, 0.2)}.get(spot, v.h.landing)
			g.halls.settle(v.h, true)
		"off":
			reset()
