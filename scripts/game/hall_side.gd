class_name HallSide
extends RefCounted
## LES GRANDS INTÉRIEURS (étape 41, lot D) : passer de la rue à une salle bien plus grande que sa façade. Le personnage
## franchit la porte, l'image se referme sur lui (Iris) et se rouvre dans la salle ; pareil pour ressortir, et par la
## plaque d'égout des banques, où il descend l'échelle. Rien ne saute à l'écran : le changement se fait dans le noir.
## Les agents à sa poursuite passent la même porte, un par un. Où sont les salles : data/halls.gd ; comment on s'y
## retrouve : Halls (logique). Ici : le passage, la tenue d'employé, la charge qui saute.

const DATA := preload("res://data/halls.gd")
const BANKS := preload("res://data/banks.gd")
## Descente ou montée par l'échelle des égouts (s).
const CLIMB := 0.5
## Un agent met tant de secondes entre la porte de la rue et celle de la salle.
const COP_PASS := 0.7
## Au-delà (m), on a quitté la tenue de la banque.
const STRIP_AT := 55.0

## Dans le noir, de l'autre côté : la salle, vrai s'il entre, et par où (« back » : la porte de service).
signal crossed(hall: Dictionary, inward: bool, side: String)

var g
var halls: Halls
var iris := Iris.new()
## Lieux qui filtrent leur porte (étape 41, lot E) : id → Callable qui rend pourquoi on n'entre pas ("" : on entre).
var refuse := {}
## Lieux où la lumière est basse : id → part des lampes.
var dims := {"poulpe": 0.3}
## "" : rien ; "close" : l'image se ferme ; "open" : elle se rouvre.
var phase := ""
var t := 0.0
## Passage en cours : {by ("door", "hatch"), to, facing, way (marche imposée), inward, hall}.
var trip := {}
## Agents dans l'épaisseur de la porte : {n, t, to, way}.
var _between: Array[Dictionary] = []
## L'apparence d'avant la tenue d'employé.
var _own_look := {}
var _disguise_at := Vector2.ZERO
var _sink := 0.0


func _init(game) -> void:
	g = game
	halls = g.world.halls
	Player.halls = halls
	g.add_child(iris)


## L'image est-elle fermée, ou en train de se fermer ?
func busy() -> bool:
	return phase == "close"


func inside() -> bool:
	return halls.at(g.player.pos2) >= 0


# ————————————————————————— Passer la porte —————————————————————————

## Avant la marche : où le stick l'emmène, une fois la porte passée.
func steer(move: Vector2, delta: float) -> Vector2:
	if phase == "":
		_at_a_door(move)
	if phase == "":
		return move
	t += delta
	if trip.by == "hatch":
		if phase == "close" and t >= CLIMB:
			_cross()
		elif phase == "open" and t >= CLIMB:
			phase = ""
			g.player.model.hands().stop()
		return Vector2.ZERO
	if phase == "close":
		if t >= DATA.IRIS[0]:
			_cross()
		return trip.way
	if t >= DATA.IRIS[1]:
		phase = ""
	# De l'autre côté, il finit de passer la porte ; ensuite c'est le stick qui décide.
	return trip.way if t < 0.16 else move


func _free() -> bool:
	var p: Player = g.player
	return p.alive and p.vehicle == null and p.stun_time <= 0.0 and p.air <= 0.0 and g._busted < 0.0 and not p.acting


