class_name PortGame
extends RefCounted
## Le port, côté joueur (étape 22) : cabine des grues, pont des navires, petits bateaux, contrebande.
## Relie la logique (PortLife, Harbor, Boat, Smuggling) au jeu, sans grossir game.gd. Le jeu lui passe la
## main en premier pour le bouton d'action (context / action) et l'appelle à chaque tour (physics).

const RULES := preload("res://data/rules.gd")
## Marche sur le pont d'un navire (m/s) et durée de la passerelle.
const DECK_WALK := 2.6
const DECK_RUN := 4.8
const GANGWAY_TIME := 1.5
## Portée pour monter dans un petit bateau, et pour sauter à terre (depuis la coque).
const BOARD_REACH := 4.2
const LAND_REACH := 5.0
## Un bateau abandonné revient à son mouillage quand le joueur est plus loin que ça.
const BOAT_FORGET := 170.0
const SAILORS := ["Le vent se lève. On sera secoués ce soir.", "Touche pas aux amarres, moussaillon.",
	"Trois mois que je n'ai pas vu ma fille. Belle ville, la vôtre.", "Le capitaine dort. Moi, je veille."]
const SAILOR_LOOKS := [
	{"skin": "#c98f66", "shirt": "#2f4a63", "pants": "#3c4048", "hair": "#2a2320", "hair_style": "beanie", "outfit": "coat", "coat": "#2f4a63", "shoes": "#26272b"},
	{"skin": "#8a5a3c", "shirt": "#d9cdb8", "pants": "#4a4f58", "hair": "#1d1a19", "hair_style": "short", "shoes": "#26272b"},
	{"skin": "#e8bf9a", "shirt": "#a8433a", "pants": "#3c4048", "hair": "#8a5a34", "hair_style": "beanie", "shoes": "#26272b"}]

var g
var port: PortLife
var smuggling: Smuggling
var boats: Array[Boat] = []
## Dernier endroit à terre : c'est là que la partie reprend si on quitte à bord.
var last_land := Vector2.ZERO
## À bord d'un navire : {ship, local, phase ("up", "on", "down"), t} ; {} sinon.
var aboard := {}
var _sailors: Array = []
var _told_leave := false
var _voyage := false
var _rescue := false
var _sink_told: Boat
var _yaw_before := 0.0
var _hangar_work := false


func _init(game) -> void:
	g = game
	port = g.port
	smuggling = Smuggling.new(g.world, g.npcs, g.police)
	smuggling.waits = g.jobs.waits
	smuggling.harbor = port.harbor
	g.jobs.add_van = add_van
	g.jobs.smuggling = smuggling
	for def: Dictionary in g.ZONE.get("boats", []):
		var d := def.duplicate()
		d.kind = "boat"
		var b := Boat.new(d)
		b.world = g.world
		b.harbor = port.harbor
		b.model.set_boat(def)
		g.vehicles.append(b)
		g.add_child(b)
		boats.append(b)
		if def.get("customs", false):
			smuggling.cutter = b
	last_land = Vector2(g.ZONE.spawn.x, g.ZONE.spawn.y)


## La liste des attentes a été remplacée (partie relue).
func loaded() -> void:
	smuggling.waits = g.jobs.waits
	last_land = g.player.pos2


## Le joueur est-il porté (cabine, pont) ?
func busy() -> bool:
	return not port.cab.is_empty() or not aboard.is_empty()


# ————————————————————————— Bouton d'action —————————————————————————

