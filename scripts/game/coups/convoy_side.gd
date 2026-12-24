class_name ConvoySide
extends RefCounted
## La tournée du fourgon blindé (étape 41, lot D) : quand il passe et devant quelle banque, ce que le joueur fait à ses portes
## (clés prises sur un convoyeur, perceuse, charge) et les sacs qu'il emporte. Réglages : data/coups.gd.

const DATA := preload("res://data/coups.gd")
const D := DATA.CONVOY
const DAY := Heists.DAY

var g: Node
var p: Player
var rng := RandomNumberGenerator.new()
var unit: ConvoyUnit
## Secondes avant qu'un nouveau fourgon tourne (on vient de le dévaliser).
var wait := 0.0
## Tournée connue (on l'a vu au travail) ; arrêts déjà faits aujourd'hui.
var known := false
var done := {}
var keys := false
## Travail en cours aux portes : {kind, t, need, at, van}.
var work := {}
## Charge posée : {van, t, node}. Sacs par terre : {at, node, value}.
var fuse := {}
var bags: Array[Dictionary] = []
var _racks := {}
var _hour := -1.0


func _init(game: Node) -> void:
	g = game
	p = game.player
	rng.randomize()


## Une étape de la tournée : où est la porte de cette banque.
func stop_of(id: String) -> Dictionary:
	var h: Dictionary = g.world.halls.behind(id)
	if h.is_empty():
		return {}
	var out: Vector2 = h.shell.door_outside
	return {"id": id, "door": out + Vector2(0, 0.5), "entry": out - Vector2(0, 1.3), "name": String(h.it.def.name)}


## La porte de sa prochaine étape (demain matin s'il a fini sa tournée).
func next_stop() -> Vector2:
	for r: Array in D.round:
		if g.clock.hour < float(r[1]) + float(D.window):
			return stop_of(r[0]).get("door", Vector2.INF)
	return stop_of(D.round[0][0]).get("door", Vector2.INF)


## [banque, suivante] de l'heure qu'il est, ou [].
func due(hour: float) -> Array:
	for i in D.round.size():
		var r: Array = D.round[i]
		if hour >= r[1] and hour < float(r[1]) + float(D.window):
			return [r[0], D.round[i + 1][0] if i + 1 < D.round.size() else ""]
	return []


func physics(delta: float) -> void:
	wait = maxf(0.0, wait - delta)
	var hour: float = g.clock.hour
	if hour < _hour:
		done.clear()
	_hour = hour
	if unit:
		unit.run(delta)
		if not known and unit.phase == "work" and p.pos2.distance_to(unit.v.pos2) < 34.0:
			known = true
			g.hud.notify("Tournée du fourgon notée : téléphone, onglet Coups.", Color("#3e7f9f"))
		if unit.over:
			if unit.alert and is_instance_valid(unit.v):
				wait = maxf(wait, float(D.days) * DAY)
			unit.clean()
			unit = null
	elif wait <= 0.0 and g._interior == null and not g.races.busy() and g.police.stars == 0:
		var now := due(hour)
		if not now.is_empty() and not done.has(now[0]):
			var b := stop_of(now[0])
			if not b.is_empty() and p.pos2.distance_to(b.door) < float(D.near):
				start(now[0], String(now[1]))
	_at_work(delta)
	_burn(delta)


## Le fourgon se met en route vers cette banque. Faux : aucune rue ne convient (on réessaiera).
func start(id: String, next: String) -> bool:
	var u := ConvoyUnit.new()
	u.g = g
	u.p = p
	u.side = g.streets
	u.rescue = g.rescue
	u.rng.randomize()
	if not u.send_to(stop_of(id), stop_of(next) if next != "" else {}):
		return false
	unit = u
	done[id] = true
	return true


# ————————————————————————— Aux portes —————————————————————————

func _back(v: Vehicle, off := 0.7) -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + off)


