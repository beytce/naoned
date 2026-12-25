class_name MeleeRing
extends RefCounted
## LE CERCLE D'UNE BAGARRE (retour du porteur sur les combats à mains nues) : qui se tient où autour du joueur. Deux
## adversaires au contact au plus, de part et d'autre ; les autres attendent leur tour en retrait. On s'avance pour
## frapper, on recule d'un pas ensuite, on tourne sans quitter l'autre des yeux : personne ne s'agglutine.
## Logique seule ; NpcManager demande la place de chacun à chaque tour. Réglages : data/brawl.gd (RING).

const RING := preload("res://data/brawl.gd").RING
const ARMS := ["fists", "knife", "bat", "wrench"]

var world: ZoneWorld
## Npc → {a : cap vu du joueur, front : au contact}
var _of := {}
## Où l'on se bat (INF : nulle part) : les passants s'en écartent.
var spot := Vector2.INF


func _init(w: ZoneWorld) -> void:
	world = w


## Celui-ci se bat-il au corps à corps ?
static func close_up(n: Npc) -> bool:
	return n.state == Npc.State.FIGHT and String(n.get_meta("arm", "fists")) in ARMS


func update(delta: float, npcs: Array, player: Player) -> void:
	var all: Array[Npc] = []
	if player.vehicle == null and player.alive:
		for n: Npc in npcs:
			if n.state == Npc.State.FIGHT and n.alive and close_up(n) and n.pos2.distance_squared_to(player.pos2) < 196.0:
				all.append(n)
	for n: Variant in _of.keys():
		if not is_instance_valid(n) or not n in all:
			_of.erase(n)
	# (Un adversaire qui accourt encore de loin ne fait pas une bagarre.)
	spot = player.pos2 if all.any(func(n: Npc) -> bool: return n.pos2.distance_squared_to(player.pos2) < 16.0) else Vector2.INF
	if all.is_empty():
		return
	for n in all:
		var a := (n.pos2 - player.pos2).angle()
		if not _of.has(n):
			_of[n] = {"a": a, "front": false}
		elif n.pos2.distance_to(player.pos2) > RING.back + 1.2:
			# Encore loin : il arrive par où il est.
			_of[n].a = a
	# Au contact : ceux qui y sont déjà, puis les plus proches.
	var order := all.duplicate()
	order.sort_custom(func(x: Npc, y: Npc) -> bool:
		return x.pos2.distance_to(player.pos2) - (1.2 if _of[x].front else 0.0) < y.pos2.distance_to(player.pos2) - (1.2 if _of[y].front else 0.0))
	for i in order.size():
		_of[order[i]].front = i < RING.front
	# Seul face au joueur, il tourne vers le côté : de là, la caméra les voit tous les deux.
	# À deux, ils le prennent en tenaille, un de chaque côté.
	var close := all.filter(func(n: Npc) -> bool: return _of[n].front)
	for k in close.size():
		var s: Dictionary = _of[close[k]]
		var side := 0.0 if cos(s.a) >= 0.0 else PI
		if close.size() == 2:
			var o: Dictionary = _of[close[1 - k]]
			var stay := absf(angle_difference(s.a, 0.0)) + absf(angle_difference(o.a, PI))
			var swap := absf(angle_difference(s.a, PI)) + absf(angle_difference(o.a, 0.0))
			side = 0.0 if stay < swap or stay == swap and k == 0 else PI
		var off := angle_difference(s.a, side)
		if absf(off) > RING.off_side:
			s.a += signf(off) * RING.drift * delta
	for i in all.size():
		for j in range(i + 1, all.size()):
			var x: Dictionary = _of[all[i]]
			var y: Dictionary = _of[all[j]]
			var apart: float = RING.apart if x.front and y.front else RING.apart_back
			var gap := angle_difference(x.a, y.a)
			var miss := apart - absf(gap)
			if miss > 0.0:
				var way := signf(gap) if absf(gap) > 0.01 else 1.0
				var go := minf(miss * 0.5, RING.spread * delta) * way
				x.a -= go * (0.4 if x.front and not y.front else 1.0)
				y.a += go * (0.4 if y.front and not x.front else 1.0)


## Où il doit se tenir (INF : tout droit sur le joueur).
func place(n: Npc, player: Player) -> Vector2:
	if not _of.has(n):
		return Vector2.INF
	var s: Dictionary = _of[n]
	var r: float = RING.back
	if s.front:
		r = RING.hit if n.punch_cooldown < RING.step_in else RING.wait
	var at := player.pos2 + Vector2.from_angle(s.a) * r
	if world.blocked(at, Npc.RADIUS) or not world.clear_path(player.pos2, at, 0.1):
		# Un mur : il reste de son côté.
		s.a = (n.pos2 - player.pos2).angle()
		at = player.pos2 + Vector2.from_angle(s.a) * r
	return at


## Son tour de frapper ?
func turn(n: Npc) -> bool:
	return not _of.has(n) or _of[n].front