## [libellé, phrase] ou [] si rien pour nous. Même ordre que action().
func context() -> Array:
	var p: Player = g.player
	if not port.cab.is_empty():
		var what: String = port.jib_choice() if port.cab.jib else port.gantry_choice(port.cab.crane)
		var thing := "la palette" if port.cab.jib else "le conteneur"
		match what:
			"grab": return ["Accrocher", "Accrocher " + thing]
			"place": return ["Poser", "Poser " + thing]
			"stow": return ["Poser", "Poser la palette dans la cale"]
			"drop": return ["Lâcher", "Lâcher %s (%s va tomber !)" % [thing, "elle" if port.cab.jib else "il"]]
		return []
	if not aboard.is_empty():
		if aboard.phase != "on":
			return []
		var c := smuggling.choice(p, [] as Array[Vehicle])
		if not c.is_empty() and c.what != "drop":
			return [c.label, c.text]
		if _at_gangway():
			return ["Descendre", "Redescendre sur le quai"]
		if not c.is_empty():
			return [c.label, c.text]
		return []
	if p.vehicle is Boat:
		return ["Descendre", "Descendre à terre" if shore_spot(p.vehicle as Boat) != Vector2.INF else "Approche-toi du bord pour descendre"]
	if p.vehicle:
		return []
	var c := smuggling.choice(p, g.vehicles)
	if not c.is_empty() and not (c.what == "drop" and (g.npcs.nearest_talkable(p.pos2) != null or g._nearest_free_vehicle() != null)):
		return [c.label, c.text]
	var b := near_boat()
	if b:
		return ["Monter", "Monter à bord " + _of(b)]
	var i := _near_gangway()
	if i >= 0:
		return ["À bord", "Monter à bord du %s" % port.harbor.ships[i].def.name]
	if not _shut_hangar().is_empty():
		return ["Forcer", "Forcer la porte du hangar au pied-de-biche" if p.tools.has("crowbar") else "Hangar fermé pour la nuit"]
	if g.npcs.nearest_talkable(p.pos2) == null and g._nearest_free_vehicle() == null and p.carrying == "":
		var cab := port.cab_at(p.pos2)
		if not cab.is_empty():
			return ["Conduire", "Monter dans la cabine de la grue"]
	return []


static func _of(v: Vehicle) -> String:
	return v.of_label()


func action() -> bool:
	var p: Player = g.player
	if not port.cab.is_empty():
		var people: Array[Vector2] = []
		for n: Npc in g.npcs.npcs:
			if n.alive and n.visible and n.pos2.distance_to(p.pos2) < 60.0:
				people.append(n.pos2)
		if port.cab.jib:
			port.jib_action(people)
		else:
			port.gantry_action(port.cab.crane, people)
		return true
	if not aboard.is_empty():
		if aboard.phase == "on":
			var c := smuggling.choice(p, [] as Array[Vehicle])
			if _at_gangway() and (c.is_empty() or c.what == "drop"):
				aboard.merge({"phase": "down", "t": 0.0}, true)
			elif not c.is_empty():
				_smuggle_act([] as Array[Vehicle])
		return true
	if p.vehicle is Boat:
		if shore_spot(p.vehicle as Boat) == Vector2.INF:
			g.hud.toast("Trop loin du bord : approche-toi d'un quai, d'une jetée ou de la plage.", 2.5)
		else:
			g._exit_vehicle()
		return true
	if p.vehicle or context().is_empty():
		return false
	var c := smuggling.choice(p, g.vehicles)
	if not c.is_empty() and not (c.what == "drop" and (g.npcs.nearest_talkable(p.pos2) != null or g._nearest_free_vehicle() != null)):
		_smuggle_act(g.vehicles)
		return true
	var b := near_boat()
	if b:
		if b == smuggling.cutter and not b.has_meta("stolen"):
			b.set_meta("stolen", true)
			g.police.crime("steal_police", b.pos2)
		g._enter(b)
		_told_pilot(b)
		return true
	var i := _near_gangway()
	if i >= 0:
		aboard = {"ship": i, "local": port.harbor.gangway_top(i), "phase": "up", "t": 0.0}
		_carry(true)
		_told_leave = false
		return true
	var h := _shut_hangar()
	if not h.is_empty():
		if not p.tools.has("crowbar"):
			g.hud.toast("Fermé. La Fouine vend des pieds-de-biche.", 2.5)
		elif smuggling.work.is_empty():
			smuggling.work = {"t": 0.0, "total": RULES.CROWBAR_TIME, "pos": p.pos2, "text": "Tu forces la porte du hangar…", "hangar": h}
		return true
	var cab := port.cab_at(p.pos2)
	if not cab.is_empty():
		_enter_cab(cab)
		return true
	return false


func _smuggle_act(list: Array[Vehicle]) -> void:
	_events(smuggling.act(g.player, list))


func _told_pilot(b: Boat) -> void:
	if not b.has_meta("told"):
		b.set_meta("told", true)
		g.hud.toast("%s : ça glisse, et ça s'arrête lentement." % b.label.capitalize(), 3.0)


## Le hangar fermé (la nuit) devant lequel se tient le joueur ({} : aucun).
func _shut_hangar() -> Dictionary:
	for h in port.hangars:
		if not h.open and not h.forced and h.slide < 0.1:
			var r: Rect2 = h.gap
			if r.grow(1.8).has_point(g.player.pos2):
				return h
	return {}


