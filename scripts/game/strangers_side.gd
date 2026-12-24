class_name StrangersSide
extends RefCounted
## Les inconnus (étape 41) : qui se tient où, ce qu'il propose, le chapitre en cours. Les histoires sont dans
## data/strangers.gd, ce qui s'y passe dans scripts/game/strangers/. Une partie garde les chapitres faits et qui l'on connaît.

const DATA := preload("res://data/strangers.gd")
const TALES := {
	"celestin": preload("res://scripts/game/strangers/celestin.gd"),
	"ines": preload("res://scripts/game/strangers/ines.gd"),
	"firmin": preload("res://scripts/game/strangers/firmin.gd"),
	"vasco": preload("res://scripts/game/strangers/vasco.gd"),
	"olympe": preload("res://scripts/game/strangers/olympe.gd"),
	"seraphin": preload("res://scripts/game/strangers/seraphin.gd"),
}

var g: Node
var p: Player
## Chapitres finis par inconnu, attente avant le suivant (s), ceux qu'on a rencontrés.
var steps := {}
var waits := {}
var met: Array = []
var people := {}
var tale: StrangerTale = null
## Ceux qu'une autre activité emmène (le copilote du rallye) : ils ne sont pas à leur place.
var lent := {}
var _t := 0.0
var _from := Vector2.INF


func _init(game: Node) -> void:
	g = game
	p = game.player


func chapter(id: String) -> int:
	return int(steps.get(id, 0))


func finished(id: String) -> bool:
	return chapter(id) >= (DATA.WHO[id].chapters as Array).size()


## Le chapitre qu'il propose maintenant ; {} : rien (histoire finie, trop tôt, mauvaise heure).
func offer(id: String) -> Dictionary:
	if finished(id) or not TALES.has(id) or tale != null or float(waits.get(id, 0.0)) > 0.0:
		return {}
	var c: Dictionary = DATA.WHO[id].chapters[chapter(id)]
	return c if g.clock.is_open(c.hours) else {}


static func spot(id: String) -> Vector2:
	return Vector2(DATA.WHO[id].at[0], DATA.WHO[id].at[1])


func physics(delta: float) -> void:
	for id: String in waits:
		waits[id] = maxf(0.0, float(waits[id]) - delta)
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_attend()
	for id: String in people:
		if is_instance_valid(people[id]):
			_stand(id, people[id], delta)
	# Les passants contournent celui à qui l'on va parler.
	if g.streets.scene == null:
		g.npcs.stage = Vector2.INF
		for id: String in people:
			if is_instance_valid(people[id]) and people[id].pos2.distance_to(p.pos2) < 14.0:
				g.npcs.stage = people[id].pos2
	if tale:
		_run(delta)


## Chacun est à sa place quand le joueur est dans les parages (jamais posé sous ses yeux).
func _attend() -> void:
	# On vient d'arriver ici d'un coup (partie relue, réveil, trajet en bus) : il y était déjà.
	var landed := _from == Vector2.INF or _from.distance_to(p.pos2) > 40.0
	_from = p.pos2
	for id: String in DATA.WHO:
		if lent.has(id):
			continue
		var w: Dictionary = DATA.WHO[id]
		var at := spot(id)
		var d := at.distance_to(p.pos2)
		if people.has(id) and not is_instance_valid(people[id]):
			people.erase(id)
		var n: Npc = people.get(id)
		if n != null and not n.alive:
			people.erase(id)
			waits[id] = DATA.REST
			n = null
		var busy := tale != null and tale.who == id
		if n == null:
			if d < DATA.NEAR and (busy or g.clock.is_open(w.hours)) and float(waits.get(id, 0.0)) <= DATA.REST - 20.0 and (landed or not ViewFrame.shows(at)):
				n = g.npcs.add_worker(g.world.free_spot(at), {}, w.name)
				n.facing = deg_to_rad(float(w.facing))
				n.set_meta("stranger", id)
				n.set_meta("talk_lines", w.done if finished(id) else w.say)
				people[id] = n
		elif not busy and (d > DATA.FAR or not g.clock.is_open(w.hours) and not ViewFrame.shows(n.pos2)):
			g.npcs.remove(n)
			people.erase(id)
		elif not busy and n.pos2.distance_to(at) > 12.0 and not ViewFrame.shows(n.pos2) and (landed or not ViewFrame.shows(at)):
			# Bousculé ou emmené loin de chez lui : il est rentré entre-temps.
			n.pos2 = g.world.free_spot(at)
			n.glide.snap(n.pos2, n.facing)


