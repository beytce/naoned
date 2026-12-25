class_name FuelStop
extends GrandPlace
## Le Relais du Soleil (étape 41, lot E) : la station-service de la nationale. Un pompiste sert les voitures (le joueur
## reste au volant et peut repartir quand il veut : tant pis pour le tuyau), regonfle les pneus, redresse la tôle ; un
## portique lave la carrosserie et la police ne reconnaît plus la voiture ; des clients passent. Une pompe touchée fuit,
## prend feu et saute. Réglages : data/fuel.gd.

const F := preload("res://data/fuel.gd")


## Ce que les pompiers viennent éteindre.
class Blaze extends RefCounted:
	var blaze := 1.0


var heart := Vector2(F.HEART[0], F.HEART[1])
## {at, way (1 sud, -1 nord), node, gun, hose, held (Npc), down (Vector2 : le pistolet par terre), fuse, burnt, fire, by}
var pumps: Array[Dictionary] = []
var server: Npc
var queue: Array[Dictionary] = []
var job := {}
## {car, pilot, phase, slot, t, out (Passenger), look}
var clients: Array[Dictionary] = []
var wash := {}
var _next := 4.0
var _rays: Node3D
var _gantry: Node3D
var _brushes: Array[Node3D] = []
var _jets: Array[CPUParticles3D] = []
var _gantry_y := 0.0
var _spin := 0.0
var _foam: Array[Dictionary] = []
var _count: Label3D
var _air_hose: HoseLine
## Super Soleil : la voiture qui en a, et combien de temps encore.
var _super: Vehicle
var _super_t := 0.0
var _chat := 6.0
var _fright := 0.0
## Sortie du lavage : elle étincelle encore une minute.
var _shiny: Vehicle
var _shiny_t := 0.0
var _street := -1
var _span := []


func _init(places: Object) -> void:
	super(places, "relais")


func inside() -> bool:
	return live and p.pos2.distance_to(heart) < 45.0


func enter() -> void:
	if live:
		return
	live = true
	mood = ""
	panic_t = 0.0
	populate()


# ————————————————————————— Le décor qui bouge —————————————————————————

func populate() -> void:
	for d: Array in F.PUMPS:
		var pump := {"at": Vector2(d[0], d[1]), "way": float(d[2]), "held": null, "down": Vector2.INF, "fuse": -1.0, "burnt": false, "fire": null, "by": false, "t": 0.0}
		pump.yaw = 0.0 if d[2] > 0 else PI
		pump.node = piece("fs_pump_0")
		_place(pump.node, pump.at, pump.yaw, F.ISLAND)
		pump.gun = piece("fs_nozzle_0", {}, true)
		pump.hose = HoseLine.new(HoseLine.cloth(Color("#2c2a30")))
		g.add_child(pump.hose)
		things.append(pump.hose)
		pumps.append(pump)
	_rays = piece("fs_rays_0")
	_rays.position = here(Vector2(F.TOTEM[0], F.TOTEM[1]), 6.9) + Vector3(0, 0, -0.02)
	_gantry = Node3D.new()
	g.add_child(_gantry)
	things.append(_gantry)
	# (Matière des objets tenus : la silhouette du joueur ne se dessine pas au travers.)
	var frame := piece("fs_gantry_0", {}, true)
	frame.reparent(_gantry, false)
	things.erase(frame)
	_brushes.clear()
	for k in 3:
		var b := piece("fs_brush_0" if k < 2 else "fs_brush_1", {}, true)
		b.reparent(_gantry, false)
		things.erase(b)
		_brushes.append(b)
	_jets.clear()
	for s: float in [-1.0, 1.0]:
		var j := _jet(s)
		_gantry.add_child(j)
		_jets.append(j)
	_gantry_y = F.WASH.rest
	_count = Label3D.new()
	_count.font_size = 64
	_count.pixel_size = 0.008
	_count.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_count.no_depth_test = true
	_count.outline_size = 18
	_count.outline_modulate = Color("#2a2433")
	_count.modulate = Color("#ffe9b0")
	_count.visible = false
	g.add_child(_count)
	things.append(_count)
	_air_hose = HoseLine.new(HoseLine.cloth(Color("#e8b23a")))
	_air_hose.visible = false
	g.add_child(_air_hose)
	things.append(_air_hose)
	server = one(Vector2(F.POST[0], F.POST[1]), F.LOOK, F.NAME, PI / 2.0, F.SAY.idle)
	server.set_meta("roadside", true)
	server.set_meta("run", 4)
	_find_street()


static func _place(node: Node3D, at_: Vector2, yaw: float, up: float) -> void:
	node.rotation.y = yaw
	node.position = Vector3(at_.x, up, at_.y)
	node.set_meta("up", up)


## L'eau d'une jambe du portique, vers l'intérieur.
func _jet(s: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 46
	c.lifetime = 0.5
	c.emitting = false
	c.position = Vector3(s * 1.85, 1.4, 0.35)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.02, 0.9, 0.25)
	c.direction = Vector3(-s, 0.15, 0)
	c.spread = 16.0
	c.initial_velocity_min = 3.0
	c.initial_velocity_max = 4.6
	c.gravity = Vector3(0, -7.0, 0)
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 6
	ball.rings = 3
	ball.material = HoseLine.water()
	c.mesh = ball
	return c


func cleared() -> void:
	for c in clients:
		_scrap(c)
	clients.clear()
	pumps.clear()
	queue.clear()
	job = {}
	wash = {}
	server = null
	_brushes.clear()
	_jets.clear()
	_foam.clear()
	_rays = null
	_gantry = null
	_count = null
	_air_hose = null


func reset() -> void:
	super()
	if is_instance_valid(_super):
		_super.juice = {}
	_super = null


# ————————————————————————— Tour de jeu —————————————————————————

func physics(delta: float) -> void:
	_burn_super(delta)
	var d := p.pos2.distance_to(heart)
	if not live:
		if d < 150.0:
			enter()
		return
	if d > 185.0:
		leave()
		return
	for pump in pumps:
		_heat(pump, delta)
	_washing(delta)
	_clients(delta)
	if mood == "panic":
		_flee(delta)
	else:
		_serve(delta)


func _burn_super(delta: float) -> void:
	if _shiny:
		_shiny_t -= delta
		if not is_instance_valid(_shiny) or _shiny_t <= 0.0:
			_shiny = null
		elif fmod(_shiny_t, 1.3) < delta and ViewFrame.shows(_shiny.pos2):
			g.effects.twinkle(_shiny.pos2 + Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)), g._ground_at(_shiny.pos2) + 0.6)
	if _super == null:
		return
	_super_t -= delta
	if not is_instance_valid(_super) or _super_t <= 0.0:
		if is_instance_valid(_super):
			_super.juice = {}
			_super.set_tune(_super.tune)
			if p.driven == _super:
				g.hud.toast("Le Super Soleil est consommé.", 2.2)
		_super = null


