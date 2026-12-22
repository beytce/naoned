class_name PortLife
extends Node3D
## La vie du port de commerce (étape 21) : portiques à conteneurs, grue à flèche, palettes, chariots
## élévateurs et dockers. Rien ne s'affiche ici : PortView lit l'état. Tout est à l'arrêt quand le joueur
## est loin. Les données viennent de « port » (data/zones/port.gd), en mètres réels.

## Le port vit quand le joueur est à moins de NEAR de son rectangle ; les dockers, à moins de CREW_NEAR d'eux.
const NEAR := 70.0
const CREW_NEAR := 95.0
const CREW_FAR := 125.0
const CURB := ZoneWorld.CURB

# ——— Portiques ———
const CONTAINER_H := 2.6
## Hauteur du palonnier (dessus du conteneur) pendant les trajets, vitesses (m/s), temps d'accrochage.
const TRAVEL_H := 12.0
const TROLLEY_SPEED := 3.2
const HOIST_SPEED := 2.3
const LOCK_TIME := 0.9
## Rangées à bord (écart en y depuis le milieu du navire) et à quai (écart depuis le milieu des rails).
const SHIP_ROWS := [-3.9, -1.3, 1.3, 3.9]
const QUAY_ROWS := [-2.7, 0.1]
## Étages possibles à chaque rangée du navire et du quai.
const ROOM := {"s0": 2, "s1": 1, "s2": 2, "s3": 1, "q0": 2, "q1": 2}
## Le camion à charger (boulot du joueur) : sa voie, entre les rangées du quai et le rail côté mer.
const TRUCK_Z := 3.0
const TRUCK_BED := 1.22
## Cabine du joueur : vitesses, chute au-delà de laquelle un conteneur casse.
const CAB_TROLLEY := 4.6
const CAB_HOIST := 3.4
const CAB_REACH := 1.25
const BREAK_FALL := 2.4

# ——— Grue à flèche ———
const JIB_SPEED := 0.75
const JIB_HOIST := 4.2
const JIB_TRAVEL := 6.6
const HOLD_DEPTH := 0.4

# ——— Chariots et palettes ———
const PALLET := Vector2(1.2, 1.0)
## Distance du centre du chariot au centre de la palette portée.
const FORK_REACH := 1.95
const FORK_TIME := 0.55
const FORK_UP := 0.32
## Portée pour prendre une palette, distance pour la poser juste dans une place.
const GRAB := 1.15
const SNAP := 1.35
const SHUTTLE_SPEED := 3.6

var world: ZoneWorld
var npcs: NpcManager
var add_vehicle: Callable
var remove_vehicle: Callable
var data: Dictionary
var rect := Rect2()
var active := false
## Le port travaille (heures d'ouverture, hors pauses) ; overtime : le petit boulot du joueur est en cours.
var working := true
var overtime := false
var hour := 9.0
var gantries: Array[Dictionary] = []
var jib := {}
## Palettes : {id, good, pos, ry, y (hauteur au-dessus du sol), on ("ground", "fork", "hook"), slot, role, body}.
var pallets: Array[Dictionary] = []
## Chariots du port : {v, base, id, shuttle (données) ou {}, …}.
var forklifts: Array[Dictionary] = []
var crew: Array[Dictionary] = []
## Hangars où l'on entre (étape 22) : {id, it, key, gap (Rect2), slide (0 fermé … 1 ouvert), open, forced}.
var hangars: Array[Dictionary] = []
const DOOR_SLIDE := 1.6
## Les navires (étape 22) et le camion du boulot « conteneurs » ({} : aucun).
var harbor: Harbor
var truck := {}
var truck_wanted := false
## Grue conduite par le joueur : {} ou {"crane": portique ou grue à flèche, "jib": bool}.
var cab := {}
## Ce que le joueur a fait avec la grue, lu puis vidé par le jeu : [{kind: "truck"|"placed"|"broken"|"splash"|"crush", …}].
var events: Array = []
var _trucks := 0
var _eye := Vector2.ZERO
var rng := RandomNumberGenerator.new()
## Bruits à jouer ce tour-ci : [{sound, pos, volume}], vidés par le jeu.
var noises: Array = []
var _next := 0
var _goods := 0
var _grid: AStarGrid2D
var _grid_row := 0
var _grid_rect := Rect2(556, 179, 206, 48)
const GRID := 0.8


func _init(w: ZoneWorld, n: NpcManager, adder: Callable, remover: Callable) -> void:
	world = w
	npcs = n
	add_vehicle = adder
	remove_vehicle = remover
	name = "PortVivant"
	rng.seed = 77
	data = world.zone.get("port", {})
	if data.is_empty():
		return
	for d: Dictionary in world.zone.get("districts", []):
		if d.id == "port":
			rect = Rect2(d.x, d.y, d.w, d.h)
	harbor = Harbor.new(data)
	var cargo: Dictionary = data.ships[0]
	for g: Dictionary in data.gantries:
		var base: int = g.seed
		var stacks := _ship_load(base)
		var c := {"def": g, "pos": Vector2(g.x, g.y), "stacks": stacks, "move": 0, "phase": "go", "t": 0.0, "wait": rng.randf() * 4.0,
			"mode": "unload", "from": "", "to": "", "manual": false, "vz": 0.0, "vh": 0.0, "sway": 0.0, "sway_v": 0.0, "seed": base,
			"z": -2.0, "h": TRAVEL_H, "held": "", "ship_z": float(cargo.y) - float(g.y), "deck": float(cargo.deck), "bodies": {}, "moving": false}
		for q in ["q0", "q1"]:
			c.bodies[q] = _box_body(Vector2(g.x, float(g.y) + QUAY_ROWS[int(q.right(1))]), Vector2(6.06, 2.44), 0.0)
		# Un chargement déjà entamé : le quai n'est pas vide en arrivant.
		var start := 2 + base % 3
		for i in start:
			_choose(c, true)
			if c.from != "":
				stacks[c.to].append(stacks[c.from].pop_back())
		c.from = ""
		c.to = ""
		gantries.append(c)
		_sync_stacks(c)
	var j: Dictionary = data.jib
	jib = {"def": j, "pos": Vector2(j.x, j.y), "angle": deg_to_rad(float(j.ship_angle) - 40.0), "h": JIB_TRAVEL, "phase": "idle", "goal": 0.0,
		"pallet": {}, "slot": "", "t": 0.0, "mode": "load", "moving": false,
		"manual": false, "vh": 0.0, "va": 0.0}
	for it: Dictionary in world.interiors:
		if it.def.has("hangar"):
			hangars.append({"id": it.def.id, "it": it, "key": String(it.def.id) + ":hangar_door", "gap": ZoneWorld.door_rect(it), "slide": 1.0,
				"open": true, "forced": false})
	for k in data.npc_stock.size():
		_add_pallet(Vector2(data.npc_stock[k][0], data.npc_stock[k][1]), 0.0, "npc")
	refill_job_stock()
	for d: Dictionary in data.depot:
		_add_forklift(d, {})
	for s: Dictionary in data.shuttles:
		if s.kind == "rows":
			for p: Array in s.a:
				_add_pallet(Vector2(p[0], p[1]), PI / 2.0, "rows")
		var at: Array = _shuttle_home(s)
		_add_forklift({"x": at[0].x, "y": at[0].y, "heading": rad_to_deg(at[1])}, s)
	for i in data.dockers.size():
		var def: Dictionary = data.dockers[i]
		crew.append({"def": def, "n": null, "i": i, "stage": "work", "path": PackedVector2Array(), "k": 0, "t": rng.randf() * 3.0,
			"side": 0, "load": false, "stuck": 0.0, "gone": 0.0, "goal": Vector2.INF, "lost": 0.0})


## Les six conteneurs qu'un portique peut prendre à bord (couleurs selon la graine).
static func _ship_load(base: int) -> Dictionary:
	var colors := ["#b8463a", "#3a6a94", "#4a7f64", "#d3a13c", "#8d949a", "#cf7238", "#33455f", "#e6e0d0"]
	var stacks := {"q0": [], "q1": []}
	for k in SHIP_ROWS.size():
		stacks["s%d" % k] = [colors[(base + k * 3) % 8], colors[(base + k * 3 + 1) % 8]] if k % 2 == 0 else [colors[(base + k * 3) % 8]]
	return stacks


## Un obstacle posé ou enlevé en cours de partie (pile sur le quai, palette).
func _box_body(at: Vector2, size: Vector2, ry: float, h := 2.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, h, size.y)
	shape.shape = box
	shape.position.y = h / 2.0
	body.add_child(shape)
	body.position = Vector3(at.x, 0, at.y)
	body.rotation.y = ry
	add_child(body)
	return body


static func _enable(body: StaticBody3D, on: bool) -> void:
	(body.get_child(0) as CollisionShape3D).set_deferred("disabled", not on)


