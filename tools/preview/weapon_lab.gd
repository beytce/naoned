extends SceneTree
## Les douze armes dans toutes les poses : laquelle traverse quelle partie du corps, et de combien (cm).
## godot --headless --path . -s tools/preview/weapon_lab.gd -- [hero|slung|npc|all] [arme,arme…] [tenue]

const DT := 1.0 / 60.0
const BodyProbe := preload("res://tools/preview/body_probe.gd")
const ALL := ["wrench", "bat", "knife", "pepper", "taser", "smoke", "pistol", "revolver", "smg", "shotgun", "sniper"]

var found := {}
var body: Array
var m: CharacterModel


func _initialize() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var args := OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "all"
	var list: Array = Array(args[1].split(",")) if args.size() > 1 and args[1] != "" else ALL
	var look: Dictionary = Player.LOOK.duplicate()
	if args.size() > 2 and args[2] != "":
		look.merge(JSON.parse_string(args[2]), true)
	seed(7)
	if what in ["hero", "all"]:
		for id: String in list:
			hero(look, id)
	if what in ["slung", "all"]:
		for id: String in list:
			slung(look, id)
	if what in ["npc", "all"]:
		for id: String in list:
			npc(id)
	var rows := []
	for k: String in found:
		rows.append([found[k], k])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows:
		print("%5.1f cm  %s" % [r[0], r[1]])
	print(rows.size(), " cas")
	quit()


func make(look: Dictionary, supple := true) -> void:
	if m:
		m.free()
	m = CharacterModel.new(look)
	m.supple = supple
	root.add_child(m)
	if supple:
		m.vital().calm = false
	run(20)
	body = BodyProbe.parts(m)


func run(frames: int, speed := 0.0) -> void:
	for i in frames:
		m.animate(speed, DT)


func check(id: String, what: String, held := true) -> void:
	var node := m._held
	if not held:
		node = null
		for p: String in m.gestures()._slots:
			if m.gestures()._slot_ids[p] == id:
				node = m.gestures()._slots[p]
	elif m.weapon != id:
		return
	if node == null or not node.is_visible_in_tree():
		return
	var c: Dictionary = BodyProbe.crossing(m, body, node, id, held)
	for part: String in c:
		var key := "%s%s | %s | %s" % [id, "" if held else " (rangée)", what, part]
		found[key] = maxf(found.get(key, 0.0), c[part])


func scene(id: String, what: String, frames: int, each: Callable, held := true, every := 2) -> void:
	for i in frames:
		each.call(i, float(i) / maxf(1.0, frames - 1))
		if i % every == 0:
			check(id, what, held)


func hero(look: Dictionary, id: String) -> void:
	make(look)
	var a := m.gestures()
	var life := m.vital()
	var gun: bool = id in CharacterModel.GUNS
	a.set_owned(["fists", id])
	scene(id, "sortir", 40, func(_i: int, _u: float) -> void:
		m.set_weapon(id)
		run(1), true, 1)
	scene(id, "au repos", 480, func(_i: int, _u: float) -> void: run(1), true, 12)
	for act: String in ["look", "neck"]:
		for side: float in [-1.0, 1.0]:
			life.begin(act)
			life._act_dir = side
			life.calm = true
			life._still = 3.0
			scene(id, "attente " + act, 110, func(_i: int, _u: float) -> void: run(1), true, 6)
	life.calm = false
	run(20)
	for deg: float in [-60.0, 60.0]:
		life.look_at = m.to_global(Vector3(cos(deg_to_rad(deg)), 1.0, sin(deg_to_rad(deg))) * 3.0)
		scene(id, "regarde de côté", 40, func(_i: int, _u: float) -> void: run(1), true, 8)
	life.look_at = Vector3.INF
	scene(id, "marche", 60, func(_i: int, _u: float) -> void: run(1, 6.4))
	scene(id, "court", 60, func(_i: int, _u: float) -> void: run(1, 9.4))
	run(30)
	for k in 4:
		a.say(k)
		scene(id, "parle", 40, func(_i: int, _u: float) -> void: run(1), true, 4)
	if gun:
		a.aiming = true
		scene(id, "vise", 40, func(_i: int, _u: float) -> void: run(1))
		scene(id, "vise en marchant", 60, func(_i: int, _u: float) -> void: run(1, 5.0))
		a.kick(id)
		scene(id, "tire", 30, func(_i: int, _u: float) -> void: run(1))
		life.look_at = m.to_global(Vector3(1.0, 1.0, 2.0) * 3.0)
		scene(id, "vise, regarde à droite", 30, func(_i: int, _u: float) -> void: run(1))
		life.look_at = Vector3.INF
		a.aiming = false
		run(30)
		scene(id, "tire au jugé", 50, func(i: int, _u: float) -> void:
			if i == 0:
				m.attack("gun")
			run(1))
		scene(id, "recharge", 90, func(_i: int, u: float) -> void:
			a.reload = u
			run(1))
		scene(id, "recharge en marchant", 90, func(_i: int, u: float) -> void:
			a.reload = u
			run(1, 6.0))
		a.reload = -1.0
	else:
		for speed: float in [0.0, 6.0]:
			for away: float in [INF, 1.0]:
				m.attack("melee", false, away)
				scene(id, "frappe" if speed == 0.0 else "frappe en marchant", 48, func(_i: int, _u: float) -> void: run(1, speed), true, 1)
				m.attack("melee", false, away)
				for q in 14:
					run(1, speed)
				m.attack("melee", true, away)
				scene(id, "frappe à la suite", 48, func(_i: int, _u: float) -> void: run(1, speed), true, 1)
	run(30)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		life.hit(d, 0.6)
		scene(id, "encaisse", 36, func(_i: int, _u: float) -> void: run(1))
	life.wounded = 1.0
	run(60)
	scene(id, "blessé", 200, func(_i: int, _u: float) -> void: run(1), true, 8)
	scene(id, "blessé, marche", 60, func(_i: int, _u: float) -> void: run(1, 6.4))
	life.wounded = 0.0
	run(60)
	scene(id, "s'accroupit", 80, func(_i: int, u: float) -> void:
		m.crouch = minf(1.0, u * 3.0)
		run(1))
	if gun:
		a.aiming = true
		scene(id, "accroupi, vise", 50, func(_i: int, _u: float) -> void: run(1))
		a.aiming = false
	m.crouch = 0.0
	run(40)
	m.airborne = true
	scene(id, "saute", 40, func(_i: int, u: float) -> void:
		m.rise = lerpf(6.0, -6.0, u)
		run(1, 5.0))
	m.airborne = false
	scene(id, "retombe", 20, func(_i: int, _u: float) -> void: run(1))
	scene(id, "roulade", 30, func(_i: int, u: float) -> void:
		m.roll = u if u < 1.0 else 0.0
		run(1, 8.0), true, 1)
	run(30)
	scene(id, "tombe", 120, func(i: int, _u: float) -> void:
		m.animate(0.0, DT, life.floor_step(DT, i < 70, maxf(0.0, (70 - i) * DT), false)))
	run(60)
	scene(id, "ranger", 40, func(_i: int, _u: float) -> void:
		m.set_weapon("fists")
		run(1), true, 1)