## Un fourgon arrêté dont on touche les portes, encore plein.
func _near_van() -> Vehicle:
	for v: Vehicle in g.vehicles:
		if v.style == "blinde" and int(v.get_meta("bags", 0)) > 0 and absf(v.speed) < 0.4 and not v.burnt and v.driver.is_empty() and p.pos2.distance_to(_back(v)) < 1.5:
			if unit and unit.v == v and not unit.alert:
				continue
			return v
	return null


## Un convoyeur à terre qui a encore les clés.
func _near_body() -> Npc:
	if keys or unit == null and _bodies.is_empty():
		return null
	for n: Npc in g.npcs.npcs:
		if n.has_meta("convoy_keys") and n.state in [Npc.State.KNOCKED, Npc.State.DEAD] and n.pos2.distance_to(p.pos2) < 1.4:
			return n
	return null


var _bodies: Array = []


func _near_bag() -> Dictionary:
	for b in bags:
		if p.pos2.distance_to(b.at) < 1.3:
			return b
	return {}


func context() -> Array:
	if p.vehicle or not p.alive or p.stun_time > 0.0 or p.carrying != "" or not work.is_empty():
		return []
	if not _near_bag().is_empty():
		return ["Ramasser", "Ramasser le sac de billets"]
	if _near_body():
		return ["Fouiller", "Prendre les clés du fourgon"]
	var v := _near_van()
	if v == null:
		return []
	if v.get_meta("open", false):
		return ["Vider", "Prendre un sac (%d)" % int(v.get_meta("bags"))]
	if not fuse.is_empty():
		return []
	if keys:
		return ["Ouvrir", "Ouvrir avec les clés"]
	if p.tools.has("charge"):
		return ["Charge", "Poser la charge sur les portes"]
	if p.tools.has("drill"):
		return ["Percer", "Percer la serrure du fourgon"]
	return ["Fermé", "Il faut les clés d'un convoyeur, une perceuse ou une charge"]


func action() -> bool:
	var c := context()
	if c.is_empty():
		return false
	var m := p.model.hands()
	var b := _near_bag()
	if not b.is_empty():
		_face(b.at)
		bags.erase(b)
		m.begin("grab", _at(b.at, 0.15), func() -> void:
			if is_instance_valid(b.node):
				(b.node as Node3D).queue_free()
			_take(int(b.value), b.at))
		return true
	var n := _near_body()
	if n:
		_face(n.pos2)
		m.begin("stoop", _at(n.pos2, 0.2), func() -> void:
			keys = true
			g.sound.play("cuffs", -10.0)
			g.hud.toast("Tu as les clés du fourgon.", 2.0))
		return true
	var v := _near_van()
	_face(v.pos2)
	p.vel2 = Vector2.ZERO
	if v.get_meta("open", false):
		v.model.pop_boot()
		v.set_meta("bags", int(v.get_meta("bags")) - 1)
		m.begin("grab", _at(_back(v, -0.2), 0.9), func() -> void: _take(rng.randi_range(D.bag[0], D.bag[1]), v.pos2))
		return true
	match String(c[0]):
		"Fermé":
			g.hud.toast("%s." % c[1], 2.6)
		"Charge":
			p.tools.erase("charge")
			m.begin("grab", _at(_back(v, 0.0), 1.2), func() -> void: _set_charge(v))
		_:
			work = {"kind": "drill" if c[0] == "Percer" else "keys", "t": 0.0, "need": D.drill if c[0] == "Percer" else D.keys, "at": p.pos2, "van": v, "hum": 0.0}
			m.work = "drill" if c[0] == "Percer" else "pick"
	return true


func _face(to: Vector2) -> void:
	if to.distance_to(p.pos2) > 0.05:
		p.facing = (to - p.pos2).angle()


func _at(q: Vector2, up: float) -> Vector3:
	return Vector3(q.x, g._ground_at(q) + up, q.y)


func _take(value: int, at: Vector2) -> void:
	var got := p.add_loot("cash", value)
	g.sound.play("bag_drop", -8.0, 0.06)
	g.effects.twinkle(at, g._ground_at(at) + 0.6)
	if got < value:
		g.hud.toast("Ton sac est plein.", 2.0)
	else:
		g.hud.toast("+%d € dans le sac" % got, 1.6)
	g.coups.won("convoy", got)