# ————————————————————————— Horaires —————————————————————————

func on_break() -> bool:
	for b: Array in data.get("breaks", []):
		if hour >= b[0] and hour < b[1]:
			return true
	return false


func open() -> bool:
	return DayClock.open_at(hour, data.get("hours", [])) if not data.is_empty() else false


# ————————————————————————— Boucle —————————————————————————

func update(delta: float, player: Player, vehicles: Array[Vehicle], h: float) -> void:
	noises.clear()
	if data.is_empty():
		return
	hour = h
	_harbor(delta)
	var was := working
	working = open() and not on_break()
	var p := player.pos2
	active = rect.grow(NEAR).has_point(p)
	if not active:
		_far_away(p)
		return
	if working != was and rect.grow(20.0).has_point(p):
		# La sirène du port : début et fin du travail.
		noises.append({"sound": "port_horn", "pos": jib.pos, "volume": -4.0})
	var people := _people(player)
	_hangar_doors(delta, player, people)
	for c in gantries:
		if not c.manual:
			_gantry(c, delta, people)
	if not jib.manual:
		_jib(delta, people)
	_truck(delta, people, vehicles)
	for f in forklifts:
		_forklift(f, delta, player, people, vehicles)
	_build_grid()
	for d in crew:
		_docker(d, delta, player)


## Le joueur est loin : dockers partis, chariots empruntés remis à leur place, réserve complétée.
func _far_away(p: Vector2) -> void:
	for d in crew:
		if d.n != null:
			_dismiss(d)
	for h in hangars:
		h.forced = false
	for f in forklifts:
		var v: Vehicle = f.v
		if v.occupied or v.pos2.distance_to(p) < 130.0 or f.base.distance_to(p) < 130.0:
			continue
		if v.pos2.distance_to(f.base) > 1.0 or v.health < Vehicle.MAX_HEALTH:
			_reset_forklift(f)
	if not overtime:
		refill_job_stock()


## Portes des hangars : ouvertes aux heures du port, ou forcées ; jamais refermées sur quelqu'un.
func _hangar_doors(delta: float, player: Player, people: Array[Vector2]) -> void:
	for h in hangars:
		var inside: bool = (h.it.inner as Rect2).grow(0.5).has_point(player.pos2)
		var want: bool = open() or h.forced or inside
		if not want and h.open:
			var gap: Rect2 = (h.gap as Rect2).grow(1.6)
			for p in people:
				want = want or gap.has_point(p)
			for f in forklifts:
				want = want or gap.grow(1.0).has_point((f.v as Vehicle).pos2)
		if want != h.open:
			h.open = want
			noises.append({"sound": "port_forks", "pos": (h.gap as Rect2).get_center(), "volume": -8.0})
		h.slide = move_toward(h.slide, 1.0 if h.open else 0.0, delta / DOOR_SLIDE)
		var free: bool = h.open and h.slide > 0.35
		if world.door_open(h.key) != free:
			world.set_door(h.key, free)


## Tous ceux qui ne doivent pas passer sous une charge ou sous des roues.
func _people(player: Player) -> Array[Vector2]:
	_eye = player.pos2
	var out: Array[Vector2] = []
	# Dans une cabine ou sur un pont, il ne gêne personne au sol.
	if not player.carried:
		out.append(player.pos2)
	for n in npcs.npcs:
		if n.visible and n.alive and is_nan(n.deck_y) and rect.grow(5.0).has_point(n.pos2):
			out.append(n.pos2)
	return out


static func _toward(a: float, b: float, step: float) -> float:
	return move_toward(a, b, step)


# ————————————————————————— Portiques —————————————————————————

func row_z(c: Dictionary, stack: String) -> float:
	var k := int(stack.right(1))
	return c.ship_z + SHIP_ROWS[k] if stack.begins_with("s") else QUAY_ROWS[k]


## Hauteur du dessus de la pile (repère du sol du quai).
func stack_top(c: Dictionary, stack: String, count: int) -> float:
	return (float(c.deck) if stack.begins_with("s") else CURB) + count * CONTAINER_H


## Les navires avancent selon l'heure ; un navire attend tant qu'une grue travaille au-dessus de lui.
func _harbor(delta: float) -> void:
	var over := [false, false]
	for c in gantries:
		over[0] = over[0] or (float(c.z) > 9.0 and float(c.h) < float(c.deck) + 7.6)
	over[1] = jib.phase in ["down_ship", "down_hold", "up_quay"] or (jib.manual and _over_hold() and float(jib.h) < 4.0)
	for s in harbor.ships:
		s.hold = over[s.i] or s.get("job", false)
	harbor.update(delta, hour)
	for e in harbor.events:
		var s: Dictionary = harbor.ships[e.i]
		if e.kind in ["leaving", "arriving"]:
			noises.append({"sound": "port_horn", "pos": s.pos, "volume": 0.0})
		if e.kind == "docked":
			# Un nouveau chargement est arrivé.
			if e.i == 0:
				for c in gantries:
					var fresh := _ship_load(int(c.seed) + rng.randi() % 8)
					for k in fresh:
						if k.begins_with("s"):
							c.stacks[k] = fresh[k]
					c.mode = "unload"


## Le prochain conteneur à bouger : du navire vers le quai, puis l'inverse. Rien si le navire n'est pas là.
func _choose(c: Dictionary, ship: bool) -> void:
	c.from = ""
	c.to = ""
	if not ship:
		return
	for turn in 2:
		var src: Array = ["s0", "s2", "s1", "s3"] if c.mode == "unload" else ["q1", "q0"]
		var dst: Array = ["q0", "q1"] if c.mode == "unload" else ["s3", "s1", "s2", "s0"]
		for a: String in src:
			if c.stacks[a].is_empty():
				continue
			for b: String in dst:
				if c.stacks[b].size() < int(ROOM[b]):
					c.from = a
					c.to = b
					return
		c.mode = "load" if c.mode == "unload" else "unload"


## Boulot « conteneurs » : de quoi charger tous les camions (le portique g1 lui est réservé).
func stock_containers() -> void:
	var c: Dictionary = gantries[0]
	var n: int = 1 if c.held != "" else 0
	for k in c.stacks:
		n += c.stacks[k].size()
	if n < 6 and not c.manual:
		c.stacks = _ship_load(int(c.seed) + rng.randi() % 8)
		c.from = ""
		c.to = ""
		_sync_stacks(c)


## Un endroit où poser ce que le portique tient ("" : aucun pour l'instant).
func _place_for(c: Dictionary) -> String:
	for b: String in (["q0", "q1", "s0", "s1", "s2", "s3"] if c.mode == "unload" else ["s3", "s1", "s2", "s0", "q0", "q1"]):
		if c.stacks[b].size() < int(ROOM[b]) and (b.begins_with("q") or harbor.ready(0)):
			return b
	return ""


func _gantry(c: Dictionary, delta: float, people: Array[Vector2]) -> void:
	c.moving = false
	if c.wait > 0.0:
		c.wait -= delta
		return
	c.vz = 0.0
	c.vh = 0.0
	c.sway = lerpf(c.sway, 0.0, minf(1.0, delta * 3.0))
	c.sway_v = 0.0
	# À la pause, le grutier finit le mouvement en cours et s'arrête, crochet haut.
	if c.phase == "go":
		if c.held == "":
			if not working:
				c.h = _toward(c.h, TRAVEL_H, HOIST_SPEED * delta)
				return
			if c.from == "" or c.stacks[c.from].is_empty() or not harbor.ready(0):
				_choose(c, harbor.ready(0) and not c.get("reserved", false))
				if c.from == "":
					c.wait = 1.0
					return
		elif c.to == "" or c.stacks[c.to].size() >= int(ROOM[c.to]) or (c.to.begins_with("s") and not harbor.ready(0)):
			c.to = _place_for(c)
			if c.to == "":
				c.h = _toward(c.h, TRAVEL_H, HOIST_SPEED * delta)
				return
	var stack: String = c.from if c.held == "" else c.to
	if stack == "":
		c.phase = "go"
		return
	var z := row_z(c, stack)
	match String(c.phase):
		"go":
			c.moving = true
			c.h = _toward(c.h, TRAVEL_H, HOIST_SPEED * delta)
			c.z = _toward(c.z, z, TROLLEY_SPEED * delta) if c.h > 9.6 else c.z
			if is_equal_approx(c.h, TRAVEL_H) and is_equal_approx(c.z, z):
				c.phase = "down"
		"down":
			# Quelqu'un dessous : la charge attend.
			if stack.begins_with("q") and _under(Vector2(c.pos.x, c.pos.y + z), Vector2(3.6, 1.9), people):
				return
			c.moving = true
			var count: int = c.stacks[stack].size()
			var goal := stack_top(c, stack, count + (0 if c.held == "" else 1))
			c.h = _toward(c.h, goal, HOIST_SPEED * delta * (0.45 if c.h - goal < 0.8 else 1.0))
			if is_equal_approx(c.h, goal):
				c.phase = "lock"
				c.t = LOCK_TIME
				noises.append({"sound": "port_clank", "pos": Vector2(c.pos.x, c.pos.y + z), "volume": -9.0})
		"lock":
			c.t -= delta
			if c.t <= 0.0:
				if c.held == "":
					if not c.stacks[stack].is_empty():
						c.held = c.stacks[stack].pop_back()
				else:
					c.stacks[stack].append(c.held)
					c.held = ""
					c.from = ""
					c.move = int(c.move) + 1
					if c.move % 4 == 0:
						c.wait = 5.0
				_sync_stacks(c)
				c.phase = "go"


