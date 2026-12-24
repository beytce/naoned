class_name RaceSide
extends RefCounted
## Courses de rue, rallye et duels au feu rouge (étape 41, lot B), côté joueur : où l'on s'inscrit, ce que cela coûte et
## rapporte, le palmarès. La course elle-même est dans scripts/game/race/race_run.gd, les réglages dans data/races.gd.

const DATA := preload("res://data/races.gd")
const CARS := preload("res://data/vehicles.gd")
const NEAR := 85.0
const FAR := 120.0
## Au bureau des inscriptions : à pied, puis en voiture (m).
const REACH := 2.6
const REACH_CAR := 7.5
const LOAN := 40
## La voiture prêtée : [bouton, phrase, nom, couleur].
const LEND := ["Courir dans la voiture de Zaza", "Une berline fatiguée mais volontaire. Elle la veut en retour.", "la voiture de Zaza", "#e9b45a"]

var g: Node
var p: Player
var host := RaceHost.new()
var run: RaceRun = null
## id → [place, meilleur temps, meilleur tour, victoires].
var best := {}
## Rallye : [meilleure place, meilleur temps] ; duels : [gagnés, perdus].
var rally := [0, 0.0]
var duels := [0, 0]
## Lignes de départ : id → {at, dir, right, half, desk, length}.
var lines := {}
var _todo: Array = []
var _open_desk := {}
var _race_id := ""
var _loan: Vehicle = null
## Écran noir : ce qu'il faut faire au milieu.
var _cut_do := Callable()
var _cut_t := -1.0
## Ce qui reste d'une course tant qu'on le voit, et les adversaires qui rentrent chez eux.
var _left: Array[Dictionary] = []
var _going: Array[Dictionary] = []
var _sweep := 0.0
var tour := {}
var duel: RaceDuel
var panel := RacePanel.new()
var _from := Vector2.INF
var _called := false
var _after := -1.0
## Ce que font les mains du héros, à la remise des prix (lu par HandWork).
var pose := ""
var _after_do := Callable()


func _init(game: Node) -> void:
	g = game
	p = game.player
	host.side = game.streets
	host.g = game
	host.p = game.player
	host.id = "race"
	host.rng.randomize()
	duel = RaceDuel.new(self)
	_todo = DATA.ORDER.duplicate()


func podiums() -> int:
	return best.values().filter(func(b: Array) -> bool: return int(b[0]) <= 3).size()


func busy() -> bool:
	return run != null or _cut_t >= 0.0 or not tour.is_empty()


## Le joueur a les mains prises (écran noir, grille) : ni marche ni action.
func holding() -> bool:
	return _cut_t >= 0.0


func open(id: String) -> bool:
	return g.clock.is_open(DATA.RACES[id].hours) and podiums() >= int(DATA.RACES[id].get("needs", 0))


# ————————————————————————— Lignes de départ et bureaux —————————————————————————

func _prepare() -> void:
	if _todo.is_empty():
		return
	var id: String = _todo.pop_front()
	var r: Dictionary = DATA.RACES[id]
	var path := RacePath.build(g.world, r.via, true, false, [], Vector2(r.line[0], r.line[1]) if r.has("line") else Vector2.INF)
	if path == null:
		push_warning("Course sans parcours : " + id)
		return
	var l := {"at": path.at(0), "dir": path.way(0), "right": path.right(0), "half": path.half_at(0), "length": path.length(), "desk": Vector2.INF}
	if r.has("desk"):
		l.desk = Vector2(r.desk[0], r.desk[1])
		l.face = deg_to_rad(float(r.desk[2]))
		lines[id] = l
		return
	# Le bureau : au bord de la route, près de la ligne, à la place la plus dégagée vue du sud.
	var top := -INF
	for s: float in [1.0, -1.0]:
		for k in range(-14, 15):
			var out: Vector2 = path.right(k) * s
			var q: Vector2 = path.at(k) + out * (path.half_at(k) + 1.8)
			var score := desk_score(g.world, q, out) - absf(k) * 0.12
			if score > top:
				top = score
				l.desk = q
				l.face = (-out).angle()
	if l.desk == Vector2.INF:
		l.desk = path.at(-2) + path.right(-2) * (path.half_at(-2) + 1.4)
		l.face = (-path.right(-2)).angle()
	lines[id] = l