# ————————————————————————— Cabine de grue —————————————————————————

func _carry(on: bool) -> void:
	var p: Player = g.player
	p.carried = on
	p.vel2 = Vector2.ZERO
	p.collision_layer = 0 if on else Player.LAYER
	p.collision_mask = 0 if on else 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	if not on:
		p.deck_y = NAN


func _enter_cab(found: Dictionary) -> void:
	port.enter_cab(found)
	_carry(true)
	_yaw_before = g.camera.yaw
	g.camera.turn_by(angle_difference(g.camera.yaw, deg_to_rad(38.0 if not found.jib else 20.0)))
	g.hud.toast("Aux commandes de la grue.", 2.0)


func leave_cab() -> void:
	if port.cab.is_empty():
		return
	port.leave_cab()
	_carry(false)
	g.camera.turn_by(angle_difference(g.camera.yaw, _yaw_before))


func _drive_crane(delta: float) -> void:
	var stick: Vector2 = g.camera.to_map(Controls.move())
	# Monter : gâchette droite ou Espace ; descendre : gâchette gauche ou Maj.
	var up := 1.0 if Controls.attacking() or Input.is_action_pressed("jump") else 0.0
	var down := maxf(Input.get_action_strength("brake"), 1.0 if Input.is_action_pressed("run") else 0.0)
	if port.cab.jib:
		port.drive_jib(delta, stick, up - down)
	else:
		port.drive_gantry(port.cab.crane, delta, stick.y, up - down)
	if Controls.just("horn"):
		leave_cab()


func _crane_events() -> void:
	var list := port.events.duplicate()
	port.events.clear()
	for e: Dictionary in list:
		match String(e.kind):
			"truck":
				g._job_event_if(g.jobs.container_done())
			"broken", "splash":
				g._port_view.drop(e)
				if e.get("pallet", false):
					continue
				var ev: Dictionary = g.jobs.container_broken()
				if ev.is_empty():
					g.hud.toast("Conteneur perdu." if e.kind == "broken" else "Conteneur à la mer.", 2.0)
				else:
					g._job_event(ev)
					if ev.kind == "failed":
						leave_cab()
			"crush":
				for n: Npc in g.npcs.npcs.duplicate():
					if n.alive and n.state != Npc.State.FIXED and n.pos2.distance_to(e.pos) < 0.3:
						g.npcs.hurt(n, 999.0, e.pos, true)


# ————————————————————————— À bord des navires —————————————————————————

func _near_gangway() -> int:
	for s in port.harbor.ships:
		if s.state == "docked" and g.player.pos2.distance_to(port.harbor.gangway_foot(s.i)) < 2.2:
			return s.i
	return -1


func _at_gangway() -> bool:
	return port.harbor.docked(aboard.ship) and (aboard.local as Vector2).distance_to(port.harbor.gangway_top(aboard.ship)) < 1.7


