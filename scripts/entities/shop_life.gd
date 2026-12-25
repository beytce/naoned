class_name ShopLife
extends RefCounted
## Vie des boutiques (étape 18 A) : des clients entrent, font la queue au comptoir, paient et
## ressortent ; le marchand va et vient derrière son comptoir quand personne ne l'attend.
## Logique seule : NpcManager affiche et anime les figurines.

## Le joueur à moins de NEAR m d'une boutique : des clients y viennent ; au-delà de AWAY, ils s'effacent.
const NEAR := 40.0
const AWAY := 55.0
## Clients au plus, toutes boutiques confondues, et par file.
const MAX_TOTAL := 7
const MAX_QUEUE := 3
## Écart entre deux clients de la file (m).
const SPACING := 0.9
## Pas de la grille de recherche du chemin porte → comptoir (m).
const GRID := 0.35
const WALK := 1.15
const RUN := 4.0
## Temps passé à payer (s) et attente entre deux arrivées (s).
## Combien de temps un marchand reste caché derrière son comptoir.
const SCARED := 45.0
const PAY := Vector2(3.0, 5.5)
const ARRIVE := Vector2(4.0, 10.0)
## Le marchand se promène jusqu'à STROLL m de sa place.
const STROLL := 1.2

const LINES := {
	"hello": ["Bonjour !", "Bonjour, madame… monsieur.", "Je vous dois combien ?", "C'est pour offrir.", "Gardez la monnaie."],
	"thanks": ["Merci, bonne journée !", "Au suivant !", "Et avec ceci ?", "Merci, à bientôt !"],
	"scared": ["Au secours !", "Je m'en vais, je m'en vais !", "Ne tirez pas !"],
}

var world: ZoneWorld
var npcs: NpcManager
## Boutiques : {it, keeper, path: PackedVector2Array (dehors → porte → comptoir), length, queue: Array[Npc],
## wait, stroll: {home, axis, left, right, goal, t}}.
var shops: Array[Dictionary] = []
var crowd := 1.0
var rng := RandomNumberGenerator.new()


func _init(w: ZoneWorld, manager: NpcManager) -> void:
	world = w
	npcs = manager
	rng.seed = 1801
	for it in world.interiors:
		var def: Dictionary = it.def
		if not def.has("keeper"):
			continue
		var keeper := manager.keeper_of(it)
		if keeper == null:
			continue
		var shop := {"it": it, "keeper": keeper, "queue": [], "wait": 2.0 + rng.randf() * 6.0,
			"path": PackedVector2Array(), "length": 0.0, "active": false}
		shop.stroll = _stroll_range(keeper)
		# Pas de clients au commissariat.
		if String(def.get("shop", "")) != "impound":
			var path := _route(it, keeper)
			if path.size() >= 3:
				shop.path = path
				shop.length = _length(path)
		shops.append(shop)


