class_name Traffic
extends Node
## La circulation : des habitants conduisent autour de la place en respectant le code de la route.
## Ils roulent à droite, ralentissent dans les virages, gardent leurs distances, s'arrêtent pour
## les piétons aux passages et pour quiconque est sur la chaussée, klaxonnent quand on les bloque,
## et contournent une voiture arrêtée quand la voie d'en face est libre.
## Les voitures sont de vrais véhicules (même conduite que le joueur) : seules les commandes viennent d'ici.

const VEHICLES := preload("res://data/vehicles.gd")
const LINES := {
	"horn": ["Tuut !", "Avance !", "Pousse-toi !", "On n'a pas toute la journée !"],
	"crash": ["Hé ! Ma carrosserie !", "Non mais ça va pas ?!", "Tu l'as fait exprès ?!", "Mon pare-chocs !"],
}
## Freinage « confortable » visé (m/s²) et marge gardée devant soi (m).
const DECEL := 4.5
const GAP := 2.4
const LOOK_FAR := 32.0
## Un habitant n'apparaît qu'à cette distance du joueur (hors de sa vue).
const SPAWN_AWAY := 40.0
## La ville est grande : la circulation vit autour du joueur. Une voiture à plus de RECYCLE_AWAY
## est retirée ; les nouvelles arrivent à moins de NEAR_MAX.
const RECYCLE_AWAY := 140.0
const NEAR_MAX := 120.0

var world: ZoneWorld
## Part de la circulation de jour (la nuit : moins de voitures).
var density := 1.0
var lanes: TrafficLanes
## Lignes d'arrêt des feux, par voie : [{s, signal, group}].
var _stops: Array = []
var cfg: Dictionary
## Un conducteur : {v, lane, offset, wait, honk_cd, stuck, reverse, overtake (Vehicle ou null),
## blocked_by (la voiture qui le bloque), skip / skip_t (voiture ignorée un moment pour sortir d'un face-à-face)}.
var drivers: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Crée une voiture à partir d'une définition (fourni par le jeu, qui la range avec les autres
## dans la liste des véhicules).
var spawn_vehicle: Callable
var _next_id := 1


func _init(w: ZoneWorld, spawner: Callable) -> void:
	name = "Circulation"
	world = w
	cfg = w.zone.get("traffic", {})
	spawn_vehicle = spawner
	rng.seed = 77
	if not cfg.is_empty():
		lanes = TrafficLanes.new(cfg, w.crossings)
		_stops = w.signals.stops_on(lanes)


func enabled() -> bool:
	return lanes != null


## Numéro de départ des prochaines voitures (pour ne pas réutiliser l'identifiant d'une voiture sauvegardée).
func reserve_ids(existing: Array) -> void:
	for id: String in existing:
		if id.begins_with("t") and id.substr(1).is_valid_int():
			_next_id = maxi(_next_id, int(id.substr(1)) + 1)


func driver_of(v: Vehicle) -> Dictionary:
	for d in drivers:
		if d.v == v:
			return d
	return {}


## Le conducteur n'est plus là (voiture volée ou en panne) : la voiture devient une voiture comme les autres.
func release(v: Vehicle) -> void:
	for d in drivers:
		if d.v == v:
			drivers.erase(d)
			break
	v.driver = {}
	v.ai_controls = {}
	v.kind = "extra"


