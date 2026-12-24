class_name TowHook
extends RefCounted
## Le crochet de la dépanneuse dans les mains du joueur (étape 41) : il le décroche de la potence, tire le câble jusqu'à une
## voiture ou un distributeur, l'accroche. Une voiture se treuille à la manivelle puis suit derrière. Un distributeur tient
## au sol : il faut tirer dessus au volant, avec de l'élan, jusqu'à ce qu'il s'arrache ; il traîne ensuite au bout du câble.
## Réglages : data/coups.gd.

const DATA := preload("res://data/coups.gd")
const ECONOMY := preload("res://data/economy.gd")
const DAY := Heists.DAY

var g: Node
var p: Player
var rng := RandomNumberGenerator.new()
## Le camion dont on tient le câble, et ce qu'il y a au bout : "" (rangé), "hand" (dans la main), "car", "atm".
var truck: Vehicle
var held := ""
var link: TowLink
var slack := 0.0
## Distributeurs : {id, pos, face (nœud), state ("up"|"torn"|"open"|"gone"), strain, body: Vector2, yaw, wait, value, spark}.
var atms: Array[Dictionary] = []
var tied := {}
## Travail en cours : {kind, t, need, at, atm}.
var work := {}
var _cable: HoseLine
var _hook: MeshInstance3D
var _wall: StaticBody3D
var _taut := false
var _length := 0.0
var _groan := 0.0
var _scrape := 0.0
var _bills := 0.0


func _init(game: Node) -> void:
	g = game
	p = game.player
	rng.randomize()
	_wall = StaticBody3D.new()
	_wall.name = "Distributeurs"
	_wall.collision_layer = 1
	_wall.collision_mask = 0
	for id: String in DATA.ATMS:
		for it: Dictionary in g.world.interiors:
			if String(it.def.id) == DATA.ATMS[id] and String(it.def.door.side) == "s":
				var at := wall_spot(g.world, it)
				if at != Vector2.INF:
					_add(id, at)
	g.add_child(_wall)


## Contre la vitrine, loin de la porte, et jamais derrière la pancarte « à vendre » ni un poteau du trottoir.
static func wall_spot(world: ZoneWorld, it: Dictionary) -> Vector2:
	var door: float = (it.door_outside as Vector2).x
	var y: float = (it.door_outside as Vector2).y - 0.36
	var board := INF
	if ECONOMY.BUSINESSES.has(String(it.def.id)):
		board = float(it.def.x) + float(it.def.w) * float(it.def.door.at) + ECONOMY.sign_offset(it.def.door).x
	var best := Vector2.INF
	var top := -INF
	var n := int((float(it.def.w) - 2.4) / 0.2)
	for i in n + 1:
		var x: float = it.def.x + 1.2 + i * 0.2
		var at := Vector2(x, y)
		if absf(x - door) < 1.9 or absf(x - board) < 1.7 or world.blocked(at + Vector2(0, 0.9), 0.4) or world.blocked(at + Vector2(0, 2.2), 0.3):
			continue
		var edge := minf(x - float(it.def.x), float(it.def.x) + float(it.def.w) - x)
		var good := minf(absf(x - door), 4.0) - maxf(0.0, 2.2 - edge)
		if good > top:
			top = good
			best = at
	return best


func _add(id: String, at: Vector2) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.94, 1.8, 0.74)
	shape.shape = box
	shape.position = Vector3(at.x, g.world.base_at(at) + 0.9, at.y)
	_wall.add_child(shape)
	atms.append({"id": id, "pos": at, "node": null, "hole": null, "shape": shape, "state": "up", "strain": 0.0, "body": at, "yaw": 0.0, "wait": 0.0,
		"value": 0, "tilt": 0.0, "shake": 0.0, "rang": false})


# ————————————————————————— Le camion —————————————————————————

func _tail(v: Vehicle, off := 0.0) -> Vector2:
	return v.pos2 - v.forward * (float(v.spec.length) / 2.0 + off)


func _hitch() -> Vector2:
	return _tail(truck, 0.35)