func boost(v: Vehicle) -> void:
	if is_instance_valid(_super) and _super != v:
		_super.juice = {}
		_super.set_tune(_super.tune)
	_super = v
	_super_t = F.SUPER.time
	v.juice = {"speed": F.SUPER.speed, "accel": F.SUPER.accel}
	v.set_tune(v.tune)


static func _fine(v: Vehicle) -> bool:
	return is_instance_valid(v) and not v.wrecked and not v.burning and not v.overturned


# ————————————————————————— Le pompiste —————————————————————————

## Où il se tient devant une pompe.
func _stand(pump: Dictionary) -> Vector2:
	return (pump.at as Vector2) + Vector2(0.34 * pump.way, 1.02 * pump.way)


## Le bouchon du réservoir : le flanc de la voiture qui est du côté de la pompe, vers l'arrière.
func _cap(v: Vehicle, pump: Dictionary) -> Vector2:
	var s := signf(((pump.at as Vector2) - v.pos2).dot(v.left_side()))
	return v.pos2 - v.forward * float(v.spec.length) * 0.27 + v.left_side() * s * float(v.spec.width) * 0.5


func _beside(v: Vehicle, q: Vector2, out := 0.52) -> Vector2:
	var l := v.to_local2(q)
	return q + v.left_side() * out * (1.0 if l.y < 0.0 else -1.0)


func _go_job(step_: String) -> void:
	job.step = step_
	job.t = 0.0


## Toujours là, au même endroit ?
func _parked(v: Vehicle) -> bool:
	return _fine(v) and v.pos2.distance_to(job.pos) < 0.7 and absf(v.speed) < 1.2


func _serve(delta: float) -> void:
	if server == null or not is_instance_valid(server) or not server.alive:
		return
	if server.state == Npc.State.FLEE and g.police.stars == 0 and p.weapon == "fists":
		# Une frayeur (une voiture passée trop près) : il revient vite à ses pompes.
		_fright += delta
		if _fright > 1.1:
			_fright = 0.0
			server.state = Npc.State.WORK
	if not calm(server):
		return
	hold(server)
	if job.is_empty():
		while not queue.is_empty():
			var next: Dictionary = queue.pop_front()
			if _fine(next.car) and absf((next.car as Vehicle).speed) < 1.2:
				job = next
				job.pos = (next.car as Vehicle).pos2
				_go_job("go")
				if job.mine:
					say(server, pick(F.SAY.go if job.what == "fuel" else F.SAY.air), 2.4)
				break
		if job.is_empty():
			_idle(delta)
			return
	job.t = float(job.t) + delta
	if job.what == "fuel":
		_fill(delta)
	else:
		_mend(delta)


func _idle(delta: float) -> void:
	server.model.hands().work = ""
	# Un pistolet arraché traîne par terre : il va le ramasser.
	for pump in pumps:
		if pump.down != Vector2.INF and not pump.burnt and pump.fuse < 0.0:
			job = {"what": "fuel", "car": null, "pump": pump, "mine": false, "pos": pump.down, "step": "fetch", "t": 0.0}
			return
	if _walk_to(server, Vector2(F.POST[0], F.POST[1]), 1.7, delta):
		var seen := p.pos2.distance_to(server.pos2) < 11.0
		face(server, p.pos2 if seen else heart + Vector2(-8, 14), delta, 3.0)
		_chat -= delta
		if seen and _chat <= 0.0:
			_chat = 24.0
			say(server, pick(F.SAY.hello if p.vehicle else F.SAY.idle), 2.6)


## D'un côté à l'autre des îlots : par l'allée du milieu.
func _walk_to(n: Npc, to: Vector2, speed: float, delta: float, close := 0.3) -> bool:
	var mid: float = F.POST[0]
	var via := to
	var island: float = pumps[0].at.y
	if (n.pos2.y - island) * (to.y - island) < 0.0 and absf(n.pos2.x - mid) > 0.7:
		via = Vector2(mid, n.pos2.y)
	elif absf(n.pos2.y - to.y) > 1.6 and absf(to.x - mid) > 1.4 and absf(n.pos2.x - mid) < 1.4 and absf(to.y - island) < 3.6:
		via = Vector2(mid, to.y)
	if via != to:
		step(n, via, speed, delta, 0.3)
		return false
	return step(n, to, speed, delta, close)


## Autour d'une voiture : par le bout le plus proche si l'on change de côté.
func _round(n: Npc, v: Vehicle, to: Vector2, speed: float, delta: float, close := 0.3) -> bool:
	var a := v.to_local2(n.pos2)
	var b := v.to_local2(to)
	var hx := float(v.spec.length) / 2.0 + 0.55
	var hy := float(v.spec.width) / 2.0 + 0.5
	var same := a.y * b.y > 0.0 and minf(absf(a.y), absf(b.y)) > hy - 0.4 or a.x * b.x > 0.0 and minf(absf(a.x), absf(b.x)) > hx - 0.4
	if same or n.pos2.distance_to(v.pos2) > hx + 3.0:
		return step(n, to, speed, delta, close)
	var q := Vector2.ZERO
	if absf(a.x) > hx - 0.4:
		q = Vector2(signf(a.x) * hx, signf(b.y) * hy)
	else:
		q = Vector2((signf(b.x) if absf(b.x) > 0.5 else signf(a.x)) * hx, signf(a.y) * hy)
	step(n, v.pos2 + q.rotated(v.heading), speed, delta, 0.25)
	return false


