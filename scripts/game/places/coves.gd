class_name Coves
extends GrandPlace
## Les Calanques (étape 41, lot E), dehors : trois plongeoirs (on se lance, on tourne en boule, on se redresse avant l'eau),
## l'épave de la Belle-Meringue et ses amphores à remonter dans le filet, Violette Oursin qui les paie, la corde pour
## ressortir ; et ceux qui sont là pour rien : plongeurs, baigneurs, kayaks, grimpeur, vieux pêcheur, bancs face à la mer.
## Réglages : data/coves.gd. La grotte des contrebandiers est à part (SmugglerCave).

const C := preload("res://data/coves.gd")
const W := Terrain.WATER

var heart := Vector2(C.HEART[0], C.HEART[1])
## Le saut du joueur : {phase « run », « fly », « rope », i, edge, dir, y0, t, v, rot, tuck, tucked, total, y}
var leap := {}
## Meilleures notes, et plongeoirs déjà payés.
var best := [0.0, 0.0, 0.0]
var paid := [false, false, false]
var _under := 0.0
var _cheer := 0.0
## {npc, phase, t, …}, et l'ordre de la file.
var kids: Array[Dictionary] = []
var queue: Array[Dictionary] = []
var sunny: Array[Npc] = []
var diver: Npc
var pape: Npc
var climber: Npc
var belayer: Npc
var watcher: Npc
var climb := {}
var kayaks: Array[Dictionary] = []
## Amphores : [prise, déjà payées aujourd'hui…] ; celle qu'il porte ; le filet.
var taken: Array[bool] = [false, false, false, false, false]
var jars: Array[MeshInstance3D] = []
var in_net := 0
var wait := 0.0
var jar: MeshInstance3D
var kit := false
var _net: MeshInstance3D
var _buoy: MeshInstance3D
var _netted: Array[MeshInstance3D] = []
var _rope: MeshInstance3D
var _line: Array[MeshInstance3D] = []
var _mask: MeshInstance3D
var _feet: Array[MeshInstance3D] = []
var _shoal: MultiMeshInstance3D
var _fish: Array[Dictionary] = []
## Assis sur un banc : {i, phase « go », « back », « sit », « up », t}
var bench := {}
var _todo: Array[Callable] = []
var _hint := 0
var _jar_at := 0.0


func _init(places: Object) -> void:
	super(places, "calanques")


func hook() -> void:
	pass


static func _v(q: Array) -> Vector2:
	return Vector2(q[0], q[1])


func inside() -> bool:
	return live and p.pos2.distance_to(heart) < 130.0


func day_time() -> bool:
	return g.clock.is_open([8, 20])


# ————————————————————————— Qui est là —————————————————————————

func enter() -> void:
	if live:
		return
	live = true
	mood = ""
	populate()


func populate() -> void:
	_todo.clear()
	_todo.append(_dress)
	if g.clock.is_open(C.PAPE.hours):
		_todo.append(func() -> void:
			pape = one(_v(C.PAPE.at), (C.PAPE.look as Dictionary).duplicate(true), C.PAPE.name, deg_to_rad(C.PAPE.face), C.PAPE_SAY)
			pape.set_meta("roadside", true)
			pape.set_meta("seated", true))
	if g.clock.is_open(C.DIVER.hours):
		_todo.append(func() -> void:
			diver = one(_v(C.DIVER.at), (C.VIOLETTE as Dictionary).duplicate(true), C.DIVER.name, deg_to_rad(C.DIVER.face), C.DIVER_SAY.hint)
			diver.set_meta("roadside", true))
	if not day_time() or g.weather.rain > 0.2:
		return
	for i in C.KIDS.size():
		_todo.append(func() -> void:
			var d: Dictionary = C.KIDS[i]
			var n := one(_v(C.KID_QUEUE[i]), (d.look as Dictionary).duplicate(true), d.name, 0.8, C.KID_SAY)
			n.set_meta("roadside", true)
			var k := {"npc": n, "phase": "queue", "t": 2.0 + i, "rot": 0.0}
			kids.append(k)
			queue.append(k))
	for i in C.SUN.size():
		_todo.append(func() -> void:
			var d: Dictionary = C.SUN[i]
			var l := bare(look(d.sex, "young"))
			l.merge({"outfit": "tank", "legs": "shorts", "footwear": "flat", "shoes": l.skin}, true)
			var n := one(_v(d.at), l, "Quelqu'un au soleil", deg_to_rad(d.way), C.SUN_SAY)
			n.set_meta("roadside", true)
			n.set_meta("stays", true)
			sunny.append(n))
	for i in C.KAYAKS.size():
		_todo.append(_add_kayak.bind(i))
	_todo.append(func() -> void:
		var l := bare(look("m", "young"))
		l.merge({"outfit": "tank", "legs": "shorts", "footwear": "sneaker"}, true)
		climber = one(_v(C.CLIMBER.at), l, "Grimpeur", -PI / 2.0, C.BELAY_SAY)
		climber.set_meta("roadside", true)
		climber.collision_mask = 0
		climb = {"phase": "up", "y": 2.0, "t": 0.0})
	_todo.append(func() -> void:
		var l := bare(look("f", "young"))
		l.merge({"outfit": "tee", "legs": "shorts", "footwear": "sneaker"}, true)
		belayer = one(_v(C.CLIMBER.belay), l, "Celle qui assure", (_v(C.CLIMBER.at) - _v(C.CLIMBER.belay)).angle(), C.BELAY_SAY)
		belayer.set_meta("roadside", true))
	_todo.append(func() -> void:
		watcher = one(_v(C.WATCHER), look("", "old"), "Randonneur", PI / 2.0, C.WATCHER_SAY)
		watcher.set_meta("roadside", true))