## Un sac par terre (lâché par le convoyeur).
func drop_bag(at: Vector2) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = g.streets.mesh("cp_money_bag_0")
	mi.material_override = g._decor.held_material()
	mi.position = _at(at, 0.2)
	mi.rotation = Vector3(PI / 2.2, rng.randf() * TAU, 0)
	g.add_child(mi)
	bags.append({"at": at, "node": mi, "value": rng.randi_range(D.bag[0], D.bag[1]), "t": 0.0})
	g.city_audio.play_at("bag_drop", at, -8.0, p.pos2, 30.0)


func _at_work(delta: float) -> void:
	for b in bags.duplicate():
		b.t = float(b.t) + delta
		if b.t > 90.0 and not ViewFrame.shows(b.at):
			bags.erase(b)
			(b.node as Node3D).queue_free()
	if work.is_empty():
		return
	var v: Vehicle = work.van
	if not is_instance_valid(v) or not p.alive or p.vehicle or p.stun_time > 0.0 or p.pos2.distance_to(work.at) > 0.5 or absf(v.speed) > 0.5:
		quit()
		return
	work.t = float(work.t) + delta
	work.hum = float(work.hum) - delta
	if work.kind == "drill" and float(work.hum) <= 0.0:
		work.hum = 0.5
		g.city_audio.play_at("car_scrape", v.pos2, -16.0, p.pos2, 26.0)
		g.effects.sparks(_back(v, 0.1), g._ground_at(v.pos2) + 0.9, 0.2)
		Controls.rumble(0.3, 0.15, 0.4)
	if float(work.t) >= float(work.need):
		quit()
		_open(v, false)


func quit() -> void:
	if not work.is_empty():
		work = {}
		p.model.hands().work = ""


func _open(v: Vehicle, blown: bool) -> void:
	v.set_meta("open", true)
	if not blown:
		v.model.pop_boot()
	g.sound.play("vault_open", -8.0)
	g.hud.toast("Les portes sont ouvertes : vide-le !", 2.2)


func _set_charge(v: Vehicle) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = g.streets.mesh("hl_charge_0")
	mi.material_override = g._decor.decor_material()
	g.add_child(mi)
	fuse = {"van": v, "t": float(D.fuse), "node": mi, "beep": 0.0}
	g.hud.toast("Éloigne-toi !", 2.0)


func _burn(delta: float) -> void:
	if fuse.is_empty():
		return
	var v: Vehicle = fuse.van
	fuse.t = float(fuse.t) - delta
	if not is_instance_valid(v):
		(fuse.node as Node3D).queue_free()
		fuse = {}
		return
	fuse.beep = float(fuse.beep) - delta
	if float(fuse.beep) <= 0.0:
		fuse.beep = clampf(float(fuse.t) * 0.22, 0.08, 0.8)
		g.city_audio.play_at("key_beep", v.pos2, -6.0, p.pos2, 40.0)
	if float(fuse.t) > 0.0:
		return
	(fuse.node as Node3D).queue_free()
	fuse = {}
	var at := _back(v, 0.2)
	g.effects.explosion(at, g._ground_at(at))
	g.sound.play("boom", -4.0)
	g._impact(0.05, 0.9)
	for n: Npc in g.npcs.npcs:
		if n.alive and n.pos2.distance_to(at) < 4.0:
			g.npcs.hurt(n, 30.0, at, true)
	if p.vehicle == null and p.pos2.distance_to(at) < 3.6:
		p.hurt(35.0)
		p.stun_time = maxf(p.stun_time, 1.2)
	g.police.crime("explosion", at)
	_open(v, true)
	v.model.pop_boot()


func progress() -> Array:
	if work.is_empty():
		return []
	return [float(work.t) / float(work.need), "Tu perces la serrure…" if work.kind == "drill" else "Tu cherches la bonne clé…"]


