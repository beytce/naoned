class_name Smuggling
extends RefCounted
## La contrebande du port (étape 22), la nuit : conteneurs marqués que l'on force, caisses que l'on porte à la
## main et que l'on charge dans un véhicule ou un bateau, douaniers à pied et en vedette, missions des
## Chapeaux-Melon. Logique seule : SmugglingView affiche, PortGame relie au jeu. Lieux : « smuggle » de
## data/zones/port.gd ; réglages : data/contraband.gd.

const DATA := preload("res://data/contraband.gd")
const CUSTOMS_LOOK: Dictionary = Npc.LOOKS.CUSTOMS

var world: ZoneWorld
var npcs: NpcManager
var police: Police
var data: Dictionary
var rng := RandomNumberGenerator.new()
## Caisses posées par terre : {id, good, pos, ry, job}. Dans un véhicule : v.cargo (Array de {good, job}).
var crates: Array[Dictionary] = []
## Conteneurs que l'on peut forcer : {i, pos (devant les portes), dir, good, state ("", "shut", "open")}.
var boxes: Array[Dictionary] = []
## Douaniers à pied : {n, route, leg, notice, noise}.
var guards: Array[Dictionary] = []
## La vedette des douanes et l'endroit où elle va.
var cutter: Boat
var _leg := 0
var _lost := 0.0
var _hold := 0.0
var _shoot := 0.0
## Geste en cours : {t, total, pos, text, box ou hangar}.
var work := {}
## Mission en cours : le dictionnaire de Jobs.active ({} : aucune).
var job := {}
## Conteneurs vidés (« box_i ») : la liste d'attente des boulots, sauvegardée et décomptée avec elle.
var waits := {}
## Marins de quart sur le cargo (tenus à jour par PortGame) et caisses laissées sur son pont la nuit.
var sailors: Array = []
var harbor: Harbor
var night := false
var _next := 0
var _serial := 7000


func _init(w: ZoneWorld, n: NpcManager, p: Police) -> void:
	world = w
	npcs = n
	police = p
	rng.randomize()
	data = w.zone.get("port", {}).get("smuggle", {})
	for i in data.get("boxes", []).size():
		var b: Array = data.boxes[i]
		boxes.append({"i": i, "pos": Vector2(b[0], b[1]), "dir": Vector2.from_angle(deg_to_rad(float(b[2]))), "good": "", "state": ""})


static func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


func pick_good() -> String:
	var total := 0
	for g in DATA.GOODS:
		total += int(DATA.GOODS[g].weight)
	var r := rng.randi() % total
	for g: String in DATA.GOODS:
		r -= int(DATA.GOODS[g].weight)
		if r < 0:
			return g
	return "cigarettes"


# ————————————————————————— Caisses —————————————————————————

func add_crate(good: String, at: Vector2, is_job := false) -> Dictionary:
	_next += 1
	var c := {"id": _next, "good": good, "pos": at, "ry": rng.randf() * TAU, "job": is_job}
	crates.append(c)
	return c


static func room_of(v: Vehicle) -> int:
	return int(DATA.ROOM.get(v.style, 0)) - v.cargo.size()


static func hull_distance(v: Vehicle, p: Vector2) -> float:
	var q := v.to_local2(p)
	return Vector2(maxf(0.0, absf(q.x) - v.spec.length / 2.0), maxf(0.0, absf(q.y) - v.spec.width / 2.0)).length()


## « la caisse de cigarettes », « le tableau ».
static func thing(good: String) -> String:
	return String(DATA.GOODS[good].get("thing", "la caisse " + String(DATA.GOODS[good].of)))


func _near_crate(p: Vector2) -> Dictionary:
	var best := {}
	var bd := 1.5
	for c in crates:
		var d: float = c.pos.distance_to(p)
		if d < bd:
			bd = d
			best = c
	return best