## Les objets : bouée, filet, amphores, poissons, cordes.
func _dress() -> void:
	# (Ce que le héros approche de tout près : sans sa silhouette au travers.)
	_buoy = piece("cv_buoy_0", {}, true)
	_net = piece("cv_net_0", {}, true)
	_rope = piece("cv_rope_1", {}, true)
	_rope.position = Vector3(C.ROPE.top[0], g._ground_at(_v(C.ROPE.edge)), C.ROPE.top[1])
	var wall := piece("cv_route_0", {}, true)
	wall.position = here(_v(C.CLIMBER.wall))
	if day_time() and g.weather.rain <= 0.2:
		_line = [piece("cv_rope_0"), piece("cv_rope_0")]
	if g.clock.is_open(C.PAPE.hours):
		var nets := piece("cv_mending_0", {}, true)
		put(nets, _v(C.PAPE.at), deg_to_rad(C.PAPE.face))
	for i in C.AMPHORAE.size():
		var a: Array = C.AMPHORAE[i]
		var mi := piece("cv_amphora_0")
		mi.scale = Vector3.ONE * 1.35
		mi.position = Vector3(a[0], _bed(_v(a)) + 0.2, a[1])
		mi.rotation = Vector3(0.0, deg_to_rad(a[2]), 1.25)
		mi.visible = not taken[i]
		jars.append(mi)
	_restock_net()
	_shoal = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = side.mesh("cv_fish_0")
	mm.instance_count = C.FISH
	_shoal.multimesh = mm
	_shoal.material_override = g._decor.decor_material()
	_shoal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(_shoal)
	things.append(_shoal)
	_fish.clear()
	for i in C.FISH:
		_fish.append({"a": rng.randf() * TAU, "r": rng.randf_range(2.6, 7.5), "s": rng.randf_range(0.25, 0.5) * (1.0 if i % 5 else -1.0), "y": rng.randf_range(0.35, 0.95), "p": rng.randf() * TAU, "off": 0.0})


func _bed(q: Vector2) -> float:
	return g.world.relief_at(q)


func cleared() -> void:
	_let_go_of_all()
	kids.clear()
	queue.clear()
	sunny.clear()
	kayaks.clear()
	jars.clear()
	_netted.clear()
	_fish.clear()
	_todo.clear()
	diver = null
	pape = null
	climber = null
	belayer = null
	watcher = null
	climb = {}
	_net = null
	_buoy = null
	_rope = null
	_line = []
	_shoal = null


func reset() -> void:
	_let_go_of_all()
	super()


## Rien ne reste accroché au joueur (parti, arrêté, partie rechargée).
func _let_go_of_all() -> void:
	if not leap.is_empty() or not bench.is_empty():
		_free_body()
		p.model.flip = 0.0
		p.model.sit = 0.0
	leap = {}
	bench = {}
	pose = ""
	_drop_jar(false)


func _hold_body() -> void:
	p.weapon = "fists"
	p.acting = true
	p.vel2 = Vector2.ZERO
	p.roll_time = 0.0
	p.land()
	p.collision_layer = 0
	p.collision_mask = 0


func _free_body() -> void:
	p.acting = false
	p.deck_y = NAN
	p.collision_layer = Player.LAYER
	p.collision_mask = Player.MASK


# ————————————————————————— Tour de jeu —————————————————————————

func physics(delta: float) -> void:
	p.lungs = float(C.GEAR.breath) if kit else Player.BREATH
	p.fins = float(C.GEAR.speed) if kit else 1.0
	if wait > 0.0:
		wait -= delta
		if wait <= 0.0:
			_tide()
	var d := p.pos2.distance_to(heart)
	if not live:
		if d < C.NEAR:
			enter()
		return
	if d > C.FAR and leap.is_empty() and bench.is_empty():
		leave()
		return
	if not _todo.is_empty() and Engine.get_physics_frames() % 4 == 0:
		(_todo.pop_front() as Callable).call()
	_cheer = maxf(0.0, _cheer - delta)
	_jump_off(delta)
	_sit(delta)
	_carry()
	for k in kids:
		_kid(k, delta)
	for y in kayaks:
		_kayak(y, delta)
	_climber(delta)
	_ashore(delta)


func skip(seconds: float) -> void:
	if wait > 0.0:
		wait = maxf(0.01, wait - seconds)


## Le sable a bougé : d'autres amphores.
func _tide() -> void:
	wait = 0.0
	taken.fill(false)
	for i in jars.size():
		jars[i].visible = true


# ————————————————————————— Le grand saut —————————————————————————

## Où l'on est, à t secondes du départ (y : hauteur des pieds).
static func arc(edge: Vector2, dir: Vector2, y0: float, t: float) -> Vector3:
	var q := edge + dir * float(C.DIVE.out) * t
	return Vector3(q.x, y0 + float(C.DIVE.up) * t - float(C.DIVE.pull) * 0.5 * t * t, q.y)


## Durée du vol jusqu'à l'eau.
static func flight(y0: float) -> float:
	var up := float(C.DIVE.up)
	var pull := float(C.DIVE.pull)
	return (up + sqrt(up * up + 2.0 * pull * (y0 - W - 0.2))) / pull


func _slab() -> int:
	for i in C.LEAPS.size():
		if p.pos2.distance_to(_v(C.LEAPS[i].at)) < 1.9:
			return i
	return -1


func _edge(i: int) -> Vector2:
	return _v(C.LEAPS[i].at) + Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir)) * float(C.LIP)


func _launch(i: int) -> Dictionary:
	var e := _edge(i)
	var y0: float = g._ground_at(e - Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir)) * 1.2) + 0.1
	return {"phase": "run", "i": i, "edge": e, "dir": Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir)), "y0": y0, "t": 0.0, "v": 2.4, "rot": 0.0, "tuck": 0.0, "tucked": false, "total": flight(y0), "y": y0}


## Croix sur la dalle, tourné vers le large : on y va.
func jump() -> bool:
	if not leap.is_empty():
		return true
	var i := _slab() if live and free_hands() and not p.swimming else -1
	if i < 0 or Vector2.from_angle(p.facing).dot(Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir))) < 0.35 or _kid_on(i):
		return false
	_go_for_it(i)
	return true


func _go_for_it(i: int) -> void:
	_hold_body()
	leap = _launch(i)
	g.sound.play("roll", -12.0, 0.1)


func _kid_on(i: int) -> bool:
	return i == 0 and kids.any(func(k: Dictionary) -> bool: return k.phase in ["run", "fly"])


func _jump_off(delta: float) -> void:
	if _under > 0.0:
		# Il s'enfonce, puis remonte tout seul (s'il n'a pas déjà choisi).
		_under -= delta
		if _under <= 0.0 and p.diving:
			p.toggle_dive()
	if leap.is_empty():
		p.model.flip = move_toward(p.model.flip, 0.0, delta * 7.0)
		return
	if leap.phase == "rope":
		_rope_step(delta)
		return
	var dir: Vector2 = leap.dir
	p.facing = rotate_toward(p.facing, dir.angle(), 14.0 * delta)
	if leap.phase == "run":
		leap.v = minf(float(C.DIVE.run), float(leap.v) + 22.0 * delta)
		p.vel2 = dir * float(leap.v)
		p.pos2 = p.pos2.move_toward(leap.edge, float(leap.v) * delta)
		p.deck_y = lerpf(g._ground_at(p.pos2) if is_nan(p.deck_y) else p.deck_y, leap.y0, minf(1.0, delta * 14.0))
		if p.pos2.distance_to(leap.edge) < 0.02:
			leap.phase = "fly"
			pose = "swan"
			g.sound.play("swing_heavy", -9.0, 0.08)
			Controls.rumble(0.3, 0.0, 0.08)
		return
	leap.t = float(leap.t) + delta
	var at3 := arc(leap.edge, dir, leap.y0, leap.t)
	p.pos2 = Vector2(at3.x, at3.z)
	p.vel2 = Vector2.ZERO
	p.deck_y = at3.y
	leap.rot = spin(leap, float(leap.t) > 0.1 and (Input.is_action_pressed("jump") or g._debug_held), delta)
	pose = "tuck" if float(leap.tuck) > 0.4 else ("swan" if not _crooked(leap) else "flop")
	if at3.y <= W + 0.2:
		_enter_water()


