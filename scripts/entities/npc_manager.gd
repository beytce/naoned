class_name NpcManager
extends Node3D
## Les passants de la zone : ils marchent sur les trottoirs et réagissent au joueur.
## Blessés, ils fuient ou rendent les coups (les plus courageux) ; morts, la figurine tombe
## et s'efface, et un autre habitant arrive plus tard, loin du regard du joueur.

const GESTURES := preload("res://data/gestures.gd")
const RULES := preload("res://data/rules.gd")

const LINES := {
	"bump": ["Hé !", "Attention !", "Ça va pas ?!", "Pardon ?!", "Oh !", "Regarde devant toi !"],
	"angry": ["Lâche-moi !", "Mais il est fou !", "Arrête ça !"],
	"flee": ["Aaah !", "Au secours !", "Sauve qui peut !", "Au fou !", "Il roule sur le trottoir !"],
	"knocked": ["Aïe !", "Ouille !", "Mon dos !"],
	"horn": ["Oh, ça va !", "Du calme !", "On a entendu !"],
	"robbed": ["Au voleur !", "Ma voiture !", "Rends-moi ça !", "Hé ! C'est à moi !"],
	"witness": ["Au voleur !", "Il vole une voiture !", "Appelez la police !", "Mon Dieu !"],
	"wreck": ["Ma voiture !", "Elle est fichue…", "Tu vas me payer ça !"],
	"hurt": ["Aïe !", "Arrête !", "Au secours !", "Mais t'es malade !"],
	"fight": ["Tu vas voir !", "Viens là !", "Tu l'auras cherché !", "Je vais t'apprendre !"],
	"brawl": ["Une bagarre !", "Arrêtez !", "Appelez la police !", "Oh là là !"],
	"gunfire": ["Il est armé !", "Sauve qui peut !", "Couchez-vous !", "Aaah !"],
	"giveup": ["Pff… T'as de la chance.", "La prochaine fois…", "C'est ça, file !"],
	"police_talk": ["Circulez, il n'y a rien à voir.", "Tout va bien, citoyen ?", "Je vous ai à l'œil.", "On ne traîne pas, on circule."],
	"docker": [
		"Mets un casque, au moins.", "Reste pas sous la grue, petit.", "Marius embauche. Il est devant le bureau.",
		"Vingt ans que je décharge ici. Vingt ans.", "S'ils rasent le Carillon, le port y passera aussi.",
		"Le café du bureau, n'y touche pas.",
	],
	"market": [
		"Goûte-moi ça, ça vient du jardin !", "Trois pour le prix de deux, mais dépêche-toi.",
		"Le maire veut nous mettre dans une galerie marchande. Jamais.", "Tu achètes ou tu tâtes ?",
		"Ce matin il n'y avait plus rien à dix heures.",
	],
	"keeper": [
		"Pas un sou en poche ? Reviens quand tu en auras.",
		"Regarde tant que tu veux, mais ne touche à rien.",
		"Les rayons ne vont pas se vider tout seuls.",
	],
}

const KEEPER_LOOK := {
	"skin": "#ffd9b8", "shirt": "#ff9fb2", "pants": "#7a6c8f", "hair": "#ff9fb2",
	"hair_style": "cap", "scale": 1.0,
}

## Les passants ajoutés en cours de partie ont un numéro à partir d'ici.
const EXTRA_ID := 1000
## Au-delà de cette distance du joueur, un passant ajouté disparaît (hors de l'écran).
const CULL_DISTANCE := 55.0
## Un nouveau passant n'arrive qu'à cette distance du joueur.
const SPAWN_AWAY := 40.0
## Mort : temps à terre, puis temps pour s'effacer.
const BODY_TIME := 4.0
const FADE_TIME := 2.0

## Uniforme des agents : bleu nuit, casquette crème à visière sombre — on les reconnaît de loin, même la nuit.
const POLICE_LOOK: Dictionary = Npc.LOOKS.POLICE

var world: ZoneWorld
## Tirage des visages (gangs).
var world_rng := RandomNumberGenerator.new()
var npcs: Array[Npc] = []
## Qui se tient où autour du joueur, dans une bagarre.
var ring: MeleeRing
const CROWD := preload("res://data/brawl.gd").CROWD
var fright: Fright
## La rue qui réagit (étape 42, lot 2) : coups de feu, arme braquée, quelqu'un à terre ; et ce que disent les passants.
var street: StreetFear
var talk := StreetTalk.new()
## Crimes du joueur ce tour-ci (lus et vidés par le jeu) : [{kind, pos, npc}].
var crimes: Array = []
## Coups du joueur sur des membres de gang (étape 20.8, réputation) : [{gang, killed}], vidé par le jeu.
var gang_hits: Array = []
## Lot D : nuages de fumigène (donné par le jeu) ; les gangs ne voient pas à travers.
var smoke: Smoke = null
var _next_extra := EXTRA_ID
## Part des passants de jour (la nuit, moins de monde dehors).
var crowd := 1.0
## Monde dans le quartier du joueur (`people` des données : la campagne est bien plus calme que la ville).
var density := 1.0
## Pluie 0…1 (météo, étape 18) : parapluies ouverts, on presse le pas.
var rain := 0.0
const UMBRELLA_COLORS := ["#2f3a52", "#7a2f3a", "#2f5a48", "#3a3a3a", "#c9b27a", "#5a4a7a", "#b8433f", "#e8e4da"]
## Places assises sur les bancs : [{pos, facing, approach, nodes (proches, accessibles), taken: Npc}].
var seats: Array = []
## Clients et marchands des boutiques (étape 18 A).
var shop_life: ShopLife
const SIT_SHARE := 0.25
const CHAT_SHARE := 0.18


func _init(w: ZoneWorld) -> void:
	world = w
	name = "Passants"
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var ids: Array = world.nodes.keys()
	ids.sort()
	ids = ids.filter(func(id): return not world.is_rural(world.nodes[id].pos))
	for i in world.zone.npc_count:
		var n: Dictionary = world.nodes[ids[rng.randi() % ids.size()]]
		var p: Vector2 = n.pos + Vector2(rng.randf() - 0.5, rng.randf() - 0.5)
		var npc := Npc.new(i + 1, p, n.links[rng.randi() % n.links.size()])
		npc.prev = n.id
		npcs.append(npc)
		add_child(npc)
	_build_seats()
	# Quelques habitants sont déjà assis au départ.
	var sitters := 0
	for npc in npcs:
		if sitters >= seats.size() / 3 or rng.randf() > 0.3:
			continue
		var i := _free_seat_near(npc.pos2, 1000.0)
		if i >= 0:
			_sit(npc, i, 10.0 + rng.randf() * 30.0)
			sitters += 1
	for it in world.interiors:
		var def: Dictionary = it.def
		if not def.has("keeper"):
			continue
		var k: Dictionary = def.keeper
		var look: Dictionary = k.get("look", KEEPER_LOOK)
		var keeper := Npc.new(900 + npcs.size(), Vector2(k.x, k.y), "", k.name, look)
		keeper.state = Npc.State.FIXED
		keeper.set_meta("interior", def.id)
		if def.has("shop"):
			keeper.set_meta("shop", def.shop)
			keeper.set_meta("shop_name", def.name)
		keeper.facing = deg_to_rad(k.get("facing", 90))
		keeper.collision_layer = 0
		keeper.collision_mask = 0
		npcs.append(keeper)
		add_child(keeper)
	# Le garagiste, devant son atelier.
	var garage: Dictionary = world.zone.get("chop_shop", {})
	if garage.has("keeper"):
		var g: Dictionary = garage.keeper
		var mech := Npc.new(950, Vector2(g.x, g.y), "", g.name, g.get("look", KEEPER_LOOK))
		mech.state = Npc.State.FIXED
		mech.set_meta("garage", true)
		if g.has("contact"):
			mech.set_meta("contact", g.contact)
		mech.facing = deg_to_rad(g.get("facing", 90))
		mech.collision_layer = 0
		mech.collision_mask = 0
		npcs.append(mech)
		add_child(mech)
	for g: Dictionary in world.zone.get("gangs", []):
		for i in int(g.count):
			_add_gang_member(g, Vector2(-1000, -1000), true)
	# Ceux qui proposent des petits boulots.
	for c: Dictionary in world.zone.get("jobs", {}).get("contacts", []):
		var who := Npc.new(960 + npcs.size(), Vector2(c.x, c.y), "", c.name, c.get("look", KEEPER_LOOK))
		who.state = Npc.State.FIXED
		who.set_meta("contact", c.id)
		who.facing = deg_to_rad(c.get("facing", 90))
		who.collision_layer = 0
		who.collision_mask = 0
		npcs.append(who)
		add_child(who)
	# Le receleur (étape 17).
	for c: Dictionary in world.zone.get("fences", []):
		var who := Npc.new(980 + npcs.size(), Vector2(c.x, c.y), "", c.name, c.get("look", KEEPER_LOOK))
		who.state = Npc.State.FIXED
		who.set_meta("fence", c.id)
		who.set_meta("hours", c.get("hours", []))
		who.facing = deg_to_rad(c.get("facing", 90))
		who.collision_layer = 0
		who.collision_mask = 0
		npcs.append(who)
		add_child(who)
	_market_vendors()
	shop_life = ShopLife.new(world, self)
	ring = MeleeRing.new(world)
	fright = Fright.new(world, self)
	street = StreetFear.new(world, self)