func _sail(delta: float) -> void:
	var p: Player = g.player
	var i: int = aboard.ship
	var ship := port.harbor.ships[i]
	var deck: float = ship.def.plank
	if aboard.phase != "on":
		# Il monte (ou descend) la passerelle tout seul.
		aboard.t = float(aboard.t) + delta / GANGWAY_TIME
		var k := clampf(aboard.t, 0.0, 1.0)
		var foot := port.harbor.gangway_foot(i)
		var top := port.harbor.to_world(i, port.harbor.gangway_top(i))
		# On longe d'abord le quai jusqu'au pied, puis la passerelle, puis un pas à bord.
		var way := [foot, Vector2(foot.x, (228.0 + top.y) / 2.0 - 0.35), Vector2(top.x, (228.0 + top.y) / 2.0 - 0.35), top]
		var rise := [ZoneWorld.CURB, ZoneWorld.CURB, deck, deck]
		var u := (k if aboard.phase == "up" else 1.0 - k) * 3.0
		var a := mini(int(u), 2)
		p.pos2 = (way[a] as Vector2).lerp(way[a + 1], u - a)
		p.deck_y = lerpf(rise[a], rise[a + 1], u - a)
		var dir: Vector2 = (way[a + 1] as Vector2) - (way[a] as Vector2)
		p.facing = (dir if aboard.phase == "up" else -dir).angle()
		p.vel2 = Vector2.from_angle(p.facing) * 2.2
		if k >= 1.0:
			if aboard.phase == "down":
				aboard = {}
				_carry(false)
				p.pos2 = foot
				p.vel2 = Vector2.ZERO
			else:
				aboard.phase = "on"
				p.vel2 = Vector2.ZERO
		return
	var want: Vector2 = g.camera.to_map(Controls.move()) if p.alive and p.stun_time <= 0.0 else Vector2.ZERO
	var speed := DECK_RUN if Controls.running() and p.carrying == "" else DECK_WALK
	p.vel2 = p.vel2.lerp(want * speed, 1.0 - exp(-12.0 * delta))
	var step := p.vel2.rotated(-float(ship.heading)) * delta
	aboard.local = port.harbor.deck_step(i, aboard.local, step)
	p.pos2 = port.harbor.to_world(i, aboard.local)
	p.deck_y = deck + sin(g._time * 0.7 + i * 1.7) * 0.05
	if want.length() > 0.1:
		p.facing = rotate_toward(p.facing, want.angle(), 12.0 * delta)
	if ship.state == "leaving" and not _told_leave:
		_told_leave = true
		g.hud.toast("Le %s largue les amarres. La passerelle est relevée !" % ship.def.name, 3.5)
	if ship.state == "away" and not _voyage:
		_go_to_sea(ship)


## Resté à bord : le navire part au large. Le temps passe d'un coup jusqu'à son retour au port.
func _go_to_sea(ship: Dictionary) -> void:
	_voyage = true
	g.hud.blackout(true)
	g.get_tree().paused = true
	await g.get_tree().create_timer(1.4, true).timeout
	var back := fposmod(float(ship.def.stay[0]) + 0.05, 24.0)
	var hours := fposmod(back - g.clock.hour, 24.0)
	g.clock.hour = back
	g._pass_time(hours / 24.0 * RULES.DAY_LENGTH)
	if g.police.stars > 0:
		g.police.clear()
	port.harbor.jump(back)
	g._daytime()
	g.get_tree().paused = false
	g.hud.blackout(false)
	_told_leave = false
	_voyage = false
	g.hud.toast("Une bordée en mer. Le %s rentre au port, il est %d h." % [ship.def.name, int(back)], 4.0)


## Les marins de quart : ils suivent le pont, on leur parle.
func _crew(near: bool) -> void:
	for s in port.harbor.ships:
		var here: bool = near and s.state != "away"
		while _sailors.size() <= s.i:
			_sailors.append([])
		var list: Array = _sailors[s.i]
		if not here:
			for m in list:
				if is_instance_valid(m.n):
					g.npcs.remove(m.n)
			list.clear()
			continue
		if list.is_empty():
			for k in s.def.crew.size():
				var c: Array = s.def.crew[k]
				var n: Npc = g.npcs.add_worker(port.harbor.to_world(s.i, Vector2(c[0], c[1])), _sailor_look(s.i * 2 + k), "Marin")
				n.state = Npc.State.FIXED
				n.set_meta("talk_lines", SAILORS)
				n.collision_layer = 0
				n.model.pose = c[3]
				list.append({"n": n, "at": Vector2(c[0], c[1]), "dir": deg_to_rad(float(c[2])), "talked": 0.0})
		for m in list:
			var n: Npc = m.n
			if not is_instance_valid(n):
				continue
			n.position = Vector3(0, 0, 0)
			var at := port.harbor.to_world(s.i, m.at)
			n.position = Vector3(at.x, 0, at.y)
			n.deck_y = float(s.def.plank)
			if n.bubble_text == "":
				n.facing = float(m.dir) + float(s.heading)
	smuggling.sailors = _sailors[0].map(func(m): return m.n) if not _sailors.is_empty() else []


# ————————————————————————— Petits bateaux —————————————————————————

func near_boat() -> Boat:
	var best: Boat = null
	var bd := BOARD_REACH
	for b in boats:
		if b.occupied or not b.driver.is_empty() or b.sinking >= 0.0 or absf(b.speed) > 1.5:
			continue
		var d := Smuggling.hull_distance(b, g.player.pos2)
		if d < bd:
			bd = d
			best = b
	return best