## Un pas de rotation. held : en boule, il tourne vite ; ouvert, il se redresse vers la verticale la plus proche.
## Sans jamais se mettre en boule : un plongeon tout simple, qui finit la tête en bas.
static func spin(l: Dictionary, held: bool, delta: float) -> float:
	l.tuck = move_toward(float(l.tuck), 1.0 if held else 0.0, delta * 9.0)
	var rot: float = l.rot
	if held:
		l.tucked = true
	if float(l.tuck) > 0.05 and l.tucked:
		rot -= float(C.DIVE.spin) * delta * lerpf(0.35, 1.0, float(l.tuck))
	elif not l.tucked:
		rot = -PI * 0.97 * smoothstep(0.22, 0.98, float(l.t) / float(l.total))
	else:
		rot = move_toward(rot, roundf(rot / PI) * PI, float(C.DIVE.right) * delta)
	return rot


## De travers, tout près de l'eau : il s'en rend compte.
func _crooked(l: Dictionary) -> bool:
	return float(l.tucked) > 0.5 and float(l.total) - float(l.t) < 0.3 and off(float(l.rot)) > float(C.CLEAN[1])


## Écart à la verticale (la tête ou les pieds en bas, c'est pareil).
static func off(rot: float) -> float:
	return absf(rot - roundf(rot / PI) * PI)


## [note sur dix, nom de la figure, « perfect », « clean » ou « flop »]
static func mark_of(i: int, rot: float) -> Array:
	var e := off(rot)
	var turns := int(floorf((absf(rot) + 0.5) / TAU))
	var q := clampf(1.0 - e / 1.25, 0.0, 1.0)
	var kind := "perfect" if e < float(C.CLEAN[0]) else ("clean" if e < float(C.CLEAN[1]) else "flop")
	var note := 0.0 if kind == "flop" else clampf(q * (6.4 + 1.25 * mini(turns, 2) + 0.55 * i), 0.0, 10.0)
	return [snappedf(note, 0.1), ["Plongeon", "Salto", "Double salto", "Triple salto"][mini(turns, 3)], kind]


func _enter_water() -> void:
	var i: int = leap.i
	var m := mark_of(i, leap.rot)
	var turns := int(floorf((absf(float(leap.rot)) + 0.5) / TAU))
	# Le tour entamé ne se voit plus : il repart de la même pose, à moins d'un tour.
	p.model.flip = wrapf(float(leap.rot), -TAU + 0.2, 0.2)
	var dir: Vector2 = leap.dir
	leap = {}
	pose = ""
	_free_body()
	p.sea = g.world.sea_depth(p.pos2)
	p.swimming = true
	p.vel2 = dir * 1.6
	g.effects.droplets(p.pos2, W, 1.0 + 0.4 * i)
	g.effects.droplets(p.pos2, W, 0.6)
	if m[2] == "flop":
		g.effects.droplets(p.pos2, W, 1.8)
		g.sound.play("flop", -1.0)
		g._shake = maxf(g._shake, 0.5)
		Controls.rumble(0.9, 0.9, 0.25)
		p.health = maxf(1.0, p.health - float(C.FLOP_HURT) * (0.6 + 0.4 * i))
		p.model.vital().hit(dir, 0.8)
	else:
		p.diving = true
		_under = 0.75
		g.sound.play("dive_in", -3.0)
		Controls.rumble(0.4, 0.3, 0.14)
		for k in 7:
			g.effects.bubble_up(p.pos2 + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.7, W)
	var text := "%s  ·  %s / 10" % [m[1], ("%.1f" % m[0]).replace(".", ",")]
	if m[2] == "flop":
		text = "À plat ! 0 / 10"
	elif m[2] == "perfect":
		text = "%s, entrée parfaite  ·  %s / 10" % [m[1], ("%.1f" % m[0]).replace(".", ",")]
	if m[0] > best[i] + 0.05 and m[2] != "flop":
		if best[i] > 0.0:
			text += "  ·  record !"
		best[i] = m[0]
	g.hud.toast(text, 2.8)
	_judge(m)
	if m[2] == "perfect" and turns >= 1 and not paid[i]:
		paid[i] = true
		side.pay(int(C.LEAPS[i].pay), true, p.pos2)
		g.hud.notify("La cagnotte des plongeurs, %s : +%d €" % [C.LEAPS[i].name, int(C.LEAPS[i].pay)], Color("#6fa35f"))
		g._save()


## Ceux qui attendent leur tour ont vu.
func _judge(m: Array) -> void:
	var who: Array = queue.filter(func(k: Dictionary) -> bool: return k.phase == "queue" and calm(k.npc))
	if who.is_empty():
		return
	var kind := "flop" if m[2] == "flop" else ("high" if float(m[0]) >= 7.0 else "good")
	var words: String = pick(C.JURY[kind])
	if words.contains("%s"):
		words = words % NOTES[clampi(roundi(m[0]), 0, 10)]
	say(who[0].npc, words[0].to_upper() + words.substr(1), 3.0)
	_cheer = 0.0 if kind == "flop" else (3.0 if kind == "high" else 1.4)
	if kind == "flop":
		for k: Dictionary in who:
			k.npc.model.hands().begin("startle")


const NOTES := ["zéro", "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix"]


# ————————————————————————— La corde —————————————————————————

func _rope_step(delta: float) -> void:
	leap.t = float(leap.t) + delta / float(C.ROPE.time)
	var u: float = minf(1.0, leap.t)
	var sea_at := _v(C.ROPE.sea)
	var edge := _v(C.ROPE.edge)
	var top: float = g._ground_at(_v(C.ROPE.land))
	p.facing = rotate_toward(p.facing, (edge - sea_at).angle(), 12.0 * delta)
	# D'abord la corde, une main après l'autre ; puis le rebord, et deux pas.
	p.pos2 = (leap.from as Vector2).lerp(sea_at, smoothstep(0.0, 0.26, u)).lerp(edge, smoothstep(0.55, 0.82, u)).lerp(_v(C.ROPE.land), smoothstep(0.78, 1.0, u))
	p.deck_y = lerpf(W - SwimSide.FLOAT, top, smoothstep(0.06, 0.8, u))
	p.vel2 = Vector2.ZERO
	pose = "cliff" if u < 0.8 else ""
	if u >= 1.0:
		leap = {}
		pose = ""
		_free_body()
		p.leave_water()
		g.swim_side._soaked()