## Les marchands du marché : un derrière chaque étal, le matin et l'après-midi.
func _market_vendors() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for p: Dictionary in world.zone.get("props", []):
		if p.type != "stall":
			continue
		var ry := -deg_to_rad(float(p.get("rot", 0.0)))
		var front := Vector2(sin(ry), cos(ry))
		var look := Npc.LOOKS.worker(rng, "apron", ["cap", "sunhat", "beret", "scarf", ""][rng.randi() % 5])
		var who := Npc.new(1900 + npcs.size(), Vector2(p.x, p.y) - front * 0.95, "", "Marchand du marché", look)
		who.state = Npc.State.FIXED
		who.set_meta("market", true)
		who.set_meta("hours", MARKET_HOURS)
		who.facing = front.angle()
		who.collision_layer = 0
		who.collision_mask = 0
		npcs.append(who)
		add_child(who)


const MARKET_HOURS := [7, 19]


## Deux places par banc, chacune reliée aux points de passage proches d'où l'on y va en ligne droite.
func _build_seats() -> void:
	for p: Dictionary in world.zone.get("props", []):
		if p.type == "cafe_table":
			_terrace_seats(p)
			continue
		if p.type != "bench" or p.get("court", false):
			continue
		var ry := -deg_to_rad(p.get("rot", 0.0))
		var front := Vector2(sin(ry), cos(ry))
		var side := Vector2(cos(ry), -sin(ry))
		var c := Vector2(p.x, p.y)
		for lx in [-0.45, 0.45]:
			# On arrive par devant ; sinon (banc face à l'eau) par le bout du banc ou par derrière.
			var near := []
			var approach := Vector2.INF
			for cand: Vector2 in [c + side * lx + front * 0.8, c + side * signf(lx) * 1.35, c + side * lx - front * 0.85]:
				if world.blocked(cand, Npc.RADIUS):
					continue
				near.clear()
				for id in world.nodes:
					var np: Vector2 = world.nodes[id].pos
					if np.distance_to(cand) < 10.0 and _clear_line(np, cand):
						near.append(id)
				if not near.is_empty():
					approach = cand
					break
			if approach == Vector2.INF:
				continue
			seats.append({"pos": c + side * lx + front * 0.05, "facing": front.angle(), "approach": approach,
				"nodes": near, "taken": null})


## Les deux chaises d'une table de terrasse (mêmes places que StreetProps) ; on s'y installe par le
## bout de la table.
func _terrace_seats(p: Dictionary) -> void:
	var ry := -deg_to_rad(float(p.get("rot", 0.0)))
	var c := Vector2(p.x, p.y)
	for sx: float in [-1.0, 1.0]:
		var out := Vector2(sx, 0).rotated(-ry)
		for cand: Vector2 in [c + out * 1.15, c + out * 0.62 + out.orthogonal() * 1.0, c + out * 0.62 - out.orthogonal() * 1.0]:
			if world.blocked(cand, Npc.RADIUS):
				continue
			var near := []
			for id: String in _nodes_around(cand, 9.0):
				if _clear_line(world.nodes[id].pos, cand):
					near.append(id)
			if near.is_empty():
				continue
			seats.append({"pos": c + out * 0.6, "facing": (-out).angle(), "approach": cand, "nodes": near, "taken": null, "terrace": true})
			break


## Une chaise ou un parasol renversé : celui qui y était assis s'en va, la place ne sert plus.
func seat_lost(at: Vector2) -> void:
	for st: Dictionary in seats:
		if st.get("terrace", false) and (st.pos as Vector2).distance_to(at) < 0.5:
			st.broken = true
			if st.taken != null and is_instance_valid(st.taken) and (st.taken as Npc).seat >= 0:
				_flee(st.taken, at, LINES.flee)


func seat_restored(at: Vector2) -> void:
	for st: Dictionary in seats:
		if st.has("broken") and (st.pos as Vector2).distance_to(at) < 0.5:
			st.erase("broken")


func _nodes_around(p: Vector2, r: float) -> Array:
	var out := []
	var cr := ceili(r / ZoneWorld.CELL)
	var cx := floori(p.x / ZoneWorld.CELL)
	var cy := floori(p.y / ZoneWorld.CELL)
	for x in range(cx - cr, cx + cr + 1):
		for y in range(cy - cr, cy + cr + 1):
			for id: String in world._node_cells.get(Vector2i(x, y), []):
				if (world.nodes[id].pos as Vector2).distance_to(p) < r:
					out.append(id)
	return out


## Part des passants qui arrivent dans le voisinage déjà installés (terrasse, banc).
const SEATED_SHARE := 0.34


## Assoit un passant qui vient d'arriver à une place libre entre min_d et max_d du joueur.
func _seat_somewhere(n: Npc, player_pos: Vector2, min_d: float, max_d: float) -> bool:
	if rain > 0.25 or crowd < 0.4 or n.rng.randf() > SEATED_SHARE:
		return false
	var start := n.rng.randi() % maxi(1, seats.size())
	for k in seats.size():
		var i := (start + k) % seats.size()
		var st: Dictionary = seats[i]
		var d: float = (st.pos as Vector2).distance_to(player_pos)
		if st.taken == null and not st.has("broken") and d >= min_d and d <= max_d:
			_leave_seat(n)
			_sit(n, i, 25.0 + n.rng.randf() * 60.0)
			return true
	return false


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var steps := int(ceil(a.distance_to(b) / 0.3))
	for k in steps + 1:
		if world.blocked(a.lerp(b, float(k) / maxf(1.0, steps)), Npc.RADIUS * 0.9):
			return false
	return true


## Place libre la plus proche (distance max dist), -1 sinon.
func _free_seat_near(p: Vector2, dist: float, from_node := "") -> int:
	var best := -1
	for i in seats.size():
		var st: Dictionary = seats[i]
		if st.taken != null or st.has("broken") or (from_node != "" and not st.nodes.has(from_node)):
			continue
		var d: float = st.approach.distance_to(p)
		if d < dist:
			dist = d
			best = i
	return best


func _sit(n: Npc, i: int, seconds: float) -> void:
	var st: Dictionary = seats[i]
	st.taken = n
	n.seat = i
	n.state = Npc.State.SIT
	n.timer = seconds
	_slide(n, st.pos, st.facing)
	n.pos2 = st.pos
	n.facing = st.facing
	n.vel2 = Vector2.ZERO
	# Il ne se cogne plus au banc, mais reste touchable (coups, balles, voitures).
	n.collision_mask = 0


## Il change de place d'un coup pour le jeu ; à l'écran, il fait les deux pas (HandWork).
func _slide(n: Npc, to: Vector2, facing: float) -> void:
	# (Depuis l'endroit où on le voit : le dessin a un ou deux tours de retard sur le jeu.)
	var gap := (n.glide.pos if n.seen else n.pos2) - to
	if not n.seen or gap.length() > 1.9:
		n.slip_t = 1.0
		return
	n.slip = Vector3(gap.x, gap.y, angle_difference(facing, n.facing))
	# Sa place change d'un coup : c'est ce glissement qui l'y mène, pas le lissage des mouvements.
	n.glide.snap(to, facing)
	n.slip_t = 0.0


## Quitte son banc (fin de pause, ou dérangé : coup, voiture, fuite).
func _leave_seat(n: Npc) -> void:
	if n.seat < 0 or n.seat >= seats.size():
		n.seat = -1
		return
	var st: Dictionary = seats[n.seat]
	if st.taken == n:
		st.taken = null
	if n.collision_mask == 0:
		_slide(n, st.approach, n.facing)
		n.pos2 = st.approach
		n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER
	n.seat = -1


## Un passant libre pour faire une pause (ni agent, ni gang, ni conducteur descendu, ni personnage).
## Une scène se joue là (imprévu, inconnu qui parle) : les passants font demi-tour au lieu de la traverser.
var stage := Vector2.INF
const STAGE_ROOM := 3.4
## Pendant une course : les liaisons « a|b » qui traversent la piste. Personne ne s'y engage.
var barred := {}


func _give_room(n: Npc, around: Vector2, room: float) -> void:
	var off := n.pos2 - around
	if off.length_squared() > room * room or not world.nodes.has(n.target) or not world.nodes.has(n.prev):
		return
	var way: Vector2 = world.nodes[n.target].pos - n.pos2
	if way.dot(off) < 0.0 and way.length() > 0.5:
		var back := n.prev
		n.prev = n.target
		n.target = back


