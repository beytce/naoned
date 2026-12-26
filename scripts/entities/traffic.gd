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
## Retire une voiture du jeu (fourni par le jeu) : pour les bus qui s'éloignent.
var remove_vehicle: Callable
## Boucle réservée au bus (rang dans les boucles), -1 s'il n'y en a pas : BusLine y mène ses bus.
var bus_ring := -1


func _init(w: ZoneWorld, spawner: Callable) -> void:
	name = "Circulation"
	world = w
	cfg = w.zone.get("traffic", {})
	spawn_vehicle = spawner
	rng.seed = 77
	bus_ring = int(cfg.get("bus_ring", -1))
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


## Un pilote de deux-roues roule casqué (étape 41), rien dans les mains.
func _helmet(v: Vehicle) -> void:
	v.driver = v.driver.duplicate()
	v.driver.lid = VehicleModel.LID_COLORS[rng.randi() % VehicleModel.LID_COLORS.size()]
	v.driver.erase("phone")
	v.model.has_rack_lid = false


## Complète la circulation jusqu'au nombre voulu. away_from : position à éviter (le joueur).
## initial : en début de partie, on peut apparaître plus près.
func fill(vehicles: Array[Vehicle], away_from: Vector2, initial := false) -> void:
	_vehicles = vehicles
	if not enabled():
		return
	if cars() >= wanted():
		return
	# Seulement les bouts de voie du voisinage (les routes de campagne font des kilomètres).
	var near := _near_lanes(away_from)
	if near.is_empty():
		return
	var tries := 0
	while cars() < wanted() and tries < (1200 if initial else 400):
		tries += 1
		var pick: Array = near[rng.randi() % near.size()]
		var lane: int = pick[0]
		var s: float = pick[1] + rng.randf() * PICK_STEP
		var p := lanes.point_at(lane, s)
		var d := p.distance_to(away_from)
		if d < (9.0 if initial else SPAWN_AWAY) or d > NEAR_MAX or (not initial and ViewFrame.shows(p)):
			continue
		if not _room_at(p, vehicles, 12.0) or world.blocked(p, 1.0):
			continue
		# Jamais sur quelqu'un qui traverse là.
		if _on_road.any(func(q: Vector2) -> bool: return q.distance_squared_to(p) < 49.0):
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
		var def := {
			"id": "t%d" % _next_id, "kind": "traffic", "style": style,
			"x": p.x, "y": p.y, "heading": rad_to_deg(lanes.dir_at(lane, s).angle()),
			"color": VEHICLES.spec(style).get("color", colors[rng.randi() % colors.size()]),
		}
		_next_id += 1
		var v: Vehicle = spawn_vehicle.call(def)
		v.driver = Npc.random_look(rng)
		if v.motorbike:
			_helmet(v)
		v.speed = minf(cruise_of(lane), v.spec.max_speed) * 0.6
		drivers.append(_new_driver(v, lane))


const PICK_STEP := 8.0
const PICK_CELL := 64.0
## Case de 64 m → bouts de voie [voie, distance].
var _spots := {}


func _near_lanes(p: Vector2) -> Array:
	if _spots.is_empty():
		# (La boucle du bus lui est réservée.)
		for lane in (lanes.lanes.size() if bus_ring < 0 else bus_ring * 2):
			var s := 0.0
			while s < lanes.length(lane):
				var q := lanes.point_at(lane, s)
				var key := Vector2i(floori(q.x / PICK_CELL), floori(q.y / PICK_CELL))
				if not _spots.has(key):
					_spots[key] = []
				_spots[key].append([lane, s])
				s += PICK_STEP
	var out := []
	for x in range(floori((p.x - NEAR_MAX) / PICK_CELL), floori((p.x + NEAR_MAX) / PICK_CELL) + 1):
		for y in range(floori((p.y - NEAR_MAX) / PICK_CELL), floori((p.y + NEAR_MAX) / PICK_CELL) + 1):
			out.append_array(_spots.get(Vector2i(x, y), []))
	return out


## Nombre de voitures voulu (moins la nuit).
## Voitures autour du joueur (au plus) : la ville entière en compte plus, mais on ne fait rouler que le voisinage.
const NEAR_COUNT := 18
## Moins à la campagne (`cars_near` du quartier).
var near_count := NEAR_COUNT