func status() -> String:
	if not fuse.is_empty():
		return "Ça saute dans %d s" % ceili(float(fuse.t))
	if unit and unit.alert and unit.phase in ["drive", "leave"] and is_instance_valid(unit.v) and unit.v.pos2.distance_to(p.pos2) < 90.0:
		var hurt: float = clampf((Vehicle.MAX_HEALTH - unit.v.health) / float(D.broken), 0.0, 1.0)
		return "Arrête le fourgon : %d %% · pneus %d/%d" % [roundi(hurt * 100.0), unit.v.flat.count(true), int(D.flats)]
	return ""


## Où il est (ou sera), quand on connaît sa tournée.
func marks() -> Array:
	if not known or wait > 0.0:
		return []
	if unit and is_instance_valid(unit.v):
		return [unit.v.pos2]
	var now := due(g.clock.hour + 0.4)
	if now.is_empty() or done.has(now[0]):
		return []
	var b := stop_of(now[0])
	return [] if b.is_empty() else [b.door]


## Le joueur frappe ou tire : le fourgon et ses convoyeurs le prennent pour eux si c'est tout près.
func strike(from: Vector2, traces: Array) -> void:
	if unit == null or not is_instance_valid(unit.v):
		return
	for tr: Array in traces:
		var spots: Array = [unit.v.pos2]
		for c in unit.crew:
			if is_instance_valid(c.npc):
				spots.append((c.npc as Npc).pos2)
		for q: Vector2 in spots:
			if Geometry2D.get_closest_point_to_segment(q, tr[0], tr[1]).distance_to(q) < 3.0 or from.distance_to(q) < 14.0:
				unit.shot_at()
				return


## Les sacs dans la caisse, quand les portes sont ouvertes.
func draw(_delta: float) -> void:
	if unit:
		for c in unit.crew:
			if is_instance_valid(c.npc) and unit.alert:
				(c.npc as Npc).set_meta("convoy_keys", true)
				if not _bodies.has(c.npc):
					_bodies.append(c.npc)
		unit.draw(_delta)
	for v: Vehicle in g.vehicles:
		if v.style != "blinde":
			continue
		if v.get_meta("open", false) and absf(v.speed) < 1.0 and p.pos2.distance_to(v.pos2) < 9.0:
			v.model.pop_boot()
		var k := v.get_instance_id()
		var shown: int = int(v.get_meta("bags", 0)) if v.get_meta("open", false) or unit and unit.v == v else 0
		if not _racks.has(k):
			if shown == 0:
				continue
			var node := Node3D.new()
			for i in 7:
				var mi := MeshInstance3D.new()
				mi.mesh = g.streets.mesh("cp_money_bag_0")
				mi.material_override = g._decor.decor_material()
				mi.position = Vector3(-1.95 + 0.42 * float(i / 3), 1.2 + (0.0 if i < 6 else 0.4), -0.45 + 0.45 * (i % 3))
				mi.rotation.y = i * 1.7
				node.add_child(mi)
			v.model.body.add_child(node)
			_racks[k] = node
		if is_instance_valid(_racks[k]):
			var kids := (_racks[k] as Node3D).get_children()
			for i in kids.size():
				(kids[i] as Node3D).visible = i < shown
	if not fuse.is_empty() and is_instance_valid(fuse.van):
		var v: Vehicle = fuse.van
		(fuse.node as Node3D).global_transform = v.model.body.global_transform * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-float(v.spec.length) / 2.0 - 0.06, 1.3, 0.0))


func reset() -> void:
	quit()
	keys = false
	_bodies.clear()
	if not fuse.is_empty():
		(fuse.node as Node3D).queue_free()
		fuse = {}
	for b in bags:
		(b.node as Node3D).queue_free()
	bags.clear()
	if unit:
		unit.over = true


func to_save() -> Dictionary:
	return {"wait": roundi(wait), "known": known}


func from_save(s: Dictionary) -> void:
	wait = float(s.get("wait", 0.0))
	known = bool(s.get("known", false))