## Côté de la porte vu de dehors.
static func outward(def: Dictionary) -> Vector2:
	return {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[String(def.door.side)]


## Milieu de l'ouverture de la porte (dans l'épaisseur du mur).
static func door_gap(it: Dictionary) -> Vector2:
	return (it.door_outside as Vector2) - outward(it.def) * (0.8 + ZoneWorld.WALL / 2.0)


## Libre pour un client (on ignore le marchand, qui bouge).
func _free(p: Vector2, r := 0.3, ignore := Vector2.INF) -> bool:
	if world.terrain.is_wet(p):
		return false
	for c in world.colliders_near(p, r):
		if c.get("tag", "") == "keeper" and (ignore == Vector2.INF or Vector2(c.x, c.y).distance_to(ignore) < 0.05):
			continue
		if ZoneWorld.push_out(p, r, c) != Vector2.ZERO:
			return false
	return true


## Chemin du trottoir au comptoir : dehors, seuil, puis recherche en largeur sur une grille dans la salle.
func _route(it: Dictionary, keeper: Npc) -> PackedVector2Array:
	var out := outward(it.def)
	var gap := door_gap(it)
	var door_in := gap - out * (ZoneWorld.WALL / 2.0 + 0.55)
	var start: Vector2 = it.door_outside + out * 1.6
	if not _free(start):
		start = it.door_outside
	# Place du client : devant le marchand, de l'autre côté du comptoir.
	var face := Vector2.from_angle(keeper.facing)
	var spot := Vector2.INF
	var d := 1.0
	while d <= 3.2:
		var p := keeper.pos2 + face * d
		if it.inner.grow(-0.3).has_point(p) and _free(p, 0.3, keeper.pos2):
			spot = p
			break
		d += 0.1
	if spot == Vector2.INF or not _free(door_in):
		return PackedVector2Array()
	var inner: Rect2 = it.inner
	var cols := int(inner.size.x / GRID)
	var rows := int(inner.size.y / GRID)
	var cell := func(p: Vector2) -> Vector2i:
		return Vector2i(clampi(int((p.x - inner.position.x) / GRID), 0, cols - 1), clampi(int((p.y - inner.position.y) / GRID), 0, rows - 1))
	var center := func(c: Vector2i) -> Vector2:
		return inner.position + (Vector2(c) + Vector2(0.5, 0.5)) * GRID
	var from: Vector2i = cell.call(door_in)
	var to: Vector2i = cell.call(spot)
	var came := {from: from}
	var todo: Array[Vector2i] = [from]
	var head := 0
	while head < todo.size():
		var c: Vector2i = todo[head]
		head += 1
		if c == to:
			break
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + step
			if nb.x < 0 or nb.y < 0 or nb.x >= cols or nb.y >= rows or came.has(nb):
				continue
			if nb != to and not _free(center.call(nb), 0.3, keeper.pos2):
				continue
			came[nb] = c
			todo.append(nb)
	if not came.has(to):
		return PackedVector2Array()
	var cells: Array[Vector2i] = []
	var c := to
	while c != from:
		cells.push_front(c)
		c = came[c]
	# Points du chemin, puis raccourcis en ligne droite quand rien ne gêne.
	var pts: Array[Vector2] = [start, it.door_outside, door_in]
	for k in cells:
		pts.append(center.call(k))
	pts[pts.size() - 1] = spot
	var simple: Array[Vector2] = [pts[0], pts[1], pts[2]]
	var i := 2
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear(pts[i], pts[j], keeper.pos2):
			j -= 1
		simple.append(pts[j])
		i = j
	return PackedVector2Array(simple)


func _clear(a: Vector2, b: Vector2, keeper_pos: Vector2) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.2))
	for i in steps + 1:
		if not _free(a.lerp(b, float(i) / steps), 0.3, keeper_pos):
			return false
	return true


static func _length(path: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, path.size()):
		l += path[i - 1].distance_to(path[i])
	return l


## Point du chemin à la distance s du départ.
static func point_at(path: PackedVector2Array, s: float) -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	s = maxf(0.0, s)
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		if s <= seg:
			return path[i - 1].lerp(path[i], s / maxf(seg, 1e-4))
		s -= seg
	return path[path.size() - 1]


## Jusqu'où le marchand peut aller de chaque côté, le long de son comptoir.
func _stroll_range(keeper: Npc) -> Dictionary:
	var home := keeper.pos2
	var axis := Vector2.from_angle(keeper.facing).orthogonal()
	var reach := {}
	for sgn in [-1.0, 1.0]:
		var l := 0.0
		while l + 0.1 <= STROLL and _free(home + axis * sgn * (l + 0.1), 0.25, home):
			l += 0.1
		reach[sgn] = l
	return {"home": home, "axis": axis, "left": reach[-1.0], "right": reach[1.0], "goal": 0.0, "at": 0.0,
		"t": 2.0 + rng.randf() * 4.0, "turn": 0.0, "facing": keeper.facing}


## Place n de la file (0 = au comptoir), en distance le long du chemin.
func slot_s(shop: Dictionary, n: int) -> float:
	return shop.length - SPACING * n