## On se bat à côté de lui : il sursaute et s'écarte ; plus loin, il fait demi-tour.
func _shy_away(n: Npc) -> void:
	var d := n.pos2.distance_to(ring.spot)
	if d > CROWD.near:
		if n.state == Npc.State.WALK:
			_give_room(n, ring.spot, CROWD.room)
		return
	n.model.hands().begin("startle")
	_flee(n, ring.spot, LINES.brawl if n.rng.randf() < 0.5 else [], CROWD.run)


func _idler(n: Npc) -> bool:
	return not n.police and not n.extra and not n.has_meta("gang") and not n.has_meta("talk_lines") and n.alive and not n.has_meta("heist_guard")


## Un membre de gang, sur un chemin de son territoire (loin du joueur, sauf au départ).
func _add_gang_member(g: Dictionary, player_pos: Vector2, initial := false) -> Npc:
	var turf := Rect2(g.area.x, g.area.y, g.area.w, g.area.h)
	var ids: Array = world.nodes.keys().filter(func(id): return turf.has_point(world.nodes[id].pos))
	if ids.is_empty():
		return null
	ids.sort()
	for k in 12:
		var node: Dictionary = world.nodes[ids[(randi() if not initial else (k * 7 + gang_count(g.id) * 13)) % ids.size()]]
		if not initial and node.pos.distance_to(player_pos) < SPAWN_AWAY:
			continue
		_next_extra += 1
		var look := Npc.LOOKS.member(world_rng, Npc.LOOKS.GANGS.get(String(g.id), g.look))
		var inside: Array = node.links.filter(func(l): return turf.has_point(world.nodes[l].pos))
		if inside.is_empty():
			continue
		var n := Npc.new(_next_extra, node.pos, inside[0], g.name, look)
		n.prev = node.id
		n.brave = true
		n.set_meta("gang", g.id)
		# Lot D : son arme, selon son numéro.
		var arms: Array = RULES.GANG_ARMS.get(String(g.id), ["fists"])
		n.set_meta("arm", String(arms[n.id_number() % arms.size()]))
		n.set_meta("turf", turf)
		n.set_meta("talk_lines", g.talk)
		n.set_meta("defend", g.get("defend", LINES.fight))
		npcs.append(n)
		add_child(n)
		return n
	return null


func gang_count(id: String) -> int:
	return npcs.filter(func(n): return n.alive and n.has_meta("gang") and n.get_meta("gang") == id).size()


func contact(id: String) -> Npc:
	for n in npcs:
		if n.has_meta("contact") and n.get_meta("contact") == id:
			return n
	return null


## Quelqu'un qui doit de l'argent : il se promène loin du joueur. lines : ce qu'il répond.
func add_debtor(player_pos: Vector2, who: String, lines: Array) -> Npc:
	var ids: Array = world.nodes.keys()
	ids.shuffle()
	for id in ids:
		var node: Dictionary = world.nodes[id]
		if node.pos.distance_to(player_pos) < 32.0 or not world.in_city(node.pos):
			continue
		_next_extra += 1
		var n := Npc.new(_next_extra, node.pos, node.links[randi() % node.links.size()], who)
		n.prev = node.id
		n.brave = false
		n.set_meta("talk_lines", lines)
		npcs.append(n)
		add_child(n)
		return n
	return null


## Quelqu'un que cherche une mission (étape 20.7) : il apparaît sur le point de rue le plus proche
## de « at » et s'y promène. Il ne se défend pas, il s'enfuit.
func add_target(at: Vector2, who: String, look: Dictionary) -> Npc:
	var best := ""
	var bd := INF
	for id in world.nodes:
		var d: float = world.nodes[id].pos.distance_to(at)
		if d < bd:
			bd = d
			best = id
	if best == "":
		return null
	var node: Dictionary = world.nodes[best]
	_next_extra += 1
	var full: Dictionary = Npc.random_look(RandomNumberGenerator.new())
	full.merge(look, true)
	var n := Npc.new(_next_extra, node.pos, node.links[0] if not node.links.is_empty() else best, who, full)
	n.prev = node.id
	n.brave = false
	n.set_meta("talk_lines", ["Qu'est-ce que tu me veux ?", "Laisse-moi tranquille."])
	n.set_meta("mission", true)
	npcs.append(n)
	add_child(n)
	return n


func garage_keeper() -> Npc:
	for n in npcs:
		if n.has_meta("garage"):
			return n
	return null


func keeper_of(interior: Dictionary) -> Npc:
	for n in npcs:
		# Plusieurs guichetiers portent le même nom : on reconnaît le sien à sa boutique.
		if n.state == Npc.State.FIXED and n.get_meta("interior", "") == interior.def.id:
			return n
	return null


## Le passant le plus proche à portée de parole.
func nearest_talkable(p: Vector2, range_m := 1.8) -> Npc:
	var best: Npc = null
	var bd := range_m
	for n in npcs:
		if n.busy() or not n.visible:
			continue
		# Le marchand se parle par-dessus son comptoir : un peu plus loin.
		var d := n.pos2.distance_to(p) - (1.4 if n.state == Npc.State.FIXED else 0.0)
		if d < bd:
			bd = d
			best = n
	return best


func talk_to(n: Npc, player_pos: Vector2) -> void:
	n.turn_to = player_pos
	if n.state == Npc.State.SHOP or n.state == Npc.State.BUS:
		n.say(talk.line(), 3.0, true)
		return
	if n.state == Npc.State.FIXED:
		var fixed_lines: Array = ChopShop.LINES.talk if n.has_meta("garage") else (LINES.market if n.has_meta("market") else LINES.keeper)
		n.say(n.pick_line(n.get_meta("talk_lines", fixed_lines)), 3.0, true)
		return
	n.state = Npc.State.TALK
	n.timer = 3.0
	n.vel2 = Vector2.ZERO
	if n.has_meta("talk_lines") or n.police:
		n.say(n.pick_line(n.get_meta("talk_lines", LINES.police_talk)), 3.2, true)
	else:
		n.say(talk.line(), 3.4, true)


## Un passant tranquille à plus de CALM_AWAY m du joueur ne vit qu'un tour sur trois (il fait alors trois
## pas d'un coup) : la foule est plus dense sans peser davantage sur la machine.
const CALM := [Npc.State.WALK, Npc.State.IDLE, Npc.State.SIT, Npc.State.CHAT]
const CALM_AWAY := 38.0
var _tick := 0