## Complète la circulation jusqu'au nombre voulu. away_from : position à éviter (le joueur).
## initial : en début de partie, on peut apparaître plus près.
func fill(vehicles: Array[Vehicle], away_from: Vector2, initial := false) -> void:
	if not enabled():
		return
	var tries := 0
	while drivers.size() < wanted() and tries < 400:
		tries += 1
		var lane := rng.randi() % lanes.lanes.size()
		var s := rng.randf() * lanes.length(lane)
		var p := lanes.point_at(lane, s)
		var d := p.distance_to(away_from)
		if d < (9.0 if initial else SPAWN_AWAY) or d > NEAR_MAX:
			continue
		if not _room_at(p, vehicles, 12.0) or world.blocked(p, 1.0):
			continue
		# Jamais en plein virage : un long véhicule y toucherait le réverbère du coin.
		var total := lanes.length(lane)
		if lanes.dir_at(lane, fposmod(s - 3.5, total)).dot(lanes.dir_at(lane, fposmod(s + 3.5, total))) < 0.8:
			continue
		var colors: Array = cfg.get("colors", ["#ff9fb2"])
		# Deux voies par boucle ; chaque boucle (quartier) a son mélange de modèles.
		var mixes: Array = cfg.get("mixes", [])
		var mix: Dictionary = mixes[lane / 2] if lane / 2 < mixes.size() else cfg.get("mix", {})
		var style := VEHICLES.pick(mix if not mix.is_empty() else VEHICLES.TRAFFIC_MIX, rng)
		if style == "bus":
			# Le bus : un seul dans le voisinage, sur un bout de rue droit et dégagé.
			var other := drivers.any(func(o): return (o.v as Vehicle).style == "bus")
			if other or not _room_at(p, vehicles, 16.0) \
					or lanes.dir_at(lane, fposmod(s - 8.0, total)).dot(lanes.dir_at(lane, fposmod(s + 8.0, total))) < 0.95:
				continue
		var def := {
			"id": "t%d" % _next_id, "kind": "traffic", "style": style,
			"x": p.x, "y": p.y, "heading": rad_to_deg(lanes.dir_at(lane, s).angle()),
			"color": VEHICLES.spec(style).get("color", colors[rng.randi() % colors.size()]),
		}
		_next_id += 1
		var v: Vehicle = spawn_vehicle.call(def)
		v.driver = Npc.random_look(rng)
		v.speed = float(cfg.get("cruise", 8.0)) * 0.6
		drivers.append(_new_driver(v, lane))


## Nombre de voitures voulu (moins la nuit).
## Voitures autour du joueur (au plus) : la ville entière en compte plus, mais on ne fait rouler que le voisinage.
const NEAR_COUNT := 18


func wanted() -> int:
	return maxi(1, int(round(float(mini(int(cfg.get("cars", 0)), NEAR_COUNT)) * density)))


## Trop de voitures (la nuit tombe) : renvoie une voiture loin du joueur à retirer, ou null.
func thin(away_from: Vector2) -> Vehicle:
	for d in drivers:
		var v: Vehicle = d.v
		var far := v.pos2.distance_to(away_from)
		if far > RECYCLE_AWAY or (drivers.size() > wanted() and far > SPAWN_AWAY):
			drivers.erase(d)
			return v
	return null


func _new_driver(v: Vehicle, lane: int) -> Dictionary:
	return {"v": v, "lane": lane, "offset": 0.0, "wait": 0.0, "honk_cd": 0.0, "stuck": 0.0, "reverse": 0.0, "backup": 0.0, "overtake": null,
		"blocked_by": null, "skip": null, "skip_t": 0.0}


func _room_at(p: Vector2, vehicles: Array[Vehicle], dist: float) -> bool:
	for o in vehicles:
		if o.pos2.distance_to(p) < dist:
			return false
	return true


## Calcule les commandes de chaque habitant pour ce tour (rangées dans v.ai_controls).
## Renvoie les événements à montrer : [{kind: "honk"|"wreck", v}].
func update(delta: float, player: Player, vehicles: Array[Vehicle], npcs: Array[Npc]) -> Array:
	var events := []
	for d in drivers.duplicate():
		var v: Vehicle = d.v
		if v.wrecked:
			events.append({"kind": "wreck", "v": v})
			continue
		if v.last_hit > 3.0:
			v.say(LINES.crash[rng.randi() % LINES.crash.size()], 2.0)
		v.last_hit = 0.0
		_drive(d, delta, player, vehicles, npcs, events)
	return events