## La dépanneuse dont on touche l'arrière.
func _near_truck() -> Vehicle:
	for v: Vehicle in g.vehicles:
		if v.style == "depanneuse" and not v.wrecked and v.kind != "rescue" and v.driver.is_empty() and absf(v.speed) < 0.4 and p.pos2.distance_to(_tail(v, 0.5)) < DATA.REACH + 0.2:
			return v
	return null


## Le véhicule dont un bout est à portée de main ; [véhicule, point].
func _near_eye() -> Array:
	var best := []
	var bd := DATA.REACH + 0.1
	for v: Vehicle in g.vehicles:
		if v == truck or v is Boat or v.two_wheels or v.on_rails or v.towed or DATA.NO_TOW.has(v.style) or absf(v.speed) > 0.4 or not v.driver.is_empty() or not v.ai_controls.is_empty():
			continue
		var half := float(v.spec.length) / 2.0 - 0.1
		for s: float in [1.0, -1.0]:
			var e := v.pos2 + v.forward * half * s
			var d := p.pos2.distance_to(e)
			if d < bd and e.distance_to(_hitch()) < DATA.CABLE:
				bd = d
				best = [v, e]
	return best


func _near_atm(states: Array) -> Dictionary:
	for a in atms:
		if states.has(a.state) and p.pos2.distance_to(a.body) < DATA.REACH + 0.1:
			return a
	return {}


func busy() -> bool:
	return held == "hand" or not work.is_empty()


# ————————————————————————— Le bouton —————————————————————————

func context() -> Array:
	if p.vehicle or not p.alive or p.stun_time > 0.0 or p.carrying != "" or p.swimming:
		return []
	if not work.is_empty():
		return []
	if held == "hand":
		var a := _near_atm(["up"])
		if not a.is_empty():
			return ["Accrocher", "Accrocher le câble au distributeur"]
		var e := _near_eye()
		if not e.is_empty():
			return ["Accrocher", "Accrocher %s" % (e[0] as Vehicle).label]
		if p.pos2.distance_to(_tail(truck, 0.5)) < DATA.REACH:
			return ["Ranger", "Ranger le crochet"]
		return []
	var torn := _near_atm(["torn"])
	if not torn.is_empty() and (truck == null or not is_instance_valid(truck) or absf(truck.speed) < 0.4):
		if _tool() == "":
			return ["Coffre", "Il faut un pied-de-biche ou une perceuse"]
		return ["Forcer", "Forcer le distributeur"]
	var v := _near_truck()
	if v:
		if held != "" and v == truck:
			if held == "car" and slack > 0.05:
				return ["Treuiller", "Treuiller %s" % link.load.label]
			return ["Décrocher", "Décrocher"]
		if held == "":
			return ["Crochet", "Prendre le crochet"]
	return []


func _tool() -> String:
	for id: String in ["crowbar", "drill"]:
		if p.tools.has(id):
			return id
	return ""


func action() -> bool:
	if context().is_empty():
		return false
	var m := p.model.hands()
	if held == "hand":
		var a := _near_atm(["up"])
		if not a.is_empty():
			_face(a.pos)
			m.begin("grab", _at(a.pos + Vector2(0, 0.36), 0.55), func() -> void: _tie(a))
			return true
		var e := _near_eye()
		if not e.is_empty():
			_face(e[1])
			m.begin("grab", _at(e[1], 0.5), func() -> void: _hook_up(e[0]))
			return true
		_face(_tail(truck))
		m.begin("grab", _at(_tail(truck, 0.1), 1.1), _stow)
		return true
	var torn := _near_atm(["torn"])
	if not torn.is_empty():
		if _tool() == "":
			g.hud.toast("La Fouine vend des pieds-de-biche. Rien d'autre n'ouvrira ça.", 2.8)
			return true
		_face(torn.body)
		p.vel2 = Vector2.ZERO
		work = {"kind": "open", "t": 0.0, "need": DATA.ATM.drill if _tool() == "drill" else DATA.ATM.pry, "atm": torn, "at": p.pos2}
		work.pose = "drill" if _tool() == "drill" else "pry"
		return true
	var v := _near_truck()
	if held == "":
		truck = v
		_face(_tail(v))
		m.begin("grab", _at(_tail(v, 0.1), 1.1), func() -> void:
			held = "hand"
			g.sound.play("chain", -10.0))
		return true
	if held == "car" and slack > 0.05:
		_face(truck.pos2 - truck.forward * 1.5)
		p.vel2 = Vector2.ZERO
		work = {"kind": "winch", "at": p.pos2, "pose": "crank"}
		return true
	_face(_tail(truck))
	m.begin("grab", _at(_tail(truck, 0.3), 0.8), _stow)
	return true