func shoppers() -> int:
	var total := 0
	for shop in shops:
		total += shop.queue.size()
	return total


func update(delta: float, player_pos: Vector2, player_inside: Variant) -> void:
	for shop in shops:
		var keeper: Npc = shop.keeper
		var open: bool = keeper.visible and keeper.alive and keeper.state == Npc.State.FIXED
		var near: bool = player_pos.distance_to(shop.it.door_outside) < NEAR
		var robbed: bool = keeper.has_meta("hands_up")
		shop.scared = maxf(0.0, float(shop.get("scared", 0.0)) - delta)
		if shop.scared > 0.0 and not robbed:
			# Il est caché derrière son comptoir ; plus personne n'entre.
			open = false
		else:
			if keeper.has_meta("fright") and not robbed:
				npcs.fright.calm(keeper)
			if shop.get("holed", false):
				# Dehors, ça s'est calmé : les clients se relèvent et reprennent la file.
				shop.holed = false
				for n: Npc in shop.queue:
					npcs.fright.calm(n)
		if not keeper.has_meta("fright"):
			_stroll(shop, delta, player_pos, robbed)
		if shop.path.is_empty():
			continue
		if not shop.active and near and open:
			shop.active = true
			_prefill(shop, player_pos, player_inside)
		if player_pos.distance_to(shop.it.door_outside) > AWAY:
			shop.active = false
			for n: Npc in shop.queue.duplicate():
				_dismiss(shop, n)
			continue
		if not shop.active:
			continue
		if robbed or not open:
			for n: Npc in shop.queue:
				if robbed and not n.get_meta("shopper").run:
					# Une arme sort : il sursaute, crie peut-être, puis file.
					npcs.fright.start(n, "alarm", player_pos, Vector2.INF, false, leave.bind(n, true))
				elif not n.has_meta("fright"):
					leave(n, shop.scared > 0.0)
		shop.wait -= delta
		if open and not robbed and near and shop.wait <= 0.0:
			shop.wait = lerpf(ARRIVE.x, ARRIVE.y, rng.randf()) / maxf(crowd, 0.3)
			if shop.queue.size() < _capacity(shop) and shoppers() < MAX_TOTAL:
				var start: Vector2 = shop.path[0]
				# On n'apparaît pas sous les yeux du joueur.
				if start.distance_to(player_pos) > 9.0:
					_add(shop, 0.0)
		_walk_queue(shop, delta, player_pos)


## Une alarme, une explosion : les clients sursautent puis se sauvent, le marchand plonge derrière son comptoir.
## outside : c'est dans la rue ; les clients ne sortent pas se jeter dedans, ils se cachent sur place.
func scare(it: Dictionary, why: String, at: Vector2, seconds := SCARED, outside := false) -> void:
	for shop in shops:
		if not is_same(shop.it, it):
			continue
		var keeper: Npc = shop.keeper
		if keeper.visible and keeper.alive and not keeper.has_meta("hands_up"):
			shop.scared = maxf(float(shop.get("scared", 0.0)), seconds)
			npcs.fright.start(keeper, why, at, Vector2.INF, true)
		for n: Npc in shop.queue:
			if outside:
				npcs.fright.start(n, why, at, Vector2.INF, true)
			else:
				npcs.fright.start(n, why, at, Vector2.INF, false, leave.bind(n, true))
		shop.holed = outside


## Places de la file qui tiennent dans la boutique (sans déborder sur le seuil).
func _capacity(shop: Dictionary) -> int:
	var inside: float = shop.length - _length(PackedVector2Array([shop.path[0], shop.path[1], shop.path[2]]))
	return clampi(int(inside / SPACING) + 1, 1, MAX_QUEUE)