func _at_a_door(move: Vector2) -> void:
	if not _free() or absf(move.y) < 0.2:
		return
	var p: Player = g.player
	var i := halls.at(p.pos2)
	if i < 0:
		if move.y > 0.0:
			return
		for h in halls.list:
			for w: Dictionary in [h, h.get("back", {})]:
				if not w.has("street") or absf(p.pos2.x - (w.street as Vector2).x) > 2.0 or absf(p.pos2.y - (w.porch as Vector2).y) > 1.4:
					continue
				var gate: Rect2 = g.world.door_rect(w.shell)
				if p.pos2.y < gate.end.y - 0.08 and p.pos2.x > gate.position.x and p.pos2.x < gate.end.x and _open(w.shell.def, "gate"):
					if refuse.has(String(h.id)) and (refuse[String(h.id)] as Callable).call() != "":
						# Un pas en arrière, devant le videur.
						p.pos2.y = gate.end.y + 0.35
						p.vel2 = Vector2.ZERO
						return
					_leave("door", h, w.landing, -PI / 2.0, Vector2.UP, true)
					trip.side = "" if is_same(w, h) else "back"
					return
	elif move.y > 0.0:
		var h: Dictionary = halls.list[i]
		var gate: Rect2 = g.world.door_rect(h.it)
		if p.pos2.y > gate.position.y + 0.12 and p.pos2.x > gate.position.x and p.pos2.x < gate.end.x and _open(h, "exit"):
			_leave("door", h, h.porch, PI / 2.0, Vector2.DOWN, false)
		elif h.has("back"):
			gate = h.back.gate
			if p.pos2.y > gate.position.y + 0.12 and p.pos2.x > gate.position.x and p.pos2.x < gate.end.x and _open(h, "exit_b"):
				_leave("door", h, h.back.porch, PI / 2.0, Vector2.DOWN, false)
				trip.side = "back"


func _open(h: Dictionary, kind: String) -> bool:
	var key := String(h.id) + ":" + kind
	return not g.world.doors.has(key) or g.world.door_open(key)


func _leave(by: String, h: Dictionary, to: Vector2, facing: float, way: Vector2, inward: bool) -> void:
	phase = "close"
	t = 0.0
	trip = {"by": by, "to": to, "facing": facing, "way": way, "inward": inward, "hall": h}
	if by == "hatch":
		g.player.vel2 = Vector2.ZERO
		g.sound.play("ladder", -10.0)


## Par la plaque d'égout : du trottoir au local technique, ou l'inverse.
func by_hatch(site: Dictionary, down: bool) -> void:
	var h := halls.behind(site.id)
	if h.is_empty() or phase != "":
		return
	var out: Vector2 = site.hatch_out
	var under: Vector2 = site.origin + Heists._v(site.h.hatch)
	_leave("hatch", h, under if down else out + Vector2(0, 1.0), PI / 2.0, Vector2.ZERO, down)
	trip.at = out if down else site.origin + Heists._v(site.h.hatch) - Vector2(0, 1.0)


## Dans le noir : il est de l'autre côté.
func _cross() -> void:
	var p: Player = g.player
	var chased: bool = g.police.stars > 0 and g.police.seen
	var h: Dictionary = trip.hall
	p.pos2 = trip.to
	p.facing = trip.facing
	p.vel2 = trip.way * minf(Player.WALK, 4.0)
	p.glide.snap(p.pos2, p.facing)
	settle(h, trip.inward)
	crossed.emit(h, trip.inward, String(trip.get("side", "")))
	if chased:
		# Ils l'ont vu passer la porte.
		g.police.last_known = p.pos2
	if not trip.inward:
		var site: Dictionary = g.heists.sites.get(h.id, {})
		if not site.is_empty() and trip.by == "door" and not site.open:
			# Sorti la nuit par la grande porte : elle reste ouverte derrière lui.
			site.broken["gate"] = true
	phase = "open"
	t = 0.0
	if trip.by == "hatch":
		g.sound.play("port_clank", -14.0)
	else:
		g.sound.play("door_swing", -12.0)


## Fermée, la banque n'a plus que ses veilleuses ; courant coupé, presque rien : les lampes des vigiles se voient bien mieux.
func _lamps(now: bool) -> void:
	var i := halls.at(g.player.pos2)
	if i < 0:
		return
	var id := String(halls.list[i].id)
	var villa: float = g.coups.villas.lamps() if g.coups else -1.0
	var site: Dictionary = g.heists.sites.get(id, {})
	var to := 1.0
	if not site.is_empty() and not site.open:
		to = 0.12 if site.power_off > 0.0 else 0.38
	elif villa >= 0.0:
		to = villa
	elif dims.has(id):
		to = dims[id]
	for r in g._decor.rooms.rooms:
		if String(r.it.def.id) == id and r.has("street"):
			r.dim_to = to
			if now:
				r.dim = to
			g._sky.hall_dim = to