## Le véhicule où charger (portée des bras ; un bateau, depuis le quai). need : il faut de la place.
func _near_hold(p: Vector2, vehicles: Array[Vehicle], need: bool) -> Vehicle:
	var best: Vehicle = null
	var bd := INF
	for v in vehicles:
		if v.wrecked or v.occupied or not v.driver.is_empty() or absf(v.speed) > 1.0 or int(DATA.ROOM.get(v.style, 0)) == 0:
			continue
		if (room_of(v) <= 0) if need else v.cargo.is_empty():
			continue
		var d := hull_distance(v, p)
		var reach := 4.2 if v is Boat else 1.5
		if d < reach and d < bd:
			bd = d
			best = v
	return best


## Derrière le véhicule (ou n'importe où à côté d'un bateau) : on peut reprendre une caisse.
func _unload_from(p: Vector2, vehicles: Array[Vehicle]) -> Vehicle:
	var v := _near_hold(p, vehicles, false)
	if v == null or v is Boat:
		return null
	return v if v.to_local2(p).x < -v.spec.length / 2.0 + 0.2 else null


## Ce que ferait le bouton d'action, à pied : {what, label, text, …} ou {}.
func choice(player: Player, vehicles: Array[Vehicle]) -> Dictionary:
	if player.vehicle or not player.alive or not work.is_empty() or data.is_empty():
		return {}
	var p := player.pos2
	if player.carrying != "":
		var v := _near_hold(p, vehicles, true)
		if v:
			return {"what": "load", "v": v, "label": "Charger", "text": "Charger %s dans %s (%d/%d)" % [thing(player.carrying), v.label, v.cargo.size() + 1, int(DATA.ROOM[v.style])]}
		return {"what": "drop", "label": "Poser", "text": "Poser %s" % thing(player.carrying)}
	var c := _near_crate(p)
	if not c.is_empty():
		return {"what": "take", "crate": c, "label": "Prendre", "text": "Prendre %s" % thing(c.good)}
	for b in boxes:
		if b.state == "shut" and b.pos.distance_to(p) < 1.9:
			return {"what": "force", "box": b, "label": "Forcer", "text": "Forcer le conteneur au pied-de-biche" if player.tools.has("crowbar") else "Conteneur cadenassé (il faut un pied-de-biche)"}
	var u := _unload_from(p, vehicles)
	if u:
		return {"what": "unload", "v": u, "label": "Décharger", "text": "Sortir une caisse (%d à bord)" % u.cargo.size()}
	return {}


## Fait le geste. Renvoie des événements ({kind: "toast"|"sound", …}).
func act(player: Player, vehicles: Array[Vehicle]) -> Array:
	var c := choice(player, vehicles)
	match String(c.get("what", "")):
		"load":
			(c.v as Vehicle).cargo.append({"good": player.carrying, "job": player.get_meta("crate_job", false)})
			player.carrying = ""
			return [{"kind": "sound", "name": "punch", "db": -16.0}]
		"drop":
			put_down(player)
		"take":
			crates.erase(c.crate)
			player.carrying = c.crate.good
			player.set_meta("crate_job", c.crate.job)
			if c.crate.has("ship"):
				for n in sailors:
					# Un marin le voit faire : il donne l'alerte par radio.
					if is_instance_valid(n) and n.pos2.distance_to(player.pos2) < 8.0 and absf(angle_difference(n.facing, (player.pos2 - n.pos2).angle())) < 1.1:
						n.say("Hé ! Repose ça ! Au voleur !", 2.5, true)
						return [{"kind": "alarm", "crime": DATA.GOODS[c.crate.good].crime, "pos": player.pos2}]
		"unload":
			var item: Dictionary = (c.v as Vehicle).cargo.pop_back()
			player.carrying = item.good
			player.set_meta("crate_job", item.job)
		"force":
			player.facing = (-(c.box.dir as Vector2)).angle()
			if not player.tools.has("crowbar"):
				return [{"kind": "toast", "text": "Cadenassé. La Fouine vend des pieds-de-biche.", "time": 2.5}]
			work = {"t": 0.0, "total": DATA.FORCE_TIME, "pos": player.pos2, "text": "Tu forces le conteneur…", "box": c.box}
	return []


