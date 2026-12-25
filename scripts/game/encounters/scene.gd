class_name StreetScene
extends RefCounted
## Un imprévu de la rue (étape 41) : quelques personnages, un petit problème, et le joueur qui s'en mêle ou non. Chaque
## rencontre est une classe de ce dossier ; ce qu'elles partagent est ici : placer du monde, le faire marcher, regarder,
## tenir ou poser un objet, remercier, payer. StreetSide choisit la scène, l'appelle à chaque tour et la range.

const DATA := preload("res://data/encounters.gd")
const LOOKS := preload("res://data/looks.gd")

## Écart à l'écran où l'on voit bien deux personnes côte à côte (m).
const SHOW := 1.05
## Vrai : personne ne s'écarte devant le héros (une soirée où l'on s'approche des gens par derrière).
var steady := false

var side: Object
var g: Node
var p: Player
var id := ""
var def := {}
## Où cela se passe, et depuis combien de temps.
var at := Vector2.ZERO
var t := 0.0
var phase := ""
var pt := 0.0
var rng := RandomNumberGenerator.new()
var people: Array[Npc] = []
var cars: Array[Vehicle] = []
var things: Array[Node3D] = []
## Le joueur s'en est mêlé ; c'est fini (la scène reste en place jusqu'à ce qu'il s'éloigne).
var engaged := false
var over := false
var won := false
## Vers où montrer le chemin (mini-carte et flèche) : INF, rien.
var goal := Vector2.INF
var _ways := {}
## Qui contourne un véhicule, et par où (past_cars).
var _turns := {}


## Installe la scène autour de at ; faux : impossible ici.
func setup() -> bool:
	return false


func update(_delta: float) -> void:
	pass


## Le bouton d'action : [court, phrase] ou [].
func context() -> Array:
	return []


func action() -> void:
	pass


## Le joueur vient de frapper ou de tirer. Vrai : la scène s'en occupe.
func strike(_from: Vector2, _facing: float) -> void:
	pass


func status() -> String:
	return ""


## Après la mise en place des figurines (positions à l'écran).
func draw(_delta: float) -> void:
	pass


## Où mettre le « ? » : le personnage qui appelle.
func mark() -> Vector2:
	return people[0].pos2 if not people.is_empty() and is_instance_valid(people[0]) else at


func gone() -> void:
	pass


# ————————————————————————— Personnages —————————————————————————

func go(next: String) -> void:
	phase = next
	pt = 0.0


func line(who: String, key: String) -> String:
	var l: Variant = DATA.SAY[who][key]
	return l if l is String else (l as Array)[rng.randi() % (l as Array).size()]


## Quelqu'un que la scène mène elle-même (état WORK : il ne part pas se promener).
func actor(where: Vector2, look: Dictionary, who: String, facing := INF) -> Npc:
	var n: Npc = g.npcs.add_worker(where, look, who)
	n.facing = facing if facing != INF else (p.pos2 - where).angle()
	n.set_meta("talk_lines", ["…"])
	n.set_meta("scene", id)
	people.append(n)
	return n


## Une apparence parmi les figurines déjà assemblées (en fabriquer une neuve prend plus d'une image).
## sex : "f", "m" ; age : "old", "young" ; outfits : tenues acceptées.
func look(sex := "", age := "", outfits: Array = []) -> Dictionary:
	var fit := func(l: Dictionary) -> bool:
		return (sex == "" or l.has("lips") == (sex == "f")) and (age == "" or (String(l.hair) in LOOKS.GREYS) == (age == "old")) \
			and (outfits.is_empty() or String(l.outfit) in outfits)
	var all: Array = Npc._cast.filter(fit)
	if not all.is_empty():
		return (all[rng.randi() % all.size()] as Dictionary).duplicate(true)
	for i in 200:
		var l := LOOKS.random(rng)
		if fit.call(l):
			return l
	return LOOKS.random(rng)


## Encore à son rôle : debout, pas en fuite ni en pleine bagarre.
## (Sans type : quelqu'un qu'on a retiré de la carte n'est plus un personnage, la question doit rester permise.)
func calm(n: Variant) -> bool:
	return is_instance_valid(n) and n.alive and not n.busy()


## Bousculé, effrayé puis calmé, il reprend son rôle au lieu de partir se promener.
func hold(n: Npc) -> void:
	if n != null and is_instance_valid(n) and n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.STARTLED, Npc.State.TALK, Npc.State.CHAT]:
		n.state = Npc.State.WORK
		n.chat_with = null