## Le décor, la caméra et les lumières sont tout de suite ceux du nouvel endroit.
func settle(h: Dictionary, inward: bool) -> void:
	var p: Player = g.player
	g._decor.enter(h.it if inward else null)
	g._interior = h.it if inward else null
	g._floor_y = g._ground_at(p.pos2) + 0.05
	g.camera.room = h.rect if inward else Rect2()
	g.camera.cut(p.pos2, g.world.relief_at(p.pos2), g.room_mode() if inward else "foot")
	g._sky.hall_dim = 1.0
	if inward:
		_lamps(true)
		g.hud.toast(String(h.it.def.name), 1.6)


## À chaque tour, après la marche.
## La cloche d'alarme d'une banque ou d'une bijouterie : elle sonne RING secondes.
const RING := 16.0
var _ring := 0.0
var _bell := 0.0
var _ring_at := Vector2.ZERO


func ring(at: Vector2) -> void:
	_ring = RING
	_bell = 0.0
	_ring_at = at


func physics(delta: float) -> void:
	if _ring > 0.0:
		_ring -= delta
		_bell -= delta
		if _bell <= 0.0:
			_bell = 1.9
			g.city_audio.play_at("alarm_bell", _ring_at, -7.0 if _ring > RING * 0.5 else -12.0, g.player.pos2, 60.0)
	_officers(delta)
	if g._tick % 10 == 0 and inside():
		_lamps(false)
	var p: Player = g.player
	if p.disguise != "" and phase == "" and p.street.distance_to(_disguise_at) > STRIP_AT:
		undress()


# ————————————————————————— Les agents passent aussi la porte —————————————————————————

func _officers(delta: float) -> void:
	for k in range(_between.size() - 1, -1, -1):
		var b: Dictionary = _between[k]
		if not is_instance_valid(b.n):
			_between.remove_at(k)
			continue
		b.t = float(b.t) - delta
		if b.t > 0.0:
			continue
		var n: Npc = b.n
		g.npcs.set_present(n, true)
		n.pos2 = b.to
		n.glide.snap(n.pos2, (b.way as Vector2).angle())
		n.facing = (b.way as Vector2).angle()
		n.vel2 = b.way * 3.0
		_between.remove_at(k)
	if g._tick % 4 != 0:
		return
	for n: Npc in g.npcs.npcs:
		if not n.police or not n.visible or not n.alive or n.state == Npc.State.KNOCKED:
			continue
		var i := halls.at(n.pos2)
		if i >= 0:
			var h: Dictionary = halls.list[i]
			if not halls.together(n.pos2, g.player.pos2) and n.pos2.distance_to(h.landing) < 1.0:
				n.remove_meta("entering")
				_pass(n, h.porch, Vector2.DOWN)
		elif n.has_meta("entering"):
			for h in halls.list:
				if h.has("porch") and n.pos2.distance_to(h.porch) < 0.75:
					_pass(n, h.landing, Vector2.UP)
					break
			if g.police.stars == 0:
				n.remove_meta("entering")


func _pass(n: Npc, to: Vector2, way: Vector2) -> void:
	g.npcs.set_present(n, false)
	# Un par un : deux agents ne sortent pas l'un dans l'autre.
	var last := 0.0
	for b in _between:
		if (b.to as Vector2).distance_to(to) < 0.5:
			last = maxf(last, float(b.t) + 0.55)
	_between.append({"n": n, "t": maxf(COP_PASS, last), "to": to, "way": way})


# ————————————————————————— Banques : tenue, bips, charge —————————————————————————