func slung(look: Dictionary, id: String) -> void:
	make(look)
	var a := m.gestures()
	var life := m.vital()
	a.set_owned(["fists", id])
	if FigureActs.place_of(id) == "":
		return
	m.set_weapon("fists")
	run(20)
	scene(id, "au repos", 480, func(_i: int, _u: float) -> void: run(1), false, 12)
	for act: String in FigureLife.DATA.IDLE:
		life.calm = true
		life._still = 3.0
		life.begin(act)
		scene(id, "attente " + act, 120, func(_i: int, _u: float) -> void: run(1), false, 6)
	life.calm = false
	run(20)
	scene(id, "marche", 60, func(_i: int, _u: float) -> void: run(1, 6.4), false)
	scene(id, "court", 60, func(_i: int, _u: float) -> void: run(1, 9.4), false)
	run(30)
	for heavy: bool in [false, false, true]:
		m.attack("melee", heavy)
		scene(id, "coup de poing", 34, func(_i: int, _u: float) -> void: run(1), false)
	run(30)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		life.hit(d, 0.6)
		scene(id, "encaisse", 36, func(_i: int, _u: float) -> void: run(1), false)
	life.wounded = 1.0
	run(60)
	scene(id, "blessé", 100, func(_i: int, _u: float) -> void: run(1), false, 8)
	scene(id, "blessé, marche", 60, func(_i: int, _u: float) -> void: run(1, 6.4), false)
	life.wounded = 0.0
	run(60)
	scene(id, "s'accroupit", 80, func(_i: int, u: float) -> void:
		m.crouch = minf(1.0, u * 3.0)
		run(1), false)
	m.crouch = 0.0
	run(40)
	m.airborne = true
	scene(id, "saute", 40, func(_i: int, u: float) -> void:
		m.rise = lerpf(6.0, -6.0, u)
		run(1, 5.0), false)
	m.airborne = false
	scene(id, "roulade", 30, func(_i: int, u: float) -> void:
		m.roll = u if u < 1.0 else 0.0
		run(1, 8.0), false, 1)
	run(30)
	m.set_weapon("pistol")
	run(40)
	a.aiming = true
	scene(id, "vise au pistolet", 40, func(_i: int, _u: float) -> void: run(1), false)
	a.aiming = false


## Ceux qui tiennent cette arme dans la ville (data/rules.gd).
const HOLDERS := {"pistol": ["police", "melon", "lapins"], "taser": ["police", "vigiles"], "bat": ["lapins"], "knife": ["lapins", "melon"]}


func gang(id: String) -> Dictionary:
	for zone: String in ["quais", "biscuit", "pralines"]:
		for g: Dictionary in load("res://data/zones/%s.gd" % zone).ZONE.get("gangs", []):
			if g.id == id:
				return g.look
	return {}


func npc(id: String) -> void:
	for who: String in HOLDERS.get(id, []):
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var look: Dictionary = Npc.LOOKS.officer(3, NpcManager.POLICE_LOOK) if who == "police" else Npc.LOOKS.member(r, gang(who))
		make(look, false)
		m.set_weapon(id)
		scene(id, who + " au repos", 120, func(_i: int, _u: float) -> void: run(1), true, 12)
		scene(id, who + " marche", 70, func(_i: int, _u: float) -> void: run(1, 1.6))
		scene(id, who + " court", 70, func(_i: int, _u: float) -> void: run(1, 6.0))
		if id in CharacterModel.GUNS:
			scene(id, who + " vise", 40, func(i: int, _u: float) -> void:
				if i == 0:
					m.attack("gun")
				run(1))
		else:
			scene(id, who + " frappe", 40, func(i: int, _u: float) -> void:
				if i == 0:
					m.attack("melee")
				run(1), true, 1)