## La caméra regarde depuis le sud : quelqu'un d'arrêté juste devant le héros le cacherait. Il fait un pas de côté (quand
## ses mains sont libres et que le héros ne marche pas).
func aside(n: Npc, delta: float) -> void:
	if steady or p.model.hands().work != "" or p.model.hands().busy() or not calm(n) or n.state != Npc.State.WORK or p.vehicle != null or p.vel2.length() > 0.7:
		return
	var off := n.pos2 - p.pos2
	if off.y < 0.15 or off.y > 1.9 or absf(off.x) > SHOW or n.model.hands().work != "" or n.model.hands().busy():
		n.remove_meta("shift")
		return
	if n.vel2.length() > 0.5 and not n.has_meta("shift"):
		return
	var side_way: float = n.get_meta("shift", 0.0)
	if side_way == 0.0:
		side_way = signf(off.x) if absf(off.x) > 0.12 else 1.0
		if g.world.blocked(p.pos2 + Vector2(side_way * (SHOW + 0.1), off.y), 0.32):
			side_way = -side_way
		n.set_meta("shift", side_way)
	n.vel2 = Vector2(side_way * 1.5, 0.0)
	n.step_move(delta)


func still(n: Npc, delta: float) -> void:
	n.vel2 = n.vel2.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	n.step_move(delta)


func face(n: Npc, to: Vector2, delta: float, rate := 7.0) -> void:
	n.facing = rotate_toward(n.facing, (to - n.pos2).angle(), rate * delta)


## Marche vers un point tout proche. Vrai : arrivé.
func step(n: Npc, to: Vector2, speed: float, delta: float, close := 0.45) -> bool:
	if not to.is_finite():
		# Plus de but (l'objet vient d'être ramassé) : il attend sur place.
		still(n, delta)
		return false
	var d := to - n.pos2
	# La place est prise ou un rien l'en écarte : tout près depuis deux secondes, c'est bon (sinon il tournait autour).
	var near: float = float(n.get_meta("near_t", 0.0)) + delta if d.length() < 0.95 else 0.0
	if d.length() < close or near > 2.0:
		n.set_meta("near_t", 0.0)
		still(n, delta)
		return true
	n.set_meta("near_t", near)
	n.vel2 = n.vel2.lerp(d.normalized() * minf(speed, d.length() * 4.0 + 0.6), 1.0 - exp(-7.0 * delta))
	n.facing = rotate_toward(n.facing, n.vel2.angle(), 10.0 * delta)
	# (D'un tour à l'autre : la foule le repousse aussi entre deux appels.)
	var was: Vector2 = n.get_meta("was_at", Vector2.INF)
	n.set_meta("was_at", n.pos2)
	var went := n.pos2.distance_to(was) if was != Vector2.INF else 1.0
	n.step_move(delta)
	# Il bute contre un banc, un poteau, quelqu'un : un pas de côté.
	var slow: float = n.get_meta("slow", 0.0)
	if slow < 0.0:
		slow = minf(0.0, slow + delta)
		n.vel2 = d.normalized().rotated(float(n.get_meta("aside", 1.0)) * 1.25) * maxf(speed, 1.6)
	elif went < speed * 0.35 * delta:
		slow += delta
		if slow > 0.3:
			slow = -0.55
			n.set_meta("aside", -float(n.get_meta("aside", 1.0 if rng.randf() < 0.5 else -1.0)))
	else:
		slow = maxf(0.0, slow - delta * 2.0)
	n.set_meta("slow", slow)
	return false


## Marche loin, par les trottoirs. Le chemin se recalcule si le but a bougé. Vrai : arrivé.
func travel(n: Npc, to: Vector2, speed: float, delta: float, close := 1.2) -> bool:
	if n.pos2.distance_to(to) < close:
		still(n, delta)
		return true
	var w: Dictionary = _ways.get(n, {})
	if w.is_empty() or (w.to as Vector2).distance_to(to) > 4.0:
		w = {"to": to, "path": way(n.pos2, to)}
		_ways[n] = w
	var path: Array = w.path
	if n.pos2.distance_to(to) < 24.0 and g.world.clear_path(n.pos2, to, 0.35):
		path.clear()
	while not path.is_empty() and (n.pos2.distance_to(path[0]) < 1.0 or path.size() > 1 and g.world.clear_path(n.pos2, path[1], 0.4) and n.pos2.distance_to(path[1]) < 8.0):
		path.pop_front()
	step(n, past_cars(n, to if path.is_empty() else path[0], delta), speed, delta, 0.3)
	return false


## Où poser le pied pour contourner les véhicules arrêtés (recalculé cinq fois par seconde).
func past_cars(n: Npc, to: Vector2, delta: float) -> Vector2:
	var w: Dictionary = _turns.get(n, {})
	if w.is_empty() or w.t <= 0.0 or (w.to as Vector2).distance_to(to) > 1.0 or w.by != w.to and n.pos2.distance_to(w.by) < 0.35:
		w = {"t": 0.2, "to": to, "by": Detour.next(g.world, g.vehicles, n.pos2, to)}
		_turns[n] = w
	w.t -= delta
	return to if w.by == w.to else w.by


## Suivre quelqu'un à quelques pas, sans le coller.
func follow(n: Npc, who: Vector2, delta: float, gap := 2.2, fast := 6.6) -> void:
	var d := n.pos2.distance_to(who)
	if d < gap:
		still(n, delta)
		face(n, who, delta)
		return
	travel(n, who, clampf((d - gap) * 2.2 + 1.2, 1.4, fast), delta, gap - 0.3)