## Rues fermées (course) : plus de voiture ordinaire.
var closed := false


func wanted() -> int:
	if closed:
		return 0
	return maxi(1, int(round(float(mini(int(cfg.get("cars", 0)), near_count)) * density)))


## Vitesse de croisière d'une voie (chaque boucle peut avoir la sienne : nationale, petites routes).
func cruise_of(lane: int) -> float:
	var own: Array = cfg.get("cruises", [])
	var c := float(own[lane / 2]) if lane / 2 < own.size() else 0.0
	return c if c > 0.0 else float(cfg.get("cruise", 8.0))


## Voitures ordinaires sur la route (sans les bus de la ligne).
func cars() -> int:
	return drivers.filter(func(d): return not d.has("halt")).size()


## Un bus de la ligne prend la route en s (BusLine), s'il y a la place et que la rue est droite ; null sinon.
func add_bus(lane: int, s: float) -> Vehicle:
	var total := lanes.length(lane)
	var p := lanes.point_at(lane, s)
	if lanes.dir_at(lane, fposmod(s - 6.0, total)).dot(lanes.dir_at(lane, fposmod(s + 6.0, total))) < 0.95:
		return null
	for o in _vehicles:
		if is_instance_valid(o) and o.pos2.distance_to(p) < 6.0 + float(o.spec.length) / 2.0:
			# Une voiture garée au bord ne gêne pas ; ce qui est sur la voie, si.
			if o.kind != "parked" or absf(lanes.project(lane, o.pos2).lat) < 2.0:
				return null
	var def := {"id": "t%d" % _next_id, "kind": "traffic", "style": "bus", "x": p.x, "y": p.y,
		"heading": rad_to_deg(lanes.dir_at(lane, s).angle()), "color": VEHICLES.spec("bus").get("color", "#2f8f8c")}
	_next_id += 1
	var v: Vehicle = spawn_vehicle.call(def)
	v.driver = Npc.random_look(rng)
	v.speed = 4.0
	var d := _new_driver(v, lane)
	# Où s'arrêter (distance le long de la voie, -1 : nulle part), de combien se serrer à droite,
	# et s'il est à l'arrêt, portes ouvertes.
	d.halt = -1.0
	d.pull = 0.0
	d.dwell = false
	drivers.append(d)
	return v


## Un bus s'en va (hors de la vue).
func drop(v: Vehicle) -> void:
	for d in drivers:
		if d.v == v:
			drivers.erase(d)
			break
	remove_vehicle.call(v)


## Trop de voitures (la nuit tombe) : renvoie une voiture loin du joueur à retirer, ou null.
func thin(away_from: Vector2) -> Vehicle:
	for d in drivers:
		if d.has("halt"):
			continue
		var v: Vehicle = d.v
		var far := v.pos2.distance_to(away_from)
		if far > RECYCLE_AWAY or (cars() > wanted() and far > SPAWN_AWAY):
			drivers.erase(d)
			return v
	return null


func _new_driver(v: Vehicle, lane: int) -> Dictionary:
	return {"v": v, "lane": lane, "offset": 0.0, "wait": 0.0, "honk_cd": 0.0, "stuck": 0.0, "reverse": 0.0, "backup": 0.0, "overtake": null,
		"blocked_by": null, "skip": null, "skip_t": 0.0, "around": Vector2.INF, "around_to": 0.0}


func _room_at(p: Vector2, vehicles: Array[Vehicle], dist: float) -> bool:
	for o in vehicles:
		if o.pos2.distance_to(p) < dist:
			return false
	return true


var _vehicles: Array[Vehicle] = []
## Les passants vus une seule fois par tour pour toutes les voitures : ceux qui sont sur une chaussée,
## et ceux qui s'engagent sur un passage (indice du passage → [[position, direction]]).
var _on_road: Array[Vector2] = []
var _crossing := {}
var _walkers_of: Array[Npc] = []


func _sort_walkers(npcs: Array[Npc]) -> void:
	_walkers_of = npcs
	_on_road.clear()
	_crossing.clear()
	for n in npcs:
		if n.state == Npc.State.FIXED:
			continue
		if not n.on_sidewalk(world):
			_on_road.append(n.pos2)
		if n.state == Npc.State.WALK or n.state == Npc.State.IDLE:
			var ci := n.crossing(world)
			if ci >= 0:
				if not _crossing.has(ci):
					_crossing[ci] = []
				_crossing[ci].append([n.pos2, (world.nodes[n.target].pos - n.pos2).normalized()])