## Où sauter à terre depuis un bateau (INF : trop loin du bord).
func shore_spot(b: Boat) -> Vector2:
	var w: ZoneWorld = g.world
	var hl: float = b.spec.length / 2.0
	var hw: float = b.spec.width / 2.0
	for reach: float in [1.0, 2.0, 3.0, 4.0, LAND_REACH]:
		var side := b.left_side()
		for k: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			for s: float in [1.0, -1.0]:
				var p := b.pos2 + b.forward * hl * k + side * s * (hw + reach)
				if _dry(w, p):
					return p
		for s: float in [1.0, -1.0]:
			var p := b.pos2 + b.forward * s * (hl + reach)
			if _dry(w, p):
				return p
	return Vector2.INF


static func _dry(w: ZoneWorld, p: Vector2) -> bool:
	return not w.is_sea(p) and not w.blocked(p, 0.42)


func _boats(delta: float) -> void:
	var p: Player = g.player
	for b in boats:
		if b.sinking >= 0.0 and b == p.vehicle:
			if _sink_told != b:
				_sink_told = b
				g.hud.toast("Le bateau coule !", 2.5)
				g.hud.flash_hurt()
			if b.sinking > 2.6 and not _rescue:
				_overboard()
		if b == p.vehicle:
			if b.at_bay_edge() and absf(b.speed) > 2.0 and fmod(g._time, 4.0) < delta:
				g.hud.toast("Au-delà, c'est le grand large. Fais demi-tour.", 2.0)
			continue
		if b != smuggling.cutter and b.pos2.distance_to(p.pos2) > BOAT_FORGET and b.base.distance_to(p.pos2) > BOAT_FORGET and b.pos2.distance_to(b.base) > 2.0:
			b.moor()
		elif b.sunk and b.pos2.distance_to(p.pos2) > 60.0 and b.base.distance_to(p.pos2) > 60.0:
			b.moor()


## Naufrage : un pêcheur repêche le joueur et le dépose à terre.
func _overboard() -> void:
	_rescue = true
	g.hud.blackout(true)
	g.player.stun_time = 3.0
	await g.get_tree().create_timer(1.3, false).timeout
	var lost := smuggling.confiscate(g.player, g.player.vehicle)
	if g.player.vehicle is Boat and g.player.alive:
		g._exit_vehicle()
		g.player.pos2 = last_land
		g.camera.snap(last_land)
		g._decor.build_around(last_land)
	g.player.stun_time = 0.0
	g.hud.blackout(false)
	g.hud.toast("Un pêcheur t'a repêché et ramené à terre.%s" % (" La marchandise est au fond." if lost > 0 else ""), 4.0)
	_rescue = false
	_sink_told = null


# ————————————————————————— Contrebande —————————————————————————

## Véhicule fourni pour une mission (camionnette banalisée).
func add_van(def: Dictionary) -> void:
	for v: Vehicle in g.vehicles.duplicate():
		if v.has_meta("smuggle_van") and v != g.player.vehicle:
			g._remove_vehicle(v)
	var at := Vector2(def.x, def.y)
	for v: Vehicle in g.vehicles.duplicate():
		if v != g.player.vehicle and not (v is Boat) and v.kind in ["parked", "extra"] and v.pos2.distance_to(at) < 5.0:
			g._remove_vehicle(v)
	var v: Vehicle = g._add_vehicle({"id": "mission_van", "kind": "mission", "name": "la camionnette d'Achille", "color": "#4a4f58",
		"style": "camionnette", "x": def.x, "y": def.y, "heading": def.heading})
	v.set_meta("smuggle_van", true)


func _mission() -> void:
	var a: Dictionary = g.jobs.active
	if a.get("kind", "") == "smuggle":
		if smuggling.job.is_empty():
			smuggling.job = a
		a.goal = smuggling.job_target(g.player, g.vehicles)
		var r := smuggling.check_job(g.player, g.vehicles)
		if r == "":
			return
		var boss: String = a.contact
		var thanks: Array = Smuggling.DATA.JOB.thanks
		g._job_event(g.jobs.finish_smuggle(r))
		if r == "done" and boss != "":
			g.hud.toast("« %s »" % thanks[randi() % thanks.size()], 3.5)
	if not smuggling.job.is_empty() and g.jobs.active.is_empty():
		smuggling.end_job(g.vehicles, g.player)
		for v: Vehicle in g.vehicles:
			if v.has_meta("smuggle_van"):
				v.kind = "extra"