# ————————————————————————— Les plongeurs —————————————————————————

func _to_sea(n: Npc, on: bool, under := false) -> void:
	n.model.swim = move_toward(n.model.swim, (2.0 if under else 1.0) if on else 0.0, 0.12)


func _kid(k: Dictionary, delta: float) -> void:
	var n: Npc = k.npc if is_instance_valid(k.npc) else null
	if n == null:
		return
	k.t = float(k.t) - delta
	if not calm(n) and k.phase in ["queue", "back"]:
		n.deck_y = NAN
		return
	hold(n)
	var hands := n.model.hands()
	match String(k.phase):
		"queue":
			var slot := queue.find(k)
			hands.work = ("cheer" if slot % 2 else "clap") if _cheer > 0.0 else ""
			if slot < 0:
				queue.append(k)
				return
			if step(n, _v(C.KID_QUEUE[mini(slot, 2)]), 2.4, delta, 0.25):
				face(n, _v(C.LEAPS[0].at) + Vector2(2, 2), delta, 4.0)
				var clear: bool = leap.is_empty() and p.pos2.distance_to(_v(C.LEAPS[0].at)) > 2.6 and not _kid_on(0) and mood == ""
				if slot == 0 and k.t < 0.0 and clear and n.seen:
					k.leap = _launch(0)
					k.leap.plan = pick([0.0, 0.0, 0.5, 0.52, 0.3])
					k.phase = "walk"
					queue.erase(k)
					for q in queue:
						q.t = maxf(float(q.t), rng.randf_range(5.0, 9.0))
		"walk":
			hands.work = ""
			if step(n, _v(C.LEAPS[0].at) - (k.leap.dir as Vector2) * 0.9, 2.6, delta, 0.25):
				face(n, k.leap.edge, delta, 9.0)
				if k.t < -2.2:
					k.phase = "run"
					n.collision_mask = 0
					n.deck_y = g._ground_at(n.pos2)
		"run":
			var l: Dictionary = k.leap
			l.v = minf(5.6, float(l.v) + 18.0 * delta)
			n.vel2 = (l.dir as Vector2) * float(l.v)
			n.pos2 = n.pos2.move_toward(l.edge, float(l.v) * delta)
			n.deck_y = lerpf(n.deck_y, l.y0, minf(1.0, delta * 12.0))
			n.facing = rotate_toward(n.facing, (l.dir as Vector2).angle(), 14.0 * delta)
			if n.pos2.distance_to(l.edge) < 0.03:
				k.phase = "fly"
				if rng.randf() < 0.5:
					n.say(pick(["Géronimo !", "Regardez !", "Yaaah !"]), 1.4, true)
		"fly":
			var l: Dictionary = k.leap
			l.t = float(l.t) + delta
			var q := arc(l.edge, l.dir, l.y0, l.t)
			n.pos2 = Vector2(q.x, q.z)
			n.vel2 = Vector2.ZERO
			n.deck_y = q.y
			var held: bool = float(l.t) > 0.12 and float(l.t) < 0.12 + float(l.plan)
			l.rot = spin(l, held, delta)
			n.model.flip = l.rot
			hands.work = "tuck" if float(l.tuck) > 0.4 else ("flop" if off(l.rot) > 0.8 and float(l.t) > 0.7 else "swan")
			if q.y < W + 0.15:
				var bad: bool = off(l.rot) > float(C.CLEAN[1])
				g.effects.droplets(n.pos2, W, 1.5 if bad else 0.9)
				sound_at("flop" if bad else "dive_in", n.pos2, -8.0)
				n.model.flip = wrapf(float(l.rot), -TAU + 0.2, 0.2)
				k.phase = "under"
				k.t = 0.9
				k.flop = bad
		"under":
			hands.work = ""
			n.model.flip = move_toward(n.model.flip, 0.0, delta * 6.0)
			n.deck_y = lerpf(n.deck_y, W - SwimSide.UNDER, minf(1.0, delta * 7.0))
			_to_sea(n, true, true)
			n.pos2 += (k.leap.dir as Vector2) * delta * 1.2
			n.vel2 = (k.leap.dir as Vector2) * 1.2
			if k.t < 0.0:
				k.phase = "swim"
				if k.flop:
					n.say(pick(["Aïe.", "J'ai glissé !", "Ça pique…"]), 2.0, true)
		"swim":
			_to_sea(n, true)
			n.deck_y = lerpf(n.deck_y, W - SwimSide.FLOAT, minf(1.0, delta * 6.0))
			var to := _v(C.ROPE.sea)
			# (Au large de la dalle d'abord : on ne nage pas à travers la roche.)
			if n.pos2.y > to.y + 1.2:
				to = Vector2(maxf(n.pos2.x, to.x + 0.8), to.y)
			var by := to - n.pos2
			var busy_rope: bool = leap.get("phase", "") == "rope" or kids.any(func(o: Dictionary) -> bool: return o != k and o.phase == "rope")
			n.vel2 = n.vel2.lerp(Vector2.ZERO if busy_rope and by.length() < 2.0 else by.normalized() * 2.1, 1.0 - exp(-4.0 * delta))
			n.pos2 += n.vel2 * delta
			if n.vel2.length() > 0.3:
				n.facing = rotate_toward(n.facing, n.vel2.angle(), 5.0 * delta)
			if n.pos2.distance_to(_v(C.ROPE.sea)) < 0.4 and not busy_rope:
				k.phase = "rope"
				k.u = 0.0
				k.from = n.pos2
		"rope":
			k.u = float(k.u) + delta / (float(C.ROPE.time) * 1.35)
			var u: float = minf(1.0, k.u)
			_to_sea(n, false)
			n.vel2 = Vector2.ZERO
			n.facing = rotate_toward(n.facing, PI, 10.0 * delta)
			n.pos2 = (k.from as Vector2).lerp(_v(C.ROPE.sea), smoothstep(0.0, 0.26, u)).lerp(_v(C.ROPE.edge), smoothstep(0.55, 0.82, u)).lerp(_v(C.ROPE.land), smoothstep(0.78, 1.0, u))
			n.deck_y = lerpf(W - SwimSide.FLOAT, g._ground_at(_v(C.ROPE.land)), smoothstep(0.06, 0.8, u))
			hands.work = "cliff" if u < 0.8 else ""
			if u >= 1.0:
				n.deck_y = NAN
				n.model.swim = 0.0
				n.model.flip = 0.0
				n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER
				if n.seen:
					hands.begin("shake")
				k.phase = "queue"
				k.t = rng.randf_range(5.0, 10.0)
				queue.append(k)