func _fill(delta: float) -> void:
	var v: Vehicle = job.car if is_instance_valid(job.car) else null
	var pump: Dictionary = job.pump
	var n := server
	var hands := n.model.hands()
	var fast := 3.3 if job.mine else 2.4
	var st: String = job.step
	# Il est reparti : le pistolet s'arrache s'il était dans le réservoir, sinon le pompiste raccroche.
	if v and st in ["go", "unhook", "bring", "fill", "cash"] and not _parked(v):
		hands.work = ""
		if st == "fill":
			_rip(pump, v)
			if job.mine and float(job.t) > F.FILL.time * 0.6:
				g.police.crime("theft", v.pos2)
			job = {}
		elif st == "cash":
			if job.mine:
				say(n, "Hé ! Et mes %d € ?!" % F.PRICES.fuel, 2.6)
				g.police.crime("theft", n.pos2)
			job = {}
		elif pump.held != null:
			_go_job("back")
		else:
			job = {}
		return
	match st:
		"go":
			if _walk_to(n, _stand(pump), fast, delta):
				_go_job("unhook")
				hands.begin("grab", _hook(pump), func() -> void:
					if live and pump.held == null:
						pump.held = n
						sound_at("reload_out", n.pos2, -10.0))
		"unhook":
			still(n, delta)
			face(n, pump.at, delta, 10.0)
			if float(job.t) > 0.35 and pump.held == null and hands.quiet():
				pump.held = n
			if pump.held != null and (hands.quiet() or float(job.t) > 1.2):
				_go_job("bring")
		"bring":
			var cap := _cap(v, pump)
			if step(n, _beside(v, cap), fast * 0.85, delta, 0.25):
				face(n, cap, delta, 11.0)
				if absf(angle_difference(n.facing, (cap - n.pos2).angle())) < 0.2:
					_go_job("fill")
					hands.work = "refuel"
					sound_at("fuel_pump", n.pos2, -9.0)
		"fill":
			still(n, delta)
			face(n, _cap(v, pump), delta, 11.0)
			hands.work = "refuel"
			if float(job.t) >= F.FILL.time:
				hands.work = ""
				sound_at("fuel_ding", n.pos2, -4.0)
				if job.mine:
					say(n, pick(F.SAY.ding), 2.6, false)
				_go_job("back")
				job.full = true
		"fetch":
			if step(n, pump.down if (pump.down as Vector2).is_finite() else n.pos2, 2.4, delta, 0.5):
				if hands.quiet() and float(job.t) > 0.0 and not job.has("bent"):
					job.bent = true
					hands.begin("stoop", Vector3.INF, func() -> void:
						if live:
							pump.held = n
							pump.down = Vector2.INF)
				elif job.has("bent") and pump.held != null and hands.quiet():
					_go_job("back")
			else:
				job.t = 0.0
		"back":
			if _walk_to(n, _stand(pump), fast * 0.9, delta):
				_go_job("hang")
				hands.begin("grab", _hook(pump), func() -> void:
					if live:
						pump.held = null
						sound_at("reload_in", n.pos2, -10.0))
		"hang":
			still(n, delta)
			face(n, pump.at, delta, 10.0)
			if pump.held == null and (hands.quiet() or float(job.t) > 1.2) or float(job.t) > 2.0:
				pump.held = null
				if job.get("full", false) and v and _parked(v):
					_go_job("cash")
				else:
					job = {}
		"cash":
			_cash(v, F.PRICES.fuel, delta, func() -> void:
				if job.mine:
					boost(v)
					g.hud.toast("Plein de Super Soleil : le moteur chante pour trois minutes.", 3.4))


## À la vitre, la main tendue : on paie, il remercie.
func _cash(v: Vehicle, price: int, delta: float, then: Callable) -> void:
	var n := server
	var s := -1.0 if v.to_local2(n.pos2).y < 0.0 else 1.0
	var window := v.pos2 + v.forward * float(v.spec.length) * 0.02 - v.left_side() * s * (float(v.spec.width) / 2.0 + 0.5)
	if not job.has("paid"):
		if step(n, window, 2.6, delta, 0.3) or float(job.t) > 5.0:
			face(n, v.pos2, delta, 11.0)
			if absf(angle_difference(n.facing, (v.pos2 - n.pos2).angle())) < 0.35:
				job.paid = true
				job.t = 0.0
				n.model.hands().begin("receive")
				if job.mine and not p.pay(price):
					job.broke = true
				elif job.mine:
					sound_at("till", n.pos2, -8.0)
		return
	still(n, delta)
	face(n, v.pos2, delta)
	if float(job.t) > 0.9 and not job.has("bye"):
		job.bye = true
		if job.get("broke", false):
			say(n, pick(F.SAY.broke), 2.6)
		else:
			n.model.hands().begin("thank")
			n.model.vital().feel("happy")
			then.call()
	if float(job.t) > 1.9:
		job = {}


## Le pistolet part avec la voiture, puis retombe un peu plus loin, au bout du tuyau.
func _rip(pump: Dictionary, v: Vehicle) -> void:
	pump.held = null
	var from: Vector2 = pump.at
	var to := v.pos2 - v.forward * float(v.spec.length) * 0.4
	pump.down = from + (to - from).limit_length(3.4)
	if absf(pump.down.y - from.y) < 0.9:
		pump.down.y = from.y + 1.1 * pump.way
	sound_at("chain", pump.down, -2.0)
	g.effects.sparks(pump.down, g._ground_at(pump.down), 0.6)
	g.effects.droplets(pump.down, g._ground_at(pump.down) + 0.1, 0.8)
	say(server, pick(F.SAY.ripped), 2.8)
	server.model.hands().begin("startle")


# ————————————————————————— Pneus et tôle —————————————————————————

func mend_price(v: Vehicle) -> int:
	return v.flat.count(true) * int(F.PRICES.tyre) + ceili(maxf(0.0, F.MEND_TO - v.health) * F.PRICES.dent)


func _wheel(v: Vehicle, i: int) -> Vector2:
	return v.pos2 + v.forward * float(v.spec.length) * (0.32 if i < 2 else -0.3) + v.left_side() * float(v.spec.width) * 0.5 * (1.0 if i % 2 == 0 else -1.0)