## Une bonne place pour une table : du vide autour, rien devant du côté de la caméra (sud), ni store, ni parasol, ni réverbère.
static func desk_score(w: ZoneWorld, q: Vector2, out: Vector2) -> float:
	if w.is_sea(q) or w.blocked(q, 0.8) or w.blocked(q + out * 0.8, 0.45) or w.blocked(q - out * 1.2, 0.45) or w.blocked(q + out.orthogonal() * 1.5, 0.35):
		return -100.0
	var score := 1.5 if out.y < -0.5 else 0.0
	for d: float in [2.0, 3.0, 4.0, 5.0]:
		score += 0.0 if w.blocked(q + out * d, 0.4) else 0.7
	for d: float in [1.6, 2.6, 4.0, 5.5]:
		score -= 1.6 if w.blocked(q + Vector2(0, d), 0.4) else 0.0
	for it: Dictionary in w.zone.props:
		var to := Vector2(it.x, it.y) - q
		if absf(to.x) < 2.6 and to.y > -1.4 and to.y < 4.2:
			score -= 1.4
	# Pas devant une porte ; et une course clandestine ne se donne pas rendez-vous sous les fenêtres du commissariat.
	for it: Dictionary in w.interiors:
		var d := q.distance_to(it.door_outside)
		if d < 7.0:
			score -= 7.0 - d
		if String(it.def.get("id", "")) == "commissariat" and d < 45.0:
			score -= 6.0
	return score


func _rally_desk() -> Dictionary:
	return {"desk": Vector2(DATA.DESK.vasco_desk[0], DATA.DESK.vasco_desk[1]), "face": PI / 2.0}


func rally_open() -> bool:
	return g.strangers.finished("vasco") and g.clock.is_open(DATA.RALLY.hours)


## La table, le drapeau et l'organisatrice sont là quand on approche (jamais posés sous ses yeux).
func _attend() -> void:
	var landed := _from == Vector2.INF or _from.distance_to(p.pos2) > 40.0
	_from = p.pos2
	var want := ""
	for id: String in lines:
		if open(id) and (lines[id].desk as Vector2).distance_to(p.pos2) < (FAR if _open_desk.get("id", "") == id else NEAR):
			if want == "" or (lines[id].desk as Vector2).distance_to(p.pos2) < (lines[want].desk as Vector2).distance_to(p.pos2):
				want = id
	if rally_open() and (_rally_desk().desk as Vector2).distance_to(p.pos2) < NEAR:
		want = "rally"
	if busy() and _open_desk.get("id", "") != "":
		return
	if _open_desk.get("id", "") == want:
		return
	if not _open_desk.is_empty():
		var there: bool = ViewFrame.shows(_open_desk.at)
		if there and want == "" and not landed:
			return
		_close_desk()
	if want == "":
		return
	var l: Dictionary = _rally_desk() if want == "rally" else lines[want]
	if ViewFrame.shows(l.desk) and not landed:
		return
	_set_desk(want, l.desk, l.face)


func _set_desk(id: String, at: Vector2, face: float) -> void:
	var who: Dictionary = DATA.CLERK if id == "rally" else (DATA.CHIEF if DATA.RACES[id].has("clerk") else DATA.STARTER)
	var f := Vector2.from_angle(face)
	var n := host.actor(at - f * 0.75, {}, who.name, face)
	n.set_meta("talk_lines", who.say)
	host.people.erase(n)
	_open_desk = {"id": id, "at": at, "face": face, "npc": n, "things": []}
	for e: Array in [["rc_stand_0", at, face, {"cloth": Color("#e4483a") if id != "rally" else Color("#2f6f8f")}], ["rc_totem_0", at - f * 0.5 + f.orthogonal() * 1.5, face, {"paint": Color("#e9b45a")}]]:
		if e[0] == "rc_totem_0" and g.world.blocked(e[1], 0.3):
			continue
		var m := MeshInstance3D.new()
		m.mesh = g.streets.mesh(e[0], e[3])
		m.material_override = g._decor.decor_material()
		g.add_child(m)
		m.position = Vector3(e[1].x, g._ground_at(e[1]), e[1].y)
		m.rotation.y = -float(e[2])
		_open_desk.things.append(m)


func _close_desk() -> void:
	for o in _open_desk.get("things", []):
		if is_instance_valid(o):
			o.queue_free()
	var n = _open_desk.get("npc")
	if n and is_instance_valid(n) and n.alive:
		g.npcs.remove(n)
	_open_desk = {}