# ————————————————————————— Les kayaks —————————————————————————

func _add_kayak(i: int) -> void:
	var d: Dictionary = C.KAYAKS[i]
	var ring := PackedVector2Array()
	for q: Array in d.way:
		ring.append(_v(q))
	# Un tour arrondi, point par point.
	var smooth := PackedVector2Array()
	var count := ring.size()
	for k in count:
		for s in 8:
			smooth.append(ring[k].cubic_interpolate(ring[(k + 1) % count], ring[posmod(k - 1, count)], ring[(k + 2) % count], s / 8.0))
	var l := bare(look("f" if i else "m", "young"))
	l.merge({"outfit": "tank", "legs": "shorts"}, true)
	var n := one(smooth[0], l, "Quelqu'un en kayak", 0.0, ["Belle eau, hein ?", "J'ai vu une bouée jaune, là-bas.", "Pagaie à droite. À droite. À… bon."])
	n.collision_mask = 0
	n.set_meta("roadside", true)
	n.set_meta("seated", true)
	var boat := piece("cv_kayak_0", {"paint": Color(String(d.color))})
	var oar := piece("cv_paddle_0", {"paint": Color("#f0e6cf")})
	kayaks.append({"npc": n, "boat": boat, "oar": oar, "way": smooth, "k": 0, "v": 0.0, "speed": float(d.speed), "h": 0.0, "said": 0.0, "drip": 0.0})


func _kayak(y: Dictionary, delta: float) -> void:
	var n: Npc = y.npc if is_instance_valid(y.npc) else null
	if n == null or not n.alive:
		return
	hold(n)
	n.state = Npc.State.WORK
	var way: PackedVector2Array = y.way
	# (Plus large que son demi-tour : sinon il tournerait autour du point sans jamais l'atteindre.)
	while n.pos2.distance_to(way[int(y.k)]) < 2.6:
		y.k = (int(y.k) + 1) % way.size()
	var to := way[int(y.k)] - n.pos2
	y.h = rotate_toward(float(y.h), to.angle(), 0.9 * delta)
	# On ne passe pas sur un nageur, ni sous un bateau.
	var ahead := n.pos2 + Vector2.from_angle(y.h) * 2.6
	var stop: bool = p.swimming and p.pos2.distance_to(ahead) < 2.4
	for o: Vehicle in g.vehicles:
		if o is Boat and o.pos2.distance_to(ahead) < 5.0 and absf(o.speed) > 0.5:
			stop = true
	if stop and y.said <= 0.0:
		y.said = 8.0
		say(n, pick(["Hé ! Doucement !", "Priorité à droite ! Ou à gauche ! À la mer, quoi !", "Attention devant !"]), 2.4, false)
	y.said = maxf(0.0, float(y.said) - delta)
	y.v = move_toward(float(y.v), 0.0 if stop else float(y.speed), delta * 1.2)
	n.pos2 += Vector2.from_angle(y.h) * float(y.v) * delta
	n.vel2 = Vector2.ZERO
	n.facing = y.h
	n.deck_y = W - 0.24 + sin(t * 1.4 + n.get_instance_id() % 7) * 0.03
	n.model.hands().work = "paddle" if float(y.v) > 0.3 else ""
	y.drip = float(y.drip) - delta
	if y.drip <= 0.0 and float(y.v) > 0.5 and n.seen:
		y.drip = 1.21
		sound_at("paddle", n.pos2, -15.0)


# ————————————————————————— Le grimpeur —————————————————————————

func _climber(delta: float) -> void:
	if climb.is_empty() or not is_instance_valid(climber):
		return
	if not climber.alive:
		climber.deck_y = NAN
		return
	climber.state = Npc.State.WORK
	climber.vel2 = Vector2.ZERO
	climber.pos2 = _v(C.CLIMBER.at)
	climber.facing = -PI / 2.0
	climb.t = float(climb.t) + delta
	var hands := climber.model.hands()
	match String(climb.phase):
		"up":
			# Par à-coups : une prise, une poussée.
			hands.work = "cliff"
			climb.y = float(climb.y) + delta * maxf(0.0, sin(t * 1.7 + 1.2)) * 0.85
			if climb.y >= float(C.CLIMBER.up):
				climb.phase = "rest"
				climb.t = 0.0
				if climber.seen:
					climber.say(pick(["Vue imprenable !", "Je vois la jetée d'ici !", "Et maintenant, la partie facile."]), 2.4, true)
		"rest":
			hands.work = "abseil"
			if climb.t > 3.2:
				climb.phase = "down"
		"down":
			hands.work = "abseil"
			climb.y = maxf(0.0, float(climb.y) - delta * 1.5 * (0.35 + absf(sin(t * 1.6))))
			if climb.y <= 0.0:
				climb.phase = "foot"
				climb.t = 0.0
		"foot":
			hands.work = ""
			if climb.t > 4.0:
				climb.phase = "up"
	climber.deck_y = g._ground_at(climber.pos2) + float(climb.y)


# ————————————————————————— À terre —————————————————————————

func _ashore(delta: float) -> void:
	for n in sunny:
		if calm(n):
			hold(n)
			n.vel2 = Vector2.ZERO
			n.pos2 = n.get_meta("home")
			n.model.hands().work = "sunbathe"
		elif is_instance_valid(n):
			n.model.hands().work = ""
	if calm(belayer):
		hold(belayer)
		still(belayer, delta)
		face(belayer, _v(C.CLIMBER.at), delta)
		belayer.model.hands().work = "belay"
	if calm(watcher):
		hold(watcher)
		still(watcher, delta)
		watcher.model.hands().work = "" if p.pos2.distance_to(watcher.pos2) < 2.5 else "binoculars"
		if p.pos2.distance_to(watcher.pos2) > 2.5:
			watcher.facing = rotate_toward(watcher.facing, PI / 2.0 + sin(t * 0.2) * 0.5, delta)
	if calm(pape):
		hold(pape)
		pape.vel2 = Vector2.ZERO
		pape.pos2 = _v(C.PAPE.at)
		pape.facing = rotate_toward(pape.facing, deg_to_rad(C.PAPE.face), 3.0 * delta)
		pape.set_meta("seated", true)
		pape.model.hands().work = "netting"
	elif is_instance_valid(pape):
		pape.remove_meta("seated") if pape.has_meta("seated") else null
		pape.model.hands().work = ""
	if calm(diver):
		hold(diver)
		still(diver, delta)
		var close := p.pos2.distance_to(diver.pos2) < 4.5
		face(diver, p.pos2 if close else diver.pos2 + Vector2.from_angle(deg_to_rad(C.DIVER.face)), delta, 5.0)
		diver.model.hands().work = "mend" if not close and fposmod(t, 11.0) < 7.0 else ""