func _mend(delta: float) -> void:
	var v: Vehicle = job.car if is_instance_valid(job.car) else null
	var n := server
	var hands := n.model.hands()
	if v == null or not _parked(v):
		hands.work = ""
		job = {}
		return
	var post := Vector2(F.AIR.at[0], F.AIR.at[1])
	match String(job.step):
		"go":
			var from := post + Vector2(0.75, 0.55)
			if not v.flat.has(true):
				_go_job("nose")
			elif _round(n, v, from, 3.2, delta) if n.pos2.distance_to(v.pos2) < 6.0 else step(n, from + Vector2(0, -3.6) if n.pos2.y < from.y - 4.0 else from, 3.2, delta):
				_go_job("take")
				hands.begin("grab", here(post, 0.7))
		"take":
			still(n, delta)
			face(n, post, delta, 10.0)
			if float(job.t) > 0.5:
				job.hose = true
				_go_job("wheel")
		"wheel":
			var i := v.flat.find(true)
			if i < 0:
				_go_job("return")
				return
			var w := _wheel(v, i)
			if job.get("kneel", false):
				still(n, delta)
				face(n, w, delta, 11.0)
				hands.work = "tyre"
				job.pump = float(job.get("pump", 0.0)) + delta
				if float(job.pump) > 1.7:
					v.flat[i] = false
					hands.work = ""
					job.kneel = false
					sound_at("pump", w, -8.0)
			elif _round(n, v, _beside(v, w, 0.5), 3.0, delta, 0.25):
				job.kneel = true
				job.pump = 0.0
				sound_at("tire_gravel", w, -20.0)
				sound_at("water_jet", w, -14.0)
		"return":
			if _round(n, v, post + Vector2(0.75, 0.55), 3.0, delta):
				job.hose = false
				hands.begin("grab", here(post, 0.7))
				_go_job("nose" if v.health < F.MEND_TO else "cash")
		"nose":
			if v.health >= F.MEND_TO:
				_go_job("cash")
				return
			var q := v.pos2 + v.forward * (float(v.spec.length) / 2.0 + 0.5) + v.left_side() * -0.35
			if job.get("hammer", false) or _round(n, v, q, 3.0, delta, 0.3):
				job.hammer = true
				still(n, delta)
				face(n, v.pos2, delta, 10.0)
				hands.work = "mallet"
				var beat := int(float(job.get("beat", 0.0)) / 0.52)
				job.beat = float(job.get("beat", 0.0)) + delta
				if int(float(job.beat) / 0.52) > beat:
					sound_at("port_clank", n.pos2, -9.0)
					g.effects.sparks(v.pos2 + v.forward * float(v.spec.length) * 0.42, g._ground_at(v.pos2) + 0.7, 0.3)
					v.health = minf(F.MEND_TO, v.health + maxf(6.0, (F.MEND_TO - v.health) * 0.4))
				if float(job.beat) > 2.7:
					v.health = maxf(v.health, F.MEND_TO)
					hands.work = ""
					_go_job("cash")
		"cash":
			_cash(v, int(job.price), delta, func() -> void:
				say(n, pick(F.SAY.mended), 2.8, false))


# ————————————————————————— Le lavage —————————————————————————

func _in_wash(v: Vehicle) -> bool:
	return _fine(v) and absf(v.pos2.x - F.WASH.x) < 0.95 and absf(v.pos2.y - F.WASH.spot) < 1.9 and absf(v.forward.y) > 0.94 and absf(v.speed) < 0.8 and float(v.spec.length) < 6.0


func _washing(delta: float) -> void:
	_spin += delta * (9.0 if not wash.is_empty() else 0.0)
	if wash.is_empty():
		_gantry_y = move_toward(_gantry_y, F.WASH.rest, delta * 2.2)
		return
	var v: Vehicle = wash.car if is_instance_valid(wash.car) else null
	if v == null or not _fine(v) or v.pos2.distance_to(wash.pos) > 0.9:
		# Il est parti sous la mousse : le portique rentre, tant pis.
		_stop_wash()
		return
	# Quelqu'un dans le passage : il s'arrête (comme les grues du port).
	for n: Npc in g.npcs.npcs:
		if n.alive and absf(n.pos2.x - F.WASH.x) < 2.6 and absf(n.pos2.y - _gantry_y) < 1.3:
			return
	if p.vehicle == null and absf(p.pos2.x - F.WASH.x) < 2.6 and absf(p.pos2.y - _gantry_y) < 1.3:
		return
	wash.t = float(wash.t) + delta
	var far := v.pos2.y + float(v.spec.length) / 2.0 + 0.7
	var top: float = F.WASH.rest
	var k := float(wash.t) / F.PASS
	if k < 1.0:
		_gantry_y = lerpf(top, far, smoothstep(0.0, 1.0, k))
	elif k < 2.0:
		if not wash.has("rinse"):
			wash.rinse = true
			sound_at("water_jet", v.pos2, -8.0)
		_gantry_y = lerpf(far, top, smoothstep(0.0, 1.0, k - 1.0))
	else:
		_stop_wash()
		_shiny = v
		_shiny_t = 60.0
		for i in 5:
			g.effects.twinkle(v.pos2 + Vector2(randf_range(-0.8, 0.8), randf_range(-1.9, 1.9)), g._ground_at(v.pos2) + 0.5)
		sound_at("cloche_ting", v.pos2, -4.0)
		if g.police.known_car == v:
			g.police.known_car = null
			g.hud.toast("Méconnaissable : la police ne cherche plus cette voiture.", 3.4)
		else:
			g.hud.toast("Elle brille comme un sou neuf.", 2.4)
		return
	# La mousse se pose au premier passage, l'eau l'emporte au second.
	for f in _foam:
		var y := v.pos2.y + (f.at as Vector3).x * v.forward.y
		if k < 1.0 and _gantry_y > y - 0.2:
			f.size = move_toward(float(f.size), 1.0, delta * 4.0)
		elif k >= 1.0 and _gantry_y < y + 0.3:
			f.size = move_toward(float(f.size), 0.0, delta * 3.0)


func _start_wash(v: Vehicle) -> void:
	if not p.pay(F.PRICES.wash):
		g.hud.toast("Il faut %d €." % F.PRICES.wash, 2.0)
		return
	sound_at("key_beep", v.pos2, -6.0)
	sound_at("water_jet", v.pos2, -8.0)
	wash = {"car": v, "t": 0.0, "pos": v.pos2}
	v.speed = 0.0
	if calm(server) and server.pos2.distance_to(v.pos2) < 40.0:
		say(server, pick(F.SAY.wash), 2.4)
	# Des paquets de mousse sur le capot, le toit, le coffre et les flancs.
	var l := float(v.spec.length)
	var w := float(v.spec.width)
	var roof: float = v.model.roof_height()
	for i in 34:
		var x := (float(i) / 33.0 - 0.5) * l * 0.92
		var u := x / l
		var tall := roof if u > -0.32 and u < 0.14 else roof * 0.68
		var flank := i % 3
		var z := randf_range(-0.36, 0.36) * w if flank == 0 else (0.5 if flank == 1 else -0.5) * w
		var q := Vector3(x, tall + 0.02 if flank == 0 else roof * randf_range(0.3, 0.62), z)
		var m := piece("fs_foam_0", {}, true)
		m.visible = false
		_foam.append({"node": m, "at": q, "size": 0.0, "big": randf_range(1.1, 2.1), "yaw": randf() * TAU})


func _stop_wash() -> void:
	wash = {}
	for f in _foam:
		drop(f.node)
	_foam.clear()