## Renvoie les coups portés au joueur ce tour-ci : [{npc}].
func update(frame_delta: float, player: Player, vehicles: Array[Vehicle], horn: bool) -> Array:
	var delta := frame_delta
	_tick += 1
	var car: Vehicle = player.driven
	var events := []
	shop_life.crowd = crowd
	shop_life.update(delta, player.pos2, world.interior_at(player.pos2))
	_rolling.clear()
	for v in vehicles:
		if absf(v.speed) >= 2.0:
			_rolling.append(v)
	ring.update(delta, npcs, player)
	fright.update(delta)
	street.update(delta, player, vehicles)
	talk.update(delta)
	for n: Npc in npcs.duplicate():
		if n.has_meta("shopper") and n.state != Npc.State.SHOP:
			shop_life.release(n)
		# (Le passant d'avant a pu rattraper plusieurs tours : chacun repart de la vraie durée de celui-ci.)
		delta = frame_delta
		if n.doll or n.state == Npc.State.KNOCKED or n.state == Npc.State.DEAD:
			_collapse(n, delta)
		if n.state == Npc.State.DEAD:
			_update_body(n, delta)
			continue
		n.catch_up = 1.0
		if n.state in CALM and not n.police and (_tick + n.id_number()) % 3 != 0 \
				and (not n.seen or n.pos2.distance_squared_to(player.pos2) > CALM_AWAY * CALM_AWAY):
			n.lag += frame_delta
			n.skipped += 1
			continue
		if n.skipped > 0:
			delta += n.lag
			n.catch_up = 1.0 + n.skipped
			n.lag = 0.0
			n.skipped = 0
		if n.bubble_time > 0:
			n.bubble_time -= delta
			if n.bubble_time <= 0:
				n.bubble_text = ""
		n.say_cooldown = maxf(0.0, n.say_cooldown - delta)
		if n.turn_to != Vector2.INF:
			var to := (n.turn_to - n.pos2).angle()
			n.facing = rotate_toward(n.facing, to, PI / GESTURES.TURN * delta)
			if absf(angle_difference(n.facing, to)) < 0.02 or n.busy():
				n.turn_to = Vector2.INF
		n.bump_cooldown = maxf(0.0, n.bump_cooldown - delta)
		if n.bump_cooldown == 0:
			n.bump_count = 0
		if n.state == Npc.State.FIXED:
			if not n.visible or n.pos2.distance_squared_to(player.pos2) > 8100.0:
				continue
			n.model.expression = "fear" if n.has_meta("hands_up") or n.has_meta("fright") else ""
			n.model.animate(n.shown_speed(delta), delta, 0.0, 0.0, n.has_meta("hands_up"))
			continue
		if n.seat >= 0 and n.state != Npc.State.SIT and n.state != Npc.State.SEEK:
			_leave_seat(n)
		if n.chat_with and n.state != Npc.State.CHAT:
			n.chat_with = null
		# Les gardes des casses (Heists) sont menés à part, sauf quand ils sont à terre.
		if n.state != Npc.State.CHASE and (not n.has_meta("heist_guard") or n.state == Npc.State.KNOCKED):
			_perceive(n, car, horn)
			if ring.spot != Vector2.INF and n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.SEEK] and _idler(n) and not n.provoked and not n.has_meta("calling"):
				_shy_away(n)
			_think(n, delta, player)
			if n.state in [Npc.State.SHOP, Npc.State.WORK, Npc.State.BUS]:
				pass
			elif n.state == Npc.State.SIT:
				n.vel2 = Vector2.ZERO
				n.facing = seats[n.seat].facing
			else:
				_move(n, delta, player)
		if n.state != Npc.State.SIT:
			_contacts(n, player)
		if n.state == Npc.State.FIGHT:
			_fight(n, delta, player, events)
		if not n.seen:
			n.stagger = maxf(0.0, n.stagger - delta)
			n.model.sit = 1.0 if n.state == Npc.State.SIT or n.has_meta("seated") else 0.0
			continue
		var speed := n.shown_speed(delta) if n.state != Npc.State.KNOCKED else 0.0
		# Il s'assoit une fois au bord du banc, pas en chemin.
		n.model.sit = move_toward(n.model.sit, 1.0 if (n.state == Npc.State.SIT and n.slip_t > 0.6) or n.has_meta("seated") else 0.0, delta * 4.0)
		if n.slip_t < 0.7:
			speed = maxf(speed, 1.3)
		n.model.phone_out = n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.SEEK, Npc.State.SIT, Npc.State.BUS]
		# Sous la pluie, six passants sur dix ouvrent leur parapluie.
		var brolly := rain > 0.25 and _idler(n) and n.id_number() % 10 < 6 \
			and n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.SEEK, Npc.State.TALK]
		if brolly or n.model._umbrella:
			n.model.set_umbrella(brolly, Color(UMBRELLA_COLORS[n.id_number() % UMBRELLA_COLORS.size()]))
		var wave := 0.0
		if n.state == Npc.State.CHAT and int(n.timer / 1.6) % 2 == (n.id_number() % 2) and n.model.gestures().idle():
			# Celui qui parle fait des gestes.
			n.model.acts.say(n.id_number() + int(n.timer))
		_on_the_phone(n, delta)
		if street.hands_up(n) or n.has_meta("raised"):
			_put_hands_up(n, delta)
		var tilt := n.tumble
		if n.stagger > 0.0:
			# Il titube : la figurine penche d'un côté puis de l'autre.
			n.stagger -= delta
			tilt += sin(n.stagger * 14.0) * 0.28 * minf(1.0, n.stagger * 2.0)
		n.model.expression = street.face(n) if n.state == Npc.State.FLEE else ("angry" if n.state in [Npc.State.FIGHT, Npc.State.CHASE] else ("ko" if n.state == Npc.State.KNOCKED else String(n.get_meta("mood", ""))))
		n.model.animate(speed, delta, _floored(n, delta), wave, n.has_meta("hands_up") and n.state == Npc.State.WORK, tilt)
		n.model.shuffle = false
	return events


## Il tombe sous nos yeux : son corps obéit à la physique (Ragdoll) et le personnage suit son bassin. Hors de l'écran, ou
## pour un simple faux pas, il tombe comme avant.
func _collapse(n: Npc, delta: float) -> void:
	var life := n.model.life
	if n.doll and (life == null or life.doll() != n.doll):
		# Debout.
		n.doll = null
	var down := n.state == Npc.State.KNOCKED or n.state == Npc.State.DEAD
	if n.doll and not n.seen and not down:
		# Relevé hors de l'écran.
		life.tumbling.doll = null
		n.model.press(Vector3(NAN, 0, 0))
		life.lying = 0.0
		life.rising = false
		n.doll = null
	if n.doll == null or n.doll.rising and down and n.timer > FALLS.LEAST:
		if not down or not n.seen or not n.visible or n.model.role == "" or not n.model.is_inside_tree() or n.has_meta("no_fall"):
			return
		if n.state == Npc.State.KNOCKED and n.timer < FALLS.LEAST or life and life.lying > 0.5 and n.doll == null:
			return
		if npcs.reduce(func(sum: int, o: Npc) -> int: return sum + (1 if o.doll and o.doll.awake else 0), 0) >= FALLS.MOST:
			return
		# Il vient d'apparaître (motard, conducteur tiré dehors) : sa figurine n'a pas encore été posée au sol.
		var floor_y := n.ground(world) + 0.05
		if absf(n.model.position.y - floor_y - n.air) > 0.5:
			n.glide.snap(n.pos2, n.facing)
			n.model.position = Vector3(0, floor_y + n.air, 0)
			n.model.basis = Basis(Vector3.UP, -n.facing).scaled(Vector3.ONE * n.model.size)
		n.doll = n.model.vital().collapse(Vector3(n.vel2.x, maxf(0.0, n.vy), n.vel2.y), n.struck if n.struck != "" else "fist", Vector3.ZERO, n.ground(world) + 0.05, n.state == Npc.State.DEAD)
		n.doll.level = n.deck_y
		n.struck = ""
	n.doll.limp = n.state == Npc.State.DEAD
	n.doll.step(delta)
	if n.doll.thud > 0.0:
		thuds.append([n.pos2, n.doll.thud])
		n.doll.thud = 0.0


const FALLS := preload("res://data/falls.gd")
## Corps qui viennent de heurter le sol : [où, à quelle vitesse] (le jeu en fait un bruit et de la poussière).
var thuds := []


## Les habitants refaits (« role ») plient les genoux, tombent, puis se relèvent d'une main (FigureLife) ; debout pile
## quand ils reprennent la main. Les autres basculent d'un bloc, comme avant.
func _floored(n: Npc, delta: float) -> float:
	if n.model.role == "":
		return n.fall
	var life := n.model.vital()
	life.calm = not n.busy()
	var k := life.floor_step(delta, n.state == Npc.State.KNOCKED, INF if n.air > 0.0 or absf(n.tumble) > 0.01 else n.timer, n.busy())
	if not is_nan(life.new_heading):
		# À plat ventre ou sur le dos, il se relève dans le sens où il est couché.
		n.facing = life.new_heading
		life.new_heading = NAN
		n.glide.snap(n.pos2, n.facing)
		n.model.basis = Basis(Vector3.UP, -n.facing).scaled(Vector3.ONE * n.model.size)
	return k


## Braqué, il lève les mains (le geste de l'arrestation), et les rabaisse quand c'est fini.
func _put_hands_up(n: Npc, delta: float) -> void:
	var a := n.model.gestures()
	var up := street.hands_up(n)
	n.set_meta("raised", true)
	a.wide = 1.0
	a.raised = move_toward(a.raised, 1.0 if up else 0.0, delta / (0.22 if up else 0.18))
	if not up and a.raised <= 0.0:
		n.remove_meta("raised")
		a.wide = 0.0


## Un témoin qui appelle la police porte son téléphone à l'oreille ; bousculé, il le lâche.
var dropped_phones: Array[Vector3] = []


func _on_the_phone(n: Npc, delta: float) -> void:
	var on := n.has_meta("calling") and n.state != Npc.State.KNOCKED and not street.held(n)
	if not on and (n.model.acts == null or n.model.acts.calling <= 0.0):
		return
	var a := n.model.gestures()
	if n.state == Npc.State.KNOCKED:
		var at := a.hang_up()
		if at != Vector3.INF:
			dropped_phones.append(at)
		return
	a.calling = move_toward(a.calling, 1.0 if on else 0.0, delta / GESTURES.PHONE)
	n.model.phone_out = false


## Mort : la figurine glisse un peu, reste à terre, puis s'efface et disparaît.
func _update_body(n: Npc, delta: float) -> void:
	n.dead_time += delta
	n.fall = minf(1.0, n.fall + delta * 5.0)
	if Flight.step(n, delta):
		n.vel2 *= exp(-0.4 * delta)
	else:
		n.vel2 *= exp(-6.0 * delta)
	if n.doll:
		n.vel2 = n.doll.lead(n.pos2, delta)
	n.position += Vector3(n.vel2.x, 0, n.vel2.y) * delta
	n.model.animate(0, delta, n.fall if n.model.role == "" else n.model.vital().floor_step(delta, true, INF, false), 0.0, false, n.tumble)
	if n.has_meta("kept"):
		# Une ambulance est en route : il l'attend (RescueSide lève l'attente).
		n.dead_time = minf(n.dead_time, BODY_TIME)
	if n.dead_time > BODY_TIME:
		n.model.set_alpha(clampf(1.0 - (n.dead_time - BODY_TIME) / FADE_TIME, 0, 1))
	if n.dead_time > BODY_TIME + FADE_TIME:
		npcs.erase(n)
		n.queue_free()