func _sync_stacks(c: Dictionary) -> void:
	for q in ["q0", "q1"]:
		_enable(c.bodies[q], not c.stacks[q].is_empty())


func _under(at: Vector2, half: Vector2, people: Array[Vector2]) -> bool:
	for p in people:
		if absf(p.x - at.x) < half.x and absf(p.y - at.y) < half.y:
			return true
	return false


# ————————————————————————— Grue à flèche —————————————————————————

## Position d'une place du quai : « n0 »… (dockers), « j0 »… (petit boulot), « ship » (la cale).
func slot_pos(slot: String) -> Vector2:
	return jib.pos + Vector2.from_angle(slot_angle(slot)) * float(jib.def.reach)


func slot_angle(slot: String) -> float:
	if slot == "ship":
		return deg_to_rad(jib.def.ship_angle)
	var list: Array = jib.def.npc_slots if slot.begins_with("n") else jib.def.job_slots
	return deg_to_rad(list[int(slot.right(1))])


func slot_names(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for k in (jib.def.npc_slots if prefix == "n" else jib.def.job_slots).size():
		out.append("%s%d" % [prefix, k])
	return out


func in_slot(slot: String) -> Dictionary:
	for p in pallets:
		if p.slot == slot:
			return p
	return {}


func _npc_count(prefix: String) -> int:
	return pallets.filter(func(p): return p.slot.begins_with(prefix)).size()


## Le travail suivant de la grue : d'abord les palettes du joueur, puis celles des dockers ; quand tout
## est à bord, elle redescend des marchandises que les chariots rentrent au hangar.
func _jib_job() -> void:
	if not harbor.ready(1):
		return
	for s in slot_names("j"):
		var p := in_slot(s)
		if not p.is_empty() and p.on == "ground":
			jib.merge({"slot": s, "goal": slot_angle(s), "phase": "swing_get"}, true)
			return
	if not working:
		return
	if jib.mode == "load":
		for s in slot_names("n"):
			var p := in_slot(s)
			if not p.is_empty() and p.on == "ground":
				jib.merge({"slot": s, "goal": slot_angle(s), "phase": "swing_get"}, true)
				return
		if pallets.filter(func(p): return p.role == "npc").is_empty():
			jib.mode = "unload"
	else:
		var out := pallets.filter(func(p): return p.role == "npc").size()
		if out >= data.npc_stock.size():
			if _npc_count("n") == 0 and pallets.filter(func(p): return p.role == "npc" and p.on == "fork").is_empty():
				jib.mode = "load"
			return
		for s in slot_names("n"):
			if in_slot(s).is_empty():
				jib.merge({"slot": s, "goal": slot_angle("ship"), "phase": "swing_hold"}, true)
				return


func _swing(delta: float) -> bool:
	var left: float = wrapf(float(jib.goal) - float(jib.angle), -PI, PI)
	var speed := JIB_SPEED * clampf(absf(left) * 2.2 + 0.12, 0.12, 1.0)
	jib.angle = wrapf(jib.angle + clampf(left, -speed * delta, speed * delta), -PI, PI)
	return absf(left) < 0.004


func _jib(delta: float, people: Array[Vector2]) -> void:
	jib.moving = jib.phase != "idle"
	var hook := jib_hook()
	match String(jib.phase):
		"idle":
			jib.t -= delta
			if jib.t <= 0.0:
				jib.t = 0.3
				_jib_job()
		"swing_get":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if jib.h > 3.4 and _swing(delta):
				jib.phase = "down_get"
		"down_get":
			var p := in_slot(jib.slot)
			if p.is_empty() or p.on != "ground":
				jib.phase = "idle"
				return
			jib.h = _toward(jib.h, 0.0, JIB_HOIST * delta)
			if jib.h <= 0.0:
				p.on = "hook"
				_enable(p.body, false)
				jib.pallet = p
				jib.phase = "up"
				jib.goal = slot_angle("ship")
				noises.append({"sound": "port_clank", "pos": hook, "volume": -14.0})
		"up":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if jib.h > 4.6:
				jib.phase = "swing_ship"
		"swing_ship":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if _swing(delta):
				jib.phase = "down_ship"
		"down_ship":
			if not harbor.docked(1):
				# Le caboteur est parti : la palette redescend sur le quai.
				jib.slot = _free_npc_slot()
				if jib.slot != "":
					jib.goal = slot_angle(jib.slot)
					jib.phase = "swing_quay"
				return
			jib.h = _toward(jib.h, HOLD_DEPTH, JIB_HOIST * delta)
			if jib.h <= HOLD_DEPTH:
				_drop_pallet(jib.pallet)
				jib.pallet = {}
				jib.phase = "back"
		"back":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if jib.h > 5.0:
				jib.phase = "idle"
				jib.t = 0.0
		"swing_hold":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if jib.h > 4.6 and _swing(delta):
				jib.phase = "down_hold"
		"down_hold":
			if not harbor.ready(1):
				jib.phase = "back"
				return
			jib.h = _toward(jib.h, HOLD_DEPTH, JIB_HOIST * delta)
			if jib.h <= HOLD_DEPTH:
				var p := _add_pallet(hook, 0.0, "npc")
				p.on = "hook"
				_enable(p.body, false)
				jib.pallet = p
				jib.phase = "up_quay"
		"up_quay":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if jib.h > 4.6:
				jib.goal = slot_angle(jib.slot)
				jib.phase = "swing_quay"
		"swing_quay":
			jib.h = _toward(jib.h, JIB_TRAVEL, JIB_HOIST * delta)
			if _swing(delta):
				jib.phase = "down_quay"
		"down_quay":
			var at := slot_pos(jib.slot)
			if _under(at, Vector2(1.5, 1.5), people) or not in_slot(jib.slot).is_empty():
				return
			jib.h = _toward(jib.h, 0.0, JIB_HOIST * 0.6 * delta)
			if jib.h <= 0.0:
				var p: Dictionary = jib.pallet
				p.merge({"on": "ground", "slot": jib.slot, "pos": at, "ry": 0.0, "y": 0.0}, true)
				_settle(p)
				jib.pallet = {}
				jib.phase = "back"
				noises.append({"sound": "port_clank", "pos": at, "volume": -14.0})
	if not jib.pallet.is_empty():
		jib.pallet.pos = jib_hook()
		jib.pallet.y = jib.h
		jib.pallet.ry = -(float(jib.angle) - PI / 2.0) if jib.pallet.on == "hook" else 0.0


func _free_npc_slot() -> String:
	for s in slot_names("n"):
		if in_slot(s).is_empty():
			return s
	return ""


func jib_hook() -> Vector2:
	return jib.pos + Vector2.from_angle(jib.angle) * float(jib.def.reach)


# ————————————————————————— Cabine : le joueur conduit la grue (étape 22) —————————————————————————

## La grue dont on peut prendre les commandes depuis p : {} ou {crane, jib, foot}.
func cab_at(p: Vector2) -> Dictionary:
	for c in gantries:
		for sx: float in [-7.5, 7.5]:
			for sy: float in [-6.0, 6.0]:
				var foot: Vector2 = c.pos + Vector2(sx, sy)
				if absf(p.x - foot.x) < 2.9 and absf(p.y - foot.y) < 1.6:
					return {"crane": c, "jib": false}
	if not jib.is_empty() and absf(p.x - jib.pos.x) < 4.9 and absf(p.y - jib.pos.y) < 4.6:
		return {"crane": jib, "jib": true}
	return {}


func enter_cab(found: Dictionary) -> void:
	cab = found
	var c: Dictionary = found.crane
	c.manual = true
	c.vh = 0.0
	if found.jib:
		c.va = 0.0
	else:
		c.vz = 0.0


## Il redescend : le grutier reprend là où il en était.
func leave_cab() -> void:
	if cab.is_empty():
		return
	var c: Dictionary = cab.crane
	c.manual = false
	if cab.jib:
		if c.pallet.is_empty():
			c.phase = "back"
		elif harbor.ready(1):
			c.goal = slot_angle("ship")
			c.phase = "up"
		else:
			c.slot = _free_npc_slot()
			c.goal = slot_angle(c.slot) if c.slot != "" else c.angle
			c.phase = "up_quay" if c.slot != "" else "back"
	else:
		c.phase = "go"
		c.from = ""
		c.to = ""
		c.wait = 0.0
	cab = {}


## Où est le crochet (carte) et sa hauteur : la caméra le suit.
func cab_hook() -> Vector2:
	var c: Dictionary = cab.crane
	return jib_hook() if cab.jib else Vector2(c.pos.x, c.pos.y + hook_z(c))


func hook_z(c: Dictionary) -> float:
	return float(c.z) + float(c.sway)


func _over_hold() -> bool:
	return harbor.docked(1) and absf(wrapf(float(jib.angle) - slot_angle("ship"), -PI, PI)) < 0.3


## Ce qu'il y a sous le crochet du portique en z : {id, z, top (dessus de la pile)} ; id "" : sol, pont ou eau.
func under_hook(c: Dictionary, z: float) -> Dictionary:
	for k: String in ROOM:
		if k.begins_with("s") and not harbor.docked(0):
			continue
		var rz := row_z(c, k)
		if absf(z - rz) < 1.3:
			return {"id": k, "z": rz, "top": stack_top(c, k, c.stacks[k].size()), "room": c.stacks[k].size() < int(ROOM[k]), "full": not c.stacks[k].is_empty()}
	if c.def.id == data.truck.crane and truck.get("state", "") == "wait" and absf(z - TRUCK_Z) < 1.3:
		return {"id": "truck", "z": TRUCK_Z, "top": CURB + TRUCK_BED + (CONTAINER_H if truck.load != "" else 0.0), "room": truck.load == "", "full": truck.load != ""}
	if z < 9.7:
		return {"id": "", "z": z, "top": CURB, "room": false, "full": false}
	if harbor.docked(0) and absf(z - float(c.ship_z)) < 6.7:
		return {"id": "", "z": z, "top": float(c.deck), "room": false, "full": false}
	return {"id": "sea", "z": z, "top": Terrain.WATER, "room": false, "full": false}


## Conduite du portique : move (chariot, -1 vers la terre … 1 vers le large), hoist (-1 descend … 1 monte).
## La charge se balance quand on accélère ou qu'on freine.
func drive_gantry(c: Dictionary, delta: float, move: float, hoist: float) -> void:
	var before: float = c.vz
	c.vz = move_toward(float(c.vz), clampf(move, -1.0, 1.0) * CAB_TROLLEY, 3.6 * delta)
	c.vh = move_toward(float(c.vh), clampf(hoist, -1.0, 1.0) * CAB_HOIST, 9.0 * delta)
	var z0 := hook_z(c)
	var old: float = c.z
	c.z = clampf(float(c.z) + float(c.vz) * delta, -6.6, float(c.ship_z) + 6.4)
	if c.z == old:
		c.vz = 0.0
	# Pendule : le câble plus long se balance plus lentement ; il s'amortit en quelques secondes.
	var rope := maxf(3.0, 15.0 - float(c.h))
	var push := (float(c.vz) - before) / maxf(delta, 0.0001)
	c.sway_v += (-9.8 / rope * float(c.sway) - push * 0.55 - float(c.sway_v) * 0.9) * delta
	c.sway = clampf(float(c.sway) + float(c.sway_v) * delta, -2.4, 2.4)
	var hang := CONTAINER_H if c.held != "" else 0.0
	var spot := under_hook(c, hook_z(c))
	# Une pile sur le côté : la charge cogne et n'avance plus.
	if float(c.h) - hang < float(spot.top) - 0.06:
		var was := under_hook(c, z0)
		if float(c.h) - hang >= float(was.top) - 0.06:
			if absf(c.vz) > 1.0:
				noises.append({"sound": "port_clank", "pos": Vector2(c.pos.x, c.pos.y + z0), "volume": -6.0})
			c.z = old
			c.sway = z0 - old
			c.vz = -float(c.vz) * 0.25
			c.sway_v = -float(c.sway_v) * 0.4
			spot = was
	var low := float(spot.top) + hang
	c.h = clampf(float(c.h) + float(c.vh) * delta, minf(low, TRAVEL_H + 0.6), TRAVEL_H + 0.6)
	c.moving = absf(c.vz) > 0.2 or absf(c.vh) > 0.2
	c.phase = "go"


## Bouton d'action dans la cabine du portique : ce qu'il ferait ("grab", "place", "drop" ou "").
func gantry_choice(c: Dictionary) -> String:
	var spot := under_hook(c, hook_z(c))
	if c.held == "":
		return "grab" if spot.full and float(c.h) - float(spot.top) < 0.75 and absf(hook_z(c) - float(spot.z)) < CAB_REACH else ""
	var gap := float(c.h) - CONTAINER_H - float(spot.top)
	if spot.room and gap < 1.0 and absf(hook_z(c) - float(spot.z)) < CAB_REACH:
		return "place"
	return "drop"


func gantry_action(c: Dictionary, people: Array[Vector2]) -> void:
	var what := gantry_choice(c)
	var z := hook_z(c)
	var spot := under_hook(c, z)
	var at := Vector2(c.pos.x, c.pos.y + z)
	match what:
		"grab":
			if spot.id == "truck":
				c.held = truck.load
				truck.load = ""
			else:
				c.held = c.stacks[spot.id].pop_back()
			c.h = spot.top
			c.vh = 0.0
			noises.append({"sound": "port_clank", "pos": at, "volume": -7.0})
		"place":
			_put_down(c, spot)
			noises.append({"sound": "port_clank", "pos": at, "volume": -7.0})
		"drop":
			# Lâché dans le vide : il tombe. De bas sur une pile, il tient ; sinon il casse, ou coule.
			var fall := float(c.h) - CONTAINER_H - float(spot.top)
			if spot.room and fall < BREAK_FALL and absf(z - float(spot.z)) < CAB_REACH:
				_put_down(c, spot)
				noises.append({"sound": "port_clank", "pos": at, "volume": -1.0})
				return
			var color: String = c.held
			c.held = ""
			events.append({"kind": "splash" if spot.id == "sea" else "broken", "pos": at, "color": color, "from": float(c.h) - CONTAINER_H, "to": spot.top})
			if spot.id != "sea" and z < 9.0:
				for p in people:
					if absf(p.x - at.x) < 3.3 and absf(p.y - at.y) < 1.6:
						events.append({"kind": "crush", "pos": p})
	_sync_stacks(c)


func _put_down(c: Dictionary, spot: Dictionary) -> void:
	if spot.id == "truck":
		truck.load = c.held
		truck.wait = 1.2
		events.append({"kind": "truck", "pos": truck.pos})
	else:
		c.stacks[spot.id].append(c.held)
		events.append({"kind": "placed", "on": spot.id})
	c.h = float(spot.top) + CONTAINER_H
	c.held = ""
	c.vh = maxf(0.0, c.vh)


## Conduite de la grue à flèche : aim (direction voulue sur la carte), hoist.
func drive_jib(delta: float, aim: Vector2, hoist: float) -> void:
	var want := 0.0
	if aim.length() > 0.25:
		var left := wrapf(aim.angle() - float(jib.angle), -PI, PI)
		want = clampf(left * 2.0, -1.0, 1.0) * 0.8 * minf(1.0, aim.length())
	jib.va = move_toward(float(jib.va), want, 1.1 * delta)
	jib.vh = move_toward(float(jib.vh), clampf(hoist, -1.0, 1.0) * JIB_HOIST, 12.0 * delta)
	jib.angle = wrapf(float(jib.angle) + float(jib.va) * delta, -PI, PI)
	jib.h = clampf(float(jib.h) + float(jib.vh) * delta, _jib_floor(), JIB_TRAVEL + 1.4)
	jib.moving = absf(jib.va) > 0.05 or absf(jib.vh) > 0.1
	jib.phase = "manual"
	if not jib.pallet.is_empty():
		jib.pallet.pos = jib_hook()
		jib.pallet.y = jib.h
		jib.pallet.ry = -(float(jib.angle) - PI / 2.0)


func _jib_floor() -> float:
	if _over_hold():
		return HOLD_DEPTH
	return -0.6 if world.terrain.is_wet(jib_hook()) else 0.0


func _pallet_under_hook() -> Dictionary:
	var at := jib_hook()
	for p in pallets:
		if p.on == "ground" and p.pos.distance_to(at) < 1.35:
			return p
	return {}


func jib_choice() -> String:
	if jib.pallet.is_empty():
		return "grab" if float(jib.h) < 0.9 and not _pallet_under_hook().is_empty() else ""
	if _over_hold():
		return "stow" if float(jib.h) < 2.6 else "drop"
	if float(jib.h) < 0.9 and not world.blocked(jib_hook(), 0.5) and _pallet_under_hook().is_empty():
		return "place"
	return "drop"


func jib_action(people: Array[Vector2]) -> void:
	var at := jib_hook()
	var p: Dictionary = jib.pallet
	match jib_choice():
		"grab":
			p = _pallet_under_hook()
			p.on = "hook"
			p.slot = ""
			_enable(p.body, false)
			jib.pallet = p
			noises.append({"sound": "port_clank", "pos": at, "volume": -12.0})
		"stow":
			jib.pallet = {}
			_drop_pallet(p)
			events.append({"kind": "stowed", "pos": at, "role": p.role})
			noises.append({"sound": "port_clank", "pos": at, "volume": -12.0})
		"place":
			jib.pallet = {}
			p.merge({"on": "ground", "slot": "", "pos": at, "y": 0.0}, true)
			for s in slot_names("j") + slot_names("n"):
				if in_slot(s).is_empty() and slot_pos(s).distance_to(at) < SNAP:
					p.slot = s
					p.pos = slot_pos(s)
					break
			_settle(p)
			noises.append({"sound": "port_clank", "pos": at, "volume": -12.0})
		"drop":
			jib.pallet = {}
			_drop_pallet(p)
			var sea := world.terrain.is_wet(at) and not _over_hold()
			events.append({"kind": "splash" if sea else "broken", "pos": at, "pallet": true, "from": float(jib.h), "to": 0.0})
			if not sea:
				for q in people:
					if q.distance_to(at) < 1.3:
						events.append({"kind": "crush", "pos": q})


# ————————————————————————— Camion à charger —————————————————————————

static func _smooth(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in pts:
		out.append(Vector2(p[0], p[1]))
	for round in 3:
		var next := PackedVector2Array([out[0]])
		for i in out.size() - 1:
			next.append(out[i].lerp(out[i + 1], 0.25))
			next.append(out[i].lerp(out[i + 1], 0.75))
		next.append(out[-1])
		out = next
	return out


## Le camion entre, attend un conteneur, repart ; un autre le remplace tant que le boulot dure.
func _truck(delta: float, people: Array[Vector2], vehicles: Array[Vehicle]) -> void:
	if truck.is_empty():
		if not truck_wanted:
			return
		_trucks += 1
		var way := _smooth(data.truck["in"])
		var colors: Array = data.truck.colors[_trucks % data.truck.colors.size()]
		truck = {"state": "in", "path": way, "length": ShopLife._length(way), "s": 0.0, "v": 0.0, "pos": way[0], "heading": PI / 2.0, "load": "",
			"color": colors[0], "color2": colors[1], "wait": 0.0, "id": _trucks, "horn": 0.0}
		truck.body = _box_body(way[0], Vector2(13.0, 2.5), -PI / 2.0, 3.0)
	match String(truck.state):
		"wait":
			truck.v = 0.0
			if truck.load != "" or not truck_wanted:
				truck.wait -= delta
				if truck.wait <= 0.0:
					var way := _smooth(data.truck.out)
					truck.merge({"state": "out", "path": way, "length": ShopLife._length(way), "s": 0.0}, true)
			return
		"end":
			# Au bout du quai : il disparaît quand personne ne regarde, ou dès qu'on a besoin du suivant.
			if _eye.distance_to(truck.pos) > 45.0:
				(truck.body as Node).queue_free()
				truck = {}
			return
	var ahead: Vector2 = truck.pos + Vector2.from_angle(truck.heading) * 9.0
	var stop := _under(ahead, Vector2(3.0, 2.4), people)
	for v in vehicles:
		stop = stop or v.pos2.distance_to(ahead) < 3.6
	truck.horn = maxf(0.0, float(truck.horn) - delta)
	if stop and truck.horn <= 0.0:
		truck.horn = 4.0
		noises.append({"sound": "port_beep", "pos": truck.pos, "volume": -8.0})
	var left := float(truck.length) - float(truck.s)
	var want := 0.0 if stop else minf(8.0, sqrt(2.0 * 2.0 * maxf(0.0, left)) + 0.3)
	truck.v = move_toward(float(truck.v), want, (7.0 if want < float(truck.v) else 2.6) * delta)
	truck.s = minf(float(truck.length), float(truck.s) + float(truck.v) * delta)
	truck.pos = ShopLife.point_at(truck.path, truck.s)
	var a := ShopLife.point_at(truck.path, maxf(0.0, float(truck.s) - 4.0))
	var b := ShopLife.point_at(truck.path, minf(float(truck.length), float(truck.s) + 4.0))
	truck.heading = (b - a).angle()
	var body: StaticBody3D = truck.body
	body.position = Vector3(truck.pos.x, 0, truck.pos.y)
	body.rotation.y = -float(truck.heading)
	if left < 0.02:
		truck.state = "wait" if truck.state == "in" else "end"
		truck.wait = 0.0


# ————————————————————————— Palettes —————————————————————————

func _add_pallet(at: Vector2, ry: float, role: String) -> Dictionary:
	_next += 1
	_goods += 1
	var p := {"id": _next, "good": data.goods[_goods % data.goods.size()], "pos": at, "ry": ry, "y": 0.0, "on": "ground", "slot": "", "role": role,
		"shift": Vector2.ZERO}
	p.body = _box_body(at, PALLET, ry, 1.1)
	pallets.append(p)
	return p


func _drop_pallet(p: Dictionary) -> void:
	if p.is_empty():
		return
	pallets.erase(p)
	(p.body as Node).queue_free()


## La palette est au sol : son obstacle la suit.
func _settle(p: Dictionary) -> void:
	var body: StaticBody3D = p.body
	body.position = Vector3(p.pos.x, 0, p.pos.y)
	body.rotation.y = p.ry
	_enable(body, true)


## Huit palettes prêtes devant le hangar, pour le petit boulot.
func refill_job_stock() -> void:
	var stock := pallets.filter(func(p): return p.role == "job" and p.slot == "" and p.on == "ground")
	for at: Array in data.job_stock:
		var q := Vector2(at[0], at[1])
		if stock.filter(func(p): return p.pos.distance_to(q) < 1.6).is_empty():
			_add_pallet(q, 0.0, "job")


## La palette au bout des fourches de v ({} : aucune à portée).
func pallet_ahead(v: Vehicle) -> Dictionary:
	var tip := v.pos2 + v.forward * FORK_REACH
	var best := {}
	var bd := GRAB
	for p in pallets:
		if p.on != "ground" or p.pos.distance_to(tip) > bd:
			continue
		bd = p.pos.distance_to(tip)
		best = p
	return best


func fork_of(v: Vehicle) -> Dictionary:
	for f in forklifts:
		if f.v == v:
			return f
	return {}


func carried(v: Vehicle) -> Dictionary:
	var f := fork_of(v)
	return f.get("pallet", {})


## Soulève la palette p ; shift : écart résorbé pendant la levée (elle se cale sur les fourches).
func lift(f: Dictionary, p: Dictionary) -> void:
	var v: Vehicle = f.v
	p.on = "fork"
	p.slot = ""
	_enable(p.body, false)
	f.pallet = p
	f.fork_goal = 1.0
	p.shift = (p.pos - (v.pos2 + v.forward * FORK_REACH)).rotated(-v.heading)
	# Elle garde son quart de tour le plus proche de celui du chariot.
	p.turn = wrapf(p.ry + v.heading, -PI, PI)
	p.square = roundf(p.turn / (PI / 2.0)) * PI / 2.0
	noises.append({"sound": "port_forks", "pos": v.pos2, "volume": -14.0})


## Pose la palette portée. slot : place de la grue (elle s'y cale), "" : là où elle est.
func put(f: Dictionary, slot := "") -> Dictionary:
	var p: Dictionary = f.pallet
	if p.is_empty():
		return {}
	f.pallet = {}
	f.fork_goal = 0.0
	p.y = 0.0
	p.on = "ground"
	if slot != "":
		p.pos = slot_pos(slot)
		p.slot = slot
	_settle(p)
	noises.append({"sound": "port_clank", "pos": p.pos, "volume": -15.0})
	return p


## Place du petit boulot où la palette du chariot tomberait ("" : aucune, ou occupée).
func job_slot_ahead(v: Vehicle) -> String:
	var tip := v.pos2 + v.forward * FORK_REACH
	var best := ""
	var bd := SNAP
	for s in slot_names("j"):
		if in_slot(s).is_empty() and slot_pos(s).distance_to(tip) < bd:
			bd = slot_pos(s).distance_to(tip)
			best = s
	return best


## Où viser : la place libre la plus proche de v, sinon le milieu des places.
func job_slot_goal(from: Vector2) -> Vector2:
	var best := slot_pos("j1")
	var bd := INF
	for s in slot_names("j"):
		if in_slot(s).is_empty() and slot_pos(s).distance_to(from) < bd:
			bd = slot_pos(s).distance_to(from)
			best = slot_pos(s)
	return best


## La prochaine palette de la réserve du joueur.
func job_pallet_goal(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	for p in pallets:
		if p.role == "job" and p.on == "ground" and p.slot == "" and p.pos.distance_to(from) < bd:
			bd = p.pos.distance_to(from)
			best = p.pos
	return best


## Peut-on poser la palette ici ? (rien dessous, pas dans l'eau)
func can_put(v: Vehicle) -> bool:
	var tip := v.pos2 + v.forward * FORK_REACH
	if world.blocked(tip, 0.5):
		return false
	for p in pallets:
		if p.on == "ground" and p.pos.distance_to(tip) < 1.0:
			return false
	return true


## La palette portée tombe et casse (gros choc) : renvoie {good, pos} ou {}.
func smash(v: Vehicle) -> Dictionary:
	var f := fork_of(v)
	if f.is_empty() or f.pallet.is_empty():
		return {}
	var p: Dictionary = f.pallet
	f.pallet = {}
	f.fork_goal = 0.0
	_drop_pallet(p)
	return {"good": p.good, "pos": p.pos, "role": p.role}


# ————————————————————————— Chariots élévateurs —————————————————————————

func _add_forklift(at: Dictionary, shuttle: Dictionary) -> void:
	var id := "fork_%d" % forklifts.size()
	var v: Vehicle = add_vehicle.call({"id": id, "kind": "port", "style": "chariot", "color": "#dc9a2e", "x": at.x, "y": at.y, "heading": at.heading})
	var f := {"v": v, "base": Vector2(at.x, at.y), "heading": deg_to_rad(float(at.heading)), "shuttle": shuttle, "pallet": {}, "fork": 0.0, "fork_goal": 0.0,
		"legs": [], "leg": 0, "s": 0.0, "speed": 0.0, "task": {}, "wait": 1.0 + rng.randf() * 2.0, "blocked": 0.0, "driver": {}}
	# Fourches chargées : la palette ne traverse pas les murs.
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 1.0, 1.1)
	box.shape = shape
	box.position = Vector3(FORK_REACH - 0.05, 0.8, 0)
	box.disabled = true
	v.add_child(box)
	f.box = box
	if not shuttle.is_empty():
		f.driver = docker_look(20 + forklifts.size())
	forklifts.append(f)
	_man(f)


## Un docker reprend le volant de sa navette.
func _man(f: Dictionary) -> void:
	var v: Vehicle = f.v
	if f.shuttle.is_empty():
		return
	v.driver = f.driver
	v.on_rails = true
	f.merge({"legs": [], "leg": 0, "s": 0.0, "speed": 0.0, "task": {}}, true)


## Le chariot n'est plus conduit par son docker (joueur monté dedans, chariot détruit).
func release(v: Vehicle) -> void:
	var f := fork_of(v)
	if f.is_empty():
		return
	v.on_rails = false
	v.driver = {}
	f.merge({"legs": [], "task": {}, "speed": 0.0}, true)


func _reset_forklift(f: Dictionary) -> void:
	var v: Vehicle = f.v
	if not f.pallet.is_empty():
		_drop_pallet(f.pallet)
		f.pallet = {}
	forklifts.erase(f)
	remove_vehicle.call(v)
	_add_forklift({"x": f.base.x, "y": f.base.y, "heading": rad_to_deg(f.heading)}, f.shuttle)
	if not f.shuttle.is_empty():
		_restock(f.shuttle)


## Une navette est repartie de zéro : ses palettes manquantes reviennent.
func _restock(s: Dictionary) -> void:
	if s.kind == "rows":
		for p in pallets.filter(func(p): return p.role == "rows"):
			_drop_pallet(p)
		for p: Array in s.a:
			_add_pallet(Vector2(p[0], p[1]), PI / 2.0, "rows")


func _shuttle_home(s: Dictionary) -> Array:
	if s.kind == "rows":
		return [Vector2(s.turn[0], float(s.a[0][1]) - 3.4), PI / 2.0]
	return [Vector2(634.0, s.lanes[0]), PI]


func _forklift(f: Dictionary, delta: float, player: Player, people: Array[Vector2], vehicles: Array[Vehicle]) -> void:
	var v: Vehicle = f.v
	f.fork = _toward(f.fork, f.fork_goal, delta / FORK_TIME)
	v.forks = f.fork
	if v.speed < -0.4:
		# Bip de recul.
		f.beep = float(f.get("beep", 0.0)) - delta
		if f.beep <= 0.0:
			f.beep = 0.8
			noises.append({"sound": "port_beep", "pos": v.pos2, "volume": -17.0})
	(f.box as CollisionShape3D).disabled = f.pallet.is_empty() or not v.occupied
	if v.on_rails:
		if v.wrecked or v.overturned or v.burning:
			release(v)
		else:
			_shuttle(f, delta, people, vehicles)
	elif not f.shuttle.is_empty() and not v.occupied and v.health >= Vehicle.MAX_HEALTH * 0.5 and v.pos2.distance_to(f.base) < 60.0 \
			and v.pos2.distance_to(player.pos2) > 45.0 and f.base.distance_to(player.pos2) > 45.0 and working:
		# On le lui avait pris : un docker le récupère quand le joueur a le dos tourné.
		_reset_forklift(f)
		return
	if not f.pallet.is_empty():
		var p: Dictionary = f.pallet
		var k: float = f.fork
		p.pos = v.pos2 + v.forward * FORK_REACH + (p.shift as Vector2).rotated(v.heading) * (1.0 - k)
		p.y = FORK_UP * k
		p.ry = -v.heading + lerp_angle(p.turn, p.square, k)


## Une navette suit son trajet tracé d'avance (étapes en avant ou en marche arrière) et s'arrête si
## quelqu'un est devant.
func _shuttle(f: Dictionary, delta: float, people: Array[Vector2], vehicles: Array[Vehicle]) -> void:
	var v: Vehicle = f.v
	v.speed = 0.0
	if f.wait > 0.0:
		f.wait -= delta
		return
	if f.task.is_empty():
		if not working or not _next_task(f):
			f.wait = 1.0
			f.speed = 0.0
			return
	if f.leg >= f.legs.size():
		_arrive(f)
		return
	var leg: Dictionary = f.legs[f.leg]
	var length: float = leg.length
	var dir := -v.forward if leg.rev else v.forward
	var target := minf(SHUTTLE_SPEED * (0.6 if leg.rev else 1.0), sqrt(2.0 * 1.8 * maxf(0.0, length - f.s)) + 0.25)
	if _path_busy(v, dir, people, vehicles, f):
		target = 0.0
		f.blocked += delta
	else:
		f.blocked = 0.0
	f.speed = move_toward(f.speed, target, (6.0 if target < f.speed else 2.2) * delta)
	f.s = minf(length, f.s + f.speed * delta)
	var here := ShopLife.point_at(leg.pts, f.s)
	var before := ShopLife.point_at(leg.pts, maxf(0.0, f.s - 0.25))
	var after := ShopLife.point_at(leg.pts, minf(length, f.s + 0.25))
	var h := (after - before).angle() + (PI if leg.rev else 0.0)
	v.steer = clampf(wrapf(h - v.heading, -PI, PI) * 18.0, -1.0, 1.0)
	v.position = Vector3(here.x, 0, here.y)
	v.heading = wrapf(h, -PI, PI)
	v.rotation.y = -h
	v.speed = f.speed * (-1.0 if leg.rev else 1.0)
	if f.s >= length - 0.001:
		f.leg += 1
		f.s = 0.0
		f.speed = 0.0
		f.wait = 0.35


func _path_busy(v: Vehicle, dir: Vector2, people: Array[Vector2], vehicles: Array[Vehicle], f: Dictionary) -> bool:
	var side := dir.orthogonal()
	var reach: float = 2.6 + absf(f.speed) * 0.7 + (0.9 if not f.pallet.is_empty() else 0.0)
	for p in people:
		var rel := p - v.pos2
		var a := rel.dot(dir)
		if a > 0.0 and a < reach and absf(rel.dot(side)) < 1.15:
			return true
	for o in vehicles:
		if o == v or absf(o.position.x - v.position.x) > 9.0 or absf(o.position.z - v.position.z) > 9.0:
			continue
		var rel := o.pos2 - v.pos2
		var a := rel.dot(dir)
		if a > 0.0 and a < reach + float(o.spec.length) / 2.0 and absf(rel.dot(side)) < 0.7 + float(o.spec.length) / 2.4:
			# Deux navettes face à face : au bout d'un moment, l'une passe.
			if o.on_rails and f.blocked > 4.0:
				continue
			return true
	return false


## Choisit la palette suivante et trace le trajet.
func _next_task(f: Dictionary) -> bool:
	var s: Dictionary = f.shuttle
	if s.kind == "jib":
		if jib.mode == "load":
			var free := slot_names("n").filter(func(k): return in_slot(k).is_empty())
			var stock := pallets.filter(func(p): return p.role == "npc" and p.slot == "" and p.on == "ground" and p.pos.y < 190.0)
			stock.sort_custom(func(a, b): return a.pos.distance_to(f.v.pos2) < b.pos.distance_to(f.v.pos2))
			if free.is_empty() or stock.is_empty():
				return false
			f.task = {"pallet": stock[0], "to": slot_pos(free[0]), "slot": free[0], "stage": "fetch"}
		else:
			var ready := slot_names("n").filter(func(k): return not in_slot(k).is_empty() and in_slot(k).on == "ground")
			if ready.is_empty():
				return false
			for at: Array in data.npc_stock:
				var q := Vector2(at[0], at[1])
				if pallets.filter(func(p): return p.on == "ground" and p.pos.distance_to(q) < 1.0).is_empty():
					f.task = {"pallet": in_slot(ready[0]), "to": q, "slot": "", "stage": "fetch"}
					break
			if f.task.is_empty():
				return false
	else:
		# Tant qu'il en reste à gauche on les porte à droite, puis l'inverse.
		var going: bool = f.get("east", true)
		for pass_n in 2:
			var from: Array = s.a if going else s.b
			var to: Array = s.b if going else s.a
			for k in from.size():
				var here := pallets.filter(func(p): return p.role == "rows" and p.on == "ground" and p.pos.distance_to(Vector2(from[k][0], from[k][1])) < 0.6)
				if here.is_empty():
					continue
				f.east = going
				f.task = {"pallet": here[0], "to": Vector2(to[k][0], to[k][1]), "slot": "", "stage": "fetch"}
				break
			if not f.task.is_empty():
				break
			going = not going
		if f.task.is_empty():
			return false
	var v: Vehicle = f.v
	f.legs = _approach(f, v.pos2, v.forward, f.task.pallet.pos)
	f.leg = 0
	f.s = 0.0
	return true


## Quitter une palette qu'on vient de lever ou de poser : on recule jusqu'au couloir, prêt à repartir.
## Navette de la grue : réserve au nord (on finit tourné vers l'ouest), places de la grue au sud (vers l'est).
func _leave(f: Dictionary) -> Dictionary:
	var v: Vehicle = f.v
	var p := v.pos2
	var s: Dictionary = f.shuttle
	if s.kind == "jib":
		if v.forward.y < 0.0:
			return _leg([p, Vector2(p.x, s.lanes[0]), Vector2(p.x + 3.7, s.lanes[0])], true)
		return _leg([p, Vector2(p.x, s.lanes[1]), Vector2(p.x - 3.7, s.lanes[1])], true)
	var x: float = s.turn[1] if v.forward.x > 0.0 else s.turn[0]
	return _leg([p, Vector2(x, p.y), Vector2(x, _shuttle_home(s)[0].y)], true)


## Du couloir (position p) jusqu'à une palette ou une place, fourches en avant.
func _approach(f: Dictionary, p: Vector2, facing: Vector2, goal: Vector2) -> Array:
	var s: Dictionary = f.shuttle
	if s.kind == "jib":
		var stop := goal + Vector2(0, FORK_REACH if goal.y < 190.0 else -FORK_REACH)
		var dir := signf(facing.x)
		var legs := []
		if (stop.x - p.x) * dir < 3.5:
			# Déjà trop loin : on recule d'abord le long du couloir.
			var back := Vector2(stop.x - dir * 5.0, p.y)
			legs.append(_leg([p, back], true))
			p = back
		legs.append(_leg([p, Vector2(stop.x, p.y), stop], false))
		return legs
	var east: bool = goal.x > (float(s.turn[0]) + float(s.turn[1])) / 2.0
	return [_leg([p, Vector2(p.x, goal.y), goal + Vector2(-FORK_REACH if east else FORK_REACH, 0)], false)]


## Étape : ligne brisée aux coins arrondis.
static func _leg(corners: Array, rev: bool) -> Dictionary:
	var pts := PackedVector2Array([corners[0]])
	for i in range(1, corners.size() - 1):
		var a: Vector2 = corners[i - 1]
		var b: Vector2 = corners[i]
		var c: Vector2 = corners[i + 1]
		if a.distance_to(b) < 0.05 or b.distance_to(c) < 0.05:
			continue
		var r := minf(3.4, minf(a.distance_to(b), b.distance_to(c)) * (0.98 if corners.size() == 3 else 0.49))
		var from := b + (a - b).normalized() * r
		var to := b + (c - b).normalized() * r
		for k in 11:
			var t := k / 10.0
			pts.append(from.lerp(b, t).lerp(b.lerp(to, t), t))
	pts.append(corners[corners.size() - 1])
	return {"pts": pts, "rev": rev, "length": ShopLife._length(pts)}


## Au bout du trajet : on lève la palette, ou on la pose.
func _arrive(f: Dictionary) -> void:
	var t: Dictionary = f.task
	var p: Dictionary = t.get("pallet", {})
	if t.get("stage", "leave") == "leave":
		# De retour dans le couloir : palette suivante.
		f.task = {}
		return
	f.wait = FORK_TIME + 0.5
	if t.stage == "fetch":
		if not pallets.has(p) or p.on != "ground" or p.pos.distance_to((f.v as Vehicle).pos2) > FORK_REACH + 0.6:
			# On l'a prise avant lui.
			t.stage = "leave"
			f.legs = [_leave(f)]
			f.leg = 0
			f.s = 0.0
			return
		lift(f, p)
		t.stage = "carry"
		_leave_then(f, t.to)
	else:
		if t.slot != "" and not in_slot(t.slot).is_empty():
			f.wait = 1.0
			return
		put(f, t.slot)
		p.pos = t.to
		_settle(p)
		t.stage = "leave"
		f.legs = [_leave(f)]
		f.leg = 0
		f.s = 0.0


func _leave_then(f: Dictionary, goal: Vector2) -> void:
	var out := _leave(f)
	var pts: PackedVector2Array = out.pts
	var end := pts[pts.size() - 1]
	var facing := (pts[pts.size() - 2] - end).normalized()
	f.legs = [out]
	f.legs.append_array(_approach(f, end, facing, goal))
	f.leg = 0
	f.s = 0.0


# ————————————————————————— Dockers —————————————————————————

func docker_look(i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 4000 + i * 97
	var looks: Dictionary = data.looks
	# Un visage à chacun ; gilet de sécurité (« coat » est sa couleur), casque et grosses chaussures pour tous.
	return Npc.LOOKS.member(r, {"outfit": "vest", "hair_style": "helmet", "helmet": looks.helmets[i % looks.helmets.size()],
		"vest": looks.vests[i % looks.vests.size()], "coat": looks.vests[i % looks.vests.size()],
		"shirt": ["#3a5a78", "#7a7560", "#8a5140", "#d9cdb8"][i % 4], "pants": ["#3a4a6a", "#4a4a50", "#5a4e44"][i % 3],
		"footwear": "boot", "shoes": "#3a3228", "mouth": ["smile", "flat", "smirk"][i % 3]})


## Dans la zone où l'on calcule les chemins (le terre-plein) ; ailleurs, les trajets sont en ligne droite.
func _on_yard(p: Vector2) -> bool:
	return _grid_rect.has_point(p)


## La grille des passages se remplit un peu à chaque tour (elle coûterait une image entière d'un coup).
func _build_grid() -> void:
	var size := Vector2i((_grid_rect.size / GRID).ceil())
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(Vector2i.ZERO, size)
		_grid.cell_size = Vector2(GRID, GRID)
		_grid.offset = _grid_rect.position + Vector2(GRID, GRID) / 2.0
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
	if _grid_row >= size.x:
		return
	for k in 4:
		if _grid_row >= size.x:
			break
		for y in size.y:
			var c := Vector2i(_grid_row, y)
			var p := _grid.get_point_position(c)
			var solid := world.blocked(p, 0.42)
			for g in gantries:
				solid = solid or (absf(p.x - g.pos.x) < 3.9 and absf(p.y - (g.pos.y - 1.3)) < 3.4)
			for q in pallets:
				solid = solid or (q.role != "npc" and q.pos.distance_to(p) < 1.0)
			for f in forklifts:
				solid = solid or (f.shuttle.is_empty() and f.base.distance_to(p) < 1.7)
			_grid.set_point_solid(c, solid)
		_grid_row += 1


func _ready_grid() -> bool:
	return _grid != null and _grid_row >= _grid.region.size.x


func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - _grid_rect.position) / GRID).floor())
	c = c.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, 6):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _grid.region.has_point(q) and not _grid.is_point_solid(q):
					return q
	return c