# ————————————————————————— Les clients —————————————————————————

func _find_street() -> void:
	var net: StreetNet = g.world.net
	for i in net.streets.size():
		if String(net.streets[i].id).ends_with(F.STREET):
			_street = i


## Des points de la route, d'un x à l'autre (dans ce sens).
func _road(x0: float, x1: float) -> Array:
	var net: StreetNet = g.world.net
	var out := []
	var length := float(net.streets[_street].length)
	var s := 0.0
	while s <= length:
		var q := net.point_at(_street, s)
		if q.x > minf(x0, x1) and q.x < maxf(x0, x1):
			out.append(q)
		s += 7.0
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a.x < b.x) == (x0 < x1))
	return out


## À l'écran, ou à moins de margin mètres de son bord.
func _in_view(q: Vector2, margin: float) -> bool:
	return ViewFrame.shows(q) or ViewFrame.shows(q.move_toward(p.pos2, margin))


func _free_slot() -> int:
	var order := [2, 3, 0, 1]
	if rng.randf() < 0.5:
		order = [3, 2, 1, 0]
	for i: int in order:
		var s: Array = F.SLOTS[i]
		var q := Vector2(s[0], s[1])
		if pumps[int(s[2])].burnt or clients.any(func(c: Dictionary) -> bool: return c.slot == i and c.phase != "leave"):
			continue
		if g.vehicles.any(func(o: Vehicle) -> bool: return o.pos2.distance_to(q) < 4.2):
			continue
		return i
	return -1


func _clients(delta: float) -> void:
	_next -= delta
	if _next <= 0.0 and mood == "" and _street >= 0:
		_next = rng.randf_range(F.CLIENTS.every[0], F.CLIENTS.every[1]) * (1.8 if g.clock.is_night() else 1.0)
		if clients.size() < int(F.CLIENTS.max) and g.police.stars == 0 and not g.races.busy():
			_arrive()
	for c in clients.duplicate():
		_client(c, delta)


func _arrive() -> void:
	var i := _free_slot()
	if i < 0:
		return
	var road := _road(F.FROM_WEST, float(F.WAY_IN[0][0]) - 3.0)
	# Le plus près possible, mais hors de l'écran.
	while road.size() > 3 and not _in_view(road[1], 14.0) and (road[1] as Vector2).distance_to(p.pos2) > 48.0:
		road.pop_front()
	if _in_view(road[0], 10.0) or (road[0] as Vector2).distance_to(p.pos2) < 42.0:
		return
	if g.vehicles.any(func(o: Vehicle) -> bool: return o.pos2.distance_to(road[0]) < 11.0):
		return
	var s: Array = F.SLOTS[i]
	var path: Array = road.duplicate()
	var goal := Vector2(s[0], s[1])
	for q: Array in (F.WAY_NORTH if goal.y < pumps[0].at.y else F.WAY_IN):
		path.append(Vector2(q[0], q[1]))
	path.append(goal - Vector2(4.4, 0))
	path.append(goal)
	var style: String = preload("res://data/vehicles.gd").pick(F.CLIENTS.styles, rng)
	var way := (path[1] as Vector2) - (path[0] as Vector2)
	var v: Vehicle = g.streets.car(style, pick(F.CLIENTS.colors), path[0], way.angle())
	v.driver = look()
	v.speed = 7.0
	var pilot := RoutePilot.new()
	pilot.set_path(path)
	pilot.cruise = 9.5
	pilot.nerve = 3.4
	pilot.aside = 1.4
	clients.append({"car": v, "pilot": pilot, "phase": "drive", "slot": i, "t": 0.0, "out": null})


func _client(c: Dictionary, delta: float) -> void:
	var v: Vehicle = c.car if is_instance_valid(c.car) else null
	c.t = float(c.t) + delta
	if v == null or not _fine(v) or v == p.vehicle or v.driver.is_empty() and c.out == null:
		_forget(c)
		return
	var others := RoutePilot.around(v, g.vehicles, g.npcs.npcs, p)
	match String(c.phase):
		"drive":
			var pilot: RoutePilot = c.pilot
			var goal := Vector2(F.SLOTS[c.slot][0], F.SLOTS[c.slot][1])
			var left := goal.x - v.pos2.x
			pilot.aside = clampf((v.pos2.distance_to(goal) - 26.0) / 10.0, 0.0, 1.0) * 1.4
			v.ai_controls = pilot.think(delta, v, others)
			if left < 7.0 and absf(goal.y - v.pos2.y) < 2.2 and v.forward.x > 0.5:
				# Il se présente au pas, bien droit devant la pompe.
				var slow := clampf(left * 0.9, 0.0, 4.2)
				var turn := angle_difference(v.heading, Vector2(maxf(left, 0.0) + 2.5, goal.y - v.pos2.y).angle())
				var clear := float(v.ai_controls.get("throttle", 0.0)) > -0.9 or pilot.arrived or left < 4.0
				v.ai_controls = {"throttle": clampf((slow - v.speed) * 0.9, -1.0, 0.6) if clear else -1.0, "steer": clampf(turn * 2.4, -1.0, 1.0), "handbrake": left < 0.25}
			if left < 0.3 or left < 2.0 and absf(v.speed) < 0.15 and float(c.t) > 8.0:
				v.ai_controls = {}
				v.speed = 0.0
				c.phase = "ask"
				c.t = 0.0
			elif float(c.t) > 45.0:
				_depart(c)
		"ask":
			v.ai_controls = {}
			if absf(v.speed) < 0.2 and float(c.t) > 0.4:
				queue.append({"what": "fuel", "car": v, "pump": pumps[int(F.SLOTS[c.slot][2])], "mine": false})
				c.phase = "wait"
				c.t = 0.0
		"wait":
			v.ai_controls = {}
			var mine: bool = not job.is_empty() and job.car == v
			var waiting: bool = queue.any(func(q: Dictionary) -> bool: return q.car == v)
			if mine and job.step in ["bring", "fill"] and c.out == null and not c.has("stretched") and v.model.has_door(0) and rng.randf() < 0.02:
				# Il descend se dégourdir les jambes.
				c.stretched = true
				var m := Passenger.new(g)
				m.car = v
				c.out = m
				m.get_out("Client", 0)
			if c.out:
				_leg_stretch(c, delta)
			elif not mine and not waiting and float(c.t) > 1.2:
				_depart(c)
			if mine:
				c.t = 0.0
		"leave":
			v.ai_controls = (c.pilot as RoutePilot).think(delta, v, others)
			if (c.pilot as RoutePilot).arrived or not _in_view(v.pos2, 8.0) and v.pos2.distance_to(p.pos2) > 55.0 or float(c.t) > 60.0 and not _in_view(v.pos2, 4.0):
				_scrap(c)
				clients.erase(c)