## Calcule les commandes de chaque habitant pour ce tour (rangées dans v.ai_controls).
## Renvoie les événements à montrer : [{kind: "honk"|"wreck", v}].
const THINK_EVERY := 2
## Les sirènes en route (police, pompiers, ambulance, ou le joueur au volant de l'un d'eux) : on se range.
var sirens: Array[Vehicle] = []
## Endroits où une équipe de secours travaille (RescueSide) : on attend derrière, on ne double pas.
var works: Array[Vector2] = []
const WORKS := 18.0


## Une sirène arrive derrière cette voiture (ou juste devant, en face).
func _siren_near(v: Vehicle) -> bool:
	for w in sirens:
		if w == v:
			continue
		var to := v.pos2 - w.pos2
		var ahead := to.dot(w.forward)
		if ahead > -4.0 and ahead < 40.0 and absf(to.dot(w.right_side())) < 7.0:
			return true
	return false


# ————————————————————————— Les conducteurs ont peur (étape 42, lot 2) —————————————————————————

const FEAR := preload("res://data/street_fear.gd")
## Voitures abandonnées dernièrement, et depuis combien de temps.
var _left := 0
var _left_t := 0.0


## Un coup de feu, une explosion, une arme : les conducteurs qui le voient ou l'entendent réagissent, chacun son temps.
func scare(at: Vector2) -> void:
	for d in drivers:
		# (Le chauffeur du bus garde son sang-froid : il a des passagers.)
		if d.has("halt") or not is_instance_valid(d.v):
			continue
		var gap: float = d.v.pos2.distance_to(at)
		if gap > float(FEAR.CARS.see):
			continue
		var f: Dictionary = d.get("fear", {})
		if not f.is_empty():
			f.at = at
			if f.phase == "rush":
				f.t = FEAR.CARS.rush
			continue
		d.fear = {"phase": "wait", "t": rng.randf_range(FEAR.CARS.delay[0], FEAR.CARS.delay[1]) + gap * 0.01, "at": at, "hit": false}


## On vise ce conducteur : il s'arrête, puis sort ou force le passage. Vrai au moment où il s'en aperçoit.
func hold_up(v: Vehicle, at: Vector2, delta: float) -> bool:
	for d in drivers:
		if d.v != v or d.has("halt"):
			continue
		var f: Dictionary = d.get("fear", {})
		if not f.is_empty() and f.phase in ["held", "out", "rush"]:
			f.at = at
			return false
		d.aimed = float(d.get("aimed", 0.0)) + delta
		if d.aimed >= float(FEAR.CARS.aim_for):
			d.aimed = 0.0
			d.fear = {"phase": "held", "t": rng.randf_range(0.6, 1.1), "at": at, "hit": false}
			return true
		return false
	return false


func _part(parts: Dictionary) -> String:
	return StreetFear._pick(parts, rng.randf())