# ————————————————————————— L'épave et ses amphores —————————————————————————

func _jar_near() -> int:
	for i in taken.size():
		if not taken[i] and p.pos2.distance_to(_v(C.AMPHORAE[i])) < 1.7:
			return i
	return -1


## Le bouton d'action dans l'eau (SwimSide le demande d'abord ici).
func wet_context() -> Array:
	if not live or not leap.is_empty() or p.stun_time > 0.0 or not p.alive or not p.swimming:
		return []
	if p.pos2.distance_to(_v(C.ROPE.sea)) < 2.0 and not p.diving and not kids.any(func(k: Dictionary) -> bool: return k.phase == "rope"):
		return ["Grimper", "Grimper à la corde"]
	if jar != null:
		return ["Déposer", "Poser l'amphore dans le filet"] if p.pos2.distance_to(_v(C.BUOY)) < 2.4 else []
	if p.diving and not p.arms and _jar_near() >= 0:
		return ["Prendre", "Prendre l'amphore"]
	return []


func wet_action() -> void:
	match String(wet_context()[0]):
		"Grimper":
			leap = {"phase": "rope", "t": 0.0, "from": p.pos2}
			_hold_body()
			p.deck_y = W - SwimSide.FLOAT
			p.swimming = false
			p.diving = false
			g.sound.play("climb_out", -10.0, 0.05)
		"Déposer":
			_drop_jar(false)
			in_net += 1
			_restock_net()
			g.sound.play("clink", -9.0)
			g.effects.bubble_up(_v(C.BUOY), W)
			var left := taken.count(false)
			g.hud.toast("Dans le filet : %d.  %s" % [in_net, "Encore %d dessous." % left if left > 0 else "Violette va être contente."], 2.6)
		"Prendre":
			var i := _jar_near()
			taken[i] = true
			if i < jars.size():
				jars[i].visible = false
			jar = piece("cv_amphora_0", {}, true)
			p.arms = true
			g.sound.play("clink", -12.0)
			for k in 5:
				g.effects.bubble_up(p.pos2 + Vector2.from_angle(rng.randf() * TAU) * 0.5, W)
			if _hint < 1:
				_hint += 1
				g.hud.toast("Remonte, puis pose-la dans le filet, sous la bouée jaune.", 3.2)


## Il la lâche. broken : elle se casse (choc, coup).
func _drop_jar(broken: bool) -> void:
	if jar == null:
		return
	if is_instance_valid(jar):
		drop(jar)
	jar = null
	p.arms = false
	if pose in ["cradle", "haul"]:
		pose = ""
	if broken:
		g.sound.play("tray_fall", -8.0)
		if not p.swimming:
			g.effects.puff(p.pos2, g._ground_at(p.pos2) + 0.4)
		g.hud.toast("L'amphore est en morceaux…", 2.4)
		if calm(diver) and diver.pos2.distance_to(p.pos2) < 20.0:
			say(diver, C.DIVER_SAY.broken, 3.0)


func _carry() -> void:
	if jar == null:
		return
	if not p.alive or p.stun_time > 0.0 or p.carrying != "":
		_drop_jar(true)
		return
	p.arms = true
	# Sous l'eau il la pousse devant lui, bras tendus.
	pose = "haul" if p.model.swim > 1.5 else "cradle"


func _restock_net() -> void:
	for m in _netted:
		drop(m)
	_netted.clear()
	if _net == null:
		return
	for i in in_net:
		var mi := piece("cv_amphora_0")
		mi.scale = Vector3.ONE * 0.9
		_netted.append(mi)


# ————————————————————————— Le bouton, à terre —————————————————————————

func _bench_near() -> int:
	for i in C.BENCHES.size():
		if p.pos2.distance_to(_v(C.BENCHES[i].at) + Vector2(0, 0.3)) < 1.25:
			return i
	return -1


func context() -> Array:
	if not live or not leap.is_empty():
		return []
	if not bench.is_empty():
		return ["Se lever", "Se lever"] if bench.phase == "sit" else []
	if jar != null:
		return ["Donner", "Donner l'amphore à Violette (+%d €)" % int(C.DIVER.pay)] if near(diver, 3.4) else []
	if not free_hands() or mood != "":
		return []
	if near(diver, 3.4):
		if in_net > 0:
			return ["Livrer", "%d amphore%s dans le filet (+%d €)" % [in_net, "s" if in_net > 1 else "", in_net * int(C.DIVER.pay)]]
		if not kit:
			return ["Acheter", "Masque et palmes (%d €)" % int(C.DIVER.gear)]
	var i := _slab()
	if i >= 0 and not _kid_on(i):
		return ["Plonger", "Plonger de %s" % C.LEAPS[i].name]
	if _bench_near() >= 0:
		return ["S'asseoir", "S'asseoir face à la mer"]
	return []


func action() -> void:
	match String(context()[0]):
		"Se lever":
			_stand_up()
		"Donner":
			var gift := jar
			jar = null
			p.arms = false
			pose = ""
			if is_instance_valid(gift):
				drop(gift)
			_deliver(1, true)
		"Livrer":
			var n := in_net
			in_net = 0
			_restock_net()
			_deliver(n, false)
		"Acheter":
			if not p.pay(int(C.DIVER.gear)):
				g.hud.toast("Il te faut %d €." % int(C.DIVER.gear), 2.0)
				say(diver, pick(C.DIVER_SAY.hint), 3.6)
				return
			kit = true
			g.sound.play("buy")
			diver.model.hands().begin("give")
			p.model.hands().begin("receive", Vector3.INF)
			say(diver, C.DIVER_SAY.gear, 3.6, false)
			g.hud.toast("Masque et palmes : %d secondes de souffle, et tu nages plus vite." % int(C.GEAR.breath), 3.6)
			g._save()
		"Plonger":
			_go_for_it(_slab())
		"S'asseoir":
			_sit_down(_bench_near())