## Pose la caisse portée aux pieds du joueur (ou un peu à côté, sur du sol libre).
func put_down(player: Player) -> void:
	if player.carrying == "":
		return
	var at := player.pos2 + Vector2.from_angle(player.facing) * 0.7
	if world.blocked(at, 0.2):
		at = player.pos2
	var c := add_crate(player.carrying, at, player.get_meta("crate_job", false))
	if not is_nan(player.deck_y):
		c.pos = player.pos2
		c.y = player.deck_y
		c.ship = true
	player.carrying = ""


## Monter dans un véhicule avec une caisse : elle va dans le coffre s'il y a de la place, sinon elle reste là.
func board(player: Player, v: Vehicle) -> void:
	if player.carrying == "":
		return
	if room_of(v) > 0:
		v.cargo.append({"good": player.carrying, "job": player.get_meta("crate_job", false)})
		player.carrying = ""
	else:
		put_down(player)


## Arrêté ou K.-O. : ce qu'il portait (et ce que son véhicule contenait, s'il est arrêté) est perdu.
func confiscate(player: Player, v: Vehicle) -> int:
	var lost := int(player.carrying != "")
	player.carrying = ""
	if v:
		lost += v.cargo.size()
		v.cargo.clear()
	work = {}
	return lost


# ————————————————————————— Revente —————————————————————————

## Ce que le receleur peut acheter : {count, pay, parts: {good: nombre}} (caisses en main ou garées tout près).
func offer(player: Player, vehicles: Array[Vehicle], at: Vector2) -> Dictionary:
	var out := {"count": 0, "pay": 0, "parts": {}}
	for e in _sellable(player, vehicles, at):
		out.count += 1
		out.pay += int(DATA.GOODS[e.good].value)
		out.parts[e.good] = int(out.parts.get(e.good, 0)) + 1
	return out


func _sellable(player: Player, vehicles: Array[Vehicle], at: Vector2) -> Array:
	var out := []
	if player.carrying != "" and not player.get_meta("crate_job", false):
		out.append({"good": player.carrying, "v": null})
	for v in vehicles:
		if v.pos2.distance_to(at) < (DATA.SELL_NEAR_BOAT if v is Boat else DATA.SELL_NEAR):
			for item: Dictionary in v.cargo:
				if not item.job:
					out.append({"good": item.good, "v": v, "item": item})
	return out


func sell(player: Player, vehicles: Array[Vehicle], at: Vector2) -> int:
	var pay := 0
	for e in _sellable(player, vehicles, at):
		pay += int(DATA.GOODS[e.good].value)
		if e.v == null:
			player.carrying = ""
		else:
			(e.v as Vehicle).cargo.erase(e.item)
	return pay


# ————————————————————————— Missions —————————————————————————

func can_start(by: String) -> bool:
	return not data.is_empty() and job.is_empty() and data.has(by)


## Prépare une livraison : les caisses, le véhicule (add_van : crée la camionnette), la destination.
func start_job(by: String, add_van: Callable) -> Dictionary:
	var spot: Dictionary = data[by]
	var good := pick_good()
	var g: Dictionary = DATA.GOODS[good]
	var drops: Array = spot.drops
	var d: Array = _place(drops[rng.randi() % drops.size()])
	for k in int(DATA.JOB.count):
		var p := _v(spot.pile[k % spot.pile.size()])
		add_crate(good, p, true)
	if by == "van" and add_van.is_valid():
		add_van.call(spot.vehicle)
	var pay: float = float(g.job) * (float(DATA.JOB.boat_bonus) if by == "boat" else 1.0)
	return {"kind": "smuggle", "by": by, "good": good, "total": int(DATA.JOB.count), "target": Vector2(d[1], d[2]), "place": d[0],
		"time_left": float(DATA.JOB.time), "pay": int(snappedf(pay, 10.0)), "offer": DATA.JOB[by] % [g.of, d[0]]}