func _face(to: Vector2) -> void:
	if to.distance_to(p.pos2) > 0.05:
		p.facing = (to - p.pos2).angle()


func _at(q: Vector2, up: float) -> Vector3:
	return Vector3(q.x, g._ground_at(q) + up, q.y)


## Le crochet revient sur la potence ; ce qui était accroché reste là.
func _stow() -> void:
	if held != "":
		g.sound.play("chain", -12.0)
	if link:
		var v := link.load
		link.let_go()
		if is_instance_valid(v):
			v.kind = v.kind if v.kind in ["own", "home", "zone"] else "extra"
		link = null
	tied = {}
	held = ""
	truck = null


func _hook_up(v: Vehicle) -> void:
	if held != "hand" or not is_instance_valid(v) or not is_instance_valid(truck):
		return
	if v.kind == "parked":
		g.parked.release(v)
		v.kind = "extra"
		if not g.world.is_rural(v.pos2):
			g.police.crime("break_in", v.pos2)
	link = TowLink.new(truck, v)
	slack = maxf(0.0, link.hitch().distance_to(link.eye()))
	held = "car"
	g.sound.play("chain", -8.0)
	g.hud.toast("Accroché. Treuille-la à l'arrière du camion.", 2.4)


func _tie(a: Dictionary) -> void:
	if held != "hand" or not is_instance_valid(truck):
		return
	held = "atm"
	tied = a
	_length = clampf(_hitch().distance_to(a.pos) + 0.3, 3.5, DATA.CABLE)
	g.sound.play("chain", -6.0)
	g.hud.toast("Prends le volant et tire. Avec de l'élan, il viendra plus vite.", 3.2)


# ————————————————————————— Tour de jeu —————————————————————————

func physics(delta: float) -> void:
	for a in atms:
		if float(a.wait) > 0.0:
			a.wait = maxf(0.0, float(a.wait) - delta)
			if a.wait <= 0.0 and a.state != "up":
				a.wait = 0.01
				if not ViewFrame.shows(a.pos) and not ViewFrame.shows(a.body) and tied != a:
					_repair(a)
	if held == "":
		_do_work(delta)
		return
	if not is_instance_valid(truck) or truck.wrecked or not p.alive:
		_stow()
		return
	match held:
		"hand":
			if p.vehicle or p.stun_time > 0.0 or p.swimming or p.pos2.distance_to(_hitch()) > DATA.CABLE + 2.5 or p.weapon != "fists":
				g.hud.toast("Le crochet t'a échappé.", 1.8)
				_stow()
			else:
				# Au bout du câble, il le retient.
				var d := p.pos2 - _hitch()
				if d.length() > DATA.CABLE:
					var back := d.normalized() * (d.length() - DATA.CABLE)
					p.position -= Vector3(back.x, 0, back.y)
		"car":
			if not link.fine() or link.load == p.vehicle or link.load.burning:
				_stow()
			else:
				link.pull(delta, slack)
				_heavy(delta, 0.5)
		"atm":
			if tied.state == "up":
				_pull(delta)
			elif tied.state == "torn":
				_drag(delta)
			else:
				_stow()
	_do_work(delta)


## Ce qu'on traîne pèse : le camion accélère moins.
func _heavy(delta: float, k: float) -> void:
	if truck.sim:
		truck.sim.vel *= exp(-k * 0.35 * delta)


func _speed_away(n: Vector2) -> float:
	return (truck.sim.vel if truck.sim else truck.forward * truck.speed).dot(n)


## Le camion tire sur ce qui ne vient pas encore : ses roues patinent, il se cramponne.
func straining() -> bool:
	return held == "atm" and tied.get("state", "") == "up" and _taut