## L'organisatrice : derrière sa table, elle fait signe à qui passe ; pendant la course, elle a un drapeau en main.
func _stand(delta: float) -> void:
	var n = _open_desk.get("npc")
	if n == null or not is_instance_valid(n) or not n.alive:
		return
	host.hold(n)
	if not host.calm(n) or run != null and run.starter == n:
		return
	var home: Vector2 = _open_desk.at - Vector2.from_angle(_open_desk.face) * 0.75
	if n.pos2.distance_to(home) > 0.6:
		host.step(n, home, 1.6, delta, 0.3)
	else:
		host.still(n, delta)
		var d := p.pos2.distance_to(n.pos2)
		if d < 12.0:
			host.face(n, p.pos2, delta, 4.0)
		else:
			n.facing = rotate_toward(n.facing, _open_desk.face, 2.0 * delta)
		n.model.hands().work = "hail" if d > 6.0 and d < 28.0 and not busy() and fmod(g._time, 8.0) < 2.4 else ""


# ————————————————————————— S'inscrire —————————————————————————

## La voiture avec laquelle on courrait : celle qu'on conduit, sinon une à soi (ou empruntée) garée tout près.
func ride() -> Vehicle:
	var ok := func(v: Vehicle) -> bool:
		return CarPhysics.fits(v) and not v.wrecked and not v.burning and not v.overturned and v.style != "bus" and not v.has_meta("loan")
	if p.driven:
		return p.driven if ok.call(p.driven) else null
	var out: Vehicle = null
	for v: Vehicle in g.vehicles:
		if v.kind in ["extra", "own", "home", "start"] and v.driver.is_empty() and ok.call(v) and v.pos2.distance_to(p.pos2) < 30.0 and (out == null or v.pos2.distance_to(p.pos2) < out.pos2.distance_to(p.pos2)):
			out = v
	return out


func _at_desk() -> bool:
	if _open_desk.is_empty() or busy() or not p.alive or p.riding or p.carrying != "" or p.stun_time > 0.0:
		return false
	var n: Npc = _open_desk.npc
	if not is_instance_valid(n) or not host.calm(n):
		return false
	var d := (_open_desk.at as Vector2).distance_to(p.pos2)
	return d < REACH if p.vehicle == null else d < REACH_CAR and p.driven != null and absf(p.driven.speed) < 3.0


func context() -> Array:
	if run != null:
		return ["En piste", "Se remettre en piste"] if run.lost() else []
	if duel.asks():
		return []
	if _at_desk():
		return ["S'inscrire", DATA.RALLY.name if _open_desk.id == "rally" else "Course : %s" % DATA.RACES[_open_desk.id].name]
	return []


## Vrai : le bouton est à nous (même s'il ne fait rien : on ne descend pas de voiture en pleine course).
func action() -> bool:
	if run != null:
		if run.lost():
			run.put_back()
			g.sound.play("door_swing", -12.0)
			return true
		return p.vehicle == run.car and (absf(run.car.speed) > 1.0 or run.phase in ["grid", "count"])
	if holding():
		return true
	if not _at_desk():
		return false
	if g.police.stars > 0:
		_open_desk.npc.say("Avec la police aux trousses ? C'est une maison sérieuse, ici." if _honest(_open_desk.id) else "Pas avec les gyrophares au cul. Sème-les d'abord.", 3.0, true)
		return true
	if not g.jobs.active.is_empty() or not g.missions.active.is_empty() or g.strangers.tale != null:
		_open_desk.npc.say("Tu as déjà quelque chose sur le feu.", 3.0, true)
		return true
	g.money_side._open(_page.bind(String(_open_desk.id)))
	return true


static func clock_text(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)] if s < 6000.0 else "—"


static func stars_text(n: int) -> String:
	return "●".repeat(n) + "○".repeat(4 - n)


func prize(id: String, place: int) -> int:
	if place > 3:
		return 0
	var won := int((best.get(id, [9, 0.0, 0.0, 0]) as Array)[3])
	return int(round(float(DATA.RACES[id].prize[place - 1]) * maxf(0.4, 1.0 - 0.2 * won) / 10.0) * 10.0)


## Une course en plein jour, avec licence et primes déclarées.
static func _honest(id: String) -> bool:
	return DATA.RACES.get(id, {}).get("clean", false)