func _drive(d: Dictionary, delta: float, player: Player, vehicles: Array[Vehicle], npcs: Array[Npc], events: Array) -> void:
	var v: Vehicle = d.v
	var lane: int = d.lane
	# Près de là où elle était à l'image d'avant (sinon toute la boucle).
	var here := lanes.project_ahead(lane, v.pos2, float(d.s) - 10.0, 30.0) if d.has("s") else {}
	if here.is_empty() or absf(here.lat) > 6.0:
		here = lanes.project(lane, v.pos2)
	d.s = here.s
	var s: float = here.s
	var cruise: float = cfg.get("cruise", 8.0)
	var corner: float = cfg.get("corner", 4.5)

	# Vitesse voulue : vitesse en ville, moins dans les virages.
	var target_v := cruise
	var to_corner := lanes.to_next_corner(lane, s)
	if to_corner < 12.0:
		target_v = lerpf(corner, cruise, to_corner / 12.0)
	if absf(here.lat - d.offset) > 1.5:
		target_v = minf(target_v, 4.0)

	# Ce qu'il y a devant.
	d.skip_t = maxf(0.0, d.get("skip_t", 0.0) - delta)
	var obs := _obstacle_ahead(d, s, player, vehicles, npcs)
	d.blocked_by = obs.vehicle if obs.dist < 8.0 else null
	# Deux voitures qui s'attendent l'une l'autre au carrefour : celle qui a la voie libre passe, l'autre patiente.
	if obs.vehicle != null and d.wait > 2.5 and d.skip_t <= 0.0:
		for o: Dictionary in drivers:
			if o.v != obs.vehicle or o.get("blocked_by") != v or o.wait <= 2.5:
				continue
			# Passe celle qui n'a pas l'autre en travers de sa voie (l'autre est plus loin de sa voie à elle).
			var off_mine := absf(lanes.project(lane, (o.v as Vehicle).pos2).lat)
			var off_theirs := absf(lanes.project(o.lane, v.pos2).lat)
			if off_mine > off_theirs + 0.3 and off_mine > 1.0:
				d.skip = o.v
				d.skip_t = 3.0
				obs = _obstacle_ahead(d, s, player, vehicles, npcs)
				break
	if obs.dist < INF:
		target_v = minf(target_v, sqrt(2.0 * DECEL * maxf(0.0, obs.dist - GAP)))

	# Bloqué derrière quelqu'un : on attend, on klaxonne si c'est le joueur, puis on contourne une voiture arrêtée.
	d.honk_cd = maxf(0.0, d.honk_cd - delta)
	if obs.dist < 8.0 and absf(v.speed) < 0.5:
		d.wait += delta
		if obs.player and d.wait > 1.5 and d.honk_cd <= 0:
			d.honk_cd = 4.0
			v.say(LINES.horn[rng.randi() % LINES.horn.size()], 1.6)
			events.append({"kind": "honk", "v": v})
		var blocker: Vehicle = obs.vehicle
		if blocker and d.overtake == null and d.wait > 3.5 and absf(blocker.speed) < 0.3 and blocker.driver.is_empty():
			if _oncoming_clear(d, s, vehicles):
				d.overtake = blocker
				# Trop près pour braquer : on recule d'abord un peu, tout droit.
				if obs.dist < 5.0:
					d.backup = 1.0
	else:
		d.wait = 0.0
	if d.overtake != null:
		var b = d.overtake
		if not is_instance_valid(b):
			d.overtake = null
		else:
			# Dépassée : elle est derrière nous d'au moins 7 m.
			var ahead_b := lanes.ahead(lane, s, lanes.project(lane, (b as Vehicle).pos2).s)
			if ahead_b > lanes.length(lane) / 2.0 and lanes.length(lane) - ahead_b > maxf(7.0, 2.4 + (float(v.spec.length) + float((b as Vehicle).spec.length)) / 2.0):
				d.overtake = null
	var want_offset := -5.0 if d.overtake != null else 0.0
	d.offset = move_toward(d.offset, want_offset, delta * 2.5)
	if d.overtake != null:
		target_v = minf(target_v, 5.0)

	# Direction : viser un point un peu plus loin sur la voie.
	var look := 4.5 + absf(v.speed) * 0.45
	var aim := lanes.point_at(lane, s + look)
	aim += TrafficLanes._right(lanes.dir_at(lane, s + look)) * d.offset
	var diff := angle_difference(v.heading, (aim - v.pos2).angle())
	var steer := clampf(diff * 2.2, -1.0, 1.0)

	# On ne recule jamais dans quelqu'un.
	if (d.backup > 0 or d.reverse > 0) and not _clear_behind(v, player, vehicles):
		d.backup = 0.0
		d.reverse = 0.0
		v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
		return
	if d.backup > 0:
		d.backup -= delta
		v.ai_controls = {"throttle": -0.6, "steer": 0.0, "handbrake": false}
		return
	# Coincé (contre un mur, une autre voiture de travers) : petite marche arrière.
	if d.reverse > 0:
		d.reverse -= delta
		v.ai_controls = {"throttle": -0.7, "steer": -steer, "handbrake": false}
		return
	if absf(v.speed) < 0.3 and target_v > 2.0:
		d.stuck += delta
		if d.stuck > 2.0:
			d.stuck = 0.0
			d.reverse = 1.2
	else:
		d.stuck = 0.0

	var throttle := 0.0
	var handbrake := false
	var err := target_v - v.speed
	if target_v < 0.3 and absf(v.speed) < 0.6:
		handbrake = true
	elif err > 0:
		throttle = clampf(err * 0.6, 0.15, 1.0)
	else:
		throttle = clampf(err * 0.35, -1.0, 0.0)
	v.ai_controls = {"throttle": throttle, "steer": steer, "handbrake": handbrake}