func way(from: Vector2, to: Vector2) -> Array:
	var w: ZoneWorld = g.world
	var a := w.nearest_node(from, true)
	var b := w.nearest_node(to, true)
	if a.is_empty() or b.is_empty():
		return [to]
	var out := []
	for i: String in RoadGraph.shortest(w.nodes, String(a.id), String(b.id)):
		out.append(w.nodes[i].pos)
	out.append(to)
	return out


## Il redevient un passant comme les autres.
func release(n: Npc) -> void:
	if n == null or not is_instance_valid(n):
		return
	people.erase(n)
	n.model.hands().work = ""
	n.remove_meta("worker")
	n.remove_meta("scene")
	n.remove_meta("mood")
	if n.state == Npc.State.WORK:
		n.state = Npc.State.WALK
		# (Il repart de son côté : jamais à travers le héros.)
		var off := n.pos2 - p.pos2
		var from := n.pos2 + off.normalized() * 6.0 if off.length() < 4.0 and g.world.clear_path(n.pos2, n.pos2 + off.normalized() * 6.0, 0.35) else n.pos2
		var node: Dictionary = g.world.nearest_node(from, true)
		if not node.is_empty():
			n.target = node.id
			n.prev = node.id


func near(n: Npc, reach := 2.0) -> bool:
	return calm(n) and p.vehicle == null and p.alive and n.pos2.distance_to(p.pos2) < reach


## Le corps d'une figurine, à la hauteur des mains.
func hands_of(n: Npc) -> Vector3:
	return Vector3(n.pos2.x, g._ground_at(n.pos2) + 0.95, n.pos2.y)


func here(a: Vector2, up := 0.0) -> Vector3:
	return Vector3(a.x, g._ground_at(a) + up, a.y)


# ————————————————————————— Objets —————————————————————————

func piece(model: String, paint := {}, held := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = side.mesh(model, paint)
	mi.material_override = g._decor.held_material() if held else g._decor.decor_material()
	g.add_child(mi)
	things.append(mi)
	return mi


func put(node: Node3D, where: Vector2, yaw := 0.0, up := 0.0) -> void:
	node.position = here(where, up)
	node.rotation = Vector3(0, -yaw, 0)


func drop(node: Node3D) -> void:
	things.erase(node)
	if is_instance_valid(node):
		node.queue_free()


## Quelqu'un tient un objet au bras (sac, mallette…) ; model : "" : plus rien.
static func hold_in(m: CharacterModel, model: String, tint := Color("#efe4cc")) -> void:
	if model == "":
		if m.keep_prop:
			m.keep_prop = false
			if m._prop_id != "":
				m.hold_prop(m._prop_id, false)
		return
	m.prop_left = m.weapon != "fists"
	m.hold_prop(model, true, tint)
	m.keep_prop = true


# ————————————————————————— Le joueur —————————————————————————

func free_hands() -> bool:
	return p.alive and p.vehicle == null and p.stun_time <= 0.0 and p.hop <= 0.05 and not p.acting and p.carrying == ""


## Une phrase de l'un d'eux (bulle), avec le geste qui va avec.
func say(n: Npc, text: String, seconds := 3.2, act := true) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.say(text, seconds, true)
	if act and n.seen and n.model.hands().quiet() and n.model.hands().work == "":
		n.model.gestures().say(n.id_number() + int(t))


## On le remercie : de la main à la main, le compte au même moment.
func reward(n: Npc, amount: int, text: String, clean := true) -> void:
	say(n, text, 4.0, false)
	n.turn_to = p.pos2
	n.model.hands().begin("give", Vector3.INF, func() -> void:
		side.pay(amount, clean, n.pos2))
	n.model.hands().then("thank")
	n.model.vital().feel("happy")
	if p.vehicle == null and n.pos2.distance_to(p.pos2) < 3.0:
		p.model.hands().begin("receive", Vector3.INF)


## C'est fini. good : le joueur a bien agi (compté).
func finish(good: bool) -> void:
	over = true
	if good and not won:
		side.helped(id)
	won = good
	goal = Vector2.INF
	go("over")


## Les passants s'écartent (d'une photo, d'une bagarre…) : ceux qui se promènent à moins de r repartent plus loin.
func make_room(where: Vector2, r: float) -> void:
	for n: Npc in g.npcs.npcs:
		if n.alive and n.state in [Npc.State.WALK, Npc.State.CHAT, Npc.State.IDLE] and not people.has(n) and n.pos2.distance_squared_to(where) < r * r:
			var out := n.pos2 - where
			var node: Dictionary = g.world.nearest_node(where + (out.normalized() if out.length() > 0.1 else Vector2.RIGHT) * (r + 7.0), true)
			if not node.is_empty() and n.target != node.id:
				n.state = Npc.State.WALK
				n.chat_with = null
				n.target = node.id
				n.prev = node.id


## Après la fin : ils restent un instant, puis chacun reprend sa promenade.
func after(delta: float) -> void:
	for n in people.duplicate():
		if not calm(n):
			continue
		still(n, delta)
		if pt > 4.5 + 0.7 * people.find(n) and n.model.hands().quiet():
			release(n)