func _page(id: String) -> Dictionary:
	var mine := ride()
	var rows := []
	var page := {"money": g.money_side.purse_text(), "rows": rows}
	var fee: int
	if id == "rally":
		var r: Dictionary = DATA.RALLY
		fee = r.fee
		page.title = r.name
		page.sub = "« Trois spéciales contre la montre. Vasco lit les notes, tu conduis. Une balise renversée : deux secondes. »"
		rows.append({"k": "note", "text": "À battre : " + ", ".join((r.crews as Array).map(func(c: Array) -> String: return c[0]))})
		rows.append({"k": "note", "text": "Primes : %d €, %d €, %d € (argent propre)" % r.prize})
		if int(rally[0]) > 0:
			rows.append({"k": "note", "text": "Ton meilleur rallye : %s, en %s" % [_rank_word(int(rally[0])), clock_text(float(rally[1]))]})
		rows.append({"k": "btn", "key": "go", "text": "Prendre le départ", "sub": "La Garrigue de Vasco est prête, le plein est fait.", "right": "%d €" % fee, "off": not p.can_pay(fee), "why": "Il te manque de l'argent pour l'engagement.",
			"run": _sign.bind(id, false)})
		page.car = ["garrigue", "#c4a24a"]
		return page
	var d: Dictionary = DATA.RACES[id]
	var l: Dictionary = lines[id]
	fee = d.fee
	page.title = d.name
	page.sub = "« %s »" % d.tag
	rows.append({"k": "note", "text": "%s · %s de %s m · difficulté %s" % [d.area, "un tour" if d.laps == 1 else "%d tours" % d.laps, _thousands(int(round(float(l.length) / 10.0) * 10.0)), stars_text(d.level)]})
	rows.append({"k": "note", "text": "Contre " + ", ".join((d.rivals as Array).map(func(o: String) -> String: return DATA.RIVALS[o].name))})
	rows.append({"k": "note", "text": "Gains : %d €, %d €, %d € (argent %s)%s" % [prize(id, 1), prize(id, 2), prize(id, 3), "propre" if _honest(id) else "sale", " · la police s'en mêle souvent" if d.cops > 0 else ""]})
	if best.has(id):
		rows.append({"k": "note", "text": "Ton record : %s, tour en %s" % [_rank_word(int(best[id][0])), clock_text(float(best[id][2]))]})
	if mine:
		rows.append({"k": "btn", "key": "go", "text": "Courir avec " + mine.label, "sub": "État : %d %%" % int(mine.health), "right": "%d €" % fee, "off": not p.can_pay(fee) or mine.health < 25.0,
			"why": "Elle ne tiendra pas un tour." if mine.health < 25.0 else "Il te manque de l'argent pour la mise.", "run": _sign.bind(id, false), "car": [mine.style, "#" + mine.color.to_html(false)]})
	var lend: Array = d.get("loan", LEND)
	rows.append({"k": "btn", "key": "loan", "text": lend[0], "sub": lend[1], "right": "%d €" % (fee + LOAN), "off": not p.can_pay(fee + LOAN), "why": "Il te manque de l'argent.",
		"run": _sign.bind(id, true), "car": ["berline", lend[3]]})
	if d.has("clerk"):
		rows.append_array(g.places.track.notes())
	page.car = [mine.style, "#" + mine.color.to_html(false)] if mine else ["berline", lend[3]]
	return page


static func _thousands(n: int) -> String:
	return str(n) if n < 1000 else "%d %03d" % [n / 1000, n % 1000]


static func _rank_word(n: int) -> String:
	return "—" if n < 1 else ("1er" if n == 1 else "%de" % n)


func _sign(id: String, loan: bool) -> void:
	var fee: int = DATA.RALLY.fee if id == "rally" else int(DATA.RACES[id].fee) + (LOAN if loan else 0)
	if not p.can_pay(fee):
		return
	var mine := ride()
	p.pay(fee)
	g.sound.play("buy")
	g.money_side.close()
	g.streets.stop()
	if id == "rally":
		tour = {"stage": 0, "times": []}
		_cut(_stage)
	else:
		_cut(_line_up.bind(id, null if loan else mine))


## Écran noir court : ce qui se met en place ne se voit pas.
func _cut(what: Callable) -> void:
	_cut_do = what
	_cut_t = 0.0
	g.hud.set_prompt("", "")
	g.hud.blackout(true, 3.6)