## Un lieu : [nom, x, y] tel quel, ou le nom d'un point de livraison de la ville.
func _place(d: Variant) -> Array:
	if d is Array:
		return d
	for p: Dictionary in world.zone.jobs.drops:
		if p.name == d:
			return [p.name, p.x, p.y]
	return [d, 0.0, 0.0]


## Caisses de la mission : {ground, held, loaded (dans v), v}.
func job_state(player: Player, vehicles: Array[Vehicle]) -> Dictionary:
	var out := {"ground": 0, "held": int(player.carrying != "" and player.get_meta("crate_job", false)), "loaded": 0, "v": null}
	for c in crates:
		out.ground += int(c.job)
	for v in vehicles:
		var n := v.cargo.filter(func(i): return i.job).size()
		if n > 0:
			out.loaded += n
			if out.v == null or n > (out.v as Vehicle).cargo.size():
				out.v = v
	return out


## Où aller : la caisse suivante, le véhicule à charger, puis la destination.
func job_target(player: Player, vehicles: Array[Vehicle]) -> Vector2:
	var s := job_state(player, vehicles)
	if s.held > 0:
		if s.v:
			return (s.v as Vehicle).pos2
		var best := Vector2.INF
		var bd := INF
		for v in vehicles:
			var fits := (v is Boat) if job.by == "boat" else (v.has_meta("smuggle_van"))
			if fits and room_of(v) > 0 and v.pos2.distance_to(player.pos2) < bd:
				bd = v.pos2.distance_to(player.pos2)
				best = v.pos2
		return best
	if s.ground > 0:
		var best := Vector2.INF
		for c in crates:
			if c.job and (best == Vector2.INF or c.pos.distance_to(player.pos2) < best.distance_to(player.pos2)):
				best = c.pos
		return best
	if s.v and player.vehicle != s.v:
		return (s.v as Vehicle).pos2
	return job.target


## La mission avance-t-elle ? "" (en cours), "done" ou la raison de l'échec.
func check_job(player: Player, vehicles: Array[Vehicle]) -> String:
	var s := job_state(player, vehicles)
	if s.ground + s.held + s.loaded < int(job.total):
		return "Des caisses sont perdues : les Chapeaux-Melon n'apprécient pas."
	var v: Vehicle = s.v
	if v and v.cargo.filter(func(i): return i.job).size() >= int(job.total) and player.vehicle == v and absf(v.speed) < 1.5 \
			and v.pos2.distance_to(job.target) < (16.0 if v is Boat else 9.0):
		return "done"
	return ""


## Fin de la mission : ses caisses disparaissent (livrées, ou reprises par le gang).
func end_job(vehicles: Array[Vehicle], player: Player) -> void:
	job = {}
	crates = crates.filter(func(c): return not c.job)
	for v in vehicles:
		v.cargo = v.cargo.filter(func(i): return not i.job)
	if player.carrying != "" and player.get_meta("crate_job", false):
		player.carrying = ""


# ————————————————————————— Chaque tour —————————————————————————

static func is_night(hour: float) -> bool:
	return DayClock.open_at(hour, DATA.NIGHT)


func update(delta: float, player: Player, vehicles: Array[Vehicle], hour: float, port_near: bool) -> Array:
	var events := []
	if data.is_empty():
		return events
	var was := night
	night = is_night(hour)
	if night and not was:
		_mark_boxes()
	if harbor and not harbor.docked(0):
		crates = crates.filter(func(c): return not c.has("ship"))
	if was and not night:
		for b in boxes:
			b.merge({"state": "", "good": ""}, true)
	_work(delta, player, events)
	_guards(delta, player, port_near, events)
	_cutter(delta, player, events)
	# Caisses abandonnées loin : elles ne traînent pas pour toujours.
	if crates.size() > 24:
		for c in crates:
			if not c.job and c.pos.distance_to(player.pos2) > 150.0:
				crates.erase(c)
				break
	return events