## Se battre contre le joueur : s'approcher, frapper, abandonner s'il s'éloigne ou monte en voiture.
func _fight(n: Npc, delta: float, player: Player, events: Array) -> void:
	n.punch_cooldown = maxf(0.0, n.punch_cooldown - delta)
	var arm := String(n.get_meta("arm", "fists"))
	var at := player.vehicle.pos2 if player.vehicle else player.pos2
	var d := n.pos2.distance_to(at)
	# Armé d'un pistolet, il ne lâche pas un joueur en voiture tant qu'il est proche.
	var keeps := arm == "pistol" and player.vehicle != null and d < RULES.GANG_CAR_CHASE
	# (Un garde de la maison ne renonce pas tant que l'intrus est dans la salle.)
	var far: float = RULES.GANG_CAR_CHASE if arm == "pistol" else (RULES.HALL_CHASE if world.halls.at(n.pos2) >= 0 else 14.0)
	if (player.vehicle and not keeps) or d > far or n.timer <= 0 or not player.alive:
		n.say(n.pick_line(LINES.giveup), 2.0, true)
		n.provoked = false
		n.model.set_weapon("")
		_flee(n, player.pos2, [], 2.0)
		return
	n.model.set_weapon(arm if arm != "fists" else "")
	var sees := world.clear_path(n.pos2, at, 0.05) and (smoke == null or not smoke.blocks(n.pos2, at))
	match arm:
		"pistol":
			var pg: Dictionary = RULES.GANG_PISTOL
			if sees and d < float(pg.range) and d > 2.0 and n.punch_cooldown <= 0 and ViewFrame.holds(at, n.pos2):
				n.punch_cooldown = float(pg.cooldown) * (0.8 + n.rng.randf() * 0.4)
				n.facing = (at - n.pos2).angle()
				var hit: bool = n.rng.randf() < float(pg.chance) * (1.0 if player.vehicle else player.exposure(n.pos2))
				if hit:
					if player.vehicle:
						player.vehicle.shot(float(pg.car_damage))
					else:
						player.hurt(float(pg.damage))
				var miss := Vector2(n.rng.randf() - 0.5, n.rng.randf() - 0.5) * 3.0
				n.model.attack("gun")
				events.append({"npc": n, "kind": "shot", "from": n.pos2, "to": at if hit else at + miss, "hit": hit and player.vehicle == null})
				return
		"taser":
			var tz: Dictionary = RULES.GANG_TASER
			if sees and player.vehicle == null and d < float(tz.range) and d > 1.5 and n.punch_cooldown <= 0 and player.stun_time <= 0:
				n.punch_cooldown = float(tz.cooldown)
				n.facing = (at - n.pos2).angle()
				var hit: bool = n.rng.randf() < float(tz.chance) * player.exposure(n.pos2)
				if hit:
					player.stun_time = float(tz.stun)
					player.stunned_by = "taser"
				events.append({"npc": n, "kind": "zap", "from": n.pos2, "to": at, "hit": hit})
				return
	if player.vehicle == null and d < MeleeRing.RING.reach and n.punch_cooldown <= 0 and ring.turn(n) and n.air <= 0.0:
		n.punch_cooldown = RULES.NPC_PUNCH_COOLDOWN
		n.model.attack("melee")
		events.append({"npc": n, "kind": "punch", "damage": RULES.NPC_PUNCH * float(RULES.GANG_MELEE.get(arm, 1.0))})


## Un conducteur descend (ou est sorti) de sa voiture et s'enfuit en criant.
## pulled : tiré dehors par le joueur (il tombe d'abord).
func add_driver(p: Vector2, look: Dictionary, threat: Vector2, lines: Array, pulled: bool) -> Npc:
	_next_extra += 1
	var n := Npc.new(_next_extra, p, "", "Conducteur", look)
	n.extra = true
	n.facing = (p - threat).angle()
	n.threat = threat
	n.provoked = pulled
	if pulled:
		n.state = Npc.State.KNOCKED
		n.timer = 0.8
		n.vel2 = (p - threat).normalized() * 3.0
		n.say(n.pick_line(lines), 2.0, true)
	else:
		_flee(n, threat, lines, 4.0)
	npcs.append(n)
	add_child(n)
	return n


## Un client de boutique (mené par ShopLife) : il ne bouscule personne en faisant la queue.
func add_shopper(p: Vector2) -> Npc:
	_next_extra += 1
	var n := Npc.new(_next_extra, p, "", "Client")
	n.extra = true
	n.state = Npc.State.SHOP
	n.collision_layer = 0
	n.collision_mask = 0
	npcs.append(n)
	add_child(n)
	return n


## Un docker (mené par PortLife tant qu'il est au travail).
func add_worker(p: Vector2, look: Dictionary, who: String) -> Npc:
	_next_extra += 1
	var n := Npc.new(_next_extra, p, "", who, look)
	n.extra = true
	n.state = Npc.State.WORK
	n.set_meta("worker", true)
	n.set_meta("talk_lines", LINES.docker)
	npcs.append(n)
	add_child(n)
	return n


## Quelqu'un qui prend le bus ou en descend (mené par BusLine tant qu'il est dans l'état BUS).
func add_traveller(p: Vector2, look := {}) -> Npc:
	_next_extra += 1
	var n := Npc.new(_next_extra, p, "", "Passant", look)
	n.extra = true
	n.state = Npc.State.BUS
	n.collision_mask = 0
	npcs.append(n)
	add_child(n)
	return n


## Retire un personnage ajouté.
func remove(n: Npc) -> void:
	npcs.erase(n)
	n.queue_free()


## Un agent de police. extra : arrivé en renfort (il repart une fois la poursuite finie).
func add_officer(p: Vector2, seed_value: int, extra_unit: bool, look := POLICE_LOOK, who := "Agent") -> Npc:
	var n := Npc.new(seed_value, p, "", who, Npc.LOOKS.officer(seed_value, look))
	n.police = true
	n.brave = true
	n.extra = extra_unit
	n.walk_speed = 1.3
	var node := world.nearest_node(p, true)
	n.target = node.id
	npcs.append(n)
	add_child(n)
	return n


## Remet un agent en patrouille (fin de poursuite).
func back_to_patrol(n: Npc) -> void:
	if not n.alive:
		return
	n.state = Npc.State.WALK
	n.provoked = false
	n.target = world.nearest_node(n.pos2, true).id
	n.prev = ""


## Les passants qui voient ou entendent la scène prennent peur, chacun à sa façon (StreetFear).
## kind : « shot », « blast », ou « fuss » (vol, bagarre, choc).
func alarm(at: Vector2, radius: float, lines: Array, kind := "fuss") -> void:
	street.heard(at, kind, radius, lines if kind == "fuss" else [])
	_gather_round(at, radius)


## Trop loin pour avoir peur, assez près pour voir : quelques passants s'arrêtent et regardent (étape 40).
func _gather_round(at: Vector2, radius: float) -> void:
	var left: int = GESTURES.CURIOUS_MAX
	for n in npcs:
		if left <= 0:
			return
		if not n.seen or n.state != Npc.State.WALK or not _idler(n) or n.has_meta("calling") or street.has(n):
			continue
		var d := n.pos2.distance_to(at)
		if d < maxf(radius, GESTURES.CURIOUS[0]) or d > GESTURES.CURIOUS[1]:
			continue
		n.state = Npc.State.IDLE
		n.timer = n.rng.randf_range(GESTURES.CURIOUS_FOR[0], GESTURES.CURIOUS_FOR[1])
		n.turn_to = at
		n.set_meta("curious", true)
		left -= 1


## Retire les passants ajoutés partis loin du joueur (ils ont quitté le quartier).
## La ville est grande : les habitants vivent autour du joueur. Un passant à plus de RECYCLE_AWAY
## revient près de lui (entre SPAWN_AWAY et NEAR_MAX, hors de sa vue).
const RECYCLE_AWAY := 110.0
const NEAR_MAX := 75.0


## Un point de chemin entre min_d et max_d de p (au hasard), {} s'il n'y en a pas.
func _node_near(p: Vector2, min_d: float, max_d: float) -> Dictionary:
	var found := []
	var r := ceili(max_d / ZoneWorld.CELL)
	var cx := floori(p.x / ZoneWorld.CELL)
	var cy := floori(p.y / ZoneWorld.CELL)
	for x in range(cx - r, cx + r + 1):
		for y in range(cy - r, cy + r + 1):
			for id: String in world._node_cells.get(Vector2i(x, y), []):
				var node: Dictionary = world.nodes[id]
				var d: float = node.pos.distance_to(p)
				if d >= min_d and d <= max_d and not node.links.is_empty() and not barred.has(node.id) and not (min_d >= SPAWN_AWAY and ViewFrame.shows(node.pos)):
					found.append(node)
	return {} if found.is_empty() else found[randi() % found.size()]