# ————————————————————————— Courses de rue —————————————————————————

func _board(v: Vehicle) -> void:
	if p.vehicle and p.vehicle != v:
		g._exit_vehicle()
	if p.vehicle != v:
		g._enter(v, false)


func _line_up(id: String, v: Vehicle) -> void:
	var d: Dictionary = DATA.RACES[id]
	var l: Dictionary = lines[id]
	if v == null or not is_instance_valid(v):
		var lend: Array = d.get("loan", LEND)
		v = g.streets.car("berline", lend[3], l.at, (l.dir as Vector2).angle(), lend[2])
		v.kind = "extra"
		v.set_meta("loan", true)
		_loan = v
	_board(v)
	_race_id = id
	_called = false
	run = _new_run({"via": d.via, "loop": true, "laps": d.laps, "rivals": d.rivals, "level": d.level, "crowd": 0 if d.get("bare", false) else 14, "title": d.name, "line": d.line,
		"bare": d.get("bare", false), "arch": not d.get("bare", false)})
	if d.has("clerk"):
		g.places.track.enter()
		g.places.track.make_way()
		g.places.track.fill_up()
	run.on_end = _finished
	if not run.setup(v):
		run = null
		return
	_flag_bearer()


func _new_run(def: Dictionary) -> RaceRun:
	host.at = p.pos2
	var r := RaceRun.new()
	r.g = g
	r.p = p
	r.host = host
	r.def = def
	return r


## La starteuse vient se mettre au bord de la ligne, le drapeau levé.
func _flag_bearer() -> void:
	var n = _open_desk.get("npc")
	if n == null or not is_instance_valid(n):
		return
	var k := run.path.line + 3
	for s: float in [-1.0, 1.0]:
		var q := run.path.at(k) + run.path.right(k) * s * (run.path.half_at(k) + 0.25)
		if not g.world.blocked(q, 0.35) and not g.world.is_sea(q):
			n.pos2 = q
			n.facing = (run.path.at(run.path.line - 5) - q).angle()
			break
	StreetScene.hold_in(n.model, "m_flag_0", Color("#e4483a"))
	run.starter = n


func _finished(r: Dictionary) -> void:
	var id := _race_id
	var d: Dictionary = DATA.RACES[id]
	if r.get("out", false):
		g.hud.recap("Course perdue", [d.name, String(r.why)], Color("#d4475a"))
		_close(false)
		return
	var place := int(r.place)
	var was: Array = best.get(id, [9, INF, INF, 0])
	var gain := prize(id, place)
	var record: bool = float(r.time) < float(was[1]) and was[1] < INF
	var lap: bool = float(r.best_lap) < float(was[2]) and was[2] < INF
	best[id] = [mini(place, int(was[0])), minf(float(r.time), float(was[1])), minf(float(r.best_lap), float(was[2])), int(was[3]) + (1 if place == 1 else 0)]
	var lines_ := ["%s, sur %d" % [["", "Premier", "Deuxième", "Troisième", "Quatrième", "Cinquième", "Sixième"][place], run.rivals.size() + 1],
		"Temps : %s%s" % [clock_text(r.time), " (record !)" if record else ""], "Meilleur tour : %s%s" % [clock_text(r.best_lap), " (record !)" if lap else ""]]
	if gain > 0 and _honest(id):
		lines_.append("+%d € (argent propre)" % gain)
		p.money += gain
		g.sound.play("buy")
	elif gain > 0:
		lines_.append("+%d € (argent sale)" % gain)
		p.dirty += gain
		g.sound.play("buy")
	if int(was[0]) > 3 and place <= 3 and podiums() == int(DATA.RACES.nationale.needs):
		lines_.append("On parle de toi : la Nationale t'attend.")
	g.hud.recap(d.name, lines_, Color("#3e9f62") if place <= 3 else Color("#6a5f7a"), 6.0)
	if place == 1:
		g.sound.play("crowd_cheer", -6.0)
	_chatter(place)
	_close(true)
	g._save()


## Chacun y va de son mot, à l'arrivée.
func _chatter(place: int) -> void:
	for r in run.rivals:
		if is_instance_valid(r.v) and r.done < INF and r.v.pos2.distance_to(p.pos2) < 28.0:
			var spec: Dictionary = DATA.RIVALS[r.id]
			r.v.say(spec.lose if place == 1 else spec.win, 3.4)
			return