## Retient le camion au bout du câble ; renvoie la force du coup de collier (m/s). Ses roues l'empêchent de glisser de
## côté : c'est son élan vers l'avant qui s'arrête, il ne tourne pas autour du câble.
func _hold_back(anchor: Vector2, bite: float) -> float:
	var h := _hitch()
	var d := h - anchor
	_taut = d.length() >= _length - 0.02
	if d.length() <= _length:
		return 0.0
	var n := d.normalized()
	var f := truck.forward
	var along := n.dot(f)
	var over := (d.length() - _length) * bite
	var way := f / along if along > 0.4 else (f / along if along < -0.4 else n)
	truck.position -= Vector3(way.x, 0, way.y) * over
	var out := _speed_away(n)
	if out <= 0.0:
		return 0.0
	if truck.sim:
		truck.sim.vel -= way * out * bite
		truck.sim.yaw_rate *= 1.0 - bite
	truck.speed -= out * way.dot(f) * bite
	return out


func _pull(delta: float) -> void:
	var a := tied
	var jerk := _hold_back(a.pos, 1.0)
	var need: float = DATA.ATM.hold
	# (Câble tendu, moteur qui pousse : ça vient doucement ; un départ avec de l'élan compte bien plus.)
	a.strain = maxf(0.0, float(a.strain) + (jerk + float(DATA.ATM.grind) * delta if jerk > 0.0 else -float(DATA.ATM.ease) * delta))
	a.shake = move_toward(float(a.shake), 0.0, delta * 3.0)
	if jerk > 0.0:
		a.shake = 1.0
		if truck.sim:
			# Il se cramponne : les roues arrière patinent et fument.
			truck.sim.wheelspin = maxf(truck.sim.wheelspin, 0.85)
			truck.sim.marks[2] = maxf(truck.sim.marks[2], 0.75)
			truck.sim.marks[3] = maxf(truck.sim.marks[3], 0.75)
		_groan -= delta
		if jerk > 2.5:
			g.sound.play("port_clank", -6.0)
			g._shake = maxf(g._shake, minf(0.7, jerk * 0.08))
			g.effects.puff(a.pos + Vector2(0, 0.3), g._ground_at(a.pos))
			_buzz(0.7, 0.2)
		elif _groan <= 0.0:
			_groan = 0.42
			g.city_audio.play_at("cable_creak", a.pos, -8.0, p.pos2, 40.0)
			g.effects.puff(a.pos + Vector2(rng.randf_range(-0.4, 0.4), 0.3), g._ground_at(a.pos))
			_buzz(0.35, 0.3)
	a.tilt = lerpf(float(a.tilt), 0.3 * float(a.strain) / need, 1.0 - exp(-12.0 * delta))
	if not a.rang and float(a.strain) > need * float(DATA.ATM.alarm):
		a.rang = true
		g.sound.play("alarm_bell", -7.0)
		g.hud.toast("L'alarme du distributeur sonne !", 2.2)
		g.police.alarm(DATA.ATM.crime, a.pos, not g.police.masked)
	if float(a.strain) >= need:
		_tear(a)


func _buzz(k: float, seconds: float) -> void:
	if p.vehicle:
		Controls.rumble(k * 0.6, k, seconds)


func _tear(a: Dictionary) -> void:
	a.state = "torn"
	a.wait = float(DATA.ATM.days) * DAY
	a.value = rng.randi_range(DATA.ATM.cash[0], DATA.ATM.cash[1])
	a.yaw = (_hitch() - (a.pos as Vector2)).angle()
	(a.shape as CollisionShape3D).disabled = true
	_length = 4.2
	_put_hole(a)
	g.sound.play("metal_tear", -4.0)
	g.sound.play("glass_break", -10.0)
	g.effects.sparks(a.pos + Vector2(0, 0.2), g._ground_at(a.pos), 1.4)
	for i in 5:
		g.effects.puff(a.pos + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(0.0, 0.8)), g._ground_at(a.pos))
	g._shake = maxf(g._shake, 0.9)
	_buzz(1.0, 0.4)
	g.hud.toast("Il est à toi ! Sème la police, puis force-le dans un coin tranquille.", 3.6)