func _path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not _ready_grid() or not _on_yard(from) or not _on_yard(to):
		return PackedVector2Array([to])
	var cells := _grid.get_point_path(_cell(from), _cell(to))
	if cells.is_empty():
		return PackedVector2Array([to])
	# Points inutiles enlevés (même direction).
	var out := PackedVector2Array()
	for i in range(1, cells.size() - 1):
		if not (cells[i] - cells[i - 1]).normalized().is_equal_approx((cells[i + 1] - cells[i]).normalized()):
			out.append(cells[i])
	out.append(to)
	return out


## Où ce docker travaille.
func _post(d: Dictionary) -> Vector2:
	var def: Dictionary = d.def
	match String(def.task):
		"guide":
			return Vector2(def.at[0], def.at[1])
		"carry":
			var q: Array = def.a if d.side == 0 else def.b
			return Vector2(q[0], q[1])
	var s: Array = def.spots[int(d.side) % def.spots.size()]
	return Vector2(s[0], s[1])


func _home_door(d: Dictionary) -> Vector2:
	return Vector2(581.0 if _post(d).x < 603.0 else 621.0, 182.0)


func _docker(d: Dictionary, delta: float, player: Player) -> void:
	var post := _post(d)
	var away := post.distance_to(player.pos2)
	if d.n != null and (not is_instance_valid(d.n) or not npcs.npcs.has(d.n) or not (d.n as Npc).alive):
		# Mort : quelqu'un le remplacera le lendemain (ou quand le joueur sera loin).
		d.n = null
		d.gone = 240.0
	d.gone = maxf(0.0, d.gone - delta)
	var yard := _on_yard(post)
	if d.n == null:
		if not open() or d.gone > 0.0 or away > CREW_NEAR or (yard and not _ready_grid()):
			return
		var at := post
		if away < 32.0 and yard:
			at = _home_door(d)
			if at.distance_to(player.pos2) < 14.0:
				return
		elif away < 26.0:
			return
		elif on_break() and yard and _rests_away(post):
			at = _rest_spot(d)[0]
		_hire(d, at)
		return
	var n: Npc = d.n
	if n.pos2.distance_to(player.pos2) > CREW_FAR:
		_dismiss(d)
		return
	if n.state != Npc.State.WORK:
		# Bousculé, effrayé ou en train de parler : il reprend son poste une fois calmé.
		_drop_load(d)
		n.remove_meta("seated") if n.has_meta("seated") else null
		n.model.pose = ""
		d.stage = "walk"
		d.path = PackedVector2Array()
		if n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.SEEK, Npc.State.CHAT]:
			n.state = Npc.State.WORK
			d.goal = Vector2.INF
		return
	# Que devrait-il faire ?
	var goal := post
	var rest := []
	if not open():
		goal = _home_door(d) if yard else n.pos2
		if (yard and n.pos2.distance_to(goal) < 1.2) or (not yard and n.pos2.distance_to(player.pos2) > 28.0):
			_dismiss(d)
			return
	elif on_break():
		_drop_load(d)
		if yard and _rests_away(post):
			rest = _rest_spot(d)
			goal = rest[0]
		else:
			goal = n.pos2
	if goal != d.goal:
		d.goal = goal
		if n.has_meta("seated"):
			n.remove_meta("seated")
			n.pos2 = n.pos2 + Vector2.from_angle(n.facing) * 0.55
		d.path = _path(n.pos2, goal)
		d.k = 0
		d.stuck = 0.0
	n.model.pose = "carry" if d.load else ""
	if n.pos2.distance_to(goal) > 0.35 and not n.has_meta("seated"):
		_walk(d, n, delta, player)
		return
	n.vel2 = n.vel2.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))
	if not rest.is_empty():
		n.facing = rotate_toward(n.facing, rest[1], 6.0 * delta)
		if rest[2] and not n.has_meta("seated"):
			n.set_meta("seated", true)
			n.pos2 = goal - Vector2.from_angle(rest[1]) * 0.5
		if rng.randf() < delta * 0.02:
			n.say(n.pick_line(BREAK_LINES), 2.6)
		return
	if not working:
		return
	_work(d, n, delta)