## Hors de la voiture : il s'étire, regarde faire, puis remonte quand le plein est fait.
func _leg_stretch(c: Dictionary, delta: float) -> void:
	var m: Passenger = c.out
	if not m.done():
		m.step(delta)
		return
	if m.phase == "lost":
		c.out = null
		return
	if m.phase == "in":
		people.assign(people.filter(func(x: Npc) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion()))
		c.out = null
		return
	var n := m.npc
	if not calm(n):
		if n == null or not is_instance_valid(n) or not n.alive:
			c.out = null
		return
	hold(n)
	still(n, delta)
	c.stand = float(c.get("stand", 0.0)) + delta
	if not c.has("yawn"):
		c.yawn = true
		n.model.hands().begin("stretch")
	face(n, server.pos2 if is_instance_valid(server) else p.pos2, delta, 3.0)
	if (job.is_empty() or job.car != c.car or job.step in ["back", "hang", "cash"]) and n.model.hands().quiet() and float(c.stand) > 2.0:
		m.get_in(n, c.car, 0)


func _depart(c: Dictionary) -> void:
	var v: Vehicle = c.car
	var path: Array = [v.pos2, v.pos2 + v.forward * 4.0]
	if v.pos2.y < pumps[0].at.y:
		path.append(Vector2(408.0, -299.4))
	for q: Array in F.WAY_OUT:
		if q[0] > v.pos2.x + 6.0:
			path.append(Vector2(q[0], q[1]))
	path.append_array(_road(float(F.WAY_OUT[-1][0]) + 3.0, F.TO_EAST))
	var pilot := RoutePilot.new()
	pilot.set_path(path)
	pilot.cruise = 10.0
	pilot.nerve = 3.6
	pilot.aside = 0.4
	pilot.bold = true
	c.pilot = pilot
	c.phase = "leave"
	c.t = 0.0


## Volée, abîmée : ce n'est plus notre affaire (la voiture reste dans la rue comme les autres).
func _forget(c: Dictionary) -> void:
	clients.erase(c)
	var v: Vehicle = c.car if is_instance_valid(c.car) else null
	if v:
		v.ai_controls = {}
		v.kind = "extra"
	if c.out and is_instance_valid((c.out as Passenger).npc):
		release((c.out as Passenger).npc)


func _scrap(c: Dictionary) -> void:
	var v: Vehicle = c.car if is_instance_valid(c.car) else null
	if v and v != p.vehicle and v.kind == "scene":
		g._remove_vehicle(v)


# ————————————————————————— Le feu —————————————————————————

func bullets(traces: Array) -> void:
	if not live:
		return
	for tr: Array in traces:
		for pump in pumps:
			if Geometry2D.get_closest_point_to_segment(pump.at, tr[0], tr[1]).distance_to(pump.at) < 0.55:
				_light(pump, F.BOOM.fuse, true)


func blast(where: Vector2, radius: float, by_player: bool) -> void:
	if not live:
		return
	for pump in pumps:
		var d: float = (pump.at as Vector2).distance_to(where)
		if d > 0.3 and d < maxf(F.BOOM.chain, radius * 0.6):
			_light(pump, 0.35 + d * 0.12, by_player)


func _light(pump: Dictionary, fuse: float, by_player: bool) -> void:
	if pump.burnt:
		return
	if by_player:
		pump.by = true
	if pump.fuse >= 0.0:
		pump.fuse = minf(pump.fuse, fuse)
		return
	pump.fuse = fuse
	sound_at("fuse", pump.at, 0.0)
	scare(pump.at, F.SAY.fire)


func _heat(pump: Dictionary, delta: float) -> void:
	# Une voiture l'emboutit.
	if pump.fuse < 0.0 and not pump.burnt:
		for v: Vehicle in g.vehicles:
			if v.impact > F.BOOM.ram and v.pos2.distance_to(pump.at) < float(v.spec.length) / 2.0 + 0.9:
				_light(pump, F.BOOM.fuse, v == p.driven)
	if pump.fuse >= 0.0 and not pump.burnt:
		pump.fuse = float(pump.fuse) - delta
		pump.t = float(pump.t) + delta
		if fmod(float(pump.t), 0.12) < delta:
			g.effects.pop_flame(pump.at + Vector2(randf_range(-0.3, 0.3), 0.3), g._ground_at(pump.at) + randf_range(0.6, 1.7))
			g.effects.smoke_puff(pump.at, g._ground_at(pump.at) + 1.4, 0.8)
		if pump.fuse <= 0.0:
			_burst(pump)
	if pump.fire:
		var b: Blaze = pump.fire
		b.blaze = maxf(0.0, b.blaze - delta / F.BOOM.burn)
		(pump.flames as CPUParticles3D).emitting = b.blaze > 0.03
		(pump.smoke as CPUParticles3D).emitting = b.blaze > 0.0
		if b.blaze > 0.15:
			g.rescue.crowd.watch("pump%d" % pumps.find(pump), pump.at, 7.0, 3.0)
			if not pump.has("called") and pump.t > 0.0:
				pump.called = true
				g.rescue._call("fire", b, pump.at)
		if b.blaze > 0.35 and p.alive and p.vehicle == null and p.pos2.distance_to(pump.at) < 1.5:
			p.hurt(14.0 * delta)


func _burst(pump: Dictionary) -> void:
	pump.burnt = true
	pump.held = null
	pump.down = Vector2.INF
	(pump.node as MeshInstance3D).mesh = side.mesh("fs_pump_1")
	(pump.gun as Node3D).visible = false
	(pump.hose as HoseLine).visible = false
	pump.fire = Blaze.new()
	var up := here(pump.at, 0.5 + F.ISLAND)
	pump.flames = VehicleModel._make_fire()
	pump.smoke = VehicleModel._make_smoke()
	for k: String in ["flames", "smoke"]:
		var c: CPUParticles3D = pump[k]
		g.add_child(c)
		things.append(c)
		c.position = up
		c.emitting = true
	(pump.flames as CPUParticles3D).scale_amount_min = 0.9
	(pump.flames as CPUParticles3D).scale_amount_max = 2.2
	(pump.smoke as CPUParticles3D).amount = 26
	(pump.smoke as CPUParticles3D).color_ramp.set_color(0, Color(0.16, 0.15, 0.17, 0.9))
	(pump.smoke as CPUParticles3D).color_ramp.set_color(1, Color(0.35, 0.34, 0.36, 0.0))
	g.blow_up(pump.at, pump.by)