## La nuit tombe : quelques conteneurs sont marqués à la craie.
func _mark_boxes() -> void:
	var free := boxes.filter(func(b): return float(waits.get("box_%d" % b.i, 0.0)) <= 0.0)
	free.shuffle()
	for k in mini(DATA.BOXES, free.size()):
		free[k].good = pick_good()
		free[k].state = "shut"
	# Deux caisses de valeur sur la plage avant du cargo, dans le dos du marin de quart.
	if harbor and harbor.docked(0) and float(waits.get("deck", 0.0)) <= 0.0:
		for at: Vector2 in [Vector2(32.6, 3.2), Vector2(33.6, 2.5)]:
			var c := add_crate(["fakes", "guns"][rng.randi() % 2], harbor.to_world(0, at))
			c.y = float(harbor.ships[0].def.plank)
			c.ship = true
		waits["deck"] = DATA.BOX_WAIT


func _work(delta: float, player: Player, events: Array) -> void:
	if work.is_empty():
		return
	if player.vehicle or not player.alive or player.stun_time > 0.0 or player.pos2.distance_to(work.pos) > 1.2:
		work = {}
		events.append({"kind": "toast", "text": "Interrompu.", "time": 1.2})
		return
	work.t = float(work.t) + delta
	if work.t < float(work.total):
		return
	var done := work
	work = {}
	events.append({"kind": "sound", "name": "crash", "db": -8.0})
	_noise(player.pos2)
	if done.has("hangar"):
		done.hangar.forced = true
		events.append({"kind": "crime", "crime": "burglary", "pos": player.pos2})
		return
	var b: Dictionary = done.box
	b.state = "open"
	waits["box_%d" % b.i] = DATA.BOX_WAIT
	var side: Vector2 = b.dir.orthogonal()
	for k in DATA.BOX_CRATES:
		add_crate(b.good, b.pos + b.dir * 0.3 + side * (k - 1) * 0.72)
	events.append({"kind": "crime", "crime": "burglary", "pos": b.pos})
	events.append({"kind": "toast", "text": "%d caisses %s. Charge-les, La Fouine les rachète." % [DATA.BOX_CRATES, DATA.GOODS[b.good].of], "time": 3.5})


func _noise(p: Vector2) -> void:
	for g in guards:
		if is_instance_valid(g.n) and (g.n as Npc).pos2.distance_to(p) < DATA.HEARING:
			g.noise = p
			g.heard = 7.0


## Ce que le joueur a de louche en ce moment : la marchandise la plus grave qu'il transporte ("" : rien).
func _hot(player: Player) -> String:
	var best := ""
	var list := []
	if player.carrying != "":
		list.append(player.carrying)
	if player.vehicle:
		for i: Dictionary in player.vehicle.cargo:
			list.append(i.good)
	if work.has("box"):
		list.append(work.box.good)
	for g: String in list:
		if best == "" or int(DATA.GOODS[g].value) > int(DATA.GOODS[best].value):
			best = g
	return best


func _caught(who: Npc, good: String, at: Vector2, events: Array) -> void:
	if who:
		who.say(who.pick_line(DATA.LINES.halt), 2.4, true)
		who.state = Npc.State.CHASE
	police.alarm(DATA.GOODS[good].crime, at)
	events.append({"kind": "toast", "text": "La douane t'a repéré !", "time": 2.5})
	events.append({"kind": "sound", "name": "port_beep", "db": -4.0})


# ————————————————————————— Douaniers à pied —————————————————————————