## Vrai si l'évènement d'un casse était pour nous.
func event(e: Dictionary) -> bool:
	match String(e.kind):
		"pass":
			by_hatch(g.heists.sites[e.site], e.down)
		"guise":
			dress_up(String(e.what), g.heists.sites[e.site])
		"beep":
			g.city_audio.play_at("phone_click", e.pos, -4.0, g.player.pos2, 26.0)
		"blast":
			var y: float = g._ground_at(e.pos)
			g.effects.explosion(e.pos, y)
			g.sound.play("boom", 0.0)
			g._impact(0.09, 1.0)
			Controls.rumble(0.9, 1.0, 0.5)
			if e.get("open", false):
				g.city_audio.play_at("crowd_cry", e.pos, -3.0, g.player.pos2, 50.0)
			for k in 5:
				g.effects.smoke_puff((e.pos as Vector2) + Vector2(randf_range(-1.6, 1.6), randf_range(-0.6, 1.8)), y)
		_:
			return false
	return true


## La tenue de la maison par-dessus la sienne : le visage et les cheveux ne changent pas.
func dress_up(what: String, site: Dictionary) -> void:
	var p: Player = g.player
	if _own_look.is_empty():
		_own_look = p.look.duplicate(true)
	var look: Dictionary = _own_look.duplicate(true)
	for k in ["gear", "backpack", "bag", "stripes", "pattern", "hat", "cap", "neck", "apron"]:
		look.erase(k)
	var suit := BANKS.uniform(String(site.id)) if what == "bank" else {}
	if what == "waiter":
		suit = Gala.DATA.UNIFORM.duplicate()
		if String(look.get("hair_style", "")) in ["sunhat", "beret", "cap", "beanie", "scarf", "bowler", "straw"]:
			look.hair_style = "side"
	suit.erase("role")
	look.merge(suit, true)
	p.disguise = what
	_disguise_at = site.street
	p.set_look(look)
	g.effects.puff(p.pos2, g._ground_at(p.pos2))
	g.sound.play("draw_cloth", -6.0)


func undress() -> void:
	var p: Player = g.player
	p.disguise = ""
	if not _own_look.is_empty():
		p.set_look(_own_look)
	_own_look = {}


## L'apparence à garder dans la partie : la sienne, jamais la tenue empruntée.
func own_look() -> Dictionary:
	return g.player.look if _own_look.is_empty() else _own_look


## Il choisit une autre tenue, ou la partie repart : plus rien d'emprunté.
func forget() -> void:
	_own_look = {}
	g.player.disguise = ""


func reset() -> void:
	_ring = 0.0
	phase = ""
	trip = {}
	_sink = 0.0
	iris.show_at(Vector2.ZERO, 1.0)
	for b in _between:
		if is_instance_valid(b.n):
			g.npcs.set_present(b.n, true)
			(b.n as Npc).pos2 = b.to
	_between.clear()


# ————————————————————————— À l'écran —————————————————————————

func draw(_delta: float) -> void:
	var p: Player = g.player
	var k := 1.0
	_sink = 0.0
	if phase == "close":
		k = 1.0 - smoothstep(0.0, 1.0, t / (DATA.IRIS[0] if trip.by == "door" else CLIMB))
	elif phase == "open":
		k = smoothstep(0.0, 1.0, t / (DATA.IRIS[1] if trip.by == "door" else CLIMB))
	if phase != "" and trip.by == "hatch":
		# Il s'enfonce dans le trou barreau après barreau, ou il en sort.
		var hands: FigureTasks = p.model.hands()
		if hands.what != "ladder":
			hands.begin("ladder", Vector3.INF, Callable(), 0.0, [0.05, CLIMB * 2.0, 0.1])
		var depth := t / CLIMB if phase == "close" else 1.0 - t / CLIMB
		_sink = -1.5 * smoothstep(0.0, 1.0, depth)
		var hole: Vector2 = trip.at if phase == "close" else (trip.to as Vector2) - Vector2(0, 1.0)
		var off := (hole - p.glide.pos) * smoothstep(0.0, 0.5, depth)
		p.model.position += Vector3(off.x, _sink, off.y)
		p.model.set_shadow(false)
	if k < 1.0 or iris.open < 1.0:
		var at: Vector2 = g.camera.unproject_position(Vector3(p.glide.pos.x, g._ground_at(p.pos2) + 0.9, p.glide.pos.y))
		iris.show_at(at, k)