## Vers où partir d'un point de chemin, au hasard ; jamais à travers une course.
func _way_from(node: Dictionary) -> String:
	var ways: Array = node.links if barred.is_empty() else node.links.filter(func(l: String) -> bool: return not barred.has(node.id + "|" + l))
	return ways[randi() % ways.size()] if not ways.is_empty() else String(node.id)


## Pose un passant sur un point de chemin, en marche vers un voisin.
func _move_to(n: Npc, node: Dictionary) -> void:
	_leave_seat(n)
	if n.chat_with != null and is_instance_valid(n.chat_with):
		n.chat_with.chat_with = null
	n.chat_with = null
	n.pos2 = node.pos + Vector2(randf() - 0.5, randf() - 0.5)
	n.prev = node.id
	n.target = _way_from(node)
	n.state = Npc.State.WALK
	n.timer = 0.0
	n.vel2 = Vector2.ZERO


## Au chargement : les habitants se rassemblent autour du joueur.
## Répartis le long des chemins ; là où il n'y en a guère (un sentier de calanque), il en vient peu, jamais un paquet.
func gather(player_pos: Vector2) -> void:
	var there := PackedVector2Array()
	for n: Npc in npcs:
		if n.pos2.distance_to(player_pos) < NEAR_MAX * 1.5:
			there.append(n.pos2)
	for n: Npc in _regulars():
		if n.pos2.distance_to(player_pos) <= NEAR_MAX:
			continue
		for k in 5:
			var node := _node_near(player_pos, 6.0, NEAR_MAX)
			if node.is_empty():
				return
			var next: String = node.links[randi() % node.links.size()]
			var q: Vector2 = (node.pos as Vector2).lerp(world.nodes[next].pos, randf()) + Vector2(randf() - 0.5, randf() - 0.5)
			if barred.has(node.id + "|" + next) or world.blocked(q, 0.3) or Array(there).any(func(o: Vector2) -> bool: return o.distance_squared_to(q) < 7.0):
				continue
			_move_to(n, node)
			n.pos2 = q
			n.target = next
			_seat_somewhere(n, player_pos, 4.0, NEAR_MAX)
			there.append(n.pos2)
			break


func cull(player_pos: Vector2) -> void:
	_replenish(player_pos)
	# Les passants trop loin reviennent près du joueur (quelques-uns à chaque fois).
	var moved := 0
	for n: Npc in _regulars():
		if moved >= 4:
			break
		if n.busy() or n.state == Npc.State.BUS or n.has_meta("talk_lines") or n.pos2.distance_to(player_pos) <= RECYCLE_AWAY:
			continue
		var node := _node_near(player_pos, SPAWN_AWAY, NEAR_MAX)
		if node.is_empty():
			break
		_move_to(n, node)
		_seat_somewhere(n, player_pos, SPAWN_AWAY, NEAR_MAX)
		moved += 1
	var extra_regulars := _regulars().size() - _crowd_target()
	for n: Npc in npcs.duplicate():
		if n.busy() or n.state == Npc.State.BUS or n.has_meta("shopper") or n.has_meta("worker") or n.pos2.distance_to(player_pos) <= CULL_DISTANCE:
			continue
		# La nuit tombe : des habitants rentrent chez eux (loin des yeux du joueur).
		var home := extra_regulars > 0 and _regulars().has(n) and not n.has_meta("talk_lines")
		if n.extra or home:
			if home:
				extra_regulars -= 1
			npcs.erase(n)
			n.queue_free()


func _regulars() -> Array:
	return npcs.filter(func(n): return not n.extra and not n.police and n.state != Npc.State.FIXED and n.alive and not n.has_meta("gang") and not n.has_meta("heist_guard"))


func _crowd_target() -> int:
	return maxi(2, int(round(float(world.zone.npc_count) * crowd * density)))


## Montre ou cache un personnage fixe (marchand ou contact hors de ses horaires).
func set_present(n: Npc, present: bool) -> void:
	n.visible = present
	if not present and n.bubble_text != "":
		n.bubble_text = ""


## Un passant prend un coup. from : d'où vient le coup. by_player : c'est le joueur qui frappe.
func hurt(n: Npc, damage: float, from: Vector2, knock := false, stun := 0.0, by_player := true) -> void:
	if not n.alive or n.state == Npc.State.FIXED:
		return
	n.health -= damage
	n.threat = from
	if by_player:
		n.provoked = true
		if n.has_meta("gang"):
			gang_hits.append({"gang": String(n.get_meta("gang")), "killed": n.health <= 0})
	if n.health <= 0:
		_die(n, from)
		if by_player:
			crimes.append({"kind": "murder_police" if n.police else "murder", "pos": n.pos2, "npc": n})
		return
	if by_player and not n.has_meta("outlaw"):
		# (Bousculer un voleur en pleine rue n'est pas un crime.)
		crimes.append({"kind": "assault_police" if n.police else "assault", "pos": n.pos2, "npc": n})
		if n.has_meta("gang"):
			_gang_defends(n, from)
	if stun > 0 or knock:
		n.state = Npc.State.KNOCKED
		n.timer = stun if stun > 0 else 1.2
		n.vel2 = (n.pos2 - from).normalized() * (1.0 if stun > 0 else 3.5)
		n.say(n.pick_line(LINES.hurt), 1.5, true)
		return
	n.vel2 = (n.pos2 - from).normalized() * 2.0
	_react(n, from)


## Réputation (étape 20.8) : un gang qui déteste le joueur l'attaque s'il traîne près d'un des siens.
## Renvoie le nombre de membres qui passent à l'attaque.
func gang_aggro(hostile: Array, player_pos: Vector2, reach := 11.0) -> int:
	var count := 0
	for n in npcs:
		if not n.alive or not n.visible or not n.has_meta("gang") or not hostile.has(n.get_meta("gang")):
			continue
		if n.state in [Npc.State.FIGHT, Npc.State.KNOCKED, Npc.State.DEAD] or n.pos2.distance_to(player_pos) > reach:
			continue
		n.provoked = true
		n.threat = player_pos
		n.say(n.pick_line(n.get_meta("defend")), 1.8, true)
		n.state = Npc.State.FIGHT
		n.timer = 20.0
		count += 1
	return count


## Une alarme sonne chez eux : les membres du gang à portée accourent contre le joueur.
func gang_alert(id: String, at: Vector2, player_pos: Vector2, reach := 45.0) -> int:
	var count := 0
	for n in npcs:
		if not n.alive or not n.has_meta("gang") or n.get_meta("gang") != id:
			continue
		if n.pos2.distance_to(at) > reach or n.state == Npc.State.FIGHT:
			continue
		n.provoked = true
		n.threat = player_pos
		n.say(n.pick_line(n.get_meta("defend")), 1.8, true)
		n.state = Npc.State.FIGHT
		n.timer = 25.0
		count += 1
	return count


## On frappe un membre du gang : ceux qui sont autour viennent le défendre.
func _gang_defends(victim: Npc, from: Vector2) -> void:
	for n in npcs:
		if n == victim or not n.alive or not n.has_meta("gang") or n.get_meta("gang") != victim.get_meta("gang"):
			continue
		if n.pos2.distance_to(victim.pos2) > 18.0 or n.state == Npc.State.FIGHT:
			continue
		n.provoked = true
		n.threat = from
		n.say(n.pick_line(n.get_meta("defend")), 1.8, true)
		n.state = Npc.State.FIGHT
		n.timer = 20.0


## Après un coup : les courageux se battent, les autres s'enfuient.
func _react(n: Npc, from: Vector2) -> void:
	if n.police or n.has_meta("heist_guard"):
		n.state = Npc.State.CHASE
		return
	if n.brave and n.provoked and n.health > RULES.NPC_HEALTH * 0.35:
		if n.state != Npc.State.FIGHT:
			n.say(n.pick_line(LINES.fight), 1.8, true)
		n.state = Npc.State.FIGHT
		n.timer = 20.0
	else:
		_flee(n, from, LINES.hurt, 5.0)


## Projeté par un choc : il vole (vel au sol, up vers le haut), face au choc, et retombe sur le dos.
func knock_flight(n: Npc, vel: Vector2, up: float) -> void:
	if n.struck == "":
		n.struck = "throw"
	if vel.length() > 0.01:
		n.facing = (-vel).angle()
	Flight.launch(n, vel, up, vel.length() * 0.9 if up > 1.0 else 0.0)
	if n.state == Npc.State.KNOCKED:
		n.timer = maxf(n.timer, 1.2 + up * 0.25)


func _die(n: Npc, from: Vector2) -> void:
	n.state = Npc.State.DEAD
	n.health = 0
	n.dead_time = 0.0
	n.bubble_text = ""
	n.vel2 = (n.pos2 - from).normalized() * 3.0
	n.collision_layer = 0
	n.collision_mask = 0