func _guards(delta: float, player: Player, near: bool, events: Array) -> void:
	var on := night and near
	if on and guards.is_empty():
		for r: Array in data.patrols:
			_serial += 1
			var n := npcs.add_officer(_v(r[0]), _serial, true, CUSTOMS_LOOK, "Douanier")
			n.set_meta("customs", true)
			n.set_meta("worker", true)
			n.state = Npc.State.WORK
			guards.append({"n": n, "route": r, "leg": 1, "notice": 0.0, "noise": Vector2.INF, "heard": 0.0, "stuck": 0.0})
	for g in guards.duplicate():
		var n = g.n
		if not is_instance_valid(n) or not n.alive:
			# Il ne sera pas remplacé avant qu'on revienne au port.
			if not on:
				guards.erase(g)
			continue
		if not on and n.state != Npc.State.CHASE:
			npcs.remove(n)
			guards.erase(g)
			continue
		if n.state == Npc.State.WALK or n.state == Npc.State.IDLE:
			n.state = Npc.State.WORK
			n.say(n.pick_line(DATA.LINES.calm), 2.0)
		if n.state != Npc.State.WORK:
			g.notice = 0.0
			continue
		_patrol(g, n, delta)
		_look(g, n, delta, player, events)


func _patrol(g: Dictionary, n: Npc, delta: float) -> void:
	var to := _v(g.route[g.leg % g.route.size()])
	g.heard = maxf(0.0, float(g.heard) - delta)
	var speed := 1.35
	if g.heard > 0.0:
		if g.noise.distance_to(n.pos2) > 2.0 and world.clear_path(n.pos2, g.noise, 0.3):
			to = g.noise
			speed = 2.4
		if not g.has("told"):
			g.told = true
			n.say(n.pick_line(DATA.LINES.hear), 2.0, true)
	else:
		g.erase("told")
	var rel := to - n.pos2
	if rel.length() < 0.6 and g.heard <= 0.0:
		g.leg += 1
	var want := rel.normalized() * speed if rel.length() > 0.5 else Vector2.ZERO
	n.vel2 = n.vel2.lerp(want, 1.0 - exp(-8.0 * delta))
	if want != Vector2.ZERO:
		n.facing = rotate_toward(n.facing, want.angle(), 4.0 * delta)
	n.step_move(delta)
	# Coincé (un chariot en travers) : il passe à l'étape suivante.
	g.stuck = float(g.stuck) + delta if want != Vector2.ZERO and Vector2(n.velocity.x, n.velocity.z).length() < 0.3 else 0.0
	if g.stuck > 2.0:
		g.stuck = 0.0
		g.leg += 1


## La lampe du douanier éclaire devant lui : il voit une caisse dans les bras, un conteneur qu'on force, un
## véhicule chargé qui passe tout près.
func _look(g: Dictionary, n: Npc, delta: float, player: Player, events: Array) -> void:
	var hot := _hot(player)
	var sees := false
	if hot != "" and player.alive and is_nan(player.deck_y):
		var rel := player.pos2 - n.pos2
		var reach := DATA.CAR_SIGHT if player.vehicle else DATA.SIGHT
		var front := absf(angle_difference(n.facing, rel.angle())) < DATA.HALF_ANGLE
		sees = (rel.length() < reach and front or rel.length() < DATA.CLOSE) and world.clear_sight(n.pos2, player.pos2)
	g.notice = float(g.notice) + delta if sees else maxf(0.0, float(g.notice) - delta)
	if g.notice >= DATA.NOTICE:
		g.notice = 0.0
		_caught(n, hot, player.pos2, events)


# ————————————————————————— La vedette des douanes —————————————————————————