## Démonte la course. Les adversaires repartent en roulant, le public redevient des passants.
func _close(done: bool) -> void:
	var r := run
	run = null
	if r == null:
		return
	for e in r.rivals:
		if is_instance_valid(e.v):
			var pilot := r.path.pilot()
			pilot.k = (e.pilot as RoutePilot).k
			pilot.cruise = 8.5
			pilot.nerve = 4.0
			pilot.aside = 1.3
			_going.append({"v": e.v, "pilot": pilot, "wait": g.streets.rng.randf_range(3.0, 9.0) if done else 0.5})
	r.close(func(e: Dictionary) -> void: _left.append(e))
	if r.starter and is_instance_valid(r.starter):
		var n := r.starter
		_after = 7.0 if done else 0.1
		_after_do = func() -> void:
			if is_instance_valid(n):
				n.model.hands().work = ""
				StreetScene.hold_in(n.model, "")
	for n in host.people.duplicate():
		if is_instance_valid(n):
			host.release(n)
	host.people.clear()
	host.cars.clear()


# ————————————————————————— Le rallye —————————————————————————

func _stage() -> void:
	var s: Dictionary = DATA.RALLY.stages[tour.stage]
	var v = tour.get("car")
	if v == null or not is_instance_valid(v) or v.wrecked:
		v = g.streets.car("garrigue", "#c4a24a", p.pos2, 0.0, "la Garrigue du rallye")
		v.kind = "extra"
		v.set_meta("loan", true)
		v.set_tune(StrangersSide.TALES.vasco.TUNE.duplicate())
		tour.car = v
	_board(v)
	g.strangers.lend("vasco", true)
	v.passenger = (Npc.LOOKS.NAMED.Vasco as Dictionary).duplicate(true)
	v.health = maxf(v.health, 60.0)
	run = _new_run({"via": s.via, "loop": false, "tracks": true, "cones": true, "solo": true, "rivals": [], "crowd": 8, "title": "Spéciale %d : %s" % [int(tour.stage) + 1, s.name], "notes": true})
	run.on_end = _stage_done
	if not run.setup(v):
		run = null
		tour = {}
		return
	_arch_end()


## Une seconde arche au bout de la spéciale.
func _arch_end() -> void:
	var keep := run.arch
	run._raise_arch(run.path.size() - 3, "ARRIVÉE")
	_left.append({"node": run.arch, "at": run.arch.get_meta("at"), "keep": true})
	run.arch = keep


## Temps cumulés des autres équipages après n spéciales.
static func crews(n: int) -> Array:
	var out := []
	for c: Array in DATA.RALLY.crews:
		var sum := 0.0
		for i in n:
			sum += float(DATA.RALLY.stages[i].par) * float(c[1]) * (1.0 + 0.018 * sin(float(hash(String(c[0]) + str(i)) % 100)))
		out.append([c[0], sum])
	return out


func _stage_done(r: Dictionary) -> void:
	if r.get("out", false):
		g.hud.recap("Rallye terminé", [String(r.why)], Color("#d4475a"))
		_end_tour()
		return
	(tour.times as Array).append(float(r.time))
	var n := int(tour.stage) + 1
	var mine: float = (tour.times as Array).reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var table := crews(n)
	table.append(["Toi / Vasco", mine])
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var rank := 0
	for i in table.size():
		if table[i][0] == "Toi / Vasco":
			rank = i + 1
	var text := []
	for i in table.size():
		if i < 3 or i + 1 == rank:
			text.append("%s  %s  %s" % [_rank_word(i + 1), table[i][0], clock_text(table[i][1])])
	if float(r.faults) > 0.0:
		text.append("Pénalités : +%d s" % int(r.faults))
	if n < (DATA.RALLY.stages as Array).size():
		g.hud.recap("%s : %s" % [DATA.RALLY.stages[tour.stage].name, clock_text(r.time)], text, Color("#2f6f8f"), 5.5)
		tour.stage = n
		_close(true)
		_after = 5.0
		_after_do = _cut.bind(_stage)
		return
	var gain: int = DATA.RALLY.prize[rank - 1] if rank <= 3 else 0
	var record: bool = float(rally[1]) <= 0.0 or mine < float(rally[1])
	rally = [mini(rank, int(rally[0])) if int(rally[0]) > 0 else rank, mine if record else rally[1]]
	if gain > 0:
		text.append("+%d €" % gain)
	_close(true)
	tour.gain = gain
	tour.rank = rank
	g.hud.recap("Rallye : %s" % _rank_word(rank), text, Color("#3e9f62") if rank <= 3 else Color("#6a5f7a"), 8.0)
	_after = 5.5
	_after_do = _cut.bind(_podium)