func _deliver(n: int, by_hand: bool) -> void:
	diver.turn_to = p.pos2
	if by_hand:
		p.model.hands().begin("give")
		diver.model.hands().begin("receive")
	else:
		diver.model.hands().begin("give")
		p.model.hands().begin("receive", Vector3.INF)
	diver.model.vital().feel("happy")
	side.pay(n * int(C.DIVER.pay), true, diver.pos2)
	var done := not taken.has(false) and in_net == 0
	if done and wait <= 0.0:
		wait = float(C.TIDE) * Heists.DAY
		side.pay(int(C.DIVER.all), true, diver.pos2)
		say(diver, C.DIVER_SAY.all, 4.0, false)
		g.sound.play("race_win", -10.0)
	else:
		say(diver, pick(C.DIVER_SAY.paid), 3.0, false)
	diver.set_meta("talk_lines", C.DIVER_SAY.none if done else C.DIVER_SAY.hint)
	g._save()


# ————————————————————————— S'asseoir face à la mer —————————————————————————

func _sit_down(i: int) -> void:
	_hold_body()
	bench = {"i": i, "phase": "go", "t": 0.0, "eye": Vector2.ZERO}


func _stand_up() -> void:
	bench.phase = "up"


func _sit(delta: float) -> void:
	if bench.is_empty():
		return
	if not p.alive or g._busted >= 0.0 or p.stun_time > 0.0:
		p.model.sit = 0.0
		bench = {}
		_free_body()
		return
	var seat := _v(C.BENCHES[bench.i].at)
	var front := seat + Vector2(0, 0.62)
	bench.t = float(bench.t) + delta
	p.vel2 = Vector2.ZERO
	match String(bench.phase):
		"go":
			var by := front - p.pos2
			p.pos2 = p.pos2.move_toward(front, 2.8 * delta)
			if by.length() > 0.05:
				p.vel2 = by.normalized() * 2.8
				p.facing = rotate_toward(p.facing, by.angle(), 14.0 * delta)
			else:
				bench.phase = "back"
		"back":
			# Il se tourne vers la mer et s'assoit à reculons.
			p.facing = rotate_toward(p.facing, PI / 2.0, 9.0 * delta)
			if absf(angle_difference(p.facing, PI / 2.0)) < 0.5:
				p.pos2 = p.pos2.move_toward(seat + Vector2(0, 0.04), 1.9 * delta)
				p.model.sit = move_toward(p.model.sit, 1.0, delta * 3.6)
				if p.model.sit >= 1.0 and p.pos2.distance_to(seat) < 0.06:
					bench.phase = "sit"
					bench.t = 0.0
		"sit":
			bench.eye = (bench.eye as Vector2).lerp(_v(C.BENCHES[bench.i].look), 1.0 - exp(-0.9 * delta))
			if float(bench.t) > 0.5 and Controls.move().length() > 0.6:
				_stand_up()
		"up":
			bench.eye = Vector2.ZERO
			p.model.sit = move_toward(p.model.sit, 0.0, delta * 5.0)
			p.pos2 = p.pos2.move_toward(front, 3.0 * delta)
			if p.model.sit <= 0.0 and p.pos2.distance_to(front) < 0.04:
				bench = {}
				_free_body()


func outlook() -> Vector2:
	if live and leap.is_empty() and free_hands() and not p.swimming and _slab() >= 0:
		# Sur la dalle, on voit déjà l'eau, en bas.
		var i := _slab()
		return Vector2.from_angle(deg_to_rad(C.LEAPS[i].dir)) * (3.0 + 2.4 * i)
	if not bench.is_empty() and bench.phase == "sit":
		return bench.eye
	if not leap.is_empty() and leap.phase in ["run", "fly"]:
		# On voit où l'on va tomber.
		return (leap.dir as Vector2) * (3.0 + 2.4 * float(leap.i))
	return Vector2.INF


func outlook_far() -> float:
	return 2.0 if not bench.is_empty() else 1.35


func status() -> String:
	if not leap.is_empty():
		return "%s : tenir pour tourner, lâcher avant l'eau" % (Controls.pad("jump") if Controls.last_device == "gamepad" else "Espace") if leap.phase in ["run", "fly"] else ""
	if not live or p.vehicle:
		return ""
	var i := _slab()
	if i >= 0 and free_hands():
		return "Plongeoir de %s%s" % [C.LEAPS[i].name, "  ·  ta meilleure note : %s" % ("%.1f" % best[i]).replace(".", ",") if best[i] > 0.0 else ""]
	if jar != null:
		return "Amphore : le filet sous la bouée jaune, ou Violette sur la plage"
	return ""


func sights() -> Array:
	return [[Vector2(-484, 148), "cove"], [Vector2(-418, 252), "cove"]]


# ————————————————————————— À l'écran —————————————————————————

func draw(delta: float) -> void:
	super(delta)
	if not leap.is_empty() and leap.phase == "fly":
		p.model.flip = leap.rot
	_wear(delta)
	if not live or _buoy == null:
		return
	if jar != null and is_instance_valid(jar):
		jar.visible = p.vehicle == null
		var b := p.model.body.global_transform
		var u := smoothstep(1.2, 1.8, p.model.swim)
		_jar_at = lerpf(_jar_at, u, 1.0 - exp(-9.0 * delta))
		jar.global_transform = Transform3D(b.basis.orthonormalized() * Basis(Vector3.BACK, lerpf(0.35, 0.05, _jar_at)), b * Vector3(0.33, 0.24, 0.0).lerp(Vector3(0.12, 1.2, 0.0), _jar_at))
	# La bouée danse, le filet balance dessous.
	var at_ := _v(C.BUOY)
	var bob := sin(t * 1.3) * 0.07
	_buoy.position = Vector3(at_.x, W + bob, at_.y)
	_buoy.rotation = Vector3(sin(t * 0.9) * 0.09, 0.4, cos(t * 1.1) * 0.09)
	_net.position = Vector3(at_.x, W - 0.12 + bob * 0.6, at_.y + 0.9)
	_net.rotation = Vector3(0, sin(t * 0.3) * 0.3, 0)
	for i in _netted.size():
		var a := i * 1.3
		_netted[i].position = _net.position + Vector3(cos(a) * 0.22, -0.5 + 0.1 * (i % 2), sin(a) * 0.22)
		_netted[i].rotation = Vector3(0.6, a, 1.0)
	for y in kayaks:
		_draw_kayak(y)
	_draw_line()
	for n in sunny:
		if is_instance_valid(n) and n.seen and calm(n):
			_lay_down(n)
	_draw_fish(delta)