## Un nouveau passant arrive sur un chemin loin du joueur (pour garder la rue vivante).
func _replenish(player_pos: Vector2) -> void:
	for g: Dictionary in world.zone.get("gangs", []):
		if gang_count(g.id) < int(g.count):
			_add_gang_member(g, player_pos)
	if _regulars().size() >= _crowd_target():
		return
	for k in 8:
		var node := _node_near(player_pos, SPAWN_AWAY, NEAR_MAX)
		if node.is_empty():
			return
		_next_extra += 1
		var n := Npc.new(_next_extra, node.pos, _way_from(node))
		n.prev = node.id
		npcs.append(n)
		add_child(n)
		return


func _flee(n: Npc, from: Vector2, lines: Array, seconds := 4.0) -> void:
	# Un client dans une boutique se sauve par la porte.
	if n.state == Npc.State.SHOP:
		shop_life.leave(n, true)
		return
	if n.state != Npc.State.FLEE and not lines.is_empty():
		n.say(n.pick_line(lines), 1.8, true)
	n.state = Npc.State.FLEE
	n.timer = seconds
	n.threat = from
	if seconds >= 2.0 and world.halls.at(n.pos2) < 0:
		# Par les trottoirs, pas droit dans le mur (un simple écart de côté, lui, reste immédiat).
		street.bolt(n, from, seconds)
	else:
		street.drop(n)


func _perceive(n: Npc, car: Vehicle, horn: bool) -> void:
	if n.state == Npc.State.KNOCKED or n.state == Npc.State.FIGHT or car == null:
		return
	# Pompiers, ambulanciers, pompiste : ils travaillent au bord de la route, une voiture qui passe ne les affole pas.
	if n.has_meta("roadside") and not world.is_sidewalk(car.pos2) and not horn:
		return
	# Un docker ne s'affole pas pour un chariot élévateur.
	if n.has_meta("worker") and car.style == "chariot":
		return
	var rel := n.pos2 - car.pos2
	var d := rel.length()
	var speed := absf(car.speed)
	var on_sidewalk := world.is_sidewalk(car.pos2)
	if horn and d < 10:
		if on_sidewalk and d < 6:
			_flee(n, car.pos2, LINES.flee, 2.5)
		elif n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.SEEK]:
			n.state = Npc.State.STARTLED
			n.timer = 1.0
			n.threat = car.pos2
			n.say(n.pick_line(LINES.horn))
	if speed > 2:
		# La voiture fonce vers moi ?
		var dir := signf(car.speed)
		var f := car.forward
		var ahead := rel.dot(f) * dir
		var lateral := rel.dot(Vector2(-f.y, f.x))
		if ahead > 0 and ahead < 3 + speed * 0.7 and absf(lateral) < 2.2:
			# On plonge sur le côté où l'on se trouve déjà.
			var side := signf(lateral) if lateral != 0 else 1.0
			_flee(n, n.pos2 - Vector2(-f.y, f.x) * side * 3.0, LINES.flee, 1.6)
		elif d < 11 and on_sidewalk:
			_flee(n, car.pos2, LINES.flee, 4.0)


func _think(n: Npc, delta: float, player: Player) -> void:
	n.timer -= delta
	match n.state:
		Npc.State.IDLE, Npc.State.STARTLED, Npc.State.TALK:
			if n.timer <= 0:
				n.state = Npc.State.WALK
		Npc.State.CHAT:
			if n.timer <= 0 or n.chat_with == null or n.chat_with.state != Npc.State.CHAT:
				n.state = Npc.State.WALK
		Npc.State.SEEK:
			var st: Dictionary = seats[n.seat]
			if n.pos2.distance_to(st.approach) < 0.35:
				_sit(n, n.seat, 12.0 + n.rng.randf() * 28.0)
			elif n.timer <= 0:
				n.state = Npc.State.WALK
		Npc.State.SIT:
			if n.timer <= 0:
				var back: Array = seats[n.seat].nodes
				_leave_seat(n)
				n.state = Npc.State.WALK
				n.target = back[n.rng.randi() % back.size()]
				n.prev = ""
		Npc.State.KNOCKED:
			n.fall = minf(1.0, n.fall + delta * 6.0)
			if n.timer <= 0:
				n.fall = 0.99
				if n.police:
					n.state = Npc.State.CHASE
				elif n.provoked and n.brave and player.vehicle == null:
					_react(n, player.pos2)
				else:
					_flee(n, n.threat, LINES.angry, 3.0)
		Npc.State.FLEE:
			if n.timer <= 0:
				# Retour au trottoir le plus proche.
				var back := world.nearest_node(n.pos2, true)
				n.state = Npc.State.WALK
				n.target = back.id
				n.prev = ""
		Npc.State.WALK:
			if stage != Vector2.INF and _idler(n):
				_give_room(n, stage, STAGE_ROOM)
			if not street.dangers.is_empty() and _idler(n):
				street.shy(n)
			var t: Dictionary = world.nodes.get(n.target, {})
			if not t.is_empty() and n.pos2.distance_to(t.pos) < 0.4:
				var options: Array = t.links.filter(func(l): return l != n.prev)
				# Un membre de gang ne quitte pas son territoire.
				if n.has_meta("turf"):
					var turf: Rect2 = n.get_meta("turf")
					var inside := options.filter(func(l): return turf.has_point(world.nodes[l].pos))
					options = inside if not inside.is_empty() else t.links.filter(func(l): return turf.has_point(world.nodes[l].pos))
				n.prev = t.id
				var pool: Array = options if not options.is_empty() else t.links
				if not barred.is_empty():
					# La rue est à la course : il reste de son côté, et regarde si c'est le seul chemin.
					pool = t.links.filter(func(l: String) -> bool: return not barred.has(t.id + "|" + l))
					if pool.is_empty():
						n.prev = ""
						n.state = Npc.State.IDLE
						n.timer = 3.0 + n.rng.randf() * 3.0
						return
				n.target = pool[n.rng.randi() % pool.size()]
				if street.wary(n):
					return
				if _idler(n) and n.rng.randf() < SIT_SHARE:
					# Une pause sur un banc tout proche.
					var i := _free_seat_near(n.pos2, 10.0, t.id)
					if i >= 0:
						seats[i].taken = n
						n.seat = i
						n.state = Npc.State.SEEK
						n.timer = 12.0
						return
				if _idler(n) and n.rng.randf() < CHAT_SHARE and _start_chat(n):
					return
				if n.rng.randf() < 0.12:
					n.state = Npc.State.IDLE
					n.timer = 1.0 + n.rng.randf() * 2.5
	if n.state != Npc.State.KNOCKED:
		n.fall = maxf(0.0, n.fall - delta * 2.5)


## Engage la conversation avec un passant tout proche qui marche ; false si personne.
func _start_chat(n: Npc) -> bool:
	for o: Npc in npcs:
		if o == n or o.state != Npc.State.WALK or not _idler(o):
			continue
		var d := o.pos2.distance_to(n.pos2)
		if d < 0.7 or d > 2.6:
			continue
		if street.wary(o):
			continue
		var t := 6.0 + n.rng.randf() * 7.0
		if n.seen and n.rng.randf() < 0.5:
			t = maxf(t, talk.begin(n, o))
		for pair in [[n, o], [o, n]]:
			var a: Npc = pair[0]
			a.state = Npc.State.CHAT
			a.timer = t
			a.chat_with = pair[1]
			a.vel2 = Vector2.ZERO
		return true
	return false


## Le prochain pas pour rejoindre quelqu'un derrière une cloison (INF : on y va tout droit) ; cherché quatre fois par seconde.
func _through_doors(n: Npc, to: Vector2, delta: float) -> Vector2:
	var w: Dictionary = n.get_meta("doors", {"t": 0.0, "by": Vector2.INF})
	w.t -= delta
	if w.t <= 0.0:
		w.t = 0.25
		w.by = Vector2.INF if world.clear_path(n.pos2, to, 0.3) else world.halls.toward(n.pos2, to)
	n.set_meta("doors", w)
	return w.by