## Retour chez Vasco, devant la table du commissaire : la coupe, ou une tape sur l'épaule.
func _podium() -> void:
	var gain := int(tour.get("gain", 0))
	var rank := int(tour.get("rank", 9))
	_end_tour()
	g._exit_vehicle()
	var l := _rally_desk()
	var f := Vector2.from_angle(l.face)
	if _open_desk.get("id", "") != "rally":
		if not _open_desk.is_empty():
			_close_desk()
		_set_desk("rally", l.desk, l.face)
	# (À côté de la table, tous deux face à nous : personne ne cache personne.)
	p.pos2 = (l.desk as Vector2) + f * 1.3
	for side: float in [1.45, -1.45]:
		if not g.world.blocked(p.pos2 + f.orthogonal() * side, 0.35):
			p.pos2 += f.orthogonal() * side
			break
	p.facing = PI / 2.0
	g.hud.hide_recap()
	p.vel2 = Vector2.ZERO
	if gain > 0:
		p.money += gain
		g.sound.play("race_win", -3.0)
		var clerk: Npc = _open_desk.npc
		clerk.model.hands().work = "clap"
		_after = 3.4
		pose = "trophy"
		StreetScene.hold_in(p.model, "m_cup_0")
		# Dans la main du côté libre, loin de la table : elle se détache sur l'herbe.
		p.model.hold_prop("m_cup_0", false)
		p.model.prop_left = p.pos2.x > (l.desk as Vector2).x
		p.model.hold_prop("m_cup_0", true)
		g.effects.confetti(p.pos2, g._ground_at(p.pos2), 2.0)
		_after_do = func() -> void:
			pose = ""
			StreetScene.hold_in(p.model, "")
			if is_instance_valid(clerk):
				clerk.model.hands().work = ""
	_open_desk.npc.say(["", "Premier ! Vasco pleure. Il dit que c'est la poussière.", "Deuxième. Revenez, la première marche est juste au-dessus.", "Troisième, et la voiture entière. Joli."][rank] if rank <= 3 else "Classé ! C'est déjà ça. La route sera encore là demain.", 4.5, true)
	g._save()


func _end_tour() -> void:
	var v = tour.get("car")
	if v and is_instance_valid(v):
		v.passenger = {}
	tour = {}
	g.strangers.lend("vasco", false)
	if run:
		_close(false)


# ————————————————————————— À chaque tour —————————————————————————

func physics(delta: float) -> void:
	_prepare()
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 0.4
		_attend()
		_tidy()
	_stand(delta)
	_leave(delta)
	if _cut_t >= 0.0:
		_cut_t += delta
		p.vel2 = Vector2.ZERO
		if _cut_do.is_valid() and _cut_t > 0.42:
			var f := _cut_do
			_cut_do = Callable()
			f.call()
			_sweep_all()
			g._decor.build_around(p.pos2)
			g.camera.snap(p.pos2)
			g.hud.blackout(false, 2.4)
		if _cut_t > 0.75:
			_cut_t = -1.0
		else:
			return
	if _after >= 0.0:
		_after -= delta
		if _after < 0.0 and _after_do.is_valid():
			var f := _after_do
			_after_do = Callable()
			f.call()
	for n in host.people:
		if is_instance_valid(n):
			host.hold(n)
	if run:
		if g._busted >= 0 or not p.alive:
			run.end({"out": true, "why": "La police a gagné la course." if g._busted >= 0 else "Tu n'as pas fini en un seul morceau."})
		else:
			var r := run
			r.physics(delta)
			if run == r and tour.is_empty() and _race_id != "" and r.phase == "run":
				_heat()
				g.police.behind = r.path.way(r.me.k)
	duel.physics(delta)