## La corde du grimpeur : de sa taille au relais, du relais aux mains de celle qui l'assure.
func _draw_line() -> void:
	if _line.size() < 2:
		return
	var on: bool = calm(climber) and is_instance_valid(belayer) and belayer.alive
	for l in _line:
		l.visible = on
	if not on:
		return
	var top := here(_v(C.CLIMBER.wall) + Vector2(0, 0.12), float(C.CLIMBER.top))
	_stretch(_line[0], climber.model.body.global_transform * Vector3(0.2, 0.1, 0.0), top)
	_stretch(_line[1], belayer.model.fore_r.global_transform * Vector3(0.0, -0.21, 0.0), top)


static func _stretch(l: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var up := b - a
	var y := up.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	l.global_transform = Transform3D(Basis(x, up, x.cross(y)), a)


## Sur sa serviette, les pieds vers la mer.
func _lay_down(n: Npc) -> void:
	var m := n.model
	var size := m.scale.x
	var q: Vector2 = n.get_meta("home")
	var b := Basis(Vector3.UP, -float(n.get_meta("way"))) * Basis(Vector3.BACK, PI / 2.0 - 0.1)
	var hips := Vector3(0, 0.36 * size, 0)
	m.global_transform = Transform3D(b.scaled_local(Vector3.ONE * size), here(q, 0.24 * size) - b * hips)


func _draw_kayak(y: Dictionary) -> void:
	var n: Npc = y.npc if is_instance_valid(y.npc) else null
	if n == null or not n.seen:
		(y.boat as Node3D).visible = false
		(y.oar as Node3D).visible = false
		return
	var m := n.model
	var boat: MeshInstance3D = y.boat
	var oar: MeshInstance3D = y.oar
	boat.visible = true
	oar.visible = true
	var q := m.global_position
	boat.position = Vector3(q.x, n.deck_y + 0.2, q.z)
	boat.rotation = Vector3(sin(m._time * 2.6) * 0.06, m.rotation.y, 0)
	# La pagaie va d'une main à l'autre.
	var r := m.fore_r.global_transform * Vector3(0.0, -0.21, 0.0)
	var l := m.fore_l.global_transform * Vector3(0.0, -0.21, 0.0)
	var x := (l - r).normalized() if l.distance_to(r) > 0.05 else Vector3.RIGHT
	var up := (Vector3.UP - x * x.y).normalized()
	oar.global_transform = Transform3D(Basis(x, up, x.cross(up)), (l + r) / 2.0)


## Le banc tourne autour de l'épave ; un nageur s'approche, il s'ouvre.
func _draw_fish(delta: float) -> void:
	if _shoal == null or p.pos2.distance_to(_v(C.BUOY)) > 45.0:
		return
	var mid := Vector2(-488.0, 219.0)
	for i in _fish.size():
		var f: Dictionary = _fish[i]
		f.a = float(f.a) + float(f.s) * delta * (1.0 + float(f.off) * 3.0)
		var r: float = float(f.r) + sin(t * 0.7 + float(f.p)) * 0.6 + float(f.off) * 3.0
		var q := mid + Vector2(cos(f.a) * r, sin(f.a) * r * 0.7)
		var fear := 1.0 if p.swimming and p.pos2.distance_to(q) < 2.6 else 0.0
		f.off = move_toward(float(f.off), fear, delta * (4.0 if fear > 0.0 else 0.6))
		var way := Vector2(-sin(f.a), cos(f.a) * 0.7) * signf(float(f.s))
		var yaw := -way.angle() + sin(t * 9.0 + float(f.p)) * 0.22
		_shoal.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (0.8 + 0.12 * (i % 4))), Vector3(q.x, W - float(f.y), q.y)))


## Le masque au front (sur les yeux à la nage) et les palmes, seulement dans l'eau.
func _wear(_delta: float) -> void:
	var on: bool = kit and p.swimming and p.vehicle == null
	if on and _mask == null:
		_mask = _tie("cv_mask_0", p.model.head)
		for shin: Node3D in [p.model.shin_l, p.model.shin_r]:
			_feet.append(_tie("cv_fin_0", shin))
	elif not on and _mask != null:
		for m: Node in [_mask] + _feet:
			if is_instance_valid(m):
				m.queue_free()
		_mask = null
		_feet.clear()
	if _mask and is_instance_valid(_mask):
		_mask.position = Vector3(0.27, 0.22, 0)
		_mask.rotation = Vector3(0, PI / 2.0, 0)
		for m in _feet:
			m.position = Vector3(0.02, -0.17, 0)
			m.rotation = Vector3(0, PI / 2.0, 0)


func _tie(model: String, to: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = side.mesh(model, {"paint": Color("#e8a02c")})
	mi.material_override = g._decor.held_material()
	to.add_child(mi)
	return mi


# ————————————————————————— Sauvegarde et essais —————————————————————————

func to_save() -> Dictionary:
	var gone: Array = taken.duplicate()
	if jar != null:
		# (Celle qu'il a dans les bras retourne au fond : on ne recharge pas une partie les mains pleines.)
		gone[maxi(0, gone.rfind(true))] = false
	return {"best": best.duplicate(), "paid": paid.duplicate(), "kit": kit, "wait": roundi(wait), "taken": gone, "net": in_net}


func from_save(d: Dictionary) -> void:
	_drop_jar(false)
	var b: Array = d.get("best", []) if d.get("best") is Array else []
	var q: Array = d.get("paid", []) if d.get("paid") is Array else []
	var k: Array = d.get("taken", []) if d.get("taken") is Array else []
	for i in 3:
		best[i] = clampf(float(b[i]), 0.0, 10.0) if i < b.size() else 0.0
		paid[i] = bool(q[i]) if i < q.size() else false
	for i in taken.size():
		taken[i] = bool(k[i]) if i < k.size() else false
	for i in jars.size():
		jars[i].visible = not taken[i]
	kit = bool(d.get("kit", false))
	wait = float(d.get("wait", 0.0))
	in_net = clampi(int(d.get("net", 0)), 0, 5)
	_restock_net()


## Commande d'essai : « place calanques [leap0|leap1|leap2|rope|wreck|diver|beach|bench|tower|hamlet|climber|gear] ».
func trial(where: String) -> void:
	var to: Vector2 = {"leap0": Vector2(-399.4, 231.6), "leap1": Vector2(-411.4, 250.6), "leap2": Vector2(-432, 262.4), "rope": Vector2(-391.4, 228.2), "wreck": Vector2(-486, 226),
		"diver": Vector2(-476.0, 146.6), "beach": Vector2(-496, 145), "bench": Vector2(-401.2, 45.2), "tower": Vector2(-537, 58.6), "hamlet": Vector2(-383, 156), "climber": Vector2(-486, 139)}.get(where, Vector2(-396, 150))
	if where == "gear":
		kit = true
		return
	p.pos2 = to
	g.camera.snap(to)
	g._decor.build_around(to)