## Il traîne derrière le camion en raclant la chaussée.
func _drag(delta: float) -> void:
	var a := tied
	var h := _hitch()
	var d := h - (a.body as Vector2)
	if d.length() > _length:
		a.body = h - d.normalized() * _length
		a.yaw = lerp_angle(float(a.yaw), d.angle(), 1.0 - exp(-6.0 * delta))
	_taut = d.length() > _length - 0.1
	var v := absf(truck.speed)
	_heavy(delta, float(DATA.ATM.drag))
	if v > 2.5 and _taut:
		_scrape -= delta * v
		if _scrape <= 0.0:
			_scrape = 2.6
			g.effects.sparks(a.body, g._ground_at(a.body), clampf(v / 14.0, 0.2, 0.8))
			g.city_audio.play_at("car_scrape", a.body, -13.0, p.pos2, 40.0)
		for n: Npc in g.npcs.npcs:
			if n.alive and not n.busy() and n.pos2.distance_squared_to(a.body) < 1.0 and v > 4.0:
				g.npcs.hurt(n, 10.0, a.body, true)


func _do_work(delta: float) -> void:
	if work.is_empty():
		return
	var m := p.model.hands()
	if not p.alive or p.vehicle or p.stun_time > 0.0 or p.pos2.distance_to(work.at) > 0.5:
		_quit()
		return
	match String(work.kind):
		"winch":
			if link == null or not link.fine():
				_quit()
				return
			m.turn = fmod(m.turn + delta * 0.9, 1.0)
			_groan -= delta
			if _groan <= 0.0:
				_groan = 0.45
				g.city_audio.play_at("winch", truck.pos2, -9.0, p.pos2, 30.0)
			slack = move_toward(slack, 0.0, delta * DATA.WINCH)
			if slack <= 0.0 and link.up > 0.97:
				g.hud.toast("Elle est levée. En route.", 1.8)
				_quit()
		"open":
			var a: Dictionary = work.atm
			work.t = float(work.t) + delta
			_groan -= delta
			if _groan <= 0.0:
				_groan = 0.6
				a.shake = 1.0
				g.city_audio.play_at("port_clank", a.body, -14.0, p.pos2, 26.0)
				g.effects.sparks(a.body, g._ground_at(a.body), 0.25)
			a.shake = move_toward(float(a.shake), 0.0, delta * 4.0)
			if float(work.t) >= float(work.need):
				_quit()
				_open(a)


func _quit() -> void:
	work = {}


func _open(a: Dictionary) -> void:
	a.state = "open"
	var got := p.add_loot("cash", int(a.value))
	_bills = 1.0
	p.model.hands().begin("cash", _at(a.body, 0.5))
	g.sound.play("till", -6.0)
	for i in 6:
		g.effects.twinkle(a.body + Vector2.from_angle(rng.randf() * TAU) * 0.6, g._ground_at(a.body))
	g.hud.toast("%d € de billets dans le sac.%s" % [got, "" if got == int(a.value) else " Le reste ne rentre pas."], 3.2)
	if tied == a:
		_stow()
	g.coups.won("atm", got)
	g._save()


func progress() -> Array:
	if work.is_empty():
		return []
	if String(work.kind) == "open":
		return [float(work.t) / float(work.need), "Tu forces le coffre…"]
	return [1.0 - slack / maxf(0.1, DATA.CABLE), "Tu treuilles…"]


func status() -> String:
	match held:
		"hand":
			return "Tire le câble jusqu'à une voiture ou un distributeur"
		"atm":
			if tied.state == "up":
				var k := clampf(float(tied.strain) / float(DATA.ATM.hold), 0.0, 1.0)
				return "Ça vient : %d %%" % roundi(k * 100.0) if k > 0.02 else "Démarre et tire"
			return "Le distributeur te suit. Trouve un coin tranquille."
	return ""


## Mini-carte : les distributeurs du coin.
func marks() -> Array:
	return atms.filter(func(a: Dictionary) -> bool: return a.state == "up").map(func(a: Dictionary) -> Vector2: return a.pos)


func _repair(a: Dictionary) -> void:
	a.state = "up"
	a.strain = 0.0
	a.tilt = 0.0
	a.rang = false
	a.wait = 0.0
	a.body = a.pos
	a.yaw = 0.0
	(a.shape as CollisionShape3D).disabled = false
	if a.hole:
		(a.hole as Node3D).queue_free()
		a.hole = null


# ————————————————————————— À l'écran —————————————————————————