## À mi-course, sur les parcours surveillés, quelqu'un finit par appeler.
func _heat() -> void:
	var cops := int(DATA.RACES[_race_id].cops)
	if _called or cops == 0 or run.progress_of(run.me) < run.path.length() * int(run.def.laps) * 0.5:
		return
	_called = true
	g.police.alarm("street_race" if cops < 2 else "street_race_big", p.pos2)
	run.say_big("La police !", Color("#e2512f"), 1.6)


func _leave(delta: float) -> void:
	for e in _going.duplicate():
		var v: Vehicle = e.v if is_instance_valid(e.v) else null
		if v == null or v == p.vehicle or v.wrecked or v.driver.is_empty():
			if v:
				v.kind = "extra"
			_going.erase(e)
			continue
		e.wait -= delta
		if e.wait > 0.0:
			v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true} if absf(v.speed) < 1.5 else {"throttle": -0.5, "steer": 0.0, "handbrake": false}
			continue
		v.ai_controls = (e.pilot as RoutePilot).think(delta, v, RoutePilot.around(v, g.vehicles, g.npcs.npcs, p))
		if v.pos2.distance_to(p.pos2) > 45.0 and not ViewFrame.shows(v.pos2):
			g._remove_vehicle(v)
			_going.erase(e)


## Ce qui traîne d'une course disparaît dès qu'on ne le voit plus.
func _tidy(all := false) -> void:
	for e in _left.duplicate():
		var at: Variant = e.get("at")
		if e.has("car"):
			if not is_instance_valid(e.car):
				_left.erase(e)
				continue
			at = (e.car as Vehicle).pos2
		if not all and at != null and (ViewFrame.shows(at) or e.get("wide", false) and (at as Vector2).distance_to(p.pos2) < 90.0):
			continue
		if e.get("keep", false) and run != null:
			continue
		if e.has("prop"):
			g.street.drop(e.prop)
		elif is_instance_valid(e.node):
			e.node.queue_free()
		_left.erase(e)


func _sweep_all() -> void:
	_tidy()


# ————————————————————————— Branché sur le jeu —————————————————————————

func drives(v: Vehicle, stick: Vector2) -> Dictionary:
	if _cut_t >= 0.0:
		return {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	if run:
		return run.drives(v, stick.length())
	return duel.drives(v)


## Une vraie voiture de course (de la musique, le panneau) ?
func running() -> bool:
	return run != null and run.phase in ["count", "run"]


func target() -> Vector2:
	return Vector2.INF


## La route à suivre sur la mini-carte : le parcours lui-même.
func route() -> PackedVector2Array:
	if run == null:
		return PackedVector2Array()
	var out := PackedVector2Array()
	var n := run.path.size()
	for i in range(0, n if run.path.loop else n - run.me.k, 3):
		out.append(run.path.at(run.me.k + i))
	return out


## Repères de la mini-carte et de la carte : les départs ouverts.
func marks() -> Array:
	var out := []
	for id: String in lines:
		if open(id):
			out.append({"pos": lines[id].desk, "color": "#f2c95a" if best.has(id) and int(best[id][0]) == 1 else "#f6ecd2", "name": DATA.RACES[id].name})
	if rally_open():
		out.append({"pos": _rally_desk().desk, "color": "#8fd0e6", "name": DATA.RALLY.name})
	return out


## Les adversaires, en points de couleur sur la mini-carte.
func rivals() -> Array:
	return run.rivals.filter(func(r: Dictionary) -> bool: return is_instance_valid(r.v)).map(func(r: Dictionary) -> Array: return [r.v.pos2, Color(String(DATA.RIVALS[r.id].color))]) if run else []


func draw(_delta: float) -> void:
	panel.show_run(run.info() if run else g.places.track.info())


func abandon() -> void:
	if run:
		run.end({"out": true, "why": "Tu as abandonné."})


func reset() -> void:
	if run:
		_close(false)
	if not tour.is_empty():
		_end_tour()
	duel.stop()
	_cut_t = -1.0
	_cut_do = Callable()
	_after = -1.0
	_after_do = Callable()
	p.model.hands().work = ""


func to_save() -> Dictionary:
	return {"best": best.duplicate(true), "rally": rally.duplicate(), "duels": duels.duplicate()}


func from_save(s: Dictionary) -> void:
	best = {}
	for id: String in s.get("best", {}):
		if DATA.RACES.has(id):
			best[id] = (s.best[id] as Array).duplicate()
	rally = s.get("rally", [0, 0.0]).duplicate()
	duels = s.get("duels", [0, 0]).duplicate()