func alarmed(_from: Vector2) -> void:
	if not job.is_empty():
		var pump: Variant = job.get("pump")
		if pump is Dictionary:
			pump.held = null
	job = {}
	queue.clear()
	for c in clients:
		if c.phase in ["ask", "wait"] and c.out == null:
			_depart(c)


## Le pompiste court se mettre à l'abri, loin des pompes, et n'en bouge plus.
func _flee(delta: float) -> void:
	panic_t += delta
	if server and calm(server):
		hold(server)
		var safe := Vector2(376.0, -316.5)
		if step(server, safe, 5.2, delta, 0.8):
			face(server, heart, delta)
			server.model.hands().work = "cower" if panic_t < 14.0 else "despair"
	for c in clients:
		if c.out and is_instance_valid((c.out as Passenger).npc) and (c.out as Passenger).done():
			release((c.out as Passenger).npc)
			c.out = null


# ————————————————————————— Le joueur —————————————————————————

func _slot_of(v: Vehicle) -> int:
	if not _fine(v) or v is Boat or absf(v.speed) > 0.8 or float(v.spec.length) > 7.0:
		return -1
	var best := -1
	var bd := 2.9
	for i in F.SLOTS.size():
		var s: Array = F.SLOTS[i]
		var d := v.pos2 - Vector2(s[0], s[1])
		if pumps[int(s[2])].burnt or pumps[int(s[2])].fuse >= 0.0 or absf(d.y) > 1.5 or absf(v.forward.x) < 0.88:
			continue
		if d.length() < bd:
			bd = d.length()
			best = i
	return best


func _asked(v: Vehicle) -> bool:
	return not job.is_empty() and job.car == v or queue.any(func(q: Dictionary) -> bool: return q.car == v)


func context() -> Array:
	if not live or mood == "panic" or p.vehicle == null or p.riding or p.vehicle != p.driven:
		return []
	var v := p.vehicle
	if v.pos2.distance_to(heart) > 36.0 or absf(v.speed) > 0.8:
		return []
	if _in_wash(v) and wash.is_empty() and absf(_gantry_y - F.WASH.rest) < 0.1:
		return ["Laver", "Laver %s (%d €)" % [v.label, F.PRICES.wash]]
	if not calm(server) or _asked(v):
		return []
	var i := _slot_of(v)
	if i >= 0 and _super != v and not v.spec.get("electric", false):
		return ["Plein", "Demander le plein de Super Soleil (%d €)" % F.PRICES.fuel]
	if v.pos2.distance_to(Vector2(F.AIR.spot[0], F.AIR.spot[1])) < 2.2 and mend_price(v) > 0:
		return ["Réparer", "Faire regonfler et redresser %s (%d €)" % [v.label, mend_price(v)]]
	return []


func action() -> void:
	var v := p.vehicle
	match String(context()[0]):
		"Laver":
			_start_wash(v)
		"Plein":
			if p.purse() < F.PRICES.fuel:
				say(server, pick(F.SAY.broke), 2.4)
				return
			queue.push_front({"what": "fuel", "car": v, "pump": pumps[int(F.SLOTS[_slot_of(v)][2])], "mine": true})
			if not job.is_empty():
				say(server, pick(F.SAY.busy), 2.4)
		"Réparer":
			if p.purse() < mend_price(v):
				say(server, pick(F.SAY.broke), 2.4)
				return
			queue.push_front({"what": "air", "car": v, "mine": true, "price": mend_price(v)})


func status() -> String:
	return ""


func sights() -> Array:
	return [[heart, "fuel"]]


# ————————————————————————— Affichage —————————————————————————

## Le support du pistolet, sur le flanc de la pompe.
func _hook(pump: Dictionary) -> Vector3:
	return here(pump.at, F.ISLAND) + Vector3(0.38, 1.15, 0.0).rotated(Vector3.UP, pump.yaw)


func draw(delta: float) -> void:
	if not live:
		return
	for c in clients:
		if c.out:
			(c.out as Passenger).draw()
	_rays.rotation.z = -t * 0.35
	for pump in pumps:
		var node: Node3D = pump.node
		node.position = here(pump.at, F.ISLAND)
		if not pump.burnt:
			_draw_hose(pump)
	_draw_wash(delta)
	_draw_air()
	# Le compteur tourne au-dessus de la pompe qui sert le joueur.
	var show_it: bool = not job.is_empty() and job.what == "fuel" and job.mine and job.step in ["fill", "back", "hang", "cash"]
	_count.visible = show_it
	if show_it:
		var k := clampf(float(job.t) / F.FILL.time, 0.0, 1.0) if job.step == "fill" else 1.0
		_count.text = "%s L\n%d €" % [("%.1f" % (F.FILL.litres * k)).replace(".", ","), roundi(F.PRICES.fuel * k)]
		_count.position = here(job.pump.at, 2.75)