## La voie est-elle libre juste derrière (quatre mètres) ?
func _clear_behind(v: Vehicle, player: Player, vehicles: Array[Vehicle]) -> bool:
	var back: float = v.spec.length / 2.0
	var half: float = v.spec.width / 2.0
	for o in vehicles:
		if o == v or o.pos2.distance_squared_to(v.pos2) > 225.0:
			continue
		var reach: float = o.spec.length / 2.0 - o.spec.width / 2.0
		for k: float in [-reach, 0.0, reach]:
			var q := v.to_local2(o.pos2 + o.forward * k)
			if q.x < 0.0 and q.x > -back - 4.0 - o.spec.width / 2.0 and absf(q.y) < half + o.spec.width / 2.0 + 0.3:
				return false
	if player.vehicle == null:
		var p := v.to_local2(player.pos2)
		return not (p.x < 0.0 and p.x > -back - 2.5 and absf(p.y) < half + 0.6)
	return true


## L'obstacle le plus proche devant, sur la voie : {dist (m, de l'avant de la voiture), player, vehicle}.
func _obstacle_ahead(d: Dictionary, s: float, player: Player, vehicles: Array[Vehicle], npcs: Array[Npc]) -> Dictionary:
	var v: Vehicle = d.v
	var lane: int = d.lane
	var half_len: float = v.spec.length / 2.0
	var best := {"dist": INF, "player": false, "vehicle": null}
	var consider := func(p: Vector2, r: float, width: float, is_player: bool, veh: Vehicle) -> void:
		# Loin à vol d'oiseau : rien à voir (une rue d'un autre quartier peut prolonger la nôtre).
		if v.pos2.distance_to(p) > LOOK_FAR + 2.0:
			return
		# Seulement la portion de voie devant nous (un peu derrière aussi, pour une voiture à notre hauteur).
		var q := lanes.project_ahead(lane, p, s - 6.0, LOOK_FAR + 12.0)
		if q.is_empty():
			return
		var ds := lanes.ahead(lane, s, q.s)
		if ds > LOOK_FAR or absf(q.lat - d.offset) > width:
			return
		# En virage, la voiture coupe la courbe : on prend aussi la distance à vol d'oiseau.
		var dist := minf(ds, v.pos2.distance_to(p)) - half_len - r
		if dist < best.dist:
			best.dist = dist
			best.player = is_player
			best.vehicle = veh
	var car_w: float = v.spec.width / 2.0
	# On va couper la voie d'en face (virage serré à gauche) : ceux qui arrivent passent d'abord.
	var ahead_dir := lanes.dir_at(lane, fposmod(s + 6.0 + half_len, lanes.length(lane)))
	var turns_left: bool = angle_difference(v.heading, ahead_dir.angle()) < -0.45
	for o in vehicles:
		if o == v or o == d.overtake or (o == d.get("skip") and d.get("skip_t", 0.0) > 0.0):
			continue
		if v.pos2.distance_squared_to(o.pos2) > (LOOK_FAR + 8.0) * (LOOK_FAR + 8.0):
			continue
		var o_w: float = o.spec.width / 2.0
		var f: Vector2 = o.forward * (o.spec.length / 2.0 - o_w)
		var is_player := o == player.vehicle
		# Une voiture d'en face qui tourne sur l'autre voie ne nous barre la route que si elle
		# empiète vraiment sur la nôtre (sinon deux longs véhicules se bloquent dans les virages).
		var oncoming: bool = not is_player and o.forward.dot(v.forward) < -0.2
		var reach: float = (o_w + 0.35) if oncoming else (car_w + o_w + 0.25)
		consider.call(o.pos2 + f, o_w, reach, is_player, o)
		consider.call(o.pos2 - f, o_w, reach, is_player, o)
		if turns_left and not is_player and o.speed > 1.0 and o.forward.dot(v.forward) < -0.6:
			var lead := o.pos2 - v.pos2
			var left := lead.dot(Vector2(v.forward.y, -v.forward.x))
			if lead.dot(v.forward) > 1.0 and left > -1.0 and left < 6.5 and lead.length() < 9.0 + o.speed * 1.6:
				var room: float = maxf(0.0, lead.length() - half_len - o.spec.length / 2.0 - 5.0)
				if room < best.dist:
					best.dist = room
					best.player = false
					best.vehicle = o
		# Carrefour : une voiture qui arrive de la droite, en travers, a la priorité (priorité à droite).
		var to := o.pos2 - v.pos2
		var right := Vector2(-v.forward.y, v.forward.x)
		var cross_dot: float = absf(o.forward.dot(v.forward))
		# (Une voiture arrêtée ne garde pas la priorité : pas d'attente sans fin à quatre.)
		if not is_player and absf(o.speed) > 1.0 and to.length() < 14.0 and to.dot(v.forward) > 2.0 and cross_dot < 0.6 \
				and to.dot(right) > 0.5 and o.forward.dot(-to.normalized()) > -0.3:
			var dist: float = to.length() - half_len - o.spec.length / 2.0
			if dist < best.dist:
				best.dist = dist
				best.player = false
				best.vehicle = o
	# Feu rouge (ou orange, si on a la place de s'arrêter) : on s'arrête à la ligne.
	if lane < _stops.size():
		for st: Dictionary in _stops[lane]:
			var ds := lanes.ahead(lane, s, st.s)
			if ds > LOOK_FAR:
				continue
			var front := ds - half_len
			# Déjà engagée (l'avant a passé la ligne) : on continue.
			if front < -0.3:
				continue
			var l := world.signals.light(st.signal, st.group)
			if l == TrafficSignals.Light.GREEN:
				continue
			if l == TrafficSignals.Light.AMBER and v.speed > 3.0 and front < v.speed * v.speed / (2.0 * DECEL) + 1.0:
				continue
			if front - 0.5 < best.dist:
				best.dist = front - 0.5
				best.player = false
				best.vehicle = null
	if player.vehicle == null and not world.is_sidewalk(player.pos2):
		consider.call(player.pos2, Player.RADIUS, car_w + Player.RADIUS + 0.4, true, null)
	for n in npcs:
		if n.state == Npc.State.FIXED:
			continue
		# Loin de la voiture : rien à voir (test rapide avant le reste).
		if v.pos2.distance_squared_to(n.pos2) > (LOOK_FAR + 12.0) * (LOOK_FAR + 12.0):
			continue
		if not world.is_sidewalk(n.pos2):
			consider.call(n.pos2, Npc.RADIUS, car_w + Npc.RADIUS + 0.4, false, null)
		# Un piéton qui s'engage sur un passage piéton : on s'arrête avant les bandes.
		if n.state == Npc.State.WALK or n.state == Npc.State.IDLE:
			var ci := world.crossing_between(n.prev, n.target)
			if ci < 0:
				continue
			var goal: Vector2 = world.nodes[n.target].pos
			for c in lanes.lanes[lane].crossings:
				if c.index != ci:
					continue
				var to_point: Vector2 = c.point - n.pos2
				if to_point.length() > 12.0 or to_point.dot((goal - n.pos2).normalized()) < -1.5:
					continue
				var dist := lanes.ahead(lane, s, c.s) - half_len - 1.6
				if dist < best.dist and lanes.ahead(lane, s, c.s) < LOOK_FAR:
					best.dist = dist
					best.player = false
					best.vehicle = null
	return best


