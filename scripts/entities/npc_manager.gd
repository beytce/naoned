class_name NpcManager
extends Node3D
## Les passants de la zone : ils marchent sur les trottoirs et réagissent au joueur.

const LINES := {
	"talk": [
		"Nouveau en ville ? Méfie-toi des Chapeaux-Melon.",
		"Le maire veut raser tout le quartier. Tu le crois, ça ?",
		"Belle journée, hein ? Profites-en.",
		"Chez Nougat, les prix ont encore grimpé.",
		"Ne traîne pas sur les quais la nuit.",
		"Tu cherches du boulot ? Ici, personne n'embauche.",
		"J'ai vu un Lapin taguer la fontaine ce matin.",
		"« Mirabelle Nouvelle »… mon œil.",
		"On dit que tout s'achète, à Port-Mirabelle.",
		"Tu as une tête de quelqu'un qui fuit quelque chose.",
	],
	"bump": ["Hé !", "Attention !", "Ça va pas ?!", "Pardon ?!", "Oh !", "Regarde devant toi !"],
	"angry": ["Lâche-moi !", "Mais il est fou !", "Arrête ça !"],
	"flee": ["Aaah !", "Au secours !", "Sauve qui peut !", "Au fou !", "Il roule sur le trottoir !"],
	"knocked": ["Aïe !", "Ouille !", "Mon dos !"],
	"horn": ["Oh, ça va !", "Du calme !", "On a entendu !"],
	"robbed": ["Au voleur !", "Ma voiture !", "Rends-moi ça !", "Hé ! C'est à moi !"],
	"witness": ["Au voleur !", "Il vole une voiture !", "Appelez la police !", "Mon dieu !"],
	"wreck": ["Ma voiture !", "Elle est fichue…", "Tu vas me payer ça !"],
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

## Les passants ajoutés en cours de partie (conducteurs descendus) ont un numéro à partir d'ici.
const EXTRA_ID := 1000
## Au-delà de cette distance du joueur, un passant ajouté disparaît (hors de l'écran).
const CULL_DISTANCE := 34.0

var world: ZoneWorld
var npcs: Array[Npc] = []
var _next_extra := EXTRA_ID


func _init(w: ZoneWorld) -> void:
	world = w
	name = "Passants"
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var ids: Array = world.nodes.keys()
	ids.sort()
	for i in world.zone.npc_count:
		var n: Dictionary = world.nodes[ids[rng.randi() % ids.size()]]
		var p: Vector2 = n.pos + Vector2(rng.randf() - 0.5, rng.randf() - 0.5)
		var npc := Npc.new(i + 1, p, n.links[rng.randi() % n.links.size()])
		npc.prev = n.id
		npcs.append(npc)
		add_child(npc)
	for it in world.interiors:
		var def: Dictionary = it.def
		if not def.has("keeper"):
			continue
		var k: Dictionary = def.keeper
		var keeper := Npc.new(900, Vector2(k.x, k.y), "", k.name, KEEPER_LOOK)
		keeper.state = Npc.State.FIXED
		keeper.facing = PI / 2
		keeper.collision_layer = 0
		keeper.collision_mask = 0
		npcs.append(keeper)
		add_child(keeper)


func keeper_of(interior: Dictionary) -> Npc:
	for n in npcs:
		if n.state == Npc.State.FIXED and interior.def.has("keeper") and n.person_name == interior.def.keeper.name:
			return n
	return null


## Le passant le plus proche à portée de parole.
func nearest_talkable(p: Vector2, range_m := 1.8) -> Npc:
	var best: Npc = null
	var bd := range_m
	for n in npcs:
		if n.busy():
			continue
		# Le marchand se parle par-dessus son comptoir : un peu plus loin.
		var d := n.pos2.distance_to(p) - (1.4 if n.state == Npc.State.FIXED else 0.0)
		if d < bd:
			bd = d
			best = n
	return best


func talk_to(n: Npc, player_pos: Vector2) -> void:
	n.facing = (player_pos - n.pos2).angle()
	if n.state == Npc.State.FIXED:
		n.say(n.pick_line(LINES.keeper), 3.0, true)
		return
	n.state = Npc.State.TALK
	n.timer = 3.0
	n.vel2 = Vector2.ZERO
	n.say(n.pick_line(LINES.talk), 3.2, true)


func update(delta: float, player: Player, vehicles: Array[Vehicle], horn: bool) -> void:
	var car: Vehicle = player.vehicle
	for n in npcs:
		if n.bubble_time > 0:
			n.bubble_time -= delta
			if n.bubble_time <= 0:
				n.bubble_text = ""
		n.say_cooldown = maxf(0.0, n.say_cooldown - delta)
		n.bump_cooldown = maxf(0.0, n.bump_cooldown - delta)
		if n.bump_cooldown == 0:
			n.bump_count = 0
		if n.state == Npc.State.FIXED:
			n.model.rotation.y = -n.facing
			n.model.animate(0, delta)
			continue
		_perceive(n, car, horn)
		_think(n, delta)
		_move(n, delta)
		_contacts(n, player, vehicles)
		n.model.rotation.y = -n.facing
		var speed := 0.0 if n.state == Npc.State.KNOCKED else n.vel2.length()
		n.model.animate(speed, delta, n.fall, 1.0 if n.state == Npc.State.TALK else 0.0)


## Un conducteur descend (ou est sorti) de sa voiture et s'enfuit en criant.
## pulled : tiré dehors par le joueur (il tombe d'abord).
func add_driver(p: Vector2, look: Dictionary, threat: Vector2, lines: Array, pulled: bool) -> Npc:
	_next_extra += 1
	var n := Npc.new(_next_extra, p, "", "Conducteur", look)
	n.facing = (p - threat).angle()
	n.threat = threat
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


## Les passants qui voient la scène prennent peur.
func alarm(at: Vector2, radius: float, lines: Array) -> void:
	for n in npcs:
		if n.state == Npc.State.FIXED or n.id_number() >= EXTRA_ID:
			continue
		if n.pos2.distance_to(at) < radius and not n.busy():
			_flee(n, at, lines, 3.0)


## Retire les passants ajoutés partis loin du joueur (ils ont quitté le quartier).
func cull(player_pos: Vector2) -> void:
	for n in npcs.duplicate():
		if n.id_number() >= EXTRA_ID and not n.busy() and n.pos2.distance_to(player_pos) > CULL_DISTANCE:
			npcs.erase(n)
			n.queue_free()


func _flee(n: Npc, from: Vector2, lines: Array, seconds := 4.0) -> void:
	if n.state != Npc.State.FLEE:
		n.say(n.pick_line(lines), 1.8, true)
	n.state = Npc.State.FLEE
	n.timer = seconds
	n.threat = from


func _perceive(n: Npc, car: Vehicle, horn: bool) -> void:
	if n.state == Npc.State.KNOCKED or car == null:
		return
	var rel := n.pos2 - car.pos2
	var d := rel.length()
	var speed := absf(car.speed)
	var on_sidewalk := world.is_sidewalk(car.pos2)
	if horn and d < 10:
		if on_sidewalk and d < 6:
			_flee(n, car.pos2, LINES.flee, 2.5)
		elif n.state == Npc.State.WALK or n.state == Npc.State.IDLE:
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


func _think(n: Npc, delta: float) -> void:
	n.timer -= delta
	match n.state:
		Npc.State.IDLE, Npc.State.STARTLED, Npc.State.TALK:
			if n.timer <= 0:
				n.state = Npc.State.WALK
		Npc.State.KNOCKED:
			n.fall = minf(1.0, n.fall + delta * 6.0)
			if n.timer <= 0:
				_flee(n, n.threat, LINES.angry, 3.0)
		Npc.State.FLEE:
			if n.timer <= 0:
				# Retour au trottoir le plus proche.
				var back := world.nearest_node(n.pos2, true)
				n.state = Npc.State.WALK
				n.target = back.id
				n.prev = ""
		Npc.State.WALK:
			var t: Dictionary = world.nodes.get(n.target, {})
			if not t.is_empty() and n.pos2.distance_to(t.pos) < 0.4:
				var options: Array = t.links.filter(func(l): return l != n.prev)
				n.prev = t.id
				var pool: Array = options if not options.is_empty() else t.links
				n.target = pool[n.rng.randi() % pool.size()]
				if n.rng.randf() < 0.12:
					n.state = Npc.State.IDLE
					n.timer = 1.0 + n.rng.randf() * 2.5
	if n.state != Npc.State.KNOCKED:
		n.fall = maxf(0.0, n.fall - delta * 2.5)


func _move(n: Npc, delta: float) -> void:
	var want := Vector2.ZERO
	var speed := 0.0
	if n.state == Npc.State.WALK:
		var t: Dictionary = world.nodes.get(n.target, {})
		if not t.is_empty():
			want = (t.pos - n.pos2).normalized()
			speed = n.walk_speed
	elif n.state == Npc.State.FLEE:
		want = (n.pos2 - n.threat).normalized()
		speed = 4.3
	if n.state == Npc.State.KNOCKED:
		n.vel2 *= exp(-4.0 * delta)
	else:
		n.vel2 = n.vel2.lerp(want * speed, 1.0 - exp(-10.0 * delta))
		if speed > 0:
			n.facing = rotate_toward(n.facing, want.angle(), 10.0 * delta)
		elif n.state == Npc.State.STARTLED:
			n.facing = rotate_toward(n.facing, (n.threat - n.pos2).angle(), 10.0 * delta)
	var hit := n.step_move(delta)
	# Bloqué contre un mur en fuyant : on longe.
	if hit != Vector2.ZERO and n.state == Npc.State.FLEE:
		var h := hit.normalized()
		n.threat += Vector2(-h.y, h.x) * 2.0


func _contacts(n: Npc, player: Player, vehicles: Array[Vehicle]) -> void:
	# Voitures qui roulent
	for v in vehicles:
		var speed := absf(v.speed)
		if speed < 2:
			continue
		for c in v.contact_circles():
			var d := n.pos2 - c
			var m := Vehicle.SPEC.width / 2.0 + 0.1 + Npc.RADIUS
			if d.length() >= m:
				continue
			var nrm := d.normalized() if d.length() > 1e-4 else Vector2.RIGHT
			n.pos2 = n.pos2 + nrm * (m - d.length())
			if n.state != Npc.State.KNOCKED and speed > 3:
				n.state = Npc.State.KNOCKED
				n.timer = 1.6
				n.threat = v.pos2
				var push := clampf(speed, 4, 9)
				n.vel2 = nrm * push * 0.6 + v.forward * signf(v.speed) * push * 0.5
				n.say(n.pick_line(LINES.knocked), 1.6, true)
				v.speed *= 0.85
	# Le joueur à pied qui bouscule
	if player.vehicle or n.state == Npc.State.KNOCKED:
		return
	var d := n.pos2 - player.pos2
	var m := Player.RADIUS + Npc.RADIUS
	if d.length() >= m:
		return
	var nrm := d.normalized() if d.length() > 1e-4 else Vector2.RIGHT
	n.pos2 = n.pos2 + nrm * (m - d.length())
	if player.speed() > 1.5 and n.bump_cooldown < 1.4:
		n.bump_count += 1
		n.bump_cooldown = 6.0
		n.threat = player.pos2
		if n.bump_count >= 3:
			_flee(n, player.pos2, LINES.angry, 3.5)
		elif n.state != Npc.State.FLEE:
			n.state = Npc.State.STARTLED
			n.timer = 1.3
			n.vel2 = nrm * (3.0 if player.speed() > 4 else 1.5)
			n.say(n.pick_line(LINES.bump), 1.8, true)