## En arrivant près d'une boutique : il y a déjà du monde (si le joueur ne regarde pas dedans).
func _prefill(shop: Dictionary, player_pos: Vector2, player_inside: Variant) -> void:
	if player_inside != null and player_inside.def.id == shop.it.def.id:
		return
	if player_pos.distance_to(shop.it.door_outside) < 12.0:
		return
	var count := 1 + rng.randi() % 3
	for i in mini(count, _capacity(shop)):
		if shoppers() >= MAX_TOTAL:
			break
		_add(shop, slot_s(shop, i))


func _add(shop: Dictionary, s: float) -> void:
	var n := npcs.add_shopper(point_at(shop.path, s))
	n.set_meta("shopper", {"shop": shops.find(shop), "stage": "in", "s": s, "t": 0.0, "run": false, "side": 0.0})
	n.facing = (point_at(shop.path, s + 0.3) - n.pos2).angle()
	n.glide.snap(n.pos2, n.facing)
	n.model.basis = Basis(Vector3.UP, -n.facing).scaled(Vector3.ONE * n.model.size)
	shop.queue.append(n)


## Le client s'en va (fini, boutique fermée ou peur).
func leave(n: Npc, scared := false) -> void:
	if not n.has_meta("shopper"):
		return
	var v: Dictionary = n.get_meta("shopper")
	if v.stage == "out" and (v.run or not scared):
		return
	v.stage = "out"
	v.run = scared
	if scared:
		n.say(n.pick_line(LINES.scared), 1.8, true)
	var shop: Dictionary = shops[v.shop]
	# Il sort en passant à côté de la file.
	var mid: Vector2 = point_at(shop.path, maxf(0.0, v.s - 0.6))
	var dir: Vector2 = (point_at(shop.path, v.s) - mid).normalized()
	var side := dir.orthogonal() * 0.5
	v.side = 0.5 if _free(n.pos2 + side, 0.25, shop.keeper.pos2) else (-0.5 if _free(n.pos2 - side, 0.25, shop.keeper.pos2) else 0.0)


## Le client quitte la file pour de bon (bousculé, frappé…) : il redevient un passant comme un autre.
func release(n: Npc) -> void:
	if not n.has_meta("shopper"):
		return
	var v: Dictionary = n.get_meta("shopper")
	if v.shop >= 0 and v.shop < shops.size():
		shops[v.shop].queue.erase(n)
	n.remove_meta("shopper")
	n.collision_layer = Npc.LAYER
	n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER


func _dismiss(shop: Dictionary, n: Npc) -> void:
	shop.queue.erase(n)
	npcs.remove(n)


func _walk_queue(shop: Dictionary, delta: float, player_pos: Vector2) -> void:
	var keeper: Npc = shop.keeper
	var place := 0
	for n: Npc in shop.queue.duplicate():
		if n.has_meta("fright") or n.state == Npc.State.KNOCKED:
			place += 1
			continue
		var v: Dictionary = n.get_meta("shopper")
		var before := n.pos2
		if v.stage == "out":
			v.s -= (RUN if v.run else WALK) * delta
			var p: Vector2 = point_at(shop.path, v.s)
			# Pas de pas de côté dehors ni sur le seuil.
			var inside_part := clampf((v.s - _length(PackedVector2Array([shop.path[0], shop.path[1], shop.path[2]]))) / 0.6, 0.0, 1.0)
			var back := (point_at(shop.path, v.s + 0.3) - p).normalized()
			# Il se décale en marchant, pas d'un coup.
			v.slide = move_toward(float(v.get("slide", 0.0)), float(v.side) * inside_part, 2.0 * delta)
			n.pos2 = p + back.orthogonal() * float(v.slide)
			if v.s <= 0.0:
				_to_street(shop, n)
				continue
		else:
			var goal := slot_s(shop, place)
			place += 1
			if v.stage == "pay":
				v.t -= delta
				n.facing = rotate_toward(n.facing, (keeper.pos2 - n.pos2).angle(), 8.0 * delta)
				if v.t <= 0.0:
					keeper.say(keeper.pick_line(LINES.thanks), 2.0)
					leave(n)
				n.vel2 = Vector2.ZERO
				continue
			var next := move_toward(v.s, goal, WALK * delta)
			# On ne marche pas dans le joueur.
			if point_at(shop.path, next + 0.35).distance_to(player_pos) < 0.55 and next > v.s:
				next = v.s
			v.s = next
			n.pos2 = point_at(shop.path, v.s)
			if absf(v.s - shop.length) < 0.02 and v.stage == "in":
				v.stage = "pay"
				v.t = lerpf(PAY.x, PAY.y, rng.randf())
				if rng.randf() < 0.7:
					n.say(n.pick_line(LINES.hello), 2.2)
		var moved := n.pos2 - before
		n.vel2 = moved / maxf(delta, 1e-4)
		if moved.length() > 1e-4:
			n.facing = rotate_toward(n.facing, moved.angle(), 10.0 * delta)
		elif v.stage == "in":
			n.facing = rotate_toward(n.facing, (point_at(shop.path, v.s + 0.4) - n.pos2).angle(), 6.0 * delta)