func _move(n: Npc, delta: float, player: Player) -> void:
	n.model.shuffle = false
	var want := Vector2.ZERO
	var speed := 0.0
	if n.state == Npc.State.FIGHT:
		var to := player.pos2 - n.pos2
		want = to.normalized()
		speed = 4.2 if to.length() > 0.85 else 0.0
		# Armé (pistolet, taser) : il garde ses distances pour tirer.
		match String(n.get_meta("arm", "fists")):
			"pistol":
				speed = 3.8 if to.length() > 9.0 else (-1.6 if to.length() < 4.0 else 0.0)
			"taser":
				speed = 3.6 if to.length() > 4.5 else 0.0
			_:
				# Au corps à corps, chacun sa place autour du joueur : il s'y rend en courant, puis y tourne à petits pas.
				var there := ring.place(n, player)
				if there != Vector2.INF and n.air <= 0.0 and n.doll == null:
					var go := there - n.pos2
					if go.length() > MeleeRing.RING.run_from:
						want = go.normalized()
					else:
						n.model.shuffle = true
						n.facing = rotate_toward(n.facing, to.angle(), 12.0 * delta)
						n.vel2 = n.vel2.lerp((go * 6.0).limit_length(MeleeRing.RING.shuffle), 1.0 - exp(-12.0 * delta))
						n.step_move(delta)
						return
		if world.halls.at(n.pos2) >= 0:
			# Dans une grande salle, une cloison entre eux : il passe par les portes, en courant.
			var by := _through_doors(n, player.pos2, delta)
			if by != Vector2.INF:
				want = (by - n.pos2).normalized()
				speed = RULES.HALL_RUN
			elif speed > 0.0 and to.length() > 5.0:
				speed = RULES.HALL_RUN
		n.facing = rotate_toward(n.facing, want.angle(), 12.0 * delta)
	elif n.state == Npc.State.WALK:
		var t: Dictionary = world.nodes.get(n.target, {})
		if not t.is_empty():
			want = (t.pos - n.pos2).normalized()
			speed = n.walk_speed * (1.0 + 0.25 * rain) * (StreetFear.DATA.WARY_PACE if street.wary(n) else 1.0)
			speed *= _mind_traffic(n, want * speed, player)
			if n.slip_t < 0.75:
				# Il se lève d'abord, il part ensuite.
				speed = 0.0
	elif n.state == Npc.State.FLEE:
		var way := street.run(n)
		if way == Vector2.INF:
			want = (n.pos2 - n.threat).normalized()
			speed = 5.0
		else:
			want = way.normalized()
			speed = way.length()
	elif n.state == Npc.State.SEEK:
		want = (seats[n.seat].approach - n.pos2).normalized()
		speed = n.walk_speed
	elif n.state == Npc.State.CHAT and n.chat_with:
		n.facing = rotate_toward(n.facing, (n.chat_with.pos2 - n.pos2).angle(), 6.0 * delta)
	if Flight.step(n, delta):
		n.vel2 *= exp(-0.4 * delta)
	elif n.state == Npc.State.KNOCKED:
		n.vel2 *= exp(-4.0 * delta)
	else:
		n.vel2 = n.vel2.lerp(want * speed, 1.0 - exp(-10.0 * delta))
		if speed > 0:
			n.facing = rotate_toward(n.facing, want.angle(), 10.0 * delta)
		elif n.state == Npc.State.STARTLED:
			n.facing = rotate_toward(n.facing, (n.threat - n.pos2).angle(), 10.0 * delta)
	var from := n.pos2
	if n.doll:
		n.vel2 = n.doll.lead(n.pos2, delta)
	var hit := n.step_move(delta)
	if n.state == Npc.State.WALK:
		_untangle(n, n.pos2.distance_to(from) < speed * delta * 0.25 and speed > 0.0, delta)
	# Bloqué contre un mur en fuyant : on longe.
	if hit != Vector2.ZERO and n.state == Npc.State.FLEE:
		var h := hit.normalized()
		n.threat += Vector2(-h.y, h.x) * 2.0


## Regarder avant de traverser : combien de temps un piéton prévoit (s), et l'écart qu'il garde avec la tôle (m).
const FORESEE := [0.25, 0.5, 0.8, 1.1, 1.5, 1.9]
const CLEARANCE := 0.55


## Une voiture arrive : il la laisse passer (0), presse le pas s'il est déjà devant elle (1,9), ou marche comme avant (1).
## (La voiture du joueur a sa propre règle : on plonge sur le côté, voir _perceive.)
func _mind_traffic(n: Npc, vel: Vector2, player: Player) -> float:
	var go := 1.0
	for v in _rolling:
		if v == player.driven or v.pos2.distance_squared_to(n.pos2) > 625.0:
			continue
		if not _will_hit(v, n.pos2, vel):
			continue
		if not _will_hit(v, n.pos2, Vector2.ZERO):
			return 0.0
		go = 1.9
	return go


func _will_hit(v: Vehicle, from: Vector2, vel: Vector2) -> bool:
	var half := Vector2(float(v.spec.length), float(v.spec.width)) / 2.0 + Vector2(CLEARANCE, CLEARANCE)
	for t: float in FORESEE:
		var a := v.to_local2(from + vel * t - v.forward * v.speed * t)
		if absf(a.x) < half.x and absf(a.y) < half.y:
			return true
	return false


## Un passant coincé (entre deux voitures arrêtées, face à quelqu'un) : il se faufile, sur la chaussée ;
## sur le trottoir il rebrousse chemin.
func _untangle(n: Npc, still: bool, delta: float) -> void:
	if n.squeeze > 0.0:
		n.squeeze -= delta
		if n.squeeze <= 0.0:
			n.collision_mask = 1 | ZoneWorld.WATER_LAYER | Vehicle.LAYER | Npc.LAYER
		return
	n.stuck_t = n.stuck_t + delta if still else 0.0
	if n.stuck_t < 3.0:
		return
	n.stuck_t = 0.0
	if not world.is_sidewalk(n.pos2):
		n.squeeze = 2.5
		n.collision_mask = 1 | ZoneWorld.WATER_LAYER
	elif n.prev != "" and world.nodes.has(n.prev):
		var back := n.prev
		n.prev = n.target
		n.target = back


## Les voitures qui roulent, listées une fois par tour.
var _rolling: Array[Vehicle] = []


## En dessous de ce cosinus, c'est le flanc de la voiture qui touche, pas l'avant.
const GLANCE := 0.45


func _contacts(n: Npc, player: Player) -> void:
	# Voitures qui roulent
	for v in _rolling:
		if v.pos2.distance_squared_to(n.pos2) > 64.0:
			continue
		var speed := absf(v.speed)
		for c in v.contact_circles():
			var d := n.pos2 - c
			var m: float = v.spec.width / 2.0 + 0.1 + Npc.RADIUS
			if d.length() >= m:
				continue
			var nrm := d.normalized() if d.length() > 1e-4 else Vector2.RIGHT
			if n.doll == null or not n.doll.awake:
				n.pos2 = n.pos2 + nrm * (m - d.length())
			if v != player.driven and nrm.dot(v.forward) * signf(v.speed) < GLANCE:
				# Frôlé par le flanc d'une voiture qui passe : il est écarté, pas renversé.
				if n.state in [Npc.State.WALK, Npc.State.IDLE] and n.stagger <= 0.0 and speed > 3:
					n.stagger = 0.6
				continue
			if n.state != Npc.State.KNOCKED and speed > 3:
				n.struck = "car"
				var push := clampf(speed * 0.8, 4, 14)
				var fling := nrm * push * 0.5 + v.forward * signf(v.speed) * push * 0.7
				var by_player := v == player.driven
				# Renversé : plus la voiture va vite, plus c'est grave.
				hurt(n, (speed - 3.0) * RULES.RUN_OVER_DAMAGE, v.pos2, true, 0.0, by_player)
				if n.state == Npc.State.KNOCKED:
					n.timer = 1.6
					n.say(n.pick_line(LINES.knocked), 1.6, true)
				# Projeté : plus la voiture va vite, plus il vole haut et loin, en tournant.
				knock_flight(n, fling, clampf((speed - 4.0) * 0.55, 0.0, 8.0))
				v.speed *= 0.85
				if not n.alive:
					return
	# Le joueur à pied qui bouscule
	if player.vehicle or n.state == Npc.State.KNOCKED or n.state == Npc.State.FIGHT or not player.alive:
		return
	var d := n.pos2 - player.pos2
	var m := Player.RADIUS + Npc.RADIUS
	if d.length() >= m:
		return
	var nrm := d.normalized() if d.length() > 1e-4 else Vector2.RIGHT
	n.pos2 = n.pos2 + nrm * (m - d.length())
	if player.speed() > Player.WALK * 1.1 and n.bump_cooldown < 1.4:
		# Percuté en pleine course : il tombe.
		n.bump_count += 1
		n.bump_cooldown = 6.0
		n.threat = player.pos2
		n.provoked = n.provoked or n.bump_count >= 2
		n.state = Npc.State.KNOCKED
		n.struck = "bump"
		n.timer = 1.3
		n.vel2 = nrm * 2.5 + player.vel2 * 0.3
		n.facing = (-nrm).angle()
		n.say(n.pick_line(LINES.bump), 1.8, true)
	elif player.speed() > 1.5 and n.bump_cooldown < 1.4:
		n.stagger = 0.7
		n.bump_count += 1
		n.bump_cooldown = 6.0
		n.threat = player.pos2
		if n.bump_count >= 3:
			_flee(n, player.pos2, LINES.angry, 3.5)
		elif n.state != Npc.State.FLEE:
			n.state = Npc.State.STARTLED
			n.timer = 1.3
			n.vel2 = nrm * (3.0 if player.speed() > 5.0 else 1.5)
			n.say(n.pick_line(LINES.bump), 1.8, true)