const BREAK_LINES := ["Enfin la pause.", "Il reste du café ?", "Encore deux navires et c'est fini.", "Belle journée pour décharger."]
const GUIDE_LINES := ["Doucement… doucement !", "Descends encore !", "C'est bon, remonte !", "Un peu à gauche !"]
const CHECK_LINES := ["Il en manque une…", "Tout est là.", "Celui-là part ce soir.", "Dix-huit, dix-neuf, vingt…"]


## Le travail lui-même, une fois à son poste.
func _work(d: Dictionary, n: Npc, delta: float) -> void:
	var def: Dictionary = d.def
	d.t -= delta
	match String(def.task):
		"guide":
			n.facing = rotate_toward(n.facing, deg_to_rad(float(def.facing)), 5.0 * delta)
			var c: Dictionary = jib if def.crane == "jib" else (gantries[0] if gantries[0].def.id == def.crane else gantries[1])
			n.model.pose = "guide" if c.moving else ""
			if d.t <= 0.0:
				d.t = 9.0 + rng.randf() * 12.0
				if c.moving:
					n.say(n.pick_line(GUIDE_LINES), 2.0)
		"carry":
			n.model.pose = "carry" if d.load else ""
			if d.t <= 0.0:
				# Il prend une caisse d'un côté et la pose de l'autre, puis revient les mains vides.
				d.load = d.side == 0
				n.model.set_load("carry_crate_0" if def.load == "crate" else "carry_sack_0", d.load)
				d.side = 1 - int(d.side)
				d.t = 1.2 + rng.randf() * 1.6
		"check":
			var s: Array = def.spots[int(d.side) % def.spots.size()]
			n.facing = rotate_toward(n.facing, deg_to_rad(float(s[2])), 5.0 * delta)
			n.model.pose = "check"
			if d.t <= 0.0:
				if rng.randf() < 0.35:
					n.say(n.pick_line(CHECK_LINES), 2.2)
				d.side = (int(d.side) + 1) % def.spots.size()
				d.t = 8.0 + rng.randf() * 9.0