func lend(id: String, on: bool) -> void:
	if not on:
		lent.erase(id)
		return
	lent[id] = true
	var n = people.get(id)
	if n and is_instance_valid(n):
		g.npcs.remove(n)
	people.erase(id)


func _stand(id: String, n: Npc, delta: float) -> void:
	if not is_instance_valid(n) or tale and tale.host == n and tale.has_meta("leads"):
		return
	if n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.STARTLED] or n.state == Npc.State.TALK and n.timer <= 0.0:
		n.state = Npc.State.WORK
	if n.state != Npc.State.WORK:
		return
	var home := spot(id)
	n.vel2 = n.vel2.lerp((home - n.pos2).limit_length(1.4) if n.pos2.distance_to(home) > 1.6 else Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	if n.vel2.length() > 0.3:
		n.facing = rotate_toward(n.facing, n.vel2.angle(), 7.0 * delta)
	elif p.pos2.distance_to(n.pos2) < 7.0:
		n.facing = rotate_toward(n.facing, (p.pos2 - n.pos2).angle(), 5.0 * delta)
	else:
		n.facing = rotate_toward(n.facing, deg_to_rad(float(DATA.WHO[id].facing)), 2.0 * delta)
	n.step_move(delta)
	# Il fait signe quand il a quelque chose à demander.
	var d := p.pos2.distance_to(n.pos2)
	n.model.hands().work = "hail" if d > 6.0 and d < 26.0 and not offer(id).is_empty() and fmod(g._time, 7.0) < 2.6 else ""


func start(id: String, at_chapter := -1) -> bool:
	if tale:
		stop()
	if at_chapter >= 0:
		steps[id] = at_chapter
	var s: StrangerTale = TALES[id].new()
	s.side = g.streets
	s.g = g
	s.p = p
	s.who = id
	s.chapter = chapter(id)
	s.id = "%s_%d" % [id, s.chapter + 1]
	s.def = DATA.WHO[id].chapters[s.chapter]
	s.at = spot(id)
	s.host = people.get(id)
	s.engaged = true
	s.rng.randomize()
	g.streets.stop()
	tale = s
	if not s.begin():
		stop()
		return false
	g.hud.recap(String(s.def.title), [s.status()], Color(String(DATA.WHO[id].color)).darkened(0.35), 3.0)
	return true


func _run(delta: float) -> void:
	var s := tale
	s.t += delta
	s.pt += delta
	if s.host == null or not is_instance_valid(s.host):
		s.host = people.get(s.who)
	s.people.assign(s.people.filter(func(n) -> bool: return is_instance_valid(n)))
	for n in s.people:
		s.hold(n)
	if not s.over:
		if not p.alive or g._busted >= 0:
			s.lose("Tu n'étais plus en état de continuer.")
		else:
			s.update(delta)
	if tale == s:
		for n in s.people:
			s.aside(n, delta)
		s.aside(s.host, delta)
	if tale != s or not s.over:
		return
	var good := s.won
	var why := String(s.get_meta("why", ""))
	stop()
	if good:
		_reward(s)
	else:
		waits[s.who] = 20.0
		g.hud.recap("Raté", [String(s.def.title), why], Color("#d4475a"))
		g.sound.play("punch", -12.0)


func _reward(s: StrangerTale) -> void:
	steps[s.who] = s.chapter + 1
	waits[s.who] = DATA.REST
	var n = people.get(s.who)
	if n and is_instance_valid(n):
		n.set_meta("talk_lines", DATA.WHO[s.who].done if finished(s.who) else DATA.WHO[s.who].say)
		n.model.vital().feel("happy")
	var pay: Array = s.def.pay
	var lines := []
	for l: String in (s.def.poor if s.poor and s.def.has("poor") else s.def.outro):
		lines.append({"who": "stranger:" + s.who, "text": l})
	g._say(lines, func(_c: String) -> void:
		var sum := int(pay[0]) / 2 if s.poor else int(pay[0])
		if pay[1]:
			p.money += sum
		else:
			p.dirty += sum
		if n and is_instance_valid(n) and n.pos2.distance_to(p.pos2) < 4.0:
			n.model.hands().begin("give")
			p.model.hands().begin("receive")
		g.sound.play("buy")
		g.hud.recap(String(s.def.title), ["+%d €%s" % [sum, "" if pay[1] else " (argent sale)"], "%s : %d sur %d" % [DATA.WHO[s.who].name, s.chapter + 1, (DATA.WHO[s.who].chapters as Array).size()]], Color("#3e9f62"))
		s.gift()
		g._save())


## Range le chapitre (fini ou abandonné).
func stop() -> void:
	var s := tale
	tale = null
	if s == null:
		return
	s.gone()
	for n in s.people.duplicate():
		if not is_instance_valid(n) or n.has_meta("stranger"):
			continue
		if ViewFrame.shows(n.pos2) and n.alive:
			s.release(n)
		elif n.alive:
			g.npcs.remove(n)
	for v in s.cars:
		if not is_instance_valid(v):
			continue
		v.passenger = {}
		if v == p.vehicle or ViewFrame.shows(v.pos2):
			v.kind = "extra"
		else:
			g._remove_vehicle(v)
	for o in s.things:
		if is_instance_valid(o):
			o.queue_free()


# ————————————————————————— Branché sur le jeu —————————————————————————

func _near() -> String:
	if p.vehicle or not p.alive or p.stun_time > 0.0 or p.acting or p.carrying != "":
		return ""
	for id: String in people:
		if not is_instance_valid(people[id]):
			continue
		var n: Npc = people[id]
		if n.alive and n.state == Npc.State.WORK and n.pos2.distance_to(p.pos2) < 2.3:
			return id
	return ""


func context() -> Array:
	if tale:
		var c := tale.context()
		if not c.is_empty():
			return c
	var id := _near()
	if id == "" or tale and tale.who == id and not tale.context().is_empty():
		return []
	return ["Parler", "Parler à %s" % DATA.WHO[id].name]


func action() -> bool:
	if tale and not tale.context().is_empty():
		tale.action()
		return true
	var id := _near()
	if id == "":
		return false
	talk(id)
	return true


func talk(id: String) -> void:
	var n: Npc = people[id]
	n.turn_to = p.pos2
	if not met.has(id):
		met.append(id)
		g.hud.toast("%s, %s" % [DATA.WHO[id].name, DATA.WHO[id].job], 3.0)
	var c := offer(id)
	if c.is_empty() or g.police.stars > 0 or not g.missions.active.is_empty() or not g.jobs.active.is_empty():
		g.gestures.talk(n)
		if g.police.stars > 0:
			n.say("Tu as la police aux trousses. Repasse au calme.", 3.0, true)
		elif not c.is_empty():
			n.say("Finis d'abord ce que tu as commencé.", 3.0, true)
		elif tale and tale.who == id:
			n.say("Alors, où en es-tu ?", 2.6, true)
		elif not finished(id) and float(waits.get(id, 0.0)) <= 0.0:
			var h: Array = DATA.WHO[id].chapters[chapter(id)].hours
			n.say("Repasse à %d h, j'aurai besoin de toi." % (int(h[0]) % 24), 3.2, true)
		else:
			var all: Array = DATA.WHO[id].done if finished(id) else DATA.WHO[id].say
			n.say(all[randi() % all.size()], 3.4, true)
		return
	g.gestures.talk(n)
	var lines := []
	for l: String in c.intro:
		lines.append({"who": "stranger:" + id, "text": l})
	(lines[-1] as Dictionary).choices = [["D'accord.", "yes"], ["Une autre fois.", "no"]]
	g._say(lines, func(choice: String) -> void:
		if choice == "yes":
			g.sound.play("buy", -14.0)
			start(id))


func strike(from: Vector2, facing: float) -> void:
	if tale:
		tale.strike(from, facing)


func status() -> String:
	return tale.status() if tale and not tale.over else ""


func target() -> Vector2:
	return tale.goal if tale and not tale.over else Vector2.INF


func draw(delta: float) -> void:
	if tale:
		tale.draw(delta)


## Repères de la mini-carte et de la carte : ceux qu'on connaît, ou qu'on approche.
func marks() -> Array:
	var out := []
	for id: String in DATA.WHO:
		if offer(id).is_empty() or not (met.has(id) or spot(id).distance_to(p.pos2) < 230.0):
			continue
		out.append({"pos": people[id].pos2 if people.has(id) and is_instance_valid(people[id]) else spot(id), "color": DATA.WHO[id].color, "name": DATA.WHO[id].name})
	return out


func abandon() -> void:
	if tale:
		tale.lose("Abandonné.")


func reset() -> void:
	if tale:
		var who := tale.who
		stop()
		waits[who] = 20.0


func to_save() -> Dictionary:
	return {"steps": steps.duplicate(), "met": met.duplicate()}


func from_save(d: Dictionary) -> void:
	if tale:
		stop()
	steps = {}
	met = []
	waits = {}
	for id: String in d.get("steps", {}):
		if DATA.WHO.has(id):
			steps[id] = clampi(int(d.steps[id]), 0, (DATA.WHO[id].chapters as Array).size())
	for id in d.get("met", []):
		if DATA.WHO.has(String(id)):
			met.append(String(id))