## Personne en face sur la voie d'en face, assez loin pour doubler.
func _oncoming_clear(d: Dictionary, s: float, vehicles: Array[Vehicle]) -> bool:
	var v: Vehicle = d.v
	for o in vehicles:
		if o == v or o == d.overtake or o.pos2.distance_to(v.pos2) > 40.0:
			continue
		var q := lanes.project(d.lane, o.pos2)
		var ds := lanes.ahead(d.lane, s, q.s)
		if q.lat < -2.7 and q.lat > -8.8 and (ds < 30.0 or ds > lanes.length(d.lane) - 4.0):
			return false
	return true


## Remet sur la route les habitants coincés depuis longtemps, loin du regard du joueur.
func unstick(player_pos: Vector2, vehicles: Array[Vehicle]) -> void:
	for d in drivers:
		var v: Vehicle = d.v
		if d.wait < 25.0 or v.pos2.distance_to(player_pos) < SPAWN_AWAY:
			continue
		for i in 10:
			var s := rng.randf() * lanes.length(d.lane)
			var p := lanes.point_at(d.lane, s)
			if p.distance_to(player_pos) > SPAWN_AWAY and _room_at(p, vehicles, 12.0):
				v.place(p, lanes.dir_at(d.lane, s).angle())
				d.wait = 0.0
				d.overtake = null
				break