func _put_hole(a: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = g.streets.mesh("cp_atm_hole_0")
	mi.material_override = g._decor.decor_material()
	mi.position = _at(a.pos, 0.01)
	g.add_child(mi)
	a.hole = mi


func draw(_delta: float) -> void:
	var here := p.pos2
	for a in atms:
		var near: bool = here.distance_squared_to(a.body) < 80.0 * 80.0
		if a.node == null:
			if not near:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = g.streets.mesh("hl_atm_0", {"paint": Color("#2f5e4e")})
			mi.material_override = g._decor.decor_material()
			g.add_child(mi)
			a.node = mi
		var node: MeshInstance3D = a.node
		node.visible = near
		if not near:
			continue
		var j := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.02 * float(a.shake)
		if a.state == "up":
			# Debout, il penche vers le camion quand on tire.
			var way := Vector2(0, 1)
			if tied == a and is_instance_valid(truck):
				way = (_hitch() - (a.pos as Vector2)).normalized()
			var axis := Vector3(way.y, 0, -way.x)
			node.transform = Transform3D(Basis(axis, float(a.tilt)), _at(a.pos, 0.0) + j)
		else:
			# Couché sur le dos, la tête vers le camion ; il tressaute en raclant.
			var hop := 0.05 * absf(sin(Time.get_ticks_msec() * 0.02)) * clampf(absf(truck.speed) / 10.0, 0.0, 1.0) if held == "atm" and is_instance_valid(truck) else 0.0
			var yaw := float(a.yaw)
			var up := Vector3(cos(yaw), 0, sin(yaw))
			var front := Vector3.UP
			node.transform = Transform3D(Basis(up.cross(front), up, front), _at(a.body, 0.46 + hop) - up * 0.86 + j)
	_draw_cable()


func _draw_cable() -> void:
	if held == "":
		if _cable:
			_cable.visible = false
			_hook.visible = false
		return
	if _cable == null:
		_cable = HoseLine.new(HoseLine.cloth(Color("#3a3b40"), 0.7))
		g.add_child(_cable)
		_hook = MeshInstance3D.new()
		_hook.mesh = g.streets.mesh("tow_hook_0", {"chrome": Color("#d9d5c8"), "sun": Color("#e2b23a")})
		_hook.material_override = g._decor.decor_material()
		g.add_child(_hook)
	if not is_instance_valid(truck):
		return
	_cable.visible = true
	_hook.visible = true
	var top: Vector3 = truck.model.tow_point()
	var end := top + Vector3(0, -0.45, 0)
	var sag := 0.35
	match held:
		"hand":
			end = p.model.fore_r.global_transform * CharacterModel.HAND
		"car":
			end = _at(link.eye(), 0.62 + 0.3 * link.up)
			sag = clampf(slack * 0.05, 0.02, 0.2)
		"atm":
			if tied.state == "up":
				end = _at(tied.pos, 0.62) + Vector3(0, 0, 0.3)
			else:
				end = _at((tied.body as Vector2) + Vector2.from_angle(float(tied.yaw)) * 0.8, 0.5)
			sag = 0.02 if _taut else 0.3
	var far := top.distance_to(end)
	var pts := PackedVector3Array()
	for i in 9:
		var u := i / 8.0
		var q := top.lerp(end, u) - Vector3(0, sag * minf(1.0, far * 0.3) * 4.0 * u * (1.0 - u), 0)
		q.y = maxf(q.y, g._ground_at(Vector2(q.x, q.z)) + 0.05)
		pts.append(q)
	_cable.line(pts, Vector2(0.018, 0.018))
	_hook.global_transform = Transform3D(Basis(Vector3.UP, -truck.heading), end)


func reset() -> void:
	_quit()
	_stow()


func to_save() -> Dictionary:
	var out := {}
	for a in atms:
		if float(a.wait) > 0.0:
			out[a.id] = roundi(float(a.wait))
	return out


func from_save(s: Dictionary) -> void:
	for a in atms:
		if float(s.get(a.id, 0.0)) > 0.0:
			a.state = "gone"
			a.wait = float(s[a.id])
			a.body = a.pos
			(a.shape as CollisionShape3D).disabled = true
			if a.hole == null:
				_put_hole(a)