func _walk(d: Dictionary, n: Npc, delta: float, player: Player) -> void:
	var path: PackedVector2Array = d.path
	if path.is_empty():
		path = _path(n.pos2, d.goal)
		d.path = path
		d.k = 0
	var next: Vector2 = path[mini(d.k, path.size() - 1)]
	if n.pos2.distance_to(next) < 0.3 and d.k < path.size() - 1:
		d.k += 1
		next = path[d.k]
	var want := (next - n.pos2).normalized()
	var speed: float = n.walk_speed * (0.85 if d.load else 1.1)
	# On laisse passer un chariot, et on ne marche pas dans le joueur.
	for f in forklifts:
		var v: Vehicle = f.v
		var rel := v.pos2 - n.pos2
		if absf(v.speed) > 0.6 and rel.length() < 4.5 and rel.dot(want) > 0.0:
			speed = 0.0
	if player.vehicle == null and player.pos2.distance_to(n.pos2 + want * 0.6) < 0.7:
		speed = 0.0
	n.vel2 = n.vel2.lerp(want * speed, 1.0 - exp(-10.0 * delta))
	if speed > 0.0:
		n.facing = rotate_toward(n.facing, want.angle(), 9.0 * delta)
	var before := n.pos2
	n.collision_mask = 0 if d.stuck > 1.5 else 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER
	n.step_move(delta)
	if speed > 0.0 and n.pos2.distance_to(before) < speed * delta * 0.3:
		d.stuck += delta
	else:
		d.stuck = maxf(0.0, d.stuck - delta * (0.4 if d.stuck > 1.5 else 1.0))