## La nuit elle patrouille dans la baie ; elle prend en chasse un bateau chargé (ou recherché).
func _cutter(delta: float, player: Player, events: Array) -> void:
	police.eyes.clear()
	if cutter == null or not is_instance_valid(cutter) or cutter.occupied:
		return
	if cutter.sinking >= 0.0:
		cutter.driver = {}
		return
	var prey: Boat = player.vehicle as Boat
	var chase := prey != null and police.stars > 0 and player.alive and cutter.pos2.distance_to(prey.pos2) < 260.0
	cutter.siren = chase
	if not night and not chase:
		if cutter.driver.is_empty():
			return
		if cutter.pos2.distance_to(cutter.base) < 7.0:
			cutter.moor()
			return
		_steer(cutter.base, 7.0)
		return
	if cutter.driver.is_empty():
		cutter.driver = Npc.LOOKS.officer(77, CUSTOMS_LOOK)
	if not chase:
		_hold = 0.0
		var to := _v(data.sea_patrol[_leg % data.sea_patrol.size()])
		if cutter.pos2.distance_to(to) < 14.0:
			_leg += 1
		_steer(to, 7.0)
		var hot := _hot(player)
		if prey and hot != "":
			var rel := prey.pos2 - cutter.pos2
			var front := absf(angle_difference(cutter.heading, rel.angle())) < 0.6
			if (rel.length() < DATA.BOAT_SIGHT and front or rel.length() < DATA.BOAT_CLOSE) and world.clear_sight(cutter.pos2, prey.pos2):
				cutter.say("Douanes ! Stoppez vos machines !", 3.0)
				_caught(null, hot, prey.pos2, events)
		return
	var d := cutter.pos2.distance_to(prey.pos2)
	var sees := d < 75.0 and world.clear_sight(cutter.pos2, prey.pos2)
	if sees:
		police.eyes.append(cutter.pos2)
	# Elle vise un peu devant, et se met bord à bord sans éperonner.
	var goal := (prey.pos2 + prey.drift * clampf(d / 18.0, 0.0, 2.0)) if sees else police.last_known
	_steer(goal, 18.0 if d > 16.0 else maxf(prey.speed + 1.5, 2.0))
	_shoot -= delta
	if sees and police.stars >= Police.RULES.POLICE_GUN_FROM and d < 26.0 and _shoot <= 0.0:
		_shoot = 1.5
		var hit := rng.randf() < 0.45
		if hit:
			prey.shot(12.0)
		events.append({"kind": "shot", "from": cutter.pos2, "to": prey.pos2 if hit else prey.pos2 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))})
	_hold = _hold + delta if hull_distance(prey, cutter.pos2) < 7.5 and absf(prey.speed) < 2.0 else maxf(0.0, _hold - delta)
	if _hold > 1.6:
		_hold = 0.0
		events.append({"kind": "busted"})


## Barre vers un point, en contournant la terre par les points de passage de la baie.
func _steer(to: Vector2, cruise: float) -> void:
	var aim := to
	if not _open_water(cutter.pos2, to):
		var best := INF
		for q: Array in data.sea_patrol:
			var p := _v(q)
			var cost := cutter.pos2.distance_to(p) * 0.6 + p.distance_to(to)
			if cost < best and cutter.pos2.distance_to(p) > 12.0 and _open_water(cutter.pos2, p):
				best = cost
				aim = p
	var diff := angle_difference(cutter.heading, (aim - cutter.pos2).angle())
	var want := cruise * clampf(1.2 - absf(diff) * 0.7, 0.25, 1.0)
	if cutter.pos2.distance_to(to) < 12.0:
		want = minf(want, 4.0)
	var throttle := clampf((want - cutter.speed) * 0.5, -1.0, 1.0)
	# Nez contre un quai : marche arrière.
	if absf(cutter.speed) < 0.4 and cutter.impact > 0.02 and cutter.pos2.distance_to(to) > 16.0:
		_lost = 1.6
	if _lost > 0.0:
		_lost -= 1.0 / 60.0
		throttle = -1.0
		diff = -diff
	cutter.ai_controls = {"throttle": throttle, "steer": clampf(diff * 2.0, -1.0, 1.0), "handbrake": false}


func _open_water(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 5.0))
	for i in steps + 1:
		if not world.is_sea(a.lerp(b, float(i) / steps)):
			return false
	return true


func progress() -> Array:
	return [] if work.is_empty() else [work.text, clampf(float(work.t) / float(work.total), 0.0, 1.0)]