func _draw_hose(pump: Dictionary) -> void:
	var base := here(pump.at, F.ISLAND)
	var root := base + Vector3(0.4, 0.62, -0.05).rotated(Vector3.UP, pump.yaw)
	var out := Vector3(0.3, 0, 0).rotated(Vector3.UP, pump.yaw)
	var gun: MeshInstance3D = pump.gun
	var tail := Vector3.ZERO
	var n: Npc = pump.held if is_instance_valid(pump.held) else null
	if n:
		var m := n.model
		var grip: Vector3 = m.fore_r.global_transform * CharacterModel.HAND
		var fwd := Vector3(cos(n.facing), 0, sin(n.facing))
		var way := (fwd + Vector3(0, -0.12 if m.hands().work == "refuel" else -0.75, 0)).normalized()
		var z := way.cross(Vector3.UP).normalized()
		gun.global_transform = Transform3D(Basis(way, z.cross(way), z), grip + way * 0.05)
		tail = grip - way * 0.16
		var pts := PackedVector3Array([root, root + out * 0.7 + Vector3(0, -0.28, 0)])
		# Le tuyau traîne au sol entre la pompe et lui.
		var a := root + out
		var floor_a: float = g._ground_at(Vector2(a.x, a.z)) + 0.05
		var back := tail - fwd * 0.34
		var span := Vector2(back.x - a.x, back.z - a.z)
		pts.append(Vector3(a.x, maxf(floor_a, base.y - 0.06), a.z))
		if span.length() > 0.7:
			for u: float in [0.35, 0.65]:
				var q := Vector2(a.x, a.z) + span * u + span.orthogonal().normalized() * sin(u * PI) * 0.22
				pts.append(Vector3(q.x, g._ground_at(q) + 0.05, q.y))
			pts.append(Vector3(back.x, lerpf(g._ground_at(Vector2(back.x, back.z)), tail.y, 0.35), back.z))
		pts.append(tail)
		(pump.hose as HoseLine).line(FireCrew._smooth(pts), Vector2(0.03, 0.028))
		return
	if pump.down != Vector2.INF:
		var q: Vector2 = pump.down
		var flat := (q - (pump.at as Vector2)).angle()
		gun.global_transform = Transform3D(Basis(Vector3.UP, -flat - 0.6), here(q, 0.06))
		tail = here(q, 0.05) - Vector3(cos(flat + 0.6), 0, sin(flat + 0.6)) * 0.16
		var a2 := root + out
		var mid := Vector2(a2.x, a2.z).lerp(q, 0.5) + (q - Vector2(a2.x, a2.z)).orthogonal() * 0.16
		(pump.hose as HoseLine).line(FireCrew._smooth(PackedVector3Array([root, root + out * 0.7 + Vector3(0, -0.3, 0), Vector3(a2.x, g._ground_at(Vector2(a2.x, a2.z)) + 0.05, a2.z), here(mid, 0.05), tail])), Vector2(0.03, 0.028))
		return
	# Accroché : le bec vers le bas, le tuyau en boucle le long de la pompe.
	var hook := _hook(pump)
	var side_way := Vector3(1, 0, 0).rotated(Vector3.UP, pump.yaw)
	var front_way := Vector3(0, 0, 1).rotated(Vector3.UP, pump.yaw)
	gun.global_transform = Transform3D(Basis(Vector3.DOWN, front_way, side_way).orthonormalized(), hook + side_way * 0.09)
	tail = hook + side_way * 0.09 + Vector3(0, 0.17, 0)
	(pump.hose as HoseLine).line(FireCrew._smooth(PackedVector3Array([root, root + side_way * 0.16 + Vector3(0, -0.2, 0), root + side_way * 0.27 + Vector3(0, -0.12, 0) + front_way * 0.05,
		hook + side_way * 0.3 + Vector3(0, 0.05, 0), tail + side_way * 0.12 + Vector3(0, 0.12, 0), tail])), Vector2(0.03, 0.028))


func _draw_wash(delta: float) -> void:
	var v: Vehicle = wash.car if not wash.is_empty() and is_instance_valid(wash.car) else null
	_gantry.position = here(Vector2(F.WASH.x, _gantry_y))
	var on := v != null
	for j in _jets:
		j.emitting = on
	# Les rouleaux se posent sur la carrosserie : les debout serrent les flancs, le couché suit le capot et le toit.
	var pinch := 1.62
	var high := 2.3
	if on and wash.t < F.PASS:
		var x := (_gantry_y - v.pos2.y) * v.forward.y
		var u := x / float(v.spec.length)
		if absf(u) < 0.62:
			pinch = float(v.spec.width) / 2.0 + 0.32
			var roof: float = v.model.roof_height()
			high = (roof if u > -0.36 and u < 0.2 else roof * 0.68) + 0.36
	var e := 1.0 - exp(-7.0 * delta)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var b := _brushes[k]
		b.position = Vector3(lerpf(b.position.x if b.position.x != 0.0 else s * pinch, s * pinch, e), 0.18, 0.1)
		b.rotation.y = _spin * -s
	var top := _brushes[2]
	top.position = Vector3(0, lerpf(top.position.y if top.position.y != 0.0 else high, high, e), -0.25)
	top.rotation.x = _spin
	for f in _foam:
		var m: MeshInstance3D = f.node
		m.visible = f.size > 0.02 and v != null
		if m.visible:
			var q: Vector3 = f.at
			var w := v.pos2 + Vector2(q.x, q.z).rotated(v.heading)
			m.position = here(w, q.y)
			m.rotation.y = f.yaw
			m.scale = Vector3.ONE * float(f.size) * float(f.big)


func _draw_air() -> void:
	var on: bool = not job.is_empty() and job.what == "air" and job.get("hose", false) and is_instance_valid(server)
	_air_hose.visible = on
	if not on:
		return
	var post := Vector2(F.AIR.at[0], F.AIR.at[1])
	var grip: Vector3 = server.model.fore_r.global_transform * CharacterModel.HAND
	var hand := Vector2(grip.x, grip.z)
	var pts := PackedVector3Array([here(post, 0.62) + Vector3(0, 0, 0.28), here(post + Vector2(0.15, 0.45), 0.06)])
	var from := post + Vector2(0.15, 0.45)
	# Par-dessus rien : il contourne la voiture par le même côté que lui.
	var v: Vehicle = job.car
	var a := v.to_local2(from)
	var b := v.to_local2(hand)
	var hx := float(v.spec.length) / 2.0 + 0.3
	var hy := float(v.spec.width) / 2.0 + 0.35
	if a.y * b.y < 0.0:
		var end := signf(b.x) if absf(b.x) > 0.3 else 1.0
		for q: Vector2 in [Vector2(end * hx, signf(a.y) * hy), Vector2(end * hx, signf(b.y) * hy)]:
			pts.append(here(v.pos2 + q.rotated(v.heading), 0.05))
	pts.append(Vector3(lerpf(from.x, grip.x, 0.86), g._ground_at(hand) + 0.08, lerpf(from.y, grip.z, 0.86)) if pts.size() < 3 else here(hand - Vector2.from_angle(server.facing) * 0.4, 0.08))
	pts.append(grip)
	_air_hose.line(FireCrew._smooth(pts), Vector2(0.022, 0.02))


# ————————————————————————— Essais —————————————————————————

func trial(where: String) -> void:
	enter()
	match where:
		"boom":
			_light(pumps[0], 1.5, true)
		"client":
			_next = 0.0
		"fuel", "wash", "air":
			# Le joueur au volant, à sa place, et le service demandé.
			_next = 999.0
			var spots := {"fuel": [387.2, -293.1, 0.0], "wash": [F.WASH.x, F.WASH.spot, -90.0], "air": [F.AIR.spot[0], F.AIR.spot[1], -90.0]}
			p.pos2 = Vector2(spots[where][0], spots[where][1])
			g._debug_command(["board berline %d 0" % int(spots[where][2])])
			p.money = maxi(p.money, 200)
			if where == "air":
				p.vehicle.flat[1] = true
				p.vehicle.health = 40.0
			action()