## Assez près du coin de pause pour y aller ; les autres soufflent sur place.
func _rests_away(post: Vector2) -> bool:
	return post.distance_to(Vector2(data.rest[0][0], data.rest[0][1])) < 60.0


## Place de pause : un banc, ou debout autour de la table (un cercle qui discute).
func _rest_spot(d: Dictionary) -> Array:
	var i: int = d.i
	var seats: Array = data.rest
	if i % 2 == 0 and i / 2 < seats.size():
		var s: Array = seats[i / 2]
		return [Vector2(s[0], s[1]), deg_to_rad(float(s[2])), true]
	var a := -0.4 + (i % 7) * 0.62
	var c := Vector2(570.5 + (i / 7) * 5.0, 190.5)
	return [c + Vector2.from_angle(a) * 1.5, a + PI, false]


func _drop_load(d: Dictionary) -> void:
	if d.load:
		d.load = false
		d.side = 0
		(d.n as Npc).model.set_load("", false)


func _hire(d: Dictionary, at: Vector2) -> void:
	var n := npcs.add_worker(at, docker_look(d.i), "Docker")
	d.n = n
	d.goal = Vector2.INF
	d.path = PackedVector2Array()
	d.load = false
	if d.def.task == "check":
		n.model.set_load("clipboard_0", true)


func _dismiss(d: Dictionary) -> void:
	if d.n != null and is_instance_valid(d.n):
		npcs.remove(d.n)
	d.n = null
	d.load = false