## Sorti de la boutique : il repart dans la rue comme un passant (ajouté, il s'effacera plus loin).
func _to_street(shop: Dictionary, n: Npc) -> void:
	if world.halls.at(shop.it.door_outside) >= 0:
		# La porte d'une grande salle : il a disparu derrière.
		_dismiss(shop, n)
		return
	var run: bool = n.get_meta("shopper").run
	release(n)
	var node := world.nearest_node(n.pos2, true)
	n.state = Npc.State.FLEE if run else Npc.State.WALK
	n.timer = 3.0
	n.threat = shop.it.door_outside - outward(shop.it.def) * 3.0
	n.target = node.get("id", "")
	n.prev = ""
	if run:
		# Ils sortent en se bousculant : chacun reprend son épaisseur dès que personne ne le touche.
		npcs.street.jostle(n)
		npcs.street.bolt(n, npcs.street.near_danger(n.pos2, n.threat), 7.0)


## Le marchand fait quelques pas le long de son comptoir, se tourne vers ses étagères, revient.
func _stroll(shop: Dictionary, delta: float, player_pos: Vector2, robbed: bool) -> void:
	var keeper: Npc = shop.keeper
	var st: Dictionary = shop.stroll
	if not keeper.visible or keeper.state != Npc.State.FIXED:
		return
	var busy := robbed or player_pos.distance_to(st.home) < 3.2
	var paying: Npc = null
	for n: Npc in shop.queue:
		if n.get_meta("shopper").stage == "pay":
			busy = true
			paying = n
	if robbed:
		# Les mains en l'air : il reste où il est attendu.
		st.at = 0.0
		st.goal = 0.0
	st.t -= delta
	if busy:
		st.goal = 0.0
		st.turn = 0.0
	elif st.t <= 0.0:
		st.t = 3.0 + rng.randf() * 5.0
		var r := rng.randf()
		if r < 0.45:
			st.goal = lerpf(-st.left, st.right, rng.randf())
			st.turn = 0.0
		elif r < 0.7:
			# Il se retourne vers les étagères.
			st.turn = 2.5
		else:
			st.goal = 0.0
			st.turn = 0.0
	var before: float = st.at
	st.at = move_toward(st.at, st.goal, 0.8 * delta)
	keeper.pos2 = st.home + st.axis * st.at
	var step: float = st.at - before
	keeper.vel2 = st.axis * step / maxf(delta, 1e-4)
	st.turn = maxf(0.0, st.turn - delta)
	# Revenu à sa place et occupé (le joueur lui parle, un client paie) : il regarde qui il veut.
	if busy and absf(step) < 1e-4:
		if paying and not robbed:
			keeper.facing = rotate_toward(keeper.facing, (paying.pos2 - keeper.pos2).angle(), 4.0 * delta)
		return
	var want: float = st.facing
	if absf(step) > 1e-4:
		want = (st.axis * signf(step)).angle()
	elif st.turn > 0.0:
		want = st.facing + PI
	keeper.facing = rotate_toward(keeper.facing, want, 7.0 * delta)