func sell() -> int:
	return smuggling.sell(g.player, g.vehicles, _fence_at())


func offer() -> Dictionary:
	return smuggling.offer(g.player, g.vehicles, _fence_at())


func _fence_at() -> Vector2:
	for n: Npc in g.npcs.npcs:
		if n.has_meta("fence"):
			return n.pos2
	return Vector2.INF


func _events(list: Array) -> void:
	for e: Dictionary in list:
		match String(e.kind):
			"toast":
				g.hud.toast(e.text, e.time)
			"sound":
				if e.name in ["punch", "crash"]:
					g.sound.play(e.name, e.db)
				else:
					g.city_audio.play(e.name, e.db)
			"crime":
				g.police.crime(e.crime, e.pos)
			"alarm":
				g.police.alarm(e.crime, e.pos)
			"shot":
				g.sound.play("pistol", -12.0)
				g.effects.muzzle(e.from)
				g.effects.tracer(e.from, e.to)
			"busted":
				g._police_event({"kind": "busted"})


# ————————————————————————— Chaque tour —————————————————————————

func physics(delta: float) -> void:
	var p: Player = g.player
	if port.data.is_empty():
		return
	port.truck_wanted = g.jobs.active.get("kind", "") == "containers"
	port.gantries[0].reserved = port.truck_wanted
	port.harbor.ships[0].job = port.truck_wanted
	port.harbor.ships[1].job = g.jobs.active.get("kind", "") == "pallets"
	if not port.cab.is_empty():
		p.vel2 = Vector2.ZERO
		if p.alive and g._busted < 0.0:
			_drive_crane(delta)
		else:
			leave_cab()
	_crane_events()
	if not aboard.is_empty():
		_sail(delta)
	_boats(delta)
	_crew(port.active)
	_mission()
	_events(smuggling.update(delta, p, g.vehicles, g.clock.hour, port.active))
	if not busy() and not (p.vehicle is Boat) and p.alive:
		last_land = p.pos2


## Arrêté ou K.-O. : tout est lâché. arrested : la marchandise de son véhicule est saisie.
func reset(arrested: bool) -> int:
	if not port.cab.is_empty():
		leave_cab()
	if not aboard.is_empty():
		aboard = {}
		_carry(false)
	var lost := smuggling.confiscate(g.player, _last_car if arrested and is_instance_valid(_last_car) else null)
	_last_car = null
	return lost


## Véhicule au moment de l'arrestation (le joueur en descend tout de suite).
var _last_car: Vehicle


func note_car(v: Vehicle) -> void:
	_last_car = v


## Où la partie reprendra : jamais en mer ni dans une cabine.
func save_spot() -> Vector2:
	return last_land if busy() or g.player.vehicle is Boat else g.player.pos2


## Aide à l'écran propre à ce qu'il conduit ("" : l'aide ordinaire).
func help(gamepad: bool) -> String:
	if not port.cab.is_empty():
		var move := "tourner la flèche" if port.cab.jib else "avancer / reculer le chariot"
		if gamepad:
			return "Stick gauche : %s · %s : monter · %s : descendre\n%s : accrocher / poser · %s : quitter la cabine" % [move, Controls.pad("rt"), Controls.pad("lt"), Controls.pad("action"), Controls.pad("horn")]
		return "ZQSD / flèches : %s · Espace : monter · Maj : descendre\nE : accrocher / poser · H : quitter la cabine" % move
	return ""


## Ligne d'état ([] : rien) : [texte, alerte].
func status() -> Array:
	var pr := smuggling.progress()
	if not pr.is_empty():
		return ["%s %d %%" % [pr[0], int(pr[1] * 100.0)], false]
	var v: Vehicle = g.player.vehicle
	if v and not v.cargo.is_empty() and g.jobs.active.is_empty():
		return ["À bord : %d caisse%s · %s %d %%" % [v.cargo.size(), "s" if v.cargo.size() > 1 else "", "coque" if v is Boat else "état", ceili(v.health)], v.health < 30.0]
	if v is Boat:
		return ["Coque : %d %%" % ceili(v.health), v.health < 30.0]
	return []


## Chaque marin a son visage ; la tenue vient de SAILOR_LOOKS.
func _sailor_look(i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 7100 + i * 31
	return Npc.LOOKS.member(r, SAILOR_LOOKS[i % SAILOR_LOOKS.size()])