## Ce que fait un conducteur qui a peur. Vrai : il s'en charge ; faux : il roule (plus vite que d'habitude, s'il s'enfuit).
func _panic(d: Dictionary, delta: float, player: Player, vehicles: Array[Vehicle], events: Array) -> bool:
	var f: Dictionary = d.fear
	var v: Vehicle = d.v
	f.t = float(f.t) - delta
	var stop := {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	var still := absf(v.speed) < 0.8
	match String(f.phase):
		"wait":
			if f.t > 0.0:
				return false
			var to := v.to_local2(f.at)
			var ahead: bool = to.x > 0.0 and to.x < 24.0 and absf(to.y) < 10.0
			var act := _part(FEAR.CARS.hit if f.hit and absf(v.speed) < 3.0 else (FEAR.CARS.front if ahead else FEAR.CARS.side))
			_react(d, act, player, vehicles)
			if rng.randf() < 0.5 and act != "duck":
				v.say(FEAR.LINES.car[rng.randi() % FEAR.LINES.car.size()], 2.0)
			return _panic(d, 0.0, player, vehicles, events) if f.phase != "wait" else false
		"rush":
			if f.t <= 0.0:
				d.erase("fear")
			return false
		"back":
			if f.t <= 0.0 or not _clear_behind(v, player, vehicles):
				# Plus moyen de reculer : il se baisse, ou laisse la voiture.
				_react(d, "out" if v.pos2.distance_to(f.at) < 14.0 and rng.randf() < 0.4 else "duck", player, vehicles)
				v.ai_controls = stop
				return true
			v.ai_controls = {"throttle": -0.95, "steer": 0.0, "handbrake": false}
			return true
		"duck":
			v.ai_controls = stop
			if f.t <= 0.0:
				_react(d, "rush", player, vehicles)
			return true
		"held":
			v.ai_controls = stop
			if f.t <= 0.0 and still:
				if v.two_wheels or rng.randf() < float(FEAR.CARS.give_up):
					f.phase = "out"
					f.robbed = true
				else:
					_react(d, "back" if v.to_local2(f.at).x > 0.0 else "rush", player, vehicles)
			return true
		"out":
			v.ai_controls = stop
			if still:
				events.append({"kind": "flee", "v": v, "at": f.at, "robbed": f.get("robbed", false)})
				d.erase("fear")
			return true
	return false


func _react(d: Dictionary, act: String, player: Player, vehicles: Array[Vehicle]) -> void:
	var f: Dictionary = d.fear
	var v: Vehicle = d.v
	if v.two_wheels and act != "rush":
		act = "rush"
	if act == "back" and not _clear_behind(v, player, vehicles):
		act = "out" if rng.randf() < 0.5 else "duck"
	if act == "out":
		if _left >= int(FEAR.CARS.left):
			act = "duck"
		else:
			_left += 1
			_left_t = 25.0
	f.phase = act
	match act:
		"back": f.t = rng.randf_range(FEAR.CARS.back[0], FEAR.CARS.back[1])
		"duck": f.t = rng.randf_range(FEAR.CARS.duck[0], FEAR.CARS.duck[1])
		"rush": f.t = FEAR.CARS.rush


var _turn := 0


func update(delta: float, player: Player, vehicles: Array[Vehicle], npcs: Array[Npc]) -> Array:
	var events := []
	_vehicles = vehicles
	_sort_walkers(npcs)
	_turn += 1
	_left_t -= delta
	if _left_t <= 0.0:
		_left = 0
	sirens.clear()
	for w in vehicles:
		if w.siren and w.speed > 3.0:
			sirens.append(w)
	var i := 0
	for d in drivers.duplicate():
		if not is_instance_valid(d.v):
			drivers.erase(d)
			continue
		var v: Vehicle = d.v
		i += 1
		if v.wrecked:
			events.append({"kind": "wreck", "v": v})
			continue
		if v.bullet:
			v.bullet = false
			if not d.has("halt") and not d.has("fear"):
				d.fear = {"phase": "wait", "t": rng.randf_range(0.12, 0.35), "at": player.pos2, "hit": true}
		elif v.last_hit > 3.0:
			v.say(LINES.crash[rng.randi() % LINES.crash.size()], 2.0)
		v.last_hit = 0.0
		# Un conducteur regarde et décide un tour sur deux (chacun le sien), un sur quatre hors de l'écran, et
		# garde le pied où il est entre-temps.
		d.late = float(d.get("late", 0.0)) + delta
		if (_turn + i) % (THINK_EVERY if v.seen or d.has("halt") else THINK_EVERY * 2) != 0 and not v.ai_controls.is_empty():
			continue
		var dt: float = d.late
		d.late = 0.0
		_drive(d, dt, player, vehicles, npcs, events)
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
	if d.has("fear") and _panic(d, delta, player, vehicles, events):
		return
	var cruise := minf(cruise_of(lane), float(v.spec.max_speed) * 0.85)
	var corner: float = cfg.get("corner", 4.5)
	if d.has("fear") and d.fear.phase == "rush":
		cruise = minf(cruise * float(FEAR.CARS.rush_pace), float(v.spec.max_speed) * 0.85)
		corner *= 1.2
	var slow_at := 12.0
	if cruise > 10.0:
		# Sur la nationale, on freine de plus loin ; les virages y sont plus larges.
		slow_at = 24.0
		corner = 6.5

	# Vitesse voulue : vitesse en ville, moins dans les virages.
	var target_v := cruise
	var to_corner := lanes.to_next_corner(lane, s)
	if to_corner < slow_at:
		target_v = lerpf(minf(corner, cruise), cruise, to_corner / slow_at)
	if absf(here.lat - d.offset) > 1.5:
		target_v = minf(target_v, 4.0)

	# Ce qu'il y a devant.
	d.skip_t = maxf(0.0, d.get("skip_t", 0.0) - delta)
	d.go = 3.0 if d.wait >= 6.0 else maxf(0.0, d.get("go", 0.0) - delta)
	var obs := _obstacle_ahead(d, s, player, vehicles, npcs)
	d.blocked_by = obs.vehicle if obs.dist < 8.0 else null
	# Des voitures qui s'attendent en rond au carrefour : celle qui a la voie la plus libre passe, les autres
	# patientent. Trop serrées pour passer : elles reculent un peu (pas le bus) ; en dernier recours, on force.
	if obs.vehicle != null and d.wait > 2.5 and d.skip_t <= 0.0:
		var ring := _ring_of(d)
		if not ring.is_empty():
			var first := _goes_first(d, ring)
			if (first and _side_gap(d) > 1.0) or ((first or d.has("halt")) and d.wait > 14.0):
				d.skip = obs.vehicle
				d.skip_t = 3.0
				obs = _obstacle_ahead(d, s, player, vehicles, npcs)
			elif d.wait > 7.0 and d.wait < 13.0 and not d.has("halt") and d.backup <= 0.0 \
					and _clear_behind(v, player, vehicles):
				d.backup = 1.4
				d.wait = 3.0
	if obs.dist < INF:
		target_v = minf(target_v, sqrt(2.0 * DECEL * maxf(0.0, obs.dist - GAP)))

	# Un bus qui approche de son arrêt : il freine en douceur et se serre le long du trottoir.
	var pull := 0.0
	if float(d.get("halt", -1.0)) >= 0.0:
		var to := lanes.ahead(lane, s, d.halt)
		if to > lanes.length(lane) / 2.0:
			to = 0.0
		if to < 26.0:
			pull = d.pull
		target_v = minf(target_v, sqrt(2.0 * 1.6 * maxf(0.0, to - 0.25)))
		if d.dwell:
			target_v = 0.0

	# Une sirène derrière : on se serre à droite et on la laisse passer.
	if d.get("halt") == null and to_corner > 7.0 and not sirens.is_empty() and _siren_near(v):
		pull = 1.25
		target_v = minf(target_v, 2.2)
		d.yielding = 0.6
	elif float(d.get("yielding", 0.0)) > 0.0:
		d.yielding -= delta
		target_v = minf(target_v, 2.6)

	# Bloqué derrière quelqu'un : on attend, on klaxonne si c'est le joueur, puis on contourne une voiture arrêtée.
	d.honk_cd = maxf(0.0, d.honk_cd - delta)
	if obs.dist < 8.0 and absf(v.speed) < 0.5:
		d.wait += delta
		if obs.player and d.wait > 1.5 and d.honk_cd <= 0:
			d.honk_cd = 4.0
			v.say(LINES.horn[rng.randi() % LINES.horn.size()], 1.6)
			events.append({"kind": "honk", "v": v})
		var blocker: Vehicle = obs.vehicle
		# Quelqu'un planté au milieu de la rue : on proteste, puis on le contourne au pas.
		if obs.player and blocker == null and d.wait > AROUND_AFTER and d.around == Vector2.INF and player.speed() < 0.4 and not d.has("halt") \
				and not _at_works(v.pos2):
			var side := _way_round(d, s, player.pos2, vehicles)
			if side != 0.0:
				d.around = player.pos2
				d.around_to = side
				if _nose_gap(v, player.pos2) < AROUND_ROOM and _clear_behind(v, player, vehicles):
					d.backup = 3.5
		if blocker and d.overtake == null and d.wait > 3.5 and absf(blocker.speed) < 0.3 and blocker.driver.is_empty() and not _at_works(blocker.pos2):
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
	if d.overtake != null and _at_works(v.pos2) and absf(v.speed) < 3.0:
		# Il doublait quand les secours sont arrivés : il recule et reprend sa file.
		d.overtake = null
		d.backup = 1.8
	var want_offset := -5.0 if d.overtake != null else pull
	if d.around != Vector2.INF:
		var gone := lanes.ahead(lane, s, lanes.project(lane, d.around).s)
		if player.vehicle != null or player.pos2.distance_to(d.around) > 1.6 or gone > lanes.length(lane) / 2.0 and lanes.length(lane) - gone > float(v.spec.length) / 2.0 + 1.5:
			# Passé, ou il a bougé : on reprend sa file.
			d.around = Vector2.INF
		else:
			want_offset = d.around_to
			var room := _nose_gap(v, player.pos2)
			target_v = minf(target_v, 3.2)
			if d.backup > 0.0 and room >= AROUND_ROOM:
				d.backup = 0.0
			elif _alongside(v, player.pos2, d.around_to < float(lanes.project(lane, player.pos2).lat)):
				# Son nez l'a déjà passé et elle s'écarte de lui : elle continue au pas (une voiture derrière l'empêcherait de reculer).
				target_v = minf(target_v, 1.2)
			elif _in_the_way(v, player.pos2):
				# Pas encore assez déportée : elle avance au pas, et recommence plutôt que de le frôler.
				target_v = minf(target_v, clampf(room * 0.8, 1.2, 3.2)) if room > 0.7 else 0.0
				if room <= 0.7 and d.backup <= 0.0 and absf(v.speed) < 0.3 and _clear_behind(v, player, vehicles):
					d.backup = 3.5
	# Un bus ne se déporte qu'en roulant (il est long).
	var drift := minf(2.5, absf(v.speed) * 0.22) if d.has("halt") and d.overtake == null else 2.5
	d.offset = move_toward(d.offset, want_offset, delta * drift)
	if d.overtake != null:
		target_v = minf(target_v, 5.0)

	# Direction : viser un point un peu plus loin sur la voie.
	var look := 4.5 + absf(v.speed) * 0.45 if d.around == Vector2.INF else 3.4
	var aim := lanes.point_at(lane, s + look)
	aim += TrafficLanes._right(lanes.dir_at(lane, s + look)) * d.offset
	var diff := angle_difference(v.heading, (aim - v.pos2).angle())
	if d.around != Vector2.INF and player.vehicle == null:
		# Tant qu'il est contre l'aile, on ne se redresse pas vers lui.
		var by := v.to_local2(player.pos2)
		var close := float(v.spec.width) / 2.0 + Player.RADIUS + 0.35
		if by.x > -0.5 and by.x < float(v.spec.length) / 2.0 + 1.2 and absf(by.y) < close and absf(by.y) > float(v.spec.width) / 2.0 and signf(diff) == signf(by.y):
			diff = 0.0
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
	if d.around != Vector2.INF:
		# Au pas, elle braque court : il faut sortir de la file en quelques mètres.
		v.ai_controls.pivot = clampf(diff * 1.6, -1.0, 1.0)


## La ronde de voitures qui s'attendent les unes les autres, à partir de d ; vide s'il n'y en a pas.
func _ring_of(d: Dictionary) -> Array[Dictionary]:
	var ring: Array[Dictionary] = [d]
	var cur := d
	while ring.size() <= 6:
		var next := driver_of(cur.blocked_by) if is_instance_valid(cur.blocked_by) else {}
		if next.is_empty() or next.wait <= 2.5:
			return []
		if is_same(next, d):
			return ring if ring.size() > 1 else [] as Array[Dictionary]
		if ring.any(func(r): return is_same(r, next)):
			return []
		ring.append(next)
		cur = next
	return []


## Est-ce à d de passer ? (Celle dont la voie est la moins barrée par la suivante.)
func _goes_first(d: Dictionary, ring: Array[Dictionary]) -> bool:
	var mine := _side_gap(d)
	for o in ring:
		if not is_same(o, d) and _side_gap(o) > mine - 0.3 and (_side_gap(o) > mine or drivers.find(o) < drivers.find(d)):
			return false
	return true


## Écart entre la voie de d et la voiture qui la bloque.
func _side_gap(d: Dictionary) -> float:
	return absf(lanes.project(d.lane, (d.blocked_by as Vehicle).pos2).lat)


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
		# Quelqu'un à pied le long de la caisse (et pas devant) n'empêche pas de repartir.
		if veh == null and dist < -0.9:
			return
		if dist < best.dist:
			best.dist = dist
			best.player = is_player
			best.vehicle = veh
	var car_w: float = v.spec.width / 2.0
	# Ce qui est hors du couloir devant nous est écarté d'un coup d'œil.
	var path := lanes.corridor(lane, s - 6.0, LOOK_FAR + 12.0).grow(car_w + 2.0 + absf(d.offset))
	var around := Rect2(v.pos2, Vector2.ZERO).grow(14.0).merge(path.grow(3.0))
	# On va couper la voie d'en face (virage serré à gauche) : ceux qui arrivent passent d'abord.
	var ahead_dir := lanes.dir_at(lane, fposmod(s + 6.0 + half_len, lanes.length(lane)))
	var turns_left: bool = angle_difference(v.heading, ahead_dir.angle()) < -0.45
	for o in vehicles:
		if o == v or o == d.overtake or (o == d.get("skip") and d.get("skip_t", 0.0) > 0.0):
			continue
		if not around.has_point(o.pos2) or v.pos2.distance_squared_to(o.pos2) > (LOOK_FAR + 8.0) * (LOOK_FAR + 8.0):
			continue
		var o_w: float = o.spec.width / 2.0
		var f: Vector2 = o.forward * (o.spec.length / 2.0 - o_w)
		var is_player := o == player.driven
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
	# Le bus a la priorité : on s'arrête avant la courbe qu'il va balayer (il est long, il ne peut pas se décaler).
	if not d.has("halt"):
		for b: Dictionary in drivers:
			if not b.has("halt") or not b.has("s") or b.dwell or b.v == d.get("skip") \
					or v.pos2.distance_squared_to(b.v.pos2) > 36.0 * 36.0:
				continue
			for k in 7:
				var bs := float(b.s) + 1.0 + k * 2.6
				var p := lanes.point_at(b.lane, bs)
				if v.pos2.distance_squared_to(p) > 400.0:
					continue
				var q := lanes.project_ahead(lane, p, s, LOOK_FAR + 6.0)
				if q.is_empty() or absf(q.lat) > car_w + 1.75 or (q.dir as Vector2).dot(lanes.dir_at(b.lane, bs)) > 0.75:
					continue
				var front := lanes.ahead(lane, s, q.s) - half_len
				# L'avant est déjà dans la courbe : on la dégage.
				if front < 0.2 or front > LOOK_FAR:
					continue
				if front - 2.0 < best.dist:
					best.dist = front - 2.0
					best.player = false
					best.vehicle = b.v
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
	if not is_same(_walkers_of, npcs):
		_sort_walkers(npcs)
	for p: Vector2 in _on_road:
		# Loin de la voie : rien à voir (test rapide avant le reste).
		if path.has_point(p):
			consider.call(p, Npc.RADIUS, car_w + Npc.RADIUS + 0.4, false, null)
	# Un piéton qui s'engage sur un passage piéton : on s'arrête avant les bandes.
	# Au bout d'un moment, chacun attend l'autre : la voiture passe (sauf si quelqu'un est devant elle, vu plus haut).
	if not _crossing.is_empty() and float(d.get("wait", 0.0)) < 6.0 and float(d.get("go", 0.0)) <= 0.0:
		for c in lanes.lanes[lane].crossings:
			# Déjà engagé sur le passage : on le dégage au lieu d'attendre dessus.
			if lanes.ahead(lane, s, c.s) < half_len + 0.4:
				continue
			for w: Array in _crossing.get(c.index, []):
				var to_point: Vector2 = c.point - w[0]
				if v.pos2.distance_squared_to(w[0]) > (LOOK_FAR + 12.0) * (LOOK_FAR + 12.0) \
						or to_point.length() > 12.0 or to_point.dot(w[1]) < -1.5:
					continue
				var dist := lanes.ahead(lane, s, c.s) - half_len - 1.6
				if dist < best.dist and lanes.ahead(lane, s, c.s) < LOOK_FAR:
					best.dist = dist
					best.player = false
					best.vehicle = null
	return best


## Au bout de combien de temps (s) on contourne quelqu'un qui ne bouge pas.
const AROUND_AFTER := 4.0
## Place (m) entre le pare-chocs et lui pour réussir à se déporter ; en dessous, on recule d'abord.
const AROUND_ROOM := 4.2


## Du pare-chocs à quelqu'un devant (m).
func _nose_gap(v: Vehicle, p: Vector2) -> float:
	return v.to_local2(p).x - float(v.spec.length) / 2.0 - Player.RADIUS


## Est-il devant la caisse, là où elle va passer ?
func _in_the_way(v: Vehicle, p: Vector2) -> bool:
	var l := v.to_local2(p)
	return l.x > 0.0 and absf(l.y) < float(v.spec.width) / 2.0 + Player.RADIUS + 0.2


## Est-il déjà à hauteur du flanc, sans le toucher, du côté opposé à celui où elle va (to_left : elle va à gauche) ?
func _alongside(v: Vehicle, p: Vector2, to_left: bool) -> bool:
	var l := v.to_local2(p)
	return l.x > 0.0 and l.x < float(v.spec.length) / 2.0 and (l.y > 0.0) == to_left and absf(l.y) > float(v.spec.width) / 2.0 + Player.RADIUS + 0.02


## De combien se décaler (m, + à droite) pour passer à côté de quelqu'un à pied en p ; 0 : pas de place pour l'instant.
func _way_round(d: Dictionary, s: float, p: Vector2, vehicles: Array[Vehicle]) -> float:
	var v: Vehicle = d.v
	var q := lanes.project(d.lane, p)
	var room: float = float(v.spec.width) / 2.0 + Player.RADIUS + 0.75
	var right := float(q.lat) + room
	var left := float(q.lat) - room
	# À droite s'il reste assez de rue (il est du côté de la voie d'en face), sinon à gauche si personne n'arrive.
	if right <= 1.0 and _strip_free(d, s, right, vehicles):
		return right if absf(right) > 0.05 else 0.05
	if left < -1.6 and not _oncoming_clear(d, s, vehicles):
		return 0.0
	return left if left > -5.4 and _strip_free(d, s, left, vehicles) else 0.0


## La bande de rue décalée de lat est-elle libre sur une quinzaine de mètres (murs, voitures garées) ?
func _strip_free(d: Dictionary, s: float, lat: float, vehicles: Array[Vehicle]) -> bool:
	var v: Vehicle = d.v
	for k in range(1, 8):
		var at := lanes.point_at(d.lane, s + k * 2.0)
		at += TrafficLanes._right(lanes.dir_at(d.lane, s + k * 2.0)) * lat
		if world.blocked(at, float(v.spec.width) / 2.0):
			return false
		for o in vehicles:
			if o != v and o.pos2.distance_squared_to(at) < pow(float(o.spec.width) / 2.0 + float(v.spec.width) / 2.0 + 0.1, 2.0):
				return false
	return true


## Des secours travaillent près d'ici.
func _at_works(p: Vector2) -> bool:
	for q in works:
		if q.distance_to(p) < WORKS:
			return true
	return false


## Personne en face sur la voie d'en face, assez loin pour doubler.
func _oncoming_clear(d: Dictionary, s: float, vehicles: Array[Vehicle]) -> bool:
	var v: Vehicle = d.v
	for o in vehicles:
		if o == v or o == d.overtake or o.pos2.distance_to(v.pos2) > 40.0:
			continue
		var q := lanes.project(d.lane, o.pos2)
		var ds := lanes.ahead(d.lane, s, q.s)
		# (Garé au bord ou sur le trottoir d'en face : il ne vient pas à notre rencontre.)
		if o.driver.is_empty() and absf(o.speed) < 0.3 and q.lat < -6.4 - float(o.spec.width) * 0.2:
			continue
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
			if d.has("halt"):
				# Un bus de la ligne reste à peu près où il en est.
				s = fposmod(float(d.get("s", 0.0)) + 15.0 + i * 6.0, lanes.length(d.lane))
			var p := lanes.point_at(d.lane, s)
			if p.distance_to(player_pos) > SPAWN_AWAY and _room_at(p, vehicles, 12.0):
				v.place(p, lanes.dir_at(d.lane, s).angle())
				d.wait = 0.0
				d.overtake = null
				break
